; retrocore: style=strict
;; Macintosh Plus ROM: the SCSI Manager ($41712C-$4175D1)
;;
;; The calls of the SCSIDispatch trap, <ScsiCall>. A program takes the bus, selects a device, sends it a command, reads
;; or writes as <ScsiInstruction> tells, and waits for the command's end. The chip is an NCR 5380, whose registers are
;; <ScsiRead> and <ScsiWrite>.
;;
;; *Inside Macintosh*, Volume IV (INSIDEMAC4), has the calls, and *Guide to the Macintosh Family Hardware* (GMFH) the
;; chip.

;; The SCSI chip's registers to read, as offsets from <ScsiBase>: bytes.
.enum ScsiRead
    ;; What is on the bus.
    DATA = $00
    ;; The bits that were written to <ScsiWrite::COMMAND>, but for <ARBITRATING_BIT> and <LOST_BIT>.
    COMMAND = $10
    ;; The bus's lines: <BUSY_BIT>, <REQUEST_BIT> and those of <PHASE_BITS>.
    BUS = $40
    ;; The chip's state: <DMA_REQUEST_BIT> and <PHASE_MATCHES_BIT>.
    STATE = $50
    ;; What <ScsiWrite::PHASE> has.
    PHASE = $30
    ;; Reading it takes the chip's interrupt back.
    RESET_INTERRUPT = $70
.endenum

;; The SCSI chip's registers to write, as offsets from <ScsiWriteAddress>: bytes.
.enum ScsiWrite
    ;; What goes on the bus.
    DATA = $00
    ;; The lines that the computer sets: <DATA_ON>, <SELECT_ON>, <BUSY_ON>, <ACKNOWLEDGE_ON> and <RESET_ON>.
    COMMAND = $10
    ;; How the chip works: <ARBITRATE> or <DMA_MODE>.
    MODE = $20
    ;; The phase that the bus is to be in, one of <ScsiPhase>.
    PHASE = $30
    ;; The devices whose selection gives an interrupt, a bit each.
    SELECT_ENABLE = $40
    ;; Any byte starts sending by <DMA_MODE>.
    START_SENDING = $50
    ;; Any byte starts receiving by <DMA_MODE>.
    START_RECEIVING = $70
.endenum

;; Where the SCSI chip is written: at the odd addresses.
ScsiWriteAddress = ScsiBase + 1

;; What is added to either address for the bytes that go by <ScsiWrite::MODE>'s <DMA_MODE>. The chip handles the bus's
;; lines for these by itself.
DMA_OFFSET = $0200

;; Of <ScsiWrite::COMMAND>: puts <ScsiWrite::DATA> on the bus.
DATA_ON = 1 << 0

;; Of <ScsiWrite::COMMAND>: selects a device.
SELECT_ON = 1 << 2

;; Of <ScsiWrite::COMMAND>: the bus is taken.
BUSY_ON = 1 << 3

;; Of <ScsiWrite::COMMAND>: the byte has been taken, or is there.
ACKNOWLEDGE_ON = 1 << 4

;; Of <ScsiWrite::COMMAND>: resets the bus.
RESET_ON = 1 << 7

;; Of <ScsiRead::COMMAND>: the chip has found the bus free, and tries to get it.
ARBITRATING_BIT = 6

;; Of <ScsiRead::COMMAND>: another device has got the bus.
LOST_BIT = 5

;; Of <ScsiWrite::MODE>: tries to get the bus.
ARBITRATE = 1 << 0

;; Of <ScsiWrite::MODE>: transfers bytes at <DMA_OFFSET>.
DMA_MODE = 1 << 1

;; Of <ScsiRead::BUS>: the bus is in use.
BUSY_BIT = 6

;; Of <ScsiRead::BUS>: the device asks for a byte, or has one.
REQUEST_BIT = 5

;; Of <ScsiRead::BUS>: the device sends.
INPUT_BIT = 2

;; Of <ScsiRead::BUS>, the lines that say the phase, and how far they are to the left of <ScsiPhase>.
PHASE_SHIFT = 2

;; Of <ScsiRead::BUS>, two of the lines that say the phase.
CONTROL_BITS = %1100

;; Of <ScsiRead::STATE>: a byte can go by <DMA_OFFSET>.
DMA_REQUEST_BIT = 6

;; Of <ScsiRead::STATE>: the bus is in the phase of <ScsiWrite::PHASE>.
PHASE_MATCHES_BIT = 3

;; What the bytes on the SCSI bus are.
.enum ScsiPhase
    ;; Data for the device.
    WRITE = 0
    ;; Data from the device.
    READ = 1
    ;; A command.
    COMMAND = 2
    ;; The command's status.
    STATUS = 3
    ;; A message from the device.
    MESSAGE = 7
.endenum

;; The bits of <ScsiPhase>.
PHASE_BITS = %111

;; The computer's own number on the SCSI bus, 7, as a bit.
OWN_DEVICE = 1 << 7

;; An instruction for <ScsiCall::READ> and <ScsiCall::WRITE>, as offsets.
.enum ScsiInstruction
    ;; What to do, one of <ScsiOperation>: a word.
    ;; Also: scOpcode (INSIDEMAC4)
    OPERATION = 0
    ;; The address of the bytes, or how far to go on.
    ;; Also: scParam1 (INSIDEMAC4)
    ADDRESS = 2
    ;; How many bytes or times, a number or another address.
    ;; Also: scParam2 (INSIDEMAC4)
    COUNT = 6
.endenum

;; The bytes of a <ScsiInstruction>.
INSTRUCTION_BYTES = 10

;; What <ScsiInstruction::OPERATION> can be.
.enum ScsiOperation
    ;; Transfers bytes, and moves the address on by as many.
    ;; Also: scInc (INSIDEMAC4)
    TRANSFER = 1
    ;; Transfers bytes, and leaves the address.
    ;; Also: scNoInc (INSIDEMAC4)
    TRANSFER_SAME = 2
    ;; Adds <ScsiInstruction::COUNT> to the long at the address.
    ;; Also: scAdd (INSIDEMAC4)
    ADD = 3
    ;; Copies the long at the address to the one at <ScsiInstruction::COUNT>.
    ;; Also: scMove (INSIDEMAC4)
    MOVE = 4
    ;; Takes 1 off the count and goes on at another instruction, until the count gets to 0. The ROM stops then, where
    ;; the documents say that it goes on with the next instruction.
    ;; Also: scLoop (INSIDEMAC4)
    LOOP = 5
    ;; Does nothing.
    ;; Also: scNop (INSIDEMAC4)
    NOTHING = 6
    ;; Ends.
    ;; Also: scStop (INSIDEMAC4)
    STOP = 7
    ;; Compares the device's bytes with those at the address, and moves the address on by as many.
    ;; Also: scComp (INSIDEMAC4)
    COMPARE = 8
.endenum

;; The parameters of <ScsiSelect>, from A6.
.enum ScsiSelectCall
    ;; The device's number: a word.
    DEVICE = 8
    ;; The result: a word.
    RESULT = 10
.endenum

;; The parameters of <ScsiCommand>, from A6.
.enum CommandCall
    ;; The command's length: a word.
    LENGTH = 8
    ;; Its address.
    BYTES = 10
    ;; The result: a word.
    RESULT = 14
.endenum

;; The parameters of <ScsiReadData> and the other calls that transfer, from A6.
.enum TransferCall
    ;; The address of the first <ScsiInstruction>.
    INSTRUCTIONS = 8
    ;; The result: a word.
    RESULT = 12
.endenum

;; The parameters of <ScsiComplete>, from A6.
.enum CompleteCall
    ;; How long to wait, in ticks: a long.
    WAIT = 8
    ;; Where the message goes: a word.
    MESSAGE = 12
    ;; Where the status goes: a word.
    STATUS = 16
    ;; The result: a word.
    RESULT = 20
.endenum

;; Of the word in D4: the bytes are transferred without waiting for each.
BLIND_BIT = 15

;; The first of <ScsiCall> that is blind.
FIRST_BLIND_CALL = 8

;; How often to look for a line of the bus: about a quarter of a second.
SCSI_WAIT_LOOPS = 47764

;; How often to look for the first byte of data, about half a second, and how long to wait after a reset.
LONG_WAIT_LOOPS = 95528

;; How often to look if a device answers to its selection.
SELECT_WAIT_LOOPS = 125

;; How many turns of a loop <PauseBriefly> has, less 1.
PAUSE_LOOPS = 48

;; How long the bus is reset, in turns of a loop, less 1.
RESET_LOOPS = 100

;; The result when a device doesn't answer, or the bus is lost.
;; Also: scCommErr (INSIDEMAC4)
ERROR_SCSI_SILENT = 2

;; The result for a <ScsiInstruction> that there isn't.
;; Also: scBadParmsErr (INSIDEMAC4)
ERROR_SCSI_INSTRUCTION = 4

;; The result when the bus is in another phase than it should.
;; Also: scPhaseErr (INSIDEMAC4)
ERROR_SCSI_PHASE = 5

;; The result when the bytes for <ScsiOperation::COMPARE> differ.
;; Also: scCompareErr (INSIDEMAC4)
ERROR_SCSI_COMPARE = 6

;; Calls the SCSI Manager: the SCSIDispatch trap. The number isn't checked.
;; In: 4(a7) = one of <ScsiCall>, a word, and then what the call takes
;; Out: d1 = the number, a word, d0 = 4 times that, a0 = <ScsiCalls>
.proc SCSIDispatchRoutine
    movea.l [a7]+,a0
    move.w [a7]+,d0
    move.l a0,-[a7]
    lea [ScsiCalls,pc],a0
    move.w d0,d1
    lsl.w #2,d0
    jmp [0,a0,d0.w]
.endproc

;; The branches to the calls' routines, in the order of <ScsiCall>.
ScsiCalls:
    bra.w ScsiReset
    bra.w ScsiGet
    bra.w ScsiSelect
    bra.w ScsiCommand
    bra.w ScsiComplete
    bra.w ScsiReadData
    bra.w ScsiWriteData
    bra.w ScsiInstall
    bra.w ScsiReadData
    bra.w ScsiWriteData
    bra ScsiStatus

;; Does nothing: the SCSIInstall call.
;; Keeps: d2-d7, a1-a7
.proc ScsiInstall
    rts
.endproc

;; Gets the chip's state and the bus's lines: the SCSIStat call.
;;
;; It doesn't work. The two bytes go over the saved D4, 8 bytes up the stack, and not to the result, 8 bytes above A6.
;; So the program gets what was in the room for the result, and its D4 has another high word.
;; Keeps: d2-d3, d5-d7, a2-a6
.proc ScsiStatus
    bsr.w BeginScsiCall
    move.b [ScsiRead::STATE,a3],[8,a7]
    move.b [ScsiRead::BUS,a3],[9,a7]
    bra ScsiReset::EndCall
.endproc

;; Resets the SCSI bus: the SCSIReset call. It leaves the room for the result as it is.
;; Keeps: d2-d7, a2-a6
.proc ScsiReset
    bsr.w BeginScsiCall
    bsr.w ResetBus

    ;; Ends a call without parameters.
    EndCall:
    moveq #0,d0
    bra.w EndScsiCall
.endproc

;; Takes the SCSI bus: the SCSIGet call.
;; Out: (a7) = 0, or what <TakeBus> gives, a word that the caller has made room for
;; Keeps: d2-d7, a2-a6
.proc ScsiGet
    bsr.w BeginScsiCall
    bsr.w TakeBus
    move.w d0,[8,a6]
    bra ScsiReset::EndCall
.endproc

;; Selects a device: the SCSISelect call.
;; In: 4(a7) = its number, a word
;; Out: a7 = without the parameter, (a7) = 0 or <ERROR_SCSI_SILENT>, a word that the caller has made room for
;; Keeps: d2-d7, a2-a6
.proc ScsiSelect
    bsr.w BeginScsiCall
    move.w [ScsiSelectCall::DEVICE,a6],d0
    bsr.w SelectDevice
    move.w d0,[ScsiSelectCall::RESULT,a6]
    moveq #2,d0
    bra.w EndScsiCall
.endproc

;; Sends a command to the device that is selected: the SCSICmd call.
;; In: 4(a7) = the command's length, a word, 6(a7) = its address
;; Out: a7 = without the parameters, (a7) = 0 or <ERROR_SCSI_SILENT> or <ERROR_SCSI_PHASE>, a word that the caller has
;;   made room for
;; Keeps: d2-d7, a2-a6
.proc ScsiCommand
    bsr.w BeginScsiCall
    movea.l [CommandCall::BYTES,a6],a2
    move.w [CommandCall::LENGTH,a6],d2
    bsr.w SendCommand
    move.w d0,[CommandCall::RESULT,a6]
    moveq #2 + 4,d0
    bra.w EndScsiCall
.endproc

;; Reads as instructions tell: the SCSIRead and SCSIRBlind calls.
;; In: 4(a7) = the address of the first <ScsiInstruction>, d1 = <ScsiCall::READ>, or <ScsiCall::READ_BLIND> to wait only
;;   for the first byte of each instruction
;; Out: a7 = without the parameter, (a7) = 0 or an error, a word that the caller has made room for
;; Keeps: d2-d7, a2-a6
.proc ScsiReadData
    bsr.w BeginScsiCall

    ;; Reads or writes.
    ;; In: d4 = 0 to read, or $FF in the low byte to write
    RunInstructions:
    cmpi.w #FIRST_BLIND_CALL,d1
    blt NotBlind
    bset #BLIND_BIT,d4
    NotBlind:
    movea.l [TransferCall::INSTRUCTIONS,a6],a1
    NextInstruction:
    move.w [a1],d0
    movea.l [ScsiInstruction::ADDRESS,a1],a2
    move.l [ScsiInstruction::COUNT,a1],d2
    subq.w #1,d0
    beq Transfer
    subq.w #1,d0
    beq TransferSame
    subq.w #1,d0
    beq Add
    subq.w #1,d0
    beq Move
    subq.w #1,d0
    beq Loop
    subq.w #1,d0
    beq GoOn
    subq.w #1,d0
    beq Stop
    subq.w #1,d0
    beq Compare
    moveq #ERROR_SCSI_INSTRUCTION,d0
    bra End
    Transfer:
    bsr.w TransferBytes
    bne End
    add.l d2,[ScsiInstruction::ADDRESS,a1]
    bra GoOn
    TransferSame:
    bsr.w TransferBytes
    bne End
    bra GoOn
    Add:
    add.l d2,[a2]
    bra GoOn
    Move:
    movea.l d2,a0
    move.l [a2],[a0]
    bra GoOn
    Loop:
    subq.l #1,d2
    beq Stop
    move.l d2,[ScsiInstruction::COUNT,a1]
    adda.l a2,a1
    bra NextInstruction
    Stop:
    moveq #0,d0
    bra End

    ; This stays, so that <ScsiOperation::TRANSFER> after it compares too.
    Compare:
    move.b #1,d4
    bra Transfer
    GoOn:
    adda.w #INSTRUCTION_BYTES,a1
    bra NextInstruction
    End:
    move.w d0,[TransferCall::RESULT,a6]
    moveq #4,d0
    bra.w EndScsiCall
.endproc

;; Writes as instructions tell: the SCSIWrite and SCSIWBlind calls.
;; In: 4(a7) = the address of the first <ScsiInstruction>, d1 = <ScsiCall::WRITE>, or <ScsiCall::WRITE_BLIND> to wait
;;   only for the first byte of each instruction
;; Out: a7 = without the parameter, (a7) = 0 or an error, a word that the caller has made room for
;; Keeps: d2-d7, a2-a6
.proc ScsiWriteData
    bsr.w BeginScsiCall
    st d4
    bra.w ScsiReadData::RunInstructions
.endproc

;; Waits for a command's end, and gets its status and message: the SCSIComplete call. Until the device comes to its
;; status, the bytes that it still wants to transfer are thrown away.
;; In: 4(a7) = how long to wait, in ticks, a long, 8(a7) = where the message goes, a word, 12(a7) = where the status
;;   goes, a word
;; Out: a7 = without the parameters, (a7) = 0 or an error, a word that the caller has made room for
;; Keeps: d2-d7, a2-a6
.proc ScsiComplete
    bsr BeginScsiCall
    move.l [Ticks].w,d6
    add.l [CompleteCall::WAIT,a6],d6
    TryAgain:
    moveq #0,d2
    bsr.w ReadStatus
    beq HasStatus
    cmpi.b #ERROR_SCSI_PHASE,d0
    bne CheckTime
    bsr.w SkipToPhase
    CheckTime:
    cmp.l [Ticks].w,d6
    ble End
    bra TryAgain
    HasStatus:
    movea.l [CompleteCall::STATUS,a6],a1
    move.w d2,[a1]
    bsr.w ReadMessage
    bne End
    movea.l [CompleteCall::MESSAGE,a6],a1
    move.w d2,[a1]
    End:
    move.w d0,[CompleteCall::RESULT,a6]
    moveq #4 + 4 + 4,d0
    bra EndScsiCall
.endproc

;; Begins a call: makes its frame, and saves the registers for <EndScsiCall>.
;; Out: a6 = the frame, a3 = <ScsiBase>, a4 = <ScsiWriteAddress>, d7 = 0, d4 = 0
;; Keeps: d0-d3, d5-d6, a1-a2, a5
.proc BeginScsiCall
    movea.l [a7]+,a0
    link a6,#0
    movem.l d2-d7/a2-a4,-[a7]
    movea.l #ScsiBase,a3
    movea.l #ScsiWriteAddress,a4
    moveq #0,d7
    moveq #0,d4
    jmp [a0]
.endproc

;; Ends a call.
;; In: d0 = the bytes of its parameters, a word, a6 = the frame
EndScsiCall:
    movem.l [a7]+,d2-d7/a2-a4
    unlk a6
    movea.l [a7]+,a0
    adda.w d0,a7
    jmp [a0]

;; Takes the SCSI bus.
;; In: a3 = <ScsiBase>, a4 = <ScsiWriteAddress>, d7 = 0
;; Out: d0 = 0, a word, or <ERROR_SCSI_SILENT> in its low byte, whose high byte then can be other than 0, d2 = changed
;; Keeps: d1, d3-d7, a0-a7
.proc TakeBus
    move.b #OWN_DEVICE,[a4]
    move.b #ARBITRATE,[ScsiWrite::MODE,a4]
    btst #ARBITRATING_BIT,[ScsiRead::COMMAND,a3]
    beq.w Lost
    bsr.w PauseBriefly
    btst #LOST_BIT,[ScsiRead::COMMAND,a3]
    bne.w Lost

    ; A device with a higher number than the computer's would get the bus.
    moveq #0,d0
    moveq #0,d2
    move.b [a3],d0
    move.b #OWN_DEVICE,d2
    eor.b d2,d0
    cmp.w d0,d2
    blt Lost
    btst #LOST_BIT,[ScsiRead::COMMAND,a3]
    bne.w Lost
    clr.w d0
    rts
    Lost:
    move.b d7,[ScsiWrite::MODE,a4]
    move.b #ERROR_SCSI_SILENT,d0
    rts
.endproc

;; Selects a device, after <TakeBus>.
;; In: d0 = its number, a word, a3 = <ScsiBase>, a4 = <ScsiWriteAddress>, d7 = 0
;; Out: d0 = 0 or <ERROR_SCSI_SILENT>, a word, d1-d2 = changed
;; Keeps: d3-d7, a0-a7
.proc SelectDevice
    moveq #1,d1
    lsl.b d0,d1
    move.b #SELECT_ON,[ScsiWrite::COMMAND,a4]
    bsr.w PauseBriefly
    move.b #OWN_DEVICE,d2
    move.b d7,[ScsiWrite::PHASE,a4]
    or.b d2,d1
    move.b d1,[a4]
    move.b #DATA_ON | SELECT_ON | BUSY_ON,[ScsiWrite::COMMAND,a4]
    move.b d7,[ScsiWrite::MODE,a4]
    move.b d7,[ScsiWrite::SELECT_ENABLE,a4]

    ; Without the busy line, which the device now sets to answer.
    move.b #DATA_ON | SELECT_ON,[ScsiWrite::COMMAND,a4]
    bsr.w PauseBriefly
    moveq #SELECT_WAIT_LOOPS,d1
    bsr.w WaitForBusy
    bne End
    bsr.w PauseBriefly
    clr.w d0
    End:
    move.b d7,[ScsiWrite::COMMAND,a4]
    rts
.endproc

;; Sends a command to the device that is selected.
;; In: a2 = the command, d2 = its length, a word, a3 = <ScsiBase>, a4 = <ScsiWriteAddress>, d7 = 0
;; Out: d0 = 0 or an error, a word, zero = set for 0, d1-d2 = changed, a2 = changed
;; Keeps: d3-d7, a0-a1, a3-a7
.proc SendCommand
    move.b #ScsiPhase::COMMAND,[ScsiWrite::PHASE,a4]
    move.l #SCSI_WAIT_LOOPS,d1
    bsr.w WaitForRequest
    bne Return
    bsr.w CheckPhase
    bne Return
    subq.w #1,d2
    NextByte:
    move.l #SCSI_WAIT_LOOPS,d1
    move.b [a2]+,[a4]
    move.b #DATA_ON,[ScsiWrite::COMMAND,a4]
    bsr.w WaitForRequest
    bne.w Return
    move.b #DATA_ON | ACKNOWLEDGE_ON,[ScsiWrite::COMMAND,a4]
    move.l #SCSI_WAIT_LOOPS,d1
    bsr.w WaitForNoRequest
    bne.w Return
    move.b d7,[ScsiWrite::COMMAND,a4]
    dbf d2,NextByte
    clr.w d0
    Return:
    rts
.endproc

;; Reads, compares or writes bytes.
;; In: d4 = 0 in the low byte to read, 1 to compare or $FF to write, with <BLIND_BIT>, a word, d2 = how many bytes, a
;;   long, a2 = their address, a3 = <ScsiBase>, a4 = <ScsiWriteAddress>, d7 = 0
;; Out: d0 = 0 or an error, a word, zero = set for 0, d1 = changed, d3 = changed, d6 = changed, a0 = changed
;; Keeps: d2, d4-d5, d7, a1-a7
.proc TransferBytes
    movem.l d2/a1-a2,-[a7]
    moveq #ScsiPhase::READ,d0
    tst.b d4
    bpl PhaseKnown
    moveq #ScsiPhase::WRITE,d0
    PhaseKnown:
    move.b d0,[ScsiWrite::PHASE,a4]
    move.l #LONG_WAIT_LOOPS,d1
    bsr.w WaitForRequest
    bne.w Return
    bsr.w CheckPhase
    bne.w Return
    move.b #DMA_MODE,[ScsiWrite::MODE,a4]
    tst.b d4
    bmi StartWriting
    move.b d7,[ScsiWrite::START_RECEIVING,a4]
    bra Started
    StartWriting:
    move.b #DATA_ON,[ScsiWrite::COMMAND,a4]
    move.b d7,[ScsiWrite::START_SENDING,a4]
    Started:
    movea.l a3,a0
    movea.l a4,a1
    move.w #DMA_OFFSET,d6
    adda.w d6,a0
    adda.w d6,a1
    moveq #0,d0
    moveq #DMA_REQUEST_BIT,d3
    tst.w d4
    bmi Blind
    tst.b d4
    beq ReadNext
    bmi WriteNext

    ; Waits for each byte.
    CompareNext:
    btst d3,[ScsiRead::STATE,a3]
    beq CompareNext
    move.b [a0],d1
    cmp.b [a2]+,d1
    beq Compared
    moveq #ERROR_SCSI_COMPARE,d0
    Compared:
    subq.l #1,d2
    bne CompareNext
    bra Stop
    ReadNext:
    btst d3,[ScsiRead::STATE,a3]
    beq ReadNext
    move.b [a0],[a2]+
    subq.l #1,d2
    bne ReadNext
    bra Stop
    WriteNext:
    btst d3,[ScsiRead::STATE,a3]
    beq WriteNext
    move.b [a2]+,[a1]
    subq.l #1,d2
    bne WriteNext
    bra Written

    ; Waits only for the first. After that nothing does, not even the hardware: the device has to be fast enough.
    Blind:
    btst d3,[ScsiRead::STATE,a3]
    beq Blind
    tst.b d4
    beq ReadBlind
    bmi WriteBlind
    CompareBlind:
    move.b [a0],d1
    cmp.b [a2]+,d1
    beq ComparedBlind
    moveq #ERROR_SCSI_COMPARE,d0
    ComparedBlind:
    subq.l #1,d2
    bne CompareBlind
    bra Stop
    ReadBlind:
    move.b [a0],[a2]+
    subq.l #1,d2
    bne ReadBlind
    bra Stop
    WriteBlind:
    move.b [a2]+,[a1]
    subq.l #1,d2
    bne WriteBlind

    ; Until the last byte has gone.
    Written:
    btst d3,[ScsiRead::STATE,a3]
    beq Written
    Stop:
    move.b d7,[ScsiWrite::MODE,a4]
    move.b d7,[ScsiWrite::COMMAND,a4]
    Return:
    tst.w d0
    movem.l [a7]+,d2/a1-a2
    rts
.endproc

;; Gets the byte with a command's status.
;; In: a3 = <ScsiBase>, a4 = <ScsiWriteAddress>, d7 = 0
;; Out: d2 = the status, a byte, d0 = 0 or an error, a word, zero = set for 0, d1 = changed
;; Keeps: d3-d7, a0-a7
.proc ReadStatus
    move.b #ScsiPhase::STATUS,[ScsiWrite::PHASE,a4]
    move.l #SCSI_WAIT_LOOPS,d1
    bsr.w WaitForRequest
    bne Return
    bsr.w CheckPhase
    bne Return
    move.b [a3],d2
    move.b #ACKNOWLEDGE_ON,[ScsiWrite::COMMAND,a4]
    move.l #SCSI_WAIT_LOOPS,d1
    bsr.w WaitForNoRequest
    bne.w Return
    move.b d7,[ScsiWrite::COMMAND,a4]
    clr.w d0
    Return:
    rts
.endproc

;; Gets the byte with the message after a command.
;; In: a3 = <ScsiBase>, a4 = <ScsiWriteAddress>, d7 = 0
;; Out: d2 = the message, a word, d0 = 0 or an error, a word, zero = set for 0, d1 = changed
;; Keeps: d3-d7, a0-a7
.proc ReadMessage
    move.b #ScsiPhase::MESSAGE,[ScsiWrite::PHASE,a4]
    move.l #SCSI_WAIT_LOOPS,d1
    bsr.w WaitForRequest
    bne.w Return
    bsr.w CheckPhase
    bne Return
    moveq #0,d2
    move.l #SCSI_WAIT_LOOPS,d1
    move.b [a3],d2
    move.b #ACKNOWLEDGE_ON,[ScsiWrite::COMMAND,a4]
    bsr.w WaitForNoRequest
    bne.w Return
    move.b d7,[ScsiWrite::COMMAND,a4]
    clr.w d0
    Return:
    rts
.endproc

;; Gets two of the lines that say the bus's phase. Nothing uses it.
;; In: a3 = <ScsiBase>
;; Out: d0 = the lines, a byte
;; Keeps: d1-d7, a0-a7
.proc GetControlLines
    move.b [ScsiRead::BUS,a3],d0
    andi.b #CONTROL_BITS,d0
    rts
.endproc

;; Waits about 60 microseconds.
;; Out: d0 = -1, a word
;; Keeps: d1-d7, a0-a7
.proc PauseBriefly
    moveq #PAUSE_LOOPS,d0
    Wait:
    dbf d0,Wait
    rts
.endproc

;; Resets the SCSI bus, and waits a quarter of a second.
;; In: a4 = <ScsiWriteAddress>, d7 = 0
;; Out: d0 = 0
;; Keeps: d1-d7, a0-a7
.proc ResetBus
    move sr,-[a7]
    ori #INTERRUPTS_HELD,sr
    move.b #RESET_ON,[ScsiWrite::COMMAND,a4]
    move.w #RESET_LOOPS,d0
    Wait:
    dbf d0,Wait
    move.b d7,[ScsiWrite::COMMAND,a4]
    move [a7]+,sr
    move.l #LONG_WAIT_LOOPS,d0
    WaitLong:
    subq.l #1,d0
    bgt WaitLong
    move.b d7,[ScsiWrite::MODE,a4]
    rts
.endproc

;; Waits until the bus is in use.
;; In: d1 = how often to look, a long, a3 = <ScsiBase>
;; Out: d0 = 0, or <ERROR_SCSI_SILENT> if it took too long, a word, zero = set for 0, d1 = how often is left
;; Keeps: d2-d7, a0-a7
.proc WaitForBusy
    clr.w d0
    Look:
    btst #BUSY_BIT,[ScsiRead::BUS,a3]
    bne End
    subq.l #1,d1
    bne Look
    moveq #ERROR_SCSI_SILENT,d0
    End:
    tst.w d0
    rts
.endproc

;; Waits until the bus isn't in use. Nothing uses it. It takes and gives the same as <WaitForBusy>.
;; Keeps: d2-d7, a0-a7
.proc WaitForFree
    clr.w d0
    Look:
    btst #BUSY_BIT,[ScsiRead::BUS,a3]
    beq.w End
    subq.l #1,d1
    bne Look
    moveq #ERROR_SCSI_SILENT,d0
    End:
    tst.w d0
    rts
.endproc

;; Waits until the device doesn't ask for a byte. It takes and gives the same as <WaitForBusy>.
;; Keeps: d2-d7, a0-a7
.proc WaitForNoRequest
    clr.w d0
    Look:
    btst #REQUEST_BIT,[ScsiRead::BUS,a3]
    beq.w End
    subq.l #1,d1
    bne Look
    moveq #ERROR_SCSI_SILENT,d0
    End:
    tst.w d0
    rts
.endproc

;; Waits until the device asks for a byte or has one. It takes and gives the same as <WaitForBusy>.
;; Keeps: d2-d7, a0-a7
.proc WaitForRequest
    clr.w d0
    Look:
    btst #REQUEST_BIT,[ScsiRead::BUS,a3]
    bne.w End
    subq.l #1,d1
    bne Look
    moveq #ERROR_SCSI_SILENT,d0
    End:
    tst.w d0
    rts
.endproc

;; Throws away what a device wants to transfer until the bus is in the phase of <ScsiWrite::PHASE>. A device that wants
;; bytes gets 1s.
;; In: d1 = how often to look, a long, a3 = <ScsiBase>, a4 = <ScsiWriteAddress>, d7 = 0
;; Out: d0 = 0 or an error, a word, d1-d3 = changed
;; Keeps: d4-d7, a0-a7
.proc SkipToPhase
    bsr WaitForRequest
    bne Return
    btst #PHASE_MATCHES_BIT,[ScsiRead::STATE,a3]
    bne Matches
    move.b [ScsiRead::PHASE,a3],d3
    move.b [ScsiRead::BUS,a3],d2

    ; For the byte, the chip has to expect the phase that the bus is in.
    asr.l #PHASE_SHIFT,d2
    andi.b #PHASE_BITS,d2
    move.b d2,[ScsiWrite::PHASE,a4]
    btst #INPUT_BIT,[ScsiRead::BUS,a3]
    beq Give
    move.b [a3],d2
    move.b #ACKNOWLEDGE_ON,[ScsiWrite::COMMAND,a4]
    bra Finish
    Give:
    move.b #DATA_ON,[ScsiWrite::COMMAND,a4]
    move.b #1,[a4]
    move.b #DATA_ON | ACKNOWLEDGE_ON,[ScsiWrite::COMMAND,a4]
    Finish:
    bsr WaitForNoRequest
    bne Return
    move.b d7,[ScsiWrite::COMMAND,a4]
    move.b d3,[ScsiWrite::PHASE,a4]
    bsr.w PauseBriefly
    btst #PHASE_MATCHES_BIT,[ScsiRead::STATE,a3]
    beq SkipToPhase
    Matches:
    clr.w d0
    Return:
    rts
.endproc

;; Finds if the bus is in the phase of <ScsiWrite::PHASE>.
;; In: a3 = <ScsiBase>
;; Out: d0 = 0 or <ERROR_SCSI_PHASE>, a word, zero = set for 0
;; Keeps: d1-d7, a0-a7
.proc CheckPhase
    clr.w d0
    btst #PHASE_MATCHES_BIT,[ScsiRead::STATE,a3]
    bne End
    moveq #ERROR_SCSI_PHASE,d0
    End:
    tst.w d0
    rts
.endproc
