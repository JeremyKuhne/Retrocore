; retrocore: style=strict
;; APPLE II SCSI CARD FIRMWARE (341-0437-A), BANK 0: THE CARD'S PAGE, AND PRODOS'S CALLS
;;
;; The 6502 firmware of Apple's Apple II SCSI Card, revision C, in its 16 KB ROM. The card is an NCR 5380 SCSI chip, 8
;; KB of RAM and this ROM. The firmware makes the disks on the card's bus a SmartPort: ProDOS, a program or the
;; startup scan calls the card's page, and it finds the disks, reads and writes them, and gives each ProDOS partition
;; of a disk as a drive of its own. ROMs of the same number hold two names, Jeff Zias and Eva Henin, which nothing
;; prints (`Authors`).
;;
;; The sixteen banks are assembled apart, as each runs at the same addresses, and together they are byte-identical to
;; the 341-0437-A ROM (16,384 bytes, SHA-256 `5E1EFE51...E5D5`). Maintained by hand; Apple2ScsiSourceTests pins them
;; by digest. The emulator's card runs them.
;;
;; WHERE IT RUNS
;;
;; The ROM's banks of 1 KB answer at $CC00-$CFFF, one at a time, and the card's RAM at $C800-$CBFF, 1 KB of it at a
;; time: both are in the space that every card shares, which the card has from an access to its own page until one to
;; $CFFF. <BankLatch> chooses the two. The card's page, $Cn00 for slot n, is the first 256 bytes of bank 0 or, while
;; the latch has a bank from 8 up, of bank 8, so bank 8 is a second copy of bank 0.
;;
;; Each bank ends with the same code, <CallBank>, at the same address. A routine calls one of another bank with a
;; `CALL_` value in A (ScsiCalls.asm): <CallBank> keeps the caller's bank on the stack, changes the bank under itself,
;; calls the routine through the bank's table, and changes back.
;;
;;   0, 8 `ScsiProDos.asm`: the card's page, the startup, ProDOS's calls, and the bus until a disk is selected
;;   1 `ScsiTransfer.asm`: moves a command's data
;;   2 `ScsiSmartPort.asm`: SmartPort's calls and control codes
;;   3 `ScsiCommands.asm`: the SCSI commands every device has
;;   4 `ScsiStatus.asm`: SmartPort's status calls, bytes by hand, and the end of a call
;;   5 `ScsiVolumes.asm`: finds the disks, and the volume of a call
;;   6 `ScsiFormat.asm`: ProDOS's format, and what a disk's errors mean
;;   7 `ScsiPartitions.asm`: reads partition maps; devices without blocks
;;   9 `ScsiReadWrite.asm`: SmartPort's READ and WRITE
;;   10 `ScsiDeviceStatus.asm`: the device information block, the status byte and the block size
;;   11 `ScsiDeviceControl.asm`: control codes for single SCSI commands
;;   12 `ScsiBlocks.asm`: block numbers, transfers from a IIgs's memory, and finding the disks again
;;   13 `ScsiDeviceEntry.asm`: makes the device information block; the fast loop for a block
;;   14 `ScsiCdControl.asm`: control codes for Apple's CD-ROM drive
;;   15 `ScsiBus.asm`: ends what is left on the bus; writes a partition map; the fast loop for pages
;;
;; INSIDE
;;
;; Y holds <SlotOffset>, to reach the card's ports, unless a routine says otherwise. An error ends the call from
;; however deep: every bank's `Fail` goes to <Abort>, which puts back the stack, the caller's page zero bytes and the
;; IIgs's speed. Some of the transfer loops for a IIgs run in native mode, with the 65816's instructions. Other
;; computers don't come to them, but for one path that doesn't look: an extended READ or WRITE for a device without
;; blocks.
;;
;; NAMES
;;
;; The names are the SDK's own.

.cpu W65C816
.a8
.i8

.include "ScsiEquates.asm"
.include "ScsiCalls.asm"

;; This bank's number, which `CallBank` needs to come back.
THIS_BANK = 0

.ifndef SECOND_COPY
; Whether this is bank 8, and not bank 0. They differ only in the four bytes at the end, which nothing reads.
SECOND_COPY = 0
.endif

.org $CC00

; The card's page, which runs at $Cn00.
.logicalorg $C700

;; What the startup scan and `PR#n` run: the card's first page starts with it at $Cn00.
;;
;; The four LDXs do nothing. Their operands, at $Cn01, $Cn03, $Cn05 and $Cn07, are the bytes that mark a card that a
;; ProDOS disk starts from; the last, 0, says that the card has SmartPort. The page is written here as slot 7's and
;; holds no address in itself, so it runs in any slot. It finds the disks, then <LoadBootBlock> starts the first.
.proc StartUp
    ldx #$20
    ldx #0
    ldx #3
    ldx #0

    ; The card's page, then $CFFF, takes the shared space from the other cards.
    lda $CFFF
    cld
    php
    sei

    ; An RTS in memory, called: the return address it leaves below the stack gives the page, so the slot.
    lda #RTS_OPCODE
    sta MainSlot
    jsr MainSlot
    tsx
    lda Stack,x
    sta MainSlot
    plp

    ; Give the shared space up again, and take it for this card by an access to its page.
    lda $CFFF
    lda MainSlot
    sta EntryPointer+1
    lda #0
    sta EntryPointer
    tay
    lda (EntryPointer),y
    ldy #$0A
    lda #0
    sta (EntryPointer),y            ; a write to ROM: only the access counts

    ; Remember that this is the startup, whose errors go to the next slot.
    lda #STARTING_UP
    sta StartupFlag

    ; The slot times 16, plus $80, is what the card's ports are reached with.
    lda MainSlot
    and #$0F
    clc
    adc #8
    asl
    asl
    asl
    asl
    sta SlotOffset

    ; Find the disks, and start from the first volume.
    tay
    ldx #THIS_BANK
    lda #CALL_FIND_DISKS
    jsr CallBank
    lda #CALL_PRODOS
    sta CallKind
    sta UnitNumber
    jsr ToSelectUnit
    jmp LoadBootBlock
.endproc

;; ProDOS's calls.
;;
;; $CnFF gives this address.
;; In: ProDosCommand = the command, ProDosUnit = the unit, ProDosBuffer = the buffer, BlockNumber = the block
;; Out: carry = set for an error, with A = its code
.proc ProDosEntry
    clc
    bcc TakeCall                    ; always
.endproc

;; SmartPort's calls, three bytes after <ProDosEntry>.
;;
;; The call's command and its parameters' address follow the caller's JSR, and the call returns behind them.
;; Out: carry = set for an error, with A = its code; X and Y = how many bytes a read or a write moved
.proc SmartPortEntry
    sec
    ; Falls into TakeCall.
.endproc

;; Serves a call: ProDOS's with the carry clear, SmartPort's with it set.
;; In: carry = set for SmartPort
;; Out: carry, A, X, Y = what the call's entry says
.proc TakeCall
    cld
    php
    sei

    ; The slot, as at <StartUp>, on the stack.
    lda #RTS_OPCODE
    sta MainSlot
    jsr MainSlot
    tsx
    lda Stack,x
    sta MainSlot
    and #$0F
    clc
    adc #8
    asl
    asl
    asl
    asl
    pha

    ; Take the shared space for this card, through a pointer that the caller gets back.
    lda EntryPointer
    pha
    lda EntryPointer+1
    pha
    lda $CFFF
    lda MainSlot
    sta EntryPointer+1
    lda #0
    sta EntryPointer
    sta StartupFlag
    tay
    lda (EntryPointer),y
    ldy #$0A
    lda #0
    sta (EntryPointer),y
    pla
    sta EntryPointer+1
    pla
    sta EntryPointer

    ; Keep the caller's page zero bytes and stack pointer, for the return.
    pla
    tay
    sty SlotOffset
    tsx
    stx SavedStack
    jsr SaveZeroPage
    plp
    bcc ProDos

    ; A SmartPort call is bank 2's.
    ldx #THIS_BANK
    lda #CALL_RUN_SMART_PORT
    jsr CallBank
    jsr ToEndCall
    ldx ResultX
    ldy ResultY
    jmp Succeed

    ProDos:
    ; The first call finds the disks.
    lda #CALL_PRODOS
    sta CallKind
    lda InitState
    cmp #INITIALIZED
    beq SelectVolume
    lda #CALL_FIND_DISKS
    jsr CallFromBank0

    SelectVolume:
    ; The unit's volume, and its first block on the disk.
    jsr ToSelectProDosUnit
    lda #CALL_PREPARE_UNIT
    jsr CallFromBank0

    ; Run the command. ProDOS's are 0 to 3; any other gets the status.
    lda ProDosCommand
    bne NotStatus

    ToStatus:
    jmp GiveSize

    NotStatus:
    cmp #1
    bne NotRead
    jmp ReadBlock

    NotRead:
    cmp #2
    bne NotWrite
    jmp WriteBlock

    NotWrite:
    cmp #3
    bne ToStatus
    jmp FormatVolume
.endproc

; What ProDOS reads at the end of the card's page.

    .byte $55, $55, $55     ; nothing reads these

;; $CnFB: SmartPort's kind, a SCSI card ($02) with extended calls ($80).
SmartPortKind:
    .byte $82

;; $CnFC: the size in blocks, 0 for one that a status call gives.
BlockCount:
    .word 0

;; $CnFE: two drives, which can be read and written, and give their status, and format.
Abilities:
    .byte $1F

;; $CnFF: where in the page ProDOS calls.
ProDosEntryOffset:
    .byte <ProDosEntry

.logicalorg $CD00

;; Reads a block for ProDOS, or for the startup.
.proc ReadBlock
    jsr ToClearBus
    jsr MakeRead
    ; Falls into RunRead.
.endproc

;; Sends the command that is ready in <CommandBlock>, takes its data if it gives some, and ends the call.
.proc RunRead
    jsr StartCommand
    ; Falls into TakeDataAndStatus.
.endproc

;; Waits for the disk's data, takes it, and ends the call.
;;
;; A disk with nothing to give goes to its status at once.
.proc TakeDataAndStatus
    lda BusStatus,y
    and #PHASE_MASK
    cmp #PHASE_DATA_IN
    beq DataIn

    ; REQ with C/D and I/O: the status phase. The disk has an error to tell.
    lda BusStatus,y
    cmp #BUS_BUSY | BUS_REQUEST | PHASE_STATUS
    beq Finish
    jsr ToCountDown
    lda TimerMiddle
    beq Finish
    bne TakeDataAndStatus

    DataIn:
    lda #CALL_RECEIVE_DATA
    jsr CallFromBank0

    Finish:
    jsr TakeStatus
    jmp FinishCommand
.endproc

;; Takes the status and the message that end a command.
;; Out: ErrorCode = the disk's status byte, 0 for good, if it gave one; Y = <SlotOffset>
.proc TakeStatus
    jsr StartTimers
    ; Falls into WaitForStatus.
.endproc

;; <TakeStatus>, with the timer already running.
.proc WaitForStatus
    lda BusStatus,y
    and #PHASE_MASK
    cmp #PHASE_STATUS
    beq StatusIn
    cmp #PHASE_MESSAGE_IN
    beq MessageIn
    jsr ToCountDown
    lda TimerMiddle
    beq WaitForMessage
    bne WaitForStatus

    StatusIn:
    lda #PHASE_STATUS >> 2
    jsr TakeStatusByte

    WaitForMessage:
    lda #0
    sta TimerMiddle

    MessageLoop:
    lda BusStatus,y
    and #PHASE_MASK
    cmp #PHASE_MESSAGE_IN
    beq MessageIn
    dec TimerMiddle
    beq Done
    bne MessageLoop

    MessageIn:
    lda #PHASE_MESSAGE_IN >> 2
    jsr TakeMessageByte
    lda #0
    sta InitiatorCommand,y
    sta ResetChip,y

    Done:
    ldy SlotOffset
    rts
.endproc

;; Calls `ClearBus`.
.proc ToClearBus
    lda #CALL_RELAY_CLEAR_BUS
    jmp CallFromBank0
.endproc

;; Calls `CountDown`.
;; Keeps: Y
.proc ToCountDown
    lda #CALL_COUNT_DOWN
    jmp CallFromBank0
.endproc

;; Writes a block for ProDOS.
;;
;; A CD-ROM can't be written.
.proc WriteBlock
    lda DeviceKind
    cmp #KIND_CD_ROM
    beq WriteProtected
    jsr ToClearBus
    jsr MakeWrite
    ; Falls into RunWrite.
.endproc

;; Sends the command that is ready in <CommandBlock>, gives it a block of data, and ends the call.
.proc RunWrite
    jsr StartCommand
    ; Falls into GiveDataAndStatus.
.endproc

;; Gives the disk a block of data, and ends the call.
.proc GiveDataAndStatus
    lda #CALL_SEND_DATA
    jsr CallFromBank0
    jsr TakeStatus
    jmp FinishCommand
.endproc

;; Ends the call with <ERROR_PROTECTED>.
.proc WriteProtected
    lda #ERROR_PROTECTED
    sta ErrorCode
    jmp Abort
.endproc

;; Takes the bus, selects the disk and sends the command in <CommandBlock>.
;; Out: Timer = started
.proc StartCommand
    jsr ToClearBusFirst
    ; Falls into StartCommandNow.
.endproc

;; <StartCommand>, where the bus is known to be clear.
;; Keeps: Y
.proc StartCommandNow
    jsr Arbitrate
    jsr SelectDisk
    jsr ToSendCommand
    ; Falls into StartTimers.
.endproc

;; Starts the timer with the volume's own time.
;; Keeps: X, Y
.proc StartTimers
    lda #$FF
    sta Timer
    sta TimerHigh
    lda CommandTimeout
    sta TimerMiddle
    rts
.endproc

;; ProDOS's status call: gives the volume's size.
;; Out: carry = clear; A = 0; X = the size's low byte, Y = its high byte
.proc GiveSize
    lda #CALL_SELECT_PRO_DOS_UNIT
    jsr CallFromBank0
    lda #CALL_CHECK_FOR_PRO_DOS
    jsr CallFromBank0
    jsr ToEndCall
    ldy VolumeSize+1
    ldx VolumeSize+2
    ; Falls into Succeed.
.endproc

;; Returns to the caller with no error.
;; Out: carry = clear; A = 0
;; Keeps: X, Y
.proc Succeed
    lda #0
    clc
    rts
.endproc

;; ProDOS's format call.
;;
;; `FormatDisk` does the work.
.proc FormatVolume
    lda #CALL_FORMAT_DISK
    jsr CallFromBank0
    ; Falls into FinishCommand.
.endproc

;; Ends a call after its command: with no error, or with what the disk's status led to.
;;
;; It returns no error, whatever the disk's status was, if <ProDosBuffer>+1 is 8, as for the startup's own read, or if
;; the disks haven't been found yet. A SmartPort call still finds the status in <ErrorCode> at its end.
.proc FinishCommand
    lda ProDosBuffer+1
    cmp #8
    beq NoError
    lda InitState
    cmp #INITIALIZED
    bne NoError
    lda ErrorCode
    bne Failed

    NoError:
    jsr ToEndCall
    lda #0
    clc
    rts

    Failed:
    ; A TEST UNIT READY and a control call look at the status themselves.
    lda CommandBlock
    beq NoError
    lda SmartPortCommand
    cmp #4
    beq NoError

    ; What a CHECK CONDITION means takes REQUEST SENSE to find out.
    lda ErrorCode
    cmp #SCSI_CHECK
    beq AskWhy
    jmp Abort

    AskWhy:
    lda #CALL_HANDLE_CHECK
    jsr CallFromBank0
    jmp NoError
.endproc

;; Makes a READ of the block in <BlockNumber>.
;; Keeps: Y
.proc MakeRead
    jsr ToUseProDosBuffer
    lda #READ_BLOCKS
    bne MakeTransfer                ; always
.endproc

;; Makes a WRITE of the block in <BlockNumber>.
;; Keeps: Y
.proc MakeWrite
    jsr ToUseProDosBuffer
    lda #WRITE_BLOCKS
    bne MakeTransfer                ; always
.endproc

;; Makes a six-byte command for one block.
;; In: A = the command; BlockNumber = the block's number on the disk, whose high byte is in <DiskBlock>
;; Keeps: X, Y
.proc MakeTransfer
    sta CommandBlock
    lda #6
    sta CommandLength
    lda DiskBlock+2
    sta CommandBlock+1
    lda BlockNumber+1
    sta CommandBlock+2
    lda BlockNumber
    sta CommandBlock+3
    lda #1
    sta CommandBlock+4
    lda #0
    sta CommandBlock+5
    rts
.endproc

;; Calls `UseProDosBuffer`.
;; Keeps: Y
.proc ToUseProDosBuffer
    lda #CALL_USE_PRO_DOS_BUFFER
    jmp CallFromBank0
.endproc

;; Reads the first volume's block 0 to $0800 and starts it.
;;
;; The block must start with 1, with something other than 0 behind it. If not, `BootFailed` goes on with the scan, or
;; says so.
.proc LoadBootBlock
    lda #CALL_PRODOS
    sta ProDosCommand
    sta CallKind
    lda #0
    sta BlockNumber
    sta BlockNumber+1
    lda #CALL_PREPARE_UNIT
    jsr CallFromBank0
    lda #8
    sta ProDosBuffer+1
    lda #0
    sta ProDosBuffer
    lda #STARTING_UP
    sta StartupFlag
    jsr ReadBlock
    ldx BootBlock+1
    beq NoBootBlock
    ldx BootBlock
    cpx #1
    bne NoBootBlock
    stx StartupFlag

    ; The boot block starts with the slot times 16 in X.
    lda SlotOffset
    and #$70
    tax
    jmp BootBlock+1

    NoBootBlock:
    lda #CALL_BOOT_FAILED
    bne CallFromBank0               ; always
.endproc

;; Calls `SelectUnit`.
.proc ToSelectUnit
    lda #CALL_SELECT_UNIT
    bne CallFromBank0               ; always
.endproc

;; Calls `SelectProDosUnit`.
.proc ToSelectProDosUnit
    lda #CALL_SELECT_PRO_DOS_UNIT
    ; Falls into CallFromBank0.
.endproc

;; Calls a routine in another bank.
;; In: A = the call, a `CALL_` value
.proc CallFromBank0
    ldx #THIS_BANK
    jmp CallBank
.endproc

;; Calls `ClearBus`.
.proc ToClearBusFirst
    lda #CALL_RELAY_CLEAR_BUS
    bne CallFromBank0               ; always
.endproc

;; Takes the bus for the card, trying until it gets it.
;; Out: Y = <SlotOffset>
;; Keeps: X, Y
.proc Arbitrate
    lda ChipMode,y
    and #~MODE_ARBITRATE & $FF
    sta ChipMode,y

    ; The chip arbitrates with the ID in its data register.
    lda OwnId,y
    sta ScsiData,y
    lda ChipMode,y
    ora #MODE_ARBITRATE
    sta ChipMode,y
    lda InitiatorCommand,y
    and #ICR_LOST
    bne Arbitrate

    ; Another ID higher than the card's on the bus wins. The two subtractions change nothing: every way leads on.
    lda ScsiData,y
    sec
    sbc OwnId,y
    beq CheckLost
    sec
    sbc OwnId,y
    bmi CheckLost

    CheckLost:
    lda InitiatorCommand,y
    and #ICR_LOST
    bne Arbitrate
    rts
.endproc

;; Selects the disk whose ID is in <TargetId>, and waits for it to answer with BSY.
;;
;; At the startup, no answer is no error here: the reads that follow find out.
;; Keeps: Y
.proc SelectDisk
    lda #ICR_SELECT
    nop
    sta InitiatorCommand,y
    nop

    ; Both IDs on the bus with SEL, while the card lets its own BSY go.
    lda OwnId,y
    ora TargetId
    sta ScsiData,y
    lda #ICR_BUSY | ICR_SELECT | ICR_DATA
    sta InitiatorCommand,y
    lda #0
    sta ChipMode,y
    lda #0
    sta BusStatus,y
    lda #ICR_SELECT | ICR_DATA
    sta InitiatorCommand,y
    ldx #$FF
    stx Timer

    Again:
    jsr WaitForBusy
    bcc Answered
    dec Timer
    bne Again
    lda StartupFlag
    cmp #STARTING_UP
    beq Answered
    lda #ERROR_IO
    sta ErrorCode

    Answered:
    lda #0
    sta InitiatorCommand,y
    clc
    rts
.endproc

;; Waits for the chip to end its arbitration.
;;
;; Nothing calls it, nor the next.
;; Out: carry = set if it took too long
;; Keeps: Y
.proc WaitForArbitrationEnd
    ldx #0

    CountDown:
    dex
    beq TookTooLong
    lda InitiatorCommand,y
    and #ICR_ARBITRATING
    bne CountDown
    clc
    rts
.endproc

;; Waits for the chip to begin its arbitration.
;; Out: carry = set if it took too long
;; Keeps: Y
.proc WaitForArbitration
    ldx #0

    CountDown:
    dex
    beq TookTooLong
    lda InitiatorCommand,y
    and #ICR_ARBITRATING
    beq CountDown
    clc
    rts
.endproc

;; Waits for BSY.
;; Out: carry = set if it took too long; X = 0 then
;; Keeps: Y
.proc WaitForBusy
    ldx #0

    CountDown:
    dex
    beq TookTooLong
    lda BusStatus,y
    and #BUS_BUSY
    beq CountDown
    clc
    rts
.endproc

;; Waits for the disk to let REQ go.
;;
;; Nothing calls it, nor the next.
;; Out: carry = set if it took too long
;; Keeps: Y
.proc WaitForNoRequest
    ldx #$FF

    CountDown:
    dex
    beq TookTooLong
    lda BusStatus,y
    and #BUS_REQUEST
    bne CountDown
    clc
    rts
.endproc

;; Waits for the disk's REQ.
;; Out: carry = set if it took too long
;; Keeps: Y
.proc WaitForRequest
    ldx #$FF

    CountDown:
    dex
    beq TookTooLong
    lda BusStatus,y
    and #BUS_REQUEST
    beq CountDown
    clc
    rts
.endproc

;; The waits' end when their time is up.
;; Out: carry = set
;; Keeps: X, Y
.proc TookTooLong
    sec
    rts
.endproc

;; Calls `SendCommand`.
;; Keeps: Y
.proc ToSendCommand
    lda #CALL_SEND_COMMAND
    jmp CallFromBank0
.endproc

;; Takes the status byte.
;; In: A = <PHASE_STATUS> / 4
;; Out: ScsiStatus, ErrorCode = the byte
.proc TakeStatusByte
    sta TargetCommand,y
    lda #CALL_RECEIVE_BYTE
    jsr CallFromBank0
    lda ReceivedByte
    sta ScsiStatus
    sta ErrorCode
    rts
.endproc

;; Takes the message byte, which nothing looks at.
;; In: A = <PHASE_MESSAGE_IN> / 4
.proc TakeMessageByte
    sta TargetCommand,y
    lda #CALL_RECEIVE_BYTE
    jmp CallFromBank0
.endproc

;; Calls `EndCall`.
.proc ToEndCall
    lda #CALL_END_CALL
    jmp CallFromBank0
.endproc

;; Keeps the caller's page zero bytes that the firmware uses.
;; Keeps: Y
.proc SaveZeroPage
    ldx #7

    Again:
    lda ParameterPointer,x
    sta SavedZeroPage,x
    lda KeptPointers,x
    sta SavedZeroPage15,x
    lda ProDosCommand,x
    sta SavedZeroPage42,x
    dex
    bpl Again
    ldx #$0A

    KeepMore:
    lda KeptPointers,x
    sta SavedZeroPage15,x
    dex
    cpx #7
    bne KeepMore
    rts
.endproc

;; Starts BASIC, after a startup that failed.
.proc GoToBasic
    jmp BasicColdStart
.endproc

;; Goes on with the startup scan at the next lower slot.
.proc GoOnWithScan
    jmp NextStartupSlot
.endproc

;; Ends the call with the error in <ErrorCode>, from however deep: every bank's `Fail` comes here.
;; Out: carry = set; A = the error; X = <ResultX>; Y = <ResultY>
.proc Abort
    jsr ToEndCall
    sta ResetChip,y

    ; The stack as it was when the call came in.
    ldx SavedStack
    inx
    txs
    ldy ResultY
    ldx ResultX
    lda ErrorCode
    sec
    rts
.endproc

; The routines that the other banks call, and the way to them.

.assert * = $CFB4, "The table is where the ROM has it."

;; The addresses of the routines that `CallBank` finds here, by the number in the upper half of a `CALL_` value.
BankTable:
    .assert * = BankTable + (CALL_START_COMMAND >> 4) * 2, "The calls look elsewhere."
    .word StartCommand
    .assert * = BankTable + (CALL_RUN_READ >> 4) * 2, "The calls look elsewhere."
    .word RunRead
    .assert * = BankTable + (CALL_RUN_WRITE >> 4) * 2, "The calls look elsewhere."
    .word RunWrite
    .assert * = BankTable + (CALL_WAIT_FOR_STATUS >> 4) * 2, "The calls look elsewhere."
    .word WaitForStatus
    .assert * = BankTable + (CALL_TAKE_DATA_AND_STATUS >> 4) * 2, "The calls look elsewhere."
    .word TakeDataAndStatus
    .assert * = BankTable + (CALL_GIVE_DATA_AND_STATUS >> 4) * 2, "The calls look elsewhere."
    .word GiveDataAndStatus
    .assert * = BankTable + (CALL_ABORT >> 4) * 2, "The calls look elsewhere."
    .word Abort
    .assert * = BankTable + (CALL_GO_TO_BASIC >> 4) * 2, "The calls look elsewhere."
    .word GoToBasic
    .assert * = BankTable + (CALL_GO_ON_WITH_SCAN >> 4) * 2, "The calls look elsewhere."
    .word GoOnWithScan
    .assert * = BankTable + (CALL_READ_BLOCK >> 4) * 2, "The calls look elsewhere."
    .word ReadBlock
    .assert * = BankTable + (CALL_TAKE_STATUS >> 4) * 2, "The calls look elsewhere."
    .word TakeStatus
    .assert * = BankTable + (CALL_START_COMMAND_NOW >> 4) * 2, "The calls look elsewhere."
    .word StartCommandNow

.include "ScsiCallBank.asm"

; Nothing reads the last four bytes of either copy.
.if SECOND_COPY
    .byte $D7, 0, 0, 0
.else
    .byte $02, "140"
.endif
