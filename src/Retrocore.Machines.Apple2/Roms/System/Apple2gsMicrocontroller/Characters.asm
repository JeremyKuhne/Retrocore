; retrocore: style=strict
;; Which key each code of the bus is, and the character of a key by the layout and the modifier keys

;; The characters that Control repeats faster: the arrows, then the space bar and Delete with a mode.
FastCharacters:
    .byte $08, $15, $0B, $0A, ' ', $7F

.if ROM_VERSION = 3
;; The bits of Option, Control, Shift and Command in <BusModifiers>, by the number of <KeyCodes>.
ModifierBits:
    .byte 1 << OPTION_KEY, 1 << CONTROL_KEY, 1 << SHIFT_KEY, 1 << COMMAND_KEY

;; Caps Lock's number, which has no bit there.
MODIFIER_CAPS_LOCK = 4
.else
;; One of each modifier key in <BusModifiers>, by the number of <KeyCodes>: Option, Caps Lock, Shift, Command and
;; Control.
ModifierSteps:
    .byte %00010000, %00000010, %00000100, %01000000, %00000001

;; The bits that each of them has there.
ModifierMasks:
    .byte %00110000, %00000010, %00001100, %11000000, %00000001
.endif

;; In <LayoutTraits>, the keypad has a comma in place of the period.
KEYPAD_COMMA = %10000000

;; What each layout has besides its characters: <KEYPAD_COMMA>; in bits 4-6 where its special characters start, in
;; units of 32 bytes from <SpecialCharacters>; and in bits 0-2 the number of its table in <LayoutCharacters>.
LayoutTraits:
    .byte 0
    .byte 0
    .byte KEYPAD_COMMA | 2
    .byte KEYPAD_COMMA | (3 << 4)
    .byte KEYPAD_COMMA | 1
    .byte KEYPAD_COMMA | 3
    .byte KEYPAD_COMMA | (4 << 4) | 4
    .byte KEYPAD_COMMA | (5 << 4) | 4
    .byte 1 << 4
    .byte 2 << 4

; The numbers of <LayoutTraits> are those of the *Firmware Reference*: the United States, the United Kingdom, France,
; Denmark, Spain, Italy, Germany, Sweden, Dvorak and Canada.

;; The first code of the keypad, whose keys have characters in <KeyCodes> and not places.
FIRST_CHARACTER_CODE = $40

;; In <KeyCodes>, a modifier key.
MODIFIER = %11000000

;; In <KeyCodes>, a character for a code that has no place.
HAS_CHARACTER = %10000000

;; What each code of the bus is: a key's place among <KeyClasses>, <MODIFIER> and its number, or a character. From
;; <FIRST_CHARACTER_CODE> on, all are characters, and <HAS_CHARACTER> marks the period and the comma.
KeyCodes:
    .byte $02, $12, $0A, $22, $1A, $2A, $03, $0B, $13, $1B, HAS_CHARACTER | 0, $23, $09, $11, $19, $21
    .byte $29, $31, $08, $10, $18, $20, $28, $30, $3C, $48, $38, $4C, $40, $44, $4D, $49
    .byte $39, $45, $41, $3D, $36, $4A, $32, $4E, $3A, $42, $34, $3B, $4B, $2B, $33, $43
.if ROM_VERSION = 3
    .byte $01, $46, $35, $37, $36, 0, MODIFIER | 1, MODIFIER | 3, MODIFIER | 2, MODIFIER | 4, MODIFIER | 0
.else
    .byte $01, $46, $35, $37, $36, 0, MODIFIER | 4, MODIFIER | 3, MODIFIER | 2, MODIFIER | 1, MODIFIER | 0
.endif
    .byte $47, $4F, $3F, $3E, HAS_CHARACTER | 1
    .byte $7F, HAS_CHARACTER | '.', $15, '*', '?', '+', $08, $18, $0A, HAS_CHARACTER | ',', ' ', '/', $0D, $0B, '-', '('
    .byte ')', '=', '0', '1', '2', '3', '4', '5', '6', '7', $1B, '8', '9'

;; The size of <KeyCodes>.
KEY_CODES_SIZE = * - KeyCodes

;; Finds the character of a key.
;; In: KeyPlace = the key's place; Modifiers = the modifier keys
;; Out: Character = the character, with bit 7 set for a key of the keypad; Modifiers = what the layout made of them
.proc FindCharacter
    lda Languages
    and #$0F
    sta Layout
    tay
    lda KeyPlace
    .if ROM_VERSION = 1
    ; In the United Kingdom, the backslash's key and the one after it are exchanged, with the United
    ; States' characters.
    cpy #LAYOUT_UNITED_KINGDOM
    bne GetClass
    cmp #$35
    beq Exchange
    cmp #$34
    bne GetClass

    ;; Exchanges them.
    Exchange:
    eor #1
    ldm #LAYOUT_UNITED_STATES,Layout
    .endif

    ;; A key that has its character whatever the layout is. The keypad's have a row of 4 to 7 in the first six columns.
    GetClass:
    tax
    lda KeyClasses,X
    bpl CheckExchanged
    bbc 2,KeyPlace,NotKeypad
    cpx #6 * 8
    bcc GoKeep

    ;; Another key.
    NotKeypad:
    clb 7,A

    ;; Keeps it, with bit 7 for the keypad.
    GoKeep:
    bra KeepCharacter

    ;; The keys that France, Italy or Germany have elsewhere.
    CheckExchanged:
    bbc 6,A,HasNumber
    and #%00111111
    tax
    cpy #LAYOUT_GERMANY
    beq UseGermany
    lda FrenchKeys,X
    cpy #LAYOUT_FRANCE
    beq CheckSame
    cpy #LAYOUT_ITALY
    bne UseSame
    bbs 6,A,UseSame
    bra HasNumber

    ;; Germany's.
    UseGermany:
    lda GermanKeys,X

    ;; Bit 7 is for a key that stays.
    CheckSame:
    bbc 7,A,MaskNumber

    ;; It stays.
    UseSame:
    txa

    ;; The number.
    MaskNumber:
    and #%00111111

    ;; The key's number, which Dvorak changes for most keys.
    ;; In: A = the number
    HasNumber:
    tax
    cpy #LAYOUT_DVORAK
    bne CheckLetter
    cpx #DVORAK_KEYS_SIZE
    bcs CheckLetter
    lda DvorakKeys,X

    ;; A letter, or a key with characters of its own by Shift and Control.
    CheckLetter:
    tax
    cmp #KEY_LETTERS_SIZE
    bcs IsDigit
    lda KeyLetters,X
    bpl HasTable
    and #%00011111
    sta Character

    ;; A letter's case. Control makes the character that it is now.
    ;; In: Character = the letter's place in the alphabet
    SetCase:
    lda Modifiers
    bbs CONTROL_KEY,A,LetterDone
    seb 6,Character
    bbc CAPS_LOCK_KEY,A,CheckShift
    bbc SHIFT_KEY,A,LetterDone

    ; Caps Lock and Shift give a small letter in France, and elsewhere with a mode.
    ldy Layout
    cpy #LAYOUT_FRANCE
    beq MakeSmall
    bbs MODE_SHIFT_CAPS,Modes,MakeSmall

    ;; Shift.
    CheckShift:
    bbs SHIFT_KEY,A,LetterDone

    ;; A small letter.
    MakeSmall:
    seb 5,Character

    ;; Done.
    LetterDone:
    rts

    ;; The digits without Shift, whose carry adds the one that is missing.
    IsPlainDigit:
    txa
    adc #'0' - FIRST_DIGIT - 1

    ;; Keeps the character.
    KeepCharacter:
    sta Character
    rts

    ;; The numbers after the letters': the last keys before the digits, then the digits.
    IsDigit:
    sbc #KEY_LETTERS_SIZE - TABLE_KEYS_IN_LETTERS

    ;; The key's column in <LayoutCharacters>.
    ;; In: A = the column
    HasTable:
    sta Pointer
    tax

    ;; Shift and Caps Lock mean something else in France, and for the digits in Italy.
    ;; In: X = the column
    ChooseRow:
    lda Modifiers
    and #%00000111
    ldy Layout
    cpy #LAYOUT_FRANCE
    beq ChangeModifiers
    cpy #LAYOUT_ITALY
    bne GetRow
    cpx #FIRST_DIGIT
    bcc GetRow
    adc #ItalianModifiers - FrenchModifiers - 1

    ;; What they mean.
    ChangeModifiers:
    tay
    lda FrenchModifiers,Y
    sta Modifiers

    ;; The row: Control's, Shift's, or the one for neither, which has no digits.
    GetRow:
    ldy #0
    bbs CONTROL_KEY,A,HasRow
    ldy #TABLE_KEYS
    bbs SHIFT_KEY,A,HasRow
    ldy #2 * TABLE_KEYS
    cpx #FIRST_DIGIT
    bcs IsPlainDigit

    ;; The layout's table.
    ;; In: Y = the row's start
    HasRow:
    tya
    ldy Layout
    pha
    lda LayoutTraits,Y
    and #%00000111
    tay
    pla
    ldm #>LayoutCharacters,Pointer + 1

    ;; Goes on to it, a table at a time.
    NextTable:
    clc
    dey
    bmi HasOffset
    adc #TABLE_SIZE
    bcc NextTable
    inc Pointer + 1
    bra NextTable

    ;; The character is there.
    HasOffset:
    tay
    lda (Pointer),Y

    ;; A character of the table, or something else for bit 7.
    ;; In: A = the byte
    CheckTable:
    bpl CheckBoth
    bbc 6,A,IsSpecial

    ; A letter of the language: Caps Lock works for it only if the display has the same language.
    and #%00011111
    sta Character
    lda Languages
    jsr \SwapHalves
    and #%00000111
    cmp Layout
    beq GoSetCase
    clb CAPS_LOCK_KEY,Modifiers

    ;; As for the others.
    GoSetCase:
    bra SetCase

    ;; Control and Shift that give no control character are Shift alone.
    CheckBoth:
    bbc CONTROL_KEY,Modifiers,KeepCharacter
    bbc SHIFT_KEY,Modifiers,KeepCharacter
    cmp #' '
    bcc KeepCharacter
    clb CONTROL_KEY,Modifiers
    bra ChooseRow

    ;; A character that several layouts have different.
    IsSpecial:
    clc
    and #%00111111
    sta Scratch
    ldy Layout
    lda LayoutTraits,Y
    and #%01110000
    asl A
    adc Scratch
    tay
    lda SpecialCharacters,Y
    bra CheckTable
.endproc
