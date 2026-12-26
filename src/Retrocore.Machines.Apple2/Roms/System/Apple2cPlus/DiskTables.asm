; retrocore: style=strict
;; The tables of the IIc Plus's disk drivers, $CC80-$CDFF, most of them for the code below $D000, and a routine of 10
;; bytes.

.scope Disk525 continued

;; The nibble of a byte's six high bits, or of six bits in bits 1 to 6. Bit 0 doesn't matter: each is there twice.
HighBitCodes:
    .byte $96, $96, $97, $97, $9A, $9A, $9B, $9B, $9D, $9D, $9E, $9E, $9F, $9F, $A6, $A6
    .byte $A7, $A7, $AB, $AB, $AC, $AC, $AD, $AD, $AE, $AE, $AF, $AF, $B2, $B2, $B3, $B3
    .byte $B4, $B4, $B5, $B5, $B6, $B6, $B7, $B7, $B9, $B9, $BA, $BA, $BB, $BB, $BC, $BC
    .byte $BD, $BD, $BE, $BE, $BF, $BF, $CB, $CB, $CD, $CD, $CE, $CE, $CF, $CF, $D3, $D3
    .byte $D6, $D6, $D7, $D7, $D9, $D9, $DA, $DA, $DB, $DB, $DC, $DC, $DD, $DD, $DE, $DE
    .byte $DF, $DF, $E5, $E5, $E6, $E6, $E7, $E7, $E9, $E9, $EA, $EA, $EB, $EB, $EC, $EC
    .byte $ED, $ED, $EE, $EE, $EF, $EF, $F2, $F2, $F3, $F3, $F4, $F4, $F5, $F5, $F6, $F6
    .byte $F7, $F7, $F9, $F9, $FA, $FA, $FB, $FB, $FC, $FC, $FD, $FD, $FE, $FE, $FF, $FF

;; A byte's two low bits exchanged, for the first 86 bytes of a sector.
LowBits1:
    .byte %00, %10, %01, %11

;; The same for the next 86 bytes, two bits up.
LowBits2:
    .byte %0000, %1000, %0100, %1100

;; The same for the last 84 bytes, four bits up.
LowBits3:
    .byte %000000, %100000, %010000, %110000

; What <Disk525::WriteDataField> and <Disk525::WriteTrack> write, each last byte first. The parts overlap.

;; The mark of an address field.
AddressMark:
    .byte $96, $AA, $D5

;; The bytes of <Disk525::AddressMark>.
MARK_SIZE = * - AddressMark

;; The start of a data field: sync bytes and its mark.
DataStart:
    .byte $AD, $AA, $D5

;; Sync bytes of ten bits, four in the time of five.
SyncBytes:
    .byte $FF, $FC, $F3, $CF

;; The end of a field: DE AA EB, two $FF and $3F.
DataEnd:
    .byte $3F

;; The bytes of <Disk525::SyncBytes>.
SYNC_SIZE = * - SyncBytes
    .byte $FF

;; The bytes of <Disk525::DataStart>.
DATA_START_SIZE = * - DataStart
    .byte $FF
    .byte $EB, $AA, $DE

;; The bytes of <Disk525::DataEnd>.
DATA_END_SIZE = * - DataEnd

;; The bytes from an address field's end to the mark of its data field: <Disk525::DataEnd>, the rest of
;; <Disk525::SyncBytes> and the mark.
FIELD_GAP_SIZE = * - DataStart

.endscope

.scope Mig continued

;; Resets the disk controller, which turns its motor line off, and gives its second drive line to the drive inside and
;; then to the connector.
;; Keeps: A, X, Y, carry
.proc Reset
    sta ResetController
    sta SelectInside
    sta SelectOutside
    rts
.endproc

.endscope

.scope SmartPort continued

;; How many parameters the list of each command must have: `Status`, `ReadBlock`, `WriteBlock`, `Format`, `Control`,
;; `Init`, `Open`, `Close`, `Read` and `Write`.
ParameterCounts:
    .byte 3, 3, 3, 1, 3, 1, 1, 1, 4, 4

;; How many commands there are.
COMMAND_COUNT = * - ParameterCounts

.endscope

;; Not used.
DisksCopyright:
    .byte "Copyright 1985-87 Apple Computer, Inc."

.scope Disk35 continued

;; The nibble of six bits, for the 5.25-inch drives too.
NibbleCodes:
    .byte $96, $97, $9A, $9B, $9D, $9E, $9F, $A6, $A7, $AB, $AC, $AD, $AE, $AF, $B2, $B3
    .byte $B4, $B5, $B6, $B7, $B9, $BA, $BB, $BC, $BD, $BE, $BF, $CB, $CD, $CE, $CF, $D3
    .byte $D6, $D7, $D9, $DA, $DB, $DC, $DD, $DE, $DF, $E5, $E6, $E7, $E9, $EA, $EB, $EC
    .byte $ED, $EE, $EF, $F2, $F3, $F4, $F5, $F6, $F7, $F9, $FA, $FB, $FC, $FD, $FE, $FF

;; The six bits of a nibble, from $96 up. A byte that is no nibble gives itself.
NibbleValues:
    .byte $00, $01, $98, $99, $02, $03, $9C, $04, $05, $06
    .byte $A0, $A1, $A2, $A3, $A4, $A5, $07, $08, $A8, $A9, $AA, $09, $0A, $0B, $0C, $0D
    .byte $B0, $B1, $0E, $0F, $10, $11, $12, $13, $B8, $14, $15, $16, $17, $18, $19, $1A
    .byte $C0, $C1, $C2, $C3, $C4, $C5, $C6, $C7, $C8, $C9, $CA, $1B, $CC, $1C, $1D, $1E
    .byte $D0, $D1, $D2, $1F, $D4, $D5, $20, $21, $D8, $22, $23, $24, $25, $26, $27, $28
    .byte $E0, $E1, $E2, $E3, $E4, $29, $2A, $2B, $E8, $2C, $2D, $2E, $2F, $30, $31, $32
    .byte $F0, $F1, $33, $34, $35, $36, $37, $38, $F8, $39, $3A, $3B, $3C, $3D, $3E, $3F

;; Where the value of nibble 0 would be, for an index by the nibble.
NibbleValuesBase = NibbleValues - ENCODED_ZERO

.endscope
