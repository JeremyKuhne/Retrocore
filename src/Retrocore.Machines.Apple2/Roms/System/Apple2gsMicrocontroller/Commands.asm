; retrocore: style=strict
;; The 65C816's commands and the answers to them

;; Does the command that the 65C816 has sent. The numbers below $40 that are not here do nothing, and $41-$47 are taken
;; as $49-$4F. From $48 up the bits give the command and the device: $48 receives bytes and $49-$4F send them, by a
;; command of the bus that follows; $5x lets a device ask for service, $6x flushes it and $7x stops its requests; and
;; $80-$BF have it listen to two bytes and $C0-$FF send, with its register in bits 4-5.
.proc DoCommand
    ;; Does nothing but take the place of a byte that a command waits for.
    ABORT = $01

    ;; Starts the program again.
    RESTART = $02

    ;; Forgets the keys that wait.
    FLUSH = $03

    ;; Sets the modes whose bits are set in the byte that follows.
    SET_MODES = $04

    ;; Clears the modes whose bits are set in the byte that follows.
    CLEAR_MODES = $05

    ;; Sets the addresses, the languages and the repeat.
    CONFIGURE = $06

    ;; Sets the modes and the rest, after clearing the variables.
    SYNC = $07

    ;; Writes a byte of page zero.
    WRITE_MEMORY = $08

    ;; Reads a byte of the memory.
    READ_MEMORY = $09

    ;; Gives the modes.
    READ_MODES = $0A

    ;; Gives the addresses, the languages and the repeat.
    READ_CONFIGURATION = $0B

    ;; Gives <BusErrors> and clears them.
    READ_ERRORS = $0C

    ;; Gives <VERSION>.
    READ_VERSION = $0D

    ;; Gives the number of display languages, and each one's number.
    READ_LANGUAGES = $0E

    ;; Gives the number of layouts, and each one's number.
    READ_LAYOUTS = $0F

    ;; Resets the machine.
    RESET_MACHINE = $10

    ;; Does a key's code, as if the bus had sent it.
    SEND_KEY = $11

    .if ROM_VERSION = 3
    ;; Sets the mouse's tracking and the keypad's mouse, from two bytes.
    SET_MOUSE = $12

    ;; Sets the two keys of <PulseSettings>.
    SET_PULSE_KEYS = $13

    ;; Sets or clears port 1's <SETTING_OUTPUT>.
    SET_OUTPUT = $14

    ;; Pulses port 1's <PULSE_3>.
    PULSE_OUTPUT = $15

    ;; Turns the sticky keys on or off.
    SET_STICKY_KEYS = $16

    ;; Turns the keypad's mouse on or off.
    SET_MOUSE_KEYS = $17

    ;; Turns the pulses of <PULSE_2> and <PULSE_1> on or off, by two bytes.
    SET_PULSES = $18

    ;; Gives the two bytes of <SET_MOUSE>.
    READ_MOUSE = $20

    ;; Gives the two bytes of <SET_PULSE_KEYS>.
    READ_PULSE_KEYS = $21
    .endif

    ;; Resets the bus.
    RESET_BUS = $40

    ;; What the numbers from $40 to $7F are turned over with, so that bits 4 and 5 choose among them.
    DEVICE_COMMANDS = $70

    ;; Register 3's command to listen, for an address in the low half.
    LISTEN_REGISTER_3 = %10110000

    ; Where a command ends when a byte of it does not come: whichever return the branch reaches.
    .if ROM_VERSION = 3
    NoSetting = SyncDone
    NoByte = SendResponse::PlainReturn
    NoByteFar = SendResponse::PlainReturn
    .else
    NoSetting = PlainReturn
    NoByte = PlainReturn
    NoByteFar = CheckByte
    .endif

    jsr \TakeCommand
    cmp #RESET_MACHINE
    bcs CheckReset
    cmp #READ_MODES
    bcs ReadSettings
    cmp #SET_MODES
    bcs SetByte
    bbc 1,A,Done
    .if ROM_VERSION = 3
    bbs 0,A,Flush
    jmp StartProgram

    ;; Forgets the keys.
    Flush:
    .else
    bbc 0,A,Restart
    .endif
    jmp ForgetKeys

    ;; Commands $0A-$0F, by their bits. The two highest give a list: how many numbers, then the numbers.
    ReadSettings:
    bbc 2,A,ReadConfiguration
    bbc 1,A,ReadVersion
    ldy #LANGUAGE_COUNT
    bbc 0,A,SendCount
    iny
    iny
    .assert LAYOUT_COUNT = LANGUAGE_COUNT + 2, "Two are added to the one for the other."

    ;; How many.
    ;; In: Y = the number
    SendCount:
    sty Scratch
    jsr \SendByte
    lda #0

    ;; The next one's number, which is its place in the list. The list ends early if the 65C816 does not take one.
    ;; In: A = the number
    SendNumber:
    tay
    jsr \SendByte
    bcs MemoryDone
    inc A
    cmp Scratch
    bcc SendNumber

    ;; The end of a command that has nothing more to do.
    Done:
    rts

    ;; The version, or the errors.
    ReadVersion:
    bbc 0,A,ReadErrors
    lda PortR
    jsr \SwapLowHalf
    ora #VERSION

    ;; Gives a byte.
    ;; In: A = the byte
    SendA:
    tay
    bra SendLast

    ;; Gives the errors, and clears them.
    ReadErrors:
    ldy BusErrors
    ldm #0,BusErrors
    bra SendLast

    ;; The modes, or the rest of the settings.
    ReadConfiguration:
    bbc 0,A,ReadModes
    ldy Addresses
    jsr \SendByte
    ldy Languages
    jsr \SendByte
    ldy RepeatSettings

    ;; The last byte of an answer.
    ;; In: Y = the byte
    SendLast:
    jmp SendByte

    ;; The modes.
    ReadModes:
    ldy Modes
    bra SendLast

    ;; Writes a byte of page zero, or reads one of the memory. The address's low half is the first byte.
    ;; In: A = the first byte; Y = the command, <READ_MEMORY> or <WRITE_MEMORY>
    UseMemory:
    sta Pointer
    jsr \ReadByte
    bcc MemoryDone
    cpy #READ_MEMORY
    beq ReadMemory
    ldx Pointer
    sta $00,X

    ;; Done.
    MemoryDone:
    rts

    ;; Reads one, from any address.
    ReadMemory:
    sta Pointer + 1
    ldy #0
    lda (Pointer),Y
    bra SendA

    ;; Resets the machine for about 4.9 ms, or goes on with the higher commands.
    CheckReset:
    .if ROM_VERSION = 3
    beq PullReset
    jmp CheckSendKey

    ;; Pulls the reset line down.
    PullReset:
    .else
    bne CheckSendKey
    .endif
    ldm #PORT_2_RESET_OUTPUTS,Port2Direction
    ldm #PORT_2_RESET,Port2
    jsr \Wait4ms
    ldm #PORT_2_OUTPUTS,Port2Direction

    ;; The end of a command whose byte did not come, too.
    PlainReturn:
    rts

    ;; Clears the modes of the byte.
    ClearModes:
    eor #$FF
    and Modes

    ;; Keeps the modes.
    KeepModes:
    sta Modes
    rts

    ;; Sets the modes of the byte.
    SetModes:
    ora Modes
    bra KeepModes

    ;; Commands $04-$09, which take a byte at least.
    ;; In: A = the command
    SetByte:
    tay
    jsr \ReadByte
    bcc PlainReturn
    cpy #CLEAR_MODES
    bcc SetModes
    beq ClearModes
    cpy #SYNC
    beq Sync
    bcs UseMemory
    sta Addresses

    ;; The languages and the repeat.
    ReadLanguages:
    jsr \ReadByte
    bcc NoSetting
    sta Languages

    ; A layout that the chip does not have is the first one, and so is the display's language.
    and #$0F
    cmp #LAYOUT_COUNT
    bcc ReadRepeat
    ldm #0,Languages

    ;; The repeat.
    ReadRepeat:
    jsr \ReadByte
    bcc NoSetting
    sta RepeatSettings

    .if ROM_VERSION = 3
    ;; The end of <Sync>, too.
    SyncDone:
    rts

    ;; Clears everything but the sticky keys, and takes the settings: the modes, those of <CONFIGURE>, and those of
    ;; <SET_MOUSE> and <SET_PULSE_KEYS>.
    ;; In: A = the modes
    Sync:
    sta Modes
    ldx #OptionCommandCounts - KeyFlags
    jsr ClearVariables
    jsr \ReadByte
    bcc SyncDone
    sta Addresses
    jsr ResetBus
    jsr ReadLanguages
    jsr SetMouse
    jsr SetPulseKeys

    ; The sticky keys last through one of these, so that the machine starts with Option or Command as if they were
    ; held, and the next one turns them off. With both, which start the self-test, they go at once.
    lda #0
    bbs STICKY_KEYS,ProgramState,CheckCommandKey
    sta ProgramState
    seb SERVES_COMMANDS,ProgramState
    bra SyncDone

    ;; Command.
    CheckCommandKey:
    bbc COMMAND_KEY - 4,StickyModifiers,CheckOptionKey
    seb COMMAND_KEY,A

    ;; Option, and both of them: the shift moves Command to the carry and Option to the sign.
    CheckOptionKey:
    bbc OPTION_KEY - 4,StickyModifiers,ShowBoth
    seb OPTION_KEY,A
    rol A
    bpl NotBoth
    bcc NotBoth
    seb STICKY_KEYS_END,ProgramState2

    ;; Not the two together.
    NotBoth:
    ror A

    ;; Shows them as the game port's buttons.
    ShowBoth:
    jsr \ShowButtons
    bbs STICKY_KEYS_END,ProgramState2,LetGo
    seb STICKY_KEYS_END,ProgramState2
    bra WaitForMachine

    ;; Turns the sticky keys off.
    LetGo:
    lda #0
    sta ProgramState
    seb SERVES_COMMANDS,ProgramState
    sta StickyModifiers
    clb STICKY_KEYS_END,ProgramState2

    ;; Holds the buttons for about 0.18 s, for the 65C816 to look at them.
    WaitForMachine:
    sei
    ldy #176

    ;; Again.
    WaitAgain:
    ldx #150
    jsr \Delay
    dey
    bne WaitAgain
    cli
    rts

    ;; Commands $11-$15.
    CheckSendKey:
    cmp #SET_STICKY_KEYS
    bcs CheckStickyKeys
    cmp #SEND_KEY
    bne CheckMouse
    jsr \ReadByte
    bcc MouseDone
    jmp DoKeyCode

    ;; The mouse's settings.
    CheckMouse:
    cmp #SET_MOUSE
    bne CheckPulseKeys

    ;; Takes the two bytes: the delay and the tracking, which adds twice its number to a move, then the acceleration
    ;; and the highest speed.
    SetMouse:
    jsr \ReadByte
    bcc MouseDone
    sta MouseSettings
    and #7
    asl A
    sta MouseBoost
    jsr \ReadByte
    bcc MouseDone
    tay
    and #$0F
    sta MouseSpeed
    tya
    and #$F0
    sta MouseAcceleration
    rrf MouseAcceleration

    ;; Done.
    MouseDone:
    rts

    ;; The two keys that pulse port 1.
    CheckPulseKeys:
    cmp #SET_PULSE_KEYS
    bne CheckOutput

    ;; Takes the two bytes.
    SetPulseKeys:
    jsr \ReadByte
    bcc PulseKeysDone
    sta PulseSettings
    jsr \ReadByte
    bcc PulseKeysDone
    sta PulseSettings + 1

    ;; Done.
    PulseKeysDone:
    rts

    ;; Pulses <PULSE_3>, which goes to 1 for a moment.
    PulseOutput:
    seb PULSE_3,Port1
    jsr \ShortDelay
    clb PULSE_3,Port1
    rts

    ;; <SETTING_OUTPUT> is 1 for a byte that is not 0.
    CheckOutput:
    cmp #SET_OUTPUT
    bne PulseOutput
    jsr \ReadByte
    bcc SettingDone
    tax
    beq ClearOutput
    seb SETTING_OUTPUT,Port1
    rts

    ;; It is 0.
    ClearOutput:
    clb SETTING_OUTPUT,Port1

    ;; Done.
    SettingDone:
    rts

    ;; Commands $16 and on: the sticky keys, on for a byte that is not 0.
    CheckStickyKeys:
    cmp #SET_STICKY_KEYS
    bne CheckMouseKeys
    jsr \ReadByte
    bcc SettingDone
    beq StickyKeysOff
    seb STICKY_KEYS,ProgramState
    rts

    ;; Off.
    StickyKeysOff:
    clb STICKY_KEYS,ProgramState
    rts

    ;; The keypad's mouse, on for a byte that is not 0.
    CheckMouseKeys:
    cmp #SET_MOUSE_KEYS
    bne CheckPulses
    jsr \ReadByte
    bcc SettingDone
    beq MouseKeysOff
    seb MOUSE_KEYS,ProgramState
    rts

    ;; Off.
    MouseKeysOff:
    clb MOUSE_KEYS,ProgramState
    rts

    ;; The pulses, each on for a byte that is not 0.
    CheckPulses:
    cmp #SET_PULSES
    bne CheckReadMouse
    jsr \ReadByte
    bcc PulsesDone
    bne Pulse2On
    seb NO_PULSE_2,Disabled
    bra SetPulse1

    ;; <PULSE_2> works.
    Pulse2On:
    clb NO_PULSE_2,Disabled

    ;; <PULSE_1>.
    SetPulse1:
    jsr \ReadByte
    bcc PulsesDone
    bne Pulse1On
    seb NO_PULSE_1,Disabled
    rts

    ;; <PULSE_1> works.
    Pulse1On:
    clb NO_PULSE_1,Disabled

    ;; Done.
    PulsesDone:
    rts

    ;; Gives the mouse's settings.
    CheckReadMouse:
    cmp #READ_MOUSE
    bne CheckReadPulseKeys
    ldy MouseSettings
    jsr \SendByte
    rrf MouseAcceleration
    lda MouseSpeed
    ora MouseAcceleration
    tay
    rrf MouseAcceleration
    jmp SendByte

    ;; Gives the two keys.
    CheckReadPulseKeys:
    cmp #READ_PULSE_KEYS
    bne CheckBus
    ldy PulseSettings
    jsr \SendByte
    ldy PulseSettings + 1
    jmp SendByte

    ;; The commands from $40 up are the bus's.
    CheckBus:
    .else
    rts

    ;; Clears everything, and takes the settings: the modes, then those of <CONFIGURE>.
    ;; In: A = the modes
    Sync:
    sta Modes
    jsr ClearVariables
    jsr \ReadByte

    ;; Goes on if the byte came.
    ;; In: carry = it came
    CheckByte:
    bcc PlainReturn
    sta Addresses
    jsr ResetBus
    bra ReadLanguages

    ;; A key's code.
    CheckSendKey:
    cmp #SEND_KEY
    bne CheckBus
    jsr \ReadByte
    bcc PlainReturn
    jmp DoKeyCode

    ;; The commands from $40 up are the bus's.
    CheckBus:
    .endif
    bbc 7,A,CheckResetBus
    bbc 6,A,ListenTwo
    jsr \SwapHalves

    ;; Has a device send, and keeps what came for the 65C816.
    ;; In: A = the device's address in the high half and the register in bits 0-1
    TalkForAnswer:
    jsr \Talk
    bcs KeepAnswer

    ;; Nothing came.
    NoAnswer:
    lda #0

    ;; The first two bytes are copied, because the polls go on until the 65C816 has taken them all. Only the copy of the
    ;; first one is used.
    ;; In: A = how many bytes came, less one
    KeepAnswer:
    sta Scratch
    lda FirstByte
    sta ByteCopies + 1
    lda SecondByte
    sta ByteCopies
    lda StatusByte
    and #%11111000
    ora Scratch
    seb STATUS_RESPONSE,A
    sta StatusByte
    seb HAS_RESPONSE,ProgramState
    bra SendResponse

    ;; $80-$BF have a device listen to two bytes.
    ListenTwo:
    tay
    jsr \ReadByte
    bcc NoByte
    sta BusData + 1
    jsr \ReadByte
    bcc NoByte
    sta BusData
    tya

    ;; Sends the two bytes of <BusData>.
    ;; In: A = the command, with the address in the low half
    SendTwo:
    jsr \SwapHalves
    ldm #2 - 1,ByteNumber
    bra SendAll

    ;; The commands from $40 to $7F.
    CheckResetBus:
    cmp #RESET_BUS
    bne CheckDevice
    jmp PullBus

    ;; $41-$7F, turned over: bits 5 and 4 are 01 for a flush, 11 for bytes, and 10 and 00 for the requests.
    CheckDevice:
    bcc NoByteFar
    eor #DEVICE_COMMANDS
    bbs 4,A,CheckFlushDevice

    ;; Lets a device ask for service, or not. Register 3 gets it with the device's address, and no handler.
    ;; In: A = the address, with bit 5 set to let it
    SetRequests:
    sta BusData + 1
    ora #LISTEN_REGISTER_3
    ldm #0,BusData
    bra SendTwo

    ;; $41-$4F: how many bytes to send, less one, or 0 to receive.
    UseBytes:
    and #7
    bne ListenBytes
    jsr \ReadByte
    bcc NoAnswer
    bra TalkForAnswer

    ;; Has a device listen to the bytes. The first one is the bus's command.
    ListenBytes:
    sta ByteNumber
    sta Scratch
    jsr \ReadByte
    bcc NoByteFar
    tay

    ;; Takes them, the last place first.
    TakeNext:
    jsr \ReadByte
    bcc NoByteFar
    ldx Scratch
    sta BusData,X
    dec Scratch
    bpl TakeNext
    tya

    ;; Sends them.
    ;; In: A = the bus's command
    SendAll:
    bra SendListen

    ;; $60-$6F flush a device.
    CheckFlushDevice:
    bbs 5,A,UseBytes

    ;; Flushes a device.
    ;; In: A = %0001 in the high half and the address in the low one
    FlushDevice:
    jsr \SwapHalves
    bra SendBusCommand
.endproc

;; Goes on with the answer's next byte.
.proc SendNext
    dec StatusByte
.endproc

;; Gives the 65C816 the answer, as much as it takes. The bytes after the status byte go in the opposite order to the
;; one that they came in.
.proc SendResponse
    lda StatusByte
    bpl SendData

    ;; Sends the status byte, if it has anything to say.
    SendStatus:
    ldy StatusByte
    beq Sent
    ldx #$20
    jsr \SendWithin
    bcs PlainReturn
    bbc STATUS_RESPONSE,A,KeepCount
    sec

    ;; The count of the bytes that follow is what stays.
    KeepCount:
    and #7
    sta StatusByte
    beq Sent
    bcs SendResponse

    ;; The end when the 65C816 did not take a byte: the next turn goes on from there.
    PlainReturn:
    rts

    ;; A byte of the answer. The last one to go is the first that came, whose copy is two places past it.
    ;; In: A = how many are left, less one
    SendData:
    and #7
    cmp #1
    bcs FindByte
    adc #$FF - 2

    ;; Its place: 7 less the count, or 9 for the last one.
    FindByte:
    eor #$FF
    adc #7
    tax
    lda BusData,X
    tay
    ldx #$20
    jsr \SendWithin
    bcs PlainReturn
    lda StatusByte
    and #7
    bne SendNext

    ;; Everything has gone.
    Sent:
    clb HAS_RESPONSE,ProgramState
.endproc

;; Returns with the carry set, for a command that was done.
;; Out: carry = 1
.proc ReturnDone
    sec
    rts
.endproc

;; Resets the bus, and finds which modifier keys are down on the keyboard then.
.proc ResetBus
    jsr \PullBus
    jsr \ForgetKeys
    lda Addresses
    jsr \SwapLowHalf
    ora #KEYBOARD_REGISTER_2
    jsr \Talk
    bcs HasRegister
    ldm #$FF,FirstByte

    ;; Command and Option become the game port's buttons, for the 65C816 to look at as it starts.
    HasRegister:
    jsr \GetModifiers
    bbs 0,FirstByte,CheckOption
    seb COMMAND_KEY,A

    ;; Option.
    CheckOption:
    bbs 1,FirstByte,ShowKeys
    seb OPTION_KEY,A

    .if ROM_VERSION = 3
    ; Shift, only with Option.
    bbs 2,FirstByte,SendModifiers
    seb SHIFT_KEY,A

    ;; With Option, the 65C816 gets them all.
    SendModifiers:
    ldy #STROBE | GLU_MODIFIERS
    jsr \WriteGlu

    .endif

    ;; The buttons.
    ShowKeys:
    jmp ShowButtons
.endproc
