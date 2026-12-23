; retrocore: style=strict
;; The status codes that give the addresses of the drives' memory ($64FB-$6530).

;; Status 6: gives the address of the drives' variables, from <ExtendedCall>, in 4 bytes.
;; Out: X, Y = 4, the count of bytes
.proc StatusVariables
    clc
    xce
    php
    rep #%00110000
    .a16
    .i16
    ldy #0
    lda #.loword(ExtendedCall)
    sta [BufferPointer],y
    iny
    iny
    lda #.bankbyte(ExtendedCall)
    sta [BufferPointer],y

    ;; The address is stored: gives the count, without an error.
    AddressStored:
    plp
    .a8
    .i8
    iny
    iny
    tyx
    ldy #0
    stz a:ErrorCode
    xce
    clc
    rts
.endproc

;; Status 7: gives the address of the nibble lanes in 4 bytes.
;; Out: X, Y = 4, the count of bytes
.proc StatusBuffers
    clc
    xce
    php
    rep #%00110000
    .a16
    .i16
    ldy #0
    lda #.loword(NibbleLane1)
    sta [BufferPointer],y
    iny
    iny
    lda #.bankbyte(NibbleLane1)
    sta [BufferPointer],y
    bra StatusVariables::AddressStored
.endproc
.a8
.i8
