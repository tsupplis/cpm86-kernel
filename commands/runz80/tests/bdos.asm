; Exercise non-file and file services on the disposable B: disk. Rename only
; the seeded file, then accept an edited line in a three-character buffer.
        org     100h
        mvi     e,05ah
        mvi     c,8
        call    5
        mvi     c,7
        call    5
        cpi     05ah
        jnz     fail
        lda     3
        cpi     05ah
        jnz     fail
        mvi     c,24            ; logged-in vector includes B:
        call    5
        ani     2
        jz      fail
        mvi     c,31            ; 320 KiB disk, 32 logical records per track
        call    5
        mov     a,m
        cpi     32
        jnz     fail
        mvi     c,27            ; first allocation block holds the directory
        call    5
        mov     a,m
        ani     80h
        jz      fail
        lxi     d,renfcb
        mvi     c,23
        call    5
        cpi     0ffh
        jz      fail
        lxi     d,attrs         ; set read-only on the renamed file
        mvi     c,30
        call    5
        cpi     0ffh
        jz      fail
        mvi     c,28            ; only the disposable B: disk
        call    5
        mvi     c,29
        call    5
        ani     2
        jz      fail
        lxi     d,2             ; reset drive B: and clear its R/O bit
        mvi     c,37
        call    5
        mvi     c,29
        call    5
        ani     2
        jnz     fail
        mvi     c,13            ; disk reset selects A:
        call    5
        mvi     c,25
        call    5
        ora     a
        jnz     fail
        mvi     e,1
        mvi     c,14
        call    5
        mvi     c,25
        call    5
        cpi     1
        jnz     fail
        mvi     e,1
        mvi     c,32
        call    5
        mvi     e,0ffh
        mvi     c,32
        call    5
        cpi     1
        jnz     fail
        mvi     e,0
        mvi     c,32
        call    5
        lxi     d,ready
        mvi     c,9
        call    5
        lxi     d,line
        mvi     c,10
        call    5
        lda     line+1
        cpi     2
        jnz     fail
        lhld    line+2
        mov     a,l
        cpi     'a'
        jnz     fail
        mov     a,h
        cpi     'c'
        jnz     fail
        lda     guard
        cpi     0a5h
        jnz     fail
        lxi     d,ok
report: mvi     c,9
        call    5
        jmp     0
fail:   lxi     d,bad
        jmp     report
renfcb: db      0,'BEFORE  DAT'
        ds      4
        db      0,'AFTER   DAT'
        ds      8
attrs:  db      0,'AFTER   ',0c4h,'AT'
        ds      24
line:   db      3,0,0,0,0
guard:  db      0a5h
ready:  db      'EDIT LINE NOW',13,10,'$'
ok:     db      'BDOS SERVICES OK',13,10,'$'
bad:    db      'BDOS SERVICES FAILED',13,10,'$'
        end
