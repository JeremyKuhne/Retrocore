; retrocore: style=strict
;; Macintosh SE ROM: the Apple Desktop Bus ($403306-$403EE5)
;;
;; The keyboard and the mouse are devices on a bus, the Apple Desktop Bus, which up to 16 devices can share. A command
;; asks a device to give one of its four registers (Talk) or to take a new value (Listen). A small computer in the
;; Macintosh SE, the transceiver, puts the bytes on the bus. The VIA's shift register carries them to it and from it,
;; and two lines of port B tell it what the next byte is (<AdbState>).
;;
;; With nothing else to do, the transceiver keeps asking the device that answered last, and interrupts when it has
;; something. A device that isn't being asked can ask for service, and then each device is asked in turn. What a device
;; gives goes to the routine that <AdbDevice> has for it: <MouseAnswer> and <KeyboardAnswer> for the first of each.
;; <AskDevice>'s requests wait in a queue.
;;
;; At the startup, each device is at the address of its kind: 2 for keyboards, 3 for mice. <FindDevices> asks each
;; address, and moves devices that share one apart. *Inside Macintosh*, Volume V, "The Apple Desktop Bus" (INSIDEMAC5),
;; describes the commands and the traps.

;; What the Apple Desktop Bus's routines keep, at <AdbVariables>, as offsets.
.enum AdbVariable
    ;; The devices, 16 <AdbDevice> entries. The first without an address ends them.
    DEVICES = 0
    ;; The queue of requests: 8 <AdbRequest> entries.
    REQUESTS = $C0
    ;; Where the bytes of the transfer are: a long.
    BYTES = $0130
    ;; The routine to call after the transfer: a long.
    ROUTINE = $0134
    ;; What that routine gets in A2: a long.
    ROUTINE_DATA = $0138
    ;; The queue's first entry, the end of its entries, the request that is next, and the entry that is free next:
    ;; longs.
    QUEUE_START = $013C
    QUEUE_END = $0140
    NEXT_REQUEST = $0144
    NEXT_FREE = $0148
    ;; The addresses where devices answered first, a bit for each: a word.
    FIRST_ADDRESSES = $014C
    ;; The addresses in use, a bit for each: a word.
    ADDRESSES = $014E
    ;; <ROUTINE>, <ROUTINE_DATA> and <BYTES> for the device that the transceiver keeps asking: longs.
    POLL_ROUTINE = $0150
    POLL_DATA = $0154
    POLL_BYTES = $0158
    ;; The command: a byte.
    COMMAND = $015C
    ;; The bus's state: a byte of <AdbFlag>.
    FLAGS = $015D
    ;; The transfer's state: a byte of <AdbTransfer>.
    TRANSFER = $015E
    ;; The state of the transceiver's lines, a bit for each <AdbState>: a byte.
    STATE = $015F
    ;; How many bytes were transferred: a byte.
    COUNT = $0160
    ;; The offset of the device that is asked next, or at the startup of the one that is found next: a byte.
    DEVICE_OFFSET = $0161
    ;; How often <FindDevices> has looked for devices that share an address: a byte.
    ROUNDS = $0162
    ;; How many bytes to send, and then the bytes sent or read, 8 at the most.
    LENGTH = $0163
    DATA = $0164
    ;; The address that <FindDevices> asks: a byte.
    ADDRESS = $016C
    ;; The address that <FindDevices> moves a device to: a byte.
    NEW_ADDRESS = $016D
    ;; <COMMAND> and <LENGTH> for the device that the transceiver keeps asking: bytes.
    POLL_COMMAND = $016E
    POLL_LENGTH = $016F
    ;; How many bytes this has.
    SIZE = $0172
.endenum

;; A device on the Apple Desktop Bus, as offsets.
.enum AdbDevice
    ;; Its handler's number, which tells the kind of keyboard or mouse: a byte.
    HANDLER = 0
    ;; The address it had first, and the one it has now: bytes.
    FIRST_ADDRESS = 1
    ADDRESS = 2
    ;; The routine that gets what it gives: a long.
    ROUTINE = 4
    ;; What that routine gets in A2: a long.
    ROUTINE_DATA = 8
    ;; How many bytes an entry has.
    SIZE = 12
.endenum

;; How many devices there can be.
ADB_DEVICES = 16

;; A request that waits, as offsets.
.enum AdbRequest
    ;; The command: a byte.
    COMMAND = 0
    ;; Where the count of the bytes and the bytes are: a long.
    BYTES = 2
    ;; The routine to call afterwards, and what it gets in A2: longs.
    ROUTINE = 6
    ROUTINE_DATA = 10
    ;; How many bytes an entry has.
    SIZE = 14
.endenum

;; The bits of <AdbVariable::FLAGS>.
.enum AdbFlag
    ;; A command is under way.
    BUSY_BIT = 0
    ;; The queue is full.
    FULL_BIT = 1
    ;; The queue is empty.
    EMPTY_BIT = 2
    ;; A device has asked for service.
    SERVICE_BIT = 3
    ;; The transceiver already has something when a request comes.
    ANSWER_WAITING_BIT = 4
    ;; <FindDevices> is running.
    FINDING_BIT = 5
.endenum

;; The bits of <AdbVariable::TRANSFER>.
.enum AdbTransfer
    ;; The command was put back into the queue, as the transceiver had something else.
    PUT_BACK_BIT = 0
    ;; No device answered.
    NO_ANSWER_BIT = 1
    ;; A device asks for service.
    SERVICE_BIT = 2
    ;; The first and the second byte haven't come yet.
    FIRST_BYTE_BIT = 4
    SECOND_BYTE_BIT = 5
    ;; Each device is asked in turn.
    ASKING_ALL_BIT = 6
    ;; The transceiver is told which device to keep asking.
    POLLING_BIT = 7
.endenum

;; What the two lines of port B, ST0 and ST1 in the *Guide to the Macintosh Family Hardware* (GMFH), tell the
;; transceiver.
.enum AdbState
    ;; A command comes.
    COMMAND = 0
    ;; The first byte of a pair.
    EVEN = 1
    ;; The second byte of a pair.
    ODD = 2
    ;; Nothing: the transceiver keeps asking the last device.
    IDLE = 3
.endenum

;; The commands' lower four bits: what to do and with which register. An address's high four bits come before them.
.enum AdbCommand
    ;; The device takes a register's new value.
    LISTEN = 8
    ;; The device gives a register.
    TALK = 12
    ;; Of a command, what tells <TALK> and <LISTEN>.
    KIND_MASK = 12
    ;; Of a <TALK>, the bit that a <LISTEN> doesn't have.
    TALK_BIT = 2
    ;; The register with a device's address and handler.
    IDENTITY = 3
.endenum

;; The handler that has a device take a new address only if it met no other at its old one.
MOVE_IF_ALONE = $FE

;; How often <FindDevices> looks for devices that share an address.
FIND_ROUNDS = 50

;; A new <AdbVariable::TRANSFER>.
NEW_TRANSFER = 1 << AdbTransfer::FIRST_BYTE_BIT | 1 << AdbTransfer::SECOND_BYTE_BIT

;; How many bytes a register has at the most.
ADB_BYTES = 8

;; The addresses of keyboards and mice.
KEYBOARD_ADDRESS = 2
MOUSE_ADDRESS = 3

;; The line of port B that the transceiver holds low to interrupt, or for no answer.
;; Also: vFDBInt (GMFH)
ADB_INTERRUPT_BIT = 3

;; Where port B has <AdbState>: from this bit on.
ADB_STATE_SHIFT = 4

;; The bit of the VIA's interrupt flags that the shift register sets.
SHIFT_BIT = 2

;; Of <Via::AUXILIARY_CONTROL>, what the shift register does.
.enum ShiftRegister
    ;; Everything but the shift register's three bits.
    OTHERS_MASK = $E3
    ;; Shifts out with the transceiver's clock.
    OUT_BY_BUS = $1C
    ;; The bit that is set to shift out, and clear to shift in.
    OUT_BIT = 4
.endenum

;; What a keyboard's routine keeps, as offsets.
.enum AdbKeyboard
    ;; The address of its resource 'KMAP': a long.
    KEY_CODES = 0
    ;; The keys that are held, a bit for each: 16 bytes.
    HELD = 4
    ;; The address of its resource 'KCHR', and the state of <TranslateKey>: longs.
    CHARACTERS = 20
    KEY_STATE = 24
    ;; Nonzero to leave out the commands in 'KMAP': a byte.
    NO_COMMANDS = 28
    ;; How many buffers for commands follow, and the buffers: a byte that is 0 for a free one, the length and 8 bytes.
    BUFFERS = 29
    FIRST_BUFFER = 30
    ;; How many bytes this has.
    SIZE = 50
.endenum

;; A resource 'KMAP', which gives the keys' codes, as offsets.
.enum KeyCodes
    ;; For each key of the keyboard, its code, with bit 7 set for one that <EXCEPTIONS> has: 128 bytes.
    CODES = 4
    ;; How many keys have a command, a word, and their entries: the key with bit 7 set when it goes up, the command
    ;; without the address, with bit 7 set to leave the key's state as it was, and a length and the command's bytes.
    EXCEPTIONS = 132
.endenum

;; A resource 'KCHR', which gives the keys' characters, as offsets.
.enum KeyCharacters
    ;; For each combination of the modifier keys, the number of its table: 256 bytes.
    MODIFIERS = 2
    ;; How many tables there are: a word.
    TABLE_COUNT = 258
    ;; The tables, 128 characters each, and then the dead keys: how many, a word, and for each its table and key, how
    ;; many pairs of characters follow, the pairs, and the character for another key, words.
    TABLES = 260
.endenum

;; What a keyboard gives when no key has changed.
NO_KEY = $FF

;; The event for a key going down.
;; Also: keyDown (INSIDEMAC3)
KEY_DOWN = 3

;; The event for a key going up.
;; Also: keyUp (INSIDEMAC3)
KEY_UP = 4

;; Starts the Apple Desktop Bus. Goes on into <SetBusLines>.
.proc StartBus
    clr.b [KbdType].w
    bsr.w ClearKeys
    movea.l [AdbVariables].w,a3
    lea [CheckBus,pc],a0
    move.l a0,[KeyboardTask].w
.endproc

;; Sets the VIA up for the bus. Goes on into <FindDevices>.
;; In: a3 = <AdbVariable>, which is all 0
.proc SetBusLines
    movea.l [ViaAddress].w,a1
    clr.b [Via::PERIPHERAL_CONTROL,a1]
    move.b #$80 | 1 << SHIFT_BIT,[Via::INTERRUPT_ENABLE,a1]
    move.b [Via::DIRECTION_B,a1],d0
    ori.b #%11 << ADB_STATE_SHIFT,d0
    move.b d0,[Via::DIRECTION_B,a1]
.endproc

;; Empties the queue, finds the devices on the bus, and waits until that is done. If no device answered, there is still
;; a keyboard and a mouse in the table afterwards.
;; In: a3 = <AdbVariable>, which is all 0
.proc FindDevices
    bset #AdbFlag::EMPTY_BIT,[AdbVariable::FLAGS,a3]
    lea [AdbVariable::REQUESTS,a3],a0
    move.l a0,[AdbVariable::QUEUE_START,a3]
    move.l a0,[AdbVariable::NEXT_REQUEST,a3]
    move.l a0,[AdbVariable::NEXT_FREE,a3]
    lea [AdbVariable::BYTES,a3],a0
    move.l a0,[AdbVariable::QUEUE_END,a3]
    bset #AdbFlag::FINDING_BIT,[AdbVariable::FLAGS,a3]
    bsr AskAddresses
    andi #~INTERRUPT_MASK & $FFFF,sr
    Wait:
    btst #AdbFlag::FINDING_BIT,[AdbVariable::FLAGS,a3]
    bne Wait
    jsr [AddUsualDevices,pc]
    jsr [StartKeyboards,pc]
    rts
.endproc

;; Starts asking each address for its device's address and handler. The rest goes on in the interrupts: each answer
;; comes to the routine that <AdbVariable::ROUTINE> has.
;; In: a3 = <AdbVariable>
.proc AskAddresses
    lea [AdbVariable::DATA,a3],a0
    move.l a0,[AdbVariable::BYTES,a3]
    lea [AskNext,pc],a0
    move.l a0,[AdbVariable::ROUTINE,a3]
    clr.b d0
    move.b d0,[AdbVariable::COMMAND,a3]
    move.b #ADB_BYTES,[AdbVariable::LENGTH,a3]
    move.b #NEW_TRANSFER,[AdbVariable::TRANSFER,a3]
    bsr.w SendBusCommand
    bsr.w StartCommandState
    rts
    AskNext:
    lea [AddressAnswered,pc],a0
    move.b [AdbVariable::ADDRESS,a3],d0
    bsr.w AskIdentity
    rts

    ; An address where a device answered gets an entry, and those for keyboards and mice their routine.
    AddressAnswered:
    btst #AdbTransfer::NO_ANSWER_BIT,[AdbVariable::TRANSFER,a3]
    bne NoDevice
    moveq #0,d1
    move.b [AdbVariable::DEVICE_OFFSET,a3],d1
    move.b [AdbVariable::DATA + 1,a3],d0
    move.b d0,[AdbDevice::HANDLER,a3,d1.w]
    move.b [AdbVariable::ADDRESS,a3],d0
    move.b d0,[AdbDevice::FIRST_ADDRESS,a3,d1.w]
    move.b d0,[AdbDevice::ADDRESS,a3,d1.w]
    cmpi.b #KEYBOARD_ADDRESS,d0
    bne NotKeyboard
    lea [KeyboardAnswer,pc],a0
    move.l a0,[AdbDevice::ROUTINE,a3,d1.w]
    NotKeyboard:
    cmpi.b #MOUSE_ADDRESS,d0
    bne NoRoutine
    lea [MouseAnswer,pc],a0
    move.l a0,[AdbDevice::ROUTINE,a3,d1.w]
    NoRoutine:
    addi.w #AdbDevice::SIZE,d1
    move.b d1,[AdbVariable::DEVICE_OFFSET,a3]
    move.w [AdbVariable::FIRST_ADDRESSES,a3],d2
    bset d0,d2
    move.w d2,[AdbVariable::FIRST_ADDRESSES,a3]
    NoDevice:
    move.b [AdbVariable::ADDRESS,a3],d0
    addq.w #1,d0
    move.b d0,[AdbVariable::ADDRESS,a3]
    cmpi.b #ADB_DEVICES,d0
    bne AskNext
    move.w [AdbVariable::FIRST_ADDRESSES,a3],d0
    beq AllFound
    move.w d0,[AdbVariable::ADDRESSES,a3]

    ; Two devices can have answered together. So this moves the one at each address to the highest free one: one that
    ; meets another while it answers stays. Then both addresses are asked.
    NextRound:
    st [AdbVariable::ADDRESS,a3]
    NextDevice:
    addq.b #1,[AdbVariable::ADDRESS,a3]
    bsr.w NextUsedAddress
    bpl MoveIt
    move.b [AdbVariable::ROUNDS,a3],d0
    addq.w #1,d0
    move.b d0,[AdbVariable::ROUNDS,a3]
    cmpi.b #FIND_ROUNDS,d0
    bne NextRound
    bra AllFound
    MoveIt:
    bsr.w LastFreeAddress
    bmi AllFound
    lea [Moved,pc],a0
    move.b d0,[AdbVariable::NEW_ADDRESS,a3]
    move.b d0,d1
    move.b [AdbVariable::ADDRESS,a3],d0
    bsr.w MoveDevice
    rts

    ; Has the transceiver ask the mouse from now on. <PollLast> takes the routine from the table, so this one is lost.
    AllFound:
    move.b #MOUSE_ADDRESS << 4 | AdbCommand::TALK,[AdbVariable::COMMAND,a3]
    lea [MouseAnswer,pc],a0
    move.l a0,[AdbVariable::ROUTINE,a3]
    jsr [PollLast,pc]
    bclr #AdbFlag::FINDING_BIT,[AdbVariable::FLAGS,a3]
    rts
    Moved:
    lea [OldAddressAnswered,pc],a0
    move.b [AdbVariable::ADDRESS,a3],d0
    bra.w AskIdentity

    ; If there still is one, the other one now has the new address.
    OldAddressAnswered:
    btst #AdbTransfer::NO_ANSWER_BIT,[AdbVariable::TRANSFER,a3]
    bne OnlyOne
    bsr AddDevice
    move.b [AdbVariable::DATA + 1,a3],[AdbDevice::HANDLER,a3,d1.w]
    bra NextDevice

    ; There was only one, which goes back, unless there is still one at the new address.
    OnlyOne:
    lea [MovedBack,pc],a0
    move.b [AdbVariable::ADDRESS,a3],d1
    move.b [AdbVariable::NEW_ADDRESS,a3],d0
    bra.w MoveDevice
    MovedBack:
    lea [NewAddressAnswered,pc],a0
    move.b [AdbVariable::NEW_ADDRESS,a3],d0
    bra AskIdentity
    NewAddressAnswered:
    btst #AdbTransfer::NO_ANSWER_BIT,[AdbVariable::TRANSFER,a3]
    bne Continue
    bsr AddDevice
    move.b [AdbVariable::DATA + 1,a3],[AdbDevice::HANDLER - AdbDevice::SIZE,a3,d2.w]
    Continue:
    bra.w NextDevice
.endproc

;; Makes an entry for a device that was moved: a copy of that for its old address.
;; In: a3 = <AdbVariable>, with <AdbVariable::ADDRESS> and <AdbVariable::NEW_ADDRESS>
;; Out: d1 = the old entry's offset, d2 = the offset after the new entry, words, d0, d3 = changed
.proc AddDevice
    moveq #0,d0
    moveq #0,d1
    move.b [AdbVariable::NEW_ADDRESS,a3],d0
    move.w [AdbVariable::ADDRESSES,a3],d1
    bset d0,d1
    move.w d1,[AdbVariable::ADDRESSES,a3]
    moveq #0,d1
    move.b [AdbVariable::ADDRESS,a3],d0
    Next:
    cmp.b [AdbDevice::ADDRESS,a3,d1.w],d0
    beq Found
    addi.w #AdbDevice::SIZE,d1
    bra Next
    Found:
    moveq #0,d2
    move.b [AdbVariable::DEVICE_OFFSET,a3],d2
    move.l [AdbDevice::HANDLER,a3,d1.w],d3
    move.l d3,[AdbDevice::HANDLER,a3,d2.w]
    move.l [AdbDevice::ROUTINE,a3,d1.w],d3
    move.l d3,[AdbDevice::ROUTINE,a3,d2.w]
    move.b [AdbVariable::NEW_ADDRESS,a3],d0
    move.b d0,[AdbDevice::ADDRESS,a3,d2.w]
    addi.w #AdbDevice::SIZE,d2
    move.b d2,[AdbVariable::DEVICE_OFFSET,a3]
    rts
.endproc

;; Asks a device for its address and handler.
;; In: d0 = its address, a0 = the routine for its answer, a3 = <AdbVariable>
;; Out: d0-d1, a1 = changed
.proc AskIdentity
    move.l a0,[AdbVariable::ROUTINE,a3]
    lsl.b #4,d0
    ori.b #AdbCommand::TALK | AdbCommand::IDENTITY,d0
    move.b d0,[AdbVariable::COMMAND,a3]
    move.b #ADB_BYTES,[AdbVariable::LENGTH,a3]
    move.b #NEW_TRANSFER,[AdbVariable::TRANSFER,a3]
    bsr.w SendBusCommand
    bsr.w StartCommandState
    rts
.endproc

;; Moves a device to another address, if it met no other one at its old one.
;; In: d0 = its address, d1 = the new address, a0 = the routine to go on with, a3 = <AdbVariable>
;; Out: d0, a1 = changed
.proc MoveDevice
    move.l a0,[AdbVariable::ROUTINE,a3]
    move.b d1,[AdbVariable::DATA,a3]
    move.b #MOVE_IF_ALONE,[AdbVariable::DATA + 1,a3]
    lsl.b #4,d0
    ori.w #AdbCommand::LISTEN | AdbCommand::IDENTITY,d0
    move.b d0,[AdbVariable::COMMAND,a3]
    move.b #ADB_BYTES,[AdbVariable::LENGTH,a3]
    move.b #NEW_TRANSFER,[AdbVariable::TRANSFER,a3]
    bsr.w SendBusCommand
    bsr.w StartCommandState
    rts
.endproc

;; Finds the next address that a device has, from <AdbVariable::ADDRESS> on.
;; In: a3 = <AdbVariable>
;; Out: d0 = the address, which <AdbVariable::ADDRESS> has too, or -1 for none, negative = set for none, d1 = changed
.proc NextUsedAddress
    moveq #0,d0
    moveq #0,d1
    move.b [AdbVariable::ADDRESS,a3],d0
    move.w [AdbVariable::ADDRESSES,a3],d1
    Next:
    btst d0,d1
    bne Found
    addq.w #1,d0
    cmpi.w #ADB_DEVICES,d0
    blt Next
    moveq #-1,d0
    rts
    Found:
    move.b d0,[AdbVariable::ADDRESS,a3]
    rts
.endproc

;; Finds the highest address that no device has.
;; In: a3 = <AdbVariable>
;; Out: d0 = the address, or -1 for none, negative = set for none, d1 = changed
.proc LastFreeAddress
    moveq #0,d1
    moveq #$0F,d0
    move.w [AdbVariable::ADDRESSES,a3],d1
    Next:
    btst d0,d1
    beq Found
    subq.w #1,d0
    bpl Next
    Found:
    rts
.endproc

;; What <KeyboardTask> has here, for a program that calls it. It does nothing, and the ROM doesn't call it.
;; Keeps: d0-d7, a0-a7
.proc CheckBus
    rts
.endproc

;; The VIA's interrupt for a byte that the shift register has sent or read. What it means depends on the state that the
;; transceiver was in.
;; In: a1 = the VIA
.proc BusInterrupt
    move.b #1 << SHIFT_BIT,[Via::INTERRUPT_FLAGS,a1]
    movea.l [AdbVariables].w,a3
    move.b [AdbVariable::COMMAND,a3],d0
    andi.b #AdbCommand::KIND_MASK,d0
    cmpi.b #AdbCommand::LISTEN,d0
    beq HasBytes
    cmpi.b #AdbCommand::TALK,d0
    beq HasBytes
    btst #AdbState::COMMAND,[AdbVariable::STATE,a3]

    ; After a command that neither gives nor takes a register, one byte is read all the same, and then it is done.
    bne ReadFirst
    btst #AdbFlag::FINDING_BIT,[AdbVariable::FLAGS,a3]
    bne.w CallFinding
    bra.w GiveBytes

    ; The command was sent. If the transceiver interrupts now, it has an answer from the device that it was asking,
    ; which goes first: the command goes back into the queue.
    HasBytes:
    btst #AdbState::COMMAND,[AdbVariable::STATE,a3]
    beq.w NotCommand
    btst #ADB_INTERRUPT_BIT,[a1]
    bne CommandTaken
    bset #AdbTransfer::PUT_BACK_BIT,[AdbVariable::TRANSFER,a3]
    bsr.w PutBack
    bsr.w TakePollBack
    bclr #AdbTransfer::POLLING_BIT,[AdbVariable::TRANSFER,a3]
    bra FirstByte

    ; The command that says which device to keep asking: the bus then rests until that one has something.
    CommandTaken:
    btst #AdbTransfer::POLLING_BIT,[AdbVariable::TRANSFER,a3]
    beq FirstByte
    bclr #ShiftRegister::OUT_BIT,[Via::AUXILIARY_CONTROL,a1]
    move.b [Via::SHIFT,a1],d0
    bsr.w StartIdleState
    bclr #AdbFlag::BUSY_BIT,[AdbVariable::FLAGS,a3]
    move.b #NEW_TRANSFER,[AdbVariable::TRANSFER,a3]
    clr.b [AdbVariable::COUNT,a3]
    bclr #AdbFlag::BUSY_BIT,[AdbVariable::FLAGS,a3]
    rts

    ; Then the bytes, in the direction of the command.
    FirstByte:
    btst #AdbCommand::TALK_BIT,[AdbVariable::COMMAND,a3]
    beq SendFirst
    ReadFirst:
    bclr #ShiftRegister::OUT_BIT,[Via::AUXILIARY_CONTROL,a1]
    move.b [Via::SHIFT,a1],d0
    clr.b [AdbVariable::COUNT,a3]
    bra FirstStarted
    SendFirst:
    movea.l [AdbVariable::BYTES,a3],a0
    move.b [a0],[Via::SHIFT,a1]
    move.b #1,[AdbVariable::COUNT,a3]
    FirstStarted:
    bsr.w StartEvenState
    bset #AdbTransfer::FIRST_BYTE_BIT,[AdbVariable::TRANSFER,a3]
    bset #AdbTransfer::SECOND_BYTE_BIT,[AdbVariable::TRANSFER,a3]
    rts

    ; The first byte of a pair. An interrupt means that no device answered, or later that this was the last byte.
    NotCommand:
    btst #AdbState::EVEN,[AdbVariable::STATE,a3]
    beq NotEven
    btst #ADB_INTERRUPT_BIT,[a1]
    bne SecondByte
    btst #AdbTransfer::FIRST_BYTE_BIT,[AdbVariable::TRANSFER,a3]
    beq.w EndOfBytes
    bset #AdbTransfer::NO_ANSWER_BIT,[AdbVariable::TRANSFER,a3]
    btst #AdbFlag::FINDING_BIT,[AdbVariable::FLAGS,a3]
    bne CallFinding
    SecondByte:
    bclr #AdbTransfer::FIRST_BYTE_BIT,[AdbVariable::TRANSFER,a3]
    bsr.w MoveByte
    beq.w GiveBytes
    bsr.w StartOddState
    rts
    LastFound:
    bsr.w MoveByte
    CallFinding:
    movea.l [AdbVariable::ROUTINE,a3],a0
    jmp [a0]

    ; The second byte of a pair. An interrupt means that a device asks for service, or later that this was the last
    ; byte.
    NotEven:
    btst #AdbState::ODD,[AdbVariable::STATE,a3]
    beq WasIdle
    btst #AdbFlag::FINDING_BIT,[AdbVariable::FLAGS,a3]
    bne LastFound
    btst #ADB_INTERRUPT_BIT,[a1]
    bne NextPair
    btst #AdbTransfer::SECOND_BYTE_BIT,[AdbVariable::TRANSFER,a3]
    beq EndOfBytes
    bset #AdbTransfer::SERVICE_BIT,[AdbVariable::TRANSFER,a3]
    bset #AdbFlag::SERVICE_BIT,[AdbVariable::FLAGS,a3]
    NextPair:
    bclr #AdbTransfer::SECOND_BYTE_BIT,[AdbVariable::TRANSFER,a3]
    bsr.w MoveByte
    beq GiveBytes
    btst #AdbTransfer::NO_ANSWER_BIT,[AdbVariable::TRANSFER,a3]
    beq EvenAgain
    btst #AdbTransfer::ASKING_ALL_BIT,[AdbVariable::TRANSFER,a3]
    bne AskNextDevice
    bra Next
    EvenAgain:
    bsr.w StartEvenState
    rts

    ; The transceiver has something from the device that it keeps asking.
    WasIdle:
    bset #AdbFlag::BUSY_BIT,[AdbVariable::FLAGS,a3]
    btst #AdbState::IDLE,[AdbVariable::STATE,a3]
    bne.w FirstByte
    move.b [Via::SHIFT,a1],d0
    bsr.w PollLast
    rts

    ; The end: gives the bytes to the routine.
    EndOfBytes:
    btst #ShiftRegister::OUT_BIT,[Via::AUXILIARY_CONTROL,a1]
    bne GiveBytes
    move.b [Via::SHIFT,a1],d0
    GiveBytes:
    bsr.w CallRoutine
    bclr #AdbTransfer::ASKING_ALL_BIT,[AdbVariable::TRANSFER,a3]

    ; Goes on with every device if one has asked for service, then with the queue, and then has the transceiver ask.
    Next:
    btst #AdbFlag::SERVICE_BIT,[AdbVariable::FLAGS,a3]
    bne AskAll
    btst #AdbFlag::EMPTY_BIT,[AdbVariable::FLAGS,a3]
    beq.w TakeRequest
    bsr.w PollLast
    rts
    AskNextDevice:
    moveq #0,d1
    move.b [AdbVariable::DEVICE_OFFSET,a3],d1
    cmpi.w #ADB_DEVICES * AdbDevice::SIZE,d1
    bge AllAsked
    move.b [AdbDevice::ADDRESS,a3,d1.w],d0
    beq AllAsked
    lsl.b #4,d0
    ori.w #AdbCommand::TALK,d0
    move.b #NEW_TRANSFER | 1 << AdbTransfer::ASKING_ALL_BIT,[AdbVariable::TRANSFER,a3]
    move.b d0,[AdbVariable::COMMAND,a3]
    move.b #ADB_BYTES,[AdbVariable::LENGTH,a3]
    lea [AdbVariable::DATA,a3],a0
    move.l a0,[AdbVariable::BYTES,a3]
    move.l [AdbDevice::ROUTINE,a3,d1.w],[AdbVariable::ROUTINE,a3]
    move.l [AdbDevice::ROUTINE_DATA,a3,d1.w],[AdbVariable::ROUTINE_DATA,a3]
    bsr.w SendBusCommand
    bsr.w StartCommandState
    addi.w #AdbDevice::SIZE,d1
    move.b d1,[AdbVariable::DEVICE_OFFSET,a3]
    rts
    AllAsked:
    bclr #AdbTransfer::ASKING_ALL_BIT,[AdbVariable::TRANSFER,a3]
    bra Next
    AskAll:
    bclr #AdbFlag::SERVICE_BIT,[AdbVariable::FLAGS,a3]
    move.b #NEW_TRANSFER | 1 << AdbTransfer::ASKING_ALL_BIT,[AdbVariable::TRANSFER,a3]
    move.b [2,a3],d0
    lsl.b #4,d0
    ori.w #AdbCommand::TALK,d0
    move.b d0,[AdbVariable::COMMAND,a3]
    lea [AdbVariable::DATA,a3],a0
    move.l a0,[AdbVariable::BYTES,a3]
    move.b #ADB_BYTES,[AdbVariable::LENGTH,a3]
    move.l [4,a3],[AdbVariable::ROUTINE,a3]
    move.l [8,a3],[AdbVariable::ROUTINE_DATA,a3]
    move.b #AdbDevice::SIZE,[AdbVariable::DEVICE_OFFSET,a3]
    bsr.w SendBusCommand
    bsr.w StartCommandState
    rts
    TakeRequest:
    move.b #NEW_TRANSFER,[AdbVariable::TRANSFER,a3]
    bclr #AdbFlag::BUSY_BIT,[AdbVariable::FLAGS,a3]
    bsr.w NextRequest
    bsr.w AskWithRegisters
    rts
.endproc

;; Has the transceiver keep asking the device that the last command was for, or the mouse if that one isn't in the
;; table.
;; In: a3 = <AdbVariable>
;; Out: d0-d1, a0-a1 = changed
.proc PollLast
    move.b #NEW_TRANSFER | 1 << AdbTransfer::POLLING_BIT,[AdbVariable::TRANSFER,a3]
    lea [AdbVariable::DATA,a3],a0
    move.l a0,[AdbVariable::POLL_BYTES,a3]
    move.l a0,[AdbVariable::BYTES,a3]
    move.b [AdbVariable::LENGTH,a3],[AdbVariable::POLL_LENGTH,a3]
    move.b [AdbVariable::COMMAND,a3],d0
    andi.b #$F0,d0
    lsr.b #4,d0
    jsr [FindDevice,pc]
    beq Known
    move.b #3,d0
    move.b #MOUSE_ADDRESS << 4 | AdbCommand::TALK,[AdbVariable::COMMAND,a3]
    jsr [FindDevice,pc]
    Known:
    movea.l [AdbDevice::ROUTINE,a1],a0
    move.l a0,[AdbVariable::POLL_ROUTINE,a3]
    move.l a0,[AdbVariable::ROUTINE,a3]
    movea.l [AdbDevice::ROUTINE_DATA,a1],a0
    move.l a0,[AdbVariable::POLL_DATA,a3]
    move.l a0,[AdbVariable::ROUTINE_DATA,a3]
    move.b [AdbVariable::COMMAND,a3],d0
    andi.b #$F0,d0
    ori.b #AdbCommand::TALK,d0
    move.b d0,[AdbVariable::COMMAND,a3]
    move.b d0,[AdbVariable::POLL_COMMAND,a3]
    bsr.w SendBusCommand
    bsr.w StartCommandState
    rts
.endproc

;; Takes the byte that came, or sends the next one. It sends one more than <AdbVariable::LENGTH>, but of eight the last
;; only gets into the shift register, as nothing tells the transceiver of it.
;; In: a1 = the VIA, a3 = <AdbVariable>
;; Out: zero = set after the eighth byte, or when one more than the length was sent, d0, a0 = changed
.proc MoveByte
    movea.l [AdbVariable::BYTES,a3],a0
    move.b [AdbVariable::COUNT,a3],d0
    ext.w d0
    btst #ShiftRegister::OUT_BIT,[Via::AUXILIARY_CONTROL,a1]
    bne Send
    move.b [Via::SHIFT,a1],[0,a0,d0.w]
    addq.w #1,d0
    move.b d0,[AdbVariable::COUNT,a3]
    bra Moved
    Send:
    cmp.b [AdbVariable::LENGTH,a3],d0
    bgt AllSent
    move.b [0,a0,d0.w],[Via::SHIFT,a1]
    addq.w #1,d0
    move.b d0,[AdbVariable::COUNT,a3]
    Moved:
    cmpi.b #8,d0
    rts
    AllSent:
    subq.w #1,d0
    move.b d0,[AdbVariable::COUNT,a3]
    moveq #0,d0
    rts
.endproc

;; Sends a command to a device, or puts it in the queue while the bus is busy: the ADBOp trap. The block at A0 has three
;; longs: where a length and the bytes are, the routine to call afterwards, and what that gets in A2.
;; In: d0 = the command, an address in its high four bits and <AdbCommand> in the low ones, a byte, a0 = the block
;; Out: d0 = 0, or -1 if the queue is full
;; Keeps: d1-d7, a0-a4
.proc AskDevice
    movem.l a0-a4,-[a7]
    movea.l [4,a0],a1
    movea.l [8,a0],a2
    movea.l [a0],a0
    bra AskWithRegisters::RegistersKept
.endproc

;; What <AskDevice> does, with the block in registers.
;; In: d0 = the command, a0 = where the length and the bytes are, a1 = the routine, a2 = what it gets
;; Out: d0 = 0, or -1 if the queue is full
;; Keeps: d1-d7, a0-a4
.proc AskWithRegisters
    movem.l a0-a4,-[a7]
    RegistersKept:
    movea.l [AdbVariables].w,a3
    bclr #AdbFlag::ANSWER_WAITING_BIT,[AdbVariable::FLAGS,a3]
    btst #AdbState::IDLE,[AdbVariable::STATE,a3]
    beq StateKnown
    movea.l [ViaAddress].w,a4
    btst #ADB_INTERRUPT_BIT,[a4]
    bne StateKnown
    bset #AdbFlag::ANSWER_WAITING_BIT,[AdbVariable::FLAGS,a3]
    StateKnown:
    bset #AdbFlag::BUSY_BIT,[AdbVariable::FLAGS,a3]
    bne Queue
    btst #AdbFlag::ANSWER_WAITING_BIT,[AdbVariable::FLAGS,a3]
    beq SendNow
    Queue:
    btst #AdbFlag::FULL_BIT,[AdbVariable::FLAGS,a3]
    beq HasRoom
    moveq #-1,d0
    bra Done
    HasRoom:
    bsr.w AddRequest
    moveq #0,d0
    bra Done
    SendNow:
    bsr StartCommandState
    move.b [a0]+,[AdbVariable::LENGTH,a3]
    move.l a0,[AdbVariable::BYTES,a3]
    move.b d0,[AdbVariable::COMMAND,a3]
    move.l a1,[AdbVariable::ROUTINE,a3]
    move.l a2,[AdbVariable::ROUTINE_DATA,a3]
    bsr.w SendBusCommand
    moveq #0,d0
    Done:
    movem.l [a7]+,a0-a4
    rts
.endproc

;; Calls the transfer's routine, if it has one, with the command in D0, A0 at the length that was transferred and the
;; bytes, the routine's own address in A1 and its data in A2.
;; Keeps: d0, a0-a3
.proc CallRoutine
    movem.l d0/a0-a3,-[a7]
    movea.l [AdbVariables].w,a3
    move.l [AdbVariable::ROUTINE,a3],d0
    beq Done
    movea.l d0,a1
    movea.l [AdbVariable::BYTES,a3],a0
    move.b -[a0],d0
    move.b [AdbVariable::COUNT,a3],d0
    move.b d0,[a0]
    move.b [AdbVariable::COMMAND,a3],d0
    movea.l [AdbVariable::ROUTINE_DATA,a3],a2
    jsr [a1]
    Done:
    movem.l [a7]+,d0/a0-a3
    rts
.endproc

;; Tells the transceiver that a command comes.
;; In: a3 = <AdbVariable>
;; Keeps: d0-d7, a0-a7
.proc StartCommandState
    movem.l d0-d1/a1,-[a7]
    moveq #0,d0
    bra StartIdleState::SetState
.endproc

;; Tells the transceiver that the first byte of a pair comes.
;; In: a3 = <AdbVariable>
;; Keeps: d0-d7, a0-a7
.proc StartEvenState
    movem.l d0-d1/a1,-[a7]
    moveq #1,d0
    bra StartIdleState::SetState
.endproc

;; Tells the transceiver that the second byte of a pair comes.
;; In: a3 = <AdbVariable>
;; Keeps: d0-d7, a0-a7
.proc StartOddState
    movem.l d0-d1/a1,-[a7]
    moveq #2,d0
    bra StartIdleState::SetState
.endproc

;; Tells the transceiver to keep asking.
;; In: a3 = <AdbVariable>
;; Keeps: d0-d7, a0-a7
.proc StartIdleState
    movem.l d0-d1/a1,-[a7]
    moveq #3,d0
    SetState:
    movea.l [ViaAddress].w,a1
    move sr,-[a7]
    ori #$0300,sr
    clr.b [AdbVariable::STATE,a3]
    bset d0,[AdbVariable::STATE,a3]
    lsl.b #4,d0
    move.b [a1],d1
    andi.b #~(%11 << ADB_STATE_SHIFT) & $FF,d1
    or.b d0,d1
    move.b d1,[a1]
    move [a7]+,sr
    movem.l [a7]+,d0-d1/a1
    rts
.endproc

;; Gives a command to the shift register, for the transceiver to take when it is told of it (<StartCommandState>).
;; In: d0 = the command, a byte, a3 = <AdbVariable>
;; Out: a1 = the VIA
;; Keeps: d0-d7, a0, a2-a7
.proc SendBusCommand
    bset #AdbFlag::BUSY_BIT,[AdbVariable::FLAGS,a3]
    movea.l [ViaAddress].w,a1
    move sr,-[a7]
    ori #$0300,sr
    andi.b #ShiftRegister::OTHERS_MASK,[Via::AUXILIARY_CONTROL,a1]
    move.l [a7],[a7]
    ori.b #ShiftRegister::OUT_BY_BUS,[Via::AUXILIARY_CONTROL,a1]
    move.l [a7],[a7]
    move.b d0,[Via::SHIFT,a1]
    move [a7]+,sr
    rts
.endproc

;; Puts the command that was sent back into the queue.
;; In: a3 = <AdbVariable>
;; Out: d0 = the command, a0 = its length and bytes
;; Keeps: d1-d7, a1-a7
.proc PutBack
    movem.l a1-a2,-[a7]
    movea.l [AdbVariable::BYTES,a3],a0
    move.b -[a0],d0
    move.b [AdbVariable::COMMAND,a3],d0
    movea.l [AdbVariable::ROUTINE,a3],a1
    movea.l [AdbVariable::ROUTINE_DATA,a3],a2
    bsr AddRequest
    movem.l [a7]+,a1-a2
    rts
.endproc

;; Makes the transfer that of the device that the transceiver keeps asking.
;; In: a3 = <AdbVariable>
;; Keeps: d0-d7, a0-a7
.proc TakePollBack
    move.b [AdbVariable::POLL_COMMAND,a3],[AdbVariable::COMMAND,a3]
    move.b [AdbVariable::POLL_LENGTH,a3],[AdbVariable::LENGTH,a3]
    move.l [AdbVariable::POLL_BYTES,a3],[AdbVariable::BYTES,a3]
    move.l [AdbVariable::POLL_ROUTINE,a3],[AdbVariable::ROUTINE,a3]
    move.l [AdbVariable::POLL_DATA,a3],[AdbVariable::ROUTINE_DATA,a3]
    rts
.endproc

;; Puts a request in the queue, or forgets it when the queue is full.
;; In: d0 = the command, a0 = where its length and bytes are, a1 = its routine, a2 = what that gets, a3 = <AdbVariable>
;; Keeps: d0-d7, a0-a7
.proc AddRequest
    move.l a4,-[a7]
    btst #AdbFlag::FULL_BIT,[AdbVariable::FLAGS,a3]
    bne Done
    bclr #AdbFlag::EMPTY_BIT,[AdbVariable::FLAGS,a3]
    movea.l [AdbVariable::NEXT_FREE,a3],a4
    move.b d0,[a4]
    move.l a0,[AdbRequest::BYTES,a4]
    move.l a1,[AdbRequest::ROUTINE,a4]
    move.l a2,[AdbRequest::ROUTINE_DATA,a4]
    adda.w #AdbRequest::SIZE,a4
    cmpa.l [AdbVariable::QUEUE_END,a3],a4
    blt NotAtEnd
    movea.l [AdbVariable::QUEUE_START,a3],a4
    NotAtEnd:
    cmpa.l [AdbVariable::NEXT_REQUEST,a3],a4
    bne NotFull
    bset #AdbFlag::FULL_BIT,[AdbVariable::FLAGS,a3]
    NotFull:
    move.l a4,[AdbVariable::NEXT_FREE,a3]
    Done:
    movea.l [a7]+,a4
    rts
.endproc

;; Takes the next request from the queue, if there is one.
;; In: a3 = <AdbVariable>
;; Out: d0 = the command, a byte, a0 = where its length and bytes are, a1 = its routine, a2 = what that gets
;; Keeps: d1-d7, a3-a7
.proc NextRequest
    move.l a4,-[a7]
    btst #AdbFlag::EMPTY_BIT,[AdbVariable::FLAGS,a3]
    bne Done
    movea.l [AdbVariable::NEXT_REQUEST,a3],a4
    move.b [a4],d0
    movea.l [AdbRequest::BYTES,a4],a0
    movea.l [AdbRequest::ROUTINE,a4],a1
    movea.l [AdbRequest::ROUTINE_DATA,a4],a2
    adda.w #AdbRequest::SIZE,a4
    cmpa.l [AdbVariable::QUEUE_END,a3],a4
    blt NotAtEnd
    movea.l [AdbVariable::QUEUE_START,a3],a4
    NotAtEnd:
    cmpa.l [AdbVariable::NEXT_FREE,a3],a4
    bne NotEmpty
    bset #AdbFlag::EMPTY_BIT,[AdbVariable::FLAGS,a3]
    NotEmpty:
    move.l a4,[AdbVariable::NEXT_REQUEST,a3]
    Done:
    movea.l [a7]+,a4
    rts
.endproc

;; What a mouse gave: posts an event when the button has changed, and adds the movement to
;; <MouseMoved>.
;; In: a3 = <AdbVariable>, with the button in bit 7 of the first byte, 0 while it is down, and in the bits below the
;;   movement down, and then across, in two's complement
;; Out: d0-d2, a0 = changed
.proc MouseAnswer
    moveq #1,d0
    move.b [AdbVariable::DATA,a3],d2
    bpl ButtonRead
    moveq #MOUSE_UP,d0
    ButtonRead:
    move.b [MouseButton].w,d1
    eor.b d2,d1
    bpl ButtonDone
    move.l [Ticks].w,d1
    sub.l [MouseButtonTicks].w,d1
    cmpi.l #1,d1
    blt ButtonDone
    add.l d1,[RndSeed].w
    move.l [Ticks].w,[MouseButtonTicks].w
    andi.b #$80,d2
    move.b d2,[MouseButton].w
    movea.l d0,a0
    moveq #0,d0
    Trap PostEvent
    ButtonDone:
    moveq #$7F,d0
    and.b [AdbVariable::DATA,a3],d0
    add.b d0,d0
    asr.b #1,d0
    ext.w d0
    beq DownDone
    add.w d0,[MouseMoved].w
    move.b [CursorFollows].w,[CursorMoved].w
    DownDone:
    moveq #$7F,d0
    and.b [AdbVariable::DATA + 1,a3],d0
    add.b d0,d0
    asr.b #1,d0
    ext.w d0
    beq Done
    add.w d0,[MouseMoved + 2].w
    move.b [CursorFollows].w,[CursorMoved].w
    Done:
    rts
.endproc

;; What a keyboard gave, the codes of up to two keys: notes them, and posts their events. The resource 'KMAP' gives the
;; key's code for the system, and some keys a command that goes back to the keyboard, as for its lights.
;; In: a0 = the length and the bytes, a2 = <AdbKeyboard>, d0 = the command that it answered
;; Out: d0-d3, a0-a1 = changed
.proc KeyboardAnswer
    move.l a2,d3
    beq.w Done
    movea.l a0,a1
    lsr.w #4,d0
    moveq #$0F,d1
    and.l d1,d0
    move.l d0,d3

    ; D3 gets the handler, the first address and the address, and room for the key's code.
    lea [-$0A,a7],a7
    movea.l a7,a0
    Trap GetADBInfo
    ror.l #8,d3
    move.w [a7]+,d3
    addq.l #8,a7
    swap d3
    move.b [1,a1],d0
    move.b [2,a1],-[a7]
    bsr TakeKey
    move.b [a7]+,d0

    ; Bit 7 is set when the key went up, and $FF is for no key.
    TakeKey:
    cmpi.b #NO_KEY,d0
    beq.w Done
    clr.l [HeldKeyMessage].w
    moveq #$7F,d1
    and.b d0,d1
    movea.l [a2],a1
    move.b [KeyCodes::CODES,a1,d1.w],d3
    bpl NoteKey
    bclr #7,d3
    lea [KeyCodes::EXCEPTIONS,a1],a0
    move.w [a0]+,d2
    beq NoteKey
    subq.w #1,d2
    NextException:
    cmp.b [a0]+,d0
    beq.w Exception
    move.b [1,a0],d1
    lea [2,a0,d1.w],a0
    dbf d2,NextException
    NoteKey:
    moveq #0,d2
    move.b d3,d2
    lsr.w #3,d2
    tst.b d0
    bmi WentUp
    bset d3,[AdbKeyboard::HELD,a2,d2.w]
    bra Noted
    WentUp:
    bclr d3,[AdbKeyboard::HELD,a2,d2.w]
    bset #7,d3
    Noted:
    movem.l [AdbKeyboard::HELD,a2],d0-d2/a0
    movem.l d0-d2/a0,[KeysHeld].w
    move.l d3,d0
    lsr.l #8,d0
    move.b d0,[LastKeyboard].w
    swap d0
    move.b d0,[KbdType].w
    move.w [AdbKeyboard::HELD + 6,a2],d0
    rol.w #1,d0
    subq.l #4,a7
    move.l [AdbKeyboard::CHARACTERS,a2],-[a7]
    move.w d3,-[a7]
    move.b d0,[a7]
    pea [AdbKeyboard::KEY_STATE,a2]
    Trap KeyTrans
    move.w [a7]+,d0
    beq SecondCharacter
    bsr PostKey
    SecondCharacter:
    move.w [a7]+,d0
    beq Done

    ; The event's message: the address, the key's code and the character.
    PostKey:
    ror.w #8,d0
    swap d0
    move.w d3,d0
    rol.l #8,d0
    tst.b d3
    bmi PostKeyUp
    move.l [Ticks].w,d1
    move.l d1,[KeyDownTicks].w
    move.l d1,[KeyRepeatTicks].w
    move.l d0,[HeldKeyMessage].w
    movea.w #KEY_DOWN,a0
    Trap PostEvent
    Done:
    rts
    PostKeyUp:
    movea.w #KEY_UP,a0
    bclr #$0F,d0
    Trap PostEvent
    rts

    ; With bit 7, the key's state stays as it was, down or up. The rest is as for any key, with that state.
    Exception:
    move.b [a0]+,d1
    bpl StateKnown
    moveq #0,d2
    move.b d3,d2
    lsr.w #3,d2
    btst d3,[AdbKeyboard::HELD,a2,d2.w]
    seq d0
    StateKnown:
    moveq #$0F,d2
    and.b d1,d2
    beq Done
    tst.b [AdbKeyboard::NO_COMMANDS,a2]
    bne.w NoteKey

    ; A command that takes a register back first asks for it, and then changes some of its bits.
    movem.l d0/a1,-[a7]
    move.l a0,-[a7]
    cmpi.b #AdbCommand::TALK,d2
    bge AsksFirst
    pea [FreeKeyBuffer,pc]
    bra FindBuffer
    AsksFirst:
    pea [ChangeRegister,pc]
    FindBuffer:
    lea [AdbKeyboard::BUFFERS,a2],a1
    move.b [a1]+,d1
    beq CommandDone
    subq.w #1,d1
    NextBuffer:
    tst.b [a1]+
    beq BufferFound
    lea [9,a1],a1
    dbf d1,NextBuffer
    bra CommandDone
    BufferFound:
    move.b d0,[-1,a1]
    bset #1,[-1,a1]
    move.l a1,-[a7]
    move.b [a0],d1
    cmpi.b #8,d1
    bls CopyLimited
    moveq #8,d1
    CopyLimited:
    move.b [a0]+,[a1]+ ; one more than the bytes, with the length before them
    dbf d1,CopyLimited
    move.w d3,d0
    clr.b d0
    lsr.w #4,d0
    or.b d2,d0
    movea.l a7,a0
    Trap ADBOp
    bne NotSent
    addq.l #4,a7
    CommandDone:
    addq.l #8,a7
    movem.l [a7]+,d0/a1
    bra.w NoteKey
    NotSent:
    movea.l [a7]+,a1
    clr.b [-1,a1]
    bra CommandDone
.endproc

;; What a register was that a key's command changes: sets the command's bits in it if the key went up, or clears them if
;; it went down, and sends it back.
;; In: d0 = the command, a0 = the buffer's length and bytes, a2 = the length and the bits to change
;; Out: d0-d2, a0-a2 = changed
.proc ChangeRegister
    movea.l a0,a1
    moveq #0,d1
    move.b [a1]+,d1
    move.b [a2]+,d2
    cmp.b d2,d1
    bls LengthKnown
    move.b d2,d1
    LengthKnown:
    tst.b [-1,a0]
    bpl CountClear
    bra CountSet
    SetBits:
    move.b [a2]+,d2
    or.b d2,[a1]+
    CountSet:
    dbf d1,SetBits
    bra SendIt
    ClearBits:
    move.b [a2]+,d2
    not.b d2
    and.b d2,[a1]+
    CountClear:
    dbf d1,ClearBits
    SendIt:
    clr.l -[a7]
    pea [FreeKeyBuffer,pc]
    move.l a0,-[a7]
    movea.l a7,a0
    bclr #2,d0
    Trap ADBOp

    ; This is the wrong way round: it frees the buffer when the command was taken, before it is sent, and never when the
    ; queue was full.
    bne NotTaken
    movea.l [a7],a0
    clr.b [-1,a0]
    NotTaken:
    lea [$0C,a7],a7
    rts
.endproc

;; Frees a command's buffer after it was sent.
;; In: a0 = its length and bytes
;; Keeps: d0-d7, a0-a7
.proc FreeKeyBuffer
    clr.b [-1,a0]
    rts
.endproc

;; Finds the devices on the bus again, and runs their drivers: the ADBReInit trap.
;; Keeps: d0-d4, a0-a3
.proc RestartBus
    movem.l d0-d4/a0-a3,-[a7]
    movea.l [AdbVariables].w,a3
    move.w #$5B,d0
    movea.l a3,a0
    Clear:
    clr.l [a0]+
    dbf d0,Clear
    bsr.w FindDevices
    bsr StartDrivers
    movem.l [a7]+,d0-d4/a0-a3
    rts
.endproc

;; Runs the driver of each device, a resource 'ADBS' whose number is the device's first address. It gets the address in
;; D0 and the handler in D1.
.proc StartDrivers
    Trap CountADBs
    move.w d0,d3
    beq Return
    moveq #1,d4
    link a6,#-$0C
    Next:
    lea [-$0C,a6],a0
    move.w d4,d0
    Trap GetIndADB
    move.b d0,[-2,a6]
    bmi Done
    subq.l #4,a7
    move.l #'A' << 24 | 'D' << 16 | 'B' << 8 | 'S',-[a7]
    clr.w -[a7]
    move.b [-$0B,a6],[1,a7]
    Trap GetResource
    move.l [a7],d1
    bne Loaded
    addq.w #4,a7
    bra Done
    Loaded:
    Trap DetachResource
    movea.l d1,a0
    move.l [a0],d0
    and.l [Lo3Bytes].w,d0
    movea.l d0,a0
    move.b [-2,a6],d0
    move.b [-$0C,a6],d1
    jsr [a0]
    Done:
    addq.w #1,d4
    cmp.w d4,d3
    bge Next
    unlk a6
    Return:
    rts
.endproc

;; Counts the devices on the bus: the CountADBs trap.
;; Out: d0 = how many, a word, d1, a1 = changed
.proc CountDevices
    moveq #ADB_DEVICES,d1
    move.w d1,d0
    movea.l [AdbVariables].w,a1
    bra Look
    Next:
    adda.w #AdbDevice::SIZE,a1
    Look:
    tst.b [AdbDevice::ADDRESS,a1]
    dbeq d1,Next
    sub.w d1,d0
    rts
.endproc

;; Gives a device by its number: the GetIndADB trap.
;; In: d0 = its number from 1 on, a word, a0 = where ten bytes go: the handler, the first address, the routine and what
;;   that gets
;; Out: d0 = its address, or 0 if there aren't that many devices, or -1 for a number under 1 or over <ADB_DEVICES>,
;;   a0-a1 = changed
.proc DeviceByNumber
    tst.w d0
    ble FindDevice::NotFound
    cmpi.w #ADB_DEVICES,d0
    bgt FindDevice::NotFound
    movea.l [AdbVariables].w,a1
    mulu #AdbDevice::SIZE,d0
    lea [-AdbDevice::SIZE,a1,d0.l],a1
    moveq #0,d0
    move.b [AdbDevice::ADDRESS,a1],d0
    GiveDevice:
    move.b [a1],[a0]+
    move.b [AdbDevice::FIRST_ADDRESS,a1],[a0]+
    move.l [AdbDevice::ROUTINE,a1],[a0]+
    move.l [AdbDevice::ROUTINE_DATA,a1],[a0]
    rts
.endproc

;; Gives a device by its address: the GetADBInfo trap.
;; In: d0 = its address, a byte, a0 = where ten bytes go, as for <DeviceByNumber>
;; Out: d0 = 0, or -1 if there is no device, d1, a0-a1 = changed
.proc DeviceByAddress
    bsr FindDevice
    beq DeviceByNumber::GiveDevice
    rts
.endproc

;; Sets a device's routine: the SetADBInfo trap.
;; In: d0 = its address, a byte, a0 = the routine's address and what it gets, two longs
;; Out: d0 = 0, or -1 if there is no device, d1, a0-a1 = changed
.proc SetDevice
    bsr FindDevice
    bne Return
    move.l [a0]+,[AdbDevice::ROUTINE,a1]
    move.l [a0],[AdbDevice::ROUTINE_DATA,a1]
    Return:
    rts
.endproc

;; Finds a device's entry.
;; In: d0 = its address, a byte
;; Out: d0 = 0, or -1 for none, zero = set if there is one, a1 = its <AdbDevice>, or the first free entry, d1 = changed
;; Keeps: d2-d7, a0, a2-a7
.proc FindDevice
    moveq #ADB_DEVICES,d1
    movea.l [AdbVariables].w,a1
    bra Look
    Next:
    adda.w #AdbDevice::SIZE,a1
    Look:
    cmp.b [AdbDevice::ADDRESS,a1],d0
    beq Found
    tst.b [AdbDevice::ADDRESS,a1]
    dbeq d1,Next
    NotFound:
    moveq #-1,d0
    rts
    Found:
    moveq #0,d0
    rts
.endproc

;; Adds a keyboard and a mouse if none answered.
;; Out: d0-d1, a0-a1 = changed
.proc AddUsualDevices
    moveq #KEYBOARD_ADDRESS,d0
    bsr FindDevice
    tst.b d0
    beq HasKeyboard
    move.b #1,[a1]
    move.b #KEYBOARD_ADDRESS,[AdbDevice::FIRST_ADDRESS,a1]
    move.b #KEYBOARD_ADDRESS,[AdbDevice::ADDRESS,a1]
    lea [KeyboardAnswer,pc],a0
    move.l a0,[AdbDevice::ROUTINE,a1]
    HasKeyboard:
    moveq #MOUSE_ADDRESS,d0
    bsr FindDevice
    beq HasMouse
    move.b #1,[a1]
    move.b #MOUSE_ADDRESS,[AdbDevice::FIRST_ADDRESS,a1]
    move.b #MOUSE_ADDRESS,[AdbDevice::ADDRESS,a1]
    lea [MouseAnswer,pc],a0
    move.l a0,[AdbDevice::ROUTINE,a1]
    HasMouse:
    rts
.endproc

;; Makes an <AdbKeyboard> for each keyboard, with the ROM's resources 'KCHR' 0 and 'KMAP' 0.
;; Out: d0-d2, a0-a2 = changed
.proc StartKeyboards
    moveq #ADB_DEVICES,d1
    movea.l [AdbVariables].w,a1
    bra Look
    Next:
    adda.w #AdbDevice::SIZE,a1
    Look:
    moveq #KEYBOARD_ADDRESS,d0
    cmp.b [AdbDevice::FIRST_ADDRESS,a1],d0
    bne Done
    moveq #AdbKeyboard::SIZE,d0
    Trap NewPtr, IN_SYSTEM | CLEAR
    movea.l a0,a2
    move.b #2,[AdbKeyboard::BUFFERS,a2]
    subq.l #4,a7
    move.l #'K' << 24 | 'C' << 16 | 'H' << 8 | 'R',-[a7]
    clr.w -[a7]
    move.w #$FFFF,[RomMapInsert].w
    Trap GetResource
    move.l [a7]+,d0
    beq Done
    movea.l d0,a0
    move.l [a0],[AdbKeyboard::CHARACTERS,a2]
    subq.l #4,a7
    move.l #'K' << 24 | 'M' << 16 | 'A' << 8 | 'P',-[a7]
    clr.w -[a7]
    move.w #$FFFF,[RomMapInsert].w
    Trap GetResource
    move.l [a7]+,d0
    beq Done
    movea.l d0,a0
    move.l [a0],[a2]
    move.l a2,[AdbDevice::ROUTINE_DATA,a1]
    move.b [a1],[KbdType].w
    move.b [AdbDevice::ADDRESS,a1],[LastKeyboard].w
    Done:
    dbf d1,Next
    rts
.endproc

;; Translates a key into characters with a resource 'KCHR': the KeyTrans trap. A dead key gives nothing until the next
;; key, which it changes.
;; In: 4(a7) = the address of the state of dead keys, a long that is 0 at the start, 8(a7) = the key: its code, bit 7
;;   set when it went up, and the modifier keys in the high byte, a word, 10(a7) = the resource's address
;; Out: a7 = after the three, (a7) = a character in each word, or 0
;; Keeps: d3-d7, a2-a6
.proc TranslateKey
    move.l [a7]+,d0
    movea.l [a7]+,a0
    move.w [a7]+,d1
    movea.l [a7]+,a1
    move.l d0,-[a7]
    movem.l d3/a2,-[a7]
    move.w d1,d2
    lsr.w #8,d2
    move.b [KeyCharacters::MODIFIERS,a1,d2.w],d2
    moveq #$7F,d0

    ; The table for the modifier keys, and its entry for the key.
    and.b d1,d0
    ext.w d1
    ext.l d1
    move.b d2,d1
    lsl.w #8,d1
    move.b d0,d1
    lsl.w #7,d2
    or.b d1,d2
    adda.w #KeyCharacters::TABLES,a1
    move.b [0,a1,d2.w],d0
    beq NoCharacter
    tst.l d1
    bmi Done
    move.l [a0],d3
    beq Done
    clr.l [a0]
    lea [0,a1,d3.l],a2
    move.w [a2]+,d2
    beq NoPair
    subq.w #1,d2
    NextPair:
    cmp.b [a2]+,d0
    beq PairFound
    addq.l #1,a2
    dbf d2,NextPair
    NoPair:
    swap d0 ; the dead key's own character comes first
    move.w [a2],d0
    swap d0
    bra Done
    PairFound:
    move.b [a2],d0
    bra Done

    ; No character: perhaps a dead key. Its records follow the tables.
    NoCharacter:
    move.w [KeyCharacters::TABLE_COUNT - KeyCharacters::TABLES,a1],d3
    lsl.w #7,d3
    lea [0,a1,d3.w],a2
    move.w [a2]+,d2
    beq Done
    subq.w #1,d2
    NextDeadKey:
    cmp.w [a2]+,d1
    beq DeadKeyFound
    move.w [a2]+,d3
    lsl.w #1,d3
    lea [2,a2,d3.w],a2
    dbf d2,NextDeadKey
    Done:
    movem.l [a7]+,d3/a2
    move.l d0,[4,a7]
    rts

    ; After another dead key, that one's own character comes. Then the state is this one's record, if it has pairs.
    DeadKeyFound:
    tst.l d1
    bmi DeadKeyUp
    move.l [a0],d3
    beq NoneBefore
    moveq #0,d2
    move.w [0,a1,d3.l],d2
    lsl.w #1,d2
    add.l d2,d3
    move.w [2,a1,d3.l],d0
    NoneBefore:
    tst.w [a2]
    beq WithoutPairs
    move.l a2,d2
    sub.l a1,d2
    move.l d2,[a0]
    bra Done
    WithoutPairs:
    clr.l [a0]
    swap d0
    move.w [2,a2],d0
    bra Done
    DeadKeyUp:
    move.w [a2]+,d3
    lsl.w #1,d3
    move.w [0,a2,d3.w],d0
    bra Done
.endproc

;; Forgets the keys that were held: <KeysHeld>, <LastKeyboard>, which follows it, and <HeldKeyMessage>.
;; Keeps: d1-d7, a1-a7
.proc ClearKeys
    lea [KeysHeld].w,a0
    moveq #(16 + 2) / 2 - 1,d0
    NextWord:
    clr.w [a0]+
    dbf d0,NextWord
    clr.l [HeldKeyMessage].w
    rts
.endproc
