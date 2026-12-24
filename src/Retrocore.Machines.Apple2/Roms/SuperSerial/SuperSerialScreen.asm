; retrocore: style=strict
;; The keyboard and the screen

;; Looks for a key, unless the keyboard is off.
;; In: X = $Cn
;; Out: carry = there was a key, A = it, with bit 7 set
;; Keeps: X, Y
;; Entry:
;;   Always = looks even if the keyboard is off; the negative flag then says whether there was a key, not the carry
;; Also: CKKBD (SSCM81)
.proc CheckKeyboard
    clc
    lda Modes,x
    and #MODE_KEYBOARD
    beq Done

    ;; Also: CKKBD1 (SSCM81)
    Always:
    lda Keyboard
    bpl Done
    sta KeyboardStrobe
    sec

    ;; Also: CKKBDXIT (SSCM81)
    Done:
    rts
.endproc

;; Looks for a key for BASIC, and takes a whole command when the key starts one.
;; In: X = $Cn, Character = the character under the cursor
;; Out: carry = there was a key, overflow = it was a command, Character = the key, or a carriage return after a command
;; Keeps: X
;; Also: GETKBD (SSCM81)
.proc ReadKeyboard
    ; Waiting stirs BASIC's random numbers.
    inc RandomSeed
    bne Look
    inc RandomSeedHigh

    ;; Also: GETKBD1 (SSCM81)
    Look:
    jsr CheckKeyboard
    clv
    bcc CheckKeyboard::Done
    jsr RestoreCursor

    ; A command character starts a command, except in the emulations.
    and #.lobyte(~HIGH_BIT)
    cmp CommandCharacter,x
    bne GotKey
    ldy SlotOffset
    lda Switches1,y
    lsr a
    bcs GotKey

    ;; Also: KBDESC (SSCM81)
    StartCommand:
    ldy #PROMPT_LENGTH - 1

    ;; Also: PROMPTLOOP (SSCM81)
    ShowPrompt:
    lda Prompt,y
    sta Character
    tya
    pha
    jsr ShowCharacter::Always
    pla
    tay
    dey
    bpl ShowPrompt
    lda #STATE_STARTED
    jsr Commands::SetState

    ;; Also: GETCMD (SSCM81)
    NextKey:
    jsr CheckKeyboard::Always
    bpl NextKey
    cmp #BACKSPACE
    beq StartCommand
    sta Character
    jsr ShowCharacter::Always
    jsr CheckCommand
    lda CommandState,x
    and #COMMAND_STATE
    bne NextKey

    ; BASIC gets a carriage return in the command's place.
    lda #RETURN
    sta Character
    bit SaveRegisters::Return

    ;; Also: GETKBDONE (SSCM81)
    GotKey:
    sec
    rts
.endproc

;; What <ReadKeyboard> shows for a command, last character first: a carriage return and "APPLE SSC:".
;; Also: PROMPTBL (SSCM81)
Prompt:
    .byte ':' | HIGH_BIT
    .byte 'C' | HIGH_BIT, 'S' | HIGH_BIT, 'S' | HIGH_BIT
    .byte SPACE
    .byte 'E' | HIGH_BIT, 'L' | HIGH_BIT, 'P' | HIGH_BIT, 'P' | HIGH_BIT, 'A' | HIGH_BIT
    .byte RETURN

;; The length of <Prompt>.
PROMPT_LENGTH = * - Prompt

;; Shows a character, if the echo is on.
;;
;; In communications mode another card may show it, by its own output routine; otherwise the Apple's screen does.
;; In: X = $Cn, Character = the character
;; Keeps: X
;; Entry:
;;   Always = shows it whether the echo is on or not
;; Also: SCREENOUT (SSCM81)
.proc ShowCharacter
    lda Modes,x
    bpl Return

    ;; Also: SCREENOUT1 (SSCM81)
    Always:
    lda Modes,x
    and #MODE_COMMUNICATIONS
    beq OnScreen
    lda CommandState,x
    and #SCREEN_SLOT
    beq OnScreen

    ; The other card takes the shared pages as it runs, so call it from the card's own page, which an RTS reaches.
    txa
    pha
    lda #.lobyte(SendToCard - 1)
    pha

    ;; Also: NOOUT (SSCM81)
    Return:
    rts

    ;; Also: ASCREEN (SSCM81)
    OnScreen:
    ; Lowercase, and maybe uppercase, change as the options say.
    jsr GetLetterOption
    ora #HIGH_BIT
    cmp #LOWERCASE
    bcc CheckUppercase
    eor LowercaseMasks,y

    ;; Also: TOSCREEN (SSCM81)
    Show:
    jmp ScreenOutNoInverse

    ;; Also: TESTLETTER (SSCM81)
    CheckUppercase:
    cmp #'A' | HIGH_BIT
    bcc Show
    cmp #('Z' | HIGH_BIT) + 1
    bcs Show
    eor UppercaseMasks,y
    bcc Show                        ; Always.
.endproc

;; What turns an uppercase letter into its inverse, on the screen.
TO_INVERSE = $C0

;; What changes a lowercase character for each letter option: to uppercase, not at all, to inverse, to uppercase.
;; Also: LCMASK (SSCM81)
LowercaseMasks:
    .byte LOWERCASE_BIT, 0, TO_INVERSE | LOWERCASE_BIT, LOWERCASE_BIT

;; What changes an uppercase letter for each letter option: only the last makes it inverse.
;; Also: UCMASK (SSCM81)
UppercaseMasks:
    .byte 0, 0, 0, TO_INVERSE

;; What changes an inverse letter back for each letter option: to lowercase with the third, uppercase with the last.
;; Also: REVMASK (SSCM81)
FromScreen:
    .byte 0, 0, TO_INVERSE | LOWERCASE_BIT, TO_INVERSE

;; Finds how letters are to show.
;; In: X = $Cn
;; Out: A = <Character>, Y = the letter option, 0 to 3
;; Keeps: X
;; Also: GETXLATE (SSCM81)
.proc GetLetterOption
    ; Bits 7-6 go around through the carry to bits 1-0.
    lda Options,x
    rol a
    rol a
    rol a
    and #OPTION_MASK
    tay
    lda Character
    rts
.endproc
