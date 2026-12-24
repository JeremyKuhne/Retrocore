; retrocore: style=strict
;; TOS 2.05 AND 2.06: THE BIOS'S AND THE XBIOS'S CALLS
;;
;; The two traps, the interrupts of the picture, the simple calls, what a crash does, and the programs of the AUTO
;; folder. A call's arguments are on the stack, over the return address: the first at `4(A7)`. Every routine that a call
;; reaches finds 0 in A5. Tos.asm describes the system as a whole.

;; The colors at the start: white, red, green, yellow, blue, magenta, cyan, light gray, dark gray, six paler colors, and
;; black. The first 16 words of <Palette>. An STE's digits are 0 to $F, with bit 0 of the level in bit 3.
StartColors:
    .dbyt $0FFF, $0F00, $00F0, $0FF0, $000F, $0F0F, $00FF, $0555
    .dbyt $0333, $0F33, $03F3, $0FF3, $033F, $0F3F, $03FF, 0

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

    ; The queue. A fault: when it has no places, all that follows up to <QueueDone> is left out too.
    move.w [nvbls],d7
    beq.w QueueDone
    subq.l #1,d7
    movea.l [_vblqueue].w,a0
    NextEntry:
    movea.l [a0]+,a1
    cmpa.w #0,a1
    beq Empty
    movem.l d7/a0,-[a7]
    jsr [a1]
    movem.l [a7]+,d7/a0
    Empty:
    dbf d7,NextEntry
    .if TOS_VERSION >= $206

    ; The monitor: a monochrome one with a color resolution, or the other way round, can only mean that it was changed.
    ; The monochrome line is the other way round while sound plays from the memory. The line is read until it is the
    ; same twice and the sound hasn't started or stopped in between.
    move.b [Mfp].w,d1
    tst.b [HasSoundDma]
    beq HasMonitor
    .endif
    move sr,-[a7]
    ori #INTERRUPT_BITS,sr
    ReadMonitor:
    move.b [SoundDmaControl + 1].w,d0
    move.b [Mfp].w,d1
    btst #MONOCHROME_BIT,d1
    sne d1
    move.b [Mfp].w,d2
    btst #MONOCHROME_BIT,d2
    sne d2
    cmp.b d1,d2
    bne ReadMonitor
    cmp.b [SoundDmaControl + 1].w,d0
    bne ReadMonitor
    move [a7]+,sr
    btst #SOUND_PLAYS_BIT,d0
    beq HasMonitor
    not.b d1
    HasMonitor:
    move.b [Resolution].w,d0
    and.b #RESOLUTION_BITS,d0
    cmp.b #HIGH_RESOLUTION,d0
    bge WasMonochrome
    btst #MONOCHROME_BIT,d1
    bne SameMonitor
    ; It was put in: waits for the next picture, but doesn't look again.
    .if TOS_VERSION >= $206
    bsr.w WaitForBlank2
    .else
    bsr.w WaitForLine2
    .endif
    move.b #HIGH_RESOLUTION,d0
    bra ChangeResolution
    WasMonochrome:
    btst #MONOCHROME_BIT,d1
    beq SameMonitor
    ; A color monitor: its resolution is the usual one.
    move.b [defshiftmd].w,d0
    cmp.b #HIGH_RESOLUTION,d0
    blt ChangeResolution
    clr.b d0
    ChangeResolution:
    move.b d0,[sshiftmd].w
    move.b d0,[Resolution].w
    movea.l [swv_vec].w,a0
    jsr [a0]
    SameMonitor:
    jsr [BlinkCursor]

    ; The colors.
    tst.l [colorptr].w
    beq HasColors
    movea.l [colorptr].w,a0
    lea [Palette].w,a1
    move.w #16 / 2 - 1,d1
    NextColors:
    move.l [a0]+,[a1]+
    dbf d1,NextColors
    clr.l [colorptr].w

    ; The screen.
    HasColors:
    tst.l [screenpt].w
    beq HasScreen
    move.l [screenpt].w,[_v_bas_ad].w
    .if TOS_VERSION < $206
    move.b [_v_bas_ad + 3].w,[ScreenLow].w
    .endif
    move.b [_v_bas_ad + 2].w,[ScreenMiddle].w
    move.b [_v_bas_ad + 1].w,[ScreenHigh].w
    .if TOS_VERSION >= $206
    move.b [_v_bas_ad + 3].w,[ScreenLow].w
    .endif
    HasScreen:
    bsr.w WatchDrives

    ; A picture of the screen is to be printed when <_prt_cnt> is 0.
    QueueDone:
    tst.w [_prt_cnt].w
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
    andi #BLANK_ALLOWED,sr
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
    ; A processor with long frames has one more word there.
    tst.w [longframe].w
    beq HasFrame
    tst.w [a7]+
    HasFrame:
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
    move.w d0,d1
    lsl.w #2,d1
    move.l [0,a0,d1.w],d1
    movea.l d1,a0
    bpl HasRoutine
    movea.l [a0],a0
    HasRoutine:
    suba.l a5,a5
    jsr [a0]

    ; The saved registers, whatever stack the call has left.
    Finish:
    movea.l [savptr],a1
    movem.l [a1]+,d3-d7/a3-a7
    tst.w [longframe].w
    beq HasReturn
    clr.w -[a7]
    HasReturn:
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

;; The XBIOS's calls, by their numbers. There is a call for the numbers 0, 2 to 39, 41 to 44 and
;; 64, and in TOS 2.06 for 47.
XbiosCalls:
    .dbyt 65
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
    Long SetTime
    Long GetTime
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
    Long DoNothing
    Long SetStepRate
    Long ReadHardDisk
    Long WriteHardDisk
    Long MapDevice
    Long DoNothing
    Long DoNothing
    .if TOS_VERSION >= $206
    Long SetWakeTime
    .else
    Long DoNothing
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
    Long SetBlitter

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
    lea [xconstat].w,a0
    moveq #BiosDevice::INPUT_STATUS,d1
    bra ConsoleOutput::CallDevice
.endproc

;; The BIOS call `Bconin`: reads a character from a device, and waits for it.
.proc ConsoleInput
    lea [xconin].w,a0
    moveq #BiosDevice::INPUT,d1
    bra ConsoleOutput::CallDevice
.endproc

;; The BIOS call `Bcostat`: whether a character device can take a character.
.proc ConsoleOutputStatus
    lea [xcostat].w,a0
    moveq #BiosDevice::OUTPUT_STATUS,d1
    bra ConsoleOutput::CallDevice
.endproc

;; The BIOS call `Bconout`: writes a character to a device.
.proc ConsoleOutput
    .enum Frame
        DEVICE = 4
    .endenum
    lea [xconout].w,a0
    moveq #BiosDevice::OUTPUT,d1
    CallDevice:
    move.w [Frame::DEVICE,a7],d0
    cmp.w #FIRST_SERIAL_DEVICE - 1,d0
    bls IsUsual

    ; A serial device: its record's routine. The record is 24 bytes, which are 8 and 16.
    subq.l #FIRST_SERIAL_DEVICE,d0
    cmp.w [SerialDeviceCount].w,d0
    bcc NoDevice
    movea.l [SerialDeviceTable].w,a0
    asl.w #3,d0
    adda.w d0,a0
    add.w d0,d0
    adda.w d0,a0
    movea.l [0,a0,d1.w],a0
    jmp [a0]
    NoDevice:
    moveq #0,d0
    rts
    IsUsual:
    lsl.w #2,d0
    movea.l [0,a0,d0.w],a0
    jmp [a0]
.endproc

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

;; The BIOS call `Drvmap`: which drives there are.
;; Out: d0 = <_drvbits>
.proc GetDrives
    move.l [_drvbits].w,d0
    rts
.endproc

;; The BIOS call `Kbshift`: the shift keys that are down, which it can also set.
;; Out: d0 = the keys that were down
.proc GetShiftKeys
    .enum Frame
        MODE = 4
    .endenum
    moveq #0,d0
    move.b [ShiftKeys].w,d0
    move.w [Frame::MODE,a7],d1
    bmi Done
    move.b d1,[ShiftKeys].w
    Done:
    rts
.endproc

;; The BIOS call `Getmpb`: describes the memory for programs to GEMDOS, as one free block.
.proc GetMemory
    .enum Frame
        PARAMETERS = 4
    .endenum
    movea.l [Frame::PARAMETERS,a7],a0
    lea [themd].w,a1
    move.l a1,[a0]
    clr.l [MemoryPool::USED,a0]
    clr.l [8,a0]
    clr.l [a1]
    move.l [_membot].w,[4,a1]
    move.l [_memtop].w,d0
    sub.l [_membot].w,d0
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
    moveq #0,d0
    move.w [_timr_ms].w,d0
    rts
.endproc

;; The XBIOS call `Physbase`.
;; Out: d0 = the address of the screen that is shown
.proc GetShownScreen
    moveq #0,d0
    move.b [ScreenHigh].w,d0
    lsl.w #8,d0
    move.b [ScreenMiddle].w,d0
    lsl.l #8,d0
    .if TOS_VERSION >= $206
    tst.b [IsPlainSt]
    bne Done
    .endif
    move.b [ScreenLow].w,d0
    Done:
    rts
.endproc

;; The XBIOS call `Logbase`.
;; Out: d0 = the address of the screen that is drawn on
.proc GetScreen
    move.l [_v_bas_ad].w,d0
    rts
.endproc

;; The XBIOS call `Getrez`.
;; Out: d0 = the resolution, as <Resolution>'s
.proc GetResolution
    moveq #0,d0
    move.b [Resolution].w,d0
    and.b #RESOLUTION_BITS,d0
    rts
.endproc

;; The XBIOS call `Setscreen`: changes the screen that is drawn on, the screen that is shown, and the resolution, each
;; unless it is negative. A change of the resolution clears the screen.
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
    move.l [Frame::DRAWN,a7],[_v_bas_ad].w
    DrawnDone:
    tst.l [Frame::SHOWN,a7]
    bmi ShownDone
    move.b [Frame::SHOWN_HIGH,a7],[ScreenHigh].w
    move.b [Frame::SHOWN_MIDDLE,a7],[ScreenMiddle].w
    move.b [Frame::SHOWN_LOW,a7],[ScreenLow].w
    ShownDone:
    tst.w [Frame::RESOLUTION,a7]
    bmi Done

    ; The Shifter's resolution is changed at the start of a frame. The vertical blanking's work is then held off while
    ; the screen's text is set up.
    .if TOS_VERSION >= $206
    bsr.w WaitForBlank2
    .else
    bsr.w WaitForLine2
    .endif
    move.b [Frame::RESOLUTION_LOW,a7],[sshiftmd].w
    move.b [sshiftmd].w,[Resolution].w
    clr.w [vblsem].w
    jsr [StartScreenText]
    move.w #1,[vblsem].w
    Done:
    rts
.endproc

;; The XBIOS call `Setpalette`: has the next vertical blanking set all 16 colors.
.proc SetPalette
    .enum Frame
        COLORS = 4
    .endenum
    move.l [Frame::COLORS,a7],[colorptr].w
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
    lea [Palette].w,a0
    move.w [0,a0,d1.w],d0
    .if TOS_VERSION >= $206
    tst.b [IsPlainSt]
    beq IsSte
    and.w #COLOR_BITS,d0
    bra HasColor
    .endif
    IsSte:
    and.w #STE_COLOR_BITS,d0
    HasColor:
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
    cmpa.l [phystop].w,a0
    bge Done
    clr.l [a0]
    bra.w Restart
    Done:
    rts
.endproc

;; Where every exception without a routine leads: keeps the processor's state where a debugger can find it, draws as
;; many bombs as the exception's number, and ends the program.
.proc ReportCrash
    ; The return address of this call has the exception's number in its high byte, as the vector had.
    jsr [SaveCrash]
.endproc

.proc SaveCrash
    move.l [a7]+,[$3C4].w
    movem.l d0-d7/a0-a7,[$384].w

    ; The user's stack pointer, and the top of the supervisor's stack.
    move usp,a0
    move.l a0,[$3C8].w
    moveq #CRASH_WORDS - 1,d0
    lea [$3CC].w,a0
    movea.l a7,a1
    NextWord:
    move.w [a1]+,[a0]+
    dbf d0,NextWord
    move.l #CRASH_VALID,[$380].w

    ; The bombs.
    moveq #0,d1
    move.b [$3C4].w,d1
    subq.w #1,d1
    bsr DrawBombs

    ; Ends the program: `Pterm` with an error.
    move.l #CallSavesEnd,[$4A2].w
    move.w #ERROR_GENERAL & $FFFF,-[a7]
    move.w #GEMDOS_PTERM,-[a7]
    trap #1
    bra.w Restart
.endproc

;; Draws a row of bombs in the middle of the screen that is shown.
;; In: d1 = their number, less 1
.proc DrawBombs
    .if TOS_VERSION >= $206
    move.b [sshiftmd].w,d7
    .else
    move.b [Resolution].w,d7
    .endif
    and.w #BOMB_RESOLUTION_BITS,d7
    add.w d7,d7

    ; The screen's address, and the middle line.
    moveq #0,d0
    move.b [ScreenHigh].w,d0
    lsl.w #8,d0
    move.b [ScreenMiddle].w,d0
    lsl.l #8,d0
    .if TOS_VERSION >= $206
    tst.b [IsPlainSt]
    bne HasScreen
    .endif
    move.b [ScreenLow].w,d0
    HasScreen:
    movea.l d0,a0
    cmp.w #3 * 2,d7
    blt IsUsual
    adda.l #TT_BOMB_PLACE,a0
    bra HasPlace
    IsUsual:
    adda.w #100 * 160,a0

    ; Each line of the bomb, in all the planes.
    HasPlace:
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

    ; Leaves them there for a while.
    moveq #BOMB_PICTURES - 1,d7
    NextPicture:
    bsr.w WaitForBlank
    dbf d7,NextPicture
    rts
.endproc

;; The planes, less 1, by the resolution. Those from 4 on are a TT's; 0 stands for none.
BombPlanes:
    .dbyt 4 - 1, 2 - 1, 1 - 1, 0, 4 - 1, 0, 1 - 1, 8 - 1

;; The bytes of a line of the screen, by the resolution.
BombLineBytes:
    .dbyt 160, 160, 80, 0, 320, 0, 160, 320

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
;; file, whose code is <RunAutoPrograms>, as GEMDOS runs programs only for a program. In TOS 2.06 nothing is run while
;; the Control key is held down.
.proc RunAutoFolder
    .if TOS_VERSION >= $206
    move.l #BIOS_SHIFT_KEYS << 16 | $FFFF,-[a7]
    trap #13
    addq.l #4,a7
    btst #CONTROL_BIT,d0
    bne Leave

    ; Only from a drive that is there. A fault: without it, the return is to an address that isn't set yet.
    move.l [_drvbits].w,d0
    move.w [_bootdev],d1
    btst d1,d0
    beq Done
    .endif

    ; GEMDOS's `Pexec` doesn't keep the stack, so the return address goes elsewhere.
    lea [AutoProgramsName,pc],a0
    lea [AutoProgramNames,pc],a1
    move.l [a7]+,[AutoReturn]
    move.l a0,[AutoPattern].w
    move.l a1,[AutoName].w
    .if TOS_VERSION < $206

    ; Only from a drive that is there.
    move.l [_drvbits].w,d0
    move.w [_bootdev],d1
    btst d1,d0
    beq Done
    .endif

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
    Leave:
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
    movea.l [Frame::BASE_PAGE,a7],a6
    lea [BASE_PAGE_BYTES,a6],a7
    move.l #BASE_PAGE_BYTES,-[a7]
    move.l a6,-[a7]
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
    move.l [_v_bas_ad].w,[ScreenJob].w
    clr.w [ScreenJob + PrintJob::OFFSET].w

    ; The size, by the resolution.
    clr.w d0
    move.b [sshiftmd].w,d0
    move.w d0,[ScreenJob + PrintJob::RESOLUTION].w
    add.w d0,d0
    lea [PictureSizes,pc],a0
    move.w [0,a0,d0.w],[ScreenJob + PrintJob::COLUMNS].w
    move.w [6,a0,d0.w],[ScreenJob + PrintJob::LINES].w
    clr.w [ScreenJob + PrintJob::LEFT].w
    clr.w [ScreenJob + PrintJob::RIGHT].w
    move.l #Palette,[ScreenJob + PrintJob::COLORS].w
    clr.w [ScreenJob + PrintJob::MASKS].w

    ; The quality, the port and the printer, from the printer's settings.
    move.w [PrinterSettings].w,d1
    lsr.w #3,d1
    and.w #1,d1
    move.w d1,[ScreenJob + PrintJob::QUALITY].w
    move.w [PrinterSettings].w,d1
    move.w d1,d0
    lsr.w #4,d0
    and.w #1,d0
    move.w d0,[ScreenJob + PrintJob::PORT].w
    and.w #PRINTER_KIND_BITS,d1
    move.b [PrinterKinds,pc,d1.w],d0
    move.w d0,[ScreenJob + PrintJob::PRINTER]
    pea [ScreenJob].w
    move.w #1,[_prt_cnt].w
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
    .dbyt %0000110111111110
    .dbyt %0001111111111111
    .dbyt %0001111111101111
    .dbyt %0000111111101110
    .dbyt %0000111111011110
    .dbyt %0000011111111100
    .dbyt %0000001111111000
    .dbyt %0000000011100000

;; Waits until the picture's last line has gone by, or in TOS 2.05 until a picture starts, so that its timing can change
;; without harm.
;; In: a6 = the return address
.proc WaitForLine
    .if TOS_VERSION >= $206
    ; A0: the timer's data. A1: its control register.
    ; Timer B counts the lines that the Shifter shows, down from 240. After 239 of them it is in a picture. Its
    ; interrupt is turned off.
    lea [TimerBData].w,a0
    lea [TimerBControl].w,a1
    bclr #0,[MfpEnableA].w
    moveq #1,d4
    clr.b [a1]
    move.b #LINES_TO_COUNT,[a0]
    move.b #TIMER_EVENTS,[a1]
    WaitForEnd:
    cmp.b [a0],d4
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
    .else
    ; Timer B counts the lines that the Shifter shows, down from 0, which stands for 256. The first line changes it, so
    ; this waits for a picture's start instead.
    move.b #0,[TimerBControl].w
    clr.b [TimerBData].w
    move.b #TIMER_EVENTS,[TimerBControl].w
    Wait:
    tst.b [TimerBData].w
    beq Wait
    .endif
    jmp [a6]
.endproc

.if TOS_VERSION >= $206
;; Waits for the next vertical blanking, as <WaitForBlank> does.
.proc WaitForBlank2
    bra.w WaitForBlank
.endproc
.else
;; Waits for the first line of a picture, as <WaitForLine> does, with timer B's interrupt turned off.
.proc WaitForLine2
    bclr #0,[MfpEnableA].w
    move.b #0,[TimerBControl].w
    clr.b [TimerBData].w
    move.b #TIMER_EVENTS,[TimerBControl].w
    Wait:
    tst.b [TimerBData].w
    beq Wait
    rts
.endproc
.endif

;; Looks through the memory for programs that stay after a reset, at each 512 bytes from <phystop> down to
;; <ResidentsEnd>, and runs them: each has <RESIDENT_VALID> and its own address first, and words that add up to
;; <RESIDENT_CHECKSUM>.
.proc RunResidentPrograms
    movea.l [phystop],a0
    NextPlace:
    suba.w #$200,a0
    cmpa.w #ResidentsEnd,a0
    bls Done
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

;; The XBIOS call `Gettime`: reads the clock chip, or the keyboard's clock on a machine without one.
;; Out: d0 = the date and the time, as GEMDOS keeps them
.proc GetTime
    lea [ReadClock],a3
    lea [GetKeyboardTime],a4
    bra SetTime::Choose
.endproc

;; The XBIOS call `Settime`: sets GEMDOS's date and time, and the clock chip, or the keyboard's clock on a machine
;; without one.
.proc SetTime
    .enum Frame
        DATE = 4
        TIME = 6
    .endenum
    move.w [Frame::DATE,a7],[CurrentDate]
    move.w [Frame::TIME,a7],[CurrentTime]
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
;; a branch that is meant for a jump before it, and has the date also in the place of the country's configuration. A
;; fault: the jump is the one with a short address, so the branch goes to the address behind the jump's first word, and
;; that jump wouldn't take the long address either.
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
    jmp [0].w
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
    jsr [GetBlitterUse]
    move.w d0,d3
    move.w [Frame::MODE,a7],d0
    bmi Done
    and.w d5,d0
    or.w d4,d0
    jsr [SetBlitterUse]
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

;; Waits for as long as timer A counts.
;; In: d0 = the timer's count, 0 for 256, and in the high byte what divides its clock (<MfpRegister::TIMER_A>)
;; Keeps: d1-d7, a0-a6
.proc WaitForTimerA
    bsr StartTimerA
    Wait:
    btst #TIMER_A_BIT,[Mfp + MfpRegister::PENDING_A].w
    beq Wait
    clr.b [Mfp + MfpRegister::TIMER_A].w
    rts
.endproc

;; Starts timer A, whose end only shows in <MfpRegister::PENDING_A>, as its interrupt doesn't reach the processor.
;; In: d0 = as for <WaitForTimerA>
;; Keeps: d1-d7, a0-a6
.proc StartTimerA
    move sr,-[a7]
    ori #INTERRUPT_BITS,sr
    clr.b [Mfp + MfpRegister::TIMER_A].w
    bclr #TIMER_A_BIT,[MfpEnableA].w
    move.b #~(1 << TIMER_A_BIT),[Mfp + MfpRegister::PENDING_A].w
    bclr #TIMER_A_BIT,[MfpMaskA].w
    bset #TIMER_A_BIT,[MfpEnableA].w
    move [a7]+,sr
    move.b d0,[Mfp + MfpRegister::COUNT_A].w
    ror.w #8,d0
    move.b d0,[Mfp + MfpRegister::TIMER_A].w
    rol.w #8,d0
    rts
.endproc

.if TOS_VERSION >= $206
;; Clears memory, 256 bytes at a time but for the ends.
;; Uses: d0-d2, a0-a2
.proc ClearMemory
    .enum Frame
        START = 4
        END = 8
    .endenum
    movea.l [Frame::START,a7],a0
    movea.l [Frame::END,a7],a1
    movem.l d3-d7/a3,-[a7]
    moveq #0,d1
    moveq #0,d2
    moveq #0,d3
    moveq #0,d4
    moveq #0,d5
    moveq #0,d6
    moveq #0,d7
    movea.w d7,a3
    move.l a0,d0
    btst #0,d0
    beq IsEven
    move.b d1,[a0]+
    IsEven:
    move.l a1,d0
    sub.l a0,d0
    and.l #$FFFFFF00,d0
    beq NextByte
    lea [0,a0,d0.l],a0
    movea.l a0,a2
    lsr.l #8,d0
    NextBlock:
    movem.l d1-d7/a3,-[a2]
    movem.l d1-d7/a3,-[a2]
    movem.l d1-d7/a3,-[a2]
    movem.l d1-d7/a3,-[a2]
    movem.l d1-d7/a3,-[a2]
    movem.l d1-d7/a3,-[a2]
    movem.l d1-d7/a3,-[a2]
    movem.l d1-d7/a3,-[a2]
    subq.l #1,d0
    bne NextBlock
    NextByte:
    cmpa.l a0,a1
    beq Done
    move.b d1,[a0]+
    bra NextByte
    Done:
    movem.l [a7]+,d3-d7/a3
    rts
.endproc
.endif
