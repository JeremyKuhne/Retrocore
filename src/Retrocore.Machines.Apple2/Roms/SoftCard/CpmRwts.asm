; retrocore: style=strict
;; SoftCard CP/M 2.20 and 2.20B: the disk driver ($0C3B-$0FFC)
;;
;; What the driver adds to DOS 3.3's nibble routines: the delay and the tables, which are DOS's (Dos/MsWait.asm) but for
;; one change to the delay and where they lie; <Rwts>, DOS's RWTS (Dos/Rwts1.asm, Rwts2.asm) made smaller; and
;; <LoadSystem>, which reads CP/M itself. The Z80 calls <LoadSystem> through $0E00 and the RWTS at
;; $0E03, through <TransferSector>.
;;
;; Against DOS's, this RWTS takes its request from a fixed block, <Request>, rather than from an IOB and a DCT through
;; pointers, always steps two half-tracks to a track, doesn't format, returns 0 in the return code when all goes well,
;; and waits for the motor to come up to full speed only before a write: a read starts as soon as the head is there, and
;; just tries again until the speed is right.
;;
;; The driver takes the Apple's pages $08 to $0F, which CP/M leaves alone ($F800-$FFFF to the Z80): the sector's 256
;; bytes at $0800, its six-bit values at $0900 and $0D00, and the code.

; DiskII: the delay and the tables.
.scope DiskII continued

;; Waits A times about 100 microseconds (256 times when A is 0), adding 1 to <MotorTime> for each.
;;
;; DOS 3.3's (Dos/MsWait.asm), but that the count stops short of zero: when its high byte would reach 0 it is put back
;; to $FF. DOS's may pass zero, because its RWTS tests the count's sign after the seek; this one doesn't, and would take
;; a count that had gone past zero for one with a long time to go.
;; In:    A = the number of 100-microsecond waits (0 = 256)
;; Out:   A = 0, X = 0, carry = set
;; Uses:  MotorTime, MotorTimeHigh
;; Keeps: Y
;; Also: MSWAIT (DOS33, DOS31)
.proc Wait

    ;; The passes of the inner loop: 17, which take 84 cycles.
    INNER_PASSES = $11

    ldx #INNER_PASSES

    ;; The inner loop.
    ;; Also: MSW1 (DOS33, DOS31)
    Inner:
    dex
    bne Inner
    inc MotorTime
    bne Count
    inc MotorTimeHigh
    bne Count
    dec MotorTimeHigh               ; not past $FFxx

    ;; Counts one wait done.
    ;; Also: MSW2 (DOS33, DOS31)
    Count:
    sec
    sbc #1
    bne Wait
    rts
.endproc

;; How long <MoveHead> keeps the new phase on, in units of 100 microseconds: DOS 3.3's table.
;; Also: ONTABLE (DOS33, DOS31)
OnTimes:
    .byte 1, $30, $28, $24, $20, $1E
    .byte $1D, $1C, $1C, $1C, $1C, $1C

;; The number of entries in <OnTimes> and <OffTimes>, 12.
TIMES_COUNT = * - OnTimes

;; How long <MoveHead> waits after turning the old phase off, in units of 100 microseconds: DOS 3.3's table.
;; Also: OFFTABLE (DOS33, DOS31)
OffTimes:
    .byte $70, $2C, $26, $22, $1F, $1E
    .byte $1D, $1C, $1C, $1C, $1C, $1C
.assert * - OffTimes = TIMES_COUNT, "The two tables are the same length."

    .res $0D00 - *, $FF

;; The sector's 256 six-bit high parts, HighBits + n for byte n, in the page after the sector's.
;;
;; It starts a page, as the timing of <ReadDataField> and <WriteDataField> needs.
;; Also: NBUF1 (DOS33, DOS31)
HighBits = $0900

;; The sector's 86 six-bit values of low bit pairs, at the start of the page whose end holds the tables.
;;
;; It starts a page, as the timing of <WriteDataField> needs.
;; Also: NBUF2 (DOS33), NBUF6 (DOS31)
LowBits:
    .res LOW_BITS_SIZE, $FF

;; The nibble that stands for each six-bit value, 0 to $3F: DOS 3.3's table.
;; Also: NIBL (DOS33, DOS31)
WriteTranslate:
    .byte $96, $97, $9A, $9B, $9D, $9E, $9F, $A6
    .byte $A7, $AB, $AC, $AD, $AE, $AF, $B2, $B3
    .byte $B4, $B5, $B6, $B7, $B9, $BA, $BB, $BC
    .byte $BD, $BE, $BF, $CB, $CD, $CE, $CF, $D3
    .byte $D6, $D7, $D9, $DA, $DB, $DC, $DD, $DE
    .byte $DF, $E5, $E6, $E7, $E9, $EA, $EB, $EC
    .byte $ED, $EE, $EF, $F2, $F3, $F4, $F5, $F6
    .byte $F7, $F9, $FA, $FB, $FC, $FD, $FE, $FF
.assert * - WriteTranslate = VALUE_MASK + 1, "One nibble for each six-bit value."

;; The six-bit value of each nibble, indexed by the nibble: ReadTranslate + $96 to ReadTranslate + $FF, the end of this
;; page. It is the page's start, the same address as <LowBits>.
;; Also: DNIBL (DOS33, DOS31)
ReadTranslate = * & $FF00

;; The first nibble that is valid, $96, whose entry starts the table's part of the page.
FIRST_NIBBLE = $96

.assert * = ReadTranslate + FIRST_NIBBLE, "ReadTranslate's entries start at $96."

    ; ReadTranslate + $96 to ReadTranslate + $FF, DOS 3.3's. A byte that is not a valid nibble has its own value.
    .byte $00, $01, $98, $99, $02, $03, $9C, $04, $05, $06
    .byte $A0, $A1, $A2, $A3, $A4, $A5, $07, $08
    .byte $A8, $A9, $AA, $09, $0A, $0B, $0C, $0D
    .byte $B0, $B1, $0E, $0F, $10, $11, $12, $13
    .byte $B8, $14, $15, $16, $17, $18, $19, $1A
    .byte $C0, $C1, $C2, $C3, $C4, $C5, $C6, $C7
    .byte $C8, $C9, $CA, $1B, $CC, $1C, $1D, $1E
    .byte $D0, $D1, $D2, $1F, $D4, $D5, $20, $21
    .byte $D8, $22, $23, $24, $25, $26, $27, $28
    .byte $E0, $E1, $E2, $E3, $E4, $29, $2A, $2B
    .byte $E8, $2C, $2D, $2E, $2F, $30, $31, $32
    .byte $F0, $F1, $33, $34, $35, $36, $37, $38
    .byte $F8, $39, $3A, $3B, $3C, $3D, $3E, $3F

.assert <LowBits = 0 && <HighBits = 0 && * = LowBits + $100, "The buffers start pages."

.endscope

; The driver above the nibble routines. The names it shares with DOS's RWTS are DOS's.

; The driver's variables: DOS's RWTS's, in the same places.

;; The half-track drive 1 of each slot's controller is on, at this address plus the slot: the screen holes $0479-$047F.
;; Slot 0's byte is <CurrentTrack>.
;; Also: DRV1TRK (DOS33)
Drive1HalfTracks = $0478

;; The half-track drive 2 of each slot's controller is on, at this address plus the slot: the screen holes $04F9-$04FF.
;; Slot 0's byte is <Rwts::SeeksLeft>.
;; Also: DRV2TRK (DOS33)
Drive2HalfTracks = $04F8

;; Bit 7 tells which drive is in use: set for drive 1, clear for drive 2.
;; Also: DRIVNO (DOS33)
SelectedDrive = SavedOutputY

;; The sector number in the address field just read.
;; Also: SECT (DOS33)
FoundSector = AddressField + 1

;; The track number in the address field just read; between those reads, <SeekHalfTrack>'s half-track.
;; Also: TRACK (DOS33)
FoundTrack = AddressField + 2

;; The volume number in the address field just read.
;; Also: VOLUME (DOS33)
FoundVolume = AddressField + 3

;; The address fields left to read before giving up on the track: slot 0's screen-hole byte at $0578.
;; Also: RETRYCNT (DOS33)
RetriesLeft = $0578

;; The Z80's entry, at $0E00: reads CP/M for a warm boot, through <LoadSystem>.
.proc LoadSystemJump
    .assert * = LOAD_SYSTEM_6502, "The Z80 calls the loader at $0E00."
    jmp LoadSystem
.endproc

;; The Z80's entry, at $0E03: reads or writes the sector <Request> describes, with interrupts off and the language
;; card's RAM in place, then puts the Monitor's ROM back.
;;
;; The buffer may so be in the language card, though the BIOS always uses $0800. Ordinary subroutines run with the ROM
;; in place for reading.
;; In: Request = the request
;; Out: Request = the request, with its return code and the volume found set as <Rwts> does
;; Uses: A, X, Y
.proc TransferSector
    .assert * = TRANSFER_SECTOR_6502, "The Z80 calls the driver at $0E03."
    lda LanguageCardBank2ReadWrite
    php
    sei
    jsr Rwts
    lda LanguageCardRomWriteBank2
    plp
    rts
.endproc

;; Reads or writes the sector <Request> describes.
;;
;; It goes as DOS 3.3's RWTS does: if the slot is not the one used last, it waits for the old slot's drive to stop; it
;; finds out whether the motor is turning, and turns it on; it moves the head, then reads address fields until the
;; sector comes by, seeking again when the head is on the wrong track and recalibrating once when nothing else helps.
;;
;; When the motor was off it waits 150 to 180 milliseconds before the seek. Before a write it also waits, after the
;; seek, until the motor's count reaches zero, a second after it was turned on.
;; In: Request = the request
;; Out: carry = clear, X = slot * 16, Request = the request, with <DiskRequest::RETURN_CODE> 0 and
;;   <DiskRequest::VOLUME_FOUND> the volume found; the motor is off
;; Errors: carry = set, with <DISK_WRITE_PROTECTED>, <DISK_VOLUME_MISMATCH> or <DISK_DRIVE_ERROR> in the return code
;; Uses: A, Y
;; Also: RWTS (DOS33)
.proc Rwts

    ;; The slot times 16 for this call: slot 0's screen-hole byte at $05F8.
    ;; Also: SLOT (DOS33)
    SlotTimes16 = $05F8

    ;; The address fields from a wrong track accepted before a recalibration, 4: three new seeks.
    ;; Also: MAXSEEKS (DOS33)
    MAX_SEEKS = 4

    ;; The seeks left before recalibrating: slot 0's byte of <Drive2HalfTracks>, $04F8.
    ;; Also: SEEKCNT (DOS33)
    SeeksLeft = Drive2HalfTracks

    ;; The recalibrations left, plus 1: slot 0's screen-hole byte at $06F8.
    ;; Also: RECALCNT (DOS33)
    RecalibrationsLeft = $06F8

    ;; The recalibrations a call may make, 1.
    RECALIBRATIONS = 1

    ;; The reads of the data latch that must find it unchanged before a motor counts as stopped, 8.
    LATCH_TESTS = 8

    ;; The waits of <DiskII::Wait> before seeking when the motor was off, 7.
    START_WAITS = 7

    ;; The passes of the motor wait's inner loop, about 100 cycles with the count.
    DELAY_PASSES = $12

    ;; The motor's start-up count, negative, in units of 100 microseconds: about a second.
    MOTOR_START = $D8EF

    ;; The count <RetriesLeft> starts at for each seek, 48.
    ADDRESS_TRIES = $30

    ;; The track a recalibration pretends the head is on, 96, further in than any.
    RECALIBRATE_TRACK = $60

    ;; The opcode of BIT zero page, $24, written as a byte so that the one-byte instruction after it is its operand
    ;; and is skipped.
    BIT_ZERO_PAGE = $24

    ldy #RECALIBRATIONS + 1
    sty RecalibrationsLeft
    ldy #MAX_SEEKS
    sty SeeksLeft

    ; The slot: the same as last time?
    lda Request + DiskRequest::SLOT_TIMES_16
    tax
    cmp Request + DiskRequest::PREVIOUS_SLOT
    beq SameSlot

    ; Another slot: note the new one, then wait for the old slot's drive to stop turning, which shows when the data
    ; latch stays the same.
    txa
    tay
    lda Request + DiskRequest::PREVIOUS_SLOT
    tax                             ; the old slot
    tya
    pha
    sta Request + DiskRequest::PREVIOUS_SLOT
    lda ReadMode,x

    ;; Starts the count of unchanged reads again.
    ;; Also: STILLON (DOS33)
    WaitForStop:
    ldy #LATCH_TESTS
    lda DataLatch,x

    ;; Reads the latch again: a change means the drive is still turning.
    ;; Also: NOTSURE (DOS33)
    CompareLatch:
    cmp DataLatch,x
    bne WaitForStop
    dey
    bne CompareLatch
    pla
    tax                             ; the new slot

    ;; Tests whether this slot's motor is turning.
    ;; Also: SAMESLOT (DOS33)
    SameSlot:
    lda ReadMode,x
    lda DataLatch,x
    ldy #LATCH_TESTS

    ;; Reads the latch twice, about 20 cycles apart.
    ;; Also: CHKIFON (DOS33)
    CheckTurning:
    lda DataLatch,x
    pha                             ; delay, for the data to change
    pla
    pha
    pla
    stx SlotTimes16
    cmp DataLatch,x
    bne MotorChecked
    dey
    bne CheckTurning

    ;; Notes whether the motor was turning, in the zero flag it pushes (clear if it was), and turns it on.
    ;; Also: ITISON (DOS33)
    MotorChecked:
    php
    lda MotorOn,x
    lda Request + DiskRequest::BUFFER
    sta SectorBuffer
    lda Request + DiskRequest::BUFFER + 1
    sta SectorBuffer + 1
    lda #<MOTOR_START
    sta MotorTime
    lda #>MOTOR_START
    sta MotorTimeHigh

    ; The drive: the same as last time?
    lda Request + DiskRequest::DRIVE
    cmp Request + DiskRequest::PREVIOUS_DRIVE
    beq SameDrive
    sta Request + DiskRequest::PREVIOUS_DRIVE
    plp                             ; another drive: replace the saved flags with zero set, "the motor was off"
    ldy #0
    php

    ;; Selects the drive, by bit 0 of its number: 1 for drive 1.
    ;; Also: OK (DOS33)
    SameDrive:
    ror a
    bcc Drive2
    lda SelectDrive1,x
    bcs DriveSelected               ; always

    ;; Selects drive 2.
    ;; Also: SD1 (DOS33)
    Drive2:
    lda SelectDrive2,x

    ;; Notes the drive in <SelectedDrive>'s bit 7.
    ;; Also: DRVSEL (DOS33)
    DriveSelected:
    ror SelectedDrive

    ; If the motor was off, wait before moving the head.
    plp
    php
    bne GoToTrack
    ldy #START_WAITS

    ;; Waits once more before seeking.
    ;; Also: SEEKW (DOS33)
    StartDelay:
    jsr DiskII::Wait
    dey
    bne StartDelay
    ldx SlotTimes16                 ; Wait used X

    ;; Moves the head to the track.
    ;; Also: NOWAIT (DOS33)
    GoToTrack:
    lda Request + DiskRequest::TRACK
    jsr SeekTrack
    lda Request + DiskRequest::COMMAND
    plp
    bne MotorUp                     ; the motor was on
    cmp #DISK_READ
    beq MotorUp                     ; a read needn't wait

    ;; Waits about 100 cycles and counts them, until the motor-on count reaches zero.
    ;; Also: MOTOF (DOS33)
    WaitForMotor:
    ldy #DELAY_PASSES

    ;; The delay loop.
    ;; Also: CONWAIT (DOS33)
    DelayLoop:
    dey
    bne DelayLoop
    inc MotorTime
    bne WaitForMotor
    inc MotorTimeHigh
    bne WaitForMotor

    ;; Carries out the command, in A: bit 0 is set to read and clear to write.
    ;;
    ;; The flags pushed here (carry set to read) stay on the stack until <GotSector>.
    ;; Also: MOTORUP (DOS33)
    MotorUp:
    ror a
    php
    bcs StartTries
    jsr DiskII::PreNibble           ; writing: split the sector now, as there is no time later

    ;; Starts the tries for the track.
    ;; Also: TRYTRK2 (DOS33)
    StartTries:
    ldy #ADDRESS_TRIES
    sty RetriesLeft

    ;; Reads the next address field.
    ;; Also: TRYADR (DOS33)
    TryAddress:
    ldx SlotTimes16
    jsr DiskII::ReadAddressField
    bcc CheckTrack

    ;; Counts a failed try, and tries again while any are left.
    ;; Also: TRYADR2 (DOS33)
    NextTry:
    dec RetriesLeft
    bpl TryAddress

    ;; Recalibrates, unless it has done so once already: drives the head out to track 0, then seeks the track again.
    ;; Also: RECAL (DOS33)
    Recalibrate:
    lda CurrentTrack
    pha                             ; the track wanted
    lda #RECALIBRATE_TRACK
    jsr SetTrack
    dec RecalibrationsLeft
    beq DriveError                  ; recalibrated once already
    lda #MAX_SEEKS
    sta SeeksLeft
    lda #0
    jsr SeekTrack
    pla

    ;; Seeks the track wanted, in A, and starts the tries again.
    ;; Also: RESEEK (DOS33)
    SeekAgain:
    jsr SeekTrack
    jmp StartTries

    ;; An address field was read: is it from the track wanted? If not, notes where the head really is and seeks again.
    ;; Also: RDRIGHT (DOS33)
    CheckTrack:
    ldy FoundTrack
    cpy CurrentTrack
    beq RightTrack
    lda CurrentTrack
    pha                             ; the track wanted
    tya
    jsr SetTrack                    ; the track the head is really on
    pla
    dec SeeksLeft
    bne SeekAgain
    beq Recalibrate                 ; always

    ;; The track cannot be read: fails with <DISK_DRIVE_ERROR>, dropping the track wanted from the stack.
    ;; Also: DRVERR (DOS33)
    DriveError:
    pla
    lda #DISK_DRIVE_ERROR

    ;; Drops the read or write flags from the stack, then fails with the return code in A.
    ;; Also: JMPTO1 (DOS33)
    FailWithFlags:
    plp
    jmp Fail

    ; Never reached: what is left of DOS's way out for the command that only seeks (GALLDONE).
    beq Succeed

    ;; The right track: stores the volume found, and checks it against the one asked for unless that is 0.
    ;; Also: RTTRK (DOS33)
    RightTrack:
    lda FoundVolume
    sta Request + DiskRequest::VOLUME_FOUND
    lda Request + DiskRequest::VOLUME
    beq RightVolume
    cmp FoundVolume
    beq RightVolume
    lda #DISK_VOLUME_MISMATCH
    bne FailWithFlags               ; always

    ;; The right volume: is it the sector wanted? <PhysicalSectors> gives the number in the address field.
    ;; Also: CORRECTVOL (DOS33)
    RightVolume:
    lda Request + DiskRequest::SECTOR
    tay
    lda a:PhysicalSectors,y
    cmp FoundSector
    bne NextTry

    ;; Found: reads or writes its data field.
    ;; Also: GOTSECT (DOS33)
    GotSector:
    plp                             ; carry set: read
    bcc Write
    jsr DiskII::ReadDataField

    ; On an error the carry is set, which says "read" again when GotSector pulls these flags next time.
    php
    bcs NextTry
    plp
    jsr DiskII::PostNibble

    ;; The way out when all went well: the return code 0. The carry is clear here and set from <Fail>.
    ;;
    ;; The byte after the LDA is the opcode of BIT zero page, which skips the SEC.
    ;; Also: ALLDONE (DOS33)
    Succeed:
    clc
    lda #0
    .byte BIT_ZERO_PAGE             ; skips the SEC

    ;; The way out on an error: stores A in the return code, turns the motor off and returns.
    ;; Also: HNDLERR (DOS33)
    Fail:
    sec
    sta Request + DiskRequest::RETURN_CODE
    ldx SlotTimes16
    lda MotorOff,x
    rts

    ;; Writes the data field; the writer fails only on a write-protected disk.
    ;; Also: WRIT (DOS33)
    Write:
    jsr DiskII::WriteDataField
    bcc Succeed
    lda #DISK_WRITE_PROTECTED
    bne Fail                        ; always
.endproc

;; Moves the head of the selected drive to track A, and records it as that drive's position.
;;
;; A track is always two half-tracks here. It also uses what <DiskII::MoveHead> uses.
;; In:    A = the track, X = slot * 16, SelectedDrive = the drive
;; Out:   CurrentTrack = the track, and the drive's byte of <Drive1HalfTracks> or <Drive2HalfTracks> its half-track
;; Uses:  A, Y, FoundTrack, TargetHalfTrack
;; Keeps: X
;; Also: MYSEEK (DOS33)
.proc SeekTrack
    asl a
    jsr SeekHalfTrack
    lsr CurrentTrack                ; back to a track
    rts
.endproc

;; Seeks the selected drive's head to half-track A from the position recorded for it, recording A as its new one.
;;
;; It also uses what <DiskII::MoveHead> uses.
;; In:    A = the half-track, X = slot * 16, SelectedDrive = the drive
;; Out:   CurrentTrack = A, and the drive's byte of <Drive1HalfTracks> or <Drive2HalfTracks> A
;; Uses:  A, Y, TargetHalfTrack
;; Keeps: X
;; Also: MYSEEK2 (DOS33)
.proc SeekHalfTrack

    ;; The half-track to seek to, held in <FoundTrack>'s byte while the record is read, as DOS 3.2 does.
    Target = FoundTrack

    sta Target
    jsr SlotNumber
    lda Drive1HalfTracks,y
    bit SelectedDrive
    bmi HavePosition                ; drive 1
    lda Drive2HalfTracks,y

    ;; Notes where the head is now.
    ;; Also: WASD0 (DOS33)
    HavePosition:
    sta CurrentTrack
    lda Target
    bit SelectedDrive
    bmi RecordDrive1
    sta Drive2HalfTracks,y          ; where it will be
    bpl Move                        ; always

    ;; Records drive 1's new position.
    ;; Also: ISDRV1 (DOS33)
    RecordDrive1:
    sta Drive1HalfTracks,y

    ;; Moves the head.
    ;; Also: GOSEEK (DOS33)
    Move:
    jmp DiskII::MoveHead
.endproc

;; Turns slot * 16 in X into the slot number in Y.
;; In:    X = slot * 16
;; Out:   Y = A = the slot
;; Keeps: X
;; Also: XTOY (DOS33)
.proc SlotNumber
    txa
    lsr a
    lsr a
    lsr a
    lsr a
    tay
    rts
.endproc

;; Records that the head of the request's drive is on track A: stores A times 2, the half-track, in the drive's byte of
;; <Drive1HalfTracks> or <Drive2HalfTracks>.
;; In:    A = the track, X = slot * 16, Request = the request
;; Out:   SelectedDrive = bit 7 set for drive 1
;; Uses:  A, Y
;; Keeps: X
;; Also: SETTRK (DOS33)
.proc SetTrack
    pha
    lda Request + DiskRequest::DRIVE
    ror a
    ror SelectedDrive               ; bit 0 of the drive number into bit 7: set for drive 1
    jsr SlotNumber
    pla
    asl a                           ; the half-track
    bit SelectedDrive
    bmi Drive1
    sta Drive2HalfTracks,y
    bpl Return                      ; always

    ;; Stores it for drive 1.
    ;; Also: ONDRV1 (DOS33)
    Drive1:
    sta Drive1HalfTracks,y

    ;; Also: SETRTS (DOS33)
    Return:
    rts
.endproc

;; The number in the address field for each of the driver's sector numbers: the even ones, then the odd ones.
;;
;; The driver's consecutive sectors so lie two apart on the disk. The Z80's half adds its own interleave on top,
;; <Bios::SectorTable>. DOS 3.3's table of the same name, its INTRLEAV (Dos/Formatter.asm), differs, so the two systems
;; number a disk's sectors differently.
PhysicalSectors:
    .byte $0, $2, $4, $6, $8, $A, $C, $E
    .byte $1, $3, $5, $7, $9, $B, $D, $F

;; Reads CP/M from the system tracks into the Apple's $A400 and up, the Z80's $9400.
;;
;; It starts at track 0 sector 11, just after the loader's own ten sectors, and takes <LoadSystem::COLD_SECTORS>
;; sectors, the CCP, the BDOS and the Z80's BIOS, when the cold start calls it. The cold start then changes the count to
;; <LoadSystem::WARM_SECTORS>, for the warm boots, which leave the BIOS alone. On an error it prints ERR with a beep and
;; starts over, for as long as it takes.
;; Out: Request = the last read's, but for the track and the sector, which are the next one's, and
;;   <DiskRequest::BUFFER>, which is the page at $0800, for the BIOS
;; Uses: A, X, Y
.proc LoadSystem

    ;; The CCP's, the BDOS's and the BIOS's sectors.
    COLD_SECTORS = 28

    ;; The CCP's and the BDOS's sectors.
    WARM_SECTORS = 22

    ;; The first sector, after the boot sector and the loader's ten.
    FIRST_SECTOR = 11

    ;; The controller's slot times 16: CP/M starts from slot 6.
    BOOT_SLOT = $60

    lda #>(CCP_BASE + APPLE_OFFSET)
    sta Request + DiskRequest::BUFFER + 1
    ldy #0
    sty Request + DiskRequest::BUFFER
    sty Request + DiskRequest::TRACK
    iny
    sty Request + DiskRequest::DRIVE
    .assert DISK_READ = 1, "The command to read is the drive's number."
    sty Request + DiskRequest::COMMAND
    lda #BOOT_SLOT
    sta Request + DiskRequest::SLOT_TIMES_16
    lda #FIRST_SECTOR
    sta Request + DiskRequest::SECTOR

    ;; Loads the count of sectors; its operand is <SectorCount>.
    LoadCount:
    lda #COLD_SECTORS

    ;; Reads the next sector. A = the sectors left.
    NextSector:
    pha
    php
    sei
    jsr Rwts
    bcc Loaded
    jsr PrintError
    plp
    pla
    jmp LoadSystem

    ;; Moves on to the next page and sector.
    Loaded:
    plp
    inc Request + DiskRequest::BUFFER + 1
    ldx Request + DiskRequest::SECTOR
    inx
    cpx #TRACK_SECTORS
    bne SameTrack
    ldx #0
    inc Request + DiskRequest::TRACK

    ;; Counts the sector.
    SameTrack:
    stx Request + DiskRequest::SECTOR
    pla
    sec
    sbc #1
    bne NextSector
    lda #>SectorBufferPage
    sta Request + DiskRequest::BUFFER + 1
    rts
.endproc

;; The sectors <LoadSystem> reads, its LDA's operand: <LoadSystem::COLD_SECTORS> until the cold start changes it.
SectorCount = LoadSystem::LoadCount + 1

    .res $1000 - *, $FF
