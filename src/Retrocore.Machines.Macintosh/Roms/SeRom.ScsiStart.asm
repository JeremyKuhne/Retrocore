; retrocore: style=strict
;; Macintosh SE ROM: the SCSI disks' drivers ($40404C-$404293)
;;
;; A SCSI disk has its own driver. The disk's first block has a <DriverMap> that tells where, and the ROM loads the one
;; for the Macintosh and starts it. Newer disks also have a map of their partitions, whose entries (<PartitionEntry>)
;; let the ROM check the driver before it runs. *Inside Macintosh*, Volume V, "The SCSI Manager" (INSIDEMAC5), has both.

;; An entry of the partitions' map, a block of its own from the second block on, as offsets.
.enum PartitionEntry
    ;; <PARTITION_MARK>, a word.
    ;; Also: pmSig (INSIDEMAC5)
    MARK = 0
    ;; How many entries the map has: a long.
    ;; Also: pmMapBlkCnt (INSIDEMAC5)
    MAP_ENTRIES = 4
    ;; The partition's first block: a long.
    ;; Also: pmPyPartStart (INSIDEMAC5)
    BLOCK = 8
    ;; How many blocks the partition has: a long.
    ;; Also: pmPartBlkCnt (INSIDEMAC5)
    BLOCKS = 12
    ;; Its name: 32 bytes.
    ;; Also: pmPartName (INSIDEMAC5)
    NAME = 16
    ;; Its type: 32 bytes.
    ;; Also: pmPartType (INSIDEMAC5)
    KIND = 48
    ;; The bytes of the code in it: a long.
    ;; Also: pmBootSize (INSIDEMAC5)
    CODE_BYTES = 96
    ;; The code's checksum: a long.
    ;; Also: pmBootCksum (INSIDEMAC5)
    CODE_SUM = 116
.endenum

;; What <PartitionEntry::MARK> is: the letters PM.
PARTITION_MARK = $504D

;; What an older kind of map starts with: the letters TS.
OLD_PARTITION_MARK = $5453

;; What <StartScsiDisk> keeps, longs, as offsets from A6. Under them is the block it reads.
.enum ScsiStart
    ;; The driver's first block, and how many it has.
    DRIVER_BLOCK = -4
    DRIVER_BLOCKS = -8
    ;; How many entries the partitions' map has.
    ENTRIES = -12
    ;; The entry that is looked at.
    ENTRY = -16
    ;; How many bytes this has.
    SIZE = 16
.endenum

;; Of <HardwareFlags>, whether there is a SCSI controller.
SCSI_CONTROLLER_BIT = 7

;; The SCSI Manager's result when the device still wanted to transfer something at a command's end.
;; Also: scComplPhaseErr (INSIDEMAC5)
ERROR_SCSI_PHASE_AT_END = 10

;; A command's status when the disk has something to report.
SCSI_CHECK_STATUS = 2

;; The bit of D7 that <ReadScsiBlocks> sets when it reads again.
SCSI_RETRIED_BIT = 31

;; What the first block of a SCSI disk has, as offsets.
.enum DriverMap
    ;; <DRIVER_MAP_MARK>, a word.
    ;; Also: sbSig (INSIDEMAC4)
    MARK = 0
    ;; The bytes of a block: a word.
    ;; Also: sbBlkSize (INSIDEMAC4)
    BLOCK_BYTES = 2
    ;; A long that the driver gets in D7, unless <SumDriver> has changed that.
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
    ;; Gets the chip's state and the bus's lines.
    ;; Also: SCSIStat (INSIDEMAC4)
    STATUS = 10
.endenum

;; Loads and starts the drivers of the SCSI disks that aren't in <StartedDisks> yet.
;; In: d0 = which disks, a bit for each ID, a byte
;; Out: d0 = the same, without those that were tried now and can't be started from, zero = set for none, or without a
;;   SCSI controller. A disk whose first block couldn't be read, as it may not be up yet, keeps its bit, and so do those
;;   in <StartedDisks>: the computer's own ID, and each disk that was tried before and has a driver, even if that failed
;; Keeps: d1-d7, a0-a7
.proc StartScsiDisks
    btst #SCSI_CONTROLLER_BIT,[HardwareFlags].w
    bne HasScsi
    moveq #0,d0
    rts
    HasScsi:
    movem.l d1-d7/a0-a6,-[a7]
    move.b d0,-[a7]
    moveq #7,d5
    Next:
    btst d5,[a7]
    beq Done
    btst d5,[StartedDisks].w
    bne Done
    bsr StartScsiDisk
    beq Done
    bclr d5,[a7]
    Done:
    dbf d5,Next
    moveq #0,d0
    move.b [a7]+,d0
    movem.l [a7]+,d1-d7/a0-a6
    tst.w d0
    rts
.endproc

;; Loads and starts a SCSI disk's driver. If the disk has a map of its partitions, and an entry in it
;; for the driver has the blocks that the <DriverMap> says, the driver has to have that entry's checksum. The driver
;; then gets the entry of the first partition for HFS, and isn't started if there is none. The disk is in <StartedDisks>
;; as soon as its <DriverMap> has a driver.
;; In: d5 = the disk's ID, a word
;; Out: d0 = 0 if the driver was started, or if the disk's first block couldn't be read, and -1 otherwise, zero = set
;;   for 0, d1-d4, d6-d7, a0-a4 = changed
.proc StartScsiDisk
    link a6,#-(512 + ScsiStart::SIZE)
    movea.l a7,a2
    moveq #0,d3
    moveq #1,d2
    move.w #MAP_BYTES,d4
    bsr.w ReadScsiBlocks
    bne.w Good
    cmpi.w #DRIVER_MAP_MARK,[a7]
    bne Bad
    move.w [DriverMap::BLOCK_BYTES,a7],d4
    move.w [DriverMap::DRIVERS,a7],d0
    beq Bad
    lea [DriverMap::ENTRIES,a7],a0
    move.l [DriverMap::DRIVER_DATA,a7],d7
    CheckEntry:
    cmpi.w #PLUS_DRIVER,[DriverEntry::COMPUTER,a0]
    beq Load
    addq.l #DRIVER_ENTRY_BYTES,a0
    subq.l #1,d0
    bne CheckEntry
    bra Bad
    Load:
    bset d5,[StartedDisks].w
    move.l [a0],d3
    move.l d3,[ScsiStart::DRIVER_BLOCK,a6]
    moveq #0,d2
    move.w [DriverEntry::BLOCKS,a0],d2
    move.l d2,[ScsiStart::DRIVER_BLOCKS,a6]
    move.l d4,d0
    mulu d2,d0
    Trap NewPtr, IN_SYSTEM
    bne Bad
    movea.l a0,a3
    movea.l a0,a2
    bsr.w ReadScsiBlocks
    bne GiveBack

    ; The driver starts with the second block at A0, or the entry of the partition for HFS, the disk's number in D5, and
    ; the driver map's long in D7, which <SumDriver> has changed if it had to look at the driver.
    moveq #PARTITION_BLOCK,d3
    move.l d3,[ScsiStart::ENTRY,a6]
    moveq #1,d2
    move.w #MAP_BYTES,d4
    movea.l a7,a2
    bsr.w ReadScsiBlocks
    bne GiveBack
    cmpi.w #OLD_PARTITION_MARK,[a2]
    beq StartDriver
    cmpi.w #PARTITION_MARK,[a2]
    bne StartDriver
    move.l [PartitionEntry::MAP_ENTRIES,a2],d0
    move.l d0,[ScsiStart::ENTRIES,a6]
    bra CheckDriver
    StartDriver:
    movea.l a2,a0
    jsr [a3]
    Good:
    moveq #0,d0
    bra Return
    GiveBack:
    movea.l a3,a0
    Trap DisposPtr
    Bad:
    moveq #-1,d0
    Return:
    unlk a6
    rts

    ; Looks for the driver's partition: its type starts with Apple_Driver, and its name with Maci.
    CheckDriver:
    cmpi.l #'A' << 24 | 'p' << 16 | 'p' << 8 | 'l',[PartitionEntry::KIND,a2]
    bne NextEntry
    cmpi.l #'e' << 24 | '_' << 16 | 'D' << 8 | 'r',[PartitionEntry::KIND + 4,a2]
    bne NextEntry
    cmpi.l #'i' << 24 | 'v' << 16 | 'e' << 8 | 'r',[PartitionEntry::KIND + 8,a2]
    bne NextEntry
    cmpi.l #'M' << 24 | 'a' << 16 | 'c' << 8 | 'i',[PartitionEntry::NAME,a2]
    bne NextEntry
    move.l [ScsiStart::DRIVER_BLOCK,a6],d0
    cmp.l [PartitionEntry::BLOCK,a2],d0
    bne NextEntry
    move.l [ScsiStart::DRIVER_BLOCKS,a6],d0
    cmp.l [PartitionEntry::BLOCKS,a2],d0
    bne NextEntry
    movea.l a3,a0

    ; Its checksum, of as many bytes as the entry says.
    move.l [PartitionEntry::CODE_BYTES,a2],d1
    bsr.w SumDriver
    cmp.l [PartitionEntry::CODE_SUM,a2],d0
    beq FindVolume
    bra GiveBack
    NextEntry:
    addq.l #1,[ScsiStart::ENTRY,a6]
    move.l [ScsiStart::ENTRY,a6],d3
    cmp.l [ScsiStart::ENTRIES,a6],d3
    bhi FindVolume
    moveq #1,d2
    move.w #512,d4
    bsr ReadScsiBlocks
    bne NextEntry
    cmpi.w #PARTITION_MARK,[a2]
    bne NextEntry
    bra CheckDriver

    ; Then the first partition for HFS: its type starts with Apple_HFS.
    FindVolume:
    moveq #0,d0
    move.l d0,[ScsiStart::ENTRY,a6]
    NextVolume:
    addq.l #1,[ScsiStart::ENTRY,a6]
    move.l [ScsiStart::ENTRY,a6],d3
    cmp.l [ScsiStart::ENTRIES,a6],d3
    bhi.w GiveBack
    moveq #1,d2
    move.w #512,d4
    bsr ReadScsiBlocks
    bne NextVolume
    cmpi.w #PARTITION_MARK,[a2]
    bne NextVolume
    cmpi.l #'A' << 24 | 'p' << 16 | 'p' << 8 | 'l',[PartitionEntry::KIND,a2]
    bne NextVolume
    cmpi.l #'e' << 24 | '_' << 16 | 'H' << 8 | 'F',[PartitionEntry::KIND + 4,a2]
    bne NextVolume
    cmpi.b #'S',[PartitionEntry::KIND + 8,a2]
    bne NextVolume
    bra.w StartDriver
.endproc

;; Reads blocks of a SCSI disk by the SCSI Manager. The disk's status counts only if the disk still wanted to
;; transfer something after the read, <ERROR_SCSI_PHASE_AT_END>: with 0 the read is good all the same, and with
;; <SCSI_CHECK_STATUS> this is to read once more. But then it doesn't take the first try's bytes off the stack, so that
;; it can't return, and multiplies D4 again. After a read without more to transfer it overlooks the status.
;; In: d2 = how many blocks, at most 255, a word, d3 = the first one, d4 = how many bytes to read of each, a word, d5 =
;;   the disk's ID, a word, a2 = where they go
;; Out: d0 = 0, or what failed, a word, zero = set when they were read, d4 = how many bytes there are, d1, d6, a0-a1 =
;;   changed
;; Keeps: d2, d3, d5, d7, a2-a7
.proc ReadScsiBlocks
    move.l d7,-[a7]
    moveq #0,d7
    Again:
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
    subq.l #2,a7
    move.w #ScsiCall::TAKE,-[a7]
    Trap SCSIDispatch
    move.w [a7],d7
    bne Done
    move.w d5,-[a7]
    move.w #ScsiCall::SELECT,-[a7]
    Trap SCSIDispatch
    move.w [a7],d7
    bne.w Done
    pea [Scratch8].w
    move.w #SCSI_COMMAND_BYTES,-[a7]
    move.w #ScsiCall::COMMAND,-[a7]
    Trap SCSIDispatch
    move.w [a7],d7
    bne Failed
    movea.l d6,a0
    move.w #ScsiOperation::TRANSFER,[a0]+
    move.l a2,[a0]+
    move.l d4,[a0]+
    move.w #ScsiOperation::STOP,[a0]
    move.l d6,-[a7]
    move.w #ScsiCall::READ,-[a7]
    Trap SCSIDispatch
    move.w [a7],d7

    ; The status and the message go where the command was. Nothing looks at the message.
    Failed:
    pea [Scratch8].w
    pea [Scratch8 + 2].w
    move.l #SCSI_WAIT_TICKS,-[a7]
    move.w #ScsiCall::COMPLETE,-[a7]
    Trap SCSIDispatch
    tst.w d7
    bne Done
    move.w [a7],d7
    cmpi.w #ERROR_SCSI_PHASE_AT_END,d7
    bne Done
    move.w [Scratch8].w,d7
    beq Done
    cmpi.w #SCSI_CHECK_STATUS,d7
    bne Done
    bset #SCSI_RETRIED_BIT,d7
    beq.w Again
    Done:
    adda.w #2 * INSTRUCTION_BYTES + 2,a7
    move.w d7,d0
    move.l [a7]+,d7
    tst.w d0
    rts
.endproc

;; Adds up a driver's bytes, and turns the sum left by a bit after each.
;; In: a0 = the driver, d1 = how many bytes, a word
;; Out: d0 = the sum, with $FFFF for 0, a word, zero = clear, d1, d7, a0 = changed
.proc SumDriver
    moveq #0,d0
    moveq #0,d7
    bra Count
    Next:
    move.b [a0]+,d7
    add.w d7,d0
    rol.w #1,d0
    Count:
    dbf d1,Next
    tst.w d0
    bne Return
    subq.w #1,d0
    Return:
    rts
.endproc
