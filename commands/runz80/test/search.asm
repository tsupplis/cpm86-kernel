; Enumerate FIND?.KEY using the default FCB and a non-default directory DMA.
; Check the returned slot in the 128-byte sector, independent of entry order.
        org     100h
        lxi     d,sector
        mvi     c,26
        call    5
        lxi     d,005ch
        mvi     c,17
        call    5
entry:  cpi     4
        jnc     fail
        rlc
        rlc
        rlc
        rlc
        rlc                     ; slot * 32
        mov     e,a
        mvi     d,0
        lxi     h,sector+5      ; digit in FIND1 or FIND2
        dad     d
        mov     a,m
        sui     '0'
        cpi     1
        jz      found
        cpi     2
        jnz     fail
found:  mov     b,a             ; 1 and 2 double as distinct mask bits
        lda     seen
        ana     b
        jnz     fail
        lda     seen
        ora     b
        sta     seen
        lxi     d,0ffffh        ; search next has no FCB argument
        mvi     c,18
        call    5
        cpi     0ffh
        jnz     entry
        lda     seen
        cpi     3
        jnz     fail
        lxi     d,ok
report: mvi     c,9
        call    5
        jmp     0
fail:   lxi     d,error
        jmp     report
seen:   db      0
ok:     db      'DIRECTORY SEARCH OK',13,10,'$'
error:  db      'DIRECTORY SEARCH FAILED',13,10,'$'
sector: ds      128
        end
