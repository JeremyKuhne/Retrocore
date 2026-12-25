; retrocore: style=strict
;; Macintosh SCSI disk driver: blocks that go bad ($1BF4-$1F77)
;;
;; When the disk reports that a block's bytes are bad, or that it had to put them right, the driver reads the block a
;; few times more. If it can get the bytes, it writes them again, and if that doesn't help it has the disk give the
;; block another place. A block that can't be read stays as it is, so that a program may still get it one day.

;; The stack of <ReadSeveralTimes>, from A6.
.enum SeveralTimesFrame
    ;; Where the registers are kept.
    SAVED = -26
    ;; How many times the disk reported an error: a word.
    BAD_TIMES = -2
    ;; The block.
    BLOCK = 8
    ;; How many times to read it.
    TIMES = 12
.endenum

;; Reads a block several times, and keeps its bytes in <Global::GOOD_BLOCK> from a time when the disk could read
;; them.
;; In: 4(a7) = the block, 8(a7) = how many times
;; Out: d0 = <BlockState>, d1-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc ReadSeveralTimes
    link a6,#SeveralTimesFrame::BAD_TIMES
    movem.l d4-d7/a3-a4,-[a7]
    lea [Global::GOOD_BLOCK,a5],a3
    lea [Global::TRIED_BLOCK,a5],a4
    clr.w d5
    clr.w [SeveralTimesFrame::BAD_TIMES,a6]
    moveq #0,d6
    bra.w CompareTimes

    ReadAgain:
    moveq #0,d0
    move.l d0,-[a7]
    move.l a4,-[a7]
    move.l [SeveralTimesFrame::BLOCK,a6],-[a7]
    moveq #1,d1
    move.l d1,-[a7]
    move.l d0,-[a7]
    jsr [TransferBlocks,pc]
    move.w d0,d7
    moveq #0,d0
    move.b [Global::REPORT + Report::KEY,a5],d0
    moveq #REPORT_KEY_BITS,d1
    and.b d0,d1
    moveq #0,d4
    move.b d1,d4
    cmpi.w #DISK_REPORTED,d7
    lea [20,a7],a7
    bne CheckGood
    moveq #0,d0
    move.b [Global::REPORT + Report::KIND,a5],d0
    move.w #REPORT_HAS_BLOCK,d1
    and.b d0,d1
    beq CheckGood
    move.l d4,d0
    subq.l #ReportKey::RECOVERED,d0
    beq KeepBytes
    subq.l #ReportKey::BAD_BYTES - ReportKey::RECOVERED,d0
    beq CountBad
    subq.l #ReportKey::HARDWARE - ReportKey::BAD_BYTES,d0
    beq CountBad
    subq.l #ReportKey::ATTENTION - ReportKey::HARDWARE,d0
    beq NextTime
    bra GiveUp

    KeepBytes:
    ; The disk put the bytes right.
    pea [BLOCK_BYTES].w
    move.l a4,-[a7]
    move.l a3,-[a7]
    jsr [CopyBytes,pc]
    move.w d5,d0
    addq.w #1,d5
    lea [12,a7],a7

    CountBad:
    move.w [SeveralTimesFrame::BAD_TIMES,a6],d0
    addq.w #1,[SeveralTimesFrame::BAD_TIMES,a6]
    bra NextTime

    GiveUp:
    moveq #BlockState::BAD,d0
    bra Return

    CheckGood:
    tst.w d7
    bne OtherError
    pea [BLOCK_BYTES].w
    move.l a4,-[a7]
    move.l a3,-[a7]
    jsr [CopyBytes,pc]
    move.w d5,d0
    addq.w #1,d5
    lea [12,a7],a7
    bra NextTime

    OtherError:
    moveq #BlockState::BAD,d0
    bra Return

    NextTime:
    move.l d6,d0
    addq.l #1,d6

    CompareTimes:
    cmp.l [SeveralTimesFrame::TIMES,a6],d6
    blt.w ReadAgain
    tst.w d5
    beq NeverRead
    moveq #0,d0
    tst.w [SeveralTimesFrame::BAD_TIMES,a6]
    sne d0 ; <BlockState::GOOD> or <BlockState::POOR>
    neg.b d0
    bra Return

    NeverRead:
    moveq #BlockState::BAD,d0

    Return:
    movem.l [SeveralTimesFrame::SAVED,a6],d4-d7/a3-a4
    unlk a6
    rts
.endproc

;; The stack of <RepairBlock>, from A6.
.enum RepairFrame
    ;; Where the registers are kept.
    SAVED = -24
    ;; The bad block.
    BLOCK = -4
.endenum

;; Does something about what the disk has just reported, <Global::REPORT>, for the transfer in <Global::REQUEST_BLOCK>.
;; In: a5 = the globals
;; Out: d0 = 0 to try the transfer again, also when nothing could be done, or <ERROR_IO> when the block couldn't be
;;   given another place and written there, d1-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc RepairBlock
    link a6,#RepairFrame::BLOCK
    movem.l d3/d6-d7/a3-a4,-[a7]
    lea [Global::REPORT,a5],a3
    lea [Global::GOOD_BLOCK,a5],a4
    moveq #0,d0
    move.b [a3],d0
    move.w #REPORT_HAS_BLOCK,d1
    and.b d0,d1
    beq.w NoBlock
    moveq #0,d0
    move.b [Report::KEY,a3],d0
    moveq #REPORT_KEY_BITS,d1
    and.b d0,d1
    moveq #0,d6
    move.b d1,d6
    move.l d6,d0
    subq.l #ReportKey::RECOVERED,d0
    beq TakeBlock
    subq.l #ReportKey::BAD_BYTES - ReportKey::RECOVERED,d0
    beq TakeBlock
    subq.l #ReportKey::HARDWARE - ReportKey::BAD_BYTES,d0
    beq TakeBlock
    subq.l #ReportKey::ATTENTION - ReportKey::HARDWARE,d0
    beq.w NothingToDo
    bra.w NothingToDo

    TakeBlock:
    ; The block's number is at an odd address. By a mistake, the block after the request's last one also passes.
    moveq #4,d0
    move.l d0,-[a7]
    pea [Report::BLOCK,a3]
    pea [RepairFrame::BLOCK,a6]
    jsr [CopyBytes,pc]
    move.l [RepairFrame::BLOCK,a6],d0
    cmp.l [Global::REQUEST_BLOCK,a5],d0
    lea [12,a7],a7
    bcs NotOurs
    move.l [Global::REQUEST_BLOCKS,a5],d0
    add.l [Global::REQUEST_BLOCK,a5],d0
    cmp.l [RepairFrame::BLOCK,a6],d0
    bcc ReadIt

    NotOurs:
    moveq #0,d0
    bra.w Return

    ReadIt:
    moveq #BLOCK_TRIES,d0
    move.l d0,-[a7]
    move.l [RepairFrame::BLOCK,a6],-[a7]
    jsr [ReadSeveralTimes,pc]
    move.w d0,d6
    cmpi.w #BlockState::BAD,d6
    addq.w #8,a7
    bne WriteIt
    moveq #0,d0
    bra.w Return

    WriteIt:
    ; Writes the bytes back where they were, and reads them again.
    moveq #0,d0
    move.l d0,-[a7]
    move.l a4,-[a7]
    move.l [RepairFrame::BLOCK,a6],-[a7]
    moveq #1,d1
    move.l d1,-[a7]
    move.l d1,-[a7]
    jsr [TransferBlocks,pc]
    tst.l d0
    lea [20,a7],a7
    bne MoveIt
    moveq #1,d0
    move.l d0,-[a7]
    move.l [RepairFrame::BLOCK,a6],-[a7]
    jsr [ReadSeveralTimes,pc]
    tst.l d0
    addq.w #8,a7
    bne MoveIt
    moveq #0,d0
    bra Return

    MoveIt:
    ; Gives the block another place, twice if it has to be, and writes the bytes there, up to three times.
    moveq #0,d6

    NextPlace:
    move.l [RepairFrame::BLOCK,a6],-[a7]
    jsr [MoveBlock,pc]
    tst.l d0
    addq.w #4,a7
    bne NextTry
    moveq #0,d7

    WriteThere:
    moveq #0,d0
    move.l d0,-[a7]
    move.l a4,-[a7]
    move.l [RepairFrame::BLOCK,a6],-[a7]
    moveq #1,d1
    move.l d1,-[a7]
    move.l d1,-[a7]
    jsr [TransferBlocks,pc]
    tst.l d0
    lea [20,a7],a7
    bne NextWrite
    moveq #1,d0
    move.l d0,-[a7]
    move.l [RepairFrame::BLOCK,a6],-[a7]
    jsr [ReadSeveralTimes,pc]
    tst.l d0
    addq.w #8,a7
    bne NextWrite
    moveq #0,d0
    bra Return

    NextWrite:
    move.l d7,d0
    addq.l #1,d7
    moveq #PLACE_WRITES,d0
    cmp.l d7,d0
    bgt WriteThere

    NextTry:
    move.l d6,d0
    addq.l #1,d6
    moveq #PLACES_TRIED,d0
    cmp.l d6,d0
    bgt NextPlace
    moveq #ERROR_IO,d0
    bra Return

    NothingToDo:
    moveq #0,d0
    bra Return

    NoBlock:
    moveq #0,d0

    Return:
    movem.l [RepairFrame::SAVED,a6],d3/d6-d7/a3-a4
    unlk a6
    rts
.endproc

;; The stack of <MoveBlock>, from A6.
.enum MoveBlockFrame
    ;; Where the registers are kept.
    SAVED = -24
    ;; The list with the block.
    LIST = -8
    ;; The block.
    BLOCK = 8
.endenum

;; Has the disk give a block another place, by the SCSI Manager that there is.
;; In: 4(a7) = the block
;; Out: d0 = 0, <DISK_REPORTED> or <COMMAND_FAILED>, or the result from <MoveBlockOldWay>, d1-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc MoveBlock
    link a6,#MoveBlockFrame::LIST
    movem.l d6-d7/a3-a4,-[a7]
    move.l [MoveBlockFrame::BLOCK,a6],d7
    lea [MoveBlockFrame::LIST,a6],a3
    tst.b [Global::USES_NEW_MANAGER,a5]
    bne NewWay
    move.l d7,-[a7]
    jsr [MoveBlockOldWay,pc]
    addq.w #4,a7
    bra.w Return

    NewWay:
    movea.l [Global::BLOCK,a5],a0
    lea [TransferBlock::COMMAND,a0],a4
    move.b #COMMAND_REASSIGN,[a4]
    clr.w [4,a4]
    clr.w [2,a4]
    clr.b [1,a4]
    clr.b [ReassignList::BYTES,a3]
    clr.w [a3]
    move.b #4,[ReassignList::BYTES + 1,a3]
    move.l d7,[ReassignList::BLOCK,a3]
    movea.l [Global::BLOCK,a5],a0
    move.l #DIRECTION_OUT,[ActionBlock::FLAGS,a0]
    movea.l [Global::BLOCK,a5],a0
    ori.l #GO_ON_AFTER_ERROR,[ActionBlock::FLAGS,a0]
    movea.l [Global::BLOCK,a5],a0
    move.b #SHORT_COMMAND_BYTES,[TransferBlock::COMMAND_BYTES,a0]
    movea.l [Global::BLOCK,a5],a0
    move.l a3,[TransferBlock::BUFFER,a0]
    movea.l [Global::BLOCK,a5],a0
    moveq #ReassignList::SIZE,d0
    move.l d0,[TransferBlock::BYTES,a0]
    movea.l [Global::BLOCK,a5],a0
    move.b #1,[TransferBlock::KIND,a0]
    movea.l [Global::BLOCK,a5],a0
    moveq #0,d1
    move.l d1,[ActionBlock::COMPLETION,a0]
    movea.l [Global::BLOCK,a5],a0
    moveq #SCSI_ACTION,d0
    Trap SCSIAction
    movea.l [Global::BLOCK,a5],a0

    ; The <TransferBlock> gets its usual contents again before the result is looked at.
    move.b [TransferBlock::STATUS,a0],d7
    move.w [ActionBlock::RESULT,a0],d6
    moveq #0,d0
    move.w [ActionBlock::LENGTH,a0],d0
    move.l d0,-[a7]
    jsr [ClearTransferBlock,pc]
    moveq #0,d0
    move.b d7,d0
    cmpi.w #CHECK_STATUS,d0
    addq.w #4,a7
    bne CheckError
    moveq #DISK_REPORTED,d0
    bra Return

    CheckError:
    tst.w d6
    beq IsDone
    moveq #COMMAND_FAILED,d0
    bra Return

    IsDone:
    moveq #0,d0

    Return:
    movem.l [MoveBlockFrame::SAVED,a6],d6-d7/a3-a4
    unlk a6
    rts
.endproc

;; The stack of <MoveBlockOldWay>, from A6.
.enum MoveOldWayFrame
    ;; Where the registers are kept.
    SAVED = -42
    ;; The two instructions.
    INSTRUCTIONS = -34
    ;; The command.
    COMMAND = -14
    ;; The list with the block.
    LIST = -8
    ;; The block.
    BLOCK = 8
.endenum

;; Has the disk give a block another place, by the original SCSI Manager.
;; In: 4(a7) = the block
;; Out: d0 = the result, as from <RunCommand>, d1-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc MoveBlockOldWay
    link a6,#MoveOldWayFrame::INSTRUCTIONS
    movem.l a3-a4,-[a7]
    lea [MoveOldWayFrame::LIST,a6],a3
    lea [MoveOldWayFrame::INSTRUCTIONS,a6],a4
    moveq #SHORT_COMMAND_BYTES,d0
    move.l d0,-[a7]
    moveq #COMMAND_REASSIGN,d1
    move.l d1,-[a7]
    pea [MoveOldWayFrame::COMMAND,a6]
    jsr [MakeCommand,pc]
    moveq #ReassignList::SIZE,d0
    move.l d0,-[a7]
    moveq #0,d1
    move.l d1,-[a7]
    move.l a3,-[a7]
    jsr [MakeCommand,pc]
    move.b #4,[ReassignList::BYTES + 1,a3]
    move.w #ScsiOperation::TRANSFER_SAME,[a4]
    move.l a3,[ScsiInstruction::ADDRESS,a4]
    moveq #ReassignList::SIZE,d0
    move.l d0,[ScsiInstruction::COUNT,a4]
    move.w #ScsiOperation::STOP,[INSTRUCTION_BYTES,a4]
    move.l [MoveOldWayFrame::BLOCK,a6],[ReassignList::BLOCK,a3]
    pea [MOVE_TICKS].w
    moveq #0,d0
    move.l d0,-[a7]
    moveq #1,d1
    move.l d1,-[a7]
    move.l a4,-[a7]
    moveq #SHORT_COMMAND_BYTES,d0
    move.l d0,-[a7]
    pea [MoveOldWayFrame::COMMAND,a6]
    jsr [RunCommand,pc]
    movem.l [MoveOldWayFrame::SAVED,a6],a3-a4
    unlk a6
    rts
.endproc

;; The stack of <ClearBytes>, from A6.
.enum ClearBytesFrame
    ;; Where the registers are kept.
    SAVED = -12
    ;; The first byte.
    FIRST = 8
    ;; How many: a word.
    COUNT = 14
.endenum

;; Clears bytes.
;; In: 4(a7) = the first one, 8(a7) = how many, a word in a long
;; Out: d0 = changed
;; Keeps: d1-d7, a0-a7
.proc ClearBytes
    link a6,#0
    movem.l d3/d7/a4,-[a7]
    movea.l [ClearBytesFrame::FIRST,a6],a4
    move.w [ClearBytesFrame::COUNT,a6],d7
    moveq #0,d3
    bra CheckCount

    NextByte:
    clr.b [a4]+
    move.w d7,d0
    subq.w #1,d7

    CheckCount:
    cmp.w d7,d3
    blt NextByte
    movem.l [ClearBytesFrame::SAVED,a6],d3/d7/a4
    unlk a6
    rts
.endproc

;; Tells the File System Manager something.
;; In: 4(a7) = what, a word such as <MESSAGE_DRIVES_CHANGED>
;; Out: a7 = without the parameter, (a7) = the result, a word that the caller has made room for, d0-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a6
.proc TellFileSystems
    movea.w [4,a7],a0
    moveq #FILE_SYSTEM_MESSAGE,d0
    Trap FileSystemManager
    movea.l [a7]+,a0
    addq.l #2,a7
    move.w d0,[a7]
    jmp [a0]
.endproc
