; retrocore: style=strict

;; The interrupt, the line that is typed, and the keyboard.
;;
;; The typed line is at the bottom of the screen, from <InputBuffer> to <INPUT_END>, and is as many rows as it needs. A
;; 0 comes before each of its logical lines, and one after the last. <Cursor> is where the cursor's character is, which
;; is in the text.

;; Counts the frame, and takes a key into the line that is typed.
;; Keeps: BC, DE, HL
.proc Interrupt
    PUSH AF
    EX AF,AF'
    PUSH AF
    PUSH BC
    PUSH DE
    PUSH HL
    LD B,INTERRUPT_DELAY                ; the interrupt's signal is over after this
    Wait:
    DJNZ Wait
    LD HL,FrameCounter
    CountFrame:
    INC [HL]
    INC HL                              ; the next byte, if this one is 0 now
    JR Z,CountFrame
    CALL ReadKey
    LD HL,InputState
    BIT TAKES_KEYS,[HL]
    JR Z,Done
    AND A
    JR Z,Done
    CP ' '                              ; below it are the keys that do something
    JR C,DoKey
    BIT CAPS_LOCK,[HL]
    CALL NZ,ToUpper
    BIT GRAPHICS,[HL]
    JR Z,CheckInverse
    AND $9F                             ; a digit gives a mosaic character
    CheckInverse:
    BIT INVERSE_VIDEO,[HL]
    JR Z,TypeIt
    OR INVERSE
    TypeIt:
    CALL Insert
    DoKey:
    CALL DoControlKey                   ; A = 0 if a character went in
    CALL ShowCursor
    Done:
    POP HL
    POP DE
    POP BC
    POP AF
    EX AF,AF'
    POP AF
    EI
    RET
.endproc

;; Puts a character into the line that is typed. After a <RETURN>, a new logical line starts.
;; In: A = the character
.proc InsertOrEnd
    CP RETURN
    JR NZ,Insert
    LD HL,INPUT_END
    LD [InputLineEnd],HL
    LD [Cursor],HL
    XOR A
    CALL Insert::InsertAny              ; a 0
    LD HL,INPUT_LINE
    LD [InputLine],HL
    RET
.endproc

;; Puts a character into the line that is typed, before the cursor.
;; In: A = the character, or 0 for none
;; Out: A = 0
.proc Insert
    AND A
    RET Z
    InsertAny:
    EX AF,AF'
    LD HL,[InputLineEnd]
    LD A,[HL]
    AND A                               ; the logical line is full
    JR Z,AddRow
    LD DE,$10000-INPUT_END
    ADD HL,DE
    JR NC,MakeRoom                      ; there is room
    AddRow:
    LD DE,[InputBuffer]
    LD HL,$10000-INPUT_LIMIT            ; no carry: it has 22 rows already
    ADD HL,DE
    JR NC,Full
    LD HL,[PrintAddress]
    LD BC,SCREEN_COLUMNS
    ADD HL,BC
    SBC HL,DE                           ; the row above it is in use
    PUSH DE
    CALL NC,ScrollUp
    CALL FindLineEnd
    POP DE
    CALL ScrollUp::MoveRowsUp
    LD HL,InputLine
    LD B,4                              ; <InputLine>, <Cursor>, <InputLineEnd> and <InputBuffer>
    NextPointer:
    CALL MovePointerUp
    DJNZ NextPointer
    MakeRoom:
    CALL CountToEnd
    LD D,H
    LD E,L                              ; HL = DE = the end
    INC HL
    LD [InputLineEnd],HL
    DEC HL
    DEC HL
    JR Z,Store
    LDDR
    Store:
    EX AF,AF'
    LD [DE],A
    INC DE
    LD [Cursor],DE
    Full:
    XOR A
    RET
.endproc

;; Does what a key without a character says. <KeyRoutines> has the routines.
;; In: A = the key, or 0 for none
.proc DoControlKey
    LD HL,KeyRoutines
    LD D,0
    LD E,A
    ADD HL,DE
    LD E,[HL]
    ADD HL,DE
    JP [HL]
.endproc

;; The routines for the codes 0 to 13, each as its distance from its place here.
KeyRoutines:
    KeyRoutine CursorLeft::Return       ; none
    KeyRoutine CursorLeft
    KeyRoutine ToggleState
    KeyRoutine CursorRight
    KeyRoutine ToggleState
    KeyRoutine DeleteCharacter
    KeyRoutine CursorLeft::Return
    KeyRoutine CursorUp
    KeyRoutine ToggleState
    KeyRoutine CursorDown
    KeyRoutine DeleteLine
    KeyRoutine CursorLeft::Return
    KeyRoutine CursorLeft::Return
    KeyRoutine EndLine

;; Turns a bit of <InputState> on or off: capitals, graphics or inverse.
;; In: A = the bit
.proc ToggleState
    LD HL,InputState
    XOR [HL]
    LD [HL],A
    RET
.endproc

;; Moves the cursor a character to the left.
;; Out: zero = set if it is at the start of the logical line
.proc CursorLeft
    LD HL,[Cursor]
    DEC HL
    LD A,[HL]
    AND A
    RET Z                               ; the 0 before the line
    LD [Cursor],HL
    INC HL
    LD [HL],A                           ; the character goes to the cursor's right, and the interrupt shows the cursor
    Return:
    RET
.endproc

;; Moves the cursor a character to the right.
;; Out: zero = set if it is at the end of the logical line
.proc CursorRight
    LD HL,[Cursor]
    INC HL
    LD DE,[InputLineEnd]
    AND A
    SBC HL,DE
    RET Z
    ADD HL,DE
    LD [Cursor],HL
    LD A,[HL]
    DEC HL
    LD [HL],A
    RET
.endproc

;; Takes the cursor's character out of the text.
.proc RemoveCursor
    LD HL,[Cursor]
    INC HL
    LD [Cursor],HL
.endproc

;; Deletes the character before the cursor.
;; Out: zero = set if the cursor is at the start of the logical line
.proc DeleteCharacter
    CALL CountToEnd
    LD H,D
    LD L,E
    DEC DE
    LD A,[DE]
    AND A
    RET Z                               ; the start
    LD [Cursor],DE
    LD A,B
    OR C
    JR Z,ClearLast
    LDIR
    ClearLast:
    DEC HL
    LD [HL],' '
    LD [InputLineEnd],HL
    INC C                               ; zero = clear, as BC was 0
    RET
.endproc

;; Moves the cursor a row up, or to the logical line before.
.proc CursorUp
    CALL CursorLeft
    JR Z,LineBefore
    LD B,SCREEN_COLUMNS-1
    NextColumn:
    CALL CursorLeft
    DJNZ NextColumn
    RET
    LineBefore:
    LD HL,[InputLine]
    LD DE,[InputBuffer]
    AND A
    SBC HL,DE
    RET Z                               ; this is the first
    CALL RemoveCursor
    LD HL,[InputLine]
    LD DE,$10000-SCREEN_COLUMNS         ; logical lines start at the start of a row
    XOR A
    FindStart:
    ADD HL,DE
    CP [HL]
    JR NZ,FindStart
    LD [InputLine],HL
    CALL ClearInput::FindTextEnd
    LD [Cursor],HL
.endproc

;; Puts the cursor's character in the text at <Cursor>.
.proc PlaceCursor
    LD A,CURSOR_PLACE
    CALL InsertOrEnd
    LD HL,[Cursor]
    DEC HL
    LD [Cursor],HL
.endproc

;; Shows the cursor as its keys are: a square, a C for capitals or a G for graphics.
.proc ShowCursor
    LD HL,[Cursor]
    LD A,[InputState]
    RRA
    LD [HL],CURSOR_NORMAL
    RRA
    JR NC,CheckGraphics
    LD [HL],'C'|INVERSE
    CheckGraphics:
    RRA
    RET NC
    LD [HL],'G'|INVERSE
    RET
.endproc

;; Moves the cursor a row down, or to the next logical line.
.proc CursorDown
    CALL CursorRight
    JR Z,LineAfter
    LD B,SCREEN_COLUMNS-1
    NextColumn:
    CALL CursorRight
    DJNZ NextColumn
    RET
    LineAfter:
    CALL FindLineEnd
    RET PO                              ; this is the last: BC is 0
    PUSH HL
    CALL RemoveCursor
    POP HL
    CALL ClearInput::ToLine
    JR PlaceCursor
.endproc

;; Finds the end of the logical line at <InputLine>.
;; Out: HL = the 0 after it; BC = how many bytes are after that; parity = odd, for `PO`, if there are none
.proc FindLineEnd
    LD HL,INPUT_END
    LD DE,[InputLine]
    AND A
    SBC HL,DE
    LD B,H
    LD C,L
    EX DE,HL
    INC HL
    XOR A
    CPIR
    DEC HL
    RET
.endproc

;; Deletes the logical line.
.proc DeleteLine
    LD HL,[InputLineEnd]
    DEC HL
    LD [Cursor],HL
    NextCharacter:
    CALL DeleteCharacter
    JR NZ,NextCharacter
    RET
.endproc

;; Ends the line, for ENTER. The word that waits for it goes on.
.proc EndLine
    LD HL,InputState
    SET LINE_DONE,[HL]
    RES TAKES_KEYS,[HL]
    RET
.endproc

;; Empties the line that is typed.
;; Out: HL = <InputLineEnd>
.proc ClearInput
    LD HL,INPUT_END
    LD DE,[InputBuffer]
    CALL RemoveText::FillSpaces
    LD HL,INPUT_LINE
    LD [InputBuffer],HL
    LD [HL],0
    ToFirstLine:
    LD HL,[InputBuffer]
    ;; Goes to the start of a logical line.
    ;; In: HL = the 0 before it
    ToLine:
    LD [InputLine],HL
    INC HL
    LD [Cursor],HL
    ;; Finds the end of the logical line's text, without the spaces after it.
    ;; Out: HL = <InputLineEnd>
    FindTextEnd:
    CALL FindLineEnd
    LD A,' '
    NextSpace:
    DEC HL
    CP [HL]
    JR Z,NextSpace
    INC HL
    LD [InputLineEnd],HL
    RET
.endproc

;; Counts the characters from the cursor to the end of the logical line.
;; Out: BC = how many; HL = the end; DE = <Cursor>; zero = set if there are none
.proc CountToEnd
    LD HL,[InputLineEnd]
    LD DE,[Cursor]
    AND A
    SBC HL,DE
    LD B,H
    LD C,L
    ADD HL,DE
    RET
.endproc

;; Reads the keyboard, for the interrupt: a key counts when it has been down for three frames, and again 30 frames after
;; that.
;; Out: A = the character, or 0 if there is no new one
.proc ReadKey
    CALL ScanKeyboard
    LD B,A
    LD HL,[LastKey]
    XOR L                               ; the same key
    JR Z,Same
    XOR L
    JR Z,Changed                        ; no key
    XOR A
    CP L
    RET NZ                              ; another key counts once the last one is let go
    Changed:
    LD L,B
    LD H,KEY_DELAY
    JR Store
    Same:
    DEC H
    LD A,H
    CP KEY_DELAY-2
    JR Z,Take
    XOR A
    CP H
    JR NZ,Store
    LD H,KEY_REPEAT
    Take:
    LD A,L
    Store:
    LD [LastKey],HL
    RET
.endproc

;; Looks for the key that is down.
;; Out: A = its character, or 0 if there is none or more than one
.proc ScanKeyboard
    LD BC,KeyboardPort
    IN D,[C]
    LD E,D

    ; L = the place in the tables of the last half row's bit 0, plus 8, for the table that SHIFT and SYMBOL SHIFT
    ; choose.
    SRL D                               ; SHIFT is bit 0
    SBC A,A
    AND (UnshiftedKeys-ShiftedKeys)&$FF
    SRL D                               ; SYMBOL SHIFT is bit 1
    JR C,HaveTable
    LD A,SymbolKeys-ShiftedKeys
    HaveTable:
    ADD A,ShiftedKeys-UnshiftedKeys+KEY_TABLE_SIZE+7
    LD L,A
    LD A,E
    OR %00000011                        ; neither of them counts as a key
    LD E,$FF                            ; none was found yet
    NextRow:
    CPL
    AND %00011111
    LD D,A
    JR Z,RowDone
    LD A,L
    INC E
    JR NZ,TwoKeys                       ; a second key
    FindBit:
    SUB ROWS
    SRL D
    JR NC,FindBit
    LD E,A
    JR NZ,TwoKeys                       ; a second key in the same half row
    RowDone:
    DEC L
    RLC B
    JR NC,HaveKey
    IN A,[C]
    JR NextRow
    TwoKeys:
    LD E,$FF
    HaveKey:
    LD A,E
    INC A
    RET Z
    LD HL,UnshiftedKeys
    ADD HL,DE
    LD A,[HL]
    RET
.endproc

;; The characters of the keys, by their bit in the half row and then by the half row, from bit 4 on and from V's on.
UnshiftedKeys:
    .byte "vhy65tgc"
    .byte "bju74rfx"
    .byte "nki83edz"
    .byte "mlo92ws", 0
    .byte ' ', RETURN, "p01qa", 0

;; The characters of the keys with SHIFT.
ShiftedKeys:
    .byte "VHY", Key::UP, Key::LEFT, "TGC"
    .byte "BJU", Key::DOWN, Key::INVERSE, "RFX"
    .byte "NKI", Key::RIGHT, "3EDZ"
    .byte "MLO", Key::GRAPHICS, Key::CAPITALS, "WS", 0
    .byte ' ', RETURN, "P", Key::DELETE, Key::DELETE_LINE, "QA", 0

;; The characters of the keys with SYMBOL SHIFT.
SymbolKeys:
    .byte "/^[&%>}?"
    .byte "*-]'$<{", POUND
    .byte ",+", COPYRIGHT, "(#E\:"
    .byte ".=;)@W|", 0
    .byte ' ', RETURN, '"', "_!Q~", 0
