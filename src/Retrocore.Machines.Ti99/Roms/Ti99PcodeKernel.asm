; retrocore: style=strict

; The operating system of the P-Code card, continued from Ti99PcodeSystem.asm: the kernel, its start and its errors.

;; KERNEL: what is always in the memory. The loop that runs the system and its programs, errors and faults, input and
;; output for the other segments, and the segments' pool.
.scope KernelCode

.using KernelSegments

;; Where <KernelCode> starts.
SegmentStart:
    SegmentHeader "KERNEL  ", SegmentStart, 0, 0

;; The variables of <RemoveSegments>, which procedures inside it use too.
.scope RemoveSegmentsFrame

;; INTEGER: the words that there are
Room = 10

;; ^INTEGER: the words that the pool needs
Needed = 9

;; ^<Sib>: the one before the new one in the list
Before = 1

;; ^<Sib>: the one after it
After = 2

;; ^<Sib>: the segment
Next = 3

;; ^<Sib>: the segments that may leave, in their order
List = 4

;; INTEGER: their words
Total = 5

;; BOOLEAN: the place in the list isn't found yet
IsSearching = 6

;; ^<Sib>: the segment
Info = 7

;; ^<PoolLinks>: its place in the pool
Links = 8

.endscope

;; Puts the segment into <RemoveSegments>'s list.
.proc InsertInList
    ; PROCEDURE InsertInList

    ProcedureHeader Exit, 0

    ; IsSearching := FALSE
    LDCI  0
    STR   1, RemoveSegmentsFrame::IsSearching

    ; Next^.SORT := After
    LOD   1, RemoveSegmentsFrame::Next
    INC   Sib::SORT
    LOD   1, RemoveSegmentsFrame::After
    STO

    ; IF Before = NIL THEN
    LOD   1, RemoveSegmentsFrame::Before
    LDCN
    NFJ   ThenBefore
    UJPL  ElseBefore

    ThenBefore:
    ; List := Next
    LOD   1, RemoveSegmentsFrame::Next
    STR   1, RemoveSegmentsFrame::List
    UJPL  Exit

    ElseBefore:
    ; Before^.SORT := Next
    LOD   1, RemoveSegmentsFrame::Before
    INC   Sib::SORT
    LOD   1, RemoveSegmentsFrame::Next
    STO

    Exit:
    RPU   0
.endproc

;; Takes segments out of the pool until the others fit: the least used ones first, and of these the longest.
.proc RemoveSegments
    ; PROCEDURE RemoveSegments(Room: INTEGER; Needed: ^INTEGER)
    .using RemoveSegmentsFrame

    ProcedureHeader Exit, 8

    ; List := NIL
    LDCN
    STL   List

    ; Next := FirstInPool
    LDO   KernelData::FirstInPool
    STL   Next

    ; Total := 0
    LDCI  0
    STL   Total

    RepeatNext:
    ; Info := Next
    LDL   Next
    STL   Info

    ; Links := @Info^.PREVIOUS
    LDL   Info
    INC   Sib::PREVIOUS
    STL   Links

    ; IF Info^.RESIDENCY = 0 THEN
    LDL   Info
    IND   Sib::RESIDENCY
    LDCI  0
    NFJ   ThenResidency
    UJPL  EndResidency

    ThenResidency:
    ; Total := Total + Info^.LENGTH
    LDL   Total
    LDL   Info
    IND   Sib::LENGTH
    ADI
    STL   Total

    ; After := List
    LDL   List
    STL   After

    ; Before := NIL
    LDCN
    STL   Before

    ; IsSearching := TRUE
    LDCI  1
    STL   IsSearching

    WhileAfter:
    ; WHILE (After <> NIL) AND IsSearching DO
    LDL   After
    LDCN
    NEQI
    LDL   IsSearching
    LAND
    FJPL  EndAfter

    ; IF (After^.ACTIVITY > Info^.ACTIVITY) OR ((After^.ACTIVITY = Info^.ACTIVITY) AND (After^.LENGTH < Info^.LENGTH))
    ;   THEN
    LDL   After
    IND   Sib::ACTIVITY
    LDL   Info
    IND   Sib::ACTIVITY
    LEQI
    BNOT
    LDL   After
    IND   Sib::ACTIVITY
    LDL   Info
    IND   Sib::ACTIVITY
    EQUI
    LDL   After
    IND   Sib::LENGTH
    LDL   Info
    IND   Sib::LENGTH
    GEQI
    BNOT
    LAND
    LOR
    FJPL  ElseActivity

    ; InsertInList
    CLP   Kernel::INSERT_IN_LIST
    UJPL  EndActivity

    ElseActivity:
    ; Before := After
    LDL   After
    STL   Before

    ; After := After^.SORT
    LDL   After
    IND   Sib::SORT
    STL   After

    EndActivity:
    UJPL  WhileAfter

    EndAfter:
    ; IF IsSearching THEN
    LDL   IsSearching
    FJPL  EndResidency

    ; InsertInList
    CLP   Kernel::INSERT_IN_LIST

    EndResidency:
    ; Next := Links^.NEXT
    LDL   Links
    IND   PoolLinks::NEXT
    STL   Next

    ; UNTIL Next = FirstInPool
    LDL   Next
    LDO   KernelData::FirstInPool
    NFJ   ThenNext
    UJPL  RepeatNext

    ThenNext:
    ; IF Total < (Needed^ - Room) THEN
    LDL   Total
    LDL   Needed
    IND   0
    LDL   Room
    SBI
    GEQI
    FJP   ThenTotal
    UJPL  EndTotal

    ThenTotal:
    ; NoRoom := TRUE
    LDCI  1
    SRO   KernelData::NoRoom

    ; IF Shared^.FAULT.MESSAGE.TYPE = SEGMENT_FAULT THEN
    LDO   KernelData::Shared
    IND   Syscom::FAULT + FaultSemaphore::MESSAGE + FaultMessage::TYPE
    LDCI  ExecutionError::SEGMENT_FAULT
    NFJ   ThenType
    UJPL  ElseType

    ThenType:
    ; Exit(Kernel::LoadSegment)
    LDCI  KERNEL
    LDCI  Kernel::LOAD_SEGMENT
    LDCI  0
    CXG   KERNEL, Kernel::EXIT
    UJPL  EndTotal

    ElseType:
    ; Exit(Kernel::MoveSegments)
    LDCI  KERNEL
    LDCI  Kernel::MOVE_SEGMENTS
    LDCI  0
    CXG   KERNEL, Kernel::EXIT

    EndTotal:
    ; After := List
    LDL   List
    STL   After

    ; List := List^.SORT
    LDL   List
    IND   Sib::SORT
    STL   List

    ; Info := After
    LDL   After
    STL   Info

    ; Links := @Info^.PREVIOUS
    LDL   Info
    INC   Sib::PREVIOUS
    STL   Links

    ; IF FirstInPool = After THEN
    LDO   KernelData::FirstInPool
    LDL   After
    NFJ   ThenFirstInPool
    UJPL  EndFirstInPool

    ThenFirstInPool:
    ; FirstInPool := Links^.NEXT
    LDL   Links
    IND   PoolLinks::NEXT
    SRO   KernelData::FirstInPool

    EndFirstInPool:
    ; Info^.LINKS := Info^.LINKS - 1
    LDL   Info
    INC   Sib::LINKS
    LDL   Info
    IND   Sib::LINKS
    DECI
    STO

    ; Links^.NEXT^.PREVIOUS := Links^.PREVIOUS
    LDL   Links
    IND   PoolLinks::NEXT
    INC   Sib::PREVIOUS
    LDL   Links
    IND   PoolLinks::PREVIOUS
    STO

    ; Links^.PREVIOUS^.NEXT := Links^.NEXT
    LDL   Links
    IND   PoolLinks::PREVIOUS
    INC   Sib::NEXT
    LDL   Links
    IND   PoolLinks::NEXT
    STO

    ; Links^.PREVIOUS := NIL
    LDL   Links
    LDCN
    STO

    ; Links^.NEXT := NIL
    LDL   Links
    INC   PoolLinks::NEXT
    LDCN
    STO

    ; Needed^ := Needed^ - Info^.LENGTH
    LDL   Needed
    LDL   Needed
    IND   0
    LDL   Info
    IND   Sib::LENGTH
    SBI
    STO

    ; Info^.BASE := NIL
    LDL   Info
    LDCN
    STO

    ; UNTIL Room >= Needed^
    LDL   Room
    LDL   Needed
    IND   0
    GEQI
    FJPL  EndTotal

    Exit:
    RPU   10
.endproc

    .byte $00                  ; not used

;; Makes room for a segment, the stack or the heap: takes segments out of the pool, and moves the others. The room that
;; is left goes to the heap for a third, and to the stack for the rest. The segments that move down are moved first,
;; from the lowest one up, and then the others from the highest one down.
.proc MoveSegments
    ; PROCEDURE MoveSegments(StackWords: INTEGER; SegmentWords: INTEGER; Place: ^WORD)
    StackWords = 19    ; INTEGER: the words that the stack needs
    SegmentWords = 18  ; INTEGER: the words for a segment
    Place = 17         ; ^WORD: the address after the last segment
    FirstUp = 1        ; ^Sib: the last one found that has to move up
    Next = 2           ; ^Sib: the next segment
    Base = 3           ; WORD: the pool's new lower end
    Limit = 4          ; WORD: the highest address for the pool
    Room = 5           ; INTEGER: the words between the heap and the stack
    Needed = 6         ; INTEGER: the words that the pool needs
    Rec = 7            ; Erec: an E_Rec for the interpreter
    Task = 12          ; ^Tib: the main task
    HeapNow = 13       ; ^HeapState: the heap
    Mark = 14          ; ^HeapMark: the last mark, not used
    Info = 15          ; ^Sib: the segment
    Links = 16         ; ^PoolLinks: its place in the pool

    ProcedureHeader Exit, 16

    ; Task := MainTask
    LDO   KernelData::MainTask
    STL   Task

    ; HeapNow := @Heap
    LAO   KernelData::Heap
    STL   HeapNow

    ; Mark := HeapNow^.MARK
    LDL   HeapNow
    IND   HeapState::MARK
    STL   Mark

    ; Limit := Above(Task^.STACK, (-StackWords) - 40)
    LDCI  0
    LDL   Task
    INC   Tib::STACK
    LDL   StackWords
    NGI
    LDCI  40
    SBI
    CGP   Kernel::ABOVE
    STL   Limit

    ; Needed := WordsBetween(Task^.STACK_LOW, PoolBase) + SegmentWords
    LDCI  0
    LDL   Task
    INC   Tib::STACK_LOW
    LAO   KernelData::PoolBase
    CGP   Kernel::WORDS_BETWEEN
    LDL   SegmentWords
    ADI
    STL   Needed

    ; Room := WordsBetween(Limit, HeapNow^.TOP)
    LDCI  0
    LLA   Limit
    LDL   HeapNow
    INC   HeapState::TOP
    CGP   Kernel::WORDS_BETWEEN
    STL   Room

    ; IF Room < Needed THEN
    LDL   Room
    LDL   Needed
    GEQI
    FJP   ThenRoom
    UJPL  EndRoom

    ThenRoom:
    ; RemoveSegments(Room, Needed)
    LDL   Room
    LLA   Needed
    CGP   Kernel::REMOVE_SEGMENTS

    EndRoom:
    ; Base := Above(HeapNow^.TOP, (Room - Needed) DIV 3)
    LDCI  0
    LDL   HeapNow
    INC   HeapState::TOP
    LDL   Room
    LDL   Needed
    SBI
    LDCI  3
    DVI
    CGP   Kernel::ABOVE
    STL   Base

    ; Place^ := Base
    LDL   Place
    LLA   Base
    MOV   0, 1

    ; Next := FirstInPool
    LDO   KernelData::FirstInPool
    STL   Next

    ; FirstUp := NIL
    LDCN
    STL   FirstUp

    RepeatNext:
    ; Info := Next
    LDL   Next
    STL   Info

    ; Links := @Info^.PREVIOUS
    LDL   Info
    INC   Sib::PREVIOUS
    STL   Links

    ; Rec.SIB := Next
    LDL   Next
    STL   Rec + Erec::SIB

    ; RELOCSEG(Info^.BASE, Place^ - Info^.BASE, Rec, 0)
    LDL   Info
    IND   Sib::BASE
    LDL   Place
    IND   0
    LDL   Info
    IND   Sib::BASE
    SBI
    LLA   Rec
    LDCI  0
    CXGL  KERNEL, Kernel::RELOCSEG

    ; IF IsAbove(Place, Info) THEN
    LDCI  0
    LDL   Place
    LDL   Info
    CGP   Kernel::IS_ABOVE
    FJPL  ElseIsAbove

    ; FirstUp := Next
    LDL   Next
    STL   FirstUp

    ; Links^.SORT := Place^
    LDL   Links
    INC   PoolLinks::SORT
    LDL   Place
    MOV   0, 1
    UJPL  EndIsAbove

    ElseIsAbove:
    ; MOVELEFT(Info^.BASE, 0, Place^, 0, Info^.LENGTH * 2)
    LDL   Info
    IND   Sib::BASE
    LDCI  0
    LDL   Place
    IND   0
    LDCI  0
    LDL   Info
    IND   Sib::LENGTH
    LDCI  2
    MPI
    CXG   KERNEL, Kernel::MOVELEFT

    ; Info^.BASE := Place^
    LDL   Info
    LDL   Place
    MOV   0, 1

    EndIsAbove:
    ; Place^ := Above(Place, Info^.LENGTH)
    LDL   Place
    LDCI  0
    LDL   Place
    LDL   Info
    IND   Sib::LENGTH
    CGP   Kernel::ABOVE
    STO

    ; IF Info^.VIDEO_BASE = 0 THEN
    LDL   Info
    IND   Sib::VIDEO_BASE
    LDCI  0
    NFJ   ThenVideoBase
    UJPL  ElseVideoBase

    ThenVideoBase:
    ; Info^.ACTIVITY := Info^.ACTIVITY DIV 4
    LDL   Info
    INC   Sib::ACTIVITY
    LDL   Info
    IND   Sib::ACTIVITY
    LDCI  4
    DVI
    STO
    UJPL  EndVideoBase

    ElseVideoBase:
    ; Info^.ACTIVITY := Info^.ACTIVITY DIV 2
    LDL   Info
    INC   Sib::ACTIVITY
    LDL   Info
    IND   Sib::ACTIVITY
    LDCI  2
    DVI
    STO

    EndVideoBase:
    ; Next := Links^.NEXT
    LDL   Links
    IND   PoolLinks::NEXT
    STL   Next

    ; UNTIL Next = FirstInPool
    LDL   Next
    LDO   KernelData::FirstInPool
    NFJ   ThenNext
    UJPL  RepeatNext

    ThenNext:
    ; IF FirstUp <> NIL THEN
    LDL   FirstUp
    LDCN
    EFJ   RepeatFirstUp
    UJPL  EndFirstUp

    RepeatFirstUp:
    ; Info := FirstUp
    LDL   FirstUp
    STL   Info

    ; Links := @Info^.PREVIOUS
    LDL   Info
    INC   Sib::PREVIOUS
    STL   Links

    ; MOVERIGHT(Info^.BASE, 0, Links^.SORT, 0, Info^.LENGTH * 2)
    LDL   Info
    IND   Sib::BASE
    LDCI  0
    LDL   Links
    IND   PoolLinks::SORT
    LDCI  0
    LDL   Info
    IND   Sib::LENGTH
    LDCI  2
    MPI
    CXG   KERNEL, Kernel::MOVERIGHT

    ; Info^.BASE := Links^.SORT
    LDL   Info
    LDL   Links
    INC   PoolLinks::SORT
    MOV   0, 1

    ; FirstUp := Links^.PREVIOUS
    LDL   Links
    IND   PoolLinks::PREVIOUS
    STL   FirstUp

    ; UNTIL FirstUp = FirstInPool^.PREVIOUS
    LDL   FirstUp
    LDO   KernelData::FirstInPool
    IND   Sib::PREVIOUS
    NFJ   EndFirstUp
    UJPL  RepeatFirstUp

    EndFirstUp:
    ; Task^.STACK_LOW := Place^
    LDL   Task
    INC   Tib::STACK_LOW
    LDL   Place
    MOV   0, 1

    ; PoolBase := Base
    LAO   KernelData::PoolBase
    LLA   Base
    MOV   0, 1

    Exit:
    RPU   19
.endproc

;; Puts a segment into the pool's list, at its upper or lower end.
.proc LinkSegment
    ; PROCEDURE LinkSegment(Info: ^Sib; IsLowest: BOOLEAN)
    Info = 2      ; ^Sib: the segment
    IsLowest = 1  ; BOOLEAN: whether it is at the lower end

    ProcedureHeader Exit, 0

    ; Info^.LINKS := Info^.LINKS + 1
    LDL   Info
    INC   Sib::LINKS
    LDL   Info
    IND   Sib::LINKS
    INCI
    STO

    ; Info^.NEXT := FirstInPool
    LDL   Info
    INC   Sib::NEXT
    LDO   KernelData::FirstInPool
    STO

    ; Info^.PREVIOUS := FirstInPool^.PREVIOUS
    LDL   Info
    INC   Sib::PREVIOUS
    LDO   KernelData::FirstInPool
    IND   Sib::PREVIOUS
    STO

    ; FirstInPool^.PREVIOUS^.NEXT := Info
    LDO   KernelData::FirstInPool
    IND   Sib::PREVIOUS
    INC   Sib::NEXT
    LDL   Info
    STO

    ; FirstInPool^.PREVIOUS := Info
    LDO   KernelData::FirstInPool
    INC   Sib::PREVIOUS
    LDL   Info
    STO

    ; IF IsLowest THEN
    LDL   IsLowest
    FJPL  Exit

    ; FirstInPool := Info
    LDL   Info
    SRO   KernelData::FirstInPool

    Exit:
    RPU   2
.endproc

    .byte $02                  ; not used

;; Handles a segment fault: finds room at an end of the pool, or makes it, and reads the segment.
.proc LoadSegment
    ; PROCEDURE LoadSegment(Rec: ^Erec)
    Rec = 8          ; ^Erec: the segment
    Place = 1        ; WORD: its place
    Task = 2         ; ^Tib: the main task, whose stack is above the pool
    HeapNow = 3      ; ^HeapState: the heap
    Unused = 4       ; ^HeapMark: the last mark, not used
    UnusedPlace = 5  ; WORD: not used
    Called = 6       ; ^Erec: the segment
    Info = 7         ; ^Sib: its Sib

    ProcedureHeader Exit, 7

    ; Task := MainTask
    LDO   KernelData::MainTask
    STL   Task

    ; HeapNow := @Heap
    LAO   KernelData::Heap
    STL   HeapNow

    ; Unused := HeapNow^.MARK
    LDL   HeapNow
    IND   HeapState::MARK
    STL   Unused

    ; UnusedPlace := @Unused^.LAST
    LDL   Unused
    INC   HeapMark::LAST
    STL   UnusedPlace

    ; Called := Rec
    LDL   Rec
    STL   Called

    ; Info := Called^.SIB
    LDL   Called
    IND   Erec::SIB
    STL   Info

    ; IF WordsBetween(Task^.STACK, Task^.STACK_LOW) >= (Info^.LENGTH + 40) THEN
    LDCI  0
    LDL   Task
    INC   Tib::STACK
    LDL   Task
    INC   Tib::STACK_LOW
    CGP   Kernel::WORDS_BETWEEN
    LDL   Info
    IND   Sib::LENGTH
    LDCI  40
    ADI
    GEQI
    FJPL  ElseWordsBetween

    ; Place := Task^.STACK_LOW
    LLA   Place
    LDL   Task
    INC   Tib::STACK_LOW
    MOV   0, 1

    ; Task^.STACK_LOW := Above(Task^.STACK_LOW, Info^.LENGTH)
    LDL   Task
    INC   Tib::STACK_LOW
    LDCI  0
    LDL   Task
    INC   Tib::STACK_LOW
    LDL   Info
    IND   Sib::LENGTH
    CGP   Kernel::ABOVE
    STO

    ; LinkSegment(Called^.SIB, NOT TRUE)
    LDL   Called
    IND   Erec::SIB
    LDCI  1
    LNOT
    CLP   Kernel::LINK_SEGMENT
    UJPL  EndWordsBetween

    ElseWordsBetween:
    ; IF WordsBetween(PoolBase, HeapNow^.TOP) > Info^.LENGTH THEN
    LDCI  0
    LAO   KernelData::PoolBase
    LDL   HeapNow
    INC   HeapState::TOP
    CGP   Kernel::WORDS_BETWEEN
    LDL   Info
    IND   Sib::LENGTH
    LEQI
    FJP   ThenWordsBetween
    UJPL  ElseWordsBetween2

    ThenWordsBetween:
    ; PoolBase := Above(PoolBase, -Info^.LENGTH)
    LAO   KernelData::PoolBase
    LDCI  0
    LAO   KernelData::PoolBase
    LDL   Info
    IND   Sib::LENGTH
    NGI
    CGP   Kernel::ABOVE
    STO

    ; Place := PoolBase
    LLA   Place
    LAO   KernelData::PoolBase
    MOV   0, 1

    ; LinkSegment(Called^.SIB, TRUE)
    LDL   Called
    IND   Erec::SIB
    LDCI  1
    CLP   Kernel::LINK_SEGMENT
    UJPL  EndWordsBetween

    ElseWordsBetween2:
    ; MoveSegments(0, Info^.LENGTH, Place)
    LDCI  0
    LDL   Info
    IND   Sib::LENGTH
    LLA   Place
    CGP   Kernel::MOVE_SEGMENTS

    ; LinkSegment(Called^.SIB, NOT TRUE)
    LDL   Called
    IND   Erec::SIB
    LDCI  1
    LNOT
    CLP   Kernel::LINK_SEGMENT

    ; Task^.STACK_LOW := Above(Task^.STACK_LOW, Info^.LENGTH)
    LDL   Task
    INC   Tib::STACK_LOW
    LDCI  0
    LDL   Task
    INC   Tib::STACK_LOW
    LDL   Info
    IND   Sib::LENGTH
    CGP   Kernel::ABOVE
    STO

    EndWordsBetween:
    ; ReadSegment(Rec, Place)
    LDL   Rec
    LLA   Place
    CGP   Kernel::READ_SEGMENT

    ; Rec^.SIB^.ACTIVITY := 200
    LDL   Rec
    IND   Erec::SIB
    INC   Sib::ACTIVITY
    LDCI  200
    STO

    Exit:
    RPU   8
.endproc

;; Faulthandler: the task that makes room in the memory, one fault after another.
.proc HandleFaults
    ; PROCEDURE HandleFaults(Ready: ^Semaphore)
    Ready = 12     ; ^Semaphore: signaled when the task runs
    Message = 1    ; FaultMessage: the message
    Place = 5      ; WORD: the address after the pool's last segment, not used
    OldResult = 6  ; IoResult: Syscom::IO_RESULT before
    OldBreak = 7   ; BOOLEAN: whether the break key did nothing before
    Info = 8       ; ^Sib: the segment that runs, which has to stay
    Common = 9     ; ^Syscom: <KernelData::Shared>
    Running = 10   ; ^Sib: the same as Info
    Called = 11    ; ^Erec: the segment that has to stay too: a call's, or the current one

    ProcedureHeader Exit, 11

    ; SIGNAL(Ready^)
    LDL   Ready
    SIGNAL

    ; Common := Shared
    LDO   KernelData::Shared
    STL   Common

    RepeatEver:
    ; WAIT(Common^.FAULT.MESSAGE_READY)
    LDL   Common
    INC   Syscom::FAULT + FaultSemaphore::MESSAGE_READY
    WAIT

    ; OldBreak := Common^.MISCELLANEOUS.NO_BREAK
    LDL   Common
    INC   Syscom::MISCELLANEOUS
    LDCI  MiscellaneousFlagsBits::NO_BREAK_WIDTH
    LDCI  MiscellaneousFlagsBits::NO_BREAK_BIT
    LDP
    STL   OldBreak

    ; Common^.MISCELLANEOUS.NO_BREAK := TRUE
    LDL   Common
    INC   Syscom::MISCELLANEOUS
    LDCI  MiscellaneousFlagsBits::NO_BREAK_WIDTH
    LDCI  MiscellaneousFlagsBits::NO_BREAK_BIT
    LDCI  1
    STP

    ; OldResult := Common^.IO_RESULT
    LDL   Common
    IND   Syscom::IO_RESULT
    STL   OldResult

    ; Message := Common^.FAULT.MESSAGE
    LLA   Message
    LDL   Common
    INC   Syscom::FAULT + FaultSemaphore::MESSAGE
    MOV   0, .sizeof(FaultMessage)

    ; IF IsHeapFault THEN
    LDO   KernelData::IsHeapFault
    FJPL  ElseIsHeapFault

    ; Info := Message.TASK^.MARK^.REC^.SIB
    LDL   Message
    IND   Tib::MARK
    IND   Mscw::REC
    IND   Erec::SIB
    STL   Info
    UJPL  EndIsHeapFault

    ElseIsHeapFault:
    ; Info := Message.TASK^.REC^.SIB
    LDL   Message
    IND   Tib::REC
    IND   Erec::SIB
    STL   Info

    EndIsHeapFault:
    ; Running := Info
    LDL   Info
    STL   Running

    ; Running^.RESIDENCY := Running^.RESIDENCY + 1
    LDL   Running
    INC   Sib::RESIDENCY
    LDL   Running
    IND   Sib::RESIDENCY
    INCI
    STO
    LDL   Message + FaultMessage::TYPE
    UJPL  SelectType

    CaseSegmentFault:
    ; LoadSegment(Message.REC)
    LDL   Message + FaultMessage::REC
    CGP   Kernel::LOAD_SEGMENT

    ; IF NoRoom THEN
    LDO   KernelData::NoRoom
    FJPL  EndNoRoom

    ; ExecError(NIL, 0, STACK_OVERFLOW)
    LDCN
    LDCI  0
    LDCI  ExecutionError::STACK_OVERFLOW
    CGP   Kernel::EXEC_ERROR

    EndNoRoom:
    UJPL  EndSelectType

    CaseStackFault:
    ; IF Message.TASK <> MainTask THEN
    LDL   Message
    LDO   KernelData::MainTask
    EFJ   ThenTask
    UJPL  ElseTask

    ThenTask:
    ; NoRoom := TRUE
    LDCI  1
    SRO   KernelData::NoRoom

    ; ExecError(NIL, 0, STACK_OVERFLOW)
    LDCN
    LDCI  0
    LDCI  ExecutionError::STACK_OVERFLOW
    CGP   Kernel::EXEC_ERROR
    UJPL  EndTask

    ElseTask:
    ; Called := Message.REC
    LDL   Message + FaultMessage::REC
    STL   Called

    ; Called^.SIB^.RESIDENCY := Called^.SIB^.RESIDENCY + 1
    LDL   Called
    IND   Erec::SIB
    INC   Sib::RESIDENCY
    LDL   Called
    IND   Erec::SIB
    IND   Sib::RESIDENCY
    INCI
    STO

    ; MoveSegments(Message.WORDS, 0, Place)
    LDL   Message + FaultMessage::WORDS
    LDCI  0
    LLA   Place
    CGP   Kernel::MOVE_SEGMENTS

    ; Called^.SIB^.RESIDENCY := Called^.SIB^.RESIDENCY - 1
    LDL   Called
    IND   Erec::SIB
    INC   Sib::RESIDENCY
    LDL   Called
    IND   Erec::SIB
    IND   Sib::RESIDENCY
    DECI
    STO

    ; IF NoRoom THEN
    LDO   KernelData::NoRoom
    FJPL  EndTask

    ; ExecError(NIL, 0, STACK_OVERFLOW)
    LDCN
    LDCI  0
    LDCI  ExecutionError::STACK_OVERFLOW
    CGP   Kernel::EXEC_ERROR

    EndTask:
    UJPL  EndSelectType

    CaseHeapFault:
    ; MoveSegments(0, 0, Place)
    LDCI  0
    LDCI  0
    LLA   Place
    CGP   Kernel::MOVE_SEGMENTS
    UJPL  EndSelectType

    SelectType:
    ; CASE Message.TYPE OF
    XJP   HandleFaultsCases

    EndSelectType:
    ; Running^.RESIDENCY := Running^.RESIDENCY - 1
    LDL   Running
    INC   Sib::RESIDENCY
    LDL   Running
    IND   Sib::RESIDENCY
    DECI
    STO

    ; Common^.IO_RESULT := OldResult
    LDL   Common
    LDL   OldResult
    STO

    ; Common^.MISCELLANEOUS.NO_BREAK := OldBreak
    LDL   Common
    INC   Syscom::MISCELLANEOUS
    LDCI  MiscellaneousFlagsBits::NO_BREAK_WIDTH
    LDCI  MiscellaneousFlagsBits::NO_BREAK_BIT
    LDL   OldBreak
    STP

    ; UNTIL FALSE
    LDCI  0
    FJPL  RepeatEver

    Exit:
    ; EndProcess
    CXG   CONCURRE, Concurrency::END_PROCESS
    RPU   12
.endproc

;; The task that runs when no other one can, with the lowest priority: all wait for one another.
.proc RunIdle
    ; PROCEDURE RunIdle(Ready: ^Semaphore)
    Ready = 8  ; ^Semaphore: signaled when the task runs

    ProcedureHeader Exit, 7

    ; SIGNAL(Ready^)
    LDL   Ready
    SIGNAL

    ; WriteLine('')
    LCO   RunIdleText
    LDCI  Register::REC
    LPR
    CGP   Kernel::WRITE_LINE

    ; WriteLine('waiting:')
    LCO   WaitingText
    LDCI  Register::REC
    LPR
    CGP   Kernel::WRITE_LINE

    RepeatEver:
    ; UNTIL FALSE
    LDCI  0
    FJPL  RepeatEver

    Exit:
    ; EndProcess
    CXG   CONCURRE, Concurrency::END_PROCESS
    RPU   8
.endproc

    .byte $03                  ; not used

;; Exchanges the bytes of a word.
.proc SwapWord
    ; PROCEDURE SwapWord(Word: ^WORD)
    Word = 3   ; ^WORD: the word
    Value = 1  ; ARRAY[2] OF CHAR: its value
    First = 2  ; CHAR: its first byte

    ProcedureHeader Exit, 2

    ; Value := Word^
    LDL   Word
    IND   0
    STL   Value

    ; First := Value[0]
    LLA   Value
    LDCI  0
    LDB
    STL   First

    ; Value[0] := Value[1]
    LLA   Value
    LDCI  0
    LLA   Value
    LDCI  1
    LDB
    STB

    ; Value[1] := First
    LLA   Value
    LDCI  1
    LDL   First
    STB

    ; Word^ := Value
    LDL   Word
    LDL   Value
    STO

    Exit:
    RPU   3
.endproc

;; Puts the bytes of a segment's words in order when they were written the other way: the dictionary, the relocation
;; lists and the reals. Constants and case tables are the interpreter's work.
.proc SwapSegment
    ; PROCEDURE SwapSegment(PlaceSource: ^WORD)
    PlaceSource = 14  ; ^WORD: the address of the segment's address
    Reals = 1         ; INTEGER: the place of the reals, from the constants
    Place = 2         ; INTEGER: the constants' place
    List = 3          ; INTEGER: the place in the relocation lists
    Next = 4          ; INTEGER: the place in a list
    Count = 5         ; INTEGER: the procedures still to do
    Procedure = 6     ; INTEGER: the procedure's place
    Unused = 7        ; WORD: not used
    Word = 8          ; INTEGER: the word of the real
    RealSize = 9      ; INTEGER: the words of a real
    RealCount = 10    ; INTEGER: the reals still to do
    IsLast = 11       ; BOOLEAN: the real's last word
    Entries = 12      ; INTEGER: the entries of a relocation list
    Segment = 13      ; ^ARRAY[1] OF INTEGER: the segment

    ProcedureHeader Exit, 13

    ; Segment := PlaceSource^
    LLA   Segment
    LDL   PlaceSource
    MOV   0, 1

    ; IF Segment^[6] <> 1 THEN
    LDL   Segment
    LDCI  6
    IXA   1
    IND   0
    LDCI  1
    NEQI
    FJPL  Exit

    ; SwapWord(Segment^[7])
    LDL   Segment
    LDCI  7
    IXA   1
    CLP   Kernel::SWAP_WORD

    ; Place := Segment^[7]
    LDL   Segment
    LDCI  7
    IXA   1
    IND   0
    STL   Place

    ; IF Place <> 0 THEN
    LDL   Place
    LDCI  0
    EFJ   ThenPlace
    UJPL  EndPlace

    ThenPlace:
    ; SwapWord(Segment^[Place])
    LDL   Segment
    LDL   Place
    IXA   1
    CLP   Kernel::SWAP_WORD

    ; Reals := Segment^[Place]
    LDL   Segment
    LDL   Place
    IXA   1
    IND   0
    STL   Reals

    ; IF Reals <> 0 THEN
    LDL   Reals
    LDCI  0
    EFJ   ThenPlace2
    UJPL  EndPlace

    ThenPlace2:
    ; SwapWord(Segment^[Place + Reals])
    LDL   Segment
    LDL   Place
    LDL   Reals
    ADI
    IXA   1
    CLP   Kernel::SWAP_WORD

    ; RealCount := Segment^[Place + Reals]
    LDL   Segment
    LDL   Place
    LDL   Reals
    ADI
    IXA   1
    IND   0
    STL   RealCount

    ; SwapWord(Segment^[8])
    LDL   Segment
    LDCI  8
    IXA   1
    CLP   Kernel::SWAP_WORD

    ; RealSize := Segment^[8]
    LDL   Segment
    LDCI  8
    IXA   1
    IND   0
    STL   RealSize

    ; Word := 0
    LDCI  0
    STL   Word

    ; Next := 1
    LDCI  1
    STL   Next

    WhileRealCount:
    ; WHILE RealCount > 0 DO
    LDL   RealCount
    LDCI  0
    LEQI
    FJP   ThenPlace3
    UJPL  EndPlace

    ThenPlace3:
    ; IsLast := FALSE
    LDCI  0
    STL   IsLast

    ; Next := Next + Word
    LDL   Next
    LDL   Word
    ADI
    STL   Next

    ; Word := 0
    LDCI  0
    STL   Word

    RepeatIsLast:
    ; SwapWord(Segment^[((Place + Reals) + Word) + Next])
    LDL   Segment
    LDL   Place
    LDL   Reals
    ADI
    LDL   Word
    ADI
    LDL   Next
    ADI
    IXA   1
    CLP   Kernel::SWAP_WORD

    ; IF Word >= 2 THEN
    LDL   Word
    LDCI  2
    GEQI
    FJPL  EndWord

    ; IsLast := ((RealSize = 2) OR (Segment^[((Place + Reals) + Word) + Next] < 0)) OR (Word = 5)
    LDL   RealSize
    LDCI  2
    EQUI
    LDL   Segment
    LDL   Place
    LDL   Reals
    ADI
    LDL   Word
    ADI
    LDL   Next
    ADI
    IXA   1
    IND   0
    LDCI  0
    GEQI
    BNOT
    LOR
    LDL   Word
    LDCI  5
    EQUI
    LOR
    STL   IsLast

    EndWord:
    ; Word := Word + 1
    LDL   Word
    INCI
    STL   Word

    ; UNTIL IsLast
    LDL   IsLast
    FJPL  RepeatIsLast

    ; RealCount := RealCount - 1
    LDL   RealCount
    DECI
    STL   RealCount
    UJPL  WhileRealCount

    EndPlace:
    ; SwapWord(Segment^[0])
    LDL   Segment
    LDCI  0
    IXA   1
    CLP   Kernel::SWAP_WORD

    ; Next := Segment^[0]
    LDL   Segment
    LDCI  0
    IXA   1
    IND   0
    STL   Next

    ; SwapWord(Segment^[Next])
    LDL   Segment
    LDL   Next
    IXA   1
    CLP   Kernel::SWAP_WORD

    ; Count := Segment^[Next]
    LDL   Segment
    LDL   Next
    IXA   1
    IND   0
    STL   Count

    WhileCount:
    ; WHILE Count > 0 DO
    LDL   Count
    LDCI  0
    LEQI
    FJP   ThenCount
    UJPL  EndCount

    ThenCount:
    ; Next := Next - 1
    LDL   Next
    DECI
    STL   Next

    ; SwapWord(Segment^[Next])
    LDL   Segment
    LDL   Next
    IXA   1
    CLP   Kernel::SWAP_WORD

    ; Procedure := Segment^[Next]
    LDL   Segment
    LDL   Next
    IXA   1
    IND   0
    STL   Procedure

    ; IF Procedure <> 0 THEN
    LDL   Procedure
    LDCI  0
    EFJ   ThenProcedure
    UJPL  EndProcedure

    ThenProcedure:
    ; SwapWord(Segment^[Procedure])
    LDL   Segment
    LDL   Procedure
    IXA   1
    CLP   Kernel::SWAP_WORD

    ; SwapWord(Segment^[Procedure - 1])
    LDL   Segment
    LDL   Procedure
    DECI
    IXA   1
    CLP   Kernel::SWAP_WORD

    EndProcedure:
    ; Count := Count - 1
    LDL   Count
    DECI
    STL   Count
    UJPL  WhileCount

    EndCount:
    ; SwapWord(Segment^[1])
    LDL   Segment
    LDCI  1
    IXA   1
    CLP   Kernel::SWAP_WORD

    ; List := Segment^[1]
    LDL   Segment
    LDCI  1
    IXA   1
    IND   0
    STL   List

    ; IF List <> 0 THEN
    LDL   List
    LDCI  0
    EFJ   WhileSegment
    UJPL  Exit

    WhileSegment:
    ; WHILE Segment^[List] <> 0 DO
    LDL   Segment
    LDL   List
    IXA   1
    IND   0
    LDCI  0
    EFJ   GoOn
    UJPL  Exit

    GoOn:
    ; SwapWord(Segment^[List])
    LDL   Segment
    LDL   List
    IXA   1
    CLP   Kernel::SWAP_WORD

    ; SwapWord(Segment^[List - 1])
    LDL   Segment
    LDL   List
    DECI
    IXA   1
    CLP   Kernel::SWAP_WORD

    ; List := List - 2
    LDL   List
    LDCI  2
    SBI
    STL   List

    ; FOR Next := 1 TO Segment^[List + 1] DO
    LDCI  1
    LDL   Segment
    LDL   List
    INCI
    IXA   1
    IND   0
    STL   Entries
    STL   Next

    WhileNext:
    LDL   Next
    LDL   Entries
    LEQI
    FJPL  EndNext

    ; SwapWord(Segment^[List])
    LDL   Segment
    LDL   List
    IXA   1
    CLP   Kernel::SWAP_WORD

    ; List := List - 1
    LDL   List
    DECI
    STL   List

    ; The next one.
    LDL   Next
    INCI
    STL   Next
    UJPL  WhileNext

    EndNext:
    UJPL  WhileSegment

    Exit:
    RPU   14
.endproc

    .byte $00                  ; not used

;; Writes a line on the console, without the files, after it threw away the keys that wait.
.proc WriteLine
    ; PROCEDURE WriteLine(TextPlace: WORD)
    TextPlace = 43  ; WORD: the text
    TextRec = 42    ; WORD: the text's segment
    Text = 1        ; STRING[80]: the text

    ProcedureHeader Exit, 41

    ; Text := the parameter
    LLA   Text
    LLA   TextRec
    CSP   80

    ; UNITCLEAR(1)
    LDCI  1
    CXG   KERNEL, Kernel::UNITCLEAR

    ; UNITWRITE(1, Text, 1, LENGTH(Text), 0, 0)
    LDCI  1
    LLA   Text
    LDCI  1
    LLA   Text
    LDCI  0
    LDB
    LDCI  0
    LDCI  0
    CXG   KERNEL, Kernel::UNITWRITE

    ; Text[1] := RETURN
    LLA   Text
    LDCI  1
    LDCI  Character::RETURN
    STB

    ; UNITWRITE(1, Text, 1, 1, 0, 0)
    LDCI  1
    LLA   Text
    LDCI  1
    LDCI  1
    LDCI  0
    LDCI  0
    CXG   KERNEL, Kernel::UNITWRITE

    Exit:
    RPU   43
.endproc

;; The address some words above another.
.proc Above
    ; FUNCTION Above(FromSource: ^WORD; Words: INTEGER): WORD
    FromSource = 4  ; ^WORD: the address of the address
    Words = 3       ; INTEGER: the words, or below 0 for words below it
    Result = 5      ; WORD: the address
    Sum = 1         ; WORD: the result
    From = 2        ; ^ARRAY[1] OF INTEGER: the address

    ProcedureHeader Exit, 2

    ; From := FromSource^
    LLA   From
    LDL   FromSource
    MOV   0, 1

    ; Sum := @From^[Words]
    LLA   Sum
    LDL   From
    LDL   Words
    IXA   1
    STO

    ; Result := Sum
    LDL   Sum
    STL   Result

    Exit:
    RPU   4
.endproc

    .byte $00                  ; not used

;; The words from one address up to another.
.proc WordsBetween
    ; FUNCTION WordsBetween(HighSource: ^WORD; LowSource: ^WORD): INTEGER
    HighSource = 5  ; ^WORD: the address of the upper address
    LowSource = 4   ; ^WORD: the address of the lower address
    Result = 6      ; INTEGER: the words
    Words = 1       ; INTEGER: the words
    Low = 2         ; WORD: the lower address
    High = 3        ; WORD: the upper address

    ProcedureHeader Exit, 3

    ; High := HighSource^
    LLA   High
    LDL   HighSource
    MOV   0, 1

    ; Low := LowSource^
    LLA   Low
    LDL   LowSource
    MOV   0, 1

    ; Words := (High - Low) DIV (@0^[1])
    LLA   Words
    LDL   High
    LDL   Low
    SBI
    LDCI  0
    LDCI  1
    IXA   1
    DVI
    STO

    ; IF (Words < 0) AND IsNotBelow(High, Low) THEN
    LDL   Words
    LDCI  0
    GEQI
    BNOT
    LDCI  0
    LLA   High
    LLA   Low
    CGP   Kernel::IS_NOT_BELOW
    LAND
    FJPL  EndWords

    ; Words := (Words + 32767) + 1
    LDL   Words
    LDCI  32767
    ADI
    INCI
    STL   Words

    EndWords:
    ; Result := Words
    LDL   Words
    STL   Result

    Exit:
    RPU   5
.endproc

    .byte $00, $05             ; not used

;; Whether an address is below another.
.proc IsBelow
    ; FUNCTION IsBelow(FirstSource: ^WORD; SecondSource: ^WORD): BOOLEAN
    FirstSource = 5   ; ^WORD: the address of the address
    SecondSource = 4  ; ^WORD: the address of the other
    Result = 6        ; BOOLEAN: whether it is below
    Holds = 1         ; BOOLEAN: the result
    Second = 2        ; WORD: the other address
    First = 3         ; WORD: the address

    ProcedureHeader Exit, 3

    ; First := FirstSource^
    LLA   First
    LDL   FirstSource
    MOV   0, 1

    ; Second := SecondSource^
    LLA   Second
    LDL   SecondSource
    MOV   0, 1

    ; Holds := (First < Second) AND 1
    LLA   Holds
    LDL   First
    LDL   Second
    GEUSW
    LNOT
    LDCI  1
    LAND
    STO

    ; Result := Holds
    LDL   Holds
    STL   Result

    Exit:
    RPU   5
.endproc

;; Whether an address is above another.
.proc IsAbove
    ; FUNCTION IsAbove(FirstSource: ^WORD; SecondSource: ^WORD): BOOLEAN
    FirstSource = 5   ; ^WORD: the address of the address
    SecondSource = 4  ; ^WORD: the address of the other
    Result = 6        ; BOOLEAN: whether it is above
    Holds = 1         ; BOOLEAN: the result
    Second = 2        ; WORD: the other address
    First = 3         ; WORD: the address

    ProcedureHeader Exit, 3

    ; First := FirstSource^
    LLA   First
    LDL   FirstSource
    MOV   0, 1

    ; Second := SecondSource^
    LLA   Second
    LDL   SecondSource
    MOV   0, 1

    ; Holds := (First > Second) AND 1
    LLA   Holds
    LDL   First
    LDL   Second
    LEUSW
    LNOT
    LDCI  1
    LAND
    STO

    ; Result := Holds
    LDL   Holds
    STL   Result

    Exit:
    RPU   5
.endproc

;; Whether an address is at or above another.
.proc IsNotBelow
    ; FUNCTION IsNotBelow(FirstSource: ^WORD; SecondSource: ^WORD): BOOLEAN
    FirstSource = 5   ; ^WORD: the address of the address
    SecondSource = 4  ; ^WORD: the address of the other
    Result = 6        ; BOOLEAN: whether it is at or above
    Holds = 1         ; BOOLEAN: the result
    Second = 2        ; WORD: the other address
    First = 3         ; WORD: the address

    ProcedureHeader Exit, 3

    ; First := FirstSource^
    LLA   First
    LDL   FirstSource
    MOV   0, 1

    ; Second := SecondSource^
    LLA   Second
    LDL   SecondSource
    MOV   0, 1

    ; Holds := First >= Second
    LLA   Holds
    LDL   First
    LDL   Second
    GEUSW
    STO

    ; Result := Holds
    LDL   Holds
    STL   Result

    Exit:
    RPU   5
.endproc

    .byte $00                  ; not used

;; Writes a number in six places on SYSTERM, without the files.
.proc WriteNumber
    ; PROCEDURE WriteNumber(Number: INTEGER)
    Number = 10    ; INTEGER: the number
    Unused = 1     ; WORD: not used
    IsLeading = 2  ; BOOLEAN: no digit was written yet
    Power = 3      ; INTEGER: the power of ten
    Digit = 4      ; INTEGER: the digit
    Place = 5      ; INTEGER: the digit's place
    Text = 6       ; STRING[6]: the text

    ProcedureHeader Exit, 9

    ; Text := '      '
    LLA   Text
    LCO   WriteNumberText
    ASTR  1, 6

    ; Place := 1
    LDCI  1
    STL   Place

    ; IF Number < 0 THEN
    LDL   Number
    LDCI  0
    GEQI
    FJP   ThenNumber
    UJPL  EndNumber

    ThenNumber:
    ; Text[1] := '-'
    LLA   Text
    LDCI  1
    LDCI  '-'
    STB

    ; Place := 2
    LDCI  2
    STL   Place

    ; Number := -Number
    LDL   Number
    NGI
    STL   Number

    EndNumber:
    ; Power := 10000
    LDCI  10000
    STL   Power

    ; IsLeading := TRUE
    LDCI  1
    STL   IsLeading

    RepeatPower:
    ; Digit := Number DIV Power
    LDL   Number
    LDL   Power
    DVI
    STL   Digit

    ; IF ((NOT IsLeading) OR (Power = 1)) OR (Digit <> 0) THEN
    LDL   IsLeading
    LNOT
    LDL   Power
    LDCI  1
    EQUI
    LOR
    LDL   Digit
    LDCI  0
    NEQI
    LOR
    FJPL  EndIsLeading

    ; IF Digit <> 0 THEN
    LDL   Digit
    LDCI  0
    EFJ   ThenDigit
    UJPL  EndDigit

    ThenDigit:
    ; IsLeading := FALSE
    LDCI  0
    STL   IsLeading

    EndDigit:
    ; Text[Place] := Digit + 48
    LLA   Text
    LDL   Place
    LDL   Digit
    LDCI  48
    ADI
    STB

    ; Place := Place + 1
    LDL   Place
    INCI
    STL   Place

    EndIsLeading:
    ; Number := Number MOD Power
    LDL   Number
    LDL   Power
    MODI
    STL   Number

    ; Power := Power DIV 10
    LDL   Power
    LDCI  10
    DVI
    STL   Power

    ; UNTIL Power = 0
    LDL   Power
    LDCI  0
    NFJ   ThenPower
    UJPL  RepeatPower

    ThenPower:
    ; UNITWRITE(2, Text, 1, 6, 0, 0)
    LDCI  2
    LLA   Text
    LDCI  1
    LDCI  6
    LDCI  0
    LDCI  0
    CXG   KERNEL, Kernel::UNITWRITE

    Exit:
    RPU   10
.endproc

;; Writes a text on SYSTERM, without the files.
.proc WriteText
    ; PROCEDURE WriteText(TextPlace: WORD)
    TextPlace = 43  ; WORD: the text
    TextRec = 42    ; WORD: the text's segment
    Text = 1        ; STRING[80]: the text

    ProcedureHeader Exit, 41

    ; Text := the parameter
    LLA   Text
    LLA   TextRec
    CSP   80

    ; UNITWRITE(2, Text, 1, LENGTH(Text), 0, 0)
    LDCI  2
    LLA   Text
    LDCI  1
    LLA   Text
    LDCI  0
    LDB
    LDCI  0
    LDCI  0
    CXG   KERNEL, Kernel::UNITWRITE

    Exit:
    RPU   43
.endproc

    .byte $00                  ; not used

;; Waits for the space bar or the escape key.
.proc AskToContinue
    ; FUNCTION AskToContinue(Clear: BOOLEAN): BOOLEAN
    Clear = 2   ; BOOLEAN: whether to throw away the keys that wait first, which <WriteLine> does too
    Result = 3  ; BOOLEAN: whether it was escape
    Key = 1     ; ARRAY[2] OF CHAR: the key

    ProcedureHeader Exit, 1

    ; IF Clear THEN
    LDL   Clear
    FJPL  EndClear

    ; UNITCLEAR(1)
    LDCI  1
    CXG   KERNEL, Kernel::UNITCLEAR

    EndClear:
    ; WriteLine('')
    LCO   AskToContinueText
    LDCI  Register::REC
    LPR
    CGP   Kernel::WRITE_LINE

    ; WriteText('Type <space> to continue')
    LCO   TypeSpaceToContinueText
    LDCI  Register::REC
    LPR
    CGP   Kernel::WRITE_TEXT

    RepeatKey:
    ; UNITREAD(1, Key, 0, 1, 0, 0)
    LDCI  1
    LLA   Key
    LDCI  0
    LDCI  1
    LDCI  0
    LDCI  0
    CXG   KERNEL, Kernel::UNITREAD

    ; UNTIL Key[0] IN [Shared^.KEYS.WORD7.ESCAPE, ' ']
    LLA   Key
    LDCI  0
    LDB
    LDO   KernelData::Shared
    INC   Syscom::KEYS + KeyControl::WORD7
    LDCI  KeyWord7Bits::ESCAPE_WIDTH
    LDCI  KeyWord7Bits::ESCAPE_BIT
    LDP
    DUP1
    SRS
    LDC   AskToContinueSet, 3
    LDCI  3
    UNI
    INN
    FJPL  RepeatKey

    ; Result := Key[0] <> ' '
    LLA   Key
    LDCI  0
    LDB
    LDCI  ' '
    NEQI
    STL   Result

    Exit:
    RPU   2
.endproc

;; Asks for a volume, waits, and notes that the unit has to be checked from now on.
.proc AskForVolume
    ; PROCEDURE AskForVolume(NamePlace: WORD; Unit: INTEGER)
    NamePlace = 8  ; WORD: the volume's name
    NameRec = 7    ; WORD: the name's segment
    Unit = 6       ; INTEGER: the unit
    IsEscape = 1   ; BOOLEAN: not used
    Name = 2       ; STRING[7]: the volume's name

    ProcedureHeader Exit, 5

    ; Name := the parameter
    LLA   Name
    LLA   NameRec
    CSP   7

    ; WriteLine('')
    LCO   AskForVolumeText
    LDCI  Register::REC
    LPR
    CGP   Kernel::WRITE_LINE

    ; WriteText('Put ')
    LCO   PutText
    LDCI  Register::REC
    LPR
    CGP   Kernel::WRITE_TEXT

    ; WriteText(Name)
    LLA   Name
    LDCN
    CGP   Kernel::WRITE_TEXT

    ; WriteText(' in unit ')
    LCO   InUnitText
    LDCI  Register::REC
    LPR
    CGP   Kernel::WRITE_TEXT

    ; WriteNumber(Unit)
    LDL   Unit
    CGP   Kernel::WRITE_NUMBER

    ; IsEscape := AskToContinue(TRUE)
    LDCI  0
    LDCI  1
    CGP   Kernel::ASK_TO_CONTINUE
    STL   IsEscape

    ; ChangedUnits := ChangedUnits + [Unit]
    LAO   KernelData::ChangedUnits
    LAO   KernelData::ChangedUnits
    LDM   3
    LDCI  3
    LDL   Unit
    DUP1
    SRS
    UNI
    ADJ   3
    STM   3

    Exit:
    RPU   8
.endproc

;; Checks that a unit still has its volume, and asks for the volume until it is there.
.proc CheckVolume
    ; PROCEDURE CheckVolume(NamePlace: WORD; Unit: INTEGER)
    NamePlace = 23  ; WORD: the volume's name
    NameRec = 22    ; WORD: the name's segment
    Unit = 21       ; INTEGER: the unit
    Unused = 1      ; WORD: not used
    IsThere = 2     ; BOOLEAN: the volume is there
    Entry = 3       ; VolumeEntry: the disk's own entry
    Info = 16       ; ^UnitEntry: the unit's entry
    Name = 17       ; STRING[7]: the volume's name

    ProcedureHeader Exit, 20

    ; Name := the parameter
    LLA   Name
    LLA   NameRec
    CSP   7

    RepeatIsThere:
    ; UNITREAD(Unit, Entry, 0, 26, 2, 0)
    LDL   Unit
    LLA   Entry
    LDCI  0
    LDCI  26
    LDCI  2
    LDCI  0
    CXG   KERNEL, Kernel::UNITREAD

    ; IsThere := (IORESULT = NO_ERROR) AND (Name = Entry.VOLUME)
    LDCI  0
    CXG   KERNEL, Kernel::IORESULT
    LDCI  IoResult::NO_ERROR
    EQUI
    LLA   Name
    LLA   Entry + VolumeEntry::VOLUME
    EQSTR 0, 0
    LAND
    STL   IsThere

    ; IF IsThere THEN
    LDL   IsThere
    FJPL  ElseIsThere

    ; Info := @Units[Unit]
    LAO   KernelData::Units
    LDL   Unit
    IXA   .sizeof(UnitEntry)
    STL   Info

    ; Info^ := Name
    LDL   Info
    LLA   Name
    ASTR  0, 7

    ; Info^.BLOCKS := Entry.BLOCKS
    LDL   Info
    INC   UnitEntry::BLOCKS
    LDL   Entry + VolumeEntry::BLOCKS
    STO
    UJPL  EndIsThere

    ElseIsThere:
    ; AskForVolume(Name, Unit)
    LLA   Name
    LDCN
    LDL   Unit
    CGP   Kernel::ASK_FOR_VOLUME

    EndIsThere:
    ; UNTIL IsThere
    LDL   IsThere
    FJPL  RepeatIsThere

    Exit:
    RPU   23
.endproc

    .byte $00, $07             ; not used

;; Whether a place in the memory has a segment that was read from the disk. If not, asks for its volume.
.proc CheckSegment
    ; FUNCTION CheckSegment(Info: ^Sib; PlaceSource: ^WORD): BOOLEAN
    Info = 12         ; ^Sib: the segment
    PlaceSource = 11  ; ^WORD: the address of its address
    Result = 13       ; BOOLEAN: whether it is the segment
    Name = 1          ; 4 WORDS: the name in the memory
    Unused = 5        ; WORD: not used
    IsRight = 6       ; BOOLEAN: the result
    Unused2 = 7       ; WORD: not used
    Wanted = 8        ; ^Sib: the segment
    Volume = 9        ; ^SegmentVolume: its volume
    Place = 10        ; ^ARRAY[1] OF INTEGER: its address

    ProcedureHeader Exit, 10

    ; Place := PlaceSource^
    LLA   Place
    LDL   PlaceSource
    MOV   0, 1

    ; Wanted := Info
    LDL   Info
    STL   Wanted

    ; Volume := Wanted^.VOLUME
    LDL   Wanted
    IND   Sib::VOLUME
    STL   Volume

    ; IsRight := IORESULT <> NO_VOLUME
    LDCI  0
    CXG   KERNEL, Kernel::IORESULT
    LDCI  IoResult::NO_VOLUME
    NEQI
    STL   IsRight

    ; MOVELEFT(Place^[2], 0, Name, 0, 8)
    LDL   Place
    LDCI  2
    IXA   1
    LDCI  0
    LLA   Name
    LDCI  0
    LDCI  8
    CXG   KERNEL, Kernel::MOVELEFT

    ; IsRight := IsRight AND (Wanted^.NAME = Name)
    LDL   IsRight
    LDL   Wanted
    INC   Sib::NAME
    LLA   Name
    EQBYT 0, 0, 8
    LAND
    STL   IsRight

    ; IF NOT IsRight THEN
    LDL   IsRight
    FJP   ThenIsRight
    UJPL  EndIsRight

    ThenIsRight:
    ; WriteLine('')
    LCO   CheckSegmentText
    LDCI  Register::REC
    LPR
    CGP   Kernel::WRITE_LINE

    ; WriteText('No Segment ')
    LCO   NoSegmentText
    LDCI  Register::REC
    LPR
    CGP   Kernel::WRITE_TEXT

    ; UNITWRITE(2, Wanted^.NAME, 0, 8, 0, 0)
    LDCI  2
    LDL   Wanted
    INC   Sib::NAME
    LDCI  0
    LDCI  8
    LDCI  0
    LDCI  0
    CXG   KERNEL, Kernel::UNITWRITE

    ; AskForVolume(Volume^.NAME, Volume^.UNIT)
    LDL   Volume
    INC   SegmentVolume::NAME
    LDCN
    LDL   Volume
    IND   SegmentVolume::UNIT
    CGP   Kernel::ASK_FOR_VOLUME

    ; Units[Volume^.UNIT] := Volume^.NAME
    LAO   KernelData::Units
    LDL   Volume
    IND   SegmentVolume::UNIT
    IXA   .sizeof(UnitEntry)
    LDL   Volume
    INC   SegmentVolume::NAME
    ASTR  0, 7

    EndIsRight:
    ; Result := IsRight
    LDL   IsRight
    STL   Result

    Exit:
    RPU   12
.endproc

    .byte $00, $07             ; not used

;; Reads a segment into the memory, and makes it ready to run.
.proc ReadSegment
    ; PROCEDURE ReadSegment(Rec: ^Erec; PlaceSource: WORD)
    Rec = 4          ; ^Erec: the segment
    PlaceSource = 3  ; WORD: the address of its place
    Info = 1         ; ^Sib: its Sib
    Place = 2        ; WORD: its place

    ProcedureHeader Exit, 2

    ; Place := PlaceSource^
    LLA   Place
    LDL   PlaceSource
    MOV   0, 1

    ; Info := Rec^.SIB
    LDL   Rec
    IND   Erec::SIB
    STL   Info

    RepeatCheckSegment:
    ; UNITREAD(Info^.VOLUME^.UNIT, Place, 0, Info^.LENGTH + Info^.LENGTH, Info^.BLOCK, 0)
    LDL   Info
    IND   Sib::VOLUME
    IND   SegmentVolume::UNIT
    LDL   Place
    LDCI  0
    LDL   Info
    IND   Sib::LENGTH
    LDL   Info
    IND   Sib::LENGTH
    ADI
    LDL   Info
    IND   Sib::BLOCK
    LDCI  0
    CXG   KERNEL, Kernel::UNITREAD

    ; UNTIL CheckSegment(Rec^.SIB, Place)
    LDCI  0
    LDL   Rec
    IND   Erec::SIB
    LLA   Place
    CLP   Kernel::CHECK_SEGMENT
    FJPL  RepeatCheckSegment

    ; SwapSegment(Place)
    LLA   Place
    CGP   Kernel::SWAP_SEGMENT

    ; IF IORESULT <> NO_ERROR THEN
    LDCI  0
    CXG   KERNEL, Kernel::IORESULT
    LDCI  IoResult::NO_ERROR
    EFJ   ThenIoresult
    UJPL  EndIoresult

    ThenIoresult:
    ; ExecError(NIL, 0, SYSTEM_IO)
    LDCN
    LDCI  0
    LDCI  ExecutionError::SYSTEM_IO
    CGP   Kernel::EXEC_ERROR

    EndIoresult:
    ; RELOCSEG(Place, Place, Rec, 1)
    LDL   Place
    LDL   Place
    LDL   Rec
    LDCI  1
    CXGL  KERNEL, Kernel::RELOCSEG

    ; Info^.BASE := Place
    LDL   Info
    LLA   Place
    MOV   0, 1

    ; IF UsesReals THEN
    LDO   KernelData::UsesReals
    FJPL  EndUsesReals

    ; ConvertReals(Info)
    LDL   Info
    CXG   REALOPS, RealOps::CONVERT_REALS

    EndUsesReals:
    ; IF HasDebugger THEN
    LDO   KernelData::HasDebugger
    FJPL  Exit

    ; DEBUGGER.3(??)
    CXG   DEBUGGER, 3

    Exit:
    RPU   4
.endproc

;; Reads the characters' patterns into VDP RAM, for the codes from 0 and, if the file has only two blocks,
;; again for the ones from 128.
.proc LoadCharacters
    ; PROCEDURE LoadCharacters(Unit: INTEGER; Blocks: INTEGER)
    Unit = 4     ; INTEGER: the unit
    Blocks = 3   ; INTEGER: the file's blocks
    Address = 1  ; INTEGER: the address in VDP RAM
    Unused = 2   ; WORD: not used

    ProcedureHeader Exit, 2

    ; Address := 0
    LDCI  0
    STL   Address

    ; UNITREAD(Unit, Address, 0, Blocks * 512, CharacterBlock, 16384)
    LDL   Unit
    LDL   Address
    LDCI  0
    LDL   Blocks
    LDCI  512
    MPI
    LDO   KernelData::CharacterBlock
    LDCI  16384
    CXG   KERNEL, Kernel::UNITREAD

    ; Address := 1024
    LDCI  1024
    STL   Address

    ; IF Blocks = 2 THEN
    LDL   Blocks
    LDCI  2
    NFJ   GoOn
    UJPL  Exit

    GoOn:
    ; UNITREAD(Unit, Address, 0, 1024, CharacterBlock, 16384)
    LDL   Unit
    LDL   Address
    LDCI  0
    LDCI  1024
    LDO   KernelData::CharacterBlock
    LDCI  16384
    CXG   KERNEL, Kernel::UNITREAD

    Exit:
    RPU   4
.endproc

    .byte $07                  ; not used

;; Tells the user to start the system again, and leaves the rest to the debugger.
.proc AskToRestart
    ; PROCEDURE AskToRestart
    Key = 1  ; WORD: the key

    ProcedureHeader Exit, 1

    ; Message := 'REBOOT'
    LAO   KernelData::Message
    LCO   RebootText
    ASTR  1, 80

    ; UNITWRITE(2, Message, 1, 6, 0, 0)
    LDCI  2
    LAO   KernelData::Message
    LDCI  1
    LDCI  6
    LDCI  0
    LDCI  0
    CXG   KERNEL, Kernel::UNITWRITE

    ; UNITREAD(2, Key, 0, 1, 0, 0)
    LDCI  2
    LLA   Key
    LDCI  0
    LDCI  1
    LDCI  0
    LDCI  0
    CXG   KERNEL, Kernel::UNITREAD

    ; DEBUGGER.2(-1)
    LDCI  1
    NGI
    CXG   DEBUGGER, 2

    Exit:
    RPU   1
.endproc

    .byte $00                  ; not used

;; EXECERROR: an execution error, or a fault that the system asks for. A fault goes to <HandleFaults> as a message. An
;; error ends the program after a message, unless the user goes on with escape, or it is a breakpoint. Without room for
;; the stack there is no choice. Another task's error ends the system.
.proc ExecError
    ; PROCEDURE ExecError(Rec: ^Erec; Words: INTEGER; Error: ExecutionError)
    Rec = 10         ; ^Erec: the segment for a segment fault, or NIL
    Words = 9        ; INTEGER: the words for a fault
    Error = 8        ; ExecutionError: the error
    OldPriority = 1  ; INTEGER: the task's priority
    Task = 2         ; ^Tib: the current task
    Next = 3         ; ^Sib: a segment in the pool
    Mark = 4         ; ^HeapMark: the program's mark
    OldResult = 5    ; IoResult: Syscom::IO_RESULT before the fault
    With1 = 6        ; WORD: a record in use
    With2 = 7        ; WORD: another one

    ProcedureHeader Exit, 7

    ; IF NoRoom THEN
    LDO   KernelData::NoRoom
    FJPL  EndNoRoom

    ; With1 := @Heap
    LAO   KernelData::Heap
    STL   With1

    ; Message := '*STACK OVERFLOW*'
    LAO   KernelData::Message
    LCO   StackOverflowText
    ASTR  1, 80

    ; UNITWRITE(2, Message, 1, 16, 0, 0)
    LDCI  2
    LAO   KernelData::Message
    LDCI  1
    LDCI  16
    LDCI  0
    LDCI  0
    CXG   KERNEL, Kernel::UNITWRITE

    ; Task := REGISTER(TASK)
    LLA   Task
    LDCI  1
    NGI
    LPR
    STO

    ; IF NOT Task^.IS_MAIN THEN
    LDL   Task
    IND   Tib::IS_MAIN
    FJP   ThenIsMain
    UJPL  EndIsMain

    ThenIsMain:
    ; AskToRestart
    CLP   Kernel::ASK_TO_RESTART

    EndIsMain:
    ; NoRoom := FALSE
    LDCI  0
    SRO   KernelData::NoRoom

    ; IF ProgramHeap <> NIL THEN
    LDO   KernelData::ProgramHeap
    LDCN
    EFJ   ThenProgramHeap
    UJPL  EndProgramHeap

    ThenProgramHeap:
    ; Shared^.DIRECTORY := NIL
    LDO   KernelData::Shared
    INC   Syscom::DIRECTORY
    LDCN
    STO

    ; Mark := ProgramHeap
    LLA   Mark
    LDO   KernelData::ProgramHeap
    STO

    ; With1^.MARK := Mark^.PREVIOUS
    LDL   With1
    INC   HeapState::MARK
    LDL   Mark
    INC   HeapMark::PREVIOUS
    MOV   0, 1

    ; With1^.TOP := Above(With1^.MARK^.LAST, 4)
    LDL   With1
    INC   HeapState::TOP
    LDCI  0
    LDL   With1
    IND   HeapState::MARK
    INC   HeapMark::LAST
    LDCI  4
    CGP   Kernel::ABOVE
    STO

    ; PermanentPlaces := NIL
    LAO   KernelData::PermanentPlaces
    LDCN
    STO

    ; ProgramHeap := NIL
    LDCN
    SRO   KernelData::ProgramHeap

    EndProgramHeap:
    ; Next := LockedSegment^.NEXT
    LDO   KernelData::LockedSegment
    IND   Sib::NEXT
    STL   Next

    WhileNext:
    ; WHILE Next <> LockedSegment DO
    LDL   Next
    LDO   KernelData::LockedSegment
    EFJ   ThenNext
    UJPL  EndNext

    ThenNext:
    ; Next^.RESIDENCY := 0
    LDL   Next
    INC   Sib::RESIDENCY
    LDCI  0
    STO

    ; Next := Next^.NEXT
    LDL   Next
    IND   Sib::NEXT
    STL   Next
    UJPL  WhileNext

    EndNext:
    ; Exit(Kernel::RunPrograms)
    LDCI  KERNEL
    LDCI  Kernel::RUN_PROGRAMS
    LDCI  0
    CXG   KERNEL, Kernel::EXIT

    EndNoRoom:
    ; IF Error >= SEGMENT_FAULT THEN
    LDL   Error
    LDCI  ExecutionError::SEGMENT_FAULT
    GEQI
    FJPL  ElseError

    ; OldResult := Shared^.IO_RESULT
    LDO   KernelData::Shared
    IND   Syscom::IO_RESULT
    STL   OldResult

    ; OldPriority := REGISTER(PRIORITY)
    LLA   OldPriority
    LDCI  Register::PRIORITY
    LPR
    STO

    ; With1 := @Shared^.FAULT
    LDO   KernelData::Shared
    INC   Syscom::FAULT
    STL   With1

    ; With2 := @With1^.MESSAGE
    LDL   With1
    INC   FaultSemaphore::MESSAGE
    STL   With2

    ; WAIT(With1^)
    LDL   With1
    WAIT

    ; With2^.TASK := REGISTER(TASK)
    LDL   With2
    LDCI  1
    NGI
    LPR
    STO

    ; With2^.REC := Rec
    LDL   With2
    INC   FaultMessage::REC
    LDL   Rec
    STO

    ; With2^.WORDS := Words
    LDL   With2
    INC   FaultMessage::WORDS
    LDL   Words
    STO

    ; With2^.TYPE := Error
    LDL   With2
    INC   FaultMessage::TYPE
    LDL   Error
    STO

    ; REGISTER(PRIORITY) := 192
    LDCI  Register::PRIORITY
    LDCI  192
    SPR

    ; IsHeapFault := TRUE
    LDCI  1
    SRO   KernelData::IsHeapFault

    ; SIGNAL(With1^.MESSAGE_READY)
    LDL   With1
    INC   FaultSemaphore::MESSAGE_READY
    SIGNAL

    ; SIGNAL(With1^)
    LDL   With1
    SIGNAL

    ; IsHeapFault := FALSE
    LDCI  0
    SRO   KernelData::IsHeapFault

    ; REGISTER(PRIORITY) := OldPriority
    LDCI  Register::PRIORITY
    LDL   OldPriority
    SPR

    ; Shared^.IO_RESULT := OldResult
    LDO   KernelData::Shared
    LDL   OldResult
    STO
    UJPL  Exit

    ElseError:
    ; IsStopping := TRUE
    LDCI  1
    SRO   KernelData::IsStopping

    ; Task := REGISTER(TASK)
    LLA   Task
    LDCI  1
    NGI
    LPR
    STO

    ; IF HasDebugger THEN
    LDO   KernelData::HasDebugger
    FJPL  ElseHasDebugger

    ; With1 := @Shared^.FAULT.MESSAGE
    LDO   KernelData::Shared
    INC   Syscom::FAULT + FaultSemaphore::MESSAGE
    STL   With1

    ; With1^.TASK := REGISTER(TASK)
    LDL   With1
    LDCI  1
    NGI
    LPR
    STO

    ; With2 := With1^.TASK^.MARK^.REC^.SIB
    LDL   With1
    IND   FaultMessage::TASK
    IND   Tib::MARK
    IND   Mscw::REC
    IND   Erec::SIB
    STL   With2

    ; With2^.RESIDENCY := With2^.RESIDENCY + 1
    LDL   With2
    INC   Sib::RESIDENCY
    LDL   With2
    IND   Sib::RESIDENCY
    INCI
    STO

    ; DEBUGGER.2(Error)
    LDL   Error
    CXG   DEBUGGER, 2

    ; With2^.RESIDENCY := With2^.RESIDENCY - 1
    LDL   With2
    INC   Sib::RESIDENCY
    LDL   With2
    IND   Sib::RESIDENCY
    DECI
    STO
    UJPL  EndHasDebugger

    ElseHasDebugger:
    ; IF (IsInputChanged OR IsOutputChanged) OR HasChained THEN
    LDE   COMMANDI, CommandIoData::IsInputChanged
    LDE   COMMANDI, CommandIoData::IsOutputChanged
    LOR
    LDE   COMMANDI, CommandIoData::HasChained
    LOR
    FJPL  EndIsInputChanged

    ; EndRedirections(TRUE)
    LDCI  1
    CXG   COMMANDI, CommandIo::END_REDIRECTIONS

    EndIsInputChanged:
    ; PrintError(Error, IORESULT)
    LDL   Error
    LDCI  0
    CXG   KERNEL, Kernel::IORESULT
    CXG   PRINTERR, PrintErrors::PRINT_ERROR

    ; IF NextState = RUN_TAPE THEN
    LDO   KernelData::NextState
    LDCI  State::RUN_TAPE
    NFJ   ThenHasDebugger
    UJPL  EndHasDebugger

    ThenHasDebugger:
    ; 10112^ := PoolStart
    LDCI  10112
    LAO   KernelData::PoolStart
    IND   0
    STO

    EndHasDebugger:
    ; IF Error <> BREAKPOINT THEN
    LDL   Error
    LDCI  ExecutionError::BREAKPOINT
    EFJ   GoOn
    UJPL  Exit

    GoOn:
    ; IF NOT Task^.IS_MAIN THEN
    LDL   Task
    IND   Tib::IS_MAIN
    FJP   ThenIsMain2
    UJPL  EndIsMain2

    ThenIsMain2:
    ; AskToRestart
    CLP   Kernel::ASK_TO_RESTART

    EndIsMain2:
    ; IF NOT AskToContinue(TRUE) THEN
    LDCI  0
    LDCI  1
    CGP   Kernel::ASK_TO_CONTINUE
    FJP   GoOn2
    UJPL  Exit

    GoOn2:
    ; IF ProgramHeap <> NIL THEN
    LDO   KernelData::ProgramHeap
    LDCN
    EFJ   ThenProgramHeap2
    UJPL  EndProgramHeap2

    ThenProgramHeap2:
    ; Release(ProgramHeap)
    LAO   KernelData::ProgramHeap
    CXG   HEAPOPS, HeapOps::RELEASE

    EndProgramHeap2:
    ; Exit(Kernel::RunPrograms)
    LDCI  KERNEL
    LDCI  Kernel::RUN_PROGRAMS
    LDCI  0
    CXG   KERNEL, Kernel::EXIT

    Exit:
    RPU   10
.endproc

    .byte $09                  ; not used

;; EXIT: marks the activation records down to a procedure's, so that all of them end.
.proc Exit
    ; PROCEDURE Exit(Segment: INTEGER; Procedure: INTEGER; Unused: INTEGER)
    Segment = 10   ; INTEGER: the procedure's segment
    Procedure = 9  ; INTEGER: its number
    Unused = 8     ; INTEGER: not used
    First = 1      ; ^Mscw: the record of who started the task
    Next = 2       ; ^Mscw: the next record
    Own = 3        ; ^Mscw: this procedure's
    Rec = 4        ; ^Erec: the segment's record
    IsFound = 5    ; BOOLEAN: the procedure's record was reached
    Task = 6       ; ^Tib: the current task
    Mark = 7       ; ^Mscw: the record

    ProcedureHeader Exit, 7

    ; Task := REGISTER(TASK)
    LLA   Task
    LDCI  1
    NGI
    LPR
    STO

    ; First := Task^.STARTER
    LDL   Task
    IND   Tib::STARTER
    STL   First

    ; Own := REGISTER(MARK)
    LLA   Own
    LDCI  Register::MARK
    LPR
    STO

    ; Rec := Own^.REC^.VECTOR^.RECS[Segment - 1]
    LDL   Own
    IND   Mscw::REC
    IND   Erec::VECTOR
    INC   Evect::RECS
    LDL   Segment
    DECI
    IXA   1
    IND   0
    STL   Rec

    ; Next := Own
    LDL   Own
    STL   Next

    RepeatIsFound:
    ; Mark := Next
    LDL   Next
    STL   Mark

    ; Mark^.PROCEDURE := -Mark^.PROCEDURE
    LDL   Mark
    INC   Mscw::PROCEDURE
    LDL   Mark
    IND   Mscw::PROCEDURE
    NGI
    STO

    ; IF Next = First THEN
    LDL   Next
    LDL   First
    NFJ   ThenNext
    UJPL  EndNext

    ThenNext:
    ; Next := Own
    LDL   Own
    STL   Next

    RepeatNext:
    ; Next^.PROCEDURE := -Next^.PROCEDURE
    LDL   Next
    INC   Mscw::PROCEDURE
    LDL   Next
    IND   Mscw::PROCEDURE
    NGI
    STO

    ; Next := Next^.DYNAMIC_LINK
    LDL   Next
    IND   Mscw::DYNAMIC_LINK
    STL   Next

    ; UNTIL Next = First
    LDL   Next
    LDL   First
    NFJ   ThenNext2
    UJPL  RepeatNext

    ThenNext2:
    ; ExecError(NIL, 0, EXIT_UNCALLED)
    LDCN
    LDCI  0
    LDCI  ExecutionError::EXIT_UNCALLED
    CGP   Kernel::EXEC_ERROR

    EndNext:
    ; IsFound := (((-Mark^.PROCEDURE) = Procedure) AND (Mark^.REC = Rec)) OR (Next = First)
    LDL   Mark
    IND   Mscw::PROCEDURE
    NGI
    LDL   Procedure
    EQUI
    LDL   Mark
    IND   Mscw::REC
    LDL   Rec
    EQUI
    LAND
    LDL   Next
    LDL   First
    EQUI
    LOR
    STL   IsFound

    ; Next := Mark^.DYNAMIC_LINK
    LDL   Mark
    IND   Mscw::DYNAMIC_LINK
    STL   Next

    ; UNTIL IsFound
    LDL   IsFound
    FJPL  RepeatIsFound

    Exit:
    RPU   10
.endproc

    .byte $00, $09             ; not used

;; Takes commands and runs programs until the system has to be initialized again, or ends.
.proc RunPrograms
    ; PROCEDURE RunPrograms
    Unused = 1  ; WORD: not used

    ProcedureHeader Exit, 1

    RepeatNextState:
    ; ChangedUnits := []
    LAO   KernelData::ChangedUnits
    LDCI  0
    ADJ   3
    STM   3

    ; NextState := RunCommands(NextState)
    LDCI  0
    LDO   KernelData::NextState
    CXG   GETCMD, GetCommand::RUN_COMMANDS
    SRO   KernelData::NextState

    ; Mark(ProgramHeap)
    LAO   KernelData::ProgramHeap
    CXG   HEAPOPS, HeapOps::MARK

    ; IF NextState IN [NO_PROGRAM..LINK_AND_RUN, RUN_TAPE] THEN
    LDO   KernelData::NextState
    LDCI  1528
    LDCI  1
    INN
    FJPL  ElseNextState

    ; Main
    CXG   USERPROG, UserProgram::MAIN
    UJPL  EndNextState

    ElseNextState:
    ; IF NextState = DEBUG THEN
    LDO   KernelData::NextState
    LDCI  State::DEBUG
    NFJ   ThenNextState
    UJPL  EndNextState

    ThenNextState:
    ; DEBUGGER.2(-1)
    LDCI  1
    NGI
    CXG   DEBUGGER, 2

    EndNextState:
    ; Release(ProgramHeap)
    LAO   KernelData::ProgramHeap
    CXG   HEAPOPS, HeapOps::RELEASE

    ; IF NextState IN [COMPILE, COMPILE_AND_RUN] THEN
    LDO   KernelData::NextState
    LDCI  192
    LDCI  1
    INN
    FJPL  EndNextState2

    ; IF Work.ERROR_NUMBER = 0 THEN
    LAO   KernelData::Work
    IND   WorkState::ERROR_NUMBER
    LDCI  0
    NFJ   ThenErrorNumber
    UJPL  ElseErrorNumber

    ThenErrorNumber:
    ; Close(Work.CODE_FILE, LOCK)
    LAO   KernelData::Work
    IND   WorkState::CODE_FILE
    LDCI  Closing::LOCK
    CXG   FILEOPS, FileOps::CLOSE
    UJPL  EndNextState2

    ElseErrorNumber:
    ; Close(Work.CODE_FILE, PURGE)
    LAO   KernelData::Work
    IND   WorkState::CODE_FILE
    LDCI  Closing::PURGE
    CXG   FILEOPS, FileOps::CLOSE

    EndNextState2:
    ; IF NextState = RUN_TAPE THEN
    LDO   KernelData::NextState
    LDCI  State::RUN_TAPE
    NFJ   ThenNextState2
    UJPL  EndNextState3

    ThenNextState2:
    ; 10112^ := PoolStart
    LDCI  10112
    LAO   KernelData::PoolStart
    IND   0
    STO

    EndNextState3:
    ; UNTIL NextState IN [REINITIALIZE, LEAVE]
    LDO   KernelData::NextState
    LDCI  6
    LDCI  1
    INN
    FJPL  RepeatNextState

    Exit:
    RPU   1
.endproc

    .byte $00                  ; not used

;; Starts a task of the kernel: the code after the call is the task's. The new task goes on where the call returns, with
;; <RunIdle> or <HandleFaults>. This one goes on six bytes later, after that call.
.proc StartTask
    ; PROCEDURE StartTask(Task: ^Semaphore; Ready: ^Semaphore)
    Task = 9    ; ^Semaphore: the semaphore with the task's Tib
    Ready = 8   ; ^Semaphore: the task signals it
    Own = 1     ; ^Mscw: this procedure's record
    Unused = 2  ; WORD: not used
    Copy = 3    ; Semaphore: the semaphore
    New = 5     ; ^Tib: the task
    Info = 6    ; ^Tib: the same
    Caller = 7  ; ^Mscw: this procedure's record

    ProcedureHeader Exit, 7

    ; Own := REGISTER(MARK)
    LLA   Own
    LDCI  Register::MARK
    LPR
    STO

    ; Copy := Task^
    LLA   Copy
    LDL   Task
    MOV   0, .sizeof(Semaphore)

    ; New := Copy.TASKS
    LDL   Copy + Semaphore::TASKS
    STL   New

    ; Info := New
    LDL   New
    STL   Info

    ; Caller := Own
    LDL   Own
    STL   Caller

    ; Info^.MARK := Caller^.DYNAMIC_LINK
    LDL   Info
    INC   Tib::MARK
    LDL   Caller
    IND   Mscw::DYNAMIC_LINK
    STO

    ; Info^.IPC := Caller^.IPC
    LDL   Info
    INC   Tib::IPC
    LDL   Caller
    IND   Mscw::IPC
    STO

    ; Caller^.IPC := Caller^.IPC + 6
    LDL   Caller
    INC   Mscw::IPC
    LDL   Caller
    IND   Mscw::IPC
    LDCI  6
    ADI
    STO

    ; Info^.REC := REGISTER(REC)
    LDL   Info
    INC   Tib::REC
    LDCI  Register::REC
    LPR
    STO

    ; New^.STARTER := Info^.MARK
    LDL   New
    INC   Tib::STARTER
    LDL   Info
    IND   Tib::MARK
    STO

    ; WAIT(Tasks.LOCK)
    LAO   KernelData::Tasks
    INC   TaskState::LOCK
    WAIT

    ; Ready^.COUNT := 0
    ; Ready^.TASKS := NIL
    LDL   Ready
    DUP1
    LDCI  0
    STO
    INC   Semaphore::TASKS
    LDCN
    STO

    ; SIGNAL(Task^)
    LDL   Task
    SIGNAL

    ; WAIT(Ready^)
    LDL   Ready
    WAIT

    ; SIGNAL(Tasks.LOCK)
    LAO   KernelData::Tasks
    INC   TaskState::LOCK
    SIGNAL

    Exit:
    RPU   9
.endproc

    .byte $00                  ; not used

;; The system: starts its two tasks, then initializes and takes commands until it is told to end.
.proc Run
    ; PROCEDURE Run

    ProcedureHeader Exit, 0

    ; StartTask(IdleTask, TaskStarted)
    LAO   KernelData::IdleTask
    LAO   KernelData::TaskStarted
    CGP   Kernel::START_TASK

    ; RunIdle(TaskStarted)
    LAO   KernelData::TaskStarted
    CGP   Kernel::RUN_IDLE

    ; StartTask(FaultTask, TaskStarted)
    NOP
    NOP
    NOP
    LAO   KernelData::FaultTask
    LAO   KernelData::TaskStarted
    CGP   Kernel::START_TASK

    ; HandleFaults(TaskStarted)
    LAO   KernelData::TaskStarted
    CGP   Kernel::HANDLE_FAULTS

    ; FirstTask := MainTask
    NOP
    NOP
    NOP
    LDO   KernelData::MainTask
    SRO   KernelData::FirstTask

    ; FirstTask^.STARTER := REGISTER(MARK)
    LDO   KernelData::FirstTask
    INC   Tib::STARTER
    LDCI  Register::MARK
    LPR
    STO

    ; HasDebugger := FALSE
    LDCI  0
    SRO   KernelData::HasDebugger

    ; NextState := BOOTED
    LDCI  State::BOOTED
    SRO   KernelData::NextState

    RepeatNextState:
    ; Initialize(NextState = BOOTED)
    LDO   KernelData::NextState
    LDCI  State::BOOTED
    EQUI
    CXG   INITIALI, Initialization::INITIALIZE

    ; RunPrograms
    CGP   Kernel::RUN_PROGRAMS

    ; UNTIL NextState = LEAVE
    LDO   KernelData::NextState
    LDCI  State::LEAVE
    NFJ   ThenNextState
    UJPL  RepeatNextState

    ThenNextState:
    ; IF IsOutputChanged THEN
    LDE   COMMANDI, CommandIoData::IsOutputChanged
    FJPL  EndIsOutputChanged

    ; IF Redirect('po= o=') THEN
    LDCI  0
    LCO   PoOText
    LDCI  Register::REC
    LPR
    CXG   COMMANDI, CommandIo::REDIRECT
    FJPL  EndIsOutputChanged

    EndIsOutputChanged:
    ; UNTIL FALSE
    LDCI  0
    FJPL  EndIsOutputChanged

    ; ***.1()
    CXG   NEXT_UNIT, 1

    Exit:
    ; WaitForTasks
    CXG   CONCURRE, Concurrency::WAIT_FOR_TASKS
    RPU   0
.endproc

    .byte $00                  ; not used

;; The constants of <KernelCode>: first where the reals that need converting are, and how many.
ConstantPool:
    .dbyt 1, 0

;; The parts of a CASE of <HandleFaults>, from the first value to the last one.
HandleFaultsCases:
    .dbyt 128, 130
    CaseEntry HandleFaults::CaseSegmentFault, HandleFaults::EndSelectType ; 128
    CaseEntry HandleFaults::CaseStackFault, HandleFaults::EndSelectType ; 129
    CaseEntry HandleFaults::CaseHeapFault, HandleFaults::EndSelectType ; 130

;; A text of <RunIdle>.
RunIdleText:
    String ""

;; A text of <RunIdle>.
WaitingText:
    String "waiting:", $3A

;; A text of <WriteNumber>.
WriteNumberText:
    String "      ", $20

;; A text of <AskToContinue>.
AskToContinueText:
    String ""

;; A text of <AskToContinue>.
TypeSpaceToContinueText:
    String "Type <space> to continue", $65

;; A set of <AskToContinue>.
AskToContinueSet:
    .dbyt $0000, $0000, $0001

;; A text of <AskForVolume>.
AskForVolumeText:
    String ""

;; A text of <AskForVolume>.
PutText:
    String "Put ", $20

;; A text of <AskForVolume>.
InUnitText:
    String " in unit "

;; A text of <CheckSegment>.
CheckSegmentText:
    String ""

;; A text of <CheckSegment>.
NoSegmentText:
    String "No Segment "

;; A text of <AskToRestart>.
RebootText:
    String "REBOOT", $54

;; A text of <ExecError>.
StackOverflowText:
    String "*STACK OVERFLOW*", $2A

;; A text of <Run>.
PoOText:
    String "po= o=", $3D

;; The procedure dictionary of <KernelCode>: where each procedure's data size is, in words, the last procedure first.
ProcedureDictionary:
    .dbyt (StartTask + 2 - SegmentStart) / 2 ; 54
    .dbyt (AskToRestart + 2 - SegmentStart) / 2 ; 53
    .dbyt (CheckSegment + 2 - SegmentStart) / 2 ; 52
    .dbyt (AskForVolume + 2 - SegmentStart) / 2 ; 51
    .dbyt (SwapWord + 2 - SegmentStart) / 2  ; 50
    .dbyt (SwapSegment + 2 - SegmentStart) / 2 ; 49
    .dbyt (LinkSegment + 2 - SegmentStart) / 2 ; 48
    .dbyt (InsertInList + 2 - SegmentStart) / 2 ; 47
    .dbyt (RemoveSegments + 2 - SegmentStart) / 2 ; 46
    .dbyt (LoadCharacters + 2 - SegmentStart) / 2 ; 45
    .dbyt (AskToContinue + 2 - SegmentStart) / 2 ; 44
    .dbyt (RunPrograms + 2 - SegmentStart) / 2 ; 43
    .dbyt (MoveSegments + 2 - SegmentStart) / 2 ; 42
    .dbyt (LoadSegment + 2 - SegmentStart) / 2 ; 41
    .dbyt (RunIdle + 2 - SegmentStart) / 2   ; 40
    .dbyt (HandleFaults + 2 - SegmentStart) / 2 ; 39
    .dbyt 0                                  ; 38: none here
    .dbyt 0                                  ; 37: none here
    .dbyt 0                                  ; 36: none here
    .dbyt 0                                  ; 35: none here
    .dbyt 0                                  ; 34: none here
    .dbyt 0                                  ; 33: none here
    .dbyt 0                                  ; 32: none here
    .dbyt 0                                  ; 31: none here
    .dbyt 0                                  ; 30: none here
    .dbyt 0                                  ; 29: none here
    .dbyt 0                                  ; 28: none here
    .dbyt 0                                  ; 27: none here
    .dbyt 0                                  ; 26: none here
    .dbyt 0                                  ; 25: none here
    .dbyt 0                                  ; 24: none here
    .dbyt 0                                  ; 23: none here
    .dbyt 0                                  ; 22: none here
    .dbyt 0                                  ; 21: none here
    .dbyt 0                                  ; 20: none here
    .dbyt 0                                  ; 19: none here
    .dbyt 0                                  ; 18: none here
    .dbyt (Exit + 2 - SegmentStart) / 2      ; 17
    .dbyt 0                                  ; 16: none here
    .dbyt 0                                  ; 15: none here
    .dbyt 0                                  ; 14: none here
    .dbyt (CheckVolume + 2 - SegmentStart) / 2 ; 13
    .dbyt (WriteText + 2 - SegmentStart) / 2 ; 12
    .dbyt (WriteNumber + 2 - SegmentStart) / 2 ; 11
    .dbyt (WriteLine + 2 - SegmentStart) / 2 ; 10
    .dbyt (IsNotBelow + 2 - SegmentStart) / 2 ; 9
    .dbyt (IsAbove + 2 - SegmentStart) / 2   ; 8
    .dbyt (IsBelow + 2 - SegmentStart) / 2   ; 7
    .dbyt (WordsBetween + 2 - SegmentStart) / 2 ; 6
    .dbyt (Above + 2 - SegmentStart) / 2     ; 5
    .dbyt 0                                  ; 4: none here
    .dbyt (ReadSegment + 2 - SegmentStart) / 2 ; 3
    .dbyt (ExecError + 2 - SegmentStart) / 2 ; 2
    .dbyt (Run + 2 - SegmentStart) / 2       ; 1

;; How many entries <ProcedureDictionary> has.
ProcedureCount:
    .dbyt 54

;; Where <KernelCode> ends, without the list of the segments that it uses.
SegmentEnd:

;; The segments that <KernelCode> uses, by their numbers.
SegmentReferences:
    SegmentReference "***     ", 17, 0
    SegmentReference "CONCURRE", 16, 0
    SegmentReference "EXTRAHEA", 15, 0
    SegmentReference "EXTRAIO ", 14, 0
    SegmentReference "PASCALIO", 13, 0
    SegmentReference "HEAPOPS ", 12, 0
    SegmentReference "STRINGOP", 11, 0
    SegmentReference "REALOPS ", 6, 0
    SegmentReference "COMMANDI", 5, 0
    SegmentReference "DEBUGGER", 4, 0
    SegmentReference "FILEOPS ", 3, 0
    SegmentReference "SCREENOP", 2, 0
    SegmentReference "        ", 0, 0

.endscope

;; PRINTERR: shows an execution error.
.scope PrintErrorsCode

.using KernelSegments

;; Where <PrintErrorsCode> starts.
SegmentStart:
    SegmentHeader "PRINTERR", SegmentStart, 0, 0

;; Tells the user about an execution error: its number, and where the program was.
.proc PrintError
    ; PROCEDURE PrintError(Error: ExecutionError; Result: IoResult)
    Error = 9      ; ExecutionError: the error
    Result = 8     ; IoResult: the last result of input or output
    Own = 1        ; ^Mscw: the record of who called
    Offset = 2     ; INTEGER: the place in the procedure, but less the segment's address
    Procedure = 3  ; INTEGER: the procedure
    Unused = 4     ; WORD: not used
    Info = 5       ; ^Sib: its segment
    Code = 6       ; ^Mscw: the record of the procedure with the error; before it is the code's address
    Caller = 7     ; ^Mscw: the same as Own

    ProcedureHeader Exit, 7

    ; Own := REGISTER(MARK)
    LLA   Own
    LDCI  Register::MARK
    LPR
    STO

    ; Own := Own^.DYNAMIC_LINK
    LDL   Own
    IND   Mscw::DYNAMIC_LINK
    STL   Own

    ; Caller := Own
    LDL   Own
    STL   Caller

    ; Info := Caller^.REC^.SIB
    LDL   Caller
    IND   Mscw::REC
    IND   Erec::SIB
    STL   Info

    ; Procedure := Caller^.PROCEDURE
    LDL   Caller
    IND   Mscw::PROCEDURE
    STL   Procedure

    ; Code := Caller^.DYNAMIC_LINK
    LLA   Code
    LDL   Caller
    IND   Mscw::DYNAMIC_LINK
    STO

    ; Offset := Caller^.IPC - Code^[-1]
    LDL   Caller
    IND   Mscw::IPC
    LDL   Code
    LDCI  1
    NGI
    IXA   1
    IND   0
    SBI
    STL   Offset

    ; WriteLine('')
    LCO   PrintErrorText
    LDCI  Register::REC
    LPR
    CXG   KERNEL, Kernel::WRITE_LINE

    ; WriteText('Error # ')
    LCO   ErrorText
    LDCI  Register::REC
    LPR
    CXG   KERNEL, Kernel::WRITE_TEXT

    ; WriteNumber(Error)
    LDL   Error
    CXG   KERNEL, Kernel::WRITE_NUMBER

    ; IF Error = USER_IO THEN
    LDL   Error
    LDCI  ExecutionError::USER_IO
    NFJ   ThenError
    UJPL  EndError

    ThenError:
    ; WriteText('  I/O Result ')
    LCO   IOResultText
    LDCI  Register::REC
    LPR
    CXG   KERNEL, Kernel::WRITE_TEXT

    ; WriteNumber(Result)
    LDL   Result
    CXG   KERNEL, Kernel::WRITE_NUMBER

    EndError:
    ; WriteLine('')
    LCO   PrintErrorText2
    LDCI  Register::REC
    LPR
    CXG   KERNEL, Kernel::WRITE_LINE

    ; WriteText('Seg ')
    LCO   SegText
    LDCI  Register::REC
    LPR
    CXG   KERNEL, Kernel::WRITE_TEXT

    ; UNITWRITE(2, Info^.NAME, 0, 8, 0, 0)
    LDCI  2
    LDL   Info
    INC   Sib::NAME
    LDCI  0
    LDCI  8
    LDCI  0
    LDCI  0
    CXG   KERNEL, Kernel::UNITWRITE

    ; WriteText(' Proc# ')
    LCO   ProcText
    LDCI  Register::REC
    LPR
    CXG   KERNEL, Kernel::WRITE_TEXT

    ; WriteNumber(Procedure)
    LDL   Procedure
    CXG   KERNEL, Kernel::WRITE_NUMBER

    ; WriteText(' Offset# ')
    LCO   OffsetText
    LDCI  Register::REC
    LPR
    CXG   KERNEL, Kernel::WRITE_TEXT

    ; WriteNumber(Offset)
    LDL   Offset
    CXG   KERNEL, Kernel::WRITE_NUMBER

    Exit:
    RPU   9
.endproc

    .byte $00, $00             ; not used

;; The constants of <PrintErrorsCode>: first where the reals that need converting are, and how many.
ConstantPool:
    .dbyt 1, 0

;; A text of <PrintError>.
PrintErrorText:
    String ""

;; A text of <PrintError>.
ErrorText:
    String "Error # ", $20

;; A text of <PrintError>.
IOResultText:
    String "  I/O Result "

;; A text of <PrintError>.
PrintErrorText2:
    String ""

;; A text of <PrintError>.
SegText:
    String "Seg ", $20

;; A text of <PrintError>.
ProcText:
    String " Proc# "

;; A text of <PrintError>.
OffsetText:
    String " Offset# "

;; The procedure dictionary of <PrintErrorsCode>: where each procedure's data size is, in words, the last procedure
;; first.
ProcedureDictionary:
    .dbyt (PrintError + 2 - SegmentStart) / 2 ; 1

;; How many entries <ProcedureDictionary> has.
ProcedureCount:
    .dbyt 1

;; Where <PrintErrorsCode> ends, without the list of the segments that it uses.
SegmentEnd:

.endscope

;; INITIALI: the start of the system, and its start again after an error.
.scope InitializationCode

.using KernelSegments

;; Where <InitializationCode> starts.
SegmentStart:
    SegmentHeader "INITIALI", SegmentStart, 0, 0

;; The variables of <Initialize>, which procedures inside it use too.
.scope InitializeFrame

;; BOOLEAN: whether the system was just started
IsFirst = 37

;; BOOLEAN: the system starts a second time, and the power wasn't off
IsRestart = 1

;; ^<Sib>: a segment in the pool
Next = 2

;; ARRAY[16] OF STRING[3]: the names of the months
Months = 3

;; BOOLEAN: there is a disk with a date
HasDate = 35

;; ^<Date>: the date
Day = 36

.endscope

;; Loads the characters from SYSTEM.CHARAC on the system's disk, or from the card.
.proc FindCharacters
    ; PROCEDURE FindCharacters
    File = 1  ; FileInformation: the file

    ProcedureHeader Exit, 292

    ; Prepare(File, NIL, -1)
    LLA   File
    LDCN
    LDCI  1
    NGI
    CXG   FILEOPS, FileOps::PREPARE

    ; Open(File, '*SYSTEM.CHARAC', TRUE, NIL)
    LLA   File
    LCO   SystemCharacText
    LDCI  Register::REC
    LPR
    LDCI  1
    LDCN
    CXG   FILEOPS, FileOps::OPEN

    ; IF File.IS_OPEN AND (SystemVolume <> '#14') THEN
    LDL   File + FileInformation::IS_OPEN
    LAO   KernelData::SystemVolume
    LCO   Text14
    EQSTR 1, 0
    BNOT
    LAND
    FJPL  ElseIsOpen

    ; CharacterBlock := File.HEADER.FIRST_BLOCK
    LDL   File + FileInformation::HEADER
    SRO   KernelData::CharacterBlock

    ; LoadCharacters(Shared^.SYSTEM_UNIT, File.HEADER.END_BLOCK - CharacterBlock)
    LDO   KernelData::Shared
    IND   Syscom::SYSTEM_UNIT
    LDL   File + FileInformation::HEADER + DirectoryEntry::END_BLOCK
    LDO   KernelData::CharacterBlock
    SBI
    CXG   KERNEL, Kernel::LOAD_CHARACTERS

    ; CharacterBlock := 0
    LDCI  0
    SRO   KernelData::CharacterBlock
    UJPL  EndIsOpen

    ElseIsOpen:
    ; Close(File, NORMAL)
    LLA   File
    LDCI  Closing::NORMAL
    CXG   FILEOPS, FileOps::CLOSE

    ; Open(File, '#14:SYSTEM.CHARAC', TRUE, NIL)
    LLA   File
    LCO   Text14SystemCharac
    LDCI  Register::REC
    LPR
    LDCI  1
    LDCN
    CXG   FILEOPS, FileOps::OPEN

    ; IF File.IS_OPEN THEN
    LDL   File + FileInformation::IS_OPEN
    FJPL  EndIsOpen

    ; CharacterBlock := File.HEADER.FIRST_BLOCK
    LDL   File + FileInformation::HEADER
    SRO   KernelData::CharacterBlock

    ; LoadCharacters(14, 2)
    LDCI  14
    LDCI  2
    CXG   KERNEL, Kernel::LOAD_CHARACTERS

    EndIsOpen:
    ; Close(File, NORMAL)
    LLA   File
    LDCI  Closing::NORMAL
    CXG   FILEOPS, FileOps::CLOSE

    Exit:
    RPU   292
.endproc

    .byte $00, $01             ; not used

;; Reads SYSTEM.MISCINFO, from the system's disk or the card, into <Syscom>.
.proc ReadSettings
    ; PROCEDURE ReadSettings
    Settings = 1  ; Syscom: the settings
    File = 50     ; FileInformation: the file
    Common = 342  ; ^Syscom: <KernelData::Shared>

    ProcedureHeader Exit, 342

    ; Prepare(File, NIL, -1)
    LLA   File
    LDCN
    LDCI  1
    NGI
    CXG   FILEOPS, FileOps::PREPARE

    ; Open(File, '*SYSTEM.MISCINFO', TRUE, NIL)
    LLA   File
    LCO   SystemMiscinfoText
    LDCI  Register::REC
    LPR
    LDCI  1
    LDCN
    CXG   FILEOPS, FileOps::OPEN

    ; IF NOT File.IS_OPEN THEN
    LDL   File + FileInformation::IS_OPEN
    FJP   ThenIsOpen
    UJPL  EndIsOpen

    ThenIsOpen:
    ; Close(File, NORMAL)
    LLA   File
    LDCI  Closing::NORMAL
    CXG   FILEOPS, FileOps::CLOSE

    ; Open(File, '#14:SYSTEM.MISCINFO', TRUE, NIL)
    LLA   File
    LCO   Text14SystemMiscinfo
    LDCI  Register::REC
    LPR
    LDCI  1
    LDCN
    CXG   FILEOPS, FileOps::OPEN

    EndIsOpen:
    ; IF File.IS_OPEN THEN
    LDL   File + FileInformation::IS_OPEN
    FJPL  EndIsOpen2

    ; UNITREAD(File.UNIT, Settings, 0, 98, File.HEADER.FIRST_BLOCK, 0)
    LDL   File + FileInformation::UNIT
    LLA   Settings
    LDCI  0
    LDCI  98
    LDL   File + FileInformation::HEADER
    LDCI  0
    CXG   KERNEL, Kernel::UNITREAD

    ; Common := Shared
    LDO   KernelData::Shared
    STL   Common

    ; Common^.STAMP := Settings.STAMP
    LDL   Common
    INC   Syscom::STAMP
    LLA   Settings + Syscom::STAMP
    MOV   0, 3

    ; Common^.MISCELLANEOUS := Settings.MISCELLANEOUS
    LDL   Common
    INC   Syscom::MISCELLANEOUS
    LLA   Settings + Syscom::MISCELLANEOUS
    MOV   0, .sizeof(MiscellaneousFlags)

    ; Common^.TERMINAL := Settings.TERMINAL
    LDL   Common
    INC   Syscom::TERMINAL
    LDL   Settings + Syscom::TERMINAL
    STO

    ; Common^.SCREEN := Settings.SCREEN
    LDL   Common
    INC   Syscom::SCREEN
    LLA   Settings + Syscom::SCREEN
    MOV   0, .sizeof(ScreenControl)

    ; Common^.KEYS := Settings.KEYS
    LDL   Common
    INC   Syscom::KEYS
    LLA   Settings + Syscom::KEYS
    MOV   0, .sizeof(KeyControl)

    ; IF Common^.SCREEN.WORD3.FILL_COUNT > 11 THEN
    LDL   Common
    INC   Syscom::SCREEN + ScreenControl::WORD3
    LDCI  ScreenWord3Bits::FILL_COUNT_WIDTH
    LDCI  ScreenWord3Bits::FILL_COUNT_BIT
    LDP
    LDCI  11
    LEQI
    FJP   ThenFillCount
    UJPL  EndFillCount

    ThenFillCount:
    ; Common^.SCREEN.WORD3.FILL_COUNT := 11
    LDL   Common
    INC   Syscom::SCREEN + ScreenControl::WORD3
    LDCI  ScreenWord3Bits::FILL_COUNT_WIDTH
    LDCI  ScreenWord3Bits::FILL_COUNT_BIT
    LDCI  11
    STP

    EndFillCount:
    ; LENGTH(Fill) := Common^.SCREEN.WORD3.FILL_COUNT
    LAO   KernelData::Fill
    LDCI  0
    LDL   Common
    INC   Syscom::SCREEN + ScreenControl::WORD3
    LDCI  ScreenWord3Bits::FILL_COUNT_WIDTH
    LDCI  ScreenWord3Bits::FILL_COUNT_BIT
    LDP
    STB

    ; FILLCHAR(Fill, 1, Common^.SCREEN.WORD3.FILL_COUNT, 0)
    LAO   KernelData::Fill
    LDCI  1
    LDL   Common
    INC   Syscom::SCREEN + ScreenControl::WORD3
    LDCI  ScreenWord3Bits::FILL_COUNT_WIDTH
    LDCI  ScreenWord3Bits::FILL_COUNT_BIT
    LDP
    LDCI  0
    CXG   KERNEL, Kernel::FILLCHAR

    EndIsOpen2:
    ; Close(File, NORMAL)
    LLA   File
    LDCI  Closing::NORMAL
    CXG   FILEOPS, FileOps::CLOSE

    ; UNITCLEAR(1)
    LDCI  1
    CXG   KERNEL, Kernel::UNITCLEAR

    ; PowersOfTen[0] := 1
    LAO   KernelData::PowersOfTen
    LDCI  0
    IXA   1
    LDCI  1
    STO

    ; PowersOfTen[1] := 10
    LAO   KernelData::PowersOfTen
    LDCI  1
    IXA   1
    LDCI  10
    STO

    ; PowersOfTen[2] := 100
    LAO   KernelData::PowersOfTen
    LDCI  2
    IXA   1
    LDCI  100
    STO

    ; PowersOfTen[3] := 1000
    LAO   KernelData::PowersOfTen
    LDCI  3
    IXA   1
    LDCI  1000
    STO

    ; PowersOfTen[4] := 10000
    LAO   KernelData::PowersOfTen
    LDCI  4
    IXA   1
    LDCI  10000
    STO

    ; Shared^.ERROR := SYSTEM_ERROR
    LDO   KernelData::Shared
    INC   Syscom::ERROR
    LDCI  ExecutionError::SYSTEM_ERROR
    STO

    ; Shared^.IO_RESULT := NO_ERROR
    LDO   KernelData::Shared
    LDCI  IoResult::NO_ERROR
    STO

    ; Shared^.MISCELLANEOUS.NO_BREAK := FALSE
    LDO   KernelData::Shared
    INC   Syscom::MISCELLANEOUS
    LDCI  MiscellaneousFlagsBits::NO_BREAK_WIDTH
    LDCI  MiscellaneousFlagsBits::NO_BREAK_BIT
    LDCI  0
    STP

    Exit:
    RPU   342
.endproc

    .byte $01                  ; not used

;; Gives a unit without a directory its name, when it is there.
.proc NameUnit
    ; PROCEDURE NameUnit(Unit: INTEGER; NamePlace: WORD)
    Unit = 7       ; INTEGER: the unit
    NamePlace = 6  ; WORD: the name
    NameRec = 5    ; WORD: the name's segment
    Name = 1       ; STRING[7]: the name

    ProcedureHeader Exit, 4

    ; Name := the parameter
    LLA   Name
    LLA   NameRec
    CSP   7

    ; UNITCLEAR(Unit)
    LDL   Unit
    CXG   KERNEL, Kernel::UNITCLEAR

    ; IF IORESULT = NO_ERROR THEN
    LDCI  0
    CXG   KERNEL, Kernel::IORESULT
    LDCI  IoResult::NO_ERROR
    NFJ   GoOn
    UJPL  Exit

    GoOn:
    ; Units[Unit] := Name
    LAO   KernelData::Units
    LDL   Unit
    IXA   .sizeof(UnitEntry)
    LLA   Name
    ASTR  0, 7

    Exit:
    RPU   7
.endproc

    .byte $00, $03             ; not used

;; Finds the volumes in the units, the system's programs on them, and the date.
.proc FindUnits
    ; PROCEDURE FindUnits
    Unit = 1           ; INTEGER: the unit
    Directory = 2      ; ^Directory: the system's directory
    Missing = 3        ; SET OF SystemFile: the programs not found yet
    Name = 4           ; STRING[23]: a program's name
    File = 16          ; FileInformation: the file
    Program = 308      ; SystemFile: the program
    Names = 309        ; ARRAY[5] OF STRING[23]: the programs' names without a volume
    LastUnit = 369     ; INTEGER: the last unit
    Entry = 370        ; ^UnitEntry: the unit's entry
    LastProgram = 371  ; SystemFile: the last program
    Text = 372         ; STRING[30]: the name with the volume

    ProcedureHeader Exit, 387

    ; DirectoryLock.COUNT := 1
    ; DirectoryLock.TASKS := NIL
    LAO   KernelData::DirectoryLock
    DUP1
    LDCI  1
    STO
    INC   Semaphore::TASKS
    LDCN
    STO

    ; SystemFiles[0] := ':SYSTEM.ASSMBLER'
    LAO   KernelData::SystemFiles
    LDCI  0
    IXA   12
    LCO   SystemAssmblerText
    ASTR  1, 23

    ; SystemFiles[1] := ':SYSTEM.COMPILER'
    LAO   KernelData::SystemFiles
    LDCI  1
    IXA   12
    LCO   SystemCompilerText
    ASTR  1, 23

    ; SystemFiles[2] := ':SYSTEM.EDITOR'
    LAO   KernelData::SystemFiles
    LDCI  2
    IXA   12
    LCO   SystemEditorText
    ASTR  1, 23

    ; SystemFiles[3] := ':SYSTEM.FILER'
    LAO   KernelData::SystemFiles
    LDCI  3
    IXA   12
    LCO   SystemFilerText
    ASTR  1, 23

    ; SystemFiles[4] := ':SYSTEM.LINKER'
    LAO   KernelData::SystemFiles
    LDCI  4
    IXA   12
    LCO   SystemLinkerText
    ASTR  1, 23

    ; MOVELEFT(SystemFiles, 0, Names, 0, 120)
    LAO   KernelData::SystemFiles
    LDCI  0
    LLA   Names
    LDCI  0
    LDCI  120
    CXG   KERNEL, Kernel::MOVELEFT

    ; Missing := [ASSEMBLER..LINKER]
    LDCI  31
    LDCI  1
    ADJ   1
    STL   Missing

    ; Prepare(File, NIL, -1)
    LLA   File
    LDCN
    LDCI  1
    NGI
    CXG   FILEOPS, FileOps::PREPARE

    ; FOR Unit := 0 TO 32 DO
    LDCI  0
    LDCI  32
    STL   LastUnit
    STL   Unit

    WhileUnit:
    LDL   Unit
    LDL   LastUnit
    LEQI
    FJPL  EndUnit

    ; Entry := @Units[Unit]
    LAO   KernelData::Units
    LDL   Unit
    IXA   .sizeof(UnitEntry)
    STL   Entry

    ; Entry^ := ''
    LDL   Entry
    LCO   FindUnitsText
    ASTR  1, 7

    ; Entry^.IS_BLOCKED := Unit IN [4, 5, 9..30]
    LDL   Entry
    INC   UnitEntry::IS_BLOCKED
    LDL   Unit
    LDC   FindUnitsSet, 2
    LDCI  2
    INN
    STO

    ; Entry^.BLOCKS := 32767
    LDL   Entry
    INC   UnitEntry::BLOCKS
    LDCI  32767
    STO

    ; The next one.
    LDL   Unit
    INCI
    STL   Unit
    UJPL  WhileUnit

    EndUnit:
    ; FOR Unit := 0 TO 32 DO
    LDCI  0
    LDCI  32
    STL   LastUnit
    STL   Unit

    WhileUnit2:
    LDL   Unit
    LDL   LastUnit
    LEQI
    FJPL  EndUnit4

    ; Entry := @Units[Unit]
    LAO   KernelData::Units
    LDL   Unit
    IXA   .sizeof(UnitEntry)
    STL   Entry

    ; IF Entry^.IS_BLOCKED THEN
    LDL   Entry
    IND   UnitEntry::IS_BLOCKED
    FJPL  EndIsBlocked

    ; UNITCLEAR(Unit)
    LDL   Unit
    CXG   KERNEL, Kernel::UNITCLEAR

    ; IF IORESULT = NO_ERROR THEN
    LDCI  0
    CXG   KERNEL, Kernel::IORESULT
    LDCI  IoResult::NO_ERROR
    EQUI
    FJPL  EndIsBlocked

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

    ; IF Unit = Shared^.SYSTEM_UNIT THEN
    LDL   Unit
    LDO   KernelData::Shared
    IND   Syscom::SYSTEM_UNIT
    NFJ   ThenUnit
    UJPL  ElseUnit

    ThenUnit:
    ; SystemVolume := Entry^
    LAO   KernelData::SystemVolume
    LDL   Entry
    ASTR  0, 7
    UJPL  EndUnit2

    ElseUnit:
    ; IF Unit = 15 THEN
    LDL   Unit
    LDCI  15
    NFJ   ThenUnit2
    UJPL  EndUnit2

    ThenUnit2:
    ; Open(File, '#15:XDISK.MENU', TRUE, NIL)
    LLA   File
    LCO   Text15XdiskMenu
    LDCI  Register::REC
    LPR
    LDCI  1
    LDCN
    CXG   FILEOPS, FileOps::OPEN

    ; HasMenu := File.IS_OPEN
    LDL   File + FileInformation::IS_OPEN
    SRO   KernelData::HasMenu

    ; Close(File, NORMAL)
    LLA   File
    LDCI  Closing::NORMAL
    CXG   FILEOPS, FileOps::CLOSE

    EndUnit2:
    ; FOR Program := ASSEMBLER TO LINKER DO
    LDCI  SystemFile::ASSEMBLER
    LDCI  SystemFile::LINKER
    STL   LastProgram
    STL   Program

    WhileProgram:
    LDL   Program
    LDL   LastProgram
    LEQI
    FJPL  EndIsBlocked

    ; IF (Unit = Shared^.SYSTEM_UNIT) OR (Program IN Missing) THEN
    LDL   Unit
    LDO   KernelData::Shared
    IND   Syscom::SYSTEM_UNIT
    EQUI
    LDL   Program
    LDL   Missing
    LDCI  1
    INN
    LOR
    FJPL  EndUnit3

    ; Text := 0
    ; Concatenate(Text, Entry, 7)
    ; Concatenate(Text, Names[Program], 30)
    ; Name := Text
    LLA   Name
    LDCI  0
    STL   Text
    LLA   Text
    LDL   Entry
    LDCN
    LDCI  7
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Text
    LLA   Names
    LDL   Program
    IXA   12
    LDCN
    LDCI  30
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Text
    ASTR  0, 23

    ; Open(File, Name, TRUE, NIL)
    LLA   File
    LLA   Name
    LDCN
    LDCI  1
    LDCN
    CXG   FILEOPS, FileOps::OPEN

    ; IF File.IS_OPEN THEN
    LDL   File + FileInformation::IS_OPEN
    FJPL  EndIsOpen

    ; SystemFiles[Program] := Name
    LAO   KernelData::SystemFiles
    LDL   Program
    IXA   12
    LLA   Name
    ASTR  0, 23

    ; Missing := Missing - [Program]
    LDL   Missing
    LDCI  1
    LDL   Program
    DUP1
    SRS
    DIF
    ADJ   1
    STL   Missing

    EndIsOpen:
    ; Close(File, NORMAL)
    LLA   File
    LDCI  Closing::NORMAL
    CXG   FILEOPS, FileOps::CLOSE

    EndUnit3:
    ; The next one.
    LDL   Program
    INCI
    STL   Program
    UJPL  WhileProgram

    EndIsBlocked:
    ; The next one.
    LDL   Unit
    INCI
    STL   Unit
    UJPL  WhileUnit2

    EndUnit4:
    ; IF IsFirst AND (NOT IsRestart) THEN
    LOD   1, InitializeFrame::IsFirst
    LOD   1, InitializeFrame::IsRestart
    LNOT
    LAND
    FJPL  EndIsFirst

    ; PrefixVolume := SystemVolume
    LAO   KernelData::PrefixVolume
    LAO   KernelData::SystemVolume
    ASTR  0, 7

    EndIsFirst:
    ; Unit := FindVolume(SystemVolume, FALSE, Directory)
    LDCI  0
    LAO   KernelData::SystemVolume
    LDCI  0
    LLA   Directory
    CXG   FILEOPS, FileOps::FIND_VOLUME
    STL   Unit

    ; IF Directory = NIL THEN
    LDL   Directory
    LDCN
    NFJ   ThenDirectory
    UJPL  ElseDirectory

    ThenDirectory:
    ; SystemVolume := '#14'
    LAO   KernelData::SystemVolume
    LCO   Text14B
    ASTR  1, 7

    ; PrefixVolume := SystemVolume
    LAO   KernelData::PrefixVolume
    LAO   KernelData::SystemVolume
    ASTR  0, 7

    ; HasDate := FALSE
    LDCI  0
    STR   1, InitializeFrame::HasDate
    UJPL  EndDirectory

    ElseDirectory:
    ; HasDate := TRUE
    LDCI  1
    STR   1, InitializeFrame::HasDate

    ; Today := Directory^.ENTRIES[0].DATE
    LAO   KernelData::Today
    LDL   Directory
    LDCI  0
    IXA   .sizeof(VolumeEntry)
    INC   VolumeEntry::DATE
    MOV   0, .sizeof(Date)

    EndDirectory:
    ; NameUnit(1, 'CONSOLE')
    LDCI  1
    LCO   ConsoleText
    LDCI  Register::REC
    LPR
    CLP   Initialization::NAME_UNIT

    ; NameUnit(2, 'SYSTERM')
    LDCI  2
    LCO   SystermText
    LDCI  Register::REC
    LPR
    CLP   Initialization::NAME_UNIT

    ; NameUnit(3, 'GRAPHIC')
    LDCI  3
    LCO   GraphicText
    LDCI  Register::REC
    LPR
    CLP   Initialization::NAME_UNIT

    ; NameUnit(6, 'PRINTER')
    LDCI  6
    LCO   PrinterText
    LDCI  Register::REC
    LPR
    CLP   Initialization::NAME_UNIT

    ; NameUnit(7, 'REMIN')
    LDCI  7
    LCO   ReminText
    LDCI  Register::REC
    LPR
    CLP   Initialization::NAME_UNIT

    ; NameUnit(8, 'REMOUT')
    LDCI  8
    LCO   RemoutText
    LDCI  Register::REC
    LPR
    CLP   Initialization::NAME_UNIT

    ; NameUnit(31, 'TAPE')
    LDCI  31
    LCO   TapeText
    LDCI  Register::REC
    LPR
    CLP   Initialization::NAME_UNIT

    ; NameUnit(32, 'TP')
    LDCI  32
    LCO   TpText
    LDCI  Register::REC
    LPR
    CLP   Initialization::NAME_UNIT

    Exit:
    RPU   387
.endproc

;; Makes the standard files free again after an error, and the console's files standard.
.proc UnlockFiles
    ; PROCEDURE UnlockFiles
    WorkNow = 1  ; ^WorkState: <KernelData::Work>

    ProcedureHeader Exit, 1

    ; SwapFile^.LOCK.COUNT := 1
    ; SwapFile^.LOCK.TASKS := NIL
    LDO   KernelData::SwapFile
    INC   FileInformation::LOCK
    DUP1
    LDCI  1
    STO
    INC   Semaphore::TASKS
    LDCN
    STO

    ; InputFile^.LOCK.COUNT := 1
    ; InputFile^.LOCK.TASKS := NIL
    LDO   KernelData::InputFile
    INC   FileInformation::LOCK
    DUP1
    LDCI  1
    STO
    INC   Semaphore::TASKS
    LDCN
    STO

    ; OutputFile^.LOCK.COUNT := 1
    ; OutputFile^.LOCK.TASKS := NIL
    LDO   KernelData::OutputFile
    INC   FileInformation::LOCK
    DUP1
    LDCI  1
    STO
    INC   Semaphore::TASKS
    LDCN
    STO

    ; KeyboardFile^.LOCK.COUNT := 1
    ; KeyboardFile^.LOCK.TASKS := NIL
    LDO   KernelData::KeyboardFile
    INC   FileInformation::LOCK
    DUP1
    LDCI  1
    STO
    INC   Semaphore::TASKS
    LDCN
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

    ; WorkNow := @Work
    LAO   KernelData::Work
    STL   WorkNow

    ; WorkNow^.TEXT_FILE^.LOCK.COUNT := 1
    ; WorkNow^.TEXT_FILE^.LOCK.TASKS := NIL
    LDL   WorkNow
    IND   WorkState::TEXT_FILE
    INC   FileInformation::LOCK
    DUP1
    LDCI  1
    STO
    INC   Semaphore::TASKS
    LDCN
    STO

    ; WorkNow^.CODE_FILE^.LOCK.COUNT := 1
    ; WorkNow^.CODE_FILE^.LOCK.TASKS := NIL
    LDL   WorkNow
    IND   WorkState::CODE_FILE
    INC   FileInformation::LOCK
    DUP1
    LDCI  1
    STO
    INC   Semaphore::TASKS
    LDCN
    STO

    Exit:
    RPU   1
.endproc

    .byte $00                  ; not used

;; Makes the standard files, on the heap.
.proc MakeFiles
    ; PROCEDURE MakeFiles
    Window = 1   ; WORD: a file's window
    WorkNow = 2  ; ^WorkState: <KernelData::Work>

    ProcedureHeader Exit, 2

    ; PermanentPlaces := NIL
    LAO   KernelData::PermanentPlaces
    LDCN
    STO

    ; New(SwapFile, 32)
    LAO   KernelData::SwapFile
    LDCI  32
    CXG   HEAPOPS, HeapOps::NEW

    ; Prepare(SwapFile, NIL, -1)
    LDO   KernelData::SwapFile
    LDCN
    LDCI  1
    NGI
    CXG   FILEOPS, FileOps::PREPARE

    ; New(InputFile, 32)
    LAO   KernelData::InputFile
    LDCI  32
    CXG   HEAPOPS, HeapOps::NEW

    ; New(Window, 1)
    LLA   Window
    LDCI  1
    CXG   HEAPOPS, HeapOps::NEW

    ; Prepare(InputFile, Window, 0)
    LDO   KernelData::InputFile
    LDL   Window
    LDCI  0
    CXG   FILEOPS, FileOps::PREPARE

    ; New(OutputFile, 32)
    LAO   KernelData::OutputFile
    LDCI  32
    CXG   HEAPOPS, HeapOps::NEW

    ; New(Window, 1)
    LLA   Window
    LDCI  1
    CXG   HEAPOPS, HeapOps::NEW

    ; Prepare(OutputFile, Window, 0)
    LDO   KernelData::OutputFile
    LDL   Window
    LDCI  0
    CXG   FILEOPS, FileOps::PREPARE

    ; New(KeyboardFile, 32)
    LAO   KernelData::KeyboardFile
    LDCI  32
    CXG   HEAPOPS, HeapOps::NEW

    ; New(Window, 1)
    LLA   Window
    LDCI  1
    CXG   HEAPOPS, HeapOps::NEW

    ; Prepare(KeyboardFile, Window, 0)
    LDO   KernelData::KeyboardFile
    LDL   Window
    LDCI  0
    CXG   FILEOPS, FileOps::PREPARE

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

    ; WorkNow := @Work
    LAO   KernelData::Work
    STL   WorkNow

    ; New(WorkNow^.TEXT_FILE, 32)
    LDL   WorkNow
    INC   WorkState::TEXT_FILE
    LDCI  32
    CXG   HEAPOPS, HeapOps::NEW

    ; Prepare(WorkNow^.TEXT_FILE, NIL, -1)
    LDL   WorkNow
    IND   WorkState::TEXT_FILE
    LDCN
    LDCI  1
    NGI
    CXG   FILEOPS, FileOps::PREPARE

    ; New(WorkNow^.CODE_FILE, 32)
    LDL   WorkNow
    LDCI  32
    CXG   HEAPOPS, HeapOps::NEW

    ; Prepare(WorkNow^.CODE_FILE, NIL, -1)
    LDL   WorkNow
    IND   WorkState::CODE_FILE
    LDCN
    LDCI  1
    NGI
    CXG   FILEOPS, FileOps::PREPARE

    Exit:
    RPU   2
.endproc

;; Looks for a part of the work file, first by its usual name.
.proc FindWorkFile
    ; PROCEDURE FindWorkFile(File: ^FileInformation; NamePlace: WORD; Volume: ^STRING[7]; Title: ^STRING[15]; IsThere:
    ;     ^BOOLEAN)
    File = 42       ; ^FileInformation: the file
    NamePlace = 41  ; WORD: the usual name
    NameRec = 40    ; WORD: the name's segment
    Volume = 39     ; ^STRING[7]: its volume
    Title = 38      ; ^STRING[15]: its name
    IsThere = 37    ; ^BOOLEAN: whether there is one
    Name = 1        ; STRING[23]: the volume and the name
    Text = 13       ; STRING[23]: for the same
    Usual = 25      ; STRING[23]: the usual name

    ProcedureHeader Exit, 36

    ; Usual := the parameter
    LLA   Usual
    LLA   NameRec
    CSP   23

    ; Open(File, Usual, TRUE, NIL)
    LDL   File
    LLA   Usual
    LDCN
    LDCI  1
    LDCN
    CXG   FILEOPS, FileOps::OPEN

    ; IF NOT File^.IS_OPEN THEN
    LDL   File
    IND   FileInformation::IS_OPEN
    FJP   ThenIsOpen
    UJPL  EndIsOpen

    ThenIsOpen:
    ; IF Title^ <> '' THEN
    LDL   Title
    LCO   FindWorkFileText
    EQSTR 1, 0
    FJP   ThenIsOpen2
    UJPL  EndIsOpen

    ThenIsOpen2:
    ; Text := 0
    ; Concatenate(Text, Volume, 7)
    ; Concatenate(Text, ':', 8)
    ; Concatenate(Text, Title, 23)
    ; Name := Text
    LLA   Name
    LDCI  0
    STL   Text
    LLA   Text
    LDL   Volume
    LDCN
    LDCI  7
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Text
    LCO   FindWorkFileText2
    LDCI  Register::REC
    LPR
    LDCI  8
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Text
    LDL   Title
    LDCN
    LDCI  23
    CXG   STRINGOP, StringOps::CONCATENATE
    LLA   Text
    ASTR  0, 23

    ; Open(File, Name, TRUE, NIL)
    LDL   File
    LLA   Name
    LDCN
    LDCI  1
    LDCN
    CXG   FILEOPS, FileOps::OPEN

    EndIsOpen:
    ; IsThere^ := File^.IS_OPEN
    LDL   IsThere
    LDL   File
    IND   FileInformation::IS_OPEN
    STO

    ; IF IsThere^ THEN
    LDL   IsThere
    IND   0
    FJPL  EndIsThere

    ; Volume^ := File^.VOLUME
    LDL   Volume
    LDL   File
    INC   FileInformation::VOLUME
    ASTR  0, 7

    ; Title^ := File^.HEADER.TITLE
    LDL   Title
    LDL   File
    INC   FileInformation::HEADER + DirectoryEntry::TITLE
    ASTR  0, 15

    EndIsThere:
    ; Close(File, NORMAL)
    LDL   File
    LDCI  Closing::NORMAL
    CXG   FILEOPS, FileOps::CLOSE

    Exit:
    RPU   42
.endproc

    .byte $05                  ; not used

;; Clears what the compiler found, and looks for a work file.
.proc ClearWork
    ; PROCEDURE ClearWork
    WorkNow = 1  ; ^WorkState: <KernelData::Work>

    ProcedureHeader Exit, 1

    ; WorkNow := @Work
    LAO   KernelData::Work
    STL   WorkNow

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

    ; IF IsFirst AND (NOT IsRestart) THEN
    LOD   1, InitializeFrame::IsFirst
    LOD   1, InitializeFrame::IsRestart
    LNOT
    LAND
    FJPL  EndIsFirst

    ; WorkNow^.TEXT_NAME := ''
    LDL   WorkNow
    INC   WorkState::TEXT_NAME
    LCO   ClearWorkText
    ASTR  1, 15

    ; WorkNow^.CODE_NAME := ''
    LDL   WorkNow
    INC   WorkState::CODE_NAME
    LCO   ClearWorkText2
    ASTR  1, 15

    ; WorkNow^.WORK_NAME := ''
    LDL   WorkNow
    INC   WorkState::WORK_NAME
    LCO   ClearWorkText3
    ASTR  1, 15

    ; WorkNow^.TEXT_VOLUME := SystemVolume
    LDL   WorkNow
    INC   WorkState::TEXT_VOLUME
    LAO   KernelData::SystemVolume
    ASTR  0, 7

    ; WorkNow^.CODE_VOLUME := SystemVolume
    LDL   WorkNow
    INC   WorkState::CODE_VOLUME
    LAO   KernelData::SystemVolume
    ASTR  0, 7

    ; WorkNow^.WORK_VOLUME := SystemVolume
    LDL   WorkNow
    INC   WorkState::WORK_VOLUME
    LAO   KernelData::SystemVolume
    ASTR  0, 7

    EndIsFirst:
    ; FindWorkFile(WorkNow^.TEXT_FILE, '*SYSTEM.WRK.TEXT', WorkNow^.TEXT_VOLUME, WorkNow^.TEXT_NAME, WorkNow^.HAS_TEXT)
    LDL   WorkNow
    IND   WorkState::TEXT_FILE
    LCO   SystemWrkTextText
    LDCI  Register::REC
    LPR
    LDL   WorkNow
    INC   WorkState::TEXT_VOLUME
    LDL   WorkNow
    INC   WorkState::TEXT_NAME
    LDL   WorkNow
    INC   WorkState::HAS_TEXT
    CLP   Initialization::FIND_WORK_FILE

    ; FindWorkFile(WorkNow^.CODE_FILE, '*SYSTEM.WRK.CODE', WorkNow^.CODE_VOLUME, WorkNow^.CODE_NAME, WorkNow^.HAS_CODE)
    LDL   WorkNow
    IND   WorkState::CODE_FILE
    LCO   SystemWrkCodeText
    LDCI  Register::REC
    LPR
    LDL   WorkNow
    INC   WorkState::CODE_VOLUME
    LDL   WorkNow
    INC   WorkState::CODE_NAME
    LDL   WorkNow
    INC   WorkState::HAS_CODE
    CLP   Initialization::FIND_WORK_FILE

    ; WorkNow^.ESCAPE := Shared^.KEYS.WORD7.ESCAPE
    LDL   WorkNow
    INC   WorkState::ESCAPE
    LDO   KernelData::Shared
    INC   Syscom::KEYS + KeyControl::WORD7
    LDCI  KeyWord7Bits::ESCAPE_WIDTH
    LDCI  KeyWord7Bits::ESCAPE_BIT
    LDP
    STO

    ; WorkNow^.IS_SLOW := Shared^.MISCELLANEOUS.IS_SLOW
    LDL   WorkNow
    INC   WorkState::IS_SLOW
    LDO   KernelData::Shared
    INC   Syscom::MISCELLANEOUS
    LDCI  MiscellaneousFlagsBits::IS_SLOW_WIDTH
    LDCI  MiscellaneousFlagsBits::IS_SLOW_BIT
    LDP
    STO

    ; WorkNow^.IS_STUPID := Shared^.MISCELLANEOUS.IS_STUPID
    LDL   WorkNow
    INC   WorkState::IS_STUPID
    LDO   KernelData::Shared
    INC   Syscom::MISCELLANEOUS
    LDCI  MiscellaneousFlagsBits::IS_STUPID_WIDTH
    LDCI  MiscellaneousFlagsBits::IS_STUPID_BIT
    LDP
    STO

    Exit:
    RPU   1
.endproc

    .byte $00, $05             ; not used

;; Opens the standard files again.
.proc OpenConsole
    ; PROCEDURE OpenConsole
    Name = 1  ; STRING[23]: the console's name

    ProcedureHeader Exit, 12

    ; Close(SwapFile, NORMAL)
    LDO   KernelData::SwapFile
    LDCI  Closing::NORMAL
    CXG   FILEOPS, FileOps::CLOSE

    ; Close(Work.TEXT_FILE, NORMAL)
    LAO   KernelData::Work
    IND   WorkState::TEXT_FILE
    LDCI  Closing::NORMAL
    CXG   FILEOPS, FileOps::CLOSE

    ; Close(Work.CODE_FILE, NORMAL)
    LAO   KernelData::Work
    IND   WorkState::CODE_FILE
    LDCI  Closing::NORMAL
    CXG   FILEOPS, FileOps::CLOSE

    ; Close(InputFile, NORMAL)
    LDO   KernelData::InputFile
    LDCI  Closing::NORMAL
    CXG   FILEOPS, FileOps::CLOSE

    ; Close(OutputFile, NORMAL)
    LDO   KernelData::OutputFile
    LDCI  Closing::NORMAL
    CXG   FILEOPS, FileOps::CLOSE

    ; Name := 'CONSOLE:'
    LLA   Name
    LCO   ConsoleText2
    ASTR  1, 23

    ; Open(InputFile, Name, TRUE, NIL)
    LDO   KernelData::InputFile
    LLA   Name
    LDCN
    LDCI  1
    LDCN
    CXG   FILEOPS, FileOps::OPEN

    ; Open(OutputFile, Name, TRUE, NIL)
    LDO   KernelData::OutputFile
    LLA   Name
    LDCN
    LDCI  1
    LDCN
    CXG   FILEOPS, FileOps::OPEN

    ; IF IsFirst THEN
    LOD   1, InitializeFrame::IsFirst
    FJPL  EndIsFirst

    ; Open(KeyboardFile, 'SYSTERM:', TRUE, NIL)
    LDO   KernelData::KeyboardFile
    LCO   SystermText2
    LDCI  Register::REC
    LPR
    LDCI  1
    LDCN
    CXG   FILEOPS, FileOps::OPEN

    ; IF NOT IsRestart THEN
    LOD   1, InitializeFrame::IsRestart
    FJP   ThenIsFirst
    UJPL  EndIsFirst

    ThenIsFirst:
    ; UserLibrary := '*USERLIB.TEXT'
    LAO   KernelData::UserLibrary
    LCO   UserlibTextText
    ASTR  1, 23

    EndIsFirst:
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

    ; Files[2] := KeyboardFile
    LAO   KernelData::Files
    LDCI  2
    IXA   1
    LDO   KernelData::KeyboardFile
    STO

    ; Files[3] := NIL
    LAO   KernelData::Files
    LDCI  3
    IXA   1
    LDCN
    STO

    ; Files[4] := NIL
    LAO   KernelData::Files
    LDCI  4
    IXA   1
    LDCN
    STO

    ; Files[5] := NIL
    LAO   KernelData::Files
    LDCI  5
    IXA   1
    LDCN
    STO

    Exit:
    RPU   12
.endproc

    .byte $00                  ; not used

;; Initializes the system: its variables, the units, the characters, the screen and the files.
.proc Initialize
    ; PROCEDURE Initialize(IsFirst: BOOLEAN)
    .using InitializeFrame

    ProcedureHeader Exit, 36

    ; IsRestart := IsFirst AND (Signature = '99/4')
    LDL   IsFirst
    LAO   KernelData::Signature
    LCO   Text994
    EQBYT 1, 0, 4
    LAND
    STL   IsRestart

    ; IF NOT IsRestart THEN
    LDL   IsRestart
    FJP   ThenIsRestart
    UJPL  EndIsRestart

    ThenIsRestart:
    ; Signature := '99/4'
    LAO   KernelData::Signature
    LCO   Text994B
    MOV   1, 2

    EndIsRestart:
    ; FILLCHAR(Months, 0, 64, 0)
    LLA   Months
    LDCI  0
    LDCI  64
    LDCI  0
    CXG   KERNEL, Kernel::FILLCHAR

    ; Months[1] := 'Jan'
    LLA   Months
    LDCI  1
    IXA   2
    LCO   JanText
    ASTR  1, 3

    ; Months[2] := 'Feb'
    LLA   Months
    LDCI  2
    IXA   2
    LCO   FebText
    ASTR  1, 3

    ; Months[3] := 'Mar'
    LLA   Months
    LDCI  3
    IXA   2
    LCO   MarText
    ASTR  1, 3

    ; Months[4] := 'Apr'
    LLA   Months
    LDCI  4
    IXA   2
    LCO   AprText
    ASTR  1, 3

    ; Months[5] := 'May'
    LLA   Months
    LDCI  5
    IXA   2
    LCO   MayText
    ASTR  1, 3

    ; Months[6] := 'Jun'
    LLA   Months
    LDCI  6
    IXA   2
    LCO   JunText
    ASTR  1, 3

    ; Months[7] := 'Jul'
    LLA   Months
    LDCI  7
    IXA   2
    LCO   JulText
    ASTR  1, 3

    ; Months[8] := 'Aug'
    LLA   Months
    LDCI  8
    IXA   2
    LCO   AugText
    ASTR  1, 3

    ; Months[9] := 'Sep'
    LLA   Months
    LDCI  9
    IXA   2
    LCO   SepText
    ASTR  1, 3

    ; Months[10] := 'Oct'
    LLA   Months
    LDCI  10
    IXA   2
    LCO   OctText
    ASTR  1, 3

    ; Months[11] := 'Nov'
    LLA   Months
    LDCI  11
    IXA   2
    LCO   NovText
    ASTR  1, 3

    ; Months[12] := 'Dec'
    LLA   Months
    LDCI  12
    IXA   2
    LCO   DecText
    ASTR  1, 3

    ; Digits := ['0'..'9']
    LAO   KernelData::Digits
    LDC   InitializeSet, 4
    LDCI  4
    ADJ   4
    STM   4

    ; SystemVolume := '#4'
    LAO   KernelData::SystemVolume
    LCO   Text4
    ASTR  1, 7

    ; IF IsFirst THEN
    LDL   IsFirst
    FJPL  ElseIsFirst

    ; MakeFiles
    CLP   Initialization::MAKE_FILES
    UJPL  EndIsFirst

    ElseIsFirst:
    ; UnlockFiles
    CLP   Initialization::UNLOCK_FILES

    EndIsFirst:
    ; Next := LockedSegment^.NEXT
    LDO   KernelData::LockedSegment
    IND   Sib::NEXT
    STL   Next

    WhileNext:
    ; WHILE Next <> LockedSegment DO
    LDL   Next
    LDO   KernelData::LockedSegment
    EFJ   ThenNext
    UJPL  EndNext

    ThenNext:
    ; IF (Next^.NAME <> 'REALOPS ') OR (NOT UsesReals) THEN
    LDL   Next
    INC   Sib::NAME
    LCO   RealopsText
    EQBYT 1, 0, 8
    BNOT
    LDO   KernelData::UsesReals
    LNOT
    LOR
    FJPL  EndName

    ; Next^.RESIDENCY := 0
    LDL   Next
    INC   Sib::RESIDENCY
    LDCI  0
    STO

    EndName:
    ; Next := Next^.NEXT
    LDL   Next
    IND   Sib::NEXT
    STL   Next
    UJPL  WhileNext

    EndNext:
    ; IsPrompting := FALSE
    LDCI  0
    SRO   KernelData::IsPrompting

    ; IsStopping := FALSE
    LDCI  0
    SRO   KernelData::IsStopping

    ; NoRoom := FALSE
    LDCI  0
    SRO   KernelData::NoRoom

    ; IsSwapped := FALSE
    LDCI  0
    SRO   KernelData::IsSwapped

    ; ChangedUnits := []
    LAO   KernelData::ChangedUnits
    LDCI  0
    ADJ   3
    STM   3

    ; FindUnits
    CLP   Initialization::FIND_UNITS

    ; ReadSettings
    CLP   Initialization::READ_SETTINGS

    ; FindCharacters
    CLP   Initialization::FIND_CHARACTERS

    ; SetUp
    CXG   SCREENOP, ScreenOps::SET_UP

    ; OpenConsole
    CLP   Initialization::OPEN_CONSOLE

    ; IF IsFirst THEN
    LDL   IsFirst
    FJPL  EndIsFirst2

    ; SetUp
    CXG   COMMANDI, CommandIo::SET_UP

    EndIsFirst2:
    ; ClearWork
    CLP   Initialization::CLEAR_WORK

    ; ClearScreen
    CXG   SCREENOP, ScreenOps::CLEAR_SCREEN

    ; IF IsFirst AND (NOT IsRestart) THEN
    LDL   IsFirst
    LDL   IsRestart
    LNOT
    LAND
    FJPL  ElseIsFirst2

    ; MoveTo(0, 8)
    LDCI  0
    LDCI  8
    CXG   SCREENOP, ScreenOps::MOVE_TO

    ; IF HasDate THEN
    LDL   HasDate
    FJPL  EndHasDate

    ; WriteString(Files.1, 'Welcome ', 0)
    LDE   KERNEL, KernelData::Files + 1
    LCO   WelcomeText
    LDCI  Register::REC
    LPR
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING

    ; WriteString(Files.1, SystemVolume, 0)
    LDE   KERNEL, KernelData::Files + 1
    LAO   KernelData::SystemVolume
    LDCN
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING

    ; WriteString(Files.1, ', to', 0)
    LDE   KERNEL, KernelData::Files + 1
    LCO   ToText
    LDCI  Register::REC
    LPR
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING

    ; WriteLine(Files.1)
    LDE   KERNEL, KernelData::Files + 1
    CXG   PASCALIO, PascalIo::WRITE_LINE

    EndHasDate:
    ; WriteCharacter(Files.1, RETURN, 0)
    LDE   KERNEL, KernelData::Files + 1
    LDCI  Character::RETURN
    LDCI  0
    CXG   EXTRAIO, ExtraIo::WRITE_CHARACTER

    ; WriteString(Files.1, 'U.C.S.D.  p-System  IV.0', 0)
    LDE   KERNEL, KernelData::Files + 1
    LCO   UCSDText
    LDCI  Register::REC
    LPR
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING

    ; Over the end of the GROM.
    UJPL  NextGromPart
    .byte $00                  ; not used

    NextGrom $DE77

    NextGromPart:
    ; WriteCharacter(Files.1, RETURN, 0)
    LDE   KERNEL, KernelData::Files + 1
    LDCI  Character::RETURN
    LDCI  0
    CXG   EXTRAIO, ExtraIo::WRITE_CHARACTER

    ; WriteLine(Files.1)
    LDE   KERNEL, KernelData::Files + 1
    CXG   PASCALIO, PascalIo::WRITE_LINE

    ; IF HasDate THEN
    LDL   HasDate
    FJPL  EndHasDate2

    ; Day := @Today
    LAO   KernelData::Today
    STL   Day

    ; WriteString(Files.1, 'Current date is ', 0)
    LDE   KERNEL, KernelData::Files + 1
    LCO   CurrentDateIsText
    LDCI  Register::REC
    LPR
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING

    ; WriteInteger(Files.1, Day^.DAY, 0)
    LDE   KERNEL, KernelData::Files + 1
    LDL   Day
    LDCI  DateBits::DAY_WIDTH
    LDCI  DateBits::DAY_BIT
    LDP
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_INTEGER

    ; WriteCharacter(Files.1, '-', 0)
    LDE   KERNEL, KernelData::Files + 1
    LDCI  '-'
    LDCI  0
    CXG   EXTRAIO, ExtraIo::WRITE_CHARACTER

    ; WriteString(Files.1, Months[Day^.MONTH], 0)
    LDE   KERNEL, KernelData::Files + 1
    LLA   Months
    LDL   Day
    LDCI  DateBits::MONTH_WIDTH
    LDCI  DateBits::MONTH_BIT
    LDP
    IXA   2
    LDCN
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING

    ; WriteCharacter(Files.1, '-', 0)
    LDE   KERNEL, KernelData::Files + 1
    LDCI  '-'
    LDCI  0
    CXG   EXTRAIO, ExtraIo::WRITE_CHARACTER

    ; WriteInteger(Files.1, Day^.YEAR, 0)
    LDE   KERNEL, KernelData::Files + 1
    LDL   Day
    LDCI  DateBits::YEAR_WIDTH
    LDCI  DateBits::YEAR_BIT
    LDP
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_INTEGER

    ; WriteLine(Files.1)
    LDE   KERNEL, KernelData::Files + 1
    CXG   PASCALIO, PascalIo::WRITE_LINE

    EndHasDate2:
    UJPL  Exit

    ElseIsFirst2:
    ; WriteCharacter(Files.1, RETURN, 0)
    LDE   KERNEL, KernelData::Files + 1
    LDCI  Character::RETURN
    LDCI  0
    CXG   EXTRAIO, ExtraIo::WRITE_CHARACTER

    ; WriteString(Files.1, 'System re-initialized', 0)
    LDE   KERNEL, KernelData::Files + 1
    LCO   SystemReInitializedText
    LDCI  Register::REC
    LPR
    LDCI  0
    CXG   PASCALIO, PascalIo::WRITE_STRING

    ; WriteLine(Files.1)
    LDE   KERNEL, KernelData::Files + 1
    CXG   PASCALIO, PascalIo::WRITE_LINE

    Exit:
    RPU   37
.endproc

;; The constants of <InitializationCode>: first where the reals that need converting are, and how many.
ConstantPool:
    .dbyt 1, 0

;; A text of <FindCharacters>.
SystemCharacText:
    String "*SYSTEM.CHARAC", $43

;; A text of <FindCharacters>.
Text14:
    String "#14"

;; A text of <FindCharacters>.
Text14SystemCharac:
    String "#14:SYSTEM.CHARAC"

;; A text of <ReadSettings>.
SystemMiscinfoText:
    String "*SYSTEM.MISCINFO", $4F

;; A text of <ReadSettings>.
Text14SystemMiscinfo:
    String "#14:SYSTEM.MISCINFO"

;; A text of <FindUnits>.
SystemAssmblerText:
    String ":SYSTEM.ASSMBLER", $52

;; A text of <FindUnits>.
SystemCompilerText:
    String ":SYSTEM.COMPILER", $52

;; A text of <FindUnits>.
SystemEditorText:
    String ":SYSTEM.EDITOR", $52

;; A text of <FindUnits>.
SystemFilerText:
    String ":SYSTEM.FILER"

;; A text of <FindUnits>.
SystemLinkerText:
    String ":SYSTEM.LINKER", $52

;; A text of <FindUnits>.
FindUnitsText:
    String ""

;; A set of <FindUnits>.
FindUnitsSet:
    .dbyt $FE30, $7FFF

;; A text of <FindUnits>.
Text15XdiskMenu:
    String "#15:XDISK.MENU", $55

;; A text of <FindUnits>.
Text14B:
    String "#14"

;; A text of <FindUnits>.
ConsoleText:
    String "CONSOLE"

;; A text of <FindUnits>.
SystermText:
    String "SYSTERM"

;; A text of <FindUnits>.
GraphicText:
    String "GRAPHIC"

;; A text of <FindUnits>.
PrinterText:
    String "PRINTER"

;; A text of <FindUnits>.
ReminText:
    String "REMIN"

;; A text of <FindUnits>.
RemoutText:
    String "REMOUT", $54

;; A text of <FindUnits>.
TapeText:
    String "TAPE", $45

;; A text of <FindUnits>.
TpText:
    String "TP", $50

;; A text of <FindWorkFile>.
FindWorkFileText:
    String ""

;; A text of <FindWorkFile>.
FindWorkFileText2:
    String ":"

;; A text of <ClearWork>.
ClearWorkText:
    String ""

;; A text of <ClearWork>.
ClearWorkText2:
    String ""

;; A text of <ClearWork>.
ClearWorkText3:
    String ""

;; A text of <ClearWork>.
SystemWrkTextText:
    String "*SYSTEM.WRK.TEXT", $54

;; A text of <ClearWork>.
SystemWrkCodeText:
    String "*SYSTEM.WRK.CODE", $45

;; A text of <OpenConsole>.
ConsoleText2:
    String "CONSOLE:", $3A

;; A text of <OpenConsole>.
SystermText2:
    String "SYSTERM:", $3A

;; A text of <OpenConsole>.
UserlibTextText:
    String "*USERLIB.TEXT"

;; Characters of <Initialize>.
Text994:
    .byte "99/4"

;; Characters of <Initialize>.
Text994B:
    .byte "99/4"

;; A text of <Initialize>.
JanText:
    String "Jan"

;; A text of <Initialize>.
FebText:
    String "Feb"

;; A text of <Initialize>.
MarText:
    String "Mar"

;; A text of <Initialize>.
AprText:
    String "Apr"

;; A text of <Initialize>.
MayText:
    String "May"

;; A text of <Initialize>.
JunText:
    String "Jun"

;; A text of <Initialize>.
JulText:
    String "Jul"

;; A text of <Initialize>.
AugText:
    String "Aug"

;; A text of <Initialize>.
SepText:
    String "Sep"

;; A text of <Initialize>.
OctText:
    String "Oct"

;; A text of <Initialize>.
NovText:
    String "Nov"

;; A text of <Initialize>.
DecText:
    String "Dec"

;; A set of <Initialize>.
InitializeSet:
    .dbyt $0000, $0000, $0000, $03FF

;; A text of <Initialize>.
Text4:
    String "#4", $34

;; Characters of <Initialize>.
RealopsText:
    .byte "REALOPS "

;; A text of <Initialize>.
WelcomeText:
    String "Welcome ", $20

;; A text of <Initialize>.
ToText:
    String ", to", $6F

;; A text of <Initialize>.
UCSDText:
    String "U.C.S.D.  p-System  IV.0", $30

;; A text of <Initialize>.
CurrentDateIsText:
    String "Current date is ", $20

;; A text of <Initialize>.
SystemReInitializedText:
    String "System re-initialized"

;; The procedure dictionary of <InitializationCode>: where each procedure's data size is, in words, the last procedure
;; first.
ProcedureDictionary:
    .dbyt (OpenConsole + 2 - SegmentStart) / 2 ; 10
    .dbyt (FindWorkFile + 2 - SegmentStart) / 2 ; 9
    .dbyt (ClearWork + 2 - SegmentStart) / 2 ; 8
    .dbyt (MakeFiles + 2 - SegmentStart) / 2 ; 7
    .dbyt (UnlockFiles + 2 - SegmentStart) / 2 ; 6
    .dbyt (NameUnit + 2 - SegmentStart) / 2  ; 5
    .dbyt (FindUnits + 2 - SegmentStart) / 2 ; 4
    .dbyt (ReadSettings + 2 - SegmentStart) / 2 ; 3
    .dbyt (FindCharacters + 2 - SegmentStart) / 2 ; 2
    .dbyt (Initialize + 2 - SegmentStart) / 2 ; 1

;; How many entries <ProcedureDictionary> has.
ProcedureCount:
    .dbyt 10

;; Where <InitializationCode> ends, without the list of the segments that it uses.
SegmentEnd:

.endscope
