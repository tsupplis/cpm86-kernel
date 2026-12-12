; Aztec C small model: near call, return the IBM PC keyboard word in AX.
; Called only on single-user CP/M-86. Concurrent owns its console via XIOS.
code segment word public 'code'
        assume cs:code
        public ROMKEY_
ROMKEY_:
        mov ah,0
        int 16h
        ret

code ends
        end
