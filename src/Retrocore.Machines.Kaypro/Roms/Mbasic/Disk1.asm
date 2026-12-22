; retrocore: style=strict
;; MBASIC 5.21: DISK FILES, PART 1 (DSKCOM)
;;
;; The disk statements and functions that work on a file through its data block, as GW-BASIC's DSKCOM.ASM has
;; them, in the same order, and the first of the CP/M file routines under them. Runs at $5161-$563F. In order:
;;
;; - `MKI$`, `MKS$` and `MKD$` (<MkiFunction> and the rest) turn a number into a string of its 2, 4 or 8 bytes, and
;;   CVI, CVS and CVD (<CviFunction> and the rest) turn one back, for random files' FIELD buffers.
;; - <InputFileItem> and <LineInputFromFile> read an item for INPUT # and LINE INPUT # from a sequential file, through
;;   <ReadFileCharacter> (Disk2.asm), into <InputBuffer>, and hand it to the assignment code.
;; - <OpenProgramFile> and <OpenProgramFile::WithMode> open a program file as file 0 through <OpenFile> (Disk2.asm).
;;   LOAD, RUN "file" (<RunFile>), CHAIN (<LoadStatement::FromChain>) and the command line's file (<FinishStartup>,
;;   Init.asm) then read it: a binary file ($FF, or $FE when protected) straight into the program area
;;   (<LoadBinaryProgram>), an ASCII one a line at a time through <CommandLoop>, as if typed
;;   (<MergeStatement::ReadLines>). MERGE (<MergeStatement::ReadProgram>) takes only ASCII. <RunDirectStatement> stops
;;   a direct statement in such a file.
;; - SAVE writes the program in binary (<SaveBinaryProgram>), protected (<SaveProtectedProgram>) or as ASCII through
;;   LIST.
;; - CLOSE calls <CloseFile> for each file named, or for every file; <CloseAllFiles> closes them all for NEW, RUN and
;;   the rest.
;; - FIELD carves a random file's FIELD buffer into string variables; LSET and RSET copy a string into one.
;; - `INPUT$` (<InputStringFunction>) reads a count of characters from the keyboard or a file, and EOF (<EofFunction>)
;;   tests a file's end.
;; - <WriteFileBuffer> writes a data block's sector buffer to its file, and <CloseFile> closes a file.
;;
;; Numbers and strings pass through the floating accumulator, FAC (<AccumulatorLow>, holding a string's descriptor),
;; with its type in <ValueType>.
;;
;; Each open file has a data block, which <FileBlocks> points to by file number; <ActiveFile> points to the one being
;; read or written, zero for the console. File 0 is BASIC's own, for LOAD, SAVE, MERGE and CHAIN. <LayOutMemory>
;; (Init.asm) lays the blocks out. A block holds the file's mode, its CP/M file control block (FCB), counts and a
;; 128-byte sector buffer (the fields of <FileData> in Equates.asm); a block for files 1 and up goes on with a random
;; file's record size and FIELD buffer.
;;
;; The CP/M calls go through the BDOS (<Bdos>) with the function in C and the FCB or address in DE. Their numbers are
;; the BDOS_ constants in Equates.asm. Version 1 CP/M has only the sequential reads and writes (<BDOS_READ>,
;; <BDOS_WRITE>), so <Initialize> picks the functions BASIC uses for its records by the version (<ReadFunction>,
;; <WriteFunction>).

;; `MKI$`(n): the integer n as a string of its 2 bytes.
;;
;; `MKS$` and `MKD$` enter below, setting the length for a single (4 bytes) or double (8). <ConvertToType> converts
;; the argument to that type, <ReserveString> makes room for the string, <StoreNumberAtHl> copies the floating
;; accumulator into it, and <StoreOneCharacter::Finish> returns it as a temporary.
;;
;; In:    AccumulatorLow = n, the argument
;; Out:   AccumulatorLow = the string's descriptor, ValueType = 3, a string
;; Entry: Mks = `MKS$`, 4 bytes, Mkd = `MKD$`, 8 bytes
.proc MkiFunction
    LD A,$02                        ; the type, and the length: integer
    .byte $01                       ; LD BC,nn: skips the next instruction
    Mks:
    LD A,$04                        ; single
    .byte $01                       ; LD BC,nn: skips the next instruction
    Mkd:
    LD A,$08                        ; double
    PUSH AF
    CALL ConvertToType              ; the argument to that type
    POP AF
    CALL ReserveString              ; room for A bytes
    LD HL,[DescriptorText]          ; where the string's text goes
    CALL StoreNumberAtHl            ; copy the number there
    JP StoreOneCharacter::Finish    ; return the string
.endproc

;; CVI(s$): the integer whose 2 bytes are the start of s$.
;;
;; CVS and CVD enter below for a single or a double. The string must be at least as long as the number, or it
;; is an Illegal function call.
;;
;; In:    AccumulatorLow = the string's descriptor
;; Out:   AccumulatorLow = the number, ValueType = its type
;; Errors: Illegal function call (<IllegalFunctionCall>) if the string is too short
;; Entry: Cvs = CVS, 4 bytes, Cvd = CVD, 8 bytes
;; Also: CVI (GWBAS)
.proc CviFunction
    LD A,$01                        ; the type less one, the length less one: integer
    .byte $01                       ; LD BC,nn: skips the next instruction
    ;; Also: CVS (GWBAS)
    Cvs:
    LD A,$03                        ; single
    .byte $01                       ; LD BC,nn: skips the next instruction
    ;; Also: CVD (GWBAS)
    Cvd:
    LD A,$07                        ; double
    PUSH AF
    CALL FreeStringOperand          ; HL = the descriptor, freeing a temporary
    POP AF
    CP [HL]
    JP NC,IllegalFunctionCall       ; shorter than the number: IllegalFunctionCall
    INC A
    LD [ValueType],A                ; the number's type
    INC HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A                          ; HL = the string's text
    JP LoadNumber                   ; into the floating accumulator
.endproc

;; Reads the next item for INPUT # from the sequential file <ActiveFile>, into the variable being read.
;;
;; A number ends at a space, a comma or the end of a line; a string at a comma or the end of a line, or at its closing
;; quote if it starts with one. Leading spaces are skipped. The item goes to <InputBuffer> and on to
;; <AssignScannedValue>, which assigns it, by the return address pushed here. It goes on at <ReadFileItem>, which LINE
;; INPUT # enters with no terminators, to take the whole line. The item is cut at 255 characters (<StoreItemCharacter>).
;;
;; In:    HL = the text, ValueType = the variable's type
;; Out:   NewDescriptor = a string item, through <ScanString::UntilBOrD>, AccumulatorLow = a number, through
;;   <ParseNumber>
;; Errors: Input past end (<InputPastEndError>) at the end of the file before anything is read
;; Also: FILIND (GWBAS)
.proc InputFileItem
    CALL TestValueType              ; zero for a string
    LD BC,AssignScannedValue        ; return through the assignment of the item
    LD DE,(',' << 8) | ' '          ; terminators: a space and a comma, for a number
    JP NZ,ReadFileItem
    LD E,D                          ; a string: both terminators a comma
    JP ReadFileItem
.endproc

;; LINE INPUT #: reads the rest of a line from a sequential file into a string variable.
;;
;; In:    HL = the text, after LINE INPUT
;; Out:   HL = the text after the statement, ActiveFile = 0, cleared by <FinishPrint> on the way out
;; Errors: Input past end (<InputPastEndError>), Type mismatch (<TypeMismatchError>) if the variable is not a string
;; Also: DLINE (GWBAS)
.proc LineInputFromFile
    CALL ReadInputFileNumber        ; the file number, into ActiveFile
    CALL FindVariable               ; DE = the variable
    CALL CheckString                ; FRCSTR: it must be a string
    LD BC,FinishPrint               ; back to the console when done
    PUSH BC
    PUSH DE                         ; the variable
    LD BC,AssignFromStack           ; assign the string to it
    XOR A                           ; a string
    LD D,A                          ; no terminators: the whole line
    LD E,A
.endproc

;; Reads an item from a sequential file into <InputBuffer>, makes it a string or a number, and returns to the address
;; in BC.
;;
;; In:    HL = the text, A = the variable's type less 3, zero for a string, BC = the return address, D and E = the
;;   terminators, zero for none
;; Out:   NewDescriptor = a string item, AccumulatorLow = a number, HL = the text
;; Errors: Input past end (<InputPastEndError>)
;; Also: INPDOR (GWBAS)
.proc ReadFileItem
    PUSH AF                         ; the type, less 3
    PUSH BC                         ; the return address
    PUSH HL                         ; the text
    ;; Also: NOTNWT (GWBAS)
    SkipSpaces:
    CALL ReadFileCharacter          ; the next character
    JP C,InputPastEndError          ; the end of the file
    CP ' '
    JP NZ,CheckQuote
    INC D                           ; LINE INPUT keeps leading spaces
    DEC D
    JP NZ,SkipSpaces                ; skip it
    CheckQuote:
    CP '"'
    JP NZ,StartItem
    LD B,A
    LD A,E
    CP ','                          ; a quote only starts a string
    LD A,B
    JP NZ,StartItem
    LD D,B                          ; only a quote ends it
    LD E,B
    CALL ReadFileCharacter          ; past the quote
    JP C,EndItem                    ; the end of the file
    ;; Also: NOTQTE (GWBAS)
    StartItem:
    LD HL,InputBuffer               ; InputBuffer, where the item goes
    LD B,$FF                        ; at most 255 characters
    ;; Also: LOPCRS (GWBAS)
    NextCharacter:
    LD C,A
    LD A,D
    CP '"'
    LD A,C
    JP Z,CheckTerminator            ; in quotes, returns and line feeds are text
    CP Ascii::CR
    PUSH HL
    JP Z,SkipLineFeed               ; a return ends the item: eat a line feed after it
    POP HL
    CP Ascii::LF
    JP NZ,CheckTerminator
    LD C,A                          ; a line feed: dropped from an unquoted string, else kept
    LD A,E
    CP ','
    LD A,C
    CALL NZ,StoreItemCharacter
    CALL ReadFileCharacter
    JP C,EndItem
    CP Ascii::CR                    ; a return after the line feed?
    JP NZ,CheckTerminator
    LD A,E
    CP ' '
    JP Z,ReadNext                   ; a number ignores it
    CP ','
    LD A,Ascii::CR
    JP Z,ReadNext                   ; so does an unquoted string
    ;; Also: NOTQTL (GWBAS)
    CheckTerminator:
    OR A
    JP Z,ReadNext                   ; zeros are dropped: zero ends the item for ScanString::UntilBOrD
    CP D
    JP Z,EndItem                    ; a terminator
    CP E
    JP Z,EndItem
    CALL StoreItemCharacter
    ;; Also: LPCRGT (GWBAS)
    ReadNext:
    CALL ReadFileCharacter
    JP NC,NextCharacter
    ;; Also: QUITSI (GWBAS)
    EndItem:
    PUSH HL                         ; where the item ends
    CP '"'
    JP Z,SkipTrailing               ; after a quote, skip spaces and a comma or line end
    CP ' '
    JP NZ,RestoreEnd                ; ended by anything but a space: skip nothing
    ;; Also: MORSPC (GWBAS)
    SkipTrailing:
    CALL ReadFileCharacter
    JP C,RestoreEnd
    CP ' '
    JP Z,SkipTrailing
    CP ','
    JP Z,RestoreEnd                 ; a comma: skipped
    CP Ascii::CR
    JP NZ,BackUp                    ; anything else is read again
    ;; Also: ICASLF (GWBAS)
    SkipLineFeed:
    CALL ReadFileCharacter
    JP C,RestoreEnd
    CP Ascii::LF
    JP Z,RestoreEnd                 ; a line feed after the return: skipped
    ;; Also: BAKUPT (GWBAS)
    BackUp:
    LD HL,[ActiveFile]
    LD BC,FileData::BYTES_LEFT
    ADD HL,BC
    INC [HL]                        ; back up over the character: one more to read
    ;; Also: NOSKCR (GWBAS)
    RestoreEnd:
    POP HL
    ;; Also: QUIT2B (GWBAS)
    ConvertItem:
    LD [HL],$00                     ; end the item
    LD HL,InputBuffer-1             ; HL = the item, less one, as GetNextCharacter wants it
    LD A,E
    SUB ' '
    JP Z,ScanItemNumber             ; a number
    LD B,D                          ; B = the quote, or a comma for an unquoted string
    LD D,$00
    CALL ScanString::UntilBOrD      ; the item as a string
    POP HL                          ; the text
    RET                             ; to the assignment
.endproc

;; Scans the number read into <InputBuffer> by <InputFileItem> as the type of the variable being read.
;;
;; The text pointer is on the stack.
;;
;; In:    HL = <InputBuffer>-1, the item less one, ValueType = the variable's type
;; Out:   AccumulatorLow = the number, HL = the text
;; Also: NUMIMK (GWBAS)
.proc ScanItemNumber
    CALL TestValueType              ; carry for an integer or single
    PUSH AF
    CALL GetNextCharacter           ; the first character
    POP AF
    PUSH AF
    CALL C,ParseNumber              ; an integer or single
    POP AF
    CALL NC,ParseDouble             ; a double, keeping its digits
    POP HL                          ; the text
    RET
.endproc

;; Stores a character of the item <InputFileItem> is reading, ending the item if <InputBuffer> is full.
;;
;; A zero is not stored. When the 255th character is stored, it drops its return address and ends the item
;; at <ReadFileItem::ConvertItem>.
;;
;; In:    A = the character, HL = where it goes, B = the room left
;; Out:   HL = past the character, B = the room left
;; Also: STRCHR (GWBAS)
.proc StoreItemCharacter
    OR A
    RET Z                           ; never store a zero
    LD [HL],A
    INC HL
    DEC B
    RET NZ
    POP BC                          ; full: drop the return address
    JP ReadFileItem::ConvertItem
.endproc

;; Opens the program file named at HL for input as file 0, for LOAD, RUN, MERGE and CHAIN.
;;
;; <OpenProgramFile::WithMode> opens it in the mode in D, for SAVE. <OpenFile> (Disk2.asm) reads the name and opens the
;; file.
;;
;; In:    HL = the text, at the file name
;; Out:   HL = the text after the name, ActiveFile = file 0's data block
;; Entry: WithMode = opens it in the mode in D
;; Also: PRGFLI (GWBAS)
.proc OpenProgramFile
    LD D,FILE_MODE_SEQUENTIAL_INPUT ; sequential input
    ;; Also: PRGFL2 (GWBAS)
    WithMode:
    XOR A                           ; file 0
    JP OpenFile
.endproc

;; RUN "file": loads a program from a file and runs it, closing the files first.
;;
;; It is LOAD with its run flag set: the OR below sets A nonzero and skips LOAD's XOR A. <RunStatement> comes here when
;; a file name follows, and <FinishStartup> (Init.asm) for a file named on the command line.
;;
;; In:    HL = the text, at the file name
;; Also: LRUN (GWBAS)
.proc RunFile
    .byte $F6                       ; OR n: A nonzero, to run, and skips the XOR A
.endproc

;; LOAD "file"[,R]: loads a program from a file, binary or ASCII, closing the files first unless ,R is given.
;;
;; ,R runs it and leaves the files open, as CHAIN does: <LoadStatement::FromChain> sets <HighestFile>, saved in
;; <SavedFileCount>, to zero so that <EraseProgram> closes no files. File 0, being read, is kept from being closed in
;; either case by pointing its <FileBlocks> entry at a zero byte in <DefaultDma>. A file that starts with $FF (or $FE,
;; protected) is loaded byte for byte (<LoadBinaryProgram>); any other is read through <CommandLoop>, a line at a time,
;; as if typed (<MergeStatement::ReadLines>). <RunAfterLoad> says whether to run the program when it is in.
;;
;; It ends at <ReadyForCommand>, at <NextStatement> to run, or at <FinishChain> for CHAIN for a binary file, and at
;; <CommandLoop> for an ASCII one.
;;
;; In:    HL = the text, at the file name, A = 0 (nonzero from <RunFile>, to run)
;; Errors: Out of memory (<ProgramTooLargeError>) if the program does not fit
;; Entry: FromChain = from CHAIN: run, leaving the files open, SetRunFlag = the run flag on the stack
;; Also: LOAD (GWBAS)
.proc LoadStatement
    XOR A                           ; LOAD: don't run
    PUSH AF
    CALL OpenProgramFile            ; open the file as file 0
    LD A,[HighestFile]
    LD [SavedFileCount],A           ; saved, to be restored after EraseProgram
    DEC HL
    CALL GetNextCharacter
    JP Z,SetRunFlag                 ; no ,R
    CALL CheckCharacter
    .byte ','
    CALL CheckCharacter
    .byte 'R'
    JP NZ,SyntaxError               ; nothing may follow
    POP AF                          ; drop the run flag: ,R runs
    ;; Also: CHNENT (GWBAS)
    FromChain:
    XOR A
    LD [HighestFile],A              ; HighestFile = 0: close no files
    .byte $F6                       ; OR n: A = $F1, nonzero, to run, and skips the POP AF
    ;; Also: NOTRNL (GWBAS)
    SetRunFlag:
    POP AF                          ; the run flag
    LD [RunAfterLoad],A
    LD HL,DefaultDma
    LD [HL],$00                     ; a closed file's mode
    LD [FileBlocks],HL              ; FileBlocks for file 0: so EraseProgram leaves it open
    CALL EraseProgram               ; clear the program and variables, close the files
    LD A,[SavedFileCount]
    LD [HighestFile],A              ; HighestFile back
    LD HL,[ProgramFile]             ; file 0's data block
    LD [FileBlocks],HL              ; back in FileBlocks
    LD [ActiveFile],HL              ; read the program from file 0
    LD HL,[CurrentLine]
    INC HL
    LD A,H
    AND L
    INC A
    JP NZ,ReadHeader                ; not $FFFE, during Initialize
    LD [CurrentLine],HL             ; $FFFF: a direct line, so a Control-C doesn't leave BASIC
    ;; Also: NOTINI (GWBAS)
    ReadHeader:
    CALL ReadFileCharacter          ; the first byte
    JP C,CommandLoop                ; an empty file
    CP $FE
    JP NZ,CheckBinary
    LD [ProtectedProgram],A         ; a protected program
    JP LoadBinaryProgram
    ;; Also: NTPROL (GWBAS)
    CheckBinary:
    INC A
    JP NZ,MergeStatement::ReadLines ; not $FF: an ASCII file
.endproc

;; Loads the binary program from file 0 into the program area, links it and, by <RunAfterLoad>, runs it.
;;
;; The bytes go from <ProgramStart> up through <ReadFileByte> (Disk2.asm), which reads them raw, to the end of the
;; file; a program that would come within 86 bytes of <StringsBottom> is Out of memory. A protected program is decoded
;; by <DecodeProgram>. <ResetProgramState> then clears the variables and closes file 0, with <HighestFile> zero so
;; that no other file is closed.
;;
;; It ends at <FinishChain> for CHAIN, at <ReadyForCommand> for LOAD, or at <NextStatement> to run.
;;
;; In:    ActiveFile = file 0, past the header byte
;; Errors: Out of memory (<ProgramTooLargeError>)
;; Also: BINLOD (GWBAS)
.proc LoadBinaryProgram
    LD HL,[ProgramStart]
    ;; Also: FSTLOD (GWBAS)
    NextByte:
    EX DE,HL
    LD HL,[StringsBottom]
    LD BC,$FFAA                     ; -86: leave room below the strings
    ADD HL,BC
    CALL CompareHlDe
    EX DE,HL
    JP C,ProgramTooLargeError       ; full
    CALL ReadFileByte               ; the next byte, carry at the end of the file
    LD [HL],A
    INC HL
    JP NC,NextByte
    LD [VariablesStart],HL          ; the end, for decoding
    LD A,[ProtectedProgram]
    OR A
    CALL NZ,DecodeProgram           ; decode a protected program
    CALL LinkProgram                ; fix the line links
    INC HL                          ; HL = the two zeros at the end
    INC HL
    LD [VariablesStart],HL
    LD HL,HighestFile
    LD A,[HL]
    LD [SavedFileCount],A
    LD [HL],$00                     ; zero, so ResetProgramState closes only file 0
    CALL ResetProgramState          ; clear the variables, close file 0
    LD A,[SavedFileCount]
    LD [HighestFile],A              ; HighestFile back
    LD A,[Chaining]
    OR A
    JP NZ,FinishChain               ; back to CHAIN
    LD A,[RunAfterLoad]
    OR A
    JP Z,ReadyForCommand
    JP NextStatement                ; run it
.endproc

;; Ends reading or writing a program file: back to the console, close file 0, and the text pointer back.
;;
;; Out:   HL = the text pointer saved in <Work> (<LoadWorkAndReturn>), ActiveFile = 0
;; Also: PRGFIN (GWBAS)
.proc CloseProgramFile
    CALL FinishPrint                ; ActiveFile = 0, A = 0
    CALL CloseFile                  ; close file 0
    JP LoadWorkAndReturn
.endproc

;; Out of memory while loading: clears the partly loaded program and reports the error.
;;
;; Errors: Out of memory, through <OutOfMemoryError>
;; Also: OUTLOD (GWBAS)
.proc ProgramTooLargeError
    CALL EraseProgram
    JP OutOfMemoryError
.endproc

;; MERGE "file": merges the lines of an ASCII program file into the program.
;;
;; It drops <NextStatement>'s return address, since <CommandLoop> takes over; <MergeStatement::ReadProgram> reads the
;; file, and CHAIN MERGE enters there. Binary and protected files are a Bad file mode. <MergeStatement::ReadLines>
;; backs up over the first character and goes to <CommandLoop>, which reads the file's lines as if typed until its
;; end.
;;
;; It ends at <CommandLoop>.
;;
;; In:    HL = the text, at the file name
;; Errors: Bad file mode (<BadFileModeError>) for a binary file, Syntax error if anything follows the name
;; Entry: ReadProgram = file 0 open: read it, ReadLines = back up over the file's first character and read it
;; Also: MERGE (GWBAS)
.proc MergeStatement
    POP BC                          ; drop NextStatement's return
    CALL OpenProgramFile            ; open the file as file 0
    DEC HL
    CALL GetNextCharacter
    JP Z,ReadProgram                ; nothing after the name: read it
    CALL CloseProgramFile           ; close it again
    JP SyntaxError
    ;; Also: OKGETM (GWBAS)
    ReadProgram:
    XOR A
    LD [RunAfterLoad],A             ; don't run
    CALL ReadFileCharacter          ; the first byte
    JP C,CommandLoop                ; an empty file
    INC A
    JP Z,BadFileModeError           ; $FF: binary
    INC A
    JP Z,BadFileModeError           ; $FE: protected
    ;; Also: MAINGO (GWBAS)
    ReadLines:
    LD HL,[ActiveFile]
    LD BC,FileData::BYTES_LEFT
    ADD HL,BC
    INC [HL]                        ; back up: the first character is read again
    JP CommandLoop
.endproc

;; Runs a direct statement, unless the line came from a file being loaded: that is a Direct statement in file.
;;
;; It ends at <ExecuteStatement>.
;;
;; In:    HL = the text, at the statement
;; Errors: Direct statement in file (66) if <ActiveFile> is set
;; Also: DIRDO (GWBAS)
.proc RunDirectStatement
    PUSH HL
    LD HL,[ActiveFile]
    LD A,H
    OR L
    LD DE,ERROR_DIRECT_STATEMENT_IN_FILE ; Direct statement in file
    JP NZ,ReportError               ; reading a file
    POP HL
    JP ExecuteStatement
.endproc

;; SAVE "file"[,A|,P]: writes the program to a file, in binary, as ASCII (,A) or protected (,P).
;;
;; The file is opened as file 0 for output first. ,A lists the program to it through <ListStatement>; ,P goes to
;; <SaveProtectedProgram>; with no option, <SaveBinaryProgram> writes it in binary.
;;
;; In:    HL = the text, at the file name
;; Out:   HL = the text after the statement
;; Also: SAVE (GWBAS)
.proc SaveStatement
    LD D,FILE_MODE_SEQUENTIAL_OUTPUT ; sequential output
    CALL OpenProgramFile::WithMode  ; open the file as file 0
    DEC HL
    CALL GetNextCharacter
    JP Z,SaveBinaryProgram          ; no option: binary
    CALL CheckCharacter
    .byte ','
    CP 'P'
    JP Z,SaveProtectedProgram       ; protected
    CALL CheckCharacter
    .byte 'A'
    JP ListStatement                ; ASCII: list it to the file
.endproc

;; Writes the program to file 0 in binary: $FF, then the program's bytes from <ProgramStart> to <VariablesStart>.
;;
;; The line pointers are turned back to line numbers first (<ConvertLinesToPointers::ToNumbers>), and a protected
;; program may not be saved this way (<CheckProtection>). <SaveProtectedProgram> enters at
;; <SaveBinaryProgram::WithHeader> with the header byte $FE, its program already encoded.
;;
;; It ends through <CloseProgramFile>, which closes the file and reloads HL with the text pointer from <Work>.
;;
;; In:    ActiveFile = file 0, open for output
;; Errors: Illegal function call (<CheckProtection>) for a protected program
;; Entry: WithHeader = the header byte in A
;; Also: BINSAV (GWBAS)
.proc SaveBinaryProgram
    CALL ConvertLinesToPointers::ToNumbers ; line pointers back to numbers
    CALL CheckProtection            ; not if protected
    LD A,$FF                        ; a binary file's header
    ;; Also: BINPSV (GWBAS)
    WithHeader:
    CALL WriteFileByte              ; write it
    EX DE,HL
    LD HL,[VariablesStart]
    EX DE,HL                        ; DE = the program's end
    LD HL,[ProgramStart]
    NextByte:
    CALL CompareHlDe
    JP Z,CloseProgramFile           ; all written: close the file
    LD A,[HL]
    INC HL
    PUSH DE
    CALL WriteFileByte              ; write the byte
    POP DE
    JP NextByte
.endproc

;; CLOSE [[#]n[,[#]n]...]: closes the files named, or every file.
;;
;; The routine to apply to each file is in BC, here <CloseFile>. With no file numbers it is called for each file from
;; <HighestFile> down to 0, by pushing <CloseStatement::AfterFile> as its return address; with numbers, for each,
;; returning to <CloseStatement::AfterNumber> to look for a comma and another.
;;
;; In:    HL = the text, after CLOSE, zero = set at the end of the statement
;; Out:   HL = the text after the statement
;; Entry: NextFile = the loop over every file, from the file in A down, with the routine in BC and the text on the stack
;; Also: CLOSE (GWBAS)
.proc CloseStatement
    LD BC,CloseFile                 ; the routine for each file
    LD A,[HighestFile]              ; the highest file
    JP NZ,ReadNumber                ; file numbers follow
    PUSH HL                         ; the text
    NextFile:
    PUSH BC
    PUSH AF
    LD DE,AfterFile
    PUSH DE                         ; return to the loop
    PUSH BC
    RET                             ; call the routine for file A
    AfterFile:
    POP AF
    POP BC
    DEC A
    JP P,NextFile                   ; down to file 0
    POP HL                          ; the text
    RET
    AfterNumber:
    POP BC                          ; the routine
    POP HL                          ; the text
    LD A,[HL]
    CP ','
    RET NZ                          ; no more file numbers
    CALL GetNextCharacter
    ReadNumber:
    PUSH BC
    LD A,[HL]
    CP '#'
    CALL Z,GetNextCharacter         ; the # is optional
    CALL EvaluateByte               ; A = E = the file number
    EX [SP],HL                      ; HL = the routine, the text on the stack
    PUSH HL
    LD DE,AfterNumber
    PUSH DE                         ; return for the next file number
    JP [HL]
.endproc

;; Closes every file, 0 to <HighestFile>, for NEW, RUN, CLEAR, END and the rest.
;;
;; Out:   A = 0
;; Keeps: BC, DE
;; Also: CLSALL (GWBAS)
.proc CloseAllFiles
    PUSH DE
    PUSH BC
    XOR A                           ; zero: no file numbers follow
    CALL CloseStatement
    POP BC
    POP DE
    XOR A
    RET
.endproc

;; FIELD [#]n, w AS v$ [, w AS v$]...: points string variables into a random file's FIELD buffer.
;;
;; Each v$ gets a length of w and an address in the buffer, one after the other from <FileData::FIELD>. The total may
;; not pass the file's record size (<FileData::RECORD_LENGTH>), which <WorkA> holds, against the running total in
;; <FieldTotalOrRecord>.
;;
;; In:    HL = the text, after FIELD
;; Out:   HL = the text after the statement
;; Errors: Bad file number (<BadFileNumberError>) if the file is not open, Bad file mode (<BadFileModeError>) if it is
;;   not random, FIELD overflow (<FieldOverflowError>) past the record size
;; Also: FIELD (GWBAS)
.proc FieldStatement
    CALL EvaluateFileNumber         ; BC = the data block, A = its mode
    JP Z,BadFileNumberError         ; not open
    SUB FILE_MODE_RANDOM
    JP NZ,BadFileModeError          ; not random
    EX DE,HL                        ; DE = the text
    LD HL,FileData::RECORD_LENGTH
    ADD HL,BC
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    LD [WorkA],HL                   ; WorkA = the record size, the most allowed
    LD HL,$0000
    LD [FieldTotalOrRecord],HL      ; none used yet
    LD A,H                          ; A = 0
    EX DE,HL
    LD DE,FileData::FIELD           ; the FIELD buffer
    ;; Also: LOPFLD (GWBAS)
    NextField:
    EX DE,HL
    ADD HL,BC                       ; DE = the next field's address in the buffer
    LD B,A
    EX DE,HL
    LD A,[HL]
    CP ','
    RET NZ                          ; no more fields
    PUSH DE                         ; the field's address
    PUSH BC
    CALL SkipAndEvaluateByte        ; A = the width
    PUSH AF
    CALL CheckCharacter
    .byte 'A'
    CALL CheckCharacter
    .byte 'S'
    CALL FindVariable               ; DE = the variable
    CALL CheckString                ; FRCSTR: it must be a string
    POP AF
    POP BC
    EX [SP],HL                      ; HL = the field's address, the text on the stack
    LD C,A                          ; C = the width
    PUSH DE
    PUSH HL
    LD HL,[FieldTotalOrRecord]
    LD B,$00
    ADD HL,BC
    LD [FieldTotalOrRecord],HL      ; the total so far
    EX DE,HL
    LD HL,[WorkA]
    CALL CompareHlDe
    JP C,FieldOverflowError         ; past the record size
    POP HL
    POP DE
    EX DE,HL                        ; HL = the variable's descriptor
    LD [HL],C                       ; its length
    INC HL
    LD [HL],E                       ; its address, in the buffer
    INC HL
    LD [HL],D
    POP HL                          ; the text
    JP NextField                    ; C = the width, to step past
.endproc

;; RSET v$ = x$: copies x$ into v$ right-justified, padding its start with spaces; v$ keeps its length.
;;
;; It enters LSET with carry clear. A v$ in a FIELD buffer or in string space is written in place; one that points
;; into the program's text, a literal, gets a copy in string space first (<LsetStatement::CopyLiteral>). If that copy
;; may collect garbage (<StringsBottom> too close to <ArraysEnd>) and x$ is a temporary, <KeepSourceString> goes wrong.
;;
;; In:    HL = the text, after RSET
;; Out:   HL = the text after the statement
;; Errors: Type mismatch (<TypeMismatchError>) if either is not a string
;; Also: RSET (GWBAS)
.proc RsetStatement
    .byte $F6                       ; OR n: clears carry, for RSET, and skips the SCF
.endproc

;; LSET v$ = x$: copies x$ into v$ left-justified, padding its end with spaces; v$ keeps its length.
;;
;; In:    HL = the text, after LSET; RSET enters past the SCF with carry clear
;; Out:   HL = the text after the statement
;; Errors: Type mismatch (<TypeMismatchError>) if either is not a string
;; Also: LSET (GWBAS)
.proc LsetStatement
    SCF                             ; LSET
    PUSH AF                         ; the LSET flag, in carry
    CALL FindVariable               ; DE = v$
    CALL CheckString                ; FRCSTR
    PUSH DE
    CALL EvaluateAfterEqual         ; "=" and x$
    POP BC                          ; BC = v$'s descriptor
    EX [SP],HL                      ; the text under the flag
    PUSH HL                         ; the flag
    PUSH BC
    CALL FreeStringOperand          ; HL = x$'s descriptor, zero if it was a temporary
    LD B,[HL]                       ; B = x$'s length
    EX [SP],HL                      ; HL = v$'s descriptor
    LD A,[HL]
    LD C,A                          ; C = v$'s length
    PUSH BC
    PUSH HL
    PUSH AF                         ; zero if x$ was a temporary
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]                       ; DE = v$'s text
    OR A
    JP Z,DropEntries                ; v$ is empty: nothing to do
    LD HL,[ProgramStart]
    CALL CompareHlDe
    JP NC,CopyText                  ; below the program: a FIELD buffer
    LD HL,[VariablesStart]
    CALL CompareHlDe
    JP C,CopyText                   ; above it: string space
    LD E,C                          ; a literal: copy it
    LD D,$00
    LD HL,[ArraysEnd]
    ADD HL,DE
    EX DE,HL
    LD HL,[StringsBottom]
    CALL CompareHlDe                ; would ReserveSpace collect garbage?
    JP C,KeepSourceString           ; yes: keep x$ safe first
    POP AF                          ; drop the temporary flag
    ;; Also: MADESC (GWBAS)
    CopyLiteral:
    LD A,C
    CALL ReserveSpace               ; DE = room for v$'s length
    POP HL                          ; v$'s descriptor
    POP BC                          ; the lengths
    EX [SP],HL                      ; HL = x$'s descriptor
    PUSH DE
    PUSH BC
    CALL FreeStringOperand          ; free x$ if a temporary
    POP BC
    POP DE
    EX [SP],HL
    PUSH BC                         ; the stack as it was
    PUSH HL
    INC HL
    PUSH AF
    LD [HL],E                       ; v$ now points at the copy
    INC HL
    LD [HL],D
    ;; Also: OLDSTR (GWBAS)
    CopyText:
    POP AF
    POP HL                          ; v$'s descriptor
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]                       ; DE = v$'s text
    POP BC                          ; the lengths
    POP HL                          ; x$'s descriptor
    INC HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A                          ; HL = x$'s text
    LD A,C
    CP B
    JP NC,CountSpaces               ; v$ is long enough for x$
    LD B,A                          ; copy only v$'s length
    ;; Also: FILDOK (GWBAS)
    CountSpaces:
    SUB B
    LD C,A                          ; C = the spaces to pad with
    POP AF                          ; the LSET flag
    CALL NC,FillWithSpaces          ; RSET: pad the start
    INC B
    ;; Also: COPLOP (GWBAS)
    CopyByte:
    DEC B
    JP Z,Finish                     ; all copied
    LD A,[HL]
    LD [DE],A
    INC HL
    INC DE
    JP CopyByte
    ;; Also: RETCUR (GWBAS)
    DropEntries:
    POP BC                          ; drop the five entries
    POP BC
    POP BC
    POP BC
    POP BC
    ;; Also: LRSTDN (GWBAS)
    Finish:
    CALL C,FillWithSpaces           ; LSET: pad the end
    POP HL                          ; the text
    RET
.endproc

;; Fills C bytes at DE with spaces.
;;
;; In:    C = the count, DE = where
;; Out:   DE = past them, C = 0, A = ' '
;; Also: BLKFIL (GWBAS)
.proc FillWithSpaces
    LD A,' '
    INC C                           ; in case it is zero
    ;; Also: BLKFL1 (GWBAS)
    NextByte:
    DEC C
    RET Z
    LD [DE],A
    INC DE
    JP NextByte
.endproc

;; LSET and RSET's copy of a literal, when <ReserveSpace> may collect garbage: means to give a temporary x$ a new
;; temporary, to keep it safe.
;;
;; It goes on to <LsetStatement::CopyLiteral> when x$ is not a temporary. The slot of x$'s descriptor then holds another
;; word, which does no harm, since <FreeStringOperand> takes the descriptor from the accumulator. A temporary x$ is a
;; bug of Microsoft's: <MakeTemporary>, which is not made to be called, takes the return address for the text pointer
;; and returns to the pushed lengths, taken for an address, so the program is lost.
;;
;; On the stack are the temporary flag (zero set for a temporary), v$'s descriptor, the lengths and x$'s descriptor.
;; Also: MAKDSC (GWBAS)
.proc KeepSourceString
    POP AF                          ; the temporary flag
    POP HL
    POP BC
    EX [SP],HL                      ; HL = x$'s descriptor
    EX DE,HL                        ; into DE, where nothing uses it
    JP NZ,RestoreStack              ; not a temporary
    PUSH BC
    LD A,B
    CALL ReserveString              ; a temporary for x$
    CALL MakeTemporary              ; does not come back here
    POP BC
    ;; Also: MAKDS1 (GWBAS)
    RestoreStack:
    EX [SP],HL                      ; HL = v$'s descriptor
    PUSH BC
    PUSH HL
    JP LsetStatement::CopyLiteral
.endproc

;; `INPUT$`(n[,[#]f]): a string of the next n characters from the keyboard, or from file f.
;;
;; From the keyboard, characters are not echoed and not edited, and a Control-C ends the program (<FinishStop>). The
;; keyboard is read through <TakeKeptKey>, a key typed ahead, and <ReadKey> (CONIN).
;;
;; In:    HL = the text, at INPUT
;; Out:   AccumulatorLow = the string, through <MakeTemporary>
;; Errors: Illegal function call (<IllegalFunctionCall>) for n = 0, Bad file mode (<BadFileModeError>) for an output
;;   file, Input past end (<InputPastEndError>)
;; Also: FIXINP (GWBAS)
.proc InputStringFunction
    CALL GetNextCharacter
    CALL CheckCharacter
    .byte '$'
    CALL CheckCharacter
    .byte '('
    CALL EvaluateByte               ; E = n
    PUSH DE
    LD A,[HL]
    CP ','
    JP NZ,SkipParenthesis           ; nonzero: from the keyboard
    CALL GetNextCharacter
    CALL EvaluateFileNumber         ; BC = the data block, A = its mode
    CP FILE_MODE_SEQUENTIAL_OUTPUT
    JP Z,BadFileModeError           ; not an output file
    CALL SetCurrentFile             ; ActiveFile = it
    XOR A                           ; zero: from the file
    ;; Also: REDTTY (GWBAS)
    SkipParenthesis:
    PUSH AF
    CALL CheckCharacter
    .byte ')'
    POP AF
    EX [SP],HL                      ; L = n, the text on the stack
    PUSH AF
    LD A,L
    OR A
    JP Z,IllegalFunctionCall        ; none: IllegalFunctionCall
    PUSH HL
    CALL ReserveString              ; room for n
    EX DE,HL                        ; HL = where they go
    POP BC                          ; C = n
    ;; Also: FIXLOP (GWBAS)
    NextCharacter:
    POP AF
    PUSH AF
    JP Z,ReadFromFile               ; from the file
    CALL TakeKeptKey                ; a key typed ahead
    JP NZ,CheckControlC
    CALL ReadKey                    ; CONIN: wait for one
    ;; Also: CHARCW (GWBAS)
    CheckControlC:
    CP $03
    JP Z,Stop                       ; Control-C
    ;; Also: PUTCHR (GWBAS)
    StoreCharacter:
    LD [HL],A
    INC HL
    DEC C
    JP NZ,NextCharacter
    POP AF
    CALL FinishPrint                ; ActiveFile = 0
    JP MakeTemporary                ; the string is the result
    Stop:
    LD HL,[StatementStack]
    LD SP,HL
    JP FinishStop                   ; stop, without the Break message
    ;; Also: DSKCHR (GWBAS)
    ReadFromFile:
    CALL ReadFileCharacter
    JP C,InputPastEndError          ; past the end
    JP StoreCharacter
.endproc

;; EOF(f): -1 if file f is at its end, otherwise 0.
;;
;; A sequential file is at its end when its buffer is empty (<FileData::BYTE_COUNT> zero) or its next character is a
;; Control-Z, CP/M's end of a text file. When the buffer has been read through, the next sector is read
;; (<ReadFileRecord>) to see. A random file is at its end while its buffer is empty: until
;; a GET reads a record, after a GET past the end of the file, and after a PUT.
;;
;; In:    AccumulatorLow = f
;; Out:   AccumulatorLow = -1 or 0, an integer (<ByteToInteger>)
;; Errors: Bad file number (<BadFileNumberError>) if not open, Bad file mode (<BadFileModeError>) for an output file
;; Also: EOF (GWBAS)
.proc EofFunction
    CALL FindFileFromAccumulator    ; BC = the data block, A = its mode
    JP Z,BadFileNumberError         ; not open
    CP FILE_MODE_SEQUENTIAL_OUTPUT
    JP Z,BadFileModeError
    CheckBuffer:
    LD HL,FileData::BYTE_COUNT
    ADD HL,BC
    LD A,[HL]
    OR A
    JP Z,ReturnResult               ; nothing in the buffer: the end
    LD A,[BC]
    CP FILE_MODE_RANDOM
    JP Z,ReturnResult               ; random: not at the end (A = 3)
    INC HL                          ; FileData::BYTES_LEFT
    LD A,[HL]
    OR A
    JP NZ,CheckNext                 ; characters left
    PUSH BC
    LD H,B
    LD L,C
    CALL ReadFileRecord             ; read the next sector
    POP BC
    JP CheckBuffer
    CheckNext:
    LD A,$80
    SUB [HL]
    LD C,A
    LD B,$00
    ADD HL,BC
    INC HL                          ; HL = the next character in the buffer
    LD A,[HL]
    SUB $1A                         ; zero for a Control-Z
    ReturnResult:
    SUB $01
    SBC A,A                         ; $FF if A was 0, else 0
    JP ByteToInteger                ; as an integer
.endproc

;; Writes a data block's sector buffer to its file as the next record, and empties it.
;;
;; The BDOS function is the write function <Initialize> chose (<WriteFunction>). <CallRecordFunction> (Disk2.asm)
;; makes the call and reports its result as 0 for success, $FF for a full directory, 1 for an I/O error and 2 for a
;; full disk; a random write's full directory it reports itself, as Too many files. A full disk closes the file first,
;; keeping what was written.
;;
;; In:    BC = the data block
;; Out:   the block's <FileData::RECORDS> stepped, FileData::BYTE_COUNT = 0
;; Errors: Too many files (<TooManyFilesError>) for a full directory, Disk I/O error (<DiskIoError>), Disk full
;;   (<DiskFullError>)
;; Entry: WithControlBlock = with DE already the block's FCB
.proc WriteFileBuffer
    LD D,B
    LD E,C
    INC DE                          ; DE = the FCB
    WithControlBlock:
    LD HL,FileData::BYTE_COUNT
    ADD HL,BC
    PUSH BC
    XOR A
    LD [HL],A                       ; the buffer empty
    CALL SetFileDma                 ; DMA = the block's buffer
    LD A,[WriteFunction]            ; the write function
    CALL CallRecordFunction         ; write the record
    CP $FF
    JP Z,TooManyFilesError          ; the directory is full
    DEC A
    JP Z,DiskIoError
    DEC A
    JP NZ,CountRecord
    POP DE                          ; the disk is full: close the file
    XOR A
    LD [DE],A                       ; its mode: closed
    LD C,BDOS_CLOSE
    INC DE                          ; the FCB
    CALL Bdos                       ; BDOS
    JP DiskFullError
    ;; Also: WRITE1 (GWBAS)
    CountRecord:
    INC A
    JP Z,TooManyFilesError          ; never taken: only a result of 1 gives 0 here, and it went above
    POP BC
    LD HL,FileData::RECORDS
    ADD HL,BC
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC DE                          ; one more record
    LD [HL],D
    DEC HL
    LD [HL],E
    RET
.endproc

;; Closes file A: writes out an output file's last sector, ended by a Control-Z, and closes it with CP/M.
;;
;; A file that is not open is only cleared. In every case the block's first <FileData::BUFFER> bytes, its mode, FCB and
;; counts, are zeroed, closing it for BASIC.
;;
;; In:    A = the file number
;; Out:   A = 0, zero = set
;; Errors: Bad file number (<BadFileNumberError>) above <HighestFile>, from <FindFile>
;; Also: CLSFIL (GWBAS)
.proc CloseFile
    CALL FindFile                   ; BC = the data block, A = its mode
    JP Z,ClearBlock                 ; not open
    PUSH BC
    LD A,[BC]
    LD D,B
    LD E,C
    INC DE
    PUSH DE                         ; the FCB
    CP FILE_MODE_SEQUENTIAL_OUTPUT
    JP NZ,CloseControlBlock         ; not output: just close it
    LD HL,WriteLastRecord
    PUSH HL                         ; return here
    PUSH HL                         ; for WriteSequentialByte to pop as HL
    LD H,B
    LD L,C
    LD A,$1A                        ; Control-Z, the end of the text
    JP WriteSequentialByte          ; write it to the file
    WriteLastRecord:
    LD HL,FileData::BYTE_COUNT
    ADD HL,BC
    LD A,[HL]
    OR A
    CALL NZ,WriteFileBuffer::WithControlBlock ; write the last sector
    ;; Also: NOFORC (GWBAS)
    CloseControlBlock:
    POP DE                          ; the FCB
    CALL SetFileDma                 ; DMA = the block's buffer
    LD C,BDOS_CLOSE
    CALL Bdos                       ; BDOS
    POP BC
    ClearBlock:
    LD D,FileData::BUFFER           ; the mode, FCB and counts
    XOR A
    ClearByte:
    LD [BC],A
    INC BC
    DEC D
    JP NZ,ClearByte
    RET
.endproc
