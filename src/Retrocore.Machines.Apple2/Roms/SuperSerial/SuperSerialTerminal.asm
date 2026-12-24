; retrocore: style=strict
;; Moving a block of memory, and terminal mode

;; Sends or receives the bytes from <Address1> to <Monitor:Address2>, without looking at them.
;; In: X = $Cn, overflow = receive
;; Also: BATCHIO (SSCM81)
.proc MoveBatch
    txa
    asl a
    asl a
    asl a
    asl a
    sta SlotOffset
    lda #0
    sta ErrorStatus,x
    bvs Receive

    ;; Also: MOVOUT (SSCM81)
    Send:
    ldy #0
    lda (Address1),y
    sta Character
    jsr WriteSerial
    jsr NextInRange
    bcc Send
    rts

    ;; Also: MOVIN (SSCM81)
    Receive:
    jsr CheckReceived
    bcc Receive
    lda SerialData,y
    ldy #0
    sta (Address1),y
    jsr NextInRange
    bcc Receive
    rts
.endproc

;; Runs terminal mode, if it is on, until something turns it off: a command, or a Control-R received.
;;
;; What comes in goes to the screen and what is typed goes out, with ESC as a shift key for the characters the Apple's
;; keyboard lacks. The shift's state is on the stack: <SHIFT_NONE>, <SHIFT_NEXT> or <SHIFT_LOCK>.
;; In: X = $Cn
;; Out: Character = a carriage return, if terminal mode was on
;; Also: CHECKTERM (SSCM81)
.proc RunTerminal
    lda CommandState,x
    bpl Return

    ;; Also: TERMMODE (SSCM81)
    Enter:
    ; Letters start uppercase. What is typed isn't shown: the other end sends it back.
    lda #SHIFT_LOCK
    pha
    lda #.lobyte(~MODE_ECHO)
    jsr Commands::DropFeeds::AndModes

    ;; Also: TERMNEXT (SSCM81)
    Next:
    ; Take what is under the cursor.
    ldy CursorColumn
    lda (TextBase),y
    sta Character

    ;; Also: TERMNEXT1 (SSCM81)
    Flash:
    ; Swap it with an underline now and then, as the random number seed that <ReadKeyboard> counts up goes by.
    lda #FLASH_BITS
    and RandomSeedHigh
    bne CheckMode
    ldy CursorColumn
    lda #UNDERLINE
    cmp (TextBase),y
    bne ShowCursor
    lda Character

    ;; Also: TERMNEXT2 (SSCM81)
    ShowCursor:
    sta (TextBase),y
    inc RandomSeedHigh
    inc RandomSeedHigh

    ;; Also: TERMNEXT3 (SSCM81)
    CheckMode:
    lda CommandState,x
    bmi CheckLine

    ;; Also: TERMEXIT (SSCM81)
    Exit:
    ; Terminal mode is off: BASIC gets a carriage return.
    jsr RestoreCursor
    pla
    lda #RETURN
    sta Character

    ;; Also: TERMRTS (SSCM81)
    Return:
    rts

    ;; Also: TERMACIAIN (SSCM81)
    CheckLine:
    jsr ReceiveCharacter
    bcc CheckKeys
    jsr RestoreCursor
    jsr CheckRemoteControl
    jsr ShowCharacter::Always
    jmp Next

    ;; Also: TERMKBDIN (SSCM81)
    CheckKeys:
    jsr ReadKeyboard
    bcc Flash
    bvs Next                        ; It was a command.

    ; With shifting off, the key goes as it is.
    lda Modes,x
    asl a
    bpl Send
    pla
    tay
    lda Character
    cpy #SHIFT_NEXT
    beq ShiftedKey
    bcs LockedKey

    ;; Also: TERMNORM (SSCM81)
    PlainKey:
    cmp #ESCAPE
    bne Letter

    ;; Also: TERMINC (SSCM81)
    NextShift:
    ; One ESC shifts the next key; two lock.
    iny

    ;; Also: TERMINC1 (SSCM81)
    StoreShift:
    tya
    pha
    jmp Next

    ;; Also: TERMLETTER (SSCM81)
    Letter:
    ; An unshifted letter is lowercase.
    cmp #'A' | HIGH_BIT
    bcc SendAndStoreShift
    cmp #('Z' | HIGH_BIT) + 1
    bcs SendAndStoreShift
    ora #LOWERCASE_BIT
    sta Character

    ;; Also: TERMSEND (SSCM81)
    SendAndStoreShift:
    tya
    pha

    ;; Also: TERMSEND1 (SSCM81)
    Send:
    jsr SendCharacter::Echo
    jmp Next

    ;; Also: TERMCAP (SSCM81)
    ShiftedKey:
    cmp #ESCAPE
    beq NextShift

    ; A shifted digit or colon is a character the keyboard lacks.
    cmp #'0' | HIGH_BIT
    bcc EndShift
    cmp #(':' | HIGH_BIT) + 1
    bcs EndShift
    tay
    lda ShiftedDigits - ('0' | HIGH_BIT),y
    sta Character

    ;; Also: TERMCAP1 (SSCM81)
    EndShift:
    ldy #SHIFT_NONE
    beq SendAndStoreShift           ; Always.

    ;; Also: TERMLOCK (SSCM81)
    LockedKey:
    ; An ESC unlocks.
    cmp #ESCAPE
    bne SendAndStoreShift
    ldy #SHIFT_NONE
    beq StoreShift                  ; Always.
.endproc

;; Terminal mode's shift: letters are lowercase.
SHIFT_NONE = 0

;; Terminal mode's shift: the next letter is uppercase, or the next digit one of <ShiftedDigits>.
SHIFT_NEXT = 1

;; Terminal mode's shift: letters are uppercase, and digits themselves.
SHIFT_LOCK = 2

;; The bits of the random number seed that are 0 when terminal mode's cursor changes.
FLASH_BITS = $07

;; What ESC makes of the digits 0 to 9 and the colon in terminal mode: characters the Apple II's keyboard lacks.
;; Also: TRANSLATE (SSCM81)
ShiftedDigits:
    .byte ESCAPE                    ; 0
    .byte $1C | HIGH_BIT            ; 1: FS.
    .byte $1F | HIGH_BIT            ; 2: US.
    .byte '[' | HIGH_BIT            ; 3
    .byte $5C | HIGH_BIT            ; 4: a backslash.
    .byte '_' | HIGH_BIT            ; 5
    .byte '{' | HIGH_BIT            ; 6
    .byte '|' | HIGH_BIT            ; 7
    .byte '}' | HIGH_BIT            ; 8
    .byte '~' | HIGH_BIT            ; 9
    .byte $7F | HIGH_BIT            ; The colon: a delete.
