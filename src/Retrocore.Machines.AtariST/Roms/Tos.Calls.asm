; retrocore: style=strict
;; TOS: THE BIOS'S AND THE XBIOS'S CALLS
;;
;; The two traps, the interrupts of the picture, the simple calls, what a crash does, and the programs of the AUTO
;; folder. A call's arguments are on the stack, over the return address: the first at `4(A7)`. Every routine that a call
;; reaches finds 0 in A5. Tos.asm describes the system as a whole.

.if TOS_VERSION < $102

;; Four longs of 0, which clear the memory at the start.
ClearedLongs:
    .res 16, 0

.endif

;; The colors at the start: white, red, green, yellow, blue, magenta, cyan, light gray, dark gray, six paler colors, and
;; black. The first 16 words of <Palette>. An STE's digits are 0 to $F, with bit 0 of the level in bit 3.
StartColors:
    .if TOS_VERSION >= $106
    .dbyt $0FFF, $0F00, $00F0, $0FF0, $000F, $0F0F, $00FF, $0555
    .dbyt $0333, $0F33, $03F3, $0FF3, $033F, $0F3F, $03FF, 0
    .else
    .dbyt $0777, $0700, $0070, $0770, $0007, $0707, $0077, $0555
    .dbyt $0333, $0733, $0373, $0773, $0337, $0737, $0377, 0
    .endif

;; The horizontal blanking's interrupt, which nothing uses: it raises the interrupted program's level, so that it
;; doesn't come again.
.proc LineInterrupt
    move.w d0,-[a7]
    move.w [2,a7],d0
    and.w #INTERRUPT_BITS,d0
    bne IsHeld
    ori.w #3 << 8,[2,a7]
    IsHeld:
    move.w [a7]+,d0
    rte
.endproc

;; The vertical blanking's interrupt: restarts the system if the monitor was changed, has the VDI draw the cursor and
;; the mouse's pointer, changes the colors and the screen for `Setpalette` and `Setscreen`, looks after the floppy
;; drives, runs the queue at <_vblqueue>, and prints the screen after Alt and Help.
.proc BlankInterrupt
    ; <_frclock> counts them all, and <_vbclock> those that <vblsem> lets through.
    addq.l #1,[_frclock]
    subq.w #1,[vblsem]
    bmi.w Skipped
    movem.l d0-d7/a0-a6,-[a7]
    addq.l #1,[_vbclock]

    ; The monitor: a monochrome one with a color resolution, or the other way round, can only mean that it was changed.
    suba.l a5,a5
    .if TOS_VERSION >= $106
    ; The STE's monochrome line is the other way round while sound plays from the memory. The line is read until it is
    ; the same twice and the sound hasn't started or stopped in between.
    move sr,-[a7]
    ori #INTERRUPT_BITS,sr
    ReadMonitor:
    move.b [SoundDmaControl + 1 - ADDRESSES,a5],d0
    move.b [Mfp - ADDRESSES,a5],d1
    btst #MONOCHROME_BIT,d1
    sne d1
    move.b [Mfp - ADDRESSES,a5],d2
    btst #MONOCHROME_BIT,d2
    sne d2
    cmp.b d1,d2
    bne ReadMonitor
    cmp.b [SoundDmaControl + 1 - ADDRESSES,a5],d0
    bne ReadMonitor
    move [a7]+,sr
    btst #SOUND_PLAYS_BIT,d0
    beq HasMonitor
    not.b d1
    HasMonitor:
    .elseif TOS_VERSION >= $104
    move.b [Mfp - ADDRESSES,a5],d1
    .endif
    .if TOS_VERSION < $104
    move.b [Resolution],d0
    .else
    move.b [Resolution - ADDRESSES,a5],d0
    .endif
    and.b #RESOLUTION_BITS,d0
    cmp.b #HIGH_RESOLUTION,d0
    bge WasMonochrome
    .if TOS_VERSION < $104
    btst #MONOCHROME_BIT,[Mfp]
    .else
    btst #MONOCHROME_BIT,d1
    .endif
    bne SameMonitor
    ; It was put in: waits a moment, but doesn't look again.
    move.w #MONITOR_WAIT,d0
    Wait:
    dbf d0,Wait
    move.b #HIGH_RESOLUTION,d0
    bra ChangeResolution
    WasMonochrome:
    .if TOS_VERSION < $104
    btst #MONOCHROME_BIT,[Mfp]
    .else
    btst #MONOCHROME_BIT,d1
    .endif
    beq SameMonitor
    ; A color monitor: its resolution is the usual one.
    move.b [defshiftmd,a5],d0
    cmp.b #HIGH_RESOLUTION,d0
    blt ChangeResolution
    clr.b d0
    ChangeResolution:
    move.b d0,[sshiftmd,a5]
    .if TOS_VERSION < $104
    move.b d0,[Resolution]
    .else
    move.b d0,[Resolution - ADDRESSES,a5]
    .endif
    movea.l [swv_vec,a5],a0
    jsr [a0]
    SameMonitor:
    .if TOS_VERSION < $104
    bsr.w BlinkCursor
    .else
    jsr [BlinkCursor]
    .endif

    ; The colors.
    suba.l a5,a5
    tst.l [colorptr,a5]
    beq HasColors
    movea.l [colorptr,a5],a0
    .if TOS_VERSION < $104
    lea [Palette],a1
    .else
    lea [Palette - ADDRESSES,a5],a1
    .endif
    move.w #16 - 1,d0
    NextColor:
    move.w [a0]+,[a1]+
    dbf d0,NextColor
    clr.l [colorptr,a5]

    ; The screen.
    HasColors:
    tst.l [screenpt,a5]
    beq HasScreen
    move.l [screenpt,a5],[_v_bas_ad,a5]
    .if TOS_VERSION >= $106
    move.b [_v_bas_ad + 3,a5],[ScreenLow - ADDRESSES,a5]
    .endif
    .if TOS_VERSION >= $104
    move.b [_v_bas_ad + 2,a5],[ScreenMiddle - ADDRESSES,a5]
    move.b [_v_bas_ad + 1,a5],[ScreenHigh - ADDRESSES,a5]
    .else
    move.l [_v_bas_ad,a5],d0
    lsr.l #8,d0
    move.b d0,[ScreenMiddle]
    lsr.w #8,d0
    move.b d0,[ScreenHigh]
    .endif
    HasScreen:
    bsr.w WatchDrives

    ; The queue.
    move.w [nvbls],d7
    beq QueueDone
    subq.l #1,d7
    movea.l [_vblqueue],a0
    NextEntry:
    movea.l [a0]+,a1
    cmpa.l #0,a1
    beq Empty
    movem.l d7/a0,-[a7]
    jsr [a1]
    movem.l [a7]+,d7/a0
    Empty:
    dbf d7,NextEntry

    ; A picture of the screen is to be printed when <_prt_cnt> is 0.
    QueueDone:
    suba.l a5,a5
    tst.w [_prt_cnt,a5]
    bne Restore
    bsr.w PrintScreen
    Restore:
    movem.l [a7]+,d0-d7/a0-a6
    Skipped:
    addq.w #1,[vblsem]
.endproc

;; Returns from an exception, and does nothing.
.proc Ignore
    rte
.endproc

;; The XBIOS call `Vsync`: waits for the next vertical blanking.
.proc WaitForBlank
    ; The wait needs the interrupt.
    move sr,-[a7]
    andi #~INTERRUPT_BITS & $FFFF,sr
    move.l [_frclock],d0
    Wait:
    cmp.l [_frclock],d0
    beq Wait
    move [a7]+,sr
    rts
.endproc

;; Goes to <etv_critic>'s routine after a disk's error, with the error's code and the drive on the stack.
;; In: a7 = the stack, which after the return address has the code, a word, and the drive, a word
;; Out: d0 = <RETRY>, or an error's code
.proc CallCritic
    move.l [etv_critic],-[a7]
.endproc

;; <etv_critic>'s routine until the AES has its own: the error stands.
;; Out: d0 = -1
.proc CriticAnswer
    moveq #-1,d0
    rts
.endproc

;; The XBIOS's calls, `trap #14`.
;; In: a7 = the trap's frame, after the call's number and arguments, which are on the caller's own stack
;; Out: d0 = the call's answer
.proc XbiosTrap
    lea [XbiosCalls,pc],a0
    bra RunCall
.endproc

;; The BIOS's calls, `trap #13`.
;; In: a7 = the trap's frame, after the call's number and arguments, which are on the caller's own stack
;; Out: d0 = the call's answer
.proc BiosTrap
    lea [BiosCalls,pc],a0
    ; Falls into RunCall.
.endproc

;; Runs a call, with the caller's registers and return address saved where <savptr> says, not on the stack, so that a
;; call's routine can itself make calls. The routine gets 0 in A5.
;; In: a0 = the calls' table: their number, a word, and then their routines' addresses, or a vector's with
;;   <THROUGH_VECTOR>
.proc RunCall
    movea.l [savptr],a1
    move.w [a7]+,d0
    move.w d0,-[a1]
    move.l [a7]+,-[a1]
    .if TOS_VERSION >= $106
    ; A processor with long frames has one more word there.
    tst.w [longframe]
    beq HasFrame
    tst.w [a7]+
    HasFrame:
    nop
    .endif
    movem.l d3-d7/a3-a7,-[a1]
    move.l a1,[savptr]

    ; The arguments are on the user's stack if the caller was in user mode.
    btst #SUPERVISOR_BIT,d0
    bne HasStack
    move usp,a7
    HasStack:
    move.w [a7]+,d0
    cmp.w [a0]+,d0
    bge Finish
    lsl.w #2,d0
    move.l [0,a0,d0.w],d0
    movea.l d0,a0
    bpl HasRoutine
    movea.l [a0],a0
    HasRoutine:
    suba.l a5,a5
    jsr [a0]

    ; The saved registers, whatever stack the call has left.
    Finish:
    movea.l [savptr],a1
    movem.l [a1]+,d3-d7/a3-a7
    .if TOS_VERSION >= $106
    tst.w [longframe]
    beq HasReturn
    clr.w -[a7]
    HasReturn:
    nop
    .endif
    move.l [a1]+,-[a7]
    move.w [a1]+,-[a7]
    move.l a1,[savptr]
    rte
.endproc

;; The BIOS's calls, by their numbers. The disks' three go through vectors.
BiosCalls:
    .dbyt 12
    Long GetMemory
    Long ConsoleStatus
    Long ConsoleInput
    Long ConsoleOutput
    Long THROUGH_VECTOR | hdv_rw
    Long SetException
    Long GetTick
    Long THROUGH_VECTOR | hdv_bpb
    Long ConsoleOutputStatus
    Long THROUGH_VECTOR | hdv_mediach
    Long GetDrives
    Long GetShiftKeys

;; The XBIOS's calls, by their numbers. There is a call for the numbers 0 and 2 to 39, from TOS 1.02 on for 64, and from
;; TOS 1.04 on for 41.
XbiosCalls:
    .if TOS_VERSION < $102
    .dbyt 40
    .else
    .dbyt 65
    .endif
    Long SetMouse
    Long DoNothing
    Long GetShownScreen
    Long GetScreen
    Long GetResolution
    Long SetScreen
    Long SetPalette
    Long SetColor
    Long ReadFloppy
    Long WriteFloppy
    Long FormatFloppy
    Long GetDebugMessage
    Long WriteMidi
    Long SetMfpInterrupt
    Long GetQueue
    Long SetSerialPort
    Long SetKeyTables
    Long GetRandomNumber
    Long MakeBootSector
    Long VerifyFloppy
    Long PrintScreen
    Long SetCursor
    .if TOS_VERSION < $102
    Long SetKeyboardTime
    Long GetKeyboardTime
    .else
    Long SetTime
    Long GetTime
    .endif
    Long ResetKeyTables
    Long WriteKeyboard
    Long DisableMfpInterrupt
    Long EnableMfpInterrupt
    Long AccessSound
    Long ClearPortBits
    Long SetPortBits
    Long SetMfpTimer
    Long PlaySound
    Long SetPrinter
    Long GetKeyboardRoutines
    Long SetKeyRepeat
    Long PrintPicture
    Long WaitForBlank
    Long RunInSupervisorMode
    Long DiscardAes
    .if TOS_VERSION >= $102
    Long DoNothing
    .if TOS_VERSION < $104
    Long DoNothing
    .else
    Long SetStepRate
    .endif
    Long DoNothing
    Long DoNothing
    Long DoNothing
    Long DoNothing
    Long DoNothing
    Long DoNothing
    Long DoNothing
    Long DoNothing
    Long DoNothing
    Long DoNothing
    Long DoNothing
    Long DoNothing
    Long DoNothing
    Long DoNothing
    Long DoNothing
    Long DoNothing
    Long DoNothing
    Long DoNothing
    Long DoNothing
    Long DoNothing
    Long DoNothing
    Long DoNothing
    Long SetBlitter
    .endif

;; The XBIOS call `Supexec`: runs a program's routine, in supervisor mode as every call.
.proc RunInSupervisorMode
    .enum Frame
        ROUTINE = 4
    .endenum
    movea.l [Frame::ROUTINE,a7],a0
    jmp [a0]
.endproc

;; The BIOS call `Bconstat`: whether a character device has something to read.
.proc ConsoleStatus
    .if TOS_VERSION < $104
    .if TOS_VERSION >= $102
    lea [xconstat],a0
    .endif
    .else
    lea [xconstat,a5],a0
    .endif
    .if TOS_VERSION < $102
    lea [StatusRoutines,pc],a0
    .endif
    bra ConsoleOutput::CallDevice
.endproc

;; The BIOS call `Bconin`: reads a character from a device, and waits for it.
.proc ConsoleInput
    .if TOS_VERSION < $104
    .if TOS_VERSION >= $102
    lea [xconin],a0
    .endif
    .else
    lea [xconin,a5],a0
    .endif
    .if TOS_VERSION < $102
    lea [InputRoutines,pc],a0
    .endif
    bra ConsoleOutput::CallDevice
.endproc

;; The BIOS call `Bcostat`: whether a character device can take a character.
.proc ConsoleOutputStatus
    .if TOS_VERSION < $104
    .if TOS_VERSION >= $102
    lea [xcostat],a0
    .endif
    .else
    lea [xcostat,a5],a0
    .endif
    .if TOS_VERSION < $102
    lea [OutputStatusRoutines,pc],a0
    .endif
    bra ConsoleOutput::CallDevice
.endproc

;; The BIOS call `Bconout`: writes a character to a device.
.proc ConsoleOutput
    .enum Frame
        DEVICE = 4
    .endenum
    .if TOS_VERSION < $104
    .if TOS_VERSION >= $102
    lea [xconout],a0
    .endif
    .else
    lea [xconout,a5],a0
    .endif
    .if TOS_VERSION < $102
    lea [OutputRoutines,pc],a0
    .endif
    CallDevice:
    move.w [Frame::DEVICE,a7],d0
    lsl.w #2,d0
    movea.l [0,a0,d0.w],a0
    jmp [a0]
.endproc

.if TOS_VERSION < $102

;; The routines of the BIOS call `Bconstat`, by device: the printer, the serial port, the console, MIDI, the keyboard
;; and the screen without control characters.
StatusRoutines:
    Long DoNothing
    Long SerialStatus
    Long ConsoleInputStatus
    Long MidiStatus
    Long DoNothing
    Long DoNothing

;; The routines of the BIOS call `Bconin`, by device.
InputRoutines:
    Long PrinterInput
    Long SerialInput
    Long GetKey
    Long MidiInput
    Long DoNothing
    Long DoNothing

;; The routines of the BIOS call `Bcostat`, by device. MIDI's and the keyboard's are the wrong way round.
OutputStatusRoutines:
    Long PrinterStatus
    Long SerialOutputStatus
    Long AlwaysReady
    Long KeyboardOutputStatus
    Long MidiOutputStatus
    Long DoNothing

;; The routines of the BIOS call `Bconout`, by device.
OutputRoutines:
    Long PrinterOutput
    Long SerialOutput
    Long WriteScreenCharacter
    Long MidiOutput
    Long KeyboardOutput
    Long WriteScreenRaw

.else

;; The character devices' routines, for <xconstat>, <xconin>, <xcostat> and <xconout>: in each eight, those of the
;; printer, the serial port, the console, the MIDI port, the keyboard (for <xcostat> the keyboard before the MIDI port),
;; the screen without control characters, and two that don't exist.
CharacterRoutines:
    Long DoNothing
    Long SerialStatus
    Long ConsoleInputStatus
    Long MidiStatus
    Long DoNothing
    Long DoNothing
    Long DoNothing
    Long DoNothing
    Long PrinterInput
    Long SerialInput
    Long GetKey
    Long MidiInput
    Long DoNothing
    Long DoNothing
    Long DoNothing
    Long DoNothing
    Long PrinterStatus
    Long SerialOutputStatus
    Long AlwaysReady
    Long KeyboardOutputStatus
    Long MidiOutputStatus
    Long DoNothing
    Long DoNothing
    Long DoNothing
    Long PrinterOutput
    Long SerialOutput
    Long WriteScreenCharacter
    Long MidiOutput
    Long KeyboardOutput
    Long WriteScreenRaw
    Long DoNothing
    Long DoNothing

.endif

;; The BIOS call `Drvmap`: which drives there are.
;; Out: d0 = <_drvbits>
.proc GetDrives
    move.l [_drvbits,a5],d0
    rts
.endproc

;; The BIOS call `Kbshift`: the shift keys that are down, which it can also set.
;; Out: d0 = the keys that were down
.proc GetShiftKeys
    .enum Frame
        MODE = 4
    .endenum
    moveq #0,d0
    move.b [ShiftKeys,a5],d0
    move.w [Frame::MODE,a7],d1
    bmi Done
    move.b d1,[ShiftKeys,a5]
    Done:
    rts
.endproc

;; The BIOS call `Getmpb`: describes the memory for programs to GEMDOS, as one free block.
.proc GetMemory
    .enum Frame
        PARAMETERS = 4
    .endenum
    movea.l [Frame::PARAMETERS,a7],a0
    lea [themd,a5],a1
    move.l a1,[a0]
    clr.l [MemoryPool::USED,a0]
    move.l a1,[MemoryPool::NEXT_LOOK,a0]
    clr.l [a1]
    move.l [_membot,a5],[4,a1]
    move.l [_memtop,a5],d0
    sub.l [_membot,a5],d0
    move.l d0,[8,a1]
    clr.l [$C,a1]
    rts
.endproc

;; The BIOS call `Setexc`: reads an exception's vector, and changes it unless the new one is negative.
;; Out: d0 = the vector that was there
.proc SetException
    .enum Frame
        NUMBER = 4
        ROUTINE = 6
    .endenum
    move.w [Frame::NUMBER,a7],d0
    lsl.w #2,d0
    suba.l a0,a0
    lea [0,a0,d0.w],a0
    move.l [a0],d0
    move.l [Frame::ROUTINE,a7],d1
    bmi Done
    move.l d1,[a0]
    Done:
    rts
.endproc

;; The BIOS call `Tickcal`.
;; Out: d0 = the milliseconds between two calls of the system timer
.proc GetTick
    .if TOS_VERSION < $104
    clr.l d0
    .else
    moveq #0,d0
    .endif
    move.w [_timr_ms,a5],d0
    rts
.endproc

;; The XBIOS call `Physbase`.
;; Out: d0 = the address of the screen that is shown
.proc GetShownScreen
    moveq #0,d0
    .if TOS_VERSION < $104
    move.b [ScreenHigh],d0
    .else
    move.b [ScreenHigh - ADDRESSES,a5],d0
    .endif
    lsl.w #8,d0
    .if TOS_VERSION < $104
    move.b [ScreenMiddle],d0
    .else
    move.b [ScreenMiddle - ADDRESSES,a5],d0
    .endif
    lsl.l #8,d0
    .if TOS_VERSION >= $106
    move.b [ScreenLow - ADDRESSES,a5],d0
    .endif
    rts
.endproc

;; The XBIOS call `Logbase`.
;; Out: d0 = the address of the screen that is drawn on
.proc GetScreen
    move.l [_v_bas_ad,a5],d0
    rts
.endproc

;; The XBIOS call `Getrez`.
;; Out: d0 = the resolution, as <Resolution>'s
.proc GetResolution
    moveq #0,d0
    move.b [Resolution - ADDRESSES,a5],d0
    and.b #RESOLUTION_BITS,d0
    rts
.endproc

;; The XBIOS call `Setscreen`: changes the screen that is drawn on, the screen that is shown, and the resolution, each
;; unless it is negative. A change of the resolution clears the screen. Up to TOS 1.04, the screen that is shown starts
;; at a multiple of 256, whatever the address says.
.proc SetScreen
    .enum Frame
        DRAWN = 4
        SHOWN = 8
        SHOWN_HIGH = 9
        SHOWN_MIDDLE = $A
        SHOWN_LOW = $B
        RESOLUTION = $C
        RESOLUTION_LOW = $D
    .endenum
    tst.l [Frame::DRAWN,a7]
    bmi DrawnDone
    move.l [Frame::DRAWN,a7],[_v_bas_ad,a5]
    DrawnDone:
    tst.l [Frame::SHOWN,a7]
    bmi ShownDone
    .if TOS_VERSION < $104
    move.b [Frame::SHOWN_HIGH,a7],[ScreenHigh]
    move.b [Frame::SHOWN_MIDDLE,a7],[ScreenMiddle]
    .else
    move.b [Frame::SHOWN_HIGH,a7],[ScreenHigh - ADDRESSES,a5]
    move.b [Frame::SHOWN_MIDDLE,a7],[ScreenMiddle - ADDRESSES,a5]
    .endif
    .if TOS_VERSION >= $106
    move.b [Frame::SHOWN_LOW,a7],[ScreenLow - ADDRESSES,a5]
    .endif
    ShownDone:
    tst.w [Frame::RESOLUTION,a7]
    bmi Done

    ; The Shifter's resolution is changed at the start of a frame. The vertical blanking's work is then held off while
    ; the screen's text is set up.
    move.b [Frame::RESOLUTION_LOW,a7],[sshiftmd,a5]
    bsr.w WaitForBlank
    .if TOS_VERSION < $104
    move.b [sshiftmd,a5],[Resolution]
    .else
    move.b [sshiftmd,a5],[Resolution - ADDRESSES,a5]
    .endif
    clr.w [vblsem,a5]
    jsr [StartScreenText]
    .if TOS_VERSION < $104
    move.w #1,[vblsem]
    .else
    move.w #1,[vblsem,a5]
    .endif
    Done:
    rts
.endproc

;; The XBIOS call `Setpalette`: has the next vertical blanking set all 16 colors.
.proc SetPalette
    .enum Frame
        COLORS = 4
    .endenum
    move.l [Frame::COLORS,a7],[colorptr,a5]
    rts
.endproc

;; The XBIOS call `Setcolor`: reads a color, and changes it unless the new one is negative.
;; Out: d0 = the color that was there
.proc SetColor
    .enum Frame
        NUMBER = 4
        COLOR = 6
    .endenum
    move.w [Frame::NUMBER,a7],d1
    add.w d1,d1
    and.w #16 * 2 - 1,d1
    .if TOS_VERSION < $104
    lea [Palette],a0
    .else
    lea [Palette - ADDRESSES,a5],a0
    .endif
    move.w [0,a0,d1.w],d0
    .if TOS_VERSION >= $106
    and.w #STE_COLOR_BITS,d0
    .else
    and.w #COLOR_BITS,d0
    .endif
    tst.w [Frame::COLOR,a7]
    bmi Done
    move.w [Frame::COLOR,a7],[0,a0,d1.w]
    Done:
    rts
.endproc

;; The XBIOS call `Puntaes`: does away with an AES in RAM, and restarts the system without it. An AES in ROM stays, and
;; the call returns.
.proc DiscardAes
    movea.l [Header + 18,pc],a0
    cmpi.l #GEM_MAGIC,[a0]
    bne Done
    .if TOS_VERSION < $104
    cmpa.l [phystop],a0
    .else
    cmpa.l [phystop,a5],a0
    .endif
    bge Done
    clr.l [a0]
    bra.w Restart
    Done:
    rts
.endproc

;; Where every exception without a routine leads: keeps the processor's state where a debugger can find it, draws as
;; many bombs as the exception's number, and ends the program. A fault from TOS 1.04 on: A5 is always kept as 0.
.proc ReportCrash
    ; The return address of this call has the exception's number in its high byte, as the vector had.
    bsr SaveCrash
    nop
.endproc

.proc SaveCrash
    .if TOS_VERSION < $104
    move.l [a7]+,[$3C4]
    movem.l d0-d7/a0-a7,[$384]
    .else
    suba.l a5,a5
    move.l [a7]+,[$3C4,a5]
    movem.l d0-d7/a0-a7,[$384,a5]
    .endif

    ; The user's stack pointer, and the top of the supervisor's stack.
    move usp,a0
    .if TOS_VERSION < $104
    move.l a0,[$3C8]
    .else
    move.l a0,[$3C8,a5]
    .endif
    moveq #CRASH_WORDS - 1,d0
    .if TOS_VERSION < $104
    lea [$3CC],a0
    .else
    lea [$3CC,a5],a0
    .endif
    movea.l a7,a1
    NextWord:
    move.w [a1]+,[a0]+
    dbf d0,NextWord
    .if TOS_VERSION < $104
    move.l #CRASH_VALID,[$380]
    .else
    move.l #CRASH_VALID,[$380,a5]
    .endif

    ; The bombs.
    moveq #0,d1
    .if TOS_VERSION < $104
    move.b [$3C4],d1
    .else
    move.b [$3C4,a5],d1
    .endif
    subq.w #1,d1
    bsr DrawBombs

    ; Ends the program: `Pterm` with an error, or up to TOS 1.02 `Pterm0`.
    .if TOS_VERSION < $104
    move.l #CallSavesEnd,[$4A2]
    move.w #1,-[a7]
    clr.l -[a7] ; <GEMDOS_PTERM0>, and a word that it doesn't look at
    .else
    move.l #CallSavesEnd,[$4A2,a5]
    move.w #ERROR_GENERAL & $FFFF,-[a7]
    move.w #GEMDOS_PTERM,-[a7]
    .endif
    trap #1
    bra.w Restart
.endproc

;; Draws a row of bombs in the middle of the screen that is shown.
;; In: d1 = their number, less 1, a5 = 0, needed from TOS 1.04 on
.proc DrawBombs
    .if TOS_VERSION < $104
    move.b [Resolution],d7
    .else
    move.b [Resolution - ADDRESSES,a5],d7
    .endif
    and.w #RESOLUTION_BITS,d7
    add.w d7,d7

    ; The screen's address, and the middle line.
    .if TOS_VERSION < $104
    clr.l d0
    move.b [ScreenHigh],d0
    .else
    moveq #0,d0
    move.b [ScreenHigh - ADDRESSES,a5],d0
    .endif
    lsl.w #8,d0
    .if TOS_VERSION < $104
    move.b [ScreenMiddle],d0
    .else
    move.b [ScreenMiddle - ADDRESSES,a5],d0
    .endif
    lsl.l #8,d0
    .if TOS_VERSION >= $106
    move.b [ScreenLow - ADDRESSES,a5],d0
    .endif
    movea.l d0,a0
    adda.w [BombPlaces,pc,d7.w],a0

    ; Each line of the bomb, in all the planes.
    lea [Bomb],a1
    move.w #BOMB_LINES - 1,d6
    NextLine:
    move.w d1,d2
    movea.l a0,a2
    NextBomb:
    move.w [BombPlanes,pc,d7.w],d5
    NextPlane:
    move.w [a1],[a0]+
    dbf d5,NextPlane
    dbf d2,NextBomb
    addq.w #2,a1
    adda.w [BombLineBytes,pc,d7.w],a2
    movea.l a2,a0
    dbf d6,NextLine
    rts
.endproc

;; Where the bombs start on the screen, by the resolution.
BombPlaces:
    .dbyt 16000, 16000, 16000, 16000

;; The planes, less 1, by the resolution.
BombPlanes:
    .dbyt 4 - 1, 2 - 1, 1 - 1, 1 - 1

;; The bytes of a line of the screen, by the resolution.
BombLineBytes:
    .dbyt 160, 160, 80, 80

;; Copies a sector a byte at a time, as one of its addresses can be odd.
.proc CopySector
    .enum Frame
        SOURCE = 4
        TARGET = 8
    .endenum
    movea.l [Frame::SOURCE,a7],a0
    movea.l [Frame::TARGET,a7],a1
    move.w #SECTOR_BYTES / 8 - 1,d0
    NextBytes:
    move.b [a0]+,[a1]+
    move.b [a0]+,[a1]+
    move.b [a0]+,[a1]+
    move.b [a0]+,[a1]+
    move.b [a0]+,[a1]+
    move.b [a0]+,[a1]+
    move.b [a0]+,[a1]+
    move.b [a0]+,[a1]+
    dbf d0,NextBytes
    rts
.endproc

;; Goes to <hdv_init>'s routine, which looks for the floppy drives.
.proc InitializeDrives
    move.l [hdv_init],-[a7]
    rts
.endproc

;; The programs of the AUTO folder: the path, and in it the name alone.
AutoProgramsName:
    .byte "\AUTO\"
AutoProgramNames:
    .byte "*.PRG", 0

    ; Not used.
    .byte $12, $34, $56, $78, $9A, $BC, $DE, $F0

;; Runs the programs in the start disk's AUTO folder, in the order of its directory. A first program is made without a
;; file, whose code is <RunAutoPrograms>, as GEMDOS runs programs only for a program.
.proc RunAutoFolder
    ; GEMDOS's `Pexec` doesn't keep the stack, so the return address goes elsewhere.
    lea [AutoProgramsName,pc],a0
    lea [AutoProgramsName + 6,pc],a1
    move.l [a7]+,[AutoReturn]
    suba.l a5,a5
    move.l a0,[AutoPattern,a5]
    move.l a1,[AutoName,a5]
    move.l [_drvbits,a5],d0

    ; Only from a drive that is there.
    move.w [_bootdev],d1
    btst d1,d0
    beq Done

    ; Makes the base page, and runs it.
    lea [EmptyText,pc],a0
    move.l a0,-[a7]
    move.l a0,-[a7]
    move.l a0,-[a7]
    move.w #PEXEC_BASE_PAGE,-[a7]
    move.w #GEMDOS_PEXEC,-[a7]
    trap #1
    adda.w #$10,a7
    movea.l d0,a0
    move.l #RunAutoPrograms,[8,a0]
    move.l a3,-[a7]
    move.l d0,-[a7]
    move.l a3,-[a7]
    move.w #PEXEC_RUN,-[a7]
    move.w #GEMDOS_PEXEC,-[a7]
    trap #1
    adda.w #$10,a7
    Done:
    move.l [AutoReturn],-[a7]
    rts
.endproc

;; The first program, which runs the AUTO folder's programs one after the other.
.proc RunAutoPrograms
    .enum Frame
        BASE_PAGE = 4
    .endenum
    ; Goes to supervisor mode, with a stack in the base page, and gives back the memory that isn't its own.
    clr.l -[a7]
    move.w #GEMDOS_SUPER,-[a7]
    trap #1
    addq.w #6,a7
    movea.l d0,a4
    movea.l [Frame::BASE_PAGE,a7],a5
    lea [BASE_PAGE_BYTES,a5],a7
    move.l #BASE_PAGE_BYTES,-[a7]
    move.l a5,-[a7]
    clr.w -[a7]
    move.w #GEMDOS_MSHRINK,-[a7]
    trap #1
    addq.w #6,a7
    tst.w d0
    bne Done

    ; The first call finds the first program, and the later ones the next. The arguments of the first stay on the stack
    ; below for `Fsfirst`, so what is taken off the stack after it is more.
    move.w #EVERY_PROGRAM,-[a7]
    move.l [AutoPattern],-[a7]
    move.w #GEMDOS_FSFIRST,-[a7]
    moveq #8,d7
    NextProgram:
    pea [AutoMatch]
    move.w #GEMDOS_FSETDTA,-[a7]
    trap #1
    addq.w #6,a7
    trap #1
    adda.w d7,a7
    tst.w d0
    bne Done

    ; The path: the folder's, and the program's name.
    movea.l [AutoPattern],a0
    movea.l [AutoName],a2
    lea [AutoPath],a1
    NextPathCharacter:
    move.b [a0]+,[a1]+
    cmpa.l a0,a2
    bne NextPathCharacter
    lea [AutoMatch + FileMatch::NAME],a0
    NextNameCharacter:
    move.b [a0]+,[a1]+
    bne NextNameCharacter

    ; Runs it.
    pea [EmptyText,pc]
    pea [EmptyText,pc]
    pea [AutoPath]
    clr.w -[a7]
    move.w #GEMDOS_PEXEC,-[a7]
    trap #1
    adda.w #$10,a7
    moveq #2,d7
    move.w #GEMDOS_FSNEXT,-[a7]
    bra NextProgram

    ; The return goes back to the start, with the start's stack, and not to GEMDOS.
    Done:
    lea [FirstStackEnd],a7
    move.l [AutoReturn],-[a7]
    rts
.endproc

;; The XBIOS call `Scrdmp`: goes to <scr_dump>'s routine to print the screen.
.proc PrintScreen
    movea.l [scr_dump],a0
    jsr [a0]
    move.w #$FFFF,[_prt_cnt]
    rts
.endproc

;; <scr_dump>'s routine: has <PrintPicture> print the whole screen, as the printer's settings say.
.proc DumpScreen
    suba.l a5,a5
    move.l [_v_bas_ad,a5],[ScreenJob,a5]
    clr.w [ScreenJob + PrintJob::OFFSET,a5]

    ; The size, by the resolution.
    clr.w d0
    move.b [sshiftmd,a5],d0
    move.w d0,[ScreenJob + PrintJob::RESOLUTION,a5]
    add.w d0,d0
    lea [PictureSizes,pc],a0
    move.w [0,a0,d0.w],[ScreenJob + PrintJob::COLUMNS,a5]
    move.w [6,a0,d0.w],[ScreenJob + PrintJob::LINES,a5]
    clr.w [ScreenJob + PrintJob::LEFT,a5]
    clr.w [ScreenJob + PrintJob::RIGHT,a5]
    move.l #Palette & BUS_LINES,[ScreenJob + PrintJob::COLORS,a5]
    clr.w [ScreenJob + PrintJob::MASKS,a5]

    ; The quality, the port and the printer, from the printer's settings.
    move.w [PrinterSettings,a5],d1
    lsr.w #3,d1
    and.w #1,d1
    move.w d1,[ScreenJob + PrintJob::QUALITY,a5]
    move.w [PrinterSettings,a5],d1
    move.w d1,d0
    lsr.w #4,d0
    and.w #1,d0
    move.w d0,[ScreenJob + PrintJob::PORT,a5]
    and.w #PRINTER_KIND_BITS,d1
    move.b [PrinterKinds,pc,d1.w],d0
    move.w d0,[ScreenJob + PrintJob::PRINTER]
    pea [ScreenJob,a5]
    .if TOS_VERSION < $104
    move.w #1,[_prt_cnt]
    .else
    move.w #1,[_prt_cnt,a5]
    .endif
    bsr.w PrintPicture
    move.w #$FFFF,[_prt_cnt]
    addq.w #4,a7
    rts
.endproc

;; The screen's columns, and then its lines, by the resolution.
PictureSizes:
    .dbyt 320, 640, 640
    .dbyt 200, 200, 400

;; The printers, by the low three bits of `Setprt`'s settings.
PrinterKinds:
    .byte PRINTER_MONOCHROME, PRINTER_DAISY_WHEEL, PRINTER_COLOR, $FF
    .byte PRINTER_EPSON, $FF, $FF, $FF

;; The bomb that <DrawBombs> draws.
Bomb:
    .dbyt %0000011000000000
    .dbyt %0010100100000000
    .dbyt %0000000010000000
    .dbyt %0100100001000000
    .dbyt %0001000111110000
    .dbyt %0000000111110000
    .dbyt %0000011111111100
    .dbyt %0000111111111110
    .if TOS_VERSION < $102
    .dbyt %0000111111111110
    .else
    .dbyt %0000110111111110
    .endif
    .dbyt %0001111111111111
    .dbyt %0001111111101111
    .dbyt %0000111111101110
    .dbyt %0000111111011110
    .dbyt %0000011111111100
    .dbyt %0000001111111000
    .dbyt %0000000011100000

;; Waits until the picture's last line has gone by, so that its timing can change without harm.
;; In: a6 = the return address
.proc WaitForLine
    ; A0: the timer's data. A1: its control register.
    ; Timer B counts the lines that the Shifter shows, down from 240. After 239 of them it is in a picture.
    lea [TimerBData],a0
    lea [TimerBControl],a1
    move.b #TIMER_RESET,[a1]
    moveq #1,d4
    move.b #0,[a1]
    move.b #LINES_TO_COUNT,[a0]
    move.b #TIMER_EVENTS,[TimerBControl]
    WaitForEnd:
    move.b [a0],d0
    cmp.b d4,d0
    bne WaitForEnd

    ; The count then stands still only when no line is shown.
    NextLook:
    move.b [a0],d4
    move.w #LINE_LOOKS - 1,d3
    IsSame:
    cmp.b [a0],d4
    bne NextLook
    dbf d3,IsSame
    move.b #TIMER_RESET,[a1]
    jmp [a6]
.endproc

;; Looks through the memory for programs that stay after a reset, at each 512 bytes from <phystop> down to
;; <ResidentsEnd>, and runs them: each has <RESIDENT_VALID> and its own address first, and words that add up to
;; <RESIDENT_CHECKSUM>.
.proc RunResidentPrograms
    movea.l [phystop],a0
    NextPlace:
    suba.w #$200,a0
    cmpa.l #ResidentsEnd,a0
    beq Done
    cmpi.l #RESIDENT_VALID,[a0]
    bne NextPlace
    cmpa.l [4,a0],a0
    bne NextPlace
    clr.w d0
    movea.l a0,a1
    move.w #SECTOR_WORDS - 1,d1
    NextWord:
    add.w [a1]+,d0
    dbf d1,NextWord
    cmp.w #RESIDENT_CHECKSUM,d0
    bne NextPlace

    ; The register that has the place is kept.
    move.l a0,-[a7]
    jsr [8,a0]
    movea.l [a7]+,a0
    bra NextPlace
    Done:
    rts
.endproc

.if TOS_VERSION >= $102

;; The XBIOS call `Gettime`: reads the clock chip, or the keyboard's clock on a machine without one.
;; Out: d0 = the date and the time, as GEMDOS keeps them
.proc GetTime
    lea [ReadClock],a3
    lea [GetKeyboardTime],a4
    bra SetTime::Choose
.endproc

;; The XBIOS call `Settime`: sets the clock chip, or the keyboard's clock on a machine without one.
.proc SetTime
    .enum Frame
        TIME = 4
    .endenum
    lea [WriteClock],a3
    lea [SetKeyboardTime],a4
    Choose:
    bsr.w FindClock
    bcc HasClock
    movea.l a4,a3
    HasClock:
    jmp [a3]
.endproc

;; Copies the ROM's header to memory, where <_sysbase> points while the AUTO folder's programs run. The copy starts with
;; a branch to a jump before it, and has the date also in the place of the country's configuration.
.proc CopyHeader
    lea [RomStart,pc],a0
    lea [HeaderCopy],a1
    moveq #HEADER_BYTES - 1,d0
    NextByte:
    move.b [0,a0,d0.w],[0,a1,d0.w]
    dbf d0,NextByte
    move.w [HeaderJump,pc],[-6,a1]
    move.l [4,a1],[-4,a1]
    move.w [HeaderJump::Back,pc],[a1]
    move.w [$1E,a1],[$1C,a1]
    move.l a1,[_sysbase]
    rts
.endproc

;; The instructions that <CopyHeader> puts around the header's copy.
.proc HeaderJump
    jmp [0]
    Back:
    bra HeaderJump
.endproc

;; The XBIOS call `Blitmode`: whether the VDI uses the blitter, and whether there is one.
;; Out: d0 = bit 0 set when the blitter was in use, and bit 1 when there is one
.proc SetBlitter
    .enum Frame
        MODE = 4
    .endenum
    ; Bit 0 can only be set when there is a blitter.
    bsr FindBlitter
    move.w d0,d4
    move.w d0,d5
    lsr.w #1,d5
    or.w #~1 & $FFFF,d5
    .if TOS_VERSION < $104
    bsr.w GetBlitterUse
    .else
    jsr [GetBlitterUse]
    .endif
    move.w d0,d3
    move.w [Frame::MODE,a7],d0
    bmi Done
    and.w d5,d0
    or.w d4,d0
    .if TOS_VERSION < $104
    bsr.w SetBlitterUse
    .else
    jsr [SetBlitterUse]
    .endif
    Done:
    move.w d3,d0
    rts
.endproc

;; Looks for the blitter.
;; Out: d0 = 2 when there is one, or 0
.proc FindBlitter
    move sr,d1
    move.w #0,d0
    suba.l a0,a0
    movea.l a7,a2

    ; A bus error comes back to <NoBlitter>, with the stack as it is here.
    ori #INTERRUPT_BITS,sr
    movea.l [BusErrorVector,a0],a1
    move.l #NoBlitter,[BusErrorVector,a0]
    tst.w [BlitterHalftone - ADDRESSES,a0]
    moveq #2,d0
    NoBlitter:
    move.l a1,[BusErrorVector,a0]
    move d1,sr
    movea.l a2,a7
    rts
.endproc

.endif
