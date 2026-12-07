; VER80 -- CP/M version and memory report in Digital Research ASM syntax.
; Report fields follow c-util/ver.c. Page zero contains JMP WBOOT at 0000h
; and JMP BDOS at 0005h. This CP/M-80 transient uses only standard BDOS calls.

        org     100h
bdos    equ     5
        mvi     c,12            ; HL = system/machine flags and BCD version
        call    bdos
        mov     a,h
        rrc
        rrc
        rrc
        rrc
        ani     0fh
        cpi     3
        jc      known
        mvi     a,3             ; all other machine codes print '?'
known:  ora     a
        jnz     family
; Both processors implement ADI. For 1+2 the 8080 parity flag is set
; (03h has two set bits), while the Z80 overflow flag is clear.
        lxi     d,m80
        mvi     a,1
        adi     2
        jpe     named
        lxi     d,z80
        jmp     named
family: dcr     a               ; remaining BDOS machine codes 1..3
        add     a
        mov     e,a
        mvi     d,0
        push    h
        lxi     h,machs
        dad     d
        mov     e,m
        inx     h
        mov     d,m
        pop     h
named:  push    d
        mov     a,l
        ora     a               ; version zero denotes CP/M 1.0
        jnz     vers
        mvi     a,10h
vers:
        lxi     d,major
        call    hexbyt
        lda     major+1
        sta     minor
        mvi     a,'.'
        sta     major+1

; WBOOT is the second three-byte BIOS vector. BDOS starts six bytes
; before its public entry. Keep the system's actual 16-bit addresses.
        lhld    1
        lxi     b,-3
        dad     b
        lxi     d,biosadr
        call    hexwrd
        lhld    6
        lxi     b,-6
        dad     b
        lxi     d,dosadr
        call    hexwrd

; TPA starts at 0100h and extends up to the BDOS base. Print KiB to one
; decimal, truncated as in the reference display. The shifted high byte
; is the whole KiB value; the low ten bits are the remainder in bytes.
        dcr     h               ; HL = BDOS base - 0100h
        mov     a,h
        rrc
        rrc
        ani     3fh
        lxi     d,ksize
        mvi     b,'0'
tens:   cpi     10
        jc      ones
        sui     10
        inr     b
        jmp     tens
ones:   mov     c,a
        mov     a,b
        cpi     '0'
        jz      unit
        stax    d
        inx     d
unit:   mov     a,c
        adi     '0'
        stax    d
        inx     d
        mvi     a,'.'
        stax    d
        inx     d
        mov     a,h
        ani     3
        mov     h,a
        dad     h               ; 2 * remainder
        mov     b,h
        mov     c,l
        dad     h
        dad     h
        dad     b               ; 10 * remainder
        mov     a,h
        rrc
        rrc
        ani     0fh             ; quotient after division by 1024
        adi     '0'
        stax    d
        inx     d
        mvi     a,'K'
        stax    d
        inx     d
        mvi     a,')'
        stax    d
        inx     d
        mvi     a,'$'
        stax    d

        lxi     d,report
        call    puts
        pop     d
        call    puts
        lxi     d,addrs
        call    puts
        lxi     d,newline
        call    puts
        jmp     0

puts:   mvi     c,9
        jmp     bdos

; Format HL (word) or A (byte) at DE, advancing DE. Preserve HL so the
; caller can reuse the BDOS address when calculating the TPA size.
hexwrd: mov     a,h
        call    hexbyt
        mov     a,l
hexbyt: push    psw
        rrc
        rrc
        rrc
        rrc
        call    nibble
        pop     psw
nibble: ani     0fh
        cpi     10
        jc      digit
        adi     7
digit:  adi     '0'
        stax    d
        inx     d
        ret

machs:  dw      m86,m68,mother
m80:    db      '8080$'
z80:    db      'Z80$'
m86:    db      'MCS86$'
m68:    db      '68000/Z8000$'
mother: db      '?$'
report: db      'CP/M BDOS Version ('
major:  db      '0.'
minor:  db      '0)',13,10,'Machine ($'
addrs:  db      ')',13,10,'BDOS Address (0x'
dosadr: db      '0000)',13,10,'BIOS Address (0x'
biosadr: db     '0000)',13,10,'TPA Size ('
ksize:  ds      7               ; at most '63.9K)' and a terminator
newline: db     13,10,'$'
        end
