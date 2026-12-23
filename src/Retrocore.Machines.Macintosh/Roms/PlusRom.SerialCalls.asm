; retrocore: style=strict
;; Macintosh Plus and SE ROMs: the serial drivers' calls and interrupts ($41BA06-$41BF37 and $431F34-$4324A1)
;;
;; A character that comes goes to the read that waits, or into the port's buffer. The output sends a character with each
;; interrupt that says that the last one is gone. When the buffer gets full, the port stops the other computer, with the
;; character XOff or the line DTR, if the program wants that, and in the same way the other's XOff or its line at CTS
;; stops the output.

;; Of <SerialVariable::SETTING>, the bits with the rate.
RATE_MASK = $03FF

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
    ;; Sets the rate, a word, and gets the one that it really is.
    RATE = 13
    ;; Sets eight bytes from <SerialVariable::XOFF_STOPS_OUTPUT> on.
    HANDSHAKE_WITH_DTR = 14
    ;; Sets <SerialVariable::KEEP_DTR>.
    OPTIONS = 16
    ;; Turns DTR on, and off.
    DTR_ON = 17
    DTR_OFF = 18
    ;; Sets a character for those with wrong parity. A right one that is the same loses its top bit.
    PARITY_CHARACTER = 19
    ;; Sets that, and what a right one that is the same becomes.
    PARITY_CHARACTERS = 20
    ;; Stops the output, as if XOff had come, and lets it go on.
    STOP_OUTPUT = 21
    START_OUTPUT = 22
    ;; Sends XOn if XOff was sent last, and in any case.
    SEND_XON_AGAIN = 23
    SEND_XON = 24
    ;; Sends XOff if XOn was sent last, and in any case.
    SEND_XOFF_AGAIN = 25
    SEND_XOFF = 26
    ;; Resets the SCC's channel.
    RESET_CHANNEL = 27
.endenum

;; The code of the status call for the number of characters in the buffer.
;; Also: SerGetBuf (INSIDEMAC3)
SERIAL_COUNT = 2

;; The code of the status call for the six bytes from <SerialVariable::ERRORS> on.
;; Also: SerStatus (INSIDEMAC3)
SERIAL_STATUS = 8

;; The bits of <SerialVariable::STOPPED>.
STOPPED_BY_DTR_BIT = 6
STOPPED_BY_XOFF_BIT = 7

;; About the SCC's clock, 3.672 MHz, by twice the 16 clocks of a bit: a rate is this by the generator's value and 2.
SERIAL_CLOCK = 114709

;; The bit of the SCC's register 5 for a break.
SCC_BREAK_BIT = 4

;; Of the SCC's register 5, set to turn the line DTR on.
SCC_DTR_BIT = 7
.if SE_ROM

;; Of the SCC's register 5, set to let the channel send.
SCC_SENDS_BIT = 3
.endif

;; The SCC's command that ends the interrupt for a character that is sent.
SCC_NOTHING_TO_SEND = $28

;; Of <SCC_BYTE_STATUS>: the errors of a character, and the bit for the parity.
CHARACTER_ERRORS = $70
PARITY_ERROR_BIT = 4

;; When the line CTS changes so many times in a tick, it is a clock, and its interrupts are turned off.
MOST_CTS_CHANGES = 80

;; The event for a driver.
;; Also: ioDrvrEvt (INSIDEMAC3)
SERIAL_EVENT = 11

;; The result of a read that an error has ended.
ERROR_CHARACTER = -89

;; The result of a read that a break has ended.
ERROR_BREAK = -90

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
    .if SE_ROM
    pea [Go,pc]
    move.l [BeforeSerialCallVector].w,-[a7]
    rts
    Go:
    .endif
    move.w [IoParam::TRAP,a0],-[a7]
    move.l a1,-[a7]
    move sr,-[a7]
    ori #INTERRUPTS_HELD,sr
    lea [IoParam::CONTROL_CODE,a0],a0
    moveq #ERROR_STATUS,d0
    move.l a2,d1
    .if SE_ROM
    ble.w ControlSerialB::End
    .else
    ble ControlSerialB::End
    .endif
    move.w [a0]+,d1
    subq.w #SERIAL_COUNT,d1
    bne NotCount
    bsr.w GetPlaces
    bsr.w CountCharacters
    clr.w [a0]+
    move.w d0,[a0]
    bra ControlSerialB::NoError
    NotCount:
    subq.w #SERIAL_STATUS - SERIAL_COUNT,d1
    bne ControlSerialB::End
    move.w [SerialVariable::ERRORS,a2],[a0]+
    clr.b [SerialVariable::ERRORS,a2]
    move.l [SerialVariable::READING,a2],[a0]+
    bra ControlSerialB::NoError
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
    .if SE_ROM
    pea [Go,pc]
    move.l [BeforeSerialCallVector].w,-[a7]
    rts
    Go:
    .endif
    move.w [IoParam::TRAP,a0],-[a7]
    move.l a1,-[a7]
    move sr,-[a7]
    ori #INTERRUPTS_HELD,sr
    lea [IoParam::CONTROL_CODE,a0],a0
    move.w [a0]+,d1
    subq.w #CONTROL_KILL,d1
    bne NotKill

    ; Forgets the read and the write that wait, and the characters in the buffer.
    move.l a2,d2
    ble Killed
    clr.w [SerialVariable::READING,a2]
    clr.l [SerialVariable::IN,a2]
    Killed:
    move [a7]+,sr
    addq.w #6,a7
    rts
    NotKill:
    move.l a2,d2
    ble Failed
    lea [SerialRoutines,pc],a1
    subq.w #SerialControl::RESET - CONTROL_KILL,d1
    bmi Failed
    cmpi.w #SerialControl::RESET_CHANNEL - SerialControl::RESET,d1
    bhi Failed
    add.w d1,d1
    move.w [0,a1,d1.w],d1
    .if SE_ROM
    move.b [SerialVariable::SENDER,a2],d0
    .else
    move.b [SerialVariable::SENDER_DTR_ON,a2],d0
    .endif
    jsr [0,a1,d1.w]
    NoError:
    moveq #0,d0
    End:
    move [a7]+,sr
    movea.l [a7]+,a1
    btst #IMMEDIATE_BIT,[a7]+
    beq Finish
    rts
    Finish:
    move.l [JIODone].w,-[a7]
    rts
    NoSuchCall:
    addq.w #4,a7
    Failed:
    moveq #ERROR_CONTROL,d0
    bra End
.endproc

;; The routines for <SerialControl>, as offsets from here. Each gets the call's parameters in A0, <SerialVariable> in
;; A2, and in D0 <SerialVariable::SENDER_DTR_ON>, or in the Macintosh SE <SerialVariable::SENDER>. There is none for 15.
SerialRoutines:
    .dbyt ResetPort - SerialRoutines, SetBuffer - SerialRoutines, SetHandshake - SerialRoutines
    .if SE_ROM
    .dbyt TurnDtrOn::Set - SerialRoutines, StartBreak - SerialRoutines, SetRate - SerialRoutines
    .else
    .dbyt WriteSender - SerialRoutines, StartBreak - SerialRoutines, SetRate - SerialRoutines
    .endif
    .dbyt SetHandshakeWithDtr - SerialRoutines
    .dbyt (ControlSerialB::NoSuchCall - SerialRoutines) & $FFFF, SetKeepDtr - SerialRoutines
    .dbyt TurnDtrOn - SerialRoutines, TurnDtrOff - SerialRoutines, SetParityCharacter - SerialRoutines
    .dbyt SetParityCharacters - SerialRoutines, StopOutput - SerialRoutines, StartOutput - SerialRoutines
    .dbyt SendXOnAgain - SerialRoutines, SendXOn - SerialRoutines, ModemReceived::SendXOffAgain - SerialRoutines
    .dbyt SendXOff - SerialRoutines, ResetChannel - SerialRoutines

;; Sets the port, if it isn't set in this way already: <SerialControl::RESET>.
.proc ResetPort
    move.w [a0]+,d4
    cmp.w [SerialVariable::SETTING,a2],d4
    beq SetBuffer::Done
    bra.w OpenSerialB::Set
.endproc

;; Gives the input a buffer, and empties it: <SerialControl::BUFFER>.
.proc SetBuffer
    clr.l [SerialVariable::IN,a2]
    movea.l [a0]+,a4
    move.w [a0],d1
    bne Set

    ;; Sets the port's own buffer.
    ;; In: a2 = <SerialVariable>
    ;; Out: d1 = changed, a3-a4 = changed
    UseOwn:
    lea [SerialVariable::OWN_BUFFER,a2],a4
    moveq #SERIAL_BUFFER_BYTES,d1
    Set:
    lea [SerialVariable::BUFFER,a2],a3
    move.l a4,[a3]+
    move.w d1,[a3]+
    lsr.w #2,d1 ; Both limits are a quarter of it.
    move.w d1,[a3]+
    move.w d1,[a3]+
    Done:
    rts
.endproc

;; Sets how the characters are held up: <SerialControl::HANDSHAKE_WITH_DTR>.
.proc SetHandshakeWithDtr
    move.b [7,a0],-[a7]
    bra SetHandshake::Set
.endproc

;; Sets how the characters are held up, but for DTR: <SerialControl::HANDSHAKE>.
.proc SetHandshake
    move.b [SerialVariable::TURNS_DTR_OFF,a2],-[a7]
    Set:
    tst.b [SerialVariable::XOFF_STOPS_OUTPUT,a2]
    bne NoXOff
    clr.b [SerialVariable::XOFF_CAME,a2]
    NoXOff:
    move.l [a0]+,[SerialVariable::XOFF_STOPS_OUTPUT,a2]
    move.w [a0]+,[SerialVariable::ERRORS_THAT_END,a2]
    move.b [a0]+,d0
    move.b d0,[SerialVariable::SENDS_XOFF,a2]
    move.b d0,[SerialVariable::PROGRAM_SENDS_XOFF,a2]
    bne MayStop
    bsr.w SendXOnAgain

    ; The output may go on now, and DTR comes on again if the buffer doesn't use it any more.
    MayStop:
    bsr.w StartOutput::GoOn
    move.b [a7]+,d0
    cmp.b [SerialVariable::TURNS_DTR_OFF,a2],d0
    beq Done
    move.b d0,[SerialVariable::TURNS_DTR_OFF,a2]
    beq TurnDtrOn
    Done:
    rts
.endproc

;; Sets <SerialVariable::KEEP_DTR>: <SerialControl::OPTIONS>.
.proc SetKeepDtr
    move.b [a0],[SerialVariable::KEEP_DTR,a2]
    rts
.endproc

;; Turns DTR off: <SerialControl::DTR_OFF>.
.proc TurnDtrOff
    .if SE_ROM
    bclr #SCC_DTR_BIT,[SerialVariable::SENDER,a2]
    .else
    move.b [SerialVariable::SENDER_DTR_OFF,a2],d0
    .endif
    bset #STOPPED_BY_DTR_BIT,[SerialVariable::STOPPED,a2]
    bra TurnDtrOn::Set
.endproc

;; Turns DTR on: <SerialControl::DTR_ON>.
.proc TurnDtrOn
    .if SE_ROM
    bset #7,[SerialVariable::SENDER,a2]
    .else
    move.b [SerialVariable::SENDER_DTR_ON,a2],d0
    .endif
    bclr #STOPPED_BY_DTR_BIT,[SerialVariable::STOPPED,a2]
    Set:
    .if SE_ROM
    move.b [SerialVariable::SENDER,a2],d0
    .else
    move.b d0,[SerialVariable::SENDER,a2]
    .endif
    bra WriteSender
.endproc

;; Starts a break when all is sent: <SerialControl::START_BREAK>.
.proc StartBreak
    move [4,a7],sr ; With the interrupts as the caller had them.
    bsr.w WaitUntilSent
    ori #INTERRUPTS_HELD,sr
    .if SE_ROM
    move.b [SerialVariable::SENDER,a2],d0
    .endif
    bset #SCC_BREAK_BIT,d0
.endproc

;; Writes <SCC_SENDER>: also <SerialControl::END_BREAK> in the Macintosh Plus.
;; In: d0 = the value, a byte, a2 = <SerialVariable>
;; Out: d1, a3 = changed
.proc WriteSender
    moveq #SCC_SENDER,d1

    ;; Writes a register of the port's channel.
    ;; In: d1 = its number, a byte, d0 = the value, a byte, a2 = <SerialVariable>
    ;; Out: a3 = the channel, for writing
    Register:
    bsr.w WritePrinter::CanSend
    move.b d1,[a3]
    .if SE_ROM = 0
    move.l [a7],[a7] ; Gives the SCC time.
    .endif
    move.b d0,[a3]
    rts
.endproc

;; Sets the nearest rate to the one that the program wants, and gives it that: <SerialControl::RATE>.
.proc SetRate
    move.l #SERIAL_CLOCK,d2
    move.l d2,d3
    moveq #0,d0
    move.w [a0],d0

    ; Half the rate is added, so that the result is rounded.
    move.l d0,d1
    lsr.w #1,d1
    add.l d1,d2
    divu d0,d2
    move.w d2,d1
    subq.w #2,d2
    .if SE_ROM
    divu d1,d3
    move.w d3,[a0]
    move.w #RATE_MASK,d0
    cmp.w d0,d2
    bls InSetting
    clr.w [SerialVariable::SETTING,a2]
    bra SetIt
    InSetting:
    and.w [SerialVariable::SETTING,a2],d0
    cmp.w d0,d2
    beq Done
    andi.w #~RATE_MASK & $FFFF,[SerialVariable::SETTING,a2]
    or.w d2,[SerialVariable::SETTING,a2]
    SetIt:
    .endif
    move.b d2,[SerialVariable::RATE_LOW,a2]
    lsr.w #8,d2
    move.b d2,[SerialVariable::RATE_HIGH,a2]
    .if SE_ROM
    bsr.w SetSerialPort
    Done:
    rts
    .else
    divu d1,d3
    move.w d3,[a0]
    clr.w [SerialVariable::SETTING,a2]
    bra.w SetSerialPort
    .endif
.endproc

;; Stops the output: <SerialControl::STOP_OUTPUT>.
.proc StopOutput
    st [SerialVariable::XOFF_CAME,a2]
    rts
.endproc

;; Sends XOn: <SerialControl::SEND_XON>.
.proc SendXOn
    bclr #STOPPED_BY_XOFF_BIT,[SerialVariable::STOPPED,a2]
    move.b [SerialVariable::PROGRAM_SENDS_XOFF,a2],[SerialVariable::SENDS_XOFF,a2]
    move.b [SerialVariable::XON,a2],d0
    Send:
    bra.w SendXOnAgain::SendNow
.endproc

;; Sends XOff, and lets the buffer send no XOn: <SerialControl::SEND_XOFF>.
.proc SendXOff
    bset #STOPPED_BY_XOFF_BIT,[SerialVariable::STOPPED,a2]
    clr.b [SerialVariable::SENDS_XOFF,a2]
    move.b [SerialVariable::XOFF,a2],d0
    bra SendXOn::Send
.endproc

;; Resets the SCC's channel: <SerialControl::RESET_CHANNEL>.
.proc ResetChannel
    move.b [SerialVariable::RESET,a2],d0
    moveq #SCC_ALL,d1
    .if SE_ROM
    bra.w WriteSender::Register
    .else
    bra WriteSender::Register
    .endif
.endproc

;; Sets both characters: <SerialControl::PARITY_CHARACTERS>.
.proc SetParityCharacters
    move.w [a0],[SerialVariable::PARITY_CHARACTER,a2]
    rts
.endproc

;; Sets the character for a wrong parity: <SerialControl::PARITY_CHARACTER>.
.proc SetParityCharacter
    move.b [a0],[SerialVariable::PARITY_CHARACTER,a2]
    move.b [a0],[SerialVariable::OTHER_CHARACTER,a2]
    bclr #7,[SerialVariable::OTHER_CHARACTER,a2]
    rts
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
    st [SerialVariable::WRITING,a2]
    bsr IsHeld
    bne Wait

    ;; Sends the next character, if the SCC can take it, and finishes the write after the last one.
    ;; In: a1 = the driver's <DeviceEntry>, a2 = <SerialVariable>, (a7) = the status register, for the return
    SendNext:
    bsr CanSend
    beq Wait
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
    Wait:
    moveq #0,d0
    move [a7]+,sr
    rts
    AllSent:
    clr.b [SerialVariable::WRITING,a2]
    move [a7]+,sr

    ;; Finishes the driver's call without an error.
    Finish:
    moveq #0,d0
    bra.w ControlSerialB::Finish

    ;; Checks whether the SCC can take a character.
    ;; In: a2 = <SerialVariable>
    ;; Out: zero = set if it can't, a3 = the port's channel, for writing
    ;; Keeps: d0-d7, a0-a2, a4-a7
    CanSend:
    movea.l [SCCRd].w,a3
    adda.w [SerialVariable::CHANNEL,a2],a3
    tst.b [a3] ; Makes the next write one for a register's number.
    move.w [a7],[a7] ; Gives the SCC time.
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
    bra.w WritePrinter::SendNext
    NothingToSend:
    move.b #SCC_NOTHING_TO_SEND,[a1]
    rts
.endproc

;; Lets the output go on: <SerialControl::START_OUTPUT>.
.proc StartOutput
    clr.b [SerialVariable::XOFF_CAME,a2]

    ;; Goes on with the write, if nothing stops the output any more.
    ;; In: a2 = <SerialVariable>
    ;; Out: d0-d2, a0-a1, a3 = changed
    GoOn:
    bsr WritePrinter::IsHeld
    bne Done
    tst.b [SerialVariable::WRITING,a2]
    bne ModemSent::SendNext
    Done:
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
    moveq #ERROR_READ,d0
    move.l a2,d1
    ble.w ControlSerialB::Finish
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
    bra CheckIt

    ;; Lets the other computer send again if there is enough room in the buffer.
    ;; In: a2 = <SerialVariable>
    ;; Out: d0 = 0, a long, d1-d3, a3 = changed
    CheckBuffer:
    move sr,-[a7]
    ori #INTERRUPTS_HELD,sr
    CheckIt:
    tst.w [SerialVariable::SENDS_XOFF,a2] ; Also <SerialVariable::TURNS_DTR_OFF>.
    beq NoChange
    bsr GetPlaces
    bsr CountCharacters
    cmp.w [SerialVariable::START_AT,a2],d0
    bhi NoChange
    bsr LetOtherSend
    NoChange:
    moveq #0,d0
    move [a7]+,sr
    rts
.endproc

;; Gives a read its next character, by <JStash>.
;; In: a1 = the input's <DeviceEntry>, d0 = the character, a byte
;; Out: d0 = negative after the last one, with the flags for it, a word
.proc GiveCharacter
    move.l [JStash].w,-[a7]
    Done:
    rts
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
    bcc Done
    add.w d3,d0
    Done:
    rts
.endproc

;; Lets the other computer send again, if it was stopped.
;; In: a2 = <SerialVariable>
;; Out: d0-d1, a3 = changed
.proc LetOtherSend
    tst.b [SerialVariable::TURNS_DTR_OFF,a2]
    beq CheckXOff
    bclr #STOPPED_BY_DTR_BIT,[SerialVariable::STOPPED,a2]
    beq CheckXOff
    bsr.w TurnDtrOn
    CheckXOff:
    tst.b [SerialVariable::SENDS_XOFF,a2]
    beq GiveCharacter::Done
.endproc

;; Sends XOn if XOff was sent last: <SerialControl::SEND_XON_AGAIN>.
;; In: a2 = <SerialVariable>
;; Out: d0, a3 = changed
.proc SendXOnAgain
    bclr #STOPPED_BY_XOFF_BIT,[SerialVariable::STOPPED,a2]
    beq GiveCharacter::Done
    move.b [SerialVariable::XON,a2],d0

    ;; Sends XOn or XOff, or neither if the other one still waits to be sent.
    ;; In: d0 = the character, a byte, a2 = <SerialVariable>
    Send:
    tst.b [SerialVariable::TO_SEND,a2]
    beq SendNow
    Sent:
    clr.b [SerialVariable::TO_SEND,a2]
    Done:
    rts

    ;; Sends a character before the others, as soon as the SCC can take it.
    ;; In: d0 = the character, a byte, a2 = <SerialVariable>
    SendNow:
    move.b d0,[SerialVariable::TO_SEND,a2]
    bsr.w WritePrinter::CanSend
    beq Done
    move.b d0,[SCC_DATA,a3]
    bra Sent
.endproc

;; The routine at <DiskHook>: takes the characters that the drivers for the disks and for AppleTalk have read from the
;; modem port while they held the interrupts off. They are on the stack, the first one highest, a word each.
;; In: a5 = the VIA's port A, a6 = the modem port's data, PolledBytesEnd = the end of the characters
;; Out: a7 = <PolledBytesEnd>, d0-d3, a0-a4 = changed
.proc GiveModemCharacters
    movea.l [PolledBytesEnd].w,a4
    move.l [a7]+,[ModemReturn].w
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
    move.l [ModemReturn].w,-[a7]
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
    and.b [SerialVariable::CHARACTER_MASK,a2],d0
    move.b [SerialVariable::PARITY_CHARACTER,a2],d1
    beq Replaced
    cmp.b d1,d0
    bne Replaced
    move.b [SerialVariable::OTHER_CHARACTER,a2],d0
    Replaced:
    tst.b [SerialVariable::XOFF_STOPS_OUTPUT,a2]
    beq Keep
    cmp.b [SerialVariable::XON,a2],d0
    beq.w StartOutput
    cmp.b [SerialVariable::XOFF,a2],d0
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
    bra Done

    ; Stops the other computer if there isn't much room left.
    HasRoom:
    move.w d1,[SerialVariable::IN,a2]
    tst.w [SerialVariable::SENDS_XOFF,a2]
    beq Done
    bsr.w CountCharacters
    sub.w d0,d3
    cmp.w [SerialVariable::STOP_AT,a2],d3
    bcc Done
    tst.b [SerialVariable::TURNS_DTR_OFF,a2]
    beq SendXOffAgain
    bset #STOPPED_BY_DTR_BIT,[SerialVariable::STOPPED,a2]
    bne CheckRoom
    bsr.w TurnDtrOff
    tst.b [SerialVariable::SENDS_XOFF,a2]
    beq Done

    ;; Sends XOff if XOn was sent last: <SerialControl::SEND_XOFF_AGAIN>.
    ;; In: a2 = <SerialVariable>
    ;; Out: d0, a3 = changed
    SendXOffAgain:
    bset #STOPPED_BY_XOFF_BIT,[SerialVariable::STOPPED,a2]
    bne Done
    move.b [SerialVariable::XOFF,a2],d0
    bsr.w SendXOnAgain::Send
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
    and.b [SerialVariable::CHARACTER_MASK,a2],d0
    move.b [SerialVariable::ERRORS_THAT_END,a2],d2
    and.b d1,d2
    move.b #SCC_FORGET_ERRORS,[a1]
    and.b d3,d2
    bne EndsRead
    move.b [SerialVariable::PARITY_CHARACTER,a2],d3
    beq Keep
    cmp.b d0,d3
    bne NotSame
    move.b [SerialVariable::OTHER_CHARACTER,a2],d0
    NotSame:
    btst #PARITY_ERROR_BIT,d1
    beq Keep
    move.b d3,d0
    Keep:
    bra.w ModemReceived::Keep
    EndsRead:
    tst.b [SerialVariable::READING,a2]
    beq ModemReceived::Done
    moveq #ERROR_CHARACTER,d0

    ;; Finishes the read that waits.
    ;; In: d0 = the result, a word, a2 = <SerialVariable>, a3 = the input's <DeviceEntry>
    FailRead:
    movea.l a3,a1
    clr.b [SerialVariable::READING,a2]
    bra.w ControlSerialB::Finish
.endproc

;; Channel B's routine for its lines, but for DCD, the mouse's in the Macintosh Plus.
;; In: d0 = the lines, a byte, d1 = which have changed, a byte, a0-a1 = the SCC's channel
.proc PrinterLinesChanged
    lea [ABusVars].w,a3
    bra ModemLinesChanged::Changed
.endproc

;; Channel A's routine for its lines, but for DCD, the mouse's in the Macintosh Plus.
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
    cmpi.w #MOST_CTS_CHANGES,[SerialVariable::CHANGES,a2]
    bcs NotClock
    .if SE_ROM
    moveq #SCC_ABORT - 256,d0
    .else
    moveq #(SCC_ABORT | SCC_CARRIER_DETECT) - 256,d0
    .endif
    moveq #SCC_STATUS_INTERRUPTS,d1
    bsr.w WriteSender::Register
    NotClock:
    move.l [Ticks].w,d2
    cmp.l [SerialVariable::CHANGES_TICK,a2],d2
    beq SameTick
    move.l d2,[SerialVariable::CHANGES_TICK,a2]
    clr.w [SerialVariable::CHANGES,a2]
    SameTick:
    addq.w #1,[SerialVariable::CHANGES,a2]
    bra.w StartOutput::GoOn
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
