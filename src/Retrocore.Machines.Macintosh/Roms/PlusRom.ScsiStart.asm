; retrocore: style=strict
;; Macintosh Plus ROM: the SCSI disks' drivers ($407D40-$407E57)
;;
;; A SCSI disk has its own driver. The disk's first block has a <DriverMap> that tells where, and the ROM loads the one
;; for the Macintosh Plus and starts it. *Inside Macintosh*, Volume IV (INSIDEMAC4), has the map and the SCSI Manager.

;; What the first block of a SCSI disk has, as offsets.
.enum DriverMap
    ;; <DRIVER_MAP_MARK>, a word.
    ;; Also: sbSig (INSIDEMAC4)
    MARK = 0
    ;; The bytes of a block: a word.
    ;; Also: sbBlkSize (INSIDEMAC4)
    BLOCK_BYTES = 2
    ;; A long that the driver gets in D7.
    ;; Also: sbData (INSIDEMAC4)
    DRIVER_DATA = 12
    ;; How many drivers there are: a word.
    ;; Also: sbDrvrCount (INSIDEMAC4)
    DRIVERS = 16
    ;; The first <DriverEntry>.
    ENTRIES = 18
.endenum

;; What a <DriverMap> has for each driver, as offsets.
.enum DriverEntry
    ;; The driver's first block.
    ;; Also: ddBlock (INSIDEMAC4)
    BLOCK = 0
    ;; How many blocks it has: a word.
    ;; Also: ddSize (INSIDEMAC4)
    BLOCKS = 4
    ;; Which computer it is for: a word, <PLUS_DRIVER>.
    ;; Also: ddType (INSIDEMAC4)
    COMPUTER = 6
.endenum

;; The bytes of a <DriverEntry>.
DRIVER_ENTRY_BYTES = 8

;; What <DriverMap::MARK> is.
DRIVER_MAP_MARK = $4552

;; Of <DriverEntry::COMPUTER>, the Macintosh Plus.
PLUS_DRIVER = 1

;; Where the disk has the partitions' map: the second block, which the driver gets.
PARTITION_BLOCK = 1

;; How much the ROM reads of each of the first two blocks.
MAP_BYTES = 256 + SE_ROM * $100

;; The highest number of a SCSI disk is 6, as the computer's own is 7.
LAST_SCSI_DISK = 6

;; The SCSI command to read blocks.
SCSI_READ = 8

;; The bytes of a SCSI command.
SCSI_COMMAND_BYTES = 6

;; Of a SCSI command, the bits of its second byte that are the block's highest ones.
SCSI_BLOCK_BITS = $1F

;; The ticks in which a command has to end.
SCSI_WAIT_TICKS = 60

;; The routines of <Traps::SCSIDispatch>.
.enum ScsiCall
    ;; Resets the bus.
    ;; Also: SCSIReset (INSIDEMAC4)
    RESET = 0
    ;; Takes the bus, if it is free.
    ;; Also: SCSIGet (INSIDEMAC4)
    TAKE = 1
    ;; Selects a disk.
    ;; Also: SCSISelect (INSIDEMAC4)
    SELECT = 2
    ;; Sends a command.
    ;; Also: SCSICmd (INSIDEMAC4)
    COMMAND = 3
    ;; Waits for the command's end, and gets its status and message.
    ;; Also: SCSIComplete (INSIDEMAC4)
    COMPLETE = 4
    ;; Reads, as instructions tell.
    ;; Also: SCSIRead (INSIDEMAC4)
    READ = 5
    ;; Writes, as instructions tell.
    ;; Also: SCSIWrite (INSIDEMAC4)
    WRITE = 6
    ;; Does nothing.
    INSTALL = 7
    ;; Reads, and waits only for the first byte of each instruction.
    ;; Also: SCSIRBlind (INSIDEMAC4)
    READ_BLIND = 8
    ;; Writes, and waits only for the first byte of each instruction.
    ;; Also: SCSIWBlind (INSIDEMAC4)
    WRITE_BLIND = 9
    ;; Is to get the chip's state and the bus's lines, but doesn't work.
    ;; Also: SCSIStat (INSIDEMAC4)
    STATUS = 10
.endenum

;; Loads and starts the driver of each SCSI disk that isn't in <StartedDisks> yet.
;; Keeps: d0-d7, a0-a7
.proc StartScsiDisks
    tst.b [HardwareFlags].w
    .if REVISION = 1
    beq Done
    .else
    bpl Done
    .endif
    movem.l d0-d7/a0-a6,-[a7]
    .if REVISION < 3
    clr.w -[a7] ; <ScsiCall::RESET>.
    Trap SCSIDispatch
    .else
    nop
    nop
    .endif
    moveq #LAST_SCSI_DISK,d5
    Next:
    btst d5,[StartedDisks].w
    bne Started
    bsr StartScsiDisk
    Started:
    subq.w #1,d5
    bge Next
    movem.l [a7]+,d0-d7/a0-a6
    Done:
    rts
.endproc

;; Loads and starts a SCSI disk's driver. The disk is noted in <StartedDisks> when it has one, even if that can't be
;; read.
;; In: d5 = the disk's number, a word
.proc StartScsiDisk
    suba.l #MAP_BYTES,a7
    movea.l a7,a2
    moveq #0,d3
    moveq #1,d2
    move.w #MAP_BYTES,d4
    bsr ReadScsiBlocks
    bne Done
    cmpi.w #DRIVER_MAP_MARK,[a7]
    bne Done
    move.w [DriverMap::BLOCK_BYTES,a7],d4
    move.w [DriverMap::DRIVERS,a7],d0
    lea [DriverMap::ENTRIES,a7],a0
    move.l [DriverMap::DRIVER_DATA,a7],d7
    CheckEntry:
    cmpi.w #PLUS_DRIVER,[DriverEntry::COMPUTER,a0]
    beq Load
    addq.l #DRIVER_ENTRY_BYTES,a0
    subq.w #1,d0
    bne CheckEntry
    bra Done
    Load:
    bset d5,[StartedDisks].w
    move.l [a0],d3
    move.w [DriverEntry::BLOCKS,a0],d2
    move.l d4,d0
    mulu d2,d0
    Trap NewPtr, IN_SYSTEM
    movea.l a0,a3
    movea.l a0,a2
    bsr ReadScsiBlocks
    bne Done

    ; The driver starts with the partitions' map at A0, the disk's number in D5 and the map's long in D7.
    moveq #PARTITION_BLOCK,d3
    moveq #1,d2
    move.w #MAP_BYTES,d4
    movea.l a7,a2
    bsr ReadScsiBlocks
    bne Done
    movea.l a2,a0
    jsr [a3]
    Done:
    adda.w #MAP_BYTES,a7
    rts
.endproc

;; Reads blocks of a SCSI disk by the SCSI Manager.
;; In: d2 = how many blocks, at most 255, a word, d3 = the first one, d4 = how many bytes to read of each, a word,
;;   d5 = the disk's number, a word, a2 = where they go
;; Out: d0 = 0, or -1, zero = set when they were read, d4 = how many bytes there are
;; Keeps: d2, d3, d5, d7, a2-a7
.proc ReadScsiBlocks
    lea [Scratch8].w,a0
    move.b #SCSI_READ,[a0]+
    swap d3
    andi.b #SCSI_BLOCK_BITS,d3
    move.b d3,[a0]+
    swap d3
    move.w d3,[a0]+
    move.b d2,[a0]+
    clr.b [a0]+
    mulu d2,d4
    suba.w #2 * INSTRUCTION_BYTES,a7
    move.l a7,d6

    ; This word gets each call's result.
    subq.w #2,a7
    move.w #ScsiCall::TAKE,-[a7]
    Trap SCSIDispatch
    tst.w [a7]
    bne Failed
    move.w d5,-[a7]
    move.w #ScsiCall::SELECT,-[a7]
    Trap SCSIDispatch
    tst.w [a7]
    bne Failed
    pea [Scratch8].w
    move.w #SCSI_COMMAND_BYTES,-[a7]
    move.w #ScsiCall::COMMAND,-[a7]
    Trap SCSIDispatch
    tst.w [a7]
    bne Failed
    movea.l d6,a0
    move.w #ScsiOperation::TRANSFER,[a0]+
    move.l a2,[a0]+
    move.l d4,[a0]+
    move.w #ScsiOperation::STOP,[a0]+
    move.l d6,-[a7]
    move.w #ScsiCall::READ,-[a7]
    Trap SCSIDispatch

    ; The status and the message go where the command was, and nothing looks at them.
    pea [Scratch8].w
    pea [Scratch8 + 2].w
    move.l #SCSI_WAIT_TICKS,-[a7]
    move.w #ScsiCall::COMPLETE,-[a7]
    Trap SCSIDispatch
    tst.w [a7]
    bne Failed
    addq.l #2,a7
    adda.w #2 * INSTRUCTION_BYTES,a7
    moveq #0,d0
    rts
    Failed:
    addq.l #2,a7
    adda.w #2 * INSTRUCTION_BYTES,a7
    moveq #-1,d0
    rts
.endproc
