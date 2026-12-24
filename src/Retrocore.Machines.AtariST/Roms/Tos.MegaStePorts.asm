; retrocore: style=strict
;; TOS 2.05 AND 2.06: THE PORTS
;;
;; The devices behind `Bconin`, `Bconout` and their like: the printer, the MIDI port, the keyboard and the serial port,
;; with the MFP's interrupts and timers. What comes in goes through queues (<SerialBuffer>). Tos.asm describes the
;; system as a whole.

;; <TimeRoutine>'s routine: takes the keyboard's report of its clock, and makes GEMDOS's date and time of it. The year
;; is counted from 80, so that 00 becomes 2028.
.proc TakeTime
    ; Year, month, day, hour, minute and second, each two digits.
    lea [TimeReport].w,a0
    bsr.w TakeDigits
    subi.b #80,d0
    move.b d0,d2
    asl.l #4,d2
    bsr.w TakeDigits
    add.b d0,d2
    asl.l #5,d2
    bsr.w TakeDigits
    add.b d0,d2
    asl.l #5,d2
    bsr.w TakeDigits
    add.b d0,d2
    asl.l #6,d2
    bsr.w TakeDigits
    add.b d0,d2
    asl.l #5,d2
    bsr.w TakeDigits
    lsr.b #1,d0
    add.b d0,d2
    move.l d2,[KeyboardTime].w
    move.b #0,[TimeAwaited].w
    rts
.endproc

;; Asks the keyboard for its clock, and waits for the answer for a second.
;; Out: d0 = the date and the time, or 0 when there was no answer
.proc GetKeyboardTime
    move.b #-1 & $FFFF,[TimeAwaited].w
    move.b #COMMAND_GET_TIME,d1
    bsr.w SendKeyboardByte
    movea.l [_hz_200].w,a0
    adda.w #TICKS_PER_SECOND,a0
    moveq #0,d0
    Wait:
    cmpa.l [_hz_200].w,a0
    bcs Done
    tst.b [TimeAwaited].w
    bne Wait
    move.l [KeyboardTime].w,d0
    Done:
    rts
.endproc

;; Sets the keyboard's clock. A fault: from 2000 to 2059 the year's first digit is over 9, and the keyboard keeps the
;; year that it had.
.proc SetKeyboardTime
    .enum Frame
        TIME = 4
    .endenum
    move.l [Frame::TIME,a7],[TimeToSet].w

    ; The digits, from the last to the first.
    lea [TimeDigits + 6],a0
    move.l [TimeToSet].w,d2
    move.b d2,d0
    andi.b #$1F,d0
    asl.b #1,d0
    bsr PutDigits
    lsr.l #5,d2
    move.b d2,d0
    andi.b #$3F,d0
    bsr PutDigits
    lsr.l #6,d2
    move.b d2,d0
    andi.b #$1F,d0
    bsr PutDigits
    lsr.l #5,d2
    move.b d2,d0
    andi.b #$1F,d0
    bsr PutDigits
    lsr.l #5,d2
    move.b d2,d0
    andi.b #$F,d0
    bsr PutDigits
    lsr.l #4,d2
    move.b d2,d0
    andi.b #$7F,d0
    bsr PutDigits
    addi.b #8 << 4,[a0]
    move.b #COMMAND_SET_TIME,d1
    bsr.w SendKeyboardByte
    moveq #6 - 1,d3
    lea [TimeDigits],a2
    bsr.w SendKeyboardBytes
    move.b #COMMAND_GET_TIME,d1
    bsr.w SendKeyboardByte
    rts
.endproc

;; Puts a number's two digits before the last ones.
;; In: d0 = the number, a0 = the address after its place
;; Out: a0 = the place
.proc PutDigits
    moveq #0,d1
    move.b d0,d1
    divs #$A,d1
    asl.w #4,d1
    move.w d1,d0
    swap d1
    add.w d1,d0
    move.b d0,-[a0]
    rts
.endproc

;; Makes a number of two digits.
;; In: a0 = their address
;; Out: d0 = the number, a0 = the next address
.proc TakeDigits
    move.b [a0]+,d0
    move.b d0,d1
    and.w #$F,d0
    and.w #$F0,d1
    asr.w #4,d1
    mulu #$A,d1
    add.w d1,d0
    rts
.endproc

;; Whether the MIDI port can take a byte. The BIOS's table has this routine as the keyboard's, and the keyboard's as the
;; MIDI port's.
;; Out: d0 = -1 when it can, or 0
.proc MidiOutputStatus
    moveq #-1,d0
    move.b [MidiControl].w,d2
    btst #SEND_READY_BIT,d2
    bne Done
    moveq #0,d0
    Done:
    rts
.endproc

;; `Bconout` for the MIDI port.
.proc MidiOutput
    .enum Frame
        CHARACTER = 6
    .endenum
    move.w [Frame::CHARACTER,a7],d1
    ; Falls into SendMidiByte.
.endproc

;; Sends a byte to the MIDI port, once it can take one.
;; In: d1 = the byte
.proc SendMidiByte
    lea [MidiControl].w,a1
    Wait:
    move.b [a1],d2
    btst #SEND_READY_BIT,d2
    beq Wait
    move.b d1,[SerialChip::DATA,a1]
    rts
.endproc

;; The XBIOS call `Midiws`: sends bytes to the MIDI port.
.proc WriteMidi
    .enum Frame
        LAST = 4
        BYTES = 6
    .endenum
    ; D3: how many bytes are left, less 1. A2: the next byte.
    moveq #0,d3
    move.w [Frame::LAST,a7],d3
    movea.l [Frame::BYTES,a7],a2
    NextByte:
    move.b [a2]+,d1
    bsr SendMidiByte
    dbf d3,NextByte
    rts
.endproc

;; `Bconstat` for the MIDI port.
;; Out: d0 = -1 when a byte is there, or 0
.proc MidiStatus
    lea [Midi].w,a0
    lea [MidiControl].w,a1
    moveq #-1,d0
    lea [SerialBuffer::HEAD,a0],a2
    lea [SerialBuffer::TAIL,a0],a3
    cmpm.w [a3]+,[a2]+
    bne Done
    moveq #0,d0
    Done:
    rts
.endproc

;; `Bconin` for the MIDI port: waits for a byte.
;; Out: d0 = the byte in the low eight bits, with all others clear, or in TOS 2.05 set
.proc MidiInput
    bsr MidiStatus
    tst.w d0
    beq MidiInput
    move sr,-[a7]
    ori #INTERRUPT_BITS,sr
    move.w [SerialBuffer::HEAD,a0],d1
    cmp.w [SerialBuffer::TAIL,a0],d1
    beq Done
    addq.w #1,d1
    cmp.w [SerialBuffer::SIZE_BYTES,a0],d1
    bcs HasPlace
    moveq #0,d1
    HasPlace:
    movea.l [a0],a1
    and.l #$FFFF,d1
    .if TOS_VERSION >= $206
    moveq #0,d0
    .endif
    move.b [0,a1,d1.l],d0
    move.w d1,[SerialBuffer::HEAD,a0]
    Done:
    move [a7]+,sr
    rts
.endproc

;; `Bconout` for the printer: sends a byte, and waits up to 30 s for the printer to take it. A printer that didn't
;; answer isn't asked again until five seconds have passed without a try. The bytes for a printer on the serial port are
;; meant to go there, but the bit is looked for in the high byte of <PrinterSettings>, where `Setprt`'s bit 12 is, and
;; not its bit 4.
;; Out: d0 = -1, or 0 when the printer didn't answer; nothing certain when the byte went to the serial port
.proc PrinterOutput
    .enum Frame
        CHARACTER = 6
    .endenum
    btst #PRINTER_IS_SERIAL_BIT,[PrinterSettings].w
    bne.w SerialOutput
    move.l [_hz_200].w,d2
    sub.l [PrinterFailed].w,d2
    cmpi.l #5 * TICKS_PER_SECOND,d2
    bcs Fails
    move.l [_hz_200].w,d2
    Wait:
    bsr.w PrinterStatus
    tst.w d0
    bne IsReady
    move.l [_hz_200].w,d3
    sub.l d2,d3
    cmpi.l #30 * TICKS_PER_SECOND,d3
    blt Wait
    Fails:
    moveq #0,d0
    move.l [_hz_200].w,[PrinterFailed].w
    rts

    ; Port B becomes an output, and the byte goes there.
    IsReady:
    move sr,d3
    ori #INTERRUPT_BITS,sr
    moveq #MIXER,d1
    bsr.w AccessSoundChip
    ori.b #PORT_B_IS_OUTPUT,d0
    move.b #SOUND_WRITES | MIXER,d1
    bsr.w AccessSoundChip
    move d3,sr
    move.w [Frame::CHARACTER,a7],d0
    move.b #SOUND_WRITES | PORT_B,d1
    bsr.w AccessSoundChip

    ; The strobe tells the printer: it goes low and high again.
    move sr,-[a7]
    ori #INTERRUPT_BITS,sr
    bsr LowerStrobe
    bsr LowerStrobe
    bsr RaiseStrobe
    move [a7]+,sr
    moveq #-1,d0
    rts
.endproc

;; Takes the printer's strobe line high, which is its rest.
.proc RaiseStrobe
    moveq #STROBE,d2
    bra.w SetPortA
.endproc

;; Takes the printer's strobe line low.
.proc LowerStrobe
    move.b #~STROBE,d2
    bra.w ClearPortA
.endproc

;; `Bconin` for the printer: reads a byte from its port, for something that can send there.
;; Out: d0 = the byte
.proc PrinterInput
    moveq #MIXER,d1
    bsr.w AccessSoundChip
    andi.b #~PORT_B_IS_OUTPUT & $FF,d0
    move.b #SOUND_WRITES | MIXER,d1
    bsr.w AccessSoundChip
    bsr RaiseStrobe
    Wait:
    bsr PrinterStatus
    tst.w d0
    bne Wait
    bsr LowerStrobe
    moveq #PORT_B,d1
    bra.w AccessSoundChip
.endproc

;; `Bcostat` for the printer: whether it isn't busy.
;; Out: d0 = -1 when it can take a byte, or 0
.proc PrinterStatus
    lea [Mfp].w,a0
    moveq #-1,d0
    btst #PRINTER_BUSY_BIT,[a0]
    beq Done
    moveq #0,d0
    Done:
    rts
.endproc

;; `Bconstat` for the serial port.
;; Out: d0 = -1 when a byte is there, or 0
.proc SerialStatus
    lea [Serial].w,a0
    moveq #-1,d0
    lea [SerialBuffer::HEAD,a0],a1
    lea [SerialBuffer::TAIL,a0],a0
    cmpm.w [a0]+,[a1]+
    bne Done
    moveq #0,d0
    Done:
    rts
.endproc

;; `Bconin` for the serial port: waits for a byte. When the other side was asked to wait and the queue has become short
;; enough, it is told to go on.
;; Out: d0 = the byte
.proc SerialInput
    lea [Serial].w,a0
    lea [Mfp].w,a2
    bsr.w TakeByte
    move.w d0,-[a7]
    tst.b [SerialPort::FLOW_CONTROL,a0]
    beq Done
    move.w [SerialPort::INPUT + SerialBuffer::TAIL,a0],d0
    sub.w [SerialPort::INPUT + SerialBuffer::HEAD,a0],d0
    bpl HasLength
    add.w [SerialPort::INPUT + SerialBuffer::SIZE_BYTES,a0],d0
    HasLength:
    cmp.w [SerialPort::INPUT + SerialBuffer::LOW_MARK,a0],d0
    bgt Done
    tst.b [SerialPort::HELD_SENDER,a0]
    beq Done
    bsr ReleaseMfpSender
    Done:
    move.w [a7]+,d0
    rts
.endproc

;; Tells the other side of the MFP's serial port that it can go on.
;; In: a0 = <Serial>'s address, a2 = <Mfp>'s address
.proc ReleaseMfpSender
    clr.b [SerialPort::HELD_SENDER,a0]
    btst #FLOW_XON_BIT,[SerialPort::FLOW_CONTROL,a0]
    bne SendXon
    bra.w RaiseRequest
    SendXon:
    move.b #XON,[SerialPort::URGENT,a0]
    bra StartMfpSender
.endproc

;; `Bcostat` for the serial port.
;; Out: d0 = -1 when the queue has room, or 0
.proc SerialOutputStatus
    lea [Serial + SerialPort::OUTPUT].w,a0
    move.w [SerialBuffer::TAIL,a0],d1
    bsr.w NextPlace
    moveq #-1,d0
    cmp.w [SerialBuffer::HEAD,a0],d1
    bne Done
    moveq #0,d0
    Done:
    rts
.endproc

;; `Bconout` for the serial port: puts a byte in the queue, waiting for room, and starts the sender if it is idle.
.proc SerialOutput
    .enum Frame
        CHARACTER = 6
    .endenum
    move.w [Frame::CHARACTER,a7],d0
    lea [Serial + SerialPort::OUTPUT].w,a0
    bsr.w PutByte
    lea [Serial].w,a0
    lea [Mfp].w,a2
    ; Falls into StartMfpSender.
.endproc

;; Has <SendNext> give the serial sender a byte, if it has none.
;; In: a0 = <Serial>'s address, a2 = <Mfp>'s address
.proc StartMfpSender
    tst.b [MfpRegister::SENDER,a2]
    bpl Done
    move sr,-[a7]
    ori #INTERRUPT_BITS,sr
    bsr.w SendNext
    move [a7]+,sr
    Done:
    rts
.endproc

;; Whether the keyboard can take a byte.
;; Out: d0 = -1 when it can, or 0
.proc KeyboardOutputStatus
    moveq #-1,d0
    move.b [KeyboardControl].w,d2
    btst #SEND_READY_BIT,d2
    bne Done
    moveq #0,d0
    Done:
    rts
.endproc

;; `Bconout` for the keyboard: sends a byte to its processor.
.proc KeyboardOutput
    .enum Frame
        CHARACTER = 6
    .endenum
    move.w [Frame::CHARACTER,a7],d1
    ; Falls into SendKeyboardByte.
.endproc

;; Sends a byte to the keyboard's processor, once the line can take one, and after a pause that gives the processor
;; time.
;; In: d1 = the byte
;; Uses: d0, d2, a0, a1
.proc SendKeyboardByte
    lea [KeyboardControl].w,a1
    Wait:
    move.b [a1],d2
    btst #SEND_READY_BIT,d2
    beq Wait

    ; Timer C counts down 192 steps in a tick.
    .if TOS_VERSION >= $206
    lea [Mfp + MfpRegister::COUNT_C].w,a0
    move.w #KEYBOARD_PAUSE_STEPS - 1,d0
    NextStep:
    move.b [a0],d2
    IsSame:
    cmp.b [a0],d2
    beq IsSame
    dbf d0,NextStep
    .else
    ; This waits until the count is under 190, and then until the timer has started its next round, when the count is
    ; higher than it was.
    lea [Mfp].w,a0
    WaitForStart:
    cmpi.b #KEYBOARD_PAUSE_START,[MfpRegister::COUNT_C,a0]
    bcc WaitForStart
    move.b [MfpRegister::COUNT_C,a0],d0
    IsSame:
    cmp.b [MfpRegister::COUNT_C,a0],d0
    bcc IsSame
    .endif
    move.b d1,[SerialChip::DATA,a1]
    rts
.endproc

;; The XBIOS call `Ikbdws`: sends bytes to the keyboard's processor.
.proc WriteKeyboard
    .enum Frame
        LAST = 4
        BYTES = 6
    .endenum
    ; D3: how many bytes are left, less 1. A2: the next byte.
    .if TOS_VERSION < $206
    moveq #0,d3
    .endif
    move.w [Frame::LAST,a7],d3
    movea.l [Frame::BYTES,a7],a2
    ; Falls into SendKeyboardBytes.
.endproc

;; Sends bytes to the keyboard's processor.
;; In: d3 = their number, less 1, a2 = their address
.proc SendKeyboardBytes
    move.b [a2]+,d1
    bsr SendKeyboardByte
    dbf d3,SendKeyboardBytes
    rts
.endproc

;; `Bconstat` for the console: whether a key waits.
;; Out: d0 = -1 when one does, or 0
.proc ConsoleInputStatus
    lea [KeyQueue].w,a0
    moveq #-1,d0
    lea [SerialBuffer::HEAD,a0],a2
    lea [SerialBuffer::TAIL,a0],a3
    cmpm.w [a3]+,[a2]+
    bne Done
    moveq #0,d0
    Done:
    rts
.endproc

;; `Bconin` for the console: waits for a key.
;; Out: d0 = the key: its character in the low byte, its number in the high word's low byte, and with bit 3 of <conterm>
;;   the shift keys in the high byte
.proc GetKey
    bsr ConsoleInputStatus
    tst.w d0
    beq GetKey
    move sr,-[a7]
    ori #INTERRUPT_BITS,sr
    move.w [SerialBuffer::HEAD,a0],d1
    cmp.w [SerialBuffer::TAIL,a0],d1
    beq Done
    addq.w #KEY_BYTES,d1
    cmp.w [SerialBuffer::SIZE_BYTES,a0],d1
    bcs HasPlace
    moveq #0,d1
    HasPlace:
    movea.l [a0],a1
    and.l #$FFFF,d1
    move.l [0,a1,d1.l],d0
    move.w d1,[SerialBuffer::HEAD,a0]
    Done:
    move [a7]+,sr
    rts
.endproc

;; `Bcostat` for the screen, which can always take a character.
;; Out: d0 = -1
.proc AlwaysReady
    moveq #-1,d0
    rts
.endproc

;; Starts the MFP with its timers, the serial port, the keyboard's and the MIDI port's lines, and all that belongs to
;; them.
.proc SetUpPorts
    ; Clears the MFP's registers.
    lea [Mfp].w,a0
    moveq #0,d0
    movep.l d0,[MfpRegister::INPUTS,a0]
    movep.l d0,[MfpRegister::ENABLE_B,a0]
    movep.l d0,[MfpRegister::IN_SERVICE_B,a0]
    move.b #MFP_VECTORS | SOFTWARE_END,[MfpRegister::VECTORS,a0]
    bset #CTS_BIT,[MfpRegister::EDGES,a0]

    ; Timer C, the system timer, at 200 Hz. <etv_timer>'s routine runs at every fourth tick.
    clr.b [PrivilegeVector].w ; the vector's highest byte, which holds the exception's number until then
    move.w #$1111,[TickBits].w
    move.w #MS_PER_CALL,[_timr_ms].w
    moveq #TIMER_C,d0
    moveq #TIMER_C_BY_64,d1
    move.w #192,d2
    bsr.w SetTimer
    lea [SystemTimer],a2
    moveq #TIMER_C_INTERRUPT,d0
    bsr.w SetInterrupt

    ; Timer D gives the serial port 9600 bits a second.
    moveq #TIMER_D,d0
    moveq #TIMER_BY_4,d1
    moveq #2,d2
    bsr.w SetTimer

    ; The serial port: 8 bits, a stop bit, and no parity, with the receiver and the sender on.
    .if TOS_VERSION >= $206
    move.b #SPEED_9600,[Serial + SerialPort::SPEED].w
    .else
    move.w #SPEED_9600,[Serial + SerialPort::SPEED].w
    .endif
    lea [Mfp].w,a0
    move.l #$880105,d0
    movep.l d0,[MfpRegister::SYNC_CHARACTER,a0]
    .if TOS_VERSION >= $206
    tst.b [IsPlainSt]
    bne IsSt
    .endif
    bsr.w SetUpController
    IsSt:

    ; The lines DTR and RTS say that the computer is there.
    bsr.w RaiseTerminalReady
    bsr.w RaiseRequest

    ; The queues, and no character by its number.
    lea [Serial].w,a0
    lea [SerialPortStart],a1
    .if TOS_VERSION >= $206
    moveq #SerialPort::SIZE - 1,d0
    .else
    moveq #SerialPort::SPEED - 1,d0
    .endif
    bsr.w CopyBytes
    lea [Midi].w,a0
    lea [MidiStart],a1
    moveq #SerialBuffer::SIZE - 1,d0
    bsr.w CopyBytes
    .if TOS_VERSION >= $206
    move.w #NO_NUMBER,[TypedNumber]
    .endif

    ; The keyboard's and the MIDI port's routines, and the MIDI port's line.
    move.l #NoErrorRoutine,d0
    move.l d0,[KeyboardErrorRoutine].w
    move.l d0,[MidiErrorRoutine].w
    move.l #TakeMidiByte,[MidiRoutine].w
    move.l #LookAtMidi,[MidiSystem].w
    move.l #LookAtKeyboard,[KeyboardSystem].w
    move.l #TakeAnyKey,[KeyRoutine].w
    move.b #SERIAL_RESET,[MidiControl].w
    move.b #MIDI_LINE | $80,[MidiControl].w
    move.b #CONSOLE_CLICKS | CONSOLE_REPEATS | CONSOLE_BELL,[conterm].w
    move.l #TakeTime,[TimeRoutine].w
    move.l #NoReport,d0
    move.l d0,[StatusRoutine].w
    move.l d0,[MouseRoutine].w
    move.l d0,[JoystickRoutine].w

    ; The serial devices, no sound, and the printer hasn't failed.
    bsr.w SetUpDevices
    moveq #0,d0
    move.l d0,[SoundPlace].w
    move.b d0,[SoundDelay].w
    move.b d0,[SoundValue].w
    move.l d0,[PrinterFailed].w
    bsr.w RaiseStrobe

    ; The keys' repeat, their queue and tables, and the keyboard's line.
    move.b #15,[RepeatDelay].w
    move.b #2,[RepeatRate].w
    lea [KeyQueue].w,a0
    lea [KeyboardStart],a1
    moveq #SerialBuffer::SIZE - 1,d0
    bsr CopyBytes
    bsr.w ResetKeyTables
    move.b #SERIAL_RESET,[KeyboardControl].w
    move.b #KEYBOARD_LINE,[KeyboardControl].w

    ; The interrupts: the serial port's four, and then the keyboard's and the MIDI port's, and that of the serial port's
    ; CTS.
    movea.l #SerialRoutines,a3
    moveq #4 - 1,d1
    NextVector:
    move.l d1,d2
    move.l d1,d0
    addi.b #SEND_ERROR_INTERRUPT,d0
    asl.l #2,d2
    movea.l [0,a3,d2.w],a2
    bsr.w SetInterrupt
    dbf d1,NextVector
    lea [TakeInput],a2
    moveq #KEYBOARD_INTERRUPT,d0
    bsr.w SetInterrupt
    lea [TakeClearToSend],a2
    moveq #CTS_INTERRUPT,d0
    bsr.w SetInterrupt
.endproc

;; The keyboard's reports that nothing wants end here.
.proc NoReport
    rts
.endproc

;; Copies bytes.
;; In: a1 = where from, a0 = where to, d0 = how many, less 1
;; Out: a0, a1 = the addresses after them
.proc CopyBytes
    move.b [a1]+,[a0]+
    dbf d0,CopyBytes
    rts
.endproc

;; What <KeyQueue> starts as.
KeyboardStart:
    Long KeyboardKeys
    .dbyt 256, 0, 0, 64, 192

;; What <Midi> starts as.
MidiStart:
    Long MidiBytes
    .dbyt 128, 0, 0, 32, 96

;; What <Serial> starts as. <XON> and <XOFF> are in use.
SerialPortStart:
    Long ReceivedBytes
    .dbyt 256, 0, 0, 128, 192
    Long BytesToSend
    .dbyt 256, 0, 0, 128, 192
    .byte 0, 0, 0, 0, FLOW_XON, 0
    .if TOS_VERSION >= $206
    .byte SPEED_9600, $FF
    .endif

;; The serial port's interrupts, from <SEND_ERROR_INTERRUPT> on.
SerialRoutines:
    Long TakeSendError
    Long ContinueSending
    Long TakeReceiveError
    Long TakeSerialByte

;; Stops one of the MFP's timers, and starts it anew. Its interrupt is off then.
;; In: d0 = the timer, 0 for A to 3 for D, d1 = its control register's bits, d2 = its count
;; Keeps: d0-d4, a0-a3
.proc SetTimer
    movem.l d0-d4/a0-a3,-[a7]

    ; Its interrupt: not allowed, not waiting, and not in service.
    movea.w #Mfp & $FFFF,a0
    movea.l #TimerMasks,a3
    movea.l #TimerInterruptBits,a2
    bsr ClearTimerBits
    movea.l #TimerEnables,a3
    movea.l #TimerInterruptBits,a2
    bsr ClearTimerBits
    movea.l #TimerPendings,a3
    movea.l #TimerInterruptBits,a2
    bsr ClearTimerBits
    movea.l #TimerServices,a3
    movea.l #TimerInterruptBits,a2
    bsr ClearTimerBits

    ; Stops it.
    movea.l #TimerControls,a3
    movea.l #TimerControlBits,a2
    bsr ClearTimerBits

    ; Its count, until it is really there.
    exg a3,a1
    lea [TimerCounts],a3
    moveq #0,d3
    move.b [0,a3,d0.w],d3
    WaitForCount:
    move.b d2,[0,a0,d3.w]
    cmp.b [0,a0,d3.w],d2
    bne WaitForCount

    ; Starts it.
    exg a3,a1
    or.b d1,[a3]
    movem.l [a7]+,d0-d4/a0-a3
    rts
.endproc

;; Clears a timer's bits in one of the MFP's registers.
;; In: d0 = the timer, a0 = <Mfp>'s address, a2 = a table of the bits to keep, a3 = a table of registers
;; Out: a3 = the register's address
;; Uses: d3, a2
.proc ClearTimerBits
    bsr FindTimerRegister
    move.b [a2],d3
    and.b d3,[a3]
    rts
.endproc

;; Finds a timer's register.
;; In: d0 = the timer, a0 = <Mfp>'s address, a2 = a table of bits, a3 = a table of registers
;; Out: a3 = the register's address, a2 = the address of the timer's bits
;; Uses: d3
.proc FindTimerRegister
    moveq #0,d3
    adda.w d0,a3
    move.b [a3],d3
    add.l a0,d3
    movea.l d3,a3
    adda.w d0,a2
    rts
.endproc

;; The registers that allow the timers' interrupts.
TimerEnables:
    .byte MfpRegister::ENABLE_A, MfpRegister::ENABLE_A, MfpRegister::ENABLE_B, MfpRegister::ENABLE_B

;; The registers that have the timers' waiting interrupts.
TimerPendings:
    .byte MfpRegister::PENDING_A, MfpRegister::PENDING_A, MfpRegister::PENDING_B, MfpRegister::PENDING_B

;; The registers that have the timers' interrupts in service.
TimerServices:
    .byte MfpRegister::IN_SERVICE_A, MfpRegister::IN_SERVICE_A, MfpRegister::IN_SERVICE_B, MfpRegister::IN_SERVICE_B

;; The registers that let the timers' interrupts through.
TimerMasks:
    .byte MfpRegister::MASK_A, MfpRegister::MASK_A, MfpRegister::MASK_B, MfpRegister::MASK_B

;; Every bit but the timer's, in those registers.
TimerInterruptBits:
    .byte ~(1 << 5) & $FF, ~(1 << 0) & $FF, ~(1 << 5) & $FF, ~(1 << 4) & $FF

;; The timers' control registers.
TimerControls:
    .byte MfpRegister::TIMER_A, MfpRegister::TIMER_B, MfpRegister::TIMERS_C_D, MfpRegister::TIMERS_C_D

;; The bits of those that aren't the timer's.
TimerControlBits:
    .byte 0, 0, $8F, $F8

;; The registers with the timers' counts.
TimerCounts:
    .byte MfpRegister::COUNT_A, MfpRegister::COUNT_B, MfpRegister::COUNT_C, MfpRegister::COUNT_D

;; The XBIOS call `Mfpint`: sets the routine of one of the MFP's interrupts, and allows it.
.proc SetMfpInterrupt
    .enum Frame
        NUMBER = 4
        ROUTINE = 6
    .endenum
    move.w [Frame::NUMBER,a7],d0
    movea.l [Frame::ROUTINE,a7],a2
    andi.l #15,d0
.endproc

;; Sets the routine of one of the MFP's interrupts, and allows it.
;; In: d0 = the interrupt, 0 to 15, a2 = the routine
;; Keeps: d0-d2, a0-a2
.proc SetInterrupt
    movem.l d0-d2/a0-a2,-[a7]
    bsr DisableInterrupt
    move.l d0,d2
    asl.w #2,d2
    addi.l #MFP_VECTORS * 4,d2
    movea.l d2,a1
    move.l a2,[a1]
    bsr EnableInterrupt
    movem.l [a7]+,d0-d2/a0-a2
    rts
.endproc

;; The XBIOS call `Jdisint`: turns one of the MFP's interrupts off.
.proc DisableMfpInterrupt
    .enum Frame
        NUMBER = 4
    .endenum
    move.w [Frame::NUMBER,a7],d0
    andi.l #15,d0
.endproc

;; Turns one of the MFP's interrupts off.
;; In: d0 = the interrupt, 0 to 15
;; Keeps: d0, d1, a0, a1
.proc DisableInterrupt
    movem.l d0-d1/a0-a1,-[a7]
    lea [Mfp].w,a0
    lea [MfpRegister::MASK_A,a0],a1
    bsr FindInterruptBit
    bclr d1,[a1]
    lea [MfpRegister::ENABLE_A,a0],a1
    bsr FindInterruptBit
    bclr d1,[a1]
    .if TOS_VERSION < $206
    lea [MfpRegister::PENDING_A,a0],a1
    bsr FindInterruptBit
    bclr d1,[a1]
    .endif
    lea [MfpRegister::IN_SERVICE_A,a0],a1
    bsr FindInterruptBit
    move.b #~1,d0
    .if TOS_VERSION >= $206
    rol.b d1,d0
    .else
    ; A fault: this makes the bits under it 0 too, and so ends the interrupts of a lower rank.
    asl.b d1,d0
    .endif
    move.b d0,[a1]
    movem.l [a7]+,d0-d1/a0-a1
    rts
.endproc

;; The XBIOS call `Jenabint`: allows one of the MFP's interrupts.
.proc EnableMfpInterrupt
    .enum Frame
        NUMBER = 4
    .endenum
    move.w [Frame::NUMBER,a7],d0
    andi.l #15,d0
.endproc

;; Allows one of the MFP's interrupts.
;; In: d0 = the interrupt, 0 to 15
;; Keeps: d0, d1, a0, a1
.proc EnableInterrupt
    movem.l d0-d1/a0-a1,-[a7]
    lea [Mfp].w,a0
    lea [MfpRegister::ENABLE_A,a0],a1
    bsr FindInterruptBit
    bset d1,[a1]
    lea [MfpRegister::MASK_A,a0],a1
    bsr FindInterruptBit
    bset d1,[a1]
    movem.l [a7]+,d0-d1/a0-a1
    rts
.endproc

;; Finds an interrupt's bit in one of the MFP's pairs of registers.
;; In: d0 = the interrupt, a1 = the register of group A
;; Out: d1 = the bit, a1 = the register
.proc FindInterruptBit
    move.b d0,d1
    cmpi.b #8,d1
    blt InGroupB
    subq.w #8,d1
    rts
    InGroupB:
    addq.l #2,a1
    rts
.endproc

;; The interrupt of a byte that the serial port has received: puts it in the queue. The other side is asked to wait when
;; the queue becomes too long.
.proc TakeSerialByte
    movem.l d0-d1/a0-a2,-[a7]
    lea [Serial].w,a0
    lea [Mfp].w,a2
    move.b [MfpRegister::RECEIVER,a2],[SerialPort::RECEIVER_STATUS,a0]
    move.b [MfpRegister::SERIAL_DATA,a2],d0
    btst #FLOW_XON_BIT,[SerialPort::FLOW_CONTROL,a0]
    beq IsData

    ; <XOFF> and <XON> from the other side aren't data.
    cmpi.b #XOFF,d0
    bne NotXoff
    move.b #-1 & $FFFF,[SerialPort::HELD,a0]
    bra Done
    NotXoff:
    cmpi.b #XON,d0
    bne IsData
    clr.b [SerialPort::HELD,a0]
    bra TestSender
    IsData:
    move.w [SerialPort::INPUT + SerialBuffer::TAIL,a0],d1
    bsr.w NextPlace
    cmp.w [SerialPort::INPUT + SerialBuffer::HEAD,a0],d1
    beq Done
    bsr.w PutByte
    tst.b [SerialPort::FLOW_CONTROL,a0]
    beq Done
    move.w [SerialPort::INPUT + SerialBuffer::TAIL,a0],d0
    sub.w [SerialPort::INPUT + SerialBuffer::HEAD,a0],d0
    bpl HasLength
    add.w [SerialPort::INPUT + SerialBuffer::SIZE_BYTES,a0],d0
    HasLength:
    cmp.w [SerialPort::INPUT + SerialBuffer::HIGH_MARK,a0],d0
    blt Done
    tst.b [SerialPort::HELD_SENDER,a0]
    bne Done
    move.b #-1 & $FFFF,[SerialPort::HELD_SENDER,a0]
    btst #FLOW_XON_BIT,[SerialPort::FLOW_CONTROL,a0]
    bne SendXoff
    bsr.w LowerRequest
    bra Done
    SendXoff:
    move.b #XOFF,[SerialPort::URGENT,a0]
    TestSender:
    tst.b [MfpRegister::SENDER,a2]
    bpl Done
    bsr.w SendNext
    Done:
    move.b #~(1 << RECEIVED_SERVICE_BIT),[MfpRegister::IN_SERVICE_A,a2]
    movem.l [a7]+,d0-d1/a0-a2
    rte
.endproc

;; The interrupt of the serial sender that can take a byte.
.proc ContinueSending
    movem.l d0-d1/a0-a2,-[a7]
    lea [Mfp].w,a2
    lea [Serial].w,a0
    bsr.w SendNext
    move.b #~(1 << SENT_SERVICE_BIT),[MfpRegister::IN_SERVICE_A,a2]
    movem.l [a7]+,d0-d1/a0-a2
    rte
.endproc

;; The interrupt of the serial port's line CTS, by which the other side says whether it can take bytes. The next
;; interrupt is to come at the line's other edge.
.proc TakeClearToSend
    movem.l d0-d1/a0-a2,-[a7]
    lea [Serial].w,a0
    lea [Mfp].w,a2
    btst #FLOW_RTS_BIT,[SerialPort::FLOW_CONTROL,a0]
    beq Done
    btst #CTS_BIT,[a2]
    bne MustWait
    clr.b [SerialPort::HELD,a0]
    bset #CTS_BIT,[MfpRegister::EDGES,a2]
    tst.b [MfpRegister::SENDER,a2]
    bpl Done
    bsr SendNext
    bra Done
    MustWait:
    move.b #-1 & $FFFF,[SerialPort::HELD,a0]
    bclr #CTS_BIT,[MfpRegister::EDGES,a2]
    Done:
    move.b #~(1 << CTS_BIT),[MfpRegister::IN_SERVICE_B,a2]
    movem.l [a7]+,d0-d1/a0-a2
    rte
.endproc

;; The interrupt of a byte that came in wrong: keeps the status, and drops the byte.
.proc TakeReceiveError
    movem.l d0/a0,-[a7]
    lea [Mfp].w,a0
    move.b [MfpRegister::RECEIVER,a0],[Serial + SerialPort::RECEIVER_STATUS]
    move.b [MfpRegister::SERIAL_DATA,a0],d0
    move.b #~(1 << RECEIVE_ERROR_SERVICE_BIT),[MfpRegister::IN_SERVICE_A,a0]
    movem.l [a7]+,d0/a0
    rte
.endproc

;; The interrupt of an error of the serial sender: keeps the status.
.proc TakeSendError
    move.l a0,-[a7]
    lea [Mfp].w,a0
    move.b [MfpRegister::SENDER,a0],[Serial + SerialPort::SENDER_STATUS]
    move.b #~(1 << SEND_ERROR_SERVICE_BIT),[MfpRegister::IN_SERVICE_A,a0]
    movea.l [a7]+,a0
    tst.b [Mfp + MfpRegister::SENDER].w
    rte
.endproc

;; Gives the serial sender the next byte, if there is one. An <SerialPort::URGENT> byte goes even when the other side
;; asks to wait.
;; In: a0 = <Serial>'s address, a2 = <Mfp>'s address
;; Keeps: a0
;; Uses: d0, d1, a1
.proc SendNext
    move.l a0,-[a7]
    move.b [SerialPort::URGENT,a0],d0
    beq FromQueue
    clr.b [SerialPort::URGENT,a0]
    bra Send
    FromQueue:
    ; The other side can only ask with the kind of flow control that is in use, whose bits are in every held state.
    move.b [SerialPort::FLOW_CONTROL,a0],d0
    and.b [SerialPort::HELD,a0],d0
    bne Done
    adda.w #SerialPort::OUTPUT,a0
    move.w [SerialBuffer::HEAD,a0],d0
    cmp.w [SerialBuffer::TAIL,a0],d0
    beq Done
    bsr TakeByte
    Send:
    tst.b [MfpRegister::SENDER,a2]
    bpl Send
    move.b [MfpRegister::SENDER,a2],[Serial + SerialPort::SENDER_STATUS]
    move.b d0,[MfpRegister::SERIAL_DATA,a2]
    Done:
    movea.l [a7]+,a0
    rts
.endproc

;; Puts a byte in a queue, and waits for room.
;; In: d0 = the byte, a0 = the <SerialBuffer>
;; Uses: d1, a1
.proc PutByte
    move.w [SerialBuffer::TAIL,a0],d1
    bsr NextPlace
    Wait:
    cmp.w [SerialBuffer::HEAD,a0],d1
    beq Wait
    movea.l [a0],a1
    and.l #$FFFF,d1
    move.b d0,[0,a1,d1.l]
    move.w d1,[SerialBuffer::TAIL,a0]
    rts
.endproc

;; Takes the next byte of a queue, and waits for one.
;; In: a0 = the <SerialBuffer>
;; Out: d0 = the byte
;; Uses: d1, a1
.proc TakeByte
    move.w [SerialBuffer::HEAD,a0],d1
    cmp.w [SerialBuffer::TAIL,a0],d1
    beq TakeByte
    bsr NextPlace
    movea.l [a0],a1
    moveq #0,d0
    and.l #$FFFF,d1
    move.b [0,a1,d1.l],d0
    move.w d1,[SerialBuffer::HEAD,a0]
    rts
.endproc

;; Sets the serial port's line RTS to say that the computer can take bytes.
.proc RaiseRequest
    lea [SoundSelect].w,a1
    move sr,-[a7]
    ori #INTERRUPT_BITS,sr
    move.b #PORT_A,[a1]
    move.b [a1],d1
    and.b #~RTS & $FF,d1
    move.b d1,[SoundChip::WRITE,a1]
    move [a7]+,sr
    rts
.endproc

;; Sets the serial port's line RTS to say that the other side must wait.
.proc LowerRequest
    lea [SoundSelect].w,a1
    move sr,-[a7]
    ori #INTERRUPT_BITS,sr
    move.b #PORT_A,[a1]
    move.b [a1],d1
    ori.b #RTS,d1
    move.b d1,[SoundChip::WRITE,a1]
    move [a7]+,sr
    rts
.endproc

;; Goes on by one place in a queue.
;; In: d1 = the place, a0 = the <SerialBuffer>
;; Out: d1 = the next
.proc NextPlace
    addq.w #1,d1
    cmp.w [SerialBuffer::SIZE_BYTES,a0],d1
    bcs Done
    moveq #0,d1
    Done:
    rts
.endproc

;; The XBIOS call `Iorec`: finds a device's queues. In TOS 2.06, those of the serial port are those of the device that
;; <MapDevice> has chosen, and in 2.05 always the MFP's.
;; Out: d0 = the address of the <SerialBuffer>
.proc GetQueue
    .enum Frame
        DEVICE = 4
    .endenum
    move.w [Frame::DEVICE,a7],d1
    .if TOS_VERSION >= $206
    beq IsSerial
    .endif
    asl.l #2,d1
    move.l [Queues,pc,d1.w],d0
    rts
    .if TOS_VERSION >= $206
    IsSerial:
    move.l [PortQueue].w,d0
    rts
    .endif
.endproc

;; The queues of the serial port, which TOS 2.06 doesn't use, of the keyboard and of the MIDI port.
Queues:
    Long Serial
    Long KeyQueue
    Long Midi

;; The XBIOS call `Rsconf`: goes to the routine of the serial device that <MapDevice> has chosen.
.proc SetSerialPort
    movea.l [SetPortRoutine].w,a0
    jmp [a0]
.endproc

;; `Rsconf` for the MFP's serial port: sets the speed, the flow control and the MFP's registers, but for negative
;; arguments. A speed of -2 only asks for the speed.
;;
;; For the flow control, both kinds at once make <XON> and <XOFF> alone, and values above 3 change nothing. A change of
;; it lets both sides go on that were asked to wait.
;; Out: d0 = the MFP's registers before, from <MfpRegister::SERIAL_CONTROL> on, or the speed
.proc SetMfpPort
    .enum Frame
        SPEED = 4
        FLOW_CONTROL = 6
        CONTROL = 8
        CONTROL_LOW = 9
        RECEIVER = $A
        RECEIVER_LOW = $B
        SENDER = $C
        SENDER_LOW = $D
        SYNC = $E
        SYNC_LOW = $F
    .endenum
    lea [Serial].w,a0
    lea [Mfp].w,a2
    moveq #0,d0
    cmpi.w #ASK_SPEED & $FFFF,[Frame::SPEED,a7]
    bne SetIt
    .if TOS_VERSION >= $206
    move.b [SerialPort::SPEED,a0],d0
    .else
    move.w [SerialPort::SPEED,a0],d0
    .endif
    rts
    SetIt:
    ori #INTERRUPT_BITS,sr

    ; The flow control.
    movep.l [MfpRegister::SERIAL_CONTROL,a2],d7
    move.w [Frame::FLOW_CONTROL,a7],d0
    cmp.w #FLOW_XON | FLOW_RTS,d0
    bhi FlowDone
    bne HasFlow
    moveq #FLOW_XON,d0
    HasFlow:
    cmp.b [SerialPort::FLOW_CONTROL,a0],d0
    beq FlowDone
    move.w d0,-[a7]
    tst.b [SerialPort::HELD,a0]
    beq NotHeld
    clr.b [SerialPort::HELD,a0]
    bsr.w SendNext
    NotHeld:
    tst.b [SerialPort::HELD_SENDER,a0]
    beq SenderNotHeld
    bsr.w ReleaseMfpSender
    SenderNotHeld:
    .if TOS_VERSION >= $206
    move.w [a7]+,d0
    move.b d0,[SerialPort::FLOW_CONTROL,a0]
    .else
    ; A fault: this is a word, so the flow control's byte becomes 0 and the next one gets it.
    move.w [a7]+,[SerialPort::FLOW_CONTROL,a0]
    .endif
    FlowDone:
    tst.w [Frame::SPEED,a7]
    bmi SpeedDone

    ; The speed: the receiver and the sender are off while timer D changes.
    bclr #0,[MfpRegister::RECEIVER,a2]
    bclr #0,[MfpRegister::SENDER,a2]
    move.w [Frame::SPEED,a7],d1
    .if TOS_VERSION >= $206
    move.b d1,[SerialPort::SPEED,a0]
    .else
    move.w d1,[SerialPort::SPEED,a0]
    .endif
    move.b [SpeedControls,pc,d1.w],d0
    move.b [SpeedCounts,pc,d1.w],d2
    andi.b #TIMER_C_BITS,[MfpRegister::TIMERS_C_D,a2]
    move.b d2,[MfpRegister::COUNT_D,a2]
    or.b d0,[MfpRegister::TIMERS_C_D,a2]
    bset #0,[MfpRegister::RECEIVER,a2]
    bset #0,[MfpRegister::SENDER,a2]

    ; The MFP's registers.
    SpeedDone:
    tst.w [Frame::CONTROL,a7]
    bmi ControlDone
    move.b [Frame::CONTROL_LOW,a7],[MfpRegister::SERIAL_CONTROL,a2]
    ControlDone:
    tst.w [Frame::RECEIVER,a7]
    bmi ReceiverDone
    move.b [Frame::RECEIVER_LOW,a7],[MfpRegister::RECEIVER,a2]
    ReceiverDone:
    tst.w [Frame::SENDER,a7]
    bmi SenderDone
    move.b [Frame::SENDER_LOW,a7],[MfpRegister::SENDER,a2]
    SenderDone:
    tst.w [Frame::SYNC,a7]
    bmi Done
    move.b [Frame::SYNC_LOW,a7],[MfpRegister::SYNC_CHARACTER,a2]
    Done:
    move.l d7,d0
    rts
.endproc

;; Timer D's control bits, by the speeds of `Rsconf`, which are meant to be 19200 to 50 bits a second. A fault: the last
;; two have the timer count at a tenth of its clock and not a 16th, so that 75 and 50 are really 120 and 80.
SpeedControls:
    .byte $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $01, $02, $02

;; Timer D's counts for them.
SpeedCounts:
    .byte $01, $02, $04, $05, $08, $0A, $0B, $10, $20, $40, $60, $80, $8F, $AF, $40, $60
