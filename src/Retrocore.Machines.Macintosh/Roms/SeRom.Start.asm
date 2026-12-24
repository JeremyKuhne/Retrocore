; retrocore: style=strict
;; Macintosh SE ROM: reset and startup ($400000-$400FE1)
;;
;; The ROM's header, and the startup to the first program. The self-test at <TestHardware> runs first, and then
;; <StartMemory> and <StartSystem> set up the chips, low memory, the trap dispatcher and the managers.
;; <FindStartupDisk> looks for a disk, whose first two blocks say how <StartFromDisk> goes on: the System file, the
;; debugger, the 'INIT' resources and the first program.
;;
;; *Inside Macintosh* describes the startup (INSIDEMAC5, "The Start Manager") and the system startup information, a
;; disk's first two blocks (<Startup>).

; What the Macintosh SE's startup has of its own.

;; How many ticks a second has.
TICKS_IN_SECOND = 60

;; Where the memory starts that the startup fills with ones: after the 68000's vectors and what tests keep there.
LOWEST_CLEARED = $0100

;; How far the memory for the startup's stack reaches down.
STARTUP_STACK_BYTES = $2000

;; How far over the system heap's first end the first application heap starts.
FIRST_HEAP_BYTES = $4000

;; What <HardwareFlags> starts as: a SCSI controller, a clock chip with 256 bytes of settings, and
;; bit 10, which nothing in the ROM looks at.
HARDWARE_SE = $C400

;; What a held key's rate is set to for no repeats, before it is doubled.
NEVER_REPEATS = $48

;; What the VIA's timer counts in a millisecond.
MILLISECOND = 783

;; Port A at the start: the drives' line for the upper drive, the line for the synchronous modem
;; high, the head line high, and the main screen buffer.
SE_PORT_A = $69

;; The lines of port A that the VIA drives.
SE_PORT_A_DIRECTIONS = $7F

;; Port B at the start: the sound and the SCSI interrupt off, and the clock chip's lines high.
SE_PORT_B = $C7

;; The lines of port B that the VIA drives.
SE_PORT_B_DIRECTIONS = $C7

;; How many entries the unit table has.
SE_UNIT_ENTRIES = 64

; The startup information's version.

;; Of the version's high byte, whether the disk's other bits there count.
NEW_VERSION = $80

;; Of the version's high byte, whether to run the disk's own code.
NEW_CODE = $40

;; Of the version, <NEW_VERSION>'s bit.
NEW_VERSION_BIT = 15

;; Of a version with <NEW_VERSION>, whether the system heap grows by <Startup::HEAP_BASE> and <Startup::HEAP_PART>.
HEAP_BY_MEMORY_BIT = 13

;; The system heap's bytes for disks with an old version.
OLD_HEAP_BYTES = $00018000

;; The last version whose system heap is <OLD_HEAP_BYTES>.
LAST_OLD_VERSION = $14

; The settings in the clock chip's memory.

;; Where <SPVolCtl> has the number of the mouse's speeds: from this bit on.
MOUSE_SETTING_SHIFT = 3

;; The last number of the mouse's speeds.
LAST_MOUSE_SETTING = 4

;; The number of the mouse's speeds that stands for a wrong one.
USUAL_MOUSE_SETTING = 2

;; Where the extended settings have the drive to start from.
STARTUP_SETTING = $78

;; How many seconds the startup waits for a SCSI disk, unless the settings say something else.
USUAL_SCSI_WAIT = 15

;; What <DoInternalWait> does.
.enum WaitCode
    ;; Gets the seconds.
    GET_SECONDS = 0
    ;; Sets the seconds.
    SET_SECONDS = 1
    ;; Gets the flags.
    GET_FLAGS = 2
    ;; Sets the flags.
    SET_FLAGS = 3
    ;; Leaves the wait out next time.
    SET_SKIP = 4
    ;; Doesn't leave the wait out next time.
    CLEAR_SKIP = 5
    ;; Notes that the startup waits.
    SET_WAITING = 6
    ;; Notes that the wait is over.
    CLEAR_WAITING = 7
.endenum

;; The last code that <DoInternalWait> lets through.
LAST_WAIT_CODE = 9

;; Of the wait's flags, whether to leave the wait out.
SKIP_WAIT_BIT = 7

;; The word of <KeysHeld> while Command, Option, Shift and Delete are held down, and no other of its keys.
WITHOUT_INNER_DISK_KEYS = $8805

; The search for a startup disk.

;; The driver of the SCSI disk with the ID 0. Those of the IDs 1 to 7 follow downward.
FIRST_SCSI_DRIVER = -33

;; The drive in the settings when any will do.
ANY_DRIVE = $FFFF

;; How often the cross is shown for a disk that isn't a startup disk.
CROSS_TIMES = 3

;; How the startup's icon blinks: a word. Its low byte is how often the cross is still to be shown.
.enum StartupBlink
    ;; Set by <Blink>'s first call, which draws nothing.
    STARTED_BIT = 8
    ;; Set while the icon is shown without a mark.
    BARE_BIT = 9
    ;; Set to have the cross shown, <CROSS_TIMES>.
    NEW_CROSS_BIT = 10
.endenum

; The sound and the status register.

;; How long the startup bell sounds, in frames.
STARTUP_BELL_FRAMES = 40

;; The samples at the bell's start that each frame smooths.
SMOOTHED_SAMPLES = 74

;; How many samples repeat to fill the rest of the bell's buffer.
REPEATED_SAMPLES = 37

;; The status register with interrupts held off, in supervisor mode.
INTERRUPTS_OFF = $2700

;; The status register with every interrupt let through, in supervisor mode.
INTERRUPTS_ON = $2000

;; The status register's bits for the interrupts' level.
INTERRUPT_MASK = $0700

; The 68000's vectors.

;; The vector of an illegal instruction.
ILLEGAL_VECTOR = $10

;; The vector of an instruction that starts with $A: a trap word.
LINE_A_VECTOR = $28

;; The vector of a level 1 interrupt. Levels 2 and 3 follow.
LEVEL_1_VECTOR = $64

; The traps' tables and the other memory that the startup makes.

;; The addresses of the Operating System's routines, by trap number.
SystemTable = $0400

;; How many routines <SystemTable> has.
SYSTEM_TRAPS = 256

;; The addresses of the Toolbox's routines, by trap number.
ToolboxTable = $0E00

;; How many routines <ToolboxTable> has.
TOOLBOX_TRAPS = 512

;; The handles of the packages 0 to 7, which are resources.
PackageHandles = $0AB8

;; The bytes of a queue's header: its flags, first entry and last.
QUEUE_BYTES = 10

;; The bytes in <ProgramMemoryTable>.
PROGRAM_MEMORY_BYTES = 52

;; Where the system heap starts.
SYSTEM_HEAP = $1600

;; Writes a setting in <SccSettings>.
;; Parameters:
;;   register = the register's number
;;   value = what to write to it
.macro SccWrite register, value
    .byte register, value
.endmacro

;; The bytes that <InitScc> writes to each of the SCC's channels.
SCC_CHANNEL_BYTES = 16

;; The bytes of a file's control block.
FILE_CONTROL_BYTES = 94

;; The bytes of a working directory's control block.
WORKING_DIRECTORY_BYTES = 16

;; The bytes of the File Manager's stack.
FILE_STACK_BYTES = $0500

;; The bytes of an entry in the event queue.
;; Also: evtQBlkSize (INSIDEMAC3)
EVENT_BYTES = 22

;; Of the events, a key's release, which isn't posted unless a program asks.
KEY_UP_EVENTS = $10

; Drawing.

;; The line of the screen that the startup's icons start on.
ICON_LINE = 145

;; The byte of its line that the startup's icons start at.
ICON_COLUMN = 30

;; What a menu called by the apple starts with in the Menu Manager's memory: a length of 1 and the character $14.
APPLE_TITLE = $0114

; The memory that the startup from a disk uses, from A6, where the disk's first two blocks are.

;; The startup's parameter block, which A7 also points to between calls.
STARTUP_PARAMETERS = -STARTUP_BYTES

;; The startup's drawing port.
STARTUP_PORT = -$0200

;; The memory for a file that is loaded whole, after a file's own buffer.
STARTUP_FILE_BUFFER = 2 * STARTUP_BYTES

;; Has <LoadStartupFile> load a file under the memory from <BufPtr> on.
LOAD_UNDER_BUFFERS = 0

;; Has <LoadStartupFile> load a file at <STARTUP_FILE_BUFFER>.
LOAD_TO_BUFFER = 1

;; Has <LoadStartupFile> load a file to a new block of the system heap.
LOAD_TO_HEAP = -1

;; How far the second sound buffer reaches under the screen.
SECOND_SOUND_BYTES = $0600

;; The memory left free over the debuggers.
DEBUGGER_GAP = $0400

;; The number of a volume's own directory.
ROOT_DIRECTORY = 2

;; The ROM's header: its checksum, which the 68000 takes as its stack pointer, the program counter at reset, the ROM's
;; version, and entries that code outside the ROM can use.
RomHeader:
    ; The sum of the words after this long, which <SumRom> checks.
    .if CLASSIC_ROM
    .dbyt CLASSIC_CHECKSUM >> 16, CLASSIC_CHECKSUM & $FFFF
    .elseif FDHD_ROM
    .dbyt $B306, $E171
    .else
    .dbyt $B2E3, $62A8
    .endif
    .dbyt (RomStart + ResetEntry - RomHeader) >> 16, (RomStart + ResetEntry - RomHeader) & $FFFF

    ; The version: ROM type 2, version $76.
    .dbyt $0276

    ; Entries: twice the reset. The Macintosh Plus's ROM has two more here.
    jmp [Reset,pc]
    jmp [Reset,pc]
    .if CLASSIC_ROM

    ; What the Macintosh Classic's ROM has here isn't known.
    .res 2
    .dbyt $12F1
    .res 4
    .else
    .res 8
    .endif

    ; Where the ROM's resources are, from its start.
    .dbyt (RomResourceList - RomStart) >> 16, (RomResourceList - RomStart) & $FFFF

;; The entry of <EjectDrive> for the Toolbox.
EjectEntry:
    jmp [EjectDrive,pc]

;; Where the traps' packed table is, from the ROM's start.
PackedTrapsPlace:
    .dbyt (PackedTraps - RomStart) >> 16, (PackedTraps - RomStart) & $FFFF

;; The entry of <ShowFailure>.
FailureEntry:
    jmp [ShowFailure,pc]

;; Where the 68000 starts.
ResetEntry:
    jmp [Reset,pc]
    .res 2

;; The sums of the bytes of each of the ROM's chips, as longs: that of the even addresses, that of the odd ones, and 0
;; for chips that this ROM doesn't have. <TestRomChips> leaves this table out.
ROM_SUMS = RomStart + $30
.assert * = ROM_SUMS, "The sums are where the self-test looks for them."
RomSums:
    .if CLASSIC_ROM
    .dbyt CLASSIC_EVEN_SUM >> 16, CLASSIC_EVEN_SUM & $FFFF
    .dbyt CLASSIC_ODD_SUM >> 16, CLASSIC_ODD_SUM & $FFFF
    .elseif FDHD_ROM
    .dbyt $00B2, $47B1
    .dbyt $00BE, $73A8
    .else
    .dbyt $00B2, $2351
    .dbyt $00BF, $7673
    .endif
    .res 8

;; Starts the computer: the self-test, which goes on to <StartMemory>.
.proc Reset
    move #INTERRUPTS_OFF,sr
    jmp [TestHardware,pc]
.endproc

;; Goes on from the self-test: sets up the chips, tests what the screen covers of memory, sounds the startup bell, tests
;; the first 256 KB unless the computer was already running, clears low memory, and notes how much memory there is.
;; In: a6 = the end of memory, a7 = where the memory to test starts, d7 = 0
.proc StartMemory
    bsr.w SetVia
    bsr.w InitScc
    bsr.w SetIwm
    bsr.w ResetScsi
    bsr.w FindProcessor

    ; The screen and the sound buffers first: <SCREEN_FROM_TOP> at the end of memory.
    movea.l a6,a1
    movea.l a6,a0
    suba.w #SCREEN_FROM_TOP,a0
    jsr [TestMemory,pc]

    ; Then the bell, and the memory from the stack up to 256 KB, or to its end if there is less. <StartSystem> tests the
    ; rest.
    moveq #STARTUP_BELL_FRAMES,d0
    bsr.w PlayBell
    movea.l a7,a0
    movea.l #$00040000,a1
    cmpa.l a1,a6
    bcc MaybeWarm
    movea.l a6,a1

    ; A computer that was already running, whose <WarmStart> is still there, skips the test.
    MaybeWarm:
    cmpi.l #WARM_START,[WarmStart].w
    beq Tested
    jsr [TestMemory,pc]

    ; Fills low memory, up to where the system heap starts, with ones, but for that mark.
    Tested:
    movea.l a1,a7
    move.l [WarmStart].w,-[a7]
    lea [LOWEST_CLEARED].w,a0
    lea [SYSTEM_HEAP].w,a1
    bsr.w FillWithOnes
    move.l [a7]+,[WarmStart].w
    move.b d7,[CPUFlag].w ; the processor, from <FindProcessor>
    move.l a6,[MemTop].w
    lea [VectorsMade,pc],a6
    jmp [SetErrorVectors,pc]

    ; Notes how fast the processor is, while the interrupts' vectors can still be changed.
    VectorsMade:
    bsr.w MeasureProcessor
    bsr.w SetViaInterrupts

    ; A tester's ROM can take over here too, and return to <StartSystem>.
    VectorsSet:
    movem.l [TestRomAfterMemory],d0/a0
    cmpi.l #TEST_ROM_PRESENT,d0
    bne NoTestRom
    lea [StartSystem,pc],a1
    jmp [a0]
    NoTestRom:
    bsr.w SetMemoryEnds
.endproc

;; Sets up the system: low memory, the interrupts, the trap dispatcher's tables, the system heap, the managers and the
;; drivers. A disk that fails partway starts this over.
.proc StartSystem
    move #INTERRUPTS_OFF,sr
    bsr.w ClearLowMemory

    ; The system heap and the managers.
    bsr.w SetInterrupts
    bsr.w MakeTrapTables
    bsr.w TakeSettings
    bsr.w SetHeapDefaults
    bsr.w MakeSystemHeap
    bsr.w MakeProgramTable
    bsr.w StartResources
    bsr.w StartTimeManager
    bsr.w MakeAdbVariables
    move #INTERRUPTS_ON,sr
    jsr [StartBus,pc]

    ; Notes where the screen is, and tests the rest of the memory under it, from 256 KB on, unless the computer was
    ; already running.
    bsr.w NoteScreen
    movea.l a7,a0
    movea.l [BufPtr].w,a1
    movea.l [MemTop].w,a6
    cmpi.l #WARM_START,[WarmStart].w
    beq StackMemoryTested
    jsr [TestMemory,pc]

    ; The stack goes under the middle of memory.
    StackMemoryTested:
    bsr.w FindStackPlace
    movea.l a0,a7
    suba.w #STARTUP_STACK_BYTES,a0
    Trap SetApplLimit
    lea [DrvQHdr].w,a1

    ; The drivers' queue of drives, the SCSI Manager, and the drivers.
    jsr [ClearQueue,pc]
    jsr [StartScsiManager].l
    bsr.w OpenDrivers

    ; The mouse and the cursor, and then the memory for what the startup reads.
    bsr.w StartCursor
    movea.l [SysZone].w,a0
    movea.l [a0],a0
    adda.w #FIRST_HEAP_BYTES,a0
    Trap SetAppBase
    move.l [SysZone].w,[TheZone].w

    ; A6 is now where the disk's first blocks go, and A5 what QuickDraw's globals are below.
    lea [STARTUP_BYTES,a7],a6
    lea [400,a7],a5
    bsr.w DrawDesktop

    ; From here on a restart leaves memory alone.
    move.l #WARM_START,[WarmStart].w
    bra.w StartFromDisk
.endproc

;; Makes a table of addresses from a table of words, each how far a routine is from the words' start.
;; In: a0 = the words, a1 = the table to make, d1 = how many less one
;; Out: a1 = the address after the table
;; Keeps: d3-d7, a2-a7
.proc SetVectors
    move.l a0,d0
    Next:
    moveq #0,d2
    move.w [a0]+,d2
    add.l d0,d2
    move.l d2,[a1]+
    dbf d1,Next
    rts
.endproc

;; Fills memory with ones.
;; In: a0 = the first address, a1 = the address after the last
;; Out: a0 = A1, d0 = 0, d1 = -1
;; Keeps: d2-d7, a1-a7
.proc FillWithOnes
    move.l a1,d0
    sub.l a0,d0
    lsr.l #2,d0
    moveq #-1,d1
    NextLong:
    move.l d1,[a0]+
    subq.l #1,d0
    bne NextLong
    rts
.endproc

;; Finds where the startup's stack goes: 1 KB under the middle of memory.
;; Out: a0 = the address, d0 = the middle of memory
;; Keeps: d1-d7, a1-a7
.proc FindStackPlace
    move.l [MemTop].w,d0
    lsr.l #1,d0
    movea.l d0,a0
    suba.w #STARTUP_BYTES,a0
    rts
.endproc

;; Makes the system heap, 6 KB until a startup disk says how large it should be, and sets how far the application heap
;; can grow.
;; Out: d0-d2, a0-a1 = changed
.proc MakeSystemHeap
    lea [HeapSettings,pc],a0
    Trap InitZone
    move.l [TheZone].w,[SysZone].w
    move.l [SysZone].w,[RAMBase].w
    movea.l [SysZone].w,a0
    move.l a0,[ApplZone].w
    movea.l [a0],a0
    move.l a0,[HeapEnd].w
    bsr FindStackPlace
    cmpa.l a7,a0
    bls SetLimit
    movea.l a7,a0
    SetLimit:
    suba.w #STARTUP_STACK_BYTES,a0
    Trap SetApplLimit
    rts

    ;; The system heap, as InitZone takes it: its start, its end, how many master pointers a block has, and no grow zone
    ;; function.
    HeapSettings:
    .dbyt 0, SYSTEM_HEAP, 0, SYSTEM_HEAP + $1800, 64
    .dbyt 0, 0
.endproc

;; Starts QuickDraw, and draws the screen: the desktop, gray, and the screen's black corners.
;; In: a5 = the address after QuickDraw's globals, whose first, the current port, is 4 bytes under it, a6 = where the
;;   disk's first blocks go
;; Out: d0-d2, a0-a2 = changed
.proc DrawDesktop
    pea [-4,a5]
    Trap InitGraf
    pea [STARTUP_PORT,a6]
    Trap OpenPort
    movea.l [a5],a2
    pea [QuickDrawGlobals::ARROW,a2]
    Trap SetCursor

    ; Black corners: a frame three pixels wide just outside the screen, of which only the round corners show.
    lea [QuickDrawGlobals::SCREEN + BitMap::BOUNDS,a2],a0
    move.l a0,-[a7]
    lea [Scratch8].w,a1
    move.l a1,-[a7]
    move.l a1,-[a7]
    move.l [a0]+,[a1]+
    move.l [a0],[a1]
    move.l #-3 << 16 | -3 & $FFFF,-[a7]
    Trap InsetRect
    move.l #3 << 16 | 3,-[a7]
    Trap PenSize
    move.l #22 << 16 | 22,-[a7]
    Trap FrameRoundRect
    Trap PenNormal
    move.l #16 << 16 | 16,-[a7]
    pea [QuickDrawGlobals::GRAY,a2]
    Trap FillRoundRect
    rts
.endproc

;; Makes the Apple Desktop Bus's <AdbVariable>, and sets its interrupt's handler.
;; Out: d0-d2, a0 = changed
.proc MakeAdbVariables
    move.w #AdbVariable::SIZE,d0
    Trap NewPtr, IN_SYSTEM | CLEAR
    move.l a0,[AdbVariables].w
    lea [BusInterrupt,pc],a0
    move.l a0,[Lvl1DT + 8].w
    rts
.endproc

;; Notes where the screen and the sound buffer are, and that everything below the screen can be used.
;; Out: a0 = <BufPtr>
;; Keeps: d0-d7, a1-a7
.proc SetMemoryEnds
    move.w #$FFFF,[LastDriveSpeed].w
    movea.l [MemTop].w,a0
    suba.w #SOUND_FROM_TOP - 1,a0
    move.l a0,[SpeedBytesInUse].w
    move.l a0,[SpeedBytes].w
    subq.w #1,a0
    move.l a0,[SoundBase].w
    suba.w #SCREEN_FROM_TOP - SOUND_FROM_TOP,a0
    move.l a0,[BufPtr].w
    rts
.endproc

;; Sets the start values of what the system keeps in low memory.
;; Out: d0-d2, a0-a2 = changed
.proc ClearLowMemory
    move.l #RomStart,[ROMBase].w
    move.b #$7F,[ROM85].w
    .if CLASSIC_ROM
    jsr [ClassicCalls::FindModel].l
    .else
    move.w #HARDWARE_SE,[HardwareFlags].w
    .endif
    move.l #$00010001,[OneOne].w
    moveq #-1,d0
    move.l d0,[MinusOne].w

    ; The chips' addresses.
    bsr.w NoteSccAddresses
    bsr.w NoteIwmAddress
    bsr.w NoteViaAddress
    bsr.w NoteScsiAddresses
    clr.l [DSAlertTab].w

    ; -1 for the File Manager of the 64K ROM, until <InitFileSystem>.
    move.w [MinusOne].w,[FSFCBLen].w

    ; The drivers' three vectors, <JFetch>, <JStash> and <JIODone>.
    lea [DriverVectors,pc],a0
    lea [JFetch].w,a1
    moveq #3 - 1,d1
    bsr.w SetVectors
    clr.b [ComparingRead].w
    clr.b [BreakOnLoad].w
    clr.b [Unknown012E].w
    clr.w [SysEvtMask].w
    clr.l [KeyboardTask].w
    clr.l [StackLow].w
    lea [VBLQueue].w,a1
    jsr [ClearQueue,pc]
    clr.l [Ticks].w
    move.b #$80,[MouseButton].w ; not pressed
    clr.l [MouseButtonTicks].w
    clr.l [SysFontFam].w
    clr.l [WidthTabHandle].w
    clr.w [MenuTextSide].w
    clr.b [LineBreakStart].w
    jsr [ClearCursorVariables,pc]

    ; The System file sets its version later.
    clr.w [SystemVersion].w
    bclr #0,[AlarmState].w
    lea [FlashAlarm,pc],a0
    move.l a0,[AlarmHook].w
    clr.l [HeapNotify].w
    move.w #$FF7F,[RemovableEvents].w
    rts

    ;; The low memory that belongs to a program: for each area its address and its bytes. Two entries follow whose
    ;; addresses are longs, for <InitFileSystem> to fill in, with each bit of the address inverted, and a long of zero
    ;; at the end. Nothing else in the ROM uses it.
    ProgramMemory:
    .dbyt SystemTable, SYSTEM_TRAPS * 4
    .dbyt ToolboxTable, TOOLBOX_TRAPS * 4
    .dbyt $0B80, $80
    .dbyt $0376, 2
    .dbyt $0384, 2

    ; These areas are new in the Macintosh SE.
    .dbyt $0352, 4
    .dbyt $02F8, 2
    .dbyt $0398, 4
    .dbyt $0D54, 4

    ; The working directories, and what <SearchPath> leads to.
    .dbyt 0, 0, 0
    .dbyt 0, 0, 4
    .dbyt 0, 0

    ;; Where in the table <InitFileSystem> notes the working directories, and where <SearchPath>'s.
    WorkingDirectoriesPlace:
    .dbyt $24
    SearchPathPlace:
    .dbyt $2A
.endproc

;; Makes <ProgramMemoryTable>: a copy of <ClearLowMemory::ProgramMemory> that <InitFileSystem> completes.
;; Out: d0-d2, a0-a2 = changed
.proc MakeProgramTable
    moveq #PROGRAM_MEMORY_BYTES,d0
    Trap NewPtr, IN_SYSTEM | CLEAR
    movea.l a0,a1
    lea [ClearLowMemory::ProgramMemory,pc],a0
    moveq #PROGRAM_MEMORY_BYTES,d0
    Trap BlockMove
    move.l a1,[ProgramMemoryTable].w
    rts
.endproc

;; Reads the settings of the clock chip's memory, and takes from them how the keyboard and the mouse behave. Each byte
;; has two, four bits each.
;; Out: d0-d2, a0-a1 = changed
.proc TakeSettings
    Trap InitUtil

    ; How fast a held key repeats, in units of two ticks, and how long it waits first, in units of four. 0 is for never.
    moveq #0,d1
    move.b [SPKbd].w,d1
    moveq #$0F,d0
    and.w d1,d0
    bne RepeatRate
    moveq #NEVER_REPEATS,d0
    RepeatRate:
    add.w d0,d0
    move.w d0,[KeyRepThresh].w
    lsr.w #4,d1
    bne RepeatStart
    move.w #$1FFF,d1
    RepeatStart:
    lsl.w #2,d1
    move.w d1,[KeyThresh].w

    ; The time of the caret's blinks and of a double click, in units of four ticks.
    move.b [SPClikCaret].w,d1
    moveq #$0F,d0
    and.b d1,d0
    lsl.b #2,d0
    move.l d0,[CaretTime].w
    lsr.b #2,d1
    moveq #$3C,d0
    and.b d1,d0
    move.l d0,[DoubleTime].w
    rts

.endproc

;; Sets the interrupts' handlers: the VIA's, the SCC's and the 68000's three levels.
;; Out: d0 = changed, a0-a2 = changed
;; Keeps: d1-d7, a3-a7
.proc SetInterrupts
    lea [Lvl1DT].w,a0
    lea [NoHandler,pc],a1
    movea.l a0,a2
    moveq #16 - 1,d0
    ClearHandler:
    move.l a1,[a0]+
    dbf d0,ClearHandler
    lea [SecondInterrupt,pc],a0
    move.l a0,[a2]+
    lea [VerticalBlanking,pc],a0
    move.l a0,[a2]
    lea [Lvl2DT + 4].w,a2
    lea [SccStatusB,pc],a0
    move.l a0,[a2]
    lea [SccStatusA,pc],a0
    move.l a0,[16,a2]
    lea [ExtStsDT].w,a2
    lea [NoHandler,pc],a0
    move.l a0,[a2]+
    move.l a0,[a2]+
    move.l a0,[a2]+
    move.l a0,[a2]
    lea [LEVEL_1_VECTOR].w,a2
    lea [ViaInterrupt,pc],a0
    move.l a0,[a2]+
    lea [SccInterrupt,pc],a0
    move.l a0,[a2]+
    lea [ReturnFromInterrupt,pc],a0
    move.l a0,[a2]
    rts

.endproc

;; Finds which processor this is: a 68020 has the cache's control register, a 68010 notes the exception's vector on the
;; stack, and a 68000 doesn't. Those two take the instruction for an illegal one.
;; Out: d7 = 0 for a 68000, 1 for a 68010, 2 for a 68020: a byte, d0-d1, a0-a1 = changed
;; Keeps: d2-d6, a2-a7
.proc FindProcessor
    lea [ILLEGAL_VECTOR].w,a1
    move.l [a1],-[a7]
    lea [NoCache,pc],a0
    move.l a0,[a1]
    movea.l a7,a0
    clr.w -[a7]
    moveq #2,d1
    moveq #1,d0
    .byte $4E, $7B, $00, $02 ; MOVEC D0,CACR: turns the 68020's instruction cache on
    bra Found
    NoCache:
    moveq #1,d1
    cmpi.w #ILLEGAL_VECTOR,[6,a7]
    beq Found
    moveq #0,d1
    Found:
    movea.l a0,a7
    move.l [a7]+,[a1]
    move.b d1,d7
    rts
.endproc

;; Measures how often the processor goes round two short loops in a millisecond, <TimeDBRA> and <TimeSCCDB>, by the
;; VIA's second timer.
;; Out: d0-d1, a0-a1 = changed
;; Keeps: d2-d7, a2-a7
.proc MeasureProcessor
    move sr,-[a7]
    move.l [LEVEL_1_VECTOR].w,-[a7]
    movea.l #ViaBase,a1

    ; The second timer counts down once. Only its interrupt is on.
    bclr #5,[Via::AUXILIARY_CONTROL,a1]
    move.b #$FF,[Via::TIMER_2_HIGH,a1]
    move.b #$A0,[Via::INTERRUPT_ENABLE,a1]

    ; An empty loop. The interrupt goes to <EndDelay>, which takes the interrupted loop off the stack.
    andi #~INTERRUPT_MASK & $FFFF,sr
    move.l a7,d1
    lea [EndDelay,pc],a0
    move.l a0,[LEVEL_1_VECTOR].w
    moveq #-1,d0
    bra DelayFirst
    StartDelay:
    move.b #<MILLISECOND,[Via::TIMER_2_LOW,a1]
    move.b #>MILLISECOND,[Via::TIMER_2_HIGH,a1]
    Delay:
    dbf d0,Delay
    bra EndDelay
    DelayFirst:
    bra StartDelay
    EndDelay:
    tst.b [Via::TIMER_2_LOW,a1]
    not.w d0
    move.w d0,[TimeDBRA].w
    movea.l d1,a7
    andi #~INTERRUPT_MASK & $FFFF,sr

    ; A loop that looks at the SCC.
    lea [EndReading,pc],a0
    move.l a0,[LEVEL_1_VECTOR].w
    movea.l #SccReadBase,a0
    moveq #-1,d0
    bra ReadFirst
    StartReading:
    move.b #<MILLISECOND,[Via::TIMER_2_LOW,a1]
    move.b #>MILLISECOND,[Via::TIMER_2_HIGH,a1]
    Reading:
    btst #0,[a0]
    dbf d0,Reading
    bra EndReading
    ReadFirst:
    bra StartReading
    EndReading:
    tst.b [Via::TIMER_2_LOW,a1]
    not.w d0
    move.w d0,[TimeSCCDB].w
    movea.l d1,a7

    ; The timer's interrupt off again.
    move.b #$20,[Via::INTERRUPT_ENABLE,a1]
    move.l [a7]+,[LEVEL_1_VECTOR].w
    move [a7]+,sr
    rts
.endproc

;; Notes the SCSI controller's addresses: its registers, and those that take a byte with DRQ and with the wait for it.
;; Keeps: d0-d7, a0-a7
.proc NoteScsiAddresses
    move.l #ScsiBase,[ScsiAddress].w
    move.l #ScsiBase + DMA_OFFSET,[ScsiReadyAddress].w
    move.l #ScsiBase + DMA_OFFSET,[ScsiHandshakeAddress].w
    rts
.endproc

;; Turns the SCSI controller's lines and modes off.
;; Out: a0 = its registers for writing
;; Keeps: d0-d7, a1-a7
.proc ResetScsi
    lea [ScsiBase + 1].l,a0
    clr.b [ScsiWrite::COMMAND,a0]
    clr.b [ScsiWrite::MODE,a0]
    clr.b [ScsiWrite::PHASE,a0]
    clr.b [ScsiWrite::SELECT_ENABLE,a0]
    rts
.endproc

;; Notes the IWM's address.
;; Keeps: d0-d7, a0-a7
.proc NoteIwmAddress
    move.l #IwmBase,[IwmAddress].w
    rts
.endproc

;; Sets the IWM's mode, for a clock of 16 MHz, once no drive is on.
;; Out: d0 = <SE_IWM_MODE>, a byte, d2, a0 = changed
;; Keeps: d1, d3-d7, a1-a7
.proc SetIwm
    movea.l #IwmBase,a0
    moveq #SE_IWM_MODE,d0
    SetIwmMode:
    tst.b [Iwm::MOTOR_OFF,a0]
    tst.b [Iwm::Q6_ON,a0]
    move.b [Iwm::Q7_OFF,a0],d2
    btst #IWM_DRIVE_ON_BIT,d2
    bne SetIwmMode
    and.b d0,d2
    cmp.b d0,d2
    beq IwmReady
    move.b d0,[Iwm::Q7_ON,a0]
    tst.b [Iwm::Q7_OFF,a0]
    bra SetIwmMode
    IwmReady:
    tst.b [Iwm::Q6_OFF,a0]
    rts
.endproc

;; Notes the VIA's address.
;; Keeps: d0-d7, a0-a7
.proc NoteViaAddress
    move.l #ViaBase,[ViaAddress].w
    rts
.endproc

;; Sets the VIA's ports, with its interrupts off.
;; Out: a0 = the VIA
;; Keeps: d0-d7, a1-a7
.proc SetVia
    movea.l #ViaBase,a0
    move.b #SE_PORT_A,[Via::BUFFER_A,a0]
    move.b #SE_PORT_A_DIRECTIONS,[Via::DIRECTION_A,a0]
    move.b #SE_PORT_B,[a0]
    move.b #SE_PORT_B_DIRECTIONS,[Via::DIRECTION_B,a0]
    move.b #$7F,[Via::INTERRUPT_ENABLE,a0]
    rts
.endproc

;; Has the VIA interrupt for each vertical blanking and each second.
;; Out: a0 = the VIA
;; Keeps: d0-d7, a1-a7
.proc SetViaInterrupts
    movea.l #ViaBase,a0
    andi.b #~$0F & $FF,[Via::PERIPHERAL_CONTROL,a0]
    move.b #$80 | 1 << VERTICAL_BLANKING_BIT | 1 << SECOND_BIT,[Via::INTERRUPT_ENABLE,a0]
    rts
.endproc

;; Notes the SCC's addresses, and that nothing is to be done while a disk is read.
;; Keeps: d0-d7, a0-a7
.proc NoteSccAddresses
    move.l #SccWriteBase,[SCCWr].w
    move.l #SccReadBase,[SCCRd].w
    clr.l [DiskHook].w
    rts
.endproc

;; What <InitScc> writes to the SCC's control registers, a register's number and its value: channel B's eight, then
;; channel A's. Both are set to interrupt when their DCD inputs change, where the Macintosh Plus has the mouse.
SccSettings:
    SccWrite 9, $40   ; resets channel B
    SccWrite 4, $4C   ; the clock is 16 times the bits' rate, 2 stop bits
    SccWrite 2, 0     ; the interrupts' vector
    SccWrite 3, $C0   ; 8 bits received
    SccWrite 15, $08  ; the DCD input's changes interrupt
    SccWrite 0, $10   ; clears the external and status interrupts, twice
    SccWrite 0, $10
    SccWrite 1, $01   ; turns the external and status interrupts on

    SccWrite 9, $80   ; resets channel A
    SccWrite 4, $4C
    SccWrite 3, $C0
    SccWrite 15, $08
    SccWrite 0, $10
    SccWrite 0, $10
    SccWrite 1, $01
    SccWrite 9, $0A   ; interrupts on, without a vector

;; Sets up the SCC, as in the Macintosh Plus, which has the mouse's interrupts there.
.proc InitScc
    movea.l #SccWriteBase,a0
    movea.l #SccReadBase,a1
    tst.b [-1,a1]
    lea [SccSettings,pc],a2
    moveq #SCC_CHANNEL_BYTES,d1
    bsr SetChannel
    addq.l #SCC_CHANNEL_A,a0
    addq.l #SCC_CHANNEL_A,a1
    moveq #SCC_CHANNEL_BYTES,d1
    bsr SetChannel
    rts

    ; A read has the next write go to register 0.
    SetChannel:
    move.b [a1],d2
    bra CountByte

    ; Two moves that change nothing give the SCC time.
    NextByte:
    move.l [a7],[a7]
    move.l [a7],[a7]
    move.b [a2]+,[a0]
    CountByte:
    dbf d1,NextByte
    rts
.endproc

;; Notes where the screen is, how many bytes a line has, and its resolution.
;; Keeps: d0-d7, a0-a7
.proc NoteScreen
    move.l [BufPtr].w,[ScrnBase].w
    move.w #SCREEN_ROW_BYTES,[ScreenRow].w
    move.w #60,[Unknown0D30].w
    move.l #72 << 16 | 72,[ScrVRes].w
    rts
.endproc

;; Clears the cursor's variables, from <CursorRoutines> up to <NoWindows>.
;; Out: a0 = a1 = <NoWindows>
;; Keeps: d0-d7, a2-a7
.proc ClearCursorVariables
    lea [CursorRoutines].w,a0
    lea [NoWindows].w,a1
    ClearCursor:
    clr.w [a0]+
    cmpa.l a1,a0
    bcs ClearCursor
    rts
.endproc

;; Sets the cursor's variables: the mouse at (15, 15), the screen's edges, how the mouse's movements are scaled, and the
;; cursor's routines.
;; Out: d0-d2, a0-a1 = changed
.proc StartCursor
    move.l #15 << 16 | 15,d0
    lea [MouseMoved].w,a0
    move.l d0,[a0]+
    move.l d0,[a0]+
    move.l d0,[a0]+
    clr.l [a0]+
    move.w #342,[a0]+
    move.w #512,[a0]

    ; The steps for <ScaleMouse>, until <LoadMouseSteps> loads those that were chosen.
    moveq #MouseSpeeds::SIZE,d0
    Trap NewPtr, IN_SYSTEM
    move.l a0,[MouseSpeedTable].w
    move.w #1,[a0]
    move.w #8,[MouseSpeeds::MOST,a0]
    clr.w [MouseSpeeds::LEFT_OVER,a0]
    lea [MouseSteps,pc],a1
    adda.w #MouseSpeeds::STEPS,a0
    move.l [a1]+,[a0]+
    move.l [a1],[a0]

    ; A1 is at <NoWindows>, above <CursorTask> and <CrsrThresh>.
    lea [NoWindows].w,a1
    lea [MoveCursor].l,a0
    move.l a0,-[a1]
    move.w #6,-[a1]
    lea [CursorVectors].l,a0
    lea [CursorRoutines].w,a1
    moveq #8 - 1,d1
    bsr.w SetVectors
    moveq #-1,d0
    move.w d0,[CursorMoved].w
    move.l d0,[MouseGrid].w
    rts

    ;; The first <MouseSpeeds::STEPS>: above 4, 10 and 15 steps in a tick the mouse gets faster. What follows them is
    ;; never reached.
    MouseSteps:
    .byte $04, $0A, $0F, $FF, $FF, $53, $4D, $48
.endproc

;; The event manager's look at the alarm, <AlarmHook>: once it has gone off, inverts the Apple menu's title, about once
;; a second, and beeps the first time.
.proc FlashAlarm
    lea [AlarmState].w,a1
    bset #5,[a1]
    bne Done
    moveq #%11,d0
    and.b [a1],d0
    bne Done
    tst.b [NoWindows].w
    bne Done

    ; Only when the first menu is there, and its title is the apple's: one character, $14.
    move.l [MenuList].w,d0
    beq Done
    movea.l d0,a0
    movea.l [a0],a0
    tst.w [a0]
    ble Done
    movea.l [6,a0],a0
    movea.l [a0],a0
    cmpi.w #APPLE_TITLE,[14,a0]
    bne Done

    ; Hides the cursor over the title.
    move.l #1 << 16 | 17,-[a7]
    move.l #19 << 16 | 30,-[a7]
    movea.l [ShieldCursorRoutine].w,a0
    jsr [a0]
    movea.l [ScrnBase].w,a0
    move.w [ScreenRow].w,d0
    move.l #$00007FFC,d1
    moveq #18 - 1,d2
    NextLine:
    adda.w d0,a0
    eor.l d1,[a0]
    dbf d2,NextLine
    movea.l [ShowCursorRoutine].w,a0
    jsr [a0]
    bchg #7,[a1]
    bclr #6,[a1]
    beq Done
    move.w #8,-[a7]
    Trap SysBeep
    Done:
    rts
.endproc

;; Makes the tables of the traps' routines, and sets the trap dispatcher for the processor.
;; Out: d0-d3, a0-a2 = changed
.proc MakeTrapTables
    ; Every trap goes to <NoRoutine> until it has a routine.
    lea [ToolboxTable].w,a0
    lea [NoRoutine,pc],a1
    move.w #TOOLBOX_TRAPS - 1,d0
    NextToolboxTrap:
    move.l a1,[a0]+
    dbf d0,NextToolboxTrap
    lea [SystemTable].w,a0
    move.w #SYSTEM_TRAPS - 1,d0
    NextSystemTrap:
    move.l a1,[a0]+
    dbf d0,NextSystemTrap

    ; Unpacks the routines' addresses, the Toolbox's and then the Operating System's. Each entry of <PackedTraps> is how
    ; many words the routine is after the last one: a byte from 1 to 126 with bit 7 set, or a word. $80 is for a trap
    ; without a routine, $FF starts a long from the ROM's start, and a word of 0 ends the tables.
    movea.l [ROMBase].w,a0
    adda.l [PackedTrapsPlace,pc],a0
    lea [ToolboxTable].w,a1
    movea.l [ROMBase].w,a2
    move.w #TOOLBOX_TRAPS,d0
    moveq #$7F,d2
    NextRoutine:
    move.b [a0]+,d1
    bmi ByteOffset
    asl.w #8,d1
    move.b [a0]+,d1
    Offset:
    add.w d1,d1
    ext.l d1
    beq TrapsUnpacked
    Store:
    adda.l d1,a2
    move.l a2,[a1]
    NextTrap:
    addq.w #4,a1
    subq.w #1,d0
    bne NextRoutine
    moveq #-1,d0
    lea [SystemTable].w,a1
    bra NextRoutine
    ByteOffset:
    and.l d2,d1
    beq NextTrap
    cmp.w d2,d1
    beq LongOffset
    add.w d1,d1
    bra Store
    LongOffset:
    moveq #4 - 1,d3
    NextByte:
    asl.l #8,d1
    move.b [a0]+,d1
    dbf d3,NextByte
    movea.l [ROMBase].w,a2
    bra Store
    TrapsUnpacked:
    move.b [CPUFlag].w,d1
    lea [TrapDispatcher68010,pc],a0
    subq.b #1,d1
    beq SetDispatcher
    lea [TrapDispatcher,pc],a0
    bmi SetDispatcher
    lea [TrapDispatcher68020,pc],a0
    SetDispatcher:
    move.l a0,[LINE_A_VECTOR].w
    rts
.endproc

;; What a trap without a routine runs: a system error.
.proc NoRoutine
    moveq #SystemError::NO_ROUTINE,d0
    bra.w SysError
.endproc

;; Makes the unit table and opens the drivers in the ROM: the disk's and the sound's. The resource 'SERD' 0 then
;; installs the serial drivers.
.proc OpenDrivers
    moveq #SE_UNIT_ENTRIES,d0
    move.w d0,[UnitCount].w
    asl.l #2,d0
    Trap NewPtr, IN_SYSTEM | CLEAR
    move.l a0,[UTableBase].w
    suba.w #IO_PARAM_BYTES,a7
    movea.l a7,a0
    clr.b [IoParam::PERMISSION,a0]
    lea [DiskDriverName,pc],a1
    move.l a1,[IoParam::NAME,a0]
    Trap Open
    lea [SoundDriverName,pc],a1
    .if CLASSIC_ROM
    jsr [ClassicCalls::OpenLastDrivers].l
    .else
    move.l a1,[IoParam::NAME,a0]
    Trap Open
    .endif
    adda.w #IO_PARAM_BYTES,a7
    subq.w #4,a7
    move.l #'S' << 24 | 'E' << 16 | 'R' << 8 | 'D',-[a7]
    clr.w -[a7]

    ; Looks in the ROM's resources first.
    move.w #$FFFF,[RomMapInsert].w
    Trap GetResource
    move.l [a7]+,d0
    beq NoSerialDrivers
    movea.l d0,a0
    movea.l [a0],a0
    jsr [a0]
    NoSerialDrivers:
    rts
.endproc

;; The disk driver's name, for <OpenDrivers>.
DiskDriverName:
    .byte 5, ".Sony"

;; The sound driver's name, for <OpenDrivers>.
SoundDriverName:
    .byte 6, ".Sound"

    ; Not used.
    .byte $20

;; Sets the Memory Manager's variables: the mask of an address, and how much the stack gets.
;; Keeps: d0-d7, a0-a7
.proc SetHeapDefaults
    move.l #$FFFFFF,[Lo3Bytes].w
    move.l #$0400,[MinStack].w
    move.l #$2000,[DefltStack].w
    clr.w [ZoneFlags].w
    rts
.endproc

;; Starts the Resource Manager, with the ROM's resources alone.
;; Out: d0-d2, a0-a1 = changed
.proc StartResources
    st [SysMap].w
    clr.l [TopMapHndl].w
    clr.w -[a7]
    Trap InitResources
    addq.w #2,a7
    rts
.endproc

;; Makes the <TimeManager>'s variables and its empty queue.
;; Out: d0-d2, a0-a1 = changed
.proc StartTimeManager
    moveq #8 + QUEUE_BYTES,d0
    Trap NewPtr, IN_SYSTEM | CLEAR
    move.l a0,[TimeManager].w
    lea [8,a0],a1
    jsr [ClearQueue,pc]
    rts
.endproc

;; Finds a startup disk, and starts the system from its startup information.
;; In: a6 = where the disk's first two blocks go, a <Startup>
.proc StartFromDisk
    bsr.w FindStartupDisk

    ; An old disk's code runs if the version's high byte is <STARTUP_HAS_CODE>. A newer one says it with its two top
    ; bits.
    move.b [Startup::VERSION,a6],d1
    cmpi.b #STARTUP_HAS_CODE,d1
    beq RunCode
    andi.b #NEW_VERSION | NEW_CODE,d1
    cmpi.b #NEW_VERSION | NEW_CODE,d1
    bne SetSizes
    RunCode:
    jsr [Startup::CODE,a6]

    ; How large the system heap gets: 96 KB for a disk as old as the first, what the disk says for others. For
    ; those with the bits 15 and 13 of the version it grows by a base and a part of memory.
    SetSizes:
    move.l #OLD_HEAP_BYTES,d0
    move.w [Startup::VERSION,a6],d1
    cmpi.w #LAST_OLD_VERSION,d1
    bls SetHeapEnd
    btst #NEW_VERSION_BIT,d1
    beq SizeFromDisk
    btst #HEAP_BY_MEMORY_BIT,d1
    beq SizeFromDisk
    subq.w #4,a7
    move.l [MemTop].w,-[a7]
    move.l [Startup::HEAP_PART,a6],-[a7]
    Trap FracMul
    move.l [a7]+,d0
    add.l [Startup::HEAP_BASE,a6],d0
    movea.l [SysZone].w,a0
    movea.l [a0],a0
    adda.l d0,a0
    bra LimitHeap
    SizeFromDisk:
    move.l [Startup::LARGE_HEAP,a6],d0
    SetHeapEnd:
    movea.l [SysZone].w,a0
    adda.l d0,a0
    LimitHeap:
    movea.l a7,a1
    suba.w #STARTUP_STACK_BYTES,a1
    cmpa.l a1,a0
    bls SetHeap
    movea.l a1,a0
    SetHeap:
    Trap SetAppBase
    move.l [SysZone].w,[TheZone].w
    move.w [Startup::EVENTS,a6],d0
    Trap InitEventQueue
    move.w [Startup::OPEN_FILES,a6],d0
    Trap InitFileSystem

    ; Mounts the disk, and finds the folder of its System file, and that of its Finder in A4.
    lea [STARTUP_PARAMETERS,a6],a0
    move.w [BootDrive].w,[IoParam::VOLUME,a0]
    Trap MountVol
    bne.w DiskFailed
    clr.l [IoParam::NAME,a0]
    clr.w [IoParam::VOLUME_INDEX,a0]
    Trap HGetVInfo
    bne ShowScreen
    movea.l [IoParam::PROGRAM_DIRECTORY,a0],a4
    move.l [IoParam::SYSTEM_DIRECTORY,a0],d0
    bsr.w SetStartupDirectory
    ShowScreen:
    lea [SysResName].w,a1
    lea [Startup::SYSTEM_NAME,a6],a0
    moveq #STARTUP_NAME_BYTES,d0
    Trap BlockMove

    ; The startup screen, if the disk has one: the greeting then isn't shown, which D7 is 0 for.
    lea [Startup::SCREEN_NAME,a6],a1
    moveq #LOAD_TO_BUFFER,d3
    bsr.w LoadStartupFile
    sne d7
    bne OpenSystem
    move.l #342 << 16 | 512,-[a7]
    clr.l -[a7]
    move.w [ScreenRow].w,-[a7]
    pea [STARTUP_FILE_BUFFER,a6]
    lea [STARTUP_PORT + DrawingPort::BITS,a6],a2
    move.l a7,-[a7]
    pea [a2]
    pea [14,a7]
    pea [6,a2]
    clr.w -[a7]
    clr.l -[a7]
    Trap CopyBits
    adda.w #14,a7
    OpenSystem:
    subq.w #2,a7
    clr.l [ResErrProc].w
    Trap InitResources
    tst.w [a7]+

    ; Without a System file, or with one that can't be read, takes the disk away and ejects it.
    bpl SystemOpen
    lea [STARTUP_PARAMETERS,a6],a0
    clr.l [IoParam::NAME,a0]
    Trap UnmountVol
    jmp [DiskFailed,pc]
    SystemOpen:
    subq.w #4,a7
    move.l #'D' << 24 | 'S' << 16 | 'A' << 8 | 'T',-[a7]
    clr.w -[a7]
    Trap GetResource
    move.l [a7]+,d5
    bne GreetingFound
    moveq #0,d7
    bra ShowGreeting

    ; The system error alerts, which the greeting is one of.
    GreetingFound:
    movea.l d5,a0
    move.l [a0],[DSAlertTab].w
    ShowGreeting:
    Trap InitFonts
    moveq #SystemError::GREETING,d0
    bsr.w ShowLine

    ; Sets aside the second screen and sound buffers, or the second sound buffer, where the disk asks for it.
    move.l #SECOND_SOUND_BYTES,d0
    move.w [Startup::SECOND_BUFFERS,a6],d1
    beq LoadDebugger
    bpl SetAside
    moveq #1,d0
    ror.w #1,d0
    SetAside:
    sub.l d0,[BufPtr].w

    ; Loads the debuggers under a gap of 1K at the end of memory, and runs them.
    LoadDebugger:
    subi.l #DEBUGGER_GAP,[BufPtr].w
    lea [Startup::DEBUGGER_NAME,a6],a1
    bsr.w LoadStartupCode
    beq DebuggerLoaded

    ; There is no debugger, so the gap over it isn't needed.
    addi.l #DEBUGGER_GAP,[BufPtr].w
    bra LoadPatches
    DebuggerLoaded:
    jsr [a1]
    moveq #SystemError::DEBUGGER_LOADED,d0
    bsr.w ShowLine
    lea [Startup::SECOND_DEBUGGER_NAME,a6],a1
    bsr.w LoadStartupCode
    bne LoadPatches
    jsr [a1]
    moveq #SystemError::SECOND_DEBUGGER_LOADED,d0
    bsr.w ShowLine

    ; Runs the code in the System file's data fork, which mends the ROM.
    LoadPatches:
    lea [SysResName].w,a1
    moveq #LOAD_TO_HEAP,d3
    bsr.w LoadStartupFile
    bne PatchesDone
    jsr [a1]

    ; What the System file has for the Apple Desktop Bus and the mouse.
    PatchesDone:
    bsr.w StartDrivers
    bsr.w LoadMouseSteps
    move.l d5,-[a7]
    Trap ReleaseResource
    moveq #12,d0
    Trap NewHandle, IN_SYSTEM | CLEAR
    move.l a0,[AppParmHandle].w
    Trap InitApplZone
    Trap RDrvrInstall

    ; Runs the resources of type 'INIT', numbers 0 to 35. One may change A5 and A6.
    moveq #0,d6
    NextInit:
    movem.l a5-a6,[StartupRegisters].w
    subq.w #4,a7
    move.l #'I' << 24 | 'N' << 16 | 'I' << 8 | 'T',-[a7]
    move.w d6,-[a7]
    Trap GetResource
    move.l [a7]+,d7
    beq InitRun
    move.l d7,-[a7]
    Trap DetachResource
    movea.l d7,a0
    move.l [a0],d0
    and.l [Lo3Bytes].w,d0
    movea.l d0,a0
    jsr [a0]
    InitRun:
    movem.l [StartupRegisters].w,a5-a6
    addq.w #1,d6
    cmpi.w #36,d6
    blt NextInit
    pea [STARTUP_PORT,a6]
    Trap ClosePort

    ; Makes room in the system heap: $20000 is more than it has, so that all goes that can.
    moveq #2,d0
    swap d0
    Trap PurgeMem, IN_SYSTEM

    ; Turns the disk driver's track cache on, to be made when there is room. A0 and A7 are the same here.
    lea [STARTUP_PARAMETERS,a6],a0
    move.w #DISK_DRIVER,[IoParam::REFERENCE,a7]
    move.w #CONTROL_TRACK_CACHE,[IoParam::CONTROL_CODE,a0]
    move.w #$FF01,[IoParam::CONTROL_PARAMETERS,a0]
    Trap Control

    ; The names of the scrap's file and the Finder.
    lea [Startup::SCRAP_NAME,a6],a0
    lea [ScrapNameText].w,a1
    move.l a1,[ScrapName].w
    moveq #STARTUP_NAME_BYTES,d0
    Trap BlockMove
    lea [Startup::FINDER_NAME,a6],a0
    lea [FinderName].w,a1
    moveq #STARTUP_NAME_BYTES,d0
    Trap BlockMove
    clr.w [CurApRefNum].w
    lea [STARTUP_PARAMETERS,a6],a0
    clr.l [IoParam::NAME,a0]
    Trap GetVol
    move.w [IoParam::VOLUME,a0],[BootDrive].w

    ; Starts the first program, or the Finder when it isn't there.
    move.l a4,d0
    bsr.w SetStartupDirectory
    lea [Startup::PROGRAM_NAME,a6],a3
    bsr FindStartupFile
    beq LaunchIt
    lea [Startup::FINDER_NAME,a6],a3
    bsr FindStartupFile
    bne NoFinder

    ; What <Launch at Traps::Launch> takes: the name's address and the screen and sound buffers to use.
    LaunchIt:
    clr.w -[a7]
    clr.l -[a7]
    move.l a3,-[a7]
    movea.l a7,a0
    Trap Launch
    NoFinder:
    moveq #SystemError::NO_FINDER,d0
    Trap SysError
    Trap Debugger

    ; Ejects the disk, and starts over. If that fails, or it is a Hard Disk 20, the drive isn't looked at again.
    DiskFailed:
    lea [STARTUP_PARAMETERS,a6],a0
    move.w [StartupDriver].w,[IoParam::REFERENCE,a0]
    move.w #CONTROL_EJECT,[IoParam::CONTROL_CODE,a0]
    move.w [BootDrive].w,d3
    move.w d3,[IoParam::VOLUME,a0]
    Trap Control
    bne DropDrive
    cmpi.w #HARD_DISK_DRIVER & $FFFF,[StartupDriver].w
    bne StartOver
    DropDrive:
    move.w [StartupDrives].w,d0
    bclr d3,d0
    move.w d0,[StartupDrives].w
    StartOver:
    bra.w StartSystem

    ;; Shows a line of the greeting.
    ;; In: d0 = the line's number in the alerts' table, d7 = 0 for no greeting, a byte
    ShowLine:
    tst.b d7
    beq LineShown
    Trap SysError
    LineShown:
    rts
.endproc

;; Looks for a file in the directory that files are looked for in.
;; In: a3 = its name, a6 = the startup information
;; Out: zero = set when it is there, a0 = the parameter block
.proc FindStartupFile
    lea [STARTUP_PARAMETERS,a6],a0
    clr.w [IoParam::VOLUME,a0]
    clr.l [IoParam::FILE_VERSION,a0]
    move.l a3,[IoParam::NAME,a0]
    Trap GetFileInfo
    rts
.endproc

;; Loads a file's data fork, less its first block, under <BufPtr>: <LoadStartupFile> with <LOAD_UNDER_BUFFERS> in D3.
;; In: a1 = its name, a6 = the startup information
;; Out: d0 = 0 when it was loaded, zero = set for that, a1 = where it is
.proc LoadStartupCode
    moveq #LOAD_UNDER_BUFFERS,d3
.endproc

;; Loads a file's data fork.
;; In: a1 = its name, a6 = the startup information, d3 = where to load it: <LOAD_UNDER_BUFFERS> or <LOAD_TO_HEAP>, both
;; without its first block, or <LOAD_TO_BUFFER>, with it
;; Out: d0 = 0 when it was loaded, or when reading it failed with <LOAD_TO_HEAP>, zero = set for 0, a1 = where it is
.proc LoadStartupFile
    lea [STARTUP_PARAMETERS,a6],a0
    moveq #-1,d2
    lea [IoParam::NAME,a0],a2

    ; Fills in the parameter block in order: the name, the volume and the reference number, the version, to read only,
    ; and the file's buffer.
    move.l a1,[a2]+
    clr.l [a2]+
    clr.b [a2]+
    move.b #1,[a2]+
    pea [STARTUP_BYTES,a6]
    move.l [a7]+,[a2]
    Trap Open
    bne Done
    Trap GetEOF

    ; The file's end comes where the buffer was. D6 is how much of the file to leave out.
    bne Close
    move.l [a2]+,d4
    moveq #2,d6
    asl.w #8,d6
    sub.l d6,d4
    tst.w d3
    bmi ToHeap
    bne ToBuffer
    movea.l [BufPtr].w,a1
    suba.l d4,a1
    Read:
    lea [STARTUP_PARAMETERS,a6],a0
    lea [IoParam::BUFFER,a0],a2
    move.l a1,[a2]+
    move.l d4,[a2]+
    addq.w #4,a2
    move.w #FROM_START,[a2]+
    move.l d6,[a2]
    Trap Read
    bne Close
    moveq #0,d2
    Close:
    lea [STARTUP_PARAMETERS,a6],a0
    Trap Close
    Done:
    move.w d2,d0
    rts
    ToBuffer:
    lea [STARTUP_FILE_BUFFER,a6],a1
    add.l d6,d4
    moveq #0,d6
    bra Read
    ToHeap:
    move.l d4,d0
    Trap NewPtr, IN_SYSTEM
    move.w d0,d2
    bne Close
    movea.l a0,a1
    bra Read
.endproc

;; Makes a directory the one that files are looked for in, through a working directory. None, 0, changes nothing.
;; In: d0 = the directory, a6 = the startup information
.proc SetStartupDirectory
    tst.l d0
    beq Done
    lea [STARTUP_PARAMETERS,a6],a0
    move.l d0,[IoParam::DIRECTORY,a0]
    clr.l [IoParam::NAME,a0]
    move.l #'E' << 24 | 'R' << 16 | 'I' << 8 | 'K',[IoParam::DIRECTORY_OWNER,a0]
    moveq #1,d0
    Trap OpenWD
    bne Done
    Trap SetVol
    Done:
    rts
.endproc

;; Loads how the mouse's movements are scaled, a resource 'mcky' whose number is bits 3 to 7 of <SPVolCtl>.
;; Out: d0-d2, a0-a1 = changed
.proc LoadMouseSteps
    ; A number above 4 becomes 2, in the settings too.
    moveq #0,d0
    move.b [SPVolCtl].w,d0
    lsr.b #MOUSE_SETTING_SHIFT,d0
    cmpi.b #LAST_MOUSE_SETTING,d0
    ble LoadSteps
    move.l d3,-[a7]
    move.w #USUAL_MOUSE_SETTING,d0
    move.w d0,d3
    andi.b #(1 << MOUSE_SETTING_SHIFT) - 1,[SPVolCtl].w
    lsl.b #MOUSE_SETTING_SHIFT,d3
    or.b d3,[SPVolCtl].w
    move.l [a7]+,d3
    LoadSteps:
    subq.w #4,a7
    move.l #'m' << 24 | 'c' << 16 | 'k' << 8 | 'y',-[a7]
    move.w d0,-[a7]
    Trap GetResource
    move.l [a7]+,d0
    beq NoSteps
    movea.l d0,a0
    movea.l [a0],a0
    movea.l [MouseSpeedTable].w,a1
    adda.w #MouseSpeeds::STEPS,a1
    move.l [a0]+,[a1]+
    move.l [a0],[a1]
    NoSteps:
    rts
.endproc

;; Sets up the File Manager's memory, once: a trap that *Inside Macintosh* doesn't list.
;; In: d0 = how many files can be open, which is four times as many with more than 128K of memory, a6 = a second stack
;; for <MakeCache>
;; Out: d0 = 0, or -1 when there is no room
.proc InitFileSystem
    tst.w [FSFCBLen].w
    bpl.w Done
    move.w #FILE_CONTROL_BYTES,[FSFCBLen].w
    lea [FileVariables].w,a0
    moveq #81 - 1,d1
    Clear:
    clr.w [a0]+
    dbf d1,Clear
    move.w #2,[FileVariable034C].w
    cmpi.w #2,[MemTop].w
    ble MakeControlBlocks
    lsl.w #2,d0

    ; The files' control blocks, after a word with their size.
    MakeControlBlocks:
    move.w d0,d2
    mulu #FILE_CONTROL_BYTES,d0
    addq.w #2,d0
    move.w d0,d1
    Trap NewPtr, IN_SYSTEM | CLEAR
    bne.w FileSystemFailed
    move.w d1,[a0]
    move.l a0,[FCBSPtr].w

    ; The working directories' control blocks, as many as files.
    mulu #WORKING_DIRECTORY_BYTES,d2
    move.l d2,d0
    addq.w #2,d0
    move.w d0,d1
    Trap NewPtr, IN_SYSTEM | CLEAR
    bne.w FileSystemFailed
    move.w d1,[a0]
    move.l a0,[WorkingDirectories].w

    ; Notes them in <ProgramMemoryTable>.
    movea.l [ProgramMemoryTable].w,a2
    move.w [ClearLowMemory::WorkingDirectoriesPlace,pc],d0
    move.l a0,[0,a2,d0.w]
    not.l [0,a2,d0.w]
    move.w d1,[4,a2,d0.w]

    ; The File Manager's stack, with 16 bytes over it, and the table of the directories it searches.
    move.l #FILE_STACK_BYTES + 16,d0
    Trap NewPtr, IN_SYSTEM | CLEAR
    bne FileSystemFailed
    adda.w #FILE_STACK_BYTES,a0
    move.l a0,[FileStack].w
    moveq #6 + 50,d0
    Trap NewPtr, IN_SYSTEM | CLEAR
    bne FileSystemFailed
    move.w [ClearLowMemory::SearchPathPlace,pc],d0
    move.l a0,[0,a2,d0.w]
    not.l [0,a2,d0.w]
    addq.l #6,a0
    moveq #50,d0
    move.w d0,[a0]
    move.l a0,[SearchPath].w

    ; The caches, of 512 bytes a buffer: 1, 1 and 4, or 1, 2 and 16 with more than 128K.
    move.w #512,d1
    moveq #1,d0
    jsr [MakeCache].l
    bne FileSystemFailed
    move.l a1,[BitmapCache].w
    moveq #1,d0
    cmpi.w #2,[MemTop].w
    ble MakeVolumeCache
    moveq #2,d0
    MakeVolumeCache:
    jsr [MakeCache].l
    bne FileSystemFailed
    move.l a1,[VolumeCache].w
    moveq #4,d0
    cmpi.w #2,[MemTop].w
    ble MakeCatalogCache
    moveq #16,d0
    MakeCatalogCache:
    jsr [MakeCache].l
    bne FileSystemFailed
    move.l a1,[CatalogCache].w
    lea [AskForDisk,pc],a0
    move.l a0,[DiskSwitchHook].w
    Done:
    moveq #0,d0
    rts
.endproc

.proc FileSystemFailed
    moveq #-1,d0
    rts
.endproc

;; Sets up the event queue: a trap that *Inside Macintosh* doesn't list.
;; In: d0 = how many events can wait
;; Out: d0 = 0
.proc InitEventQueue
    move.w d0,d2
    moveq #EVENT_BYTES,d0
    mulu d2,d0
    move.l d0,d1
    Trap NewPtr, IN_SYSTEM | CLEAR
    lea [EventLimit].w,a1

    ; From <EventLimit> down: the entries less one, the empty queue, and where the entries are.
    subq.w #1,d2
    move.w d2,[a1]
    clr.l -[a1]
    clr.l -[a1]
    clr.w -[a1]
    move.l a0,-[a1]

    ; Ones mark an entry as free.
    MarkFree:
    not.w [a0]+
    subq.w #2,d1
    bne MarkFree
    move.w #~KEY_UP_EVENTS,-[a1]
    clr.w [LastKeyboard].w ; where the Macintosh Plus has the key that repeats
    rts
.endproc

;; Looks at each drive in turn until one has a startup disk, and shows a disk with a blinking question mark meanwhile,
;; or with a cross after ejecting one that isn't a startup disk.
;; In: a6 = where the disk's first two blocks go
;; Out: d0-d6, a0-a4 = changed
.proc FindStartupDisk
    ; A2 is the drive's entry in the queue, or 0 for the first, A3 the test that a drive must pass, A4 when the icon is
    ; drawn again, D3 and D4 the drive and the driver to start from, and D6 how the icon blinks (<StartupBlink>).
    bsr.w ChooseFirstDrive
    bsr.w LoadScsiDrivers
    bsr.w WaitForScsiDisks
    bra TryDrive
    NextRound:
    bsr.w AllowAnyDrive
    bsr.w LoadScsiDrivers
    TryNext:
    bsr.w Blink
    TryDrive:
    bsr.w NextCandidate
    beq NextRound
    bsr.w NameDrive
    bsr.w EjectIfAsked
    beq TryNext
    bsr.w ReadStartupBlocks
    beq Found
    bsr.w DealWithFailure
    bra TryNext
    Found:
    bra.w GreetHappily
.endproc

;; Gets the drive to start from: the GetDefaultStartup trap.
;; In: a0 = where its four bytes go: a drive or $FFFF for any, and a driver or 0 for none
;; Out: d0 = 0
;; Keeps: d1-d7, a0-a7
.proc ReadStartupSetting
    move.l #4 << 16 | STARTUP_SETTING,d0
    Trap ReadMoreSettings
    rts
.endproc

;; Sets the drive to start from: the SetDefaultStartup trap.
;; In: a0 = its four bytes, as <ReadStartupSetting> gives them
;; Out: d0 = 0
;; Keeps: d1-d7, a0-a7
.proc WriteStartupSetting
    move.l #4 << 16 | STARTUP_SETTING,d0
    Trap WriteMoreSettings
    rts
.endproc

;; Reads or changes how long the startup waits for a SCSI disk: the InternalWait trap.
;; In: a0 = what to do, 0 to 7, d0 = for some of them, a value, a byte
;; Out: d0 = the result, a byte, d1, a0-a1 = changed
.proc DoInternalWait
    ; It lets 8 and 9 through too, for which there are no routines: they take the next routine's code for offsets.
    move.l a0,d1
    cmpi.w #LAST_WAIT_CODE,d1
    bhi WaitDone
    lsl.w #1,d1
    lea [WaitRoutines,pc],a1
    move.w [0,a1,d1.w],d1
    jsr [0,a1,d1.w]
    WaitDone:
    rts

    ;; The routines for 0 to 7, as words from here.
    WaitRoutines:
    .dbyt GetWaitSeconds - WaitRoutines, SetWaitSeconds - WaitRoutines
    .dbyt GetWaitFlags - WaitRoutines, SetWaitFlags - WaitRoutines
    .dbyt SetSkipWait - WaitRoutines, ClearSkipWait - WaitRoutines
    .dbyt SetWaiting - WaitRoutines, ClearWaiting - WaitRoutines
.endproc

;; Sets out for <FindStartupDisk>: which drive the settings name, and that the search starts now.
;; Out: d3 = the drive, or $FFFF for any, d4 = its driver, or 0 for none, words, a2 = 0, a3 = the test for the drives,
;;   <IsChosenDrive> or <IsAnyDrive>, a4 = <Ticks>, d6 = 0, a word, d0-d2, a0 = changed
.proc ChooseFirstDrive
    subq.l #4,a7
    movea.l a7,a0
    Trap GetDefaultStartup
    move.w [a7]+,d3
    move.w [a7]+,d4
    suba.l a2,a2
    lea [IsChosenDrive,pc],a3
    tst.w d4
    bne TestChosen
    lea [IsAnyDrive,pc],a3
    TestChosen:
    movea.l [Ticks].w,a4
    clr.w d6
    rts
.endproc

;; Waits until the SCSI disk with the ID 0, the one inside, has given a drive, until 15 seconds or as many as the
;; settings say after the startup began. A disk needs a while after power-up.
;; Out: d0-d1, a0 = changed
.proc WaitForScsiDisks
    movem.l d5/a2,-[a7]

    ; Not if the last startup waited in vain, and none was found since.
    movea.w #WaitCode::GET_FLAGS,a0
    Trap InternalWait
    andi.b #1 << SKIP_WAIT_BIT,d0
    bne NoWait
    suba.l a0,a0
    Trap InternalWait
    bne NoteEnd
    move.w #USUAL_SCSI_WAIT,d0
    NoteEnd:
    mulu #TICKS_IN_SECOND,d0
    move.l d0,d5
    movea.w #WaitCode::SET_WAITING,a0 ; notes that the startup waits
    Trap InternalWait

    ; Command, Option, Shift and Delete held down leave this disk out.
    Look:
    move.w [KeysHeld + 6].w,d0
    cmpi.w #WITHOUT_INNER_DISK_KEYS,d0
    beq NoWait
    moveq #1,d0
    jsr [StartScsiDisks,pc]
    beq WaitOver
    suba.l a2,a2
    NextDrive:
    bsr.w NextInQueue
    beq NotThere
    cmpi.w #FIRST_SCSI_DRIVER & $FFFF,[Drive::DRIVER,a2] ; the disk with the ID 0
    bne NextDrive
    bra WaitOver
    NotThere:
    cmp.l [Ticks].w,d5
    bcc Look
    movea.w #WaitCode::SET_SKIP,a0 ; leaves the wait out next time
    Trap InternalWait
    WaitOver:
    movea.w #WaitCode::CLEAR_WAITING,a0
    Trap InternalWait ; the wait is over
    NoWait:
    movem.l [a7]+,d5/a2
    rts
.endproc

;; Starts the SCSI disks that are there now: all of them, or all but the one with the ID 0 while Command, Option, Shift
;; and Delete are held down.
;; Out: d0-d1 = changed
.proc LoadScsiDrivers
    moveq #-2,d0
    move.w [KeysHeld + 6].w,d1
    cmpi.w #WITHOUT_INNER_DISK_KEYS,d1
    beq StartThem
    moveq #-1,d0
    StartThem:
    jsr [StartScsiDisks,pc]
    rts
.endproc

;; After a round without a startup disk, lets any drive be the one, unless it was to be the disk driver's.
;; In: d4 = the driver to start from, a word
;; Out: a3 = <IsAnyDrive>, or as before
;; Keeps: d0-d7, a0-a2, a4-a7
.proc AllowAnyDrive
    cmpi.w #DISK_DRIVER & $FFFF,d4
    beq KeepTest
    lea [IsAnyDrive,pc],a3
    KeepTest:
    rts
.endproc

;; Finds the next drive that may have a startup disk.
;; In: a2 = the last drive's entry in the queue, or 0 for the first, a3-a4, d3-d4 = as <ChooseFirstDrive> gives them
;; Out: a2 = the next one's, or 0 for none, zero = set for none, d0-d1 = changed
;; Keeps: d2-d7, a0-a1, a3-a7
.proc NextCandidate
    bsr.w NextInQueue
    beq Return
    bsr.w CanStartFrom
    beq NextCandidate
    jsr [a3]
    bne NextCandidate
    Return:
    move.l a2,d0
    rts
.endproc

;; Goes on to the next drive in the queue.
;; In: a2 = a drive's entry, or 0
;; Out: a2 = the entry after it, or for 0 the first, or 0 after the last, d0 = A2, zero = set for 0
;; Keeps: d1-d7, a0-a1, a3-a7
.proc NextInQueue
    move.l a2,d0
    bne Next
    movea.l [DrvQHdr + 2].w,a2
    bra Return
    Next:
    movea.l [a2],a2
    Return:
    move.l a2,d0
    rts
.endproc

;; Fills in the startup's parameter block for a drive, and notes the drive.
;; In: a2 = its entry in the queue, a6 = as in <StartFromDisk>
;; Out: a0 = the parameter block, d0 = the drive, a word
;; Keeps: d1-d7, a1-a7
.proc NameDrive
    lea [STARTUP_PARAMETERS,a6],a0
    move.w [Drive::DRIVER,a2],d0
    move.w d0,[IoParam::REFERENCE,a0]
    move.w d0,[StartupDriver].w
    move.w [Drive::NUMBER,a2],d0
    move.w d0,[IoParam::VOLUME,a0]
    move.w d0,[BootDrive].w
    rts
.endproc

;; Ejects the disk if the mouse's button is held down.
;; In: a6 = as in <StartFromDisk>
;; Out: zero = set if the disk was ejected, d0-d2, a0-a1 = changed if it was
.proc EjectIfAsked
    tst.b [MouseButton].w
    bmi Return
    bsr.w EjectStartupDisk
    Return:
    rts
.endproc

;; Reads the disk's first two blocks.
;; In: a0 = the parameter block with the drive, a6 = where the blocks go
;; Out: zero = set for a startup disk, d0 = the read's result, a word, d1-d2, a1 = changed
.proc ReadStartupBlocks
    move.w #FROM_START,[IoParam::POSITION_MODE,a0]
    clr.l [IoParam::POSITION,a0]
    move.l a6,[IoParam::BUFFER,a0]
    move.l #STARTUP_BYTES,[IoParam::COUNT,a0]
    Trap Read
    bne Return
    cmpi.w #STARTUP_MARK,[a6]
    Return:
    rts
.endproc

;; After a drive didn't give startup blocks: ejects a disk that isn't a startup disk, is to leave out a drive that
;; isn't there or can't eject (<LeaveOutDrive>), and has the cross shown.
;; In: d0 = the read's result, a word, a2 = the drive's entry in the queue, a6 = as in <StartFromDisk>
;; Out: d6 = <StartupBlink::NEW_CROSS_BIT> is set if the cross is to be shown, d0-d2, a0-a1 = changed
.proc DealWithFailure
    cmpi.w #ERROR_NO_DISK,d0
    beq Return
    cmpi.w #ERROR_NO_DRIVE,d0
    beq NoDrive
    bsr.w EjectStartupDisk
    beq Ejected
    NoDrive:
    bsr.w LeaveOutDrive
    Ejected:
    bsr.w CrossForDisk
    Return:
    rts
.endproc

;; Draws the disk's icon once a second: with the question mark, or for a while with the cross, or bare every other time.
;; In: d6 = how the icon blinks, as in <StartupBlink>, a4 = when to draw next, a long
;; Out: d0-d2, a0-a1 = changed, d6, a4 = for the next time
.proc Blink
    ; Not the first time.
    bset #StartupBlink::STARTED_BIT,d6
    beq Return
    cmpa.l [Ticks].w,a4
    bhi Return
    movea.l [Ticks].w,a4
    adda.w #TICKS_IN_SECOND,a4
    bclr #StartupBlink::NEW_CROSS_BIT,d6
    beq NoNewCross
    move.b #CROSS_TIMES,d6
    NoNewCross:
    bchg #StartupBlink::BARE_BIT,d6
    bne WithMark
    bsr.w DrawBareDisk
    bra Return
    WithMark:
    tst.b d6
    beq WithQuestionMark
    bsr.w DrawDiskWithCross
    subq.b #1,d6
    bra Return
    WithQuestionMark:
    bsr.w DrawDiskWithQuestion
    Return:
    rts
.endproc

;; Has <Blink> show the cross.
;; Out: d6 = <StartupBlink::NEW_CROSS_BIT> is set
;; Keeps: d0-d5, d7, a0-a7
.proc AskForCross
    bset #StartupBlink::NEW_CROSS_BIT,d6
    rts
.endproc

;; Draws the happy Macintosh.
;; Out: d0-d5, a0-a4 = changed
.proc GreetHappily
    Trap HideCursor
    movem.l a5-a6,-[a7]
    lea [Drawn,pc],a6
    jmp [DrawHappyMac,pc]
    Drawn:
    movem.l [a7]+,a5-a6
    rts
.endproc

;; Ejects the disk in the drive of the startup's parameter block.
;; In: a6 = as in <StartFromDisk>
;; Out: d0 = the result, a word, with the flags for it, a0 = the parameter block, d1-d2, a1 = changed
.proc EjectStartupDisk
    lea [STARTUP_PARAMETERS,a6],a0
    Eject:
    move.w #CONTROL_EJECT,[IoParam::CONTROL_CODE,a0]
    Trap Control
    rts
.endproc

;; Checks whether a drive can be started from, and hasn't been left out.
;; In: a2 = its entry in the queue
;; Out: zero = clear if it can, and by a mistake also for a drive that <IsKnownDrive> doesn't know, d0-d1 = changed
;; Keeps: d2-d7, a0-a7
.proc CanStartFrom
    bsr.w IsKnownDrive
    bne Return
    move.w [Drive::NUMBER,a2],d1
    move.w [StartupDrives].w,d0
    btst d1,d0
    Return:
    rts
.endproc

;; Checks whether a drive is the one that the settings name, or one of the disk driver's, which always pass.
;; In: a2 = its entry in the queue, d3 = the drive or $FFFF, d4 = its driver, words
;; Out: zero = set if it is
;; Keeps: d0-d7, a0-a7
.proc IsChosenDrive
    cmp.w [Drive::DRIVER,a2],d4
    bne IsDiskDrive
    cmpi.w #ANY_DRIVE,d3
    beq Return
    cmp.w [Drive::NUMBER,a2],d3
    bne IsDiskDrive
    Return:
    rts
.endproc

;; Checks whether a drive is the disk driver's.
;; In: a2 = its entry in the queue
;; Out: zero = set if it is
;; Keeps: d0-d7, a0-a7
.proc IsDiskDrive
    cmpi.w #DISK_DRIVER & $FFFF,[Drive::DRIVER,a2]
    rts
.endproc

;; Checks whether a drive is a Hard Disk 20 at the disk port.
;; In: a2 = its entry in the queue
;; Out: zero = set if it is
;; Keeps: d0-d7, a0-a7
.proc IsHardDisk20
    cmpi.w #HARD_DISK_DRIVER & $FFFF,[Drive::DRIVER,a2]
    rts
.endproc

;; Checks whether a drive is a SCSI disk, by its driver.
;; In: a2 = its entry in the queue
;; Out: zero = set if it is, d0 = changed
;; Keeps: d1-d7, a0-a7
.proc IsScsiDisk
    move.w [Drive::DRIVER,a2],d0
    cmpi.w #(FIRST_SCSI_DRIVER - 7) & $FFFF,d0
    bcs Return
    cmpi.w #FIRST_SCSI_DRIVER & $FFFF,d0
    bhi Return
    moveq #0,d0
    Return:
    rts
.endproc

;; The test that every drive passes.
;; Out: zero = set
;; Keeps: d0-d7, a0-a7
.proc IsAnyDrive
    cmp.w d0,d0
    rts
.endproc

;; Is to have a drive left out from now on. But it only reckons that, and doesn't store it: <StartupDrives> stays as it
;; is.
;; In: a2 = its entry in the queue
;; Out: d0-d1 = changed
;; Keeps: d2-d7, a0-a7
.proc LeaveOutDrive
    bsr.w IsKnownDrive
    bne Return
    move.w [Drive::NUMBER,a2],d1
    move.w [StartupDrives].w,d0
    bclr d1,d0
    Return:
    rts
.endproc

;; Checks whether a drive is of a kind that the ROM knows, and has a number up to 15: whether <StartupDrives> has a bit
;; for it.
;; In: a2 = its entry in the queue
;; Out: zero = set if it is, d0 = changed
;; Keeps: d1-d7, a0-a7
.proc IsKnownDrive
    bsr.w IsDiskDrive
    beq CheckNumber
    bsr.w IsHardDisk20
    beq CheckNumber
    bsr.w IsScsiDisk
    bne Return
    CheckNumber:
    cmpi.w #15,[Drive::NUMBER,a2]
    bhi Return
    moveq #0,d0
    Return:
    rts
.endproc

;; Has <Blink> show the cross for a disk drive.
;; In: a2 = the drive's entry in the queue
;; Out: d6 = <StartupBlink::NEW_CROSS_BIT> is set for a disk drive
;; Keeps: d0-d5, d7, a0-a7
.proc CrossForDisk
    bsr.w IsDiskDrive
    bne Return
    bsr.w AskForCross
    Return:
    rts
.endproc

;; Draws the disk's icon without a mark.
;; Out: d0-d2, a0-a1 = changed
.proc DrawBareDisk
    suba.l a0,a0
    jmp [KeepRegisters,pc]
.endproc

;; Draws the disk's icon with the question mark.
;; Out: d0-d2, a0-a1 = changed
.proc DrawDiskWithQuestion
    lea [QuestionMark,pc],a0
    jmp [KeepRegisters,pc]
.endproc

;; Draws the disk's icon with the cross.
;; Out: d0-d2, a0-a1 = changed
.proc DrawDiskWithCross
    lea [Cross,pc],a0
    jmp [KeepRegisters,pc]
.endproc

;; Goes on into <DrawStartupIcon>, which gives the registers back.
;; In: a0 = the mark, 15 lines of 16 pixels, or 0 for none
;; Out: d0-d2, a0-a1 = changed
.proc KeepRegisters
    movem.l d3-d7/a2-a6,-[a7]
    move.l a0,d7
.endproc

;; Draws the disk's icon in the middle of the screen, and a mark on it.
;; In: d7 = the mark, 15 lines of 16 pixels, or 0 for none, (a7) = D3 to D7 and A2 to A6, as <KeepRegisters> saves
;;   them
.proc DrawStartupIcon
    Trap HideCursor
    move.l [Ticks].w,d0
    WaitTick:
    cmp.l [Ticks].w,d0
    beq WaitTick
    lea [DiskIcon,pc],a4
    movea.l #TopScreen + ICON_LINE * SCREEN_ROW_BYTES + ICON_COLUMN,a2
    lea [DiskDrawn,pc],a6
    jmp [DrawIcon,pc]
    DiskDrawn:
    tst.w d7
    beq Done
    movea.l #TopScreen + (ICON_LINE + 15) * SCREEN_ROW_BYTES + ICON_COLUMN + 1,a2
    movea.l d7,a4
    moveq #15 - 1,d2
    lea [Done,pc],a6
    jmp [DrawFace,pc]
    Done:
    Trap ShowCursor
    movem.l [a7]+,d3-d7/a2-a6
    rts
.endproc

;; The question mark on the disk, 15 lines of 16 pixels.
QuestionMark:
    .byte %00000000, %00000000
    .byte %00000000, %00000000
    .byte %00000111, %11100000
    .byte %00001111, %11110000
    .byte %00001100, %00110000
    .byte %00001100, %00110000
    .byte %00000000, %01110000
    .byte %00000000, %11100000
    .byte %00000001, %11000000
    .byte %00000001, %10000000
    .byte %00000001, %10000000
    .byte %00000000, %00000000
    .byte %00000001, %10000000
    .byte %00000001, %10000000
    .byte %00000000, %00000000

;; The cross on the disk, 15 lines of 16 pixels.
Cross:
    .byte %00000000, %00000000
    .byte %00000000, %00000000
    .byte %00010000, %00001000
    .byte %00111000, %00011100
    .byte %00011100, %00111000
    .byte %00001110, %01110000
    .byte %00000111, %11100000
    .byte %00000011, %11000000
    .byte %00000011, %11000000
    .byte %00000111, %11100000
    .byte %00001110, %01110000
    .byte %00011100, %00111000
    .byte %00111000, %00011100
    .byte %00010000, %00001000
    .byte %00000000, %00000000

;; The disk, packed as <DrawIcon> takes it.
DiskIcon:
    .byte $00, $7F, $FF, $FF, $F5, $FE, $FF, $FE, $FF, $33, $70, $0F, $F8, $07, $F7, $03
    .byte $FF, $BB, $F8, $70, $98, $01, $FF, $FF, $FF, $FE, $FF, $00, $07, $FF, $FF, $E0
    .byte $0F, $FF, $FF, $F0, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $0F, $77, $FF, $FF, $EF
