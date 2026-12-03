; Discover the BIOS through WBOOT. Direct disk calls must fail without
; touching media. Jump to the cold-boot slot to return to the shell.
        org     100h
        lxi     d,24            ; SELDSK, relative to WBOOT
        call    bios
        mov     a,h
        ora     l
        jnz     fail
        lxi     d,36            ; READ
        call    bios
        cpi     1
        jnz     fail
        lxi     d,39            ; WRITE
        call    bios
        cpi     1
        jnz     fail
        lxi     d,45            ; SECTRAN
        call    bios
        mov     a,h
        ora     l
        jnz     fail
        lxi     d,ok
        mvi     c,9
        call    5
        lxi     d,0fffdh        ; BOOT = WBOOT - 3
bios:   lhld    1
        dad     d
        pchl
fail:   lxi     d,bad
        mvi     c,9
        call    5
        jmp     0
ok:     db      'BIOS DISK OK',13,10,'$'
bad:    db      'BIOS DISK FAILED',13,10,'$'
        end
