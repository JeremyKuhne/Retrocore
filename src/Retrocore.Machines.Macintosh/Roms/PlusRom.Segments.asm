; retrocore: style=strict
;; Macintosh Plus and SE ROMs: the Segment Loader ($40F456-$40F72B and $409896-$409B75)
;;
;; A program is a file whose resources of the type <CODE_RESOURCE> are its segments. A call from one segment to another
;; goes through the jump table, which has 8 bytes for each routine that is called that way (<LoadedEntry>,
;; <UnloadedEntry>). As long as the routine's segment isn't loaded, its entry's code calls <LoadSeg>, which loads the
;; segment and makes a jump to the routine of each of its entries. The jump table is in segment 0 (<SegmentZero>), and
;; goes above the application's globals when the program starts.
;;
;; *Inside Macintosh*, Volume II (INSIDEMAC2), describes the segments and the calls.

;; A type of resource, 'CODE': a program's segment.
CODE_RESOURCE = 'C' << 24 | 'O' << 16 | 'D' << 8 | 'E'

;; The instruction `jmp` with an address of 32 bits, as a jump table's entry has it for a loaded segment.
JUMP_INSTRUCTION = $4EF9

;; The instruction `move.w #n,-[a7]`, as a jump table's entry has it to give <LoadSeg> the segment's number.
PUSH_INSTRUCTION = $3F3C

;; The bytes of a program's name in <CurApName>.
PROGRAM_NAME_BYTES = 32

;; The first word of a <LaunchBlock>'s options, 'LC', without which it has none.
LAUNCH_OPTIONS = 'L' << 8 | 'C'

;; Of the second byte of <LaunchBlock::FINDER_FLAGS>, set to open the program's resources for reading only.
READ_ONLY_BIT = 6

;; What <IoParam::PERMISSION> has to open a file for reading only.
READ_ONLY = 1

;; What <IoParam::CONTROL_CODE> has to tell a driver that the program that uses it ends.
CONTROL_GOODBYE = -1

;; Of <DeviceEntry::FLAGS>, set for a driver that wants <CONTROL_GOODBYE>.
WANTS_GOODBYE_BIT = Takes::GOODBYE_BIT

;; How far under the end of RAM the second sound buffer starts.
SECOND_SOUND_BUFFER = $5F00

;; How far under the end of RAM the second screen starts.
SECOND_SCREEN_BUFFER = $D900

;; The error numbers of <SysError>: a segment, or a program, that can't be loaded.
.enum LoadError
    ;; A segment can't be loaded.
    SEGMENT = 15
    ;; A program can't be started.
    PROGRAM = 26
.endenum

;; The entry of a routine in the jump table while its segment isn't loaded. A call goes to <UnloadedEntry::PUSH>.
.enum UnloadedEntry
    ;; Where the routine is in its segment, after the segment's first 4 bytes: a word.
    OFFSET = 0
    ;; <PUSH_INSTRUCTION>: a word.
    PUSH = 2
    ;; The segment's number: a word.
    SEGMENT = 4
    ;; The trap word that calls <LoadSeg>.
    LOAD = 6
.endenum

;; The entry of a routine while its segment is loaded. A call goes to <LoadedEntry::JUMP>.
.enum LoadedEntry
    ;; The segment's number: a word.
    SEGMENT = 0
    ;; <JUMP_INSTRUCTION>: a word.
    JUMP = 2
    ;; The routine's address.
    ROUTINE = 4
.endenum

;; The first 4 bytes of a segment other than 0. Its code comes after them.
.enum SegmentHeader
    ;; Where the segment's entries start in the jump table, in bytes: a word.
    FIRST_ENTRY = 0
    ;; How many entries it has: a word.
    ENTRIES = 2
.endenum

;; The bytes of a <SegmentHeader>.
SEGMENT_HEADER_BYTES = 4

;; Segment 0. The jump table comes after these 16 bytes.
.enum SegmentZero
    ;; The bytes above where A5 points: the program's parameters and the jump table.
    ABOVE = 0
    ;; The bytes of the application's globals, which are below where A5 points.
    BELOW = 4
    ;; The bytes of the jump table.
    TABLE_BYTES = 8
    ;; How far the jump table is past where A5 points.
    TABLE_OFFSET = 12
.endenum

;; What <ChainRoutine::LaunchRoutine> and <ChainRoutine> are given. The options, from <LaunchBlock::MARK> on, are those
;; of System file 4.1 and later (MACTN87), which the ROM uses one of.
.enum LaunchBlock
    ;; The address of the program's name.
    NAME = 0
    ;; Which screen and sound buffers to use: a word, 0 for the usual ones, above 0 for the second sound buffer, or
    ;; below 0 for the second screen too.
    BUFFERS = 4
    ;; <LAUNCH_OPTIONS> if the rest is there: a word.
    MARK = 6
    ;; How many bytes follow: a long.
    OPTION_BYTES = 8
    ;; The file's flags for the Finder, of whose second byte <READ_ONLY_BIT> is used here.
    FINDER_FLAGS = 12
.endenum

;; The program's parameters, from where A5 points.
.enum ProgramParameters
    ;; Kept for the program's standard input: a long.
    INPUT = 8
    ;; Kept for the standard output: a long.
    OUTPUT = 12
    ;; A handle to what the Finder gives the program, the files to open or print.
    FINDER = 16
.endenum

;; Loads a segment and has its entries in the jump table jump to its routines: the LoadSeg trap. The entry's code calls
;; it, and runs again after it, now as a jump. The segment is locked, and, if it wasn't, first moved to the end of the
;; heap for <MoveSegmentsHigh>. Without the segment, the computer stops with <LoadError::SEGMENT>.
;; In: 4(a7) = the segment's number, a word
;; Out: a7 = without the parameter
;; Keeps: d0-d7, a0-a6
.proc LoadSeg
    movem.l d0-d2/a0-a1,-[a7]
    move.w [4 + 5 * 4,a7],d0
    bsr GetSegment
    beq Failed
    .if SE_ROM
    Trap HGetState
    btst #7,d0
    .else
    btst #LOCKED_BIT,[a0]
    .endif
    bne Locked
    tst.b [MoveSegmentsHigh].w
    beq Lock
    Trap MoveHHi
    Lock:
    .if SE_ROM
    Trap HLock
    Locked:
    move.l [a0],d0
    Trap StripAddress
    movea.l d0,a0
    .else
    bset #LOCKED_BIT,[a0]

    ; The master pointer's first byte is its flags.
    Locked:
    move.l [a0],-[a7]
    clr.b [a7]
    movea.l [a7]+,a0
    .endif

    ; The segment's first entry, unless it is a jump already.
    movea.l a5,a1
    adda.w [CurJTOffset].w,a1
    adda.w [a0],a1
    cmpi.w #JUMP_INSTRUCTION,[LoadedEntry::JUMP,a1]
    beq Patched
    move.w [SegmentHeader::ENTRIES,a0],d0
    beq Patched
    move.w [4 + 5 * 4,a7],d1
    moveq #0,d2
    NextEntry:
    move.w [a1]+,d2 ; <UnloadedEntry::OFFSET>
    move.w d1,[LoadedEntry::SEGMENT - UnloadedEntry::PUSH,a1]
    move.w #JUMP_INSTRUCTION,[a1]+
    pea [SEGMENT_HEADER_BYTES,a0,d2.l]
    move.l [a7]+,[a1]+
    subq.w #1,d0
    bne NextEntry

    ; Returns to the start of the entry's code, 6 bytes back, which the parameter makes room for.
    Patched:
    movea.l [5 * 4,a7],a1
    subq.l #UnloadedEntry::LOAD + 2 - UnloadedEntry::PUSH,a1
    move.l a1,[5 * 4 + 2,a7]
    movem.l [a7]+,d0-d2/a0-a1
    addq.w #2,a7
    tst.b [BreakOnLoad].w
    beq Return
    Trap Debugger
    Return:
    rts
    Failed:
    moveq #LoadError::SEGMENT,d0
    Trap SysError
    Trap Debugger
.endproc

;; Gets a segment of the program, loaded.
;; In: d0 = its number, a word
;; Out: a0 = a handle to it, or 0, d0 = the same, zero = set for 0
;; Keeps: d3-d7, a2-a6
.proc GetSegment
    .if SE_ROM
    st [ResLoad].w
    .endif
    subq.w #4,a7
    move.l #CODE_RESOURCE,-[a7]
    move.w d0,-[a7]
    .if SE_ROM = 0
    st [ResLoad].w
    .endif
    Trap GetResource
    movea.l [a7]+,a0
    move.l a0,d0
    rts
.endproc

;; Unlocks a segment, and has its entries in the jump table load it again: the UnloadSeg trap. Its memory can be used
;; for something else from then on. Nothing happens if it isn't loaded.
;; In: 4(a7) = the address of the entry's code of any of its routines, <LoadedEntry::JUMP>
;; Out: a7 = without the parameter
;; Keeps: d3-d7, a2-a6
.proc UnloadSeg
    movea.l [4,a7],a0
    cmpi.w #JUMP_INSTRUCTION,[a0]
    bne Return
    move.w [LoadedEntry::SEGMENT - LoadedEntry::JUMP,a0],d0
    bsr GetSegment
    .if SE_ROM
    Trap HUnlock
    .else
    bclr #LOCKED_BIT,[a0]
    .endif
    movea.l [a0],a0

    ; Goes through its entries.
    movea.l a5,a1
    adda.w [CurJTOffset].w,a1
    adda.w [a0],a1
    move.w [SegmentHeader::ENTRIES,a0],d0
    beq Return
    NextEntry:
    move.w [a1],d1 ; <LoadedEntry::SEGMENT>
    move.l [LoadedEntry::ROUTINE,a1],d2
    sub.l a0,d2
    subq.l #SEGMENT_HEADER_BYTES,d2
    move.w d2,[a1]+
    move.w #PUSH_INSTRUCTION,[a1]+
    move.w d1,[a1]+
    move.w #Traps::LoadSeg,[a1]+
    subq.w #1,d0
    bne NextEntry
    Return:
    move.l [a7]+,[a7]
    rts
.endproc

.if SE_ROM
;; Checks if a routine is in the memory for programs, from <ApplZone> to <BufPtr>.
;; In: d0 = its address
;; Out: d0 = 0 if it is there, otherwise its address without the first byte, zero = set if it is there, or for an
;;   address of 0
;; Keeps: d1-d7, a0-a7
.proc IsProgramRoutine
    Trap StripAddress
    cmp.l [ApplZone].w,d0
    bcs Elsewhere
    cmp.l [BufPtr].w,d0
    bcc Elsewhere
    moveq #0,d0
    Elsewhere:
    tst.l d0
    rts
.endproc
.endif

;; Takes the tasks whose routines are in the application's heap out of the vertical blanking's queue. The address is
;; compared with <ROMBase>, or in the Macintosh SE with <BufPtr>, so that a routine above the heap counts too.
;; Out: d0 = 0
;; Keeps: d1-d7, a2-a6
.proc RemoveProgramTasks
    movea.l [VBLQueue + Queue::HEAD].w,a1
    Next:
    move.l a1,d0
    beq Return
    movea.l a1,a0
    movea.l [a0],a1
    move.l [Task::ROUTINE,a0],d0
    .if SE_ROM
    bsr IsProgramRoutine
    bne Next
    .else
    and.l [Lo3Bytes].w,d0
    cmp.l [ApplZone].w,d0
    bcs Next
    cmp.l [ROMBase].w,d0
    bcc Next
    .endif
    Trap VRemove
    bra Next
    Return:
    rts
.endproc

;; Goes on with <ChainRoutine> for a program that uses the second sound buffer: the stack is to start under it.
SecondSoundBuffer:
    move.l [MemTop].w,d0
    subi.l #SECOND_SOUND_BUFFER,d0
    bra.w ChainRoutine::LimitStack

;; Starts a program in place of the one that runs: the Chain trap. The heap stays as it is, unlike with
;; <ChainRoutine::LaunchRoutine>. It doesn't return; without the file or its segment 0, the computer stops with
;; <LoadError::PROGRAM>.
;; In: a0 = a <LaunchBlock>
.proc ChainRoutine
    clr.w [IsLaunch].w
    bra Start

    ;; Starts a program in place of the one that runs, with an empty heap: the Launch trap. Of the heap, only the desk
    ;; scrap is kept.
    ;; In: a0 = a <LaunchBlock>
    LaunchRoutine:
    st [IsLaunch].w

    ; Tells the drivers that want to know that the program ends.
    movem.l d0-d1/a0-a1,-[a7]
    suba.w #IO_PARAM_BYTES,a7
    move.w #CONTROL_GOODBYE,[IoParam::CONTROL_CODE,a7]
    movea.l [UTableBase].w,a1
    move.w [UnitCount].w,d1
    NextDriver:
    move.l [a1]+,d0
    beq Skip
    movea.l d0,a0
    movea.l [a0],a0
    btst #WANTS_GOODBYE_BIT,[DeviceEntry::FLAGS,a0]
    beq Skip
    move.w [DeviceEntry::REFERENCE,a0],[IoParam::REFERENCE,a7]
    movea.l a7,a0
    Trap Control
    Skip:
    subq.w #1,d1
    bne NextDriver
    adda.w #IO_PARAM_BYTES,a7
    movem.l [a7]+,d0-d1/a0-a1

    ; The new program's name and buffers.
    Start:
    movea.l a0,a3
    movea.l [a3]+,a0 ; <LaunchBlock::NAME>
    move.w [a3]+,[CurPageOption].w ; <LaunchBlock::BUFFERS>
    lea [CurApName].w,a1
    moveq #PROGRAM_NAME_BYTES,d0
    Trap BlockMove
    .if SE_ROM
    moveq #0,d3
    cmpi.w #LAUNCH_OPTIONS,[a3]+ ; <LaunchBlock::MARK>
    bne NoOptions
    addq.w #4,a3
    move.w [a3]+,d3
    NoOptions:
    .endif

    ; The old one's resources.
    move.w [CurApRefNum].w,d0
    ble Closed
    move.w d0,-[a7]
    Trap CloseResFile
    clr.w [CurApRefNum].w

    ; The stack starts at the end of the memory for programs for now. A launch keeps the desk scrap there, and its size,
    ; while the heap is made anew.
    Closed:
    movea.l [BufPtr].w,a7
    clr.l [StackLow].w
    tst.w [IsLaunch].w
    beq OpenProgram
    move.l [ScrapHandle].w,d0
    ble ClearHooks
    movea.l d0,a0
    Trap GetHandleSize

    ; An even number of bytes.
    addq.l #1,d0
    bclr #0,d0
    suba.l d0,a7
    movea.l a7,a1
    movea.l [a0],a0
    move.l d0,-[a7]
    Trap BlockMove

    ; Forgets the routines that the old program may have set.
    ClearHooks:
    clr.l [DragHook].w
    clr.l [DeskHook].w
    lea [AccessoryCloseHook].w,a0
    clr.l [a0]+
    clr.l [a0]+ ; the next two longs too
    clr.l [a0]+
    clr.w [InSystemTask].w
    clr.l [ResErrProc].w
    clr.l [EjectHook].w
    bsr.w RemoveProgramTasks
    Trap InitApplZone
    clr.w [CurApRefNum].w
    tst.l [ScrapHandle].w
    ble InstallDrivers

    ; Copies the scrap to the new heap.
    move.l [a7]+,d1
    move.l d1,d0
    Trap NewHandle
    move.l a0,[ScrapHandle].w
    move.l d1,d0
    movea.l [a0],a1
    movea.l a7,a0
    Trap BlockMove
    adda.l d1,a7
    InstallDrivers:
    Trap RDrvrInstall

    ; Opens the program's resources, for reading only if the options say so.
    OpenProgram:
    .if SE_ROM
    subq.w #2,a7
    .else
    subq.l #2,a7
    .endif
    pea [CurApName].w
    .if SE_ROM
    moveq #0,d0
    btst #READ_ONLY_BIT,d3
    .else
    cmpi.w #LAUNCH_OPTIONS,[a3]+ ; <LaunchBlock::MARK>
    bne Open
    addq.l #LaunchBlock::FINDER_FLAGS + 1 - LaunchBlock::OPTION_BYTES,a3
    btst #READ_ONLY_BIT,[a3]+
    .endif
    beq Open
    .if SE_ROM
    moveq #1,d0
    Open:
    move.b d0,[ResourcePermission].w
    .else
    move.b #READ_ONLY,[ResourcePermission].w
    Open:
    .endif
    Trap OpenResFile
    move.w [a7]+,[CurApRefNum].w
    ble.w StartFailed

    ; Segment 0.
    moveq #0,d0
    bsr.w GetSegment
    beq.w StartFailed
    move.l a0,[SegmentZeroHandle].w
    movea.l [a0],a0

    ; The stack starts under the buffers that the program uses.
    tst.w [CurPageOption].w
    beq HasStack
    bpl.w SecondSoundBuffer
    move.l [MemTop].w,d0
    subi.l #SECOND_SCREEN_BUFFER,d0
    LimitStack:
    cmp.l a7,d0
    bge HasStack
    movea.l d0,a7
    HasStack:
    movea.l [StartProgramVector].w,a3
    jmp [a3]
.endproc

;; Sets up a program's globals, jump table and stack, and runs its first routine: the routine of trap $A0F8, which
;; <ChainRoutine> goes to through the trap table. When the program returns, it goes on with <ExitToShell>.
;; In: a0 = segment 0, a <SegmentZero>, a7 = the end of the memory that the program can use
.proc StartProgram
    suba.l [a0]+,a7 ; <SegmentZero::ABOVE>
    movea.l a7,a5
    suba.l [a0]+,a7 ; <SegmentZero::BELOW>
    move.l a5,[CurrentA5].w
    move.l a7,[CurStackBase].w
    move.l a7,[StackLow].w

    ; The jump table, and the code of its first entry, where the program starts.
    move.l [a0]+,d0 ; <SegmentZero::TABLE_BYTES>
    movea.l [a0]+,a1 ; <SegmentZero::TABLE_OFFSET>
    move.w a1,[CurJTOffset].w
    adda.l a5,a1
    lea [UnloadedEntry::PUSH,a1],a3
    Trap BlockMove
    move.l [SegmentZeroHandle].w,-[a7]
    Trap ReleaseResource

    ; The program's parameters.
    lea [ProgramParameters::INPUT,a5],a0
    clr.l [a0]+
    clr.l [a0]+
    move.l [AppParmHandle].w,[a0]+
    clr.w [a0]+

    ; The heap may grow up to where the stack has room to start with.
    movea.l a7,a0
    suba.l [DefltStack].w,a0
    Trap SetApplLimit

    ; The program starts with the registers clear. A0 to A2, and the long at address 0, point to $F80000, where there is
    ; no RAM: a handle of 0 that a program uses by mistake leads there.
    moveq #0,d7
    moveq #0,d6
    moveq #0,d5
    moveq #0,d4
    moveq #0,d3
    moveq #0,d2
    moveq #0,d1
    moveq #0,d0
    movea.l #$00F80000,a2
    movea.l a2,a1
    movea.l a2,a0
    move.l a2,[0].w
    jsr [a3]
.endproc

;; Ends the program and starts the Finder: the ExitToShell trap. What is on the stack doesn't matter.
.proc ExitToShell
    ; The program's grow zone function isn't to be used any more, and the desk scrap goes along in memory.
    suba.l a0,a0
    Trap SetGrowZone
    subq.w #4,a7
    Trap LodeScrap
    addq.w #4,a7

    ; The Finder is on the startup volume.
    moveq #PARAMETER_BLOCK_BYTES / 2 - 1,d0
    Clear:
    clr.w -[a7]
    dbf d0,Clear
    movea.l a7,a0
    move.w [BootDrive].w,[IoParam::VOLUME,a0]
    Trap SetVol
    adda.w #PARAMETER_BLOCK_BYTES,a7
    lea [FinderLaunch].w,a0
    movea.l a0,a1
    pea [FinderName].w
    move.l [a7]+,[a1]+ ; <LaunchBlock::NAME>
    clr.l [a1]+ ; <LaunchBlock::BUFFERS> and <LaunchBlock::MARK>
    .if SE_ROM
    Trap Launch
    .else
    bra.w ChainRoutine::LaunchRoutine
    .endif
.endproc

;; Stops the computer, as a program can't be started.
StartFailed:
    moveq #LoadError::PROGRAM,d0
    Trap SysError
    Trap Debugger

;; Gets the program's name and what it was started with: the GetAppParms trap.
;; In: 4(a7) = where to write <ProgramParameters::FINDER>, 8(a7) = where to write <CurApRefNum>, a word, $C(a7) = where
;;   to write <CurApName>
;; Out: a7 = without the parameters
;; Keeps: d3-d7, a2-a6
.proc GetAppParms
    movea.l [a7]+,a0
    movea.l [a7]+,a1
    move.l [ProgramParameters::FINDER,a5],[a1]
    movea.l [a7]+,a1
    move.w [CurApRefNum].w,[a1]
    movea.l [a7]+,a1
    move.l a0,-[a7]
    lea [CurApName].w,a0
    moveq #PROGRAM_NAME_BYTES,d0
    Trap BlockMove
    rts
.endproc
