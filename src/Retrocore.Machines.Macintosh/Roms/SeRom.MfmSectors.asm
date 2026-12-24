; retrocore: style=strict
;; Macintosh SE FDHD ROM: the disk's driver, the sectors and tracks of disks in MFM ($435D94-$4362EB)
;;
;; What PlusRom.SonySectors.asm does for disks of 400 and 800 KB, for those of 720 KB and 1.4 MB, by the SWIM as an ISM
;; (SeRom.SwimDrives.asm). The ISM makes bytes of the disk's bits, and works out the CRC. It has room for two bytes, and
;; <Ism::HANDSHAKE> says when there is one to take, or room for one to write.
;;
;; A side of a track has 9 or 18 sectors of 512 bytes, as on the disks of the IBM PC. Before a sector's address and its
;; data there are 12 bytes of zeros, from which the chip finds the timing, and three bytes of $A1 as marks: they lack a
;; clock pulse that they would have as data. Then comes a byte that says what follows, and after it a CRC of two bytes
;; that counts the marks too. There is no place for a block's tags.

;; How many looks for a byte the driver takes before it gives up: for the next byte of a sector, and for a mark of the
;; next address, less 1.
MFM_BYTE_LOOKS = 30
MFM_ADDRESS_LOOKS = 20000

;; The bytes in the gaps of a track.
GAP_BYTE = $4E

;; What sectors have for data when a track is formatted.
FILL_BYTE = $F6

;; The marks before a track's index mark, and what an index mark is.
INDEX_MARK_START = $C2
INDEX_MARK = $FC

;; The marks before a sector's address or data, and what the byte after them says.
MFM_MARK = $A1
MFM_ADDRESS = $FE
MFM_DATA = $FB

;; What an address says for sectors of 512 bytes.
MFM_BLOCK_SIZE = 2

;; How many bytes a formatted track has, all less 1: in the gap after the index, in the zeros before marks, of the
;; marks, in the gap after the index mark, in the one between an address and its data, and in the one between two
;; sectors, which <HIGH_DENSITY_GAP_BYTES> is for on disks of 1.4 MB.
START_GAP_BYTES = 78
ZERO_BYTES = 11
MARK_BYTES = 2
INDEX_GAP_BYTES = 49
ADDRESS_GAP_BYTES = 21
SECTOR_GAP_BYTES = 79
HIGH_DENSITY_GAP_BYTES = 100

;; About how many bytes <WriteMfmSide> writes at most while it waits for the index.
INDEX_BYTES = 13500

;; How long a write waits after the sector's address, in 65,536s of a millisecond: 0.17 milliseconds.
ADDRESS_GAP_TIME = $2C26

;; Marks the format as one of high density for <WriteMfmSide>, in the long with the number of sectors.
WIDE_GAPS_BIT = 31

;; Takes a byte of serial port A, if there is one, as <PreparePolling> says it.
.macro TakeSerialByte
    .local NoByte
    tst.b [a5]
    bmi NoByte
    move.b [a6],-[a7]
    NoByte:
.endmacro

;; Waits until the ISM has room for a byte to write.
;; In: a4 = <Ism::HANDSHAKE>
.macro WaitForRoom
    .local Wait
    Wait:
    tst.b [a4]
    bpl Wait
.endmacro

;; Waits for a byte from the disk, but not for ever.
;; In: a3 = <Ism::HANDSHAKE>
;; Parameters:
;;   count = a data register for the count
;;   late = where to go if none comes
.macro WaitForByte count, late
    .local Wait
    moveq #MFM_BYTE_LOOKS,count
    Wait:
    tst.b [a3]
    dbmi count,Wait
    bpl late
.endmacro

;; Has the ISM look for marks and read what follows them.
;; In: a4 = <Ism::READ_MARK>
.macro StartMfmRead
    tst.b [Ism::READ_ERROR - Ism::READ_MARK,a4]
    move.b #IsmMode::ACTION | IsmMode::WRITE,[Ism::CLEAR_MODE - Ism::READ_MARK,a4]
    move.b #IsmMode::CLEAR_FIFO,[Ism::SET_MODE - Ism::READ_MARK,a4]
    move.b #IsmMode::CLEAR_FIFO,[Ism::CLEAR_MODE - Ism::READ_MARK,a4]
    tst.b [Ism::READ_ERROR - Ism::READ_MARK,a4]
    move.b #IsmMode::ACTION,[Ism::SET_MODE - Ism::READ_MARK,a4]
.endmacro

;; Has the ISM get ready to write. It writes once <IsmMode::ACTION> is set.
;; In: a3 = the ISM
.macro PrepareMfmWrite
    tst.b [Ism::READ_ERROR,a3]
    move.b #IsmMode::ACTION | IsmMode::WRITE,[Ism::CLEAR_MODE,a3]
    move.b #IsmMode::WRITE,[Ism::SET_MODE,a3]
    move.b #IsmMode::CLEAR_FIFO,[Ism::SET_MODE,a3]
    move.b #IsmMode::CLEAR_FIFO,[Ism::CLEAR_MODE,a3]
.endmacro

;; What comes before a sector's address: three marks, and what the byte after them is.
MfmAddressMarks:
    .byte MFM_MARK, MFM_MARK, MFM_MARK, MFM_ADDRESS

;; Finds the next sector's address on the track, through <FindMfmAddressVector>.
.proc FindMfmAddress
    lea [MfmAddressMarks,pc],a2
    move.l [FindMfmAddressVector].w,-[a7]
    rts

    ;; Finds the next sector's address on the track.
    ;; In: a2 = <MfmAddressMarks>, a5-a6 = as <PreparePolling> gives them, (a7) = the return address, which goes to
    ;;   <DiskResume>
    ;; Out: d0 = 0, or one of the errors, a word, zero = set for 0, negative = set for an error, d1 = the track, and
    ;;   <SIDE_1_BIT>, a word, d2 = the sector, a word, d3 = the size of its data, and bit 5 set, a byte, as the format
    ;;   of a disk of 800 KB has it, <BufTgFNum> on = the address's bytes, the last as in D3, the CRC, the error and the
    ;;   handshake, a3 = <Ism::HANDSHAKE>, a4 = <Ism::READ_MARK>, d4-d5, a0 = changed, (a7) = the serial port's bytes
    ;; Keeps: d6-d7, a1-a2, a5-a6
    Find:
    move.l [a7]+,[DiskResume].w
    lea [BufTgFNum].w,a0
    clr.l [a0]+
    clr.l [a0]+
    clr.l [a0]+
    movea.l [IwmAddress].w,a4
    lea [Ism::HANDSHAKE,a4],a3
    lea [Ism::READ_MARK,a4],a4
    moveq #ERROR_NO_ADDRESS,d0
    move.w #MFM_ADDRESS_LOOKS,d2
    StartOver:
    StartMfmRead
    movea.l a2,a0
    moveq #3,d1
    WaitMark:
    TakeSerialByte
    tst.b [a3]
    dbmi d2,WaitMark
    bpl.w ReadMfmSector::EndRead
    move.b [a4],d5
    cmp.b [a0]+,d5
    dbne d1,WaitMark
    bne StartOver

    ; The track, and then the side.
    WaitForByte d0, Late
    moveq #0,d1
    move.b [a4],d1
    lea [BufTgFNum].w,a0
    move.b d1,[a0]+
    WaitForByte d0, Late
    move.b [a4],[a0]+
    beq LowerSide
    bset #SIDE_1_BIT,d1
    LowerSide:
    moveq #MFM_BYTE_LOOKS,d0
    moveq #0,d2
    WaitSector:
    tst.b [a3]
    dbmi d0,WaitSector
    bpl Late
    move.b [a4],d2
    move.b d2,[a0]+
    TakeSerialByte
    moveq #MFM_BYTE_LOOKS,d0
    moveq #MFM_FORMAT - MFM_BLOCK_SIZE,d3
    WaitSize:
    tst.b [a3]
    dbmi d0,WaitSize
    bpl Late
    or.b [a4],d3
    move.b d3,[a0]+
    moveq #ERROR_ADDRESS_SUM,d0
    bra.w ReadMfmSector::ReadCrc
    Late:
    bra.w ReadMfmSector::NoByte
.endproc

;; What comes before a sector's data: three marks, and what the byte after them is.
MfmDataMarks:
    .byte MFM_MARK, MFM_MARK, MFM_MARK, MFM_DATA

;; Reads the sector whose address <FindMfmAddress> has just found, through <ReadMfmSectorVector>.
.proc ReadMfmSector
    lea [MfmDataMarks,pc],a1
    move.l [ReadMfmSectorVector].w,-[a7]
    rts

    ;; Reads a sector's data, or compares it, right after its address has been found.
    ;; In: a0 = where the data goes, a1 = <MfmDataMarks>, a3-a6 = as <FindMfmAddress::Find> gives them,
    ;;   ComparingRead = other than 0 to compare the data with that at A0, (a7) = the return address, which goes to
    ;;   <DiskResume>
    ;; Out: d0 = 0, or one of the errors, a word, zero = set for 0, negative = set for an error, <BufTgDate> on = the
    ;;   CRC, the error and the handshake, d1-d2, d4-d5, a0-a1 = changed, (a7) = the serial port's bytes
    ;; Keeps: d3, d6-d7, a2-a6
    Read:
    move.l [a7]+,[DiskResume].w
    move.w #DISK_BLOCK_BYTES - 1,d4
    StartMfmRead
    moveq #ERROR_NO_DATA,d0
    moveq #3,d1
    moveq #-1,d2
    WaitMark:
    TakeSerialByte
    tst.b [a3]
    dbmi d2,WaitMark
    bpl TooLate
    moveq #MFM_BYTE_LOOKS,d2
    move.b [a4],d5
    cmp.b [a1]+,d5
    dbne d1,WaitMark
    bne EndRead
    tst.b [ComparingRead].w
    bne NextCompare
    NextByte:
    tst.b [a3]
    bmi TakeByte
    moveq #MFM_BYTE_LOOKS,d1
    TakeSerialByte
    WaitByte:
    tst.b [a3]
    dbmi d1,WaitByte
    bpl TooLate
    TakeByte:
    move.b [a4],[a0]+
    dbf d4,NextByte
    bra DataRead
    TooLate:
    bra NoByte
    NextCompare:
    tst.b [a3]
    bmi CompareByte
    moveq #MFM_BYTE_LOOKS,d1
    TakeSerialByte
    WaitCompare:
    tst.b [a3]
    dbmi d1,WaitCompare
    bpl TooLate
    CompareByte:
    move.b [a4],d2
    cmp.b [a0]+,d2
    dbne d4,NextCompare
    bne Different
    DataRead:
    moveq #ERROR_DATA_SUM,d0
    lea [BufTgDate].w,a0

    ; Reads the CRC's two bytes. The handshake that comes with the second one says if it was right. <FindMfmAddress>
    ; goes on here too, with D0 as the error if not.
    ReadCrc:
    WaitForByte d4, NoByte
    move.b [a4],[a0]+
    moveq #MFM_BYTE_LOOKS,d4
    WaitLast:
    move.b [a3],d5
    dbmi d4,WaitLast
    bpl NoByte
    move.b [a4],[a0]+
    move.b [Ism::READ_ERROR - Ism::READ_MARK,a4],[a0]+
    move.b d5,[a0]
    andi.b #IsmHandshake::ERROR | IsmHandshake::CRC_WRONG,d5
    bne EndRead
    moveq #0,d0
    EndRead:
    move.b #IsmMode::ACTION | IsmMode::WRITE,[Ism::CLEAR_MODE - Ism::READ_MARK,a4]
    move.l [DiskResume].w,-[a7]
    tst.w d0
    rts
    NoByte:
    moveq #ERROR_BLANK_DISK,d0
    bra EndRead
    Different:
    moveq #ERROR_COMPARE,d0
    bra EndRead
.endproc

;; Writes the sector whose address <FindMfmAddress> has just found, through <WriteMfmSectorVector>.
.proc WriteMfmSector
    lea [MfmDataMarks,pc],a2
    move.l [WriteMfmSectorVector].w,-[a7]
    rts

    ;; Writes a sector's data, right after its address has been found.
    ;; In: a0 = the data, a2 = <MfmDataMarks>, a5-a6 = as <PreparePolling> gives them, (a7) = the return address, which
    ;;   goes to <DiskResume>
    ;; Out: d0 = 0, or <ERROR_LATE_WRITE>, a word, zero = set for 0, negative = set for that, d1-d2, a0, a2-a4 =
    ;;   changed, (a7) = the serial port's bytes
    ;; Keeps: d3-d7, a1, a5-a6
    Write:
    move.l [a7]+,[DiskResume].w
    movea.l [IwmAddress].w,a4
    lea [a4],a3
    lea [Ism::HANDSHAKE,a4],a4

    ; For a write CA0 is on too.
    move.b #IsmPhase::DIRECTIONS | IsmPhase::CA2 | IsmPhase::CA0,[Ism::WRITE_PHASE,a3]
    PrepareMfmWrite
    tst.b [Ism::READ_ERROR,a3]

    ; Waits for a part of the gap after the address, and takes the serial port's bytes meanwhile. <TimeSCCDB> is how
    ; often this goes round in a millisecond.
    move.w #ADDRESS_GAP_TIME,d0
    mulu [TimeSCCDB].w,d0
    swap d0
    WaitGap:
    btst #7,[a5]
    dbeq d0,WaitGap
    bne GapOver
    move.b [a6],-[a7]
    subq.w #2,d0
    bpl WaitGap

    ; Two zeros before the ISM starts, for it to have something to write, and ten after.
    GapOver:
    moveq #ZERO_BYTES - 2,d0
    moveq #0,d1
    move.b d1,[a3]
    move.b d1,[a3]
    move.b #IsmMode::ACTION,[Ism::SET_MODE,a3]
    NextZero:
    TakeSerialByte
    WaitForRoom
    move.b d1,[a3]
    dbf d0,NextZero
    moveq #MARK_BYTES,d0
    NextMark:
    TakeSerialByte
    WaitForRoom
    move.b [a2]+,[Ism::WRITE_MARK,a3]
    dbf d0,NextMark
    WaitForRoom
    move.b [a2],[a3]
    move.w #DISK_BLOCK_BYTES - 1,d0
    NextByte:
    TakeSerialByte
    WaitForRoom
    move.b [a0]+,[a3]
    dbf d0,NextByte
    WaitForRoom
    move.b d0,[Ism::WRITE_CRC,a3]
    moveq #3,d0
    NextGapByte:
    TakeSerialByte
    WaitLast:
    move.b [a4],d2
    bpl WaitLast
    move.b #GAP_BYTE,[a3]
    dbf d0,NextGapByte
    moveq #0,d0
    btst #IsmHandshake::ERROR_BIT,d2
    beq InTime
    moveq #ERROR_LATE_WRITE,d0
    InTime:
    move.b #IsmMode::ACTION | IsmMode::WRITE,[Ism::CLEAR_MODE,a3]
    move.l [DiskResume].w,-[a7]
    tst.w d0
    rts
.endproc

;; Formats a track of a disk in MFM on both sides.
;; In: DiskVariable::TRACK = the track, without <SIDE_1_BIT>
;; Out: d0 = 0, or <ERROR_FORMAT_GAPS> when the index didn't come or <ERROR_LATE_WRITE>, a word, zero = set for 0,
;;   DiskVariable::TRACK = the track, with <SIDE_1_BIT> once the lower side is done
.proc FormatMfmTrack
    bsr.w PointToDrive::Record
    move.w [DiskVariable::TRACK,a1],d4
    moveq #0,d5
    bclr #SIDE_1_BIT,d4
    beq SideKnown

    ; Lets 0.75 milliseconds go by before the upper side, for the lower one's erase head. <TimeDBRA> is how often the
    ; processor does a DBF in a millisecond.
    moveq #1,d5
    moveq #0,d2
    move.w [TimeDBRA].w,d2
    move.l d2,d0
    add.l d2,d0
    add.l d2,d0
    lsr.l #2,d0
    Wait:
    dbf d0,Wait
    SideKnown:
    moveq #MFM_SECTORS - 1,d2
    move.b [DriveRecord::HIGH_DENSITY,a1,d1.w],d0
    bpl CountKnown
    moveq #HIGH_DENSITY_SECTORS - 1,d2
    bset #WIDE_GAPS_BIT,d2
    CountKnown:
    bsr WriteMfmSide
    bsr.w Far::KeepResult
    andi #LET_INTERRUPTS,sr
    move.w [DriverError].w,d0
    bne Return
    bsr.w PointToDrive::Record
    bset #SIDE_1_BYTE_BIT,[DiskVariable::TRACK,a1]
    beq FormatMfmTrack
    moveq #0,d0
    Return:
    rts
.endproc

;; Writes a side of a track from the index on: the index mark, and each sector with its address and <FILL_BYTE>s.
;; In: d2 = how many sectors, less 1, a word, and <WIDE_GAPS_BIT> for a disk of high density, a long, d4 = the track, a
;;   word, d5 = the side, a word, (a7) = the return address, which goes to <DiskResume>
;; Out: d0 = 0, <ERROR_FORMAT_GAPS> or <ERROR_LATE_WRITE>, a word, zero = set for 0, d1-d3, d6, a0-a6 = changed, (a7) =
;;   the serial port's bytes
;; Keeps: d4-d5, d7
.proc WriteMfmSide
    move.l [a7]+,[DiskResume].w
    moveq #DriveLine::HEAD_0,d0
    tst.w d5
    beq SetSide
    moveq #DriveLine::HEAD_1,d0
    SetSide:
    bsr.w SetDriveLine
    moveq #4,d0
    bsr.w Far::StartPolling
    movea.l [IwmAddress].w,a4
    lea [a4],a3
    lea [Ism::HANDSHAKE,a4],a4
    PrepareMfmWrite

    ; Writes gap bytes until the drive's answer is off and then on: the index starts. It is there on the line for the
    ; data.
    moveq #GAP_BYTE,d1
    move.b d1,[a3]
    move.b d1,[a3]
    move.b #IsmMode::ACTION,[Ism::SET_MODE,a3]
    move.w #INDEX_BYTES,d3
    NextBeforeEnd:
    TakeSerialByte
    WaitEnd:
    move.b [a4],d0
    bpl WaitEnd
    move.b d1,[a3]
    btst #IsmHandshake::SENSE_BIT,d0
    beq NextBeforeStart
    dbf d3,NextBeforeEnd
    bra.w NoIndex
    NextBeforeStart:
    TakeSerialByte
    WaitStart:
    move.b [a4],d0
    bpl WaitStart
    move.b d1,[a3]
    btst #IsmHandshake::SENSE_BIT,d0
    bne TrackStarts
    dbf d3,NextBeforeStart
    bra.w NoIndex

    ; The gap, the zeros and the index mark, and the gap after it.
    TrackStarts:
    move.b #IsmPhase::DIRECTIONS | IsmPhase::CA2 | IsmPhase::CA0,[Ism::WRITE_PHASE,a3]
    moveq #START_GAP_BYTES,d0
    NextStart:
    TakeSerialByte
    WaitForRoom
    move.b d1,[a3]
    dbf d0,NextStart
    moveq #ZERO_BYTES,d0
    moveq #0,d1
    NextIndexZero:
    TakeSerialByte
    WaitForRoom
    move.b d1,[a3]
    dbf d0,NextIndexZero
    moveq #MARK_BYTES,d0
    NextIndexMark:
    TakeSerialByte
    WaitForRoom
    move.b #INDEX_MARK_START,[Ism::WRITE_MARK,a3]
    dbf d0,NextIndexMark
    WaitForRoom
    move.b #INDEX_MARK,[a3]
    moveq #INDEX_GAP_BYTES,d0
    NextIndexGap:
    TakeSerialByte
    WaitForRoom
    move.b #GAP_BYTE,[a3]
    dbf d0,NextIndexGap

    ; D6 is the sector, from 1 on.
    moveq #1,d6
    bra StartSector
    NextSector:
    moveq #SECTOR_GAP_BYTES,d0
    tst.l d2
    bpl NextGap
    moveq #HIGH_DENSITY_GAP_BYTES,d0
    NextGap:
    TakeSerialByte
    WaitForRoom
    move.b #GAP_BYTE,[a3]
    dbf d0,NextGap

    ; The address.
    StartSector:
    moveq #ZERO_BYTES,d0
    moveq #0,d1
    NextAddressZero:
    TakeSerialByte
    WaitForRoom
    move.b d1,[a3]
    dbf d0,NextAddressZero
    moveq #MARK_BYTES,d0
    NextAddressMark:
    TakeSerialByte
    WaitForRoom
    move.b #MFM_MARK,[Ism::WRITE_MARK,a3]
    dbf d0,NextAddressMark
    WaitForRoom
    move.b #MFM_ADDRESS,[a3]
    TakeSerialByte
    WaitForRoom
    move.b d4,[a3]
    TakeSerialByte
    WaitForRoom
    move.b d5,[a3]
    TakeSerialByte
    WaitForRoom
    move.b d6,[a3]
    TakeSerialByte
    WaitForRoom
    move.b #MFM_BLOCK_SIZE,[a3]
    TakeSerialByte
    WaitForRoom
    move.b d0,[Ism::WRITE_CRC,a3]
    moveq #ADDRESS_GAP_BYTES,d0
    NextAddressGap:
    TakeSerialByte
    WaitForRoom
    move.b #GAP_BYTE,[a3]
    dbf d0,NextAddressGap

    ; The data.
    moveq #ZERO_BYTES,d0
    moveq #0,d1
    NextDataZero:
    TakeSerialByte
    WaitForRoom
    move.b d1,[a3]
    dbf d0,NextDataZero
    moveq #MARK_BYTES,d0
    NextDataMark:
    TakeSerialByte
    WaitForRoom
    move.b #MFM_MARK,[Ism::WRITE_MARK,a3]
    dbf d0,NextDataMark
    WaitForRoom
    move.b #MFM_DATA,[a3]
    move.w #DISK_BLOCK_BYTES - 1,d0
    NextFill:
    TakeSerialByte
    WaitForRoom
    move.b #FILL_BYTE,[a3]
    dbf d0,NextFill
    WaitForRoom
    move.b d0,[Ism::WRITE_CRC,a3]
    addq.w #1,d6
    dbf d2,NextSector

    ; Five or six gap bytes end the lower side. The upper one goes on up to the index, but for about 1000 at most.
    moveq #4,d0
    moveq #GAP_BYTE,d1
    move.w #1000,d3
    tst.w d5
    bne NextEndByte
    moveq #4,d3
    bra NextEndByte
    LookForIndex:
    move.b #IsmPhase::DIRECTIONS | IsmPhase::CA2,[Ism::WRITE_PHASE,a3]
    NextEndByte:
    TakeSerialByte
    WaitLast:
    move.b [a4],d2
    bpl WaitLast
    move.b d1,[a3]
    subq.w #1,d0
    bgt CountEnd
    beq LookForIndex
    btst #IsmHandshake::SENSE_BIT,d2
    bne SideWritten
    CountEnd:
    dbf d3,NextEndByte
    tst.w d5
    beq SideWritten
    NoIndex:
    moveq #ERROR_FORMAT_GAPS,d0
    bra WriteDone
    SideWritten:
    moveq #0,d0
    btst #IsmHandshake::ERROR_BIT,d2
    beq WriteDone
    moveq #ERROR_LATE_WRITE,d0
    WriteDone:
    move.b #IsmMode::ACTION | IsmMode::WRITE,[Ism::CLEAR_MODE,a3]
    move.l [DiskResume].w,-[a7]
    tst.w d0
    rts
.endproc

;; Reads all sectors of a track of a disk in MFM, on both sides.
;; In: a1 = <DiskVariables>, d1 = the drive's record in them, a word, d6 = the track, a word, DiskVariable::BUFFER =
;;   where the sectors go
;; Out: d0 = 0, or <ERROR_VERIFY>, a word, zero = set for 0, DiskVariable::TRACK = the track, with <SIDE_1_BIT> once the
;;   lower side is done, d1, a0, a2-a6 = changed
;; Keeps: d2-d7, a1
.proc VerifyMfmTrack
    movem.l d2-d7,-[a7]
    ori #INTERRUPTS_HELD,sr
    move.w d6,[DiskVariable::TRACK,a1]

    ; D6 has a bit for each sector that is missing yet, from bit 1 on, and D7 is how many addresses may go by, less 1.
    NextSide:
    moveq #MFM_SECTORS * 4,d7
    move.l #(1 << MFM_SECTORS) - 1 << 1,d6
    tst.b [DriveRecord::HIGH_DENSITY,a1,d1.w]
    bpl NextSector
    moveq #HIGH_DENSITY_SECTORS * 4,d7
    move.l #(1 << HIGH_DENSITY_SECTORS) - 1 << 1,d6
    NextSector:
    bsr.w Far::ReadAddress
    bne SectorDone
    btst d2,d6
    beq SectorDone
    cmp.w [DiskVariable::TRACK,a1],d1
    bne SectorDone
    move.w d2,d3
    movea.l [DiskVariable::BUFFER,a1],a0
    clr.b [ComparingRead].w
    bsr.w ReadMfmSector
    bne SectorDone
    bclr d3,d6
    SectorDone:
    bsr.w Far::KeepResult
    tst.l d6
    dbeq d7,NextSector
    beq SideRead
    moveq #ERROR_VERIFY,d0
    bra Done
    SideRead:
    bset #SIDE_1_BYTE_BIT,[DiskVariable::TRACK,a1]
    beq NextSide
    Done:
    andi #LET_INTERRUPTS,sr
    movem.l [a7]+,d2-d7
    tst.w d0
    rts
.endproc
