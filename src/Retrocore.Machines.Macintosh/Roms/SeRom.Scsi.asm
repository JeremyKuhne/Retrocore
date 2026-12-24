; retrocore: style=strict
;; Macintosh SE ROM: the SCSI Manager ($41A19C-$41A95B)
;;
;; The calls of the SCSIDispatch trap, <ScsiCall> and <NewScsiCall>. A program takes the bus, selects a device, sends it
;; a command, reads or writes as <ScsiInstruction> tells, and waits for the command's end. The chip is an NCR 5380,
;; whose registers are <ScsiRead> and <ScsiWrite>: the routines reach both from <ScsiBase>, in A3.
;;
;; The Macintosh SE's hardware can also hold the processor until the chip has a byte: with a wait of its own for each
;; byte (<TransferBytes>) or without one (<ReadBlind>). A device that takes too long then gives a bus error.
;;
;; *Inside Macintosh*, Volumes IV and V (INSIDEMAC4, INSIDEMAC5), has the calls, and *Guide to the Macintosh Family
;; Hardware* (GMFH) the chip.

;; The calls that the Macintosh SE's ROM has besides <ScsiCall>.
.enum NewScsiCall
    ;; Selects a device, and tells it that a message comes.
    ;; Also: SCSISelAtn (INSIDEMAC5)
    SELECT_FOR_MESSAGE = 11
    ;; Reads a message.
    ;; Also: SCSIMsgIn (INSIDEMAC5)
    READ_MESSAGE = 12
    ;; Sends a message.
    ;; Also: SCSIMsgOut (INSIDEMAC5)
    SEND_MESSAGE = 13
.endenum

;; How many numbers <ScsiDispatch> takes for a call.
SCSI_CALLS = 24

;; The setting with the computer's own ID on the SCSI bus.
SCSI_SETTING = 2

;; Of that setting, the bits that tell whether it is good, and what they are then.
SCSI_SETTING_MASK = $78
SCSI_SETTING_GOOD = $48

;; Of that setting, the ID.
SCSI_ID_MASK = 7

;; The 68000's vector of a bus error.
BUS_ERROR_VECTOR = 8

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
    ;; What came by <DMA_OFFSET>.
    INPUT = $60
    ;; Reading it takes the chip's interrupt back.
    RESET_INTERRUPT = $70
.endenum

;; The SCSI chip's registers to write, as offsets from the address after <ScsiBase>: bytes.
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

;; What is added to either address for the bytes that go by <ScsiWrite::MODE>'s <DMA_MODE>. The chip handles the bus's
;; lines for these by itself.
DMA_OFFSET = $0200

;; Of <ScsiWrite::COMMAND>: puts <ScsiWrite::DATA> on the bus.
DATA_ON = 1 << 0

;; Of <ScsiWrite::COMMAND>: tells the device that a message comes.
ATTENTION_ON = 1 << 1

;; Of <ScsiWrite::COMMAND>: selects a device.
SELECT_ON = 1 << 2

;; Of <ScsiWrite::COMMAND>: the bus is taken.
BUSY_ON = 1 << BUSY_ON_BIT
BUSY_ON_BIT = 3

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
    ;; A message for the device.
    MESSAGE_OUT = 6
    ;; A message from the device.
    MESSAGE_IN = 7
.endenum

;; The bits of <ScsiPhase>.
PHASE_BITS = %111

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

;; How long <ScsiGet> waits for the end of another program's command, and <TakeBus> for the bus: milliseconds.
TAKE_WAIT = 100

;; How long <SelectDevice> waits for a device's answer: milliseconds.
SELECT_WAIT = 250

;; How long <ResetBus> waits after a reset: milliseconds.
RESET_WAIT = 275

;; Of <SelectDevice>'s number: tells the device that a message comes.
MESSAGE_FOLLOWS_BIT = 31

;; How many turns of a loop <PauseBriefly> has, less 1.
PAUSE_LOOPS = 48

;; The result when a device doesn't answer in time.
;; Also: scCommErr (INSIDEMAC4)
ERROR_SCSI_SILENT = 2

;; The result when the bus doesn't get free in time.
;; Also: scArbNBErr (INSIDEMAC5)
ERROR_SCSI_BUS_TAKEN = 3

;; The result when another program has the bus.
;; Also: scMgrBusyErr (INSIDEMAC5)
ERROR_SCSI_BUSY = 7

;; The result when a byte took too long.
;; Also: scBusTOErr (INSIDEMAC5)
ERROR_SCSI_LATE = 9

;; The result for a <ScsiInstruction> that there isn't.
;; Also: scBadParmsErr (INSIDEMAC4)
ERROR_SCSI_INSTRUCTION = 4

;; The result when the bus is in another phase than it should.
;; Also: scPhaseErr (INSIDEMAC4)
ERROR_SCSI_PHASE = 5

;; The result when the bytes for <ScsiOperation::COMPARE> differ.
;; Also: scCompareErr (INSIDEMAC4)
ERROR_SCSI_COMPARE = 6

;; Makes the <ScsiVariable>, and resets the SCSI bus. If the setting with the computer's own ID isn't good, it is set to
;; 7, the highest.
;; In: d7 = 0
;; Out: d0-d2, a0-a1 = changed, or without the memory for the variables, zero = clear
;; Keeps: d3-d7, a2-a7
.proc StartScsiManager
    moveq #ScsiVariable::SIZE,d0
    Trap NewPtr, IN_SYSTEM | CLEAR
    bne Return
    move.l a0,d0
    and.l [Lo3Bytes].w,d0
    movea.l d0,a0
    move.l a0,[ScsiVariables].w
    moveq #SCSI_CALLS - 1,d1
    lea [ScsiDispatch::ScsiCalls,pc],a1
    move.l a1,d0
    NextCall:
    moveq #0,d2
    move.w [a1]+,d2
    add.l d0,d2
    move.l d2,[a0]+
    dbf d1,NextCall

    ; The computer's own ID.
    move.w d7,-[a7]
    movea.l a7,a0
    move.l #1 << 16 | SCSI_SETTING,d0
    Trap ReadMoreSettings
    move.b [a7],d0
    andi.b #SCSI_SETTING_MASK,d0
    cmpi.b #SCSI_SETTING_GOOD,d0
    beq HasSetting
    move.b #SCSI_SETTING_GOOD | 7,[a7]
    movea.l a7,a0
    move.l #1 << 16 | SCSI_SETTING,d0
    Trap WriteMoreSettings
    HasSetting:
    move.b [a7],d0
    andi.b #SCSI_ID_MASK,d0
    moveq #1,d1
    lsl.b d0,d1
    movea.l [ScsiVariables].w,a0
    move.b d1,[ScsiVariable::OWN_DEVICE,a0]
    move.b d1,[StartedDisks].w
    clr.w -[a7]
    Trap SCSIDispatch
    addq.l #2,a7
    Return:
    rts
.endproc

;; Calls the SCSI Manager: the SCSIDispatch trap. The calls' routines start with their number in D1, and what
;; <BeginScsiCall> gives.
;; In: 4(a7) = one of <ScsiCall> or <NewScsiCall>, a word, and then what the call takes
.proc ScsiDispatch
    movea.l [a7]+,a0
    move.w [a7]+,d0
    move.l a0,-[a7]
    cmpi.w #SCSI_CALLS,d0
    bcc NoScsiCall
    bsr.w BeginScsiCall
    move.w d0,d1
    lsl.w #2,d0
    movea.l [0,a4,d0.w],a0
    jmp [a0]

    ; The calls' routines, in the order of <ScsiCall> and <NewScsiCall>.
    ScsiCalls:
    .dbyt ScsiReset - ScsiCalls
    .dbyt ScsiGet - ScsiCalls
    .dbyt ScsiSelect - ScsiCalls
    .dbyt ScsiCommand - ScsiCalls
    .dbyt ScsiComplete - ScsiCalls
    .dbyt ScsiReadData - ScsiCalls
    .dbyt ScsiWriteData - ScsiCalls
    .dbyt ScsiInstall - ScsiCalls
    .dbyt ScsiReadData - ScsiCalls
    .dbyt ScsiWriteData - ScsiCalls
    .dbyt ScsiStatus - ScsiCalls
    .dbyt ScsiSelect - ScsiCalls
    .dbyt ScsiReadMessage - ScsiCalls
    .dbyt ScsiSendMessage - ScsiCalls
    .repeat SCSI_CALLS - 14
    .dbyt NoScsiCall - ScsiCalls
    .endrepeat
.endproc

;; Stops the computer: there is no such SCSI call.
.proc NoScsiCall
    moveq #SystemError::NO_ROUTINE,d0
    Trap SysError

    ; It stays here. The word is a branch to itself.
    .byte $60, $FE
.endproc

;; Does nothing: the SCSIInstall call.
;; Keeps: d2-d7, a2-a6
.proc ScsiInstall
    bra ScsiReset::EndCall
.endproc

;; Gets the chip's state and the bus's lines: the SCSIStat call.
;; Out: (a7) = <ScsiRead::STATE> and <ScsiRead::BUS>, a word that the caller has made room for
;; Keeps: d2-d7, a2-a6
.proc ScsiStatus
    move.b [ScsiRead::STATE,a3],[8,a6]
    move.b [ScsiRead::BUS,a3],[9,a6]
    bra ScsiReset::EndCall
.endproc

;; Resets the SCSI bus: the SCSIReset call. No program has the bus then.
;; Out: (a7) = 0, a word that the caller has made room for
;; Keeps: d2-d7, a2-a6
.proc ScsiReset
    bsr.w ResetBus
    move.w d7,[8,a6]
    move.b d7,[ScsiVariable::BUSY,a4]
    move.w d7,[ScsiVariable::RESULT,a4]

    ;; Ends a call without parameters.
    EndCall:
    moveq #0,d0
    bra.w EndScsiCall
.endproc

;; Takes the SCSI bus: the SCSIGet call. If another program has it, this waits for the end of its command.
;; Out: (a7) = 0, <ERROR_SCSI_BUSY> or <ERROR_SCSI_BUS_TAKEN>, a word that the caller has made room for
;; Keeps: d2-d7, a2-a6
.proc ScsiGet
    move.w [TimeSCCDB].w,d1
    mulu #TAKE_WAIT,d1
    move.l d1,d5
    swap d5
    Look:
    tst.b [ScsiVariable::BUSY,a4]
    dbeq d1,Look
    dbeq d5,Look
    beq IsFree
    moveq #ERROR_SCSI_BUSY,d0
    bra Give
    IsFree:
    move.b #1,[ScsiVariable::BUSY,a4]
    bsr.w TakeBus
    beq Give
    move.b d7,[ScsiVariable::BUSY,a4]
    Give:
    move.w d0,[8,a6]
    bra ScsiReset::EndCall
.endproc

;; Selects a device: the SCSISelect and SCSISelAtn calls. If it doesn't answer, the program doesn't have the bus any
;; more.
;; In: 4(a7) = its ID, a word, d1 = <ScsiCall::SELECT>, or <NewScsiCall::SELECT_FOR_MESSAGE> to tell it that a
;;   message comes
;; Out: a7 = without the parameter, (a7) = 0 or <ERROR_SCSI_SILENT>, a word that the caller has made room for
;; Keeps: d2-d7, a2-a6
.proc ScsiSelect
    moveq #0,d0
    cmpi.w #NewScsiCall::SELECT_FOR_MESSAGE,d1
    bne Select
    bset #MESSAGE_FOLLOWS_BIT,d0
    Select:
    move.w [ScsiSelectCall::DEVICE,a6],d0
    move.w #SELECT_WAIT,d6
    bsr.w SelectDevice
    beq Give
    move.b d7,[ScsiVariable::BUSY,a4]
    Give:
    move.w d0,[ScsiSelectCall::RESULT,a6]
    moveq #2,d0
    bra.w EndScsiCall
.endproc

;; Sends a command to the device that is selected: the SCSICmd call. If that fails, the program doesn't have the bus
;; any more.
;; In: 4(a7) = the command's length, a word, 6(a7) = its address
;; Out: a7 = without the parameters, (a7) = 0 or <ERROR_SCSI_SILENT> or <ERROR_SCSI_PHASE>, a word that the caller
;;   has made room for
;; Keeps: d2-d7, a2-a6
.proc ScsiCommand
    movea.l [CommandCall::BYTES,a6],a2
    move.w [CommandCall::LENGTH,a6],d2
    bsr.w SendCommand
    beq Give
    move.b d7,[ScsiVariable::BUSY,a4]
    Give:
    move.w d0,[CommandCall::RESULT,a6]
    moveq #2 + 4,d0
    bra.w EndScsiCall
.endproc

;; Writes as instructions tell: the SCSIWrite and SCSIWBlind calls. It goes on with <ScsiReadData>.
;; In: 4(a7) = the address of the first <ScsiInstruction>, d1 = <ScsiCall::WRITE>, or <ScsiCall::WRITE_BLIND> to look
;;   only for the first byte of each instruction
;; Out: a7 = without the parameter, (a7) = 0 or an error, a word that the caller has made room for
;; Keeps: d2-d7, a2-a6
.proc ScsiWriteData
    st d4
.endproc

;; Reads as instructions tell: the SCSIRead and SCSIRBlind calls.
;; In: 4(a7) = the address of the first <ScsiInstruction>, d1 = <ScsiCall::READ>, or <ScsiCall::READ_BLIND> to look
;;   only for the first byte of each instruction, d4 = 0, or $FF in the low byte to write
;; Out: a7 = without the parameter, (a7) = 0 or an error, a word that the caller has made room for
;; Keeps: d2-d7, a2-a6
.proc ScsiReadData
    moveq #DMA_REQUEST_BIT,d3
    cmpi.w #FIRST_BLIND_CALL,d1
    blt NotBlind
    bset #BLIND_BIT,d4
    NotBlind:
    movea.l [TransferCall::INSTRUCTIONS,a6],a1
    tst.b d4
    bmi NextInstruction
    bsr.w StartChip
    NextInstruction:
    movea.l [ScsiInstruction::ADDRESS,a1],a2
    move.w [a1],d0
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
    bra Give
    Transfer:
    bsr.w TransferBytes
    bne Give
    add.l d2,[ScsiInstruction::ADDRESS,a1]
    bra GoOn
    TransferSame:
    bsr.w TransferBytes
    bne Give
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
    bra Give

    ; This stays, so that <ScsiOperation::TRANSFER> after it compares too.
    Compare:
    move.b #1,d4
    bra Transfer
    GoOn:
    adda.w #INSTRUCTION_BYTES,a1
    bra NextInstruction
    Give:
    move.b d7,[ScsiWrite::MODE + 1,a3]
    move.b d7,[ScsiWrite::COMMAND + 1,a3]
    move.w d0,[TransferCall::RESULT,a6]
    moveq #4,d0
    bra.w EndScsiCall
.endproc

;; Waits for a command's end, and gets its status and message: the SCSIComplete call. Until the device comes to its
;; status, the bytes that it still wants to transfer are thrown away. The program doesn't have the bus any more
;; after it.
;; In: 4(a7) = how long to wait, in ticks, a long, 8(a7) = where the message goes, a word, 12(a7) = where the status
;;   goes, a word
;; Out: a7 = without the parameters, (a7) = 0 or an error, a word that the caller has made room for
;; Keeps: d2-d7, a2-a6
.proc ScsiComplete
    move.w d7,-[a7]
    move.b d7,[ScsiWrite::MODE + 1,a3]
    move.l [Ticks].w,d4
    add.l [CompleteCall::WAIT,a6],d4
    Look:
    moveq #0,d2
    bsr.w ReadStatus
    beq HasStatus
    cmpi.b #ERROR_SCSI_PHASE,d0
    bne LookAgain
    bsr.w SkipToPhase
    beq LookAgain
    move.w d0,[a7]
    LookAgain:
    cmp.l [Ticks].w,d4
    bhi Look
    move.w d0,[a7]
    bra Give
    HasStatus:
    movea.l [CompleteCall::STATUS,a6],a1
    move.w d2,[a1]
    bsr.w ReadMessage
    beq HasMessage
    move.w d0,[a7]
    bra LookAgain
    HasMessage:
    movea.l [CompleteCall::MESSAGE,a6],a1
    move.w d2,[a1]
    Give:
    move.w [a7]+,[CompleteCall::RESULT,a6]
    move.b d7,[ScsiVariable::BUSY,a4]
    move.l [Ticks].w,[ScsiVariable::END_TICKS,a4]
    moveq #4 + 4 + 4,d0
    bra EndScsiCall
.endproc

;; Reads a message from the device: the SCSIMsgIn call.
;; In: 4(a7) = where it goes, a word
;; Out: a7 = without the parameter, (a7) = 0 or an error, a word that the caller has made room for
;; Keeps: d2-d7, a2-a6
.proc ScsiReadMessage
    bsr.w ReadMessage
    bne Give
    movea.l [8,a6],a1
    move.w d2,[a1]
    Give:
    move.w d0,[$0C,a6]
    moveq #4,d0
    bra EndScsiCall
.endproc

;; Sends a message to the device: the SCSIMsgOut call.
;; In: 4(a7) = the message, a word
;; Out: a7 = without the parameter, (a7) = 0 or an error, a word that the caller has made room for
;; Keeps: d2-d7, a2-a6
.proc ScsiSendMessage
    move.w [8,a6],d2
    bsr.w SendScsiMessage
    move.w d0,[ScsiSelectCall::RESULT,a6] ; the same place as for <ScsiSelect>, after one word
    moveq #2,d0
    bra EndScsiCall
.endproc

;; Begins a call: makes its frame, and saves the registers for <EndScsiCall>.
;; Out: a6 = the frame, with room for two longs, a3 = <ScsiBase>, a4 = the <ScsiVariable>, d7 = 0, d4 = 0
;; Keeps: d0-d3, d5-d6, a1-a2, a5
.proc BeginScsiCall
    movea.l [a7]+,a0
    link a6,#-8
    movem.l d2-d7/a2-a4,-[a7]
    movea.l [ScsiAddress].w,a3
    movea.l [ScsiVariables].w,a4
    moveq #0,d7
    moveq #0,d4
    jmp [a0]
.endproc

;; Ends a call.
;; In: d0 = the bytes of its parameters, a word, a6 = the frame
.proc EndScsiCall
    movem.l [a7]+,d2-d7/a2-a4
    unlk a6
    movea.l [a7]+,a0
    adda.w d0,a7
    jmp [a0]
.endproc

;; Takes the SCSI bus.
;; In: a3 = <ScsiBase>, a4 = the <ScsiVariable>, d7 = 0
;; Out: d0 = 0 or <ERROR_SCSI_BUS_TAKEN>, a word, zero = set for 0, d1-d2, d5, a0 = changed
;; Keeps: d3-d4, d6-d7, a1-a7
.proc TakeBus
    lea [ScsiRead::COMMAND,a3],a0
    move.b [ScsiVariable::OWN_DEVICE,a4],[ScsiWrite::DATA + 1,a3]
    Again:
    moveq #0,d1
    move.w [TimeSCCDB].w,d1
    mulu #TAKE_WAIT,d1
    move.l d1,d5
    swap d5
    move.b d7,[ScsiWrite::MODE + 1,a3]
    nop
    move.b #ARBITRATE,[ScsiWrite::MODE + 1,a3]
    Look:
    btst #ARBITRATING_BIT,[a0]
    dbne d1,Look
    dbne d5,Look
    bne Arbitrates
    move.b d7,[ScsiWrite::MODE + 1,a3]
    moveq #ERROR_SCSI_BUS_TAKEN,d0
    rts
    Arbitrates:
    bsr.w PauseBriefly
    btst #LOST_BIT,[a0]
    bne Again

    ; A device with a higher ID than the computer's would get the bus.
    moveq #0,d0
    moveq #0,d2
    move.b [a3],d0
    move.b [ScsiVariable::OWN_DEVICE,a4],d2
    eor.b d2,d0
    cmp.w d0,d2
    bcs Again
    btst #LOST_BIT,[a0]
    bne Again
    moveq #0,d0
    rts
.endproc

;; Selects a device, after <TakeBus>.
;; In: d0 = its ID, a word, and bit 31 set to tell it that a message comes, d6 = how many milliseconds to wait for it, a
;;   word, a3 = <ScsiBase>, a4 = the <ScsiVariable>, d7 = 0
;; Out: d0 = 0 or <ERROR_SCSI_SILENT>, a word, zero = set for 0, d1-d5, a0 = changed
;; Keeps: d6-d7, a1-a7
.proc SelectDevice
    lea [ScsiWrite::COMMAND + 1,a3],a0
    moveq #1,d1
    lsl.b d0,d1
    move.l d0,d3
    move.b #SELECT_ON,[a0]
    bsr.w PauseBriefly
    move.b [ScsiVariable::OWN_DEVICE,a4],d2
    move.b d7,[ScsiWrite::PHASE + 1,a3]
    or.b d2,d1
    move.b d1,[ScsiWrite::DATA + 1,a3]
    move.b #DATA_ON | SELECT_ON | BUSY_ON,d4
    tst.l d3
    bpl Start
    ori.b #ATTENTION_ON,d4
    Start:
    move.b d4,[a0]
    move.b d7,[ScsiWrite::MODE + 1,a3]
    move.b d7,[ScsiWrite::SELECT_ENABLE + 1,a3]
    bclr #BUSY_ON_BIT,d4
    move.b d4,[a0]
    bsr.w PauseBriefly
    move.w d6,d1
    bsr.w WaitForBusy
    bne End
    bsr.w PauseBriefly
    andi.b #ATTENTION_ON | BUSY_ON,d4
    move.b d4,[a0]
    moveq #0,d0
    rts
    End:
    move.b d7,[a0]
    tst.w d0
    rts
.endproc

;; Sends a command to the device that is selected.
;; In: a2 = the command, d2 = its length, a word, a3 = <ScsiBase>, d7 = 0
;; Out: d0 = 0 or an error, a word, zero = set for 0, d1-d2, d5, a2 = changed
;; Keeps: d3-d4, d6-d7, a0-a1, a3-a7
.proc SendCommand
    move.b #ScsiPhase::COMMAND,[ScsiWrite::PHASE + 1,a3]
    bsr.w WaitForRequest
    bne Return
    bsr.w CheckPhase
    bne Return
    subq.l #1,d2
    NextByte:
    move.b [a2]+,[ScsiWrite::DATA + 1,a3]
    move.b #DATA_ON,[ScsiWrite::COMMAND + 1,a3]
    bsr.w WaitForRequest
    bne Return
    move.b #DATA_ON | ACKNOWLEDGE_ON,[ScsiWrite::COMMAND + 1,a3]
    bsr.w WaitForNoRequest
    bne Return
    move.b d7,[ScsiWrite::COMMAND + 1,a3]
    dbf d2,NextByte
    moveq #0,d0
    Return:
    rts
.endproc

;; Reads, compares or writes bytes. The chip moves them at <DMA_OFFSET>, where the hardware holds the processor until it
;; has one or takes one. If that takes too long, the processor gets a bus error, which ends the transfer.
;; In: d4 = 0 in the low byte to read, 1 to compare or $FF to write, with <BLIND_BIT>, a word, d2 = how many bytes, a
;;   long, d3 = <DMA_REQUEST_BIT>, a2 = their address, a3 = <ScsiBase>, a6 = the call's frame, d7 = 0
;; Out: d0 = 0 or an error, a word, zero = set for 0, d1, d5-d6, a0, a2 = changed
;; Keeps: d2-d4, d7, a1, a3-a7
.proc TransferBytes
    move.l d2,d0
    beq.w Return
    movem.l d2/a1,-[a7]
    move.l a7,[-4,a6]
    move.l [BUS_ERROR_VECTOR].w,[-8,a6]
    lea [TooLate,pc],a0
    move.l a0,[BUS_ERROR_VECTOR].w
    tst.b d4
    bpl LookToRead
    LookToWrite:
    btst #REQUEST_BIT,[ScsiRead::BUS,a3]
    beq LookToWrite
    bsr.w StartChip
    bra Started
    LookToRead:
    btst d3,[ScsiRead::STATE,a3]
    bne Transfer
    btst #REQUEST_BIT,[ScsiRead::BUS,a3]
    beq LookToRead
    Started:
    btst #PHASE_MATCHES_BIT,[ScsiRead::STATE,a3]
    bne Transfer
    moveq #ERROR_SCSI_PHASE,d0
    bra.w End
    Transfer:
    moveq #0,d0
    move.l d2,d5
    swap d5
    tst.w d4
    bmi NotEach
    tst.b d4
    bpl Reads
    lea [DMA_OFFSET + ScsiWrite::DATA + 1,a3],a1
    bra WriteStarts
    Reads:
    lea [DMA_OFFSET + ScsiRead::INPUT,a3],a0
    beq ReadStarts
    bra Compared

    ; Waits for each byte.
    CompareNext:
    btst d3,[ScsiRead::STATE,a3]
    beq CompareLate
    move.b [a0],d1
    cmp.b [a2]+,d1
    beq Compared
    moveq #ERROR_SCSI_COMPARE,d0
    Compared:
    dbf d2,CompareNext
    dbf d5,CompareNext
    bra.w End
    CompareLate:
    btst #PHASE_MATCHES_BIT,[ScsiRead::STATE,a3]
    bne CompareNext
    bra WrongPhase
    ReadNext:
    btst d3,[ScsiRead::STATE,a3]
    beq ReadLate
    move.b [a0],[a2]+
    ReadStarts:
    dbf d2,ReadNext
    dbf d5,ReadNext
    bra End
    ReadLate:
    btst #PHASE_MATCHES_BIT,[ScsiRead::STATE,a3]
    bne ReadNext
    WrongPhase:
    moveq #ERROR_SCSI_PHASE,d0
    bra End
    WriteNext:
    btst d3,[ScsiRead::STATE,a3]
    beq WriteLate
    move.b [a2]+,[a1]
    WriteStarts:
    dbf d2,WriteNext
    dbf d5,WriteNext
    bra Written
    WriteLate:
    btst #PHASE_MATCHES_BIT,[ScsiRead::STATE,a3]
    bne WriteNext
    moveq #ERROR_SCSI_PHASE,d0
    bra StopChip
    NotEach:
    lea [DMA_OFFSET + ScsiRead::INPUT,a3],a0
    lea [DMA_OFFSET + ScsiWrite::DATA + 1,a3],a1

    ; Looks only for the first byte. After that the hardware waits for each.
    Blind:
    btst d3,[ScsiRead::STATE,a3]
    beq Blind
    tst.b d4
    beq ReadsBlind
    bmi WritesBlind
    bsr ComparedBlind
    bra End
    ReadsBlind:
    bsr ReadBlind
    bra End
    WritesBlind:
    bsr.w WriteBlind
    Written:
    move.w [TimeSCCDB].w,d1
    LookForLast:
    btst d3,[ScsiRead::STATE,a3]
    bne StopChip
    btst #PHASE_MATCHES_BIT,[ScsiRead::STATE,a3]
    beq StopChip
    dbf d1,LookForLast
    moveq #ERROR_SCSI_SILENT,d0
    StopChip:
    move.b d7,[ScsiWrite::MODE + 1,a3]
    move.b d7,[ScsiWrite::COMMAND + 1,a3]
    End:
    move.l [-8,a6],[BUS_ERROR_VECTOR].w
    movem.l [a7]+,d2/a1
    tst.w d0
    Return:
    rts

    ; The bus error comes here.
    TooLate:
    movea.l [-4,a6],a7
    moveq #ERROR_SCSI_LATE,d0
    btst #PHASE_MATCHES_BIT,[ScsiRead::STATE,a3]
    bne StopChip
    moveq #ERROR_SCSI_PHASE,d0
    bra StopChip
    CompareBlind:
    move.b [a0],d1
    cmp.b [a2]+,d1
    beq ComparedBlind
    moveq #ERROR_SCSI_COMPARE,d0
    ComparedBlind:
    dbf d2,CompareBlind
    dbf d5,CompareBlind
    rts
.endproc

;; Reads bytes, 64 at a time, without a look at the chip: MOVEP reads 4 for one instruction.
;; In: a0 = where the chip gives them, a2 = where they go, d2 = how many, a long, d3 = 6, d7 = 0
;; Out: d1-d2, d5-d6, a2 = changed
;; Keeps: d0, d3-d4, d7, a0-a1, a3-a7
.proc ReadBlind
    move.l a2,d5
    btst d7,d5
    beq Even
    move.b [a0],[a2]+
    subq.l #1,d2
    Even:
    move.l d2,d1
    lsr.l d3,d1
    beq Rest
    subq.l #1,d1
    moveq #64 - 1,d5
    and.l d5,d2
    move.l d1,d6
    swap d6
    NextPart:
    movep.l [0,a0],d5
    move.l d5,[a2]+
    movep.l [0,a0],d5
    move.l d5,[a2]+
    movep.l [0,a0],d5
    move.l d5,[a2]+
    movep.l [0,a0],d5
    move.l d5,[a2]+
    movep.l [0,a0],d5
    move.l d5,[a2]+
    movep.l [0,a0],d5
    move.l d5,[a2]+
    movep.l [0,a0],d5
    move.l d5,[a2]+
    movep.l [0,a0],d5
    move.l d5,[a2]+
    movep.l [0,a0],d5
    move.l d5,[a2]+
    movep.l [0,a0],d5
    move.l d5,[a2]+
    movep.l [0,a0],d5
    move.l d5,[a2]+
    movep.l [0,a0],d5
    move.l d5,[a2]+
    movep.l [0,a0],d5
    move.l d5,[a2]+
    movep.l [0,a0],d5
    move.l d5,[a2]+
    movep.l [0,a0],d5
    move.l d5,[a2]+
    movep.l [0,a0],d5
    move.l d5,[a2]+
    dbf d1,NextPart
    dbf d6,NextPart
    bra Rest
    NextByte:
    move.b [a0],[a2]+
    Rest:
    dbf d2,NextByte
    rts
.endproc

;; Writes bytes, 64 at a time, without a look at the chip.
;; In: a1 = where the chip takes them, a2 = where they are, d2 = how many, a long, d3 = 6, d7 = 0
;; Out: d1-d2, d5-d6, a2 = changed
;; Keeps: d0, d3-d4, d7, a0-a1, a3-a7
.proc WriteBlind
    move.l a2,d5
    btst d7,d5
    beq Even
    move.b [a2]+,[a1]
    subq.l #1,d2
    Even:
    move.l d2,d1
    lsr.l d3,d1
    beq Rest
    subq.l #1,d1
    moveq #64 - 1,d5
    and.l d5,d2
    move.l d1,d6
    swap d6
    NextPart:
    move.l [a2]+,d5
    movep.l d5,[0,a1]
    move.l [a2]+,d5
    movep.l d5,[0,a1]
    move.l [a2]+,d5
    movep.l d5,[0,a1]
    move.l [a2]+,d5
    movep.l d5,[0,a1]
    move.l [a2]+,d5
    movep.l d5,[0,a1]
    move.l [a2]+,d5
    movep.l d5,[0,a1]
    move.l [a2]+,d5
    movep.l d5,[0,a1]
    move.l [a2]+,d5
    movep.l d5,[0,a1]
    move.l [a2]+,d5
    movep.l d5,[0,a1]
    move.l [a2]+,d5
    movep.l d5,[0,a1]
    move.l [a2]+,d5
    movep.l d5,[0,a1]
    move.l [a2]+,d5
    movep.l d5,[0,a1]
    move.l [a2]+,d5
    movep.l d5,[0,a1]
    move.l [a2]+,d5
    movep.l d5,[0,a1]
    move.l [a2]+,d5
    movep.l d5,[0,a1]
    move.l [a2]+,d5
    movep.l d5,[0,a1]
    dbf d1,NextPart
    dbf d6,NextPart
    bra Rest
    NextByte:
    move.b [a2]+,[a1]
    Rest:
    dbf d2,NextByte
    rts
.endproc

;; Makes the chip ready to transfer bytes at <DMA_OFFSET>.
;; In: d4 = $FF in the low byte to write, or else 0 or 1 to read, a3 = <ScsiBase>, d7 = 0
;; Out: d0 = the <ScsiPhase>
;; Keeps: d1-d7, a0-a7
.proc StartChip
    moveq #ScsiPhase::READ,d0
    tst.b d4
    bpl PhaseKnown
    moveq #ScsiPhase::WRITE,d0
    PhaseKnown:
    move.b d0,[ScsiWrite::PHASE + 1,a3]
    move.b #DMA_MODE,[ScsiWrite::MODE + 1,a3]
    tst.b d4
    bmi Writes
    move.b d7,[ScsiWrite::START_RECEIVING + 1,a3]
    rts
    Writes:
    move.b #DATA_ON,[ScsiWrite::COMMAND + 1,a3]
    move.b d7,[ScsiWrite::START_SENDING + 1,a3]
    rts
.endproc

;; Gets the byte with a command's status.
;; In: a3 = <ScsiBase>, d7 = 0
;; Out: d2 = the status, a byte, d0 = 0 or an error, a word, zero = set for 0, d1, d5 = changed
;; Keeps: d3-d4, d6-d7, a0-a7
.proc ReadStatus
    move.b #ScsiPhase::STATUS,[ScsiWrite::PHASE + 1,a3]
    bsr.w WaitForRequest
    bne Return
    bsr.w CheckPhase
    bne Return
    move.b [a3],d2
    move.b #ACKNOWLEDGE_ON,[ScsiWrite::COMMAND + 1,a3]
    bsr.w WaitForNoRequest
    bne Return
    move.b d7,[ScsiWrite::COMMAND + 1,a3]
    moveq #0,d0
    Return:
    rts
.endproc

;; Gets a byte with a message.
;; In: a3 = <ScsiBase>, d7 = 0
;; Out: d2 = the message, a word, d0 = 0 or an error, a word, zero = set for 0, d1, d5 = changed
;; Keeps: d3-d4, d6-d7, a0-a7
.proc ReadMessage
    move.b #ScsiPhase::MESSAGE_IN,[ScsiWrite::PHASE + 1,a3]
    bsr.w WaitForRequest
    bne Return
    bsr.w CheckPhase
    bne Return
    moveq #0,d2
    move.b [a3],d2
    move.b #ACKNOWLEDGE_ON,[ScsiWrite::COMMAND + 1,a3]
    bsr.w WaitForNoRequest
    bne Return
    move.b d7,[ScsiWrite::COMMAND + 1,a3]
    moveq #0,d0
    Return:
    rts
.endproc

;; Sends a byte with a message.
;; In: d2 = the message, a byte, a3 = <ScsiBase>, d7 = 0
;; Out: d0 = 0 or an error, a word, zero = set for 0, d1, d5 = changed
;; Keeps: d2-d4, d6-d7, a0-a7
.proc SendScsiMessage
    move.b #ScsiPhase::MESSAGE_OUT,[ScsiWrite::PHASE + 1,a3]
    bsr.w WaitForRequest
    bne Return
    bsr.w CheckPhase
    bne Return
    move.b #DATA_ON,[ScsiWrite::COMMAND + 1,a3]
    move.b d2,[ScsiWrite::DATA + 1,a3]
    move.b #DATA_ON | ACKNOWLEDGE_ON,[ScsiWrite::COMMAND + 1,a3]
    bsr.w WaitForNoRequest
    bne Return
    move.b d7,[ScsiWrite::COMMAND + 1,a3]
    moveq #0,d0
    Return:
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

;; Resets the SCSI bus for 125 microseconds, and waits <RESET_WAIT>.
;; In: a3 = <ScsiBase>, d7 = 0
;; Out: d0 = -1, a word, d5 = changed
;; Keeps: d1-d4, d6-d7, a0-a7
.proc ResetBus
    move.w [TimeDBRA].w,d0
    lsr.w #3,d0
    move sr,-[a7]
    ori #INTERRUPTS_HELD,sr
    move.b #RESET_ON,[ScsiWrite::COMMAND + 1,a3]
    Wait:
    dbf d0,Wait
    move.b d7,[ScsiWrite::COMMAND + 1,a3]
    tst.b [ScsiRead::RESET_INTERRUPT,a3]
    move [a7]+,sr
    move.w [TimeDBRA].w,d0
    mulu #RESET_WAIT,d0
    move.l d0,d5
    swap d5
    WaitLong:
    dbf d0,WaitLong
    dbf d5,WaitLong
    move.b d7,[ScsiWrite::MODE + 1,a3]
    rts
.endproc

;; Waits until the bus is in use.
;; In: d1 = how many milliseconds at most, a word, a3 = <ScsiBase>
;; Out: d0 = 0, or <ERROR_SCSI_SILENT> if it took too long, a word, zero = set for 0, d1, d5 = changed
;; Keeps: d2-d4, d6-d7, a0-a7
.proc WaitForBusy
    mulu [TimeSCCDB].w,d1
    move.l d1,d5
    swap d5
    moveq #0,d0
    Look:
    btst #BUSY_BIT,[ScsiRead::BUS,a3]
    dbne d1,Look
    dbne d5,Look
    bne End
    moveq #ERROR_SCSI_SILENT,d0
    End:
    tst.w d0
    rts
.endproc

;; Waits until the bus isn't in use. Nothing uses it. It takes and gives the same as <WaitForBusy>.
;; Keeps: d2-d4, d6-d7, a0-a7
.proc WaitForFree
    mulu [TimeSCCDB].w,d1
    move.l d1,d5
    swap d5
    moveq #0,d0
    Look:
    btst #BUSY_BIT,[ScsiRead::BUS,a3]
    dbeq d1,Look
    dbeq d5,Look
    beq End
    moveq #ERROR_SCSI_SILENT,d0
    End:
    tst.w d0
    rts
.endproc

;; Waits until the device doesn't ask for a byte, for 16 milliseconds at most.
;; In: a3 = <ScsiBase>
;; Out: d0 = 0, or <ERROR_SCSI_SILENT> if it took too long, a word, zero = set for 0, d1, d5 = changed
;; Keeps: d2-d4, d6-d7, a0-a7
.proc WaitForNoRequest
    moveq #0,d1
    move.w [TimeSCCDB].w,d1
    lsl.l #4,d1
    move.l d1,d5
    swap d5
    moveq #0,d0
    Look:
    btst #REQUEST_BIT,[ScsiRead::BUS,a3]
    dbeq d1,Look
    dbeq d5,Look
    beq End
    moveq #ERROR_SCSI_SILENT,d0
    End:
    tst.w d0
    rts
.endproc

;; Waits until the device asks for a byte or has one. It takes and gives the same as <WaitForNoRequest>.
;; Keeps: d2-d4, d6-d7, a0-a7
.proc WaitForRequest
    moveq #0,d1
    move.w [TimeSCCDB].w,d1
    lsl.l #4,d1
    move.l d1,d5
    swap d5
    moveq #0,d0
    Look:
    btst #REQUEST_BIT,[ScsiRead::BUS,a3]
    dbne d1,Look
    dbne d5,Look
    bne End
    moveq #ERROR_SCSI_SILENT,d0
    End:
    tst.w d0
    rts
.endproc

;; Throws away what a device wants to transfer until the bus is in the phase of <ScsiWrite::PHASE>. A device that wants
;; bytes gets $EE.
;; In: a3 = <ScsiBase>, d7 = 0
;; Out: d0 = 0, <ERROR_SCSI_PHASE_AT_END> if there was something to throw away, or <ERROR_SCSI_SILENT>, a word, zero =
;;   set for 0, d1-d3, d5 = changed
;; Keeps: d4, d6-d7, a0-a7
.proc SkipToPhase
    move.w d7,-[a7]
    Again:
    bsr WaitForRequest
    beq HasRequest
    move.w d0,[a7]
    bra Return
    HasRequest:
    btst #PHASE_MATCHES_BIT,[ScsiRead::STATE,a3]
    beq Skip
    bra Return
    Skip:
    move.b [ScsiRead::PHASE,a3],d3
    move.b [ScsiRead::BUS,a3],d2

    ; For the byte, the chip has to expect the phase that the bus is in.
    asr.l #PHASE_SHIFT,d2
    andi.b #PHASE_BITS,d2
    move.b d2,[ScsiWrite::PHASE + 1,a3]
    btst #INPUT_BIT,[ScsiRead::BUS,a3]
    beq Give
    move.b [a3],d2
    move.b #ACKNOWLEDGE_ON,[ScsiWrite::COMMAND + 1,a3]
    bra Finish
    Give:
    move.b #DATA_ON,[ScsiWrite::COMMAND + 1,a3]
    move.b #$EE,[ScsiWrite::DATA + 1,a3]
    move.b #DATA_ON | ACKNOWLEDGE_ON,[ScsiWrite::COMMAND + 1,a3]
    Finish:
    move.w #ERROR_SCSI_PHASE_AT_END,[a7]
    bsr.w WaitForNoRequest
    bne Return
    move.b d7,[ScsiWrite::COMMAND + 1,a3]
    move.b d3,[ScsiWrite::PHASE + 1,a3]
    bsr.w PauseBriefly
    btst #PHASE_MATCHES_BIT,[ScsiRead::STATE,a3]
    beq Again
    Return:
    move.w [a7]+,d0
    rts
.endproc

;; Finds if the bus is in the phase of <ScsiWrite::PHASE>.
;; In: a3 = <ScsiBase>
;; Out: d0 = 0 or <ERROR_SCSI_PHASE>, a word, zero = set for 0
;; Keeps: d1-d7, a0-a7
.proc CheckPhase
    moveq #0,d0
    btst #PHASE_MATCHES_BIT,[ScsiRead::STATE,a3]
    bne End
    moveq #ERROR_SCSI_PHASE,d0
    End:
    tst.w d0
    rts
.endproc
