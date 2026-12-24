; retrocore: style=strict
;; Macintosh Plus and SE ROMs: the disk's driver, its calls ($417D28-$4185AB, $434678-$434F45 and $434678-$435111)
;;
;; The driver .Sony, resource 'DRVR' 4, for up to two drives of 400 or 800 KB and up to four of the Hard Disk 20 or its
;; kind, or in the Macintosh SE three and two. This part opens the driver, takes its calls, and goes through the tracks
;; of a read or a write. PlusRom.SonyDrives.asm has the drives' lines, motors and heads, PlusRom.SonySectors.asm the
;; bytes on the disk, PlusRom.SonyWriting.asm and PlusRom.SonyFormatting.asm the writing of them, and
;; PlusRom.HardDisk20.asm the hard disks.
;;
;; The Macintosh SE FDHD's driver, with `.if` <FDHD_ROM>, also takes disks of 720 KB and 1.4 MB, in the module
;; SeRom.MfmSectors.asm, by the SWIM (SeRom.SwimDrives.asm). It is in two parts far from each other in the ROM
;; (<FarCall>).
;;
;; The driver doesn't loop until a head has settled or a motor is up to speed. It keeps its place in <DiskResume>, has
;; the <TimeManager> call it back, and returns to whoever called it (<WaitWithTimer>). So a routine that waits must not
;; have anything of its own on the stack, and a routine that calls one keeps its return address in a register.
;;
;; While a sector goes by, interrupts are off, and serial port A's bytes would be lost: whatever reads or writes the
;; disk's bytes also looks at the port, and puts its bytes on the stack. <FinishPolling> gives them to the serial
;; driver.
;;
;; *Inside Macintosh*, Volumes II (INSIDEMAC2) and III (INSIDEMAC3), has the driver's calls and how the drives work, and
;; the first of them a note on the vectors, with which a program can put routines of its own in the place of the
;; driver's.

;; The driver's variables, as offsets from what <DiskVariables> points to.
.enum DiskVariable
    ;; The driver's <DeviceEntry>.
    ENTRY = 0
    ;; The <Task> that looks after the drives, <WatchDrives>.
    WATCH_TASK = 4
    ;; The number of the drive that is used: 1 or 2 for a disk drive, 3 to 6 for a hard disk. In the Macintosh SE
    ;; it is 1 to 3 for a disk drive, 4 or 5 for a hard disk, and `DiskVariable::DRIVES` has which drive that is.
    DRIVE = $12
    ;; How long to wait yet until the motor is up to speed, in tenths of a millisecond.
    SPEED_WAIT = $14
    ;; The track that is wanted, and <SIDE_1_BIT>.
    TRACK = $16
    ;; Not used; $FF from the start.
    UNUSED = $18
    ;; Other than 0 while a call is worked on, which keeps <WatchDrives> away.
    BUSY = $19
    ;; Half seconds until the motor of <DiskVariable::MOTOR_DRIVE> goes off, or 0.
    MOTOR_TIME = $1A
    ;; Where the data goes, or comes from, of the sector <DiskVariable::FIRST_SECTOR>.
    BUFFER = $1C
    ;; The first of the sectors that are wanted. While a disk is formatted, how many sectors a track has.
    FIRST_SECTOR = $20
    ;; A long with a bit for each sector that is wanted yet. While a disk is formatted, its first word is how many
    ;; <Template::SYNC> groups are before a sector.
    SECTORS = $22
    ;; For a write without a buffer for tags, the number of the first block in its file.
    TAG_BLOCK = $26
    ;; How many blocks of the request come before the track's first sector that is wanted.
    BLOCK = $28
    ;; How often a sector is read again after an error, and how often it still is.
    READ_TRIES = $2A
    READS_LEFT = $2B
    ;; How often the heads go back to track 0 after errors, and how often they still do, both 1 more.
    RECALIBRATIONS = $2C
    RECALIBRATIONS_LEFT = $2D
    ;; How many other sectors may go by before the one that is looked for, and how many still may.
    SEARCH_TRIES = $2E
    SEARCHES_LEFT = $2F
    ;; How often a drive's speed is corrected, and how often it still is, both 1 less.
    SPEED_TRIES = $30
    SPEEDS_LEFT = $31
    ;; The request's trap word: its low byte is <READ_CALL> or that of a write. While a disk is formatted, the first
    ;; byte is other than 0 for two sides.
    CALL = $32
    ;; How long the heads take to settle on a track: this and the next are in tenths of a millisecond.
    SETTLE_TIME = $34
    ;; The least and the most that the motor takes to change its speed.
    LEAST_SPEED_TIME = $36
    MOST_SPEED_TIME = $38
    ;; How long a motor stays on after a call, in half seconds.
    MOTOR_ON_TIME = $3A
    ;; How long a step takes, in tenths of a millisecond.
    STEP_TIME = $3C
    ;; How long the driver leaves the disk alone between two sectors, in tenths of a millisecond.
    SECTOR_TIME = $3E
    ;; How often <WatchDrives> runs, in ticks.
    WATCH_TICKS = $40
    ;; How long the line is held that ejects a disk, in tenths of a millisecond.
    EJECT_TIME = $42
    ;; After how many ticks a drive's speed is measured again: a long.
    SPEED_CHECK_TICKS = $44
    ;; What <DriveRecord::DISK> is after the disk is ejected.
    EJECTED = $48
    ;; The <DriveRecord>s of the two disk drives, <DriveRecord::SIZE> bytes each. The Macintosh SE has a third one after
    ;; them, <DiskVariable::THIRD_DRIVE>.
    FIRST_DRIVE = $4A
    SECOND_DRIVE = $8C
    .if SE_ROM
    THIRD_DRIVE = $CE
    .endif
    ;; The registers that are kept while the driver waits.
    REGISTERS = $D0 + SE_ROM * $42
    ;; The address of a buffer for the tags, <TAG_BYTES> of each block, or 0. A control call sets it.
    TAG_BUFFER = $F4 + SE_ROM * $42
    ;; Where a block's tags are in that buffer: a word.
    TAG_OFFSET = $F8 + SE_ROM * $42
    ;; How many errors there have been.
    ERRORS = $FA + SE_ROM * $42
    ;; Other than 0 if there is one hard disk that can't have another one behind it.
    SINGLE_HARD_DISK = $FC + SE_ROM * $42
    .if FDHD_ROM
    ;; Other than 0 if one of the drives is a SuperDrive, and the disk controller a SWIM.
    HAS_SUPER_DRIVE = $13F
    .endif
    ;; The number of the sector that is under the heads.
    SECTOR = $FE + SE_ROM * $42
    ;; Other than 0 if the other sectors of the track go into the cache as they go by.
    FILLS_CACHE = $100 + SE_ROM * $42
    ;; Other than 0 if the cache is on.
    CACHE_ON = $101 + SE_ROM * $42
    ;; The drive whose track is in the cache, or 0, that track as in <DiskVariable::TRACK>, and a long with a bit for
    ;; each of its sectors that is there.
    CACHED_DRIVE = $102 + SE_ROM * $42
    CACHED_TRACK = $104 + SE_ROM * $42
    CACHED_SECTORS = $106 + SE_ROM * $42
    ;; The cache's address, or 0. Each sector has <CACHED_SECTOR_BYTES>, its tags first.
    CACHE = $10A + SE_ROM * $42
    ;; How many sectors were read into the cache, and how many were found there.
    CACHE_READS = $10E + SE_ROM * $42
    CACHE_HITS = $110 + SE_ROM * $42
    ;; The drive before <DiskVariable::DRIVE>.
    LAST_DRIVE = $112 + SE_ROM * $42
    ;; The drive whose motor is to go off.
    MOTOR_DRIVE = $116 + SE_ROM * $42
    ;; The <TimeManager>'s task, with which the driver waits.
    ;;
    ;; It has only 12 bytes, while <PrimeTimeRoutine> writes 14: the time's low word goes over the high word of
    ;; <DiskVariable::GROW_ZONE>. *Inside Macintosh*, Volume IV, gives a task 12 bytes too.
    WAIT_TASK = $118 + SE_ROM * $42
    ;; The grow zone function that the system's heap had before the driver was opened. The Macintosh SE doesn't use it.
    GROW_ZONE = $124 + SE_ROM * $42
    .if SE_ROM
    ;; Which drive has each of the numbers 0 to <LAST_DRIVE_NUMBER>: words. The drives are 1 for the lower one inside, 2
    ;; for the upper one, 3 for the disk drive at the connector, and then the hard disks there.
    DRIVES = $16C
    .endif
    .if FDHD_ROM
    ;; Where the icons are that the places in <DriveDescriptions> count from: <DriveDescriptions> itself, unless a
    ;; program changes it.
    ICONS = $178
    ;; Bit 7 is set if the disk controller is a SWIM.
    HAS_SWIM = $17C
    ;; Bit 7 is set while the SWIM is the ISM (`Ism`), and clear while it is the <Iwm>.
    IS_ISM = $17D
    .endif
    ;; The <DriveRecord>s of the four hard disks, or two in the Macintosh SE, <DriveRecord::HARD_DISK_SIZE> bytes each.
    HARD_DISKS = $128 + SE_ROM * $50 + FDHD_ROM * 6
    ;; Where <GetDiskState> goes on.
    AFTER_STATE = $198 + SE_ROM * $34 + FDHD_ROM * 6
    ;; The message for the hard disk, or from it: a <DiskMessage>.
    MESSAGE = $19C + SE_ROM * $34 + FDHD_ROM * 6
    ;; How many bytes of the caller's buffer go into a message, or come from it: a long.
    BUFFER_BYTES = $1B6 + SE_ROM * $34 + FDHD_ROM * 6
    ;; What went wrong last with a hard disk: a long. After <TRANSFER_FAILED> its first byte is one of <HardDiskError>,
    ;; and for an answer to something else what the hard disk sent follows; after <STATUS_FAILED> it is what is from
    ;; <DiskMessage::STATUS> on.
    HARD_DISK_ERROR = $1BA + SE_ROM * $34 + FDHD_ROM * 6
    ;; How it went wrong: <STATUS_FAILED> or <TRANSFER_FAILED>.
    ERROR_KIND = $1BE + SE_ROM * $34 + FDHD_ROM * 6
    ;; What has been tried after an error: <RESET_BIT> and <ANSWER_BIT>, or $FF.
    RETRIED = $1BF + SE_ROM * $34 + FDHD_ROM * 6
    ;; How long to wait for a hard disk before looking again, in tenths of a millisecond, and how often to look yet:
    ;; words.
    POLL_TIME = $1C0 + SE_ROM * $34 + FDHD_ROM * 6
    POLLS_LEFT = $1C2 + SE_ROM * $34 + FDHD_ROM * 6
    ;; Where what a hard disk says of itself goes on after the message: 44 bytes of its maker's.
    ;; Also: Manuf_Reserved (MACDCD)
    MAKERS_BYTES = $1C4 + SE_ROM * $34 + FDHD_ROM * 6
    ;; The hard disk's icon and its mask.
    ;; Also: Icon (MACDCD)
    ICON = $1F0 + SE_ROM * $34 + FDHD_ROM * 6
    ;; How many bytes the variables have.
    SIZE = $310 + SE_ROM * $34 + FDHD_ROM * 6
.endenum

;; What the driver keeps of a drive, as offsets. The status call gives its first 22 bytes to a program.
.enum DriveRecord
    ;; The track that the heads are over: a word, below 0 if that isn't known.
    ;; Also: track (INSIDEMAC3)
    TRACK = 0
    ;; Bit 7 is set if the disk is protected from writing.
    ;; Also: writeProt (INSIDEMAC3)
    PROTECTED = 2
    ;; Whether a disk is in the drive: 0 for none, <DISK_IN_DRIVE>, <DISK_USED>, or more for one that can't be ejected.
    ;; In the Macintosh SE FDHD more is also for a disk whose format can't be used, which is looked at again. Below 0, a
    ;; disk has just been ejected, and <WatchDrives> doesn't look at the drive before it has counted up to 0.
    ;; Also: diskinPlace (INSIDEMAC3)
    DISK = 3
    ;; Whether there is such a drive: 1, or $FF if there isn't.
    ;; Also: installed (INSIDEMAC3)
    INSTALLED = 4
    ;; Bit 7 is set if the drive has two heads.
    ;; Also: sides (INSIDEMAC3)
    TWO_HEADS = 5
    ;; The drive's entry in the drive queue, a <Drive>, and in it, 1 if the disk's size follows it.
    QUEUE_ENTRY = 6
    QUEUE_TYPE = $0A
    ;; Bit 7 is set if the disk has two sides.
    ;; Also: twoSideFmt (INSIDEMAC3)
    TWO_SIDED = $12
    ;; Bit 7 is set if the drive regulates its speed itself, as those of 800 KB do.
    ;; Also: needsFlush (INSIDEMAC3)
    OWN_SPEED = $13
    ;; How many errors the drive has had.
    ;; Also: diskErrs (INSIDEMAC3)
    ERRORS = $14
    .if FDHD_ROM
    ;; Bit 7 is set if the drive is a SuperDrive and the disk controller a SWIM.
    SUPER_DRIVE = $16
    ;; Bit 7 is set if the disk is written in MFM: <DISK_BLOCK_BYTES> a sector without tags, sectors that count from 1,
    ;; and as many of them on every track.
    MFM = $17
    ;; Bit 7 is set if the disk is one of high density, for 1.4 MB. This is the high byte of
    ;; <DriveRecord::SPEED_CHANGES>, but only a drive of 400 KB uses that one.
    HIGH_DENSITY = $18
    .endif
    ;; How often its speed had to be corrected.
    SPEED_CHANGES = $18
    ;; The drive's five <ZoneSpeed>s, one for every 16 tracks.
    SPEEDS = $1A
    ;; How many bytes a disk drive's record has.
    SIZE = $42
    ;; Of a hard disk, how many blocks it has: the low word, and the high one.
    BLOCKS_LOW = $12
    BLOCKS_HIGH = $14
    ;; Of a hard disk, its kind and its maker, as in <DiskMessage::KIND>: a long.
    KIND = $16
    ;; Of a hard disk, what it can do, as in <DiskMessage::ABILITIES>.
    ABILITIES = $1A
    ;; How many bytes a hard disk's record has.
    HARD_DISK_SIZE = $1C
.endenum

;; What the driver keeps of a drive's speed for 16 tracks, as offsets.
.enum ZoneSpeed
    ;; Which speed to ask for, from 0 to <FASTEST_SPEED>: a word.
    SPEED = 0
    ;; How much to change that when the drive is just too fast or too slow: a word.
    STEP = 2
    ;; When the speed was measured, in <Ticks>, or 0: a long.
    TIME = 4
    ;; How many bytes this has.
    SIZE = 8
.endenum

;; The codes of the driver's control calls.
.enum DiskControl
    ;; Reads the whole disk, to check that it can be read.
    VERIFY = 5
    ;; Formats the disk. The first of <IoParam::CONTROL_PARAMETERS> is 1 for one side. In the Macintosh SE FDHD it
    ;; is the number of a format in the list of the status call 6, from 1 on, or 0 for the usual one.
    FORMAT = 6
    ;; Ejects the disk.
    EJECT = 7
    ;; Sets the buffer for tags, or 0 for none.
    SET_TAGS = 8
    ;; Turns the cache on or off. The first byte of the parameters is 0 for off, the second below 0 to give its memory
    ;; back.
    SET_CACHE = 9
    ;; Gets a hard disk's icon. In the Macintosh SE, also a disk drive's, which shows where it is: the address of the
    ;; icon, its mask and a string.
    ICON = 21
    .if SE_ROM
    ;; Gets the icon of a disk drive's disks, or a hard disk's icon, in the same way. *Inside Macintosh*, Volume V, has
    ;; this call and the last one the other way round.
    MEDIA_ICON = 22
    ;; Gets what kind of drive it is, a long. The low byte is 2 for 400 KB, 3 for 800 KB, 4 for a SuperDrive on a SWIM
    ;; and 7 for a hard disk, and bits 8 to 11 are set for one outside, on the SCSI bus, not to be taken out, and not
    ;; the first of its kind.
    DRIVE_INFO = 23
    .endif
.endenum

;; The status call that gets a drive's record.
DRIVE_STATUS = 8
.if FDHD_ROM

;; The status call that lists the formats that the drive can give its disk. The first of <IoParam::CONTROL_PARAMETERS>
;; is how many entries of eight bytes there is room for, and a long after it their address; the first gets how many of
;; them are filled. An entry has the number of blocks, a long, and another long: its high byte has bit 7 set if the
;; tracks, sides and sectors that follow say something, bit 6 for the format that the disk has, bit 4 for one of high
;; density, and in bits 0 to 3 the sides, then the number of sectors on a side, and last the number of tracks, a word.
LIST_FORMATS = 6

;; The status call that says what there is for MFM disks: a long with <DriveRecord::SUPER_DRIVE>, <DriveRecord::MFM>,
;; <DriveRecord::HIGH_DENSITY> and <DiskVariable::HAS_SWIM>.
CONTROLLER_STATUS = 10
.endif

;; The most drives: 2 for disks and 4 hard disks, or in the Macintosh SE 3 and 2. Then, the last disk drive and the
;; first hard disk.
LAST_DRIVE_NUMBER = 6 - SE_ROM * 1
LAST_DISK_DRIVE = 2 + SE_ROM * 1
FIRST_HARD_DISK = 3 + SE_ROM * 1

;; How many words the status call gives.
STATUS_WORDS = 11

;; The reference number of the hard disks' driver, unit 1, which is this driver too.
HARD_DISK_DRIVER = -2

;; Of <DiskVariable::TRACK>, set for the disk's upper side.
SIDE_1_BIT = 11

;; How many tracks a disk has on a side, how many of them have the same number of sectors, and how many sectors the
;; tracks of the first 16 have. Every 16 tracks there is one less.
TRACKS = 80
ZONE_TRACKS = 16
MOST_SECTORS = 12

;; How many bytes of a block are its tags: <BufTgFNum> and what is after it.
TAG_BYTES = 12

;; The bytes of a sector in the cache, and of the whole cache.
CACHED_SECTOR_BYTES = TAG_BYTES + DISK_BLOCK_BYTES
CACHE_BYTES = MOST_SECTORS * CACHED_SECTOR_BYTES
.if FDHD_ROM

;; The bytes of the cache when there is a SuperDrive, whose disks have up to 18 sectors on a side.
MFM_CACHE_BYTES = HIGH_DENSITY_SECTORS * CACHED_SECTOR_BYTES

;; How long the driver leaves an MFM disk alone between two sectors, in place of <DiskVariable::SECTOR_TIME>: 7.5
;; milliseconds.
MFM_SECTOR_TIME = 75
.endif

;; The high word of <MemTop> of a Macintosh that is too small for the cache: it takes more memory than 128 KB, at least
;; the next 64 KB.
SMALL_MEMORY = 2

;; The low byte of the trap word of a read.
READ_CALL = 2

;; Of <DiskPauses>, set unless the driver is to wait between sectors.
NO_PAUSE_BIT = 7

;; Clears the bits of the status register that hold off interrupts.
LET_INTERRUPTS = $F8FF

;; What the format byte of a sector's address is above, on a disk with two sides.
ONE_SIDED_FORMAT = $1F

;; How many vectors the driver has from <MeasureSpeedVector> on, and from <SelectDriveVector> on.
DISK_VECTORS = 15
HARD_DISK_VECTORS = 3
.if FDHD_ROM

;; How many vectors there are from <FindMfmAddressVector> on.
MFM_VECTORS = 3
.endif

;; When <WatchDrives> runs first, in ticks.
WATCH_START_TICKS = 30

;; How many bytes of <DiskVariable> start with the values in <DiskConstants>.
CONSTANT_BYTES = 32

;; How long the drive is left alone before a disk is ejected, in tenths of a millisecond: 0.2 seconds.
EJECT_DELAY = 2000

;; How often the driver looks whether the disk is out, and how long it waits in between, in tenths of a millisecond.
EJECT_LOOKS = 16 + CLASSIC_ROM * 10
EJECT_LOOK_TIME = 1000

;; How long it waits after that, in tenths of a millisecond.
EJECT_END_TIME = 10

;; How long the drive's erase head goes on after a write, in tenths of a millisecond.
ERASE_TIME = 7

;; The calls that <SonyDriver> takes.
DISK_CALLS = RomDriver::READS | RomDriver::WRITES | RomDriver::CONTROLS | RomDriver::ANSWERS

;; Calls a routine that is in the other part of the driver. Only the Macintosh SE FDHD's ROM and the Classic's have two
;; parts, often too far from each other for a relative call, which goes through the jumps in `Far` instead.
;; Parameters:
;;   name = the routine's name in `Far`
;;   routine = the routine, if it has another name
.macro FarCall name, routine
    .if FDHD_ROM
        bsr.w Far::name
    .else
        .ifblank routine
            bsr.w name
        .else
            bsr.w routine
        .endif
    .endif
.endmacro

;; Calls a routine that is near, but that only the Macintosh SE FDHD's ROM and the Classic's call with a short
;; branch.
;; Parameters: routine = the routine
.macro NearCall routine
    .if FDHD_ROM
        bsr routine
    .else
        bsr.w routine
    .endif
.endmacro

;; Goes to a routine that is in the other part of the driver, in the same way as <FarCall>.
;; Parameters:
;;   name = the routine's name in `Far`
;;   routine = the routine, if it has another name
.macro FarJump name, routine
    .if FDHD_ROM
        bra.w Far::name
    .else
        .ifblank routine
            bra.w name
        .else
            bra.w routine
        .endif
    .endif
.endmacro

    .if SE_ROM
    RomBlock 8, SonyDriver, SoundDriver
    .else
    RomBlock 2, SonyDriver, AtpDriver
    .endif

;; The driver .Sony, from its <DriverHeader> on.
SonyDriver:
    DriverStart SonyDriver, DISK_CALLS, OpenDisk, PrimeDisk, ControlSony, DiskStatus, CloseDisk
    .byte 5, ".Sony"

;; The driver isn't closed.
;; Out: d0 = <ERROR_CLOSE>
;; Keeps: d1-d7, a0-a7
.proc CloseDisk
    moveq #ERROR_CLOSE,d0
    rts
.endproc

;; The routines whose addresses go into the vectors, as words from here: <DISK_VECTORS> from <MeasureSpeedVector> on,
;; and then <HARD_DISK_VECTORS> from <SelectDriveVector> on. The Macintosh SE FDHD has `MFM_VECTORS` more.
DiskVectors:
    .if FDHD_ROM
    .dbyt MeasureSpeed - DiskVectors, TransferDisk - DiskVectors, Far::FindAddress - DiskVectors
    .dbyt Far::ReadSectorData - DiskVectors, WriteSectorData - DiskVectors, MoveHeads - DiskVectors
    .dbyt Far::PreparePolling - DiskVectors, FindTrack0 - DiskVectors, ControlDisk - DiskVectors
    .else
    .dbyt MeasureSpeed - DiskVectors, TransferDisk - DiskVectors, FindAddress - DiskVectors
    .dbyt ReadSectorData - DiskVectors, WriteSectorData - DiskVectors, MoveHeads - DiskVectors
    .dbyt PreparePolling - DiskVectors, FindTrack0 - DiskVectors, ControlDisk - DiskVectors
    .endif
    .dbyt WaitWithTimer - DiskVectors, TransferTrack - DiskVectors, FindSpeeds - DiskVectors
    .dbyt SetDriveLine - DiskVectors, SetTrackSpeed - DiskVectors, NibbleTable - DiskVectors
    .dbyt ChooseDrive - DiskVectors, SendCommandToDisk - DiskVectors, ResetHardDisk - DiskVectors
    .if FDHD_ROM
    .dbyt FindMfmAddress::Find - DiskVectors, ReadMfmSector::Read - DiskVectors, WriteMfmSector::Write - DiskVectors
    .endif

;; What the variables from <DiskVariable::READ_TRIES> to <DiskVariable::EJECTED> start with.
DiskConstants:
    .byte 8, 0, 2, 0, $40, 0, 8, 0
    .dbyt 0, 300, 1500, 4000, 5, 120, 100, 30, 7500
    .dbyt 0, 14400
    .byte $FC, 0

;; Writes routines' addresses into vectors.
;; In: a0 = the routines, as words from D0, a1 = the vectors, d0 = that address, d1 = how many, less 1
;; Out: a0-a1 = after the last ones, d1 = -1, a word, d2 = changed
;; Keeps: d0, d3-d7, a2-a7
.proc CopyVectors
    moveq #0,d2
    move.w [a0]+,d2
    add.l d0,d2
    move.l d2,[a1]+
    dbf d1,CopyVectors
    rts
.endproc

;; Opens the disk's driver: makes its variables, sets its vectors, starts <WatchDrives>, and puts the drives that are
;; there into the drive queue. In the Macintosh Plus the driver gets first in the system heap's grow zone functions, to
;; give the cache back.
;; In: a1 = the driver's <DeviceEntry>
;; Out: d0 = 0, d1-d3, a0-a2, and in the Macintosh SE d5 = changed
.proc OpenDisk
    move.l #DiskVariable::SIZE,d0
    Trap NewPtr, IN_SYSTEM | CLEAR
    move.l a0,[DiskVariables].w
    move.l a1,[a0]

    ; The hard disks have a driver of their own in the unit table, and it is this one.
    movea.l [UTableBase].w,a2
    move.l [~DISK_DRIVER * 4,a2],[~HARD_DISK_DRIVER * 4,a2]
    move.b #1 + FDHD_ROM * 1,[DeviceEntry::REQUESTS + 1,a1] ; the queue's version

    ; Nothing else uses the driver before it is open.
    st [DiskVariable::BUSY,a0]
    .if SE_ROM

    ; For now each drive has its own number.
    lea [DiskVariable::DRIVES,a0],a2
    moveq #0,d0
    NextNumber:
    move.w d0,[a2]+
    addq.w #1,d0
    cmpi.w #LAST_DRIVE_NUMBER,d0
    ble NextNumber
    .endif
    .if FDHD_ROM
    bsr.w Far::SetIcons
    .endif
    movea.l a0,a2

    ; The vectors.
    lea [DiskVectors,pc],a0
    lea [MeasureSpeedVector].w,a1
    moveq #DISK_VECTORS - 1,d1
    move.l a0,d0
    bsr CopyVectors
    lea [SelectDriveVector].w,a1
    moveq #HARD_DISK_VECTORS - 1,d1
    bsr CopyVectors
    .if FDHD_ROM
    moveq #MFM_VECTORS - 1,d1
    lea [FindMfmAddressVector].w,a1
    bsr CopyVectors
    .endif

    ; The variables' values, and the tasks.
    st [DiskVariable::UNUSED,a2]
    lea [DiskVariable::READ_TRIES,a2],a1
    lea [DiskConstants,pc],a0
    moveq #CONSTANT_BYTES,d0
    Trap BlockMove
    lea [DiskVariable::WATCH_TASK,a2],a0
    move.w #VERTICAL_BLANKING_TASK,[Task::TYPE,a0]
    lea [WatchDrives,pc],a1
    move.l a1,[Task::ROUTINE,a0]
    move.w #WATCH_START_TICKS,[Task::COUNT,a0]
    Trap VInstall
    lea [DiskVariable::WAIT_TASK,a2],a0
    Trap InsTime

    ; Looks behind the last drive, with the record of the last hard disk. A hard disk that answers there too can't have
    ; others behind it, so it is the only one.
    .if FDHD_ROM
    bsr.w FindSwim
    .else
    movea.l [DiskVariables].w,a1
    .endif
    move.w #LAST_DRIVE_NUMBER + 1,[DiskVariable::DRIVE,a1]
    bsr.w SelectDrive
    bsr.w CheckHardDisk
    spl [DiskVariable::SINGLE_HARD_DISK,a1]

    ; Each drive.
    moveq #1,d2
    .if SE_ROM
    move.l d2,d5
    .endif
    NextDrive:
    move.w d2,[DiskVariable::DRIVE,a1]
    .if SE_ROM
    bsr.w PointToDrive::ByNumber
    .else
    bsr.w PointToDrive
    .endif
    st [DriveRecord::INSTALLED,a1,d1.w]
    cmpi.w #FIRST_HARD_DISK,d2
    ble LookAtDrive
    tst.b [DiskVariable::SINGLE_HARD_DISK,a1]
    .if FDHD_ROM
    bmi.w DriveDone
    .else
    bmi DriveDone
    .endif
    LookAtDrive:
    .if SE_ROM
    tst.b [Iwm::MOTOR_OFF,a0]
    .endif
    bsr.w SelectDrive
    cmpi.w #FIRST_HARD_DISK,d2
    blt DiskDrive
    .if SE_ROM
    move.w [DiskVariable::DRIVE,a1],d5
    .endif
    bsr.w CheckHardDisk
    bmi DriveDone
    move.w #1,[DriveRecord::QUEUE_TYPE,a1,d1.w]
    moveq #HARD_DISK_DRIVER,d3
    bra AddToQueue
    DiskDrive:
    moveq #DriveLine::NO_DRIVE,d0
    bsr.w ReadDriveLine
    bmi DriveDone
    moveq #DriveLine::TWO_HEADS,d0
    bsr.w ReadDriveLine
    smi [DriveRecord::TWO_HEADS,a1,d1.w]
    .if CLASSIC_ROM
    bsr.w ClassicFar::FindOwnSpeed
    beq DriveDone
    nop
    nop
    .else
    moveq #DriveLine::OWN_SPEED,d0
    bsr.w ReadDriveLine
    smi [DriveRecord::OWN_SPEED,a1,d1.w]
    .endif
    .if FDHD_ROM

    ; A SuperDrive answers <DriveLine::OWN_SPEED> by its disk, so this one says more.
    moveq #DriveLine::SUPER_DRIVE,d0
    bsr.w ReadDriveLine
    bpl DriveKnown
    st [DriveRecord::OWN_SPEED,a1,d1.w]
    tst.b [DiskVariable::HAS_SWIM,a1]
    bpl DriveKnown
    st [DriveRecord::SUPER_DRIVE,a1,d1.w]
    st [DiskVariable::HAS_SUPER_DRIVE,a1]
    DriveKnown:
    .endif
    moveq #DISK_DRIVER,d3
    AddToQueue:
    .if SE_ROM

    ; The disk drives that there are get the numbers from 1 on, without gaps: exchanges this one's with the next
    ; number's. A hard disk keeps its own.
    lea [DiskVariable::DRIVES,a1],a1
    .if FDHD_ROM
    add.w d5,d5
    add.w d2,d2
    .else
    lsl.w #1,d5
    lsl.w #1,d2
    .endif
    move.w [0,a1,d2.w],d0
    swap d0
    move.w [0,a1,d5.w],d0
    move.w d0,[0,a1,d2.w]
    swap d0
    move.w d0,[0,a1,d5.w]
    lsr.w #1,d2
    lsr.w #1,d5
    movea.l [DiskVariables].w,a1
    .endif
    move.b #1,[DriveRecord::INSTALLED,a1,d1.w]
    .if SE_ROM
    move.w d5,d0
    .else
    move.w d2,d0
    .endif
    swap d0
    move.w d3,d0
    lea [DriveRecord::QUEUE_ENTRY,a1,d1.w],a0
    Trap AddDrive
    .if SE_ROM
    addq.w #1,d5
    .endif
    DriveDone:
    addq.w #1,d2
    cmpi.w #LAST_DRIVE_NUMBER,d2
    .if SE_ROM
    ble.w NextDrive
    .else
    ble NextDrive

    ; The system heap's grow zone function.
    movea.l [SysZone].w,a2
    lea [GiveCacheBack,pc],a0
    move.l [Zone::GROW,a2],[DiskVariable::GROW_ZONE,a1]
    move.l a0,[Zone::GROW,a2]
    .endif
    clr.b [DiskVariable::BUSY,a1]
    moveq #0,d0
    rts
.endproc

.if SE_ROM = 0

;; The driver's grow zone function for the system's heap: gives the cache's memory back, or, if there is no cache, calls
;; the function that was there before.
;; In: 4(a7) = how many bytes are wanted, a long
;; Out: (a7) = how many bytes are free now, a long that the caller has made room for
;; Keeps: d2-d7, a2-a6
.proc GiveCacheBack
    movea.l [DiskVariables].w,a1
    bsr FreeCache
    bne GrowDone
    move.l [DiskVariable::GROW_ZONE,a1],d1
    beq GrowDone
    movea.l d1,a0
    jmp [a0]
    GrowDone:
    movea.l [a7]+,a0
    addq.w #4,a7
    move.l d0,[a7]
    jmp [a0]
.endproc

;; Turns the cache off and frees its memory.
;; In: a1 = <DiskVariables>
;; Out: d0 = how many bytes it had, or 0, zero = set for 0, a0 = changed
;; Keeps: d1-d7, a1-a7
.proc FreeCache
    clr.l -[a7]
    move.l [DiskVariable::CACHE,a1],d0
    beq NoCache
    movea.l d0,a0
    Trap GetPtrSize
    move.l d0,[a7]
    Trap DisposPtr
    clr.l [DiskVariable::CACHE,a1]
    clr.b [DiskVariable::CACHE_ON,a1]
    NoCache:
    move.l [a7]+,d0
    rts
.endproc
.endif

;; Ends the driver's request. This entry is for a hard disk's <DiskControl::EJECT> in the Macintosh Plus: has
;; <WatchDrives> look at the drive again, and gives the error of a call that there isn't. The Macintosh SE has
;; `EjectHardDisk`.
;; In: a1 = <DiskVariables>, d1 = the drive's record in them, a word
.proc EndDiskCall
    .if SE_ROM = 0
    clr.b [DriveRecord::DISK,a1,d1.w]
    .endif

    ;; Ends a control call that the driver doesn't know.
    ;; Out: d0 = <ERROR_CONTROL>
    NoSuchCall:
    moveq #ERROR_CONTROL,d0

    ;; Ends a request, with <JIODone>.
    ;; In: d0 = the result, a word, which goes into <DriverError> unless it is 0
    End:
    tst.w d0
    beq NoError
    move.w d0,[DriverError].w
    NoError:
    movea.l [DiskVariables].w,a1
    clr.b [DiskVariable::BUSY,a1]
    movea.l [a1],a1
    move.l [JIODone].w,-[a7]
    rts
.endproc

;; The control calls: each one's code, its routine for a hard disk, and the one for a disk drive, all words, the
;; routines from here. A word of 0 ends the table. In the Macintosh SE it is the other way round, first the routine for
;; a disk drive, and it has the calls too that need no drive.
ControlTable:
    .if FDHD_ROM
    .dbyt CONTROL_KILL, EndKill - ControlTable, EndKill - ControlTable
    .dbyt DiskControl::VERIFY, StartVerifyDisk - ControlTable, StartVerifyHardDisk - ControlTable
    .dbyt DiskControl::FORMAT, StartFormatDisk - ControlTable, StartFormatHardDisk - ControlTable
    .dbyt DiskControl::EJECT, EjectDisk - ControlTable, EjectHardDisk - ControlTable
    .dbyt DiskControl::SET_TAGS, SetTagBuffer - ControlTable, SetTagBuffer - ControlTable
    .dbyt DiskControl::SET_CACHE, SetCache - ControlTable, SetCache - ControlTable
    .dbyt DiskControl::ICON, Far::GetDriveIcon - ControlTable, GetDiskIcon - ControlTable
    .dbyt DiskControl::MEDIA_ICON, Far::GetMediaIcon - ControlTable, GetDiskIcon - ControlTable
    .dbyt DiskControl::DRIVE_INFO, Far::GetDriveInfo - ControlTable, Far::GetDriveInfo - ControlTable
    .elseif SE_ROM
    .dbyt CONTROL_KILL, EndKill - ControlTable, EndKill - ControlTable
    .dbyt DiskControl::VERIFY, StartVerifyDisk - ControlTable, StartVerifyHardDisk - ControlTable
    .dbyt DiskControl::FORMAT, StartFormatDisk - ControlTable, StartFormatHardDisk - ControlTable
    .dbyt DiskControl::EJECT, EjectDisk - ControlTable, EjectHardDisk - ControlTable
    .dbyt DiskControl::SET_TAGS, SetTagBuffer - ControlTable, SetTagBuffer - ControlTable
    .dbyt DiskControl::SET_CACHE, SetCache - ControlTable, SetCache - ControlTable
    .dbyt DiskControl::ICON, GetDriveIcon - ControlTable, GetDiskIcon - ControlTable
    .dbyt DiskControl::MEDIA_ICON, GetMediaIcon - ControlTable, GetDiskIcon - ControlTable
    .dbyt DiskControl::DRIVE_INFO, GetDriveInfo - ControlTable, GetDriveInfo - ControlTable
    .else
    .dbyt DiskControl::EJECT, (EndDiskCall - ControlTable) & $FFFF, EjectDisk - ControlTable
    .dbyt DiskControl::FORMAT, FormatHardDisk - ControlTable, FormatDisk - ControlTable
    .dbyt DiskControl::VERIFY, VerifyHardDisk - ControlTable, VerifyDisk - ControlTable
    .dbyt DiskControl::ICON, GetDiskIcon - ControlTable, (EndDiskCall::NoSuchCall - ControlTable) & $FFFF
    .endif
    .dbyt 0

;; The driver's control calls, through <DiskControlVector>.
.proc ControlSony
    move.l [DiskControlVector].w,-[a7]
    rts
.endproc

;; Does a control call, one of <DiskControl>.
;; In: a0 = the request, an <IoParam>
;; Out: d0 = the result, for a call that has ended, or 0, d1-d7, a0-a6 = changed
.proc ControlDisk
    .if SE_ROM
    bsr.w FindRequestDrive
    .if FDHD_ROM
    bne Installed
    .else
    bne.w Installed
    .endif
    tst.b [DriveRecord::INSTALLED,a1,d1.w]
    bpl Installed
    moveq #ERROR_NO_DRIVE,d0

    ; Each routine starts with D0 as the drive's error, or 0, and zero for that.
    Installed:
    lea [ControlTable,pc],a3
    movea.l a3,a4
    NextCode:
    .if FDHD_ROM
    move.w [a3]+,d2
    .else
    move.w [a3],d2
    .endif
    beq NoSuchCall
    cmp.w [IoParam::CONTROL_CODE,a0],d2
    bne NextEntry
    .if FDHD_ROM = 0
    addq.w #2,a3
    .endif
    cmpi.w #FIRST_HARD_DISK,[DiskVariable::DRIVE,a1]
    blt GoTo
    addq.w #2,a3
    GoTo:
    adda.w [a3],a4
    tst.w d0
    jmp [a4]
    NextEntry:
    addq.w #6 - FDHD_ROM * 2,a3
    bra NextCode
    NoSuchCall:
    moveq #ERROR_CONTROL,d0
    bra.w EndDiskCall::End
.endproc

;; The control call <CONTROL_KILL>, which the driver doesn't do: ends with an error.
.proc EndKill
    moveq #-1,d0
    bra.w EndDiskCall::End
.endproc

;; <DiskControl::FORMAT> of a disk drive: goes to <FormatDisk> if there is such a drive.
.proc StartFormatDisk
    bne.w EndDiskCall::End
    FarJump FormatDisk
.endproc

;; <DiskControl::VERIFY> of a disk drive: goes to <VerifyDisk> if there is such a drive.
.proc StartVerifyDisk
    bne.w EndDiskCall::End
    FarJump VerifyDisk
.endproc

;; Sets the buffer for tags: <DiskControl::SET_TAGS>.
;; In: a0 = the request, an <IoParam>, a1 = <DiskVariables>
.proc SetTagBuffer
    move.l [IoParam::CONTROL_PARAMETERS,a0],[DiskVariable::TAG_BUFFER,a1]
    moveq #0,d0
    bra.w EndDiskCall::End
.endproc

;; Turns the cache on or off: <DiskControl::SET_CACHE>.
;; In: a0 = the request, an <IoParam>, a1 = <DiskVariables>
.proc SetCache
    .else
    move.w [IoParam::CONTROL_CODE,a0],d0
    cmpi.w #CONTROL_KILL,d0
    bne NotKill
    moveq #-1,d0
    rts
    NotKill:
    movea.l [DiskVariables].w,a1
    cmpi.w #DiskControl::SET_TAGS,d0
    bne NotTags
    move.l [IoParam::CONTROL_PARAMETERS,a0],[DiskVariable::TAG_BUFFER,a1]
    bra.w EjectDisk::CallDone
    NotTags:
    cmpi.w #DiskControl::SET_CACHE,d0
    bne NeedsDrive
    .endif

    ; D1 is whether to use the cache, D0 whether to have one.
    adda.w #IoParam::CONTROL_PARAMETERS,a0
    move.b [a0]+,d1
    move.b [a0]+,d0
    beq SetUse
    bpl Wanted
    NearCall FreeCache
    bra SetUse
    Wanted:
    tst.l [DiskVariable::CACHE,a1]
    bne SetUse
    cmpi.w #SMALL_MEMORY,[MemTop].w
    ble SetUse
    move.l #CACHE_BYTES,d0
    .if FDHD_ROM
    tst.b [DiskVariable::HAS_SUPER_DRIVE,a1]
    bpl SizeKnown
    move.l #MFM_CACHE_BYTES,d0
    SizeKnown:
    .endif
    Trap NewPtr, IN_SYSTEM | CLEAR
    bne SetUse
    move.l a0,[DiskVariable::CACHE,a1]
    clr.w [DiskVariable::CACHED_DRIVE,a1]
    SetUse:
    tst.l [DiskVariable::CACHE,a1]
    sne [DiskVariable::CACHE_ON,a1]
    beq CallDone
    tst.b d1
    sne [DiskVariable::CACHE_ON,a1]
    CallDone:
    .if SE_ROM
    moveq #0,d0
    bra.w EndDiskCall::End
    .else
    bra.w EjectDisk::CallDone
    NeedsDrive:
    move.w d0,d2
    bsr.w FindRequestDrive
    bne.w EndDiskCall::End
    tst.b [DriveRecord::INSTALLED,a1,d1.w]
    bpl Installed
    moveq #ERROR_NO_DRIVE,d0
    bra.w EndDiskCall::End
    Installed:
    lea [ControlTable,pc],a3
    movea.l a3,a4
    NextCode:
    move.w [a4]+,d4
    beq.w EndDiskCall::NoSuchCall
    cmp.w d4,d2
    beq Found
    addq.w #4,a4
    bra NextCode
    Found:
    cmpi.w #LAST_DISK_DRIVE,[DiskVariable::DRIVE,a1]
    bgt GoTo
    addq.w #2,a4
    GoTo:
    adda.w [a4],a3
    jmp [a3]
    .endif
.endproc

.if SE_ROM

;; Turns the cache off and frees its memory.
;; In: a1 = <DiskVariables>
;; Out: d0 = how many bytes it had, or 0, zero = set for 0, a0 = changed
;; Keeps: d1-d7, a1-a7
.proc FreeCache
    clr.l -[a7]
    move.l [DiskVariable::CACHE,a1],d0
    beq NoCache
    movea.l d0,a0
    Trap GetPtrSize
    move.l d0,[a7]
    Trap DisposPtr
    clr.l [DiskVariable::CACHE,a1]
    clr.b [DiskVariable::CACHE_ON,a1]
    NoCache:
    move.l [a7]+,d0
    rts
.endproc
.endif

;; The control call that ejects a disk drive's disk.
;; In: a1 = <DiskVariables>, d1 = the drive's record in them, a word, in the Macintosh SE d0 = 0, or an error to end
;;   with, a word, and zero = set for 0
.proc EjectDisk
    .if SE_ROM
    bne.w EndDiskCall::End
    .endif
    .if FDHD_ROM

    ; If there is a disk, the heads go to the last track first, a second time if they had to find track 0.
    tst.b [DriveRecord::DISK,a1,d1.w]
    ble HeadsMoved
    bsr.w TurnMotorOn::AndWait
    moveq #TRACKS - 1,d6
    bsr.w GoToTrack
    bgt HeadsMoved
    beq MoveHeadsAgain
    bsr.w GoToTrack0
    bmi HeadsMoved
    MoveHeadsAgain:
    moveq #TRACKS - 1,d6
    bsr.w GoToTrack
    HeadsMoved:
    .endif
    bsr.w ForgetCachedTrack
    moveq #0,d0
    bsr.w TurnMotorOff
    bsr.w SelectDrive
    .if FDHD_ROM
    moveq #DriveLine::NO_DISK,d0
    bsr.w ReadDriveLine
    bpl HasDisk
    moveq #0,d0
    bsr.w TurnMotorOff
    bra IsOut
    HasDisk:
    .endif
    move.w #EJECT_DELAY,d0
    bsr.w StartWait
    moveq #DriveCommand::EJECT,d0
    bsr.w SetDriveLine
    .if FDHD_ROM
    tst.b [DiskVariable::IS_ISM,a1]
    bpl StrobeByIwm
    move.b #IsmPhase::DIRECTIONS | IsmPhase::STROBE | IsmPhase::ALL_LINES,[Ism::WRITE_PHASE,a0]
    bra StrobeIsOn
    StrobeByIwm:
    .endif
    tst.b [Iwm::STROBE_ON,a0]
    StrobeIsOn:
    tst.b [DriveRecord::OWN_SPEED,a1,d1.w]
    bmi Watched
    move.w [DiskVariable::EJECT_TIME,a1],d0
    bsr.w StartWait
    .if FDHD_ROM
    tst.b [DiskVariable::IS_ISM,a1]
    bpl EndByIwm
    move.b #IsmPhase::DIRECTIONS | IsmPhase::ALL_LINES,[Ism::WRITE_PHASE,a0]
    bra IsOut
    EndByIwm:
    .endif
    tst.b [Iwm::STROBE_OFF,a0]
    Ejected:
    .if SE_ROM
    bra IsOut
    .else
    move.b [DiskVariable::EJECTED,a1],[DriveRecord::DISK,a1,d1.w]
    CallDone:
    moveq #0,d0
    bra.w EndDiskCall::End
    .endif

    ; A drive that regulates its speed itself needs no long pulse, and the driver looks whether the disk is out.
    Watched:
    .if FDHD_ROM
    tst.b [DiskVariable::IS_ISM,a1]
    bpl PulseByIwm
    move.b #IsmPhase::DIRECTIONS | IsmPhase::ALL_LINES,[Ism::WRITE_PHASE,a0]
    bra PulseEnded
    PulseByIwm:
    .endif
    tst.b [Iwm::STROBE_OFF,a0]
    PulseEnded:
    moveq #EJECT_LOOKS - 1,d3
    LookAgain:
    move.w #EJECT_LOOK_TIME,d0
    bsr.w StartWait
    moveq #DriveLine::NO_DISK,d0
    bsr.w ReadDriveLine
    dbmi d3,LookAgain
    moveq #EJECT_END_TIME,d0
    bsr.w StartWait
    .if SE_ROM
    IsOut:
    move.b [DiskVariable::EJECTED,a1],[DriveRecord::DISK,a1,d1.w]
    moveq #0,d0
    bra.w EndDiskCall::End
    .else
    bra Ejected
    .endif
.endproc
.if SE_ROM

;; <DiskControl::FORMAT> of a hard disk: goes to <FormatHardDisk> if there is such a drive.
.proc StartFormatHardDisk
    bne.w EndDiskCall::End
    bra.w FormatHardDisk
.endproc

;; <DiskControl::VERIFY> of a hard disk: goes to <VerifyHardDisk> if there is such a drive.
.proc StartVerifyHardDisk
    bne.w EndDiskCall::End
    bra.w VerifyHardDisk
.endproc

;; <DiskControl::EJECT> of a hard disk: has <WatchDrives> look at the drive again.
;; In: a1 = <DiskVariables>, d1 = the drive's record in them, a word, d0 = 0, or an error to end with, a word, zero =
;;   set for 0
.proc EjectHardDisk
    bne.w EndDiskCall::End
    clr.b [DriveRecord::DISK,a1,d1.w]
    moveq #0,d0
    bra.w EndDiskCall::End
.endproc
.endif

.if FDHD_ROM
;; The status calls: each one's code and its routine from here, words. A word of 0 ends the table.
StatusTable:
    .dbyt LIST_FORMATS, ListFormats - StatusTable
    .dbyt DRIVE_STATUS, GetDriveStatus - StatusTable
    .dbyt CONTROLLER_STATUS, GetController - StatusTable
    .dbyt 0

;; The driver's status calls, those of <StatusTable>.
;; In: a0 = the request, an <IoParam>
.proc DiskStatus
    moveq #ERROR_STATUS,d0
    lea [StatusTable,pc],a3
    movea.l a3,a4
    bra NextCode
    NextEntry:
    addq.w #2,a3
    NextCode:
    move.w [a3]+,d2
    beq Done
    cmp.w [IoParam::CONTROL_CODE,a0],d2
    bne NextEntry
    bsr.w FindRequestDrive
    bne Done

    ; The routines start with D0 as this error, and the flags for the drive being there.
    moveq #ERROR_NO_DRIVE,d0
    tst.b [DriveRecord::INSTALLED,a1,d1.w]
    lea [IoParam::CONTROL_PARAMETERS,a0],a0
    adda.w [a3],a4
    jsr [a4]
    Done:
    bra.w EndDiskCall::End
.endproc

;; The status call <DRIVE_STATUS>: gives the first <STATUS_WORDS> of the drive's <DriveRecord>.
;; In: a0 = where they go, a1 = <DiskVariables>, d1 = the drive's record in them, a word
;; Out: d0 = 0, a0 = after the words, a1 = after them in the record
;; Keeps: d1-d7, a2-a7
.proc GetDriveStatus
    moveq #STATUS_WORDS,d0
    adda.w d1,a1
    NextWord:
    move.w [a1]+,[a0]+
    subq.w #1,d0
    bgt NextWord
    rts
.endproc

;; The status call <LIST_FORMATS>.
;; In: a0 = the request's parameters, a1 = <DiskVariables>, d1 = the drive's record in them, a word, d0 =
;;   <ERROR_NO_DRIVE>, negative = set if there is no such drive, zero = clear
;; Out: d0 = 0, or <ERROR_NO_DRIVE>, <ERROR_NO_DISK> or <ERROR_PARAMETERS>, a word, d2-d3, a0, a2 = changed
;; Keeps: d1, d4-d7, a1, a3-a7
.proc ListFormats
    ble Checked
    moveq #ERROR_NO_DISK,d0
    cmpi.b #DISK_USED,[DriveRecord::DISK,a1,d1.w]
    blt Checked
    moveq #ERROR_PARAMETERS,d0
    move.w [a0],d2
    Checked:
    ble Return
    cmpi.w #FIRST_HARD_DISK,[DiskVariable::DRIVE,a1]
    blt DiskDrive

    ; A hard disk has one format, all of its blocks, and nothing to say of its tracks.
    move.l [DriveRecord::BLOCKS_LOW,a1,d1.w],d0
    swap d0
    move.w #1,[a0]+
    movea.l [a0],a0
    move.l d0,[a0]+
    move.l #1 << THIS_FORMAT_BIT,[a0]+
    bra Listed

    ; D3 is how many formats there are, and D0 the number of the one that the disk has, from 0.
    DiskDrive:
    lea [FormatList,pc],a2
    moveq #1,d3
    moveq #0,d0
    tst.b [DriveRecord::TWO_HEADS,a1,d1.w]
    bpl CountKnown
    move.b [DriveRecord::TWO_SIDED,a1,d1.w],d0
    neg.b d0
    moveq #2,d3
    tst.b [DriveRecord::SUPER_DRIVE,a1,d1.w]
    bpl CountKnown
    moveq #3,d3
    tst.b [DriveRecord::MFM,a1,d1.w]
    bpl CountKnown
    moveq #2,d0
    tst.b [DriveRecord::HIGH_DENSITY,a1,d1.w]
    bpl CountKnown
    lea [HighDensityFormat,pc],a2
    moveq #0,d0
    moveq #1,d3
    CountKnown:
    cmp.w d3,d2
    ble RoomKnown
    move.w d3,d2
    RoomKnown:
    move.w d2,[a0]+
    subq.w #1,d2
    move.w d2,d3
    sub.w d0,d3
    movea.l [a0],a0
    NextFormat:
    move.l [a2]+,[a0]+
    move.l [a2]+,d0
    cmp.w d2,d3
    bne Store
    bset #THIS_FORMAT_BIT,d0
    Store:
    move.l d0,[a0]+
    dbf d2,NextFormat
    Listed:
    moveq #0,d0
    Return:
    rts
.endproc

;; Of a format's second long, set for the one that the disk has.
THIS_FORMAT_BIT = 30

;; Writes a format of <LIST_FORMATS>: its blocks, and how they are on the disk.
;; Parameters:
;;   sides = how many sides it has
;;   density = <FORMAT_HIGH_DENSITY> for one that can only be on a disk of high density, or else 0
;;   sectors = how many sectors a side of a track has, or 10 for the mean of 12 to 8
.macro DiskFormat sides, density, sectors
    .dbyt 0, (sides) * (sectors) * TRACKS
    .byte FORMAT_PLACES | (density) | (sides), sectors
    .dbyt TRACKS
.endmacro

;; Of a format's second long, in its first byte: the tracks, sides and sectors say something.
FORMAT_PLACES = $80

;; Of that byte, a format for disks of high density.
FORMAT_HIGH_DENSITY = $10

;; The formats of a disk that isn't one of high density: 400 and 800 KB, and 720 KB for a SuperDrive.
FormatList:
    DiskFormat 1, 0, 10
    DiskFormat 2, 0, 10
    DiskFormat 2, 0, MFM_SECTORS

;; The format of a disk of high density.
HighDensityFormat:
    DiskFormat 2, FORMAT_HIGH_DENSITY, HIGH_DENSITY_SECTORS

;; The status call <CONTROLLER_STATUS>.
;; In: a0 = where the long goes, a1 = <DiskVariables>, d1 = the drive's record in them, a word
;; Out: d0 = 0
;; Keeps: d1-d7, a0-a7
.proc GetController
    move.l [DriveRecord::SUPER_DRIVE,a1,d1.w],d0
    move.b [DiskVariable::HAS_SWIM,a1],d0
    move.l d0,[a0]
    moveq #0,d0
    rts
.endproc
.else
;; The driver's status call: gives the first <STATUS_WORDS> of the drive's <DriveRecord>.
;; In: a0 = the request, an <IoParam>, whose <IoParam::CONTROL_CODE> is <DRIVE_STATUS>
.proc DiskStatus
    moveq #ERROR_STATUS,d0
    cmpi.w #DRIVE_STATUS,[IoParam::CONTROL_CODE,a0]
    bne.w EndDiskCall::End
    bsr FindRequestDrive
    bne.w EndDiskCall::End
    lea [IoParam::CONTROL_PARAMETERS,a0],a0
    moveq #STATUS_WORDS,d0
    adda.w d1,a1
    NextWord:
    move.w [a1]+,[a0]+
    subq.w #1,d0
    bgt NextWord
    bra.w EndDiskCall::End
.endproc
.endif

;; Marks the driver as busy, and finds the drive of a request.
;; In: a0 = the request, an <IoParam>
;; Out: d0 = 0, or <ERROR_NO_SUCH_DRIVE>, zero = set for 0, a1 = <DiskVariables>, d1 = the drive's record in them, a
;;   word
;; Keeps: d2-d7, a0, a2-a7
.proc FindRequestDrive
    movea.l [DiskVariables].w,a1
    st [DiskVariable::BUSY,a1]
    move.w [IoParam::VOLUME,a0],d0
    beq NoDrive
    cmpi.w #LAST_DRIVE_NUMBER,d0
    .if FDHD_ROM
    bhi NoDrive
    .else
    bgt NoDrive
    .endif
    move.w [DiskVariable::DRIVE,a1],[DiskVariable::LAST_DRIVE,a1]
    move.w d0,[DiskVariable::DRIVE,a1]
    bsr.w PointToDrive::Record
    moveq #0,d0
    rts
    NoDrive:
    moveq #ERROR_NO_SUCH_DRIVE,d0
    rts
.endproc

;; The driver's reads and writes, through <TransferVector>.
.proc PrimeDisk
    move.l [TransferVector].w,-[a7]
    rts
.endproc

;; Reads or writes blocks, track by track. The position is that of the <DeviceEntry>.
;; In: a0 = the request, an <IoParam>
.proc TransferDisk
    ori #LEVEL_1_HELD,sr
    move.w [IoParam::TRAP,a0],d3
    btst #COMPARE_BIT,[IoParam::POSITION_MODE + 1,a0]
    sne [ComparingRead].w
    bsr FindRequestDrive
    bne.w End
    move.w d3,[DiskVariable::CALL,a1]
    moveq #ERROR_NO_DRIVE,d0
    tst.b [DriveRecord::INSTALLED,a1,d1.w]
    .if FDHD_ROM
    bmi.w End
    .else
    bmi End
    .endif
    .if FDHD_ROM
    tst.b [DiskVariable::HAS_SWIM,a1]
    bpl ChipRight
    bsr.w ChooseDiskChip
    ChipRight:
    .endif
    bsr.w SelectDrive
    .if SE_ROM
    cmpi.w #FIRST_HARD_DISK,[DiskVariable::DRIVE,a1]
    bge.w TransferHardDisk
    .else
    cmpi.w #LAST_DISK_DRIVE,[DiskVariable::DRIVE,a1]
    bgt.w TransferHardDisk
    .endif
    moveq #DriveLine::NO_DISK,d0
    bsr.w ReadDriveLine
    bpl DiskThere
    clr.b [DriveRecord::DISK,a1,d1.w]
    .if FDHD_ROM
    move.b #IsmMode::MOTOR_ON,[Ism::CLEAR_MODE,a0]
    .endif
    tst.b [Iwm::MOTOR_OFF,a0]
    moveq #ERROR_NO_DISK,d0
    bra End
    DiskThere:
    cmpi.b #DISK_USED,[DriveRecord::DISK,a1,d1.w]
    beq CheckWrite

    ; A disk that hasn't been used yet: finds track 0 and the drive's speeds, and whether the disk is protected. The
    ; disk counts as one-sided until one of its sectors is found. So if a write comes before any read, it goes to the
    ; place where a one-sided disk has the block. The Macintosh SE FDHD finds out before that whether it is an MFM disk.
    .if FDHD_ROM
    clr.b [DriveRecord::MFM,a1,d1.w]
    tst.b [DiskVariable::HAS_SWIM,a1]
    bpl ChipIsIwm
    bsr.w ChooseDiskChip
    ChipIsIwm:
    .endif
    bsr.w TurnMotorOn
    bsr.w GoToTrack0
    bmi MotorOffNow
    bsr.w GetSpeeds
    bne MotorOffNow
    moveq #DriveLine::WRITABLE,d0
    bsr.w ReadDriveLine
    spl [DriveRecord::PROTECTED,a1,d1.w]
    .if FDHD_ROM
    clr.b [DriveRecord::TWO_SIDED,a1,d1.w]
    move.b #DISK_USED,[DriveRecord::DISK,a1,d1.w]
    bra.w FindDiskFormat
    .else
    move.b #DISK_USED,[DriveRecord::DISK,a1,d1.w]
    clr.b [DriveRecord::TWO_SIDED,a1,d1.w]
    .endif
    CheckWrite:
    bsr.w CheckReading
    beq SpinUp
    move.w [BufTgFBkNum].w,[DiskVariable::TAG_BLOCK,a1]
    tst.b [DriveRecord::PROTECTED,a1,d1.w]
    bpl SpinUp
    moveq #ERROR_LOCKED_DISK,d0

    ;; Ends the request, and has the motor go off a while later.
    ;; In: a1 = <DiskVariables>, d0 = the result, a word
    EndCall:
    move.w [DiskVariable::MOTOR_ON_TIME,a1],d2
    bra EndWithMotor
    MotorOffNow:
    moveq #0,d2

    ;; Ends the request.
    ;; In: a1 = <DiskVariables>, d0 = the result, a word, d2 = after how many half seconds the motor goes off, a word
    EndWithMotor:
    move.w d0,-[a7]
    move.w d2,d0
    bsr.w TurnMotorOff
    move.w [a7]+,d0
    End:
    andi #LET_INTERRUPTS,sr
    bra.w EndDiskCall::End

    ; Gets the motor going at the speed for the track that the heads are over.
    SpinUp:
    move.w [DriveRecord::TRACK,a1,d1.w],d6
    bsr.w SetTrackSpeed
    bsr.w TurnMotorOn::AndWait

    ; D0 is the next block, D4 is 1 for a disk with two sides, and D2 its number of blocks.
    NextTrack:
    movea.l [a1],a2
    movea.l [DeviceEntry::FIRST_REQUEST,a2],a0
    move.l [DeviceEntry::POSITION,a2],d0
    moveq #DISK_BLOCK_SHIFT,d7
    lsr.l d7,d0
    .if FDHD_ROM
    tst.b [DriveRecord::MFM,a1,d1.w]
    bmi.w FindMfmSector
    .endif
    moveq #0,d4
    tst.b [DriveRecord::TWO_SIDED,a1,d1.w]
    beq Sized
    moveq #1,d4
    Sized:
    moveq #TRACKS * 10 / 8,d2
    lsl.w #3,d2
    lsl.w d4,d2
    cmp.l d2,d0
    blt InDisk
    BadParameters:
    moveq #ERROR_PARAMETERS,d0
    EndWithError:
    bra EndCall

    ; Goes through the zones of 16 tracks from the last one down: D3 is the zone's number of blocks, and D2 its first
    ; one.
    InDisk:
    moveq #7,d3
    lsl.w #4,d3
    lsl.w d4,d3
    moveq #ZONE_TRACKS,d5
    lsl.w d4,d5
    ZoneBefore:
    add.w d5,d3
    sub.l d3,d2
    cmp.l d2,d0
    blt ZoneBefore

    ; Then the track in the zone: D3 is the number of blocks in a track, and D5 the track.
    lsr.w #4,d3
    moveq #-1,d5
    TrackAfter:
    add.w d3,d2
    addq.w #1,d5
    cmp.w d2,d0
    bge TrackAfter

    ; A side has D3 sectors, and the zone's first track is 16 * (12 - D3).
    lsr.w d4,d3
    moveq #MOST_SECTORS,d6
    sub.w d3,d6
    lsl.w #4,d6
    add.w d6,d5

    ; The side.
    move.l d4,d6
    sub.w d3,d2
    cmp.l d2,d0
    bge SideFound
    sub.w d3,d2
    moveq #0,d6
    SideFound:
    tst.b d6
    beq SetTrack
    bset #SIDE_1_BIT,d5
    tst.b [DriveRecord::TWO_HEADS,a1,d1.w]
    bne SetTrack
    moveq #ERROR_ONE_HEAD,d0
    bra EndWithError

    ; D0 is the first sector, D3 how many there are from it to the last, and D5 how many blocks are left to do. D6 is
    ; other than 0 if the request goes on after this track.
    SetTrack:
    move.w d5,[DiskVariable::TRACK,a1]
    sub.w d2,d0
    sub.w d0,d3
    move.w d0,[DiskVariable::FIRST_SECTOR,a1]
    move.l [IoParam::COUNT,a0],d5
    move.l [IoParam::ACTUAL,a0],d2
    sub.l d2,d5
    lsr.l d7,d5
    beq BadParameters
    cmp.w d5,d3
    slt d6
    ble SetSectors
    move.w d5,d3
    SetSectors:
    moveq #0,d5
    move.w d0,d4
    move.w d3,-[a7]
    NextSector:
    bset d0,d5
    addq.w #1,d0
    subq.w #1,d3
    bne NextSector
    move.w [a7]+,d3
    move.l d5,[DiskVariable::SECTORS,a1]
    movea.l [IoParam::BUFFER,a0],a3
    adda.l d2,a3
    move.l a3,[DiskVariable::BUFFER,a1]
    lsr.l d7,d2
    move.w d2,[DiskVariable::BLOCK,a1]
    move.b [DiskVariable::RECALIBRATIONS,a1],[DiskVariable::RECALIBRATIONS_LEFT,a1]
    clr.b [DiskVariable::FILLS_CACHE,a1]
    bsr.w CheckReading
    beq Reading

    ; A write: the sectors aren't as in the cache any more.
    bsr.w CheckCachedTrack
    bne FromDisk
    move.l d5,d0
    not.l d0
    and.l d0,[DiskVariable::CACHED_SECTORS,a1]
    .if SE_ROM = 0
    bsr.w ChooseCaching
    .endif
    FromDisk:
    bra.w StartTrack
    Reading:
    tst.b [ComparingRead].w
    bne FromDisk
    bsr.w CheckCachedTrack
    bne.w NewTrack

    ; Which of the sectors are in the cache? D7 is a block's bytes, and A4 a sector's place in the cache.
    move.l d5,d2
    and.l [DiskVariable::CACHED_SECTORS,a1],d2
    .if FDHD_ROM
    beq.w RestFromDisk
    .else
    beq RestFromDisk
    .endif
    moveq #2,d7
    asl.l #8,d7
    move.w d4,d0
    .if FDHD_ROM
    tst.b [DriveRecord::MFM,a1,d1.w]
    bpl FromZero
    subq.w #1,d0
    FromZero:
    .endif
    mulu #CACHED_SECTOR_BYTES,d0
    movea.l [DiskVariable::CACHE,a1],a4
    adda.w d0,a4
    NextCached:
    btst d4,d2
    beq NotCached
    bclr d4,d5
    movem.l a0-a1,-[a7]
    tst.l [DiskVariable::TAG_BUFFER,a1]
    beq NoTagBuffer
    move.w d4,d0
    sub.w [DiskVariable::FIRST_SECTOR,a1],d0
    add.w [DiskVariable::BLOCK,a1],d0
    mulu #TAG_BYTES,d0
    movea.l [DiskVariable::TAG_BUFFER,a1],a1
    adda.l d0,a1
    bra CopyTags
    NoTagBuffer:
    lea [BufTgFNum].w,a1
    CopyTags:
    movea.l a4,a0
    move.l [a0]+,[a1]+
    move.l [a0]+,[a1]+
    move.l [a0]+,[a1]+
    movea.l a3,a1
    move.l d7,d0
    Trap BlockMove
    movem.l [a7]+,a0-a1
    addq.w #1,[DiskVariable::CACHE_HITS,a1]
    add.l d7,[DeviceEntry::POSITION,a2]
    add.l d7,[IoParam::ACTUAL,a0]
    NotCached:
    adda.l d7,a3
    adda.l d7,a4
    adda.w #TAG_BYTES,a4
    addq.w #1,d4
    subq.w #1,d3
    bne NextCached
    move.l d5,[DiskVariable::SECTORS,a1]
    bne RestFromDisk
    move.l [IoParam::ACTUAL,a0],d0
    cmp.l [IoParam::COUNT,a0],d0
    blt.w NextTrack
    moveq #0,d0
    bra.w EndCall
    RestFromDisk:
    bsr ChooseCaching
    bra StartTrack
    NewTrack:
    bsr ChooseCaching
    bne StartTrack
    move.w [DiskVariable::DRIVE,a1],[DiskVariable::CACHED_DRIVE,a1]
    move.w [DiskVariable::TRACK,a1],[DiskVariable::CACHED_TRACK,a1]
    clr.l [DiskVariable::CACHED_SECTORS,a1]
    bra StartTrack
.endproc

;; Decides if the other sectors of the track go into the cache: if the cache is on, the request is not asynchronous, and
;; it ends on this track.
;; In: a1 = <DiskVariables>, d6 = other than 0 if the request goes on after this track, a byte
;; Out: zero = set to fill the cache, DiskVariable::FILLS_CACHE = $FF for that, d6 = 1 if the cache is off
;; Keeps: d0-d5, d7, a0-a7
.proc ChooseCaching
    tst.b [DiskVariable::CACHE_ON,a1]
    beq Off
    btst #ASYNCHRONOUS_BIT,[DiskVariable::CALL,a1]
    bne Decided
    tst.b d6
    Decided:
    seq [DiskVariable::FILLS_CACHE,a1]
    rts
    Off:
    moveq #1,d6
    bra Decided
.endproc

;; Checks if the track is the one in the cache.
;; In: a1 = <DiskVariables>
;; Out: zero = set if it is, d0 = changed
;; Keeps: d1-d7, a0-a7
.proc CheckCachedTrack
    tst.b [DiskVariable::CACHE_ON,a1]
    beq Another
    move.w [DiskVariable::CACHED_DRIVE,a1],d0
    beq Another
    cmp.w [DiskVariable::DRIVE,a1],d0
    bne Another
    move.w [DiskVariable::TRACK,a1],d0
    sub.w [DiskVariable::CACHED_TRACK,a1],d0
    beq Done
    Another:
    moveq #-1,d0
    Done:
    rts
.endproc

;; Goes to <TransferTrack> through <TransferTrackVector>.
.proc StartTrack
    move.l [TransferTrackVector].w,-[a7]
    rts
.endproc

;; Moves the heads to the track, checks the drive's speed, and reads or writes the sectors that are wanted, in the order
;; in which they go by. Then it goes on with the request's next track, or ends it.
;; In: a1 = <DiskVariables>, d1 = the drive's record in them, a word
.proc TransferTrack
    move.b [DiskVariable::SPEED_TRIES,a1],[DiskVariable::SPEEDS_LEFT,a1]
    CheckTrack:
    move.w [DiskVariable::TRACK,a1],d6
    bsr.w GoToTrack
    bmi GoToFailed
    move.b [DiskVariable::READ_TRIES,a1],[DiskVariable::READS_LEFT,a1]
    .if SE_ROM
    tst.b [DriveRecord::OWN_SPEED,a1,d1.w]
    bmi SpeedChecked
    .endif

    ; A2 is the time in the <ZoneSpeed> for the track.
    lsr.w #4,d6
    lsl.w #3,d6
    lea [DriveRecord::SPEEDS,a1,d1.w],a2
    lea [ZoneSpeed::TIME,a2,d6.w],a2
    move.l [Ticks].w,d2
    move.l [a2],d0
    beq Measure
    sub.l d2,d0
    neg.l d0
    cmp.l [DiskVariable::SPEED_CHECK_TICKS,a1],d0
    blt SpeedChecked

    ; It is long since the speed was measured, or it never was. D4 is what is measured, and D0 how much to change the
    ; speed.
    Measure:
    move.l d2,[a2]
    lea [Measured,pc],a3
    bra.w MeasureAt::MeanSpeed
    Measured:
    bmi GoToFailed
    move.w -[a2],d0
    lea [SpeedLimits,pc],a0
    lsr.w #1,d6
    adda.w d6,a0
    cmp.w [a0]+,d4
    bgt WrongSpeed
    neg.w d0
    cmp.w [a0],d4
    bgt SpeedChecked
    WrongSpeed:
    .if SE_ROM = 0
    tst.b [DriveRecord::OWN_SPEED,a1,d1.w]
    bmi Again
    .endif
    sub.w d0,-[a2]
    clr.l [ZoneSpeed::TIME,a2]
    Again:
    addq.w #1,[DriveRecord::SPEED_CHANGES,a1,d1.w]
    subq.b #1,[DiskVariable::SPEEDS_LEFT,a1]
    bpl CheckTrack
    moveq #ERROR_SPEED,d0
    GoToFailed:
    bra.w WrongTrack::Recalibrate

    ; The next sector.
    SpeedChecked:
    move.b [DiskVariable::SEARCH_TRIES,a1],[DiskVariable::SEARCHES_LEFT,a1]

    ; Finds its address: D1 is its track, D2 its number, and D3 its format.
    NextAddress:
    move.w d1,d6
    FarCall ReadAddress
    bmi.w TransferFailed
    cmp.w [DiskVariable::TRACK,a1],d1
    bne.w WrongTrack
    move.w d2,[DiskVariable::SECTOR,a1]
    move.w d2,[DiskSector].w
    move.l [DiskVariable::SECTORS,a1],d0
    btst d2,d0
    bne.w WantedSector
    tst.b [DiskVariable::FILLS_CACHE,a1]
    beq.w PassSector
    move.l [DiskVariable::CACHED_SECTORS,a1],d0
    btst d2,d0
    bne.w PassSector

    ; It isn't wanted, but isn't in the cache yet. A program's own routine for sectors can't be used for that.
    .if FDHD_ROM
    lea [Far::ReadSectorData,pc],a0
    .else
    lea [ReadSectorData,pc],a0
    .endif
    cmpa.l [ReadSectorVector].w,a0
    sne [DiskVariable::FILLS_CACHE,a1]
    bne.w PassSector
    move.w d2,d1
    .if FDHD_ROM
    tst.b [DriveRecord::MFM,a1,d6.w]
    bpl FromZero
    subq.w #1,d2
    FromZero:
    .endif
    mulu #CACHED_SECTOR_BYTES,d2
    movea.l [DiskVariable::CACHE,a1],a0
    adda.l d2,a0
    adda.w #TAG_BYTES,a0
    FarCall ReadSector
    .if FDHD_ROM
    bsr.w PointToDrive::Record
    move.w d1,d6
    tst.w d0
    .else
    movea.l [DiskVariables].w,a1
    .endif
    spl [DiskVariable::FILLS_CACHE,a1]
    bmi CacheRead

    ; Its tags too.
    addq.w #1,[DiskVariable::CACHE_READS,a1]
    move.w [DiskVariable::SECTOR,a1],d2
    movea.l [DiskVariable::CACHE,a1],a0
    move.w d2,d1
    .if FDHD_ROM
    tst.b [DriveRecord::MFM,a1,d6.w]
    bpl PlaceFromZero
    subq.w #1,d1
    PlaceFromZero:
    .endif
    mulu #CACHED_SECTOR_BYTES,d1
    adda.l d1,a0
    lea [BufTgFNum].w,a2
    move.l [a2]+,[a0]+
    move.l [a2]+,[a0]+
    move.l [a2]+,[a0]+
    move.l [DiskVariable::CACHED_SECTORS,a1],d4
    bset d2,d4
    move.l d4,[DiskVariable::CACHED_SECTORS,a1]
    CacheRead:
    bset #NO_PAUSE_BIT,[DiskPauses].w
    bne NoPause
    move.w [DiskVariable::SECTOR_TIME,a1],d0
    .if FDHD_ROM
    tst.b [DriveRecord::MFM,a1,d6.w]
    bpl TimeKnown
    moveq #MFM_SECTOR_TIME,d0
    TimeKnown:
    .endif
    bsr.w StartDiskTimer
    bsr.w FinishPolling
    bsr.w WaitWithTimer::Return
    bra ToNextSector
    NoPause:
    bsr.w FinishPolling
    andi #LET_INTERRUPTS,sr
    ToNextSector:
    bra.w SpeedChecked

    ; A sector that is wanted. A0 is where its data is, and D0 the block's number in the request, for the tags.
    WantedSector:
    cmpi.b #ONE_SIDED_FORMAT,d3
    sgt [DriveRecord::TWO_SIDED,a1,d6.w]
    sub.w [DiskVariable::FIRST_SECTOR,a1],d2
    move.w d2,d1
    asl.l #8,d1
    add.l d1,d1
    add.l [DiskVariable::BUFFER,a1],d1
    movea.l d1,a0
    move.w [DiskVariable::BLOCK,a1],d1
    add.w d2,d1
    move.w d1,d0
    add.w d1,d1
    add.w d0,d1
    asl.w #2,d1
    move.w d1,[DiskVariable::TAG_OFFSET,a1]

    ; A write, with the tags of the buffer, or those of the block before with the file's block set.
    bsr.w CheckReading
    beq ReadIt
    move.l [DiskVariable::TAG_BUFFER,a1],d3
    beq NumberTags
    movea.l d3,a1
    adda.w d1,a1
    lea [BufTgFNum].w,a2
    move.l [a1]+,[a2]+
    move.l [a1]+,[a2]+
    move.l [a1]+,[a2]+
    bra WriteIt
    NumberTags:
    add.w [DiskVariable::TAG_BLOCK,a1],d0
    move.w d0,[BufTgFBkNum].w
    WriteIt:
    bsr.w WriteSector
    bmi.w TransferFailed
    bra SectorDone
    ReadIt:
    FarCall ReadSector
    bmi.w TransferFailed
    movea.l [DiskVariables].w,a1
    move.l [DiskVariable::TAG_BUFFER,a1],d0
    beq SectorDone
    movea.l d0,a0
    adda.w [DiskVariable::TAG_OFFSET,a1],a0
    lea [BufTgFNum].w,a2
    move.l [a2]+,[a0]+
    move.l [a2]+,[a0]+
    move.l [a2]+,[a0]+
    SectorDone:
    bsr.w PointToDrive::Record
    move.l [DiskVariable::SECTORS,a1],d4
    move.w [DiskVariable::SECTOR,a1],d2
    bclr d2,d4
    move.l d4,[DiskVariable::SECTORS,a1]
    movea.l [a1],a2
    movea.l [DeviceEntry::FIRST_REQUEST,a2],a0
    moveq #2,d3
    asl.l #8,d3
    add.l d3,[DeviceEntry::POSITION,a2]
    add.l d3,[IoParam::ACTUAL,a0]
    move.l [IoParam::COUNT,a0],d3
    sub.l [IoParam::ACTUAL,a0],d3
    bset #NO_PAUSE_BIT,[DiskPauses].w
    beq Pause
    bsr CheckReading
    beq NoPauseNow
    tst.l d4
    .if FDHD_ROM
    bne PauseIfGcr
    .else
    bne Pause
    .endif

    ; The track's last sector is written. The heads mustn't move while the erase head is still on.
    NearCall FinishPolling
    moveq #ERASE_TIME,d0
    bsr.w StartWait
    bra Go
    .if FDHD_ROM
    PauseIfGcr:
    .if CLASSIC_ROM

    ; This one goes by the drive instead: it leaves out the pause for each drive that <OpenDisk> takes.
    tst.b [DriveRecord::OWN_SPEED,a1,d1.w]
    .else
    tst.b [DriveRecord::MFM,a1,d6.w]
    .endif
    bmi NoPauseNow
    .endif
    Pause:
    move.w [DiskVariable::SECTOR_TIME,a1],d0
    .if CLASSIC_ROM
    tst.b [DriveRecord::MFM,a1,d1.w]
    .elseif FDHD_ROM
    tst.b [DriveRecord::MFM,a1,d6.w]
    .endif
    .if FDHD_ROM
    bpl PauseKnown
    moveq #MFM_SECTOR_TIME,d0
    PauseKnown:
    .endif
    bsr.w StartDiskTimer
    NearCall FinishPolling
    bsr.w WaitWithTimer::Return
    bra Go
    NoPauseNow:
    NearCall FinishPolling
    andi #LET_INTERRUPTS,sr
    Go:
    move.l d4,d0
    bne.w SpeedChecked
    tst.l d3
    bgt.w TransferDisk::NextTrack

    ; All is done, unless the disk has a side that the drive can't read.
    tst.b [DriveRecord::TWO_SIDED,a1,d1.w]
    beq EndCall
    tst.b [DriveRecord::TWO_HEADS,a1,d1.w]
    bne EndCall
    moveq #ERROR_ONE_HEAD,d0
    EndCall:
    bra.w TransferDisk::EndCall
.endproc

;; Checks if the request is a read.
;; In: a1 = <DiskVariables>
;; Out: zero = set for a read
;; Keeps: d0-d7, a0-a7
.proc CheckReading
    cmpi.b #READ_CALL,[DiskVariable::CALL + 1,a1]
    rts
.endproc

;; Gives the bytes that came to serial port A meanwhile, which are on the stack, to the serial driver's routine in
;; <DiskHook>, and takes them off the stack.
;; In: (a7) = the return address and, after it, the bytes, as <PreparePolling> has counted them
;; Out: a1 = <DiskVariables>, d1 = the drive's record in them, a word, a4 = the return address, (a7) = what was before
;;   the bytes
;; Keeps: d0, d2-d3, a0
.proc FinishPolling
    movea.l [a7]+,a4
    pea [Given,pc]
    move.l [DiskHook].w,-[a7]
    beq NoHook
    movea.l [DiskVariables].w,a1
    movem.l d0/d2-d3/a0/a4,[DiskVariable::REGISTERS,a1]
    rts
    Given:
    bsr.w PointToDrive::Record
    movem.l [DiskVariable::REGISTERS,a1],d0/d2-d3/a0/a4
    jmp [a4]
    NoHook:
    movea.l [PolledBytesEnd].w,a7
    bsr.w PointToDrive::Record
    jmp [a4]
.endproc

;; Goes on after an error of a sector: reads it again, a few times, and then, or at once after a write, starts the track
;; again from track 0.
;; In: d0 = the error, a word, (a7) = the bytes from the serial port
.proc TransferFailed
    bsr FinishPolling
    andi #LET_INTERRUPTS,sr
    addq.w #1,[DiskVariable::ERRORS,a1]
    addq.w #1,[DriveRecord::ERRORS,a1,d1.w]
    tst.b [DiskVariable::RECALIBRATIONS_LEFT,a1]
    beq ReadAgain
    bsr CheckReading
    bne WrongTrack::Recalibrate
    ReadAgain:
    subq.b #1,[DiskVariable::READS_LEFT,a1]
    bpl.w TransferTrack::SpeedChecked
    bra WrongTrack::Recalibrate
.endproc

;; Goes on after a sector that isn't wanted: waits for the next one, but not for ever.
.proc PassSector
    movea.l [DiskVariables].w,a1
    move.w [DiskVariable::SECTOR_TIME,a1],d0
    .if FDHD_ROM
    tst.b [DriveRecord::MFM,a1,d6.w]
    bpl TimeKnown
    moveq #MFM_SECTOR_TIME,d0
    TimeKnown:
    .endif
    bsr.w StartDiskTimer
    bsr FinishPolling
    bsr.w WaitWithTimer::Return
    addq.l #1,[RndSeed].w
    moveq #ERROR_NO_SECTOR,d0
    subq.b #1,[DiskVariable::SEARCHES_LEFT,a1]
    bmi WrongTrack::Recalibrate
    bra.w TransferTrack::NextAddress
.endproc

;; Goes on after a sector of another track.
.proc WrongTrack
    bsr FinishPolling
    moveq #ERROR_WRONG_TRACK,d0

    ;; Moves the heads to track 0 and starts the track again, unless that has been done often enough.
    ;; In: a1 = <DiskVariables>, d0 = the error, a word
    Recalibrate:
    andi #LET_INTERRUPTS,sr
    subq.b #1,[DiskVariable::RECALIBRATIONS_LEFT,a1]
    ble GiveUp
    bsr.w GoToTrack0
    bmi GiveUp
    bsr.w GetSpeeds
    bpl.w StartTrack
    GiveUp:
    bra.w TransferTrack::EndCall
.endproc

;; Where the drives' records are in <DiskVariable>: a word for each drive from 1 on, and one for a drive after the last,
;; which only <OpenDisk> uses. In the Macintosh SE it goes by the drive itself, from `DiskVariable::DRIVES`, and there
;; is none after the last.
DriveRecords:
    .dbyt DiskVariable::FIRST_DRIVE, DiskVariable::SECOND_DRIVE
    .if SE_ROM
    .dbyt DiskVariable::THIRD_DRIVE, DiskVariable::HARD_DISKS, DiskVariable::HARD_DISKS + DriveRecord::HARD_DISK_SIZE
    .else
    .repeat 4, Disk
    .dbyt DiskVariable::HARD_DISKS + Disk * DriveRecord::HARD_DISK_SIZE
    .endrepeat
    .dbyt DiskVariable::HARD_DISKS + 3 * DriveRecord::HARD_DISK_SIZE
    .endif
