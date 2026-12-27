; retrocore: style=strict

;; Reporting errors, the Ok prompt, and the command loop that reads lines and enters or runs them.

;; Resets the stack and goes to <ShowReady>, which prints Ok and enters <CommandLoop>. It does not return.
;; Also: READYR (GWBAS)
.proc ResetStackAndPrompt
    mov cx, ShowReady-ROM_BASE          ; where RestoreStack goes on
    jmp RestoreStack
.endproc

;; Ends a run that has gone past the program's last line, with a `No RESUME` error (19) if an ON ERROR handler is still
;; running.
;; Also: PRGEND (GWBAS)
.proc EndOfProgram
    int $86                             ; a hook for Disk and Advanced BASIC
    mov bx, [CurrentLine]
    mov al, bh
    and al, bl
    inc al                              ; zero in direct mode, line $FFFF
    je FinishRun
    mov al, [InErrorHandler]            ; nonzero while a handler runs
    or al, al
    mov dl, ERROR_NO_RESUME
    jne ReportError

    ;; Also: ENDCNJ (GWBAS)
    FinishRun:
    jmp FinishStop                      ; zero is set, so it does not print Break
.endproc

;; Reports `Disk full` (61) through <ReportError>.
;;
;; Nothing in this ROM calls it.
.proc DiskFullError

    ; Each of these entries sets its code and then hides the next entry's MOV in the operand of a MOV CX.
    mov dl, $3D
    .byte $B9                           ; MOV CX,NN: skips the next instruction
    ; Falls into <DeviceIoError>.
.endproc

;; Reports `Device I/O Error` (57) through <ReportError>.
.proc DeviceIoError
    mov dl, ERROR_DEVICE_IO
    .byte $B9                           ; MOV CX,NN: skips the next instruction
    ; Falls into <BadFileModeError>.
.endproc

;; Reports `Bad file mode` (54) through <ReportError>.
.proc BadFileModeError
    mov dl, ERROR_BAD_FILE_MODE
    .byte $B9                           ; MOV CX,NN: skips the next instruction
    ; Falls into <FileNotFoundError>.
.endproc

;; Reports `File not found` (53) through <ReportError>.
.proc FileNotFoundError
    mov dl, ERROR_FILE_NOT_FOUND
    .byte $B9                           ; MOV CX,NN: skips the next instruction
    ; Falls into <BadFileNumberError>.
.endproc

;; Reports `Bad file number` (52) through <ReportError>.
.proc BadFileNumberError
    mov dl, ERROR_BAD_FILE_NUMBER
    .byte $B9                           ; MOV CX,NN: skips the next instruction
    ; Falls into <InternalError>.
.endproc

;; Reports `Internal error` (51) through <ReportError>.
.proc InternalError
    mov dl, ERROR_INTERNAL
    .byte $B9                           ; MOV CX,NN: skips the next instruction
    ; Falls into <InputPastEndError>.
.endproc

;; Reports `Input past end` (62) through <ReportError>.
.proc InputPastEndError
    mov dl, ERROR_INPUT_PAST_END
    .byte $B9                           ; MOV CX,NN: skips the next instruction
    ; Falls into <FileAlreadyOpenError>.
.endproc

;; Reports `File already open` (55) through <ReportError>.
.proc FileAlreadyOpenError
    mov dl, ERROR_FILE_ALREADY_OPEN
    .byte $B9                           ; MOV CX,NN: skips the next instruction
    ; Falls into <BadFileNameError>.
.endproc

;; Reports `Bad file name` (64) through <ReportError>.
;;
;; Nothing in this ROM calls it.
.proc BadFileNameError
    mov dl, $40
    .byte $B9                           ; MOV CX,NN: skips the next instruction
    ; Falls into <BadRecordNumberError>.
.endproc

;; Reports `Bad record number` (63) through <ReportError>.
;;
;; Nothing in this ROM calls it.
.proc BadRecordNumberError
    mov dl, $3F
    .byte $B9                           ; MOV CX,NN: skips the next instruction
    ; Falls into <FieldOverflowError>.
.endproc

;; Reports `FIELD overflow` (50) through <ReportError>.
;;
;; Nothing in this ROM calls it.
.proc FieldOverflowError
    mov dl, $32
    .byte $B9                           ; MOV CX,NN: skips the next instruction
    ; Falls into <TooManyFilesError>.
.endproc

;; Reports `Too many files` (67) through <ReportError>.
;;
;; Nothing in this ROM calls it.
.proc TooManyFilesError
    mov dl, $43
    .byte $B9                           ; MOV CX,NN: skips the next instruction
    ; Falls into <FileAlreadyExistsError>.
.endproc

;; Reports `File already exists` (58) through <ReportError>.
;;
;; Nothing in this ROM calls it.
.proc FileAlreadyExistsError
    mov dl, $3A
    jmps ReportError
.endproc

;; Reports `Syntax error` in a value of a `DATA` statement, in the DATA's line and not the line `READ` is on.
;; Also: DATSNE (GWBAS)
.proc DataSyntaxError
    mov bx, [DataLine]
    mov [CurrentLine], bx               ; the line to report
    ; Falls into <SyntaxError>.
.endproc

;; Reports `Syntax error` (2) through <ReportError>.
;; Also: SNERR (GWBAS)
.proc SyntaxError
    mov dl, ERROR_BAD_SYNTAX
    .byte $B9                           ; MOV CX,NN: skips the next instruction
    ; Falls into <DivisionByZero>.
.endproc

;; Reports `Division by zero` (11) through <ReportError>.
;;
;; Nothing in this ROM calls it. A division by zero is not an error here: BASIC prints the message and goes on.
;; Also: DV0ERR (GWBAS)
.proc DivisionByZero
    mov dl, $0B
    .byte $B9                           ; MOV CX,NN: skips the next instruction
    ; Falls into <NextWithoutFor>.
.endproc

;; Reports `NEXT without FOR` (1) through <ReportError>.
;; Also: NFERR (GWBAS)
.proc NextWithoutFor
    mov dl, 1
    .byte $B9                           ; MOV CX,NN: skips the next instruction
    ; Falls into <DuplicateDefinition>.
.endproc

;; Reports `Duplicate Definition` (10) through <ReportError>.
;; Also: DDERR (GWBAS)
.proc DuplicateDefinition
    mov dl, $0A
    .byte $B9                           ; MOV CX,NN: skips the next instruction
    ; Falls into <UndefinedFunction>.
.endproc

;; Reports `Undefined user function` (18) through <ReportError>.
;; Also: UFERR (GWBAS)
.proc UndefinedFunction
    mov dl, $12
    .byte $B9                           ; MOV CX,NN: skips the next instruction
    ; Falls into <NoErrorToResume>.
.endproc

;; Reports `RESUME without error` (20) through <ReportError>.
;; Also: REERR (GWBAS)
.proc NoErrorToResume
    mov dl, $14
    .byte $B9                           ; MOV CX,NN: skips the next instruction
    ; Falls into <NumberOverflow>.
.endproc

;; Reports `Overflow` (6) through <ReportError>.
;; Also: OVERR (GWBAS)
.proc NumberOverflow
    mov dl, 6
    .byte $B9                           ; MOV CX,NN: skips the next instruction
    ; Falls into <MissingOperand>.
.endproc

;; Reports `Missing operand` (22) through <ReportError>.
;; Also: MOERR (GWBAS)
.proc MissingOperand
    mov dl, $16
    .byte $B9                           ; MOV CX,NN: skips the next instruction
    ; Falls into <TypeMismatchError>.
.endproc

;; Reports `Type mismatch` (13) through <ReportError>.
;; Also: TMERR (GWBAS)
.proc TypeMismatchError
    mov dl, ERROR_TYPE_MISMATCH
    ; Falls into <ReportError>.
.endproc

;; Reports the error whose code is in DL: records its line for `ERL`, then resets the stack and goes on in
;; <ReportOrTrap>.
;;
;; The error also ends a LOAD, MERGE or CHAIN that is under way. Outside direct mode its line becomes the current one
;; for `LIST .` and `EDIT .` (<DotLine>). It does not return.
;;
;; In: DL = the error code
;; Also: ERROR (GWBAS)
.proc ReportError
    xor al, al
    mov [KeepFilesOpen], al
    mov [SavingAsText], al
    mov [SaveProtected], al
    mov [MemoryTransfer], al
    mov bx, [CurrentLine]
    mov [ErrorLine], bx                 ; the line ERL returns
    xor al, al
    mov [Merging], al                   ; end any MERGE
    mov [Chaining], al                  ; and any CHAIN
    mov al, bh
    and al, bl
    inc al                              ; zero in direct mode, line $FFFF
    je ReportKeepingLine
    mov [DotLine], bx
    ; Falls into <ReportKeepingLine>.
.endproc

;; Reports the error whose code is in DL as <ReportError> does, but leaves <ErrorLine>, <DotLine> and the MERGE and
;; CHAIN flags as they are.
;;
;; <SetTrap> uses it, to report an error whose handler gives up.
;;
;; In: DL = the error code
;; Also: ERRESM (GWBAS)
.proc ReportKeepingLine
    mov cx, ReportOrTrap-ROM_BASE       ; where RestoreStack goes on
    ; Falls into <RestoreStack>.
.endproc

;; Goes to the routine at CX with the stack as it was at the statement's start, with a zero word on top.
;;
;; In: CX = the routine's address
;; Also: ERESET (GWBAS)
.proc RestoreStack
    mov bx, [StatementStack]            ; the stack as it was at the statement's start
    jmp SetStack
.endproc

;; Records the error for `ERR`, `RESUME` and `CONT`, then runs the ON ERROR GOTO handler, or prints the error's message
;; and returns to command level.
;;
;; The handler runs unless there is none (<ErrorTrap> is 0) or it is already running (<InErrorHandler>): then the error
;; is fatal. An error in direct mode goes to the handler too, but leaves what `CONT` needs as it was. The message is
;; found in <ErrorMessages> by counting its zero bytes. Codes 1 to 30 are the general errors, codes 50 to 67 the disk
;; errors, which follow them in the table, and any other code is an `Unprintable error`.
;;
;; In: DL = the error code
;; Also: ERRMOR (GWBAS)
.proc ReportOrTrap
    pop cx                              ; the zero word SetStack left
    mov al, dl
    mov cl, dl                          ; CL keeps the code
    mov [LastError], al                 ; the code ERR returns
    mov bx, [StatementText]             ; the failing statement
    mov [ErrorText], bx                 ; where RESUME goes on
    xchg bx, dx
    mov bx, [ErrorLine]
    mov al, bh
    and al, bl
    inc al                              ; zero in direct mode, line $FFFF
    je TestForHandler
    mov [ContinueLine], bx              ; the line for CONT
    xchg bx, dx                         ; BX = the statement again
    mov [ContinueText], bx              ; and its statement

    ;; Also: NTMDCN (GWBAS)
    TestForHandler:
    mov bx, [ErrorTrap]                 ; the ON ERROR GOTO line's address, 0 if none
    or bx, bx
    xchg bx, dx                         ; DX = the handler's line
    mov bx, InErrorHandler
    je PrintError                       ; no handler
    and al, [bx]                        ; AL is 0 in direct mode
    jne PrintError                      ; an error in the handler is fatal
    dec byte [bx]                       ; InErrorHandler is not zero now: the handler runs
    xchg bx, dx
    jmp NextLine                        ; run the handler line

    ;; Also: NOTRAP (GWBAS)
    PrintError:
    xor al, al
    mov [bx], al                        ; no handler runs
    mov dl, cl                          ; DL = the error code
    call StartNewLine
    mov bx, ErrorMessages-ROM_BASE
    int $87                             ; a hook for Disk and Advanced BASIC
    mov al, dl
    cmp al, $44                         ; past the last disk error
    jae Unprintable
    cmp al, $32
    jae DiskErrorMessage                ; a disk error
    cmp al, $1F
    jb SkipMessages                     ; a general error; 31 to 49 have no message
    ; Falls into <Unprintable>.
.endproc

;; Finds the message `Unprintable error` for a code that has none of its own.
;;
;; In: BX = <ErrorMessages>
;; Also: UPERR (GWBAS)
.proc Unprintable
    mov al, $28                         ; 40, less 19 below: 21, Unprintable error
    ; Falls into <DiskErrorMessage>.
.endproc

;; Finds the message of a disk error.
;;
;; In: AL = the code, 50 to 67, BX = <ErrorMessages>
;; Also: NTDER2 (GWBAS)
.proc DiskErrorMessage
    sub al, $13                         ; their messages follow the 30 general ones
    mov dl, al
    ; Falls into <SkipMessages>.
.endproc

;; Finds the error's message, by passing over as many zero bytes as its place in the table, and prints it.
;;
;; In: DL = the message's place, from 1, BX = <ErrorMessages>
;; Also: LEPSKP (GWBAS), NTDERR (GWBAS)
.proc SkipMessages
    ; To the byte after the next zero.
    cs
    mov al, [bx]
    inc bx
    or al, al
    jne SkipMessages

    ; These two do nothing.
    dec bx
    inc bx
    dec dl
    jne SkipMessages

    ; Put the error's line on the stack, and keep the message in BX.
    push bx
    mov bx, [ErrorLine]
    pop si
    xchg bx, si
    push si
    ; Falls into <PrintErrorOrBreak>.
.endproc

;; Prints a message and its line number, then Ok, as <ReportMessage> does. <FinishStop> comes here with Break.
;;
;; In: BX = the message in the ROM, the stack = the line number
.proc PrintErrorOrBreak
    int $88                             ; a hook for Disk and Advanced BASIC
    ; Falls into <ReportMessage>.
.endproc

;; Prints the message at BX, then " in " and its line number unless in direct mode, then Ok.
;;
;; A message that is only "?" is a gap in <ErrorMessages>, and is printed as `Unprintable error` instead. Line $FFFE
;; marks an error while BASIC starts: that starts BASIC again.
;;
;; In: BX = the message in the ROM, the stack = the line number
;; Also: ERRFIN (GWBAS)
.proc ReportMessage
    cs
    mov al, [bx]
    cmp al, '?'                         ; a gap in ErrorMessages
    jne PrintAndLine
    pop bx                              ; drop the line: SkipMessages stacks it again
    mov bx, ErrorMessages-ROM_BASE
    jmps Unprintable

    ;; Also: ERRFN1 (GWBAS)
    PrintAndLine:
    call PrintText
    pop bx                              ; BX = the line
    mov dx, $FFFE                       ; the line while BASIC starts
    cmp bx, dx
    int $89                             ; a hook for Disk and Advanced BASIC, that keeps the flags
    jne PrintLine
    jmp Initialize                      ; start again
    PrintLine:
    mov al, bh
    and al, bl
    inc al                              ; zero in direct mode, line $FFFF
    je PrintEndMark
    call PrintInLineNumber
    PrintEndMark:
    mov al, $FF                         ; marks where BASIC's text ends, as after Ok
    call PrintCharacter
    .byte $B0                           ; MOV AL,NN: skips the next instruction
    ; Falls into <ShowReady>.
.endproc

;; Drops the zero word that <RestoreStack> leaves, or a line number, then goes to <ReadyForCommand>.
;; Also: STPRDY (GWBAS)
.proc ShowReady
    pop cx
    ; Falls into <ReadyForCommand>.
.endproc

;; Finishes any file output, prints Ok and enters <CommandLoop>. After a `Syntax error` in a program line,
;; <EditErrorLine> first shows that line for editing.
;; Also: READY (GWBAS)
.proc ReadyForCommand
    int $8A                             ; a hook for Disk and Advanced BASIC
    xor al, al
    mov [ListingOnScreen], al           ; no listing now: a Return leaves the rest of its line
    call CloseProgramFile               ; finish any file output
    call StartNewLine                   ; start a new line if needed
    mov bx, OkText-ROM_BASE
    call PrintText
    mov al, [LastError]                 ; the last error's code
    sub al, 2                           ; zero for ERROR_BAD_SYNTAX
    jne CommandLoop
    call EditErrorLine                  ; show the line it was in
    ; Falls into <CommandLoop>.
.endproc

;; The command loop: reads a line, runs it when it has no line number, and otherwise stores it in the program.
;;
;; Under AUTO it prints the next line number first, followed by an asterisk when that line exists, and the line typed
;; gets that number. Control-Break then ends AUTO; otherwise <AutoLine> moves on by <AutoIncrement>, and a next number
;; of 65529 or more ends AUTO. Then the line, unless it is empty, is stored. Without AUTO, Control-Break and empty lines
;; are ignored, and the line number, if any, is read before <Tokenize> runs (<EnterLine>).
;; Also: MAIN (GWBAS)
.proc CommandLoop
    int $8B                             ; a hook for Disk and Advanced BASIC
    mov bx, $FFFF                       ; line $FFFF is direct mode
    mov [CurrentLine], bx
    mov al, [AutoNumbering]
    or al, al
    je ReadPlainLine
    mov bx, [AutoLine]                  ; BX = the line number
    push bx
    call PrintInteger                   ; as the prompt
    pop dx
    push dx
    call FindLine                       ; carry when that line exists
    mov al, '*'
    jb PromptAuto                       ; the line exists
    mov al, ' '

    ;; Also: AUTELN (GWBAS)
    PromptAuto:
    call PrintCharacter
    call ReadProgramLine                ; read the line; carry for Control-Break
    pop dx                              ; DX = the line number
    jae AdvanceAuto
    xor al, al                          ; Control-Break ends AUTO
    mov [AutoNumbering], al
    jmps ReadyForCommand

    ;; Also: AUTRES (GWBAS)
    AutoOverflow:
    ; The numbers ran out: end AUTO, but store this line.
    xor al, al
    mov [AutoNumbering], al
    jmps StoreAutoLine
    AdvanceAuto:
    mov bx, [AutoIncrement]
    add bx, dx                          ; BX = the next AUTO line number
    jb AutoOverflow
    push dx
    mov dx, $FFF9                       ; 65529
    cmp bx, dx
    pop dx
    jae AutoOverflow
    mov [AutoLine], bx
    StoreAutoLine:
    mov al, [InputBuffer]               ; the line's first character
    or al, al
    je CommandLoop
    jmp EnterAutoLine                   ; store it under the number in DX
    ReadPlainLine:
    call ReadProgramLine                ; read the line; carry for Control-Break
    jb CommandLoop
    call GetNextCharacter               ; carry when it starts with a digit
    inc al                              ; zero for an empty line, carry kept
    dec al
    je CommandLoop
    pushf                               ; for EnterLine: carry when there is a number
    call ReadLineNumber
    jae DropSpace                       ; the whole number was read
    call IsFileActive
    jne DropSpace                       ; let it pass in a program that is being loaded
    jmp SyntaxError                     ; a number past 65529 was typed
    ;; Also: MAINBX (GWBAS)
    DropSpace:
    call SkipTrailingSpace
    mov al, [bx]
    cmp al, ' '                         ; drop one space after the number
    jne EnterLine
    call IncrementBx
    ; Falls into <EnterLine>.
.endproc
