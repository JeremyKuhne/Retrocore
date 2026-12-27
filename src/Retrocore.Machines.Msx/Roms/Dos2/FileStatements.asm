; retrocore: style=strict

;; The statements and functions of Disk BASIC about whole files and disks.

;; Gives `EOF`, for <HookEofFunction>: -1 at the end of a file, or 0.
;; In: HL = the file's block
;; Errors: Bad file mode
.proc EndOfFileHook
    CALL SkipBasic                      ; HL is the file's block
    PUSH HL
    CALL ReadFileByte
    LD HL,0
    JR NC,GiveResult
    DEC HL                              ; -1
    GiveResult:
    PUSH AF
    CALL Basic::StoreInteger
    POP AF

    ; The byte that was read goes back.
    POP HL
    INC HL
    INC HL
    INC HL
    LD [HL],A
    RET
.endproc

;; Runs `FILES` and `LFILES`, for <HookFilesStatement>: lists the names of files.
;; Errors: Bad file name, File not found
.proc FilesHook
    CALL SkipBasic
    CALL GetCharacter
    JR Z,AllFiles
    CP ','
    JR Z,AllFiles
    CALL ParseDriveAndName              ; not for a comma or the end: then the name is empty
    JR HaveName
    AllFiles:
    XOR A
    LD DE,[PathBuffer]
    LD [DE],A
    HaveName:
    CALL GetCharacter
    SCF                                 ; carry for the short form
    JR Z,Start
    CALL ExpectCharacter
    .byte ','
    CALL ExpectCharacter
    .byte 'L'
    AND A
    Start:
    PUSH HL
    LD A,[PrinterOutput]
    INC A                               ; the flags of <PrinterOutput>, without a change of carry
    DEC A
    PUSH AF
    LD IX,Basic::StartNewLine
    CALL CallBasicIx
    POP AF
    PUSH AF
    LD A,ATTRIBUTE_DIRECTORY | ATTRIBUTE_SYSTEM | ATTRIBUTE_HIDDEN
    JR NC,Find
    LD A,ATTRIBUTE_DIRECTORY
    Find:
    CALL FindFirstForList

    ; Show the directory's path without its last item, which is the pattern.
    LD A,C
    ADD A,'A' - 1
    RST $18
    LD A,':'
    RST $18
    LD A,'\'
    RST $18
    LD DE,PathWork
    PUSH DE
    LD C,DOS_WPATH
    CALL CallOrReport
    LD [HL],A                           ; HL is where the last item starts
    DEC HL
    LD [HL],A                           ; the `\` before it goes too
    POP HL
    CALL ShowBasicText
    LD IX,Basic::PrintNewLine
    CALL CallBasicIx
    NextFile:
    POP AF
    PUSH AF
    CALL ShowFile
    CALL Bios::CheckBreakRunning        ; control STOP ends the list
    POP AF
    PUSH AF
    JR NC,NewLine                       ; the long form has one name in a line
    LD A,[LineLength]
    LD B,A
    LD A,[ScreenColumn]
    JR Z,CheckColumn
    LD B,80
    LD A,[PrinterColumn]
    CheckColumn:
    AND A
    JR Z,Search
    ADD A,NAME_LENGTH+2
    CP B
    JR NC,NewLine
    LD A,' '
    RST $18
    JR Search
    NewLine:
    LD IX,Basic::PrintNewLine
    CALL CallBasicIx
    Search:
    LD IX,FoundFile
    LD C,DOS_FNEXT
    CALL FunctionsJump
    JR Z,NextFile
    POP AF
.endproc

;; Sends BASIC's output to the screen again, and goes on with the text on the stack.
;; Out: HL = the text
.proc FinishStatement
    POP HL
    LD IX,Basic::EndPrint
    JP CallBasicIx
.endproc

;; Shows a file's name, and for the long form also its attributes and its size.
;; In: FoundFile = the file, F = carry for the short form
.proc ShowFile
    JR NC,Long                          ; the long form
    ShowName:
    LD DE,FoundFile + FileInfo::NAME
    LD HL,[PathBuffer]
    LD C,DOS_PFILE                      ; it makes 11 characters without a point
    CALL CallOrReport
    LD B,8
    CALL ShowCharacters
    LD A,[HL]
    CP ' '                              ; no extension
    JR Z,ShowPoint
    LD A,'.'
    ShowPoint:
    RST $18
    LD B,3
    ShowCharacters:
    LD A,[HL]
    RST $18
    INC HL
    DJNZ ShowCharacters
    RET
    Long:
    CALL ShowName
    LD A,' '
    RST $18
    LD A,[FoundFile+FileInfo::ATTRIBUTES]
    LD C,A
    BIT DIRECTORY_BIT,C
    LD A,'d'
    CALL ShowAttribute
    BIT 0,C                             ; <ATTRIBUTE_READ_ONLY>
    LD A,'r'
    CALL ShowAttribute
    BIT 1,C                             ; <ATTRIBUTE_HIDDEN>
    LD A,'h'
    CALL ShowAttribute
    BIT SYSTEM_BIT,C
    LD A,'s'
    CALL ShowAttribute
    BIT ARCHIVE_BIT,C
    LD A,'a'
    CALL ShowAttribute
    LD BC,[FoundFile+FileInfo::SIZE]
    LD HL,[FoundFile+FileInfo::SIZE+2]
    CALL StoreLong
    LD IX,Basic::NumberToText
    CALL CallBasicIx
    INC HL                              ; past the space for the sign
    PUSH HL

    ; Put spaces before the size, up to 11 characters.
    LD B,12
    FindEnd:
    LD A,[HL]
    INC HL
    DEC B
    AND A
    JR NZ,FindEnd
    LD A,' '
    ShowSpace:
    RST $18
    DJNZ ShowSpace
    POP HL
    CALL ShowBasicText
    RET
.endproc

;; Shows an attribute's letter, or a dash if the file doesn't have the attribute.
;; In: A = the letter, F = Z if not
.proc ShowAttribute
    JR NZ,Show
    LD A,'-'
    Show:
    RST $18
    RET
.endproc

;; Shows a text by BASIC's output.
;; In: HL = the text, with a 0 at its end
.proc ShowBasicText
    LD A,[HL]
    AND A
    INC HL
    RET Z
    RST $18
    JR ShowBasicText
.endproc

;; Runs `KILL`, for <HookKillStatement>.
;; Errors: File not found, File still open
.proc KillHook
    CALL SkipBasic
    CALL ParseDriveAndName
    CALL GetCharacter
    RET NZ
    PUSH HL
    CALL SearchFirst
    LD C,DOS_DELETE
    JR NameHook::NextFile
.endproc

;; Runs `NAME`, for <HookNameStatement>.
;; Errors: File already exists, File not found, File still open, Syntax error
.proc NameHook
    CALL SkipBasic
    CALL ParseDriveAndName
    PUSH HL
    CALL SearchFirst
    POP HL
    CALL ExpectCharacter
    .byte 'A'
    CALL ExpectCharacter
    .byte 'S'
    CALL ParseDriveAndName
    PUSH HL
    LD C,DOS_RENAME
    ;; Does the function in C to each file that fits the name.
    NextFile:
    PUSH BC
    LD DE,FoundFile
    LD HL,[PathBuffer]                  ; the new name
    CALL CallOrReport
    CALL SearchNext
    POP BC
    JR NC,NextFile
    CALL FlushBuffers
    POP HL
    RET
.endproc

;; Has MSX-DOS2 write what its buffers have for all drives.
.proc FlushBuffers
    LD B,$FF
    LD D,0
    LD C,DOS_FLUSH
    JP CallOrReport
.endproc

;; Takes a parenthesis and then a name, as <ParseDriveAndName> does.
.proc ParenthesisThenName
    CALL ExpectCharacter
    .byte '('
.endproc

;; Takes a file's name on a disk.
;; In: HL = the text
;; Out: D = the drive, 0 for the current one, FileName = the name, HL = the text after it
;; Errors: Bad drive name for a device that isn't a drive
.proc ParseDriveAndName
    LD IX,Basic::ParseFileName
    CALL CallBasicIx
    LD A,D
    CP DRIVE_LIMIT
    RET C
    JP BadDriveNameError
.endproc

;; Gives `LOF`, for <HookLofFunction>: a file's length.
;; Errors: File not open, Illegal function call
.proc LengthHook
    LD A,2
    .byte $11                           ; `LD DE,nn`: it takes the next instruction with it
.endproc

;; Gives `LOC`, for <HookLocFunction>: the number of records up to the file's place.
;; Errors: File not open, Illegal function call
.proc PositionHook
    LD A,1
    CALL SkipBasic
    PUSH AF
    LD IX,Basic::ConvertToByte
    CALL CallBasicIx
    LD IX,Basic::FindFile
    CALL CallBasicIx
    JP C,IllegalFunctionCallError
    JP Z,FileNotOpenError
    INC HL
    LD B,[HL]                           ; the handle
    INC HL
    LD C,[HL]                           ; the record's bytes less 1
    LD A,1
    LD DE,0
    LD HL,0
    PUSH BC
    LD C,DOS_SEEK
    CALL CallOrReport
    POP BC
    POP AF
    DEC A                               ; `LOC`
    JR NZ,GetLength
    PUSH BC
    CALL DivideByRecord
    POP BC
    JR GiveNumber

    ; The end's place is the length. Go there, and then back.
    GetLength:
    PUSH HL
    PUSH DE
    LD A,2
    LD DE,0
    LD HL,0
    LD C,DOS_SEEK
    PUSH BC
    CALL CallOrReport
    POP BC
    POP IX
    EX [SP],HL
    PUSH DE
    PUSH IX
    POP DE
    XOR A
    CALL CallOrReport
    POP DE
    POP HL
    GiveNumber:
    LD C,L
    LD B,H
    EX DE,HL
.endproc

;; Makes a number of 32 bits BASIC's value.
;; In: HL = the high word, BC = the low word
.proc StoreLong
    PUSH BC
    LD IX,Basic::FloatLine
    CALL CallBasicIx
    LD BC,$6545                         ; BC and DE have 65536
    LD DE,$6053
    CALL Basic::MultiplySingle
    LD HL,Accumulator
    LD DE,Argument
    LD BC,TYPE_DOUBLE
    LDIR
    POP HL
    LD IX,Basic::FloatLine
    CALL CallBasicIx
    CALL Basic::SingleToDouble
    JP Basic::AddDouble
.endproc

;; Divides a file's place by the bytes of a record, and rounds up.
;; In: HL = the place, DE = its high word, C = the record's bytes less 1
;; Out: HL = the quotient, DE = its high word
.proc DivideByRecord
    INC C
    JR NZ,ByLess

    ; By 256.
    LD A,L
    LD L,H
    LD H,E
    LD E,D
    LD D,0
    JR RoundUp
    ByLess:
    XOR A
    LD B,33
    NextBit:
    ADC A,A
    JR C,Subtract
    CP C
    CCF
    JR NC,PutBit
    Subtract:
    SUB C
    SCF
    PutBit:
    ADC HL,HL
    EX DE,HL
    ADC HL,HL
    EX DE,HL
    DJNZ NextBit
    RoundUp:
    OR A                                ; the remainder
    RET Z
    INC L
    RET NZ
    INC H
    RET NZ
    INC E
    RET NZ
    INC D
    RET
.endproc

;; Gives `DSKF`, for <HookDskfFunction>: the number of free clusters on a disk.
;; Errors: Bad drive name
.proc FreeSpaceHook
    CALL SkipBasic
    LD IX,Basic::ConvertToByte
    CALL CallBasicIx
    AND A                               ; 0 is the current drive
    CALL NZ,CheckDrive
    LD E,A
    LD C,DOS_ALLOC
    CALL FunctionsJump
    JP Basic::StoreInteger
.endproc

;; Runs `COPY`, for <HookCopyStatement>: copies the files that fit a name.
;; Errors: File not found, Syntax error, and those of the functions
.proc CopyHook
    CALL SkipBasic
    CALL ParseDriveAndName
    PUSH HL
    CALL SearchFirst
    POP HL
    CALL GetCharacter

    ; Without `TO`, the copies go to the current drive and directory with the same names.
    LD A,0
    PUSH HL
    LD HL,[PathBuffer]
    LD [HL],A
    POP HL
    JR Z,Start
    CALL ExpectCharacter
    .byte TOKEN_TO
    CALL ParseDriveAndName
    CALL GetCharacter
    RET NZ
    Start:
    PUSH HL
    NextFile:
    CALL Bios::CheckBreakRunning
    LD DE,FoundFile
    XOR A
    LD C,DOS_OPEN
    CALL CallOrReport
    LD A,B
    LD [CopySource],A
    XOR A
    LD C,DOS_HFTIME
    CALL CallOrReport
    LD [CopyTime],DE
    LD [CopyDate],HL
    LD A,NO_HANDLE
    LD [CopyTarget],A
    LD HL,CopyBreakEntry                ; close the files after control C
    LD [BreakEntry],HL
    CALL FindBuffer
    LD E,C                              ; DE is the buffer's address, HL its size
    LD D,B
    NextPart:
    PUSH HL
    PUSH DE
    ;; Reads until the buffer is full or the file ends.
    Fill:
    LD A,L
    OR H
    JR Z,HavePart
    PUSH HL
    PUSH DE
    LD A,[CopySource]
    LD B,A
    LD C,DOS_READ
    CALL FunctionsJump
    JR Z,Check
    CP DOSERR_EOF
    Check:
    JP NZ,CallOrStopCopy::Stop
    EX DE,HL
    POP HL
    ADD HL,DE                           ; the bytes that came, HL, move the address up
    EX [SP],HL
    SBC HL,DE                           ; and make the rest of the buffer smaller
    LD A,E
    OR D
    POP DE
    JR NZ,Fill
    HavePart:
    EX DE,HL
    POP DE
    PUSH DE
    SBC HL,DE
    LD A,[CopyTarget]
    INC A
    JR NZ,Write

    ; Make the target, with the source's information as a pattern for a name with `*` or `?`.
    PUSH HL
    LD HL,FoundFile + FileInfo::NAME
    LD DE,TargetFile + FileInfo::NAME
    LD BC,.sizeof(FileInfo::NAME)
    LDIR
    LD DE,[PathBuffer]
    LD B,0
    LD IX,TargetFile
    LD C,DOS_FNEW
    CALL CallOrStopCopy
    LD DE,TargetFile
    XOR A
    LD C,DOS_OPEN
    CALL CallOrStopCopy
    LD A,B
    LD [CopyTarget],A
    POP HL
    Write:
    POP DE
    LD A,[CopyTarget]
    LD B,A
    PUSH DE
    LD C,DOS_WRITE
    CALL CallOrStopCopy
    POP DE
    POP BC                              ; the buffer's size
    SBC HL,BC
    LD L,C
    LD H,B
    JR NC,NextPart                      ; the buffer was full: there may be more

    ; Give the copy the source's time, and close both.
    LD A,[CopyTarget]
    LD B,A
    LD A,1                              ; set it
    LD IX,[CopyTime]
    LD HL,[CopyDate]
    LD C,DOS_HFTIME
    CALL CallOrStopCopy
    LD A,[CopySource]
    LD B,A
    LD C,DOS_CLOSE
    CALL CallOrStopCopy
    LD A,[CopyTarget]
    LD B,A
    LD C,DOS_CLOSE
    CALL CallOrStopCopy
    LD HL,BasicBreakEntry
    LD [BreakEntry],HL
    CALL SearchNext
    JP NC,NextFile
    POP HL
    RET
.endproc

;; Keeps the first and last address for a transfer of the screen's memory, and finds a buffer.
;; The results are those of <FindBuffer>.
;; In: HL = the first address, BC = the last less it, and 1
.proc StartScreenTransfer
    LD [SaveEntry],HL
    LD [SaveEnd],BC
.endproc

;; Finds memory for a buffer: all that is free but 512 bytes, or file 0's buffer if that is less than 256 bytes.
;; Out: HL = its size, TransferAddress = its address
.proc FindBuffer
    LD HL,$10000 - 512
    ADD HL,SP
    JR NC,Done
    LD BC,[ArraysEnd]
    AND A
    SBC HL,BC
    JR C,Done
    LD A,H
    AND A
    RET NZ
    Done:
    LD BC,[File0Buffer]
    LD HL,256
    RET
.endproc

;; The routine for the end of a program while `COPY` runs. It returns, so that the function ends with the error.
CopyBreakEntry:
    .word GetCause

;; Calls a function for `COPY`, and reports an error once it has closed the files.
;; The results are the function's.
;; In: C = the function, with its parameters
.proc CallOrStopCopy
    CALL FunctionsJump
    RET Z
    Stop:
    PUSH AF
    LD HL,BasicBreakEntry
    LD [BreakEntry],HL
    LD A,[CopySource]
    LD B,A
    LD C,DOS_CLOSE
    CALL FunctionsJump
    LD A,[CopyTarget]
    LD B,A
    INC A                               ; 0 for <NO_HANDLE>
    LD C,DOS_CLOSE
    CALL NZ,FunctionsJump
    POP AF
    JR ReportDosError
.endproc

;; Calls a function with the name at <PathBuffer> and the information about a file at <FoundFile>, and reports its
;; errors. The results are the function's.
;; In: C = the function
.proc CallForFoundFile
    LD IX,FoundFile
.endproc

;; Calls a function with the name at <PathBuffer>, and reports its errors.
;; The results are the function's.
;; In: C = the function
.proc CallWithPath
    LD DE,[PathBuffer]
.endproc

;; Calls a function, and reports its errors.
;; The results are the function's.
;; In: C = the function
.proc CallOrReport
    CALL FunctionsJump
    RET Z
    JR ReportDosError
.endproc
