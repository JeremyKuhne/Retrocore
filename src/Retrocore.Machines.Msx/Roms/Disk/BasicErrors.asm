; retrocore: style=strict

;; Disk BASIC's errors, and routines that all of it uses ($7196-$7396).

;; Reports Bad FAT.
.proc BadFatError
    LD E,ERROR_BAD_FAT
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Reports Bad file mode.
.proc BadFileModeError
    LD E,ERROR_BAD_FILE_MODE
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Reports Bad drive name.
.proc BadDriveNameError
    LD E,ERROR_BAD_DRIVE_NAME
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Reports Bad sector number.
.proc BadSectorNumberError
    LD E,ERROR_BAD_SECTOR_NUMBER
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Reports File still open.
.proc FileStillOpenError
    LD E,ERROR_FILE_STILL_OPEN
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Reports File already exists.
.proc FileAlreadyExistsError
    LD E,ERROR_FILE_ALREADY_EXISTS
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Reports Disk full.
.proc DiskFullError
    LD E,ERROR_DISK_FULL
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Reports Too many files.
.proc TooManyFilesError
    LD E,ERROR_TOO_MANY_FILES
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Reports Disk write protected.
.proc WriteProtectedError
    LD E,ERROR_WRITE_PROTECTED
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Reports Disk I/O error.
.proc DiskIoError
    LD E,ERROR_DISK_IO
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Reports Disk offline.
.proc DiskOfflineError
    LD E,ERROR_DISK_OFFLINE
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Reports Rename across disk.
.proc RenameAcrossDiskError
    LD E,ERROR_RENAME_ACROSS_DISK
    LD BC,0

    ; File 0 is closed, for the file of a program that was being saved or loaded.
    ReportAndClose:
    XOR A
    LD [LoadFlags],A
    LD [ProgramLoadFlag],A
    PUSH DE
    LD IX,Basic::CloseFile
    CALL CallBasicIx
    POP DE
    LD IX,Basic::ReportError
    JP CallBasicIx
.endproc

;; Gives the text of one of Disk BASIC's errors, for <HookShowError>.
;;
;; It copies the text to RAM, and gives BASIC that as its first text.
;; In: E = the error's code
;; Out: E = 1 and HL = the text, for a code of Disk BASIC's
.proc ShowErrorHook
    .if DRIVER = DRIVER_FSA1WX
    EI
    LD A,E
    SUB ERROR_BAD_FAT
    RET C
    CP ERROR_RENAME_ACROSS_DISK-ERROR_BAD_FAT+1
    RET NC
    INC A
    .else
    LD A,E
    CP ERROR_BAD_FAT
    RET C
    CP ERROR_RENAME_ACROSS_DISK+1
    RET NC
    SUB ERROR_BAD_FAT-1
    .endif
    LD B,A
    LD HL,ErrorTexts
    NextCharacter:
    LD A,[HL]
    AND A
    INC HL
    JR NZ,NextCharacter
    DJNZ NextCharacter
    DEC HL
    LD DE,ErrorTextBuffer
    PUSH DE
    LD BC,22
    LDIR
    LD E,1
    POP HL
    RET
.endproc

;; The texts of the errors from <ERROR_BAD_FAT> up, each between zeros.
ErrorTexts:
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

;; The address of <DiskErrorInBasic>, for the errors of a disk while BASIC runs.
BasicErrorEntry:
    .word DiskErrorInBasic

;; Reports a disk's error as one of BASIC's.
;; In: C = the error of the disk's driver, bit 0 = set for writing, bit 7 = set for a file allocation table that is
;;   wrong
.proc DiskErrorInBasic
    BIT 7,C
    JP NZ,BadFatError
    RES 0,C
    LD B,0
    LD HL,DriverErrors
    ADD HL,BC
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    JP [HL]
.endproc

;; The routines for the driver's errors, by the error's code.
DriverErrors:
    .word WriteProtectedError           ; write protected
    .word DiskOfflineError              ; not ready
    .word DiskIoError                   ; data error
    .word DiskIoError                   ; seek error
    .word DiskIoError                   ; record not found
    .word DiskIoError                   ; write fault
    .word DiskIoError                   ; any other

;; Takes the character that follows the call.
;; In: HL = the text, the byte after the call = the character
;; Out: HL = the text after it, A = the next character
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

;; Gives the character at HL.
;; Out: A = the character, zero = set at the end of a statement, HL = its address
.proc GetCharacter
    DEC HL
    ;; Gives the character after HL.
    GetNext:
    LD IX,Basic::GetNextCharacter
    JR CallBasicIx
    .res 3, $00                         ; never run
.endproc

;; Takes the hook out again, and lets BASIC's memory end at <HighMemory>, called through <HookDefaultTypes>.
.proc SetFileSpace
    LD A,$C9
    LD [HookDefaultTypes],A
    LD DE,[HighMemory]
    LD [WorkBottom],DE
    RET
.endproc

;; What <HookDefaultTypes> gets when a disk starts.
DefaultTypesHook:
    RST $30                             ; <Bios::CallSlotInline>
    .byte 0                             ; the slot goes here
    .word SetFileSpace
    RET

;; The bytes of the <DefaultTypesHook>.
DEFAULT_TYPES_HOOK_BYTES = * - DefaultTypesHook

;; Reports String formula too complex.
.proc StringFormulaError
    LD E,ERROR_STRING_FORMULA_TOO_COMPLEX
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Reports Type mismatch.
.proc TypeMismatchError
    LD E,ERROR_TYPE_MISMATCH
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Reports Out of memory.
.proc OutOfMemoryError
    LD E,ERROR_OUT_OF_MEMORY
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Reports File not open.
.proc FileNotOpenError
    LD E,ERROR_FILE_NOT_OPEN
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Reports Input past end.
.proc InputPastEndError
    LD E,ERROR_INPUT_PAST_END
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Reports Field overflow.
.proc FieldOverflowError
    LD E,ERROR_FIELD_OVERFLOW
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Reports File already open.
.proc FileAlreadyOpenError
    LD E,ERROR_FILE_ALREADY_OPEN
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Reports Bad file number.
.proc BadFileNumberError
    LD E,ERROR_BAD_FILE_NUMBER
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Reports Bad file name.
.proc BadFileNameError
    LD E,ERROR_BAD_FILE_NAME
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Reports File not found.
.proc FileNotFoundError
    LD E,ERROR_FILE_NOT_FOUND
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Reports Illegal function call.
.proc IllegalFunctionCallError
    LD E,ERROR_ILLEGAL_FUNCTION_CALL
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Reports Syntax error.
.proc SyntaxError
    LD E,ERROR_SYNTAX
    LD IX,Basic::ReportError
.endproc

;; Calls a routine of BASIC's. It gives back what the routine does.
;; In: IX = its address
.proc CallBasicIx
    CALL Bios::CallBasic
    EI
    RET
.endproc

;; Takes a drive's name from a file's name, for <HookDeviceName>.
;;
;; When `BSAVE` or `BLOAD` asks for the name, it also makes the call return to <SaveBinaryJump> or <LoadBinaryJump>.
;; In: HL = the text of the name, E = its length
;; Out: with a drive, A = the drive from 1, HL = the text after the colon and E = its length, zero = clear
;; Errors: Bad drive name, Bad file name
.proc DeviceNameHook
    EI
    PUSH HL
    PUSH DE

    ; Where BASIC's return address is depends on whether the ROM's slot is expanded.
    LD A,[DiskRomSlot]
    ADD A,A
    LD HL,$10
    JR NC,CheckCaller
    LD L,$18
    CheckCaller:
    ADD HL,SP
    LD E,[HL]
    INC HL
    LD D,[HL]
    PUSH HL
    LD HL,Basic::SaveBinary
    RST $20
    POP HL
    JR Z,ForSave
    PUSH HL
    LD HL,Basic::LoadBinary
    RST $20
    POP HL
    JR NZ,CheckName
    LD DE,LoadBinaryJump
    JR PutReturn
    ForSave:
    LD DE,SaveBinaryJump
    PutReturn:
    LD [HL],D
    DEC HL
    LD [HL],E
    CheckName:
    POP DE
    POP HL
    LD A,E
    CP 2
    RET C
    LD A,[HL]
    CP ':'
    JR Z,BadFileNameError
    INC HL
    LD A,[HL]
    CP ':'
    DEC HL
    RET NZ
    CALL SkipBasic
    LD A,[HL]
    AND $DF
    SUB 'A'-1
    PUSH HL
    LD HL,DriveCount
    CP [HL]
    POP HL
    JR Z,HasDrive
    JP NC,BadDriveNameError
    HasDrive:
    INC HL
    INC HL
    DEC E
    DEC E

    ; Clear zero, and keep E.
    PUSH DE
    INC E
    POP DE
    RET
.endproc

;; Gives the current drive for a name without a device, for <HookNoDevice>.
;; Out: A = 0
.proc NoDeviceHook
    EI
    LD A,0
    RET
.endproc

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
    LD HL,$0C
    JR NC,PutReturn
    LD L,$14
    PutReturn:
    ADD HL,SP
    LD [HL],<ReturnInRam
    INC HL
    LD [HL],>ReturnInRam
    POP AF
    POP HL
    RET
.endproc
