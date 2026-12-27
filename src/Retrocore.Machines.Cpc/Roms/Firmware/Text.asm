; retrocore: style=strict

;; The text pack: the eight streams with their windows, printing characters, the cursor and the control codes.
;;
;; The stream that is selected has its state in the variables from <Text::CursorPosition> on, and the others in
;; <Text::StreamStates>. Columns and rows are counted from 0 over the whole screen here, while a program counts them
;; from 1 in the window: "in the window" says so below.
;;
;; A cursor that is drawn has to be taken away with <Text::UndrawCursorJump> before anything of the stream changes, and
;; drawn again with <Text::DrawCursorJump>.

.scope Text continued

;; Sets the text pack up: all streams in the whole screen with pen 1 and paper 0, and the characters of the ROM.
;; Keeps: IX, IY
;; Also: TXT_INITIALISE (SOFT968)
.proc Initialize
    CALL Reset
    XOR A
    LD [UserMatrixFirst+1],A            ; no characters of the program's own
    LD HL,0<<8|1
    CALL SetUpStream
    JP CopyToStreams
.endproc

;; Sets the indirections and the control codes to their start.
;; Keeps: IX, IY
;; Also: TXT_RESET (SOFT968)
.proc Reset
    LD HL,TextJumps
    CALL Machine::CopyJumps
    JP ResetControls
.endproc

;; The text pack's indirections, for <Machine::CopyJumps>.
TextJumps:
    .byte 15
    .word DrawCursorJump
    JP DrawCursor
    JP DrawCursor
    JP DrawCharacter
    JP RecognizeCharacter
    JP OutputNow

;; Gives all streams the state in the variables, and selects stream 0.
;; Keeps: IX, IY
.proc CopyToStreams
    LD A,STREAMS
    LD DE,StreamStates
    Next:
    LD HL,CursorPosition
    LD BC,STREAM_STATE_SIZE
    LDIR
    DEC A
    JR NZ,Next
    LD [CurrentStream],A
    RET
.endproc

;; Replaces the encoded pens and papers of all streams by the inks' numbers, before the mode changes.
;; Out: A = the stream that was selected; stream 0 is now
;; Keeps: DE, IX, IY
.proc SaveInks
    LD A,[CurrentStream]
    LD C,A
    LD B,STREAMS
    Next:
    LD A,B
    DEC A
    CALL SelectStream
    CALL UndrawCursorJump
    CALL GetPaper
    LD [Paper],A
    CALL GetPen
    LD [Pen],A
    DJNZ Next
    LD A,C
    RET
.endproc

;; Sets all streams up after the mode has changed, with the inks from <SaveInks>.
;; In: A = the stream to select then
;; Out: A = 0, the stream that was selected before; with 0 selected, the same
;; Keeps: IX, IY
.proc RestoreStreams
    LD C,A
    LD B,STREAMS
    Next:
    LD A,B
    DEC A
    CALL SelectStream
    PUSH BC
    LD HL,[Pen]                         ; H = the paper, and L = the pen
    CALL SetUpStream
    POP BC
    DJNZ Next
    LD A,C
    ; Falls into SelectStream.
.endproc

;; Selects a stream.
;; In: A = the stream, 0 to 7
;; Out: A = the stream that was selected
;; Keeps: BC, DE, IX, IY
;; Also: TXT_STR_SELECT (SOFT968)
.proc SelectStream
    AND STREAMS-1
    LD HL,CurrentStream
    CP [HL]
    RET Z
    PUSH BC
    PUSH DE
    LD C,[HL]
    LD [HL],A
    LD B,A
    LD A,C
    CALL GetStreamState
    CALL CopyState                      ; the old stream's state goes away
    LD A,B
    CALL GetStreamState
    EX DE,HL
    CALL CopyState                      ; and the new one's comes
    LD A,C
    POP DE
    POP BC
    RET
.endproc

;; Swaps the states of two streams.
;; In: B, C = the streams
;; Keeps: BC, IX, IY
;; Also: TXT_SWAP_STREAMS (SOFT968)
.proc SwapStreams
    LD A,[CurrentStream]
    PUSH AF
    LD A,C                              ; stream C's state is in the variables now
    CALL SelectStream
    LD A,B
    LD [CurrentStream],A                ; and is called stream B's
    CALL GetStreamState
    PUSH DE
    LD A,C
    CALL GetStreamState
    POP HL
    CALL CopyState                      ; stream B's old state goes to C
    POP AF
    JR SelectStream
.endproc

;; Copies a stream's state.
;; In: HL = from where; DE = to where
;; Keeps: A, BC, IX, IY
.proc CopyState
    PUSH BC
    LD BC,STREAM_STATE_SIZE
    LDIR
    POP BC
    RET
.endproc

;; Gets where a stream's state is kept.
;; In: A = the stream
;; Out: DE = the address of its state; HL = <CursorPosition>, the address of the selected stream's
;; Keeps: BC, IX, IY
.proc GetStreamState
    AND STREAMS-1
    LD E,A
    ADD A,A
.if MODEL = 464
    ADD A,A
    ADD A,A
    ADD A,A                             ; 16 times the stream
    SUB E                               ; 15 times the stream
.else
    ADD A,E
    ADD A,A
    ADD A,E
    ADD A,A                             ; 14 times the stream
.endif
    ADD A,<StreamStates
    LD E,A
    ADC A,>StreamStates
    SUB E
    LD D,A
    LD HL,CursorPosition
    RET
.endproc

;; Sets the selected stream up, in the whole screen.
;; In: H = the paper; L = the pen
;; Keeps: IX, IY
.proc SetUpStream
    EX DE,HL
.if MODEL = 464
    LD A,CURSOR_OFF|CURSOR_DISABLED     ; nothing is drawn yet
.else
    LD A,DISPLAY_OFF|CURSOR_OFF|CURSOR_DISABLED ; nothing is drawn yet
.endif
    LD [Flags],A
    LD A,D
    CALL SetPaper
    LD A,E
    CALL SetPen
    XOR A
    CALL SetGraphicCharacters           ; control codes work
    CALL SetBackground                  ; with the paper
    LD HL,0
    LD DE,$7F7F                         ; this gets cut to the screen
    CALL SetWindow
    JP EnableDisplay
.endproc

;; Moves the cursor to a column.
;; In: A = the column in the window
;; Keeps: BC, DE, IX, IY
;; Also: TXT_SET_COLUMN (SOFT968)
.proc SetColumn
    DEC A
    LD HL,WindowStart+1
    ADD A,[HL]
    LD HL,[CursorPosition]
    LD H,A
    JR MoveCursor
.endproc

;; Moves the cursor to a row.
;; In: A = the row in the window
;; Keeps: BC, DE, IX, IY
;; Also: TXT_SET_ROW (SOFT968)
.proc SetRow
    DEC A
    LD HL,WindowStart
    ADD A,[HL]
    LD HL,[CursorPosition]
    LD L,A
    JR MoveCursor
.endproc

;; Moves the cursor.
;; In: H = the column and L = the row, in the window
;; Keeps: BC, DE, IX, IY
;; Also: TXT_SET_CURSOR (SOFT968)
.proc SetCursor
    CALL ToScreen
    ; Falls into MoveCursor.
.endproc

;; Moves the cursor to a place on the screen.
;; In: H = the column; L = the row
;; Keeps: BC, DE, HL, IX, IY
.proc MoveCursor
    CALL UndrawCursorJump
    ; Falls into StoreCursor.
.endproc

;; Sets the cursor's place and draws it. It isn't on the screen before.
;; In: H = the column; L = the row
;; Keeps: BC, DE, HL, IX, IY
.proc StoreCursor
    LD [CursorPosition],HL
    JP DrawCursorJump
.endproc

;; Gets the cursor's place.
;; Out: H = the column and L = the row, in the window; A = the <RollCount>
;; Keeps: BC, DE, IX, IY
;; Also: TXT_GET_CURSOR (SOFT968)
.proc GetCursor
    LD HL,[CursorPosition]
    CALL ToWindow
    LD A,[RollCount]
    RET
.endproc

;; Turns a place in the window into one on the screen.
;; In: H = the column and L = the row, in the window
;; Out: H = the column; L = the row
;; Keeps: BC, DE, IX, IY
.proc ToScreen
    LD A,[WindowStart]
    DEC A
    ADD A,L
    LD L,A
    LD A,[WindowStart+1]
    DEC A
    ADD A,H
    LD H,A
    RET
.endproc

;; Turns a place on the screen into one in the window.
;; In: H = the column; L = the row
;; Out: H = the column and L = the row, in the window
;; Keeps: BC, DE, IX, IY
.proc ToWindow
    LD A,[WindowStart]
    SUB L
    CPL
    INC A
    INC A
    LD L,A
    LD A,[WindowStart+1]
    SUB H
    CPL
    INC A
    INC A
    LD H,A
    RET
.endproc

;; Takes the cursor off the screen, and moves it to where the next character can go.
;; Out: H = its column; L = its row
;; Keeps: IX, IY
.proc PrepareToPrint
    CALL UndrawCursorJump
    ; Falls into ForceIntoWindow.
.endproc

;; Brings the cursor into the window, which rolls if it is above or below.
;; Out: H = its column; L = its row
;; Keeps: IX, IY
.proc ForceIntoWindow
    LD HL,[CursorPosition]
    CALL ValidatePlace
    LD [CursorPosition],HL
    RET C
    PUSH HL
    LD HL,RollCount
    LD A,B                              ; 1 for down and -1 for up
    ADD A,A
    INC A
    ADD A,[HL]
    LD [HL],A
    CALL GetWindow
    LD A,[Paper]
    PUSH AF
    CALL C,Screen::SoftwareRoll         ; only a part of the screen
    POP AF
    CALL NC,Screen::HardwareRoll
    POP HL
    RET
.endproc

;; Tells where a character would go with the cursor at some place.
;; In: H = the column and L = the row, in the window
;; Out: H = the column and L = the row, in the window; carry = clear if the window would roll; then B = 0 for down and
;;   $FF for up
;; Keeps: C, DE, IX, IY
;; Also: TXT_VALIDATE (SOFT968)
.proc ValidateCursor
    CALL ToScreen
    CALL ValidatePlace
    PUSH AF
    CALL ToWindow
    POP AF
    RET
.endproc

;; Tells where a character would go with the cursor at some place of the screen.
;; In: H = the column; L = the row
;; Out: H = the column; L = the row; carry = clear if the window would roll; then B = 0 for down and $FF for up
;; Keeps: C, DE, IX, IY
.proc ValidatePlace
    LD A,[WindowEnd+1]
    CP H
    JP P,TestLeft
    LD A,[WindowStart+1]                ; to the right of the window: the start of the next row
    LD H,A
    INC L
    TestLeft:
    LD A,[WindowStart+1]
    DEC A
    CP H
    JP M,TestTop
    LD A,[WindowEnd+1]                  ; to the left of it: the end of the row before
    LD H,A
    DEC L
    TestTop:
    LD A,[WindowStart]
    DEC A
    CP L
    JP P,AboveWindow
    LD A,[WindowEnd]
    CP L
    SCF
    RET P
    LD L,A
    LD B,$FF                            ; below the window
    OR A
    RET
    AboveWindow:
    INC A
    LD L,A
    LD B,0
    OR A
    RET
.endproc

;; Sets the window, and moves the cursor to its top left corner.
;; In: H, D = the left and right columns, from 0 and in any order; L, E = the top and bottom rows
;; Keeps: IX, IY
;; Also: TXT_WIN_ENABLE (SOFT968)
.proc SetWindow
    CALL Screen::GetCharacterLimits
    LD A,H
    CALL LimitColumn
    LD H,A
    LD A,D
    CALL LimitColumn
    LD D,A
    CP H
    JR NC,ColumnsInOrder
    LD D,H
    LD H,A
    ColumnsInOrder:
    LD A,L
    CALL LimitRow
    LD L,A
    LD A,E
    CALL LimitRow
    LD E,A
    CP L
    JR NC,RowsInOrder
    LD E,L
    LD L,A
    RowsInOrder:
    LD [WindowStart],HL
    LD [WindowEnd],DE

    ; <PartialWindow> is 0 only if the window has all of the screen.
    LD A,H
    OR L
    JR NZ,StorePartial
    LD A,D
    XOR B
    JR NZ,StorePartial
    LD A,E
    XOR C
    StorePartial:
    LD [PartialWindow],A
    JP MoveCursor
.endproc

;; Cuts a column to the screen.
;; In: A = the column, below 0 if bit 7 is set; B = the last column
;; Out: A = the column
;; Keeps: BC, DE, HL, IX, IY
.proc LimitColumn
    OR A
    JP P,TestEnd
    XOR A
    TestEnd:
    CP B
    RET C
    LD A,B
    RET
.endproc

;; Cuts a row to the screen.
;; In: A = the row, below 0 if bit 7 is set; C = the last row
;; Out: A = the row
;; Keeps: BC, DE, HL, IX, IY
.proc LimitRow
    OR A
    JP P,TestEnd
    XOR A
    TestEnd:
    CP C
    RET C
    LD A,C
    RET
.endproc

;; Gets the window.
;; Out: H = the left column; L = the top row; D = the right column; E = the bottom row; carry = set if it isn't the
;;   whole screen
;; Keeps: BC, IX, IY
;; Also: TXT_GET_WINDOW (SOFT968)
.proc GetWindow
    LD HL,[WindowStart]
    LD DE,[WindowEnd]
    LD A,[PartialWindow]
    ADD A,$FF
    RET
.endproc

;; Draws the cursor, or takes it away, if it is on. This is what <DrawCursorJump> and <UndrawCursorJump> have at the
;; start.
;; Keeps: BC, DE, HL, IX, IY
.proc DrawCursor
    LD A,[Flags]
.if MODEL = 464
    OR A
.else
    AND CURSOR_OFF|CURSOR_DISABLED
.endif
    RET NZ
    ; Falls into PlaceCursor.
.endproc

;; Swaps the pen and the paper of the character under the cursor, whether the cursor is on or not. This draws a cursor
;; and takes it away.
;; Keeps: BC, DE, HL, IX, IY
;; Also: TXT_PLACE_CURSOR (SOFT968), TXT_REMOVE_CURSOR (SOFT968)
.proc PlaceCursor
    PUSH BC
    PUSH DE
    PUSH HL
    CALL ForceIntoWindow
    LD BC,[Pen]                         ; B = the paper, and C = the pen
    CALL Screen::InvertCharacter
    POP HL
    POP DE
    POP BC
    RET
.endproc

;; Turns the cursor on, for the system. It is drawn if the program hasn't disabled it.
;; Keeps: A, F, BC, DE, HL, IX, IY
;; Also: TXT_CUR_ON (SOFT968)
.proc TurnCursorOn
    PUSH AF
    LD A,<~CURSOR_OFF
    CALL ClearFlags
    POP AF
    RET
.endproc

;; Turns the cursor off, for the system.
;; Keeps: A, F, BC, DE, HL, IX, IY
;; Also: TXT_CUR_OFF (SOFT968)
.proc TurnCursorOff
    PUSH AF
    LD A,CURSOR_OFF
    CALL SetFlags
    POP AF
    RET
.endproc

;; Enables the cursor, for the program. It is drawn if the system hasn't turned it off.
;; Keeps: BC, DE, HL, IX, IY
;; Also: TXT_CUR_ENABLE (SOFT968)
.proc EnableCursor
    LD A,<~CURSOR_DISABLED
    ; Falls into ClearFlags.
.endproc

;; Clears bits of <Flags>, and draws the cursor if it is on now.
;; In: A = the bits to keep
;; Keeps: BC, DE, HL, IX, IY
.proc ClearFlags
    PUSH AF
    CALL UndrawCursorJump
    POP AF
    PUSH HL
    LD HL,Flags
    AND [HL]
    LD [HL],A
    POP HL
    JP DrawCursorJump
.endproc

;; Disables the cursor, for the program.
;; Keeps: BC, DE, HL, IX, IY
;; Also: TXT_CUR_DISABLE (SOFT968)
.proc DisableCursor
    LD A,CURSOR_DISABLED
    ; Falls into SetFlags.
.endproc

;; Takes the cursor away, and sets bits of <Flags>.
;; In: A = the bits
;; Keeps: BC, DE, HL, IX, IY
.proc SetFlags
    PUSH AF
    CALL UndrawCursorJump
    POP AF
    PUSH HL
    LD HL,Flags
    OR [HL]
    LD [HL],A
    POP HL
    RET
.endproc

;; Sets the ink that characters are printed with.
;; In: A = the ink
;; Keeps: BC, DE, IX, IY
;; Also: TXT_SET_PEN (SOFT968)
.proc SetPen
    LD HL,Pen
    JR StoreInk
.endproc

;; Sets the ink that is behind the characters.
;; In: A = the ink
;; Keeps: BC, DE, IX, IY
;; Also: TXT_SET_PAPER (SOFT968)
.proc SetPaper
    LD HL,Paper
    ; Falls into StoreInk.
.endproc

;; Encodes an ink for the pen or the paper.
;; In: A = the ink; HL = <Pen> or <Paper>
;; Keeps: BC, DE, HL, IX, IY
.proc StoreInk
    PUSH AF
    CALL UndrawCursorJump
    POP AF
    CALL Screen::EncodeInk
    LD [HL],A
    ; Falls into RedrawCursor.
.endproc

;; Draws the cursor if it is on.
;; Keeps: BC, DE, HL, IX, IY
.proc RedrawCursor
    JP DrawCursorJump
.endproc

;; Gets the ink that characters are printed with.
;; Out: A = the ink
;; Keeps: BC, DE, HL, IX, IY
;; Also: TXT_GET_PEN (SOFT968)
.proc GetPen
    LD A,[Pen]
    JP Screen::DecodeInk
.endproc

;; Gets the ink that is behind the characters.
;; Out: A = the ink
;; Keeps: BC, DE, HL, IX, IY
;; Also: TXT_GET_PAPER (SOFT968)
.proc GetPaper
    LD A,[Paper]
    JP Screen::DecodeInk
.endproc

;; Swaps the pen and the paper.
;; Keeps: BC, DE, IX, IY
;; Also: TXT_INVERSE (SOFT968)
.proc SwapInks
.if MODEL != 464
    CALL UndrawCursorJump
.endif
    LD HL,[Pen]                         ; L = the pen, and H = the paper
    LD A,H
    LD H,L
    LD L,A
    LD [Pen],HL
.if MODEL = 464
    RET
.else
    JR RedrawCursor
.endif
.endproc

;; Gets the address of a character's matrix.
;; In: A = the character
;; Out: HL = the address of its 8 bytes; carry = set if they are in the program's own table, and clear if in the ROM
;; Keeps: BC, DE, IX, IY
;; Also: TXT_GET_MATRIX (SOFT968)
.proc GetMatrix
    PUSH DE
    LD E,A
    CALL GetMatrixTable
    JR NC,InRom
    LD D,A                              ; D = the first one of the program's characters
    LD A,E
    SUB D
    CCF
    JR NC,InRom
    LD E,A
    JR GetAddress
    InRom:
    LD HL,Font::Characters
    GetAddress:
    PUSH AF
    LD D,0
    EX DE,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,DE
    POP AF
    POP DE
    RET
.endproc

;; Changes the matrix of a character in the program's own table.
;; In: A = the character; HL = the new 8 bytes
;; Out: carry = set if the character is in the table
;; Keeps: IX, IY
;; Also: TXT_SET_MATRIX (SOFT968)
.proc SetMatrix
    EX DE,HL
    CALL GetMatrix
    RET NC
    EX DE,HL
    ; Falls into CopyMatrix.
.endproc

;; Copies a matrix.
;; In: HL = from where; DE = to where
;; Keeps: A, IX, IY
.proc CopyMatrix
    LD BC,CHARACTER_LINES
    LDIR
    RET
.endproc

;; Gives the program's own table of matrices a new place, and copies the present matrices there.
;; In: DE = the first character in it, or 256 or more for no table; HL = the table's address
;; Out: A = the old table's first character; HL = its address; carry = clear if there wasn't one
;; Keeps: B, IX, IY
;; Also: TXT_SET_M_TABLE (SOFT968)
.proc SetMatrixTable
    PUSH HL
    LD A,D
    OR A
    LD D,0
    JR NZ,Store                         ; D is now 0 for no table, and otherwise $FF
    DEC D
    PUSH DE
    LD C,E
    EX DE,HL
    Next:
    LD A,C
    CALL GetMatrix
    LD A,H                              ; is it the same place? Then so are the rest
    XOR D
    JR NZ,Copy
    LD A,L
    XOR E
    JR Z,Copied
    Copy:
    PUSH BC
    CALL CopyMatrix
    POP BC
    INC C
    JR NZ,Next
    Copied:
    POP DE
    Store:
    CALL GetMatrixTable
    LD [UserMatrixFirst],DE
    POP DE
    LD [UserMatrixTable],DE
    RET
.endproc

;; Gets the program's own table of matrices.
;; Out: A = the first character in it; HL = its address; carry = clear if there is none
;; Keeps: BC, DE, IX, IY
;; Also: TXT_GET_M_TABLE (SOFT968)
.proc GetMatrixTable
    LD HL,[UserMatrixFirst]
    LD A,H                              ; H is $FF if there is one
    RRCA
    LD A,L
    LD HL,[UserMatrixTable]
    RET
.endproc

;; Prints a character at the cursor. Control codes are printed as characters too.
;; In: A = the character
;; Keeps: IX, IY
;; Also: TXT_WR_CHAR (SOFT968)
.proc WriteCharacter
    LD B,A
.if MODEL = 464
    LD A,[DisplayOn]
    OR A
    RET Z
.else
    LD A,[Flags]
    RLCA                                ; the display is off
    RET C
.endif
    PUSH BC
    CALL PrepareToPrint
    INC H
    LD [CursorPosition],HL
    DEC H
    POP AF
    CALL WriteCharacterJump
    JP DrawCursorJump
.endproc

;; Puts a character on the screen. This is what <WriteCharacterJump> has at the start.
;; In: A = the character; H = the column; L = the row
;; Keeps: IX, IY
.proc DrawCharacter
    PUSH HL
    CALL GetMatrix
    LD DE,PixelBuffer
    PUSH DE
    CALL Screen::ExpandCharacter
    POP DE
    POP HL
    CALL Screen::GetCharacterPosition
    LD C,CHARACTER_LINES
    NextRow:
    PUSH BC
    PUSH HL
    NextOne:
    PUSH BC
    PUSH DE
    EX DE,HL
    LD C,[HL]                           ; C = the byte's pixels that are the character's
    CALL DrawByte
    CALL Screen::NextByte
    POP DE
    INC DE
    POP BC
    DJNZ NextOne
    POP HL
    CALL Screen::NextLine
    POP BC
    DEC C
    JR NZ,NextRow
    RET
.endproc

;; Puts a byte of a character on the screen, as the background's mode has it.
;; In: C = the mask of the character's pixels; DE = the address on the screen
;; Out: HL = the address on the screen
;; Keeps: IX, IY
.proc DrawByte
    LD HL,[BackgroundRoutine]
    JP [HL]
.endproc

;; Sets if the paper is drawn behind the characters.
;; In: A = 0 to draw it, another number to leave what is there
;; Keeps: BC, DE, IX, IY
;; Also: TXT_SET_BACK (SOFT968)
.proc SetBackground
    LD HL,DrawOpaque
    OR A
    JR Z,Store
    LD HL,DrawTransparent
    Store:
    LD [BackgroundRoutine],HL
    RET
.endproc

;; Tells if the paper is drawn behind the characters.
;; Out: A = 0 if it is, another number if not
;; Keeps: BC, IX, IY
;; Also: TXT_GET_BACK (SOFT968)
.proc GetBackground
    LD HL,[BackgroundRoutine]
    LD DE,-DrawOpaque & $FFFF
    ADD HL,DE
    LD A,H
    OR L
    RET
.endproc

;; Puts a byte of a character on the screen with the paper.
;; In: C = the mask of the character's pixels; DE = the address on the screen
;; Out: HL = the address on the screen
;; Keeps: IX, IY
.proc DrawOpaque
    LD HL,[Pen]                         ; H = the paper, and L = the pen
    LD A,C
    CPL
    AND H
    LD B,A
    LD A,C
    AND L
    OR B
    LD C,$FF
    JR PutByte
.endproc

;; Puts a byte of a character on the screen, and leaves the pixels around it.
;; In: C = the mask of the character's pixels; DE = the address on the screen
;; Out: HL = the address on the screen
;; Keeps: C, IX, IY
.proc DrawTransparent
    LD A,[Pen]
    ; Falls into PutByte.
.endproc

;; Puts a byte on the screen, whatever the write mode is.
;; In: A = the byte; C = the mask of its pixels to change; DE = the address
;; Out: HL = the address
;; Keeps: C, IX, IY
.proc PutByte
    LD B,A
    EX DE,HL
    JP Screen::FillPixels
.endproc

;; Sets if characters go to the graphics cursor.
;; In: A = 0 for no, another number for yes; then control codes are drawn there as characters too
;; Keeps: A, F, BC, DE, HL, IX, IY
;; Also: TXT_SET_GRAPHIC (SOFT968)
.proc SetGraphicCharacters
    LD [GraphicCharacters],A
    RET
.endproc

;; Reads the character at the cursor from the screen.
;; Out: carry = set if it is one, and A = the character; otherwise A = 0
;; Keeps: BC, DE, HL, IX, IY
;; Also: TXT_RD_CHAR (SOFT968)
.proc ReadCharacter
    PUSH HL
    PUSH DE
    PUSH BC
.if MODEL = 464
    CALL UndrawCursorJump
    LD HL,[CursorPosition]
.else
    CALL PrepareToPrint
.endif
    CALL ReadCharacterJump
    PUSH AF
    CALL DrawCursorJump
    POP AF
    POP BC
    POP DE
    POP HL
    RET
.endproc

.if MODEL = 464

;; Finds which character is at a place on the screen. This is what <ReadCharacterJump> has at the start.
;;
;; First it takes the pixels in the pen's ink as the character's, and then all that are not in the paper's.
;; In: H = the column; L = the row
;; Out: carry = set if it is one, and A = the character; otherwise A = 0
;; Keeps: IX, IY
.proc RecognizeCharacter
    LD A,[Pen]
    LD DE,PixelBuffer
    PUSH HL
    PUSH DE
    CALL Screen::CompressCharacter
    CALL FindMatrix
    POP DE
    POP HL
    JR NC,WithPaper
    RET NZ                              ; a space may be a character in another ink, so look again
    WithPaper:
    LD A,[Paper]
    PUSH DE
    CALL Screen::CompressCharacter
    POP DE
    LD B,CHARACTER_LINES
    Next:
    LD A,[DE]
    CPL
    LD [DE],A
    INC DE
    DJNZ Next
    ; Falls into FindMatrix.
.endproc

.else

;; Finds which character is at a place on the screen. This is what <ReadCharacterJump> has at the start.
;;
;; First it takes every pixel that isn't in the paper's ink as the character's, and then only those in the pen's.
;; In: H = the column; L = the row
;; Out: carry = set if it is one, and A = the character; otherwise A = 0
;; Keeps: IX, IY
.proc RecognizeCharacter
    LD A,[Paper]
    LD DE,PixelBuffer
    PUSH HL
    PUSH DE
    CALL Screen::CompressCharacter
    POP DE
    PUSH DE
    LD B,CHARACTER_LINES
    Next:
    LD A,[DE]
    CPL
    LD [DE],A
    INC DE
    DJNZ Next
    CALL FindMatrix
    POP DE
    POP HL
    JR NC,WithPen
    ; found, and not the solid block, which can also be a character with a paper that has changed
    RET NZ
    WithPen:
    LD A,[Pen]
    CALL Screen::CompressCharacter
    ; Falls into FindMatrix.
.endproc

.endif

.if MODEL = 464

;; Finds the character that has the matrix in <PixelBuffer>.
;; Out: carry = set if there is one, and A = the character, with zero = set if it is a space; otherwise A = 0
;; Keeps: IX, IY
.proc FindMatrix
    LD C,0
    NextCharacter:
    LD A,C
    CALL GetMatrix
    LD DE,PixelBuffer
    LD B,CHARACTER_LINES
    NextLine:
    LD A,[DE]
    CP [HL]
    JR NZ,Different
    INC HL
    INC DE
    DJNZ NextLine
    LD A,C
    CP ' '
    SCF
    RET
    Different:
    INC C
    JR NZ,NextCharacter
    XOR A
    RET
.endproc

.else

;; Finds the character that has the matrix in <PixelBuffer>.
;; Out: carry = set if there is one, and A = the character, with zero = set if it is <SOLID_BLOCK>; otherwise A = 0
;; Keeps: IX, IY
.proc FindMatrix
    LD C,0
    NextCharacter:
    LD A,C
    CALL GetMatrix
    LD DE,PixelBuffer
    LD B,CHARACTER_LINES
    NextLine:
    LD A,[DE]
    CP [HL]
    JR NZ,Different
    INC HL
    INC DE
    DJNZ NextLine
    LD A,C
    CP SOLID_BLOCK
    SCF
    RET
    Different:
    INC C
    JR NZ,NextCharacter
    XOR A
    RET
.endproc

.endif

;; Prints a character or obeys a control code, by <OutputJump>.
;; In: A = the character or code
;; Keeps: A, F, BC, DE, HL, IX, IY
;; Also: TXT_OUTPUT (SOFT968)
.proc Output
    PUSH AF
    PUSH BC
    PUSH DE
    PUSH HL
    CALL OutputJump
    POP HL
    POP DE
    POP BC
    POP AF
    RET
.endproc

;; Prints a character or obeys a control code. This is what <OutputJump> has at the start.
;;
;; A code with parameters, and these, wait in <ControlBuffer> until the last one is there. The code's routine gets the
;; buffer's address in HL and the last parameter in A and C.
;; In: A = the character or code
;; Keeps: IX, IY
.proc OutputNow
    LD C,A
    LD A,[GraphicCharacters]
    OR A
    LD A,C
    JP NZ,Graphics::WriteCharacter
    LD HL,ControlCount
    LD B,[HL]
    LD A,B
    CP CONTROL_BUFFER_SIZE
    JR NC,Done                          ; the buffer is full: the code is dropped
    OR A
    JR NZ,Store
    LD A,C
    CP ' '
    JP NC,WriteCharacter
    Store:
    INC B
    LD [HL],B
    LD E,B
    LD D,0
    ADD HL,DE
    LD [HL],C
    LD A,[ControlBuffer]                ; the code
    LD E,A
    LD HL,Controls
    ADD HL,DE
    ADD HL,DE
    ADD HL,DE
    LD A,[HL]                           ; the number of parameters
.if MODEL = 464
    CP B
    RET NC                              ; some are still to come
.else
    AND CONTROL_PARAMETERS
    CP B
    RET NC                              ; some are still to come
    LD A,[Flags]
    AND [HL]
    RLCA                                ; the display is off, and the code needs it
    JR C,Done
.endif
    INC HL                              ; DE = the routine
    LD E,[HL]
    INC HL
    LD D,[HL]
    LD HL,ControlBuffer
    LD A,C
    CALL Kernel::JumpDe
    Done:
    XOR A
    LD [ControlCount],A
    RET
.endproc

.if MODEL = 464

;; Turns the stream's display off: characters are not printed. The cursor is disabled too.
;; Keeps: BC, DE, HL, IX, IY
;; Also: TXT_VDU_DISABLE (SOFT968)
.proc DisableDisplay
    CALL DisableCursor
    XOR A
    JR StoreDisplay
.endproc

.else

;; Turns the stream's display off: characters are not printed, and the control codes with <NEEDS_DISPLAY> do nothing.
;; The cursor is disabled too.
;; Keeps: BC, DE, HL, IX, IY
;; Also: TXT_VDU_DISABLE (SOFT968)
.proc DisableDisplay
    LD A,DISPLAY_OFF|CURSOR_DISABLED
    CALL SetFlags
    JR OutputNow::Done
.endproc

.endif

.if MODEL = 464

;; Turns the stream's display on, and enables the cursor.
;; Keeps: BC, DE, HL, IX, IY
;; Also: TXT_VDU_ENABLE (SOFT968)
.proc EnableDisplay
    CALL EnableCursor
    LD A,$FF
    ; Falls into StoreDisplay.
.endproc

.else

;; Turns the stream's display on, and enables the cursor.
;; Keeps: BC, DE, HL, IX, IY
;; Also: TXT_VDU_ENABLE (SOFT968)
.proc EnableDisplay
    LD A,<~(DISPLAY_OFF|CURSOR_DISABLED)
    CALL ClearFlags
    JR OutputNow::Done
.endproc

.endif

.if MODEL = 464

;; Sets if the stream's display is on, and drops the control code that waits.
;; In: A = 0 for off, another number for on
;; Keeps: BC, DE, HL, IX, IY
.proc StoreDisplay
    LD [DisplayOn],A
    JR OutputNow::Done
.endproc

.endif

.if MODEL != 464

;; Gets the state of the stream's cursor and display.
;; Out: A = the <Flags>
;; Keeps: F, BC, DE, HL, IX, IY
;; Also: TXT_ASK_STATE (SOFT968)
.proc GetFlags
    LD A,[Flags]
    RET
.endproc

.endif

;; Sets the control codes to their start, and drops the one that waits.
;; Keeps: IX, IY
.proc ResetControls
    XOR A
    LD [ControlCount],A
    LD HL,FirstControls
    LD DE,Controls
    LD BC,CONTROL_CODES*3
    LDIR
    RET
.endproc

.if MODEL = 464

;; What the 32 control codes do at the start: the number of parameters, and the routine.
FirstControls:
    .byte 0                             ; $00: nothing
    .word RingBell::Done
    .byte 1                             ; $01: prints the parameter as a character
    .word WriteCharacter
    .byte 0                             ; $02: disables the cursor
    .word DisableCursor
    .byte 0                             ; $03: enables the cursor
    .word EnableCursor
    .byte 1                             ; $04: the mode
    .word Screen::SetMode
    .byte 1                             ; $05: the parameter at the graphics cursor
    .word Graphics::WriteCharacter
    .byte 0                             ; $06: the display is on
    .word EnableDisplay
    .byte 0                             ; $07: the bell
    .word RingBell
    .byte 0                             ; $08: left
    .word CursorLeft
    .byte 0                             ; $09: right
    .word CursorRight
    .byte 0                             ; $0A: down
    .word CursorDown
    .byte 0                             ; $0B: up
    .word CursorUp
    .byte 0                             ; $0C: clears the window
    .word ClearWindow
    .byte 0                             ; $0D: the start of the row
    .word CarriageReturn
    .byte 1                             ; $0E: the paper
    .word SetPaper
    .byte 1                             ; $0F: the pen
    .word SetPen
    .byte 0                             ; $10: clears the character
    .word ClearCharacter
    .byte 0                             ; $11: clears the row to the cursor
    .word ClearFromRowStart
    .byte 0                             ; $12: clears the row from the cursor
    .word ClearToRowEnd
    .byte 0                             ; $13: clears the window to the cursor
    .word ClearFromStart
    .byte 0                             ; $14: clears the window from the cursor
    .word ClearToEnd
    .byte 0                             ; $15: the display is off
    .word DisableDisplay
    .byte 1                             ; $16: the paper behind the characters
    .word ControlBackground
    .byte 1                             ; $17: the graphics write mode
    .word Screen::SetAccess
    .byte 0                             ; $18: swaps the pen and the paper
    .word SwapInks
    .byte 9                             ; $19: a matrix
    .word ControlMatrix
    .byte 4                             ; $1A: the window
    .word ControlWindow
    .byte 0                             ; $1B: nothing, for the program to set
    .word RingBell::Done
    .byte 3                             ; $1C: the colors of an ink
    .word ControlInk
    .byte 2                             ; $1D: the colors of the border
    .word ControlBorder
    .byte 0                             ; $1E: the top left corner
    .word CursorHome
    .byte 2                             ; $1F: the cursor
    .word Locate

.else

;; What the 32 control codes do at the start: the number of parameters, with <NEEDS_DISPLAY> for a code that does
;; nothing while the display is off, and the routine.
FirstControls:
    .byte NEEDS_DISPLAY|0               ; $00: brings the cursor into the window
    .word Settle
    .byte NEEDS_DISPLAY|1               ; $01: prints the parameter as a character
    .word WriteCharacter
    .byte NEEDS_DISPLAY|0               ; $02: disables the cursor
    .word DisableCursor
    .byte NEEDS_DISPLAY|0               ; $03: enables the cursor
    .word EnableCursor
    .byte NEEDS_DISPLAY|1               ; $04: the mode
    .word Screen::SetMode
    .byte NEEDS_DISPLAY|1               ; $05: the parameter at the graphics cursor
    .word Graphics::WriteCharacter
    .byte 0                             ; $06: the display is on
    .word EnableDisplay
    .byte NEEDS_DISPLAY|0               ; $07: the bell
    .word RingBell
    .byte NEEDS_DISPLAY|0               ; $08: left
    .word CursorLeft
    .byte NEEDS_DISPLAY|0               ; $09: right
    .word CursorRight
    .byte NEEDS_DISPLAY|0               ; $0A: down
    .word CursorDown
    .byte NEEDS_DISPLAY|0               ; $0B: up
    .word CursorUp
    .byte NEEDS_DISPLAY|0               ; $0C: clears the window
    .word ClearWindow
    .byte NEEDS_DISPLAY|0               ; $0D: the start of the row
    .word CarriageReturn
    .byte NEEDS_DISPLAY|1               ; $0E: the paper
    .word SetPaper
    .byte NEEDS_DISPLAY|1               ; $0F: the pen
    .word SetPen
    .byte NEEDS_DISPLAY|0               ; $10: clears the character
    .word ClearCharacter
    .byte NEEDS_DISPLAY|0               ; $11: clears the row to the cursor
    .word ClearFromRowStart
    .byte NEEDS_DISPLAY|0               ; $12: clears the row from the cursor
    .word ClearToRowEnd
    .byte NEEDS_DISPLAY|0               ; $13: clears the window to the cursor
    .word ClearFromStart
    .byte NEEDS_DISPLAY|0               ; $14: clears the window from the cursor
    .word ClearToEnd
    .byte NEEDS_DISPLAY|0               ; $15: the display is off
    .word DisableDisplay
    .byte NEEDS_DISPLAY|1               ; $16: the paper behind the characters
    .word ControlBackground
    .byte NEEDS_DISPLAY|1               ; $17: the graphics write mode
    .word Screen::SetAccess
    .byte NEEDS_DISPLAY|0               ; $18: swaps the pen and the paper
    .word SwapInks
    .byte NEEDS_DISPLAY|9               ; $19: a matrix
    .word ControlMatrix
    .byte NEEDS_DISPLAY|4               ; $1A: the window
    .word ControlWindow
    .byte 0                             ; $1B: nothing, for the program to set
    .word RingBell::Done
    .byte NEEDS_DISPLAY|3               ; $1C: the colors of an ink
    .word ControlInk
    .byte NEEDS_DISPLAY|2               ; $1D: the colors of the border
    .word ControlBorder
    .byte NEEDS_DISPLAY|0               ; $1E: the top left corner
    .word CursorHome
    .byte NEEDS_DISPLAY|2               ; $1F: the cursor
    .word Locate

.endif

;; Gets the table of the control codes, for a program to change.
;; Out: HL = <Controls>
;; Keeps: A, F, BC, DE, IX, IY
;; Also: TXT_GET_CONTROLS (SOFT968)
.proc GetControls
    LD HL,Controls
    RET
.endproc

;; The sound block of <RingBell>: 694 Hz for a fifth of a second, on all three channels, at once.
BellSound:
    .byte $87, 0, 0
    .word 90
    .byte 0, 11
    .word 20

;; Control code 7: rings the bell.
;; Keeps: IX, IY
.proc RingBell
    PUSH IX
    LD HL,BellSound
    CALL Sound::QueueSound
    POP IX
    Done:
    RET
.endproc

;; Control code $16: sets if the paper is drawn behind the characters.
;; In: A = the parameter, of which bit 0 is 0 to draw it
;; Keeps: BC, DE, IX, IY
.proc ControlBackground
    RRCA
    SBC A,A
    JP SetBackground
.endproc

;; Control code $1C: sets the colors of an ink.
;; In: HL = <ControlBuffer>
;; Keeps: IX, IY
.proc ControlInk
    INC HL
    LD A,[HL]
    INC HL
    LD B,[HL]
    INC HL
    LD C,[HL]
    JP Screen::SetInk
.endproc

;; Control code $1D: sets the colors of the border.
;; In: HL = <ControlBuffer>
;; Keeps: IX, IY
.proc ControlBorder
    INC HL
    LD B,[HL]
    INC HL
    LD C,[HL]
    JP Screen::SetBorder
.endproc

;; Control code $1A: sets the window. The parameters are the left and right columns, and the top and bottom rows.
;; In: HL = <ControlBuffer>
;; Keeps: IX, IY
.proc ControlWindow
    INC HL
    LD D,[HL]
    INC HL
    LD A,[HL]
    INC HL
    LD E,[HL]
    INC HL
    LD L,[HL]
    LD H,A
    JP SetWindow
.endproc

;; Control code $19: changes the matrix of a character.
;; In: HL = <ControlBuffer>
;; Keeps: IX, IY
.proc ControlMatrix
    INC HL
    LD A,[HL]
    INC HL
    JP SetMatrix
.endproc

.if MODEL != 464

;; Control code 0: brings the cursor into the window, which rolls if it is above or below.
;; Keeps: IX, IY
.proc Settle
    CALL PrepareToPrint
    JP DrawCursorJump
.endproc

.endif

;; Control code 8: moves the cursor to the left.
;; Keeps: IX, IY
.proc CursorLeft
    LD DE,$FF00
    JR StepCursor
.endproc

;; Control code 9: moves the cursor to the right.
;; Keeps: IX, IY
.proc CursorRight
    LD DE,1<<8
    JR StepCursor
.endproc

;; Control code $0A: moves the cursor down.
;; Keeps: IX, IY
.proc CursorDown
    LD DE,1
    JR StepCursor
.endproc

;; Control code $0B: moves the cursor up.
;; Keeps: IX, IY
.proc CursorUp
    LD DE,$00FF
    ; Falls into StepCursor.
.endproc

;; Brings the cursor into the window, and then moves it.
;; In: D = what is added to the column; E = what is added to the row
;; Keeps: DE, IX, IY
.proc StepCursor
    PUSH DE
    CALL PrepareToPrint
    POP DE
    LD A,L
    ADD A,E
    LD L,A
    LD A,H
    ADD A,D
    ; Falls into PutCursor.
.endproc

;; Moves the cursor, which isn't on the screen, to a column and a row, and draws it.
;; In: A = the column; L = the row
;; Keeps: BC, DE, L, IX, IY
.proc PutCursor
    LD H,A
    JP StoreCursor
.endproc

;; Control code $1E: moves the cursor to the window's top left corner.
;; Keeps: BC, DE, IX, IY
.proc CursorHome
    LD HL,[WindowStart]
    JP MoveCursor
.endproc

;; Control code $0D: moves the cursor to the start of its row.
;; Keeps: IX, IY
.proc CarriageReturn
    CALL PrepareToPrint
    LD A,[WindowStart+1]
    JR PutCursor
.endproc

;; Control code $1F: moves the cursor to a column and row of the window.
;; In: HL = <ControlBuffer>
;; Keeps: BC, IX, IY
.proc Locate
    INC HL
    LD D,[HL]
    INC HL
    LD E,[HL]
    EX DE,HL
    JP SetCursor
.endproc

;; Fills the window with the paper, and moves the cursor to its top left corner.
;; Keeps: IX, IY
;; Also: TXT_CLEAR_WINDOW (SOFT968)
.proc ClearWindow
    CALL UndrawCursorJump
    LD HL,[WindowStart]
    LD [CursorPosition],HL
    LD DE,[WindowEnd]
    JR ClearAndDrawCursor
.endproc

;; Control code $10: fills the character at the cursor with the paper.
;; Keeps: IX, IY
.proc ClearCharacter
    CALL PrepareToPrint
    LD D,H
    LD E,L
    JR ClearAndDrawCursor
.endproc

;; Control code $14: fills the window with the paper from the cursor on.
;; Keeps: IX, IY
.proc ClearToEnd
    CALL ClearToRowEnd                  ; the cursor's row, and then those below it
    LD HL,[WindowStart]
    LD DE,[WindowEnd]
    LD A,[CursorPosition]
    LD L,A
    INC L
    CP E
.if MODEL = 464
    LD A,[Paper]
    CALL C,Screen::FillBox
    RET
.else
    RET NC
    JR FillWithPaper
.endif
.endproc

;; Control code $13: fills the window with the paper from its start to the cursor.
;;
;; With the cursor in the screen's top row there are no rows above it, but a box with the last row -1 has 256 lines:
;; the window's columns are filled over the whole screen.
;; Keeps: IX, IY
.proc ClearFromStart
    CALL ClearFromRowStart              ; the cursor's row, and then those above it
    LD HL,[WindowStart]
    LD A,[WindowEnd+1]
    LD D,A
    LD A,[CursorPosition]
    DEC A
    LD E,A
    CP L
.if MODEL != 464
    RET C
.endif
    ; Falls into FillWithPaper.
.endproc

.if MODEL = 464

;; Fills a box with the paper.
;; In: H = the left column; D = the right column; L = the top row; E = the bottom row; carry = set to fill nothing
;; Keeps: IX, IY
.proc FillWithPaper
    LD A,[Paper]
    CALL NC,Screen::FillBox
    RET
.endproc

.else

;; Fills a box with the paper.
;; In: H = the left column; D = the right column; L = the top row; E = the bottom row
;; Keeps: IX, IY
.proc FillWithPaper
    LD A,[Paper]
    JP Screen::FillBox
.endproc

.endif

;; Control code $12: fills the cursor's row with the paper from the cursor on.
;; Keeps: IX, IY
.proc ClearToRowEnd
    CALL PrepareToPrint
    LD E,L
    LD A,[WindowEnd+1]
    LD D,A
    JR ClearAndDrawCursor
.endproc

;; Control code $11: fills the cursor's row with the paper up to the cursor.
;; Keeps: IX, IY
.proc ClearFromRowStart
    CALL PrepareToPrint
    EX DE,HL
    LD L,E
    LD A,[WindowStart+1]
    LD H,A
    ; Falls into ClearAndDrawCursor.
.endproc

.if MODEL = 464

;; Fills a box with the paper, and draws the cursor.
;; In: H = the left column; D = the right column; L = the top row; E = the bottom row
;; Keeps: IX, IY
.proc ClearAndDrawCursor
    LD A,[Paper]
    CALL Screen::FillBox
    CALL DrawCursorJump
    RET
.endproc

.else

;; Fills a box with the paper, and draws the cursor.
;; In: H = the left column; D = the right column; L = the top row; E = the bottom row
;; Keeps: IX, IY
.proc ClearAndDrawCursor
    CALL FillWithPaper
    JP DrawCursorJump
.endproc

.endif

.if MODEL = 464

    .res 15, $C7                        ; not used

.endif

.endscope
