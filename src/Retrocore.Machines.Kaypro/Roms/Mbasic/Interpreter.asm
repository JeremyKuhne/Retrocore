; retrocore: style=strict
;; MBASIC 5.21: THE INTERPRETER'S CORE: FOR ENTRIES, ERRORS, THE COMMAND LOOP, LINE LINKS AND SEARCH, AND TOKENIZING
;;
;; The start of BINTRP, Microsoft's interpreter, from <FindForFrame> to <SkipTrailingSpace> in the order GW-BASIC's
;; GWMAIN.ASM keeps (its "general storage management", "error handling", "STPRDY, READY, MAIN, CHEAD", "SCNLIN,
;; FNDLIN" and "fast crunch" parts). Level2.asm has most of the same routines for the TRS-80. In order:
;;
;; - <FindForFrame> searches the stack for a FOR entry, for FOR, NEXT and RETURN, stepping over WHILE entries.
;; - The error entries load an error code into E for <ReportError>: <EndOfProgram> (No RESUME at the end of the
;;   program), the disk errors <DiskFullError> to <FileAlreadyExistsError>, then <SyntaxError> to <TypeMismatchError>.
;;   <ReportError> records the line for ERL, resets the stack (<ReportError::RestoreStack>, through <SetStack>) and goes
;;   on in <ReportOrTrap>. <ReportOrTrap> records the error for ERR, RESUME and CONT, then jumps to the ON ERROR GOTO
;;   line, or finds the message in <ErrorMessages> and prints it through <ReportMessage>.
;; - <ReadyForCommand> prints Ok and falls into <CommandLoop>, the command loop. <CommandLoop> reads a line, with the
;;   next AUTO line number as its prompt, and crunches it (<EnterLine>). A line without a number runs at once
;;   (<RunDirectStatement>, then <ExecuteStatement>); one with a number replaces the program line with that number, or
;;   is inserted before the next higher one (<EnterLine::ToLineNumbers> to <FinishProgramChange>), after which the
;;   variables are cleared (<ResetProgramState>).
;; - <LinkFromLine> (and <LinkProgram>, from the start) rebuilds the lines' links. <ReadLineRange> reads a line range
;;   for LIST and DELETE, and <FindLine> finds a line by its number.
;; - <Tokenize> tokenizes a line into <CrunchBuffer>: reserved words through <ReservedWordIndex>, with functions as
;;   $FF and a second byte; operators and other characters through <OperatorCharacters>; numbers as binary constants;
;;   and the numbers after the words in <StoreToken::LineNumberTokens> as line-number constants. Strings, DATA and REM
;;   are copied as typed.
;;
;; Runs at $0C50-$11BE. Its main entry points are <FindForFrame> and <FindForFrame::NextFrame>, <ReportError> and the
;; error entries, <ReportError::HandlerReturn> and <ReportError::RestoreStack>, <ReportMessage>, <ShowReady>,
;; <ReadyForCommand>, <ResetStackAndPrompt>, <CommandLoop>, <EnterLine> (where EDIT and AUTO hand over a line),
;; <LinkProgram>, <LinkFromLine>, <ReadLineRange>, <PushAndFindLine>, <FindLine> and <FindLine::NextProgramLine>,
;; <Tokenize>, <StoreCrunchByte> and <SkipTrailingSpace>.

; Sizes.
;; The length of <CrunchBuffer>, the buffer <Tokenize> writes a line into
;; Also: KBFLEN (GWBAS)
CrunchBufferLength = $013E

;; Searches the stack for the FOR entry of the loop variable at DE, or of the innermost loop when DE is 0.
;;
;; Remarks: The search starts past <FindForFrame>'s return address and its caller's. It steps over WHILE entries (the
;; WHILE token and 6 bytes) and the FOR entries of other variables, and stops at any other entry, such as a
;; GOSUB's. A FOR entry is the FOR token, the loop variable's address, then 16 more bytes.
;;
;; In:    DE = the loop variable's address, or 0 for any loop
;; Out:   zero = set when found, HL = the FOR entry past its variable's address, BC = 16 (the rest of the
;;   entry), DE = the entry's variable when DE was 0; when not found, A = the token of the entry that ended
;;   the search, HL = the entry past its token
;; Entry: NextFrame = searches from the entry at HL
;; Uses:  A, BC, DE, HL
;; Also: FNDFOR (GWBAS)
.proc FindForFrame
    LD HL,$0004                     ; skip the two return addresses
    ADD HL,SP
    ;; Also: LOOPER (GWBAS)
    NextFrame:
    LD A,[HL]                       ; A = the entry's token
    INC HL
    CP TOKEN_WHILE                  ; the WHILE token
    JP NZ,MatchFor
    LD BC,$0006                     ; step over the WHILE entry
    ADD HL,BC
    JP NextFrame
    ;; Also: STKSRC (GWBAS)
    MatchFor:
    CP TOKEN_FOR                    ; the FOR token
    RET NZ                          ; any other entry ends the search
    LD C,[HL]                       ; BC = the loop variable's address
    INC HL
    LD B,[HL]
    INC HL
    PUSH HL
    LD H,B
    LD L,C
    LD A,D                          ; DE = 0 matches any FOR
    OR E
    EX DE,HL                        ; DE = this loop's variable
    JP Z,DropFrame
    EX DE,HL
    CALL CompareHlDe                ; zero when it is the variable in DE
    ;; Also: POPGOF (GWBAS)
    DropFrame:
    LD BC,$0010                     ; from here to the next entry
    POP HL
    RET Z                           ; found
    ADD HL,BC
    JP NextFrame
.endproc

;; Resets the stack from <StatementStack> and goes to <ShowReady>, which prints Ok and enters <CommandLoop>.
;;
;; Remarks: <LayOutMemory> loads this address for <FinishStartup>, which does not use it.
;; Also: READYR (GWBAS)
.proc ResetStackAndPrompt
    LD BC,ShowReady                 ; where ReportError::RestoreStack goes on
    JP ReportError::RestoreStack
.endproc

;; Ends a run that has gone past the program's last line, with a No RESUME error (19) if an ON ERROR handler
;; is still running.
;; Also: PRGEND (GWBAS)
.proc EndOfProgram
    LD HL,[CurrentLine]
    LD A,H
    AND L
    INC A                           ; zero in direct mode, line $FFFF
    JP Z,FinishRun
    LD A,[InErrorHandler]           ; nonzero while a handler runs
    OR A
    LD E,ERROR_NO_RESUME            ; No RESUME
    JP NZ,ReportError
    ;; Also: ENDCNJ (GWBAS)
    FinishRun:
    JP FinishStop
.endproc

;; Reports a Disk full error (61) through <ReportError>.
;; Also: DERDFL (GWBAS)
.proc DiskFullError
    LD E,ERROR_DISK_FULL
    .byte $01                       ; LD BC,nn: skips the next LD E
.endproc

;; Reports a Disk I/O error (57) through <ReportError>.
.proc DiskIoError
    LD E,ERROR_DISK_IO
    .byte $01                       ; LD BC,nn: skips the next LD E
.endproc

;; Reports a Bad file mode error (54) through <ReportError>.
;; Also: DERBFM (GWBAS)
.proc BadFileModeError
    LD E,ERROR_BAD_FILE_MODE
    .byte $01                       ; LD BC,nn: skips the next LD E
.endproc

;; Reports a File not found error (53) through <ReportError>.
;; Also: DERFNF (GWBAS)
.proc FileNotFoundError
    LD E,ERROR_FILE_NOT_FOUND
    .byte $01                       ; LD BC,nn: skips the next LD E
.endproc

;; Reports a Bad file number error (52) through <ReportError>.
;; Also: DERBFN (GWBAS)
.proc BadFileNumberError
    LD E,ERROR_BAD_FILE_NUMBER
    .byte $01                       ; LD BC,nn: skips the next LD E
.endproc

;; Reports an Internal error (51) through <ReportError>.
;; Also: DERIER (GWBAS)
.proc InternalError
    LD E,ERROR_INTERNAL
    .byte $01                       ; LD BC,nn: skips the next LD E
.endproc

;; Reports an Input past end error (62) through <ReportError>.
;; Also: DERRPE (GWBAS)
.proc InputPastEndError
    LD E,ERROR_INPUT_PAST_END
    .byte $01                       ; LD BC,nn: skips the next LD E
.endproc

;; Reports a File already open error (55) through <ReportError>.
;; Also: DERFAO (GWBAS)
.proc FileAlreadyOpenError
    LD E,ERROR_FILE_ALREADY_OPEN
    .byte $01                       ; LD BC,nn: skips the next LD E
.endproc

;; Reports a Bad file name error (64) through <ReportError>.
.proc BadFileNameError
    LD E,ERROR_BAD_FILE_NAME
    .byte $01                       ; LD BC,nn: skips the next LD E
.endproc

;; Reports a Bad record number error (63) through <ReportError>.
;; Also: DERBRN (GWBAS)
.proc BadRecordNumberError
    LD E,ERROR_BAD_RECORD_NUMBER
    .byte $01                       ; LD BC,nn: skips the next LD E
.endproc

;; Reports a FIELD overflow error (50) through <ReportError>.
;; Also: DERFOV (GWBAS)
.proc FieldOverflowError
    LD E,ERROR_FIELD_OVERFLOW
    .byte $01                       ; LD BC,nn: skips the next LD E
.endproc

;; Reports a Too many files error (67) through <ReportError>.
;; Also: DERTMF (GWBAS)
.proc TooManyFilesError
    LD E,ERROR_TOO_MANY_FILES
    .byte $01                       ; LD BC,nn: skips the next LD E
.endproc

;; Reports a File already exists error (58) through <ReportError>.
;; Also: DERFAE (GWBAS)
.proc FileAlreadyExistsError
    LD E,ERROR_FILE_ALREADY_EXISTS
    JP ReportError
.endproc

;; Reports a Syntax error in a DATA statement against the DATA line (<DataLine>), not the line `READ` is on.
;;
;; Remarks: `READ` in PrintInput.asm jumps here when the DATA item is wrong.
;; Also: DATSNE (GWBAS)
.proc DataSyntaxError
    LD HL,[DataLine]
    LD [CurrentLine],HL             ; report the error against the DATA line
.endproc

;; Reports a Syntax error (2) through <ReportError>.
;; Also: SNERR (GWBAS)
.proc SyntaxError
    LD E,ERROR_SYNTAX
    .byte $01                       ; LD BC,nn: skips the next LD E
.endproc

;; Reports a Division by zero error (11) through <ReportError>.
;; Also: DV0ERR (GWBAS)
.proc DivisionByZeroError
    LD E,ERROR_DIVISION_BY_ZERO
    .byte $01                       ; LD BC,nn: skips the next LD E
.endproc

;; Reports a NEXT without FOR error (1) through <ReportError>.
;; Also: NFERR (GWBAS)
.proc NextWithoutForError
    LD E,ERROR_NEXT_WITHOUT_FOR
    .byte $01                       ; LD BC,nn: skips the next LD E
.endproc

;; Reports a Duplicate Definition error (10) through <ReportError>.
;; Also: DDERR (GWBAS)
.proc DuplicateDefinitionError
    LD E,ERROR_DUPLICATE_DEFINITION
    .byte $01                       ; LD BC,nn: skips the next LD E
.endproc

;; Reports an Undefined user function error (18) through <ReportError>.
;; Also: UFERR (GWBAS)
.proc UndefinedUserFunction
    LD E,ERROR_UNDEFINED_USER_FUNCTION
    .byte $01                       ; LD BC,nn: skips the next LD E
.endproc

;; Reports a RESUME without error error (20) through <ReportError>.
;; Also: REERR (GWBAS)
.proc ResumeWithoutError
    LD E,ERROR_RESUME_WITHOUT_ERROR
    .byte $01                       ; LD BC,nn: skips the next LD E
.endproc

;; Reports an Overflow error (6) through <ReportError>.
;; Also: OVERR (GWBAS)
.proc OverflowError
    LD E,ERROR_OVERFLOW
    .byte $01                       ; LD BC,nn: skips the next LD E
.endproc

;; Reports a Missing operand error (22) through <ReportError>.
;; Also: MOERR (GWBAS)
.proc MissingOperandError
    LD E,ERROR_MISSING_OPERAND
    .byte $01                       ; LD BC,nn: skips the next LD E
.endproc

;; Reports a Type mismatch error (13) through <ReportError>.
;; Also: TMERR (GWBAS)
.proc TypeMismatchError
    LD E,ERROR_TYPE_MISMATCH
.endproc

;; Reports the error whose code is in E: records its line for ERL, then resets the stack and goes on in
;; <ReportOrTrap>.
;;
;; Remarks: An error also ends any CHAIN or MERGE (it clears <Merging> and <Chaining>). In a program, the line becomes
;; the current line (<EditLine>) for LIST . and EDIT ..
;;
;; In:    E = the error code
;; Entry: HandlerReturn = leaves <ErrorLine>, <EditLine> and the CHAIN and MERGE flags as they are, RestoreStack =
;;   resets the stack and goes on at BC instead of <ReportOrTrap>
;; Also: ERROR (GWBAS)
.proc ReportError
    LD HL,[CurrentLine]
    LD [ErrorLine],HL               ; the line ERL returns
    XOR A
    LD [Merging],A                  ; end any MERGE
    LD [Chaining],A                 ; and any CHAIN
    LD A,H
    AND L
    INC A                           ; zero in direct mode, line $FFFF
    JP Z,HandlerReturn
    LD [EditLine],HL
    ;; Also: ERRESM (GWBAS)
    HandlerReturn:
    LD BC,ReportOrTrap              ; where ReportError::RestoreStack goes on
    ;; Also: ERESET (GWBAS)
    RestoreStack:
    LD HL,[StatementStack]          ; the stack as it was at the statement's start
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
;; In:    E = the error code
;; Also: ERRMOR (GWBAS)
.proc ReportOrTrap
    POP BC                          ; the zero word SetStack left
    LD A,E
    LD C,E                          ; C keeps the code
    LD [LastError],A                ; the code ERR returns
    LD HL,[StatementText]           ; the failing statement
    LD [ErrorText],HL               ; where RESUME restarts
    EX DE,HL
    LD HL,[ErrorLine]
    LD A,H
    AND L
    INC A                           ; zero in direct mode, line $FFFF
    JP Z,HasHandler                 ; a direct line can't be continued
    LD [StoppedLine],HL             ; where CONT goes on
    EX DE,HL
    LD [StoppedText],HL
    ;; Also: NTMDCN (GWBAS)
    HasHandler:
    LD HL,[ErrorTrap]               ; the ON ERROR GOTO line, 0 if none
    LD A,H
    OR L
    EX DE,HL                        ; DE = the handler line
    LD HL,InErrorHandler
    JP Z,PrintError                 ; no ON ERROR GOTO
    AND [HL]
    JP NZ,PrintError                ; an error in the handler is fatal
    DEC [HL]                        ; InErrorHandler = $FF: the handler runs
    EX DE,HL
    JP NextStatement::NextLine      ; run the handler line
    ;; Also: NOTRAP (GWBAS)
    PrintError:
    XOR A
    LD [HL],A                       ; no handler runs
    LD E,C                          ; E = the error code
    LD [OutputSuppressed],A         ; end any Control-O, so the message shows
    CALL StartNewLine               ; start a new line if needed
    LD HL,ErrorMessages
    LD A,E
    CP ERROR_TOO_MANY_FILES+1       ; past the last disk error
    JP NC,Unprintable
    CP ERROR_FIELD_OVERFLOW         ; a disk error
    JP NC,DiskMessage
    CP ERROR_WEND_WITHOUT_WHILE+1   ; a general error
    JP C,NextMessage
    ;; Also: UPERR (GWBAS)
    Unprintable:
    LD A,ERROR_UNPRINTABLE+ERROR_FIELD_OVERFLOW-ERROR_WEND_WITHOUT_WHILE-1 ; less $13 below: 21, Unprintable error
    ;; Also: NTDER2 (GWBAS)
    DiskMessage:
    SUB ERROR_FIELD_OVERFLOW-ERROR_WEND_WITHOUT_WHILE-1 ; a disk error's message follows the 30 general ones
    LD E,A
    ;; Also: LEPSKP (GWBAS)
    NextMessage:
    CALL RemStatement               ; HL = the next zero byte
    INC HL
    DEC E
    JP NZ,NextMessage
    PUSH HL                         ; under it, the error's line
    LD HL,[ErrorLine]
    EX [SP],HL
.endproc

;; Prints the message at HL, then " in " and the error's line unless in direct mode, then Ok.
;;
;; Remarks: The error's line number is on the stack's top. A message that starts with a question mark is a gap in
;; <ErrorMessages>, printed as Unprintable error instead. Line $FFFE marks an error during <Initialize>: BASIC then
;; returns to CP/M through <ExitToCpm>.
;;
;; In:    HL = the message
;; Also: ERRFIN (GWBAS)
.proc ReportMessage
    LD A,[HL]
    CP '?'                          ; a gap in ErrorMessages
    JP NZ,PrintAndLine
    POP HL
    LD HL,ErrorMessages
    JP ReportOrTrap::Unprintable
    ;; Also: ERRFN1 (GWBAS)
    PrintAndLine:
    CALL PrintText                  ; print the message
    POP HL                          ; HL = the error's line
    LD DE,$FFFE                     ; Initialize's line
    CALL CompareHlDe
    CALL Z,PrintNewLine             ; during Initialize: end the line
    JP Z,ExitToCpm                  ; and return to CP/M
    LD A,H
    AND L
    INC A                           ; zero in direct mode, line $FFFF
    CALL NZ,PrintInLineNumber       ; print " in " and the line
    .byte $3E                       ; LD A,n: skips the POP BC
.endproc

;; Discards the stack's top entry, then prints Ok and enters <CommandLoop> (<ReadyForCommand>).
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
    CALL FinishPrinter              ; finish any line on the printer
    XOR A
    LD [OutputSuppressed],A         ; end any Control-O
    CALL CloseProgramFile           ; finish any file output
    CALL StartNewLine               ; start a new line if needed
    LD HL,ReadyMessage              ; "Ok"
    ;; The address <ReadyForCommand> calls to print Ok: 0 until <LayOutMemory> stores <PrintText>'s in it
    PrintOkCall = * + 1
    CALL $0000
    LD A,[LastError]                ; the last error's code
    SUB ERROR_SYNTAX                ; Syntax error
    CALL Z,EditErrorLine            ; edit the line it was in
.endproc

;; The command loop: reads a line, runs it when it has no line number, and otherwise stores it in the program.
;;
;; Remarks: With AUTO on, the prompt is the next AUTO line number and a star if that line exists, else a space.
;; Control-C then ends AUTO; otherwise <AutoLine> moves on by <AutoIncrement>. A next number of 65529 or more ends
;; AUTO, and the line, unless it is empty, is stored through <EnterEditedLine>. Without AUTO, Control-C and empty
;; lines are ignored, and the line number, if any, is read before <Tokenize> runs (<EnterLine>).
;; Also: MAIN (GWBAS)
.proc CommandLoop
    LD HL,$FFFF                     ; line $FFFF is direct mode
    LD [CurrentLine],HL
    LD A,[AutoNumbering]
    OR A
    JP Z,ReadUnnumbered
    LD HL,[AutoLine]                ; HL = the next AUTO line number
    PUSH HL
    CALL PrintInteger               ; as the prompt
    POP DE
    PUSH DE
    CALL FindLine                   ; carry when that line exists
    LD A,'*'
    JP C,PromptAuto
    LD A,' '
    ;; Also: AUTELN (GWBAS)
    PromptAuto:
    CALL PrintCharacter
    CALL ReadLine                   ; read the line into InputBuffer
    POP DE                          ; DE = the line number
    JP NC,NextAutoLine              ; not Control-C
    XOR A                           ; Control-C ends AUTO
    LD [AutoNumbering],A
    JP ReadyForCommand
    ;; Also: AUTRES (GWBAS)
    AutoOverflow:
    XOR A                           ; the numbers ran out: end AUTO, but store this line
    LD [AutoNumbering],A
    JP StoreAutoLine
    ;; Also: AUTGOD (GWBAS)
    NextAutoLine:
    LD HL,[AutoIncrement]
    ADD HL,DE                       ; HL = the next AUTO line number
    JP C,AutoOverflow               ; past 65535
    PUSH DE
    LD DE,$FFF9                     ; a next number of 65529 or more ends AUTO
    CALL CompareHlDe
    POP DE
    JP NC,AutoOverflow
    LD [AutoLine],HL
    StoreAutoLine:
    LD A,[InputBuffer]              ; the line's first character
    OR A
    JP Z,CommandLoop                ; an empty line is not stored
    JP EnterEditedLine              ; store it under the number in DE
    ;; Also: NTAUTO (GWBAS)
    ReadUnnumbered:
    CALL ReadLine                   ; read the line into InputBuffer
    JP C,CommandLoop                ; Control-C
    CALL GetNextCharacter           ; carry when it starts with a digit
    INC A                           ; zero for an empty line, carry kept
    DEC A
    JP Z,CommandLoop
    PUSH AF                         ; carry = the line has a number
    CALL ReadLineNumber             ; DE = the line number, 0 if none
    CALL SkipTrailingSpace
    LD A,[HL]
    CP ' '                          ; drop one space after the number
    CALL Z,LoadBcde::IncrementHl
.endproc

;; Crunches the line at HL, runs it when it has no line number, and otherwise puts it into the program.
;;
;; Remarks: The caller has pushed AF with carry set when the line has a number. Such a line replaces the line with
;; that number, or is inserted before the next higher one. A number alone deletes its line, with an Undefined line
;; number error (<UndefinedLine>) when there is none. A protected program (<CheckProtection>) can't be changed. The
;; program's line pointers are made line numbers again first (<RestoreLineNumbers>), and the variables are cleared
;; after (<ResetProgramState>). <ResetProgramState> closes the files, so file 0, which LOAD reads a program from, is
;; made to look closed while it runs, and the current file (<ActiveFile>) is kept. It does not return: it ends in
;; <ExecuteStatement> or <CommandLoop>.
;;
;; In:    HL = the line, past any line number, DE = the line number
;; Also: EDENT (GWBAS)
.proc EnterLine
    PUSH DE
    CALL Tokenize                   ; BC = the line's length in the program
    POP DE
    POP AF                          ; carry = the line has a number
    LD [StatementText],HL           ; for resuming a direct statement
    JP NC,RunDirectStatement        ; none: run it
    PUSH DE                         ; the line number
    PUSH BC                         ; and the length
    CALL CheckProtection            ; a protected program can't be listed or changed
    CALL GetNextCharacter           ; zero when only the number was typed
    OR A
    PUSH AF
    EX DE,HL
    LD [EditLine],HL                ; the line becomes the current line
    EX DE,HL
    CALL FindLine                   ; BC = the line, or where it goes
    JP C,ToLineNumbers              ; it exists
    POP AF
    PUSH AF
    JP Z,UndefinedLine              ; deleting a line that isn't there
    OR A                            ; carry clear: nothing to delete
    ;; Also: INONLY (GWBAS)
    ToLineNumbers:
    PUSH BC
    PUSH AF
    PUSH HL
    CALL RestoreLineNumbers         ; make line pointers line numbers again
    POP HL
    POP AF
    POP BC
    PUSH BC                         ; the place to insert
    CALL C,RemoveText               ; delete the old line
    POP DE                          ; DE = the place to insert
    POP AF                          ; zero = a number alone
    PUSH DE                         ; where FinishProgramChange starts relinking
    JP Z,FinishProgramChange
    POP DE
    LD A,[Chaining]                 ; while CHAINing, keep the strings
    OR A
    JP NZ,MakeRoom
    LD HL,[MemoryTop]               ; drop the strings, so MoveBlockUp has the room
    LD [StringsBottom],HL
    ;; Also: LEVFRE (GWBAS)
    MakeRoom:
    LD HL,[VariablesStart]          ; the program's end
    EX [SP],HL                      ; HL = the length, in its place the end
    POP BC                          ; BC = the old end
    PUSH HL
    ADD HL,BC                       ; HL = the new end
    PUSH HL
    CALL MoveBlockUp                ; move the rest of the program up
    POP HL
    LD [VariablesStart],HL
    EX DE,HL                        ; HL = the new line
    LD [HL],H                       ; a nonzero link, so LinkFromLine goes on
    POP BC                          ; BC = the length
    POP DE                          ; DE = the line number
    PUSH HL                         ; where FinishProgramChange starts relinking
    INC HL
    INC HL
    LD [HL],E                       ; the line number
    INC HL
    LD [HL],D
    INC HL
    LD DE,CrunchBuffer              ; the crunched line
    DEC BC                          ; less the link and number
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
    JP NZ,CopyProgramByte
.endproc

;; Finishes a change to the program: relinks the lines from the one changed, clears the variables and goes back
;; to <CommandLoop>.
;;
;; File 0, which LOAD may be reading the program from, is made to look closed while <ResetProgramState> clears the
;; variables, and the current file is kept, so that loading goes on. The caller pushes the first line whose link may
;; be wrong.
;; Also: FINI (GWBAS)
.proc FinishProgramChange
    POP DE                          ; the first line whose link may be wrong
    CALL LinkFromLine
    LD HL,DefaultDma                ; a zero byte in CP/M's buffer
    LD [HL],$00
    LD [FileBlocks],HL              ; file 0, which LOAD reads, looks closed
    LD HL,[ActiveFile]              ; keep the current file
    LD [Work2],HL
    CALL ResetProgramState          ; clear the variables
    LD HL,[ProgramFile]             ; file 0's own block again
    LD [FileBlocks],HL
    LD HL,[Work2]
    LD [ActiveFile],HL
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
;; In:    DE = the first line to relink
;; Also: CHEAD (GWBAS)
.proc LinkFromLine
    LD H,D
    LD L,E
    LD A,[HL]                       ; a zero link ends the program
    INC HL
    OR [HL]
    RET Z
    INC HL                          ; skip the line number
    INC HL
    ;; Also: CZLOOP (GWBAS)
    NextLinkByte:
    INC HL
    LD A,[HL]
    ;; Also: CZLOO2 (GWBAS)
    SkipLinkedConstant:
    OR A
    JP Z,StoreLink                  ; the line's end
    CP DOUBLE_CONSTANT+1            ; past the last constant token
    JP NC,NextLinkByte
    CP $0B                          ; before the first
    JP C,NextLinkByte
    CALL GetNextCharacter::CurrentCharacter ; take in the constant
    CALL GetNextCharacter           ; and step past it
    JP SkipLinkedConstant
    ;; Also: CZLIN (GWBAS)
    StoreLink:
    INC HL                          ; HL = the next line
    EX DE,HL
    LD [HL],E                       ; store the link
    INC HL
    LD [HL],D
    JP LinkFromLine
.endproc

;; Reads a line range (n, n-, -n, n-m or nothing) for LIST and DELETE, then finds its first line.
;;
;; Remarks: The range's last line number, 65530 when none is given, is left on the stack's top for the caller.
;;
;; In:    HL = the text, at the range, zero = set when the statement ends there
;; Out:   DE = the first line number, BC = that line or the next, carry = set when it exists (<FindLine>)
;; Errors: Syntax error after the range
;; Also: SCNLIN (GWBAS)
.proc ReadLineRange
    LD DE,$0000                     ; from the start
    PUSH DE
    JP Z,ToLastLine                 ; no range: all of it
    POP DE
    CALL ReadLineOrDot              ; DE = the first line number
    PUSH DE
    JP Z,SingleLine                 ; that line alone
    CALL CheckCharacter             ; a dash must follow
    .byte TOKEN_MINUS               ; the minus token
    ;; Also: ALLLST (GWBAS)
    ToLastLine:
    LD DE,$FFFA                     ; 65530: to the end
    CALL NZ,ReadLineOrDot           ; DE = the last line number
    JP NZ,SyntaxError
    ;; Also: SNGLIN (GWBAS)
    SingleLine:
    EX DE,HL                        ; HL = the last line number
    POP DE                          ; DE = the first
.endproc

;; Leaves HL on the stack under the return address, then finds the line DE (<FindLine>).
;; Also: FNDLN1 (GWBAS)
.proc PushAndFindLine
    EX [SP],HL
    PUSH HL
.endproc

;; Finds the program line whose number is in DE.
;;
;; Out:   carry = set when found: BC = the line, HL = the next line; else BC = the first line with a higher
;;   number, HL = the line after that, or, past the program's end (zero = set), BC = HL = its zero link
;; Entry: NextProgramLine = searches from the line at HL
;; Uses:  A
;; Keeps: DE
;; Also: FNDLIN (GWBAS)
.proc FindLine
    LD HL,[ProgramStart]
    ;; Also: LOOP (GWBAS)
    NextProgramLine:
    LD B,H                          ; BC = this line
    LD C,L
    LD A,[HL]                       ; a zero link ends the program
    INC HL
    OR [HL]
    DEC HL
    RET Z                           ; not found
    INC HL
    INC HL
    LD A,[HL]                       ; HL = the line's number
    INC HL
    LD H,[HL]
    LD L,A
    CALL CompareHlDe                ; compare it with DE
    LD H,B                          ; HL = this line again
    LD L,C
    LD A,[HL]                       ; its link, the next line
    INC HL
    LD H,[HL]
    LD L,A
    CCF
    RET Z                           ; found: carry set
    CCF
    RET NC                          ; past it: carry clear
    JP NextProgramLine
.endproc

;; Crunches the line at HL into <CrunchBuffer>: reserved words become tokens and numbers binary constants.
;;
;; Remarks: Strings, and the rest of a DATA statement or of a remark, are copied as typed. A number is a line number
;; after a word in <StoreToken::LineNumberTokens> (<NumberMode> = 1), stored as token $0E and two bytes, and otherwise
;; a constant: tokens $11 to $1A for 0 to 9, $0F and a byte for 10 to 255, then $1C, $1D and $1F with 2, 4 and 8 bytes
;; for other integers, single and double precision. Digits in a variable's name (<NumberMode> = $FF) stay digits.
;;
;; GO TO and GO SUB may have spaces after GO. GO and a space are matched first (<MatchWord::GoSpace>), then
;; <GetNextCharacter> steps over the next character and any spaces after it. So GO SUB with one space matches UB
;; (<MatchWord::UbSuffix>), while GO TO with one space is left to its own entry in <ReservedWordIndex> (O TO). With
;; more spaces, GO TO matches TO (<MatchWord::ToWord>), but that jump lands on the load of GOSUB's token: as
;; assembled, GO TO with two or more spaces crunches as GOSUB.
;;
;; In:    HL = the line, ending in a zero byte
;; Out:   CrunchBuffer = the crunched line and three zero bytes, HL = <CrunchBuffer>-1, BC = the line's length in the
;;   program: the bytes crunched plus 5, for its zero byte, link and line number
;; Errors: Line buffer overflow when <CrunchBuffer> fills
;; Also: CRUNCH (GWBAS)
.proc Tokenize
    XOR A
    LD [NumberMode],A               ; numbers are constants
    LD [TokenizeState],A            ; crunch words
    LD BC,CrunchBufferLength-3      ; BC = the room left, less the three zeros
    LD DE,CrunchBuffer
    ;; Also: KLOOP (GWBAS)
    NextTextByte:
    LD A,[HL]
    OR A
    JP NZ,NotEnd
    ;; Also: CRDONE (GWBAS)
    EndOfLine:
    LD HL,CrunchBufferLength+2      ; BC = CrunchBufferLength+2 less the room left
    LD A,L
    SUB C
    LD C,A
    LD A,H
    SBC A,B
    LD B,A
    LD HL,CrunchBuffer-1            ; ExecuteStatement fetches the first byte with GetNextCharacter
    XOR A
    LD [DE],A                       ; the line's zero byte
    INC DE
    LD [DE],A                       ; and a zero link, so a direct line looks like the program's end
    INC DE
    LD [DE],A
    RET
    ;; Also: NCRDON (GWBAS)
    NotEnd:
    CP '"'
    JP Z,StartString                ; copy a string as typed
    CP ' '
    JP Z,StoreAndTestColon
    LD A,[TokenizeState]            ; in DATA: copy as typed
    OR A
    LD A,[HL]
    JP Z,PrintQuestion
    ;; Also: STUFFH (GWBAS)
    StoreAndTestColon:
    INC HL
    PUSH AF
    CALL StoreCrunchByte
    POP AF
    SUB ':'                         ; a colon starts crunching again
    JP Z,SetCopyState
    CP TOKEN_DATA-':'               ; the DATA token less the colon
    JP NZ,NotData
    LD A,$01                        ; DATA: copy the rest as typed
    ;; Also: COLIS (GWBAS)
    SetCopyState:
    LD [TokenizeState],A
    LD [NumberMode],A
    ;; Also: NODATT (GWBAS)
    NotData:
    SUB TOKEN_REM-':'               ; the REM token less the colon
    JP NZ,NextTextByte
    PUSH AF                         ; REM: copy to the line's end (terminator 0)
    CopyUntil:
    LD A,[HL]
    OR A
    EX [SP],HL                      ; H = the terminator; the text pointer is stacked
    LD A,H                          ; A = that terminator
    POP HL
    JP Z,EndOfLine                  ; the line ended
    CP [HL]
    JP Z,StoreAndTestColon          ; the terminator ends the copy
    ;; Also: STRNG (GWBAS)
    StartString:
    PUSH AF                         ; A = the terminator
    LD A,[HL]
    ;; Also: STRNG2 (GWBAS)
    CopyStringByte:
    INC HL
    CALL StoreCrunchByte
    JP CopyUntil
    ;; Also: NTDATA (GWBAS)
    PrintQuestion:
    CP '?'                          ; ? for PRINT
    LD A,TOKEN_PRINT                ; the PRINT token
    PUSH DE
    PUSH BC
    JP Z,StoreToken::CheckLineToken
    LD DE,OperatorCharacters
    CALL ReadUppercase              ; uppercase
    CALL IsLetter                   ; carry when not a letter
    JP C,TryNumber
    PUSH HL
    LD DE,MatchWord::GoSpace        ; GO TO and GO SUB may have spaces after GO
    CALL MatchWord
    JP NZ,TryReservedWord
    CALL GetNextCharacter           ; skip a character and any spaces
    LD DE,MatchWord::ToWord
    CALL MatchWord
    LD A,TOKEN_GOTO                 ; the GOTO token
    JP Z,StoreGosub                 ; lands on the LD A below, so GO TO crunches as GOSUB
    LD DE,MatchWord::UbSuffix
    CALL MatchWord
    JP NZ,TryReservedWord
    StoreGosub:
    LD A,TOKEN_GOSUB                ; the GOSUB token
    POP BC                          ; drop the saved text pointer
    JP StoreToken::CheckLineToken
.endproc

;; Compares the text at HL, in uppercase, with the zero-ended word at DE.
;;
;; In:    HL = the text, DE = the word
;; Out:   HL = the text after the word when it matches, else the first character that differs, zero = set when
;;        it matches
;; Uses:  A, C, DE
;; Keeps: B
;; Also: CHKRES (GWBAS)
.proc MatchWord
    LD A,[DE]
    OR A
    RET Z                           ; all of it matched
    LD C,A
    CALL ReadUppercase              ; uppercase
    CP C
    RET NZ
    INC HL
    INC DE
    JP MatchWord

    ; The words Tokenize looks for after GO.
    ;; GO and a space, which may start GO TO or GO SUB
    ;; Also: GOSTEX (GWBAS)
    GoSpace:
    .byte "GO ", 0
    ;; TO, after GO and two or more spaces
    ;; Also: TOTEX (GWBAS)
    ToWord:
    .byte "TO", 0
    ;; UB, after GO, a space and the S that <GetNextCharacter> steps over
    ;; Also: SUBTEX (GWBAS)
    UbSuffix:
    .byte "UB", 0
.endproc

;; Continues <Tokenize> at a letter: looks for a reserved word in that letter's list in <ReservedWordIndex>.
;;
;; Remarks: A word is found when it is followed by a character that can't continue a name, unless it ends in
;; a parenthesis or is FN or USR. Otherwise the text is a variable's name, copied in uppercase (<CopyName>).
;; Functions are stored as $FF and their number with bit 7 set.
;; Also: NOTGOS (GWBAS)
.proc TryReservedWord
    POP HL
    CALL ReadUppercase              ; A = the letter, uppercase
    PUSH HL
    LD HL,ReservedWordIndex
    SUB 'A'
    ADD A,A
    LD C,A
    LD B,$00
    ADD HL,BC
    LD E,[HL]                       ; DE = the letter's list
    INC HL
    LD D,[HL]
    POP HL
    INC HL                          ; the words are stored without their letter
    ;; Also: TRYAGA (GWBAS)
    TryWord:
    PUSH HL                         ; where this word's comparison starts
    ;; Also: LOPPSI (GWBAS)
    NextLetter:
    CALL ReadUppercase
    LD C,A                          ; C = the text's character
    LD A,[DE]
    AND $7F
    JP Z,CopyName                   ; the list's end: not a reserved word
    INC HL
    CP C
    JP NZ,SkipWord                  ; try the next word
    LD A,[DE]                       ; bit 7 marks the word's last letter
    INC DE
    OR A
    JP P,NextLetter
    LD A,C
    CP '('                          ; TAB( and the like need no separator
    JP Z,FoundWord
    LD A,[DE]                       ; A = the token
    CP TOKEN_FN                     ; FN
    JP Z,FoundWord
    CP TOKEN_USR                    ; USR
    JP Z,FoundWord
    CALL ReadUppercase
    CP '.'                          ; a dot continues a name
    JP Z,NotReserved
    CALL IsLetterOrDigit            ; carry clear for a letter or digit
    ;; Also: ISVARS (GWBAS)
    NotReserved:
    LD A,$00
    JP NC,CopyName                  ; part of a name
    ;; Also: ISRESW (GWBAS)
    FoundWord:
    POP AF                          ; drop the start of the comparison
    LD A,[DE]                       ; A = the token
    OR A
    JP M,StoreToken                 ; a statement or operator
    POP BC                          ; a function
    POP DE
    OR $80
    PUSH AF
    LD A,TOKEN_FUNCTION             ; functions follow it
    CALL StoreCrunchByte
    XOR A
    LD [NumberMode],A               ; numbers are constants
    POP AF
    CALL StoreCrunchByte
    JP Tokenize::NextTextByte
    ;; Also: LOPSKP (GWBAS)
    SkipWord:
    POP HL                          ; back to the start of the word
    ;; Also: LOPSK2 (GWBAS)
    SkipLetter:
    LD A,[DE]                       ; skip to the word's last letter
    INC DE
    OR A
    JP P,SkipLetter
    INC DE                          ; and its token
    JP TryWord
.endproc

;; Stores the token in A for <Tokenize>, setting <NumberMode> by whether a line number may follow it.
;;
;; Remarks: ELSE is stored after a colon, WHILE with a plus after it (so a number after WHILE isn't taken for
;; a signed constant), and an apostrophe as a colon, REM and the apostrophe, with the rest of the line as typed.
;; A & starts an octal or hexadecimal constant (&O, &H), stored as token $0B or $0C and two bytes.
;;
;; In:    A = the token, HL = the text after the word; the room left and <CrunchBuffer>'s pointer are on the stack
;; Entry: CheckLineToken = HL at the word's last character, StoreWithMode = with A = <NumberMode>'s new value and the
;;   character pushed
;; Also: NOTFNT (GWBAS)
.proc StoreToken
    DEC HL                          ; Tokenize::StoreAndTestColon steps past it again
    ;; Also: NOTFN2 (GWBAS)
    CheckLineToken:
    PUSH AF
    LD DE,LineNumberTokens
    LD C,A
    ;; Also: NOTFN3 (GWBAS)
    NextLineToken:
    LD A,[DE]
    OR A
    JP Z,NoLineNumber               ; not in the list
    INC DE
    CP C
    JP NZ,NextLineToken
    JP LineNumberFollows

    ;; The tokens a line number may follow, which <StoreToken::CheckLineToken> looks for, ending in 0.
    ;; Also: LINRES (GWBAS)
    LineNumberTokens:
    .byte TOKEN_RESTORE             ; RESTORE
    .byte TOKEN_AUTO                ; AUTO
    .byte TOKEN_RENUM               ; RENUM
    .byte TOKEN_DELETE              ; DELETE
    .byte TOKEN_EDIT                ; EDIT
    .byte TOKEN_RESUME              ; RESUME
    .byte TOKEN_ERL                 ; ERL
    .byte TOKEN_ELSE                ; ELSE
    .byte TOKEN_RUN                 ; RUN
    .byte TOKEN_LIST                ; LIST
    .byte TOKEN_LLIST               ; LLIST
    .byte TOKEN_GOTO                ; GOTO
    .byte TOKEN_THEN                ; THEN
    .byte TOKEN_GOSUB               ; GOSUB
    .byte $00
    ;; Also: NOTFN4 (GWBAS)
    NoLineNumber:
    XOR A                           ; numbers are constants
    .byte $C2                       ; JP NZ,nn: never taken, skips the LD A
    ;; Also: NOTRS2 (GWBAS)
    LineNumberFollows:
    LD A,$01                        ; numbers are line numbers
    ;; Also: NOTRS6 (GWBAS)
    StoreWithMode:
    LD [NumberMode],A
    POP AF
    POP BC
    POP DE
    CP TOKEN_ELSE                   ; the ELSE token
    PUSH AF
    CALL Z,StoreColon               ; a colon before ELSE
    POP AF
    CP TOKEN_WHILE                  ; the WHILE token
    JP NZ,Apostrophe
    CALL StoreCrunchByte
    LD A,TOKEN_PLUS                 ; the plus token after it
    ;; Also: CKSNGQ (GWBAS)
    Apostrophe:
    CP TOKEN_APOSTROPHE             ; the apostrophe's token
    JP NZ,StoreTextByte
    PUSH AF
    CALL StoreColon                 ; a colon
    LD A,TOKEN_REM                  ; the REM token
    CALL StoreCrunchByte
    POP AF
    PUSH AF                         ; the terminator for <CopyUntil>, never found
    JP Tokenize::CopyStringByte     ; the apostrophe and the rest as typed
.endproc

;; Continues <Tokenize> at a character that is not a letter: a number, or a character in <OperatorCharacters>.
;;
;; In:    HL = the text, A = its character; the room left and <CrunchBuffer>'s pointer are on the stack
;; Also: TSTNUM (GWBAS)
.proc TryNumber
    LD A,[HL]
    CP '.'                          ; a number may start with a dot
    JP Z,NumberKind
    CP '9'+1
    JP NC,TryOperator
    CP '0'
    JP C,TryOperator
    ;; Also: NUMTRY (GWBAS)
    NumberKind:
    LD A,[NumberMode]
    OR A
    LD A,[HL]
    POP BC
    POP DE
    JP M,Tokenize::StoreAndTestColon ; a digit in a name
    JP Z,StoreNumber                ; a constant
    CP '.'                          ; LIST . and EDIT .
    JP Z,Tokenize::StoreAndTestColon
    LD A,LINE_NUMBER                ; the line number token
    CALL StoreCrunchByte
    PUSH DE
    CALL ReadLineNumber             ; DE = the line number
    CALL SkipTrailingSpace
    ;; Also: SAVINT (GWBAS)
    SaveInteger:
    EX [SP],HL                      ; HL = CrunchBuffer's pointer, the text pushed
    EX DE,HL                        ; HL = the number
    ;; Also: SAVI (GWBAS)
    StoreLowByte:
    LD A,L
    CALL StoreCrunchByte
    LD A,H
    ;; Also: POPSTF (GWBAS)
    StoreHighByte:
    POP HL                          ; HL = the text
    CALL StoreCrunchByte
    JP Tokenize::NextTextByte
.endproc

;; Crunches the number at HL as a constant, in the shortest form for its value and type.
;;
;; In:    HL = the text, A = its first character, DE = <CrunchBuffer>'s pointer, BC = the room left
;; Also: FLTGET (GWBAS)
.proc StoreNumber
    PUSH DE
    PUSH BC
    LD A,[HL]
    CALL ParseNumber                ; FAC = the number
    CALL SkipTrailingSpace
    POP BC
    POP DE
    PUSH HL
    LD A,[ValueType]
    CP $02
    JP NZ,TypedConstant
    LD HL,[AccumulatorLow]          ; an integer below 256
    LD A,H
    OR A
    LD A,$02
    JP NZ,TypedConstant
    LD A,L
    LD H,L
    LD L,SHORT_INTEGER              ; token $0F and the byte
    CP $0A
    JP NC,TryNumber::StoreLowByte
    ADD A,SMALL_INTEGER             ; 0 to 9: tokens $11 to $1A
    JP TryNumber::StoreHighByte
    ;; Also: NTINTG (GWBAS)
    TypedConstant:
    PUSH AF                         ; A = ValueType, the bytes to copy
    RRCA
    ADD A,$1B                       ; $1C, $1D or $1F for 2, 4 or 8 bytes
    CALL StoreCrunchByte
    LD HL,AccumulatorLow
    CALL TestValueType              ; carry when not double precision
    JP C,DoubleConstant
    LD HL,AccumulatorDoubleLow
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
    JP NZ,CopyConstantByte
    POP HL                          ; HL = the text
    JP Tokenize::NextTextByte
.endproc

;; Crunches a character that is not a letter or a number through <OperatorCharacters>: an operator's token, or the
;; character.
;;
;; In:    HL = the text; the room left and <CrunchBuffer>'s pointer are on the stack
;; Also: SRCSPC (GWBAS)
.proc TryOperator
    LD DE,OperatorCharacters-1
    ;; Also: SRCSP2 (GWBAS)
    NextOperator:
    INC DE
    LD A,[DE]                       ; the character, with bit 7 set
    AND $7F
    JP Z,StoreUnlisted              ; not in the table
    INC DE
    CP [HL]
    LD A,[DE]                       ; A = its token
    JP NZ,NextOperator
    JP StoreUnlisted::AfterName
.endproc

;; Stores the character or token in A, or for & an octal or hexadecimal constant (<StoreToken> goes on here).
;;
;; In:    A = the character or token, HL = the text at it, DE = <CrunchBuffer>'s pointer, BC = the room left
;; Also: NTSNGT (GWBAS)
.proc StoreTextByte
    CP '&'
    JP NZ,Tokenize::StoreAndTestColon
    PUSH HL
    CALL GetNextCharacter
    POP HL
    CALL ReadUppercase::Convert     ; uppercase
    CP 'H'
    LD A,OCTAL_CONSTANT             ; the octal token
    JP NZ,StoreAmpersand
    LD A,HEX_CONSTANT               ; the hexadecimal token
    ;; Also: WUZOCT (GWBAS)
    StoreAmpersand:
    CALL StoreCrunchByte
    PUSH DE
    PUSH BC
    CALL ReadRadixConstant          ; DE = the value
    POP BC
    JP TryNumber::SaveInteger
.endproc

;; Stores a colon in <CrunchBuffer> (<StoreCrunchByte>).
;;
;; In:    DE = where it goes in <CrunchBuffer>, BC = the room left
;; Out:   DE = after it, BC = the room left
;; Errors: Line buffer overflow (23) when <CrunchBuffer> is full
;; Uses:  A
;; Keeps: HL
;; Also: KRNSVC (GWBAS)
.proc StoreColon
    LD A,':'
.endproc

;; Stores the byte in A in <CrunchBuffer>.
;;
;; In:    A = the byte, DE = where it goes in <CrunchBuffer>, BC = the room left
;; Out:   DE = after it, BC = the room left
;; Errors: Line buffer overflow (23) when <CrunchBuffer> is full
;; Uses:  A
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

;; Copies a variable's name into <CrunchBuffer> in uppercase, setting <NumberMode> so that digits in it stay digits.
;;
;; Remarks: The stack holds the text after the name's first letter, then the room left and <CrunchBuffer>'s pointer.
;;
;; In:    A = 0
;; Also: NOTRES (GWBAS)
.proc CopyName
    POP HL
    DEC HL                          ; HL = the first letter
    DEC A
    LD [NumberMode],A               ; NumberMode = $FF: in a name
    POP BC
    POP DE
    CALL ReadUppercase
    ;; Also: KRNVAR (GWBAS)
    StoreNameByte:
    CALL StoreCrunchByte
    INC HL
    CALL ReadUppercase
    CALL IsLetter                   ; carry when not a letter
    JP NC,StoreNameByte
    CP '9'+1
    JP NC,BackToText
    CP '0'
    JP NC,StoreNameByte
    CP '.'
    JP Z,StoreNameByte
    ;; Also: JKLOOP (GWBAS)
    BackToText:
    JP Tokenize::NextTextByte
.endproc

;; Stores a character that <OperatorCharacters> lacks, as a space if it is a control character other than tab or line
;; feed.
;;
;; In:    HL = the text; the room left and <CrunchBuffer>'s pointer are on the stack
;; Entry: AfterName = stores the character or token in A
;; Also: NOTRS5 (GWBAS)
.proc StoreUnlisted
    LD A,[HL]
    CP ' '
    JP NC,AfterName
    CP $09                          ; tab
    JP Z,AfterName
    CP $0A                          ; line feed
    JP Z,AfterName
    LD A,' '
    ;; Also: NOTRS1 (GWBAS)
    AfterName:
    PUSH AF
    LD A,[NumberMode]
    INC A                           ; after a name, numbers are constants again
    JP Z,RestoreMode
    DEC A                           ; else NumberMode stays
    ;; Also: JNTRS6 (GWBAS)
    RestoreMode:
    JP StoreToken::StoreWithMode
.endproc

;; Backs HL up over the spaces, tabs and line feeds before it.
;;
;; In:    HL = just after them
;; Out:   HL = after the last other character
;; Uses:  A
;; Keeps: BC, DE
;; Also: BAKSP (GWBAS)
.proc SkipTrailingSpace
    DEC HL
    LD A,[HL]
    CP ' '
    JP Z,SkipTrailingSpace
    CP $09                          ; tab
    JP Z,SkipTrailingSpace
    CP $0A                          ; line feed
    JP Z,SkipTrailingSpace
    INC HL
    RET
.endproc
