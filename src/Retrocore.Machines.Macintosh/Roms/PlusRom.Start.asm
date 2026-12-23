; retrocore: style=strict
;; Macintosh Plus ROM: reset and startup ($400000-$400D75)
;;
;; The ROM's header, what it does at reset, and the startup to the first program. Reset finds the ROM at address 0 too,
;; from where the 68000 takes its stack pointer and program counter, <RomHeader>'s first two longs. <Reset> tests the
;; hardware with no memory to rely on, so its routines take where to return to in A6 or A5. <StartSystem> then sets up
;; low memory, the trap dispatcher and the managers, and <FindStartupDisk> looks for a disk, whose first two blocks say
;; how <StartFromDisk> goes on: the System file, the debugger, the 'INIT' resources and the first program.
;;
;; *Inside Macintosh* describes the startup (INSIDEMAC3, chapter 2, and INSIDEMAC5, "The Start Manager") and the
;; system startup information, a disk's first two blocks (<Startup>).

; The clock chip's commands and settings.

;; Reads the first byte of the clock chip's settings, which <ClockCommand> takes: <SPValid>'s.
CLOCK_READ_VALID = $C1

;; Reads the clock chip's setting of the sound's volume, <SPVolCtl>'s.
CLOCK_READ_VOLUME = $A1

;; What the first byte of the settings is when they are good.
SETTINGS_VALID = $A8

;; The bits of a command that tell a two-byte one.
CLOCK_LONG_MASK = $78

;; What those bits are in a two-byte command.
CLOCK_LONG = $38

;; Of <SPMisc2>, whether the mouse's fast movements are doubled.
SETTING_MOUSE_SCALING_BIT = 6

;; Of <SPMisc2>, whether to look for a startup disk in the external drive first.
SETTING_EXTERNAL_DRIVE_BIT = 4

; The self-test's hardware, screen and sound.

;; Port A at the start: the main screen and sound buffers, the drives' SEL line high and the overlay off. Its volume
;; bits are not used.
PORT_A_START = $6B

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

;; How many digits the sad Macintosh has.
CODE_DIGITS = 6

;; The line of the screen that the sad Macintosh's digits start on.
CODE_LINE = 179

;; The byte of its line that the sad Macintosh's digits start at.
CODE_COLUMN = 29

;; The line of the screen that <ShowFailure> counts on.
COUNTER_LINE = 187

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
ToolboxTable = $0C00

;; How many routines <ToolboxTable> has.
TOOLBOX_TRAPS = 512

;; The handles of the packages 0 to 7, which are resources.
PackageHandles = $0AB8

;; The bytes of a queue's header: its flags, first entry and last.
QUEUE_BYTES = 10

;; The bytes in <ProgramMemoryTable>.
PROGRAM_MEMORY_BYTES = 32

;; Where the system heap starts.
SYSTEM_HEAP = $1400

;; The drivers that the unit table has room for.
UNIT_ENTRIES = 48

;; What <HardwareFlags> starts as with a SCSI controller.
HARDWARE_SCSI = $C0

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

;; QuickDraw's globals that the startup uses, as offsets from its variable for the current port, the last of them.
.enum QuickDrawGlobals
    ;; The gray pattern.
    ;; Also: gray (INSIDEMAC3)
    GRAY = -$18
    ;; The arrow, a cursor.
    ;; Also: arrow (INSIDEMAC3)
    ARROW = -$6C
    ;; The screen's rectangle.
    SCREEN_BOUNDS = -$74
.endenum

;; Of a drawing port, its image's address, bytes to a line and rectangle.
;; Also: portBits (INSIDEMAC3)
PORT_BITS = 2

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
    ; The sum of the words after this long, which <TestRomAndMemory> checks.
    Long $4D1F8172
    Long RomStart + ResetEntry - RomHeader

    ; The version: ROM type 0, version $75.
    .dbyt $0075

    ; Entries: the startup without a tester's ROM, <FindStartupDisk>'s for a disk that failed, <ReadPhase> and the
    ; self-test that runs over and over.
    bra.w Reset::Start
    bra.w FindStartupDisk::EjectDisk
    bra.w Reset::ReadPhase
    bra.w RepeatSelfTest

    ; Where the ROM's resources are, from its start.
    Long $0176F8

    ; An entry of the File Manager's.
    jmp [EjectDrive,pc]
    .res 8

;; Where the 68000 starts.
ResetEntry:
    bra.w Reset

;; Runs the self-test over and over, for a tester's ROM: as many times as A7 says, or until it fails, and then starts
;; up as after reset. Memory's patterns are tested the first time only, as D6 is 0 after them.
;; In: d0 = a byte to store at (A0) first, a0 = where, a7 = how many times, a3 = the start of memory, d6 = as
;; <TestRomAndMemory> takes it
.proc RepeatSelfTest
    move.b d0,[a0]
    Again:
    lea [Tested,pc],a6
    bra.w TestRomAndMemory
    Tested:
    bne.w ShowFailure
    subq.l #1,a7
    move.l a7,d0
    bne Again
.endproc

;; The reset: tests the hardware and memory, sounds the startup bell, and shows the sad Macintosh for a failure or goes
;; on to <StartSystem>. Where a tester's ROM is, it takes over first.
.proc Reset
    movem.l [TestRomReset],d0/a0
    cmpi.l #TEST_ROM_PRESENT,d0
    bne Start

    ; The tester's ROM returns through A1, or not at all.
    lea [Start,pc],a1
    jmp [a0]

    ;; Reads the phase of the clocks: three words, bit 0 of each.
    ;; In: a5 = where to return to
    ;; Out: d0-d2 = the words
    ReadPhase:
    movem.w [PhaseRead],d0-d2
    jmp [a5]
    Start:
    move #INTERRUPTS_OFF,sr
    lea [InPhase,pc],a5
    bra ReadPhase

    ; The bit that most of the reads have is the phase. An access by a word to the SCC moves the phase by one of
    ; the 68000's clocks, and the byte read before, at an odd address, resets the SCC.
    InPhase:
    moveq #1,d7
    lea [SccReadBase - 1],a6
    tst.b [a6]+
    and.w d7,d0
    and.w d7,d1
    and.w d7,d2
    add.w d2,d0
    add.w d1,d0
    subq.w #1,d0
    ble SetUpVia
    tst.w [a6]

    ; From here A3 is the start of memory, 0, where it will be once the overlay is off.
    SetUpVia:
    suba.l a3,a3
    movea.l #TopScreen,a2
    movea.l #ViaBase,a5
    move.b #PortB::OUTPUTS,[Via::DIRECTION_B,a5]
    move.b #PortB::OUTPUTS,[a5]

    ; Asks the clock chip whether its settings are good, and for the volume when they are.
    moveq #CLOCK_READ_VALID - $100,d1
    lea [ValidRead,pc],a5
    bra.w ClockCommand
    ValidRead:
    cmpi.b #SETTINGS_VALID,d2
    beq ReadVolume
    moveq #PortA::VOLUME_MASK,d2
    bra SetVolume
    ReadVolume:
    moveq #CLOCK_READ_VOLUME - $100,d1
    lea [SetVolume,pc],a5
    bra.w ClockCommand

    ; Port A: that volume, the main screen and sound buffers, the drives' SEL high, and the overlay off, so that memory
    ; is at 0.
    SetVolume:
    moveq #PortA::VOLUME_MASK,d4
    and.b d2,d4
    moveq #~PortA::VOLUME_MASK,d2
    andi.b #PORT_A_START,d2
    or.b d4,d2
    movea.l #ViaBase,a5
    move.b d2,[Via::BUFFER_A,a5]
    move.b #PortA::OUTPUTS,[Via::DIRECTION_A,a5]

    ; Bit 7 of D6 is the mouse's button, 0 while it is down, which skips the long test of memory.
    move.b [a5],d6
    lsl.b #4,d6
    move.b #$80 | 1 << VERTICAL_BLANKING_BIT,[Via::INTERRUPT_ENABLE,a5]
    clr.b [Via::PERIPHERAL_CONTROL,a5]
    lea [ScreenCleared,pc],a6
    bra.w ClearScreen
    ScreenCleared:
    moveq #STARTUP_BELL_FRAMES,d3
    lea [BellSounded,pc],a6
    bra.w SoundBell
    BellSounded:
    bset #PortB::SOUND_OFF_BIT,[a5]

    ; Sets the IWM's mode, which it takes only while no drive is on, until its status shows it.
    movea.l #IwmBase,a0
    moveq #IWM_MODE,d0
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
    lea [Tested,pc],a6
    bra.w TestRomAndMemory
    Tested:
    beq.w StartMemory
.endproc

;; Shows the sad Macintosh with six hexadecimal digits: the test that failed, and what it found. Then counts for ever,
;; in two bytes of the screen under them, to show that the 68000 runs.
;; In: a4 = the test (<TestRomAndMemory>), d1 = the bits that were wrong
.proc ShowFailure
    movem.l d0-d7/a0-a7,[ErrorRegisters]
    tst.b [IwmBase + Iwm::MOTOR_OFF]
    lea [TopScreen],a2
    lea [ScreenCleared,pc],a6
    bra.w ClearScreen
    ScreenCleared:
    move.w a4,d0
    lea [IconDrawn,pc],a5
    bra.w DrawSadMac
    IconDrawn:
    swap d0
    move.w d1,d0
    lsl.l #8,d0
    movea.l #TopScreen + CODE_LINE * SCREEN_ROW_BYTES + CODE_COLUMN,a2
    moveq #CODE_DIGITS - 1,d4

    ; A digit's three bytes are its six lines, four pixels each, which go in the middle of a black byte.
    NextDigit:
    rol.l #4,d0
    move.w d0,d5
    andi.w #$000F,d5
    mulu #3,d5
    lea [HexDigits,pc,d5.w],a1
    moveq #%11000011 - $100,d1
    moveq #3 - 1,d3
    NextLines:
    move.b [a1],d5
    lsr.w #2,d5
    or.w d1,d5
    move.b d5,[a2]
    adda.w #SCREEN_ROW_BYTES,a2
    move.b [a1]+,d5
    lsl.w #2,d5
    or.w d1,d5
    move.b d5,[a2]
    adda.w #SCREEN_ROW_BYTES,a2
    dbf d3,NextLines
    suba.w #6 * SCREEN_ROW_BYTES - 1,a2
    dbf d4,NextDigit
    movea.l #TopScreen + COUNTER_LINE * SCREEN_ROW_BYTES + CODE_COLUMN + 2,a2
    move #INTERRUPTS_OFF,sr
    Count:
    addq.l #1,d0
    swap d0
    move.b d0,[a2]
    move.b [a2],[1,a2]
    swap d0
    bra Count
.endproc

;; The digits 0 to F for <ShowFailure>, three bytes each: six lines of four pixels, black where a bit is set.
HexDigits:
    .byte $96, $42, $69 ; 0
    .byte $B3, $BB, $B1 ; 1
    .byte $96, $ED, $B0 ; 2
    .byte $0E, $9E, $69 ; 3
    .byte $66, $60, $EE ; 4
    .byte $07, $1E, $69 ; 5
    .byte $87, $16, $69 ; 6
    .byte $0E, $DD, $BB ; 7
    .byte $96, $96, $69 ; 8
    .byte $96, $68, $E1 ; 9
    .byte $96, $60, $66 ; A
    .byte $16, $16, $61 ; B
    .byte $87, $77, $78 ; C
    .byte $16, $66, $61 ; D
    .byte $07, $17, $70 ; E
    .byte $07, $17, $77 ; F

;; Makes the screen black.
;; In: a2 = the screen, a6 = where to return to
;; Keeps: d0, d1, d4-d7, a0, a1, a3-a7
.proc ClearScreen
    moveq #-1,d3
    move.w #SCREEN_BYTES / 4 - 1,d2
    Next:
    move.l d3,[a2]+
    dbf d2,Next
    jmp [a6]
.endproc

;; Sends the clock chip a command, and its data or reads its answer. A command with $38 in its bits 3 to 6 is two
;; bytes long, for the newer chip's further memory. Leaves the interrupts of levels 1 to 3 held off.
;; In: d1 = the command, whose bit 7 says to read, d2 = the data to write, a5 = where to return to
;; Out: d2 = the data read
;; Keeps: d0, d7, a0, a2-a5, a7
.proc ClockCommand
    ori #INTERRUPTS_HELD,sr
    movea.l #ViaBase,a1
    move.b [a1],d3
    moveq #PortB::CLOCK_SHIFT_BIT,d4
    andi.b #~(1 << PortB::CLOCK_SHIFT_BIT | 1 << PortB::CLOCK_ENABLE_BIT),d3
    move.w d1,d6

    ; A two-byte command's low byte goes first.
    andi.w #CLOCK_LONG_MASK,d6
    cmpi.w #CLOCK_LONG,d6
    bne OneByte
    move.w d1,d6
    lea [FirstByteSent,pc],a6
    bra.w SendClockByte
    FirstByteSent:
    lsr.w #8,d1
    tst.b d6
    bra Direction
    OneByte:
    tst.b d1
    Direction:
    bmi Read
    lea [CommandSent,pc],a6
    bra.w SendClockByte
    CommandSent:
    move.w d2,d1
    lea [DataSent,pc],a6
    bra.w SendClockByte
    DataSent:
    bra Done
    Read:
    lea [ReadCommandSent,pc],a6
    bra.w SendClockByte
    ReadCommandSent:
    lea [Done,pc],a6
    bra.w ReceiveClockByte
    Done:
    bset #PortB::CLOCK_ENABLE_BIT,[a1]
    jmp [a5]
.endproc

;; Shifts a byte out to the clock chip, high bit first.
;; In: d1 = the byte, d3 = port B with the chip selected, d4 = <PortB::CLOCK_SHIFT_BIT>, a1 = <ViaBase>, a6 = where to
;; return to
;; Keeps: d0, d2, d4, d6, d7, a0-a7
.proc SendClockByte
    moveq #8 - 1,d5
    NextBit:
    ror.b #1,d3
    roxl.b #1,d1
    roxl.b #1,d3
    move.b d3,[a1]
    bset d4,[a1]
    dbf d5,NextBit
    jmp [a6]
.endproc

;; Shifts a byte in from the clock chip, high bit first.
;; In: d3 = port B with the chip selected, a1 = <ViaBase>, a6 = where to return to
;; Out: d2 = the byte
;; Keeps: d0, d3, d6, d7, a0-a7
.proc ReceiveClockByte
    moveq #8 - 1,d5
    bclr #PortB::CLOCK_DATA_BIT,[Via::DIRECTION_B,a1]
    move.b d3,d4
    bset #PortB::CLOCK_SHIFT_BIT,d4
    NextBit:
    move.b d3,[a1]
    move.b d4,[a1]
    move.b [a1],d1
    lsr.b #1,d1
    roxl.b #1,d2
    dbf d5,NextBit
    bset #PortB::CLOCK_DATA_BIT,[Via::DIRECTION_B,a1]
    jmp [a6]
.endproc

;; Sounds the startup bell, which <SysBeep> uses too: a square wave that each frame smooths, so that
;; it softens as it fades.
;; In: d3 = how many frames, a6 = where to return to
;; Keeps: d6, d7, a2, a3, a6, a7
.proc SoundBell
    lea [ViaBase],a5
    lea [TopSound],a0
    movea.l a0,a4

    ; Starts at a frame's start: by the ticks, or while interrupts are off by the VIA's flag.
    move sr,d5
    andi.w #INTERRUPT_MASK,d5
    bne NoInterrupts
    move.l [Ticks].w,d0
    WaitTick:
    cmp.l [Ticks].w,d0
    beq WaitTick
    bra FrameStarted
    NoInterrupts:
    moveq #-1,d0
    WaitBlanking:
    btst #VERTICAL_BLANKING_BIT,[Via::INTERRUPT_FLAGS,a5]
    dbne d0,WaitBlanking
    move.b #1 << VERTICAL_BLANKING_BIT,[Via::INTERRUPT_FLAGS,a5]

    ; Then waits about 4 milliseconds.
    FrameStarted:
    move.w #$0D00,d0
    Delay:
    dbf d0,Delay

    ; Fills the buffer with the wave: five times four levels of 19 samples, which is ten samples more than it has.
    moveq #5 - 1,d0
    NextWave:
    move.l #$C006FA40,d1
    NextLevel:
    moveq #19,d2
    NextSample:
    move.b d1,[a0]
    addq.w #2,a0
    subq.w #1,d2
    bne NextSample
    lsr.l #8,d1
    bne NextLevel
    dbf d0,NextWave
    bclr #PortB::SOUND_OFF_BIT,[a5]
    addq.w #1,d3
    bra WaitFrame

    ; The first samples become the means of those from 73 on, each a quarter of a sample, twice the next and the one
    ; after. The rest of the buffer repeats the last of them.
    SmoothFrame:
    movea.l a4,a0
    lea [2 * 73,a0],a1
    moveq #SMOOTHED_SAMPLES - 1,d0
    NextMean:
    move.b [a1],d2
    addq.w #4,a1
    move.b [a1],d1
    add.w d1,d2
    subq.w #2,a1
    move.b [a1],d1
    add.w d1,d2
    add.w d1,d2
    addq.w #3,d2
    asr.w #2,d2
    move.b d2,[a0]
    addq.w #2,a0
    dbf d0,NextMean
    move.w #SOUND_WORDS - SMOOTHED_SAMPLES - 1,d0
    Repeat:
    move.b [-2 * REPEATED_SAMPLES,a0],[a0]
    addq.w #2,a0
    dbf d0,Repeat
    WaitFrame:
    moveq #-1,d0
    tst.w d5
    bne WaitNextBlanking
    move.l [Ticks].w,d0
    WaitNextTick:
    cmp.l [Ticks].w,d0
    beq WaitNextTick
    bra CountFrame
    WaitNextBlanking:
    btst #VERTICAL_BLANKING_BIT,[Via::INTERRUPT_FLAGS,a5]
    dbne d0,WaitNextBlanking
    move.b #1 << VERTICAL_BLANKING_BIT,[Via::INTERRUPT_FLAGS,a5]
    CountFrame:
    dbf d3,SmoothFrame

    ; Leaves the buffer silent, with every sample in the middle.
    movea.l a4,a0
    moveq #$80 - $100,d0
    move.w #SOUND_WORDS - 1,d1
    Silence:
    move.b d0,[a0]
    addq.w #2,a0
    dbf d1,Silence
    jmp [a6]
.endproc

;; Goes on from the self-test: fills memory with ones, installs the exceptions' handlers, and notes how much memory
;; there is.
;; In: d0 = the end of memory, a3 = its start, a5 = its end
.proc StartMemory
    movea.l a3,a0
    moveq #-1,d1
    sub.l a3,d0
    lsr.l #2,d0
    Fill:
    move.l d1,[a0]+
    subq.l #1,d0
    bne Fill
    lea [VectorsSet,pc],a6
    bra.w SetErrorVectors

    ; A tester's ROM can take over here too, and return to <StartSystem>.
    VectorsSet:
    movem.l [TestRomAfterMemory],d0/a0
    cmpi.l #TEST_ROM_PRESENT,d0
    bne NoTestRom
    lea [StartSystem,pc],a1
    jmp [a0]
    NoTestRom:
    move.l a5,[MemTop].w
    movea.l a5,a1
    suba.w #SOUND_FROM_TOP - 1,a1
    move.l a1,[SpeedBytes].w
    move.l a1,[SpeedBytesInUse].w
    move.w #$FFFF,[LastDriveSpeed].w
    movea.l a5,a1
    suba.w #SOUND_FROM_TOP,a1
    move.l a1,[SoundBase].w
    suba.w #SCREEN_FROM_TOP,a5
    move.l a5,[BufPtr].w
.endproc

;; Sets up the system: low memory, the interrupts, the trap dispatcher's tables, the system heap, the managers and the
;; drivers. A disk that fails partway starts this over.
.proc StartSystem
    move #INTERRUPTS_OFF,sr

    ; The version's low byte is still $FF, from filling memory.
    move.b #$7F,[ROM85].w
    move.l #RomStart,[ROMBase].w
    suba.l a3,a3

    ; The stack goes in the middle of memory. A6 points there from here on, to the disk's first blocks, with a parameter
    ; block under it.
    move.l [MemTop].w,d0
    lsr.l #1,d0
    movea.l d0,a6
    movea.l d0,a7
    suba.w #STARTUP_BYTES,a7
    clr.l [DSAlertTab].w
    move.l #$00010001,[OneOne].w
    moveq #-1,d0
    move.l d0,[MinusOne].w

    ; -1 for the File Manager of the 64K ROM, until <InitFileSystem>.
    move.w d0,[FSFCBLen].w

    ; On a board with a SCSI controller the ROM repeats every 256K, so that the second address has it and the first has
    ; nothing. On one without, it repeats every 128K, and both read the same.
    clr.w [HardwareFlags].w
    move.l [PastRom],d0
    cmp.l [FurtherPastRom],d0
    beq NoScsi
    move.b #HARDWARE_SCSI,[HardwareFlags].w
    NoScsi:
    clr.l [DiskHook].w
    move.l #ViaBase,[ViaAddress].w
    move.l #IwmBase,[IwmAddress].w

    ; The drivers' three vectors, <JFetch>, <JStash> and <JIODone>.
    lea [DriverVectors,pc],a0
    lea [JFetch].w,a1
    moveq #3 - 1,d1
    bsr.w SetVectors
    st [SysMap].w
    clr.l [TopMapHndl].w
    clr.l [ComparingRead].w
    clr.w [SysEvtMask].w
    clr.l [KeyboardTask].w
    clr.l [StackLow].w
    lea [VBLQueue].w,a1
    jsr [ClearQueue,pc]
    clr.l [Ticks].w
    clr.l [MouseButtonTicks].w
    clr.l [SysFontFam].w
    clr.l [WidthTabHandle].w
    clr.w [Variable0BAC].w
    clr.b [LineBreakStart].w

    ; The mouse's button as it is.
    move.b [ViaBase],d0
    asl.b #4,d0
    move.b d0,[MouseButton].w

    ; The cursor's variables: cleared, then the screen's, the mouse at (15, 15), and the cursor's routines.
    lea [CursorRoutines].w,a0
    lea [NoWindows].w,a1
    ClearCursor:
    clr.w [a0]+
    cmpa.l a1,a0
    blt ClearCursor
    move.l [BufPtr].w,[ScrnBase].w
    move.w #SCREEN_ROW_BYTES,[ScreenRow].w
    move.l #72 << 16 | 72,[ScrVRes].w
    move.l #15 << 16 | 15,d0
    lea [MouseMoved].w,a0
    move.l d0,[a0]+
    move.l d0,[a0]+
    move.l d0,[a0]+
    clr.l [a0]+
    move.w #342,[a0]+
    move.w #512,[a0]

    ; A1 is at <NoWindows>, above <CursorTask> and <CrsrThresh>.
    lea [MoveCursor,pc],a0
    move.l a0,-[a1]
    move.w #6,-[a1]
    lea [CursorVectors,pc],a0
    lea [CursorRoutines].w,a1
    moveq #8 - 1,d1
    bsr.w SetVectors
    moveq #-1,d0
    move.w d0,[CursorMoved].w
    move.l d0,[MouseGrid].w

    ; The interrupts: the VIA's handlers, the 68000's three levels, and the SCC's.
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
    lea [LEVEL_1_VECTOR].w,a2
    lea [ViaInterrupt,pc],a0
    move.l a0,[a2]+
    lea [SccInterrupt,pc],a0
    move.l a0,[a2]+
    lea [ReturnFromInterrupt,pc],a0
    move.l a0,[a2]
    lea [ExtStsDT].w,a2
    lea [MouseMovedDown,pc],a0
    move.l a0,[a2]+
    move.l a0,[a2]+
    lea [MouseMovedAcross,pc],a0
    move.l a0,[a2]+
    move.l a0,[a2]
    lea [Lvl2DT + 4].w,a2
    lea [SccStatusB,pc],a0
    move.l a0,[a2]
    lea [SccStatusA,pc],a0
    move.l a0,[16,a2]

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
    lea [PackedTraps,pc],a0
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
    and.w d2,d1
    beq NextTrap
    cmp.w d2,d1
    bne Offset
    moveq #4 - 1,d3
    NextByte:
    asl.l #8,d1
    move.b [a0]+,d1
    dbf d3,NextByte
    movea.l [ROMBase].w,a2
    bra Store

    ; Which processor this is: a 68020 has the cache's control register, a 68010 notes the exception's vector on the
    ; stack, and a 68000 doesn't. Those two take the instruction for an illegal one.
    TrapsUnpacked:
    lea [ILLEGAL_VECTOR].w,a1
    move.l [a1],d2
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
    move.l d2,[a1]
    move.b d1,[CPUFlag].w
    lea [TrapDispatcher,pc],a0
    beq SetDispatcher
    lea [TrapDispatcher68010,pc],a0
    SetDispatcher:
    move.l a0,[LINE_A_VECTOR].w
    Trap InitUtil

    ; The settings from the clock chip's memory. Each byte has two of them, four bits each: how long a key waits to
    ; repeat and how fast it does, and the time of a double click and the caret's, all in units of four ticks but the
    ; second, in two.
    btst #SETTING_MOUSE_SCALING_BIT,[SPMisc2].w
    sne [MouseScaling].w
    moveq #~3,d1
    moveq #$0F,d0
    move.b [SPKbd].w,d2
    and.b d2,d0
    add.w d0,d0
    swap d0
    move.b d2,d0
    lsr.w #2,d0
    and.w d1,d0
    swap d0
    move.l d0,[KeyThresh].w
    moveq #$0F,d0
    move.b [SPClikCaret].w,d2
    and.b d2,d0
    lsl.w #2,d0
    move.l d0,[CaretTime].w
    move.b d2,d0
    lsr.w #2,d0
    and.w d1,d0
    move.l d0,[DoubleTime].w

    ; The system heap and the managers.
    bsr.w MakeSystemHeap
    clr.w -[a7]
    Trap InitResources
    addq.w #2,a7
    moveq #8 + QUEUE_BYTES,d0
    Trap NewPtr, IN_SYSTEM | CLEAR
    move.l a0,[TimeManager].w
    lea [8,a0],a1
    jsr [ClearQueue,pc]
    bsr.w InitScc
    jsr [InitKeyboard,pc]
    lea [DrvQHdr].w,a1
    jsr [ClearQueue,pc]
    bsr.w OpenDrivers

    ; A tester's ROM's last chance, which can come back to <SetDispatcher>.
    movem.l [TestRomAfterSetup],d0/a0
    cmpi.l #TEST_ROM_PRESENT,d0
    bne Continue
    lea [SetDispatcher,pc],a1
    jmp [a0]
    Continue:
    move #INTERRUPTS_ON,sr

    ; The System file sets its version later. Routines that replace the ROM's go in the system heap.
    clr.w [SystemVersion].w
    move.l [SysZone].w,[RAMBase].w
    move.b #$FE,[AlarmState].w
    lea [FlashAlarm,pc],a0
    move.l a0,[AlarmHook].w
    clr.l [HeapNotify].w
    move.w #$FF7F,[RemovableEvents].w

    ; No packages are loaded: <PackageHandles>.
    moveq #8 - 1,d0
    lea [PackageHandles].w,a0
    NextPackage:
    clr.l [a0]+
    dbf d0,NextPackage
    bra MakeProgramTable

    ;; The low memory that belongs to a program: for each area its address and its bytes, to a pair of zeros. The
    ;; entries at 20 to 27 are for <InitFileSystem> to fill in. Nothing else in the ROM uses it.
    ProgramMemory:
    .dbyt SystemTable, SYSTEM_TRAPS * 4
    .dbyt ToolboxTable, TOOLBOX_TRAPS * 4
    .dbyt $0B80, $0080
    .dbyt $0376, 2
    .dbyt $0384, 2
    .dbyt 0, 0
    .dbyt 0, 4
    .dbyt 0, 0
    MakeProgramTable:
    moveq #PROGRAM_MEMORY_BYTES,d0
    Trap NewPtr, IN_SYSTEM | CLEAR
    movea.l a0,a1
    lea [ProgramMemory,pc],a0
    moveq #PROGRAM_MEMORY_BYTES,d0
    Trap BlockMove
    move.l a1,[ProgramMemoryTable].w

    ; QuickDraw's globals go above the parameter block, and its port under A6's blocks.
    lea [400,a7],a5
    pea [-4,a5]
    Trap InitGraf
    pea [STARTUP_PORT,a6]
    Trap OpenPort
    movea.l [a5],a2
    pea [QuickDrawGlobals::ARROW,a2]
    Trap SetCursor

    ; Draws the desktop: black corners, then gray with round ones.
    pea [QuickDrawGlobals::SCREEN_BOUNDS,a2]
    move.l [a7],-[a7]
    Trap PaintRect
    move.l #16 << 16 | 16,-[a7]
    pea [QuickDrawGlobals::GRAY,a2]
    Trap FillRoundRect

    ; Falls into <FindStartupDisk>.
.endproc

;; Looks at each drive in turn until one has a startup disk, and shows a disk with a blinking question mark meanwhile,
;; or with a cross after ejecting one that isn't a startup disk.
;; In: a6 = where to read a disk's first blocks, a7 = a parameter block
.proc FindStartupDisk
    lea [QuestionMark,pc],a0
    move.l a0,d7
    movem.l d7/a5-a6,-[a7]
    bsr.w DrawStartupIcon
    movem.l [a7]+,d7/a5-a6

    ; From here D7 is what to draw on the disk's icon, or 0, D6 the drive's entry in the queue, D5 how long the cross
    ; stays, and D4 counts the blinks.
    moveq #0,d4
    move.l [DrvQHdr + 2].w,d6

    ; Without a drive, waits here for ever.
    NoDrives:
    beq NoDrives
    btst #SETTING_EXTERNAL_DRIVE_BIT,[SPMisc2].w
    bne.w NextDrive
    TryDrive:
    movea.l a7,a0
    move.w #FROM_START,[IoParam::POSITION_MODE,a0]
    clr.l [IoParam::POSITION,a0]
    move.l a6,[IoParam::BUFFER,a0]
    move.l #STARTUP_BYTES,[IoParam::COUNT,a0]
    tst.l d6
    beq.w NextDrive
    movea.l d6,a1
    move.w [Drive::DRIVER,a1],d3
    move.w d3,[IoParam::REFERENCE,a0]
    move.w d3,[StartupDriver].w
    move.w [Drive::NUMBER,a1],d3
    move.w d3,[IoParam::VOLUME,a0]
    move.w d3,[BootDrive].w
    moveq #0,d1

    ; Holding the mouse's button down at the start ejects the disk. D1 is 0 for that, so that no cross comes.
    tst.b [MouseButton].w
    bpl Eject
    Trap Read
    bne ReadFailed
    cmpi.w #STARTUP_MARK,[a6]
    bne EjectDisk
    Trap HideCursor
    movem.l a5-a6,-[a7]
    lea [HappyMacDrawn,pc],a5
    bra.w DrawHappyMac
    HappyMacDrawn:
    movem.l [a7]+,a5-a6
    bra.w StartFromDisk
    ReadFailed:
    cmpi.w #ERROR_NO_DISK,d0
    beq NextDrive
    cmpi.w #ERROR_NO_DRIVE,d0
    beq DropDrive

    ;; Ejects the disk that couldn't be started from: an entry in the ROM's header too.
    ;; In: a0 = the parameter block, d3 = the drive, d6 = its entry in the queue, d4, d5 and d7 = as above
    EjectDisk:
    moveq #-1,d1
    Eject:
    move.w #CONTROL_EJECT,[IoParam::CONTROL_CODE,a0]
    Trap Control
    tst.w d1
    beq NextDrive
    tst.w d0
    beq ShowCross

    ; A drive that isn't there, or can't eject its disk, isn't looked at again, unless it is the first in the
    ; queue.
    DropDrive:
    move.w [StartupDrives].w,d0
    bclr d3,d0
    move.w d0,[StartupDrives].w

    ; SCSI disks may have come up since: this looks for them before each drive.
    NextDrive:
    jsr [StartScsiDisks,pc]
    movea.l d6,a1
    move.l [a1],d6
    bne CheckDrive
    move.l [DrvQHdr + 2].w,d6
    bra Blink
    CheckDrive:
    movea.l d6,a1
    move.w [Drive::NUMBER,a1],d3
    move.w [StartupDrives].w,d0
    btst d3,d0
    beq NextDrive
    bra.w TryDrive
    ShowCross:
    lea [Cross,pc],a0
    move.l a0,d7
    moveq #8,d5

    ; Every other time the disk's icon is bare.
    Blink:
    movem.l d3-d7/a5-a6,-[a7]
    lsr.w #1,d4
    bcc DrawBlink
    moveq #0,d7
    DrawBlink:
    bsr DrawStartupIcon
    movem.l [a7]+,d3-d7/a5-a6
    moveq #4,d0
    swap d0
    Wait:
    subq.l #1,d0
    bne Wait
    addq.w #1,d4
    subq.w #1,d5
    bne TryAgain
    lea [QuestionMark,pc],a0
    move.l a0,d7
    TryAgain:
    bra.w TryDrive
.endproc

;; Draws the disk's icon in the middle of the screen, and a mark on it.
;; In: d7 = the mark, 15 lines of 16 pixels, or 0 for none
.proc DrawStartupIcon
    Trap HideCursor
    move.l [Ticks].w,d0
    WaitTick:
    cmp.l [Ticks].w,d0
    beq WaitTick
    lea [DiskIcon,pc],a4
    movea.l #TopScreen + ICON_LINE * SCREEN_ROW_BYTES + ICON_COLUMN,a2
    lea [DiskDrawn,pc],a6
    bra.w DrawIcon
    DiskDrawn:
    tst.w d7
    beq Done
    movea.l #TopScreen + (ICON_LINE + 15) * SCREEN_ROW_BYTES + ICON_COLUMN + 1,a2
    movea.l d7,a4
    moveq #15 - 1,d2
    lea [Done,pc],a6
    bra.w DrawFace::DrawLines
    Done:
    Trap ShowCursor
    rts
.endproc

;; What a trap without a routine runs: a system error.
.proc NoRoutine
    moveq #SystemError::NO_ROUTINE,d0
    bra.w SysError
.endproc

;; What <InitScc> writes to the SCC's control registers, a register's number and its value: channel B's eight, then
;; channel A's. Both are set to interrupt for the mouse's lines, which are on their DCD inputs.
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

;; Sets up the SCC for the mouse's interrupts, and notes its addresses.
.proc InitScc
    movea.l #SccWriteBase,a0
    movea.l #SccReadBase,a1
    move.l a0,[SCCWr].w
    move.l a1,[SCCRd].w
    lea [SccSettings,pc],a2
    moveq #SCC_CHANNEL_BYTES,d1
    bsr SetChannel
    addq.l #SCC_CHANNEL_A,a0
    addq.l #SCC_CHANNEL_A,a1
    moveq #SCC_CHANNEL_BYTES,d1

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

;; The disk driver's name, for <OpenDrivers>.
DiskDriverName:
    .byte 5, ".Sony"

;; The sound driver's name, for <OpenDrivers>.
SoundDriverName:
    .byte 6, ".Sound"
    .byte $20

;; Makes the unit table and opens the drivers in the ROM: the disk's, the sound's, and those that the SCSI disks and the
;; resource 'SERD' 0, which installs the serial drivers, bring.
.proc OpenDrivers
    moveq #UNIT_ENTRIES,d0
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
    move.l a1,[IoParam::NAME,a0]
    Trap Open
    adda.w #IO_PARAM_BYTES,a7
    jsr [InitScsi]
    nop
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

;; What <MakeSystemHeap> copies to <Lo3Bytes>, <MinStack>, <DefltStack> and the word after, and then the system heap's
;; zone as <InitZone at Traps::InitZone> takes it: its start, its end, its master pointers at a time and its grow
;; routine.
HeapSettings:
    Long $00FFFFFF
    Long 1024
    Long 8192
    .dbyt 0

    Long SYSTEM_HEAP
    Long $4E00
    .dbyt 32
    Long 0

;; Makes the system heap, small until a startup disk says how large it should be.
.proc MakeSystemHeap
    lea [HeapSettings,pc],a0
    lea [Lo3Bytes].w,a1
    moveq #7 - 1,d0
    Next:
    move.w [a0]+,[a1]+
    dbf d0,Next
    Trap InitZone
    move.l [TheZone].w,[SysZone].w
    rts

    ;; The same again, which nothing in the ROM reaches.
    Unused:
    Trap InitZone
    move.l [TheZone].w,[SysZone].w
    rts
.endproc

;; Starts the system from a disk's startup information.
;; In: a6 = the disk's first two blocks (<Startup>), a7 = a parameter block
.proc StartFromDisk
    cmpi.b #STARTUP_HAS_CODE,[Startup::VERSION,a6]
    bne UseInformation
    jsr [Startup::CODE,a6]

    ; The system heap's size. A disk from before version $15 has none for more than 128K of memory.
    UseInformation:
    cmpi.w #$14,[Startup::VERSION,a6]
    bhi HaveHeapSize
    move.l #$B700,[Startup::LARGE_HEAP,a6]
    HaveHeapSize:
    move.l [Startup::SMALL_HEAP,a6],d0
    cmpi.w #2,[MemTop].w
    ble SetHeapEnd
    move.l [Startup::LARGE_HEAP,a6],d0
    SetHeapEnd:
    movea.l [SysZone].w,a0
    adda.l d0,a0
    Trap SetAppBase
    move.l [SysZone].w,[TheZone].w
    move.w [Startup::EVENTS,a6],d0
    Trap InitEventQueue
    move.w [Startup::OPEN_FILES,a6],d0
    Trap InitFileSystem

    ; Mounts the disk, and makes its System's directory the one that files are looked for in. A4 keeps the first
    ; program's.
    movea.l a7,a0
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
    lea [STARTUP_PORT + PORT_BITS,a6],a2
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
    bmi.w DiskFailed
    subq.w #4,a7
    move.l #'D' << 24 | 'S' << 16 | 'A' << 8 | 'T',-[a7]
    clr.w -[a7]
    Trap GetResource
    move.l [a7]+,d5
    beq.w NoAlerts

    ; The system error alerts, which the greeting is one of.
    movea.l d5,a0
    move.l [a0],[DSAlertTab].w
    Greet:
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
    bne.w NoDebugger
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
    bne.w PatchesRun
    jsr [a1]
    PatchesRun:
    move.l [SysZone].w,[RAMBase].w
    moveq #12,d0
    Trap NewHandle, IN_SYSTEM | CLEAR
    move.l a0,[AppParmHandle].w
    Trap InitApplZone
    Trap RDrvrInstall
    move.l d5,-[a7]
    Trap ReleaseResource

    ; Runs the resources of type 'INIT', numbers 0 to 35. One may change A5 and A6.
    moveq #0,d6
    NextInit:
    movem.l a5-a6,[StartupRegisters].w
    subq.w #4,a7
    move.l #'I' << 24 | 'N' << 16 | 'I' << 8 | 'T',-[a7]
    move.w d6,-[a7]
    Trap GetResource
    move.l [a7],d7
    beq.w NoInit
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

    ; Makes room in the system heap: $20000 is more than it has, so that all goes that can.
    moveq #2,d0
    swap d0
    Trap PurgeMem, IN_SYSTEM
    pea [STARTUP_PORT,a6]
    Trap ClosePort

    ; Turns the disk driver's track cache on, to be made when there is room. A0 and A7 are the same here.
    lea [STARTUP_PARAMETERS,a6],a0
    move.w #DISK_DRIVER,[IoParam::REFERENCE,a7]
    move.w #CONTROL_TRACK_CACHE,[IoParam::CONTROL_CODE,a0]
    move.w #$FF01,[IoParam::CONTROL_PARAMETERS,a0]
    Trap Control

    ; The names of the scrap's file and the Finder.
    lea [ScrapNameText].w,a1
    move.l a1,[ScrapName].w
    lea [Startup::SCRAP_NAME,a6],a0
    moveq #STARTUP_NAME_BYTES,d0
    Trap BlockMove
    lea [Startup::FINDER_NAME,a6],a0
    lea [FinderName].w,a1
    moveq #STARTUP_NAME_BYTES,d0
    Trap BlockMove
    clr.w [CurApRefNum].w

    ; Starts the first program, or the Finder when it isn't there.
    move.l a4,d0
    bsr.w SetStartupDirectory
    lea [Startup::PROGRAM_NAME,a6],a3
    bsr FindStartupFile
    beq StartProgram
    lea [Startup::FINDER_NAME,a6],a3
    bsr FindStartupFile
    bne NoFinder
    StartProgram:
    movea.l a7,a0
    clr.l [IoParam::NAME,a0]
    Trap GetVol
    move.w [IoParam::VOLUME,a0],[BootDrive].w

    ; What <Launch at Traps::Launch> takes: the name's address and the screen and sound buffers to use.
    clr.w -[a7]
    clr.l -[a7]
    move.l a3,-[a7]
    movea.l a7,a0
    Trap Launch
    NoFinder:
    moveq #SystemError::NO_FINDER,d0
    Trap SysError
    Trap Debugger
    NoInit:
    addq.w #4,a7
    bra.w InitRun

    ; Ejects the disk, forgets the drive if it can't, and starts over.
    DiskFailed:
    lea [STARTUP_PARAMETERS,a6],a0
    move.w [StartupDriver].w,[IoParam::REFERENCE,a0]
    move.w #CONTROL_EJECT,[IoParam::CONTROL_CODE,a0]
    move.w [BootDrive].w,d3
    move.w d3,[IoParam::VOLUME,a0]
    Trap Control
    beq StartOver
    move.w [StartupDrives].w,d0
    bclr d3,d0
    move.w d0,[StartupDrives].w
    StartOver:
    bra.w StartSystem
    NoAlerts:
    moveq #0,d7
    bra.w Greet

    ;; Shows a line of the greeting.
    ;; In: d0 = which, as a system error, d7 = 0 (a byte) not to
    ShowLine:
    tst.b d7
    beq LineShown
    Trap SysError
    LineShown:
    rts
    NoDebugger:
    addi.l #DEBUGGER_GAP,[BufPtr].w
    bra.w LoadPatches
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

    ; Falls into <LoadStartupFile>.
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
    Trap NewPtr
    move.w d0,d2
    bne Close
    movea.l a0,a1
    bra Read
.endproc

;; Makes a directory the one that files are looked for in, through a working directory. The volume's own, 2, or none, 0,
;; changes nothing.
;; In: d0 = the directory, a6 = the startup information
.proc SetStartupDirectory
    tst.l d0
    beq Done
    lea [STARTUP_PARAMETERS,a6],a0
    cmpi.l #ROOT_DIRECTORY,d0
    beq Done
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

;; Where <InitFileSystem> goes when there is no room.
;; Out: d0 = -1
.proc FileSystemFailed
    moveq #-1,d0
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
    bne FileSystemFailed
    move.w d1,[a0]
    move.l a0,[FCBSPtr].w

    ; The working directories' control blocks, as many as files.
    mulu #WORKING_DIRECTORY_BYTES,d2
    move.l d2,d0
    addq.w #2,d0
    move.w d0,d1
    Trap NewPtr, IN_SYSTEM | CLEAR
    bne FileSystemFailed
    move.w d1,[a0]
    move.l a0,[WorkingDirectories].w

    ; Notes them in <ProgramMemoryTable>.
    movea.l [ProgramMemoryTable].w,a2
    move.w a0,[20,a2]
    move.w d1,[22,a2]

    ; The File Manager's stack, with 16 bytes over it, and the table of the directories it searches.
    move.l #FILE_STACK_BYTES + 16,d0
    Trap NewPtr, IN_SYSTEM | CLEAR
    bne FileSystemFailed
    adda.w #FILE_STACK_BYTES,a0
    move.l a0,[FileStack].w
    moveq #6 + 50,d0
    Trap NewPtr, IN_SYSTEM | CLEAR
    bne FileSystemFailed
    move.w a0,[24,a2]
    addq.l #6,a0
    moveq #50,d0
    move.w d0,[a0]
    move.l a0,[SearchPath].w

    ; The caches, of 512 bytes a buffer: 1, 1 and 4, or 1, 2 and 16 with more than 128K.
    move.w #512,d1
    moveq #1,d0
    jsr [MakeCache,pc]
    bne.w FileSystemFailed
    move.l a1,[BitmapCache].w
    moveq #1,d0
    cmpi.w #2,[MemTop].w
    ble MakeVolumeCache
    moveq #2,d0
    MakeVolumeCache:
    jsr [MakeCache,pc]
    bne.w FileSystemFailed
    move.l a1,[VolumeCache].w
    moveq #4,d0
    cmpi.w #2,[MemTop].w
    ble MakeCatalogCache
    moveq #16,d0
    MakeCatalogCache:
    jsr [MakeCache,pc]
    bne.w FileSystemFailed
    move.l a1,[CatalogCache].w
    lea [AskForDisk,pc],a0
    move.l a0,[DiskSwitchHook].w
    Done:
    moveq #0,d0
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
    clr.w [RepeatingKey].w
    rts
.endproc
