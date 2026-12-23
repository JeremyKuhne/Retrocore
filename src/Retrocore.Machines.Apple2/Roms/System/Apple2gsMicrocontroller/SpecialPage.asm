; retrocore: style=strict
;; The routines of the special page, which JSR reaches with two bytes instead of three, and the vectors

;; Clears the high half and exchanges the halves.
;; In: A = the byte
;; Out: A = its low half in the high one, and 0 in the low one
.proc SwapLowHalf
    and #$0F
.endproc

;; Exchanges the halves of a byte.
;; In: A = the byte
;; Out: A = the byte turned around; Scratch = the same
.proc SwapHalves
    sta Scratch
    rrf Scratch
    lda Scratch
    rts
.endproc

;; Has a device send a register.
;; In: A = the device's address in the high half and the register in bits 0-1
;; Out: carry = 1 if bytes came, or in the first chip if the command did not go; A = how many, less one; FirstByte = the
;; first one; SecondByte = the second one; BusErrors = what went wrong
.proc Talk
    ora #BUS_TALK
    jsr SendBusCommand
    .if ROM_VERSION = 3
    bcc ReturnFailed
    .else
    bcc ReturnWell
    .endif
    jmp ReceiveBytes
.endproc

;; Gives the GLU the mouse's vertical move.
;; In: A = the move
;; Out: Y = the register, for a DEY that makes it the horizontal move's
.proc WriteMouseY
    ldy #STROBE | GLU_MOUSE_Y
.endproc

;; Writes a register of the GLU.
;; In: A = the byte; Y = the register, with <STROBE>
.proc WriteGlu
    sty Port2
    sta GluData
    ldm #$FF,GluDirection
    clb STROBE_BIT,Port2
    seb STROBE_BIT,Port2
    ldm #0,GluDirection
    rts
.endproc

;; Takes the byte that the 65C816 has sent.
;; Out: A = the byte; zero = it is 0
.proc TakeCommand
    ldm #STROBE | GLU_COMMAND,Port2
    lda #$FF
    bra TestFlags::Read
.endproc

;; Tests whether the 65C816 has sent a byte.
;; Out: carry = it has
.proc TestCommand
    lda #GLU_COMMAND_FULL
.endproc

;; Tests bits of the GLU's flags.
;; In: A = the bits
;; Out: carry = one of them is set; A = the ones that are
.proc TestFlags
    ldm #STROBE | GLU_FLAGS,Port2

    ;; Reads a register that port 2 has chosen.
    ;; In: A = the bits that count
    ;; Out: A = the register's; carry = one of them is set; zero = none is
    Read:
    clc
    clb STROBE_BIT,Port2
    and GluData
    seb STROBE_BIT,Port2
    bne ReturnWell
    rts
.endproc

;; Waits for a byte of a command, for a time.
;; Out: carry = 1 if it came; A = the byte; zero = it is 0
.proc ReadByte
    ldx #210

    ;; Looks for it.
    Wait:
    dex
    beq ReturnFailed
    jsr \TestCommand
    bcc Wait
    jsr \TakeCommand
.endproc

;; Returns with the carry set.
;; Out: carry = 1
.proc ReturnWell
    sec
.endproc

;; Returns, with the carry as it is.
.proc ReturnFailed
    rts
.endproc

;; Gives the 65C816 a byte, once it has taken the one before.
;; In: Y = the byte
;; Out: carry = 1 if it did not take that; A = the byte and Y = <STROBE> | <GLU_DATA>, if it did
.proc SendByte
    ldx #200
.endproc

;; Gives the 65C816 a byte, if it takes the one before in the time.
;; In: Y = the byte; X = how many times to look, and one
;; Out: carry = 1 if it did not take that; A = the byte and Y = <STROBE> | <GLU_DATA>, if it did
.proc SendWithin
    lda #GLU_DATA_FULL

    ;; Looks whether it has.
    Wait:
    dex
    beq ReturnFailed
    jsr \TestFlags
    bcs Wait
    tya
    ldy #STROBE | GLU_DATA
    bra WriteGlu
.endproc

;; Waits for the difference between a bit's shorter part and its longer one.
.proc ShortDelay
    ldx #3
.endproc

;; Waits for a time.
;; In: X = how long, not 0 but for 256
.proc Delay
    dex
    bne Delay
.endproc

;; Returns: a call of it is a delay as well.
.proc PlainReturn
    rts
.endproc

;; Pulls the bus down for about 4.9 ms, which resets its devices.
.proc PullBus
    seb BUS_PULL,Port3
.endproc

;; Waits about 4.9 ms, which the documents call 4, and lets the bus go up.
.proc Wait4ms
    ldy #125

    ;; Again.
    Next:
    jsr \ShortDelay
    dey
    bne Next
    clb BUS_PULL,Port3
    rts
.endproc

;; Shows Command and Option as the game port's first two buttons.
;; In: A = the modifier keys
.proc ShowButtons
    and #(1 << COMMAND_KEY) | (1 << OPTION_KEY)
    lsr A
    lsr A
    bbc BUS_PULL,Port3,Write
    seb BUS_PULL,A

    ;; The bus stays as it is.
    Write:
    sta Port3
    rts
.endproc

;; Tests whether the queue has a key.
;; Out: X = <QueueTail>; zero = it has none
.proc TestQueue
    ldx QueueTail
    bmi Done
    cpx QueueHead

    ;; A full queue leaves Z clear.
    Done:
    rts
.endproc

;; Flushes the queue, for the keys that ask for it, and tells the 65C816. When no program has taken the last key, the
;; status has the abort's bit too, for the 65C816 to forget that key.
.proc FlushQueue
    seb STATUS_FLUSH,StatusByte
    clb STATUS_ABORT,StatusByte
    lda #GLU_KEY_FULL
    jsr \TestFlags
    bcc ForgetKeys
    seb STATUS_ABORT,StatusByte
.endproc

;; Forgets the keys: those in the queue, those that are down, and those that the keyboard has. It also stops the mouse's
;; requests for service, because the mouse is asked anyway.
.proc ForgetKeys
    lda #0
    sta Port3
    sta KeyFlags
    sta BusModifiers
    jsr StopRepeat
    lda Addresses
    and #$0F
    ora #BUS_FLUSH << 4
    jsr DoCommand::FlushDevice
    .if ROM_VERSION = 3
    ldm #$FF,LastCode
    .else
    lda #$FF
    ldx #LastCode - KeyMatrix

    ;; All the built-in keyboard's keys are up, and so is the bus's last one.
    KeysUp:
    sta KeyMatrix,X
    dex
    bpl KeysUp
    .endif
    lda Addresses
    jsr \SwapHalves
    and #$0F
    jsr DoCommand::SetRequests
    lda #QUEUE_LAST
    sta QueueTail
    sta QueueHead
    rts
.endproc

.if ROM_VERSION = 1
;; Finds the column and the row of a key of the built-in keyboard.
;; In: KeyPlace = the key's place
;; Out: X = the column; A = the row's bit; Y = the row
.proc FindKey
    lda KeyPlace
    lsr A
    lsr A
    lsr A
    and #$0F
    tax

    ;; Finds the row alone.
    ;; In: KeyPlace = the key's place
    ;; Out: A = the row's bit; Y = the row
    Row:
    lda KeyPlace
    and #7
    tay
    lda RowBits,Y
    rts
.endproc

;; Finds which modifier keys are down, on the bus's keyboard and the built-in one.
;; Out: A, Modifiers = the keys, in the bits of <GLU_MODIFIERS>
.proc GetModifiers
    ; The built-in keyboard's: the first three are 0 while they are down, and the others 1.
    lda Port3
    and #%11000111
    eor #%00000111
    sta Modifiers

    ; The bus's: one or more of each.
    lda BusModifiers
    bbs 7,A,CommandDown
    bbc 6,A,CheckOption

    ;; Command.
    CommandDown:
    seb COMMAND_KEY,Modifiers

    ;; Option.
    CheckOption:
    bbs 5,A,OptionDown
    bbc 4,A,CheckShift

    ;; It is down.
    OptionDown:
    seb OPTION_KEY,Modifiers

    ;; Shift.
    CheckShift:
    bbs 3,A,ShiftDown
    bbc 2,A,AddOthers

    ;; It is down.
    ShiftDown:
    seb SHIFT_KEY,Modifiers

    ;; Control and Caps Lock, which are a place higher in the result.
    AddOthers:
    and #%00000011
    asl A
    ora Modifiers
    sta Modifiers
    rts
.endproc

;; Keeps the last key that went down on the bus.
;; In: Y = its code
;; Out: A = <Modifiers>
.proc KeepCode
    sty LastCode
    clb BUILT_IN_KEY_DOWN,Held
    lda Modifiers
    rts
.endproc
.else
;; Finds which modifier keys are down, with the sticky ones.
;; Out: A, Modifiers = the keys, in the bits of <GLU_MODIFIERS>; ModifiersNow = the keys themselves, but Caps Lock
.proc GetModifiers
    lda BusModifiers
    sta Modifiers
    and #%11000011
    sta ModifiersNow
    bbc STICKY_KEYS,ProgramState,GetResult

    ; The ones until the next key, and the locked ones.
    lda StickyModifiers
    jsr \SwapLowHalf
    ora StickyModifiers
    bbc 7,A,CheckOption
    seb COMMAND_KEY,Modifiers

    ;; Option.
    CheckOption:
    bbc 6,A,CheckControl
    seb OPTION_KEY,Modifiers

    ;; Control.
    CheckControl:
    bbc 5,A,CheckShift
    seb CONTROL_KEY,Modifiers

    ;; Shift.
    CheckShift:
    bbc 4,A,GetResult
    seb SHIFT_KEY,Modifiers

    ;; The result.
    GetResult:
    lda Modifiers
    rts
.endproc

;; Keeps the last key that went down.
;; In: Y = its code
;; Out: A = <Modifiers>
.proc KeepCode
    sty LastCode
    clb UNUSED_HELD,Held
    bra GetModifiers::GetResult
.endproc

;; Starts timer X, which <Interrupted> ends if it is not started again in time.
.proc StartWatchdog
    lda #WATCHDOG
    sta PrescalerX
    sta TimerX
    ldm #TIMER_X_INTERRUPT,TimerControl
    cli
    nop
    rts
.endproc
.endif

; The word that makes the sum of the ROM one of the two that the machine's self-test expects.
.if ROM_VERSION = 3
    .res $FFF2 - *, 0
    .word $389B
.else
    .res $1FF2 - *, 0
    .word $2B41
.endif

;; The vectors, five for the interrupts and BRK, and the last one for a reset.
Vectors:
.repeat 5
    .word Interrupted
.endrepeat
    .word StartProgram
