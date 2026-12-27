; retrocore: style=strict

;; The streams, and what goes to one of them: windows, inks and characters. Streams 0 to 7 are the text pack's windows,
;; 8 is the printer and 9 is the file. The keys and ESC are here too.

.scope Streams continued

;; Selects stream 0 for input and output.
;; Keeps: BC, DE, HL, IX, IY
.proc SelectScreen
    XOR A
.if MODEL = 464
    CALL SelectOutput::WithStreamInA
.else
    CALL SelectInput
.endif
    XOR A
    ; Falls into SelectOutput.
.endproc

;; Selects the stream for output.
;; In: A = the stream
;; Out: A = the stream that was selected
;; Keeps: BC, DE, HL, IX, IY
.proc SelectOutput
    PUSH HL
    PUSH AF
    CP PRINTER
    CALL C,Text::SelectStream
    POP AF
    LD HL,Output
.if MODEL = 464
    JR Swap
    WithStreamInA:
    PUSH HL
    LD HL,Input
    Swap:
    PUSH DE
    LD E,A
    LD A,[HL]
    LD [HL],E
    POP DE
    POP HL
    RET
.else
    JR SelectInput::Swap
.endif
.endproc

.if MODEL != 464

;; Selects the stream for input.
;; In: A = the stream
;; Out: A = the stream that was selected
;; Keeps: BC, DE, HL, IX, IY
.proc SelectInput
    PUSH HL
    LD HL,Input
    Swap:
    PUSH DE
    LD E,A
    LD A,[HL]
    LD [HL],E
    POP DE
    POP HL
    RET
.endproc

.endif

;; Finds what kind of stream is selected for output.
;; Out: A = the stream; carry set for a window, zero set for the printer, and neither for the file
;; Keeps: BC, DE, HL, IX, IY
.proc TestOutput
    LD A,[Output]
    CP PRINTER
    RET
.endproc

;; Finds what kind of stream is selected for input.
;; Out: A = the stream; carry set for a window, zero set for the file
;; Keeps: BC, DE, HL, IX, IY
.proc TestInput
    LD A,[Input]
    CP FILE
    RET
.endproc

;; Selects the stream that a statement names for its output.
;; In: HL = the text, which may start with a stream such as `#1,`
;; Out: HL = the text after it; A = the stream that was selected
.proc SelectGivenOutput
    CALL GetStream
    JR SelectOutput
.endproc

.if MODEL = 464

;; Selects the stream that a statement names for its input.
;; In: HL = the text, which may start with a stream such as `#1,`
;; Out: HL = the text after it; A = the stream that was selected
.proc SelectGivenInput
    CALL GetStream
    JR SelectOutput::WithStreamInA
.endproc

.else

;; Runs the rest of the caller with the stream that the statement names selected for output, and then selects the one
;; from before again.
;; In: HL = the text, which may start with a stream such as `#1,`
;; Out: HL = the text after the stream; A = its next character; both for the rest of the caller
.proc WithOutput
    CALL GetStream
    JR WithWindow::WithStreamInA
.endproc

.endif

.if MODEL != 464

;; Runs the rest of the caller with the stream that the statement names selected for input and for output. Then the
;; streams from before are selected again.
;; In: HL = the text, which may start with a stream such as `#1,`
;; Out: HL = the text after the stream; A = its next character; both for the rest of the caller
.proc WithInput
    CALL GetStream
    CALL SelectInput
    POP BC                              ; the rest of the caller
    PUSH AF
    CALL TestInput
    CALL WithWindow::CallWithStream
    POP AF
    JR SelectInput
.endproc

.endif

;; Runs the rest of the caller with the window that the statement names selected, and then selects the stream from
;; before again.
;; In: HL = the text, which may start with a stream such as `#1,`
;; Out: HL = the text after the stream; A = its next character, or on the 464 the stream from before; both for the rest
;;   of the caller
.proc WithWindow
    CALL GetStream
.if MODEL = 464
    CP 8
    JR NC,ImproperArgument
    CALL SelectOutput
    POP BC                              ; the rest of the caller
    PUSH AF
.else
    CP PRINTER
    JR NC,ImproperArgument
    WithStreamInA:
    POP BC                              ; the rest of the caller
    CallWithStream:
    CALL SelectOutput
    PUSH AF
    LD A,[HL]
    CP ','                              ; zero set if the first argument is left out
.endif
    CALL Helpers::JumpToBc
    POP AF
    JP SelectOutput
.endproc

;; Reads a stream with the comma after it.
;; In: HL = the text
;; Out: A = the stream, 0 if none is there; HL = the text after it
.proc GetStream
    LD A,[HL]
    CP '#'
    LD A,0
    RET NZ
    CALL GetGivenStream
    PUSH AF
    CALL Statements::SkipComma
    CALL NC,Statements::ExpectEnd
    POP AF
    RET
.endproc

;; Reads a stream that has to be there.
;; In: HL = the text, at `#`
;; Out: A = the stream; HL = the text after it
.proc GetGivenStream
    CALL Statements::Expect
    .byte '#'
    LD A,STREAMS                        ; goes on with GetByteBelow
    ; Falls into GetByteBelow.
.endproc

;; Reads an argument that has to be below a limit.
;; In: HL = the text; A = the limit
;; Out: A = the argument; HL = the text after it
;; Keeps: BC, DE
.proc GetByteBelow
    PUSH BC
    PUSH DE
    LD B,A
    CALL Arguments::GetByte
    CP B
    POP DE
    POP BC
    RET C
    ; Falls into ImproperArgument.
.endproc

.if MODEL = 464

.proc ImproperArgument
    LD E,Error::IMPROPER_ARGUMENT
    JP Errors::Raise
.endproc

.else

;; Raises <Error::IMPROPER_ARGUMENT>.
.proc ImproperArgument
    JP Errors::RaiseImproperArgument
.endproc

.endif

.if MODEL != 464

;; Reads an argument that is 0 or 1.
;; In: HL = the text
;; Out: A = the argument; HL = the text after it
;; Keeps: BC, DE
.proc GetSwitch
    LD A,2
    JR GetByteBelow
.endproc

;; PEN: sets the ink of the characters and, on the 664 and 6128, whether they cover what is below them.
.proc Pen
    CALL WithWindow
    LD BC,Text::SetPen
    CALL NZ,SetInk                      ; the 664 and 6128 let PEN have the mode alone
    CALL Statements::SkipComma
    RET NC
    CALL GetSwitch
    LD BC,Text::SetBackground
    JR SetInk::Call
.endproc

.endif

;; PAPER: sets the ink behind the characters.
.proc Paper
    CALL WithWindow
    LD BC,Text::SetPaper
.if MODEL = 464
    JR SetInk
.else
    ; Falls into SetInk.
.endif
.endproc

.if MODEL = 464

;; PEN: sets the ink of the characters and, on the 664 and 6128, whether they cover what is below them.
.proc Pen
    CALL WithWindow
    LD BC,Text::SetPen
    ; Falls into SetInk.
.endproc

.endif

;; Calls BC with an ink of 0 to 15 from the statement.
.proc SetInk
    CALL GetInk
.if MODEL != 464
    Call:
.endif
    PUSH HL
    CALL Helpers::JumpToBc
    POP HL
    RET
.endproc

;; BORDER: sets the border's one or two colors.
.proc Border
    CALL GetColors
    PUSH HL
    CALL Screen::SetBorder
    POP HL
    RET
.endproc

;; INK: gives an ink one or two colors.
.proc Ink
    CALL GetInk
    PUSH AF
.if MODEL = 464
    CALL Statements::Expect
    .byte ','
.else
    CALL Statements::ExpectComma
.endif
    CALL GetColors
    POP AF
    PUSH HL
    CALL Screen::SetInk
    POP HL
    RET
.endproc

;; Reads one color, or two that flash.
;; In: HL = the text
;; Out: B, C = the colors; HL = the text after them
;; Keeps: DE
.proc GetColors
    CALL GetColor
    LD B,C                              ; one color in both
    CALL Statements::SkipComma
    RET NC
    ; Falls into GetColor.
.endproc

;; In: HL = the text
;; Out: A, C = the color; HL = the text after it
;; Keeps: B, DE
.proc GetColor
    LD A,32
    CALL GetByteBelow
    LD C,A
    RET
.endproc

;; In: HL = the text
;; Out: A = the ink, 0 to 15; HL = the text after it
;; Keeps: BC, DE
.proc GetInk
    LD A,$10
    JR GetByteBelow
.endproc

;; MODE: sets the screen's mode and clears it.
.proc Mode
    LD A,3
    CALL GetByteBelow
    PUSH HL
    CALL Screen::SetMode
    POP HL
    RET
.endproc

.if MODEL = 464

;; CLS: clears a window.
.proc Cls
    CALL WithWindow
    LD A,12                             ; clears the window
    JP WriteNotLineFeed
.endproc

.else

;; CLS: clears a window.
.proc Cls
    CALL WithWindow
    PUSH HL
    CALL Text::ClearWindow
    POP HL
    RET
.endproc

.endif

.if MODEL != 464

;; Runs the rest of a function with the window that it names selected.
;; In: HL = the text, at `#`
;; Out: HL = the text after the `)`; A = its next character; both for the rest of the caller
.proc GetWindowStream
    CALL GetGivenStream
    CP PRINTER
    JR NC,ImproperArgument
    ; Falls into WithStreamForFunction.
.endproc

;; Runs the rest of a function with its stream selected, after the `)`.
;; In: A = the stream; HL = the text
.proc WithStreamForFunction
    PUSH AF
    CALL Statements::ExpectClose
    POP AF
    JP WithWindow::WithStreamInA
.endproc

;; COPYCHR$: gives the character at a window's cursor.
.proc CopyChar
    CALL GetWindowStream
    CALL Text::ReadCharacter
    JP Strings::MakeFromCharacterOrEmpty
.endproc

.endif

.if MODEL = 464

;; VPOS: gives the row of a window's cursor.
.proc Vpos
    LD BC,GetRow
    JR CallForStream
.endproc

.else

;; VPOS: gives the row of a window's cursor.
.proc Vpos
    CALL GetWindowStream
    PUSH HL
    CALL GetCursorRow
    JR Pos::Return
.endproc

.endif

.if MODEL = 464

;; Out: A = the row of the window's cursor
;; Keeps: C, DE, IX, IY
.proc GetRow
    LD A,[Output]
    CP PRINTER
    JR NC,ImproperArgument
    ; Falls into GetCursorRow.
.endproc

.endif

.if MODEL != 464

;; POS: gives the column of a stream.
.proc Pos
    CALL GetGivenStream
    CALL WithStreamForFunction
    PUSH HL
    CALL GetPosition
    Return:
    CALL Values::SetByte
    POP HL
    RET
.endproc

;; Out: A = the column of the selected stream, from 1
;; Keeps: BC, DE, HL, IX, IY
.proc GetPosition
    CALL TestOutput
    LD A,[PrinterColumn]
    RET Z
    LD A,[FileColumn]
    RET NC
    JP GetCursorColumn
.endproc

.endif

;; Out: A, L = the row of the window's cursor; H = its column
;; Keeps: C, DE, IX, IY
.proc GetCursorRow
    CALL Text::GetCursor
    CALL Text::ValidateCursor
    LD A,L
    RET
.endproc

.if MODEL = 464

;; POS: gives the column of a stream.
.proc Pos
    LD BC,GetPosition
    ; Falls into CallForStream.
.endproc

;; Runs a function of a stream.
;; In: BC = the routine that gives the function's value in A
.proc CallForStream
    CALL GetGivenStream
    CALL SelectOutput
    PUSH AF
    CALL Statements::Expect
    .byte ')'
    PUSH HL
    CALL Helpers::JumpToBc
    CALL Values::SetByte
    POP HL
    POP AF
    JP SelectOutput
.endproc

;; Out: A = the column of the selected stream, from 1
;; Keeps: BC, DE, HL, IX, IY
.proc GetPosition
    LD A,[Output]
    CP PRINTER
    JP Z,GetPrinterColumn
    LD A,[FileColumn]
    RET NC
    JP GetCursorColumn
.endproc

.endif

;; Finds how long the lines of the selected stream are.
;; Out: carry = set and A = the width; carry = clear for no limit
;; Keeps: BC, DE, HL, IX, IY
.proc GetWidth
.if MODEL = 464
    LD A,[Output]
    CP PRINTER
.else
    CALL TestOutput
.endif
    JR Z,Printer
    RET NC
    PUSH DE
    PUSH HL
    CALL Text::GetWindow
    LD A,D
    SUB H
    INC A
    POP HL
    POP DE
    SCF
    RET
    Printer:
    LD A,[PrinterWidth]
    CP NO_LIMIT                         ; zero set and carry clear for no limit
    RET
.endproc

.if MODEL = 464

;; Finds if characters fit into the line of the selected stream. At the line's start they always do.
;; In: A = how many characters
;; Out: carry = clear if they don't fit
;; Keeps: BC, DE, HL, IX, IY
.proc TestFit
    PUSH HL
    CALL TestFitForWidth
    POP HL
    RET
.endproc

.else

;; Finds if characters fit into the line of the selected stream. At the line's start they always do.
;; In: A = how many characters
;; Out: carry = clear if they don't fit
;; Keeps: BC, DE, HL, IX, IY
.proc TestFit
    PUSH HL
    LD H,A
    CALL GetWidth
    CCF
    JR C,Return
    LD L,A
    CALL GetPosition
    DEC A
    SCF
    JR Z,Return
    ADD A,H
    CCF
    JR NC,Return
    DEC A
    CP L
    Return:
    POP HL
    RET
.endproc

.endif

.if MODEL = 464

.proc TestFitForWidth
    LD H,A
    CALL GetWidth
    CCF
    RET C
    LD L,A
    CALL GetPosition
    DEC A
    SCF
    RET Z
    ADD A,H
    CCF
    RET NC
    DEC A
    CP L
    RET
.endproc

.endif

;; LOCATE: sets a window's cursor.
.proc Locate
    CALL WithWindow
    CALL GetTwo
    PUSH HL
    EX DE,HL
    INC H                               ; the firmware's columns and rows count from 1, but GetTwo's from 0
    INC L
    CALL Text::SetCursor
    POP HL
    RET
.endproc

;; WINDOW: sets a window's size; WINDOW SWAP swaps two windows.
.proc Window
.if MODEL = 464
    LD A,[HL]
.endif
    CP Token::SWAP
    JR Z,Swap
    CALL WithWindow
    CALL GetTwo
    PUSH DE
.if MODEL = 464
    CALL Statements::Expect
    .byte ','
.else
    CALL Statements::ExpectComma
.endif
    CALL GetTwo
    EX [SP],HL                          ; H = left, L = right, D = top, E = bottom; D and L swap next
    LD A,D
    LD D,L
    LD L,A
    CALL Text::SetWindow
    POP HL
    RET
    Swap:
    CALL Statements::GetNext
    CALL GetWindowNumber
.if MODEL = 464
    LD C,B
    CALL Statements::SkipComma
    LD B,0
    CALL C,GetWindowNumber
.else
    LD C,A
    CALL Statements::SkipComma
    LD A,0
    CALL C,GetWindowNumber
    LD B,A
.endif
    PUSH HL
    CALL Text::SwapStreams
    POP HL
    RET
.endproc

;; In: HL = the text
;; Out: A = the window, 0 to 7; HL = the text after it
;; Keeps: C, DE
.proc GetWindowNumber
    LD A,WINDOWS
.if MODEL = 464
    CALL GetByteBelow
    LD B,A
    RET
.else
    JP GetByteBelow
.endif
.endproc

;; TAG: writes a window's characters at the graphics cursor.
.proc Tag
    CALL WithWindow
    LD A,$FF
    JR TagOff::Set
.endproc

;; TAGOFF: writes a window's characters at the text cursor again.
.proc TagOff
    CALL WithWindow
    XOR A
    Set:
    JP Text::SetGraphicCharacters
.endproc

;; Reads two numbers above 0, such as a column and a row.
;; In: HL = the text
;; Out: D = the first less 1; E = the second less 1; HL = the text after them
.proc GetTwo
    CALL GetLessOne
    LD D,E
.if MODEL = 464
    CALL Statements::Expect
    .byte ','
.else
    CALL Statements::ExpectComma
    ; Falls into GetLessOne.
.endif
.endproc

;; In: HL = the text
;; Out: E = a number above 0, less 1; HL = the text after it
;; Keeps: BC, D
.proc GetLessOne
    PUSH DE
    CALL Arguments::GetByteAboveZero
    POP DE
    LD E,A
    DEC E
    RET
.endproc

.if MODEL = 464

;; Sets the printer's width, and shows the sign-on message.
;; Keeps: HL
.proc SetDefaultWidth
    LD A,DEFAULT_WIDTH
    LD [PrinterWidth],A
    ; Falls into ShowSignOn.
.endproc

.else

;; CURSOR: switches the cursor on or off, first the system's switch and then the user's.
.proc Cursor
    CALL WithWindow
    JR Z,User
    CALL GetSwitch
    OR A
    CALL Z,Text::TurnCursorOff
    CALL NZ,Text::TurnCursorOn
    User:
    CALL Statements::SkipComma
    RET NC
    CALL GetSwitch
    OR A
    JP Z,Text::DisableCursor
    JP Text::EnableCursor
.endproc

.endif

;; Shows a text at the start, when no stream is selected yet.
;; In: HL = the text, with a 0 at its end
;; Keeps: HL
.proc ShowSignOn
    PUSH HL
.if MODEL != 464
    LD HL,DEFAULT_WIDTH<<8|1
    LD [PrinterColumn],HL
    CALL StartFile
.endif
    CALL SelectScreen
    POP HL
    ; Falls into ShowText.
.endproc

;; Writes a text to the selected stream.
;; In: HL = the text, with a 0 at its end
;; Keeps: AF, HL
.proc ShowText
    PUSH AF
    PUSH HL
    Next:
    LD A,[HL]
    INC HL
    OR A
    CALL NZ,WriteCharacter
    JR NZ,Next
    POP HL
    POP AF
    RET
.endproc

;; Goes to the next line of the selected stream.
;; Keeps: A, F
.proc NewLine
    PUSH AF
    LD A,Ascii::LF
    CALL WriteCharacter
    POP AF
    RET
.endproc

;; Writes a character to the selected stream. A line feed goes to the next line's start.
;; In: A = the character
;; Keeps: A, F
.proc WriteCharacter
    PUSH AF
.if MODEL = 464
    CALL WriteAny
.else
    PUSH BC
    CALL WriteAny
    POP BC
.endif
    POP AF
    RET
.endproc

;; Writes a character, and a line feed as a carriage return with one.
;; In: A = the character
.proc WriteAny
    CP Ascii::LF
    JR NZ,WriteNotLineFeed
.if MODEL = 464
    LD A,[Output]
    CP PRINTER
.else
    CALL TestOutput
.endif
    JP Z,NewLineOnPrinter
    JP NC,NewLineInFile
    JP NewLineOnScreen
.endproc

;; Writes a character to the selected stream as it is.
;; In: A = the character
;; Keeps: AF, BC
.proc WriteNotLineFeed
    PUSH AF
    PUSH BC
    LD C,A
    CALL WriteCodeInC
    POP BC
    POP AF
    RET
.endproc

;; In: C = the character
.proc WriteCodeInC
    LD A,[Output]
    CP PRINTER
    JP Z,WriteToPrinter
    JP NC,WriteToFile
    LD A,C
    JP WriteToScreen
.endproc

;; Sets stream 0 up for BASIC's messages, at the start of a line.
;; Keeps: BC, DE, HL, IX, IY
.proc StartLine
    XOR A
    CALL Text::SetGraphicCharacters
.if MODEL != 464
    XOR A
    PUSH HL
    CALL Text::SetBackground
    POP HL
.endif
    CALL Text::EnableDisplay
    CALL GetCursorColumn
    DEC A
    RET Z                               ; the cursor is at a line's start already
    ; Falls into NewLineOnScreen.
.endproc

.proc NewLineOnScreen
    LD A,Ascii::CR
    CALL WriteToScreen
    LD A,Ascii::LF
    ; Falls into WriteToScreen.
.endproc

.proc WriteToScreen
    JP Text::Output
.endproc

;; Out: A = the column of the window's cursor, from 1, where the next character goes
;; Keeps: BC, DE, HL, IX, IY
.proc GetCursorColumn
    PUSH BC
    PUSH HL
.if MODEL = 464
    CALL Text::GetCursor
    CALL Text::ValidateCursor
.else
    CALL GetCursorRow
.endif
    LD A,H
    POP HL
    POP BC
    RET
.endproc

.proc NewLineOnPrinter
.if MODEL = 464
    PUSH BC
.endif
    LD C,Ascii::CR
    CALL WriteToPrinter
    LD C,Ascii::LF
.if MODEL = 464
    CALL WriteToPrinter
    POP BC
    RET
.else
    ; Falls into WriteToPrinter.
.endif
.endproc

.if MODEL = 464

;; Writes a character to the printer, and starts a new line before it if the line is full.
;; In: C = the character
.proc WriteToPrinter
    PUSH HL
    LD A,C
    XOR $0D
    JR Z,Count
    LD A,C
    CP $20
    JR C,Send
    LD HL,[PrinterColumn]               ; HL = the width and the column
    INC H                               ; no limit
    LD A,L
    JR Z,Count
    CP H
    CALL Z,NewLineOnPrinter
    LD A,[PrinterColumn]
    Count:
    INC A
    JR Z,Send
    LD [PrinterColumn],A
    Send:
    POP HL
    ; Falls into SendToPrinter.
.endproc

.else

;; Writes a character to the printer, and starts a new line before it if the line is full.
;; In: C = the character
.proc WriteToPrinter
    PUSH HL
    LD HL,[PrinterColumn]
    CALL AdvanceColumn
    LD [PrinterColumn],A
    POP HL
    ; Falls into SendToPrinter.
.endproc

.endif

;; Sends a character when the printer is ready; ESC can break.
;; In: C = the character
.proc SendToPrinter
    LD A,C
    CALL Machine::PrintCharacter
    RET C                               ; sent
    CALL PollEscape
    JR SendToPrinter
.endproc

.if MODEL = 464

.proc GetPrinterColumn
    LD A,[PrinterColumn]
    RET
.endproc

.endif

.if MODEL != 464

;; Counts a character in a line, and starts a new line before it if the line is full.
;; In: C = the character; L = the column, from 1; H = the width, or 255 for no limit
;; Out: A = the next column
;; Keeps: BC
.proc AdvanceColumn
    LD A,C
    XOR Ascii::CR
    ; Falls into AdvanceByCharacter.
.endproc

.proc AdvanceByCharacter
    JR Z,Next
    LD A,C
    CP ' '
    LD A,L
    RET C                               ; control codes don't move
    INC H
    JR Z,Next
    CP H
    JR NZ,Next
    CALL NewLine                        ; the line is full
    LD A,1
    Next:
    INC A
    RET NZ
    DEC A                               ; no column above 255
    RET
.endproc

.endif

;; WIDTH: sets the printer's width.
;; Keeps: BC
.proc Width
    CALL Arguments::GetByteAboveZero
    LD [PrinterWidth],A
    RET
.endproc

.if MODEL = 464

.proc NewLineInFile
    LD A,1
    LD [FileColumn],A
    LD A,Ascii::CR
    CALL WriteByte
    LD A,Ascii::LF
    JR WriteByte
.endproc

.else

.proc NewLineInFile
    LD C,Ascii::CR
    CALL WriteToFile
    LD C,Ascii::LF
    ; Falls into WriteToFile.
.endproc

.endif

.if MODEL = 464

;; Writes a character to the output file, and counts it.
;; In: C = the character
.proc WriteToFile
    PUSH HL
    LD HL,FileColumn
    LD A,C
    LD B,1
    CP Ascii::CR
    JR Z,SetColumn
    CP ' '
    JR C,Write
    LD B,[HL]
    INC B                               ; no column above 255
    JR Z,Write
    SetColumn:
    LD [HL],B
    Write:
    POP HL
    ; Falls into WriteByte.
.endproc

.else

;; Writes a character to the output file.
;; In: C = the character
;; Keeps: BC, HL
.proc WriteToFile
    PUSH HL
    LD HL,[FileColumn]
    LD H,NO_LIMIT
    CALL AdvanceColumn
    LD [FileColumn],A
    POP HL
    LD A,C
    CALL Cassette::WriteCharacter
    RET C
    JR NZ,RaiseFileNotOpen
    ; Falls into FileBreak.
.endproc

.endif

.if MODEL = 464

;; Writes a byte to the output file.
;; In: A = the byte
.proc WriteByte
    CALL Cassette::WriteCharacter
    RET C
    ; Falls into BreakInFile.
.endproc

.proc BreakInFile
    JP Errors::BreakIn
.endproc

;; Gives the last character back to the input file.
;; Keeps: A, BC, DE, HL, IX, IY
.proc ReturnToFile
    JP Cassette::ReturnCharacter
.endproc

.endif

.if MODEL != 464

;; Goes on with what a failed call of the cassette pack needs: a break after ESC, or an error.
.proc FileBreak
    JP Errors::RaiseFileError
.endproc

.endif

;; EOF: gives -1 at the end of the input file, and 0 before it.
.proc Eof
    PUSH HL
    CALL Cassette::TestEndOfFile
.if MODEL = 464
    JR Z,BreakInFile                    ; ESC, or an error of the disk
.else
    JR Z,FileBreak                      ; ESC, or an error of the disk
.endif
    CCF
    SBC A,A                             ; $FF at the end
    CALL Values::SetSigned
    POP HL
    RET
.endproc

.if MODEL = 464

;; Reads a character from the stream for input, and waits for a key.
;; Out: carry = set and A = the character; carry = clear at the end of the file
;; Keeps: BC, DE, HL, IY
.proc ReadCharacter
    LD A,[Input]
    CP FILE
    JP Z,Cassette::ReadCharacter
    CALL Keyboard::ReadCharacter
    RET C
    ; Falls into WaitForKey.
.endproc

;; Shows the cursor and waits for a key.
;; Out: A = the character
;; Keeps: BC, DE, HL, IX, IY
.proc WaitForKey
    CALL Text::TurnCursorOn
    CALL Keyboard::WaitCharacter
    JP Text::TurnCursorOff
.endproc

.endif

.if MODEL != 464

;; Reads a character from the input file.
;; Out: carry = set and A = the character; carry = clear at the end of the file, with A = the firmware's error XOR
;;   <NOT_OPEN>
;; Keeps: BC, DE, HL, IY
.proc ReadFromFile
    CALL Cassette::ReadCharacter
    RET C
    JR Z,FileBreak
    XOR NOT_OPEN
    RET NZ
    ; Falls into RaiseFileNotOpen.
.endproc

.proc RaiseFileNotOpen
    CALL Errors::RaiseInline
    .byte Error::FILE_NOT_OPEN
.endproc

;; Sets the output file's column to 1.
;; Keeps: BC, DE, HL, IX, IY
.proc StartFile
    LD A,1
    LD [FileColumn],A
    RET
.endproc

.endif

; retrocore: ignore=keeps:BC -- the firmware's routine keeps it
;; Out: carry = set and A = the character of a key; carry = clear for none
;; Keeps: BC, DE, HL, IX, IY
.proc PollKey
    JP Keyboard::ReadCharacter
.endproc

;; Looks for ESC while BASIC waits for something.
.proc PollEscape
    CALL Keyboard::ReadCharacter
    RET NC
    CP KEY_ESCAPE
    RET NZ
.if MODEL = 464
    PUSH BC
    PUSH DE
    PUSH HL
    CALL PauseForKey
    JP C,Errors::BreakIn
    CALL ArmBreak
    POP HL
    POP DE
    POP BC
    RET
.else
    CALL PauseForKey
    JP C,Errors::BreakIn                ; breaks
    ; Falls into ArmBreak.
.endif
.endproc

;; Makes ESC break again, but on the 664 and 6128 not after ON BREAK CONT.
;; Keeps: HL, IX, IY
.proc ArmBreak
    PUSH HL
.if MODEL = 464
    LD DE,BreakEvent
    LD C,EVENT_ROM
    CALL Keyboard::ArmBreak
.else
    HlIsSaved:
    PUSH BC
    PUSH DE
    LD DE,BreakEvent
    LD C,EVENT_ROM
    LD A,[BreakPauses]
    OR A
    CALL NZ,Keyboard::ArmBreak
    POP DE
    POP BC
.endif
    POP HL
    RET
.endproc

;; The firmware's break event: ESC waits for a second key.
;; In: HL = the fifth byte of the event's block
.proc BreakEvent
.if MODEL = 464
    PUSH HL
    Skip:
.endif
    CALL Keyboard::ReadCharacter
    JR NC,Pause
    CP BREAK_MARK                       ; drops the keys from before ESC
.if MODEL = 464
    JR NZ,Skip
    Pause:
    CALL PauseForKey
    POP HL
.else
    JR NZ,BreakEvent
    Pause:
    CALL PauseForKey
.endif
    JP Events::EndBreak
.endproc

.if MODEL = 464

;; Holds the sounds after ESC until the next key.
;; Out: carry = set if it is ESC
.proc PauseForKey
    CALL Sound::Hold
    PUSH AF                             ; the carry: a sound was held
    Wait:
    CALL WaitForKey
    CP BREAK_MARK
    JR Z,Wait
    CP KEY_ESCAPE
    JR Z,Escape
    CP ' '                              ; a space only goes on
    CALL NZ,Keyboard::ReturnCharacter
    POP AF
    CALL C,Sound::Continue
    OR A
    RET
    Escape:
    POP AF
    SCF
    RET
.endproc

.else

;; Holds the sounds after ESC until the next key.
;; Out: carry = set if it is ESC
;; Keeps: BC, DE, HL
.proc PauseForKey
    PUSH BC
    PUSH DE
    PUSH HL
    CALL Sound::Hold
    PUSH AF                             ; the carry: a sound was held
    CALL Text::GetFlags
    LD B,A                              ; bit 1: the cursor was off
    CALL Text::TurnCursorOn
    Wait:
    CALL Keyboard::WaitCharacter
    CP BREAK_MARK
    JR Z,Wait
    BIT CURSOR_OFF_BIT,B
    CALL NZ,Text::TurnCursorOff
    CP KEY_ESCAPE
    SCF
    JR Z,Return
    CP ' '                              ; a space only goes on
    CALL NZ,Keyboard::ReturnCharacter
    POP AF
    PUSH AF
    CALL C,Sound::Continue
    OR A
    Return:
    POP HL
    POP HL
    POP DE
    POP BC
    RET
.endproc

.endif

.if MODEL != 464

;; Makes ESC do nothing, for ON BREAK CONT and while the prompt reads lines.
;; Keeps: BC, DE, HL, IX, IY
.proc IgnoreBreak
    XOR A
    JR LetBreak::Set
.endproc

;; Makes ESC break.
;; Keeps: BC, DE, HL, IX, IY
.proc LetBreak
    LD A,$FF
    Set:
    LD [BreakPauses],A
    PUSH HL
    CALL Keyboard::DisarmBreak
    JR ArmBreak::HlIsSaved
.endproc

.endif

.endscope
