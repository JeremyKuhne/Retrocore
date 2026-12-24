; retrocore: style=strict
;; Macintosh SE ROM: the self-test and the testers' monitor ($4019E8-$4029EB)
;;
;; What the reset starts, <TestHardware>, and the memory test that the startup calls again later. None of this can rely
;; on memory, so the routines take where to return to in A6, or in A5 where they call others. When a tester connects two
;; lines of the VIA, or in the Macintosh Classic holds one low, the self-test ends in <TestMonitor>, which a program can
;; call too, through <RunSelfTest>.

; What D7 has during the self-test: a number in its low word, and flags in its high one.

;; Adding an exception's number to this gives the self-test's number for it.
EXCEPTION = $FF00

;; The self-test's numbers, in D7's low word when it fails.
.enum SelfTest
    ;; The ROM's sum. D6's low word is then $FFFF.
    ROM = 1

    ;; The first 1 KB of memory. D6 has the data lines that failed, a bit for each, here and in the next two.
    LOW_MEMORY = 2

    ;; Memory in the first row of chips.
    FIRST_ROW = 3

    ;; Memory in the second row of chips.
    SECOND_ROW = 4

    ;; The address lines. D6 is the difference that showed the failure.
    ADDRESS_LINES = 5

    ;; Reaching for the VIA.
    PORTS = 6

    ;; The data lines, a bit for each in D6.
    DATA_LINES = 14
.endenum

;; The flags' bits.
.enum MonitorFlag
    ;; The monitor announces itself.
    ANNOUNCE_BIT = 16

    ;; The modem port is set up.
    SERIAL_BIT = 17

    ;; Nothing sets this one: another port, for which there is no code.
    OTHER_PORT_BIT = 18

    ;; A star came, so that the next character is a command.
    STAR_BIT = 19

    ;; Numbers go as hexadecimal digits, and not as bytes.
    DIGITS_BIT = 20

    ;; The monitor repeats the numbers that it is sent.
    REPEAT_NUMBERS_BIT = 21

    ;; The announcements wait for the timer.
    TIMER_BIT = 22

    ;; A number that is sent ends with a new line.
    NEW_LINE_BIT = 23

    ;; There was an exception.
    EXCEPTION_BIT = 24

    ;; The exception was the tester's, an interrupt of level 7.
    TESTER_BIT = 25

    ;; A tester is connected.
    CONNECTED_BIT = 26

    ;; A bus error is expected. Nothing sets this.
    EXPECTED_BIT = 27

    ;; A failure ends a test's rounds.
    STOP_BIT = 28

    ;; A test that failed is repeated without an end.
    REPEAT_BIT = 29

    ;; The result is kept in the clock chip's memory.
    KEEP_BIT = 30

    ;; The computer starts again after the tests.
    RESTART_BIT = 31
.endenum

;; What <RunSelfTest> does.
.enum TestCall
    ;; Runs the block's test.
    ONE_FROM_BLOCK = 0

    ;; Nothing.
    NONE = 1

    ;; Turns interrupts off. It is to give the status register that there was, too, but D0 gets its old value back.
    HOLD_INTERRUPTS = 2

    ;; Goes to <TestMonitor>.
    MONITOR = 3

    ;; Runs the test in the registers.
    ONE_FROM_REGISTERS = 4

    ;; Runs the tests of the block's mask.
    SOME_FROM_BLOCK = 5

    ;; Runs the tests of the mask in the registers.
    SOME_FROM_REGISTERS = 6
.endenum

; The hardware that the self-test uses.

;; The lines of port A that the Macintosh SE has of its own.
.enum SePortA
    ;; Has the modem port take its clock from the modem.
    ;; Also: vSync (GMFH)
    SYNC_MODEM_BIT = 3

    ;; 0 selects the upper drive inside, and 1 the lower one.
    ;; Also: vDriveSel (GMFH)
    DRIVE_SELECT_BIT = 4
.endenum

;; The line of port A that the self-test drives, to find a tester's connector. In a Macintosh Classic it only reads it.
JUMPER_OUT_BIT = 0

.if CLASSIC_ROM
;; The lines of port B that are outputs for <TestForHours>: the clock chip's three, and line 6, which holds the SCSI
;; chip's interrupts back.
BURN_IN_DIRECTIONS = 1 << 6 | 1 << PortB::CLOCK_ENABLE_BIT | 1 << PortB::CLOCK_SHIFT_BIT | 1 << PortB::CLOCK_DATA_BIT
.endif

;; The line of port A that a tester's connector joins to <JUMPER_OUT_BIT>. The Macintosh Classic's ROM doesn't look at
;; it.
JUMPER_IN_BIT = 1

;; The stack for exceptions during the self-test, before the memory's end is known.
TEST_STACK = $2000

;; How many of the 68000's vectors <TestVectors> has.
TEST_VECTORS = 64

;; What D6 shows at the monitor's start when no test has failed.
NO_RESULT = $87654321

;; How often <CountTestTimer>'s timer runs down between two announcements: about once a second.
ANNOUNCE_COUNT = 12

;; Where the clock chip's extended memory has the self-test's result: twelve bytes from here on.
TEST_RESULT_SETTING = $F0

;; How many tests <TestRoutines> has.
TESTS = 8

;; The 68000's vectors from the self-test's end on, until <SetErrorVectors>: the stack, the reset, and the exceptions.
;; Until then, an exception goes by what is at address 0.
TestVectors:
    Long TEST_STACK
    Long TestHardware
    Long BusError
    Long AddressError
    Long AddressError::IllegalInstruction
    Long AddressError::ZeroDivide
    Long AddressError::CheckFailed
    Long AddressError::OverflowTrapped
    Long AddressError::PrivilegeViolated
    Long AddressError::Traced
    Long AddressError::LineA
    Long AddressError::LineF
    Long AddressError::Unassigned
    Long AddressError::CoprocessorViolated
    Long AddressError::BadFrame
    Long AddressError::UnexpectedVector
    .repeat 8
    Long AddressError::Unassigned
    .endrepeat
    Long AddressError::UnexpectedVector
    Long AddressError::Level1
    Long AddressError::Level2
    Long AddressError::Level3
    Long AddressError::Level4
    Long AddressError::Level5
    Long AddressError::Level6
    Long AddressError::Level7
    .repeat 16
    Long AddressError::TrapInstruction
    .endrepeat
    Long AddressError::FloatingUnordered
    Long AddressError::FloatingInexact
    Long AddressError::FloatingZeroDivide
    Long AddressError::FloatingUnderflow
    Long AddressError::FloatingOperandError
    Long AddressError::FloatingOverflow
    Long AddressError::FloatingNotANumber
    Long AddressError::Unassigned
    Long AddressError::MemoryConfiguration
    Long AddressError::MemoryIllegal
    Long AddressError::MemoryAccess
    .repeat 5
    Long AddressError::Unassigned
    .endrepeat

;; The bus error's handler: a test that expects one, as it reaches for what may not be there, would get back through A6
;; with its stack from A5. No test of the ROM's does.
.proc BusError
    btst #MonitorFlag::EXPECTED_BIT,d7
    beq Unexpected
    movea.l a5,a7
    jmp [a6]
    Unexpected:
    move.w #EXCEPTION + 1,d7
    bra.w NoteException
.endproc

;; The handlers of the other exceptions until <SetErrorVectors>. Each has its code for <NoteException>.
.proc AddressError
    move.w #EXCEPTION + 2,d7
    bra.w NoteException
    IllegalInstruction:
    move.w #EXCEPTION + 3,d7
    bra.w NoteException
    ZeroDivide:
    move.w #EXCEPTION + 4,d7
    bra.w NoteException
    CheckFailed:
    move.w #EXCEPTION + 5,d7
    bra.w NoteException
    OverflowTrapped:
    move.w #EXCEPTION + 6,d7
    bra.w NoteException
    PrivilegeViolated:
    move.w #EXCEPTION + 7,d7
    bra.w NoteException
    Traced:
    move.w #EXCEPTION + 8,d7
    bra.w NoteException
    LineA:
    move.w #EXCEPTION + 9,d7
    bra.w NoteException
    LineF:
    move.w #EXCEPTION + 10,d7
    bra.w NoteException
    Unassigned:
    move.w #EXCEPTION + 11,d7
    bra.w NoteException
    CoprocessorViolated:
    move.w #EXCEPTION + 12,d7
    bra NoteException
    BadFrame:
    move.w #EXCEPTION + 13,d7
    bra NoteException
    UnexpectedVector:
    move.w #EXCEPTION + 14,d7
    bra NoteException
    TrapInstruction:
    move.w #EXCEPTION + 15,d7
    bra NoteException
    Level1:
    move.w #EXCEPTION + 16,d7
    bra NoteException
    Level2:
    move.w #EXCEPTION + 17,d7
    bra NoteException
    Level3:
    move.w #EXCEPTION + 18,d7
    bra NoteException
    Level4:
    move.w #EXCEPTION + 19,d7
    bra NoteException
    Level5:
    move.w #EXCEPTION + 20,d7
    bra NoteException
    Level6:
    move.w #EXCEPTION + 21,d7
    bra NoteException
    Level7:
    move.w #EXCEPTION + 22,d7
    bset #MonitorFlag::TESTER_BIT,d7
    bra NoteException
    FloatingUnordered:
    move.w #EXCEPTION + 23,d7
    bra NoteException
    FloatingInexact:
    move.w #EXCEPTION + 24,d7
    bra NoteException
    FloatingZeroDivide:
    move.w #EXCEPTION + 25,d7
    bra NoteException
    FloatingUnderflow:
    move.w #EXCEPTION + 26,d7
    bra NoteException
    FloatingOperandError:
    move.w #EXCEPTION + 27,d7
    bra NoteException
    FloatingOverflow:
    move.w #EXCEPTION + 28,d7
    bra NoteException
    FloatingNotANumber:
    move.w #EXCEPTION + 29,d7
    bra NoteException
    MemoryConfiguration:
    move.w #EXCEPTION + 30,d7
    bra NoteException
    MemoryIllegal:
    move.w #EXCEPTION + 31,d7
    bra NoteException
    MemoryAccess:
    move.w #EXCEPTION + 32,d7
.endproc

;; Notes that there was an exception. Those with a handler of their own have its code, <EXCEPTION> and up, in D7. The
;; tester's interrupt, of level 7, stops the self-test. Any other is to go on, with <MonitorFlag::EXCEPTION_BIT> set.
;; But for a bus or address error the 68000 puts more on the stack than RTE takes off, so that it goes to the address
;; that was reached for, by a mistake.
.proc NoteException
    bset #MonitorFlag::EXCEPTION_BIT,d7
    btst #MonitorFlag::TESTER_BIT,d7
    beq GoOn
    movea.w #TEST_STACK,a7 ; the stack may be bad
    jmp [StopSelfTest,pc]
    GoOn:
    rte
.endproc

;; Tests the hardware after a reset: a tester's ROM can take over first. Each test leaves what failed in D6, 0 for
;; nothing, and D7's low word is its number (<SelfTest>). A failure goes to <ShowFailure>, or to <TestMonitor> when a
;; tester is connected.
;; Out: a6 = the end of memory, d7 = 0, for <StartMemory>
.proc TestHardware
    move #INTERRUPTS_OFF,sr
    movea.w #TEST_STACK,a7
    moveq #0,d7
    moveq #0,d6
    move.l #TEST_ROM_PRESENT,d1
    move.l [TestRomReset].l,d0
    cmp.l d1,d0
    bne NoTestRom
    movem.l [TestRomReset].l,d0/a0
    jmp [a0]

    ; Drives two of port A's lines. These steps have the number 6, though nothing in them can fail but by an exception.
    NoTestRom:
    bclr #MonitorFlag::EXPECTED_BIT,d7
    moveq #0,d1
    move.w #SelfTest::PORTS,d7
    lea [ViaBase].l,a1
    .if CLASSIC_ROM
    move.b #1 << SePortA::DRIVE_SELECT_BIT | 1 << SePortA::SYNC_MODEM_BIT,[Via::DIRECTION_A,a1]
    .else
    move.b #1 << JUMPER_OUT_BIT | 1 << SePortA::SYNC_MODEM_BIT,[Via::DIRECTION_A,a1]
    .endif
    move.b [Via::BUFFER_A,a1],d0
    bset #SePortA::SYNC_MODEM_BIT,d0
    move.b d0,[Via::BUFFER_A,a1]
    btst #MonitorFlag::EXCEPTION_BIT,d7
    bne.w StopSelfTest
    .if CLASSIC_ROM

    ; Line 0 of port A is low on a board that is to test itself for hours, by <TestForHours>. This sets the lines of
    ; port B for it.
    lea [ViaBase].l,a2
    bclr #JUMPER_OUT_BIT,[Via::DIRECTION_A,a2]
    btst #JUMPER_OUT_BIT,[Via::BUFFER_A,a2]
    bne JumperRead
    bset #MonitorFlag::CONNECTED_BIT,d7
    move.b [Via::DIRECTION_B,a2],d0
    ori.b #BURN_IN_DIRECTIONS,d0
    move.b d0,[Via::DIRECTION_B,a2]
    move.b #$FF,[a2]
    lea [JumperRead,pc],a6
    jmp [ClassicCalls::TestForHours].l
    .else

    ; A tester's connector has the two lines 0 and 1 of port A joined: line 1 then follows line 0.
    lea [ViaBase].l,a2
    move.b [Via::BUFFER_A,a2],d0
    bclr #JUMPER_OUT_BIT,d0
    move.b d0,[Via::BUFFER_A,a2]
    move.b [Via::BUFFER_A,a2],d0
    btst #JUMPER_IN_BIT,d0
    bne JumperRead
    bset #JUMPER_OUT_BIT,d0
    move.b d0,[Via::BUFFER_A,a2]
    move.b [Via::BUFFER_A,a2],d0
    btst #JUMPER_IN_BIT,d0
    beq JumperRead
    bset #MonitorFlag::CONNECTED_BIT,d7
    .endif

    ; The ROM's sum.
    JumperRead:
    move.w #SelfTest::ROM,d7
    lea [RomTested,pc],a6
    jmp [SumRom,pc]
    RomTested:
    tst.l d6
    bne.w StopSelfTest

    ; Reaches for the SCSI controller and the IWM, for an exception to come if they aren't there. But
    ; <TestVectors> aren't in place yet, whose handlers would set the bit.
    clr.w d7
    lea [ScsiBase].l,a2
    move.b [ScsiRead::COMMAND,a2],d0
    btst #MonitorFlag::EXCEPTION_BIT,d7
    bne.w StopSelfTest
    lea [IwmBase].l,a2
    tst.b [Iwm::Q7_OFF,a2]
    move.b [Iwm::Q6_ON,a2],d0
    btst #MonitorFlag::EXCEPTION_BIT,d7
    bne.w StopSelfTest

    ; The data lines, then the first 1 KB, which the 68000's vectors go to.
    .if FDHD_ROM

    ; <WakeMemory> sets D7.
    lea [RoutinePlace,pc],a6
    jmp [SecondPart::WakeMemory].l
    RoutinePlace:
    .dbyt TestDataLines - DataLinesTested
    .else
    move.w #SelfTest::DATA_LINES,d7
    lea [DataLinesTested,pc],a6
    jmp [TestDataLines,pc]
    .endif
    DataLinesTested:
    tst.l d6
    bne.w StopSelfTest
    btst #MonitorFlag::EXCEPTION_BIT,d7
    bne.w StopSelfTest
    move.w #SelfTest::LOW_MEMORY,d7
    suba.l a0,a0
    lea [SystemTable].w,a1
    lea [LowMemoryTested,pc],a6
    jmp [TestMemoryUp,pc]
    LowMemoryTested:
    tst.l d6
    bne.w StopSelfTest
    btst #MonitorFlag::EXCEPTION_BIT,d7
    bne.w StopSelfTest

    ; How much memory there is, from here on in A7, and the address lines.
    clr.w d7
    lea [MemorySized,pc],a6
    jmp [SizeMemory,pc]
    MemorySized:
    movea.l d6,a7
    moveq #0,d6
    move.w #SelfTest::ADDRESS_LINES,d7
    lea [AddressLinesTested,pc],a6
    jmp [TestAddressLines,pc]
    AddressLinesTested:
    tst.l d6
    bne.w StopSelfTest
    clr.w d7
    btst #MonitorFlag::CONNECTED_BIT,d7
    bne StartMonitor

    ; Points the 68000's vectors at the handlers here, and goes on.
    movea.l a7,a6
    movea.w #SystemTable,a7
    lea [TestVectors,pc],a0
    suba.l a1,a1
    move.w #TEST_VECTORS,d0
    subq.w #1,d0
    NextVector:
    move.l [a0]+,[a1]+
    dbf d0,NextVector
    jmp [StartMemory,pc]

    ; The tester's connector: announces itself about once a second, with a result that stands for none.
    StartMonitor:
    bset #MonitorFlag::ANNOUNCE_BIT,d7
    bset #MonitorFlag::TIMER_BIT,d7
    tst.w d7
    bne Announce
    move.l #NO_RESULT,d6
    Announce:
    move.w #ANNOUNCE_COUNT,d4
    swap d4
    lea [TimerStarted,pc],a6
    jmp [StartTestTimer,pc]
    TimerStarted:
    jmp [TestMonitor,pc]
.endproc

;; Tests memory with interrupts off, and shows a failure (<ShowFailure>) if there is one. The two rows of memory chips
;; have a test's number each.
;; In: a0 = the first address, a1 = the address after the last, a6 = the end of memory
;; Keeps: d0-d7, a0-a7
.proc TestMemory
    movem.l d0-d7/a0-a6,-[a7]
    move sr,-[a7]
    moveq #0,d7
    move #INTERRUPTS_OFF,sr

    ; Where the second row starts: at 512 KB, or at 2 MB with more than 1 MB.
    move.l a6,d0
    lea [$080000].l,a2
    cmpi.l #$100000,d0
    ble RowFound
    lea [$200000].l,a2
    RowFound:
    cmpa.l a0,a1
    ble Done
    moveq #0,d6
    move.w #SelfTest::FIRST_ROW,d7
    cmpa.l a1,a2
    bge TestRow
    cmpa.l a0,a2
    ble SecondRow
    movem.l a0-a2,-[a7]
    movea.l a2,a1
    lea [FirstRowTested,pc],a6
    jmp [TestMemoryUp,pc]
    FirstRowTested:
    tst.l d6
    bne StopSelfTest
    movem.l [a7]+,a0-a2
    movea.l a2,a0
    SecondRow:
    move.w #SelfTest::SECOND_ROW,d7
    TestRow:
    lea [RowTested,pc],a6
    jmp [TestMemoryUp,pc]
    RowTested:
    tst.l d6
    bne StopSelfTest
    Done:
    move [a7]+,sr
    movem.l [a7]+,d0-d7/a0-a6
    rts
.endproc

;; Ends the self-test: with a tester connected goes to the monitor, and otherwise shows the failure.
.proc StopSelfTest
    btst #MonitorFlag::CONNECTED_BIT,d7
    bne ToMonitor
    jmp [ShowFailure,pc]
    ToMonitor:
    jmp [TestMonitor,pc]
.endproc

;; Runs one of the self-test's routines, some of them, or the monitor: a trap that *Inside Macintosh* doesn't list. The
;; block at A0 has three longs, for D7, A0 and A1.
;; In: d0 = a <TestCall>, a word, d7 = for a call with registers, its low byte how many rounds, 0 for 256, its next byte
;;   the test (<TestRoutines>) or a bit for each of them, and its high four bits as in <MonitorFlag>, a0-a1 = the block,
;;   or the memory to test, d6 = 0 for a call with registers, as the tests add to it. The test 0, <SizeMemory>, works
;;   for one round only, as it changes A5, and its result counts as a failure
;; Keeps: d0-d7, a0-a6
.proc RunSelfTest
    movem.l d0-d7/a0-a6,-[a7]
    move sr,-[a7]
    move #INTERRUPTS_OFF,sr
    tst.w d0
    beq OneFromBlock
    subq.w #1,d0
    beq.w GiveStatusBack
    subq.w #1,d0
    beq.w HoldInterrupts
    subq.w #1,d0
    beq.w CallMonitor
    subq.w #1,d0
    beq OneFromRegisters
    subq.w #1,d0
    beq.w SomeFromBlock
    subq.w #1,d0
    beq.w SomeFromRegisters
    bra.w GiveStatusBack
    OneFromBlock:
    moveq #0,d6
    move.l [a0],d7
    movea.l [8,a0],a1
    movea.l [4,a0],a0
    OneFromRegisters:
    move.w d7,d1
    lsr.w #8,d1
    cmp.w [TestCount,pc],d1
    bge.w GiveStatusBack
    asl.w #1,d1
    lea [TestRoutines,pc],a5
    move.w [0,a5,d1.w],d1
    lea [0,a5,d1.w],a5
    NextRound:
    lea [RoundDone,pc],a6
    jmp [a5]
    RoundDone:
    tst.l d6
    beq CountRound
    btst #MonitorFlag::REPEAT_BIT,d7
    beq CheckStop
    Repeat:
    lea [Repeat,pc],a6 ; without an end
    jmp [a5]
    CheckStop:
    btst #MonitorFlag::STOP_BIT,d7
    bne RoundsDone
    CountRound:
    subq.b #1,d7
    bne NextRound
    RoundsDone:
    btst #MonitorFlag::KEEP_BIT,d7
    beq ResultKept

    ; Keeps the result in the clock chip's memory.
    lea [ResultKept,pc],a6
    jmp [KeepTestResult,pc]
    ResultKept:
    btst #MonitorFlag::RESTART_BIT,d7
    beq.w GiveStatusBack

    ; Starts the computer again.
    reset
    movea.l [4].w,a0
    jmp [a0]
    SomeFromBlock:
    moveq #0,d6
    move.l [a0],d7
    movea.l [8,a0],a1
    movea.l [4,a0],a0
    SomeFromRegisters:
    btst #8,d7
    beq Not0
    moveq #0,d1
    lea [Test0Done,pc],a6
    bra.w RunTest
    Test0Done:
    tst.l d6
    bne.w OneFailed
    Not0:
    btst #9,d7
    beq Not1
    moveq #1,d1
    lea [Test1Done,pc],a6
    bra RunTest
    Test1Done:
    tst.l d6
    bne.w OneFailed
    Not1:
    btst #$0A,d7
    beq Not2
    moveq #2,d1
    lea [Test2Done,pc],a6
    bra RunTest
    Test2Done:
    tst.l d6
    bne.w OneFailed
    Not2:
    btst #$0B,d7
    beq Not3
    moveq #3,d1
    lea [Test3Done,pc],a6
    bra RunTest
    Test3Done:
    tst.l d6
    bne.w OneFailed
    Not3:
    btst #$0C,d7
    beq Not4
    moveq #4,d1
    lea [Test4Done,pc],a6
    bra RunTest
    Test4Done:
    tst.l d6
    bne.w OneFailed
    Not4:
    btst #$0D,d7
    beq Not5
    moveq #5,d1
    lea [Test5Done,pc],a6
    bra RunTest
    Test5Done:
    tst.l d6
    bne.w OneFailed
    Not5:
    btst #$0E,d7
    beq Not6
    moveq #6,d1
    lea [Test6Done,pc],a6
    bra RunTest
    Test6Done:
    tst.l d6
    bne.w OneFailed
    Not6:
    btst #$0F,d7
    beq CountTests
    moveq #7,d1
    lea [Test7Done,pc],a6
    bra RunTest
    Test7Done:
    tst.l d6
    bne OneFailed
    bra CountTests
    RunTest:
    asl.w #1,d1
    lea [TestRoutines,pc],a5
    move.w [0,a5,d1.w],d1
    lea [0,a5,d1.w],a5
    jmp [a5]
    OneFailed:
    btst #MonitorFlag::REPEAT_BIT,d7
    beq CheckStopOne
    RepeatOne:
    lea [RepeatOne,pc],a6
    jmp [a5]
    CheckStopOne:
    btst #MonitorFlag::STOP_BIT,d7
    bne.w RoundsDone
    CountTests:
    subq.b #1,d7 ; a mask with bit 7 goes 256 rounds more, without that test
    bne.w SomeFromRegisters
    bclr #$0F,d7
    bne.w SomeFromRegisters
    bra.w RoundsDone
    GiveStatusBack:
    move [a7]+,sr
    GiveRegistersBack:
    movem.l [a7]+,d0-d7/a0-a6
    rts

    ; The status register before is lost again with the registers.
    HoldInterrupts:
    move.w [a7]+,d0
    bra GiveRegistersBack
    CallMonitor:
    moveq #0,d6
    moveq #0,d7
.endproc

;; The testers' monitor: takes commands from the modem port, each a star and a letter or digit, and answers them with
;; what it asked for, a star and the character. Its routines use no memory, and return through A6, or A5 where they call
;; others. A4 is an address, D4 a count, D3 a sum, and A0 and A1 what the tests take.
;; In: d6 = the result of the self-test, d7 = its number, and its flags (<MonitorFlag>)
.proc TestMonitor
    move #INTERRUPTS_OFF,sr
    moveq #0,d5
    lea [NextCharacter,pc],a6
    jmp [StartTestSerial,pc]
    NextCharacter:
    lea [CharacterRead,pc],a6
    jmp [ReadTestSerial,pc]
    CharacterRead:
    tst.w d5
    bmi.w CheckAnnouncement
    andi.b #$7F,d5
    cmpi.b #'*',d5
    bne Command
    bset #MonitorFlag::STAR_BIT,d7
    bra.w CheckAnnouncement
    Command:
    btst #MonitorFlag::STAR_BIT,d7
    beq.w Unknown
    bclr #MonitorFlag::STAR_BIT,d7
    cmpi.b #'S',d5
    bne NotStop
    bclr #MonitorFlag::ANNOUNCE_BIT,d7
    bclr #MonitorFlag::TIMER_BIT,d7
    bra.w Answer

    ; L: the address, which it repeats if it was asked to (E).
    NotStop:
    cmpi.b #'L',d5
    bne NotAddress
    moveq #4,d2
    lea [AddressRead,pc],a6
    jmp [ReadNumber,pc]
    AddressRead:
    movea.l d1,a4
    btst #MonitorFlag::REPEAT_NUMBERS_BIT,d7
    beq.w Answer
    bclr #MonitorFlag::NEW_LINE_BIT,d7
    move.l d1,d0
    moveq #4,d2
    lea [Answer,pc],a6
    jmp [SendNumber,pc]

    ; B: the count.
    NotAddress:
    cmpi.b #'B',d5
    bne NotCount
    moveq #2,d2
    lea [CountRead,pc],a6
    jmp [ReadNumber,pc]
    CountRead:
    move.w d1,d4
    btst #MonitorFlag::REPEAT_NUMBERS_BIT,d7
    beq.w Answer
    bclr #MonitorFlag::NEW_LINE_BIT,d7
    move.l d1,d0
    moveq #2,d2
    lea [Answer,pc],a6
    jmp [SendNumber,pc]

    ; D: as many bytes as the count, for the memory at the address, and adds them up.
    NotCount:
    cmpi.b #'D',d5
    bne NotData
    moveq #0,d3
    subq.w #1,d4
    bge NextByte
    clr.w d4
    NextByte:
    move.w #1,d2
    lea [ByteRead,pc],a6
    jmp [ReadNumber,pc]
    ByteRead:
    move.b d1,[a4]+
    moveq #0,d0
    move.b d1,d0
    add.l d0,d3
    dbf d4,NextByte
    bra.w Answer

    ; C: what the bytes' sum should be. The answer has a G for a good one, and an N for another.
    NotData:
    cmpi.b #'C',d5
    bne NotSum
    moveq #4,d2
    lea [SumRead,pc],a6
    jmp [ReadNumber,pc]
    SumRead:
    swap d5
    move.b #'G',d5
    swap d5
    cmp.l d1,d3
    beq.w Answer
    swap d5
    move.b #'N',d5
    swap d5
    bra.w Answer

    ; G: an address to call.
    NotSum:
    cmpi.b #'G',d5
    bne NotGo
    moveq #4,d2
    lea [CodeRead,pc],a6
    jmp [ReadNumber,pc]
    CodeRead:
    movea.l d1,a3
    move.b #'*',d0
    lea [StarSent,pc],a6
    jmp [SendTestSerial,pc]
    StarSent:
    move.b #'G',d0
    lea [LetterSent,pc],a6
    jmp [SendTestSerial,pc]
    LetterSent:
    bset #MonitorFlag::NEW_LINE_BIT,d7
    moveq #0,d2
    lea [LineSent,pc],a6
    jmp [SendNumber,pc]
    LineSent:
    bclr #MonitorFlag::NEW_LINE_BIT,d7
    lea [Answer,pc],a6
    jmp [a3]

    ; 0 and 1: what A0 and A1 are for the tests. But when T starts a test, A0 has its number and rounds instead, and an
    ; announcement changes A1: mistakes.
    NotGo:
    cmpi.b #'0',d5
    bne Not0
    moveq #4,d2
    lea [StartRead,pc],a6
    jmp [ReadNumber,pc]
    StartRead:
    movea.l d1,a0
    btst #MonitorFlag::REPEAT_NUMBERS_BIT,d7
    beq.w Answer
    bclr #MonitorFlag::NEW_LINE_BIT,d7
    move.l d1,d0
    moveq #4,d2
    lea [Answer,pc],a6
    jmp [SendNumber,pc]
    Not0:
    cmpi.b #'1',d5
    bne Not1
    moveq #4,d2
    lea [EndRead,pc],a6
    jmp [ReadNumber,pc]
    EndRead:
    movea.l d1,a1
    btst #MonitorFlag::REPEAT_NUMBERS_BIT,d7
    beq.w Answer
    bclr #MonitorFlag::NEW_LINE_BIT,d7
    move.l d1,d0
    moveq #4,d2
    lea [Answer,pc],a6
    jmp [SendNumber,pc]

    ; 2 and 3: nothing.
    Not1:
    cmpi.b #'2',d5
    bne Not2
    bra.w Answer
    Not2:
    cmpi.b #'3',d5
    bne Not3
    bra.w Answer

    ; 4: clears the result.
    Not3:
    cmpi.b #'4',d5
    bne Not4
    clr.w d7
    moveq #0,d6
    bra.w Answer

    ; 5: has the announcements start again.
    Not4:
    cmpi.b #'5',d5
    bne Not5
    bset #MonitorFlag::TIMER_BIT,d7
    bset #MonitorFlag::ANNOUNCE_BIT,d7
    move.w #ANNOUNCE_COUNT,d4
    swap d4
    lea [Answer,pc],a6
    jmp [StartTestTimer,pc]

    ; A and H: numbers as digits, or as bytes.
    Not5:
    cmpi.b #'A',d5
    bne NotDigits
    bset #MonitorFlag::DIGITS_BIT,d7
    bra.w Answer
    NotDigits:
    cmpi.b #'H',d5
    bne NotBytes
    bclr #MonitorFlag::DIGITS_BIT,d7
    bra.w Answer

    ; R: the result.
    NotBytes:
    cmpi.b #'R',d5
    bne NotResult
    bclr #MonitorFlag::NEW_LINE_BIT,d7
    move.l d6,d0
    moveq #4,d2
    lea [ResultSent,pc],a6
    jmp [SendNumber,pc]
    ResultSent:
    bclr #MonitorFlag::NEW_LINE_BIT,d7
    move.w d7,d0
    moveq #2,d2
    lea [Answer,pc],a6
    jmp [SendNumber,pc]

    ; M: as many bytes from the address on as the count.
    NotResult:
    cmpi.b #'M',d5
    bne NotMemory
    asr.w #2,d4
    subq.w #1,d4
    bge SendMemory
    clr.w d4
    SendMemory:
    bset #MonitorFlag::NEW_LINE_BIT,d7
    NextLong:
    move.l [a4]+,d0
    lea [LongSent,pc],a6
    moveq #4,d2
    jmp [SendNumber,pc]
    LongSent:
    dbf d4,NextLong
    bra.w Answer

    ; E: repeats from now on what it was sent.
    NotMemory:
    cmpi.b #'E',d5
    bne NotEcho
    bset #MonitorFlag::REPEAT_NUMBERS_BIT,d7
    bra.w Answer

    ; I: starts all over.
    NotEcho:
    cmpi.b #'I',d5
    bne NotInitialize
    jmp [TestHardware,pc]

    ; T: a test's number and how many rounds, words, and a word whose low four bits are the flags. The user's stack
    ; pointer has the first two.
    NotInitialize:
    cmpi.b #'T',d5
    bne.w Unknown
    moveq #4,d2
    lea [TestRead,pc],a6
    jmp [ReadNumber,pc]
    TestRead:
    .if CLASSIC_ROM
    movea.l d1,a2
    move a2,usp
    .else
    movea.l d1,a0
    move a0,usp
    .endif
    moveq #2,d2
    lea [FlagsRead,pc],a6
    jmp [ReadNumber,pc]
    FlagsRead:
    move.w d1,d4
    move.w #MonitorFlag::STOP_BIT,d2
    lsl.l d2,d1
    or.l d1,d7
    btst #MonitorFlag::REPEAT_NUMBERS_BIT,d7
    beq NextRound
    .if CLASSIC_ROM
    move usp,a2
    move.l a2,d0
    .else
    move usp,a0
    move.l a0,d0
    .endif
    moveq #4,d2
    lea [TestSent,pc],a6
    jmp [SendNumber,pc]
    TestSent:
    move.w d4,d0
    moveq #2,d2
    lea [NextRound,pc],a6
    jmp [SendNumber,pc]
    NextRound:
    moveq #0,d6
    .if CLASSIC_ROM
    move usp,a2
    move.l a2,d1
    .else
    move usp,a0
    move.l a0,d1
    .endif
    swap d1
    move.b #'?',d5
    cmp.w [TestCount,pc],d1
    bge Unknown
    asl.w #1,d1
    lea [TestRoutines,pc],a5
    move.w [0,a5,d1.w],d1
    lea [0,a5,d1.w],a5
    lea [RoundDone,pc],a6
    jmp [a5]
    RoundDone:
    tst.l d6
    beq CountRound
    btst #MonitorFlag::REPEAT_BIT,d7
    beq CheckStop
    Repeat:
    lea [Repeat,pc],a6
    jmp [a5]
    CheckStop:
    btst #MonitorFlag::STOP_BIT,d7
    bne RoundsDone
    CountRound:
    .if CLASSIC_ROM
    move usp,a2
    move.l a2,d1
    subq.w #1,d1
    movea.l d1,a2
    move a2,usp
    .else
    move usp,a0
    move.l a0,d1
    subq.w #1,d1
    movea.l d1,a0
    move a0,usp
    .endif
    tst.w d1
    beq RoundsDone

    ; A character ends the rounds.
    lea [LookedForStop,pc],a6
    jmp [ReadTestSerial,pc]
    LookedForStop:
    tst.w d5
    bmi NextRound
    RoundsDone:
    move.l #'T' << 16 | 'T',d5
    bra Answer

    ; Any other character comes back as it is.
    Unknown:
    clr.w d0
    move.b d5,d0
    lea [Answered,pc],a6
    jmp [SendTestSerial,pc]
    Answer:
    move.b #'*',d0
    lea [AnswerStarSent,pc],a6
    jmp [SendTestSerial,pc]
    AnswerStarSent:
    swap d5
    move.b d5,d0
    swap d5
    lea [AnswerLetterSent,pc],a6
    jmp [SendTestSerial,pc]
    AnswerLetterSent:
    bset #MonitorFlag::NEW_LINE_BIT,d7
    moveq #0,d2
    lea [Answered,pc],a6
    jmp [SendNumber,pc]
    Answered:
    bclr #MonitorFlag::NEW_LINE_BIT,d7

    ; Announces the monitor when the timer says so, until the first S: the word APPLE, the result as digits, and a 2.
    CheckAnnouncement:
    btst #MonitorFlag::ANNOUNCE_BIT,d7
    beq Go
    btst #MonitorFlag::TIMER_BIT,d7
    beq Announce
    move.w #ANNOUNCE_COUNT,d0
    lea [TimeCounted,pc],a6
    jmp [CountTestTimer,pc]
    TimeCounted:
    tst.w d0
    bpl Go
    Announce:
    lea [Announcement,pc],a1
    clr.w d4
    move.b [a1]+,d4
    NextLetter:
    move.b [a1]+,d0
    lea [LetterOut,pc],a6
    jmp [SendTestSerial,pc]
    LetterOut:
    dbf d4,NextLetter
    bclr #MonitorFlag::NEW_LINE_BIT,d7
    bset #MonitorFlag::DIGITS_BIT,d7
    move.l d6,d0
    moveq #4,d2
    lea [ErrorSent,pc],a6
    jmp [SendNumber,pc]
    ErrorSent:
    move.w d7,d0
    moveq #2,d2
    lea [NumberSent,pc],a6
    jmp [SendNumber,pc]
    NumberSent:
    bclr #MonitorFlag::DIGITS_BIT,d7
    lea [AnnouncementEnd,pc],a1
    clr.w d4
    move.b [a1]+,d4
    NextEnding:
    move.b [a1]+,d0
    lea [EndingOut,pc],a6
    jmp [SendTestSerial,pc]
    EndingOut:
    dbf d4,NextEnding
    btst #MonitorFlag::TIMER_BIT,d7
    bne Go
    bclr #MonitorFlag::ANNOUNCE_BIT,d7
    Go:
    bra.w NextCharacter

    ;; The announcement: how many characters less one, and the characters.
    Announcement:
    .byte $06, $2A, $41, $50, $50, $4C, $45, $2A

    ;; Its end.
    AnnouncementEnd:
    .byte $04, $2A, $32, $2A, $0D, $0A
.endproc

;; Looks for a character from the modem port.
;; In: d7 = the flags, a6 = where to return to
;; Out: d5 = the character, with its errors in bits 12 to 14, or bit 15 set for none, a word, and after a star the
;;   character in the high word's low byte too, d0, a2 = changed
.proc ReadTestSerial
    move.w #$8000,d5
    btst #MonitorFlag::SERIAL_BIT,d7
    beq NoCharacter
    lea [SccReadBase].l,a2
    btst #SCC_RECEIVED_BIT,[SCC_CHANNEL_A,a2]
    beq NoCharacter
    move.b #1,d0
    lea [SccWriteBase].l,a2
    move.b d0,[SCC_CHANNEL_A,a2]
    lea [SccReadBase].l,a2
    move.b [SCC_CHANNEL_A,a2],d0
    andi.b #$70,d0 ; the errors: framing, overrun and parity
    beq Read
    lea [SccWriteBase].l,a2
    move.b #$30,[SCC_CHANNEL_A,a2]
    Read:
    bclr #$0F,d5
    lsl.l #8,d0
    or.w d0,d5
    lea [SccReadBase].l,a2
    move.b [SCC_CHANNEL_A + SCC_DATA,a2],d5
    btst #MonitorFlag::STAR_BIT,d7
    beq Return
    move.b d5,d0
    swap d5
    move.b d0,d5
    swap d5
    Return:
    jmp [a6]
    NoCharacter:
    btst #MonitorFlag::OTHER_PORT_BIT,d7
    beq Return2
    nop
    nop
    Return2:
    jmp [a6]
.endproc

;; Gives a digit's value.
;; In: d0 = the character, a6 = where to return to
;; Out: d0 = its value, or 0 if it is none, a word; the characters between 9 and A give 3 to 9
.proc TestDigitValue
    andi.w #$7F,d0
    subi.b #'0',d0
    bmi NoDigit
    cmpi.b #'F' - '0',d0
    bgt NoDigit
    cmpi.b #9,d0
    ble Return
    subq.b #'A' - '9' - 1,d0
    Return:
    jmp [a6]
    NoDigit:
    clr.w d0
    jmp [a6]
.endproc

;; Reads a number from the modem port, as bytes, or as digits with <MonitorFlag::DIGITS_BIT>.
;; In: d2 = how many bytes, d7 = the flags, a6 = where to return to
;; Out: d1 = the number, a5 = A6, d0, d2, d5, a2, a6 = changed
.proc ReadNumber
    movea.l a6,a5
    moveq #0,d1
    btst #MonitorFlag::DIGITS_BIT,d7
    beq LengthKnown
    asl.w #1,d2
    LengthKnown:
    subq.w #1,d2
    NextCharacter:
    lea [CharacterRead,pc],a6
    jmp [ReadTestSerial,pc]
    CharacterRead:
    tst.w d5
    bmi NextCharacter
    move.b d5,d0
    btst #MonitorFlag::DIGITS_BIT,d7
    beq Byte

    ; A digit.
    lea [ValueKnown,pc],a6
    jmp [TestDigitValue,pc]
    ValueKnown:
    lsl.l #4,d1
    or.b d0,d1
    bra CountCharacter
    Byte:
    lsl.l #8,d1
    move.b d0,d1
    CountCharacter:
    dbf d2,NextCharacter
    jmp [a5]
.endproc

;; Sends a number, as <ReadNumber> takes one, and a new line with <MonitorFlag::NEW_LINE_BIT>.
;; In: d0 = the number, d2 = how many of its low bytes, or 0 for the new line alone, d7 = the flags, a6 = where to
;;   return to
;; Out: a5 = A6, d0-d3, a2, a6 = changed
.proc SendNumber
    movea.l a6,a5
    move.l d0,d3
    tst.w d2
    beq AllSent

    ; Turns the first byte to the top.
    move.w d2,d1
    moveq #4,d0
    sub.w d1,d0
    neg.w d0
    mulu #8,d0
    rol.l d0,d3
    moveq #0,d0
    btst #MonitorFlag::DIGITS_BIT,d7
    beq LengthKnown
    asl.w #1,d2
    LengthKnown:
    subq.w #1,d2
    NextCharacter:
    btst #MonitorFlag::DIGITS_BIT,d7
    bne Digit
    rol.l #8,d3
    move.b d3,d0
    bra Send
    Digit:
    rol.l #4,d3
    move.b d3,d0
    andi.b #$0F,d0
    cmpi.b #$0A,d0
    blt BelowTen
    addq.b #'A' - '9' - 1,d0
    BelowTen:
    addi.b #'0',d0
    Send:
    lea [Sent,pc],a6
    jmp [SendTestSerial,pc]
    Sent:
    dbf d2,NextCharacter
    AllSent:
    btst #MonitorFlag::NEW_LINE_BIT,d7
    beq Return
    move.b #$0D,d0
    lea [ReturnSent,pc],a6
    jmp [SendTestSerial,pc]
    ReturnSent:
    move.b #$0A,d0
    lea [Return,pc],a6
    jmp [SendTestSerial,pc]
    Return:
    jmp [a5]
.endproc

;; Sends a character to the modem port, and waits until it is out.
;; In: d0 = the character, a6 = where to return to
;; Out: d0, a2 = changed
.proc SendTestSerial
    lea [SccWriteBase].l,a2
    move.b #$30,[SCC_CHANNEL_A,a2]
    move.b d0,[SCC_CHANNEL_A + SCC_DATA,a2]
    WaitSent:
    lea [SccWriteBase].l,a2 ; all is sent: bit 0 of read register 1
    move.w #1,d0
    move.b d0,[SCC_CHANNEL_A,a2]
    lea [SccReadBase].l,a2
    btst #0,[SCC_CHANNEL_A,a2]
    beq WaitSent
    jmp [a6]
.endproc

;; Sets up the modem port for the monitor, 8 bits and no parity.
;; In: a6 = where to return to
;; Out: d7 = <MonitorFlag::SERIAL_BIT> is set, d0, a0-a1 = changed
.proc StartTestSerial
    lea [SccWriteBase].l,a0
    tst.b [a0]
    lea [TestSerialSettings,pc],a1
    NextSetting:
    move.b [a1]+,d0
    bmi SettingsDone
    move.b d0,[SCC_CHANNEL_A,a0]
    move.b [a1]+,[SCC_CHANNEL_A,a0]
    bra NextSetting
    SettingsDone:
    bset #MonitorFlag::SERIAL_BIT,d7
    lea [SccReadBase].l,a0
    move.b [SCC_CHANNEL_A + SCC_DATA,a0],d0
    lea [ViaBase].l,a1
    .if CLASSIC_ROM
    move.b #1 << SePortA::DRIVE_SELECT_BIT | 1 << SePortA::SYNC_MODEM_BIT,[Via::DIRECTION_A,a1]
    .else
    move.b #1 << JUMPER_OUT_BIT | 1 << SePortA::SYNC_MODEM_BIT,[Via::DIRECTION_A,a1]
    .endif
    move.b [Via::BUFFER_A,a1],d0
    bset #SePortA::SYNC_MODEM_BIT,d0
    move.b d0,[Via::BUFFER_A,a1]
    jmp [a6]

    ;; The SCC's settings for the monitor, a register's number and its value each, to a negative number.
    TestSerialSettings:
    .byte $09, $C0, $0F, $00, $04, $4C, $0B, $50, $0E, $00, $0C, $0A, $0D, $00, $0E, $01
    .byte $0A, $00, $03, $C1, $05, $EA, $01, $00, $FF, $FF
.endproc

;; Starts the VIA's second timer for <CountTestTimer>.
;; In: a6 = where to return to
;; Out: a2 = the VIA
.proc StartTestTimer
    lea [ViaBase].l,a2
    clr.b [Via::AUXILIARY_CONTROL,a2]
    move.b #1 << TIMER_2_BIT,[Via::INTERRUPT_ENABLE,a2]
    move.b #$FF,[Via::TIMER_2_LOW,a2]
    move.b #$FF,[Via::TIMER_2_HIGH,a2]
    jmp [a6]
.endproc

;; Counts the times that the VIA's second timer has run down, each about 84 milliseconds.
;; In: d0 = how many to count, a word, d4 = how many are left, in its high word, a6 = where to return to
;; Out: d0 = bit 15 is set when they are over, and clear before, d4 = the high word counts on, a2 = the VIA
.proc CountTestTimer
    bclr #$0F,d0
    lea [ViaBase].l,a2
    btst #TIMER_2_BIT,[Via::INTERRUPT_FLAGS,a2]
    beq Return
    move.b #1 << TIMER_2_BIT,[Via::INTERRUPT_ENABLE,a2]
    move.b #$FF,[Via::TIMER_2_LOW,a2]
    move.b #$FF,[Via::TIMER_2_HIGH,a2]
    swap d4
    subq.w #1,d4
    bpl Counted
    move.w d0,d4
    bset #$0F,d0
    Counted:
    swap d4
    Return:
    jmp [a6]
.endproc

;; Keeps the self-test's result in the clock chip's memory from <TEST_RESULT_SETTING> on: D7, D6, the letters DH and the
;; sum of the first eight bytes.
;; In: d6-d7 = the result, a6 = where to return to
;; Out: d0-d5, a0, a4-a6 = changed
.proc KeepTestResult
    movea.l a6,a4
    lea [Unlocked,pc],a6
    jmp [UnlockSettings,pc]
    Unlocked:
    moveq #0,d4
    moveq #0,d3
    NextFlagByte:
    rol.l #8,d7
    move.b d7,d2
    move.b d3,d1
    lea [FlagByteWritten,pc],a6
    jmp [WriteTestSetting,pc]
    FlagByteWritten:
    addq.w #1,d3
    cmpi.w #4,d3
    blt NextFlagByte
    NextErrorByte:
    rol.l #8,d6
    move.b d6,d2
    move.b d3,d1
    lea [ErrorByteWritten,pc],a6
    jmp [WriteTestSetting,pc]
    ErrorByteWritten:
    addq.w #1,d3
    cmpi.w #8,d3
    blt NextErrorByte
    move.l #'D' << 24 | 'H' << 16,d5
    move.w d4,d5
    NextMarkByte:
    rol.l #8,d5
    move.b d5,d2
    move.b d3,d1
    lea [MarkByteWritten,pc],a6
    jmp [WriteTestSetting,pc]
    MarkByteWritten:
    addq.w #1,d3
    cmpi.w #$0C,d3
    blt NextMarkByte
    jmp [a4]
.endproc

;; Sends a byte to the clock chip.
;; In: d1 = the byte, a6 = where to return to
;; Out: d0, a0 = changed, d1 = the low byte is changed
.proc SendClockBits
    lea [ViaBase].l,a0
    moveq #7,d0

    ; A bit goes to the data line with the clock's line low, and counts when that rises.
    NextBit:
    swap d0
    move.b [a0],d0
    ror.b #1,d0
    roxl.b #1,d1
    roxl.b #1,d0
    bclr #PortB::CLOCK_SHIFT_BIT,d0
    move.b d0,[a0]
    bset #PortB::CLOCK_SHIFT_BIT,d0
    move.b d0,[a0]
    swap d0
    dbf d0,NextBit
    jmp [a6]
.endproc

;; Writes a byte to the clock chip's extended memory, and adds it to D4.
;; In: d1 = which, from <TEST_RESULT_SETTING> on, d2 = the byte, d4 = the sum, a word, a6 = where to return to
;; Out: a5 = A6, d0-d2, d4, a0, a6 = changed
.proc WriteTestSetting
    movea.l a6,a5
    lea [ViaBase].l,a0
    bclr #PortB::CLOCK_ENABLE_BIT,[a0]
    andi.w #$FF,d2
    add.w d2,d4
    andi.w #$0F,d1
    lsl.b #PortB::CLOCK_ENABLE_BIT,d1
    addi.w #$BF40,d1 ; a two-byte command for block 7 of the settings, from its 17th byte on
    ror.w #8,d1
    andi.w #$FF7F,d1
    lea [FirstSent,pc],a6
    jmp [SendClockBits,pc]
    FirstSent:
    ror.w #8,d1
    andi.w #$FF7F,d1
    lea [SecondSent,pc],a6
    jmp [SendClockBits,pc]
    SecondSent:
    move.w d2,d1
    lea [ByteSent,pc],a6
    jmp [SendClockBits,pc]
    ByteSent:
    lea [ViaBase].l,a0
    bset #PortB::CLOCK_ENABLE_BIT,[a0]
    jmp [a5]
.endproc

;; Turns the clock chip's protection from writes off.
;; In: a6 = where to return to
;; Out: a5 = A6, d0-d2, a0, a6 = changed
.proc UnlockSettings
    movea.l a6,a5
    moveq #$35,d1
    moveq #$55,d2
    lea [ViaBase].l,a0
    bclr #PortB::CLOCK_ENABLE_BIT,[a0]
    lea [CommandSent,pc],a6
    jmp [SendClockBits,pc]
    CommandSent:
    move.w d2,d1
    lea [ValueSent,pc],a6
    jmp [SendClockBits,pc]
    ValueSent:
    lea [ViaBase].l,a0
    bset #PortB::CLOCK_ENABLE_BIT,[a0]
    jmp [a5]
.endproc

.if CLASSIC_ROM
;; What <SizeMemory> writes: 'Tina'.
SIZE_MARK = $54696E61

;; The most memory that there can be.
MOST_MEMORY = $400000

;; Finds how much memory there is: writes a mark at the end of the largest memory that there can be, and looks for it
;; at the end of each half megabyte. Smaller memory answers there too, and so has the mark sooner.
;; In: a6 = where to return to
;; Out: d6 = the address after memory, or 0 if there is none, d0-d2, a0-a1 = changed
.proc SizeMemory
    moveq #0,d6
    move.l #SIZE_MARK,d1
    moveq #8,d0
    swap d0
    movea.l #MOST_MEMORY - 4,a1
    move.l [a1],d2
    move.l d1,[a1]
    move.l [a1],d1
    suba.l a0,a0
    subq.l #4,a0
    NextSize:
    adda.l d0,a0
    cmpa.l a1,a0
    bhi Return
    cmp.l [a0],d1
    bne NextSize

    ; What was there before has to come back at the end too.
    move.l d2,[a0]+
    cmp.l [a1]+,d2
    bne Return
    move.l a0,d6
    Return:
    jmp [a6]
.endproc

    ; The name of one of the ROM's makers, in the place of what was here in the Macintosh SE's ROM.
    .res 2
    .repeat 26
    .byte "Gary"
    .endrepeat
.else

;; Finds how much memory there is, by writing to the first address after each size that there can be. When there is no
;; memory, or what is there is also elsewhere, that is the size.
;; In: a6 = where to return to
;; Out: d6 = the address after memory, d0-d3, a0-a1, a3-a5 = changed
.proc SizeMemory
    lea [TryAddress::MemorySizes,pc],a0
    lea [TryAddress::OtherAddresses,pc],a3
    NextSize:
    moveq #0,d0
    move.b [a0]+,d0
    movea.l [a3]+,a4
    cmpi.b #$FF,[a0]
    bne TrySize
    lsl.l #8,d0
    lsl.l #8,d0
    move.l d0,d6
    bra Return
    TrySize:
    moveq #0,d6
    lea [SizeTried,pc],a5
    jmp [TryAddress,pc]
    SizeTried:
    tst.l d6
    bne NextSize
    move.l a1,d6
    Return:
    jmp [a6]
.endproc

;; Finds whether there is memory just at an address, the first one after one of the sizes, and that it isn't at
;; another address too.
;; In: d0 = the address's bits 16 to 23, a long, a4 = the other address, a5 = where to return to
;; Out: d6 = the address if there is, and unchanged if not, a1 = the address, d0-d3 = changed
.proc TryAddress
    moveq #-1,d3
    moveq #0,d2
    move.b d0,d2
    lsl.l #8,d2
    move.b d0,d2
    lsl.l #8,d2
    move.b d0,d2
    lsl.l #8,d2
    move.b d0,d2
    lsl.l #8,d0
    lsl.l #8,d0
    movea.l d0,a1

    ; Eight times, with a bit further left each time. One good byte in four is enough.
    moveq #7,d0
    clr.l [a4]
    NextTry:
    move.l d2,[a1]
    tst.l [a4]
    bne Return
    move.l d3,[4].w ; puts something else on the data lines
    move.l d3,[4].w
    move.l [a1],d1
    cmp.b d1,d2
    beq OneByteGood
    ror.l #8,d1
    ror.l #8,d2
    cmp.b d1,d2
    beq OneByteGood
    ror.l #8,d1
    ror.l #8,d2
    cmp.b d1,d2
    beq OneByteGood
    ror.l #8,d1
    ror.l #8,d2
    cmp.b d1,d2
    bne Return
    OneByteGood:
    rol.l #1,d2
    dbf d0,NextTry
    move.l a1,d6
    Return:
    jmp [a5]

    ;; The sizes in units of 64 KB, 512 KB, 1 MB, 2 MB, 2.5 MB and 4 MB, to a byte of $FF.
    MemorySizes:
    .byte $08, $10, $20, $28, $40, $FF

    ;; For each size, the address where the same memory must not answer.
    OtherAddresses:
    Long 0
    Long 0
    Long 0
    Long $200000
    Long 0
.endproc
.endif

;; Tests the memory's data lines, with a one that goes round among zeros, and a zero among ones.
;; In: d6 = 0, as failures are added to it, a6 = where to return to
;; Out: d6 = the lines that failed, a bit for each of the 16, d0-d2, a0 = changed
.proc TestDataLines
    moveq #1,d0
    move.l d0,d1
    neg.l d1
    subq.l #1,d1
    suba.l a0,a0
    move.w #$FF,d2
    NextPattern:
    movem.l d0-d1,[a0]
    eor.l d0,[a0]
    or.l [a0],d6
    eor.l d1,[4,a0]
    or.l [4,a0],d6
    rol.l #1,d0
    rol.l #1,d1
    dbf d2,NextPattern
    move.l d6,d0
    swap d0
    or.w d0,d6
    andi.l #$FFFF,d6
    jmp [a6]
.endproc

;; Adds up the ROM's words, which the checksum before them has to be: in the Macintosh Classic's ROM the first half's.
;; In: d6 = 0, as it stays when the sum is right, a6 = where to return to
;; Out: d6 = its low word is $FFFF if the sum is wrong, d0-d1, d3-d4, a0 = changed
.proc SumRom
    moveq #0,d0
    moveq #0,d1
    lea [RomStart].l,a0
    move.l [a0]+,d4
    move.l #(ROM_BYTES - 4) / 2,d3
    NextWord:
    move.w [a0]+,d0
    add.l d0,d1
    subq.l #1,d3
    bne NextWord
    nop
    nop
    eor.l d4,d1
    beq Return
    move.w #$FFFF,d6
    Return:
    jmp [a6]
.endproc

;; Tests memory from its start to its end: fills it with a pattern of three longs that repeats, so that no line has the
;; same as the next one, makes each long the difference from the one before it, twice, and looks at the end whether the
;; pattern's rest is right.
;; In: a0 = the first address, a1 = the address after the last, d6 = 0, as failures are added to it, a6 = where to
;;   return to
;; Out: d6 = the data lines that failed, a bit for each of the 16, d0-d5, a2, a4 = changed
.proc TestMemoryUp
    movea.l a0,a2
    move.l a1,d3
    sub.l a0,d3
    move.w d3,d5
    clr.w d3
    swap d3
    divu #12,d3
    swap d3
    swap d5
    move.w d3,d5
    swap d5
    swap d3
    divu #12,d5
    bne LengthDone
    subq.w #1,d3
    LengthDone:
    subq.w #1,d5
    moveq #12,d4
    movem.l [TestPattern,pc],d0-d2
    NextThree:
    movem.l d0-d2,[a2]
    adda.l d4,a2
    dbf d5,NextThree
    dbf d3,NextThree
    moveq #4,d4
    cmpa.l a2,a1
    beq Filled
    move.l d0,[a2]+
    moveq #8,d4
    cmpa.l a2,a1
    beq Filled
    move.l d1,[a2]+
    moveq #0,d4
    Filled:
    movea.l a0,a2
    move.l a1,d3
    sub.l a0,d3
    subq.l #4,d3
    lsr.l #2,d3
    move.l d3,d5
    eor.l d1,[a2]
    addi.l #$FFFFFFFF,d2 ; sets the extend flag, which nothing uses
    NextFirst:
    move.l [a2]+,d2
    eor.l d2,[a2]
    subq.l #1,d3
    bne NextFirst
    movea.l a0,a2
    eor.l d0,[a2]
    addi.l #$FFFFFFFF,d2
    NextSecond:
    move.l [a2]+,d2
    eor.l d2,[a2]
    subq.l #1,d5
    bne NextSecond
    movem.l [-12,a1],d0-d2
    lea [TestPattern,pc],a4
    movem.l [0,a4,d4.w],d3-d5
    eor.l d3,d0
    eor.l d4,d1
    eor.l d5,d2
    or.l d2,d0
    or.l d1,d0
    or.l d0,d6
    swap d0
    or.w d0,d6
    andi.l #$FFFF,d6
    jmp [a6]

    ;; The pattern, and room for reading it from any of its three longs.
    TestPattern:
    .byte $6D, $B6, $DB, $6D, $B6, $DB, $6D, $B6, $DB, $6D, $B6, $DB, $6D, $B6, $DB, $6D
    .byte $B6, $DB, $6D, $B6
.endproc

;; Tests memory from its end to its start, as <TestMemoryUp> does it upward.
;; In: a0 = the first address, a1 = the address after the last, d6 = 0, as failures are added to it, a6 = where to
;;   return to
;; Out: d6 = the data lines that failed, a bit for each of the 16, d0-d5, a3-a4 = changed
.proc TestMemoryDown
    movea.l a1,a3
    move.l a1,d3
    sub.l a0,d3
    move.w d3,d5
    clr.w d3
    swap d3
    divu #12,d3
    swap d3
    swap d5
    move.w d3,d5
    swap d5
    swap d3
    divu #12,d5
    bne LengthDone
    subq.w #1,d3
    LengthDone:
    subq.w #1,d5
    moveq #12,d4
    movem.l [PatternB,pc],d0-d2
    NextThree:
    movem.l d0-d2,-[a3]
    dbf d5,NextThree
    dbf d3,NextThree
    moveq #8,d4
    cmpa.l a3,a0
    beq Filled
    move.l d2,-[a3]
    moveq #4,d4
    cmpa.l a3,a0
    beq Filled
    move.l d1,-[a3]
    moveq #0,d4
    Filled:
    movea.l a1,a3
    subq.l #4,a3
    move.l a3,d3
    sub.l a0,d3
    lsr.l #2,d3
    move.l d3,d5
    eor.l d1,[a3]
    addi.l #$FFFFFFFF,d0
    NextFirst:
    move.l [a3],d0
    eor.l d0,-[a3]
    subq.l #1,d3
    bne NextFirst
    movea.l a1,a3
    subq.l #4,a3
    eor.l d2,[a3]
    addi.l #$FFFFFFFF,d0
    NextSecond:
    move.l [a3],d0
    eor.l d0,-[a3]
    subq.l #1,d5
    bne NextSecond
    movem.l [a0],d0-d2
    lea [PatternB,pc],a4
    movem.l [0,a4,d4.w],d3-d5
    eor.l d3,d0
    eor.l d4,d1
    eor.l d5,d2
    or.l d2,d0
    or.l d1,d0
    or.l d0,d6
    swap d0
    or.w d0,d6
    andi.l #$FFFF,d6
    jmp [a6]
.endproc

;; The same pattern, for <TestMemoryDown>.
PatternB:
    .dbyt $6DB6, $DB6D, $B6DB
    .dbyt $6DB6, $DB6D, $B6DB
    .dbyt $6DB6, $DB6D, $B6DB
    .dbyt $6DB6

;; Adds up the bytes of each of the ROM's chips, and compares them with <RomSums>, which it leaves out.
;; In: d6 = 0, as failures are added to it, a6 = where to return to
;; Out: d6 = bits 0 to 3 are set for the chips that failed, d0-d5, a0-a2 = changed
.proc TestRomChips
    lea [ROM_SUMS].l,a1
    lea [RomStart].l,a0
    move.l [a0]+,d0
    movea.l a1,a2
    moveq #0,d0
    moveq #0,d1
    moveq #0,d2
    moveq #0,d3
    moveq #0,d4
    moveq #0,d5
    NextBefore:
    move.w [a0]+,d5
    move.b d5,d4
    add.l d4,d1
    lsr.l #8,d5
    move.b d5,d4
    add.l d4,d0
    cmpa.l a0,a1
    bgt NextBefore
    adda.w #$10,a0
    lea [FurtherPastRom].l,a1
    NextAfter:
    move.w [a0]+,d5
    move.b d5,d4
    add.l d4,d1
    lsr.l #8,d5
    move.b d5,d4
    add.l d4,d0
    cmpa.l a0,a1
    bgt NextAfter
    move.l [a2]+,d4
    eor.l d4,d0
    beq FirstGood
    bset #0,d6
    FirstGood:
    move.l [a2]+,d4
    eor.l d4,d1
    beq SecondGood
    bset #1,d6
    SecondGood:
    move.l [a2]+,d4
    eor.l d4,d2
    beq ThirdGood
    bset #2,d6
    ThirdGood:
    move.l [a2]+,d4
    eor.l d4,d3
    beq Return
    bset #3,d6
    Return:
    jmp [a6]
.endproc

;; Tests memory with all zeros and all ones, up and down.
;; In: a0 = the first address, a1 = the address after the last, d6 = 0, as failures are added to it, a6 = where to
;;   return to
;; Out: d6 = the data lines that failed, a bit for each of the 16, d0-d3, a2 = changed. After a failure in the last look
;;   it is that of the long after it, by a mistake, and so mostly 0
.proc TestMemoryBits
    moveq #0,d0
    moveq #-1,d1
    movea.l a0,a2
    move.l a1,d2
    sub.l a0,d2
    lsr.l #2,d2
    move.l d2,d3
    NextClear:
    move.l d0,[a2]+
    subq.l #1,d2
    bne NextClear
    move.l d3,d2
    movea.l a0,a2
    NextSet:
    tst.l [a2]
    bne Failed
    eor.l d1,[a2]+
    subq.l #1,d2
    bne NextSet
    move.l d3,d2
    NextZero:
    eor.l d1,-[a2]
    bne Failed
    subq.l #1,d2
    bne NextZero
    move.l d3,d2
    NextSetAgain:
    tst.l [a2]
    bne Failed
    eor.l d1,[a2]+
    subq.l #1,d2
    bne NextSetAgain
    move.l d3,d2
    NextZeroAgain:
    eor.l d1,-[a2]
    bne Failed
    subq.l #1,d2
    bne NextZeroAgain
    move.l d3,d2
    NextLook:
    tst.l [a2]+
    bne Failed
    subq.l #1,d2
    bne NextLook
    jmp [a6]
    Failed:
    or.l [a2],d6
    move.l d6,d0
    swap d0
    or.w d0,d6
    andi.l #$FFFF,d6
    jmp [a6]
.endproc

;; Tests the memory's address lines: writes its address to each address that is a power of two, upward and then
;; downward, and looks whether each has kept its own.
;; In: a7 = the end of memory, a6 = where to return to
;; Out: d6 = the difference at the address that failed, or 0, d0, d5, a0, a2 = changed
.proc TestAddressLines
    move.l a7,d0
    lea [$080000].l,a2
    cmpi.l #$100000,d0
    ble RowFound
    lea [$200000].l,a2
    RowFound:
    cmpa.l a2,a7
    bgt LimitKnown
    move.l a2,d0
    lsr.l #1,d0
    movea.l d0,a2
    LimitKnown:
    clr.l [0].w
    moveq #4,d5
    NextWrite:
    movea.l d5,a0
    move.l d5,[a0]
    lsl.l #1,d5
    cmp.l a2,d5
    ble NextWrite
    suba.l a0,a0
    move.l [a0],d0
    bne Return
    moveq #4,d5
    NextLook:
    movea.l d5,a0
    move.l [a0],d0
    eor.l d5,d0
    bne Return
    lsl.l #1,d5
    cmp.l a2,d5
    ble NextLook
    move.l a2,d5
    lsl.l #1,d5
    NextWriteDown:
    lsr.l #1,d5
    cmpi.l #4,d5
    blt AllWritten
    movea.l d5,a0
    move.l d5,[a0]
    bra NextWriteDown
    AllWritten:
    suba.l a0,a0
    move.l [a0],d0
    bne Return
    moveq #4,d5
    NextLookAgain:
    movea.l d5,a0
    move.l [a0],d0
    eor.l d5,d0
    bne Return
    lsl.l #1,d5
    cmp.l a2,d5
    ble NextLookAgain
    moveq #0,d0
    Return:
    move.l d0,d6
    jmp [a6]
.endproc

;; Not a test: gives no failure, for the last of <TestRoutines>.
;; In: a6 = where to return to
;; Out: d6 = 0
.proc NoTest
    moveq #0,d6
    jmp [a6]
.endproc

TestCount:
    .dbyt TESTS
TestRoutines:
    .dbyt (SizeMemory - TestRoutines) & $FFFF
    .dbyt (TestDataLines - TestRoutines) & $FFFF
    .dbyt (TestMemoryUp - TestRoutines) & $FFFF
    .dbyt (TestAddressLines - TestRoutines) & $FFFF
    .dbyt (TestRomChips - TestRoutines) & $FFFF
    .dbyt (TestMemoryDown - TestRoutines) & $FFFF
    .dbyt (TestMemoryBits - TestRoutines) & $FFFF
    .dbyt (NoTest - TestRoutines) & $FFFF

;; Beeps, or flashes the menu bar if the sound driver is playing or the volume is 0: the SysBeep trap.
;; In: 4(a7) = how long to beep, in ticks, a word
;; Out: a7 = after the word
;; Keeps: d0-d7, a1-a6
.proc SysBeep
    movem.l d0-d7/a1-a6,-[a7]
    tst.b [SoundPlaying].w
    bne Flash
    tst.b [SdVolume].w
    bne Sound
    Flash:
    tst.b [NoWindows].w
    bne Done
    clr.l -[a7]
    Trap FlashMenuBar
    suba.l a0,a0
    addq.w #FLASH_TICKS,a0
    Trap Delay
    Trap FlashMenuBar
    bra Done
    Sound:
    move.w [$3C,a7],d0
    bsr.w PlayBell
    Done:
    movem.l [a7]+,d0-d7/a1-a6
    movea.l [a7]+,a0
    addq.w #2,a7
    jmp [a0]
.endproc

;; Sounds the bell. It goes on in <SoundBell>.
;; In: d0 = how many frames, a word
;; Keeps: d6-d7, a2-a3, a6-a7
.proc PlayBell
    move.w d0,d3
.endproc
