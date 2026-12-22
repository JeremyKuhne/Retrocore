;; DUP.SYS: INPUT, MESSAGES AND ERRORS
;;
;; What the options read their parameters with, and show messages and errors.

;; Reads a line of parameters into <LINE>.
;; Out: INPUT_FAILED = 0, or $FF after BREAK, LINE_PLACE, NAME_PLACE = 0
;; Uses: A, X, Y
;; See: <TEST_INPUT>
READ_LINE:
    lda #EOL
    ldx #LINE_SIZE-1
READ_LINE_CLEAR:
    sta LINE,x
    dex
    bpl READ_LINE_CLEAR
    lda #0
    sta NAME_PLACE
    sta LINE_PLACE
    sta INPUT_FAILED
    jsr GET_LINE
    jsr MAKE_ROOM
    rts

;; Reads a line from the screen editor into <LINE>.
;; Out: INPUT_FAILED = one less after BREAK, X = 0, Y = the status
;; Uses: A
GET_LINE:
    lda #CGTXTR
    sta ICCOM
    lda #<LINE
    sta ICBAL
    lda #>LINE
    sta ICBAH
    lda #LINE_SIZE
    sta ICBLL
    lda #0
    sta ICBLH
    ldx #0
    jsr CIOV
    cpy #BRKABT
    bne GET_LINE_RETURN
    dec INPUT_FAILED
GET_LINE_RETURN:
    rts

;; Reads a one-letter answer. BREAK goes back to the menu.
;; Out: A = the letter, or an end of line when RETURN alone was typed
;; Uses: X, Y, COUNTER, INPUT_FAILED
READ_ANSWER:
    lda #0
    sta INPUT_FAILED
READ_ANSWER_LINE:
    jsr GET_LINE
    lda ICBLL
    sta COUNTER
    jsr MAKE_ROOM
    lda INPUT_FAILED
    bpl READ_ANSWER_LENGTH
    jsr CLOSE_FILES
    jmp MENU
READ_ANSWER_LENGTH:
    lda COUNTER
    cmp #3                          ; the letter and the end of line
    bmi READ_ANSWER_LETTER
    lda #<ONE_LETTER_TEXT
    ldx #>ONE_LETTER_TEXT
    jsr PRINT_MESSAGE
    jmp READ_ANSWER_LINE
READ_ANSWER_LETTER:
    lda LINE
    rts

;; <READ_ANSWER>'s message for more than one.
ONE_LETTER_TEXT:
    .byte "PLEASE TYPE 1 LETTER", EOL

;; Goes back to the menu if BREAK was pressed or what was typed was wrong.
;; In: INPUT_FAILED = bit 7 set if so
;; Keeps: A, X, Y
TEST_INPUT:
    bit INPUT_FAILED
    bmi TEST_INPUT_FAILED
    rts
TEST_INPUT_FAILED:
    pla
    pla
    jmp MENU

;; Reads a line of parameters, and takes the first name from it.
;; Out: ICBAL+IOCB_SIZE, ICBAH+IOCB_SIZE = the name's address, NAMES, LINE_PLACE, NAME_PLACE, OPTION_LETTER,
;;   INPUT_FAILED = as <TAKE_NAME> leaves them
;; Uses: A, X, Y
READ_NAME:
    jsr READ_LINE
    ldx #IOCB_SIZE
    jsr SET_NAME_ADDRESS
    jmp TAKE_NAME

;; Takes a name from the line as it is, with no device.
;; In: NAME_PLACE, LINE_PLACE = as <TAKE_NAME>'s
;; Out: LINE_PLACE, NAME_PLACE, OPTION_LETTER, INPUT_FAILED = as <TAKE_NAME>'s
;; Uses: A, X, Y, CHARACTERS_LEFT
TAKE_PLAIN_NAME:
    lda #NAME_MAIN
    sta CHARACTERS_LEFT
    ldy NAME_PLACE
    ldx LINE_PLACE
    jmp TAKE_NAME_COPY

;; Takes the next name from the line, putting D: before one with no device, and the drive's D before one with only its
;; number.
;; In: LINE_PLACE = where the name is in <LINE>, NAME_PLACE = where it goes in <NAMES>
;; Out: LINE_PLACE, NAME_PLACE = after the character that ended the name in each, OPTION_LETTER = the character
;;   after a slash, or 0 with no slash, INPUT_FAILED = one less if the name was too long; then the places are of no use
;; Uses: A, X, Y, CHARACTERS_LEFT
TAKE_NAME:
    ldy NAME_PLACE
    ldx LINE_PLACE

    ; With a device and a number, 11 characters before the period.
    lda #3+NAME_MAIN
    sta CHARACTERS_LEFT
    lda LINE,x
    cmp #','
    beq TAKE_NAME_INSERT_DEVICE
    cmp #EOL
    beq TAKE_NAME_INSERT_DEVICE
    lda LINE+1,x
    cmp #','
    beq TAKE_NAME_NO_DEVICE
    cmp #EOL
    beq TAKE_NAME_NO_DEVICE
    lda #':'
    cmp LINE+2,x
    beq TAKE_NAME_COPY
    cmp LINE+1,x
    bne TAKE_NAME_NO_DEVICE
    dec CHARACTERS_LEFT
    lda LINE,x
    cmp #'A'
    bpl TAKE_NAME_COPY
TAKE_NAME_D:
    lda #'D'
    sta NAMES,y
    iny
    bpl TAKE_NAME_COPY
TAKE_NAME_NO_DEVICE:
    dec CHARACTERS_LEFT
    dec CHARACTERS_LEFT
    cmp LINE,x
    beq TAKE_NAME_D
    dec CHARACTERS_LEFT
TAKE_NAME_INSERT_DEVICE:
    lda #'D'
    sta NAMES,y
    iny
    lda #':'
    sta NAMES,y
    iny
TAKE_NAME_COPY:
    lda #0
    sta OPTION_LETTER
TAKE_NAME_CHARACTER:
    lda LINE,x
    sta NAMES,y
    inx
    iny
    cmp #EOL
    beq TAKE_NAME_DONE
    cmp #','
    beq TAKE_NAME_DONE
    cmp #'/'
    beq TAKE_NAME_OPTION
    cmp #'.'
    bne TAKE_NAME_COUNT
    lda #1+EXTENSION_SIZE
    sta CHARACTERS_LEFT
TAKE_NAME_COUNT:
    dec CHARACTERS_LEFT
    bpl TAKE_NAME_CHARACTER
    lda #<NAME_TOO_LONG_TEXT
    ldx #>NAME_TOO_LONG_TEXT
    jsr PRINT_MESSAGE
    dec INPUT_FAILED
TAKE_NAME_SKIP:
    lda LINE,x
    inx
    cmp #','
    beq TAKE_NAME_DONE
    cmp #EOL
    bne TAKE_NAME_SKIP
TAKE_NAME_DONE:
    stx LINE_PLACE
    sty NAME_PLACE
    rts
TAKE_NAME_OPTION:
    lda LINE,x
    sta OPTION_LETTER
    inx
    lda LINE,x
    sta NAMES-1,y                   ; the character after the letter goes over the slash
    inx
    bpl TAKE_NAME_DONE              ; always

;; <TAKE_NAME>'s message.
NAME_TOO_LONG_TEXT:
    .byte "NAME TOO LONG", EOL

;; Writes characters to the screen editor.
;; In: ICBAL, ICBAH, ICBLL, ICBLH = the characters
;; Out: X = 0, Y = the status
;; Uses: A
PUT_TEXT:
    lda #CPBINR
    sta ICCOM
    ldx #0

;; Does the screen editor's command, going back to the menu on BREAK. The resident part's <PRINT_TEXT> comes here.
;; In: X = 0, IOCB 0 = the command
;; Out: Y = the status
;; Uses: A
DUP_PRINT:
    jsr CIOV
    cpy #BRKABT
    bne PUT_TEXT_RETURN
    jmp MENU
PUT_TEXT_RETURN:
    rts

;; Shows a message under the menu.
;; In: A = its address's low byte, X = the high byte
;; Out: X = 0, Y = the status
;; Uses: A
PRINT_MESSAGE:
    jsr PRINT_TEXT
    jmp MAKE_ROOM

;; Takes out the line five up from the cursor, so that what goes below the menu doesn't push it off the screen.
;; Out: X = 0, Y = the status
;; Uses: A
MAKE_ROOM:
    lda #0
    tax
    sta ICBLH,x
    lda #MAKE_ROOM_SIZE
    sta ICBLL,x
    lda #>MAKE_ROOM_TEXT
    sta ICBAH,x
    lda #<MAKE_ROOM_TEXT
    sta ICBAL,x
    jmp PUT_TEXT

;; <MAKE_ROOM>'s characters: up to the line, delete it, and back down.
MAKE_ROOM_TEXT:
    .byte CURSOR_UP, CURSOR_UP, CURSOR_UP, CURSOR_UP, CURSOR_UP, DELETE_SCREEN_LINE
    .byte CURSOR_DOWN, CURSOR_DOWN, CURSOR_DOWN, CURSOR_DOWN
MAKE_ROOM_SIZE = *-MAKE_ROOM_TEXT   ;; the size of <MAKE_ROOM_TEXT>

;; Gives an IOCB the address of the next name.
;; In: X = the IOCB's offset, NAME_PLACE = where the name is or goes in <NAMES>
;; Out: A = the address's high byte
;; Keeps: X, Y
SET_NAME_ADDRESS:
    lda #<NAMES
    clc
    adc NAME_PLACE
    sta ICBAL,x
    lda #>NAMES
    adc #0
    sta ICBAH,x
    rts

;; Does an IOCB's command, and on an error shows it and goes back to the menu.
;; In: X = the IOCB's offset
;; Out: A, Y = the status
;; Keeps: X
DO_IOCB:
    jsr CIOV
    tya
    bmi SHOW_ERROR_Y
    rts

;; Shows an error, closes the files and goes to the menu.
;; In: Y = the status
SHOW_ERROR_Y:
    tya

;; Shows an error, closes the files and goes to the menu.
;; In: A = the status, 128 to 199; a format's 255 (<XFORMAT>) shows as nonsense
SHOW_ERROR:
    sec
    sbc #100                        ; the first digit is taken to be 1
    ldx #'0'-1
SHOW_ERROR_TENS:
    inx
    sec
    sbc #10
    bpl SHOW_ERROR_TENS
    clc
    adc #'0'+10
    sta ERROR_TEXT_DIGITS+1
    stx ERROR_TEXT_DIGITS
    ldx #>ERROR_TEXT
    lda #<ERROR_TEXT
    jsr PRINT_MESSAGE
    jsr CLOSE_FILES
    jmp MENU

;; <SHOW_ERROR>'s message, with the last two digits put in it.
ERROR_TEXT:
    .byte "ERROR-   1"
ERROR_TEXT_DIGITS:
    .byte "28", EOL

;; Takes a hexadecimal number, up to 4 digits, from the line.
;; In: LINE_PLACE = where it is in <LINE>
;; Out: A = the number's low byte, X = the high byte, Y = the comma or end of line after it, LINE_PLACE = the place
;;   after that, CHARACTERS_LEFT = <HEX_DIGITS> when there were no digits, INPUT_FAILED = one less if it was wrong; then
;;   the others are of no use
;; Uses: HEX_VALUE
READ_ADDRESS:
    lda #HEX_DIGITS
    sta CHARACTERS_LEFT
    lda #0
    sta HEX_VALUE
    sta HEX_VALUE+1
READ_ADDRESS_DIGIT:
    ldx LINE_PLACE
    lda LINE,x
    inc LINE_PLACE
    cmp #EOL
    beq READ_ADDRESS_DONE
    cmp #','
    beq READ_ADDRESS_DONE
    jsr HEX_DIGIT
    bmi READ_ADDRESS_NOT_HEX
    ldy #3                          ; a digit is 4 bits
READ_ADDRESS_SHIFT:
    clc
    rol HEX_VALUE+1
    rol HEX_VALUE
    dey
    bpl READ_ADDRESS_SHIFT
    ora HEX_VALUE+1
    sta HEX_VALUE+1
    dec CHARACTERS_LEFT
    bpl READ_ADDRESS_DIGIT
    lda #<TOO_MANY_DIGITS_TEXT
    ldx #>TOO_MANY_DIGITS_TEXT
READ_ADDRESS_FAILED:
    jsr PRINT_MESSAGE
    dec INPUT_FAILED
    rts
READ_ADDRESS_DONE:
    tay
    lda HEX_VALUE+1
    ldx HEX_VALUE
    rts
READ_ADDRESS_NOT_HEX:
    lda #<NOT_HEX_TEXT
    ldx #>NOT_HEX_TEXT
    bne READ_ADDRESS_FAILED         ; always

;; <READ_ADDRESS>'s message for a fifth digit.
TOO_MANY_DIGITS_TEXT:
    .byte "TOO MANY DIGITS", EOL

;; <READ_ADDRESS>'s message for anything but a digit.
NOT_HEX_TEXT:
    .byte "INVALID HEXADECIMAL PARAMETER", EOL

;; Turns a character into a hexadecimal digit's value.
;; In: A = the character
;; Out: A = the value, or negative = set when it isn't a digit
;; Keeps: X, Y
HEX_DIGIT:
    sec
    sbc #'0'
    bmi HEX_DIGIT_WRONG
    cmp #10
    bmi HEX_DIGIT_DONE
    sec
    sbc #'A'-'9'-1
    cmp #10
    bmi HEX_DIGIT_WRONG
    cmp #16
    bmi HEX_DIGIT_DONE
HEX_DIGIT_WRONG:
    lda #$FF
HEX_DIGIT_DONE:
    cmp #0
    rts

;; Takes a drive's number from the line, 1 to 4, with or without a D before it.
;; In: LINE_PLACE = where it is in <LINE>, INPUT_FAILED = bit 7 set to do nothing
;; Out: A = the number, LINE_PLACE = the place after the comma or end of line, INPUT_FAILED = one less if it was wrong;
;;   then the others are of no use
;; Uses: X, Y
READ_DRIVE:
    bit INPUT_FAILED
    bmi READ_DRIVE_RETURN
    ldx LINE_PLACE
READ_DRIVE_CHARACTER:
    lda LINE,x
    inx
    cmp #'D'
    beq READ_DRIVE_CHARACTER
    sec
    sbc #'0'
    beq READ_DRIVE_WRONG
    bmi READ_DRIVE_WRONG
    cmp #LAST_DRIVE+1
    bpl READ_DRIVE_WRONG
    pha
READ_DRIVE_SKIP:
    lda LINE,x
    inx
    cmp #','
    beq READ_DRIVE_DONE
    cmp #EOL
    bne READ_DRIVE_SKIP
READ_DRIVE_DONE:
    stx LINE_PLACE
    pla
READ_DRIVE_RETURN:
    rts
READ_DRIVE_WRONG:
    dec INPUT_FAILED
    lda #<NEED_DRIVE_TEXT
    ldx #>NEED_DRIVE_TEXT
    jmp PRINT_MESSAGE

;; <READ_DRIVE>'s message.
NEED_DRIVE_TEXT:
    .byte "NEED D1 THRU D4", EOL

;; DUP.SYS's last byte in memory, and the first of the large buffer that a copy can have.
DUP_END:
    .byte 0
