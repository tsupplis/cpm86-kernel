; RUNZ80 - Z80 instruction interpreter for 8086/8088 hosts.
; DS addresses the fixed, process-private state. ES addresses guest RAM;
; SI is the guest PC. BP holds the low seven refresh-counter bits.
; DI selects the active HL, IX or IY pair.
; The native stack is used only for interpreter calls and temporaries.
; Translated from the CCP/M port of superzazu/z80 (see LICENSE.md).
;
; The public state prefix matches guest_cpu_t in guest.h. Each adjacent
; low/high pair is also accessible as a word. Remaining fields are private.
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
        cmp     si,0f900h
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
        je      service         ; ZF still reflects the comparison with F900h
        cmp     si,0f950h
        jb      fetch
        cmp     si,0f961h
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

; Source register in opcode bits 0..2; destination in bits 3..5.
source8:
        mov     bl,dl
        and     bx,7
        cmp     bl,6
        je      read_indirect
        call    regptr
        mov     al,[bx]
        ret
read_indirect:
        call    indirect
        mov     al,es:[bx]
        ret
destnum:
        mov     bl,dl
        shr     bl,1
        shr     bl,1
        shr     bl,1
        and     bx,7
        ret

ld_reg:
        mov     al,dl
        and     al,7
        cmp     al,6
        je      ld_from_mem
        call    destnum
        cmp     bl,6
        je      ld_to_mem
        call    source8
        call    destnum
        call    regptr
        mov     [bx],al
        jmp     boundary
ld_from_mem:
        call    read_indirect
        mov     di,offset zl    ; LD H/L,(IX+d) uses real H/L
        call    destnum
        call    regptr
        mov     [bx],al
        jmp     boundary
ld_to_mem:
        call    indirect
        mov     cx,bx
        mov     di,offset zl    ; LD (IX+d),H/L uses real H/L
        call    source8
        mov     bx,cx
        mov     es:[bx],al
        jmp     boundary
ld_imm8:
        call    destnum
        cmp     bl,6
        je      imm_to_mem
        call    regptr
        mov     al,es:[si]
        inc     si
        mov     [bx],al
        jmp     boundary
imm_to_mem:
        call    indirect        ; displacement precedes the immediate byte
        mov     al,es:[si]
        inc     si
        mov     es:[bx],al
        jmp     boundary
ld_pair:
        call    pairptr
        call    fetch16
        mov     [bx],ax
        jmp     boundary
inc_pair:
        call    pairptr
        inc     word ptr [bx]
        jmp     boundary
dec_pair:
        call    pairptr
        dec     word ptr [bx]
        jmp     boundary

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

; These opcodes identify both operands directly in the dispatch table.
or_a:
        mov     al,za
        xor     dh,dh
        call    logic_flags
        jmp     boundary
cp_imm:
        mov     cl,es:[si]
        inc     si
        mov     al,za
        jmp     op_cp
load_a_mem:
        call    indirect        ; (HL) or the signed IX/IY displacement
        mov     al,es:[bx]
        mov     za,al
        jmp     boundary
alu_reg:
        call    source8
        jmp     alu_select
alu_imm:
        mov     al,es:[si]
        inc     si
alu_select:
        mov     cl,al
        mov     al,za
        mov     bl,dl
        and     bx,38h
        shr     bx,1
        shr     bx,1
        xor     dh,dh
        jmp     word ptr alutab[bx]
alutab  dw      op_add,op_adc,op_sub,op_sbc,op_and,op_xor,op_or,op_cp
op_adc:
        mov     ah,zf8
        shr     ah,1
        adc     al,cl
        jmp     arith_save
op_add:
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
        xor     al,cl
        jmp     logic_save
op_or:
        or      al,cl
logic_save:
        mov     za,al
        call    logic_flags
        jmp     boundary

incdec:
        call    destnum
        cmp     bl,6
        je      incdec_mem
        call    regptr
        mov     al,[bx]
        call    incdec_flags
        mov     [bx],al
        jmp     boundary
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

; TEST returns ZF clear when the encoded condition is true.
condition:
        call    destnum
        mov     al,bl
        shr     bx,1
        mov     ah,condmask[bx]
        test    zf8,ah
        jz      cond_clear
        and     al,1
        ret
cond_clear:
        xor     al,1
        and     al,1
        ret
condmask db     40h,1,4,80h
jp_cond:
        call    fetch16
        mov     zwz,ax
        push    ax
        call    condition
        pop     ax
        jz      jp_skip
        mov     si,ax
jp_skip:
        jmp     boundary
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
        jmp     boundary
call_cond:
        call    fetch16
        mov     zwz,ax
        push    ax
        call    condition
        pop     ax
        jz      jp_skip
        jmp     call_ax
call_abs:
        call    fetch16
call_ax:
        mov     zwz,ax
        xchg    ax,si           ; branch to the target and push the return PC
        jmp     push_word
restart:
        mov     al,dl
        and     ax,38h
        jmp     call_ax
ret_z:
        test    zf8,40h
        jnz     ret_guest
        jmp     boundary
ret_nc:
        test    zf8,1
        jz      ret_guest
        jmp     boundary
ret_cond:
        call    condition
        jz      jp_skip
ret_guest:
        call    pop16
        jmp     jump_ax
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
inc_hl:
        inc     word ptr [di]
        jmp     boundary
dec_hl:
        dec     word ptr [di]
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
        cmp     bx,0f900h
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
        dw      boundary,ld_pair,store_a_bc,inc_pair    ; 00-03
        dw      incdec,incdec,ld_imm8,rotate_a    ; 04-07
        dw      exchange_af,add_pair,load_a_bc,dec_pair    ; 08-0B
        dw      incdec,incdec,ld_imm8,rotate_a    ; 0C-0F
        dw      djnz_guest,ld_pair,store_a_de,inc_pair    ; 10-13
        dw      incdec,incdec,ld_imm8,rotate_a    ; 14-17
        dw      jr_abs,add_pair,load_a_de,dec_pair    ; 18-1B
        dw      incdec,incdec,ld_imm8,rotate_a    ; 1C-1F
        dw      jr_nz,ld_pair,store_hl_abs,inc_hl    ; 20-23
        dw      incdec,incdec,ld_imm8,daa_guest    ; 24-27
        dw      jr_z,add_pair,load_hl_abs,dec_hl    ; 28-2B
        dw      incdec,incdec,ld_imm8,complement    ; 2C-2F
        dw      jr_nc,ld_pair,store_a_abs,inc_pair    ; 30-33
        dw      incdec,incdec,ld_imm8,scf_guest    ; 34-37
        dw      jr_c,add_pair,load_a_abs,dec_pair    ; 38-3B
        dw      incdec,incdec,ld_imm8,ccf_guest    ; 3C-3F
        dw      ld_reg,ld_reg,ld_reg,ld_reg    ; 40-43
        dw      ld_reg,ld_reg,ld_reg,ld_reg    ; 44-47
        dw      ld_reg,ld_reg,ld_reg,ld_reg    ; 48-4B
        dw      ld_reg,ld_reg,ld_reg,ld_reg    ; 4C-4F
        dw      ld_reg,ld_reg,ld_reg,ld_reg    ; 50-53
        dw      ld_reg,ld_reg,ld_reg,ld_reg    ; 54-57
        dw      ld_reg,ld_reg,ld_reg,ld_reg    ; 58-5B
        dw      ld_reg,ld_reg,ld_reg,ld_reg    ; 5C-5F
        dw      ld_reg,ld_reg,ld_reg,ld_reg    ; 60-63
        dw      ld_reg,ld_reg,ld_reg,ld_reg    ; 64-67
        dw      ld_reg,ld_reg,ld_reg,ld_reg    ; 68-6B
        dw      ld_reg,ld_reg,ld_reg,ld_reg    ; 6C-6F
        dw      ld_reg,ld_reg,ld_reg,ld_reg    ; 70-73
        dw      ld_reg,ld_reg,halt_cpu,ld_reg    ; 74-77
        dw      ld_reg,ld_reg,ld_reg,ld_reg    ; 78-7B
        dw      ld_reg,ld_reg,load_a_mem,ld_reg    ; 7C-7F
        dw      alu_reg,alu_reg,alu_reg,alu_reg    ; 80-83
        dw      alu_reg,alu_reg,alu_reg,alu_reg    ; 84-87
        dw      alu_reg,alu_reg,alu_reg,alu_reg    ; 88-8B
        dw      alu_reg,alu_reg,alu_reg,alu_reg    ; 8C-8F
        dw      alu_reg,alu_reg,alu_reg,alu_reg    ; 90-93
        dw      alu_reg,alu_reg,alu_reg,alu_reg    ; 94-97
        dw      alu_reg,alu_reg,alu_reg,alu_reg    ; 98-9B
        dw      alu_reg,alu_reg,alu_reg,alu_reg    ; 9C-9F
        dw      alu_reg,alu_reg,alu_reg,alu_reg    ; A0-A3
        dw      alu_reg,alu_reg,alu_reg,alu_reg    ; A4-A7
        dw      alu_reg,alu_reg,alu_reg,alu_reg    ; A8-AB
        dw      alu_reg,alu_reg,alu_reg,alu_reg    ; AC-AF
        dw      alu_reg,alu_reg,alu_reg,alu_reg    ; B0-B3
        dw      alu_reg,alu_reg,alu_reg,or_a    ; B4-B7
        dw      alu_reg,alu_reg,alu_reg,alu_reg    ; B8-BB
        dw      alu_reg,alu_reg,alu_reg,alu_reg    ; BC-BF
        dw      ret_cond,pop_bc,jp_cond,jp_abs    ; C0-C3
        dw      call_cond,push_bc,alu_imm,restart    ; C4-C7
        dw      ret_z,ret_guest,jp_cond,cb_prefix    ; C8-CB
        dw      call_cond,call_abs,alu_imm,restart    ; CC-CF
        dw      ret_nc,pop_de,jp_cond,output_imm    ; D0-D3
        dw      call_cond,push_de,alu_imm,restart    ; D4-D7
        dw      ret_cond,exchange_bank,jp_cond,input_imm    ; D8-DB
        dw      call_cond,use_ix,alu_imm,restart    ; DC-DF
        dw      ret_cond,pop_word,jp_cond,exchange_stack    ; E0-E3
        dw      call_cond,push_hl,alu_imm,restart    ; E4-E7
        dw      ret_cond,jp_pair,jp_cond,exchange_de_hl    ; E8-EB
        dw      call_cond,ed_prefix,alu_imm,restart    ; EC-EF
        dw      ret_cond,pop_af,jp_cond,disable_int    ; F0-F3
        dw      call_cond,push_af,alu_imm,restart    ; F4-F7
        dw      ret_cond,ld_sp_hl,jp_cond,enable_int    ; F8-FB
        dw      call_cond,use_iy,cp_imm,restart    ; FC-FF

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
