; retrocore: style=strict
;; The IIc's disk drive firmware, $C600-$C73F: port 6's ROM page, which starts from the built-in drive as the Disk II's
;; boot ROM does (<Boot16:Boot>), port 7's entry for the external drive, and the message when the disk can't be read.
;;
;; It differs from the Disk II's ROM in that it knows its slot, gives up after a while, and can start from the second
;; drive. Programs use its sector reader at $C65C, which <DiskBoot::ReadSectorAgain> keeps.

.include "../../DiskII/Switches.asm"

;; Starting from a disk: the firmware of ports 6 and 7.
.scope DiskBoot

;; What <DiskBoot::ReadSector> counts down from 0 (256) before it gives up: each 255 nibbles that pass, and each time it
;; starts to look for a field.
Retries = $03

;; The pointer to the page the sector goes to, low byte first (2 bytes).
BufferPointer = LowResBase

;; The disk port's slot times 16, $60: added to the switches' addresses to reach the port's.
;; Also: SLOTZ (IICREF84)
SlotTimes16 = ScrollBaseHigh

;; Scratch: the nibble being tested, the odd bits of a 4-and-4 pair, or a count.
;; Also: BOOTTMP (IICREF84)
Scratch = Address1

;; The sector <DiskBoot::ReadSector> looks for.
Sector = Address1High

;; The byte of the address field just read: at its end, the track.
FoundTrack = Address3

;; The track <DiskBoot::ReadSector> looks for.
Track = Address3High

;; X for the boot sector, which programs take as the slot times 16: <DISK_SLOT> for the built-in drive and
;; <EXTERNAL_DRIVE> for the external one. The firmware's own switches are always at <DiskBoot::SlotTimes16>.
;; Also: BOOTDEV (IICREF84)
BootDevice = $4F

;; 86 values, each the low bit pairs of three bytes, $0300-$0355.
;; Also: NBUF1 (IICREF84)
LowBits = $0300

;; The six-bit value of each nibble from $96, stored from here and indexed by the nibble less $80.
;; Also: DNIBL (IICREF84)
NibbleValues = $0356

;; <DiskBoot::NibbleValues> indexed by the nibble itself.
ReadTranslate = NibbleValues - $80

;; Where <DiskBoot::Message> goes on the text screen: line 23, from the 12th column.
;; Also: BOOTSCRN (IICREF84)
MessageLine = $07DB

;; Where the boot sector goes; its first byte is the number of sectors to read.
BootSector = $0800

;; The disk port's slot times 16.
DISK_SLOT = $60

;; <DiskBoot::BootDevice> for the external drive.
EXTERNAL_DRIVE = $E0

;; The first nibble of every field's prologue, D5.
PROLOGUE_FIRST = $D5

;; The second nibble of every field's prologue, AA.
PROLOGUE_SECOND = $AA

;; The third nibble of an address field's prologue.
ADDRESS_MARK = $96

;; The third nibble of a data field's prologue.
DATA_MARK = $AD

;; The nibbles of low bits in a data field: 256 pairs, three to a nibble.
LOW_BITS_SIZE = 86

;; The delay between steps of the head, about 20 milliseconds, for <Delay>.
STEP_DELAY = $56

;; The count of the half-track steps out to track 0: 81, down to 0.
STEP_COUNT = 80

;; Port 6's entry, which `PR#6` and a power-up run: starts from the built-in drive.
;;
;; At $C600. Bytes $C601, $C603 and $C605 are those by which programs know a disk controller; the instructions are
;; chosen to have them.
;; Entry:
;;   Start = starts from the drive in Y, 0 or 1, with A = the boot sector's X and X = <DISK_SLOT>
.proc Boot
    .assert * = $C600, "DiskBoot::Boot must stay at $C600."
    ldx #$20
    ldy #0
    stz Retries
    stz Scratch
    lda #DISK_SLOT
    tax

    ;; Starts from the drive in Y.
    ;; In: A = the boot sector's X, X = <DISK_SLOT>, Y = 0 for the built-in drive, 1 for the external one
    ;; Also: DRV2ENT (IICREF84)
    Start:
    stx SlotTimes16
    sta BootDevice
    phy
    lda ReadMode,x
    lda DataLatch,x
    ply
    lda SelectDrive1 + DISK_SLOT,y
    lda MotorOn,x

    ; Moves the head to track 0, half a track at a time.
    ldy #STEP_COUNT

    ;; Takes one step out: the last phase off, the next one down on.
    ;; Also: SEEKZERO (IICREF84)
    Seek:
    lda Phase0Off,x
    tya
    and #$03
    asl a
    ora SlotTimes16
    tax
    lda Phase0On,x
    lda #STEP_DELAY
    jsr Delay
    dey
    bpl Seek

    ; Delay left A = 0: sector 0 of track 0, into the page that MakeReadTranslate sets.
    sta BufferPointer
    sta Sector
    sta Track
    jsr MakeReadTranslate
    ; Falls into ReadSector.
.endproc

;; Reads sector <DiskBoot::Sector> of track <DiskBoot::Track> into the page at <DiskBoot::BufferPointer>, and the
;; sectors after it while the count in <DiskBoot::BootSector>'s first byte is not reached; then it goes to the boot
;; sector's second byte.
;;
;; The carry, on the stack, is clear while it looks for the sector's address field and set when the data field is next.
;; It gives up when <DiskBoot::Retries> comes to 0, and shows <DiskBoot::Message> for good: after about 65,000 nibbles
;; without a field, or sooner with fields that it passes over.
;; In: Y = nibbles to go before <DiskBoot::Retries> counts down
;; Also: EXTENT1 (IICREF84)
.proc ReadSector
    stz Retries

    ;; Looks for the address field.
    ;; Also: RDADR (IICREF84)
    FindAddress:
    clc
    php

    ;; Another 255 nibbles have passed.
    ;; Also: RETRY1 (IICREF84)
    CountRetry:
    plp

    ;; Looks for the field that the carry says.
    ;; Also: RDDHDR (IICREF84)
    FindField:
    ldx SlotTimes16
    dec Retries
    bne NextField

    ;; Gives up: stops the motor and shows the message.
    ;; Also: FUGIT (IICREF84)
    GiveUp:
    lda MotorOff,x

    ;; X goes on from <DISK_SLOT>.
    ;; Also: FUG1 (IICREF84)
    NextCharacter:
    lda Message - DISK_SLOT,x

    ;; The byte after the message has bit 7 clear, and stops here.
    ;; Also: HANGING (IICREF84)
    Hang:
    bpl Hang
    sta MessageLine - DISK_SLOT,x
    inx
    bra NextCharacter

    ;; Saves the carry.
    ;; Also: RDHD0 (IICREF84)
    NextField:
    php

    ;; Waits for a D5, a nibble at a time.
    ;; Also: RETRY (IICREF84)
    NextNibble:
    dey
    bne WaitD5
    beq CountRetry
.endproc

;; The sector reader's address in the Disk II's ROM, which DOS and ProDOS call: <DiskBoot::ReadSector>.
;;
;; At $C65C.
;; Also: EXTENT (IICREF84)
.proc ReadSectorAgain
    .assert * = $C65C, "DiskBoot::ReadSectorAgain must stay at $C65C."
    bra ReadSector
.endproc

;; Finds a field's prologue, D5 AA and its mark, and reads the field: <DiskBoot::ReadSector>'s work.
;;
;; The loops on the data latch wait for a nibble, which is complete once its top bit is 1.
;; In: X = <DISK_SLOT>, Y = nibbles to go, and P pushed with the carry for the field
;; Also: RDHD1 (IICREF84)
.proc WaitD5
    lda DataLatch,x
    bpl WaitD5

    ;; Checks for the D5 that starts a prologue.
    ;; Also: ISMRK1 (IICREF84)
    CheckD5:
    eor #PROLOGUE_FIRST
    bne ReadSector::NextNibble

    ;; Waits for the AA after it.
    ;; Also: RDHD2 (IICREF84)
    WaitAA:
    lda DataLatch,x
    bpl WaitAA
    cmp #PROLOGUE_SECOND
    bne CheckD5
    nop

    ;; Waits for the mark that says which field this is.
    ;; Also: RDHD3 (IICREF84)
    WaitMark:
    lda DataLatch,x
    bpl WaitMark
    cmp #ADDRESS_MARK
    beq ReadAddress
    plp
    bcc ReadSector::FindAddress
    eor #DATA_MARK
    beq ReadData
    bne ReadSector::FindAddress
.endproc

;; Reads an address field's volume, track and sector, each a byte in two 4-and-4 nibbles, odd bits first, and checks the
;; sector and the track.
;; In: X = <DISK_SLOT>
;; Also: RDSECT (IICREF84)
.proc ReadAddress
    ldy #3

    ;; Keeps the byte just read, so that the track is left in <DiskBoot::FoundTrack>.
    ;; Also: RDSEC1 (IICREF84)
    NextByte:
    sta FoundTrack

    ;; Also: RDSEC2 (IICREF84)
    WaitOdd:
    lda DataLatch,x
    bpl WaitOdd
    rol a
    sta Scratch

    ;; Also: RDSEC3 (IICREF84)
    WaitEven:
    lda DataLatch,x
    bpl WaitEven
    and Scratch
    dey
    bne NextByte
    plp
    cmp Sector
    bne ReadSector::FindAddress
    lda FoundTrack
    cmp Track

    ;; Looks for the address field again unless the result is 0, for which the compare set the carry: the data field is
    ;; next.
    ;; Also: BADRD1 (IICREF84)
    Check:
    bne ReadSector::FindAddress
    bcs ReadSector::FindField
.endproc

;; Reads the data field: <DiskBoot::LOW_BITS_SIZE> nibbles of low bits into <DiskBoot::LowBits>, backwards, then 256 of
;; the bytes' top six bits into the buffer, then a checksum.
;;
;; Each nibble is its value exclusive-ored with the value before, so A runs as the values themselves.
;; In: A = 0, X = <DISK_SLOT>
;; Also: RDATA (IICREF84)
.proc ReadData
    ldy #LOW_BITS_SIZE

    ;; Also: RDAT0 (IICREF84)
    NextLowBits:
    sty Scratch

    ;; Also: RDAT1 (IICREF84)
    WaitLow:
    ldy DataLatch,x
    bpl WaitLow
    eor ReadTranslate,y
    ldy Scratch
    dey
    sta LowBits,y
    bne NextLowBits

    ;; Also: RDAT2 (IICREF84)
    NextHighBits:
    sty Scratch

    ;; Also: RDAT3 (IICREF84)
    WaitHigh:
    ldy DataLatch,x
    bpl WaitHigh
    eor ReadTranslate,y
    ldy Scratch
    sta (BufferPointer),y
    iny
    bne NextHighBits

    ;; The checksum brings the value to 0.
    ;; Also: RDAT4 (IICREF84)
    WaitChecksum:
    ldy DataLatch,x
    bpl WaitChecksum
    eor ReadTranslate,y

    ;; Reads the sector again after a bad checksum, or the next one.
    ;; Also: BADREAD (IICREF84)
    ReadNext:
    bne ReadAddress::Check
    ldy #0

    ;; Puts each byte's two low bits back: byte n takes them from the values backwards, over and over.
    ;; Also: DENIBL (IICREF84)
    RestartLowBits:
    ldx #LOW_BITS_SIZE

    ;; Also: DENIB1 (IICREF84)
    NextByte:
    dex
    bmi RestartLowBits
    lda (BufferPointer),y
    lsr LowBits,x
    rol a
    lsr LowBits,x
    rol a
    sta (BufferPointer),y
    iny
    bne NextByte

    ; The next sector goes in the next page. The slot in X is never 0, so ReadNext's bne is taken.
    inc BufferPointer + 1
    inc Sector
    lda Sector
    cmp BootSector
    ldx BootDevice
    bcc ReadNext
    jmp BootSector + 1
.endproc

;; Goes on to <DiskBoot::Boot::Start>, too far for <DiskBoot::BootExternal>'s branch.
;; Also: DODRV2 (IICREF84)
.proc StartExternal
    jmp Boot::Start

    ; Unused; the second, at $C6FF, says 16 sectors.
    .byte $00, $00
.endproc

;; Port 7's entry, which `PR#7` runs: starts from the external drive.
;;
;; At $C700. The first byte does nothing on the 65C02 the ROM was written for.
.proc BootExternal
    .assert * = $C700, "DiskBoot::BootExternal must stay at $C700."
    .byte $FF

    ;; Also: DRV2BOOT (IICREF84)
    SetDrive:
    lda #EXTERNAL_DRIVE
    ldy #1
    ldx #DISK_SLOT
    bra StartExternal
.endproc

;; Builds <DiskBoot::NibbleValues>, the table that turns a nibble back into its six bits, and sets the buffer's page.
;;
;; It tries each byte from $83 to $FF and gives the next number, from 0, to each that is a valid nibble: one with two
;; adjacent 1 bits and at most one pair of adjacent 0 bits, below bit 7.
;; Out: Y = $7F, one more than the nibbles that the first <DiskBoot::ReadSector> reads before <DiskBoot::Retries> counts
;; down
;; Also: MAKTBL (IICREF84)
.proc MakeReadTranslate
    ldx #$83 - $80
    ldy #0

    ;; Also: TBLLOOP (IICREF84)
    NextNibble:
    stx Scratch
    txa
    asl a
    bit Scratch
    beq NotValid
    ora Scratch
    eor #$FF
    and #$7E

    ;; Shifts out the marks of adjacent 0 bits, and rejects the nibble at a second one.
    ;; Also: TBLLOOP2 (IICREF84)
    CountPairs:
    bcs NotValid
    lsr a
    bne CountPairs
    tya
    sta NibbleValues,x
    iny

    ;; Also: NOPATRN (IICREF84)
    NotValid:
    inx
    bpl NextNibble
    lda #>BootSector
    sta BufferPointer + 1
    ldy #$7F
    rts
.endproc

;; What <DiskBoot::ReadSector> shows when it gives up. The byte after it must have bit 7 clear.
;; Also: MSG (IICREF84)
Message:
    .byte "Check Disk Drive."

.endscope
