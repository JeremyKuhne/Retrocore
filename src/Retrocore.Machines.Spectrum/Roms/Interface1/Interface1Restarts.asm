; retrocore: style=strict

;; The restarts, the way between this ROM and the Spectrum's, and what happens with an error of the Spectrum's ROM.
;;
;; The hardware puts this ROM in the Spectrum's place when the Z80 fetches an instruction at $0008 or $1708, and takes
;; it out again after the one at $0700. So the Spectrum's `RST $08`, which reports an error, comes here first.

;; Goes back to the Spectrum's ROM, to the address that is on the stack below this restart's own.
.proc ReturnToMainRom
    POP HL                              ; this restart's return address isn't needed
    LD [IY+InterfaceFlags-ErrorNumber],0 ; the statement is done with
    JP LeaveRom                         ; to a RET at an address that takes this ROM out
.endproc

;; Where the Spectrum's ROM comes in, by its `RST $08`: with an error or a hook code after it, or when it calls a
;; channel of this ROM. <MainRomCall> comes back here too.
;;
;; The first instruction is the Spectrum's ROM's too, so it does no harm there.
;; See: <HandleEntry>
.proc Entry08
    LD HL,[TextPointer]
    POP HL                              ; HL = where it was called from
    PUSH HL
    JP HandleEntry
.endproc

;; Calls a routine in the Spectrum's ROM. Its address follows the `RST $10`; the macro <CallMain> makes both.
;; Keeps: AF, BC, DE, HL (on the way there and back)
;; Also: CALBAS (SPECMD)
.proc CallMainRoutine
    LD [CallHl],HL
    POP HL                              ; HL = where the routine's address is
    PUSH DE
    JR CallMainWithHl
    .res 1,$FF                          ; not used
.endproc

;; Tells whether a statement runs or its syntax is checked.
;; Out: zero = the syntax is checked
;; Keeps: A, BC, DE, HL
.proc IsRunning
    BIT RUNNING,[IY+Flags-ErrorNumber]
    RET
    .res 3,$FF                          ; not used
.endproc

;; Reports an error of this ROM, an <Interface1Error>, whose code follows the `RST $20`. It doesn't return.
;; Also: SH_ERR (SPECMD)
.proc ReportShadowError
    RST $18
    JR Z,ReportInMainRom                ; the line has the error: the editor shows a ? in it
    JR RunningError
    .res 3,$FF                          ; not used
.endproc

;; Has the Spectrum's ROM report the error in <ErrorNumber>. It doesn't return.
;; Also: ROMERR (SPECMD)
.proc GiveBackError
    RES MODE_CHANGED,[IY+ScreenFlags-ErrorNumber]
    JR GiveBack
    .res 2,$FF                          ; not used
.endproc

;; Makes the interface's system variables, if they aren't there.
;; See: <InsertVariables>
.proc MakeVariables
    JP InsertVariables
    .res 5,$FF                          ; not used
.endproc

;; The interrupt, while this ROM is in: does nothing.
.proc IgnoreInterrupt
    EI
    RET
.endproc

;; Goes on with an error of this ROM's while a program runs.
.proc RunningError
    CALL GiveToProgram                  ; a program may take it
    JP ReportError
.endproc

;; Goes on with an error for the Spectrum's ROM: closes what this ROM has open for a moment, and stops the motors.
.proc GiveBack
    RST $18
    JR Z,ReportInMainRom                ; the syntax has nothing to close
    WhileRunning:
    CALL GiveToProgram                  ; a program may take it
    CALL CloseTemporaryChannels
    BIT JUST_CREATED,[IY+InterfaceFlags-ErrorNumber]
    JR Z,ReportInMainRom                ; no such program is loading
    BIT LOADING,[IY+InterfaceFlags-ErrorNumber]
    JR Z,ReportInMainRom                ; none is loading
    LD A,[IY]
    CP ErrorCode::BREAK_INTO_PROGRAM
    JR NZ,ReportInMainRom               ; another error than BREAK
    LD HL,0                             ; BREAK, while a program that starts itself loads, starts the computer again
    PUSH HL
    RST 0
    .res 5,$FF                          ; not used
.endproc

;; The interrupt that nothing in a Spectrum makes, while this ROM is in.
.proc IgnoreNmi
    RETN
.endproc

;; Leaves an error to the Spectrum's ROM, as its own restart would.
.proc ReportInMainRom
    LD HL,[TextPointer]
    LD [ErrorPosition],HL
    LD SP,[ErrorStack]                  ; this empties the stack
    LD HL,MainRom::ClearCalculator      ; which goes to the address at the stack's top
    PUSH HL
    RST 0
.endproc

;; Goes to the program's own routine, if it has asked for errors: to the address that <ErrorStack> points to, with the
;; Spectrum's ROM in.
;; In: InterfaceFlags = with <TAKES_ERRORS> set for that
.proc GiveToProgram
    BIT TAKES_ERRORS,[IY+InterfaceFlags-ErrorNumber]
    RET Z
    LD SP,[ErrorStack]
    RST 0
.endproc

;; Goes on with <CallMain>: puts the address in <MainRomCall>, which calls it.
;;
;; The stack gets, from its top: the address of <MainRomCall>, $0008, which brings this ROM back, and 0, by which
;; <HandleEntry> knows that it was this.
;; In: HL = where the address is; DE = on the stack
.proc CallMainWithHl
    LD E,[HL]
    INC HL
    LD D,[HL]
    LD [CallAddress],DE
    INC HL
    EX [SP],HL                          ; on the stack, where to go on after the address
    EX DE,HL                            ; DE as it was
    LD HL,0                             ; a return address that no call has
    PUSH HL
    LD HL,8                             ; to <Entry08>
    PUSH HL
    LD HL,MainRomCall
    PUSH HL
    JP LeaveRom
.endproc

;; Finds out why <Entry08> was called: a routine of the Spectrum's ROM is done, a character for a channel, or an error.
;; In: HL = the return address, which is on the stack too
.proc HandleEntry
    PUSH AF
    LD A,H
    OR L
    JR NZ,NotReturn

    ; It is from <CallMain>, with the routine's HL in <CallHl>.
    POP AF
    POP HL                              ; the 0
    LD HL,[CallHl]
    RET
    NotReturn:
    PUSH DE
    LD DE,MainRom::PrintDigitCall+7     ; where the Spectrum's ROM calls a channel's routine from
    SBC HL,DE
    POP DE
    JR NZ,Error                         ; an error

    ; It is a channel, whose own addresses are 5 bytes after those that the Spectrum's ROM has read.
    POP AF
    LD HL,LeaveRom                      ; the routine returns through this
    PUSH HL
    LD HL,4
    ADD HL,DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    JP [HL]
    Error:
    RST $30                             ; the first error makes the system variables
    LD A,1
    OUT [LinePort],A                    ; the network's line rests
    LD A,CONTROL_IDLE
    OUT [ControlPort],A                 ; and so does the serial port's
    POP AF
    POP HL                              ; HL = where the error's code is, in the Spectrum's ROM or in a program
    PUSH AF
    CallMain MainRom::AdvanceText+7     ; A = the code
    LD [ErrorNumber],A
    CP ErrorCode::OK
    JR NZ,TakeError

    ; The program is finished, or a command is. The first RUN after the computer's start looks for a program in drive 1.
    BIT JUST_CREATED,[IY+InterfaceFlags-ErrorNumber]
    JR Z,Finished                       ; the variables aren't new
    BIT 7,[IY+LineNumber+1-ErrorNumber]
    JR Z,Finished                       ; a program's line has ended, not a command
    LD HL,[EditLine]
    LD A,[HL]
    CP Token::RUN
    JP Z,LoadRun
    Finished:
    RST $20
    .byte Interface1Error::PROGRAM_FINISHED
.endproc

;; Looks at an error or a hook code: this ROM knows more of statements than the Spectrum's.
;; In: A = the code; HL = the code's address; SP = where the caller's AF is
.proc TakeError
    SUB FIRST_HOOK_CODE
    JP NC,RunHookCode
    CP (ErrorCode::NONSENSE - FIRST_HOOK_CODE) & $FF
    JR Z,LookAtStatement
    CP (ErrorCode::INVALID_FILE_NAME - FIRST_HOOK_CODE) & $FF
    JR Z,LookAtStatement
    CP (ErrorCode::INVALID_STREAM - FIRST_HOOK_CODE) & $FF
    JP NZ,GiveBackError                 ; any other error is the Spectrum's ROM's
    LookAtStatement:
    LD HL,[TextPointer]
    LD [StatementText],HL
    POP AF
    BIT INPUT_MODE,[IY+AssignmentFlags-ErrorNumber]
    JP NZ,GiveBackError                 ; an error in INPUT isn't a statement's
    BIT HAS_STATEMENT,[IY+InterfaceFlags-ErrorNumber]
    JP NZ,GiveBackError                 ; the statement has been here already
    SET HAS_STATEMENT,[IY+InterfaceFlags-ErrorNumber]
.endproc
