; Copy one record in the current drive/user. Two instances block between
; read and write, using identical guest addresses and independent FCBs.
        org     100h
        lxi     d,buffer
        mvi     c,26
        call    5
        lxi     d,source
        mvi     c,15
        call    5
        cpi     0ffh
        jz      failed
        lxi     d,source
        mvi     c,20
        call    5
        ora     a
        jnz     failed
        lxi     d,dest
        mvi     c,22
        call    5
        cpi     0ffh
        jz      failed
        lxi     d,waiting
        mvi     c,9
        call    5
        mvi     c,1
        call    5
        lxi     d,dest
        mvi     c,21
        call    5
        ora     a
        jnz     failed
        lxi     d,dest
        mvi     c,16
        call    5
        cpi     0ffh
        jz      failed
        lxi     d,source
        mvi     c,16
        call    5
        cpi     0ffh
        jz      failed
        lxi     d,done
        jmp     message
failed: lxi     d,error
message:mvi     c,9
        call    5
        jmp     0
waiting:db      'RECORD READY',13,10,'$'
done:   db      'RECORD CLOSED',13,10,'$'
error:  db      'FCB ERROR',13,10,'$'
source: db      0,'INPUT   DAT'
        ds      24
dest:   db      0,'OUTPUT  DAT'
        ds      24
buffer: ds      128
        db      0
        end
