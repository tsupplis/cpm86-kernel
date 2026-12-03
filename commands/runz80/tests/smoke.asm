; Z80-only guest. Check IX/IY, indexed CB, ED block copy, 16-bit carry,
; CP/M version and the warm-boot vector in a single short boot test.
        org     100h
        db      0ddh,21h        ; LD IX,source
        dw      source
        db      0fdh,21h        ; LD IY,dest
        dw      dest
        db      0ddh,36h,0,81h  ; LD (IX+0),81h
        db      0ddh,0cbh,0,6   ; RLC (IX+0) => 03h and carry
        jnc     fail
        lxi     h,source
        lxi     d,dest
        lxi     b,1
        db      0edh,0b0h       ; LDIR
        db      0fdh,7eh,0      ; LD A,(IY+0)
        cpi     3
        jnz     fail
        lxi     h,0ffffh
        lxi     d,1
        dad     d
        jnc     fail
        mov     a,h
        ora     l
        jnz     fail
        mvi     c,12
        call    5
        cpi     22h
        jnz     fail
        mov     a,h
        ora     a
        jnz     fail
        lxi     d,ok
        jmp     report
fail:   lxi     d,error
report: mvi     c,9
        call    5
        jmp     0
source: db      0
dest:   db      0
ok:     db      'Z80 SMOKE OK',13,10,'$'
error:  db      'Z80 SMOKE FAILED',13,10,'$'
        end
