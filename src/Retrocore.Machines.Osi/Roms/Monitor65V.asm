; retrocore: style=strict
;; OHIO SCIENTIFIC 65V VIDEO MONITOR ($FE00-$FEFF)
;;
;; The PROM monitor of Ohio Scientific's 6502 video systems, which have a screen at $D000 and a keyboard rather than
;; a terminal. Reset clears the screen and shows an address and the byte there, as AAAA  DD, near the top left. It
;; has two modes:
;;
;;   address mode   hex digits roll into the address from the right; / goes to data mode, G runs the program at
;;                  the address, and L takes the keys from the ACIA instead, in data mode, until reset
;;   data mode      hex digits roll into the byte, which is stored at once; RETURN goes to the next address, and
;;                  . to address mode
;;
;; Other keys are ignored. L is how a program comes in from a cassette: the tape holds the keys that would type it in.
;;
;; OSI's instructions ([OSIPM](https://osi.marks-lab.com/reference/files/OSI_PROM_Monitor.pdf), pages B-11 to B-13)
;; give its entry points and the hardware it needs: a Model 400 board with a 6502, 1 KB of RAM at $0000, and a 440
;; video board at $Dxxx, which puts the keyboard at $DFxx. The keyboard is seven-bit ASCII with a strobe. A 430
;; board at $FBxx is optional; the monitor resets its UART. OSI's 65V operator's manual
;; ([OSI65V](https://osi.marks-lab.com/reference/files/OSI-65V.pdf), appendix H) lists the later Mod 2, the same
;; monitor for the polled keyboard of the Challenger II, from which the routines' names come. Both read L's keys
;; from an ACIA at $FC00, not from the 430, and neither sets that ACIA up: a boot PROM or a program must.
;;
;; POLLED_KEYBOARD selects the build: 0, the default, for the 440's ASCII keyboard, or 1 for the Mod 2, whose
;; keyboard routine is in the PROM at $FD00. Only the 13 bytes before the vectors ($FEED-$FEF9) differ.
;;
;; Maintained by hand, with names for what the code does. OsiRomSourceTests check that it assembles byte-identically
;; to the PROM images 65V_FE00.bin (the first page of OSI's SYNMON1 ROM) and 65V_mod2_FE00.bin, which matches
;; OSI65V's listing.

.ifndef POLLED_KEYBOARD
POLLED_KEYBOARD = 0
.endif
.assert (POLLED_KEYBOARD = 0) | (POLLED_KEYBOARD = 1), "POLLED_KEYBOARD is 0 (the 440's keyboard) or 1 (Mod 2)."

.cpu Mos6502
.include <ascii.inc>
.include "Hardware.asm"

; ---------------------------------------------------------------------------------------------------------------------
; Interrupts

;; Where NMI goes: RAM in page 1, for a program to fill.
NmiHandler = $0130

;; Where IRQ and BRK go: RAM in page 1, for a program to fill.
IrqHandler = $01C0

; ---------------------------------------------------------------------------------------------------------------------
; The 430 board's UART

;; Reading here resets the 430 board's UART (an S1883).
TapeUartReset = $FB06

;; Writing here loads the 430 board's UART's format from bits 3-7.
TapeUartControl = $FB05

;; The UART's format: 8 data bits, 2 stop bits and no parity.
TAPE_UART_FORMAT = $FF

; ---------------------------------------------------------------------------------------------------------------------
; The keyboard

.if POLLED_KEYBOARD
;; The Challenger II's routine that scans its keyboard and returns the key, in the PROM at $FD00.
PolledKeyboard = $FD00

;; The Challenger II's keyboard: a write selects rows, and a read returns the keys down in them.
KeyboardMatrix = $DF00

;; Every row of <KeyboardMatrix>.
ALL_ROWS = $FF
.else
;; The 440 board's keyboard port: bits 0-6 the key, and bit 7 the strobe, clear while a key is down.
KeyboardPort = $DF01
.endif

; ---------------------------------------------------------------------------------------------------------------------
; Page zero

;; Nonzero once L has switched the monitor's input to the ACIA.
;; Also: FLAG (OSI65V)
LoadInput = $FB

;; The byte shown: the one at <Pointer>, and in data mode the one being typed.
;; Also: DAT (OSI65V)
Data = $FC

;; Where digits rolled out of <Data> go; it is shown as the two digits that spaces cover.
DataOverflow = $FD

;; The address shown, low byte first.
;; See: <PointerHigh>
;; Also: PNTL (OSI65V)
Pointer = $FE

;; The high byte of <Pointer>.
;; Also: PNTH (OSI65V)
PointerHigh = $FF

; ---------------------------------------------------------------------------------------------------------------------
; The screen

;; The monitor's stack pointer.
STACK_TOP = $28

;; Where AAAA  DD appears: row 6, column 6, on the 440's 32-column screen.
DISPLAY_POSITION = $C6

;; The two cells between the address and the byte, which hide <DataOverflow>.
DISPLAY_GAP = DISPLAY_POSITION + 4

; ---------------------------------------------------------------------------------------------------------------------
; Commands

;; The key that goes from address mode to data mode.
COMMAND_DATA = '/'

;; The key that runs the program at the address.
COMMAND_GO = 'G'

;; The key that takes the keys from the ACIA from then on.
COMMAND_LOAD = 'L'

;; The key that goes from data mode to address mode.
COMMAND_ADDRESS = '.'

;; The <Data> offset of the byte <RollDigit> rolls into for an address.
ROLL_ADDRESS = Pointer - Data

;; The <Data> offset of the byte <RollDigit> rolls into for data.
ROLL_DATA = 0

;; The characters between '9' and 'A', which a hex letter is moved across: down when read, up when shown.
LETTER_GAP = 'A' - '9' - 1

    .org $FE00

;; Starts the monitor: sets the stack, resets the 430's UART, clears the screen and shows address $0000 in address
;; mode.
;; Entry:
;;   ClearScreen = starts the monitor without setting the stack, decimal mode or the UART
;;   ShowAddress = with Y = 0, shows <Pointer> and its byte, then takes keys in address mode
;;   ShowData = shows <Pointer> and <Data>, then takes keys in data mode
;;   ReadLoadOrData = with zero clear, falls into <ReadAcia>; <ReadCharacter> comes here while loading
;; Also: VM (OSIPM, OSI65V)
.proc Reset
    ldx #STACK_TOP
    txs
    cld
    lda TapeUartReset
    lda #TAPE_UART_FORMAT
    sta TapeUartControl

    ;; Starts the monitor without setting the stack, decimal mode or the UART.
    ClearScreen:
    ldx #SCREEN_END_PAGE
    lda #>Screen
    sta PointerHigh
    lda #0
    sta Pointer
    sta LoadInput
    tay
    lda #' '
    Clear:
    sta (Pointer),y
    iny
    bne Clear
    inc PointerHigh
    cpx PointerHigh
    bne Clear

    ; Address $0000.
    sty PointerHigh
    beq ShowAddress

    ; A key in address mode: a command, or a digit for the address.
    AddressMode:
    jsr ReadCharacter
    cmp #COMMAND_DATA
    beq DataMode
    cmp #COMMAND_GO
    beq Go
    cmp #COMMAND_LOAD
    beq Load
    jsr HexDigitValue
    bmi AddressMode
    ldx #ROLL_ADDRESS
    jsr RollDigit

    ;; Shows <Pointer> and its byte, then takes keys in address mode.
    ;; In: Y = 0
    ;; Also: IN (OSIPM, OSI65V)
    ShowAddress:
    lda (Pointer),y
    sta Data
    jsr ShowLine
    bne AddressMode

    Go:
    jmp (Pointer)

    ; A key in data mode: a command, or a digit for the byte.
    DataMode:
    jsr ReadCharacter
    cmp #COMMAND_ADDRESS
    beq AddressMode
    cmp #Ascii::CR
    bne DataDigit

    ; RETURN: the next address.
    inc Pointer
    bne NextByte
    inc PointerHigh
    NextByte:
    ldy #0
    lda (Pointer),y
    sta Data
    jmp ShowData

    DataDigit:
    jsr HexDigitValue
    bmi DataMode
    ldx #ROLL_DATA
    jsr RollDigit
    lda Data
    sta (Pointer),y

    ;; Shows <Pointer> and <Data>, then takes keys in data mode.
    ;; Also: INNER (OSIPM, OSI65V)
    ShowData:
    jsr ShowLine
    bne DataMode

    ; L: the flag, nonzero, then data mode, with zero still set from the comparison.
    Load:
    sta LoadInput

    ;; With zero set, goes to data mode; with zero clear, falls into <ReadAcia>.
    ReadLoadOrData:
    beq DataMode
    ; Falls into ReadAcia.
.endproc

;; Waits for a character from the ACIA, which L reads its keys from.
;; Out: A = the character, with bit 7 clear
;; Keeps: X, Y
;; Also: OTHER (OSIPM, OSI65V)
.proc ReadAcia
    lda AciaControl
    lsr a
    bcc ReadAcia
    lda AciaData
    nop
    nop
    nop
    and #$7F
    rts
.endproc

    ; Four bytes no code reaches.
    .byte $00, $00, $00, $00

;; Gives a hex digit's value.
;; In: A = the character
;; Out: A = the value, 0 to 15, and negative = clear; or A = $80 and negative = set, for a character that is not 0-9
;;     or A-F
;; Keeps: X, Y
;; Also: LEGAL (OSIPM, OSI65V)
.proc HexDigitValue
    cmp #'0'
    bmi NotHex
    cmp #'9' + 1
    bmi Digit
    cmp #'A'
    bmi NotHex
    cmp #'F' + 1
    bpl NotHex

    ; A letter from A to F, moved down to follow '9'.
    sec
    sbc #LETTER_GAP
    Digit:
    and #$0F
    rts

    NotHex:
    lda #$80
    rts
.endproc

;; Shows <Pointer> and <Data> on the screen, as AAAA  DD.
;; Out: X = $FF, Y = 8, zero = clear
;; Also: OUTPUT (OSI65V)
.proc ShowLine
    ldx #PointerHigh - Data
    ldy #0
    ; From <PointerHigh> down to <Data>, two digits each.
    Next:
    lda Data,x
    lsr a
    lsr a
    lsr a
    lsr a
    jsr ShowDigit
    lda Data,x
    jsr ShowDigit
    dex
    bpl Next

    ; Spaces over <DataOverflow>'s digits.
    lda #' '
    sta Screen + DISPLAY_GAP
    sta Screen + DISPLAY_GAP + 1
    rts
.endproc

;; Shows a hex digit on the screen.
;; In: A = the digit in bits 0-3, Y = its cell from <DISPLAY_POSITION>
;; Out: Y = the next cell
;; Keeps: X
;; Also: DIGIT (OSI65V)
.proc ShowDigit
    and #$0F
    ora #'0'
    cmp #'9' + 1
    bmi Show
    clc
    adc #LETTER_GAP
    Show:
    sta Screen + DISPLAY_POSITION,y
    iny
    rts
.endproc

;; Rolls a digit into a 16-bit number from the right, dropping its top digit.
;; In: A = the digit, 0 to 15, X = the number's offset from <Data>: <ROLL_ADDRESS> or <ROLL_DATA>
;; Out: Y = 0
;; Keeps: X
;; Also: ROLL (OSI65V)
.proc RollDigit
    ldy #4
    asl a
    asl a
    asl a
    asl a
    Rotate:
    rol a
    rol Data,x
    rol Data + 1,x
    dey
    bne Rotate
    rts
.endproc

;; Waits for a key: from the ACIA after L, otherwise from the keyboard. OSI65V's listing calls this routine INPUT,
;; the name OSIPM gives <ReadCharacter::Keyboard>.
;; Out: A = the key, with bit 7 clear
;; Entry:
;;   Keyboard = waits for a key from the keyboard
.proc ReadCharacter
    lda LoadInput
    bne Reset::ReadLoadOrData

    ;; Waits for a key from the keyboard.
    ;; Out: A = the key, with bit 7 clear
    ;; Also: INPUT (OSIPM)
    Keyboard:
.if POLLED_KEYBOARD
    jmp PolledKeyboard
.else
    ; The strobe, then the key, kept until the strobe ends.
    lda KeyboardPort
    bmi Keyboard
    pha
    WaitRelease:
    lda KeyboardPort
    bpl WaitRelease
    pla
    rts
.endif
.endproc

.if POLLED_KEYBOARD
;; Selects every row of the keyboard and reads it, to see whether any key is down.
;; Out: A = the keys down, a bit for each column
;; Keeps: X, Y
;; Also: KBTEST (OSI65V)
.proc KeyboardTest
    lda #ALL_ROWS
    sta KeyboardMatrix
    lda KeyboardMatrix
    rts
.endproc

    ; A byte no code reaches.
    nop
.endif

;; The 6502's vectors, as the top page would have them.
Vectors:
    .word NmiHandler
    .word Reset
    .word IrqHandler
.assert Vectors = $FEFA, "The vectors are the PROM's last six bytes."
.assert * = $FF00, "The monitor fills its page."
