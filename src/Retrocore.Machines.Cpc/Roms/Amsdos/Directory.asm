; retrocore: style=strict

;; The directory: scans of its entries, the blocks that they use, and the records of files on the disk.
;;
;; While <Area::IS_KNOWN> is 0 AMSDOS doesn't know which blocks are free. The first scan that goes over all entries
;; notes the blocks of all of them, so a routine that calls <Directory::SetKnown> must first have gone to the
;; last entry.

.scope Directory

;; Ends with a message if there is a file with a name.
;; In: BC = the name
;; Out: carry = clear if there is none
.proc NeedNoFile
    CALL StartScan
    CALL NextMatch
    JR NC,SetKnown
    LD A,Message::EXISTS
    JP Tapes::Fail
.endproc

;; Looks for a file, and copies its first directory entry to the input's <OpenFile>.
;; In: BC = the name
;; Out: carry = set if there is one
;; Changes: A, F, DE, HL
;; Keeps: BC
.proc FindFile
    CALL StartScan
    CALL NextMatch
    JR NC,SetKnown
    PUSH HL
    LD HL,Area::INPUT_FILE+OpenFile::ENTRY
    CALL Messages::AddHlToArea
    EX DE,HL
    CALL Names::CopyEntry
    POP HL
    LD A,[IY+Area::IS_KNOWN]
    OR A
    SCF
    RET NZ
    Next:
    CALL NextEntry                      ; the other entries, for their blocks
    JR C,Next
    SCF
    ; Falls into SetKnown.
.endproc

;; Notes that the free blocks are known, at the end of a scan.
;; Keeps: A, F, BC, DE, HL
.proc SetKnown
    LD [IY+Area::IS_KNOWN],$FF
    RET
.endproc

;; Deletes the files with a name.
;; In: BC = the name
;; Out: carry = clear
.proc DeleteFiles
    CALL StartScan
    Next:
    CALL NextMatch
    JR NC,SetKnown
    CALL Records::DeleteEntry
    JR Next
.endproc

;; Begins a scan of the directory. If the disk may be a new one, all blocks are free but the directory's, and the scan
;; will find out the others.
;; Out: HL = the number before the first one
;; Keeps: BC
.proc StartScan
    PUSH BC
    CALL Disk::GoHome
    POP BC
    LD HL,-1 & $FFFF
    LD A,[IY+Area::IS_KNOWN]
    OR A
    RET NZ
    PUSH HL
    CALL FreeBlocks
    POP HL
    JP SetEntryCount
.endproc

;; Goes to the next directory entry with a name.
;; In: BC = the name; HL = the number of the last entry
;; Out: carry = set if there is one; HL = its number; DE = the entry
;; Keeps: BC
.proc NextMatch
    CALL NextEntry
    RET NC
    CALL IsMatch
    JR NC,NextMatch
    RET
.endproc

;; Goes to the next directory entry. In the first scan of a disk it notes the entry's blocks.
;; In: HL = the number of the last entry
;; Out: carry = set if there is one; HL = its number; DE = the entry, which may be a free one
;; Keeps: BC
.proc NextEntry
    INC HL
    LD A,[IY+Area::IS_KNOWN]
    OR A
    JR NZ,Known
    CALL ReadEntry
    RET NC
    LD A,[DE]
    CP FREE_ENTRY
    SCF
    RET Z
    CALL SetEntryCount
    LD A,$FF                            ; its blocks are used
    JP MarkBlocks
    Known:
    CALL IsBelowCount
    RET NC
    JP ReadEntry
.endproc

;; Gets the number of a file's next record.
;; In: DE = the <OpenFile>
;; Out: HL = the low 16 bits of the number
.proc GetPosition
    LD HL,OpenFile::RECORD
    ADD HL,DE
    JP Names::GetWord
.endproc

;; Tells if the directory entry in an <OpenFile> is the one for the next record.
;; In: DE = the <OpenFile>
;; Out: carry = set if it is. If not: zero = set and C, B = the low and the high byte of the extent that is needed; or
;;   zero = clear if the record's number is too large
;; Keeps: DE
.proc HasExtent
    LD HL,OpenFile::RECORD+2
    ADD HL,DE
    LD A,[HL]
    OR A
    RET NZ
    CALL GetPosition
    LD A,H
    RRA
    RRA
    RRA
    RRA
    AND $0F                             ; 4096 records are 32 extents
    LD B,A
    ADD HL,HL
    LD A,H
    AND $1F
    LD C,A
    PUSH BC
    LD HL,OpenFile::ENTRY+DirectoryEntry::EXTENT_HIGH
    ADD HL,DE
    LD A,[HL]
    XOR B
    JR NZ,Done
    LD A,Parameters::EXTENT_MASK
    CALL GetParameterByte
    CPL
    LD B,A
    DEC HL
    DEC HL
    LD A,[HL]
    XOR C
    AND B
    JR NZ,Done
    SCF
    Done:
    POP BC
    SBC A,A                             ; the carry stays
    RET
.endproc

;; Makes the directory entry in an <OpenFile> an empty one for another extent.
;; In: DE = the <OpenFile>; C, B = the low and the high byte of the extent
;; Keeps: DE
.proc SetExtent
    LD HL,OpenFile::ENTRY+DirectoryEntry::EXTENT
    ADD HL,DE
    LD [HL],C
    INC HL
    INC HL
    LD [HL],B
    INC HL
    EX DE,HL
    LD BC,ENTRY_SIZE-DirectoryEntry::RECORDS ; the records and the blocks
    CALL Messages::Clear
    EX DE,HL
    RET
.endproc

;; Tells if the directory entry in an <OpenFile> has the next record.
;; In: DE = the <OpenFile>
;; Out: carry = set if it has
;; Keeps: DE
.proc HasRecord
    PUSH DE
    CALL GetPosition
    LD A,H
    AND $0F                             ; the record in 32 extents
    LD H,A
    PUSH HL
    LD HL,OpenFile::ENTRY+DirectoryEntry::RECORDS
    ADD HL,DE
    LD C,[HL]
    LD B,0
    DEC HL
    DEC HL
    DEC HL                              ; <DirectoryEntry::EXTENT>
    LD H,[HL]                           ; HL = 256 times the extent
    LD L,B
    LD A,1
    CALL Names::ShiftRight
    ADD HL,BC
    POP DE                              ; DE = the record
    INC DE
    CALL Names::Compare
    CCF
    POP DE
    RET
.endproc

;; Gives the disk's record for a file's next one.
;; In: DE = the <OpenFile> with the right extent
;; Out: carry = set and HL = the record, counted from the first after the reserved tracks; or carry = clear and HL = the
;;   place in the entry for the number of the block, which is missing
;; Keeps: DE
.proc GetDiskRecord
    CALL GetPosition
    LD A,Parameters::BLOCK_MASK
    CALL GetParameterByte
    AND L
    LD C,A                              ; C = the record in the block
    LD A,Parameters::BLOCK_SHIFT
    CALL GetParameterByte
    CALL Names::ShiftRight
    LD A,Parameters::LAST_BLOCK+1
    CALL GetParameterByte
    LD B,A
    OR A                                ; blocks up to 255 have one byte in the entry, others two
    LD A,L
    LD HL,OpenFile::ENTRY+DirectoryEntry::BLOCKS
    ADD HL,DE
    JR Z,OneByte
    AND 7
    ADD A,A
    ADD A,L
    LD L,A
    ADC A,H
    SUB L
    LD H,A
    PUSH HL
    CALL Names::GetWord
    JR Test
    OneByte:
    AND $0F
    ADD A,L
    LD L,A
    ADC A,H
    SUB L
    LD H,A
    PUSH HL
    LD L,[HL]
    LD H,0
    Test:
    LD A,H
    OR L
    JR Z,Missing
    POP AF
    LD A,Parameters::BLOCK_SHIFT
    CALL GetParameterByte
    Next:
    ADD HL,HL
    DEC A
    JR NZ,Next
    LD A,C
    OR L
    LD L,A
    SCF
    RET
    Missing:
    POP HL
    RET
.endproc

;; Counts another record in the directory entry of an <OpenFile>.
;; In: DE = the <OpenFile>
;; Keeps: DE
.proc CountRecord
    LD HL,OpenFile::ENTRY+DirectoryEntry::RECORDS
    ADD HL,DE
    LD A,[HL]
    INC [HL]
    OR A
    RET P                               ; less than 128
    LD [HL],1
    DEC HL
    DEC HL
    DEC HL
    INC [HL]                            ; <DirectoryEntry::EXTENT>, for entries with more than one
    RET
.endproc

;; Writes the directory entry of an <OpenFile> into a free place of the directory.
;; In: DE = the <OpenFile>
;; Keeps: DE
.proc AddEntry
    PUSH DE
    PUSH DE
    CALL FindFreeEntry
    EX [SP],HL                          ; HL = the <OpenFile>
    INC HL
    CALL Names::CopyEntry
    POP HL                              ; HL = the entry's number
    CALL WriteEntry
    POP DE
    RET
.endproc

;; Goes to the start of a file.
;; In: DE = the <OpenFile>
;; Out: A = 0
;; Keeps: BC, DE
.proc Rewind
    LD HL,OpenFile::RECORD
    ADD HL,DE
    XOR A
    LD [HL],A
    INC HL
    LD [HL],A
    INC HL
    LD [HL],A
    RET
.endproc

;; Goes to the next record of a file.
;; In: DE = the <OpenFile>
;; Keeps: A, BC, DE
.proc NextRecord
    LD HL,OpenFile::RECORD
    ADD HL,DE
    ; Falls into Increment.
.endproc

;; Adds 1 to a number of 24 bits.
;; In: HL = its address
;; Keeps: A, BC, DE
.proc Increment
    INC [HL]
    RET NZ
    INC HL
    INC [HL]
    RET NZ
    INC HL
    INC [HL]
    RET
.endproc

;; Looks for a directory entry with a name and an extent.
;; In: BC = the name, as in a <DirectoryEntry>
;; Out: carry, HL, DE = as <NextMatch>
.proc FindEntry
    CALL StartScan
    CALL NextMatch
    JR NeedSameDisk
.endproc

;; Looks for a free directory entry, or ends with a message that there is none.
;; Out: HL = its number; DE = the entry
;; Keeps: BC
.proc FindFreeEntry
    LD HL,-1 & $FFFF
    Next:
    INC HL
    CALL ReadEntry
    LD A,Message::DIRECTORY_FULL
    JP NC,Tapes::Fail
    LD A,[DE]
    CP FREE_ENTRY
    JR NZ,Next
    ; Falls into NeedSameDisk.
.endproc

;; Ends if the disk was found to be another one. The user has seen a message.
;; In: Area::IS_KNOWN = 0 if it is another disk
;; Out: A, F = as before if it is the same disk. If not, for the caller of the routine: A = <Message::DISK_CHANGED>, not
;;   made an error's number; carry = clear; zero = set
.proc NeedSameDisk
    PUSH AF
    LD A,[IY+Area::IS_KNOWN]
    OR A
    LD A,Message::DISK_CHANGED
    JP Z,Tapes::FailWith
    POP AF
    RET
.endproc

;; Compares a directory entry with a name. In the name `?` stands for any character, and $FF for any extent. Bit 7 of
;; the characters doesn't count.
;; In: BC = the name; DE = the <DirectoryEntry>
;; Out: carry = set if they match
;; Keeps: BC, DE, HL
.proc IsMatch
    PUSH BC
    PUSH DE
    PUSH HL
    LD H,B
    LD L,C
    LD A,[DE]
    XOR [HL]                            ; the user
    JR NZ,Done
    INC HL
    INC DE
    LD B,NAME_SIZE
    Next:
    LD A,[HL]
    CP '?'
    JR Z,Skip
    LD A,[DE]
    XOR [HL]
    AND $7F
    JR NZ,Done
    Skip:
    INC HL
    INC DE
    DJNZ Next
    LD A,[HL]
    INC A                               ; $FF: any extent
    JR Z,High
    LD A,Parameters::EXTENT_MASK
    CALL GetParameterByte
    CPL
    LD B,A
    LD A,[DE]
    XOR [HL]
    AND B
    JR NZ,Done
    High:
    INC HL                              ; not <DirectoryEntry::RESERVED>
    INC DE
    INC HL
    INC DE
    LD A,[HL]
    INC A                               ; $FF: any
    JR Z,Done
    LD A,[DE]
    XOR [HL]
    Done:
    POP HL
    POP DE
    POP BC
    RET NZ
    SCF
    RET
.endproc

;; Notes that all blocks of the disk are free, but the directory's.
;; Changes: A, F, DE, HL
.proc FreeBlocks
    LD A,Parameters::LAST_BLOCK
    CALL GetParameterWord
    LD A,3
    CALL Names::ShiftRight
    INC HL
    EX DE,HL
    LD A,DriveHeader::ALLOCATION
    CALL GetHeaderWord
    Next:
    LD [HL],0
    INC HL
    DEC DE
    LD A,D
    OR E
    JR NZ,Next
    LD A,Parameters::DIRECTORY_BLOCKS
    CALL GetParameterWord
    EX DE,HL
    LD A,DriveHeader::ALLOCATION
    CALL GetHeaderWord
    LD [HL],E
    INC HL
    LD [HL],D
    RET
.endproc

;; Notes that the blocks of a directory entry are used or free.
;; In: DE = the entry; A = $FF for used, 0 for free
;; Out: carry = set
;; Keeps: BC, DE, HL
.proc MarkBlocks
    PUSH HL
    PUSH DE
    PUSH BC
    LD C,A
    LD HL,DirectoryEntry::BLOCKS
    ADD HL,DE
    LD B,$10
    Next:
    LD E,[HL]
    INC HL
    LD A,Parameters::LAST_BLOCK+1
    CALL GetParameterByte
    OR A
    JR Z,Test
    DEC B                               ; two bytes for a block
    LD A,[HL]
    INC HL
    Test:
    LD D,A
    OR E                                ; no block
    JR Z,Skip
    PUSH HL
    LD A,Parameters::LAST_BLOCK
    CALL GetParameterWord
    LD A,L
    SUB E
    LD A,H
    SBC A,D
    CALL NC,MarkBlock
    POP HL
    Skip:
    DJNZ Next
    POP BC
    POP DE
    POP HL
    SCF
    RET
.endproc

;; Notes that a block is used or free.
;; In: DE = the block; C = $FF for used, 0 for free
;; Keeps: BC, DE
;; Changes: A, F, HL
.proc MarkBlock
    PUSH BC
    PUSH DE
    PUSH DE
    EX DE,HL
    LD A,3
    CALL Names::ShiftRight
    EX DE,HL
    LD A,DriveHeader::ALLOCATION
    CALL GetHeaderWord
    ADD HL,DE
    POP DE
    LD A,E
    AND 7
    LD E,A
    LD A,1
    INC E
    Next:
    RRCA
    DEC E
    JR NZ,Next
    LD B,A                              ; B = the block's bit
    AND C
    LD C,A
    LD A,B
    CPL
    AND [HL]
    OR C
    LD [HL],A
    POP DE
    POP BC
    RET
.endproc

;; Finds a free block, the lowest one, and notes that it is used.
;; Out: carry = set and HL = the block; or carry = clear if there is none
;; Keeps: BC, DE
;; Changes: A, F
.proc TakeBlock
    PUSH BC
    PUSH DE
    LD A,Parameters::LAST_BLOCK
    CALL GetParameterWord
    EX DE,HL
    LD A,DriveHeader::ALLOCATION
    CALL GetHeaderWord
    NextByte:
    LD BC,8<<8|$80
    Next:
    LD A,[HL]
    AND C
    JR Z,Found
    RRCA
    LD C,A
    LD A,D
    OR E
    JR Z,Done
    DEC DE
    DJNZ Next
    INC HL
    JR NextByte
    Found:
    LD A,[HL]
    OR C
    LD [HL],A
    LD A,Parameters::LAST_BLOCK
    CALL GetParameterWord
    OR A
    SBC HL,DE                           ; HL = the block
    SCF
    Done:
    POP DE
    POP BC
    RET
.endproc

;; Gives the free space of the disk.
;; Out: DE = the number of K
;; Keeps: BC, HL
.proc GetFreeSpace
    PUSH BC
    PUSH HL
    LD HL,0
    PUSH HL                             ; the number of free blocks is on the stack
    LD A,Parameters::LAST_BLOCK
    CALL GetParameterWord
    EX DE,HL
    LD A,DriveHeader::ALLOCATION
    CALL GetHeaderWord
    NextByte:
    LD BC,8<<8|$80
    Next:
    LD A,[HL]
    AND C
    JR NZ,Used
    EX [SP],HL
    INC HL
    EX [SP],HL
    Used:
    LD A,C
    RRCA
    LD C,A
    LD A,D
    OR E
    JR Z,Done
    DEC DE
    DJNZ Next
    INC HL
    JR NextByte
    Done:
    POP HL
    CALL BlocksToK
    EX DE,HL
    POP HL
    POP BC
    RET
.endproc

;; Gives the size of a directory entry's blocks.
;; In: DE = the entry
;; Out: HL = the number of K
;; Keeps: BC, DE
.proc GetEntrySize
    PUSH DE
    LD HL,DirectoryEntry::BLOCKS
    ADD HL,DE
    LD DE,16<<8                         ; D = the bytes; E = the blocks
    Next:
    LD A,Parameters::LAST_BLOCK+1
    CALL GetParameterByte
    OR A
    LD A,[HL]
    INC HL
    JR Z,Test
    OR [HL]
    DEC D                               ; two bytes for a block
    INC HL
    Test:
    OR A
    JR Z,Count
    INC E
    Count:
    DEC D
    JR NZ,Next
    EX DE,HL
    POP DE
    ; Falls into BlocksToK.
.endproc

;; Multiplies a number of blocks by their size.
;; In: HL = the blocks
;; Out: HL = the number of K
;; Keeps: BC, DE
.proc BlocksToK
    LD A,Parameters::BLOCK_SHIFT
    CALL GetParameterByte
    DEC A                               ; 8 records are 1K
    DEC A
    Next:
    DEC A
    RET Z
    ADD HL,HL
    JR Next
.endproc

;; Gives a directory entry, and reads its record if the entry is the first in it.
;; In: HL = the entry's number, one more than the last time or in the same record
;; Out: carry = set and DE = the entry; or carry = clear if there is none with this number
;; Keeps: BC, HL
.proc ReadEntry
    PUSH HL
    PUSH BC
    LD A,L
    AND ENTRIES_PER_RECORD-1
    JR NZ,Find
    EX DE,HL
    LD A,Parameters::LAST_ENTRY
    CALL GetParameterWord
    CALL Names::Compare
    CCF
    EX DE,HL
    JR NC,Done
    CALL ReadDirectoryRecord
    XOR A
    Find:
    LD B,A
    LD A,DriveHeader::DIRECTORY
    CALL GetHeaderWord
    LD DE,ENTRY_SIZE
    INC B
    JR Loop
    Next:
    ADD HL,DE
    Loop:
    DJNZ Next
    EX DE,HL
    SCF
    Done:
    POP BC
    POP HL
    RET
.endproc

;; Reads a record of the directory, and compares its checksum. If it is wrong the disk was changed, and the files on it
;; are closed. But for a record after the last entry that is known to be used, the checksum is only noted.
;; In: HL = the number of the first entry in it
;; Changes: A, F, DE, HL
.proc ReadDirectoryRecord
    LD A,2                              ; 4 entries in a record
    CALL Names::ShiftRight
    EX DE,HL
    LD A,DriveHeader::DIRECTORY
    CALL GetHeaderWord
    CALL ReadDiskRecord
    LD A,Parameters::CHECKED_RECORDS
    CALL GetParameterWord
    EX DE,HL
    CALL Names::Compare
    EX DE,HL
    RET NC
    LD A,DriveHeader::CHECKSUMS
    CALL GetHeaderWord
    ADD HL,DE
    CALL AddDirectoryRecord
    CP [HL]
    RET Z
    PUSH AF
    EX DE,HL                            ; HL = the record's number
    ADD HL,HL
    ADD HL,HL
    CALL IsBelowCount                   ; carry = it isn't after the last used entry
    EX DE,HL
    POP DE                              ; D = the checksum
    JP C,Files::CloseChangedDisk
    LD [HL],D
    RET
.endproc

;; Writes the directory's record with an entry to the disk, with its new checksum.
;; In: HL = the entry's number
;; Out: carry = set
;; Keeps: BC, HL
.proc WriteEntry
    PUSH HL
    PUSH BC
    LD A,2                              ; 4 entries in a record
    CALL Names::ShiftRight
    EX DE,HL
    LD A,DriveHeader::DIRECTORY
    CALL GetHeaderWord
    LD C,RecordKind::DIRECTORY
    CALL WriteDiskRecord
    LD A,Parameters::CHECKED_RECORDS
    CALL GetParameterWord
    EX DE,HL
    CALL Names::Compare
    EX DE,HL
    JR NC,Done
    LD A,DriveHeader::CHECKSUMS
    CALL GetHeaderWord
    ADD HL,DE
    CALL AddDirectoryRecord
    LD [HL],A
    Done:
    POP BC
    POP HL
    CALL IsBelowCount
    RET C
    ; Falls into SetEntryCount.
.endproc

;; Notes that an entry is the last one that is used.
;; In: HL = its number
;; Out: carry = set
;; Keeps: BC, DE, HL
.proc SetEntryCount
    PUSH DE
    PUSH HL
    EX DE,HL
    INC DE
    LD A,DriveHeader::ENTRY_COUNT
    CALL GetHeaderAddress
    LD [HL],E
    INC HL
    LD [HL],D
    POP HL
    POP DE
    SCF
    RET
.endproc

;; Tells if an entry isn't after the last one that is used.
;; In: HL = its number
;; Out: carry = set if it isn't
;; Keeps: BC, DE, HL
.proc IsBelowCount
    PUSH DE
    PUSH HL
    LD A,DriveHeader::ENTRY_COUNT
    CALL GetHeaderAddress
    LD E,[HL]
    INC HL
    LD D,[HL]
    POP HL
    CALL Names::Compare
    POP DE
    RET
.endproc

;; Adds up the bytes of the directory's record.
;; Out: A = the low byte of the sum
;; Keeps: BC, DE, HL
.proc AddDirectoryRecord
    PUSH BC
    PUSH HL
    LD B,RECORD_SIZE
    LD A,DriveHeader::DIRECTORY
    CALL GetHeaderWord
    XOR A
    Next:
    ADD A,[HL]
    INC HL
    DJNZ Next
    POP HL
    POP BC
    RET
.endproc

;; Tells if a file is read only.
;; In: DE = its <DirectoryEntry>
;; Out: carry = set if it is
;; Keeps: BC, DE, HL
.proc IsReadOnly
    PUSH HL
    LD HL,DirectoryEntry::TYPE
    JR IsSystemFile::Test
.endproc

;; Tells if a file is a system file, whose name isn't shown.
;; In: DE = its <DirectoryEntry>
;; Out: carry = set if it is
;; Keeps: BC, DE, HL
.proc IsSystemFile
    PUSH HL
    LD HL,DirectoryEntry::TYPE+1
    Test:
    ADD HL,DE
    LD A,[HL]
    ADD A,A
    POP HL
    RET
.endproc

;; Reads a record of the disk, or ends the routine after an error.
;; In: DE = its number, counted from the first after the reserved tracks; HL = where it goes
;; Keeps: BC, DE, HL
.proc ReadDiskRecord
    PUSH BC
    PUSH DE
    PUSH HL
    CALL ChooseRecord
    CALL Disk::ReadRecord
    JR WriteDiskRecord::Test
.endproc

;; Writes a record of the disk, or ends the routine after an error.
;; In: DE = its number, counted from the first after the reserved tracks; HL = the record; C = the <RecordKind>, or 0
;; Out: carry = clear
;; Keeps: BC, DE, HL
.proc WriteDiskRecord
    PUSH BC
    PUSH DE
    PUSH HL
    PUSH BC
    CALL ChooseRecord
    POP BC
    CALL Disk::WriteRecord
    Test:
    OR A
    JP NZ,Tapes::FailShown
    POP HL
    POP DE
    POP BC
    RET
.endproc

;; Chooses the track and the record for <Disk::ReadRecord> and <Disk::WriteRecord>.
;; In: DE = the record, counted from the first after the reserved tracks; HL = its address in memory
;; Changes: A, F, BC, DE, HL
.proc ChooseRecord
    PUSH DE
    LD B,H
    LD C,L
    CALL Disk::SetAddress
    POP DE
    LD A,Parameters::RESERVED_TRACKS
    CALL GetParameterWord
    LD B,H                              ; BC = the track
    LD C,L
    XOR A
    CALL GetParameterWord
    DEC BC
    Next:
    INC BC
    LD A,E
    SUB L
    LD E,A
    LD A,D
    SBC A,H
    LD D,A
    JR NC,Next
    ADD HL,DE                           ; HL = the record in the track
    PUSH HL
    CALL Disk::SetTrack
    POP BC
    XOR A                               ; <DriveHeader::TRANSLATION>
    CALL GetHeaderWord
    EX DE,HL
    CALL Disk::TranslateRecord
    LD C,L
    LD B,H
    JP Disk::SetRecord
.endproc

;; Gives an address in the selected drive's <DriveHeader>.
;; In: A = the place in it
;; Out: HL = the address
;; Keeps: BC, DE
.proc GetHeaderAddress
    ADD A,[IY+Area::HEADER]
    LD L,A
    ADC A,[IY+Area::HEADER+1]
    SUB L
    LD H,A
    RET
.endproc

;; Gets a word of the selected drive's <DriveHeader>.
;; In: A = the place in it
;; Out: HL = the word
;; Keeps: BC, DE
.proc GetHeaderWord
    CALL GetHeaderAddress
    JP Names::GetWord
.endproc

;; Gets a word of the selected drive's <Parameters>.
;; In: A = the place in them
;; Out: HL = the word
;; Keeps: BC, DE
.proc GetParameterWord
    PUSH AF
    LD A,DriveHeader::PARAMETERS
    CALL GetHeaderWord
    POP AF
    ADD A,L
    LD L,A
    ADC A,H
    SUB L
    LD H,A
    JP Names::GetWord
.endproc

;; Gets a byte of the selected drive's <Parameters>.
;; In: A = the place in them
;; Out: A = the byte
;; Keeps: BC, DE, HL
.proc GetParameterByte
    PUSH HL
    CALL GetParameterWord
    LD A,L
    POP HL
    RET
.endproc

.endscope
