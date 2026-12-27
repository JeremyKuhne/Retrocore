; retrocore: style=strict

;; The functions that search directories, and what they search with: going from entry to entry, and making new ones.

;; Gives the path of a drive's current directory. Function <DOS_GETCD>.
;; In: B = the drive, 0 for the current one, DE = the address for 64 bytes
;; Out: A = 0 or the error
;; Keeps: DE
.proc GetDirectory
    LD A,B
    LD B,0                              ; the attributes to look for
    LD IX,OwnFileInfo
    LD C,1 << PATH_SEARCH_BIT | 1 << PATH_NO_DEVICES_BIT
    PUSH DE
    LD DE,EmptyPath
    CALL FindPath
    POP DE
    RET NZ
    JP GetWholePath
.endproc

;; An empty path.
EmptyPath:
    .byte 0

;; Makes a directory the current one of its drive. Function <DOS_CHDIR>.
;; In: DE = the address of the path
;; Out: A = 0 or the error
.proc ChangeDirectory
    XOR A
    LD B,A
    LD IX,OwnFileInfo
    LD C,1 << PATH_SEARCH_BIT | 1 << PATH_NO_DEVICES_BIT
    CALL FindPath
    RET NZ
    OR C                                ; something follows the path
    LD A,DOSERR_IPATH
    RET NZ
    LD BC,DriveUnit::DIRECTORY
    ADD HL,BC
    LD DE,[EntryPlace+DirectoryPlace::DIRECTORY]
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    EX DE,HL
    JP GetWholePath
.endproc

;; Reads a path without looking at the disk. Function <DOS_PARSE>.
;; In: DE = the address of the path, B = <ATTRIBUTE_VOLUME> for a drive and a disk's name, else 0
;; Out: A = 0, B = PARSED_ bits, C = the drive, DE = the address after the path, HL = the address of its last item
.proc ParseWholePath
    LD C,1 << PATH_TOO_LONG_BIT
    LD IX,OwnFileInfo
    XOR A
    CALL FindPath
    LD C,[IX+FileInfo::DRIVE]
    LD DE,[PathText]
    LD HL,[LastItem]
    RET
.endproc

;; Reads a file's name. Function <DOS_PFILE>.
;; In: DE = the address of the text, HL = the address for the 11 characters
;; Out: A = 0, B = PARSED_ bits, DE = the address after the name
;; Keeps: HL
.proc ParseFileName
    PUSH HL
    LD [PathText],DE
    EX DE,HL
    LD B,0
    CALL ParseItem
    LD DE,[PathText]
    POP HL
    XOR A
    RET
.endproc

;; Makes a character a capital and tells whether a name can have it. Function <DOS_CHKCHR>.
;; In: E = the character, D = the <CharacterFlags>
;; Out: E = the character, D = the flags after it, A = 0
.proc CheckCharacter
    LD A,E
    LD C,D
    CALL Capitalize
    LD D,C
    LD E,A
    XOR A
    RET
.endproc

;; Gives the whole path of what was found last. Function <DOS_WPATH>.
;; In: DE = the address for 64 bytes
;; Out: A = 0 or <DOSERR_PLONG>, HL = the address of the last item in it
;; Keeps: DE
.proc GetWholePath
    PUSH DE
    LD HL,WholePath + 1
    LD C,0
    PUSH DE
    LD A,[PathTooLong]
    OR A
    JR NZ,TooLong
    Next:
    LD A,[HL]
    INC HL
    CP PATH_END
    JR Z,TooLong
    CP PATH_SEPARATOR
    JR NZ,Store
    POP AF                              ; an item starts after this
    LD A,'\'
    INC DE
    PUSH DE
    DEC DE
    Store:
    LD [DE],A
    INC DE
    OR A
    JR NZ,Next
    JR Finish
    TooLong:
    LD A,DOSERR_PLONG
    Finish:
    POP HL
    POP DE
    RET
.endproc

;; Finds the first file that fits a path. Function <DOS_FFIRST>.
;; In: DE = the address of the path, or of a directory's <FileInfo> with HL = the address of a name, B = the attributes
;; to take, IX = the address for the <FileInfo>
;; Out: A = 0 or the error
.proc FindFirst
    LD A,1 << SEARCH_ONLY_BIT
    JR FindEither
.endproc

;; Makes a file or directory. Function <DOS_FNEW>.
;; In: DE = the address of the path, or of a directory's <FileInfo> with HL = the address of a name, B = the attributes,
;; IX = the address of a <FileInfo> with a name to fill wildcards in from
;; Out: A = 0 or the error
.proc FindNew
    XOR A
.endproc

;; Finds or makes a file.
.proc FindEither
    LD [SearchFlags],A
    LD A,[DE]                           ; a <FileInfo>?
    INC A
    JR Z,InDirectory
    XOR A
    LD C,1 << PATH_SEARCH_BIT | 1 << PATH_ANY_NAME_BIT
    CALL FindPath
    RET NZ
    OR C
    LD A,DOSERR_IPATH
    RET NZ
    JR HavePath
    InDirectory:
    PUSH HL
    PUSH DE
    EX [SP],IX
    CALL GoToInfo
    LD C,[IX+FileInfo::DRIVE]
    POP IX
    JP NZ,Failed
    LD A,DOSERR_IDEV
    JP C,Failed
    PUSH HL
    LD HL,DirectoryEntry::ATTRIBUTES
    ADD HL,DE
    LD A,[HL]
    POP HL
    BIT 4,A                             ; <DIRECTORY_BIT>
    LD A,DOSERR_IATTR
    JR Z,Failed
    BIT 3,B                             ; <VOLUME_BIT>
    JR NZ,Failed
    CALL SetDirectoryFromEntry
    PUSH BC
    PUSH HL
    LD BC,DriveUnit::VOLUME
    ADD HL,BC
    PUSH IX
    POP DE
    EX DE,HL
    LD BC,FileInfo::VOLUME
    ADD HL,BC
    EX DE,HL
    LD BC,4
    LDIR
    POP HL
    POP BC
    POP DE
    LD A,C
    LD C,1 << PATH_CHECKED_BIT | 1 << PATH_SEARCH_BIT | 1 << PATH_TOO_LONG_BIT | 1 << PATH_ANY_NAME_BIT
    CALL FindRest
    RET NZ
    OR C
    LD A,DOSERR_IPATH
    RET NZ
    HavePath:
    BIT SEARCH_ONLY_BIT,[IY+SearchFlags-KernelState]
    JR NZ,Search
    BIT 5,B                             ; <PARSED_WILDCARD_BIT>
    JR Z,Search

    ; Fill the wildcards of a new name in from the one in the <FileInfo>.
    PUSH IX
    EX [SP],HL
    LD BC,FileInfo::NAME
    ADD HL,BC
    LD [PathText],HL
    POP HL
    LD DE,PatternName
    CALL ParseItem
    OR A
    LD A,DOSERR_IFNM
    RET NZ
    PUSH HL
    LD HL,PathName
    LD DE,PatternName
    LD BC,PathName
    CALL FillPattern
    POP HL
    LD DE,PathName
    CALL FindPathDevice
    LD [IX+FileInfo::DEVICE_FLAGS],A
    Search:
    LD DE,PathName
    PUSH IX
    EX [SP],HL
    LD BC,FileInfo::PATTERN
    ADD HL,BC
    EX DE,HL
    PUSH DE
    LD BC,11
    LDIR
    POP DE
    POP HL
    CALL SearchDirectory
    JR FindNext::Finish
    Failed:
    POP DE
    RET
.endproc

;; Finds the next file after a search. Function <DOS_FNEXT>.
;; In: IX = the address of the <FileInfo> of the search
;; Out: A = 0 or the error
.proc FindNext
    LD [IY+SearchFlags-KernelState],1 << SEARCH_ONLY_BIT
    CALL GoToInfo
    RET NZ
    PUSH IX
    EX [SP],HL
    LD DE,FileInfo::PATTERN
    ADD HL,DE
    EX DE,HL
    POP HL
    CALL SearchOn
    Finish:
    PUSH AF
    CALL Z,EntryToInfo
    POP AF
    CALL GetPlaces
    EX DE,HL
    LDIR
    RET
.endproc

;; Fills a <FileInfo> in from a directory's entry.
;; In: DE = the address of the entry, IX = the <FileInfo>
;; Keeps: HL
.proc EntryToInfo
    PUSH IX
    EX [SP],HL
    PUSH HL
    INC HL
    LD A,[DE]
    CP ENTRY_STARTS_E5
    JR NZ,HaveFirst
    LD A,ENTRY_DELETED
    HaveFirst:
    CALL NameToText
    POP HL
    LD BC,FileInfo::ATTRIBUTES
    ADD HL,BC
    LD A,[DE]
    LD [HL],A
    EX DE,HL
    INC DE
    LD BC,DirectoryEntry::TIME - DirectoryEntry::ATTRIBUTES
    ADD HL,BC
    LD BC,10                            ; the time, date, cluster and size
    LDIR
    POP HL
    RET
.endproc

;; Finds the file for a function that takes a path or a <FileInfo>.
;; In: DE = the address of the path or <FileInfo>
;; Out: zero = set with A = the attributes, or clear with A = the error, HL = the address of the <DriveUnit>, DE = the
;; address of the entry, IX = the address of the <FileInfo>
.proc FindTheFile
    LD [IY+SearchFlags-KernelState],1 << SEARCH_ONLY_BIT
    LD B,ATTRIBUTE_DIRECTORY | ATTRIBUTE_SYSTEM | ATTRIBUTE_HIDDEN
    LD A,[DE]
    INC A
    JR Z,FindOrMakeFile::ByInfo
    JR FindOrMakeFile::ByPath
.endproc

;; Finds a file by its path, or makes it if <SearchFlags> are 0. It returns what <FindTheFile> does.
;; In: DE = the address of the path, B = the attributes
.proc FindOrMakeFile
    LD [IY+SearchFlags-KernelState],0
    ByPath:
    XOR A
    LD IX,OwnFileInfo
    LD C,1 << PATH_SEARCH_BIT
    CALL FindPath
    RET NZ
    OR C
    LD A,DOSERR_IPATH
    RET NZ
    BIT 5,B                             ; <PARSED_WILDCARD_BIT>
    LD A,DOSERR_IFNM
    RET NZ
    LD DE,PathName
    CALL SearchDirectory
    JR Finish
    ByInfo:
    PUSH DE
    POP IX
    CALL GoToInfo
    RET NZ
    BIT VOLUME_BIT,[IX+FileInfo::SEARCH]
    LD A,DOSERR_IATTR
    RET NZ
    XOR A
    Finish:
    OR A
    RET NZ
    PUSH HL
    LD HL,DirectoryEntry::ATTRIBUTES
    ADD HL,DE
    LD A,[HL]
    POP HL
    CP A
    RET
.endproc

;; Goes to the entry of a <FileInfo>, after checking that its disk is in.
;; In: IX = the address of the <FileInfo>
;; Out: A = 0 or the error, zero = set for 0, HL = the address of the <DriveUnit>, DE = the address of the entry; carry
;; = set for a device, with HL = the address of its <DeviceBlock::DRIVER>
;; Keeps: BC
.proc GoToInfo
    PUSH BC
    BIT DEVICE_BIT,[IX+FileInfo::DEVICE_FLAGS]
    JR Z,Skip
    CALL GetDeviceEntry
    POP BC
    XOR A
    SCF
    RET
    Skip:
    CALL GetPlaces
    LDIR
    LD C,[IX+FileInfo::DRIVE]
    LD B,CHECK_SAME_DISK
    CALL CheckDisk
    POP BC
    OR A
    RET NZ
    CALL ReadEntry
    XOR A
    RET
.endproc

;; Gives the entry of a device, with its time and date from the <FileInfo>.
;; In: IX = the address of the <FileInfo>
;; Out: HL = the address of the <DeviceBlock::DRIVER>, DE = the address of the entry
.proc GetDeviceEntry
    LD L,[IX+FileInfo::VOLUME]
    LD H,[IX+FileInfo::VOLUME+1]
    PUSH HL
    LD DE,DeviceBlock::ENTRY - DeviceBlock::DRIVER
    ADD HL,DE
    PUSH HL
    LD DE,DirectoryEntry::TIME
    ADD HL,DE
    EX DE,HL
    PUSH IX
    POP HL
    LD BC,FileInfo::TIME
    ADD HL,BC
    LD BC,4
    LDIR
    POP DE
    POP HL
    RET
.endproc

;; Gives what it takes to copy the place of a <FileInfo> to <EntryPlace>.
;; In: IX = the address of the <FileInfo>
;; Out: HL = the address of its place, DE = <EntryPlace>, BC = the size
.proc GetPlaces
    LD DE,EntryPlace
    PUSH IX
    POP HL
    LD BC,FileInfo::PLACE
    ADD HL,BC
    LD BC,.sizeof(DirectoryPlace)
    RET
.endproc

;; Finds a name in the directory at hand, or makes an entry for it, as <SearchFlags> say.
;; In: DE = the address of the name, HL = the address of the <DriveUnit>, IX = the <FileInfo> with the attributes
;; Out: A = 0 or the error, DE = the address of the entry
.proc SearchDirectory
    BIT SEARCH_ONLY_BIT,[IY+SearchFlags-KernelState]
    JR NZ,HaveName
    PUSH DE
    LD A,[IX+FileInfo::SEARCH]
    AND ATTRIBUTE_DIRECTORY             ; a file may have a device's name
    CALL CheckNewName
    POP DE
    RET NZ
    BIT CREATE_NEW_BIT,[IX+FileInfo::SEARCH]
    JR Z,HaveName
    SET SEARCH_NEW_BIT,[IY+SearchFlags-KernelState]
    HaveName:
    RES CREATE_NEW_BIT,[IX+FileInfo::SEARCH]
    LD [WantedName],DE
    BIT DEVICE_BIT,[IX+FileInfo::DEVICE_FLAGS]
    JR NZ,IsDevice
    CALL FirstEntry
    CALL FindName
    JR SearchOn::Check

    ; A device has its time set to now.
    IsDevice:
    PUSH HL
    LD DE,DeviceBlock::ENTRY - DeviceBlock::DRIVER
    ADD HL,DE
    EX DE,HL
    CALL SetEntryTime
    POP HL
    JP SearchOn::Good
.endproc

;; Goes on with a search after the entry at hand.
;; In: DE = the address of the name, HL = the address of the <DriveUnit>, IX = the <FileInfo> with the attributes
;; Out: A = 0 or the error, DE = the address of the entry
.proc SearchOn
    BIT DEVICE_BIT,[IX+FileInfo::DEVICE_FLAGS]
    LD A,DOSERR_NOFIL
    RET NZ
    SET BUFFERS_MOVED_BIT,[IY+SectorFlags-KernelState]
    LD [WantedName],DE
    Next:
    CALL FindNextName
    Check:
    JR C,Found
    BIT SEARCH_ONLY_BIT,[IY+SearchFlags-KernelState]
    LD A,DOSERR_NOFIL
    CALL Z,GoToFreePlace
    RET NZ
    JR Make                             ; not found: make it
    Found:
    BIT SEARCH_ONLY_BIT,[IY+SearchFlags-KernelState]
    JR Z,Exists
    BIT 3,A                             ; <VOLUME_BIT>
    JR NZ,Good
    AND ATTRIBUTE_DIRECTORY | ATTRIBUTE_SYSTEM | ATTRIBUTE_HIDDEN
    CPL
    OR [IX+FileInfo::SEARCH]
    INC A                               ; every one of these that the entry has is wanted
    JR NZ,Next
    JR Good

    ; There is a file with the new one's name. It goes away unless something speaks against it.
    Exists:
    LD B,A
    BIT SEARCH_NEW_BIT,[IY+SearchFlags-KernelState]
    JR NZ,MayBeFile
    BIT 2,B                             ; <SYSTEM_BIT>
    LD A,DOSERR_SYSX
    JR NZ,Finish
    BIT 4,B                             ; <DIRECTORY_BIT>
    LD A,DOSERR_DIRX
    JR NZ,Finish
    BIT DIRECTORY_BIT,[IX+FileInfo::SEARCH]
    MayBeFile:
    LD A,DOSERR_FILEX
    JR NZ,Finish
    CALL ReadEntry
    XOR A                               ; the clusters go for good
    CALL DeleteEntry
    PUSH AF
    CALL ReadEntry
    POP AF
    OR A
    JR NZ,Finish
    Make:
    LD DE,[WantedName]
    CALL IsDotEntry
    JR NC,NotDot
    OR A
    RET
    NotDot:
    LD BC,0
    BIT DIRECTORY_BIT,[IX+FileInfo::SEARCH]
    JR Z,HaveCluster
    LD A,$FF                            ; cleared
    INC BC                              ; one cluster
    CALL AllocateClusters
    RET NZ
    CALL MakeDotEntries
    HaveCluster:
    CALL ReadEntry
    LD A,ATTRIBUTE_ARCHIVE | ATTRIBUTE_VOLUME
    BIT VOLUME_BIT,[IX+FileInfo::SEARCH]
    JR NZ,SetEntry
    LD A,[IX+FileInfo::SEARCH]
    SET 5,A                             ; <ARCHIVE_BIT>
    BIT 4,A                             ; <DIRECTORY_BIT>
    JR Z,NotVolume
    AND ~(ATTRIBUTE_ARCHIVE | ATTRIBUTE_SYSTEM | ATTRIBUTE_READ_ONLY) & $FF
    NotVolume:
    AND %00111111
    SetEntry:
    PUSH HL
    LD HL,[WantedName]
    CALL SetNewEntry
    POP HL
    Good:
    XOR A
    Finish:
    CP A
    RET
.endproc

;; Makes the entries . and .. of a new directory.
;; In: BC = the directory's cluster, HL = the address of the <DriveUnit>
;; Keeps: BC, DE, HL
.proc MakeDotEntries
    PUSH DE
    LD D,B
    LD E,C
    XOR A                               ; its first sector
    CALL FindClusterSector
    PUSH HL
    EX [SP],IX
    PUSH BC
    LD B,1 << SECTOR_READ_BIT
    CALL GetSector
    POP BC
    PUSH BC
    LD DE,Buffer::DATA
    ADD HL,DE
    EX DE,HL
    LD HL,DotName
    LD A,ATTRIBUTE_DIRECTORY
    CALL SetNewEntry
    LD HL,.sizeof(DirectoryEntry)
    ADD HL,DE
    EX DE,HL
    LD HL,DotDotName
    LD BC,[EntryPlace+DirectoryPlace::DIRECTORY]
    LD A,ATTRIBUTE_DIRECTORY
    CALL SetNewEntry
    POP BC
    EX [SP],IX
    POP HL
    POP DE
    RET
.endproc

;; The name of the directory above.
DotDotName:
    .byte "."

;; The name of the directory itself.
DotName:
    .byte ".          "

;; Fills a new entry in.
;; In: DE = the address of the entry, HL = the address of the name, A = the attributes, BC = the first cluster, $FFFF
;; for the root
;; Keeps: DE
.proc SetNewEntry
    PUSH DE
    PUSH BC
    LD B,A
    LD A,[HL]
    CP ENTRY_DELETED
    JR NZ,HaveFirst
    LD A,ENTRY_STARTS_E5
    HaveFirst:
    LD [DE],A
    LD A,B
    INC HL
    INC DE
    LD BC,10
    LDIR
    CALL MarkChanged
    LD [DE],A
    EX DE,HL
    LD B,.sizeof(DirectoryEntry) - DirectoryEntry::ATTRIBUTES - 1
    Clear:
    INC HL
    LD [HL],C
    DJNZ Clear
    POP DE
    BIT 7,D
    JR Z,SetCluster
    LD D,B                              ; the root is 0 here
    LD E,B
    SetCluster:
    LD BC,(DirectoryEntry::FIRST_CLUSTER + 2 - .sizeof(DirectoryEntry)) & $FFFF
    ADD HL,BC
    LD [HL],D
    DEC HL
    LD [HL],E
    POP DE
.endproc

;; Sets an entry's time and date to now.
;; In: DE = the address of the entry
;; Keeps: BC, DE, HL
.proc SetEntryTime
    PUSH HL
    PUSH BC
    PUSH DE
    LD HL,DirectoryEntry::TIME
    ADD HL,DE
    PUSH HL
    CALL ReadClock
    EX [SP],HL
    LD A,C                              ; the minutes
    ADD A,A
    ADD A,A
    LD C,3
    Shift:
    ADD A,A
    RL B                                ; the hours
    DEC C
    JR NZ,Shift
    SRL E                               ; the seconds, in twos
    ADD A,E
    LD [HL],A
    INC HL
    LD [HL],B
    INC HL
    POP BC                              ; the month and the day
    LD A,B
    OR A
    RRA
    RRA
    RRA
    RRA
    RL D                                ; the year, with the month's highest bit
    ADD A,C
    LD [HL],A
    INC HL
    LD [HL],D
    POP DE
    POP BC
    POP HL
    RET
.endproc

;; Goes on to the next entry with a name.
;; In: HL = the address of the <DriveUnit>, IX = the <FileInfo> with the attributes, WantedName = the address of the
;;   name
;; Out: carry = set with A = the attributes if it is found, else A = 0, DE = the address of the entry
.proc FindNextName
    CALL NextEntry
.endproc

;; Finds the first entry with a name, from the one at hand. The rest is as for <FindNextName>. It returns what
;; <FindNextName> does.
;; In: DE = the address of the entry, carry = set if there is none
.proc FindName
    JR C,NotFound
    PUSH IX
    EX [SP],HL
    LD HL,[WantedName]
    LD A,[IX+FileInfo::SEARCH]
    CALL CompareEntry
    POP HL
    RET C                               ; found
    JR NZ,FindNextName                  ; it has another name
    BIT SEARCH_FREE_BIT,[IY+SearchFlags-KernelState]
    CALL Z,KeepFreePlace
    OR A                                ; 0 when no entries follow
    JR NZ,FindNextName
    NotFound:
    XOR A
    RET
.endproc

;; Keeps the place of the entry at hand in <FreePlace>.
;; Keeps: A, BC, DE, HL
.proc KeepFreePlace
    PUSH HL
    PUSH DE
    PUSH BC
    CALL GetPlaces
    EX DE,HL
    LD DE,FreePlace
    LDIR
    SET SEARCH_FREE_BIT,[IY+SearchFlags-KernelState]
    POP BC
    POP DE
    POP HL
    RET
.endproc

;; Goes to the free entry, or makes the directory longer by a cluster if there is none.
;; In: HL = the address of the <DriveUnit>
;; Out: A = 0 or the error, zero = set for 0
;; Keeps: BC
.proc GoToFreePlace
    PUSH BC
    BIT SEARCH_FREE_BIT,[IY+SearchFlags-KernelState]
    JR Z,NoFree
    PUSH HL
    CALL GetPlaces
    LD HL,FreePlace
    LDIR
    POP HL
    JR Good
    NoFree:
    LD DE,[EntryPlace+DirectoryPlace::CLUSTER]
    BIT 7,D
    LD A,DOSERR_DRFUL                   ; the root can't grow
    JR NZ,Finish
    LD A,$FF                            ; cleared
    LD BC,1
    CALL AllocateClusters
    JR NZ,Finish
    PUSH BC
    CALL WriteLastingFatEntry
    POP BC
    LD [EntryPlace+DirectoryPlace::NEXT],BC
    CALL NextEntry
    Good:
    XOR A
    Finish:
    POP BC
    RET
.endproc

;; Makes the directory of an entry the one at hand.
;; In: DE = the address of the entry
;; Keeps: BC, HL
.proc SetDirectoryFromEntry
    PUSH HL
    LD HL,DirectoryEntry::FIRST_CLUSTER
    ADD HL,DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    POP HL
    LD A,D
    OR E
    JR NZ,SetDirectory                  ; 0 is the root
.endproc

;; Makes the root directory the one at hand.
;; Keeps: BC, HL
.proc SetRootDirectory
    LD DE,$FFFF
.endproc

;; Makes a directory the one at hand.
;; In: DE = its first cluster, $FFFF for the root
;; Out: A = 0
;; Keeps: BC, DE, HL
.proc SetDirectory
    LD [EntryPlace+DirectoryPlace::DIRECTORY],DE
    PUSH HL
    LD HL,[MovedDirectory]
    XOR A
    SBC HL,DE
    JR NZ,Done
    SET SEARCH_LOOP_BIT,[IY+SearchFlags-KernelState]
    Done:
    POP HL
    RET
.endproc

;; Goes to the first entry of the directory at hand.
;; In: HL = the address of the <DriveUnit>
;; Out: DE = the address of the entry, A = its first character, zero = set for 0, carry = set if there is none
;; Keeps: BC, HL
.proc FirstEntry
    LD DE,[EntryPlace+DirectoryPlace::DIRECTORY]
    BIT 7,D
    JR Z,FirstOfCluster
    PUSH BC
    PUSH HL
    LD BC,DriveUnit::LAST_ENTRIES
    ADD HL,BC
    LD C,[HL]
    INC HL
    LD A,[HL]
    INC HL
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    POP HL
    LD B,$FF                            ; no next cluster
    PUSH BC
    PUSH BC
    JR SetPlace
.endproc

;; Reads the entry at hand again, since its sector may not be in the buffer any more.
;; In: HL = the address of the <DriveUnit> or a <DeviceBlock::DRIVER>
;; Out: DE = the address of the entry, A = its first character, zero = set for 0
;; Keeps: BC, HL
.proc ReadEntry
    PUSH HL
    LD DE,DriveUnit::LETTER
    ADD HL,DE
    BIT 7,[HL]                          ; a device, whose flags are in the same place
    EX DE,HL
    INC DE
    POP HL
    JP NZ,GetFirstCharacter
    SET BUFFERS_MOVED_BIT,[IY+SectorFlags-KernelState]
    INC [IY+EntryPlace+DirectoryPlace::LEFT-KernelState]
    PUSH BC
    LD BC,0                             ; the same entry
    JR NextEntry::Go
.endproc

;; Goes on to the next entry.
;; In: DE = the address of the entry, HL = the address of the <DriveUnit>
;; Out: DE = the address of the next one, A = its first character, zero = set for 0, carry = set if there is none
;; Keeps: BC, HL
.proc NextEntry
    PUSH BC
    LD BC,.sizeof(DirectoryEntry)
    Go:
    PUSH HL
    EX DE,HL
    ADD HL,BC
    LD DE,[EntryPlace+DirectoryPlace::SECTOR]
    LD A,[EntryPlace+DirectoryPlace::LEFT]
    DEC A
    JR Z,NextSector
    BIT BUFFERS_MOVED_BIT,[IY+SectorFlags-KernelState]
    JP Z,SetPlace::SetLeft
    JR SetPlace::ReadIt
    NextSector:
    POP HL
    INC DE
    LD A,[EntryPlace+DirectoryPlace::SECTORS]
    DEC A
    JR NZ,SetPlace::WholeSector
    CP [IY+EntryPlace-KernelState]
    JR NZ,SetPlace::SetSectors          ; the root directory's last sector has fewer entries
    LD DE,[EntryPlace+DirectoryPlace::NEXT]
    BIT 7,D
    SCF                                 ; no cluster follows
    POP BC
    RET NZ
.endproc

;; Goes to the first entry of a directory's cluster. It returns what <NextEntry> does.
;; In: DE = the cluster, HL = the address of the <DriveUnit>
.proc FirstOfCluster
    PUSH BC
    PUSH DE
    CALL ReadFatEntry
    LD B,D
    LD C,E
    POP DE
    PUSH DE
    XOR A                               ; its first sector
    CALL FindClusterSector
    PUSH DE
    EX DE,HL
    LD HL,DriveUnit::SECTOR_MASK
    ADD HL,DE
    LD A,[HL]
    INC A
    EX DE,HL
    POP DE
    PUSH BC
    LD C,0
.endproc

;; Goes to the first entry of a sector. It returns what <NextEntry> does.
;; In: A = the sectors left with this one, C = the entries of a last sector, or 0, DE = the sector, HL = the address of
;; the <DriveUnit>, on the stack the next cluster, this cluster and BC
.proc SetPlace
    LD [IY+EntryPlace-KernelState],C
    POP BC
    LD [EntryPlace+DirectoryPlace::NEXT],BC
    POP BC
    LD [EntryPlace+DirectoryPlace::CLUSTER],BC
    WholeSector:
    LD B,SECTOR_SIZE / .sizeof(DirectoryEntry)
    SetSectors:
    OR A
    JR NZ,StoreSectors
    LD B,[IY+EntryPlace-KernelState]
    LD [EntryPlace],A
    INC A
    StoreSectors:
    LD [EntryPlace+DirectoryPlace::SECTORS],A
    LD [EntryPlace+DirectoryPlace::SECTOR],DE
    LD [IY+EntryPlace+DirectoryPlace::ENTRIES-KernelState],B
    LD A,B
    PUSH HL
    ReadIt:
    EX [SP],IX
    PUSH AF
    LD B,1 << SECTOR_READ_BIT
    CALL GetSector
    POP BC
    EX [SP],IX
    LD DE,(Buffer::DATA - .sizeof(DirectoryEntry)) & $FFFF
    ADD HL,DE
    LD A,[EntryPlace+DirectoryPlace::ENTRIES]
    INC A
    SUB B
    LD DE,.sizeof(DirectoryEntry)
    Forward:
    ADD HL,DE
    DEC A
    JR NZ,Forward
    LD A,B
    RES BUFFERS_MOVED_BIT,[IY+SectorFlags-KernelState]
    SetLeft:
    LD [EntryPlace+DirectoryPlace::LEFT],A
    EX DE,HL
    POP HL
    POP BC
.endproc

;; Gives an entry's first character.
;; In: DE = the address of the entry
;; Out: A = the character, zero = set for 0, carry = clear
;; Keeps: BC, DE, HL
.proc GetFirstCharacter
    LD A,[DE]
    OR A
    RET
.endproc
