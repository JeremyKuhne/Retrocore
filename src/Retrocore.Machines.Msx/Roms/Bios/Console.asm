; retrocore: style=strict

;; Characters on the text screens: the control codes, the escape sequences, the cursor and the function keys' line.

;; An entry of <ControlCodes>, <EscapeCodes> or <EditorCodes>.
;; Parameters: code = the character; routine = what it does
.macro CodeEntry code, routine
    .byte code
    .word routine
.endmacro

;; Moves the cursor, with an escape sequence.
;; In: H = the column, from 1; L = the row, from 1
;; Out: A = the column plus $1F
.proc MoveCursor
    LD A,CHAR_ESCAPE
    RST $18
    LD A,'Y'
    RST $18
    LD A,L
    ADD A,$1F
    RST $18
    LD A,H
    ADD A,$1F
    RST $18
    RET
.endproc

;; Follows the two bytes of a graphic character: 1, and then its code plus $40.
;; In: A = the byte
;; Out: carry = clear for the first byte, which prints nothing; zero = clear for a graphic character; A = the character
;; Keeps: BC, DE, HL
.proc ConvertCharacter
    PUSH HL
    PUSH AF
    LD HL,GraphicHeader
    XOR A
    CP [HL]
    LD [HL],A
    JR Z,NoHeader
    POP AF
    SUB $40                             ; the graphic characters are 0 to 31
    CP $20
    JR C,Return
    ADD A,$40
    Ordinary:
    CP A
    SCF
    Return:
    POP HL
    RET
    NoHeader:
    POP AF
    CP CHAR_GRAPHIC_HEADER
    JR NZ,Ordinary
    LD [HL],A
    POP HL
    RET
.endproc

;; Puts a character on a text screen, or acts on a control code. Graphic screens show nothing.
;; In: A = the character
;; Keeps: AF, BC, DE, HL
.proc CharacterOut
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH AF
    CALL HookCharacterOut
    CALL CheckTextScreen
    JR NC,RestoreAll
    CALL HideCursor
    POP AF
    PUSH AF
    CALL PutCharacter
    CALL ShowCursor
    LD A,[CursorColumn]
    DEC A
    LD [ScreenColumn],A
    RestoreAll:
    POP AF

    ;; Restores all but AF, for other routines too.
    RestoreRegisters:
    POP BC
    POP DE
    POP HL
    RET
.endproc

;; Puts a character at the cursor and moves it, with the cursor hidden.
;; In: A = the character
.proc PutCharacter
    CALL ConvertCharacter
    RET NC
    LD C,A                              ; a graphic character is never a control code
    JR NZ,Print

    ; Go on with an escape sequence.
    LD HL,EscapeState
    LD A,[HL]
    AND A
    JP NZ,ContinueEscape

    ; Act on a control code.
    LD A,C
    CP $20
    JR C,RunControlCode

    ; Show the character, and go to the next line after the last column.
    Print:
    LD HL,[CursorRow]
    CP CHAR_RUBOUT
    JP Z,DeleteCharacter
    CALL WriteScreen
    CALL CursorRight
    RET NZ
    XOR A                               ; the line goes on in the next
    CALL SetLineEnd
    LD H,1

    ; Go down; on the last line, scroll by deleting the first.
    LineFeed:
    CALL CursorDown
    RET NZ
    CALL SetCursor
    LD L,1
    JP DeleteLine::At
.endproc

;; Does what a control code asks.
;; In: A = the code
.proc RunControlCode
    LD HL,ControlCodes-2
    LD C,(EscapeCodes-ControlCodes)/3
.endproc

;; Finds a character in a table of <CodeEntry> and calls its routine, if there.
;; In: A = the character; HL = the table minus 2; C = its length
;; Out: zero = clear and A = the character if it isn't there, or zero = set and A = 0 after a routine
.proc RunCode
    INC HL
    INC HL
    AND A
    DEC C
    RET M
    CP [HL]
    INC HL
    JR NZ,RunCode

    ; Call the routine with the cursor in HL.
    LD C,[HL]
    INC HL
    LD B,[HL]
    LD HL,[CursorRow]
    CALL CallBC
    XOR A
    RET

    ;; Goes to BC, with HL the cursor.
    CallBC:
    PUSH BC
    RET
.endproc

;; The control codes and what they do.
ControlCodes:
    CodeEntry CHAR_BELL, Beep
    CodeEntry CHAR_BACKSPACE, CursorBack
    CodeEntry CHAR_TAB, NextTab
    CodeEntry CHAR_LINE_FEED, PutCharacter::LineFeed
    CodeEntry CHAR_HOME, CursorHome
    CodeEntry CHAR_CLEAR_SCREEN, ClearTextScreen
    CodeEntry CHAR_RETURN, CarriageReturn
    CodeEntry CHAR_ESCAPE, StartEscape::Escape
    CodeEntry CHAR_RIGHT, CursorForward
    CodeEntry CHAR_LEFT, CursorBack
    CodeEntry CHAR_UP, CursorUp
    CodeEntry CHAR_DOWN, CursorDown

;; The characters after an escape and what they do, as on a VT-52: `Y`, and `x` and `y`, take more characters.
EscapeCodes:
    CodeEntry 'j', ClearTextScreen
    CodeEntry 'E', ClearTextScreen
    CodeEntry 'K', EraseToLineEnd
    CodeEntry 'J', EraseToScreenEnd
    CodeEntry 'l', EraseLine
    CodeEntry 'L', InsertLine
    CodeEntry 'M', DeleteLine
    CodeEntry 'Y', StartEscape::Position
    CodeEntry 'A', CursorUp
    CodeEntry 'B', CursorDown
    CodeEntry 'C', CursorRight
    CodeEntry 'D', CursorLeft
    CodeEntry 'H', CursorHome
    CodeEntry 'x', StartEscape::Reset
    CodeEntry 'y', StartEscape::Set

;; Notes in <EscapeState> what the next character of an escape sequence is: 1 after `x`, 2 after `y`, 4 and then 3 after
;; `Y`, and 255 after the escape itself.
.proc StartEscape
    Reset:
    LD A,ESCAPE_RESET
    .byte $01                           ; LD BC takes the next two bytes
    Set:
    LD A,ESCAPE_SET
    .byte $01
    Position:
    LD A,ESCAPE_ROW
    .byte $01
    Escape:
    LD A,ESCAPE_STARTED
    LD [EscapeState],A
    RET
.endproc

;; Goes on with an escape sequence.
;; In: A = <EscapeState>; HL = its address; C = the character
.proc ContinueEscape
    JP P,MoreCharacters

    ; The character after the escape itself.
    LD [HL],0
    LD A,C
    LD HL,EscapeCodes-2
    LD C,(StartEscape-EscapeCodes)/3
    JP RunCode
    MoreCharacters:
    DEC A
    JR Z,AfterReset
    DEC A
    JR Z,AfterSet

    ; `Y`'s row and then its column, each plus 32: a place past the end is the last one.
    DEC A
    LD [HL],A
    LD A,[LineLength]
    LD DE,CursorColumn
    JR Z,Place
    LD [HL],ESCAPE_COLUMN
    CALL GetTextLines
    DEC DE
    Place:
    LD B,A
    LD A,C
    SUB $20
    CP B
    INC A
    LD [DE],A
    RET C
    LD A,B
    LD [DE],A
    RET

    ; `x4` makes the cursor a block, and `x5` hides it.
    AfterReset:
    LD [HL],A
    LD A,C
    SUB '4'
    JR Z,Style
    DEC A
    JR Z,Shown
    RET

    ; `y4` makes it a line, and `y5` shows it.
    AfterSet:
    LD [HL],A
    LD A,C
    SUB '4'
    JR NZ,NotStyle
    INC A
    Style:
    LD [CursorStyle],A
    RET
    NotStyle:
    DEC A
    RET NZ
    INC A
    Shown:
    LD [CursorShown],A
    RET
.endproc

;; Shows the cursor while a key is waited for, if it is off the rest of the time.
.proc ShowCursorForInput
    LD A,[CursorShown]
    AND A
    RET NZ
    JR ShowCursor::Show
.endproc

;; Shows the cursor, if it is on: the character under it is shown inverted, as character 255.
.proc ShowCursor
    LD A,[CursorShown]
    AND A
    RET Z

    ;; Also: DSPCSR (MSXTDB)
    Show:
    CALL HookShowCursor
    CALL CheckTextScreen
    RET NC

    ; Keep the character, and get its pattern.
    LD HL,[CursorRow]
    PUSH HL
    CALL ReadScreen
    LD [CursorCharacter],A
    LD L,A
    LD H,0
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    EX DE,HL
    LD HL,[PatternTable]
    PUSH HL
    ADD HL,DE
    CALL ReadPattern

    ; Invert the pattern, or only its last three lines, as character 255's.
    LD HL,LineWork+7
    LD B,8
    LD A,[CursorStyle]
    AND A
    JR Z,NextLine
    LD B,3
    NextLine:
    LD A,[HL]
    CPL
    LD [HL],A
    DEC HL
    DJNZ NextLine
    POP HL
    LD BC,255*8
    ADD HL,BC
    CALL WritePattern
    POP HL
    LD C,255
    JP WriteScreen
.endproc

;; Hides the cursor <ShowCursorForInput> showed.
.proc HideCursorAfterInput
    LD A,[CursorShown]
    AND A
    RET NZ
    JR HideCursor::Hide
.endproc

;; Hides the cursor, if it is on: puts the character under it back.
.proc HideCursor
    LD A,[CursorShown]
    AND A
    RET Z

    ;; Also: ERACSR (MSXTDB)
    Hide:
    CALL HookHideCursor
    CALL CheckTextScreen
    RET NC
    LD HL,[CursorRow]
    LD A,[CursorCharacter]
    LD C,A
    JP WriteScreen
.endproc

;; Moves the cursor right on its line.
;; In: HL = the cursor
;; Out: zero = set in the last column, where it stays
.proc CursorRight
    LD A,[LineLength]
    CP H
    RET Z
    INC H
    JR SetCursor
.endproc

;; Moves the cursor left, to the end of the line above after the first column.
;; In: HL = the cursor
.proc CursorBack
    CALL CursorLeft
    RET NZ
    LD A,[LineLength]
    LD H,A
    .byte $11                           ; LD DE takes the next two bytes
.endproc

;; Moves the cursor left on its line.
;; In: HL = the cursor
;; Out: zero = set in the first column, where it stays
.proc CursorLeft
    DEC H
    .byte $3E                           ; LD A takes the next byte
.endproc

;; Moves the cursor up.
;; In: HL = the cursor
;; Out: zero = set in the top row, where it stays
.proc CursorUp
    DEC L
    RET Z
    JR SetCursor
.endproc

;; Moves the cursor right, to the start of the line below after the last column.
;; In: HL = the cursor
.proc CursorForward
    CALL CursorRight
    RET NZ
    LD H,1
.endproc

;; Moves the cursor down.
;; In: HL = the cursor
;; Out: zero = set in the last row, where it stays
.proc CursorDown
    CALL GetTextLines
    CP L
    RET Z
    JR C,CursorFromBelow
    INC L
.endproc

;; Notes the cursor's place.
;; In: HL = the place
.proc SetCursor
    LD [CursorRow],HL
    RET
.endproc

;; Brings the cursor up a row when it is under the last one, where the function keys now show.
.proc CursorFromBelow
    DEC L
    XOR A
    JR SetCursor
.endproc

;; Goes to the next column of 8, with spaces.
.proc NextTab
    LD A,' '
    CALL PutCharacter
    LD A,[CursorColumn]
    DEC A
    AND $07
    JR NZ,NextTab
    RET
.endproc

;; Moves the cursor to the top left.
.proc CursorHome
    LD L,1
.endproc

;; Moves the cursor to the first column.
;; In: L = the row
.proc CarriageReturn
    LD H,1
    JR SetCursor
.endproc

;; Deletes the cursor's line: those below move up.
;; In: HL = the cursor
.proc DeleteLine
    CALL CarriageReturn

    ;; Deletes the line L.
    At:
    .if MODEL < MODEL_NMS8250
    CALL GetTextLines
    SUB L
    RET C
    JP Z,EraseLine

    ; Move the lines' ends.
    PUSH HL
    PUSH AF
    LD C,A
    LD B,0
    CALL GetLineEnd
    LD L,E
    LD H,D
    INC HL
    LDIR

    ; What is typed moves up with the lines.
    LD HL,InputStart
    DEC [HL]
    POP AF
    POP HL
    NextLine:
    PUSH AF
    INC L
    CALL ReadScreenLine
    DEC L
    CALL WriteScreenLine
    INC L
    POP AF
    DEC A
    JR NZ,NextLine
    JP EraseLine
    .else
    PUSH IX
    LD IX,Extension::DeleteLine
    JP GoToExtension
    .endif
.endproc

;; Inserts an empty line at the cursor: those below move down.
;; In: HL = the cursor
.proc InsertLine
    CALL CarriageReturn

    ;; Inserts a line at L.
    At:
    .if MODEL < MODEL_NMS8250
    CALL GetTextLines
    LD H,A
    SUB L
    RET C
    JP Z,EraseLine

    ; Move the lines' ends.
    LD L,H
    PUSH HL
    PUSH AF
    LD C,A
    LD B,0
    CALL GetLineEnd
    LD L,E
    LD H,D
    PUSH HL
    DEC HL
    LDDR
    POP HL
    LD [HL],H
    POP AF
    POP HL
    NextLine:
    PUSH AF
    DEC L
    CALL ReadScreenLine
    INC L
    CALL WriteScreenLine
    DEC L
    POP AF
    DEC A
    JR NZ,NextLine
    JR EraseLine
    .else
    PUSH IX
    LD IX,Extension::InsertLine
    JP GoToExtension
    .endif
.endproc

;; Moves the cursor back and puts a space there.
;; In: HL = the cursor
.proc DeleteCharacter
    CALL CursorBack
    RET Z
    LD C,' '
    JP WriteScreen
.endproc

;; Erases the cursor's line.
;; In: L = the row
.proc EraseLine
    LD H,1
.endproc

;; Erases from the cursor to its line's end, and ends the line there.
;; In: HL = the cursor
.proc EraseToLineEnd
    CALL EndLine
    PUSH HL
    .if MODEL < MODEL_NMS8250
    CALL FindScreenAddress
    CALL SetVramWrite
    .else
    CALL SetScreenWrite
    .endif
    POP HL
    NextCharacter:
    LD A,' '
    OUT [VdpData],A
    INC H
    LD A,[LineLength]
    CP H
    JR NC,NextCharacter
    RET
.endproc

;; Erases from the cursor to the screen's end.
;; In: HL = the cursor
.proc EraseToScreenEnd
    PUSH HL
    CALL EraseToLineEnd
    POP HL
    CALL GetTextLines
    CP L
    RET C
    RET Z
    LD H,1
    INC L
    JR EraseToScreenEnd
.endproc

;; Takes the function keys off the bottom line.
.proc HideFunctionKeys
    CALL HookHideFunctionKeys
    XOR A
    CALL SetFunctionKeysShown
    RET NC
    PUSH HL
    LD HL,[ScreenLines]
    CALL EraseLine
    POP HL
    RET
.endproc

;; Shows the function keys again if they were shown.
.proc RefreshFunctionKeys
    LD A,[FunctionKeysShown]
    AND A
    RET Z
.endproc

;; Shows the function keys' texts on the bottom line: the first five, or the others while SHIFT is down.
.proc ShowFunctionKeys
    CALL HookShowFunctionKeys
    .if MODEL < MODEL_NMS8250
    LD A,$FF
    CALL SetFunctionKeysShown
    RET NC

    ; Scroll if the cursor is on the bottom line.
    PUSH HL
    LD A,[CursorRow]
    LD HL,ScreenLines
    CP [HL]
    LD A,CHAR_LINE_FEED
    JR NZ,Half
    RST $18

    ; Choose the half.
    Half:
    LD A,[NewKeys+6]
    RRCA                                ; SHIFT, 0 if down
    LD HL,FunctionKeys
    LD A,1
    JR C,Draw
    LD HL,FunctionKeys+5*16
    XOR A
    Draw:
    LD [FunctionKeysHalf],A

    ; Make the line in LineWork, first all spaces.
    LD DE,LineWork
    PUSH DE
    LD B,$28
    LD A,' '
    NextSpace:
    LD [DE],A
    INC DE
    DJNZ NextSpace
    POP DE

    ; A key's width is a fifth of the line, less the spaces between.
    LD C,5                              ; the keys left
    LD A,[LineLength]
    SUB 4
    JR C,Write
    LD B,$FF
    Divide:
    INC B
    SUB 5
    JR NC,Divide

    ; Copy each key's text, without its control codes.
    LD A,B
    AND A
    JR Z,Write
    .byte $3E                           ; LD A takes the next byte: no space before the first key
    NextKey:
    INC DE
    PUSH BC
    LD C,0
    NextCharacter:
    LD A,[HL]
    INC HL
    INC C
    CALL ConvertCharacter
    JR NC,NextCharacter
    JR NZ,Store
    CP ' '
    JR C,Skipped
    Store:
    LD [DE],A
    Skipped:
    INC DE
    DJNZ NextCharacter
    LD A,16
    SUB C
    LD C,A
    ADD HL,BC
    POP BC
    DEC C
    JR NZ,NextKey
    Write:
    LD HL,[ScreenLines]
    CALL WriteScreenLine
    POP HL
    RET
    .else
    PUSH IX
    LD IX,Extension::ShowFunctionKeys
    JP GoToExtension
    .endif
.endproc

;; Notes whether the function keys show, and goes on as <CheckTextScreen>.
;; In: A = 255 if they do, 0 if not
.proc SetFunctionKeysShown
    LD [FunctionKeysShown],A
.endproc

;; Tells the kinds of screens apart.
;; Out: A = <ScreenMode>; carry = set for a text screen; zero = set for screen 2
;; Keeps: BC, DE, HL
.proc CheckTextScreen
    LD A,[ScreenMode]
    CP 2
    RET
.endproc

;; Copies a character's pattern from video RAM to <LineWork>.
;; In: HL = its address
;; Out: BC = 0
;; Keeps: HL
.proc ReadPattern
    PUSH HL
    LD C,8
    JR ReadScreenLine::Copy
.endproc

;; Copies a line of the screen to <LineWork>.
;; In: L = the row
;; Out: BC = 0
;; Keeps: HL
.proc ReadScreenLine
    PUSH HL
    .if MODEL < MODEL_NMS8250
    LD H,1
    CALL FindScreenAddress
    .else
    CALL FindRowAddress
    .endif
    LD A,[LineLength]
    LD C,A
    Copy:
    LD B,0
    LD DE,LineWork
    CALL CopyFromVram
    POP HL
    RET
.endproc

;; Copies a character's pattern from <LineWork> to video RAM.
;; In: HL = its address
;; Out: BC = 0
;; Keeps: HL
.proc WritePattern
    PUSH HL
    LD C,8
    JR WriteScreenLine::Copy
.endproc

;; Copies a line of the screen from <LineWork>.
;; In: L = the row
;; Out: BC = 0
;; Keeps: HL
.proc WriteScreenLine
    PUSH HL
    .if MODEL < MODEL_NMS8250
    LD H,1
    CALL FindScreenAddress
    .else
    CALL FindRowAddress
    .endif
    LD A,[LineLength]
    LD C,A
    Copy:
    LD B,0
    EX DE,HL
    LD HL,LineWork
    CALL CopyToVram
    POP HL
    RET
.endproc

;; Reads a character from the screen.
;; In: HL = its place
;; Out: A, C = the character
;; Keeps: B, HL
.proc ReadScreen
    PUSH HL
    CALL FindScreenAddress
    .if MODEL < MODEL_NMS8250
    CALL SetVramRead
    EX [SP],HL
    EX [SP],HL
    IN A,[VdpData]
    .else
    CALL ReadVram
    .endif
    LD C,A
    POP HL
    RET
.endproc

;; Writes a character on the screen.
;; In: HL = its place; C = the character
;; Out: A = the character
;; Keeps: BC, HL
.proc WriteScreen
    PUSH HL
    .if MODEL < MODEL_NMS8250
    CALL FindScreenAddress
    CALL SetVramWrite
    .else
    CALL SetScreenWrite
    .endif
    LD A,C
    OUT [VdpData],A
    POP HL
    RET
.endproc

.if MODEL >= MODEL_NMS8250
;; Finds the address of a row's first character in the name table, as <FindScreenAddress>.
;; In: L = the row, from 1
;; Out: HL = the address
.proc FindRowAddress
    LD H,1
.endproc
.endif

;; Finds a character's address in the name table. A line shorter than the screen's is in its middle.
;; In: H = the column, from 1; L = the row, from 1
;; Out: HL = the address
;; Keeps: BC
.proc FindScreenAddress
    .if MODEL < MODEL_NMS8250
    PUSH BC

    ; 32 or 40 characters to each row before.
    LD E,H
    LD H,0
    LD D,H
    DEC L
    .else
    PUSH BC

    ; 32, 40 or 80 characters to each row before.
    DEC H
    DEC L
    LD E,H
    LD H,0
    LD D,H
    .endif
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    LD C,L
    LD B,H
    ADD HL,HL
    ADD HL,HL
    .if MODEL < MODEL_NMS8250
    ADD HL,DE
    .endif
    LD A,[ScreenMode]
    AND A

    ; Add half of what the line lacks.
    LD A,[LineLength]
    JR Z,Forty
    .if MODEL < MODEL_NMS8250
    SUB $22
    JR Margin
    Forty:
    ADD HL,BC
    SUB $2A
    .else
    SBC A,$22
    JR AddColumn
    Forty:
    CP 41
    JR C,NotEighty
    ADD HL,BC
    ADD HL,HL
    SBC A,$52
    JR AddColumn
    NotEighty:
    ADD HL,BC
    SBC A,$2A
    AddColumn:
    ADD HL,DE
    .endif
    Margin:
    CPL
    AND A
    RRA
    LD E,A
    ADD HL,DE
    EX DE,HL
    LD HL,[NameTable]
    ADD HL,DE
    .if MODEL < MODEL_NMS8250
    DEC HL
    .endif
    POP BC
    RET
.endproc

;; Asks whether a line ends in its row or goes on in the next.
;; In: L = the row
;; Out: A = 0 if it goes on; zero = set if so; DE = its place in <LineEnds>
;; Keeps: BC, HL
.proc GetLineEnd
    PUSH HL
    LD DE,LineEnds-1
    LD H,0
    ADD HL,DE
    LD A,[HL]
    EX DE,HL
    POP HL
    AND A
    RET
.endproc

;; Notes that a line ends in its row.
;; In: L = the row
;; Keeps: BC, HL
.proc EndLine
    .byte $3E                           ; LD A takes the next byte, which is not 0
.endproc

;; Notes that a line goes on in the next row.
;; In: L = the row
;; Keeps: BC, HL
.proc ContinueLine
    XOR A
.endproc

;; Notes whether a line ends in its row.
;; In: L = the row; A = 0 if it goes on
;; Keeps: AF, BC, HL
.proc SetLineEnd
    PUSH AF
    CALL GetLineEnd
    POP AF
    LD [DE],A
    RET
.endproc

;; Gets the rows for text, without the function keys'.
;; Out: A = the rows
;; Keeps: BC, DE, HL
.proc GetTextLines
    LD A,[FunctionKeysShown]
    PUSH HL
    LD HL,ScreenLines
    ADD A,[HL]
    POP HL
    RET
.endproc
