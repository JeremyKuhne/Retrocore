; retrocore: style=strict ignore=unlinked-name:PAL -- the television standard in prose
; COMMODORE 64 KERNAL: THE NMI AND THE IRQ ($FE43-$FF7F)

; The interrupts' second piece: the NMI, which CIA 2 raises for RS-232's bits and the RESTORE key raises directly,
; RS-232's NTSC baud rates and bit time, and the IRQ's entry, which tells BRK from an IRQ; then, in 901227-02 and
; -03, the start-up patches that tell a PAL 64 from an NTSC one. The IRQ's work, the jiffy routine, is the first
; piece, in Kernal.Editor.asm.

.scope Interrupts continued

;; The cycles from the NMI's read of <Cia2TimerB> to its write of <Cia2ControlB>, which loads the timer from its latch:
;; SBC takes 2, the five instructions to <Cia2TimerBHigh> 4 each (22), then LDA immediate 2 and the STA 4. The timer
;; counts on meanwhile, so they are taken off the new count.
RELOAD_CYCLES = 22 + 6

;; Both bytes of timer B's latch once the timer is started: it counts down from $FFFF after each time it runs out, so
;; that <SampleBit> can tell from its count how long ago that was.
LATCH_FROM_TOP = $FF

;; CIA 2's port B's bit 0: RS-232's RXD, the line bits come in on (which is wired to FLAG too).
RECEIVED_DATA = %00000001

;; The P that the IRQ or BRK pushed, seen as `StackedFlags,x` after <Irq> has pushed A, X and Y and taken S into X.
StackedFlags = $0104

;; The break flag, P's bit 4, in the P a BRK or PHP pushes; an IRQ pushes it clear.
BREAK_FLAG = %00010000

;; The target of the processor's NMI vector: turns IRQs off, so that the jiffy routine and the tape's interrupts
;; wait, and goes on through <NmiVector>, which a program may point at its own code.
;;
;; The NMI comes from CIA 2, for RS-232, and from the RESTORE key. The default handler is <NmiHandler>.
;; Calls: <NmiVector>
;; Also: NMI (K64R1, K64R2, K64R3)
.proc Nmi
    sei
    jmp (NmiVector)
.endproc

;; The default handler of <NmiVector>, which takes CIA 2's NMIs, RS-232's bits, and the RESTORE key's, and returns with
;; A, X and Y restored.
;;
;; CIA 2's interrupts are turned off first, so that its NMI line goes high again, and its interrupt control register
;; read, which clears it. If CIA 2 did not raise the NMI, the RESTORE key did: with a cartridge in it goes to the
;; cartridge's warm start (<CartridgeWarmStart>), and without one, if STOP is down too, restores the system and
;; warm-starts BASIC (<NmiHandler::Break>). RESTORE alone goes on as for CIA 2, finding no bits of its own.
;;
;; RS-232's interrupts, those <Rs232::EnabledInterrupts> has on: timer A puts <Rs232::NextBit> on the send line, turns
;; the interrupts on again and, after taking a timer B or FLAG interrupt that came with it as a subroutine, works out
;; the next bit (<Rs232::SendNextBit>); otherwise timer B samples the received bit (<SampleBit>), or FLAG, a start bit's
;; edge, starts timer B (<StartBitTimer>). Turning CIA 2's interrupts off and then on again from
;; <Rs232::EnabledInterrupts> lets its NMI line fall again for one still pending, since the 6502 takes an NMI on the
;; line's edge.
;; Entry:
;;   Break = the default of <BreakVector>, and RESTORE with STOP: restores the RAM vectors, the I/O and the screen, and
;;     warm-starts BASIC through <BasicWarmStart>; it does not return
;;   Return = restores Y, X and A and returns from the interrupt; the tape's interrupt routines end here too
;; Also: NNMI (K64R1, K64R2, K64R3)
.proc NmiHandler
    pha
    txa
    pha
    tya
    pha

    ;; CIA 2's interrupts off, and its flags read into Y.
    ;; Also: NNMI10 (K64R1, K64R2, K64R3)
    ReadFlags:
    lda #CIA_INTERRUPTS_ALL
    sta Cia2InterruptControl
    ldy Cia2InterruptControl
    bmi Rs232Bits

    ;; RESTORE: a cartridge's warm start, if there is one.
    ;; Also: NNMI18 (K64R1, K64R2, K64R3)
    RestoreKey:
    jsr Startup::FindCartridge
    bne StopKey
    jmp (CartridgeWarmStart)

    ;; RESTORE without a cartridge: only with STOP down does the warm start follow. <Clock::Tick::ReadStopRow> reads the
    ;; STOP key's column without counting a jiffy, and neither it nor STOP changes Y.
    ;; Also: NNMI19 (K64R1, K64R2, K64R3)
    StopKey:
    jsr Clock::Tick::ReadStopRow
    jsr KernalTestStopKey
    bne Rs232Bits

    ;; The default of <BreakVector>, and RESTORE with STOP: restores the RAM vectors, the I/O and the screen, and
    ;; warm-starts BASIC. The screen is set up by <Editor::Initialize>, so it does not find the television standard
    ;; again; in -02 and -03, `PalSystem` keeps it.
    ;; Also: TIMB (K64R1, K64R2, K64R3)
    Break:
    jsr Startup::RestoreVectors
    jsr Startup::InitializeIo
    jsr Editor::Initialize
    jmp (BasicWarmStart)

    ;; RS-232's NMIs: the flags of the interrupts <Rs232::EnabledInterrupts> has on go to X; then timer A's, sending.
    ;; (Named so as not to shadow the Rs232 scope.)
    ;; Also: NNMI20 (K64R1, K64R2, K64R3)
    Rs232Bits:
    tya
    and Rs232::EnabledInterrupts
    tax
    and #CIA_INTERRUPT_TIMER_A
    beq ReceiveTimer

    ; Timer A: the bit goes out, and the interrupts back on.
    lda Cia2PortA
    and #<~CIA2_RS232_SEND
    ora Rs232::NextBit
    sta Cia2PortA
    lda Rs232::EnabledInterrupts
    sta Cia2InterruptControl

    ; A 6526 raises its interrupt once for the flags it has: a timer B or FLAG interrupt that came with timer A's is
    ; taken here, as a subroutine.
    txa
    and #CIA_INTERRUPT_TIMER_B | CIA_INTERRUPT_FLAG
    beq NextBit
    and #CIA_INTERRUPT_TIMER_B
    beq StartBit
    jsr SampleBit
    jmp NextBit

    ;; FLAG with timer A: a start bit.
    ;; Also: NNMI22 (K64R1, K64R2, K64R3)
    StartBit:
    jsr StartBitTimer

    ;; Works out the bit to send at timer A's next interrupt.
    ;; Also: NNMI25 (K64R1, K64R2, K64R3)
    NextBit:
    jsr Rs232::SendNextBit
    jmp EnableAndReturn

    ;; Timer B without timer A: samples the received bit.
    ;; Also: NNMI30 (K64R1, K64R2, K64R3)
    ReceiveTimer:
    txa
    and #CIA_INTERRUPT_TIMER_B
    beq StartBitEdge
    jsr SampleBit
    jmp EnableAndReturn

    ;; FLAG alone: a start bit's edge.
    ;; Also: NNMI40 (K64R1, K64R2, K64R3)
    StartBitEdge:
    txa
    and #CIA_INTERRUPT_FLAG
    beq EnableAndReturn
    jsr StartBitTimer

    ;; Turns CIA 2's interrupts on again, those <Rs232::EnabledInterrupts> has on, and returns.
    ;; Also: NMIRTI (K64R1, K64R2, K64R3)
    EnableAndReturn:
    lda Rs232::EnabledInterrupts
    sta Cia2InterruptControl

    ;; Restores Y, X and A, as the NMI handler or the kernal's IRQ entry pushed them, and returns from the interrupt.
    ;; The tape's interrupt routines end here too.
    ;; Also: PREND (K64R1, K64R2, K64R3)
    Return:
    pla
    tay
    pla
    tax
    pla
    rti
.endproc

.endscope

.scope Rs232 continued

;; Half a bit's time, in clock cycles, for each of the baud rates <Control> can ask for, 50 to 2400 (codes 1 to 10),
;; less <START_BIT_LATENCY>, the cycles the NMI takes to start timer B at a start bit's edge, so that it samples each
;; bit at its middle.
;;
;; In 901227-01 the entries are 1 MHz over twice the baud rate, and <Interrupts::StartBitTimer> reads the table at each
;; start bit (a code of 11 to 15 reads the code after it). In -02 and -03 they are the NTSC 64's clock, 1022727 Hz, over
;; twice the baud rate, and RS-232's OPEN copies the entry, or `PalBaudRates`' on a PAL 64, into <HalfBitTime> once,
;; from which `SetBitTime` works out the bit time. Commodore's figures are rounded, so each entry is written as its
;; figure. One is not: -02's and -03's 50-baud entry is 10277 where the clock gives 10227, one digit off,
;; so 50 baud is about 0.5% slow.
;; Also: BAUDO (K64R1, K64R2, K64R3)
BaudRates:
.if REVISION = 1
    .word 10000 - START_BIT_LATENCY              ; 50 baud
    .word 6667 - START_BIT_LATENCY               ; 75
    .word 4545 - START_BIT_LATENCY               ; 110
    .word 3715 - START_BIT_LATENCY               ; 134.6
    .word 3333 - START_BIT_LATENCY               ; 150
    .word 1667 - START_BIT_LATENCY               ; 300
    .word 833 - START_BIT_LATENCY                ; 600
    .word 417 - START_BIT_LATENCY                ; 1200
    .word 278 - START_BIT_LATENCY                ; 1800
    .word 208 - START_BIT_LATENCY                ; 2400
.endif
.if REVISION >= 2
    .word 10277 - START_BIT_LATENCY              ; 50 baud
    .word 6818 - START_BIT_LATENCY               ; 75
    .word 4649 - START_BIT_LATENCY               ; 110
    .word 3800 - START_BIT_LATENCY               ; 134.6
    .word 3409 - START_BIT_LATENCY               ; 150
    .word 1705 - START_BIT_LATENCY               ; 300
    .word 852 - START_BIT_LATENCY                ; 600
    .word 426 - START_BIT_LATENCY                ; 1200
    .word 284 - START_BIT_LATENCY                ; 1800
    .word 213 - START_BIT_LATENCY                ; 2400
.endif

.endscope

.scope Interrupts continued

;; Timer B's NMI, in the middle of a received bit: samples the bit, starts the timer again to reach the next bit's
;; middle, one bit time from this one, and takes the bit through <Rs232::ReceiveBit>.
;;
;; The timer counts down from $FFFF after it runs out, so its count says how long ago that was; the new count is
;; <Rs232::BitTime>, the bit time, less that and the <RELOAD_CYCLES> the reload takes (one more with carry clear, as the
;; interrupted code left it). The interrupts are turned on again before the bit is taken.
;; In: carry = as the interrupted code left it
;; Out: Rs232::ReceivedBit = the bit, 0 or 1
;; Also: T2NMI (K64R1, K64R2, K64R3)
.proc SampleBit
    lda Cia2PortB
    and #RECEIVED_DATA
    sta Rs232::ReceivedBit

    ; The next bit's middle.
    lda Cia2TimerB                  ; the count since the timer ran out
    sbc #RELOAD_CYCLES
    adc Rs232::BitTime
    sta Cia2TimerB
    lda Cia2TimerBHigh
    adc Rs232::BitTime + 1
    sta Cia2TimerBHigh
    lda #CIA_TIMER_LOAD | CIA_TIMER_START
    sta Cia2ControlB

    ; The interrupts back on, and the latch at $FFFF for the next count.
    lda Rs232::EnabledInterrupts
    sta Cia2InterruptControl
    lda #LATCH_FROM_TOP
    sta Cia2TimerB
    sta Cia2TimerBHigh
    jmp Rs232::ReceiveBit
.endproc

;; FLAG's NMI, at a start bit's edge: starts timer B to reach the start bit's middle, half a bit's time less
;; <START_BIT_LATENCY>, switches <Rs232::EnabledInterrupts> from FLAG's interrupt to timer B's, and sets the bits to
;; count.
;;
;; The half bit's time is <Rs232::HalfBitTime>, which RS-232's OPEN set; in 901227-01 that is only for a baud rate code
;; of 0, the rate a program gives, and the other codes read <Rs232::BaudRates> here.
;; Out: Rs232::ReceiveBitCount = <Rs232::WordBits>, Rs232::EnabledInterrupts = timer B's interrupt on and FLAG's off
;; Keeps: Y
;; Also: FLNMI (K64R1, K64R2, K64R3)
.proc StartBitTimer
    .if REVISION = 1
    lda Rs232::Control
    and #Rs232::CONTROL_BAUD_RATE
    bne SetBaudTimer
    .endif
    lda Rs232::HalfBitTime
    sta Cia2TimerB
    lda Rs232::HalfBitTime + 1
    .if REVISION = 1
    jmp SetTimerHigh

    ;; A baud rate code of 1 to 15: half a bit's time from <Rs232::BaudRates>. A code of 11 to 15 reads the code after
    ;; the table.
    ;; Also: NNMI42 (K64R1)
    SetBaudTimer:
    asl a
    tax
    lda Rs232::BaudRates - 2,x
    sta Cia2TimerB
    lda Rs232::BaudRates - 1,x

    ;; The half bit's time's high byte.
    ;; Also: NNMI50 (K64R1)
    SetTimerHigh:
    .endif
    sta Cia2TimerBHigh
    lda #CIA_TIMER_LOAD | CIA_TIMER_START
    sta Cia2ControlB

    ; FLAG's interrupt off and timer B's on, as NmiHandler turns them on again.
    lda #CIA_INTERRUPT_TIMER_B | CIA_INTERRUPT_FLAG
    eor Rs232::EnabledInterrupts
    sta Rs232::EnabledInterrupts

    ; The latch at $FFFF for SampleBit, and the bits to count.
    lda #LATCH_FROM_TOP
    sta Cia2TimerB
    sta Cia2TimerBHigh
    ldx Rs232::WordBits
    stx Rs232::ReceiveBitCount
    rts
.endproc

.endscope

.if REVISION >= 2
.scope Rs232 continued

;; Works out the bit time, <BitTime>, in 901227-02 and -03: twice <HalfBitTime>, the half bit's time less
;; <START_BIT_LATENCY>, plus twice <START_BIT_LATENCY>. RS-232's OPEN calls it with the low byte doubled.
;; In: A = <HalfBitTime> shifted left, carry = its bit 7
;; Out: BitTime = the bit time, in clock cycles
;; Also: POPEN (K64R2, K64R3)
.proc SetBitTime
    tax
    lda HalfBitTime + 1
    rol a
    tay
    txa
    adc #START_BIT_LATENCY + START_BIT_LATENCY
    sta BitTime
    tya
    adc #0
    sta BitTime + 1
    rts
.endproc

    ; Two bytes the patch leaves unused.
    nop
    nop

.endscope
.endif

.scope Interrupts continued

;; Runs the IRQ handler as if an IRQ had come, for the tape: the caller pushes the address to return to, and the
;; handler's RTI returns there.
;;
;; PHP pushes P with the break flag set, as BRK's would be; clearing it makes <Irq> take this for an IRQ. Falls into
;; <Irq>.
;; Calls: <IrqVector>
;; Also: SIMIRQ (K64R1, K64R2, K64R3)
.proc SimulateIrq
    php
    pla
    and #<~BREAK_FLAG
    pha
    ; Falls into Irq.
.endproc

;; The target of the processor's IRQ vector, which BRK shares: saves A, X and Y, then goes on through <BreakVector> for
;; a BRK, or through <IrqVector> for an IRQ, telling them apart by the break flag in the P the processor pushed.
;;
;; The kernal's IRQ handlers end by restoring Y, X and A and returning from the interrupt, as <NmiHandler::Return> does.
;; The default IRQ handler is <Jiffy>, about 60 times a second (60 from 901227-02; in -01 about 61.4 on an NTSC 64 and
;; 59.1 on a PAL one); the default for BRK is <NmiHandler::Break>.
;; Calls: <BreakVector>, <IrqVector>
;; Also: PULS (K64R1, K64R2, K64R3)
.proc Irq
    pha
    txa
    pha
    tya
    pha
    tsx
    lda StackedFlags,x
    and #BREAK_FLAG
    beq NotBreak
    jmp (BreakVector)

    ;; An IRQ: through <IrqVector>.
    ;; Also: PULS1 (K64R1, K64R2, K64R3)
    NotBreak:
    jmp (IrqVector)
.endproc

.endscope

.if REVISION >= 2
; Start-up's part here: the patches of 901227-02 that tell a PAL 64 from an NTSC one, which Commodore's listing calls
; "universal".
.scope Startup continued

;; The VIC-II's raster compare line in the editor's start-up values from 901227-02, 311 ($137): a PAL screen has 312
;; lines, 0 to 311, and an NTSC one 263, so only a PAL VIC-II reaches it.
PAL_ONLY_LINE = 311

;; CINT's target, and the reset's, in 901227-02 and -03: sets the screen editor up through <Editor::Initialize>, finds
;; whether the VIC-II is a PAL or an NTSC one, and sets the jiffy timer for it.
;;
;; <Editor::Initialize> sets the VIC-II's raster compare to <PAL_ONLY_LINE> and clears its interrupt flags, and then
;; clears the screen. This waits for a raster line whose low byte is 0, and takes the raster interrupt's flag as
;; <PalSystem>: 1 if the raster has reached line 311, on a PAL 64, 0 on an NTSC one. The VIC-II's interrupts are off, so
;; the flag raises no IRQ. Then <InitializeIo::StartJiffyTimer> starts the jiffy timer at the standard's count.
;; Out: PalSystem = 1 for PAL, 0 for NTSC
;; Also: PCINT (K64R2, K64R3)
.proc InitializeEditor
    jsr Editor::Initialize

    ;; Waits for line 0 or 256.
    ;; Also: P0010 (K64R2, K64R3)
    WaitForLine:
    lda VicRaster                   ; the raster line's low byte
    bne WaitForLine
    lda VicInterruptFlags
    and #VIC_INTERRUPT_RASTER
    sta PalSystem
    jmp InitializeIo::StartJiffyTimer
.endproc

;; Turns CIA 1's timer A interrupt on and starts the timer, free-running, keeping the time of day clock's 50 Hz bit;
;; then pulls the serial bus's CLK, in 901227-02 and -03 (-01 does the same in <InitializeIo::StartJiffyTimer>).
;;
;; Commodore's -02 listing jumps to <Serial::PullClock> here, saying it releases the clock line, which it pulls, as the
;; -01 listing's <InitializeIo::StartJiffyTimer> does; the -03 listing jumps to <Serial::ReleaseClock>, which would
;; release it, marking the change "901227-03". The -03 chip still jumps to <Serial::PullClock>, at $FF7D, so all three
;; pull CLK.
;; Keeps: X, Y
;; Also: PIOKEY (K64R2, K64R3)
.proc StartJiffyInterrupt
    lda #CIA_INTERRUPTS_ON | CIA_INTERRUPT_TIMER_A
    sta Cia1InterruptControl
    lda Cia1ControlA
    and #CIA_TOD_50_HZ
    ora #CIA_TIMER_LOAD | CIA_TIMER_START
    sta Cia1ControlA
    jmp Serial::PullClock           ; pulls CLK; the -03 listing jumps to ReleaseClock
.endproc

.endscope
.endif
