; retrocore: style=strict

;; The rest of the RAM disk: takes files out, and lists them.

;; Takes the file that <FileName> has out: moves the ones after it down, and their entries up.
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
