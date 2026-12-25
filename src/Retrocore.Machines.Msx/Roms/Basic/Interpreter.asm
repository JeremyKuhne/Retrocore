; retrocore: style=strict

;; Looks up the stack for a FOR's entry.
;;
;; An entry is, from its lowest address, the token of FOR, the loop variable's address, the text of the NEXT, the type
;; and the sign of the step, the step, the limit, the FOR's line and the end of the FOR's text: 25 bytes.
;;
;; In: DE = the loop variable's address, or 0 for any FOR
;; Out: zero = set if there is one, HL = the byte after its variable's address, BC = 22, the bytes from there to the
;;   next entry; else A = the other entry's token, HL = the byte after it
;; Entry: AtHl = looks from HL
;; Also: FNDFOR (GWBAS)
.proc FindFor
    LD HL,4
    ADD HL,SP
    AtHl:
    LD A,[HL]
    INC HL

    ;; Also: STKSRC (GWBAS)
    MatchFor:
    CP TOKEN_FOR                        ; the FOR token
    RET NZ                              ; any other entry ends the search
    LD C,[HL]                           ; BC = the loop variable's address
    INC HL
    LD B,[HL]
    INC HL
    PUSH HL
    LD H,B
    LD L,C
    LD A,D                              ; DE = 0 matches any FOR
    OR E
    EX DE,HL                            ; DE = this loop's variable
    JR Z,DropFrame
    EX DE,HL
    RST $20                             ; zero when it is the variable in DE

    ;; Also: POPGOF (GWBAS)
    DropFrame:
    LD BC,22                            ; from here to the next entry
    POP HL
    RET Z                               ; found
    ADD HL,BC
    JR AtHl
.endproc

;; TODO InpFunction
.proc InpFunction
    CALL ConvertToAddress
    LD B,H
    LD C,L
    IN A,[C]
    JP ReturnByte
.endproc

;; Reads the two arguments of OUT and WAIT.
;; In: HL = the text
;; Out: BC = the port, A = the byte, HL = the text after them
;; Errors: Type mismatch, Overflow, Illegal function call, Syntax error
.proc ReadPortAndByte
    CALL EvaluateAddress
    PUSH DE
    RST $08                             ; CheckNextCharacter
    .byte ','
    CALL EvaluateByte
    POP BC
    RET
.endproc

;; TODO OutStatement
.proc OutStatement
    CALL ReadPortAndByte
    OUT [C],A
    RET
.endproc

;; TODO WaitStatement
.proc WaitStatement
    CALL ReadPortAndByte
    PUSH BC
    PUSH AF
    LD E,0
    DEC HL
    RST $10                             ; GetNextCharacter
    JR Z,HaveInverted
    RST $08                             ; CheckNextCharacter
    .byte ','
    CALL EvaluateByte
    HaveInverted:
    POP AF
    LD D,A
    POP BC
    Loop:
    CALL Bios::CheckBreakRunning
    IN A,[C]
    XOR E
    AND D
    JR Z,Loop
    RET
.endproc

;; Ends the program at the end of its text.
.proc EndProgramRun
    CALL HookProgramEnd
.endproc

;; Ends a run that has gone past the program's last line, with a No RESUME error (19) if an ON ERROR handler
;; is still running.
;; Also: PRGEND (GWBAS)
.proc EndOfProgram
    LD HL,[CurrentLine]
    LD A,H
    AND L
    INC A                               ; zero in direct mode, line $FFFF
    JR Z,Finish
    LD A,[InErrorHandler]               ; nonzero while a handler runs
    OR A
    LD E,ERROR_NO_RESUME                ; No RESUME
    JR NZ,ReportError

    ; Nothing reaches this jump.
    Finish:
    JP FinishStop
.endproc

;; Reports a Syntax error in a DATA statement against the DATA line (<DataLine>), not the line `READ` is on.
;;
;; Remarks: `READ` in PrintInput.asm jumps here when the DATA item is wrong.
;; Also: DATSNE (GWBAS)
.proc DataSyntaxError
    LD HL,[DataLine]
    LD [CurrentLine],HL                 ; report the error against the DATA line
.endproc

;; Reports a Syntax error (2) through <ReportError>.
;; Also: SNERR (GWBAS)
.proc SyntaxError
    LD E,ERROR_SYNTAX
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Reports a division by zero.
;; Also: DV0ERR (GWBAS)
.proc DivisionByZeroError
    LD E,ERROR_DIVISION_BY_ZERO
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Reports a NEXT with no FOR.
;; Also: NFERR (GWBAS)
.proc NextWithoutForError
    LD E,ERROR_NEXT_WITHOUT_FOR
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Reports a Duplicate Definition error (10) through <ReportError>.
;; Also: DDERR (GWBAS)
.proc DuplicateDefinitionError
    LD E,$0A
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Reports an Undefined user function error (18) through <ReportError>.
;; Also: UFERR (GWBAS)
.proc UndefinedUserFunction
    LD E,ERROR_UNDEFINED_USER_FUNCTION
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Reports a RESUME outside an error's handler.
;; Also: RWERR (GWBAS)
.proc ResumeWithoutError
    LD E,ERROR_RESUME_WITHOUT_ERROR
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Reports a number too large.
;; Also: OVERR (GWBAS)
.proc OverflowError
    LD E,ERROR_OVERFLOW
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Reports an operator with nothing after it.
;; Also: MOERR (GWBAS)
.proc MissingOperandError
    LD E,ERROR_MISSING_OPERAND
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Reports a Type mismatch error (13) through <ReportError>.
;; Also: TMERR (GWBAS)
.proc TypeMismatchError
    LD E,ERROR_TYPE_MISMATCH
.endproc

;; Reports the error whose code is in E: hands it to the program's own error routine when one is set, and otherwise
;; records its line for ERL, resets the stack and goes on in <<ReportOrTrap>>.
;;
;; An error in <ValFunction> leaves a zero after <ValFunction>'s string; <ReportError> puts the byte back
;; (<ValAddress>, <ValCharacter>). TEXT, TELCOM, ADDRSS, SCHEDL and the menu catch errors by setting <CurrentLine>,
;; which <ReportError> jumps to with E still the code; BASIC sets it too while CLOAD reads the tape and while EDIT
;; runs. In a program, the line becomes the current line (<DotLine>) for <ListStatement> . and EDIT .
;;
;; In: E = the error code
;; Entry: HandlerReturn = skips <ValFunction>'s byte, <CurrentLine> and the setting of <ErrorLine> and DotLine,
;;   RestoreStack = resets the stack and goes on at BC instead of <ReportOrTrap>
.proc ReportError
    CALL HookError
    XOR A
    LD [LoadFlags],A                    ; end any MERGE
    LD HL,[ValAddress]                  ; the byte VAL zeroed, if VAL was running
    LD A,H
    OR L
    JR Z,ErrorKept
    LD A,[ValCharacter]                 ; put it back
    LD [HL],A
    LD HL,0
    LD [ValAddress],HL
    ErrorKept:
    EI
    LD HL,[CurrentLine]
    LD [ErrorLine],HL                   ; the line ERL returns
    LD A,H
    AND L
    INC A                               ; zero in direct mode, line $FFFF
    JR Z,HandlerReturn
    LD [DotLine],HL

    ;; Also: ERRESM (GWBAS)
    HandlerReturn:
    LD BC,ReportOrTrap                  ; where ReportError::RestoreStack goes on
    JR WarmStart::RestoreStack
.endproc

;; Goes to the prompt with the stack as at the last statement's start, for the break keys and <InitializeScreen>.
.proc WarmStart
    LD BC,ShowReady
    RestoreStack:
    LD HL,[SavedStack]                  ; the stack as it was at the statement's start
    JP SetStack
.endproc

;; Records the error for ERR, RESUME and CONT, then runs the ON ERROR GOTO handler, or prints the error's
;; message and returns to command level.
;;
;; Remarks: Entered on the stack that <SetStack> has reset. A handler takes the error unless one is running already
;; (<InErrorHandler>), when the error is fatal. Otherwise the message is found in <ErrorMessages> by counting its zero
;; bytes: codes 1 to 30 are the general errors, codes 50 to 67 the disk errors, which follow them in the table, and
;; any other code is Unprintable error (21).
;;
;; In: E = the error code
;; Also: ERRMOR (GWBAS)
.proc ReportOrTrap
    POP BC                              ; the zero word SetStack left
    LD A,E
    LD C,E                              ; C keeps the code
    LD [ErrorNumber],A                  ; the code ERR returns
    LD HL,[SavedText]                   ; the failing statement
    LD [ErrorText],HL                   ; where RESUME restarts
    EX DE,HL
    LD HL,[ErrorLine]
    LD A,H
    AND L
    INC A                               ; zero in direct mode, line $FFFF
    JR Z,HasHandler
    LD [OldLine],HL                     ; where CONT goes on
    EX DE,HL
    LD [OldText],HL

    ;; Also: NTMDCN (GWBAS)
    HasHandler:
    LD HL,[OnErrorLine]                 ; the ON ERROR GOTO line, 0 if none
    LD A,H
    OR L
    EX DE,HL                            ; DE = the handler line
    LD HL,InErrorHandler
    JR Z,PrintError
    AND [HL]
    JR NZ,PrintError
    DEC [HL]                            ; InErrorHandler = $FF: the handler runs
    EX DE,HL
    JP NextStatement::NextLine          ; run the handler line

    ;; Also: NOTRAP (GWBAS)
    PrintError:
    XOR A
    LD [HL],A                           ; no handler runs
    LD E,C                              ; E = the error code
    CALL StartNewLine                   ; start a new line if needed
    LD HL,ErrorMessages
    CALL HookShowError
    LD A,E
    CP ERROR_FILE_NOT_OPEN+1            ; past the last code
    JR NC,Unprintable
    CP ERROR_FIELD_OVERFLOW             ; a disk error
    JR NC,DiskMessage
    CP ERROR_LINE_BUFFER_OVERFLOW+1     ; a general error
    JR C,NextMessage

    ;; Also: UPERR (GWBAS)
    Unprintable:
    LD A,ERROR_UNPRINTABLE+ERROR_FIELD_OVERFLOW-ERROR_LINE_BUFFER_OVERFLOW-1 ; 23, Unprintable error, once less the 24 below

    ;; Also: NTDER2 (GWBAS)
    DiskMessage:
    SUB ERROR_FIELD_OVERFLOW-ERROR_LINE_BUFFER_OVERFLOW-1 ; the messages from 50 on follow those to 25
    LD E,A

    ;; Also: LEPSKP (GWBAS)
    NextMessage:
    CALL RemStatement                   ; HL = the next zero byte
    INC HL
    DEC E
    JR NZ,NextMessage
    PUSH HL                             ; under it, the error's line
    LD HL,[ErrorLine]
    EX [SP],HL
    Show:
    CALL HookErrorShown
    PUSH HL
    CALL Bios::TextScreen
    POP HL
.endproc

;; Prints the message at HL, then " in " and the error's line unless in direct mode, then Ok.
;;
;; Remarks: The error's line number is on the stack's top. A message that starts with a question mark is a gap in
;; <ErrorMessages>, printed as Unprintable error instead. Line $FFFE marks an error during <Initialize>: BASIC then
;; returns to CP/M through <ExitToCpm>.
;;
;; In: HL = the message
;; Also: ERRFIN (GWBAS)
.proc ReportMessage
    LD A,[HL]
    CP '?'                              ; a gap in ErrorMessages
    JR NZ,Ring
    POP HL
    LD HL,ErrorMessages
    JR ReportOrTrap::Unprintable
    Ring:
    LD A,CHAR_BELL
    RST $18                             ; PrintCharacter

    ;; Also: ERRFN1 (GWBAS)
    PrintAndLine:
    CALL PrintText                      ; print the message
    POP HL                              ; HL = the error's line
    LD A,H
    AND L
    INC A                               ; zero in direct mode, line $FFFF
    CALL NZ,PrintInLineNumber           ; print " in " and the line
    .byte $3E                           ; LD A,n: skips the next byte
.endproc

;; Drops the zero word <SetStack> left and goes to <ReadyForCommand>.
;; Also: STPRDY (GWBAS)
.proc ShowReady
    POP BC
.endproc

;; Finishes any printer and file output, prints Ok and enters <CommandLoop>, editing the line of a Syntax error.
;;
;; Remarks: The CALL that prints Ok is CALL $0000, a CP/M warm boot, until <LayOutMemory> stores <PrintText>'s address
;;   in <ReadyForCommand::PrintOkCall>. After a Syntax error in a program line, <EditErrorLine> starts EDIT on that
;;   line.
;; Also: READY (GWBAS)
.proc ReadyForCommand
    CALL Bios::TextScreen               ; finish any line on the printer
    CALL FinishPrinter
    CALL CloseProgramFile
    CALL HookReady                      ; finish any file output
    CALL StartNewLine                   ; start a new line if needed
    LD HL,ReadyMessage                  ; "Ok"
    CALL PrintText
.endproc

;; Reads a line from the keyboard, or from the program file being loaded, and runs it or puts it in the program.
;;
;; AUTO prints the next line's number first, with a `*` if that line exists; an empty line then leaves it as it is.
;; Also: MAIN (GWBAS)
.proc CommandLoop
    CALL HookMainLoop
    LD HL,$FFFF
    LD [CurrentLine],HL
    LD HL,DirectEnd                     ; line $FFFF is direct mode
    LD [SavedText],HL
    LD A,[AutoFlag]
    OR A
    JR Z,ReadLine
    LD HL,[AutoLine]                    ; HL = the next AUTO line number
    PUSH HL
    CALL PrintInteger                   ; as the prompt
    POP DE
    PUSH DE
    CALL FindLine                       ; carry when that line exists
    LD A,'*'
    JR C,PrintMark
    LD A,' '
    PrintMark:
    RST $18                             ; PrintCharacter
    LD [AutoFlag],A
    ReadLine:
    CALL Bios::IsFileOutput
    JR NZ,FromFile
    CALL Bios::ReadProgramLine
    JR NC,HaveLine
    XOR A
    LD [AutoFlag],A
    JP CommandLoop
    FromFile:
    CALL ReadLineFromFile
    HaveLine:
    RST $10                             ; carry when it starts with a digit
    INC A                               ; zero for an empty line, carry kept
    DEC A
    JR Z,CommandLoop
    PUSH AF                             ; carry = the line has a number
    CALL ReadLineNumber                 ; DE = the line number, 0 if none
    JR NC,SkipMark
    CALL Bios::IsFileOutput             ; zero when no file is being loaded
    JP Z,SyntaxError

    ;; Of AUTO.
    SkipMark:
    CALL SkipTrailingSpace
    LD A,[AutoFlag]
    OR A
    JR Z,SkipSpace
    CP '*'
    JR NZ,SkipSpace
    CP [HL]
    JR NZ,SkipSpace
    INC HL
    SkipSpace:
    LD A,D
    OR E
    JR Z,Crunch
    LD A,[HL]
    CP ' '
    JR NZ,Crunch
    INC HL
    Crunch:
    PUSH DE
    CALL Tokenize
    POP DE
    POP AF
    LD [SavedText],HL
    CALL HookDirectStatement
    JR C,StoreLine
    XOR A
    LD [AutoFlag],A
    JP RunDirectStatement
    StoreLine:
    PUSH DE
    PUSH BC
    RST $10                             ; GetNextCharacter
    OR A
    PUSH AF
    LD A,[AutoFlag]
    AND A
    JR Z,SetNextNumber
    POP AF
    SCF
    PUSH AF
    SetNextNumber:
    LD [DotLine],DE
    LD HL,[AutoStep]
    ADD HL,DE
    JR C,StopAuto
    PUSH DE
    LD DE,65530
    RST $20                             ; CompareHlDe
    POP DE
    LD [AutoLine],HL
    JR C,FindPlace
    StopAuto:
    XOR A
    LD [AutoFlag],A
    FindPlace:
    CALL FindLine
    JR C,OldLine
    POP AF
    PUSH AF
    JR NZ,NewLine
    JP NC,UndefinedLine
    KeepLine:
    PUSH BC
    JR LineStored
    NewLine:
    OR A
    JR ToLineNumbers
    OldLine:
    POP AF
    PUSH AF
    JR NZ,Replace
    JR C,KeepLine
    Replace:
    SCF

    ;; Also: INONLY (GWBAS)
    ToLineNumbers:
    PUSH BC
    PUSH AF
    PUSH HL
    CALL PointersToNumbers              ; make line pointers line numbers again
    POP HL
    POP AF
    POP BC
    PUSH BC                             ; the place to insert
    CALL C,RemoveText                   ; delete the old line
    POP DE                              ; DE = the place to insert
    POP AF                              ; zero = a number alone
    PUSH DE                             ; where FinishProgramChange starts relinking
    JR Z,LineStored
    POP DE
    LD HL,0
    LD [OnErrorLine],HL

    ;; Also: LEVFRE (GWBAS)
    MakeRoom:
    LD HL,[VariablesStart]              ; the program's end
    EX [SP],HL                          ; HL = the length, in its place the end
    POP BC                              ; BC = the old end
    PUSH HL
    ADD HL,BC                           ; HL = the new end
    PUSH HL
    CALL MoveBlockUpChecked             ; move the rest of the program up
    POP HL
    LD [VariablesStart],HL
    EX DE,HL                            ; HL = the new line
    LD [HL],H                           ; a nonzero link, so LinkFromLine goes on
    POP BC                              ; BC = the length
    POP DE                              ; DE = the line number
    PUSH HL                             ; where FinishProgramChange starts relinking
    INC HL
    INC HL
    LD [HL],E                           ; the line number
    INC HL
    LD [HL],D
    INC HL
    LD DE,CrunchBuffer                  ; the crunched line
    DEC BC                              ; less the link and number
    DEC BC
    DEC BC
    DEC BC

    ;; Also: MLOOPR (GWBAS)
    CopyProgramByte:
    LD A,[DE]
    LD [HL],A
    INC HL
    INC DE
    DEC BC
    LD A,C
    OR B
    JR NZ,CopyProgramByte
    LineStored:
    CALL HookAfterLineChange
.endproc

;; Relinks the program from the line on the stack, clears the variables and goes back to <CommandLoop>.
.proc FinishProgramChange
    POP DE
    CALL LinkFromLine
    LD HL,[CurrentFile]                 ; keep the file a LoadStatement is reading
    LD [Scratch2],HL
    CALL ResetProgramState
    CALL HookLineChanged                ; clear the variables
    LD HL,[Scratch2]
    LD [CurrentFile],HL
    JP CommandLoop
.endproc

;; Rebuilds the links of all the program's lines (<LinkFromLine> from <ProgramStart>).
;; Also: LINKER (GWBAS)
.proc LinkProgram
    LD HL,[ProgramStart]
    EX DE,HL
.endproc

;; Rebuilds the links of the program's lines from the line at DE to the end.
;;
;; Remarks: A line ends at its zero byte. Embedded constants (tokens $0B to $1F) are stepped over through
;; <GetNextCharacter>, so that a zero byte in a number does not end the line.
;;
;; In: DE = the first line to relink
;; Also: CHEAD (GWBAS)
.proc LinkFromLine
    LD H,D
    LD L,E
    LD A,[HL]                           ; a zero link ends the program
    INC HL
    OR [HL]
    RET Z
    INC HL                              ; skip the line number
    INC HL

    ;; Also: CZLOOP (GWBAS)
    NextLinkByte:
    INC HL
    LD A,[HL]

    ;; Also: CZLOO2 (GWBAS)
    SkipLinkedConstant:
    OR A
    JR Z,StoreLink
    CP DOUBLE_CONSTANT+1                ; past the last constant token
    JR NC,NextLinkByte
    CP $0B                              ; before the first
    JR C,NextLinkByte
    CALL GetNextCharacter::CurrentCharacter ; take in the constant
    RST $10                             ; and step past it
    JR SkipLinkedConstant

    ;; Also: CZLIN (GWBAS)
    StoreLink:
    INC HL                              ; HL = the next line
    EX DE,HL
    LD [HL],E                           ; store the link
    INC HL
    LD [HL],D
    JR LinkFromLine
.endproc

;; Reads a line range (n, n-, -n, n-m or nothing) for LIST and DELETE, then finds its first line.
;;
;; Remarks: The range's last line number, 65530 when none is given, is left on the stack's top for the caller.
;;
;; In: HL = the text, at the range, zero = set when the statement ends there
;; Out: DE = the first line number, BC = that line or the next, carry = set when it exists (<FindLine>)
;; Errors: Syntax error after the range
;; Also: SCNLIN (GWBAS)
.proc ReadLineRange
    LD DE,0                             ; from the start
    PUSH DE
    JR Z,ToLastLine
    POP DE
    CALL ReadLineOrDot                  ; DE = the first line number
    PUSH DE
    JR Z,SingleLine
    RST $08                             ; a dash must follow
    .byte TOKEN_MINUS
    ToLastLine:
    LD DE,-6 & $FFFF
    CALL NZ,ReadLineOrDot               ; DE = the last line number
    JP NZ,SyntaxError

    ;; Also: SNGLIN (GWBAS)
    SingleLine:
    EX DE,HL                            ; HL = the last line number
    POP DE                              ; DE = the first
.endproc

;; Leaves HL on the stack under the return address, then finds the line DE (<FindLine>).
;; Also: FNDLN1 (GWBAS)
.proc PushAndFindLine
    EX [SP],HL
    PUSH HL
.endproc

;; Finds the program line whose number is in DE.
;;
;; Out: carry = set when found: BC = the line, HL = the next line; else BC = the first line with a higher
;;   number, HL = the line after that, or, past the program's end (zero = set), BC = HL = its zero link
;; Entry: NextProgramLine = searches from the line at HL
;; Keeps: DE
;; Also: FNDLIN (GWBAS)
.proc FindLine
    LD HL,[ProgramStart]

    ;; Also: LOOP (GWBAS)
    NextProgramLine:
    LD B,H                              ; BC = this line
    LD C,L
    LD A,[HL]                           ; a zero link ends the program
    INC HL
    OR [HL]
    DEC HL
    RET Z                               ; not found
    INC HL
    INC HL
    LD A,[HL]                           ; HL = the line's number
    INC HL
    LD H,[HL]
    LD L,A
    RST $20                             ; compare it with DE
    LD H,B                              ; HL = this line again
    LD L,C
    LD A,[HL]                           ; its link, the next line
    INC HL
    LD H,[HL]
    LD L,A
    CCF
    RET Z                               ; found: carry set
    CCF
    RET NC                              ; past it: carry clear
    JR NextProgramLine
.endproc

;; Crunches the line at HL into <CrunchBuffer>: reserved words become tokens and numbers binary constants.
;;
;; Remarks: Strings, and the rest of a DATA statement or of a remark, are copied as typed. A number is a line number
;; after a word in <StoreToken::LineNumberTokens> (<NumberKind> = 1), stored as token $0E and two bytes, and otherwise
;; a constant: tokens $11 to $1A for 0 to 9, $0F and a byte for 10 to 255, then $1C, $1D and $1F with 2, 4 and 8 bytes
;; for other integers, single and double precision. Digits in a variable's name (<NumberKind> = $FF) stay digits.
;;
;; GO TO and GO SUB may have spaces after GO. GO and a space are matched first (<MatchWord::GoSpace>), then
;; <GetNextCharacter> steps over the next character and any spaces after it. So GO SUB with one space matches UB
;; (<MatchWord::UbSuffix>), while GO TO with one space is left to its own entry in <ReservedWordIndex> (O TO). With
;; more spaces, GO TO matches TO (<MatchWord::ToWord>), but that jump lands on the load of GOSUB's token: as
;; assembled, GO TO with two or more spaces crunches as GOSUB.
;;
;; In: HL = the line, ending in a zero byte
;; Out: CrunchBuffer = the crunched line and three zero bytes, HL = <CrunchBuffer>-1, BC = the line's length in the
;;   program: the bytes crunched plus 5, for its zero byte, link and line number
;; Errors: Line buffer overflow when <CrunchBuffer> fills
;; Also: CRUNCH (GWBAS)
.proc Tokenize
    XOR A
    LD [NumberKind],A                   ; numbers are constants
    LD [KeepText],A                     ; crunch words
    CALL HookCrunch
    LD BC,Bios::WritePrimarySlots       ; BC = the room left, less the three zeros
    LD DE,CrunchBuffer

    ;; Also: KLOOP (GWBAS)
    NextTextByte:
    LD A,[HL]
    OR A
    JR NZ,NotEnd

    ;; Also: CRDONE (GWBAS)
    EndOfLine:
    LD HL,320                           ; BC = 320 less the room left
    LD A,L
    SUB C
    LD C,A
    LD A,H
    SBC A,B
    LD B,A
    LD HL,CrunchBufferColon             ; ExecuteStatement fetches the first byte with GetNextCharacter
    XOR A
    LD [DE],A                           ; the line's zero byte
    INC DE
    LD [DE],A                           ; and a zero link, so a direct line looks like the program's end
    INC DE
    LD [DE],A
    RET

    ;; Also: NCRDON (GWBAS)
    NotEnd:
    CP '"'
    JP Z,StartString                    ; copy a string as typed
    CP ' '
    JR Z,StoreAndTestColon
    LD A,[KeepText]                     ; in DATA: copy as typed
    OR A
    LD A,[HL]
    JR Z,Crunch

    ;; Also: STUFFH (GWBAS)
    StoreAndTestColon:
    INC HL
    PUSH AF
    CP 1
    JR NZ,Store
    LD A,[HL]
    AND A
    LD A,1
    Store:
    CALL NZ,StoreCrunchByte
    POP AF
    SUB ':'                             ; a colon starts crunching again
    JR Z,SetCopyState
    CP TOKEN_DATA-':'                   ; the DATA token less the colon
    JR NZ,NotData
    LD A,1                              ; DATA: copy the rest as typed

    ;; Also: COLIS (GWBAS)
    SetCopyState:
    LD [KeepText],A
    LD [NumberKind],A

    ;; Also: NODATT (GWBAS)
    NotData:
    SUB TOKEN_REM-':'                   ; the REM token less the colon
    JR NZ,NextTextByte
    PUSH AF                             ; REM: copy to the line's end (terminator 0)
    CopyUntil:
    LD A,[HL]
    OR A
    EX [SP],HL                          ; H = the terminator; the text pointer is stacked
    LD A,H                              ; A = that terminator
    POP HL
    JR Z,EndOfLine
    CP [HL]
    JR Z,StoreAndTestColon

    ;; Also: STRNG (GWBAS)
    StartString:
    PUSH AF                             ; A = the terminator
    LD A,[HL]

    ;; Also: STRNG2 (GWBAS)
    CopyStringByte:
    INC HL
    CP 1
    JR NZ,Store2
    LD A,[HL]
    AND A
    LD A,1
    Store2:
    CALL NZ,StoreCrunchByte
    JR CopyUntil
    Crunch:
    INC HL
    OR A
    JP M,NextTextByte
    CP 1
    JR NZ,NotGraphic
    LD A,[HL]
    AND A
    JR Z,EndOfLine
    INC HL
    JR NextTextByte
    NotGraphic:
    DEC HL

    ;; Also: NTDATA (GWBAS)
    PrintQuestion:
    CP '?'                              ; ? for PRINT
    LD A,TOKEN_PRINT                    ; the PRINT token
    PUSH DE
    PUSH BC
    JP Z,StoreToken::CheckLineToken
    LD A,[HL]
    CP '_'
    JP Z,StoreToken::CheckLineToken
    LD DE,OperatorCharacters
    CALL ReadUppercase                  ; uppercase
    CALL IsLetter                       ; carry when not a letter
    JP C,TryNumber
    PUSH HL
    CALL HookCrunchWord
    LD HL,ReservedWordIndex
    SUB 'A'
    ADD A,A
    LD C,A
    LD B,0
    ADD HL,BC
    LD E,[HL]                           ; DE = the letter's list
    INC HL
    LD D,[HL]
    POP HL
    INC HL                              ; the words are stored without their letter

    ;; Also: TRYAGA (GWBAS)
    TryWord:
    PUSH HL                             ; where this word's comparison starts

    ;; Also: LOPPSI (GWBAS)
    NextLetter:
    CALL ReadUppercase
    LD C,A                              ; C = the text's character
    LD A,[DE]
    AND $7F
    JP Z,LeaveWord                      ; the list's end: not a reserved word
    INC HL
    CP C
    JR NZ,SkipWord
    LD A,[DE]                           ; bit 7 marks the word's last letter
    INC DE
    OR A
    JP P,NextLetter

    ;; Also: ISRESW (GWBAS)
    FoundWord:
    POP AF                              ; drop the start of the comparison
    LD A,[DE]                           ; A = the token
    CALL HookCrunchToken
    OR A
    JP M,StoreToken                     ; a statement or operator
    POP BC                              ; a function
    POP DE
    OR $80
    PUSH AF
    LD A,TOKEN_FUNCTION                 ; functions follow it
    CALL StoreCrunchByte
    XOR A
    LD [NumberKind],A                   ; numbers are constants
    POP AF
    CALL StoreCrunchByte
    JP NextTextByte

    ;; Also: LOPSKP (GWBAS)
    SkipWord:
    POP HL                              ; back to the start of the word

    ;; Also: LOPSK2 (GWBAS)
    SkipLetter:
    LD A,[DE]                           ; skip to the word's last letter
    INC DE
    OR A
    JP P,SkipLetter
    INC DE                              ; and its token
    JR TryWord
.endproc

;; Stores the token in A for <Tokenize>, setting <NumberKind> by whether a line number may follow it.
;;
;; Remarks: ELSE is stored after a colon, WHILE with a plus after it (so a number after WHILE isn't taken for
;; a signed constant), and an apostrophe as a colon, REM and the apostrophe, with the rest of the line as typed.
;; A & starts an octal or hexadecimal constant (&O, &H), stored as token $0B or $0C and two bytes.
;;
;; In: A = the token, HL = the text after the word; the room left and <CrunchBuffer>'s pointer are on the stack
;; Entry: CheckLineToken = HL at the word's last character, StoreWithMode = with A = <NumberKind>'s new value and the
;;   character pushed
;; Also: NOTFNT (GWBAS)
.proc StoreToken
    DEC HL                              ; Tokenize::StoreAndTestColon steps past it again

    ;; Also: NOTFN2 (GWBAS)
    CheckLineToken:
    PUSH AF
    CALL HookCrunchFunction
    LD DE,LineNumberTokens
    LD C,A

    ;; Also: NOTFN3 (GWBAS)
    NextLineToken:
    LD A,[DE]
    OR A
    JR Z,NoLineNumber
    INC DE
    CP C
    JR NZ,NextLineToken
    JR LineNumberFollows

    ;; The words that line numbers may follow.
    LineNumberTokens:
    .byte TOKEN_RESTORE, TOKEN_AUTO, TOKEN_RENUM, TOKEN_DELETE, TOKEN_RESUME, TOKEN_ERL, TOKEN_ELSE, TOKEN_RUN
    .byte TOKEN_LIST, TOKEN_LLIST, TOKEN_GOTO, TOKEN_RETURN, TOKEN_THEN, TOKEN_GOSUB, 0

    ;; Also: NOTFN4 (GWBAS)
    NoLineNumber:
    XOR A                               ; numbers are constants
    .byte $C2                           ; JP NZ,nn: skips the next two bytes

    ;; Also: NOTRS2 (GWBAS)
    LineNumberFollows:
    LD A,1                              ; numbers are line numbers

    ;; Also: NOTRS6 (GWBAS)
    StoreWithMode:
    LD [NumberKind],A
    POP AF
.endproc

;; Stores a word's token, with the forms of ELSE, CALL, `_` and the apostrophe.
.proc StoreWord
    POP BC
    POP DE
    CP TOKEN_ELSE                       ; the ELSE token
    PUSH AF
    CALL Z,StoreColon                   ; a colon before ELSE
    POP AF

    ; CALL and `_` keep the name after them in capitals, up to a colon or a parenthesis. The characters below 0 are left
    ; out, but for spaces.
    CP TOKEN_CALL
    JR Z,StoreNameCharacter
    CP '_'
    JR NZ,CheckApostrophe
    StoreNameCharacter:
    CALL NC,StoreCrunchByte
    NextNameCharacter:
    INC HL
    CALL ReadUppercase
    AND A
    CheckNameEnd:
    JP Z,Tokenize::EndOfLine
    JP M,NextNameCharacter
    CP 1
    JR NZ,NotGraphic
    INC HL
    LD A,[HL]
    AND A
    JR Z,CheckNameEnd
    JR NextNameCharacter
    NotGraphic:
    CP ' '
    JR Z,StoreNameCharacter
    CP ':'
    JR Z,TryNumber::StoreCharacter
    CP '('
    JR Z,TryNumber::StoreCharacter
    CP '0'
    JR StoreNameCharacter
    CheckApostrophe:
    CP TOKEN_APOSTROPHE
    JP NZ,StoreTextByte
    PUSH AF
    CALL StoreColon                     ; a colon
    LD A,TOKEN_REM                      ; the REM token
    CALL StoreCrunchByte
    POP AF
    PUSH HL
    LD HL,0
    EX [SP],HL
    JP Tokenize::CopyStringByte         ; the apostrophe and the rest as typed
.endproc

;; Continues <Tokenize> at a character that is not a letter: a number, or a character in <OperatorCharacters>.
;;
;; In: HL = the text, A = its character; the room left and <CrunchBuffer>'s pointer are on the stack
;; Also: TSTNUM (GWBAS)
.proc TryNumber
    LD A,[HL]
    CP '.'                              ; a number may start with a dot
    JR Z,CheckNumberKind
    CP '9'+1
    JP NC,TryOperator
    CP '0'
    JP C,TryOperator
    CheckNumberKind:
    LD A,[NumberKind]
    OR A
    LD A,[HL]
    POP BC
    POP DE
    JP M,Tokenize::StoreAndTestColon    ; a digit in a name
    JR Z,StoreNumber
    CP '.'                              ; LIST . and EDIT .
    StoreCharacter:
    JP Z,Tokenize::StoreAndTestColon
    LD A,LINE_NUMBER                    ; the line number token
    CALL StoreCrunchByte
    PUSH DE
    CALL ReadLineNumber                 ; DE = the line number
    CALL SkipTrailingSpace

    ;; Also: SAVINT (GWBAS)
    SaveInteger:
    EX [SP],HL                          ; HL = CrunchBuffer's pointer, the text pushed
    EX DE,HL                            ; HL = the number

    ;; Also: SAVI (GWBAS)
    StoreLowByte:
    LD A,L
    CALL StoreCrunchByte
    LD A,H

    ;; Also: POPSTF (GWBAS)
    StoreHighByte:
    POP HL                              ; HL = the text
    CALL StoreCrunchByte
    JP Tokenize::NextTextByte
.endproc

;; Crunches the number at HL as a constant, in the shortest form for its value and type.
;;
;; In: HL = the text, A = its first character, DE = <CrunchBuffer>'s pointer, BC = the room left
;; Also: FLTGET (GWBAS)
.proc StoreNumber
    PUSH DE
    PUSH BC
    LD A,[HL]
    CALL ParseNumber                    ; Accumulator = the number
    CALL SkipTrailingSpace
    POP BC
    POP DE
    PUSH HL
    LD A,[ValueType]
    CP 2
    JR NZ,TypedConstant
    LD HL,[Accumulator+2]               ; an integer below 256
    LD A,H
    OR A
    LD A,2
    JR NZ,TypedConstant
    LD A,L
    LD H,L
    LD L,SHORT_INTEGER                  ; token $0F and the byte
    CP $0A
    JR NC,TryNumber::StoreLowByte
    ADD A,SMALL_INTEGER                 ; 0 to 9: tokens $11 to $1A
    JR TryNumber::StoreHighByte

    ;; Also: NTINTG (GWBAS)
    TypedConstant:
    PUSH AF                             ; A = ValueType, the bytes to copy
    RRCA
    ADD A,$1B                           ; $1C, $1D or $1F for 2, 4 or 8 bytes
    CALL StoreCrunchByte
    LD HL,Accumulator
    LD A,[ValueType]
    CP 2
    JR NZ,DoubleConstant
    LD HL,Accumulator+2

    ;; Also: NTDBL (GWBAS)
    DoubleConstant:
    POP AF

    ;; Also: MOVCON (GWBAS)
    CopyConstantByte:
    PUSH AF
    LD A,[HL]
    CALL StoreCrunchByte
    POP AF
    INC HL
    DEC A
    JR NZ,CopyConstantByte
    POP HL                              ; HL = the text
    JP Tokenize::NextTextByte
.endproc

;; Crunches a character that is not a letter or a number through <OperatorCharacters>: an operator's token, or the
;; character.
;;
;; In: HL = the text; the room left and <CrunchBuffer>'s pointer are on the stack
;; Also: SRCSPC (GWBAS)
.proc TryOperator
    LD DE,OperatorCharacters-1

    ;; Also: SRCSP2 (GWBAS)
    NextOperator:
    INC DE
    LD A,[DE]                           ; the character, with bit 7 set
    AND $7F
    JP Z,StoreUnlisted                  ; not in the table
    INC DE
    CP [HL]
    LD A,[DE]                           ; A = its token
    JR NZ,NextOperator
    JP StoreUnlisted::AfterName
.endproc

;; Stores the character or token in A, or for & an octal or hexadecimal constant (<StoreToken> goes on here).
;;
;; In: A = the character or token, HL = the text at it, DE = <CrunchBuffer>'s pointer, BC = the room left
;; Also: NTSNGT (GWBAS)
.proc StoreTextByte
    CP '&'
    JP NZ,Tokenize::StoreAndTestColon
    PUSH HL
    RST $10                             ; GetNextCharacter
    POP HL
    CALL ReadUppercase::Convert         ; uppercase
    CP 'H'
    JR Z,Hex
    CP 'O'
    JR Z,Octal
    LD A,'&'
    JP Tokenize::StoreAndTestColon
    Octal:
    LD A,OCTAL_CONSTANT                 ; the octal token
    JR StoreAmpersand
    Hex:
    LD A,HEX_CONSTANT                   ; the hexadecimal token

    ;; Also: WUZOCT (GWBAS)
    StoreAmpersand:
    CALL StoreCrunchByte
    PUSH DE
    PUSH BC
    CALL ReadRadixConstant              ; DE = the value
    POP BC
    JP TryNumber::SaveInteger
.endproc

;; Stores a colon in <CrunchBuffer> (<StoreCrunchByte>).
;;
;; In: DE = where it goes in <CrunchBuffer>, BC = the room left
;; Out: DE = after it, BC = the room left
;; Errors: Line buffer overflow (23) when <CrunchBuffer> is full
;; Keeps: HL
;; Also: KRNSVC (GWBAS)
.proc StoreColon
    LD A,':'
.endproc

;; Stores the byte in A in <CrunchBuffer>.
;;
;; In: A = the byte, DE = where it goes in <CrunchBuffer>, BC = the room left
;; Out: DE = after it, BC = the room left
;; Errors: Line buffer overflow (23) when <CrunchBuffer> is full
;; Keeps: HL
;; Also: KRNSAV (GWBAS)
.proc StoreCrunchByte
    LD [DE],A
    INC DE
    DEC BC
    LD A,C
    OR B
    RET NZ
.endproc

;; Reports a Line buffer overflow error (23) through <ReportError>.
;; Also: LBOERR (GWBAS)
.proc LineBufferOverflow
    LD E,ERROR_LINE_BUFFER_OVERFLOW
    JP ReportError
.endproc

;; Goes on with a word that is not reserved.
.proc LeaveWord
    CALL HookCrunchName
.endproc

;; Copies a variable's name into <CrunchBuffer> in uppercase, setting <NumberKind> so that digits in it stay digits.
;;
;; Remarks: The stack holds the text after the name's first letter, then the room left and <CrunchBuffer>'s pointer.
;;
;; In: A = 0
;; Also: NOTRES (GWBAS)
.proc CopyName
    POP HL
    DEC HL                              ; HL = the first letter
    DEC A
    LD [NumberKind],A                   ; NumberKind = $FF: in a name
    CALL ReadUppercase

    ;; Also: JKLOOP (GWBAS)
    BackToText:
    JP StoreWord
.endproc

;; Stores a character that <OperatorCharacters> lacks, as a space if it is a control character other than tab or line
;; feed.
;;
;; In: HL = the text; the room left and <CrunchBuffer>'s pointer are on the stack
;; Entry: AfterName = stores the character or token in A
;; Also: NOTRS5 (GWBAS)
.proc StoreUnlisted
    LD A,[HL]
    CP ' '
    JR NC,AfterName
    CP 9                                ; tab
    JR Z,AfterName
    CP $0A                              ; line feed
    JR Z,AfterName
    LD A,' '

    ;; Also: NOTRS1 (GWBAS)
    AfterName:
    PUSH AF
    LD A,[NumberKind]
    INC A                               ; after a name, numbers are constants again
    JR Z,RestoreMode
    DEC A                               ; else NumberKind stays

    ;; Also: JNTRS6 (GWBAS)
    RestoreMode:
    JP StoreToken::StoreWithMode
.endproc

;; Backs HL up over the spaces, tabs and line feeds before it.
;;
;; In: HL = just after them
;; Out: HL = after the last other character
;; Keeps: BC, DE
;; Also: BAKSP (GWBAS)
.proc SkipTrailingSpace
    DEC HL
    LD A,[HL]
    CP ' '
    JR Z,SkipTrailingSpace
    CP 9                                ; tab
    JR Z,SkipTrailingSpace
    CP $0A                              ; line feed
    JR Z,SkipTrailingSpace
    INC HL
    RET
.endproc

;; MBASIC 5.21: STATEMENTS: FOR, THE STATEMENT LOOP, READING THE TEXT, AND THE CONTROL STATEMENTS
;;
;; The heart of the interpreter's statement loop and the statements that steer it, in the order of GW-BASIC's
;; GWMAIN.ASM from FOR to IF (MBASIC's BINTRP). In order:
;;
;; - <ForStatement> builds a FOR entry on the stack, then scans ahead to the matching NEXT (<FindNext>) and runs it at
;;   once (<NextLoopStatement::FromFor>), so a loop whose start is already past its limit never runs its body.
;;   <ContinueFor> is where NEXT comes back to put the FOR token on again and fall into <NextStatement>.
;; - <NextStatement> runs the program a statement at a time: it calls the console status routine
;;   (<NextStatement::StatusCall>, patched by Init.asm) to check for CTRL+STOP and STOP, saves <SavedText>
;;   and <SavedStack>, and moves to the next line at a line's end (tracing its number in brackets under TRON), and
;;   falls into <ExecuteStatement>, which pushes <NextStatement> as every statement's return address and dispatches
;;   the statement's token through <StatementTable> (Tables.asm). Other characters start an implied LET; tokens past
;;   the statements go to `MID$` assignment (Evaluator.asm).
;; - <GetNextCharacter> fetches the next character of the program text, skipping blanks and expanding the constants
;;   <Tokenize> embeds in a line: <ConstantToken>, <ConstantType>, <ConstantValue> and <ConstantText> hold the last one,
;;   and <LoadConstant> moves it into the floating accumulator.
;; - DEFSTR, DEFINT, DEFSNG and DEFDBL fill <DefaultTypes> through <DefineRange>. <ReadIndex> and <EvaluateIndex> read
;;   a non-negative integer, and <IllegalFunctionCall> is the Illegal function call error.
;; - <ReadLineOrDot>, <ReadLineNumber> and <ReadLineNumber::ReadEmbeddedLine> read a line number, taking the embedded
;;   line-number and line-pointer constants.
;; - RUN, GOSUB, GOTO (<GotoLine> finds the line and changes its number in the text into a pointer), RETURN, DATA and
;;   REM (which skip to the end of the statement or line), LET (with <AssignValue> and <AssignValue::CompareTypes>,
;;   which INPUT and `READ` share), ON ERROR GOTO and ON ... GOTO/GOSUB, RESUME, ERROR, AUTO, and IF with its ELSE
;;   search (<SkipToElse>).
;;
;; Runs at $11BF-$1693. The main entry points are <NextStatement>, <ExecuteStatement>, <GetNextCharacter>,
;; <ReadLineNumber> and the statement handlers in <StatementTable>.
;; Runs FOR: assigns the start value, drops a loop left by this same FOR, pushes a FOR entry and runs its NEXT.
;;
;; The start value is converted to the loop variable's type and kept in <ForStart>. An entry already on the stack for
;; the same variable is dropped, with everything above it, only when it was made by this same FOR statement (its
;; end-of-statement pointer equals <ForEnd>). The new entry holds, from the top: the FOR token, the loop variable's
;; address, the text pointer at the NEXT, the loop type (B, negative for integer) and step sign (C), the step, the
;; limit, the FOR's line number and the text pointer after the FOR statement. Integer loops keep two-byte step and
;; limit values; strings and double precision give a TM error. FOR then scans ahead to the matching NEXT (an FN error
;; if there is none) and jumps to <NextLoopStatement::FromFor>, which tests the loop before its first pass.
;;
;; In: HL = the text, at the loop variable
;; Errors: SN, TM, FN, OM
.proc ForStatement
    LD A,$64                            ; 100: subscripted variables are not allowed
    LD [SubscriptFlag],A
    CALL LetStatement
    POP BC                              ; drop the return to NextStatement
    PUSH HL
    CALL DataStatement                  ; HL = the end of the FOR statement
    LD [ForEnd],HL                      ; to recognize an entry from this same FOR
    LD HL,2                             ; HL = the stack above the text pointer
    ADD HL,SP
.endproc

;; Looks for a FOR entry on the loop variable DE made by this same FOR, and drops it with everything above it.
;; Also: LPFORM (GWBAS)
.proc FindSameFor
    CALL FindFor::AtHl                  ; the next FOR entry on the variable in DE
    JR NZ,RoomNeeded
    ADD HL,BC                           ; HL = past the matching entry
    PUSH DE                             ; keep the variable's address
    DEC HL
    LD D,[HL]                           ; DE = the entry's end-of-FOR text pointer, its last word
    DEC HL
    LD E,[HL]
    INC HL
    INC HL
    PUSH HL
    LD HL,[ForEnd]
    RST $20                             ; made by this FOR statement?
    POP HL
    POP DE
    JR NZ,FindSameFor
    POP DE                              ; DE = the text pointer
    LD SP,HL                            ; drop the old entry and everything above it
    LD [SavedStack],HL
    .byte $0E                           ; LD C,n: skips the next byte
    RoomNeeded:
    POP DE
    EX DE,HL
    LD C,$0C                            ; room for 16 bytes
    CALL CheckStackRoom
    PUSH HL
    LD HL,[ForEnd]
    EX [SP],HL                          ; stack the end of the FOR statement
    PUSH HL
    LD HL,[CurrentLine]
    EX [SP],HL                          ; stack the FOR's line number
    RST $08                             ; TO must follow
    .byte TOKEN_TO
    RST $28                             ; the loop variable's type
    JP Z,TypeMismatchError              ; strings cannot be loop variables
    PUSH AF                             ; keep the integer (negative) or single flag
    CALL EvaluateExpression             ; the limit
    POP AF
    PUSH HL
    JR NC,PushDoubleLimit               ; a double-precision loop
    JP P,PushSingleLimit                ; positive: a single-precision loop
    CALL CintFunction                   ; HL = the integer limit
    EX [SP],HL                          ; stack the limit, HL = the text
    LD DE,1                             ; the default STEP of 1
    LD A,[HL]
    CP TOKEN_STEP                       ; the STEP token
    CALL Z,SkipAndEvaluateInteger       ; DE = the step
    PUSH DE                             ; stack the step
    PUSH HL
    EX DE,HL
    CALL GetIntegerSign                 ; A = the sign of the step
    JR FinishFor
.endproc

;; Stacks a double-precision loop's limit and step, which are 1.0 with no STEP.
.proc PushDoubleLimit
    CALL CdblFunction
    POP DE
    LD HL,$FFF8                         ; room for the limit
    ADD HL,SP
    LD SP,HL
    PUSH DE
    CALL StoreNumberAtHl                ; copy the Accumulator there
    POP HL
    LD A,[HL]
    CP TOKEN_STEP
    LD DE,DoubleOne                     ; the default step, 1.0
    LD A,1                              ; and its sign
    JR NZ,HaveStep
    RST $10                             ; GetNextCharacter
    CALL EvaluateExpression             ; the step
    PUSH HL
    CALL CdblFunction
    CALL GetFloatSign                   ; GetFloatSign
    LD DE,Accumulator
    POP HL
    HaveStep:
    LD B,H
    LD C,L
    LD HL,$FFF8                         ; room for the step
    ADD HL,SP
    LD SP,HL
    PUSH AF
    PUSH BC
    CALL CopyNumber                     ; copy the step from DE
    POP HL
    POP AF
    JR FinishFor::CheckSign
.endproc

;; Stacks the single-precision limit and step of a FOR, 4 bytes each, with 8 bytes of padding, and the step's sign.
.proc PushSingleLimit
    CALL CsngFunction
    CALL CopySingleToBcde               ; BCDE = the limit
    POP HL                              ; HL = the text
    PUSH BC                             ; stack the limit
    PUSH DE
    LD BC,$1041                         ; BCDE = 1.0, the default step
    LD DE,0
    CALL HookForStatement
    LD A,[HL]
    CP TOKEN_STEP                       ; the STEP token
    LD A,1                              ; the sign of the default step
    JR NZ,FinishFor::PushStep
    CALL EvaluateExpression::AfterCharacter ; the step
    PUSH HL
    CALL CsngFunction
    CALL CopySingleToBcde               ; BCDE = the step
    CALL GetFloatSign                   ; A = the sign of the step
.endproc

;; Finishes the FOR entry: the step, the type and sign word, the NEXT's text pointer, the variable and the token.
;; Also: STPSGN (GWBAS)
.proc FinishFor
    POP HL                              ; HL = the text
    PushStep:
    PUSH DE
    PUSH BC
    PUSH BC
    PUSH BC
    PUSH BC
    PUSH BC
    CheckSign:
    OR A
    JR NZ,PushEntry
    LD A,2                              ; a step of zero
    PushEntry:
    LD C,A                              ; C = the sign of the step
    RST $28                             ; negative for an integer loop
    LD B,A
    PUSH BC                             ; stack the type and sign
    PUSH HL                             ; stack the NEXT's text pointer
    LD HL,[Scratch]
    EX [SP],HL                          ; stack the loop variable's address
.endproc

;; Tags the entry with FOR's token; <NextLoopStatement> comes here to go round again.
.proc PushForToken
    LD B,TOKEN_FOR                      ; the FOR token tags the entry
    PUSH BC
    INC SP                              ; only the token byte stays pushed
.endproc
