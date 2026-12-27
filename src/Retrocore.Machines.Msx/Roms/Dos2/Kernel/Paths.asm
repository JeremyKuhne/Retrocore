; retrocore: style=strict

;; Paths: the drive, directories and name that a program gives as text, and the characters of names.
;;
;; <FindPath> reads a path from its start and <FindRest> from its last item on. While they go through it they put the
;; whole path from the root into <WholePath>, and they find the last item's device or its directory, which <EntryPlace>
;; then has. What a path is made of comes back in B: PARSED_ bits.

;; Reads a path, and with <PATH_SEARCH_BIT> goes to the directory of its last item.
;; In: DE = the address of the path, A = the drive for a path without one, 0 for the current one, B = the attributes to
;; look for, C = PATH_ bits, IX = the <FileInfo> to fill in
;; Out: A = 0 or the error, B = PARSED_ bits, C = the first character that isn't in the path, HL = the address of the
;; <DriveUnit> or of a device's <DeviceBlock::DRIVER>, <PathName> = the last item
.proc FindPath
    LD [IX+FileInfo::MARK],$FF
    LD [IX+FileInfo::SEARCH],B
    LD [IY+PathFlags-KernelState],C
    LD [PathText],DE
    OR A
    JR NZ,HaveDrive
    LD A,[CurrentDrive]
    HaveDrive:
    LD D,A
    CALL ParseDrive
    OR A
    JR Z,SetDrive
    CP D
    JR Z,SetDrive
    LD D,A
    BIT PATH_SAME_DRIVE_BIT,[IY+PathFlags-KernelState] ; it is the drive that the path must stay on
    LD A,DOSERR_IDRV
    RET NZ
    SetDrive:
    LD [IX+FileInfo::DRIVE],D
    BIT VOLUME_BIT,[IX+FileInfo::SEARCH]
    JR NZ,FromRoot                      ; a disk's name has no directories, and is always in the root
    CALL NextPathCharacter
    JR Z,Start
    CP '\'
    JR NZ,Start
    SET 0,B                             ; <PARSED_ANY_BIT>
    SET 1,B                             ; <PARSED_DIRECTORY_BIT>
    FromRoot:
    SET PATH_ROOT_BIT,[IY+PathFlags-KernelState]
    XOR A
    Start:
    CALL NZ,LastPathCharacter
    LD DE,[PathText]
    LD [LastItem],DE
    CALL StartWholePath
    BIT VOLUME_BIT,[IX+FileInfo::SEARCH]
    JR Z,NextItem
    LD DE,PathName
    CALL ParseVolumeName
    JR LastDirectory
    NextItem:
    LD DE,PathName
    CALL ParseItem
    CP '\'
    JR NZ,FindLastItem
    SET 1,B                             ; <PARSED_DIRECTORY_BIT>
    CALL NextPathCharacter
    LD DE,[PathText]
    LD [LastItem],DE
    LD DE,PathName
    CALL EnterDirectory
    JR NZ,EndPath
    LD DE,PathName
    CALL AddToWholePath
    JR Z,NextItem
    JR EndPath
.endproc

;; Reads the last item of a path, whose directory is known. It returns what <FindPath> does.
;; In: DE = the address of the item, A = the drive, B = the attributes to look for, C = PATH_ bits, HL = the address of
;; the <DriveUnit>, IX = the <FileInfo> to fill in
.proc FindRest
    LD [IX+FileInfo::MARK],$FF
    LD [IX+FileInfo::SEARCH],B
    LD [IX+FileInfo::DRIVE],A
    LD [IY+PathFlags-KernelState],C
    LD [PathText],DE
    LD [LastItem],DE
    LD B,0
    LD DE,PathName
    CALL ParseItem
.endproc

;; Finishes a path: finds the device or the directory.
.proc FindLastItem
    LD A,B
    AND 1 << PARSED_NAME_BIT | 1 << PARSED_EXTENSION_BIT
    JR NZ,HaveName
    BIT PATH_ANY_NAME_BIT,[IY+PathFlags-KernelState]
    JR Z,HaveName
    PUSH HL
    PUSH BC
    LD HL,AnyName
    LD DE,PathName
    LD BC,11
    LDIR
    POP AF
    OR 1 << PARSED_ANY_BIT | 1 << PARSED_NAME_BIT | 1 << PARSED_EXTENSION_BIT | 1 << PARSED_WILDCARD_BIT
    LD B,A
    POP HL
    HaveName:
    XOR A
    BIT PATH_NO_DEVICES_BIT,[IY+PathFlags-KernelState]
    LD DE,PathName
    CALL Z,FindPathDevice
    OR A
    JR NZ,LastDirectory::HaveDevice
.endproc

;; Goes to the directory of the last item.
.proc LastDirectory
    SET PATH_LAST_BIT,[IY+PathFlags-KernelState]
    LD DE,PathName
    CALL EnterDirectory
    JR NZ,EndPath
    HaveDevice:
    LD [IX+FileInfo::DEVICE_FLAGS],A
    LD DE,PathName
    CALL AddToWholePath
.endproc

;; Ends a path with the character after it.
.proc EndPath
    PUSH AF
    CALL NextPathCharacter
    CALL NZ,LastPathCharacter
    LD C,A
    POP AF
    OR A
    RET
.endproc

;; A name with wildcards that every name fits.
AnyName:
    .byte "???????????"

;; Reads a drive's name, a letter and a colon, if the path starts with one.
;; Out: A = the drive, from 1, or 0, B = 1 << <PARSED_DRIVE_BIT> if there is one, else 0
.proc ParseDrive
    LD [IY+CharacterFlags-KernelState],0
    CALL NextPathCharacter
    JR Z,Done
    BIT KANJI_FIRST_BIT,[IY+CharacterFlags-KernelState]
    JR NZ,NoDrive
    SUB 'A'
    JR C,NoDrive
    CP 26
    JR NC,NoDrive
    INC A
    LD B,A
    CALL NextPathCharacter
    JR Z,NoDrive
    CP ':'
    LD A,B
    LD B,1 << PARSED_DRIVE_BIT
    RET Z
    CALL LastPathCharacter
    NoDrive:
    CALL LastPathCharacter              ; one character back, or two
    Done:
    XOR A
    LD B,A
    RET
.endproc

;; Reads a disk's name.
;; In: DE = the address for its 11 characters, B = the PARSED_ bits so far
;; Out: B = the PARSED_ bits
;; Keeps: HL
.proc ParseVolumeName
    PUSH HL
    EX DE,HL
    LD A,B
    AND 1 << PARSED_ANY_BIT | 1 << PARSED_DIRECTORY_BIT | 1 << PARSED_DRIVE_BIT
    LD B,A
    LD [IY+CharacterFlags-KernelState],1 << VOLUME_NAME_BIT | 1 << NO_CAPITAL_BIT
    LD C,11
    CALL ParsePart
    DEC D
    JR NZ,Done
    SET 3,B                             ; <PARSED_NAME_BIT>
    Done:
    POP HL
    RET
.endproc

;; Reads an item of a path, with an extension or without.
;; In: DE = the address for its 11 characters, B = the PARSED_ bits so far
;; Out: B = the PARSED_ bits, A = the character after it
;; Keeps: HL
.proc ParseItem
    PUSH HL
    EX DE,HL
    LD A,B
    AND 1 << PARSED_ANY_BIT | 1 << PARSED_DIRECTORY_BIT | 1 << PARSED_DRIVE_BIT
    LD B,A
    LD [IY+CharacterFlags-KernelState],0
    LD C,8
    CALL NextPathCharacter
    JR Z,Name
    CP '.'
    JR NZ,NoPoint

    ; The items . and .. are names of their own, if the item ends after them.
    LD D,1                              ; one point
    CALL NextPathCharacter
    JR Z,PutPoints
    BIT NOT_IN_NAME_BIT,[IY+CharacterFlags-KernelState]
    JR Z,OnePoint
    CP '.'
    JR NZ,PutBack
    SET 7,B                             ; <PARSED_DOTS_BIT>
    INC D
    CALL NextPathCharacter
    JR Z,PutPoints
    BIT NOT_IN_NAME_BIT,[IY+CharacterFlags-KernelState]
    JR Z,NotDots
    CP '.'
    JR Z,NotDots
    PutBack:
    CALL LastPathCharacter
    PutPoints:
    LD [HL],'.'
    INC HL
    DEC C
    DEC D
    JR NZ,PutPoints
    SET 6,B                             ; <PARSED_DOT_BIT>
    SET 3,B                             ; <PARSED_NAME_BIT>
    SET 0,B                             ; <PARSED_ANY_BIT>
    JR Name
    NotDots:
    RES 7,B                             ; <PARSED_DOTS_BIT>
    CALL LastPathCharacter
    OnePoint:
    CALL LastPathCharacter
    NoPoint:
    CALL LastPathCharacter
    Name:
    CALL ParsePart
    DEC D
    JR NZ,Skip
    SET 3,B                             ; <PARSED_NAME_BIT>
    Skip:
    CP '.'
    JR NZ,Extension
    SET 4,B                             ; <PARSED_EXTENSION_BIT>
    CALL NextPathCharacter
    Extension:
    LD C,3
    CALL ParsePart
    POP HL
    RET
.endproc

;; Reads the characters of a name or an extension, and fills it up with spaces.
;;
;; Those that don't fit are left out. An asterisk becomes as many question marks as there is room.
;; In: C = the number of places, HL = their address, B = the PARSED_ bits so far
;; Out: D = 1 if there were characters, B = the PARSED_ bits, HL = the address after the places, A = the character after
;;   it
.proc ParsePart
    LD D,0
    INC C
    CALL NextPathCharacter
    JR Z,Fill
    CALL LastPathCharacter
    CP ' '
    JR Z,Fill
    DEC C
    Full:
    INC C
    Next:
    CALL NextPathCharacter
    JR Z,Fill
    BIT KANJI_FIRST_BIT,[IY+CharacterFlags-KernelState] ; the first byte of a Kanji needs two places
    JR Z,Check
    DEC C
    DEC C
    JR NZ,KanjiFits
    LD A,' '
    KanjiFits:
    INC C
    INC C
    Check:
    BIT NOT_IN_NAME_BIT,[IY+CharacterFlags-KernelState]
    JR NZ,End
    BIT VOLUME_NAME_BIT,[IY+CharacterFlags-KernelState]
    JR NZ,Store
    BIT KANJI_SECOND_BIT,[IY+CharacterFlags-KernelState]
    JR NZ,Store
    CP '*'
    JR Z,Asterisk
    CP '?'
    JR NZ,Store
    Wildcard:
    SET 5,B                             ; <PARSED_WILDCARD_BIT>
    Store:
    SET 0,B                             ; <PARSED_ANY_BIT>
    LD D,1
    DEC C
    JR Z,Full
    LD [HL],A
    INC HL
    JR Next
    Asterisk:
    LD A,C
    NextMark:
    LD C,A
    DEC A
    JR Z,Wildcard
    LD [HL],'?'
    INC HL
    JR NextMark
    End:
    CALL LastPathCharacter
    Fill:
    DEC C
    RET Z
    LD [HL],' '
    INC HL
    JR Fill
.endproc

;; Goes to the directory that an item names, if the disk is searched.
;;
;; For the first item it checks the disk and starts from the current directory or the root. For the last one it goes on
;; only if that must be a directory itself, as for <ChangeDirectory>.
;; In: DE = the address of the item's 11 characters, B = its PARSED_ bits, HL = the address of the <DriveUnit>
;; Out: A = 0 or the error, zero = set for 0
;; Keeps: BC
.proc EnterDirectory
    XOR A
    BIT PATH_SEARCH_BIT,[IY+PathFlags-KernelState]
    RET Z
    PUSH DE
    BIT PATH_CHECKED_BIT,[IY+PathFlags-KernelState]
    SET PATH_CHECKED_BIT,[IY+PathFlags-KernelState]
    CALL Z,StartPath
    POP DE
    OR A
    RET NZ
    BIT PATH_LAST_BIT,[IY+PathFlags-KernelState]
    JR Z,Search
    BIT PATH_NO_DEVICES_BIT,[IY+PathFlags-KernelState]
    RET Z
    LD A,B
    AND 1 << PARSED_NAME_BIT | 1 << PARSED_EXTENSION_BIT
    RET Z
    Search:
    CALL EnterItem
    OR A
    RET
.endproc

;; Looks for a device with an item's name.
;; In: DE = the address of the item, HL = the address of the <DriveUnit>
;; Out: A = the device's flags and HL = the address of its <DeviceBlock::DRIVER>, or A = 0 and HL kept
;; Keeps: BC, DE
.proc FindPathDevice
    PUSH BC
    PUSH HL
    CALL FindDevice
    LD A,0
    JR NC,Done
    POP AF                              ; the device's address, in place of the unit's
    LD [IX+FileInfo::VOLUME],L
    LD [IX+FileInfo::VOLUME+1],H
    PUSH HL
    LD BC,0
    ADD HL,BC
    LD C,[HL]
    INC HL
    LD B,[HL]
    LD [IX+FileInfo::VOLUME+2],C
    LD [IX+FileInfo::VOLUME+3],B
    LD BC,DeviceBlock::FLAGS - DeviceBlock::DRIVER - 1
    ADD HL,BC
    LD A,[HL]
    Done:
    POP HL
    POP BC
    RET
.endproc

;; Checks the disk, and goes to the root or the current directory.
;;
;; If the disk was changed the current directory's cluster isn't known any more. Then the directories of its path are
;; looked for, and if one is missing, the root becomes the current directory.
;; Out: A = 0 or the error, HL = the address of the <DriveUnit>
;; Keeps: BC
.proc StartPath
    PUSH BC
    LD C,[IX+FileInfo::DRIVE]
    LD B,CHECK_ANY_DISK
    CALL CheckDisk
    POP BC
    OR A
    RET NZ
    PUSH BC
    PUSH HL
    BIT PATH_ROOT_BIT,[IY+PathFlags-KernelState]
    JR NZ,HaveStart
    LD DE,DriveUnit::DIRECTORY
    ADD HL,DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    BIT 7,D                             ; the root
    JR NZ,HaveStart
    LD BC,[PathText]
    PUSH BC
    PUSH HL
    LD A,D
    OR E
    JR Z,LookFor
    RES PATH_SEARCH_BIT,[IY+PathFlags-KernelState] ; its cluster is known, and only <WholePath> is needed
    LookFor:
    INC HL                              ; the path
    LD [PathText],HL
    LD BC,-DriveUnit::PATH & $FFFF
    ADD HL,BC
    PUSH DE
    CALL StartFromRoot
    POP DE
    LD B,0
    NextItem:
    PUSH DE
    LD DE,DirectoryName
    CALL ParseItem
    BIT PATH_SEARCH_BIT,[IY+PathFlags-KernelState]
    JR Z,AddItem
    LD DE,DirectoryName
    CALL EnterItem
    OR A
    JR NZ,Failed
    POP AF                              ; the cluster
    PUSH DE
    AddItem:
    LD DE,DirectoryName
    CALL AddToWholePath
    JR NZ,Failed
    POP DE
    CALL NextPathCharacter
    JR NZ,NextItem
    JR SetCluster                       ; the path is done
    Failed:
    POP DE
    LD DE,$FFFF                         ; go back to the root
    SetCluster:
    POP HL
    LD [HL],D
    DEC HL
    LD [HL],E
    POP BC
    LD [PathText],BC
    SET PATH_SEARCH_BIT,[IY+PathFlags-KernelState]
    BIT 7,D
    JR Z,HaveStart
    INC HL
    INC HL
    LD [HL],0                           ; the path is empty now
    HaveStart:
    POP HL
    POP BC
    JR NZ,StartFromRoot
    CALL SetDirectory
    RET
.endproc

;; Goes to the root directory, with an empty <WholePath>.
.proc StartFromRoot
    CALL StartWholePath
    CALL SetRootDirectory
    RET
.endproc

;; Looks for a directory in the directory at hand, and goes to it.
;; In: DE = the address of the item, B = its PARSED_ bits, HL = the address of the <DriveUnit>
;; Out: A = 0 or the error
;; Keeps: BC
.proc EnterItem
    LD A,DOSERR_IPATH
    BIT 3,B                             ; <PARSED_NAME_BIT>
    RET Z
    BIT 5,B                             ; <PARSED_WILDCARD_BIT>
    RET NZ
    PUSH DE
    CALL FirstEntry
    Check:
    JR Z,NotFound                       ; no entries follow
    EX [SP],HL
    PUSH HL
    PUSH BC
    XOR A                               ; no disk's name
    CALL CompareEntry
    POP BC
    POP HL
    EX [SP],HL
    JR NC,Next
    BIT 4,A                             ; <DIRECTORY_BIT>
    JR NZ,Found
    Next:
    CALL NextEntry
    JR NC,Check
    NotFound:
    POP DE
    LD A,DOSERR_NODIR
    RET
    Found:
    POP AF
    CALL SetDirectoryFromEntry
    RET
.endproc

;; Compares a directory's entry with a name, in which question marks stand for any character.
;; In: DE = the address of the entry, HL = the address of the name, A = <ATTRIBUTE_VOLUME> to look for a disk's name,
;; else without that bit
;; Out: carry = set with A = the attributes if it is the one, else zero = set for a free entry, with A = 0 if none
;;   follow
;; Keeps: DE
.proc CompareEntry
    AND ATTRIBUTE_VOLUME
    LD C,A
    LD A,[DE]
    OR A
    RET Z
    CP ENTRY_DELETED
    RET Z
    PUSH DE
    LD B,11
    CP ENTRY_STARTS_E5
    JR NZ,Next
    LD A,ENTRY_DELETED
    Next:
    PUSH AF
    LD A,[HL]
    CALL Capitalize
    POP AF
    BIT 3,C                             ; any disk's name will do
    JR NZ,Same
    SUB [HL]
    JR Z,Same
    BIT 2,C                             ; the second byte of a Kanji isn't a question mark
    JR NZ,Differs
    LD A,[HL]
    SUB '?'
    JR NZ,Differs
    Same:
    INC HL
    INC DE
    LD A,[DE]
    DJNZ Next
    EX DE,HL
    LD A,C
    XOR [HL]
    AND ATTRIBUTE_VOLUME
    JR NZ,Differs
    LD A,[HL]
    SCF
    .byte $06                          ; `ld b`, which skips the next instruction
    Differs:
    OR A
    POP DE
    RET
.endproc

;; Fills in a name's question marks from another name.
;; In: HL = the address of the name, DE = the address of the other, BC = the address for the result, of 11 characters
;;   each
;; Out: BC = the address after the result
.proc FillPattern
    PUSH BC
    EX [SP],IX
    LD BC,11 << 8
    LD A,[DE]
    CP ENTRY_STARTS_E5
    JR NZ,Next
    LD A,ENTRY_DELETED
    Next:
    PUSH DE
    LD D,A
    LD A,[HL]
    CALL Capitalize
    BIT 2,C
    JR NZ,Store
    CP '?'
    JR NZ,Store
    LD A,D
    Store:
    LD [IX+0],A
    POP DE
    INC DE
    INC HL
    INC IX
    LD A,[DE]
    DJNZ Next
    EX [SP],IX
    POP BC
    RET
.endproc

;; Checks whether a file may have a name.
;; In: DE = the address of the name, A = 0 to allow the names of devices, IX = the <FileInfo> with the attributes
;; Out: A = 0 or the error, zero = set for 0
;; Keeps: HL
.proc CheckNewName
    PUSH AF
    CALL IsDotEntry                     ; the names . and .. are fine here
    POP BC
    JR NC,NotDot
    XOR A
    RET
    NotDot:
    PUSH HL
    PUSH DE
    LD A,B
    OR A
    CALL NZ,FindDevice
    POP HL
    LD A,DOSERR_IDEV
    JR C,Done
    LD BC,11 << 8 | 1 << VOLUME_NAME_BIT | 1 << NO_CAPITAL_BIT
    BIT VOLUME_BIT,[IX+FileInfo::SEARCH]
    JR NZ,CheckRest
    LD BC,8 << 8
    LD A,' '
    CALL CheckPart
    JR NZ,Done
    LD BC,3 << 8
    CheckRest:
    XOR A
    CALL CheckPart
    Done:
    POP HL
    OR A
    RET
.endproc

;; Checks the characters of a name or an extension.
;; In: HL = the address of the part, B = its length, C = NO_CAPITAL_ and VOLUME_NAME_ bits, A = a character that it
;; can't start with
;; Out: A = 0 or <DOSERR_IFNM>, zero = set for 0, HL = the address after the part
.proc CheckPart
    CP [HL]
    JR Z,Bad
    Next:
    LD A,[HL]
    CALL Capitalize
    LD [HL],A
    INC HL
    BIT 4,C
    JR NZ,CheckSpaces
    BIT 2,C
    JR NZ,Fine
    BIT 3,C
    JR NZ,Fine
    CP '?'
    JR Z,Bad
    CP '*'
    JR Z,Bad
    Fine:
    DJNZ Next
    JR Good
    NextSpace:
    LD A,[HL]
    INC HL
    CheckSpaces:
    CP ' '                              ; after the name's end there are only spaces
    JR NZ,Bad
    DJNZ NextSpace
    Good:
    XOR A
    RET
    Bad:
    LD A,DOSERR_IFNM
    OR A
    RET
.endproc

;; Looks for a device by the first 8 characters of a name.
;; In: DE = the address of the name
;; Out: carry = set and HL = the address of its <DeviceBlock::DRIVER>, or carry = clear if there is none
;; Keeps: DE
.proc FindDevice
    LD HL,[Devices]
    PUSH HL
    NextDevice:
    POP HL
    LD A,H
    OR L
    RET Z
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC HL
    PUSH BC
    PUSH HL
    PUSH DE
    LD BC,DeviceBlock::ENTRY - DeviceBlock::DRIVER
    ADD HL,BC
    LD B,8
    Compare:
    LD A,[DE]
    CP [HL]
    JR NZ,Compared
    INC DE
    INC HL
    DJNZ Compare
    Compared:
    POP DE
    POP HL
    JR NZ,NextDevice
    POP BC
    SCF
    RET
.endproc

;; Empties <WholePath>.
;; Out: A = 0
.proc StartWholePath
    PUSH HL
    LD HL,WholePathEnd
    LD [HL],PATH_END
    LD HL,WholePath - 1
    LD [HL],0
    INC HL
    LD [PathPlace],HL
    POP HL
    LD [IY+PathTooLong-KernelState],0
.endproc

;; Puts the end after <WholePath>.
;; Out: A = 0 or <DOSERR_PLONG>, zero = set for 0
;; Keeps: HL
.proc EndWholePath
    PUSH HL
    LD A,PATH_END
    LD HL,[PathPlace]
    CP [HL]
    JR Z,Finish
    LD [HL],0
    INC HL
    CP [HL]
    JR Z,Fits
    LD [HL],0
    Fits:
    LD A,(PATH_END - DOSERR_PLONG) & $FF
    Finish:
    ADD A,DOSERR_PLONG - PATH_END
    POP HL
    RET
.endproc

;; Adds an item to <WholePath>, or takes the last one away for the item `..`.
;; In: DE = the address of the item, B = its PARSED_ bits, IX = the <FileInfo> with the attributes
;; Out: A = 0 or the error, zero = set for 0
;; Keeps: BC, HL
.proc AddToWholePath
    PUSH BC
    PUSH HL
    LD HL,[PathPlace]
    LD A,B
    AND 1 << PARSED_NAME_BIT | 1 << PARSED_EXTENSION_BIT
    JR Z,Finish
    BIT 6,B                             ; <PARSED_DOT_BIT>
    JR Z,Add
    BIT 7,B                             ; <PARSED_DOTS_BIT>
    JR Z,SetEnd
    Back:
    DEC HL
    LD A,[HL]
    CP PATH_SEPARATOR
    JR Z,SetEnd
    OR A
    JR NZ,Back
    LD A,DOSERR_IPATH                   ; there is none before the root
    JR TooLong
    Add:
    PUSH HL
    LD HL,NameText
    PUSH HL
    LD [HL],PATH_SEPARATOR
    INC HL
    LD A,[DE]
    CALL NameToText
    POP DE
    POP HL
    Copy:
    LD A,[HL]
    CP PATH_END
    LD A,DOSERR_PLONG
    JR Z,TooLong
    LD A,[DE]
    LD [HL],A
    INC HL
    INC DE
    OR A
    JR NZ,Copy
    DEC HL
    SetEnd:
    LD [PathPlace],HL
    CALL EndWholePath
    JR Z,Finish
    TooLong:
    LD [IY+PathTooLong-KernelState],$FF
    Finish:
    POP HL
    POP BC
    BIT PATH_TOO_LONG_BIT,[IY+PathFlags-KernelState]
    JR Z,Done
    XOR A
    Done:
    OR A
    RET
.endproc

;; Makes the text of a name, with its point.
;; In: A = the name's first character, DE = the address of the name, HL = the address for the text, of 13 bytes, IX =
;; the <FileInfo> with the attributes
;; Out: DE = the address after the name
;; Keeps: BC
.proc NameToText
    PUSH BC
    PUSH HL
    LD B,13
    Clear:
    LD [HL],0
    INC HL
    DJNZ Clear
    POP HL
    LD BC,11 << 8 | 1 << VOLUME_NAME_BIT | 1 << NO_CAPITAL_BIT
    BIT VOLUME_BIT,[IX+FileInfo::SEARCH]
    JR NZ,LastPart
    LD BC,8 << 8
    CALL PartToText
    LD [HL],'.'
    INC HL
    LD A,[DE]
    LD BC,3 << 8
    LastPart:
    CALL PartToText
    BIT 7,C                             ; there is an extension
    JR NZ,Done
    BIT 0,C                             ; a disk's name has no point to remove
    JR NZ,Done
    DEC HL
    LD [HL],0
    Done:
    POP BC
    RET
.endproc

;; Copies the characters of a name or an extension, without its spaces unless it is a disk's name.
;; In: A = the first character, DE = its address, HL = the address for the text, B = the number of characters, C =
;; NO_CAPITAL_ and VOLUME_NAME_ bits
;; Out: C = bit 7 set if there were any, A = the character after them, DE = its address, HL = the address after the text
.proc PartToText
    INC DE
    CALL Capitalize
    BIT 2,C
    JR NZ,Store                         ; the second byte of a Kanji can be a space
    BIT 3,C
    JR NZ,Store
    CP ' '
    JR Z,Next
    Store:
    SET 7,C
    LD [HL],A
    INC HL
    Next:
    LD A,[DE]
    DJNZ PartToText
    RET
.endproc

;; Reads the next character of a path.
;; Out: A = the character, as a capital unless <CharacterFlags> say not to or it is part of a Kanji, or 0 at the end,
;;   zero = set for 0
;; Keeps: BC, DE, HL
.proc NextPathCharacter
    PUSH HL
    LD HL,[PathText]
    LD A,[HL]
    OR A
    JR Z,HaveIt
    INC HL
    LD [PathText],HL
    HaveIt:
    POP HL
    PUSH BC
    LD C,[IY+CharacterFlags-KernelState]
    CALL Capitalize
    LD [IY+CharacterFlags-KernelState],C
    POP BC
    OR A
    RET
.endproc

;; Goes back by a character of a path.
;; Keeps: AF, BC, DE, HL
.proc LastPathCharacter
    PUSH HL
    LD HL,[PathText]
    DEC HL
    LD [PathText],HL
    RES KANJI_FIRST_BIT,[IY+CharacterFlags-KernelState]
    RES KANJI_SECOND_BIT,[IY+CharacterFlags-KernelState]
    POP HL
    RET
.endproc

;; Makes a character a capital, unless it is a part of a Kanji, and tells whether a name can have it.
;; In: A = the character, C = the <CharacterFlags>
;; Out: A = the character, C = the flags after it, zero = set for 0
;; Keeps: DE, HL
.proc Capitalize
    RES 4,C
    SET 2,C
    BIT 1,C                             ; is it a second byte?
    RES 1,C
    JR NZ,Finish
    RES 2,C
    SET 1,C
    CALL IsKanjiFirst
    JR C,Finish
    RES 1,C
    BIT 0,C
    CALL Z,MakeCapital
    BIT 3,C
    CALL EndsName
    JR NC,Finish
    SET 4,C
    Finish:
    OR A
    RET NZ
    SET 4,C                             ; a 0 ends a name
    RET
.endproc

;; Tells whether a character is the first byte of a Kanji.
;; In: A = the character
;; Out: carry = set if it is, A = the character
;; Keeps: BC, DE, HL
.proc IsKanjiFirst
    CALL HookKanji
    PUSH HL
    LD HL,KanjiRanges
    CP [HL]
    INC HL
    JR C,SecondRange
    CP [HL]
    JR C,Yes
    SecondRange:
    INC HL
    CP [HL]
    JR C,No
    INC HL
    CP [HL]
    JR NC,No
    Yes:
    OR A
    SCF
    POP HL
    RET
    No:
    OR A
    POP HL
    RET
.endproc

;; Gives the capital letter for a character.
;; In: A = the character
;; Out: A = the capital
;; Keeps: BC, DE, HL
.proc MakeCapital
    PUSH HL
    LD HL,CapitalLetters
    CALL HookCapital
    PUSH BC
    LD B,0
    LD C,A
    ADD HL,BC
    LD A,[HL]
    POP BC
    POP HL
    RET
.endproc

;; Tells whether a character ends a name.
;; In: A = the character, zero = clear for a disk's name, set for a file's
;; Out: carry = set if it does
;; Keeps: A, BC, DE, HL
.proc EndsName
    PUSH HL
    PUSH BC
    LD BC,NameEndsEnd - NameEnds
    LD HL,NameEnds
    JR Z,Look
    LD BC,6
    Look:
    CP ' '
    JR C,Yes
    CPIR
    JR NZ,Done
    Yes:
    SCF
    Done:
    POP BC
    POP HL
    RET
.endproc

;; The characters that can't be in a file's name. Only the first six can't be in a disk's.
NameEnds:
    .byte $7F, "|<>/", $FF
    .byte " :;.,=+\", $22, "[]"
NameEndsEnd:
