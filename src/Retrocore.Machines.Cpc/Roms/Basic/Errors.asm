; retrocore: style=strict

;; The errors, their messages and what a program can do about them, and STOP, END and CONT.

.scope Errors continued

;; Forgets the last error.
;; Keeps: BC, DE, IX, IY
.proc Clear
    XOR A
.if MODEL != 464
    LD [FileError],A
.endif
    ; Falls into Set.
.endproc

;; Sets the last error and its line.
;; In: A = the error
;; Keeps: A, BC, DE, IX, IY
.proc Set
    LD [Number],A
    CALL Statements::GetLine
    LD [Line],HL
    RET
.endproc

.if MODEL != 464

;; Raises the error whose number follows the call.
.proc RaiseInline
    EX [SP],HL
    LD A,[HL]
    JR Raise
.endproc

.proc RaiseSyntaxError
    LD A,Error::SYNTAX
    JR Raise
.endproc

.proc RaiseImproperArgument
    LD A,Error::IMPROPER_ARGUMENT
    JR Raise
.endproc

.endif

;; ERROR: raises an error.
;; Keeps: BC
.proc ErrorStatement
    CALL Arguments::GetByteAboveZero
    RET NZ
.if MODEL = 464
    LD E,A
.endif
    ; Falls into Raise.
.endproc

.if MODEL = 464

;; Raises an error: the program goes to its error handler, or stops with a message.
;; In: E = the error
.proc Raise
    CALL Hooks::BeforeError
    LD A,E
    CALL Set
    LD HL,[Statements::Current]
    LD [Statement],HL
    CALL SetContinue
    Handle:
    LD SP,STACK_TOP
    LD HL,[Statements::StackAtStart]
    CALL Memory::Release::SetPointer
    CALL Strings::ForgetTemporaries     ; no strings of an expression are left
    CALL Variables::ForgetCalls
    CALL GetLine
    LD HL,[Handler]
    EX DE,HL
    LD HL,IsHandling
    JR NC,Show                          ; the error isn't in the program
    LD A,D
    OR E
    JR Z,Show                           ; it has no handler
    AND [HL]
    JR NZ,Show                          ; an error in the handler
    DEC [HL]
    EX DE,HL
    JP Statements::RunLine
    Show:
    LD [HL],0
    LD A,[Number]
    CALL Messages::Find
    LD HL,[Line]
    CALL Statements::SetLine
    CALL ShowMessage
    JP Prompt::ShowReady
.endproc

.else

;; Raises an error: the program goes to its error handler, or stops with a message.
;; In: A = the error
.proc Raise
    CALL Set
    LD HL,[Statements::Current]
    LD [Statement],HL
    CALL SetContinue
    CALL Memory::PutVariablesBack
    Handle:
    LD SP,STACK_TOP
    LD HL,[Statements::StackAtStart]
    CALL Memory::Release::SetPointer
    CALL Strings::ForgetTemporaries     ; no strings of an expression are left
    CALL Variables::ForgetCalls
    CALL GetLine
    LD HL,[Handler]
    EX DE,HL
    LD HL,IsHandling
    JR NC,Show                          ; the error isn't in the program
    LD A,D
    OR E
    JR Z,Show                           ; it has no handler
    AND [HL]
    JR NZ,Show                          ; an error in the handler
    DEC [HL]
    EX DE,HL
    JP Statements::RunLine
    Show:
    LD [HL],0
    LD A,[Number]
    CALL Messages::Find
    LD HL,[Line]
    CALL Statements::SetLine
    LD A,[Number]
    XOR Error::BROKEN_IN
    JR NZ,ShowUnlessShown
    LD A,[FileError]
    RLA                                 ; bit 7: the disk ROM has shown a message
    ShowUnlessShown:
    CALL NC,ShowMessage
    JP Prompt::ShowReady
.endproc

.endif

;; Out: carry = set and HL = the number of the last error's line; carry = clear and HL = 0 if it was in the direct mode
;; Keeps: BC, DE, IX, IY
.proc GetLine
    LD HL,[Line]
    CALL Statements::ReadLineNumber
    RET C
    LD HL,0
    RET
.endproc

;; Shows the message for a division by zero, after which the program goes on; but with an error handler it is an error.
;; Keeps: A, F, DE, HL
.proc DivisionByZero
    PUSH DE
    PUSH HL
    LD HL,Messages::DivisionByZeroMessage
    LD E,Error::DIVISION_BY_ZERO
    JR Overflow::Show
.endproc

;; Shows the message for an overflow, after which the program goes on; but with an error handler it is an error.
;; Keeps: A, F, DE, HL
.proc Overflow
    PUSH DE
    PUSH HL
    LD HL,Messages::OverflowMessage
    LD E,Error::OVERFLOW
    Show:
    PUSH AF
    PUSH HL
    LD HL,[Handler]
    LD A,H
    OR L
    POP HL
.if MODEL != 464
    LD A,E
.endif
    JP NZ,Raise
    XOR A
    CALL Streams::SelectOutput
    PUSH AF
.if MODEL = 464
    CALL Streams::ShowText
.else
    EX DE,HL
    CALL Messages::Show
    EX DE,HL
.endif
    CALL Streams::NewLine
    POP AF
    CALL Streams::SelectOutput
    POP AF
    POP HL
    POP DE
    RET
.endproc

;; Shows that a line that the program refers to isn't there.
;; In: DE = the line's number
.proc ShowUndefinedLine
    CALL Streams::StartLine
    LD HL,UndefinedLine
    CALL ShowTextAndNumber
    JR ShowInLine
.endproc

UndefinedLine:
    .byte "Undefined line ", 0

.proc ShowBreak
    LD DE,BreakMessage
    ; Falls into ShowMessage.
.endproc

;; Shows a message on the screen, with the line if a program runs.
;; In: DE = the message
.proc ShowMessage
    CALL Streams::SelectScreen
    CALL Streams::StartLine
.if MODEL = 464
    EX DE,HL
    CALL Streams::ShowText
.else
    CALL Messages::Show
.endif
    ; Falls into ShowInLine.
.endproc

;; Shows ` in ` and the line that runs.
.proc ShowInLine
    CALL Statements::GetLineNumber
    RET NC
    EX DE,HL
    LD HL,InMessage
    ; Falls into ShowTextAndNumber.
.endproc

;; In: HL = the text; DE = the number
.proc ShowTextAndNumber
    CALL Streams::ShowText
    EX DE,HL
    JP Formatting::ShowInteger
.endproc

.if MODEL = 464

BreakMessage:
    .byte "Break", 0

.else

BreakMessage:
    .byte "Brea", 'k' | $80

.endif

InMessage:
    .byte " in ", 0

;; STOP: stops the program; CONT can go on with it.
.proc Stop
    RET NZ
    PUSH HL
    CALL ShowBreak
    POP HL
    CALL SetContinueAfter
    JR EndOfProgram::Stopped
.endproc

;; END: ends the program and closes the files.
.proc End
    RET NZ
    CALL SetContinueAfter
    JR EndOfProgram::CloseFiles
.endproc

.if MODEL != 464

;; Raises the error of a file: ESC, or what the disk ROM found.
;; In: A = the disk ROM's error
.proc RaiseFileError
    LD [FileError],A
    CALL RaiseInline
    .byte Error::BROKEN_IN
.endproc

.endif

;; Stops the program after ESC.
.proc BreakIn
    CALL ShowBreak
    LD HL,[Statements::Current]
    CALL SetContinue
    JR EndOfProgram::Stopped
.endproc

;; The program ran past its last line, or a line in the direct mode is done.
.proc EndOfProgram
    CALL Statements::GetLineNumber
    JR NC,IsDirect
    CALL NoContinue
    LD A,[IsHandling]
    OR A
.if MODEL = 464
    LD E,Error::RESUME_MISSING
.else
    LD A,Error::RESUME_MISSING
.endif
    JP NZ,Raise
    CloseFiles:
    CALL Files::CloseIn
    CALL Files::CloseOut
    IsDirect:
    CALL Statements::SetDirect
    Stopped:
    JP Prompt::ShowReady
.endproc

;; Makes CONT go on after a statement.
;; In: HL = the statement's end
;; Keeps: BC, IX, IY
.proc SetContinueAfter
    EX DE,HL
    CALL Statements::GetLineNumber
    EX DE,HL
    RET NC
    LD A,[HL]
    CP Token::END_OF_STATEMENT
    JR Z,IsStatement
    INC HL
    LD A,[HL]
    INC HL
    OR [HL]
    JR Z,NoContinue                     ; the program's end
    INC HL
    CALL Statements::SetLine
    INC HL
    IsStatement:
    JR SetContinue
.endproc

;; Makes CONT impossible.
;; Keeps: A, BC, DE, IX, IY
.proc NoContinue
    LD HL,0
    JR SetContinue::Set
.endproc

;; Makes CONT go on with a statement, unless it is in the direct mode.
;; In: HL = the statement
;; Keeps: BC, IX, IY
.proc SetContinue
    EX DE,HL
    CALL Statements::GetLineNumber
    RET NC
    CALL Statements::GetLine
    LD [ContinueLine],HL
    EX DE,HL
    Set:
    LD [ContinueStatement],HL
    RET
.endproc

;; CONT: goes on with a program that was stopped.
.proc Cont
    RET NZ
    LD HL,[ContinueStatement]
    LD A,H
    OR L
.if MODEL = 464
    LD E,Error::CANNOT_CONTINUE
.else
    LD A,Error::CANNOT_CONTINUE
.endif
    JP Z,Raise
    PUSH HL
    LD HL,[ContinueLine]
    CALL Statements::SetLine
    CALL Sound::Continue
    POP HL
    JP Statements::Run
.endproc

;; Ends the handling of errors by the program.
;; Keeps: BC, HL, IX, IY
.proc NoHandler
    XOR A
    LD [IsHandling],A
    Clear:
    LD DE,0
.if MODEL != 464
    Set:
.endif
    LD [Handler],DE
    RET
.endproc

;; ON ERROR GO TO: sets the program's error handler.
.proc OnErrorGoTo
    CALL Statements::GetNext
    CALL Statements::Expect
    .byte Token::GO_TO
    CALL Arguments::GetLineNumber
    PUSH HL
    CALL Program::FindLine
.if MODEL = 464
    LD [Handler],HL
    POP HL
    RET
.else
    EX DE,HL
    POP HL
    JR NoHandler::Set
.endif
.endproc

;; ON ERROR GO TO 0: ends the use of the error handler. Within the handler it shows the error and stops.
.proc OnErrorGoToZero
    CALL NoHandler::Clear
    LD A,[IsHandling]
    OR A
    RET Z
    JP Raise::Handle
.endproc

;; RESUME: goes back from the error handler: to the statement with the error, to the one after it, or to a line.
.proc Resume
    JR Z,Again
    CP Token::NEXT
    JR Z,AfterIt
    CALL Program::GetLineAddress
.if MODEL = 464
    CALL Statements::ExpectEnd
    PUSH DE
    CALL EndHandler
    POP HL
.else
    RET NZ
    CALL EndHandler
    EX DE,HL
.endif
    INC HL
    POP AF                              ; the caller's address
    JP Statements::RunLine
    Again:
    CALL EndHandler
    POP AF                              ; the caller's address
    JP Statements::Run
    AfterIt:
    CALL Statements::GetNext
    RET NZ
    CALL EndHandler
    INC HL
    JP Program::SkipStatement
.endproc

;; Out: HL = the statement with the error, and <Statements::Line> its line
;; Keeps: BC, D, IX, IY
.proc EndHandler
    LD A,[IsHandling]
    OR A
.if MODEL = 464
    LD E,Error::UNEXPECTED_RESUME
.else
    LD A,Error::UNEXPECTED_RESUME
.endif
    JP Z,Raise
    XOR A
    LD [Number],A
    LD [IsHandling],A
    LD HL,[Line]
    CALL Statements::SetLine
    LD HL,[Statement]
    RET
.endproc

.endscope
