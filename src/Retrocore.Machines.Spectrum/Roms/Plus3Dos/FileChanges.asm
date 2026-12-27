; retrocore: style=strict

;; What is done to whole files: their access, attributes and names, and deleting them. Also a disk's free room, and the
;; drive and the user area for names without one.

;; Changes what an open file is for. If it can't be, it stays as it was.
;;
;; <TestReadOnly> gets the address of <FileBlock::ACCESS> here, not the entry's. So bit 7 of <FileBlock::RECORD> counts,
;; and not the attribute `P`.
;; In: B = the file's number, C = the new <FileBlock::ACCESS>
;; Out: carry = set if it worked; or else A = the error
.proc SetAccess
    LD E,C
    PUSH DE
    CALL GetOpenFile
    CALL C,LogInFile
    CALL C,WriteFileOut
    POP DE
    RET NC
    LD HL,FileBlock::ACCESS
    ADD HL,BC
    LD D,[HL]
    LD [HL],E
    PUSH HL
    PUSH DE
    CALL TestAccess
    POP DE
    POP HL
    JR NC,KeepOld
    BIT WRITES,E
    JR Z,IsAllowed
    CALL TestReadOnly
    CALL C,TestWritable
    JR NC,KeepOld
    IsAllowed:
    SET IS_OPEN,[HL]
    SCF
    RET
    KeepOld:
    LD [HL],D
    OR A
    RET
.endproc

;; Gives how much room a disk has left.
;; In: A = the drive's letter
;; Out: carry = set if it worked, with HL = the room in K; or else A = the error
.proc GetFreeSpace
    CALL MakeCapital
    CALL LogInDrive
    RET NC
    JP CountFreeSpace
.endproc

;; Sets the user area for names without one.
;; In: A = the area, 0 to 15, or $FF to leave it
;; Out: carry = set if it worked, with A = the area; or else A = the error
;; Errors: <DosError::BAD_PARAMETER>
.proc SetUser
    CP $FF
    JR Z,GetUser
    CP 16
    LD B,A
    LD A,DosError::BAD_PARAMETER
    RET NC
    LD A,B
    LD [DefaultUser],A
    GetUser:
    LD A,[DefaultUser]
    SCF
    RET
.endproc

;; Sets the drive for names without one.
;; In: A = the drive's letter, or $FF to leave it
;; Out: carry = set if it worked, with A = the letter; or else A = the error
;; Errors: <DosError::NO_DRIVE>, <DosError::BAD_PARAMETER>
.proc SetDrive
    CALL MakeCapital
    CP $FF
    JR Z,Get
    LD B,A
    CALL FindDriveBlock
    RET NC
    LD A,B
    LD [DefaultDrive],A
    Get:
    LD A,[DefaultDrive]
    SCF
    RET
.endproc

;; Deletes files.
;; In: HL = the name, which can have `?` and `*`
;; Out: carry = set if it worked; or else A = the error
.proc DeleteFiles
    LD BC,NameBlock
    CALL ReadFileNames
    CALL C,LogInFile
    RET NC
.endproc

;; Deletes the files with a <FileBlock>'s name.
;; In: BC = the <FileBlock>, IX = the <DriveBlock>
;; Out: carry = set if it worked; or else A = the error
.proc DeleteNamed
    CALL TestNotOpen
    CALL C,TestWritable
    RET NC
    LD HL,DeleteEntry
    JP ChangeNotOpen
.endproc

;; Deletes an entry with the name, for <ScanDirectory>.
;; In: BC = the <FileBlock>, HL = the entry, DE = its number, IX = the <DriveBlock>
;; Out: carry = set and zero = clear to go on; or else carry = clear and A = the error
.proc DeleteEntry
    CALL IsSameFileOrPassword
    RET NZ
    CALL TestReadOnly
    RET NC
    PUSH HL
    PUSH DE
    XOR A                               ; its blocks are free
    CALL MarkEntryBlocks
    POP DE
    POP HL
    LD [HL],NO_ENTRY_USER
    CALL StoreEntry
    RET NC
    CALL AddFreeEntry
    SBC A,A                             ; $FF: carry = set, zero = clear
    LD [EntryWasChanged],A
    RET
.endproc

;; Changes files' attributes. A file with one in both sets loses it.
;;
;; Bits 6 to 3 are the first four letters of the name, and bits 2 to 0 those of the type: `P`, `S` and `A`.
;; In: D = the ones to set, E = the ones to take away, HL = the name, which can have `?` and `*`
;; Out: carry = set if it worked; or else A = the error
.proc SetAttributes
    LD [ClearedAttributes],DE
    LD BC,NameBlock
    CALL ReadFileNames
    CALL C,LogInFile
    CALL C,TestWritable
    RET NC
    LD HL,ChangeEntryAttributes
    JR RenameNamed::ChangeEntries
.endproc

;; Renames a file.
;; In: DE = the new name, HL = the old name
;; Out: carry = set if it worked; or else A = the error
;; Errors: <DosError::OTHER_DRIVE>, <DosError::FILE_EXISTS>, <DosError::NO_FILE>, <DosError::BAD_NAME>,
;; <DosError::FILE_IN_USE>, <DosError::READ_ONLY_FILE>, or a disk's error
.proc RenameFile
    PUSH DE
    LD BC,OldNameBlock
    CALL ReadFileName
    CALL C,LogInFile
    POP HL
    PUSH BC
    LD BC,NameBlock
    CALL C,ReadFileName
    POP BC
    RET NC
.endproc

;; Renames the file with a <FileBlock>'s name to the name in <NameBlock>.
;; In: BC = the <FileBlock>, IX = the <DriveBlock>
;; Out: carry = set if it worked; or else A = the error
.proc RenameNamed
    LD HL,FileBlock::DRIVE
    ADD HL,BC
    LD A,[NameBlock+FileBlock::DRIVE]
    XOR [HL]
    LD A,DosError::OTHER_DRIVE
    RET NZ
    CALL TestWritable
    PUSH BC
    LD BC,NameBlock
    CALL C,TestNotOpen
    LD HL,IsSameFileOrPassword
    CALL C,ScanDirectory
    POP BC
    RET NC
    CCF
    LD A,DosError::FILE_EXISTS
    RET Z
    LD HL,RenameEntry
    ChangeEntries:
    PUSH HL
    CALL TestNotOpen
    POP HL
    RET NC
.endproc

;; Has a routine change the entries with a name, and writes the directory.
;; In: BC = the <FileBlock> with the name, HL = the routine, IX = the <DriveBlock>
;; Out: carry = set if it worked; or else A = the error
;; Errors: <DosError::NO_FILE> if there was none, or the routine's
.proc ChangeNotOpen
    XOR A
    LD [EntryWasChanged],A
    CALL ScanDirectory
    RET NC
    LD A,[EntryWasChanged]
    OR A
    LD A,DosError::NO_FILE
    CALL NZ,WriteDriveSectors
    RET
.endproc

;; Changes the attributes of an entry with the name, for <ScanDirectory>.
;; In: BC = the <FileBlock>, HL = the entry, DE = its number, IX = the <DriveBlock>
;; Out: carry = set and zero = clear to go on; or else carry = clear and A = the error
.proc ChangeEntryAttributes
    CALL IsSameFileOrPassword
    RET NZ
    PUSH BC
    LD A,[SetAttributeBits]
    LD C,$FF
    PUSH HL
    CALL ChangeBits
    POP HL
    LD A,[ClearedAttributes]
    INC C                               ; C = 0
    CALL ChangeBits
    POP BC
    JR RenameEntry::Write
.endproc

;; Sets or clears the top bits of an entry's name. C stays as it is.
;; In: A = the attributes, HL = the entry, C = $FF to set them, or 0 to clear them
;; Keeps: DE, IX
.proc ChangeBits
    RLA                                 ; bit 7 isn't one
    LD B,4
    INC HL
    CALL NextLetter
    INC HL
    INC HL
    INC HL
    INC HL
    LD B,3
    NextLetter:
    RLA
    JR NC,Skip
    RES 7,[HL]
    INC C                               ; zero = set for C = 0
    DEC C
    JR Z,Skip
    SET 7,[HL]
    Skip:
    INC HL
    DJNZ NextLetter
    RET
.endproc

;; Changes the name of an entry with the old one to that in <NameBlock>, for <ScanDirectory>.
;; In: BC = the old name's <FileBlock>, HL = the entry, DE = its number, IX = the <DriveBlock>
;; Out: carry = set and zero = clear to go on; or else carry = clear and A = the error
.proc RenameEntry
    CALL IsSameFileOrPassword
    RET NZ
    CALL TestReadOnly
    RET NC
    PUSH DE
    EX DE,HL
    LD HL,NameBlock
    LD A,[DE]
    AND PASSWORD_BIT
    OR [HL]
    LD [DE],A
    INC DE
    INC HL
    PUSH BC
    LD BC,NAME_SIZE
    LDIR
    POP BC
    POP DE
    Write:
    CALL StoreEntry
    RET NC
    SBC A,A                             ; $FF: carry = set, zero = clear
    LD [EntryWasChanged],A
    RET
.endproc
