; retrocore: style=strict

;; Files: their names and blocks, OPEN, CLOSE, LOAD, SAVE, reading and writing, BSAVE and BLOAD.

;; A file's block says its mode and its device, and has a buffer. <FileTable> has the blocks' addresses; file 0 is the
;; one for LOAD and SAVE. Devices below 9 are disks, which only a disk's ROM can handle, through the hooks.

;; Evaluates a file's name: an optional device and up to 8 characters, and up to 3 more after a point.
;;
;; In: HL = the text of the expression
;; Out: FileName = the 11 characters, padded with spaces, A, D = the device, <DEVICE_CASSETTE> if none is given, HL =
;;   the text after it
;; Errors: Bad file name
.proc ParseFileName
    CALL EvaluateExpression
    PUSH HL
    CALL FreeStringOperand
    LD A,[HL]
    OR A
    JR Z,BadName
    INC HL
    LD E,[HL]
    INC HL
    LD H,[HL]
    LD L,E                              ; HL = the characters
    LD E,A                              ; E = the characters left
    CALL ParseDeviceName
    PUSH AF
    LD BC,FileName
    LD D,11                             ; the places left
    INC E
    NextCharacter:
    DEC E
    JR Z,PadRest
    LD A,[HL]
    CP ' '
    JR C,BadName                        ; a control character
    CP '.'
    JR Z,PadName                        ; the extension comes next
    StoreCharacter:
    LD [BC],A
    INC BC
    INC HL
    DEC D
    JR NZ,NextCharacter
    Finish:
    POP AF
    PUSH AF
    LD D,A
    LD A,[FileName]
    INC A                               ; $FF isn't allowed
    JR Z,BadName
    POP AF                              ; A = the device
    POP HL
    RET
    BadName:
    JP BadFileNameError
    SkipPoint:
    INC HL
    JR NextCharacter

    ; A point: pad the name.
    PadName:
    LD A,D
    CP 11
    JP Z,BadName                        ; no name
    CP 3
    JP C,BadName                        ; already in the extension
    JR Z,SkipPoint                      ; the name is full
    LD A,' '
    LD [BC],A
    INC BC
    DEC D
    JR PadName
    PadRest:
    LD A,' '                            ; pad the rest with spaces
    LD [BC],A
    INC BC
    DEC D
    JR NZ,PadRest
    JR Finish
.endproc

;; Finds the block of the file whose number is in the <Accumulator>.
;;
;; Out, Errors: as <FindFile>'s
.proc FindFileFromAccumulator
    CALL ConvertToByte
.endproc

;; Finds a file's block.
;;
;; In: A = the file's number
;; Out: HL = the file's block, A = its mode, zero = set if the file is closed, carry = set if it is open; with
;;   <LoadFlags> at $FF, zero = set and nothing else
;; Errors: Bad file number above <LastFile>, Internal error for a disk's file without a disk's ROM
.proc FindFile
    LD L,A
    LD A,[LastFile]
    CP L
    JP C,BadFileNumberError             ; there is no such file
    LD H,0
    ADD HL,HL
    EX DE,HL
    LD HL,[FileTable]
    ADD HL,DE
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    LD A,[LoadFlags]
    INC A
    RET Z
    LD A,[HL]
    OR A
    RET Z                               ; closed
    PUSH HL
    LD DE,FILE_DEVICE
    ADD HL,DE
    LD A,[HL]
    CP 9                                ; a disk's
    JR NC,Open
    CALL HookFileBlock
    JP InternalError
    Open:
    POP HL
    LD A,[HL]
    OR A
    SCF
    RET
.endproc

;; Reads the number of an open file, with or without its #, and makes the file the current one.
;;
;; It leaves the text pointer on the stack, under the return address.
;;
;; In: HL = the text of the number
;; Out: HL = the file's block, A = its mode, CurrentFile = the block, the stack = the text after the number
;; Entry: SelectFile = with the number in A and the text pointer already on the stack
;; Errors: Bad file number, File not open
.proc ReadOpenFile
    DEC HL
    RST $10                             ; GetNextCharacter
    CP '#'
    CALL Z,GetNextCharacter             ; skip the #
    CALL EvaluateByte
    EX [SP],HL                          ; the text pointer under the return
    PUSH HL
    SelectFile:
    CALL FindFile
    JP Z,FileNotOpenError               ; not open
    LD [CurrentFile],HL
    CALL HookSelectFile
    RET
.endproc

;; The OPEN statement: opens a file for INPUT, OUTPUT or APPEND, or for random access.
;;
;; In: HL = the text after OPEN
;; Errors: Syntax error, Bad file name, Bad file number for 0 or above <LastFile>, and <OpenFile>'s
.proc OpenStatement
    LD BC,EndPrint                      ; where it returns
    PUSH BC
    CALL ParseFileName
    LD A,[HL]
    CP TOKEN_FOR
    LD E,FILE_RANDOM
    JR NZ,HaveMode
    RST $10                             ; GetNextCharacter
    CP TOKEN_INPUT
    LD E,FILE_INPUT
    JR Z,SkipToken
    CP TOKEN_OUT
    JR Z,Output
    RST $08                             ; CheckNextCharacter
    .byte 'A'                           ; CheckCharacter
    RST $08                             ; CheckNextCharacter
    .byte 'P'                           ; CheckCharacter
    RST $08                             ; CheckNextCharacter
    .byte 'P'                           ; CheckCharacter
    RST $08                             ; CheckNextCharacter
    .byte TOKEN_END                     ; the token of END
    LD E,FILE_APPEND
    JR HaveMode
    Output:
    RST $10                             ; GetNextCharacter
    RST $08                             ; CheckNextCharacter
    .byte TOKEN_PUT                     ; the token of PUT
    LD E,FILE_OUTPUT
    JR HaveMode
    SkipToken:
    RST $10                             ; GetNextCharacter
    HaveMode:
    RST $08                             ; CheckNextCharacter
    .byte 'A'                           ; CheckCharacter
    RST $08                             ; CheckNextCharacter
    .byte 'S'                           ; CheckCharacter
    PUSH DE
    LD A,[HL]
    CP '#'
    CALL Z,GetNextCharacter
    CALL EvaluateByte
    OR A
    JP Z,BadFileNumberError             ; 0 is for programs
    CALL HookOpenWithoutMode
    .byte $1E                           ; LD E,n: skips the next byte
.endproc

;; Opens a file through its device, at the end of a statement.
;;
;; In: A = the file's number, D = the device, E = the mode, HL = the text
;; Out: CurrentFile = the file's block, A = the file's number, HL = the text
;; Errors: Syntax error, File already open, Bad file number, Internal error for a disk without its ROM, the device's
.proc OpenFile
    PUSH DE
    DEC HL
    LD E,A
    RST $10                             ; GetNextCharacter
    JP NZ,SyntaxError
    EX [SP],HL
    LD A,E
    PUSH AF
    PUSH HL
    CALL FindFile
    JP NZ,FileAlreadyOpenError
    POP DE                              ; D = the device, E = the mode
    LD A,D
    CP 9
    CALL HookOpenFile
    JP C,InternalError
    PUSH HL
    LD BC,FILE_DEVICE
    ADD HL,BC
    LD [HL],D
    LD A,CALL_OPEN
    POP HL
    CALL CallDevice
    POP AF
    POP HL
    RET
.endproc

;; Closes a file through its device.
;;
;; File 0 stays open while a program is loaded from it.
;;
;; In: A = the file's number, zero = set for file 0
;; Errors: Bad file number above <LastFile>, Internal error for a disk's file without a disk's ROM
.proc CloseFile
    PUSH HL
    OR A
    JR NZ,Close
    LD A,[LoadFlags]
    AND $01
    JP NZ,ClearFileBuffer::PopText
    Close:
    CALL FindFile
    JR Z,ClearBlock
    LD [CurrentFile],HL
    PUSH HL
    JR C,CloseDevice
    CALL HookCloseFile
    JP InternalError
    CloseDevice:
    LD A,CALL_CLOSE
    CALL CallDevice
    CALL ClearFileBuffer
    POP HL
    ClearBlock:
    PUSH HL
    LD DE,FILE_FLAGS
    ADD HL,DE
    LD [HL],A
    LD H,A
    LD L,A
    LD [CurrentFile],HL
    POP HL
    ADD A,[HL]                          ; A = the mode it had
    LD [HL],0
    POP HL
    RET
.endproc

;; The RUN statement with a file's name: loads the program and runs it.
.proc RunFile
    SCF
    .byte $11                           ; LD DE,nn: skips the next two bytes
.endproc

;; The LOAD statement: loads a program, and runs it after `,R`, which also keeps the files open.
;;
;; The flags say what to do: carry set for RUN, zero set for MERGE.
;;
;; In: HL = the text after LOAD
;; Errors: <ParseFileName>'s and <OpenFile>'s
.proc LoadStatement
    .byte $F6                           ; OR n: with the next byte, zero is clear
.endproc

;; The MERGE statement: adds the lines of a program's text to the program.
;;
;; It has the code that loads a program from file 0. Text is read a line at a time by <CommandLoop>, as if typed.
;;
;; In: HL = the text after MERGE
.proc MergeStatement
    XOR A
    PUSH AF
    CALL ParseFileName
    CALL HookMergeStatement
    POP AF
    PUSH AF
    JR Z,Open
    LD A,[HL]
    SUB ','
    OR A
    JR NZ,Open
    RST $10                             ; GetNextCharacter
    RST $08                             ; CheckNextCharacter
    .byte 'R'                           ; CheckCharacter
    POP AF
    SCF
    PUSH AF
    Open:
    PUSH AF
    XOR A
    LD E,FILE_INPUT
    CALL OpenFile
    LD HL,[CurrentFile]
    LD BC,FILE_FLAGS
    ADD HL,BC
    POP AF
    SBC A,A                             ; after `,R`, keep the files open
    AND $80
    OR $01
    LD [LoadFlags],A
    POP AF
    PUSH AF
    SBC A,A                             ; run it?
    LD [FileName],A
    LD A,[HL]
    OR A
    JP M,LoadTokens                     ; a disk's program as it was in memory
    POP AF
    CALL NZ,EraseProgram
    XOR A
    CALL ReadOpenFile::SelectFile
    JP CommandLoop
.endproc

;; The SAVE statement: saves the program, on a disk as it is in memory unless `,A` asks for text.
;;
;; In: HL = the text after SAVE
;; Errors: <ParseFileName>'s and <OpenFile>'s
.proc SaveStatement
    CALL ParseFileName
    CALL HookSaveStatement
    DEC HL
    RST $10                             ; GetNextCharacter
    LD E,FILE_TOKENS
    SCF
    JR Z,HaveForm
    RST $08                             ; CheckNextCharacter
    .byte ','                           ; CheckCharacter
    RST $08                             ; CheckNextCharacter
    .byte 'A'                           ; CheckCharacter
    OR A
    LD E,FILE_OUTPUT
    HaveForm:
    PUSH AF
    LD A,D
    CP 9                                ; a disk's
    JR C,Open

    ; Text, on any other device.
    LD E,FILE_OUTPUT
    POP AF
    XOR A
    PUSH AF
    Open:
    XOR A
    CALL OpenFile
    POP AF
    JR C,SaveTokens
    DEC HL
    RST $10                             ; GetNextCharacter
    JP ListStatement
.endproc

;; Saves the program as it is in memory, for a disk's ROM to do.
;; Errors: Bad file name without one
.proc SaveTokens
    CALL HookSaveTokens
    JP BadFileNameError
.endproc

;; Loads a program as it was in memory, for a disk's ROM to do.
;; Errors: Bad file name without one
.proc LoadTokens
    CALL HookLoadTokens
    JP BadFileNameError
.endproc

;; Gives the device of the current file. Nothing in this ROM uses it.
;;
;; Out: A = the device
;; Keeps: BC, DE, HL
.proc GetFileDevice
    PUSH HL
    PUSH DE
    LD HL,[CurrentFile]
    LD DE,FILE_DEVICE
    ADD HL,DE
    LD A,[HL]
    POP DE
    POP HL
    RET
.endproc

;; Calls a routine for each file in a list of numbers, or for all of them.
;;
;; In: BC = the routine, which takes the file's number in A, with zero as for the number and carry set for a number
;;   given, zero = clear if there is a list, A = the last file otherwise, HL = the text
;; Out: HL = the text after the list
.proc ForEachFile
    JR NZ,ReadNumber
    PUSH HL                             ; the text
    NextFile:
    PUSH BC
    PUSH AF
    LD DE,AfterFile
    PUSH DE                             ; where the routine returns
    PUSH BC
    OR A
    RET                                 ; call the routine for file A
    AfterFile:
    POP AF
    POP BC
    DEC A
    JP P,NextFile                       ; down to file 0
    POP HL                              ; the text
    RET

    ; A list's routine returns here.
    NextNumber:
    POP BC
    POP HL
    LD A,[HL]
    CP ','
    RET NZ
    RST $10                             ; GetNextCharacter
    ReadNumber:
    PUSH BC
    LD A,[HL]
    CP '#'
    CALL Z,GetNextCharacter             ; the # is optional
    CALL EvaluateByte                   ; A = E = the file number
    EX [SP],HL                          ; HL = the routine, the text on the stack
    PUSH HL
    LD DE,NextNumber                    ; where the routine returns
    PUSH DE                             ; return for the next file number
    SCF
    JP [HL]                             ; call it
.endproc

;; The CLOSE statement: closes files, all of them if no number is given.
;;
;; In: HL = the text after CLOSE, zero = set at the end of the statement
;; Errors: Bad file number
.proc CloseStatement
    LD BC,CloseFile
    LD A,[LastFile]
    JR ForEachFile
.endproc

;; Closes all the files, unless a program being loaded is to keep them open.
;;
;; Keeps: HL
.proc CloseAllFiles
    LD A,[LoadFlags]
    OR A
    RET M                               ; after `,R`
    LD BC,CloseFile
    XOR A
    LD A,[LastFile]
    JR ForEachFile
.endproc

;; The LFILES statement: prints the names of a disk's files on the printer, through a disk's ROM.
;; Errors: Illegal function call without one
.proc LfilesStatement
    LD A,1
    LD [PrinterOutput],A
.endproc

;; The FILES statement: shows the names of a disk's files, through a disk's ROM.
;; Errors: Illegal function call without one
.proc FilesStatement
    CALL HookFilesStatement
    JP IllegalFunctionCall
.endproc

;; Reads or writes a record of a file, for GET and PUT.
;;
;; In: A = 0 for GET, $80 for PUT, HL = the text of the file's number
;; Errors: Bad file number, File not open, the device's
.proc GetOrPutRecord
    PUSH AF
    CALL ReadOpenFile
    JR C,CallRecord
    CALL HookGetStatement
    JP BadFileNameError
    CallRecord:
    POP DE                              ; the text
    POP BC                              ; B = 0 or $80
    LD A,CALL_RECORD
    JP CallDevice
.endproc

;; Writes a character to the current file.
;;
;; In: A = the character
;; Keeps: AF, BC, DE, HL
;; Errors: the device's
.proc WriteToFile
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH AF
    CALL IsDiskFile
    JR NC,ToDevice
    CALL HookFileOut
    JP BadFileNameError
    ToDevice:
    POP AF
    PUSH AF
    LD C,A
    LD A,CALL_OUTPUT
    CALL CallDevice
    JP PopRegisters
.endproc

;; Tells whether the current file is on a disk.
;;
;; Out: carry = set for a disk
;; Keeps: BC, DE
.proc IsDiskFile
    PUSH DE
    LD HL,[CurrentFile]
    EX DE,HL
    LD HL,FILE_DEVICE
    ADD HL,DE
    LD A,[HL]
    EX DE,HL
    POP DE
    CP 9
    RET
.endproc

;; Reads a character from the current file.
;;
;; Out: A = the character, carry = set at the end of the file
;; Keeps: BC, DE, HL
;; Errors: the device's
.proc ReadFromFile
    PUSH HL
    PUSH DE
    PUSH BC
    CALL IsDiskFile
    JR NC,FromDevice
    CALL HookFileIn
    JP InternalError
    FromDevice:
    LD A,CALL_INPUT
    CALL CallDevice
    JP PopRegisters::ButAf
.endproc

;; The INPUT$ function: gives a string of characters from the keyboard, or from a file.
;;
;; In: HL = the text, at the token
;; Out: Accumulator = the string, HL = the text after the ")"
;; Errors: Illegal function call for no characters, Input past end, Bad file number, File not open
.proc InputFunction
    RST $10                             ; GetNextCharacter
    RST $08                             ; CheckNextCharacter
    .byte '$'                           ; CheckCharacter
    RST $08                             ; CheckNextCharacter
    .byte '('

    ; The characters come from the keyboard unless a file is given.
    PUSH HL
    LD HL,[CurrentFile]
    PUSH HL
    LD HL,0
    LD [CurrentFile],HL
    POP HL
    EX [SP],HL
    CALL EvaluateByte
    PUSH DE
    LD A,[HL]
    CP ','
    JR NZ,ReadEnd
    RST $10                             ; GetNextCharacter
    CALL ReadOpenFile
    CP FILE_INPUT
    JP Z,FromFile
    CP FILE_RANDOM
    JP NZ,InputPastEndError
    FromFile:
    POP HL
    XOR A                               ; zero = set: from a file
    LD A,[HL]
    ReadEnd:
    PUSH AF
    RST $08                             ; CheckNextCharacter
    .byte ')'
    POP AF
    EX [SP],HL                          ; L = n, the text on the stack
    PUSH AF
    LD A,L
    OR A
    JP Z,IllegalFunctionCall            ; none
    PUSH HL
    CALL ReserveString                  ; room for n
    EX DE,HL                            ; HL = where they go
    POP BC                              ; C = n
    NextCharacter:
    POP AF
    PUSH AF
    JR Z,ReadCharacter
    CALL Bios::CharacterIn              ; a key typed ahead
    PUSH AF
    CALL Bios::CheckBreakRunning
    POP AF
    StoreCharacter:
    LD [HL],A
    INC HL
    DEC C
    JR NZ,NextCharacter
    POP AF
    POP BC
    POP HL
    CALL HookSelectOldDrive
    LD [CurrentFile],HL                 ; the file that was current
    PUSH BC
    JP MakeTemporary
    ReadCharacter:
    CALL ReadFromFile
    JP C,InputPastEndError
    JR StoreCharacter
.endproc

;; Clears the current file's buffer.
.proc ClearFileBuffer
    CALL GetFileBuffer
    PUSH HL
    LD B,0
    CALL ClearBytes
    PopText:
    POP HL
    RET
.endproc

;; Clears B bytes, 256 for B = 0.
;;
;; In: HL = the bytes, B = the count
;; Out: A = 0, B = 0, HL = past them
;; Keeps: C, DE
.proc ClearBytes
    XOR A
    NextByte:
    LD [HL],A
    INC HL
    DJNZ NextByte
    RET
.endproc

;; Gives the current file's buffer.
;;
;; Out: HL = the buffer, DE = 9
.proc GetFileBuffer
    LD HL,[CurrentFile]
    LD DE,FILE_BUFFER
    ADD HL,DE
    RET
.endproc

;; The LOC function: gives the place in a file.
;; Errors: Bad file number, File not open, Illegal function call for a device without places
.proc LocFunction
    CALL HookSaveDrive
    CALL FindFileFromAccumulator
    JR Z,EofFunction::CheckOpen
    LD A,CALL_LOC
    JR C,EofFunction::Call
    CALL HookLocFunction
    JR EofFunction::Fail
.endproc

;; The LOF function: gives the length of a file.
;; Errors: Bad file number, File not open, Illegal function call for a device without lengths
.proc LofFunction
    CALL HookSaveDrive
    CALL FindFileFromAccumulator
    JR Z,EofFunction::CheckOpen
    LD A,CALL_LOF
    JR C,EofFunction::Call
    CALL HookLofFunction
    JR EofFunction::Fail
.endproc

;; The EOF function: gives -1 at the end of a file, else 0.
;; Errors: Bad file number, File not open, Illegal function call for a device without input
.proc EofFunction
    CALL HookSaveDrive
    CALL FindFileFromAccumulator
    CheckOpen:
    JP Z,FileNotOpenError
    LD A,CALL_EOF
    Call:
    JP C,CallDevice
    CALL HookEofFunction
    Fail:
    JP InternalError
.endproc

;; The FPOS function: gives the place in a file on a disk.
;; Errors: Bad file number, Illegal function call for any other device
.proc FposFunction
    CALL HookSaveDrive
    CALL FindFileFromAccumulator
    LD A,CALL_FPOS
    JR C,EofFunction::Call
    CALL HookFposFunction
    JR EofFunction::Fail
.endproc

;; Runs a statement typed without a line number, unless the line came from a file: that is an error.
;;
;; In: HL = the text of the statement
;; Errors: Direct statement in file
.proc RunDirectStatement
    CALL Bios::IsFileOutput
    JP Z,ExecuteStatement
    XOR A
    CALL CloseFile
    JP DirectStatementError
.endproc

;; Reads a file's number, if a # is there, for a statement that reads a file, and makes the file the current one.
;;
;; In: HL = the text, A = its character
;; Out: as <ReadFileNumber>'s
;; Also: FILINP (GWBAS)
.proc ReadInputFileNumber
    LD C,FILE_INPUT
.endproc

;; Reads a file's number, if a # is there, and makes the file the current one.
;;
;; A file open for random access will do for either mode, and one open for append for output.
;;
;; In: HL = the text, A = its character, C = the mode wanted
;; Out: HL = the text after the number and its comma, A = the character there
;; Errors: Bad file number, also for a file open in another mode, File not open
;; Also: FILGET (GWBAS)
.proc ReadFileNumber
    CP '#'                              ; #?
    RET NZ                              ; no: the keyboard and the screen
    PUSH BC
    CALL SkipAndEvaluateByte            ; E = the number
    RST $08                             ; CheckNextCharacter
    .byte ','                           ; CheckCharacter
    LD A,E
    PUSH HL
    CALL ReadOpenFile::SelectFile       ; C = the mode wanted, HL = the block
    LD A,[HL]
    POP HL
    POP BC
    CP C
    JR Z,Finish
    CP FILE_RANDOM
    JR Z,Finish
    CP FILE_APPEND
    JR NZ,CheckMode
    LD A,C
    CP FILE_OUTPUT
    CheckMode:
    JP NZ,BadFileNumberError
    Finish:
    LD A,[HL]
    RET
.endproc

;; Closes file 0 at the end of loading or saving a program, and gives the text pointer in <Scratch>.
;;
;; Out: HL = <Scratch>
.proc CloseProgramFile
    LD BC,LoadWorkAndReturn             ; where <CloseFile> returns
    PUSH BC
    XOR A
    JP CloseFile
.endproc

;; Reads the next item for INPUT # from the current file into the variable being read.
;;
;; A number ends at a space, a comma or the end of a line; a string at a comma or the end of a line, or at its closing
;; quote if it starts with one. Leading spaces are skipped.
;;
;; In: HL = the text, ValueType = the variable's type
;; Errors: Input past end
.proc InputFileItem
    RST $28                             ; TestValueType
    LD BC,AssignScannedValue            ; where <ReadFileItem> returns
    LD DE,',' << 8 | ' '                ; for a number: a comma or a space
    JR NZ,ReadFileItem
    LD E,D                              ; for a string: a comma
    JR ReadFileItem
.endproc

;; The LINE INPUT statement for a file: reads the rest of a line into a string variable.
;;
;; In: HL = the text, at the #
;; Errors: Input past end, Type mismatch for a variable that isn't a string, and <ReadInputFileNumber>'s
.proc LineInputFromFile
    LD BC,EndPrint                      ; where the assignment returns
    PUSH BC
    CALL ReadInputFileNumber
    CALL FindVariable
    CALL CheckString
    PUSH DE                             ; the variable
    LD BC,AssignFromStack               ; where <ReadFileItem> returns: assign the string to it
    XOR A                               ; a string
    LD D,A                              ; no terminators: the whole line
    LD E,A
.endproc

;; Reads an item from the current file into <LineBuffer>, makes it a string or a number, and returns to the address in BC.
;;
;; In: HL = the text, zero = set for a string, BC = the return address, D and E = the terminators, 0 for none
;; Out: NewDescriptor = a string item, Accumulator = a number, HL = the text
;; Errors: Input past end
;; Also: INPDOR (GWBAS)
.proc ReadFileItem
    PUSH AF                             ; zero = set for a string
    PUSH BC                             ; the return address
    PUSH HL                             ; the text

    ;; Also: NOTNWT (GWBAS)
    SkipSpaces:
    CALL ReadFromFile                   ; the next character
    JP C,InputPastEndError              ; the end of the file
    CP ' '
    JR NZ,CheckQuote
    INC D                               ; LINE INPUT keeps leading spaces
    DEC D
    JR NZ,SkipSpaces
    CheckQuote:
    CP '"'
    JR NZ,StartItem
    LD A,E
    CP ','                              ; a quote only starts a string
    LD A,$22
    JR NZ,StartItem
    LD D,A                              ; only a quote ends it
    LD E,A
    CALL ReadFromFile                   ; past the quote
    JR C,EndItem

    ;; Also: NOTQTE (GWBAS)
    StartItem:
    LD HL,LineBuffer                    ; <LineBuffer>, where the item goes
    LD B,$FF                            ; at most 255 characters

    ;; Also: LOPCRS (GWBAS)
    NextCharacter:
    LD C,A
    LD A,D
    CP '"'
    LD A,C
    JR Z,CheckTerminator
    CP $0D
    PUSH HL
    JR Z,SkipLineFeed
    POP HL
    CP $0A
    JR NZ,CheckTerminator
    LineFeed:
    LD C,A                              ; a line feed: dropped from an unquoted string, else kept
    LD A,E
    CP ','
    LD A,C
    CALL NZ,StoreItemCharacter
    CALL ReadFromFile
    JR C,EndItem
    CP $0A
    JR Z,LineFeed
    CP $0D                              ; a return after the line feed?
    JR NZ,CheckTerminator
    LD A,E
    CP ' '
    JR Z,ReadNext
    CP ','
    LD A,$0D
    JR Z,ReadNext

    ;; Also: NOTQTL (GWBAS)
    CheckTerminator:
    OR A
    JR Z,ReadNext
    CP D
    JR Z,EndItem
    CP E
    JR Z,EndItem
    CALL StoreItemCharacter

    ;; Also: LPCRGT (GWBAS)
    ReadNext:
    CALL ReadFromFile
    JR NC,NextCharacter

    ;; Also: QUITSI (GWBAS)
    EndItem:
    PUSH HL                             ; where the item ends
    CP '"'
    JR Z,SkipTrailing
    CP ' '
    JR NZ,RestoreEnd

    ;; Also: MORSPC (GWBAS)
    SkipTrailing:
    CALL ReadFromFile
    JR C,RestoreEnd
    CP ' '
    JR Z,SkipTrailing
    CP ','
    JR Z,RestoreEnd
    CP $0D
    JR NZ,PutBack

    ;; Also: ICASLF (GWBAS)
    SkipLineFeed:
    CALL ReadFromFile
    JR C,RestoreEnd
    CP $0A
    JR Z,RestoreEnd
    PutBack:
    LD C,A                              ; this one is of the next item
    CALL IsDiskFile
    JR NC,ToDevice
    CALL HookReturnFileByte
    JP InternalError
    ToDevice:
    LD A,CALL_PUT_BACK
    CALL CallDevice

    ;; Also: NOSKCR (GWBAS)
    RestoreEnd:
    POP HL

    ;; Also: QUIT2B (GWBAS)
    ConvertItem:
    LD [HL],0                           ; end the item
    LD HL,LineBufferComma               ; HL = the item, less one, as GetNextCharacter wants it
    LD A,E
    SUB ' '
    JR Z,ScanItemNumber
    LD B,0
    CALL ScanString::UntilB             ; the item as a string
    POP HL                              ; the text
    RET                                 ; to the assignment
.endproc

;; Scans the number read into <LineBuffer> by <InputFileItem> as the type of the variable being read.
;;
;; The text pointer is on the stack.
;;
;; In: HL = <LineBuffer>-1, the item less one, ValueType = the variable's type
;; Out: Accumulator = the number, HL = the text
;; Also: NUMIMK (GWBAS)
.proc ScanItemNumber
    RST $28                             ; carry for an integer or single
    PUSH AF
    RST $10                             ; the first character
    POP AF
    PUSH AF
    CALL C,ParseNumber                  ; an integer or single
    POP AF
    CALL NC,ParseNumber                 ; a double, keeping its digits
    POP HL                              ; the text
    RET
.endproc

;; Stores a character of the item <InputFileItem> is reading, ending the item if <LineBuffer> is full.
;;
;; A zero is not stored. When the 255th character is stored, it drops its return address and ends the item
;; at <ReadFileItem::ConvertItem>.
;;
;; In: A = the character, HL = where it goes, B = the room left
;; Out: HL = past the character, B = the room left
;; Also: STRCHR (GWBAS)
.proc StoreItemCharacter
    OR A
    RET Z                               ; never store a zero
    LD [HL],A
    INC HL
    DEC B
    RET NZ
    POP AF
    JP ReadFileItem::ConvertItem
.endproc

;; Reports Bad file name.
.proc BadFileNameError
    LD E,ERROR_BAD_FILE_NAME
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Reports File already open.
.proc FileAlreadyOpenError
    LD E,ERROR_FILE_ALREADY_OPEN
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Reports Direct statement in file.
.proc DirectStatementError
    LD E,ERROR_DIRECT_STATEMENT_IN_FILE
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Reports File not found, for a disk's ROM.
.proc FileNotFoundError
    LD E,ERROR_FILE_NOT_FOUND
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Reports File not open.
.proc FileNotOpenError
    LD E,ERROR_FILE_NOT_OPEN
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Reports Field overflow, for a disk's ROM.
.proc FieldOverflowError
    LD E,ERROR_FIELD_OVERFLOW
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Reports Bad file number.
.proc BadFileNumberError
    LD E,ERROR_BAD_FILE_NUMBER
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Reports Internal error.
.proc InternalError
    LD E,ERROR_INTERNAL
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Reports Input past end.
.proc InputPastEndError
    LD E,ERROR_INPUT_PAST_END
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Reports Sequential I/O only.
.proc SequentialOnlyError
    LD E,ERROR_SEQUENTIAL_ONLY

    ; Any of them ends the loading of a program.
    XOR A
    LD [LoadFlags],A
    LD [LoadingText],A
    JP ReportError
.endproc

;; The BSAVE statement: saves memory to a file, with the address to run it at.
;;
;; In: HL = the text after BSAVE
;; Errors: <ParseFileName>'s, Bad file name for a device other than the cassette without a disk's ROM
.proc BsaveStatement
    CALL ParseFileName
    PUSH DE
    RST $08                             ; CheckNextCharacter
    .byte ','
    CALL ReadAddress
    EX DE,HL
    LD [SaveEntry],HL                   ; the entry, if none is given
    EX DE,HL
    PUSH DE
    RST $08                             ; CheckNextCharacter
    .byte ','
    CALL ReadAddress
    EX DE,HL
    LD [SaveEnd],HL
    EX DE,HL
    DEC HL
    RST $10                             ; GetNextCharacter
    JR Z,HaveEntry
    RST $08                             ; CheckNextCharacter
    .byte ','                           ; CheckCharacter
    CALL ReadAddress
    EX DE,HL
    LD [SaveEntry],HL
    EX DE,HL
    HaveEntry:
    POP BC                              ; BC = the start
    POP DE
    PUSH HL
    PUSH BC
    LD A,D
    CP DEVICE_CASSETTE
    JP Z,SaveMemoryToTape
    JP BadFileNameError
.endproc

;; The BLOAD statement: loads memory from a file, and runs it after `,R`, at addresses moved by an offset if one is
;; given.
;;
;; In: HL = the text after BLOAD
;; Errors: <ParseFileName>'s, Bad file name for a device other than the cassette without a disk's ROM
.proc BloadStatement
    CALL ParseFileName
    PUSH DE
    XOR A
    LD [BinaryRun],A
    DEC HL
    RST $10                             ; GetNextCharacter
    LD BC,0
    JR Z,HaveOffset
    RST $08                             ; CheckNextCharacter
    .byte ','
    CP 'R'
    JR NZ,ReadOffset
    LD [BinaryRun],A
    RST $10                             ; GetNextCharacter
    JR Z,HaveOffset
    RST $08                             ; CheckNextCharacter
    .byte ','
    ReadOffset:
    CALL ReadAddress
    LD B,D
    LD C,E
    HaveOffset:
    POP DE
    PUSH HL
    PUSH BC
    LD A,D
    CP DEVICE_CASSETTE
    JP Z,LoadMemoryFromTape
    JP BadFileNameError
.endproc

;; Ends BLOAD: closes the file, and calls what was loaded after `,R`.
;;
;; In: SaveEntry = the address, the stack = the text pointer
;; Out: HL = the text pointer
.proc FinishBload
    LD A,[BinaryRun]                    ; run it?
    OR A
    JR Z,Close
    XOR A
    CALL CloseFile
    LD HL,ClearFileBuffer::PopText      ; where it returns
    PUSH HL
    LD HL,[SaveEntry]
    JP [HL]
    Close:
    POP HL
    XOR A
    JP CloseFile
.endproc

;; Reads an address, -32768 to 65535.
;;
;; In: HL = the text
;; Out: DE = the address, HL = the text after it
;; Errors: Syntax error, Type mismatch, Overflow
.proc ReadAddress
    CALL EvaluateExpression
    PUSH HL
    CALL ConvertToAddress
    POP DE
    EX DE,HL
    RET
.endproc
