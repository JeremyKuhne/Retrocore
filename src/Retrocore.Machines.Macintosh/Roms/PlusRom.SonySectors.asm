; retrocore: style=strict
;; Macintosh Plus and SE ROMs: the disk's driver, sectors and tracks ($418BDE-$4194D5 and $435AC0-$4363B5)
;;
;; What the driver (PlusRom.SonyDriver.asm) does with the bytes on a disk: it finds sectors, reads and writes them, and
;; formats and verifies whole disks. A bit cell has 2 microseconds, so a byte comes or goes every 16, and the loops here
;; are timed for that.
;;
;; A track has 12 to 8 sectors. Each has groups of bytes that let the IWM find where a byte starts (<SYNC_BYTES>), an
;; address between marks, and the data between marks. Every byte on the disk has bit 7 set and has no more than two
;; zeros in a row. 64 of these are used besides the marks', so a byte carries 6 bits (<NibbleTable>). Three bytes of a
;; sector become four on the disk: first one with the top two bits of all three, and then the low six of each.

;; The first byte that <DenibbleTable> has an entry for, and how many bits a byte on the disk carries.
FIRST_NIBBLE = $96
NIBBLE_BITS = 6

;; The low bits of a byte that go into a byte on the disk of their own.
LOW_BITS = %00111111

;; The top bits of a byte.
TOP_BITS = %11000000

;; How many bytes a group has for the IWM to find where bytes start.
SYNC_BYTES = 6

;; How often the driver looks for a byte from the disk before it takes the disk for a blank one, and how many it wants.
BLANK_LOOKS = 128
BYTES_WANTED = 3

;; How many bytes the driver goes through to find a sector's address, for a drive without a speed of its own, and for
;; one that has it.
ADDRESS_BYTES = 1500
NEW_ADDRESS_BYTES = 1468

;; The place in <NibbleTable> of $AD, the last of the marks before a sector's data.
DATA_MARK_3 = $0B

;; How many bytes after a sector's address the driver looks for its data.
DATA_MARK_BYTES = 48

;; The bit of the IWM's handshake that is clear if a byte came too late.
IN_TIME_BIT = 6

;; What a sector's address says of the disk's format: how the sectors follow each other, every second one, and in bit 5,
;; that there are two sides.
FORMAT_ONE_SIDE = $02
FORMAT_TWO_SIDES = $22

;; What is around a sector's data on the disk while it is formatted, as offsets from <SectorTemplate>.
.enum Template
    ;; The bytes with which a sector starts and which are also in the gap before it.
    SYNC = 0
    ;; The address's marks.
    MARKS = 6
    ;; The address: the track's low six bits, the sector, the side with the track's bit 6, the format, and a sum of
    ;; them.
    ADDRESS = 9
    ;; What ends the address, and with it also a sector's data.
    ADDRESS_END = 14
    ;; The bytes before the data's marks, those marks, and the sector's number again.
    DATA_SYNC = 17
    DATA_MARKS = 23
    SECTOR = 26
    ;; How many bytes this has.
    SIZE = 27
.endenum

;; How many bytes a sector's data, its tags and their sum have on the disk.
DATA_NIBBLES = (TAG_BYTES + DISK_BLOCK_BYTES) * 4 / 3 + 4 + 1

;; How many groups of <Template::SYNC> a track starts with when it is formatted.
TRACK_START_GROUPS = 200

;; How many groups the gap before a sector has at first, and the least that will do.
START_GAP = 7
LEAST_GAP = 4

;; How many bytes went by after a track's end up to its first sector's address, together with what <FindAddress> has
;; left of its limit, if that is <ADDRESS_BYTES>. But it is <NEW_ADDRESS_BYTES> here for a gap of up to 8 groups, as
;; <FormatTrack> doesn't give it the drive, so the gap comes out some 6 groups too long.
GAP_LIMIT = 1504

;; How many bytes the IWM reads for a group of <SYNC_BYTES>: they are written as 48 bits, but each is read with 10 bits.
SYNC_READ = 5

;; The bit of <DiskVariable::TRACK>'s high byte for the disk's upper side.
SIDE_1_BYTE_BIT = SIDE_1_BIT - 8

;; The marks before a sector's address, and the ones after it: three bytes, and two of these.
AddressMarks:
    .byte $D5, $AA, $96, $DE, $AA, $FF

;; Goes to <PreparePolling> through <PreparePollingVector>.
.proc StartPolling
    move.l [PreparePollingVector].w,-[a7]
    rts
.endproc

;; Gets ready to take serial port A's bytes while the disk is used, and holds interrupts off.
;;
;; The VIA's port A shows in bit 7 if the SCC has a byte: then it is clear. So "tst.b [a5]", and "move.b [a6],-[a7]" if
;; that is positive, takes it.
;; In: d0 = how many bytes are on the stack, with this routine's return address, up to where the serial bytes start
;; Out: a5 = the VIA's port A, a6 = the SCC's data register of port A, PolledBytesEnd = the end of the bytes on the
;;   stack
;; Keeps: d0-d7, a0-a4
.proc PreparePolling
    lea [SccReadBase + SCC_CHANNEL_A + SCC_DATA],a6
    lea [ViaBase + Via::BUFFER_A],a5
    ori #INTERRUPTS_HELD,sr
    move.l a7,[PolledBytesEnd].w
    add.l d0,[PolledBytesEnd].w
    rts
.endproc

;; Finds the next sector's address on the side of <DiskVariable::TRACK>, as <FindAddress> does.
;; In: a1 = <DiskVariables>, d1 = the drive's record in them, a word
.proc ReadAddress
    moveq #8,d0
    bsr StartPolling
    moveq #DriveLine::HEAD_0,d0
    btst #SIDE_1_BYTE_BIT,[DiskVariable::TRACK,a1]
    beq SetSide
    moveq #DriveLine::HEAD_1,d0
    SetSide:
    bsr.w SetDriveLine

    ;; Finds the next sector's address, with the drive's head selected already.
    ;; In: a1 = <DiskVariables>, d1 = the drive's record in them, a word, a5-a6 = as <PreparePolling> gives them.
    ;;   <FormatTrack> has other things in A1 and D1, which only changes how far this looks
    Selected:
    lea [AddressMarks,pc],a2
    move.l [FindAddressVector].w,-[a7]
    rts
.endproc

;; Finds the next sector's address on the track.
;; In: a1 = <DiskVariables>, d1 = the drive's record in them, a word, a2 = <AddressMarks>, a5-a6 = as <PreparePolling>
;;   gives them, (a7) = the return address, which goes to <DiskResume>
;; Out: d0 = one of the errors, or, 0 or more, how many bytes could still have gone by, a word, negative = set for an
;;   error, d1 = the track, and <SIDE_1_BIT>, a word, d2 = the sector, a word, d3 = the format, a word,
;;   a3 = <DenibbleTable>, less <FIRST_NIBBLE>, a4 = the IWM's data register, d4-d5, a0 = changed, (a7) = the serial
;;   port's bytes
;; Keeps: d6-d7, a1-a2, a5-a6
.proc FindAddress
    moveq #BYTES_WANTED,d3
    moveq #BLANK_LOOKS - 1,d2
    moveq #0,d5
    .if SE_ROM
    movea.l [IwmAddress].w,a4
    adda.w #Iwm::Q6_OFF,a4
    .else
    movea.l #IwmBase + Iwm::Q6_OFF,a4
    .endif
    move.l [a7]+,[DiskResume].w
    LookForByte:
    tst.b [a5]
    bmi CheckByte
    move.b [a6],-[a7]
    CheckByte:
    move.b [a4],d5
    dbf d2,CountByte
    moveq #ERROR_BLANK_DISK,d0
    bra.w Return
    CountByte:
    bpl LookForByte
    subq.w #1,d3
    bne LookForByte
    move.w #ADDRESS_BYTES,d0
    tst.b [DriveRecord::OWN_SPEED,a1,d1.w]
    beq LookForMarks
    move.w #NEW_ADDRESS_BYTES,d0
    LookForMarks:
    lea [DenibbleTable - FIRST_NIBBLE,pc],a3
    StartOver:
    movea.l a2,a0
    moveq #3,d1
    WaitMark:
    move.b [a4],d5
    bpl WaitMark
    tst.b [a5]
    bmi CheckLimit
    move.b [a6],-[a7]
    CheckLimit:
    dbf d0,CompareMark
    moveq #ERROR_NO_ADDRESS,d0
    bra Return
    CompareMark:
    cmp.b [a0]+,d5
    bne StartOver
    subq.w #1,d1
    bne WaitMark

    ; The track's low six bits go to the high byte of D1 for now. D4 has the sum.
    WaitTrack:
    move.b [a4],d5
    bpl WaitTrack
    move.b [0,a3,d5.w],d1
    move.b d1,d4
    ror.w #NIBBLE_BITS,d1
    WaitSector:
    move.b [a4],d5
    bpl WaitSector
    move.b [0,a3,d5.w],d2
    eor.b d2,d4

    ; The side is bit 5 of its byte, and so gets to bit 11.
    WaitSide:
    move.b [a4],d5
    bpl WaitSide
    move.b [0,a3,d5.w],d1
    eor.b d1,d4
    rol.w #NIBBLE_BITS,d1
    tst.b [a5]
    bmi WaitFormat
    move.b [a6],-[a7]
    WaitFormat:
    move.b [a4],d5
    bpl WaitFormat
    move.b [0,a3,d5.w],d3
    eor.b d3,d4
    WaitSum:
    move.b [a4],d5
    bpl WaitSum
    move.b [0,a3,d5.w],d5
    eor.b d5,d4
    bne BadSum

    ; Two of the marks after it.
    moveq #1,d4
    WaitEnd:
    move.b [a4],d5
    bpl WaitEnd
    tst.b [a5]
    bmi CompareEnd
    move.b [a6],-[a7]
    CompareEnd:
    cmp.b [a0]+,d5
    bne BadEnd
    dbf d4,WaitEnd
    Return:
    bra.w WaitPulse::Resume
    BadSum:
    moveq #ERROR_ADDRESS_SUM,d0
    bra Return
    BadEnd:
    moveq #ERROR_ADDRESS_END,d0
    bra Return
.endproc

;; The marks before a sector's data, and the ones after it: three bytes, and two of these.
DataMarks:
    .byte $D5, $AA, $AD, $DE, $AA, $FF

;; Reads the sector whose address <FindAddress> has just found, through <ReadSectorVector>.
.proc ReadSector
    lea [DataMarks,pc],a1
    move.l [ReadSectorVector].w,-[a7]
    rts
.endproc

;; Reads a sector's tags and its data, right after its address has been found. If <ComparingRead> is other than 0, it
;; only compares the data.
;;
;; The sum is in three bytes, D5 to D7. Each byte of the sector is added to one of them, with the carry of the one
;; before, and is mixed with another one on the disk, so an error changes all that follows.
;; In: a0 = where the data goes, a1 = <DataMarks>, a3-a6 = as <FindAddress> gives them, (a7) = the return address, which
;;   goes to <DiskResume>
;; Out: d0 = 0, or one of the errors, a word, negative = set for an error, BufTgFNum = the tags, 12 bytes, d1-d7, a0-a2
;;   = changed, (a7) = the serial port's bytes
;; Keeps: a3-a6
.proc ReadSectorData
    move.l [a7]+,[DiskResume].w
    moveq #DATA_MARK_BYTES,d2
    moveq #0,d3
    moveq #-1 << NIBBLE_BITS,d0

    ; D4 counts the bytes, 12 of the tags and then 512 of the data, in threes, less the last two.
    move.l #DISK_BLOCK_BYTES - 2 << 16 | TAG_BYTES - 2,d4
    moveq #0,d5
    moveq #0,d6
    moveq #0,d7
    StartOver:
    movea.l a1,a2
    moveq #3,d1
    WaitMark:
    move.b [a4],d3
    bpl WaitMark
    tst.b [a5]
    bmi CheckLimit
    move.b [a6],-[a7]
    CheckLimit:
    dbf d2,CompareMark
    moveq #ERROR_NO_DATA,d0
    bra FindAddress::Return
    CompareMark:
    cmp.b [a2]+,d3
    bne StartOver
    subq.w #1,d1
    bne WaitMark

    ; The sector's number, which goes before the tags.
    WaitNumber:
    move.b [a4],d3
    bpl WaitNumber
    lea [DiskSector + 1].w,a1
    move.b [0,a3,d3.w],[a1]+

    ; Three bytes of the tags: D1 has the top bits of all.
    NextTags:
    tst.b [a5]
    bmi WaitTops
    move.b [a6],-[a7]
    WaitTops:
    move.b [a4],d3
    bpl NextTags
    move.b [0,a3,d3.w],d1
    rol.b #2,d1
    move.b d1,d2
    and.b d0,d2
    WaitTag1:
    move.b [a4],d3
    bpl WaitTag1
    or.b [0,a3,d3.w],d2

    ; The carry of the last byte of the sum's bit 7 goes into the first addition.
    move.b d7,d3
    add.b d7,d3
    rol.b #1,d7
    eor.b d7,d2
    move.b d2,[a1]+
    addx.b d2,d5
    rol.b #2,d1
    move.b d1,d2
    and.b d0,d2
    WaitTag2:
    move.b [a4],d3
    bpl WaitTag2
    or.b [0,a3,d3.w],d2
    eor.b d5,d2
    move.b d2,[a1]+
    addx.b d2,d6
    rol.b #2,d1
    and.b d0,d1
    tst.b [a5]
    bmi WaitTag3
    move.b [a6],-[a7]
    WaitTag3:
    move.b [a4],d3
    bpl WaitTag3
    or.b [0,a3,d3.w],d1
    eor.b d6,d1
    move.b d1,[a1]+
    addx.b d1,d7
    subq.w #3,d4
    bpl NextTags

    ; The data.
    swap d4
    tst.b [ComparingRead].w
    beq WaitDataTops
    bra WaitCompareTops
    NextData:
    tst.b [a5]
    bmi WaitDataTops
    move.b [a6],-[a7]
    WaitDataTops:
    move.b [a4],d3
    bpl NextData
    move.b [0,a3,d3.w],d1
    rol.b #2,d1
    move.b d1,d2
    and.b d0,d2
    WaitData1:
    move.b [a4],d3
    bpl WaitData1
    or.b [0,a3,d3.w],d2
    move.b d7,d3
    add.b d7,d3
    rol.b #1,d7
    eor.b d7,d2
    move.b d2,[a0]+
    addx.b d2,d5
    rol.b #2,d1
    move.b d1,d2
    and.b d0,d2
    WaitData2:
    move.b [a4],d3
    bpl WaitData2
    or.b [0,a3,d3.w],d2
    eor.b d5,d2
    move.b d2,[a0]+
    addx.b d2,d6
    tst.w d4
    beq CheckSum
    rol.b #2,d1
    and.b d0,d1
    tst.b [a5]
    bmi WaitData3
    move.b [a6],-[a7]
    WaitData3:
    move.b [a4],d3
    bpl WaitData3
    or.b [0,a3,d3.w],d1
    eor.b d6,d1
    move.b d1,[a0]+
    addx.b d1,d7
    subq.w #3,d4
    bra NextData

    ; The same, but the bytes in memory are only compared.
    NextCompare:
    tst.b [a5]
    bmi WaitCompareTops
    move.b [a6],-[a7]
    WaitCompareTops:
    move.b [a4],d3
    bpl NextCompare
    move.b [0,a3,d3.w],d1
    rol.b #2,d1
    move.b d1,d2
    and.b d0,d2
    WaitCompare1:
    move.b [a4],d3
    bpl WaitCompare1
    or.b [0,a3,d3.w],d2
    move.b d7,d3
    add.b d7,d3
    rol.b #1,d7
    eor.b d7,d2
    cmp.b [a0]+,d2
    bne CheckCompare
    addx.b d2,d5
    rol.b #2,d1
    move.b d1,d2
    and.b d0,d2
    WaitCompare2:
    move.b [a4],d3
    bpl WaitCompare2
    or.b [0,a3,d3.w],d2
    eor.b d5,d2
    cmp.b [a0]+,d2
    bne Different
    addx.b d2,d6
    tst.w d4
    beq CheckSum
    rol.b #2,d1
    and.b d0,d1
    tst.b [a5]
    bmi WaitCompare3
    move.b [a6],-[a7]
    WaitCompare3:
    move.b [a4],d3
    bpl WaitCompare3
    or.b [0,a3,d3.w],d1
    eor.b d6,d1
    cmp.b [a0]+,d1
    CheckCompare:
    bne Different
    addx.b d1,d7
    subq.w #3,d4
    bra NextCompare

    ; The sum's three bytes, in the same form.
    CheckSum:
    tst.b [a5]
    bmi WaitSumTops
    move.b [a6],-[a7]
    WaitSumTops:
    move.b [a4],d3
    bpl WaitSumTops
    move.b [0,a3,d3.w],d1
    bmi BadSum
    rol.b #2,d1
    move.b d1,d2
    and.b d0,d2
    WaitSum1:
    move.b [a4],d3
    bpl WaitSum1
    move.b [0,a3,d3.w],d3
    bmi BadSum
    or.b d3,d2
    cmp.b d2,d5
    bne BadSum
    rol.b #2,d1
    move.b d1,d2
    and.b d0,d2
    WaitSum2:
    move.b [a4],d3
    bpl WaitSum2
    move.b [0,a3,d3.w],d3
    bmi BadSum
    or.b d3,d2
    cmp.b d2,d6
    bne BadSum
    rol.b #2,d1
    and.b d0,d1
    tst.b [a5]
    bmi WaitSum3
    move.b [a6],-[a7]
    WaitSum3:
    move.b [a4],d3
    bpl WaitSum3
    move.b [0,a3,d3.w],d3
    bmi BadSum
    or.b d3,d1
    cmp.b d1,d7
    beq CheckEnd
    BadSum:
    moveq #ERROR_DATA_SUM,d0
    bra Return
    Different:
    moveq #ERROR_COMPARE,d0
    bra Return

    ; Two of the marks after the data.
    CheckEnd:
    moveq #1,d4
    WaitEnd:
    move.b [a4],d3
    bpl WaitEnd
    tst.b [a5]
    bmi CompareEnd
    move.b [a6],-[a7]
    CompareEnd:
    cmp.b [a2]+,d3
    bne BadEnd
    dbf d4,WaitEnd
    moveq #0,d0
    Return:
    bra.w WaitPulse::Resume
    BadEnd:
    moveq #ERROR_DATA_END,d0
    bra Return
.endproc

;; The six bits of each byte from <FIRST_NIBBLE> on that can be on a disk. The others have $FF.
DenibbleTable:
    .byte $00, $01, $FF, $FF, $02, $03, $FF, $04, $05, $06 ; $96 on
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $07, $08, $FF, $FF, $FF, $09, $0A, $0B, $0C, $0D ; $A0 on
    .byte $FF, $FF, $0E, $0F, $10, $11, $12, $13, $FF, $14, $15, $16, $17, $18, $19, $1A ; $B0 on
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $1B, $FF, $1C, $1D, $1E ; $C0 on
    .byte $FF, $FF, $FF, $1F, $FF, $FF, $20, $21, $FF, $22, $23, $24, $25, $26, $27, $28 ; $D0 on
    .byte $FF, $FF, $FF, $FF, $FF, $29, $2A, $2B, $FF, $2C, $2D, $2E, $2F, $30, $31, $32 ; $E0 on
    .byte $FF, $FF, $33, $34, $35, $36, $37, $38, $FF, $39, $3A, $3B, $3C, $3D, $3E, $3F ; $F0 on

;; What is written before a sector's data: a group for the IWM to find where bytes start, and the first two marks.
;; <WriteSectorData> sends the third one, $AD, from <NibbleTable>.
DataStart:
    .byte $FF, $3F, $CF, $F3, $FC, $FF, $D5, $AA

;; Writes the sector whose address <FindAddress> has just found, through <WriteSectorVector>.
.proc WriteSector
    lea [DataStart,pc],a2
    move.l [WriteSectorVector].w,-[a7]
    rts
.endproc

;; Writes a sector's tags and its data, right after its address has been found.
;; In: a0 = the data, a2 = <DataStart>, a4-a6 = as <FindAddress> gives them, DiskSector = the sector's number,
;;   <BufTgFNum> on = the tags, (a7) = the return address, which goes to <DiskResume>
;; Out: d0 = 0, or <ERROR_LATE_WRITE>, a word, negative = set for that, d1-d7, a0-a3 = changed, (a7) = the serial port's
;;   bytes
;; Keeps: a4-a6
.proc WriteSectorData
    move.l [a7]+,[DiskResume].w
    lea [DiskSector + 1].w,a1
    move.l #DISK_BLOCK_BYTES + 1 << 16 | TAG_BYTES - 3,d4
    moveq #0,d2
    moveq #0,d3
    .if SE_ROM
    movea.l [IwmAddress].w,a3
    tst.b [Iwm::Q6_ON,a3]
    .else
    movea.l #IwmBase + Iwm::Q6_ON,a3

    ; Q6 is on, and Q7 on starts to write.
    tst.b [a3]
    .endif
    moveq #SYNC_BYTES,d0
    moveq #0,d5
    .if SE_ROM
    move.b [a2]+,[Iwm::Q7_ON,a3]
    lea [Iwm::Q6_ON,a3],a3
    .else
    move.b [a2]+,[IwmBase + Iwm::Q7_ON]
    .endif
    moveq #0,d6
    moveq #0,d7
    NextStart:
    move.b [a2]+,d1
    WaitStart:
    tst.b [a4]
    bpl WaitStart
    move.b d1,[a3]
    tst.b [a5]
    bmi StartDone
    move.b [a6],-[a7]
    StartDone:
    subq.w #1,d0
    bne NextStart
    move.b [a2]+,d1
    lea [NibbleTable,pc],a2
    WaitLastMark:
    tst.b [a4]
    bpl WaitLastMark
    move.b d1,[a3]

    ; The loop is entered in its middle: the third mark goes out as if it were the second of three bytes, and then the
    ; sector's number.
    moveq #DATA_MARK_3,d1
    move.b [a1]+,d2
    bra Enter
    StartData:
    movea.l a0,a1
    NextBytes:
    addx.b d2,d7
    eor.b d6,d2
    move.b d2,d3
    lsr.w #6,d3
    WaitTops:
    tst.b [a4]
    bpl WaitTops
    move.b [0,a2,d3.w],[a3]
    subq.w #3,d4
    move.b d7,d3
    add.b d7,d3
    rol.b #1,d7
    andi.b #LOW_BITS,d0
    Poll:
    tst.b [a5]
    bmi WaitByte1
    move.b [a6],-[a7]
    WaitByte1:
    tst.b [a4]
    bpl Poll
    move.b [0,a2,d0.w],[a3]
    Enter:
    move.b [a1]+,d0
    addx.b d0,d5
    eor.b d7,d0
    move.b d0,d3
    rol.w #2,d3
    andi.b #LOW_BITS,d1
    WaitByte2:
    tst.b [a4]
    bpl WaitByte2
    move.b [0,a2,d1.w],[a3]
    move.b [a1]+,d1
    addx.b d1,d6
    eor.b d5,d1
    move.b d1,d3
    rol.w #2,d3
    andi.b #LOW_BITS,d2
    tst.b [a5]
    bmi WaitByte3
    move.b [a6],-[a7]
    WaitByte3:
    tst.b [a4]
    bpl WaitByte3
    move.b [0,a2,d2.w],[a3]
    move.b [a1]+,d2
    tst.w d4
    bne NextBytes
    swap d4
    bne StartData

    ; The last two bytes, and the sum.
    clr.b d3
    lsr.w #6,d3
    WaitLastTops:
    tst.b [a4]
    bpl WaitLastTops
    move.b [0,a2,d3.w],[a3]
    move.b d5,d3
    rol.w #2,d3
    move.b d6,d3
    rol.w #2,d3
    andi.b #LOW_BITS,d0
    WaitLast1:
    tst.b [a4]
    bpl WaitLast1
    move.b [0,a2,d0.w],[a3]
    andi.b #LOW_BITS,d1
    tst.b [a5]
    bmi WaitLast2
    move.b [a6],-[a7]
    WaitLast2:
    tst.b [a4]
    bpl WaitLast2
    move.b [0,a2,d1.w],[a3]
    move.b d7,d3
    lsr.w #6,d3
    WaitSumTops:
    tst.b [a4]
    bpl WaitSumTops
    move.b [0,a2,d3.w],[a3]
    andi.b #LOW_BITS,d5
    WaitSum1:
    tst.b [a4]
    bpl WaitSum1
    move.b [0,a2,d5.w],[a3]
    andi.b #LOW_BITS,d6
    tst.b [a5]
    bmi WaitSum2
    move.b [a6],-[a7]
    WaitSum2:
    tst.b [a4]
    bpl WaitSum2
    move.b [0,a2,d6.w],[a3]
    andi.b #LOW_BITS,d7
    WaitSum3:
    tst.b [a4]
    bpl WaitSum3
    move.b [0,a2,d7.w],[a3]

    ; The marks after it.
    lea [DataEnd,pc],a2
    moveq #3,d2
    WaitEnd:
    move.b [a4],d1
    bpl WaitEnd
    move.b [a2]+,[a3]
    tst.b [a5]
    bmi EndPolled
    move.b [a6],-[a7]
    EndPolled:
    dbf d2,WaitEnd
    moveq #0,d0
    btst #IN_TIME_BIT,d1
    bne WriteDone
    moveq #ERROR_LATE_WRITE,d0
    WriteDone:
    .if SE_ROM
    tst.b [Iwm::Q7_OFF - Iwm::Q6_ON,a3]
    .else
    tst.b [IwmBase + Iwm::Q7_OFF]
    .endif
    bra.w WaitPulse::Resume
.endproc

;; What is written after a sector's data.
DataEnd:
    .byte $DE, $AA, $FF, $FF

;; The byte on the disk for each six bits.
NibbleTable:
    .byte $96, $97, $9A, $9B, $9D, $9E, $9F, $A6, $A7, $AB, $AC, $AD, $AE, $AF, $B2, $B3
    .byte $B4, $B5, $B6, $B7, $B9, $BA, $BB, $BC, $BD, $BE, $BF, $CB, $CD, $CE, $CF, $D3
    .byte $D6, $D7, $D9, $DA, $DB, $DC, $DD, $DE, $DF, $E5, $E6, $E7, $E9, $EA, $EB, $EC
    .byte $ED, $EE, $EF, $F2, $F3, $F4, $F5, $F6, $F7, $F9, $FA, $FB, $FC, $FD, $FE, $FF

;; What <FormatTrack> writes before a sector's data, a <Template>: <FillTemplates> has the address, whose bytes are 0
;; here.
SectorTemplate:
    .byte $FF, $3F, $CF, $F3, $FC, $FF
    .byte $D5, $AA, $96, 0, 0, 0, 0, 0
    .byte $DE, $AA, $FF
    .byte $FF, $3F, $CF, $F3, $FC, $FF
    .byte $D5, $AA, $AD, 0
    .byte 0 ; to an even address

;; The control call that formats a disk drive's disk. It doesn't wait as the other calls do, but only returns at the
;; end.
;; In: a0 = the request, an <IoParam>, a1 = <DiskVariables>, d1 = the drive's record in them, a word
.proc FormatDisk
    suba.w #DISK_BLOCK_BYTES,a7

    ; The templates of the track's sectors go on the stack.
    move.l a7,[DiskVariable::BUFFER,a1]
    tst.b [DriveRecord::TWO_HEADS,a1,d1.w]
    smi [DiskVariable::CALL,a1]
    bpl SidesKnown
    cmpi.w #1,[IoParam::CONTROL_PARAMETERS,a0]
    bne SidesKnown
    clr.b [DiskVariable::CALL,a1]
    SidesKnown:
    tst.b [DiskVariable::CALL,a1]
    sne [DriveRecord::TWO_SIDED,a1,d1.w]
    move.w #START_GAP,[DiskVariable::SECTORS,a1]
    bsr.w TurnMotorOnNow
    movea.l [DiskVariables].w,a1
    movea.l [DiskVariable::BUFFER,a1],a0
    lea [SectorTemplate,pc],a1
    moveq #MOST_SECTORS - 1,d0
    NextTemplate:
    moveq #Template::SIZE - 1,d1
    movea.l a1,a2
    NextByte:
    move.b [a2]+,[a0]+
    dbf d1,NextByte
    dbf d0,NextTemplate
    bsr.w PointToDrive::Record
    clr.w [DiskVariable::TRACK,a1]
    NextTrack:
    bsr GoToNewTrack
    bne EndDisk
    bsr.w FormatTrack
    bne EndDisk
    bsr.w PointToDrive::Record
    bclr #SIDE_1_BYTE_BIT,[DiskVariable::TRACK,a1]
    addq.w #1,[DiskVariable::TRACK,a1]
    cmpi.w #TRACKS,[DiskVariable::TRACK,a1]
    blt NextTrack
    moveq #0,d0

    ;; Ends <FormatDisk> or <VerifyDisk>.
    ;; In: a1 = <DiskVariables>, d0 = the result, a word, (a7) = the 512 bytes of a sector
    EndDisk:
    move.w [DiskVariable::MOTOR_ON_TIME,a1],d2
    adda.w #DISK_BLOCK_BYTES,a7
    bra.w TransferDisk::EndWithMotor
.endproc

;; The fastest and the slowest speed for each 16 tracks when a disk is formatted, as in <SpeedLimits>, but only 1% to
;; either side.
FormatSpeedLimits:
    .dbyt $11BC, $1162, $1359, $12F7, $1549, $14DD, $17A6, $172E, $1A9A, $1A14

;; Moves the heads to <DiskVariable::TRACK>. Every 16 tracks, it checks the speed too.
;; In: a1 = <DiskVariables>, d1 = the drive's record in them, a word
;; Out: d0 = 0, or one of the errors, a word, zero = set for 0. When the heads can't move, zero is clear but D0 is 0, so
;;   that formatting ends as if it had worked
.proc GoToNewTrack
    move.b [DiskVariable::SPEED_TRIES,a1],[DiskVariable::SPEEDS_LEFT,a1]
    CheckTrack:
    move.w [DiskVariable::TRACK,a1],d6
    bsr.w GoToTrackNow
    bsr.w PointToDrive::Record
    move.w [DriveRecord::TRACK,a1,d1.w],d6
    bmi Done
    tst.b [DriveRecord::OWN_SPEED,a1,d1.w]
    bmi Right
    moveq #ZONE_TRACKS - 1,d0
    and.b d6,d0
    bne Right
    lsr.w #4,d6
    lsl.w #3,d6
    lea [DriveRecord::SPEEDS,a1,d1.w],a2
    lea [ZoneSpeed::TIME,a2,d6.w],a2
    move.l [Ticks].w,d2
    move.l d2,[a2]
    lea [Measured,pc],a3
    bra.w MeasureAt::MeanSpeed
    Measured:
    bmi NoSpeed
    move.w -[a2],d0

    ; Half a step is enough here.
    lsr.w #1,d0
    lea [FormatSpeedLimits,pc],a0
    lsr.w #1,d6
    adda.w d6,a0
    cmp.w [a0]+,d4
    bgt WrongSpeed
    neg.w d0
    cmp.w [a0],d4
    bgt Right
    WrongSpeed:
    sub.w d0,-[a2]
    clr.l [ZoneSpeed::TIME,a2]
    subq.b #1,[DiskVariable::SPEEDS_LEFT,a1]
    bpl CheckTrack
    NoSpeed:
    moveq #ERROR_SPEED,d0
    bra Done
    Right:
    moveq #0,d0
    Done:
    rts
.endproc

;; Formats a track, on both sides if the disk has two, and checks that its first sector comes right after its end. The
;; gap between the sectors is made longer or shorter until they fill the track.
;; In: DiskVariable::TRACK = the track, DiskVariable::BUFFER = the templates
;; Out: d0 = 0, or one of the errors, a word, zero = set for 0
.proc FormatTrack
    bsr.w PointToDrive::Record
    move.w [DiskVariable::TRACK,a1],d6
    move.w d6,d1
    bclr #SIDE_1_BIT,d1
    lsr.w #4,d1
    moveq #MOST_SECTORS,d0
    sub.w d1,d0
    move.w d0,[DiskVariable::FIRST_SECTOR,a1]
    bsr.w FillTemplates
    WriteAgain:
    bsr.w WriteTrack
    beq Written
    bsr.w KeepResult
    andi #LET_INTERRUPTS,sr
    bra.w Done

    ; Finds the next address, which must be sector 0's.
    Written:
    bsr.w ReadAddress::Selected
    bmi AddressRead
    tst.b d2
    beq AddressRead
    moveq #ERROR_FORMAT_START,d0
    AddressRead:
    bsr.w KeepResult
    andi #LET_INTERRUPTS,sr

    ; How many groups went by before it? That is the gap at the track's end.
    lea [DiskVariable::SECTORS,a1],a0
    move.w [DriverError].w,d0
    bmi Shorter
    move.l #GAP_LIMIT,d2
    sub.w d0,d2
    divu #SYNC_READ,d2
    move.w #ERROR_FORMAT_GAPS,[DriverError].w
    sub.w [a0],d2
    bmi TooShort

    ; If it is longer than the others by two groups or more for each sector, the next track gets longer ones.
    ext.l d2
    divu [DiskVariable::FIRST_SECTOR,a1],d2
    beq GapRight
    subq.w #1,d2
    beq GapRight
    addq.w #1,[a0]
    GapRight:
    bsr.w PointToDrive::Record
    bset #SIDE_1_BYTE_BIT,[DiskVariable::TRACK,a1]
    bne SidesDone
    tst.b [DiskVariable::CALL,a1]
    bne.w FormatTrack
    SidesDone:
    clr.w [DriverError].w
    Done:
    move.w [DriverError].w,d0
    rts
    TooShort:
    addq.w #1,d2
    beq GapRight
    Shorter:
    subq.w #1,[a0]
    cmpi.w #LEAST_GAP,[a0]
    blt Done
    bra WriteAgain
.endproc

;; Writes a side of a track: every sector gets its address and data that is all zeros.
;; In: d6 = the track, with <SIDE_1_BIT>, a word, (a7) = the return address, which goes to <DiskResume>
;; Out: d0 = 0, or <ERROR_LATE_WRITE>, a word, zero = set for 0, a1 = <SectorTemplate>, (a7) = the serial port's bytes
.proc WriteTrack
    move.l [a7]+,[DiskResume].w
    moveq #DriveLine::HEAD_0,d0
    movea.l [DiskVariables].w,a1
    tst.b [DiskVariable::CALL,a1]
    beq SetSide
    btst #SIDE_1_BIT,d6
    beq SetSide
    moveq #DriveLine::HEAD_1,d0
    SetSide:
    bsr.w SetDriveLine
    moveq #4,d0
    bsr.w StartPolling
    .if SE_ROM
    movea.l [IwmAddress].w,a4
    lea [Iwm::Q6_ON,a4],a3
    .else
    movea.l #IwmBase + Iwm::Q6_ON,a3
    movea.l #IwmBase + Iwm::Q6_OFF,a4
    .endif
    movea.l [DiskVariable::BUFFER,a1],a0
    move.w [DiskVariable::FIRST_SECTOR,a1],d0
    move.w [DiskVariable::SECTORS,a1],d1
    subq.w #2,d1
    lea [SectorTemplate,pc],a1
    move.w #TRACK_START_GROUPS - 1,d3
    tst.b [a3]
    .if SE_ROM
    move.b d3,[Iwm::Q7_ON,a4]
    lea [Iwm::Q6_OFF,a4],a4
    .else
    move.b d3,[IwmBase + Iwm::Q7_ON]
    .endif
    NextStart:
    movea.l a1,a2
    moveq #SYNC_BYTES / 2 - 1,d2
    NextPair:
    move.b [a2]+,d4
    WaitFirst:
    tst.b [a4]
    bpl WaitFirst
    move.b d4,[a3]
    move.b [a2]+,d4
    tst.b [a5]
    bmi WaitSecond
    move.b [a6],-[a7]
    WaitSecond:
    tst.b [a4]
    bpl WaitSecond
    move.b d4,[a3]
    dbf d2,NextPair
    dbf d3,NextStart

    ; The gap.
    NextSector:
    move.w d1,d3
    NextGroup:
    movea.l a1,a2
    moveq #SYNC_BYTES - 1,d2
    WaitGap:
    tst.b [a4]
    bpl WaitGap
    move.b [a2]+,[a3]
    tst.b [a5]
    bmi GapPolled
    move.b [a6],-[a7]
    GapPolled:
    dbf d2,WaitGap
    dbf d3,NextGroup
    moveq #Template::SIZE - 1,d2
    WaitTemplate:
    tst.b [a4]
    bpl WaitTemplate
    move.b [a0]+,[a3]
    tst.b [a5]
    bmi TemplatePolled
    move.b [a6],-[a7]
    TemplatePolled:
    dbf d2,WaitTemplate
    move.w #DATA_NIBBLES - 1,d2
    WaitData:
    tst.b [a4]
    bpl WaitData
    move.b #FIRST_NIBBLE,[a3]
    tst.b [a5]
    bmi DataPolled
    move.b [a6],-[a7]
    DataPolled:
    dbf d2,WaitData
    moveq #3,d2
    addq.w #Template::ADDRESS_END - SYNC_BYTES,a2
    WaitEnd:
    tst.b [a4]
    bpl WaitEnd
    move.b [a2]+,[a3]
    dbf d2,WaitEnd
    subq.w #1,d0
    bgt NextSector
    move.b [a4],d0
    moveq #0,d2
    btst #IN_TIME_BIT,d0
    bne InTime
    moveq #ERROR_LATE_WRITE,d0
    bra WriteDone
    InTime:
    moveq #0,d0
    WriteDone:
    .if SE_ROM
    tst.b [Iwm::Q7_OFF - Iwm::Q6_ON,a3]
    .else
    tst.b [IwmBase + Iwm::Q7_OFF]
    .endif
    move.l [DiskResume].w,-[a7]
    tst.w d0
    rts
.endproc

;; Writes the addresses of a track's sectors into the templates.
;; In: d0 = how many sectors, a word, d6 = the track, with <SIDE_1_BIT>, a word, DiskVariable::BUFFER = the templates
;; Keeps: d0-d7, a0-a1
.proc FillTemplates
    movem.l d0-d7/a0-a1,-[a7]
    movea.l [DiskVariables].w,a1
    movea.l [DiskVariable::BUFFER,a1],a0
    moveq #FORMAT_ONE_SIDE,d3
    tst.b [DiskVariable::CALL,a1]
    beq FormatKnown
    moveq #FORMAT_TWO_SIDES,d3

    ; D2 is the track, D6 the side, and D7 the format, all as bytes for the disk. D5 is the sum but for the sector.
    FormatKnown:
    movea.l [NibbleTableAddress].w,a1
    move.b [0,a1,d3.w],d7
    move.b d3,d5
    moveq #LOW_BITS,d3
    and.b d6,d3
    move.b [0,a1,d3.w],d2
    eor.b d3,d5
    lsr.w #NIBBLE_BITS,d6
    eor.b d6,d5
    move.b [0,a1,d6.w],d6

    ; The first, third and other odd places get the sectors from 0 on, the even ones those from the middle on.
    move.w d0,d1
    subq.w #1,d1
    lsr.w #1,d1
    addq.w #1,d1
    swap d1
    clr.w d1
    NextSector:
    move.b [0,a1,d1.w],d3
    moveq #0,d4
    move.b d5,d4
    eor.b d1,d4
    adda.w #Template::ADDRESS,a0
    move.b d2,[a0]+
    move.b d3,[a0]+
    move.b d6,[a0]+
    move.b d7,[a0]+
    move.b [0,a1,d4.w],[a0]+
    adda.w #Template::SECTOR - Template::ADDRESS_END,a0
    move.b d3,[a0]+
    addq.w #1,d1
    swap d1
    subq.w #1,d0
    bne NextSector
    movem.l [a7]+,d0-d7/a0-a1
    rts
.endproc

;; The control call that reads all of a disk drive's disk, from the last track to the first. It only returns at the end.
;; In: a1 = <DiskVariables>, d1 = the drive's record in them, a word
.proc VerifyDisk
    suba.w #DISK_BLOCK_BYTES,a7
    move.l a7,[DiskVariable::BUFFER,a1]
    bsr.w TurnMotorOnNow

    ; D2 is the zone, D4 has a bit for each sector, and D6 is the track.
    moveq #TRACKS / ZONE_TRACKS - 1,d2
    move.w #(1 << 7) - 1,d4
    moveq #TRACKS - 1,d6
    NextZone:
    lsl.w #1,d4
    addq.w #1,d4
    moveq #ZONE_TRACKS - 1,d3
    NextTrack:
    movem.l d2-d6,-[a7]
    bsr.w GoToTrackNow
    movem.l [a7]+,d2-d6
    bsr.w PointToDrive::Record
    move.w [DriveRecord::TRACK,a1,d1.w],d0
    bmi EndVerify
    bsr VerifyTrack
    bne EndVerify
    subq.w #1,d6
    dbf d3,NextTrack
    dbf d2,NextZone
    EndVerify:
    bra.w FormatDisk::EndDisk
.endproc

;; Reads all sectors of a track, on both sides if the disk has two.
;; In: a1 = <DiskVariables>, d1 = the drive's record in them, a word, d2 = the zone of 16 tracks, a word, d4 = a bit for
;;   each sector, a word
;; Out: d0 = 0, or one of the errors, a word, zero = set for 0, d1, d7, a0-a6 = changed
;; Keeps: d2-d6
.proc VerifyTrack
    movem.l d2-d6,-[a7]
    ori #INTERRUPTS_HELD,sr
    lea [DiskVariable::SECTORS,a1],a0

    ; The sectors that are missing yet, and how many addresses may go by: these two are copied for the other side.
    move.w d4,[a0]
    moveq #MOST_SECTORS,d3
    sub.w d2,d3
    lsl.w #2,d3
    move.w d3,[2,a0]
    move.l [a0]+,[a0]+
    bclr #SIDE_1_BYTE_BIT,[DiskVariable::TRACK,a1]
    NextSector:
    move.l d1,d6
    bsr.w ReadAddress
    bpl AddressFound
    bsr KeepResult
    andi #LET_INTERRUPTS,sr
    bra Return
    AddressFound:
    lea [DiskVariable::FIRST_SECTOR,a1],a0
    move.w d2,[a0]+
    move.w [a0]+,d0
    bclr d2,d0
    bne ReadIt
    bsr KeepResult
    andi #LET_INTERRUPTS,sr
    lea [DiskVariable::SECTORS + 2,a1],a0
    bra CountAddress
    ReadIt:
    cmpi.b #ONE_SIDED_FORMAT,d3
    sgt [DriveRecord::TWO_SIDED,a1,d6.w]
    movea.l [DiskVariable::BUFFER,a1],a0
    clr.b [ComparingRead].w
    bsr.w ReadSector
    bsr KeepResult
    tst.w d0
    bne Return
    lea [DiskVariable::FIRST_SECTOR,a1],a0
    move.w [a0]+,d2
    move.w [a0],d0
    bclr d2,d0
    move.w d0,[a0]+
    beq SideDone
    CountAddress:
    subq.w #1,[a0]
    bne NextSector
    moveq #ERROR_VERIFY,d0
    bra Return
    SideDone:
    bsr.w PointToDrive::Record
    tst.b [DriveRecord::TWO_SIDED,a1,d1.w]
    beq TrackDone
    bset #SIDE_1_BYTE_BIT,[DiskVariable::TRACK,a1]
    bne TrackDone
    addq.w #2,a0
    move.l [a0],-[a0]
    bra NextSector
    TrackDone:
    moveq #0,d0
    Return:
    andi #LET_INTERRUPTS,sr
    movem.l [a7]+,d2-d6
    tst.w d0
    rts
.endproc

;; Writes a result to <DriverError>, and takes the serial port's bytes off the stack, as <FinishPolling> does.
;; In: d0 = the result, a word
.proc KeepResult
    move.w d0,[DriverError].w
    bra.w FinishPolling
.endproc

;; Moves the heads to a track, as <GoToTrack> does, but only returns when they are there.
;; In: d6 = the track, a word
.proc GoToTrackNow
    lea [GoToTrack,pc],a0

    ;; Calls a routine that waits, and only returns when it is done.
    ;; In: a0 = the routine
    Run:
    clr.b [DriverError].w

    ; The routine returns the first time that it waits. What comes later is called by the Time Manager.
    bsr Call
    WaitForEnd:
    tst.b [DriverError].w
    beq WaitForEnd
    rts
    Call:
    jsr [a0]
    st [DriverError].w
    rts
.endproc

;; Turns the drive's motor on, as <TurnMotorOn::AndWait> does, but only returns when it is up to speed.
;; In: a1 = <DiskVariables>
.proc TurnMotorOnNow
    lea [TurnMotorOn::AndWait,pc],a0
    bra GoToTrackNow::Run
.endproc
