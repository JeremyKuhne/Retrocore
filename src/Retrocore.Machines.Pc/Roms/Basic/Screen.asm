; retrocore: style=strict

;; `LOAD`, `SAVE`, `MERGE`, `BLOAD`, `BSAVE` and `CLOSE`, reading from files (`INPUT$`, `INPUT #`, `LINE INPUT #` and
;; `EOF`), protected programs, and reading a point for the graphics statements. Despite the module's name, nothing
;; here writes to the screen.

;; Runs RUN with a file name: loads the program and runs it.
;;
;; `RUN name,R` leaves the files open.
;;
;; In: BX = the text, at the file name, zero = clear
;; Errors: those of <LoadProgram>
;; Also: LRUN (GWBAS)
.proc RunFile
    stc                                 ; run the program afterwards
    jmps LoadProgram
.endproc

;; Runs LOAD. With `,R` it leaves the files open and runs the program.
;;
;; In: BX = the text after LOAD
;; Errors: those of <LoadProgram>
.proc LoadStatement
    .byte $0D                           ; OR AX,NN: skips the XOR, and clears zero and carry
    ; Falls into <MergeStatement>.
.endproc

;; Runs MERGE: adds a program's lines, saved in text form, to the program in memory.
;;
;; In: BX = the text after MERGE
;; Errors: those of <LoadProgram>
.proc MergeStatement
    xor al, al                          ; zero is set, carry clear
    ; Falls into <LoadProgram>.
.endproc

;; Loads a program from a file, for `LOAD`, `MERGE` and `RUN`. It does not return to its caller.
;;
;; The file is opened as file 0, and the device's open routine sets the file type. A program in text form is read by
;; <CommandLoop>, as if its lines were typed. Any other goes through <LoadTokenizedProgram>.
;;
;; In: BX = the text, at the file name, carry = set to run the program afterwards, zero = set for MERGE
;; Errors: Bad file number, Bad file mode for MERGE of a tokenized program or for a device that can't be read, Syntax
;;     error, Type mismatch, and the device's errors
.proc LoadProgram
    lahf                                ; keep which statement it is
    push ax
    call EvaluateFileName               ; DH = the device
    int $E9                             ; a hook for Disk and Advanced BASIC
    pop ax
    sahf
    lahf
    push ax
    je OpenProgram                      ; MERGE has no option, and carry is clear
    mov al, [bx]
    sub al, ','
    or al, al                           ; carry is clear from here on
    jne OpenProgram
    call GetNextCharacter
    call CheckCharacter
    .byte 'R'
    pop ax
    sahf
    stc                                 ; run it, whatever the statement
    lahf
    push ax

    OpenProgram:
    lahf                                ; carry = set for the R option
    push ax
    xor al, al                          ; file 0
    mov dl, 1                           ; for input
    call OpenFile
    mov bx, [ActiveFile]
    mov cx, FILE_TYPE
    add bx, cx                          ; BX = the file's type

    ; Keep file 0 open, and with R all files.
    pop ax
    sahf
    sbb al, al
    and al, $80
    or al, 1
    mov [KeepFilesOpen], al
    pop ax                              ; carry = set to run the program
    sahf
    lahf
    push ax
    sbb al, al
    mov [RunWhenLoaded], al
    mov al, [bx]
    or al, al
    jns ReadText
    jmp LoadTokenizedProgram            ; the type's high bit

    ReadText:
    pop ax
    sahf
    je ReadLines                        ; MERGE keeps the program
    call ClearProgram

    ReadLines:
    xor al, al
    call SelectFile                     ; file 0 is the input now
    jmp CommandLoop
.endproc

;; Runs SAVE: writes the program to a file, tokenized, or with `,A` in text form, or with `,P` protected.
;;
;; The text form is a <ListStatement> to the file. For a protected program, the program in memory is encoded, written,
;; and decoded again.
;;
;; In: BX = the text after SAVE
;; Errors: Illegal function call for the tokenized form of a protected program, without `,A` or `,P`, or for its text
;;     form, Bad file number, Bad file mode, Syntax error, Type mismatch
.proc SaveStatement
    call EvaluateFileName               ; DH = the device
    int $EA                             ; a hook for Disk and Advanced BASIC
    dec bx
    call GetNextCharacter

    ; DL = the mode: $80 = a tokenized program, $92 = a protected one, 2 = output.
    mov dl, $80
    stc
    jne CheckOption
    call CheckProtection                ; keeps the flags

    CheckOption:
    je OpenOutput
    call CheckCharacter
    .byte ','
    cmp al, 'P'
    mov dl, $92
    jne TextForm
    call GetNextCharacter
    stc
    jmps OpenOutput

    TextForm:
    call CheckCharacter
    .byte 'A'
    or al, al
    mov dl, 2

    OpenOutput:
    lahf
    push ax
    mov al, dl
    and al, $10
    mov [SaveProtected], al
    pop ax
    sahf
    lahf
    push ax
    inc al                              ; the character that follows, plus 1 to make it nonzero
    mov [SavingAsText], al              ; the file holds a program
    xor al, al                          ; file 0
    call OpenFile
    pop ax
    sahf
    push bx
    mov bx, [ActiveFile]
    mov al, [bx]                        ; the mode
    pop bx
    and al, $80
    jne SaveTokens
    jmp ListStatement                   ; the text form: LIST all lines, to the file

    SaveTokens:
    push bx
    call ConvertPointersToLines         ; no line pointers in the file
    mov al, [SaveProtected]
    or al, al
    je WriteIt
    call EncodeProgram

    WriteIt:
    mov bx, [VariablesStart]            ; the program's end
    mov [SaveEnd], bx
    mov bx, [ProgramStart]
    push bx
    mov bx, [ActiveFile]
    call GetActiveDevice
    or al, al
    jns OnDisk
    jmp WriteTokenizedProgram

    OnDisk:
    jmp BadFileNumberError
.endproc

;; Ends SAVE and BSAVE: decodes a program that was encoded for the file, and closes the file.
;;
;; In: SP = at the text pointer
;; Out: BX = the text pointer
.proc FinishSave
    mov al, [SaveProtected]
    or al, al
    je Close
    call DecodeProgram

    Close:
    pop bx
    xor al, al
    mov [SaveProtected], al
    jmp CloseFile                       ; file 0
.endproc

;; Writes the program for <SaveStatement> and finishes the statement.
;;
;; In: SP = at the program's start, then the text pointer
.proc WriteTokenizedProgram
    pop bx
    call WriteMemoryBlock
    jmps FinishSave
.endproc

;; Writes a block of memory to the active file, which must be on the cassette.
;;
;; In: BX = the block's start, SaveEnd = the address after its last byte
;; Errors: Bad file mode for another device
.proc WriteMemoryBlock
    call GetActiveDevice
    cmp al, CASSETTE_DEVICE
    jne NotCassette
    jmp WriteTapeImage

    NotCassette:
    int $EB                             ; a hook for Disk and Advanced BASIC
    jmp BadFileModeError
.endproc

;; Reads a tokenized program to <ProgramStart> and finishes loading it.
.proc ReadTokenizedProgram
    mov bx, [ProgramStart]
    or al, al
    call ReadMemoryBlock
    jmp FinishLoad
.endproc

;; Reads a block of memory from the active file, which must be on the cassette.
;;
;; In: BX = where the block goes, MemoryTransfer = 1 to use the address in the file instead
;; Errors: Bad file mode for another device, Out of memory for a program that does not fit, and the cassette's errors
.proc ReadMemoryBlock
    lahf                                ; for PopFlagsAndReturn
    push ax
    call GetActiveDevice
    cmp al, CASSETTE_DEVICE
    jne NotCassette
    jmp ReadTapeImage                   ; which ends in PopFlagsAndReturn

    NotCassette:
    pop ax
    sahf
    int $EC                             ; a hook for Disk and Advanced BASIC
    jmp BadFileModeError
.endproc

;; Pops AX and the flags, which AH holds, and returns: the end of <ReadMemoryBlock> once the cassette has been read.
.proc PopFlagsAndReturn
    pop ax
    sahf

    Return:
    ret
.endproc

;; Loads a program that is not in text form: clears the old one, closes the files and reads the new one.
;;
;; In: AL = the file's type, SP = at <LoadProgram>'s flags, zero = set for MERGE
;; Errors: Bad file mode for MERGE
.proc LoadTokenizedProgram
    and al, $20
    mov [LoadedProtected], al
    pop ax
    sahf
    jne ClearOld
    jmp BadFileModeError                ; MERGE needs text

    ClearOld:
    call ClearProgram                   ; which sets ProtectedProgram to 0
    mov al, [LoadedProtected]
    mov [ProtectedProgram], al
    call CloseAllFiles                  ; all but file 0, and none after R
    xor al, al
    call FindFile
    mov byte [bx], $80                  ; file 0's mode: a tokenized program
    mov [ActiveFile], bx
    call GetActiveDevice
    or al, al
    js ReadTokenizedProgram
    int $ED                             ; a hook for Disk and Advanced BASIC
    jmp BadFileNumberError
.endproc

;; Makes a program just read ready: decodes it if it is protected, relinks its lines, clears the variables, closes file
;; 0, and runs the program or goes to <ReadyForCommand>.
.proc FinishLoad
    mov al, [ProtectedProgram]
    or al, al
    je Link
    call DecodeProgram

    Link:
    call LinkProgram                    ; BX = the second byte of the zero link that ends the program
    inc bx
    inc bx                              ; one more than needed
    mov [VariablesStart], bx
    call ResetProgramState              ; BX = the text before the first line
    xor al, al
    mov [KeepFilesOpen], al
    call CloseFile                      ; file 0
    mov al, [RunWhenLoaded]
    or al, al
    je Prompt
    jmp NextStatement

    Prompt:
    jmp ReadyForCommand
.endproc

;; Checks that a program being loaded ends below the strings. If not, it clears the program and reports the error.
;;
;; In: BX = the address after the program
;; Errors: Out of memory
.proc CheckLoadRoom
    xchg bx, dx
    mov bx, [StringsBottom]
    xchg bx, dx
    cmp bx, dx
    jb PopFlagsAndReturn::Return
    call ClearProgram
    xor al, al
    mov [KeepFilesOpen], al
    jmp OutOfMemoryError
.endproc

;; Returns the device number of the active file.
;;
;; Out: AL = the device number
;; Keeps: BX, CX, DX
.proc GetActiveDevice
    push bx
    push dx
    mov bx, [ActiveFile]
    mov dx, FILE_DEVICE
    add bx, dx
    mov al, [bx]
    pop dx
    pop bx
    ret
.endproc

;; Calls a routine for each file number in a list, or for all files when there is no list.
;;
;; With a list, the routine is called with carry set. Without one, carry is clear, and the files go from the highest
;; number down to 0.
;;
;; In: zero = set when no list follows, BX = the text, AL = the highest file number, when no list follows, CX = the
;;     routine, which takes a file number in AL
;; Out: BX = the text after the list
.proc VisitFiles
    jne VisitListed
    push bx

    VisitNext:
    push cx
    push ax
    mov dx, AfterNumber-ROM_BASE        ; where the routine returns
    push dx
    push cx                             ; the routine
    or al, al
    ret                                 ; go to it

    AfterNumber:
    pop ax
    pop cx
    dec al
    jns VisitNext
    pop bx

    Return:
    ret

    AfterListed:
    pop cx
    pop bx                              ; the text after the number
    mov al, [bx]
    cmp al, ','
    jne Return
    call GetNextCharacter

    VisitListed:
    push cx
    mov al, [bx]
    cmp al, '#'
    jne ReadNumber
    call GetNextCharacter

    ReadNumber:
    call EvaluateByte
    pop si                              ; BX = the routine, and push the text
    xchg bx, si
    push si
    push bx
    mov dx, AfterListed-ROM_BASE        ; where the routine returns
    push dx
    stc
    jmp bx
.endproc

;; Runs CLOSE: closes the files listed, or all files.
;;
;; In: BX = the text after CLOSE, zero = set when no file numbers follow
;; Errors: Bad file number
.proc CloseStatement
    mov cx, CloseFile-ROM_BASE
    mov al, [HighestFile]
    jmps VisitFiles
.endproc

;; Closes every file, 0 to <HighestFile>, for NEW, RUN, CLEAR, END and the rest.
;;
;; It does nothing after a `LOAD` or `RUN` with `,R`, and while BASIC starts up. While a program is being loaded, file 0
;; stays open.
;;
;; Keeps: BX
;; Also: CLSALL (GWBAS)
.proc CloseAllFiles
    mov al, [KeepFilesOpen]
    or al, al
    js VisitFiles::Return
    mov cx, CloseFile-ROM_BASE
    xor al, al                          ; zero: no file numbers follow
    mov al, [HighestFile]
    jmps VisitFiles
.endproc

;; Finishes starting up: marks all files closed, clears the program and goes to <ResetStackAndPrompt>.
;;
;; While it runs, <KeepFilesOpen> is $FF, so <FindFile> does not read the control blocks.
.proc FinishFileSetup
    xor al, al
    mov ch, al                          ; CH = the file number

    NextFile:
    mov al, ch
    call FindFile
    mov byte [bx], 0                    ; closed
    mov al, [HighestFile]
    inc ch
    sub al, ch
    jae NextFile
    xor al, al
    mov [KeepFilesOpen], al
    call ClearProgram
    mov bx, [ProgramStart]
    dec bx
    mov byte [bx], 0                    ; the end of a line, before the first one
    jmp ResetStackAndPrompt
.endproc

;; Writes a character to the active file, for <PrintCharacter>.
;;
;; The device's routine takes the character from the stack, pops all that is pushed here, and returns to
;; <PrintCharacter>'s caller.
;;
;; In: SP = at BX, then the character in the high byte of a word, with the flags under it
;; Errors: Illegal function call for a device that can't be written to, Bad file mode for a cassette file open for input
.proc PrintToFile
    pop bx
    pop ax                              ; AL = the character
    xchg al, ah
    sahf
    push bx
    push dx
    push cx
    lahf                                ; and push it again
    xchg al, ah
    push ax
    xchg al, ah
    mov bx, [ActiveFile]
    mov al, DEVICE_PRINT
    call CallActiveDevice               ; which returns only for a disk
    int $E3                             ; a hook for Disk and Advanced BASIC
    jmp BadFileNumberError
.endproc

;; Goes to the device's routine for an operation on a file, or returns if the file is on a disk.
;;
;; For a device, the return address is dropped: the device's routine finds on the stack what this routine's caller
;; pushed.
;;
;; In: BX = the file's control block, AL = the operation, such as <DEVICE_PRINT>, CX, DX = operands of the operation
.proc CallActiveDevice
    lahf                                ; push the operation
    xchg al, ah
    push ax
    xchg al, ah
    push dx
    xchg bx, dx                         ; AL = the file's device
    mov bx, FILE_DEVICE
    add bx, dx
    mov al, [bx]
    xchg bx, dx                         ; BX = the control block again
    pop dx
    cmp al, 9
    jae OnDevice
    jmp ReturnForDisk

    OnDevice:
    pop ax                              ; AL = the operation
    xchg al, ah
    sahf
    pop si                              ; drop the return address, and keep BX
    xchg bx, si
    push si
    pop bx
    jmp CallDevice
.endproc

;; Reads the next character of the active file.
;;
;; In: ActiveFile = the file's control block
;; Out: AL = the character, carry = set at the end of the file
;; Errors: Illegal function call for a device that can't be read, Bad file mode for a cassette file open for output
;; Keeps: BX, CX, DX
;; Also: INDSKC (GWBAS)
.proc ReadFileCharacter
    push cx
    push bx
    push dx
    mov bx, [ActiveFile]
    mov al, DEVICE_READ
    call CallActiveDevice               ; the device's routine pops DX, BX and CX and returns
    int $E4                             ; a hook for Disk and Advanced BASIC
    jmp BadFileNumberError
.endproc

;; Pops what <ReadFileCharacter> pushed, and returns. Nothing in this ROM comes here.
.proc ReturnFileCharacter
    pop dx
    pop bx
    pop cx
    ret
.endproc

;; Returns `INPUT$(n[,[#]f])`: a string of the next n characters from the keyboard, or from file f.
;;
;; From the keyboard, the characters are not shown or edited, and Control-C ends the program without a Break message.
;;
;; In: BX = the text, at INPUT
;; Out: AccumulatorLow = the string's descriptor, BX = the text after the function, through <MakeTemporary>
;; Errors: Illegal function call for n = 0, Bad file number, Bad file mode for a cassette file open for output, Input
;;     past end, Out of string space
;; Also: FIXINP (GWBAS)
.proc InputStringFunction
    call GetNextCharacter
    call CheckCharacter
    .byte '$'
    call CheckCharacter
    .byte '('

    ; Save the active file, and use the keyboard unless a file is named.
    push bx
    mov bx, [ActiveFile]
    push bx
    mov bx, 0
    mov [ActiveFile], bx
    pop bx                              ; swap: BX = the text, the old file on the stack
    pop si
    xchg bx, si
    push si
    call EvaluateByte                   ; DL = n
    push dx
    mov al, [bx]
    cmp al, ','
    jne SkipParenthesis
    call GetNextCharacter
    call EvaluateFileNumber             ; make it the active file
    pop bx                              ; the text
    xor al, al                          ; zero is set for a file
    mov al, [bx]

    ;; Also: REDTTY (GWBAS)
    SkipParenthesis:
    lahf                                ; keep zero
    push ax
    call CheckCharacter
    .byte ')'
    pop ax
    sahf
    pop si                              ; BL = n, and push the text
    xchg bx, si
    push si
    lahf
    push ax
    mov al, bl
    or al, al
    jne Reserve
    jmp IllegalFunctionCall             ; no characters

    Reserve:
    push bx
    call ReserveString                  ; room for n
    xchg bx, dx                         ; BX = where they go
    pop cx                              ; CL = n

    ;; Also: FIXLOP (GWBAS)
    NextStringCharacter:
    pop ax                              ; zero = set for a file
    sahf
    lahf
    push ax
    je ReadFromFile
    call WaitForKey                     ; wait for a key
    cmp al, 3
    je StopReading                      ; Control-C

    ;; Also: PUTCHR (GWBAS), CHARCW (GWBAS)
    StoreCharacter:
    mov [bx], al
    inc bx
    dec cl
    jne NextStringCharacter
    pop ax
    sahf
    pop cx                              ; the text
    pop bx                              ; the file that was active before
    mov [ActiveFile], bx
    push cx
    jmp MakeTemporary

    StopReading:
    pop ax
    sahf
    mov bx, [CurrentLine]
    mov [ErrorLine], bx
    pop bx
    jmp ResetStackAndPrompt             ; stop, without the Break message

    ;; Also: DSKCHR (GWBAS)
    ReadFromFile:
    call ReadFileCharacter
    jae StoreIt
    jmp InputPastEndError               ; past the end

    StoreIt:
    jmps StoreCharacter
.endproc

;; Clears the active file's buffer, with a hook first. Nothing in this ROM comes here.
;;
;; In: ActiveFile = the file's control block
;; Out: AL = 0, BX = the buffer
.proc ClearFileBufferHooked
    int $E5                             ; a hook for Disk and Advanced BASIC
    ; Falls into <ClearFileBuffer>.
.endproc

;; Clears the active file's buffer, which has a single byte here.
;;
;; In: ActiveFile = the file's control block
;; Out: AL = 0, BX = the buffer
.proc ClearFileBuffer
    call GetFileBuffer
    push bx
    mov ch, 1                           ; its size
    call ClearBytes

    Return:
    pop bx
    ret
.endproc

;; Stores zeros.
;;
;; In: BX = the first byte, CH = the number of bytes, 0 for 256
;; Out: AL = 0, BX = the address after them, CH = 0
;; Keeps: CL, DX
.proc ClearBytes
    xor al, al

    NextZero:
    mov [bx], al
    inc bx
    dec ch
    jne NextZero
    ret
.endproc

;; Returns the address of the active file's buffer.
;;
;; In: ActiveFile = the file's control block
;; Out: BX = the buffer, DX = <FILE_DATA>
;; Keeps: AL, CX
.proc GetFileBuffer
    mov bx, [ActiveFile]
    mov dx, FILE_DATA
    add bx, dx
    ret
.endproc

;; Pops the operation that <CallActiveDevice> pushed, and returns to its caller because the file is on a disk.
.proc ReturnForDisk
    pop ax
    xchg al, ah
    sahf

    Return:
    ret
.endproc

;; Returns `LOC(f)`. The devices in this ROM have no routine for it.
;;
;; In: AccumulatorLow = the file number
;; Errors: Bad file number, also for a closed file, Illegal function call
.proc LocFunction
    call FindFileOperand
    jne OnDevice
    jmp BadFileNumberError              ; not open

    OnDevice:
    mov al, DEVICE_LOC
    jae OnDisk
    jmp CallDevice

    OnDisk:
    int $E6                             ; a hook for Disk and Advanced BASIC
    jmp BadFileNumberError
.endproc

;; Returns `LOF(f)`. The devices in this ROM have no routine for it.
;;
;; In: AccumulatorLow = the file number
;; Errors: Bad file number, also for a closed file, Illegal function call
.proc LofFunction
    call FindFileOperand
    jne OnDevice
    jmp BadFileNumberError              ; not open

    OnDevice:
    mov al, DEVICE_LOF
    jae OnDisk
    jmp CallDevice

    OnDisk:
    int $E7                             ; a hook for Disk and Advanced BASIC
    jmp BadFileNumberError
.endproc

;; Returns `EOF(f)`: -1 at the end of the file, otherwise 0. Only the cassette has a routine for it.
;;
;; In: AccumulatorLow = the file number
;; Out: AccumulatorLow = the result
;; Errors: Bad file number, also for a closed file, Illegal function call for another device
.proc EofFunction
    call FindFileOperand
    jne OnDevice
    jmp BadFileNumberError              ; not open

    OnDevice:
    mov al, DEVICE_EOF
    jae OnDisk
    jmp CallDevice

    OnDisk:
    int $E8                             ; a hook for Disk and Advanced BASIC
    jmp BadFileNumberError
.endproc

;; Runs a direct statement, unless the line came from a file being loaded: that is a Direct statement in file.
;;
;; It ends at <ExecuteStatement>.
;;
;; In: BX = the text, at the statement
;; Errors: Direct statement in file (66) if <ActiveFile> is set
;; Also: DIRDO (GWBAS)
.proc RunDirectStatement
    call IsFileActive
    jne InFile
    jmp ExecuteStatement                ; the line was typed

    InFile:
    xor al, al
    call CloseFile
    mov dl, $42
    jmp ReportError
.endproc

;; Reads a #file number and a comma, if the text has them, for the statements that read from or print to a file, and
;; makes the file the active one.
;;
;; It does not check the file's mode: the device's routine does.
;;
;; In: BX = the text, AL = its character
;; Out: BX = the text after the comma, or as it was without a #, AL = its character
;; Errors: Bad file number, also for a closed file, Syntax error without a comma
;; Also: FILINP (GWBAS), FILGET (GWBAS)
.proc SelectFileOperand
    cmp al, '#'
    jne ReturnForDisk::Return           ; no file
    call SkipAndEvaluateByte
    call CheckCharacter
    .byte ','
    mov al, dl
    push bx
    call SelectFile
    pop bx
    mov al, [bx]
    ret
.endproc

;; Closes file 0, and returns to the keyboard and the screen.
;;
;; Out: BX = the text pointer saved in <Work>
;; Also: PRGFIN (GWBAS)
.proc CloseProgramFile
    mov cx, SetStack::LoadWork-ROM_BASE ; in <SetStack>, which loads BX from <Work>
    push cx
    xor al, al
    jmp CloseFile
.endproc

;; Reads the next item for INPUT # from the active file, into the variable being read.
;;
;; A number ends at a space or a comma, a string at a comma, or at its closing quotation mark if it starts with one. The
;; end of a line ends either, except between quotation marks. Leading spaces are skipped. The item goes through
;; <InputBuffer>, which cuts it at 255 characters, and <AssignScannedValue> assigns it.
;;
;; In: BX = the text pointer, ValueType = the variable's type, SP = at the variable
;; Errors: Input past end if the file ends before the item starts
;; Also: FILIND (GWBAS)
.proc InputFileItem
    call TestValueType                  ; zero for a string
    mov cx, AssignScannedValue-ROM_BASE ; return through the assignment of the item
    mov dx, $2C20                       ; terminators: DH = a comma and DL = a space, for a number
    jne ReadFileItem
    mov dl, dh                          ; a string: a comma twice
    jmps ReadFileItem
.endproc

;; Runs LINE INPUT #: reads the rest of a line from a file into a string variable.
;;
;; In: BX = the text, at the #
;; Out: BX = the text after the statement, ActiveFile = 0
;; Errors: Bad file number, Input past end, Type mismatch if the variable is not a string
;; Also: DLINE (GWBAS)
.proc LineInputFromFile
    mov cx, FinishPrint-ROM_BASE        ; end there, which sets ActiveFile to 0
    push cx
    call SelectFileOperand              ; AL = the first character after the comma
    call FindVariable                   ; DX = the variable
    call CheckString                    ; it must be a string
    push dx
    mov cx, AssignFromStack-ROM_BASE    ; return through the assignment
    xor al, al                          ; the type of a string, less 3
    mov dh, al                          ; no terminators: the whole line
    mov dl, al
    ; Falls into <ReadFileItem>.
.endproc

;; Reads an item from the active file into <InputBuffer>, makes it a string or a number, and returns to the address in
;; CX with the item's type on the stack.
;;
;; In: BX = the text pointer, AL = the variable's type less 3, with the flags of <TestValueType>, CX = the return
;;     address, DH, DL = the terminators: comma and space for a number, comma twice for a string, zeros for LINE INPUT
;; Out: AccumulatorLow = the number or the string's descriptor, BX = the text pointer
;; Errors: Input past end if the file ends before the item starts
;; Also: INPDOR (GWBAS)
.proc ReadFileItem
    push ax                             ; the type, less 3
    push cx                             ; the return address
    push bx                             ; the text pointer

    SkipSpaces:
    call ReadFileCharacter
    jae CheckSpace
    jmp InputPastEndError

    CheckSpace:
    cmp al, ' '
    jne CheckQuote
    inc dh                              ; LINE INPUT keeps leading spaces
    dec dh
    jne SkipSpaces

    CheckQuote:
    cmp al, $22                         ; a quotation mark
    jne StartItem
    mov ch, al
    mov al, dl
    cmp al, ','                         ; for a string item only
    mov al, ch
    jne StartItem
    mov dh, ch                          ; only another one ends it
    mov dl, ch
    call ReadFileCharacter              ; the character after the mark
    jb EndItem

    ;; Also: NOTQTE (GWBAS)
    StartItem:
    mov bx, InputBuffer                 ; where the item goes
    mov ch, $FF                         ; at most 255 characters

    ;; Also: LOPCRS (GWBAS)
    NextItemCharacter:
    mov cl, al
    mov al, dh
    cmp al, $22
    mov al, cl
    je CheckTerminator                  ; between quotation marks, Return and line feed count as text
    cmp al, $0D
    push bx                             ; the item's end, for RestoreEnd
    je SkipLineFeed                     ; Return ends the item
    pop bx
    cmp al, $0A
    jne CheckTerminator

    ; A line feed: a string item drops it, a number or LINE INPUT stores it.
    mov cl, al
    mov al, dl
    cmp al, ','
    mov al, cl
    je AfterLineFeed
    call StoreItemCharacter

    ; A Return after a line feed does not end the item. Only LINE INPUT stores it.
    AfterLineFeed:
    push bx
    call ReadFileCharacter
    pop bx
    jb EndItem
    cmp al, $0D
    jne CheckTerminator
    mov al, dl
    cmp al, ' '
    je ReadNext
    cmp al, ','
    mov al, $0D
    je ReadNext

    ;; Also: NOTQTL (GWBAS)
    CheckTerminator:
    or al, al
    je ReadNext                         ; zeros are dropped, LINE INPUT's terminators match nothing
    cmp al, dh
    je EndItem
    cmp al, dl
    je EndItem
    call StoreItemCharacter

    ;; Also: LPCRGT (GWBAS)
    ReadNext:
    push bx
    call ReadFileCharacter
    pop bx
    jae NextItemCharacter

    ;; Also: QUITSI (GWBAS)
    EndItem:
    push bx                             ; where the item ends
    cmp al, $22
    je SkipTrailing
    cmp al, ' '
    jne RestoreEnd                      ; ended by anything but these: skip nothing

    ; Skip the spaces after the item, and a comma or Return after them.
    ;; Also: MORSPC (GWBAS)
    SkipTrailing:
    call ReadFileCharacter
    jb RestoreEnd
    cmp al, ' '
    je SkipTrailing
    cmp al, ','
    je RestoreEnd
    cmp al, $0D
    jne PutBack

    ;; Also: ICASLF (GWBAS)
    SkipLineFeed:
    int $E1                             ; a hook for Disk and Advanced BASIC
    je RestoreEnd                       ; zero is still set from the Return

    ; Anything else is read again, as part of the next item.
    PutBack:
    mov bx, [ActiveFile]
    mov cl, al
    mov al, DEVICE_UNREAD
    call CallActiveDevice               ; the device's routine goes on at RestoreEnd
    int $E2                             ; a hook for Disk and Advanced BASIC
    jmp BadFileNumberError
.endproc

;; Pops the address where the item ends and finishes the item. The devices' routines that put a character back end here.
;;
;; In: SP = at where the item ends, then as for <FinishItem>
;; Also: NOSKCR (GWBAS)
.proc RestoreEnd
    pop bx
    ; Falls into <FinishItem>.
.endproc

;; Ends the item in <InputBuffer>, makes it a string or a number, and returns to the address <ReadFileItem> was given.
;;
;; In: BX = where the item ends, DL = a space for a number, SP = at the text pointer, then the return address
;; Out: AccumulatorLow = the number or the string's descriptor, BX = the text pointer
;; Also: QUIT2B (GWBAS)
.proc FinishItem
    mov byte [bx], 0                    ; end the item
    mov bx, InputComma                  ; one before the item
    mov al, dl
    sub al, ' '
    je ConvertNumericItem
    mov ch, 0
    call ScanToDelimiter                ; a string, up to the zero
    pop bx                              ; the text pointer
    ret                                 ; to the assignment
.endproc

;; Converts the item in <InputBuffer> to a number, in double precision for a double-precision variable, and returns as
;; <FinishItem> does.
;;
;; In: BX = the address before the item, ValueType = the variable's type, SP = at the text pointer, then the return
;;     address
;; Out: the accumulator = the number, BX = the text pointer
;; Also: NUMIMK (GWBAS)
.proc ConvertNumericItem
    call TestValueType                  ; carry = clear for a double
    lahf
    push ax
    call GetNextCharacter               ; the first character
    pop ax
    sahf
    lahf
    push ax
    jae CheckDouble
    call ParseNumber

    CheckDouble:
    pop ax
    sahf
    jb RestoreText
    call ParseDouble

    RestoreText:
    pop bx

    Return:
    ret
.endproc

;; Stores a character of the item <ReadFileItem> is reading. The 255th one ends the item: it then drops its return
;; address and goes to <FinishItem>. A zero is not stored.
;;
;; In: AL = the character, BX = where it goes, CH = the room left
;; Out: BX = the address after it, CH = the room left
;; Also: STRCHR (GWBAS)
.proc StoreItemCharacter
    or al, al
    je ConvertNumericItem::Return
    mov [bx], al
    inc bx
    dec ch
    jne ConvertNumericItem::Return
    pop cx                              ; full: drop the return address
    jmps FinishItem
.endproc

;; Runs BSAVE: writes a block of memory to the cassette, `BSAVE name,offset,length`.
;;
;; In: BX = the text after BSAVE
;; Out: BX = the text after the statement
;; Errors: Syntax error, Bad file number, Bad file mode for a device other than the cassette, Type mismatch
.proc BsaveStatement
    call ReadBlockOperands              ; CX = the offset, SaveEnd
    mov [MemoryTransfer], al            ; $FF: a memory image
    inc al
    je OpenOutput
    jmp SyntaxError                     ; the offset and the length must both be there

    OpenOutput:
    push bx
    push cx
    mov dl, 2                           ; file 0, for output
    call OpenFile
    pop bx                              ; the offset
    call WriteMemoryBlock
    xor al, al
    mov [MemoryTransfer], al
    jmp FinishSave                      ; close the file
.endproc

;; Runs BLOAD: reads a memory image from the cassette, `BLOAD name[,offset]`. Without an offset it goes where it was
;; saved from.
;;
;; In: BX = the text after BLOAD
;; Out: BX = the text after the statement
;; Errors: Syntax error, Bad file number, Bad file mode for a device other than the cassette, Type mismatch
;; Also: BLOAD (GWBAS)
.proc BloadStatement
    call ReadBlockOperands              ; CX = the offset
    or al, al
    je OpenInput
    inc al                              ; 2 for a name alone
    jne OpenInput
    jmp SyntaxError                     ; a length

    ;; Also: BLODP (GWBAS)
    OpenInput:
    dec al
    mov [MemoryTransfer], al            ; $FF: use the offset, 1: use the file's address
    push bx
    push cx
    xor al, al                          ; file 0, for input
    mov dl, 1
    call OpenFile
    pop bx                              ; the offset
    call ReadMemoryBlock
    xor al, al
    mov [MemoryTransfer], al
    pop bx
    jmp CloseFile
.endproc

;; Reads the operands of BSAVE and BLOAD: a file name, then perhaps an offset, then perhaps a length.
;;
;; In: BX = the text
;; Out: AL = 1 for a name alone, 0 for a name and an offset, $FF for all three, DH = the device number, FileName = the
;;     name, CX = the offset if there is one, SaveEnd = the offset plus the length if there is one, BX = the text
;; Errors: Syntax error if anything follows, Bad file number, Overflow, Type mismatch
;; Also: BPARMS (GWBAS)
.proc ReadBlockOperands
    call EvaluateFileName
    push dx                             ; the device
    dec bx
    call GetNextCharacter
    pop dx
    jne ReadOffset
    mov al, 1
    ret

    ReadOffset:
    push dx
    call CheckCharacter
    .byte ','
    call EvaluateOffset
    push dx
    dec bx
    call GetNextCharacter
    jne ReadLength
    pop cx
    pop dx
    xor al, al
    ret

    ;; Also: BPARM3 (GWBAS)
    ReadLength:
    call CheckCharacter
    .byte ','
    call EvaluateOffset                 ; DX = the length
    pop cx
    xchg bx, dx
    add bx, cx
    mov [SaveEnd], bx
    xchg bx, dx
    dec bx
    call GetNextCharacter
    je ReturnAll
    jmp SyntaxError

    ReturnAll:
    pop dx
    mov al, $FF
    ret
.endproc

;; Evaluates the expression at BX as an address or length, -32768 to 65535.
;;
;; In: BX = the text
;; Out: DX = the value, BX = the text after the expression
;; Errors: Overflow, Type mismatch
.proc EvaluateOffset
    call EvaluateExpression
    push bx
    call ConvertToAddress
    pop dx
    xchg bx, dx
    ret
.endproc

;; Encodes the program in place, from <ProgramStart> to <VariablesStart>, for `SAVE` with `,P`.
;;
;; Each byte becomes ((byte - CH) XOR key 1 XOR key 2) + CL. CH counts down from 13 to 1 and CL from 11 to 1, over and
;; over. Key 1 is the byte at offset CL of <ExpCoefficients>, key 2 the byte at offset CH of <LogNumerator>: two
;; coefficient tables of the mathematics, which are at hand as arbitrary bytes. <DecodeProgram> undoes it.
.proc EncodeProgram
    mov cx, $0D0B                       ; CH = 13, CL = 11
    mov bx, [ProgramStart]
    xchg bx, dx                         ; DX = the byte to encode

    ;; Also: ENCDBL (GWBAS)
    NextEncoded:
    mov bx, [VariablesStart]
    cmp bx, dx
    jne EncodeByte

    ;; Also: RET12 (GWBAS)
    Return:
    ret

    EncodeByte:
    mov bx, ExpCoefficients-ROM_BASE
    mov al, bl
    add al, cl
    mov bl, al
    mov al, bh
    adc al, 0
    mov bh, al                          ; BX = the table + CL
    mov si, dx
    lodsb
    sub al, ch
    cs
    xor al, [bx]
    push ax
    mov bx, LogNumerator-ROM_BASE
    mov al, bl
    add al, ch
    mov bl, al
    mov al, bh
    adc al, 0
    mov bh, al                          ; BX = the table + CH
    pop ax
    cs
    xor al, [bx]
    add al, cl
    mov di, dx
    stosb
    inc dx
    dec cl
    jne CountThirteen
    mov cl, 11

    ;; Also: CNTZER (GWBAS)
    CountThirteen:
    dec ch
    jne NextEncoded
    mov ch, 13
    jmps NextEncoded
.endproc

;; Decodes a protected program in place, from <ProgramStart> to <VariablesStart>, undoing <EncodeProgram>.
;;
;; Each byte becomes ((byte - CL) XOR key 2 XOR key 1) + CH, with the keys and the counts of <EncodeProgram>.
;; Also: PROLOD (GWBAS), PDECOD (GWBAS)
.proc DecodeProgram
    mov cx, $0D0B                       ; CH = 13, CL = 11
    mov bx, [ProgramStart]
    xchg bx, dx                         ; DX = the byte to decode

    ;; Also: DECDBL (GWBAS)
    NextDecoded:
    mov bx, [VariablesStart]
    cmp bx, dx
    je EncodeProgram::Return
    mov bx, LogNumerator-ROM_BASE
    mov al, bl
    add al, ch
    mov bl, al
    mov al, bh
    adc al, 0
    mov bh, al                          ; BX = the table + CH
    mov si, dx
    lodsb
    sub al, cl
    cs
    xor al, [bx]
    push ax
    mov bx, ExpCoefficients-ROM_BASE
    mov al, bl
    add al, cl
    mov bl, al
    mov al, bh
    adc al, 0
    mov bh, al                          ; BX = the table + CL
    pop ax
    cs
    xor al, [bx]
    add al, ch
    mov di, dx
    stosb
    inc dx
    dec cl
    jne CountThirteen
    mov cl, 11

    ;; Also: CNTZR2 (GWBAS)
    CountThirteen:
    dec ch
    jne NextDecoded
    mov ch, 13
    jmps NextDecoded
.endproc

;; Refuses a direct statement that could reveal or change a protected program, such as `POKE` or `PEEK`.
;;
;; Errors: Illegal function call in direct mode when a protected program is loaded
;; Keeps: BX, CX, DX
;; Also: PRODIR (GWBAS)
.proc CheckDirectProtection
    push bx
    mov bx, [CurrentLine]
    mov al, bh
    and al, bl
    pop bx
    inc al                              ; zero for line $FFFF, direct mode
    je CheckProtection
    ret                                 ; running a program
.endproc

;; Refuses to list, change or save a protected program.
;;
;; The flags stay as they were.
;;
;; Errors: Illegal function call if a protected program is loaded
;; Keeps: AL, BX, CX, DX
;; Also: PROCHK (GWBAS)
.proc CheckProtection
    lahf
    push ax
    mov al, [ProtectedProgram]
    or al, al
    je NotProtected
    jmp IllegalFunctionCall

    NotProtected:
    pop ax
    sahf
    ret
.endproc

;; Reads the first point of the graphics LINE statement. Without one, when the text goes on with the minus sign, it is
;; the last point.
;;
;; An @ before the point is skipped.
;;
;; In: BX = the text
;; Out: CX = x, DX = y, BX = the text after the point, and what <SetPoint> stores
;; Errors: Syntax error, Overflow, Type mismatch
;; Also: SCAN1 (GWBAS)
.proc ScanLineStart
    mov al, [bx]
    cmp al, '@'
    jne CheckMinus
    call GetNextCharacter

    CheckMinus:
    mov cx, 0                           ; no distance from the last point
    mov dh, ch
    mov dl, cl
    cmp al, TOKEN_MINUS                 ; zero = set, as for STEP
    je SetPoint
    ; Falls into <ScanCoordinates>.
.endproc

;; Reads a point, `(x,y)` or `STEP(x,y)`, for the graphics statements and `POINT`.
;;
;; In: BX = the text
;; Out: CX = x, DX = y, BX = the text after the point, and what <SetPoint> stores
;; Errors: Syntax error, Overflow, Type mismatch
;; Also: SCAND (GWBAS)
.proc ScanCoordinates
    mov al, [bx]
    cmp al, TOKEN_STEP
    pushf                               ; zero = set for STEP
    jne ReadPair
    call GetNextCharacter

    ReadPair:
    call CheckCharacter
    .byte '('
    call EvaluateInteger
    push dx                             ; x
    call CheckCharacter
    .byte ','
    call EvaluateInteger                ; DX = y
    call CheckCharacter
    .byte ')'
    pop cx                              ; CX = x
    popf
    ; Falls into <SetPoint>.
.endproc

;; Makes a point the last point, <LastX> and <LastY>, and the end of a line, <PointX> and <PointY>.
;;
;; In: CX = x, DX = y, zero = set to count them from the last point
;; Out: CX = x, DX = y, on the screen's own scale, which may be off the screen
;; Keeps: BX
;; Also: SCANN (GWBAS)
.proc SetPoint
    push bx
    mov bx, [LastX]
    je AddX
    mov bx, 0

    ;; Also: SCXREL (GWBAS)
    AddX:
    lahf                                ; take zero over the ADD
    add bx, cx
    rcr si, 1
    sahf
    rcl si, 1
    mov [LastX], bx
    mov [PointX], bx
    mov cx, bx
    mov bx, [LastY]
    je AddY
    mov bx, 0

    AddY:
    add bx, dx
    mov [LastY], bx
    mov [PointY], bx
    xchg bx, dx
    pop bx
    ret
.endproc
