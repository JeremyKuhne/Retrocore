; retrocore: style=strict
;; Macintosh 64K ROM: reset and startup ($400000-$400677)
;;
;; The ROM's header, what it does at reset, and the startup to the first program. Reset finds the ROM at address 0 too,
;; from where the 68000 takes its stack pointer and program counter, <RomHeader>'s first two longs, and memory at
;; <OverlayMemory>. <Reset> tests the hardware with no memory to rely on, so its routines take where to return to in A6
;; or A5, and the start of memory in A3. <StartSystem> then sets up low memory, the trap dispatcher and the managers,
;; and <FindStartupDisk> looks for a disk, whose first two blocks have the program that goes on from there: the ROM only
;; runs it.
;;
;; *Inside Macintosh* describes the startup (INSIDEMAC3, chapter 2) and the system startup information, a disk's first
;; two blocks (INSIDEMAC2, <Startup>).

; The clock chip's commands and settings.

;; Of <SPMisc2>, whether to look for a startup disk in the external drive first.
SETTING_EXTERNAL_DRIVE_BIT = 4

; The self-test's hardware, screen and sound.

;; How long the startup bell sounds, in frames, less 1.
STARTUP_BELL_FRAMES = 40

;; The samples at the bell's start that each frame smooths.
SMOOTHED_SAMPLES = 74

;; How many samples repeat to fill the rest of the bell's buffer.
REPEATED_SAMPLES = 37

;; The status register with interrupts held off, in supervisor mode.
INTERRUPTS_OFF = $2700

;; The status register with every interrupt let through, in supervisor mode.
INTERRUPTS_ON = $2000

;; How many digits the sad Macintosh has.
CODE_DIGITS = 6

;; The line of the screen that the sad Macintosh's digits start on.
CODE_LINE = 179

;; The byte of its line that the sad Macintosh's digits start at.
CODE_COLUMN = 29

;; The line of the screen that <ShowFailure> counts on.
COUNTER_LINE = 187

; The 68000's vectors.

;; The vector of an instruction that starts with $A: a trap word.
LINE_A_VECTOR = $28

;; The vector of a level 1 interrupt. Levels 2 and 3 follow.
LEVEL_1_VECTOR = $64

; The traps' tables and the other memory that the startup makes.

;; Writes a setting in <SccSettings>.
;; Parameters:
;;   register = the register's number
;;   value = what to write to it
.macro SccWrite register, value
    .byte register, value
.endmacro

;; The bytes that <InitScc> writes to each of the SCC's channels.
SCC_CHANNEL_BYTES = 16

; Drawing.

;; The line of the screen that the startup's icons start on.
ICON_LINE = 145

;; The byte of its line that the startup's icons start at.
ICON_COLUMN = 30

; Memory and settings at the startup.

;; Of <SPMisc2>, whether the mouse's fast movements are doubled.
SETTING_MOUSE_SCALING_BIT = 3

;; Where memory is while the ROM is at address 0.
OverlayMemory = $600000

;; Port A during the self-test: the main screen and sound buffers, the drives' SEL line high, a volume of 3, and the ROM
;; at address 0.
PORT_A_TEST = $7B

;; Port A after it: as before, but memory at address 0, and a volume of 0.
PORT_A_START = $68

;; The trap dispatcher's table: for each of the 512 traps' numbers a word that says where its routine is
;; (<DecodeTrapAddress>).
TrapTable = $0400

;; How many routines <TrapTable> has.
TRAPS = 512

;; The drivers that the unit table has room for.
UNIT_ENTRIES = 32

;; The unit of the first driver in <RomDrivers>. Its reference number is -4, the units' next -5 and so on.
FIRST_ROM_UNIT = 3

;; The unit of the first of those that <OpenDrivers> doesn't open: the serial drivers.
SERIAL_UNIT = 5

;; How many drivers <RomDrivers> has.
ROM_DRIVERS = 6

;; Has a call to a driver's Status routine give its <DeviceEntry>.
STATUS_DEVICE = 1

;; The end of 512K of memory.
StartupMemoryEnd = $080000

;; The end of 128K of memory, which is also that of 512K when there is no more: the 128K's memory repeats.
SmallMemoryEnd = $020000

;; The stack before the first program has one.
StartupStack = $FC00

;; The startup's drawing port.
StartupPort = $FE00

;; Where a disk's first two blocks are read to.
StartupBlocks = $010000

;; The ROM's header: its checksum, which the 68000 takes as its stack pointer, the program counter at reset, the ROM's
;; version, and entries that code outside the ROM can use.
RomHeader:
    ; The sum of the words after this long, which <TestRom> checks.
    .if MODEL = 128
    Long $28BA61CE
    .else
    Long $28BA4E50
    .endif
    Long RomStart + Reset - RomHeader

    ; The version: ROM type 0, version $69.
    .dbyt $0069

    ; Entries: the startup without a tester's ROM, <FindStartupDisk>'s for a disk that failed, <ReadPhase> and the
    ; self-test that runs over and over.
    bra.w Reset::Start
    bra.w FindStartupDisk::Eject
    bra.w Reset::ReadPhase

;; Runs the self-test over and over, for a tester's ROM: as many times as A7 says, and then goes on into <Reset>. A
;; failure goes to <ShowFailure>.
;; In: d0 = a byte to store at (A0) first, a0 = where, a7 = how many times, a3 = the start of memory, a4 = the
;;   number that the tests count on from, which goes up with each run
.proc RepeatSelfTest
    move.b d0,[a0]
    Again:
    lea [Tested,pc],a6
    bra.w TestMemory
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
    cmpi.w #$AA55,d0
    bne Start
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

    ; The bit that most of the reads have is the phase. A byte is written to the SCC first, and an access by a
    ; word to it moves the phase by one of the 68000's clocks.
    InPhase:
    moveq #1,d7
    lea [SccReadBase],a6
    move.b d7,[a6]
    and.w d7,d0
    and.w d7,d1
    and.w d7,d2
    add.w d2,d0
    add.w d1,d0
    subq.w #1,d0
    ble InStep
    tst.w [a6]

    ; Until <StartSystem> turns the overlay off, memory starts at A3.
    InStep:
    movea.l #OverlayMemory,a3
    movea.l #OverlayMemory + TopScreen,a2
    lea [ScreenCleared,pc],a6
    bra.w ClearScreen
    ScreenCleared:
    movea.l #ViaBase,a5
    move.b #PORT_A_TEST,[Via::BUFFER_A,a5]
    move.b #PortA::OUTPUTS,[Via::DIRECTION_A,a5]
    move.b #~(1 << PortB::SOUND_OFF_BIT) & PortB::OUTPUTS,[a5]
    move.b #PortB::OUTPUTS,[Via::DIRECTION_B,a5]
    move.b #$80 | 1 << VERTICAL_BLANKING_BIT,[Via::INTERRUPT_ENABLE,a5]
    clr.b [Via::PERIPHERAL_CONTROL,a5]
    moveq #STARTUP_BELL_FRAMES,d3
    lea [BellSounded,pc],a6
    bra.w SoundBell

    ; Sets the IWM's mode, which it takes only while no drive is on, until its status shows it.
    BellSounded:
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

    ; The tests of the ROM, with A4 at 1, and of memory, which count on from there.
    suba.l a4,a4
    addq.w #1,a4
    lea [RomTested,pc],a6
    bra.w TestRom
    RomTested:
    bne ShowFailure
    lea [MemoryTested,pc],a6
    bra.w TestMemory
    MemoryTested:
    beq.w StartMemory
.endproc

;; Shows the sad Macintosh with six hexadecimal digits: the test that failed, and what it found. Then counts for ever,
;; in two bytes of the screen under them, to show that the 68000 runs.
;; In: a4 = the test, 1 for <TestRom>, or as <TestMemory> has it, or <SAD_MAC_ERROR>, d1 = the bits that were wrong, the
;;   error's number, or for <TestRom> the ROM's last word, a word, a3 = the start of memory
.proc ShowFailure
    movem.l d0-d7/a0-a7,[OverlayMemory + ErrorRegisters]
    tst.b [IwmBase + Iwm::MOTOR_OFF]
    lea [TopScreen],a2
    adda.l a3,a2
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
    adda.l a3,a2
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
    adda.w #(COUNTER_LINE - CODE_LINE) * SCREEN_ROW_BYTES - CODE_DIGITS + 2,a2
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

;; The handlers of the 68000's exceptions 2 to 11 (<StartMemory>), a call each. <KeepRegisters> finds the error's number
;; by which call it came from.
Exceptions:
    bsr KeepRegisters ; 1, <SystemError::BUS_ERROR>
    bsr KeepRegisters ; 2, an address error
    bsr KeepRegisters ; 3, an illegal instruction
    bsr KeepRegisters ; 4, a division by 0
    bsr KeepRegisters ; 5, CHK's range
    bsr KeepRegisters ; 6, TRAPV's overflow
    bsr KeepRegisters ; 7, a privileged instruction
    bsr KeepRegisters ; 8, the trace
    bsr KeepRegisters ; 9, a trap word, until the dispatcher is there
    bsr KeepRegisters ; 10, an instruction that starts with $F

;; The handler of the exceptions without one of their own.
OtherException:
    bsr KeepRegisters ; 11

;; The handler of the interrupts that the ROM doesn't expect, such as the programmer's switch's. The status register
;; goes off the stack, so that the error's end returns to the program.
UnexpectedInterrupt:
    addq.w #2,a7
    bsr KeepRegisters ; 13, <SystemError::UNEXPECTED_INTERRUPT>

;; Makes the screen black.
;; In: a2 = the screen, a6 = where to return to
;; Keeps: d0, d1, d4-d7, a0, a1, a3-a7
.proc ClearScreen
    moveq #-1,d3
    move.w #(SCREEN_BYTES + 2 * SCREEN_ROW_BYTES) / 4 - 1,d2 ; two lines more than the screen has
    Next:
    move.l d3,[a2]+
    dbf d2,Next
    jmp [a6]
.endproc

;; Shows an exception as a system error.
;; In: (a7) = the address after the call, 4(a7) = what the 68000 pushed
.proc KeepRegisters
    movem.l d0-d7/a0-a7,[ErrorRegisters]
    tst.b [IwmBase + Iwm::MOTOR_OFF]
    lea [Exceptions,pc],a0
    move.l [a7]+,d0
    sub.l a0,d0
    lsr.w #1,d0
    bra.w SysError::RegistersKept
.endproc

;; Sounds the startup bell, which <SysBeep> uses too: a square wave that each frame smooths, so that
;; it softens as it fades.
;; In: d3 = how many frames, less 1, a3 = the start of memory, a6 = where to return to
;; Keeps: d4-d7, a2, a3, a6, a7
.proc SoundBell
    movea.l #ViaBase,a5
    bclr #PortB::SOUND_OFF_BIT,[a5]
    lea [TopSound],a0
    adda.l a3,a0
    movea.l a0,a4

    ; Fills the buffer with the wave: five times four levels of 19 samples, which is ten samples more than it has.
    moveq #5 - 1,d0
    NextWave:
    move.l #$FA40C006,d1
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

    ; Waits for the next frame by the VIA's flag, but not for ever.
    move.w #$157C,d0
    WaitNextBlanking:
    btst #VERTICAL_BLANKING_BIT,[Via::INTERRUPT_FLAGS,a5]
    dbne d0,WaitNextBlanking
    move.b #1 << VERTICAL_BLANKING_BIT,[Via::INTERRUPT_FLAGS,a5]
    dbf d3,SmoothFrame
    bset #PortB::SOUND_OFF_BIT,[a5]
    jmp [a6]
.endproc

;; Goes on from the self-test: fills memory with ones and installs the exceptions' handlers.
;; In: a3 = the start of memory
.proc StartMemory
    movea.l a3,a0
    moveq #-1,d1

    ; 512K. The 128K's memory repeats in them.
    moveq #2,d0
    swap d0
    Fill:
    move.l d1,[a0]+
    subq.l #1,d0
    bne Fill

    ; From the bus error's vector on, address 8.
    movea.l a3,a0
    addq.l #8,a0
    lea [Exceptions,pc],a1
    moveq #OWN_EXCEPTIONS - 1,d0
    NextOwn:
    move.l a1,[a0]+
    addq.l #2,a1
    dbf d0,NextOwn
    moveq #SHARED_EXCEPTIONS - 1,d0
    NextShared:
    move.l a1,[a0]+
    dbf d0,NextShared
    lea [UnexpectedInterrupt,pc],a2
    moveq #INTERRUPT_LEVELS - 1,d0
    NextLevel:
    move.l a2,[a0]+
    dbf d0,NextLevel
    moveq #TRAP_EXCEPTIONS - 1,d0
    NextTrap:
    move.l a1,[a0]+
    dbf d0,NextTrap

    ; Falls into <StartSystem>.
.endproc

;; Sets up the system: low memory, the interrupts, the trap dispatcher's table, the system heap, the managers and the
;; drivers.
.proc StartSystem
    ; Turns the overlay off: from here memory starts at address 0.
    move.b #PORT_A_START,[ViaBase + Via::BUFFER_A]
    movea.l #StartupStack,a7
    suba.l a3,a3
    clr.l [DSAlertTab].w
    move.l #$00010001,[OneOne].w
    moveq #-1,d0
    move.l d0,[MinusOne].w
    move.l #RomStart,[ROMBase].w
    clr.l [DiskHook].w
    move.l #TopSound + 1,[SpeedBytes].w

    ; How much memory there is. All of it is ones, so that the last long of the first 128K is 0 now only if it is the
    ; same as the last one of 512K.
    lea [StartupMemoryEnd - 4],a0
    lea [SmallMemoryEnd - 4],a1
    clr.l [a0]+
    tst.l [a1]+
    bne SizeFound
    movea.l a1,a0
    SizeFound:
    move.l a0,[MemTop].w
    suba.w #SOUND_FROM_TOP,a0
    move.l a0,[SoundBase].w
    suba.w #SCREEN_FROM_TOP - SOUND_FROM_TOP,a0
    move.l a0,[BufPtr].w
    clr.l [StackLow].w
    move.l #ViaBase,[ViaAddress].w
    move.l #IwmBase,[IwmAddress].w

    ; The drivers' three vectors, <JFetch>, <JStash> and <JIODone>.
    lea [DriverVectors,pc],a0
    lea [JFetch].w,a1
    moveq #3 - 1,d1
    bsr.w SetVectors
    clr.l [ComparingRead].w
    clr.w [SysEvtMask].w
    clr.l [KeyboardTask].w
    lea [VBLQueue].w,a1
    jsr [ClearQueue,pc]
    clr.l [Ticks].w
    clr.l [MouseButtonTicks].w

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
    move.l #15 << 16 | 15,d0
    lea [MouseMoved].w,a0
    move.l d0,[a0]+
    move.l d0,[a0]+
    move.l d0,[a0]+

    ; <CursorLimits>, the rectangle that the mouse stays in.
    move.l #1 << 16 | 2,[a0]+
    move.l #340 << 16 | 510,[a0]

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
    move.l a1,[a2]+
    lea [MouseMovedDown,pc],a0
    move.l a0,[a2]+
    move.l a1,[a2]+
    lea [MouseMovedAcross,pc],a0
    move.l a0,[a2]
    lea [Lvl2DT + 4].w,a2
    lea [ExternalStatusB,pc],a0
    move.l a0,[a2]
    lea [ExternalStatusA,pc],a0
    move.l a0,[16,a2]
    jsr [InitUtilRoutine,pc]

    ; The settings, as <InitUtil>'s part has just read them from the clock chip.
    btst #SETTING_MOUSE_SCALING_BIT,[SPMisc2].w
    sne [MouseScaling].w

    ; Every trap goes to <NoRoutine> until it has a routine. The table has how many words a routine is from the ROM's
    ; start.
    lea [TrapTable].w,a1
    lea [NoRoutine,pc],a0
    suba.l [ROMBase].w,a0
    move.l a0,d0
    lsr.w #1,d0
    movea.l a1,a0
    move.w #TRAPS - 1,d1
    NextTrapEntry:
    move.w d0,[a0]+
    dbf d1,NextTrapEntry

    ; Unpacks the routines' places. Each entry of <PackedTraps> is a word, or how many words the routine is after the
    ; last one: a byte from 1 to 127 with bit 7 set. $80 is for a trap without a routine, and a word of 0 ends the
    ; table.
    lea [PackedTraps,pc],a0
    moveq #0,d2
    NextRoutine:
    move.b [a0]+,d0
    bmi Offset
    asl.w #8,d0
    move.b [a0]+,d0
    Store:
    move.w d0,d2
    beq TrapsUnpacked
    move.w d0,[a1]
    NextTrapNumber:
    addq.w #2,a1
    bra NextRoutine
    Offset:
    andi.w #$007F,d0
    beq NextTrapNumber
    add.w d2,d0
    bra Store
    TrapsUnpacked:
    lea [TrapDispatcher,pc],a0
    move.l a0,[LINE_A_VECTOR].w
    jsr [MakeSystemHeap,pc]
    bsr.w InitScc
    jsr [InitKeyboard,pc]
    bsr.w OpenDrivers
    move #INTERRUPTS_ON,sr

    ; QuickDraw's globals go above the stack pointer, and the first port under the disk's blocks.
    lea [400,a7],a5
    pea [-4,a5]
    Trap InitGraf
    pea [StartupPort]
    Trap OpenPort
    movea.l [a5],a2
    pea [QuickDrawGlobals::ARROW,a2]
    Trap SetCursor

    ; Draws the desktop: black corners, then gray with round ones.
    pea [QuickDrawGlobals::SCREEN + BitMap::BOUNDS,a2]
    move.l [a7],-[a7]
    Trap PaintRect
    move.l #16 << 16 | 16,-[a7]
    pea [QuickDrawGlobals::GRAY,a2]
    Trap FillRoundRect
    Trap HideCursor
    suba.l a3,a3
    lea [FindStartupDisk,pc],a5
    bra.w DrawHappyMac
.endproc

;; Looks at each drive in turn until one has a startup disk, and shows a disk with a blinking question mark meanwhile,
;; or with a cross after ejecting one that isn't a startup disk. The happy Macintosh is on the screen when it starts.
;; In: a3 = 0, the start of memory, a7 = a parameter block
.proc FindStartupDisk
    Trap ShowCursor

    ; From here D7 is what to draw on the disk's icon, or 0, D6 the drive's number, D3 what changes it to the other one,
    ; D5 how long the cross stays, and D4 counts the blinks.
    lea [QuestionMark,pc],a0
    move.l a0,d7
    moveq #1,d6
    btst #SETTING_EXTERNAL_DRIVE_BIT,[SPMisc2].w
    beq DriveChosen
    addq.w #1,d6
    DriveChosen:
    moveq #3,d3
    moveq #0,d4

    ; Holding the mouse's button down at the start ejects the disk.
    tst.b [MouseButton].w
    bpl Eject
    TryDrive:
    movea.l a7,a0
    move.w #DISK_DRIVER,[IoParam::REFERENCE,a0]
    move.w #FROM_START,[IoParam::POSITION_MODE,a0]
    clr.l [IoParam::POSITION,a0]
    movea.l #StartupBlocks,a1
    move.l a1,[IoParam::BUFFER,a0]
    move.l #STARTUP_BYTES,[IoParam::COUNT,a0]
    move.w d6,[IoParam::VOLUME,a0]
    move.w d6,[BootDrive].w
    Trap Read
    beq.w CheckBlocks
    cmpi.w #ERROR_NO_DISK,d0
    beq Blink
    cmpi.w #ERROR_NO_DRIVE,d0
    bne Eject

    ; Without a second drive, goes back to the first and stays with it.
    eor.w d3,d6
    moveq #0,d3
    bra Blink
    Eject:
    movea.l a7,a0
    move.w #DISK_DRIVER,[IoParam::REFERENCE,a0]
    move.w #CONTROL_EJECT,[IoParam::CONTROL_CODE,a0]
    move.w d6,[IoParam::VOLUME,a0]
    Trap Control
    ; Ejected, or not: a cross, for eight blinks.
    lea [Cross,pc],a0
    move.l a0,d7
    moveq #8,d5
    Blink:
    ; Every other time the disk's icon is bare.
    movem.l d3-d7,-[a7]
    lsr.w #1,d4
    bcc DrawBlink
    moveq #0,d7
    DrawBlink:
    bsr DrawStartupIcon
    movem.l [a7]+,d3-d7
    moveq #4,d0
    swap d0
    Wait:
    subq.l #1,d0
    bne Wait
    addq.w #1,d4
    subq.w #1,d5
    bne NextDrive
    lea [QuestionMark,pc],a0
    move.l a0,d7
    NextDrive:
    eor.w d3,d6
    bra.w TryDrive
    CheckBlocks:
    cmpi.w #STARTUP_MARK,[a1]+
    bne Eject
    move.l a1,-[a7]
    Trap HideCursor
    lea [RunBlocks,pc],a5
    bra.w DrawHappyMac
    RunBlocks:
    ; Goes to the address that is on the stack, after the mark: the disk's own program.
    rts
.endproc

;; Draws the disk's icon in the middle of the screen, and a mark on it.
;; In: d7 = the mark, 15 lines of 16 pixels, or 0 for none, a3 = 0, the start of memory
.proc DrawStartupIcon
    Trap HideCursor
    move.l [Ticks].w,d0
    WaitTick:
    cmp.l [Ticks].w,d0
    beq WaitTick
    lea [DiskIcon,pc],a4
    movea.l #TopScreen + ICON_LINE * SCREEN_ROW_BYTES + ICON_COLUMN,a2
    lea [DiskDrawn,pc],a6
    bra.w DrawIconAt
    DiskDrawn:
    tst.w d7
    beq Done
    movea.l #TopScreen + (ICON_LINE + 15) * SCREEN_ROW_BYTES + ICON_COLUMN + 1,a2
    movea.l d7,a4
    adda.l a3,a2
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

;; The ROM's drivers from unit 3 on. <OpenDrivers> takes each one's place from its jump's second word.
RomDrivers:
    jmp [SoundDriver,pc]
    jmp [SonyDriver,pc]
    jmp [ModemInput,pc]
    jmp [ModemOutput,pc]
    jmp [PrinterInput,pc]
    jmp [PrinterOutput,pc]

;; Makes the unit table, installs the ROM's drivers in it, and opens the sound's and the disk's.
.proc OpenDrivers
    moveq #UNIT_ENTRIES,d0
    move.w d0,[UnitCount].w
    asl.l #2,d0
    Trap NewPtr, IN_SYSTEM | CLEAR
    move.l a0,[UTableBase].w
    lea [RomDrivers,pc],a2
    moveq #ROM_DRIVERS - 1,d1
    moveq #FIRST_ROM_UNIT,d7

    ; The jump's address counts from its second word.
    NextDriver:
    addq.w #2,a2
    movea.l a2,a1
    moveq #0,d0
    move.w [a2]+,d0
    adda.l d0,a1
    move.w d7,d0
    not.w d0
    suba.w #IO_PARAM_BYTES,a7
    move.w d0,[IoParam::REFERENCE,a7]
    Trap DrvrInstall

    ; Asks for the driver's entry to give it the driver.
    move.w #STATUS_DEVICE,[IoParam::CONTROL_CODE,a7]
    movea.l a7,a0
    Trap Status
    movea.l [IoParam::CONTROL_PARAMETERS,a0],a3
    movea.l [a3],a3
    move.l a1,[a3]+
    clr.w [a3]
    move.b [a1],[a3]
    cmpi.w #SERIAL_UNIT,d7
    bcc Opened
    lea [DriverHeader::NAME,a1],a1
    move.l a1,[IoParam::NAME,a7]
    clr.b [IoParam::PERMISSION,a7]
    movea.l a7,a0
    Trap Open
    Opened:
    adda.w #IO_PARAM_BYTES,a7
    addq.w #1,d7
    dbf d1,NextDriver
.endproc
