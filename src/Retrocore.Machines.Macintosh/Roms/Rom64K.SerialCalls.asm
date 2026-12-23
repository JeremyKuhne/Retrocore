; retrocore: style=strict
;; Macintosh 64K ROM: the serial drivers' calls and interrupts ($402706-$402AAF)
;;
;; A character that comes goes to the read that waits, or into the port's buffer. The output sends a character with each
;; interrupt that says that the last one is gone. When the program wants that, the port stops the other computer with
;; the character XOff, and in the same way the other's XOff or its line at CTS stops the output.

;; The codes of the drivers' control calls, from the first one on.
.enum SerialControl
    ;; Sets the port: the setting's word.
    ;; Also: SerReset (INSIDEMAC3)
    RESET = 8
    ;; Gives the input a buffer: its address, and its size, a word, or 0 for the driver's own.
    ;; Also: SerSetBuf (INSIDEMAC3)
    BUFFER = 9
    ;; Sets seven bytes from <SerialVariable::XOFF_STOPS_OUTPUT> on.
    ;; Also: SerHShake (INSIDEMAC3)
    HANDSHAKE = 10
    ;; Ends a break.
    ;; Also: SerClrBrk (INSIDEMAC3)
    END_BREAK = 11
    ;; Starts a break: the line stays as it is between a character's start and its end.
    ;; Also: SerSetBrk (INSIDEMAC3)
    START_BREAK = 12
.endenum

;; The code of the status call for the number of characters in the buffer.
;; Also: SerGetBuf (INSIDEMAC3)
SERIAL_COUNT = 2

;; The code of the status call for the six bytes from <SerialVariable::ERRORS> on.
;; Also: SerStatus (INSIDEMAC3)
SERIAL_STATUS = 8

STOPPED_BY_XOFF_BIT = 7

;; The bit of the SCC's register 5 for a break.
SCC_BREAK_BIT = 4

;; The SCC's command that ends the interrupt for a character that is sent.
SCC_NOTHING_TO_SEND = $28

;; Of <SCC_BYTE_STATUS>: the errors of a character.
CHARACTER_ERRORS = $70

;; The event for a driver.
;; Also: ioDrvrEvt (INSIDEMAC3)
SERIAL_EVENT = 11

;; The result of a read that an error has ended.
ERROR_CHARACTER = -89

;; The result of a read that a break has ended.
ERROR_BREAK = -90

;; The bit of an SCC control register's read that is set when the next character can be written.
SCC_SEND_READY_BIT = 2

;; How far an SCC channel's data register is from its control register.
;; Also: bData (INSIDEMAC3)
SCC_DATA = 4

;; The SCC's register that says how a character was received, and its command that forgets the errors.
SCC_BYTE_STATUS = 1
SCC_FORGET_ERRORS = $30

;; Closes the driver .AOut: sets the modem port back, and gives it free.
;; In: a1 = the driver's <DeviceEntry>
;; Out: d0 = 0, d1-d2, a0, a2-a5 = changed
.proc CloseSerialA
    clr.l [DiskHook].w
    lea [Lvl2DT + 16].w,a4
    lea [ExtStsDT + 8].w,a5
    movea.l [PortAVariables].w,a2
    bra CloseSerialB::Close
.endproc

;; Closes the driver .BOut in the same way.
;; In: a1 = the driver's <DeviceEntry>
;; Out: d0 = 0, d1-d2, a0, a2-a5 = changed
.proc CloseSerialB
    lea [Lvl2DT].w,a4
    lea [ExtStsDT].w,a5
    movea.l [ABusVars].w,a2
    Close:
    lea [ClosedSettings,pc],a3
    moveq #CloseSerialA - ClosedSettings,d1
    bsr SetSerialPort::Write

    ; Gives the port's four interrupts a routine that does nothing.
    lea [CloseInput,pc],a3
    move.l a3,[a4]
    move.l a3,[a5]
    addq.l #8,a4
    move.l a3,[a4]+
    move.l a3,[a4]
    movea.l [DeviceEntry::STORAGE,a1],a0
    Trap DisposHandle
    clr.l [DeviceEntry::STORAGE,a1]
    clr.l [a2]
.endproc

;; Closes the drivers .AIn and .BIn: does nothing. It is also what a closed port's interrupts call.
;; Keeps: d0-d7, a0-a7
.proc CloseInput
    rts
.endproc

;; The status calls of .AIn and .AOut: <SERIAL_COUNT> and <SERIAL_STATUS>.
;; In: a0 = the parameter block, a1 = the driver's <DeviceEntry>
.proc SerialAStatus
    movea.l [PortAVariables].w,a2
    bra SerialBStatus::Answer
.endproc

;; The status calls of .BIn and .BOut, as <SerialAStatus>.
;; In: a0 = the parameter block, a1 = the driver's <DeviceEntry>
.proc SerialBStatus
    movea.l [ABusVars].w,a2
    Answer:
    lea [IoParam::CONTROL_CODE,a0],a0
    moveq #ERROR_STATUS,d0
    moveq #SERIAL_COUNT,d1
    sub.w [a0]+,d1
    bne NotCount
    bsr.w GetPlaces
    bsr.w CountCharacters
    clr.w [a0]+
    move.w d0,[a0]
    bra NoError
    NotCount:
    addq.w #SERIAL_STATUS - SERIAL_COUNT,d1
    bne End
    move.w [SerialVariable::ERRORS,a2],[a0]+
    clr.b [SerialVariable::ERRORS,a2]
    move.l [SerialVariable::READING,a2],[a0]+
    NoError:
    moveq #0,d0

    ;; Ends a call, with <JIODone>.
    ;; In: d0 = the result, a word, a1 = the driver's <DeviceEntry>
    End:
    move.l [JIODone].w,-[a7]
    rts
.endproc

;; The control calls of .AIn and .AOut, <SerialControl>.
;; In: a0 = the parameter block, a1 = the driver's <DeviceEntry>
.proc ControlSerialA
    movea.l [PortAVariables].w,a2
    bra ControlSerialB::Start
.endproc

;; The control calls of .BIn and .BOut, as <ControlSerialA>.
;; In: a0 = the parameter block, a1 = the driver's <DeviceEntry>
.proc ControlSerialB
    movea.l [ABusVars].w,a2
    Start:
    lea [IoParam::CONTROL_CODE,a0],a0
    move.w [a0]+,d1
    subq.w #CONTROL_KILL,d1
    bne NotKill

    ; Forgets the read and the write that wait, and the characters in the buffer.
    clr.w [SerialVariable::READING,a2]
    clr.l [SerialVariable::IN,a2]
    rts
    NotKill:
    subq.w #SerialControl::RESET - CONTROL_KILL,d1
    bne NotReset

    ; Sets the port, if it isn't set in this way already.
    move.w [a0]+,d4
    cmp.w [SerialVariable::SETTING,a2],d4
    beq Done
    bsr.w OpenSerialB::Set
    Done:
    moveq #0,d0
    EndCall:
    bra SerialBStatus::End
    NotReset:
    subq.w #1,d1
    bne NotBuffer
    pea [Done,pc]

    ; Gives the input a buffer, and empties it. The size of 0 is for the driver's own.
    clr.l [SerialVariable::IN,a2]
    movea.l [a0]+,a4
    move.w [a0],d1
    bne SetBuffer

    ;; Sets the port's own buffer.
    ;; In: a2 = <SerialVariable>
    ;; Out: d1 = changed, a3-a4 = changed
    UseOwn:
    lea [SerialVariable::OWN_BUFFER,a2],a4
    moveq #SERIAL_BUFFER_BYTES,d1
    SetBuffer:
    lea [SerialVariable::BUFFER,a2],a3
    move.l a4,[a3]+
    move.w d1,[a3]+
    lsr.w #2,d1 ; Both limits are a quarter of it.
    move.w d1,[a3]+
    move.w d1,[a3]+
    rts
    NotBuffer:
    subq.w #1,d1
    bne NotHandshake
    adda.w #SerialVariable::XOFF_STOPS_OUTPUT,a2
    move.l [a0]+,[a2]+
    move.w [a0]+,[a2]+
    move.b [a0]+,[a2]
    bra Done

    ; Ends or starts a break.
    NotHandshake:
    move.b [SerialVariable::SENDER,a2],d0
    subq.w #1,d1
    beq WriteSender
    bset #SCC_BREAK_BIT,d0
    subq.w #1,d1
    bne Unknown
    WriteSender:
    bsr WritePrinter::CanSend
    move.b #SCC_SENDER,[a3]
    move.l [a7],[a7] ; Gives the SCC time.
    move.b d0,[a3]
    bra Done
    Unknown:
    moveq #ERROR_CONTROL,d0
    End:
    bra EndCall
.endproc

;; Writes to the modem port. The first character is sent here, and the others by <ModemSent>.
;; In: a1 = the driver's <DeviceEntry>
.proc WriteModem
    movea.l [PortAVariables].w,a2
    bra WritePrinter::Start
.endproc

;; Writes to the printer port, as <WriteModem>.
;; In: a1 = the driver's <DeviceEntry>
.proc WritePrinter
    movea.l [ABusVars].w,a2
    Start:
    move sr,-[a7]
    ori #INTERRUPTS_HELD,sr
    bsr IsHeld
    bne GoesOn

    ;; Sends the next character, if the SCC can take it, and finishes the write after the last one.
    ;; In: a1 = the driver's <DeviceEntry>, a2 = <SerialVariable>, (a7) = the status register, for the return
    Send:
    bsr CanSend
    beq GoesOn
    move.b [SerialVariable::TO_SEND,a2],d0 ; XOn or XOff goes first.
    clr.b [SerialVariable::TO_SEND,a2]
    andi.w #$00FF,d0
    bne HasCharacter
    movea.l [JFetch].w,a0 ; The word's top bit is set for the last one.
    jsr [a0]
    HasCharacter:
    move.b d0,[SCC_DATA,a3]
    tst.w d0
    bmi AllSent
    GoesOn:
    st [SerialVariable::WRITING,a2]
    moveq #0,d0
    rte
    AllSent:
    clr.b [SerialVariable::WRITING,a2]
    move [a7]+,sr

    ;; Finishes the driver's call without an error.
    Finish:
    moveq #0,d0
    bra ControlSerialB::End

    ;; Checks whether the SCC can take a character.
    ;; In: a2 = <SerialVariable>
    ;; Out: zero = set if it can't, a3 = the port's channel, for writing
    ;; Keeps: d0-d7, a0-a2, a4-a7
    CanSend:
    movea.l [SCCRd].w,a3
    adda.w [SerialVariable::CHANNEL,a2],a3
    btst #SCC_SEND_READY_BIT,[a3]
    adda.l #SccWriteBase - SccReadBase,a3
    rts

    ;; Checks whether something stops the output.
    ;; In: a2 = <SerialVariable>
    ;; Out: d0 = 0 if not, or 1, with the flags for it, a long
    ;; Keeps: d1-d7, a0-a7
    IsHeld:
    tst.b [SerialVariable::XOFF_STOPS_OUTPUT,a2]
    beq CheckCts
    tst.b [SerialVariable::XOFF_CAME,a2]
    bne Held
    CheckCts:
    tst.b [SerialVariable::CTS_STOPS_OUTPUT,a2]
    beq NotHeld
    tst.b [SerialVariable::CTS_OFF,a2]
    beq NotHeld
    Held:
    moveq #1,d0
    rts
    NotHeld:
    moveq #0,d0
    rts
.endproc

;; Channel B's routine for a character that is sent: sends the next one.
;; In: a0-a1 = the SCC's channel
.proc PrinterSent
    movea.l [ABusVars].w,a2
    bra ModemSent::Sent
.endproc

;; Channel A's routine for a character that is sent, as <PrinterSent>.
;; In: a0-a1 = the SCC's channel
.proc ModemSent
    movea.l [PortAVariables].w,a2
    Sent:
    tst.b [SerialVariable::TO_SEND,a2]
    bne SendNext
    tst.b [SerialVariable::WRITING,a2]
    beq NothingToSend
    bsr WritePrinter::IsHeld
    bne NothingToSend
    SendNext:
    movea.l [a2],a1 ; The output's driver.
    move sr,-[a7]
    bra.w WritePrinter::Send
    NothingToSend:
    move.b #SCC_NOTHING_TO_SEND,[a1]
    rts
.endproc

;; Lets the output go on, as when the other computer has sent an XOn.
.proc StartOutput
    clr.b [SerialVariable::XOFF_CAME,a2]

    ;; Goes on with the write, if there is one.
    ;; In: a2 = <SerialVariable>
    GoOn:
    tst.b [SerialVariable::WRITING,a2]
    bne ModemSent::SendNext
    rts
.endproc

;; Reads from the modem port: takes what is in the buffer. If that isn't enough, <ModemReceived> goes on.
;; In: a1 = the driver's <DeviceEntry>
.proc ReadModem
    movea.l [PortAVariables].w,a2
    bra ReadPrinter::Start
.endproc

;; Reads from the printer port, as <ReadModem>.
;; In: a1 = the driver's <DeviceEntry>
.proc ReadPrinter
    movea.l [ABusVars].w,a2
    Start:
    bsr GetPlaces
    NextCharacter:
    move sr,-[a7]
    ori #INTERRUPTS_HELD,sr
    cmp.w [SerialVariable::IN,a2],d2
    beq Empty
    move.b [0,a3,d2.w],d0
    addq.w #1,d2
    cmp.w d3,d2
    bne NotAtEnd
    moveq #0,d2
    NotAtEnd:
    move.w d2,[SerialVariable::OUT,a2]
    bsr GiveCharacter
    move [a7]+,sr
    tst.w d0
    bpl NextCharacter
    bsr CheckBuffer
    bra.w WritePrinter::Finish
    Empty:
    st [SerialVariable::READING,a2]
    bra CheckNow

    ;; Sends XOn if XOff was sent last and there is room in the buffer again.
    ;; In: a2 = <SerialVariable>
    ;; Out: d0 = 0, a long, d1-d3, a0, a3 = changed
    CheckBuffer:
    move sr,-[a7]
    ori #INTERRUPTS_HELD,sr
    CheckNow:
    tst.b [SerialVariable::SENDS_XOFF,a2]
    beq Checked
    bsr GetPlaces
    bsr CountCharacters
    cmp.w [SerialVariable::START_AT,a2],d0
    bhi Checked
    bclr #STOPPED_BY_XOFF_BIT,[SerialVariable::STOPPED,a2]
    beq Checked
    move.b [SerialVariable::XON,a2],d0
    bsr SendFirst
    Checked:
    moveq #0,d0
    rte
.endproc

;; Gives a read its next character, by <JStash>.
;; In: a1 = the input's <DeviceEntry>, d0 = the character, a byte
;; Out: d0 = negative after the last one, with the flags for it, a word
.proc GiveCharacter
    move.l [JStash].w,-[a7]
    rts
.endproc

;; Sends XOn or XOff before the other characters, as soon as the SCC can take it, or neither if the other one still
;; waits to be sent.
;; In: d0 = the character, a byte, a2 = <SerialVariable>
;; Out: a0, a3 = changed
.proc SendFirst
    lea [SerialVariable::TO_SEND,a2],a0
    tst.b [a0]
    beq SendNow
    Sent:
    clr.b [a0]
    Return:
    rts
    SendNow:
    move.b d0,[a0]
    bsr.w WritePrinter::CanSend
    beq Return
    move.b d0,[SCC_DATA,a3]
    bra Sent
.endproc

;; Gets where the buffer's characters are.
;; In: a2 = <SerialVariable>
;; Out: a3 = the buffer, d3 = its size, a word, d1 = <SerialVariable::IN>, a word, d2 = <SerialVariable::OUT>, a word
;; Keeps: d0, d4-d7, a0-a2, a4-a7
.proc GetPlaces
    movea.l [SerialVariable::BUFFER,a2],a3
    move.w [SerialVariable::BUFFER_SIZE,a2],d3
    movem.w [SerialVariable::IN,a2],d1-d2
    rts
.endproc

;; Counts the characters in the buffer.
;; In: d1-d3 = as <GetPlaces> gives them
;; Out: d0 = how many, a word
;; Keeps: d1-d7, a0-a7
.proc CountCharacters
    move.w d1,d0
    sub.w d2,d0
    bcc.w Done
    add.w d3,d0
    Done:
    rts
.endproc

;; The routine at <DiskHook>: takes the characters that the disk's driver has read from the modem port while it held
;; the interrupts off. They are on the stack, the first one highest, a word each.
;; In: a5 = the VIA's port A, a6 = the modem port's data, PolledBytesEnd = the end of the characters
;; Out: a7 = <PolledBytesEnd>, d0-d3, a0-a4 = changed
.proc GiveModemCharacters
    movea.l [PolledBytesEnd].w,a4
    move.l [a7]+,[DiskResume].w
    NextWaiting:
    tst.b [a5] ; Is there another one yet?
    bmi NoneWaiting
    move.b [a6],-[a7]
    bra NextWaiting
    NoneWaiting:
    cmpa.l a7,a4
    beq Done
    subq.w #2,a4
    move.b [a4],d0
    lea [PortAVariables].w,a3
    lea [SccReadBase + SCC_CHANNEL_A],a0
    lea [SccWriteBase + SCC_CHANNEL_A],a1
    bsr ModemReceived::Take
    bra NextWaiting
    Done:
    movea.l [PolledBytesEnd].w,a7
    move.l [DiskResume].w,-[a7]
    rts
.endproc

;; Channel B's routine for a character that comes.
;; In: a0-a1 = the SCC's channel
.proc PrinterReceived
    lea [ABusVars].w,a3
    bra ModemReceived::Received
.endproc

;; Channel A's routine for a character that comes.
;; In: a0-a1 = the SCC's channel
.proc ModemReceived
    lea [PortAVariables].w,a3
    Received:
    move.b [SCC_DATA,a0],d0

    ;; Takes a character: XOn and XOff, for a read that waits, or for the buffer. A3 becomes the input's <DeviceEntry>.
    ;; In: d0 = the character, a byte, a3 = <PortAVariables>, or <ABusVars> for the printer port
    ;; Out: d0-d3, a0-a3 = changed
    Take:
    movea.l [a3]+,a2
    movea.l [a3],a3
    tst.b [SerialVariable::XOFF_STOPS_OUTPUT,a2]
    beq Keep

    ; The other computer's XOn and XOff count with any parity bit.
    moveq #$7F,d1
    and.b d0,d1
    cmp.b [SerialVariable::XON,a2],d1
    beq.w StartOutput
    cmp.b [SerialVariable::XOFF,a2],d1
    bne Keep
    st [SerialVariable::XOFF_CAME,a2]
    bra Done
    Keep:
    tst.b [SerialVariable::READING,a2]
    beq Store
    movea.l a3,a1
    bsr.w GiveCharacter
    bpl Done
    clr.b [SerialVariable::READING,a2]
    bra.w WritePrinter::Finish
    Store:
    bsr.w GetPlaces
    move.b d0,[0,a3,d1.w]
    addq.w #1,d1
    cmp.w d3,d1
    bne CheckRoom
    moveq #0,d1
    CheckRoom:
    cmp.w d2,d1
    bne HasRoom
    bset #0,[SerialVariable::ERRORS,a2]
    rts

    ; Stops the other computer. This compares the characters in the buffer, and not the room that D3 has, with the least
    ; room that may be left. So it sends XOff while there are only a few characters, and not when the buffer gets full.
    HasRoom:
    move.w d1,[SerialVariable::IN,a2]
    tst.b [SerialVariable::SENDS_XOFF,a2]
    beq Done
    bsr.w CountCharacters
    sub.w d0,d3
    cmp.w [SerialVariable::STOP_AT,a2],d0
    bcc Done
    bset #STOPPED_BY_XOFF_BIT,[SerialVariable::STOPPED,a2]
    bne Done
    move.b [SerialVariable::XOFF,a2],d0
    bsr.w SendFirst
    Done:
    rts
.endproc

;; Channel B's routine for a character with an error.
;; In: a0-a1 = the SCC's channel
.proc PrinterError
    lea [ABusVars].w,a3
    bra ModemError::Error
.endproc

;; Channel A's routine for a character with an error.
;; In: a0-a1 = the SCC's channel
.proc ModemError
    lea [PortAVariables].w,a3
    Error:
    move.b #SCC_BYTE_STATUS,[a1]
    movea.l [a3]+,a2
    movea.l [a3],a3
    move.b [a0],d1
    moveq #CHARACTER_ERRORS,d3
    and.b d3,d1
    or.b d1,[SerialVariable::ERRORS,a2]
    move.b [SCC_DATA,a0],d0
    move.b [SerialVariable::ERRORS_THAT_END,a2],d2

    ; With EOR, the character is kept only if its errors are just those that the program wants to end a read, and any
    ; others end it.
    eor.b d1,d2
    move.b #SCC_FORGET_ERRORS,[a1]
    and.b d3,d2
    beq.w ModemReceived::Keep
    tst.b [SerialVariable::READING,a2]
    beq ModemReceived::Done
    moveq #ERROR_CHARACTER,d0

    ;; Finishes the read that waits.
    ;; In: d0 = the result, a word, a2 = <SerialVariable>, a3 = the input's <DeviceEntry>
    FailRead:
    movea.l a3,a1
    clr.b [SerialVariable::READING,a2]
    bra.w SerialBStatus::End
.endproc

;; Channel B's routine for its lines, but for the mouse's.
;; In: d0 = the lines, a byte, d1 = which have changed, a byte, a0-a1 = the SCC's channel
.proc PrinterLinesChanged
    lea [ABusVars].w,a3
    bra ModemLinesChanged::Changed
.endproc

;; Channel A's routine for its lines, but for the mouse's.
;; In: d0 = the lines, a byte, d1 = which have changed, a byte, a0-a1 = the SCC's channel
.proc ModemLinesChanged
    lea [PortAVariables].w,a3
    Changed:
    movea.l [a3]+,a2
    movea.l [a3],a3
    move.b d1,d2
    and.b [SerialVariable::LINES_WITH_EVENTS,a2],d2
    beq NoEvent
    movem.l d0/a0,-[a7]
    movea.w #SERIAL_EVENT,a0
    asl.w #8,d0
    move.b d1,d0
    swap d0
    move.w [DeviceEntry::REFERENCE,a3],d0
    Trap PostEvent
    movem.l [a7]+,d0/a0
    NoEvent:
    tst.b d1
    bmi Break
    lsl.b #2,d0 ; CTS becomes the sign.
    smi [SerialVariable::CTS_OFF,a2]
    bpl.w StartOutput::GoOn
    rts
    Break:
    tst.b d0
    bmi Starts
    move.b [SCC_DATA,a0],d0 ; A break's end leaves a character.
    rts
    Starts:
    moveq #ERROR_BREAK,d0
    tst.b [SerialVariable::READING,a2]
    bne ModemError::FailRead
    rts
.endproc
