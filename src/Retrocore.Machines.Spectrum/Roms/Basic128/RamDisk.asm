; retrocore: style=strict

;; The RAM disk: SAVE, LOAD, VERIFY, MERGE, CAT and ERASE with a `!`.
;;
;; The files are one after another in pages 1, 3, 4, 6 and 7. The directory is in page 7 as well: its entries, each a
;; <DiskEntry>, go down from <FIRST_DISK_ENTRY>. After the last file's comes one that says only where the next file
;; goes. The numbers of the pages here are those of <DiskPages>, in the order in which files fill them.

;; Saves a file.
;; In: FileStart = where the data is, FileType = the header, FileName = the name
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
;; Errors: BREAK into program, Nonsense in BASIC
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

;; Opens the file that <FileName> has for reading, and reads its header.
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
;; In: A, HL = how many, with the high byte in A, less than 0 for bytes that are used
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

;; Finds the file that <FileName> has.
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
    LD DE,0                             ; none are left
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
    LD DE,0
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

    ; Up to $C000 now, and the rest after it. The stack has how many are left, how many are to be copied from the
    ; buffer, and on top where they go.
    LD H,B
    LD L,C
    POP BC
    OR A
    SBC HL,BC
    EX [SP],HL
    LD DE,0                             ; none from the buffer
    PUSH DE
    LD DE,PAGED_MEMORY
    PUSH DE
    EX DE,HL
    JR ReadPart
    AllBelow:
    POP HL
    POP HL
    LD DE,0                             ; none are left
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
    LD DE,0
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
    LD BC,0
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
