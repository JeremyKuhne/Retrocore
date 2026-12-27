; retrocore: style=strict

;; FOR and NEXT, IF, GOTO and GOSUB, WHILE and WEND, and ON with a list.
;;
;; The loops and subroutines have frames in <Memory::Stack>, with their size at the end, by which they are told apart:
;; <ForInteger> and <ForReal>, <While>, and <Return>. A frame is found again from the top of the stack, and all
;; that lie above it go away with it.

.scope Loops continued

;; FOR: starts a loop. It looks for the loop's NEXT first, and then acts as if it had come to that without a step.
.proc For
    CALL Variables::GetSimple
    PUSH HL
    PUSH BC                             ; the variable's type
    PUSH DE                             ; and its address
    CALL Events::FindNext
    LD [NextText],HL
    PUSH DE                             ; FOR's line, while <Statements::Line> is NEXT's
    PUSH HL
    EX DE,HL
    CALL FindFor
.if MODEL = 464
    CALL Z,Memory::Release::SetPointer  ; the loop is there already: it starts again
.else
    CALL Z,Memory::SetStack             ; the loop is there already: it starts again
.endif
    POP HL
    CALL Statements::TestEnd
    LD DE,0
    CALL NC,Variables::GetOrMake        ; the variable that NEXT names
    LD B,H
    LD C,L
    POP HL
    EX [SP],HL                          ; HL = FOR's variable
    LD A,D
    OR E
    CALL NZ,Helpers::CompareDe
    JP NZ,UnexpectedNext                ; NEXT names another one
    EX DE,HL
    CALL Statements::GetLine
    EX [SP],HL
    CALL Statements::SetLine            ; FOR's line again, and NEXT's goes on the stack
    POP HL
    POP AF
    EX [SP],HL
    PUSH DE
    PUSH BC
    PUSH HL
    LD BC,ForReal::SIZE<<8|Type::REAL
    CP C
    JR Z,HasType
    LD BC,ForInteger::SIZE<<8|Type::INTEGER
    CP C
.if MODEL = 464
    JR Z,HasType
    LD E,Error::TYPE_MISMATCH
    JP Errors::Raise
.else
    LD A,Error::TYPE_MISMATCH
    JP NZ,Errors::Raise
.endif
    HasType:
    LD A,B
    CALL Memory::Allocate               ; HL = the new frame
    LD [HL],E                           ; the variable's address
    INC HL
    LD [HL],D
    INC HL
    EX [SP],HL
.if MODEL = 464
    CALL Statements::Expect
    .byte Token::EQUAL
.else
    CALL Statements::ExpectEqual
.endif
    CALL Expressions::Evaluate
    LD A,C
    CALL Values::ConvertTo
    PUSH HL
    LD HL,Start
    CALL Values::Store
    POP HL
    CALL Statements::Expect
    .byte Token::TO
    CALL Expressions::Evaluate
    EX [SP],HL
    LD A,C
    CALL Values::ConvertTo
    CALL Values::Store                  ; the end value
    EX DE,HL
    EX [SP],HL
    EX DE,HL
    LD HL,1
    CALL Values::SetInteger
    EX DE,HL
    LD A,[HL]
    CP Token::STEP
    JR NZ,HasStep
    CALL Statements::GetNext
    CALL Expressions::Evaluate
    HasStep:
    LD A,C
    CALL Values::ConvertTo
    EX [SP],HL
    CALL Values::Store                  ; the step
    CALL Numbers::GetSign
    EX DE,HL
    LD [HL],A                           ; and its sign
    INC HL
    EX DE,HL
    POP HL
    CALL Statements::ExpectEnd
    EX DE,HL
    LD [HL],E                           ; the body's place
    INC HL
    LD [HL],D
    INC HL
    EX DE,HL
    CALL Statements::GetLine
    EX DE,HL
    LD [HL],E                           ; and its line
    INC HL
    LD [HL],D
    INC HL
    POP DE
    LD [HL],E                           ; what follows the variable of NEXT
    INC HL
    LD [HL],D
    INC HL
    LD DE,[NextText]
    LD [HL],E                           ; and the variable's place
    INC HL
    LD [HL],D
    INC HL
    LD [HL],B
    POP DE                              ; DE = the variable
    LD HL,Start
    CALL Values::Copy
    XOR A
    LD [IsNext],A
    POP HL                              ; NEXT's line
    CALL Statements::SetLine
    LD HL,[NextText]
    JR Next::Loop
.endproc

.if MODEL = 464

.proc UnexpectedNext
    LD E,Error::UNEXPECTED_NEXT
    JP Errors::Raise
.endproc

.else

.proc UnexpectedNext
    CALL Errors::RaiseInline
    .byte Error::UNEXPECTED_NEXT
.endproc

.endif

;; NEXT: goes on with its loops, or ends them.
.proc Next
    LD A,$FF
    LD [IsNext],A
    Loop:
    EX DE,HL
    CALL FindFor
    JR NZ,UnexpectedNext
    EX DE,HL
.if MODEL = 464
    CALL Memory::Release::SetPointer    ; the frames above it go away
.else
    CALL Memory::SetStack               ; the frames above it go away
.endif
    EX DE,HL
    PUSH HL
    CALL Step
    JR Z,IsDone
    POP AF
    INC HL
    LD E,[HL]                           ; the body's place
    INC HL
    LD D,[HL]
    INC HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    CALL Statements::SetLine
    EX DE,HL
    RET
    IsDone:
    LD BC,ForInteger::AFTER_NEXT-ForInteger::STEP_SIGN
    ADD HL,BC
    LD E,[HL]
    INC HL
    LD D,[HL]
    POP HL
.if MODEL = 464
    CALL Memory::Release::SetPointer    ; the frame goes away
.else
    CALL Memory::SetStack               ; the frame goes away
.endif
    EX DE,HL
    CALL Statements::SkipComma          ; NEXT may have more variables
    JR C,Loop
    RET
.endproc

;; Finds a loop's frame.
;; In: DE = the place of NEXT's variable
;; Out: zero set and HL = the frame, DE = its end and A = its size; or zero clear if there is none before a GOSUB
;; Keeps: C, IX, IY
.proc FindFor
    LD HL,[Memory::StackPointer]
    Next:
    PUSH HL
    DEC HL
    LD B,[HL]
    INC HL
    LD A,L
    SUB B
    LD L,A
    SBC A,A
    ADD A,H
    LD H,A
    EX [SP],HL
    LD A,B
    CP While::SIZE
.if MODEL = 464
    JR Z,IsOther
    CP ForInteger::SIZE
    JR Z,Compare
    CP ForReal::SIZE
    JR NZ,Return                        ; a GOSUB, or the stack's start
.else
    JR C,Return
    JR NZ,Compare                       ; goes on there for a WHILE as well, whose address never is the same
.endif
    Compare:
    PUSH HL
    DEC HL
    DEC HL
    LD A,[HL]
    DEC HL
    LD L,[HL]
    LD H,A
    CALL Helpers::CompareDe
    POP HL
    JR NZ,IsOther
    Return:
    EX DE,HL
    POP HL
    LD A,B
    RET
    IsOther:
    POP HL
    JR Next
.endproc

;; Adds a loop's step to its variable, unless <IsNext> is 0, and finds if the loop is at its end.
;; In: HL = the frame; A = its size
;; Out: zero = set at the end; HL = the frame's step sign
.proc Step
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
.if MODEL = 464
    CP ForInteger::SIZE
    JR Z,Integer
    PUSH HL
.else
    PUSH HL
    CP ForInteger::SIZE
    JR Z,Integer
.endif
    LD BC,Type::REAL
    LD A,C
    EX DE,HL
    CALL Values::Load
    POP HL
    LD A,[IsNext]
    OR A
    JR Z,CompareReal
    PUSH HL
    ADD HL,BC                           ; HL = the step
    CALL Numbers::Add
    POP HL
    PUSH HL
    DEC HL
    LD D,[HL]
    DEC HL
    LD E,[HL]
    EX DE,HL
    CALL Values::Store
    POP HL
    CompareReal:
    PUSH HL
    LD C,5
    CALL Numbers::Compare
    POP HL
    LD BC,2*Type::REAL
    ADD HL,BC
    SUB [HL]
    RET
    Integer:
.if MODEL = 464
    PUSH HL
.endif
    EX DE,HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    LD A,[IsNext]
    OR A
    JR Z,CompareInteger
    EX [SP],HL
    PUSH HL
    INC HL
    INC HL                              ; HL = the step
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
.if MODEL = 464
    CALL Math::AddIntegers
    LD E,Error::OVERFLOW
.else
    CALL Integers::AddIntegers
    LD A,Error::OVERFLOW
.endif
    JP NC,Errors::Raise
    EX DE,HL
    POP HL
    EX [SP],HL
    LD [HL],D                           ; the new value goes to the variable
    DEC HL
    LD [HL],E
    CompareInteger:
    POP HL
    LD A,[HL]
    INC HL
    PUSH HL
    LD H,[HL]
    LD L,A
    EX DE,HL
.if MODEL = 464
    CALL Math::CompareIntegers
.else
    CALL Integers::CompareIntegers
.endif
    POP HL
    INC HL
    INC HL
    INC HL
    SUB [HL]                            ; the comparison gives the step's sign when the loop is over
    RET
.endproc

;; IF: goes on after THEN, or after ELSE if the condition is 0.
.proc If
    CALL Expressions::Evaluate
    CP Token::GO_TO
    JR Z,Test
    CALL Statements::Expect
    .byte Token::THEN
    Test:
.if MODEL = 464
    PUSH HL
    CALL Numbers::GetSign
    POP HL
.else
    CALL Numbers::GetSign
.endif
    CALL Z,Program::SkipToElse          ; to ELSE, or to the end of the line
    RET Z
    CALL Statements::TestEnd
    RET C
    CP Code::LINE_NUMBER
    JR Z,GoTo
    CP Code::LINE_ADDRESS
    JP NZ,Statements::RunStatement
    ; Falls into GoTo.
.endproc

;; GO TO: goes on with another line.
;; Out: HL = where the program goes on; on the 664 and 6128 zero clear if more follows, which is an error
;; Keeps: IX, IY
.proc GoTo
    CALL Program::GetLineAddress
.if MODEL != 464
    RET NZ
.endif
    EX DE,HL
    RET
.endproc

;; GO SUB: calls a subroutine.
;; Keeps: IX, IY
.proc GoSub
    CALL Program::GetLineAddress
.if MODEL = 464
    CALL Program::SkipStatement
.else
    RET NZ
    ;; Goes to the line at DE, and comes back to HL.
    Call:
.endif
    EX DE,HL
    LD C,ReturnKind::GOSUB
    ; Falls into PushReturn.
.endproc

;; Makes a <Return> frame.
;; In: C = the kind; DE = where RETURN goes back
;; Keeps: BC, HL, IX, IY
.proc PushReturn
    PUSH HL
    LD A,Return::SIZE
    CALL Memory::Allocate
    LD [HL],C
    INC HL
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    EX DE,HL
    CALL Statements::GetLine
    EX DE,HL
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    LD [HL],Return::SIZE
.if MODEL != 464
    INC HL
    CALL Memory::SetStack
.endif
    POP HL
    RET
.endproc

;; RETURN: goes back from a subroutine, or from the routine of an event.
.proc ReturnStatement
    RET NZ
    CALL FindReturn
.if MODEL = 464
    CALL Memory::Release::SetPointer
.else
    CALL Memory::SetStack
.endif
    LD C,[HL]
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    CALL Statements::SetLine
    EX DE,HL
    LD A,C
    CP ReturnKind::EVENT
    RET C
    JP Z,Events::ReturnFromEvent
    JP Events::ReturnFromBreak
.endproc

;; Finds the frame of the last GOSUB.
;; Out: HL = the frame
;; Keeps: BC, DE, IX, IY
.proc FindReturn
    LD HL,[Memory::StackPointer]
    Next:
    DEC HL
    LD A,[HL]
    PUSH AF
    LD A,L
    SUB [HL]
    LD L,A
    SBC A,A
    ADD A,H
    LD H,A
    INC HL
    POP AF
    CP Return::SIZE
    RET Z
    OR A                                ; the stack's first byte is 0
    JR NZ,Next
.if MODEL = 464
    LD E,Error::UNEXPECTED_RETURN
    JP Errors::Raise
.else
    CALL Errors::RaiseInline
    .byte Error::UNEXPECTED_RETURN
.endif
.endproc

;; WHILE: runs a loop as long as a condition isn't 0.
.proc WhileStatement
    PUSH HL
    CALL Events::FindWend               ; HL = what follows WEND
    PUSH HL
    EX DE,HL
    LD [WendLine],HL
    CALL FindWhile
.if MODEL = 464
    CALL Z,Memory::Release::SetPointer  ; the loop is there already
.else
    CALL Z,Memory::SetStack             ; the loop is there already
.endif
    LD A,While::SIZE
    CALL Memory::Allocate
    EX DE,HL
    CALL Statements::GetLine
    EX DE,HL
    LD [HL],E                           ; WHILE's line
    INC HL
    LD [HL],D
    INC HL
    POP DE
    LD [HL],E                           ; what follows WEND
    INC HL
    LD [HL],D
    INC HL
    EX DE,HL
    EX [SP],HL
    EX DE,HL
    LD [HL],E                           ; and the condition
    INC HL
    LD [HL],D
    INC HL
    LD [HL],While::SIZE
.if MODEL != 464
    INC HL
    CALL Memory::SetStack
.endif
    EX DE,HL
    POP DE
    JR Wend::Test
.endproc

;; WEND: goes back to the condition of its loop.
;; Keeps: BC
.proc Wend
    RET NZ
    EX DE,HL
    CALL FindWhile
.if MODEL = 464
    LD E,Error::UNEXPECTED_WEND
.else
    LD A,Error::UNEXPECTED_WEND
.endif
    JP NZ,Errors::Raise
    PUSH HL
    LD DE,While::SIZE                   ; the frames above it go away
    ADD HL,DE
.if MODEL = 464
    CALL Memory::Release::SetPointer
.else
    CALL Memory::SetStack
.endif
    CALL Statements::GetLine
    LD [WendLine],HL
    POP HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    EX DE,HL
    CALL Statements::SetLine            ; WHILE's line
    EX DE,HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    Test:
    PUSH DE
    CALL Expressions::Evaluate
.if MODEL = 464
    PUSH HL
    CALL Numbers::GetSign
    POP HL
.else
    CALL Numbers::GetSign
.endif
    POP DE
    RET NZ                              ; the loop goes on
    LD HL,[WendLine]
    CALL Statements::SetLine
    LD A,While::SIZE
    CALL Memory::Release
.if MODEL != 464
    CALL Memory::SetStack
.endif
    EX DE,HL
    RET
.endproc

;; Finds the frame of a WHILE.
;; In: DE = what follows its WEND
;; Out: zero = set and HL = the frame; zero = clear if there is none before a GOSUB
;; Keeps: BC, DE, IX, IY
.proc FindWhile
    LD HL,[Memory::StackPointer]
    Next:
    DEC HL
    PUSH HL
    LD A,L
    SUB [HL]
    LD L,A
    SBC A,A
    ADD A,H
    LD H,A
    INC HL
    EX [SP],HL
    LD A,[HL]
.if MODEL = 464
    CP ForInteger::SIZE
    JR Z,IsOther
    CP ForReal::SIZE
    JR Z,IsOther
    CP While::SIZE
    JR NZ,Return
.else
    CP While::SIZE
    JR C,Return
    JR NZ,IsOther
.endif
    DEC HL
    DEC HL
    DEC HL
    LD A,[HL]
    DEC HL
    LD L,[HL]
    LD H,A
    CALL Helpers::CompareDe
    JR NZ,IsOther
    Return:
    POP HL
    RET
    IsOther:
    POP HL
    JR Next
.endproc

.if MODEL = 464

;; ON: goes to one of several lines, or calls it; ON ERROR GO TO is here too.
.proc On
    CP Token::ERROR
    JP Z,Errors::OnErrorGoTo
    CALL Arguments::GetByte
    LD C,A
    LD B,[HL]
    LD A,B
    CP Token::GO_TO
    JR Z,Next
    CALL Statements::Expect
    .byte Token::GO_SUB
    DEC HL
    Next:
    DEC C
    LD A,B
    JP Z,Statements::RunStatement
    CALL Statements::GetNext            ; not this one
    CALL Arguments::GetLineNumber
    CP ','
    JR Z,Next
    RET
.endproc

.else

;; ON: goes to one of several lines, or calls it; ON ERROR GO TO is here too.
.proc On
    CP Token::ERROR
    JP Z,Errors::OnErrorGoTo
    CALL Arguments::GetByte
    LD C,A
    LD A,[HL]
    CP Token::GO_TO
    PUSH AF
    JR Z,IsKnown
    CALL Statements::Expect
    .byte Token::GO_SUB
    DEC HL
    IsKnown:
    CALL Statements::GetNext
    Next:
    DEC C
    JR Z,IsFound
    CALL Arguments::GetLineNumber       ; not this one
    CALL Statements::SkipComma
    JR C,Next
    POP AF
    RET
    IsFound:
    CALL Program::GetLineAddress
    CALL NZ,Program::SkipStatement      ; the rest of the lines
    POP AF
    JP NZ,GoSub::Call
    EX DE,HL
    RET
.endproc

.endif

.endscope
