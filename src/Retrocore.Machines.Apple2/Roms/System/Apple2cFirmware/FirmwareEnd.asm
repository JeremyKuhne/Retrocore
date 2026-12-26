; retrocore: style=strict
;; The end of the later IIc ROMs' firmware, $CF86-$CFFF: the interrupt handler's switches, the tables that the Monitor
;; reads, the interrupt vector's copy, and two routines the changes elsewhere left no room for.

;; The switch for each bit of the memory state from bit 1 up, as its address's low byte in page $C0.
;; Also: IRQTBLE (IICREF84)
InterruptSwitchBytes:
    .byte <LanguageCardBank2ReadWrite, <LanguageCardBank1ReadWrite, <LanguageCardBank1ReadWrite
    .byte <AuxWriteOn, <AuxReadOn, <Page2On

;; How many switches <InterruptSwitchBytes> has.
STATE_SWITCHES = * - InterruptSwitchBytes
.assert * = $CF8C, "PortDefaults must stay at $CF8C."

.include "PortDefaults.asm"

;; The names of the registers that the Monitor shows: M is the memory state (<SavedMachineState>).
;;
;; At $CF94.
RegisterNames:
.assert * = $CF94, "RegisterNames must stay at $CF94."
    .byte "MAXYPS"
.if ROM_VERSION != 0

;; Copies the interrupt vector for a call from the second bank, and returns there.
;;
;; At $CF9A.
.proc CopyInterruptVectorAndReturn
    jsr CopyInterruptVector
    jmp ReturnToOtherBank
.endproc
.endif

.include "CopyInterruptVector.asm"

;; Puts the character back that the cursor covered, and takes the key: <TakeKeyAtCursor>'s work.
;; In: A = the character
;; Out: negative = set, A = the key
;; Keeps: X, Y
.proc RestoreAndReadKey
    phy
    jsr StoreAtCursorDirect
    ply
    jmp ReadKeyIfAny
.endproc

;; Ends a hexadecimal number at a character that is not a decimal digit: A to F are digits, and an apostrophe makes the
;; character after it the number's next 8 bits, as it is typed. The Monitor's <ReadHexNumber> jumps here.
;;
;; An apostrophe before a Return starts the number again. Any other character ends the number.
;; In: A = the character's code, as <ReadHexNumber> returns it, carry = set for A to F, Y = the index after it
;; Out: A = the code, when the number ends
.proc LetterOrQuote
    bcs Letter
    cmp #QUOTE_CODE
    bne Done
    lda InputBuffer,y
    ldx #7
    cmp #KEY_RETURN
    beq Restart
    iny
    jmp Commands::ShiftDigit::NextBit

    ;; A to F.
    Letter:
    jmp Commands::ShiftDigit::Digit

    ;; Starts the number again.
    Restart:
    jmp ReadHexNumber

    ;; Ends the number.
    Done:
    rts
.endproc

;; The code <ReadHexNumber> has for an apostrophe: the character, exclusive-or "0", plus $89.
QUOTE_CODE = (($27 | $80) ^ '0') + $89
.if ROM_VERSION = 5

    ; Unused.
    .res $CFE5 - *

;; Reads the ROM in place of the language card's RAM.
;; Out: X = the low byte of the switch that puts the language card back
;; Keeps: A, Y
.proc SwitchRomInOnly
    ldx #<LanguageCardRomWriteBank2
    bit LanguageCardRamState
    bpl Done
    ldx #<LanguageCardBank1ReadWrite
    bit LanguageCardBank2State
    bpl Switch
    ldx #<LanguageCardBank2ReadWrite

    ;; Turns the ROM on.
    Switch:
    sta LanguageCardRomWriteBank2

    ;; Returns.
    Done:
    rts
.endproc
.endif

    ; Unused, up to the last byte, which makes the first banks of the third and the fourth ROM add up to the same sum.
    ; In an interface card's expansion ROM any access to $CFFF turns the ROM off, so nothing can use what is there.
    .res $CFFF - *
.if ROM_VERSION = 0
    .byte $44
.elseif ROM_VERSION = 3
    .byte $D0
.elseif ROM_VERSION = 4
    .byte $D3
.else
    .byte $00
.endif
