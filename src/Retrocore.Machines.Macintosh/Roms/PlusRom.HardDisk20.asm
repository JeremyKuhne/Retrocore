; retrocore: style=strict
;; Macintosh Plus and SE ROMs: the disk's driver, the Hard Disk 20 ($4194D6-$419D97, $4363B6-$436C87 and
;; $4362EC-$436BC5)
;;
;; What the driver (PlusRom.SonyDriver.asm) does for hard disks that are connected as the external disk drive is. They
;; take whole messages over the IWM, and find the sectors themselves.
;;
;; The lines CA0 to CA2 are not a register's number here, but the state of the connection. With CA1 alone on, nothing
;; goes on. CA0 and CA1 say that the Macintosh wants to send or receive; the hard disk answers on the line SENSE, where
;; 0 is for ready. With CA0 alone the bytes go, and with none on, the hard disk stops after the eight bytes that are on
;; the way, so that the Macintosh can take an interrupt. CA2 alone resets the hard disk.
;;
;; A byte that the IWM sends must have bit 7 set, so eight bytes carry seven: bits 7 to 1 of each, and one byte for
;; their lowest bits, which goes first to the hard disk and comes last from it. A message starts with <SYNC_MARK>, and
;; its last byte makes the sum of all its bytes 0. To what the document says, the ROM adds two bytes before a message of
;; its own: how many groups it has, and how many the answer may have.
;;
;; Apple's *Rigid Disk Interface Spec* (MACDCD) has the lines and the messages.

;; A message from or to a hard disk, as offsets from <DiskVariable::MESSAGE>.
.enum DiskMessage
    ;; One of <DiskCommand>, with <MORE_BIT> in the later messages of a write. An answer has 128 more.
    COMMAND = 0
    ;; How many blocks there are to go, and this one.
    COUNT = 1
    ;; The first block's number, three bytes, and in an answer, a status, in its first byte.
    BLOCK = 2
    STATUS = 2
    ;; The block's tags, 20 bytes, and the data after them. The data doesn't go here, but to the caller's buffer.
    TAGS = 6
    ;; In the answer to <DiskCommand::GET_STATE>, the hard disk's kind and its maker: words.
    ;; Also: Device_Type (MACDCD)
    KIND = 6
    ;; There, a byte with <DISK_LOCKED_BIT> and the other bits, and the number of blocks in three bytes.
    ;; Also: Device_Character (MACDCD)
    ABILITIES = 10
    ;; There, where the maker's own bytes start.
    MAKERS_BYTES = 18
    ;; How many bytes a message has here: the rest goes on in the caller's buffer.
    SIZE = 26
.endenum

;; What a hard disk is told to do.
.enum DiskCommand
    ;; Read blocks.
    READ = 0
    ;; Write blocks.
    WRITE = 1
    ;; Write blocks and check them.
    WRITE_AND_CHECK = 2
    ;; Say what kind of hard disk it is.
    GET_STATE = 3
    ;; Format the disk.
    FORMAT = $19
    ;; Check that the disk can be read.
    VERIFY = $1A
.endenum

;; Why a message didn't get through.
.enum HardDiskError
    ;; The hard disk was ready before it was told that a message comes, or never got ready.
    READY_EARLY = $10
    NOT_READY = $11
    ;; It didn't say at the end of a message that it has it.
    NO_END = $13
    ;; It has no answer, or the answer doesn't start, or stops in the middle, or doesn't go on after an interrupt.
    NO_ANSWER_READY = $20
    NO_START = $21
    STOPPED = $22
    NOT_RESUMED = $24
    ;; The answer doesn't end where it should, or its sum is wrong.
    TOO_LONG = $25
    BAD_SUM = $26
    ;; It is the answer to another command, or for another block.
    OTHER_COMMAND = $30
    OTHER_BLOCK = $31
    ;; The hard disk took too long.
    TOO_LATE = $40
.endenum

;; Of <DiskVariable::HARD_DISK_ERROR> as a long, set for <HardDiskError::TOO_LATE>.
TOO_LATE_BIT = 30

;; What <DiskVariable::ERROR_KIND> says: the hard disk's status has an error, or the message didn't get through.
STATUS_FAILED = 1
TRANSFER_FAILED = 2

;; Of <DiskVariable::RETRIED>, for a command that isn't a read or a write: the hard disk has been reset, and the command
;; was sent again after it took too long.
RESET_BIT = 0
ANSWER_BIT = 1

;; Of <DiskMessage::ABILITIES>.
DISK_HAS_ICON_BIT = 2
DISK_LOCKED_BIT = 3
DISK_EJECTS_BIT = 4

;; Set in <DiskMessage::COMMAND> for the messages of a write after the first.
MORE_BIT = 6
MORE = 1 << MORE_BIT

;; A command without what else its byte has.
COMMAND_MASK = $3F

;; What an answer's command has more than the command.
ANSWERED = $80

;; As a long from <DiskMessage::STATUS> on, set if the command has failed, and the status that also says so.
FAILED_BIT = 24
FAILED_STATUS = $0A

;; The byte before a message.
SYNC_MARK = $AA

;; The bit that every byte on the line has set.
WIRE_BIT = $80

;; The first byte on the line for <DiskMessage::COMMAND> $7F: the hard disk didn't understand the message. It has one
;; group.
NOT_UNDERSTOOD = $BF

;; How many bytes a group carries.
GROUP_BYTES = 7

;; How many bytes a block's tags have here. The first <TAG_BYTES> are as on a disk.
LONG_TAG_BYTES = 20

;; How many bytes come after <DiskMessage::SIZE> in the answer to <DiskCommand::GET_STATE>.
STATE_BYTES = DiskVariable::SIZE - DiskVariable::MAKERS_BYTES

;; How often a read or a write is tried again after errors, at most: the last time after a reset.
HARD_DISK_TRIES = 3

;; How often the driver looks at once whether a hard disk is ready, less 1.
QUICK_LOOKS = 100

;; How often it looks in vain, for some 8 bytes together, before it gives up, less 1.
BYTE_LOOKS = 80

;; How often it looks for a hard disk to get ready, in 65,536s.
READY_TRIES = 20

;; The SCC's register with the interrupts that are waiting, of both channels.
SCC_PENDING = 3

;; In <SendMessage>'s count of the groups, set while the SCC has an interrupt.
STOP_BIT = 31

;; The count for a short wait while a hard disk stops.
STOP_WAIT = 16

;; How long the driver waits, in tenths of a millisecond: when it goes to another drive, while it resets a hard disk,
;; and after that.
CHANGE_TIME = 10
RESET_TIME = 1000
RESTART_TIME = 20000

;; Reads or writes a hard disk's blocks, with a command for every 255 of them. A read that only compares isn't done, and
;; counts as right.
;; In: a1 = <DiskVariables>, d1 = the drive's record in them, a word
.proc TransferHardDisk
    andi #LET_INTERRUPTS,sr
    move.w [DiskVariable::LAST_DRIVE,a1],d0
    cmp.w [DiskVariable::DRIVE,a1],d0
    beq Selected
    moveq #CHANGE_TIME,d0
    bsr.w StartWait
    Selected:
    movea.l [IwmAddress].w,a0
    tst.b [a0]
    tst.b [Iwm::CA2_OFF,a0]
    cmpi.b #DISK_USED,[DriveRecord::DISK,a1,d1.w]
    bge Known

    ; It is used for the first time: asks what it is.
    lea [StateKnown,pc],a0
    move.l a0,[DiskVariable::AFTER_STATE,a1]
    bra.w GetDiskState
    StateKnown:
    bne.w End
    .if SE_ROM
    bsr.w PointToDrive::ByNumber
    .else
    bsr.w PointToDrive
    .endif
    move.b #DISK_FIXED,[DriveRecord::DISK,a1,d1.w]
    move.l [DiskVariable::MESSAGE + DiskMessage::KIND,a1],[DriveRecord::KIND,a1,d1.w]
    move.l [DiskVariable::MESSAGE + DiskMessage::ABILITIES,a1],d0
    swap d0
    move.l d0,[DriveRecord::BLOCKS_LOW,a1,d1.w]
    clr.b [DriveRecord::BLOCKS_HIGH,a1,d1.w]
    lsr.w #8,d0
    move.b d0,[DriveRecord::ABILITIES,a1,d1.w]
    btst #DISK_LOCKED_BIT,d0
    sne [DriveRecord::PROTECTED,a1,d1.w]
    btst #DISK_EJECTS_BIT,d0
    beq Known
    move.b #DISK_USED,[DriveRecord::DISK,a1,d1.w]

    ; D5 is the block, A4 the data, A5 the tags or 0, and D3 the number of bytes, which must be of whole blocks.
    Known:
    movea.l [a1],a2
    move.l [DeviceEntry::POSITION,a2],d5
    moveq #DISK_BLOCK_SHIFT,d1
    lsr.l d1,d5
    movea.l [DeviceEntry::FIRST_REQUEST,a2],a0
    movea.l [DiskVariable::TAG_BUFFER,a1],a5
    movea.l [IoParam::BUFFER,a0],a4
    move.l [IoParam::COUNT,a0],d3
    moveq #ERROR_PARAMETERS,d0
    andi.w #DISK_BLOCK_BYTES - 1,d3
    bne.w End
    move.l [IoParam::COUNT,a0],d3
    tst.b [ComparingRead].w
    beq SetCommand
    bsr.w CheckReading
    bne SetCommand
    move.l d3,[IoParam::ACTUAL,a0]
    add.l d3,[DeviceEntry::POSITION,a2]
    moveq #0,d0
    bra.w End
    SetCommand:
    move.b [DiskVariable::CALL + 1,a1],[DiskVariable::MESSAGE + DiskMessage::COMMAND,a1]
    subq.b #READ_CALL,[DiskVariable::MESSAGE + DiskMessage::COMMAND,a1]

    ; Up to 255 blocks. D3 has their number in both words.
    NextCommand:
    moveq #DISK_BLOCK_SHIFT,d1
    lsr.l d1,d3
    moveq #0,d0
    subq.b #1,d0
    cmp.l d0,d3
    blt CountRight
    move.l d0,d3
    CountRight:
    move.w d3,d2
    swap d3
    move.w d2,d3
    move.b #HARD_DISK_TRIES,[DiskVariable::RECALIBRATIONS_LEFT,a1]
    clr.b [DiskVariable::RETRIED,a1]
    Send:
    bsr.w PrepareTransfer
    bsr.w StartCommand
    bne Failed
    NextAnswer:
    bsr.w WaitForHardDisk
    bpl Answered
    move.b #TRANSFER_FAILED,[DiskVariable::ERROR_KIND,a1]
    clr.l [DiskVariable::HARD_DISK_ERROR,a1]
    move.b #HardDiskError::TOO_LATE,[DiskVariable::HARD_DISK_ERROR,a1]
    bra Failed
    Answered:
    bsr.w ReceiveAnswer
    beq NextAnswer

    ; D4 is how many blocks went well. In the Macintosh Plus, after an error <ReceiveAnswer> leaves D3 one higher
    ; than what is left of them, so the next try asks for a block too many.
    add.l d4,d5
    tst.w d0
    beq CommandDone
    Failed:
    subq.b #1,[DiskVariable::RECALIBRATIONS_LEFT,a1]
    blt GiveUp
    beq Reset
    cmpi.b #TRANSFER_FAILED,[DiskVariable::ERROR_KIND,a1]
    bne TryAgain
    btst #TOO_LATE_BIT,[DiskVariable::HARD_DISK_ERROR,a1]
    bne TryAgain
    tst.b [DiskVariable::RETRIED,a1]
    beq Reset
    clr.b [DiskVariable::RECALIBRATIONS_LEFT,a1]
    Reset:
    bsr.w ResetDisk
    bne GiveUp
    st [DiskVariable::RETRIED,a1]
    TryAgain:
    bra Send
    GiveUp:
    moveq #ERROR_READ,d0
    cmpi.b #READ_CALL,[DiskVariable::CALL + 1,a1]
    beq ErrorKnown
    moveq #ERROR_WRITE,d0
    ErrorKnown:
    bra End
    CommandDone:
    moveq #DISK_BLOCK_SHIFT,d1
    clr.w d3
    swap d3
    cmpi.b #READ_CALL,[DiskVariable::CALL + 1,a1]
    beq CountBytes
    add.l d3,[BufTgFFlg].w ; The flags and the number are a long: this counts the number.
    CountBytes:
    lsl.l d1,d3
    movea.l [a1],a3
    add.l d3,[DeviceEntry::POSITION,a3]
    movea.l [DeviceEntry::FIRST_REQUEST,a3],a0
    add.l d3,[IoParam::ACTUAL,a0]
    move.l [IoParam::COUNT,a0],d3
    sub.l [IoParam::ACTUAL,a0],d3
    bgt.w NextCommand
    moveq #0,d0

    ;; Turns the drive off and ends the request.
    ;; In: d0 = the result, a word
    End:
    movea.l [IwmAddress].w,a0
    tst.b [Iwm::MOTOR_OFF,a0]
    andi #LET_INTERRUPTS,sr
    bra.w EndDiskCall::End
.endproc

;; Waits until the hard disk is ready to answer: <DiskVariable::POLLS_LEFT> times <DiskVariable::POLL_TIME>.
;; In: a0 = the IWM, a1 = <DiskVariables>
;; Out: negative = clear if it is ready, a0 = the IWM, a1 = <DiskVariables>, d0-d2, a2-a3 = changed
.proc WaitForHardDisk
    movea.l [a7]+,a3
    LookAgain:
    moveq #QUICK_LOOKS,d0
    Look:
    tst.b [Iwm::Q6_ON,a0]
    tst.b [Iwm::Q7_OFF,a0]
    dbpl d0,Look
    bpl Done
    subq.w #1,[DiskVariable::POLLS_LEFT,a1]
    bmi Done
    move.w [DiskVariable::POLL_TIME,a1],d0
    bsr.w StartWait
    bra LookAgain
    Done:
    jmp [a3]
.endproc

;; Makes the message for a read or a write, and sets how long to wait for the answer: up to 10 seconds.
;; In: a1 = <DiskVariables>, d3 = how many blocks, a byte, d5 = the first one, DiskMessage::COMMAND = the command
;; Out: d6 = how many bytes of the caller's go into a message, d7 = how many come in an answer: 512 and 0 for a write, 0
;;   and 512 for a read, d0 = changed
;; Keeps: d1-d5, a0-a7
.proc PrepareTransfer
    move.l d5,d0
    lsl.l #8,d0
    move.l d0,[DiskVariable::MESSAGE + DiskMessage::BLOCK,a1]
    move.b d3,[DiskVariable::MESSAGE + DiskMessage::COUNT,a1]
    move.w #10,[DiskVariable::POLL_TIME,a1]
    move.w #10000,[DiskVariable::POLLS_LEFT,a1]
    move.l #DISK_BLOCK_BYTES,d6
    moveq #0,d7
    .if SE_ROM
    andi.b #COMMAND_MASK,[DiskVariable::MESSAGE + DiskMessage::COMMAND,a1]
    .endif
    .if FDHD_ROM = 0
    tst.b [DiskVariable::MESSAGE + DiskMessage::COMMAND,a1]
    .endif
    bne Counted
    exg d6,d7
    Counted:
    .if SE_ROM = 0
    andi.b #COMMAND_MASK,[DiskVariable::MESSAGE + DiskMessage::COMMAND,a1]
    .endif
    rts
.endproc

;; Goes to <SendCommandToDisk> through <SendToDiskVector>.
.proc StartCommand
    move.l [SendToDiskVector].w,-[a7]
    rts
.endproc

;; Sends a command to a hard disk, and with a write, the first block.
;; In: a1 = <DiskVariables>, d3 = how many blocks, a byte, d6 = how many bytes of the caller's go with it, d7 = how many
;;   come in an answer, a4 = the caller's data, a5 = the caller's tags, or 0, DiskVariable::MESSAGE = the command
;; Out: d0 = 0, or 1 for an error, zero = set for 0, d1 = the command, a byte, d2 = <TRANSFER_FAILED> after an error,
;;   d4 = 0, d6-d7 = the groups of a message and of an answer, less 1, and in the high words, how many bytes the last
;;   one has, a0 = the IWM, a3 = its data register, a5 = after the tags, for a write
.proc SendCommandToDisk
    movea.l [IwmAddress].w,a0
    lea [Iwm::Q6_OFF,a0],a3
    move.l d6,[DiskVariable::BUFFER_BYTES,a1]
    add.l d7,[DiskVariable::BUFFER_BYTES,a1]
    move.b [DiskVariable::MESSAGE + DiskMessage::COMMAND,a1],d1
    cmpi.b #DiskCommand::GET_STATE,d1
    bge CountGroups
    tst.b d1
    bne Write
    addi.w #LONG_TAG_BYTES,d7
    bra CountGroups
    Write:
    addi.w #LONG_TAG_BYTES,d6
    move.l a5,d0
    bne CountGroups

    ; Without a buffer for tags, those in low memory go with the block.
    adda.w #DiskVariable::MESSAGE + DiskMessage::TAGS,a1
    move.l [BufTgFNum].w,[a1]+
    move.l [BufTgFFlg].w,[a1]+
    move.l [BufTgDate].w,[a1]+
    move.l [TagFileType].w,[a1]+
    move.l [TagDirectory].w,[a1]+
    movea.l [DiskVariables].w,a1
    CountGroups:
    addq.w #GROUP_BYTES - 1,d6
    divu #GROUP_BYTES,d6
    andi.w #$7F,d6
    addq.w #GROUP_BYTES - 1,d7
    divu #GROUP_BYTES,d7
    andi.w #$7F,d7
    moveq #0,d4
    bra AddTags

    ;; Goes on after a block: with a write, sends the next one.
    ;; In: a1 = <DiskVariables>, d1 = the command, a byte, d3-d7, a4-a5 = as <ReceiveAnswer> has them
    NextBlock:
    tst.b d1
    beq Sent
    ori.b #MORE,[DiskVariable::MESSAGE + DiskMessage::COMMAND,a1]
    move.b d3,[DiskVariable::MESSAGE + DiskMessage::COUNT,a1]
    addq.l #1,[DiskVariable::MESSAGE + DiskMessage::TAGS + 4,a1] ; the tags' block number
    move.w #7,[DiskVariable::POLL_TIME,a1]
    move.w #10000,[DiskVariable::POLLS_LEFT,a1]
    AddTags:
    cmpi.b #DiskCommand::GET_STATE,d1
    bge SendIt
    tst.b d1
    beq SendIt
    move.l a5,d0
    beq SendIt
    adda.w #DiskVariable::MESSAGE + DiskMessage::TAGS,a1
    move.l [a5]+,[a1]+
    move.l [a5]+,[a1]+
    move.l [a5]+,[a1]+
    movea.l [DiskVariables].w,a1
    SendIt:
    bsr.w SendMessage
    bne.w ReceiveAnswer::TransferFailed
    Sent:
    rts
.endproc

;; Takes a hard disk's answer, and after one for a block of a write, sends the next block.
;; In: a1 = <DiskVariables>, d3 = how many blocks are left, a byte, d4, d6-d7, a4-a5 = as <SendCommandToDisk> leaves
;;   them
;; Out: d0 = 0 at the end, 1 for an error, else changed, zero = set if there are more blocks to come, d3 = 1 more than
;;   what is left at the end or after an error, a word, or in the Macintosh SE what is left, d4 = 1 more for a block
;;   that went well, a4-a5 = after its data and tags, DiskVariable::HARD_DISK_ERROR = the error,
;;   DiskVariable::ERROR_KIND = its kind
.proc ReceiveAnswer
    movea.l [IwmAddress].w,a0
    lea [Iwm::Q6_OFF,a0],a3
    move.b [DiskVariable::MESSAGE + DiskMessage::COMMAND,a1],d1
    andi.b #COMMAND_MASK,d1
    bsr.w ReceiveMessage
    bne.w TransferFailed

    ; Is it the answer to the command, and for the right block?
    move.l [DiskVariable::MESSAGE,a1],d0
    move.b #HardDiskError::OTHER_COMMAND,d0
    subi.b #ANSWERED,[DiskVariable::MESSAGE + DiskMessage::COMMAND,a1]
    cmp.b [DiskVariable::MESSAGE + DiskMessage::COMMAND,a1],d1
    bne TransferFailed
    cmpi.b #DiskCommand::GET_STATE,d1
    bge CheckStatus
    move.b #HardDiskError::OTHER_BLOCK,d0
    cmp.b [DiskVariable::MESSAGE + DiskMessage::COUNT,a1],d3
    beq RightBlock
    swap d0
    move.b d3,d0
    swap d0
    ror.l #8,d0
    move.b [DiskVariable::MESSAGE + DiskMessage::COUNT,a1],d0
    rol.l #8,d0
    bra TransferFailed
    RightBlock:
    tst.b d1
    bne CheckStatus
    move.l a5,d0
    beq KeepTags

    ; A read's tags, for the caller and for low memory.
    adda.w #DiskVariable::MESSAGE + DiskMessage::TAGS,a1
    move.l [a1]+,[a5]+
    move.l [a1]+,[a5]+
    move.l [a1]+,[a5]+
    movea.l [DiskVariables].w,a1
    KeepTags:
    adda.w #DiskVariable::MESSAGE + DiskMessage::TAGS,a1
    move.l [a1]+,[BufTgFNum].w
    move.l [a1]+,[BufTgFFlg].w
    move.l [a1]+,[BufTgDate].w
    move.l [a1]+,[TagFileType].w
    move.l [a1]+,[TagDirectory].w
    movea.l [DiskVariables].w,a1
    CheckStatus:
    moveq #STATUS_FAILED,d2
    move.l [DiskVariable::MESSAGE + DiskMessage::STATUS,a1],d0
    btst #FAILED_BIT,d0
    bne Failed
    cmpi.b #FAILED_STATUS,[DiskVariable::MESSAGE + DiskMessage::STATUS,a1]
    beq Failed
    adda.l [DiskVariable::BUFFER_BYTES,a1],a4
    addq.l #1,d4
    subq.b #1,d3
    bne.w SendCommandToDisk::NextBlock
    moveq #0,d0

    ; Not zero, whatever D3 is now: this is the last answer.
    End:
    .if SE_ROM = 0
    addq.w #1,d3
    .endif
    andi #~4 & $FFFF,sr
    rts

    ;; Ends a transfer that didn't get through.
    ;; In: d0 = one of <HardDiskError> in the lowest byte, and other bytes above it, d3 = how many blocks are left, a
    ;;   word
    TransferFailed:
    moveq #TRANSFER_FAILED,d2
    ror.l #8,d0
    Failed:
    move.l d0,[DiskVariable::HARD_DISK_ERROR,a1]
    move.b d2,[DiskVariable::ERROR_KIND,a1]
    moveq #1,d0
    bra End
.endproc

;; Receives a message. Its first <DiskMessage::SIZE> bytes go to <DiskVariable::MESSAGE>, and the others to the caller's
;; buffer. Interrupts are off, but after each group the routine looks if the SCC has one, and then has the hard disk
;; stop for it.
;; In: a0 = the IWM, a1 = <DiskVariables>, a3 = the IWM's data register, a4 = the buffer, d7 = the groups, less 1, and
;;   in the high word, how many bytes the last one has besides the sum
;; Out: d0 = 0, or one of <HardDiskError>, a byte, zero = set for 0
;; Keeps: d1-d7, a0-a6
.proc ReceiveMessage
    move sr,-[a7]
    movem.l d1-d7/a1/a4-a6,-[a7]
    adda.w #DiskVariable::MESSAGE,a1
    moveq #0,d5
    tst.b [Iwm::Q6_ON,a0]
    moveq #HardDiskError::NO_ANSWER_READY,d0
    tst.b [Iwm::Q7_OFF,a0]
    bmi.w Done
    movem.l [SCCRd].w,a5-a6
    addq.w #SCC_CHANNEL_A,a5
    addq.w #SCC_CHANNEL_A,a6
    ori #INTERRUPT_MASK,sr

    ; First CA0 goes on and then CA1 off, so that the bytes come.
    tst.b [Iwm::CA0_ON,a0]
    tst.b [Iwm::CA1_OFF,a0]
    tst.b [a3]
    moveq #HardDiskError::NO_START,d0
    moveq #1 + FDHD_ROM * 1,d6
    swap d6
    WaitMark:
    subq.l #1,d6
    beq.w Done
    cmpi.b #SYNC_MARK,[a3]
    bne WaitMark
    move.w #BYTE_LOOKS,d6

    ; The first group: D1 to D3 get two bytes each, D4 one and the byte with the lowest bits.
    WaitGroup:
    move.b [a3],d1
    dbmi d6,WaitGroup
    bpl Stopped
    cmpi.b #NOT_UNDERSTOOD,d1
    bne FirstByte
    moveq #GROUP_BYTES - 1,d7
    swap d7
    FirstByte:
    swap d1
    LookByte2:
    move.b [a3],d1
    dbmi d6,LookByte2
    bpl Stopped
    swap d1
    LookByte3:
    move.b [a3],d2
    dbmi d6,LookByte3
    bpl Stopped
    swap d2
    LookByte4:
    move.b [a3],d2
    dbmi d6,LookByte4
    bpl Stopped
    swap d2
    LookByte5:
    move.b [a3],d3
    dbmi d6,LookByte5
    bpl Stopped
    swap d3
    LookByte6:
    move.b [a3],d3
    dbmi d6,LookByte6
    bpl Stopped
    swap d3
    LookByte7:
    move.b [a3],d4
    dbmi d6,LookByte7
    bpl Stopped
    swap d4
    LookBits:
    move.b [a3],d4
    dbmi d6,LookBits
    bpl Stopped
    dbf d7,NextGroups
    bra.w LastGroup
    Stopped:
    moveq #HardDiskError::STOPPED,d0
    bra.w Done
    NextGroups:
    moveq #DiskMessage::SIZE / GROUP_BYTES,d6
    swap d6
    move.w #BYTE_LOOKS,d6

    ; Puts a group's bytes together and in memory, while the next group comes. D5 is the sum.
    NextGroup:
    lsr.b #1,d4
    addx.b d1,d1
    add.b d1,d5
    move.b d1,[a1]+
    NextByte1:
    move.b [a3],d1
    dbmi d6,NextByte1
    bpl Stopped
    swap d1

    ; Has the SCC an interrupt? The first access chooses the register, and the second one reads it.
    move.b #SCC_PENDING,[a6]
    lsr.b #1,d4
    addx.b d1,d1
    add.b d1,d5
    move.b d1,[a1]+
    NextByte2:
    move.b [a3],d1
    dbmi d6,NextByte2
    bpl Stopped
    swap d1
    tst.w d7
    beq SetPending
    tst.b [a5]
    SetPending:
    sne d0
    lsr.b #1,d4
    addx.b d2,d2
    add.b d2,d5
    move.b d2,[a1]+
    NextByte3:
    move.b [a3],d2
    dbmi d6,NextByte3
    bpl Stopped
    swap d2
    lsr.b #1,d4
    addx.b d2,d2
    add.b d2,d5
    move.b d2,[a1]+
    NextByte4:
    move.b [a3],d2
    dbmi d6,NextByte4
    bpl Stopped
    swap d2
    tst.b d0
    beq NotStopped ; CA0 off has the hard disk stop after this group.
    tst.b [a0]
    NotStopped:
    lsr.b #1,d4
    addx.b d3,d3
    add.b d3,d5
    move.b d3,[a1]+
    NextByte5:
    move.b [a3],d3
    dbmi d6,NextByte5
    CheckStopped:
    bpl Stopped
    swap d3

    ; After the first 26 bytes the rest goes to the buffer.
    swap d6
    dbf d6,SamePlace
    movea.l a4,a1
    SamePlace:
    swap d6
    lsr.b #1,d4
    addx.b d3,d3
    add.b d3,d5
    move.b d3,[a1]+
    NextByte6:
    move.b [a3],d3
    dbmi d6,NextByte6
    bpl CheckStopped
    swap d3
    lsr.b #1,d4
    swap d4
    addx.b d4,d4
    add.b d4,d5
    move.b d4,[a1]+
    NextByte7:
    move.b [a3],d4
    dbmi d6,NextByte7
    bpl CheckStopped
    swap d4
    move.w #BYTE_LOOKS,d6
    NextBits:
    move.b [a3],d4
    dbmi d6,NextBits
    bpl CheckStopped
    tst.b d0
    dbne d7,NextGroup
    beq LastGroup

    ; Lets the interrupt through. The group that has just come is still good.
    tst.b [a5]
    andi #LET_INTERRUPTS,sr
    subq.w #1,d7
    moveq #STOP_WAIT,d0
    WaitForStop:
    dbf d0,WaitForStop
    ori #INTERRUPT_MASK,sr

    ; CA0 on again: the hard disk sends the mark and the next group.
    tst.b [Iwm::CA0_ON,a0]
    tst.b [a3]
    clr.w d0
    WaitMarkAgain:
    subq.w #1,d0
    beq NotResumed
    cmpi.b #SYNC_MARK,[a3]
    bne WaitMarkAgain
    bra.w NextGroup
    NotResumed:
    moveq #HardDiskError::NOT_RESUMED,d0
    bra Done

    ; The last group: only as many bytes as the message has yet, but all go into the sum.
    LastGroup:
    swap d7
    lsr.b #1,d4
    addx.b d1,d1
    add.b d1,d5
    subq.w #1,d7
    bmi Byte2
    move.b d1,[a1]+
    Byte2:
    swap d1
    lsr.b #1,d4
    addx.b d1,d1
    add.b d1,d5
    subq.w #1,d7
    bmi Byte3
    move.b d1,[a1]+
    Byte3:
    lsr.b #1,d4
    addx.b d2,d2
    add.b d2,d5
    subq.w #1,d7
    bmi Byte4
    move.b d2,[a1]+
    Byte4:
    swap d2
    lsr.b #1,d4
    addx.b d2,d2
    add.b d2,d5
    subq.w #1,d7
    bmi Byte5
    move.b d2,[a1]+
    Byte5:
    lsr.b #1,d4
    addx.b d3,d3
    add.b d3,d5
    subq.w #1,d7
    bmi Byte6
    move.b d3,[a1]+
    Byte6:
    swap d3
    lsr.b #1,d4
    addx.b d3,d3
    add.b d3,d5
    subq.w #1,d7
    bmi Byte7
    move.b d3,[a1]+
    Byte7:
    lsr.b #1,d4
    swap d4
    addx.b d4,d4
    add.b d4,d5
    tst.b [Iwm::CA1_ON,a0]
    tst.b [Iwm::Q6_ON,a0]
    moveq #HardDiskError::TOO_LONG,d0
    tst.b [Iwm::Q7_OFF,a0]
    bpl Done
    move.b d5,d0
    beq Done
    moveq #HardDiskError::BAD_SUM,d0
    Done:
    tst.b [a5]
    tst.b [Iwm::CA1_ON,a0]
    tst.b [a0]
    movem.l [a7]+,d1-d7/a1/a4-a6
    move [a7]+,sr
    .if FDHD_ROM
    tst.w d0
    .else
    tst.b d0
    .endif
    rts
.endproc

;; Sends a message: its first <DiskMessage::SIZE> bytes, or all of one without data, from <DiskVariable::MESSAGE>, and
;; the others from the caller's buffer. It stops for the SCC's interrupts as <ReceiveMessage> does.
;; In: a0 = the IWM, a1 = <DiskVariables>, a3 = the IWM's data register, a4 = the buffer, d1 = the command, a byte,
;;   d6 = the groups, less 1, a word, d7 = those of the answer, a word
;; Out: d0 = 0, or one of <HardDiskError>, a byte, zero = set for 0
;; Keeps: d1-d7, a0-a6
.proc SendMessage
    move sr,-[a7]
    movem.l d1-d7/a1/a4-a6,-[a7]
    adda.w #DiskVariable::MESSAGE,a1
    movem.l [SCCRd].w,a5-a6
    addq.w #SCC_CHANNEL_A,a5
    addq.w #SCC_CHANNEL_A,a6

    ; D6 gets both numbers of groups, and D4 the command in its high word.
    move.b d1,d4
    swap d4
    swap d6
    move.w d7,d6
    swap d6
    moveq #0,d5

    ; The first six bytes, with bit 7 set and without their lowest bits, which go into D4.
    st d4
    move.b [a1]+,d1
    add.b d1,d5
    roxr.b #1,d1
    ori.b #WIRE_BIT,d1
    roxr.b #1,d4
    swap d1
    move.b [a1]+,d1
    add.b d1,d5
    roxr.b #1,d1
    ori.b #WIRE_BIT,d1
    roxr.b #1,d4
    swap d1
    move.b [a1]+,d2
    add.b d2,d5
    roxr.b #1,d2
    ori.b #WIRE_BIT,d2
    roxr.b #1,d4
    swap d2
    move.b [a1]+,d2
    add.b d2,d5
    roxr.b #1,d2
    ori.b #WIRE_BIT,d2
    roxr.b #1,d4
    swap d2
    move.b [a1]+,d3
    add.b d3,d5
    roxr.b #1,d3
    ori.b #WIRE_BIT,d3
    roxr.b #1,d4
    swap d3
    move.b [a1]+,d3
    add.b d3,d5
    roxr.b #1,d3
    ori.b #WIRE_BIT,d3
    roxr.b #1,d4
    swap d3
    swap d4
    tst.b [Iwm::Q6_ON,a0]
    moveq #HardDiskError::READY_EARLY,d0
    tst.b [Iwm::Q7_OFF,a0]
    bpl.w Done

    ; CA0 on: the hard disk is to get ready.
    tst.b [Iwm::CA0_ON,a0]
    moveq #HardDiskError::NOT_READY,d0
    moveq #READY_TRIES,d7
    swap d7
    WaitReady:
    subq.l #1,d7
    beq.w Done
    tst.b [Iwm::Q7_OFF,a0]
    bmi WaitReady

    ; CA1 off, for the bytes. From here on A0 is the IWM's register to write to.
    tst.b [Iwm::CA1_OFF,a0]
    lea [Iwm::Q6_ON,a0],a0
    ori #INTERRUPT_MASK,sr
    moveq #2,d7
    cmpi.b #DiskCommand::GET_STATE + 1,d4
    blt Settle
    moveq #-1,d7
    movea.l a4,a1
    Settle:
    moveq #4 + FDHD_ROM * 12,d0
    WaitABit:
    dbf d0,WaitABit
    move.l d6,d0
    addi.l #$810081,d0 ; one more, and bit 7
    move.b #SYNC_MARK,[Iwm::Q7_ON - Iwm::Q6_ON,a0]
    WaitCount1:
    tst.b [a3]
    bpl WaitCount1
    move.b d0,[a0]
    swap d0
    WaitCount2:
    tst.b [a3]
    bpl WaitCount2
    move.b d0,[a0]
    moveq #-$80,d0
    bra.w CountGroup

    ; The group's seventh byte, and the one with the lowest bits, which goes first.
    NextGroup:
    move.b [a1]+,d4
    add.b d4,d5
    roxr.b #1,d4
    or.b d0,d4
    swap d4
    roxr.b #2,d4
    WaitBits:
    tst.b [a3]
    bpl WaitBits
    move.b d4,[a0]
    st d4
    move.b #SCC_PENDING,[a6]
    WaitByte1:
    tst.b [a3]
    bpl WaitByte1
    move.b d1,[a0]
    move.b [a1]+,d1
    add.b d1,d5
    roxr.b #1,d1
    or.b d0,d1
    roxr.b #1,d4
    swap d1
    tst.b [a5]
    beq WaitByte2
    bset #STOP_BIT,d6
    WaitByte2:
    tst.b [a3]
    bpl WaitByte2
    move.b d1,[a0]
    move.b [a1]+,d1
    add.b d1,d5
    roxr.b #1,d1
    or.b d0,d1
    roxr.b #1,d4
    swap d1
    tst.w d6 ; There is no stop before the last group.
    bne WaitByte3
    bclr #STOP_BIT,d6
    WaitByte3:
    tst.b [a3]
    bpl WaitByte3
    move.b d2,[a0]
    move.b [a1]+,d2
    add.b d2,d5
    roxr.b #1,d2
    or.b d0,d2
    roxr.b #1,d4
    swap d2
    btst #STOP_BIT,d6
    beq WaitByte4
    tst.b [Iwm::CA0_OFF - Iwm::Q6_ON,a0]
    WaitByte4:
    tst.b [a3]
    bpl WaitByte4
    move.b d2,[a0]
    move.b [a1]+,d2
    add.b d2,d5
    roxr.b #1,d2
    or.b d0,d2
    roxr.b #1,d4
    swap d2
    WaitByte5:
    tst.b [a3]
    bpl WaitByte5
    move.b d3,[a0]
    move.b [a1]+,d3
    add.b d3,d5
    roxr.b #1,d3
    or.b d0,d3
    roxr.b #1,d4
    swap d3
    dbf d7,WaitByte6
    movea.l a4,a1
    WaitByte6:
    tst.b [a3]
    bpl WaitByte6
    move.b d3,[a0]
    move.b [a1]+,d3
    add.b d3,d5
    roxr.b #1,d3
    or.b d0,d3
    roxr.b #1,d4
    swap d3
    swap d4
    WaitByte7:
    tst.b [a3]
    bpl WaitByte7
    move.b d4,[a0]
    bclr #STOP_BIT,d6
    bne Stop
    CountGroup:
    dbf d6,NextGroup
    bra LastGroup

    ; A byte more, so that the group's last one is out, and then the interrupt.
    Stop:
    clr.b d0
    WaitOut:
    tst.b [a3]
    bpl WaitOut
    move.b d0,[a0]
    andi #LET_INTERRUPTS,sr
    move.w #STOP_WAIT,d0
    WaitForStop:
    dbf d0,WaitForStop
    subq.w #1,d6

    ; The IWM is written to again when Q7 goes on with the mark.
    tst.b [Iwm::Q7_OFF - Iwm::Q6_ON,a0]
    tst.b [Iwm::Q6_OFF - Iwm::Q6_ON,a0]
    tst.b [a0]
    tst.b [Iwm::CA0_ON - Iwm::Q6_ON,a0]
    move.w #STOP_WAIT,d0
    WaitForStart:
    dbf d0,WaitForStart
    moveq #-$80,d0
    ori #INTERRUPT_MASK,sr
    move.b #SYNC_MARK,[Iwm::Q7_ON - Iwm::Q6_ON,a0]
    bra.w NextGroup

    ; The last group, with the sum.
    LastGroup:
    neg.b d5
    roxr.b #1,d5
    or.b d0,d5
    swap d4
    roxr.b #2,d4
    WaitLastBits:
    tst.b [a3]
    bpl WaitLastBits
    move.b d4,[a0]
    WaitLast1:
    tst.b [a3]
    bpl WaitLast1
    move.b d1,[a0]
    swap d1
    WaitLast2:
    tst.b [a3]
    bpl WaitLast2
    move.b d1,[a0]
    WaitLast3:
    tst.b [a3]
    bpl WaitLast3
    move.b d2,[a0]
    swap d2
    WaitLast4:
    tst.b [a3]
    bpl WaitLast4
    move.b d2,[a0]
    WaitLast5:
    tst.b [a3]
    bpl WaitLast5
    move.b d3,[a0]
    swap d3
    WaitLast6:
    tst.b [a3]
    bpl WaitLast6
    move.b d3,[a0]
    WaitLast7:
    tst.b [a3]
    bpl WaitLast7
    move.b d5,[a0]
    WaitFill1:
    tst.b [a3]
    bpl WaitFill1
    moveq #0,d0
    move.b d0,[a0]
    WaitFill2:
    tst.b [a3]
    bpl WaitFill2
    move.b d0,[a0]

    ; CA1 on again: the hard disk says that it has the message.
    movea.l [IwmAddress].w,a0
    tst.b [Iwm::CA1_ON,a0]
    moveq #HardDiskError::NO_END,d0
    moveq #-1,d7
    WaitEnd:
    subq.w #1,d7
    beq Done
    tst.b [Iwm::Q7_OFF,a0]
    bpl WaitEnd
    moveq #0,d0
    Done:
    tst.b [Iwm::CA1_ON,a0]
    tst.b [a0]
    movem.l [a7]+,d1-d7/a1/a4-a6
    move [a7]+,sr
    .if FDHD_ROM
    tst.w d0
    .else
    tst.b d0
    .endif
    rts
.endproc

;; Goes to <ResetHardDisk> through <ResetDiskVector>.
.proc ResetDisk
    move.l [ResetDiskVector].w,-[a7]
    rts
.endproc

;; Resets a hard disk, and waits until it is ready: up to 18 seconds.
;; In: a1 = <DiskVariables>, in the Macintosh SE a0 = the IWM
;; Out: d0 = 0, or -1 if it doesn't get ready, zero = set for 0, a0 = the IWM, a1 = <DiskVariables>, d1-d2, a2-a3 =
;;   changed
.proc ResetHardDisk
    movea.l [a7]+,a3
    .if FDHD_ROM
    bsr.w ChooseDiskChip
    .elseif SE_ROM
    bsr.w SetIwmMode
    .endif
    bsr.w SelectDrive

    ; CA2 alone on, and then CA1 alone.
    tst.b [Iwm::CA2_ON,a0]
    tst.b [Iwm::CA1_OFF,a0]
    tst.b [a0]
    move.w #RESET_TIME,d0
    bsr.w StartWait
    tst.b [Iwm::CA1_ON,a0]
    tst.b [Iwm::CA2_OFF,a0]
    move.w #RESTART_TIME,d0
    bsr.w StartWait
    move.w #100,[DiskVariable::POLL_TIME,a1]
    move.w #1600,[DiskVariable::POLLS_LEFT,a1]
    LookAgain:
    bsr.w ReadDriveLine::Again
    bmi Ready
    subq.w #1,[DiskVariable::POLLS_LEFT,a1]
    bmi NotReady
    move.w [DiskVariable::POLL_TIME,a1],d0
    bsr.w StartWait
    bra LookAgain
    Ready:
    moveq #0,d0
    jmp [a3]
    NotReady:
    tst.b [Iwm::Q6_OFF,a0]
    moveq #-1,d0
    jmp [a3]
.endproc

;; Goes on after <GetDiskIcon>'s command: gives the icon's address in the request's first parameter.
;; In: d0 = the result, a word, zero = set for 0, a1 = <DiskVariables>
.proc IconRead
    bne Done
    lea [DiskVariable::ICON,a1],a2
    movea.l [a1],a0
    movea.l [DeviceEntry::FIRST_REQUEST,a0],a0
    move.l a2,[IoParam::CONTROL_PARAMETERS,a0]
    Done:
    bra.w TransferHardDisk::End
.endproc

;; The control call that gets a hard disk's icon, if it has one.
;; In: a1 = <DiskVariables>, d1 = the drive's record in them, a word, in the Macintosh SE FDHD d0 = 0, or an error to
;;   end with, a word, and zero = set for 0
.proc GetDiskIcon
    .if FDHD_ROM
    bne.w EndDiskCall::End
    .endif
    btst #DISK_HAS_ICON_BIT,[DriveRecord::ABILITIES,a1,d1.w]
    beq.w EndDiskCall::NoSuchCall
    lea [IconRead,pc],a0
    move.l a0,[DiskVariable::AFTER_STATE,a1]
.endproc

;; Asks a hard disk what it is, and goes on at <DiskVariable::AFTER_STATE>, with the result in D0 and zero set for 0.
;; The answer is in <DiskVariable::MESSAGE>, <DiskVariable::MAKERS_BYTES> and <DiskVariable::ICON>.
.proc GetDiskState
    moveq #DiskCommand::GET_STATE,d3
    bra FormatHardDisk::RunCommand
.endproc

;; The control call that has a hard disk check itself.
.proc VerifyHardDisk
    moveq #DiskCommand::VERIFY,d3
    bra FormatHardDisk::RunCommand
.endproc

;; The control call that has a hard disk format itself.
.proc FormatHardDisk
    moveq #DiskCommand::FORMAT,d3
    RunCommand:
    .if SE_ROM
    movea.l [IwmAddress].w,a0
    tst.b [Iwm::MOTOR_OFF,a0]
    .endif
    .if FDHD_ROM
    tst.b [DiskVariable::HAS_SWIM,a1]
    bpl ChipRight
    bsr.w ChooseDiskChip
    ChipRight:
    .endif
    bsr.w SelectDrive
    tst.b [a0]
    tst.b [Iwm::CA2_OFF,a0]
    clr.b [DiskVariable::RETRIED,a1]
    move.b d3,[DiskVariable::MESSAGE + DiskMessage::COMMAND,a1]
    TryAgain:
    movea.l [DiskVariables].w,a1
    andi.b #COMMAND_MASK,[DiskVariable::MESSAGE + DiskMessage::COMMAND,a1]
    suba.l a4,a4
    suba.l a5,a5
    moveq #1,d3
    moveq #0,d6

    ; Up to 180 seconds, or 10 for <DiskCommand::GET_STATE>.
    moveq #0,d7
    move.w #100,[DiskVariable::POLL_TIME,a1]
    move.w #18000,[DiskVariable::POLLS_LEFT,a1]
    cmpi.b #DiskCommand::GET_STATE,[DiskVariable::MESSAGE + DiskMessage::COMMAND,a1]
    bne Send
    move.l #STATE_BYTES,d7
    move.w #10,[DiskVariable::POLL_TIME,a1]
    move.w #10000,[DiskVariable::POLLS_LEFT,a1]
    lea [DiskVariable::MAKERS_BYTES,a1],a4
    Send:
    bsr.w StartCommand
    beq Sent

    ; An error that has <TRANSFER_FAILED> as its first byte, which none has: the kind of the error is in another
    ; variable.
    Failed:
    cmpi.b #TRANSFER_FAILED,[DiskVariable::HARD_DISK_ERROR,a1]
    beq Reset
    btst #TOO_LATE_BIT,[DiskVariable::HARD_DISK_ERROR,a1]
    beq Reset
    bset #ANSWER_BIT,[DiskVariable::RETRIED,a1]
    bne TryAgain
    Reset:
    bset #RESET_BIT,[DiskVariable::RETRIED,a1]
    bne GiveUp
    bsr.w ResetDisk
    bne GiveUp
    bra TryAgain
    Sent:
    bsr.w WaitForHardDisk
    bmi Failed
    bsr.w ReceiveAnswer
    tst.w d0
    bne Failed
    moveq #0,d0
    bra End
    GiveUp:
    moveq #ERROR_CONTROL,d0
    End:
    .if SE_ROM
    andi.b #COMMAND_MASK,[DiskVariable::MESSAGE + DiskMessage::COMMAND,a1]
    .endif
    cmpi.b #DiskCommand::GET_STATE,[DiskVariable::MESSAGE + DiskMessage::COMMAND,a1]
    .if FDHD_ROM
    bne.w TransferHardDisk::End
    .else
    beq GoOn
    bra.w TransferHardDisk::End
    GoOn:
    .endif
    movea.l [DiskVariable::AFTER_STATE,a1],a0
    tst.w d0
    jmp [a0]
.endproc
