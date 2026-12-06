; retrocore: style=strict
; COMMODORE 4040 DOS: CHANNELS, BUFFERS, THE JOB QUEUE AND OPEN AND CLOSE ($EAB3-$FAB8; $EAAE-$FABB IN REVISION 2)
;
; How a relative file's record is found, the channels and their buffers, the bytes a channel takes and gives, the job
; queue the DOS shares with the controller, a new directory entry, OPEN and CLOSE, the channels' flags, the
; track and sector utilities, the side sectors' utilities and tests, and the channel's active buffer.

; The relative files' arithmetic: where a record lies in its file, by multiplying and dividing.
.scope Relative continued

;; The data bytes in a block: its 256 less the two of the link to the next block.
BLOCK_DATA_SIZE = 254

;; Works out where the current channel's record lies in its relative file: its block, and the side sector and entry that
;; list that block.
;;
;; The record's byte offset in the file's data (<FindOffset>) is divided by <BLOCK_DATA_SIZE>: the remainder, plus 2 for
;; the block's link, is the place in the block (<BlockOffset>). The quotient, the block's number in the file, is divided
;; by <POINTERS_PER_SIDE_SECTOR>, the blocks a side sector lists: the quotient is the side sector
;; (<SideSectorNumber>), and the remainder, doubled and added to <SIDE_SECTOR_POINTERS>, the place in it of the block's
;; track and sector (<SideSectorIndex>).
;; In: Channel = the channel, ChannelRecord = the record, ChannelRecordSize = its size, RecordOffset = the byte in it
;; Out: BlockOffset, SideSectorNumber, SideSectorIndex
;; Uses: A, X, Product, Accumulator, Temporary
;; Also: FNDREL (D4040)
.proc FindRecord
    jsr FindOffset
    jsr DivideBy254
    lda Accumulator + 1
    sta BlockOffset
    jsr DivideBy120
    inc BlockOffset
    inc BlockOffset
    lda Product
    sta SideSectorNumber
    lda Accumulator + 1
    asl a
    clc
    adc #SIDE_SECTOR_POINTERS
    sta SideSectorIndex
    rts
.endproc

;; Multiplies out where the current channel's record starts: (record - 1) x record size + <RecordOffset>, the byte's
;; offset in the file's data. Records 0 and 1 are both the first, offset 0.
;;
;; It is a shift-and-add multiplication: each bit of the record size, low first, adds the record number, doubled once
;; for each bit passed, to the product.
;; In: Channel = the channel, ChannelRecord = the record, ChannelRecordSize = its size, RecordOffset = the byte in it
;; Out: Product = the offset, three bytes
;; Uses: A, X, Accumulator, Temporary
;; Also: MULPLY (D4040)
.proc FindOffset
    jsr ClearProduct
    sta Accumulator + 3
    ldx Channel
    lda ChannelRecord,x
    sta Accumulator + 1
    lda ChannelRecordHigh,x
    sta Accumulator + 2
    bne CountFromZero
    lda Accumulator + 1
    beq Multiply

    ;; Takes 1 from the record number, as the records count from 1.
    ;; Also: MUL25 (D4040)
    CountFromZero:
    lda Accumulator + 1
    sec
    sbc #1
    sta Accumulator + 1
    bcs Multiply
    dec Accumulator + 2

    ;; The record size into <Temporary>, the multiplier.
    ;; Also: MUL50 (D4040)
    Multiply:
    lda ChannelRecordSize,x
    sta Temporary

    ;; Each bit of the size, low first: a 1 adds the shifted record number to <Product>.
    ;; Also: MUL100 (D4040)
    NextBit:
    lsr Temporary
    bcc Double
    jsr AddToProduct

    ;; Doubles the record number for the next bit, until no bit of the size is left; then adds the byte in the record.
    ;; Also: MUL200 (D4040)
    Double:
    jsr Relative::Double
    lda Temporary
    bne NextBit
    lda RecordOffset
    clc
    adc Product
    sta Product
    bcc Done
    inc Product + 1
    bne Done
    inc Product + 2

    ;; Returns.
    ;; Also: MUL400 (D4040)
    Done:
    rts
.endproc

;; Divides <Product> by <BLOCK_DATA_SIZE>, the data bytes in a block: the quotient goes into <Product>, the remainder
;; into <Accumulator>+1.
;;
;; It loads the divisor and skips <DivideBy120>'s own load of 120 with a BIT, which is why <DivideBy120> must follow.
;; In: Product = the dividend, three bytes
;; Out: Product = the quotient, Accumulator+1 = the remainder
;; Uses: A, X, Accumulator, Temporary
;; Also: DIV254 (D4040)
.proc DivideBy254
    lda #BLOCK_DATA_SIZE
    .byte $2C                       ; BIT absolute: skips DivideBy120's LDA #120, so the divisor stays 254
    .assert * = DivideBy120, "DivideBy254's BIT must take DivideBy120's first instruction as its operand."
.endproc

;; Divides <Product> by <POINTERS_PER_SIDE_SECTOR>, the blocks a side sector lists, or by the 254 that <DivideBy254>
;; has already loaded: the quotient goes into <Product>, the remainder into <Accumulator>+1.
;;
;; Each pass moves the dividend's whole 256s (or, for 120, its 128s) into the quotient and adds back what they were
;; short of the divisor, 2 each (or 8), until under 256 is left; the divisor is then taken off once more if it fits.
;; The divisor's top bit tells the two apart: 254 has it, 120 does not.
;; In: Product = the dividend, three bytes
;; Out: Product = the quotient, Accumulator+1 = the remainder
;; Uses: A, X, Accumulator, Temporary
;; Also: DIV120 (D4040)
.proc DivideBy120
    lda #POINTERS_PER_SIDE_SECTOR
    sta Temporary
    ldx #3

    ;; Swaps <Product> with <Accumulator>+1 to +3: the dividend into the accumulator.
    ;; Also: DIV100 (D4040)
    Swap:
    lda Accumulator,x
    pha
    lda Product - 1,x
    sta Accumulator,x
    pla
    sta Product - 1,x
    dex
    bne Swap
    jsr ClearProduct

    ;; Each step: the accumulator divided by 256...
    ;; Also: DIV150 (D4040)
    NextStep:
    ldx #0

    ;; ...a byte at a time, leaving the low byte in <Accumulator>; for 120, by 128, a bit more of it moved back.
    ;; Also: DIV200 (D4040)
    ShiftDown:
    lda Accumulator + 1,x
    sta Accumulator,x
    inx
    cpx #4
    bcc ShiftDown
    lda #0
    sta Accumulator + 3
    bit Temporary
    bmi AddQuotient
    asl Accumulator
    php
    lsr Accumulator
    plp
    jsr RotateLeft

    ;; Adds the step's quotient to <Product>, and makes it the leftover: times 2 for 254, times 8 for 120.
    ;; Also: DIV300 (D4040)
    AddQuotient:
    jsr AddToProduct
    jsr Double
    bit Temporary
    bmi AddRemainder
    jsr Quadruple

    ;; Adds the low byte back in.
    ;; Also: DIV400 (D4040)
    AddRemainder:
    lda Accumulator
    clc
    adc Accumulator + 1
    sta Accumulator + 1
    bcc TestSize
    inc Accumulator + 2
    bne TestSize
    inc Accumulator + 3

    ;; Another step while what is left is 256 or more.
    ;; Also: DIV500 (D4040)
    TestSize:
    lda Accumulator + 3
    ora Accumulator + 2
    bne NextStep
    lda Accumulator + 1
    sec
    sbc Temporary
    bcc Done
    inc Product
    bne SetRemainder
    inc Product + 1
    bne SetRemainder
    inc Product + 2

    ;; Under 256 but not under the divisor: one more in <Product>, the divisor off the remainder.
    ;; Also: DIV600 (D4040)
    SetRemainder:
    sta Accumulator + 1

    ;; Returns.
    ;; Also: DIV700 (D4040)
    Done:
    rts
.endproc

;; Clears <Product>'s three bytes.
;; Out: A = 0, Product = 0
;; Keeps: X, Y
;; Also: ZERRES (D4040)
.proc ClearProduct
    lda #0
    sta Product
    sta Product + 1
    sta Product + 2
    rts
.endproc

;; Multiplies <Accumulator>+1 to +3 by 4, by doubling twice.
;; Out: carry = the bit shifted out of the top byte
;; Keeps: X, Y
;; Also: ACCX4 (D4040)
.proc Quadruple
    jsr Double
    ; Falls into Double.
.endproc

;; Multiplies <Accumulator>+1 to +3 by 2: clears carry, then rotates them left through it.
;; Out: carry = the bit shifted out of the top byte
;; Keeps: X, Y
;; Also: ACCX2 (D4040)
.proc Double
    clc
    ; Falls into RotateLeft.
.endproc

;; Rotates <Accumulator>+1 to +3 left through carry, as a 24-bit shift.
;; In: carry = the bit that enters the low byte
;; Out: carry = the bit shifted out of the top byte
;; Keeps: X, Y
;; Also: ACC200 (D4040)
.proc RotateLeft
    rol Accumulator + 1
    rol Accumulator + 2
    rol Accumulator + 3
    rts
.endproc

;; Adds <Accumulator>+1 to +3 to <Product>, a byte at a time, as a 24-bit sum.
;; Out: carry = set when the sum overflows three bytes, X = 0
;; Uses: A
;; Keeps: Y
;; Also: ADDRES (D4040)
.proc AddToProduct
    clc
    ldx #$FD

    ;; Each byte, low first, X counting up from $FD to 0.
    ;; Also: ADD100 (D4040)
    NextByte:
    lda Product + 3,x
    adc Accumulator + 4,x
    sta Product + 3,x
    inx
    bne NextByte
    rts
.endproc

.endscope

.scope Bam continued

;; TODO
;; Also: USEDTS (D4040)
.proc MarkUsed
    jsr FindBit
    beq Done
    lda (BamPointer),y
    eor BitMasks,x
    sta (BamPointer),y
    ldy Temporary
    lda (BamPointer),y
    sbc #0
    sta (BamPointer),y

    ;; TODO
    ;; Also: USERTS (D4040)
    Done:
    rts
.endproc

;; TODO
;; Also: FREUSE (D4040)
.proc FindBit
    lda Track
    asl a
    asl a
    sta Temporary
    lda Sector
    lsr a
    lsr a
    lsr a
    sec
    adc Temporary
    tay
    lda Sector
    and #7
    tax
    lda (BamPointer),y
    and BitMasks,x
    rts
.endproc

.endscope

;; TODO
;; Also: BMASK (D4040)
BitMasks:
    .byte 1, 2, 4, 8, 16, 32, 64, 128
.scope Files continued

;; TODO
;; Also: DBLBUF (D4040)
.proc SwapBuffers
    ldx Channel
    lda ChannelBuffer,x
    eor #$80
    sta ChannelBuffer,x

    ;; TODO
    ;; Also: DBL1 (D4040)
    TbdDbl1:
    lda ChannelSecondBuffer,x
    eor #$80
    sta ChannelSecondBuffer,x

    ;; TODO
    ;; Also: DBL2 (D4040)
    TbdDbl2:
    jsr GetActiveBuffer
    tax
    jmp Jobs::Wait
.endproc

;; TODO
;; Also: PIBYTE (D4040)
.proc AcceptInternalByte
    ldx #INTERNAL_WRITE_SECONDARY
    stx SecondaryAddress

    ;; TODO
    ;; Also: PBYTE (D4040)
    ToChannel:
    jsr FindWriteChannel
    jsr TurnOnActivityLed
    lda SecondaryAddress
    cmp #15
    beq AcceptByte::ToCommand
    bne AcceptByte::ToFile
.endproc

;; TODO
;; Also: PUT (D4040)
.proc AcceptByte
    lda SecondaryCommand
    and #$8F
    cmp #15
    bcs ToCommand

    ;; TODO
    ;; Also: L40 (D4040)
    ToFile:
    jsr ChannelType
    bcs NotSequential
    lda DataByte
    jmp WriteByte

    ;; TODO
    ;; Also: L41 (D4040)
    NotSequential:
    bne Direct
    jmp Relative::WriteByte

    ;; TODO
    ;; Also: L46 (D4040)
    Direct:
    lda DataByte
    jsr PutByte
    ldy Channel
    jmp NextByte::RandomAtPointer

    ;; TODO
    ;; Also: L42 (D4040)
    ToCommand:
    lda #COMMAND_CHANNEL
    sta Channel
    jsr GetPointer
    .if REVISION = 1
    cmp #41
    .else
    cmp #COMMAND_LENGTH_MAX + 1
    .endif
    beq CheckEnd
    lda DataByte
    jsr PutByte

    ;; TODO
    ;; Also: L50 (D4040)
    CheckEnd:
    lda MoreBytes
    beq CommandReady
    rts

    ;; TODO
    ;; Also: L45 (D4040)
    CommandReady:
    inc CommandWaiting
    rts
.endproc

.endscope

.scope Jobs continued

;; TODO
;; Also: TSTJOB (D4040)
.proc Poll
    lda JobQueue,x
    bmi Busy
    cmp #2
    bcc Finished
    dec ErrorCounts,x
    bpl TbdAgain
    bit JobErrorReturn
    bmi Finished

    ;; TODO
    ;; Also: RECOV (D4040)
    Recover:
    bit Retries
    bmi TbdRec4
    tya
    pha
    lda LastJobs,x
    and #1
    ora #JOB_BUMP
    sta JobQueue,x

    ;; TODO
    ;; Also: REC1 (D4040)
    NextOffset:
    lda JobQueue,x
    bmi NextOffset
    lda Retries
    and #$3F
    tay

    ;; TODO
    ;; Also: REC2 (D4040)
    TbdRec2:
    lda LastJobs,x
    sta JobQueue,x

    ;; TODO
    ;; Also: REC3 (D4040)
    Recentre:
    lda JobQueue,x
    bmi Recentre
    cmp #2
    bcc CheckBump
    dey
    bne TbdRec2

    ;; TODO
    ;; Also: REC4 (D4040)
    TbdRec4:
    jmp Errors::JobError

    ;; TODO
    ;; Also: REC5 (D4040)
    CheckBump:
    pla
    tay

    ;; TODO
    ;; Also: OK (D4040)
    Finished:
    clc
    rts

    ;; TODO
    ;; Also: AGAIN (D4040)
    TbdAgain:
    lda LastJobs,x
    sta JobQueue,x

    ;; TODO
    ;; Also: NOTYET (D4040)
    Busy:
    sec
    rts
.endproc

;; TODO
;; Also: WATJOB (D4040)
.proc Wait
    jsr Poll
    bcs Wait
    pha
    lda #0
    sta JobErrorReturn
    pla
    rts
.endproc

;; TODO
;; Also: SETHDR (D4040)
.proc SetHeader
    jsr Files::GetActiveBuffer

    ;; TODO
    ;; Also: SETH (D4040)
    ForBuffer:
    asl a
    asl a
    asl a
    tay
    lda Track
    sta JobHeaders + 2,y
    lda Sector
    sta JobHeaders + 3,y
    lda DriveNumber
    asl a
    tax
    lda DiskId,x
    sta JobHeaders,y
    lda DiskId + 1,x
    sta JobHeaders + 1,y
    rts
.endproc

.endscope

.scope Files continued

;; TODO
;; Also: PUTBYT (D4040)
.proc PutByte
    pha
    jsr GetActiveBuffer
    bpl IntoBuffer
    pla
    lda #ERROR_FILE_NOT_OPEN
    jmp Commands::Fail

    ;; TODO
    ;; Also: PUTB1 (D4040)
    IntoBuffer:
    asl a
    tax
    pla
    sta (BufferPositions,x)
    inc BufferPositions,x
    rts
.endproc

.endscope

.scope Commands continued

;; TODO
;; Also: INTDRV (D4040)
.proc Initialize
    jsr ParseDriveOnly
    jsr Bam::InitializeDrive
    lda Structure
    bpl TbdId20
    jsr Directory::ToggleDrive
    jsr TurnOnActivityLed
    jsr Bam::InitializeDrive
    jsr Directory::ToggleDrive

    ;; TODO
    ;; Also: ID20 (D4040)
    TbdId20:
    jmp Finish
.endproc

.endscope

.scope Bam continued

;; TODO
;; Also: INITSU (D4040)
.proc ReadDiskId
    lda DriveNumber
    clc
    adc #BAM_BUFFER
    sta JobNumber
    ldx #18
    stx Track
    ldx #0
    stx Sector
    jsr Jobs::SetHeader::ForBuffer
    ldx JobNumber
    lda DriveNumber
    ora #JOB_SEEK
    jmp Jobs::Queue::WithDrive
.endproc

;; TODO
;; Also: INITDR (D4040)
.proc InitializeDrive
    jsr Files::FreeDriveChannels
    jsr ReadDiskId
    lda #0
    sta JobHeaders + 3,y
    lda DriveNumber
    ora #JOB_READ
    jsr Jobs::Queue::WithDrive
    lda DriveNumber
    asl a
    tax
    lda JobHeaders,y
    sta DiskId,x
    lda JobHeaders + 1,y
    sta DiskId + 1,x
    rts
.endproc

.endscope

.scope Files continued

;; TODO
;; Also: STRDBL (D4040)
.proc StartDoubleRead
    jsr Jobs::SetHeader
    jsr ReadFileBlock
    jsr Jobs::Wait
    jsr GetByte
    sta Track
    jsr GetByte
    sta Sector
    lda Track
    bne ReadNext
    rts

    ;; TODO
    ;; Also: STR1 (D4040)
    ReadNext:
    jsr SwapBuffers
    jsr Jobs::SetHeader
    jsr ReadFileBlock
    jmp SwapBuffers
.endproc

;; TODO
;; Also: RDBUF (D4040)
.proc ReadFileBlock
    lda #JOB_READ
    bne WriteFileBlock::Start
.endproc

;; TODO
;; Also: WRTBUF (D4040)
.proc WriteFileBlock
    lda #JOB_WRITE

    ;; TODO
    ;; Also: STRTIT (D4040)
    Start:
    sta JobCommand
    jsr GetActiveBuffer
    tax
    jsr Jobs::StartOnLastDrive
    txa
    pha
    asl a
    tax
    lda #0
    sta BufferPositions,x
    jsr ChannelType
    cmp #4
    bcs Done
    inc ChannelBlocks,x
    bne Done
    inc ChannelBlocksHigh,x

    ;; TODO
    ;; Also: WRTC1 (D4040)
    Done:
    pla
    tax
    rts
.endproc

;; TODO
;; Also: FNDRCH (D4040)
.proc FindReadChannel
    lda SecondaryAddress
    cmp #LAST_SECONDARY + 1
    bcc InRange
    and #$F

    ;; TODO
    ;; Also: FNDC20 (D4040)
    InRange:
    cmp #COMMAND_SECONDARY
    bne Lookup
    lda #MESSAGE_SECONDARY

    ;; TODO
    ;; Also: FNDC25 (D4040)
    Lookup:
    tax
    sec
    lda SecondaryChannels,x
    bmi Done
    and #$F
    sta Channel
    tax
    clc

    ;; TODO
    ;; Also: FNDC30 (D4040)
    Done:
    rts
.endproc

;; TODO
;; Also: FNDWCH (D4040)
.proc FindWriteChannel
    lda SecondaryAddress
    cmp #LAST_SECONDARY + 1
    bcc Lookup
    and #$F

    ;; TODO
    ;; Also: FNDW13 (D4040)
    Lookup:
    tax
    lda SecondaryChannels,x
    tay
    asl a
    bcc ReadOnly
    bmi None

    ;; TODO
    ;; Also: FNDW10 (D4040)
    Found:
    tya
    and #$0F
    sta Channel
    tax
    clc
    rts

    ;; TODO
    ;; Also: FNDW15 (D4040)
    ReadOnly:
    bmi Found

    ;; TODO
    ;; Also: FNDW20 (D4040)
    None:
    sec
    rts
.endproc

;; TODO
;; Also: TYPFIL (D4040)
.proc ChannelType
    ldx Channel
    lda ChannelFileType,x
    lsr a
    and #7
    cmp #TYPE_RELATIVE
    rts
.endproc

;; TODO
;; Also: GETPRE (D4040)
.proc BufferIndexes
    jsr GetActiveBuffer
    asl a
    tax
    ldy Channel
    rts
.endproc

;; TODO
;; Also: GETBYT (D4040)
.proc GetByte
    jsr BufferIndexes
    lda ChannelLastByte,y
    beq NotLastBlock
    lda (BufferPositions,x)
    pha
    lda BufferPositions,x
    cmp ChannelLastByte,y
    bne Next
    lda #$FF
    sta BufferPositions,x

    ;; TODO
    ;; Also: GETB2 (D4040)
    Next:
    pla
    inc BufferPositions,x
    rts

    ;; TODO
    ;; Also: GETB1 (D4040)
    NotLastBlock:
    lda (BufferPositions,x)
    inc BufferPositions,x
    rts
.endproc

;; TODO
;; Also: RDBYT (D4040)
.proc ReadByte
    jsr GetByte
    bne Done
    sta DataByte

    ;; TODO
    ;; Also: RD0 (D4040)
    TbdRd0:
    lda ChannelLastByte,y
    beq NextBlock
    lda #CHANNEL_TALK_LAST

    ;; TODO
    ;; Also: RD01 (D4040)
    TbdRd01:
    sta ChannelStatus,y
    lda DataByte
    rts

    ;; TODO
    ;; Also: RD1 (D4040)
    NextBlock:
    jsr SwapBuffers
    lda #0
    jsr SetPointer
    jsr GetByte
    cmp #0
    beq LastBlock
    sta Track
    jsr GetByte
    sta Sector
    jsr SwapBuffers
    jsr SetDriveFromBuffer
    jsr Jobs::SetHeader
    jsr ReadFileBlock
    jsr SwapBuffers
    lda DataByte

    ;; TODO
    ;; Also: RD3 (D4040)
    Done:
    rts

    ;; TODO
    ;; Also: RD4 (D4040)
    LastBlock:
    jsr GetByte
    ldy Channel
    sta ChannelLastByte,y
    lda DataByte
    rts
.endproc

;; TODO
;; Also: WRTBYT (D4040)
.proc WriteByte
    jsr PutByte
    beq NextBlock
    rts

    ;; TODO
    ;; Also: WRT0 (D4040)
    NextBlock:
    jsr SetDriveFromBuffer
    jsr Bam::AllocateNext
    lda #0
    jsr SetPointer
    lda Track
    jsr PutByte
    lda Sector
    jsr PutByte
    jsr WriteFileBlock
    jsr SwapBuffers
    jsr Jobs::SetHeader
    lda #2
    jmp SetPointer
.endproc

;; TODO
;; Also: INCPTR (D4040)
;; Also: INCPNT (D4040)
.proc AdvancePointer
    sta Temporary
    jsr GetPointer
    clc
    adc Temporary
    sta BufferPositions,x
    sta BufferPointer
    rts
.endproc

;; TODO
;; Also: SETDRN (D4040)
.proc SetDriveFromBuffer
    jsr GetActiveBuffer
    tax
    lda LastJobs,x
    and #1
    sta DriveNumber
    rts
.endproc

;; TODO
;; Also: GETWCH (D4040)
.proc GetWriteChannel
    sec
    bcs GetReadChannel::Allocate
.endproc

;; TODO
;; Also: GETRCH (D4040)
.proc GetReadChannel
    clc

    ;; TODO
    ;; Also: GETR2 (D4040)
    Allocate:
    php
    sta Temporary
    jsr FreeChannel
    jsr AllocateChannel
    sta Channel
    ldx SecondaryAddress
    plp
    bcc SetEntry

    ;; TODO
    ;; Also: GETR52 (D4040)
    TbdGetr52:
    ora #$80

    ;; TODO
    ;; Also: GETR55 (D4040)
    SetEntry:
    sta SecondaryChannels,x

    ;; TODO
    ;; Also: GETBF (D4040)
    TbdGetbf:
    and #$3F
    tay
    lda #$FF
    sta ChannelBuffer,y
    sta ChannelSecondBuffer,y

    ;; TODO
    ;; Also: GETR3 (D4040)
    TbdGetr3:
    dec Temporary
    bmi Done
    jsr GetBuffer
    bpl Second

    ;; TODO
    ;; Also: GBERR (D4040)
    NoBuffer:
    jsr ReleaseBuffers
    lda #ERROR_NO_CHANNEL
    jmp Commands::Fail

    ;; TODO
    ;; Also: GETR5 (D4040)
    Second:
    sta ChannelBuffer,y
    dec Temporary
    bmi Done
    jsr GetBuffer
    bmi NoBuffer
    sta ChannelSecondBuffer,y

    ;; TODO
    ;; Also: GETR4 (D4040)
    Done:
    rts
.endproc

;; TODO
;; Also: FRECHN (D4040)
.proc FreeChannel
    lda SecondaryAddress
    cmp #$F
    bne Free
    rts

    ;; TODO
    ;; Also: FRECO (D4040)
    ;; Also: FRERD (D4040)
    ;; Also: FREWRT (D4040)
    Free:
    ldx SecondaryAddress
    lda SecondaryChannels,x
    cmp #$FF
    beq Done
    and #$3F
    sta Channel
    lda #$FF
    sta SecondaryChannels,x
    jsr ReleaseBuffers

    ;; TODO
    ;; Also: RELINX (D4040)
    TbdRelinx:
    ldx Channel
    lda #1

    ;; TODO
    ;; Also: REL15 (D4040)
    Shift:
    dex
    bmi SetFree
    asl a
    bne Shift

    ;; TODO
    ;; Also: REL10 (D4040)
    SetFree:
    ora FreeChannels
    sta FreeChannels

    ;; TODO
    ;; Also: FRE25 (D4040)
    Done:
    rts
.endproc

;; TODO
;; Also: RELBUF (D4040)
.proc ReleaseBuffers
    ldx Channel
    lda ChannelBuffer,x
    cmp #$FF
    beq Second
    pha
    lda #$FF
    sta ChannelBuffer,x
    pla
    jsr FreeBuffer

    ;; TODO
    ;; Also: REL1 (D4040)
    Second:
    ldx Channel
    lda ChannelSecondBuffer,x
    cmp #$FF
    beq SideSector
    pha
    lda #$FF
    sta ChannelSecondBuffer,x
    pla
    jsr FreeBuffer

    ;; TODO
    ;; Also: REL2 (D4040)
    SideSector:
    ldx Channel
    lda ChannelSideSector,x
    cmp #$FF
    beq Done
    pha
    lda #$FF
    sta ChannelSideSector,x
    pla
    jsr FreeBuffer

    ;; TODO
    ;; Also: REL3 (D4040)
    Done:
    rts
.endproc

;; TODO
;; Also: GETBUF (D4040)
.proc GetBuffer
    lda #$FF
    sta Temporary + 1
    ldx #15

    ;; TODO
    ;; Also: GETBU1 (D4040)
    TbdGetbu1:
    rol BuffersInUse
    rol BuffersInUse + 1
    bcs TbdGetbu2
    stx Temporary + 1
    sec
    bcs TbdGetbu3

    ;; TODO
    ;; Also: GETBU2 (D4040)
    TbdGetbu2:
    dex
    bpl TbdGetbu1

    ;; TODO
    ;; Also: GETBU4 (D4040)
    TbdGetbu4:
    ldx Temporary + 1
    bmi TbdGetb5
    .if REVISION = 2

    ; Waits for the buffer's last job to finish.
    WaitForJob:
    lda JobQueue,x
    bmi WaitForJob
    .endif
    lda #0
    sta JobQueue,x
    lda DriveNumber
    sta LastJobs,x

    ;; TODO
    ;; Also: GETB5 (D4040)
    TbdGetb5:
    txa
    rts

    ;; TODO
    ;; Also: GETBU3 (D4040)
    TbdGetbu3:
    rol BuffersInUse
    rol BuffersInUse + 1
    dex
    bpl TbdGetbu3
    bmi TbdGetbu4
.endproc

;; TODO
;; Also: FREBUF (D4040)
.proc FreeBuffer
    and #$F
    tay
    iny
    ldx #16

    ;; TODO
    ;; Also: FREB1 (D4040)
    Loop:
    ror BuffersInUse + 1
    ror BuffersInUse
    dey
    bne Next
    clc

    ;; TODO
    ;; Also: FREB2 (D4040)
    Next:
    dex
    bpl Loop
    rts
.endproc

;; TODO
;; Also: CLRCHN (D4040)
.proc FreeAllChannels
    lda #14
    sta SecondaryAddress

    ;; TODO
    ;; Also: CLRC1 (D4040)
    Loop:
    jsr FreeChannel
    dec SecondaryAddress
    bne Loop
    rts
.endproc

;; TODO
;; Also: CLDCHN (D4040)
.proc FreeDriveChannels
    lda #14
    sta SecondaryAddress

    ;; TODO
    ;; Also: CLSD (D4040)
    Next:
    ldx SecondaryAddress
    lda SecondaryChannels,x
    cmp #$FF
    beq Skip
    and #$3F
    sta Channel
    jsr GetActiveBuffer
    tax
    lda LastJobs,x
    and #1
    cmp DriveNumber
    bne Skip
    jsr FreeChannel

    ;; TODO
    ;; Also: CLD2 (D4040)
    Skip:
    dec SecondaryAddress
    bpl Next
    rts
.endproc

;; TODO
;; Also: FNDLNX (D4040)
.proc AllocateChannel
    ldy #0
    lda #1

    ;; TODO
    ;; Also: FND10 (D4040)
    Loop:
    bit FreeChannels
    bne Found
    iny
    asl a
    bne Loop
    lda #ERROR_NO_CHANNEL
    jmp Commands::Fail

    ;; TODO
    ;; Also: FND30 (D4040)
    Found:
    eor #$FF
    and FreeChannels
    sta FreeChannels
    tya
    rts
.endproc

;; TODO
;; Also: GBYTE (D4040)
.proc ReadChannelByte
    jsr FindReadChannel
    jsr TurnOnActivityLed
    jsr NextByte
    ldx Channel
    lda ChannelByte,x
    rts
.endproc

;; TODO
;; Also: GET (D4040)
.proc NextByte
    ldx Channel
    jsr ChannelType
    bne NotRelative
    jmp Relative::ReadByte

    ;; TODO
    ;; Also: GET00 (D4040)
    NotRelative:
    lda SecondaryAddress
    cmp #$F
    beq ErrorChannel
    lda ChannelStatus,x
    and #CHANNEL_MORE
    bne More
    jsr ChannelType
    cmp #TYPE_DIRECT
    bne NotReady
    lda #CHANNEL_RANDOM
    sta ChannelStatus,x
    jmp RandomByte

    ;; TODO
    ;; Also: GET0 (D4040)
    NotReady:
    lda #CHANNEL_NOT_READY
    sta ChannelStatus,x
    rts

    ;; TODO
    ;; Also: GET1 (D4040)
    More:
    lda SecondaryAddress
    beq Load

    ;; TODO
    ;; Also: GET2 (D4040)
    TbdGet2:
    jsr ChannelType
    cmp #4
    bcc Sequential

    ;; TODO
    ;; Also: RNDGET (D4040)
    RandomByte:
    jsr BufferIndexes
    lda BufferPositions,x
    cmp ChannelLastByte,y
    bne NextRandom
    lda #0
    sta BufferPositions,x

    ;; TODO
    ;; Also: RNGET1 (D4040)
    NextRandom:
    inc BufferPositions,x

    ;; TODO
    ;; Also: RNGET2 (D4040)
    RandomAtPointer:
    lda (BufferPositions,x)

    ;; TODO
    ;; Also: RNGET4 (D4040)
    TbdRnget4:
    sta ChannelByte,y
    lda BufferPositions,x
    cmp ChannelLastByte,y
    bne RandomDone
    lda #CHANNEL_RANDOM_LAST
    sta ChannelStatus,y

    ;; TODO
    ;; Also: RNGET3 (D4040)
    RandomDone:
    rts

    ;; TODO
    ;; Also: SEQGET (D4040)
    Sequential:
    jsr ReadByte

    ;; TODO
    ;; Also: GET3 (D4040)
    Store:
    ldx Channel
    sta ChannelByte,x
    rts

    ;; TODO
    ;; Also: GET6 (D4040)
    Load:
    lda ListingActive
    beq Sequential
    jsr Directory::NextListingByte
    jmp Store

    ;; TODO
    ;; Also: GETERC (D4040)
    ErrorChannel:
    jsr GetPointer
    cmp #<(ErrorBuffer - 1)
    bne ErrorByte
    lda BufferPointer + 1
    cmp #>ErrorBuffer
    bne ErrorByte
    lda #CARRIAGE_RETURN
    sta DataByte
    jsr Errors::StopFlashing
    lda #0
    jsr Errors::SetMessageWithoutBlock
    dec CommandPointer + 2
    lda #CHANNEL_TALK_LAST
    bne SetError

    ;; TODO
    ;; Also: GE10 (D4040)
    ErrorByte:
    jsr GetByte
    sta DataByte
    bne ErrorReady

    ;; TODO
    ;; Also: GE15 (D4040)
    ErrorEnd:
    lda #<(ErrorBuffer - 1)
    jsr SetPointer
    lda #>ErrorBuffer
    sta BufferPositions + 1,x

    ;; TODO
    ;; Also: GE20 (D4040)
    ErrorReady:
    lda #CHANNEL_TALK

    ;; TODO
    ;; Also: GE30 (D4040)
    SetError:
    sta ChannelStatus + MESSAGE_CHANNEL
    lda DataByte
    sta ChannelByte + MESSAGE_CHANNEL
    rts
.endproc

;; TODO
;; Also: NXTBUF (D4040)
.proc FollowLink
    jsr GetActiveBuffer
    asl a
    tax
    lda #0
    sta BufferPositions,x
    lda (BufferPositions,x)
    beq Done
    dec BufferPositions,x
    jmp ReadByte

    ;; TODO
    ;; Also: NXTB1 (D4040)
    Done:
    rts
.endproc

.endscope

.scope Jobs continued

;; TODO
;; Also: DRTRD (D4040)
.proc ReadTrackSector
    lda #JOB_READ
    bne WriteTrackSector::Start
.endproc

;; TODO
;; Also: DRTWRT (D4040)
.proc WriteTrackSector
    lda #JOB_WRITE

    ;; TODO
    ;; Also: DRT (D4040)
    Start:
    ora DriveNumber
    sta JobCommand
    lda JobNumber
    jsr SetHeader::ForBuffer
    ldx JobNumber
    jmp Queue::Repeat
.endproc

.endscope

.scope Files continued

;; TODO
;; Also: OPNIRD (D4040)
.proc OpenInternalRead
    lda #INTERNAL_READ_SECONDARY
    sta SecondaryAddress
    lda #1
    sta FileType
    jsr OpenReadChannel
    lda #2
    jmp SetPointer
.endproc

;; TODO
;; Also: OPNIWR (D4040)
.proc OpenInternalWrite
    lda #INTERNAL_WRITE_SECONDARY
    sta SecondaryAddress
    jmp OpenWriteChannel
.endproc

.endscope

.scope Directory continued

;; TODO
;; Also: NXDRBK (D4040)
.proc NewBlock
    jsr Files::GetChannelBlock
    lda #1
    sta Temporary
    lda SectorInterleave
    pha
    lda #3
    sta SectorInterleave
    jsr Bam::AllocateNext::Search
    pla
    sta SectorInterleave
    lda #0
    jsr Files::SetPointer
    lda Track
    jsr Files::PutByte
    lda Sector
    jsr Files::PutByte
    jsr Files::WriteFileBlock
    jsr Jobs::Wait
    lda #0
    jsr Files::SetPointer

    ;; TODO
    ;; Also: NXDB1 (D4040)
    Clear:
    jsr Files::PutByte
    bne Clear
    jsr Files::PutByte
    lda #$FF
    jmp Files::PutByte
.endproc

.endscope

.scope Files continued

;; TODO
;; Also: SETPNT (D4040)
.proc SetPointer
    sta Temporary
    jsr GetActiveBuffer
    asl a
    tax
    lda BufferPositions + 1,x
    sta BufferPointer + 1
    lda Temporary
    sta BufferPositions,x
    sta BufferPointer
    rts
.endproc

;; TODO
;; Also: FREICH (D4040)
.proc FreeInternalChannels
    lda #INTERNAL_READ_SECONDARY
    sta SecondaryAddress
    jsr FreeChannel
    lda #INTERNAL_WRITE_SECONDARY
    sta SecondaryAddress
    jmp FreeChannel
.endproc

;; TODO
;; Also: GETPNT (D4040)
.proc GetPointer
    jsr GetActiveBuffer

    ;; TODO
    ;; Also: SETDIR (D4040)
    ;; Also: GP1 (D4040)
    OfBuffer:
    asl a
    tax
    lda BufferPositions + 1,x
    sta BufferPointer + 1
    lda BufferPositions,x
    sta BufferPointer
    rts
.endproc

;; TODO
;; Also: DRDBYT (D4040)
.proc PeekByte
    sta Temporary + 2
    jsr GetActiveBuffer
    tax
    lda BufferPages,x
    sta Temporary + 3
    ldy #0
    lda (Temporary + 2),y
    rts
.endproc

.endscope

;; TODO
;; Also: BUFIND (D4040)
BufferPages:
    .byte $11, $12, $13
    .byte $20, $21, $22, $23
    .byte $30, $31, $32, $33
    .byte $40, $41, $42, $43
.scope Jobs continued

;; TODO
;; Also: SETLJB (D4040)
.proc StartOnLastDrive
    lda LastJobs,x
    and #1
    ora JobCommand
.endproc

;; TODO
;; Also: SETJOB (D4040)
.proc Start
    pha
    stx JobNumber
    txa
    asl a
    asl a
    asl a
    tax
    lda JobHeaders + 3,x
    sta JobCommand
    lda JobHeaders + 2,x
    beq TrackSectorError
    cmp #TrackLimit
    bcs TrackSectorError
    tax
    pla
    pha
    and #$F0
    cmp #JOB_WRITE
    bne Queue
    pla
    pha
    lsr a
    bcs SecondDriveVersion
    lda Drive0Bam + 2
    bcc CheckVersion

    ;; TODO
    ;; Also: SJB2 (D4040)
    SecondDriveVersion:
    lda Drive1Bam + 2

    ;; TODO
    ;; Also: SJB3 (D4040)
    CheckVersion:
    beq CheckSector
    cmp FormatType
    bne VersionError

    ;; TODO
    ;; Also: SJB4 (D4040)
    CheckSector:
    txa
    jsr SectorsOnTrack
    cmp JobCommand
    beq TrackSectorError
    bcs Queue
.endproc

;; TODO
;; Also: TSERR (D4040)
.proc TrackSectorError
    jsr LoadTrackSector

    ;; TODO
    ;; Also: TSER1 (D4040)
    Report:
    lda #ERROR_ILLEGAL_TRACK_SECTOR
    jmp Errors::Abort
.endproc

;; TODO
;; Also: HED2TS (D4040)
.proc LoadTrackSector
    lda JobNumber
    asl a
    asl a
    asl a
    tax
    lda JobHeaders + 2,x
    sta Track
    lda JobHeaders + 3,x
    sta Sector
    rts
.endproc

;; TODO
;; Also: TSCHK (D4040)
.proc CheckTrackSector
    lda Track
    beq TrackSectorError::Report
    cmp #TrackLimit
    bcs TrackSectorError::Report
    jsr SectorsOnTrack
    cmp Sector
    beq TrackSectorError::Report
    bcc TrackSectorError::Report
    rts
.endproc

;; TODO
;; Also: VNERR (D4040)
.proc VersionError
    jsr LoadTrackSector
    lda #ERROR_DOS_VERSION
    jmp Errors::Abort
.endproc

;; TODO
;; Also: SJB1 (D4040)
.proc Queue
    ldx JobNumber
    lda Retries
    and #$1F
    sta ErrorCounts,x
    pla
    sta JobCommand
    sta JobQueue,x
    sta LastJobs,x
    rts

    ;; TODO
    ;; Also: DOIT (D4040)
    WithDrive:
    sta JobCommand

    ;; TODO
    ;; Also: DOIT2 (D4040)
    Repeat:
    lda JobCommand
    jsr Start
    jmp Wait
.endproc

.endscope

.scope Directory continued

;; TODO
;; Also: ADDFIL (D4040)
.proc AddEntry
    lda SecondaryAddress
    pha
    lda Channel
    pha
    lda Sector
    pha
    lda Track
    pha
    lda #INTERNAL_READ_SECONDARY
    sta SecondaryAddress
    jsr Files::GetChannelBlock
    lda FileType
    pha
    lda FileNameDrive
    and #1
    sta DriveNumber
    ldx JobNumber
    eor LastJobs,x
    lsr a
    bcc SameDrive
    ldx #1
    stx FreeEntryIndex
    jsr Search
    beq NewBlock
    bne WriteEntry

    ;; TODO
    ;; Also: AF08 (D4040)
    SameDrive:
    lda FreeEntrySector
    beq SearchOn
    cmp Sector
    beq WriteEntry
    sta Sector
    jsr Jobs::ReadTrackSector
    jmp WriteEntry

    ;; TODO
    ;; Also: AF10 (D4040)
    SearchOn:
    lda #1
    sta FreeEntryIndex
    jsr Search::Next
    bne WriteEntry

    ;; TODO
    ;; Also: AF15 (D4040)
    NewBlock:
    jsr Directory::NewBlock
    lda Sector
    sta FreeEntrySector
    lda #2
    sta FreeEntryIndex

    ;; TODO
    ;; Also: AF20 (D4040)
    WriteEntry:
    lda FreeEntryIndex
    jsr Files::SetPointer
    pla
    sta FileType
    cmp #TYPE_RELATIVE
    bne StoreType
    ora #$80

    ;; TODO
    ;; Also: AF25 (D4040)
    StoreType:
    jsr Files::PutByte
    pla
    sta FileNameTrack
    jsr Files::PutByte
    pla
    sta FileNameSector
    jsr Files::PutByte
    jsr Files::GetActiveBuffer
    tay
    lda FileNameStart
    tax
    lda #16
    jsr Commands::CopyName
    ldy #16
    lda #0

    ;; TODO
    ;; Also: AF30 (D4040)
    ClearRest:
    sta (BufferPointer),y
    iny
    cpy #27
    bcc ClearRest
    lda FileType
    cmp #TYPE_RELATIVE
    bne WriteBlock
    ldy #16
    lda SideSectorTrack
    sta (BufferPointer),y
    iny
    lda SideSectorSector
    sta (BufferPointer),y
    iny
    lda RecordSize
    sta (BufferPointer),y

    ;; TODO
    ;; Also: AF50 (D4040)
    WriteBlock:
    jsr Jobs::WriteTrackSector
    pla
    sta Channel
    tax
    pla
    sta SecondaryAddress
    lda FreeEntrySector
    and #$1F
    sta FileNameEntry
    lda FreeEntryIndex
    and #$E0
    ora FileNameEntry
    sta FileNameEntry
    sta ChannelEntry,x
    lda FileType
    asl a
    and #$1E
    ora DriveNumber
    sta FileNameDrive
    rts
.endproc

.endscope

.scope Files continued

;; TODO
;; Also: OPEN (D4040)
.proc Open
    lda SecondaryAddress
    sta SavedSecondary
    jsr Commands::Prepare
    stx CommandNumber
    ldx CommandBuffer
    lda SavedSecondary
    bne NotLastProgram
    cpx #'*'
    bne NotLastProgram
    lda LastProgramTrack
    beq NoLastProgram

    ;; TODO
    ;; Also: OP02 (D4040)
    TbdOp02:
    lsr a
    sta Track
    lda #0
    rol a
    sta DriveNumber
    ora #TYPE_PROGRAM + TYPE_PROGRAM
    sta FileNameDrive
    jsr TurnOnActivityLed
    lda LastProgramSector
    sta Sector
    jsr OpenReadChannel
    lda FileNameDrive

    ;; TODO
    ;; Also: ENDRD (D4040)
    SetType:
    ldx Channel
    sta ChannelFileType,y
    jmp Commands::Finish

    ;; TODO
    ;; Also: OP021 (D4040)
    NotLastProgram:
    cpx #'$'
    bne NotDirectory
    lda SavedSecondary
    bne DirectoryAsFile
    jmp LoadDirectory

    ;; TODO
    ;; Also: OP04 (D4040)
    DirectoryAsFile:
    jsr Commands::ParseDriveOnly
    lda #18
    sta Track
    lda #0
    sta Sector
    jsr OpenReadChannel
    lda DriveNumber
    ora #TYPE_SEQUENTIAL + TYPE_SEQUENTIAL
    jmp SetType

    ;; TODO
    ;; Also: OP041 (D4040)
    NotDirectory:
    cpx #'#'
    bne ParseName
    jmp OpenDirect

    ;; TODO
    ;; Also: OP0415 (D4040)
    NoLastProgram:
    lda #TYPE_PROGRAM + TYPE_PROGRAM
    sta MatchType
    lda #0
    sta DriveNumber
    sta LastDrive
    jsr Bam::InitializeDrive

    ;; TODO
    ;; Also: OP042 (D4040)
    ParseName:
    jsr Commands::FindColon
    bne HasColon
    ldx #0
    beq SetName

    ;; TODO
    ;; Also: OP049 (D4040)
    HasColon:
    txa
    beq BeforeColon

    ;; TODO
    ;; Also: OP05 (D4040)
    TbdOp05:
    lda #ERROR_SYNTAX
    jmp Commands::Fail

    ;; TODO
    ;; Also: OP10 (D4040)
    BeforeColon:
    dey
    beq SetName
    dey

    ;; TODO
    ;; Also: OP20 (D4040)
    SetName:
    sty FileNameStart
    lda #$8D
    jsr Commands::ScanFor
    inx
    stx SecondStreamEnd
    jsr Commands::SetFirstDrive
    jsr Directory::ChooseDrives
    jsr Directory::FindFile::First
    ldx #0
    stx RecordSize
    stx Mode
    stx FileType
    inx
    cpx FirstStreamEnd
    bcs SetMode
    jsr ParseTypeAndMode
    inx
    cpx FirstStreamEnd
    bcs SetMode
    cpy #TYPE_RELATIVE
    beq SetRecordSize
    jsr ParseTypeAndMode

    ;; TODO
    ;; Also: OP40 (D4040)
    SetMode:
    ldx SavedSecondary
    stx SecondaryAddress
    cpx #2
    bcs DefaultType
    stx Mode
    lda FileType
    bne ByMode
    lda #TYPE_PROGRAM
    sta FileType

    ;; TODO
    ;; Also: OP45 (D4040)
    DefaultType:
    lda FileType
    bne ByMode
    lda FileNameDrive
    and #TYPE_MASK
    lsr a
    sta FileType
    lda FileNameTrack
    and #$3F
    bne ByMode
    lda #TYPE_SEQUENTIAL
    sta FileType

    ;; TODO
    ;; Also: OP50 (D4040)
    ByMode:
    lda Mode
    cmp #MODE_WRITE
    beq ForWrite
    jmp ForRead

    ;; TODO
    ;; Also: OP60 (D4040)
    SetRecordSize:
    ldy FileNameStart,x
    lda CommandBuffer,y
    sta RecordSize
    lda FileNameTrack
    and #$3F
    bne SetMode
    lda #MODE_WRITE
    sta Mode
    bne SetMode

    ;; TODO
    ;; Also: OP75 (D4040)
    ForWrite:
    lda FileNameTrack
    and #$80
    tax
    bne Exists

    ;; TODO
    ;; Also: OP77 (D4040)
    TbdOp77:
    lda #$20
    bit FileNameDrive
    beq CheckExists
    jsr Directory::DeleteEntry
    jmp OpenWrite

    ;; TODO
    ;; Also: OP80 (D4040)
    CheckExists:
    lda FileNameTrack
    and #$3F
    bne Exists
    jmp OpenWrite

    ;; TODO
    ;; Also: OP81 (D4040)
    Exists:
    lda CommandBuffer
    cmp #'@'
    beq Replace
    txa
    bne PatternName
    lda #ERROR_FILE_EXISTS
    jmp Commands::Fail

    ;; TODO
    ;; Also: OP815 (D4040)
    PatternName:
    lda #ERROR_INVALID_NAME
    jmp Commands::Fail

    ;; TODO
    ;; Also: OP82 (D4040)
    Replace:
    lda FileNameDrive
    and #TYPE_MASK
    lsr a
    cmp FileType
    bne TypeMismatch
    cmp #TYPE_RELATIVE
    beq TypeMismatch
    jsr OpenWriteChannel
    lda Channel
    sta WriteChannel
    lda #INTERNAL_READ_SECONDARY
    sta SecondaryAddress
    jsr FindReadChannel
    lda EntryOffset
    jsr SetPointer
    ldy #0
    lda (BufferPointer),y
    ora #$20
    sta (BufferPointer),y
    ldy #26
    lda Track
    sta (BufferPointer),y
    iny
    lda Sector
    sta (BufferPointer),y
    lda FileNameEntry
    ldx WriteChannel
    sta ChannelEntry,x
    jsr GetChannelBlock
    jsr Jobs::WriteTrackSector
    jmp OpenWrite::Finish

    ;; TODO
    ;; Also: OP90 (D4040)
    ForRead:
    lda FileNameTrack
    and #$3F
    bne Found

    ;; TODO
    ;; Also: OP95 (D4040)
    TbdOp95:
    lda #ERROR_FILE_NOT_FOUND
    jmp Commands::Fail

    ;; TODO
    ;; Also: OP100 (D4040)
    Found:
    lda Mode
    cmp #MODE_MODIFY
    beq CheckType
    lda #$20
    bit FileNameDrive
    beq CheckType
    lda #ERROR_FILE_OPEN
    jmp Commands::Fail

    ;; TODO
    ;; Also: OP110 (D4040)
    CheckType:
    lda FileNameDrive
    lsr a
    and #$F
    cmp FileType
    beq TypeMatches

    ;; TODO
    ;; Also: OP115 (D4040)
    TypeMismatch:
    lda #ERROR_FILE_TYPE_MISMATCH
    jmp Commands::Fail

    ;; TODO
    ;; Also: OP120 (D4040)
    TypeMatches:
    ldy #0
    sty SecondStreamStart
    ldx Mode
    cpx #MODE_APPEND
    bne ReadIt
    cmp #TYPE_RELATIVE
    beq TypeMismatch
    lda (BufferPointer),y
    and #$4F
    sta (BufferPointer),y
    lda SecondaryAddress
    pha
    lda #INTERNAL_READ_SECONDARY
    sta SecondaryAddress
    jsr GetChannelBlock
    jsr Jobs::WriteTrackSector
    pla
    sta SecondaryAddress

    ;; TODO
    ;; Also: OP125 (D4040)
    ReadIt:
    jsr OpenRead
    lda Mode
    cmp #MODE_APPEND
    bne OpenWrite::Finish
    jsr Append
    jmp Commands::Finish
.endproc

;; TODO
;; Also: OPREAD (D4040)
.proc OpenRead
    ldy #19
    lda (BufferPointer),y
    sta SideSectorTrack
    iny
    lda (BufferPointer),y
    sta SideSectorSector
    iny
    lda (BufferPointer),y
    ldx RecordSize
    sta RecordSize
    txa
    beq OpenChannel
    cmp RecordSize
    beq OpenChannel
    lda #ERROR_RECORD_NOT_PRESENT
    jsr Commands::Fail

    ;; TODO
    ;; Also: OP130 (D4040)
    OpenChannel:
    ldx SecondStreamStart
    lda FileNameTrack,x
    and #$3F
    sta Track
    lda FileNameSector,x
    sta Sector
    jsr OpenReadChannel
    ldy Channel
    ldx SecondStreamStart
    lda FileNameEntry,x
    sta ChannelEntry,y
    rts
.endproc

;; TODO
;; Also: OPWRIT (D4040)
.proc OpenWrite
    lda FileNameDrive
    and #1
    sta DriveNumber
    jsr OpenWriteChannel
    jsr Directory::AddEntry

    ;; TODO
    ;; Also: OPFIN (D4040)
    Finish:
    lda SecondaryAddress
    cmp #2
    bcs Done
    jsr GetBufferBlock
    lda Track
    asl a
    ora DriveNumber
    sta LastProgramTrack
    lda Sector
    sta LastProgramSector

    ;; TODO
    ;; Also: OPF1 (D4040)
    Done:
    jmp Commands::Finish
.endproc

;; TODO
;; Also: CKTM (D4040)
.proc ParseTypeAndMode
    ldy FileNameStart,x
    lda CommandBuffer,y
    ldy #MODE_COUNT

    ;; TODO
    ;; Also: CKM1 (D4040)
    Mode:
    dey
    bmi NoMode
    cmp FileModes,y
    bne Mode
    sty Files::Mode

    ;; TODO
    ;; Also: CKM2 (D4040)
    NoMode:
    ldy #TYPE_COUNT

    ;; TODO
    ;; Also: CKT1 (D4040)
    Type:
    dey
    bmi Done
    cmp OpenTypeLetters,y
    bne Type
    sty FileType

    ;; TODO
    ;; Also: CKT2 (D4040)
    Done:
    rts
.endproc

;; TODO
;; Also: APPEND (D4040)
.proc Append
    jsr Commands::GetInternalByte::AnyChannel
    lda #RELATIVE_LAST_RECORD
    jsr TestFlag
    beq Append
    jsr ReadLink
    ldx Sector
    inx
    txa
    bne SetEnd
    jsr WriteByte::NextBlock
    lda #2

    ;; TODO
    ;; Also: AP30 (D4040)
    SetEnd:
    jsr SetPointer
    ldx Channel
    lda #CHANNEL_LISTEN
    sta ChannelStatus,x
    lda #$80
    ora Channel
    ldx SecondaryAddress
    sta SecondaryChannels,x
    rts
.endproc

;; TODO
;; Also: LOADIR (D4040)
.proc LoadDirectory
    lda #Commands::LOAD_STRUCTURE
    sta CommandNumber
    ldx CommandLength
    dex
    bne TbdLd01
    lda #'*'
    sta CommandBuffer
    lda #$80
    sta FileNameTrack
    ora LastDrive
    sta FileNameDrive
    inc FirstStreamEnd
    inc SecondStreamEnd
    bne Search

    ;; TODO
    ;; Also: LD01 (D4040)
    TbdLd01:
    dex
    bne ByName
    lda CommandBuffer + 1
    jsr Commands::DriveDigit
    bmi ByName

    ;; TODO
    ;; Also: LD02 (D4040)
    AllFiles:
    and #1
    sta FileNameDrive
    sta DriveNumber
    jsr Bam::InitializeDrive
    inc FirstStreamEnd
    inc SecondStreamEnd
    inc FileNameStart
    lda #$80
    sta FileNameTrack
    lda #'*'
    sta CommandBuffer + 1
    bne Search

    ;; TODO
    ;; Also: LD03 (D4040)
    ByName:
    jsr Commands::FindColon
    bne SetName
    jsr Commands::Prepare::ClearTables
    ldy #3

    ;; TODO
    ;; Also: LD05 (D4040)
    SetName:
    dey
    dey
    sty FileNameStart
    jsr Commands::ParseNames::Equals
    jsr Commands::TakeType
    jsr Commands::SetDrives

    ;; TODO
    ;; Also: LD10 (D4040)
    Search:
    jsr Directory::ChooseDrives
    jsr Directory::HeaderLine
    jsr Directory::FindFile::First

    ;; TODO
    ;; Also: LD20 (D4040)
    TbdLd20:
    jsr Directory::StartListing
    jsr GetByte
    ldx Channel
    sta ChannelByte,x
    lda DriveNumber
    sta LastDrive
    ora #4
    sta ChannelFileType,x
    lda #0
    sta BufferPositions + COMMAND_BUFFER_SLOT
    rts
.endproc

;; TODO
;; Also: CLOSE (D4040)
.proc Close
    lda SecondaryAddress
    bne NotLoad
    lda #0
    sta ListingActive
    jsr FreeChannel

    ;; TODO
    ;; Also: CLS05 (D4040)
    FreeInternal:
    jmp FreeInternalChannels

    ;; TODO
    ;; Also: CLS10 (D4040)
    NotLoad:
    cmp #$F
    beq CommandChannel
    jsr CloseChannel
    lda SecondaryAddress
    cmp #2
    bcc FreeInternal
    jmp Commands::Finish

    ;; TODO
    ;; Also: CLSALL (D4040)
    CommandChannel:
    lda #14
    sta SecondaryAddress

    ;; TODO
    ;; Also: CLS20 (D4040)
    Next:
    jsr CloseChannel
    dec SecondaryAddress
    bpl Next
    jmp Commands::Finish
.endproc

;; TODO
;; Also: CLSCHN (D4040)
.proc CloseChannel
    ldx SecondaryAddress
    lda SecondaryChannels,x
    cmp #$FF
    bne Open
    rts

    ;; TODO
    ;; Also: CLSC28 (D4040)
    Open:
    and #$F
    sta Channel
    jsr ChannelType
    cmp #TYPE_DIRECT
    beq WriteBam
    cmp #TYPE_RELATIVE
    beq RelativeFile
    jsr FindWriteChannel
    bcs Free
    jsr CloseWrite
    jsr Directory::CloseEntry

    ;; TODO
    ;; Also: CLSC30 (D4040)
    WriteBam:
    jsr Bam::WriteForChannel

    ;; TODO
    ;; Also: CLSC31 (D4040)
    Free:
    jmp FreeChannel

    ;; TODO
    ;; Also: CLSREL (D4040)
    RelativeFile:
    jsr Flush
    jsr SwapBuffers
    jsr Relative::SeekEnd
    ldx SideSectorNumber
    stx Temporary4
    inc Temporary4
    lda #0
    sta Temporary1
    sta Temporary2
    lda SideSectorIndex
    sec
    sbc #SIDE_SECTOR_POINTERS - 2
    sta Temporary3
    jsr Relative::CountBlocks::Start
    ldx Channel
    lda Temporary1
    sta ChannelBlocks,x
    lda Temporary2
    sta ChannelBlocksHigh,x
    jsr Directory::CloseEntry
    jmp FreeChannel
.endproc

;; TODO
;; Also: CLSWRT (D4040)
.proc CloseWrite
    ldx Channel
    lda ChannelBlocks,x
    ora ChannelBlocksHigh,x
    bne NotEmpty
    jsr GetPointer
    cmp #2
    bne NotEmpty
    lda #CARRIAGE_RETURN
    jsr PutByte

    ;; TODO
    ;; Also: CLSW10 (D4040)
    NotEmpty:
    jsr GetPointer
    cmp #2
    bne SetLast
    jsr SwapBuffers
    ldx Channel
    lda ChannelBlocks,x
    bne CountDown
    dec ChannelBlocksHigh,x

    ;; TODO
    ;; Also: CLSW15 (D4040)
    CountDown:
    dec ChannelBlocks,x
    lda #0

    ;; TODO
    ;; Also: CLSW20 (D4040)
    SetLast:
    sec
    sbc #1
    pha
    lda #0
    jsr SetPointer
    jsr PutByte
    pla
    jsr PutByte
    jsr WriteFileBlock
    jsr Jobs::Wait
    jmp SwapBuffers
.endproc

.endscope

.scope Bam continued

;; TODO
;; Also: MAPOUT (D4040)
.proc WriteForChannel
    jsr Files::GetActiveBuffer
    tax
    lda LastJobs,x

    ;; TODO
    ;; Also: MO10 (D4040)
    TbdMo10:
    and #1
    pha
    tax
    lda #0
    sta Sector
    lda BamPages,x
    sta Temporary + 5
    lda #0
    sta Temporary + 4
    lda #1
    sta Track

    ;; TODO
    ;; Also: MAPCHK (D4040)
    TbdMapchk:
    lda Track
    asl a
    asl a
    tay
    lda (Temporary + 4),y
    sta Temporary + 3
    iny
    lda (Temporary + 4),y
    sta Temporary
    iny
    lda (Temporary + 4),y
    sta Temporary + 1
    iny
    lda (Temporary + 4),y
    sta Temporary + 2
    jsr CheckTrackCount
    inc Track
    lda Track
    cmp #TrackLimit
    bne TbdMapchk
    lda #18
    sta Track
    pla
    tay
    clc
    adc #BAM_BUFFER
    tax
    tya
    ora #JOB_WRITE
    jmp Jobs::Queue::WithDrive
.endproc

.endscope

.scope Directory continued

;; TODO
;; Also: CLSDIR (D4040)
.proc CloseEntry
    ldx Channel
    stx WriteChannel
    lda SecondaryAddress
    pha
    lda ChannelEntry,x
    pha
    and #$1F
    sta Sector
    pla
    and #$E0
    ora #2
    sta EntryOffset
    lda ChannelFileType,x
    and #1
    sta DriveNumber
    lda #18
    sta Track
    jsr Files::GetActiveBuffer
    pha
    sta JobNumber
    jsr Jobs::ReadTrackSector
    ldy #0
    lda BufferPages,x
    sta Work0 + 1
    lda EntryOffset
    sta Work0
    lda (Work0),y
    and #$20
    beq NotReplace
    jsr Files::ChannelType
    beq SetBlocks
    lda (Work0),y
    and #$8F
    sta (Work0),y
    iny
    lda (Work0),y
    sta Track
    sty Temporary + 2
    ldy #27
    lda (Work0),y
    pha
    dey
    lda (Work0),y
    bne Swap
    sta Track
    pla
    sta Sector
    lda #$67
    jsr Errors::Abort

    ;; TODO
    ;; Also: CLSD4 (D4040)
    Swap:
    pha
    lda #0
    sta (Work0),y
    iny
    sta (Work0),y
    pla
    ldy Temporary + 2
    sta (Work0),y
    iny
    lda (Work0),y
    sta Sector
    pla
    sta (Work0),y
    jsr Bam::FreeChain
    jmp SetBlocks

    ;; TODO
    ;; Also: CLSD5 (D4040)
    NotReplace:
    lda (Work0),y
    and #$F
    ora #$80
    sta (Work0),y

    ;; TODO
    ;; Also: CLSD6 (D4040)
    SetBlocks:
    ldx WriteChannel
    ldy #28
    lda ChannelBlocks,x
    sta (Work0),y
    iny
    lda ChannelBlocksHigh,x
    sta (Work0),y
    pla
    tax
    lda #JOB_WRITE
    ora DriveNumber
    jsr Jobs::Queue::WithDrive
    pla
    sta SecondaryAddress
    jmp Files::FindWriteChannel
.endproc

.endscope

.scope Files continued

;; TODO
;; Also: OPNRCH (D4040)
.proc OpenReadChannel
    lda #2
    jsr GetReadChannel
    jsr SetDriveOfBuffers
    lda FileType
    pha
    asl a
    ora DriveNumber
    sta ChannelFileType,x
    jsr StartDoubleRead
    ldx Channel
    lda Track
    bne NotLast
    lda Sector
    sta ChannelLastByte,x

    ;; TODO
    ;; Also: OR10 (D4040)
    NotLast:
    pla
    cmp #TYPE_RELATIVE
    bne Sequential
    ldy SecondaryAddress
    lda SecondaryChannels,y
    ora #$40
    sta SecondaryChannels,y
    lda RecordSize
    sta ChannelRecordSize,x
    jsr GetBuffer
    bpl SideSector
    jmp GetReadChannel::NoBuffer

    ;; TODO
    ;; Also: OR20 (D4040)
    SideSector:
    ldx Channel
    sta ChannelSideSector,x
    ldy SideSectorTrack
    sty Track
    ldy SideSectorSector
    sty Sector
    jsr Jobs::SetHeader::ForBuffer
    jsr Relative::ReadSideSector
    jsr Jobs::Wait

    ;; TODO
    ;; Also: OROW (D4040)
    FirstRecord:
    ldx Channel
    lda #2
    sta ChannelNextRecord,x
    lda #0
    jsr SetPointer
    jsr Relative::ReadByte::LoadNextRecord
    jmp GetBufferBlock

    ;; TODO
    ;; Also: OR30 (D4040)
    Sequential:
    jsr ReadByte
    ldx Channel
    sta ChannelByte,x
    lda #CHANNEL_TALK
    sta ChannelStatus,x
    rts
.endproc

;; TODO
;; Also: INTPNT (D4040)
.proc SetDriveOfBuffers
    ldx Channel
    lda DriveNumber
    ldy ChannelBuffer,x
    sta LastJobs,y
    ldy ChannelSecondBuffer,x
    sta LastJobs,y
    sta JobQueue,y
    lda ChannelBuffer,x
    asl a
    tay
    lda #2
    sta BufferPositions,y
    lda ChannelSecondBuffer,x
    ora #$80
    sta ChannelSecondBuffer,x
    asl a
    tay
    lda #2
    sta BufferPositions,y
    lda #0
    sta ChannelBlocks,x
    sta ChannelBlocksHigh,x
    lda #0
    sta ChannelLastByte,x
    rts
.endproc

;; TODO
;; Also: OPNWCH (D4040)
.proc OpenWriteChannel
    jsr Bam::AllocateFirst
    lda #2
    jsr GetWriteChannel
    jsr Jobs::SetHeader
    jsr SetDriveOfBuffers
    ldx Channel
    lda FileType
    pha
    asl a
    ora DriveNumber
    sta ChannelFileType,x
    pla
    cmp #TYPE_RELATIVE
    beq RelativeFile
    lda #CHANNEL_LISTEN
    sta ChannelStatus,x
    rts

    ;; TODO
    ;; Also: OW10 (D4040)
    RelativeFile:
    ldy SecondaryAddress
    lda SecondaryChannels,y
    and #$3F
    ora #$40
    sta SecondaryChannels,y
    lda RecordSize
    sta ChannelRecordSize,x
    jsr GetBuffer
    bpl SideSector
    jmp GetReadChannel::NoBuffer

    ;; TODO
    ;; Also: OW20 (D4040)
    SideSector:
    ldx Channel
    sta ChannelSideSector,x
    jsr Relative::ClearBuffer
    jsr Bam::AllocateNext
    lda Track
    sta SideSectorTrack
    lda Sector
    sta SideSectorSector
    ldx Channel
    lda ChannelSideSector,x
    jsr Jobs::SetHeader::ForBuffer
    lda #0
    jsr Relative::SetSideSectorPointer
    lda #0
    jsr Relative::PutSideSectorByte
    lda #SIDE_SECTOR_POINTERS + 1
    jsr Relative::PutSideSectorByte
    lda #0
    jsr Relative::PutSideSectorByte
    lda RecordSize
    jsr Relative::PutSideSectorByte
    lda Track
    jsr Relative::PutSideSectorByte
    lda Sector
    jsr Relative::PutSideSectorByte
    lda #SIDE_SECTOR_POINTERS
    jsr Relative::SetSideSectorPointer
    jsr GetBufferBlock
    lda Track
    jsr Relative::PutSideSectorByte
    lda Sector
    jsr Relative::PutSideSectorByte
    jsr Relative::WriteSideSector
    jsr Jobs::Wait
    lda #2
    jsr SetPointer
    ldx Channel
    sec
    lda #0
    sbc ChannelRecordSize,x
    sta ChannelNextRecord,x
    jsr Relative::FillEmptyRecords
    jsr Relative::EndLink
    jsr WriteBuffer
    jsr Jobs::Wait
    .if REVISION = 2
    jsr Bam::WriteForChannel
    .endif
    jmp OpenReadChannel::FirstRecord
.endproc

.endscope

.scope Relative continued

;; TODO
;; Also: PUTSS (D4040)
.proc PutSideSectorByte
    pha
    ldx Channel
    lda ChannelSideSector,x
    jmp Files::PutByte::IntoBuffer
.endproc

.endscope

.scope Files continued

;; TODO
;; Also: SCFLG (D4040)
.proc SetOrClearFlag
    bcc ClearFlag
.endproc

;; TODO
;; Also: SETFLG (D4040)
.proc SetFlag
    ldx Channel
    ora ChannelFileType,x
    bne ClearFlag::Store
.endproc

;; TODO
;; Also: CLRFLG (D4040)
.proc ClearFlag
    ldx Channel
    eor #$FF
    and ChannelFileType,x

    ;; TODO
    ;; Also: CLRF10 (D4040)
    Store:
    sta ChannelFileType,x
    rts
.endproc

;; TODO
;; Also: TSTFLG (D4040)
.proc TestFlag
    ldx Channel
    and ChannelFileType,x
    rts
.endproc

;; TODO
;; Also: TSTWRT (D4040)
.proc TestWriteJob
    jsr GetActiveBuffer
    tax
    lda LastJobs,x
    and #$F0
    cmp #$90
    rts
.endproc

;; TODO
;; Also: TSTCHN (D4040)
.proc TestEntryOpen
    ldx #0

    ;; TODO
    ;; Also: TSTC20 (D4040)
    Next:
    stx Temporary + 2
    lda SecondaryChannels,x
    cmp #$FF
    bne Compare

    ;; TODO
    ;; Also: TSTC30 (D4040)
    Skip:
    ldx Temporary + 2
    inx
    cpx #LAST_SECONDARY - 2
    bcc Next

    ;; TODO
    ;; Also: TSTRTS (D4040)
    TbdTstrts:
    rts

    ;; TODO
    ;; Also: TSTC40 (D4040)
    Compare:
    stx Temporary + 2
    and #$3F
    tay
    lda ChannelFileType,y
    and #1
    sta Temporary + 1
    ldx EntryFound
    lda FileNameDrive,x
    and #1
    cmp Temporary + 1
    bne Skip
    lda ChannelEntry,y
    cmp FileNameEntry,x
    bne Skip
    clc
    rts
.endproc

;; TODO
;; Also: SCRUB (D4040)
.proc Flush
    jsr GetActiveBufferState
    bvc Clean
    jsr WriteBuffer
    jsr Jobs::Wait

    ;; TODO
    ;; Also: SCR1 (D4040)
    Clean:
    rts
.endproc

.endscope

.scope Relative continued

;; TODO
;; Also: SETLNK (D4040)
.proc SetLink
    jsr PointAtBuffer
    lda Track
    sta (BufferPointer),y
    iny
    lda Sector
    sta (BufferPointer),y
    jmp MarkDirty
.endproc

;; TODO
;; Also: GETLNK (D4040)
.proc GetLink
    jsr PointAtBuffer
    lda (BufferPointer),y
    sta Track
    iny
    lda (BufferPointer),y
    sta Sector
    rts
.endproc

;; TODO
;; Also: NULLNK (D4040)
.proc EndLink
    jsr PointAtBuffer
    lda #0
    sta (BufferPointer),y
    iny
    ldx Channel
    lda ChannelNextRecord,x
    tax
    dex
    txa
    sta (BufferPointer),y
    rts
.endproc

;; TODO
;; Also: SET00 (D4040)
.proc PointAtBuffer
    jsr Files::GetActiveBuffer
    asl a
    tax
    lda BufferPositions + 1,x
    sta BufferPointer + 1
    lda #0
    sta BufferPointer
    ldy #0
    rts
.endproc

.endscope

.scope Files continued

;; TODO
;; Also: CURBLK (D4040)
.proc GetChannelBlock
    jsr FindReadChannel
.endproc

;; TODO
;; Also: GETHDR (D4040)
.proc GetBufferBlock
    jsr GetActiveBuffer
    sta JobNumber
    asl a
    asl a
    asl a
    tay
    lda JobHeaders + 2,y
    sta Track
    lda JobHeaders + 3,y
    sta Sector
    rts
.endproc

;; TODO
;; Also: WRTAB (D4040)
.proc WriteBlock
    lda #JOB_WRITE
    sta JobCommand
    bne StartBlockJob
.endproc

;; TODO
;; Also: RDAB (D4040)
.proc ReadBlock
    lda #JOB_READ
    sta JobCommand
    bne StartBlockJob
.endproc

;; TODO
;; Also: WRTOUT (D4040)
.proc WriteBuffer
    lda #JOB_WRITE
    sta JobCommand
    bne StartBlockJob::ClearDirty

    ;; TODO
    ;; Also: RDIN (D4040)
    TbdRdin:
    lda #JOB_READ
    sta JobCommand
    bne StartBlockJob::ClearDirty
.endproc

.endscope

.scope Relative continued

;; TODO
;; Also: WRTSS (D4040)
.proc WriteSideSector
    lda #JOB_WRITE
    sta JobCommand
    bne ReadSideSector::SetCommand
.endproc

;; TODO
;; Also: RDSS (D4040)
.proc ReadSideSector
    lda #JOB_READ

    ;; TODO
    ;; Also: RDS5 (D4040)
    SetCommand:
    sta JobCommand
    ldx Channel
    lda ChannelSideSector,x
    tax
    bpl Files::StartBlockJob::Start
.endproc

.endscope

.scope Files continued

;; TODO
;; Also: SJ10 (D4040)
.proc StartBlockJob
    jsr Jobs::SetHeader
    jsr GetActiveBuffer
    tax
    lda DriveNumber
    sta LastJobs,x

    ;; TODO
    ;; Also: SJ20 (D4040)
    ClearDirty:
    jsr MarkClean
    jsr GetActiveBuffer
    tax

    ;; TODO
    ;; Also: SJ30 (D4040)
    Start:
    jmp Jobs::StartOnLastDrive
.endproc

;; TODO
;; Also: RDLNK (D4040)
.proc ReadLink
    lda #0
    jsr SetPointer
    jsr GetByte
    sta Track
    jsr GetByte
    sta Sector
    rts
.endproc

.endscope

.scope Relative continued

;; TODO
;; Also: B0TOB0 (D4040)
.proc CopyBuffer
    pha
    lda #0
    sta Temporary
    sta Temporary + 2
    lda BufferPages,y
    sta Temporary + 1
    lda BufferPages,x
    sta Temporary + 3
    pla
    tay
    dey

    ;; TODO
    ;; Also: B02 (D4040)
    NextByte:
    lda (Temporary),y
    sta (Temporary + 2),y
    dey
    bpl NextByte
    rts
.endproc

;; TODO
;; Also: CLRBUF (D4040)
.proc ClearBuffer
    tay
    lda BufferPages,y
    sta Temporary + 1
    lda #0
    sta Temporary
    tay

    ;; TODO
    ;; Also: CB10 (D4040)
    NextByte:
    sta (Temporary),y
    iny
    bne NextByte
    rts
.endproc

;; TODO
;; Also: SSSET (D4040)
.proc GetSideSectorNumber
    lda #0
    jsr PointAtSideSector
    ldy #2
    lda (BufferPointer),y
    rts
.endproc

;; TODO
;; Also: SSDIR (D4040)
.proc PointAtSideSector
    sta BufferPointer
    ldx Channel
    lda ChannelSideSector,x
    tax
    lda BufferPages,x
    sta BufferPointer + 1
    rts
.endproc

;; TODO
;; Also: SETSSP (D4040)
.proc SetSideSectorPointer
    pha
    jsr PointAtSideSector
    pha
    txa
    asl a
    tax
    pla
    sta BufferPositions + 1,x
    pla
    sta BufferPositions,x
    rts
.endproc

;; TODO
;; Also: SSPOS (D4040)
.proc PositionSideSector
    jsr TestSideSector
    bmi OutOfRange
    bvc InRange
    ldx Channel
    lda ChannelSideSector,x
    jsr ReadLinkedSideSector
    jsr TestSideSector
    bpl InRange

    ;; TODO
    ;; Also: SSP10 (D4040)
    OutOfRange:
    jsr SeekEnd
    bit BitOverflow
    rts

    ;; TODO
    ;; Also: SSP20 (D4040)
    InRange:
    lda SideSectorIndex
    jsr SetSideSectorPointer
    bit BitNeither
    rts
.endproc

;; TODO
;; Also: IBRD (D4040)
.proc ReadLinkedSideSector
    sta JobNumber
    lda #JOB_READ
    bne StartJob

    ;; TODO
    ;; Also: IBWT (D4040)
    TbdIbwt:
    sta JobNumber
    lda #JOB_WRITE

    ;; TODO
    ;; Also: IBOP (D4040)
    StartJob:
    pha
    lda ChannelFileType,x
    and #1
    sta DriveNumber
    pla
    ora DriveNumber
    sta JobCommand
    lda (BufferPointer),y
    sta Track
    iny
    lda (BufferPointer),y
    sta Sector
    lda JobNumber
    jsr Jobs::SetHeader::ForBuffer
    ldx JobNumber
    jmp Jobs::Queue::Repeat
.endproc

;; TODO
;; Also: GSSPNT (D4040)
.proc GetSideSectorPointer
    ldx Channel
    lda ChannelSideSector,x
    jmp Files::GetPointer::OfBuffer
.endproc

;; TODO
;; Also: SCAL1 (D4040)
.proc CountBlocks
    lda #POINTERS_PER_SIDE_SECTOR
    jsr AddToCount

    ;; TODO
    ;; Also: SSCALC (D4040)
    Start:
    dex
    bpl CountBlocks
    lda Temporary3
    lsr a
    jsr AddToCount
    lda Temporary4
.endproc

;; TODO
;; Also: ADDT12 (D4040)
.proc AddToCount
    clc
    adc Temporary1
    sta Temporary1
    bcc Done
    inc Temporary2

    ;; TODO
    ;; Also: ADDRTS (D4040)
    Done:
    rts
.endproc

;; TODO
;; Also: SSTEST (D4040)
.proc TestSideSector
    jsr GetSideSectorNumber
    cmp SideSectorNumber
    bne NotLoaded
    ldy SideSectorIndex
    lda (BufferPointer),y
    beq PastEnd
    bit BitNeither
    rts

    ;; TODO
    ;; Also: ST10 (D4040)
    PastEnd:
    bit BitNegative
    rts

    ;; TODO
    ;; Also: ST20 (D4040)
    NotLoaded:
    lda SideSectorNumber
    cmp #SIDE_SECTOR_COUNT
    bcs NoSuchSideSector
    asl a
    tay
    lda #4
    sta BufferPointer
    lda (BufferPointer),y
    bne Exists

    ;; TODO
    ;; Also: ST30 (D4040)
    NoSuchSideSector:
    bit BitBoth
    rts

    ;; TODO
    ;; Also: ST40 (D4040)
    Exists:
    bit BitOverflow
    rts
.endproc

.endscope

.scope Files continued

;; TODO
;; Also: GETACT (D4040)
.proc GetActiveBuffer
    ldx Channel
    lda ChannelBuffer,x
    bpl StripDirty
    lda ChannelSecondBuffer,x

    ;; TODO
    ;; Also: GA1 (D4040)
    StripDirty:
    and #$BF
    rts
.endproc

;; TODO
;; Also: GAFLGS (D4040)
.proc GetActiveBufferState
    ldx Channel

    ;; TODO
    ;; Also: GA2 (D4040)
    TbdGa2:
    stx ActiveBufferSlot
    lda ChannelBuffer,x
    bpl TestFlags
    txa
    clc
    adc #CHANNEL_COUNT
    sta ActiveBufferSlot
    lda ChannelSecondBuffer,x

    ;; TODO
    ;; Also: GA3 (D4040)
    TestFlags:
    sta Temporary1
    and #$1F
    bit Temporary1
    rts
.endproc

.endscope

