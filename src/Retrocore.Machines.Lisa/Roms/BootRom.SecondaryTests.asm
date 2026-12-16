; retrocore: style=strict
;; LISA BOOT ROM: THE SECONDARY TESTS
;;
;; The secondary tests, $FE0774 to $FE16DD (LBRM84, sections 2.6 to 2.12): the I/O board's parallel port VIA, the
;; screen memory, the keyboard VIA and the COPS's reset codes, the rest of the processor board, its video and its
;; parity logic, all of memory, the rest of the I/O board (the serial controller, the floppy controller, the keyboard
;; and the clock), and the I/O slots. They end at <ReportResults>, which shows an error with its icon, code and tone
;; (section 4.0 and appendix A). Memory's first 2K works by now, so routines here
;; may use the stack; the tests still pass from one to the next by branches. Most tests repeat while the tests loop
;; (<StatusBit::LOOPING>), which the monitor's loop-on-test option enters at a test through <LoopTests>.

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
    bsr.w ShowDesktop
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
    bsr.w ShowCharacter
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

;; Shows the testing alert, marks the processor board's icon, then tests the video.
TestVideo:
    bsr.w ShowTestingAlert
    movea.w #PROCESSOR_ICON,a1
    bsr.w InvertIcon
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
    bsr.w CheckProcessorIcon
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

;; The memory tests (LBRM84, section 2.10): marks the memory's icon, then tests all of memory below the screen, in
;; passes with parity checking off and then on: one pass with it on for a warm start; otherwise one of each, or two of
;; each with parameter memory's option for the extended memory test, when its checksum is good. A parity error meanwhile
;; goes to <FindParityError>. With no error, checks off the memory's icon and goes on to the I/O board's tests; with
;; one, reports the results.
.proc MemoryTests
    movea.w #MEMORY_ICON,a1
    bsr.w InvertIcon
    bsr.w SetBusErrorHandler

    ; The passes; D5 counts them.
    Start:
    lea [FindParityError,pc],a1
    move.l a1,[NmiVector].w
    btst #StatusBit::WARM_START,d7
    beq ColdStart
    moveq #$01,d5
    bra ParityOn
    ColdStart:
    bsr.w CheckParameterMemory
    bcs OnePass
    btst #$06,[ParameterOptions]
    beq OnePass
    moveq #$02,d5
    bra ParityOff
    OnePass:
    moveq #$01,d5
    ParityOff:
    tst.b [HardErrorDetectOff]
    bsr TestAllMemory
    bne Tested
    ParityOn:
    tst.b [HardErrorDetectOn]
    bsr TestAllMemory
    bne Tested
    subq.w #1,d5
    bne ParityOff
    Tested:
    tst.l d7
    bmi Start
    btst #StatusBit::MEMORY_ERROR,d7
    bne.w ReportResults
    bsr.w CheckMemoryIcon
    lea [Exceptions::NonMaskable,pc],a3
    move.l a3,[NmiVector].w
    bra.w TestIoBoard
.endproc

;; Tests memory from $800 to the screen, 128K at a time with <TestMemory>, and adds each block's failing bits to its
;; word of <MemoryTestResults>. A failure notes a memory error.
;; Out: zero = clear if a memory error is noted, from this pass or an earlier one
.proc TestAllMemory
    bsr PrepareMemoryTest
    Block:
    lea [Tested,pc],a4
    bra.w TestMemory
    Tested:
    beq Noted
    bset #StatusBit::MEMORY_ERROR,d7
    Noted:
    bsr NextMemoryBlock
    bne Block
    btst #StatusBit::MEMORY_ERROR,d7
    rts
.endproc

;; Sets the registers a memory test's results are noted with.
;; Out: d4 = <ScreenBase>; a3 = <MemoryTestResults>; d2 = a1 = 128K; a0 = $800
PrepareMemoryTest:
    moveq #$02,d2
    swap d2
    move.l [ScreenBase].w,d4
    movea.w #$0800,a0
    movea.l d2,a1
    movea.w #MemoryTestResults,a3
    rts

;; Adds a block's failing bits to its word of the results, both halves of the mask in one word, and moves on to the
;; next block: the next 128K, or what is left of it below the screen.
;; In: d3 = the bits that failed; a3 = the block's word; a1 = the block's end; d2 = 128K; d4 = the screen's start
;; Out: a3 = the next block's word; a0 = the next block's start; a1 = its end; zero = set if the block ended at the
;;      screen, or if the next one would end exactly at it, which leaves that one untested; when the block ended at
;;      the screen, a0 and a1 are left as they were
.proc NextMemoryBlock
    move.w d3,d0
    swap d3
    or.w d0,d3
    or.w d3,[a3]+
    cmp.l a1,d4
    beq Done
    movea.l a1,a0
    adda.l d2,a1
    cmp.l a1,d4
    bge Done
    movea.l d4,a1
    Done:
    rts
.endproc

;; Tests memory (LBRM84, appendix C): writes each long word with a pseudo-random value and then its complement,
;; checking each, then reads all of it back from the start, checking the complements, and fills it with ones as it
;; goes (after a failure, with the failing bits instead).
;; In: a0 = the start; a1 = the end, a multiple of 4 bytes after the start; a4 = where to return
;; Out: d3 = the bits that failed, ORed together; zero = set if none failed; a0 = the end; a5 = the start
.proc TestMemory
    ;; The first long word's complement, as the read back checks it: each next one is the last rotated left through
    ;; the extend bit, which starts set.
    PATTERN = $AA55A55A

    movea.l a0,a5
    move.l #PATTERN,d0
    not.l d0
    moveq #$00,d3
    ori #$0010,sr

    ; Each long word gets the pattern, then its complement.
    Write:
    move.l d0,[a0]
    cmp.l [a0],d0
    beq WroteFirst
    lea [WroteFirst,pc],a6
    bra Mismatch
    WroteFirst:
    not.l d0
    move.l d0,[a0]
    cmp.l [a0]+,d0
    beq WroteSecond
    subq.l #4,a0
    lea [Restore,pc],a6
    bra Mismatch
    Restore:
    addq.l #4,a0
    WroteSecond:
    roxl.l #1,d0
    not.l d0
    cmpa.l a0,a1
    bne Write

    ; Then the read back.
    move.l #PATTERN,d0
    movea.l a5,a0
    moveq #$00,d1
    not.l d1
    ori #$0010,sr
    Read:
    cmp.l [a0],d0
    beq Checked
    lea [Checked,pc],a6
    bra Mismatch
    Checked:
    move.l d1,[a0]+
    roxl.l #1,d0
    cmpa.l a0,a1
    bne Read
    tst.l d3
    jmp [a4]

    ; Adds a long word's wrong bits to D3, then returns through A6.
    Mismatch:
    move.l [a0],d1
    eor.l d0,d1
    or.l d1,d3
    jmp [a6]
.endproc

;; The nonmaskable interrupt while memory is tested: with a hard memory error, notes a parity error and its address
;; (LBRM84, section 2.10), then reads each byte near the address the error latch gives, with detection on again, to
;; find the byte in error: the 64 bytes from the latch's address, or for the video's access, its whole 32K. The read
;; that interrupts goes to <ParityErrorFound>; if none does, saves the frame. Without a hard error, the interrupt is
;; unexpected.
;; In: d0 = the value being tested; a0 = its address
.proc FindParityError
    bsr CheckHardError
    bne.w Exceptions::NonMaskable
    bset #StatusBit::PARITY_ERROR,d7
    move.l d0,[ParityWrittenData].w
    move.l a0,[ParitySuspectAddress].w
    move.l [MemoryBottom].w,d3
    bsr.w ReadErrorLatch

    ; The latch's bit 0, now bit 5, is set for the video's access.
    btst #$05,d1
    bne Video
    moveq #$3F,d2
    bra Search
    Video:
    move.w #$7FFF,d2
    andi.l #$FFFF8000,d1

    ; The search, from the latch's address as a logical one.
    Search:
    move.l d1,[ParityErrorAddress].w
    lea [ParityErrorFound,pc],a1
    move.l a1,[NmiVector].w
    sub.l d3,d1
    movea.l d1,a1
    tst.b [HardErrorDetectOff]
    tst.b [HardErrorDetectOn]
    clr.l d4
    Byte:
    move.b [a1]+,d4
    dbf d2,Byte
    bra ParityErrorFound::Done
.endproc

;; Tells whether a hard memory error is latched.
;; Out: zero = set if one is
CheckHardError:
    btst #STATUS_HARD_ERROR,[Status + 1]
    rts

;; The nonmaskable interrupt from <FindParityError>'s search, at the byte in error: saves the latch, the byte's
;; address and what it read. If the byte's data bits differ from what was written there, adds them to the memory
;; test's results; if they match, the parity chip failed, and saves its row and column. For the video's access, saves
;; only the latch, the address and the data. Then turns detection off and saves the frame. What was written is taken
;; to be the byte at the address's place in the long word being tested when the parity error came.
;; In: a1 = after the byte; d4 = what it read; d0 = the long word being tested when the parity error came (at
;;     <ParitySuspectAddress>)
.proc ParityErrorFound
    bsr CheckHardError
    bne.w Exceptions::NonMaskable
    bsr.w ReadErrorLatch
    move.l d1,[ParityLatchAddress].w
    suba.l #$00000001,a1
    move.l a1,[ParityFoundAddress].w
    move.l d4,[ParityReadData].w
    btst #$05,d1
    bne Done

    ; The byte of the pattern at the address's place in its long word.
    move.l a1,d1
    andi.l #$00000003,d1
    move.l d1,d2
    beq Place
    Shift:
    lsl.l #8,d0
    subq.w #1,d1
    bne Shift
    Place:
    rol.l #8,d0
    andi.l #$000000FF,d0
    eor.b d4,d0
    beq ParityChip
    btst #$00,d2
    bne Noted
    lsl.w #8,d0
    Noted:
    movea.w #MemoryTestResults,a3
    move.l a1,d4
    move.l d0,d3
    bsr.w NoteMemoryErrors
    Done:
    tst.b [HardErrorDetectOff]
    bra.w Exceptions::SaveFrame

    ; The parity chip: column 14 for an odd byte, 9 for an even one, and the address's 128K row.
    ParityChip:
    move.l a1,d1
    btst #$00,d1
    beq Even
    move.b #$14,[ParityErrorColumn].w
    bra Row
    Even:
    move.b #$09,[ParityErrorColumn].w
    Row:
    moveq #NoteMemoryErrors::BLOCK_SHIFT,d2
    lsr.l d2,d1
    move.b d1,[ParityErrorRow].w
    bra Done
.endproc

;; Reads the memory error latch, saves it at <MemoryErrorLatch>, and shifts it to the physical address it gives.
;; Out: d1 = the latch, shifted left five bits
ReadErrorLatch:
    clr.l d1
    move.w [ErrorLatch],d1
    move.w d1,[MemoryErrorLatch].w
    lsl.l #5,d1
    rts

;; Marks the I/O board's icon, then tests the serial controller.
TestIoBoard:
    movea.w #IO_BOARD_ICON,a1
    bsr.w InvertIcon
    ; Falls into TestSerial.

;; Tests the serial controller (LBRM84, section 2.11): channel A's interrupt vector register holds every value; then,
;; set up for asynchronous data at its top rate in local loopback, channel B sends and receives every value. Saves
;; the result at <SccTestResult>: 1 for the vector register, or 2 for a send timeout, 4 for a receive timeout or 8
;; for a wrong byte. Bit 0 notes serial port A's error and the others port B's. A bus error goes to
;; <SerialBusError>. Then resets the controller and goes on to the floppy controller's test, or with an error,
;; reports the results.
.proc TestSerial
    lea [SerialBusError,pc],a3
    move.l a3,[BusErrorVector].w
    bsr.w ResetScc
    addq.l #SCC_CHANNEL_A,a0
    moveq #$00,d1
    moveq #$00,d0

    ; Channel A's register 2, the vector, which reads back unchanged.
    Vector:
    move.b #$02,[a0]
    move.w [a7],[a7]
    move.b [a0],d2
    cmp.b d1,d2
    beq VectorRead
    moveq #$01,d0
    bra Result
    VectorRead:
    move.w [a7],[a7]
    move.b #$02,[a0]
    addq.l #1,d1
    move.b d1,[a0]
    bne Vector
    bra Loopback

    ; Channel B's settings for the loopback: no interrupts; 16 clocks a bit, two stop bits and odd parity; both
    ; clocks from the baud rate generator, at its top rate, in local loopback; 8-bit characters, the receiver and
    ; the transmitter on, with DTR and RTS.
    Settings:
    SccWrite 9, $00
    SccWrite 4, $4D
    SccWrite 11, $50
    SccWrite 12, $00
    SccWrite 13, $00
    SccWrite 14, $13
    SccWrite 3, $C1
    SccWrite 5, $EA

    ; Each value sent and received; D3 counts down while waiting.
    Loopback:
    lea [Settings,pc],a2
    move.w #Loopback - Settings,d1
    subq.l #SCC_CHANNEL_A,a0
    bsr WriteSccRegisters
    moveq #$00,d1
    moveq #-$01,d3
    WaitSend:
    btst #$02,[a0]
    bne Send
    dbf d3,WaitSend
    addq.w #2,d0
    bra Ended
    Send:
    move.w [a7],[a7]
    move.b d1,[SCC_DATA,a0]
    WaitReceive:
    btst #$00,[a0]
    bne Receive
    dbf d3,WaitReceive
    addq.w #4,d0
    bra Ended
    Receive:
    move.w [a7],[a7]
    move.b [SCC_DATA,a0],d2
    cmp.b d1,d2
    bne Wrong
    moveq #-$01,d3
    addq.b #1,d1
    bne WaitSend
    Ended:
    bra Result
    Wrong:
    addq.w #8,d0

    ; The result.
    Result:
    move.b d0,[SccTestResult].w
    beq Passed
    btst #$00,d0
    beq PortB
    bset #StatusBit::SERIAL_A_ERROR,d7
    PortB:
    lsr.w #1,d0
    tst.b d0
    beq Reported
    bset #StatusBit::SERIAL_B_ERROR,d7
    Reported:
    bsr ResetScc
    tst.l d7
    bmi.w TestSerial
    bra.w ReportResults
    Passed:
    bsr ResetScc
    tst.l d7
    bmi.w TestSerial
    bra TestFloppyController
.endproc

;; Writes settings to a serial controller channel's registers: reads its control register first, which points it at
;; register 0, then writes the bytes, each register's number and then its value.
;; In: a0 = the channel's control register; a2 = the bytes; d1 = how many
;; Out: a2 = after them; d1 = -1, in the low word
.proc WriteSccRegisters
    move.b [a0],d2
    bra Next
    Byte:
    move.b [a2]+,[a0]
    Next:
    dbf d1,Byte
    rts
.endproc

;; The settings that reset the serial controller: register 2, the interrupt vector, to 0, then register 9's
;; hardware reset.
SccReset:
    SccWrite 2, $00
    SccWrite 9, $C0

;; The setting after the reset: register 5 with DTR and RTS on.
SccStarted:
    SccWrite 5, $82

;; Resets the serial controller, through its channel B's control register.
;; Out: a0 = channel B's control register
ResetScc:
    movea.l #SccControlB,a0
    lea [SccReset,pc],a2
    moveq #SccStarted - SccReset,d1
    bsr WriteSccRegisters
    moveq #$0C,d0
    bsr.w Delay
    lea [SccStarted,pc],a2
    moveq #ResetScc - SccStarted,d1
    bsr WriteSccRegisters
    rts

;; A bus error while the serial controller is tested: notes port B's error code if A0 held channel B's control register,
;; through which the test also reaches its data register, otherwise port A's; while the tests loop, tests the controller
;; again.
.proc SerialBusError
    cmpa.l #SccControlB,a0
    bne PortA
    moveq #STATUS_ERROR_CODE + StatusBit::SERIAL_B_ERROR,d0
    bra Noted
    PortA:
    moveq #STATUS_ERROR_CODE + StatusBit::SERIAL_A_ERROR,d0
    Noted:
    tst.l d7
    bpl NotLooping
    movea.w #InitialStack,a7
    bra.w TestSerial
    NotLooping:
    bra.w IoBoardBusError
.endproc

;; Tests the floppy controller (LBRM84, section 2.11): shows its ROM's ID after the boot ROM's revision letter, saves
;; it at <DiskRomId> and the system type it gives; waits for the controller to finish its self-test, with DSKDIAG
;; (the parallel port VIA's PB6) high; then checks that the self-test found no error, that the shared memory holds
;; a byte written to it, and that the controller takes the command that turns both drives' interrupts off. A failure
;; notes the floppy controller's error and reports the results; a bus error goes to <FloppyBusError>. Then scans
;; the keyboard.
.proc TestFloppyController
    ;; The scan line above the ID's cells, as <ShowRevision> draws on.
    ROW = 3

    ;; The byte column of the slash before the ID, after the revision letter.
    COLUMN = 81

    ;; How long to wait for DSKDIAG, in loops.
    TIMEOUT = $1C8000

    ;; Where the controller leaves its self-test's result: byte $0B of the shared memory, as an offset from
    ;; <FloppyShared>.
    SELF_TEST = $16

    ;; The byte the test writes and reads back: byte 1 of the shared memory, as an offset from <FloppyShared>.
    TEST_BYTE = $02

    lea [FloppyBusError,pc],a3
    move.l a3,[BusErrorVector].w
    movea.l #FloppyShared,a0
    moveq #ROW,d5
    move.w #COLUMN,d6
    moveq #'/',d0
    bsr.w ShowCharacter
    move.b [FloppyRomId - FloppyShared,a0],d0
    move.b d0,[DiskRomId].w
    moveq #$02,d1
    bsr.w ShowHex
    bsr SetSystemType

    ; DSKDIAG, an input; D2 is nonzero if it times out.
    clr.l d2
    movea.l #ParallelVia,a1
    andi.b #$BF,[PARALLEL_VIA_STRIDE * Via::DIRECTION_B,a1]
    move.l #TIMEOUT,d0
    WaitReady:
    btst #$06,[a1]
    bne Ready
    subq.l #1,d0
    bne WaitReady
    moveq #STATUS_ERROR_CODE + StatusBit::FLOPPY_ERROR,d2
    Ready:
    move.b [SELF_TEST,a0],[DiskSelfTestResult].w
    bne Failed
    tst.b d2
    bne Failed
    moveq #$55,d0
    move.b d0,[TEST_BYTE,a0]
    cmp.b [TEST_BYTE,a0],d0
    bne Failed
    bsr.w DisableFloppyInterrupts
    bcc Passed
    Failed:
    bset #StatusBit::FLOPPY_ERROR,d7
    tst.l d7
    bmi TestFloppyController
    bra.w ReportResults
    Passed:
    tst.l d7
    bmi TestFloppyController
    bra ScanKeyboard
.endproc

;; A bus error reaching the floppy controller, while it is tested or the ROM boots from it: notes its error code;
;; while the tests loop, tests the controller again.
.proc FloppyBusError
    moveq #STATUS_ERROR_CODE + StatusBit::FLOPPY_ERROR,d0
    tst.l d7
    bpl NotLooping
    movea.w #InitialStack,a7
    bra.w TestFloppyController
    NotLooping:
    bra.w IoBoardBusError
.endproc

;; Saves the system type at <SystemType>, from the floppy controller's ROM ID: 0, a Lisa 1, if its bit 7 is clear;
;; otherwise 1 if its bit 5 is set, 2 if its bit 6 is, and 3 if neither is.
;; Out: d0 = the type; d1 = the ID
.proc SetSystemType
    clr.l d0
    move.b [FloppyRomId],d1
    tst.b d1
    bpl Done
    btst #$05,d1
    beq NotOldIoBoard
    moveq #$01,d0
    bra Done
    NotOldIoBoard:
    btst #$06,d1
    beq Lisa210
    moveq #$02,d0
    bra Done
    Lisa210:
    moveq #$03,d0
    Done:
    move.b d0,[SystemType].w
    rts
.endproc

;; Clicks the speaker to say the keyboard is about to be scanned (LBRM84, section 2.11), sets the keyboard VIA's
;; control lines (CA1's interrupt on a rising edge, CA2 the handshake, CB2 held low), reads what was typed, and
;; tests the clock. A bus error goes to <CopsBusError>.
ScanKeyboard:
    lea [CopsBusError,pc],a3
    move.l a3,[BusErrorVector].w
    bsr.w Click
    bsr.w DelayShort
    movea.l #KeyboardVia,a0
    move.b #$C9,[KEYBOARD_VIA_STRIDE * Via::PERIPHERAL_CONTROL,a0]
    bsr ReadKeyboard
    bra.w TestClock

;; Reads the codes the COPS has waiting into <CopsResetCodes>, after those already there, looking for a key sequence
;; (LBRM84, section 3.0): Apple and the code after it, other than Shift, choose a boot device through
;; <ChooseBootDevice>, even a code no boot key sends; Apple, Shift and P choose power cycling, boot device 15, noting a
;; boot key; another key down, other than Alpha Lock and the mouse button, notes a key for the boot menu. The mouse
;; button down sets bit 2 of <RomFlags>; the mouse button up clears bit 4, and Apple up bit 3.
;; Out: a1 = after the codes
.proc ReadKeyboard
    ;; Apple down.
    APPLE = $FF

    ;; Shift down.
    SHIFT = $FE

    ;; P down.
    P = $C4

    ;; Alpha Lock down.
    ALPHA_LOCK = $FD

    ;; The mouse button down.
    MOUSE_DOWN = $86

    ;; The mouse button up.
    MOUSE_UP = $06

    ;; Apple up.
    APPLE_UP = $7F

    ;; The boot device for power cycling.
    POWER_CYCLING = $0F

    movea.l [CopsCodeNext].w,a1
    movea.w #ReadResetCodes::CODES_END,a2
    Code:
    bsr.w ReadCopsCode
    bcs Done
    cmpi.b #APPLE,d0
    bne Key
    bsr.w ReadCopsCode
    bcs Done
    cmpi.b #SHIFT,d0
    bne AppleKey
    bsr.w ReadCopsCode
    bcs Done
    cmpi.b #P,d0
    bne Key
    move.b #POWER_CYCLING,[BootDevice].w
    bset #StatusBit::BOOT_KEY,d7
    bra Code

    ; A key down, other than after Apple, or a key up.
    Key:
    tst.b d0
    bpl Up
    cmpi.b #ALPHA_LOCK,d0
    beq Code
    cmpi.b #MOUSE_DOWN,d0
    bne MenuKey
    bset #$02,[RomFlags].w
    bra Code
    MenuKey:
    bset #StatusBit::MENU_KEY,d7
    bra Code

    ; The key after Apple.
    AppleKey:
    bsr ChooseBootDevice
    bra Code
    Up:
    cmpi.b #MOUSE_UP,d0
    bne NotMouse
    bclr #$04,[RomFlags].w
    bra Code
    NotMouse:
    cmpi.b #APPLE_UP,d0
    bne Next
    bclr #$03,[RomFlags].w
    Next:
    bra Code
    Done:
    move.l a1,[CopsCodeNext].w
    rts
.endproc

;; Chooses the boot device a key typed with Apple gives, by its place in <BootKeys>, and notes a boot key; a key not
;; in the table gives $7F, which no device has.
;; In: d0 = the key's code
;; Out: d2 = the device
.proc ChooseBootDevice
    lea [BootKeys,pc],a3
    clr.l d2
    Find:
    cmp.b [a3]+,d0
    beq Found
    addq.w #1,d2
    tst.b [a3]
    bne Find
    moveq #$7F,d2
    Found:
    move.b d2,[BootDevice].w
    bset #StatusBit::BOOT_KEY,d7
    rts
.endproc

;; The key down code that chooses each boot device with Apple (LBRM84, section 3.0), by device number; $01, not a
;; down code, for a device no key chooses.
BootKeys:
    .byte $F4                   ; 0: 1, the upper built-in drive.
    .byte $F1                   ; 1: 2, the lower built-in drive.
    .byte $F2                   ; 2: 3, the ProFile.
    .byte $F3                   ; 3: 4, slot 1's lower port.
    .byte $E4                   ; 4: 5, slot 1's upper port.
    .byte $01
    .byte $E1                   ; 6: 6, slot 2's lower port.
    .byte $E2                   ; 7: 7, slot 2's upper port.
    .byte $01
    .byte $E3                   ; 9: 8, slot 3's lower port.
    .byte $D0                   ; 10: 9, slot 3's upper port.
    .byte $01, $01, $01, $01, $01
    .byte $AF                   ; 16: Enter on the keypad, the monitor.

;; The end of <BootKeys>: a 0, where <ChooseBootDevice> stops.
BootKeysEnd:
    .byte $00
.assert BootKeysEnd - BootKeys = 17, "A key for each boot device, 0 to 16."

;; Reads the clock (LBRM84, section 2.11), noting a clock error if it can't; with none, checks off the I/O board's
;; icon and tests the I/O slots. With an error, reports the results.
.proc TestClock
    bsr ReadClock
    tst.l d7
    bmi TestClock
    btst #StatusBit::CLOCK_ERROR,d7
    bne.w ReportResults
    bsr.w CheckIoBoardIcon
    bra TestSlots
.endproc

;; Reads the clock (LBRM84, appendix C): asks the COPS for it, then reads codes until $80 and a code of $Ex, then
;; five more, into <ClockSetting>, with interrupts masked. Notes a clock error if the COPS doesn't answer.
;; Out: carry = set on an error, otherwise as it was
.proc ReadClock
    ;; The COPS's command to send the clock's setting.
    READ_CLOCK = $02

    move sr,-[a7]
    ori #$0700,sr
    moveq #READ_CLOCK,d0
    bsr.w SendCopsCommand
    bcs Failed
    movea.w #ClockSetting + 6,a2
    Start:
    movea.w #ClockSetting - 1,a1
    bsr.w ReadCopsCode
    bcs Failed
    cmpi.b #ReadResetCodes::RESET,d0
    bne Start
    bsr.w ReadCopsCode
    bcs Failed
    andi.b #$F0,d0
    cmpi.b #$E0,d0
    bne Start
    moveq #$05,d1
    Code:
    bsr.w ReadCopsCode
    bcs Failed
    subq.w #1,d1
    bne Code
    move [a7]+,sr
    rts
    Failed:
    bset #StatusBit::CLOCK_ERROR,d7
    move [a7]+,sr
    ori #$01,ccr
    rts
.endproc

;; Marks the I/O slots' icon, then checks the slots.
TestSlots:
    movea.w #SLOTS_ICON,a1
    bsr.w InvertIcon
    ; Falls into TestSlotCards.

;; Checks the I/O slots (LBRM84, section 2.12): reads each card's ID, checks its ROM and runs its status routine;
;; then checks off the slots' icon and reports the results.
.proc TestSlotCards
    moveq #$01,d4
    bsr ReadSlotCards
    tst.l d7
    bmi TestSlotCards
    bsr.w CheckSlotsIcon
    bra.w ReportResults
.endproc

;; Reads the ID of each I/O slot's card into <SlotCardIds> (LBRM84, section 2.12), 0 for none, and checks each that
;; is bootable or has a status routine, through <NoteSlotCard>, noting a slot's error if it fails. A bus error
;; reading an ID means no card. Leaves interrupts masked.
;; In: d4 = nonzero to run the cards' status routines
;; Keeps: d1, a1-a3
.proc ReadSlotCards
    ;; Slot 1's card's first byte; each next slot's is $4000 above.
    SLOT_1 = $FC0001

    movem.l d1/a1-a3,-[a7]
    movea.l a7,a6
    clr.l d1
    movea.w #SlotCardIds,a1
    movea.l #SLOT_1,a2
    movea.l [BusErrorVector].w,a5
    lea [NoCard1,pc],a3
    move.l a3,[BusErrorVector].w
    movep.w [$0000,a2],d1
    bsr NoteSlotCard
    bcc Slot2
    bset #StatusBit::SLOT_1_ERROR,d7
    bra Slot2
    NoCard1:
    clr.w [a1]+
    Slot2:
    movea.l #SLOT_1 + $4000,a2
    lea [NoCard2,pc],a3
    move.l a3,[BusErrorVector].w
    movep.w [$0000,a2],d1
    bsr NoteSlotCard
    bcc Slot3
    bset #StatusBit::SLOT_2_ERROR,d7
    bra Slot3
    NoCard2:
    clr.w [a1]+
    Slot3:
    movea.l #SLOT_1 + $8000,a2
    lea [NoCard3,pc],a3
    move.l a3,[BusErrorVector].w
    movep.w [$0000,a2],d1
    bsr NoteSlotCard
    bcc Done
    bset #StatusBit::SLOT_3_ERROR,d7
    bra Done
    NoCard3:
    clr.w [a1]+

    ; A bus error's frame is left on the stack: A6 restores it.
    Done:
    ori #$0700,sr
    move.l a5,[BusErrorVector].w
    movea.l a6,a7
    movem.l [a7]+,d1/a1-a3
    rts
.endproc

;; Saves a slot card's ID, 0 for $FFFF (no card), and if the card is bootable (bit 15) or has a status routine (bit
;; 14), checks its ROM's checksum and, if asked, runs the routine.
;; In: d1 = the ID; a1 = where it goes; a2 = the card's first byte; d4 = nonzero to run the status routine
;; Out: a1 = after the ID; carry = set if the card failed
.proc NoteSlotCard
    cmpi.w #$FFFF,d1
    beq NoCard
    move.w d1,[a1]+
    bmi Check
    btst #$0E,d1
    beq Done
    Check:
    bsr.w CheckSlotRom
    Done:
    rts
    NoCard:
    clr.w [a1]+
    rts
.endproc

;; Where the tests end, when they finish or on an exception (LBRM84, section 4.0 and appendix A): saves the registers,
;; notes the system type, shows the screen and redraws its background. With an error, shows the icon of the part
;; that failed, with its error code, sounds its error tone, and enters the monitor's customer mode (memory's and
;; the slots' icons are numbered; the others go through <ReportResults::ShowError>). With none but a disconnected
;; keyboard, or a disconnected mouse that parameter memory asks for, warns of it through <WarnDisconnected> and
;; boots; with none at all, boots. A selection error of the processor board or an error of the keyboard VIA instead
;; shows the error, with no tone, sets the tests looping, and repeats the test that failed; so does an error of the
;; I/O board's COPS, after the I/O board's tone, when the parallel port VIA has none.
.proc ReportResults
    ;; The status bits that are errors: all but the keyboard's and the mouse's being disconnected and the ROM's own.
    ERRORS = $0E7FFFFF

    ;; The processor board's errors: the MMU, the selection logic, the video and the parity logic.
    PROCESSOR_ERRORS = $0000000F

    ;; The unexpected exceptions, bits 4 to 9.
    EXCEPTIONS = $000003F0

    ;; The I/O board's errors: bits 10 to 20, but the keyboard COPS's.
    IO_BOARD_ERRORS = $001FDC00

    ;; Memory's errors: read/write and parity.
    MEMORY_ERRORS = $00600000

    ;; The keyboard and the mouse disconnected.
    DISCONNECTED = $01800000

    ;; The error code for a memory read/write error.
    READ_WRITE_CODE = 70

    ;; The error code for a memory parity error.
    PARITY_CODE = 71

    ;; The amount of memory on one board, 512K.
    BOARD_SIZE = $080000

    ;; The physical address that a board's memory starts below for the second board, 1M.
    SECOND_BOARD = $100000

    bsr.w SaveRegisters
    lea [Continue,pc],a3
    move.l a3,[BusErrorVector].w
    bsr.w SetSystemType

    ; A bus error reading the floppy controller's ROM ID comes here too; the stack is reset.
    Continue:
    bsr.w SetBusErrorHandler
    movea.w #InitialStack,a7
    bsr.w ShowScreen
    bsr.w DrawDesktop
    move.l d7,d0
    andi.l #ERRORS,d0
    tst.l d0
    beq.w NoErrors

    ; The processor board: a selection error loops on the parallel port VIA's test; the others sound low, low, high.
    move.l d7,d0
    andi.l #PROCESSOR_ERRORS,d0
    tst.l d0
    beq Exception
    lea [ProcessorBoardImage,pc],a2
    btst #StatusBit::CPU_SELECT_ERROR,d7
    beq ProcessorTone
    moveq #STATUS_ERROR_CODE + StatusBit::CPU_SELECT_ERROR,d0
    bsr.w ShowAndLoop
    bra.w TestParallelVia
    ProcessorTone:
    bsr.w LowTone
    bsr.w LowTone
    bsr.w HighTone
    btst #StatusBit::MMU_ERROR,d7
    beq NotMmu
    moveq #STATUS_ERROR_CODE + StatusBit::MMU_ERROR,d0
    bra ProcessorCode
    NotMmu:
    btst #StatusBit::VIDEO_ERROR,d7
    beq NotVideo
    moveq #STATUS_ERROR_CODE + StatusBit::VIDEO_ERROR,d0
    bra ProcessorCode
    NotVideo:
    moveq #STATUS_ERROR_CODE + StatusBit::PARITY_LOGIC_ERROR,d0
    ProcessorCode:
    bra.w ShowError

    ; An exception: low, high.
    Exception:
    move.l d7,d0
    andi.l #EXCEPTIONS,d0
    tst.l d0
    beq IoBoard
    bsr.w LowTone
    bsr.w HighTone
    lea [SystemImage,pc],a2
    btst #StatusBit::UNEXPECTED_NMI,d7
    beq NotNmi
    moveq #STATUS_ERROR_CODE + StatusBit::UNEXPECTED_NMI,d0
    bra ExceptionCode
    NotNmi:
    btst #StatusBit::BUS_ERROR,d7
    beq NotBusError
    moveq #STATUS_ERROR_CODE + StatusBit::BUS_ERROR,d0
    bra ExceptionCode
    NotBusError:
    btst #StatusBit::ADDRESS_ERROR,d7
    beq NotAddressError
    moveq #STATUS_ERROR_CODE + StatusBit::ADDRESS_ERROR,d0
    bra ExceptionCode
    NotAddressError:
    btst #StatusBit::OTHER_EXCEPTION,d7
    beq NotOther
    moveq #STATUS_ERROR_CODE + StatusBit::OTHER_EXCEPTION,d0
    bra ExceptionCode
    NotOther:
    btst #StatusBit::ILLEGAL_INSTRUCTION,d7
    beq NotIllegal
    moveq #STATUS_ERROR_CODE + StatusBit::ILLEGAL_INSTRUCTION,d0
    bra ExceptionCode
    NotIllegal:
    moveq #STATUS_ERROR_CODE + StatusBit::LINE_A_OR_F,d0
    ExceptionCode:
    bra.w ShowError

    ; The I/O board: a keyboard VIA error loops on its test; the others sound low, high, low, and an error of the
    ; I/O board's COPS then loops on its test.
    IoBoard:
    move.l d7,d0
    andi.l #IO_BOARD_ERRORS,d0
    tst.l d0
    beq.w KeyboardCops
    lea [IoBoardImage,pc],a2
    btst #StatusBit::KEYBOARD_VIA_ERROR,d7
    beq IoBoardTone
    moveq #STATUS_ERROR_CODE + StatusBit::KEYBOARD_VIA_ERROR,d0
    bsr ShowAndLoop
    bra.w TestKeyboardVia
    IoBoardTone:
    bsr.w LowTone
    bsr.w HighTone
    bsr.w LowTone
    btst #StatusBit::PARALLEL_VIA_ERROR,d7
    beq NotParallelVia
    moveq #STATUS_ERROR_CODE + StatusBit::PARALLEL_VIA_ERROR,d0
    bra IoBoardCode
    NotParallelVia:
    btst #StatusBit::IO_COPS_ERROR,d7
    beq NotIoCops
    moveq #STATUS_ERROR_CODE + StatusBit::IO_COPS_ERROR,d0
    bsr ShowAndLoop
    bra.w StartCops
    NotIoCops:
    btst #StatusBit::CLOCK_ERROR,d7
    beq NotClock
    moveq #STATUS_ERROR_CODE + StatusBit::CLOCK_ERROR,d0
    bra IoBoardCode
    NotClock:
    btst #StatusBit::SERIAL_A_ERROR,d7
    beq NotSerialA
    moveq #STATUS_ERROR_CODE + StatusBit::SERIAL_A_ERROR,d0
    bra IoBoardCode
    NotSerialA:
    btst #StatusBit::SERIAL_B_ERROR,d7
    beq NotSerialB
    moveq #STATUS_ERROR_CODE + StatusBit::SERIAL_B_ERROR,d0
    bra IoBoardCode
    NotSerialB:
    btst #StatusBit::FLOPPY_ERROR,d7
    beq NotFloppy
    moveq #STATUS_ERROR_CODE + StatusBit::FLOPPY_ERROR,d0
    bra IoBoardCode
    NotFloppy:
    btst #StatusBit::IO_CARD_ERROR,d7
    beq NotIoCard
    moveq #STATUS_ERROR_CODE + StatusBit::IO_CARD_ERROR,d0
    bra IoBoardCode
    NotIoCard:
    btst #StatusBit::COPS_RESET_ERROR,d7
    beq NotResetCode
    moveq #STATUS_ERROR_CODE + StatusBit::COPS_RESET_ERROR,d0
    bra IoBoardCode
    NotResetCode:
    btst #StatusBit::IO_OR_KEYBOARD_ERROR,d7
    beq IoBoardCode
    moveq #STATUS_ERROR_CODE + StatusBit::IO_OR_KEYBOARD_ERROR,d0
    IoBoardCode:
    bra.w ShowError

    ; Shows the error and sets the tests looping, for the caller to repeat the test.
    ShowAndLoop:
    bsr.w ShowCrossedIcon
    bsr.w ShowErrorCode
    bset #StatusBit::LOOPING,d7
    rts

    ; The keyboard's COPS: high, low, high.
    KeyboardCops:
    btst #StatusBit::KEYBOARD_COPS_ERROR,d7
    beq Memory
    bsr.w HighTone
    bsr.w LowTone
    bsr.w HighTone
    lea [KeyboardImage,pc],a2
    moveq #STATUS_ERROR_CODE + StatusBit::KEYBOARD_COPS_ERROR,d0
    bra.w ShowError

    ; Memory: low, high, high, with the board in error numbered on the icon: with one board, the second if its
    ; memory starts below 1M; with two, the board of the parity error's address, or of the first 128K whose test
    ; failed (the first four are the second board's).
    Memory:
    move.l d7,d0
    andi.l #MEMORY_ERRORS,d0
    tst.l d0
    beq.w Slots
    bsr.w LowTone
    bsr.w HighTone
    bsr.w HighTone
    cmpi.l #BOARD_SIZE,[MemorySize].w
    bgt TwoBoards
    move.l [MemoryBottom].w,d0
    WhichBoard:
    cmpi.l #SECOND_BOARD,d0
    blt SecondBoard
    moveq #$01,d1
    bra BoardFound
    SecondBoard:
    moveq #$02,d1
    BoardFound:
    bra MemoryCode
    TwoBoards:
    btst #StatusBit::PARITY_ERROR,d7
    beq FirstFailure
    move.l [ParityErrorAddress].w,d0
    bra WhichBoard
    FirstFailure:
    movea.w #MemoryTestResults,a0
    moveq #$08,d0
    Block:
    tst.w [a0]+
    bne Failed
    subq.w #1,d0
    bne Block
    Failed:
    cmpi.b #$04,d0
    bgt TwoFirst
    moveq #$01,d1
    bra MemoryCode
    TwoFirst:
    moveq #$02,d1
    MemoryCode:
    btst #StatusBit::MEMORY_ERROR,d7
    beq Parity
    moveq #READ_WRITE_CODE,d0
    move.b d1,[MemoryBoardInError].w
    bra MemoryShown
    Parity:
    moveq #PARITY_CODE,d0
    MemoryShown:
    move.l d7,[PowerUpStatus].w
    lea [MemoryBoardImage,pc],a2
    bsr.w ShowNumberedIcon
    bra Shown

    ; An I/O slot: high, low, low, with the slot numbered on the icon and the error the slot check left.
    Slots:
    bsr.w HighTone
    bsr.w LowTone
    bsr.w LowTone
    lea [SlotCardImage,pc],a2
    btst #StatusBit::SLOT_3_ERROR,d7
    beq NotSlot3
    moveq #$03,d1
    bra SlotCode
    NotSlot3:
    btst #StatusBit::SLOT_2_ERROR,d7
    beq NotSlot2
    moveq #$02,d1
    bra SlotCode
    NotSlot2:
    moveq #$01,d1
    SlotCode:
    move.b [DeviceError].w,d0
    bsr.w ShowNumberedIcon
    bra Shown

    ; Shows the icon at A2 and the error code in D0, then enters the monitor's customer mode.
    ShowError:
    bsr.w ShowCrossedIcon
    Shown:
    move.l d7,[PowerUpStatus].w
    bsr.w ShowErrorCode
    ToCustomerMode:
    bsr.w ReadKeyboard
    bsr.w SendFirstCommands
    bsr.w ResetPointer
    bra.w CustomerMode

    ; Unreachable.
    movea.w #InitialStack,a7
    bsr.w SetBusErrorHandler
    bra ToCustomerMode

    ; No errors: a disconnected keyboard warns of it, and so does a disconnected mouse when parameter memory is good
    ; and asks for one. Then boots.
    NoErrors:
    move.l d7,d0
    andi.l #DISCONNECTED,d0
    tst.l d0
    beq Booting
    btst #StatusBit::KEYBOARD_DISCONNECTED,d7
    beq MouseDisconnected
    lea [KeyboardImage,pc],a2
    bra Warn
    MouseDisconnected:
    bsr.w CheckParameterMemory
    bcs MouseNotAsked
    btst #$07,[ParameterOptions]
    beq MouseNotAsked
    lea [MouseImage,pc],a2
    Warn:
    bsr.w ShowQuestionedIcon
    bra.w WarnDisconnected
    MouseNotAsked:
    bclr #StatusBit::MOUSE_DISCONNECTED,d7
    Booting:
    bra.w StartBoot
.endproc

;; Shows an error code below the icon the results show, in decimal.
;; In: d0 = the code, its low word
;; Out: d5 = the line below the code; d6 = 1
;; Keeps: d0-d3
ShowErrorCode:
    movem.l d0-d3,-[a7]
    move.w #$0097,d5
    move.w #$0012,d6
    bra DisplayErrorCode::Show

;; Shows an error code in decimal (LBRM84, appendix C), at a place on the screen, then moves to the next line.
;; In: d0 = the code, its low word; d5 = the scan line above the characters' cells; d6 = the byte column
;; Out: d5 = 10 lines lower; d6 = 1
;; Keeps: d0-d3
.proc DisplayErrorCode
    movem.l d0-d3,-[a7]
    Show:
    andi.l #$0000FFFF,d0
    moveq #$01,d1
    tst.w d0
    beq Last

    ; The decimal digits, last first, into D2's high nibbles; D3 counts them.
    clr.l d2
    clr.l d3
    Divide:
    divu #10,d0
    swap d0
    move.b d0,d2
    ror.l #4,d2
    addq.w #1,d3
    clr.w d0
    swap d0
    tst.w d0
    beq Digit
    bra Divide

    ; Then each, first first.
    Digit:
    rol.l #4,d2
    move.b d2,d0
    subq.w #1,d3
    beq Last
    bsr ShowHex
    bra Digit
    Last:
    bsr ShowHexLine
    movem.l [a7]+,d0-d3
    rts
.endproc

;; Shows a number's last hex digits, as <ShowHex> does, then moves to the next line.
;; In: d0 = the number; d1 = how many digits; d5 = the scan line above the characters' cells; d6 = the byte column
;; Out: d5 = 10 lines lower; d6 = 1
;; Keeps: d0-d2
ShowHexLine:
    bsr ShowHex
    addi.w #10,d5
    moveq #$01,d6
    rts

;; Shows a number's last hex digits, the first first, a byte column each.
;; In: d0 = the number; d1 = how many digits, 1 to 8; d5 = the scan line above the characters' cells; d6 = the byte
;;     column
;; Out: d6 = after the digits
;; Keeps: d0-d2
.proc ShowHex
    movem.l d0-d2,-[a7]
    moveq #$08,d2
    Skip:
    cmp.b d1,d2
    beq Digit
    rol.l #4,d0
    subq.w #1,d2
    bra Skip
    Digit:
    rol.l #4,d0
    bsr ShowHexDigit
    subq.w #1,d1
    bne Digit
    movem.l [a7]+,d0-d2
    rts
.endproc

;; Shows a hex digit.
;; In: d0 = the digit, in the low nibble; d5 = the scan line above the character's cell; d6 = the byte column
;; Out: d6 = the next column
;; Keeps: d0
.proc ShowHexDigit
    move.l d0,-[a7]
    andi.w #$000F,d0
    cmpi.b #$09,d0
    bhi Letter
    ori.b #'0',d0
    bra Show
    Letter:
    subi.b #$09,d0
    ori.b #'@',d0
    Show:
    bsr.w ShowCharacter
    move.l [a7]+,d0
    rts
.endproc

;; Warns of a disconnected keyboard or mouse (LBRM84, appendix A): sounds high, high, low, waits, redraws the
;; screen's background, and boots, keeping the power-up status.
WarnDisconnected:
    bsr HighTone
    bsr HighTone
    bsr LowTone
    bsr.w DelayLong
    bsr.w DrawDesktop
    bra StartBoot::KeepStatus

;; Sounds the error tones' high tone, then waits.
HighTone:
    moveq #$20,d0
    bra Tone

;; Sounds the error tones' low tone, then waits.
LowTone:
    moveq #$60,d0
    ; Falls into Tone.

;; Sounds an error tone, an eighth of a second, with 4 for <Beep>'s volume (2 on the keyboard VIA's PB1 to PB3),
;; then waits.
;; In: d0 = the tone's period, as <Beep> takes it
Tone:
    move.w #$00FA,d1
    moveq #$04,d2
    bsr.w Beep
    bsr.w DelayShort
    rts
