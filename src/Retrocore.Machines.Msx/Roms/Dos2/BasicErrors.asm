; retrocore: style=strict

;; The errors of Disk BASIC, and the routines that its other parts share.

;; The routine for disk errors in Disk BASIC.
BasicErrorEntry:
    .word StopOnDiskError

;; Has the function that met a disk error end with it, so that <ReportDosError> gets it.
;; Out: C = 2, to stop
.proc StopOnDiskError
    LD C,2
    RET
.endproc

;; The routine for the end of a program in Disk BASIC.
BasicBreakEntry:
    .word BreakInBasic

;; Gives the cause of an error.
;; In: A = the error, B = the disk's error if that is <DOSERR_ABORT>
;; Out: A = the cause, F = Z if it is 0
.proc GetCause
    CP DOSERR_ABORT
    JR NZ,HaveCause
    LD A,B
    HaveCause:
    OR A
    RET
.endproc

;; Reports what has ended a program, or goes to BASIC's prompt if there was no error.
;; In: A = the error, B = the disk's error if that is <DOSERR_ABORT>
.proc BreakInBasic
    CALL GetCause
    JR NZ,ReportDosError
    LD IX,Basic::WarmStart
    JP CallBasicIx
.endproc

;; BASIC's codes for the errors of MSX-DOS2 from <DOSERR_HDEAD> up. Those that BASIC has no name for stay as they are:
;; BASIC calls them unprintable.
ErrorCodes:
    .byte DOSERR_HDEAD
    .byte ERROR_BAD_DRIVE_NAME          ; <DOSERR_NRAMD>
    .byte ERROR_RAM_DISK_EXISTS         ; <DOSERR_RAMDX>
    .byte DOSERR_ITIME
    .byte DOSERR_IDATE
    .byte DOSERR_ELONG
    .byte DOSERR_IENV
    .byte DOSERR_IDEV
    .byte DOSERR_NOPEN
    .byte DOSERR_IHAND
    .byte DOSERR_NHAND
    .byte DOSERR_IPROC
    .byte DOSERR_ACCV
    .byte ERROR_INPUT_PAST_END          ; <DOSERR_EOF>
    .byte ERROR_BAD_FAT                 ; <DOSERR_FILE>
    .byte DOSERR_OV64K
    .byte ERROR_FILE_STILL_OPEN         ; <DOSERR_FOPEN>
    .byte ERROR_FILE_ALREADY_EXISTS     ; <DOSERR_FILEX>
    .byte ERROR_DIRECTORY_EXISTS        ; <DOSERR_DIRX>
    .byte ERROR_FILE_ALREADY_EXISTS     ; <DOSERR_SYSX>
    .byte ERROR_BAD_FILE_NAME           ; <DOSERR_DOT>
    .byte DOSERR_IATTR
    .byte ERROR_FILE_ALREADY_EXISTS     ; <DOSERR_DIRNE>
    .byte ERROR_FILE_WRITE_PROTECTED    ; <DOSERR_FILRO>
    .byte DOSERR_DIRE
    .byte ERROR_FILE_ALREADY_EXISTS     ; <DOSERR_DUPF>
    .byte ERROR_DISK_FULL               ; <DOSERR_DKFUL>
    .byte ERROR_TOO_MANY_FILES          ; <DOSERR_DRFUL>
    .byte ERROR_DIRECTORY_NOT_FOUND     ; <DOSERR_NODIR>
    .byte ERROR_FILE_NOT_FOUND          ; <DOSERR_NOFIL>
    .byte ERROR_BAD_FILE_NAME           ; <DOSERR_PLONG>
    .byte ERROR_BAD_FILE_NAME           ; <DOSERR_IPATH>
    .byte ERROR_BAD_FILE_NAME           ; <DOSERR_IFNM>
    .byte ERROR_BAD_DRIVE_NAME          ; <DOSERR_IDRV>
    .byte DOSERR_IBDOS
    .byte $DD
    .byte DOSERR_NORAM
    .byte DOSERR_INTER
    .byte $E0, $E1, $E2, $E3, $E4, $E5, $E6, $E7
    .byte $E8, $E9, $EA, $EB, $EC, $ED, $EE, $EF
    .byte DOSERR_IFORM
    .byte DOSERR_NOUPB
    .byte ERROR_BAD_FAT                 ; <DOSERR_IFAT>
    .byte ERROR_DISK_IO                 ; <DOSERR_SEEK>
    .byte ERROR_DISK_IO                 ; <DOSERR_WFILE>
    .byte ERROR_DISK_IO                 ; <DOSERR_WDISK>
    .byte ERROR_DISK_IO                 ; <DOSERR_NDOS>
    .byte ERROR_DISK_IO                 ; <DOSERR_UFORM>
    .byte ERROR_WRITE_PROTECTED         ; <DOSERR_WPROT>
    .byte ERROR_DISK_IO                 ; <DOSERR_RNF>
    .byte ERROR_DISK_IO                 ; <DOSERR_DATA>
    .byte ERROR_DISK_IO                 ; <DOSERR_VERFY>
    .byte ERROR_DISK_OFFLINE            ; <DOSERR_NRDY>
    .byte ERROR_DISK_IO                 ; <DOSERR_DISK>
    .byte ERROR_DISK_IO                 ; <DOSERR_WRERR>
    .byte ERROR_DISK_IO                 ; <DOSERR_NCOMP>

;; Reports an error of MSX-DOS2.
;; In: A = the error
;; Errors: the error, or none and BASIC's prompt for control STOP or control C
.proc ReportDosError
    PUSH AF
    CALL FlushBuffers                   ; writes what the buffers have
    POP AF
    CP DOSERR_STOP
    JR Z,Compare
    CP DOSERR_CTRLC
    Compare:
    LD IX,Basic::WarmStart
    JR Z,CallBasicIx
    LD E,A
    CP DOSERR_HDEAD
    JR C,WithClose
    LD C,A
    LD B,0
    LD HL,ErrorCodes - DOSERR_HDEAD
    ADD HL,BC
    LD A,[HL]
    LD E,A
    CP ERROR_BAD_FAT
    JR C,ReportAndClose::Report         ; one of BASIC's own
    WithClose:
    .byte $01                           ; `LD BC,nn`: like all those below, it takes the next instruction with it
.endproc

;; Reports Bad FAT.
.proc BadFatError
    LD E,ERROR_BAD_FAT
    .byte $01
.endproc

;; Reports Bad file mode.
.proc BadFileModeError
    LD E,ERROR_BAD_FILE_MODE
    .byte $01
.endproc

;; Reports Bad drive name.
.proc BadDriveNameError
    LD E,ERROR_BAD_DRIVE_NAME
    .byte $01
.endproc

;; Reports Bad sector number.
.proc BadSectorNumberError
    LD E,ERROR_BAD_SECTOR_NUMBER
    .byte $01
.endproc

;; Reports File still open.
.proc FileStillOpenError
    LD E,ERROR_FILE_STILL_OPEN
    .byte $01
.endproc

;; Reports File already exists.
.proc FileAlreadyExistsError
    LD E,ERROR_FILE_ALREADY_EXISTS
    .byte $01
.endproc

;; Reports Disk full.
.proc DiskFullError
    LD E,ERROR_DISK_FULL
    .byte $01
.endproc

;; Reports Too many files.
.proc TooManyFilesError
    LD E,ERROR_TOO_MANY_FILES
    .byte $01
.endproc

;; Reports Disk write protected.
.proc WriteProtectedError
    LD E,ERROR_WRITE_PROTECTED
    .byte $01
.endproc

;; Reports Disk I/O error.
.proc DiskIoError
    LD E,ERROR_DISK_IO
    .byte $01
.endproc

;; Reports Disk offline.
.proc DiskOfflineError
    LD E,ERROR_DISK_OFFLINE
    .byte $01
.endproc

;; Reports Rename across disk.
.proc RenameAcrossDiskError
    LD E,ERROR_RENAME_ACROSS_DISK
    .byte $01
.endproc

;; Reports File write protected.
.proc FileWriteProtectedError
    LD E,ERROR_FILE_WRITE_PROTECTED
    .byte $01
.endproc

;; Reports Directory already exists.
.proc DirectoryExistsError
    LD E,ERROR_DIRECTORY_EXISTS
    .byte $01
.endproc

;; Reports Directory not found.
.proc DirectoryNotFoundError
    LD E,ERROR_DIRECTORY_NOT_FOUND
    .byte $01
.endproc

;; Reports RAM disk already exists.
.proc RamDiskExistsError
    LD E,ERROR_RAM_DISK_EXISTS
.endproc

;; Closes file 0, and reports an error.
;; In: E = its code
.proc ReportAndClose
    XOR A
    LD [LoadFlags],A
    PUSH DE
    LD IX,Basic::CloseFile
    CALL CallBasicIx
    POP DE                              ; now E is the error again
    Report:
    .byte $01                           ; `ld bc`, which skips the next instruction
.endproc

;; Reports String formula too complex.
.proc StringFormulaError
    LD E,ERROR_STRING_FORMULA_TOO_COMPLEX
    .byte $01
.endproc

;; Reports Type mismatch.
.proc TypeMismatchError
    LD E,ERROR_TYPE_MISMATCH
    .byte $01
.endproc

;; Reports Out of memory.
.proc OutOfMemoryError
    LD E,ERROR_OUT_OF_MEMORY
    .byte $01
.endproc

;; Reports Illegal function call.
.proc IllegalFunctionCallError
    LD E,ERROR_ILLEGAL_FUNCTION_CALL
    .byte $01
.endproc

;; Reports Syntax error.
.proc SyntaxError
    LD E,ERROR_SYNTAX
    .byte $01
.endproc

;; Reports Field overflow.
.proc FieldOverflowError
    LD E,ERROR_FIELD_OVERFLOW
    .byte $01
.endproc

;; Reports Bad file number.
.proc BadFileNumberError
    LD E,ERROR_BAD_FILE_NUMBER
    .byte $01
.endproc

;; Reports File not found.
.proc FileNotFoundError
    LD E,ERROR_FILE_NOT_FOUND
    .byte $01
.endproc

;; Reports File already open.
.proc FileAlreadyOpenError
    LD E,ERROR_FILE_ALREADY_OPEN
    .byte $01
.endproc

;; Reports Input past end.
.proc InputPastEndError
    LD E,ERROR_INPUT_PAST_END
    .byte $01
.endproc

;; Reports Bad file name.
.proc BadFileNameError
    LD E,ERROR_BAD_FILE_NAME
    .byte $01
.endproc

;; Reports File not open.
.proc FileNotOpenError
    LD E,ERROR_FILE_NOT_OPEN
.endproc

;; Reports an error of BASIC.
;; In: E = its code
.proc ReportError
    XOR A
    LD [ProgramLoadFlag],A
    LD IX,Basic::ReportError
.endproc

;; Calls a routine of BASIC, and turns interrupts on.
;; The results are the routine's.
;; In: IX = its address
.proc CallBasicIx
    CALL Bios::CallBasic
    EI
    RET
.endproc

;; Takes a character of BASIC's text that must be the one after the call, and then the next one. The return is past it.
;; In: HL = the text
;; Out: HL = the text after the character, A = the next character, F = Z at the statement's end
;; Errors: Syntax error
.proc ExpectCharacter
    CALL GetCharacter
    EX [SP],HL
    CP [HL]
    JR NZ,SyntaxError
    INC HL
    EX [SP],HL
    INC HL
.endproc

;; Gives the character of BASIC's text at HL, but goes past spaces.
;; Out: HL = the character's address, A = the character, F = Z at the statement's end, and carry for a digit
.proc GetCharacter
    DEC HL
    ;; Takes the one after HL.
    Next:
    LD IX,Basic::GetNextCharacter
    JR CallBasicIx
.endproc

;; Takes a drive's name and a path from a file's name, for <HookDeviceName>.
;;
;; The whole name goes to <PathBuffer>, for the functions of MSX-DOS2. If it has no path, its parts are checked, and
;; spaces in them are left out. When `BSAVE` or `BLOAD` asks for the name, it also makes the call return to
;; <SaveBinaryJump> or <LoadBinaryJump>.
;; In: HL = the text of the name, E = its length
;; Out: for a file on a disk, A = the drive from 1, or 0 for the current one, HL = the text after the drive's name and E
;;   = its length, or with a path HL = the same as before and E = 0
;; Errors: Bad drive name, Bad file name
.proc DeviceNameHook
    EI
    LD A,':'
    CP [HL]
    JR Z,BadFileNameError
    PUSH HL
    PUSH DE
    LD A,E
    CP 64
    JR NC,BadFileNameError
    LD C,E
    LD B,0
    LD DE,[PathBuffer]
    PUSH BC
    PUSH DE
    LDIR
    XOR A
    LD [DE],A

    ; A 0 in the name would end it too early.
    POP HL
    POP BC
    CPIR
    JR Z,BadFileNameError
    LD C,DOS_PARSE
    CALL CallWithPath
    LD A,[DE]
    CP ':'
    JR NZ,IsDisk
    POP DE                              ; another device's name: BASIC looks for it
    POP HL
    RET
    IsDisk:
    BIT 2,B                             ; is there a drive in it?
    JR NZ,HaveDrive
    LD C,0

    ; Bit 1 tells of a directory, and bits 6 and 7 of `.` and `..`. Such a path is taken as it is.
    HaveDrive:
    LD A,B
    AND %11000010
    JR Z,NameOnly
    LD A,[DE]
    OR A
    JR NZ,BadFileNameError
    POP DE
    LD E,A
    PUSH DE
    PUSH BC
    JR LeaveBasic
    NameOnly:
    POP DE
    POP HL
    LD IX,[PathBuffer]
    BIT 2,B
    JR Z,HaveName
    INC HL                              ; past the drive's name
    INC HL
    DEC E
    DEC E
    INC IX
    INC IX
    HaveName:
    PUSH HL
    PUSH DE
    PUSH BC
    INC E
    DEC E
    JR Z,LeaveBasic
    LD C,E
    LD A,[HL]
    CP ' '
    JP Z,BadFileNameError
    LD B,8
    CALL CopyNamePart
    JR Z,PutEnd
    BIT 1,D                             ; it ends with the first byte of a character of two bytes
    JR Z,PutPoint
    DEC IX
    PutPoint:
    LD A,'.'
    LD [IX],A
    INC IX
    CP [HL]                             ; does the name have a point here?
    JR NZ,Extension
    INC HL
    DEC C
    JR Z,PutEnd
    Extension:
    LD B,3
    CALL CopyNamePart
    JR Z,PutEnd
    LD A,[HL]
    CP ' '
    JP NZ,BadFileNameError
    LD C,0
    PutEnd:
    LD [IX],C                           ; C is 0

    ; Leave the rest of BASIC's routine out, as <SkipBasic> does.
    LeaveBasic:
    LD A,[DiskRomSlot]
    ADD A,A
    LD HL,12
    JR NC,PutReturn
    LD L,20
    PutReturn:
    ADD HL,SP
    LD [HL],<ReturnInRam
    INC HL
    LD [HL],>ReturnInRam

    ; The return address of BASIC's routine that works out a file's name is 6 bytes on.
    INC HL
    INC HL
    INC HL
    INC HL
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    PUSH HL
    LD HL,Basic::SaveBinary
    RST $20
    LD BC,[SaveBinaryJump]
    JR Z,PutCaller
    LD HL,Basic::LoadBinary
    RST $20
    LD BC,[LoadBinaryJump]
    JR Z,PutCaller
    LD C,E                              ; any other stays
    LD B,D
    PutCaller:
    POP HL
    LD [HL],B
    DEC HL
    LD [HL],C
    POP BC                              ; C is the drive
    LD A,C
    OR A
    CALL NZ,CheckDrive
    POP DE
    POP HL
    RET
.endproc

;; Copies a part of a file's name, without the spaces after it.
;; In: HL = the text, B = the most characters, C = the length of the text, IX = where the part goes
;; Out: HL and C = the rest of the text, IX = past the part, D = the flags of <DOS_CHKCHR>, F = Z at the text's end
.proc CopyNamePart
    LD D,1
    NextCharacter:
    PUSH HL
    PUSH BC
    LD E,[HL]
    LD C,DOS_CHKCHR
    CALL CallOrReport
    POP BC
    POP HL
    LD A,E
    BIT 4,D                             ; a character that can't be in a name ends the part
    JR NZ,Compare
    LD [IX],A
    INC IX
    INC HL
    DEC C
    RET Z
    DJNZ NextCharacter
    RET
    NextSpace:
    LD A,[HL]
    Compare:
    CP ' '
    RET NZ
    INC HL
    DEC C
    RET Z
    DJNZ NextSpace
    RET
.endproc

;; Gives the current drive for a name without a device, for <HookNoDevice>.
;; Out: A = 0
.proc NoDeviceHook
    EI
    LD A,0
    RET
.endproc

;; Gives the text of one of Disk BASIC's errors, for <HookShowError>.
;;
;; It copies the text to RAM, and has BASIC show that as the error's text.
;; In: E = the error's code
;; Out: E = 1 and HL = the text, for a code of Disk BASIC's
.proc ShowErrorHook
    EI
    LD A,E
    SUB ERROR_BAD_FAT
    RET C
    CP ERROR_RAM_DISK_EXISTS - ERROR_BAD_FAT + 1
    RET NC
    INC A
    LD B,A
    LD HL,BasicErrorTexts
    NextCharacter:
    LD A,[HL]
    AND A
    INC HL
    JR NZ,NextCharacter
    DJNZ NextCharacter
    DEC HL
    LD DE,StartReturn
    PUSH DE
    LD BC,ERROR_TEXT_BYTES
    LDIR
    LD E,1
    POP HL
    RET
.endproc

;; The texts of the errors from <ERROR_BAD_FAT> up, each between zeros.
BasicErrorTexts:
    .byte 0
    .asciiz "Bad FAT"
    .asciiz "Bad file mode"
    .asciiz "Bad drive name"
    .asciiz "Bad sector number"
    .asciiz "File still open"
    .asciiz "File already exists"
    .asciiz "Disk full"
    .asciiz "Too many files"
    .asciiz "Disk write protected"
    .asciiz "Disk I/O error"
    .asciiz "Disk offline"
    .asciiz "Rename across disk"
    .asciiz "File write protected"
    .asciiz "Directory already exists"
    .asciiz "Directory not found"
    .asciiz "RAM disk already exists"

;; Makes the call of a hook return past the rest of BASIC's routine.
;;
;; It changes the hook's return address on the stack to <ReturnInRam>.
;; Keeps: AF, BC, DE, HL
.proc SkipBasic
    EI
    PUSH HL
    PUSH AF
    LD A,[DiskRomSlot]
    ADD A,A
    LD HL,12
    JR NC,PutReturn
    LD L,20
    PutReturn:
    ADD HL,SP
    LD [HL],<ReturnInRam
    INC HL
    LD [HL],>ReturnInRam
    POP AF
    POP HL
    RET
.endproc

;; Multiplies two numbers of 16 bits.
;; In: BC = one number, DE = the other
;; Out: HL = the product's high word, BC = its low word
;; Keeps: DE
.proc Multiply
    LD HL,0
    ;; Adds HL to the product.
    WithAddend:
    LD A,17
    NextBit:
    RR B
    RR C
    DEC A
    RET Z
    JR NC,ShiftRight
    ADD HL,DE
    ShiftRight:
    RR H
    RR L
    JR NextBit
.endproc
