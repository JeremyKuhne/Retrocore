; retrocore: style=strict

; The operating system of the P-Code card, continued from Ti99PcodeSystem.asm: the start of a program.

;; USERPROG: the segment that runs first, whose start builds the kernel's environment.
.scope UserProgramCode

.using KernelSegments

;; Where <UserProgramCode> starts.
SegmentStart:
    SegmentHeader "USERPROG", SegmentStart, 0, 0

;; The variables of <Start>, which procedures inside it use too.
.scope StartFrame

;; ^<Mscw>: this procedure's record
Own = 1

;; ^ARRAY[1] OF INTEGER: the first free address in the memory
Free = 2

.endscope

;; The variables of <BuildSystem>, which procedures inside it use too.
.scope BuildSystemFrame

;; INTEGER: the first block of the disk's SYSTEM.PASCAL
DiskBlock = 1

;; INTEGER: the segment's unit
DiskUnit = 2

;; INTEGER: a segment
Other = 3

;; INTEGER: the segment
Index = 4

;; INTEGER: a file in the directory
File = 5

;; INTEGER: the first block of the card's SYSTEM.PASCAL
CardBlock = 6

;; INTEGER: the number of its dictionary
OtherDictionary = 7

;; INTEGER: the number of the dictionary
Number = 8

;; INTEGER: a word of the reference
Word = 9

;; INTEGER: the reference
Reference = 10

;; INTEGER: how many there are
Count = 11

;; INTEGER: the word in the block
Place = 12

;; INTEGER: the block
Block = 13

;; WORD: not used
Unused = 14

;; INTEGER: the place after the environment's segments
Slot = 15

;; INTEGER: the last dictionary
Last = 16

;; INTEGER: the card's unit
Unit = 17

;; ^<Evect>: the unit's environment
Vector = 18

;; ^<Erec>: a segment
Rec = 19

;; ^<Erec>: the last unit
Units = 20

;; ^<Directory>: a directory, at the first free address
Directory = 21

;; ^<SegmentVolume>: the card's volume
CardVolume = 22

;; ^<SegmentVolume>: the disk's, or NIL
DiskVolume = 23

;; ^WORD: the unit's global data
Data = 24

;; ^WORD: the kernel's
KernelData = 25

;; BOOLEAN: the segment belongs to the unit
IsPart = 26

;; WORD: an address
Address = 27

;; <SegmentReference>: the reference
Entry = 28

;; ARRAY[5] OF ARRAY[16] OF ^<Erec>: all segments
Recs = 33

;; ARRAY[256] OF INTEGER: a block
Buffer = 113

;; ARRAY[5] OF <SegmentDictionary>: the dictionaries
Dictionaries = 369

;; INTEGER: the last value of a loop
Limit1 = 1649

;; ^<SegmentDictionary>: the dictionary
Dictionary = 1650

;; INTEGER: the last value of a loop
Limit2 = 1651

;; ^<DiskPlace>: where the segment is
Disk = 1652

;; ^<SegmentDictionary>: a dictionary
With = 1653

;; INTEGER: the last value of a loop
Limit3 = 1654

.endscope

;; Makes the <Tib> of one of the kernel's tasks, and puts it into its semaphore's queue.
.proc PrepareTask
    ; PROCEDURE PrepareTask(Queue: ^Semaphore; Words: INTEGER; Priority: INTEGER)
    Queue = 9     ; ^Semaphore: the semaphore
    Words = 8     ; INTEGER: the words of its stack
    Priority = 7  ; INTEGER: its priority
    Task = 1      ; ^Tib: the current task
    New = 2       ; ^Tib: the new one
    Copy = 3      ; Semaphore: the semaphore
    Info = 5      ; ^Tib: the new task
    Info2 = 6     ; ^Tib: the same

    ProcedureHeader Exit, 6

    ; Task := REGISTER(TASK)
    LLA   Task
    LDCI  1
    NGI
    LPR
    STO

    ; New := Free
    LLA   New
    LOD   1, StartFrame::Free
    STO

    ; Free := @Free^[(28 DIV 2) + 1]
    LDA   1, StartFrame::Free
    LOD   1, StartFrame::Free
    LDCI  28
    LDCI  2
    DVI
    INCI
    IXA   1
    STO

    ; New^ := Task^
    LDL   New
    LDL   Task
    MOV   0, .sizeof(Tib)

    ; Info := New
    LDL   New
    STL   Info

    ; Info2 := Info
    LDL   Info
    STL   Info2

    ; Info2^.STACK_LOW := Free
    LDL   Info2
    INC   Tib::STACK_LOW
    LDA   1, StartFrame::Free
    MOV   0, 1

    ; Free := @Free^[Words]
    LDA   1, StartFrame::Free
    LOD   1, StartFrame::Free
    LDL   Words
    IXA   1
    STO

    ; Info2^.STACK_HIGH := Free
    LDL   Info2
    INC   Tib::STACK_HIGH
    LDA   1, StartFrame::Free
    MOV   0, 1

    ; Info2^.STACK := Info2^.STACK_HIGH
    LDL   Info2
    INC   Tib::STACK
    LDL   Info2
    INC   Tib::STACK_HIGH
    MOV   0, 1

    ; Info2^.PRIORITY.LEVEL := Priority
    LDL   Info2
    INC   Tib::PRIORITY
    LDCI  PriorityWordBits::LEVEL_WIDTH
    LDCI  PriorityWordBits::LEVEL_BIT
    LDL   Priority
    STP

    ; Info2^.MACHINE := 0
    LDL   Info2
    INC   Tib::MACHINE
    LDCI  0
    STO

    ; Info^.IS_MAIN := FALSE
    LDL   Info
    INC   Tib::IS_MAIN
    LDCI  0
    STO

    ; Copy := Queue^
    LLA   Copy
    LDL   Queue
    MOV   0, .sizeof(Semaphore)

    ; Copy.TASKS := New
    LDL   New
    STL   Copy + Semaphore::TASKS

    ; Copy.COUNT := 0
    LDCI  0
    STL   Copy

    ; Info2^.NEXT := NIL
    LDL   Info2
    LDCN
    STO

    ; Queue^ := Copy
    LDL   Queue
    LLA   Copy
    MOV   0, .sizeof(Semaphore)

    Exit:
    RPU   9
.endproc

;; Reads the dictionaries, makes the E_Rec and SIB of each segment but the first dictionary's, which the interpreter
;; made, and loads the kernel if it is on the disk.
.proc ReadDictionaries
    ; PROCEDURE ReadDictionaries
    Number = 1        ; INTEGER: the number of the dictionary
    Next = 2          ; INTEGER: the block of the next one, or 0
    Index = 3         ; INTEGER: the segment
    Rec = 4           ; ^Erec: its E_Rec
    NewSib = 5        ; ^Sib: its Sib
    IsOnDisk = 6      ; ARRAY[5] OF ARRAY[16] OF BOOLEAN: which segments are on the disk
    Buffer = 11       ; SegmentDictionary: a dictionary of the disk
    KernelSib = 267   ; ^Sib: the kernel's Sib
    Dictionary = 268  ; ^SegmentDictionary: the dictionary
    Temp = 269        ; WORD: a record in use

    ProcedureHeader Exit, 269

    ; FOR Last := 0 TO 4 DO
    LDCI  0
    LDCI  4
    STL   KernelSib
    STR   1, BuildSystemFrame::Last

    WhileLast:
    LOD   1, BuildSystemFrame::Last
    LDL   KernelSib
    LEQI
    FJPL  EndLast

    ; FOR Index := 0 TO 15 DO
    LDCI  0
    LDCI  15
    STL   Dictionary
    STL   Index

    WhileIndex:
    LDL   Index
    LDL   Dictionary
    LEQI
    FJPL  EndIndex

    ; Recs[Last][Index] := NIL
    LDA   1, BuildSystemFrame::Recs
    LOD   1, BuildSystemFrame::Last
    IXA   16
    LDL   Index
    IXA   1
    LDCN
    STO

    ; The next one.
    LDL   Index
    INCI
    STL   Index
    UJPL  WhileIndex

    EndIndex:
    ; The next one.
    LOD   1, BuildSystemFrame::Last
    INCI
    STR   1, BuildSystemFrame::Last
    UJPL  WhileLast

    EndLast:
    ; Next := 0
    LDCI  0
    STL   Next

    ; FILLCHAR(IsOnDisk, 0, 10, 0)
    LLA   IsOnDisk
    LDCI  0
    LDCI  10
    LDCI  0
    CXG   KERNEL, Kernel::FILLCHAR

    ; Last := -1
    LDCI  1
    NGI
    STR   1, BuildSystemFrame::Last

    RepeatNext:
    ; Last := Last + 1
    LOD   1, BuildSystemFrame::Last
    INCI
    STR   1, BuildSystemFrame::Last

    ; UNITREAD(Unit, Dictionaries[Last], 0, 512, CardBlock + Next, 0)
    LOD   1, BuildSystemFrame::Unit
    LDA   1, BuildSystemFrame::Dictionaries
    LOD   1, BuildSystemFrame::Last
    IXA   .sizeof(SegmentDictionary)
    LDCI  0
    LDCI  512
    LOD   1, BuildSystemFrame::CardBlock
    LDL   Next
    ADI
    LDCI  0
    CXG   KERNEL, Kernel::UNITREAD

    ; Next := Dictionaries[Last].NEXT
    LDA   1, BuildSystemFrame::Dictionaries
    LOD   1, BuildSystemFrame::Last
    IXA   .sizeof(SegmentDictionary)
    IND   SegmentDictionary::NEXT
    STL   Next

    ; UNTIL (Next = 0) OR (Last = 4)
    LDL   Next
    LDCI  0
    EQUI
    LOD   1, BuildSystemFrame::Last
    LDCI  4
    EQUI
    LOR
    FJPL  RepeatNext

    ; Number := -1
    LDCI  1
    NGI
    STL   Number

    ; Next := 0
    LDCI  0
    STL   Next

    ; IF DiskVolume <> NIL THEN
    LOD   1, BuildSystemFrame::DiskVolume
    LDCN
    NEQI
    FJPL  EndDiskVolume

    RepeatNext2:
    ; Number := Number + 1
    LDL   Number
    INCI
    STL   Number

    ; UNITREAD(Shared^.SYSTEM_UNIT, Buffer, 0, 512, DiskBlock + Next, 0)
    LDO   KernelData::Shared
    IND   Syscom::SYSTEM_UNIT
    LLA   Buffer
    LDCI  0
    LDCI  512
    LOD   1, BuildSystemFrame::DiskBlock
    LDL   Next
    ADI
    LDCI  0
    CXG   KERNEL, Kernel::UNITREAD

    ; FOR Index := 0 TO 15 DO
    LDCI  0
    LDCI  15
    STL   KernelSib
    STL   Index

    WhileIndex2:
    LDL   Index
    LDL   KernelSib
    LEQI
    FJPL  EndIndex2

    ; IF Buffer.INFORMATION[Index].KIND <> NONE THEN
    LLA   Buffer + SegmentDictionary::INFORMATION
    LDL   Index
    IXA   .sizeof(CodeInformation)
    LDCI  CodeInformationBits::KIND_WIDTH
    LDCI  CodeInformationBits::KIND_BIT
    LDP
    LDCI  SegmentKind::NONE
    EFJ   ThenInformation
    UJPL  EndInformation

    ThenInformation:
    ; Dictionary := @Dictionaries[Number]
    LDA   1, BuildSystemFrame::Dictionaries
    LDL   Number
    IXA   .sizeof(SegmentDictionary)
    STL   Dictionary

    ; Dictionary^.PLACES[Index] := Buffer.PLACES[Index]
    LDL   Dictionary
    LDL   Index
    IXA   .sizeof(DiskPlace)
    LLA   Buffer
    LDL   Index
    IXA   .sizeof(DiskPlace)
    MOV   0, .sizeof(DiskPlace)

    ; Dictionary^.NAMES[Index] := Buffer.NAMES[Index]
    LDL   Dictionary
    INC   SegmentDictionary::NAMES
    LDL   Index
    IXA   4
    LLA   Buffer + SegmentDictionary::NAMES
    LDL   Index
    IXA   4
    MOV   0, 4

    ; Dictionary^.INFORMATION[Index] := Buffer.INFORMATION[Index]
    LDL   Dictionary
    INC   SegmentDictionary::INFORMATION
    LDL   Index
    IXA   .sizeof(CodeInformation)
    LLA   Buffer + SegmentDictionary::INFORMATION
    LDL   Index
    IXA   .sizeof(CodeInformation)
    MOV   0, .sizeof(CodeInformation)

    ; Dictionary^.TEXTS[Index] := Buffer.TEXTS[Index]
    LDL   Dictionary
    INC   SegmentDictionary::TEXTS
    LDL   Index
    IXA   1
    LLA   Buffer + SegmentDictionary::TEXTS
    LDL   Index
    IXA   1
    IND   0
    STO

    ; Dictionary^.NUMBERS[Index] := Buffer.NUMBERS[Index]
    LDL   Dictionary
    INC   SegmentDictionary::NUMBERS
    LDL   Index
    IXA   .sizeof(SegmentNumber)
    LLA   Buffer + SegmentDictionary::NUMBERS
    LDL   Index
    IXA   .sizeof(SegmentNumber)
    MOV   0, .sizeof(SegmentNumber)

    ; Dictionary^.FAMILIES[Index] := Buffer.FAMILIES[Index]
    LDL   Dictionary
    INC   SegmentDictionary::FAMILIES
    LDL   Index
    IXA   .sizeof(Family)
    LLA   Buffer + SegmentDictionary::FAMILIES
    LDL   Index
    IXA   .sizeof(Family)
    MOV   0, .sizeof(Family)

    ; IsOnDisk[Number][Index] := TRUE
    LLA   IsOnDisk
    LDL   Number
    IXA   1
    LDL   Index
    IXP   16, 1
    LDCI  1
    STP

    EndInformation:
    ; The next one.
    LDL   Index
    INCI
    STL   Index
    UJPL  WhileIndex2

    EndIndex2:
    ; Next := Buffer.NEXT
    LDL   Buffer + SegmentDictionary::NEXT
    STL   Next

    ; UNTIL (Next = 0) OR (Number = 4)
    LDL   Next
    LDCI  0
    EQUI
    LDL   Number
    LDCI  4
    EQUI
    LOR
    FJPL  RepeatNext2

    EndDiskVolume:
    ; IF Last > Number THEN
    LOD   1, BuildSystemFrame::Last
    LDL   Number
    LEQI
    FJP   ThenLast
    UJPL  ElseLast

    ThenLast:
    ; Number := Last
    LOD   1, BuildSystemFrame::Last
    STL   Number
    UJPL  EndLast2

    ElseLast:
    ; IF (Number = 4) AND (Next <> 0) THEN
    LDL   Number
    LDCI  4
    EQUI
    LDL   Next
    LDCI  0
    NEQI
    LAND
    FJPL  EndLast2

    ; WriteLine('too many dicts')
    LCO   TooManyDictsText
    LDCI  Register::REC
    LPR
    CXG   KERNEL, Kernel::WRITE_LINE

    RepeatEver:
    ; UNTIL FALSE
    LDCI  1
    FJPL  EndLast2
    UJPL  RepeatEver

    EndLast2:
    ; Last := -1
    LDCI  1
    NGI
    STR   1, BuildSystemFrame::Last

    RepeatLast:
    ; Last := Last + 1
    LOD   1, BuildSystemFrame::Last
    INCI
    STR   1, BuildSystemFrame::Last

    ; FOR Index := 0 TO 15 DO
    LDCI  0
    LDCI  15
    STL   KernelSib
    STL   Index

    WhileIndex3:
    LDL   Index
    LDL   KernelSib
    LEQI
    FJPL  EndIndex3

    ; Dictionary := @Dictionaries[Last]
    LDA   1, BuildSystemFrame::Dictionaries
    LOD   1, BuildSystemFrame::Last
    IXA   .sizeof(SegmentDictionary)
    STL   Dictionary

    ; IF Last = 0 THEN
    LOD   1, BuildSystemFrame::Last
    LDCI  0
    EQUI
    FJPL  ElseLast2

    ; IF SystemVector^.RECS[(Index + 1) - 1] <> NIL THEN
    LDO   KernelData::SystemVector
    INC   Evect::RECS
    LDL   Index
    INCI
    DECI
    IXA   1
    IND   0
    LDCN
    EFJ   ThenRecs
    UJPL  EndRecs

    ThenRecs:
    ; Temp := SystemVector^.RECS[(Index + 1) - 1]^.SIB
    LDO   KernelData::SystemVector
    INC   Evect::RECS
    LDL   Index
    INCI
    DECI
    IXA   1
    IND   0
    IND   Erec::SIB
    STL   Temp

    ; Temp^.LENGTH := Dictionary^.PLACES[Index].LENGTH
    LDL   Temp
    INC   Sib::LENGTH
    LDL   Dictionary
    LDL   Index
    IXA   .sizeof(DiskPlace)
    IND   DiskPlace::LENGTH
    STO

    ; IF IsOnDisk[Last][Index] THEN
    LLA   IsOnDisk
    LOD   1, BuildSystemFrame::Last
    IXA   1
    LDL   Index
    IXP   16, 1
    LDP
    FJPL  ElseIsOnDisk

    ; Temp^.VOLUME := DiskVolume
    LDL   Temp
    INC   Sib::VOLUME
    LOD   1, BuildSystemFrame::DiskVolume
    STO

    ; Temp^.BLOCK := Dictionary^.PLACES[Index].BLOCK + DiskBlock
    LDL   Temp
    INC   Sib::BLOCK
    LDL   Dictionary
    LDL   Index
    IXA   .sizeof(DiskPlace)
    IND   DiskPlace::BLOCK
    LOD   1, BuildSystemFrame::DiskBlock
    ADI
    STO
    UJPL  EndRecs

    ElseIsOnDisk:
    ; Temp^.VOLUME := CardVolume
    LDL   Temp
    INC   Sib::VOLUME
    LOD   1, BuildSystemFrame::CardVolume
    STO

    ; Temp^.BLOCK := Dictionary^.PLACES[Index].BLOCK + CardBlock
    LDL   Temp
    INC   Sib::BLOCK
    LDL   Dictionary
    LDL   Index
    IXA   .sizeof(DiskPlace)
    IND   DiskPlace::BLOCK
    LOD   1, BuildSystemFrame::CardBlock
    ADI
    STO

    EndRecs:
    ; Recs[0][Index] := SystemVector^.RECS[(Index + 1) - 1]
    LDA   1, BuildSystemFrame::Recs
    LDCI  0
    IXA   16
    LDL   Index
    IXA   1
    LDO   KernelData::SystemVector
    INC   Evect::RECS
    LDL   Index
    INCI
    DECI
    IXA   1
    IND   0
    STO
    UJPL  EndLast3

    ElseLast2:
    ; IF Dictionary^.INFORMATION[Index].KIND <> NONE THEN
    LDL   Dictionary
    INC   SegmentDictionary::INFORMATION
    LDL   Index
    IXA   .sizeof(CodeInformation)
    LDCI  CodeInformationBits::KIND_WIDTH
    LDCI  CodeInformationBits::KIND_BIT
    LDP
    LDCI  SegmentKind::NONE
    NEQI
    FJPL  EndLast3

    ; NewSib := Free
    LLA   NewSib
    LOD   2, StartFrame::Free
    STO

    ; Free := @Free^[17]
    LDA   2, StartFrame::Free
    LOD   2, StartFrame::Free
    LDCI  17
    IXA   1
    STO

    ; Temp := NewSib
    LDL   NewSib
    STL   Temp

    ; Temp^.BASE := NIL
    LDL   Temp
    LDCN
    STO

    ; Temp^.VIDEO_BASE := 0
    LDL   Temp
    INC   Sib::VIDEO_BASE
    LDCI  0
    STO

    ; Temp^.ACTIVITY := 0
    LDL   Temp
    INC   Sib::ACTIVITY
    LDCI  0
    STO

    ; Temp^.LINKS := 1
    LDL   Temp
    INC   Sib::LINKS
    LDCI  1
    STO

    ; Temp^.RESIDENCY := 0
    LDL   Temp
    INC   Sib::RESIDENCY
    LDCI  0
    STO

    ; Temp^.LENGTH := Dictionary^.PLACES[Index].LENGTH
    LDL   Temp
    INC   Sib::LENGTH
    LDL   Dictionary
    LDL   Index
    IXA   .sizeof(DiskPlace)
    IND   DiskPlace::LENGTH
    STO

    ; IF IsOnDisk[Last][Index] THEN
    LLA   IsOnDisk
    LOD   1, BuildSystemFrame::Last
    IXA   1
    LDL   Index
    IXP   16, 1
    LDP
    FJPL  ElseIsOnDisk2

    ; Temp^.VOLUME := DiskVolume
    LDL   Temp
    INC   Sib::VOLUME
    LOD   1, BuildSystemFrame::DiskVolume
    STO

    ; Temp^.BLOCK := Dictionary^.PLACES[Index].BLOCK + DiskBlock
    LDL   Temp
    INC   Sib::BLOCK
    LDL   Dictionary
    LDL   Index
    IXA   .sizeof(DiskPlace)
    IND   DiskPlace::BLOCK
    LOD   1, BuildSystemFrame::DiskBlock
    ADI
    STO
    UJPL  EndIsOnDisk

    ElseIsOnDisk2:
    ; Temp^.VOLUME := CardVolume
    LDL   Temp
    INC   Sib::VOLUME
    LOD   1, BuildSystemFrame::CardVolume
    STO

    ; Temp^.BLOCK := Dictionary^.PLACES[Index].BLOCK + CardBlock
    LDL   Temp
    INC   Sib::BLOCK
    LDL   Dictionary
    LDL   Index
    IXA   .sizeof(DiskPlace)
    IND   DiskPlace::BLOCK
    LOD   1, BuildSystemFrame::CardBlock
    ADI
    STO

    EndIsOnDisk:
    ; IF Dictionary^.INFORMATION[Index].KIND IN [PROGRAM, UNIT] THEN
    LDL   Dictionary
    INC   SegmentDictionary::INFORMATION
    LDL   Index
    IXA   .sizeof(CodeInformation)
    LDCI  CodeInformationBits::KIND_WIDTH
    LDCI  CodeInformationBits::KIND_BIT
    LDP
    LDCI  6
    LDCI  1
    INN
    FJPL  ElseInformation

    ; Temp^.DATA_SIZE := Dictionary^.FAMILIES[Index].DATA_SIZE
    LDL   Temp
    INC   Sib::DATA_SIZE
    LDL   Dictionary
    INC   SegmentDictionary::FAMILIES
    LDL   Index
    IXA   .sizeof(Family)
    IND   Family::DATA_SIZE
    STO
    UJPL  EndInformation2

    ElseInformation:
    ; Temp^.DATA_SIZE := 0
    LDL   Temp
    INC   Sib::DATA_SIZE
    LDCI  0
    STO

    EndInformation2:
    ; Temp^.NEXT := NIL
    LDL   Temp
    INC   Sib::NEXT
    LDCN
    STO

    ; Temp^.PREVIOUS := NIL
    LDL   Temp
    INC   Sib::PREVIOUS
    LDCN
    STO

    ; Rec := Free
    LLA   Rec
    LOD   2, StartFrame::Free
    STO

    ; Free := @Free^[5]
    LDA   2, StartFrame::Free
    LOD   2, StartFrame::Free
    LDCI  5
    IXA   1
    STO

    ; Temp := Rec
    LDL   Rec
    STL   Temp

    ; Temp^.SIB := NewSib
    LDL   Temp
    INC   Erec::SIB
    LDL   NewSib
    STO

    ; Temp^.LINKS := 1
    LDL   Temp
    INC   Erec::LINKS
    LDCI  1
    STO

    ; Temp^.NEXT := NIL
    LDL   Temp
    INC   Erec::NEXT
    LDCN
    STO

    ; Recs[Last][Index] := Rec
    LDA   1, BuildSystemFrame::Recs
    LOD   1, BuildSystemFrame::Last
    IXA   16
    LDL   Index
    IXA   1
    LDL   Rec
    STO

    EndLast3:
    ; The next one.
    LDL   Index
    INCI
    STL   Index
    UJPL  WhileIndex3

    EndIndex3:
    ; UNTIL Last = Number
    LOD   1, BuildSystemFrame::Last
    LDL   Number
    EQUI
    FJPL  RepeatLast

    ; IF IsOnDisk[0][0] THEN
    LLA   IsOnDisk
    LDCI  0
    IXA   1
    LDCI  0
    IXP   16, 1
    LDP
    FJPL  Exit

    ; KernelSib := Recs[0][0]^.SIB
    LDA   1, BuildSystemFrame::Recs
    LDCI  0
    IXA   16
    LDCI  0
    IXA   1
    IND   0
    IND   Erec::SIB
    STL   KernelSib

    ; KernelSib^.BASE := Free
    LDL   KernelSib
    LDA   2, StartFrame::Free
    MOV   0, 1

    ; Free := @Free^[KernelSib^.LENGTH]
    LDA   2, StartFrame::Free
    LOD   2, StartFrame::Free
    LDL   KernelSib
    IND   Sib::LENGTH
    IXA   1
    STO

    ; UNITREAD(KernelSib^.VOLUME^.UNIT, KernelSib^.BASE, 0, KernelSib^.LENGTH * 2, KernelSib^.BLOCK, 0)
    LDL   KernelSib
    IND   Sib::VOLUME
    IND   SegmentVolume::UNIT
    LDL   KernelSib
    IND   Sib::BASE
    LDCI  0
    LDL   KernelSib
    IND   Sib::LENGTH
    LDCI  2
    MPI
    LDL   KernelSib
    IND   Sib::BLOCK
    LDCI  0
    CXG   KERNEL, Kernel::UNITREAD

    Exit:
    RPU   269
.endproc

    .byte $08                  ; not used

;; Builds the environments of the system's units, from the card's SYSTEM.PASCAL and the disk's, if there is one. A
;; segment on the disk takes the place of the card's.
.proc BuildSystem
    ; PROCEDURE BuildSystem
    .using BuildSystemFrame

    ProcedureHeader Exit, 1654

    ; MOVELEFT(SystemVector^.RECS[1 - 1]^.SIB^.VOLUME, 0, Unit, 0, 2)
    LDO   KernelData::SystemVector
    INC   Evect::RECS
    LDCI  1
    DECI
    IXA   1
    IND   0
    IND   Erec::SIB
    INC   Sib::VOLUME
    LDCI  0
    LLA   Unit
    LDCI  0
    LDCI  2
    CXG   KERNEL, Kernel::MOVELEFT

    ; Address := Free
    LOD   1, StartFrame::Free
    STL   Address

    ; Directory := Address
    LDL   Address
    STL   Directory

    ; DiskVolume := NIL
    LDCN
    STL   DiskVolume

    ; Directory^.ENTRIES[0].FILES := 0
    LDL   Directory
    LDCI  0
    IXA   .sizeof(VolumeEntry)
    INC   VolumeEntry::FILES
    LDCI  0
    STO

    ; UNITREAD(Shared^.SYSTEM_UNIT, Directory, 0, 2028, 2, 0)
    LDO   KernelData::Shared
    IND   Syscom::SYSTEM_UNIT
    LDL   Directory
    LDCI  0
    LDCI  2028
    LDCI  2
    LDCI  0
    CXG   KERNEL, Kernel::UNITREAD

    ; File := Directory^.ENTRIES[0].FILES
    LDL   Directory
    LDCI  0
    IXA   .sizeof(VolumeEntry)
    IND   VolumeEntry::FILES
    STL   File

    WhileFile:
    ; WHILE (File > 1) AND (Directory^.ENTRIES[File].TITLE <> 'SYSTEM.PASCAL') DO
    LDL   File
    LDCI  1
    LEQI
    BNOT
    LDL   Directory
    LDL   File
    IXA   .sizeof(DirectoryEntry)
    INC   DirectoryEntry::TITLE
    LCO   SystemPascalText
    EQSTR 1, 0
    BNOT
    LAND
    FJPL  EndFile

    ; File := File - 1
    LDL   File
    DECI
    STL   File
    UJPL  WhileFile

    EndFile:
    ; IF Directory^.ENTRIES[File].TITLE = 'SYSTEM.PASCAL' THEN
    LDL   Directory
    LDL   File
    IXA   .sizeof(DirectoryEntry)
    INC   DirectoryEntry::TITLE
    LCO   SystemPascalText2
    EQSTR 1, 0
    FJPL  EndEntries

    ; DiskBlock := Directory^.ENTRIES[File].FIRST_BLOCK
    LDL   Directory
    LDL   File
    IXA   .sizeof(DirectoryEntry)
    IND   DirectoryEntry::FIRST_BLOCK
    STL   DiskBlock

    ; Address := Free
    LOD   1, StartFrame::Free
    STL   Address

    ; DiskVolume := Address
    LDL   Address
    STL   DiskVolume

    ; Free := @Free^[5]
    LDA   1, StartFrame::Free
    LOD   1, StartFrame::Free
    LDCI  5
    IXA   1
    STO

    ; Address := Free
    LOD   1, StartFrame::Free
    STL   Address

    ; DiskVolume^.UNIT := Shared^.SYSTEM_UNIT
    LDL   DiskVolume
    LDO   KernelData::Shared
    IND   Syscom::SYSTEM_UNIT
    STO

    ; MOVELEFT(Directory^.ENTRIES[0].VOLUME, 0, DiskVolume^.NAME, 0, 8)
    LDL   Directory
    LDCI  0
    IXA   .sizeof(VolumeEntry)
    INC   VolumeEntry::VOLUME
    LDCI  0
    LDL   DiskVolume
    INC   SegmentVolume::NAME
    LDCI  0
    LDCI  8
    CXG   KERNEL, Kernel::MOVELEFT

    ; Directory := Address
    LDL   Address
    STL   Directory

    EndEntries:
    ; UNITREAD(Unit, Directory, 0, 2028, 2, 0)
    LDL   Unit
    LDL   Directory
    LDCI  0
    LDCI  2028
    LDCI  2
    LDCI  0
    CXG   KERNEL, Kernel::UNITREAD

    ; File := Directory^.ENTRIES[0].FILES
    LDL   Directory
    LDCI  0
    IXA   .sizeof(VolumeEntry)
    IND   VolumeEntry::FILES
    STL   File

    WhileFile2:
    ; WHILE (File > 1) AND (Directory^.ENTRIES[File].TITLE <> 'SYSTEM.PASCAL') DO
    LDL   File
    LDCI  1
    LEQI
    BNOT
    LDL   Directory
    LDL   File
    IXA   .sizeof(DirectoryEntry)
    INC   DirectoryEntry::TITLE
    LCO   SystemPascalText3
    EQSTR 1, 0
    BNOT
    LAND
    FJPL  EndFile2

    ; File := File - 1
    LDL   File
    DECI
    STL   File
    UJPL  WhileFile2

    EndFile2:
    ; CardBlock := Directory^.ENTRIES[File].FIRST_BLOCK
    LDL   Directory
    LDL   File
    IXA   .sizeof(DirectoryEntry)
    IND   DirectoryEntry::FIRST_BLOCK
    STL   CardBlock

    ; Address := Free
    LOD   1, StartFrame::Free
    STL   Address

    ; CardVolume := Address
    LDL   Address
    STL   CardVolume

    ; Free := @Free^[5]
    LDA   1, StartFrame::Free
    LOD   1, StartFrame::Free
    LDCI  5
    IXA   1
    STO

    ; CardVolume^.UNIT := Unit
    LDL   CardVolume
    LDL   Unit
    STO

    ; CardVolume^.NAME := Directory^.ENTRIES[0].VOLUME
    LDL   CardVolume
    INC   SegmentVolume::NAME
    LDL   Directory
    LDCI  0
    IXA   .sizeof(VolumeEntry)
    INC   VolumeEntry::VOLUME
    ASTR  0, 7

    ; ReadDictionaries
    CLP   UserProgram::READ_DICTIONARIES

    ; ProgramSegment := -1
    LDCI  1
    NGI
    SRO   KernelData::ProgramSegment

    ; Units := NIL
    LDCN
    STL   Units

    ; FOR Index := 0 TO 15 DO
    LDCI  0
    LDCI  15
    STL   Limit1
    STL   Index

    WhileIndex:
    LDL   Index
    LDL   Limit1
    LEQI
    FJPL  EndIndex

    ; IF Dictionaries[0].NAMES[Index] = 'KERNEL  ' THEN
    LLA   Dictionaries
    LDCI  0
    IXA   .sizeof(SegmentDictionary)
    INC   SegmentDictionary::NAMES
    LDL   Index
    IXA   4
    LCO   KernelText
    EQBYT 1, 0, 8
    FJPL  EndDictionaries

    ; KernelData := Recs[0][Index]^.DATA
    LLA   KernelData
    LLA   Recs
    LDCI  0
    IXA   16
    LDL   Index
    IXA   1
    IND   0
    MOV   0, 1

    EndDictionaries:
    ; The next one.
    LDL   Index
    INCI
    STL   Index
    UJPL  WhileIndex

    EndIndex:
    ; FOR Number := 0 TO Last DO
    LDCI  0
    LDL   Last
    STL   Limit1
    STL   Number

    WhileNumber:
    LDL   Number
    LDL   Limit1
    LEQI
    FJPL  EndNumber

    ; Dictionary := @Dictionaries[Number]
    LLA   Dictionaries
    LDL   Number
    IXA   .sizeof(SegmentDictionary)
    STL   Dictionary

    ; FOR Index := 0 TO 15 DO
    LDCI  0
    LDCI  15
    STL   Limit2
    STL   Index

    WhileIndex2:
    LDL   Index
    LDL   Limit2
    LEQI
    FJPL  EndIndex2

    ; IF Dictionary^.NAMES[Index] = 'USERPROG' THEN
    LDL   Dictionary
    INC   SegmentDictionary::NAMES
    LDL   Index
    IXA   4
    LCO   UserprogText
    EQBYT 1, 0, 8
    FJPL  EndNames

    ; ProgramSegment := Dictionary^.NUMBERS[Index].NUMBER
    LDL   Dictionary
    INC   SegmentDictionary::NUMBERS
    LDL   Index
    IXA   .sizeof(SegmentNumber)
    LDCI  SegmentNumberBits::NUMBER_WIDTH
    LDCI  SegmentNumberBits::NUMBER_BIT
    LDP
    SRO   KernelData::ProgramSegment

    EndNames:
    ; IF Dictionary^.INFORMATION[Index].KIND IN [PROGRAM, UNIT] THEN
    LDL   Dictionary
    INC   SegmentDictionary::INFORMATION
    LDL   Index
    IXA   .sizeof(CodeInformation)
    LDCI  CodeInformationBits::KIND_WIDTH
    LDCI  CodeInformationBits::KIND_BIT
    LDP
    LDCI  6
    LDCI  1
    INN
    FJPL  EndInformation2

    ; IF Dictionary^.NAMES[Index] <> 'KERNEL  ' THEN
    LDL   Dictionary
    INC   SegmentDictionary::NAMES
    LDL   Index
    IXA   4
    LCO   KernelText2
    EQBYT 1, 0, 8
    BNOT
    FJPL  ElseNames

    ; Data := Free
    LLA   Data
    LDA   1, StartFrame::Free
    MOV   0, 1

    ; Free := @Free^[Dictionary^.FAMILIES[Index].DATA_SIZE + 5]
    LDA   1, StartFrame::Free
    LOD   1, StartFrame::Free
    LDL   Dictionary
    INC   SegmentDictionary::FAMILIES
    LDL   Index
    IXA   .sizeof(Family)
    IND   Family::DATA_SIZE
    LDCI  5
    ADI
    IXA   1
    STO

    ; Data^[0] := KernelData
    LDL   Data
    LDCI  0
    IXA   1
    LDL   KernelData
    STO

    ; Address := Free
    LOD   1, StartFrame::Free
    STL   Address

    ; Vector := Address
    LDL   Address
    STL   Vector

    ; Free := @Free^[Dictionary^.FAMILIES[Index].COUNT + 2]
    LDA   1, StartFrame::Free
    LOD   1, StartFrame::Free
    LDL   Dictionary
    INC   SegmentDictionary::FAMILIES
    LDL   Index
    IXA   .sizeof(Family)
    IND   Family::COUNT
    LDCI  2
    ADI
    IXA   1
    STO

    ; FOR Other := 1 TO Dictionary^.FAMILIES[Index].COUNT DO
    LDCI  1
    LDL   Dictionary
    INC   SegmentDictionary::FAMILIES
    LDL   Index
    IXA   .sizeof(Family)
    IND   Family::COUNT
    STL   Disk
    STL   Other

    WhileOther:
    LDL   Other
    LDL   Disk
    LEQI
    FJPL  EndOther

    ; Vector^.RECS[Other - 1] := NIL
    LDL   Vector
    INC   Evect::RECS
    LDL   Other
    DECI
    IXA   1
    LDCN
    STO

    ; The next one.
    LDL   Other
    INCI
    STL   Other
    UJPL  WhileOther

    EndOther:
    ; Vector^.COUNT := Dictionary^.FAMILIES[Index].COUNT
    LDL   Vector
    LDL   Dictionary
    INC   SegmentDictionary::FAMILIES
    LDL   Index
    IXA   .sizeof(Family)
    IND   Family::COUNT
    STO

    ; Other := 0
    LDCI  0
    STL   Other

    ; MOVELEFT(Other, 0, Vector^.RECS[(Vector^.COUNT + 1) - 1], 0, 2)
    LLA   Other
    LDCI  0
    LDL   Vector
    INC   Evect::RECS
    LDL   Vector
    IND   Evect::COUNT
    INCI
    DECI
    IXA   1
    LDCI  0
    LDCI  2
    CXG   KERNEL, Kernel::MOVELEFT

    ; Vector^.RECS[1 - 1] := SystemVector^.RECS[1 - 1]
    LDL   Vector
    INC   Evect::RECS
    LDCI  1
    DECI
    IXA   1
    LDO   KernelData::SystemVector
    INC   Evect::RECS
    LDCI  1
    DECI
    IXA   1
    IND   0
    STO

    ; Vector^.RECS[1 - 1]^.LINKS := Vector^.RECS[1 - 1]^.LINKS + 1
    LDL   Vector
    INC   Evect::RECS
    LDCI  1
    DECI
    IXA   1
    IND   0
    INC   Erec::LINKS
    LDL   Vector
    INC   Evect::RECS
    LDCI  1
    DECI
    IXA   1
    IND   0
    IND   Erec::LINKS
    INCI
    STO
    UJPL  EndNames2

    ElseNames:
    ; Data := KernelData
    LLA   Data
    LLA   KernelData
    MOV   0, 1

    ; FOR Other := 2 TO 16 DO
    LDCI  2
    LDCI  16
    STL   Disk
    STL   Other

    WhileOther2:
    LDL   Other
    LDL   Disk
    LEQI
    FJPL  EndOther2

    ; Over the end of the GROM.
    UJPL  ClearEntry
    .byte $00                  ; not used

    NextGrom $4E29

    ClearEntry:
    ; SystemVector^.RECS[Other - 1] := NIL
    LDO   KernelData::SystemVector
    INC   Evect::RECS
    LDL   Other
    DECI
    IXA   1
    LDCN
    STO

    ; The next one.
    LDL   Other
    INCI
    STL   Other
    UJPL  WhileOther2

    EndOther2:
    ; Vector := SystemVector
    LDO   KernelData::SystemVector
    STL   Vector

    EndNames2:
    ; FOR OtherDictionary := 0 TO Last DO
    LDCI  0
    LDL   Last
    STL   Disk
    STL   OtherDictionary

    WhileOtherDictionary:
    LDL   OtherDictionary
    LDL   Disk
    LEQI
    FJPL  EndOtherDictionary

    ; With := @Dictionaries[OtherDictionary]
    LLA   Dictionaries
    LDL   OtherDictionary
    IXA   .sizeof(SegmentDictionary)
    STL   With

    ; FOR Other := 0 TO 15 DO
    LDCI  0
    LDCI  15
    STL   Limit3
    STL   Other

    WhileOther3:
    LDL   Other
    LDL   Limit3
    LEQI
    FJPL  EndOther3

    ; IsPart := (Other = Index) AND (OtherDictionary = Number)
    LDL   Other
    LDL   Index
    EQUI
    LDL   OtherDictionary
    LDL   Number
    EQUI
    LAND
    STL   IsPart

    ; IF With^.INFORMATION[Other].KIND = SUBSIDIARY THEN
    LDL   With
    INC   SegmentDictionary::INFORMATION
    LDL   Other
    IXA   .sizeof(CodeInformation)
    LDCI  CodeInformationBits::KIND_WIDTH
    LDCI  CodeInformationBits::KIND_BIT
    LDP
    LDCI  SegmentKind::SUBSIDIARY
    NFJ   ThenInformation
    UJPL  EndInformation

    ThenInformation:
    ; IF With^.FAMILIES[Other] = Dictionaries[Number].NAMES[Index] THEN
    LDL   With
    INC   SegmentDictionary::FAMILIES
    LDL   Other
    IXA   .sizeof(Family)
    LLA   Dictionaries
    LDL   Number
    IXA   .sizeof(SegmentDictionary)
    INC   SegmentDictionary::NAMES
    LDL   Index
    IXA   4
    EQBYT 0, 0, 8
    FJPL  EndInformation

    ; IsPart := TRUE
    LDCI  1
    STL   IsPart

    EndInformation:
    ; IF IsPart THEN
    LDL   IsPart
    FJPL  EndIsPart

    ; Rec := Recs[OtherDictionary][Other]
    LLA   Recs
    LDL   OtherDictionary
    IXA   16
    LDL   Other
    IXA   1
    IND   0
    STL   Rec

    ; Vector^.RECS[With^.NUMBERS[Other].NUMBER - 1] := Rec
    LDL   Vector
    INC   Evect::RECS
    LDL   With
    INC   SegmentDictionary::NUMBERS
    LDL   Other
    IXA   .sizeof(SegmentNumber)
    LDCI  SegmentNumberBits::NUMBER_WIDTH
    LDCI  SegmentNumberBits::NUMBER_BIT
    LDP
    DECI
    IXA   1
    LDL   Rec
    STO

    ; Rec^.VECTOR := Vector
    LDL   Rec
    INC   Erec::VECTOR
    LDL   Vector
    STO

    ; Rec^.DATA := Data
    LDL   Rec
    LLA   Data
    MOV   0, 1

    ; Rec^.SIB^.NAME := With^.NAMES[Other]
    LDL   Rec
    IND   Erec::SIB
    INC   Sib::NAME
    LDL   With
    INC   SegmentDictionary::NAMES
    LDL   Other
    IXA   4
    MOV   0, 4

    ; Rec^.SIB^.MACHINE := With^.NUMBERS[Other].MACHINE
    LDL   Rec
    IND   Erec::SIB
    INC   Sib::MACHINE
    LDL   With
    INC   SegmentDictionary::NUMBERS
    LDL   Other
    IXA   .sizeof(SegmentNumber)
    LDCI  SegmentNumberBits::MACHINE_WIDTH
    LDCI  SegmentNumberBits::MACHINE_BIT
    LDP
    STO

    ; Rec^.LINKS := Rec^.LINKS + 1
    LDL   Rec
    INC   Erec::LINKS
    LDL   Rec
    IND   Erec::LINKS
    INCI
    STO

    EndIsPart:
    ; The next one.
    LDL   Other
    INCI
    STL   Other
    UJPL  WhileOther3

    EndOther3:
    ; The next one.
    LDL   OtherDictionary
    INCI
    STL   OtherDictionary
    UJPL  WhileOtherDictionary

    EndOtherDictionary:
    ; Recs[Number][Index]^.NEXT := Units
    LLA   Recs
    LDL   Number
    IXA   16
    LDL   Index
    IXA   1
    IND   0
    INC   Erec::NEXT
    LDL   Units
    STO

    ; Units := Recs[Number][Index]
    LLA   Recs
    LDL   Number
    IXA   16
    LDL   Index
    IXA   1
    IND   0
    STL   Units

    ; Disk := @Dictionary^.PLACES[Index]
    LDL   Dictionary
    LDL   Index
    IXA   .sizeof(DiskPlace)
    STL   Disk

    ; Block := (Disk^.LENGTH DIV 256) + Recs[Number][Index]^.SIB^.BLOCK
    LDL   Disk
    IND   DiskPlace::LENGTH
    LDCI  256
    DVI
    LLA   Recs
    LDL   Number
    IXA   16
    LDL   Index
    IXA   1
    IND   0
    IND   Erec::SIB
    IND   Sib::BLOCK
    ADI
    STL   Block

    ; Place := Disk^.LENGTH MOD 256
    LDL   Disk
    IND   DiskPlace::LENGTH
    LDCI  256
    MODI
    STL   Place

    ; Count := (Dictionary^.FAMILIES[Index].REFERENCES DIV 5) - 1
    LDL   Dictionary
    INC   SegmentDictionary::FAMILIES
    LDL   Index
    IXA   .sizeof(Family)
    IND   Family::REFERENCES
    LDCI  5
    DVI
    DECI
    STL   Count

    ; IF Count <> 0 THEN
    LDL   Count
    LDCI  0
    NEQI
    FJPL  EndInformation2

    ; DiskUnit := Recs[Number][Index]^.SIB^.VOLUME^.UNIT
    LLA   Recs
    LDL   Number
    IXA   16
    LDL   Index
    IXA   1
    IND   0
    IND   Erec::SIB
    IND   Sib::VOLUME
    IND   SegmentVolume::UNIT
    STL   DiskUnit

    ; UNITREAD(DiskUnit, Buffer, 0, 512, Block, 0)
    LDL   DiskUnit
    LLA   Buffer
    LDCI  0
    LDCI  512
    LDL   Block
    LDCI  0
    CXG   KERNEL, Kernel::UNITREAD

    ; Block := Block + 1
    LDL   Block
    INCI
    STL   Block

    ; FOR Reference := 1 TO Count DO
    LDCI  1
    LDL   Count
    STL   Disk
    STL   Reference

    WhileReference:
    LDL   Reference
    LDL   Disk
    LEQI
    FJPL  EndInformation2

    ; FOR Word := 0 TO 4 DO
    LDCI  0
    LDCI  4
    STL   With
    STL   Word

    WhileWord:
    LDL   Word
    LDL   With
    LEQI
    FJPL  EndWord

    ; Entry.NAME[Word] := Buffer[Place]
    LLA   Entry
    LDL   Word
    IXA   1
    LLA   Buffer
    LDL   Place
    IXA   1
    IND   0
    STO

    ; Place := Place + 1
    LDL   Place
    INCI
    STL   Place

    ; IF Place = 256 THEN
    LDL   Place
    LDCI  256
    NFJ   ThenPlace
    UJPL  EndPlace

    ThenPlace:
    ; UNITREAD(DiskUnit, Buffer, 0, 512, Block, 0)
    LDL   DiskUnit
    LLA   Buffer
    LDCI  0
    LDCI  512
    LDL   Block
    LDCI  0
    CXG   KERNEL, Kernel::UNITREAD

    ; Block := Block + 1
    LDL   Block
    INCI
    STL   Block

    ; Place := 0
    LDCI  0
    STL   Place

    EndPlace:
    ; The next one.
    LDL   Word
    INCI
    STL   Word
    UJPL  WhileWord

    EndWord:
    ; IF Entry = '***     ' THEN
    LLA   Entry
    LCO   BuildSystemText
    EQBYT 1, 0, 8
    FJPL  ElseEntry

    ; Slot := Recs[Number][Index]^.VECTOR^.COUNT + 1
    LLA   Recs
    LDL   Number
    IXA   16
    LDL   Index
    IXA   1
    IND   0
    IND   Erec::VECTOR
    IND   Evect::COUNT
    INCI
    STL   Slot

    ; Other := Entry.NUMBER[0]
    LLA   Entry + SegmentReference::NUMBER
    LDCI  0
    LDB
    STL   Other

    ; MOVELEFT(Other, 0, Recs[Number][Index]^.VECTOR^.RECS[Slot - 1], 0, 2)
    LLA   Other
    LDCI  0
    LLA   Recs
    LDL   Number
    IXA   16
    LDL   Index
    IXA   1
    IND   0
    IND   Erec::VECTOR
    INC   Evect::RECS
    LDL   Slot
    DECI
    IXA   1
    LDCI  0
    LDCI  2
    CXG   KERNEL, Kernel::MOVELEFT
    UJPL  EndEntry

    ElseEntry:
    ; FOR OtherDictionary := 0 TO Last DO
    LDCI  0
    LDL   Last
    STL   With
    STL   OtherDictionary

    WhileOtherDictionary2:
    LDL   OtherDictionary
    LDL   With
    LEQI
    FJPL  EndEntry

    ; FOR Other := 0 TO 15 DO
    LDCI  0
    LDCI  15
    STL   Limit3
    STL   Other

    WhileOther4:
    LDL   Other
    LDL   Limit3
    LEQI
    FJPL  EndOther4

    ; IF Dictionaries[OtherDictionary].NAMES[Other] = Entry THEN
    LLA   Dictionaries
    LDL   OtherDictionary
    IXA   .sizeof(SegmentDictionary)
    INC   SegmentDictionary::NAMES
    LDL   Other
    IXA   4
    LLA   Entry
    EQBYT 0, 0, 8
    FJPL  EndDictionaries2

    ; Recs[Number][Index]^.VECTOR^.RECS[Entry.NUMBER[0] - 1] := Recs[OtherDictionary][Other]
    LLA   Recs
    LDL   Number
    IXA   16
    LDL   Index
    IXA   1
    IND   0
    IND   Erec::VECTOR
    INC   Evect::RECS
    LLA   Entry + SegmentReference::NUMBER
    LDCI  0
    LDB
    DECI
    IXA   1
    LLA   Recs
    LDL   OtherDictionary
    IXA   16
    LDL   Other
    IXA   1
    IND   0
    STO

    ; Recs[OtherDictionary][Other]^.LINKS := Recs[OtherDictionary][Other]^.LINKS + 1
    LLA   Recs
    LDL   OtherDictionary
    IXA   16
    LDL   Other
    IXA   1
    IND   0
    INC   Erec::LINKS
    LLA   Recs
    LDL   OtherDictionary
    IXA   16
    LDL   Other
    IXA   1
    IND   0
    IND   Erec::LINKS
    INCI
    STO

    EndDictionaries2:
    ; The next one.
    LDL   Other
    INCI
    STL   Other
    UJPL  WhileOther4

    EndOther4:
    ; The next one.
    LDL   OtherDictionary
    INCI
    STL   OtherDictionary
    UJPL  WhileOtherDictionary2

    EndEntry:
    ; The next one.
    LDL   Reference
    INCI
    STL   Reference
    UJPL  WhileReference

    EndInformation2:
    ; The next one.
    LDL   Index
    INCI
    STL   Index
    UJPL  WhileIndex2

    EndIndex2:
    ; The next one.
    LDL   Number
    INCI
    STL   Number
    UJPL  WhileNumber

    EndNumber:
    ; ProgramVector := NIL
    LDCN
    SRO   KernelData::ProgramVector

    ; UnitRecs := Units
    LDL   Units
    SRO   KernelData::UnitRecs

    ; SystemRecs := UnitRecs
    LDO   KernelData::UnitRecs
    SRO   KernelData::SystemRecs

    Exit:
    RPU   1654
.endproc

    .byte $AD                  ; not used

;; Makes the heap, with a mark, and puts the pool at a third of the free memory.
.proc PrepareHeap
    ; PROCEDURE PrepareHeap
    Stack = 1    ; WORD: the stack's place
    Words = 2    ; INTEGER: the words from the heap's end up to the pool
    HeapNow = 3  ; ^HeapState: <KernelData::Heap>
    First = 4    ; ^HeapMark: the mark

    ProcedureHeader Exit, 4

    ; Shared^.DIRECTORY := NIL
    LDO   KernelData::Shared
    INC   Syscom::DIRECTORY
    LDCN
    STO

    ; HeapNow := @Heap
    LAO   KernelData::Heap
    STL   HeapNow

    ; First := HeapNow^.MARK
    LDL   HeapNow
    IND   HeapState::MARK
    STL   First

    ; HeapNow^.LOCK.COUNT := 1
    ; HeapNow^.LOCK.TASKS := NIL
    LDL   HeapNow
    DUP1
    LDCI  1
    STO
    INC   HeapState::LOCK + Semaphore::TASKS
    LDCN
    STO

    ; First^.NEXT := @HeapNow^.MARK^.NEXT[4]
    LDL   First
    LDL   HeapNow
    IND   HeapState::MARK
    LDCI  4
    IXA   1
    STO

    ; HeapNow^.TOP := @HeapNow^.MARK^.NEXT[2 * 4]
    LDL   HeapNow
    INC   HeapState::TOP
    LDL   HeapNow
    IND   HeapState::MARK
    LDCI  2
    LDCI  4
    MPI
    IXA   1
    STO

    ; First^.PREVIOUS := NIL
    LDL   First
    INC   HeapMark::PREVIOUS
    LDCN
    STO

    ; First^.WORDS := 0
    LDL   First
    INC   HeapMark::WORDS
    LDCI  0
    STO

    ; First^.LAST := First^.NEXT
    LDL   First
    INC   HeapMark::LAST
    LDL   First
    MOV   0, 1

    ; First^.NEXT^.NEXT := NIL
    LDL   First
    IND   HeapMark::NEXT
    LDCN
    STO

    ; Stack := REGISTER(STACK)
    LLA   Stack
    LDCI  Register::STACK
    LPR
    STO

    ; Words := (Stack - HeapNow^.MARK) DIV (@0^[1])
    LLA   Words
    LDL   Stack
    LDL   HeapNow
    IND   HeapState::MARK
    SBI
    LDCI  0
    LDCI  1
    IXA   1
    DVI
    STO

    ; IF Words < 0 THEN
    LDL   Words
    LDCI  0
    GEQI
    FJP   ThenWords
    UJPL  ElseWords

    ThenWords:
    ; Words := ((Words + 32767) + 1) DIV 3
    LDL   Words
    LDCI  32767
    ADI
    INCI
    LDCI  3
    DVI
    STL   Words
    UJPL  EndWords

    ElseWords:
    ; Words := Words DIV 3
    LDL   Words
    LDCI  3
    DVI
    STL   Words

    EndWords:
    ; PoolBase := @HeapNow^.TOP^[Words]
    LAO   KernelData::PoolBase
    LDL   HeapNow
    IND   HeapState::TOP
    LDL   Words
    IXA   1
    STO

    Exit:
    RPU   4
.endproc

;; Loads GOTOXY as the pool's first segment. It never leaves the pool.
.proc PreparePool
    ; PROCEDURE PreparePool
    Rec = 1      ; ^Erec: the segment
    IsFound = 2  ; BOOLEAN: it was found
    HeapNow = 3  ; ^HeapState: <KernelData::Heap>
    Task = 4     ; ^Tib: the main task
    Info = 5     ; ^Sib: the segment's Sib
    Links = 6    ; ^PoolLinks: its place in the pool

    ProcedureHeader Exit, 6

    ; Rec := UnitRecs
    LDO   KernelData::UnitRecs
    STL   Rec

    RepeatIsFound:
    ; IsFound := Rec = NIL
    LDL   Rec
    LDCN
    EQUI
    STL   IsFound

    ; IF NOT IsFound THEN
    LDL   IsFound
    FJP   ThenIsFound
    UJPL  EndIsFound

    ThenIsFound:
    ; IsFound := Rec^.SIB^.NAME = 'GOTOXY  '
    LDL   Rec
    IND   Erec::SIB
    INC   Sib::NAME
    LCO   GotoxyText
    EQBYT 1, 0, 8
    STL   IsFound

    EndIsFound:
    ; IF NOT IsFound THEN
    LDL   IsFound
    FJP   ThenIsFound2
    UJPL  EndIsFound2

    ThenIsFound2:
    ; Rec := Rec^.NEXT
    LDL   Rec
    IND   Erec::NEXT
    STL   Rec

    EndIsFound2:
    ; UNTIL IsFound
    LDL   IsFound
    FJPL  RepeatIsFound

    ; FirstInPool := Rec^.SIB
    LDL   Rec
    IND   Erec::SIB
    SRO   KernelData::FirstInPool

    ; LockedSegment := FirstInPool
    LDO   KernelData::FirstInPool
    SRO   KernelData::LockedSegment

    ; HeapNow := @Heap
    LAO   KernelData::Heap
    STL   HeapNow

    ; Task := MainTask
    LDO   KernelData::MainTask
    STL   Task

    ; Info := FirstInPool
    LDO   KernelData::FirstInPool
    STL   Info

    ; Links := @Info^.PREVIOUS
    LDL   Info
    INC   Sib::PREVIOUS
    STL   Links

    ; Task^.STACK_LOW := @PoolBase^[Info^.LENGTH]
    LDL   Task
    INC   Tib::STACK_LOW
    LAO   KernelData::PoolBase
    IND   0
    LDL   Info
    IND   Sib::LENGTH
    IXA   1
    STO

    ; Info^.BASE := PoolBase
    LDL   Info
    LAO   KernelData::PoolBase
    MOV   0, 1

    ; UNITREAD(Info^.VOLUME^.UNIT, Info^.BASE, 0, Info^.LENGTH * 2, Info^.BLOCK, 0)
    LDL   Info
    IND   Sib::VOLUME
    IND   SegmentVolume::UNIT
    LDL   Info
    IND   Sib::BASE
    LDCI  0
    LDL   Info
    IND   Sib::LENGTH
    LDCI  2
    MPI
    LDL   Info
    IND   Sib::BLOCK
    LDCI  0
    CXG   KERNEL, Kernel::UNITREAD

    ; Info^.RESIDENCY := 1
    LDL   Info
    INC   Sib::RESIDENCY
    LDCI  1
    STO

    ; Info^.LINKS := Info^.LINKS + 1
    LDL   Info
    INC   Sib::LINKS
    LDL   Info
    IND   Sib::LINKS
    INCI
    STO

    ; Links^.NEXT := FirstInPool
    LDL   Links
    INC   PoolLinks::NEXT
    LDO   KernelData::FirstInPool
    STO

    ; Links^.PREVIOUS := FirstInPool
    LDL   Links
    LDO   KernelData::FirstInPool
    STO

    Exit:
    RPU   6
.endproc

    .byte $00, $09             ; not used

;; Prepares the semaphores for tasks and faults.
.proc PrepareTasks
    ; PROCEDURE PrepareTasks
    TasksNow = 1  ; ^TaskState: <KernelData::Tasks>

    ProcedureHeader Exit, 1

    ; TasksNow := @Tasks
    LAO   KernelData::Tasks
    STL   TasksNow

    ; TasksNow^.LOCK.COUNT := 1
    ; TasksNow^.LOCK.TASKS := NIL
    LDL   TasksNow
    INC   TaskState::LOCK
    DUP1
    LDCI  1
    STO
    INC   Semaphore::TASKS
    LDCN
    STO

    ; TasksNow^.DONE.COUNT := 0
    ; TasksNow^.DONE.TASKS := NIL
    LDL   TasksNow
    DUP1
    LDCI  0
    STO
    INC   TaskState::DONE + Semaphore::TASKS
    LDCN
    STO

    ; TasksNow^.COUNT := 0
    LDL   TasksNow
    INC   TaskState::COUNT
    LDCI  0
    STO

    ; Shared^.FAULT.REAL.COUNT := 1
    ; Shared^.FAULT.REAL.TASKS := NIL
    LDO   KernelData::Shared
    INC   Syscom::FAULT
    DUP1
    LDCI  1
    STO
    INC   FaultSemaphore::REAL + Semaphore::TASKS
    LDCN
    STO

    ; Shared^.FAULT.MESSAGE_READY.COUNT := 0
    ; Shared^.FAULT.MESSAGE_READY.TASKS := NIL
    LDO   KernelData::Shared
    INC   Syscom::FAULT + FaultSemaphore::MESSAGE_READY
    DUP1
    LDCI  0
    STO
    INC   Semaphore::TASKS
    LDCN
    STO

    Exit:
    RPU   1
.endproc

;; Builds the system's environment, the heap, the pool and the tasks, and runs the kernel.
.proc Start
    ; PROCEDURE Start
    .using StartFrame

    ProcedureHeader Exit, 2

    ; UNITCLEAR(1)
    LDCI  1
    CXG   KERNEL, Kernel::UNITCLEAR

    ; SystemVector := REGISTER(ENVIRONMENT)
    LAO   KernelData::SystemVector
    LDCI  2
    NGI
    LPR
    STO

    ; MainTask := REGISTER(TASK)
    LAO   KernelData::MainTask
    LDCI  1
    NGI
    LPR
    STO

    ; Free := REGISTER(STACK_LOW)
    LLA   Free
    LDCI  Register::STACK_LOW
    LPR
    STO

    ; PrepareTask(IdleTask, 120, 1)
    LAO   KernelData::IdleTask
    LDCI  120
    LDCI  1
    CLP   UserProgram::PREPARE_TASK

    ; PrepareTask(FaultTask, 250, 255)
    LAO   KernelData::FaultTask
    LDCI  250
    LDCI  255
    CLP   UserProgram::PREPARE_TASK

    ; UsesReals := FALSE
    LDCI  0
    SRO   KernelData::UsesReals

    ; BuildSystem
    CLP   UserProgram::BUILD_SYSTEM

    ; IF (Free > 0) OR (Free < -24576) THEN
    LDL   Free
    LDCI  0
    LEQI
    BNOT
    LDL   Free
    LDCI  24576
    NGI
    GEQI
    BNOT
    LOR
    FJPL  EndFree

    ; Free := -24576
    LDCI  24576
    NGI
    STL   Free

    EndFree:
    ; Heap.MARK := Free
    LAO   KernelData::Heap
    INC   HeapState::MARK
    LLA   Free
    MOV   0, 1

    ; PrepareHeap
    CLP   UserProgram::PREPARE_HEAP

    ; PreparePool
    CLP   UserProgram::PREPARE_POOL

    ; PrepareTasks
    CLP   UserProgram::PREPARE_TASKS

    ; HasDebugger := FALSE
    LDCI  0
    SRO   KernelData::HasDebugger

    ; IsHeapFault := FALSE
    LDCI  0
    SRO   KernelData::IsHeapFault

    ; NoRoom := FALSE
    LDCI  0
    SRO   KernelData::NoRoom

    ; ChangedUnits := []
    LAO   KernelData::ChangedUnits
    LDCI  0
    ADJ   3
    STM   3

    ; SystemVector^.RECS[ProgramSegment - 1] := NIL
    LDO   KernelData::SystemVector
    INC   Evect::RECS
    LDO   KernelData::ProgramSegment
    DECI
    IXA   1
    LDCN
    STO

    ; Own := REGISTER(MARK)
    LLA   Own
    LDCI  Register::MARK
    LPR
    STO

    ; REGISTER(STACK) := Own^.DYNAMIC_LINK^.DYNAMIC_LINK
    LDCI  Register::STACK
    LDL   Own
    IND   Mscw::DYNAMIC_LINK
    IND   Mscw::DYNAMIC_LINK
    SPR

    ; Run
    CXGL  KERNEL, Kernel::RUN

    Exit:
    RPU   2
.endproc

    .byte $00, $0A             ; not used

;; The system's start: the interpreter runs it as the program.
.proc Main
    ; PROCEDURE Main

    ProcedureHeader Exit, 0

    ; Start
    CLP   UserProgram::START

    Exit:
    RPU   0
.endproc

;; The constants of <UserProgramCode>: first where the reals that need converting are, and how many.
ConstantPool:
    .dbyt 1, 0

;; A text of <ReadDictionaries>.
TooManyDictsText:
    String "too many dicts", $73

;; A text of <BuildSystem>.
SystemPascalText:
    String "SYSTEM.PASCAL"

;; A text of <BuildSystem>.
SystemPascalText2:
    String "SYSTEM.PASCAL"

;; A text of <BuildSystem>.
SystemPascalText3:
    String "SYSTEM.PASCAL"

;; Characters of <BuildSystem>.
KernelText:
    .byte "KERNEL  "

;; Characters of <BuildSystem>.
UserprogText:
    .byte "USERPROG"

;; Characters of <BuildSystem>.
KernelText2:
    .byte "KERNEL  "

;; Characters of <BuildSystem>.
BuildSystemText:
    .byte "***     "

;; Characters of <PreparePool>.
GotoxyText:
    .byte "GOTOXY  "

;; The procedure dictionary of <UserProgramCode>: where each procedure's data size is, in words, the last procedure
;; first.
ProcedureDictionary:
    .dbyt (PrepareTasks + 2 - SegmentStart) / 2 ; 8
    .dbyt (PreparePool + 2 - SegmentStart) / 2 ; 7
    .dbyt (PrepareHeap + 2 - SegmentStart) / 2 ; 6
    .dbyt (ReadDictionaries + 2 - SegmentStart) / 2 ; 5
    .dbyt (BuildSystem + 2 - SegmentStart) / 2 ; 4
    .dbyt (PrepareTask + 2 - SegmentStart) / 2 ; 3
    .dbyt (Start + 2 - SegmentStart) / 2     ; 2
    .dbyt (Main + 2 - SegmentStart) / 2      ; 1

;; How many entries <ProcedureDictionary> has.
ProcedureCount:
    .dbyt 8

;; Where <UserProgramCode> ends, without the list of the segments that it uses.
SegmentEnd:

.endscope
