; retrocore: style=strict

;; MSX-DOS's file allocation table, its directories, and the functions that open, close, make, rename and delete files
;; ($41F4-$46A3).
;;
;; MSX-DOS 1 is Tim Paterson's MS-DOS 1 for the Z80. A disk has a file allocation table (FAT), most often twice, with 12
;; bits for each cluster: 0 for a free one, the next cluster of a file, or <CLUSTER_END> and more for a file's last.
;; Each drive's FAT stays in memory, after a byte that says how it is (<FAT_UNKNOWN>, <FAT_CLEAN> or <FAT_CHANGED>). The
;; directory is a fixed number of <DirectoryEntry> entries.
;;
;; Programs name a file with a <ControlBlock>, whose address is in DE. The functions return A = 0 if all went well and
;; $FF if not. In all these routines IX is the drive's <DriveTable>.

;; Reads a cluster's entry in the FAT.
;; In: HL = the cluster, IX = the <DriveTable>
;; Out: HL = the entry, zero = set for a free cluster
;; Keeps: BC, IX, IY
.proc ReadFatEntry
    LD E,[IX+DriveTable::FAT]
    LD D,[IX+DriveTable::FAT+1]
    ;; Reads an entry of 12 bits from the table at DE.
    FromTable:
    CALL HookReadFat

    ; An entry is a byte and a half: go to its first byte, with carry set for an odd one.
    PUSH DE
    LD E,L
    LD D,H
    SRL H
    RR L
    RRA
    ADD HL,DE
    POP DE
    ADD HL,DE
    RLA

    ; The even one has the low 12 bits of its two bytes, the odd one the high 12.
    LD A,[HL]
    INC HL
    LD H,[HL]
    JR NC,KeepTwelveBits
    SRL H
    RRA
    SRL H
    RRA
    SRL H
    RRA
    SRL H
    RRA
    KeepTwelveBits:
    LD L,A
    LD A,H
    AND $0F
    SetFlags:
    LD H,A
    OR L
    RET
.endproc

;; Writes a cluster's entry in the FAT.
;; In: HL = the cluster, BC = the entry, DE = the FAT
;; Keeps: DE, IX, IY
.proc WriteFatEntry
    PUSH DE
    LD E,L
    LD D,H
    SRL H
    RR L
    RRA
    ADD HL,DE
    POP DE
    ADD HL,DE
    RLA
    JR NC,Even
    SLA C
    RL B
    SLA C
    RL B
    SLA C
    RL B
    SLA C
    RL B
    LD A,[HL]
    AND $0F
    OR C
    LD [HL],A
    INC HL
    LD [HL],B
    RET
    Even:
    LD [HL],C
    INC HL
    LD A,[HL]
    AND $F0
    OR B
    LD [HL],A
    RET
.endproc

;; Compares a directory entry's start with <SearchName>.
;; In: HL = the entry, B = the number of characters
;; Out: zero = set if they are the same, HL = the character after the last one compared
;; Keeps: C, IX, IY
.proc CompareName
    LD DE,SearchName
    ;; Compares B characters at DE with those at HL.
    NextCharacter:
    LD A,[DE]
    CP [HL]
    INC HL
    INC DE
    RET NZ
    DJNZ NextCharacter
    RET
.endproc

;; Checks if <SearchName> is a device: `PRN`, `LST`, `NUL`, `AUX` or `CON`. The extension doesn't matter.
;;
;; A device gets a directory entry of its own with the current date. The attributes there are its code, from
;; <DEVICE_PRN> to <DEVICE_CON>, and with their bit 7 set they tell it from a file.
;; Out: carry = set for a file. For a device zero = clear, and HL and IY = <DeviceEntry>
.proc FindDevice
    CALL HookFindDevice
    LD HL,DeviceNames
    LD C,5
    NextDevice:
    LD B,4
    CALL CompareName
    JR NZ,SkipName
    LD B,4
    NextBlank:
    LD A,[DE]
    INC DE
    CP $20
    JR NZ,NotDevice
    DJNZ NextBlank

    ; The code is minus the number of names left to try.
    LD A,C
    NEG
    LD [$F216],A
    LD HL,SearchName
    LD DE,DeviceEntry
    LD BC,4
    LDIR
    CALL PackDate
    LD [$F223],BC
    LD [$F221],DE
    LD HL,DeviceEntry
    PUSH HL
    POP IY
    OR 1
    RET
    SkipName:
    DEC B
    LD A,L
    ADD A,B
    LD L,A
    LD A,H
    ADC A,0
    LD H,A
    DEC C
    JR NZ,NextDevice
    NotDevice:
    SCF
    RET
.endproc

;; Finds a control block's file, and clears the low byte of its record size, for records of 128 bytes. It gives what
;; <FindByBlock> gives.
;; In: DE = the control block
;; Keeps: DE
.proc FindFile
    PUSH DE
    LD HL,$000E
    ADD HL,DE
    LD [HL],0
    CALL FindByBlock
    POP DE
    RET
.endproc

;; Finds a control block's file in the directory.
;; In: DE = the control block
;; Out: carry = set if there is none, or the drive is wrong. Otherwise HL and IY = the directory entry, and either
;;   zero = clear for a device, or IX = the <DriveTable>
.proc FindByBlock
    CALL ParseControlBlock
    RET C
    ;; Finds <SearchName>, on the drive <Drive>.
    FindName:
    CALL FindDevice
    RET NC
    CALL StartSearch
.endproc

;; Finds the next directory entry that <SearchName> matches, after <EntryNumber>.
;;
;; A question mark matches any character. Entries for hidden and system files, folders and the disk's name are passed
;; over unless <SearchKind> has bit 7 set. The first free entry met goes to <FreeEntry>.
;; Out: carry = set if there is none, or a sector wasn't read. Otherwise HL and IY = the entry, and zero = set but for a
;;   special entry that <FindSpecial> let through
.proc FindNextEntry
    CALL HookFindEntry
    CALL ReadNextEntry
    RET C
    CheckEntry:
    LD A,[HL]
    OR A
    JR Z,Free
    CP ENTRY_DELETED
    JR Z,Free
    PUSH HL
    LD B,$0B
    LD DE,SearchName
    NextCharacter:
    CALL CompareName::NextCharacter
    JR Z,Matches
    CP '?'
    JR NZ,Different
    DJNZ NextCharacter
    Matches:
    POP HL
    PUSH HL
    POP IY
    LD A,[SearchKind]
    XOR $80
    BIT 7,A
    RET Z
    LD A,[IY+DirectoryEntry::ATTRIBUTES]
    AND ATTRIBUTES_SPECIAL
    RET Z
    LD A,[FindSpecial]
    OR A
    RET NZ
    JR TryNext
    Different:
    POP HL
    TryNext:
    CALL NextDirectoryEntry
    JR NC,CheckEntry
    RET
    Free:
    LD A,[FreeEntry]
    INC A
    JR NZ,CheckEnd
    LD A,[EntryNumber]
    LD [FreeEntry],A

    ; A 0 marks an entry that was never used, and none after it is.
    CheckEnd:
    LD A,[HL]
    OR A
    JR NZ,TryNext
    SCF
    RET
.endproc

;; Reads the directory entry after <EntryNumber>.
;; Out: carry = set after the last one, or if its sector wasn't read, HL = the entry, C = the directory's sector
;; Keeps: IX, IY
.proc ReadNextEntry
    LD A,[EntryNumber]
    INC A
    CP [IX+DriveTable::ENTRY_COUNT]
    JR NC,NextDirectoryEntry::AtEnd
.endproc

;; Reads a directory entry's sector, if it isn't in the <DirectoryBuffer>.
;; In: A = the entry's number, which goes to <EntryNumber>
;; Out: HL = the entry, C = the sector within the directory
;; Keeps: IX, IY
.proc ReadDirectoryEntry
    CALL HookReadEntry
    LD [EntryNumber],A
    LD C,A
    AND [IX+DriveTable::ENTRY_MASK]
    LD L,A
    LD H,0
    ADD HL,HL                           ; 32 bytes each
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    LD DE,[DirectoryBuffer]
    ADD HL,DE
    LD B,[IX+DriveTable::ENTRY_SHIFT]
    NextShift:
    SRL C
    DJNZ NextShift
    LD A,[DirectorySector]
    CP C
    JR NZ,ReadSector
    LD A,[DirectoryDrive]
    CP [IX+DriveTable::DRIVE]
    RET Z
    ReadSector:
    PUSH HL
    CALL ReadDirectorySector
    POP HL
    RET
.endproc

;; Goes to the next directory entry.
;; In: HL = the entry, C = its sector within the directory
;; Out: carry = set after the last one, or if its sector wasn't read, HL = the next entry, C = its sector
;; Keeps: IX, IY
.proc NextDirectoryEntry
    CALL HookNextEntry
    LD A,[EntryNumber]
    INC A
    CP [IX+DriveTable::ENTRY_COUNT]
    JR NC,AtEnd
    LD [EntryNumber],A
    LD DE,$0020
    ADD HL,DE
    AND [IX+DriveTable::ENTRY_MASK]
    RET NZ
    INC C
    CALL ReadDirectorySector
    LD HL,[DirectoryBuffer]
    RET
    AtEnd:
    CALL WriteChangedDirectory
    SCF
    RET
.endproc

;; Function $13: deletes the files that a name matches.
;; In: DE = the control block
;; Out: A = 0, or $FF if there was none
.proc DeleteFiles
    CALL ParseControlBlock
    CALL NC,FindByBlock::FindName
    LD A,$FF
    RET C
    RET NZ
    DeleteNext:
    LD A,ENTRY_DELETED
    LD [DirectoryChanged],A
    LD [HL],A

    ; Free its clusters, if it has any.
    LD L,[IY+DirectoryEntry::FIRST_CLUSTER]
    LD H,[IY+DirectoryEntry::FIRST_CLUSTER+1]
    LD A,H
    OR L
    CALL NZ,FreeClusters
    CALL FindNextEntry
    JR NC,DeleteNext
    CALL RenameFiles::Done
    JP WriteChangedFats::WriteFats
.endproc

;; Function $17: renames the files that a name matches.
;;
;; A question mark in the new name leaves that character as it was.
;; In: DE = the control block, with the new name 17 bytes after its start
;; Out: A = 0, or $FF if there was none or a new name is there already
.proc RenameFiles
    CALL ParseControlBlock
    JR C,Fail
    LD DE,5

    ; Take the new name, find the first file, and keep the old name for the search for others.
    ADD HL,DE
    LD DE,NewName
    CALL PutFileNameJump
    CALL NC,FindByBlock::FindName
    JR C,Fail
    JR NZ,Fail
    LD HL,SearchName
    LD DE,OldName
    LD BC,$000C
    LDIR

    ; Put together its new name.
    RenameNext:
    LD HL,NewName
    LD DE,SearchName
    LD B,$0B
    NextCharacter:
    LD A,[HL]
    CP '?'
    JR NZ,PutCharacter
    LD A,[IY+DirectoryEntry::NAME]
    PutCharacter:
    LD [DE],A
    INC HL
    INC DE
    INC IY
    DJNZ NextCharacter
    LD A,SEARCH_ALL
    LD [DE],A

    ; Look for it among the devices and all files.
    CALL FindDevice
    JR NC,WriteAndFail
    LD A,[EntryNumber]
    PUSH AF
    LD A,$FF
    LD [EntryNumber],A
    CALL FindNextEntry
    POP BC
    JR NC,WriteAndFail

    ; It is new: change the entry.
    LD A,B
    CALL ReadDirectoryEntry
    EX DE,HL
    LD HL,SearchName
    LD BC,$000B
    LDIR
    LD A,$FF
    LD [DirectoryChanged],A
    LD HL,OldName
    LD DE,SearchName
    LD BC,$000C
    LDIR
    CALL FindNextEntry
    JR NC,RenameNext
    Done:
    CALL WriteChangedDirectory
    XOR A
    RET
    WriteAndFail:
    CALL WriteChangedDirectory
    Fail:
    LD A,$FF
    RET
.endproc

;; Takes the drive and the name from a control block, to <Drive>, <SearchKind> and <SearchName>.
;; In: DE = the control block
;; Out: carry = set for a wrong drive or name, or else HL = the control block's byte after the name
.proc ParseControlBlock
    CALL HookParseBlock
    XOR A
    LD [FindSpecial],A
    EX DE,HL
    LD A,[HL]
    INC HL
    LD [SearchKind],A
    AND $0F
    CALL ChooseDrive
    RET C
    LD DE,SearchName
    JP PutFileNameJump
.endproc

;; Makes a drive the one at hand.
;; In: A = 0 for the current drive, or the drive from 1
;; Out: carry = set if there is no such drive, or else A = the drive from 0, also in <Drive>
;; Keeps: B, DE, HL, IX, IY
.proc ChooseDrive
    LD C,A
    LD A,[DriveCount]
    CP C
    RET C
    LD A,C
    DEC A
    JP P,SetDrive
    LD A,[CurrentDrive]
    SetDrive:
    LD [Drive],A
    RET
.endproc

;; Counts a file's records of 128 bytes, as extents of 128 records.
;; In: IY = the directory entry
;; Out: B = the number of full extents, C = the records after them: 0 to 127. Both are at their largest for a file over
;;   4 MB
.proc CountRecords
    LD A,[IY+DirectoryEntry::SIZE+3]
    OR A
    JR NZ,TooLarge

    ; Divide the size by 128, and round it up.
    LD A,[IY+DirectoryEntry::SIZE]
    LD C,[IY+DirectoryEntry::SIZE+1]
    LD B,[IY+DirectoryEntry::SIZE+2]
    ADD A,A
    RL C
    RL B
    JR C,TooLarge
    OR A
    JR Z,SplitExtents
    INC BC
    LD A,B
    OR C
    JR Z,TooLarge
    SplitExtents:
    LD A,C
    RES 7,C
    ADD A,A
    RL B
    RET NC
    TooLarge:
    LD BC,$FF7F
    RET
.endproc

;; Function $0F: opens a file.
;; In: DE = the control block
;; Out: A = 0, or $FF if there is no such file, or it lacks the extent the control block asks for
.proc OpenFile
    CALL FindFile
    JR C,RenameFiles::Fail
    CALL CountRecords
    LD A,[SearchExtent]
    INC B
    CP B
    JR NC,RenameFiles::Fail
    ;; Fills in the control block at DE from the directory entry at HL and IY, and returns A = 0.
    FillControlBlock:
    CALL HookFillBlock

    ; The records in the extent: 128, but in the last one, and none after it.
    EX DE,HL
    LD BC,$000F
    ADD HL,BC
    CALL CountRecords
    LD A,[SearchExtent]
    CP B
    JR Z,PutRecords
    LD C,RECORDS_PER_EXTENT
    JR C,PutRecords
    LD C,0
    PutRecords:
    LD [HL],C
    INC HL
    EX DE,HL

    ; The size, the date and the time.
    LD BC,$001C
    ADD HL,BC
    LD C,4
    LDIR
    LD BC,$FFF8
    ADD HL,BC
    LDI
    LDI
    LD C,$FC
    ADD HL,BC
    LDI
    LDI

    ; The device or the drive, the entry's number, and the first cluster, which is the last one used too.
    LD A,[IY+DirectoryEntry::ATTRIBUTES]
    BIT 7,A
    JR NZ,PutDevice
    LD A,[IX+DriveTable::DRIVE]
    OR CONTROL_CLEAN
    PutDevice:
    LD [DE],A
    INC DE
    LD A,[EntryNumber]
    LD [DE],A
    INC DE
    LD A,[IY+DirectoryEntry::FIRST_CLUSTER]
    LD [DE],A
    INC DE
    INC DE
    LD [DE],A
    DEC DE
    LD A,[IY+DirectoryEntry::FIRST_CLUSTER+1]
    LD [DE],A
    INC DE
    INC DE
    LD [DE],A
    INC DE
    XOR A
    LD [DE],A
    INC DE
    LD [DE],A
    RET
.endproc

;; Reports an error from the check for a new disk, and checks again.
.proc DiskNotReady
    LD C,A
    LD A,[Drive]
    CALL DiskError::CallRoutine
    JR StartSearch::CheckDisk
.endproc

;; Starts a search in the directory at its first entry, after a check for a new disk.
;; Out: IX = the <DriveTable>
.proc StartSearch
    LD A,$FF
    LD [EntryNumber],A
    LD [FreeEntry],A
    ;; Checks if the drive has another disk now, and if so reads the FAT.
    CheckDisk:
    CALL HookCheckDisk
    CALL FindDriveTable
    LD A,[Drive]
    LD C,[IX+DriveTable::MEDIA]
    LD B,0
    OR A
    CALL CallCheckChange
    JR C,DiskNotReady
    CALL SetDriveTable

    ; Read the FAT if the disk was changed, or none is in memory. Don't if it is the same, or if the FAT in memory has
    ; changes that the disk lacks.
    LD L,[IX+DriveTable::FAT]
    LD H,[IX+DriveTable::FAT+1]
    DEC HL
    LD A,B
    OR [HL]
    LD A,[Drive]
    LD HL,[BufferDrive]                 ; L = <BufferDrive>, H = <BufferChanged>
    JP M,ForgetBuffer

    ; Nobody knows. With changes in the buffer for this drive, it must be the same.
    RET NZ
    CP L
    JR NZ,ReadFat
    DEC H
    RET Z
    ForgetBuffer:
    SUB L
    JR NZ,ReadFat
    LD L,A                              ; no drive, no changes
    LD H,A
    .if DRIVER = DRIVER_FSCF351
    LD [BufferSector],HL
    .endif
    DEC L
    LD [BufferDrive],HL
    ReadFat:
    LD A,$FF
    LD [DirectoryDrive],A

    ; Read the first copy of the FAT that can be read.
    CALL GetFatParameters
    DEC HL
    LD [HL],0
    INC HL
    NextCopy:
    PUSH AF
    CALL TryRead
    JR C,SetDriveTable::CopyFailed
    POP AF

    ; Work out the drive's table from the FAT's first byte.
    MakeTable:
    LD B,[HL]
    LD A,[Drive]
    LD C,[IX+DriveTable::MEDIA]
    PUSH IX
    POP HL
    CALL CallMakeTable
.endproc

;; Puts the address of a drive's table in <DriveTables>.
;; In: HL = the table
;; Out: IX = the table
.proc SetDriveTable
    PUSH HL
    POP IX
    EX DE,HL
    CALL FindTablePointer
    LD [HL],E
    INC HL
    LD [HL],D
    RET
    CopyFailed:
    LD A,E
    ADD A,C
    LD E,A
    JR NC,CountCopy
    INC D
    CountCopy:
    POP AF
    .if DRIVER != DRIVER_FSCF351
    LD B,C                              ; for <TryRead>: the sectors to read
    .endif
    DEC A
    JR NZ,StartSearch::NextCopy

    ; None can be read: tell the user, and go on with what there is.
    CALL GetFatParameters
    PUSH HL
    CALL ReadDiskSectors
    POP HL
    JR StartSearch::MakeTable
.endproc

;; Finds the table of the drive at hand.
;; Out: IX = the <DriveTable>, HL = the same
;; Keeps: BC, IY
.proc FindDriveTable
    CALL HookFindDrive
    CALL FindTablePointer
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    PUSH HL
    POP IX
    RET
.endproc

;; Finds the entry of <DriveTables> for the drive at hand.
;; Out: HL = its address
;; Keeps: BC, DE, IX, IY
.proc FindTablePointer
    LD A,[Drive]
    LD HL,DriveTables
    ADD A,A
    ADD A,L
    LD L,A
    RET NC
    INC H
    RET
    .if DRIVER != DRIVER_FSCF351
    .res 2, $00
    .endif
.endproc

;; Function $10: closes a file, and brings its directory entry up to date if it was written to.
;; In: DE = the control block
;; Out: A = 0, or $FF for a wrong drive or name, if the disk isn't the one with the file, or if the FAT in memory was
;;   forgotten
.proc CloseFile
    PUSH DE
    POP IY
    CALL ParseControlBlock
    LD A,$FF
    RET C
    LD A,[IY+ControlBlock::DEVICE]
    AND CONTROL_DEVICE | CONTROL_CLEAN
    LD A,0                              ; nothing to do for a device, or a file not written to
    RET NZ

    ; Write what the buffer has.
    LD A,[Drive]
    LD HL,[BufferDrive]
    CP L
    CALL Z,WriteChangedBuffer
    CALL FindDriveTable

    ; Is the file still at its place in the directory?
    LD A,[IY+ControlBlock::ENTRY]
    CALL ReadDirectoryEntry
    LD B,11
    CALL CompareName
    JR NZ,WriteChangedFats::WrongDisk

    ; Copy the time, the date, the first cluster and the size.
    PUSH IY
    POP DE
    LD C,$0B
    ADD HL,BC
    EX DE,HL
    LD C,$16
    ADD HL,BC
    LDI
    LDI
    LD BC,$FFFC
    ADD HL,BC
    LDI
    LDI
    LD BC,4
    ADD HL,BC
    LDI
    LDI
    LD BC,$FFF4
    ADD HL,BC
    LD BC,4
    LDIR
    CALL WriteChangedDirectory::WriteDirectory
.endproc

;; Writes the FAT to the disk, all copies, if it has changes.
;; In: IX = the <DriveTable>
;; Out: A = <FAT_CLEAN>, or <FAT_UNKNOWN> as it was
.proc WriteChangedFats
    LD L,[IX+DriveTable::FAT]
    LD H,[IX+DriveTable::FAT+1]
    DEC HL
    LD A,[HL]
    CP FAT_CHANGED
    RET NZ
    ;; Writes it in any case.
    WriteFats:
    CALL HookWriteFats
    CALL GetFatParameters
    DEC HL
    LD [HL],FAT_CLEAN
    INC HL
    NextCopy:
    PUSH AF
    PUSH DE
    PUSH BC
    PUSH HL
    CALL WriteDiskSectors
    POP HL
    POP BC
    POP DE
    LD A,E
    ADD A,B
    LD E,A
    JR NC,CountCopy
    INC D
    CountCopy:
    POP AF
    DEC A
    JR NZ,NextCopy
    RET

    ; Another disk: forget the FAT's changes.
    WrongDisk:
    LD L,[IX+DriveTable::FAT]
    LD H,[IX+DriveTable::FAT+1]
    DEC HL
    LD [HL],FAT_CLEAN
    LD A,$FF
    RET
.endproc

;; Gives what a transfer of the FAT needs.
;; In: IX = the <DriveTable>
;; Out: HL = the FAT in memory, DE = its first sector, B = its number of sectors, A = the number of copies
.proc GetFatParameters
    LD A,[IX+DriveTable::FAT_COUNT]
    LD L,[IX+DriveTable::FAT]
    LD H,[IX+DriveTable::FAT+1]
    LD B,[IX+DriveTable::FAT_SECTORS]
    LD E,[IX+DriveTable::FIRST_FAT]
    LD D,[IX+DriveTable::FIRST_FAT+1]
    RET
.endproc

;; Gives what a transfer of a directory's sector needs.
;; In: A = the sector within the directory, IX = the <DriveTable>
;; Out: HL = <DirectoryBuffer>, DE = the sector, B = 1
;; Keeps: C
.proc DirectorySectorPlace
    ADD A,[IX+DriveTable::FIRST_DIRECTORY]
    LD E,A
    LD D,[IX+DriveTable::FIRST_DIRECTORY+1]
    JR NC,GetBuffer
    INC D
    GetBuffer:
    LD HL,[DirectoryBuffer]
    LD B,1
    RET
.endproc

;; Function $16: makes a file, or empties the one with that name.
;; In: DE = the control block
;; Out: A = 0, or $FF if the name is wrong or the directory full
.proc CreateFile
    PUSH DE
    CALL ParseControlBlock
    JR C,Fail

    ; Clear the low byte of the record size, for records of 128 bytes, and see that the name has no question mark.
    INC HL
    INC HL
    LD [HL],0
    LD HL,SearchName
    LD A,'?'
    LD BC,$000B
    CPIR
    JR Z,Fail

    ; Is it there already? If not, take the first free entry.
    CALL FindByBlock::FindName
    JR NC,IsThere
    LD A,[FreeEntry]
    CP $FF
    JR Z,Fail
    CALL ReadDirectoryEntry
    PUSH HL
    POP IY
    JR FillEntry
    IsSpecial:
    BIT 7,[IY+DirectoryEntry::ATTRIBUTES] ; a device?
    JR NZ,OpenIt
    Fail:
    POP DE
    LD A,$FF
    RET

    ; It is. Free its clusters, but for an extent after the first, which only opens it.
    IsThere:
    JR NZ,IsSpecial
    LD A,[SearchExtent]
    OR A
    JR NZ,OpenIt
    LD L,[IY+DirectoryEntry::FIRST_CLUSTER]
    LD H,[IY+DirectoryEntry::FIRST_CLUSTER+1]
    LD A,H
    OR L
    JR Z,FillEntry
    CALL FreeClusters
    WriteFat:
    CALL WriteChangedFats::WriteFats

    ; Make its entry: the name, no attributes, or those of a hidden system file if bit 7 is set before the name, the
    ; date and the time.
    FillEntry:
    PUSH IY
    POP DE
    LD HL,SearchName
    LD BC,$000B
    LDIR
    LD A,[HL]
    RLA
    LD A,0
    JR NC,PutAttributes
    LD A,ATTRIBUTE_HIDDEN | ATTRIBUTE_SYSTEM
    PutAttributes:
    LD [DE],A
    INC DE
    EX DE,HL
    LD B,$0A
    XOR A
    ClearNext:
    LD [HL],A
    INC HL
    DJNZ ClearNext
    PUSH HL
    CALL PackDate
    POP HL
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    LD [HL],C
    INC HL
    LD [HL],B
    INC HL
    XOR A
    LD B,6                              ; no cluster, no size
    ClearSize:
    LD [HL],A
    INC HL
    DJNZ ClearSize
    CALL WriteChangedDirectory::WriteDirectory
    OpenIt:
    PUSH IY
    POP HL
    POP DE
    JP OpenFile::FillControlBlock
.endproc
