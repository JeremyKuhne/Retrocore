; retrocore: style=strict
;; The tables of the disk's format, the hooks and the marks ($5691-$5857).

;; Half the milliseconds that a format gives the disk to its speed when it starts a zone of 16 tracks, for <WaitTwice>.
SpeedChangeTimes:
    .byte $96, $19, $19, $19, $19

;; The six bits of each nibble from $96 to $FF, read as `GcrDecode - FIRST_DISK_BYTE,x` with the nibble in X. A byte
;; that is not a nibble gives itself.
GcrDecode:
    .byte $00, $01, $98, $99, $02, $03, $9C, $04, $05, $06, $A0, $A1, $A2, $A3, $A4, $A5
    .byte $07, $08, $A8, $A9, $AA, $09, $0A, $0B, $0C, $0D, $B0, $B1, $0E, $0F, $10, $11
    .byte $12, $13, $B8, $14, $15, $16, $17, $18, $19, $1A, $C0, $C1, $C2, $C3, $C4, $C5
    .byte $C6, $C7, $C8, $C9, $CA, $1B, $CC, $1C, $1D, $1E, $D0, $D1, $D2, $1F, $D4, $D5
    .byte $20, $21, $D8, $22, $23, $24, $25, $26, $27, $28, $E0, $E1, $E2, $E3, $E4, $29
    .byte $2A, $2B, $E8, $2C, $2D, $2E, $2F, $30, $31, $32, $F0, $F1, $33, $34, $35, $36
    .byte $37, $38, $F8, $39, $3A, $3B, $3C, $3D, $3E, $3F
.assert <(GcrDecode - FIRST_DISK_BYTE) = 0, "GcrDecode's reads start at a page."

;; The nibble for each value of six bits, four times over: the two high bits of an index do not count.
GcrEncode:
.repeat 4
    .byte $96, $97, $9A, $9B, $9D, $9E, $9F, $A6, $A7, $AB, $AC, $AD, $AE, $AF, $B2, $B3
    .byte $B4, $B5, $B6, $B7, $B9, $BA, $BB, $BC, $BD, $BE, $BF, $CB, $CD, $CE, $CF, $D3
    .byte $D6, $D7, $D9, $DA, $DB, $DC, $DD, $DE, $DF, $E5, $E6, $E7, $E9, $EA, $EB, $EC
    .byte $ED, $EE, $EF, $F2, $F3, $F4, $F5, $F6, $F7, $F9, $FA, $FB, $FC, $FD, $FE, $FF
.endrepeat

;; What <ResetHooks> puts in <HookTable>: its count of bytes, then two jumps for each hook, to the drive's own routine.
;; <SetHook> makes a call of the first.
DefaultHooks:
    .word HOOKS * HOOK_SIZE
.repeat 2
    jml FIRMWARE_BANK + ReadAddressDefault
.endrepeat
.repeat 2
    jml FIRMWARE_BANK + ReadDataDefault
.endrepeat
.repeat 2
    jml FIRMWARE_BANK + WriteDataDefault
.endrepeat
.repeat 2
    jml FIRMWARE_BANK + SeekDefault
.endrepeat
.repeat 2
    jml FIRMWARE_BANK + FormatDisk
.endrepeat
.repeat 2
    jml FIRMWARE_BANK + WriteTrackDefault
.endrepeat
.repeat 2
    jml FIRMWARE_BANK + VerifyTrackDefault
.endrepeat
.repeat 2
    jml FIRMWARE_BANK + RunCommandDefault
.endrepeat

;; What <ResetMarks> puts in <Marks>. Each part is written last byte first.
DefaultMarks:
    ; The place of the sector's number in a data field.
    .byte $FF
    ; <DataMark>, and a byte before it.
    .byte $AD, $AA, $D5, $FF
    ; <SyncBytes>.
    .byte $FC, $F3, $CF, $3F, $FF
    ; <Epilogue>.
    .byte $FF, $AA, $DE
    ; The places of an address field's five bytes.
    .byte $FF, $FF, $FF, $FF, $FF
    ; <AddressMark>, and a byte before it.
    .byte $96, $AA, $D5, $FF
.assert * - DefaultMarks = MARKS_SIZE, "The marks have 22 bytes."
