; retrocore: style=strict

;; THE EDITOR OF THE KANJI SCREEN ($4CD6-$5376)
;;
;; It edits a line on the screen, as the BIOS's editor does, with kanji of two columns: they are never cut in half, and
;; one that doesn't fit at the end of a line leaves $FF there and goes to the next. Bit 6 of <KanjiFlags> adds that
;; SHIFT with the cursor keys up and down lists BASIC's program beyond the screen.

;; What <HookProgramLine> calls: reads a line that BASIC's program or its command is typed in. It gives what <EditLine>
;; does.
.proc ProgramLineHandler
    EI
    .if MODEL = MODEL_FSA1ST
    NOP
    .endif
    CALL ReturnPastBios
    CALL GetDriverWork

    ; Lines can be listed while this isn't 0.
    LD A,$FF
    LD [DecimalCount],A

    ; After `AUTO`'s line number the line starts at the cursor, and otherwise where the line on the screen starts.
    LD A,[AutoFlag]
    AND A
    JR NZ,InputLineHandler::StartAtCursor
    LD L,0
    JR InputLineHandler::SetStart
.endproc

;; What <HookInputLine> calls: reads a line that starts at the cursor. It gives what <EditLine> does.
.proc InputLineHandler
    EI
    .if MODEL = MODEL_FSA1ST
    NOP
    .endif
    CALL ReturnPastBios
    CALL GetDriverWork
    XOR A
    LD [DecimalCount],A
    StartAtCursor:
    LD HL,[CursorRow]
    DEC L
    CALL NZ,MarkLineEnd
    INC L

    ; Row 0 is no row.
    SetStart:
    LD [InputStart],HL
.endproc

;; Lets a line be edited until RETURN, CTRL+STOP or CTRL+C.
;; In:    IX = the driver's work
;; Out:   HL = <LineBufferComma>, one before the line, which ends with a 0, carry = set if it was stopped and no program
;;   takes care of that
.proc EditLine
    XOR A
    LD [BreakFlag],A
    NextKey:
    CALL ReadKeyInEditor
    LD HL,EditorKeys - 2
    LD C,$0E

    ; A key that isn't in the table is typed. RETURN and CTRL+C come back here with carry set, and a stop with zero
    ; as well.
    CALL RunKeyed
    PUSH AF
    CALL NZ,TypeCharacter
    POP AF
    JR NC,NextKey
    LD HL,LineBufferComma
    RET Z
    CCF
    RET
.endproc

;; <ReadKey>, with <ScreenMode> 0 for it.
;; Out:   A = the character
.proc ReadKeyInEditor
    LD A,[ScreenMode]
    PUSH AF
    XOR A
    LD [ScreenMode],A
    CALL ReadKey
    POP BC
    PUSH AF
    LD A,B
    LD [ScreenMode],A
    POP AF
    RET
.endproc

;; Puts a character that was typed on the screen, at the cursor or in between, and reads the rest if it begins a kanji.
;; What is left of a kanji that was there becomes a space.
;; In:    A = the character, IX = the driver's work
.proc TypeCharacter
    PUSH AF
    CP 9
    JR NZ,NotTab
    POP AF

    ; A tab is spaces.
    TabSpace:
    LD A,$20
    CALL TypeCharacter
    LD A,[CursorColumn]
    DEC A
    AND 7
    JR NZ,TabSpace
    RET
    NotTab:
    POP AF
    LD HL,InsertMode
    CP $20
    JP C,OverwriteWithTwo::ControlKey
    INC [HL]
    DEC [HL]
    JR Z,Overwrite

    ; Insert a character. In the middle of a kanji, it goes before that.
    CALL IsSingleByte
    JR C,InsertSingle
    PUSH AF
    CALL ReadKeyInEditor
    PUSH AF
    CALL GetHalfAtCursor
    DEC A
    JR NZ,InsertKanji
    LD A,CHAR_LEFT
    CALL PrintCharacter
    InsertKanji:
    CALL InsertTwo
    POP HL
    EX [SP],HL
    LD A,H
    CALL PrintCharacter
    POP AF
    JP PrintCharacter
    InsertSingle:
    PUSH AF
    CALL GetHalfAtCursor
    DEC A
    LD A,CHAR_LEFT
    CALL Z,PrintCharacter
    CALL InsertOne
    POP AF
    JP PrintCharacter
    Overwrite:
    CALL IsSingleByte
    JR C,OverwriteWithTwo::OverwriteWithOne

    ; A kanji goes over two columns, here or in the next line. If a kanji starts in the second of them, the half
    ; that is left of that becomes a space.
    PUSH AF
    CALL ReadKeyInEditor
    POP DE
    LD E,A
    LD HL,[CursorRow]
    LD A,[LineLength]
    INC H
    INC A
    CP H
    JR NZ,LookAtSecond
    CALL GetRows
    CP L
    JR Z,OverwriteWithTwo
    INC L
    LD H,2
    LookAtSecond:
    CALL GetHalf
    CP 2
    PUSH AF
    CALL OverwriteWithTwo
    POP AF
    RET NZ
    LD A,$20
    CALL PrintCharacter
    LD A,CHAR_LEFT
    JP PrintCharacter
.endproc

;; Puts a kanji on the screen. If the cursor is at the second half of another, its first half becomes a space.
;; In:    D/E = the bytes of the kanji, IX = the driver's work
.proc OverwriteWithTwo
    CALL GetHalfAtCursor
    DEC A
    LD A,CHAR_LEFT
    CALL Z,PrintCharacter
    LD A,$20
    CALL Z,PrintCharacter
    LD A,D
    CALL PrintCharacter
    LD A,E
    JP PrintCharacter
    OverwriteWithOne:
    LD D,A
    CALL GetHalfAtCursor
    PUSH AF
    DEC A
    LD A,CHAR_LEFT
    CALL Z,PrintCharacter
    LD A,$20
    CALL Z,PrintCharacter
    LD A,D
    CALL PrintCharacter
    POP AF
    CP 2
    RET NZ
    LD A,$20
    CALL PrintCharacter
    LD A,CHAR_LEFT
    JP PrintCharacter
    ControlKey:
    LD [HL],0
    CALL PrintCharacter
    .byte $3E                           ; `LD A,n`: passes over the next one
    .byte $3E                           ; `LD A,n`, for a jump here: $AF, the next instruction, is not 0
.endproc

;; Makes the cursor a block, as it is when characters aren't inserted.
;;
;; Entry: one byte before it, for a cursor that is a line at the bottom
;; In:    IX = the driver's work
.proc SetCursorStyle
    XOR A
    PUSH AF
    CALL HideCursor
    POP AF
    LD [CursorStyle],A
    JP ShowCursor
.endproc

;; The keys that the editor does something for, and its routine for each.
EditorKeys:
    .byte CHAR_BACKSPACE
    .word BackspaceKey
    .byte CHAR_INSERT
    .word InsertKey
    .byte CHAR_ESCAPE
    .word WritePrimary + 6                ; only a `RET`, so ESC does nothing
    .byte CHAR_CTRL_B
    .word LastWordKey
    .byte CHAR_CTRL_F
    .word NextWordKey
    .byte CHAR_CTRL_N
    .word LineEndKey
    .byte CHAR_CTRL_E
    .word EraseToEndKey
    .byte CHAR_CTRL_C
    .word BreakKey
    .byte CHAR_RETURN
    .word ReturnKey
    .byte CHAR_CTRL_U
    .word EraseLineKey
    .byte CHAR_RUBOUT
    .word DeleteKey
    .byte CHAR_LEFT
    .word LeftKey
    .byte CHAR_UP
    .word UpKey
    .byte CHAR_DOWN
    .word DownKey

;; RETURN: copies the line from the screen to <LineBuffer>, without the spaces at its end, and ends <EditLine>. A
;; character below a space is taken as $40 more.
;; In:    HL = the cursor's place, IX = the driver's work
.proc ReturnKey
    CALL FindLineStart

    ; After `AUTO` the line has its number with it.
    LD A,[AutoFlag]
    AND A
    JR Z,Copy
    LD H,1
    Copy:
    PUSH HL
    CALL HideCursor
    POP HL
    LD DE,LineBuffer
    LD B,$FE
    DEC L
    NextLine:
    INC L
    NextCharacter:
    PUSH BC
    CALL ReadCharacter
    POP BC
    AND A
    JR Z,Skip

    ; $FF stands for nothing.
    CP $FF
    JR Z,Skip
    CP $20
    JR NC,Store
    ADD A,$40
    Store:
    LD [DE],A
    INC DE
    DEC B
    JR Z,TrimSpaces
    Skip:
    INC H
    LD A,[LineLength]
    CP H
    JR NC,NextCharacter
    PUSH DE
    CALL GetLineEnd
    POP DE
    LD H,1
    JR Z,NextLine
    TrimSpaces:
    DEC DE
    LD A,[DE]
    CP $20
    JR Z,TrimSpaces
    PUSH HL
    PUSH DE
    CALL ShowCursor
    POP DE
    POP HL
    INC DE
    XOR A
    LD [DE],A

    ; Not zero, for a line that BASIC can take.
    EndLine:
    LD A,CHAR_RETURN
    AND A

    ; The cursor goes to the start of the next line.
    Finish:
    PUSH AF
    CALL MarkLineEnd
    CALL MoveByEscape
    LD A,CHAR_LINE_FEED
    CALL PrintCharacter
    XOR A
    LD [InsertMode],A
    POP AF
    SCF
    POP HL                              ; the return address, back to <RunKeyed>
    RET
.endproc

;; Moves the cursor with an escape sequence.
;; In:    H = the column, L = the row, IX = the driver's work
.proc MoveByEscape
    LD A,CHAR_ESCAPE
    CALL PrintCharacter
    LD A,'Y'
    CALL PrintCharacter
    LD A,L
    ADD A,$1F
    CALL PrintCharacter
    LD A,H
    ADD A,$1F
    JP PrintCharacter
    NextLine:
    INC L
.endproc

;; CTRL+C, which CTRL+STOP gives as well: ends <EditLine> with an empty line.
;; In:    HL = the cursor's place, IX = the driver's work
.proc BreakKey
    CALL GetLineEnd
    JR Z,MoveByEscape::NextLine
    CALL SetCursorStyle
    XOR A
    LD [LineBuffer],A
    LD H,1
    PUSH HL

    ; BASIC gets it as a stop, unless `ON STOP GOSUB` or a program in ROM takes care.
    CALL Bios::InitializeSound
    CALL IsStopTrapped
    POP HL
    JR C,ReturnKey::EndLine
    LD A,[ProgramInRom]
    AND A
    JR NZ,ReturnKey::EndLine
    JR ReturnKey::Finish
.endproc

;; Asks whether a program runs that has `ON STOP GOSUB`.
;; Out:   carry = set if so
.proc IsStopTrapped
    LD A,[StopTrap]
    RRCA
    RET NC
    LD HL,[StopTrap + 1]
    LD A,H
    OR L
    RET Z
    LD HL,[CurrentLine]
    INC HL                              ; $FFFF without a program
    LD A,H
    OR L
    RET Z
    SCF
    RET
.endproc

;; INS: starts or ends inserting. The cursor is a line at the bottom meanwhile.
;; In:    IX = the driver's work
.proc InsertKey
    LD HL,InsertMode
    LD A,[HL]
    XOR $FF
    LD [HL],A
    JP Z,SetCursorStyle
    JP SetCursorStyle - 1
.endproc

;; Makes room for a kanji at the cursor. In the last column that takes three spaces, as the kanji goes to the next line.
;; In:    IX = the driver's work
.proc InsertTwo
    CALL HideCursor
    CALL ClearInsertQueue
    LD C,$20
    CALL PutInInsertQueue
    LD A,[CursorColumn]
    LD HL,LineLength
    CP [HL]
    LD C,$20
    CALL Z,PutInInsertQueue
    JR InsertOne::Insert
.endproc

;; Makes room for a character at the cursor. What follows moves on, to more lines if need be.
;;
;; Characters go through a queue of 32 bytes at <InsertQueue>: each is put in, and the one that comes out goes in its
;; place.
;; In:    IX = the driver's work
.proc InsertOne
    CALL HideCursor
    CALL ClearInsertQueue
    Insert:
    LD C,$20
    CALL PutInInsertQueue
    LD HL,[CursorRow]
    NextLine:
    PUSH HL
    AND A
    PUSH AF
    NextCharacter:
    CALL ReadCharacter
    CALL PutInInsertQueue
    CALL PeekInsertQueue

    ; Carry says that a kanji's second half comes now. A kanji that would be cut at the end of the line stays in
    ; the queue, and $FF is put instead.
    POP AF
    LD A,C
    CALL NC,IsSingleByte
    JR C,Take
    LD A,[LineLength]
    CP H
    LD C,$FF
    JR Z,Put
    AND A
    Take:
    CALL TakeFromInsertQueue
    Put:
    CCF
    PUSH AF
    CALL DrawCharacter
    LD A,[LineLength]
    INC H
    CP H
    JR NC,NextCharacter
    POP AF

    ; If the queue is empty, no more has to move.
    LD HL,[LineBuffer + 2]
    LD A,[LineBuffer]
    CP L
    POP HL
    JP Z,ShowCursor
    CALL GetLineEnd
    JR Z,GoOn

    ; What is left goes to a line of its own, unless it starts with a space. In the cursor's own row it does so
    ; even then, if the cursor is in the last column.
    CALL PeekInsertQueue
    LD A,C
    CP $20
    PUSH AF
    JR NZ,NewLine
    LD A,[LineLength]
    CP H
    JR Z,NewLine
    POP AF
    JP ShowCursor
    NewLine:
    CALL MarkLineGoesOn
    INC L
    PUSH HL
    CALL GetRows
    CP L
    JR C,ScrollLine
    CALL OpenLine
    JR LineIsOpen

    ; There is no line below, so all of them go up.
    ScrollLine:
    LD HL,CursorRow
    DEC [HL]
    JR NZ,CloseFirst
    INC [HL]
    CloseFirst:
    LD L,1
    CALL CloseLine
    POP HL
    DEC L
    PUSH HL
    LineIsOpen:
    POP HL
    POP AF
    JP Z,ShowCursor
    DEC L
    GoOn:
    INC L
    LD H,1
    JR NextLine
.endproc

;; Empties the queue of <InsertOne>. Its two places are in <LineBuffer>.
.proc ClearInsertQueue
    LD HL,InsertQueue
    LD [LineBuffer],HL
    LD [LineBuffer + 2],HL
    RET
.endproc

;; Puts a character in the queue of <InsertOne>, unless it is $FF.
;; In:    C = the character
;; Keeps: BC, DE, HL
.proc PutInInsertQueue
    LD A,C
    INC A
    RET Z
    PUSH HL
    LD HL,[LineBuffer]
    LD [HL],C
    INC HL
    LD A,L
    AND $1F
    LD L,A
    LD [LineBuffer],HL
    POP HL
    RET
.endproc

;; Takes a character from the queue of <InsertOne>.
;; Out:   C = the character
;; Keeps: AF, B, DE, HL
.proc TakeFromInsertQueue
    PUSH HL
    PUSH AF
    LD HL,[LineBuffer + 2]
    LD C,[HL]
    INC HL
    LD A,L
    AND $1F
    LD L,A
    LD [LineBuffer + 2],HL
    POP AF
    POP HL
    RET
.endproc

;; Reads the next character of the queue of <InsertOne>, and leaves it there.
;; Out:   C = the character
;; Keeps: AF, B, DE, HL
.proc PeekInsertQueue
    PUSH HL
    LD HL,[LineBuffer + 2]
    LD C,[HL]
    POP HL
    RET
.endproc

;; BS: takes the character before the cursor away. In the first column that is the last one of the line above, if that
;; goes on in this one, and otherwise the one at the cursor.
;; In:    IX = the driver's work
.proc BackspaceKey
    CALL HideCursor
    CALL GetHalfAtCursor
    LD HL,[CursorRow]
    DEC A
    JR NZ,Left
    DEC H
    Left:
    DEC L
    DEC H
    JR NZ,SetPlace
    INC H
    LD A,L
    AND A
    JR Z,SetPlace
    CALL GetLineEnd
    JR NZ,SetPlace
    LD A,[LineLength]
    LD H,A
    CALL ReadCharacter
    INC A
    JR NZ,Above
    DEC H
    Above:
    DEC L
    SetPlace:
    INC L
    LD [CursorRow],HL
    JR DeleteKey::Delete
.endproc

;; DEL: takes the character at the cursor away.
;;
;; The rest of the line moves left, and then as many characters from the next line that this one goes on in come up as
;; there is room for, and so on.
;; In:    IX = the driver's work
.proc DeleteKey
    CALL HideCursor
    Delete:
    LD HL,[CursorRow]
    CALL ReadCharacter

    ; Nothing but $FF is at the cursor, so it is the first character of the next line.
    INC A
    JR NZ,GetWidth
    LD H,1
    INC L
    LD [CursorRow],HL
    GetWidth:
    CALL GetHalfAtCursor
    LD HL,[CursorRow]
    CP 1
    JR NZ,HasPlace
    DEC H
    LD [CursorRow],HL
    HasPlace:
    AND A
    LD D,1                              ; D is the number of columns that become free
    JR Z,Shift
    INC D

    ; If the kanji is the first of its line because it didn't fit above, and a character of one byte follows it,
    ; that one fits there.
    LD A,H
    DEC A
    JR NZ,Shift
    LD A,L
    DEC A
    JR Z,Shift
    PUSH HL
    DEC L
    LD A,[LineLength]
    LD H,A
    CALL ReadCharacter
    INC A
    POP HL
    JR NZ,Shift
    LD H,3
    PUSH HL
    CALL GetHalf
    POP HL
    LD H,1
    AND A
    JR NZ,Shift
    DEC L
    LD A,[LineLength]
    LD H,A
    LD [CursorRow],HL
    DEC D
    PUSH HL
    INC L
    LD H,3
    JR TakeNext
    Shift:
    LD E,0
    ShiftNext:
    ADD HL,DE
    LD A,[LineLength]
    CP H
    JR C,LineEnd
    CALL ReadCharacter
    LD A,H
    SUB D
    LD H,A
    CALL DrawCharacter
    INC H
    JR ShiftNext

    ; The end of the line. A $FF there is one column more that is free.
    LineEnd:
    PUSH DE
    CALL GetLineEnd
    POP DE
    JR NZ,EraseRest
    LD A,C
    ADD A,1
    LD A,D
    ADC A,0
    LD D,A
    LD A,[LineLength]
    SUB D
    INC A
    LD H,A
    PUSH HL
    INC L
    LD H,1

    ; D columns are free. The place they are at is on the stack.
    TakeNext:
    CALL ReadCharacter
    CALL IsSingleByte
    LD A,2
    SBC A,0
    CP D
    JR Z,Fits
    JR NC,DoesNotFit
    Fits:
    LD E,A
    NEG
    ADD A,D
    LD D,A
    DEC E
    JR Z,PutLast
    INC H
    EX [SP],HL
    CALL DrawCharacter
    INC H
    EX [SP],HL
    CALL ReadCharacter
    PutLast:
    INC H
    EX [SP],HL
    CALL DrawCharacter
    INC H
    EX [SP],HL
    LD A,D
    AND A
    JR NZ,TakeNext

    ; Now the next line moves left, by the columns that went up.
    POP AF
    LD D,H
    DEC D
    LD H,1
    JR Shift
    DoesNotFit:
    EX [SP],HL
    LD C,$FF
    CALL DrawCharacter
    POP HL
    LD D,H
    DEC D
    LD H,1
    JR NZ,Shift
    JP ShowCursor
    EraseRest:
    LD A,H
    SUB D
    LD H,A
    CALL EraseToEnd
    JP ShowCursor
.endproc

;; CTRL+U: erases the line.
;; In:    HL = the cursor's place, IX = the driver's work
.proc EraseLineKey
    CALL HideCursor
    CALL FindLineStart
    LD [CursorRow],HL
    JR EraseToEndKey::NextLine
.endproc

;; CTRL+E: erases the line from the cursor on.
;; In:    IX = the driver's work
.proc EraseToEndKey
    CALL HideCursor
    CALL GetHalfAtCursor

    ; From the start of a kanji.
    DEC A
    LD HL,[CursorRow]
    JR NZ,NextLine
    DEC H
    LD [CursorRow],HL
    NextLine:
    CALL GetLineEnd
    PUSH AF
    CALL EraseToEnd
    POP AF
    JR NZ,Done
    LD H,1
    INC L
    JR NextLine

    ; No more inserting, after any of these keys.
    Done:
    CALL ShowCursor
    XOR A
    LD [InsertMode],A
    JP SetCursorStyle
.endproc

;; CTRL+N: moves the cursor after the last character of the line.
;; In:    IX = the driver's work
.proc LineEndKey
    CALL HideCursor
    LD HL,[CursorRow]
    DEC L
    NextLine:
    INC L
    CALL GetLineEnd
    JR Z,NextLine
    LD A,[LineLength]
    LD H,A
    INC H
    SkipSpaces:
    DEC H
    JR Z,Found
    CALL ReadCharacter
    CP $20
    JR Z,SkipSpaces
    Found:
    CALL MoveRightOrNext
    JR EraseToEndKey::Done
.endproc

;; CTRL+F: moves the cursor to the next word.
;; In:    IX = the driver's work
.proc NextWordKey
    CALL HideCursor
    CALL StepLeft
    SkipWord:
    CALL StepRight
    JR Z,EraseToEndKey::Done
    JR C,SkipWord
    SkipOthers:
    CALL StepRight
    JR Z,EraseToEndKey::Done
    JR NC,SkipOthers
    JR EraseToEndKey::Done
.endproc

;; CTRL+B: moves the cursor to the word before.
;; In:    IX = the driver's work
.proc LastWordKey
    CALL HideCursor
    SkipOthers:
    CALL StepLeft
    JR Z,EraseToEndKey::Done
    JR NC,SkipOthers
    SkipWord:
    CALL StepLeft
    JR Z,EraseToEndKey::Done
    JR C,SkipWord
    CALL MoveRightOrNext
    JR EraseToEndKey::Done
.endproc

;; Moves the cursor right by a character, and looks at what is there. It gives what <StepLeft> does, with zero set at
;; the bottom right.
;; In:    IX = the driver's work
.proc StepRight
    LD HL,[CursorRow]
    CALL MoveRightOrNext
    CALL GetHalfAtCursor
    DEC A
    LD HL,[CursorRow]
    CALL Z,MoveRightOrNext
    CALL GetRows
    LD E,A
    LD A,[LineLength]
    LD D,A
    JR StepLeft::Look
.endproc

;; Moves the cursor left by a character, and looks at what is there.
;; In:    IX = the driver's work
;; Out:   zero = set if the cursor is at the top left; otherwise carry = set if it is at a letter, a digit, a kana or a
;;   kanji
.proc StepLeft
    LD HL,[CursorRow]
    CALL MoveLeft
    CALL GetHalfAtCursor
    DEC A
    LD HL,[CursorRow]
    CALL Z,MoveLeft
    LD DE,$0101
    Look:
    LD HL,[CursorRow]
    RST $20                             ; <Bios::CompareWords>
    RET Z
    LD DE,Return
    PUSH DE
    CALL ReadCharacter
    CP $30
    CCF
    RET NC
    CP $3A
    RET C
    CP $41
    CCF
    RET NC
    CP $5B
    RET C
    CP $61
    CCF
    RET NC
    CP $7B
    RET C
    CP $81
    CCF
    RET NC
    CP $A0
    RET C
    CP $A6
    CCF
    Return:
    LD A,0
    INC A
    RET
.endproc

;; Finds where the line that the cursor is in starts.
;; In:    L = the row
;; Out:   HL = the column and row of the start: <InputStart> if that is in the line's first row
.proc FindLineStart
    DEC L
    JR Z,Found
    CALL GetLineEnd
    JR Z,FindLineStart
    Found:
    INC L
    LD A,[InputStart]
    CP L
    LD H,1
    RET NZ
    LD HL,[InputStart]
    RET
.endproc

;; Cursor left.
;; In:    HL = the cursor's place, IX = the driver's work
.proc LeftKey
    CALL HideCursor
    CALL MoveLeftOnly
    JP EraseToEndKey::Done
.endproc

;; Cursor down.
;; In:    HL = the cursor's place, IX = the driver's work
.proc DownKey
    CALL HideCursor
    CALL MoveDownOrList
    JP EraseToEndKey::Done
.endproc

;; Moves the cursor down. With SHIFT, on the last line, it lists the program's next line instead (<CanList>).
;; In:    HL = the cursor's place, IX = the driver's work
.proc MoveDownOrList
    CALL CanList
    JP NC,MoveDown
    CALL GetRows
    LD HL,[CursorRow]
    CP L
    JP NZ,MoveDown

    ; The last line number on the screen, looking up.
    NextRow:
    LD A,L
    DEC A
    JR Z,ReadNumber
    DEC L
    CALL GetLineEnd
    JR Z,NextRow
    INC L
    ReadNumber:
    CALL ReadLineNumber
    JR C,HasNumber
    DEC L
    JR NZ,NextRow
    LD DE,$FFFF

    ; The first line of the program after it, or the first of all if there was none.
    HasNumber:
    INC DE
    LD BC,[ProgramStart]
    NextLine:
    LD L,C
    LD H,B
    LD C,[HL]
    INC HL
    LD B,[HL]
    LD A,C
    OR B
    RET Z
    INC HL
    LD A,[HL]
    SUB E
    INC HL
    LD A,[HL]
    SBC A,D
    JR C,NextLine
    DEC HL
    CALL ListLine
    LD HL,[CursorRow]
    PUSH HL
    CALL GetRows
    CP B
    JR C,Scroll
    JR Z,Scroll
    LD L,B

    ; As many lines go off the top as the new one needs. If the last of them goes on in the next, that has to go as
    ; well.
    ScrollMore:
    CALL GetLineEnd
    JR NZ,Scroll
    PUSH HL
    LD L,1
    CALL DeleteLine
    POP HL
    JR ScrollMore
    Scroll:
    LD L,1
    CALL DeleteLine
    POP HL
    PUSH HL
    LD H,1
    LD [CursorRow],HL
    CALL PrintListedLine
    POP HL
    LD [CursorRow],HL
    RET
.endproc

;; Prints the line that <ListLine> made.
;; In:    IX = the driver's work
.proc PrintListedLine
    LD HL,SwapValue
    CALL PrintText
    LD HL,LineBuffer
.endproc

;; Prints characters up to a 0.
;; In:    HL = the text, IX = the driver's work
.proc PrintText
    LD A,[HL]
    AND A
    RET Z
    PUSH HL
    CALL PutCharacter
    POP HL
    INC HL
    JR PrintText
.endproc

;; Cursor up.
;; In:    HL = the cursor's place, IX = the driver's work
.proc UpKey
    CALL HideCursor
    CALL MoveUpOrList
    JP EraseToEndKey::Done
.endproc

;; Moves the cursor up. With SHIFT, on the first line, it lists the line of the program before instead (<CanList>).
;; In:    HL = the cursor's place, IX = the driver's work
.proc MoveUpOrList
    CALL CanList
    JP NC,MoveUp
    LD A,[CursorRow]
    DEC A
    JP NZ,MoveUp

    ; The first line number on the screen.
    LD L,0
    NextRow:
    INC L
    CALL ReadLineNumber
    JR C,HasNumber
    NextLine:
    CALL GetRows
    CP L
    JR Z,NoNumber
    CALL GetLineEnd
    JR NZ,NextRow
    INC L
    JR NextLine
    NoNumber:
    LD DE,$FFFF

    ; The last line of the program before that, in BC.
    HasNumber:
    LD BC,0
    LD HL,[ProgramStart]
    NextProgramLine:
    LD A,[HL]
    INC HL
    OR [HL]
    JR Z,Found
    INC HL
    LD A,[HL]
    SUB E
    INC HL
    LD A,[HL]
    SBC A,D
    JR NC,Found
    DEC HL
    LD C,L
    LD B,H
    DEC HL
    LD A,[HL]
    DEC HL
    LD L,[HL]
    LD H,A
    JR NextProgramLine
    Found:
    LD A,C
    OR B
    RET Z
    LD L,C
    LD H,B
    CALL ListLine
    CALL GetRows
    SUB B
    JR Z,Open
    JR C,Open
    LD L,A

    ; If the last line that stays goes on below, it goes too.
    CheckBottom:
    CALL GetLineEnd
    JR NZ,Open
    INC B
    DEC L
    JR NZ,CheckBottom
    Open:
    LD HL,[CursorRow]
    PUSH HL
    CALL Home
    OpenNext:
    PUSH BC
    CALL InsertLine
    POP BC
    DJNZ OpenNext
    CALL PrintListedLine
    POP HL
    LD [CursorRow],HL
    RET
.endproc

;; Makes a line of BASIC's program text: its number and a space in <SwapValue>, and the rest in <LineBuffer>.
;; In:    HL = the line's number in the program
;; Out:   B = the rows that it takes on the screen
;; Keeps: IX
.proc ListLine
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    PUSH HL
    EX DE,HL
    CALL MakeLineNumber
    POP HL
    PUSH IX
    LD IX,Basic::ExpandLine
    CALL Bios::CallBasic
    POP IX

    ; The length of both; C starts at -2 for the two ends.
    LD HL,SwapValue - 1
    LD C,$FE
    XOR A
    CountNumber:
    INC HL
    INC C
    CP [HL]
    JR NZ,CountNumber
    LD HL,LineBufferComma
    CountText:
    INC HL
    INC C
    CP [HL]
    JR NZ,CountText
    LD B,A
    LD A,[LineLength]
    LD E,A
    LD A,C
    Divide:
    INC B
    SUB E
    JR NC,Divide
    RET
.endproc

;; Reads the line number at the start of a line on the screen.
;; In:    L = the row, IX = the driver's work
;; Out:   carry = set if there is one, and DE = the number
.proc ReadLineNumber
    LD H,1
    LD A,[LineLength]
    LD B,A
    SkipSpaces:
    CALL ReadCharacter
    CP $20
    JR NZ,FirstDigit
    INC H
    DJNZ SkipSpaces
    RET
    FirstDigit:
    SUB $30
    CCF
    RET NC
    CP $0A
    RET NC
    LD DE,0
    NextDigit:
    CALL ReadCharacter
    CP $20
    JR Z,NextColumn
    SUB $30
    RET C
    CP $0A
    CCF
    RET C
    PUSH HL

    ; Ten times the number, and the digit.
    LD L,E
    LD H,D
    ADD HL,HL
    ADD HL,HL
    ADD HL,DE
    ADD HL,HL
    LD E,A
    LD D,0
    ADD HL,DE
    EX DE,HL
    POP HL
    NextColumn:
    INC H
    DJNZ NextDigit
    SCF
    RET
.endproc

;; Writes a number in decimal in <SwapValue>, with a space and a 0 after it.
;; In:    HL = the number
.proc MakeLineNumber
    LD DE,SwapValue
    XOR A
    LD BC,-10000 & $FFFF
    CALL MakeDigit
    LD BC,-1000 & $FFFF
    CALL MakeDigit
    LD BC,-100 & $FFFF
    CALL MakeDigit
    LD BC,-10 & $FFFF
    CALL MakeDigit
    LD A,L
    OR $30
    LD [DE],A
    INC DE
    LD A,$20
    LD [DE],A
    INC DE
    XOR A
    LD [DE],A
    RET
.endproc

;; Writes a digit of a number, unless it is a 0 at the start.
;; In:    A = 0 if there was no digit yet, HL = the number, or what is left of it, BC = -10000, -1000, -100 or -10; DE =
;;   where the digit goes
;; Out:   A = 0 if there is still none, HL = what is left, DE = the next place
.proc MakeDigit
    PUSH AF
    LD A,$FF
    Subtract:
    INC A
    ADD HL,BC
    JR C,Subtract
    SBC HL,BC
    POP BC
    INC B
    DJNZ Write
    AND A
    RET Z
    Write:
    OR $30
    LD [DE],A
    INC DE
    RET
.endproc

;; Asks whether the cursor keys list the program: bit 6 of <KanjiFlags> must be set, BASIC's own line be typed, and
;; SHIFT be down.
;; Out:   carry = set if so
.proc CanList
    LD A,[KanjiFlags]
    AND $40
    RET Z
    LD A,[DecimalCount]
    AND A
    RET Z
    LD A,[NewKeys + 6]
    RRCA
    CCF
    RET
.endproc
