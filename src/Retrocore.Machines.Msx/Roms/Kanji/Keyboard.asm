; retrocore: style=strict

;; THE KEYBOARD ($5377-$5859)
;;
;; While the driver is on it scans the keyboard itself, in place of the BIOS, as most of the BIOS's characters above $7F
;; are no use here: the kana keys type hiragana, half as wide as a kanji, and those then go into the buffer as two bytes
;; of shift JIS each. The work area is the BIOS's own. GRAPH doesn't type graphic characters.

;; What <HookTimer> calls at each interrupt of the video chip: scans the keyboard, if the driver is on, and goes on with
;; the handler that was there before, if there was one. AF stays if there was none.
;; In:    A = the video chip's status
.proc TimerHandler
    EI
    PUSH AF

    ; The driver is on if its hooks are in place.
    LD A,[HookTextScreen]
    CP $C9
    JR Z,GoOn
    CALL ScanKeys
    LD HL,KeyScanCount
    INC [HL]                            ; so that the BIOS never comes to its own scan
    GoOn:
    LD A,[SavedTimerHook]
    CP $C9
    JR Z,NoOther
    PUSH AF
    POP IY
    LD IX,[SavedTimerHook + 1]
    POP AF
    JP Bios::CallSlot
    NoOther:
    POP AF
    RET
.endproc

;; Reads the joystick's buttons, the space bar and the keyboard at every second interrupt, and types what is pressed.
.proc ScanKeys
    LD HL,KeyScanCount
    DEC [HL]
    RET NZ
    LD [HL],2

    ; The buttons only matter if one of them has its trap on, with `STRIG ON`.
    LD HL,TriggerTraps
    LD A,[HL]
    LD HL,TriggerTraps + 3
    OR [HL]
    LD HL,TriggerTraps + 6
    OR [HL]
    LD HL,TriggerTraps + 9
    OR [HL]
    LD HL,TriggerTraps + 12
    OR [HL]
    RRCA
    JR NC,ScanKeyboard
    XOR A
    CALL ReadJoystick
    AND $30
    PUSH AF
    LD A,1
    CALL ReadJoystick
    AND $30
    RLCA
    RLCA
    POP BC
    OR B
    PUSH AF
    CALL ReadSpaceBar
    AND 1
    POP BC
    OR B
    LD C,A

    ; A bit for each that went from up, 1, to down.
    LD HL,TriggerState
    XOR [HL]
    AND [HL]
    LD [HL],C
    LD C,A
    RRCA
    LD HL,TriggerTraps
    CALL C,RaiseEvent
    RL C
    LD HL,TriggerTraps + 12
    CALL C,RaiseEvent
    RL C
    LD HL,TriggerTraps + 6
    CALL C,RaiseEvent
    RL C
    LD HL,TriggerTraps + 9
    CALL C,RaiseEvent
    RL C
    LD HL,TriggerTraps + 3
    CALL C,RaiseEvent
    ScanKeyboard:
    XOR A
    LD [KeyClicked],A
    CALL ScanMatrix

    ; If the buffer is empty and a key is down for long enough, all keys that are down count as pressed again.
    RET NZ
    LD HL,KeyRepeatCount
    DEC [HL]
    RET NZ
    LD [HL],1
    LD HL,OldKeys
    LD DE,OldKeys + 1
    LD BC,KEY_ROWS - 1
    LD [HL],$FF
    LDIR
    JP ScanMatrix::TypeNew
.endproc

;; Reads the keyboard, and types the keys that went down.
;; Out:   zero = set if <KeyBuffer> is empty
.proc ScanMatrix
    IN A,[KeyboardRow]
    AND $F0
    LD C,A
    LD B,$0B
    LD HL,NewKeys
    ReadRow:
    LD A,C
    OUT [KeyboardRow],A
    IN A,[KeyboardColumns]
    LD [HL],A
    INC C
    INC HL
    DJNZ ReadRow

    ; SHIFT, CTRL, GRAPH and the kana key together start BASIC again, if that is allowed.
    LD A,[WarmStartEnabled]
    AND A
    JR Z,Compare
    LD A,[NewKeys + 6]
    CP $E8
    JR NZ,Compare
    LD IX,Basic::WarmStart
    JP Bios::CallBasic

    ; If anything changed, a key repeats only after 20 scans.
    Compare:
    LD DE,NewKeys
    LD B,$0B
    CompareRow:
    DEC DE
    DEC HL
    LD A,[DE]
    CP [HL]
    JR NZ,Changed
    DJNZ CompareRow
    JR TypeNew
    Changed:
    LD A,$14
    LD [KeyRepeatCount],A
    TypeNew:
    LD B,$0B
    LD HL,OldKeys
    LD DE,NewKeys
    NextRow:
    LD A,[DE]
    LD C,A
    XOR [HL]
    AND [HL]
    LD [HL],C
    CALL NZ,TypeRow
    INC DE
    INC HL
    DJNZ NextRow
    LD HL,[KeyBufferOut]
    LD A,[KeyBufferIn]
    SUB L
    RET
.endproc

;; Types the keys of a row that went down.
;; In:    A = a bit for each key that did, B = the rows left, with this one
;; Keeps: BC, DE, HL
.proc TypeRow
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH AF

    ; The number of the row's first key.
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
    CALL C,TypeKey
    POP AF
    POP BC
    INC C
    DJNZ NextKey
    POP BC
    POP DE
    POP HL
    RET
.endproc

;; How the keys are typed: each entry is the key's number that it ends before, and a routine.
KeyRoutines:
    .byte 10
    .word TypeDigit                     ; 0 to 9
    .byte $16
    .word TypeSign                      ; the keys for signs
    .byte $30
    .word TypeLetter                    ; A to Z
    .byte $33
    .word TypeOther                     ; SHIFT, CTRL and GRAPH
    .byte $34
    .word CapsKey                       ; CAPS
    .byte $35
    .word KanaKey                       ; the kana key
    .byte $3A
    .word TypeFunctionKey               ; F1 to F5
    .byte $3C
    .word TypeOther                     ; ESC and TAB
    .byte $3D
    .word StopKey                       ; STOP
    .byte $41
    .word TypeOther                     ; BS, SELECT, RETURN and the space bar
    .byte $42
    .word TypeHome                      ; HOME
    .byte $FF
    .word TypeOther                     ; the rest

;; What 0 to 9 type with SHIFT. $FF is nothing.
ShiftedDigits:
    .byte $FF, "!", $22, "#$%&'()"

;; What makes the letters with CTRL and SHIFT, CTRL, SHIFT and neither.
LetterRoutines:
    .word PutKey, PutKey, TypeLetter::Shifted, TypeLetter::Unshifted

;; The tables of the signs with CTRL and SHIFT, CTRL, SHIFT and neither. They start at key number 10.
SignTables:
    .word PlainSigns + 36 - 10, PlainSigns + 24 - 10, PlainSigns + 12 - 10, PlainSigns - 10

;; What the twelve keys for signs type, from number 10 on: alone, with SHIFT, with CTRL, and with both. $FF is nothing.
;;
;; Then come the keys from number $30 on, for which this counts as a table from number 0.
PlainSigns:
    .byte "-^", $5C, "@[;:],./", $FF
    .byte "=~|`{+*}<>?_"
    .byte "-", $1E, $1C, 0, $1B, ";:", $1D, ",./", $FF
    .byte "=", $1E, $1C, 0, $1B, "+*", $1D, "<>?", $1F

;; What the keys from number $30 on type; 0 is nothing.
OtherKeys:
    .res 10, 0                          ; SHIFT to F5
    .byte CHAR_ESCAPE, CHAR_TAB, 0, CHAR_BACKSPACE, CHAR_SELECT, CHAR_RETURN
    .byte ' ', CHAR_CLEAR_SCREEN, CHAR_INSERT, CHAR_RUBOUT, CHAR_LEFT, CHAR_UP, CHAR_DOWN, CHAR_RIGHT
    .byte "*+/0123456789-,."            ; the numeric keys

;; Types a key.
;; In:    C = its number, from 0: 8 times its row in the matrix, and its column
.proc TypeKey
    LD A,C
    CP $FF
    RET Z
    LD HL,KeyRoutines
    CALL HookKeyDown

    ; The keys for characters type kana if that is on, but not with CTRL. With GRAPH and without CTRL
    ; they do nothing.
    CP FIRST_PLAIN_KEY
    JR NC,Find
    LD A,[NewKeys + 6]
    RRCA
    RRCA
    JR NC,NotKana
    RRCA
    RET NC
    LD A,[DeadKey]
    AND A
    JP NZ,TypeKana
    NotKana:
    LD A,C
    Find:
    CP [HL]
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    PUSH DE
    RET C                               ; goes to the routine
    POP DE
    JR Find
.endproc

;; 0 to 9.
;; In:    A/C = the key's number
.proc TypeDigit
    ADD A,$30
    LD B,A
    LD A,[NewKeys + 6]
    RRCA
    LD A,B
    JR C,Put
    LD B,0
    LD HL,ShiftedDigits
    ADD HL,BC
    LD A,[HL]
    CP $FF
    RET Z
    Put:
    JP PutKey
.endproc

;; A to Z.
;; In:    C = the key's number
.proc TypeLetter
    LD A,[NewKeys + 6]
    AND 3
    ADD A,A
    LD E,A
    LD D,0
    LD HL,LetterRoutines
    ADD HL,DE
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A

    ; 1 to 26, which is the character with CTRL.
    LD A,C
    SUB $15
    JP [HL]
    Shifted:
    ADD A,$20

    ; Small if both SHIFT and CAPS say so, or neither.
    Unshifted:
    LD B,A
    LD A,[CapsLock]
    CPL
    AND $20
    XOR B
    ADD A,$40
    JR TypeDigit::Put
.endproc

;; The keys for signs.
;; In:    C = the key's number
.proc TypeSign
    LD HL,SignTables
    LD A,[NewKeys + 6]
    AND 3
    ADD A,A
    LD E,A
    LD D,0
    ADD HL,DE
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    LD E,C
    ADD HL,DE
    LD A,[HL]
    CP $FF
    JP NZ,PutKey
    RET
.endproc

;; F1 to F10: types the key's text, or does what `ON KEY GOSUB` says.
;; In:    C = the key's number
.proc TypeFunctionKey
    LD A,[NewKeys + 6]
    RRCA
    JR C,HasNumber
    LD A,C
    ADD A,5
    LD C,A
    HasNumber:
    LD E,C
    LD D,0
    LD HL,FunctionKeyTraps - FIRST_FUNCTION_KEY
    ADD HL,DE
    LD A,[HL]
    AND A
    JR NZ,PutOfFunctionKey::Trap
    PutText:
    EX DE,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    LD DE,FunctionKeys - 16 * FIRST_FUNCTION_KEY
    ADD HL,DE
    EX DE,HL
    DEC DE
    SkipOne:
    INC DE
    NextCharacter:
    LD A,[DE]
    INC DE
    AND A
    RET Z
    CALL IsSingleByte
    JR C,PutLast

    ; Kanji go into the buffer whole, or not at all while the converter reads the keys.
    LD B,A
    LD A,[DE]
    AND A
    RET Z
    CALL IsNotSecondByte
    JR C,SkipOne
    LD A,[KanjiFlags]
    BIT 5,A
    JR NZ,SkipOne
    LD A,B
    CALL PutOfFunctionKey
    LD A,[DE]
    INC DE
    PutLast:
    CALL PutOfFunctionKey
    JR NextCharacter
.endproc

;; <PutKey>, which knows by its return address that the character comes from a function key.
;; In:    A = the character
.proc PutOfFunctionKey
    CALL PutKey
    Return:
    RET

    ; Without a program running there is no trap.
    Trap:
    LD HL,[CurrentLine]
    INC HL
    LD A,H
    OR L
    JR Z,TypeFunctionKey::PutText
    LD HL,KeyTraps - 3 * FIRST_FUNCTION_KEY
    ADD HL,DE
    ADD HL,DE
    ADD HL,DE
.endproc

;; Notes that an event happened, for a trap that is on, as the BIOS does.
;; In:    HL = the trap
.proc RaiseEvent
    LD A,[HL]
    AND 1
    RET Z
    LD A,[HL]
    OR 4
    CP [HL]
    RET Z
    LD [HL],A
    XOR 5
    RET NZ
    LD A,[EventsWaiting]
    INC A
    LD [EventsWaiting],A
    RET
.endproc

;; HOME, or CLS with SHIFT.
.proc TypeHome
    LD A,[NewKeys + 6]
    RRCA
    LD A,CHAR_CLEAR_SCREEN
    SBC A,0                             ; one less without SHIFT
    JR PutKey
.endproc

;; The keys that type the same with SHIFT.
;; In:    A = the key's number
.proc TypeOther
    CALL HookKeyEasy
    LD E,A
    LD D,0
    LD HL,PlainSigns
    ADD HL,DE
    LD A,[HL]
    AND A
    RET Z
    JR PutKey
.endproc

;; CAPS: turns capitals on or off, and the key's light.
.proc CapsKey
    LD HL,CapsLock
    LD A,[HL]
    CPL
    LD [HL],A
    CPL
    AND A
    LD A,$0C
    JR Z,SetLight
    INC A
    SetLight:
    OUT [PpiControl],A
    RET
.endproc

;; STOP, or CTRL+STOP, which is typed as CTRL+C as well.
.proc StopKey
    LD A,[NewKeys + 6]
    RRCA
    RRCA
    LD A,3
    JR NC,SetFlag
    INC A
    SetFlag:
    LD [BreakFlag],A
    JR C,ClickKey
.endproc

;; Puts a character that was typed in the buffer.
;; In:    A = the character
;; Keeps: DE
.proc PutKey
    ; Zero set for one of a function key's text.
    POP HL
    PUSH HL
    LD BC,PutOfFunctionKey::Return
    OR A
    SBC HL,BC
    PUSH DE
    CALL AddKey
    POP DE
    RET
.endproc

;; Makes a key's click, once for each scan.
.proc ClickKey
    LD A,[KeyClickEnabled]
    AND A
    RET Z
    LD A,[KeyClicked]
    AND A
    RET NZ
    LD A,$0F
    LD [KeyClicked],A
    OUT [PpiControl],A
    LD A,$0A
    Wait:
    DEC A
    JR NZ,Wait
    AND A
    LD A,$0E
    JR Z,SetSound
    INC A
    SetSound:
    OUT [PpiControl],A
    RET
.endproc

;; Types a kana. With CAPS on it is katakana, and otherwise hiragana.
;; In:    C = the key's number, below $30
.proc TypeKana
    LD A,[KeyboardLayout]
    AND A
    LD A,[NewKeys + 6]
    RRCA
    JR Z,SyllableOrder
    LD HL,JisKanaKeys
    JR C,Get
    LD HL,JisKanaKeysShifted
    JR Get
    SyllableOrder:
    LD HL,KanaKeys
    JR C,Get
    LD HL,KanaKeysShifted
    Get:
    LD B,0
    ADD HL,BC
    LD BC,PutKey
    PUSH BC
    LD A,[CapsLock]
    AND A
    LD A,[HL]
    RET NZ

    ; Hiragana are the katakana from $A6 on with bit 5 changed, but signs have no other form.
    CP $A6
    RET C
    CP $B0
    RET Z
    CP $DE
    RET NC
    XOR $20
    RET
.endproc

;; The kana that the keys type, from number 0 on, with the keyboard in the order of the syllables, a, i, u, e, o.
KanaKeys:
    .byte $C9, $B1, $B2, $B3, $B4, $B5, $C5, $C6, $C7, $C8, $D7, $D8
    .byte $D9, $DA, $DB, $D3, $DE, $DF, $D6, $DC, $A6, $DD, $BB, $C4
    .byte $C2, $BD, $B8, $BE, $BF, $CF, $CC, $D0, $D1, $D2, $D5, $D4
    .byte $CD, $CE, $B6, $B9, $BC, $BA, $CB, $C3, $B7, $C1, $CA, $C0

;; The same with SHIFT.
KanaKeysShifted:
    .byte $C9, $A7, $A8, $A9, $AA, $AB, $C5, $C6, $C7, $C8, $D7, $D8
    .byte $D9, $DA, $A2, $D3, $B0, $A3, $AE, $A4, $A1, $A5, $BB, $C4
    .byte $AF, $BD, $B8, $BE, $BF, $CF, $CC, $D0, $D1, $D2, $AD, $AC
    .byte $CD, $CE, $B6, $B9, $BC, $BA, $CB, $C3, $B7, $C1, $CA, $C0

;; The kana that the keys type, from number 0 on, in the order of Japan's standard for keyboards, JIS.
JisKanaKeys:
    .byte $DC, $C7, $CC, $B1, $B3, $B4, $B5, $D4, $D5, $D6, $CE, $CD
    .byte $B0, $DE, $DF, $DA, $B9, $D1, $C8, $D9, $D2, $DB, $C1, $BA
    .byte $BF, $BC, $B2, $CA, $B7, $B8, $C6, $CF, $C9, $D8, $D3, $D0
    .byte $D7, $BE, $C0, $BD, $C4, $B6, $C5, $CB, $C3, $BB, $DD, $C2

;; The same with SHIFT.
JisKanaKeysShifted:
    .byte $A6, $C7, $CC, $A7, $A9, $AA, $AB, $AC, $AD, $AE, $CE, $CD
    .byte $B0, $DE, $A2, $DA, $B9, $A3, $A4, $A1, $A5, $DB, $C1, $BA
    .byte $BF, $BC, $A8, $CA, $B7, $B8, $C6, $CF, $C9, $D8, $D3, $D0
    .byte $D7, $BE, $C0, $BD, $C4, $B6, $C5, $CB, $C3, $BB, $DD, $AF

;; Reads the keys' row that has the space bar.
;; Out:   A = the row, with bit 0 clear if the space bar is down; interrupts are on
.proc ReadSpaceBar
    DI
    IN A,[KeyboardRow]
    AND $F0
    ADD A,8
    OUT [KeyboardRow],A
    IN A,[KeyboardColumns]
    EI
    RET
.endproc

;; The kana key: turns kana on or off, and its light. With SHIFT, on an MSX2, the letters make kana from Roman letters.
.proc KanaKey
    LD HL,ScreenFlags
    BIT 0,[HL]
    JR Z,NoRomaji
    XOR A
    RES 0,[HL]
    JR SetLight
    NoRomaji:
    LD A,[DeadKey]
    INC A
    JR Z,SetKana
    LD A,[Bios::Version + 2]
    AND A
    JR Z,KanaOn
    LD A,[NewKeys + 6]
    RRCA
    JR C,KanaOn
    XOR A
    LD [RomanCount],A
    INC A
    SET 0,[HL]
    JR SetLight
    KanaOn:
    LD A,$FF
    SetKana:
    LD [DeadKey],A

    ; A is not 0 for the light to be on, for which bit 7 of register 15 is 0.
    SetLight:
    PUSH AF
    LD A,PSG_PORT_B
    OUT [PsgSelect],A
    IN A,[PsgRead]
    AND $7F
    LD B,A
    POP AF
    OR A
    LD A,$80
    JR Z,Write
    XOR A
    Write:
    OR B
    OUT [PsgWrite],A
    RET
.endproc

;; Reads a joystick.
;; In:    A = 0 for the first, 1 for the second
;; Out:   A = its lines, 0 for those that are on; interrupts are on
.proc ReadJoystick
    LD B,A
    LD A,PSG_PORT_B
    DI
    OUT [PsgSelect],A
    IN A,[PsgRead]
    DJNZ First
    AND $DF
    OR $4C
    JR Read
    First:
    AND $AF
    OR 3
    Read:
    OUT [PsgWrite],A
    LD A,PSG_PORT_A
    OUT [PsgSelect],A
    .if MODEL = MODEL_FSA1WX
    EI
    IN A,[PsgRead]
    .else
    IN A,[PsgRead]
    EI
    .endif
    RET
.endproc

;; Puts a character in the buffer, or what it makes of it: with Roman letters for kana on, the sub-ROM turns letters
;; into kana, and half-width hiragana become the full characters.
;; In:    A = the character; zero set for one of a function key's text
.proc AddKey
    PUSH AF
    LD A,[ScreenFlags]
    AND 1
    JR Z,NoRomaji
    POP AF
    PUSH AF

    ; The sub-ROM puts kana in the buffer. They are taken out again, as they aren't in shift JIS.
    LD HL,[KeyBufferIn]
    PUSH HL
    LD IX,SUB_ROM_KANA_KEY
    CALL CallSubRom
    POP HL
    POP AF
    RET Z
    LD B,0
    LD DE,[KeyBufferIn]
    LD [KeyBufferIn],HL
    Take:
    LD A,L
    CP E
    JR Z,PutBack
    LD A,[HL]
    PUSH AF
    INC B
    CALL NextKeyPlace
    JR Take

    ; From the first of them on the stack.
    PutBack:
    LD A,B
    AND A
    RET Z
    LD E,B
    LD L,B
    DEC L
    LD H,0
    ADD HL,HL
    ADD HL,SP
    INC HL
    PutNext:
    LD A,[HL]
    PUSH HL
    PUSH BC
    CALL AddConverted
    POP BC
    POP HL
    DEC HL
    DEC HL
    DJNZ PutNext
    LD B,E
    DropNext:
    POP AF
    DJNZ DropNext
    RET
    NoRomaji:
    CALL ClickKey
    POP AF
    JR Z,AddByte
.endproc

;; Puts a character in the buffer, a half-width hiragana as shift JIS, unless a converter reads the keys.
;; In:    A = the character
.proc AddConverted
    LD HL,KanjiFlags
    BIT 5,[HL]
    JR NZ,AddByte
.endproc

;; Puts a character in the buffer, a half-width hiragana as shift JIS.
;; In:    A = the character
.proc AddFullWidth
    CALL HiraganaToPlace
    JR C,AddByte
    LD B,$24                            ; the row of the hiragana in JIS
    CALL JisToSjis
    LD A,B
    CALL AddByte
    LD A,C
.endproc

;; Puts a byte in the buffer, unless it is full.
;; In:    A = the byte
;; Keeps: BC, DE
.proc AddByte
    LD HL,[KeyBufferIn]
    LD [HL],A
    CALL NextKeyPlace
    LD A,[KeyBufferOut]
    CP L
    RET Z
    LD [KeyBufferIn],HL
    RET
.endproc

;; Goes to the next byte of <KeyBuffer>, or from its end to its start.
;; In:    HL = the address
;; Out:   HL = the next
;; Keeps: BC, DE
.proc NextKeyPlace
    INC HL
    LD A,L
    CP <(KeyBuffer + 40)
    RET NZ
    LD HL,KeyBuffer
    RET
.endproc
