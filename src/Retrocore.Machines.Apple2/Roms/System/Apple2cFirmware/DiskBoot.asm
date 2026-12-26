; retrocore: style=strict
;; The IIc's disk drive firmware, $C600-$C73F: port 6's ROM page, which starts from the built-in drive as the Disk II's
;; boot ROM does (<Boot16:Boot>), port 7's entry for the external drive, and the message when the disk can't be read.
;;
;; It differs from the Disk II's ROM in that it knows its slot, gives up after a while, and can start from the second
;; drive. Programs use its sector reader at $C65C, which <DiskBoot::ReadSectorAgain> keeps.
;;
;; The later ROMs have only port 6's page, without the start from the external drive, and when those before the
;; IIc Plus's give up at power-up they go on to port 5. The IIc Plus comes here after port 5, and first asks port 5's
;; firmware if there is a drive.

.scope DiskBoot continued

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
    .if ROM_VERSION = 5
    jsr StartDrive
    .else
    lda MotorOn,x
    .endif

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

    ; Delay left A = 0: sector 0 of track 0, into the page that MakeReadTranslate sets. On the IIc Plus StartDrive has
    ; made the table already, if there is a drive.
    sta BufferPointer
    sta Sector
    sta Track
    .if ROM_VERSION = 5
    ldy #$7F
    nop
    .else
    jsr MakeReadTranslate
    .endif
    ; Falls into ReadSector.
.endproc

;; Reads sector <DiskBoot::Sector> of track <DiskBoot::Track> into the page at <DiskBoot::BufferPointer>, and the
;; sectors after it while the count in <DiskBoot::BootSector>'s first byte is not reached; then it goes to the boot
;; sector's second byte.
;;
;; The carry, on the stack, is clear while it looks for the sector's address field and set when the data field is next.
;; It gives up when <DiskBoot::Retries> comes to 0 (<DiskBoot::ReadSector::GiveUp>): after about 65,000
;; nibbles without a field, or sooner with fields that it passes over.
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

    ;; Gives up: stops the motor, and shows that there is no disk to read, for good on the first ROM. The IIc Plus goes
    ;; on in `BASIC`, and the ROMs between try port 5 at power-up.
    ;; Also: FUGIT (IICREF84)
    GiveUp:
    lda MotorOff,x
    .if ROM_VERSION = $FF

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
    .elseif ROM_VERSION = 5
    jmp SmartPort::GiveUp

    ;; ProDOS's call for the 5.25-inch drive. SmartPort's is 3 bytes on, at the clc.
    CallDrive:
    sec
    bcs PastClear
    clc

    ;; Goes on, with the carry telling the kind of call.
    PastClear:
    jmp SmartPort::DiskCall

    ; Unused.
    .byte $00
    .else

    ; At power-up the pointer to the port has this page.
    lda SlotPointer + 1
    cmp #>Boot
    bne ShowDiskMessage
    jmp SmartPort::FirstEntry

    ; Unused.
    .byte $00, $00
    .endif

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

.if ROM_VERSION = $FF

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

.endscope

.include "NibbleTable.asm"

.scope DiskBoot continued

;; What <DiskBoot::ReadSector> shows when it gives up. The byte after it must have bit 7 clear.
;; Also: MSG (IICREF84)
Message:
    .byte "Check Disk Drive."
.else

    ; Unused but for the last, which says that the disk has 16 sectors.
    .res $C700 - *
.endif

.endscope
