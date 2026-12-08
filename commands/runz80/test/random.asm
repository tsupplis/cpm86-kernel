; Retrieve record 256, update one byte and copy the record to a fresh file
; with zero fill. The host checks both files, including untouched records.
        org     100h
        lxi     d,buffer
        mvi     c,26
        call    5
        mvi     c,35             ; file size is 257 records (0101h)
        call    source
        lhld    fcb+33
        mov     a,h
        cpi     1
        jnz     fail
        mov     a,l
        cpi     1
        jnz     fail
        lda     fcb+35
        ora     a
        jnz     fail
        mvi     c,15
        call    source
        cpi     0ffh
        jz      fail
        lxi     h,0100h
        shld    fcb+33
        mvi     c,33
        call    source
        ora     a
        jnz     fail
        lda     buffer
        cpi     0a5h
        jnz     fail
        mvi     a,05ah
        sta     buffer
        mvi     c,34
        call    source
        ora     a
        jnz     fail
        lxi     h,0              ; reconstruct random position from EX/S2/CR
        shld    fcb+33
        mvi     c,36
        call    source
        lhld    fcb+33
        mov     a,l
        ora     a
        jnz     fail
        mov     a,h
        cpi     1
        jnz     fail
        mvi     c,22
        call    dest
        cpi     0ffh
        jz      fail
        mvi     a,2              ; zero the other records of this new block
        sta     outfcb+33
        mvi     c,40
        call    dest
        ora     a
        jnz     fail
        mvi     c,16
        call    dest
        cpi     0ffh
        jz      fail
        mvi     a,1              ; record 257 is just past the end
        sta     fcb+33
        mvi     c,33
        call    source
        ora     a
        jz      fail
        mvi     c,16
        call    source
        cpi     0ffh
        jz      fail
        lxi     d,ok
report: mvi     c,9
        call    5
        jmp     0
fail:   lxi     d,error
        jmp     report
source: lxi     d,fcb
        jmp     5
dest:   lxi     d,outfcb
        jmp     5
fcb:    db      0,'RANDOM  DAT'
        ds      24
outfcb: db      0,'FILLED  DAT'
        ds      24
ok:     db      'RANDOM I/O OK',13,10,'$'
error:  db      'RANDOM I/O FAILED',13,10,'$'
buffer: ds      128
        end
