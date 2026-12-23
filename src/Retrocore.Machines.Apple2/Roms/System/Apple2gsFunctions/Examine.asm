; retrocore: style=strict
;; Showing memory, $AA52-$AACF.

;; The characters printed as they are: from a blank up, but for the last one, a delete.
LAST_CHARACTER = $FF

;; The last column of 40.
LAST_COLUMN = 39

.if ROM_VERSION = 3
;; Starts <ExamineMemory> (function $80) for a range that may end in another bank than it starts in. One that ends in a
;; lower bank shows one byte.
.proc StartExamine
    lda TypedBank
    cmp EndBank
    beq ExamineMemory
    bcc ExamineMemory::FirstBank
    stz Address2
    stz Address2High
    ; Falls into ExamineMemory.
.endproc
.endif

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
.if ROM_VERSION = 3

    ;; Starts a range that ends in a higher bank: the first part goes to the end of the first one.
    FirstBank:
    lda Address2High
    pha
    lda Address2
    pha
    lda #$FF
    sta Address2High
    sta Address2

    ;; Shows a line.
    NextLine:
    bra ExamineMemory
.endif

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
.if ROM_VERSION = 3
    jsr TakeKey
    bpl Below
.else
    lda Keyboard
.endif
    and #%01111111
    cmp #Ascii::CAN
.if ROM_VERSION = 3
    beq Stop
    cmp #Ascii::DC3
    bne Below

    ;; Control-S waits for another key.
    WaitForKey:
    jsr TakeKey
    bpl WaitForKey
    bra Below

    ;; Stops. Before the last bank, the A2 that <FirstBank> kept is still on the stack.
    Stop:
    lda TypedBank
    cmp EndBank
    beq Leave
    sta EndBank
    pla
    pla

    ;; Returns.
    Leave:
.else
    bne Below
    bit KeyboardStrobe
.endif
    rts

    ;; Goes on to the end of the line, then of the range.
    Below:
    jsr NextInRange
.if ROM_VERSION = 3
    bcs NextBank
    jsr GetLineMask
    and Address1
    bne NextCharacter

    ;; Shows a line, by the other branch.
    Again:
    bra NextLine

    ;; The range goes on in the next bank, up to <EndBank>.
    NextBank:
    phb
    jsr SetFirmwareDataBank
    inc a:TypedBank
    lda a:TypedBank
    beq Done
    cmp a:EndBank
    beq LastBank
    bcs Done
    plb
    stz Address1High
    stz Address1
    lda #$FF
    sta Address2High
    sta Address2
    bra Again

    ;; The last bank ends at the A2 that <FirstBank> kept. A1 stays where the bank before ended: at 0.
    LastBank:
    plb
    pla
    sta Address2
    pla
    sta Address2High
    bra Again

    ;; The end.
    Done:
    dec a:TypedBank
    lda TypedBank
    sta EndBank
    plb
    rts
.else
    bcs AddToAddress3::Done
    jsr GetLineMask
    and Address1
    bne NextCharacter
    bra ExamineMemory
.endif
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
