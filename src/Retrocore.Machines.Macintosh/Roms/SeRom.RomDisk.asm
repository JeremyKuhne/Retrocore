; retrocore: style=strict
;; Macintosh Classic ROM: the driver of the disk in the ROM ($43E1BE-$43E9F5)
;;
;; The second half of the Macintosh Classic's ROM is a disk with a small system, for starting without another disk.
;; `.EDisk` makes it a drive. It takes more than the ROM needs: it looks for disks at each 64 KB from the ROM's start to
;; $4FFFFF, and has parts for a disk in memory that can be written, whose kind of drive here only has a number.
;;
;; A disk in memory starts with a <DiskHeader>. The blocks after it are packed one by one in one of three ways, and
;; <DiskHeader::MAP> says for each where it is and which way it is packed. The ROM's own disk has some of its blocks in
;; the first half, in the place of the Macintosh SE's pictures of its makers.
;;
;; That disk is Apple's system, version 6.0.3, and isn't in this source: a computer with this ROM doesn't find one.

;; What a disk in memory starts with, as offsets. What isn't known is 0, and so is a place that isn't there. Places are
;; from the disk's start on.
.enum DiskHeader
    ;; What <DiskSignature> has.
    SIGNATURE = $80
    ;; How many bytes there are for the disk, with this.
    SIZE = $90
    ;; When it was formatted, as <Time> has it, and <Ticks>.
    TIME = $94
    TICKS = $98
    ;; For a packed disk, a long for each block: the way that it is packed, <ReadRomDisk::Ways>, in the high byte, and
    ;; its place, from <DiskHeader::BLOCKS> on, in the others, below 0 for a block before that. For one in memory that
    ;; can be written, the sums of its blocks, longs.
    MAP = $9C
    ;; The blocks, and their end.
    BLOCKS = $A0
    END = $A4
    ;; The icon of the disk, that of the drive, and a string that says where it is.
    MEDIA_ICON = $A8
    ICON = $AC
    WHERE = $B0
    ;; What kind of drive it is, a long, as <DiskControl::DRIVE_INFO> gives it.
    INFO = $B4
.endenum

;; What the driver has of a disk, as offsets from the disk's <Drive> in the drive queue, which is at its end. The
;; addresses are those that a <RomDriveStart> has, or the header's once that has been read.
.enum RomDrive
    ;; A long and an address that nothing uses.
    FIRST = -$38
    TEMPLATE = -$34
    ;; The address of the <DiskHeader>.
    START = -$30
    ;; The header's times.
    TIME = -$2C
    TICKS = -$28
    ;; The addresses that the header has places for.
    MAP = -$24
    BLOCKS = -$20
    END = -$1C
    MEDIA_ICON = -$18
    ICON = -$14
    WHERE = -$10
    ;; The header's long for the kind of drive. The fourth byte is <ROM_DISK_KIND> or <RAM_DISK_KIND>.
    INFO = -$0C
    INFO_KIND = -9
    ;; Bit 0 is set once the event for the disk has been posted.
    FLAGS = -8
    ;; What <RomDrive::DISK> gets when the disk is there: a byte.
    DISK_STATE = -7
    ;; Whether the disk was there the last eight times: a bit for each, the last one lowest.
    SEEN = -6
    ;; These four are as in a <DriveRecord>: what the status call <DRIVE_STATUS> gives starts here.
    PROTECTED = -4
    DISK = -3
    INSTALLED = -2
    SIDES = -1
.endenum

;; How many bytes a <RomDrive> has, with its <Drive>.
ROM_DRIVE_BYTES = $48

;; How many bytes are from the first of a <RomDrive>'s to its <Drive>.
ROM_DRIVE_BEFORE = $38

;; The bit of <RomDrive::FLAGS> for an event that has been posted.
POSTED_BIT = 0

;; What <RomDrive::INFO_KIND> has for a disk in the ROM, and for one in memory.
ROM_DISK_KIND = $11
RAM_DISK_KIND = $10

;; The driver's variables, as offsets from their address, which is at <DeviceEntry::STORAGE>.
.enum RomDiskVariable
    ;; What is called before each call and before each read: six bytes each, with an RTS, for a program to put a jump
    ;; there.
    BEFORE_CALL = 0
    BEFORE_READ = 6
    ;; The address of the driver's <DeviceEntry>.
    ENTRY = $0C
    ;; How many calls are under way: a byte.
    CALLS = $10
    ;; The <Task> that looks for the disks at the vertical blanking.
    TASK = $12
    ;; Where <DiskControl::ICON> and <DiskControl::MEDIA_ICON> put the icon with its mask, and the string after them.
    ICON = $20
    WHERE = $0120
    ;; What the status call <ROM_DISK_STATUS> gives: what D6 was when the driver was opened.
    OPENED = $0140
    ;; How many bytes this has.
    SIZE = $0144
.endenum

;; A status call of `.EDisk` only, 'ED': gives <RomDiskVariable::OPENED>.
ROM_DISK_STATUS = $4544

;; A control call of `.EDisk` only, 'PM': writes 16 bytes from the address in the parameters, and the four bytes after
;; that address, to the clock chip.
WRITE_SETTINGS = $504D

;; What `.EDisk` takes.
ROM_DISK_TAKES = RomDriver::READS | RomDriver::WRITES | RomDriver::CONTROLS | RomDriver::ANSWERS

;; The last number that a drive before those of `.EDisk` has at least.
LAST_OTHER_DRIVE = 5

;; Where disks are looked for: at every 64 KB up to here.
ROM_DISKS_STEP = $010000
RomDisksEnd = $500000

;; How often <StartRomDisk> looks at the drives at once, for them to have their disks: four times what it takes.
FIRST_LOOKS = 8

;; How many ticks there are from one look at the drives to the next.
LOOK_TICKS = 17

;; The bits of <RomDrive::SEEN> that count.
SEEN_BITS = %00000111

;; The one block of the ROM's disk that can be written, by its place on the disk. The network's settings are in it: the
;; file AppleShare Prep has the name of a server and its volume there. They are kept in the clock chip instead.
SETTINGS_BLOCK = 113 * DISK_BLOCK_BYTES

;; What <SETTINGS_BLOCK> has of the settings, as offsets.
.enum SettingsBlock
    ;; What comes before the settings: how many bytes there are and how many entries, a long, and a word for the first
    ;; entry's kind. Without an entry only the first is there.
    HEAD = $0102
    ENTRIES = $0104
    KIND = $0108
    ;; The settings, by the pieces in which the clock chip has them.
    FLAGS = $010B
    TIMES = $0110
    SERVER = $011A
    ZONE = $013A
    USER = $015B
    VOLUME = $018A
.endenum

;; What <SettingsBlock::HEAD> has with an entry and without.
SETTINGS_ENTRY = $A20001
NO_SETTINGS_ENTRY = $020000

;; The clock chip's places for the settings: how many bytes, and from where on.
FLAGS_PLACE = 1 << 16 | $66
TIMES_PLACE = 10 << 16 | $5C
SERVER_PLACE = 32 << 16 | $20
ZONE_PLACE = 32 << 16 | $8B
USER_PLACE = 32 << 16 | $BD
VOLUME_PLACE = 27 << 16 | $40

;; How many bytes from <RomDrive::PROTECTED> on the status call <DRIVE_STATUS> gives, after a word.
DRIVE_STATUS_BYTES = 20

;; How many longs <DiskHeader::SIGNATURE> has.
SIGNATURE_LONGS = 4

;; How many places there are in the header, from <DiskHeader::MAP> to <DiskHeader::WHERE>.
HEADER_PLACES = 6

;; How many bytes <UnpackRows> unpacks at a time.
ROW_BYTES = 64

;; How many of a block's bytes <UnpackFrequent> has the short form for, and the bits of that form and of the other.
FREQUENT_BYTES = 16
FREQUENT_BITS = 5
OTHER_BITS = 9

;; Set in the status register, this holds the interrupts up to level 4.
UP_TO_LEVEL_4 = $0400

;; The 68000's vector for a bus error.
BusErrorVector = $08

;; The bytes of an icon with its mask.
ICON_AND_MASK_BYTES = 256

;; The most characters of <RomDrive::WHERE> that count, with their number.
WHERE_BYTES = 32

;; What the test of memory for a new disk is called with: test 5, <TestMemoryDown>, once.
MEMORY_TEST = 5 << 8 | 1

;; How much memory each call tests.
TESTED_BYTES = $4000

;; An entry in <RomDiskStatusCalls> or <RomDiskControlCalls>. The search goes on after an entry before it uses it.
;; Parameters:
;;   call = the call's number
;;   routine = its routine
.macro RomDiskCall call, routine
    .dbyt routine - * - 4, call
.endmacro

;; A place, from after this word on.
;; Parameters:
;;   target = the place
.macro FromHere target
    .dbyt target - * - 2
.endmacro

;; What a <RomDrive> starts with, as <MakeRomDrive> takes it: a long, then where these are, <RomDrive::TEMPLATE>,
;; <RomDrive::MEDIA_ICON>, <RomDrive::ICON> and <RomDrive::WHERE>, and last <RomDrive::INFO>, <RomDrive::FLAGS> and
;; <RomDrive::DISK_STATE>.
;; Parameters:
;;   kind = <ROM_DISK_KIND>
;;   place = 4 for the first drive, and 12 for the others
.macro RomDriveStart kind, place
    Long 0
    .dbyt 0
    FromHere RomDiskIcon
    FromHere RomDiskIcon
    FromHere WhereRomDisk
    Long place << 8 | kind
    .byte 2, 8
.endmacro

;; The driver `.EDisk`, a <DriverHeader>.
RomDiskDriver:
    DriverStart RomDiskDriver, ROM_DISK_TAKES, StartRomDisk, ReadRomDisk, ControlRomDisk, RomDiskStatus, CloseRomDisk

;; The name in its header.
RomDiskDriverName:
    .byte 6, ".EDisk", 0

;; The status calls, and the error for others.
RomDiskStatusCalls:
    RomDiskCall LIST_FORMATS, ListRomDiskFormats
    RomDiskCall DRIVE_STATUS, GiveRomDriveStatus
    RomDiskCall ROM_DISK_STATUS, GiveOpenedValue
    Long ERROR_STATUS & $FFFFFFFF

;; The control calls, <DiskControl> but for the first and the last, and the error for others.
RomDiskControlCalls:
    RomDiskCall 1, EndRomDiskCalls
    RomDiskCall DiskControl::VERIFY, VerifyRomDisk
    RomDiskCall DiskControl::FORMAT, FormatRomDisk
    RomDiskCall DiskControl::EJECT, EjectRomDisk
    RomDiskCall DiskControl::ICON, GetRomDriveIcon
    RomDiskCall DiskControl::MEDIA_ICON, GetRomDiskIcon
    RomDiskCall DiskControl::DRIVE_INFO, GetRomDriveInfo
    RomDiskCall WRITE_SETTINGS, WriteRomDiskSettings
    Long ERROR_CONTROL & $FFFFFFFF

;; What the first disk's <RomDrive> starts with.
FirstRomDrive:
    RomDriveStart ROM_DISK_KIND, 4

;; The same for the disks after it.
NextRomDrive:
    RomDriveStart ROM_DISK_KIND, 12

;; Opens `.EDisk`: finds the disks, makes a drive for each, and starts the task that looks at them.
;; In: a0 = the request, an <IoParam>, a1 = the driver's <DeviceEntry>
;; Out: d0 = 0, or <ERROR_OPEN> if there is no disk, a word, which is also in the request's <IoParam::RESULT>, d1-d4,
;;   d7, a1-a4, a6 = changed
.proc StartRomDisk
    move.l a0,-[a7]

    ; D7 has the driver's reference number in its high word, and the last drive's number in its low one.
    move.l [DeviceEntry::REFERENCE,a1],d7
    move.w #LAST_OTHER_DRIVE,d7
    move.l [DrvQHdr + Queue::HEAD].w,d0
    beq NumberKnown
    NextOther:
    movea.l d0,a0
    cmp.w [Drive::NUMBER,a0],d7
    bcc NotHigher
    move.w [Drive::NUMBER,a0],d7
    NotHigher:
    move.l [a0],d0
    bne NextOther
    NumberKnown:
    addq.w #1,d7
    lea [FirstRomDrive,pc],a6
    movea.l [ROMBase].w,a2

    ; Looks for the disks.
    NextPlace:
    bsr.w FindRomDisk
    bne NotHere
    moveq #0,d1

    ; The disk's addresses until its header has been read: no size.
    move.l a2,d2
    move.l a2,d3
    bsr MakeRomDrive
    lea [NextRomDrive,pc],a6
    NotHere:
    adda.l #ROM_DISKS_STEP,a2
    cmpa.l #RomDisksEnd,a2
    bcs NextPlace

    ; Goes on only if one of the drives is this driver's.
    moveq #ERROR_OPEN,d0
    swap d7
    lea [DrvQHdr + Queue::HEAD].w,a0
    NextDrive:
    move.l [a0],d1
    beq Opened
    movea.l d1,a0
    cmp.w [Drive::DRIVER,a0],d7
    bne NextDrive

    ; Makes the variables.
    move.l #RomDiskVariable::SIZE,d0
    Trap NewPtr, IN_SYSTEM | CLEAR
    movea.l a0,a2
    move.l a2,[DeviceEntry::STORAGE,a1]
    move.l a1,[RomDiskVariable::ENTRY,a2]
    move.w [Return,pc],[a2]
    move.w [Return,pc],[RomDiskVariable::BEFORE_READ,a2]
    move.l d6,[RomDiskVariable::OPENED,a2]

    ; Looks at the drives at once, for the disks to be there when the system starts.
    lea [LookAtRomDrives,pc],a4
    moveq #FIRST_LOOKS - 1,d4
    LookAgain:
    lea [RomDiskVariable::TASK,a2],a0
    jsr [a4]
    dbf d4,LookAgain
    lea [RomDiskVariable::TASK,a2],a0
    addq.w #1,[Task::TYPE,a0]
    move.l a4,[Task::ROUTINE,a0]
    Trap VInstall
    moveq #0,d0
    Opened:
    movea.l [a7]+,a0
    move.w d0,[IoParam::RESULT,a0]
    Return:
    rts
.endproc

;; Makes a <RomDrive> for a disk, and adds it to the drive queue.
;; In: a2 = the disk, d1 = its <RomDrive::MAP>, or 0, d2-d3 = <RomDrive::BLOCKS> and <RomDrive::END>, d7 = the driver's
;;   reference number and the drive's number, words, a6 = <FirstRomDrive> or <NextRomDrive>, zero = clear, or set to
;;   make none
;; Out: d7 = with the next drive's number, a6 = after the entry, d0-d1, a0, a3-a4 = changed
;; Keeps: d2-d6, a1-a2, a5, a7
.proc MakeRomDrive
    beq NextNumber
    moveq #ROM_DRIVE_BYTES,d0
    Trap NewPtr, IN_SYSTEM | CLEAR
    bne NextNumber
    movea.l a6,a3
    move.l [a3]+,[a0]+
    movea.w [a3]+,a4
    adda.l a3,a4
    move.l a4,[a0]+
    move.l a2,[a0]+

    ; <RomDrive::TIME> and <RomDrive::TICKS> stay 0.
    addq.w #8,a0
    move.l d1,[a0]+
    move.l d2,[a0]+
    move.l d3,[a0]+
    moveq #2,d0
    NextAddress:
    movea.w [a3]+,a4
    adda.l a3,a4
    move.l a4,[a0]+
    dbf d0,NextAddress
    move.l [a3]+,[a0]+
    move.w [a3]+,[a0]+

    ; That the disk was there each other time says nothing yet.
    move.b #$55,[a0]

    ; A0 is at the <Drive> now.
    addq.w #6,a0
    addq.w #1,[Drive::KIND,a0]
    addq.w #1,[RomDrive::INSTALLED,a0] ; the word: one more of <RomDrive::SIDES>
    move.l d7,d0
    swap d0
    Trap AddDrive
    NextNumber:
    addq.w #1,d7
    adda.w #NextRomDrive - FirstRomDrive,a6
    rts
.endproc

;; Looks whether a disk is at an address, and that it isn't the ROM's disk seen again, as the ROM is at more than one
;; address.
;; In: a2 = the address, d7 = the driver's reference number in the high word
;; Out: zero = set if so, d0-d1, a0, a3-a4 = changed
;; Keeps: d2-d7, a1-a2, a5-a7
.proc FindRomDisk
    ; There may be nothing at the address: a bus error goes to <FindRomDisk::Compared> then.
    move sr,-[a7]
    ori #UP_TO_LEVEL_4,sr
    move.l [BusErrorVector].w,-[a7]
    lea [Compared,pc],a0
    move.l a0,[BusErrorVector].w
    movea.l a7,a4
    lea [DiskSignature,pc],a3
    lea [DiskHeader::SIGNATURE,a2],a0
    moveq #SIGNATURE_LONGS - 1,d0
    NextLong:
    cmpm.l [a0]+,[a3]+
    dbne d0,NextLong
    Compared:
    movea.l a4,a7
    move.l [a7]+,[BusErrorVector].w
    move [a7]+,sr
    addq.w #1,d0
    bne Return

    ; Compares the first 512 bytes with those of the ROM's disks that have a drive.
    move.l d7,d1
    swap d1
    lea [DrvQHdr + Queue::HEAD].w,a0
    NextDrive:
    move.l [a0],d0
    beq Return
    movea.l d0,a0
    cmp.w [Drive::DRIVER,a0],d1
    bne NextDrive
    cmpi.b #ROM_DISK_KIND,[RomDrive::INFO_KIND,a0]
    bne NextDrive
    moveq #DISK_BLOCK_BYTES / 4 - 1,d0
    movea.l a2,a3
    movea.l [RomDrive::START,a0],a4
    NextToCompare:
    cmpm.l [a3]+,[a4]+
    dbne d0,NextToCompare
    bne NextDrive
    Return:
    tst.l d0
    rts
.endproc

;; Refuses to close `.EDisk`.
;; Out: d0 = <ERROR_CLOSE>
;; Keeps: d1-d7, a0-a7
.proc CloseRomDisk
    moveq #ERROR_CLOSE,d0
    rts
.endproc

;; Reads from a disk, and unpacks its blocks. A call to write does nothing but for <SETTINGS_BLOCK>, whose settings it
;; keeps, and is refused for the others.
;; In: a0 = the request, an <IoParam>, a1 = the driver's <DeviceEntry>
;; Out: d0 = 0, or the error, d1-d7, a0, a2-a6 = changed
.proc ReadRomDisk
    move.w [IoParam::TRAP,a0],-[a7]
    moveq #0,d4
    movem.l a0-a1,-[a7]
    bsr.w FindRomDrive
    bne.w Fail
    moveq #ERROR_PARAMETERS,d0
    move.l [IoParam::COUNT,a0],d1
    beq.w Fail
    move.l [DeviceEntry::POSITION,a1],d2
    movem.l [RomDrive::MAP,a3],a4-a6
    move.l a5,d7
    add.l d2,d7
    suba.l d7,a6
    cmpa.l d1,a6
    blt.w Fail
    move.l d1,d7

    ; Only whole blocks.
    or.l d2,d7
    andi.w #DISK_BLOCK_BYTES - 1,d7
    bne Fail
    move.l d2,d7

    ; D7 has the place on the disk.
    cmpi.b #Traps::Write & $FF,[IoParam::TRAP + 1,a0]
    movea.l [IoParam::BUFFER,a0],a1
    bne Read
    moveq #ERROR_LOCKED_DISK,d0
    cmpi.l #SETTINGS_BLOCK,d7
    bne Fail
    bsr.w KeepSettingsBlock
    bra Done

    ; A long in the map for 512 bytes: a 128th.
    Read:
    lsr.l #7,d2
    adda.l d2,a4
    jsr [RomDiskVariable::BEFORE_READ,a2]
    move.l #DISK_BLOCK_BYTES,d3
    NextBlock:
    move.l [a4]+,d0
    rol.l #8,d0
    move.b d0,d2
    ext.w d2
    lsl.w #1,d2
    asr.l #8,d0
    movea.l a5,a0
    adda.l d0,a0
    lea [Ways,pc],a6
    adda.w [0,a6,d2.w],a6
    jsr [a6]

    ; D7 stays the first block's place, so that this only works for a read that starts at that block.
    cmpi.l #SETTINGS_BLOCK,d7
    bne BlockDone
    bsr.w FillSettingsBlock
    BlockDone:
    add.l d3,d4
    sub.l d3,d1
    bhi NextBlock
    Done:
    moveq #0,d0
    Fail:
    movem.l [a7]+,a0-a1
    move.l d4,[IoParam::ACTUAL,a0]
    add.l d4,[DeviceEntry::POSITION,a1]
    bra.w EndRomDiskCall

    ;; The ways to unpack a block, from here on: turned to its opposite, by <PackBits>, and by its most frequent bytes.
    ;; Each routine gets the packed block in A0, its place in memory in A1, which it moves on, and <DISK_BLOCK_BYTES> in
    ;; D3.
    Ways:
    .dbyt CopyOpposite - Ways, UnpackRows - Ways, UnpackFrequent - Ways
.endproc

;; Copies a block, with all bits turned.
;; In: a0 = the block, a1 = where it goes, d3 = <DISK_BLOCK_BYTES>, a word
;; Out: a0-a1 = after the block, d2 = changed
;; Keeps: d0-d1, d3-d7, a2-a7
.proc CopyOpposite
    move.l d3,d2
    bra CopyByte
    NextByte:
    move.b [a0]+,[a1]
    not.b [a1]+
    CopyByte:
    dbf d2,NextByte
    rts
.endproc

;; Unpacks a block that <PackBits> has packed, 64 bytes at a time. If it isn't as long as a block then, this stops for
;; ever.
;; In: a0 = the block, a1 = where it goes
;; Out: a0-a1 = after the block, d0, d2 = changed
;; Keeps: d1, d3-d7, a2-a7
.proc UnpackRows
    movem.l d1/d3-d4,-[a7]
    move.l a0,-[a7]
    move.l a1,-[a7]
    move.l a1,d4
    moveq #DISK_BLOCK_BYTES / ROW_BYTES - 1,d3
    NextRow:
    pea [4,a7]
    pea [4,a7]
    move.w #ROW_BYTES,-[a7]
    Trap UnpackBits
    dbf d3,NextRow
    movea.l [a7]+,a1
    move.l a1,d0
    sub.l d4,d0
    cmpi.l #DISK_BLOCK_BYTES,d0
    bne Stop
    movea.l [a7]+,a0
    movem.l [a7]+,d1/d3-d4
    rts
    Stop:
    jmp [Stop,pc]
.endproc

;; Unpacks a block that starts with its 16 most frequent bytes. After them each byte is a 1 and four bits for its place
;; among those, or a 0 and its eight bits, without gaps between them.
;; In: a0 = the block, a1 = where it goes, d3 = <DISK_BLOCK_BYTES>, a word
;; Out: a1 = after the block
;; Keeps: d0-d7, a0, a2-a7
.proc UnpackFrequent
    movem.l d0-d6/a0,-[a7]
    moveq #-FREQUENT_BYTES,d5
    moveq #OTHER_BITS,d6
    moveq #0,d1
    lea [FREQUENT_BYTES,a0],a0
    move.w d3,d0
    subq.w #1,d0

    ; D1 is the bit's place. D2 gets the 16 bits from its byte on.
    NextByte:
    move.l d1,d3
    lsr.w #3,d3
    move.b [0,a0,d3.w],-[a7]
    move.w [a7]+,d2
    move.b [1,a0,d3.w],d2
    moveq #7,d3
    and.w d1,d3
    moveq #15,d4
    sub.w d3,d4
    btst d4,d2

    ; One of the most frequent bytes: the four bits go to the end of D2, and the ones of D5 before them make the place
    ; before the address in A0.
    beq Other
    moveq #11,d4
    sub.w d3,d4
    lsr.w d4,d2
    or.w d5,d2
    move.b [0,a0,d2.w],[a1]+
    addq.w #FREQUENT_BITS,d1
    dbf d0,NextByte
    Done:
    movem.l [a7]+,d0-d6/a0
    rts

    ; Another byte: the eight bits after the 0.
    Other:
    moveq #7,d4
    sub.w d3,d4
    lsr.w d4,d2
    move.b d2,[a1]+
    add.w d6,d1
    dbf d0,NextByte
    bra Done
.endproc

;; Keeps the settings of <SETTINGS_BLOCK> in the clock chip. When it isn't just one entry of the first kind, the
;; volume's name starts with 0, to say that there is none.
;; In: a1 = the block
;; Out: d0-d2, a0 = changed
.proc KeepSettingsBlock
    lea [SettingsBlock::FLAGS,a1],a0
    move.l #FLAGS_PLACE,d0
    Trap WriteMoreSettings
    lea [SettingsBlock::TIMES,a1],a0
    move.l #TIMES_PLACE,d0
    Trap WriteMoreSettings
    lea [SettingsBlock::SERVER,a1],a0
    move.l #SERVER_PLACE,d0
    Trap WriteMoreSettings
    lea [SettingsBlock::ZONE,a1],a0
    move.l #ZONE_PLACE,d0
    Trap WriteMoreSettings
    lea [SettingsBlock::USER,a1],a0
    move.l #USER_PLACE,d0
    Trap WriteMoreSettings
    lea [SettingsBlock::VOLUME,a1],a0
    cmpi.w #1,[SettingsBlock::ENTRIES,a1]
    bne NoEntry
    cmpi.w #1,[SettingsBlock::KIND,a1]
    beq VolumeSet
    NoEntry:
    clr.b [a0]
    VolumeSet:
    move.l #VOLUME_PLACE,d0
    Trap WriteMoreSettings
    rts
.endproc

;; Puts the settings from the clock chip into <SETTINGS_BLOCK>, which has just been read. Without a volume the block
;; gets no entry. A1 stays at the block's start, so that a longer read would put the next block over it.
;; In: a1 = after the block
;; Out: a1 = the block, d7 = 0, d0-d2, a0 = changed
.proc FillSettingsBlock
    suba.w #DISK_BLOCK_BYTES,a1
    lea [SettingsBlock::FLAGS,a1],a0
    move.l #FLAGS_PLACE,d0
    Trap ReadMoreSettings
    lea [SettingsBlock::TIMES,a1],a0
    move.l #TIMES_PLACE,d0
    Trap ReadMoreSettings
    lea [SettingsBlock::SERVER,a1],a0
    move.l #SERVER_PLACE,d0
    Trap ReadMoreSettings
    lea [SettingsBlock::ZONE,a1],a0
    move.l #ZONE_PLACE,d0
    Trap ReadMoreSettings
    lea [SettingsBlock::USER,a1],a0
    move.l #USER_PLACE,d0
    Trap ReadMoreSettings
    lea [SettingsBlock::VOLUME,a1],a0
    move.l #VOLUME_PLACE,d0
    Trap ReadMoreSettings
    move.b [a0],d0
    lea [SettingsBlock::HEAD,a1],a0
    bne HasEntry
    move.l #NO_SETTINGS_ENTRY,[a0]
    bra Return
    HasEntry:
    move.l #SETTINGS_ENTRY,[a0]
    Return:
    moveq #0,d7
    rts
.endproc

;; The routine for control calls: finds the call in <RomDiskControlCalls>, and goes to its routine by <FindRomDrive>,
;; which gets the drive for it.
;; In: a0 = the request, an <IoParam>, a1 = the driver's <DeviceEntry>
.proc ControlRomDisk
    lea [RomDiskControlCalls,pc],a2
    bra RomDiskStatus::FindCall
.endproc

;; The routine for status calls, by <RomDiskStatusCalls>.
;; In: a0 = the request, an <IoParam>, a1 = the driver's <DeviceEntry>
.proc RomDiskStatus
    lea [RomDiskStatusCalls,pc],a2

    ;; Finds a call and goes to its routine, which returns to <EndRomDiskCall>. For a call that isn't there that takes
    ;; one off <RomDiskVariable::CALLS> which <FindRomDrive> hasn't added.
    ;; In: a0 = the request, an <IoParam>, a1 = the driver's <DeviceEntry>, a2 = the calls
    FindCall:
    move.w [IoParam::TRAP,a0],-[a7]
    pea [EndRomDiskCall,pc]
    move.w [IoParam::CONTROL_CODE,a0],d1
    NextCall:
    move.l [a2]+,d0
    bmi NoCall
    cmp.w d0,d1
    bne NextCall
    swap d0
    pea [0,a2,d0.w]
    bra.w FindRomDrive
    NoCall:
    movea.l [DeviceEntry::STORAGE,a1],a2
    rts
.endproc

;; The control call 1, KillIO, which this refuses. It changes the kept trap word for <EndRomDiskCall> to return to the
;; Device Manager's routine for this call.
;; Out: d0 = <ERROR_CONTROL>
;; Keeps: d1-d7, a0-a7
.proc EndRomDiskCalls
    move.w #IMMEDIATE,[4,a7]
    moveq #ERROR_CONTROL,d0
    rts
.endproc

;; The control call <DiskControl::EJECT>. The disk stays, and there is another event for it.
;; In: d1 = 0, or <ERROR_NO_SUCH_DRIVE>, a3 = the drive's <Drive>, zero = set for 0 in D0
;; Out: d0 = D1
;; Keeps: d1-d7, a0-a7
.proc EjectRomDisk
    move.l d1,d0
    bne Return
    bclr #POSTED_BIT,[RomDrive::FLAGS,a3]
    move.b [RomDrive::DISK,a3],d0

    ; Nothing uses this.
    ble Done
    subq.b #8,d0
    nop
    Done:
    moveq #0,d0
    Return:
    rts
.endproc

;; The control call <DiskControl::FORMAT>, for a disk in memory: tests its memory and clears it. With -1 as the format
;; it takes the disk's drive away.
;; In: d0 = 0, or an error, a word, a3 = the drive's <Drive>, a4 = the parameters, zero = set for 0 in D0
;; Out: d0 = 0, or the error, d1-d3, d6-d7, a0-a1, a4 = changed
.proc FormatRomDisk
    bne.w Done
    moveq #ERROR_PARAMETERS,d0
    move.w [a4],d1
    subq.w #1,d1
    bls Format
    addq.w #2,d1
    bne Done
    cmpi.b #RAM_DISK_KIND,[RomDrive::INFO_KIND,a3]
    bne Done
    lea [DrvQHdr].w,a1
    movea.l a3,a0
    Trap Dequeue
    moveq #0,d6
    bra Tested
    Format:
    moveq #ERROR_LOCKED_DISK,d0
    tst.b [RomDrive::PROTECTED,a3]
    bmi Done
    bsr.w WriteDiskHeader
    movem.l [RomDrive::MAP,a3],a0-a1/a4
    move.l a0,d0
    bne StartKnown
    movea.l a1,a0

    ; <RunSelfTest> gives D6 back as it was, so that a failure isn't seen.
    StartKnown:
    moveq #0,d6
    movea.l a0,a1
    NextPart:
    adda.w #TESTED_BYTES,a1
    moveq #TestCall::ONE_FROM_REGISTERS,d0
    move.l #MEMORY_TEST,d7
    cmpa.l a1,a4
    blt Tested
    Trap RunSelfTest
    movea.l a1,a0
    bra NextPart
    Tested:
    movem.l [RomDrive::MAP,a3],a0-a1/a4
    move.l a0,d2
    bne ClearFrom
    movea.l a1,a0
    ClearFrom:
    moveq #0,d0
    tst.l d6
    beq LookForEnd
    moveq #ERROR_FORMAT_START,d0
    bra Done

    ; Clears a block, and its sum.
    NextBlock:
    moveq #DISK_BLOCK_BYTES / 4 - 1,d1
    NextLong:
    move.l d0,[a1]+
    dbf d1,NextLong
    move.l d0,[a0]+
    LookForEnd:
    cmpa.l a1,a4
    bhi NextBlock
    Done:
    move.l d0,-[a7]
    move.l [a7]+,d0
    rts
.endproc

;; The control call <DiskControl::VERIFY>, for a disk in memory: compares each block with its sum. There is nothing to
;; compare without sums. The disk in the ROM has its map in their place.
;; In: d0 = 0, or an error, a word, a3 = the drive's <Drive>, zero = set for 0 in D0
;; Out: d0 = 0, or the error, a word, d1, d3, a0-a1, a4 = changed
.proc VerifyRomDisk
    bne Return
    movem.l [RomDrive::MAP,a3],a0-a1/a4
    move.l a0,d0
    beq Return
    moveq #0,d0
    NextBlock:
    cmpa.l a1,a4
    bls Return
    moveq #DISK_BLOCK_BYTES / 4 - 1,d1
    NextLong:
    move.l [a1]+,d3
    add.l d0,d0
    addx.l d3,d0
    dbf d1,NextLong
    sub.l [a0]+,d0
    beq NextBlock
    moveq #ERROR_VERIFY,d0
    Return:
    rts
.endproc

;; The status call <LIST_FORMATS>: gives one format, of the disk's size.
;; In: d0 = 0, or an error, a word, a3 = the drive's <Drive>, a4 = the parameters: how many formats there is room for, a
;;   word, and where to put them, zero = set for 0 in D0
;; Out: d0 = 0, or the error, a4 = changed
.proc ListRomDiskFormats
    bne Return
    moveq #ERROR_PARAMETERS,d0
    tst.w [a4]
    ble Return
    move.w #1,[a4]+
    movea.l [a4],a4
    move.l [Drive::BLOCKS,a3],d0
    swap d0
    move.l d0,[a4]+
    move.l #1 << 30,[a4]
    moveq #0,d0
    Return:
    rts
.endproc

;; The status call <DRIVE_STATUS>: gives a word of 0 for the track, and the 20 bytes from <RomDrive::PROTECTED> on.
;; In: d1 = 0, or <ERROR_NO_SUCH_DRIVE>, a3 = the drive's <Drive>, a4 = the parameters
;; Out: d0 = 0, or the error, d1-d2, a0-a1 = changed
.proc GiveRomDriveStatus
    move.l d1,d0
    bne Return
    movea.l a4,a1
    clr.w [a1]+
    lea [RomDrive::PROTECTED,a3],a0
    moveq #DRIVE_STATUS_BYTES,d0
    Trap BlockMove
    Return:
    rts
.endproc

;; The status call <ROM_DISK_STATUS>.
;; In: a2 = <RomDiskVariable>, a4 = the parameters
;; Keeps: d0-d7, a0-a7
.proc GiveOpenedValue
    move.l [RomDiskVariable::OPENED,a2],[a4]
    rts
.endproc

;; The control call <DiskControl::DRIVE_INFO>.
;; In: d1 = 0, or <ERROR_NO_SUCH_DRIVE>, a3 = the drive's <Drive>, a4 = the parameters
;; Out: d0 = D1
;; Keeps: d1-d7, a0-a7
.proc GetRomDriveInfo
    move.l d1,d0
    bne Return
    move.l [RomDrive::INFO,a3],[a4]
    Return:
    rts
.endproc

;; The control call <DiskControl::ICON>.
;; In: d1 = 0, or <ERROR_NO_SUCH_DRIVE>, a2 = <RomDiskVariable>, a3 = the drive's <Drive>, a4 = the parameters
;; Out: d0 = 0, or the error, d1-d2, a0-a1 = changed
.proc GetRomDriveIcon
    movea.l [RomDrive::ICON,a3],a0
    bra GetRomDiskIcon::CopyIcon
.endproc

;; The control call <DiskControl::MEDIA_ICON>. It puts the icon and the string into the variables, as a program expects
;; the string after the icon.
;; In: d1 = 0, or <ERROR_NO_SUCH_DRIVE>, a2 = <RomDiskVariable>, a3 = the drive's <Drive>, a4 = the parameters
;; Out: d0 = 0, or the error, d1-d2, a0-a1 = changed
.proc GetRomDiskIcon
    movea.l [RomDrive::MEDIA_ICON,a3],a0
    CopyIcon:
    move.l d1,d0
    bne Return
    moveq #ERROR_CONTROL,d0
    move.l a0,d1
    beq Return
    lea [RomDiskVariable::ICON,a2],a1
    move.l a1,[a4]
    move.l #ICON_AND_MASK_BYTES,d0
    Trap BlockMove

    ; An empty string, if the drive has none.
    lea [RomDiskVariable::WHERE,a2],a1
    clr.b [a1]
    move.l [RomDrive::WHERE,a3],d1
    beq Return
    movea.l d1,a0
    moveq #1,d0
    add.b [a0],d0
    cmpi.w #WHERE_BYTES,d0
    bls LengthKnown
    moveq #WHERE_BYTES,d0
    LengthKnown:
    Trap BlockMove
    Return:
    rts
.endproc

;; The control call <WRITE_SETTINGS>. It writes over the self-test's result at <TEST_RESULT_SETTING>. Nothing in this
;; ROM uses its other bytes.
;; In: a0 = the request, an <IoParam>
;; Out: d0-d2, a0, a3 = changed
.proc WriteRomDiskSettings
    movea.l a0,a3
    movea.l [IoParam::CONTROL_PARAMETERS,a3],a0
    move.l #16 << 16 | $F0,d0
    Trap WriteMoreSettings
    lea [IoParam::CONTROL_PARAMETERS + 4,a3],a0
    move.l #4 << 16 | $67,d0
    Trap WriteMoreSettings
    rts
.endproc

;; Finds the drive that a request is for.
;; In: a0 = the request, an <IoParam>, a1 = the driver's <DeviceEntry>
;; Out: a2 = <RomDiskVariable>, a3 = the drive's <Drive>, a4 = the request's <IoParam::CONTROL_PARAMETERS>, d1 = 0, or
;;   <ERROR_NO_SUCH_DRIVE>, d0 = D1, or <ERROR_NO_DISK> for a drive without a disk, zero = set for 0 in D0, d2-d3 =
;;   changed
;; Keeps: d4-d7, a0-a1, a5-a7
.proc FindRomDrive
    movea.l [DeviceEntry::STORAGE,a1],a2
    addq.b #1,[RomDiskVariable::CALLS,a2]
    jsr [a2]
    lea [DrvQHdr + Queue::HEAD].w,a3
    move.w [IoParam::VOLUME,a0],d2
    bpl NextDrive
    neg.w d2
    NextDrive:
    move.l [a3],d3
    beq NoDrive
    movea.l d3,a3
    cmp.w [Drive::NUMBER,a3],d2
    bne NextDrive
    move.w [DeviceEntry::REFERENCE,a1],d2
    cmp.w [Drive::DRIVER,a3],d2
    bne NextDrive
    moveq #0,d1
    tst.b [RomDrive::DISK,a3]
    ble NoDisk
    moveq #0,d0
    Found:
    lea [IoParam::CONTROL_PARAMETERS,a0],a4
    rts
    NoDisk:
    moveq #ERROR_NO_DISK,d0
    bra Found
    NoDrive:
    moveq #ERROR_NO_SUCH_DRIVE,d1
    moveq #ERROR_NO_SUCH_DRIVE,d0
    bra Found
.endproc

;; Ends a call: keeps its error in <DriverError>, and goes on to the Device Manager's end, or returns for a call that
;; doesn't wait for others.
;; In: d0 = 0, or the error, a word, a2 = <RomDiskVariable>, the stack has the request's trap word
;; Out: d0 = the error, a word, a1 = the driver's <DeviceEntry>, and d1-d2, a0 as the Device Manager's end changes them
;; Keeps: d3-d7, a2-a6
.proc EndRomDiskCall
    subq.b #1,[RomDiskVariable::CALLS,a2]
    movea.l [RomDiskVariable::ENTRY,a2],a1
    btst #IMMEDIATE_BIT - 8,[a7]+
    bne ErrorKept
    move.l [JIODone].w,-[a7]
    ErrorKept:
    ext.l d0
    beq Return
    move.w d0,[DriverError].w
    Return:
    rts
.endproc

;; The task at the vertical blanking: looks at each of the driver's drives, reads the header of a disk that is new, and
;; posts the event for it. This program sees each disk each time; one for disks that can be taken out would look for
;; them.
;; In: a0 = the <Task> in the variables
;; Out: d0-d3, a0-a3 = changed
.proc LookAtRomDrives
    lea [-RomDiskVariable::TASK,a0],a2
    lea [DrvQHdr + Queue::HEAD].w,a3
    movea.l [RomDiskVariable::ENTRY,a2],a1
    move.w [DeviceEntry::REFERENCE,a1],d3

    ; Waits while a call is under way.
    tst.b [RomDiskVariable::CALLS,a2]
    beq NextDrive
    addq.w #1,[RomDiskVariable::TASK + Task::COUNT,a2]
    rts
    LookAtDrive:
    movea.l d2,a3
    cmp.w [Drive::DRIVER,a3],d3
    beq Ours
    NextDrive:
    move.l [a3],d2
    bne LookAtDrive
    move.w #LOOK_TICKS,[RomDiskVariable::TASK + Task::COUNT,a2]
    rts

    ; This addition always sets the extend flag, which says that the disk is there.
    Ours:
    moveq #-1,d0
    addq.w #1,d0
    move.b [RomDrive::SEEN,a3],d1
    addx.b d1,d1
    move.b d1,[RomDrive::SEEN,a3]
    moveq #SEEN_BITS,d0
    and.b d0,d1
    bne SomeSeen
    tst.b [RomDrive::DISK,a3]
    bpl NextDrive
    clr.b [RomDrive::DISK,a3]
    bra NextDrive
    SomeSeen:
    cmp.b d0,d1
    bne NextDrive
    tst.b [RomDrive::DISK,a3]
    bmi NextDrive
    beq NewDisk
    PostDisk:
    btst #POSTED_BIT,[RomDrive::FLAGS,a3]
    bne NextDrive
    moveq #DISK_INSERTED,d0
    movea.l d0,a0
    move.w [Drive::NUMBER,a3],d0
    Trap PostEvent
    bne NextDrive
    bset #POSTED_BIT,[RomDrive::FLAGS,a3]
    bra NextDrive
    NewDisk:
    move.b [RomDrive::DISK_STATE,a3],[RomDrive::DISK,a3]
    move.l [RomDrive::START,a3],d0
    movea.l d0,a0
    move.l [DiskHeader::TIME,a0],[RomDrive::TIME,a3]
    move.l [DiskHeader::TICKS,a0],[RomDrive::TICKS,a3]
    clr.b [RomDrive::PROTECTED,a3]
    bra ReadHeader
    SetPlaces:
    movem.l d0-d1,[RomDrive::MAP,a3]
    SetSize:
    sub.l d1,d2
    bcc SizeKnown
    move.l d1,[RomDrive::END,a3]
    moveq #0,d2

    ; By 512, and with the low word first.
    SizeKnown:
    rol.l #7,d2
    move.l d2,[Drive::BLOCKS,a3]
    bra PostDisk
    ReadHeader:
    move.l a0,d0
    lea [DiskSignature,pc],a1
    lea [DiskHeader::SIGNATURE,a0],a0
    moveq #SIGNATURE_LONGS - 1,d2
    NextLong:
    cmpm.l [a0]+,[a1]+
    dbne d2,NextLong
    beq HasHeader

    ; No disk with a header: it gets no size.
    move.l d0,d1
    move.l d1,d2
    bra SetPlaces

    ; The addresses, by the places in the header that are in the disk. The others stay as they are.
    HasHeader:
    move.l [a0]+,d0
    addq.w #8,a0
    lea [RomDrive::MAP,a3],a1
    moveq #HEADER_PLACES - 1,d2
    move.l [DiskHeader::INFO - DiskHeader::MAP,a0],d1
    beq NextPlace
    move.l d1,[RomDrive::INFO,a3]
    NextPlace:
    addq.l #4,a1
    move.l [a0]+,d1
    beq PlaceDone
    cmp.l d0,d1
    bhi PlaceDone
    add.l [RomDrive::START,a3],d1
    move.l d1,[-4,a1]
    PlaceDone:
    dbf d2,NextPlace
    movem.l [RomDrive::BLOCKS,a3],d1-d2
    bra SetSize
.endproc

;; Writes the <DiskHeader> of a disk in memory, from its <RomDrive>.
;; In: a3 = the drive's <Drive>
;; Out: d0-d3, a0-a1 = changed
.proc WriteDiskHeader
    move.l [RomDrive::START,a3],d0
    beq Return
    movea.l d0,a0
    moveq #DISK_BLOCK_BYTES / 4 - 1,d3
    NextLong:
    clr.l [a0]+
    dbf d3,NextLong
    lea [DiskSignature,pc],a1
    lea [DiskHeader::SIGNATURE - DISK_BLOCK_BYTES,a0],a0
    moveq #SIGNATURE_LONGS - 1,d3
    NextSignature:
    move.l [a1]+,[a0]+
    dbf d3,NextSignature
    move.l [RomDrive::END,a3],d2

    ; The size is from the disk's start to the end of its blocks.
    sub.l d0,d2
    move.l d2,[a0]+
    lea [RomDrive::TIME,a3],a1
    move.l [Time].w,[a1]

    ; The times go to the <RomDrive> too.
    move.l [a1]+,[a0]+
    move.l [Ticks].w,[a1]
    move.l [a1]+,[a0]+
    moveq #HEADER_PLACES - 1,d3

    ; The places of the addresses that are in the disk.
    NextPlace:
    addq.l #4,a0
    move.l [a1]+,d1
    sub.l d0,d1
    cmp.l d1,d2
    bcs PlaceDone
    move.l d1,[-4,a0]
    PlaceDone:
    dbf d3,NextPlace
    Return:
    rts
.endproc

;; What a <DiskHeader> has at <DiskHeader::SIGNATURE>.
DiskSignature:
    .byte 2, 0, 0, 1, "EDisk Gary D"

;; Where the disk is, for the Finder.
WhereRomDisk:
    .byte 29, "hiding inside this machine..."

;; The icon of the disk and of its drive, a disk of 3 1/2 inches with a long chip across it, and then its mask.
RomDiskIcon:
    .dbyt $7FFF, $FFF0, $8100, $0108, $8100, $7104, $8100, $8902
    .dbyt $8100, $8901, $8100, $8901, $8100, $8901, $8100, $BFFD
    .dbyt $8100, $C00D, $8100, $8015, $80FF, $0025, $8002, $0049
    .dbyt $8004, $0099, $8008, $0129, $8010, $0269, $8020, $04A9
    .dbyt $8040, $09A9, $8080, $12A9, $8100, $26A1, $8200, $4AA1
    .dbyt $8400, $9A81, $8FFF, $2A81, $8801, $6A01, $8801, $AA01
    .dbyt $8FFF, $A801, $8540, $A801, $8500, $A001, $8500, $A001
    .dbyt $8400, $8001, $8400, $8001, $8000, $0001, $FFFF, $FFFE
    .dbyt $7FFF, $FFF0, $FFFF, $FFF8, $FFFF, $FFFC, $FFFF, $FFFE
    .dbyt $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF
    .dbyt $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF
    .dbyt $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF
    .dbyt $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF
    .dbyt $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF
    .dbyt $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF
    .dbyt $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFE
