; retrocore: style=strict

;; The functions with file control blocks, which MSX-DOS1 has from CP/M.
;;
;; The program keeps the <FileBlock>. For each call <OwnFileInfo> gets what is in it, so that the routines for file
;; handles can do the work, and afterwards the <FileBlock> gets it back.

;; Opens a file. Function <DOS_FOPEN>.
;; In: DE = the address of the <FileBlock>
;; Out: A = 0 or the error, HL = 0 or 255
.proc OpenBlock
    LD [IY+SearchFlags-KernelState],1 << SEARCH_ONLY_BIT
    LD A,ATTRIBUTE_HIDDEN
    LD C,1                              ; also by the item APPEND
.endproc

;; Finds or makes the file of a <FileBlock>, and sets the block.
;; In: A = the attributes to look for or to set, C = 1 to use APPEND too, else 0, DE = the address of the <FileBlock>
;; Out: A = 0 or the error, HL = 0 or 255
.proc OpenOrMakeBlock
    CALL FindBlock
    JR NZ,BadBlock
    XOR A
    PUSH DE
    CALL SetOpenFile
    POP DE
    LD HL,[BlockPlace]
    PUSH HL
    LD A,[FoundByAppend]
    OR A
    JR Z,SetName
    LD A,[OwnFileInfo+FileInfo::DRIVE]
    LD [HL],A
    SetName:
    CALL CopyEntryName
    INC HL                              ; <FileBlock::ATTRIBUTES>
    LD A,[DE]
    LD [HL],A
    INC HL                              ; <FileBlock::EXTENT_HIGH>
    LD [HL],0
    POP IX
    CALL StoreBlock
    XOR A
    CALL SetPositionFromRecord
    CALL SetRecordCount
    LD A,[OwnFileInfo+FileInfo::DRIVE]
    CALL FlushDriveNumber
.endproc

;; Ends a function with success.
;; Out: A = 0, HL = 0
.proc GoodBlock
    XOR A
    LD L,A
    LD H,A
    RET
.endproc

;; Ends a function with an error.
;; In: A = the error
;; Out: HL = 255
;; Keeps: A
.proc BadBlock
    LD HL,255
    RET
.endproc

;; Closes a file: its entry gets the new size and time. Function <DOS_FCLOSE>.
;; In: DE = the address of the <FileBlock>
;; Out: A = 0 or the error, HL = 0 or 255
.proc CloseBlock
    CALL LoadBlock
    JR NZ,BadBlock
    LD DE,[BlockPlace]
    CALL SetInfoName
    CALL UpdateIfChanged
    OR A
    JR NZ,BadBlock
    LD A,[IX+FileInfo::DRIVE]
    CALL FlushDriveNumber
    JR GoodBlock
.endproc

;; Finds the first file with a name. Function <DOS_SFIRST>.
;; In: DE = the address of the <FileBlock>
;; Out: A = 0 or the error, HL = 0 or 255, at the transfer address the drive and the file's entry
.proc SearchFirstBlock
    LD HL,FileBlock::EXTENT
    ADD HL,DE
    LD A,[HL]
    LD [SearchExtent],A
    LD [IY+SearchFlags-KernelState],1 << SEARCH_ONLY_BIT
    LD A,[DE]
    ADD A,A
    SBC A,A
    AND ATTRIBUTE_DIRECTORY             ; if bit 7 of the drive is set
    LD C,0                              ; without APPEND
    CALL FindBlock
    JR NZ,BadBlock
    JR AnswerSearch
.endproc

;; Finds the next file after <SearchFirstBlock>. Function <DOS_SNEXT>.
;; Out: A = 0 or the error, HL = 0 or 255, at the transfer address the drive and the file's entry
.proc SearchNextBlock
    LD DE,OwnFileInfo
    LD HL,SearchInfo
    LD BC,.sizeof(FileInfo)
    LD A,[HL]
    CP $FF                              ; <FileInfo::MARK>
    LD A,DOSERR_NOFIL
    JP NZ,BadBlock
    LDIR
    CALL FindNextBlock
    JP NZ,BadBlock
.endproc

;; Gives the program what a search found, as a <FileBlock> with a <DirectoryEntry> from its name on.
;;
;; It goes on searching if the file has no records in the extent that is wanted.
;; It returns what <SearchFirstBlock> does.
;; In: DE = the address of the entry
.proc AnswerSearch
    PUSH DE
    LD HL,OwnFileInfo
    LD DE,SearchInfo
    LD BC,.sizeof(FileInfo)
    LDIR
    POP DE
    LD HL,SearchAnswer
    LD A,[OwnFileInfo+FileInfo::DRIVE]
    LD [HL],A
    CALL CopyEntryName
    LD A,[SearchExtent]
    LD [HL],A                           ; <FileBlock::EXTENT>
    INC HL
    LD A,[DE]
    LD [HL],A                           ; <FileBlock::ATTRIBUTES>
    INC HL
    INC DE
    INC DE
    LD [HL],0                           ; <FileBlock::EXTENT_HIGH>
    INC HL
    INC DE
    EX DE,HL
    LD BC,.sizeof(DirectoryEntry) - 14
    LDIR
    LD IX,SearchAnswer
    XOR A
    CALL SetPositionFromRecord
    CALL SetRecordCount
    JR C,SearchNextBlock
    LD HL,SearchAnswer
    LD DE,[TransferAddress]
    LD BC,.sizeof(DirectoryEntry) + 1
    LD A,1 << TRANSFER_READ_BIT
    CALL CopyBytes
    JP GoodBlock
.endproc

;; Reads the next record of a file. Function <DOS_RDSEQ>.
;; In: DE = the address of the <FileBlock>
;; Out: A = 0, 1 if no record could be read, or the error, HL = 0 or 1
.proc ReadNextRecord
    CALL LoadBlock
    JR NZ,Failed
    LD IX,[BlockPlace]
    CALL SetPositionFromBlock
    LD A,[OwnFileInfo+FileInfo::DEVICE_FLAGS]
    BIT DEVICE_BIT,A
    JR Z,FromDisk
    LD BC,RECORD_BYTES
    LD DE,[TransferAddress]
    LD IX,OwnFileInfo
    XOR A
    CALL ReadFile
    JR NZ,Failed
    LD IX,[BlockPlace]
    JR Advance
    FromDisk:
    CALL FindRecord
    JR Z,HaveRecord
    CALL ReadRecords
    JR NZ,Failed
    LD HL,RecordBuffer
    HaveRecord:
    CALL RecordToProgram
    Advance:
    CALL AdvanceRecord
    CALL StoreBlock
    JP GoodBlock
    Failed:
    LD HL,1
    RET
.endproc

;; Writes the next record of a file. Function <DOS_WRSEQ>.
;; In: DE = the address of the <FileBlock>
;; Out: A = 0 or the error, HL = 0 or 1
.proc WriteNextRecord
    CALL LoadBlock
    JR NZ,ReadNextRecord::Failed
    LD IX,[BlockPlace]
    CALL SetPositionFromBlock
    CALL DropRecords
    LD IX,OwnFileInfo
    LD BC,RECORD_BYTES
    LD DE,[TransferAddress]
    XOR A
    CALL WriteFile
    JR NZ,ReadNextRecord::Failed
    LD IX,[BlockPlace]
    CALL AdvanceRecord
    CALL StoreBlock
    LD A,[IX+FileBlock::RECORD]
    LD HL,[BlockPlace]
    LD BC,FileBlock::RECORDS
    ADD HL,BC
    CP [HL]
    JR C,Good
    LD [HL],A
    Good:
    JP GoodBlock
.endproc

;; Makes a file, or opens it if it is there and the extent isn't 0. Function <DOS_FMAKE>.
;; In: DE = the address of the <FileBlock>
;; Out: A = 0 or the error, HL = 0 or 255
.proc MakeBlock
    LD HL,FileBlock::EXTENT
    ADD HL,DE
    LD A,[HL]
    OR A
    JR Z,Make
    CALL OpenBlock
    OR A
    JP Z,GoodBlock
    Make:
    LD [IY+SearchFlags-KernelState],0
    XOR A
    LD C,A
    JP OpenOrMakeBlock
.endproc

;; Deletes all files with a name, but those that can't be written to. Function <DOS_FDEL>.
;; In: DE = the address of the <FileBlock>
;; Out: A = 0 or the error, HL = 0 if a file was deleted, else 255
.proc DeleteBlock
    LD A,$FF
    LD [RecordsDrive],A
    LD BC,255
    PUSH BC
    LD [IY+SearchFlags-KernelState],1 << SEARCH_ONLY_BIT
    XOR A
    LD C,A
    CALL FindBlock
    JR Check
    Deleted:
    POP BC
    LD C,0
    PUSH BC
    Next:
    CALL FindNextBlock
    Check:
    JR NZ,FinishAll
    BIT READ_ONLY_BIT,[IX+FileInfo::ATTRIBUTES]
    JR NZ,Next
    LD A,1                              ; they can be brought back
    CALL DeleteEntry
    OR A
    JR Z,Deleted
    JR FinishAll
.endproc

;; Gives all files with a name another one. Function <DOS_FREN>.
;; In: DE = the address of the <FileBlock>, with the new name from <RENAME_NAME> on
;; Out: A = 0 or the error, HL = 0 if a file got the name, else 255
.proc RenameBlock
    LD BC,255
    PUSH BC
    PUSH DE
    LD IX,OwnFileInfo
    LD [IX+FileInfo::SEARCH],0          ; <SearchFlags> keep what they were
    LD HL,RENAME_NAME
    ADD HL,DE
    LD DE,SearchAnswer
    EX DE,HL
    LD A,[DE]
    CALL NameToText
    POP DE
    XOR A
    LD C,A
    CALL FindBlock
    JR Check
    Renamed:
    POP BC
    LD C,0
    PUSH BC
    CALL FindNextBlock
    Check:
    JR NZ,FinishAll
    LD BC,SearchAnswer
    CALL RenameEntry
    OR A
    JR Z,Renamed
.endproc

;; Ends <DeleteBlock> and <RenameBlock>.
;; In: A = the error, on the stack the answer for HL
.proc FinishAll
    LD B,A
    LD A,[OwnFileInfo+FileInfo::DRIVE]
    CALL FlushDriveNumber
    POP HL
    LD A,L
    OR A
    RET Z
    LD A,B
    RET
.endproc

;; Reads the record with the number in <FileBlock::RANDOM>. Function <DOS_RDRND>.
;; In: DE = the address of the <FileBlock>
;; Out: A = 0 or the error, HL = 0 or 1
.proc ReadRandomRecord
    LD A,1 << TRANSFER_READ_BIT
    CALL TransferRandom
    JR NZ,FinishRandom::Failed
    LD A,C                              ; the rest of the record becomes zeros
    NEG
    AND RECORD_BYTES - 1
    LD C,A
    LD A,0
    CALL NZ,ClearMemory
    JR FinishRandom
.endproc

;; Writes the record with the number in <FileBlock::RANDOM>. Function <DOS_WRRND>.
;; In: DE = the address of the <FileBlock>
;; Out: A = 0 or the error, HL = 0 or 1
.proc WriteRandomRecord
    XOR A
    .byte $21                          ; `ld hl`, which skips the next instruction
.endproc

;; Writes a record as <WriteRandomRecord>, and fills new clusters before it with zeros. Function <DOS_WRZER>.
;; In: DE = the address of the <FileBlock>
;; Out: A = 0 or the error, HL = 0 or 1
.proc WriteRandomRecordCleared
    LD A,1 << TRANSFER_CLEAR_BIT
    CALL TransferRandom
    JR NZ,FinishRandom::Failed
.endproc

;; Ends the functions for random records.
.proc FinishRandom
    LD IX,[BlockPlace]
    CALL SetRecordCount
    CALL StoreBlock
    JP GoodBlock
    Failed:
    LD HL,1
    RET
.endproc

;; Gives a file's size in records, in <FileBlock::RANDOM>. Function <DOS_FSIZE>.
;; In: DE = the address of the <FileBlock>
;; Out: A = 0 or the error, HL = 0 or 255
.proc GetBlockSize
    LD [IY+SearchFlags-KernelState],1 << SEARCH_ONLY_BIT
    LD A,ATTRIBUTE_HIDDEN
    LD C,0
    CALL FindBlock
    JP NZ,BadBlock
    LD C,[IX+FileInfo::SIZE]
    LD B,[IX+FileInfo::SIZE+1]
    LD E,[IX+FileInfo::SIZE+2]
    LD D,[IX+FileInfo::SIZE+3]
    XOR A
    LD H,A
    SUB C
    AND RECORD_BYTES - 1                ; rounded up
    LD L,A
    ADD HL,BC
    JR NC,Divide
    INC DE
    Divide:
    ADD HL,HL                           ; two times as much, without the low byte
    LD A,H
    EX DE,HL
    ADC HL,HL
    LD IX,[BlockPlace]
    LD [IX+FileBlock::RANDOM],A
    LD [IX+FileBlock::RANDOM+1],L
    LD [IX+FileBlock::RANDOM+2],H
    JP GoodBlock
.endproc

;; Sets the number of the random record from the extent and the record in it. Function <DOS_SETRND>.
;; In: DE = the address of the <FileBlock>
;; Out: A = 0, HL = 0
.proc SetRandomRecord
    PUSH DE
    POP IX
    CALL SetPositionFromBlock
    JP GoodBlock
.endproc

;; Takes over a program's <FileBlock> into <OwnFileInfo>.
;; In: DE = the address of the <FileBlock>
;; Out: A = 0 with zero = set or <DOSERR_IFCB> if the device it has isn't there any more
.proc LoadBlock
    EX DE,HL
    LD [BlockPlace],HL
    LD IX,OwnFileInfo
    LD [IX+FileInfo::MARK],$FF
    LD A,[HL]
    AND %00001111
    LD [IX+FileInfo::DRIVE],A
    LD DE,OwnFileInfo + FileInfo::SIZE
    LD BC,FileBlock::SIZE
    ADD HL,BC
    LD BC,4
    LDIR
    LD DE,OwnFileInfo + FileInfo::VOLUME
    LD BC,4
    LDIR
    LD DE,OwnFileInfo + OpenFile::DIRECTORY
    LD BC,8                             ; up to <FileBlock::INDEX>
    LDIR
    LD A,[IX+OpenFile::CLUSTER+1]
    LD B,0
    BIT BLOCK_READ_ONLY_BIT,A
    JR Z,HaveAttributes
    LD B,ATTRIBUTE_READ_ONLY
    HaveAttributes:
    LD [IX+FileInfo::ATTRIBUTES],B
    LD B,0
    BIT BLOCK_DEVICE_BIT,A
    JR Z,CheckEnd
    LD B,IS_DEVICE | DEVICE_ASCII | 1 << DEVICE_BLOCK_BIT
    CheckEnd:
    BIT BLOCK_END_BIT,A
    JR Z,SetFlags
    SET DEVICE_END_BIT,B
    SetFlags:
    LD [IX+FileInfo::DEVICE_FLAGS],B
    LD B,0
    BIT BLOCK_CHANGED_BIT,A
    JR Z,SetMode
    LD B,1 << FILE_CHANGED_BIT
    SetMode:
    LD [IX+OpenFile::MODE],B
    AND %00001111
    LD [IX+OpenFile::CLUSTER+1],A
    XOR A
    BIT DEVICE_BIT,[IX+FileInfo::DEVICE_FLAGS]
    RET Z

    ; A device must still have the driver that it had when it was opened.
    LD L,[IX+FileInfo::VOLUME]
    LD H,[IX+FileInfo::VOLUME+1]
    LD E,[HL]
    INC HL
    LD D,[HL]
    LD L,[IX+FileInfo::VOLUME+2]
    LD H,[IX+FileInfo::VOLUME+3]
    SBC HL,DE
    RET Z
    LD A,DOSERR_IFCB
    RET
.endproc

;; Puts the name of a <FileBlock> into <OwnFileInfo>, to find its entry.
;; In: DE = the address of the <FileBlock>
;; Out: IX = <OwnFileInfo>
.proc SetInfoName
    LD IX,OwnFileInfo
    LD HL,OwnFileInfo + FileInfo::NAME
    INC DE
    LD A,[DE]
    LD [IX+FileInfo::SEARCH],ATTRIBUTE_HIDDEN
    CALL NameToText
    RET
.endproc

;; Copies a record to the transfer address.
;; In: HL = the address of the record
.proc RecordToProgram
    LD DE,[TransferAddress]
    LD BC,RECORD_BYTES
    LD A,1 << TRANSFER_READ_BIT
    CALL CopyBytes
    RET
.endproc

;; Finds or makes the file of a <FileBlock>, and fills <OwnFileInfo> in.
;; In: DE = the address of the <FileBlock>, A = the attributes, C = 1 to look also in the directory that the
;; environment's item APPEND names, else 0, <SearchFlags> are set
;; Out: A = 0 or the error, zero = set for 0, HL = the address of the <DriveUnit> or of a device's
;;   <DeviceBlock::DRIVER>, DE = the address of the entry, IX = <OwnFileInfo>
.proc FindBlock
    PUSH AF
    XOR A
    LD [FoundByAppend],A
    POP AF
    LD B,A
    PUSH BC
    LD [BlockPlace],DE
    LD IX,OwnFileInfo
    LD [IX+FileInfo::SEARCH],A
    PUSH AF
    PUSH DE
    INC DE
    LD HL,BlockName
    LD A,[DE]
    CALL NameToText
    POP DE
    POP AF
    LD B,A
    LD A,[DE]
    AND %00001111
    LD DE,BlockName
    Search:
    LD C,1 << PATH_SEARCH_BIT
    CALL FindPath
    JR NZ,FinishSearch::NotFound
    OR C
    LD A,DOSERR_IPATH
    JR NZ,FinishSearch::NotFound
    PUSH HL
    LD HL,PathName
    LD DE,OwnFileInfo + FileInfo::PATTERN
    LD BC,NAME_LENGTH
    PUSH DE
    LDIR
    POP DE
    POP HL
    CALL SearchDirectory
.endproc

;; Ends a search for a <FileBlock>. It returns what <FindBlock> does.
;; In: A = 0 or the error, on the stack the attributes and the flag for APPEND
.proc FinishSearch
    OR A
    JR NZ,NotFound
    PUSH DE
    PUSH HL
    CALL EntryToInfo
    CALL GetPlaces
    EX DE,HL
    LDIR
    POP HL
    POP DE
    POP BC
    XOR A
    RET
    NotFound:
    POP BC
    BIT 0,C
    JR NZ,TryAppend
    PUSH AF
    XOR A
    LD [FoundByAppend],A
    POP AF
    OR A
    RET

    ; Look at the item APPEND.
    TryAppend:
    LD [FirstError],A
    PUSH BC
    LD HL,AppendName
    LD DE,RecordBuffer
    LD A,$FF
    LD [RecordsDrive],A
    LD B,255                            ; the most characters
    LD A,1
    CALL GetItemFrom
    OR A
    POP BC
    RET NZ
    PUSH BC
    LD C,1 << PATH_TOO_LONG_BIT
    LD DE,RecordBuffer
    LD IX,OwnFileInfo
    XOR A
    CALL FindPath
    POP DE
    RET NZ
    LD A,B
    AND 1 << PARSED_ANY_BIT | 1 << PARSED_DRIVE_BIT
    JR Z,NoAppend
    LD A,$FF
    LD [FoundByAppend],A
    PUSH DE
    LD HL,[PathText]
    LD A,B
    AND 1 << PARSED_NAME_BIT | 1 << PARSED_EXTENSION_BIT
    JR Z,AddName
    LD [HL],'\'                         ; between the last directory and the name
    INC HL
    AddName:
    LD DE,BlockName
    Copy:
    LD A,[DE]
    LD [HL],A
    INC HL
    INC DE
    OR A
    JR NZ,Copy
    POP BC
    XOR A
    LD C,0                              ; not again
    PUSH BC
    LD DE,RecordBuffer
    JP FindBlock::Search
    NoAppend:
    LD A,[FirstError]
    OR A
    RET
.endproc

;; The environment's item with a directory for files that <OpenBlock> doesn't find.
AppendName:
    .byte "APPEND", 0

;; Goes on with a search for a <FileBlock>. It returns what <FindBlock> does.
.proc FindNextBlock
    LD IX,OwnFileInfo
    LD [IY+SearchFlags-KernelState],1 << SEARCH_ONLY_BIT
    CALL GoToInfo
    RET NZ
    LD DE,OwnFileInfo + FileInfo::PATTERN
    CALL SearchOn
    LD C,0
    PUSH BC
    JP FinishSearch
.endproc

;; Transfers the record with the number in <FileBlock::RANDOM>, and sets the extent and the record in it to it.
;;
;; It returns what <TransferFile> does, or <DOSERR_IFCB> with zero clear.
;; In: DE = the address of the <FileBlock>, A = TRANSFER_ bits
.proc TransferRandom
    EX AF,AF'
    CALL LoadBlock
    RET NZ
    LD IX,[BlockPlace]
    LD A,[IX+FileBlock::RANDOM]
    LD C,[IX+FileBlock::RANDOM+1]
    LD B,[IX+FileBlock::RANDOM+2]
    PUSH AF
    PUSH BC
    CALL SetPosition
    CALL DropRecords
    POP HL
    POP AF
    LD B,A
    ADD A,A
    ADC HL,HL
    LD A,L
    LD [IX+FileBlock::EXTENT],A
    LD A,H
    LD [IX+FileBlock::EXTENT_HIGH],A
    LD A,B
    AND RECORD_BYTES - 1
    LD [IX+FileBlock::RECORD],A
    XOR A
    EX AF,AF'
    LD BC,RECORD_BYTES
    LD IX,OwnFileInfo
    LD DE,[TransferAddress]
    CALL TransferFile
    RET
.endproc

;; Looks for a record in <RecordBuffer>.
;; In: IX = the address of the <FileBlock>, with the record's number
;; Out: zero = set if it is there, with HL = its address
.proc FindRecord
    CALL HasRecords
    RET NZ
    LD A,[RecordsFirst]
    LD B,A
    LD DE,[RecordsFirst+1]
    LD A,[IX+FileBlock::RANDOM]
    LD L,[IX+FileBlock::RANDOM+1]
    LD H,[IX+FileBlock::RANDOM+2]
    SUB B
    SBC HL,DE
    RET NZ
    LD B,A
    LD A,[RecordsCount]
    SUB 1
    RET C
    CP B
    RET C
    XOR A                               ; 128 bytes for each
    SRL B
    RRA
    LD C,A
    LD HL,RecordBuffer
    ADD HL,BC
    XOR A
    RET
.endproc

;; Empties <RecordBuffer> if it has records of a file.
;; In: IX = the address of the <FileBlock>
.proc DropRecords
    CALL HasRecords
    RET NZ
    LD A,$FF
    LD [RecordsDrive],A
    RET
.endproc

;; Tells whether <RecordBuffer> has records of a file.
;; In: IX = the address of the <FileBlock>
;; Out: zero = set if it has
.proc HasRecords
    LD A,[IX+FileBlock::DRIVE]
    LD B,A
    LD A,[RecordsDrive]
    CP B
    RET NZ
    LD L,[IX+FileBlock::FIRST]
    LD H,[IX+FileBlock::FIRST+1]
    LD DE,[RecordsFile]
    SBC HL,DE
    RET
.endproc

;; Reads a file's next 5 to 8 records into <RecordBuffer>, up to the end of a sector.
;; In: IX = the address of the <FileBlock>, with the first record's number
;; Out: A = 0 with zero = set, or A = 1 if there are none
;; Keeps: IX
.proc ReadRecords
    LD A,$FF
    LD [RecordsDrive],A
    LD A,[IX+FileBlock::RANDOM]
    AND SECTOR_SIZE / RECORD_BYTES - 1
    LD B,A
    LD A,8
    SUB B
    LD B,A
    XOR A
    SRL B
    RR A
    LD C,A
    PUSH IX
    LD IX,OwnFileInfo
    LD DE,RecordBuffer
    LD A,$FF                            ; the buffer is in the segments of now
    CALL ReadFile
    POP IX
    JR Z,HaveBytes
    CP DOSERR_EOF
    JR NZ,None
    HaveBytes:
    LD A,B
    OR C
    JR Z,None
    LD HL,RECORD_BYTES - 1
    ADD HL,BC
    ADD HL,HL
    LD A,H
    LD [RecordsCount],A
    XOR A
    LD B,A
    SUB C
    AND RECORD_BYTES - 1                ; the rest of the last record becomes zeros
    LD C,A
    LD A,$FF
    CALL NZ,ClearMemory
    PUSH IX
    POP HL
    LD BC,FileBlock::RANDOM
    ADD HL,BC
    LD DE,RecordsFirst
    LD BC,3
    LDIR
    LD A,[IX+FileBlock::FIRST]
    LD [RecordsFile],A
    LD A,[IX+FileBlock::FIRST+1]
    LD [RecordsFile+1],A
    LD A,[IX+FileBlock::DRIVE]
    LD [RecordsDrive],A
    XOR A
    RET
    None:
    XOR A
    LD B,A
    INC A
    RET
.endproc

;; Fills memory with zeros.
;; In: DE = the address, BC = the number of bytes, A = TRANSFER_ bits, of which only <TRANSFER_OWN_BIT> counts
.proc ClearMemory
    PUSH AF
    PUSH DE
    AND 1 << TRANSFER_OWN_BIT
    CALL GetSegment
    SET 7,D                             ; it goes to page 2
    CALL PutPage2
    Next:
    XOR A
    LD [DE],A
    INC DE
    DEC BC
    LD A,B
    OR C
    JR Z,Done
    BIT 6,D
    JR Z,Next
    POP AF
    AND $C0                             ; the next page
    ADD A,$40
    LD D,A
    LD E,0
    POP AF
    JR ClearMemory
    Done:
    POP AF
    POP AF
    LD A,[DataSegment]
    JP PutPage2
.endproc

;; Goes on to the next record of a <FileBlock>, and to the next extent after 128 records.
;; In: IX = the address of the <FileBlock>
.proc AdvanceRecord
    LD A,[IX+FileBlock::EXTENT]
    LD L,A
    LD A,[IX+FileBlock::EXTENT_HIGH]
    LD H,A
    LD A,[IX+FileBlock::RECORD]
    INC A
    JP P,SetRecord
    INC HL
    LD A,0
    SetRecord:
    LD [IX+FileBlock::RECORD],A
    LD A,L
    LD [IX+FileBlock::EXTENT],A
    LD A,H
    LD [IX+FileBlock::EXTENT_HIGH],A
    RET P                               ; the flag is still of the record's number
.endproc

;; Sets the number of records in the extent.
;; In: IX = the address of the <FileBlock>, OwnFileInfo = the file's size and the place in it
;; Out: carry = set if the file ends before the extent
.proc SetRecordCount
    LD HL,[OwnFileInfo+FileInfo::SIZE]
    XOR A
    LD B,A
    SUB L
    AND RECORD_BYTES - 1                ; rounded up
    LD C,A
    ADD HL,BC
    LD BC,[OwnFileInfo+FileInfo::SIZE+2]
    JR NC,HaveSize
    INC BC

    ; An extent has 16K bytes.
    HaveSize:
    LD A,[OwnFileInfo+OpenFile::POSITION+1]
    AND %11000000
    LD D,A
    XOR A
    LD E,A
    SBC HL,DE
    PUSH BC
    EX [SP],HL
    LD BC,[OwnFileInfo+OpenFile::POSITION+2]
    SBC HL,BC
    POP HL
    LD B,A
    JR C,SetCount
    LD B,RECORDS_PER_EXTENT
    JR NZ,SetCount
    LD A,H
    AND %11000000
    JR NZ,SetCount
    ADD HL,HL
    LD B,H
    SetCount:
    LD A,B
    LD [IX+FileBlock::RECORDS],A
    RET
.endproc

;; Sets the place in the file to the record at hand in the extent.
;; In: IX = the address of the <FileBlock>
.proc SetPositionFromBlock
    LD A,[IX+FileBlock::RECORD]
.endproc

;; Sets the place in the file to a record in the extent, and <FileBlock::RANDOM> to its number.
;; In: IX = the address of the <FileBlock>, A = the record
.proc SetPositionFromRecord
    PUSH AF
    LD A,[IX+FileBlock::EXTENT_HIGH]
    LD B,A
    LD A,[IX+FileBlock::EXTENT]
    LD C,A
    POP AF
    ADD A,A
    SRL B
    RR C
    RRA
    LD [IX+FileBlock::RANDOM],A
    LD [IX+FileBlock::RANDOM+1],C
    LD [IX+FileBlock::RANDOM+2],B
.endproc

;; Sets the place in the file of <OwnFileInfo> to a record.
;; In: A = the low byte of the record's number, C = the middle one, B = the high one
.proc SetPosition
    LD HL,OwnFileInfo + OpenFile::POSITION
    LD [HL],0                           ; 128 bytes for each: 256 times the number, halved
    SRL B
    RR C
    RRA
    RR [HL]
    INC HL
    LD [HL],A
    INC HL
    LD [HL],C
    INC HL
    LD [HL],B
    RET
.endproc

;; Gives the <FileBlock> back what is in <OwnFileInfo>.
;; In: IX = the address of the <FileBlock>
.proc StoreBlock
    PUSH IX
    POP HL
    LD BC,FileBlock::SIZE
    ADD HL,BC
    EX DE,HL
    LD HL,OwnFileInfo + FileInfo::SIZE
    LD BC,4
    LDIR
    LD HL,OwnFileInfo + FileInfo::VOLUME
    LD BC,4
    LDIR
    LD HL,OwnFileInfo + OpenFile::DIRECTORY
    LD BC,8
    LDIR
    LD A,[IX+FileBlock::CLUSTER+1]
    AND %00001111
    LD B,A
    LD A,[OwnFileInfo+FileInfo::ATTRIBUTES]
    BIT READ_ONLY_BIT,A
    JR Z,CheckDevice
    SET BLOCK_READ_ONLY_BIT,B
    CheckDevice:
    LD A,[OwnFileInfo+FileInfo::DEVICE_FLAGS]
    BIT DEVICE_BIT,A
    JR Z,CheckEnd
    SET BLOCK_DEVICE_BIT,B
    CheckEnd:
    LD A,[OwnFileInfo+FileInfo::DEVICE_FLAGS]
    BIT DEVICE_END_BIT,A
    JR Z,CheckChanged
    SET BLOCK_END_BIT,B
    CheckChanged:
    LD A,[OwnFileInfo+OpenFile::MODE]
    BIT FILE_CHANGED_BIT,A
    JR Z,SetFlags
    SET BLOCK_CHANGED_BIT,B
    SetFlags:
    LD [IX+FileBlock::CLUSTER+1],B
    RET
.endproc

;; Copies the name of a directory's entry.
;; In: DE = the address of the entry, HL = the address before the place for the 11 characters
;; Out: DE = the address after the name, HL = the address after the copy
.proc CopyEntryName
    INC HL
    LD A,[DE]
    CP ENTRY_STARTS_E5
    JR NZ,HaveFirst
    LD A,ENTRY_DELETED
    HaveFirst:
    LD [HL],A
    INC HL
    INC DE
    LD BC,NAME_LENGTH - 1
    EX DE,HL
    LDIR
    EX DE,HL
    RET
.endproc

;; Reads records of any size. Function <DOS_RDBLK>.
;; In: DE = the address of the <FileBlock>, HL = the number of records
;; Out: HL = 0 or 1, A = the error, DE = the number of records read
.proc ReadBlocks
    LD A,1 << TRANSFER_READ_BIT
    JR TransferBlocks
.endproc

;; Writes records of any size. For 0 records the file ends at the record's place. Function <DOS_WRBLK>.
;; In: DE = the address of the <FileBlock>, HL = the number of records
;; Out: HL = 0 or 1, A = the error, DE = the number of records written
.proc WriteBlocks
    XOR A
.endproc

;; Transfers records of any size. The rest is as for <ReadBlocks>. It returns what <ReadBlocks> does.
;; In: A = TRANSFER_ bits
.proc TransferBlocks
    EX AF,AF'
    LD A,DOSERR_OV64K
    LD [BlockError],A
    PUSH HL
    CALL LoadBlock
    JP NZ,NotLoaded
    LD IX,[BlockPlace]
    CALL DropRecords
    LD C,[IX+FileBlock::EXTENT_HIGH]    ; the size of a record
    LD B,[IX+FileBlock::RECORDS]
    LD HL,RECORD_SIZE_LONG_NUMBER - 1
    XOR A
    SBC HL,BC
    LD E,[IX+FileBlock::RANDOM+2]
    LD D,[IX+FileBlock::RANDOM+3]
    JR NC,HaveNumber
    LD D,A                              ; longer ones have numbers of 3 bytes
    HaveNumber:
    CALL MultiplyWords
    LD A,H
    OR L
    JP NZ,TooLong
    PUSH DE
    LD E,[IX+FileBlock::RANDOM]
    LD D,[IX+FileBlock::RANDOM+1]
    CALL MultiplyWords
    POP BC
    ADD HL,BC
    JP C,TooLong
    LD [OwnFileInfo+OpenFile::POSITION],DE
    LD [OwnFileInfo+OpenFile::POSITION+2],HL
    POP DE
    PUSH DE
    LD C,[IX+FileBlock::EXTENT_HIGH]
    LD B,[IX+FileBlock::RECORDS]
    CALL MultiplyWords
    LD A,H
    OR L
    JP NZ,TooLong
    LD C,E
    LD B,D
    PUSH BC
    EX AF,AF'
    PUSH AF
    LD IX,OwnFileInfo
    LD DE,[TransferAddress]
    BIT TRANSFER_READ_BIT,A
    JR NZ,Transfer
    LD A,B
    OR C
    LD A,0
    JR NZ,Transfer
    SET TRANSFER_SIZE_BIT,A
    Transfer:
    CALL TransferFile
    LD [BlockError],A
    LD IX,[BlockPlace]
    POP AF
    EX AF,AF'
    XOR A
    POP HL
    SBC HL,BC
    JR Z,Store

    ; Not all of it. A part of a record counts as one, and when reading its rest becomes zeros.
    LD [BlockEnd],DE
    LD E,[IX+FileBlock::EXTENT_HIGH]
    LD D,[IX+FileBlock::RECORDS]
    CALL DivideWords
    LD A,H
    OR L
    PUSH BC
    JR Z,HaveCount
    POP BC
    INC BC
    PUSH BC
    EX DE,HL
    SBC HL,DE
    LD B,H
    LD C,L
    LD DE,[BlockEnd]
    EX AF,AF'
    BIT TRANSFER_READ_BIT,A
    CALL NZ,ClearMemory
    HaveCount:
    POP BC
    POP HL
    PUSH BC
    XOR A
    SBC HL,BC
    JR Z,Store
    INC A
    Store:
    EX AF,AF'
    CALL StoreBlock
    POP DE
    LD L,[IX+FileBlock::RANDOM]         ; the number of the next record
    LD H,[IX+FileBlock::RANDOM+1]
    ADD HL,DE
    LD [IX+FileBlock::RANDOM],L
    LD [IX+FileBlock::RANDOM+1],H
    JR NC,Finish
    LD L,[IX+FileBlock::RANDOM+2]
    LD H,[IX+FileBlock::RANDOM+3]
    INC HL
    LD [IX+FileBlock::RANDOM+2],L
    LD [IX+FileBlock::RANDOM+3],H
    Finish:
    EX AF,AF'
    JR Answer
    NotLoaded:
    LD [BlockError],A
    TooLong:
    POP HL
    XOR A
    LD D,A
    LD E,A
    INC A
    Answer:
    LD L,A
    LD H,0
    OR A
    RET Z
    LD A,[BlockError]
    RET
.endproc

;; Divides two numbers.
;; In: BC = the dividend, DE = the divisor
;; Out: BC = the quotient, HL = the remainder
;; Keeps: DE
.proc DivideWords
    XOR A
    LD H,A
    LD L,A
    LD A,16
    Fits:
    CCF
    Next:
    RL C
    RL B
    DEC A
    RET M
    ADC HL,HL
    SBC HL,DE
    JR NC,Fits
    ADD HL,DE
    OR A
    JR Next
.endproc

;; Multiplies two numbers.
;; In: BC = the one, DE = the other
;; Out: HL = the product's high half, DE = its low half
;; Keeps: BC
.proc MultiplyWords
    PUSH BC
    LD A,B
    LD HL,0
    LD B,16
    Next:
    ADD HL,HL
    RL C
    RLA
    JR NC,Skip
    ADD HL,DE
    JR NC,Skip
    INC C
    JR NZ,Skip
    INC A
    Skip:
    DJNZ Next
    EX DE,HL
    LD L,C
    LD H,A
    POP BC
    RET
.endproc
