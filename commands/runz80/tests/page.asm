; Save page zero for host-side checks. Keep our FCB outside the page so
; the CP/M operations used to capture it do not overwrite the evidence.
        org     100h
        lda     0080h
        ora     a
        jnz     create
        mvi     a,'0'           ; separate result for the no-argument case
        sta     fcb+5
create: lxi     d,fcb
        mvi     c,22
        call    5
        cpi     0ffh
        jz      fail
        lxi     d,0
        call    record
        lxi     d,0080h
        call    record
        lxi     d,fcb
        mvi     c,16
        call    5
        cpi     0ffh
        jz      fail
        lda     0080h
        ora     a
        lxi     d,empty
        jz      report
        lxi     d,done
report: mvi     c,9
        call    5
        jmp     0
record: mvi     c,26
        call    5
        lxi     d,fcb
        mvi     c,21
        call    5
        ora     a
        jnz     fail
        ret
fail:   lxi     d,error
        jmp     report
fcb:    db      0,'PAGE1   DAT'
        ds      24
done:   db      'ARG PAGE SAVED',13,10,'$'
empty:  db      'EMPTY PAGE SAVED',13,10,'$'
error:  db      'PAGE WRITE ERROR',13,10,'$'
        end
