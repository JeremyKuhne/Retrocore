; retrocore: style=strict
;; Macintosh Plus and SE ROMs: the disk's driver, writing sectors ($418F2E-$4190C9, $435E12-$435FAD and
;; $435870-$435A17)
;;
;; The part of PlusRom.SonySectors.asm that writes a sector. In the Macintosh SE FDHD's ROM it isn't after the reading,
;; but before what the SWIM needs.

;; What is written before a sector's data: a group for the IWM to find where bytes start, and the first two marks.
;; <WriteSectorData> sends the third one, $AD, from <NibbleTable>.
DataStart:
    .byte $FF, $3F, $CF, $F3, $FC, $FF, $D5, $AA

;; Writes the sector whose address <ReadAddress> has just found, through <WriteSectorVector>, or in the Macintosh SE
;; FDHD, for a disk in MFM, by `WriteMfmSector`.
.proc WriteSector
    .if FDHD_ROM
    bsr.w PointToDrive::Record
    tst.b [DriveRecord::MFM,a1,d1.w]
    bmi.w WriteMfmSector
    .endif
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
