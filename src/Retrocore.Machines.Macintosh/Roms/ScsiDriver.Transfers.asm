; retrocore: style=strict
;; Macintosh SCSI disk driver: reads and writes ($0E6A-$13E3)
;;
;; With the SCSI Manager 4.3 a request goes on by itself: <ReadWriteDisk> starts it, and <FinishTransfer> is called when
;; it is done. With the original one, or if <DriverSettings::WAITS> says so, the driver waits for it.
;;
;; A transfer's result is 0, <GOES_ON>, an error below 0 such as <DISK_REPORTED>, or a number above 0 that
;; <TransferOldWay> passes on: an error that the original SCSI Manager gave for the data, or the command's status.

;; The stack of <ReadWriteDisk>, from A6.
.enum ReadWriteFrame
    ;; Where the registers are kept.
    SAVED = -30
    ;; Other than 0 once the bytes are transferred: a byte.
    IS_DONE = -2
    ;; Always 0: a byte.
    IMMEDIATE = -1
    ;; The <DeviceEntry>.
    DEVICE = 8
    ;; The <IoParam>.
    REQUEST = 12
.endenum

;; Reads or writes blocks of a partition.
;;
;; <ReadWriteFrame::IMMEDIATE> is to tell that the call doesn't wait in the queue, for the driver to wait for the
;; transfer. By a mistake it is always 0: the bit is in the word's high byte, and the low one is kept.
;; In: 4(a7) = the <DeviceEntry>, 8(a7) = the <IoParam>
;; Out: d0 = 0, <GOES_ON> or an error, a word, d1-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc ReadWriteDisk
    link a6,#ReadWriteFrame::IS_DONE
    movem.l d3-d7/a3-a4,-[a7]
    movea.l [ReadWriteFrame::REQUEST,a6],a3
    clr.b [ReadWriteFrame::IS_DONE,a6]
    moveq #0,d0
    move.b [IoParam::TRAP + 1,a3],d0
    cmpi.w #WRITE_CALL,d0
    seq d3
    neg.b d3
    ext.w d3
    ext.l d3
    move.l d3,d4

    ; The first block, D7, from a position of 32 or of 64 bits.
    move.w #WIDE_POSITION,d0
    and.w [IoParam::POSITION_MODE,a3],d0
    beq ShortPosition
    lea [IoParam::POSITION,a3],a4
    move.l [2,a4],d0
    lsl.l #7,d0 ; bits 16 to 47 of the position, for the block's upper bits
    moveq #BLOCK_SHIFT,d1
    move.w [6,a4],d2 ; the low long's low word, for the rest
    lsr.w d1,d2
    moveq #0,d1
    move.w d2,d1
    move.l d1,d7
    add.l d0,d7
    bra FindDrive

    ShortPosition:
    moveq #BLOCK_SHIFT,d0
    move.l [IoParam::POSITION,a3],d7
    lsr.l d0,d7

    FindDrive:
    ; How many blocks, D5, and the drive.
    moveq #BLOCK_SHIFT,d0
    move.l [IoParam::COUNT,a3],d5
    lsr.l d0,d5
    clr.w d6
    moveq #DRIVES,d3

    NextDrive:
    move.l d6,d0
    asl.w #DRIVE_SHIFT,d0
    lea [Global::DRIVES,a5],a0
    lea [0,a0,d0.w],a4
    moveq #0,d0
    move.w [DriveRecord::NUMBER,a4],d0
    move.w [IoParam::DRIVE,a3],d1
    ext.l d1
    cmp.l d0,d1
    beq CheckFound
    move.w d6,d0
    addq.w #1,d6
    cmp.w d6,d3
    bgt NextDrive

    CheckFound:
    cmpi.w #DRIVES,d6
    bne CheckLocked
    moveq #ERROR_NO_DRIVE,d6
    bra.w GiveResult

    CheckLocked:
    tst.l d4
    beq CheckRange
    tst.b [DriveRecord::LOCKED,a4]
    beq CheckRange
    moveq #ERROR_LOCKED,d6
    bra.w GiveResult

    CheckRange:
    ; The bytes are whole blocks, and inside of the partition. A drive that goes by the whole disk
    ; (<ControlCode::USE_WHOLE_DISK>) has no end to check.
    move.l #BLOCK_BYTES - 1,d0
    and.l [IoParam::COUNT,a3],d0
    bne OutOfRange
    tst.l [DriveRecord::START,a4]
    beq Start
    move.l d7,d0
    add.l d5,d0
    cmp.l [DriveRecord::BLOCKS,a4],d0
    bls Start

    OutOfRange:
    moveq #ERROR_PARAMETER,d6
    bra.w GiveResult

    Start:
    ; Keeps the request for <ContinueTransfer>.
    move.l a3,[Global::REQUEST,a5]
    move.l [IoParam::BUFFER,a3],[Global::REQUEST_BUFFER,a5]
    move.l d5,[Global::REQUEST_BLOCKS,a5]
    move.l [DriveRecord::START,a4],d0
    add.l d7,d0
    move.l d0,[Global::REQUEST_BLOCK,a5]
    move.l d4,[Global::REQUEST_WRITES,a5]
    move.w #IMMEDIATE,d0
    and.w [IoParam::TRAP,a3],d0
    move.b d0,[ReadWriteFrame::IMMEDIATE,a6]
    moveq #0,d7
    moveq #0,d0
    move.l d0,[Global::TRIES,a5]
    bra.w CompareTries

    Try:
    tst.b [ReadWriteFrame::IMMEDIATE,a6]
    bne TryAndWait
    tst.b [Global::WAITS,a5]
    bne TryAndWait
    tst.b [Global::USES_NEW_MANAGER,a5]
    beq TryOldWay
    pea [FinishTransfer,pc]
    move.l [IoParam::BUFFER,a3],-[a7]
    move.l [Global::REQUEST_BLOCK,a5],-[a7]
    move.l d5,-[a7]
    move.l d4,-[a7]
    jsr [StartTransfer,pc]
    move.w d0,d6
    cmpi.w #GOES_ON,d6
    lea [20,a7],a7
    bne CheckResult
    ext.l d6
    move.l d6,d0
    bra.w Return

    TryOldWay:
    move.l [IoParam::BUFFER,a3],-[a7]
    move.l [Global::REQUEST_BLOCK,a5],-[a7]
    move.l d5,-[a7]
    move.l d4,-[a7]
    jsr [TransferOldWay,pc]
    move.w d0,d6
    lea [16,a7],a7
    bra CheckResult

    TryAndWait:
    moveq #0,d0
    move.l d0,-[a7]
    move.l [IoParam::BUFFER,a3],-[a7]
    move.l [Global::REQUEST_BLOCK,a5],-[a7]
    move.l d5,-[a7]
    move.l d4,-[a7]
    jsr [TransferBlocks,pc]
    move.w d0,d6
    cmpi.w #GOES_ON,d6
    lea [20,a7],a7
    bne CheckResult
    ext.l d6
    move.l d6,d0
    bra Return

    CheckResult:
    tst.w d6
    bne CheckReport
    move.b #1,[ReadWriteFrame::IS_DONE,a6]
    bra Finish

    CheckReport:
    ; If the disk reported something, perhaps it can be put right. Then, or after another error, tries again.
    cmpi.w #DISK_REPORTED,d6
    bne NextTry
    jsr [RepairBlock,pc]
    move.w d0,d6
    bne Finish

    NextTry:
    addq.l #1,d7

    CompareTries:
    moveq #MOST_TRIES,d0
    cmp.l d7,d0
    bgt.w Try

    Finish:
    tst.b [ReadWriteFrame::IS_DONE,a6]
    beq Failed

    ; All of it is done.
    movea.l [ReadWriteFrame::DEVICE,a6],a0
    move.l [IoParam::COUNT,a3],d0
    move.l d0,[IoParam::ACTUAL,a3]
    add.l d0,[DeviceEntry::POSITION,a0]
    bra GiveResult

    Failed:
    moveq #ERROR_IO,d6
    moveq #0,d0
    move.l d0,[IoParam::ACTUAL,a3]

    GiveResult:
    ext.l d6
    move.l d6,d0

    Return:
    movem.l [ReadWriteFrame::SAVED,a6],d3-d7/a3-a4
    unlk a6
    rts
.endproc

;; The stack of <StartTransfer>, from A6.
.enum StartTransferFrame
    ;; Where the registers are kept.
    SAVED = -24
    ;; Other than 0 to write.
    WRITES = 8
    ;; How many blocks.
    BLOCKS = 12
    ;; The first block.
    BLOCK = 16
    ;; Where the bytes are or go.
    BUFFER = 20
    ;; The routine to call, or 0.
    ROUTINE = 24
.endenum

;; Starts a transfer by the SCSI Manager 4.3, and waits for its end if there is no routine to call then.
;;
;; A command can't have more than <MOST_BLOCKS>. What is more than that, or the second part of a read that is split
;; (<Global::SPLIT_READS>), is left for <ContinueTransfer>, and only a transfer with a routine goes there.
;; In: 4(a7) = other than 0 to write, 8(a7) = how many blocks, 12(a7) = the first one, 16(a7) = where the bytes are or
;;   go, 20(a7) = the routine to call, or 0
;; Out: d0 = <GOES_ON> when there is a routine, and else 0, <DISK_REPORTED> or <COMMAND_FAILED>, a word, d1-d2, a0-a1 =
;;   changed
;; Keeps: d3-d7, a2-a7
.proc StartTransfer
    link a6,#0
    movem.l d4-d7/a3-a4,-[a7]
    move.l [StartTransferFrame::WRITES,a6],d5
    movea.l [StartTransferFrame::BUFFER,a6],a3
    move.l [StartTransferFrame::BLOCK,a6],d6
    move.l [StartTransferFrame::BLOCKS,a6],d7
    movea.l [Global::BLOCK,a5],a4
    cmpi.l #MOST_BLOCKS,d7
    bls CheckSplit
    move.l d7,d0
    sub.l #MOST_BLOCKS,d0
    move.l d0,[Global::BLOCKS_LEFT,a5]
    move.l #MOST_BLOCKS,d7
    move.l d7,d4
    moveq #BLOCK_SHIFT,d0
    move.l d4,d1
    lsl.l d0,d1
    add.l a3,d1
    move.l d1,[Global::NEXT_BUFFER,a5]
    move.l d6,d0
    add.l d4,d0
    move.l d0,[Global::NEXT_BLOCK,a5]
    bra SetCommand

    CheckSplit:
    moveq #0,d0
    move.l d0,[Global::BLOCKS_LEFT,a5]
    tst.l [Global::SPLIT_READS,a5]
    beq SetCommand
    tst.l [StartTransferFrame::ROUTINE,a6]
    beq SetCommand
    tst.l d5
    bne SetCommand
    moveq #SPLIT_BLOCKS,d0
    cmp.l d7,d0
    bcc SetCommand
    moveq #MOST_SPLIT_BLOCKS,d0
    cmp.l d7,d0
    bls SetCommand
    move.l d7,d0
    moveq #SPLIT_BLOCKS,d1
    sub.l d1,d0
    move.l d0,[Global::BLOCKS_LEFT,a5]
    moveq #SPLIT_BLOCKS,d7
    move.l d7,d4
    moveq #BLOCK_SHIFT,d0
    move.l d4,d2
    lsl.l d0,d2
    add.l a3,d2
    move.l d2,[Global::NEXT_BUFFER,a5]
    move.l d6,d0
    add.l d4,d0
    move.l d0,[Global::NEXT_BLOCK,a5]

    SetCommand:
    ; The command: the block, and with a shift to the left the number of blocks, whose low byte is followed by the
    ; command's last one.
    move.l d6,[TransferBlock::COMMAND + LongCommand::BLOCK,a4]
    move.l d7,d0
    lsl.l #8,d0
    move.l d0,[TransferBlock::COMMAND + LongCommand::UNUSED,a4]
    move.l [Global::FLAGS,a5],[ActionBlock::FLAGS,a4]
    move.w [Global::MORE_FLAGS,a5],[TransferBlock::MORE_FLAGS,a4]
    tst.b [Global::ASKS_SYNCHRONOUS,a5]
    beq SetDirection
    ori.l #ASK_SYNCHRONOUS,[ActionBlock::FLAGS,a4]
    clr.b [Global::ASKS_SYNCHRONOUS,a5]

    SetDirection:
    tst.l d5
    beq IsRead
    ori.b #DIRECTION_OUT >> 24,[ActionBlock::FLAGS,a4]
    move.b #COMMAND_WRITE,[TransferBlock::COMMAND,a4]
    bra SetBuffer

    IsRead:
    ori.l #DIRECTION_IN,[ActionBlock::FLAGS,a4]
    move.b #COMMAND_READ,[TransferBlock::COMMAND,a4]

    SetBuffer:
    move.l a3,[TransferBlock::BUFFER,a4]
    moveq #BLOCK_SHIFT,d0
    move.l d7,d1
    lsl.l d0,d1
    move.l d1,[TransferBlock::BYTES,a4]
    tst.l [StartTransferFrame::ROUTINE,a6]
    beq Wait
    move.l [StartTransferFrame::ROUTINE,a6],[ActionBlock::COMPLETION,a4]
    movea.l a4,a0
    moveq #SCSI_ACTION,d0
    Trap SCSIAction

    ; A request that didn't start is done.
    tst.w d0
    beq GoesOn
    move.l a4,-[a7]
    jsr [FinishTransfer,pc]

    GoesOn:
    moveq #GOES_ON,d0
    bra Return

    Wait:
    ; Without a routine it waits.
    moveq #0,d0
    move.l d0,[ActionBlock::COMPLETION,a4]
    movea.l a4,a0
    moveq #SCSI_ACTION,d0
    Trap SCSIAction
    moveq #0,d0
    move.b [TransferBlock::STATUS,a4],d0
    cmpi.w #CHECK_STATUS,d0
    bne CheckError
    moveq #DISK_REPORTED,d0
    bra Return

    CheckError:
    tst.w [ActionBlock::RESULT,a4]
    beq IsDone
    moveq #COMMAND_FAILED,d0
    bra Return

    IsDone:
    moveq #0,d0

    Return:
    movem.l [StartTransferFrame::SAVED,a6],d4-d7/a3-a4
    unlk a6
    rts
.endproc

;; Gets the driver's <DeviceEntry>, for <FinishTransfer>.
;; Out: d0 = its address
;; Keeps: d1-d7, a0-a7
.proc GetDevice
    link a6,#0
    move.l [Global::DEVICE_ENTRY,a5],d0
    unlk a6
    rts
.endproc

;; The stack of <ContinueTransfer>, from A6.
.enum ContinueFrame
    ;; Where the registers are kept.
    SAVED = -16
    ;; The <DeviceEntry>.
    DEVICE = -4
    ;; The <TransferBlock>.
    BLOCK = 8
.endenum

;; Goes on after a transfer by the SCSI Manager 4.3 has ended: with what is left, or with another try after an
;; error.
;;
;; What is left is always read. That is right for a read that was split (<Global::SPLIT_READS>), but by a mistake what
;; is left of a write of more than <MOST_BLOCKS> is read too.
;; In: 4(a7) = the <TransferBlock>
;; Out: d0 = <GOES_ON>, 0 when all is done, or <ERROR_IO>, a word, d1-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc ContinueTransfer
    link a6,#ContinueFrame::DEVICE
    movem.l d7/a3-a4,-[a7]
    movea.l [ContinueFrame::BLOCK,a6],a4
    movea.l [Global::REQUEST,a5],a3
    move.l [Global::DEVICE_ENTRY,a5],[ContinueFrame::DEVICE,a6]
    tst.w [ActionBlock::RESULT,a4]
    bne HasFailed
    tst.l [Global::BLOCKS_LEFT,a5]
    beq AllDone
    pea [FinishTransfer,pc]
    move.l [Global::NEXT_BUFFER,a5],-[a7]
    move.l [Global::NEXT_BLOCK,a5],-[a7]
    move.l [Global::BLOCKS_LEFT,a5],-[a7]
    moveq #0,d0
    move.l d0,-[a7]
    jsr [StartTransfer,pc]
    moveq #GOES_ON,d0
    lea [20,a7],a7
    bra.w Return

    AllDone:
    movea.l [ContinueFrame::DEVICE,a6],a0
    move.l [IoParam::COUNT,a3],d0
    move.l d0,[IoParam::ACTUAL,a3]
    add.l d0,[DeviceEntry::POSITION,a0]
    moveq #0,d0
    bra Return

    HasFailed:
    ; Tries the whole request again, until it has failed <MOST_TRIES> + 2 times.
    move.l [Global::TRIES,a5],d0
    addq.l #1,[Global::TRIES,a5]
    moveq #MOST_TRIES,d1
    cmp.l d0,d1
    bcc CheckStatus
    moveq #ERROR_IO,d0
    bra Return

    CheckStatus:
    moveq #0,d0
    move.b [TransferBlock::STATUS,a4],d0
    tst.l d0
    bne LookAtReport
    pea [FinishTransfer,pc]
    move.l [Global::REQUEST_BUFFER,a5],-[a7]
    move.l [Global::REQUEST_BLOCK,a5],-[a7]
    move.l [Global::REQUEST_BLOCKS,a5],-[a7]
    move.l [Global::REQUEST_WRITES,a5],-[a7]
    jsr [StartTransfer,pc]
    moveq #GOES_ON,d0
    lea [20,a7],a7
    bra Return

    LookAtReport:
    ; The disk has something to report: tries again unless there is no valid report or <RepairBlock> gives
    ; an error.
    moveq #0,d0
    move.w [TransferBlock::RESULT_FLAGS,a4],d0
    moveq #REPORT_VALID,d1
    and.w d0,d1
    beq GiveUp
    jsr [RepairBlock,pc]
    move.w d0,d7
    bne GiveUp
    pea [FinishTransfer,pc]
    move.l [Global::REQUEST_BUFFER,a5],-[a7]
    move.l [Global::REQUEST_BLOCK,a5],-[a7]
    move.l [Global::REQUEST_BLOCKS,a5],-[a7]
    move.l [Global::REQUEST_WRITES,a5],-[a7]
    jsr [StartTransfer,pc]
    moveq #GOES_ON,d0
    lea [20,a7],a7
    bra Return

    GiveUp:
    moveq #ERROR_IO,d0

    Return:
    movem.l [ContinueFrame::SAVED,a6],d7/a3-a4
    unlk a6
    rts
.endproc

;; The stack of <TransferBlocks>, from A6.
.enum TransferFrame
    ;; Where the registers are kept.
    SAVED = -16
    ;; Other than 0 to write.
    WRITES = 8
    ;; How many blocks.
    BLOCKS = 12
    ;; The first block.
    BLOCK = 16
    ;; Where the bytes are or go.
    BUFFER = 20
    ;; The routine to call, or 0. <TransferOldWay> doesn't get it.
    ROUTINE = 24
.endenum

;; Reads or writes blocks, by the SCSI Manager that there is.
;; In: 4(a7) = other than 0 to write, 8(a7) = how many blocks, 12(a7) = the first one, 16(a7) = where the bytes are or
;;   go, 20(a7) = a routine to call for the SCSI Manager 4.3, or 0
;; Out: d0 = the result, as from <StartTransfer> or <TransferOldWay>, a word, d1-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc TransferBlocks
    link a6,#0
    movem.l d5-d7/a4,-[a7]
    movea.l [TransferFrame::BUFFER,a6],a4
    move.l [TransferFrame::BLOCK,a6],d5
    move.l [TransferFrame::BLOCKS,a6],d6
    move.l [TransferFrame::WRITES,a6],d7
    tst.b [Global::USES_NEW_MANAGER,a5]
    beq OldWay
    move.l [TransferFrame::ROUTINE,a6],-[a7]
    move.l a4,-[a7]
    move.l d5,-[a7]
    move.l d6,-[a7]
    move.l d7,-[a7]
    jsr [StartTransfer,pc]
    lea [20,a7],a7
    bra Return

    OldWay:
    move.l a4,-[a7]
    move.l d5,-[a7]
    move.l d6,-[a7]
    move.l d7,-[a7]
    jsr [TransferOldWay,pc]
    lea [16,a7],a7

    Return:
    movem.l [TransferFrame::SAVED,a6],d5-d7/a4
    unlk a6
    rts
.endproc

;; The stack of <TransferOldWay>, from A6.
.enum OldWayFrame
    ;; Where the registers are kept.
    SAVED = -34
    ;; The command.
    COMMAND = -10
    ;; Other than 0 to write.
    WRITES = 8
    ;; How many blocks.
    BLOCKS = 12
    ;; The first block.
    BLOCK = 16
    ;; Where the bytes are or go.
    BUFFER = 20
.endenum

;; Reads or writes blocks by the original SCSI Manager, and waits for it.
;;
;; If <Global::MODE_IN_USE> is 0, each block has a command to itself. Else a command is for as many blocks as the low 15
;; bits of the number say, and the SCSI Manager loops over them (<MakeInstructions>). By a mistake a request for more
;; than <MOST_OLD_BLOCKS> then fails: once those bits are 0, the command is for no block, and the SCSI Manager gives an
;; error. A read of 10 to 15 blocks then gets two commands. <Global::BLIND> tells if the transfer waits at every byte.
;; In: 4(a7) = other than 0 to write, 8(a7) = how many blocks, 12(a7) = the first one, 16(a7) = where the bytes are or
;;   go
;; Out: d0 = 0, <DISK_REPORTED>, <REPORT_FAILED>, or an error or another status from <RunCommand>, a word, d1-d2,
;;   a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc TransferOldWay
    link a6,#OldWayFrame::COMMAND
    movem.l d4-d7/a3-a4,-[a7]
    lea [Global::INSTRUCTIONS,a5],a3
    move.l [OldWayFrame::BLOCK,a6],d5
    move.l [OldWayFrame::BLOCKS,a6],d6
    lea [OldWayFrame::COMMAND,a6],a4

    ; Makes the instructions again after the map has been read, and when <Global::MAY_BE_BLIND> has changed.
    tst.b [Global::REMAKES_INSTRUCTIONS,a5]
    beq ClearCommand
    clr.b [Global::REMAKES_INSTRUCTIONS,a5]
    moveq #0,d0
    move.b [Global::MAY_BE_BLIND,a5],d0
    move.l d0,-[a7]
    jsr [MakeInstructions,pc]
    addq.w #4,a7

    ClearCommand:
    moveq #LONG_COMMAND_BYTES,d0
    move.l d0,-[a7]
    tst.l [OldWayFrame::WRITES,a6]
    beq IsRead
    moveq #COMMAND_WRITE,d1
    bra ClearIt

    IsRead:
    moveq #COMMAND_READ,d1

    ClearIt:
    move.l d1,-[a7]
    move.l a4,-[a7]
    jsr [MakeCommand,pc]
    move.l [OldWayFrame::BUFFER,a6],[ScsiInstruction::ADDRESS,a3]
    lea [12,a7],a7
    bra.w CheckLeft

    NextCommand:
    ; The block, a byte at a time.
    clr.b [LongCommand::UNIT,a4]
    move.l d5,d0
    clr.w d0
    swap d0
    lsr.w #8,d0
    move.b d0,[LongCommand::BLOCK,a4]
    move.l d5,d0
    clr.w d0
    swap d0
    move.b d0,[LongCommand::BLOCK + 1,a4]
    move.l d5,d0
    lsr.l #8,d0
    move.b d0,[LongCommand::BLOCK + 2,a4]
    move.b d5,[LongCommand::BLOCK + 3,a4]
    clr.b [LongCommand::UNUSED,a4]
    clr.b [LongCommand::CONTROL,a4]

    ; How many blocks in this command: D7.
    moveq #0,d0
    move.b [Global::MODE_IN_USE,a5],d0
    tst.l d0
    bne HasLoop
    moveq #1,d7
    bra SetBlocks

    HasLoop:
    tst.w [Global::LOOP_INSTRUCTION,a5]
    beq WithoutLoop
    move.l #MOST_OLD_BLOCKS,d7
    and.l d6,d7
    move.w [Global::LOOP_INSTRUCTION,a5],d0
    ext.l d0
    add.l d0,d0 ; times <INSTRUCTION_BYTES>
    move.l d0,d1
    lsl.l #2,d0
    add.l d1,d0
    move.l d7,[ScsiInstruction::COUNT,a3,d0.w]
    bra CheckSplit

    WithoutLoop:
    move.l d6,d7
    moveq #BLOCK_SHIFT,d0
    move.l d6,d1
    lsl.l d0,d1
    move.l d1,[ScsiInstruction::COUNT,a3]

    CheckSplit:
    tst.l [OldWayFrame::WRITES,a6]
    bne SetBlocks
    moveq #SPLIT_BLOCKS,d0
    cmp.l d7,d0
    bcc SetBlocks
    moveq #MOST_SPLIT_BLOCKS,d0
    cmp.l d7,d0
    bls SetBlocks
    moveq #SPLIT_BLOCKS,d7
    move.w [Global::LOOP_INSTRUCTION,a5],d0
    ext.l d0
    add.l d0,d0 ; times <INSTRUCTION_BYTES>
    move.l d0,d1
    lsl.l #2,d0
    add.l d1,d0
    move.l d7,[ScsiInstruction::COUNT,a3,d0.w]

    SetBlocks:
    move.l d7,d0
    lsr.l #8,d0
    move.b d0,[LongCommand::BLOCKS,a4]
    move.b d7,[LongCommand::BLOCKS + 1,a4]
    pea [TRANSFER_TICKS].w
    moveq #0,d0
    move.b [Global::BLIND,a5],d0
    move.l d0,-[a7]
    move.l [OldWayFrame::WRITES,a6],-[a7]
    move.l a3,-[a7]
    moveq #LONG_COMMAND_BYTES,d0
    move.l d0,-[a7]
    move.l a4,-[a7]
    jsr [RunCommand,pc]
    move.w d0,d4
    lea [24,a7],a7
    beq GoOn
    cmpi.w #CHECK_STATUS,d4
    beq GetReport
    ext.l d4
    move.l d4,d0
    bra Return

    GetReport:
    moveq #Report::SIZE,d0
    move.l d0,-[a7]
    pea [Global::REPORT,a5]
    jsr [ReadReport,pc]
    tst.l d0
    addq.w #8,a7
    beq HasReport
    moveq #REPORT_FAILED,d0
    bra Return

    HasReport:
    moveq #DISK_REPORTED,d0
    bra Return

    GoOn:
    sub.l d7,d6
    add.l d7,d5

    CheckLeft:
    tst.l d6
    bhi.w NextCommand
    moveq #0,d0

    Return:
    movem.l [OldWayFrame::SAVED,a6],d4-d7/a3-a4
    unlk a6
    rts
.endproc
