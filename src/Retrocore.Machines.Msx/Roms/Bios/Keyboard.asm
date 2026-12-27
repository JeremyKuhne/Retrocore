; retrocore: style=strict

;; The keyboard: reading its rows, the keys' characters, and the buffer of those typed.

;; Reads the keyboard's 11 rows, and puts the characters of the keys newly pressed in the buffer.
;; Out: zero = set if no key waits to be read
.proc ScanKeyboard
    IN A,[KeyboardRow]
    AND $F0
    LD C,A
    LD B,KEY_ROWS
    LD HL,NewKeys
    NextRow:
    LD A,C
    OUT [KeyboardRow],A
    IN A,[KeyboardColumns]
    LD [HL],A
    INC C
    INC HL
    DJNZ NextRow

    ; CTRL+SHIFT+GRAPH+CODE goes back to BASIC, if WarmStartEnabled lets it.
    LD A,[WarmStartEnabled]
    AND A
    JR Z,Compare
    LD A,[NewKeys+6]
    CP $E8
    JR NZ,Compare
    LD IX,WarmStart
    JP CallBasic

    Compare:
    LD DE,NewKeys
    LD B,KEY_ROWS
    NextCompare:
    DEC DE
    DEC HL
    LD A,[DE]
    CP [HL]
    JR NZ,Changed
    DJNZ NextCompare
    JR AddNewKeys

    ; A change starts the count to the repeat again.
    Changed:
    LD A,KEY_REPEAT_START
    LD [KeyRepeatCount],A
.endproc

;; Puts the characters of the keys that were up and are now down in the buffer.
;; Out: zero = set if no key waits to be read
.proc AddNewKeys
    LD B,KEY_ROWS
    LD HL,OldKeys
    LD DE,NewKeys
    NextRow:
    LD A,[DE]
    LD C,A
    XOR [HL]                            ; 1 for each key that was up and is down
    AND [HL]
    LD [HL],C
    CALL NZ,KeysOfRow
    INC DE
    INC HL
    DJNZ NextRow
.endproc

;; Asks whether a key waits to be read.
;; Out: zero = set if not; HL = <KeyBufferOut>
;; Keeps: BC, DE
.proc IsKeyWaiting
    LD HL,[KeyBufferOut]
    LD A,[KeyBufferIn]
    SUB L
    RET
.endproc

;; Asks whether a key waits to be read, and shows the other function keys when SHIFT goes down or up.
;; Interrupts are on when it returns.
;; Out: zero = set if not
;; Keeps: BC, DE, HL
.proc KeyWaiting
    EI
    PUSH HL
    PUSH DE
    PUSH BC
    CALL CheckTextScreen
    JR NC,Check

    ; The half shown and SHIFT differ?
    LD A,[FunctionKeysHalf]
    LD HL,NewKeys+6
    XOR [HL]
    LD HL,FunctionKeysShown
    AND [HL]
    RRCA
    CALL C,ShowFunctionKeys
    Check:
    CALL IsKeyWaiting
    POP BC
    POP DE
    POP HL
    RET
.endproc

;; Acts on the newly pressed keys of a row.
;; In: B = 11 minus the row; A = 1 for each key
;; Keeps: BC, DE, HL
.proc KeysOfRow
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH AF
    LD A,KEY_ROWS
    SUB B
    ADD A,A
    ADD A,A
    ADD A,A
    LD C,A
    LD B,8
    POP AF
    NextKey:
    RRA
    PUSH BC
    PUSH AF
    CALL C,KeyPressed
    POP AF
    POP BC
    INC C
    DJNZ NextKey
    JP CharacterOut::RestoreRegisters
.endproc

.if MODEL >= MODEL_FSA1WX
.include "JapaneseKeys.asm"
.else
;; The characters of the first 48 keys, those of rows 0 to 5: six tables, for SHIFT, GRAPH and CODE. 0 is no character
;; and 255 the dead key.
KeyCharacters:
    ; Alone.
    .byte '0', '1', '2', '3', '4', '5', '6', '7'
    .byte '8', '9', '-', '=', $5C, '[', ']', ';'
    .if MODEL = MODEL_CX5M
    .byte $27, CURRENCY, ',', '.', '/', $FF, 'a', 'b'
    .else
    .byte $27, '`', ',', '.', '/', $FF, 'a', 'b'
    .endif
    .byte 'c', 'd', 'e', 'f', 'g', 'h', 'i', 'j'
    .byte 'k', 'l', 'm', 'n', 'o', 'p', 'q', 'r'
    .byte 's', 't', 'u', 'v', 'w', 'x', 'y', 'z'

    ; With SHIFT.
    .byte ')', '!', '@', '#', '$', '%', '^', '&'
    .byte '*', '(', '_', '+', '|', '{', '}', ':'
    .byte '"', '~', '<', '>', '?', $FF, 'A', 'B'
    .byte 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J'
    .byte 'K', 'L', 'M', 'N', 'O', 'P', 'Q', 'R'
    .byte 'S', 'T', 'U', 'V', 'W', 'X', 'Y', 'Z'

    ; With GRAPH.
    .byte $09, $AC, $AB, $BA, $EF, $BD, $F4, $FB
    .byte $EC, $07, $17, $F1, $1E, $01, $0D, $06
    .byte $05, $BB, $F3, $F2, $1D, $FF, $C4, $11
    .byte $BC, $C7, $CD, $14, $15, $13, $DC, $C6
    .byte $DD, $C8, $0B, $1B, $C2, $DB, $CC, $18
    .byte $D2, $12, $C0, $1A, $CF, $1C, $19, $0F

    ; With SHIFT and GRAPH.
    .byte $0A, $00, $FD, $FC, $00, $00, $F5, $00
    .byte $00, $08, $1F, $F0, $16, $02, $0E, $04
    .byte $03, $F7, $AE, $AF, $F6, $FF, $FE, $00
    .byte $FA, $C1, $CE, $D4, $10, $D6, $DF, $CA
    .byte $DE, $C9, $0C, $D3, $C3, $D7, $CB, $A9
    .byte $D1, $00, $C5, $D5, $D0, $F9, $AA, $F8

    ; With CODE.
    .byte $EB, $9F, $D9, $BF, $9B, $98, $E0, $E1
    .if MODEL = MODEL_CX5M
    .byte $E7, $87, $EE, $E9, '`', $ED, $DA, $B7
    .else
    .byte $E7, $87, $EE, $E9, $00, $ED, $DA, $B7
    .endif
    .byte $B9, $E5, $86, $A6, $A7, $FF, $84, $97
    .byte $8D, $8B, $8C, $94, $81, $B1, $A1, $91
    .byte $B3, $B5, $E6, $A4, $A2, $A3, $83, $93
    .byte $89, $96, $82, $95, $88, $8A, $A0, $85

    ; With SHIFT and CODE.
    .byte $D8, $AD, $9E, $BE, $9C, $9D, $00, $00
    .byte $E2, $80, $00, $00, $00, $E8, $EA, $B6
    .byte $B8, $E4, $8F, $00, $A8, $FF, $8E, $00
    .byte $00, $00, $00, $99, $9A, $B0, $00, $92
    .byte $B2, $B4, $00, $A5, $00, $E3, $00, $00
    .byte $00, $00, $90, $00, $00, $00, $00, $00
.endif

;; Types a function key's text, or raises its event if <FunctionKeyTraps> says so and a program runs.
;; In: C = the key's number, from $35, plus 5 with SHIFT
.proc FunctionKey
    LD E,C
    LD D,0
    LD HL,FunctionKeyTraps-FIRST_FUNCTION_KEY
    ADD HL,DE
    LD A,[HL]
    AND A
    JR NZ,Trapped
    TypeText:
    EX DE,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    LD DE,FunctionKeys-FIRST_FUNCTION_KEY*16
    ADD HL,DE
    EX DE,HL
    NextCharacter:
    LD A,[DE]
    AND A
    RET Z
    CALL TypeCharacter
    AfterCharacter:
    INC DE
    JR NextCharacter
    Trapped:
    LD HL,[CurrentLine]
    INC HL
    LD A,H
    OR L
    JR Z,TypeText
    LD HL,KeyTraps-FIRST_FUNCTION_KEY*3
    ADD HL,DE
    ADD HL,DE
    ADD HL,DE
.endproc

;; Notes that an event BASIC traps has happened. The program's next statement goes to its line.
;; In: HL = the event's <Trap>
;; Keeps: BC, DE, HL
.proc RaiseEvent
    LD A,[HL]
    AND TRAP_ON
    RET Z
    LD A,[HL]
    OR TRAP_HAPPENED
    CP [HL]
    RET Z
    LD [HL],A
    XOR TRAP_ON | TRAP_HAPPENED
    RET NZ                              ; `STOP` holds it back for now
    LD A,[EventsWaiting]
    INC A
    LD [EventsWaiting],A
    RET
.endproc

;; HOME: clears the screen too, with SHIFT.
.proc HomeKey
    LD A,[NewKeys+6]
    RRCA
    LD A,CHAR_CLEAR_SCREEN
    SBC A,$00
    JR TypeCharacter
.endproc

;; A key that always types the same.
;; In: A = its number, from $30
;; Also: KYEASY (MSXTDB)
.proc PlainKey
    CALL HookKeyEasy
    LD E,A
    LD D,0
    LD HL,PlainKeyCodes-FIRST_PLAIN_KEY
    ADD HL,DE
    LD A,[HL]
    AND A
    RET Z
    JR TypeCharacter
.endproc

.if MODEL >= MODEL_FSA1WX
;; The kana key: turns kana typing off, or on as <StartKana> chooses.
.proc KanaKeyPressed
    LD HL,ScreenFlags
    BIT 0,[HL]
    JR Z,NotRoman
    XOR A
    RES 0,[HL]
    ToLight:
    JP SetKanaLight
    NotRoman:
    LD A,[DeadKey]
    INC A
    JP Z,StartKana::Store
    JP StartKana
.endproc
.else
;; The dead key: an accent for the next letter, 1 for a grave one, 2 with SHIFT for an acute one, 3 with CODE for a
;; circumflex and 4 with both for a diaeresis.
.proc DeadKeyPressed
    LD A,[NewKeys+6]
    LD E,A
    OR $FE
    BIT 4,E
    JR NZ,Store
    AND $FD
    Store:
    CPL
    INC A
    LD [DeadKey],A
    JR KeyClick
.endproc

;; Unused.
.proc UnusedKey
    .if MODEL < MODEL_NMS8250
    .byte 0, 0, 0
    RET
    .else
    .byte $0C                           ; what is left of a Japanese keyboard's kana key
    JP StartKana
    .endif
.endproc
.endif

;; CAPS LOCK: turns it on or off.
.proc CapsLockKey
    LD HL,CapsLock
    LD A,[HL]
    CPL
    LD [HL],A
    CPL
.endproc

;; Turns the CAPS LOCK light on or off.
;; In: A = 0 for on
;; Keeps: BC, DE, HL
.proc SetCapsLight
    AND A
    LD A,CAPS_LIGHT_BIT*2
    JR Z,Set
    INC A
    Set:
    OUT [PpiControl],A
    RET
.endproc

;; STOP, which <CheckBreak> acts on: <BreakFlag> gets 4, or 3 with CTRL.
.proc StopKey
    LD A,[NewKeys+6]
    RRCA
    RRCA
    LD A,3
    JR NC,Store
    INC A
    Store:
    LD [BreakFlag],A
    JR C,KeyClick
.endproc

;; Puts a character in the buffer, if there is room, and clicks. In an MSX2+ and after the extension ROM does it, and
;; makes kana of letters. BC and DE stay as they were, but in those DE does only for a function key's text or while no
;; kana are made, and BC never.
;; In: A = the character
.proc TypeCharacter
    .if MODEL < MODEL_FSA1WX
    LD HL,[KeyBufferIn]
    LD [HL],A
    CALL AfterKeyTyped
    LD A,[KeyBufferOut]
    CP L
    RET Z
    LD [KeyBufferIn],HL
    .else
    POP HL                              ; the return address: a function key's text stays as it is
    PUSH HL
    LD BC,FunctionKey::AfterCharacter
    OR A
    SBC HL,BC                           ; zero = set for a function key
    LD IX,Extension::TypeKana
    JP CallExtension
    .endif
.endproc

;; Clicks, once in an interrupt, if <KeyClickEnabled> says so.
;; Keeps: BC, DE, HL
.proc KeyClick
    LD A,[KeyClickEnabled]
    AND A
    RET Z
    LD A,[KeyClicked]
    AND A
    RET NZ
    LD A,SOUND_BIT*2+1
    LD [KeyClicked],A
    OUT [PpiControl],A
    LD A,$0A                            ; how long the sound output stays on
    Wait:
    DEC A
    JR NZ,Wait
.endproc

;; Turns the one-bit sound output on or off.
;; In: A = 0 for off
;; Keeps: BC, DE, HL
.proc SetSoundBit
    AND A
    LD A,SOUND_BIT*2
    JR Z,Set
    INC A
    Set:
    OUT [PpiControl],A
    RET
.endproc

.if MODEL >= MODEL_FSA1WX
.include "JapaneseCharacters.asm"
.else
;; A key of rows 0 to 5: its character is in <KeyCharacters>, whose table SHIFT, GRAPH and CODE choose.
;; In: C = the key's number
.proc CharacterKey
    LD A,[NewKeys+6]
    LD E,A
    RRA
    RRA
    PUSH AF                             ; carry: 0 with CTRL
    LD A,E
    CPL
    JR NC,WithControl

    ; Bit 0 is SHIFT and bit 1 GRAPH; CODE counts only without GRAPH.
    RRA
    RRA
    RLCA
    AND $03
    BIT 1,A
    JR NZ,GetCharacter
    BIT 4,E
    JR NZ,GetCharacter
    OR $04
    .byte $11                           ; LD DE takes the next two bytes
    WithControl:
    AND $01                             ; only SHIFT

    ; Each table has 48 characters.
    GetCharacter:
    LD E,A
    ADD A,A
    ADD A,E
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A
    LD E,A
    LD D,0
    LD HL,KeyCharacters
    ADD HL,DE
    LD B,D
    ADD HL,BC
    POP AF
    LD A,[HL]
    INC A
    JP Z,DeadKeyPressed                 ; the dead key
    DEC A
    RET Z
    JR C,TypeKey

    ; With CTRL, a letter types a control code.
    AND $DF
    SUB $40
    CP $20
    RET NC
    Type:
    JR TypeCharacter
.endproc

;; F1 to F5: F6 to F10 with SHIFT.
;; In: C = the key's number
.proc FunctionKeyPressed
    LD A,[NewKeys+6]
    RRCA
    JR C,Unshifted
    LD A,C
    ADD A,5
    LD C,A
    Unshifted:
    JP FunctionKey
.endproc

;; Types a key's character: a graphic one as two bytes, and a letter in capitals with CAPS LOCK, or with an accent after
;; the dead key.
;; In: A = the character
.proc TypeKey
    CP $20
    JR NC,NotGraphic

    ; A graphic character is 1, and then its code plus $40.
    PUSH AF
    LD A,CHAR_GRAPHIC_HEADER
    CALL TypeCharacter
    POP AF
    ADD A,$40
    JR CharacterKey::Type
    NotGraphic:
    LD HL,CapsLock
    INC [HL]
    DEC [HL]
    JR Z,NoCapsLock
    CP 'a'
    JR C,Capital
    CP 'z'+1
    JR NC,Capital
    AND $DF

    ; After the dead key, a vowel or Y takes its accent.
    NoCapsLock:
    LD DE,[DeadKey]
    INC E
    DEC E
    JR Z,CharacterKey::Type
    LD D,A
    OR $20
    LD HL,AccentedLetters-1
    LD C,6
    CPDR
    LD A,D
    JR NZ,CharacterKey::Type
    INC HL
    LD C,6
    NextAccent:
    ADD HL,BC
    DEC E
    JR NZ,NextAccent
    LD A,[HL]
    BIT 5,D
    JR NZ,CharacterKey::Type

    ; Letters past Z have their own capitals.
    Capital:
    .if MODEL < MODEL_NMS8250
    LD C,32
    LD HL,Capitals-1
    CPDR
    JR NZ,CharacterKey::Type
    LD C,32
    .else
    LD C,31
    LD HL,Capitals-1
    CPDR
    JR NZ,CharacterKey::Type
    LD C,31
    .endif
    INC HL
    ADD HL,BC
    LD A,[HL]
    JR CharacterKey::Type
.endproc

;; Acts on a newly pressed key, as <KeyRoutines> says for its number.
;; In: C = the number: eight times its row, plus its column
;; Also: KEYCOD (MSXTDB)
.proc KeyPressed
    LD A,C
    LD HL,KeyRoutines
    CALL HookKeyDown
    LD D,>CharacterKey                  ; all the routines are in page $0F
    NextRange:
    CP [HL]
    INC HL
    LD E,[HL]
    INC HL
    PUSH DE
    RET C
    POP DE
    JR NextRange
.endproc

;; What the keys from row 6 on type, 0 for nothing.
PlainKeyCodes:
    .byte 0, 0, 0, 0, 0, 0, 0, 0                          ; row 6: SHIFT, CTRL, GRAPH, CAPS LOCK, CODE, F1 to F3

    ; Row 7: F4, F5, ESC, TAB, STOP, BS, SELECT, RETURN. Row 8: the space bar, HOME, INS, DEL and the cursor keys.
    .byte 0, 0, CHAR_ESCAPE, CHAR_TAB, 0, CHAR_BACKSPACE, CHAR_SELECT, CHAR_RETURN
    .byte " ", CHAR_CLEAR_SCREEN, CHAR_INSERT, CHAR_RUBOUT, CHAR_LEFT, CHAR_UP, CHAR_DOWN, CHAR_RIGHT

    .if MODEL = MODEL_SVI728
    .byte "+-*/", 0, 0, 0, 0                              ; row 9: the keypad's four
    .byte 0, 0, 0, 0, 0, 0, 0, 0                          ; row 10
    .elseif MODEL >= MODEL_NMS8250
    .byte "*+/01234"                                      ; row 9: the keypad's
    .byte "56789-,."                                      ; row 10
    .else
    .byte 0, 0, 0, "01234"                                ; row 9: a keypad's
    .byte "56789-,."                                      ; row 10
    .endif

;; Forgets the dead key, and goes on as <NextKeyPlace>.
;; Out: HL, A = as <NextKeyPlace> gives them
.proc AfterKeyTyped
    XOR A
    LD [DeadKey],A
    JR NextKeyPlace
.endproc

;; The letters that take an accent.
Vowels:
    .byte "aeiouy"

;; The six letters with each accent: grave, acute, circumflex and diaeresis.
AccentedLetters:
    .byte $85, $8A, $8D, $95, $97, "y"
    .byte $A0, $82, $A1, $A2, $A3, "y"
    .byte $83, $88, $8C, $93, $96, "y"
    .byte $84, $89, $8B, $94, $81, $98

.if MODEL < MODEL_NMS8250
;; The letters past Z that have capitals.
SmallLetters:
    .byte $81, $82, $84, $86, $87, $91, $94, $A4, $B1, $B3, $B5, $B7, $B9, $83, $85, $88
    .byte $89, $8A, $8B, $8C, $8D, $93, $95, $96, $97, $98, $A0, $A1, $A2, $A3, "ey"

;; Their capitals, some without the accent.
Capitals:
    .byte $9A, $90, $8E, $8F, $80, $92, $99, $A5, $B0, $B2, $B4, $B6, $B8, "AAEEEIIIOOUUYAIOUEY"
    .byte 0, 0, 0
.else
;; The letters past Z that have capitals, and y.
SmallLetters:
    .byte $83, $88, $8C, $93, $96, $84, $89, $8B, $94, $81, $98
    .byte $A0, $82, $A1, $A2, $A3, $85, $8A, $8D, $95, $97
    .byte $B1, $B3, $B5, $B7, $A4, $86, $87, $91, $B9, "y"

;; Their capitals, some without the accent.
Capitals:
    .byte "AEIOU", $8E, "EI", $99, $9A, "Y"
    .byte "A", $90, "IOUAEIOU"
    .byte $B0, $B2, $B4, $B6, $A5, $8F, $80, $92, $B8, "Y"

;; What is left of a Japanese ROM's `GraphicCharacters`.
UnusedCapitals:
    .byte $51, $00, $5C, $48, $00
.endif
.endif

;; Goes to the next place in <KeyBuffer>, whose end is followed by its start.
;; In: HL = the place
;; Out: HL = the next; A = its low byte before the wrap
;; Keeps: BC, DE
.proc NextKeyPlace
    INC HL
    LD A,L
    CP <(KeyBuffer+40)
    RET NZ
    LD HL,KeyBuffer
    RET
.endproc

;; Waits for a key, with the cursor shown.
;; Out: A = its character
;; Keeps: BC, DE, HL
.proc CharacterIn
    PUSH HL
    PUSH DE
    PUSH BC
    CALL HookCharacterIn
    CALL KeyWaiting
    JR NZ,Take
    CALL ShowCursorForInput
    Wait:
    CALL KeyWaiting
    JR Z,Wait
    CALL HideCursorAfterInput

    ; Forget STOP, but not CTRL+STOP.
    Take:
    LD HL,BreakFlag
    LD A,[HL]
    CP 4
    JR NZ,Read
    LD [HL],0
    Read:
    LD HL,[KeyBufferOut]
    LD C,[HL]
    CALL NextKeyPlace
    LD [KeyBufferOut],HL
    LD A,C
    JP CharacterOut::RestoreRegisters
.endproc

;; Acts on STOP and CTRL+STOP while BASIC is in a statement: it can't go on after it.
;; Keeps: BC, DE, HL
.proc CheckBreakRunning
    PUSH HL
    LD HL,0
    CALL CheckBreak
    POP HL
    RET
.endproc
