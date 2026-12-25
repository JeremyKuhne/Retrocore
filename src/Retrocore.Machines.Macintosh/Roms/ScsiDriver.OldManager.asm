; retrocore: style=strict
;; Macintosh SCSI disk driver: the original SCSI Manager ($1936-$1BF3)

;; The stack of <MakeInstructions>, from A6.
.enum InstructionsFrame
    ;; Where the registers are kept.
    SAVED = -8
    ;; How to transfer.
    HOW = 8
.endenum

;; Makes the instructions for <TransferOldWay>: a loop over blocks that are transferred whole or in two parts, or only
;; one block. It also decides if the SCSI Manager is to wait at every byte (<Global::BLIND>). What changes with a
;; transfer isn't in them yet: the address, and the count of the loop, whose place <Global::LOOP_INSTRUCTION> has.
;; In: 4(a7) = 0 for one block at a time and a wait at every byte, or else to go by <Global::TRANSFER_MODE>, with 1 for
;;   a blind transfer if <Global::BLIND_COMPUTERS> has this computer
;; Out: d0-d2, a0 = changed
;; Keeps: d3-d7, a1-a7
.proc MakeInstructions
    link a6,#0
    movem.l d7/a4,-[a7]
    move.l [InstructionsFrame::HOW,a6],d7
    lea [Global::INSTRUCTIONS,a5],a4
    moveq #1,d0
    cmp.l d7,d0
    bne NotBlind
    moveq #0,d0
    move.b [Global::BLIND_COMPUTERS,a5],d0

    ; The bit for this computer.
    move.b [Global::COMPUTER,a5],d1
    moveq #1,d2
    lsl.l d1,d2
    and.l d0,d2
    beq NotBlind
    move.b #1,[Global::BLIND,a5]
    bra ChooseMode

    NotBlind:
    clr.b [Global::BLIND,a5]

    ChooseMode:
    ; The first instruction always transfers.
    move.w #ScsiOperation::TRANSFER,[a4]
    tst.l d7
    beq BlockByBlock
    moveq #0,d0
    move.b [Global::TRANSFER_MODE,a5],d0
    tst.l d0
    bne UseMode

    BlockByBlock:
    clr.b [Global::MODE_IN_USE,a5]
    move.l #BLOCK_BYTES,[ScsiInstruction::COUNT,a4]
    move.w #ScsiOperation::STOP,[INSTRUCTION_BYTES,a4]
    bra.w Return

    UseMode:
    move.b [Global::TRANSFER_MODE,a5],[Global::MODE_IN_USE,a5]
    move.b [Global::MODE_IN_USE,a5],d0
    subq.b #TransferMode::WHOLE_BLOCKS,d0
    beq MakeWholeBlocks
    subq.b #TransferMode::SPLIT_BLOCKS - TransferMode::WHOLE_BLOCKS,d0
    beq MakeSplitBlocks
    bra.w Return

    MakeWholeBlocks:
    ; A block, and back to it: <TransferMode::WHOLE_BLOCKS>.
    move.l #BLOCK_BYTES,[ScsiInstruction::COUNT,a4]
    move.w #ScsiOperation::LOOP,[INSTRUCTION_BYTES,a4]
    moveq #-INSTRUCTION_BYTES,d0
    move.l d0,[INSTRUCTION_BYTES + ScsiInstruction::ADDRESS,a4]
    move.w #ScsiOperation::STOP,[2 * INSTRUCTION_BYTES,a4]
    move.w #1,[Global::LOOP_INSTRUCTION,a5]
    bra Return

    MakeSplitBlocks:
    ; A block in two parts: <TransferMode::SPLIT_BLOCKS>. The address goes on from the first part's instruction to the
    ; second's, and from there back for the next block.
    moveq #0,d0
    move.w [Global::FIRST_BYTES,a5],d0
    move.l d0,[ScsiInstruction::COUNT,a4]
    move.w #ScsiOperation::MOVE,[INSTRUCTION_BYTES,a4]
    movea.l a4,a0
    addq.l #ScsiInstruction::ADDRESS,a0
    move.l a0,[INSTRUCTION_BYTES + ScsiInstruction::ADDRESS,a4]
    lea [2 * INSTRUCTION_BYTES + ScsiInstruction::ADDRESS,a4],a0
    move.l a0,[INSTRUCTION_BYTES + ScsiInstruction::COUNT,a4]
    move.w #ScsiOperation::TRANSFER,[2 * INSTRUCTION_BYTES,a4]
    moveq #0,d0
    move.w [Global::FIRST_BYTES,a5],d0
    move.l #BLOCK_BYTES,d1
    sub.l d0,d1
    move.l d1,[2 * INSTRUCTION_BYTES + ScsiInstruction::COUNT,a4]
    move.w #ScsiOperation::MOVE,[3 * INSTRUCTION_BYTES,a4]
    lea [2 * INSTRUCTION_BYTES + ScsiInstruction::ADDRESS,a4],a0
    move.l a0,[3 * INSTRUCTION_BYTES + ScsiInstruction::ADDRESS,a4]
    movea.l a4,a0
    addq.l #ScsiInstruction::ADDRESS,a0
    move.l a0,[3 * INSTRUCTION_BYTES + ScsiInstruction::COUNT,a4]
    move.w #ScsiOperation::LOOP,[4 * INSTRUCTION_BYTES,a4]
    moveq #-4 * INSTRUCTION_BYTES,d0
    move.l d0,[4 * INSTRUCTION_BYTES + ScsiInstruction::ADDRESS,a4]
    move.w #ScsiOperation::STOP,[5 * INSTRUCTION_BYTES,a4]
    move.w #4,[Global::LOOP_INSTRUCTION,a5]

    Return:
    movem.l [InstructionsFrame::SAVED,a6],d7/a4
    unlk a6
    rts
.endproc

;; The stack of <RunCommand>, from A6.
.enum CommandFrame
    ;; Where the registers are kept.
    SAVED = -20
    ;; The command's status: a word.
    STATUS = -4
    ;; The disk's message at the end: a word.
    MESSAGE = -2
    ;; The command.
    COMMAND = 8
    ;; How many bytes it has: a word.
    LENGTH = 14
    ;; The instructions for the data, or 0.
    INSTRUCTIONS = 16
    ;; Other than 0 to write: a word.
    WRITES = 22
    ;; Other than 0 to transfer blindly: a word.
    BLIND = 26
    ;; How many ticks the end may take.
    TICKS = 28
.endenum

;; Sends the disk a command by the original SCSI Manager, transfers its data and waits for its end. It waits for the bus
;; for as long as that takes.
;; In: 4(a7) = the command, 8(a7) = how many bytes it has, a word in a long, 12(a7) = the instructions for the data, or
;;   0, 16(a7) = other than 0 to write, 20(a7) = other than 0 to transfer blindly, both words in longs, 24(a7) = how
;;   many ticks the end may take
;; Out: d0 = the command's status, such as <CHECK_STATUS>, or an error: <SELECTION_FAILED>, <COMMAND_FAILED>,
;;   <END_FAILED>, or what the SCSI Manager gave for the data, d1-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc RunCommand
    link a6,#CommandFrame::STATUS
    movem.l d5-d7/a4,-[a7]
    move.w [CommandFrame::WRITES,a6],d5
    movea.l [CommandFrame::INSTRUCTIONS,a6],a4
    clr.w d6

    TakeBus:
    ; Tries <COMMAND_TRIES> times, and then waits until nobody has the bus.
    clr.w d7

    TryToTake:
    subq.l #2,a7
    move.w #ScsiCall::TAKE,-[a7]
    Trap SCSIDispatch
    tst.w [a7]+
    beq Select
    move.w d7,d0
    addq.w #1,d7
    cmpi.w #COMMAND_TRIES - 1,d7
    ble TryToTake

    WaitForBus:
    subq.l #2,a7
    move.w #ScsiCall::STATUS,-[a7]
    Trap SCSIDispatch
    moveq #BUS_BUSY,d0
    and.w [a7]+,d0
    bne WaitForBus
    bra TakeBus

    Select:
    subq.l #2,a7
    move.w [Global::NUMBER + 2,a5],-[a7]
    move.w #ScsiCall::SELECT,-[a7]
    Trap SCSIDispatch
    tst.w [a7]+
    beq SendCommand
    moveq #SELECTION_FAILED,d0
    bra.w Return

    SendCommand:
    clr.w d7

    TryToSend:
    subq.l #2,a7
    move.l [CommandFrame::COMMAND,a6],-[a7]
    move.w [CommandFrame::LENGTH,a6],-[a7]
    move.w #ScsiCall::COMMAND,-[a7]
    Trap SCSIDispatch
    tst.w [a7]+
    beq Transfer
    move.w d7,d0
    addq.w #1,d7
    cmpi.w #COMMAND_TRIES - 1,d7
    ble TryToSend
    moveq #COMMAND_FAILED,d6
    bra End

    Transfer:
    move.l a4,d0
    beq End
    tst.w [CommandFrame::BLIND,a6]
    beq CheckBytes
    tst.w d5
    beq ReadBlind
    subq.l #2,a7
    move.l a4,-[a7]
    move.w #ScsiCall::WRITE_BLIND,-[a7]
    Trap SCSIDispatch
    move.w [a7]+,d0
    bra BlindDone

    ReadBlind:
    subq.l #2,a7
    move.l a4,-[a7]
    move.w #ScsiCall::READ_BLIND,-[a7]
    Trap SCSIDispatch
    move.w [a7]+,d0

    BlindDone:
    move.w d0,d6
    bra End

    CheckBytes:
    tst.w d5
    beq Read
    subq.l #2,a7
    move.l a4,-[a7]
    move.w #ScsiCall::WRITE,-[a7]
    Trap SCSIDispatch
    move.w [a7]+,d0
    bra KeepResult

    Read:
    subq.l #2,a7
    move.l a4,-[a7]
    move.w #ScsiCall::READ,-[a7]
    Trap SCSIDispatch
    move.w [a7]+,d0

    KeepResult:
    move.w d0,d6

    End:
    ; The command's end, also after one that went wrong.
    subq.l #2,a7
    pea [CommandFrame::STATUS,a6]
    pea [CommandFrame::MESSAGE,a6]
    move.l [CommandFrame::TICKS,a6],-[a7]
    move.w #ScsiCall::COMPLETE,-[a7]
    Trap SCSIDispatch
    tst.w [a7]+
    beq CheckResult
    moveq #END_FAILED,d0
    bra Return

    CheckResult:
    ; If the disk has something to report, that says more than the error.
    tst.w d6
    beq GiveStatus
    moveq #CHECK_STATUS,d0
    cmp.w [CommandFrame::STATUS,a6],d0
    beq GiveStatus
    ext.l d6
    move.l d6,d0
    bra Return

    GiveStatus:
    move.w [CommandFrame::STATUS,a6],d0
    ext.l d0

    Return:
    movem.l [CommandFrame::SAVED,a6],d5-d7/a4
    unlk a6
    rts
.endproc

;; The stack of <ReadReport>, from A6.
.enum ReportFrame
    ;; Where the registers are kept.
    SAVED = -38
    ;; The two instructions.
    INSTRUCTIONS = -26
    ;; The command.
    COMMAND = -6
    ;; Where the report goes.
    REPORT = 8
    ;; How many bytes: a word.
    BYTES = 14
.endenum

;; Asks the disk what went wrong with its last command, by the original SCSI Manager.
;; In: 4(a7) = where the report goes, 8(a7) = how many bytes, a word in a long
;; Out: d0 = the result, as from <RunCommand>, d1-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc ReadReport
    link a6,#ReportFrame::INSTRUCTIONS
    movem.l d7/a3-a4,-[a7]
    move.w [ReportFrame::BYTES,a6],d7
    lea [ReportFrame::COMMAND,a6],a3
    lea [ReportFrame::INSTRUCTIONS,a6],a4
    moveq #SHORT_COMMAND_BYTES,d0
    move.l d0,-[a7]
    moveq #COMMAND_REPORT,d1
    move.l d1,-[a7]
    move.l a3,-[a7]
    jsr [MakeCommand,pc]
    move.b d7,[SHORT_COMMAND_COUNT,a3]
    move.w #ScsiOperation::TRANSFER_SAME,[a4]
    move.l [ReportFrame::REPORT,a6],[ScsiInstruction::ADDRESS,a4]
    moveq #0,d0
    move.w d7,d0
    move.l d0,[ScsiInstruction::COUNT,a4]
    move.w #ScsiOperation::STOP,[INSTRUCTION_BYTES,a4]
    pea [REPORT_TICKS].w
    moveq #0,d0
    move.l d0,-[a7]
    move.l d0,-[a7]
    move.l a4,-[a7]
    moveq #SHORT_COMMAND_BYTES,d1
    move.l d1,-[a7]
    move.l a3,-[a7]
    jsr [RunCommand,pc]
    movem.l [ReportFrame::SAVED,a6],d7/a3-a4
    unlk a6
    rts
.endproc

;; The stack of <CopyBytes>, from A6.
.enum CopyFrame
    ;; Where the registers are kept.
    SAVED = -12
    ;; Where they go.
    TO = 8
    ;; Where they are.
    FROM = 12
    ;; How many.
    COUNT = 16
.endenum

;; Copies bytes, from the first on.
;; In: 4(a7) = where they go, 8(a7) = where they are, 12(a7) = how many
;; Out: d0 = changed
;; Keeps: d1-d7, a0-a7
.proc CopyBytes
    link a6,#0
    movem.l d7/a3-a4,-[a7]
    movea.l [CopyFrame::FROM,a6],a3
    movea.l [CopyFrame::TO,a6],a4
    move.l [CopyFrame::COUNT,a6],d7
    bra CheckCount

    NextByte:
    move.b [a3]+,[a4]+
    move.l d7,d0
    subq.l #1,d7

    CheckCount:
    tst.l d7
    bne NextByte
    movem.l [CopyFrame::SAVED,a6],d7/a3-a4
    unlk a6
    rts
.endproc

;; The stack of <MakeCommand>, from A6.
.enum MakeCommandFrame
    ;; Where the registers are kept.
    SAVED = -16
    ;; The command.
    COMMAND = 8
    ;; Its first byte: a byte.
    OPERATION = 15
    ;; How many bytes it has: a word.
    LENGTH = 18
.endenum

;; Clears a command, and sets what it does.
;; In: 4(a7) = the command, 8(a7) = its first byte, in a long, 12(a7) = how many bytes it has, a word in a long
;; Out: d0 = changed
;; Keeps: d1-d7, a0-a7
.proc MakeCommand
    link a6,#0
    movem.l d3/d6-d7/a4,-[a7]
    move.w [MakeCommandFrame::LENGTH,a6],d6
    movea.l [MakeCommandFrame::COMMAND,a6],a4
    ext.l d6
    move.l d6,d7
    subq.l #1,d7
    moveq #0,d3
    bra CheckByte

    NextByte:
    clr.b [0,a4,d7.l]
    move.l d7,d0
    subq.l #1,d7

    CheckByte:
    cmp.l d7,d3
    ble NextByte
    move.b [MakeCommandFrame::OPERATION,a6],[a4]
    movem.l [MakeCommandFrame::SAVED,a6],d3/d6-d7/a4
    unlk a6
    rts
.endproc
