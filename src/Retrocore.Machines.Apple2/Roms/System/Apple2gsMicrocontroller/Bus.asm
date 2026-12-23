; retrocore: style=strict
;; The Apple Desktop Bus: commands, bytes to a device and bytes from one
;;
;; A bit is a time that the line is down and a time that it is up: a 1 is down for the shorter part of it, and a 0 for
;; the longer one.

;; Has a device listen: sends the command, then the bytes of <BusData> from the one at <ByteNumber> down to the first.
;; In: A = the command, with the address in the high half; ByteNumber = how many bytes, less one
;; Out: carry = 1 if it went; BusErrors = what went wrong
.proc SendListen
    jsr SendBusCommand
    bcc SendBusCommand::GoEnd

    ; The time between the command and the data, and a 1 to start with.
    ldx #22
    jsr \Delay
    seb BUS_PULL,Port3
    ldx #2
    jsr \Delay
    ldx #5
    clb BUS_PULL,Port3
    jsr \Delay
    bra SendBusCommand::SendNextByte
.endproc

;; Sends a command on the bus, and notes whether a device asks for service after it.
;; In: A = the command, with the address in the high half
;; Out: carry = 1 if it went; Y = 9, for <ReceiveBytes>; BusErrors = what went wrong
.proc SendBusCommand
    clb SENDS_DATA,BusFlags

    ; The line is down for 0.8 ms first, for the devices to know that a command comes.
    seb BUS_PULL,Port3
    ldx #120
    jsr \Delay
    clb STATUS_REQUEST,StatusByte
    clb BUS_PULL,Port3

    ; It has to go up now.
    ldx #4

    ;; Looks at it five times.
    CheckUp:
    bbc BUS_LINE,Port2,LineLow
    dex
    bpl CheckUp
    sta Scratch
    ldy #9

    ;; Pulls the line down for the next bit, or for the one that ends the command or the data.
    ;; In: Y = how many bits are left, and one; Scratch = the bits, the highest first
    PullForBit:
    seb BUS_PULL,Port3
    dey
    bne SendBit
    ldx #6
    jsr \Delay
    clb BUS_PULL,Port3
    bbs SENDS_DATA,BusFlags,ReturnDone

    ; A device asks for service by keeping the line down after the command.
    lda #1
    ldy #9
    ldm #26,Scratch

    ;; Waits until it is up.
    WaitForRequest:
    bbs BUS_LINE,Port2,ReturnDone
    seb STATUS_REQUEST,StatusByte
    dec Scratch
    bne WaitForRequest
    clb STATUS_REQUEST,StatusByte
    seb ERROR_LONG_REQUEST,BusErrors

    ;; The command did not go.
    GoEnd:
    bra EndTransfer

    ;; A bit: a 0 keeps the line down longer.
    SendBit:
    rol Scratch
    bcs KeepShort
    jsr \ShortDelay

    ;; The time that every bit is down.
    KeepShort:
    jsr \PlainReturn

    ;; Lets the line go up, longer for a 1.
    ;; In: carry = the bit
    LetUp:
    clb BUS_PULL,Port3
    bcc CheckLine
    jsr \ShortDelay

    ;; The line has to be up. After the last bit of a byte of data, the next one starts as soon as after any other.
    CheckLine:
    bbc BUS_LINE,Port2,LineLow
    cpy #1
    bbc SENDS_DATA,BusFlags,PadCommand
    bne PadBit

    ;; The next byte of the data, or the end.
    SendNextByte:
    ldx ByteNumber
    bmi PullForBit
    lda BusData,X
    seb BUS_PULL,Port3
    rol A
    sta Scratch
    ldy #8
    bcs NextIsReady
    jsr \ShortDelay

    ;; The rest of the byte's bits follow.
    NextIsReady:
    dec ByteNumber
    seb SENDS_DATA,BusFlags
    bra LetUp

    ;; Makes a command's bits as long as the data's.
    PadCommand:
    nop

    ;; Makes a bit as long as the last one of a byte.
    PadBit:
    nop
    bra PullForBit

    ;; Something else pulls the line down.
    LineLow:
    seb ERROR_LINE_LOW,BusErrors

    ;; Waits until the line is up, for a transfer that failed.
    ;; Out: carry = 0
    EndTransfer:
    clb BUS_PULL,Port3
    ldx #227

    ;; Looks at it.
    WaitUp:
    dex
    bbs BUS_LINE,Port2,TransferEnded
    bne WaitUp
    seb ERROR_LINE_STUCK,BusErrors

    ;; It is up, or stays down.
    TransferEnded:
    clc
    rts
.endproc

;; Receives what a device sends. Nothing counts the bits' times: the code looks at the line from one place after the
;; other in <ReceiveBytes::WhileLow> until it goes up, and goes on in <ReceiveBytes::WhileHigh> as many places before
;; <ReceiveBytes::WhileLonger> as it had looked from. If the line goes down again in those, it was up for the shorter
;; part, and the bit is a 0; if it does in <ReceiveBytes::WhileLonger>, the bit is a 1; and if it does not at all, the
;; device has ended.
;; In: A = 1; Y = 9
;; Out: carry = 1 if bytes came; A = how many, less one; FirstByte = the first one; BusErrors = what went wrong
.proc ReceiveBytes
    ;; How many places <WhileLow> has, and <WhileHigh>.
    PLACES = 17

    ;; How many places <WhileLonger> has.
    .if ROM_VERSION = 3
    LONGER_PLACES = 13
    .else
    LONGER_PLACES = 14
    .endif

    ;; The bytes of a place: a BBC or a BBS.
    PLACE_SIZE = 3

    ; The stack takes the bytes, from <FirstByte> down.
    tsx
    stx Scratch
    ldx #FirstByte
    txs

    ; The device has some time to start.
    ldx #14

    ;; Waits for its first bit, looking twice for each count.
    WaitForStart:
    bbc BUS_LINE,Port2,CheckStart
    dex
    bbc BUS_LINE,Port2,CheckStart
    bne WaitForStart
    clc
    jmp Leave

    ;; The bit is too long, or the bytes end within one or are fewer than two.
    LongBit:
    seb ERROR_LONG_BIT,BusErrors
    bra Fail

    ;; The first bit is too short.
    BadStart:
    seb ERROR_START,BusErrors

    ;; Nothing that came counts.
    Fail:
    ldx Scratch
    txs
    bra SendBusCommand::EndTransfer

    ;; The first bit is a 1, and carries nothing: the line is down for a few looks.
    CheckStart:
    ldx #3
    bbs BUS_LINE,Port2,BadStart

    ;; Waits until it is up.
    WaitStartUp:
    bbs BUS_LINE,Port2,StartIsUp
    dex
    bbs BUS_LINE,Port2,StartIsUp
    bne WaitStartUp
    bra LongBit

    ;; It has to stay up for a time, and then the data's first bit starts.
    StartIsUp:
    jsr \PlainReturn
    .repeat 3
    bbc BUS_LINE,Port2,BadStart
    .endrepeat
    .repeat 11
    bbc BUS_LINE,Port2,WhileLow
    .endrepeat
    bra LongBit

    ;; The line is down. Each place goes to the one that is as far from the end of <WhileHigh> as it is from here.
    ;; In: A = the byte so far, under a 1 that leaves with the last bit
    WhileLow:
    .repeat PLACES, I
    bbs BUS_LINE,Port2,WhileHigh + (PLACES - 1 - I) * PLACE_SIZE
    .endrepeat

    ;; The branches below don't reach.
    GoLongBit:
    bra LongBit

    ;; The line is up, for as long as it was down.
    WhileHigh:
    .repeat PLACES
    bbc BUS_LINE,Port2,BitIs0
    .endrepeat

    ;; It is up for longer.
    WhileLonger:
    .repeat LONGER_PLACES
    bbc BUS_LINE,Port2,BitIs1
    .endrepeat

    ; It stays up: the end, which has to come after a whole byte, and after two of them at least.
    cmp #1
    bne GoLongBit
    cpy #8
    bcs GoLongBit

    ; The number is 8 - Y. The addition sets the carry.
    clc
    tya
    eor #$FF
    adc #9

    ;; Gives the stack back.
    ;; In: carry = bytes came
    Leave:
    ldx Scratch
    txs
    rts

    ;; A 1. The line has been down since, so the next bit's places start further on.
    BitIs1:
    sec
    rol A
    bcc NextBit
    pha
    lda #1
    bbs BUS_LINE,Port2,NextIsUp
    dey
    beq LongData
    jmp WhileLow + 4 * PLACE_SIZE

    ;; A 0.
    BitIs0:
    asl A
    bcc NextBit
    pha
    lda #1
    bbs BUS_LINE,Port2,NextIsUp
    dey
    beq LongData
    jmp WhileLow + 4 * PLACE_SIZE

    ;; The next bit of the same byte.
    NextBit:
    jmp WhileLow + 2 * PLACE_SIZE

    ;; The next byte's first bit is already up.
    NextIsUp:
    dey
    beq LongData
    jmp WhileHigh + (PLACES - 1 - 2) * PLACE_SIZE

    ;; More than eight bytes.
    LongData:
    seb ERROR_LONG_DATA,BusErrors
    jmp Fail
.endproc
