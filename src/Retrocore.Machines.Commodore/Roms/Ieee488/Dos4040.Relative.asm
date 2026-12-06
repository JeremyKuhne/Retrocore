; retrocore: style=strict
; COMMODORE 4040 DOS: RELATIVE

.scope Relative continued

;; TODO NXTREC
;; Also: NXTREC (D4040)
.proc NextRecord
    lda #RELATIVE_READING + RELATIVE_OVERFLOW
    jsr Files::ClearFlag
    lda #RELATIVE_LAST_RECORD
    jsr Files::TestFlag
    bne AtEnd
    ldx Channel
    inc ChannelRecord,x ; goto next record #
    bne CheckNext
    inc ChannelRecordHigh,x

    ;; TODO NXTR15
    ;; Also: NXTR15 (D4040)
    CheckNext:
    ldx Channel
    lda ChannelNextRecord,x
    beq SetLastRecord ; there is a nr
    jsr Files::GetPointer ; get pointer
    ldx Channel ; test if same buffer
    cmp ChannelNextRecord,x
    bcc ReadFirstByte ; yes, bt<nr
    jsr NextBuffer ; no,next buffer

    ;; TODO NXTR20
    ;; Also: NXTR20 (D4040)
    ReadFirstByte:
    ldx Channel
    lda ChannelNextRecord,x
    jsr Files::SetPointer ; advance to next rec
    lda (BufferPositions,x) ; read 1st dat byte
    sta DataByte ; save for read channel
    lda #RELATIVE_READING + RELATIVE_OVERFLOW
    jsr Files::ClearFlag ; clear getflg and
    jsr AddRecordSize ; advance nr

    ;; TODO NXOUT
    ;; Also: NXOUT (D4040)
    CheckEnd:
    pha
    bcc NotLast ; no block boundary
    lda #0
    jsr Files::PeekByte ; check track link
    bne NotLast ; not last block
    pla
    cmp #2
    beq EndsAtBlock

    ;; TODO NXTR45
    ;; Also: NXTR45 (D4040)
    SetLastRecord:
    lda #RELATIVE_LAST_RECORD
    jsr Files::SetFlag

    ;; TODO NXTR40
    ;; Also: NXTR40 (D4040)
    AtEnd:
    jsr Files::BufferIndexes
    lda BufferPositions,x
    sta ChannelLastByte,y
    lda #CARRIAGE_RETURN
    sta DataByte
    rts

    ;; TODO NXTR50
    ;; Also: NXTR50 (D4040)
    EndsAtBlock:
    jsr SetNext
    ldx Channel
    lda #0
    sta ChannelNextRecord,x
    rts

    ;; TODO NXTR30
    ;; Also: NXTR30 (D4040)
    NotLast:
    pla

    ;; TODO NXTR35
    ;; Also: NXTR35 (D4040)
    SetNext:
    ldx Channel
    sta ChannelNextRecord,x
    jmp FindRecordEnd
.endproc

;; TODO NRBUF
;; Also: NRBUF (D4040)
.proc NextBuffer
    jsr Files::SetDriveFromBuffer
    jsr Files::ReadLink
    jsr Files::GetActiveBufferState ; test if dirty
    bvc Clean ; clean, dont write out
    jsr Files::WriteBuffer ; dirty, write out
    jsr Files::SwapBuffers ; toggle active buffer
    lda #2
    jsr Files::SetPointer
    jsr Files::TestWriteJob ; test if lstjob is wrt
    bne Done ; not a write,buffer ok
    jsr Files::ReadBlock ; read in needed buffer
    jmp Jobs::Wait ; wait around till done

    ;; TODO NRBU50
    ;; Also: NRBU50 (D4040)
    Clean:
    jsr Files::SwapBuffers ; toggle act buf
    jsr Files::TestWriteJob ; was lstjob a wrt?
    bne ReadAhead ; not a write
    jsr Files::ReadBlock ; read in needed buffer
    jsr Jobs::Wait ; wait till done

    ;; TODO NRBU70
    ;; Also: NRBU70 (D4040)
    ReadAhead:
    jsr Files::ReadLink ; to do a read ahead
    lda Track ; test if last buffer
    beq Done ; yes,no dbl buff todo
    jsr Files::SwapBuffers ; start read job on the
    jsr Files::ReadBlock ; inactive buffer
    jsr Files::SwapBuffers

    ;; TODO NRBU20
    ;; Also: NRBU20 (D4040)
    Done:
    rts
.endproc

;; TODO RELPUT
;; Also: RELPUT (D4040)
.proc PutByte
    jsr MarkDirty ; write data to buffer
    jsr Files::GetActiveBuffer
    asl a
    tax
    lda DataByte
    sta (BufferPositions,x)
    ldy BufferPositions,x ; inc the pointer
    iny
    bne CompareEnd
    ldy Channel
    lda ChannelNextRecord,y
    beq Overflow

    ;; TODO RELP06
    ;; Also: RELP06 (D4040)
    TbdRelp06:
    ldy #2

    ;; TODO RELP05
    ;; Also: RELP05 (D4040)
    CompareEnd:
    tya
    ldy Channel
    cmp ChannelNextRecord,y ; test if nr=pointer
    bne Advance ; no,set new pointer

    ;; TODO RELP07
    ;; Also: RELP07 (D4040)
    Overflow:
    lda #RELATIVE_OVERFLOW ; yes,set overflow
    jmp Files::SetFlag

    ;; TODO RELP10
    ;; Also: RELP10 (D4040)
    Advance:
    inc BufferPositions,x
    bne Done ; test if =0
    jsr NextBuffer ; prepare nxt buffer

    ;; TODO RELP20
    ;; Also: RELP20 (D4040)
    Done:
    rts
.endproc

;; TODO WRTREL
;; Also: WRTREL (D4040)
.proc WriteByte
    lda #RELATIVE_LAST_RECORD + RELATIVE_OVERFLOW ; check all flags
    jsr Files::TestFlag
    bne FlagSet ; some flag is set

    ;; TODO WR10
    ;; Also: WR10 (D4040)
    Put:
    lda DataByte ; ready to put data
    jsr PutByte

    ;; TODO WR20
    ;; Also: WR20 (D4040)
    TbdWr20:
    lda MoreBytes
    beq EndRecord ; eoi was sent
    rts

    ;; TODO WR30
    ;; Also: WR30 (D4040)
    CheckOverflow:
    lda #RELATIVE_OVERFLOW
    jsr Files::TestFlag
    beq EndRecord ; no rec overflow
    lda #ERROR_RECORD_OVERFLOW
    sta ErrorFlash ; set error for end of print

    ;; TODO WR40
    ;; Also: WR40 (D4040)
    EndRecord:
    jsr FillRecord ; clear rest of record
    jsr ReadByte::LoadNextRecord
    lda ErrorFlash
    beq TbdWr51
    jmp Commands::Fail

    ;; TODO WR50
    ;; Also: WR50 (D4040)
    FlagSet:
    and #RELATIVE_LAST_RECORD
    bne Extend ; last rec, add
    lda MoreBytes
    beq CheckOverflow

    ;; TODO WR51
    ;; Also: WR51 (D4040)
    TbdWr51:
    rts

    ;; TODO WR60
    ;; Also: WR60 (D4040)
    Extend:
    lda DataByte
    pha
    jsr AddBlocks ; add to file
    pla
    sta DataByte
    lda #RELATIVE_LAST_RECORD
    jsr Files::ClearFlag
    jmp Put
.endproc

;; TODO CLREC
;; Also: CLREC (D4040)
.proc FillRecord
    lda #RELATIVE_OVERFLOW ; put 0's into rest of record
    jsr Files::TestFlag
    bne Done
    lda #0
    sta DataByte
    jsr PutByte
    jmp FillRecord

    ;; TODO CLR10
    ;; Also: CLR10 (D4040)
    Done:
    rts
.endproc

;; TODO SDIRTY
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

;; TODO CDIRTY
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

;; TODO RDREL
;; Also: RDREL (D4040)
.proc ReadByte
    lda #RELATIVE_LAST_RECORD
    jsr Files::TestFlag
    bne NoRecord ; no record error

    ;; TODO RD10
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

    ;; TODO RD15
    ;; Also: RD15 (D4040)
    ReadAtPointer:
    jsr Files::BufferIndexes

    ;; TODO RD20
    ;; Also: RD20 (D4040)
    Load:
    lda (BufferPositions,x)

    ;; TODO RD25
    ;; Also: RD25 (D4040)
    Store:
    sta ChannelByte,y
    lda #CHANNEL_RANDOM
    sta ChannelStatus,y
    lda BufferPositions,x
    cmp ChannelLastByte,y
    beq LastByte
    rts

    ;; TODO RD30
    ;; Also: RD30 (D4040)
    LastByte:
    lda #CHANNEL_RANDOM_LAST
    sta ChannelStatus,y
    rts

    ;; TODO RD40
    ;; Also: RD40 (D4040)
    LoadNextRecord:
    jsr NextRecord
    jsr Files::BufferIndexes
    lda DataByte
    jmp Store

    ;; TODO RD05
    ;; Also: RD05 (D4040)
    NoRecord:
    ldx Channel ; no record char set up
    lda #CARRIAGE_RETURN
    sta ChannelByte,x
    lda #CHANNEL_RANDOM_LAST
    sta ChannelStatus,x
    lda #ERROR_RECORD_NOT_PRESENT
    jsr Commands::Fail
.endproc

;; TODO SETLST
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

    ;; TODO SETL01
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

    ;; TODO SETL05
    ;; Also: SETL05 (D4040)
    NotInNext:
    jsr Files::SwapBuffers
    lda #$FF
    sta Work1

    ;; TODO SETL10
    ;; Also: SETL10 (D4040)
    SearchThis:
    jsr FindLastNonzero
    bcs Store
    jsr Files::GetPointer

    ;; TODO SETL40
    ;; Also: SETL40 (D4040)
    Store:
    ldx Channel
    sta ChannelLastByte,x
    rts
.endproc

;; TODO FNDLST
;; Also: FNDLST (D4040)
.proc FindLastNonzero
    jsr PointAtBuffer
    ldy Work1 ; offset to start at

    ;; TODO FNDL10
    ;; Also: FNDL10 (D4040)
    Loop:
    lda (BufferPointer),y
    bne Found
    dey
    cpy #2
    bcc NotFound
    dec Work2 ; limit counter
    bne Loop

    ;; TODO FNDL30
    ;; Also: FNDL30 (D4040)
    NotFound:
    dec Work2
    clc ; not found here
    rts

    ;; TODO FNDL20
    ;; Also: FNDL20 (D4040)
    Found:
    tya ; found the end char
    sec
    rts
.endproc

;; TODO SSEND
;; Also: SSEND (D4040)
.proc SeekEnd
    jsr GetSideSectorNumber
    sta SideSectorNumber
    lda #4
    sta BufferPointer
    ldy #SIDE_SECTOR_POINTERS - 6
    bne TestLink

    ;; TODO SE10
    ;; Also: SE10 (D4040)
    PreviousLink:
    dey
    dey
    bmi SideSectorError

    ;; TODO SE20
    ;; Also: SE20 (D4040)
    TestLink:
    lda (BufferPointer),y ; look for last ss #
    beq PreviousLink ; t=0: not yet
    tya
    lsr a
    cmp SideSectorNumber ; check ss #
    beq LastSideSector ; this is last ss
    sta SideSectorNumber
    ldx Channel
    lda ChannelSideSector,x
    jsr ReadLinkedSideSector ; read last ss

    ;; TODO SE30
    ;; Also: SE30 (D4040)
    LastSideSector:
    ldy #0 ; set ssind
    sty BufferPointer
    lda (BufferPointer),y ; debug
    bne SideSectorError
    iny
    lda (BufferPointer),y
    tay ; back up to track
    dey
    sty SideSectorIndex
    tya
    jmp SetSideSectorPointer
.endproc

;; TODO BREAK
;; Also: BREAK (D4040)
.proc SideSectorError
    lda #$67
    jsr Errors::Abort
.endproc

;; TODO RECORD
;; Also: RECORD (D4040)
.proc PositionCommand
    jsr Commands::Prepare ; init tables, ptrs
    lda CommandBuffer + 1
    sta SecondaryAddress
    jsr Files::FindReadChannel
    bcc HaveChannel ; got channel's lindex
    lda #ERROR_NO_CHANNEL ; no valid channel
    jsr Commands::Fail

    ;; TODO R20
    ;; Also: R20 (D4040)
    HaveChannel:
    lda #RELATIVE_LAST_RECORD + RELATIVE_READING + RELATIVE_OVERFLOW
    jsr Files::ClearFlag
    jsr Files::ChannelType ; get file type
    beq IsRelative ; it is relative file
    lda #ERROR_FILE_TYPE_MISMATCH ; wrong type
    jsr Commands::Fail

    ;; TODO R30
    ;; Also: R30 (D4040)
    IsRelative:
    lda ChannelFileType,x
    and #1
    sta DriveNumber
    lda CommandBuffer + 2
    sta ChannelRecord,x ; get record #
    lda CommandBuffer + 3
    sta ChannelRecordHigh,x
    ldx Channel ; clear chnrdy to rndrdy
    lda #CHANNEL_RANDOM
    sta ChannelStatus,x
    lda CommandBuffer + 4 ; get offset
    beq SetOffset
    sec
    sbc #1
    beq SetOffset
    cmp ChannelRecordSize,x
    bcc SetOffset
    lda #ERROR_RECORD_OVERFLOW
    sta ErrorFlash
    lda #0

    ;; TODO R35
    ;; Also: R35 (D4040)
    ;; Also: R40 (D4040)
    SetOffset:
    sta RecordOffset ; set offset
    jsr FindRecord ; calc ss stuff
    jsr PositionSideSector ; set ss ptrs
    bvc Found
    lda #RELATIVE_LAST_RECORD ; beyond the end
    jsr Files::SetFlag ; set last rec flag
    jmp ReadByte::NoRecord

    ;; TODO R50
    ;; Also: R50 (D4040)
    Found:
    jsr SeekRecord ; position to record
    lda #RELATIVE_LAST_RECORD
    jsr Files::TestFlag
    beq Done
    jmp ReadByte::NoRecord

    ;; TODO R60
    ;; Also: R60 (D4040)
    Done:
    jmp Commands::Finish ; that's all
.endproc

;; TODO POSITN
;; Also: POSITN (D4040)
.proc SeekRecord
    jsr LoadBlocks ; position buffers
    lda BlockOffset
    jsr Files::SetPointer ; set ptr from fndrel
    ldx Channel
    lda ChannelRecordSize,x
    sec ; calc the offset
    sbc RecordOffset
    bcs SetNext
    jmp SideSectorError ; should not be needed

    ;; TODO P2
    ;; Also: P2 (D4040)
    SetNext:
    clc
    adc BlockOffset
    bcc CheckEnd
    adc #1
    sec

    ;; TODO P30
    ;; Also: P30 (D4040)
    CheckEnd:
    jsr NextRecord::CheckEnd ; set nr
    jmp ReadByte::ReadAtPointer
.endproc

;; TODO POSBUF
;; Also: POSBUF (D4040)
.proc LoadBlocks
    lda BufferPointer
    sta Work3
    lda BufferPointer + 1
    sta Work4
    jsr IsInBuffer ; is buffer in?
    .if REVISION = 1
    beq TbdP20 ; yes!
    .else
    beq IsInBuffer::Done
    .endif
    jsr Files::Flush ; clean buffer
    jsr GetLink
    lda Track
    beq ReadWanted
    jsr Files::SwapBuffers ; try inactive buffer
    jsr IsInBuffer ; is it this buffer?
    bne ReadWanted ; no!
    jsr GetLink
    lda Track
    .if REVISION = 1
    beq TbdP20
    jsr Files::SwapBuffers
    jsr Files::ReadBlock ; read in next buffer
    jsr Files::SwapBuffers

    ;; TODO P20
    ;; Also: P20 (D4040)
    TbdP20:
    rts
    .else
    beq IsInBuffer::Done
    jsr Files::SwapBuffers
    jsr Files::ReadBlock
    jmp Files::SwapBuffers
    .endif

    ;; TODO P80
    ;; Also: P80 (D4040)
    ReadWanted:
    ldy #0 ; get proper block
    lda (Work3),y
    sta Track
    iny
    lda (Work3),y
    sta Sector
    .if REVISION = 2
    jsr Files::SwapBuffers
    .endif
    jmp Files::StartDoubleRead ; get next block, too.
.endproc

;; TODO BHERE
;; Also: BHERE (D4040)
.proc IsInBuffer
    jsr Files::GetBufferBlock ; get the header
    ldy #0
    lda (Work3),y
    cmp Track
    beq TestSector ; test sector, too.
    rts

    ;; TODO BH10
    ;; Also: BH10 (D4040)
    TestSector:
    iny
    lda (Work3),y
    cmp Sector ; set .z

    ;; TODO
    Done:
    rts
.endproc

;; TODO NULBUF
;; Also: NULBUF (D4040)
.proc FillEmptyRecords
    jsr PointAtBuffer ; set indirect ptr
    ldy #2
    lda #0

    ;; TODO NB10
    ;; Also: NB10 (D4040)
    ClearByte:
    sta (BufferPointer),y ; clear buffer
    iny
    bne ClearByte
    jsr AddRecordSize ; advance nr

    ;; TODO NB20
    ;; Also: NB20 (D4040)
    MarkRecord:
    sta ChannelNextRecord,x
    tay
    lda #$FF
    sta (BufferPointer),y ; init record w/ cr
    jsr AddRecordSize
    bcc MarkRecord ; not done
    bne Done
    lda #0
    sta ChannelNextRecord,x

    ;; TODO NB30
    ;; Also: NB30 (D4040)
    Done:
    rts
.endproc

;; TODO ADDNR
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

    ;; TODO AN05
    ;; Also: AN05 (D4040)
    NextBlock:
    adc #1 ; adjust for link
    sec

    ;; TODO AN10
    ;; Also: AN10 (D4040)
    Done:
    rts
.endproc

;; TODO ADDREL
;; Also: ADDREL (D4040)
.proc AddBlocks
    jsr Files::SetDriveFromBuffer
    jsr SeekEnd ; set up end of file
    jsr LoadBlocks
    lda SideSectorIndex
    sta Work1 ; save ss index
    lda SideSectorNumber
    sta Work0 ; save ss number
    lda #0
    sta Work2 ; clear flag for one block
    lda #0 ; clear for calculation...
    sta RecordOffset ; ...to 1st byte in record
    jsr FindRecord ; calc ss ptrs
    jsr Bam::CopyFreeBlocks ; calc available...
    ldy Channel ; record span?
    ldx ChannelRecordSize,y
    dex
    txa
    clc
    adc BlockOffset
    bcc SetPointer ; no span
    inc SideSectorIndex ; inc ss ptrs & check
    inc SideSectorIndex ; inc ss ptrs & check
    bne SetPointer
    inc SideSectorNumber
    lda #SIDE_SECTOR_POINTERS
    sta SideSectorIndex

    ;; TODO AR10
    ;; Also: AR10 (D4040)
    SetPointer:
    lda Work1
    clc
    adc #2
    jsr SetSideSectorPointer
    lda SideSectorNumber
    cmp #SIDE_SECTOR_COUNT
    bcc CountNeeded ; valid range

    ;; TODO AR20
    ;; Also: AR20 (D4040)
    TooBig:
    lda #ERROR_FILE_TOO_LARGE
    jsr Commands::Fail ; too many ss's

    ;; TODO AR25
    ;; Also: AR25 (D4040)
    CountNeeded:
    lda SideSectorIndex ; calc # blocks needed...
    sec ; ...& check against avail.
    sbc Work1
    bcs CountSideSectors
    sbc #SIDE_SECTOR_POINTERS - 1
    clc

    ;; TODO AR30
    ;; Also: AR30 (D4040)
    CountSideSectors:
    sta Temporary3 ; # ss indices
    lda SideSectorNumber
    sbc Work0
    sta Temporary4 ; # ss needed
    ldx #0 ; clear accum.
    stx Temporary1
    stx Temporary2
    tax ; .x=# ss
    jsr CountBlocks::Start ; calc # of blocks needed
    lda Temporary2
    bne CompareFree
    ldx Temporary1
    dex
    bne CompareFree
    inc Work2

    ;; TODO AR35
    ;; Also: AR35 (D4040)
    CompareFree:
    cmp BlockTotal + 1
    bcc LinkNext ; ok!!
    bne TooBig
    lda BlockTotal
    cmp Temporary1
    bcc TooBig ; not enuf blocks

    ;; TODO AR40
    ;; Also: AR40 (D4040)
    LinkNext:
    lda #1
    jsr Files::PeekByte ; look at sector link
    clc
    adc #1 ; +1 is nr
    ldx Channel
    sta ChannelNextRecord,x
    jsr Bam::AllocateNext ; get next block...
    jsr SetLink ; ...& set link.
    lda Work2
    bne LastBlock ; add one block
    jsr Files::WriteBuffer ; write current last rec

    ;; TODO AR45
    ;; Also: AR45 (D4040)
    NextBlock:
    jsr Files::SwapBuffers ; switch bufs
    jsr Jobs::SetHeader ; set hdr from t & s
    jsr Bam::AllocateNext ; get another
    jsr SetLink ; set up link
    jsr FillEmptyRecords ; clean it out
    jmp WriteAndRecord

    ;; TODO AR50
    ;; Also: AR50 (D4040)
    LastBlock:
    jsr Files::SwapBuffers ; switch bufs
    jsr Jobs::SetHeader ; set hdr from t & s
    jsr FillEmptyRecords ; clean buffer
    jsr EndLink ; last block =0,lstchr

    ;; TODO AR55
    ;; Also: AR55 (D4040)
    WriteAndRecord:
    jsr Files::WriteBuffer ; write buffer
    jsr GetLink ; get t&s from link
    lda Track
    pha ; save 'em
    lda Sector
    pha
    jsr Files::GetBufferBlock ; now get hdr t&s
    lda Sector
    pha ; save 'em
    lda Track
    pha
    jsr GetSideSectorPointer ; check ss ptr
    tax
    bne PutEntry
    jsr NewSideSector ; need another ss
    lda #SIDE_SECTOR_POINTERS
    jsr SetSideSectorPointer ; .a=bt val
    inc Work0 ; advance ss count

    ;; TODO AR60
    ;; Also: AR60 (D4040)
    PutEntry:
    pla
    jsr PutSideSectorByte ; record t&s...
    pla
    jsr PutSideSectorByte ; ...in ss.
    pla ; get t&s from link
    sta Sector
    pla
    sta Track
    beq Finish ; t=0: that's all!!
    lda Work0
    cmp SideSectorNumber
    bne NextBlock ; not even done yet
    jsr GetSideSectorPointer
    cmp SideSectorIndex
    bcc NextBlock ; almost done
    beq LastBlock ; one more block left

    ;; TODO AR65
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
    jsr WriteSideSector ; write ss
    jsr Jobs::Wait
    jsr Bam::WriteForChannel
    jsr FindRecord
    jsr Files::SwapBuffers ; get back to leading buffer
    jsr PositionSideSector
    bvs NoRecord
    jmp SeekRecord

    ;; TODO AR70
    ;; Also: AR70 (D4040)
    NoRecord:
    lda #RELATIVE_LAST_RECORD
    jsr Files::SetFlag
    lda #ERROR_RECORD_NOT_PRESENT
    jsr Commands::Fail
.endproc

;; TODO NEWSS
;; Also: NEWSS (D4040)
.proc NewSideSector
    jsr Bam::AllocateNext ; get t&s based on hdr
    jsr Files::SwapBuffers ; use inactive buffer
    jsr Files::Flush
    jsr Files::GetActiveBuffer
    pha
    jsr ClearBuffer
    ldx Channel
    lda ChannelSideSector,x ; set regs for transfer
    tay
    pla
    tax
    lda #SIDE_SECTOR_POINTERS ; # of chars
    jsr CopyBuffer ; transfer at buf(0)
    lda #0
    jsr PointAtSideSector
    ldy #2
    lda (BufferPointer),y ; get ss #
    pha
    lda #0
    jsr Files::SetPointer
    pla
    clc
    adc #1
    sta (BufferPointer),y ; put ss # in new ss
    asl a
    adc #4
    sta Work3 ; save position
    tay
    sec
    sbc #2
    sta Work4
    lda Track
    sta Work1 ; save for ss update
    sta (BufferPointer),y ; put track in ss
    iny
    lda Sector
    sta Work2 ; save for ss update
    sta (BufferPointer),y ; put sector in ss
    ldy #0
    tya
    sta (BufferPointer),y ; null link
    iny
    lda #SIDE_SECTOR_POINTERS + 1 ; ptr to last byte
    sta (BufferPointer),y
    lda #SIDE_SECTOR_POINTERS
    jsr Files::SetPointer
    jsr Files::WriteBlock
    jsr Jobs::Wait

    ;; TODO NS20
    ;; Also: NS20 (D4040)
    TbdNs20:
    ldx Channel
    lda ChannelSideSector,x ; get ss buffer #
    pha
    jsr Files::GetActiveBufferState
    ldx Channel
    sta ChannelSideSector,x ; swap act-buf & ss
    pla
    ldx ActiveBufferSlot
    sta ChannelBuffer,x
    lda #0
    jsr Files::SetPointer ; set link to new ss
    ldy #0
    lda Track
    sta (BufferPointer),y
    iny
    lda Sector
    sta (BufferPointer),y
    jmp AddToTable

    ;; TODO NS40
    ;; Also: NS40 (D4040)
    ReadEarlier:
    jsr Files::GetActiveBuffer
    ldx Channel
    jsr ReadLinkedSideSector ; read next ss
    lda #0
    jsr Files::SetPointer ; ptr=0

    ;; TODO NS50
    ;; Also: NS50 (D4040)
    AddToTable:
    dec Work4
    dec Work4
    ldy Work3 ; get new ss link ptr
    lda Work1
    sta (BufferPointer),y ; put track in
    iny
    lda Work2
    sta (BufferPointer),y ; put sector in
    jsr Files::WriteBuffer ; write it back...
    jsr Jobs::Wait ; ...& wait
    ldy Work4
    cpy #3
    bcs ReadEarlier ; more ss to update!
    jmp Files::SwapBuffers ; reset active buffer
.endproc

.endscope

