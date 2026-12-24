; retrocore: style=strict
;; Macintosh Plus and SE ROMs: opening and closing the serial drivers ($41B6C8-$41BA05 and $431BA6-$431F33)
;;
;; The drivers .AIn, .AOut, .BIn and .BOut, resource 'SERD' 0, version 2, or 3 in the Macintosh SE: input and output for
;; the modem port, the SCC's channel A, and for the printer port, channel B. The output's driver makes the variables of
;; the port, and sets the SCC. What they do with calls and characters is in PlusRom.SerialCalls.asm.
;;
;; *Inside Macintosh*, Volumes II (INSIDEMAC2) and III (INSIDEMAC3), has the calls, and Volume IV (INSIDEMAC4) those
;; that are new here.

;; The variables of a serial port, as offsets.
.enum SerialVariable
    ;; The <DeviceEntry> of the output's driver.
    OUTPUT = 0
    ;; How far the SCC's channel is from <SCCRd> and <SCCWr>: a word.
    CHANNEL = 4
    ;; The buffer for the characters that come, and how many bytes it has: a word.
    BUFFER = 6
    BUFFER_SIZE = $A
    ;; The other computer can send again with this many characters in the buffer or fewer, and must stop when there is
    ;; room for less than the second: words.
    START_AT = $C
    STOP_AT = $E
    ;; What holds up the characters, as the program has set it with <SerialControl::HANDSHAKE>. Whether the other
    ;; computer's XOff stops the output: a byte.
    ;; Also: shFXOn (INSIDEMAC3)
    XOFF_STOPS_OUTPUT = $10
    ;; Whether the line CTS stops the output.
    ;; Also: shFCTS (INSIDEMAC3)
    CTS_STOPS_OUTPUT = $11
    ;; The two characters.
    ;; Also: shXOn (INSIDEMAC3)
    XON = $12
    ;; Also: shXOff (INSIDEMAC3)
    XOFF = $13
    ;; The errors that end a read, bits like those of <SerialVariable::ERRORS>.
    ;; Also: shErrs (INSIDEMAC3)
    ERRORS_THAT_END = $14
    ;; The lines whose change makes an event: $20 for CTS, and $80 for a break.
    ;; Also: shEvts (INSIDEMAC3)
    LINES_WITH_EVENTS = $15
    ;; Whether a full buffer sends XOff.
    ;; Also: shFinX (INSIDEMAC3)
    SENDS_XOFF = $16
    ;; Whether a full buffer turns DTR off.
    ;; Also: shDTR (INSIDEMAC4)
    TURNS_DTR_OFF = $17
    ;; What <SerialAStatus> gives. The errors since the last time: $01 when the buffer was full, $10 for the parity, $20
    ;; when the SCC lost characters, and $40 for a character without its end.
    ;; Also: ssCumErrs (INSIDEMAC3)
    ERRORS = $18
    ;; How the other computer has been stopped: $80 by XOff, and $40 by DTR.
    ;; Also: ssXOffSent (INSIDEMAC3)
    STOPPED = $19
    ;; Whether a read waits for characters.
    ;; Also: ssRdPend (INSIDEMAC3)
    READING = $1A
    ;; Whether a write has more to send.
    ;; Also: ssWrPend (INSIDEMAC3)
    WRITING = $1B
    ;; Whether the line CTS is off.
    ;; Also: ssCTSHold (INSIDEMAC3)
    CTS_OFF = $1C
    ;; Whether an XOff has come.
    ;; Also: ssXOffHold (INSIDEMAC3)
    XOFF_CAME = $1D
    ;; The SCC's register 5 now, and for DTR off.
    SENDER = $1E
    SENDER_DTR_OFF = $1F
    ;; The value of the SCC's register 9 that resets the channel.
    RESET = $20
    ;; Values for the SCC's registers in the order of <SerialSettings>: 4, 1, 3 and 5 while the port is set, then 12 and
    ;; 13, the bits' rate, 3 and 5 for the port in use, and 1.
    FRAME = $21
    FIRST_INTERRUPTS = $22
    FIRST_RECEIVER = $23
    FIRST_SENDER = $24
    RATE_LOW = $25
    RATE_HIGH = $26
    RECEIVER = $27
    SENDER_DTR_ON = $28
    INTERRUPTS = $29
    ;; What the port is set to, as <SerialControl::RESET> gets it, or 0 for a rate of <SerialControl::RATE>, in
    ;; the Macintosh SE only for one so low that its divisor is too large for the setting's bits: a word.
    ;; Also: serConfig (INSIDEMAC3)
    SETTING = $2A
    ;; Where in the buffer the next character goes, and where the next one is read: words.
    IN = $2C
    OUT = $2E
    ;; The buffer that is used if the program has none.
    OWN_BUFFER = $30
    ;; How many times the line CTS has changed in the tick at <SerialVariable::CHANGES_TICK>: a word.
    CHANGES = $70
    CHANGES_TICK = $72
    ;; XOn or XOff, when it couldn't be sent yet, or 0.
    TO_SEND = $76
    ;; The bits of a character.
    CHARACTER_MASK = $77
    ;; The character for one with a wrong parity, or 0 for none, and what a right one that is the same becomes.
    PARITY_CHARACTER = $78
    OTHER_CHARACTER = $79
    ;; What the program has set <SerialVariable::SENDS_XOFF> to.
    PROGRAM_SENDS_XOFF = $7A
    ;; Its top bit is set to leave DTR as it is when the driver is closed, or in the Macintosh SE as it was when the
    ;; port was set last.
    KEEP_DTR = $7B
    ;; The interrupt routines before the driver was opened: for the lines, a character sent, a character received, and
    ;; an error.
    SAVED_ROUTINES = $7C
    ;; How many bytes the variables have.
    SIZE = $8C
.endenum

;; How many bytes <SerialVariable::OWN_BUFFER> has.
SERIAL_BUFFER_BYTES = 64

;; The bits of a port's setting that say how many stop bits there are, and those for the bits of a character.
STOP_BITS_MASK = $C000
CHARACTER_BITS_MASK = $0C00

;; The setting for a port that has none: 9,600 bits a second, 8 bits, no parity, 2 stop bits.
FIRST_SETTING = $CC0A

;; The value of a register in <SerialSettings> that says that the real one is in <SerialVariable>.
VARIABLE_VALUE = $FF

;; The version of the serial drivers, which goes into their <DeviceEntry>s.
SERIAL_VERSION = 2 + SE_ROM * 1

;; The first of the drivers' reference numbers: .AIn. The others follow downward.
SERIAL_REFERENCE = -6

;; What the input's drivers take, and the output's.
INPUT_TAKES = RomDriver::READS | RomDriver::CONTROLS | RomDriver::ANSWERS
OUTPUT_TAKES = RomDriver::WRITES | RomDriver::CONTROLS | RomDriver::ANSWERS

;; The SCC's register that turns on a channel's interrupts, and the one that has them for the whole SCC, with two values
;; for it.
SCC_INTERRUPTS = 1
SCC_ALL = 9
SCC_INTERRUPTS_OFF = $02
SCC_INTERRUPTS_ON = $0A

;; Writes a setting for <SetSerialPort>, whose value is the next one in <SerialVariable>.
;; Parameters:
;;   register = the SCC's register
.macro NextSetting register
    .byte register, VARIABLE_VALUE
.endmacro

;; Writes a line for <SettingParts>: how a register's value comes from the port's setting.
;; Parameters:
;;   turn = by how many bits the setting is turned left
;;   mask = the bits of it that are taken
;;   more = the bits that are added
.macro SettingPart turn, mask, more
    .byte turn, mask, more
.endmacro

    .if SE_ROM
    RomBlock 5, SerialDrivers, AtpDriver
    .else
    RomBlock 5, SerialDrivers, MenuDefinition
    .endif

;; The drivers for the serial ports, from their resource on. It starts with a branch to the routine that installs them.
.proc SerialDrivers
    bra Install
    .dbyt 0
    .byte "SERD"
    .dbyt 0, SERIAL_VERSION
    Install:
    pea [PrinterOutput,pc]
    pea [PrinterInput,pc]
    pea [ModemOutput,pc]
    pea [ModemInput,pc]
    moveq #SERIAL_REFERENCE,d3
    NextDriver:
    move.w d3,d0
    Trap DrvrInstall, IN_SYSTEM | 1 << RETURNS_A0_BIT
    .if SE_ROM
    Trap HLock
    .else
    bset #7,[a0] ; Locks the entry.
    .endif
    movea.l [a0],a0
    movea.l [a7]+,a1
    move.l a1,[a0]+
    move.w [a1],[a0]+
    move.w #SERIAL_VERSION,[a0]
    subq.w #1,d3
    cmpi.w #SERIAL_REFERENCE - 3,d3
    bge NextDriver
    rts
.endproc

;; The driver .AIn, from its <DriverHeader> on.
ModemInput:
    DriverStart ModemInput, INPUT_TAKES, OpenModemInput, ReadModem, ControlSerialA, SerialAStatus, CloseInput
    .byte 4, ".AIn", " "

;; The driver .AOut, from its <DriverHeader> on.
ModemOutput:
    DriverStart ModemOutput, OUTPUT_TAKES, OpenSerialA, WriteModem, ControlSerialA, SerialAStatus, CloseSerialA
    .byte 5, ".AOut"

;; The driver .BIn, from its <DriverHeader> on.
PrinterInput:
    DriverStart PrinterInput, INPUT_TAKES, OpenPrinterInput, ReadPrinter, ControlSerialB, SerialBStatus, CloseInput
    .byte 4, ".BIn", " "

;; The driver .BOut, from its <DriverHeader> on.
PrinterOutput:
    DriverStart PrinterOutput, OUTPUT_TAKES, OpenSerialB, WritePrinter, ControlSerialB, SerialBStatus, CloseSerialB
    .byte 5, ".BOut"

;; Opens the driver .AIn. The characters come only once .AOut is open.
;; In: a1 = the driver's <DeviceEntry>
;; Out: d0 = 0, <ERROR_PORT_NOT_SET> or <ERROR_PORT_IN_USE>, a word, d1-d2 = changed
.proc OpenModemInput
    bsr TakePort
    move.l a1,[PortAInput].w
    bra OpenPrinterInput::Done
.endproc

;; Opens the driver .BIn, as <OpenModemInput> does .AIn.
;; In: a1 = the driver's <DeviceEntry>
;; Out: d0 = 0, <ERROR_PORT_NOT_SET> or <ERROR_PORT_IN_USE>, a word, d1-d2 = changed
.proc OpenPrinterInput
    bsr TakePort::TakePrinterPort
    move.l a1,[PortBInput].w
    Done:
    move.b #SERIAL_VERSION,[DeviceEntry::REQUESTS + 1,a1]
    moveq #0,d0
    rts
.endproc

;; Takes the modem port, if it is free or the serial drivers' already. If it can't, it returns to its caller's caller.
;; Out: d0 = the error, for the caller's caller, a word, d1-d2 = changed
.proc TakePort
    moveq #4,d1
    moveq #8,d2
    bra PortFound

    ;; Takes the printer port in the same way.
    TakePrinterPort:
    moveq #0,d1
    moveq #0,d2
    PortFound:
    .if SE_ROM
    pea [CheckPort,pc]
    move.l [BeforeSerialCallVector].w,-[a7]
    rts
    CheckPort:
    .endif
    move.b [SPConfig].w,d0
    lsr.b d1,d0
    andi.b #$0F,d0
    beq Usable
    subq.b #USE_SERIAL,d0
    beq Usable
    moveq #ERROR_PORT_NOT_SET,d0
    Fail:
    addq.w #4,a7
    rts

    ; Both ports' bytes, with this port's in the low one.
    Usable:
    move.w [PortAUse].w,d0
    ror.w d2,d0
    bclr #PORT_FREE_BIT,d0
    bne Free
    eori.b #USE_SERIAL,d0
    beq Done
    moveq #ERROR_PORT_IN_USE,d0
    bra Fail
    Free:
    move.b #USE_SERIAL,d0
    ror.w d2,d0
    move.w d0,[PortAUse].w
    Done:
    rts
.endproc

;; Opens the driver .AOut: makes the modem port's variables, sets the port as <SPPortA> says, and takes its interrupts.
;; In: a1 = the driver's <DeviceEntry>
;; Out: d0 = the result, d1-d4, a0, a2-a4 = changed
.proc OpenSerialA
    bsr TakePort
    lea [PortAVariables].w,a2
    pea [GiveModemCharacters,pc]
    pea [ModemError,pc]
    pea [ModemReceived,pc]
    pea [ModemSent,pc]
    pea [Lvl2DT + 16].w ; the routines of channel A
    pea [ModemLinesChanged,pc]
    pea [ExtStsDT + 8].w
    moveq #SCC_CHANNEL_A,d1
    moveq #$F7 - 256,d2 ; all its interrupts, and the line to the VIA for a character
    moveq #$82 - 256,d3 ; resets channel A
    move.w [SPPortA].w,d4
    bra OpenSerialB::MakeVariables
.endproc

;; Opens the driver .BOut, as <OpenSerialA> does .AOut, with <SPPortB>.
;; In: a1 = the driver's <DeviceEntry>
;; Out: d0 = the result, d1-d4, a0, a2-a4 = changed
.proc OpenSerialB
    bsr TakePort::TakePrinterPort
    lea [ABusVars].w,a2
    clr.l -[a7]
    pea [PrinterError,pc]
    pea [PrinterReceived,pc]
    pea [PrinterSent,pc]
    pea [Lvl2DT].w
    pea [PrinterLinesChanged,pc]
    pea [ExtStsDT].w
    moveq #0,d1 ; Channel B.
    moveq #$17,d2 ; its interrupts
    moveq #$42,d3 ; resets channel B
    move.w [SPPortB].w,d4
    MakeVariables:
    moveq #SerialVariable::SIZE / 2,d0
    add.l d0,d0
    Trap ResrvMem, IN_SYSTEM
    moveq #SerialVariable::SIZE / 2,d0
    add.l d0,d0
    Trap NewHandle, IN_SYSTEM | CLEAR
    beq Made
    adda.w #$001C,a7
    rts
    Made:
    move.l a0,[DeviceEntry::STORAGE,a1]
    move.b #SERIAL_VERSION,[DeviceEntry::REQUESTS + 1,a1]

    ; The variables are locked, and their address is kept.
    move.l [a0],[a2]
    .if SE_ROM = 0
    bset #7,[a0]
    .endif
    movea.l [a0],a2
    .if SE_ROM
    Trap HLock
    .endif
    lea [SerialVariable::SAVED_ROUTINES,a2],a3
    movea.l [a7]+,a0
    move.l [a0],[a3]+
    move.l [a7]+,[a0]
    movea.l [a7]+,a0
    move.l [a0],[a3]+
    move.l [a7]+,[a0]+
    addq.w #4,a0
    move.l [a0],[a3]+
    move.l [a7]+,[a0]+
    move.l [a0],[a3]+
    move.l [a7]+,[a0]+
    move.l [a7]+,d0
    beq NoHook
    move.l d0,[DiskHook].w

    ; The variables start as 0, but for these.
    NoHook:
    movea.l a2,a3
    move.l a1,[a3]+
    move.w d1,[a3]+
    bsr.w SetBuffer::UseOwn
    st [SerialVariable::ERRORS_THAT_END,a2]
    .if SE_ROM
    st [SerialVariable::CTS_STOPS_OUTPUT,a2]
    .endif
    move.b d3,[SerialVariable::RESET,a2]
    move.b d2,[SerialVariable::INTERRUPTS,a2]
    .if SE_ROM
    ori.b #1 << SCC_DTR_BIT,[SerialVariable::SENDER,a2]
    bra Set

    ;; The bits of a character, for 5, 7, 6 and 8 bits.
    CharacterMasks:
    .byte $1F, $7F, $3F, $FF
    .endif

    ;; Sets the port. In the Macintosh SE, DTR stays as it was.
    ;; In: a2 = <SerialVariable>, d4 = the setting, a word
    ;; Out: d0 = 0, d1-d4, a3-a4 = changed
    Set:
    .if SE_ROM
    pea [SetIt,pc]
    move.l [BeforeSerialCallVector].w,-[a7]
    rts
    SetIt:
    .endif
    move.w #STOP_BITS_MASK,d0
    and.w d4,d0
    bne HasSetting
    move.w #FIRST_SETTING,d4
    HasSetting:
    move.w #CHARACTER_BITS_MASK,d0
    and.w d4,d0
    rol.w #6,d0 ; An index of 0 to 3.
    move.b [CharacterMasks,pc,d0.w],[SerialVariable::CHARACTER_MASK,a2]

    ; The values for the SCC's registers.
    lea [SerialVariable::FRAME,a2],a3
    lea [SettingParts,pc],a4
    moveq #SerialVariable::INTERRUPTS - SerialVariable::FRAME - 1,d0
    NextPart:
    move.b [a4]+,d1
    move.w d4,d3
    rol.w d1,d3
    and.b [a4]+,d3
    or.b [a4]+,d3
    move.b d3,[a3]+
    dbf d0,NextPart
    moveq #$64,d1 ; Without those for characters and lines.
    and.b [a3]+,d1
    move.b d1,[SerialVariable::FIRST_INTERRUPTS,a2]
    move.w d4,[a3]
    .if SE_ROM
    move.b [SerialVariable::SENDER,a2],d0
    andi.b #1 << SCC_DTR_BIT,d0
    or.b d0,[SerialVariable::FIRST_SENDER,a2]
    or.b d0,[SerialVariable::SENDER_DTR_ON,a2]
    move.b [SerialVariable::SENDER_DTR_ON,a2],d0
    move.b d0,[SerialVariable::SENDER,a2]
    bclr #SCC_DTR_BIT,d0
    .else
    moveq #8,d0 ; Lets the port send.
    or.b [SerialVariable::FIRST_SENDER,a2],d0
    .endif
    move.b d0,[SerialVariable::SENDER_DTR_OFF,a2]
    .if SE_ROM = 0
    move.b [SerialVariable::SENDER_DTR_ON,a2],[SerialVariable::SENDER,a2]
    .endif
    bsr SetSerialPort
    moveq #0,d0
    rts
.endproc

.if SE_ROM = 0

;; The bits of a character, for 5, 7, 6 and 8 bits.
CharacterMasks:
    .byte $1F, $7F, $3F, $FF
.endif

;; How the SCC's registers come from a port's setting, from <SerialVariable::FRAME> on.
SettingParts:
    SettingPart 4, $0F, $40  ; register 4: stop bits and parity, and a clock of 16 times the bits' rate
    SettingPart 0, 0, 0      ; register 1: no interrupts yet
    SettingPart 12, $C0, 0   ; register 3: the bits of a character
    SettingPart 11, $60, $02 ; register 5: the same, and RTS on
    SettingPart 0, $FF, 0    ; register 12: the rate's low byte
    SettingPart 8, $03, 0    ; register 13: its high byte
    SettingPart 12, $C0, $01 ; register 3: also receives
    .if SE_ROM
    SettingPart 11, $60, $0A ; register 5: also sends; DTR comes from <SerialVariable::SENDER>
    .else
    SettingPart 11, $60, $8A ; register 5: also sends, with DTR on
    .endif

;; What the SCC gets when a port is set.
SerialSettings:
    SccPair SCC_ALL, SCC_INTERRUPTS_OFF
    NextSetting 4
    NextSetting SCC_INTERRUPTS
    NextSetting SCC_RECEIVER
    NextSetting SCC_SENDER
    SccPair SCC_VECTOR, 0
    SccPair 10, 0
    SccPair 11, $50 ; receives and sends by the bit rate generator
    NextSetting 12
    NextSetting 13
    NextSetting SCC_RECEIVER
    NextSetting SCC_SENDER
    SccPair SCC_CLOCK, 1 ; the bit rate generator on
    SccPair SCC_STATUS_INTERRUPTS, $A8 ; for a break, CTS and DCD, which has the mouse in the Macintosh Plus
    SccPair 0, SCC_RESET_STATUS
    SccPair 0, SCC_RESET_STATUS
    NextSetting SCC_INTERRUPTS
    SccPair SCC_ALL, SCC_INTERRUPTS_ON

;; Gets the addresses of the port's channel of the SCC.
;; In: a2 = <SerialVariable>
;; Out: a0 = for reading, a1 = for writing
;; Keeps: d0-d7, a2-a7
.proc GetChannel
    movem.l [SCCRd].w,a0-a1
    adda.w [SerialVariable::CHANNEL,a2],a0
    adda.w [SerialVariable::CHANNEL,a2],a1
    rts
.endproc

;; Sets the SCC's channel from <SerialVariable>, and checks the line CTS.
;; In: a2 = <SerialVariable>
;; Out: d0-d2, a3 = changed
;; Keeps: d3-d7, a0-a2, a4-a7
.proc SetSerialPort
    lea [SerialSettings,pc],a3
    moveq #GetChannel - SerialSettings,d1

    ;; Writes settings to the SCC's channel, those of <NextSetting> with values from <SerialVariable::FRAME> on.
    ;; In: a2 = <SerialVariable>, a3 = the settings, d1 = how many bytes, a word
    ;; Out: d0-d2, a3 = changed
    Write:
    .if SE_ROM
    pea [WriteIt,pc]
    move.l [BeforeSerialCallVector].w,-[a7]
    rts
    WriteIt:
    .endif
    move sr,-[a7]
    movem.l a0-a2,-[a7]
    bsr GetChannel
    ori #INTERRUPTS_HELD,sr
    move.b [a0],d2 ; Makes the next write one for a register's number.
    lea [SerialVariable::FRAME,a2],a2
    NextRegister:
    move.w [a3]+,d0
    tst.b d0
    bpl HasValue
    move.b [a2]+,d0
    ror.w #8,d0

    ; The register's number, and its value.
    HasValue:
    move.b d0,[a1]
    ror.w #8,d0
    .if SE_ROM = 0
    move.l [a7],[a7] ; Gives the SCC time.
    .endif
    move.b d0,[a1]
    subq.w #2,d1
    bgt NextRegister
    .if SE_ROM = 0
    nop
    .endif
    move.b [a0],d2
    movem.l [a7]+,a0-a2
    .if SE_ROM
    cmpa.l [PortAVariables].w,a2
    beq IsPortA
    move.b d2,[SccLinesB].w
    bra LinesKept
    IsPortA:
    move.b d2,[SccLinesA].w
    LinesKept:
    .endif
    lsl.b #2,d2 ; CTS becomes the sign.
    smi [SerialVariable::CTS_OFF,a2]
    move [a7]+,sr
    rts
.endproc

;; What the SCC gets when a port is closed: only the interrupts for DCD, the mouse's in the Macintosh Plus.
ClosedSettings:
    SccPair SCC_ALL, SCC_INTERRUPTS_OFF
    NextSetting 4
    NextSetting SCC_INTERRUPTS
    NextSetting SCC_RECEIVER
    NextSetting SCC_SENDER
    SccPair SCC_STATUS_INTERRUPTS, SCC_CARRIER_DETECT
    SccPair SCC_INTERRUPTS, 1 ; for the lines
    SccPair SCC_ALL, SCC_INTERRUPTS_ON

;; Closes the driver .AOut: sets the modem port back, and gives it free.
;; In: a1 = the driver's <DeviceEntry>
;; Out: d0 = 0, d1-d3, a0, a2-a6 = changed
.proc CloseSerialA
    clr.l [DiskHook].w
    lea [Lvl2DT + 16].w,a4
    lea [ExtStsDT + 8].w,a5
    lea [PortAVariables].w,a6
    moveq #8,d3
    bra CloseSerialB::Close
.endproc

;; Closes the driver .BOut in the same way.
;; In: a1 = the driver's <DeviceEntry>
;; Out: d0 = 0, d1-d3, a0, a2-a6 = changed
.proc CloseSerialB
    lea [Lvl2DT].w,a4
    lea [ExtStsDT].w,a5
    lea [ABusVars].w,a6
    moveq #0,d3
    Close:
    .if SE_ROM
    pea [CloseIt,pc]
    move.l [BeforeSerialCallVector].w,-[a7]
    rts
    CloseIt:
    .endif
    movea.l [a6],a2
    tst.b [SerialVariable::KEEP_DTR,a2]
    .if SE_ROM
    bmi KeepDtr
    bclr #SCC_DTR_BIT,[SerialVariable::SENDER_DTR_ON,a2]
    bclr #SCC_DTR_BIT,[SerialVariable::FIRST_SENDER,a2]
    KeepDtr:
    bclr #SCC_SENDS_BIT,[SerialVariable::SENDER_DTR_ON,a2]
    .else
    bpl DtrSet
    moveq #~8,d0 ; without sending
    and.b [SerialVariable::SENDER,a2],d0
    move.b d0,[SerialVariable::FIRST_SENDER,a2]
    .endif
    DtrSet:
    bsr WaitUntilSent
    lea [ClosedSettings,pc],a3
    moveq #CloseSerialA - ClosedSettings,d1
    bsr.w SetSerialPort::Write
    lea [SerialVariable::SAVED_ROUTINES,a2],a3
    move.l [a3]+,[a5]
    move.l [a3]+,[a4]+
    addq.l #4,a4
    move.l [a3]+,[a4]+
    move.l [a3],[a4]
    movea.l [DeviceEntry::STORAGE,a1],a0
    Trap DisposHandle
    clr.l [DeviceEntry::STORAGE,a1]
    clr.l [a6]
    move.w [PortAUse].w,d0
    ror.w d3,d0
    st d0
    ror.w d3,d0
    move.w d0,[PortAUse].w
.endproc

;; Closes the drivers .AIn and .BIn: does nothing.
;; Out: d0 = 0, a long
;; Keeps: d1-d7, a0-a7
.proc CloseInput
    moveq #0,d0
    rts
.endproc

;; Waits until the port has sent its last character, or some time.
;; In: a2 = <SerialVariable>
;; Keeps: d0-d7, a0-a7
.proc WaitUntilSent
    movem.l d0-d1/a0-a1,-[a7]
    bsr.w GetChannel
    moveq #-1,d1
    NextTurn:
    move sr,-[a7]
    ori #INTERRUPTS_HELD,sr
    move.b [a0],d0
    .if SE_ROM = 0
    move.l [a7],[a7] ; Gives the SCC time.
    .endif
    move.b #SCC_BYTE_STATUS,[a1]
    .if SE_ROM = 0
    move.l [a7],[a7] ; Gives the SCC time.
    .endif
    move.b [a0],d0
    move [a7]+,sr
    lsr.b #1,d0 ; The bit that says that all is sent.
    dbcs d1,NextTurn
    movem.l [a7]+,d0-d1/a0-a1
    rts
.endproc
