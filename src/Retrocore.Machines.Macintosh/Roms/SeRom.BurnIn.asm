; retrocore: style=strict
;; Macintosh Classic ROM: the self-tests for burning in ($43E9F6-$43F747)
;;
;; A new board is to run for hours before it is sold, to find the ones that soon fail. <TestForHours> comes here after a
;; reset if line 0 of the VIA's port A is low, and the clock chip's memory has the mark <BurnInMark>. The rest of what
;; it has there, <BurnInPlace>, says which of the tests to do and how often, and gets the results, so that they are
;; there when the power has been off. After the last round the computer is in <TestMonitor>, for a tester to ask.
;;
;; Each test returns to A6 and has what failed in D6, 0 for nothing. The numbers in <BurnInState::PART> and what D6 is
;; then differ from test to test. After these there is <ComputerInfo>, which says what the computer has.

;; The bytes in the clock chip's memory for the tests, after the mark: words, but for the result.
.enum BurnInPlace
    ;; How many rounds to do after each reset. It stays, and <BurnInState::ROUNDS_LEFT> is counted.
    ROUNDS_LEFT = $CC
    ;; Which tests to do, a bit for each: bit 15 is for the first of <BurnInTests> from the end, <BurnInRom>.
    TESTS = $CE
    ;; Which tests have failed, with the same bits.
    FAILED = $D0
    ;; How many rounds have been done.
    ROUNDS = $D2
    ;; How many of them were without a failure.
    GOOD_ROUNDS = $D4
    ;; The round of the first failure, or 0.
    FIRST_FAILURE = $D6
    ;; The round of the last failure, and what failed in it: the test's number and its part's, and D6, a long.
    LAST_FAILURE = $D8
    PART = $DA
    RESULT = $DC
    ;; After the last one.
    END = $E0
.endenum

;; What is on the stack during the tests, as offsets from A7. The fields between <BurnInState::ROUNDS_LEFT> and
;; <BurnInState::PART> are the same as in <BurnInPlace>.
.enum BurnInState
    ;; Where a test returns to: a long.
    RETURN = 0
    ;; How many tests are left in this round: a word.
    TESTS_LEFT = 4
    ;; The test's bit of <BurnInState::TESTS>.
    TEST_BIT = 6
    ;; How many tests have failed in this round.
    FAILURES = 8
    ROUNDS_LEFT = $0A
    TESTS = $0C
    FAILED = $0E
    ROUNDS = $10
    GOOD_ROUNDS = $12
    FIRST_FAILURE = $14
    LAST_FAILURE = $16
    ;; The test and its part, a byte each, and D6.
    PART = $18
    RESULT = $1A
    ;; The address of the list of memory, at the end of it: for each block its start and its length, and -1 at the end.
    MEMORY = $1E
    ;; The address of this is the end of the stack, where the first block's test starts. The long at it is the same as
    ;; <BurnInState::MEMORY>, and no one reads it.
    MEMORY_END = $22
.endenum

;; The stack during the tests, before what <ReadBurnInPlaces> puts there.
BURN_IN_STACK = $0400

;; How many bits <BurnInState::TESTS> has.
BURN_IN_TESTS = 16

;; The bytes of the clock chip's memory.
CLOCK_MEMORY_BYTES = 256

;; What <TestClockMemory> writes there.
CLOCK_PATTERN = $A5

;; What <SendAndReceive> adds to its result for the printer port.
PRINTER_PORT_FAILED = $10

;; The vectors of the VIA's interrupts and the SCC's, levels 1 and 2.
Level1Vector = $64
Level2Vector = $68

;; The status registers of the tests that wait for these interrupts: 0 and 1 are the highest level that isn't taken.
TAKE_ALL = $2000
TAKE_LEVEL_2 = $2100

;; How many vertical blankings <TestViaTimers> waits for.
TIMED_FRAMES = 10

;; The VIA's interrupts that it counts: the vertical blanking, and both timers.
TIMED_INTERRUPTS = 1 << TIMER_1_BIT | 1 << TIMER_2_BIT | 1 << VERTICAL_BLANKING_BIT

;; The bit of timer 1 in <Via::INTERRUPT_FLAGS>.
TIMER_1_BIT = 6

;; Of <Via::AUXILIARY_CONTROL>: timer 1 starts again by itself. Without this it runs down once.
TIMER_1_REPEATS = $40

;; The bits of <IsmMode::ISM>.
ISM_BIT = 6

;; The parts of <Via::AUXILIARY_CONTROL> that are left as they are.
NOT_TIMERS = $1F

;; How often a loop looks for an interrupt before it gives up.
INTERRUPT_TRIES = $0F0000
SERIAL_INTERRUPT_TRIES = $050000

;; The bits where it sees them: of <ScsiRead::BUS>, and of <ScsiRead::STATE>.
RESET_SEEN = $80
BUSY_SEEN = $40
SELECT_SEEN = $02
ACKNOWLEDGE_SEEN = $01
ATTENTION_SEEN = $02

;; What D6 is without a SWIM.
NO_SWIM = -2

;; The phase lines' values, <Ism::WRITE_PHASE>, that <TestSwim> looks for a SWIM with: the first of three, as a negative
;; number for MOVEQ.
FIRST_PHASES = $F5 - $100

;; What <ComputerInfo> has, as offsets.
.enum ComputerField
    ;; Where these are from its start on, longs: <HardwareAddresses>, <MemoryInfo> and <ScreenInfo>. The next is 0.
    ADDRESSES = 0
    MEMORY = 4
    SCREEN = 8
    ;; What <HardwareFlags> gets: a word.
    HARDWARE = $10
    ;; The kind of computer, as in <BoxFlag>, and a number for its chips, bytes.
    BOX = $12
    CHIPS = $13
    ;; What <ROM85> has: a word.
    ROM_KIND = $14
    ;; A word that nothing here uses.
    WORD = $16
    ;; What <AddressFlags> gets: a bit for each of <HardwareAddresses> that the computer has.
    ADDRESS_FLAGS = $18
    ;; What <RomFlags> gets.
    ROM_FLAGS = $1C
    ;; Where <ClockLines> is.
    CLOCK_LINES = $28
    ;; How many bytes this has.
    SIZE = $40
.endenum

;; An entry of <BurnInTests>.
;; Parameters:
;;   routine = the test
.macro BurnInEntry routine
    .dbyt routine - BurnInTests
.endmacro

;; Finds memory, and does the tests that <BurnInPlace::TESTS> has, from bit 15 on, for as many rounds as
;; <BurnInPlace::ROUNDS_LEFT> has. Then it goes to <TestMonitor>, with no result, or without memory with 0 for one.
;; In: d7 = the flags (<MonitorFlag>)
.proc BurnIn
    lea [MemorySized,pc],a6
    jmp [SizeMemory].l
    MemorySized:
    tst.l d6
    beq.w StartMonitor

    ; The list of memory, at its end: one block, all of it.
    movea.w #BURN_IN_STACK,a7
    movea.l d6,a1
    move.l #$FFFFFFFF,-[a1]
    move.l d6,-[a1]
    clr.l -[a1]
    move.l a1,[a7]
    move.l [a7],-[a7]
    clr.w d7
    lea [NextRound,pc],a6
    jmp [ReadBurnInPlaces,pc]
    NextRound:
    clr.w [BurnInState::FAILURES,a7]
    subi.w #1,[BurnInState::ROUNDS_LEFT,a7]
    bmi.w AllDone
    addi.w #1,[BurnInState::ROUNDS,a7]
    move.w #BURN_IN_TESTS,[BurnInState::TESTS_LEFT,a7]
    move.w #$8000,[BurnInState::TEST_BIT,a7]
    SkipFirst:
    bra CheckTest
    NextTest:
    ror [BurnInState::TEST_BIT,a7]
    CheckTest:
    subi.w #1,[BurnInState::TESTS_LEFT,a7]
    bmi.w RoundDone
    rol [BurnInState::TESTS,a7]
    bcc NextTest
    moveq #0,d0
    move.w [BurnInState::TESTS_LEFT,a7],d0
    lsl.w #1,d0
    lea [BurnInTests,pc],a2
    move.w [0,a2,d0.w],d0
    lea [0,a2,d0.w],a2
    lea [TestDone,pc],a6
    jmp [a2]
    TestDone:
    tst.l d6
    beq NextTest
    lea [Unlocked,pc],a6
    jmp [UnlockSettings].l

    ; Notes the round of the failure, and the round of the first one.
    Unlocked:
    addi.w #1,[BurnInState::FAILURES,a7]
    move.w [BurnInState::ROUNDS,a7],[BurnInState::LAST_FAILURE,a7]
    move.w [BurnInState::FIRST_FAILURE,a7],d2
    bne NotFirst
    move.l #BurnInPlace::FIRST_FAILURE,d3
    move.w [BurnInState::ROUNDS,a7],[BurnInState::FIRST_FAILURE,a7]
    lea [BurnInState::FIRST_FAILURE].w,a1
    adda.l a7,a1
    bra NextResultByte
    NotFirst:
    move.l #BurnInPlace::LAST_FAILURE,d3
    lea [BurnInState::LAST_FAILURE].w,a1
    adda.l a7,a1
    NextResultByte:
    cmpi.b #BurnInPlace::END,d3
    beq KeepFailed
    move.b [a1]+,d2
    move.l d3,d1
    addi.b #1,d3
    lea [NextResultByte,pc],a6
    jmp [WriteClockByte,pc]
    KeepFailed:
    move.l #BurnInPlace::FAILED,d3
    move.w [BurnInState::FAILED,a7],d2
    or.w [BurnInState::TEST_BIT,a7],d2
    move.w d2,[BurnInState::FAILED,a7]
    lea [BurnInState::FAILED].w,a1
    adda.l a7,a1
    NextFailedByte:
    cmpi.b #BurnInPlace::ROUNDS,d3
    beq.w NextTest
    move.b [a1]+,d2
    move.l d3,d1
    addi.b #1,d3
    lea [NextFailedByte,pc],a6
    jmp [WriteClockByte,pc]

    ; The numbers are only kept after a round without a failure, and at the end.
    RoundDone:
    tst.w [BurnInState::FAILURES,a7]
    bne.w NextRound
    lea [UnlockedForRound,pc],a6
    jmp [UnlockSettings].l
    UnlockedForRound:
    addi.w #1,[BurnInState::GOOD_ROUNDS,a7]
    move.l #BurnInPlace::ROUNDS,d3
    lea [BurnInState::ROUNDS].w,a1
    adda.l a7,a1
    NextRoundByte:
    cmpi.b #BurnInPlace::FIRST_FAILURE,d3
    beq.w NextRound
    move.b [a1]+,d2
    move.l d3,d1
    addi.b #1,d3
    lea [NextRoundByte,pc],a6
    jmp [WriteClockByte,pc]
    AllDone:
    move.l #BurnInPlace::ROUNDS,d3
    lea [BurnInState::ROUNDS].w,a1
    adda.l a7,a1
    NextLastByte:
    cmpi.b #BurnInPlace::GOOD_ROUNDS,d3
    beq StartMonitor
    move.b [a1]+,d2
    move.l d3,d1
    addi.b #1,d3
    lea [NextLastByte,pc],a6
    jmp [WriteClockByte,pc]

    ; As <TestHardware::StartMonitor> does it.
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
    jmp [StartTestTimer].l
    TimerStarted:
    jmp [TestMonitor].l
.endproc

;; Puts the words of the clock chip's memory from <BurnInPlace::ROUNDS_LEFT> up to <BurnInPlace::LAST_FAILURE> on the
;; stack, as <BurnInState> has them.
;; In: a6 = where to return to, a7 = the address of <BurnInState::MEMORY> in it
;; Out: a7 = <BurnInState>, a5 = A6, d0-d5, a0, a3, a6 = changed
.proc ReadBurnInPlaces
    movea.l a6,a5
    move.l a7,d0
    subi.l #BurnInState::MEMORY - BurnInState::PART,d0
    movea.l d0,a7
    move.b #1,d4

    ; From the last byte on: the one to come first is a word's low one, which goes under the next word.
    move.l #BurnInPlace::PART - 1,d5
    NextByte:
    cmpi.b #BurnInPlace::ROUNDS_LEFT - 1,d5
    beq AllRead
    move.l d5,d1
    subi.b #1,d5
    lea [ByteRead,pc],a6
    jmp [ReadClockByte,pc]
    ByteRead:
    eori.b #1,d4
    beq LowByte
    move.b d2,-[a7] ; the stack goes down by a word for a byte
    bra NextByte
    LowByte:
    move.b d2,[-1,a7]
    bra NextByte
    AllRead:
    move.l a7,d0
    subi.l #BurnInState::ROUNDS_LEFT,d0
    movea.l d0,a7
    jmp [a5]
.endproc

;; The tests, from the one for bit 0 of <BurnInState::TESTS> on. Those for the first eight don't exist.
BurnInTests:
    .repeat 8
    BurnInEntry NoBurnInTest
    .endrepeat
    BurnInEntry BurnInDiskController
    BurnInEntry BurnInClock
    BurnInEntry NoBurnInTest
    BurnInEntry BurnInScsi
    BurnInEntry BurnInVia
    BurnInEntry BurnInSerial
    BurnInEntry BurnInMemory
    BurnInEntry BurnInRom

;; No test, for a bit without one.
;; In: a6 = where to return to
;; Out: d6 = 0
.proc NoBurnInTest
    moveq #0,d6
    jmp [a6]
.endproc

;; Test 1, the ROM: part 1 is <TestRomChips>, and part 2 <SumRom>.
;; In: a6 = where to return to, a7 = <BurnInState>
;; Out: d6 = what failed, also in <BurnInState::RESULT>: for part 2 the difference of the sums, d0-d5, a0-a2 = changed
.proc BurnInRom
    moveq #0,d6
    move.l a6,[a7]
    move.w #$0101,[BurnInState::PART,a7]
    lea [ChipsSummed,pc],a6
    jmp [TestRomChips].l
    ChipsSummed:
    tst.l d6
    bne Done
    move.w #$0102,[BurnInState::PART,a7]
    lea [Summed,pc],a6
    jmp [SumRom].l
    Summed:
    tst.l d6
    bne SumFailed
    clr.l [BurnInState::RESULT,a7]
    bra Done
    SumFailed:
    move.l d1,d6
    Done:
    move.l d6,[BurnInState::RESULT,a7]
    movea.l [a7],a6
    jmp [a6]
.endproc

;; Test 2, memory, with each block of the list at <BurnInState::MEMORY>: part 1 is <TestMemoryUp>, part 2
;; <TestMemoryBits>, and part 3 <TestDataLines>, whose result it only looks at after it has cleared
;; <BurnInState::RESULT>.
;; In: a6 = where to return to, a7 = <BurnInState>
;; Out: d6 = the data lines that failed, also in <BurnInState::RESULT>, d0-d5, a0-a4 = changed
.proc BurnInMemory
    moveq #0,d6
    move.l a6,[a7]
    move.w #$0201,[BurnInState::PART,a7]
    movea.l [BurnInState::MEMORY,a7],a3
    NextUp:
    tst.l [a3]
    bmi StartBits
    bsr.w GetTestBlock
    lea [UpTested,pc],a6
    jmp [TestMemoryUp].l
    UpTested:
    tst.l d6
    bne Done
    bra NextUp
    StartBits:
    move.w #$0202,[BurnInState::PART,a7]
    movea.l [BurnInState::MEMORY,a7],a3
    NextBits:
    tst.l [a3]
    bmi TestLines
    bsr.w GetTestBlock
    lea [BitsTested,pc],a6
    jmp [TestMemoryBits].l
    BitsTested:
    tst.l d6
    bne Done
    bra NextBits
    TestLines:
    move.w #$0203,[BurnInState::PART,a7]
    lea [LinesTested,pc],a6
    jmp [TestDataLines].l
    LinesTested:
    clr.l [BurnInState::RESULT,a7]
    Done:
    move.l d6,[BurnInState::RESULT,a7]
    movea.l [a7],a6
    jmp [a6]
.endproc

;; Gets a block from the list of memory, without the part that has the stack, which ends where
;; <BurnInState::MEMORY_END> is, and without the list itself, whose address <BurnInState::MEMORY> has. These places are
;; one call further from A7 here.
;; In: a3 = the block in the list, a7 = <BurnInState>, before the call
;; Out: a0 = its start, a1 = its end, a3 = the next block, d0 = changed
.proc GetTestBlock
    move.l [a3],d0
    cmp.l a7,d0
    bgt StartGood
    lea [BurnInState::MEMORY_END + 4].w,a0
    adda.l a7,a0
    tst.l [a3]+
    bra StartKnown
    StartGood:
    movea.l [a3]+,a0
    StartKnown:
    add.l [a3]+,d0
    cmp.l [BurnInState::MEMORY + 4,a7],d0
    bgt TooLong
    movea.l d0,a1
    bra Return
    TooLong:
    movea.l [BurnInState::MEMORY + 4,a7],a1
    Return:
    rts
.endproc

;; Test 3, the SCC: part 1 is <TestSerialRegisters>, part 2 <TestSerialTimer>, and part 3 <TestSerialPorts>.
;; In: a6 = where to return to, a7 = <BurnInState>
;; Out: d6 = what failed, whose low byte is also the first of <BurnInState::RESULT>, d0-d5, a0-a3 = changed
.proc BurnInSerial
    moveq #0,d6
    move.l a6,[a7]
    move.w #$0301,[BurnInState::PART,a7]
    lea [RegistersTested,pc],a6
    jmp [TestSerialRegisters,pc]
    RegistersTested:
    tst.l d6
    bne Done
    move.w #$0302,[BurnInState::PART,a7]
    lea [TimerTested,pc],a6
    jmp [TestSerialTimer,pc]
    TimerTested:
    tst.l d6
    bne Done
    move.w #$0303,[BurnInState::PART,a7]
    lea [Done,pc],a6
    jmp [TestSerialPorts,pc]
    Done:
    clr.l [BurnInState::RESULT,a7]
    move.b d6,[BurnInState::RESULT,a7]
    movea.l [a7],a6
    jmp [a6]
.endproc

;; Test 4, the VIA: <TestViaTimers>.
;; In: a6 = where to return to, a7 = <BurnInState>
;; Out: d6 = what failed, whose low byte is also the first of <BurnInState::RESULT>, d0-d5, a0, a2 = changed
.proc BurnInVia
    moveq #0,d6
    move.l a6,[a7]
    move.w #$0401,[BurnInState::PART,a7]
    lea [Done,pc],a6
    jmp [TestViaTimers,pc]
    Done:
    clr.l [BurnInState::RESULT,a7]
    move.b d6,[BurnInState::RESULT,a7]
    movea.l [a7],a6
    jmp [a6]
.endproc

;; Test 5, the SCSI chip: <TestScsiLines>.
;; In: a6 = where to return to, a7 = <BurnInState>
;; Out: d6 = what failed, whose low byte is also the first of <BurnInState::RESULT>, d0-d1, a0-a1 = changed
.proc BurnInScsi
    moveq #0,d6
    move.l a6,[a7]
    move.w #$0501,[BurnInState::PART,a7]
    lea [Done,pc],a6
    jmp [TestScsiLines,pc]
    Done:
    clr.l [BurnInState::RESULT,a7]
    move.b d6,[BurnInState::RESULT,a7]
    movea.l [a7],a6
    jmp [a6]
.endproc

;; Test 7, the clock chip's memory: <TestClockMemory>.
;; In: a6 = where to return to, a7 = <BurnInState>
;; Out: d6 = what failed, also in <BurnInState::RESULT>, d0-d5, a0, a2-a3, a5 = changed
.proc BurnInClock
    moveq #0,d6
    move.l a6,[a7]
    move.w #$0701,[BurnInState::PART,a7]
    lea [Done,pc],a6
    jmp [TestClockMemory,pc]
    Done:
    clr.l [BurnInState::RESULT,a7]
    move.l d6,[BurnInState::RESULT,a7]
    movea.l [a7],a6
    jmp [a6]
.endproc

;; Test 8, the disk controller: <TestSwim>.
;; In: a6 = where to return to, a7 = <BurnInState>
;; Out: d6 = what failed, also in <BurnInState::RESULT>, d0-d4, a0-a2, a5 = changed
.proc BurnInDiskController
    moveq #0,d6
    move.l a6,[a7]
    move.w #$0801,[BurnInState::PART,a7]
    lea [Done,pc],a6
    jmp [TestSwim,pc]
    Done:
    clr.l [BurnInState::RESULT,a7]
    move.l d6,[BurnInState::RESULT,a7]
    movea.l [a7],a6
    jmp [a6]
.endproc

;; What the clock chip's memory has for the tests.
BurnInMark:
    .byte "chin"

;; Resets the SCC.
;; Out: a0-a1 = the modem port, to write and to read, d0, d2, a2 = changed
;; Keeps: d1, d3-d7, a3-a7
.proc ResetSerial
    movea.l #ViaBase,a0 ; nothing uses this
    movea.l #SccWriteBase,a0
    movea.l #SccReadBase,a1
    addq.w #SCC_CHANNEL_A,a0
    addq.w #SCC_CHANNEL_A,a1
    lea [ResetSettings,pc],a2
    bsr WriteSerialSettings
    rts
.endproc

;; Resets the SCC, and turns the interrupts of both its ports off, but for those of the DCD inputs.
;; Out: a0-a1 = the printer port, to write and to read, d0, d2, a2 = changed
;; Keeps: d1, d3-d7, a3-a7
.proc QuietSerial
    bsr ResetSerial
    lea [QuietSettings,pc],a2
    bsr WriteSerialSettings
    subq.w #SCC_CHANNEL_A,a0
    subq.w #SCC_CHANNEL_A,a1
    lea [QuietSettings,pc],a2
    bsr WriteSerialSettings
    rts
.endproc

;; Writes settings to the SCC.
;; In: a0-a1 = the port, to write and to read, a2 = the settings: how many bytes less one, a word, and the bytes
;; Out: a2 = after them, d0 = the low word is -1, d2 = changed
;; Keeps: d1, d3-d7, a0-a1, a3-a7
.proc WriteSerialSettings
    move.w [a2]+,d0
    move.b [a1],d2 ; the next byte is for register 0
    NextByte:
    move.w [a7],[a7] ; gives the chip time
    move.b [a2]+,[a0]
    dbf d0,NextByte
    rts
.endproc

;; Sends 255 bytes, from $FE down to 0, through a port that is set to receive what it sends.
;; In: a0-a1 = the port, to write and to read
;; Out: d6 = 0, 1 if it can't send, 2 if a byte isn't sent, 3 if none comes, 4 if it is another one, or 5 if it has an
;;   error, zero = set for 0, d0-d3 = changed
;; Keeps: d4-d5, d7, a0-a7
.proc SendAndReceive
    ; How long it waits first is what memory has at $1A00, probably by a mistake for the number.
    move.w [$1A00].w,d0
    WaitFirst:
    dbf d0,WaitFirst
    tst.b [SCC_DATA,a1]
    move.w #$FE,d1
    NextByte:
    moveq #-1,d3
    moveq #0,d6
    move.b #SCC_FORGET_ERRORS,[a0]
    move.b [a7],[a7]
    WaitReady:
    btst #SCC_SEND_READY_BIT,[a1]
    bne Send
    dbf d3,WaitReady
    moveq #1,d6
    bra Return
    Send:
    move.b d1,[SCC_DATA,a0]
    moveq #-1,d3

    ; Bit 0 of read register 1.
    WaitSent:
    move.b #SCC_BYTE_STATUS,[a0]
    move.w [a7],[a7]
    btst #0,[a1]
    bne Sent
    dbf d3,WaitSent
    moveq #2,d6
    bra Return
    Sent:
    move.w #$FFFF,d3
    WaitReceived:
    btst #SCC_RECEIVED_BIT,[a1]
    bne Received
    dbf d3,WaitReceived
    moveq #3,d6
    bra Return
    Received:
    move.b [SCC_DATA,a1],d2
    cmp.b d1,d2
    beq SameByte
    moveq #4,d6
    bra Return
    SameByte:
    move.b #SCC_BYTE_STATUS,[a0]
    move.w [a7],[a7]
    move.b [a1],d2
    andi.b #$70,d2 ; the errors: framing, overrun and parity
    beq ByteDone
    moveq #5,d6
    bra Return
    ByteDone:
    dbf d1,NextByte
    Return:
    rts
.endproc

;; Has each port of the SCC receive what it sends, at 9600 baud.
;; In: a6 = where to return to
;; Out: d6 = 0, or the error, as <SendAndReceive> gives it, with <PRINTER_PORT_FAILED> added for that port, d0-d3, a0-a2
;;   = changed
.proc TestSerialPorts
    move sr,-[a7]
    move #INTERRUPTS_OFF,sr
    bsr.w ResetSerial
    lea [AsynchronousSettings,pc],a2
    bsr.w WriteSerialSettings
    lea [LoopSettings,pc],a2
    bsr.w WriteSerialSettings
    bsr.w SendAndReceive
    bne Done

    ; The printer port. The settings reset both.
    bsr.w ResetSerial
    subq.w #SCC_CHANNEL_A,a1
    subq.w #SCC_CHANNEL_A,a0
    lea [AsynchronousSettings,pc],a2
    bsr.w WriteSerialSettings
    lea [LoopSettings,pc],a2
    bsr.w WriteSerialSettings
    bsr.w SendAndReceive
    beq Done
    addi.w #PRINTER_PORT_FAILED,d6
    Done:
    bsr.w QuietSerial
    move [a7]+,sr
    jmp [a6]
.endproc

;; Writes 256 numbers to a register of the SCC and reads each back, then writes what was there before. With a mask whose
;; bit 0 is clear all the numbers are 0.
;; In: a0-a1 = the port, to write and to read, d2 = the register, d3 = the bits that it keeps
;; Out: d6 = 0, or 1 if a number has changed, zero = set for 0, d0-d1, d4-d5 = changed
;; Keeps: d2-d3, d7, a0-a7
.proc TestSerialRegister
    moveq #0,d6
    move.w #$FF,d1
    clr.w d4
    move.b [a1],d0
    move.w [a7],[a7]
    move.b d2,[a0]
    move.w [a7],[a7]
    move.b [a1],d5
    move.w [a7],[a7]
    NextNumber:
    move.b d2,[a0]
    move.w [a7],[a7]
    and.b d3,d4
    move.b d4,[a0]
    move.w [a7],[a7]
    move.b d2,[a0]
    move.w [a7],[a7]
    move.b [a1],d0
    and.b d3,d0
    cmp.b d4,d0
    bne Failed
    addq.w #1,d4
    dbf d1,NextNumber
    bra PutBack
    Failed:
    moveq #1,d6
    PutBack:
    move.b d2,[a0]
    move.w [a7],[a7]
    move.b d5,[a0]
    tst.w d6
    rts
.endproc

;; Tests the registers that can be read back: the interrupt's vector, the speed, and which changes interrupt.
;; In: a6 = where to return to
;; Out: d6 = 0, or 1 if one failed, d0-d5, a0-a2 = changed
.proc TestSerialRegisters
    bsr.w ResetSerial
    lea [ModemRegisters,pc],a2
    NextModem:
    move.b [a2],d2
    bmi StartPrinter
    move.b [1,a2],d3
    addq.w #2,a2
    bsr TestSerialRegister
    bne Done
    bra NextModem
    StartPrinter:
    lea [PrinterRegisters,pc],a2
    subq.w #SCC_CHANNEL_A,a0
    subq.w #SCC_CHANNEL_A,a1
    NextPrinter:
    move.b [a2],d2
    bpl TestPrinter
    bra Done
    TestPrinter:
    move.b [1,a2],d3
    addq.w #2,a2
    bsr TestSerialRegister
    bne Done
    bra NextPrinter
    Done:
    bsr.w QuietSerial
    jmp [a6]
.endproc

;; Has the modem port's clock for its speed interrupt each time that it is at 0, and looks at the time between two
;; interrupts.
;; In: a6 = where to return to
;; Out: d6 = 0, 1 or 2 if there isn't a first or a second interrupt, 3 if the second is late, or 4 if it is early,
;;   d0-d3, a0-a3 = changed
.proc TestSerialTimer
    move sr,-[a7]
    move #INTERRUPTS_OFF,sr
    movea.w #Level2Vector,a3
    move.l [a3],-[a7]
    lea [CountSerialInterrupt,pc],a0
    move.l a0,[a3]
    bsr.w ResetSerial
    lea [TimerSettings,pc],a2
    bsr.w WriteSerialSettings
    moveq #1,d6
    moveq #-1,d1
    move.l #SERIAL_INTERRUPT_TRIES,d0
    move #TAKE_LEVEL_2,sr
    WaitFirst:
    tst.w d1
    beq WaitSecond
    subq.l #1,d0
    bne WaitFirst
    bra Done
    WaitSecond:
    tst.w d1
    bne BothCame
    subq.l #1,d0
    bne WaitSecond
    moveq #2,d6
    bra Done

    ; Counted in <TestSerialTimer::WaitSecond>'s rounds.
    BothCame:
    move #INTERRUPTS_OFF,sr
    sub.l d2,d3
    moveq #3,d6
    cmpi.l #$010000,d3
    bgt Done
    moveq #4,d6
    cmpi.l #$0100,d3
    blt Done
    moveq #0,d6
    Done:
    bsr.w ResetSerial
    move #INTERRUPTS_OFF,sr
    movea.w #Level2Vector,a3
    move.l [a7]+,[a3]
    move [a7]+,sr
    jmp [a6]
.endproc

;; The interrupt's routine for <TestSerialTimer>.
;; In: d0 = the rounds that are left, d1 = -1 at the first interrupt, a word
;; Out: d2 = D0, d3 = D0 at the first interrupt, d1 = one more, a0 = the SCC to write
;; Keeps: d0, d4-d7, a1-a7
.proc CountSerialInterrupt
    movea.l #SccWriteBase,a0
    move.b #SCC_RESET_STATUS,[SCC_CHANNEL_A,a0]
    move.b #SCC_RESET_STATUS,[a0]
    move.l d0,d2
    tst.w d1
    bpl Counted
    move.l d2,d3
    Counted:
    addq.w #1,d1

    ; Reading the VIA has no use here.
    move.l a0,-[a7]
    lea [ViaBase].l,a0
    tst.b [Via::INTERRUPT_ENABLE,a0]
    tst.b [Via::INTERRUPT_FLAGS,a0]
    movea.l [a7]+,a0
    rte
.endproc

;; Settings for <WriteSerialSettings>, each a register's number and its value. These are for sending at 9600 baud, 8
;; bits, with two stop bits and a clock of 16 times that.
AsynchronousSettings:
    .dbyt 18 - 1
    .byte 9, $00, 4, $4C, 11, $50, 15, $00, 12, $0A, 13, $00, 14, $01, 3, $C1, 5, $6A

;; Resets the chip.
ResetSettings:
    .dbyt 2 - 1
    .byte 9, $C0

;; Turns the interrupts off, but for that of the DCD input, which the mouse used before the Macintosh SE, and allows the
;; chip to interrupt.
QuietSettings:
    .dbyt 8 - 1
    .byte 15, $08, 1, $01, 0, $10, 9, $08

;; Has the port receive what it sends.
LoopSettings:
    .dbyt 4 - 1
    .byte 14, $11, 5, $68

;; Has the clock for the speed interrupt at 0, from 255 * 256 + 255 on.
TimerSettings:
    .dbyt 14 - 1
    .byte 9, $0A, 12, $FF, 13, $FF, 14, $03, 15, $02, 0, $10, 1, $01

;; The modem port's registers for <TestSerialRegister>, each with the bits that it keeps, to a negative number.
ModemRegisters:
    .byte 2, $FF, 12, $FF, 13, $FF, 15, $FA, $FF, $FF

;; The printer port's. Its register 2 gives the reason of an interrupt with the vector, so that none of it counts.
PrinterRegisters:
    .byte 2, $00, 12, $FF, 13, $FF, 15, $FA, $FF, $FF

;; Counts the interrupts of the VIA's timers during 10 vertical blankings, first with timer 1 repeating and then with
;; each running down once.
;; In: a6 = where to return to
;; Out: d6 = 0, or a number for what failed, d0, d2-d5, a0, a2 = changed. Interrupts up to level 3 are held
.proc TestViaTimers
    movea.w #Level1Vector,a2
    move.l [a2],-[a7]
    lea [CountViaInterrupts,pc],a0
    move.l a0,[a2]
    moveq #0,d6
    movea.l #ViaBase,a0
    andi.b #NOT_TIMERS,[Via::AUXILIARY_CONTROL,a0]
    ori.b #TIMER_1_REPEATS,[Via::AUXILIARY_CONTROL,a0]
    move.b #TIMED_INTERRUPTS,[Via::INTERRUPT_FLAGS,a0]
    move.b #$80 | TIMED_INTERRUPTS,[Via::INTERRUPT_ENABLE,a0]
    moveq #0,d3
    moveq #0,d4
    moveq #0,d5
    move.b #$FF,[Via::TIMER_1_LOW,a0]
    move.b #$FF,[Via::TIMER_2_LOW,a0]
    move.b #2,[Via::TIMER_1_HIGH,a0]
    move.b #$3F,[Via::TIMER_2_HIGH,a0]
    move.l #INTERRUPT_TRIES,d0
    move #TAKE_ALL,sr
    WaitFrames:
    cmpi.w #TIMED_FRAMES,d3
    beq FramesDone
    subq.l #1,d0
    bne WaitFrames
    FramesDone:
    move #INTERRUPTS_OFF,sr

    ; 1 and 2: not as many vertical blankings.
    moveq #1,d6
    tst.w d3
    beq.w Done
    moveq #2,d6
    cmpi.w #TIMED_FRAMES,d3
    bne.w Done

    ; 3 to 5: timer 1 has run down about 169 times then.
    moveq #3,d6
    tst.w d4
    beq.w Done
    moveq #4,d6
    cmpi.w #$80,d4
    bmi.w Done
    moveq #5,d6
    cmpi.w #$D0,d4
    bpl.w Done

    ; 6 and 7: timer 2 runs down once.
    moveq #6,d6
    tst.w d5
    beq.w Done
    moveq #7,d6
    cmpi.w #1,d5
    bne.w Done

    ; 8 and 9: a timer's low byte is 0 each of 65,536 times.
    moveq #8,d6
    moveq #-1,d0
    WaitTimer1:
    tst.b [Via::TIMER_1_LOW,a0]
    dbne d0,WaitTimer1
    beq.w Done
    moveq #9,d6
    moveq #-1,d0
    WaitTimer2:
    tst.b [Via::TIMER_2_LOW,a0]
    dbne d0,WaitTimer2
    beq Done

    ; Now without repeating.
    andi.b #NOT_TIMERS,[Via::AUXILIARY_CONTROL,a0]
    move.b #TIMED_INTERRUPTS,[Via::INTERRUPT_FLAGS,a0]
    move.b #$80 | TIMED_INTERRUPTS,[Via::INTERRUPT_ENABLE,a0]
    moveq #0,d3
    moveq #0,d4
    moveq #0,d5
    move.b #$FF,[Via::TIMER_1_LOW,a0]
    move.b #$FF,[Via::TIMER_2_LOW,a0]
    move.b #4,[Via::TIMER_1_HIGH,a0]
    move.b #$1F,[Via::TIMER_2_HIGH,a0]
    move.l #INTERRUPT_TRIES,d0
    move #TAKE_ALL,sr
    WaitFramesAgain:
    cmpi.w #TIMED_FRAMES,d3
    beq FramesDoneAgain
    subq.l #1,d0
    bne WaitFramesAgain

    ; 10: no vertical blanking.
    FramesDoneAgain:
    move #INTERRUPTS_OFF,sr
    moveq #$0A,d6
    tst.w d3
    beq Done

    ; 11 and 12: timer 1 runs down once.
    moveq #$0B,d6
    tst.w d4
    beq Done
    moveq #$0C,d6
    cmpi.w #1,d4
    bne Done

    ; 13 and 14: timer 2 does too.
    moveq #$0D,d6
    tst.w d5
    beq Done
    moveq #$0E,d6
    cmpi.w #1,d5
    bne Done

    ; 15: its low byte is 0 each of 65,536 times.
    moveq #$0F,d6
    moveq #-1,d0
    WaitTimer2Again:
    tst.b [Via::TIMER_2_LOW,a0]
    dbne d0,WaitTimer2Again
    beq Done
    clr.w d6
    Done:
    move #INTERRUPTS_OFF,sr
    movea.l #ViaBase,a0
    move.b #1 << TIMER_1_BIT | 1 << TIMER_2_BIT,[Via::INTERRUPT_ENABLE,a0]
    move #$2000 | INTERRUPTS_HELD,sr
    movea.w #Level1Vector,a2
    move.l [a7]+,[a2]
    jmp [a6]
.endproc

;; The interrupt's routine for <TestViaTimers>.
;; In: d3-d5 = the interrupts of the vertical blanking, timer 1 and timer 2, words
;; Out: d3-d5 = with these, d2 = <Via::INTERRUPT_FLAGS>, a0 = the VIA
;; Keeps: d0-d1, d6-d7, a1-a7
.proc CountViaInterrupts
    movea.l #ViaBase,a0
    move.b [Via::INTERRUPT_FLAGS,a0],d2
    move.b d2,[Via::INTERRUPT_FLAGS,a0]
    btst #VERTICAL_BLANKING_BIT,d2
    beq NoFrame
    addq.w #1,d3
    NoFrame:
    btst #TIMER_1_BIT,d2
    beq NoTimer1
    addq.w #1,d4
    NoTimer1:
    btst #TIMER_2_BIT,d2
    beq Return
    addq.w #1,d5
    Return:
    rte
.endproc

;; Sets the lines of the SCSI bus one after the other, and looks whether the chip has them and the bus too. The bus gets
;; a reset, and at the end the line for attention stays on.
;; In: a6 = where to return to
;; Out: d6 = 0, or a number for what failed, d0-d1, a0-a1 = changed
.proc TestScsiLines
    lea [$5FF000].l,a0
    movea.l a0,a1
    addq.l #1,a1
    move.b #RESET_ON,[ScsiWrite::COMMAND,a1]
    moveq #0,d0
    move.b d0,[ScsiWrite::COMMAND,a1]
    tst.b [ScsiRead::RESET_INTERRUPT,a0]

    ; 1 and 2: reset.
    moveq #1,d6
    move.b #RESET_ON,[ScsiWrite::COMMAND,a1]
    move.b [ScsiRead::COMMAND,a0],d1
    cmpi.b #RESET_ON,d1
    bne.w Return
    addq.w #1,d6
    move.b [ScsiRead::BUS,a0],d1
    andi.b #RESET_SEEN,d1
    cmpi.b #RESET_SEEN,d1
    bne.w Return
    clr.b [ScsiWrite::COMMAND,a1]

    ; 3 and 4: acknowledge.
    addq.w #1,d6
    move.l a0,-[a7]
    lea [ViaBase].l,a0
    tst.b [Via::INTERRUPT_ENABLE,a0]
    tst.b [Via::INTERRUPT_FLAGS,a0]
    movea.l [a7]+,a0
    move.b #ACKNOWLEDGE_ON,[ScsiWrite::COMMAND,a1]
    move.b [ScsiRead::COMMAND,a0],d1
    cmpi.b #ACKNOWLEDGE_ON,d1
    bne Return
    addq.w #1,d6
    move.b [ScsiRead::STATE,a0],d1
    andi.b #ACKNOWLEDGE_SEEN,d1
    cmpi.b #ACKNOWLEDGE_SEEN,d1
    bne Return

    ; 5 and 6: busy.
    addq.w #1,d6
    move.b #BUSY_ON,[ScsiWrite::COMMAND,a1]
    move.b [ScsiRead::COMMAND,a0],d1
    cmpi.b #BUSY_ON,d1
    bne Return
    addq.w #1,d6
    move.b [ScsiRead::BUS,a0],d1
    andi.b #BUSY_SEEN,d1
    cmpi.b #BUSY_SEEN,d1
    bne Return

    ; 7 and 8: select.
    addq.w #1,d6
    move.b #SELECT_ON,[ScsiWrite::COMMAND,a1]
    move.b [ScsiRead::COMMAND,a0],d1
    cmpi.b #SELECT_ON,d1
    bne Return
    addq.w #1,d6
    move.b [ScsiRead::BUS,a0],d1
    andi.b #SELECT_SEEN,d1
    cmpi.b #SELECT_SEEN,d1
    bne Return

    ; 9 and 10: attention.
    addq.w #1,d6
    move.b #ATTENTION_ON,[ScsiWrite::COMMAND,a1]
    move.b [ScsiRead::COMMAND,a0],d1
    cmpi.b #ATTENTION_ON,d1
    bne Return
    addq.w #1,d6
    move.b [ScsiRead::STATE,a0],d1
    andi.b #ATTENTION_SEEN,d1
    cmpi.b #ATTENTION_SEEN,d1
    bne Return
    moveq #0,d6
    Return:
    jmp [a6]
.endproc

;; Writes a number to each byte of the clock chip's memory, looks whether it is there, and then puts back what was
;; there.
;; In: a6 = where to return to
;; Out: d6 = 0, or the byte's place, the number, and what was there instead, the low three bytes, d0-d5, a0, a2-a3,
;;   a5-a6 = changed
.proc TestClockMemory
    movea.l a6,a2

    ; Keeps all of it on the stack, a word for each byte.
    moveq #0,d5
    NextToKeep:
    cmpi.w #CLOCK_MEMORY_BYTES,d5
    beq AllKept
    move.l d5,d1
    addi.w #1,d5
    lea [Kept,pc],a6
    jmp [ReadClockByte,pc]
    Kept:
    move.b d2,-[a7]
    bra NextToKeep
    AllKept:
    lea [Unlocked,pc],a6
    jmp [UnlockSettings].l
    Unlocked:
    move.b #CLOCK_PATTERN,d2

    ; D5 has the number and how many there are less one. For more of them, each is the one before turned right.
    move.l #CLOCK_PATTERN << 16 | 1 - 1,d5
    NextPattern:
    swap d5
    moveq #0,d6
    NextByte:
    cmpi.w #CLOCK_MEMORY_BYTES,d6
    beq PatternDone
    move.l d6,d1
    lea [Written,pc],a6
    jmp [WriteClockByte,pc]
    Written:
    move.l d6,d1
    lea [ReadBack,pc],a6
    jmp [ReadClockByte,pc]
    ReadBack:
    addi.w #1,d6
    cmp.b d2,d5
    beq NextByte
    subi.b #1,d6
    rol.w #8,d6
    move.b d5,d6
    rol.l #8,d6
    move.b d2,d6
    bra PutBack
    PatternDone:
    ror.b #1,d5
    move.b d5,d2
    swap d5
    dbf d5,NextPattern
    moveq #0,d6
    PutBack:
    move.l #CLOCK_MEMORY_BYTES - 1,d5
    NextToPutBack:
    move.b [a7]+,d2
    move.l d5,d1
    lea [BytePutBack,pc],a6
    jmp [WriteClockByte,pc]
    BytePutBack:
    subi.w #1,d5
    bpl NextToPutBack
    jmp [a2]
.endproc

;; Makes the SWIM an <Ism>, as <FindSwim> does it, and tests its registers. What these had is put back, but for the
;; phase lines, and the chip is an IWM again at the end.
;; In: a6 = where to return to
;; Out: d6 = 0, <NO_SWIM>, or for a register that failed: 256 times a number for the test, with the register added, in
;;   the high word, and what it should have had in the low one, d0-d4, a0-a2, a5 = changed. In test 8's low word bit 8
;;   is set too, as D3 has it from test 3.
.proc TestSwim
    move sr,-[a7]
    ori #INTERRUPTS_HELD,sr
    lea [IwmBase].l,a0
    lea [ViaBase].l,a2
    adda.w #Via::BUFFER_A,a2
    tst.b [Iwm::INTERNAL,a0]
    tst.b [Iwm::Q7_OFF,a0]
    tst.b [Iwm::MOTOR_OFF,a0]
    tst.b [Iwm::Q6_ON,a0]

    ; The mode register four times, with <IsmMode::ISM>'s bit 1, 0, 1 and 1.
    moveq #$5F,d0
    move.b d0,[Iwm::Q7_ON,a0]
    move.b #$1F,[Iwm::Q7_ON,a0]
    move.b d0,[Iwm::Q7_ON,a0]
    move.b d0,[Iwm::Q7_ON,a0]

    ; Is this a SWIM? The phase lines' register then keeps three values.
    moveq #FIRST_PHASES,d0
    move.b d0,[Ism::WRITE_PHASE,a0]
    cmp.b [Ism::READ_PHASE,a0],d0
    bne.w NoSwim
    moveq #FIRST_PHASES + 1,d0
    move.b d0,[Ism::WRITE_PHASE,a0]
    cmp.b [Ism::READ_PHASE,a0],d0
    bne.w NoSwim
    moveq #FIRST_PHASES + 2,d0
    move.b d0,[Ism::WRITE_PHASE,a0]
    cmp.b [Ism::READ_PHASE,a0],d0
    bne.w NoSwim
    bra.w IsSwim
    NoSwim:
    moveq #NO_SWIM,d6
    bra.w Done

    ; 1: 16 values of the phase lines.
    IsSwim:
    moveq #0,d6
    lea [PhaseValues,pc],a1
    move.w #$0F,d1
    NextPhases:
    move.b [0,a1,d1.w],[Ism::WRITE_PHASE,a0]
    move.b [Ism::READ_PHASE,a0],d0
    cmp.b [0,a1,d1.w],d0
    bne.w PhasesFailed
    dbf d1,NextPhases

    ; Keeps the setup and the parameters, whose reading starts at the first again when the mode's bits are cleared. A2
    ; is the VIA's port A here, whose copying to itself gives the chip time.
    link a4,#-ISM_PARAMETERS
    move.b [Ism::READ_SETUP,a0],d4
    clr.b [Ism::WRITE_SETUP,a0]
    move.b #$38,[Ism::CLEAR_MODE,a0]
    move.w #$0F,d1
    NextToKeep:
    move.b [a2],[a2]
    move.b [Ism::READ_PARAMETER,a0],[0,a7,d1.w]
    dbf d1,NextToKeep

    ; 2: 16 values in the parameters. They are written five times, and read once.
    lea [ParameterValues,pc],a1
    move.w #4,d2
    WriteAgain:
    move.b #$38,[Ism::CLEAR_MODE,a0]
    move.w #$0F,d1
    moveq #0,d0
    NextParameter:
    move.b [a2],[a2]
    move.b [0,a1,d1.w],[Ism::WRITE_PARAMETER,a0]
    dbf d1,NextParameter
    dbf d2,WriteAgain
    lea [ParametersRead,pc],a1
    move.b #$38,[Ism::CLEAR_MODE,a0]
    moveq #0,d0
    moveq #0,d2
    move.w #$0F,d1
    move.b [a2],[a2] ; the first one gets more time
    NextToCompare:
    move.b [a2],[a2]
    move.b [Ism::READ_PARAMETER,a0],d0
    cmp.b [0,a1,d1.w],d0
    bne.w ValueFailed
    dbne d1,NextToCompare

    ; 3: one bit in all the parameters, each of the eight.
    moveq #0,d0
    moveq #7,d2
    moveq #1,d3
    NextBit:
    move.b #$38,[Ism::CLEAR_MODE,a0]
    move.w #$0F,d1
    NextWithBit:
    move.b [a2],[a2]
    move.b d3,[Ism::WRITE_PARAMETER,a0]
    dbf d1,NextWithBit
    move.b #$38,[Ism::CLEAR_MODE,a0]
    move.w #$0F,d1
    NextBitToCompare:
    move.b [a2],[a2]
    move.b [Ism::READ_PARAMETER,a0],d0
    cmp.b d3,d0
    bne.w BitFailed
    dbf d1,NextBitToCompare
    rol.w #1,d3
    dbf d2,NextBit

    ; 4: each number in all the parameters.
    moveq #0,d0
    move.l #$FF,d2
    NextNumber:
    move.b #$38,[Ism::CLEAR_MODE,a0]
    move.w #$0F,d1
    NextWithNumber:
    move.b [a2],[a2]
    move.b d2,[Ism::WRITE_PARAMETER,a0]
    dbf d1,NextWithNumber
    move.b #$38,[Ism::CLEAR_MODE,a0]
    move.w #$0F,d1
    NextNumberToCompare:
    move.b [a2],[a2]
    move.b [Ism::READ_PARAMETER,a0],d0
    cmp.b d2,d0
    bne.w NumberFailed
    dbf d1,NextNumberToCompare
    dbf d2,NextNumber

    ; 5: each bit in the setup.
    lea [ParametersBack,pc],a5
    jmp [PutParametersBack,pc]
    ParametersBack:
    move.b [Ism::READ_SETUP,a0],d3
    move.w #7,d1
    moveq #1,d2
    NextSetupBit:
    move.b d2,[Ism::WRITE_SETUP,a0]
    move.b [Ism::READ_SETUP,a0],d0
    cmp.b d2,d0
    bne.w SetupFailed
    rol.w #1,d2
    dbf d1,NextSetupBit
    move.b d3,[Ism::WRITE_SETUP,a0]

    ; 6 and 7: each bit of the mode, cleared and set, but for <IsmMode::ISM>'s, which has to stay.
    move.b [Ism::READ_MODE,a0],d3
    move.w #7,d1
    move.b #$BF,[Ism::CLEAR_MODE,a0]
    move.b [Ism::READ_MODE,a0],d0
    andi.b #$BF,d0
    bne.w ModeNotClear
    NextModeBit:
    moveq #0,d2
    bset d1,d2
    move.b d2,[Ism::SET_MODE,a0]
    move.b [Ism::READ_MODE,a0],d0
    btst d1,d0
    beq.w ModeNotSet
    cmpi.b #ISM_BIT,d1
    beq ModeBitDone
    move.b d2,[Ism::CLEAR_MODE,a0]
    move.b [Ism::READ_MODE,a0],d0
    andi.b #$BF,d0
    bne.w ModeNotClear
    ModeBitDone:
    dbf d1,NextModeBit
    jmp [PutModeBack,pc]

    ;; Puts the parameters and the setup back.
    ;; In: a5 = where to return to, d4 = the setup, a4 and the stack as <TestSwim> has them
    PutParametersBack:
    move.b #$38,[Ism::CLEAR_MODE,a0]
    move.w #$0F,d1
    NextToPutBack:
    move.b [a2],[a2]
    move.b [0,a7,d1.w],[Ism::WRITE_PARAMETER,a0]
    dbf d1,NextToPutBack
    move.b d4,[Ism::WRITE_SETUP,a0]
    unlk a4
    jmp [a5]
    PhasesFailed:
    move.b [Ism::READ_PHASE,a0],d6
    ori.w #$0100,d6
    swap d6
    or.b [0,a1,d1.w],d6
    bra.w MakeIwm
    ValueFailed:
    move.b [0,a1,d1.w],d2
    move.b d0,d6
    ori.w #$0200,d6
    swap d6
    or.w d2,d6
    lea [MakeIwm,pc],a5
    jmp [PutParametersBack,pc]
    BitFailed:
    move.b d0,d6
    ori.w #$0300,d6
    swap d6
    or.w d3,d6
    lea [MakeIwm,pc],a5
    jmp [PutParametersBack,pc]
    NumberFailed:
    move.b d0,d6
    ori.w #$0400,d6
    swap d6
    or.w d2,d6
    lea [MakeIwm,pc],a5
    jmp [PutParametersBack,pc]
    SetupFailed:
    move.b d0,d6
    ori.w #$0500,d6
    swap d6
    or.w d2,d6
    move.b d3,[Ism::WRITE_SETUP,a0]
    jmp [MakeIwm,pc]
    ModeNotClear:
    move.b d0,d6
    ori.w #$0600,d6
    swap d6
    ori.w #0,d6
    jmp [PutModeBack,pc]
    ModeNotSet:
    move.b d0,d6
    ori.w #$0700,d6
    swap d6
    or.w d2,d6
    jmp [PutModeBack,pc]
    ModeNotBack:
    move.b [Ism::READ_MODE,a0],d6
    ori.w #$0800,d6
    swap d6
    or.w d3,d6
    jmp [MakeIwm,pc]

    ; Sets the mode's bits that were set. 8: they aren't as before then.
    PutModeBack:
    move.w #7,d1
    NextModeBack:
    moveq #0,d2
    btst d1,d3
    beq ModeBitBack
    bset d1,d2
    move.b d2,[Ism::SET_MODE,a0]
    ModeBitBack:
    dbf d1,NextModeBack
    cmp.b [Ism::READ_MODE,a0],d3
    bne ModeNotBack

    ; Clears the mode's high bits, <IsmMode::ISM> with them.
    MakeIwm:
    move.b #$F8,[Ism::CLEAR_MODE,a0]
    Done:
    tst.b [Iwm::Q7_OFF,a0]
    tst.b [Iwm::Q6_OFF,a0]
    move [a7]+,sr
    jmp [a6]

    ;; The phase lines' values, from the last one on.
    PhaseValues:
    .byte $F0, $F1, $F2, $F3, $F4, $F5, $F6, $F7, $F8, $F9, $FA, $FB, $FC, $FD, $FE, $FF

    ;; The parameters' values, from the last one on, and then what they are compared with: for the fifteenth without
    ;; the bit 1 that it is written with. The chip's documents don't say that it loses one, and the tests after this
    ;; want all bits back.
    ParameterValues:
    .byte $FF, $EE, $DD, $CC, $BB, $AA, $99, $88, $77, $66, $55, $44, $33, $22, $11, $00
    ParametersRead:
    .byte $FF, $EC, $DD, $CC, $BB, $AA, $99, $88, $77, $66, $55, $44, $33, $22, $11, $00
.endproc

;; Receives a byte from the clock chip, as <SendClockBits> sends one.
;; In: a0 = the VIA, a6 = where to return to
;; Out: d2 = the byte in the low one, the others as before, d0-d1, d3 = changed
.proc ReceiveClockBits
    moveq #7,d3
    bclr #PortB::CLOCK_DATA_BIT,[Via::DIRECTION_B,a0]
    NextBit:
    move.b [a0],d0
    bclr #PortB::CLOCK_SHIFT_BIT,d0
    move.b d0,[a0]
    bset #PortB::CLOCK_SHIFT_BIT,d0
    move.b d0,[a0]
    move.b [a0],d1
    lsr.b #1,d1
    roxl.b #1,d2
    dbf d3,NextBit
    bset #PortB::CLOCK_DATA_BIT,[Via::DIRECTION_B,a0]
    jmp [a6]
.endproc

;; Writes a byte to the clock chip's memory. <UnlockSettings> has to be first, once.
;; In: d1 = its place, d2 = the byte, a6 = where to return to
;; Out: d2 = the byte, a word, d4 = the byte added to its low word, a5 = A6, d0-d1, a0, a6 = changed
.proc WriteClockByte
    movea.l a6,a5
    lea [ViaBase].l,a0
    bclr #PortB::CLOCK_ENABLE_BIT,[a0]
    andi.w #$FF,d2
    add.w d2,d4
    andi.w #$FF,d1

    ; The place's bits 5 to 7 are the first byte's low ones, and the others the second byte's from bit 2 on.
    rol.w #3,d1
    ror.b #1,d1
    ror.w #8,d1
    ori.b #$38,d1
    lea [FirstSent,pc],a6
    jmp [SendClockBits].l
    FirstSent:
    ror.w #8,d1
    andi.w #$FF7F,d1
    lea [SecondSent,pc],a6
    jmp [SendClockBits].l
    SecondSent:
    move.w d2,d1
    lea [ByteSent,pc],a6
    jmp [SendClockBits].l
    ByteSent:
    lea [ViaBase].l,a0
    bset #PortB::CLOCK_ENABLE_BIT,[a0]
    jmp [a5]
.endproc

;; Reads a byte from the clock chip's memory.
;; In: d1 = its place, a word, a6 = where to return to
;; Out: d1-d2 = the byte, a word, a3 = A6, d0, d3, a0, a6 = changed
.proc ReadClockByte
    movea.l a6,a3
    lea [ViaBase].l,a0
    bclr #PortB::CLOCK_ENABLE_BIT,[a0]
    ror.w #5,d1
    andi.b #7,d1
    ori.b #$B8,d1
    lea [FirstSent,pc],a6
    jmp [SendClockBits].l
    FirstSent:
    rol.w #7,d1
    lea [SecondSent,pc],a6
    jmp [SendClockBits].l
    SecondSent:
    lea [ByteRead,pc],a6
    jmp [ReceiveClockBits,pc]
    ByteRead:
    bset #PortB::CLOCK_ENABLE_BIT,[a0]
    andi.w #$FF,d2
    move.l d2,d1
    jmp [a3]
.endproc

;; Where the computer's chips are, for programs that work on more than one kind of computer: the ROM, a tester's ROM,
;; the VIA, the SCC to read and to write, the IWM, the disk's speed and the sound in memory of 4 MB, and the SCSI chip,
;; by itself and by <DMA_OFFSET>. The others are chips that this computer hasn't.
HardwareAddresses:
    Long RomStart
    Long TestRomReset
    Long ViaBase
    Long SccReadBase
    Long SccWriteBase
    Long IwmBase
    Long $3FFD01
    Long $3FFD00
    Long ScsiBase
    Long 0
    Long ScsiBase + DMA_OFFSET
    .repeat 21
    Long 0
    .endrepeat

;; What the computer has, as <ComputerField> gives it. <OpenLastDrivers> puts its address into <ComputerInfoAddress>.
ComputerInfo:
    Long (HardwareAddresses - ComputerInfo) & $FFFFFFFF
    Long MemoryInfo - ComputerInfo
    Long ScreenInfo - ComputerInfo
    Long 0
    .dbyt HARDWARE_SE
    .byte CLASSIC_BOX, 2
    .dbyt $7FFF, $0100
    Long $05FF
    Long 0
    Long 0
    Long 0
    Long ClockLines - ComputerInfo
    .res ComputerField::SIZE - ComputerField::CLOCK_LINES - 4

;; Not used here, and what it means isn't known.
ClockLines:
    Long $6F69C7C7
    .dbyt 0

;; The memory: the least step of its size, then the blocks of addresses for it, each a start and an end, to a -1.
MemoryInfo:
    Long $080000
    Long 0
    Long $400000
    Long $FFFFFFFF

;; The screen: where it is in memory of 4 MB, how many bytes it has, a long 0, its lines and columns, how many bytes a
;; line has, the frames in a second, and the dots of an inch, down and across.
ScreenInfo:
    Long $3FA700
    Long 342 * 64
    Long 0
    .dbyt 342, 512, 64, 60, 72, 72
