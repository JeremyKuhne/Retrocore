; retrocore: style=strict

;; The screen editor: typing a line anywhere on the screen, which RETURN then reads from there.

;; Has a line of a program typed. With `AUTO` it starts after the line number.
;; Out: HL = <LineBufferComma>, before the line; carry = set for CTRL+STOP
.proc ReadProgramLine
    CALL HookProgramLine
    LD A,[AutoFlag]
    AND A
    JR NZ,ReadLine
    LD L,0
    JR ReadLine::Start
.endproc

;; Shows a question mark and has a line typed.
;; Out: HL = <LineBufferComma>, before the line; carry = set for CTRL+STOP
.proc ReadLineAfterQuestion
    CALL HookQuestionLine
    LD A,'?'
    RST $18
    LD A,' '
    RST $18
.endproc

;; Has a line typed, up to 254 characters.
;; Out: HL = <LineBufferComma>, before the line; carry = set for CTRL+STOP
.proc ReadLine
    CALL HookInputLine
    LD HL,[CursorRow]
    DEC L
    CALL NZ,EndLine                     ; the line above ends there
    INC L
    Start:
    LD [InputStart],HL
    XOR A
    LD [BreakFlag],A

    ; Do what a key asks: only EnterLine and LineBroken come back with a carry.
    NextKey:
    CALL CharacterIn
    LD HL,EditorCodes-2
    LD C,(EnterLine-EditorCodes)/3
    CALL RunCode
    PUSH AF
    CALL NZ,TypeOnScreen
    POP AF
    JR NC,NextKey
    LD HL,LineBufferComma
    RET Z
    CCF
    Ignore:
    RET
.endproc

;; Puts a typed character on the screen: a tab as spaces, and the others over or before the one there.
;; In: A = the character
.proc TypeOnScreen
    PUSH AF
    CP CHAR_TAB
    JR NZ,NotTab
    POP AF
    NextSpace:
    LD A,' '
    CALL TypeOnScreen
    LD A,[CursorColumn]
    DEC A
    AND $07
    JR NZ,NextSpace
    RET
    NotTab:
    POP AF
    LD HL,InsertMode
    CP CHAR_GRAPHIC_HEADER
    JR Z,Show
    CP ' '
    JR C,Control
    PUSH AF
    LD A,[HL]
    AND A
    CALL NZ,InsertSpace
    POP AF
    Show:
    RST $18
    RET

    ; A cursor key or the like ends inserting.
    Control:
    LD [HL],0
    RST $18
    .byte $3E                           ; LD A takes the next byte
.endproc

;; Makes the cursor a line, as while inserting.
.proc SetLineCursor
    .byte $3E                           ; LD A takes the next byte, which is not 0
.endproc

;; Makes the cursor a block.
.proc SetBlockCursor
    XOR A
.endproc

;; Sets the cursor's style.
;; In: A = 0 for a block
.proc SetCursorStyle
    PUSH AF
    CALL HideCursor
    POP AF
    LD [CursorStyle],A
    JP ShowCursor
.endproc

;; The control codes of the editor's own; the others are the screen's.
EditorCodes:
    CodeEntry CHAR_BACKSPACE, BackspaceKey
    CodeEntry CHAR_INSERT, InsertKey
    CodeEntry CHAR_ESCAPE, ReadLine::Ignore
    CodeEntry CHAR_CTRL_B, PreviousWord
    CodeEntry CHAR_CTRL_F, NextWord
    CodeEntry CHAR_CTRL_N, LineEndKey
    CodeEntry CHAR_CTRL_E, EraseRest
    CodeEntry CHAR_CTRL_C, LineBroken::Break
    CodeEntry CHAR_RETURN, EnterLine
    CodeEntry CHAR_CTRL_U, EraseWholeLine
    CodeEntry CHAR_RUBOUT, DeleteKey

;; RETURN: copies the line from the screen to <LineBuffer>, without spaces at its end, and ends <ReadLine>.
;; In: HL = the cursor
.proc EnterLine
    CALL FindLineStart
    LD A,[AutoFlag]
    AND A
    JR Z,FromStart
    LD H,1
    FromStart:
    PUSH HL
    CALL HideCursor
    POP HL

    ; Copy up to 254 characters.
    LD DE,LineBuffer
    LD B,254
    DEC L
    NextRow:
    INC L
    NextCharacter:
    PUSH DE
    PUSH BC
    CALL ReadScreen
    POP BC
    POP DE
    AND A
    JR Z,Next
    CP ' '

    ; A graphic character is two bytes in the line.
    JR NC,Store
    DEC B
    JR Z,Strip
    LD C,A
    LD A,CHAR_GRAPHIC_HEADER
    LD [DE],A
    INC DE
    LD A,C
    ADD A,$40
    Store:
    LD [DE],A
    INC DE
    DEC B
    JR Z,Strip
    Next:
    INC H
    LD A,[LineLength]
    CP H
    JR NC,NextCharacter
    PUSH DE
    CALL GetLineEnd
    POP DE
    LD H,1
    JR Z,NextRow
    Strip:
    DEC DE
    LD A,[DE]
    CP ' '
    JR Z,Strip

    ; End the line with a 0.
    PUSH HL
    PUSH DE
    CALL ShowCursor
    POP DE
    POP HL
    INC DE
    XOR A
    LD [DE],A
    Finish:
    LD A,CHAR_RETURN
    AND A

    ; Go to the line below the last row, and back past RunCode to ReadLine.
    Leave:
    PUSH AF
    CALL EndLine
    CALL MoveCursor
    LD A,CHAR_LINE_FEED
    RST $18
    XOR A
    LD [InsertMode],A
    POP AF
    SCF
    POP HL
    RET
.endproc

;; CTRL+STOP or CTRL+C: ends the line without reading it.
;; In: L = the cursor's row less 1, or the cursor's place at <LineBroken::Break>
.proc LineBroken
    INC L
    Break:
    CALL GetLineEnd
    JR Z,LineBroken
    CALL SetBlockCursor
    XOR A
    LD [LineBuffer],A
    LD H,1
    PUSH HL
    CALL InitializeSound

    ; Is it ReadLine's end with a carry, or does ON STOP GOSUB or a cartridge get an empty line?
    CALL BreakIsTrapped
    POP HL
    JR C,EnterLine::Finish
    LD A,[ProgramInRom]
    AND A
    JR NZ,EnterLine::Finish
    JR EnterLine::Leave
.endproc

;; INS: starts or ends inserting. The cursor shows which.
.proc InsertKey
    LD HL,InsertMode
    LD A,[HL]
    XOR $FF
    LD [HL],A
    JP Z,SetBlockCursor
    JP SetLineCursor
.endproc

;; Makes room for a character at the cursor: moves the rest of the line right, into a new row if it must.
.proc InsertSpace
    CALL HideCursor
    LD HL,[CursorRow]
    LD C,' '
    NextRow:
    PUSH HL

    ; Exchange each character with the one before it.
    NextCharacter:
    PUSH BC
    CALL ReadScreen
    POP DE
    PUSH BC
    LD C,E
    CALL WriteScreen
    POP BC
    LD A,[LineLength]
    INC H
    CP H
    LD A,D
    JR NC,NextCharacter

    ; A row that ends its line loses its last character to a new one, unless that is a space and the
    ; cursor isn't in the last column.
    POP HL
    CALL GetLineEnd
    JR Z,Continue
    LD A,C
    CP ' '
    PUSH AF
    JR NZ,NewRow
    LD A,[LineLength]
    CP H
    JR Z,NewRow
    POP AF
    JP ShowCursor
    NewRow:
    CALL ContinueLine
    INC L
    PUSH BC
    PUSH HL
    CALL GetTextLines
    CP L
    JR C,ScrollUp
    CALL InsertLine::At
    JR Inserted

    ; There is no room below: the rows above scroll up.
    ScrollUp:
    LD HL,CursorRow
    DEC [HL]
    JR NZ,Scroll
    INC [HL]
    Scroll:
    LD L,1
    CALL DeleteLine::At
    POP HL
    DEC L
    PUSH HL
    Inserted:
    POP HL
    POP BC
    POP AF
    JP Z,ShowCursor
    DEC L
    Continue:
    INC L
    LD H,1
    JR NextRow
.endproc

;; DEL: deletes the character under the cursor.
;; In: HL = the cursor
.proc DeleteKey
    LD A,[LineLength]
    CP H
    JR NZ,ToNext
    CALL GetLineEnd
    JR NZ,BackspaceKey::RowEnd
    ToNext:
    LD A,CHAR_RIGHT
    RST $18
    LD HL,[CursorRow]
.endproc

;; BS: moves the cursor back and deletes the character there.
;; In: HL = the cursor
.proc BackspaceKey
    PUSH HL
    CALL HideCursor
    POP HL
    DEC H
    JP NZ,Deleting

    ; From the first column, go to the end of the row above if the line goes on from there.
    INC H
    PUSH HL
    DEC L
    JR Z,Place
    LD A,[LineLength]
    LD H,A
    CALL GetLineEnd
    JR NZ,Place
    EX [SP],HL
    Place:
    POP HL
    Deleting:
    LD [CursorRow],HL

    ; Move the rest of the row left.
    NextRow:
    LD A,[LineLength]
    CP H
    JR Z,RowEnd
    INC H
    NextCharacter:
    CALL ReadScreen
    DEC H
    CALL WriteScreen
    INC H
    INC H
    LD A,[LineLength]
    INC A
    CP H
    JR NZ,NextCharacter
    DEC H

    ; The row's last character is the next one's first, if the line goes on.
    RowEnd:
    LD C,' '
    CALL WriteScreen
    CALL GetLineEnd
    JP NZ,ShowCursor
    PUSH HL
    INC L
    LD H,1
    CALL ReadScreen
    EX [SP],HL
    CALL WriteScreen
    POP HL
    JR NextRow
.endproc

;; CTRL+U: erases the line.
;; In: HL = the cursor
.proc EraseWholeLine
    CALL HideCursor
    CALL FindLineStart
    LD [CursorRow],HL
    JR EraseRest::NextRow
.endproc

;; CTRL+E: erases the line from the cursor on.
;; In: HL = the cursor
.proc EraseRest
    PUSH HL
    CALL HideCursor
    POP HL
    NextRow:
    CALL GetLineEnd
    PUSH AF
    CALL EraseToLineEnd
    POP AF
    JR NZ,Finish
    LD H,1
    INC L
    JR NextRow

    ;; Shows the cursor again, as a block, and ends inserting.
    Finish:
    CALL ShowCursor
    XOR A
    LD [InsertMode],A
    JP SetBlockCursor
.endproc

;; CTRL+N: moves the cursor past the line's last character.
.proc LineEndKey
    CALL HideCursor
    LD HL,[CursorRow]
    DEC L
    NextRow:
    INC L
    CALL GetLineEnd
    JR Z,NextRow
    LD A,[LineLength]
    LD H,A
    INC H
    Back:
    DEC H
    JR Z,Found
    CALL ReadScreen
    CP ' '
    JR Z,Back
    Found:
    CALL CursorForward
    JR EraseRest::Finish
.endproc

;; CTRL+F: moves the cursor to the next word.
.proc NextWord
    CALL HideCursor
    CALL StepBack
    InWord:
    CALL StepForward
    JR Z,EraseRest::Finish
    JR C,InWord
    Between:
    CALL StepForward
    JR Z,EraseRest::Finish
    JR NC,Between
    JR EraseRest::Finish
.endproc

;; CTRL+B: moves the cursor to the start of the word before.
.proc PreviousWord
    CALL HideCursor
    Between:
    CALL StepBack
    JR Z,EraseRest::Finish
    JR NC,Between
    InWord:
    CALL StepBack
    JR Z,EraseRest::Finish
    JR C,InWord
    CALL CursorForward
    JR EraseRest::Finish
.endproc

;; Moves the cursor right and looks at the character there.
;; Out: zero = set if it is now at the screen's end; carry = set if it is in a word
.proc StepForward
    LD HL,[CursorRow]
    CALL CursorForward
    CALL GetTextLines
    LD E,A
    LD A,[LineLength]
    LD D,A
    JR StepBack::Look
.endproc

;; Moves the cursor left and looks at the character there.
;; Out: zero = set if it is now at the screen's start; carry = set if it is in a word
.proc StepBack
    LD HL,[CursorRow]
    CALL CursorBack
    LD DE,$0101

    ;; In: DE = the place at which the cursor can't move.
    Look:
    LD HL,[CursorRow]
    RST $20
    RET Z

    ; Words have digits, letters, and characters from 134 on, but for 160 to 165. Each `RET` goes to ClearZero.
    LD DE,ClearZero
    PUSH DE
    CALL ReadScreen
    CP '0'
    CCF
    RET NC
    CP '9'+1
    RET C
    CP 'A'
    CCF
    RET NC
    CP 'Z'+1
    RET C
    CP 'a'
    CCF
    RET NC
    CP 'z'+1
    RET C
    CP $86
    CCF
    RET NC
    CP $A0
    RET C
    CP $A6
    CCF
.endproc

;; Clears the zero flag.
;; Out: A = 1, zero = clear
;; Keeps: BC, DE, HL
.proc ClearZero
    LD A,0
    INC A
    RET
.endproc

;; Finds the start of the line the cursor is in, over all its rows.
;; In: L = the row
;; Out: HL = the first row's start, or where typing started if that was in this row
;; Keeps: BC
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

;; Goes to <InitializeBasic>.
.proc StartBasic
    JP InitializeBasic
.endproc

;; Goes to <CheckNextCharacter>.
.proc CheckCharacter
    JP CheckNextCharacter
.endproc

;; Goes to <GetNextCharacter>.
.proc NextCharacter
    JP GetNextCharacter
.endproc

;; Goes to <TestValueType>.
.proc GetValueType
    JP TestValueType
.endproc
