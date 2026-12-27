; retrocore: style=strict

;; The +3's statement CAT, for disks.

;; The statement CAT: lists a disk's files with their sizes, and how much room is left. With EXP it shows the attributes
;; and the files with `S` too. A stream can come before the name.
;;
;; <FunctionArguments> has the drive's letter meanwhile, or 0 for the usual one.
;; Errors: Nonsense in BASIC, Integer out of range, Invalid stream, for the tape BREAK - CONT repeats, or an error of
;; +3DOS
.proc CatStatement
    LD HL,MachineFlags
    RES CAT_EXPANDED,[HL]
    CallBasic Basic48::SelectStream
    JR C,NoStream                       ; no stream was given
    LD HL,[TextPointer]
    LD A,[HL]
    CP ','
    JR Z,Comma
    CP Control::ENTER
    JR Z,NoName
    CP ':'
    JR Z,NoName
    CP Token::EXP
    JR Z,NoName
    CALL RaiseError
    .byte ErrorCode::NONSENSE
    Comma:
    RST $20
    JR GetName
    NoStream:
    LD A,SCREEN_STREAM
    BIT RUNNING,[IY+Flags-ErrorNumber]
    JR Z,ChannelOpen
    CallBasic Basic48::OpenChannel
    ChannelOpen:
    LD HL,[TextPointer]
    LD A,[HL]
    CP Control::ENTER
    JR Z,NoName
    CP ':'
    JR Z,NoName
    CP Token::EXP
    JR Z,NoName
    GetName:
    CallBasic Basic48::GetString
    CallBasic Basic48::Restart18
    CP Token::EXP
    JR NZ,NameRead
    LD HL,MachineFlags
    SET CAT_EXPANDED,[HL]
    CallBasic Basic48::Restart20
    NameRead:
    CALL EndOfStatement
    CallBasic Basic48::PopFive

    ; The drive's letter, if there is one, for the room that is left.
    PUSH BC                             ; the name's length, and its address
    PUSH DE
    POP HL
    LD A,':'
    CPIR
    JR NZ,NoDrive                       ; there is none
    DEC HL
    DEC HL
    LD A,[HL]
    AND ~(1<<CASE_BIT) & $FF
    LD [FunctionArguments],A
    JR HaveDrive
    NoDrive:
    LD A,0
    LD [FunctionArguments],A
    HaveDrive:
    POP BC
    JR HaveName
    NoName:
    CallBasic Basic48::Restart18
    CP Token::EXP
    JR NZ,AllFiles
    LD HL,MachineFlags
    SET CAT_EXPANDED,[HL]
    CallBasic Basic48::Restart20
    AllFiles:
    CALL EndOfStatement
    LD BC,0                             ; no name: all of the files
    LD A,0
    LD [FunctionArguments],A
    HaveName:
    LD A,C
    DEC A
    DEC A
    OR B
    JR NZ,FromDisk                      ; it isn't two characters long
    INC DE
    LD A,[DE]
    DEC DE
    CP ':'
    JR NZ,FromDisk
    LD A,[DE]
    AND ~(1<<CASE_BIT) & $FF
    CP 'T'
    JR NZ,FromDisk
    JP CatalogTape
    FromDisk:
    LD HL,NameBuffer
    EX DE,HL
    PUSH BC
    LD A,B
    OR C
    JR Z,HaveCopy
    CALL CopyToPage7
    HaveCopy:
    POP BC
    LD HL,NameBuffer
    ADD HL,BC
    CALL UseEditorStack
    LD [HL],DOS_NAME_END

    ; The first entry is 0 but for its last byte, for +3DOS to start at the beginning.
    LD HL,DiskBuffer
    LD DE,DiskBuffer+1
    LD BC,CATALOG_ENTRY_SIZE-2
    LD [HL],0
    LDIR
    ReadEntries:
    LD B,CATALOG_ENTRIES
    LD C,0                              ; without the files that have `S`
    LD HL,MachineFlags
    BIT CAT_EXPANDED,[HL]
    JR Z,HaveFilter
    LD C,1                              ; with them
    HaveFilter:
    LD DE,DiskBuffer
    LD HL,NameBuffer
    CALL UseDosStack
    CallDos Dos::ReadCatalog
    CALL LeaveDosStack
    JP NC,Error
    LD HL,DiskBuffer+CATALOG_ENTRY_SIZE
    DEC B                               ; B = how many it found
    LD A,B
    OR A
    JR NZ,ShowEntries
    JP NoFiles
    Error:
    CP DOS_NO_FILE
    JP Z,NoFiles
    CALL UseBasicStack
    CALL RaiseDiskError
    .byte DiskError::FROM_DOS
    ShowEntries:
    PUSH BC
    NextEntry:
    PUSH AF                             ; A = how many are left
    LD B,8                              ; the name
    NextNameCharacter:
    LD A,[HL]
    AND $7F
    CALL UseBasicStack
    CallBasic Basic48::Restart10
    CALL UseEditorStack
    INC HL
    DJNZ NextNameCharacter
    CALL UseBasicStack
    LD A,'.'
    CallBasic Basic48::Restart10
    XOR A                               ; the attributes that it has, each one bit higher than its constant
    LD [PassedError],A
    LD B,3                              ; the rest of the name, with the attributes in the top bits
    NextTypeCharacter:
    CALL UseEditorStack
    LD A,[HL]
    BIT 7,A
    JR Z,ShowCharacter
    PUSH AF
    PUSH HL
    LD HL,PassedError
    LD A,B
    CP 3
    JR NZ,NotFirst
    SET ATTRIBUTE_PROTECTED+1,[HL]
    JR BitSet
    NotFirst:
    CP 2
    JR NZ,NotSecond
    SET ATTRIBUTE_SYSTEM+1,[HL]
    JR BitSet
    NotSecond:
    SET ATTRIBUTE_ARCHIVE+1,[HL]
    BitSet:
    POP HL
    POP AF
    AND $7F
    ShowCharacter:
    CALL UseBasicStack
    CallBasic Basic48::Restart10
    INC HL
    DJNZ NextTypeCharacter
    PUSH HL
    LD HL,MachineFlags
    BIT CAT_EXPANDED,[HL]
    POP HL
    JR Z,ShowSize
    LD A,[PassedError]
    PUSH HL
    LD HL,FiveSpacesText
    BIT ATTRIBUTE_PROTECTED+1,A
    JR Z,ShowProtected
    LD HL,ProtectedText
    ShowProtected:
    PUSH AF
    CALL PrintZeroText
    POP AF
    LD HL,FourSpacesText
    BIT ATTRIBUTE_SYSTEM+1,A
    JR Z,ShowSystem
    LD HL,SystemText
    ShowSystem:
    PUSH AF
    CALL PrintZeroText
    POP AF
    LD HL,FourSpacesText
    BIT ATTRIBUTE_ARCHIVE+1,A
    JR Z,ShowArchive
    LD HL,ArchiveText
    ShowArchive:
    CALL PrintZeroText
    POP HL
    ShowSize:
    LD A,' '
    CallBasic Basic48::Restart10
    PUSH HL
    CALL UseEditorStack
    LD A,[HL]
    INC HL
    LD H,[HL]
    INC HL
    CALL UseBasicStack
    LD L,A
    LD E,' '                            ; spaces before it
    CALL PrintThreeDigits
    POP HL
    INC HL
    INC HL
    LD A,'K'
    CallBasic Basic48::Restart10
    CALL PrintNewLine
    CALL UseEditorStack
    POP AF                              ; A = how many are left
    DEC A
    JP NZ,NextEntry
    POP BC                              ; B = how many it found, without the first one
    LD A,B
    SUB CATALOG_ENTRIES                 ; carry = always set, as B is 63 at most: CAT shows no more files than that
    JR C,AtEnd

    ; The last entry is the first one of the next time.
    LD HL,DiskBuffer+(CATALOG_ENTRIES-1)*CATALOG_ENTRY_SIZE
    LD DE,DiskBuffer
    LD BC,CATALOG_ENTRY_SIZE
    LDIR
    JP ReadEntries
    AtEnd:
    CALL UseBasicStack
    CALL PrintNewLine
    CALL UseEditorStack
    ShowRoom:
    LD A,[FunctionArguments]
    OR A
    JR NZ,HaveLetter
    LD A,$FF                            ; the usual drive
    CALL UseDosStack
    CallDos Dos::SetDrive
    CALL LeaveDosStack
    JP NC,Error
    HaveLetter:
    CALL UseDosStack
    CallDos Dos::GetFreeSpace
    CALL LeaveDosStack
    JP NC,Error
    CALL UseBasicStack
    LD E,' '
    CALL PrintThreeDigits
    LD HL,KFreeText
    CALL PrintZeroText
    CALL PrintNewLine
    RET
    NoFiles:
    CALL UseBasicStack
    LD HL,NoFilesText
    CALL PrintZeroText
    CALL UseEditorStack
    JP ShowRoom
.endproc

;; What comes after the free room.
KFreeText:
    .byte "K free",Control::ENTER
    .byte 0

;; What CAT shows for a disk without files.
NoFilesText:
    .byte "No files found",Control::ENTER
    .byte Control::ENTER
    .byte 0

;; Prints a text up to a 0.
;; In: HL = the text
;; Out: HL = the 0
.proc PrintZeroText
    LD A,[HL]
    OR A
    RET Z
    CallBasic Basic48::Restart10
    INC HL
    JR PrintZeroText
.endproc

;; Goes to a new line.
.proc PrintNewLine
    LD A,Control::ENTER
    CallBasic Basic48::Restart10
    RET
.endproc

;; Prints a number in five digits. Nothing comes here.
.proc PrintFiveDigits
    PUSH HL
    LD BC,-10000 & $FFFF
    CallBasic Basic48::PrintPlace
    LD BC,-1000 & $FFFF
    CallBasic Basic48::PrintPlace
    JR PrintThreeDigits::FromHundreds
.endproc

;; Prints a number up to 999 in three digits.
;; In: HL = the number; E = what comes in place of zeros at its start, or $FF for nothing
;; Keeps: HL
.proc PrintThreeDigits
    PUSH HL
    FromHundreds:
    LD BC,-100 & $FFFF
    CallBasic Basic48::PrintPlace
    LD C,<-10
    CallBasic Basic48::PrintPlace
    LD A,L
    CallBasic Basic48::PrintDigit
    POP HL
    RET
.endproc

;; What comes in place of the attribute `P`: this space, and the four of <FourSpacesText>, as no 0 is between them.
FiveSpacesText:
    .byte ' '

;; What comes in place of the attributes `S` and `A`.
FourSpacesText:
    .byte "    ",0

;; The attribute `P`: the file can't be changed.
ProtectedText:
    .byte " PROT",0

;; The attribute `S`: CAT shows the file only with EXP.
SystemText:
    .byte " SYS",0

;; The attribute `A`.
ArchiveText:
    .byte " ARC",0
