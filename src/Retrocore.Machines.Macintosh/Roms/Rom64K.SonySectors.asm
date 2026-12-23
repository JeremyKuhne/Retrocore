; retrocore: style=strict
;; Macintosh 64K ROM: the disk's driver, sectors ($402070-$402551)
;;
;; What the driver (Rom64K.SonyDriver.asm) does with the bytes on a disk: it finds sectors, and reads and writes them. A
;; bit cell has 2 microseconds, so a byte comes or goes every 16, and the loops here are timed for that. This ROM can't
;; format a disk: a program has to bring a routine for it.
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

;; How many bytes a group has for the IWM to find where bytes start.
SYNC_BYTES = 6

;; The place in <NibbleTable> of $AD, the last of the marks before a sector's data.
DATA_MARK_3 = $0B

;; How many bytes after a sector's address the driver looks for its data.
DATA_MARK_BYTES = 48

;; The bit of the IWM's handshake that is clear if a byte came too late.
IN_TIME_BIT = 6

;; The bit of <DiskVariable::TRACK>'s high byte for the disk's upper side.
SIDE_1_BYTE_BIT = SIDE_1_BIT - 8

;; How often the driver looks for a byte from the disk before it takes the disk for a blank one, less 1, and how many it
;; wants.
BLANK_LOOKS = 48
BYTES_WANTED = 3

;; How many bytes the driver goes through to find a sector's address.
ADDRESS_BYTES = 1500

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
    move.l a7,[PolledBytesEnd].w
    add.l d0,[PolledBytesEnd].w
    ori #INTERRUPTS_HELD,sr
    rts
.endproc

;; Finds the next sector's address on the side of <DiskVariable::TRACK>, as <FindAddress> does.
;; In: a1 = <DiskVariables>
.proc ReadAddress
    moveq #8,d0
    bsr StartPolling
    moveq #DriveLine::HEAD_0,d0
    btst #SIDE_1_BYTE_BIT,[DiskVariable::TRACK,a1]
    beq SetSide
    moveq #DriveLine::HEAD_1,d0
    SetSide:
    bsr.w SetDriveLine
    lea [AddressMarks,pc],a2
    move.l [FindAddressVector].w,-[a7]
    rts
.endproc

;; Finds the next sector's address on the track.
;; In: a2 = <AddressMarks>, a5-a6 = as <PreparePolling> gives them, (a7) = the return address, which goes to
;;   <DiskResume>
;; Out: d0 = one of the errors, or, 0 or more, how many bytes could still have gone by, a word, negative = set for an
;;   error, d1 = the track, and <SIDE_1_BIT>, a word, d2 = the sector, a word, d3 = the format, a word,
;;   a3 = <DenibbleTable>, less <FIRST_NIBBLE>, a4 = the IWM's data register, d4-d5, a0 = changed, (a7) = the serial
;;   port's bytes
;; Keeps: d6-d7, a1-a2, a5-a6
.proc FindAddress
    moveq #BYTES_WANTED,d3
    moveq #BLANK_LOOKS,d2
    moveq #0,d5
    movea.l #IwmBase + Iwm::Q6_OFF,a4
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
    movea.l #IwmBase + Iwm::Q6_ON,a3

    ; Q6 is on, and Q7 on starts to write.
    tst.b [a3]
    moveq #SYNC_BYTES,d0
    moveq #0,d5
    move.b [a2]+,[IwmBase + Iwm::Q7_ON]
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
    tst.b [IwmBase + Iwm::Q7_OFF]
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
