; retrocore: style=strict
;; The devices that ask for service ($80FC-$829D).

;; SRQPoll: puts a device in the list for <ServiceRequestHandler>, after its register 3 has answered.
;;
;; When the microcontroller does not answer in time, the page zero of the function is one byte too high as it returns,
;; and the call does not come back to the caller.
;; The stack has the completion routine's address, then the device's address and register.
;; In: A, X, Y = 16 bits wide
;; Out: A = 0 or the error, carry = set for an error
.proc PollDevice
    .a16
    .i16
    phd
    php
    phb
    jsr OpenFrame
    .a8
    tcs

    ; The completion routine's address has 24 bits.
    lda ArgumentPointer + 3
    bne Busy
    jsr TakeWaitingResponse
    bcs Busy

    ; The device's register 3 answers when there is a device.
    lda Command
    and #%00001111
    ora #ADB_COMMAND_TALK | ADB_REGISTER_3
    jsr SendByte
    bcs Busy

    ; The answer goes to <PollResponse>.
    rep #%00100000
    .a16
    tdc
    adc #PollResponse
    tcd
    sep #%00100000
    .a8
    jsr ReadResponse
    php
    rep #%00100000
    .a16
    tdc
    sbc #PollResponse - 1
    tcd
    sep #%00100000
    .a8
    plp
    bcs Busy

    ; A device sends 2 bytes at least.
    lda PollResponse + ResponseCount
    beq NoDevice

    ; There is room for 16.
    lda a:AdbDevices
    cmp #DEVICE_LIMIT
    bcs ListFull

    ; The new one is the last. The turns start again.
    tay
    asl a
    asl a
    xba
    lda #0
    xba
    tax
    iny
    tya
    sta a:DevicesToTry
    sta a:AdbDevices
    lda Command
    sta a:DeviceList,x
    lda ArgumentPointer
    sta a:DeviceList + 1,x
    lda ArgumentPointer + 1
    sta a:DeviceList + 2,x
    lda ArgumentPointer + 2
    sta a:DeviceList + 3,x
    stz a:NextDevice
    stz a:LastDevice
    jsr EndCommand
    ldx #6
    jmp ReturnGood

    ;; The device did not send anything: the address has none.
    NoDevice:
    jsr EndCommand
    ldy #<ADB_ERROR_NO_DEVICE
    bra ReturnError

    ;; The list is full.
    ListFull:
    jsr EndCommand
    ldy #<ADB_ERROR_LIST_FULL
    bra ReturnError

    ;; The completion routine's address is not valid, or the microcontroller does not answer.
    Busy:
    jsr EndCommand
    ldy #<ADB_ERROR_INCOMPLETE

    ;; Returns with the error in Y.
    ReturnError:
    ldx #6
    jmp ReturnGood::ReturnError
.endproc
.i8

;; The handler of a request for service: asks the next device of the list for its data, without a wait. <DeviceAnswered>
;; goes on when the answer is there.
;;
;; The request does not say which device it comes from. So the handler tries one after another, one for each request.
;; When all of the list have had their turn since the last one that had data, the request is from a device that is not
;; in the list: then no device but the keyboard may ask for service any more, until those in the list may again.
;;
;; While a command waits for its answer, the handler does nothing.
;; Out: carry = clear
.proc ServiceRequestHandler
    .a16
    .i16
    phd
    php
    phb
    rep #%00110000
    jsr OpenFrame
    .a8
    tcs

    ; A command waits.
    lda a:AdbState
    bmi Done

    ; Each device has had its turn.
    dec a:DevicesToTry
    bmi AllTried

    ; After the last device the first is next.
    lda a:NextDevice
    cmp a:AdbDevices
    bcc CallDevice
    lda #0
    sta a:NextDevice

    ;; Asks the device with the number in A.
    CallDevice:
    inc a:NextDevice
    asl a
    asl a
    xba
    lda #0
    xba
    tax

    ; The answer goes to <DeviceAnswered>.
    ldy #DeviceAnswered
    sty a:CompletionJump + 1
    lda #FIRMWARE_BANK >> 16
    sta a:CompletionJump + 3
    lda a:DeviceList,x
    ora #ADB_COMMAND_TALK
    sta AdbData
    lda #ADB_WAITS
    tsb a:AdbState

    ;; The end.
    Done:
    rep #%00110000
    .a16
    jmp ReturnFromHandler

    ;; No device of the list had data: stops the requests of the addresses 15 to 0, but for the keyboard's 2.
    AllTried:
    .a8
    lda #15
    sta a:NextDevice

    ;; The next address.
    StopNext:
    lda a:NextDevice

    ; The keyboard keeps its requests: address 1 has the command twice.
    cmp #KEYBOARD_ADDRESS
    bne SendStop
    dec a

    ;; Sends the command.
    SendStop:
    ora #ADB_COMMAND_STOP_REQUESTS
    jsr StartCommand::Send
    dec a:NextDevice
    bpl StopNext
    lda a:AdbDevices
    sta a:NextDevice

    ;; Lets the next device of the list, from the last, ask again.
    LetNext:
    dec a:NextDevice
    lda a:NextDevice
    bmi Restart
    asl a
    asl a
    xba
    lda #0
    xba
    tay
    lda a:DeviceList,y
    and #%00001111
    ora #ADB_COMMAND_LET_REQUESTS
    jsr StartCommand::Send
    bra LetNext

    ;; Goes on with the last device that had data, with a turn for each.
    Restart:
    lda a:LastDevice
    sta a:NextDevice
    lda a:AdbDevices
    sta a:DevicesToTry
    bra Done
.endproc
.i8

;; What <ResponseHandler> calls for the handler's command: calls the device's completion routine when it sent data.
;; In: D = the response's bytes, as <ResponseCount> has them, with the pointer to them on the stack for the completion
;;   routine
;; In: A, X, Y = 8 bits wide
;; Out: carry = clear
.proc DeviceAnswered
    ; A device without data does not count.
    lda ResponseCount
    beq Done

    ; The completion routine's RTL goes to <Done>.
    phk
    per Done - 1

    ; All have a turn again: the next is the one after this.
    lda a:AdbDevices
    sta a:DevicesToTry
    lda a:NextDevice
    dec a
    sta a:LastDevice

    ; Goes to the completion routine by RTL.
    asl a
    asl a
    tax
    lda a:DeviceList + 3,x
    pha
    rep #%00110000
    .a16
    .i16
    lda a:DeviceList + 1,x
    dec a
    pha

    ;; The end, where the completion routine returns to.
    Done:
    sep #%00110000
    .a8
    .i8
    clc
    rtl
.endproc

;; SRQRemove: takes a device out of the list. A bug of Apple's in ROM 00: when a command waits, X and Y still have 16
;; bits, so what follows runs as other instructions, and no error comes back. The stack has the device's address and
;; register.
;; In: A, X, Y = 16 bits wide
;; Out: A = 0 or the error, carry = set for an error
.proc RemoveDevice
    .a16
    .i16
    phd
    php
    phb
    jsr OpenFrame
    .a8
    tcs
    lda a:AdbState
.if ROM_VERSION = 0
    bmi Waiting
.endif
    sep #%00110000
    .i8
.if ROM_VERSION != 0
    bmi Waiting
.endif
    ldx a:AdbDevices

    ;; The next device, from the last.
    FindNext:
    dex
    bmi NotFound

    ; Four bytes for each device.
    txa
    asl a
    asl a
    tay
    lda a:DeviceList,y
    cmp Command
    bne FindNext

    ; The devices after it.
    rep #%00100000

    ;; Moves the next one down.
    MoveNext:
    .a16
    lda a:DeviceList + 6,y
    sta a:DeviceList + 2,y
    lda a:DeviceList + 4,y
    sta a:DeviceList,y
    iny
    iny
    iny
    iny
    inx
    cpx a:AdbDevices
    bcc MoveNext

    ; The turns start again.
    dec a:AdbDevices
    ldx a:AdbDevices
    stx a:DevicesToTry
    stz a:NextDevice
    ldx #2
    jmp ReturnGood

    ;; A command waits for its answer.
    Waiting:
    ldy #<ADB_ERROR_BUSY

    ;; Returns with the error in Y.
    ReturnError:
    ldx #2
    jmp ReturnGood::ReturnError

    ;; The device is not in the list.
    NotFound:
    ldy #<ADB_ERROR_INCOMPLETE
    bra ReturnError
.endproc
.a8

;; ClearSRQTable: takes all the devices out of the list.
;; In: A, X, Y = 16 bits wide
;; Out: A = 0, carry = clear
.proc ClearDevices
    .a16
    .i16
    lda #0
    sta AdbDevices
    sta NextDevice
    clc
    rtl
.endproc
.a8
.i8
