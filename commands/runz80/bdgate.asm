; RUNZ80 - call native CP/M-86 BDOS from the Aztec small-model backend.
; Near C arguments: function, parameter, segment, near union REGS *result.
; DS:DX addresses the caller-selected buffer. BDOS 52 and disk table
; queries return far pointers in ES:BX. Save ES before restoring C segments.

reg_ax  equ     0               ; Aztec union REGS word offsets
reg_bx  equ     2
reg_es  equ     14

codeseg segment para public 'code'
        assume  cs:codeseg
        public  bdgate_
bdgate_ proc near
        push    bp
        mov     bp,sp
        push    si
        push    di
        push    ds
        push    es
        mov     cx,[bp+4]
        mov     dx,[bp+6]
        mov     ax,[bp+8]
        mov     ds,ax
        mov     es,ax
        xor     ax,ax           ; same input registers as a cleared union REGS
        xor     bx,bx
        xor     si,si
        xor     di,di
        push    bp              ; recover the C frame even if BDOS changes BP
        int     0e0h
        pop     bp
        mov     cx,es
        pop     es
        pop     ds
        mov     si,[bp+10]      ; result is a near pointer in the host segment
        mov     [si+reg_ax],ax
        mov     [si+reg_bx],bx
        mov     [si+reg_es],cx
        pop     di
        pop     si
        pop     bp
        ret
bdgate_ endp
codeseg ends
        end
