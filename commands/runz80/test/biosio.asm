; Call the guest BIOS via the warm-boot vector in page zero.
        org     100h
        lxi     d,ready
        mvi     c,9
        call    5
        lxi     d,3             ; CONST, one slot after WBOOT
poll:   call    bios
        ora     a
        jz      poll
        cpi     0ffh
        jnz     failed
        call    bios            ; status must leave the character queued
        cpi     0ffh
        jnz     failed
        lxi     d,6             ; CONIN
        call    bios
        cpi     'k'
        jnz     failed
        lxi     d,9             ; CONOUT takes its argument in C
        mvi     c,'X'
        call    bios
        lxi     d,42            ; LISTST
        call    bios
        ora     a
        jz      done
        cpi     0ffh
        jnz     failed
done:   lxi     d,ok
report: mvi     c,9
        call    5
        jmp     0
failed: lxi     d,error
        jmp     report
bios:   lhld    1
        dad     d
        pchl
ready:  db      'BIOS INPUT READY',13,10,'$'
ok:     db      ' BIOS OK',13,10,'$'
error:  db      'BIOS ERROR',13,10,'$'
        end
