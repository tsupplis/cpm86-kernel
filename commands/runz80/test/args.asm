; Check the CP/M-80 base page on both direct and chained launch.
        org     100h
        lxi     h,005ch
        lxi     d,first
        mvi     b,12
        call    compare
        lxi     h,006ch
        lxi     d,second
        mvi     b,12
        call    compare
        lxi     h,0080h
        lxi     d,tail
        mvi     b,tailend-tail
        call    compare
        lxi     d,ok
report: mvi     c,9
        call    5
        jmp     0
compare:ldax    d
        cmp     m
        jnz     failed
        inx     d
        inx     h
        dcr     b
        jnz     compare
        ret
failed: lxi     d,error
        jmp     report
first:  db      1,'ONE     TXT'
second: db      2,'TWO     BIN'
tail:   db      tailend-tail-1,' A:ONE.TXT B:TWO.BIN'
tailend:
ok:     db      'BASE PAGE OK',13,10,'$'
error:  db      'BASE PAGE ERROR',13,10,'$'
        end
