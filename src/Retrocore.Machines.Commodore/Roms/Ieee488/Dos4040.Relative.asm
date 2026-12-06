; retrocore: style=strict
; COMMODORE 4040 DOS: RELATIVE

.scope Relative continued

;; TODO
;; Also: NXTREC (D4040)
.proc NextRecord
    lda #RELATIVE_READING + RELATIVE_OVERFLOW
    jsr Files::ClearFlag
    lda #RELATIVE_LAST_RECORD
    jsr Files::TestFlag
    bne AtEnd
    ldx Channel
    inc ChannelRecord,x
    bne CheckNext
    inc ChannelRecordHigh,x

    ;; TODO
    ;; Also: NXTR15 (D4040)
    CheckNext:
    ldx Channel
    lda ChannelNextRecord,x
    beq SetLastRecord
    jsr Files::GetPointer
    ldx Channel
    cmp ChannelNextRecord,x
    bcc ReadFirstByte
    jsr NextBuffer

    ;; TODO
    ;; Also: NXTR20 (D4040)
    ReadFirstByte:
    ldx Channel
    lda ChannelNextRecord,x
    jsr Files::SetPointer
    lda (BufferPositions,x)
    sta DataByte
    lda #RELATIVE_READING + RELATIVE_OVERFLOW
    jsr Files::ClearFlag
    jsr AddRecordSize

    ;; TODO
    ;; Also: NXOUT (D4040)
    CheckEnd:
    pha
    bcc NotLast
    lda #0
    jsr Files::PeekByte
    bne NotLast
    pla
    cmp #2
    beq EndsAtBlock

    ;; TODO
    ;; Also: NXTR45 (D4040)
    SetLastRecord:
    lda #RELATIVE_LAST_RECORD
    jsr Files::SetFlag

    ;; TODO
    ;; Also: NXTR40 (D4040)
    AtEnd:
    jsr Files::BufferIndexes
    lda BufferPositions,x
    sta ChannelLastByte,y
    lda #CARRIAGE_RETURN
    sta DataByte
    rts

    ;; TODO
    ;; Also: NXTR50 (D4040)
    EndsAtBlock:
    jsr SetNext
    ldx Channel
    lda #0
    sta ChannelNextRecord,x
    rts

    ;; TODO
    ;; Also: NXTR30 (D4040)
    NotLast:
    pla

    ;; TODO
    ;; Also: NXTR35 (D4040)
    SetNext:
    ldx Channel
    sta ChannelNextRecord,x
    jmp FindRecordEnd
.endproc

;; TODO
;; Also: NRBUF (D4040)
.proc NextBuffer
    jsr Files::SetDriveFromBuffer
    jsr Files::ReadLink
    jsr Files::GetActiveBufferState
    bvc Clean
    jsr Files::WriteBuffer
    jsr Files::SwapBuffers
    lda #2
    jsr Files::SetPointer
    jsr Files::TestWriteJob
    bne Done
    jsr Files::ReadBlock
    jmp Jobs::Wait

    ;; TODO
    ;; Also: NRBU50 (D4040)
    Clean:
    jsr Files::SwapBuffers
    jsr Files::TestWriteJob
    bne ReadAhead
    jsr Files::ReadBlock
    jsr Jobs::Wait

    ;; TODO
    ;; Also: NRBU70 (D4040)
    ReadAhead:
    jsr Files::ReadLink
    lda Track
    beq Done
    jsr Files::SwapBuffers
    jsr Files::ReadBlock
    jsr Files::SwapBuffers

    ;; TODO
    ;; Also: NRBU20 (D4040)
    Done:
    rts
.endproc

;; TODO
;; Also: RELPUT (D4040)
.proc PutByte
    jsr MarkDirty
    jsr Files::GetActiveBuffer
    asl a
    tax
    lda DataByte
    sta (BufferPositions,x)
    ldy BufferPositions,x
    iny
    bne CompareEnd
    ldy Channel
    lda ChannelNextRecord,y
    beq Overflow

    ;; TODO
    ;; Also: RELP06 (D4040)
    TbdRelp06:
    ldy #2

    ;; TODO
    ;; Also: RELP05 (D4040)
    CompareEnd:
    tya
    ldy Channel
    cmp ChannelNextRecord,y
    bne Advance

    ;; TODO
    ;; Also: RELP07 (D4040)
    Overflow:
    lda #RELATIVE_OVERFLOW
    jmp Files::SetFlag

    ;; TODO
    ;; Also: RELP10 (D4040)
    Advance:
    inc BufferPositions,x
    bne Done
    jsr NextBuffer

    ;; TODO
    ;; Also: RELP20 (D4040)
    Done:
    rts
.endproc

;; TODO
;; Also: WRTREL (D4040)
.proc WriteByte
    lda #RELATIVE_LAST_RECORD + RELATIVE_OVERFLOW
    jsr Files::TestFlag
    bne FlagSet

    ;; TODO
    ;; Also: WR10 (D4040)
    Put:
    lda DataByte
    jsr PutByte

    ;; TODO
    ;; Also: WR20 (D4040)
    TbdWr20:
    lda MoreBytes
    beq EndRecord
    rts

    ;; TODO
    ;; Also: WR30 (D4040)
    CheckOverflow:
    lda #RELATIVE_OVERFLOW
    jsr Files::TestFlag
    beq EndRecord
    lda #ERROR_RECORD_OVERFLOW
    sta ErrorFlash

    ;; TODO
    ;; Also: WR40 (D4040)
    EndRecord:
    jsr FillRecord
    jsr ReadByte::LoadNextRecord
    lda ErrorFlash
    beq TbdWr51
    jmp Commands::Fail

    ;; TODO
    ;; Also: WR50 (D4040)
    FlagSet:
    and #RELATIVE_LAST_RECORD
    bne Extend
    lda MoreBytes
    beq CheckOverflow

    ;; TODO
    ;; Also: WR51 (D4040)
    TbdWr51:
    rts

    ;; TODO
    ;; Also: WR60 (D4040)
    Extend:
    lda DataByte
    pha
    jsr AddBlocks
    pla
    sta DataByte
    lda #RELATIVE_LAST_RECORD
    jsr Files::ClearFlag
    jmp Put
.endproc

;; TODO
;; Also: CLREC (D4040)
.proc FillRecord
    lda #RELATIVE_OVERFLOW
    jsr Files::TestFlag
    bne Done
    lda #0
    sta DataByte
    jsr PutByte
    jmp FillRecord

    ;; TODO
    ;; Also: CLR10 (D4040)
    Done:
    rts
.endproc

;; TODO
;; Also: SDIRTY (D4040)
.proc MarkDirty
    jsr Files::GetActiveBufferState
    ora #$40
    ldx ActiveBufferSlot
    sta ChannelBuffer,x
    rts
.endproc

.endscope

.scope Files continued

;; TODO
;; Also: CDIRTY (D4040)
.proc MarkClean
    jsr GetActiveBufferState
    and #$BF
    ldx ActiveBufferSlot
    sta ChannelBuffer,x
    rts
.endproc

.endscope

.scope Relative continued

;; TODO
;; Also: RDREL (D4040)
.proc ReadByte
    lda #RELATIVE_LAST_RECORD
    jsr Files::TestFlag
    bne NoRecord

    ;; TODO
    ;; Also: RD10 (D4040)
    TbdRd10:
    lda #RELATIVE_READING
    jsr Files::SetFlag
    jsr Files::BufferIndexes
    lda BufferPositions,x
    cmp ChannelLastByte,y
    beq LoadNextRecord
    inc BufferPositions,x
    bne Load
    jsr NextBuffer

    ;; TODO
    ;; Also: RD15 (D4040)
    ReadAtPointer:
    jsr Files::BufferIndexes

    ;; TODO
    ;; Also: RD20 (D4040)
    Load:
    lda (BufferPositions,x)

    ;; TODO
    ;; Also: RD25 (D4040)
    Store:
    sta ChannelByte,y
    lda #CHANNEL_RANDOM
    sta ChannelStatus,y
    lda BufferPositions,x
    cmp ChannelLastByte,y
    beq LastByte
    rts

    ;; TODO
    ;; Also: RD30 (D4040)
    LastByte:
    lda #CHANNEL_RANDOM_LAST
    sta ChannelStatus,y
    rts

    ;; TODO
    ;; Also: RD40 (D4040)
    LoadNextRecord:
    jsr NextRecord
    jsr Files::BufferIndexes
    lda DataByte
    jmp Store

    ;; TODO
    ;; Also: RD05 (D4040)
    NoRecord:
    ldx Channel
    lda #CARRIAGE_RETURN
    sta ChannelByte,x
    lda #CHANNEL_RANDOM_LAST
    sta ChannelStatus,x
    lda #ERROR_RECORD_NOT_PRESENT
    jsr Commands::Fail
.endproc

;; TODO
;; Also: SETLST (D4040)
.proc FindRecordEnd
    ldx Channel
    lda ChannelNextRecord,x
    sta Work1
    dec Work1
    cmp #2
    bne GetSize
    lda #$FF
    sta Work1

    ;; TODO
    ;; Also: SETL01 (D4040)
    GetSize:
    lda ChannelRecordSize,x
    sta Work2
    jsr Files::GetPointer
    ldx Channel
    cmp Work1
    bcc SearchThis
    beq SearchThis
    jsr Files::SwapBuffers
    jsr FindLastNonzero
    bcc NotInNext
    ldx Channel
    sta ChannelLastByte,x
    jmp Files::SwapBuffers

    ;; TODO
    ;; Also: SETL05 (D4040)
    NotInNext:
    jsr Files::SwapBuffers
    lda #$FF
    sta Work1

    ;; TODO
    ;; Also: SETL10 (D4040)
    SearchThis:
    jsr FindLastNonzero
    bcs Store
    jsr Files::GetPointer

    ;; TODO
    ;; Also: SETL40 (D4040)
    Store:
    ldx Channel
    sta ChannelLastByte,x
    rts
.endproc

;; TODO
;; Also: FNDLST (D4040)
.proc FindLastNonzero
    jsr PointAtBuffer
    ldy Work1

    ;; TODO
    ;; Also: FNDL10 (D4040)
    Loop:
    lda (BufferPointer),y
    bne Found
    dey
    cpy #2
    bcc NotFound
    dec Work2
    bne Loop

    ;; TODO
    ;; Also: FNDL30 (D4040)
    NotFound:
    dec Work2
    clc
    rts

    ;; TODO
    ;; Also: FNDL20 (D4040)
    Found:
    tya
    sec
    rts
.endproc

;; TODO
;; Also: SSEND (D4040)
.proc SeekEnd
    jsr GetSideSectorNumber
    sta SideSectorNumber
    lda #4
    sta BufferPointer
    ldy #SIDE_SECTOR_POINTERS - 6
    bne TestLink

    ;; TODO
    ;; Also: SE10 (D4040)
    PreviousLink:
    dey
    dey
    bmi SideSectorError

    ;; TODO
    ;; Also: SE20 (D4040)
    TestLink:
    lda (BufferPointer),y
    beq PreviousLink
    tya
    lsr a
    cmp SideSectorNumber
    beq LastSideSector
    sta SideSectorNumber
    ldx Channel
    lda ChannelSideSector,x
    jsr ReadLinkedSideSector

    ;; TODO
    ;; Also: SE30 (D4040)
    LastSideSector:
    ldy #0
    sty BufferPointer
    lda (BufferPointer),y
    bne SideSectorError
    iny
    lda (BufferPointer),y
    tay
    dey
    sty SideSectorIndex
    tya
    jmp SetSideSectorPointer
.endproc

;; TODO
;; Also: BREAK (D4040)
.proc SideSectorError
    lda #$67
    jsr Errors::Abort
.endproc

;; TODO
;; Also: RECORD (D4040)
.proc PositionCommand
    jsr Commands::Prepare
    lda CommandBuffer + 1
    sta SecondaryAddress
    jsr Files::FindReadChannel
    bcc HaveChannel
    lda #ERROR_NO_CHANNEL
    jsr Commands::Fail

    ;; TODO
    ;; Also: R20 (D4040)
    HaveChannel:
    lda #RELATIVE_LAST_RECORD + RELATIVE_READING + RELATIVE_OVERFLOW
    jsr Files::ClearFlag
    jsr Files::ChannelType
    beq IsRelative
    lda #ERROR_FILE_TYPE_MISMATCH
    jsr Commands::Fail

    ;; TODO
    ;; Also: R30 (D4040)
    IsRelative:
    lda ChannelFileType,x
    and #1
    sta DriveNumber
    lda CommandBuffer + 2
    sta ChannelRecord,x
    lda CommandBuffer + 3
    sta ChannelRecordHigh,x
    ldx Channel
    lda #CHANNEL_RANDOM
    sta ChannelStatus,x
    lda CommandBuffer + 4
    beq SetOffset
    sec
    sbc #1
    beq SetOffset
    cmp ChannelRecordSize,x
    bcc SetOffset
    lda #ERROR_RECORD_OVERFLOW
    sta ErrorFlash
    lda #0

    ;; TODO
    ;; Also: R35 (D4040)
    ;; Also: R40 (D4040)
    SetOffset:
    sta RecordOffset
    jsr FindRecord
    jsr PositionSideSector
    bvc Found
    lda #RELATIVE_LAST_RECORD
    jsr Files::SetFlag
    jmp ReadByte::NoRecord

    ;; TODO
    ;; Also: R50 (D4040)
    Found:
    jsr SeekRecord
    lda #RELATIVE_LAST_RECORD
    jsr Files::TestFlag
    beq Done
    jmp ReadByte::NoRecord

    ;; TODO
    ;; Also: R60 (D4040)
    Done:
    jmp Commands::Finish
.endproc

;; TODO
;; Also: POSITN (D4040)
.proc SeekRecord
    jsr LoadBlocks
    lda BlockOffset
    jsr Files::SetPointer
    ldx Channel
    lda ChannelRecordSize,x
    sec
    sbc RecordOffset
    bcs SetNext
    jmp SideSectorError

    ;; TODO
    ;; Also: P2 (D4040)
    SetNext:
    clc
    adc BlockOffset
    bcc CheckEnd
    adc #1
    sec

    ;; TODO
    ;; Also: P30 (D4040)
    CheckEnd:
    jsr NextRecord::CheckEnd
    jmp ReadByte::ReadAtPointer
.endproc

;; TODO
;; Also: POSBUF (D4040)
.proc LoadBlocks
    lda BufferPointer
    sta Work3
    lda BufferPointer + 1
    sta Work4
    jsr IsInBuffer
    .if REVISION = 1
    beq TbdP20
    .else
    beq IsInBuffer::Done
    .endif
    jsr Files::Flush
    jsr GetLink
    lda Track
    beq ReadWanted
    jsr Files::SwapBuffers
    jsr IsInBuffer
    bne ReadWanted
    jsr GetLink
    lda Track
    .if REVISION = 1
    beq TbdP20
    jsr Files::SwapBuffers
    jsr Files::ReadBlock
    jsr Files::SwapBuffers

    ;; TODO
    ;; Also: P20 (D4040)
    TbdP20:
    rts
    .else
    beq IsInBuffer::Done
    jsr Files::SwapBuffers
    jsr Files::ReadBlock
    jmp Files::SwapBuffers
    .endif

    ;; TODO
    ;; Also: P80 (D4040)
    ReadWanted:
    ldy #0
    lda (Work3),y
    sta Track
    iny
    lda (Work3),y
    sta Sector
    .if REVISION = 2
    jsr Files::SwapBuffers
    .endif
    jmp Files::StartDoubleRead
.endproc

;; TODO
;; Also: BHERE (D4040)
.proc IsInBuffer
    jsr Files::GetBufferBlock
    ldy #0
    lda (Work3),y
    cmp Track
    beq TestSector
    rts

    ;; TODO
    ;; Also: BH10 (D4040)
    TestSector:
    iny
    lda (Work3),y
    cmp Sector

    ;; TODO
    Done:
    rts
.endproc

;; TODO
;; Also: NULBUF (D4040)
.proc FillEmptyRecords
    jsr PointAtBuffer
    ldy #2
    lda #0

    ;; TODO
    ;; Also: NB10 (D4040)
    ClearByte:
    sta (BufferPointer),y
    iny
    bne ClearByte
    jsr AddRecordSize

    ;; TODO
    ;; Also: NB20 (D4040)
    MarkRecord:
    sta ChannelNextRecord,x
    tay
    lda #$FF
    sta (BufferPointer),y
    jsr AddRecordSize
    bcc MarkRecord
    bne Done
    lda #0
    sta ChannelNextRecord,x

    ;; TODO
    ;; Also: NB30 (D4040)
    Done:
    rts
.endproc

;; TODO
;; Also: ADDNR (D4040)
.proc AddRecordSize
    ldx Channel
    lda ChannelNextRecord,x
    sec
    beq NextBlock
    clc
    adc ChannelRecordSize,x
    bcc Done
    bne NextBlock
    lda #2
    bit BitZero
    rts

    ;; TODO
    ;; Also: AN05 (D4040)
    NextBlock:
    adc #1
    sec

    ;; TODO
    ;; Also: AN10 (D4040)
    Done:
    rts
.endproc

;; TODO
;; Also: ADDREL (D4040)
.proc AddBlocks
    jsr Files::SetDriveFromBuffer
    jsr SeekEnd
    jsr LoadBlocks
    lda SideSectorIndex
    sta Work1
    lda SideSectorNumber
    sta Work0
    lda #0
    sta Work2
    lda #0
    sta RecordOffset
    jsr FindRecord
    jsr Bam::CopyFreeBlocks
    ldy Channel
    ldx ChannelRecordSize,y
    dex
    txa
    clc
    adc BlockOffset
    bcc SetPointer
    inc SideSectorIndex
    inc SideSectorIndex
    bne SetPointer
    inc SideSectorNumber
    lda #SIDE_SECTOR_POINTERS
    sta SideSectorIndex

    ;; TODO
    ;; Also: AR10 (D4040)
    SetPointer:
    lda Work1
    clc
    adc #2
    jsr SetSideSectorPointer
    lda SideSectorNumber
    cmp #SIDE_SECTOR_COUNT
    bcc CountNeeded

    ;; TODO
    ;; Also: AR20 (D4040)
    TooBig:
    lda #ERROR_FILE_TOO_LARGE
    jsr Commands::Fail

    ;; TODO
    ;; Also: AR25 (D4040)
    CountNeeded:
    lda SideSectorIndex
    sec
    sbc Work1
    bcs CountSideSectors
    sbc #SIDE_SECTOR_POINTERS - 1
    clc

    ;; TODO
    ;; Also: AR30 (D4040)
    CountSideSectors:
    sta Temporary3
    lda SideSectorNumber
    sbc Work0
    sta Temporary4
    ldx #0
    stx Temporary1
    stx Temporary2
    tax
    jsr CountBlocks::Start
    lda Temporary2
    bne CompareFree
    ldx Temporary1
    dex
    bne CompareFree
    inc Work2

    ;; TODO
    ;; Also: AR35 (D4040)
    CompareFree:
    cmp BlockTotal + 1
    bcc LinkNext
    bne TooBig
    lda BlockTotal
    cmp Temporary1
    bcc TooBig

    ;; TODO
    ;; Also: AR40 (D4040)
    LinkNext:
    lda #1
    jsr Files::PeekByte
    clc
    adc #1
    ldx Channel
    sta ChannelNextRecord,x
    jsr Bam::AllocateNext
    jsr SetLink
    lda Work2
    bne LastBlock
    jsr Files::WriteBuffer

    ;; TODO
    ;; Also: AR45 (D4040)
    NextBlock:
    jsr Files::SwapBuffers
    jsr Jobs::SetHeader
    jsr Bam::AllocateNext
    jsr SetLink
    jsr FillEmptyRecords
    jmp WriteAndRecord

    ;; TODO
    ;; Also: AR50 (D4040)
    LastBlock:
    jsr Files::SwapBuffers
    jsr Jobs::SetHeader
    jsr FillEmptyRecords
    jsr EndLink

    ;; TODO
    ;; Also: AR55 (D4040)
    WriteAndRecord:
    jsr Files::WriteBuffer
    jsr GetLink
    lda Track
    pha
    lda Sector
    pha
    jsr Files::GetBufferBlock
    lda Sector
    pha
    lda Track
    pha
    jsr GetSideSectorPointer
    tax
    bne PutEntry
    jsr NewSideSector
    lda #SIDE_SECTOR_POINTERS
    jsr SetSideSectorPointer
    inc Work0

    ;; TODO
    ;; Also: AR60 (D4040)
    PutEntry:
    pla
    jsr PutSideSectorByte
    pla
    jsr PutSideSectorByte
    pla
    sta Sector
    pla
    sta Track
    beq Finish
    lda Work0
    cmp SideSectorNumber
    bne NextBlock
    jsr GetSideSectorPointer
    cmp SideSectorIndex
    bcc NextBlock
    beq LastBlock

    ;; TODO
    ;; Also: AR65 (D4040)
    Finish:
    jsr GetSideSectorPointer
    pha
    lda #0
    jsr PointAtSideSector
    lda #0
    tay
    sta (BufferPointer),y
    iny
    pla
    sec
    sbc #1
    sta (BufferPointer),y
    jsr WriteSideSector
    jsr Jobs::Wait
    jsr Bam::WriteForChannel
    jsr FindRecord
    jsr Files::SwapBuffers
    jsr PositionSideSector
    bvs NoRecord
    jmp SeekRecord

    ;; TODO
    ;; Also: AR70 (D4040)
    NoRecord:
    lda #RELATIVE_LAST_RECORD
    jsr Files::SetFlag
    lda #ERROR_RECORD_NOT_PRESENT
    jsr Commands::Fail
.endproc

;; TODO
;; Also: NEWSS (D4040)
.proc NewSideSector
    jsr Bam::AllocateNext
    jsr Files::SwapBuffers
    jsr Files::Flush
    jsr Files::GetActiveBuffer
    pha
    jsr ClearBuffer
    ldx Channel
    lda ChannelSideSector,x
    tay
    pla
    tax
    lda #SIDE_SECTOR_POINTERS
    jsr CopyBuffer
    lda #0
    jsr PointAtSideSector
    ldy #2
    lda (BufferPointer),y
    pha
    lda #0
    jsr Files::SetPointer
    pla
    clc
    adc #1
    sta (BufferPointer),y
    asl a
    adc #4
    sta Work3
    tay
    sec
    sbc #2
    sta Work4
    lda Track
    sta Work1
    sta (BufferPointer),y
    iny
    lda Sector
    sta Work2
    sta (BufferPointer),y
    ldy #0
    tya
    sta (BufferPointer),y
    iny
    lda #SIDE_SECTOR_POINTERS + 1
    sta (BufferPointer),y
    lda #SIDE_SECTOR_POINTERS
    jsr Files::SetPointer
    jsr Files::WriteBlock
    jsr Jobs::Wait

    ;; TODO
    ;; Also: NS20 (D4040)
    TbdNs20:
    ldx Channel
    lda ChannelSideSector,x
    pha
    jsr Files::GetActiveBufferState
    ldx Channel
    sta ChannelSideSector,x
    pla
    ldx ActiveBufferSlot
    sta ChannelBuffer,x
    lda #0
    jsr Files::SetPointer
    ldy #0
    lda Track
    sta (BufferPointer),y
    iny
    lda Sector
    sta (BufferPointer),y
    jmp AddToTable

    ;; TODO
    ;; Also: NS40 (D4040)
    ReadEarlier:
    jsr Files::GetActiveBuffer
    ldx Channel
    jsr ReadLinkedSideSector
    lda #0
    jsr Files::SetPointer

    ;; TODO
    ;; Also: NS50 (D4040)
    AddToTable:
    dec Work4
    dec Work4
    ldy Work3
    lda Work1
    sta (BufferPointer),y
    iny
    lda Work2
    sta (BufferPointer),y
    jsr Files::WriteBuffer
    jsr Jobs::Wait
    ldy Work4
    cpy #3
    bcs ReadEarlier
    jmp Files::SwapBuffers
.endproc

.endscope

