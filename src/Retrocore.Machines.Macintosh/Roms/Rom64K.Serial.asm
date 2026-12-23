; retrocore: style=strict
;; Macintosh 64K ROM: opening the serial drivers ($402552-$402705)
;;
;; The drivers .AIn, .AOut, .BIn and .BOut: input and output for the modem port, the SCC's channel A, and for the
;; printer port, channel B. The output's driver makes the variables of the port, and sets the SCC. What they do with
;; calls and characters is in Rom64K.SerialCalls.asm.
;;
;; *Inside Macintosh*, Volumes II (INSIDEMAC2) and III (INSIDEMAC3), has the calls.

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
    ;; XOn or XOff, when it couldn't be sent yet, or 0.
    TO_SEND = $17
    ;; What <SerialAStatus> gives. The errors since the last time: $01 when the buffer was full, $10 for the parity, $20
    ;; when the SCC lost characters, and $40 for a character without its end.
    ;; Also: ssCumErrs (INSIDEMAC3)
    ERRORS = $18
    ;; Set while the other computer has been stopped by XOff: bit 7.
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
    SENDER = $28
    INTERRUPTS = $29
    ;; What the port is set to, as <SerialControl::RESET> gets it: a word.
    ;; Also: serConfig (INSIDEMAC3)
    SETTING = $2A
    ;; Where in the buffer the next character goes, and where the next one is read: words.
    IN = $2C
    OUT = $2E
    ;; The buffer that is used if the program has none.
    OWN_BUFFER = $30
    ;; How many bytes the variables have.
    SIZE = $70
.endenum

;; How many bytes <SerialVariable::OWN_BUFFER> has.
SERIAL_BUFFER_BYTES = 64

;; The value of a register in <SerialSettings> that says that the real one is in <SerialVariable>.
VARIABLE_VALUE = $FF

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

;; The SCC's register for how a channel receives, and the one for how it sends.
SCC_RECEIVER = 3
SCC_SENDER = 5

;; The SCC's register that has the clock's settings.
SCC_CLOCK = 14

;; The SCC's command that sets back the check sum of what a channel receives. The port doesn't use one:
;; <SCC_RESET_STATUS>, which a later version of the drivers has here, would forget the lines' changes.
SCC_RESET_CHECKSUM = $40

;; Writes an SCC register's setting for <SetSerialPort>.
;; Parameters:
;;   register = the register's number
;;   value = what to write to it
.macro SccPair register, value
    .byte value, register
.endmacro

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
;; Keeps: d0-d7, a0-a7
.proc OpenModemInput
    move.l a1,[PortAInput].w
    rts
.endproc

;; Opens the driver .BIn, as <OpenModemInput> does .AIn.
;; In: a1 = the driver's <DeviceEntry>
;; Keeps: d0-d7, a0-a7
.proc OpenPrinterInput
    move.l a1,[PortBInput].w
    rts
.endproc

;; Opens the driver .AOut: makes the modem port's variables, sets the port as <SPPortA> says, and takes its interrupts.
;; In: a1 = the driver's <DeviceEntry>
;; Out: d0 = 0, d1-d4, a0, a2-a6 = changed
.proc OpenSerialA
    moveq #8,d0 ; the routines of channel A, after two of channel B
    lea [PortAVariables].w,a2
    lea [ModemSent,pc],a3
    lea [ModemLinesChanged,pc],a4
    lea [ModemReceived,pc],a5
    lea [ModemError,pc],a6
    moveq #SCC_CHANNEL_A,d1
    moveq #$F7 - 256,d2 ; all its interrupts, and the line to the VIA for a character
    moveq #$80 - 256,d3 ; resets channel A
    move.w [SPPortA].w,d4
    bsr OpenSerialB::MakeVariables
    pea [GiveModemCharacters,pc]
    move.l [a7]+,[DiskHook].w
    rts
.endproc

;; Opens the driver .BOut, as <OpenSerialA> does .AOut, with <SPPortB>.
;; In: a1 = the driver's <DeviceEntry>
;; Out: d0 = 0, d1-d4, a0, a2-a6 = changed
.proc OpenSerialB
    moveq #0,d0
    lea [ABusVars].w,a2
    lea [PrinterSent,pc],a3
    lea [PrinterLinesChanged,pc],a4
    lea [PrinterReceived,pc],a5
    lea [PrinterError,pc],a6
    moveq #0,d1
    moveq #$17,d2 ; its interrupts
    moveq #$40,d3 ; resets channel B
    move.w [SPPortB].w,d4

    ; <ExtStsDT> has two routines for each channel, the serial driver's and then the mouse's, and
    ; <Lvl2DT> four, of which the second calls one of these.
    MakeVariables:
    lea [ExtStsDT].w,a0
    move.l a4,[0,a0,d0.w]
    lea [Lvl2DT].w,a0
    add.w d0,d0
    move.l a3,[0,a0,d0.w]
    movem.l a5-a6,[8,a0,d0.w]
    moveq #SerialVariable::SIZE,d0
    Trap NewHandle, IN_SYSTEM | CLEAR

    ; The variables are locked, and their address is kept.
    bset #LOCKED_BIT,[a0]
    move.l a0,[DeviceEntry::STORAGE,a1]
    move.l [a0],[a2]
    movea.l [a0],a2

    ; The variables start as 0, but for these.
    movea.l a2,a3
    move.l a1,[a3]+
    move.w d1,[a3]+
    bsr.w ControlSerialB::UseOwn
    st [SerialVariable::CTS_STOPS_OUTPUT,a2]
    st [SerialVariable::ERRORS_THAT_END,a2]
    move.b d3,[SerialVariable::RESET,a2]
    move.b d2,[SerialVariable::INTERRUPTS,a2]

    ;; Sets the port.
    ;; In: a2 = <SerialVariable>, d4 = the setting, a word
    ;; Out: d0 = 0, d1-d3, a3-a4 = changed
    Set:
    move.w d4,[SerialVariable::SETTING,a2]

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
    and.b [a3],d1
    move.b d1,[SerialVariable::FIRST_INTERRUPTS,a2]
    bsr SetSerialPort
    moveq #0,d0
    rts
.endproc

;; How the SCC's registers come from a port's setting, from <SerialVariable::FRAME> on.
SettingParts:
    SettingPart 4, $0F, $40  ; register 4: stop bits and parity, and a clock of 16 times the bits' rate
    SettingPart 0, 0, 0      ; register 1: no interrupts yet
    SettingPart 12, $C0, 0   ; register 3: the bits of a character
    SettingPart 11, $60, $02 ; register 5: the same, and RTS on
    SettingPart 0, $FF, 0    ; register 12: the rate's low byte
    SettingPart 8, $03, 0    ; register 13: its high byte
    SettingPart 12, $C0, $01 ; register 3: also receives
    SettingPart 11, $60, $0A ; register 5: also sends

;; What the SCC gets when a port is set.
SerialSettings:
    NextSetting SCC_ALL
    NextSetting 4
    NextSetting SCC_INTERRUPTS
    SccPair SCC_VECTOR, 0
    NextSetting SCC_RECEIVER
    NextSetting SCC_SENDER
    SccPair SCC_ALL, SCC_INTERRUPTS_OFF
    SccPair 11, $50 ; receives and sends by the bit rate generator
    NextSetting 12
    NextSetting 13
    NextSetting SCC_RECEIVER
    NextSetting SCC_SENDER
    SccPair SCC_CLOCK, 1 ; the bit rate generator on
    SccPair SCC_STATUS_INTERRUPTS, $A8 ; for a break, CTS and the mouse's DCD
    SccPair 0, SCC_RESET_CHECKSUM
    SccPair 0, SCC_RESET_CHECKSUM
    NextSetting SCC_INTERRUPTS
    SccPair SCC_ALL, SCC_INTERRUPTS_ON

;; Sets the SCC's channel from <SerialVariable>, and checks the line CTS.
;; In: a2 = <SerialVariable>
;; Out: d0-d2, a3 = changed
;; Keeps: d3-d7, a0-a2, a4-a7
.proc SetSerialPort
    lea [SerialSettings,pc],a3
    moveq #SetSerialPort - SerialSettings,d1

    ;; Writes settings to the SCC's channel, those of <NextSetting> with values from <SerialVariable::RESET> on.
    ;; In: a2 = <SerialVariable>, a3 = the settings, d1 = how many bytes, a word
    ;; Out: d0-d2, a3 = changed
    Write:
    move sr,-[a7]
    movem.l a0-a2,-[a7]
    move.w [SerialVariable::CHANNEL,a2],d2
    movem.l [SCCRd].w,a0-a1
    adda.w d2,a0
    adda.w d2,a1
    ori #INTERRUPTS_HELD,sr
    move.b [a0],d2 ; Makes the next write one for a register's number.
    lea [SerialVariable::RESET,a2],a2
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
    move.l [a7],[a7] ; Gives the SCC time.
    move.b d0,[a1]
    subq.w #2,d1
    bgt NextRegister
    move.b [a0],d2
    lsl.b #2,d2 ; CTS becomes the sign.
    movem.l [a7]+,a0-a2
    smi [SerialVariable::CTS_OFF,a2]
    rte
.endproc

;; What the SCC gets when a port is closed: only the mouse's interrupts.
ClosedSettings:
    NextSetting SCC_ALL
    SccPair SCC_STATUS_INTERRUPTS, SCC_CARRIER_DETECT
    SccPair 0, SCC_RESET_CHECKSUM
    SccPair 0, SCC_RESET_CHECKSUM
    SccPair SCC_INTERRUPTS, 1 ; for the lines
