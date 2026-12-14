; retrocore: style=strict
;; LISA BOOT ROM: THE SECONDARY TESTS
;;
;; The secondary tests from $FE0774, so far to $FE0E01 (LBRM84, sections 2.6 to 2.9): the I/O board's parallel port VIA,
;; the screen memory, the keyboard VIA and the COPS's reset codes, then the rest of the processor board, its video and
;; its parity logic. From the memory tests on, the tests are still in BootRom.Code.asm. Memory's first 2K works by now,
;; so routines here may use the stack; the tests still pass from one to the next by branches. Most tests repeat while
;; the tests loop (<StatusBit::LOOPING>), which the monitor's loop-on-test option enters at a test through <LoopTests>.

;; The secondary tests (LBRM84, sections 2.6 to 2.12), from <TestLowMemory>: the I/O board, the screen memory,
;; the keyboard, the rest of the processor board and all of memory, then the rest of the I/O board and the I/O
;; slots. Starts by resetting the serial controller; if the I/O board doesn't answer, <IoBoardMissing> notes it and
;; goes on with what can be tested.
SecondaryTests:
    lea [IoBoardMissing,pc],a3
    move.l a3,[BusErrorVector].w
    bsr.w ResetScc
    ; Falls into TestParallelVia.

;; Tests the parallel port's VIA, which sets the contrast (LBRM84, section 2.6): its timer 1 latches hold every
;; value. When it works, turns the contrast off, so that the screen memory test doesn't show; then tests the screen
;; memory. A bus error notes the VIA's error code.
.proc TestParallelVia
    lea [BusError,pc],a3
    move.l a3,[BusErrorVector].w
    movea.l #ParallelVia + PARALLEL_VIA_STRIDE * Via::TIMER_1_LATCH_LOW,a0
    moveq #PARALLEL_VIA_STRIDE,d0
    lea [Tested,pc],a6
    bra TestViaRegisters
    Tested:
    beq Works
    bset #StatusBit::PARALLEL_VIA_ERROR,d7
    tst.l d7
    bmi TestParallelVia
    bra Done
    Works:
    tst.l d7
    bmi TestParallelVia
    lea [Done,pc],a4
    bra SetContrastOff
    Done:
    bra TestScreenMemory

    ; A bus error reaching the VIA.
    BusError:
    moveq #STATUS_ERROR_CODE + StatusBit::PARALLEL_VIA_ERROR,d0
    bset #StatusBit::PARALLEL_VIA_ERROR,d7
    bra.w IoBoardBusError
.endproc

;; Tests that two of a VIA's registers each hold every value from $FF down to 0 without changing the other.
;; In: a0 = the first register; d0 = the distance to the second; a6 = where to return
;; Out: d0 = 1 if a value read back wrong, 0 if not; zero = set if the registers work
.proc TestViaRegisters
    movea.l a0,a1
    adda.l d0,a1
    moveq #$00,d0
    clr.b d2
    clr.b [a0]
    clr.b [a1]
    move.w #$00FF,d3
    lea [Done,pc],a4
    bra Value
    Done:
    jmp [a6]

    ; Each value goes into the first register, then the second, with both checked at each step.
    Value:
    cmp.b [a0],d2
    bne Wrong
    cmp.b [a1],d2
    bne Wrong
    move.b d3,[a0]
    cmp.b [a1],d2
    bne Wrong
    cmp.b [a0],d3
    bne Wrong
    move.b d3,[a1]
    cmp.b [a0],d3
    bne Wrong
    cmp.b [a1],d3
    bne Wrong
    move.b d3,d2
    dbf d3,Value
    bra Checked
    Wrong:
    addq.w #1,d0
    Checked:
    tst.w d0
    jmp [a4]
.endproc

;; Sets the contrast to its default, $80.
;; In: a4 = where to return
SetDefaultContrast:
    move.b #DEFAULT_CONTRAST,d0
    bra SetContrast

;; Turns the contrast off, $FF, which hides the screen.
;; In: a4 = where to return
SetContrastOff:
    moveq #-$01,d0
    ; Falls into SetContrast.

;; Sets the contrast (LBRM84, appendix C): puts the value on the parallel port VIA's port A and raises its PB7,
;; which loads the contrast latch, with PB2 high.
;; In: d0 = the contrast, 0 for full on to $FF for off; a4 = where to return
SetContrast:
    movea.l #ParallelVia,a0
    move.b #$84,[PARALLEL_VIA_STRIDE * Via::DIRECTION_B,a0]
    move.b #$04,[a0]
    move.b #$FF,[PARALLEL_VIA_STRIDE * Via::DIRECTION_A,a0]
    move.b d0,[PARALLEL_VIA_STRIDE * Via::PORT_A,a0]
    bset #$07,[a0]
    jmp [a4]

;; Tests the screen memory, the 32K at the top of memory (LBRM84, section 2.7). If it fails, notes a memory error and
;; tries each 32K below it, from the top down to the one above address 0, for one that works, and moves the screen
;; there; if none works, the screen stays where it was. The results note the failing memory. Then goes on to
;; <ScreenTested>.
.proc TestScreenMemory
    movea.l [ScreenBase].w,a0
    movea.l [MemorySize].w,a1
    lea [Tested,pc],a4
    bra.w TestMemory
    Tested:
    beq ScreenTested
    bset #StatusBit::MEMORY_ERROR,d7
    bsr.w PrepareMemoryTest
    bsr NoteMemoryErrors

    ; The 32K pages below, from the top down.
    movea.l [ScreenBase].w,a1
    movea.l a1,a0
    movea.l #SCREEN_SIZE,a2
    suba.l a2,a0
    TryPage:
    movem.l a0-a2,-[a7]
    lea [PageTested,pc],a4
    bra.w TestMemory
    PageTested:
    movem.l [a7]+,a0-a2
    beq Found
    move.l a0,d4
    bsr NoteMemoryErrors
    movea.l a0,a1
    suba.l a2,a0
    move.l a0,d0
    bgt TryPage
    bra ScreenTested
    Found:
    move.l a0,[ScreenBase].w
    bsr ShowScreen
    bra ScreenTested
.endproc

;; Adds a memory test's failing bits to the results: the word for the 128K the address is in, at <MemoryTestResults>,
;; gets the bits of both halves of the mask.
;; In: d3 = the bits that failed, a long word's; d4 = the address; a3 = <MemoryTestResults>
.proc NoteMemoryErrors
    ;; The shift from an address to its 128K block.
    BLOCK_SHIFT = 17

    moveq #BLOCK_SHIFT,d1
    lsr.l d1,d4
    add.w d4,d4
    move.l d3,d1
    swap d3
    or.w d1,d3
    or.w d3,[$00,a3,d4.w]
    rts
.endproc

;; Points the video latch at the screen: the physical 32K page of <ScreenBase>, as memory is mapped from its bottom.
.proc ShowScreen
    move.l [ScreenBase].w,d2
    move.l [MemorySize].w,d1
    sub.l d2,d1
    move.l [MemoryTop].w,d0
    sub.l d1,d0
    lsr.l #8,d0
    lsr.l #VIDEO_PAGE_SHIFT - 8,d0
    move.b d0,[VideoLatch]
    rts
.endproc

;; The screen memory is tested: redraws the screen, shows the revision, sets the default contrast, and goes on to the
;; keyboard VIA (LBRM84, section 2.8).
ScreenTested:
    bsr.w L_FE30D6
    bsr ShowRevision
    lea [TestKeyboardVia,pc],a4
    bra.w SetDefaultContrast

;; Tests the keyboard VIA (LBRM84, section 2.8): its timer 1 latches hold every value. A bus error goes to
;; <KeyboardViaBusError>.
.proc TestKeyboardVia
    lea [KeyboardViaBusError,pc],a3
    move.l a3,[BusErrorVector].w
    movea.l #KeyboardVia + KEYBOARD_VIA_STRIDE * Via::TIMER_1_LATCH_LOW,a0
    moveq #KEYBOARD_VIA_STRIDE,d0
    lea [Tested,pc],a6
    bra.w TestViaRegisters
    Tested:
    beq Works
    bset #StatusBit::KEYBOARD_VIA_ERROR,d7
    tst.l d7
    bmi TestKeyboardVia
    bra.w ReportResults
    Works:
    tst.l d7
    bmi TestKeyboardVia
    bra StartCops
.endproc

;; Draws the ROM's revision letter at the top right of the screen (LBRM84, section 2.8).
.proc ShowRevision
    ;; The scan line above the letter's cell: the cell starts a line below it, with a blank line on top.
    ROW = 3

    ;; The byte column the letter goes in.
    COLUMN = 80

    move.b [RomRevision,pc],d0
    moveq #ROW,d5
    moveq #COLUMN,d6
    bsr.w L_FE373A
    rts
.endproc

;; Sets up the keyboard VIA and sends the COPS its first commands (LBRM84, section 2.8). If a command times out,
;; notes the I/O board's COPS error. Then, with no error in status bits 0 to 20 (a memory error doesn't count),
;; reads the COPS's reset codes; otherwise reports the results. A bus error goes to <CopsBusError>.
.proc StartCops
    lea [CopsBusError,pc],a3
    move.l a3,[BusErrorVector].w
    bsr SendFirstCommands
    bcs Failed
    tst.l d7
    bmi StartCops
    move.l d7,d0
    andi.l #$001FFFFF,d0
    beq.w ReadResetCodes
    bra.w ReportResults
    Failed:
    bset #StatusBit::IO_COPS_ERROR,d7
    tst.l d7
    bmi StartCops
    bra.w ReportResults
.endproc

;; A bus error reaching the keyboard VIA while the COPS is set up or read: notes the I/O board COPS's error code.
CopsBusError:
    moveq #STATUS_ERROR_CODE + StatusBit::IO_COPS_ERROR,d0
    ; Falls into IoBoardBusError.

;; A bus error reaching the I/O board: notes it, then saves the exception's frame and reports the results.
;; In: d0 = the error code of the device that failed
IoBoardBusError:
    bset #StatusBit::IO_CARD_ERROR,d7
    bra.w Exceptions::SaveLongFrame

;; Sets up the keyboard VIA, with port A latched and its interrupts off and clear, then sends the COPS the commands
;; that turn its I/O port on, turn the mouse off, and set the NMI key's code to 0 (LHRM83, figure 2-14 and the
;; mouse's commands).
;; Out: carry = set if a command timed out
.proc SendFirstCommands
    ;; The COPS's command to turn its I/O port on.
    PORT_ON = $00

    ;; The COPS's command to turn mouse interrupts off.
    MOUSE_OFF = $70

    ;; The COPS's command to set the NMI key's code's high nibble, here to 0.
    NMI_HIGH = $50

    ;; The COPS's command to set the NMI key's code's low nibble, here to 0.
    NMI_LOW = $60

    movea.l #KeyboardVia,a0
    move.b #$01,[KEYBOARD_VIA_STRIDE * Via::AUXILIARY_CONTROL,a0]
    ori.b #$09,[KEYBOARD_VIA_STRIDE * Via::PERIPHERAL_CONTROL,a0]
    move.b #$7F,[KEYBOARD_VIA_STRIDE * Via::INTERRUPT_ENABLE,a0]
    move.b #$7F,[KEYBOARD_VIA_STRIDE * Via::INTERRUPT_FLAGS,a0]
    clr.w d0
    bsr SendCopsCommand
    bcs Done
    moveq #MOUSE_OFF,d0
    bsr SendCopsCommand
    bcs Done
    moveq #NMI_HIGH,d0
    bsr SendCopsCommand
    bcs Done
    moveq #NMI_LOW,d0
    bsr SendCopsCommand
    Done:
    rts
.endproc

;; Sends the COPS a command byte, with interrupts masked (LBRM84, appendix C): puts the byte on the keyboard VIA's
;; port A, waits for the COPS to pull PB6 low, twice with a pause between, drives port A until PB6 goes high, then
;; releases port A and enables the CA1 interrupt.
;; In: d0 = the command
;; Out: carry = set if the COPS didn't answer in time, otherwise as it was
;; Keeps: d0-d4, a0-a2
.proc SendCopsCommand
    ;; Port B's bit that the COPS pulls low when it is ready.
    COPS_READY = 6

    ;; How long to wait for each of the COPS's answers, in loops.
    TIMEOUT = $061A

    movem.l d0-d4/a0-a2,-[a7]
    move sr,-[a7]
    ori #$0700,sr
    movea.l #KeyboardVia,a0
    movea.l a0,a1
    movea.l a0,a2
    adda.w #KEYBOARD_VIA_STRIDE * Via::DIRECTION_A,a2
    moveq #$40,d2
    moveq #-$01,d3
    moveq #COPS_READY,d4
    move.b d0,[KEYBOARD_VIA_STRIDE * Via::PORT_A_NO_HANDSHAKE,a0]
    move.w #TIMEOUT,d1
    WaitReady:
    subq.w #1,d1
    beq TimedOut
    btst d4,[a1]
    bne WaitReady

    ; A pause, then PB6 low again.
    mulu #$0001,d0
    move.w #TIMEOUT,d1
    WaitReadyAgain:
    subq.w #1,d1
    beq TimedOut
    btst d4,[a1]
    bne WaitReadyAgain

    ; Drives port A until PB6 goes high.
    move.b d3,[a2]
    move.w #TIMEOUT,d1
    WaitTaken:
    subq.w #1,d1
    beq TimedOut
    btst d4,[a1]
    beq WaitTaken
    moveq #$0A,d0
    Pause:
    subq.w #1,d0
    bgt Pause
    clr.b [a2]
    move.b #$82,[KEYBOARD_VIA_STRIDE * Via::INTERRUPT_ENABLE,a0]
    bra Sent
    TimedOut:
    move [a7]+,sr
    ori #$01,ccr
    bra Restore
    Sent:
    move [a7]+,sr
    Restore:
    movem.l [a7]+,d0-d4/a0-a2
    rts
.endproc

;; Reads the COPS's reset codes (LBRM84, section 2.8; LHRM83, figure 2-16) into <CopsResetCodes>: first those
;; already waiting, then those after a reset of the COPS. Each code that follows $80 says something: $FF the
;; keyboard's COPS failed, $FE the I/O board's, $FD the keyboard unplugged, $DF or less the keyboard's ID, saved at
;; <KeyboardId>. $87 says the mouse is plugged in, and $07 that it isn't. With neither $FD nor an ID, notes the
;; keyboard disconnected; when the last mouse code is $07, notes the mouse disconnected (no mouse code notes
;; nothing). The codes already waiting are only kept, not read for these. A COPS error ends the tests; otherwise the
;; speaker clicks and the processor board's tests go on.
.proc ReadResetCodes
    ;; The code before each reset code.
    RESET = $80

    ;; The reset code for a failure of the keyboard's COPS.
    KEYBOARD_COPS_FAILED = $FF

    ;; The reset code for a failure of the I/O board's COPS.
    IO_COPS_FAILED = $FE

    ;; The reset code for the keyboard unplugged.
    KEYBOARD_UNPLUGGED = $FD

    ;; The highest reset code that is a keyboard's ID.
    LAST_KEYBOARD_ID = $DF

    ;; The code for the mouse plugged in.
    MOUSE_PLUGGED = $87

    ;; The code for the mouse unplugged.
    MOUSE_UNPLUGGED = $07

    ;; The end of <CopsResetCodes>, where the codes stop.
    CODES_END = CopsResetCodes + 16

    movea.l [CopsCodeNext].w,a1
    movea.w #CODES_END,a2

    ; The codes waiting, until none comes.
    Drain:
    bsr NextCode
    bcc Drain

    ; Then holds the COPS in reset: D1 notes the reset released, D3 the keyboard's code (1 unplugged, 2 an ID), D4
    ; the mouse's (1 plugged, 2 unplugged).
    bsr.w HoldCopsReset
    clr.l d1
    clr.l d3
    clr.l d4
    bsr NextCode
    bcs NoneCame
    Code:
    cmpi.b #RESET,d0
    beq ResetCode
    cmpi.b #MOUSE_PLUGGED,d0
    beq MousePlugged
    cmpi.b #MOUSE_UNPLUGGED,d0
    bne Next
    moveq #$02,d4
    Next:
    bsr NextCode
    bcs NoneCame
    bra Code
    MousePlugged:
    moveq #$01,d4
    bsr NextCode
    bcs NoneCame
    cmpi.b #MOUSE_UNPLUGGED,d0
    bne Code
    moveq #$02,d4
    bra Next

    ; The code after $80.
    ResetCode:
    bsr NextCode
    bcs NoneCame
    cmpi.b #KEYBOARD_UNPLUGGED,d0
    bne NotUnplugged
    moveq #$01,d3
    bra Next
    NotUnplugged:
    cmpi.b #LAST_KEYBOARD_ID,d0
    bhi NotId
    move.b d0,[KeyboardId].w
    moveq #$02,d3
    bra Next
    NotId:
    cmpi.b #KEYBOARD_COPS_FAILED,d0
    bne NotKeyboardCops
    bset #StatusBit::KEYBOARD_COPS_ERROR,d7
    NotKeyboardCops:
    cmpi.b #IO_COPS_FAILED,d0
    bne NotIoCops
    bset #StatusBit::IO_COPS_ERROR,d7
    NotIoCops:
    bra Next

    ; Reads the next code.
    NextCode:
    bsr ReadCopsCode
    rts

    ; No code came: the first time, releases the COPS from reset and waits for it.
    NoneCame:
    tst.b d1
    bne Finish
    bsr.w ReleaseCopsReset
    moveq #$01,d1
    bsr ReadCopsCode
    bcc Code
    Finish:
    tst.b d3
    bne KeyboardFound
    bset #StatusBit::KEYBOARD_DISCONNECTED,d7
    KeyboardFound:
    tst.b d4
    beq Noted
    subq.w #1,d4
    beq Noted
    bset #StatusBit::MOUSE_DISCONNECTED,d7
    bra Noted

    ; Unreachable.
    bset #StatusBit::IO_OR_KEYBOARD_ERROR,d7
    bra Noted
    bset #StatusBit::IO_COPS_ERROR,d7

    Noted:
    move.l a1,[CopsCodeNext].w
    move.l d7,d0
    andi.l #$00183000,d0
    tst.l d0
    bne.w ReportResults
    bra KeyboardReady
.endproc

;; Reads a code from the COPS into a buffer, waiting a while for the keyboard VIA's CA1 flag.
;; In: a1 = where it goes; a2 = the buffer's end
;; Out: d0 = the code; a1 = after it; carry = set if none came or the buffer is full
.proc ReadCopsCode
    ;; How long to wait for a code, in loops.
    TIMEOUT = $01FF

    cmpa.l a1,a2
    beq Failed
    move.l #TIMEOUT,d2
    movea.l #KeyboardVia,a0
    Wait:
    move.b [KEYBOARD_VIA_STRIDE * Via::INTERRUPT_FLAGS,a0],d0
    btst #$01,d0
    bne Read
    subq.w #1,d2
    bne Wait
    Failed:
    ori #$01,ccr
    rts
    Read:
    move.b [KEYBOARD_VIA_STRIDE * Via::PORT_A,a0],d0
    move.b d0,[a1]+
    rts
.endproc

;; Holds the COPS in reset, with the keyboard VIA's PB0 low, and waits.
;; Out: a0 = <KeyboardVia>
HoldCopsReset:
    movea.l #KeyboardVia,a0
    bclr #$00,[a0]
    ori.b #$01,[KEYBOARD_VIA_STRIDE * Via::DIRECTION_B,a0]
    move.l #$00000BB8,d0
    bsr Delay
    rts

;; Releases the COPS from reset, with PB0 high, and waits for it to start.
;; In: a0 = <KeyboardVia>
ReleaseCopsReset:
    bset #$00,[a0]
    bsr DelayForCops
    rts

;; Waits 25,000 loops of <Delay>.
DelayShort:
    move.l #$000061A8,d0
    bra Delay

;; Waits 1,250,000 loops of <Delay>.
DelayLong:
    move.l #$001312D0,d0
    bra Delay

;; Waits 425,000 loops of <Delay>, for the COPS to start.
DelayForCops:
    move.l #$00067C28,d0
    ; Falls into Delay.

;; Waits, counting down.
;; In: d0 = how many loops
;; Out: d0 = 0
Delay:
    subq.l #1,d0
    bne Delay
    rts

;; The keyboard is ready: clicks the speaker, which also sets the volume, then tests the video (LBRM84, section
;; 2.8).
KeyboardReady:
    bsr Click
    bra.w TestVideo

;; Clicks the speaker: a beep of the shortest length, at volume 8, which puts 4 in PB1 to PB3 (LBRM84's default
;; volume, 4).
Click:
    move.b #$a0,d0
    moveq #$00,d1
    moveq #$08,d2
    ; Falls into Beep.

;; Beeps the speaker (LBRM84, appendix C).
;; In: d0 = the tone's period, up to $AA for 333 Hz; d1 = the length, in half milliseconds after the first; d2 = the
;;     volume, 0 to $E in steps of 2
;; Keeps: d3, a0, a4
.proc Beep
    movem.l d3/a0/a4,-[a7]
    lea [Done,pc],a4
    bra SoundTone
    Done:
    movem.l [a7]+,d3/a0/a4
    rts
.endproc

;; Sounds a tone on the speaker, as <Beep> does: sets the volume on the keyboard VIA's PB1 to PB3, then shifts a
;; square wave out of its shift register at timer 2's rate for the length, and stops it. With a floppy controller ROM
;; whose ID has bit 7 set and bit 5 clear, the period is a quarter longer.
;; In: d0 = the tone's period; d1 = the length; d2 = the volume, in bits 1 to 3; a4 = where to return
;; Out: d1 = -1, in the low word
.proc SoundTone
    ;; Inner loops in each step of the length.
    STEP = $00D0

    movea.l #KeyboardVia,a0
    ori.b #$0E,[KEYBOARD_VIA_STRIDE * Via::DIRECTION_B,a0]
    andi.b #$F1,[a0]
    or.b d2,[a0]
    andi.b #$E3,[KEYBOARD_VIA_STRIDE * Via::AUXILIARY_CONTROL,a0]
    ori.b #$10,[KEYBOARD_VIA_STRIDE * Via::AUXILIARY_CONTROL,a0]
    tst.b [FloppyRomId]
    bpl Period
    btst #$05,[FloppyRomId]
    bne Period
    move.b d0,d3
    lsr.b #2,d3
    add.b d3,d0
    Period:
    move.b d0,[KEYBOARD_VIA_STRIDE * Via::TIMER_2_LOW,a0]
    move.b #$0F,[KEYBOARD_VIA_STRIDE * Via::SHIFT,a0]
    Step:
    move.w #STEP,d3
    Wait:
    dbf d3,Wait
    dbf d1,Step
    andi.b #$E3,[KEYBOARD_VIA_STRIDE * Via::AUXILIARY_CONTROL,a0]
    jmp [a4]
.endproc

;; The handlers for bus errors while the I/O board is tested: with no serial controller, notes serial port B's error
;; and tests the parallel port VIA; with no parallel port VIA, notes its error, reads the keyboard VIA and tests the
;; screen memory. A bus error from that read, or from setting the contrast through the missing parallel port VIA,
;; notes an error of the processor board's selection logic and reports the results.
.proc IoBoardMissing
    bset #StatusBit::SERIAL_B_ERROR,d7
    movea.w #InitialStack,a7
    lea [NoParallelVia,pc],a3
    move.l a3,[BusErrorVector].w
    movea.l #ParallelVia,a0
    tst.b [a0]
    bra.w TestParallelVia
    NoParallelVia:
    bset #StatusBit::PARALLEL_VIA_ERROR,d7
    lea [NoKeyboardVia,pc],a3
    move.l a3,[BusErrorVector].w
    movea.l #KeyboardVia,a0
    tst.b [a0]
    bra.w TestScreenMemory
    NoKeyboardVia:
    bset #StatusBit::CPU_SELECT_ERROR,d7
    bra.w ReportResults
.endproc

;; Draws the test screen, marks the processor board's icon, then tests the video.
TestVideo:
    bsr.w L_FE3180
    movea.w #PROCESSOR_ICON,a1
    bsr.w L_FE3574
    ; Falls into TestRetrace.

;; Tests the video (LBRM84, section 2.9): the vertical retrace interrupt latches, in time, and clears; then the serial
;; number reads from the video PROM, at <SerialNumber>. A failure notes a video error.
.proc TestRetrace
    ;; How long to wait for the retrace, in loops.
    TIMEOUT = $0DF4

    movea.l #RetraceInterruptOff,a3
    movea.l #RetraceInterruptOn,a4
    movea.l #Status + 1,a5
    move.w #TIMEOUT,d0
    moveq #STATUS_RETRACE,d2
    tst.w [a3]
    tst.w [a4]
    Wait:
    btst d2,[a5]
    beq Latched
    dbf d0,Wait
    bra Failed

    ; Clearing the interrupt must set the bit again.
    Latched:
    tst.w [a3]
    tst.w [a4]
    btst d2,[a5]
    beq Failed
    tst.w [a3]
    bra ReadSerial
    Failed:
    bset #StatusBit::VIDEO_ERROR,d7
    tst.l d7
    bmi TestRetrace
    bra.w ReportResults
    ReadSerial:
    movea.w #SerialNumber,a0
    bsr ReadSerialNumber
    bcc Failed
    tst.w [RetraceInterruptOff]
    tst.l d7
    bmi TestRetrace
    bra.w TestParityLogic
.endproc

;; Reads the system's serial number from the video PROM (LBRM84, appendix C). The PROM gives a bit of it in bit 15 of
;; each MMU register read, as the video scans; the routine waits for the vertical retrace, reads 14 runs of 8 words,
;; timed, into a frame on the stack, then finds the number in each half: a byte of $FF, then 6 more bytes. Each byte
;; is saved as two nibbles, a word. The digits at bytes $18 to $1A, a decimal number, must match the sum of the
;; nibbles at bytes 0 to $17 and $1B, less the two $FF bytes'. Masks interrupts meanwhile.
;; In: a0 = where the number goes: 28 bytes, a nibble each
;; Out: carry = set if the number read and matched its check
;; Keeps: d7, a0
.proc ReadSerialNumber
    ;; The frame: the runs read, then where the number goes and the count of runs.
    FRAME = $00E8

    ;; The bytes of one half of the runs.
    HALF = $0070

    ;; Runs in each half.
    RUNS = 7

    movem.l d7/a0,-[a7]
    move sr,-[a7]
    ori #$0700,sr
    movea.l #SpecialSegmentLimit,a1
    movea.l #Status + 1,a2
    link a6,#-FRAME
    lea [-FRAME,a6],a3
    lea [KasText,pc],a4
    move.l a0,[-$0008,a6]
    moveq #STATUS_RETRACE,d1
    move.l #RUNS,[-$0004,a6]
    clr.w [RetraceInterruptOff]
    clr.w [RetraceInterruptOn]
    WaitRetrace:
    btst d1,[a2]
    bne WaitRetrace

    ; The first half's runs, each 8 words and a timed pause.
    FirstHalf:
    movem.w [a1],d0-d7
    movem.w d0-d7,[a3]
    addq.l #8,a3
    addq.l #8,a3
    nop
    moveq #$08,d0
    subq.l #1,[-$0004,a6]
    PauseFirst:
    dble d0,PauseFirst
    bgt FirstHalf

    ; A longer pause, then the second half's.
    move.l #RUNS,[-$0004,a6]
    move.w #$00AB,d0
    PauseBetween:
    dbf d0,PauseBetween
    SecondHalf:
    movem.w [a1],d0-d7
    movem.w d0-d7,[a3]
    addq.l #8,a3
    addq.l #8,a3
    nop
    moveq #$08,d0
    subq.l #1,[-$0004,a6]
    PauseSecond:
    dble d0,PauseSecond
    bgt SecondHalf
    clr.w [RetraceInterruptOff]

    ; The number in each half; D4 is cleared if it isn't found.
    moveq #$01,d4
    lea [-FRAME,a6],a3
    movea.l a3,a4
    adda.w #HALF,a4
    bsr.w FindSerialStart
    tst.w d4
    beq Done
    bsr.w ReadSerialBytes
    lea [-FRAME,a6],a3
    adda.w #HALF,a3
    movea.l a3,a4
    adda.w #HALF,a4
    bsr.w FindSerialStart
    tst.w d4
    beq Done
    bsr.w ReadSerialBytes

    ; The check: the decimal number at bytes $18 to $1A.
    movea.l [-$0008,a6],a0
    clr.w d0
    move.b [$0018,a0],d0
    move.w #100,d2
    mulu d2,d0
    move.b [$0019,a0],d1
    move.w #10,d2
    mulu d2,d1
    add.w d1,d0
    move.b [$001A,a0],d1
    add.w d1,d0

    ; The sum of bytes 0 to $17 and $1B, less the four nibbles of $F the two starts gave.
    clr.w d1
    clr.w d2
    clr.w d3
    Sum:
    move.b [$00,a0,d1.w],d3
    add.w d3,d2
    addq.w #1,d1
    cmpi.w #$0018,d1
    bne Sum
    move.b [$001B,a0],d3
    add.w d3,d2
    subi.w #4 * $0F,d2
    cmp.w d0,d2
    beq Done
    clr.w d4
    Done:
    unlk a6
    move [a7]+,sr
    movem.l [a7]+,d7/a0
    clr.w [RetraceInterruptOn]
    lsr.w #1,d4
    rts
.endproc

;; Finds the start of the serial number in a half of the runs: shifts in bit 15 of each word, going round the half
;; at most twice, until the last eight bits are all set, and saves that byte as two nibbles.
;; In: a3 = the half's start; a4 = its end; a0 = where the byte goes
;; Out: a0 = after it; a3 = after the byte's last word; d4 = 0 if the start wasn't found
.proc FindSerialStart
    clr.l d0
    moveq #$02,d1
    Bit:
    move.w [a3]+,d2
    lsl.w #1,d2
    roxl.b #1,d0
    cmpa.l a3,a4
    bne Check
    adda.l #-ReadSerialNumber::HALF,a3
    subq.w #1,d1
    beq NotFound
    Check:
    cmpi.b #$FF,d0
    bne Bit
    lsl.w #4,d0
    lsr.b #4,d0
    move.w d0,[a0]+
    rts
    NotFound:
    clr.w d4
    rts
.endproc

;; Reads the serial number's six bytes after its start, a bit from bit 15 of each word, going round the half, and
;; saves each byte as two nibbles.
;; In: a3 = after the start; a4 = the half's end; a0 = where the bytes go
;; Out: a0 = after them
.proc ReadSerialBytes
    moveq #$06,d2
    Byte:
    moveq #$08,d1
    clr.l d0
    Bit:
    lsl [a3]+
    roxl.b #1,d0
    cmpa.l a3,a4
    bne Next
    adda.l #-ReadSerialNumber::HALF,a3
    Next:
    subq.w #1,d1
    bne Bit
    lsl.w #4,d0
    lsr.b #4,d0
    move.w d0,[a0]+
    subq.w #1,d2
    bne Byte
    rts
.endproc

;; The text KAS, which <ReadSerialNumber> points A4 at but doesn't read.
KasText:
    .byte "KAS", 0

;; Tests the parity logic (LBRM84, section 2.9): writes a word with wrong parity at $0300, then reads it, which must
;; latch a hard memory error, raise the nonmaskable interrupt, and give the word's physical address in the error
;; latch. Then writes $FFFF there with good parity, checks off the processor board's icon, and goes on to the
;; memory test. A failure notes a parity logic error.
.proc TestParityLogic
    ;; The word tested.
    ADDRESS = $0300

    movea.l [NmiVector].w,a2
    lea [Interrupted,pc],a3
    move.l a3,[NmiVector].w
    movea.l #Status + 1,a5
    tst.b [HardErrorDetectOff]
    clr.l d2
    clr.l d4
    move.w #$01FF,d0
    movea.w #ADDRESS,a0
    move.w [a0],d3
    movea.l a0,a1
    adda.l [MemoryBottom].w,a1

    ; The write with wrong parity, then the read, which must interrupt.
    tst.b [DiagnosticTwoOn]
    move.w d0,[a0]
    tst.b [DiagnosticTwoOff]
    tst.b [HardErrorDetectOn]
    tst.w d2
    bne Failed
    move.w [a0],d1
    nop
    tst.w d2
    beq Failed
    btst #STATUS_HARD_ERROR,[a5]
    bne Failed
    move.w [ErrorLatch],d4
    tst.b [HardErrorDetectOff]
    lsl.l #5,d4
    cmpa.l d4,a1
    bne Failed
    move.l a2,[NmiVector].w
    clr.w d0
    not.w d0
    move.w d0,[a0]
    tst.b [HardErrorDetectOn]
    bra Passed
    Failed:
    bset #StatusBit::PARITY_LOGIC_ERROR,d7
    tst.l d7
    bmi TestParityLogic
    tst.b [HardErrorDetectOff]
    move.l a2,[NmiVector].w
    bra.w ReportResults
    Passed:
    tst.l d7
    bmi.w TestParityLogic
    bsr.w L_FE35B6
    bra MemoryTests

    ; The nonmaskable interrupt's handler meanwhile.
    Interrupted:
    moveq #$01,d2
    rte
.endproc

;; A bus error reaching the keyboard VIA, from <TestKeyboardVia>: notes its error code.
KeyboardViaBusError:
    moveq #STATUS_ERROR_CODE + StatusBit::KEYBOARD_VIA_ERROR,d0
    bset #StatusBit::KEYBOARD_VIA_ERROR,d7
    bra.w IoBoardBusError
