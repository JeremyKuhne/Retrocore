; retrocore: style=strict

;; Running the program: the statements one after the other, and the helpers that all of them use to read their text.

.scope Statements continued

.if MODEL != 464

;; Raises a syntax error unless the next character is a comma, and skips it with the spaces after it.
;; In: HL = the text
;; Out: HL = the text after it; A = the next character; zero set at the end of the statement
;; Keeps: BC, DE, IX, IY
.proc ExpectComma
    LD A,','
    JR Expect::Test
.endproc

;; The same for `(`.
;; Keeps: BC, DE, IX, IY
.proc ExpectOpen
    LD A,'('
    JR Expect::Test
.endproc

;; The same for `)`.
;; Keeps: BC, DE, IX, IY
.proc ExpectClose
    LD A,')'
    JR Expect::Test
.endproc

;; The same for `=`.
;; Keeps: BC, DE, IX, IY
.proc ExpectEqual
    LD A,Token::EQUAL
    JR Expect::Test
.endproc

.endif

;; The same for the character or token that follows the call.
.proc Expect
    EX [SP],HL
    LD A,[HL]
    INC HL
    EX [SP],HL
.if MODEL = 464
    CP [HL]
    JP NZ,RaiseSyntaxError
.else
    Test:
    CP [HL]
    JR NZ,ExpectEnd::IsWrong
.endif
    ; Falls into GetNext.
.endproc

;; Goes to the next character that isn't a space.
;; In: HL = the character before it
;; Out: HL = the character; A = the same; zero set at the end of the statement; carry clear
;; Keeps: BC, DE, IX, IY
.proc GetNext
    INC HL
    LD A,[HL]
    CP ' '
    JR Z,GetNext
    CP Token::END_OF_STATEMENT
    RET NC
    OR A
    RET
.endproc

;; Raises a syntax error unless the statement ends here.
;; In: HL = the text
;; Keeps: BC, DE, HL, IX, IY
.proc ExpectEnd
    LD A,[HL]
    CP 2
    RET C
.if MODEL = 464
    JP RaiseSyntaxError
.else
    IsWrong:
    JR RaiseSyntaxError
.endif
.endproc

;; Out: carry = set if the statement ends at HL; A = the character
;; Keeps: BC, DE, HL, IX, IY
.proc TestEnd
    LD A,[HL]
    CP 2
    RET
.endproc

;; Skips spaces, and then a comma with the spaces after it if there is one.
;; In: HL = the text
;; Out: carry = set if there was a comma; HL = the text after it, or at the first character that isn't a space
;; Keeps: BC, DE, IX, IY
.proc SkipComma
    DEC HL
    CALL GetNext
    XOR ','
    RET NZ
    CALL GetNext
    SCF
    RET
.endproc

;; Skips spaces, tabs and line feeds.
;; In: HL = the text
;; Out: HL = the first other character; A = the same
;; Keeps: BC, DE, IX, IY
.proc SkipBlanks
    LD A,[HL]
    INC HL
    CP ' '
    JR Z,SkipBlanks
    CP Ascii::HT
    JR Z,SkipBlanks
    CP Ascii::LF
    JR Z,SkipBlanks
    DEC HL
    RET
.endproc

;; Runs the last statement again.
.proc Repeat
    LD HL,[Current]
    ; Falls into Run.
.endproc

;; Runs the program.
;; In: HL = the byte before a statement
.proc Run
.if MODEL = 464
    EX DE,HL                            ; the errors' stack
    LD HL,[Memory::StackPointer]
    LD [StackAtStart],HL
    EX DE,HL
.endif
    LD [Current],HL
    CALL Kernel::PollSynchronous
    CALL C,Events::Service
    CALL GetNext
    CALL NZ,RunStatement                ; runs the statement, which returns HL = the text after it
    LD A,[HL]
    CP Token::END_OF_STATEMENT
    JR Z,Run
    JR NC,RaiseSyntaxError              ; something follows that the statement doesn't use
    INC HL
    ; Falls into RunLine.
.endproc

;; Runs the program from a line.
;; In: HL = the line
.proc RunLine
    LD A,[HL]
    INC HL
    OR [HL]
    INC HL
    JR Z,IsEnd
    LD [Line],HL
    INC HL
    LD A,[IsTracing]
    OR A
    JR Z,Run
    CALL ShowTrace
    JR Run
    IsEnd:
    JP Errors::EndOfProgram
.endproc

;; Runs a statement.
;; In: HL = the statement; A = its first character
.proc RunStatement
    ADD A,A
    JP NC,Variables::StatementWithoutKeyword; no token: a command after `|`, or a variable for LET
.if MODEL = 464
    CP (Token::EI-$80)*2+1
    JR NC,RaiseUnknown
    EX DE,HL
    ADD A,<Table
.elseif MODEL = 664
    CP (Token::CURSOR-$80)*2+1
    JR NC,RaiseSyntaxError
    EX DE,HL
    ADD A,$E5
.else
    CP (Token::CURSOR-$80)*2+1
    JR NC,RaiseSyntaxError
    EX DE,HL
    ADD A,<Table
.endif
    LD L,A
    ADC A,>Table
    SUB L
    LD H,A
    LD C,[HL]
    INC HL
    LD B,[HL]
    PUSH BC
    EX DE,HL
    JP GetNext                          ; the routine gets the next character
.endproc

.if MODEL = 464

.proc RaiseUnknown
    CALL Hooks::UnknownStatement
    ; Falls into RaiseSyntaxError.
.endproc

.endif

.proc RaiseSyntaxError
.if MODEL = 464
    LD E,Error::SYNTAX
    JP Errors::Raise
.else
    JP Errors::RaiseSyntaxError
.endif
.endproc

;; Leaves the program: no line of it runs.
;; Keeps: A, BC, DE, IX, IY
.proc SetDirect
    LD HL,0
    ; Falls into SetLine.
.endproc

;; In: HL = the line that runs, at its number
;; Keeps: A, F, BC, DE, HL, IX, IY
.proc SetLine
    LD [Line],HL
    RET
.endproc

;; Out: HL = the line that runs, at its number; 0 in the direct mode
;; Keeps: A, F, BC, DE, IX, IY
.proc GetLine
    LD HL,[Line]
    RET
.endproc

;; Out: carry = set and HL = the number of the line that runs; carry = clear in the direct mode
;; Keeps: BC, DE, IX, IY
.proc GetLineNumber
    LD HL,[Line]
    ; Falls into ReadLineNumber.
.endproc

;; Reads the number of a line.
;; In: HL = the line at its number, or 0 for none
;; Out: carry = set and HL = the number; carry = clear and HL = 0 for none
;; Keeps: BC, DE, IX, IY
.proc ReadLineNumber
    LD A,H
    OR L
    RET Z
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    SCF
    RET
.endproc

;; TRON: shows the numbers of the lines that run.
;; Keeps: BC, DE, HL, IX, IY
.proc Tron
    LD A,$FF
    JR Troff::Set
.endproc

;; TROFF: ends TRON.
;; Keeps: BC, DE, HL, IX, IY
.proc Troff
    XOR A
    Set:
    LD [IsTracing],A
    RET
.endproc

;; Shows a line's number for TRON.
.proc ShowTrace
    LD A,'['
    CALL Streams::WriteCharacter
    PUSH HL
    LD HL,[Line]
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    CALL Formatting::ShowInteger
    POP HL
    LD A,']'
    JP Streams::WriteCharacter
.endproc

;; The statements, from <Token::AFTER> on. A routine gets HL = the text after the token with the spaces skipped, A = the
;; character there, and zero set at the end of the statement. It returns HL = the text after the statement.
Table:
    .word Events::After
    .word Prompt::Auto
    .word Streams::Border
    .word Access::CallStatement
    .word Files::Cat
    .word Loading::ChainStatement
    .word Prompt::Clear
    .word Drawing::Clg
    .word Files::CloseIn
    .word Files::CloseOut
    .word Streams::Cls
    .word Errors::Cont
    .word Program::SkipStatement
    .word Functions::DefFn
    .word Variables::DefInt
    .word Variables::DefReal
    .word Variables::DefStr
    .word MathFunctions::Deg
    .word Program::DeleteStatement
    .word Variables::Dim
    .word Drawing::Draw
    .word Drawing::DrawR
    .word Prompt::Edit
    .word Program::SkipLine
    .word Errors::End
    .word Sounds::Ent
    .word Sounds::Env
    .word Variables::EraseStatement
    .word Errors::ErrorStatement
    .word Events::Every
    .word Loops::For
    .word Loops::GoSub
    .word Loops::GoTo
    .word Loops::If
    .word Streams::Ink
    .word Input::InputStatement
    .word Keys::Key
    .word Variables::Let
    .word Input::LineInput
    .word Listing::ListStatement
    .word Loading::LoadStatement
    .word Streams::Locate
    .word Memory::MemoryStatement
    .word Loading::MergeStatement
    .word Strings::MidStatement
    .word Streams::Mode
    .word Drawing::Move
    .word Drawing::MoveR
    .word Loops::Next
    .word Prompt::New
    .word Loops::On
    .word Events::OnBreak
    .word Errors::OnErrorGoToZero
    .word Events::OnSq
    .word Files::OpenIn
    .word Files::OpenOut
    .word Drawing::Origin
    .word Access::OutStatement
    .word Streams::Paper
    .word Streams::Pen
    .word Drawing::Plot
    .word Drawing::PlotR
    .word Access::PokeStatement
    .word Print::PrintStatement
.if MODEL = 464
    .word Program::SkipLine
.else
    .word Program::SkipRemark
.endif
    .word MathFunctions::Rad
    .word MathFunctions::Randomize
    .word Data::Read
    .word Sounds::Release
.if MODEL = 464
    .word Program::SkipLine
.else
    .word Program::SkipRemark
.endif
    .word Program::Renumber
    .word Data::RestoreStatement
    .word Errors::Resume
    .word Loops::ReturnStatement
    .word Loading::RunStatement
    .word Loading::SaveStatement
    .word Sounds::SoundStatement
    .word Keys::Speed
    .word Errors::Stop
    .word Memory::Symbol
    .word Streams::Tag
    .word Streams::TagOff
    .word Troff
    .word Tron
    .word Access::WaitStatement
    .word Loops::Wend
    .word Loops::WhileStatement
    .word Streams::Width
    .word Streams::Window
    .word Print::WriteStatement
    .word Print::ZoneStatement
    .word Events::Di
    .word Events::Ei
.if MODEL != 464
    .word Drawing::Fill
    .word Drawing::GraphicsStatement
    .word Drawing::Mask
    .word Machine::WaitFlyback
    .word Streams::Cursor
.endif

.endscope
