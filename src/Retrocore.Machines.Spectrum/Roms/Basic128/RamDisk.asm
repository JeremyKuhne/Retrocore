; retrocore: style=strict

;; The RAM disk: SAVE, LOAD, VERIFY, MERGE, CAT and ERASE with a `!`.
;;
;; The files are one after another in pages 1, 3, 4, 6 and 7. The directory is in page 7 as well: its entries, each a
;; <DiskEntry>, go down from <FIRST_DISK_ENTRY>. After the last file's comes one that says only where the next file
;; goes. The numbers of the pages here are those of <DiskPages>, in the order in which files fill them.

;; Saves a file.
;; In: HL = where the data is; <FileType> = the header; <FileName> = the name
;; Errors: File already exists, Out of memory
.proc SaveToDisk
    LD [OtherStack],SP
    LD SP,EditorStack
    CALL MakeDiskEntry
    LD BC,[FileLength]
    LD HL,-.sizeof(FileHeader) & $FFFF
    OR $FF                              ; A = $FF, carry = clear: AHL = less than 0
    SBC HL,BC
    CALL ChangeDiskSpace
    LD BC,.sizeof(FileHeader)
    LD HL,FileType
    CALL WriteToDisk
    LD HL,[FileStart]
    LD BC,[FileLength]
    CALL WriteToDisk
    CALL CloseDiskFile
    LD A,DISK_NONE
    CALL SelectDiskPage
    LD SP,[OtherStack]
    RET
.endproc

;; The statement CAT, for the RAM disk only.
;; Errors: Nonsense in BASIC
.proc CatStatement
    CallBasic Basic48::Restart18
    CP '!'
    JP NZ,GetNumber::Nonsense
    CallBasic Basic48::Restart20
    CALL EndOfStatement
    LD A,SCREEN_STREAM
    CallBasic Basic48::OpenChannel
    LD [OtherStack],SP
    LD SP,EditorStack
    CALL ListDisk
    LD A,DISK_NONE
    CALL SelectDiskPage
    LD SP,[OtherStack]
    RET
.endproc

;; The statement ERASE, for the RAM disk only.
;; Errors: File does not exist, Invalid name, Nonsense in BASIC
.proc EraseStatement
    CallBasic Basic48::Restart18
    CP '!'
    JP NZ,GetNumber::Nonsense
    CALL GetFileName
    CALL EndOfStatement
    LD [OtherStack],SP
    LD SP,EditorStack
    CALL EraseDiskFile
    LD A,DISK_NONE
    CALL SelectDiskPage
    LD SP,[OtherStack]
    RET
.endproc

;; Opens a file for reading, and reads its header.
;; In: <FileName> = the name
;; Out: IX = the file's entry; <FileType> = the header
;; Errors: File does not exist
.proc OpenDiskFile
    LD [OtherStack],SP
    LD SP,EditorStack
    CALL StartReading
    LD HL,FileType
    LD BC,.sizeof(FileHeader)
    CALL ReadFromDisk
    LD A,DISK_NONE
    CALL SelectDiskPage
    LD SP,[OtherStack]
    RET
.endproc

;; Reads a file's data, and closes it.
;; In: DE = how many bytes; HL = where they go; IX = the file's entry
.proc ReadAndCloseFile
    LD [OtherStack],SP
    LD SP,EditorStack
    LD B,D
    LD C,E
    CALL ReadFromDisk
    CALL CloseDiskFile
    LD A,DISK_NONE
    CALL SelectDiskPage
    LD SP,[OtherStack]
    RET
.endproc

;; Puts a page at $C000.
;; In: A = its number in <DiskPages>: 0 to 3, <DISK_DIRECTORY> or <DISK_NONE>
;; Keeps: BC, DE, HL
.proc SelectDiskPage
    PUSH HL
    PUSH BC
    LD HL,DiskPages
    LD B,0
    LD C,A
    ADD HL,BC
    LD C,[HL]
    DI
    LD A,[BankSwitch]
    AND ~BANK_PAGE & $FF
    OR C
    LD [BankSwitch],A
    LD BC,BankPort
    OUT [C],A
    EI
    POP BC
    POP HL
    RET
.endproc

;; The pages of the RAM disk, in their order, and the one for BASIC.
DiskPages:
    .byte 1, 3, 4, 6                    ; the files
    .byte 7                             ; DISK_DIRECTORY: files, the directory and the editor
    .byte 0                             ; DISK_NONE

;; Compares <FileName> with an entry's name.
;; In: IX = the entry
;; Out: zero = set if they are the same; carry = set if the first is lower
.proc CompareFileName
    LD DE,FileName
    ;; Compares the name at DE with it.
    WithDe:
    PUSH IX
    POP HL
    LD B,TAPE_NAME_LENGTH
    Next:
    LD A,[DE]
    INC DE
    CP [HL]
    INC HL
    RET NZ
    DJNZ Next
    RET
.endproc

;; Makes a new file's entry.
;; Out: IX = the entry; <NextDiskEntry> = the one after it
;; Errors: File already exists, Out of memory
.proc MakeDiskEntry
    CALL FindDiskEntry
    JR Z,NotThere
    CALL RaiseError
    .byte EditorError::FILE_EXISTS
    NotThere:
    PUSH IX
    LD BC,-(PAGED_MEMORY+.sizeof(DiskEntry)) & $FFFF ; no carry below $C000 and one entry
    ADD IX,BC
    POP IX
    JR NC,ChangeDiskSpace::NoRoom
    LD HL,-.sizeof(DiskEntry) & $FFFF
    LD A,$FF
    CALL ChangeDiskSpace
    LD HL,MachineFlags
    SET WRITING_FILE,[HL]
    PUSH IX
    POP DE
    LD HL,FileName
    LD BC,TAPE_NAME_LENGTH
    LDIR
    SET IS_OPEN,[IX+DiskEntry::FLAGS]
    LD A,[IX+DiskEntry::START]          ; the end is still the start
    LD [IX+DiskEntry::END],A
    LD A,[IX+DiskEntry::START+1]
    LD [IX+DiskEntry::END+1],A
    LD A,[IX+DiskEntry::START+2]
    LD [IX+DiskEntry::END+2],A
    XOR A
    LD [IX+DiskEntry::LENGTH],A
    LD [IX+DiskEntry::LENGTH+1],A
    LD [IX+DiskEntry::LENGTH+2],A
    LD A,DISK_NONE
    CALL SelectDiskPage
    PUSH IX
    POP HL
    LD BC,-.sizeof(DiskEntry) & $FFFF
    ADD HL,BC
    LD [NextDiskEntry],HL
    RET
.endproc

;; Adds to the RAM disk's free bytes.
;; In: AHL = how many, less than 0 for bytes that are used
;; Errors: Out of memory
.proc ChangeDiskSpace
    LD DE,[DiskSpace]
    EX AF,AF'
    LD A,[DiskSpace+2]
    LD C,A
    EX AF,AF'
    BIT 7,A
    JR NZ,Less
    ADD HL,DE
    ADC A,C
    Store:
    LD [DiskSpace],HL
    LD [DiskSpace+2],A
    RET
    Less:
    ADD HL,DE
    ADC A,C
    JR C,Store
    NoRoom:
    CALL RaiseError
    .byte ErrorCode::OUT_OF_MEMORY
.endproc

;; Finds a file.
;; In: <FileName> = the name
;; Out: zero = clear if it is there; IX = its entry, or the free one; <DISK_DIRECTORY> is in place
.proc FindDiskEntry
    LD A,DISK_DIRECTORY
    CALL SelectDiskPage
    LD IX,FIRST_DISK_ENTRY
    Next:
    LD DE,[NextDiskEntry]
    OR A
    PUSH IX
    POP HL
    SBC HL,DE
    RET Z                               ; there are no more
    CALL CompareFileName
    JR NZ,NotThisOne
    OR $FF
    RET
    NotThisOne:
    LD BC,-.sizeof(DiskEntry) & $FFFF
    ADD IX,BC
    JR Next
.endproc

;; Goes to a file's start.
;; Out: IX = its entry
;; Errors: File does not exist
.proc StartReading
    CALL FindDiskEntry
    JR NZ,Found
    CALL RaiseError
    .byte EditorError::NO_FILE
    Found:
    LD A,[IX+DiskEntry::START]          ; <DiskEntry::END> is where the next byte is
    LD [IX+DiskEntry::END],A
    LD A,[IX+DiskEntry::START+1]
    LD [IX+DiskEntry::END+1],A
    LD A,[IX+DiskEntry::START+2]
    LD [IX+DiskEntry::END+2],A
    LD A,DISK_NONE
    CALL SelectDiskPage
    RET
.endproc

;; Ends a file that was written, by its length and where the next one starts. For another one it does nothing.
;; In: IX = its entry
.proc CloseDiskFile
    LD A,DISK_DIRECTORY
    CALL SelectDiskPage
    BIT IS_OPEN,[IX+DiskEntry::FLAGS]
    RET Z
    RES IS_OPEN,[IX+DiskEntry::FLAGS]
    LD HL,MachineFlags
    RES WRITING_FILE,[HL]

    ; The pages' addresses start at $C000 each: the page's number goes into bits 14 and up of the length.
    LD L,[IX+DiskEntry::END]
    LD H,[IX+DiskEntry::END+1]
    LD A,[IX+DiskEntry::END+2]
    LD E,[IX+DiskEntry::START]
    LD D,[IX+DiskEntry::START+1]
    LD B,[IX+DiskEntry::START+2]
    OR A
    SBC HL,DE
    SBC A,B
    RL H
    RL H
    SRA A
    RR H
    SRA A
    RR H
    LD [IX+DiskEntry::LENGTH],L
    LD [IX+DiskEntry::LENGTH+1],H
    LD [IX+DiskEntry::LENGTH+2],A
    LD L,[IX+DiskEntry::END]
    LD H,[IX+DiskEntry::END+1]
    LD A,[IX+DiskEntry::END+2]
    LD BC,-.sizeof(DiskEntry) & $FFFF
    ADD IX,BC
    LD [IX+DiskEntry::START],L
    LD [IX+DiskEntry::START+1],H
    LD [IX+DiskEntry::START+2],A
    RET
.endproc

;; Writes bytes to a file.
;;
;; The file's page takes the place of what is from $C000 on. So the bytes from there go through <PartBuffer>, in small
;; parts.
;; In: HL = the bytes; BC = how many; IX = the file's entry; <DISK_NONE> is in place
.proc WriteToDisk
    LD A,B
    OR C
    RET Z
    PUSH HL
    LD DE,PAGED_MEMORY
    EX DE,HL
    SBC HL,DE
    JR Z,Above
    JR C,Above                          ; it is $C000 or higher

    ; HL = how many bytes there are up to $C000.
    PUSH HL
    SBC HL,BC
    JR NC,AllBelow

    ; Up to $C000 now, and the rest after it. The stack has how many are left, and where they are.
    LD H,B
    LD L,C
    POP BC
    OR A
    SBC HL,BC
    EX [SP],HL
    LD DE,PAGED_MEMORY
    PUSH DE
    JR WritePart
    AllBelow:
    POP HL
    POP HL
    LD DE,Reset                         ; none are left
    PUSH DE
    PUSH DE
    JR WritePart
    Above:
    LD H,B
    LD L,C
    LD DE,PART_BUFFER_SIZE
    OR A
    SBC HL,DE
    JR C,LastPart
    EX [SP],HL
    LD B,D
    LD C,E
    JR ToBuffer
    LastPart:
    POP HL
    LD DE,Reset
    PUSH DE
    ToBuffer:
    PUSH BC
    LD DE,PartBuffer
    LDIR
    POP BC
    PUSH HL
    LD HL,PartBuffer
    WritePart:
    LD A,DISK_DIRECTORY
    CALL SelectDiskPage
    LD E,[IX+DiskEntry::END]
    LD D,[IX+DiskEntry::END+1]
    LD A,[IX+DiskEntry::END+2]
    CALL SelectDiskPage
    Copy:
    LDI
    LD A,D
    OR E
    JR Z,NextPage
    TestCount:
    LD A,B
    OR C
    JP NZ,Copy
    LD A,DISK_DIRECTORY
    CALL SelectDiskPage
    LD [IX+DiskEntry::END],E
    LD [IX+DiskEntry::END+1],D
    LD A,DISK_NONE
    CALL SelectDiskPage
    POP HL
    POP BC
    JR WriteToDisk
    NextPage:
    LD A,DISK_DIRECTORY
    CALL SelectDiskPage
    INC [IX+DiskEntry::END+2]
    LD A,[IX+DiskEntry::END+2]
    LD DE,PAGED_MEMORY
    CALL SelectDiskPage
    JR TestCount
.endproc

;; Reads bytes from a file. What goes to $C000 and higher goes through <PartBuffer>.
;; In: HL = where they go; BC = how many; IX = the file's entry; <DISK_NONE> is in place
.proc ReadFromDisk
    LD A,B
    OR C
    RET Z
    PUSH HL
    LD DE,PAGED_MEMORY
    EX DE,HL
    SBC HL,DE
    JR Z,Above
    JR C,Above                          ; it is $C000 or higher
    PUSH HL
    SBC HL,BC
    JR NC,AllBelow

    ; Up to $C000 now, and the rest after it. The stack has how many are left, where they go, and how many are to
    ; be copied

    ; from the buffer.
    LD H,B
    LD L,C
    POP BC
    OR A
    SBC HL,BC
    EX [SP],HL
    LD DE,Reset                         ; none from the buffer
    PUSH DE
    LD DE,PAGED_MEMORY
    PUSH DE
    EX DE,HL
    JR ReadPart
    AllBelow:
    POP HL
    POP HL
    LD DE,Reset                         ; none are left
    PUSH DE
    PUSH DE
    PUSH DE
    EX DE,HL
    JR ReadPart
    Above:
    LD H,B
    LD L,C
    LD DE,PART_BUFFER_SIZE
    OR A
    SBC HL,DE
    JR C,LastPart
    EX [SP],HL
    LD B,D
    LD C,E
    JR ToBuffer
    LastPart:
    POP HL
    LD DE,Reset
    PUSH DE
    ToBuffer:
    PUSH BC
    PUSH HL
    LD DE,PartBuffer
    ReadPart:
    LD A,DISK_DIRECTORY
    CALL SelectDiskPage
    LD L,[IX+DiskEntry::END]
    LD H,[IX+DiskEntry::END+1]
    LD A,[IX+DiskEntry::END+2]
    CALL SelectDiskPage
    Copy:
    LDI
    LD A,H
    OR L
    JR Z,NextPage
    TestCount:
    LD A,B
    OR C
    JP NZ,Copy
    LD A,DISK_DIRECTORY
    CALL SelectDiskPage
    LD [IX+DiskEntry::END],L
    LD [IX+DiskEntry::END+1],H
    LD A,DISK_NONE
    CALL SelectDiskPage
    POP DE
    POP BC
    LD HL,PartBuffer
    LD A,B
    OR C
    JR Z,PartDone
    LDIR
    PartDone:
    EX DE,HL
    POP BC
    JP ReadFromDisk
    NextPage:
    LD A,DISK_DIRECTORY
    CALL SelectDiskPage
    INC [IX+DiskEntry::END+2]
    LD A,[IX+DiskEntry::END+2]
    LD HL,PAGED_MEMORY
    CALL SelectDiskPage
    JR TestCount
.endproc

;; Copies from the memory to page 7, for the other ROM's side.
;;
;; <WriteToDisk> does it, for an entry that isn't in the directory. So page 7 has to be the one of <DISK_DIRECTORY>.
;; In: HL = the bytes, with page 0 at $C000; DE = where they go; BC = how many
;; Out: BC = 0; DE, HL = after the last byte
;; Keeps: AF
.proc CopyToPage7
    PUSH AF
    LD A,[BankSwitch]
    PUSH AF
    PUSH HL
    PUSH DE
    PUSH BC
    LD IX,CopyEntry
    LD [IX+DiskEntry::END],E
    LD [IX+DiskEntry::END+1],D
    LD [IX+DiskEntry::END+2],DISK_DIRECTORY
    CALL WriteToDisk
    Done:
    LD A,DISK_NONE
    CALL SelectDiskPage
    POP BC
    POP DE
    POP HL
    ADD HL,BC
    EX DE,HL
    ADD HL,BC
    EX DE,HL
    POP AF
    LD BC,BankPort
    DI
    OUT [C],A
    LD [BankSwitch],A
    EI
    LD BC,Reset
    POP AF
    RET
.endproc

;; Copies from page 7 to the memory.
;; In: HL = the bytes; DE = where they go, with page 0 at $C000; BC = how many
;; Out: BC = 0; DE, HL = after the last byte
;; Keeps: AF
.proc CopyFromPage7
    PUSH AF
    LD A,[BankSwitch]
    PUSH AF
    PUSH HL
    PUSH DE
    PUSH BC
    LD IX,CopyEntry
    LD [IX+DiskEntry::END],L
    LD [IX+DiskEntry::END+1],H
    LD [IX+DiskEntry::END+2],DISK_DIRECTORY
    EX DE,HL
    CALL ReadFromDisk
    JR CopyToPage7::Done
.endproc

;; Leaves the editor's page and stack for page 0 and BASIC's stack.
;; Keeps: BC, DE, HL; AF by way of AF'
.proc UseBasicStack
    EX AF,AF'
    LD A,0
    DI
    CALL SelectBank
    POP AF
    LD [CallTarget],HL                  ; HL, for now
    LD HL,[OtherStack]
    LD [OtherStack],SP
    LD SP,HL
    EI
    LD HL,[CallTarget]
    PUSH AF
    EX AF,AF'
    RET
.endproc

;; Writes the bank register, with interrupts off.
;; In: A = the value
;; Keeps: A, BC
.proc SelectBank
    PUSH BC
    LD BC,BankPort
    OUT [C],A
    LD [BankSwitch],A
    POP BC
    RET
.endproc

;; Goes to the editor's page, 7, and its stack, from those of BASIC.
;; Keeps: BC, DE, HL; AF by way of AF'
.proc UseEditorStack
    EX AF,AF'
    DI
    POP AF
    LD [CallTarget],HL                  ; HL, for now
    LD HL,[OtherStack]
    LD [OtherStack],SP
    LD SP,HL
    LD HL,[CallTarget]
    PUSH AF
    LD A,EDITOR_PAGE
    CALL SelectBank
    EI
    EX AF,AF'
    RET
.endproc

;; Takes a file out: moves the ones after it down, and their entries up.
;; In: <FileName> = the name
;; Errors: File does not exist
.proc EraseDiskFile
    CALL FindDiskEntry
    JR NZ,Found
    CALL RaiseError
    .byte EditorError::NO_FILE
    Found:
    LD L,[IX+DiskEntry::LENGTH]
    LD H,[IX+DiskEntry::LENGTH+1]
    LD A,[IX+DiskEntry::LENGTH+2]
    CALL ChangeDiskSpace

    ; How many bytes there are after the file, from where the next one starts to the free ones.
    PUSH IY
    LD IY,[NextDiskEntry]
    LD BC,-.sizeof(DiskEntry) & $FFFF
    ADD IX,BC
    LD L,[IY+DiskEntry::START]
    LD H,[IY+DiskEntry::START+1]
    LD A,[IY+DiskEntry::START+2]
    POP IY
    LD E,[IX+DiskEntry::START]
    LD D,[IX+DiskEntry::START+1]
    LD B,[IX+DiskEntry::START+2]
    OR A
    SBC HL,DE
    SBC A,B
    RL H
    RL H
    SRA A
    RR H
    SRA A
    RR H
    LD BC,.sizeof(DiskEntry)
    ADD IX,BC
    LD [IX+DiskEntry::END],L            ; the erased entry has the count now
    LD [IX+DiskEntry::END+1],H
    LD [IX+DiskEntry::END+2],A
    LD BC,-.sizeof(DiskEntry) & $FFFF
    ADD IX,BC
    LD L,[IX+DiskEntry::START]
    LD H,[IX+DiskEntry::START+1]
    LD D,[IX+DiskEntry::START+2]
    LD BC,.sizeof(DiskEntry)
    ADD IX,BC

    ; HL, D and E = the next file's address, its page's number, and the bank register for it; HL', D' and E' = the
    ; same

    ; for the erased one.
    LD A,D
    CALL SelectDiskPage
    LD A,[BankSwitch]
    LD E,A
    LD BC,BankPort
    LD A,EDITOR_PAGE                    ; the directory
    DI
    OUT [C],A
    EXX
    LD L,[IX+DiskEntry::START]
    LD H,[IX+DiskEntry::START+1]
    LD D,[IX+DiskEntry::START+2]
    LD A,D
    CALL SelectDiskPage
    LD A,[BankSwitch]
    LD E,A
    LD BC,BankPort
    EXX
    NextByte:
    LD A,EDITOR_PAGE
    DI
    OUT [C],A
    LD A,[IX+DiskEntry::END]
    SUB 1
    LD [IX+DiskEntry::END],A
    JR NC,Move
    LD A,[IX+DiskEntry::END+1]
    SUB 1
    LD [IX+DiskEntry::END+1],A
    JR NC,Move
    LD A,[IX+DiskEntry::END+2]
    SUB 1
    LD [IX+DiskEntry::END+2],A
    JR C,Moved
    Move:
    OUT [C],E
    LD A,[HL]
    INC L
    JR NZ,SourceDone
    INC H
    JR NZ,SourceDone
    EX AF,AF'
    INC D
    LD A,D
    CALL SelectDiskPage
    LD A,[BankSwitch]
    LD E,A
    LD HL,PAGED_MEMORY
    EX AF,AF'
    SourceDone:
    EXX
    DI
    OUT [C],E
    LD [HL],A
    INC L
    JR NZ,TargetDone
    INC H
    JR NZ,TargetDone
    INC D
    LD A,D
    CALL SelectDiskPage
    LD A,[BankSwitch]
    LD E,A
    LD HL,PAGED_MEMORY
    TargetDone:
    EXX
    JR NextByte

    ; All are moved.
    Moved:
    LD A,DISK_DIRECTORY
    CALL SelectDiskPage
    LD A,0
    LD HL,.sizeof(DiskEntry)            ; the entry is free too
    CALL ChangeDiskSpace

    ; DE and C = the erased length as an address in a page, and pages. The entries after it get lower by it.
    LD E,[IX+DiskEntry::LENGTH]
    LD D,[IX+DiskEntry::LENGTH+1]
    LD C,[IX+DiskEntry::LENGTH+2]
    LD A,D
    RLCA
    RL C
    RLCA
    RL C
    LD A,D
    AND %111111
    LD D,A
    PUSH IX
    NextEntry:
    PUSH DE
    LD DE,-.sizeof(DiskEntry) & $FFFF
    ADD IX,DE
    POP DE
    LD L,[IX+DiskEntry::START]
    LD H,[IX+DiskEntry::START+1]
    LD A,[IX+DiskEntry::START+2]
    OR A
    SBC HL,DE
    SUB C

    ; A page's end was passed if bit 14 is clear.
    BIT 6,H
    JR NZ,StartDone
    SET 6,H
    DEC A
    StartDone:
    LD [IX+DiskEntry::START],L
    LD [IX+DiskEntry::START+1],H
    LD [IX+DiskEntry::START+2],A
    LD L,[IX+DiskEntry::END]
    LD H,[IX+DiskEntry::END+1]
    LD A,[IX+DiskEntry::END+2]
    OR A
    SBC HL,DE
    SUB C
    BIT 6,H
    JR NZ,EndDone
    SET 6,H
    DEC A
    EndDone:
    LD [IX+DiskEntry::END],L
    LD [IX+DiskEntry::END+1],H
    LD [IX+DiskEntry::END+2],A
    PUSH IX
    POP HL
    PUSH DE
    LD DE,[NextDiskEntry]
    OR A
    SBC HL,DE
    POP DE
    JR NZ,NextEntry                     ; this wasn't the free one

    ; The entries go up by one, over the erased one.
    LD DE,[NextDiskEntry]
    POP HL
    PUSH HL
    OR A
    SBC HL,DE
    LD B,H
    LD C,L
    POP HL
    PUSH HL
    LD DE,.sizeof(DiskEntry)
    ADD HL,DE
    EX DE,HL
    POP HL
    DEC DE
    DEC HL
    LDDR
    LD HL,[NextDiskEntry]
    LD DE,.sizeof(DiskEntry)
    ADD HL,DE
    LD [NextDiskEntry],HL
    RET
.endproc

;; Prints the names of the files, in the order of their characters.
;;
;; Each time it goes through all of them for the lowest one above the one before.
;; Errors: BREAK into program
.proc ListDisk
    LD A,DISK_DIRECTORY
    CALL SelectDiskPage
    LD HL,LowestName
    NextName:
    LD BC,HighestName                   ; BC = the lowest up to now
    LD IX,FIRST_DISK_ENTRY
    NextEntry:
    CALL TestBreak
    PUSH IX
    EX [SP],HL
    LD DE,[NextDiskEntry]
    OR A
    SBC HL,DE
    POP HL
    JR Z,HaveLowest
    LD D,H
    LD E,L
    PUSH HL
    PUSH BC
    CALL CompareFileName::WithDe
    POP BC
    POP HL
    JR NC,NotThisOne                    ; it is the one before, or lower
    LD D,B
    LD E,C
    PUSH HL
    PUSH BC
    CALL CompareFileName::WithDe
    POP BC
    POP HL
    JR C,NotThisOne                     ; there is a lower one
    PUSH IX
    POP BC
    NotThisOne:
    LD DE,-.sizeof(DiskEntry) & $FFFF
    ADD IX,DE
    JR NextEntry
    HaveLowest:
    PUSH HL
    LD HL,HighestName
    OR A
    SBC HL,BC
    POP HL
    RET Z                               ; there are no more
    LD H,B
    LD L,C
    CALL PrintDiskName
    JR NextName
.endproc

;; The name before all others.
LowestName:
    .res 10,0

;; The name after all others.
HighestName:
    .res 10,$FF

;; Prints a file's name on a line of its own.
;; In: BC = its entry
;; Keeps: HL
.proc PrintDiskName
    PUSH HL
    PUSH BC
    POP HL
    LD DE,FileName
    LD BC,TAPE_NAME_LENGTH
    LDIR
    LD A,DISK_NONE
    CALL SelectDiskPage

    ; Printing needs BASIC's stack.
    LD HL,[OtherStack]
    LD [OtherStack],SP
    LD SP,HL
    LD HL,FileName
    LD B,TAPE_NAME_LENGTH
    Next:
    LD A,[HL]
    PUSH HL
    PUSH BC
    CallBasic Basic48::Restart10
    POP BC
    POP HL
    INC HL
    DJNZ Next
    LD A,Control::ENTER
    CallBasic Basic48::Restart10
    CallBasic Basic48::SetTemporaryColors
    LD HL,[OtherStack]
    LD [OtherStack],SP
    LD SP,HL
    LD A,DISK_DIRECTORY
    CALL SelectDiskPage
    POP HL
    RET
.endproc
