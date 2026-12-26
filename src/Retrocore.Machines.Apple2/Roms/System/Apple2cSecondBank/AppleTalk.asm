; retrocore: style=strict
;; The AppleTalk network in the second IIc ROM ($00), $C580-$C77F: the start of a program from it, and the calls of a
;; program, all through a device on the disk port's bus that joins the network.
;;
;; No document describes the device or the calls. The device answers SmartPort's `Status` with codes from 4 to $0B, and
;; `Write`; what each does is known here only by what this code does with it.

.scope AppleTalk

; The list for the SmartPort calls, in page zero, and the bytes after it.

;; The list for a SmartPort call: the count of its parameters.
List = $C0

;; The list's unit.
ListUnit = $C1

;; The list's buffer.
ListBuffer = $C2

;; The list's status code, or for `Write` the size.
ListCode = $C4

;; What follows the code: for `Write` the high byte of the size.
ListValue = $C5

;; What follows the size for `Write`: 0, or $FF for the write that ends a message.
ListLast = $C6

;; The size of a message so far, and the place in the caller's list. For the start it is not 0.
Total = $C7

;; The high byte of <AppleTalk::Total>.
TotalHigh = $C8

;; The caller's list.
CallPointer = $C9

;; The address of the program that came from the network (2 bytes).
ProgramAddress = $CB

;; The bytes of page zero that a call saves, $C0-$CA.
SAVED_PAGE_SIZE = 11

;; The unit of the device, which <AppleTalk::FindDevice> finds.
DeviceUnit = $07FE

;; Holds Y while a call saves page zero.
CallListHigh = $0478

; The device's status codes.

;; Gives the caller the data that the device has, with a size limit.
CODE_READ = 6

;; Takes the caller's buffer and size.
CODE_7 = 7

;; Gives the data a part at a time.
CODE_READ_ALL = 8

;; Gives the address of a program to start, and then the program.
CODE_START = 9

;; What a device that joins the network answers with <AppleTalk::ERROR_FIRST>.
CODE_IDENTIFY = $0A

; The device's errors.

;; There is no more data.
ERROR_END = $3F

;; The answer to <AppleTalk::CODE_IDENTIFY>'s next code.
ERROR_SECOND = $42

;; The answer to <AppleTalk::CODE_IDENTIFY>.
ERROR_FIRST = $46

; The errors that a program's call gets.

;; The device failed, or there is none.
RESULT_FAILED = 4

;; A message is of 768 bytes or more.
RESULT_TOO_LONG = 5

;; There is no such call.
RESULT_BAD_CALL = $FF

;; The first of the calls' numbers past those of <AppleTalk::CallRoutines>.
CALL_COUNT = 6

;; The call that takes the data a part at a time.
CALL_READ_ALL = $81

;; Starts a program from the network, with the carry set, or performs a program's call, with the carry clear, for the
;; first bank's `CallAppleTalk`.
;;
;; The start takes the program's address from the device, and then the program, 512 bytes at a time. A failure points
;; the reset vector at `BASIC`.
;; In: carry = set for the start, or clear with X, Y = the address of the call's list, high byte in Y
;; Out: overflow = set for the start, carry = clear with <AppleTalk::ProgramAddress> for the start, set for a failure
.proc StartOrCall
    .assert * = SecondBank::CallAppleTalk, "AppleTalk::StartOrCall must stay at $C580."
    bcc Call

    ; Nothing in the ROM reads $08.
    lda #$C7
    sta $08
    sta Total
    jsr FindDevice
    bcs Failed
    stz ListBuffer + 1
    lda #ListBuffer
    sta ListBuffer
    lda #CODE_START
    jsr SetStatusList
    jsr SmartPort::CallFromHere
    .byte SmartPort::COMMAND_STATUS
    .word List
    bne Failed
    lda ListBuffer
    sta ProgramAddress
    lda ListBuffer + 1
    sta ProgramAddress + 1

    ;; The next part, until the device has no more.
    NextPart:
    jsr SmartPort::CallFromHere
    .byte SmartPort::COMMAND_STATUS
    .word List
    beq PartDone
    cmp #ERROR_END
    bne Failed
    clc

    ; The device's interrupts, as SmartPort::ControllerCall turns them on.
    lda #Serial::EXTERNAL_BUFFERED | Serial::EXTERNAL_TO_USER
    sta Serial::Port1InterruptMode
    lda #SmartPort::INTERRUPT_COMMAND
    tsb SmartPort::PORT1_CHIP_COMMAND

    ;; Returns with overflow set, by a byte whose bit 6 is set.
    Return:
    bit EndCall::SetOverflow
    jmp ReturnToOtherBank

    ;; The next reset starts `BASIC`.
    Failed:
    sec
    stz SoftEntryVector
    lda #>BASIC_START
    sta SoftEntryVector + 1
    eor #SOFT_ENTRY_CHECK
    sta SoftEntryCheck
    bra Return

    ;; The next part goes 512 bytes on.
    PartDone:
    inc ListBuffer + 1
    inc ListBuffer + 1
    bra NextPart
.endproc

;; Performs a program's call, by its list: the call's number, and its parameters.
;; In: X, Y = the address of the list, high byte in Y
;; Out: A = 0, or the error with the carry set, overflow = clear
.proc Call
    php
    cld
    sei
    sty CallListHigh
    ldy #SAVED_PAGE_SIZE

    ;; The next byte of the caller's page zero, last first.
    NextSaved:
    lda List - 1,y
    pha
    dey
    bne NextSaved
    stx CallPointer
    ldx CallListHigh
    stx CallPointer + 1
    lda (CallPointer),y
    beq EndCall::CheckReadAll
    bmi EndCall::CheckReadAll
    cmp #CALL_COUNT
    bcs EndCall::BadCall
    asl a
    tax
    iny
    lda (CallPointer),y
    iny
    jmp (CallRoutines - 2,x)
.endproc

;; Call 1: finds the device, and gives it the address of the list's second byte.
;; In: CallPointer = the list
.proc Open
    stz Total
    ; Falls into FindDevice.
.endproc

;; Finds the device that joins the network among the units of the disk port's bus, by its answers to two status codes.
;; For call 1 it goes on with <AppleTalk::GiveAddress>.
;; In: Total = 0 for call 1
;; Out: carry = set when there is none, DeviceUnit = its unit
.proc FindDevice
    stz DeviceUnit

    ;; The next unit, from 1. The device gives no data for these codes: its buffer here is in ROM.
    NextUnit:
    inc DeviceUnit
    lda #CODE_IDENTIFY
    jsr SetStatusList
    lda #$C7
    sta ListBuffer + 1
    stz ListBuffer
    jsr SmartPort::CallFromHere
    .byte SmartPort::COMMAND_STATUS
    .word List
    cmp #ERROR_FIRST
    bne CheckLast
    inc ListCode
    jsr SmartPort::CallFromHere
    .byte SmartPort::COMMAND_STATUS
    .word List
    cmp #ERROR_SECOND
    bne CheckLast
    clc
    bra Done

    ;; There is no such unit, so no device. The carry is set then.
    CheckLast:
    cmp #SmartPort::ERROR_NO_DRIVE
    bne NextUnit

    ;; The start gets the answer; call 1 goes on.
    Done:
    lda Total
    beq GiveAddress
    rts
.endproc

;; Gives the device the list's second byte and the address of that, with code 4 for call 1.
;; In: carry = set when there is no device
;; Entry:
;;   WithCode = with the code in Y
.proc GiveAddress
    bcs CheckResult::Failed
    ldy #4
    bra WithCode

    ;; Call 4: the same with code 5.
    CallFour:
    ldy #5

    ;; With the code in Y.
    WithCode:
    inc CallPointer
    bne SetBuffer
    inc CallPointer + 1

    ;; The list from its second byte on.
    SetBuffer:
    lda (CallPointer)
    sta ListValue
    lda CallPointer
    sta ListBuffer
    lda CallPointer + 1
    sta ListBuffer + 1
    tya
    ; Falls into CallDevice.
.endproc

;; Asks the device for a status, and ends the call with its error.
;; In: A = the code, and the list's other parameters
.proc CallDevice
    jsr SetStatusList
    jsr SmartPort::CallFromHere
    .byte SmartPort::COMMAND_STATUS
    .word List
    ; Falls into CheckResult.
.endproc

;; Makes an error of the device the call's result: the low four bits of one from $30 on, and
;; <AppleTalk::RESULT_FAILED> for a lower one.
;; In: A = the error, zero = set for none
;; Entry:
;;   Failed = <AppleTalk::RESULT_FAILED>
.proc CheckResult
    beq EndCall::Good
    cmp #$30
    bcs LowBits

    ;; The device failed.
    Failed:
    lda #RESULT_FAILED

    ;; The result is in the low four bits.
    LowBits:
    and #$0F
    tax
    bne EndCall::Error
    ; Falls into EndCall.
.endproc

;; Ends a program's call: brings back its page zero and its interrupts.
;; In: X = the result
;; Out: A = 0, or the error with the carry set, overflow = clear
;; Entry:
;;   Good = with no error
;;   CheckReadAll = for a call's number 0 or from $80 on: goes on with <AppleTalk::ReadAll> for its number
;;   BadCall = with <AppleTalk::RESULT_BAD_CALL>
;;   Error = with the error in X
.proc EndCall
    ;; There was no error.
    Good:
    ldx #0
    clc
    bra Restore

    ;; The call with bit 7 set, or none.
    CheckReadAll:
    cmp #CALL_READ_ALL
    beq ReadAll

    ;; There is no such call. The operand is what sets overflow elsewhere.
    BadCall:
    ldx #RESULT_BAD_CALL

    ;; Ends with the error in X.
    Error:
    sec

    ;; Brings back page zero, by an index that counts up to 0.
    Restore:
    ldy #$100 - SAVED_PAGE_SIZE

    ;; The next byte.
    NextSaved:
    pla
    sta $FF00 + List + SAVED_PAGE_SIZE,y
    iny
    bne NextSaved
    clv

    ; Interrupts come on again when the caller had them on.
    pla
    and #INTERRUPTS_OFF
    bne Done
    cli

    ;; Returns the result.
    Done:
    txa
    jmp ReturnToOtherBank

    ;; A byte whose bit 6 is set.
    SetOverflow = BadCall + 1
.endproc

;; Call $81: reads the data that the device has into the caller's buffer, a part at a time.
;; In: CallPointer = the list: the buffer, and four more bytes for the device
.proc ReadAll
    iny
    lda (CallPointer),y
    sta ListBuffer
    iny
    lda (CallPointer),y
    sta ListBuffer + 1

    ;; The next byte of the list, which goes past the code.
    NextByte:
    iny
    lda (CallPointer),y
    sta ListBuffer,y
    cpy #6
    bne NextByte
    lda #CODE_READ_ALL
    jsr SetStatusList

    ;; The next part.
    NextPart:
    jsr SmartPort::CallFromHere
    .byte SmartPort::COMMAND_STATUS
    .word List
    beq PartDone
    cmp #ERROR_END
    beq EndCall::Good
    bra CheckResult::Failed

    ;; The next part goes after the bytes that came.
    PartDone:
    clc
    txa
    adc ListBuffer
    sta ListBuffer
    tya
    adc ListBuffer + 1
    sta ListBuffer + 1
    bra NextPart
.endproc

;; Call 5: gives the device a buffer and its size, with <AppleTalk::CODE_7>.
;; In: A = the list's second byte, Y = 2
.proc GiveBuffer
    clv
    bra Read::SetBuffer

    ;; Goes on with the code.
    WithCode:
    lda #CODE_7

    ;; Calls the device.
    ToDevice:
    bra CallDevice
.endproc

;; Call 2: reads data from the device into the caller's buffer, and gives the size that came in the list's fifth and
;; sixth bytes.
;; In: A = the list's second byte, Y = 2
;; Entry:
;;   SetBuffer = with overflow clear for <AppleTalk::GiveBuffer>
.proc Read
    bit EndCall::SetOverflow

    ;; Takes the buffer and the size from the list.
    SetBuffer:
    sta ListBuffer
    lda (CallPointer),y
    sta ListBuffer + 1
    iny
    lda (CallPointer),y
    sta ListValue
    iny
    lda (CallPointer),y
    sta ListValue + 1
    bvc GiveBuffer::WithCode
    lda #CODE_READ
    jsr SetStatusList
    jsr SmartPort::CallFromHere
    .byte SmartPort::COMMAND_STATUS
    .word List
    pha
    phy
    ldy #4
    txa
    sta (CallPointer),y
    pla
    iny
    sta (CallPointer),y
    pla

    ;; Ends the call with the error in A.
    ToResult:
    jmp CheckResult
.endproc

;; Call 3: sends a message that is in several places. The call's list has the address of another: a size and an address
;; for each part, and at the end a size whose high byte is $FF.
;;
;; It first adds up the sizes, as a message has to be shorter than 768 bytes.
;; In: A = the list's second byte, Y = 2
.proc Write
    tax
    lda (CallPointer),y
    sta CallPointer + 1
    stx CallPointer
    tax
    stz Total
    stz TotalHigh
    ldy #0

    ;; The next part's size. The carry is clear.
    NextSize:
    lda (CallPointer),y
    adc Total
    sta Total
    iny
    lda (CallPointer),y
    inc a
    beq CheckTotal
    dec a
    adc TotalHigh
    sta TotalHigh
    iny
    iny
    iny
    bne NextSize
    inc CallPointer + 1
    bra NextSize

    ;; The end of the list, whose start X has.
    CheckTotal:
    stx CallPointer + 1
    lda TotalHigh
    cmp #>MESSAGE_LIMIT
    bcc Send
    ldx #RESULT_TOO_LONG
    jmp EndCall::Error

    ;; Sends the parts.
    Send:
    ldy #0
    lda #4
    jsr SetList
    stz ListLast

    ;; The next part.
    NextPart:
    lda (CallPointer),y
    sta ListCode
    iny
    lda (CallPointer),y
    cmp #$FF
    beq Last
    sta ListValue
    iny
    lda (CallPointer),y
    sta ListBuffer
    iny
    lda (CallPointer),y
    sta ListBuffer + 1
    iny
    bne SendPart
    inc CallPointer + 1

    ;; Sends it.
    SendPart:
    sty Total
    jsr SmartPort::CallFromHere
    .byte SmartPort::COMMAND_WRITE
    .word List
    bne Read::ToResult
    ldy Total
    bra NextPart

    ;; The end of the message: no bytes, and $FF.
    Last:
    stz ListCode
    stz ListValue
    sta ListLast
    jsr SmartPort::CallFromHere
    .byte SmartPort::COMMAND_WRITE
    .word List
    bra Read::ToResult

    ;; The first size that is too long.
    MESSAGE_LIMIT = 768
.endproc

;; Starts the list of a status call.
;; In: A = the code
;; Keeps: X, Y
.proc SetStatusList
    sta ListCode
    lda #6
    ; Falls into SetList.
.endproc

;; Starts the list of a call: its count of parameters, and the device's unit.
;; In: A = the count
;; Keeps: X, Y
.proc SetList
    sta List
    lda DeviceUnit
    sta ListUnit
    rts
.endproc

;; The routines of the calls 1 to 5.
CallRoutines:
    .word Open, Read, Write, GiveAddress::CallFour, GiveBuffer

.endscope

;; `BASIC`'s start.
BASIC_START = $E000

;; What the high byte of <SoftEntryVector> is exclusive-ored with to make <SoftEntryCheck>.
SOFT_ENTRY_CHECK = $A5
