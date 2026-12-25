; retrocore: style=strict
;; SCSI CARD FIRMWARE, BANK 6: FORMATTING, AND WHAT ERRORS MEAN
;;
;; Formats a disk for ProDOS, with a partition map; finds out what a disk's error means, and mends a bad block; and
;; tries whether a disk answers.

.cpu W65C816
.a8
.i8

.include "ScsiEquates.asm"
.include "ScsiCalls.asm"

;; This bank's number, which `CallBank` needs to come back.
THIS_BANK = 6

.org $CC00

;; Formats the volume.
;;
;; On a disk that has a partition map that does nothing, so its partitions stay; any other is formatted whole and gets
;; a map with one ProDOS partition. A CD-ROM is an error.
.proc FormatDisk
    lda DeviceKind
    cmp #KIND_CD_ROM
    bne CanWrite
    lda #ERROR_PROTECTED
    jmp Fail

    CanWrite:
    lda BufferPointer
    sta SavedDiskPointer
    lda BufferPointer+1
    sta SavedDiskPointer+1
    jsr LookForMap
    bcs NoMap
    rts

    NoMap:
    jsr ToFormatDevice
    jsr WriteMap
    lda #CALL_RESCAN
    jmp CallFromBank6
.endproc

;; Calls `FormatDevice`.
.proc ToFormatDevice
    lda #CALL_FORMAT_DEVICE
    ; Falls into CallFromBank6.
.endproc

;; Calls a routine in another bank.
;; In: A = the call, a `CALL_` value
.proc CallFromBank6
    ldx #THIS_BANK
    ldy SlotOffset
    jsr CallBank
    rts
.endproc

;; Writes a partition map with one ProDOS partition for the whole disk.
.proc WriteMap
    jsr MeasureDisk
    jsr WriteMapBlocks
    rts
.endproc

;; Reads the disk's capacity and works out the partition's size.
;;
;; The first 64 blocks are the map's. The disk's last block stays unused, and 5 more on a hard disk.
.proc MeasureDisk
    lda #0
    sta BufferPointer
    sta ParameterPointer
    lda #>BlockBuffer
    sta BufferPointer+1
    sta ParameterPointer+1
    ldy #2
    lda ParameterPointer
    sta (ParameterPointer),y
    iny
    lda ParameterPointer+1
    sta (ParameterPointer),y
    lda #CALL_READ_CAPACITY
    jsr CallFromBank6
    lda #0
    sta BufferPointer
    lda #>BlockBuffer
    sta BufferPointer+1
    ldy #3
    lda (BufferPointer),y
    sta Capacity+3
    sec
    ldx DeviceKind
    cpx #KIND_DISK
    beq HardDisk
    sbc #FIRST_PARTITION
    jmp KeepByte

    HardDisk:
    sbc #FIRST_PARTITION + 5

    KeepByte:
    sta PartitionSize,y
    dey

    NextByte:
    lda (BufferPointer),y
    sta Capacity,y
    sbc #0
    sta PartitionSize,y
    dey
    bpl NextByte
    ldy #6
    lda (BufferPointer),y
    sta BlockSize
    iny
    lda (BufferPointer),y
    sta BlockSize+1
    rts
.endproc

;; Writes block 0, with the disk's size, and the map's two blocks.
.proc WriteMapBlocks
    lda #0
    sta BlockNumber
    sta BlockNumber+1
    sta BufferPointer
    lda #>BlockBuffer
    sta BufferPointer+1
    jsr ClearPage

    ; Block 0: `ER`, the block size, and the disk's size.
    lda #'E'
    ldy #0
    sta (BufferPointer),y
    iny
    lda #'R'
    sta (BufferPointer),y
    lda BlockSize
    iny
    sta (BufferPointer),y
    iny
    lda BlockSize+1
    sta (BufferPointer),y
    ldx #0
    ldy #4

    CopyCapacity:
    lda Capacity,x
    sta (BufferPointer),y
    inx
    iny
    cpx #8
    bne CopyCapacity

    ; One driver, which `FinishDriverMap` doesn't fill in.
    ldy #17
    lda #1
    sta (BufferPointer),y
    lda #CALL_FINISH_DRIVER_MAP
    jsr CallFromBank6
    jsr WriteMapBlock
    lda #1
    jsr NextMapBlock
    lda #CALL_MAKE_MAP_ENTRY
    jsr CallFromBank6
    jsr WriteMapBlock
    lda #2
    jsr NextMapBlock
    lda #CALL_MAKE_PRO_DOS_ENTRY
    jsr CallFromBank6
    jsr WriteMapBlock
    ldy SlotOffset
    rts
.endproc

;; Writes the block in <BlockBuffer>.
.proc WriteMapBlock
    jsr MakeMapWrite
    lda #CALL_RUN_WRITE
    jmp CallFromBank6
.endproc

;; Goes to a block, and clears the first 256 bytes of the buffer.
;; In: A = the block's number
;; Keeps: X
.proc NextMapBlock
    sta BlockNumber
    lda #0
    sta BlockNumber+1
    sta BufferPointer
    lda #>BlockBuffer
    sta BufferPointer+1
    jsr ClearPage
    rts
.endproc

;; Clears 256 bytes at <BufferPointer>.
;; Keeps: X
.proc ClearPage
    lda #0
    tay

    ClearByte:
    sta (BufferPointer),y
    iny
    bne ClearByte
    rts
.endproc

;; Looks whether the disk has a partition map.
;; Out: carry = clear if it has
.proc LookForMap
    lda #CALL_CHECK_FOR_MAP
    jsr CallFromBank6
    lda MapFound
    beq NoMap
    clc
    rts

    NoMap:
    sec
    rts
.endproc

;; Makes a READ of the block in <BlockNumber>.
;;
;; Nothing calls it.
;; Keeps: X, Y
.proc MakeMapRead
    lda #READ_BLOCKS
    jmp MakeMapTransfer
.endproc

;; Makes a WRITE of the block in <BlockNumber>.
;; Keeps: X, Y
.proc MakeMapWrite
    lda #WRITE_BLOCKS
    jmp MakeMapTransfer
.endproc

;; Makes a six-byte command for one block.
;; In: A = the command
;; Keeps: X, Y
.proc MakeMapTransfer
    sta CommandBlock
    lda #6
    sta CommandLength
    lda #0
    sta CommandBlock+1
    lda BlockNumber+1
    sta CommandBlock+2
    lda BlockNumber
    sta CommandBlock+3
    lda #1
    sta CommandBlock+4
    rts
.endproc

;; Keeps <BlockNumber>.
;;
;; Nothing calls it.
;; Keeps: X, Y
.proc KeepBlockNumber
    lda BlockNumber
    sta VolumeBlock
    lda BlockNumber+1
    sta VolumeBlock+1
    rts
.endproc

;; Puts back <BlockNumber>.
;;
;; Nothing calls it.
;; Keeps: X, Y
.proc RestoreBlockNumber
    lda VolumeBlock
    sta BlockNumber
    lda VolumeBlock+1
    sta BlockNumber+1
    rts
.endproc

;; Finds out what a disk's CHECK CONDITION on a read means, and mends it if it can.
;;
;; After any other command it does nothing.
.proc HandleCheck
    lda CommandBlock
    cmp #READ_BLOCKS
    beq IsTransfer
    cmp #WRITE_BLOCKS
    rts

    IsTransfer:
    lda #0
    sta ErrorCode
    jsr KeepCommand

    ; If the disk could do the command after all, the block may be going bad. Read it ten times, then write and
    ; read it ten times, and if it still fails have the disk put another in its place.
    jsr FindReason
    bcs HardError
    jsr TestReads
    bcc Mended
    jsr TestWrites
    bcc Mended
    jsr ReplaceBlock
    bcs IoErrorFailure

    Mended:
    clc
    lda #0
    sta ErrorCode
    rts

    HardError:
    ; The disk couldn't. Try once more.
    jsr UseBlockBuffer
    lda SmartPortCommand
    cmp #WRITE_BLOCKS
    beq TryWriteAgain
    jsr ReadBlockAgainToBuffer
    bcs IoErrorFailure
    bcc Mended

    TryWriteAgain:
    jsr WriteBlockAgain
    bcc Mended
    ; Falls into IoErrorFailure.
.endproc

;; Ends the call with <ERROR_IO>.
.proc IoErrorFailure
    lda #ERROR_IO
    jmp Fail
.endproc

;; Calls `AskSense`.
.proc ToAskSense
    lda #CALL_ASK_SENSE
    jmp CallFromBank6
.endproc

;; Asks the disk what went wrong.
;; Out: carry = clear if it did the command, but not easily
.proc FindReason
    jsr ToAskSense
    ldx #2

    ; UNIT ATTENTION, 6, and NOT READY, 2, are about the disk; RECOVERED ERROR is 1.
    lda SenseData,x
    cmp #6
    beq CheckDisk
    cmp #2
    beq CheckDisk
    and #$07
    cmp #1
    beq Recovered
    sec
    bcs Done                        ; always

    Recovered:
    clc

    Done:
    ldy SlotOffset
    rts
.endproc

;; Loads the sense code.
;; Out: A = the sense code
;; Keeps: Y
.proc LoadSenseCode
    ldx #SENSE_CODE
    lda SenseData,x
    rts
.endproc

;; Ends the call with what the disk's sense code says: that the disk was changed, or that it isn't there.
;; Entry:
;;   Changed = where <WaitForDisk> goes
.proc CheckDisk
    jsr LoadSenseCode

    ; $28 is a changed disk; $B7, of Apple's CD-ROM drive, one that has to be waited for; $B0 a drive with no
    ; disk.
    cmp #SENSE_CHANGED
    beq Changed
    cmp #SENSE_WAIT
    beq WaitForDisk
    cmp #SENSE_NO_DISK
    beq Offline

    Changed:
    ; Find the disks again. SmartPort has its own error for a changed disk; ProDOS gets an I/O error.
    jsr ToRescan
    lda CallKind
    cmp #CALL_PRODOS
    bne ChangedForCall
    lda #ERROR_IO
    bne FailWithPorts               ; always

    ChangedForCall:
    lda #ERROR_CHANGED
    ; Falls into FailWithPorts.
.endproc

;; Ends the call with an error.
;; In: A = the error
.proc FailWithPorts
    ldy SlotOffset
    jmp Fail
.endproc

;; Ends the call with <ERROR_OFFLINE>.
.proc Offline
    lda #ERROR_OFFLINE
    bne FailWithPorts               ; always
.endproc

;; Calls `Rescan`.
.proc ToRescan
    lda #CALL_RESCAN
    jmp CallFromBank6
.endproc

;; Waits for the disk to be ready, up to 255 tries.
;; Out: carry = set if it isn't; clear also where the disk was changed or isn't there
.proc WaitUntilReady
    lda #$FF
    sta SavedTransferStack

    TryAgain:
    lda #CALL_TEST_READY
    jsr CallFromBank6
    lda ScsiStatus
    beq Ready
    jsr WaitAWhile
    jsr ToAskSense
    jsr LoadSenseCode
    cmp #SENSE_CHANGED
    beq Ready
    cmp #SENSE_NO_DISK
    beq Ready
    dec SavedTransferStack
    bne TryAgain
    sec
    rts

    Ready:
    clc
    rts
.endproc

;; Waits for the drive to have its disk ready, which is then a changed one.
.proc WaitForDisk
    jsr WaitUntilReady
    bcc CheckDisk::Changed
    jmp IoErrorFailure
.endproc

;; Waits about a quarter of a second.
;; Keeps: Y
.proc WaitAWhile
    tya
    ldx #$FF
    ldy #$C0

    DelayLoop:
    dex
    bne DelayLoop
    dey
    bne DelayLoop
    tay
    rts
.endproc

;; Reads the block ten times.
;; Out: carry = set if five or more failed
.proc TestReads
    lda #0
    sta FailedReads
    sta TryCount

    ReadAgain:
    jsr ReadBlockAgain
    bcc CountTry
    inc FailedReads

    CountTry:
    inc TryCount
    lda TryCount
    cmp #10
    bne ReadAgain
    lda FailedReads
    cmp #10
    beq AllFailed
    cmp #5
    rts

    AllFailed:
    jmp IoErrorFailure
.endproc

;; Writes and reads the block ten times.
;; Out: carry = set at the first that fails
.proc TestWrites
    lda #0
    sta TryCount

    TryAgain:
    jsr WriteBlockAgain
    bcs Failed
    jsr ReadBlockAgain
    bcs Failed
    inc TryCount
    lda TryCount
    cmp #10
    bne TryAgain
    clc
    rts

    Failed:
    sec
    rts
.endproc

;; Has the disk put another block in this one's place, until it can be written.
;;
;; If the first write fails, that takes <TestWrites>.
;; Out: carry = set if the disk can't
.proc ReplaceBlock
    lda #CALL_REPLACE_BAD_BLOCK
    jsr CallAgain
    lda #CALL_RESTORE_TRANSFER_MODE
    jsr CallAgain
    lda ErrorCode
    bne Failed
    jsr WriteBlockAgain
    bcs WriteFailed
    rts

    WriteFailed:
    jsr TestWrites
    bcs ReplaceBlock
    rts

    Failed:
    sec
    rts
.endproc

;; Reads the block into <BlockBuffer>.
;; Out: carry = set for an error
.proc ReadBlockAgain
    jsr UseBlockBuffer
    ; Falls into ReadBlockAgainToBuffer.
.endproc

;; Reads the block.
;; Out: carry = set for an error
.proc ReadBlockAgainToBuffer
    lda #CALL_MAKE_DISK_READ
    jsr CallFromBank6
    jsr ToStartCommand
    jsr ToReceiveData
    lda #CALL_TAKE_STATUS
    jsr CallFromBank6
    ; Falls into CheckStatus.
.endproc

;; Gets whether the last command failed.
;; Out: carry = set if it did
;; Keeps: X, Y
.proc CheckStatus
    lda ScsiStatus
    beq Succeed
    sec
    rts

    Succeed:
    clc
    rts
.endproc

;; Writes the block from <BlockBuffer>.
;; Out: carry = set for an error
.proc WriteBlockAgain
    jsr UseBlockBuffer
    lda #CALL_MAKE_DISK_WRITE
    jsr CallFromBank6
    jsr ToStartCommand
    jsr ToSendData
    lda #CALL_TAKE_STATUS
    jsr CallFromBank6
    jmp CheckStatus
.endproc

;; Calls `StartCommand`.
.proc ToStartCommand
    lda #CALL_START_COMMAND
    ; Falls into CallAgain.
.endproc

;; Calls a routine in another bank.
;; In: A = the call, a `CALL_` value
.proc CallAgain
    ldx #THIS_BANK
    jsr CallBank
    rts
.endproc

;; Calls `ReceiveData`.
.proc ToReceiveData
    lda #CALL_RECEIVE_DATA
    bne CallAgain                   ; always
.endproc

;; Calls `SendData`.
.proc ToSendData
    lda #CALL_SEND_DATA
    bne CallAgain                   ; always
.endproc

;; Points <BufferPointer> to <BlockBuffer>.
;; Keeps: X, Y
.proc UseBlockBuffer
    lda #0
    sta BufferPointer
    lda #>BlockBuffer
    sta BufferPointer+1
    rts
.endproc

;; Keeps the command that failed.
;; Keeps: X, Y
.proc KeepCommand
    lda CommandBlock
    sta SmartPortCommand
    rts
.endproc

;; Looks whether there is a disk with the ID in <TargetId>, in two tries.
;; Out: ErrorCode = 0 if there is
.proc ReachDisk
    lda #2
    sta ReachTries

    TryAgain:
    lda #0
    sta ErrorCode
    jsr TryDisk
    bcc Done
    dec ReachTries
    bne TryAgain

    Done:
    rts
.endproc

;; Takes the bus, selects the disk and asks it whether it is ready.
;; Out: carry = set with <ERROR_IO> if it didn't answer
.proc TryDisk
    jsr ClearBusFirst
    bcs NoDisk
    jsr Arbitrate
    bcs NoDisk
    jsr SelectDisk
    bcs NoDisk
    lda #CALL_POLL_DISK
    jsr CallFromBank6
    clc
    rts
.endproc

;; The end when the disk doesn't answer.
;; Out: carry = set; ErrorCode = <ERROR_IO>
;; Keeps: X, Y
.proc NoDisk
    lda #ERROR_IO
    sta ErrorCode
    sec
    rts
.endproc

;; Clears the bus.
;;
;; If it can't, the call ends there, so the branch here is never taken.
.proc ClearBusFirst
    jsr ToRelayClearBus
    bcs NoDisk
    rts
.endproc

;; Takes the bus for the card, trying until it gets it.
;; Out: carry = set if a higher ID has it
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

    ; An ID higher than the card's on the bus wins.
    lda ScsiData,y
    sec
    sbc OwnId,y
    beq CheckLost
    sec
    sbc OwnId,y
    bmi CheckLost
    sec
    rts

    CheckLost:
    lda InitiatorCommand,y
    and #ICR_LOST
    bne Arbitrate
    clc
    rts
.endproc

;; Selects the disk whose ID is in <TargetId>.
;; Out: carry = set if it doesn't answer
.proc SelectDisk
    lda #ICR_SELECT
    sta InitiatorCommand,y
    nop
    lda OwnId,y

    ; Both IDs on the bus with SEL, while the card lets its own BSY go.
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
    sta Timer

    WaitForAnswer:
    jsr ToWaitForBusy
    bcc Answered
    dec Timer
    bne WaitForAnswer
    jmp NoAnswer

    Answered:
    lda #0
    sta InitiatorCommand,y
    clc
    rts
.endproc

;; Calls `RelayClearBus`.
.proc ToRelayClearBus
    lda #CALL_RELAY_CLEAR_BUS
    jmp CallFromBank6
.endproc

;; Calls `WaitForBusy`.
;; Out: carry = set if BSY didn't come
.proc ToWaitForBusy
    lda #CALL_WAIT_FOR_BUSY
    jsr CallFromBank6
    lda SelectionTries
    beq NoAnswer
    clc
    rts
.endproc

;; The end when the disk doesn't answer.
;; Out: carry = set
;; Keeps: X, Y
.proc NoAnswer
    sec
    rts
.endproc

;; Ends the call with an error, through `Abort`.
;; In: A = the error
.proc Fail
    sta ErrorCode
    lda #CALL_ABORT
    ldx #0
    jmp CallBank
.endproc

; The routines that the other banks call, and the way to them.

.assert * = $CFB5, "The table is where the ROM has it."

;; The addresses of the routines that `CallBank` finds here, by the number in the upper half of a `CALL_` value.
BankTable:
    .assert * = BankTable + (CALL_FORMAT_DISK >> 4) * 2, "The calls look elsewhere."
    .word FormatDisk
    .assert * = BankTable + (CALL_HANDLE_CHECK >> 4) * 2, "The calls look elsewhere."
    .word HandleCheck
    .assert * = BankTable + (CALL_LOOK_FOR_MAP >> 4) * 2, "The calls look elsewhere."
    .word LookForMap
    .assert * = BankTable + (CALL_TRY_DISK >> 4) * 2, "The calls look elsewhere."
    .word TryDisk
    .assert * = BankTable + (CALL_REACH_DISK >> 4) * 2, "The calls look elsewhere."
    .word ReachDisk
    .assert * = BankTable + (CALL_WAIT_UNTIL_READY >> 4) * 2, "The calls look elsewhere."
    .word WaitUntilReady
    .assert * = BankTable + (CALL_CHECK_DISK >> 4) * 2, "The calls look elsewhere."
    .word CheckDisk

.include "ScsiCallBank.asm"

    ; Nothing reads these.
    .byte $02, "140"
