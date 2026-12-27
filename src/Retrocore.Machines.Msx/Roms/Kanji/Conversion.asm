; retrocore: style=strict

;; THE DRIVER'S OWN KANJI INPUT ($7454-$79FF)
;;
;; Without an MSX-JE, the driver finds single kanji by itself. A reading of up to 7 characters is typed in kana, and the
;; converter in page 2, <KanjiConverter>, gives the kanji that are read so. They are shown inverted in the line of the
;; function keys, with the reading first. The cursor keys choose one, or space and backspace, and RETURN takes it. Other
;; characters become full-width at once. CTRL and a hexadecimal digit start the JIS code of a character instead, and the
;; 127 characters after it in JIS follow it to choose from.
;;
;; The work, whose address is in <DRIVER_CONVERTER> with bit 15 clear, has the fields <CONVERTER_CALL>,
;; <CONVERTER_STATE> and <KANJI_IN_FIRST_ROW> and on. The candidates are a list at <KANJI_LIST>: their number, a byte
;; that isn't used, and then the JIS code of each, low byte first. Choice 0 is the reading, and 1 the first candidate.

;; Gets the next character with the driver's own converter.
;; In:    IX = the driver's work, IY = the converter's work
;; Out:   A = the character, or a byte of one
.proc ConvertKanji
    ; The rest of a result comes first.
    LD L,[IY + KANJI_RESULT]
    LD H,[IY + KANJI_RESULT + 1]
    LD A,L
    OR H
    JP NZ,NextByte
    NextKey:
    CALL WaitForKey
    JR C,GotKey

    ; CTRL+SPACE or GRAPH+SELECT turned it on or off.
    BIT 0,[IY + CONVERTER_STATE]
    JR NZ,TurnedOn
    CALL HideConverterLine
    LD A,[BackgroundColor]
    CALL NC,ClearLineWith
    JR NextKey
    TurnedOn:
    CALL ShowConverterLine
    ClearAndGoOn:
    CALL ClearLine
    JR NextKey
    GotKey:
    BIT 0,[IY + CONVERTER_STATE]
    JP Z,WaitAndRead
    CALL WaitAndRead
    CALL GetControlDigit
    JP NC,EnterCode                     ; a digit with CTRL

    ; Control codes and DEL aren't for the converter, and neither are $80, $90, $A0 and $FD and on. Signs, digits
    ; and letters are made full-width.
    TakeCharacter:
    CP $20
    RET C
    CP CHAR_RUBOUT
    RET Z
    LD HL,PutSign
    PUSH HL
    RET C
    CP $A1
    RET Z
    CP $A2
    RET Z
    CP $A3
    RET Z
    CP $A4
    RET Z
    CP $A5
    RET Z
    CP $B0
    RET Z
    CP $DE
    RET Z
    CP $DF
    RET Z
    POP HL
    CP $80
    RET Z
    CP $90
    RET Z
    CP $A0
    RET Z
    CP $FD
    RET NC
    CALL IsSingleByte
    JR C,StartReading

    ; A character of two bytes comes as it is, unless it is a hiragana, which starts a reading.
    LD B,A
    CALL WaitAndRead
    LD C,A
    CALL ToOneByte
    JP C,PutResult
    StartReading:
    PUSH AF
    CALL FitCandidates
    POP AF
    CALL EditReading
    ShowFirst:
    LD C,0                              ; C is the choice, and B the one that is shown
    LD B,C
    HandleKey:
    CP CHAR_CTRL_C                      ; CTRL+C, or CTRL+STOP if <BreakFlag> has it too
    JR NZ,NotStop
    LD A,[BreakFlag]
    CP 3
    JP Z,ClearLine
    NotStop:
    CP CHAR_ESCAPE                      ; gives it up
    JR Z,ClearAndGoOn
    CP CHAR_RETURN
    JR Z,Accept
    CALL MoveChoice
    AND A
    JR Z,WaitForNext

    ; In the same row only two places are inverted. For another row the line is drawn again.
    DEC A
    PUSH AF
    PUSH BC
    LD C,B
    CALL Z,InvertChoice
    POP BC
    LD B,C
    POP AF
    CALL NZ,ShowRow
    CALL InvertChoice
    WaitForNext:
    CALL WaitAndRead
    JR HandleKey
    PutSign:
    CALL SignToJis
    JR PutJis
    Accept:
    LD A,C
    AND A

    ; The reading itself: its JIS codes become shift JIS in place, two bytes further down, with a 0 after them.
    JR NZ,TakeCandidate
    PUSH IY
    POP HL
    LD BC,KANJI_READING
    ADD HL,BC
    LD E,L
    LD D,H
    INC HL
    INC HL
    LD B,[IY + KANJI_READING]
    NextOfReading:
    PUSH BC
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC HL
    CALL JisToSjis
    EX DE,HL
    LD [HL],B
    INC HL
    LD [HL],C
    INC HL
    EX DE,HL
    POP BC
    DJNZ NextOfReading
    XOR A
    LD [DE],A
    CALL ClearLine
    JR Deliver
    TakeCandidate:
    LD B,0
    ADD HL,BC
    ADD HL,BC
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    CALL ClearLine
    PutJis:
    LD C,L
    LD B,H
    CALL JisToSjis
    PutResult:
    LD [IY + KANJI_READING],B
    LD [IY + KANJI_READING + 1],C
    LD [IY + KANJI_READING + 2],0

    ; While there is more to read, the buffer looks as if there was a key in it.
    Deliver:
    LD A,[KeyBufferOut]
    LD [IY + KANJI_SAVED_KEY_OUT],A
    LD A,$80
    LD [KeyBufferOut],A
    PUSH IY
    POP HL
    LD BC,KANJI_READING
    ADD HL,BC
    NextByte:
    LD B,[HL]
    INC HL
    LD A,[HL]
    AND A
    JR NZ,HaveNext
    LD A,[IY + KANJI_SAVED_KEY_OUT]
    LD [KeyBufferOut],A
    LD HL,0
    HaveNext:
    LD [IY + KANJI_RESULT],L
    LD [IY + KANJI_RESULT + 1],H
    LD A,B
    RET

    ; Three more digits follow, each with CTRL. Any other key but ESC goes to <TakeCharacter>, which
    ; drops those that it doesn't print.
    EnterCode:
    LD HL,SwapValue
    LD [HL],A
    INC HL
    LD B,3
    NextDigit:
    CALL WaitAndRead
    CP CHAR_ESCAPE
    JP Z,NextKey
    CALL GetControlDigit
    JP C,TakeCharacter
    LD [HL],A
    INC HL
    DJNZ NextDigit
    LD HL,SwapValue

    ; The first byte must be from $21 to $28 or from $30 to $74, and the second from $21 to $7E.
    LD A,[HL]
    INC HL
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A
    OR [HL]
    INC HL
    CP $21
    JP C,NextKey
    CP $29
    JR C,FirstIsRight
    CP $30
    JP C,NextKey
    CP $75
    JP NC,NextKey
    FirstIsRight:
    LD B,A
    LD A,[HL]
    INC HL
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A
    OR [HL]
    CP $21
    JP C,NextKey
    CP $7F
    JP NC,NextKey

    ; The character is the reading, and the list has those that follow.
    LD [IY + KANJI_READING],1
    LD [IY + KANJI_READING + 1],0
    LD [IY + KANJI_READING + 2],A
    LD [IY + KANJI_READING + 3],B
    LD E,A
    LD D,B
    PUSH IY
    POP HL
    LD BC,KANJI_LIST
    ADD HL,BC
    LD B,KANJI_MOST
    LD [HL],B
    INC HL
    LD [HL],0
    INC HL
    NextCode:
    CALL NextJisCode
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    DJNZ NextCode
    PUSH IY
    POP HL
    LD BC,KANJI_LIST
    ADD HL,BC
    CALL FitCandidates
    LD [IY + KANJI_IN_FIRST_ROW],E
    LD [IY + KANJI_GAP],D
    LD C,0
    CALL ShowRow
    CALL InvertChoice
    CALL WaitAndRead
    JP ShowFirst
.endproc

;; Goes to the next JIS code that has a character: from $287E to $3021, and from $747E to $2121.
;; In:    DE = the code
;; Out:   DE = the next
;; Keeps: BC, HL
.proc NextJisCode
    INC E
    LD A,E
    CP $7F
    RET C
    LD E,$21
    INC D
    LD A,D
    CP $29
    RET C
    JR NZ,NotSigns
    LD D,$30
    RET
    NotSigns:
    CP $75
    RET C
    LD D,$21
    RET
.endproc

;; Finds a hiragana of one byte in the rows of JIS.
;; In:    A = the character
;; Out:   C = its place, from $21 on, carry = set if it is none, except for $90, which gives $9F
;; Keeps: B, DE
.proc HiraganaToPlace
    CALL HiraganaToKatakana
    RET C
    CP $DC                              ; the first entry that has it is the small one
    LD C,$6F
    RET Z
    LD C,$20
    LD HL,HalfKana
    Search:
    INC C
    CP [HL]
    INC HL
    INC HL
    JR NZ,Search
    RET
.endproc

;; Makes a hiragana of one byte into the half-wide katakana.
;; In:    A = the character
;; Out:   A = the katakana, carry = set if it isn't a hiragana
;; Keeps: BC, DE, HL
.proc HiraganaToKatakana
    CP $86
    RET C
    CP $A0
    JR C,Change
    CP $E0
    RET C
    CP $FE
    CCF
    RET C
    Change:
    XOR $20
    RET
.endproc

; retrocore: ignore=keeps:DE -- the BIOS's ReadKeyRow leaves DE as it was
;; Gets the hexadecimal digit that a key pressed with CTRL stands for. The letters A to F come as codes 1 to 6, and the
;; digits as themselves.
;; In:    A = the key
;; Out:   A = the digit, or if it is none carry = set and A = as it was, but $0C for code 3 with <BreakFlag> = 3
;; Keeps: BC, DE
.proc GetControlDigit
    AND A
    SCF
    RET Z
    CP 7
    JR C,Letter
    CP $30
    RET C
    CP $3A
    CCF
    RET C
    PUSH BC
    LD B,A
    LD A,6                              ; the row of SHIFT and CTRL
    CALL Bios::ReadKeyRow
    AND 2
    LD A,B
    POP BC
    SCF
    RET NZ
    SUB $30
    RET

    ; Code 3 is C, or STOP with CTRL.
    Letter:
    ADD A,9
    CP $0C
    SCF
    CCF
    RET NZ
    LD A,[BreakFlag]
    CP 3
    SCF
    RET Z
    LD A,$0C
    AND A
    RET
.endproc

;; Has a reading typed, and shows it with its kanji after each key.
;; In:    A = the first key, D/E = the gap between two candidates and the number in a row, from <FitCandidates>; IX =
;;   the driver's work, IY = the converter's work
;; Out:   A = the key that ended it, a control code or a space; or ESC if the last character was deleted, HL = the list
.proc EditReading
    PUSH IY
    LD IY,SwapValue
    LD C,7

    ; Backspace.
    HandleKey:
    CP CHAR_BACKSPACE
    JR NZ,Add
    LD A,C
    CP 6
    JR Z,GiveUp
    DEC IY                              ; the reading as typed is in <SwapValue>, with a 0 after it
    LD [IY],0
    INC C
    JR Convert
    Add:
    INC C
    DEC C                               ; no more than 7
    JR Z,WaitForNext
    LD [IY],A
    INC IY
    LD [IY],0
    DEC C
    Convert:
    EX [SP],IY
    CALL PrepareReading
    CALL LookUp
    PUSH BC
    LD C,0
    CALL ShowRow
    CALL InvertChoice
    POP BC
    EX [SP],IY
    WaitForNext:
    CALL ReadOneByte
    CP CHAR_BACKSPACE
    JR Z,HandleKey
    CP $21
    JR NC,HandleKey
    POP IY
    RET
    GiveUp:
    POP IY
    LD A,CHAR_ESCAPE
    RET
.endproc

; retrocore: ignore=keeps:BC|DE|HL -- the BIOS's KeyWaiting and CharacterIn leave them as they were
;; Reads a key, and makes a hiragana of two bytes back into one byte.
;; Out:   A = the character
;; Keeps: BC, DE, HL
.proc ReadOneByte
    CALL WaitAndRead
    CP $82                              ; the first byte of hiragana in shift JIS
    RET NZ

    ; The next byte is still in the buffer, so it is only taken if it fits.
    PUSH HL
    LD HL,[KeyBufferOut]
    LD A,[HL]
    POP HL
    CP $9F
    JR C,NotHiragana
    CP $F2
    JR NC,NotHiragana
    CALL WaitAndRead
    PUSH BC
    LD C,A
    CALL ByteOfHiragana
    POP BC
    RET
    NotHiragana:
    LD A,$82
    RET
.endproc

;; Makes a hiragana of two bytes into one byte.
;; In:    B/C = the character
;; Out:   A = the character of one byte, carry = set if it isn't a hiragana
;; Keeps: DE, HL
.proc ToOneByte
    LD A,C
    CP $9F
    RET C
    CP $F2
    CCF
    RET C
    LD A,B
    CP $82
    SCF
    RET NZ
.endproc

;; Makes a hiragana of two bytes into one byte, from <HalfKana>.
;; In:    C = its second byte
;; Out:   A = the character of one byte, B = 0, carry = clear
;; Keeps: C, DE, HL
.proc ByteOfHiragana
    PUSH HL
    LD B,0
    LD HL,HalfKana - 2 * $9F
    ADD HL,BC
    ADD HL,BC
    LD A,[HL]
    XOR $20                             ; the katakana's code into the hiragana's
    POP HL
    RET
.endproc

;; Waits for a key, and reads it.
;; Out:   A = the character
;; Keeps: IX, IY
.proc WaitAndRead
    PUSH IX
    PUSH IY
    Wait:
    CALL Bios::KeyWaiting
    JR Z,Wait
    CALL Bios::CharacterIn
    POP IY
    POP IX
    RET
.endproc

;; Changes the choice for a cursor key, space or backspace.
;; In:    A = the key, C = the choice, E = the candidates in a row after the first, HL = the list, IY = the converter's
;;   work
;; Out:   C = the new choice, A = 0 if it stays, 1 if it is in the same row, or 2 if it is in another row or all are to
;;   be shown again
;; Keeps: B, DE, HL
.proc MoveChoice
    CP $20
    JR Z,Next
    CP CHAR_RIGHT
    JR Z,Next
    CP CHAR_BACKSPACE
    JR Z,Previous
    CP CHAR_LEFT
    JR Z,Previous
    CP CHAR_UP
    JR Z,Up
    CP CHAR_DOWN
    JR Z,Down
    XOR A
    RET
    Next:
    LD A,C
    SUB [HL]
    RET Z
    INC C
    CALL PlaceInRow
    LD A,1
    RET NZ
    INC A
    RET

    ; The first row can have fewer candidates, as the reading is in it.
    Down:
    LD A,C
    CP [IY + KANJI_IN_FIRST_ROW]
    JR NC,LaterRow
    ADD A,[IY + KANJI_IN_FIRST_ROW]
    JR NotPastLast
    LaterRow:
    LD A,C
    ADD A,E
    NotPastLast:
    LD C,A
    CP [HL]
    LD A,2
    RET C
    LD C,[HL]
    RET
    Previous:
    LD A,C
    AND A
    RET Z
    CALL PlaceInRow
    PUSH AF
    DEC C
    POP AF
    LD A,1
    RET NZ
    INC A
    RET
    Up:
    LD A,C
    SUB E
    LD C,A
    LD A,2
    RET P
    LD C,0                              ; the reading, if no choice is as far back
    RET
.endproc

;; Works out how many candidates fit in a row, 3 columns for each: up to 15, with wider gaps between them.
;; In:    LineLength = the length of a line
;; Out:   E = the number in a row, D = the gap between two, in columns
;; Keeps: BC, HL
.proc FitCandidates
    LD A,[LineLength]
    CALL DivideBy3
    RET C
    WidenGap:
    INC D
    SUB $0E                             ; the 14 gaps
    JR NC,WidenGap
    LD E,$0F
    RET
.endproc

;; Works out how many candidates fit after the reading, with a gap before the first as well.
;; In:    A = the length of the rest of the line
;; Out:   E = the number, D = the gap between two, in columns
;; Keeps: BC, HL
.proc FitInRest
    CALL DivideBy3
    RET C
    WidenGap:
    INC D
    SUB $0F
    JR NC,WidenGap
    LD E,$0F
    RET
.endproc

;; Works out how many candidates of 3 columns fit.
;; In:    A = the columns
;; Out:   carry = set if they are less than 16, E = their number, D = 1 if they are less than 16 and $FF if not, A = the
;;   columns, or for 16 or more those above 30
;; Keeps: BC, HL
.proc DivideBy3
    LD D,A
    LD E,$FF
    Count:
    INC E
    SUB 3
    JR NC,Count
    LD A,E
    CP $10
    LD A,D
    LD D,1
    RET C
    SUB 15 * 2
    LD D,$FF
    AND A
    RET
.endproc

;; Inverts the place where a choice is shown, or changes it back.
;; In:    C = the choice, D/E = the gap and the number in a row, for the rows after the first, IX = the driver's work,
;;   IY = the converter's work
;; Keeps: BC, DE, HL, IX, IY
.proc InvertChoice
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH IY
    PUSH IX
    CALL GetConverterPlace
    LD A,C
    CP [IY + KANJI_IN_FIRST_ROW]
    JR NC,LaterRow
    AND A
    JR Z,InvertReading

    ; In the first row, they start after the reading and a gap.
    CALL PlaceInRow
    LD C,A
    LD A,[IY + KANJI_GAP]
    ADD A,2
    LD H,A
    LD A,[IY + KANJI_READING]
    ADD A,A
    ADD A,[IY + KANJI_GAP]
    SUB H
    JR AddColumns
    LaterRow:
    CALL PlaceInRow
    LD C,A
    LD A,D
    ADD A,2
    LD H,A
    NEG
    INC C
    AddColumns:
    ADD A,H
    DEC C
    JR NZ,AddColumns
    LD H,A
    INC H
    LD E,2                              ; the shape of a kanji's cursor
    CALL InvertCursor
    Return:
    POP IX
    POP IY
    POP BC
    POP DE
    POP HL
    RET

    ; Choice 0 is all of the reading.
    InvertReading:
    LD B,[IY + KANJI_READING]
    LD H,1
    NextOfReading:
    PUSH BC
    LD E,2
    CALL InvertCursor
    INC H
    INC H
    POP BC
    DJNZ NextOfReading
    JR Return
.endproc

;; Finds where a choice is in its row.
;; In:    C = the choice, E = the candidates in a row after the first, IY = the converter's work
;; Out:   A = its place from 0, zero = set for the first place in a row after the first one
;; Keeps: BC, DE, HL
.proc PlaceInRow
    LD A,C
    CP [IY + KANJI_IN_FIRST_ROW]
    RET C
    SUB [IY + KANJI_IN_FIRST_ROW]
    Subtract:
    SUB E
    JR NC,Subtract
    ADD A,E
    RET
.endproc

;; Shows the row that a choice is in.
;; In:    C = the choice, D/E = the gap and the number in a row, for the rows after the first, HL = the list, IX = the
;;   driver's work, IY = the converter's work
;; Keeps: BC, DE, HL, IX, IY
.proc ShowRow
    CALL ClearLine
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH IY
    PUSH IX
    CALL PlaceInRow

    ; The first choice in the row. The colors are exchanged.
    NEG
    ADD A,C
    LD BC,[ForegroundColor]
    PUSH BC
    PUSH AF
    LD A,B
    LD B,C
    LD C,A
    LD [ForegroundColor],BC
    POP AF
    JR Z,FirstRow

    ; B is the number of candidates left from there, and the stack has their address.
    LD C,A
    LD A,[HL]
    INC A
    SUB C
    LD B,0
    ADD HL,BC
    ADD HL,BC
    LD B,A
    PUSH HL
    CALL GetConverterPlace
    LD H,1
    NextCandidate:
    LD A,B
    AND A
    JR Z,Done
    PutCandidate:
    EX [SP],HL
    PUSH BC
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC HL
    CALL JisToSjis
    POP AF
    EX [SP],HL
    PUSH BC
    LD C,B
    CALL DrawHalf
    INC H
    POP BC
    LD B,A
    CALL DrawHalf
    INC H
    LD A,H
    ADD A,D
    LD H,A
    DEC E
    JR Z,Done
    DJNZ PutCandidate
    Done:
    POP HL
    POP HL
    LD [ForegroundColor],HL
    POP IX
    POP IY
    POP BC
    POP DE
    POP HL
    RET

    ; The reading, and then the candidates that fit after it.
    FirstRow:
    PUSH HL
    PUSH IY
    CALL GetConverterPlace
    LD H,1
    LD B,[IY + KANJI_READING]
    NextOfReading:
    PUSH BC
    PUSH IY
    LD C,[IY + KANJI_READING + 2]
    LD B,[IY + KANJI_READING + 3]
    CALL JisToSjis
    PUSH BC
    LD C,B
    CALL DrawHalf
    INC H
    POP BC
    CALL DrawHalf
    INC H
    POP IY
    POP BC
    INC IY
    INC IY
    DJNZ NextOfReading
    POP IY
    LD A,H
    ADD A,[IY + KANJI_GAP]
    LD H,A
    EX [SP],HL
    LD B,[HL]
    INC HL
    INC HL
    LD E,[IY + KANJI_IN_FIRST_ROW]
    DEC E
    LD D,[IY + KANJI_GAP]
    EX [SP],HL
    JR NextCandidate
.endproc

;; Clears the converter's line, in the color of the characters.
;; In:    IX = the driver's work, IY = the converter's work
;; Keeps: AF, BC, DE, HL, IX, IY
.proc ClearLine
    PUSH AF
    LD A,[ForegroundColor]
    CALL ClearLineWith
    POP AF
    RET
.endproc

;; Clears the converter's line. What is left of the screen to the right of BASIC's lines gets the usual color.
;; In:    A = the color, IX = the driver's work, IY = the converter's work
;; Keeps: BC, DE, HL, IX, IY
.proc ClearLineWith
    PUSH BC
    PUSH DE
    PUSH HL
    PUSH IY
    PUSH IX
    LD L,A
    LD A,[BackgroundColor]
    PUSH AF
    LD A,L
    LD [BackgroundColor],A
    CALL GetConverterPlace
    LD H,1
    CALL EraseToEdge
    POP AF
    LD [BackgroundColor],A
    CALL GetConverterPlace
    LD A,[LineLength]
    INC A
    LD H,A
    CALL EraseToEdge
    POP IX
    POP IY
    POP HL
    POP DE
    POP BC
    RET
.endproc

;; Calls <KanjiConverter> for the kanji of a reading. Those of level 2 are only wanted if a kanji ROM has them, for the
;; size of character in use.
;; In:    IX = the driver's work, IY = the converter's work
;; Out:   HL = the list, whose first byte is 0 if there is none
;; Keeps: BC, DE, IX, IY
.proc LookUp
    PUSH BC
    PUSH DE
    LD A,[VideoFlags]
    AND $40                             ; there is a kanji ROM of level 2
    JR NZ,WithLevel2
    BIT 6,[IX + DRIVER_MODE]            ; 12-dot characters
    JR Z,OnlyLevel1
    BIT 6,[IX + DRIVER_SCREEN]          ; whose ROM has level 2
    JR NZ,WithLevel2
    OnlyLevel1:
    LD A,1                              ; without level 2
    .byte $21                           ; LD HL,nn: skips the next two bytes
    WithLevel2:
    LD A,4
    PUSH IY
    PUSH IX
    CALL CallOnOwnStack
    EI
    .if MODEL = MODEL_FSA1ST
    NOP
    .endif
    POP IX
    POP IY
    PUSH AF
    PUSH IY
    POP HL
    LD DE,KANJI_LIST
    ADD HL,DE
    POP AF
    JR NC,Return
    LD [HL],0
    Return:
    POP DE
    POP BC
    RET
.endproc

;; Calls the converter through <CONVERTER_CALL>. If the stack is near the start of page 3, below $C100, it is in the
;; converter's work for the call. It gives what the function does.
;; In:    IY = the converter's work; the other registers for the function
.proc CallOnOwnStack
    EXX
    EX AF,AF'
    LD HL,0
    ADD HL,SP
    LD A,H
    CP $C1
    JR NC,CallItNow
    EX DE,HL
    PUSH IY
    POP HL
    LD BC,KANJI_WORK
    ADD HL,BC
    LD SP,HL
    PUSH DE
    CALL CallItNow
    EXX
    POP HL
    LD SP,HL
    EXX
    RET
.endproc

;; Calls the converter with the registers that <CallOnOwnStack> put aside.
;; In:    IY = the converter's work
.proc CallItNow
    EX AF,AF'
    EXX
    JP [IY]
.endproc

;; Makes the reading that was typed into JIS codes, also at the start of the list for the converter, and works out how
;; many candidates fit after it.
;; In:    IY = the converter's work
;; Keeps: BC, DE, IX, IY
.proc PrepareReading
    PUSH BC
    PUSH DE
    PUSH IX
    PUSH IY
    POP HL
    LD DE,KANJI_READING
    ADD HL,DE
    LD IX,SwapValue
    CALL KanaToJis
    LD A,[LineLength]
    SUB C
    SUB C
    CALL FitInRest
    INC E                               ; the reading counts as one
    LD [IY + KANJI_IN_FIRST_ROW],E
    LD [IY + KANJI_GAP],D
    PUSH IY
    POP HL
    LD BC,KANJI_LIST
    ADD HL,BC
    EX DE,HL
    LD HL,(KANJI_READING - KANJI_LIST) & $FFFF
    ADD HL,DE
    LD BC,16                            ; the number, and up to 7 characters
    LDIR
    POP IX
    POP DE
    POP BC
    RET
.endproc

;; Makes the reading that was typed into JIS codes.
;; In:    IX = the text, which a 0 ends, HL = the place for it
;; Out:   HL = as it was, with the number of characters there, a 0 and their codes, C = the number
.proc KanaToJis
    EX DE,HL
    INC DE
    PUSH DE
    INC DE
    LD BC,$FF00                         ; B is so large that no sound mark seems to be past the end
    NextCharacter:
    LD A,[IX]
    INC IX
    AND A
    JR Z,Done
    CALL HiraganaToKatakana
    PUSH AF
    CALL SingleToJis
    JR C,Unknown
    POP AF
    JR C,PutCode
    DEC H                               ; the row of hiragana, and not that of katakana
    PutCode:
    LD A,L
    LD [DE],A
    INC DE
    LD A,H
    LD [DE],A
    INC DE
    INC C
    JR NextCharacter
    Unknown:
    POP AF
    Done:
    POP DE
    XOR A
    LD [DE],A
    DEC DE
    LD A,C
    LD [DE],A
    EX DE,HL
    RET
.endproc

;; Takes memory for the driver's own converter from the top of BASIC's, and starts it.
;; Out:   carry = clear
.proc InstallOwnConverter
    LD DE,KANJI_WORK
    LD HL,[HighMemory]
    AND A
    SBC HL,DE
    LD [HighMemory],HL
    LD A,[HookDiskSectors]
    CP $C9
    JR Z,NoDisk
    LD [DiskMemoryTop],HL

    ; The stack is at the top of the memory, so it starts again below what was taken, with the return address alone.
    NoDisk:
    POP BC
    LD SP,HL
    PUSH BC
    CALL GetDriverWork
    LD [IX + DRIVER_CONVERTER],L
    LD A,H
    AND $7F                             ; the converter is the driver's own
    LD [IX + DRIVER_CONVERTER + 1],A
    PUSH HL
    POP IY
    LD [IY + CONVERTER_CALL],$21        ; the code of `LD HL,nn`
    LD [IY + CONVERTER_CALL + 3],$F7    ; the code of `RST $30`
    LD [IY + CONVERTER_CALL + 5],<KanjiConverter
    LD [IY + CONVERTER_CALL + 6],>KanjiConverter
    LD [IY + CONVERTER_CALL + 7],$C9    ; the code of `RET`
    XOR A
    LD [IY + CONVERTER_STATE],A
    LD [IY + KANJI_RESULT],A
    LD [IY + KANJI_RESULT + 1],A

    ; The parameters are the addresses for the kanji and of the reading, which are the same here.
    LD DE,KANJI_PARAMETERS
    ADD HL,DE
    LD [IY + CONVERTER_CALL + 1],L
    LD [IY + CONVERTER_CALL + 2],H
    LD DE,KANJI_LIST - KANJI_PARAMETERS
    ADD HL,DE
    LD [IY + KANJI_PARAMETERS + 2],L
    LD [IY + KANJI_PARAMETERS + 3],H
    LD [IY + KANJI_PARAMETERS],L
    LD [IY + KANJI_PARAMETERS + 1],H
    CALL GetThisSlot
    LD [IY + CONVERTER_CALL + 4],A
    AND A
    RET
.endproc

;; Gets the converter's work.
;; In:    IX = the driver's work
;; Out:   IY = the converter's work, zero = set if the converter is the driver's own
;; Keeps: A, BC, DE, HL
.proc GetConverterWork
    PUSH DE
    LD E,[IX + DRIVER_CONVERTER]
    LD D,[IX + DRIVER_CONVERTER + 1]
    BIT 7,D
    SET 7,D
    PUSH DE
    POP IY
    POP DE
    RET
.endproc

;; Not used.
.if MODEL = MODEL_FSA1WX
UnusedByte:
    .byte $FF
.else
AfterCode:
    .res 1591, $FF
.endif
