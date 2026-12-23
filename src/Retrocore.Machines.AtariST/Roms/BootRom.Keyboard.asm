; retrocore: style=strict
;; THE FIRST ATARI ST'S BOOT ROM: THE KEYBOARD
;;
;; The serial line to the keyboard, whose reports come with an interrupt for each byte. The names of the reports are
;; those of Atari's *Intelligent Keyboard (ikbd) Protocol* (IKBD85). BootRom.asm describes the program as a whole.

;; Sends a byte to the keyboard, when there is room for it.
;; In: D1 = the byte
;; Keeps: D7
.proc SendByte
    move.l d7,-[a7]
    Wait:
    move.b [KeyboardControl],d7
    btst #SEND_READY_BIT,d7
    beq Wait
    move.b d1,[KeyboardData]
    move.l [a7]+,d7
    rts
.endproc

;; Sends bytes to the keyboard.
;; In: A2 = the bytes' address; D2 = their number, less one
.proc SendCommands
    move.b [a2]+,d1
    bsr SendByte
    dbf d2,SendCommands
    rts
.endproc

;; Sets up the 68901 and the serial chips, and sends the keyboard two lots of commands. They are meant to be those of
;; <KeyboardCommands>, but the program takes the bytes there for the commands' address. So the first lot comes from
;; $01080B, in the memory of the title picture's screen, which is still all zeros, and the second from $0B0101, past the
;; end of a 520ST's memory. That does no harm: the keyboard is left as its own start has set it, and reports the mouse's
;; movement and its buttons as the program needs.
.proc StartKeyboard
    movem.l d0-d3/a0-a3,-[a7]
    lea [MfpInputs],a0

    ; No interrupts, and no edges or outputs.
    clr.b [MfpRegister::MASK_A,a0]
    clr.b [MfpRegister::MASK_B,a0]
    clr.b [MfpRegister::ENABLE_A,a0]
    clr.b [MfpRegister::ENABLE_B,a0]
    clr.b [MfpRegister::PENDING_A,a0]
    clr.b [MfpRegister::PENDING_B,a0]
    clr.b [MfpRegister::IN_SERVICE_A,a0]
    clr.b [MfpRegister::IN_SERVICE_B,a0]
    clr.b [MfpRegister::EDGES,a0]
    clr.b [MfpRegister::DIRECTIONS,a0]
    clr.b [MfpRegister::INPUTS,a0]
    move.b #MFP_VECTORS | SOFTWARE_END,[MfpRegister::VECTORS,a0]

    ; The MIDI port's chip.
    move.b #SERIAL_RESET,[MidiControl]
    move.b #MIDI_LINE,[MidiControl]

    ; No report is coming, and none has a routine.
    clr.w [ReportKind]
    move.l #NoReportRoutine,d0
    move.l d0,[StatusRoutine]
    move.l d0,[MouseRoutine]
    move.l d0,[TimeRoutine]
    move.l d0,[JoystickRoutine]
    move.l d0,[UnusedRoutines]
    move.l d0,[UnusedRoutines + 4]

    ; The keyboard's chip, and the first commands.
    move.b #SERIAL_RESET,[KeyboardControl]
    move.b #KEYBOARD_LINE,[KeyboardControl]
    movea.l [KeyboardCommands],a2
    moveq #3 - 1,d2
    bsr.w SendCommands

    ; The interrupt for the serial chips.
    lea [MfpInputs],a0
    bclr #SERIAL_BIT,[MfpRegister::MASK_B,a0]
    bclr #SERIAL_BIT,[MfpRegister::ENABLE_B,a0]
    bclr #SERIAL_BIT,[MfpRegister::PENDING_B,a0]
    bclr #SERIAL_BIT,[MfpRegister::IN_SERVICE_B,a0]
    move.l #SerialInterrupt,[SerialVector]
    bset #SERIAL_BIT,[MfpRegister::ENABLE_B,a0]
    bset #SERIAL_BIT,[MfpRegister::MASK_B,a0]

    ; The mouse has a routine, and the rest of the commands.
    move.l #HandleMouse,[MouseRoutine]
    movea.l [KeyboardCommands + 2],a2
    moveq #7 - 1,d2
    bsr.w SendCommands
    movem.l [a7]+,d0-d3/a0-a3
    ; Falls into NoReportRoutine.
.endproc

;; What the routines for the reports lead to that the program doesn't use.
.proc NoReportRoutine
    rts
.endproc

;; Commands for the keyboard, which it never gets (<StartKeyboard>): a reset ($80, $01), relative mouse reports ($08), a
;; threshold of one step on both axes ($0B, $01, $01), a 0, and the mouse's buttons reported as the mouse's, not as keys
;; ($07, $00). The last byte is not used.
KeyboardCommands:
    .byte $80, $01
    .byte $08, $0B
    .byte $01, $01
    .byte 0, $07
    .byte 0, 0

;; The interrupt for a byte from the keyboard.
.proc SerialInterrupt
    ori #SERIAL_LEVEL,sr
    movem.l d0-d7/a0-a6,-[a7]
    move.b [KeyboardControl],d7
    btst #INTERRUPTS_BIT,d7
    beq Done
    btst #RECEIVED_BIT,d7
    beq NoByte
    bsr ReadKeyboard

    ; After an error, the chip is read once more, which clears it. A byte that came with it has been taken all the same.
    NoByte:
    andi.b #SERIAL_ERRORS,d7
    tst.b d7
    beq Done
    move.b [KeyboardData],d0
    Done:
    bclr #SERIAL_BIT,[MfpInServiceB]
    movem.l [a7]+,d0-d7/a0-a6
    rte
.endproc

;; Takes a byte from the keyboard: a key, or a byte of a report. Once a report is whole, its routine is called.
.proc ReadKeyboard
    move.b [KeyboardData],d0
    tst.b [ReportKind]
    bne.w InReport

    ; The first byte says which report it is, and so how many bytes follow.
    cmpi.b #STATUS_REPORT,d0
    bne NotStatus
    move.b #1,[ReportKind]
    move.b #AbsoluteMouseReport - StatusReport,[ReportLeft]
    rts
    NotStatus:
    cmpi.b #ABSOLUTE_MOUSE_REPORT,d0
    bne NotAbsolute
    move.b #2,[ReportKind]
    move.b #MouseReport - AbsoluteMouseReport,[ReportLeft]
    rts
    NotAbsolute:
    cmpi.b #MOUSE_REPORT,d0
    blt NotMouse
    cmpi.b #LAST_MOUSE_REPORT,d0
    bgt NotMouse
    move.b #3,[ReportKind]
    move.b #TimeReport - MouseReport - 1,[ReportLeft]
    move.b d0,[MouseReport]
    rts
    NotMouse:
    cmpi.b #TIME_REPORT,d0
    bne NotTime
    move.b #4,[ReportKind]
    move.b #JoystickReport - TimeReport,[ReportLeft]
    rts
    NotTime:
    cmpi.b #JOYSTICKS_REPORT,d0
    bne NotJoysticks
    move.b #5,[ReportKind]
    move.b #JoystickReportEnd - JoystickReport,[ReportLeft]
    rts
    NotJoysticks:
    cmpi.b #JOYSTICK_REPORT,d0
    bne NotJoystick0
    move.b #SINGLE_JOYSTICK,[ReportKind]
    move.b #1,[ReportLeft]
    rts
    NotJoystick0:
    cmpi.b #JOYSTICK_REPORT + 1,d0
    bne.w TakeKey
    move.b #SINGLE_JOYSTICK + 1,[ReportKind]
    move.b #1,[ReportLeft]
    rts

    ; A byte of a report.
    InReport:
    cmpi.b #SINGLE_JOYSTICK,[ReportKind]
    bcc.w TakeJoystick
    movea.l #ReportKinds,a3
    moveq #0,d3
    move.b [ReportKind],d3
    ; The place in <ReportKinds>: 12 times the kind less one.
    subq.b #1,d3
    asl.w #1,d3
    add.b [ReportKind],d3
    subq.b #1,d3
    asl.w #2,d3
    movea.l [ReportBytes::START,a3,d3.w],a0
    move.l [ReportBytes::END,a3,d3.w],d1
    movea.l [ReportBytes::ROUTINE,a3,d3.w],a2
    movea.l [a2],a2
    moveq #0,d3
    move.b [ReportLeft],d3

    ; The byte's place is as far from the end as there are bytes left.
    sub.l d3,d1
    movea.l d1,a1
    move.b d0,[a1]
    subq.b #1,[ReportLeft]
    tst.b [ReportLeft]
    bne Done
    CallRoutine:
    jsr [a2]
    clr.b [ReportKind]
    Done:
    rts
.endproc

;; An entry of <ReportKinds>.
;; Parameters:
;;   start = the address of the report, from its first byte on
;;   end = the address after its last byte
;;   routine = the address of the long with its routine's address
.macro ReportKindEntry start, end, routine
    Long start
    Long end
    Long routine
.endmacro

;; The reports of several bytes, by <ReportKind> from 1 on: the state, the mouse's place, its movement, the time and
;; both joysticks.
ReportKinds:
    ReportKindEntry StatusReport, AbsoluteMouseReport, StatusRoutine
    ReportKindEntry AbsoluteMouseReport, MouseReport, MouseRoutine
    ReportKindEntry MouseReport, TimeReport, MouseRoutine
    ReportKindEntry TimeReport, JoystickReport, TimeRoutine
    ReportKindEntry JoystickReport, JoystickReportEnd, JoystickRoutine

;; Takes the byte of a report of one joystick.
;; In: D0 = the byte
.proc TakeJoystick
    move.l #Joystick0Report,d1
    add.b [ReportKind],d1
    subq.b #SINGLE_JOYSTICK,d1
    movea.l d1,a3
    move.b d0,[a3]
    movea.l [JoystickRoutine],a2
    movea.l #JoystickReport,a0
    bra ReadKeyboard::CallRoutine
.endproc

;; Takes a key. Only Return matters, and only until the next key or its own release.
;; In: D0 = the key's code
.proc TakeKey
    cmpi.b #RETURN_KEY,d0
    seq [ReturnPressed]
    rts
.endproc

;; The colors' bits for the planes, by their numbers: each is its own number here.
ColorBits:
    .dbyt 0, $0001, $0002, $0003, $0004, $0005, $0006, $0007
    .dbyt $0008, $0009, $000A, $000B, $000C, $000D, $000E, $000F
