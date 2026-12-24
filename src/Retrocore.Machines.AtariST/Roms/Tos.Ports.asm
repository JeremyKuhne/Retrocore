; retrocore: style=strict
;; TOS: THE PORTS
;;
;; The devices behind `Bconin`, `Bconout` and their like: the printer, the MIDI port, the keyboard and the serial port,
;; with the MFP's interrupts and timers. What comes in goes through queues (<SerialBuffer>). Tos.asm describes the
;; system as a whole.

.if TOS_VERSION < $102

    ; Nothing uses these bytes.
    .byte $AE, $D6, $8C, $17, $FB, $80, $6A, $2B, $A6, $00

.endif

;; <TimeRoutine>'s routine: takes the keyboard's report of its clock, and makes GEMDOS's date and time of it. The year
;; is counted from 80, so that 00 becomes 2028.
.proc TakeTime
    lea [0],a5

    ; Year, month, day, hour, minute and second, each two digits.
    lea [TimeReport,a5],a0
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
    move.l d2,[KeyboardTime,a5]
    move.b #0,[TimeAwaited,a5]
    rts
.endproc

;; Asks the keyboard for its clock, and waits for the answer: for a second, or up to TOS 1.02 for ever.
;; Out: d0 = the date and the time, or from TOS 1.04 on 0 when there was no answer
.proc GetKeyboardTime
    move.b #-1 & $FFFF,[TimeAwaited,a5]
    move.b #COMMAND_GET_TIME,d1
    bsr.w SendKeyboardByte
    .if TOS_VERSION >= $104
    movea.l [_hz_200,a5],a0
    adda.w #TICKS_PER_SECOND,a0
    moveq #0,d0
    .endif
    Wait:
    .if TOS_VERSION >= $104
    cmpa.l [_hz_200,a5],a0
    bcs Done
    .endif
    tst.b [TimeAwaited,a5]
    bne Wait
    move.l [KeyboardTime,a5],d0
    Done:
    rts
.endproc

;; Sets the keyboard's clock. A fault: from 2000 to 2059 the year's first digit is over 9, and the keyboard keeps the
;; year that it had.
.proc SetKeyboardTime
    .enum Frame
        TIME = 4
    .endenum
    move.l [Frame::TIME,a7],[TimeToSet,a5]

    ; The digits, from the last to the first.
    lea [TimeDigits + 6],a0
    move.l [TimeToSet,a5],d2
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
    .if TOS_VERSION < $102
    moveq #10,d3
    CountTen:
    sub.b d3,d0
    bmi HasTens
    addq.b #1,d1
    bra CountTen
    HasTens:
    addi.b #10,d0
    asl.b #4,d1
    add.b d1,d0
    .else
    move.b d0,d1
    divs #$A,d1
    asl.w #4,d1
    move.w d1,d0
    swap d1
    add.w d1,d0
    .endif
    move.b d0,-[a0]
    rts
.endproc

;; Makes a number of two digits.
;; In: a0 = their address
;; Out: d0 = the number, a0 = the next address
.proc TakeDigits
    .if TOS_VERSION < $102
    moveq #0,d0
    move.b [a0],d0
    lsr.b #4,d0
    lsl.b #1,d0
    move.b d0,d1
    asl.b #2,d0
    add.b d1,d0
    move.b [a0]+,d1
    andi.w #$F,d1
    .else
    move.b [a0]+,d0
    move.b d0,d1
    and.w #$F,d0
    and.w #$F0,d1
    asr.w #4,d1
    mulu #$A,d1
    .endif
    add.w d1,d0
    rts
.endproc

;; Whether the MIDI port can take a byte. The BIOS's table has this routine as the keyboard's, and the keyboard's as the
;; MIDI port's.
;; Out: d0 = -1 when it can, or 0
.proc MidiOutputStatus
    moveq #-1,d0
    .if TOS_VERSION < $104
    move.b [MidiControl],d2
    .else
    move.b [MidiControl - ADDRESSES,a5],d2
    .endif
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
;; In: d1 = the byte, a5 = 0
.proc SendMidiByte
    .if TOS_VERSION < $104
    lea [MidiControl],a1
    .else
    lea [MidiControl - ADDRESSES,a5],a1
    .endif
    Wait:
    move.b [SerialChip::CONTROL,a1],d2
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
    lea [Midi,a5],a0
    .if TOS_VERSION < $104
    lea [MidiControl],a1
    .else
    lea [MidiControl - ADDRESSES,a5],a1
    .endif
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
;; Out: d0 = the byte in the low eight bits, with all others set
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
    movea.l [SerialBuffer::BYTES,a0],a1
    .if TOS_VERSION < $104
    move.b [0,a1,d1.w],d0
    .else
    and.l #$FFFF,d1
    move.b [0,a1,d1.l],d0
    .endif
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
    btst #PRINTER_IS_SERIAL_BIT,[PrinterSettings,a5]
    bne.w SerialOutput
    move.l [_hz_200,a5],d2
    sub.l [PrinterFailed,a5],d2
    cmpi.l #5 * TICKS_PER_SECOND,d2
    bcs Fails
    move.l [_hz_200,a5],d2
    Wait:
    bsr PrinterStatus
    tst.w d0
    bne IsReady
    move.l [_hz_200,a5],d3
    sub.l d2,d3
    cmpi.l #30 * TICKS_PER_SECOND,d3
    blt Wait
    Fails:
    moveq #0,d0
    move.l [_hz_200,a5],[PrinterFailed,a5]
    rts

    ; Port B becomes an output, and the byte goes there.
    IsReady:
    move sr,d3
    ori #INTERRUPT_BITS,sr
    moveq #MIXER,d1
    bsr.w AccessSoundChip
    ori.b #PORT_B_IS_OUTPUT,d0
    moveq #SOUND_WRITES | MIXER,d1
    bsr.w AccessSoundChip
    move d3,sr
    move.w [Frame::CHARACTER,a7],d0
    moveq #SOUND_WRITES | PORT_B,d1
    bsr.w AccessSoundChip

    ; The strobe tells the printer: it goes low and high again.
    .if TOS_VERSION >= $104
    move sr,-[a7]
    ori #INTERRUPT_BITS,sr
    .endif
    bsr LowerStrobe
    bsr LowerStrobe
    bsr RaiseStrobe
    .if TOS_VERSION >= $104
    move [a7]+,sr
    .endif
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
    moveq #~STROBE,d2
    bra.w ClearPortA
.endproc

;; `Bconin` for the printer: reads a byte from its port, for something that can send there.
;; Out: d0 = the byte
.proc PrinterInput
    moveq #MIXER,d1
    bsr.w AccessSoundChip
    andi.b #~PORT_B_IS_OUTPUT & $FF,d0
    moveq #SOUND_WRITES | MIXER,d1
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
    lea [Mfp],a0
    moveq #-1,d0
    btst #PRINTER_BUSY_BIT,[MfpRegister::INPUTS,a0]
    beq Done
    moveq #0,d0
    Done:
    rts
.endproc

.if TOS_VERSION < $102
.include "Tos.FirstSerial.asm"
.else

;; `Bconstat` for the serial port.
;; Out: d0 = -1 when a byte is there, or 0
.proc SerialStatus
    lea [Serial],a0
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
    lea [Serial],a0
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
    clr.b [SerialPort::HELD_SENDER,a0]
    btst #FLOW_XON_BIT,[SerialPort::FLOW_CONTROL,a0]
    bne SendXon
    bsr.w RaiseRequest
    bra Done
    SendXon:
    move.b #XON,[SerialPort::URGENT,a0]
    bsr StartSender
    Done:
    move.w [a7]+,d0
    rts
.endproc

;; `Bcostat` for the serial port.
;; Out: d0 = -1 when the queue has room, or 0
.proc SerialOutputStatus
    lea [Serial + SerialPort::OUTPUT],a0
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
    lea [Serial + SerialPort::OUTPUT],a0
    bsr.w PutByte
    ; Falls into StartSender.
.endproc

;; Has <SendNext> give the serial sender a byte, if it has none.
.proc StartSender
    lea [Mfp],a2
    tst.b [MfpRegister::SENDER,a2]
    bpl Done
    move sr,-[a7]
    ori #INTERRUPT_BITS,sr
    bsr.w SendNext
    move [a7]+,sr
    Done:
    rts
.endproc

.endif

;; Whether the keyboard can take a byte.
;; Out: d0 = -1 when it can, or 0
.proc KeyboardOutputStatus
    moveq #-1,d0
    move.b [KeyboardControl],d2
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

;; Sends a byte to the keyboard's processor, once the line can take one, and from TOS 1.02 on after a pause that gives
;; the processor time.
;; In: d1 = the byte
;; Uses: d2, a1
.proc SendKeyboardByte
    lea [KeyboardControl],a1
    Wait:
    move.b [SerialChip::CONTROL,a1],d2
    btst #SEND_READY_BIT,d2
    beq Wait
    .if TOS_VERSION >= $102
    move.w #KEYBOARD_PAUSE - 1,d2
    NextPause:
    bsr Pause
    dbf d2,NextPause
    .endif
    move.b d1,[SerialChip::DATA,a1]
    Pause:
    rts
.endproc

;; The XBIOS call `Ikbdws`: sends bytes to the keyboard's processor.
.proc WriteKeyboard
    .enum Frame
        LAST = 4
        BYTES = 6
    .endenum
    ; D3: how many bytes are left, less 1. A2: the next byte.
    moveq #0,d3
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
    lea [KeyQueue,a5],a0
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
    movea.l [SerialBuffer::BYTES,a0],a1
    .if TOS_VERSION < $104
    move.l [0,a1,d1.w],d0
    .else
    and.l #$FFFF,d1
    move.l [0,a1,d1.l],d0
    .endif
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

.if TOS_VERSION < $106
;; Plays the bell's sound, unless <conterm> says no.
.proc RingBell
    btst #BELL_BIT,[conterm,a5]
    beq Done
    move.l #BellSound,[SoundPlace,a5]
    move.b #0,[SoundDelay,a5]
    Done:
    rts
.endproc

.if TOS_VERSION < $104
.include "Tos.KeyTables.asm"
.endif
.endif

;; Starts the MFP with its timers, the serial port, the keyboard's and the MIDI port's lines, and all that belongs to
;; them.
.proc SetUpPorts
    ; Clears the MFP's registers.
    lea [Mfp],a0
    moveq #0,d0
    movep.l d0,[MfpRegister::INPUTS,a0]
    movep.l d0,[MfpRegister::ENABLE_B,a0]
    movep.l d0,[MfpRegister::IN_SERVICE_B,a0]
    move.b #MFP_VECTORS | SOFTWARE_END,[MfpRegister::VECTORS,a0]
    .if TOS_VERSION >= $102
    bset #CTS_BIT,[MfpRegister::EDGES,a0]
    .endif

    ; Timer C, the system timer, at 200 Hz. <etv_timer>'s routine runs at every fourth tick.
    move.w #$1111,[TickBits,a5]
    move.w #MS_PER_CALL,[_timr_ms,a5]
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
    .if TOS_VERSION >= $104
    move.w #1,[SerialSpeed]
    .endif

    ; The serial port: 8 bits, a stop bit, or in TOS 1.00 two, and no parity, with the receiver and the sender on.
    .if TOS_VERSION < $102
    move.l #$980101,d0
    .else
    move.l #$880101,d0
    .endif
    movep.l d0,[MfpRegister::SYNC_CHARACTER,a0]

    ; The lines RTS and DTR say that the computer is there.
    bsr.w RaiseTerminalReady
    bsr.w RaiseRequest

    ; The queues.
    lea [Serial,a5],a0
    lea [SerialPortStart],a1
    moveq #SerialPort::SIZE - 1,d0
    bsr.w CopyBytes
    lea [Midi,a5],a0
    lea [MidiStart],a1
    moveq #SerialBuffer::SIZE - 1,d0
    bsr.w CopyBytes

    ; The keyboard's and the MIDI port's routines, and the MIDI port's line.
    move.l #NoErrorRoutine,d0
    move.l d0,[KeyboardErrorRoutine,a5]
    move.l d0,[MidiErrorRoutine,a5]
    move.l #TakeMidiByte,[MidiRoutine,a5]
    move.l #LookAtMidi,[MidiSystem,a5]
    move.l #LookAtKeyboard,[KeyboardSystem,a5]
    move.b #SERIAL_RESET,[MidiControl]
    move.b #MIDI_LINE | $80,[MidiControl]
    move.b #CONSOLE_CLICKS | CONSOLE_REPEATS | CONSOLE_BELL,[conterm,a5]
    move.l #TakeTime,[TimeRoutine,a5]
    move.l #NoReport,d0
    move.l d0,[StatusRoutine,a5]
    move.l d0,[MouseRoutine,a5]
    move.l d0,[JoystickRoutine,a5]

    ; No sound, and the printer hasn't failed.
    moveq #0,d0
    move.l d0,[SoundPlace,a5]
    move.b d0,[SoundDelay,a5]
    move.b d0,[SoundValue,a5]
    move.l d0,[PrinterFailed,a5]
    bsr.w RaiseStrobe

    ; The keys' repeat, their queue and tables, and the keyboard's line.
    move.b #15,[RepeatDelay,a5]
    move.b #2,[RepeatRate,a5]
    lea [KeyQueue,a5],a0
    lea [KeyboardStart],a1
    moveq #SerialBuffer::SIZE - 1,d0
    bsr CopyBytes
    bsr.w ResetKeyTables
    move.b #SERIAL_RESET,[KeyboardControl]
    move.b #KEYBOARD_LINE,[KeyboardControl]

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
    .if TOS_VERSION < $102
    movea.l #KeyboardStartCommands,a2
    moveq #3,d3
    bsr.w SendKeyboardBytes
    .endif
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

.if TOS_VERSION < $102

;; What the keyboard is sent at the start: the reset and its argument, and then no reports of the mouse and none of the
;; joysticks.
KeyboardStartCommands:
    .byte $80, 1, $12, $1A

.endif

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
    .if TOS_VERSION < $102
    .dbyt 256, 0, 0, 64, 192
    .else
    .dbyt 256, 0, 0, 128, 192
    .endif
    Long BytesToSend
    .if TOS_VERSION < $102
    .dbyt 256, 0, 0, 64, 192
    .else
    .dbyt 256, 0, 0, 128, 192
    .endif
    .byte 0, 0, 0, 0, FLOW_XON, 0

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
    movea.l #Mfp,a0

    ; Its interrupt: not allowed, not waiting, and not in service.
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
    lea [Mfp],a0
    lea [MfpRegister::MASK_A,a0],a1
    bsr FindInterruptBit
    bclr d1,[a1]
    lea [MfpRegister::ENABLE_A,a0],a1
    bsr FindInterruptBit
    bclr d1,[a1]
    lea [MfpRegister::PENDING_A,a0],a1
    bsr FindInterruptBit
    bclr d1,[a1]
    lea [MfpRegister::IN_SERVICE_A,a0],a1
    bsr FindInterruptBit
    bclr d1,[a1]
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
    lea [Mfp],a0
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
    .if TOS_VERSION < $102
    cmpi.b #8,d0
    blt TestGroup
    subq.w #8,d1
    TestGroup:
    cmpi.b #8,d0
    bge Return
    addq.w #2,a1
    Return:
    .else
    cmpi.b #8,d1
    blt InGroupB
    subq.w #8,d1
    rts
    InGroupB:
    addq.l #2,a1
    .endif
    rts
.endproc

.if TOS_VERSION < $102
.include "Tos.FirstSerialQueues.asm"
.else

;; The interrupt of a byte that the serial port has received: puts it in the queue. The other side is asked to wait when
;; the queue becomes too long.
.proc TakeSerialByte
    movem.l d0-d1/a0-a2,-[a7]
    lea [Serial],a0
    lea [Mfp],a2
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
    bclr #RECEIVED_SERVICE_BIT,[MfpRegister::IN_SERVICE_A,a2]
    movem.l [a7]+,d0-d1/a0-a2
    rte
.endproc

;; The interrupt of the serial sender that can take a byte.
.proc ContinueSending
    movem.l d0-d1/a0-a2,-[a7]
    lea [Mfp],a2
    bsr.w SendNext
    bclr #SENT_SERVICE_BIT,[MfpRegister::IN_SERVICE_A,a2]
    movem.l [a7]+,d0-d1/a0-a2
    rte
.endproc

;; The interrupt of the serial port's line CTS, by which the other side says whether it can take bytes. The next
;; interrupt is to come at the line's other edge.
.proc TakeClearToSend
    movem.l d0-d1/a0-a2,-[a7]
    lea [Serial],a0
    lea [Mfp],a2
    btst #FLOW_RTS_BIT,[SerialPort::FLOW_CONTROL,a0]
    beq Done
    btst #CTS_BIT,[MfpRegister::INPUTS,a2]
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
    bclr #CTS_BIT,[MfpRegister::IN_SERVICE_B,a2]
    movem.l [a7]+,d0-d1/a0-a2
    rte
.endproc

;; The interrupt of a byte that came in wrong: keeps the status, and drops the byte.
.proc TakeReceiveError
    movem.l d0/a0,-[a7]
    lea [Mfp],a0
    move.b [MfpRegister::RECEIVER,a0],[Serial + SerialPort::RECEIVER_STATUS]
    move.b [MfpRegister::SERIAL_DATA,a0],d0
    bclr #RECEIVE_ERROR_SERVICE_BIT,[MfpRegister::IN_SERVICE_A,a0]
    movem.l [a7]+,d0/a0
    rte
.endproc

;; The interrupt of an error of the serial sender: keeps the status.
.proc TakeSendError
    move.l a0,-[a7]
    lea [Mfp],a0
    move.b [MfpRegister::SENDER,a0],[Serial + SerialPort::SENDER_STATUS]
    bclr #SEND_ERROR_SERVICE_BIT,[MfpRegister::IN_SERVICE_A,a0]
    movea.l [a7]+,a0
    rte
.endproc

;; Gives the serial sender the next byte, if there is one and the other side doesn't ask to wait.
;; In: a2 = <Mfp>'s address
;; Uses: d0, d1, a0, a1
.proc SendNext
    lea [Serial],a0

    ; The other side can only ask with the kind of flow control that is in use, whose bits are in every held state.
    move.b [SerialPort::FLOW_CONTROL,a0],d0
    and.b [SerialPort::HELD,a0],d0
    bne Done
    move.b [SerialPort::URGENT,a0],d0
    beq FromQueue
    clr.b [SerialPort::URGENT,a0]
    bra Send
    FromQueue:
    lea [Serial + SerialPort::OUTPUT],a0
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
    movea.l [SerialBuffer::BYTES,a0],a1
    .if TOS_VERSION < $104
    move.b d0,[0,a1,d1.w]
    .else
    and.l #$FFFF,d1
    move.b d0,[0,a1,d1.l]
    .endif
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
    movea.l [SerialBuffer::BYTES,a0],a1
    moveq #0,d0
    .if TOS_VERSION < $104
    move.b [0,a1,d1.w],d0
    .else
    and.l #$FFFF,d1
    move.b [0,a1,d1.l],d0
    .endif
    move.w d1,[SerialBuffer::HEAD,a0]
    rts
.endproc

;; Sets the serial port's line RTS to say that the computer can take bytes.
.proc RaiseRequest
    lea [SoundSelect],a1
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
    lea [SoundSelect],a1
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

;; The XBIOS call `Iorec`: finds a device's queues.
;; Out: d0 = the address of the <SerialBuffer>
.proc GetQueue
    .enum Frame
        DEVICE = 4
    .endenum
    move.w [Frame::DEVICE,a7],d1
    asl.l #2,d1
    move.l [Queues,pc,d1.w],d0
    rts
.endproc

;; The queues of the serial port, of the keyboard and of the MIDI port.
Queues:
    Long Serial
    Long KeyQueue
    Long Midi

.endif

;; The XBIOS call `Rsconf`: sets the serial port's speed, its flow control and the MFP's registers, but for negative
;; arguments; in TOS 1.04, only -1 is one for the flow control. From TOS 1.04 on, a speed of -2 only asks for the speed.
;;
;; For the flow control, both kinds at once make <XON> and <XOFF> alone, but not in TOS 1.00, which takes every value as
;; it is. In TOS 1.04, RTS and CTS alone become none, a fault, so nothing can turn them on. From TOS 1.06 on they work,
;; and negative values and those above 3 change nothing.
;; Out: d0 = the MFP's registers before, from <MfpRegister::SERIAL_CONTROL> on, or from TOS 1.04 on the speed for -2
.proc SetSerialPort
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
    .if TOS_VERSION >= $104
    cmpi.w #ASK_SPEED & $FFFF,[Frame::SPEED,a7]
    bne SetIt
    move.w [SerialSpeed],d0
    rts
    SetIt:
    .endif
    ori #INTERRUPT_BITS,sr
    .if TOS_VERSION < $102
    bsr.w FindSerialPort
    .else
    lea [Serial],a0
    lea [Mfp],a1
    .endif
    movep.l [MfpRegister::SERIAL_CONTROL,a1],d7

    ; The flow control.
    .if TOS_VERSION < $104
    tst.w [Frame::FLOW_CONTROL,a7]
    bmi FlowDone
    move.b [Frame::FLOW_CONTROL + 1,a7],[SerialPort::FLOW_CONTROL,a0]
    .if TOS_VERSION >= $102
    move.b [SerialPort::FLOW_CONTROL,a0],d0
    beq FlowDone
    and.b #~FLOW_RTS & $FF,d0
    beq FlowDone
    move.b #FLOW_XON,[SerialPort::FLOW_CONTROL,a0]
    .endif
    .else
    move.w [Frame::FLOW_CONTROL,a7],d0
    .if TOS_VERSION >= $106
    cmp.w #FLOW_XON | FLOW_RTS,d0
    bhi FlowDone
    bne HasFlow
    moveq #FLOW_XON,d0
    .else
    cmp.w #$FFFF,d0
    beq FlowDone
    move.b d0,[SerialPort::FLOW_CONTROL,a0]
    beq HasFlow
    and.b #~FLOW_RTS & $FF,d0
    beq HasFlow
    move.b #FLOW_XON,d0
    .endif
    HasFlow:
    move.b d0,[SerialPort::FLOW_CONTROL,a0]
    .endif
    .if TOS_VERSION < $102
    moveq #0,d0
    moveq #0,d2
    .endif
    FlowDone:
    tst.w [Frame::SPEED,a7]
    bmi SpeedDone

    ; The speed: the receiver and the sender are off while timer D changes.
    moveq #0,d0
    move.b d0,[MfpRegister::RECEIVER,a1]
    move.b d0,[MfpRegister::SENDER,a1]
    SetSerialSpeed:
    move.w [Frame::SPEED,a7],d1
    .if TOS_VERSION >= $104
    move.w d1,[SerialSpeed]
    .endif
    lea [SpeedControls],a2
    move.b [0,a2,d1.w],d0
    lea [SpeedCounts],a2
    move.b [0,a2,d1.w],d2
    move.l d0,d1
    moveq #TIMER_D,d0
    bsr.w SetTimer
    moveq #1,d0
    move.b d0,[MfpRegister::RECEIVER,a1]
    move.b d0,[MfpRegister::SENDER,a1]

    ; The MFP's registers.
    SpeedDone:
    tst.w [Frame::CONTROL,a7]
    bmi ControlDone
    move.b [Frame::CONTROL_LOW,a7],[MfpRegister::SERIAL_CONTROL,a1]
    ControlDone:
    tst.w [Frame::RECEIVER,a7]
    bmi ReceiverDone
    move.b [Frame::RECEIVER_LOW,a7],[MfpRegister::RECEIVER,a1]
    ReceiverDone:
    tst.w [Frame::SENDER,a7]
    bmi SenderDone
    move.b [Frame::SENDER_LOW,a7],[MfpRegister::SENDER,a1]
    SenderDone:
    tst.w [Frame::SYNC,a7]
    bmi Done
    move.b [Frame::SYNC_LOW,a7],[MfpRegister::SYNC_CHARACTER,a1]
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

.if TOS_VERSION < $102

;; Goes on by one place in the serial port's input queue.
;; In: d1 = the place, a0 = <Serial>'s address
;; Out: d1 = the next
.proc NextPlace
    addq.w #1,d1
    cmp.w [SerialPort::INPUT + SerialBuffer::SIZE_BYTES,a0],d1
    bcs Done
    moveq #0,d1
    Done:
    rts
.endproc

;; Goes on by one place in the serial port's output queue.
;; In: d2 = the place, a0 = <Serial>'s address
;; Out: d2 = the next
.proc NextOutputPlace
    addq.w #1,d2
    cmp.w [SerialPort::OUTPUT + SerialBuffer::SIZE_BYTES,a0],d2
    bcs Done
    moveq #0,d2
    Done:
    rts
.endproc

.endif

;; The interrupt that the keyboard's and the MIDI port's lines share: has both looked at until neither has anything.
.proc TakeInput
    movem.l d0-d3/a0-a3/a5,-[a7]
    .if TOS_VERSION >= $104
    suba.l a5,a5
    .endif
    .if TOS_VERSION < $104
    lea [0],a5
    .endif
    Again:
    movea.l [MidiSystem,a5],a2
    jsr [a2]
    movea.l [KeyboardSystem,a5],a2
    jsr [a2]
    .if TOS_VERSION < $104
    btst #KEYBOARD_BIT,[Mfp]
    .else
    btst #KEYBOARD_BIT,[Mfp - ADDRESSES,a5]
    .endif
    beq Again
    .if TOS_VERSION < $104
    bclr #SERIAL_BIT,[MfpInServiceB]
    .else
    bclr #SERIAL_BIT,[MfpInServiceB - ADDRESSES,a5]
    .endif
    movem.l [a7]+,d0-d3/a0-a3/a5
    rte
.endproc

;; <MidiSystem>'s routine: takes a byte from the MIDI port, if there is one.
.proc LookAtMidi
    lea [Midi,a5],a0
    .if TOS_VERSION < $104
    lea [MidiControl],a1
    .else
    lea [MidiControl - ADDRESSES,a5],a1
    .endif
    movea.l [MidiErrorRoutine,a5],a2
    bra LookAtLine
.endproc

;; <KeyboardSystem>'s routine: takes a byte from the keyboard, if there is one.
.proc LookAtKeyboard
    lea [KeyQueue,a5],a0
    lea [KeyboardControl],a1
    movea.l [KeyboardErrorRoutine,a5],a2
.endproc

;; Takes a byte from a line, and goes to the line's error routine if one was lost.
;; In: a0 = the line's queue, a1 = the address of its chip, a2 = its error routine, a5 = 0
.proc LookAtLine
    move.b [SerialChip::CONTROL,a1],d2
    btst #INTERRUPTS_BIT,d2
    beq NoErrorRoutine
    btst #RECEIVED_BIT,d2
    beq NoByte
    movem.l d2/a0-a2,-[a7]
    bsr TakeLineByte
    movem.l [a7]+,d2/a0-a2
    NoByte:
    andi.b #LOST_BYTE,d2
    beq NoErrorRoutine
    move.b [SerialChip::DATA,a1],d0
    jmp [a2]
.endproc

;; The routine for a lost byte that does nothing.
.proc NoErrorRoutine
    rts
.endproc

;; Takes a byte from the keyboard's or the MIDI port's line.
;; In: a0 = the line's queue, a1 = the address of its chip, a5 = 0
.proc TakeLineByte
    move.b [SerialChip::DATA,a1],d0
    cmpa.l #KeyQueue,a0
    bne.w PassMidiByte

    ; The byte belongs to a report, or starts one, or is a key.
    tst.b [ReportKind,a5]
    bne TakeReportByte
    cmpi.b #STATUS_REPORT,d0
    bcs.w TakeKey
    subi.b #STATUS_REPORT,d0
    andi.l #$FF,d0
    lea [ReportKinds],a3
    move.b [0,a3,d0.w],[ReportKind,a5]
    lea [ReportLengths],a3
    move.b [0,a3,d0.w],[ReportLeft,a5]

    ; A mouse report's or joystick report's first byte also belongs to the report.
    addi.w #STATUS_REPORT,d0
    cmpi.b #MOUSE_REPORT,d0
    blt NotMouse
    cmpi.b #LAST_MOUSE_REPORT,d0
    bgt NotMouse
    move.b d0,[MouseReport,a5]
    rts
    NotMouse:
    cmpi.b #JOYSTICKS_REPORT,d0
    blt Done
    move.b d0,[JoystickReport,a5]
    Done:
    rts
.endproc

;; The kinds of the reports, from <STATUS_REPORT> on.
ReportKinds:
    .byte $01, $02, $03, $03, $03, $03, $04, $05, $06, $07

;; Their lengths, without the first byte.
ReportLengths:
    .byte $07, $05, $02, $02, $02, $02, $06, $02, $01, $01

;; Puts a byte in the report that it belongs to, and goes to the report's routine after the last. A fault: the entry in
;; <Reports> of the report of both joysticks ends a byte too soon, so that its two bytes go to the places of the first
;; byte and joystick 0.
;; In: d0 = the byte, a5 = 0
.proc TakeReportByte
    cmpi.b #ONE_JOYSTICK,[ReportKind,a5]
    bcc.w TakeJoystickByte

    ; The kind's entry in <Reports>: 12 bytes.
    lea [Reports],a2
    moveq #0,d2
    move.b [ReportKind,a5],d2
    subq.b #1,d2
    asl.w #1,d2
    add.b [ReportKind,a5],d2
    subq.b #1,d2
    asl.w #2,d2
    movea.l [0,a2,d2.w],a0
    movea.l [ReportBytes::END,a2,d2.w],a1

    ; The place: the report's end, less what is to come.
    movea.l [ReportBytes::ROUTINE,a2,d2.w],a2
    movea.l [a2],a2
    moveq #0,d2
    move.b [ReportLeft,a5],d2
    suba.l d2,a1
    move.b d0,[a1]
    subq.b #1,[ReportLeft,a5]
    tst.b [ReportLeft,a5]
    bne Done
    CallRoutine:
    move.l a0,-[a7]
    jsr [a2]
    addq.w #4,a7
    clr.b [ReportKind,a5]
    Done:
    rts
.endproc

;; The kinds of reports, from 1 on, each as <ReportBytes> describes: the report, its end, and the address that has its
;; routine.
Reports:
    Long StatusReport
    Long StatusReport + 7
    Long StatusRoutine

    Long AbsoluteMouseReport
    Long AbsoluteMouseReport + 5
    Long MouseRoutine

    Long MouseReport
    Long MouseReport + 3
    Long MouseRoutine

    Long TimeReport
    Long TimeReport + 6
    Long TimeRoutine

    Long JoystickReport
    Long JoystickReport + 2
    Long JoystickRoutine

;; Takes the byte of a report of one joystick, which goes to that joystick's place.
;; In: d0 = the byte, a5 = 0
.proc TakeJoystickByte
    move.l #JoystickReport + 1,d1
    add.b [ReportKind,a5],d1
    subq.b #ONE_JOYSTICK,d1
    movea.l d1,a2
    move.b d0,[a2]
    movea.l [JoystickRoutine,a5],a2
    lea [JoystickReport,a5],a0
    bra TakeReportByte::CallRoutine
.endproc
