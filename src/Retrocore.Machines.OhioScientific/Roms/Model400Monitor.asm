; retrocore: style=strict

;; Retrocore's serial monitor for the Model 400, not the original OSI monitor.
;; At the prompt, Rhhhh reads a byte, Whhhhvv writes one, and Ghhhh jumps to an address.

.cpu Mos6502
.include <ascii.inc>

;; The 6850's control and status register.
SerialStatus = $FC00

;; The 6850's receive and transmit register.
SerialData = $FC01

;; The receiver has a byte waiting.
RECEIVE_READY = $01

;; The transmitter can accept a byte.
TRANSMIT_READY = $02

;; The 6850 master reset command.
SERIAL_RESET = $03

;; Divide by 16, eight data bits, no parity and one stop bit.
SERIAL_8N1 = $15

;; Low byte of the address being examined, written or entered.
Address = $00

;; High byte of <Address>.
AddressHigh = $01

;; The command typed at the prompt.
Command = $02

;; The high nibble of the byte being entered.
FirstNibble = $03

    .org $FE00

;; Initializes the serial port and starts the monitor.
.proc Reset
    sei
    cld
    ldx #$FF
    txs
    lda #SERIAL_RESET
    sta SerialStatus
    lda #SERIAL_8N1
    sta SerialStatus
    ; Falls into Prompt.
.endproc

;; Reads and executes one command, then starts another.
.proc Prompt
    lda #Ascii::CR
    jsr Send
    lda #Ascii::LF
    jsr Send
    lda #'>'
    jsr Send

    ; Ignore the Return left after a command.
    NextCommand:
    jsr Receive
    cmp #Ascii::CR
    beq NextCommand
    cmp #Ascii::LF
    beq NextCommand
    sta Command
    cmp #'R'
    beq ReadAddress
    cmp #'W'
    beq ReadAddress
    cmp #'G'
    bne Prompt

    ; Four hexadecimal digits supply the address.
    ReadAddress:
    lda #0
    sta Address
    sta AddressHigh
    ldx #4
    NextDigit:
    jsr ReadNibble
    bcs Prompt
    pha
    ldy #4
    ShiftAddress:
    asl Address
    rol AddressHigh
    dey
    bne ShiftAddress
    pla
    ora Address
    sta Address
    dex
    bne NextDigit

    lda Command
    cmp #'G'
    beq Go
    cmp #'W'
    beq WriteByte

    ; Read a byte.
    ldy #0
    lda (Address),y
    jsr SendByte
    jmp Prompt

    ; Write a byte only after both digits are valid.
    WriteByte:
    jsr ReadNibble
    bcs Prompt
    asl a
    asl a
    asl a
    asl a
    sta FirstNibble
    jsr ReadNibble
    bcs Prompt
    ora FirstNibble
    ldy #0
    sta (Address),y
    jmp Prompt

    Go:
    jmp (Address)
.endproc

;; Reads an ASCII key, capitalizing letters and echoing everything except Return and line feed.
;; Out: A = the key
;; Keeps: X, Y
.proc Receive
    Wait:
    lda SerialStatus
    and #RECEIVE_READY
    beq Wait
    lda SerialData
    and #$7F
    cmp #Ascii::CR
    beq Done
    cmp #Ascii::LF
    beq Done
    cmp #'a'
    bcc Echo
    cmp #'z' + 1
    bcs Echo
    and #$DF
    Echo:
    jsr Send
    Done:
    rts
.endproc

;; Sends a character once the 6850 can take it.
;; In: A = the character
;; Keeps: A, X, Y
.proc Send
    pha
    Wait:
    lda SerialStatus
    and #TRANSMIT_READY
    beq Wait
    pla
    sta SerialData
    rts
.endproc

;; Reads one hexadecimal digit.
;; Out: A = the nibble and carry = clear, or carry = set for an invalid digit
;; Keeps: X, Y
.proc ReadNibble
    jsr Receive
    cmp #'0'
    bcc Invalid
    cmp #'9' + 1
    bcc Number
    cmp #'A'
    bcc Invalid
    cmp #'F' + 1
    bcs Invalid
    sec
    sbc #('A' - 10)
    clc
    rts
    Number:
    sec
    sbc #'0'
    clc
    rts
    Invalid:
    sec
    rts
.endproc

;; Sends a byte as two hexadecimal digits.
;; In: A = the byte
;; Keeps: X
.proc SendByte
    pha
    lsr a
    lsr a
    lsr a
    lsr a
    jsr SendDigit
    pla
    and #$0F
    ; Falls into SendDigit.
.endproc

;; Sends a nibble as a hexadecimal digit.
;; In: A = the nibble, 0 to 15
;; Keeps: X
.proc SendDigit
    tay
    lda HexDigits,y
    jmp Send
.endproc

;; The hexadecimal digits.
HexDigits:
    .byte "0123456789ABCDEF"

    .res $FEFA - *
    .word Reset, Reset, Reset
