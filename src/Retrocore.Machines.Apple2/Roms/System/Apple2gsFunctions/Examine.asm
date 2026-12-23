; retrocore: style=strict
;; Showing memory, $AA52-$AACF.

;; The characters printed as they are: from a blank up, but for the last one, a delete.
LAST_CHARACTER = $FF

;; The last column of 40.
LAST_COLUMN = 39

;; Shows memory from A1 to A2 (function $80), for the Monitor's commands: a line at a time, with the address, the bytes,
;; a "-" and their characters, or a period for the ones that do not print. Control-X stops it.
;;
;; A line ends where the address's bits in the mask of <Apple2gsMonitor:Commands::GetLineMask> are all 0: at 8 bytes in
;; 40 columns and 16 in 80.
.proc ExamineMemory
    jsr PrintAddress1
    lda Address1High
    sta Address4High
    lda Address1
    sta Address4

    ;; Prints a byte and a blank.
    NextByte:
    jsr ReadAddress1
    jsr CallHexByte
    jsr NextInRange
    bcs PrintCharacters
    jsr GetLineMask
    and Address1
    beq PrintCharacters
    jsr PrintBlank
    bra NextByte

    ;; Goes back to the line's first byte.
    PrintCharacters:
    lda Address4High
    sta Address1High
    lda Address4
    sta Address1
    lda #'-'
    jsr CallCharacterOut

    ;; Prints a character, with bit 7 set.
    NextCharacter:
    jsr ReadMemory
    ora #$80
    cmp #' '
    bcc Unprintable
    cmp #LAST_CHARACTER
    bne PrintIt

    ;; It does not print.
    Unprintable:
    lda #'.'

    ;; Prints it, and goes back up when the last column of 40 took it: the cursor goes to the next line's start, where
    ;; a new line would leave an empty one.
    PrintIt:
    tay
    lda CursorColumn
    beq NotLastColumn
    cmp #LAST_COLUMN
    php
    tya
    jsr CallCharacterOut
    plp
    bcc CheckKey
    jsr CallCursorUp
    bra CheckKey

    ;; Not in the last column of 40: in 80 columns the Monitor's column is always 0.
    NotLastColumn:
    tya
    jsr CallCharacterOut

    ;; Control-X stops.
    CheckKey:
    lda Keyboard
    and #%01111111
    cmp #Ascii::CAN
    bne Below
    bit KeyboardStrobe
    rts

    ;; Goes on to the end of the line, then of the range.
    Below:
    jsr NextInRange
    bcs AddToAddress3::Done
    jsr GetLineMask
    and Address1
    bne NextCharacter
    bra ExamineMemory
.endproc

;; Sets <Address3> to PC and Y more.
;; In: Y = what to add
;; Out: X = <Address3>, for <ReadMemory>
;; Keeps: Y
;; Entry:
;;   Done = only returns
.proc AddToAddress3
    rep #%00100000
    .a16
    clc
    tya
    adc ProgramCounter
    sta Address3
    sep #%00100000
    .a8
    ldx #Address3

    ;; Only returns.
    Done:
    rts
.endproc
