; retrocore: style=strict

; The operating system of the P-Code card, continued from Ti99PcodeSystem.asm: the command line.

;; GETCMD: the command line, and what a command needs before its program can run: the segments' environment, the files
;; and the work file.
.scope GetCommandCode

.using KernelSegments

;; Where <GetCommandCode> starts.
SegmentStart:
    SegmentHeader "GETCMD  ", SegmentStart, 0, 0

;; The variables of <RunCommands>, which procedures inside it use too.
.scope RunCommandsFrame

;; <State>: the state before
LastState = 116

;; <State>: what to do next
Result = 117

;; CHAR: the command's key
Command = 1

;; WORD: not used
Unused = 2

;; STRING[80]: an error's message
Message = 3

;; STRING[19]: the name of the system's library
SystemLibrary = 44

;; WORD: a record in use, or a text in work
Temp = 54

.endscope

;; The variables of <LoadProgram>, which procedures inside it use too.
.scope LoadProgramFrame

;; WORD: the file's name
NamePlace = 2776

;; source: the name's segment
NameRec = 2775

;; BOOLEAN: whether the linker may run first
ShouldLink = 2774

;; ^STRING[80]: gets an error's message
Message = 2773

;; BOOLEAN: whether the program is ready
Result = 2777

;; BOOLEAN: no program's segment was found yet
IsSearching = 1

;; INTEGER: the buffer that was filled last
LastBuffer = 2

;; INTEGER: the segment's place in the dictionaries
Index = 3

;; INTEGER: the library
Library = 4

;; INTEGER: how many libraries there are
LibraryCount = 5

;; BOOLEAN: <KernelData::UserLibrary> wasn't read yet
IsUnread = 6

;; ^<Evect>: the last environment in the chain of initializations
Chain = 7

;; ^<Erec>: a unit
Rec = 8

;; WORD: where a segment goes
Place = 9

;; <SegmentEntry>: the program's segment
Entry = 10

;; ARRAY[5] OF <DictionaryBuffer>: the dictionaries that were read last
Buffers = 31

;; ARRAY[31] OF <LibraryEntry>: the libraries. 0 is the program's own file
Libraries = 1351

;; WORD: a record in use, or a text in work
Temp1 = 2684

;; WORD: a record in use
Temp2 = 2685

;; WORD: a record in use
Temp3 = 2686

;; STRING[80]: the file's name
Name = 2732

.endscope

;; The variables of <GetSegment>, which procedures inside it use too.
.scope GetSegmentFrame

;; ^INTEGER: its place in the dictionaries. It gets -1 after the last dictionary
Index = 8

;; INTEGER: the library
Library = 7

;; ^<SegmentEntry>: gets it
Entry = 6

;; INTEGER: the place in the dictionary
Place = 1

;; INTEGER: the buffer
Number = 2

;; BOOLEAN: there is a dictionary
IsThere = 3

;; ^<DictionaryBuffer>: the buffer
Buffer = 4

;; ^<SegmentDictionary>: the dictionary
Dictionary = 5

.endscope

;; The variables of <BuildUnit>, which procedures inside it use too.
.scope BuildUnitFrame

;; ^4 WORDS: the name
NamePlace = 163

;; source: the name's segment
NameRec = 162

;; <SegmentKind>: whether it is a program or a unit
Kind = 161

;; ^<Erec>: the unit, or NIL
Result = 164

;; ^<Evect>: its environment
Vector = 1

;; INTEGER: the place of a segment in the dictionaries
Place = 2

;; INTEGER: the library
Library = 3

;; INTEGER: the unit's place in the dictionaries
Index = 4

;; INTEGER: the words of global data
Words = 5

;; ^WORD: the global data
Data = 6

;; ^<SegmentVolume>: the library's volume
Volume = 7

;; ^<Erec>: the unit
Rec = 8

;; BOOLEAN: it wasn't found yet
IsSearching = 9

;; STRING[80]: its name without blanks
Text = 10

;; <SegmentEntry>: the unit's segment
Entry = 51

;; <SegmentEntry>: one of its segments
Part = 72

;; STRING[31]: the message when there is no room
NoRoomText = 93

;; STRING[95]: a text in work
Temp = 109

;; 4 WORDS: the name
Name = 157

.endscope

;; The variables of <Execute>, which procedures inside it use too.
.scope ExecuteFrame

;; INTEGER: the place in the text
Place = 1

;; STRING[255]: the redirections
Changes = 2

;; STRING[255]: the program's name
Name = 130

;; STRING[80]: an error's message
Message = 258

;; BOOLEAN: the program comes from the tape
IsTape = 299

;; STRING[80]: its name
TapeName = 300

;; STRING[255]: a text in work
Temp = 341

.endscope

;; The variables of <RunMenu>, which procedures inside it use too.
.scope RunMenuFrame

;; INTEGER: how many lines there are, with the last one for Pascal
Count = 1

;; INTEGER: the user's
Choice = 2

;; INTEGER: a line
Index = 3

;; ARRAY[9] OF <MenuEntry>: the menu
Entries = 4

;; <FileInformation>: the menu's file, then not used
File = 193

;; STRING[80]: the program's name
Name = 485

;; STRING[23]: a text in work
Temp = 526

.endscope

;; Ends <RunCommands>, and gives the kernel the next state.
.proc Leave
    ; PROCEDURE Leave(Next: State)
    Next = 1  ; State: what to do next

    ProcedureHeader Exit, 0

    ; Result := Next
    LDL   Next
    STR   1, RunCommandsFrame::Result

    ; Exit(GetCommand::RunCommands)
    LDCI  GETCMD
    LDCI  GetCommand::RUN_COMMANDS
    LDCI  0
    CXG   KERNEL, Kernel::EXIT

    Exit:
    RPU   1
.endproc

    .byte $00                  ; not used

;; Changes a text's small letters to capitals.
.proc ToCapitals
    ; PROCEDURE ToCapitals(Text: ^STRING[255])
    Text = 3   ; ^STRING[255]: the text
    Index = 1  ; INTEGER: the character
    Last = 2   ; INTEGER: the last one

    ProcedureHeader Exit, 2

    ; FOR Index := 1 TO LENGTH(Text^) DO
    LDCI  1
    LDL   Text
    LDCI  0
    LDB
    STL   Last
    STL   Index

    WhileIndex:
    LDL   Index
    LDL   Last
    LEQI
    FJPL  Exit

    ; IF Text^[Index] IN ['a'..'z'] THEN
    LDL   Text
    LDL   Index
    LDB
    LDC   ToCapitalsSet, 8
    LDCI  8
    INN
    FJPL  EndText

    ; Text^[Index] := (Text^[Index] + 'A') - 97
    LDL   Text
    LDL   Index
    LDL   Text
    LDL   Index
    LDB
    LDCI  'A'
    ADI
    LDCI  97
    SBI
    STB

    EndText:
    ; The next one.
    LDL   Index
    INCI
    STL   Index
    UJPL  WhileIndex

    Exit:
    RPU   3
.endproc

    .byte $00                  ; not used

;; Ends <LoadProgram> with a message.
.proc Fail
    ; PROCEDURE Fail(TextPlace: WORD)
    TextPlace = 43  ; WORD: the message
    TextRec = 42    ; WORD: its segment
    Text = 1        ; STRING[80]: the message

    ProcedureHeader Exit, 41

    ; Text := the parameter
    LLA   Text
    LLA   TextRec
    CSP   80

    ; Message^ := Text
    LOD   1, LoadProgramFrame::Message
    LLA   Text
    ASTR  0, 80

    ; Exit(GetCommand::LoadProgram)
    LDCI  GETCMD
    LDCI  GetCommand::LOAD_PROGRAM
    LDCI  0
    CXG   KERNEL, Kernel::EXIT

    Exit:
    RPU   43
.endproc

    .byte $00                  ; not used

;; Gives back what the last program's environments took on the heap.
.proc FreeProgram
    ; PROCEDURE FreeProgram
    Rec = 1     ; ^Erec: a unit
    Vector = 2  ; ^Evect: its environment
    Number = 3  ; INTEGER: the segment's number there
    Temp = 4    ; WORD: the last number, or a record in use
    With = 5    ; ^Evect: the same as Vector
    Part = 6    ; ^Erec: the segment
    Info = 7    ; ^Sib: the segment's Sib
    Links = 8   ; ^PoolLinks: its place in the pool

    ProcedureHeader Exit, 8

    ; IF UsesReals THEN
    LDO   KernelData::UsesReals
    FJPL  EndUsesReals

    ; UnlockSegments('REALOPS')
    LCO   RealopsText
    LDCI  Register::REC
    LPR
    CXG   EXTRAHEA, ExtraHeap::UNLOCK_SEGMENTS

    EndUsesReals:
    ; UsesReals := FALSE
    LDCI  0
    SRO   KernelData::UsesReals

    ; Rec := UnitRecs
    LDO   KernelData::UnitRecs
    STL   Rec

    WhileUnitRecs:
    ; WHILE UnitRecs <> SystemRecs DO
    LDO   KernelData::UnitRecs
    LDO   KernelData::SystemRecs
    NEQI
    FJPL  EndUnitRecs

    ; UnitRecs := Rec^.NEXT
    LDL   Rec
    IND   Erec::NEXT
    SRO   KernelData::UnitRecs

    ; Dispose(Rec, Rec^.SIB^.DATA_SIZE)
    LDL   Rec
    LDL   Rec
    IND   Erec::SIB
    IND   Sib::DATA_SIZE
    CXG   EXTRAHEA, ExtraHeap::DISPOSE

    ; Dispose(Rec^.SIB^.VOLUME, 5)
    LDL   Rec
    IND   Erec::SIB
    INC   Sib::VOLUME
    LDCI  5
    CXG   EXTRAHEA, ExtraHeap::DISPOSE

    ; Vector := Rec^.VECTOR
    LDL   Rec
    IND   Erec::VECTOR
    STL   Vector

    ; FOR Number := 1 TO Vector^.COUNT DO
    LDCI  1
    LDL   Vector
    IND   Evect::COUNT
    STL   Temp
    STL   Number

    WhileNumber:
    LDL   Number
    LDL   Temp
    LEQI
    FJPL  EndNumber

    ; With := Vector
    LDL   Vector
    STL   With

    ; Part := With^.RECS[Number - 1]
    LDL   With
    INC   Evect::RECS
    LDL   Number
    DECI
    IXA   1
    IND   0
    STL   Part

    ; Info := Part^.SIB
    LDL   Part
    IND   Erec::SIB
    STL   Info

    ; IF With^.RECS[Number - 1] <> NIL THEN
    LDL   With
    INC   Evect::RECS
    LDL   Number
    DECI
    IXA   1
    IND   0
    LDCN
    NEQI
    FJPL  EndRecs

    ; IF Number = With^.RECS[(With^.COUNT + 1) - 1] THEN
    LDL   Number
    LDL   With
    INC   Evect::RECS
    LDL   With
    IND   Evect::COUNT
    INCI
    DECI
    IXA   1
    IND   0
    NFJ   ThenNumber
    UJPL  ElseNumber

    ThenNumber:
    ; With^.RECS[Number - 1] := NIL
    LDL   With
    INC   Evect::RECS
    LDL   Number
    DECI
    IXA   1
    LDCN
    STO
    UJPL  EndRecs

    ElseNumber:
    ; IF Part^.VECTOR = Vector THEN
    LDL   Part
    IND   Erec::VECTOR
    LDL   Vector
    NFJ   ThenRecs
    UJPL  EndRecs

    ThenRecs:
    ; IF Info^.BASE <> NIL THEN
    LDL   Info
    IND   Sib::BASE
    LDCN
    EFJ   ThenBase
    UJPL  ElseBase

    ThenBase:
    ; IF Info^.RESIDENCY = -1 THEN
    LDL   Info
    IND   Sib::RESIDENCY
    LDCI  1
    NGI
    NFJ   ThenResidency
    UJPL  ElseResidency

    ThenResidency:
    ; Dispose(Info, Info^.LENGTH)
    LDL   Info
    LDL   Info
    IND   Sib::LENGTH
    CXG   EXTRAHEA, ExtraHeap::DISPOSE

    ; Dispose(Part^.SIB, 17)
    LDL   Part
    INC   Erec::SIB
    LDCI  17
    CXG   EXTRAHEA, ExtraHeap::DISPOSE
    UJPL  EndResidency

    ElseResidency:
    ; Info^.LINKS := 0
    LDL   Info
    INC   Sib::LINKS
    LDCI  0
    STO

    EndResidency:
    UJPL  EndBase

    ElseBase:
    ; IF Shared^.HAS_VIDEO_POOL AND (Info^.VIDEO_BASE <> 0) THEN
    LDO   KernelData::Shared
    IND   Syscom::HAS_VIDEO_POOL
    LDL   Info
    IND   Sib::VIDEO_BASE
    LDCI  0
    NEQI
    LAND
    FJPL  EndHasVideoPool

    ; Links := @Info^.PREVIOUS
    LDL   Info
    INC   Sib::PREVIOUS
    STL   Links

    ; Info^.VIDEO_BASE := 0
    LDL   Info
    INC   Sib::VIDEO_BASE
    LDCI  0
    STO

    ; IF Links^.PREVIOUS <> NIL THEN
    LDL   Links
    IND   PoolLinks::PREVIOUS
    LDCN
    EFJ   ThenPrevious
    UJPL  ElsePrevious

    ThenPrevious:
    ; Links^.PREVIOUS^.NEXT := Links^.NEXT
    LDL   Links
    IND   PoolLinks::PREVIOUS
    INC   Sib::NEXT
    LDL   Links
    IND   PoolLinks::NEXT
    STO
    UJPL  EndPrevious

    ElsePrevious:
    ; Shared^.VIDEO_POOL := Links^.NEXT
    LDO   KernelData::Shared
    INC   Syscom::VIDEO_POOL
    LDL   Links
    IND   PoolLinks::NEXT
    STO

    EndPrevious:
    ; IF Links^.NEXT <> NIL THEN
    LDL   Links
    IND   PoolLinks::NEXT
    LDCN
    EFJ   ThenHasVideoPool
    UJPL  EndHasVideoPool

    ThenHasVideoPool:
    ; Links^.NEXT^.PREVIOUS := Links^.PREVIOUS
    LDL   Links
    IND   PoolLinks::NEXT
    INC   Sib::PREVIOUS
    LDL   Links
    IND   PoolLinks::PREVIOUS
    STO

    EndHasVideoPool:
    ; Dispose(Part^.SIB, 17)
    LDL   Part
    INC   Erec::SIB
    LDCI  17
    CXG   EXTRAHEA, ExtraHeap::DISPOSE

    EndBase:
    ; IF Number = 2 THEN
    LDL   Number
    LDCI  2
    NFJ   ThenNumber2
    UJPL  ElseNumber2

    ThenNumber2:
    ; Dispose(With^.RECS[Number - 1], 5)
    LDL   With
    INC   Evect::RECS
    LDL   Number
    DECI
    IXA   1
    LDCI  5
    CXG   EXTRAHEA, ExtraHeap::DISPOSE
    UJPL  EndRecs

    ElseNumber2:
    ; Dispose(With^.RECS[Number - 1], 3)
    LDL   With
    INC   Evect::RECS
    LDL   Number
    DECI
    IXA   1
    LDCI  3
    CXG   EXTRAHEA, ExtraHeap::DISPOSE

    EndRecs:
    ; The next one.
    LDL   Number
    INCI
    STL   Number
    UJPL  WhileNumber

    EndNumber:
    ; Dispose(Vector, Vector^.COUNT + 2)
    LLA   Vector
    LDL   Vector
    IND   Evect::COUNT
    LDCI  2
    ADI
    CXG   EXTRAHEA, ExtraHeap::DISPOSE

    ; Rec := NIL
    LDCN
    STL   Rec

    ; Rec := UnitRecs
    LDO   KernelData::UnitRecs
    STL   Rec
    UJPL  WhileUnitRecs

    EndUnitRecs:
    ; SystemVector^.RECS[ProgramSegment - 1] := NIL
    LDO   KernelData::SystemVector
    INC   Evect::RECS
    LDO   KernelData::ProgramSegment
    DECI
    IXA   1
    LDCN
    STO

    ; ProgramVector := NIL
    LDCN
    SRO   KernelData::ProgramVector

    ; Rec := SystemRecs
    LDO   KernelData::SystemRecs
    STL   Rec

    WhileRec:
    ; WHILE Rec <> NIL DO
    LDL   Rec
    LDCN
    EFJ   GoOn
    UJPL  Exit

    GoOn:
    ; Vector := Rec^.VECTOR
    LDL   Rec
    IND   Erec::VECTOR
    STL   Vector

    ; Temp := Vector
    LDL   Vector
    STL   Temp

    ; Number := Temp^.RECS[(Temp^.COUNT + 1) - 1]
    LDL   Temp
    INC   Evect::RECS
    LDL   Temp
    IND   Evect::COUNT
    INCI
    DECI
    IXA   1
    IND   0
    STL   Number

    ; IF (Number <> 0) AND (Temp^.RECS[Number - 1] <> NIL) THEN
    LDL   Number
    LDCI  0
    NEQI
    LDL   Temp
    INC   Evect::RECS
    LDL   Number
    DECI
    IXA   1
    IND   0
    LDCN
    NEQI
    LAND
    FJPL  EndNumber2

    ; IF Vector <> SystemVector THEN
    LDL   Vector
    LDO   KernelData::SystemVector
    EFJ   ThenNumber3
    UJPL  EndNumber2

    ThenNumber3:
    ; Temp^.RECS[Number - 1] := NIL
    LDL   Temp
    INC   Evect::RECS
    LDL   Number
    DECI
    IXA   1
    LDCN
    STO

    EndNumber2:
    ; Rec := Rec^.NEXT
    LDL   Rec
    IND   Erec::NEXT
    STL   Rec
    UJPL  WhileRec

    Exit:
    RPU   8
.endproc

;; Takes the segments that no program uses any more out of the pool.
.proc CleanPool
    ; PROCEDURE CleanPool
    Next = 1   ; ^Sib: the segment after it
    Info = 2   ; ^Sib: the segment
    First = 3  ; ^Sib: the one that always stays
    Links = 4  ; ^PoolLinks: its place in the pool

    ProcedureHeader Exit, 4

    ; First := LockedSegment
    LDO   KernelData::LockedSegment
    STL   First

    ; Info := First
    LDL   First
    STL   Info

    RepeatInfo:
    ; Next := Info^.NEXT
    LDL   Info
    IND   Sib::NEXT
    STL   Next

    ; IF Info^.LINKS = 0 THEN
    LDL   Info
    IND   Sib::LINKS
    LDCI  0
    NFJ   ThenLinks
    UJPL  EndLinks

    ThenLinks:
    ; Links := @Info^.PREVIOUS
    LDL   Info
    INC   Sib::PREVIOUS
    STL   Links

    ; Links^.PREVIOUS^.NEXT := Links^.NEXT
    LDL   Links
    IND   PoolLinks::PREVIOUS
    INC   Sib::NEXT
    LDL   Links
    IND   PoolLinks::NEXT
    STO

    ; Links^.NEXT^.PREVIOUS := Links^.PREVIOUS
    LDL   Links
    IND   PoolLinks::NEXT
    INC   Sib::PREVIOUS
    LDL   Links
    IND   PoolLinks::PREVIOUS
    STO

    ; IF FirstInPool = Info THEN
    LDO   KernelData::FirstInPool
    LDL   Info
    NFJ   ThenFirstInPool
    UJPL  EndFirstInPool

    ThenFirstInPool:
    ; FirstInPool := Links^.NEXT
    LDL   Links
    IND   PoolLinks::NEXT
    SRO   KernelData::FirstInPool

    EndFirstInPool:
    ; Dispose(Info, 17)
    LLA   Info
    LDCI  17
    CXG   EXTRAHEA, ExtraHeap::DISPOSE

    EndLinks:
    ; Info := Next
    LDL   Next
    STL   Info

    ; UNTIL Info = First
    LDL   Info
    LDL   First
    NFJ   ThenInfo
    UJPL  RepeatInfo

    ThenInfo:
    ; ExecError(NIL, 0, HEAP_FAULT)
    LDCN
    LDCI  0
    LDCI  ExecutionError::HEAP_FAULT
    CXG   KERNEL, Kernel::EXEC_ERROR

    Exit:
    RPU   4
.endproc

    .byte $00, $02             ; not used

;; Forgets the dictionaries that were read.
.proc ClearBuffers
    ; PROCEDURE ClearBuffers
    Index = 1   ; INTEGER: the buffer
    Last = 2    ; INTEGER: the last one
    Buffer = 3  ; ^DictionaryBuffer: the same
    Place = 4   ; ^BufferPlace: what it holds

    ProcedureHeader Exit, 4

    ; FOR Index := 0 TO 4 DO
    LDCI  0
    LDCI  4
    STL   Last
    STL   Index

    WhileIndex:
    LDL   Index
    LDL   Last
    LEQI
    FJPL  EndIndex

    ; Buffer := @Buffers[Index]
    LDA   1, LoadProgramFrame::Buffers
    LDL   Index
    IXA   .sizeof(DictionaryBuffer)
    STL   Buffer

    ; Place := @Buffer^.PLACE
    LDL   Buffer
    INC   DictionaryBuffer::PLACE
    STL   Place

    ; Place^.LIBRARY := -1
    LDL   Place
    LDCI  1
    NGI
    STO

    ; Place^.NUMBER := -1
    LDL   Place
    INC   BufferPlace::NUMBER
    LDCI  1
    NGI
    STO

    ; The next one.
    LDL   Index
    INCI
    STL   Index
    UJPL  WhileIndex

    EndIndex:
    ; IsUnread := TRUE
    LDCI  1
    STR   1, LoadProgramFrame::IsUnread

    ; LibraryCount := 1
    LDCI  1
    STR   1, LoadProgramFrame::LibraryCount

    ; LastBuffer := -1
    LDCI  1
    NGI
    STR   1, LoadProgramFrame::LastBuffer

    Exit:
    RPU   4
.endproc

;; Reads the names of the program's libraries from <KernelData::UserLibrary>: a text with a name in each line.
;; SYSTEM.LIBRARY comes last, unless the text has it.
.proc ReadLibraries
    ; PROCEDURE ReadLibraries
    Count = 1     ; INTEGER: the library
    End = 2       ; INTEGER: the end of the line, then of the name
    Start = 3     ; INTEGER: the start of the line, then of the name
    Next = 4      ; INTEGER: the start of the next line
    Blanks = 5    ; INTEGER: the blanks around the name
    Length = 6    ; INTEGER: the name's length
    Unit = 7      ; INTEGER: the text's unit
    EndBlock = 8  ; INTEGER: the block after the text
    Block = 9     ; INTEGER: the next block
    IsThere = 10  ; BOOLEAN: there is a text, or a whole line
    IsAtEnd = 11  ; BOOLEAN: all blocks were read
    Page = 12     ; ARRAY[1024] OF CHAR: a page of the text
    Temp = 524    ; WORD: a record in use, or a text in work

    ProcedureHeader Exit, 538

    ; Count := 1
    LDCI  1
    STL   Count

    ; Open(Work.CODE_FILE, UserLibrary, TRUE, NIL)
    LAO   KernelData::Work
    IND   WorkState::CODE_FILE
    LAO   KernelData::UserLibrary
    LDCN
    LDCI  1
    LDCN
    CXG   FILEOPS, FileOps::OPEN

    ; IsThere := IORESULT = NO_ERROR
    LDCI  0
    CXG   KERNEL, Kernel::IORESULT
    LDCI  IoResult::NO_ERROR
    EQUI
    STL   IsThere

    ; IF NOT IsThere THEN
    LDL   IsThere
    FJP   ThenIsThere
    UJPL  EndIsThere

    ThenIsThere:
    ; Temp := 0
    ; Concatenate(Temp, UserLibrary, 23)
    ; Concatenate(Temp, '.TEXT', 28)
    ; Open(Work.CODE_FILE, Temp, TRUE, NIL)
    LAO   KernelData::Work
    IND   WorkState::CODE_FILE
    LDCI  0
    STL   Temp
    LLA   Temp
    LAO   KernelData::UserLibrary
    LDCN
    LDCI  23
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp
    LCO   TextText
    LDCI  Register::REC
    LPR
    LDCI  28
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp
    LDCN
    LDCI  1
    LDCN
    CXG   FILEOPS, FileOps::OPEN

    ; IsThere := IORESULT = NO_ERROR
    LDCI  0
    CXG   KERNEL, Kernel::IORESULT
    LDCI  IoResult::NO_ERROR
    EQUI
    STL   IsThere

    ; IF IsThere THEN
    LDL   IsThere
    FJPL  EndIsThere

    ; Temp := 0
    ; Concatenate(Temp, UserLibrary, 23)
    ; Concatenate(Temp, '.TEXT', 28)
    ; UserLibrary := Temp
    LAO   KernelData::UserLibrary
    LDCI  0
    STL   Temp
    LLA   Temp
    LAO   KernelData::UserLibrary
    LDCN
    LDCI  23
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp
    LCO   TextText2
    LDCI  Register::REC
    LPR
    LDCI  28
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp
    ASTR  0, 23

    EndIsThere:
    ; IF IsThere THEN
    LDL   IsThere
    FJPL  EndIsThere3

    ; Temp := Work.CODE_FILE
    LAO   KernelData::Work
    IND   WorkState::CODE_FILE
    STL   Temp

    ; IF Temp^.HEADER.KIND_WORD.KIND <> TEXT THEN
    LDL   Temp
    INC   FileInformation::HEADER + DirectoryEntry::KIND_WORD
    LDCI  KindWordBits::KIND_WIDTH
    LDCI  KindWordBits::KIND_BIT
    LDP
    LDCI  FileKind::TEXT
    EFJ   ThenKind
    UJPL  EndKind

    ThenKind:
    ; Fail('Library File not Text')
    LCO   LibraryFileNotTextText
    LDCI  Register::REC
    LPR
    CIP   1, GetCommand::FAIL

    EndKind:
    ; Block := Temp^.HEADER.FIRST_BLOCK + 2
    LDL   Temp
    IND   FileInformation::HEADER
    LDCI  2
    ADI
    STL   Block

    ; EndBlock := Temp^.HEADER.END_BLOCK
    LDL   Temp
    IND   FileInformation::HEADER + DirectoryEntry::END_BLOCK
    STL   EndBlock

    ; Unit := Temp^.UNIT
    LDL   Temp
    IND   FileInformation::UNIT
    STL   Unit

    ; IsAtEnd := FALSE
    LDCI  0
    STL   IsAtEnd

    WhileIsAtEnd:
    ; WHILE NOT IsAtEnd DO
    LDL   IsAtEnd
    LNOT
    FJPL  EndIsAtEnd

    ; UNITREAD(Unit, Page, 0, 1024, Block, 0)
    LDL   Unit
    LLA   Page
    LDCI  0
    LDCI  1024
    LDL   Block
    LDCI  0
    CXG   KERNEL, Kernel::UNITREAD

    ; Block := Block + 2
    LDL   Block
    LDCI  2
    ADI
    STL   Block

    ; IsAtEnd := Block = EndBlock
    LDL   Block
    LDL   EndBlock
    EQUI
    STL   IsAtEnd

    ; Next := 0
    LDCI  0
    STL   Next

    WhileCount:
    ; WHILE (Count <= 30) AND (Next < 1023) DO
    LDL   Count
    LDCI  30
    LEQI
    LDL   Next
    LDCI  1023
    GEQI
    BNOT
    LAND
    FJPL  EndCount

    ; Start := Next
    LDL   Next
    STL   Start

    ; End := SCAN(1023 - Start, 0, 13, Page, Start, 0)
    LDCI  0
    LDCI  1023
    LDL   Start
    SBI
    LDCI  0
    LDCI  13
    LLA   Page
    LDL   Start
    LDCI  0
    CXG   KERNEL, Kernel::SCAN
    STL   End

    ; IsThere := Page[Start + End] = RETURN
    LLA   Page
    LDL   Start
    LDL   End
    ADI
    LDB
    LDCI  Character::RETURN
    EQUI
    STL   IsThere

    ; Next := (End + Start) + 1
    LDL   End
    LDL   Start
    ADI
    INCI
    STL   Next

    ; IF IsThere THEN
    LDL   IsThere
    FJPL  EndIsThere2

    ; End := Start + End
    LDL   Start
    LDL   End
    ADI
    STL   End

    ; IF Page[Start] = BLANKS THEN
    LLA   Page
    LDL   Start
    LDB
    LDCI  Character::BLANKS
    NFJ   ThenPage
    UJPL  EndPage

    ThenPage:
    ; Start := Start + 2
    LDL   Start
    LDCI  2
    ADI
    STL   Start

    EndPage:
    ; Blanks := SCAN(End - Start, 1, 32, Page, Start, 0)
    LDCI  0
    LDL   End
    LDL   Start
    SBI
    LDCI  1
    LDCI  32
    LLA   Page
    LDL   Start
    LDCI  0
    CXG   KERNEL, Kernel::SCAN
    STL   Blanks

    ; Start := Start + Blanks
    LDL   Start
    LDL   Blanks
    ADI
    STL   Start

    ; Blanks := SCAN((-End) - Start, 1, 32, Page, End - 1, 0)
    LDCI  0
    LDL   End
    NGI
    LDL   Start
    SBI
    LDCI  1
    LDCI  32
    LLA   Page
    LDL   End
    DECI
    LDCI  0
    CXG   KERNEL, Kernel::SCAN
    STL   Blanks

    ; End := End + Blanks
    LDL   End
    LDL   Blanks
    ADI
    STL   End

    ; Length := End - Start
    LDL   End
    LDL   Start
    SBI
    STL   Length

    ; IF Length > 23 THEN
    LDL   Length
    LDCI  23
    LEQI
    FJP   ThenLength
    UJPL  EndLength

    ThenLength:
    ; Length := 23
    LDCI  23
    STL   Length

    EndLength:
    ; IF Length >= 1 THEN
    LDL   Length
    LDCI  1
    GEQI
    FJPL  EndIsThere2

    ; Temp := @Libraries[Count]
    LDA   1, LoadProgramFrame::Libraries
    LDL   Count
    IXA   .sizeof(LibraryEntry)
    STL   Temp

    ; MOVELEFT(Page, Start, Temp^.NAME, 1, Length)
    LLA   Page
    LDL   Start
    LDL   Temp
    INC   LibraryEntry::NAME
    LDCI  1
    LDL   Length
    CXG   KERNEL, Kernel::MOVELEFT

    ; LENGTH(Temp^.NAME) := Length
    LDL   Temp
    INC   LibraryEntry::NAME
    LDCI  0
    LDL   Length
    STB

    ; IF Temp^.NAME[1] = '*' THEN
    LDL   Temp
    INC   LibraryEntry::NAME
    LDCI  1
    LDB
    LDCI  '*'
    NFJ   ThenName
    UJPL  EndName

    ThenName:
    ; ToCapitals(Temp^.NAME)
    LDL   Temp
    INC   LibraryEntry::NAME
    CIP   2, GetCommand::TO_CAPITALS

    ; IF Temp^.NAME = SystemLibrary THEN
    LDL   Temp
    INC   LibraryEntry::NAME
    LDA   2, RunCommandsFrame::SystemLibrary
    EQSTR 0, 0
    FJPL  EndName

    ; IsUnread := FALSE
    LDCI  0
    STR   1, LoadProgramFrame::IsUnread

    EndName:
    ; Count := Count + 1
    LDL   Count
    INCI
    STL   Count

    EndIsThere2:
    UJPL  WhileCount

    EndCount:
    ; IF Count > 30 THEN
    LDL   Count
    LDCI  30
    LEQI
    FJP   ThenCount
    UJPL  EndCount2

    ThenCount:
    ; Fail('Library file too big')
    LCO   LibraryFileTooBigText
    LDCI  Register::REC
    LPR
    CIP   1, GetCommand::FAIL

    EndCount2:
    UJPL  WhileIsAtEnd

    EndIsAtEnd:
    ; IsThere := Count <> 1
    LDL   Count
    LDCI  1
    NEQI
    STL   IsThere

    EndIsThere3:
    ; IF NOT IsThere THEN
    LDL   IsThere
    FJP   ThenIsThere2
    UJPL  ElseIsThere

    ThenIsThere2:
    ; LibraryCount := 1
    LDCI  1
    STR   1, LoadProgramFrame::LibraryCount
    UJPL  EndIsThere4

    ElseIsThere:
    ; LibraryCount := Count
    LDL   Count
    STR   1, LoadProgramFrame::LibraryCount

    EndIsThere4:
    ; IF IsUnread THEN
    LOD   1, LoadProgramFrame::IsUnread
    FJPL  ElseIsUnread

    ; Libraries[LibraryCount].NAME := SystemLibrary
    LDA   1, LoadProgramFrame::Libraries
    LOD   1, LoadProgramFrame::LibraryCount
    IXA   .sizeof(LibraryEntry)
    INC   LibraryEntry::NAME
    LDA   2, RunCommandsFrame::SystemLibrary
    ASTR  0, 80
    UJPL  EndIsUnread

    ElseIsUnread:
    ; LibraryCount := LibraryCount - 1
    LOD   1, LoadProgramFrame::LibraryCount
    DECI
    STR   1, LoadProgramFrame::LibraryCount

    EndIsUnread:
    ; FOR Count := 0 TO LibraryCount DO
    LDCI  0
    LOD   1, LoadProgramFrame::LibraryCount
    STL   Temp
    STL   Count

    WhileCount2:
    LDL   Count
    LDL   Temp
    LEQI
    FJPL  EndCount3

    ; Libraries[Count].NEXT := 0
    LDA   1, LoadProgramFrame::Libraries
    LDL   Count
    IXA   .sizeof(LibraryEntry)
    LDCI  0
    STO

    ; Libraries[Count].IS_MISSING := FALSE
    LDA   1, LoadProgramFrame::Libraries
    LDL   Count
    IXA   .sizeof(LibraryEntry)
    INC   LibraryEntry::IS_MISSING
    LDCI  0
    STO

    ; The next one.
    LDL   Count
    INCI
    STL   Count
    UJPL  WhileCount2

    EndCount3:
    ; IsUnread := FALSE
    LDCI  0
    STR   1, LoadProgramFrame::IsUnread

    ; Close(Work.CODE_FILE, NORMAL)
    LAO   KernelData::Work
    IND   WorkState::CODE_FILE
    LDCI  Closing::NORMAL
    CXG   FILEOPS, FileOps::CLOSE

    Exit:
    RPU   538
.endproc

    .byte $00, $04             ; not used

;; Exchanges the bytes of a word.
.proc SwapBytes
    ; PROCEDURE SwapBytes(Word: ^WORD)
    Word = 2   ; ^WORD: the word
    Value = 1  ; ARRAY[2] OF CHAR: its value

    ProcedureHeader Exit, 1

    ; Value := Word^
    LDL   Word
    IND   0
    STL   Value

    ; Word^ := Value[0]
    LDL   Word
    LLA   Value
    LDCI  0
    LDB
    STO

    ; Value[0] := Value[1]
    LLA   Value
    LDCI  0
    LLA   Value
    LDCI  1
    LDB
    STB

    ; Value[1] := Word^
    LLA   Value
    LDCI  1
    LDL   Word
    IND   0
    STB

    ; Word^ := Value
    LDL   Word
    LDL   Value
    STO

    Exit:
    RPU   2
.endproc

;; Changes a dictionary to this machine's order of bytes, if it isn't.
.proc SwapDictionary
    ; PROCEDURE SwapDictionary(Dictionary: ^SegmentDictionary)
    Dictionary = 262  ; ^SegmentDictionary: the dictionary
    Word = 1          ; INTEGER: the word of the segment's family
    Index = 2         ; INTEGER: the segment
    Information = 3   ; CodeInformation: its kind
    Copy = 4          ; SegmentDictionary: the dictionary
    LastWord = 260    ; INTEGER: the last word
    LastIndex = 261   ; INTEGER: the last segment

    ProcedureHeader Exit, 261

    ; Copy := Dictionary^
    LLA   Copy
    LDL   Dictionary
    MOV   0, .sizeof(SegmentDictionary)

    ; IF Copy.PLACES[255].BLOCK <> 1 THEN
    LLA   Copy
    LDCI  255
    IXA   1
    IND   DiskPlace::BLOCK
    LDCI  1
    NEQI
    FJPL  EndPlaces3

    ; FOR Index := 0 TO 15 DO
    LDCI  0
    LDCI  15
    STL   LastWord
    STL   Index

    WhileIndex:
    LDL   Index
    LDL   LastWord
    LEQI
    FJPL  EndIndex

    ; SwapBytes(Copy.PLACES[Index])
    LLA   Copy
    LDL   Index
    IXA   1
    CLP   GetCommand::SWAP_BYTES

    ; SwapBytes(Copy.PLACES[16 + Index])
    LLA   Copy
    LDCI  16
    LDL   Index
    ADI
    IXA   1
    CLP   GetCommand::SWAP_BYTES

    ; IF Copy.PLACES[255].BLOCK = 1 THEN
    LLA   Copy
    LDCI  255
    IXA   1
    IND   DiskPlace::BLOCK
    LDCI  1
    NFJ   ThenPlaces
    UJPL  EndPlaces

    ThenPlaces:
    ; Information := Copy.PLACES[96 + Index].BLOCK
    LLA   Copy
    LDCI  96
    LDL   Index
    ADI
    IXA   1
    IND   DiskPlace::BLOCK
    STL   Information

    EndPlaces:
    ; SwapBytes(Copy.PLACES[96 + Index])
    LLA   Copy
    LDCI  96
    LDL   Index
    ADI
    IXA   1
    CLP   GetCommand::SWAP_BYTES

    ; IF Copy.PLACES[255].BLOCK <> 1 THEN
    LLA   Copy
    LDCI  255
    IXA   1
    IND   DiskPlace::BLOCK
    LDCI  1
    EFJ   ThenPlaces2
    UJPL  EndPlaces2

    ThenPlaces2:
    ; Information := Copy.PLACES[96 + Index].BLOCK
    LLA   Copy
    LDCI  96
    LDL   Index
    ADI
    IXA   1
    IND   DiskPlace::BLOCK
    STL   Information

    EndPlaces2:
    ; SwapBytes(Copy.PLACES[112 + Index])
    LLA   Copy
    LDCI  112
    LDL   Index
    ADI
    IXA   1
    CLP   GetCommand::SWAP_BYTES

    ; SwapBytes(Copy.PLACES[128 + Index])
    LLA   Copy
    LDCI  128
    LDL   Index
    ADI
    IXA   1
    CLP   GetCommand::SWAP_BYTES

    ; IF Information.KIND IN [PROGRAM, UNIT] THEN
    LLA   Information
    LDCI  CodeInformationBits::KIND_WIDTH
    LDCI  CodeInformationBits::KIND_BIT
    LDP
    LDCI  6
    LDCI  1
    INN
    FJPL  EndKind

    ; FOR Word := 0 TO 3 DO
    LDCI  0
    LDCI  3
    STL   LastIndex
    STL   Word

    WhileWord:
    LDL   Word
    LDL   LastIndex
    LEQI
    FJPL  EndKind

    ; SwapBytes(Copy.PLACES[(144 + (4 * Index)) + Word])
    LLA   Copy
    LDCI  144
    LDCI  4
    LDL   Index
    MPI
    ADI
    LDL   Word
    ADI
    IXA   1
    CLP   GetCommand::SWAP_BYTES

    ; The next one.
    LDL   Word
    INCI
    STL   Word
    UJPL  WhileWord

    EndKind:
    ; The next one.
    LDL   Index
    INCI
    STL   Index
    UJPL  WhileIndex

    EndIndex:
    ; SwapBytes(Copy.PLACES[208])
    LLA   Copy
    LDCI  208
    IXA   1
    CLP   GetCommand::SWAP_BYTES

    ; SwapBytes(Copy.PLACES[255])
    LLA   Copy
    LDCI  255
    IXA   1
    CLP   GetCommand::SWAP_BYTES

    EndPlaces3:
    ; Dictionary^ := Copy
    LDL   Dictionary
    LLA   Copy
    MOV   0, .sizeof(SegmentDictionary)

    Exit:
    RPU   262
.endproc

;; Reads the dictionary of a library that has a segment.
.proc ReadDictionary
    ; FUNCTION ReadDictionary(Number: ^INTEGER; Library: INTEGER; Index: INTEGER): BOOLEAN
    Number = 95   ; ^INTEGER: gets the number of its buffer
    Library = 94  ; INTEGER: the library
    Index = 93    ; INTEGER: the segment's place in the dictionaries
    Result = 96   ; BOOLEAN: whether there is one
    IsRead = 1    ; BOOLEAN: the result
    Block = 2     ; INTEGER: the block in the file
    Name = 3      ; STRING[80]: the library's name
    Buffer = 44   ; ^DictionaryBuffer: the buffer
    Temp1 = 45    ; WORD: a record in use, or a text in work
    File = 46     ; ^FileInformation: the file
    Temp2 = 47    ; STRING[95]: a text in work

    ProcedureHeader Exit, 92

    ; Message^ := ''
    LOD   1, LoadProgramFrame::Message
    LCO   ReadDictionaryText
    ASTR  1, 80

    ; Number^ := LastBuffer + 1
    LDL   Number
    LOD   1, LoadProgramFrame::LastBuffer
    INCI
    STO

    ; IF Number^ > 4 THEN
    LDL   Number
    IND   0
    LDCI  4
    LEQI
    FJP   ThenNumber
    UJPL  EndNumber

    ThenNumber:
    ; Number^ := 0
    LDL   Number
    LDCI  0
    STO

    EndNumber:
    ; Buffer := @Buffers[Number^]
    LDA   1, LoadProgramFrame::Buffers
    LDL   Number
    IND   0
    IXA   .sizeof(DictionaryBuffer)
    STL   Buffer

    ; IF (Index DIV 16) = 0 THEN
    LDL   Index
    LDCI  16
    DVI
    LDCI  0
    NFJ   ThenIndex
    UJPL  ElseIndex

    ThenIndex:
    ; Block := 0
    LDCI  0
    STL   Block
    UJPL  EndIndex

    ElseIndex:
    ; Temp1 := @Libraries[Library]
    LDA   1, LoadProgramFrame::Libraries
    LDL   Library
    IXA   .sizeof(LibraryEntry)
    STL   Temp1

    ; IF Temp1^.NEXT = 0 THEN
    LDL   Temp1
    IND   LibraryEntry::NEXT
    LDCI  0
    NFJ   ThenNext
    UJPL  EndNext

    ThenNext:
    ; IsRead := FALSE
    LDCI  0
    STL   IsRead

    ; GOTO ReturnResult
    UJPL  ReturnResult
    .byte $8B, $04, $00                ; a jump that nothing reaches

    EndNext:
    ; Block := Temp1^.NEXT
    LDL   Temp1
    IND   LibraryEntry::NEXT
    STL   Block

    EndIndex:
    ; IF Library = 0 THEN
    LDL   Library
    LDCI  0
    NFJ   ThenLibrary
    UJPL  ElseLibrary

    ThenLibrary:
    ; Name := Name
    LLA   Name
    LDA   1, LoadProgramFrame::Name
    ASTR  0, 80
    UJPL  EndLibrary

    ElseLibrary:
    ; IF IsUnread THEN
    LOD   1, LoadProgramFrame::IsUnread
    FJPL  EndIsUnread

    ; ReadLibraries
    CIP   1, GetCommand::READ_LIBRARIES

    EndIsUnread:
    ; Name := Libraries[Library].NAME
    LLA   Name
    LDA   1, LoadProgramFrame::Libraries
    LDL   Library
    IXA   .sizeof(LibraryEntry)
    INC   LibraryEntry::NAME
    ASTR  0, 80

    EndLibrary:
    ; Open(Work.CODE_FILE, Name, TRUE, NIL)
    LAO   KernelData::Work
    IND   WorkState::CODE_FILE
    LLA   Name
    LDCN
    LDCI  1
    LDCN
    CXG   FILEOPS, FileOps::OPEN

    ; IsRead := IORESULT = NO_ERROR
    LDCI  0
    CXG   KERNEL, Kernel::IORESULT
    LDCI  IoResult::NO_ERROR
    EQUI
    STL   IsRead

    ; IF NOT IsRead THEN
    LDL   IsRead
    LNOT
    FJPL  EndIsRead

    ; IF (Library <> 0) AND (Name <> SystemLibrary) THEN
    LDL   Library
    LDCI  0
    NEQI
    LLA   Name
    LDA   2, RunCommandsFrame::SystemLibrary
    EQSTR 0, 0
    BNOT
    LAND
    FJPL  EndIsRead

    ; IF (Find('.CODE', Name) <> (LENGTH(Name) - 4)) OR ((Find('.code', Name) <> (LENGTH(Name) - 4)) AND ((LENGTH(Name)
    ;   + 5) <= 23)) THEN
    LDCI  0
    LCO   CodeText
    LDCI  Register::REC
    LPR
    LLA   Name
    LDCN
    CXG   STRINGOP, StringOps::FIND
    LLA   Name
    LDCI  0
    LDB
    LDCI  4
    SBI
    NEQI
    LDCI  0
    LCO   CodeText2
    LDCI  Register::REC
    LPR
    LLA   Name
    LDCN
    CXG   STRINGOP, StringOps::FIND
    LLA   Name
    LDCI  0
    LDB
    LDCI  4
    SBI
    NEQI
    LLA   Name
    LDCI  0
    LDB
    LDCI  5
    ADI
    LDCI  23
    LEQI
    LAND
    LOR
    FJPL  EndIsRead

    ; Temp1 := 0
    ; Concatenate(Temp1, Name, 80)
    ; Concatenate(Temp1, '.CODE', 85)
    ; Open(Work.CODE_FILE, Temp1, TRUE, NIL)
    LAO   KernelData::Work
    IND   WorkState::CODE_FILE
    LDCI  0
    STL   Temp1
    LLA   Temp1
    LLA   Name
    LDCN
    LDCI  80
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp1
    LCO   CodeText3
    LDCI  Register::REC
    LPR
    LDCI  85
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp1
    LDCN
    LDCI  1
    LDCN
    CXG   FILEOPS, FileOps::OPEN

    ; IsRead := IORESULT = NO_ERROR
    LDCI  0
    CXG   KERNEL, Kernel::IORESULT
    LDCI  IoResult::NO_ERROR
    EQUI
    STL   IsRead

    ; IF IsRead THEN
    LDL   IsRead
    FJPL  EndIsRead

    ; Temp1 := 0
    ; Concatenate(Temp1, Name, 80)
    ; Concatenate(Temp1, '.CODE', 85)
    ; Libraries[Library].NAME := Temp1
    LDA   1, LoadProgramFrame::Libraries
    LDL   Library
    IXA   .sizeof(LibraryEntry)
    INC   LibraryEntry::NAME
    LDCI  0
    STL   Temp1
    LLA   Temp1
    LLA   Name
    LDCN
    LDCI  80
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp1
    LCO   CodeText4
    LDCI  Register::REC
    LPR
    LDCI  85
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp1
    ASTR  0, 80

    EndIsRead:
    ; IF IsRead THEN
    LDL   IsRead
    FJPL  ElseIsRead2

    ; Temp1 := @Buffer^.PLACE
    LDL   Buffer
    INC   DictionaryBuffer::PLACE
    STL   Temp1

    ; File := Work.CODE_FILE
    LAO   KernelData::Work
    IND   WorkState::CODE_FILE
    STL   File

    ; Temp1^.UNIT := File^.UNIT
    LDL   Temp1
    INC   BufferPlace::UNIT
    LDL   File
    IND   FileInformation::UNIT
    STO

    ; Temp1^.FIRST_BLOCK := File^.HEADER.FIRST_BLOCK
    LDL   Temp1
    INC   BufferPlace::FIRST_BLOCK
    LDL   File
    IND   FileInformation::HEADER
    STO

    ; Temp1^.LIBRARY := Library
    LDL   Temp1
    LDL   Library
    STO

    ; Temp1^.NUMBER := Index DIV 16
    LDL   Temp1
    INC   BufferPlace::NUMBER
    LDL   Index
    LDCI  16
    DVI
    STO

    ; Temp1^.VOLUME := Work.CODE_FILE^.VOLUME
    LDL   Temp1
    INC   BufferPlace::VOLUME
    LAO   KernelData::Work
    IND   WorkState::CODE_FILE
    INC   FileInformation::VOLUME
    ASTR  0, 7

    ; IsRead := Temp1^.FIRST_BLOCK <> File^.HEADER.END_BLOCK
    LDL   Temp1
    IND   BufferPlace::FIRST_BLOCK
    LDL   File
    IND   FileInformation::HEADER + DirectoryEntry::END_BLOCK
    NEQI
    STL   IsRead

    ; IF IsRead THEN
    LDL   IsRead
    FJPL  EndIsRead2

    ; UNITREAD(Temp1^.UNIT, Buffer, 0, 512, Temp1^.FIRST_BLOCK + Block, 0)
    LDL   Temp1
    IND   BufferPlace::UNIT
    LDL   Buffer
    LDCI  0
    LDCI  512
    LDL   Temp1
    IND   BufferPlace::FIRST_BLOCK
    LDL   Block
    ADI
    LDCI  0
    CXG   KERNEL, Kernel::UNITREAD

    ; IsRead := IORESULT = NO_ERROR
    LDCI  0
    CXG   KERNEL, Kernel::IORESULT
    LDCI  IoResult::NO_ERROR
    EQUI
    STL   IsRead

    ; SwapDictionary(Buffer)
    LDL   Buffer
    CLP   GetCommand::SWAP_DICTIONARY

    EndIsRead2:
    ; IF IsRead THEN
    LDL   IsRead
    FJPL  ElseIsRead

    ; IF Library = 0 THEN
    LDL   Library
    LDCI  0
    NFJ   ThenLibrary2
    UJPL  EndLibrary2

    ThenLibrary2:
    ; IsRead := File^.HEADER.KIND_WORD.KIND = CODE
    LDL   File
    INC   FileInformation::HEADER + DirectoryEntry::KIND_WORD
    LDCI  KindWordBits::KIND_WIDTH
    LDCI  KindWordBits::KIND_BIT
    LDP
    LDCI  FileKind::CODE
    EQUI
    STL   IsRead

    EndLibrary2:
    ; IF NOT IsRead THEN
    LDL   IsRead
    FJP   ThenIsRead
    UJPL  EndIsRead3

    ThenIsRead:
    ; Temp2 := 0
    ; Concatenate(Temp2, Name, 80)
    ; Concatenate(Temp2, ' not code', 89)
    ; Message^ := Temp2
    LOD   1, LoadProgramFrame::Message
    LDCI  0
    STL   Temp2
    LLA   Temp2
    LLA   Name
    LDCN
    LDCI  80
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp2
    LCO   NotCodeText
    LDCI  Register::REC
    LPR
    LDCI  89
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp2
    ASTR  0, 80

    EndIsRead3:
    UJPL  EndIsRead4

    ElseIsRead:
    ; Temp2 := 0
    ; Concatenate(Temp2, 'Bad file: ', 10)
    ; Concatenate(Temp2, Name, 90)
    ; Message^ := Temp2
    LOD   1, LoadProgramFrame::Message
    LDCI  0
    STL   Temp2
    LLA   Temp2
    LCO   BadFileText
    LDCI  Register::REC
    LPR
    LDCI  10
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp2
    LLA   Name
    LDCN
    LDCI  90
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp2
    ASTR  0, 80

    EndIsRead4:
    UJPL  EndIsRead5

    ElseIsRead2:
    ; Libraries[Library].IS_MISSING := TRUE
    LDA   1, LoadProgramFrame::Libraries
    LDL   Library
    IXA   .sizeof(LibraryEntry)
    INC   LibraryEntry::IS_MISSING
    LDCI  1
    STO

    ; IF IORESULT = BAD_NAME THEN
    LDCI  0
    CXG   KERNEL, Kernel::IORESULT
    LDCI  IoResult::BAD_NAME
    NFJ   ThenIoresult
    UJPL  ElseIoresult

    ThenIoresult:
    ; Message^ := 'Bad file name'
    LOD   1, LoadProgramFrame::Message
    LCO   BadFileNameText
    ASTR  1, 80
    UJPL  EndIsRead5

    ElseIoresult:
    ; Temp1 := 0
    ; Concatenate(Temp1, 'No file ', 8)
    ; Concatenate(Temp1, Name, 88)
    ; Message^ := Temp1
    LOD   1, LoadProgramFrame::Message
    LDCI  0
    STL   Temp1
    LLA   Temp1
    LCO   NoFileText
    LDCI  Register::REC
    LPR
    LDCI  8
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp1
    LLA   Name
    LDCN
    LDCI  88
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp1
    ASTR  0, 80

    EndIsRead5:
    ; IF IsRead THEN
    LDL   IsRead
    FJPL  EndIsRead6

    ; LastBuffer := Number^
    LDL   Number
    IND   0
    STR   1, LoadProgramFrame::LastBuffer

    ; Libraries[Library].NEXT := Buffer^.DICTIONARY.NEXT
    LDA   1, LoadProgramFrame::Libraries
    LDL   Library
    IXA   .sizeof(LibraryEntry)
    LDL   Buffer
    IND   DictionaryBuffer::DICTIONARY + SegmentDictionary::NEXT
    STO

    EndIsRead6:
    ; Close(Work.CODE_FILE, NORMAL)
    LAO   KernelData::Work
    IND   WorkState::CODE_FILE
    LDCI  Closing::NORMAL
    CXG   FILEOPS, FileOps::CLOSE

    ReturnResult:
    ; Result := IsRead
    LDL   IsRead
    STL   Result

    Exit:
    RPU   95
.endproc

    .byte $00                  ; not used

;; Looks for the dictionary of <GetSegment> in the buffers.
.proc IsNotBuffered
    ; FUNCTION IsNotBuffered(Number: ^INTEGER): BOOLEAN
    Number = 4       ; ^INTEGER: gets the number of its buffer
    Result = 5       ; BOOLEAN: whether it isn't there
    IsSearching = 1  ; BOOLEAN: it wasn't found yet
    Buffer = 2       ; ^DictionaryBuffer: the buffer
    Place = 3        ; ^BufferPlace: what it holds

    ProcedureHeader Exit, 3

    ; Number^ := 0
    LDL   Number
    LDCI  0
    STO

    ; IsSearching := TRUE
    LDCI  1
    STL   IsSearching

    WhileNumber:
    ; WHILE (Number^ <= 4) AND IsSearching DO
    LDL   Number
    IND   0
    LDCI  4
    LEQI
    LDL   IsSearching
    LAND
    FJPL  EndNumber

    ; Buffer := @Buffers[Number^]
    LDA   2, LoadProgramFrame::Buffers
    LDL   Number
    IND   0
    IXA   .sizeof(DictionaryBuffer)
    STL   Buffer

    ; Place := @Buffer^.PLACE
    LDL   Buffer
    INC   DictionaryBuffer::PLACE
    STL   Place

    ; IsSearching := (Place^.LIBRARY <> Library) OR (Place^.NUMBER <> (Index^ DIV 16))
    LDL   Place
    IND   BufferPlace::LIBRARY
    LOD   1, GetSegmentFrame::Library
    NEQI
    LDL   Place
    IND   BufferPlace::NUMBER
    LOD   1, GetSegmentFrame::Index
    IND   0
    LDCI  16
    DVI
    NEQI
    LOR
    STL   IsSearching

    ; IF IsSearching THEN
    LDL   IsSearching
    FJPL  EndIsSearching

    ; Number^ := Number^ + 1
    LDL   Number
    LDL   Number
    IND   0
    INCI
    STO

    EndIsSearching:
    UJPL  WhileNumber

    EndNumber:
    ; Result := IsSearching
    LDL   IsSearching
    STL   Result

    Exit:
    RPU   4
.endproc

    .byte $07                  ; not used

;; Gets what a library's dictionaries have about a segment.
.proc GetSegment
    ; PROCEDURE GetSegment(Index: ^INTEGER; Library: INTEGER; Entry: ^SegmentEntry)
    .using GetSegmentFrame

    ProcedureHeader Exit, 5

    ; IsThere := TRUE
    LDCI  1
    STL   IsThere

    ; IF IsNotBuffered(Number) THEN
    LDCI  0
    LLA   Number
    CLP   GetCommand::IS_NOT_BUFFERED
    FJPL  EndIsNotBuffered

    ; IsThere := ReadDictionary(Number, Library, Index^)
    LDCI  0
    LLA   Number
    LDL   Library
    LDL   Index
    IND   0
    CIP   1, GetCommand::READ_DICTIONARY
    STL   IsThere

    EndIsNotBuffered:
    ; Place := Index^ - ((Index^ DIV 16) * 16)
    LDL   Index
    IND   0
    LDL   Index
    IND   0
    LDCI  16
    DVI
    LDCI  16
    MPI
    SBI
    STL   Place

    ; IF IsThere THEN
    LDL   IsThere
    FJPL  ElseIsThere

    ; Buffer := @Buffers[Number]
    LDA   1, LoadProgramFrame::Buffers
    LDL   Number
    IXA   .sizeof(DictionaryBuffer)
    STL   Buffer

    ; Dictionary := Buffer
    LDL   Buffer
    STL   Dictionary

    ; Entry^.BLOCK := Dictionary^.PLACES[Place]
    LDL   Entry
    LDL   Dictionary
    LDL   Place
    IXA   .sizeof(DiskPlace)
    MOV   0, .sizeof(DiskPlace)

    ; Entry^.NAME := Dictionary^.NAMES[Place]
    LDL   Entry
    INC   SegmentEntry::NAME
    LDL   Dictionary
    INC   SegmentDictionary::NAMES
    LDL   Place
    IXA   4
    MOV   0, 4

    ; Entry^.INFORMATION := Dictionary^.INFORMATION[Place]
    LDL   Entry
    INC   SegmentEntry::INFORMATION
    LDL   Dictionary
    INC   SegmentDictionary::INFORMATION
    LDL   Place
    IXA   .sizeof(CodeInformation)
    MOV   0, .sizeof(CodeInformation)

    ; Entry^.TEXT := Dictionary^.TEXTS[Place]
    LDL   Entry
    INC   SegmentEntry::TEXT
    LDL   Dictionary
    INC   SegmentDictionary::TEXTS
    LDL   Place
    IXA   1
    IND   0
    STO

    ; Entry^.NUMBER := Dictionary^.NUMBERS[Place]
    LDL   Entry
    INC   SegmentEntry::NUMBER
    LDL   Dictionary
    INC   SegmentDictionary::NUMBERS
    LDL   Place
    IXA   .sizeof(SegmentNumber)
    MOV   0, .sizeof(SegmentNumber)

    ; Entry^.FAMILY := Dictionary^.FAMILIES[Place]
    LDL   Entry
    INC   SegmentEntry::FAMILY
    LDL   Dictionary
    INC   SegmentDictionary::FAMILIES
    LDL   Place
    IXA   .sizeof(Family)
    MOV   0, .sizeof(Family)

    ; Entry^.PLACE := Buffer^.PLACE
    LDL   Entry
    INC   SegmentEntry::PLACE
    LDL   Buffer
    INC   DictionaryBuffer::PLACE
    MOV   0, .sizeof(BufferPlace)
    UJPL  Exit

    ElseIsThere:
    ; Index^ := -1
    LDL   Index
    LDCI  1
    NGI
    STO

    Exit:
    RPU   8
.endproc

    .byte $08                  ; not used

;; Makes the E_Rec and SIB of one of the unit's segments.
.proc AddSegment
    ; PROCEDURE AddSegment(EntryPlace: ^SegmentEntry)
    EntryPlace = 26  ; ^SegmentEntry: the segment
    Number = 1       ; INTEGER: its number
    With = 2         ; ^Evect: the unit's environment
    Rec = 3          ; ^Erec: its E_Rec
    Info = 4         ; ^Sib: its Sib
    Entry = 5        ; SegmentEntry: the segment

    ProcedureHeader Exit, 25

    ; Entry := EntryPlace^
    LLA   Entry
    LDL   EntryPlace
    MOV   0, .sizeof(SegmentEntry)

    ; With := Vector
    LOD   1, BuildUnitFrame::Vector
    STL   With

    ; Number := Entry.NUMBER.NUMBER
    LLA   Entry + SegmentEntry::NUMBER
    LDCI  SegmentNumberBits::NUMBER_WIDTH
    LDCI  SegmentNumberBits::NUMBER_BIT
    LDP
    STL   Number

    ; IF Number = 2 THEN
    LDL   Number
    LDCI  2
    NFJ   ThenNumber
    UJPL  ElseNumber

    ThenNumber:
    ; New(With^.RECS[2 - 1], 5)
    LDL   With
    INC   Evect::RECS
    LDCI  2
    DECI
    IXA   1
    LDCI  5
    CXG   HEAPOPS, HeapOps::NEW

    ; With^.RECS[Number - 1]^.LINKS := 1
    LDL   With
    INC   Evect::RECS
    LDL   Number
    DECI
    IXA   1
    IND   0
    INC   Erec::LINKS
    LDCI  1
    STO

    ; With^.RECS[Number - 1]^.NEXT := UnitRecs
    LDL   With
    INC   Evect::RECS
    LDL   Number
    DECI
    IXA   1
    IND   0
    INC   Erec::NEXT
    LDO   KernelData::UnitRecs
    STO

    ; UnitRecs := With^.RECS[2 - 1]
    LDL   With
    INC   Evect::RECS
    LDCI  2
    DECI
    IXA   1
    IND   0
    SRO   KernelData::UnitRecs
    UJPL  EndNumber

    ElseNumber:
    ; New(With^.RECS[Number - 1], 3)
    LDL   With
    INC   Evect::RECS
    LDL   Number
    DECI
    IXA   1
    LDCI  3
    CXG   HEAPOPS, HeapOps::NEW

    EndNumber:
    ; New(With^.RECS[Number - 1]^.SIB, 17)
    LDL   With
    INC   Evect::RECS
    LDL   Number
    DECI
    IXA   1
    IND   0
    INC   Erec::SIB
    LDCI  17
    CXG   HEAPOPS, HeapOps::NEW

    ; Rec := With^.RECS[Number - 1]
    LDL   With
    INC   Evect::RECS
    LDL   Number
    DECI
    IXA   1
    IND   0
    STL   Rec

    ; Info := Rec^.SIB
    LDL   Rec
    IND   Erec::SIB
    STL   Info

    ; Rec^.VECTOR := Vector
    LDL   Rec
    INC   Erec::VECTOR
    LOD   1, BuildUnitFrame::Vector
    STO

    ; Rec^.DATA := Data
    LDL   Rec
    LDA   1, BuildUnitFrame::Data
    MOV   0, 1

    ; Info^.VIDEO_BASE := 0
    LDL   Info
    INC   Sib::VIDEO_BASE
    LDCI  0
    STO

    ; Info^.ACTIVITY := 0
    LDL   Info
    INC   Sib::ACTIVITY
    LDCI  0
    STO

    ; Info^.LINKS := 1
    LDL   Info
    INC   Sib::LINKS
    LDCI  1
    STO

    ; Rec^.SIB^.NAME := Entry.NAME
    LDL   Rec
    IND   Erec::SIB
    INC   Sib::NAME
    LLA   Entry + SegmentEntry::NAME
    MOV   0, 4

    ; Rec^.SIB^.MACHINE := Entry.NUMBER.MACHINE
    LDL   Rec
    IND   Erec::SIB
    INC   Sib::MACHINE
    LLA   Entry + SegmentEntry::NUMBER
    LDCI  SegmentNumberBits::MACHINE_WIDTH
    LDCI  SegmentNumberBits::MACHINE_BIT
    LDP
    STO

    ; Info^.LENGTH := Entry.LENGTH
    LDL   Info
    INC   Sib::LENGTH
    LDL   Entry + SegmentEntry::LENGTH
    STO

    ; Info^.BLOCK := Entry.BLOCK + Entry.PLACE.FIRST_BLOCK
    LDL   Info
    INC   Sib::BLOCK
    LDL   Entry
    LDL   Entry + SegmentEntry::PLACE + BufferPlace::FIRST_BLOCK
    ADI
    STO

    ; Info^.BASE := NIL
    LDL   Info
    LDCN
    STO

    ; Info^.VOLUME := Volume
    LDL   Info
    INC   Sib::VOLUME
    LOD   1, BuildUnitFrame::Volume
    STO

    ; Info^.DATA_SIZE := Words
    LDL   Info
    INC   Sib::DATA_SIZE
    LOD   1, BuildUnitFrame::Words
    STO

    ; Info^.NEXT := NIL
    LDL   Info
    INC   Sib::NEXT
    LDCN
    STO

    ; Info^.PREVIOUS := NIL
    LDL   Info
    INC   Sib::PREVIOUS
    LDCN
    STO

    ; IF Entry.INFORMATION.IS_RELOCATABLE THEN
    LLA   Entry + SegmentEntry::INFORMATION
    LDCI  CodeInformationBits::IS_RELOCATABLE_WIDTH
    LDCI  CodeInformationBits::IS_RELOCATABLE_BIT
    LDP
    FJPL  ElseIsRelocatable

    ; Info^.RESIDENCY := 0
    LDL   Info
    INC   Sib::RESIDENCY
    LDCI  0
    STO
    UJPL  Exit

    ElseIsRelocatable:
    ; Info^.RESIDENCY := -1
    LDL   Info
    INC   Sib::RESIDENCY
    LDCI  1
    NGI
    STO

    Exit:
    RPU   26
.endproc

;; Builds the units that a unit uses, from the list of references after its segment.
.proc AddReferences
    ; FUNCTION AddReferences(EntryPlace: ^SegmentEntry): BOOLEAN
    EntryPlace = 294  ; ^SegmentEntry: the unit's segment
    Result = 295      ; BOOLEAN: whether they are all there
    Place = 1         ; INTEGER: the place in the block
    Block = 2         ; INTEGER: the block
    Number = 3        ; INTEGER: the number for ***
    Rec = 4           ; ^Erec: the unit that it uses
    Reference = 5     ; SegmentReference: the reference
    Buffer = 10       ; 261 WORDS: the end of the last block, and the block
    Unused = 271      ; WORD: not used
    With = 272        ; ^Evect: the unit's environment
    Entry = 273       ; SegmentEntry: the unit's segment

    ProcedureHeader Exit, 293

    ; Entry := EntryPlace^
    LLA   Entry
    LDL   EntryPlace
    MOV   0, .sizeof(SegmentEntry)

    ; With := Vector
    LOD   1, BuildUnitFrame::Vector
    STL   With

    ; Block := (Entry.PLACE.FIRST_BLOCK + Entry.BLOCK) + (Entry.LENGTH DIV 256)
    LDL   Entry + SegmentEntry::PLACE + BufferPlace::FIRST_BLOCK
    LDL   Entry
    ADI
    LDL   Entry + SegmentEntry::LENGTH
    LDCI  256
    DVI
    ADI
    STL   Block

    ; Place := (Entry.LENGTH MOD 256) * 2
    LDL   Entry + SegmentEntry::LENGTH
    LDCI  256
    MODI
    LDCI  2
    MPI
    STL   Place

    ; IsSearching := TRUE
    LDCI  1
    STR   1, BuildUnitFrame::IsSearching

    RepeatEver:
    ; UNITREAD(Entry.PLACE.UNIT, Buffer, 0 + 10, 512, Block, 0)
    LDL   Entry + SegmentEntry::PLACE + BufferPlace::UNIT
    LLA   Buffer
    LDCI  0
    LDCI  10
    ADI
    LDCI  512
    LDL   Block
    LDCI  0
    CXG   KERNEL, Kernel::UNITREAD

    WhilePlace:
    ; WHILE (Place + 10) < 512 DO
    LDL   Place
    LDCI  10
    ADI
    LDCI  512
    GEQI
    FJP   ThenPlace
    UJPL  EndPlace

    ThenPlace:
    ; MOVELEFT(Buffer, Place + 10, Reference, 0, 10)
    LLA   Buffer
    LDL   Place
    LDCI  10
    ADI
    LLA   Reference
    LDCI  0
    LDCI  10
    CXG   KERNEL, Kernel::MOVELEFT

    ; IF Reference.NUMBER[0] = NUL THEN
    LLA   Reference + SegmentReference::NUMBER
    LDCI  0
    LDB
    LDCI  Character::NUL
    NFJ   ThenNumber
    UJPL  EndNumber

    ThenNumber:
    ; GOTO AtListEnd
    UJPL  AtListEnd

    EndNumber:
    ; IF Reference = '***     ' THEN
    LLA   Reference
    LCO   AddReferencesText
    EQBYT 1, 0, 8
    FJPL  ElseReference

    ; Number := Reference.NUMBER[0]
    LLA   Reference + SegmentReference::NUMBER
    LDCI  0
    LDB
    STL   Number

    ; MOVELEFT(Number, 0, With^.RECS[(With^.COUNT + 1) - 1], 0, 2)
    LLA   Number
    LDCI  0
    LDL   With
    INC   Evect::RECS
    LDL   With
    IND   Evect::COUNT
    INCI
    DECI
    IXA   1
    LDCI  0
    LDCI  2
    CXG   KERNEL, Kernel::MOVELEFT
    UJPL  EndReference

    ElseReference:
    ; Rec := BuildUnit(Reference, UNIT)
    LDCI  0
    LLA   Reference
    LDCN
    LDCI  SegmentKind::UNIT
    CIP   2, GetCommand::BUILD_UNIT
    STL   Rec

    ; With^.RECS[Reference.NUMBER[0] - 1] := Rec
    LDL   With
    INC   Evect::RECS
    LLA   Reference + SegmentReference::NUMBER
    LDCI  0
    LDB
    DECI
    IXA   1
    LDL   Rec
    STO

    ; IF Rec = NIL THEN
    LDL   Rec
    LDCN
    NFJ   ThenRec
    UJPL  EndRec

    ThenRec:
    ; GOTO AtListEnd
    UJPL  AtListEnd

    EndRec:
    ; IF Reference = 'REALOPS ' THEN
    LLA   Reference
    LCO   RealopsText2
    EQBYT 1, 0, 8
    FJPL  EndReference

    ; UsesReals := TRUE
    LDCI  1
    SRO   KernelData::UsesReals

    EndReference:
    ; Place := Place + 10
    LDL   Place
    LDCI  10
    ADI
    STL   Place
    UJPL  WhilePlace

    EndPlace:
    ; MOVELEFT(Buffer, Place + 10, Buffer, (Place - 512) + 10, 512 - Place)
    LLA   Buffer
    LDL   Place
    LDCI  10
    ADI
    LLA   Buffer
    LDL   Place
    LDCI  512
    SBI
    LDCI  10
    ADI
    LDCI  512
    LDL   Place
    SBI
    CXG   KERNEL, Kernel::MOVELEFT

    ; Place := Place - 512
    LDL   Place
    LDCI  512
    SBI
    STL   Place

    ; Block := Block + 1
    LDL   Block
    INCI
    STL   Block

    ; UNTIL FALSE
    LDCI  0
    FJPL  RepeatEver

    AtListEnd:
    ; Result := Reference.NUMBER[0] = NUL
    LLA   Reference + SegmentReference::NUMBER
    LDCI  0
    LDB
    LDCI  Character::NUL
    EQUI
    STL   Result

    Exit:
    RPU   294
.endproc

    .byte $0B                  ; not used

;; BUILDENV: builds the environment of a program or unit, and those of the units that it uses. A unit that another one
;; or the system uses already is taken from there.
.proc BuildUnit
    ; FUNCTION BuildUnit(NamePlace: ^4 WORDS; Kind: SegmentKind): ^Erec
    .using BuildUnitFrame

    ProcedureHeader Exit, 160

    ; Name := the parameter
    LLA   Name
    LLA   NameRec
    CAP   4

    ; NoRoomText := 'Can't allocate global data'
    LLA   NoRoomText
    LCO   CanTAllocateGlobalText
    ASTR  1, 30

    ; Result := NIL
    LDCN
    STL   Result

    ; IsSearching := TRUE
    LDCI  1
    STL   IsSearching

    ; Rec := UnitRecs
    LDO   KernelData::UnitRecs
    STL   Rec

    WhileRec:
    ; WHILE (Rec <> NIL) AND IsSearching DO
    LDL   Rec
    LDCN
    NEQI
    LDL   IsSearching
    LAND
    FJPL  EndRec

    ; IsSearching := Name <> Rec^.SIB^.NAME
    LLA   Name
    LDL   Rec
    IND   Erec::SIB
    INC   Sib::NAME
    EQBYT 0, 0, 8
    BNOT
    STL   IsSearching

    ; IF IsSearching THEN
    LDL   IsSearching
    FJPL  EndIsSearching

    ; Rec := Rec^.NEXT
    LDL   Rec
    IND   Erec::NEXT
    STL   Rec

    EndIsSearching:
    UJPL  WhileRec

    EndRec:
    ; IF Rec = NIL THEN
    LDL   Rec
    LDCN
    EQUI
    FJPL  ElseRec

    ; Library := 0
    LDCI  0
    STL   Library

    ; IsSearching := TRUE
    LDCI  1
    STL   IsSearching

    RepeatIsSearching:
    ; Index := 0
    LDCI  0
    STL   Index

    ; GetSegment(Index, Library, Entry)
    LLA   Index
    LDL   Library
    LLA   Entry
    CIP   1, GetCommand::GET_SEGMENT

    WhileIndex:
    ; WHILE (Index >= 0) AND IsSearching DO
    LDL   Index
    LDCI  0
    GEQI
    LDL   IsSearching
    LAND
    FJPL  EndIndex

    ; IsSearching := (((Entry.NAME <> Name) OR Entry.INFORMATION.NEEDS_LINKER) OR (Entry.INFORMATION.KIND <> Kind)) OR
    ;   (Entry.NUMBER.VERSION <> 4)
    LLA   Entry + SegmentEntry::NAME
    LLA   Name
    EQBYT 0, 0, 8
    BNOT
    LLA   Entry + SegmentEntry::INFORMATION
    LDCI  CodeInformationBits::NEEDS_LINKER_WIDTH
    LDCI  CodeInformationBits::NEEDS_LINKER_BIT
    LDP
    LOR
    LLA   Entry + SegmentEntry::INFORMATION
    LDCI  CodeInformationBits::KIND_WIDTH
    LDCI  CodeInformationBits::KIND_BIT
    LDP
    LDL   Kind
    NEQI
    LOR
    LLA   Entry + SegmentEntry::NUMBER
    LDCI  SegmentNumberBits::VERSION_WIDTH
    LDCI  SegmentNumberBits::VERSION_BIT
    LDP
    LDCI  4
    NEQI
    LOR
    STL   IsSearching

    ; IF IsSearching THEN
    LDL   IsSearching
    FJPL  EndIsSearching2

    ; Index := Index + 1
    LDL   Index
    INCI
    STL   Index

    ; GetSegment(Index, Library, Entry)
    LLA   Index
    LDL   Library
    LLA   Entry
    CIP   1, GetCommand::GET_SEGMENT

    EndIsSearching2:
    UJPL  WhileIndex

    EndIndex:
    ; IF IsSearching THEN
    LDL   IsSearching
    FJPL  EndIsSearching3

    ; Library := Library + 1
    LDL   Library
    INCI
    STL   Library

    EndIsSearching3:
    ; UNTIL (NOT IsSearching) OR (Library > LibraryCount)
    LDL   IsSearching
    LNOT
    LDL   Library
    LOD   1, LoadProgramFrame::LibraryCount
    LEQI
    BNOT
    LOR
    FJPL  RepeatIsSearching

    ; IF Library > LibraryCount THEN
    LDL   Library
    LOD   1, LoadProgramFrame::LibraryCount
    LEQI
    FJP   ThenLibrary
    UJPL  ElseLibrary

    ThenLibrary:
    ; FILLCHAR(Text, 0, 33, 32)
    LLA   Text
    LDCI  0
    LDCI  33
    LDCI  32
    CXG   KERNEL, Kernel::FILLCHAR

    ; MOVELEFT(Name, 0, Text, 1, 8)
    LLA   Name
    LDCI  0
    LLA   Text
    LDCI  1
    LDCI  8
    CXG   KERNEL, Kernel::MOVELEFT

    ; LENGTH(Text) := Find(' ', Text) - 1
    LLA   Text
    LDCI  0
    LDCI  0
    LCO   BuildUnitText
    LDCI  Register::REC
    LPR
    LLA   Text
    LDCN
    CXG   STRINGOP, StringOps::FIND
    DECI
    STB

    ; Temp := 0
    ; Concatenate(Temp, 'Unit ', 5)
    ; Concatenate(Temp, Text, 85)
    ; Concatenate(Temp, ' not found', 95)
    ; Message^ := Temp
    LOD   1, LoadProgramFrame::Message
    LDCI  0
    STL   Temp
    LLA   Temp
    LCO   UnitText
    LDCI  Register::REC
    LPR
    LDCI  5
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp
    LLA   Text
    LDCN
    LDCI  85
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp
    LCO   NotFoundText
    LDCI  Register::REC
    LPR
    LDCI  95
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp
    ASTR  0, 80
    UJPL  EndLibrary

    ElseLibrary:
    ; IF NewWords(Vector, Entry.FAMILY.COUNT + 2) <> (Entry.FAMILY.COUNT + 2) THEN
    LDCI  0
    LLA   Vector
    LDL   Entry + SegmentEntry::FAMILY + Family::COUNT
    LDCI  2
    ADI
    CXG   EXTRAHEA, ExtraHeap::NEW_WORDS
    LDL   Entry + SegmentEntry::FAMILY + Family::COUNT
    LDCI  2
    ADI
    EFJ   ThenNewWords
    UJPL  EndNewWords

    ThenNewWords:
    ; Message^ := NoRoomText
    LOD   1, LoadProgramFrame::Message
    LLA   NoRoomText
    ASTR  0, 80

    ; EXIT
    UJPL  Exit

    EndNewWords:
    ; Vector^.COUNT := Entry.FAMILY.COUNT
    LDL   Vector
    LDL   Entry + SegmentEntry::FAMILY + Family::COUNT
    STO

    ; New(Volume, 5)
    LLA   Volume
    LDCI  5
    CXG   HEAPOPS, HeapOps::NEW

    ; Volume^.UNIT := Entry.PLACE.UNIT
    LDL   Volume
    LDL   Entry + SegmentEntry::PLACE + BufferPlace::UNIT
    STO

    ; Volume^.NAME := Entry.PLACE.VOLUME
    LDL   Volume
    INC   SegmentVolume::NAME
    LLA   Entry + SegmentEntry::PLACE + BufferPlace::VOLUME
    ASTR  0, 7

    ; Words := Entry.FAMILY.DATA_SIZE + 5
    LDL   Entry + SegmentEntry::FAMILY
    LDCI  5
    ADI
    STL   Words

    ; IF NewWords(Data, Words) <> Words THEN
    LDCI  0
    LLA   Data
    LDL   Words
    CXG   EXTRAHEA, ExtraHeap::NEW_WORDS
    LDL   Words
    EFJ   ThenNewWords2
    UJPL  EndNewWords2

    ThenNewWords2:
    ; Dispose(Volume, 5)
    LLA   Volume
    LDCI  5
    CXG   EXTRAHEA, ExtraHeap::DISPOSE

    ; Dispose(Vector, Entry.FAMILY.COUNT + 2)
    LLA   Vector
    LDL   Entry + SegmentEntry::FAMILY + Family::COUNT
    LDCI  2
    ADI
    CXG   EXTRAHEA, ExtraHeap::DISPOSE

    ; Message^ := NoRoomText
    LOD   1, LoadProgramFrame::Message
    LLA   NoRoomText
    ASTR  0, 80

    ; EXIT
    UJPL  Exit

    EndNewWords2:
    ; Data^ := SystemVector^.RECS[1 - 1]^.DATA
    LDL   Data
    LDO   KernelData::SystemVector
    INC   Evect::RECS
    LDCI  1
    DECI
    IXA   1
    IND   0
    IND   Erec::DATA
    STO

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

    ; FOR Place := 2 TO Vector^.COUNT DO
    LDCI  2
    LDL   Vector
    IND   Evect::COUNT
    STL   Temp
    STL   Place

    WhilePlace:
    LDL   Place
    LDL   Temp
    LEQI
    FJPL  EndPlace

    ; Vector^.RECS[Place - 1] := NIL
    LDL   Vector
    INC   Evect::RECS
    LDL   Place
    DECI
    IXA   1
    LDCN
    STO

    ; The next one.
    LDL   Place
    INCI
    STL   Place
    UJPL  WhilePlace

    EndPlace:
    ; Place := 0
    LDCI  0
    STL   Place

    ; MOVELEFT(Place, 0, Vector^.RECS[(Entry.FAMILY.COUNT + 1) - 1], 0, 2)
    LLA   Place
    LDCI  0
    LDL   Vector
    INC   Evect::RECS
    LDL   Entry + SegmentEntry::FAMILY + Family::COUNT
    INCI
    DECI
    IXA   1
    LDCI  0
    LDCI  2
    CXG   KERNEL, Kernel::MOVELEFT

    ; Place := 0
    LDCI  0
    STL   Place

    ; GetSegment(Place, Library, Part)
    LLA   Place
    LDL   Library
    LLA   Part
    CIP   1, GetCommand::GET_SEGMENT

    RepeatPlace:
    ; IF (Part.FAMILY = Name) OR (Place = Index) THEN
    LLA   Part + SegmentEntry::FAMILY
    LLA   Name
    EQBYT 0, 0, 8
    LDL   Place
    LDL   Index
    EQUI
    LOR
    FJPL  EndFamily

    ; AddSegment(Part)
    LLA   Part
    CLP   GetCommand::ADD_SEGMENT

    EndFamily:
    ; Place := Place + 1
    LDL   Place
    INCI
    STL   Place

    ; GetSegment(Place, Library, Part)
    LLA   Place
    LDL   Library
    LLA   Part
    CIP   1, GetCommand::GET_SEGMENT

    ; UNTIL Place < 0
    LDL   Place
    LDCI  0
    GEQI
    FJP   ThenPlace
    UJPL  RepeatPlace

    ThenPlace:
    ; Rec := Vector^.RECS[2 - 1]
    LDL   Vector
    INC   Evect::RECS
    LDCI  2
    DECI
    IXA   1
    IND   0
    STL   Rec

    ; IF NOT AddReferences(Entry) THEN
    LDCI  0
    LLA   Entry
    CLP   GetCommand::ADD_REFERENCES
    FJP   ThenAddReferences
    UJPL  EndAddReferences

    ThenAddReferences:
    ; Rec := NIL
    LDCN
    STL   Rec

    ; FreeProgram
    CIP   1, GetCommand::FREE_PROGRAM

    EndAddReferences:
    ; Result := Rec
    LDL   Rec
    STL   Result

    EndLibrary:
    UJPL  Exit

    ElseRec:
    ; IF Rec^.LINKS > 0 THEN
    LDL   Rec
    IND   Erec::LINKS
    LDCI  0
    LEQI
    FJP   ThenLinks
    UJPL  EndLinks

    ThenLinks:
    ; Rec^.LINKS := Rec^.LINKS + 1
    LDL   Rec
    INC   Erec::LINKS
    LDL   Rec
    IND   Erec::LINKS
    INCI
    STO

    EndLinks:
    ; Result := Rec
    LDL   Rec
    STL   Result

    Exit:
    RPU   163
.endproc

    .byte $00                  ; not used

;; Chains the units with a part that runs at the program's start, by their references to ***. A unit's *** gets the next
;; one's segment 2, and the last one's the program's.
.proc ChainUnits
    ; FUNCTION ChainUnits(Vector: ^^Evect; Chain: ^^Evect): ^Evect
    Vector = 7  ; ^^Evect: the environment to start with
    Chain = 6   ; ^^Evect: the last one in the chain
    Result = 8  ; ^Evect: the last one in the chain now
    Number = 1  ; INTEGER: the number of ***, or 0
    Index = 2   ; INTEGER: a segment's number
    Rec = 3     ; ^Erec: the segment
    Last = 4    ; ^Evect: the result
    Temp = 5    ; WORD: a record in use, or the last segment

    ProcedureHeader Exit, 5

    ; Last := Vector^
    LDL   Vector
    IND   0
    STL   Last

    ; Number := 0
    LDCI  0
    STL   Number

    ; IF (Chain^ <> NIL) AND (Vector^ <> SystemVector) THEN
    LDL   Chain
    IND   0
    LDCN
    NEQI
    LDL   Vector
    IND   0
    LDO   KernelData::SystemVector
    NEQI
    LAND
    FJPL  ElseChain

    ; Temp := Vector^
    LDL   Vector
    IND   0
    STL   Temp

    ; Number := Temp^.RECS[(Temp^.COUNT + 1) - 1]
    LDL   Temp
    INC   Evect::RECS
    LDL   Temp
    IND   Evect::COUNT
    INCI
    DECI
    IXA   1
    IND   0
    STL   Number

    ; IF Number = 0 THEN
    LDL   Number
    LDCI  0
    NFJ   ThenNumber
    UJPL  EndNumber

    ThenNumber:
    ; Last := Chain^
    LDL   Chain
    IND   0
    STL   Last

    ; GOTO EndChain
    UJPL  EndChain

    EndNumber:
    ; IF Temp^.RECS[Number - 1] = NIL THEN
    LDL   Temp
    INC   Evect::RECS
    LDL   Number
    DECI
    IXA   1
    IND   0
    LDCN
    NFJ   ThenRecs
    UJPL  EndRecs

    ThenRecs:
    ; Temp^.RECS[Number - 1] := Chain^^.RECS[2 - 1]
    LDL   Temp
    INC   Evect::RECS
    LDL   Number
    DECI
    IXA   1
    LDL   Chain
    IND   0
    INC   Evect::RECS
    LDCI  2
    DECI
    IXA   1
    IND   0
    STO

    ; GOTO ElseChain
    UJPL  ElseChain

    EndRecs:
    ; Last := Chain^
    LDL   Chain
    IND   0
    STL   Last
    UJPL  EndChain

    ElseChain:
    ; FOR Index := 2 TO Vector^^.COUNT DO
    LDCI  2
    LDL   Vector
    IND   0
    IND   Evect::COUNT
    STL   Temp
    STL   Index

    WhileIndex:
    LDL   Index
    LDL   Temp
    LEQI
    FJPL  EndChain

    ; IF (Vector^^.RECS[Index - 1] <> NIL) AND (Index <> Number) THEN
    LDL   Vector
    IND   0
    INC   Evect::RECS
    LDL   Index
    DECI
    IXA   1
    IND   0
    LDCN
    NEQI
    LDL   Index
    LDL   Number
    NEQI
    LAND
    FJPL  EndRecs2

    ; Rec := Vector^^.RECS[Index - 1]
    LDL   Vector
    IND   0
    INC   Evect::RECS
    LDL   Index
    DECI
    IXA   1
    IND   0
    STL   Rec

    ; IF (Rec^.VECTOR <> Vector^) AND (Vector^ <> SystemVector) THEN
    LDL   Rec
    IND   Erec::VECTOR
    LDL   Vector
    IND   0
    NEQI
    LDL   Vector
    IND   0
    LDO   KernelData::SystemVector
    NEQI
    LAND
    FJPL  EndRecs2

    ; Chain^ := Last
    LDL   Chain
    LDL   Last
    STO

    ; Last := Rec^.VECTOR
    LDL   Rec
    IND   Erec::VECTOR
    STL   Last

    ; Last := ChainUnits(Last, Chain)
    LDCI  0
    LLA   Last
    LDL   Chain
    CIP   1, GetCommand::CHAIN_UNITS
    STL   Last

    EndRecs2:
    ; The next one.
    LDL   Index
    INCI
    STL   Index
    UJPL  WhileIndex

    EndChain:
    ; Result := Last
    LDL   Last
    STL   Result

    Exit:
    RPU   7
.endproc

    .byte $00                  ; not used

;; ASSOCIATE: makes a program with its units ready to run: builds their environments in place of the last program's.
.proc LoadProgram
    ; FUNCTION LoadProgram(NamePlace: WORD; ShouldLink: BOOLEAN; Message: ^STRING[80]): BOOLEAN
    .using LoadProgramFrame

    ProcedureHeader Exit, 2772

    ; Name := the parameter
    LLA   Name
    LLA   NameRec
    CSP   80

    ; Result := FALSE
    LDCI  0
    STL   Result

    ; Message^ := ''
    LDL   Message
    LCO   LoadProgramText
    ASTR  1, 80

    ; ClearBuffers
    CLP   GetCommand::CLEAR_BUFFERS

    ; IF ProgramVector <> NIL THEN
    LDO   KernelData::ProgramVector
    LDCN
    EFJ   ThenProgramVector
    UJPL  EndProgramVector

    ThenProgramVector:
    ; FreeProgram
    CLP   GetCommand::FREE_PROGRAM

    ; CleanPool
    CLP   GetCommand::CLEAN_POOL

    EndProgramVector:
    ; Index := 0
    LDCI  0
    STL   Index

    ; Library := 0
    LDCI  0
    STL   Library

    ; GetSegment(Index, Library, Entry)
    LLA   Index
    LDL   Library
    LLA   Entry
    CLP   GetCommand::GET_SEGMENT

    ; IsSearching := TRUE
    LDCI  1
    STL   IsSearching

    WhileIsSearching:
    ; WHILE IsSearching AND (Index >= 0) DO
    LDL   IsSearching
    LDL   Index
    LDCI  0
    GEQI
    LAND
    FJPL  EndIsSearching2

    ; IsSearching := Entry.INFORMATION.KIND <> PROGRAM
    LLA   Entry + SegmentEntry::INFORMATION
    LDCI  CodeInformationBits::KIND_WIDTH
    LDCI  CodeInformationBits::KIND_BIT
    LDP
    LDCI  SegmentKind::PROGRAM
    NEQI
    STL   IsSearching

    ; IF IsSearching THEN
    LDL   IsSearching
    FJPL  EndIsSearching

    ; Index := Index + 1
    LDL   Index
    INCI
    STL   Index

    ; GetSegment(Index, Library, Entry)
    LLA   Index
    LDL   Library
    LLA   Entry
    CLP   GetCommand::GET_SEGMENT

    EndIsSearching:
    UJPL  WhileIsSearching

    EndIsSearching2:
    ; IF IsSearching THEN
    LDL   IsSearching
    FJPL  EndIsSearching3

    ; IF Message^ = '' THEN
    LDL   Message
    LCO   LoadProgramText2
    EQSTR 1, 0
    FJPL  ElseMessage

    ; Temp1 := 0
    LDCI  0
    STL   Temp1

    ; Concatenate(Temp1, 'No program in ', 14)
    LLA   Temp1
    LCO   NoProgramInText
    LDCI  Register::REC
    LPR
    LDCI  14
    CXG   STRINGOP, StringOps::CONCATENATE

    ; Concatenate(Temp1, Name, 94)
    LLA   Temp1
    LLA   Name
    LDCN
    LDCI  94
    CXG   STRINGOP, StringOps::CONCATENATE

    ; Fail(Temp1)
    LLA   Temp1
    LDCN
    CLP   GetCommand::FAIL
    UJPL  EndIsSearching3

    ElseMessage:
    ; Fail(Message)
    LDL   Message
    LDCN
    CLP   GetCommand::FAIL

    EndIsSearching3:
    ; IF Entry.INFORMATION.NEEDS_LINKER THEN
    LLA   Entry + SegmentEntry::INFORMATION
    LDCI  CodeInformationBits::NEEDS_LINKER_WIDTH
    LDCI  CodeInformationBits::NEEDS_LINKER_BIT
    LDP
    FJPL  EndNeedsLinker

    ; IF ShouldLink THEN
    LDL   ShouldLink
    FJPL  ElseShouldLink

    ; WriteString(Files.1, 'Linking...', 0)
    LDE   KERNEL, KernelData::Files + 1
    LCO   LinkingText
    LDCI  Register::REC
    LPR
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING

    ; WriteLine(Files.1)
    LDE   KERNEL, KernelData::Files + 1
    CXG   PASCALIO, PascalIo::WRITE_LINE

    ; IF FindProgram(LINKER) THEN
    LDCI  0
    LDCI  SystemFile::LINKER
    CIP   1, GetCommand::FIND_PROGRAM
    FJPL  ElseFindProgram

    ; Leave(LINK_AND_RUN)
    LDCI  State::LINK_AND_RUN
    CIP   1, GetCommand::LEAVE
    UJPL  EndFindProgram

    ElseFindProgram:
    ; Fail('')
    LCO   LoadProgramText3
    LDCI  Register::REC
    LPR
    CLP   GetCommand::FAIL

    EndFindProgram:
    UJPL  EndNeedsLinker

    ElseShouldLink:
    ; IF LastState <> LINK_AND_RUN THEN
    LOD   1, RunCommandsFrame::LastState
    LDCI  State::LINK_AND_RUN
    EFJ   ThenNeedsLinker
    UJPL  EndNeedsLinker

    ThenNeedsLinker:
    ; Fail('Must L(ink')
    LCO   MustLInkText
    LDCI  Register::REC
    LPR
    CLP   GetCommand::FAIL

    EndNeedsLinker:
    ; Temp1 := SystemVector
    LDO   KernelData::SystemVector
    STL   Temp1

    ; Temp1^.RECS[ProgramSegment - 1] := BuildUnit(Entry.NAME, PROGRAM)
    LDL   Temp1
    INC   Evect::RECS
    LDO   KernelData::ProgramSegment
    DECI
    IXA   1
    LDCI  0
    LLA   Entry + SegmentEntry::NAME
    LDCN
    LDCI  SegmentKind::PROGRAM
    CLP   GetCommand::BUILD_UNIT
    STO

    ; IF Temp1^.RECS[ProgramSegment - 1] <> NIL THEN
    LDL   Temp1
    INC   Evect::RECS
    LDO   KernelData::ProgramSegment
    DECI
    IXA   1
    IND   0
    LDCN
    NEQI
    FJPL  EndRecs

    ; IF UsesReals THEN
    LDO   KernelData::UsesReals
    FJPL  EndUsesReals

    ; Rec := SystemRecs
    LDO   KernelData::SystemRecs
    STL   Rec

    WhileName:
    ; WHILE (Rec^.SIB^.NAME <> 'REALOPS ') AND (Rec <> NIL) DO
    LDL   Rec
    IND   Erec::SIB
    INC   Sib::NAME
    LCO   RealopsText3
    EQBYT 1, 0, 8
    BNOT
    LDL   Rec
    LDCN
    NEQI
    LAND
    FJPL  EndName

    ; Rec := Rec^.NEXT
    LDL   Rec
    IND   Erec::NEXT
    STL   Rec
    UJPL  WhileName

    EndName:
    ; IF Rec <> NIL THEN
    LDL   Rec
    LDCN
    EFJ   ThenUsesReals
    UJPL  EndUsesReals

    ThenUsesReals:
    ; IF (Rec^.SIB^.BASE = NIL) AND (NOT Shared^.HAS_VIDEO_POOL) THEN
    LDL   Rec
    IND   Erec::SIB
    IND   Sib::BASE
    LDCN
    EQUI
    LDO   KernelData::Shared
    IND   Syscom::HAS_VIDEO_POOL
    LNOT
    LAND
    FJPL  ElseBase

    ; UsesReals := FALSE
    LDCI  0
    SRO   KernelData::UsesReals

    ; LockSegments('REALOPS')
    LCO   RealopsText4
    LDCI  Register::REC
    LPR
    CXG   EXTRAHEA, ExtraHeap::LOCK_SEGMENTS

    ; ConvertReals(Rec^.SIB)
    LDL   Rec
    IND   Erec::SIB
    CXG   REALOPS, RealOps::CONVERT_REALS

    ; UsesReals := TRUE
    LDCI  1
    SRO   KernelData::UsesReals
    UJPL  EndUsesReals

    ElseBase:
    ; LockSegments('REALOPS')
    LCO   RealopsText5
    LDCI  Register::REC
    LPR
    CXG   EXTRAHEA, ExtraHeap::LOCK_SEGMENTS

    EndUsesReals:
    ; Rec := UnitRecs
    LDO   KernelData::UnitRecs
    STL   Rec

    WhileRec:
    ; WHILE Rec <> NIL DO
    LDL   Rec
    LDCN
    EFJ   ThenRec
    UJPL  EndRec

    ThenRec:
    ; Temp2 := Rec
    LDL   Rec
    STL   Temp2

    ; Temp3 := Temp2^.SIB
    LDL   Temp2
    IND   Erec::SIB
    STL   Temp3

    ; IF ((Temp3^.RESIDENCY = -1) AND (Temp3^.BASE = NIL)) AND ((Temp3^.MACHINE <> 0) OR (NOT (Temp3^.VOLUME^.UNIT IN
    ;   [13..30]))) THEN
    LDL   Temp3
    IND   Sib::RESIDENCY
    LDCI  1
    NGI
    EQUI
    LDL   Temp3
    IND   Sib::BASE
    LDCN
    EQUI
    LAND
    LDL   Temp3
    IND   Sib::MACHINE
    LDCI  0
    NEQI
    LDL   Temp3
    IND   Sib::VOLUME
    IND   SegmentVolume::UNIT
    LDC   LoadProgramSet, 2
    LDCI  2
    INN
    LNOT
    LOR
    LAND
    FJPL  EndResidency

    ; IF NewWords(Place, Temp3^.LENGTH) <> Temp3^.LENGTH THEN
    LDCI  0
    LLA   Place
    LDL   Temp3
    IND   Sib::LENGTH
    CXG   EXTRAHEA, ExtraHeap::NEW_WORDS
    LDL   Temp3
    IND   Sib::LENGTH
    EFJ   ThenNewWords
    UJPL  EndNewWords

    ThenNewWords:
    ; FreeProgram
    CLP   GetCommand::FREE_PROGRAM

    ; Message^ := 'No room for segment'
    LDL   Message
    LCO   NoRoomForSegmentText
    ASTR  1, 80

    ; GOTO EndRecs
    UJPL  EndRecs

    EndNewWords:
    ; ReadSegment(Rec, Place)
    LDL   Rec
    LLA   Place
    CXG   KERNEL, Kernel::READ_SEGMENT

    EndResidency:
    ; Rec := Rec^.NEXT
    LDL   Rec
    IND   Erec::NEXT
    STL   Rec
    UJPL  WhileRec

    EndRec:
    ; IF NOT IsUnread THEN
    LDL   IsUnread
    FJP   ThenIsUnread
    UJPL  EndIsUnread

    ThenIsUnread:
    ; FOR Library := 1 TO LibraryCount DO
    LDCI  1
    LDL   LibraryCount
    STL   Temp2
    STL   Library

    WhileLibrary:
    LDL   Library
    LDL   Temp2
    LEQI
    FJPL  EndIsUnread

    ; Temp3 := @Libraries[Library]
    LLA   Libraries
    LDL   Library
    IXA   .sizeof(LibraryEntry)
    STL   Temp3

    ; IF Temp3^.IS_MISSING THEN
    LDL   Temp3
    IND   LibraryEntry::IS_MISSING
    FJPL  EndIsMissing

    ; WriteString(Files.1, 'Warning: No ', 0)
    LDE   KERNEL, KernelData::Files + 1
    LCO   WarningNoText
    LDCI  Register::REC
    LPR
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING

    ; WriteString(Files.1, Temp3^.NAME, 0)
    LDE   KERNEL, KernelData::Files + 1
    LDL   Temp3
    INC   LibraryEntry::NAME
    LDCN
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING

    ; WriteLine(Files.1)
    LDE   KERNEL, KernelData::Files + 1
    CXG   PASCALIO, PascalIo::WRITE_LINE

    EndIsMissing:
    ; The next one.
    LDL   Library
    INCI
    STL   Library
    UJPL  WhileLibrary

    EndIsUnread:
    ; ProgramVector := Temp1^.RECS[ProgramSegment - 1]^.VECTOR
    LDL   Temp1
    INC   Evect::RECS
    LDO   KernelData::ProgramSegment
    DECI
    IXA   1
    IND   0
    IND   Erec::VECTOR
    SRO   KernelData::ProgramVector

    ; Chain := NIL
    LDCN
    STL   Chain

    ; Chain := ChainUnits(Temp1^.RECS[ProgramSegment - 1]^.VECTOR, Chain)
    LDCI  0
    LDL   Temp1
    INC   Evect::RECS
    LDO   KernelData::ProgramSegment
    DECI
    IXA   1
    IND   0
    INC   Erec::VECTOR
    LLA   Chain
    CLP   GetCommand::CHAIN_UNITS
    STL   Chain

    ; IF Chain <> NIL THEN
    LDL   Chain
    LDCN
    EFJ   ThenRecs
    UJPL  EndRecs

    ThenRecs:
    ; Temp1^.RECS[ProgramSegment - 1] := Chain^.RECS[2 - 1]
    LDL   Temp1
    INC   Evect::RECS
    LDO   KernelData::ProgramSegment
    DECI
    IXA   1
    LDL   Chain
    INC   Evect::RECS
    LDCI  2
    DECI
    IXA   1
    IND   0
    STO

    EndRecs:
    ; Result := Temp1^.RECS[ProgramSegment - 1] <> NIL
    LDL   Temp1
    INC   Evect::RECS
    LDO   KernelData::ProgramSegment
    DECI
    IXA   1
    IND   0
    LDCN
    NEQI
    STL   Result

    Exit:
    RPU   2776
.endproc

    .byte $00                  ; not used

;; Loads one of the system's programs: when its disk was changed, it looks on all units.
.proc FindProgram
    ; FUNCTION FindProgram(Program: SystemFile): BOOLEAN
    Program = 83  ; SystemFile: the program
    Result = 84   ; BOOLEAN: whether it is there
    Length = 1    ; INTEGER: not used
    Unit = 2      ; INTEGER: the unit
    IsFound = 3   ; BOOLEAN: the result
    Kind = 4      ; FileKind: not used
    Title = 5     ; STRING[15]: the program's name
    Name = 13     ; STRING[23]: the volume and the name
    Message = 25  ; STRING[80]: an error's message, not used
    Volume = 66   ; STRING[7]: the program's volume
    Entry = 70    ; ^UnitEntry: the unit's entry
    Temp = 71     ; STRING[23]: a text in work

    ProcedureHeader Exit, 82

    ; IsFound := LoadProgram(SystemFiles[Program], FALSE, Message)
    LDCI  0
    LAO   KernelData::SystemFiles
    LDL   Program
    IXA   12
    LDCN
    LDCI  0
    LLA   Message
    CIP   1, GetCommand::LOAD_PROGRAM
    STL   IsFound

    ; IF NOT IsFound THEN
    LDL   IsFound
    LNOT
    FJPL  EndIsFound

    ; IF ScanName(SystemFiles[Program], Volume, Title, Length, Kind) THEN
    LDCI  0
    LAO   KernelData::SystemFiles
    LDL   Program
    IXA   12
    LDCN
    LLA   Volume
    LLA   Title
    LLA   Length
    LLA   Kind
    CXG   FILEOPS, FileOps::SCAN_NAME
    FJPL  EndIsFound

    ; Unit := 0
    LDCI  0
    STL   Unit

    RepeatUnit:
    ; Unit := Unit + 1
    LDL   Unit
    INCI
    STL   Unit

    ; Entry := @Units[Unit]
    LAO   KernelData::Units
    LDL   Unit
    IXA   .sizeof(UnitEntry)
    STL   Entry

    ; IF Entry^.IS_BLOCKED THEN
    LDL   Entry
    IND   UnitEntry::IS_BLOCKED
    FJPL  EndIsBlocked

    ; Entry^ := ''
    LDL   Entry
    LCO   FindProgramText
    ASTR  1, 7

    ; IF ReadDirectory(Unit) THEN
    LDCI  0
    LDL   Unit
    CXG   FILEOPS, FileOps::READ_DIRECTORY
    FJPL  EndIsBlocked

    ; Entry^ := Shared^.DIRECTORY^.ENTRIES[0].VOLUME
    LDL   Entry
    LDO   KernelData::Shared
    IND   Syscom::DIRECTORY
    LDCI  0
    IXA   .sizeof(VolumeEntry)
    INC   VolumeEntry::VOLUME
    ASTR  0, 7

    ; Temp := 0
    ; Concatenate(Temp, Entry, 7)
    ; Concatenate(Temp, ':', 8)
    ; Concatenate(Temp, Title, 23)
    ; Name := Temp
    LLA   Name
    LDCI  0
    STL   Temp
    LLA   Temp
    LDL   Entry
    LDCN
    LDCI  7
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp
    LCO   FindProgramText2
    LDCI  Register::REC
    LPR
    LDCI  8
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp
    LLA   Title
    LDCN
    LDCI  23
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp
    ASTR  0, 23

    ; IF Name <> SystemFiles[Program] THEN
    LLA   Name
    LAO   KernelData::SystemFiles
    LDL   Program
    IXA   12
    EQSTR 0, 0
    FJP   ThenIsBlocked
    UJPL  EndIsBlocked

    ThenIsBlocked:
    ; IsFound := LoadProgram(Name, FALSE, Message)
    LDCI  0
    LLA   Name
    LDCN
    LDCI  0
    LLA   Message
    CIP   1, GetCommand::LOAD_PROGRAM
    STL   IsFound

    EndIsBlocked:
    ; UNTIL (Unit = 32) OR IsFound
    LDL   Unit
    LDCI  32
    EQUI
    LDL   IsFound
    LOR
    FJPL  RepeatUnit

    ; IF IsFound THEN
    LDL   IsFound
    FJPL  ElseIsFound

    ; SystemFiles[Program] := Name
    LAO   KernelData::SystemFiles
    LDL   Program
    IXA   12
    LLA   Name
    ASTR  0, 23
    UJPL  EndIsFound

    ElseIsFound:
    ; WriteString(Files.1, 'Can't find ', 0)
    LDE   KERNEL, KernelData::Files + 1
    LCO   CanTFindText
    LDCI  Register::REC
    LPR
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING

    ; WriteString(Files.1, Title, 0)
    LDE   KERNEL, KernelData::Files + 1
    LLA   Title
    LDCN
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING

    EndIsFound:
    ; Result := IsFound
    LDL   IsFound
    STL   Result

    Exit:
    RPU   83
.endproc

;; C(omp and A(ssem: asks for the files, and gives the kernel the next state.
.proc Compile
    ; PROCEDURE Compile(After: State)
    After = 409     ; State: what to do: <State::COMPILE>, <State::COMPILE_AND_RUN>, or 8 for the assembler
    HasNoPoint = 1  ; BOOLEAN: the text's name doesn't end in a point, so .TEXT comes after it
    Place = 2       ; INTEGER: where a $ is
    Program = 3     ; SystemFile: the program
    Title = 4       ; STRING[15]: the text's name, which a $ stands for
    Name = 12       ; STRING[255]: a file's name
    CodeName = 140  ; STRING[255]: the code's name
    WorkNow = 268   ; ^WorkState: <KernelData::Work>
    Temp = 269      ; STRING[255]: a text in work
    Volume = 397    ; STRING[23]: the volume of the program

    ProcedureHeader Exit, 408

    ; LastState := NO_PROGRAM
    LDCI  State::NO_PROGRAM
    STR   1, RunCommandsFrame::LastState

    ; IF After = LINK_AND_RUN THEN
    LDL   After
    LDCI  State::LINK_AND_RUN
    NFJ   ThenAfter
    UJPL  ElseAfter

    ThenAfter:
    ; WriteString(Files.1, 'Assembling...', 0)
    LDE   KERNEL, KernelData::Files + 1
    LCO   AssemblingText
    LDCI  Register::REC
    LPR
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING

    ; Program := ASSEMBLER
    LDCI  SystemFile::ASSEMBLER
    STL   Program
    UJPL  EndAfter

    ElseAfter:
    ; WriteString(Files.1, 'Compiling...', 0)
    LDE   KERNEL, KernelData::Files + 1
    LCO   CompilingText
    LDCI  Register::REC
    LPR
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING

    ; Program := COMPILER
    LDCI  SystemFile::COMPILER
    STL   Program

    EndAfter:
    ; WriteLine(Files.1)
    LDE   KERNEL, KernelData::Files + 1
    CXG   PASCALIO, PascalIo::WRITE_LINE

    ; IF FindProgram(Program) THEN
    LDCI  0
    LDL   Program
    CIP   1, GetCommand::FIND_PROGRAM
    FJPL  Exit

    ; WorkNow := @Work
    LAO   KernelData::Work
    STL   WorkNow

    ; IF WorkNow^.HAS_TEXT THEN
    LDL   WorkNow
    IND   WorkState::HAS_TEXT
    FJPL  ElseHasText

    ; Temp := 0
    ; Concatenate(Temp, WorkNow^.TEXT_VOLUME, 7)
    ; Concatenate(Temp, ':', 8)
    ; Concatenate(Temp, WorkNow^.TEXT_NAME, 23)
    ; Name := Temp
    LLA   Name
    LDCI  0
    STL   Temp
    LLA   Temp
    LDL   WorkNow
    INC   WorkState::TEXT_VOLUME
    LDCN
    LDCI  7
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp
    LCO   CompileText
    LDCI  Register::REC
    LPR
    LDCI  8
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp
    LDL   WorkNow
    INC   WorkState::TEXT_NAME
    LDCN
    LDCI  23
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp
    ASTR  0, 255
    UJPL  EndHasText

    ElseHasText:
    ; IF After = LINK_AND_RUN THEN
    LDL   After
    LDCI  State::LINK_AND_RUN
    NFJ   ThenAfter2
    UJPL  ElseAfter2

    ThenAfter2:
    ; WriteString(Files.1, 'Assemble? ', 0)
    LDE   KERNEL, KernelData::Files + 1
    LCO   AssembleText
    LDCI  Register::REC
    LPR
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING
    UJPL  EndAfter2

    ElseAfter2:
    ; WriteString(Files.1, 'Compile? ', 0)
    LDE   KERNEL, KernelData::Files + 1
    LCO   CompileText2
    LDCI  Register::REC
    LPR
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING

    EndAfter2:
    ; ReadString(Files, Name, 255)
    LDE   KERNEL, KernelData::Files
    LLA   Name
    LDCI  255
    CXG   PASCALIO, PascalIo::READ_STRING

    ; ReadLine(Files)
    LDE   KERNEL, KernelData::Files
    CXG   PASCALIO, PascalIo::READ_LINE

    ; IF Name = '' THEN GOTO EndIoresult
    LLA   Name
    LCO   CompileText3
    EQSTR 1, 0
    FJP   ThenIoresult
    UJPL  EndIoresult

    ThenIoresult:
    ; HasNoPoint := Name[LENGTH(Name)] <> '.'
    LLA   Name
    LLA   Name
    LDCI  0
    LDB
    LDB
    LDCI  '.'
    NEQI
    STL   HasNoPoint

    ; IF HasNoPoint THEN
    LDL   HasNoPoint
    FJPL  ElseHasNoPoint

    ; Temp := 0
    ; Concatenate(Temp, Name, 255)
    ; Concatenate(Temp, '.TEXT', 255)
    ; Name := Temp
    LLA   Name
    LDCI  0
    STL   Temp
    LLA   Temp
    LLA   Name
    LDCN
    LDCI  255
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp
    LCO   TextText3
    LDCI  Register::REC
    LPR
    LDCI  255
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp
    ASTR  0, 255
    UJPL  EndHasText

    ElseHasNoPoint:
    ; LENGTH(Name) := LENGTH(Name) - 1
    LLA   Name
    LDCI  0
    LLA   Name
    LDCI  0
    LDB
    DECI
    STB

    EndHasText:
    ; Open(WorkNow^.TEXT_FILE, Name, TRUE, NIL)
    LDL   WorkNow
    IND   WorkState::TEXT_FILE
    LLA   Name
    LDCN
    LDCI  1
    LDCN
    CXG   FILEOPS, FileOps::OPEN

    ; IF IORESULT <> NO_ERROR THEN
    LDCI  0
    CXG   KERNEL, Kernel::IORESULT
    LDCI  IoResult::NO_ERROR
    EFJ   ThenIoresult2
    UJPL  ElseIoresult

    ThenIoresult2:
    ; WriteString(Files.1, 'Can't find ', 0)
    LDE   KERNEL, KernelData::Files + 1
    LCO   CanTFindText2
    LDCI  Register::REC
    LPR
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING

    ; WriteString(Files.1, Name, 0)
    LDE   KERNEL, KernelData::Files + 1
    LLA   Name
    LDCN
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING

    ; WorkNow^.HAS_TEXT := FALSE
    LDL   WorkNow
    INC   WorkState::HAS_TEXT
    LDCI  0
    STO
    UJPL  EndIoresult

    ElseIoresult:
    ; Title := WorkNow^.TEXT_FILE^.HEADER.TITLE
    LLA   Title
    LDL   WorkNow
    IND   WorkState::TEXT_FILE
    INC   FileInformation::HEADER + DirectoryEntry::TITLE
    ASTR  0, 15

    ; IF HasNoPoint THEN
    LDL   HasNoPoint
    FJPL  EndHasNoPoint

    ; Copy(Title, Temp, 1, LENGTH(Title) - 5)
    ; Title := Temp
    LLA   Title
    LLA   Title
    LDCN
    LLA   Temp
    LDCI  1
    LLA   Title
    LDCI  0
    LDB
    LDCI  5
    SBI
    CXG   STRINGOP, StringOps::COPY
    LLA   Temp
    ASTR  0, 15

    EndHasNoPoint:
    ; Temp := 0
    ; Copy(SystemFiles[Program], Volume, 1, Find(':', SystemFiles[Program]))
    ; Concatenate(Temp, Volume, 23)
    ; Concatenate(Temp, 'SYSTEM.SWAPDISK', 38)
    ; Name := Temp
    LLA   Name
    LDCI  0
    STL   Temp
    LLA   Temp
    LAO   KernelData::SystemFiles
    LDL   Program
    IXA   12
    LDCN
    LLA   Volume
    LDCI  1
    LDCI  0
    LCO   CompileText4
    LDCI  Register::REC
    LPR
    LAO   KernelData::SystemFiles
    LDL   Program
    IXA   12
    LDCN
    CXG   STRINGOP, StringOps::FIND
    CXG   STRINGOP, StringOps::COPY
    LLA   Volume
    LDCN
    LDCI  23
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp
    LCO   SystemSwapdiskText
    LDCI  Register::REC
    LPR
    LDCI  38
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp
    ASTR  0, 255

    ; Open(SwapFile, Name, TRUE, NIL)
    LDO   KernelData::SwapFile
    LLA   Name
    LDCN
    LDCI  1
    LDCN
    CXG   FILEOPS, FileOps::OPEN

    ; CodeName := '*SYSTEM.WRK.CODE[*]'
    LLA   CodeName
    LCO   SystemWrkCodeText
    ASTR  1, 255

    ; IF NOT WorkNow^.HAS_TEXT THEN
    LDL   WorkNow
    IND   WorkState::HAS_TEXT
    LNOT
    FJPL  EndHasText2

    ; WriteString(Files.1, 'To what codefile? ', 0)
    LDE   KERNEL, KernelData::Files + 1
    LCO   ToWhatCodefileText
    LDCI  Register::REC
    LPR
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING

    ; ReadString(Files, Name, 255)
    LDE   KERNEL, KernelData::Files
    LLA   Name
    LDCI  255
    CXG   PASCALIO, PascalIo::READ_STRING

    ; ReadLine(Files)
    LDE   KERNEL, KernelData::Files
    CXG   PASCALIO, PascalIo::READ_LINE

    ; IF Name <> '' THEN
    LLA   Name
    LCO   CompileText5
    EQSTR 1, 0
    BNOT
    FJPL  EndHasText2

    ; IF Name[1] = Shared^.KEYS.WORD7.ESCAPE THEN
    LLA   Name
    LDCI  1
    LDB
    LDO   KernelData::Shared
    INC   Syscom::KEYS + KeyControl::WORD7
    LDCI  KeyWord7Bits::ESCAPE_WIDTH
    LDCI  KeyWord7Bits::ESCAPE_BIT
    LDP
    NFJ   ThenName
    UJPL  EndName

    ThenName:
    ; GOTO EndIoresult
    UJPL  EndIoresult
    .byte $8B, $83, $00                ; a jump that nothing reaches

    EndName:
    ; Place := Find('$', Name)
    LDCI  0
    LCO   CompileText6
    LDCI  Register::REC
    LPR
    LLA   Name
    LDCN
    CXG   STRINGOP, StringOps::FIND
    STL   Place

    WhilePlace:
    ; WHILE Place <> 0 DO
    LDL   Place
    LDCI  0
    EFJ   ThenPlace
    UJPL  EndPlace

    ThenPlace:
    ; Delete(Name, Place, 1)
    LLA   Name
    LDL   Place
    LDCI  1
    CXG   STRINGOP, StringOps::DELETE

    ; Insert(Title, Name, 255, Place)
    LLA   Title
    LDCN
    LLA   Name
    LDCI  255
    LDL   Place
    CXG   STRINGOP, StringOps::INSERT

    ; Place := Find('$', Name)
    LDCI  0
    LCO   CompileText7
    LDCI  Register::REC
    LPR
    LLA   Name
    LDCN
    CXG   STRINGOP, StringOps::FIND
    STL   Place
    UJPL  WhilePlace

    EndPlace:
    ; IF Name[LENGTH(Name)] = '.' THEN
    LLA   Name
    LLA   Name
    LDCI  0
    LDB
    LDB
    LDCI  '.'
    NFJ   ThenName2
    UJPL  ElseName

    ThenName2:
    ; Copy(Name, Temp, 1, LENGTH(Name) - 1)
    ; CodeName := Temp
    LLA   CodeName
    LLA   Name
    LDCN
    LLA   Temp
    LDCI  1
    LLA   Name
    LDCI  0
    LDB
    DECI
    CXG   STRINGOP, StringOps::COPY
    LLA   Temp
    ASTR  0, 255
    UJPL  EndHasText2

    ElseName:
    ; Temp := 0
    ; Concatenate(Temp, Name, 255)
    ; Concatenate(Temp, '.CODE[*]', 255)
    ; CodeName := Temp
    LLA   CodeName
    LDCI  0
    STL   Temp
    LLA   Temp
    LLA   Name
    LDCN
    LDCI  255
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp
    LCO   CodeText5
    LDCI  Register::REC
    LPR
    LDCI  255
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp
    ASTR  0, 255

    EndHasText2:
    ; Open(WorkNow^.CODE_FILE, CodeName, FALSE, NIL)
    LDL   WorkNow
    IND   WorkState::CODE_FILE
    LLA   CodeName
    LDCN
    LDCI  0
    LDCN
    CXG   FILEOPS, FileOps::OPEN

    ; IF IORESULT <> NO_ERROR THEN
    LDCI  0
    CXG   KERNEL, Kernel::IORESULT
    LDCI  IoResult::NO_ERROR
    EFJ   ThenIoresult3
    UJPL  ElseIoresult2

    ThenIoresult3:
    ; WriteString(Files.1, 'Can't open ', 0)
    LDE   KERNEL, KernelData::Files + 1
    LCO   CanTOpenText
    LDCI  Register::REC
    LPR
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING

    ; WriteString(Files.1, CodeName, 0)
    LDE   KERNEL, KernelData::Files + 1
    LLA   CodeName
    LDCN
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING
    UJPL  EndIoresult

    ElseIoresult2:
    ; WorkNow^.ERROR_NUMBER := 0
    LDL   WorkNow
    INC   WorkState::ERROR_NUMBER
    LDCI  0
    STO

    ; WorkNow^.ERROR_BLOCK := 0
    LDL   WorkNow
    INC   WorkState::ERROR_BLOCK
    LDCI  0
    STO

    ; WorkNow^.ERROR_SYMBOL := 0
    LDL   WorkNow
    INC   WorkState::ERROR_SYMBOL
    LDCI  0
    STO

    ; IF After = LINK_AND_RUN THEN
    LDL   After
    LDCI  State::LINK_AND_RUN
    NFJ   ThenAfter3
    UJPL  EndAfter3

    ThenAfter3:
    ; After := COMPILE
    LDCI  State::COMPILE
    STL   After

    EndAfter3:
    ; Leave(After)
    LDL   After
    CIP   1, GetCommand::LEAVE

    EndIoresult:
    ; Close(WorkNow^.TEXT_FILE, NORMAL)
    LDL   WorkNow
    IND   WorkState::TEXT_FILE
    LDCI  Closing::NORMAL
    CXG   FILEOPS, FileOps::CLOSE

    ; Close(SwapFile, NORMAL)
    LDO   KernelData::SwapFile
    LDCI  Closing::NORMAL
    CXG   FILEOPS, FileOps::CLOSE

    Exit:
    RPU   409
.endproc

    .byte $00, $12             ; not used

;; After the compiler: runs the editor at an error, or keeps the code's name as the work file's.
.proc EndCompile
    ; PROCEDURE EndCompile
    WorkNow = 1  ; ^WorkState: <KernelData::Work>
    Temp = 2     ; STRING[15]: a text in work

    ProcedureHeader Exit, 9

    ; Close(Work.TEXT_FILE, NORMAL)
    LAO   KernelData::Work
    IND   WorkState::TEXT_FILE
    LDCI  Closing::NORMAL
    CXG   FILEOPS, FileOps::CLOSE

    ; Close(SwapFile, NORMAL)
    LDO   KernelData::SwapFile
    LDCI  Closing::NORMAL
    CXG   FILEOPS, FileOps::CLOSE

    ; WorkNow := @Work
    LAO   KernelData::Work
    STL   WorkNow

    ; IF WorkNow^.ERROR_NUMBER > 0 THEN
    LDL   WorkNow
    IND   WorkState::ERROR_NUMBER
    LDCI  0
    LEQI
    FJP   ThenErrorNumber
    UJPL  ElseErrorNumber

    ThenErrorNumber:
    ; IF WorkNow^.ERROR_BLOCK > 0 THEN
    LDL   WorkNow
    IND   WorkState::ERROR_BLOCK
    LDCI  0
    LEQI
    FJP   ThenErrorBlock
    UJPL  EndErrorBlock

    ThenErrorBlock:
    ; ClearScreen
    CXG   SCREENOP, ScreenOps::CLEAR_SCREEN

    ; WriteLine(Files.1)
    LDE   KERNEL, KernelData::Files + 1
    CXG   PASCALIO, PascalIo::WRITE_LINE

    ; IF FindProgram(EDITOR) THEN
    LDCI  0
    LDCI  SystemFile::EDITOR
    CIP   1, GetCommand::FIND_PROGRAM
    FJPL  EndErrorBlock

    ; Leave(RUN)
    LDCI  State::RUN
    CIP   1, GetCommand::LEAVE

    EndErrorBlock:
    UJPL  Exit

    ElseErrorNumber:
    ; IF WorkNow^.CODE_NAME <> 'SYSTEM.WRK.CODE' THEN
    LDL   WorkNow
    INC   WorkState::CODE_NAME
    LCO   SystemWrkCodeText2
    EQSTR 1, 0
    FJP   ThenCodeName
    UJPL  EndCodeName

    ThenCodeName:
    ; WorkNow^.CODE_VOLUME := WorkNow^.CODE_FILE^.VOLUME
    LDL   WorkNow
    INC   WorkState::CODE_VOLUME
    LDL   WorkNow
    IND   WorkState::CODE_FILE
    INC   FileInformation::VOLUME
    ASTR  0, 7

    ; WorkNow^.CODE_NAME := WorkNow^.CODE_FILE^.HEADER.TITLE
    LDL   WorkNow
    INC   WorkState::CODE_NAME
    LDL   WorkNow
    IND   WorkState::CODE_FILE
    INC   FileInformation::HEADER + DirectoryEntry::TITLE
    ASTR  0, 15

    ; IF WorkNow^.CODE_NAME <> 'SYSTEM.WRK.CODE' THEN
    LDL   WorkNow
    INC   WorkState::CODE_NAME
    LCO   SystemWrkCodeText3
    EQSTR 1, 0
    FJP   ThenCodeName2
    UJPL  EndCodeName

    ThenCodeName2:
    ; WorkNow^.WORK_VOLUME := WorkNow^.CODE_VOLUME
    LDL   WorkNow
    INC   WorkState::WORK_VOLUME
    LDL   WorkNow
    INC   WorkState::CODE_VOLUME
    ASTR  0, 7

    ; IF LENGTH(WorkNow^.CODE_NAME) > 5 THEN
    LDL   WorkNow
    INC   WorkState::CODE_NAME
    LDCI  0
    LDB
    LDCI  5
    LEQI
    FJP   ThenCodeName3
    UJPL  EndCodeName

    ThenCodeName3:
    ; Copy(WorkNow^.CODE_NAME, Temp, LENGTH(WorkNow^.CODE_NAME) - 4, 5)
    LDL   WorkNow
    INC   WorkState::CODE_NAME
    LDCN
    LLA   Temp
    LDL   WorkNow
    INC   WorkState::CODE_NAME
    LDCI  0
    LDB
    LDCI  4
    SBI
    LDCI  5
    CXG   STRINGOP, StringOps::COPY

    ; IF Temp = '.CODE' THEN
    LLA   Temp
    LCO   CodeText6
    EQSTR 1, 0
    FJPL  EndCodeName

    ; Copy(WorkNow^.CODE_NAME, Temp, 1, LENGTH(WorkNow^.CODE_NAME) - 5)
    ; WorkNow^.WORK_NAME := Temp
    LDL   WorkNow
    INC   WorkState::WORK_NAME
    LDL   WorkNow
    INC   WorkState::CODE_NAME
    LDCN
    LLA   Temp
    LDCI  1
    LDL   WorkNow
    INC   WorkState::CODE_NAME
    LDCI  0
    LDB
    LDCI  5
    SBI
    CXG   STRINGOP, StringOps::COPY
    LLA   Temp
    ASTR  0, 15

    EndCodeName:
    ; WorkNow^.HAS_CODE := TRUE
    LDL   WorkNow
    INC   WorkState::HAS_CODE
    LDCI  1
    STO

    ; IF LastState = COMPILE_AND_RUN THEN
    LOD   1, RunCommandsFrame::LastState
    LDCI  State::COMPILE_AND_RUN
    NFJ   GoOn
    UJPL  Exit

    GoOn:
    ; RunWorkFile(TRUE)
    LDCI  1
    CIP   1, GetCommand::RUN_WORK_FILE

    Exit:
    RPU   9
.endproc

    .byte $13                  ; not used

;; Runs a program from the tape: its machine code goes to the low memory, its segments come as a volume in VDP RAM. The
;; tape has first a block with the words' count and the parts' lengths, then the parts.
.proc ExecuteTape
    ; PROCEDURE ExecuteTape
    End = 1      ; WORD: LAFM: the end of the free low memory
    Index = 2    ; INTEGER: the part
    Place = 3    ; ^WORD: where it goes
    Pointer = 4  ; ^WORD: the address of FFAM or LAFM
    Lengths = 5  ; ARRAY[32] OF INTEGER: the words of all parts, the parts' bytes, then 0

    ProcedureHeader Exit, 36

    ; UNITCLEAR(128)
    LDCI  128
    CXG   KERNEL, Kernel::UNITCLEAR

    ; Pointer := 10114
    LDCI  10114
    STL   Pointer

    ; End := Pointer^
    LDL   Pointer
    IND   0
    STL   End

    ; Pointer := 10112
    LDCI  10112
    STL   Pointer

    ; LowMemoryStart := Pointer^
    LAO   KernelData::LowMemoryStart
    LDL   Pointer
    IND   0
    STO

    ; Place := 16412
    LDCI  16412
    STL   Place

    ; Place := Place^
    LDL   Place
    IND   0
    STL   Place

    ; Place^ := LowMemoryStart
    LDL   Place
    LAO   KernelData::LowMemoryStart
    IND   0
    STO

    ; UNITREAD(128, Lengths, 0, 64, 0, 0)
    LDCI  128
    LLA   Lengths
    LDCI  0
    LDCI  64
    LDCI  0
    LDCI  0
    CXG   KERNEL, Kernel::UNITREAD

    ; IF Lengths[1 - 1] > (End - LowMemoryStart) THEN
    LLA   Lengths
    LDCI  1
    DECI
    IXA   1
    IND   0
    LDL   End
    LAO   KernelData::LowMemoryStart
    IND   0
    SBI
    LEQI
    FJP   ThenLengths
    UJPL  EndLengths

    ThenLengths:
    ; WriteString(Files.1, 'No room', 0)
    LDE   KERNEL, KernelData::Files + 1
    LCO   NoRoomText2
    LDCI  Register::REC
    LPR
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING

    ; Exit(GetCommand::Execute)
    LDCI  GETCMD
    LDCI  GetCommand::EXECUTE
    LDCI  0
    CXG   KERNEL, Kernel::EXIT

    EndLengths:
    ; Index := 2
    LDCI  2
    STL   Index

    RepeatLengths:
    ; Place := Pointer^
    LDL   Pointer
    IND   0
    STL   Place

    ; UNITREAD(128, Place, 0, Lengths[Index - 1], 0, 16384)
    LDCI  128
    LDL   Place
    LDCI  0
    LLA   Lengths
    LDL   Index
    DECI
    IXA   1
    IND   0
    LDCI  0
    LDCI  16384
    CXG   KERNEL, Kernel::UNITREAD

    ; Pointer^ := Pointer^ + Lengths[Index - 1]
    LDL   Pointer
    LDL   Pointer
    IND   0
    LLA   Lengths
    LDL   Index
    DECI
    IXA   1
    IND   0
    ADI
    STO

    ; Index := Index + 1
    LDL   Index
    INCI
    STL   Index

    ; UNTIL Lengths[Index - 1] = 0
    LLA   Lengths
    LDL   Index
    DECI
    IXA   1
    IND   0
    LDCI  0
    NFJ   ThenLengths2
    UJPL  RepeatLengths

    ThenLengths2:
    ; UNITCLEAR(13)
    LDCI  13
    CXG   KERNEL, Kernel::UNITCLEAR

    ; IF LoadProgram(Name, FALSE, Message) THEN
    LDCI  0
    LDA   1, ExecuteFrame::Name
    LDCN
    LDCI  0
    LDA   1, ExecuteFrame::Message
    CIP   2, GetCommand::LOAD_PROGRAM
    FJPL  ElseLoadProgram

    ; Leave(RUN_TAPE)
    LDCI  State::RUN_TAPE
    CIP   2, GetCommand::LEAVE
    UJPL  Exit

    ElseLoadProgram:
    ; Pointer^ := LowMemoryStart
    LDL   Pointer
    LAO   KernelData::LowMemoryStart
    IND   0
    STO

    ; WriteString(Files.1, Message, 0)
    LDE   KERNEL, KernelData::Files + 1
    LDA   1, ExecuteFrame::Message
    LDCN
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING

    Exit:
    RPU   36
.endproc

    .byte $00                  ; not used

;; X(ecute: asks for a program and for redirections, which start at the word before a =.
.proc Execute
    ; PROCEDURE Execute
    .using ExecuteFrame

    ProcedureHeader Exit, 468

    ; IF HasChained THEN
    LDE   COMMANDI, CommandIoData::HasChained
    FJPL  ElseHasChained

    ; NextChained(Name)
    LLA   Name
    CXG   COMMANDI, CommandIo::NEXT_CHAINED
    UJPL  EndHasChained

    ElseHasChained:
    ; WriteString(Files.1, 'What file? ', 0)
    LDE   KERNEL, KernelData::Files + 1
    LCO   WhatFileText
    LDCI  Register::REC
    LPR
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING

    ; ReadString(Files, Name, 255)
    LDE   KERNEL, KernelData::Files
    LLA   Name
    LDCI  255
    CXG   PASCALIO, PascalIo::READ_STRING

    ; ReadLine(Files)
    LDE   KERNEL, KernelData::Files
    CXG   PASCALIO, PascalIo::READ_LINE

    EndHasChained:
    ; IF LENGTH(Name) > 0 THEN
    LLA   Name
    LDCI  0
    LDB
    LDCI  0
    LEQI
    BNOT
    FJPL  Exit

    ; Place := 1
    LDCI  1
    STL   Place

    WhilePlace:
    ; WHILE (Place <= LENGTH(Name)) AND (Name[Place] <> '=') DO
    LDL   Place
    LLA   Name
    LDCI  0
    LDB
    LEQI
    LLA   Name
    LDL   Place
    LDB
    LDCI  '='
    NEQI
    LAND
    FJPL  EndPlace

    ; Place := Place + 1
    LDL   Place
    INCI
    STL   Place
    UJPL  WhilePlace

    EndPlace:
    ; IF (Place <= LENGTH(Name)) AND (Name[Place] = '=') THEN
    LDL   Place
    LLA   Name
    LDCI  0
    LDB
    LEQI
    LLA   Name
    LDL   Place
    LDB
    LDCI  '='
    EQUI
    LAND
    FJPL  EndPlace2

    WhilePlace2:
    ; WHILE (Place > 1) AND (Name[Place] <> ' ') DO
    LDL   Place
    LDCI  1
    LEQI
    BNOT
    LLA   Name
    LDL   Place
    LDB
    LDCI  ' '
    NEQI
    LAND
    FJPL  EndPlace2

    ; Place := Place - 1
    LDL   Place
    DECI
    STL   Place
    UJPL  WhilePlace2

    EndPlace2:
    ; LENGTH(Changes) := (LENGTH(Name) - Place) + 1
    LLA   Changes
    LDCI  0
    LLA   Name
    LDCI  0
    LDB
    LDL   Place
    SBI
    INCI
    STB

    ; LENGTH(Name) := Place - 1
    LLA   Name
    LDCI  0
    LDL   Place
    DECI
    STB

    ; IF LENGTH(Changes) > 0 THEN
    LLA   Changes
    LDCI  0
    LDB
    LDCI  0
    LEQI
    FJP   ThenLength
    UJPL  EndLength

    ThenLength:
    ; MOVELEFT(Name, Place, Changes, 1, LENGTH(Changes))
    LLA   Name
    LDL   Place
    LLA   Changes
    LDCI  1
    LLA   Changes
    LDCI  0
    LDB
    CXG   KERNEL, Kernel::MOVELEFT

    EndLength:
    ; IF LENGTH(Changes) > 0 THEN
    LLA   Changes
    LDCI  0
    LDB
    LDCI  0
    LEQI
    FJP   ThenLength2
    UJPL  EndLength2

    ThenLength2:
    ; IF NOT Redirect(Changes) THEN
    LDCI  0
    LLA   Changes
    LDCN
    CXG   COMMANDI, CommandIo::REDIRECT
    FJP   ThenLength3
    UJPL  EndLength2

    ThenLength3:
    ; WriteString(Files.1, 'redirection error', 0)
    LDE   KERNEL, KernelData::Files + 1
    LCO   RedirectionErrorText
    LDCI  Register::REC
    LPR
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING

    ; EndRedirections(TRUE)
    LDCI  1
    CXG   COMMANDI, CommandIo::END_REDIRECTIONS

    ; Exit(GetCommand::Execute)
    LDCI  GETCMD
    LDCI  GetCommand::EXECUTE
    LDCI  0
    CXG   KERNEL, Kernel::EXIT

    EndLength2:
    ; WHILE (LENGTH(Name) > 0) AND (Name[LENGTH(Name)] = ' ') DO
    LLA   Name
    LDCI  0
    LDB
    LDCI  0
    LEQI
    BNOT
    LLA   Name
    LLA   Name
    LDCI  0
    LDB
    LDB
    LDCI  ' '
    EQUI
    LAND
    FJPL  EndLength3

    ; Delete(Name, LENGTH(Name), 1)
    LLA   Name
    LLA   Name
    LDCI  0
    LDB
    LDCI  1
    CXG   STRINGOP, StringOps::DELETE
    UJPL  EndLength2

    EndLength3:
    ; IF LENGTH(Name) > 0 THEN
    LLA   Name
    LDCI  0
    LDB
    LDCI  0
    LEQI
    BNOT
    FJPL  Exit

    ; ToCapitals(Name)
    LLA   Name
    CIP   1, GetCommand::TO_CAPITALS

    ; Copy(Name, Temp, 1, 5)
    LLA   Name
    LDCN
    LLA   Temp
    LDCI  1
    LDCI  5
    CXG   STRINGOP, StringOps::COPY

    ; GOTO CheckTape
    LLA   Temp
    UJPL  CheckTape
    .byte $00, $00             ; not used

    NextGrom $3CDB

    CheckTape:
    ; IsTape := Temp = 'TAPE:'
    LCO   TapeText
    EQSTR 1, 0
    STL   IsTape

    ; IF IsTape THEN
    LDL   IsTape
    FJPL  EndIsTape

    ; Copy(Name, Temp, 6, LENGTH(Name) - 5)
    ; TapeName := Temp
    LLA   TapeName
    LLA   Name
    LDCN
    LLA   Temp
    LDCI  6
    LLA   Name
    LDCI  0
    LDB
    LDCI  5
    SBI
    CXG   STRINGOP, StringOps::COPY
    LLA   Temp
    ASTR  0, 80

    ; IF TapeName = '' THEN
    LLA   TapeName
    LCO   ExecuteText
    EQSTR 1, 0
    FJPL  EndTapeName

    ; TapeName := 'XCASS'
    LLA   TapeName
    LCO   XcassText
    ASTR  1, 80

    EndTapeName:
    ; Temp := 0
    ; Concatenate(Temp, '#13:', 4)
    ; Concatenate(Temp, TapeName, 84)
    ; Name := Temp
    LLA   Name
    LDCI  0
    STL   Temp
    LLA   Temp
    LCO   Text13
    LDCI  Register::REC
    LPR
    LDCI  4
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp
    LLA   TapeName
    LDCN
    LDCI  84
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp
    ASTR  0, 255

    EndIsTape:
    ; IF Name[LENGTH(Name)] = '.' THEN
    LLA   Name
    LLA   Name
    LDCI  0
    LDB
    LDB
    LDCI  '.'
    NFJ   ThenName
    UJPL  ElseName

    ThenName:
    ; Delete(Name, LENGTH(Name), 1)
    LLA   Name
    LLA   Name
    LDCI  0
    LDB
    LDCI  1
    CXG   STRINGOP, StringOps::DELETE
    UJPL  EndName

    ElseName:
    ; Insert('.CODE', Name, 255, LENGTH(Name) + 1)
    LCO   CodeText7
    LDCI  Register::REC
    LPR
    LLA   Name
    LDCI  255
    LLA   Name
    LDCI  0
    LDB
    INCI
    CXG   STRINGOP, StringOps::INSERT

    EndName:
    ; IF IsTape THEN
    LDL   IsTape
    FJPL  ElseIsTape

    ; ExecuteTape
    CLP   GetCommand::EXECUTE_TAPE
    UJPL  Exit

    ElseIsTape:
    ; IF LoadProgram(Name, FALSE, Message) THEN
    LDCI  0
    LLA   Name
    LDCN
    LDCI  0
    LLA   Message
    CIP   1, GetCommand::LOAD_PROGRAM
    FJPL  ElseLoadProgram

    ; Leave(RUN)
    LDCI  State::RUN
    CIP   1, GetCommand::LEAVE
    UJPL  Exit

    ElseLoadProgram:
    ; WriteString(Files.1, Message, 0)
    LDE   KERNEL, KernelData::Files + 1
    LLA   Message
    LDCN
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING

    Exit:
    RPU   468
.endproc

    .byte $84                  ; not used

;; R(un: the work file's program, or the compiler first if there is only a text.
.proc RunWorkFile
    ; PROCEDURE RunWorkFile(ShouldLink: BOOLEAN)
    ShouldLink = 14  ; BOOLEAN: whether the linker may run first
    WorkNow = 1      ; ^WorkState: <KernelData::Work>
    Temp = 2         ; STRING[23]: the program's name

    ProcedureHeader Exit, 13

    ; WorkNow := @Work
    LAO   KernelData::Work
    STL   WorkNow

    ; IF WorkNow^.HAS_CODE THEN
    LDL   WorkNow
    IND   WorkState::HAS_CODE
    FJPL  ElseHasCode

    ; ClearScreen
    CXG   SCREENOP, ScreenOps::CLEAR_SCREEN

    ; WriteLine(Files.1)
    LDE   KERNEL, KernelData::Files + 1
    CXG   PASCALIO, PascalIo::WRITE_LINE

    ; Temp := 0
    ; Concatenate(Temp, WorkNow^.CODE_VOLUME, 7)
    ; Concatenate(Temp, ':', 8)
    ; Concatenate(Temp, WorkNow^.CODE_NAME, 23)
    ; IF LoadProgram(Temp, ShouldLink, Message) THEN
    LDCI  0
    LDCI  0
    STL   Temp
    LLA   Temp
    LDL   WorkNow
    INC   WorkState::CODE_VOLUME
    LDCN
    LDCI  7
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp
    LCO   RunWorkFileText
    LDCI  Register::REC
    LPR
    LDCI  8
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp
    LDL   WorkNow
    INC   WorkState::CODE_NAME
    LDCN
    LDCI  23
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp
    LDCN
    LDL   ShouldLink
    LDA   1, RunCommandsFrame::Message
    CIP   1, GetCommand::LOAD_PROGRAM
    FJPL  ElseLoadProgram

    ; WriteString(Files.1, 'Running...', 0)
    LDE   KERNEL, KernelData::Files + 1
    LCO   RunningText
    LDCI  Register::REC
    LPR
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING

    ; WriteLine(Files.1)
    LDE   KERNEL, KernelData::Files + 1
    CXG   PASCALIO, PascalIo::WRITE_LINE

    ; Leave(RUN)
    LDCI  State::RUN
    CIP   1, GetCommand::LEAVE
    UJPL  EndLoadProgram

    ElseLoadProgram:
    ; WriteString(Files.1, Message, 0)
    LDE   KERNEL, KernelData::Files + 1
    LDA   1, RunCommandsFrame::Message
    LDCN
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING

    EndLoadProgram:
    UJPL  Exit

    ElseHasCode:
    ; Compile(COMPILE_AND_RUN)
    LDCI  State::COMPILE_AND_RUN
    CIP   1, GetCommand::COMPILE

    Exit:
    RPU   14
.endproc

;; M(onitor: takes commands that write the keys down in a file.
.proc Monitor
    ; PROCEDURE Monitor
    Command = 1  ; CHAR: the command's key

    ProcedureHeader Exit, 1

    ; IsMonitoring := FALSE
    LDCI  0
    STE   COMMANDI, CommandIoData::IsMonitoring

    RepeatCommand:
    ; Command := Ask('Monitor: B(egin, E(nd, A(bort, S(uspend, R(esume ', -1, -1, 0, 0, ['A', 'B', 'E', 'R', 'S'],
    ;   FALSE, ',')
    LDCI  0
    LCO   MonitorBEginEText
    LDCI  Register::REC
    LPR
    LDCI  1
    NGI
    LDCI  1
    NGI
    LDCI  0
    LDCI  0
    LDC   MonitorSet, 6
    LDCI  6
    ADJ   16
    LDCI  0
    LDCI  ','
    CXG   SCREENOP, ScreenOps::ASK
    STL   Command

    ; ClearScreen
    CXG   SCREENOP, ScreenOps::CLEAR_SCREEN

    ; WriteLine(Files.1)
    LDE   KERNEL, KernelData::Files + 1
    CXG   PASCALIO, PascalIo::WRITE_LINE

    ; IF Command = 'B' THEN
    LDL   Command
    LDCI  'B'
    NFJ   ThenCommand
    UJPL  ElseCommand

    ThenCommand:
    ; OpenMonitor
    CXG   COMMANDI, CommandIo::OPEN_MONITOR
    UJPL  EndCommand

    ElseCommand:
    ; IF Command = 'E' THEN
    LDL   Command
    LDCI  'E'
    NFJ   ThenCommand2
    UJPL  ElseCommand2

    ThenCommand2:
    ; CloseMonitor(TRUE)
    LDCI  1
    CXG   COMMANDI, CommandIo::CLOSE_MONITOR
    UJPL  EndCommand

    ElseCommand2:
    ; IF Command = 'A' THEN
    LDL   Command
    LDCI  'A'
    NFJ   ThenCommand3
    UJPL  ElseCommand3

    ThenCommand3:
    ; CloseMonitor(FALSE)
    LDCI  0
    CXG   COMMANDI, CommandIo::CLOSE_MONITOR
    UJPL  EndCommand

    ElseCommand3:
    ; IF Command = 'S' THEN
    LDL   Command
    LDCI  'S'
    NFJ   ThenCommand4
    UJPL  ElseCommand4

    ThenCommand4:
    ; IsMonitoring := FALSE
    LDCI  0
    STE   COMMANDI, CommandIoData::IsMonitoring
    UJPL  EndCommand

    ElseCommand4:
    ; IF Command = 'R' THEN
    LDL   Command
    LDCI  'R'
    NFJ   ThenCommand5
    UJPL  EndCommand

    ThenCommand5:
    ; IF IsMonitorOpen THEN
    LDE   COMMANDI, CommandIoData::IsMonitorOpen
    FJPL  ElseIsMonitorOpen

    ; IsMonitoring := TRUE
    LDCI  1
    STE   COMMANDI, CommandIoData::IsMonitoring
    UJPL  EndCommand

    ElseIsMonitorOpen:
    ; WriteString(Files.1, 'no monitor open', 0)
    LDE   KERNEL, KernelData::Files + 1
    LCO   NoMonitorOpenText
    LDCI  Register::REC
    LPR
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING

    EndCommand:
    ; UNTIL Command IN ['R', 'S']
    LDL   Command
    LDC   MonitorSet2, 6
    LDCI  6
    INN
    FJPL  RepeatCommand

    Exit:
    RPU   1
.endproc

;; Ends the last program's redirections, and makes the standard files the console's again.
.proc ResetConsole
    ; PROCEDURE ResetConsole

    ProcedureHeader Exit, 0

    ; IF IsInputChanged OR IsOutputChanged THEN
    LDE   COMMANDI, CommandIoData::IsInputChanged
    LDE   COMMANDI, CommandIoData::IsOutputChanged
    LOR
    FJPL  EndIsInputChanged

    ; IF Redirect('pi="" pi= po=') THEN
    LDCI  0
    LCO   PiPiPoText
    LDCI  Register::REC
    LPR
    CXG   COMMANDI, CommandIo::REDIRECT
    FJPL  EndIsInputChanged

    EndIsInputChanged:
    ; InputFile^.AT_END := FALSE
    LDO   KernelData::InputFile
    INC   FileInformation::AT_END
    LDCI  0
    STO

    ; InputFile^.STATE := NEEDS_CHARACTER
    LDO   KernelData::InputFile
    INC   FileInformation::STATE
    LDCI  FileState::NEEDS_CHARACTER
    STO

    ; InputFile^.AT_LINE_END := FALSE
    LDO   KernelData::InputFile
    INC   FileInformation::AT_LINE_END
    LDCI  0
    STO

    ; OutputFile^.AT_END := FALSE
    LDO   KernelData::OutputFile
    INC   FileInformation::AT_END
    LDCI  0
    STO

    ; KeyboardFile^.AT_END := FALSE
    LDO   KernelData::KeyboardFile
    INC   FileInformation::AT_END
    LDCI  0
    STO

    ; KeyboardFile^.STATE := NEEDS_CHARACTER
    LDO   KernelData::KeyboardFile
    INC   FileInformation::STATE
    LDCI  FileState::NEEDS_CHARACTER
    STO

    ; Files[0] := InputFile
    LAO   KernelData::Files
    LDCI  0
    IXA   1
    LDO   KernelData::InputFile
    STO

    ; Files[1] := OutputFile
    LAO   KernelData::Files
    LDCI  1
    IXA   1
    LDO   KernelData::OutputFile
    STO

    Exit:
    RPU   0
.endproc

    .byte $00                  ; not used

;; Shows the menu, and takes the user's choice.
.proc ShowMenu
    ; PROCEDURE ShowMenu
    Last = 1  ; INTEGER: the last line

    ProcedureHeader Exit, 1

    ; ClearScreen
    CXG   SCREENOP, ScreenOps::CLEAR_SCREEN

    ; WriteString(Files.1, '  Press', 0)
    LDE   KERNEL, KernelData::Files + 1
    LCO   PressText
    LDCI  Register::REC
    LPR
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING

    ; WriteLine(Files.1)
    LDE   KERNEL, KernelData::Files + 1
    CXG   PASCALIO, PascalIo::WRITE_LINE

    ; FOR Index := 1 TO Count DO
    LDCI  1
    LOD   1, RunMenuFrame::Count
    STL   Last
    STR   1, RunMenuFrame::Index

    WhileIndex:
    LOD   1, RunMenuFrame::Index
    LDL   Last
    LEQI
    FJPL  EndIndex

    ; WriteInteger(Files.1, Index, 3)
    LDE   KERNEL, KernelData::Files + 1
    LOD   1, RunMenuFrame::Index
    LDCI  3
    CXG   PASCALIO, PascalIo::WRITE_INTEGER

    ; WriteString(Files.1, '  For ', 0)
    LDE   KERNEL, KernelData::Files + 1
    LCO   ForText
    LDCI  Register::REC
    LPR
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING

    ; WriteString(Files.1, Entries[Index - 1].DESCRIPTION, 0)
    LDE   KERNEL, KernelData::Files + 1
    LDA   1, RunMenuFrame::Entries
    LOD   1, RunMenuFrame::Index
    DECI
    IXA   .sizeof(MenuEntry)
    INC   MenuEntry::DESCRIPTION
    LDCN
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING

    ; WriteLine(Files.1)
    LDE   KERNEL, KernelData::Files + 1
    CXG   PASCALIO, PascalIo::WRITE_LINE

    ; The next one.
    LOD   1, RunMenuFrame::Index
    INCI
    STR   1, RunMenuFrame::Index
    UJPL  WhileIndex

    EndIndex:
    ; UNITREAD(2, Choice, 0, 1, 0, 0)
    LDCI  2
    LDA   1, RunMenuFrame::Choice
    LDCI  0
    LDCI  1
    LDCI  0
    LDCI  0
    CXG   KERNEL, Kernel::UNITREAD

    ; Choice := (Choice DIV 256) - 48
    LOD   1, RunMenuFrame::Choice
    LDCI  256
    DVI
    LDCI  48
    SBI
    STR   1, RunMenuFrame::Choice

    ; IF (Choice >= 1) AND (Choice <= Count) THEN
    LOD   1, RunMenuFrame::Choice
    LDCI  1
    GEQI
    LOD   1, RunMenuFrame::Choice
    LOD   1, RunMenuFrame::Count
    LEQI
    LAND
    FJPL  EndChoice

    ; Exit(GetCommand::ShowMenu)
    LDCI  GETCMD
    LDCI  GetCommand::SHOW_MENU
    LDCI  0
    CXG   KERNEL, Kernel::EXIT

    EndChoice:
    ; UNITCLEAR(1)
    LDCI  1
    CXG   KERNEL, Kernel::UNITCLEAR

    ; UNTIL FALSE
    LDCI  0
    FJPL  EndIndex

    Exit:
    RPU   1
.endproc

    .byte $00                  ; not used

;; Shows the menu, and runs the programs that the user picks.
.proc RunMenu
    ; PROCEDURE RunMenu
    .using RunMenuFrame

    ProcedureHeader Exit, 535

    ; Prepare(File, NIL, -1)
    LLA   File
    LDCN
    LDCI  1
    NGI
    CXG   FILEOPS, FileOps::PREPARE

    RepeatChoice:
    ; Open(File, '#15:XDISK.MENU', TRUE, NIL)
    LLA   File
    LCO   Text15XdiskMenu
    LDCI  Register::REC
    LPR
    LDCI  1
    LDCN
    CXG   FILEOPS, FileOps::OPEN

    ; IF File.IS_OPEN THEN
    LDL   File + FileInformation::IS_OPEN
    FJPL  EndIsOpen

    ; UNITREAD(15, Entries, 0, 378, File.HEADER.FIRST_BLOCK, 0)
    LDCI  15
    LLA   Entries
    LDCI  0
    LDCI  378
    LDL   File + FileInformation::HEADER
    LDCI  0
    CXG   KERNEL, Kernel::UNITREAD

    ; Close(File, NORMAL)
    LLA   File
    LDCI  Closing::NORMAL
    CXG   FILEOPS, FileOps::CLOSE

    ; Count := 1
    LDCI  1
    STL   Count

    WhileEntries:
    ; WHILE Entries[Count - 1] <> '' DO
    LLA   Entries
    LDL   Count
    DECI
    IXA   .sizeof(MenuEntry)
    LCO   RunMenuText
    EQSTR 1, 0
    FJP   ThenEntries
    UJPL  EndEntries

    ThenEntries:
    ; Count := Count + 1
    LDL   Count
    INCI
    STL   Count
    UJPL  WhileEntries

    EndEntries:
    ; Entries[Count - 1].DESCRIPTION := 'PASCAL'
    LLA   Entries
    LDL   Count
    DECI
    IXA   .sizeof(MenuEntry)
    INC   MenuEntry::DESCRIPTION
    LCO   PascalText
    ASTR  1, 25

    ; ShowMenu
    CLP   GetCommand::SHOW_MENU

    ; Temp := 0
    ; Concatenate(Temp, '#15:', 4)
    ; Concatenate(Temp, Entries[Choice - 1], 19)
    ; Name := Temp
    LLA   Name
    LDCI  0
    STL   Temp
    LLA   Temp
    LCO   Text15
    LDCI  Register::REC
    LPR
    LDCI  4
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp
    LLA   Entries
    LDL   Choice
    DECI
    IXA   .sizeof(MenuEntry)
    LDCN
    LDCI  19
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp
    ASTR  0, 80

    ; IF Choice <> Count THEN
    LDL   Choice
    LDL   Count
    EFJ   ThenIsOpen
    UJPL  EndIsOpen

    ThenIsOpen:
    ; IF LoadProgram(Name, FALSE, Message) THEN
    LDCI  0
    LLA   Name
    LDCN
    LDCI  0
    LDA   1, RunCommandsFrame::Message
    CIP   1, GetCommand::LOAD_PROGRAM
    FJPL  ElseLoadProgram

    ; ClearScreen
    CXG   SCREENOP, ScreenOps::CLEAR_SCREEN

    ; Leave(RUN)
    LDCI  State::RUN
    CIP   1, GetCommand::LEAVE
    UJPL  EndIsOpen

    ElseLoadProgram:
    ; WriteString(Files.1, Message, 0)
    LDE   KERNEL, KernelData::Files + 1
    LDA   1, RunCommandsFrame::Message
    LDCN
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING

    ; WriteLine(Files.1)
    LDE   KERNEL, KernelData::Files + 1
    CXG   PASCALIO, PascalIo::WRITE_LINE

    ; IF AskToContinue(TRUE) THEN GOTO NoMenu
    LDCI  0
    LDCI  1
    CXG   KERNEL, Kernel::ASK_TO_CONTINUE
    FJPL  EndIsOpen
    UJPL  NoMenu

    EndIsOpen:
    ; UNTIL Choice = Count
    LDL   Choice
    LDL   Count
    EQUI
    FJPL  RepeatChoice

    NoMenu:
    ; HasMenu := FALSE
    LDCI  0
    SRO   KernelData::HasMenu

    Exit:
    RPU   535
.endproc

    .byte $00, $18             ; not used

;; Takes the user's commands until one of them needs a program to run, and gives the kernel the next state.
.proc RunCommands
    ; FUNCTION RunCommands(LastState: State): State
    .using RunCommandsFrame

    ProcedureHeader Exit, 115

    ; SystemLibrary := '*SYSTEM.LIBRARY'
    LLA   SystemLibrary
    LCO   SystemLibraryText
    ASTR  1, 19

    ; ResetConsole
    CLP   GetCommand::RESET_CONSOLE

    ; IF LastState IN [BOOTED, REINITIALIZE] THEN
    LDL   LastState
    LDCI  3
    LDCI  1
    INN
    FJPL  EndLastState

    ; IF LoadProgram('*SYSTEM.STARTUP', FALSE, Message) THEN
    LDCI  0
    LCO   SystemStartupText
    LDCI  Register::REC
    LPR
    LDCI  0
    LLA   Message
    CLP   GetCommand::LOAD_PROGRAM
    FJPL  EndLastState

    ; ClearScreen
    CXG   SCREENOP, ScreenOps::CLEAR_SCREEN

    ; Leave(RUN)
    LDCI  State::RUN
    CLP   GetCommand::LEAVE

    EndLastState:
    ; IF LastState IN [COMPILE, COMPILE_AND_RUN] THEN
    LDL   LastState
    LDCI  192
    LDCI  1
    INN
    FJPL  EndLastState2

    ; EndCompile
    CLP   GetCommand::END_COMPILE

    EndLastState2:
    ; IF LastState = LINK_AND_RUN THEN
    LDL   LastState
    LDCI  State::LINK_AND_RUN
    NFJ   ThenLastState
    UJPL  EndLastState3

    ThenLastState:
    ; RunWorkFile(FALSE)
    LDCI  0
    CLP   GetCommand::RUN_WORK_FILE

    EndLastState3:
    ; IF Shared^.MISCELLANEOUS.USER_KIND = QUIZ THEN
    LDO   KernelData::Shared
    INC   Syscom::MISCELLANEOUS
    LDCI  MiscellaneousFlagsBits::USER_KIND_WIDTH
    LDCI  MiscellaneousFlagsBits::USER_KIND_BIT
    LDP
    LDCI  UserKind::QUIZ
    NFJ   ThenUserKind
    UJPL  EndUserKind

    ThenUserKind:
    ; Leave(LEAVE)
    LDCI  State::LEAVE
    CLP   GetCommand::LEAVE

    EndUserKind:
    ; Temp := @Work
    LAO   KernelData::Work
    STL   Temp

    ; Temp^.ERROR_NUMBER := 0
    LDL   Temp
    INC   WorkState::ERROR_NUMBER
    LDCI  0
    STO

    ; Temp^.ERROR_BLOCK := 0
    LDL   Temp
    INC   WorkState::ERROR_BLOCK
    LDCI  0
    STO

    ; Temp^.ERROR_SYMBOL := 0
    LDL   Temp
    INC   WorkState::ERROR_SYMBOL
    LDCI  0
    STO

    ; IF CharacterBlock <> 0 THEN
    LDO   KernelData::CharacterBlock
    LDCI  0
    EFJ   ThenCharacterBlock
    UJPL  EndCharacterBlock

    ThenCharacterBlock:
    ; LoadCharacters(14, 2)
    LDCI  14
    LDCI  2
    CXG   KERNEL, Kernel::LOAD_CHARACTERS

    EndCharacterBlock:
    ; RESETIO
    CXGL  KERNEL, Kernel::RESETIO

    RepeatEver:
    ; IF HasChained THEN
    LDE   COMMANDI, CommandIoData::HasChained
    FJPL  EndHasChained

    ; Execute
    CLP   GetCommand::EXECUTE

    EndHasChained:
    ; IF HasMenu THEN
    LDO   KernelData::HasMenu
    FJPL  EndHasMenu

    ; RunMenu
    CLP   GetCommand::RUN_MENU

    EndHasMenu:
    ; IsPrompting := TRUE
    LDCI  1
    SRO   KernelData::IsPrompting

    ; Temp := 0
    ; Concatenate(Temp, 'Command: E(dit, R(un, F(ile, C(omp, L(ink, ', 43)
    ; Concatenate(Temp, 'X(ecute, A(ssem, D(ebug, H(alt, I(nitialize, ', 88)
    ; Concatenate(Temp, 'U(ser restart, M(onitor [IV.0 B3h]', 122)
    ; Command := Ask(Temp, -1, -1, 0, 0, [' ', 'A', 'C'..'F', 'H', 'I', 'L', 'M', 'R', 'U', 'X'], FALSE, ',')
    LDCI  0
    LDCI  0
    STL   Temp
    LLA   Temp
    LCO   CommandEDitRText
    LDCI  Register::REC
    LPR
    LDCI  43
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp
    LCO   XEcuteASsemText
    LDCI  Register::REC
    LPR
    LDCI  88
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp
    LCO   USerRestartMText
    LDCI  Register::REC
    LPR
    LDCI  122
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Temp
    LDCN
    LDCI  1
    NGI
    LDCI  1
    NGI
    LDCI  0
    LDCI  0
    LDC   RunCommandsSet, 6
    LDCI  6
    ADJ   16
    LDCI  0
    LDCI  ','
    CXG   SCREENOP, ScreenOps::ASK
    STL   Command

    ; IsPrompting := FALSE
    LDCI  0
    SRO   KernelData::IsPrompting

    ; ClearScreen
    CXG   SCREENOP, ScreenOps::CLEAR_SCREEN
    LDL   Command
    UJPL  SelectCommand

    CaseE:
    ; WriteLine(Files.1)
    LDE   KERNEL, KernelData::Files + 1
    CXG   PASCALIO, PascalIo::WRITE_LINE

    ; IF FindProgram(EDITOR) THEN
    LDCI  0
    LDCI  SystemFile::EDITOR
    CLP   GetCommand::FIND_PROGRAM
    FJPL  EndFindProgram

    ; Leave(RUN)
    LDCI  State::RUN
    CLP   GetCommand::LEAVE

    EndFindProgram:
    UJPL  EndSelectCommand

    CaseF:
    ; WriteLine(Files.1)
    LDE   KERNEL, KernelData::Files + 1
    CXG   PASCALIO, PascalIo::WRITE_LINE

    ; IF FindProgram(FILER) THEN
    LDCI  0
    LDCI  SystemFile::FILER
    CLP   GetCommand::FIND_PROGRAM
    FJPL  EndFindProgram2

    ; Leave(RUN)
    LDCI  State::RUN
    CLP   GetCommand::LEAVE

    EndFindProgram2:
    UJPL  EndSelectCommand

    CaseL:
    ; WriteString(Files.1, 'Linking...', 0)
    LDE   KERNEL, KernelData::Files + 1
    LCO   LinkingText2
    LDCI  Register::REC
    LPR
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING

    ; WriteLine(Files.1)
    LDE   KERNEL, KernelData::Files + 1
    CXG   PASCALIO, PascalIo::WRITE_LINE

    ; IF FindProgram(LINKER) THEN
    LDCI  0
    LDCI  SystemFile::LINKER
    CLP   GetCommand::FIND_PROGRAM
    FJPL  EndFindProgram3

    ; Leave(RUN)
    LDCI  State::RUN
    CLP   GetCommand::LEAVE

    EndFindProgram3:
    UJPL  EndSelectCommand

    CaseX:
    ; Execute
    CLP   GetCommand::EXECUTE
    UJPL  EndSelectCommand

    CaseC:
    ; Compile(COMPILE)
    LDCI  State::COMPILE
    CLP   GetCommand::COMPILE
    UJPL  EndSelectCommand

    CaseA:
    ; Compile(LINK_AND_RUN)
    LDCI  State::LINK_AND_RUN
    CLP   GetCommand::COMPILE
    UJPL  EndSelectCommand

    CaseU:
    ; IF (LastState = NO_PROGRAM) OR (SystemVector^.RECS[ProgramSegment - 1] = NIL) THEN
    LDL   LastState
    LDCI  State::NO_PROGRAM
    EQUI
    LDO   KernelData::SystemVector
    INC   Evect::RECS
    LDO   KernelData::ProgramSegment
    DECI
    IXA   1
    IND   0
    LDCN
    EQUI
    LOR
    FJPL  ElseLastState

    ; WriteCharacter(Files.1, RETURN, 0)
    LDE   KERNEL, KernelData::Files + 1
    LDCI  Character::RETURN
    LDCI  0
    CXG   EXTRAIO, ExtraIo::WRITE_CHARACTER

    ; WriteString(Files.1, 'U not allowed', 0)
    LDE   KERNEL, KernelData::Files + 1
    LCO   UNotAllowedText
    LDCI  Register::REC
    LPR
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING
    UJPL  EndLastState4

    ElseLastState:
    ; WriteString(Files.1, 'Restarting...', 0)
    LDE   KERNEL, KernelData::Files + 1
    LCO   RestartingText
    LDCI  Register::REC
    LPR
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING

    ; WriteLine(Files.1)
    LDE   KERNEL, KernelData::Files + 1
    CXG   PASCALIO, PascalIo::WRITE_LINE

    ; Leave(RUN)
    LDCI  State::RUN
    CLP   GetCommand::LEAVE

    EndLastState4:
    UJPL  EndSelectCommand

    CaseD:
    ; Leave(DEBUG)
    LDCI  State::DEBUG
    CLP   GetCommand::LEAVE
    UJPL  EndSelectCommand

    CaseR:
    ; RunWorkFile(TRUE)
    LDCI  1
    CLP   GetCommand::RUN_WORK_FILE
    UJPL  EndSelectCommand

    CaseI:
    ; Leave(REINITIALIZE)
    LDCI  State::REINITIALIZE
    CLP   GetCommand::LEAVE
    UJPL  EndSelectCommand

    CaseH:
    ; Signature := 'NOGO'
    LAO   KernelData::Signature
    LCO   NogoText
    MOV   1, 2

    ; LEAVE
    CXGL  KERNEL, Kernel::LEAVE
    UJPL  EndSelectCommand

    CaseM:
    ; Monitor
    CLP   GetCommand::MONITOR
    UJPL  EndSelectCommand

    CaseOther:
    UJPL  EndSelectCommand

    SelectCommand:
    ; CASE Command OF
    XJP   RunCommandsCases

    EndSelectCommand:
    ; ResetConsole
    CLP   GetCommand::RESET_CONSOLE

    ; UNTIL FALSE
    LDCI  0
    FJPL  RepeatEver

    Exit:
    RPU   116
.endproc

    .byte $00                  ; not used

;; The constants of <GetCommandCode>: first where the reals that need converting are, and how many.
ConstantPool:
    .dbyt 1, 0

;; A set of <ToCapitals>.
ToCapitalsSet:
    .dbyt $0000, $0000, $0000, $0000, $0000, $0000, $FFFE, $07FF

;; A text of <FreeProgram>.
RealopsText:
    String "REALOPS"

;; A text of <ReadLibraries>.
TextText:
    String ".TEXT"

;; A text of <ReadLibraries>.
TextText2:
    String ".TEXT"

;; A text of <ReadLibraries>.
LibraryFileNotTextText:
    String "Library File not Text"

;; A text of <ReadLibraries>.
LibraryFileTooBigText:
    String "Library file too big", $67

;; A text of <ReadDictionary>.
ReadDictionaryText:
    String ""

;; A text of <ReadDictionary>.
CodeText:
    String ".CODE"

;; A text of <ReadDictionary>.
CodeText2:
    String ".code"

;; A text of <ReadDictionary>.
CodeText3:
    String ".CODE"

;; A text of <ReadDictionary>.
CodeText4:
    String ".CODE"

;; A text of <ReadDictionary>.
NotCodeText:
    String " not code"

;; A text of <ReadDictionary>.
BadFileText:
    String "Bad file: ", $20

;; A text of <ReadDictionary>.
BadFileNameText:
    String "Bad file name"

;; A text of <ReadDictionary>.
NoFileText:
    String "No file ", $20

;; Characters of <AddReferences>.
AddReferencesText:
    .byte "***     "

;; Characters of <AddReferences>.
RealopsText2:
    .byte "REALOPS "

;; A text of <BuildUnit>.
CanTAllocateGlobalText:
    String "Can't allocate global data", $61

;; A text of <BuildUnit>.
BuildUnitText:
    String " "

;; A text of <BuildUnit>.
UnitText:
    String "Unit "

;; A text of <BuildUnit>.
NotFoundText:
    String " not found", $64

;; A text of <LoadProgram>.
LoadProgramText:
    String ""

;; A text of <LoadProgram>.
LoadProgramText2:
    String ""

;; A text of <LoadProgram>.
NoProgramInText:
    String "No program in ", $20

;; A text of <LoadProgram>.
LinkingText:
    String "Linking...", $2E

;; A text of <LoadProgram>.
LoadProgramText3:
    String ""

;; A text of <LoadProgram>.
MustLInkText:
    String "Must L(ink", $6B

;; Characters of <LoadProgram>.
RealopsText3:
    .byte "REALOPS "

;; A text of <LoadProgram>.
RealopsText4:
    String "REALOPS"

;; A text of <LoadProgram>.
RealopsText5:
    String "REALOPS"

;; A set of <LoadProgram>.
LoadProgramSet:
    .dbyt $E000, $7FFF

;; A text of <LoadProgram>.
NoRoomForSegmentText:
    String "No room for segment"

;; A text of <LoadProgram>.
WarningNoText:
    String "Warning: No ", $20

;; A text of <FindProgram>.
FindProgramText:
    String ""

;; A text of <FindProgram>.
FindProgramText2:
    String ":"

;; A text of <FindProgram>.
CanTFindText:
    String "Can't find "

;; A text of <Compile>.
AssemblingText:
    String "Assembling..."

;; A text of <Compile>.
CompilingText:
    String "Compiling...", $2E

;; A text of <Compile>.
CompileText:
    String ":"

;; A text of <Compile>.
AssembleText:
    String "Assemble? ", $20

;; A text of <Compile>.
CompileText2:
    String "Compile? "

;; A text of <Compile>.
CompileText3:
    String ""

;; A text of <Compile>.
TextText3:
    String ".TEXT"

;; A text of <Compile>.
CanTFindText2:
    String "Can't find "

;; A text of <Compile>.
CompileText4:
    String ":"

;; A text of <Compile>.
SystemSwapdiskText:
    String "SYSTEM.SWAPDISK"

;; A text of <Compile>.
SystemWrkCodeText:
    String "*SYSTEM.WRK.CODE[*]"

;; A text of <Compile>.
ToWhatCodefileText:
    String "To what codefile? ", $20

;; A text of <Compile>.
CompileText5:
    String ""

;; A text of <Compile>.
CompileText6:
    String "$"

;; A text of <Compile>.
CompileText7:
    String "$"

;; A text of <Compile>.
CodeText5:
    String ".CODE[*]", $5D

;; A text of <Compile>.
CanTOpenText:
    String "Can't open "

;; A text of <EndCompile>.
SystemWrkCodeText2:
    String "SYSTEM.WRK.CODE"

;; A text of <EndCompile>.
SystemWrkCodeText3:
    String "SYSTEM.WRK.CODE"

;; A text of <EndCompile>.
CodeText6:
    String ".CODE"

;; A text of <ExecuteTape>.
NoRoomText2:
    String "No room"

;; A text of <Execute>.
WhatFileText:
    String "What file? "

;; A text of <Execute>.
RedirectionErrorText:
    String "redirection error"

;; A text of <Execute>.
TapeText:
    String "TAPE:"

;; A text of <Execute>.
ExecuteText:
    String ""

;; A text of <Execute>.
XcassText:
    String "XCASS"

;; A text of <Execute>.
Text13:
    String "#13:", $3A

;; A text of <Execute>.
CodeText7:
    String ".CODE"

;; A text of <RunWorkFile>.
RunWorkFileText:
    String ":"

;; A text of <RunWorkFile>.
RunningText:
    String "Running...", $2E

;; A text of <Monitor>.
MonitorBEginEText:
    String "Monitor: B(egin, E(nd, A(bort, S(uspend, R(esume "

;; A set of <Monitor>.
MonitorSet:
    .dbyt $0000, $0000, $0000, $0000, $0026, $000C

;; A text of <Monitor>.
NoMonitorOpenText:
    String "no monitor open"

;; A set of <Monitor>.
MonitorSet2:
    .dbyt $0000, $0000, $0000, $0000, $0000, $000C

;; A text of <ResetConsole>.
PiPiPoText:
    .byte 13, "pi=", $22, $22, " pi= po="

;; A text of <ShowMenu>.
PressText:
    String "  Press"

;; A text of <ShowMenu>.
ForText:
    String "  For ", $20

;; A text of <RunMenu>.
Text15XdiskMenu:
    String "#15:XDISK.MENU", $55

;; A text of <RunMenu>.
RunMenuText:
    String ""

;; A text of <RunMenu>.
PascalText:
    String "PASCAL", $4C

;; A text of <RunMenu>.
Text15:
    String "#15:", $3A

;; A text of <RunCommands>.
SystemLibraryText:
    String "*SYSTEM.LIBRARY"

;; A text of <RunCommands>.
SystemStartupText:
    String "*SYSTEM.STARTUP"

;; A text of <RunCommands>.
CommandEDitRText:
    String "Command: E(dit, R(un, F(ile, C(omp, L(ink, "

;; A text of <RunCommands>.
XEcuteASsemText:
    String "X(ecute, A(ssem, D(ebug, H(alt, I(nitialize, "

;; A text of <RunCommands>.
USerRestartMText:
    String "U(ser restart, M(onitor [IV.0 B3h]", $5D

;; A set of <RunCommands>.
RunCommandsSet:
    .dbyt $0000, $0000, $0001, $0000, $337A, $0124

;; A text of <RunCommands>.
LinkingText2:
    String "Linking...", $2E

;; A text of <RunCommands>.
UNotAllowedText:
    String "U not allowed"

;; A text of <RunCommands>.
RestartingText:
    String "Restarting..."

;; Characters of <RunCommands>.
NogoText:
    .byte "NOGO"

;; The parts of a CASE of <RunCommands>, from the first value to the last one.
RunCommandsCases:
    .dbyt 32, 88
    CaseEntry RunCommands::CaseOther, RunCommands::EndSelectCommand ; 32
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 33
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 34
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 35
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 36
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 37
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 38
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 39
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 40
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 41
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 42
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 43
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 44
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 45
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 46
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 47
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 48
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 49
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 50
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 51
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 52
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 53
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 54
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 55
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 56
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 57
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 58
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 59
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 60
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 61
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 62
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 63
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 64
    CaseEntry RunCommands::CaseA, RunCommands::EndSelectCommand ; 65
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 66
    CaseEntry RunCommands::CaseC, RunCommands::EndSelectCommand ; 67
    CaseEntry RunCommands::CaseD, RunCommands::EndSelectCommand ; 68
    CaseEntry RunCommands::CaseE, RunCommands::EndSelectCommand ; 69
    CaseEntry RunCommands::CaseF, RunCommands::EndSelectCommand ; 70
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 71
    CaseEntry RunCommands::CaseH, RunCommands::EndSelectCommand ; 72
    CaseEntry RunCommands::CaseI, RunCommands::EndSelectCommand ; 73
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 74
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 75
    CaseEntry RunCommands::CaseL, RunCommands::EndSelectCommand ; 76
    CaseEntry RunCommands::CaseM, RunCommands::EndSelectCommand ; 77
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 78
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 79
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 80
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 81
    CaseEntry RunCommands::CaseR, RunCommands::EndSelectCommand ; 82
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 83
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 84
    CaseEntry RunCommands::CaseU, RunCommands::EndSelectCommand ; 85
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 86
    CaseEntry RunCommands::EndSelectCommand, RunCommands::EndSelectCommand ; 87
    CaseEntry RunCommands::CaseX, RunCommands::EndSelectCommand ; 88

;; The procedure dictionary of <GetCommandCode>: where each procedure's data size is, in words, the last procedure
;; first.
ProcedureDictionary:
    .dbyt (ShowMenu + 2 - SegmentStart) / 2  ; 28
    .dbyt (RunMenu + 2 - SegmentStart) / 2   ; 27
    .dbyt (ResetConsole + 2 - SegmentStart) / 2 ; 26
    .dbyt (Monitor + 2 - SegmentStart) / 2   ; 25
    .dbyt (ExecuteTape + 2 - SegmentStart) / 2 ; 24
    .dbyt (Execute + 2 - SegmentStart) / 2   ; 23
    .dbyt (EndCompile + 2 - SegmentStart) / 2 ; 22
    .dbyt (Compile + 2 - SegmentStart) / 2   ; 21
    .dbyt (ChainUnits + 2 - SegmentStart) / 2 ; 20
    .dbyt (AddReferences + 2 - SegmentStart) / 2 ; 19
    .dbyt (AddSegment + 2 - SegmentStart) / 2 ; 18
    .dbyt (BuildUnit + 2 - SegmentStart) / 2 ; 17
    .dbyt (IsNotBuffered + 2 - SegmentStart) / 2 ; 16
    .dbyt (GetSegment + 2 - SegmentStart) / 2 ; 15
    .dbyt (SwapBytes + 2 - SegmentStart) / 2 ; 14
    .dbyt (SwapDictionary + 2 - SegmentStart) / 2 ; 13
    .dbyt (ReadDictionary + 2 - SegmentStart) / 2 ; 12
    .dbyt (ReadLibraries + 2 - SegmentStart) / 2 ; 11
    .dbyt (ClearBuffers + 2 - SegmentStart) / 2 ; 10
    .dbyt (CleanPool + 2 - SegmentStart) / 2 ; 9
    .dbyt (FreeProgram + 2 - SegmentStart) / 2 ; 8
    .dbyt (Fail + 2 - SegmentStart) / 2      ; 7
    .dbyt (LoadProgram + 2 - SegmentStart) / 2 ; 6
    .dbyt (ToCapitals + 2 - SegmentStart) / 2 ; 5
    .dbyt (Leave + 2 - SegmentStart) / 2     ; 4
    .dbyt (FindProgram + 2 - SegmentStart) / 2 ; 3
    .dbyt (RunWorkFile + 2 - SegmentStart) / 2 ; 2
    .dbyt (RunCommands + 2 - SegmentStart) / 2 ; 1

;; How many entries <ProcedureDictionary> has.
ProcedureCount:
    .dbyt 28

;; Where <GetCommandCode> ends, without the list of the segments that it uses.
SegmentEnd:

.endscope
