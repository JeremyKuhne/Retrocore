; retrocore: style=strict
;; LISA BOOT ROM: THE VECTORS AND THE KERNEL TESTS
;;
;; The ROM's first part, from $FE0000: the vectors reset reads, the jump table, the exception handlers, and the tests
;; that need only the processor board (LBRM84, sections 2.1 to 2.5): the ROM's checksum, the MMU's registers, sizing
;; and mapping memory, and memory's first 2K. Until memory's first 2K has passed, the ROM has no stack it can trust,
;; so these routines take where to return in a register, A4 or A6 (A2 for <BeepLow>), and return with a jump.

;; The exception vectors the 68000 reads at reset, when setup mode puts the ROM at address 0: the supervisor stack
;; and the reset entry, then vectors 2 to 11 (bus error to line F), which restart the tests.
Vectors:
    Long InitialStack
    Long Reset
.repeat 10
    Long UnexpectedException
.endrepeat

;; An exception before the ROM has set its own handlers: restarts the tests from the ROM checksum, with no errors
;; noted.
UnexpectedException:
    movea.w #InitialStack,a7
    clr.l d7
    bra.w Reset::TestChecksum

;; Saves the registers in low memory: D0-D7 and A0-A5 at <SavedRegisters>, A6 at <SavedA6>, the user stack pointer at
;; <SavedUserStack> and, from the start, the supervisor stack pointer at <SavedSupervisorStack>.
;; Entry:
;;   KeepStack = saves all but the supervisor stack pointer
.proc SaveRegisters
    move.l a7,[SavedSupervisorStack].w
    KeepStack:
    move.l a6,[SavedA6].w
    move usp,a6
    move.l a6,[SavedUserStack].w
    movea.w #SavedA6,a6
    movem.l d0-d7/a0-a5,-[a6]
    rts
.endproc

;; The title of the service mode's screen.
ServiceModeText:
    .byte "SERVICE MODE", 0
    .byte 0

;; The spurious interrupt's vector and the autovectors, which an interrupt in setup mode reads from the ROM, as reset
;; reads <Vectors>: all restart the tests but level 7's, the nonmaskable interrupt.
Autovectors:
.repeat 7
    Long UnexpectedException
.endrepeat
    Long NonMaskableInterrupt

;; The routines other software calls, at fixed addresses: each entry is four bytes, a jump or, where reserved, NOP and
;; RTS. The manual's table
;; (LBRM84, section 5.0) starts at the second entry, $FE0084; the first, which restarts the tests, it doesn't list.
JumpTable:
    jmp [Restart,pc]
    jmp [Monitor,pc]
    jmp [DisplayMessage,pc]
    jmp [WriteMmuRegisters,pc]
    jmp [ReadHardDiskBlock,pc]
    jmp [ReadFloppySector,pc]
    jmp [TestMemory,pc]

    ; Two reserved entries.
    nop
    rts
    nop
    rts

    jmp [ReadMmuRegisters,pc]
    jmp [SendCopsCommand,pc]
    jmp [ReadClock,pc]
    jmp [DisplayErrorCode,pc]
    jmp [SetContrast,pc]
    jmp [Beep,pc]
    jmp [VerifyChecksum,pc]
    jmp [WriteChecksum,pc]
    jmp [ReadSerialNumber,pc]
.assert * - JumpTable = 18 * 4, "The jump table has 18 entries of four bytes."

;; Where the tests stop when the ROM's checksum is wrong: a loop the manual gives at this address (LBRM84, section
;; 2.2).
ChecksumFailed:
    bra ChecksumFailed
.assert ChecksumFailed = $FE00C8, "The manual gives the checksum loop at $FE00C8."

;; The nonmaskable interrupt's handler in setup mode: on a hard memory error, saves the error latch at
;; <MemoryErrorLatch> and clears the error. It leaves setup mode meanwhile, since in setup mode low memory's addresses
;; reach special I/O, not memory, and enters it again before it returns.
.proc NonMaskableInterrupt
    clr.b [SetupOff]
    btst #STATUS_HARD_ERROR,[Status + 1]
    bne Done
    move.w [ErrorLatch],[MemoryErrorLatch].w
    tst.b [HardErrorDetectOff]
    tst.b [HardErrorDetectOn]
    Done:
    tst.b [SetupOn]
    rte
.endproc

;; The reset entry, from <Vectors> (LBRM84, sections 2.1 to 2.3). A reset that asks to keep memory enters the monitor;
;; otherwise the tests start: the ROM's checksum, then the MMU's registers in context 0. A failure in context 0's
;; registers stops the ROM in a loop that pulses the reset line, once for a data error and twice for an address
;; error (twice for both when the tests loop after another context's error), and toggles the MMU's lines for a
;; probe.
.proc Reset

    ; An I/O segment limit of MMU_KEEP_MEMORY, with an origin of 0, asks to keep memory and enter the monitor.
    move.w [IoSegmentLimit],d0
    andi.w #MMU_REGISTER_BITS,d0
    cmpi.w #MMU_KEEP_MEMORY,d0
    bne CheckWarmStart
    andi.w #MMU_REGISTER_BITS,[IoSegmentOrigin]
    bne CheckWarmStart

    ; Maps segment 0 as memory, sets special I/O's segment and leaves setup mode, then saves the registers and
    ; enters the monitor with D0, A2 and A3 clear.
    move.w #MMU_MEMORY,[Segment0Limit]
    move.w #MMU_KEEP_MEMORY,[IoSegmentLimit]
    move.w #MMU_SPECIAL_IO,[SpecialSegmentLimit]
    clr.w [SpecialSegmentOrigin]
    clr.b [SetupOff]
    move.l a7,[SavedSupervisorStack].w
    movea.w #InitialStack,a7
    bsr.w SaveRegisters::KeepStack
    lea [ContrastSet,pc],a4
    bra.w SetDefaultContrast
    ContrastSet:
    suba.l a2,a2
    clr.l d0
    suba.l a3,a3
    bra.w EnterMonitor

    ; Special I/O's segment with the ROM's settings means a warm start: notes it, sets the I/O segment back, and
    ; turns the contrast off at once, so the screen doesn't flash.
    CheckWarmStart:
    clr.l d7
    move.w [SpecialSegmentLimit],d0
    andi.w #MMU_REGISTER_BITS,d0
    cmpi.w #MMU_SPECIAL_IO,d0
    bne TestChecksum
    andi.w #MMU_REGISTER_BITS,[SpecialSegmentOrigin]
    bne TestChecksum
    bset #StatusBit::WARM_START,d7
    moveq #$00,d0
    move.w #MMU_IO,[IoSegmentLimit]
    move.w d0,[IoSegmentOrigin]
    move.w #MMU_SPECIAL_IO,[SpecialSegmentLimit]

    ; Resets the devices and turns the contrast off. <Restart> starts the tests here.
    RestartTests:
    reset
    lea [TestChecksum,pc],a4
    bra.w SetContrastOff

    ; Sums the ROM's words, rotating the sum left after each but the last, which is the checksum: the sum must be 0.
    TestChecksum:
    clr.l d0
    lea [Vectors,pc],a0
    lea [Checksum,pc],a1
    SumWord:
    add.w [a0]+,d0
    rol.w #1,d0
    cmpa.l a0,a1
    bne SumWord
    add.w [a0]+,d0
    bne.w ChecksumFailed
    tst.l d7
    bmi TestChecksum

    ; Tests context 0's registers: each holds its patterns, then each kept its own.
    TestMmu:
    lea [DataTestReady,pc],a4
    bra.w StartMmuTest
    DataTestReady:
    lea [DataTested,pc],a6
    bra.w TestMmuData
    DataTested:
    bne MmuFailed
    lea [AddressTestReady,pc],a4
    bra StartMmuTest
    AddressTestReady:
    lea [AddressesTested,pc],a6
    bra.w TestMmuAddresses
    AddressesTested:
    bne AddressesFailed
    bra.w SetContextZero

    ; Two reset pulses while D7's low word is nonzero, as an address error makes it; otherwise one, as for a data
    ; error, unless the tests are looping after a context's error set a bit there.
    AddressesFailed:
    not.w d7
    MmuFailed:
    tst.w d7
    beq PulseOnce
    reset
    PulseOnce:
    reset

    ; Walks a bit through the limit registers' data lines and segment lines, then the origin registers', and
    ; starts again.
    movea.l #Segment0Limit + MMU_SEGMENT_SIZE,a0
    moveq #$01,d1
    moveq #$07,d2
    lea [LimitsToggled,pc],a4
    bra ToggleMmuLines
    LimitsToggled:
    movea.l #Segment0Origin + MMU_SEGMENT_SIZE,a0
    moveq #$05,d2
    lea [OriginsToggled,pc],a4
    bra ToggleMmuLines
    OriginsToggled:
    bra MmuFailed
.endproc

;; Writes a bit to MMU registers and reads it back, a step at a time: each step moves the bit to the next data line
;; and the register's address to the next segment line, from segment 1's register up, so that a probe sees each
;; line toggle (LBRM84, section 2.3).
;; In: a0 = the first register, in segment 1; d1 = the bit; d2 = how many steps; a4 = where to return
;; Out: d1 = the next bit
.proc ToggleMmuLines
    move.l a0,d0
    Step:
    move.w d1,[a0]
    move.w [a0],d3
    lsl.w #1,d1
    swap d0
    lsl.w #1,d0
    swap d0
    movea.l d0,a0
    subq.w #1,d2
    bne Step
    jmp [a4]
.endproc

;; Sets up an MMU test: the first pattern, no bits in error, the step between segments' registers, interrupts
;; masked, and the extend flag set, which <TestMmuData> and <TestMmuAddresses> rotate through the pattern.
;; In: a4 = where to return
;; Out: d0 = the first pattern; d1 = 0; d2 = 0, the bits in error; a2 = <MMU_SEGMENT_SIZE>
.proc StartMmuTest
    ;; The first pattern.
    PATTERN = $A55A

    move.w #PATTERN,d0
    moveq #$00,d1
    moveq #$00,d2
    movea.l #MMU_SEGMENT_SIZE,a2

    ; Interrupt mask 7, and the extend flag set.
    ori #$0710,sr
    jmp [a4]
.endproc

;; Tests that each of the MMU's registers in the current context holds a pattern, its complement and the pattern
;; again: the limit registers from segment 0 to 127, then the origin registers. The pattern rotates left through
;; the extend flag from one register to the next, and each register is left with its own, for <TestMmuAddresses>.
;; In: d0 = the first pattern; d2 = the bits in error so far; a2 = <MMU_SEGMENT_SIZE>; a6 = where to return
;; Out: d2 = the bits in error, of the registers' twelve; zero = set if there are none
.proc TestMmuData
    movea.l #Segment0Limit,a0
    movea.l #SpecialSegmentLimit,a1
    movea.l #SpecialSegmentOrigin,a3
    Register:
    lea [PatternWritten,pc],a4
    bra.w WriteMmuRegister
    PatternWritten:
    not.w d0
    lea [ComplementWritten,pc],a4
    bra WriteMmuRegister
    ComplementWritten:
    not.w d0
    lea [Written,pc],a4
    bra WriteMmuRegister
    Written:
    roxl.w #1,d0
    cmpa.l a0,a1
    beq LastOfKind
    adda.l a2,a0
    bra Register

    ; After the last limit register, the origin registers.
    LastOfKind:
    cmpa.l a0,a3
    beq Done
    movea.l #Segment0Origin,a0
    movea.l a3,a1
    bra Register
    Done:
    tst.w d2
    jmp [a6]
.endproc

;; Tests that each of the MMU's registers in the current context kept the pattern <TestMmuData> left in it, so that
;; each address reaches its own register, in the same order and from the same first pattern; then sets each limit
;; register to <MMU_INVALID> and each origin register to 0.
;; In: d0 = the first pattern; d2 = the bits in error so far; a2 = <MMU_SEGMENT_SIZE>; a6 = where to return
;; Out: d2 = the bits in error, of the registers' twelve; zero = set if there are none
.proc TestMmuAddresses
    movea.l #Segment0Limit,a0
    movea.l #SpecialSegmentLimit,a1
    movea.l #SpecialSegmentOrigin,a3
    move.w #MMU_INVALID,d4
    Register:
    move.w [a0],d1
    eor.w d0,d1
    andi.w #MMU_REGISTER_BITS,d1
    bne Wrong
    Clear:
    move.w d4,[a0]
    roxl.w #1,d0
    cmpa.l a0,a1
    beq LastOfKind
    adda.l a2,a0
    bra Register

    ; After the last limit register, the origin registers, which are cleared to 0.
    LastOfKind:
    cmpa.l a0,a3
    beq Done
    movea.l #Segment0Origin,a0
    movea.l a3,a1
    moveq #$00,d4
    bra Register
    Done:
    tst.w d2
    jmp [a6]
    Wrong:
    or.w d1,d2
    bra Clear
.endproc

;; Writes a value to an MMU register and reads it back.
;; In: d0 = the value; d2 = the bits in error so far; a0 = the register; a4 = where to return
;; Out: d1 = the bits that read back wrong, of the register's twelve; d2 = with them added
.proc WriteMmuRegister
    move.w d0,[a0]
    move.w [a0],d1
    eor.w d0,d1
    andi.w #MMU_REGISTER_BITS,d1
    bne Wrong
    jmp [a4]
    Wrong:
    or.w d1,d2
    jmp [a4]
.endproc

;; Sets context 0's map (LBRM84, section 2.4): segments 0 to 15 to the first 2 MB of memory, each to its own 128K,
;; and the I/O and special I/O segments to the I/O space and special I/O space, both from origin 0; the other
;; segments stay invalid, as <TestMmuAddresses> left them. If a register reads back wrong, the ROM stops in
;; <Reset::MmuFailed>'s loop.
;; In: d2 = the bits in error so far
;; Out: d2 = as it was, though <TestContexts>, which follows, clears it
.proc SetContextZero
    ;; The segments that map memory: 2 MB.
    MEMORY_SEGMENTS = 16

    movea.l #Segment0Origin,a0
    moveq #$00,d0
    moveq #$00,d1
    move.w d2,d4
    moveq #$00,d2
    moveq #$00,d6
    movea.l #MMU_SEGMENT_SIZE,a2
    movea.l #MMU_SEGMENT_PAGES,a3
    moveq #MEMORY_SEGMENTS,d6

    ; The memory segments' origins, a segment's pages apart.
    SetOrigin:
    lea [OriginSet,pc],a4
    bra WriteMmuRegister
    OriginSet:
    add.l a3,d0
    adda.l a2,a0
    subq.w #1,d6
    bne SetOrigin

    ; The I/O segment's origin and special I/O's.
    movea.l #IoSegmentOrigin,a0
    moveq #$00,d0
    lea [IoOriginSet,pc],a4
    bra WriteMmuRegister
    IoOriginSet:
    adda.l a2,a0
    lea [OriginsSet,pc],a4
    bra WriteMmuRegister

    ; The memory segments' limits.
    OriginsSet:
    movea.l #Segment0Limit,a0
    move.w #MMU_MEMORY,d0
    moveq #$00,d1
    moveq #MEMORY_SEGMENTS,d6
    SetLimit:
    lea [LimitSet,pc],a4
    bra WriteMmuRegister
    LimitSet:
    adda.l a2,a0
    subq.w #1,d6
    bne SetLimit

    ; The I/O segment's limit and special I/O's.
    movea.l #IoSegmentLimit,a0
    move.w #MMU_IO,d0
    lea [IoLimitSet,pc],a4
    bra WriteMmuRegister
    IoLimitSet:
    adda.l a2,a0
    move.w #MMU_SPECIAL_IO,d0
    lea [LimitsSet,pc],a4
    bra.w WriteMmuRegister
    LimitsSet:
    tst.w d2
    bne.w Reset::MmuFailed
    move.w d4,d2
    ; Falls into TestContexts.
.endproc

;; Tests the MMU's other contexts, 1, 3 and 2, as <Reset> tested context 0 (LBRM84, section 2.3): that the context
;; switches, so that the registers no longer read as context 0's, that each register holds its patterns, then that
;; each kept its own, which leaves every segment invalid. A failure notes the context in the top four bits of D2's
;; low word and <StatusBit::MMU_ERROR>, and goes back to context 0. When the tests loop, they start again from the
;; MMU tests; otherwise memory is sized next.
;; In: d7 = the power-up status
;; Out: d2 = the MMU tests' results: the context in error and the bits in error
.proc TestContexts
    moveq #$00,d6
    lea [DataTestReady,pc],a4
    bra.w StartMmuTest

    ; Context 1.
    DataTestReady:
    tst.b [SegmentOneOn]
    moveq #$01,d6
    lea [ContextOneChecked,pc],a4
    bra.w CheckContextZero
    ContextOneChecked:
    beq.w Failed
    lea [ContextOneTested,pc],a6
    bra.w TestMmuData
    ContextOneTested:
    bne.w Failed

    ; Context 3.
    tst.b [SegmentTwoOn]
    moveq #$03,d6
    lea [ContextThreeChecked,pc],a4
    bra.w CheckContextZero
    ContextThreeChecked:
    beq Failed
    lea [ContextThreeTested,pc],a6
    bra.w TestMmuData
    ContextThreeTested:
    bne Failed

    ; Context 2.
    tst.b [SegmentOneOff]
    moveq #$02,d6
    lea [ContextTwoChecked,pc],a4
    bra CheckContextZero
    ContextTwoChecked:
    beq FailedInContextTwo
    lea [ContextTwoTested,pc],a6
    bra.w TestMmuData
    ContextTwoTested:
    bne FailedInContextTwo

    ; Back to context 0, then the address tests, in the same order.
    tst.b [SegmentTwoOff]
    lea [AddressTestReady,pc],a4
    bra.w StartMmuTest
    AddressTestReady:
    tst.b [SegmentOneOn]
    moveq #$01,d6
    lea [ContextOneAddressed,pc],a6
    bra.w TestMmuAddresses
    ContextOneAddressed:
    bne Failed
    tst.b [SegmentTwoOn]
    moveq #$03,d6
    lea [ContextThreeAddressed,pc],a6
    bra.w TestMmuAddresses
    ContextThreeAddressed:
    bne Failed
    tst.b [SegmentOneOff]
    moveq #$02,d6
    lea [ContextTwoAddressed,pc],a6
    bra.w TestMmuAddresses
    ContextTwoAddressed:
    bne FailedInContextTwo
    tst.b [SegmentTwoOff]
    bra Done

    ; Back to context 0, and the context in the top four bits of the results.
    Failed:
    tst.b [SegmentOneOff]
    FailedInContextTwo:
    tst.b [SegmentTwoOff]
    ror.w #4,d6
    or.w d6,d2
    bset #StatusBit::MMU_ERROR,d7
    Done:
    tst.l d7
    bmi.w Reset::TestMmu
    bra SizeMemory
.endproc

;; Tells whether the MMU's registers still read as context 0's: the I/O segment's limit <MMU_IO>, special I/O's
;; <MMU_SPECIAL_IO> and segment 0's <MMU_MEMORY>, as <SetContextZero> set them.
;; In: a4 = where to return
;; Out: zero = set if they all do, as when the context didn't switch
.proc CheckContextZero
    move.w [IoSegmentLimit],d4
    andi.w #MMU_REGISTER_BITS,d4
    cmpi.w #MMU_IO,d4
    bne Done
    move.w [SpecialSegmentLimit],d4
    andi.w #MMU_REGISTER_BITS,d4
    cmpi.w #MMU_SPECIAL_IO,d4
    bne Done
    move.w [Segment0Limit],d4
    andi.w #MMU_REGISTER_BITS,d4
    cmpi.w #MMU_MEMORY,d4
    Done:
    jmp [a4]
.endproc

;; Sizes memory (LBRM84, section 2.4). Leaves setup mode, so that context 0's map reaches the first 2 MB of memory,
;; and tests 128K blocks for a pattern: the bottom is the first block that holds it, and the top is the end of the
;; last block that holds it below 2 MB; when the bottom is 0, the blocks stop at the first that reads back the word
;; left at address 0, where the addresses wrap. A block where only some bits fail still counts, and those bits are
;; noted. With no memory at all, blinks the LED on the video latch's top bit and reads the keyboard VIA: if the I/O
;; board answers, beeps once and loops writing and reading $0FFFFE, which spans both memory slots, for a probe. The
;; manual says that with no I/O board either, the tests restart, a burn-in loop for the processor board.
;; Out: a0 = the bottom of memory, at most 1 MB; a1 = the top; a6 = the bits in error
.proc SizeMemory
    ;; The highest address of memory, plus 1: 2 MB.
    MEMORY_END = $200000

    ;; The highest address the bottom of memory can be: 1 MB.
    BOTTOM_LIMIT = $100000

    ;; The pattern the blocks are tested with, in the low word; the probe loop writes all of it.
    PATTERN = $AA55A55A

    ;; Where the probe loop writes and reads: a long word that spans both memory slots.
    PROBE = $0FFFFE

    ;; The video latch with the LED on: the top bit set, with the default page.
    LED_ON = $AF

    ;; The video latch with the LED off: the default page.
    LED_OFF = $2F

    clr.b [SetupOff]
    clr.l d0
    movea.l d0,a0
    movea.l d0,a1
    movea.l d0,a3
    movea.l d0,a6
    moveq #MMU_SEGMENT_SIZE >> 16,d1
    swap d1
    move.l #PATTERN,d4
    move.w d4,d3
    not.w d3

    ; The bottom: the first block that holds the pattern, even with some bits wrong.
    FindBottom:
    lea [BottomTested,pc],a4
    bra.w TestMemoryWords
    BottomTested:
    tst.w d6
    beq FoundBottom
    not.w d6
    tst.w d6
    bne PartlyWorks
    adda.l d1,a3
    movea.l a3,a1
    cmpa.l #MEMORY_END,a1
    bne FindBottom

    ; No memory: blinks the LED, then reads the keyboard VIA, which bus-errors with no I/O board.
    move.b #LED_ON,[VideoLatch]
    move.w #$61A8,d0
    Blink:
    subq.w #1,d0
    bne Blink
    move.b #LED_OFF,[VideoLatch]
    movea.l #KeyboardVia,a0
    tst.b [a0]
    lea [Beeped,pc],a2
    bra.w BeepLow
    Beeped:
    lea [ContrastSet,pc],a4
    bra.w SetDefaultContrast
    ContrastSet:
    movea.l #PROBE,a0
    Probe:
    move.l d4,[a0]
    move.l [a0],d3
    bra Probe

    ; Notes the bits in error.
    PartlyWorks:
    not.w d6
    movea.w d6,a6
    FoundBottom:
    movea.l a3,a0
    cmpa.l #BOTTOM_LIMIT,a0
    ble BottomKept
    movea.l #BOTTOM_LIMIT,a0
    BottomKept:
    movea.l a3,a2

    ; The blocks above, up to 2 MB, or to where the addresses wrap when memory starts at 0.
    NextBlock:
    adda.l d1,a3
    movea.l a3,a1
    cmpa.l #MEMORY_END,a1
    beq FoundTop
    move.l a0,d0
    bne TestBlock
    cmp.w [a1],d3
    beq Wrapped
    TestBlock:
    lea [BlockTested,pc],a4
    bra TestMemoryWords
    BlockTested:
    tst.w d6
    beq BlockWorks
    not.w d6
    tst.w d6
    beq NextBlock
    move.w a6,d0
    not.w d6
    or.w d6,d0
    movea.w d0,a6

    ; Clears the block's pattern, so that it can't be taken for the bottom's.
    BlockWorks:
    movea.l a3,a2
    clr.w [a3]
    bra NextBlock
    Wrapped:
    clr.w [a1]
    FoundTop:
    adda.l d1,a2
    movea.l a2,a1
    bra MapMemory
.endproc

;; Tests a long word of memory with the pattern in one word and its complement in the other, then the other way
;; round. If any bit fails, it tests the next 31 long words too, and notes all the bits that failed.
;; In: a1 = the address; d4 = the pattern, in the low word; d3 = its complement; a4 = where to return
;; Out: d6 = the bits that failed, or 0 if the first long word worked; a1 = after the 32 long words, if any bit
;;      failed
.proc TestMemoryWords
    ;; How many long words to try.
    TRIES = 32

    moveq #TRIES,d5
    clr.w d6
    Try:
    move.w d4,[a1]
    move.w d3,[$0002,a1]
    cmp.w [a1],d4
    beq FirstWorks
    move.w [a1],d0
    eor.w d4,d0
    or.w d0,d6
    FirstWorks:
    cmp.w [$0002,a1],d3
    beq SecondWorks
    move.w [$0002,a1],d0
    eor.w d3,d0
    or.w d0,d6
    SecondWorks:
    move.w d4,[$0002,a1]
    move.w d3,[a1]
    cmp.w [$0002,a1],d4
    beq SecondWorksSwapped
    move.w [$0002,a1],d0
    eor.w d4,d0
    or.w d0,d6
    SecondWorksSwapped:
    cmp.w [a1],d3
    beq FirstWorksSwapped
    move.w [a1],d0
    eor.w d3,d0
    or.w d0,d6
    FirstWorksSwapped:
    tst.w d6
    beq Done
    tst.l [a1]+
    subq.w #1,d5
    bne Try
    Done:
    jmp [a4]
.endproc

;; Beeps once, low: the alarm when memory fails before the screen can show anything (LBRM84, sections 2.4 and 2.5).
;; In: a2 = where to return
.proc BeepLow
    ;; The tone's period, as <SoundTone> takes it.
    TONE = $60

    ;; How long the beep lasts, as <SoundTone> takes it.
    LENGTH = $00FA

    ;; The volume, in bits 1 to 3, as <SoundTone> takes it.
    VOLUME = $04

    moveq #TONE,d0
    move.w #LENGTH,d1
    moveq #VOLUME,d2
    lea [Done,pc],a4
    bra.w SoundTone
    Done:
    jmp [a2]
.endproc

;; Maps memory in context 0 (LBRM84, section 2.4): from segment 0 up, each segment to the next 128K of memory from
;; the bottom, so that memory starts at address 0 and has no gaps, and the segments above it, up to 125, invalid.
;; Then points the video latch at memory's last 32K, where the screen goes.
;; In: a0 = the bottom of memory; a1 = the top
.proc MapMemory
    ;; The segments below the I/O segment.
    SEGMENTS = 126

    move.l a0,d5
    move.l a1,d6
    moveq #MMU_PAGE_SHIFT,d0
    lsr.l d0,d5
    lsr.l d0,d6
    movea.l #Segment0Origin,a2
    movea.l #Segment0Limit,a3
    movea.l #MMU_SEGMENT_SIZE,a5
    move.l #MMU_SEGMENT_PAGES,d3
    moveq #SEGMENTS,d4
    move.w d5,d0
    move.w #MMU_MEMORY,d1
    MapSegment:
    lea [SegmentMapped,pc],a4
    bra WriteMmuRegisters
    SegmentMapped:
    subq.w #1,d4
    add.l d3,d0
    cmp.l d0,d6
    bne MapSegment

    ; The rest are invalid.
    clr.w d0
    move.w #MMU_INVALID,d1
    Invalidate:
    lea [Invalidated,pc],a4
    bra WriteMmuRegisters
    Invalidated:
    subq.l #1,d4
    bne Invalidate

    ; The top's page, less one.
    lsr.l #VIDEO_PAGE_SHIFT - MMU_PAGE_SHIFT,d6
    subq.w #1,d6
    move.b d6,[VideoLatch]
    bra TestLowMemory
.endproc

;; Writes a pair of MMU registers in the current context, from setup mode, and steps both addresses (LBRM84,
;; appendix C). Leaves setup mode.
;; In: d0 = the first register's value; d1 = the second's; a2 = the first register; a3 = the second; a5 = the step;
;;     a4 = where to return
;; Out: a2, a3 = stepped
.proc WriteMmuRegisters
    tst.b [SetupOn]
    move.w d0,[a2]
    move.w d1,[a3]
    adda.l a5,a2
    adda.l a5,a3
    clr.b [SetupOff]
    jmp [a4]
.endproc

;; Reads a pair of MMU registers in a context, from setup mode, and steps both addresses (LBRM84, appendix C). Ends in
;; context 0, out of setup mode.
;; In: d2 = the context, 0 to 3; a2 = the first register; a3 = the second; a5 = the step; a4 = where to return
;; Out: d0 = the first register's value; d1 = the second's; a2, a3 = stepped; d3 = <MMU_REGISTER_BITS>
.proc ReadMmuRegisters
    move.w #MMU_REGISTER_BITS,d3
    tst.b [SetupOn]
    tst.w d2
    beq Read
    cmpi.b #$01,d2
    beq ContextOne
    cmpi.b #$02,d2
    beq ContextTwo
    tst.b [SegmentTwoOn]
    bra ContextOne
    ContextTwo:
    tst.b [SegmentTwoOn]
    bra Read
    ContextOne:
    tst.b [SegmentOneOn]
    Read:
    move.w [a2],d0
    and.w d3,d0
    move.w [a3],d1
    and.w d3,d1
    adda.l a5,a2
    adda.l a5,a3
    tst.b [SegmentOneOff]
    tst.b [SegmentTwoOff]
    clr.b [SetupOff]
    jmp [a4]
.endproc

;; Tests memory's first 2K (LBRM84, section 2.5), where the ROM keeps its results and its stack. On a failure, points
;; the video latch at the bottom of memory, beeps twice, low, and loops writing and reading address 0 for a probe.
;; Otherwise clears the save areas, saves the earlier tests' results and memory's size, points the exception vectors
;; at the ROM's handlers and goes on to the secondary tests.
;; In: a0 = the bottom of memory; a1 = the top; a6 = the sizing test's bits in error; d2 = the MMU tests' results
.proc TestLowMemory
    ;; The memory tested: 2K.
    SIZE = $0800

    ;; The pattern the probe loop writes.
    PATTERN = $A55A

    ;; The save areas the ROM clears, in long words: 512 bytes.
    SAVE_LONGS = 128

    movea.l a0,a2
    movea.l a1,a3
    suba.l a0,a0
    movea.w #SIZE,a1
    lea [Tested,pc],a4
    bra.w TestMemory
    Tested:
    beq Works

    ; The bottom's page, then two beeps.
    move.l a2,d0
    lsr.l #8,d0
    lsr.l #VIDEO_PAGE_SHIFT - 8,d0
    move.b d0,[VideoLatch]
    lea [ContrastSet,pc],a4
    bra.w SetDefaultContrast
    ContrastSet:
    lea [Beeped,pc],a2
    bra.w BeepLow
    Beeped:
    move.w #$61A8,d0
    Pause:
    subq.w #1,d0
    bne Pause
    lea [BeepedTwice,pc],a2
    bra.w BeepLow
    BeepedTwice:
    suba.l a0,a0
    move.w #PATTERN,d0
    Probe:
    move.w d0,[a0]
    move.w [a0],d1
    bra Probe

    ; Clears the save areas from PowerUpStatus up.
    Works:
    movea.w #PowerUpStatus,a0
    moveq #SAVE_LONGS - 1,d0
    ClearSaveArea:
    clr.l [a0]+
    dbf d0,ClearSaveArea

    ; The results, and memory's size, with the screen in its last 32K.
    move.w d3,[MemoryTestResults].w
    move.w a6,[MemorySizingErrors].w
    move.l a2,[MemoryBottom].w
    move.l a3,[MemoryTop].w
    suba.l a2,a3
    move.l a3,[MemorySize].w
    movea.l #SCREEN_SIZE,a0
    suba.l a0,a3
    move.l a3,[ScreenBase].w
    move.w d2,[MmuTestResults].w
    move.l #CopsResetCodes,[CopsCodeNext].w
    bsr SetVectors
    bra.w SecondaryTests
.endproc

;; Points the exception vectors at the ROM's handlers: all 64 at <Exceptions::Other>, then the bus error, address error,
;; illegal instruction, nonmaskable interrupt, line A and line F vectors at their own.
.proc SetVectors
    ;; The vectors set.
    VECTORS = 64

    lea [Exceptions::Other,pc],a0
    suba.l a1,a1
    moveq #VECTORS,d0
    SetVector:
    move.l a0,[a1]+
    subq.w #1,d0
    bgt SetVector
    bsr SetBusErrorHandler
    lea [Exceptions::AddressError,pc],a0
    move.l a0,[AddressErrorVector].w
    lea [Exceptions::IllegalInstruction,pc],a0
    move.l a0,[IllegalInstructionVector].w
    lea [Exceptions::NonMaskable,pc],a0
    move.l a0,[NmiVector].w
    lea [Exceptions::LineAOrF,pc],a0
    move.l a0,[LineAVector].w
    move.l a0,[LineFVector].w
    rts
.endproc

;; Points the bus error vector at <Exceptions::BusError>.
;; Out: a3 = the handler
.proc SetBusErrorHandler
    lea [Exceptions::BusError,pc],a3
    move.l a3,[BusErrorVector].w
    rts
.endproc

;; The exception handlers <SetVectors> installs: each saves D7 at <ExceptionD7> and replaces it with its exception's
;; bit of the power-up status, saves what the exception stacked and D0's low word, and goes to <ReportResults>
;; (LBRM84, appendix B).
.scope Exceptions

;; Any exception without a handler of its own.
Other:
    move.l d7,[ExceptionD7].w
    moveq #$00,d7
    bset #StatusBit::OTHER_EXCEPTION,d7
    bra SaveFrame

;; An illegal instruction.
IllegalInstruction:
    move.l d7,[ExceptionD7].w
    moveq #$00,d7
    bset #StatusBit::ILLEGAL_INSTRUCTION,d7
    bra SaveFrame

;; The nonmaskable interrupt: with a hard memory error, notes a parity error, ends it, leaving detection off, and
;; saves the address the error latch gives at <ParityErrorAddress>; without one, notes an unexpected interrupt.
.proc NonMaskable
    move.l d7,[ExceptionD7].w
    moveq #$00,d7
    bsr.w CheckHardError
    bne Unexpected
    bset #StatusBit::PARITY_ERROR,d7
    bsr.w ReadErrorLatch
    tst.b [HardErrorDetectOff]

    ; The latch's bit 0, now bit 5, is set for the video's access: then only the address's 32K page is kept.
    btst #$05,d1
    beq Saved
    andi.l #$FFFF8000,d1
    Saved:
    move.l d1,[ParityErrorAddress].w
    bra SaveFrame
    Unexpected:
    bset #StatusBit::UNEXPECTED_NMI,d7
    bra SaveFrame
.endproc

;; An opcode starting with %1010 or %1111.
LineAOrF:
    move.l d7,[ExceptionD7].w
    moveq #$00,d7
    bset #StatusBit::LINE_A_OR_F,d7
    bra SaveFrame

;; A bus error.
BusError:
    move.l d7,[ExceptionD7].w
    moveq #$00,d7
    bset #StatusBit::BUS_ERROR,d7
    bra SaveLongFrame

;; An address error.
AddressError:
    move.l d7,[ExceptionD7].w
    moveq #$00,d7
    bset #StatusBit::ADDRESS_ERROR,d7
    ; Falls into SaveLongFrame.

;; Saves a bus or address error's frame: the function code word, the access address and the instruction register,
;; then the rest as <SaveFrame> does.
SaveLongFrame:
    move.w [a7]+,[ExceptionFunctionCode].w
    move.l [a7]+,[ExceptionAddress].w
    move.w [a7]+,[ExceptionInstruction].w
    ; Falls into SaveFrame.

;; Saves an exception's frame, the status register and the program counter, and D0's low word, then reports the
;; results.
SaveFrame:
    move.w [a7]+,[ExceptionStatus].w
    move.l [a7]+,[ExceptionPc].w
    move.w d0,[ExceptionD0].w
    bra.w ReportResults

.endscope
