; retrocore: style=strict

;; The events that a program can have: ESC, the sound queues and the timers.
;;
;; The firmware runs the event routines here when <Statements::Run> looks for events between two statements. A routine
;; makes the program go on in the subroutine for the event, whose RETURN then tells the firmware that the event is done.

.scope Events continued

;; Runs the events that are waiting.
;; Out: HL = <Statements::Current>. It returns only if nothing changes for the program
.proc Service
    XOR A
    LD [Flags],A
    Next:
    CALL Kernel::NextSync
    JR NC,IsDone                        ; none waits
    LD B,A
    LD A,[Flags]
    AND <~EventFlag::NOT_DONE
    LD [Flags],A
    PUSH BC
    PUSH HL
    CALL Kernel::DoSync
    POP HL
    POP BC
    LD A,[Flags]
    RLA                                 ; the subroutine's RETURN will end the event
    PUSH AF
    LD A,B
    CALL NC,Kernel::DoneSync
    POP AF
    RLA                                 ; <EventFlag::STOP>: no other event is looked for now
    JR NC,Next
    IsDone:
    LD A,[Flags]
    AND EventFlag::ESCAPE_AGAIN
    CALL NZ,Streams::ArmBreak
    LD HL,[Statements::Current]
    LD A,[Flags]
    AND EventFlag::BREAK|EventFlag::GO_TO_ROUTINE
    RET Z
    RRA
    JP C,Errors::BreakIn
    INC HL
    POP AF                              ; the caller's address
    JP Statements::RunLine
.endproc

;; The end of ESC's event.
;; In: HL = the fifth byte of the event's block; carry set if a second ESC came
;; Keeps: B, IY
.proc EndBreak
    LD [BreakBlock],HL
    LD A,EventFlag::ESCAPE_AGAIN
    JR NC,Kicked::SetFlags
    LD HL,[BreakRoutine]
    LD A,H
    OR L
    CALL NZ,Statements::GetLineNumber
    LD A,EventFlag::STOP|EventFlag::BREAK                     ; there is no routine, or no program runs
    JR NC,Kicked::SetFlags
.if MODEL != 464
    PUSH BC
    CALL Sound::Continue
    POP BC
.endif
    LD DE,Break
    LD C,ReturnKind::BREAK
    JR Kicked::GoToRoutine
.endproc

;; Reads GOSUB and the line where an event goes.
;; In: DE = the event's block; HL = the text
;; Out: HL = the text after the line
;; Keeps: DE
.proc SetRoutine
    PUSH DE
    CALL Statements::Expect
    .byte Token::GO_SUB
    CALL Program::GetLineAddress
    LD B,D
    LD C,E
.if MODEL = 464
    CALL Statements::SkipBlanks
.endif
    POP DE
    PUSH HL
    LD HL,EVENT_BLOCK_SIZE+EventReturn::ROUTINE
    ADD HL,DE
    LD [HL],C
    INC HL
    LD [HL],B
    POP HL
    RET
.endproc

;; The event routine of the sound queues and the timers.
;; In: HL = the fifth byte of the event's block
;; Keeps: B, IX, IY
.proc Kicked
    INC HL
    INC HL
    INC HL
    EX DE,HL
    CALL Statements::GetLineNumber
    LD A,EventFlag::STOP
    JR NC,SetFlags
    LD C,ReturnKind::EVENT
    GoToRoutine:
    PUSH DE
    CALL Loops::PushReturn
    LD HL,[Statements::Current]
    EX DE,HL
    POP HL
    LD [HL],B                           ; the priority of the event before
    INC HL
    LD [HL],E                           ; and where the program was
    INC HL
    LD [HL],D
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    LD [Statements::Current],HL
    LD A,EventFlag::NOT_DONE|EventFlag::STOP|EventFlag::GO_TO_ROUTINE
    SetFlags:
    LD HL,Flags
    OR [HL]
    LD [HL],A
    RET
.endproc

;; RETURN from the subroutine of a sound queue or a timer.
;; In: HL = the event's <EventReturn>
.proc ReturnFromEvent
    LD A,[HL]
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    PUSH DE
    LD BC,-(EVENT_BLOCK_SIZE+EventReturn::STATEMENT+1) & $FFFF
    ADD HL,BC
    CALL Kernel::DoneSync
    POP HL
.if MODEL = 464
    POP AF
    JP Statements::Run
.else
    JR ReturnFromBreak::GoBack
.endif
.endproc

;; RETURN from ESC's subroutine.
;; In: HL = <Break>
.proc ReturnFromBreak
    LD A,[HL]
    LD HL,[BreakBlock]
    LD BC,-4 & $FFFF
    ADD HL,BC
    CALL Kernel::DoneSync
    CALL Streams::ArmBreak
    LD HL,[BreakStatement]
.if MODEL != 464
    GoBack:
.endif
    POP AF
    JP Statements::Run
.endproc

.if MODEL = 464

;; ON BREAK: sets what ESC does.
.proc OnBreak
    CP Token::STOP
    LD DE,0
    JR Z,Set
    CALL Statements::Expect
    .byte Token::GO_SUB
    CALL Program::GetLineAddress
    DEC HL
    Set:
    LD [BreakRoutine],DE
    JP Statements::GetNext
.endproc

.else

;; ON BREAK: sets what ESC does.
.proc OnBreak
    CALL SetBreak
    JP Statements::GetNext
.endproc

.endif

.if MODEL != 464

.proc SetBreak
    CP Token::CONT
    JP Z,Streams::IgnoreBreak
    CP Token::STOP
    LD DE,0
    JR Z,Set
    CALL Statements::Expect
    .byte Token::GO_SUB
    CALL Program::GetLineAddress
    DEC HL
    Set:
    LD [BreakRoutine],DE
    JP Streams::LetBreak
.endproc

.endif

;; DI: lets no events but ESC interrupt the program.
;; Keeps: A, BC, DE, HL, IX, IY
.proc Di
    PUSH HL
    CALL Kernel::DisableEvents
    POP HL
    RET
.endproc

;; EI: ends DI.
;; Keeps: A, BC, DE, HL, IX, IY
.proc Ei
    PUSH HL
    CALL Kernel::EnableEvents
    POP HL
    RET
.endproc

;; Stops the sounds and the timers, and gets all events ready.
;;
;; Keeps: IX, IY
.proc Reset
    CALL Sound::Initialize
    LD HL,TimerBlocks
    LD B,TIMERS
    Next:
    PUSH HL
    CALL Kernel::DeleteTicker
    POP HL
    LD DE,TIMER_BLOCK_SIZE
    ADD HL,DE
    DJNZ Next
    CALL Keyboard::DisarmBreak
    CALL Kernel::ResetSync
    LD HL,0
    LD [BreakRoutine],HL
    CALL Streams::ArmBreak
    LD HL,SoundBlocks
    LD DE,3<<8|EventReturn::SIZE
    LD BC,8<<8                          ; all have the same priority
    CALL InitializeBlocks
    LD HL,TimerBlocks+TICKER_BLOCK_SIZE
    LD DE,TIMERS<<8|EventReturn::SIZE+TICKER_BLOCK_SIZE
    LD BC,2<<8|1                        ; timer 3 has the highest one
    ; Falls into InitializeBlocks.
.endproc

;; Gets event blocks ready.
;; In: HL = the first; D = how many; E = the bytes between them; B = the class; C = not 0 if each has the double of the
;;   class
;; Keeps: C, E, IX, IY
.proc InitializeBlocks
    PUSH BC
    PUSH DE
    LD C,EVENT_ROM
    LD DE,Kicked
    CALL Kernel::InitializeEvent
    POP DE
    PUSH DE
    LD D,0
    ADD HL,DE
    POP DE
    POP BC
    LD A,C
    OR A
    JR Z,IsReady
.if MODEL = 464
    LD A,B
    ADD A,A
    LD B,A
.else
    RLC B
.endif
    IsReady:
    DEC D
    JR NZ,InitializeBlocks
    RET
.endproc

;; ON SQ: calls a subroutine when a sound queue has room.
.proc OnSq
.if MODEL = 464
    CALL Statements::Expect
    .byte '('
.else
    CALL Statements::ExpectOpen
.endif
    CALL Arguments::GetByte
    PUSH AF
    CALL GetSoundBlock
    OR A
    JR NZ,ImproperArgument
.if MODEL = 464
    CALL Statements::Expect
    .byte ')'
.else
    CALL Statements::ExpectClose
.endif
    CALL SetRoutine
    POP AF
    PUSH HL
    EX DE,HL
    CALL Sound::ArmEvent
    POP HL
    RET
.endproc

;; In: A = a channel: 1, 2 or 4
;; Out: DE = the channel's block; A = 0, unless the channel is wrong
;; Keeps: BC, HL, IX, IY
.proc GetSoundBlock
    RRA
    LD DE,SoundBlocks
    RET C
    RRA
    LD DE,SoundBlocks+SOUND_BLOCK_SIZE
    RET C
    RRA
    LD DE,SoundBlocks+2*SOUND_BLOCK_SIZE
    RET C
    ; Falls into ImproperArgument.
.endproc

.proc ImproperArgument
.if MODEL = 464
    LD E,Error::IMPROPER_ARGUMENT
    JP Errors::Raise
.else
    JP Errors::RaiseImproperArgument
.endif
.endproc

;; AFTER: calls a subroutine once after a time.
.proc After
    CALL Arguments::GetPositive
    LD BC,0
    JR Every::Start
.endproc

;; EVERY: calls a subroutine again and again.
.proc Every
    CALL Arguments::GetPositive
    LD B,D
    LD C,E
    Start:
    PUSH DE
    PUSH BC
    CALL Statements::SkipComma
    LD DE,0                             ; timer 0
    CALL C,Arguments::GetInteger
    EX DE,HL
    CALL GetTimerBlock
    PUSH HL
    LD BC,TICKER_BLOCK_SIZE
    ADD HL,BC
    EX DE,HL
    CALL SetRoutine
    POP DE
    POP BC
    EX [SP],HL
    EX DE,HL                            ; HL = the timer's block, DE = the first time and BC = the times after it
    CALL Kernel::AddTicker
    POP HL
    RET
.endproc

;; REMAIN: stops a timer and gives the time that it had left.
;; Keeps: IY
.proc Remain
    CALL Values::GetInteger
    CALL GetTimerBlock
    CALL Kernel::DeleteTicker
    JR C,SetResult
    LD DE,0
    SetResult:
    EX DE,HL
    JP Values::SetInteger
.endproc

;; In: HL = a timer
;; Out: HL = its block
;; Keeps: DE, IX, IY
.proc GetTimerBlock
    LD A,H
    OR A
    JR NZ,ImproperArgument
    LD A,L
    CP TIMERS
    JR NC,ImproperArgument
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,L                             ; 9 times
    ADD A,A
    LD L,A
    LD BC,TimerBlocks
    ADD HL,BC
    RET
.endproc

;; Finds the NEXT of a FOR, past the loops within it.
;; In: HL = the text after the FOR's variable
;; Out: HL = what follows NEXT, or its variable in NEXT's list; DE = the FOR's line; <Statements::Line> = the NEXT's
.proc FindNext
    EX DE,HL
    CALL Statements::GetLine
    EX DE,HL
    DEC HL
    LD B,1
    Scan:
    LD C,Error::NEXT_MISSING
    CALL Program::FindStatement
    PUSH HL
    CALL Statements::GetNext
    CP Token::NEXT
    JR Z,IsNext
    POP HL
    CP Token::FOR
    JR NZ,Scan
    INC B
    JR Scan
    IsNext:
    POP AF
    EX DE,HL
    PUSH HL
    CALL Statements::GetLine
    EX [SP],HL
    CALL Statements::SetLine
    EX DE,HL
    DEC B                               ; one loop less is open
    JR Z,IsFound
    CALL Statements::GetNext
    JR Z,ListIsDone
    NextVariable:
    PUSH BC
    PUSH DE
    CALL Variables::GetOrMake
    POP DE
    POP BC
    CALL Statements::SkipComma
    JR NC,ListIsDone
    DJNZ NextVariable                   ; each further variable ends a loop too
    ListIsDone:
    DEC HL
    LD A,B
    OR A
    JR Z,IsFound
    EX DE,HL                            ; goes on after this NEXT
    CALL Statements::GetLine
    EX [SP],HL
    CALL Statements::SetLine
    POP HL
    EX DE,HL
    JR Scan
    IsFound:
    POP DE
    JP Statements::GetNext
.endproc

;; Finds the WEND of a WHILE, past the loops within it.
;; In: HL = the text after WHILE
;; Out: HL = what follows WEND; DE = its line
;; Keeps: IX, IY
.proc FindWend
    DEC HL
    EX DE,HL
    CALL Statements::GetLine
    EX DE,HL
    LD B,0
    IsWhile:
    INC B
    Scan:
    LD C,Error::WEND_MISSING
    CALL Program::FindStatement
    PUSH HL
    CALL Statements::GetNext
    POP HL
    CP Token::WHILE
    JR Z,IsWhile
    CP Token::WEND
    JR NZ,Scan
    DJNZ Scan
    CALL Statements::GetNext
    JP Statements::GetNext
.endproc

.endscope
