; retrocore: style=strict

;; The statements of Disk BASIC that start with `CALL`, and what they share with the hooks' routines.
;;
;; Disk BASIC is MSX BASIC with the routines that its hooks lead to. With MSX-DOS2 these work by its functions with file
;; handles, so that file names can have a path, and a file's block has the file's handle in place of a file control
;; block.

;; Runs a statement of `CALL`, called through <DiskHeader>. Only the ROM that has the system knows these.
;; In: StatementName = the name, HL = the text after it
;; Out: F = carry for another name, HL = the text after the statement
.proc HandleStatement
    EI
    LD A,[HookDiskSectors]              ; is Disk BASIC there?
    CP $C9
    SCF
    RET Z
    PUSH HL
    CALL GetPageSlot
    LD HL,DiskRomSlot
    CP [HL]
    JR NZ,JumpToDe::TryDriver
    LD HL,StatementTable
    NextStatement:
    LD DE,StatementName
    NextCharacter:
    LD A,[DE]
    CP [HL]
    JR NZ,JumpToDe::NextName
    INC DE
    INC HL
    AND A
    JR NZ,NextCharacter
    LD E,[HL]
    INC HL
    LD D,[HL]
    POP HL
    CALL GetCharacter                   ; with zero set at the statement's end
    CALL JumpToDe
    AND A
    RET
.endproc

;; Jumps to the routine whose address is in DE.
.proc JumpToDe
    PUSH DE
    RET
    ;; Goes past the name and its routine's address.
    NextName:
    LD C,$FF
    XOR A
    CPIR
    INC HL
    INC HL
    CP [HL]
    JR NZ,HandleStatement::NextStatement
    TryDriver:
    POP HL
    JP DriverStatement
.endproc

;; The names of the statements, each ending with a 0, with the addresses of their routines. The last name is empty.
StatementTable:
    .asciiz "SYSTEM"
    .word SystemStatement
    .asciiz "FORMAT"
    .word FormatStatement
    .asciiz "CHDRV"
    .word ChangeDriveStatement
    .asciiz "CHDIR"
    .word ChangeDirectoryStatement
    .asciiz "MKDIR"
    .word MakeDirectoryStatement
    .asciiz "RMDIR"
    .word RemoveDirectoryStatement
    .asciiz "RAMDISK"
    .word RamDiskStatement
    .byte 0

;; Runs `CALL SYSTEM` or `CALL SYSTEM("command")`: goes back to MSX-DOS2, which runs the command.
;; In: HL = the text, F = Z at the statement's end
;; Errors: Syntax error, Type mismatch
.proc SystemStatement
    LD DE,FoundFile                     ; the command is kept here for the while
    JR Z,Leave
    CALL ExpectCharacter
    .byte '('
    LD IX,Basic::EvaluateExpression
    CALL CallBasicIx
    PUSH HL
    LD IX,Basic::FreeStringOperand
    CALL CallBasicIx
    LD C,[HL]                           ; the string's length and address
    INC HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    LD DE,FoundFile
    INC C
    DEC C
    JR Z,HaveCommand
    LD B,0
    LDIR
    HaveCommand:
    POP HL
    CALL ExpectCharacter
    .byte ')'
    RET NZ
    Leave:
    XOR A
    LD [DE],A
    LD IX,Basic::CloseAllFiles
    CALL CallBasicIx
    CALL Bios::TextScreen
    CALL Bios::HideFunctionKeys
    LD HL,FoundFile
    JP StartDosAgain
.endproc

;; Runs `CALL FORMAT`.
;; In: HL = the text, F = Z at the statement's end
.proc FormatStatement
    RET NZ
    PUSH HL
    CALL FormatWithFreeMemory
    POP HL
    RET
.endproc

;; Runs `CALL CHDRV("A:")`: makes a drive the current one.
;; Errors: Bad drive name, Syntax error
.proc ChangeDriveStatement
    CALL ParenthesisThenName
    CALL ExpectCharacter
    .byte ')'
    PUSH HL
    LD BC,DOS_PARSE
    CALL CallWithPath
    EX DE,HL

    ; There must be a drive (bit 2) and nothing else (bit 0), up to the text's end.
    LD A,B
    AND %00000101
    XOR %00000100
    OR [HL]
    JP NZ,BadDriveNameError
    LD A,C
    CALL CheckDrive
    DEC A
    LD E,A
    LD C,DOS_SELDSK
    CALL FunctionsJump
    POP HL
    RET
.endproc

;; Checks that there is a drive.
;; In: A = the drive, from 1
;; Keeps: AF
;; Errors: Bad drive name
.proc CheckDrive
    PUSH AF
    LD C,DOS_LOGIN
    CALL FunctionsJump
    POP AF
    PUSH AF
    NextDrive:
    SRL H
    RR L
    DEC A
    JR NZ,NextDrive
    JP NC,BadDriveNameError
    POP AF
    RET
.endproc

;; Runs `CALL CHDIR("path")`: makes a directory the current one of its drive.
.proc ChangeDirectoryStatement
    CALL ParenthesisThenName
    CALL ExpectCharacter
    .byte ')'
    PUSH HL
    LD C,DOS_CHDIR
    CALL CallWithPath
    POP HL
    RET
.endproc

;; Runs `CALL MKDIR("path")`: makes a directory.
.proc MakeDirectoryStatement
    CALL ParenthesisThenName
    CALL ExpectCharacter
    .byte ')'
    PUSH HL
    LD B,ATTRIBUTE_DIRECTORY
    LD C,DOS_CREATE
    CALL CallWithPath
    CALL FlushBuffers
    POP HL
    RET
.endproc

;; Runs `CALL RMDIR("path")`: deletes the directories that fit the name. Each must be empty.
;; Errors: File not found, or Directory not found if only files fit the name
.proc RemoveDirectoryStatement
    CALL ParenthesisThenName
    CALL ExpectCharacter
    .byte ')'
    RET NZ
    PUSH HL
    LD B,ATTRIBUTE_DIRECTORY
    CALL SearchFirst::WithAttributes
    XOR A
    PUSH AF                             ; carry will tell that there was a directory
    NextFile:
    LD A,[FoundFile+FileInfo::ATTRIBUTES]
    AND ATTRIBUTE_DIRECTORY
    JR Z,Search
    LD DE,FoundFile
    LD C,DOS_DELETE
    CALL CallOrReport
    POP AF
    SCF
    PUSH AF
    Search:
    CALL SearchNext
    JR NC,NextFile
    POP AF
    LD A,DOSERR_NODIR
    JP NC,ReportDosError
    CALL FlushBuffers
    POP HL
    RET
.endproc

;; Runs `CALL RAMDISK(size, variable)`: makes a RAM disk of so many K, and gives the variable the size that it got.
;; Without a size it only gives the RAM disk's size.
;; Errors: Illegal function call for a negative size, RAM disk already exists, Syntax error, Type mismatch
.proc RamDiskStatement
    CALL ExpectCharacter
    .byte '('
    CP ','
    LD A,$FF                            ; tells the function to make none
    JR Z,HaveSize
    LD IX,Basic::EvaluateInteger
    CALL CallBasicIx
    INC D
    DEC D
    JP M,IllegalFunctionCallError

    ; The function takes the size in segments of 16K, rounded up here.
    LD B,4
    Halve:
    SRL D
    RR E
    JR NC,Next
    INC DE
    Next:
    DJNZ Halve

    ; At most $FE: $FF would ask for the size.
    LD A,E
    INC D
    DEC D
    JR NZ,Largest
    CP $FF
    JR NZ,HaveSize
    Largest:
    LD A,$FE
    HaveSize:
    PUSH AF
    LD A,[HL]
    CP ','
    LD DE,0                             ; no variable
    JR NZ,HaveVariable
    CALL GetCharacter::Next
    LD IX,Basic::FindVariable
    CALL CallBasicIx
    HaveVariable:
    POP BC
    CALL ExpectCharacter
    .byte ')'
    RET NZ
    LD A,[ValueType]
    CP TYPE_STRING                      ; of the variable, or of the size if there is none
    JP Z,TypeMismatchError
    PUSH HL
    PUSH DE
    PUSH AF
    LD C,DOS_RAMD
    CALL CallOrReport
    LD L,B                              ; B is the disk's size in segments
    LD H,0
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    LD [Accumulator+2],HL               ; where BASIC has an integer
    POP AF
    LD [ValueType],A
    POP DE
    LD A,E
    OR D
    CALL NZ,StoreResult
    POP HL
    RET
.endproc

;; Puts BASIC's value, an integer, into a variable.
;; In: Accumulator = the integer, ValueType = the variable's type, DE = its address
;; Errors: Type mismatch
.proc StoreResult
    PUSH DE
    LD HL,ValueType
    LD A,[HL]
    LD C,A
    LD [HL],TYPE_INTEGER
    LD HL,Accumulator+2
    CP TYPE_INTEGER
    JR Z,Copy
    CP TYPE_SINGLE
    JR Z,Convert
    CP TYPE_DOUBLE
    JP NZ,TypeMismatchError
    Convert:
    PUSH BC
    LD IX,Basic::ConvertToType
    CALL CallBasicIx
    POP BC
    LD HL,Accumulator
    Copy:
    LD B,0
    POP DE
    LDIR
    RET
.endproc

;; Checks that a file isn't open in BASIC yet.
;; In: PathBuffer = the address of its name
;; Keeps: BC, DE, HL
;; Errors: File already open
.proc CheckNotOpen
    PUSH HL
    PUSH DE
    PUSH BC
    XOR A
    LD [FoundFile],A                    ; no information about it yet
    LD HL,[FileTable]
    LD A,[LastFile]
    ;; Looks at the block of each file from <LastFile> down to 0.
    NextFile:
    PUSH AF
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    PUSH HL
    EX DE,HL
    LD A,[HL]
    AND A
    JR Z,Different
    INC HL                              ; to the block's device, a drive for a file on a disk
    INC HL
    INC HL
    INC HL
    LD A,[HL]
    CP DRIVE_LIMIT
    JR NC,Different
    LD A,[FoundFile]                    ; not 0 once the file was found
    AND A
    JR NZ,Compare
    PUSH HL
    LD DE,[PathBuffer]
    LD B,ATTRIBUTE_HIDDEN | ATTRIBUTE_SYSTEM
    LD IX,FoundFile
    LD C,DOS_FFIRST
    CALL SearchNext::Call
    POP HL
    JR C,PopAll                         ; there is no such file
    ;; Compares the open file with the one found, by its handle.
    Compare:
    DEC HL
    DEC HL
    DEC HL
    LD B,[HL]
    LD DE,FoundFile
    LD C,DOS_HTEST
    CALL CallOrReport
    LD A,B                              ; not 0 if both are the same
    AND A
    JP NZ,FileAlreadyOpenError
    Different:
    POP HL
    POP AF
    DEC A
    JP P,NextFile
    JP TakeBasicStack::PopRegisters
    PopAll:
    POP HL
    POP HL
    JP TakeBasicStack::PopRegisters
.endproc

;; Finds the first file for `FILES`. For the name of a directory these are the files in it.
;; In: A = the attributes that the search takes too, PathBuffer = the address of the name
;; Out: C = the drive, FoundFile = the file
;; Errors: File not found
.proc FindFirstForList
    PUSH AF
    LD B,0
    LD C,DOS_PARSE
    CALL CallWithPath
    POP AF
    PUSH BC
    PUSH DE
    PUSH HL
    PUSH AF
    LD B,A
    CALL SearchFirst::WithAttributes
    POP AF
    POP HL
    POP DE
    POP BC
    BIT 5,B                             ; a name with `*` or `?`
    RET NZ
    LD D,A
    LD A,[FoundFile+FileInfo::ATTRIBUTES]
    AND ATTRIBUTE_DIRECTORY
    RET Z
    LD A,L                              ; no name at the path's end
    CP E
    RET Z

    ; Search again, in the directory.
    PUSH BC
    LD B,D
    LD DE,FoundFile
    PUSH DE
    POP IX
    LD HL,EmptyText                     ; any name
    LD C,DOS_FFIRST
    CALL CallOrReport
    POP BC
    RET
.endproc

;; Finds the first file with a name, but no directory, hidden file or system's file.
;; In: PathBuffer = the address of the name
;; Out: FoundFile = the file
;; Errors: File not found
.proc SearchFirst
    LD B,0
    ;; Takes those with the attributes in B too.
    WithAttributes:
    LD C,DOS_FFIRST
    JP CallForFoundFile
.endproc

;; Finds the next file of a search.
;; Out: F = carry if there is none, FoundFile = the file
.proc SearchNext
    LD IX,FoundFile
    LD C,DOS_FNEXT
    ;; Calls a function, for which an unknown file isn't an error but gives carry.
    Call:
    CALL FunctionsJump
    RET Z
    CP DOSERR_NOFIL
    SCF
    RET Z
    JP ReportDosError
.endproc
