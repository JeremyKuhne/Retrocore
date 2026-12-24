; retrocore: style=strict
;; Starting a port with the Control Panel's settings ($5428-$55FF), and the serial chip's registers.

;; Starts a port as the Control Panel sets it.
;; In: X = the port's page
;; In: ExpansionRomSlot = the same
;; Keeps: X
;; Uses: A, Y
.proc StartPort
    phx
    lda l:FIRMWARE_BANK + PortChips - PORT_BASE,x
    tay
    jsr ResetMaster

    ; X is <SCC_MASTER> now, unless the network has the port, so this reads another byte than the port's flag.
    lda l:NetworkFlag,x
    bmi ReadSettings

    ;; Waits while the chip is still sending, but not when an input, a character or a break sets another bit.
    Wait:
    lda #0
    jsr ReadRegister
    cmp #SCC_UNDERRUN
    beq Wait

    ;; The stop bits and the parity make register 4. The parity's bit 0 is register 4's bit 1, and its bit 1, turned
    ;; over, is bit 0.
    ReadSettings:
    ldx #PORT_SETTING_FORMAT
    jsr ReadSetting
    and #%00000001
    sec
    rol a
    xba
    ldx #PORT_SETTING_PARITY
    jsr ReadSetting
    eor #%00000010
    lsr a
    xba
    rol a
    xba
    lsr a
    xba
    rol a
    tyx
    ora #SCC_CLOCK_16
    sta FormatControl,x

    ; The bits of a character, in registers 3 and 5.
    ldx #PORT_SETTING_FORMAT
    jsr ReadSetting
    lsr a
    and #%00000011
    tax
    lda l:FIRMWARE_BANK + ReceiveBits,x
    tyx
    sta ReceiveControl,x
    lsr a
    ora #SCC_SEND_ON | SCC_RTS
    sta TransmitControl,x
    jsr ReadBaudSetting
    plx
    phx
    jsr ProgramPort

    ; The settings that are a bit of <LineModes> each.
    lda #0
    ldx #PORT_SETTING_LAST

    ;; Adds a setting's bit when it is on. B keeps the bits while A reads the setting.
    AddSetting:
    xba
    jsr ReadSetting
    lsr a
    xba
    bcc NextSetting
    ora l:FIRMWARE_BANK + SettingModes,x

    ;; Goes on to the setting before.
    NextSetting:
    dex
    bpl AddSetting
    ply
    eor #LINE_KEEP_LINE_FEEDS
    sta LineModes,y
    and #LINE_COMMUNICATIONS
    bne StoreCharacterCode
    lda #Ascii::HT

    ;; Control-A for a modem, and Control-I for a printer.
    StoreCharacterCode:
    sta CommandCharacter,y

    ; The buffers and the DCD input.
    ldx #PORT_SETTING_BUFFER
    jsr ReadSetting
    beq CheckDcd
    lda #FLOW_BUFFERED

    ;; The DCD input's setting.
    CheckDcd:
    xba
    ldx #PORT_SETTING_DCD
    jsr ReadSetting
    lsr a
    xba
    bcc StoreFlow
    ora #FLOW_DCD

    ;; Keeps the modes, and clears the rest.
    StoreFlow:
    tyx
    sta FlowModes,x
    ldx #PORT_SETTING_LINE
    jsr ReadSetting
    tax
    lda l:FIRMWARE_BANK + LineLengths,x
    sta LineLength,y
    tyx
    stz CommandState,x
    stz LineColumn,x
    lda PortState,x
    and #STATE_BASIC
    sta PortState,x
    lda #0
    sta WantedInterrupts,x
    lda FlowModes,x
    bit #FLOW_BUFFERED
    beq Return
    phx
    jsr PrepareQueues
    jsr EnableInterrupts
    plx

    ;; Returns.
    Return:
    rts
.endproc

;; Reads one of the port's settings from the Control Panel's.
;; In: X = the setting, from the port's first
;; In: ExpansionRomSlot = the port's page
;; Out: A = its value, zero = set for 0
.proc ReadSetting
    lda ExpansionRomSlot
    lsr a
    bcc Modem
    lda Settings,x
    rts

    ;; The modem port's.
    Modem:
    lda Settings + PORT_SETTINGS,x

    ;; Returns.
    Return:
    rts
.endproc

;; Reads the Control Panel's baud rate, and keeps it for the port.
;; In: Y = the port's chip
;; Out: A = the rate, 1-15
;; Out: X = the port's chip
;; Entry:
;;   Store = keeps the rate in A
.proc ReadBaudSetting
    ldx #PORT_SETTING_BAUD
    jsr ReadSetting
    inc a

    ;; Keeps the rate.
    Store:
    tyx
    sta BaudRate,x
    rts
.endproc

;; Register 3 for the four sizes of a character: 5, 6, 7 and 8 bits.
ReceiveBits:
    .byte %00000000 | SCC_RECEIVE_ON
    .byte %10000000 | SCC_RECEIVE_ON
    .byte %01000000 | SCC_RECEIVE_ON
    .byte %11000000 | SCC_RECEIVE_ON

;; The bits of <LineModes> for the port's settings from <PORT_SETTING_KIND> on, 0 for a setting that is not one. Line
;; feeds that are left out have the bit clear: <StartPort> turns that one over.
SettingModes:
    .byte LINE_COMMUNICATIONS, 0, LINE_KEEP_LINE_FEEDS, LINE_FEED, LINE_ECHO
    .byte 0, 0, 0, 0, 0
    .byte LINE_DTR, LINE_XON

;; The line's length for its setting's values.
LineLengths:
    .byte 0, 40, 72, 80, 132

;; Sets the serial chip's register 9, unless the network has the port.
;; In: X = the port's page
;; In: Y = the port's chip
;; Uses: A, X
.proc ResetMaster
    lda l:NetworkFlag,x
    bmi ReadSetting::Return
    tyx
    lda l:FIRMWARE_BANK + MasterValues - CHIP_B,x
    ldx #SCC_MASTER
    jmp WriteRegister
.endproc

;; Gives the serial chip the port's registers, unless the network has it. Its interrupts are off afterwards.
;; In: X = the port's page
;; In: Y = the port's chip
;; Uses: A, X
.proc ProgramPort
    lda l:NetworkFlag,x
    bmi ReadSetting::Return

    ; A read makes the next byte a register's number.
    lda SccControl,y
    tyx
    lda FormatControl,x
    ldx #SCC_FORMAT
    jsr WriteRegister
    tyx
    lda #0
    ldx #SCC_INTERRUPTS
    jsr WriteRegister

    ; Stops receiving and sending while the rest changes.
    tyx
    lda ReceiveControl,x
    pha
    and #<~SCC_RECEIVE_ON
    ldx #SCC_RECEIVE
    jsr WriteRegister
    tyx
    lda TransmitControl,x
    pha
    and #<~SCC_SEND_ON
    ldx #SCC_TRANSMIT
    jsr WriteRegister
    lda #SCC_CLOCK_A
    cpy #CHIP_A
    beq SetClock
    lda #SCC_CLOCK_B

    ;; The clock, and the baud rate's count.
    SetClock:
    ldx #SCC_CLOCK_CONTROL
    jsr WriteRegister
    tyx
    lda BaudRate,x
    and #%00001111
    tax
    phx
    lda l:FIRMWARE_BANK + BaudCountsLow,x
    ldx #SCC_BAUD_LOW
    jsr WriteRegister
    plx
    lda l:FIRMWARE_BANK + BaudCountsHigh,x
    ldx #SCC_BAUD_HIGH
    jsr WriteRegister
    ldx #SCC_BAUD_CONTROL
    lda #0
    jsr WriteRegister
    ldx #SCC_BAUD_CONTROL
    lda #SCC_BAUD_ON
    jsr WriteRegister

    ; Sends and receives again, without interrupts.
    pla
    ora #SCC_SEND_ON
    ldx #SCC_TRANSMIT
    jsr WriteRegister
    pla
    ora #SCC_RECEIVE_ON
    ldx #SCC_RECEIVE
    jsr WriteRegister
    lda #0
    ldx #SCC_CHANGES
    jmp WriteRegister
.endproc

;; What <ResetMaster> writes for channel B and channel A.
MasterValues:
    .byte SCC_MASTER_ON, SCC_MASTER_ON

;; Turns the port's interrupts off, unless the network has it.
;; In: X = the port's page
;; In: Y = the port's chip
;; Uses: A, X
.proc DisableInterrupts
    lda l:NetworkFlag,x
    bmi Return
    lda #0
    ldx #SCC_INTERRUPTS
    jsr WriteRegister

    ;; Returns.
    Return:
    rts
.endproc

;; Writes a register of the port's channel, with interrupts off between its number and its value.
;; In: A = the value
;; In: X = the register
;; In: Y = the port's chip
;; Keeps: X, Y, P
.proc WriteRegister
    php
    sei
    pha
    txa
    sta SccControl,y
    pla
    sta SccControl,y
    plp
    rts
.endproc

;; Reads a register of the port's channel, with interrupts off between its number and its value.
;; In: A = the register
;; In: Y = the port's chip
;; Out: A = the value, negative and zero = its flags
;; Keeps: X, Y, carry
.proc ReadRegister
    php
    sei
    sta SccControl,y
    lda SccControl,y
    xba
    plp
    xba
    rts
.endproc

.if ROM_VERSION != 0
;; Reads a character that a look at the port found, and keeps it for the next one who reads, when XON and XOFF are on.
;; In: X = the port's page
;; In: Y = the port's chip
;; Out: carry = set when there is one
;; Uses: A, Y
;; Entry:
;;   Keep = keeps the character in A
.proc LookAtReceived
    jsr CheckErrors
    bcc Return
    lda LineModes,x
    bit #LINE_XON
    beq Return
    jsr ReadCharacter
    bcc Return

    ;; Keeps the character.
    Keep:
    sta KeptCharacter,x
    lda FlowModes,x
    ora #FLOW_KEPT
    sta FlowModes,x

    ;; Returns the carry.
    Return:
    rts
.endproc
.endif

.if ROM_VERSION = 0
    ; Unused, up to SmartPort's code at $5900.
    .res $5900 - *
.elseif ROM_VERSION = 1
    ; Unused, up to $55FF.
    .res 8
.endif
