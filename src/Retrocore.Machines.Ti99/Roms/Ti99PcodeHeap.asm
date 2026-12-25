; retrocore: style=strict

; The operating system of the P-Code card, continued from Ti99PcodeSystem.asm: the heap.

;; HEAPOPS: NEW, MARK and RELEASE.
.scope HeapOpsCode

.using HeapOpsSegments

;; Where <HeapOpsCode> starts.
SegmentStart:
    SegmentHeader "HEAPOPS ", SegmentStart, 0, 0

;; MARK: puts a mark on the heap. <Release> gives back what was taken after it.
.proc Mark
    ; PROCEDURE Mark(Pointer: ^^HeapMark)
    Pointer = 4  ; ^^HeapMark: gets the mark
    Unused = 1   ; WORD: not used
    Unused2 = 2  ; WORD: not used
    New = 3      ; ^HeapMark: the mark

    ProcedureHeader Exit, 3

    ; IF Shared^.DIRECTORY <> NIL THEN
    LDE   KERNEL, KernelData::Shared
    IND   Syscom::DIRECTORY
    LDCN
    EFJ   ThenDirectory
    UJPL  EndDirectory

    ThenDirectory:
    ; Dispose(Shared^.DIRECTORY, 1014)
    LDE   KERNEL, KernelData::Shared
    INC   Syscom::DIRECTORY
    LDCI  1014
    CXG   EXTRAHEA, ExtraHeap::DISPOSE

    EndDirectory:
    ; WAIT(Heap)
    LAE   KERNEL, KernelData::Heap
    WAIT

    ; Pointer^ := Above(Heap.MARK^.LAST, 2)
    LDL   Pointer
    LDCI  0
    LDE   KERNEL, KernelData::Heap + HeapState::MARK
    INC   HeapMark::LAST
    LDCI  2
    CXG   KERNEL, Kernel::ABOVE
    STO

    ; Heap.TOP := Above(Pointer, 4 + 2)
    LDCI  0
    LDL   Pointer
    LDCI  4
    LDCI  2
    ADI
    CXG   KERNEL, Kernel::ABOVE
    STE   KERNEL, KernelData::Heap + HeapState::TOP

    ; IF IsNotBelow(Heap.TOP, PoolBase) THEN
    LDCI  0
    LAE   KERNEL, KernelData::Heap + HeapState::TOP
    LAE   KERNEL, KernelData::PoolBase
    CXG   KERNEL, Kernel::IS_NOT_BELOW
    FJPL  EndIsNotBelow

    ; ExecError(NIL, 0, HEAP_FAULT)
    LDCN
    LDCI  0
    LDCI  ExecutionError::HEAP_FAULT
    CXG   KERNEL, Kernel::EXEC_ERROR

    ; IF NoRoom THEN
    LDE   KERNEL, KernelData::NoRoom
    FJPL  EndIsNotBelow

    ; ExecError(NIL, 0, STACK_OVERFLOW)
    LDCN
    LDCI  0
    LDCI  ExecutionError::STACK_OVERFLOW
    CXG   KERNEL, Kernel::EXEC_ERROR

    EndIsNotBelow:
    ; Pointer^^.PREVIOUS := Heap.MARK
    LDL   Pointer
    IND   0
    INC   HeapMark::PREVIOUS
    LAE   KERNEL, KernelData::Heap + HeapState::MARK
    MOV   0, 1

    ; Heap.MARK := Pointer^
    LAE   KERNEL, KernelData::Heap + HeapState::MARK
    LDL   Pointer
    MOV   0, 1

    ; New := Heap.MARK
    LDE   KERNEL, KernelData::Heap + HeapState::MARK
    STL   New

    ; New^.NEXT := Above(Heap.MARK, 4)
    LDL   New
    LDCI  0
    LAE   KERNEL, KernelData::Heap + HeapState::MARK
    LDCI  4
    CXG   KERNEL, Kernel::ABOVE
    STO

    ; New^.NEXT^.NEXT := NIL
    LDL   New
    IND   HeapMark::NEXT
    LDCN
    STO

    ; New^.LAST := New^.NEXT
    LDL   New
    INC   HeapMark::LAST
    LDL   New
    MOV   0, 1

    ; New^.WORDS := 0
    LDL   New
    INC   HeapMark::WORDS
    LDCI  0
    STO

    ; SIGNAL(Heap)
    LAE   KERNEL, KernelData::Heap
    SIGNAL

    Exit:
    RPU   4
.endproc

    .byte $00, $01             ; not used

;; RELEASE: gives back what was taken since a mark.
.proc Release
    ; PROCEDURE Release(Pointer: ^^HeapMark)
    Pointer = 3  ; ^^HeapMark: the mark. It gets NIL, if there is such a mark
    Next = 1     ; ^HeapMark: a mark
    Unused = 2   ; WORD: not used

    ProcedureHeader Exit, 2

    ; IF Shared^.DIRECTORY <> NIL THEN
    LDE   KERNEL, KernelData::Shared
    IND   Syscom::DIRECTORY
    LDCN
    EFJ   ThenDirectory
    UJPL  EndDirectory

    ThenDirectory:
    ; Dispose(Shared^.DIRECTORY, 1014)
    LDE   KERNEL, KernelData::Shared
    INC   Syscom::DIRECTORY
    LDCI  1014
    CXG   EXTRAHEA, ExtraHeap::DISPOSE

    EndDirectory:
    ; WAIT(Heap)
    LAE   KERNEL, KernelData::Heap
    WAIT

    ; Next := Heap.MARK
    LLA   Next
    LAE   KERNEL, KernelData::Heap + HeapState::MARK
    MOV   0, 1

    WhilePointer:
    ; WHILE (Pointer^ <> Next) AND (Next <> NIL) DO
    LDL   Pointer
    LLA   Next
    EQBYT 0, 0, 2
    BNOT
    LDL   Next
    LDCN
    NEQI
    LAND
    FJPL  EndPointer

    ; Next := Next^.PREVIOUS
    LLA   Next
    LDL   Next
    INC   HeapMark::PREVIOUS
    MOV   0, 1
    UJPL  WhilePointer

    EndPointer:
    ; IF Next = NIL THEN
    LDL   Next
    LDCN
    NFJ   ThenNext
    UJPL  ElseNext

    ThenNext:
    ; ExecError(NIL, 0, BAD_HEAP_USE)
    LDCN
    LDCI  0
    LDCI  ExecutionError::BAD_HEAP_USE
    CXG   KERNEL, Kernel::EXEC_ERROR
    UJPL  EndNext

    ElseNext:
    ; Heap.MARK := Pointer^^.PREVIOUS
    LAE   KERNEL, KernelData::Heap + HeapState::MARK
    LDL   Pointer
    IND   0
    INC   HeapMark::PREVIOUS
    MOV   0, 1

    ; Unused := 0
    LDCI  0
    STL   Unused

    ; IF PermanentPlaces <> NIL THEN
    LDE   KERNEL, KernelData::PermanentPlaces
    LDCN
    EFJ   ThenPermanentPlaces
    UJPL  EndPermanentPlaces

    ThenPermanentPlaces:
    ; Keep(Pointer)
    LDL   Pointer
    CXG   PERMHEAP, PermHeap::KEEP

    EndPermanentPlaces:
    ; Heap.TOP := Above(Heap.MARK^.LAST, 2)
    LDCI  0
    LDE   KERNEL, KernelData::Heap + HeapState::MARK
    INC   HeapMark::LAST
    LDCI  2
    CXG   KERNEL, Kernel::ABOVE
    STE   KERNEL, KernelData::Heap + HeapState::TOP

    ; Pointer^ := NIL
    LDL   Pointer
    LDCN
    STO

    EndNext:
    ; SIGNAL(Heap)
    LAE   KERNEL, KernelData::Heap
    SIGNAL

    Exit:
    RPU   3
.endproc

;; Takes words from the heap, from the first free place that is large enough.
.proc Allocate
    ; PROCEDURE Allocate(Pointer: ^^HeapMark; Words: INTEGER)
    Pointer = 8    ; ^^HeapMark: gets their address
    Words = 7      ; INTEGER: how many
    Before = 1     ; ^HeapMark: the free place before it
    Rest = 2       ; ^HeapMark: what stays free
    RestWords = 3  ; INTEGER: its words
    IsFound = 4    ; BOOLEAN: a place was found
    IsLast = 5     ; BOOLEAN: it is the last one, which goes up to the pool
    IsFull = 6     ; BOOLEAN: it goes into the pool

    ProcedureHeader Exit, 6

    ; IF Words <= 0 THEN
    LDL   Words
    LDCI  0
    LEQI
    FJPL  EndWords

    ; ExecError(NIL, 0, BAD_HEAP_USE)
    LDCN
    LDCI  0
    LDCI  ExecutionError::BAD_HEAP_USE
    CXG   KERNEL, Kernel::EXEC_ERROR

    EndWords:
    ; IsFound := FALSE
    LDCI  0
    STL   IsFound

    ; Before := Heap.MARK
    LLA   Before
    LAE   KERNEL, KernelData::Heap + HeapState::MARK
    MOV   0, 1

    ; Pointer^ := Heap.MARK^.NEXT
    LDL   Pointer
    LDE   KERNEL, KernelData::Heap + HeapState::MARK
    MOV   0, 1

    WhilePointer:
    ; WHILE Pointer^ <> NIL DO
    LDL   Pointer
    IND   0
    LDCN
    NEQI
    FJPL  Exit

    ; IsLast := Pointer^^.NEXT = NIL
    LDL   Pointer
    IND   0
    IND   HeapMark::NEXT
    LDCN
    EQUI
    STL   IsLast

    ; IF IsLast THEN
    LDL   IsLast
    FJPL  ElseIsLast

    ; Heap.TOP := @Pointer^^.NEXT[Words + 2]
    LAE   KERNEL, KernelData::Heap + HeapState::TOP
    LDL   Pointer
    IND   0
    LDL   Words
    LDCI  2
    ADI
    IXA   1
    STO

    ; IsFull := Heap.TOP >= PoolBase
    LLA   IsFull
    LDE   KERNEL, KernelData::Heap + HeapState::TOP
    LDE   KERNEL, KernelData::PoolBase
    GEUSW
    STO

    ; IF IsFull THEN
    LDL   IsFull
    FJPL  EndIsFull

    ; ExecError(NIL, 0, HEAP_FAULT)
    LDCN
    LDCI  0
    LDCI  ExecutionError::HEAP_FAULT
    CXG   KERNEL, Kernel::EXEC_ERROR

    ; IF NoRoom THEN
    LDE   KERNEL, KernelData::NoRoom
    FJPL  EndIsFull

    ; ExecError(NIL, 0, STACK_OVERFLOW)
    LDCN
    LDCI  0
    LDCI  ExecutionError::STACK_OVERFLOW
    CXG   KERNEL, Kernel::EXEC_ERROR

    EndIsFull:
    ; IsFound := TRUE
    LDCI  1
    STL   IsFound
    UJPL  EndIsLast

    ElseIsLast:
    ; IsFound := Pointer^^.WORDS >= Words
    LDL   Pointer
    IND   0
    IND   HeapMark::WORDS
    LDL   Words
    GEQI
    STL   IsFound

    EndIsLast:
    ; IF IsFound THEN
    LDL   IsFound
    FJPL  EndIsFound

    ; RestWords := Pointer^^.WORDS - Words
    LDL   Pointer
    IND   0
    IND   HeapMark::WORDS
    LDL   Words
    SBI
    STL   RestWords

    ; IF IsLast OR (RestWords > 1) THEN
    LDL   IsLast
    LDL   RestWords
    LDCI  1
    LEQI
    BNOT
    LOR
    FJPL  ElseIsLast2

    ; Rest := @Pointer^^.NEXT[Words]
    LLA   Rest
    LDL   Pointer
    IND   0
    LDL   Words
    IXA   1
    STO

    ; Rest^.WORDS := RestWords
    LDL   Rest
    INC   HeapMark::WORDS
    LDL   RestWords
    STO

    ; Rest^.NEXT := Pointer^^.NEXT
    LDL   Rest
    LDL   Pointer
    IND   0
    MOV   0, 1

    ; Before^.NEXT := Rest
    LDL   Before
    LLA   Rest
    MOV   0, 1

    ; IF IsLast THEN
    LDL   IsLast
    FJPL  EndIsLast2

    ; Heap.MARK^.LAST := Rest
    LDE   KERNEL, KernelData::Heap + HeapState::MARK
    INC   HeapMark::LAST
    LLA   Rest
    MOV   0, 1

    EndIsLast2:
    UJPL  EndIsLast3

    ElseIsLast2:
    ; Before^.NEXT := Pointer^^.NEXT
    LDL   Before
    LDL   Pointer
    IND   0
    MOV   0, 1

    EndIsLast3:
    ; EXIT
    UJPL  Exit

    EndIsFound:
    ; Before := Pointer^
    LLA   Before
    LDL   Pointer
    MOV   0, 1

    ; Pointer^ := Pointer^^.NEXT
    LDL   Pointer
    LDL   Pointer
    IND   0
    MOV   0, 1
    UJPL  WhilePointer

    Exit:
    RPU   8
.endproc

    .byte $00                  ; not used

;; NEW: takes words from the heap.
.proc New
    ; PROCEDURE New(Pointer: ^^HeapMark; Words: INTEGER)
    Pointer = 2  ; ^^HeapMark: gets their address
    Words = 1    ; INTEGER: how many

    ProcedureHeader Exit, 0

    ; IF Shared^.DIRECTORY <> NIL THEN
    LDE   KERNEL, KernelData::Shared
    IND   Syscom::DIRECTORY
    LDCN
    EFJ   ThenDirectory
    UJPL  EndDirectory

    ThenDirectory:
    ; Dispose(Shared^.DIRECTORY, 1014)
    LDE   KERNEL, KernelData::Shared
    INC   Syscom::DIRECTORY
    LDCI  1014
    CXG   EXTRAHEA, ExtraHeap::DISPOSE

    EndDirectory:
    ; WAIT(Heap)
    LAE   KERNEL, KernelData::Heap
    WAIT

    ; Allocate(Pointer, Words)
    LDL   Pointer
    LDL   Words
    CGP   HeapOps::ALLOCATE

    ; SIGNAL(Heap)
    LAE   KERNEL, KernelData::Heap
    SIGNAL

    Exit:
    RPU   2
.endproc

    .byte $00, $01             ; not used

;; The unit's initialization, which is empty.
.proc Main
    ; PROCEDURE Main

    ProcedureHeader Exit, 0

    Exit:
    RPU   0
.endproc

;; The constants of <HeapOpsCode>: first where the reals that need converting are, and how many.
ConstantPool:
    .dbyt 1, 0

;; The procedure dictionary of <HeapOpsCode>: where each procedure's data size is, in words, the last procedure first.
ProcedureDictionary:
    .dbyt (Allocate + 2 - SegmentStart) / 2  ; 5
    .dbyt (New + 2 - SegmentStart) / 2       ; 4
    .dbyt (Release + 2 - SegmentStart) / 2   ; 3
    .dbyt (Mark + 2 - SegmentStart) / 2      ; 2
    .dbyt (Main + 2 - SegmentStart) / 2      ; 1

;; How many entries <ProcedureDictionary> has.
ProcedureCount:
    .dbyt 5

;; Where <HeapOpsCode> ends, without the list of the segments that it uses.
SegmentEnd:

;; The segments that <HeapOpsCode> uses, by their numbers.
SegmentReferences:
    SegmentReference "PERMHEAP", 4, 0
    SegmentReference "EXTRAHEA", 3, 0
    SegmentReference "        ", 0, 0

.endscope

;; EXTRAHEA: DISPOSE, and places on the heap whose size the program tells.
.scope ExtraHeapCode

.using ExtraHeapSegments

;; Where <ExtraHeapCode> starts.
SegmentStart:
    SegmentHeader "EXTRAHEA", SegmentStart, 0, 0

;; MEMAVAIL: the largest free place, with what the stack has free.
.proc LargestRoom
    ; FUNCTION LargestRoom: INTEGER
    Result = 8     ; INTEGER: the words
    Low = 1        ; WORD: the stack's lowest address
    Stack = 2      ; WORD: its place now
    Free = 3       ; ^HeapMark: a free place on the heap
    StackRoom = 4  ; INTEGER: the words that the stack has free, less 40
    Largest = 5    ; INTEGER: the most words
    Words = 6      ; INTEGER: its words
    Mark = 7       ; ^HeapMark: the last mark

    ProcedureHeader Exit, 7

    ; Stack := REGISTER(STACK)
    LLA   Stack
    LDCI  Register::STACK
    LPR
    STO

    ; Low := REGISTER(STACK_LOW)
    LLA   Low
    LDCI  Register::STACK_LOW
    LPR
    STO

    ; StackRoom := WordsBetween(Stack, Low) - 40
    LDCI  0
    LLA   Stack
    LLA   Low
    CXG   KERNEL, Kernel::WORDS_BETWEEN
    LDCI  40
    SBI
    STL   StackRoom

    ; IF StackRoom < 0 THEN
    LDL   StackRoom
    LDCI  0
    GEQI
    FJP   ThenStackRoom
    UJPL  EndStackRoom

    ThenStackRoom:
    ; StackRoom := 0
    LDCI  0
    STL   StackRoom

    EndStackRoom:
    ; WAIT(Heap)
    LAE   KERNEL, KernelData::Heap
    WAIT

    ; Mark := Heap.MARK
    LDE   KERNEL, KernelData::Heap + HeapState::MARK
    STL   Mark

    ; Free := Mark^.NEXT
    LLA   Free
    LDL   Mark
    MOV   0, 1

    ; Largest := 0
    LDCI  0
    STL   Largest

    WhileFree:
    ; WHILE Free <> NIL DO
    LDL   Free
    LDCN
    EFJ   ThenFree
    UJPL  EndFree

    ThenFree:
    ; IF Free^.NEXT = NIL THEN
    LDL   Free
    IND   HeapMark::NEXT
    LDCN
    NFJ   ThenNext
    UJPL  ElseNext

    ThenNext:
    ; Words := WordsBetween(PoolBase, Heap.TOP)
    LDCI  0
    LAE   KERNEL, KernelData::PoolBase
    LAE   KERNEL, KernelData::Heap + HeapState::TOP
    CXG   KERNEL, Kernel::WORDS_BETWEEN
    STL   Words
    UJPL  EndNext

    ElseNext:
    ; Words := Free^.WORDS
    LDL   Free
    IND   HeapMark::WORDS
    STL   Words

    EndNext:
    ; IF Words > Largest THEN
    LDL   Words
    LDL   Largest
    LEQI
    FJP   ThenWords
    UJPL  EndWords

    ThenWords:
    ; Largest := Words
    LDL   Words
    STL   Largest

    EndWords:
    ; Free := Free^.NEXT
    LLA   Free
    LDL   Free
    MOV   0, 1
    UJPL  WhileFree

    EndFree:
    ; Result := (Largest - 4) + StackRoom
    LDL   Largest
    LDCI  4
    SBI
    LDL   StackRoom
    ADI
    STL   Result

    ; SIGNAL(Heap)
    LAE   KERNEL, KernelData::Heap
    SIGNAL

    Exit:
    RPU   7
.endproc

;; Takes the next name from a list with commas.
.proc NextName
    ; FUNCTION NextName(Name: ^4 WORDS; NamesPlace: WORD; Place: ^INTEGER): BOOLEAN
    Name = 53        ; ^4 WORDS: gets it, with blanks up to 8 characters
    NamesPlace = 52  ; WORD: the names
    NamesRec = 51    ; WORD: the names' segment
    Place = 50       ; ^INTEGER: the place there
    Result = 54      ; BOOLEAN: whether there was one
    Letter = 1       ; CHAR: the character
    IsDone = 2       ; BOOLEAN: the name after it starts here
    HasBlank = 3     ; BOOLEAN: there was a blank
    HasComma = 4     ; BOOLEAN: there was a comma
    Length = 5       ; INTEGER: the name's length
    Start = 6        ; INTEGER: the place at the start
    Last = 7         ; INTEGER: the length of the names
    IsGood = 8       ; BOOLEAN: the result
    Names = 9        ; STRING[80]: the names

    ProcedureHeader Exit, 49

    ; Names := the parameter
    LLA   Names
    LLA   NamesRec
    CSP   80

    ; Name^ := '        '
    LDL   Name
    LCO   NextNameText
    MOV   1, 4

    ; IsGood := TRUE
    LDCI  1
    STL   IsGood

    ; IsDone := FALSE
    LDCI  0
    STL   IsDone

    ; HasComma := FALSE
    LDCI  0
    STL   HasComma

    ; HasBlank := FALSE
    LDCI  0
    STL   HasBlank

    ; Start := Place^
    LDL   Place
    IND   0
    STL   Start

    ; Length := 0
    LDCI  0
    STL   Length

    ; Last := LENGTH(Names)
    LLA   Names
    LDCI  0
    LDB
    STL   Last

    WhilePlace:
    ; WHILE (Place^ <= Last) AND (NOT IsDone) DO
    LDL   Place
    IND   0
    LDL   Last
    LEQI
    LDL   IsDone
    LNOT
    LAND
    FJPL  EndPlace

    ; Letter := Names[Place^]
    LLA   Names
    LDL   Place
    IND   0
    LDB
    STL   Letter

    ; IF Letter IN ['a'..'z'] THEN
    LDL   Letter
    LDC   NextNameSet, 8
    LDCI  8
    INN
    FJPL  EndLetter

    ; Letter := (Letter - 'a') + 65
    LDL   Letter
    LDCI  'a'
    SBI
    LDCI  65
    ADI
    STL   Letter

    EndLetter:
    ; IF Letter = ' ' THEN
    LDL   Letter
    LDCI  ' '
    NFJ   ThenLetter
    UJPL  ElseLetter

    ThenLetter:
    ; HasBlank := TRUE
    LDCI  1
    STL   HasBlank

    RepeatLetter:
    ; Place^ := Place^ + 1
    LDL   Place
    LDL   Place
    IND   0
    INCI
    STO

    ; Letter := Names[Place^]
    LLA   Names
    LDL   Place
    IND   0
    LDB
    STL   Letter

    ; UNTIL (Letter <> ' ') OR (Place^ >= Last)
    LDL   Letter
    LDCI  ' '
    NEQI
    LDL   Place
    IND   0
    LDL   Last
    GEQI
    LOR
    FJPL  RepeatLetter

    ; IF Letter <> ' ' THEN
    LDL   Letter
    LDCI  ' '
    EFJ   ThenLetter2
    UJPL  EndLetter2

    ThenLetter2:
    ; Place^ := Place^ - 1
    LDL   Place
    LDL   Place
    IND   0
    DECI
    STO

    EndLetter2:
    UJPL  EndLetter4

    ElseLetter:
    ; IF Letter = ',' THEN
    LDL   Letter
    LDCI  ','
    NFJ   ThenLetter3
    UJPL  ElseLetter2

    ThenLetter3:
    ; IF NOT HasComma THEN
    LDL   HasComma
    FJP   ThenHasComma
    UJPL  ElseHasComma

    ThenHasComma:
    ; HasComma := TRUE
    LDCI  1
    STL   HasComma
    UJPL  EndHasComma

    ElseHasComma:
    ; IsGood := FALSE
    LDCI  0
    STL   IsGood

    EndHasComma:
    UJPL  EndLetter4

    ElseLetter2:
    ; IF NOT (HasComma OR HasBlank) THEN
    LDL   HasComma
    LDL   HasBlank
    LOR
    FJP   ThenHasComma2
    UJPL  ElseHasComma2

    ThenHasComma2:
    ; IF Letter <> '_' THEN
    LDL   Letter
    LDCI  '_'
    EFJ   ThenLetter4
    UJPL  EndLetter3

    ThenLetter4:
    ; IF Length <= 7 THEN
    LDL   Length
    LDCI  7
    LEQI
    FJPL  EndLength

    ; Name^[Length] := Letter
    LDL   Name
    LDL   Length
    LDL   Letter
    STB

    EndLength:
    ; Length := Length + 1
    LDL   Length
    INCI
    STL   Length

    ; GOTO EndLetter3
    UJPL  EndLetter3

    EndLetter3:
    UJPL  EndLetter4

    ElseHasComma2:
    ; IF HasComma THEN
    LDL   HasComma
    FJPL  ElseHasComma3

    ; IsDone := TRUE
    LDCI  1
    STL   IsDone

    ; Place^ := Place^ - 1
    LDL   Place
    LDL   Place
    IND   0
    DECI
    STO
    UJPL  EndLetter4

    ElseHasComma3:
    ; IsGood := FALSE
    LDCI  0
    STL   IsGood

    EndLetter4:
    ; Place^ := Place^ + 1
    LDL   Place
    LDL   Place
    IND   0
    INCI
    STO
    UJPL  WhilePlace

    EndPlace:
    ; IF (Start = Place^) OR (Length = 0) THEN
    LDL   Start
    LDL   Place
    IND   0
    EQUI
    LDL   Length
    LDCI  0
    EQUI
    LOR
    FJPL  EndStart

    ; IsGood := FALSE
    LDCI  0
    STL   IsGood

    EndStart:
    ; Result := IsGood
    LDL   IsGood
    STL   Result

    Exit:
    RPU   53
.endproc

    .byte $00, $02             ; not used

;; VARAVAIL: the room there would be if some segments were in the memory.
.proc RoomWith
    ; FUNCTION RoomWith(NamesPlace: WORD): INTEGER
    NamesPlace = 75  ; WORD: their names, with commas between them
    NamesRec = 74    ; WORD: the names' segment
    Result = 76      ; INTEGER: the words
    Unused = 1       ; WORD: not used
    Rec = 2          ; ^Erec: a segment
    Unit = 3         ; ^Erec: a unit
    Vector = 4       ; ^Evect: its environment
    IsFound = 5      ; BOOLEAN: the segment was found
    Last = 6         ; INTEGER: the last segment there
    Number = 7       ; INTEGER: the segment there
    Index = 8        ; INTEGER: how many segments were looked at
    Done = 9         ; SET OF INTEGER: those that were counted already
    Place = 25       ; INTEGER: the place in the names
    Name = 26        ; 4 WORDS: the name
    Pool = 30        ; ^Sib: a segment in the pool
    Words = 31       ; INTEGER: the words
    Info = 32        ; ^Sib: the segment's Sib
    Names = 33       ; STRING[80]: the names

    ProcedureHeader Exit, 73

    ; Names := the parameter
    LLA   Names
    LLA   NamesRec
    CSP   80

    ; Words := LargestRoom
    LDCI  0
    CXG   EXTRAHEA, ExtraHeap::LARGEST_ROOM
    STL   Words

    ; Pool := FirstInPool
    LDE   KERNEL, KernelData::FirstInPool
    STL   Pool

    RepeatPool:
    ; Info := Pool
    LDL   Pool
    STL   Info

    ; IF Info^.RESIDENCY = 0 THEN
    LDL   Info
    IND   Sib::RESIDENCY
    LDCI  0
    NFJ   ThenResidency
    UJPL  EndResidency

    ThenResidency:
    ; Words := Words + Info^.LENGTH
    LDL   Words
    LDL   Info
    IND   Sib::LENGTH
    ADI
    STL   Words

    EndResidency:
    ; Pool := Pool^.NEXT
    LDL   Pool
    IND   Sib::NEXT
    STL   Pool

    ; UNTIL Pool = FirstInPool
    LDL   Pool
    LDE   KERNEL, KernelData::FirstInPool
    NFJ   ThenPool
    UJPL  RepeatPool

    ThenPool:
    ; Done := []
    LLA   Done
    LDCI  0
    ADJ   16
    STM   16

    ; Place := 1
    LDCI  1
    STL   Place

    WhileNextName:
    ; WHILE NextName(Name, Names, Place) DO
    LDCI  0
    LLA   Name
    LLA   Names
    LDCN
    LLA   Place
    CGP   ExtraHeap::NEXT_NAME
    FJPL  EndNextName

    ; Unit := UnitRecs
    LDE   KERNEL, KernelData::UnitRecs
    STL   Unit

    ; Index := 0
    LDCI  0
    STL   Index

    ; IsFound := FALSE
    LDCI  0
    STL   IsFound

    RepeatUnit:
    ; Vector := Unit^.VECTOR
    LDL   Unit
    IND   Erec::VECTOR
    STL   Vector

    ; Last := Vector^.COUNT
    LDL   Vector
    IND   Evect::COUNT
    STL   Last

    ; Number := 1
    LDCI  1
    STL   Number

    WhileNumber:
    ; WHILE (Number <= Last) AND (NOT IsFound) DO
    LDL   Number
    LDL   Last
    LEQI
    LDL   IsFound
    LNOT
    LAND
    FJPL  EndNumber

    ; Rec := Vector^.RECS[Number - 1]
    LDL   Vector
    INC   Evect::RECS
    LDL   Number
    DECI
    IXA   1
    IND   0
    STL   Rec

    ; IF Rec <> NIL THEN
    LDL   Rec
    LDCN
    EFJ   ThenRec
    UJPL  EndRec

    ThenRec:
    ; IsFound := Name = Rec^.SIB^.NAME
    LLA   Name
    LDL   Rec
    IND   Erec::SIB
    INC   Sib::NAME
    EQBYT 0, 0, 8
    STL   IsFound

    ; Index := Index + 1
    LDL   Index
    INCI
    STL   Index

    EndRec:
    ; IF NOT IsFound THEN
    LDL   IsFound
    FJP   ThenIsFound
    UJPL  EndIsFound

    ThenIsFound:
    ; Number := Number + 1
    LDL   Number
    INCI
    STL   Number

    EndIsFound:
    UJPL  WhileNumber

    EndNumber:
    ; IF IsFound THEN
    LDL   IsFound
    FJPL  ElseIsFound

    ; Info := Vector^.RECS[Number - 1]^.SIB
    LDL   Vector
    INC   Evect::RECS
    LDL   Number
    DECI
    IXA   1
    IND   0
    IND   Erec::SIB
    STL   Info

    ; IF (Info^.BASE = NIL) OR (((Info^.NEXT <> NIL) AND (Info^.RESIDENCY = 0)) AND (NOT (Index IN Done))) THEN
    LDL   Info
    IND   Sib::BASE
    LDCN
    EQUI
    LDL   Info
    IND   Sib::NEXT
    LDCN
    NEQI
    LDL   Info
    IND   Sib::RESIDENCY
    LDCI  0
    EQUI
    LAND
    LDL   Index
    LLA   Done
    LDM   16
    LDCI  16
    INN
    LNOT
    LAND
    LOR
    FJPL  EndBase

    ; IF (Info^.MACHINE <> 0) OR (NOT Shared^.HAS_VIDEO_POOL) THEN
    LDL   Info
    IND   Sib::MACHINE
    LDCI  0
    NEQI
    LDE   KERNEL, KernelData::Shared
    IND   Syscom::HAS_VIDEO_POOL
    LNOT
    LOR
    FJPL  EndMachine

    ; Words := Words - Info^.LENGTH
    LDL   Words
    LDL   Info
    IND   Sib::LENGTH
    SBI
    STL   Words

    EndMachine:
    ; Done := Done + [Index]
    LLA   Done
    LLA   Done
    LDM   16
    LDCI  16
    LDL   Index
    DUP1
    SRS
    UNI
    ADJ   16
    STM   16

    ; GOTO EndBase
    UJPL  EndBase

    EndBase:
    UJPL  EndIsFound2

    ElseIsFound:
    ; Unit := Unit^.NEXT
    LDL   Unit
    IND   Erec::NEXT
    STL   Unit

    EndIsFound2:
    ; UNTIL (Unit = NIL) OR IsFound
    LDL   Unit
    LDCN
    EQUI
    LDL   IsFound
    LOR
    FJPL  RepeatUnit
    UJPL  WhileNextName

    EndNextName:
    ; IF Shared^.DIRECTORY <> NIL THEN
    LDE   KERNEL, KernelData::Shared
    IND   Syscom::DIRECTORY
    LDCN
    EFJ   ThenDirectory
    UJPL  EndDirectory

    ThenDirectory:
    ; Words := Words + (2028 DIV 2)
    LDL   Words
    LDCI  2028
    LDCI  2
    DVI
    ADI
    STL   Words

    EndDirectory:
    ; IF Words > 40 THEN
    LDL   Words
    LDCI  40
    LEQI
    FJP   ThenWords
    UJPL  ElseWords

    ThenWords:
    ; Result := Words - 40
    LDL   Words
    LDCI  40
    SBI
    STL   Result
    UJPL  Exit

    ElseWords:
    ; Result := 0
    LDCI  0
    STL   Result

    Exit:
    RPU   75
.endproc

    .byte $00                  ; not used

;; MEMLOCK: segments have to stay in the memory from now on, and are read if they aren't there.
.proc LockSegments
    ; PROCEDURE LockSegments(NamesPlace: WORD)
    NamesPlace = 75  ; WORD: their names, with commas between them
    NamesRec = 74    ; WORD: the names' segment
    Unused = 1       ; WORD: not used
    Rec = 2          ; ^Erec: a segment
    Unit = 3         ; ^Erec: a unit
    Vector = 4       ; ^Evect: its environment
    IsFound = 5      ; BOOLEAN: the segment was found
    Last = 6         ; INTEGER: the last segment there
    Number = 7       ; INTEGER: the segment there
    Index = 8        ; INTEGER: how many segments were looked at
    Done = 9         ; SET OF INTEGER: those that were locked already
    Place = 25       ; INTEGER: the place in the names
    Name = 26        ; 4 WORDS: the name
    Unused2 = 30     ; WORD: not used
    Unused3 = 31     ; WORD: not used
    Info = 32        ; ^Sib: the segment's Sib
    Names = 33       ; STRING[80]: the names

    ProcedureHeader Exit, 73

    ; Names := the parameter
    LLA   Names
    LLA   NamesRec
    CSP   80

    ; Done := []
    LLA   Done
    LDCI  0
    ADJ   16
    STM   16

    ; Place := 1
    LDCI  1
    STL   Place

    WhileNextName:
    ; WHILE NextName(Name, Names, Place) DO
    LDCI  0
    LLA   Name
    LLA   Names
    LDCN
    LLA   Place
    CGP   ExtraHeap::NEXT_NAME
    FJPL  Exit

    ; Unit := UnitRecs
    LDE   KERNEL, KernelData::UnitRecs
    STL   Unit

    ; Index := 0
    LDCI  0
    STL   Index

    ; IsFound := FALSE
    LDCI  0
    STL   IsFound

    RepeatUnit:
    ; Vector := Unit^.VECTOR
    LDL   Unit
    IND   Erec::VECTOR
    STL   Vector

    ; Last := Vector^.COUNT
    LDL   Vector
    IND   Evect::COUNT
    STL   Last

    ; Number := 1
    LDCI  1
    STL   Number

    WhileNumber:
    ; WHILE (Number <= Last) AND (NOT IsFound) DO
    LDL   Number
    LDL   Last
    LEQI
    LDL   IsFound
    LNOT
    LAND
    FJPL  EndNumber

    ; Rec := Vector^.RECS[Number - 1]
    LDL   Vector
    INC   Evect::RECS
    LDL   Number
    DECI
    IXA   1
    IND   0
    STL   Rec

    ; IF Rec <> NIL THEN
    LDL   Rec
    LDCN
    EFJ   ThenRec
    UJPL  EndRec

    ThenRec:
    ; IsFound := Name = Rec^.SIB^.NAME
    LLA   Name
    LDL   Rec
    IND   Erec::SIB
    INC   Sib::NAME
    EQBYT 0, 0, 8
    STL   IsFound

    ; Index := Index + 1
    LDL   Index
    INCI
    STL   Index

    EndRec:
    ; IF NOT IsFound THEN
    LDL   IsFound
    FJP   ThenIsFound
    UJPL  EndIsFound

    ThenIsFound:
    ; Number := Number + 1
    LDL   Number
    INCI
    STL   Number

    EndIsFound:
    UJPL  WhileNumber

    EndNumber:
    ; IF IsFound THEN
    LDL   IsFound
    FJPL  ElseIsFound

    ; Info := Rec^.SIB
    LDL   Rec
    IND   Erec::SIB
    STL   Info

    ; IF (Info^.RESIDENCY >= 0) AND (NOT (Index IN Done)) THEN
    LDL   Info
    IND   Sib::RESIDENCY
    LDCI  0
    GEQI
    LDL   Index
    LLA   Done
    LDM   16
    LDCI  16
    INN
    LNOT
    LAND
    FJPL  EndResidency

    ; Info^.RESIDENCY := Info^.RESIDENCY + 1
    LDL   Info
    INC   Sib::RESIDENCY
    LDL   Info
    IND   Sib::RESIDENCY
    INCI
    STO

    ; Done := Done + [Index]
    LLA   Done
    LLA   Done
    LDM   16
    LDCI  16
    LDL   Index
    DUP1
    SRS
    UNI
    ADJ   16
    STM   16

    ; IF Info^.BASE = NIL THEN
    LDL   Info
    IND   Sib::BASE
    LDCN
    NFJ   ThenBase
    UJPL  EndBase

    ThenBase:
    ; IF Shared^.HAS_VIDEO_POOL THEN
    LDE   KERNEL, KernelData::Shared
    IND   Syscom::HAS_VIDEO_POOL
    FJPL  ElseHasVideoPool

    ; LOADSEG(Rec)
    LDL   Rec
    CXGL  KERNEL, Kernel::LOADSEG
    UJPL  EndBase

    ElseHasVideoPool:
    ; ExecError(Rec, 0, SEGMENT_FAULT)
    LDL   Rec
    LDCI  0
    LDCI  ExecutionError::SEGMENT_FAULT
    CXG   KERNEL, Kernel::EXEC_ERROR

    EndBase:
    ; GOTO EndResidency
    UJPL  EndResidency

    EndResidency:
    UJPL  EndIsFound2

    ElseIsFound:
    ; Unit := Unit^.NEXT
    LDL   Unit
    IND   Erec::NEXT
    STL   Unit

    EndIsFound2:
    ; UNTIL (Unit = NIL) OR IsFound
    LDL   Unit
    LDCN
    EQUI
    LDL   IsFound
    LOR
    FJPL  RepeatUnit
    UJPL  WhileNextName

    Exit:
    RPU   75
.endproc

    .byte $00, $03             ; not used

;; MEMSWAP: segments may leave the memory again.
.proc UnlockSegments
    ; PROCEDURE UnlockSegments(NamesPlace: WORD)
    NamesPlace = 75  ; WORD: their names, with commas between them
    NamesRec = 74    ; WORD: the names' segment
    Unused = 1       ; WORD: not used
    Rec = 2          ; ^Erec: a segment
    Unit = 3         ; ^Erec: a unit
    Vector = 4       ; ^Evect: its environment
    IsFound = 5      ; BOOLEAN: the segment was found
    Last = 6         ; INTEGER: the last segment there
    Number = 7       ; INTEGER: the segment there
    Index = 8        ; INTEGER: how many segments were looked at
    Done = 9         ; SET OF INTEGER: those that were unlocked already
    Place = 25       ; INTEGER: the place in the names
    Name = 26        ; 4 WORDS: the name
    Unused2 = 30     ; WORD: not used
    Unused3 = 31     ; WORD: not used
    Info = 32        ; ^Sib: the segment's Sib
    Names = 33       ; STRING[80]: the names

    ProcedureHeader Exit, 73

    ; Names := the parameter
    LLA   Names
    LLA   NamesRec
    CSP   80

    ; Place := 1
    LDCI  1
    STL   Place

    ; Done := []
    LLA   Done
    LDCI  0
    ADJ   16
    STM   16

    WhileNextName:
    ; WHILE NextName(Name, Names, Place) DO
    LDCI  0
    LLA   Name
    LLA   Names
    LDCN
    LLA   Place
    CGP   ExtraHeap::NEXT_NAME
    FJPL  Exit

    ; Unit := UnitRecs
    LDE   KERNEL, KernelData::UnitRecs
    STL   Unit

    ; Index := 0
    LDCI  0
    STL   Index

    ; IsFound := FALSE
    LDCI  0
    STL   IsFound

    RepeatUnit:
    ; Vector := Unit^.VECTOR
    LDL   Unit
    IND   Erec::VECTOR
    STL   Vector

    ; Last := Vector^.COUNT
    LDL   Vector
    IND   Evect::COUNT
    STL   Last

    ; Number := 1
    LDCI  1
    STL   Number

    WhileNumber:
    ; WHILE (Number <= Last) AND (NOT IsFound) DO
    LDL   Number
    LDL   Last
    LEQI
    LDL   IsFound
    LNOT
    LAND
    FJPL  EndNumber

    ; Rec := Vector^.RECS[Number - 1]
    LDL   Vector
    INC   Evect::RECS
    LDL   Number
    DECI
    IXA   1
    IND   0
    STL   Rec

    ; IF Rec <> NIL THEN
    LDL   Rec
    LDCN
    EFJ   ThenRec
    UJPL  EndRec

    ThenRec:
    ; IsFound := Name = Rec^.SIB^.NAME
    LLA   Name
    LDL   Rec
    IND   Erec::SIB
    INC   Sib::NAME
    EQBYT 0, 0, 8
    STL   IsFound

    ; Index := Index + 1
    LDL   Index
    INCI
    STL   Index

    EndRec:
    ; IF NOT IsFound THEN
    LDL   IsFound
    FJP   ThenIsFound
    UJPL  EndIsFound

    ThenIsFound:
    ; Number := Number + 1
    LDL   Number
    INCI
    STL   Number

    EndIsFound:
    UJPL  WhileNumber

    EndNumber:
    ; IF IsFound THEN
    LDL   IsFound
    FJPL  ElseIsFound

    ; Info := Vector^.RECS[Number - 1]^.SIB
    LDL   Vector
    INC   Evect::RECS
    LDL   Number
    DECI
    IXA   1
    IND   0
    IND   Erec::SIB
    STL   Info

    ; IF (Info^.RESIDENCY > 0) AND (NOT (Index IN Done)) THEN
    LDL   Info
    IND   Sib::RESIDENCY
    LDCI  0
    LEQI
    BNOT
    LDL   Index
    LLA   Done
    LDM   16
    LDCI  16
    INN
    LNOT
    LAND
    FJPL  EndResidency

    ; Info^.RESIDENCY := Info^.RESIDENCY - 1
    LDL   Info
    INC   Sib::RESIDENCY
    LDL   Info
    IND   Sib::RESIDENCY
    DECI
    STO

    ; Done := Done + [Index]
    LLA   Done
    LLA   Done
    LDM   16
    LDCI  16
    LDL   Index
    DUP1
    SRS
    UNI
    ADJ   16
    STM   16

    ; GOTO EndResidency
    UJPL  EndResidency

    EndResidency:
    UJPL  EndIsFound2

    ElseIsFound:
    ; Unit := Unit^.NEXT
    LDL   Unit
    IND   Erec::NEXT
    STL   Unit

    EndIsFound2:
    ; UNTIL (Unit = NIL) OR IsFound
    LDL   Unit
    LDCN
    EQUI
    LDL   IsFound
    LOR
    FJPL  RepeatUnit
    UJPL  WhileNextName

    Exit:
    RPU   75
.endproc

    .byte $00, $04             ; not used

;; VARNEW: takes words from the heap, if there is room.
.proc NewWords
    ; FUNCTION NewWords(Pointer: ^^HeapMark; Words: INTEGER): INTEGER
    Pointer = 6  ; ^^HeapMark: gets their address, or NIL
    Words = 5    ; INTEGER: how many
    Result = 7   ; INTEGER: how many it got: all or 0
    Unused = 1   ; WORD: not used
    Room = 2     ; INTEGER: the room
    Own = 3      ; ^Mscw: this procedure's record
    Caller = 4   ; ^Sib: the caller's segment, which has to stay

    ProcedureHeader Exit, 4

    ; Own := REGISTER(MARK)
    LLA   Own
    LDCI  Register::MARK
    LPR
    STO

    ; Caller := Own^.REC^.SIB
    LDL   Own
    IND   Mscw::REC
    IND   Erec::SIB
    STL   Caller

    ; IF Caller^.RESIDENCY >= 0 THEN
    LDL   Caller
    IND   Sib::RESIDENCY
    LDCI  0
    GEQI
    FJPL  EndResidency

    ; Caller^.RESIDENCY := Caller^.RESIDENCY + 1
    LDL   Caller
    INC   Sib::RESIDENCY
    LDL   Caller
    IND   Sib::RESIDENCY
    INCI
    STO

    EndResidency:
    ; Room := RoomWith('HEAPOPS,EXTRAHEAP')
    LDCI  0
    LCO   HeapopsExtraheapText
    LDCI  Register::REC
    LPR
    CGP   ExtraHeap::ROOM_WITH
    STL   Room

    ; Room := Room + 40
    LDL   Room
    LDCI  40
    ADI
    UJPL  NextTry

    NextGrom $2743

    NextTry:
    STL   Room

    ; IF (Room >= Words) AND (Words >= 0) THEN
    LDL   Room
    LDL   Words
    GEQI
    LDL   Words
    LDCI  0
    GEQI
    LAND
    FJPL  ElseRoom

    ; IF Shared^.DIRECTORY <> NIL THEN
    LDE   KERNEL, KernelData::Shared
    IND   Syscom::DIRECTORY
    LDCN
    EFJ   ThenDirectory
    UJPL  EndDirectory

    ThenDirectory:
    ; Dispose(Shared^.DIRECTORY, 1014)
    LDE   KERNEL, KernelData::Shared
    INC   Syscom::DIRECTORY
    LDCI  1014
    CXG   EXTRAHEA, ExtraHeap::DISPOSE

    EndDirectory:
    ; WAIT(Heap)
    LAE   KERNEL, KernelData::Heap
    WAIT

    ; Allocate(Pointer, Words)
    LDL   Pointer
    LDL   Words
    CXG   HEAPOPS, HeapOps::ALLOCATE

    ; SIGNAL(Heap)
    LAE   KERNEL, KernelData::Heap
    SIGNAL

    ; Result := Words
    LDL   Words
    STL   Result
    UJPL  EndRoom

    ElseRoom:
    ; Pointer^ := NIL
    LDL   Pointer
    LDCN
    STO

    ; Result := 0
    LDCI  0
    STL   Result

    EndRoom:
    ; Caller := Own^.REC^.SIB
    LDL   Own
    IND   Mscw::REC
    IND   Erec::SIB
    STL   Caller

    ; IF Caller^.RESIDENCY > 0 THEN
    LDL   Caller
    IND   Sib::RESIDENCY
    LDCI  0
    LEQI
    FJP   GoOn
    UJPL  Exit

    GoOn:
    ; Caller^.RESIDENCY := Caller^.RESIDENCY - 1
    LDL   Caller
    INC   Sib::RESIDENCY
    LDL   Caller
    IND   Sib::RESIDENCY
    DECI
    STO

    Exit:
    RPU   6
.endproc

    .byte $00                  ; not used

;; Gives words back to the heap, and joins them with the free places around them.
.proc Free
    ; PROCEDURE Free(Pointer: ^^HeapMark; Words: INTEGER)
    Pointer = 6  ; ^^HeapMark: their address. It gets NIL
    Words = 5    ; INTEGER: how many
    End = 1      ; ^HeapMark: the address after them, or after the place before them
    Next = 2     ; ^HeapMark: the free place after them
    Before = 3   ; ^HeapMark: the one before them
    Mark = 4     ; ^HeapMark: the mark below them

    ProcedureHeader Exit, 4

    ; IF Words <= 0 THEN
    LDL   Words
    LDCI  0
    LEQI
    FJPL  EndWords

    ; ExecError(NIL, 0, BAD_HEAP_USE)
    LDCN
    LDCI  0
    LDCI  ExecutionError::BAD_HEAP_USE
    CXG   KERNEL, Kernel::EXEC_ERROR

    EndWords:
    ; IF Words = 1 THEN
    LDL   Words
    LDCI  1
    NFJ   ThenWords
    UJPL  EndWords2

    ThenWords:
    ; Words := 2
    LDCI  2
    STL   Words

    EndWords2:
    ; IF Pointer^ <> NIL THEN
    LDL   Pointer
    IND   0
    LDCN
    NEQI
    FJPL  EndPointer

    ; Mark := Heap.MARK
    LLA   Mark
    LAE   KERNEL, KernelData::Heap + HeapState::MARK
    MOV   0, 1

    WhileIsBelow:
    ; WHILE IsBelow(Pointer, Mark) AND (Mark <> NIL) DO
    LDCI  0
    LDL   Pointer
    LLA   Mark
    CXG   KERNEL, Kernel::IS_BELOW
    LDL   Mark
    LDCN
    NEQI
    LAND
    FJPL  EndIsBelow

    ; Mark := Mark^.PREVIOUS
    LLA   Mark
    LDL   Mark
    INC   HeapMark::PREVIOUS
    MOV   0, 1
    UJPL  WhileIsBelow

    EndIsBelow:
    ; IF Mark = NIL THEN
    LDL   Mark
    LDCN
    NFJ   ThenMark
    UJPL  ElseMark

    ThenMark:
    ; ExecError(NIL, 0, BAD_HEAP_USE)
    LDCN
    LDCI  0
    LDCI  ExecutionError::BAD_HEAP_USE
    CXG   KERNEL, Kernel::EXEC_ERROR
    UJPL  EndMark

    ElseMark:
    ; Before := Mark
    LLA   Before
    LLA   Mark
    MOV   0, 1

    ; Next := Mark^.NEXT
    LLA   Next
    LDL   Mark
    MOV   0, 1

    WhileIsAbove:
    ; WHILE IsAbove(Pointer, Next) AND (Next <> NIL) DO
    LDCI  0
    LDL   Pointer
    LLA   Next
    CXG   KERNEL, Kernel::IS_ABOVE
    LDL   Next
    LDCN
    NEQI
    LAND
    FJPL  EndIsAbove

    ; Before := Next
    LLA   Before
    LLA   Next
    MOV   0, 1

    ; Next := Next^.NEXT
    LLA   Next
    LDL   Next
    MOV   0, 1
    UJPL  WhileIsAbove

    EndIsAbove:
    ; End := Above(Pointer, Words)
    LDCI  0
    LDL   Pointer
    LDL   Words
    CXG   KERNEL, Kernel::ABOVE
    STL   End

    ; IF Next <> NIL THEN
    LDL   Next
    LDCN
    EFJ   ThenNext
    UJPL  EndNext

    ThenNext:
    ; IF IsNotBelow(End, Next) THEN
    LDCI  0
    LLA   End
    LLA   Next
    CXG   KERNEL, Kernel::IS_NOT_BELOW
    FJPL  EndNext

    ; Words := WordsBetween(Next, Pointer) + Next^.WORDS
    LDCI  0
    LLA   Next
    LDL   Pointer
    CXG   KERNEL, Kernel::WORDS_BETWEEN
    LDL   Next
    IND   HeapMark::WORDS
    ADI
    STL   Words

    ; IF Mark^.LAST = Next THEN
    LDL   Mark
    INC   HeapMark::LAST
    LLA   Next
    EQBYT 0, 0, 2
    FJPL  EndLast

    ; Mark^.LAST := Pointer^
    LDL   Mark
    INC   HeapMark::LAST
    LDL   Pointer
    MOV   0, 1

    EndLast:
    ; Next := Next^.NEXT
    LLA   Next
    LDL   Next
    MOV   0, 1

    EndNext:
    ; End := Above(Before, Before^.WORDS)
    LDCI  0
    LLA   Before
    LDL   Before
    IND   HeapMark::WORDS
    CXG   KERNEL, Kernel::ABOVE
    STL   End

    ; IF IsNotBelow(End, Pointer) THEN
    LDCI  0
    LLA   End
    LDL   Pointer
    CXG   KERNEL, Kernel::IS_NOT_BELOW
    FJPL  ElseIsNotBelow

    ; Before^.WORDS := WordsBetween(Pointer, Before) + Words
    LDL   Before
    INC   HeapMark::WORDS
    LDCI  0
    LDL   Pointer
    LLA   Before
    CXG   KERNEL, Kernel::WORDS_BETWEEN
    LDL   Words
    ADI
    STO

    ; Before^.NEXT := Next
    LDL   Before
    LLA   Next
    MOV   0, 1

    ; IF Mark^.LAST = Pointer^ THEN
    LDL   Mark
    INC   HeapMark::LAST
    LDL   Pointer
    EQBYT 0, 0, 2
    FJPL  EndLast2

    ; Mark^.LAST := Before
    LDL   Mark
    INC   HeapMark::LAST
    LLA   Before
    MOV   0, 1

    EndLast2:
    UJPL  EndMark

    ElseIsNotBelow:
    ; Before^.NEXT := Pointer^
    LDL   Before
    LDL   Pointer
    MOV   0, 1

    ; Pointer^^.WORDS := Words
    LDL   Pointer
    IND   0
    INC   HeapMark::WORDS
    LDL   Words
    STO

    ; Pointer^^.NEXT := Next
    LDL   Pointer
    IND   0
    LLA   Next
    MOV   0, 1

    ; IF Mark^.LAST = Before THEN
    LDL   Mark
    INC   HeapMark::LAST
    LLA   Before
    EQBYT 0, 0, 2
    FJPL  EndMark

    ; Mark^.LAST := Pointer^
    LDL   Mark
    INC   HeapMark::LAST
    LDL   Pointer
    MOV   0, 1

    EndMark:
    ; Pointer^ := NIL
    LDL   Pointer
    LDCN
    STO

    EndPointer:
    ; Heap.TOP := Above(Heap.MARK^.LAST, 2)
    LDCI  0
    LDE   KERNEL, KernelData::Heap + HeapState::MARK
    INC   HeapMark::LAST
    LDCI  2
    CXG   KERNEL, Kernel::ABOVE
    STE   KERNEL, KernelData::Heap + HeapState::TOP

    Exit:
    RPU   6
.endproc

    .byte $00                  ; not used

;; DISPOSE: gives words back to the heap.
.proc Dispose
    ; PROCEDURE Dispose(Pointer: ^^HeapMark; Words: INTEGER)
    Pointer = 2  ; ^^HeapMark: their address. It gets NIL
    Words = 1    ; INTEGER: how many

    ProcedureHeader Exit, 0

    ; WAIT(Heap)
    LAE   KERNEL, KernelData::Heap
    WAIT

    ; Free(Pointer, Words)
    LDL   Pointer
    LDL   Words
    CGP   ExtraHeap::FREE

    ; SIGNAL(Heap)
    LAE   KERNEL, KernelData::Heap
    SIGNAL

    Exit:
    RPU   2
.endproc

;; The unit's initialization, which is empty.
.proc Main
    ; PROCEDURE Main

    ProcedureHeader Exit, 0

    Exit:
    RPU   0
.endproc

;; The constants of <ExtraHeapCode>: first where the reals that need converting are, and how many.
ConstantPool:
    .dbyt 1, 0

;; Characters of <NextName>.
NextNameText:
    .byte "        "

;; A set of <NextName>.
NextNameSet:
    .dbyt $0000, $0000, $0000, $0000, $0000, $0000, $FFFE, $07FF

;; A text of <NewWords>.
HeapopsExtraheapText:
    String "HEAPOPS,EXTRAHEAP"

;; The procedure dictionary of <ExtraHeapCode>: where each procedure's data size is, in words, the last procedure first.
ProcedureDictionary:
    .dbyt (NextName + 2 - SegmentStart) / 2  ; 9
    .dbyt (Free + 2 - SegmentStart) / 2      ; 8
    .dbyt (UnlockSegments + 2 - SegmentStart) / 2 ; 7
    .dbyt (RoomWith + 2 - SegmentStart) / 2  ; 6
    .dbyt (LargestRoom + 2 - SegmentStart) / 2 ; 5
    .dbyt (LockSegments + 2 - SegmentStart) / 2 ; 4
    .dbyt (NewWords + 2 - SegmentStart) / 2  ; 3
    .dbyt (Dispose + 2 - SegmentStart) / 2   ; 2
    .dbyt (Main + 2 - SegmentStart) / 2      ; 1

;; How many entries <ProcedureDictionary> has.
ProcedureCount:
    .dbyt 9

;; Where <ExtraHeapCode> ends, without the list of the segments that it uses.
SegmentEnd:

;; The segments that <ExtraHeapCode> uses, by their numbers.
SegmentReferences:
    SegmentReference "HEAPOPS ", 3, 0
    SegmentReference "        ", 0, 0

.endscope

;; PERMHEAP: places on the heap that a program's end leaves.
.scope PermHeapCode

.using PermHeapSegments

;; Where <PermHeapCode> starts.
SegmentStart:
    SegmentHeader "PERMHEAP", SegmentStart, 0, 0

;; PERMNEW: takes words from the heap that a <HeapOpsCode::Release> leaves alone. A record of two words is before them.
.proc New
    ; PROCEDURE New(Pointer: ^^HeapMark; Words: INTEGER)
    Pointer = 5  ; ^^HeapMark: gets their address
    Words = 4    ; INTEGER: how many
    Next = 1     ; ^HeapMark: the permanent place after it
    Before = 2   ; ^HeapMark: the one before it
    Place = 3    ; ^HeapMark: its record

    ProcedureHeader Exit, 3

    ; IF Shared^.DIRECTORY <> NIL THEN
    LDE   KERNEL, KernelData::Shared
    IND   Syscom::DIRECTORY
    LDCN
    EFJ   ThenDirectory
    UJPL  EndDirectory

    ThenDirectory:
    ; Dispose(Shared^.DIRECTORY, 1014)
    LDE   KERNEL, KernelData::Shared
    INC   Syscom::DIRECTORY
    LDCI  1014
    CXG   EXTRAHEA, ExtraHeap::DISPOSE

    EndDirectory:
    ; WAIT(Heap)
    LAE   KERNEL, KernelData::Heap
    WAIT

    ; Words := Words + 2
    LDL   Words
    LDCI  2
    ADI
    STL   Words

    ; Allocate(Place, Words)
    LLA   Place
    LDL   Words
    CXG   HEAPOPS, HeapOps::ALLOCATE

    ; Pointer^ := Above(Place, 2)
    LDL   Pointer
    LDCI  0
    LLA   Place
    LDCI  2
    CXG   KERNEL, Kernel::ABOVE
    STO

    ; Next := PermanentPlaces
    LLA   Next
    LAE   KERNEL, KernelData::PermanentPlaces
    MOV   0, 1

    WhileNext:
    ; WHILE Next <> NIL DO
    LDL   Next
    LDCN
    EFJ   ThenNext
    UJPL  EndNext

    ThenNext:
    ; IF IsBelow(Place, Next) THEN BREAK
    LDCI  0
    LLA   Place
    LLA   Next
    CXG   KERNEL, Kernel::IS_BELOW
    FJPL  ThenNext2
    UJPL  EndNext

    ThenNext2:
    ; Before := Next
    LLA   Before
    LLA   Next
    MOV   0, 1

    ; Next := Next^.NEXT
    LLA   Next
    LDL   Next
    MOV   0, 1
    UJPL  WhileNext

    EndNext:
    ; Place^.WORDS := Words
    LDL   Place
    INC   HeapMark::WORDS
    LDL   Words
    STO

    ; Place^.NEXT := Next
    LDL   Place
    LLA   Next
    MOV   0, 1

    ; IF Next = PermanentPlaces THEN
    LLA   Next
    LAE   KERNEL, KernelData::PermanentPlaces
    EQBYT 0, 0, 2
    FJPL  ElseNext

    ; PermanentPlaces := Place
    LAE   KERNEL, KernelData::PermanentPlaces
    LLA   Place
    MOV   0, 1
    UJPL  EndNext2

    ElseNext:
    ; Before^.NEXT := Place
    LDL   Before
    LLA   Place
    MOV   0, 1

    EndNext2:
    ; SIGNAL(Heap)
    LAE   KERNEL, KernelData::Heap
    SIGNAL

    Exit:
    RPU   5
.endproc

    .byte $00, $00             ; not used

;; PERMDISPOSE: gives such words back.
.proc Dispose
    ; PROCEDURE Dispose(Pointer: ^^HeapMark)
    Pointer = 5  ; ^^HeapMark: their address
    Before = 1   ; ^HeapMark: the permanent place before it
    Next = 2     ; ^HeapMark: the one itself
    Place = 3    ; ^HeapMark: its record
    Unused = 4   ; WORD: not used

    ProcedureHeader Exit, 4

    ; Unused := 0
    LDCI  0
    STL   Unused

    ; WAIT(Heap)
    LAE   KERNEL, KernelData::Heap
    WAIT

    ; Place := Above(Pointer, -2)
    LDCI  0
    LDL   Pointer
    LDCI  2
    NGI
    CXG   KERNEL, Kernel::ABOVE
    STL   Place

    ; Next := PermanentPlaces
    LLA   Next
    LAE   KERNEL, KernelData::PermanentPlaces
    MOV   0, 1

    WhileNext:
    ; WHILE (Next <> NIL) AND (Place <> Next) DO
    LDL   Next
    LDCN
    NEQI
    LLA   Place
    LLA   Next
    EQBYT 0, 0, 2
    BNOT
    LAND
    FJPL  EndNext

    ; Before := Next
    LLA   Before
    LLA   Next
    MOV   0, 1

    ; Next := Next^.NEXT
    LLA   Next
    LDL   Next
    MOV   0, 1
    UJPL  WhileNext

    EndNext:
    ; IF (Place <> Next) OR (Pointer^ = NIL) THEN
    LLA   Place
    LLA   Next
    EQBYT 0, 0, 2
    BNOT
    LDL   Pointer
    IND   0
    LDCN
    EQUI
    LOR
    FJPL  ElsePlace

    ; ExecError(NIL, 0, BAD_HEAP_USE)
    LDCN
    LDCI  0
    LDCI  ExecutionError::BAD_HEAP_USE
    CXG   KERNEL, Kernel::EXEC_ERROR
    UJPL  EndPlace

    ElsePlace:
    ; IF Next = PermanentPlaces THEN
    LLA   Next
    LAE   KERNEL, KernelData::PermanentPlaces
    EQBYT 0, 0, 2
    FJPL  ElseNext

    ; PermanentPlaces := Next^.NEXT
    LAE   KERNEL, KernelData::PermanentPlaces
    LDL   Next
    MOV   0, 1
    UJPL  EndNext2

    ElseNext:
    ; Before^.NEXT := Next^.NEXT
    LDL   Before
    LDL   Next
    MOV   0, 1

    EndNext2:
    ; Free(Place, Place^.WORDS)
    LLA   Place
    LDL   Place
    IND   HeapMark::WORDS
    CXG   EXTRAHEA, ExtraHeap::FREE

    EndPlace:
    ; SIGNAL(Heap)
    LAE   KERNEL, KernelData::Heap
    SIGNAL

    Exit:
    RPU   5
.endproc

;; PERMRELEASE: at a RELEASE, makes free places of all but the permanent ones above the mark.
.proc Keep
    ; PROCEDURE Keep(Pointer: ^^HeapMark)
    Pointer = 5   ; ^^HeapMark: the mark
    IsInside = 1  ; BOOLEAN: the permanent place is above the mark
    Before = 2    ; ^HeapMark: the free place before it
    Free = 3      ; ^HeapMark: the free place
    Next = 4      ; ^HeapMark: the permanent place

    ProcedureHeader Exit, 4

    ; Next := PermanentPlaces
    LLA   Next
    LAE   KERNEL, KernelData::PermanentPlaces
    MOV   0, 1

    RepeatIsInside:
    ; IF Next = NIL THEN
    LDL   Next
    LDCN
    NFJ   ThenNext
    UJPL  EndNext

    ThenNext:
    ; EXIT
    UJPL  Exit

    EndNext:
    ; IsInside := IsAbove(Next, Pointer)
    LDCI  0
    LLA   Next
    LDL   Pointer
    CXG   KERNEL, Kernel::IS_ABOVE
    STL   IsInside

    ; IF NOT IsInside THEN
    LDL   IsInside
    FJP   ThenIsInside
    UJPL  EndIsInside

    ThenIsInside:
    ; Next := Next^.NEXT
    LLA   Next
    LDL   Next
    MOV   0, 1

    EndIsInside:
    ; UNTIL IsInside
    LDL   IsInside
    FJPL  RepeatIsInside

    ; Before := NIL
    LDCN
    STL   Before

    ; Free := Heap.MARK^.LAST
    LLA   Free
    LDE   KERNEL, KernelData::Heap + HeapState::MARK
    INC   HeapMark::LAST
    MOV   0, 1

    RepeatNext:
    ; IF IsBelow(Free, Next) THEN
    LDCI  0
    LLA   Free
    LLA   Next
    CXG   KERNEL, Kernel::IS_BELOW
    FJPL  EndIsBelow

    ; Free^.WORDS := WordsBetween(Next, Free)
    LDL   Free
    INC   HeapMark::WORDS
    LDCI  0
    LLA   Next
    LLA   Free
    CXG   KERNEL, Kernel::WORDS_BETWEEN
    STO

    ; IF Before <> NIL THEN
    LDL   Before
    LDCN
    EFJ   ThenBefore
    UJPL  EndBefore

    ThenBefore:
    ; Before^.NEXT := Free
    LDL   Before
    LLA   Free
    MOV   0, 1

    EndBefore:
    ; Before := Free
    LLA   Before
    LLA   Free
    MOV   0, 1

    EndIsBelow:
    ; Free := Above(Next, Next^.WORDS)
    LDCI  0
    LLA   Next
    LDL   Next
    IND   HeapMark::WORDS
    CXG   KERNEL, Kernel::ABOVE
    STL   Free

    ; Next := Next^.NEXT
    LLA   Next
    LDL   Next
    MOV   0, 1

    ; UNTIL Next = NIL
    LDL   Next
    LDCN
    NFJ   ThenNext2
    UJPL  RepeatNext

    ThenNext2:
    ; Before^.NEXT := Free
    LDL   Before
    LLA   Free
    MOV   0, 1

    ; Free^.NEXT := NIL
    LDL   Free
    LDCN
    STO

    ; Heap.MARK^.LAST := Free
    LDE   KERNEL, KernelData::Heap + HeapState::MARK
    INC   HeapMark::LAST
    LLA   Free
    MOV   0, 1

    Exit:
    RPU   5
.endproc

    .byte $00, $01             ; not used

;; The unit's initialization, which is empty.
.proc Main
    ; PROCEDURE Main

    ProcedureHeader Exit, 0

    Exit:
    RPU   0
.endproc

;; The constants of <PermHeapCode>: first where the reals that need converting are, and how many.
ConstantPool:
    .dbyt 1, 0

;; The procedure dictionary of <PermHeapCode>: where each procedure's data size is, in words, the last procedure first.
ProcedureDictionary:
    .dbyt (Keep + 2 - SegmentStart) / 2      ; 4
    .dbyt (Dispose + 2 - SegmentStart) / 2   ; 3
    .dbyt (New + 2 - SegmentStart) / 2       ; 2
    .dbyt (Main + 2 - SegmentStart) / 2      ; 1

;; How many entries <ProcedureDictionary> has.
ProcedureCount:
    .dbyt 4

;; Where <PermHeapCode> ends, without the list of the segments that it uses.
SegmentEnd:

;; The segments that <PermHeapCode> uses, by their numbers.
SegmentReferences:
    SegmentReference "EXTRAHEA", 4, 0
    SegmentReference "HEAPOPS ", 3, 0
    SegmentReference "        ", 0, 0

.endscope
