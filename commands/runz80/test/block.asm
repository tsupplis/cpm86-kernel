; Exercise complete LDIR/LDDR instructions in the release interpreter.
        org     100h
        lxi     h,left
        lxi     d,left+1
        lxi     b,4
        mvi     a,28h
        sta     right           ; seed WZ high bits X/Y before the repeat
        xra     a
        stc                     ; S/Z/C preserved, X/Y from A + final byte
        db      0edh,0b0h       ; forward overlap propagates 02h
        push    psw
        pop     d
        lxi     h,left
        db      0cbh,46h        ; BIT 0,(HL) gets X/Y from WZ, now in page 1
        push    psw
        pop     h
        mov     a,l
        ani     28h
        jnz     fail
        mov     a,e
        cpi     61h             ; Z, Y and carry
        jnz     fail
        lda     left+4
        cpi     2
        jnz     fail

        lxi     h,right+4
        lxi     d,right+3
        lxi     b,4
        mvi     a,0fah
        db      0edh,4fh        ; LD R,A
        db      0edh,0b8h       ; backward overlap propagates A5h
        db      0edh,5fh        ; LD A,R: 4 x 2 fetches, then 2 more
        cpi     84h
        jnz     fail
        lda     right
        cpi     0a5h
        jnz     fail
        mov     a,b
        ora     c
        jnz     fail

        ; Copy through FFFFh into page zero. Restore the warm-boot vector.
        lxi     d,0ffffh
        lxi     b,3
        lhld    0
        push    h
        lxi     h,left
        db      0edh,0b0h
        lhld    0
        pop     d
        xchg
        shld    0
        mov     a,d
        cpi     2
        jnz     fail
        mov     a,e
        cpi     2
        jnz     fail

        ; BC=0 means 65536. The first write replaces ED with NOP. The
        ; next fetch runs NOP / OR B and leaves 65535 bytes outstanding.
        lxi     h,zero
        lxi     d,patchf
        lxi     b,0
patchf: db      0edh,0b0h
        mov     a,b
        ana     c
        cpi     0ffh
        jnz     fail

        ; Replace the second opcode byte with LDD. The second iteration
        ; copies once and stops; a bulk copy here would run past the code.
        lxi     h,ldd
        lxi     d,patchb+1
        lxi     b,4
patchb: db      0edh,0b8h
        mov     a,c
        cpi     2
        jnz     fail
        lxi     d,ok
        jmp     report
fail:   lxi     d,bad
report: mvi     c,9
        call    5
        jmp     0
left:   db      2,0,0,0,0
right:  db      0,0,0,0,0a5h
zero:   db      0
        db      0edh
ldd:    db      0a8h
ok:     db      'Z80 BLOCK OK',13,10,'$'
bad:    db      'Z80 BLOCK FAILED',13,10,'$'
        end
