; retrocore: style=strict
;; OHIO SCIENTIFIC 65A SERIAL MONITOR ($FE00-$FEFF)
;;
;; The PROM monitor of Ohio Scientific's serial systems, which have a terminal on the ACIA at $FC00 rather than a
;; screen and keyboard. Reset sets up the ACIA, sends a carriage return and line feed, and takes one command key:
;;
;;   L hhhh hh hh ...   loads hex bytes from address hhhh on, for as long as they come
;;   P hhhh             prints the bytes from hhhh on in hex, eight to a line, until a key is pressed
;;   G                  runs a program with the registers in page 1, from <ProgramY> to <ProgramCounterLow>
;;
;; Any other key starts again. Digits are read until a hex digit comes, so spaces and other keys between them are
;; skipped, and R anywhere a digit is expected starts again: it is how a load ends. A key that ends a dump is taken
;; as the next command. A load or dump goes on past $FFFF
;; to $0000. Keys are echoed, and the monitor writes no prompt and no addresses.
;;
;; The last six bytes are the 6502's vectors, as they would be in the top page; the boot PROM jumps through the
;; reset vector here, at $FEFC, to start this monitor.
;;
;; On the Model 400 Superboard the PROM socket answers at both $FE00 and $FF00, so these vectors are the 6502's. OSI's
;; instructions for the monitor list the entry points, the register image and the vectors
;; ([OSIPM](https://osi.marks-lab.com/reference/files/OSI_PROM_Monitor.pdf), pages B-14 to B-16); its names are each
;; definition's Also.
;;
;; Maintained by hand, with names for what the code does. OsiRomSourceTests check that it assembles byte-identically
;; to the PROM image 65A_FE00.bin.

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
; Page zero and page 1

;; The address a load or dump is at, low byte first.
;; See: <AddressHigh>
Address = $FC

;; The high byte of <Address>.
AddressHigh = $FD

;; The byte a load has just read, which <ReadHexByte> leaves 3 past <Address>.
Value = $FF

;; Where <ReadHexByte> puts the byte it reads in <Value>: its offset from <Address>.
VALUE_OFFSET = Value - Address

;; The monitor's stack pointer, below the register image in page 1.
STACK_TOP = $26

;; The Y a program run by G starts with.
ProgramY = $0129

;; The X a program run by G starts with.
ProgramX = $012A

;; The A a program run by G starts with.
ProgramA = $012B

;; The status register a program run by G starts with.
ProgramStatus = $012C

;; The stack pointer a program run by G starts with.
ProgramStack = $012D

;; The high byte of the address G runs: high before low, unlike the 6502's own addresses.
;; See: <ProgramCounterLow>
ProgramCounterHigh = $012E

;; The low byte of the address G runs.
;; See: <ProgramCounterHigh>
ProgramCounterLow = $012F

; ---------------------------------------------------------------------------------------------------------------------
; Commands and characters

;; The key that loads bytes.
COMMAND_LOAD = 'L'

;; The key that prints bytes.
COMMAND_PRINT = 'P'

;; The key that runs a program.
COMMAND_GO = 'G'

;; The key that starts the monitor again where a hex digit is expected.
COMMAND_RESTART = 'R'

;; The bytes <Print> shows on a line, plus 1 for the count's first decrement.
PRINT_COUNT = 8 + 1

;; The characters between '9' and 'A', which a hex letter is moved across: down when read, up when printed.
LETTER_GAP = 'A' - '9' - 1

    .org $FE00

;; Waits for a character from the terminal and echoes it.
;; Out: A = the character, with bit 7 clear, carry = set
;; Keeps: X, Y
;; Also: INCH (OSIPM)
.proc ReadCharacter
    lda AciaControl
    lsr a
    bcc ReadCharacter
    lda AciaData
    and #$7F
    ; Falls into WriteCharacter.
.endproc

;; Waits for the terminal's ACIA to be ready, then sends a character.
;; In: A = the character
;; Out: carry = set
;; Keeps: A, X, Y
;; Also: OUTCH (OSIPM)
.proc WriteCharacter
    pha
    Wait:
    lda AciaControl
    lsr a
    lsr a
    bcc Wait
    pla
    sta AciaData
    rts
.endproc

;; Reads keys until a hex digit comes, starting the monitor again for an R.
;; Out: A = the digit's value, 0 to 15
;; Keeps: X, Y
.proc ReadHexDigit
    jsr ReadCharacter
    cmp #COMMAND_RESTART
    beq Reset
    cmp #'0'
    bmi ReadHexDigit
    cmp #'9' + 1
    bmi Digit

    ; A letter from A to F, moved down to follow '9': with carry clear, the subtraction takes 1 more.
    cmp #'A'
    bmi ReadHexDigit
    cmp #'F' + 1
    bpl ReadHexDigit
    clc
    sbc #LETTER_GAP - 1

    ; A digit's low four bits are its value, and a moved letter's too.
    Digit:
    and #$0F
    rts
.endproc

;; Starts the monitor: sets up the terminal's ACIA and the stack, starts a line and takes a command.
;; Entry:
;;   Restart = starts the monitor again without setting up the ACIA; <Print> comes here when a key ends a dump
;; Also: CONTROL (OSIPM)
.proc Reset
    lda #ACIA_MASTER_RESET
    sta AciaControl
    lda #ACIA_TERMINAL_FORMAT
    sta AciaControl
    cld

    ;; Starts the monitor again after a dump, which leaves decimal mode clear.
    Restart:
    sei
    ldx #STACK_TOP
    txs

    ; A new line, then the command.
    lda #Ascii::CR
    jsr WriteCharacter
    lda #Ascii::LF
    jsr WriteCharacter
    jsr ReadCharacter
    cmp #COMMAND_LOAD
    beq Load
    cmp #COMMAND_PRINT
    beq Print
    cmp #COMMAND_GO
    bne Reset

    ; G: the registers from page 1, then RTI pulls the status and the address.
    ldx ProgramStack
    txs
    ldx ProgramX
    ldy ProgramY
    lda ProgramCounterHigh
    pha
    lda ProgramCounterLow
    pha
    lda ProgramStatus
    pha
    lda ProgramA
    rti
.endproc

;; The L command: reads an address, then stores each hex byte that follows, until an R.
;; Also: LOAD (OSIPM)
.proc Load
    jsr ReadAddress
    ldx #VALUE_OFFSET
    ldy #0
    Loop:
    jsr ReadHexByte
    lda Value
    sta (Address),y
    iny
    bne Loop

    ; The next page.
    inc AddressHigh
    clv
    bvc Loop
.endproc

;; The P command: reads an address, then prints the bytes from there on until a key is pressed.
;; Also: PRINT (OSIPM)
.proc Print
    jsr ReadAddress
    ldy #0
    Line:
    ldx #PRINT_COUNT
    lda #Ascii::CR
    jsr WriteCharacter
    lda #Ascii::LF
    jsr WriteCharacter
    Next:
    dex
    beq LineDone
    jsr PrintByte
    iny
    bne Next

    ; The next page.
    inc AddressHigh
    jmp Next

    ; A key starts the monitor again, and is its next command; otherwise another line.
    LineDone:
    lda AciaControl
    lsr a
    bcs Reset::Restart
    nop
    bcc Line
.endproc

;; Reads two hex digits into a byte from <Address> on.
;; In: X = the byte's offset from <Address>
;; Out: A = the byte, which is also stored at <Address> plus X
;; Keeps: X, Y
.proc ReadHexByte
    jsr ReadHexDigit
    asl a
    asl a
    asl a
    asl a
    sta Address,x
    jsr ReadHexDigit
    clc
    adc Address,x
    sta Address,x
    rts
.endproc

;; Reads four hex digits into <Address>, high byte first. OSIPM calls it BUILD ADDRESS.
;; Out: X = 0
;; Keeps: Y
.proc ReadAddress
    ldx #1
    jsr ReadHexByte
    dex
    jsr ReadHexByte
    rts
.endproc

;; Sends a hex digit to the terminal.
;; In: A = the digit's value, 0 to 15
;; Keeps: X, Y
.proc PrintDigit
    clc
    adc #'0'
    cmp #'9' + 1
    bcs Letter
    Send:
    jsr WriteCharacter
    rts

    ; 10 to 15 are A to F: with carry set from the comparison, the addition adds 1 more, and leaves carry clear.
    Letter:
    adc #LETTER_GAP - 1
    bcc Send
.endproc

;; Sends a byte from memory to the terminal as two hex digits and a space.
;; In: Y = the byte's offset from <Address>
;; Keeps: X, Y
.proc PrintByte
    lda (Address),y
    and #$F0
    lsr a
    lsr a
    lsr a
    lsr a
    jsr PrintDigit
    lda (Address),y
    and #$0F
    jsr PrintDigit
    lda #Ascii::SP
    jsr WriteCharacter
    rts
.endproc

    ; Two bytes no code reaches.
    .byte $40, $9D

;; The 6502's vectors, as the top page would have them.
Vectors:
    .word NmiHandler
    .word Reset
    .word IrqHandler
.assert Vectors = $FEFA, "The vectors are the PROM's last six bytes."
.assert * = $FF00, "The monitor fills its page."
