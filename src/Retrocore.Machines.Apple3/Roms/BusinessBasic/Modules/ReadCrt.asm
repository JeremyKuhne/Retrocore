; retrocore: style=strict
;; READCRT.INV: an invokable module of Business BASIC's that reads the character on the screen at the cursor.
;;
;; A program sets `HPOS` and `VPOS`, then `PERFORM READC(@VALUE%)` puts the character's code in `VALUE%`, whose high
;; byte must be 0 before. The console must be open, as it is in BASIC. Apple's disk has the program READCRT to show it.
;;
;; Apple's code file has no names but the procedure's; the rest are ours.

.include "ModuleCalls.asm"

;; The console's status request that reads the character at the cursor.
STATUS_READ_SCREEN = $11

;; `PERFORM READC(@VALUE%)`: sets an integer variable's low byte to the character at the cursor.
;;
;; SOS's errors are ignored, and leave the variable the last character read.
;; In: ReferencePointers = the variable, an integer: its high byte, then its low, which is all this sets
;; Also: READC (BBINV)
.proc ReadCharacter
    brk
    .byte SOS_GET_DEVICE_NUMBER
    .word ConsoleList
    lda ConsoleNumber
    sta StatusDevice
    brk
    .byte SOS_DEVICE_STATUS
    .word StatusList
    lda Character
    ldy #1                                  ; the integer's low byte
    sta (ReferencePointers),Y

    ; Drop the argument from under the return address.
    pla
    tax
    pla
    tay
    pla
    pla
    tya
    pha
    txa
    pha
    rts

    ;; `GET_DEV_NUM`'s parameters: the console's name, and where its number goes.
    ConsoleList:
    .byte 2
    .word ConsoleName

    ;; The console's device number.
    ConsoleNumber:
    .byte 0

    ;; The console's name, after its length.
    ConsoleName:
    .byte 8, ".CONSOLE"

    ;; `D_STATUS`'s parameters: the device, the request, and where the character goes.
    StatusList:
    .byte 3

    ;; The device number in <StatusList>.
    StatusDevice:
    .byte 0
    .byte STATUS_READ_SCREEN
    .word Character

    ;; The character read.
    Character:
    .byte 0
    EndProcedure 7
.endproc

;; The procedure dictionary.
Dictionary:
    ProcedureEntry ReadCharacter
    EndDictionary 1

;; The linker records, which are not part of the code.
LinkerRecords:
    ProcedureRecord "READC   ", 1, 1
