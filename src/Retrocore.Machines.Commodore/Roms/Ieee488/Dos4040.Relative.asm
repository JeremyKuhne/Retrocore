; retrocore: style=strict
; COMMODORE 4040 DOS: THE RELATIVE FILES AND THE P COMMAND ($FAB9-$FFE0; $FABC-$FFE5 IN REVISION 2)
;
; A relative file is a file of records of one size, 1 to 254 bytes, which a program reaches by number with the P
; command on the command channel. Its data blocks hold the records end to end, a record running over from one block
; into the next, and its side sectors list the data blocks: each side sector holds the track and sector of up to
; <POINTERS_PER_SIDE_SECTOR> blocks, from <SIDE_SECTOR_POINTERS> on, and a table of every side sector's own track and
; sector, from 4. A relative channel has two buffers, the active one with the record's block and the inactive one with
; the next, read ahead, and a third for its side sector.
;
; This file has moving from record to record, reading and writing a record's bytes, the P command, putting the right
; blocks in the buffers, and extending the file with new blocks and side sectors.

; Moving between records, and writing a relative channel's bytes.
.scope Relative continued

;; A buffer's state bit, in <ChannelBuffer>, for a buffer changed since it was read: <Files::Flush> writes it back.
BUFFER_DIRTY = $40

;; The error number <SideSectorError> reports, 67: the message is ILLEGAL TRACK OR SECTOR, as for 66, here meaning that
;; the side sectors do not make sense.
ERROR_ILLEGAL_SYSTEM_TRACK_SECTOR = $67

;; Moves the channel to its next record. The record number goes up, and if the record starts in the next block the
;; buffers move on (<NextBuffer>). The record's first byte goes into <DataByte>, <ChannelNextRecord> is put past the
;; record and its last byte is found (<FindRecordEnd>). At the file's end it sets the last-record flag and gives a
;; carriage return.
;;
;; It clears <RELATIVE_READING>, which nothing in this DOS tests, and <RELATIVE_OVERFLOW>.
;; Entry:
;;   CheckEnd = with A the next record's place and carry set if it is in the next block (<SeekRecord> enters here)
;; In: Channel, ChannelRecord = the channel and its record
;; Out: DataByte = the record's first byte, or <CARRIAGE_RETURN> at the file's end
;; Errors: 20 to 29 (<Errors::JobError>), from a block read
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

    ;; <ChannelNextRecord> 0 means there is no next record. Otherwise, if the pointer is at or past
    ;; <ChannelNextRecord>, the next record starts in the next block, and <NextBuffer> gets that block first.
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

    ;; Puts the pointer at the record's start, its first byte into <DataByte>, and reckons the place after it
    ;; (<AddRecordSize>).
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

    ;; With A the next record's place and carry set if it is in the next block: in the last block (track link 0) that
    ;; place is the file's end; otherwise it is stored in <ChannelNextRecord>. <SeekRecord> enters here.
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

    ;; Sets the last-record flag...
    ;; Also: NXTR45 (D4040)
    SetLastRecord:
    lda #RELATIVE_LAST_RECORD
    jsr Files::SetFlag

    ;; ...and the channel's last character at its pointer, and <DataByte> a carriage return.
    ;; Also: NXTR40 (D4040)
    AtEnd:
    jsr Files::BufferIndexes
    lda BufferPositions,x
    sta ChannelLastByte,y
    lda #CARRIAGE_RETURN
    sta DataByte
    rts

    ;; The last record ends at the last block's end: its end found, and the next record's place 0.
    ;; Also: NXTR50 (D4040)
    EndsAtBlock:
    jsr SetNext
    ldx Channel
    lda #0
    sta ChannelNextRecord,x
    rts

    ;; Not the end: A back...
    ;; Also: NXTR30 (D4040)
    NotLast:
    pla

    ;; ...into <ChannelNextRecord>, and on to <FindRecordEnd>. Called with `jsr` inside the routine, and fallen into.
    ;; Also: NXTR35 (D4040)
    SetNext:
    ldx Channel
    sta ChannelNextRecord,x
    jmp FindRecordEnd
.endproc

;; Goes on to the next block of a relative file. It writes the active buffer if it is dirty, swaps to the other buffer,
;; which the read-ahead filled, and reads the block there now if the last job on it was a write. Then it starts reading
;; the block after into the buffer it left: that read-ahead only on the clean path, since after a write it returns once
;; the needed block is in.
;; Errors: 20 to 29 (<Errors::JobError>), from the reads and the write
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

    ;; Clean: swaps without writing.
    ;; Also: NRBU50 (D4040)
    Clean:
    jsr Files::SwapBuffers
    jsr Files::TestWriteJob
    bne ReadAhead
    jsr Files::ReadBlock
    jsr Jobs::Wait

    ;; Starts reading the following block into the inactive buffer, unless this is the last.
    ;; Also: NRBU70 (D4040)
    ReadAhead:
    jsr Files::ReadLink
    lda Track
    beq Done
    jsr Files::SwapBuffers
    jsr Files::ReadBlock
    jsr Files::SwapBuffers

    ;; Done.
    ;; Also: NRBU20 (D4040)
    Done:
    rts
.endproc

;; Puts <DataByte> in the active buffer at its pointer and marks the buffer dirty. At the record's end
;; (<ChannelNextRecord>) it sets the overflow flag, and at the block's end it goes on to <NextBuffer>.
;; In: DataByte = the byte
;; Errors: 20 to 29 (<Errors::JobError>), from <NextBuffer>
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

    ;; The block is full: the next place is 2, past the next block's link.
    ;; Also: RELP06 (D4040)
    SkipLink:
    ldy #2

    ;; The next place: is it the record's end?
    ;; Also: RELP05 (D4040)
    CompareEnd:
    tya
    ldy Channel
    cmp ChannelNextRecord,y
    bne Advance

    ;; It is: the overflow flag.
    ;; Also: RELP07 (D4040)
    Overflow:
    lda #RELATIVE_OVERFLOW
    jmp Files::SetFlag

    ;; Moves the pointer on, to <NextBuffer> if it wraps.
    ;; Also: RELP10 (D4040)
    Advance:
    inc BufferPositions,x
    bne Done
    jsr NextBuffer

    ;; Done.
    ;; Also: RELP20 (D4040)
    Done:
    rts
.endproc

;; Takes a byte sent to a relative channel. It puts the byte in the record, adding blocks first past the file's end. At
;; EOI it fills the record's rest with zeros, moves to the next record, and reports 51 RECORD OVERFLOW if it was too
;; long. A byte past the record's end without EOI is dropped.
;;
;; Unlike the 1541's DOS, it does not set the OK message after a record that fitted: the error channel keeps what it
;; had.
;; In: DataByte = the byte, MoreBytes = 0 at EOI
;; Errors:
;;   51 = RECORD OVERFLOW (<ERROR_RECORD_OVERFLOW>), reported at EOI after a record that was too long
;;   52, 50, 67, 72 and 71 = the errors of adding blocks (<AddBlocks>)
;;   20 to 29 = from a block read or write (<Errors::JobError>)
;; Also: WRTREL (D4040)
.proc WriteByte
    lda #RELATIVE_LAST_RECORD + RELATIVE_OVERFLOW
    jsr Files::TestFlag
    bne FlagSet

    ;; Puts <DataByte> (<PutByte>); jumped to after <Extend>.
    ;; Also: WR10 (D4040)
    Put:
    lda DataByte
    jsr PutByte

    ;; At EOI the record is ended.
    ;; Also: WR20 (D4040)
    CheckEoi:
    lda MoreBytes
    beq EndRecord
    rts

    ;; EOI after an overflow: the overflow error into <ErrorFlash>, the command's held error.
    ;; Also: WR30 (D4040)
    CheckOverflow:
    lda #RELATIVE_OVERFLOW
    jsr Files::TestFlag
    beq EndRecord
    lda #ERROR_RECORD_OVERFLOW
    sta ErrorFlash

    ;; Fills the record's rest (<FillRecord>), moves to the next (<ReadByte::LoadNextRecord>), and reports the error in
    ;; <ErrorFlash>, if there is one.
    ;; Also: WR40 (D4040)
    EndRecord:
    jsr FillRecord
    jsr ReadByte::LoadNextRecord
    lda ErrorFlash
    beq Done
    jmp Commands::Fail

    ;; The last-record or overflow flag is set: past the last record, extend the file; otherwise drop the byte.
    ;; Also: WR50 (D4040)
    FlagSet:
    and #RELATIVE_LAST_RECORD
    bne Extend
    lda MoreBytes
    beq CheckOverflow

    ;; Done.
    ;; Also: WR51 (D4040)
    Done:
    rts

    ;; Past the last record: <AddBlocks>, keeping <DataByte>, then the flag off and on to <Put>.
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

;; Puts zeros in the rest of the record, until the record overflows and the record is full.
;; Errors: 20 to 29 (<Errors::JobError>), from <PutByte>
;; Also: CLREC (D4040)
.proc FillRecord
    lda #RELATIVE_OVERFLOW
    jsr Files::TestFlag
    bne Done
    lda #0
    sta DataByte
    jsr PutByte
    jmp FillRecord

    ;; Done.
    ;; Also: CLR10 (D4040)
    Done:
    rts
.endproc

;; Sets the active buffer's dirty bit (<BUFFER_DIRTY>), so that it is written before the buffer is reused.
;; Out: X = the buffer's slot in <ChannelBuffer> (<ActiveBufferSlot>)
;; Also: SDIRTY (D4040)
.proc MarkDirty
    jsr Files::GetActiveBufferState
    ora #BUFFER_DIRTY
    ldx ActiveBufferSlot
    sta ChannelBuffer,x
    rts
.endproc

.endscope

; Clearing the active buffer's dirty bit, a piece of Files.
.scope Files continued

;; Clears the active buffer's dirty bit (<Relative::BUFFER_DIRTY>).
;; Out: X = the buffer's slot in <ChannelBuffer> (<ActiveBufferSlot>)
;; Also: CDIRTY (D4040)
.proc MarkClean
    jsr GetActiveBufferState
    and #$FF - Relative::BUFFER_DIRTY
    ldx ActiveBufferSlot
    sta ChannelBuffer,x
    rts
.endproc

.endscope

; Reading a relative channel's bytes, the last side sector, the P command, positioning, and extending the file.
.scope Relative continued

;; Readies a relative channel's next byte in <ChannelByte>, with EOI on the record's last. At a record's end it readies
;; the next record's first byte; past the file's end it reports 50 RECORD NOT PRESENT.
;;
;; It sets <RELATIVE_READING>, which nothing in this DOS tests.
;; Entry:
;;   ReadAtPointer = the byte at the active buffer's pointer, readied
;;   LoadNextRecord = <NextRecord>, then its first byte readied
;;   NoRecord = past the end
;; Errors:
;;   50 RECORD NOT PRESENT (<ERROR_RECORD_NOT_PRESENT>) = past the end, after a carriage return with EOI is readied
;;   20 to 29 = from a block read (<Errors::JobError>)
;; Also: RDREL (D4040)
.proc ReadByte
    lda #RELATIVE_LAST_RECORD
    jsr Files::TestFlag
    bne NoRecord

    ;; The pointer: at the record's last byte, on to the next record; else on one byte, to the next block if it wraps.
    ;; Also: RD10 (D4040)
    Advance:
    lda #RELATIVE_READING
    jsr Files::SetFlag
    jsr Files::BufferIndexes
    lda BufferPositions,x
    cmp ChannelLastByte,y
    beq LoadNextRecord
    inc BufferPositions,x
    bne Load
    jsr NextBuffer

    ;; The byte at the active buffer's pointer, readied. <SeekRecord> enters here.
    ;; Also: RD15 (D4040)
    ReadAtPointer:
    jsr Files::BufferIndexes

    ;; Loads the byte...
    ;; Also: RD20 (D4040)
    Load:
    lda (BufferPositions,x)

    ;; ...into <ChannelByte>, ready, or with EOI if it is the record's last (<ChannelLastByte>).
    ;; Also: RD25 (D4040)
    Store:
    sta ChannelByte,y
    lda #CHANNEL_RANDOM
    sta ChannelStatus,y
    lda BufferPositions,x
    cmp ChannelLastByte,y
    beq LastByte
    rts

    ;; The record's last: EOI.
    ;; Also: RD30 (D4040)
    LastByte:
    lda #CHANNEL_RANDOM_LAST
    sta ChannelStatus,y
    rts

    ;; <NextRecord>, then its first byte readied.
    ;; Also: RD40 (D4040)
    LoadNextRecord:
    jsr NextRecord
    jsr Files::BufferIndexes
    lda DataByte
    jmp Store

    ;; Past the end: a carriage return with EOI, and 50 RECORD NOT PRESENT. It does not return.
    ;; Also: RD05 (D4040)
    NoRecord:
    ldx Channel
    lda #CARRIAGE_RETURN
    sta ChannelByte,x
    lda #CHANNEL_RANDOM_LAST
    sta ChannelStatus,x
    lda #ERROR_RECORD_NOT_PRESENT
    jsr Commands::Fail
    ; Does not return.
.endproc

;; Sets the channel's last character, <ChannelLastByte>, to the place of the record's last nonzero byte, looking in the
;; next buffer first if the record runs into it; an all-zero record ends at its first byte.
;; In: Channel = the channel, with its pointer at the record's start and <ChannelNextRecord> past the record
;; Out: ChannelLastByte = the place of the record's last nonzero byte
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

    ;; The bytes to look at, the record size, in <Work2> (<Work1>, the record's last place, <ChannelNextRecord> - 1 or
    ;; $FF if it ends the block, is set before). A record that runs into the next block is looked for there first.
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

    ;; Nothing in the next buffer: back, from the block's end.
    ;; Also: SETL05 (D4040)
    NotInNext:
    jsr Files::SwapBuffers
    lda #$FF
    sta Work1

    ;; Looks in the active buffer; if all is zero, the record's first byte is its last.
    ;; Also: SETL10 (D4040)
    SearchThis:
    jsr FindLastNonzero
    bcs Store
    jsr Files::GetPointer

    ;; Into <ChannelLastByte>.
    ;; Also: SETL40 (D4040)
    Store:
    ldx Channel
    sta ChannelLastByte,x
    rts
.endproc

;; Looks back from byte <Work1> of the active buffer, down to byte 2 and for at most <Work2> bytes, for one that is not
;; zero.
;; In: Work1 = the place to start, Work2 = how many bytes to look at
;; Out: carry = set if found, with A = its place; Work2 = counted down by the bytes looked at
;; Also: FNDLST (D4040)
.proc FindLastNonzero
    jsr PointAtBuffer
    ldy Work1

    ;; Each byte.
    ;; Also: FNDL10 (D4040)
    Loop:
    lda (BufferPointer),y
    bne Found
    dey
    cpy #2
    bcc NotFound
    dec Work2
    bne Loop

    ;; Not found: carry clear.
    ;; Also: FNDL30 (D4040)
    NotFound:
    dec Work2
    clc
    rts

    ;; Found: carry set, A = its place.
    ;; Also: FNDL20 (D4040)
    Found:
    tya
    sec
    rts
.endproc

;; Finds the file's last side sector from the table of side sectors, puts it in the side-sector buffer, with
;; <SideSectorNumber> its number, and <SideSectorIndex> and the buffer's pointer at its last entry: the last data
;; block.
;; Out: SideSectorNumber, SideSectorIndex = the last entry, BufferPointer = its address
;; Errors:
;;   67 ILLEGAL TRACK OR SECTOR (<SideSectorError>) = the table is empty, or the last side sector links to another
;;   20 to 29 = from reading the side sector (<Errors::JobError>)
;; Also: SSEND (D4040)
.proc SeekEnd
    jsr GetSideSectorNumber
    sta SideSectorNumber
    lda #4
    sta BufferPointer
    ldy #SIDE_SECTOR_POINTERS - 6
    bne TestLink

    ;; Back a side sector in the table, which starts at byte 4, two bytes to each...
    ;; Also: SE10 (D4040)
    PreviousLink:
    dey
    dey
    bmi SideSectorError

    ;; ...until one is used: that side sector is the last, and is read if it is not the one in the buffer.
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

    ;; Its own link must be 0 (else <SideSectorError>); its byte 1, the last used, less 1, is the last entry.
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

;; Ends a command with error 67, ILLEGAL TRACK OR SECTOR: the side sectors do not make sense. It does not return.
;; Errors: 67 ILLEGAL TRACK OR SECTOR (<ERROR_ILLEGAL_SYSTEM_TRACK_SECTOR>)
;; Also: BREAK (D4040)
.proc SideSectorError
    lda #ERROR_ILLEGAL_SYSTEM_TRACK_SECTOR
    jsr Errors::Abort
    ; Does not return.
.endproc

;; The P command: sets the channel on the secondary address in the command to the record and byte given, through the
;; side sectors, and readies that byte. The command buffer holds the secondary address at 1, the record number at 2 and
;; 3 (low byte first) and the byte in the record at 4, counting from 1. Past the file's end it reports 50 RECORD NOT
;; PRESENT, and for a byte past the record's size it goes to the record's first byte and reports 51 RECORD OVERFLOW.
;;
;; Record 0 is found as record 1 is (<FindOffset>), though the channel's record number is left 0.
;; Errors:
;;   70 NO CHANNEL = no channel is open on the secondary address
;;   64 FILE TYPE MISMATCH = its file is not relative
;;   50 RECORD NOT PRESENT = past the file's end
;;   51 RECORD OVERFLOW = the byte is past the record's size
;;   67 ILLEGAL TRACK OR SECTOR = the side sectors do not make sense (<SideSectorError>)
;;   20 to 29 = from a block read or write (<Errors::JobError>)
;; Also: RECORD (D4040)
.proc PositionCommand
    jsr Commands::Prepare
    lda CommandBuffer + 1
    sta SecondaryAddress
    jsr Files::FindReadChannel
    bcc HaveChannel
    lda #ERROR_NO_CHANNEL
    jsr Commands::Fail

    ;; The channel found (else 70 NO CHANNEL); its flags cleared. It is a relative file, or 64 FILE TYPE MISMATCH.
    ;; Also: R20 (D4040)
    HaveChannel:
    lda #RELATIVE_LAST_RECORD + RELATIVE_READING + RELATIVE_OVERFLOW
    jsr Files::ClearFlag
    jsr Files::ChannelType
    beq IsRelative
    lda #ERROR_FILE_TYPE_MISMATCH
    jsr Commands::Fail

    ;; A relative file: the drive (bit 0 of its type), record number and ready state set; then the byte in the record.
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

    ;; Sets the offset in the record: A, the command's byte less 1 (0 if it gave none or 1) when that is inside the
    ;; record, else 0 after 51 RECORD OVERFLOW is held in <ErrorFlash>. Then finds the record and its side sector
    ;; (<FindRecord>, <PositionSideSector>). The listing labels this address twice, R35 (reached with an offset inside
    ;; the record) and R40 (reached with offset 0 or 1).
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

    ;; In the file: <SeekRecord>.
    ;; Also: R50 (D4040)
    Found:
    jsr SeekRecord
    lda #RELATIVE_LAST_RECORD
    jsr Files::TestFlag
    beq Done
    jmp ReadByte::NoRecord

    ;; Ends the command (<Commands::Finish>), which reports the error in <ErrorFlash> if there is one.
    ;; Also: R60 (D4040)
    Done:
    jmp Commands::Finish
.endproc

;; With the side sector placed, puts the record's block in the active buffer (<LoadBlocks>), the pointer at
;; <BlockOffset>, <ChannelNextRecord> past the record, and the record's first wanted byte readied
;; (<ReadByte::ReadAtPointer>).
;; In: BufferPointer = the side-sector entry for the record's block, <BlockOffset>, <RecordOffset>
;; Errors:
;;   67 ILLEGAL TRACK OR SECTOR (<SideSectorError>) = the record size is under <RecordOffset>, which the P command
;;     never lets happen
;;   20 to 29 = from a block read or write (<Errors::JobError>)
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

    ;; The record's end: <BlockOffset> + the record size - <RecordOffset>, plus 2 if it runs into the next block.
    ;; Also: P2 (D4040)
    SetNext:
    clc
    adc BlockOffset
    bcc CheckEnd
    adc #1
    sec

    ;; <NextRecord::CheckEnd>, then <ReadByte::ReadAtPointer>.
    ;; Also: P30 (D4040)
    CheckEnd:
    jsr NextRecord::CheckEnd
    jmp ReadByte::ReadAtPointer
.endproc

;; Makes the active buffer hold the data block the side-sector entry at <BufferPointer> names, and the other buffer the
;; block after it. A block already in the active buffer is left alone. Otherwise the active buffer is written if dirty
;; (<Files::Flush>); a block already in the inactive buffer is swapped in, with the block after it read into the other;
;; failing that, the block and the one after it are read (<Files::StartDoubleRead>). The inactive buffer is looked at
;; only when the active one's block has a next.
;;
;; The two revisions differ. Revision 2 returns through <IsInBuffer::Done>'s RTS, where revision 1 has one of its own,
;; and ends its read-ahead with a jump to <Files::SwapBuffers> where revision 1 calls it and returns: the same work in
;; fewer bytes. And revision 2 swaps the buffers before reading the block wanted, so that it reads into the other buffer
;; of the two: into the inactive buffer when the active one's block is the file's last, and into the one just flushed
;; after the inactive buffer was tried. Revision 1 reads into whichever buffer is active then.
;; In: BufferPointer = the side-sector entry (the block's track and sector)
;; Out: Work3, Work4 = the entry's address
;; Errors: 20 to 29 (<Errors::JobError>), from the reads and the write
;; Also: POSBUF (D4040)
.proc LoadBlocks
    lda BufferPointer
    sta Work3
    lda BufferPointer + 1
    sta Work4
    jsr IsInBuffer
    .if REVISION = 1
    beq Done
    .else
    beq IsInBuffer::Done
    .endif

    ; Not in the active buffer: written if dirty, and its link taken. The last block of the file has none, so the block
    ; is read; otherwise the inactive buffer is tried.
    jsr Files::Flush
    jsr GetLink
    lda Track
    beq ReadWanted
    jsr Files::SwapBuffers
    jsr IsInBuffer
    bne ReadWanted

    ; In the inactive buffer, now active: the block after it, if any, read into the other.
    jsr GetLink
    lda Track
    .if REVISION = 1
    beq Done
    jsr Files::SwapBuffers
    jsr Files::ReadBlock
    jsr Files::SwapBuffers

    ;; Done.
    ;; Also: P20 (D4040)
    Done:
    rts
    .else
    beq IsInBuffer::Done
    jsr Files::SwapBuffers
    jsr Files::ReadBlock
    jmp Files::SwapBuffers
    .endif

    ;; Reads the block wanted, and the one after into the other buffer (<Files::StartDoubleRead>); revision 2 swaps
    ;; the buffers first.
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

;; Tests whether the active buffer holds the block named at (<Work3>): its header's block (<Files::GetBufferBlock>),
;; against the track and sector there.
;; In: Work3 = the address of the track and sector wanted
;; Out: Track, Sector = the active buffer's block, zero = set if it is the block wanted
;; Entry:
;;   Done = returns; revision 2's <LoadBlocks> branches here to return
;; Also: BHERE (D4040)
.proc IsInBuffer
    jsr Files::GetBufferBlock
    ldy #0
    lda (Work3),y
    cmp Track
    beq TestSector
    rts

    ;; The track matches: the sector.
    ;; Also: BH10 (D4040)
    TestSector:
    iny
    lda (Work3),y
    cmp Sector

    ;; Returns.
    Done:
    rts
.endproc

;; Makes the active buffer a block of empty records: zeros after the link, with $FF at each record's start, from
;; <ChannelNextRecord> (where the last record ended in the block before). It leaves <ChannelNextRecord> at the last
;; record's place, or 0 if it ends the block.
;; In: Channel = the channel, ChannelNextRecord = the place of the last record in the block before
;; Out: ChannelNextRecord = the place of the block's last record, or 0 if the records end exactly at the block's end
;; Also: NULBUF (D4040)
.proc FillEmptyRecords
    jsr PointAtBuffer
    ldy #2
    lda #0

    ;; Each byte from 2 to the block's end.
    ;; Also: NB10 (D4040)
    ClearByte:
    sta (BufferPointer),y
    iny
    bne ClearByte
    jsr AddRecordSize

    ;; Each record in the block: $FF at its start.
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

    ;; Done.
    ;; Also: NB30 (D4040)
    Done:
    rts
.endproc

;; Reckons the next record's place: <ChannelNextRecord> + the record size; 0 gives 2.
;;
;; In the next block the place is moved past the link; exactly the block's end gives 2 with zero set.
;; In: Channel = the channel
;; Out: A = the place, carry = set if that is in the next block, X = Channel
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

    ;; In the next block: 2 more, for its link (1 and the carry).
    ;; Also: AN05 (D4040)
    NextBlock:
    adc #1
    sec

    ;; Done.
    ;; Also: AN10 (D4040)
    Done:
    rts
.endproc

;; Extends the file to the record wanted. It counts the blocks and side sectors needed against the free blocks, then
;; adds blocks of empty records, with new side sectors as they fill, writes the BAM (<Bam::WriteForChannel>), and ends
;; at the record (<SeekRecord>).
;; In: Channel = the channel, ChannelRecord = the record wanted, past the file's end
;; Errors:
;;   52 = FILE TOO LARGE, more than six side sectors' worth or more blocks than are free
;;   50 = RECORD NOT PRESENT, if the record is still not in the file
;;   67 = ILLEGAL TRACK OR SECTOR, a bad side sector (<SeekEnd>, <SeekRecord>)
;;   72 = DISK FULL, and 71 = DIR ERROR, from allocating a block (<Bam::AllocateNext>)
;;   20 to 29 = from a block read or write (<Errors::JobError>)
;; Also: ADDREL (D4040)
.proc AddBlocks
    ; Finds the file's end and loads its last block.
    jsr Files::SetDriveFromBuffer
    jsr SeekEnd
    jsr LoadBlocks

    ; Notes the end (<Work1> = its entry, <Work0> = its side sector), clears the one-block flag in <Work2>, and finds
    ; the record wanted from the start of its block.
    lda SideSectorIndex
    sta Work1
    lda SideSectorNumber
    sta Work0
    lda #0
    sta Work2
    lda #0
    sta RecordOffset
    jsr FindRecord

    ; Counts the free blocks (<Bam::CopyFreeBlocks>). If the record wanted runs over its block's end, the entry after
    ; its block's is the last one needed.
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

    ;; The side-sector pointer past the file's last entry.
    ;; Also: AR10 (D4040)
    SetPointer:
    lda Work1
    clc
    adc #2
    jsr SetSideSectorPointer
    lda SideSectorNumber
    cmp #SIDE_SECTOR_COUNT
    bcc CountNeeded

    ;; 52 FILE TOO LARGE: more than six side sectors, or not enough free blocks. It does not return.
    ;; Also: AR20 (D4040)
    TooBig:
    lda #ERROR_FILE_TOO_LARGE
    jsr Commands::Fail

    ;; The entries needed...
    ;; Also: AR25 (D4040)
    CountNeeded:
    lda SideSectorIndex
    sec
    sbc Work1
    bcs CountSideSectors
    sbc #SIDE_SECTOR_POINTERS - 1
    clc

    ;; ...and the side sectors, into <CountBlocks::Start>; <Work2> set if it is one block.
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

    ;; Against the free blocks (<BlockTotal>).
    ;; Also: AR35 (D4040)
    CompareFree:
    cmp BlockTotal + 1
    bcc LinkNext
    bne TooBig
    lda BlockTotal
    cmp Temporary1
    bcc TooBig

    ;; Room: <ChannelNextRecord> from the last block's sector link, and a new block linked to it.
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

    ;; Each new block but the last: in the other buffer, linked to one more new block, filled with empty records.
    ;; Also: AR45 (D4040)
    NextBlock:
    jsr Files::SwapBuffers
    jsr Jobs::SetHeader
    jsr Bam::AllocateNext
    jsr SetLink
    jsr FillEmptyRecords
    jmp WriteAndRecord

    ;; The last new block: empty records, link ended (<EndLink>).
    ;; Also: AR50 (D4040)
    LastBlock:
    jsr Files::SwapBuffers
    jsr Jobs::SetHeader
    jsr FillEmptyRecords
    jsr EndLink

    ;; Writes the block and puts its track and sector in the side sector, starting a new side sector (<NewSideSector>)
    ;; if that one is full.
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

    ;; The entry put (<PutSideSectorByte>); on while blocks remain.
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

    ;; Ends the side sector (link 0, its last byte), writes it and the BAM, and finds the record again.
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

    ;; Still not in the file: 50 RECORD NOT PRESENT. It does not return.
    ;; Also: AR70 (D4040)
    NoRecord:
    lda #RELATIVE_LAST_RECORD
    jsr Files::SetFlag
    lda #ERROR_RECORD_NOT_PRESENT
    jsr Commands::Fail
.endproc

;; Starts a side sector in a new block. It copies the table of side sectors into it, adds itself to the table, writes
;; it, makes it the side-sector buffer, links the old one to it, and adds it to every earlier side sector's table.
;;
;; The new side sector is built in the channel's inactive buffer, which becomes the side-sector buffer; the old
;; side-sector buffer takes its place as the inactive buffer, where the earlier side sectors are read and written.
;; Errors:
;;   72 DISK FULL, and 71 DIR ERROR = from allocating the block (<Bam::AllocateNext>)
;;   20 to 29 = from a block read or write (<Errors::JobError>)
;; Also: NEWSS (D4040)
.proc NewSideSector
    ; Allocates the block, and copies the table into a cleared buffer for the new side sector.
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

    ; Writes the old side sector's number plus 1, and the new block's track and sector, into the new side sector's
    ; table, noting where its entries go: <Work3> its place in the tables, <Work4> the place of the one before, and
    ; <Work1> and <Work2> its track and sector.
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

    ; Its own link 0 and last byte in use, and it is written.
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

    ;; It becomes the channel's side-sector buffer, and the old one's buffer the inactive one; the old side sector
    ;; there links to the new.
    ;; Also: NS20 (D4040)
    SwapSideSector:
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

    ;; The side sector before, read into the active buffer...
    ;; Also: NS40 (D4040)
    ReadEarlier:
    jsr Files::GetActiveBuffer
    ldx Channel
    jsr ReadLinkedSideSector
    lda #0
    jsr Files::SetPointer

    ;; ...the new side sector's track and sector put in its table, and written; on while earlier ones remain.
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
