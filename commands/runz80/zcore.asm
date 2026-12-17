; RUNZ80 - Z80 instruction interpreter for 8086/8088 hosts.
; DS addresses the fixed, process-private state. ES addresses guest RAM;
; SI is the guest PC. BP holds the low seven refresh-counter bits.
; DI selects the active HL, IX or IY pair.
; The native stack is used only for interpreter calls and temporaries.
; Translated from the CCP/M port of superzazu/z80 (see LICENSE.md).
;
; The public state prefix matches guest_cpu_t in guest.h. Each adjacent
; low/high pair is also accessible as a word. Remaining fields are private.
; Guest services (guest.h). The BIOS trap range is half open.
bdos_gate   equ 0f980h
bios_traps  equ bdos_gate+50h
bios_end    equ bios_traps+17

dataseg segment word public 'data'
        public  cpu_
cpu_    equ     this word
zpc     dw      0
zsp     dw      0
zseg    dw      0
zf8     db      0ffh
za      db      0ffh
zc      db      0
zb      db      0
ze      db      0
zd      db      0
zl      db      0
zh      db      0
zix     dw      0
ziy     dw      0
af_alt  dw      0
bc_alt  dw      0
de_alt  dw      0
hl_alt  dw      0
zwz     dw      0               ; internal address used by BIT (HL)
zi      db      0
zr      db      0               ; bit 7 is independent of the refresh count
ziff    db      0               ; RUNZ80 supplies no virtual interrupts
zr_top  db      0               ; bit 7 last written by LD R,A
dataseg ends

codeseg segment para public 'code'
        assume cs:codeseg,ds:dataseg
        public  z80_run_
z80_run_ proc near
        push    bp
        push    si
        push    di
        push    es
        mov     si,zpc
        mov     es,zseg
        mov     al,zr
        mov     bp,ax           ; only the low seven bits count
        and     al,80h
        mov     zr_top,al
        jmp     fetch           ; resume by executing the opcode at a serviced gate
boundary:
        ifdef   SINGLE
        jmp     service         ; comparison harness executes one guest instruction
        endif
        cmp     si,bdos_gate
        jae     high_pc         ; ordinary guest code falls through to fetch
fetch:
        mov     di,offset zl
prefix_fetch:
        ; Only the low seven bits count fetches. Recombine bit 7 on read or exit.
        inc     bp
        mov     dl,es:[si]
        inc     si
        xor     bh,bh
        mov     bl,dl
        shl     bx,1
        jmp     word ptr optable[bx]
use_ix:
        mov     di,offset zix
        jmp     prefix_fetch
use_iy:
        mov     di,offset ziy
        jmp     prefix_fetch
high_pc:
        je      service         ; ZF still reflects the comparison with bdos_gate
        cmp     si,bios_traps
        jb      fetch
        cmp     si,bios_end
        jae     fetch
service:
        xor     ax,ax
leave_cpu:
        mov     zpc,si
        mov     dx,bp
        and     dl,7fh
        or      dl,zr_top
        mov     zr,dl
        pop     es
        pop     di
        pop     si
        pop     bp
        ret
halt_cpu:
        mov     ax,1
        jmp     leave_cpu

z80_run_ endp

; Read/write words as two bytes so FFFFh wraps inside the guest segment.
; read16 and write16 preserve BX. fetch16 advances SI by two.
read16:
        mov     al,es:[bx]
        inc     bx
        mov     ah,es:[bx]
        dec     bx
        ret
write16:
        mov     es:[bx],al
        inc     bx
        mov     es:[bx],ah
        dec     bx
        ret
fetch16:
        mov     al,es:[si]
        inc     si
        mov     ah,es:[si]
        inc     si
        ret
; Pop a little-endian word into AX. BX wraps at FFFFh and becomes the new SP.
pop16:
        mov     bx,zsp
        mov     al,es:[bx]
        inc     bx
        mov     ah,es:[bx]
        inc     bx
        mov     zsp,bx
        ret

; Return the guest address of (HL) or consume signed (IX/IY+d) into BX.
indirect:
        mov     bx,[di]
        cmp     di,offset zl
        je      indir_done
        mov     al,es:[si]
        inc     si
        cbw
        add     bx,ax
        mov     zwz,bx
indir_done:
        ret

; Register selectors mirror Z80 encoding. DI substitutes IX/IY for HL.
; Selectors passed to regptr exclude 6, which denotes guest memory.
regptr:
        and     bx,7
        cmp     bl,4
        je      reg_high
        cmp     bl,5
        je      reg_low
        shl     bx,1
        mov     bx,regtab[bx]
        ret
reg_high:
        mov     bx,di
        inc     bx
        ret
reg_low:
        mov     bx,di
        ret
regtab  dw      zb,zc,zd,ze,zh,zl,0,za
pairptr:
        mov     bl,dl
        and     bx,30h
        shr     bx,1
        shr     bx,1
        shr     bx,1
        cmp     bl,4
        je      reg_low
        mov     bx,pairtab[bx]
        ret
pairtab dw      zc,ze,zl,zsp

; The ED input group still encodes its destination in bits 3..5.
destnum:
        mov     bl,dl
        shr     bl,1
        shr     bl,1
        shr     bl,1
        and     bx,7
        ret

; The base table decodes both operands. Expand these short paths here to
; avoid calls to the register decoder in the interpreter's inner loop.
; DI selects HL, IX or IY. A register-only H/L operand follows that choice.
; Self-loads go straight to boundary. Fetch has already advanced PC and R.
copyreg macro entry,dst,src
entry:
        mov     al,src
        mov     dst,al
        jmp     boundary
        endm

        copyreg ld_b_c,zb,zc
        copyreg ld_b_d,zb,zd
        copyreg ld_b_e,zb,ze
        copyreg ld_b_h,zb,[di+1]
        copyreg ld_b_l,zb,[di]
        copyreg ld_b_a,zb,za

        copyreg ld_c_b,zc,zb
        copyreg ld_c_d,zc,zd
        copyreg ld_c_e,zc,ze
        copyreg ld_c_h,zc,[di+1]
        copyreg ld_c_l,zc,[di]
        copyreg ld_c_a,zc,za

        copyreg ld_d_b,zd,zb
        copyreg ld_d_c,zd,zc
        copyreg ld_d_e,zd,ze
        copyreg ld_d_h,zd,[di+1]
        copyreg ld_d_l,zd,[di]
        copyreg ld_d_a,zd,za

        copyreg ld_e_b,ze,zb
        copyreg ld_e_c,ze,zc
        copyreg ld_e_d,ze,zd
        copyreg ld_e_h,ze,[di+1]
        copyreg ld_e_l,ze,[di]
        copyreg ld_e_a,ze,za

        copyreg ld_h_b,[di+1],zb
        copyreg ld_h_c,[di+1],zc
        copyreg ld_h_d,[di+1],zd
        copyreg ld_h_e,[di+1],ze
        copyreg ld_h_l,[di+1],[di]
        copyreg ld_h_a,[di+1],za

        copyreg ld_l_b,[di],zb
        copyreg ld_l_c,[di],zc
        copyreg ld_l_d,[di],zd
        copyreg ld_l_e,[di],ze
        copyreg ld_l_h,[di],[di+1]
        copyreg ld_l_a,[di],za

        copyreg ld_a_b,za,zb
        copyreg ld_a_c,za,zc
        copyreg ld_a_d,za,zd
        copyreg ld_a_e,za,ze
        copyreg ld_a_h,za,[di+1]
        copyreg ld_a_l,za,[di]

; In indexed memory transfers, H and L still refer to the real HL pair.
; Resolve the address first because indirect uses AX for the displacement.
loadmem macro entry,dst
entry:
        call    indirect
        mov     al,es:[bx]
        mov     dst,al
        jmp     boundary
        endm

savemem macro entry,src
entry:
        call    indirect
        mov     al,src
        mov     es:[bx],al
        jmp     boundary
        endm

        loadmem ld_b_mem,zb
        savemem ld_mem_b,zb
        loadmem ld_c_mem,zc
        savemem ld_mem_c,zc
        loadmem ld_d_mem,zd
        savemem ld_mem_d,zd
        loadmem ld_e_mem,ze
        savemem ld_mem_e,ze
        loadmem ld_h_mem,zh
        savemem ld_mem_h,zh
        loadmem ld_l_mem,zl
        savemem ld_mem_l,zl
        loadmem ld_a_mem,za
        savemem ld_mem_a,za

; Immediate bytes and register pairs have fixed destinations too.
loadimm macro entry,dst
entry:
        mov     al,es:[si]
        inc     si
        mov     dst,al
        jmp     boundary
        endm

        loadimm ld_b_imm,zb
        loadimm ld_c_imm,zc
        loadimm ld_d_imm,zd
        loadimm ld_e_imm,ze
        loadimm ld_h_imm,[di+1]
        loadimm ld_l_imm,[di]
        loadimm ld_a_imm,za

imm_to_mem:
        call    indirect        ; displacement precedes the immediate byte
        mov     al,es:[si]
        inc     si
        mov     es:[bx],al
        jmp     boundary
; fetch16 preserves 16-bit guest address wrap. Pair INC and DEC leave
; the Z80 flags alone, including when DI selects an index register.
pair_ops macro loadname,incname,decname,pair
loadname:
        call    fetch16
        mov     word ptr pair,ax
        jmp     boundary
incname:
        inc     word ptr pair
        jmp     boundary
decname:
        dec     word ptr pair
        jmp     boundary
        endm

        pair_ops ld_bc_imm,inc_bc,dec_bc,zc
        pair_ops ld_de_imm,inc_de,dec_de,ze
        pair_ops ld_hl_imm,inc_hl,dec_hl,[di]
        pair_ops ld_sp_imm,inc_sp,dec_sp,zsp

; Arithmetic flags: LAHF provides S,Z,H,C. Capture overflow before masking,
; then supply Z80 N and the undocumented bits 3/5. DH supplies N, CH
; supplies the bits 3/5 source (the operand for CP, the result otherwise).
arith_flags:
        lahf
        jno     arith_no_v
        or      dh,4
arith_no_v:
        and     ah,0d1h
        and     ch,28h
        or      ah,ch
        or      ah,dh
        mov     zf8,ah
        ret
; Logic/rotate flags: LAHF supplies S,Z and even parity. DH supplies H/C.
logic_flags:
        or      al,al
        lahf
        and     ah,0c4h
        mov     ch,al
        and     ch,28h
        or      ah,ch
        or      ah,dh
        mov     zf8,ah
        ret

; Each ALU entry selects the operand and operation at assembly time.
; CL holds the operand and AL the accumulator. The operation sets DH
; before flag capture, including the subtraction bit for CP and SBC.
alu_reg macro entry,src,operation
entry:
        mov     cl,src
        mov     al,za
        jmp     operation
        endm

alu_mem macro entry,operation
entry:
        call    indirect
        mov     cl,es:[bx]
        mov     al,za
        jmp     operation
        endm

alu_imm macro entry,operation
entry:
        mov     cl,es:[si]
        inc     si
        mov     al,za
        jmp     operation
        endm

        alu_reg add_b,zb,op_add
        alu_reg add_c,zc,op_add
        alu_reg add_d,zd,op_add
        alu_reg add_e,ze,op_add
        alu_reg add_h,[di+1],op_add
        alu_reg add_l,[di],op_add
        alu_mem add_mem,op_add
        alu_reg add_a,za,op_add
        alu_imm add_imm,op_add

        alu_reg adc_b,zb,op_adc
        alu_reg adc_c,zc,op_adc
        alu_reg adc_d,zd,op_adc
        alu_reg adc_e,ze,op_adc
        alu_reg adc_h,[di+1],op_adc
        alu_reg adc_l,[di],op_adc
        alu_mem adc_mem,op_adc
        alu_reg adc_a,za,op_adc
        alu_imm adc_imm,op_adc

        alu_reg sub_b,zb,op_sub
        alu_reg sub_c,zc,op_sub
        alu_reg sub_d,zd,op_sub
        alu_reg sub_e,ze,op_sub
        alu_reg sub_h,[di+1],op_sub
        alu_reg sub_l,[di],op_sub
        alu_mem sub_mem,op_sub
        alu_reg sub_a,za,op_sub
        alu_imm sub_imm,op_sub

        alu_reg sbc_b,zb,op_sbc
        alu_reg sbc_c,zc,op_sbc
        alu_reg sbc_d,zd,op_sbc
        alu_reg sbc_e,ze,op_sbc
        alu_reg sbc_h,[di+1],op_sbc
        alu_reg sbc_l,[di],op_sbc
        alu_mem sbc_mem,op_sbc
        alu_reg sbc_a,za,op_sbc
        alu_imm sbc_imm,op_sbc

        alu_reg and_b,zb,op_and
        alu_reg and_c,zc,op_and
        alu_reg and_d,zd,op_and
        alu_reg and_e,ze,op_and
        alu_reg and_h,[di+1],op_and
        alu_reg and_l,[di],op_and
        alu_mem and_mem,op_and
        alu_reg and_a,za,op_and
        alu_imm and_imm,op_and

        alu_reg xor_b,zb,op_xor
        alu_reg xor_c,zc,op_xor
        alu_reg xor_d,zd,op_xor
        alu_reg xor_e,ze,op_xor
        alu_reg xor_h,[di+1],op_xor
        alu_reg xor_l,[di],op_xor
        alu_mem xor_mem,op_xor
        alu_reg xor_a,za,op_xor
        alu_imm xor_imm,op_xor

        alu_reg or_b,zb,op_or
        alu_reg or_c,zc,op_or
        alu_reg or_d,zd,op_or
        alu_reg or_e,ze,op_or
        alu_reg or_h,[di+1],op_or
        alu_reg or_l,[di],op_or
        alu_mem or_mem,op_or
        alu_imm or_imm,op_or

        alu_reg cp_b,zb,op_cp
        alu_reg cp_c,zc,op_cp
        alu_reg cp_d,zd,op_cp
        alu_reg cp_e,ze,op_cp
        alu_reg cp_h,[di+1],op_cp
        alu_reg cp_l,[di],op_cp
        alu_mem cp_mem,op_cp
        alu_reg cp_a,za,op_cp
        alu_imm cp_imm,op_cp

; OR A only refreshes flags.
or_a:
        mov     al,za
        xor     dh,dh
        call    logic_flags
        jmp     boundary
op_adc:
        xor     dh,dh
        mov     ah,zf8
        shr     ah,1
        adc     al,cl
        jmp     arith_save
op_add:
        xor     dh,dh
        add     al,cl
arith_save:
        mov     ch,al
        mov     za,al
        call    arith_flags
        jmp     boundary
op_sub:
        mov     dh,2
        sub     al,cl
        jmp     arith_save
op_sbc:
        mov     dh,2
        mov     ah,zf8
        shr     ah,1
        sbb     al,cl
        jmp     arith_save
op_cp:
        mov     dh,2
        mov     ch,cl
        sub     al,cl
        call    arith_flags
        jmp     boundary
op_and:
        and     al,cl
        mov     dh,10h
        jmp     logic_save
op_xor:
        xor     dh,dh
        xor     al,cl
        jmp     logic_save
op_or:
        xor     dh,dh
        or      al,cl
logic_save:
        mov     za,al
        call    logic_flags
        jmp     boundary

; INC and DEC on the same register share a handler. Bit 0 of DL selects
; the operation in incdec_flags, which preserves the guest carry bit.
stepreg macro entry,dst
entry:
        mov     al,dst
        call    incdec_flags
        mov     dst,al
        jmp     boundary
        endm

        stepreg incdec_b,zb
        stepreg incdec_c,zc
        stepreg incdec_d,zd
        stepreg incdec_e,ze
        stepreg incdec_h,[di+1]
        stepreg incdec_l,[di]
        stepreg incdec_a,za

incdec_mem:
        call    indirect
        mov     al,es:[bx]
        call    incdec_flags
        mov     es:[bx],al
        jmp     boundary
incdec_flags:
        mov     dh,zf8
        and     dh,1
        test    dl,1
        jnz     dec_byte
        clc
        inc     al
        jmp     incdec_save
dec_byte:
        or      dh,2
        clc
        dec     al
incdec_save:
        mov     ch,al
        jmp     arith_flags

; JP and CALL always consume the target and latch it in WZ, even on a
; failed condition. RET reads the guest stack only when its test succeeds.
; Each test branches on the selected bit of F. Keep the shared targets
; within short-branch range of all eight tests.
jumpif  macro entry,mask,taken,target
entry:
        call    fetch16
        mov     zwz,ax
        test    zf8,mask
        taken   target
        jmp     boundary
        endm

retif   macro entry,mask,taken
entry:
        test    zf8,mask
        taken   ret_guest
        jmp     boundary
        endm

        jumpif  jp_nz,40h,jz,jp_taken
        jumpif  jp_z,40h,jnz,jp_taken
        jumpif  jp_nc,1,jz,jp_taken
        jumpif  jp_c,1,jnz,jp_taken

jp_taken:
        mov     si,ax
        jmp     boundary

        jumpif  jp_po,4,jz,jp_taken
        jumpif  jp_pe,4,jnz,jp_taken
        jumpif  jp_p,80h,jz,jp_taken
        jumpif  jp_m,80h,jnz,jp_taken

        jumpif  call_nz,40h,jz,call_taken
        jumpif  call_z,40h,jnz,call_taken
        jumpif  call_nc,1,jz,call_taken
        jumpif  call_c,1,jnz,call_taken

call_abs:
        call    fetch16
call_ax:
        mov     zwz,ax
call_taken:
        xchg    ax,si           ; branch to the target and push the return PC
        jmp     push_word

        jumpif  call_po,4,jz,call_taken
        jumpif  call_pe,4,jnz,call_taken
        jumpif  call_p,80h,jz,call_taken
        jumpif  call_m,80h,jnz,call_taken

        retif   ret_nz,40h,jz
        retif   ret_z,40h,jnz
        retif   ret_nc,1,jz
        retif   ret_c,1,jnz

ret_guest:
        call    pop16
        jmp     jump_ax

        retif   ret_po,4,jz
        retif   ret_pe,4,jnz
        retif   ret_p,80h,jz
        retif   ret_m,80h,jnz

jp_abs:
        call    fetch16
jump_ax:
        mov     si,ax
        mov     zwz,ax
        jmp     boundary
jp_pair:
        mov     si,[di]
        cmp     di,offset zl
        je      jp_skip
        mov     zwz,si
jp_skip:
        jmp     boundary
restart:
        mov     al,dl
        and     ax,38h
        jmp     call_ax
jr_nz:
        test    zf8,40h
        jz      jr_take
        jmp     jr_skip
jr_z:
        test    zf8,40h
        jnz     jr_take
        jmp     jr_skip
jr_nc:
        test    zf8,1
        jz      jr_take
        jmp     jr_skip
jr_c:
        test    zf8,1
        jnz     jr_take
jr_skip:
        inc     si
        jmp     boundary
djnz_guest:
        dec     zb
        jz      jr_skip
jr_take:
        mov     al,es:[si]
        inc     si
        cbw
        add     si,ax
        mov     zwz,si
        jmp     boundary
jr_abs:
        mov     al,es:[si]
        inc     si
        cbw
        add     si,ax
        jmp     boundary
push_bc:
        mov     ax,word ptr zc
        jmp     push_word
push_de:
        mov     ax,word ptr ze
        jmp     push_word
push_af:
        mov     ax,word ptr zf8
        jmp     push_word
push_hl:
        mov     ax,[di]         ; also covers IX and IY
push_word:
        sub     zsp,2
        mov     bx,zsp
        mov     es:[bx],al
        inc     bx              ; wrap the high byte inside guest RAM
        mov     es:[bx],ah
        jmp     boundary
pop_bc:
        mov     di,offset zc
        jmp     pop_word
pop_de:
        mov     di,offset ze
        jmp     pop_word
pop_af:
        mov     di,offset zf8
pop_word:
        call    pop16
        mov     [di],ax
        jmp     boundary
; Absolute and indirect loads. WZ follows the Z80's address latch.
store_a_bc:
        mov     bx,word ptr zc
        jmp     store_a
store_a_de:
        mov     bx,word ptr ze
        jmp     store_a
store_a_abs:
        call    fetch16
        mov     bx,ax
store_a:
        mov     al,za
        mov     es:[bx],al
        inc     bx
        mov     bh,al
        mov     zwz,bx
        jmp     boundary
load_a_bc:
        mov     bx,word ptr zc
        jmp     load_a
load_a_de:
        mov     bx,word ptr ze
        jmp     load_a
load_a_abs:
        call    fetch16
        mov     bx,ax
load_a:
        mov     al,es:[bx]
        mov     za,al
        inc     bx
        mov     zwz,bx
        jmp     boundary
load_hl_abs:
        call    fetch16
        mov     bx,ax
        call    read16
        mov     [di],ax
        jmp     hl_latch
store_hl_abs:
        call    fetch16
        mov     bx,ax
        mov     ax,[di]
        call    write16
hl_latch:
        cmp     di,offset zl
        je      address_plus_one
        jmp     boundary        ; indexed absolute loads preserve WZ in the reference
address_plus_one:
        inc     bx
        mov     zwz,bx
        jmp     boundary
ld_sp_hl:
        mov     ax,[di]
        mov     zsp,ax
        jmp     boundary
exchange_stack:
        mov     bx,zsp
        call    read16
        mov     zwz,ax
        xchg    ax,[di]
        call    write16
        jmp     boundary
exchange_de_hl:
        mov     ax,word ptr ze
        xchg    ax,word ptr zl
        mov     word ptr ze,ax
        jmp     boundary
exchange_af:
        mov     ax,word ptr zf8
        xchg    ax,af_alt
        mov     word ptr zf8,ax
        jmp     boundary
exchange_bank:
        mov     ax,word ptr zc
        xchg    ax,bc_alt
        mov     word ptr zc,ax
        mov     ax,word ptr ze
        xchg    ax,de_alt
        mov     word ptr ze,ax
        mov     ax,word ptr zl
        xchg    ax,hl_alt
        mov     word ptr zl,ax
        jmp     boundary

; 16-bit arithmetic proceeds low then high, so host AF describes the
; carry from bit 11 and OF describes signed overflow of the whole word.
add_pair:
        call    pairptr
        mov     cx,[bx]
        mov     ax,[di]
        mov     zwz,ax
        inc     zwz
        add     al,cl
        adc     ah,ch
        mov     [di],ax
        mov     ch,ah
        lahf
        and     ah,11h
        and     ch,28h
        or      ah,ch
        and     zf8,0c4h
        or      zf8,ah
        jmp     boundary
adc_pair:
        call    pairptr
        mov     cx,[bx]
        mov     ax,word ptr zl
        mov     zwz,ax
        inc     zwz
        mov     dh,zf8
        shr     dh,1
        mov     dh,0
        adc     al,cl
        adc     ah,ch
        jmp     save_pair_flags
sbc_pair:
        call    pairptr
        mov     cx,[bx]
        mov     ax,word ptr zl
        mov     zwz,ax
        inc     zwz
        mov     dh,zf8
        shr     dh,1
        mov     dh,2
        sbb     al,cl
        sbb     ah,ch
save_pair_flags:
        mov     word ptr zl,ax
        mov     ch,ah
        call    arith_flags
        cmp     word ptr zl,0
        je      word_zero
        and     zf8,0bfh
word_zero:
        jmp     boundary

rotate_a:
        mov     al,za
        mov     bl,dl
        and     bx,18h
        shr     bx,1
        shr     bx,1
        mov     ah,zf8
        shr     ah,1
        jmp     word ptr rotatab[bx]
rotatab dw      acc_rlc,acc_rrc,acc_rl,acc_rr
acc_rlc:
        rol     al,1
        jmp     rotate_a_done
acc_rrc:
        ror     al,1
        jmp     rotate_a_done
acc_rl:
        rcl     al,1
        jmp     rotate_a_done
acc_rr:
        rcr     al,1
rotate_a_done:
        mov     za,al
        mov     ah,0
        adc     ah,0
        and     zf8,0c4h
        or      zf8,ah
        jmp     acc_xy
complement:
        not     za
        and     zf8,0c5h
        or      zf8,12h
        jmp     acc_xy
scf_guest:
        and     zf8,0c4h
        or      zf8,1
        jmp     acc_xy
ccf_guest:
        mov     al,zf8
        and     zf8,0c4h
        test    al,1
        jz      scf_guest
        or      zf8,10h
acc_xy:
        mov     al,za
        and     al,28h
        or      zf8,al
        jmp     boundary
daa_guest:
        mov     al,za
        mov     cl,al
        and     cl,15
        mov     dh,zf8
        and     dh,3
        xor     ch,ch
        cmp     cl,9
        ja      daa_low
        test    zf8,10h
        jz      daa_high
daa_low:
        mov     ch,6
daa_high:
        cmp     al,99h
        ja      daa_sixty
        test    dh,1
        jz      daa_apply
daa_sixty:
        or      dh,1
        or      ch,60h
daa_apply:
        test    dh,2
        jnz     daa_sub
        cmp     cl,9
        jbe     daa_add
        or      dh,10h
daa_add:
        add     al,ch
        jmp     logic_save
daa_sub:
        cmp     cl,6
        jae     daa_subtract
        test    zf8,10h
        jz      daa_subtract
        or      dh,10h
daa_subtract:
        sub     al,ch
        jmp     logic_save

disable_int:
        mov     ziff,0
        jmp     boundary
enable_int:
        mov     ziff,1
        jmp     boundary
input_imm:
        inc     si
        mov     ah,za
        or      ah,1
        xor     al,al
        mov     zwz,ax
        mov     za,0ffh
        jmp     boundary
output_imm:
        mov     al,es:[si]
        inc     si
        xor     ah,ah
        inc     ax
        or      ah,za
        mov     zwz,ax
        jmp     boundary

; CB encodes rotate/shift, BIT, RES and SET in its upper two bits.
; Save the effective address once. Indexed non-BIT forms may also copy
; the memory result into an ordinary (unprefixed) register.
cb_prefix:
        cmp     di,offset zl
        jne     cb_index
        inc     bp
        mov     dl,es:[si]
        inc     si
        mov     bl,dl
        and     bx,7
        cmp     bl,6
        je      cb_hl
        call    regptr
        mov     al,[bx]
        mov     di,0            ; register destination
        jmp     cb_operand
cb_hl:
        mov     bx,word ptr zl
        mov     di,1            ; (HL) destination
        jmp     cb_memory
cb_index:
        call    indirect
        mov     dl,es:[si]
        inc     si
        mov     di,2            ; indexed destination
cb_memory:
        mov     al,es:[bx]
cb_operand:
        push    bx
        mov     cl,dl
        shr     cl,1
        shr     cl,1
        shr     cl,1
        and     cl,7
        cmp     dl,40h
        jb      cb_rotate
        mov     ch,1
        shl     ch,cl
        cmp     dl,80h
        jb      cb_test
        cmp     dl,0c0h
        jae     cb_set
        not     ch
        and     al,ch
        jmp     cb_store
cb_set:
        or      al,ch
        jmp     cb_store
cb_test:
        mov     ah,zf8
        and     ah,1
        or      ah,10h
        test    al,ch
        jnz     cb_nonzero
        or      ah,44h
        jmp     cb_xy
cb_nonzero:
        and     ch,80h
        or      ah,ch
cb_xy:
        or      di,di
        jz      cb_xy_reg
        mov     al,byte ptr zwz+1
cb_xy_reg:
        and     al,28h
        or      ah,al
        mov     zf8,ah
        pop     bx
        jmp     boundary
cb_rotate:
        xor     bh,bh
        mov     bl,cl
        shl     bx,1
        mov     ah,zf8
        shr     ah,1
        jmp     word ptr cb_rotate_tab[bx]
cb_rotate_tab dw cb_rlc,cb_rrc,cb_rl,cb_rr,cb_sla,cb_sra,cb_sll,cb_srl
cb_rlc:
        rol     al,1
        jmp     cb_flags
cb_rrc:
        ror     al,1
        jmp     cb_flags
cb_rl:
        rcl     al,1
        jmp     cb_flags
cb_rr:
        rcr     al,1
        jmp     cb_flags
cb_sla:
        shl     al,1
        jmp     cb_flags
cb_sra:
        sar     al,1
        jmp     cb_flags
cb_sll:
        shl     al,1
        inc     al              ; set bit zero, preserve carry
        jmp     cb_flags
cb_srl:
        shr     al,1
cb_flags:
        mov     dh,0
        adc     dh,0
        call    logic_flags
cb_store:
        pop     bx
        or      di,di
        jz      cb_store_reg
        mov     es:[bx],al
        cmp     di,2
        jne     cb_done
        mov     bl,dl
        and     bx,7
        cmp     bl,6
        je      cb_done
        mov     di,offset zl
        call    regptr
cb_store_reg:
        mov     [bx],al
cb_done:
        jmp     boundary
; ED instructions ignore an earlier DD/FD. Port reads return FFh,
; port writes are discarded, as on the original RUNZ80 virtual machine.
ed_prefix:
        inc     bp
        mov     di,offset zl
        mov     dl,es:[si]
        inc     si
        mov     bl,dl
        xor     bh,bh
        cmp     bl,40h
        jb      ed_unknown
        cmp     bl,80h
        jae     ed_block
        sub     bl,40h
        shl     bx,1
        jmp     word ptr edtable[bx]
ed_block:
        cmp     bl,0a0h
        jb      ed_unknown
        cmp     bl,0bbh
        ja      ed_unknown
        sub     bl,0a0h
        shl     bx,1
        jmp     word ptr blocktab[bx]
ed_unknown:
        xor     ah,ah
        mov     al,dl
        push    es
        push    ds
        pop     es
        push    ax
        call    near ptr unknown_ed_
        add     sp,2
        pop     es
        jmp     boundary
        extrn   unknown_ed_:near

neg_guest:
        mov     al,0
        mov     dh,2
        sub     al,za
        jmp     arith_save
ld_i_a:
        mov     al,za
        mov     zi,al
        jmp     boundary
ld_r_a:
        mov     al,za
        mov     bp,ax
        and     al,80h
        mov     zr_top,al
        jmp     boundary
ld_a_i:
        mov     al,zi
        jmp     special_to_a
ld_a_r:
        mov     ax,bp
        and     al,7fh
        or      al,zr_top
special_to_a:
        mov     za,al
        or      al,al
        lahf
        and     ah,0c0h
        and     zf8,29h
        or      zf8,ah
        cmp     ziff,0
        je      special_done
        or      zf8,4
special_done:
        jmp     boundary
ed_store:
        call    pairptr
        mov     cx,[bx]
        call    fetch16
        mov     bx,ax
        mov     ax,cx
        call    write16
        jmp     address_plus_one
ed_load:
        call    fetch16
        mov     bx,ax
        call    read16
        inc     bx
        mov     zwz,bx
        call    pairptr
        mov     [bx],ax
        jmp     boundary
ed_input:
        call    destnum
        cmp     bl,6
        je      ed_in_flags
        call    regptr
        mov     byte ptr [bx],0ffh
ed_in_flags:
        and     zf8,29h
        or      zf8,84h         ; FF is negative and has even parity
        cmp     dl,78h
        jne     special_done
ed_port_wz:
        mov     bx,word ptr zc
        jmp     address_plus_one

rotate_digits:
        mov     bx,word ptr zl
        mov     dh,es:[bx]
        mov     al,za
        mov     ah,al
        mov     cl,4
        cmp     dl,67h
        jne     digits_left
        shl     ah,cl
        mov     ch,dh
        shr     dh,cl
        or      dh,ah
        jmp     digits_save
digits_left:
        and     ah,15
        mov     ch,dh
        shr     ch,cl
        shl     dh,cl
        or      dh,ah
digits_save:
        and     al,0f0h
        and     ch,15
        or      al,ch
        mov     za,al
        mov     es:[bx],dh
        mov     dh,zf8
        and     dh,1
        call    logic_flags
        jmp     address_plus_one

; Copy BC-1 bytes together when intermediate repeats cannot enter a service
; gate or overwrite either byte of the ED instruction. Let the ordinary last
; iteration compute flags from the byte actually copied, even with overlap.
block_repeat:
        ifndef  SINGLE          ; single-step returns after each Z80 iteration
        mov     cx,word ptr zc
        dec     cx
        jcxz    block_move
        mov     bx,si
        sub     bx,2            ; PC on each repeat (DD/FD is not repeated)
        cmp     bx,bdos_gate
        jae     block_move
        mov     di,word ptr ze
        sub     bx,di
        test    dl,8
        jnz     repeat_back
        inc     bx              ; forward distance from DE to the second byte
        cmp     bx,cx
        jbe     block_move
        cld
        jmp     repeat_copy
repeat_back:
        neg     bx              ; backward distance from DE to the first byte
        cmp     bx,cx
        jbe     block_move
        std
repeat_copy:
        add     bp,cx           ; two opcode fetches for every skipped repeat
        add     bp,cx
        mov     zwz,si
        dec     zwz             ; WZ after the penultimate iteration
        push    si
        mov     si,word ptr zl
        push    ds
        push    es
        pop     ds              ; both ends of MOVSB are in guest memory
        rep     movsb
        cld
        pop     ds
        mov     word ptr zl,si
        mov     word ptr ze,di
        mov     word ptr zc,1
        pop     si
        endif
block_move:
        mov     bx,word ptr zl
        mov     al,es:[bx]
        mov     bx,word ptr ze
        mov     es:[bx],al
        add     al,za
        call    block_xy
        and     zf8,0c1h
        or      zf8,ah
        call    block_delta
        add     word ptr zl,cx
        add     word ptr ze,cx
        dec     word ptr zc
        jz      block_done
        or      zf8,4
        test    dl,10h
        jz      block_done
block_again:
        sub     si,2
        mov     zwz,si
        inc     zwz
block_done:
        jmp     boundary
block_delta:
        mov     cx,1
        test    dl,8
        jz      delta_done
        neg     cx
delta_done:
        ret
block_xy:
        ; X from bit 3, Y from bit 1 of the adjusted byte.
        mov     ah,al
        and     ah,8
        and     al,2
        mov     cl,4
        shl     al,cl
        or      ah,al
        ret
block_compare:
        mov     bx,word ptr zl
        mov     dh,zf8
        and     dh,1
        mov     al,za
        sub     al,es:[bx]
        lahf
        and     ah,0d0h
        or      ah,dh
        or      ah,2
        mov     zf8,ah
        test    ah,10h
        jz      compare_xy
        dec     al
compare_xy:
        call    block_xy
        or      zf8,ah
        call    block_delta
        add     zwz,cx
        add     word ptr zl,cx
        dec     word ptr zc
        jz      compare_finish
        or      zf8,4
        test    dl,10h
        jz      block_done
        test    zf8,40h
        jnz     compare_finish
        test    dl,8
        jz      block_again
        sub     si,2
        jmp     boundary
compare_finish:
        test    dl,10h
        jz      block_done
        inc     zwz
        jmp     boundary
block_io:
        mov     bx,word ptr zl
        test    dl,1
        jnz     block_io_count
        mov     byte ptr es:[bx],0ffh
block_io_count:
        call    block_delta
        add     word ptr zl,cx
        or      zf8,2
        and     zf8,0bfh
        dec     zb
        jnz     io_wz
        or      zf8,40h
io_wz:
        mov     bx,word ptr zc
        inc     bx
        test    dl,8
        jz      io_repeat
        sub     bx,3            ; descending block I/O leaves BC-2 in WZ
io_repeat:
        mov     zwz,bx
        test    dl,10h
        jz      io_done
        cmp     zb,0
        je      io_done
        sub     si,2
io_done:
        jmp     boundary

; Opcode ranges are shown in hexadecimal, four entries per row.
optable equ this word
        dw      boundary,ld_bc_imm,store_a_bc,inc_bc    ; 00-03
        dw      incdec_b,incdec_b,ld_b_imm,rotate_a    ; 04-07
        dw      exchange_af,add_pair,load_a_bc,dec_bc    ; 08-0B
        dw      incdec_c,incdec_c,ld_c_imm,rotate_a    ; 0C-0F
        dw      djnz_guest,ld_de_imm,store_a_de,inc_de    ; 10-13
        dw      incdec_d,incdec_d,ld_d_imm,rotate_a    ; 14-17
        dw      jr_abs,add_pair,load_a_de,dec_de    ; 18-1B
        dw      incdec_e,incdec_e,ld_e_imm,rotate_a    ; 1C-1F
        dw      jr_nz,ld_hl_imm,store_hl_abs,inc_hl    ; 20-23
        dw      incdec_h,incdec_h,ld_h_imm,daa_guest    ; 24-27
        dw      jr_z,add_pair,load_hl_abs,dec_hl    ; 28-2B
        dw      incdec_l,incdec_l,ld_l_imm,complement    ; 2C-2F
        dw      jr_nc,ld_sp_imm,store_a_abs,inc_sp    ; 30-33
        dw      incdec_mem,incdec_mem,imm_to_mem,scf_guest    ; 34-37
        dw      jr_c,add_pair,load_a_abs,dec_sp    ; 38-3B
        dw      incdec_a,incdec_a,ld_a_imm,ccf_guest    ; 3C-3F
        dw      boundary,ld_b_c,ld_b_d,ld_b_e    ; 40-43
        dw      ld_b_h,ld_b_l,ld_b_mem,ld_b_a    ; 44-47
        dw      ld_c_b,boundary,ld_c_d,ld_c_e    ; 48-4B
        dw      ld_c_h,ld_c_l,ld_c_mem,ld_c_a    ; 4C-4F
        dw      ld_d_b,ld_d_c,boundary,ld_d_e    ; 50-53
        dw      ld_d_h,ld_d_l,ld_d_mem,ld_d_a    ; 54-57
        dw      ld_e_b,ld_e_c,ld_e_d,boundary    ; 58-5B
        dw      ld_e_h,ld_e_l,ld_e_mem,ld_e_a    ; 5C-5F
        dw      ld_h_b,ld_h_c,ld_h_d,ld_h_e    ; 60-63
        dw      boundary,ld_h_l,ld_h_mem,ld_h_a    ; 64-67
        dw      ld_l_b,ld_l_c,ld_l_d,ld_l_e    ; 68-6B
        dw      ld_l_h,boundary,ld_l_mem,ld_l_a    ; 6C-6F
        dw      ld_mem_b,ld_mem_c,ld_mem_d,ld_mem_e    ; 70-73
        dw      ld_mem_h,ld_mem_l,halt_cpu,ld_mem_a    ; 74-77
        dw      ld_a_b,ld_a_c,ld_a_d,ld_a_e    ; 78-7B
        dw      ld_a_h,ld_a_l,ld_a_mem,boundary    ; 7C-7F
        dw      add_b,add_c,add_d,add_e    ; 80-83
        dw      add_h,add_l,add_mem,add_a    ; 84-87
        dw      adc_b,adc_c,adc_d,adc_e    ; 88-8B
        dw      adc_h,adc_l,adc_mem,adc_a    ; 8C-8F
        dw      sub_b,sub_c,sub_d,sub_e    ; 90-93
        dw      sub_h,sub_l,sub_mem,sub_a    ; 94-97
        dw      sbc_b,sbc_c,sbc_d,sbc_e    ; 98-9B
        dw      sbc_h,sbc_l,sbc_mem,sbc_a    ; 9C-9F
        dw      and_b,and_c,and_d,and_e    ; A0-A3
        dw      and_h,and_l,and_mem,and_a    ; A4-A7
        dw      xor_b,xor_c,xor_d,xor_e    ; A8-AB
        dw      xor_h,xor_l,xor_mem,xor_a    ; AC-AF
        dw      or_b,or_c,or_d,or_e    ; B0-B3
        dw      or_h,or_l,or_mem,or_a    ; B4-B7
        dw      cp_b,cp_c,cp_d,cp_e    ; B8-BB
        dw      cp_h,cp_l,cp_mem,cp_a    ; BC-BF
        dw      ret_nz,pop_bc,jp_nz,jp_abs    ; C0-C3
        dw      call_nz,push_bc,add_imm,restart    ; C4-C7
        dw      ret_z,ret_guest,jp_z,cb_prefix    ; C8-CB
        dw      call_z,call_abs,adc_imm,restart    ; CC-CF
        dw      ret_nc,pop_de,jp_nc,output_imm    ; D0-D3
        dw      call_nc,push_de,sub_imm,restart    ; D4-D7
        dw      ret_c,exchange_bank,jp_c,input_imm    ; D8-DB
        dw      call_c,use_ix,sbc_imm,restart    ; DC-DF
        dw      ret_po,pop_word,jp_po,exchange_stack    ; E0-E3
        dw      call_po,push_hl,and_imm,restart    ; E4-E7
        dw      ret_pe,jp_pair,jp_pe,exchange_de_hl    ; E8-EB
        dw      call_pe,ed_prefix,xor_imm,restart    ; EC-EF
        dw      ret_p,pop_af,jp_p,disable_int    ; F0-F3
        dw      call_p,push_af,or_imm,restart    ; F4-F7
        dw      ret_m,ld_sp_hl,jp_m,enable_int    ; F8-FB
        dw      call_m,use_iy,cp_imm,restart    ; FC-FF

; Opcode ranges are shown in hexadecimal, four entries per row.
edtable equ this word
        dw      ed_input,boundary,sbc_pair,ed_store    ; 40-43
        dw      neg_guest,ret_guest,boundary,ld_i_a    ; 44-47
        dw      ed_input,boundary,adc_pair,ed_load    ; 48-4B
        dw      neg_guest,ret_guest,ed_unknown,ld_r_a    ; 4C-4F
        dw      ed_input,boundary,sbc_pair,ed_store    ; 50-53
        dw      neg_guest,ret_guest,boundary,ld_a_i    ; 54-57
        dw      ed_input,boundary,adc_pair,ed_load    ; 58-5B
        dw      neg_guest,ret_guest,boundary,ld_a_r    ; 5C-5F
        dw      ed_input,boundary,sbc_pair,ed_store    ; 60-63
        dw      neg_guest,ret_guest,boundary,rotate_digits    ; 64-67
        dw      ed_input,boundary,adc_pair,ed_load    ; 68-6B
        dw      neg_guest,ret_guest,ed_unknown,rotate_digits    ; 6C-6F
        dw      ed_input,boundary,sbc_pair,ed_store    ; 70-73
        dw      neg_guest,ret_guest,boundary,ed_unknown    ; 74-77
        dw      ed_input,ed_port_wz,adc_pair,ed_load    ; 78-7B
        dw      neg_guest,ret_guest,boundary,ed_unknown    ; 7C-7F

; Opcode ranges are shown in hexadecimal, four entries per row.
blocktab equ this word
        dw      block_move,block_compare,block_io,block_io    ; A0-A3
        dw      ed_unknown,ed_unknown,ed_unknown,ed_unknown    ; A4-A7
        dw      block_move,block_compare,block_io,block_io    ; A8-AB
        dw      ed_unknown,ed_unknown,ed_unknown,ed_unknown    ; AC-AF
        dw      block_repeat,block_compare,block_io,block_io    ; B0-B3
        dw      ed_unknown,ed_unknown,ed_unknown,ed_unknown    ; B4-B7
        dw      block_repeat,block_compare,block_io,block_io    ; B8-BB
codeseg ends
        end
