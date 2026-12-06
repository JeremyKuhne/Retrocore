; retrocore: style=strict
; COMMODORE 4040 DOS: FILES

.scope Relative continued

;; TODO FNDREL
;; Also: FNDREL (D4040)
.proc FindRecord
    jsr FindOffset ; result=rn*rs+rp
    jsr DivideBy254 ; divide by 254
    lda Accumulator + 1 ; save remainder
    sta BlockOffset
    jsr DivideBy120 ; divide by 120
    inc BlockOffset
    inc BlockOffset
    lda Product ; save quotient
    sta SideSectorNumber
    lda Accumulator + 1 ; save remainder
    asl a ; calc index into ss
    clc
    adc #16 ; skip link table
    sta SideSectorIndex
    rts
.endproc

;; TODO MULPLY
;; Also: MULPLY (D4040)
.proc FindOffset
    jsr ClearProduct ; result=0
    sta Accumulator + 3 ; a=0
    ldx Channel ; get index
    lda ChannelRecord,x
    sta Accumulator + 1
    lda ChannelRecordHigh,x
    sta Accumulator + 2
    bne CountFromZero ; adjust for rec #1 &...
    lda Accumulator + 1 ; ...#0 = 1st rec
    beq Multiply

    ;; TODO MUL25
    ;; Also: MUL25 (D4040)
    CountFromZero:
    lda Accumulator + 1
    sec
    sbc #1
    sta Accumulator + 1
    bcs Multiply
    dec Accumulator + 2

    ;; TODO MUL50
    ;; Also: MUL50 (D4040)
    Multiply:
    lda ChannelRecordSize,x ; copy recsiz
    sta Temporary

    ;; TODO MUL100
    ;; Also: MUL100 (D4040)
    NextBit:
    lsr Temporary ; do an add ?
    bcc Double ; no
    jsr AddToProduct ; result=result+accum+1,2,3

    ;; TODO MUL200
    ;; Also: MUL200 (D4040)
    Double:
    jsr Relative::Double ; 2*(accum+1,2,3)
    lda Temporary ; done ?
    bne NextBit ; no
    lda RecordOffset ; add in last bit
    clc
    adc Product
    sta Product
    bcc Done ; skip no carry
    inc Product + 1
    bne Done
    inc Product + 2

    ;; TODO MUL400
    ;; Also: MUL400 (D4040)
    Done:
    rts
.endproc

;; TODO DIV254
;; Also: DIV254 (D4040)
.proc DivideBy254
    lda #254 ; divide by 254
    .byte $2C ; skip two bytes
.endproc

;; TODO DIV120
;; Also: DIV120 (D4040)
.proc DivideBy120
    lda #120 ; divide by 120
    sta Temporary ; save divisor
    ldx #3 ; swap accum+1,2,3 with

    ;; TODO DIV100
    ;; Also: DIV100 (D4040)
    Swap:
    lda Accumulator,x ; result,1,2
    pha
    lda Product - 1,x
    sta Accumulator,x
    pla
    sta Product - 1,x
    dex
    bne Swap
    jsr ClearProduct ; result=0

    ;; TODO DIV150
    ;; Also: DIV150 (D4040)
    NextStep:
    ldx #0

    ;; TODO DIV200
    ;; Also: DIV200 (D4040)
    ShiftDown:
    lda Accumulator + 1,x ; divide by 256
    sta Accumulator,x
    inx
    cpx #4 ; done ?
    bcc ShiftDown ; no
    lda #0 ; zero hi byte
    sta Accumulator + 3
    bit Temporary ; a div120 ?
    bmi AddQuotient ; no
    asl Accumulator ; only divide by 128
    php ; save carry
    lsr Accumulator ; normalize
    plp ; restore carry
    jsr RotateLeft ; 2*(x/256)=x/128

    ;; TODO DIV300
    ;; Also: DIV300 (D4040)
    AddQuotient:
    jsr AddToProduct ; total a quotient
    jsr Double ; a=2*a
    bit Temporary ; a div120 ?
    bmi AddRemainder ; no
    jsr Quadruple ; a=4*(2*a)=8*a

    ;; TODO DIV400
    ;; Also: DIV400 (D4040)
    AddRemainder:
    lda Accumulator ; add in remainder
    clc
    adc Accumulator + 1
    sta Accumulator + 1
    bcc TestSize
    inc Accumulator + 2
    bne TestSize
    inc Accumulator + 3

    ;; TODO DIV500
    ;; Also: DIV500 (D4040)
    TestSize:
    lda Accumulator + 3 ; test < 256
    ora Accumulator + 2
    bne NextStep ; crunch some more
    lda Accumulator + 1 ; is remainder < divisor
    sec
    sbc Temporary
    bcc Done ; yes
    inc Product ; no - fix result
    bne SetRemainder
    inc Product + 1
    bne SetRemainder
    inc Product + 2

    ;; TODO DIV600
    ;; Also: DIV600 (D4040)
    SetRemainder:
    sta Accumulator + 1 ; new remainder

    ;; TODO DIV700
    ;; Also: DIV700 (D4040)
    Done:
    rts
.endproc

;; TODO ZERRES
;; Also: ZERRES (D4040)
.proc ClearProduct
    lda #0
    sta Product
    sta Product + 1
    sta Product + 2
    rts
.endproc

;; TODO ACCX4
;; Also: ACCX4 (D4040)
.proc Quadruple
    jsr Double
.endproc

;; TODO ACCX2
;; Also: ACCX2 (D4040)
.proc Double
    clc
.endproc

;; TODO ACC200
;; Also: ACC200 (D4040)
.proc RotateLeft
    rol Accumulator + 1
    rol Accumulator + 2
    rol Accumulator + 3
    rts
.endproc

;; TODO ADDRES
;; Also: ADDRES (D4040)
.proc AddToProduct
    clc
    ldx #$FD

    ;; TODO ADD100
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

;; TODO USEDTS
;; Also: USEDTS (D4040)
.proc MarkUsed
    jsr FindBit ; calc in dex into bam
    beq Done ; used, no action
    lda (BamPointer),y ; get bits
    eor BitMasks,x ; mark sec used
    sta (BamPointer),y
    ldy Temporary ; in dex to free sec cnt
    lda (BamPointer),y ; get count
    sbc #0 ; dec one (c=0)
    sta (BamPointer),y ; save it

    ;; TODO USERTS
    ;; Also: USERTS (D4040)
    Done:
    rts
.endproc

;; TODO FREUSE
;; Also: FREUSE (D4040)
.proc FindBit
    lda Track ; a=track*4
    asl a
    asl a ; 4 bytes in bam per track
    sta Temporary ; save index
    lda Sector ; a=sector/8
    lsr a
    lsr a
    lsr a ; for which of three bytes
    sec
    adc Temporary ; calc index
    tay
    lda Sector ; bit in that byte
    and #7
    tax
    lda (BamPointer),y ; get the byte
    and BitMasks,x ; test it
    rts ; z=1=used,z=0=free
.endproc

.endscope

;; TODO BMASK
;; Also: BMASK (D4040)
BitMasks:
    .byte 1, 2, 4, 8, 16, 32, 64, 128
.scope Files continued

;; TODO DBLBUF
;; Also: DBLBUF (D4040)
.proc SwapBuffers
    ldx Channel
    lda ChannelBuffer,x ; toggle active flag
    eor #$80
    sta ChannelBuffer,x

    ;; TODO DBL1
    ;; Also: DBL1 (D4040)
    TbdDbl1:
    lda ChannelSecondBuffer,x ; toggle active flag
    eor #$80
    sta ChannelSecondBuffer,x

    ;; TODO DBL2
    ;; Also: DBL2 (D4040)
    TbdDbl2:
    jsr GetActiveBuffer ; get active buf#
    tax
    jmp Jobs::Wait ; and wait for buffer ready
.endproc

;; TODO PIBYTE
;; Also: PIBYTE (D4040)
.proc AcceptInternalByte
    ldx #INTERNAL_WRITE_SECONDARY
    stx SecondaryAddress

    ;; TODO PBYTE
    ;; Also: PBYTE (D4040)
    ToChannel:
    jsr FindWriteChannel
    jsr TurnOnActivityLed
    lda SecondaryAddress
    cmp #15
    beq AcceptByte::ToCommand
    bne AcceptByte::ToFile
.endproc

;; TODO PUT
;; Also: PUT (D4040)
.proc AcceptByte
    lda SecondaryCommand ; is chanl cmd or data
    and #$8F
    cmp #15 ; <15
    bcs ToCommand

    ;; TODO L40
    ;; Also: L40 (D4040)
    ToFile:
    jsr ChannelType ; data byte to store
    bcs NotSequential ; branch if rnd
    lda DataByte ; seq file
    jmp WriteByte ; write byte to chanl

    ;; TODO L41
    ;; Also: L41 (D4040)
    NotSequential:
    bne Direct
    jmp Relative::WriteByte

    ;; TODO L46
    ;; Also: L46 (D4040)
    Direct:
    lda DataByte ; rnd file write
    jsr PutByte ; write to chanl
    ldy Channel ; prepare nxt byte
    jmp NextByte::RandomAtPointer

    ;; TODO L42
    ;; Also: L42 (D4040)
    ToCommand:
    lda #COMMAND_CHANNEL ; write to cmd chanl
    sta Channel
    jsr GetPointer ; test if comm and buffer full
    .if REVISION = 1
    cmp #41
    .else
    cmp #COMMAND_LENGTH_MAX + 1
    .endif
    beq CheckEnd ; it is full (>40)
    lda DataByte ; not full yet
    jsr PutByte ; store the byte

    ;; TODO L50
    ;; Also: L50 (D4040)
    CheckEnd:
    lda MoreBytes ; tst if lst byte of msg
    beq CommandReady ; it is
    rts ; not yet , return

    ;; TODO L45
    ;; Also: L45 (D4040)
    CommandReady:
    inc CommandWaiting ; set cmd waiting flag
    rts
.endproc

.endscope

.scope Jobs continued

;; TODO TSTJOB
;; Also: TSTJOB (D4040)
.proc Poll
    lda JobQueue,x
    bmi Busy
    cmp #2
    bcc Finished
    dec ErrorCounts,x ; redo until errcnt=0
    bpl TbdAgain
    bit JobErrorReturn ; return with .a=error?
    bmi Finished

    ;; TODO RECOV
    ;; Also: RECOV (D4040)
    Recover:
    bit Retries
    bmi TbdRec4 ; no recovery
    tya ; save .y
    pha
    lda LastJobs,x ; restore head to track 1
    and #1
    ora #JOB_BUMP
    sta JobQueue,x

    ;; TODO REC1
    ;; Also: REC1 (D4040)
    NextOffset:
    lda JobQueue,x
    bmi NextOffset
    lda Retries ; recovery count
    and #$3F
    tay

    ;; TODO REC2
    ;; Also: REC2 (D4040)
    TbdRec2:
    lda LastJobs,x ; set last job
    sta JobQueue,x

    ;; TODO REC3
    ;; Also: REC3 (D4040)
    Recentre:
    lda JobQueue,x ; wait
    bmi Recentre
    cmp #2
    bcc CheckBump
    dey ; try it a # of times
    bne TbdRec2

    ;; TODO REC4
    ;; Also: REC4 (D4040)
    TbdRec4:
    jmp Errors::JobError ; give up!!

    ;; TODO REC5
    ;; Also: REC5 (D4040)
    CheckBump:
    pla ; restore .y
    tay

    ;; TODO OK
    ;; Also: OK (D4040)
    Finished:
    clc ; c=0 done ok
    rts

    ;; TODO AGAIN
    ;; Also: AGAIN (D4040)
    TbdAgain:
    lda LastJobs,x
    sta JobQueue,x

    ;; TODO NOTYET
    ;; Also: NOTYET (D4040)
    Busy:
    sec ; c=1 not yet
    rts
.endproc

;; TODO WATJOB
;; Also: WATJOB (D4040)
.proc Wait
    jsr Poll
    bcs Wait
    pha ; clr jobrtn flag
    lda #0
    sta JobErrorReturn
    pla
    rts
.endproc

;; TODO SETHDR
;; Also: SETHDR (D4040)
.proc SetHeader
    jsr Files::GetActiveBuffer

    ;; TODO SETH
    ;; Also: SETH (D4040)
    ForBuffer:
    asl a
    asl a
    asl a
    tay
    lda Track
    sta JobHeaders + 2,y ; set track
    lda Sector
    sta JobHeaders + 3,y ; set sector
    lda DriveNumber ; get proper id(drvnum)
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

;; TODO PUTBYT
;; Also: PUTBYT (D4040)
.proc PutByte
    pha ; save .a
    jsr GetActiveBuffer ; get active buf#
    bpl IntoBuffer ; brach if there is one
    pla ; no buffer error
    lda #ERROR_FILE_NOT_OPEN
    jmp Commands::Fail ; jmp to error routine

    ;; TODO PUTB1
    ;; Also: PUTB1 (D4040)
    IntoBuffer:
    asl a ; save the byte in buffer
    tax
    pla
    sta (BufferPositions,x)
    inc BufferPositions,x ; inc the buffer pointer
    rts ; z=1 if last char slot in buffer
.endproc

.endscope

.scope Commands continued

;; TODO INTDRV
;; Also: INTDRV (D4040)
.proc Initialize
    jsr ParseDriveOnly
    jsr Bam::InitializeDrive
    lda Structure ; used as flag for both drives
    bpl TbdId20
    jsr Directory::ToggleDrive
    jsr TurnOnActivityLed
    jsr Bam::InitializeDrive
    jsr Directory::ToggleDrive

    ;; TODO ID20
    ;; Also: ID20 (D4040)
    TbdId20:
    jmp Finish
.endproc

.endscope

.scope Bam continued

;; TODO INITSU
;; Also: INITSU (D4040)
.proc ReadDiskId
    lda DriveNumber ; do a bump to trk 1
    clc ; read in bit map (18.00)
    adc #BAM_BUFFER ; and save disk id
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

;; TODO INITDR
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

;; TODO STRDBL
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

    ;; TODO STR1
    ;; Also: STR1 (D4040)
    ReadNext:
    jsr SwapBuffers
    jsr Jobs::SetHeader
    jsr ReadFileBlock
    jmp SwapBuffers
.endproc

;; TODO RDBUF
;; Also: RDBUF (D4040)
.proc ReadFileBlock
    lda #JOB_READ
    bne WriteFileBlock::Start
.endproc

;; TODO WRTBUF
;; Also: WRTBUF (D4040)
.proc WriteFileBlock
    lda #JOB_WRITE

    ;; TODO STRTIT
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
    bcs Done ; not sequential type
    inc ChannelBlocks,x
    bne Done
    inc ChannelBlocksHigh,x

    ;; TODO WRTC1
    ;; Also: WRTC1 (D4040)
    Done:
    pla
    tax
    rts
.endproc

;; TODO FNDRCH
;; Also: FNDRCH (D4040)
.proc FindReadChannel
    lda SecondaryAddress
    cmp #LAST_SECONDARY + 1
    bcc InRange
    and #$F

    ;; TODO FNDC20
    ;; Also: FNDC20 (D4040)
    InRange:
    cmp #COMMAND_SECONDARY
    bne Lookup
    lda #MESSAGE_SECONDARY

    ;; TODO FNDC25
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

    ;; TODO FNDC30
    ;; Also: FNDC30 (D4040)
    Done:
    rts
.endproc

;; TODO FNDWCH
;; Also: FNDWCH (D4040)
.proc FindWriteChannel
    lda SecondaryAddress
    cmp #LAST_SECONDARY + 1
    bcc Lookup
    and #$F

    ;; TODO FNDW13
    ;; Also: FNDW13 (D4040)
    Lookup:
    tax
    lda SecondaryChannels,x
    tay
    asl a
    bcc ReadOnly
    bmi None

    ;; TODO FNDW10
    ;; Also: FNDW10 (D4040)
    Found:
    tya
    and #$0F
    sta Channel
    tax
    clc
    rts

    ;; TODO FNDW15
    ;; Also: FNDW15 (D4040)
    ReadOnly:
    bmi Found

    ;; TODO FNDW20
    ;; Also: FNDW20 (D4040)
    None:
    sec
    rts
.endproc

;; TODO TYPFIL
;; Also: TYPFIL (D4040)
.proc ChannelType
    ldx Channel
    lda ChannelFileType,x
    lsr a
    and #7
    cmp #TYPE_RELATIVE
    rts
.endproc

;; TODO GETPRE
;; Also: GETPRE (D4040)
.proc BufferIndexes
    jsr GetActiveBuffer
    asl a
    tax
    ldy Channel
    rts
.endproc

;; TODO GETBYT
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

    ;; TODO GETB2
    ;; Also: GETB2 (D4040)
    Next:
    pla
    inc BufferPositions,x
    rts

    ;; TODO GETB1
    ;; Also: GETB1 (D4040)
    NotLastBlock:
    lda (BufferPositions,x)
    inc BufferPositions,x
    rts
.endproc

;; TODO RDBYT
;; Also: RDBYT (D4040)
.proc ReadByte
    jsr GetByte
    bne Done
    sta DataByte

    ;; TODO RD0
    ;; Also: RD0 (D4040)
    TbdRd0:
    lda ChannelLastByte,y
    beq NextBlock
    lda #CHANNEL_TALK_LAST

    ;; TODO RD01
    ;; Also: RD01 (D4040)
    TbdRd01:
    sta ChannelStatus,y
    lda DataByte
    rts

    ;; TODO RD1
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

    ;; TODO RD3
    ;; Also: RD3 (D4040)
    Done:
    rts

    ;; TODO RD4
    ;; Also: RD4 (D4040)
    LastBlock:
    jsr GetByte
    ldy Channel
    sta ChannelLastByte,y
    lda DataByte
    rts
.endproc

;; TODO WRTBYT
;; Also: WRTBYT (D4040)
.proc WriteByte
    jsr PutByte
    beq NextBlock
    rts

    ;; TODO WRT0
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

;; TODO INCPTR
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

;; TODO SETDRN
;; Also: SETDRN (D4040)
.proc SetDriveFromBuffer
    jsr GetActiveBuffer
    tax
    lda LastJobs,x
    and #1
    sta DriveNumber
    rts
.endproc

;; TODO GETWCH
;; Also: GETWCH (D4040)
.proc GetWriteChannel
    sec ; set .c=1 indicate write
    bcs GetReadChannel::Allocate
.endproc

;; TODO GETRCH
;; Also: GETRCH (D4040)
.proc GetReadChannel
    clc ; set .c=0 indicate read

    ;; TODO GETR2
    ;; Also: GETR2 (D4040)
    Allocate:
    php ; save r/w flag (.c)
    sta Temporary ; save #bufs needed
    jsr FreeChannel ; free any channels
    jsr AllocateChannel ; get next lindx open
    sta Channel
    ldx SecondaryAddress
    plp
    bcc SetEntry

    ;; TODO GETR52
    ;; Also: GETR52 (D4040)
    TbdGetr52:
    ora #$80

    ;; TODO GETR55
    ;; Also: GETR55 (D4040)
    SetEntry:
    sta SecondaryChannels,x ; save lindx in lintab

    ;; TODO GETBF
    ;; Also: GETBF (D4040)
    TbdGetbf:
    and #$3F
    tay ; now get the buffers
    lda #$FF
    sta ChannelBuffer,y
    sta ChannelSecondBuffer,y

    ;; TODO GETR3
    ;; Also: GETR3 (D4040)
    TbdGetr3:
    dec Temporary
    bmi Done
    jsr GetBuffer
    bpl Second

    ;; TODO GBERR
    ;; Also: GBERR (D4040)
    NoBuffer:
    jsr ReleaseBuffers ; error ,rel bufs
    lda #ERROR_NO_CHANNEL
    jmp Commands::Fail

    ;; TODO GETR5
    ;; Also: GETR5 (D4040)
    Second:
    sta ChannelBuffer,y
    dec Temporary
    bmi Done
    jsr GetBuffer
    bmi NoBuffer
    sta ChannelSecondBuffer,y

    ;; TODO GETR4
    ;; Also: GETR4 (D4040)
    Done:
    rts
.endproc

;; TODO FRECHN
;; Also: FRECHN (D4040)
.proc FreeChannel
    lda SecondaryAddress
    cmp #$F
    bne Free
    rts

    ;; TODO FRECO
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

    ;; TODO RELINX
    ;; Also: RELINX (D4040)
    TbdRelinx:
    ldx Channel
    lda #1

    ;; TODO REL15
    ;; Also: REL15 (D4040)
    Shift:
    dex
    bmi SetFree
    asl a
    bne Shift

    ;; TODO REL10
    ;; Also: REL10 (D4040)
    SetFree:
    ora FreeChannels ; 1=free 0=used
    sta FreeChannels

    ;; TODO FRE25
    ;; Also: FRE25 (D4040)
    Done:
    rts
.endproc

;; TODO RELBUF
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

    ;; TODO REL1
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

    ;; TODO REL2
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

    ;; TODO REL3
    ;; Also: REL3 (D4040)
    Done:
    rts
.endproc

;; TODO GETBUF
;; Also: GETBUF (D4040)
.proc GetBuffer
    lda #$FF
    sta Temporary + 1
    ldx #15

    ;; TODO GETBU1
    ;; Also: GETBU1 (D4040)
    TbdGetbu1:
    rol BuffersInUse
    rol BuffersInUse + 1
    bcs TbdGetbu2
    stx Temporary + 1
    sec
    bcs TbdGetbu3

    ;; TODO GETBU2
    ;; Also: GETBU2 (D4040)
    TbdGetbu2:
    dex
    bpl TbdGetbu1

    ;; TODO GETBU4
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

    ;; TODO GETB5
    ;; Also: GETB5 (D4040)
    TbdGetb5:
    txa
    rts

    ;; TODO GETBU3
    ;; Also: GETBU3 (D4040)
    TbdGetbu3:
    rol BuffersInUse
    rol BuffersInUse + 1
    dex
    bpl TbdGetbu3
    bmi TbdGetbu4
.endproc

;; TODO FREBUF
;; Also: FREBUF (D4040)
.proc FreeBuffer
    and #$F
    tay
    iny
    ldx #16

    ;; TODO FREB1
    ;; Also: FREB1 (D4040)
    Loop:
    ror BuffersInUse + 1
    ror BuffersInUse
    dey
    bne Next
    clc

    ;; TODO FREB2
    ;; Also: FREB2 (D4040)
    Next:
    dex
    bpl Loop
    rts
.endproc

;; TODO CLRCHN
;; Also: CLRCHN (D4040)
.proc FreeAllChannels
    lda #14
    sta SecondaryAddress

    ;; TODO CLRC1
    ;; Also: CLRC1 (D4040)
    Loop:
    jsr FreeChannel
    dec SecondaryAddress
    bne Loop
    rts
.endproc

;; TODO CLDCHN
;; Also: CLDCHN (D4040)
.proc FreeDriveChannels
    lda #14
    sta SecondaryAddress

    ;; TODO CLSD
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

    ;; TODO CLD2
    ;; Also: CLD2 (D4040)
    Skip:
    dec SecondaryAddress
    bpl Next
    rts
.endproc

;; TODO FNDLNX
;; Also: FNDLNX (D4040)
.proc AllocateChannel
    ldy #0
    lda #1

    ;; TODO FND10
    ;; Also: FND10 (D4040)
    Loop:
    bit FreeChannels ; 1=free 0=used
    bne Found
    iny
    asl a
    bne Loop
    lda #ERROR_NO_CHANNEL ; no free lindx available
    jmp Commands::Fail

    ;; TODO FND30
    ;; Also: FND30 (D4040)
    Found:
    eor #$FF ; toggle bit mask
    and FreeChannels ; mark bit used
    sta FreeChannels
    tya ; return lindx in .a
    rts
.endproc

;; TODO GBYTE
;; Also: GBYTE (D4040)
.proc ReadChannelByte
    jsr FindReadChannel
    jsr TurnOnActivityLed
    jsr NextByte
    ldx Channel
    lda ChannelByte,x
    rts
.endproc

;; TODO GET
;; Also: GET (D4040)
.proc NextByte
    ldx Channel
    jsr ChannelType ; get file type
    bne NotRelative
    jmp Relative::ReadByte

    ;; TODO GET00
    ;; Also: GET00 (D4040)
    NotRelative:
    lda SecondaryAddress
    cmp #$F
    beq ErrorChannel
    lda ChannelStatus,x ; was last char just sent
    and #CHANNEL_MORE ; just sent eoi
    bne More ; nope not this time
    jsr ChannelType
    cmp #TYPE_DIRECT
    bne NotReady ; not direct type
    lda #CHANNEL_RANDOM ; direct file remains active
    sta ChannelStatus,x ; talker listener noeoi
    jmp RandomByte ; prepare the next char

    ;; TODO GET0
    ;; Also: GET0 (D4040)
    NotReady:
    lda #CHANNEL_NOT_READY ; lst char sent,not ready
    sta ChannelStatus,x
    rts

    ;; TODO GET1
    ;; Also: GET1 (D4040)
    More:
    lda SecondaryAddress ; test if a load
    beq Load ; its a load sa of 0

    ;; TODO GET2
    ;; Also: GET2 (D4040)
    TbdGet2:
    jsr ChannelType ; tst for rnd file
    cmp #4
    bcc Sequential ; seq file char get

    ;; TODO RNDGET
    ;; Also: RNDGET (D4040)
    RandomByte:
    jsr BufferIndexes ; direct file get
    lda BufferPositions,x
    cmp ChannelLastByte,y ; up to lst char yet
    bne NextRandom ; not yet
    lda #0 ; read the whole thing
    sta BufferPositions,x ; wrap pntr to 0

    ;; TODO RNGET1
    ;; Also: RNGET1 (D4040)
    NextRandom:
    inc BufferPositions,x ; get the next char

    ;; TODO RNGET2
    ;; Also: RNGET2 (D4040)
    RandomAtPointer:
    lda (BufferPositions,x)

    ;; TODO RNGET4
    ;; Also: RNGET4 (D4040)
    TbdRnget4:
    sta ChannelByte,y ; save char in
    lda BufferPositions,x
    cmp ChannelLastByte,y
    bne RandomDone
    lda #CHANNEL_RANDOM_LAST
    sta ChannelStatus,y ; this is last char

    ;; TODO RNGET3
    ;; Also: RNGET3 (D4040)
    RandomDone:
    rts ; send eoi with it

    ;; TODO SEQGET
    ;; Also: SEQGET (D4040)
    Sequential:
    jsr ReadByte ; read the next byte

    ;; TODO GET3
    ;; Also: GET3 (D4040)
    Store:
    ldx Channel
    sta ChannelByte,x ; store in chndat
    rts

    ;; TODO GET6
    ;; Also: GET6 (D4040)
    Load:
    lda ListingActive ; test if dir lsting
    beq Sequential ; no, its not
    jsr Directory::NextListingByte ; yes it is,get dir char
    jmp Store

    ;; TODO GETERC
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
    bne SetError ; (jump)

    ;; TODO GE10
    ;; Also: GE10 (D4040)
    ErrorByte:
    jsr GetByte
    sta DataByte
    bne ErrorReady

    ;; TODO GE15
    ;; Also: GE15 (D4040)
    ErrorEnd:
    lda #<(ErrorBuffer - 1)
    jsr SetPointer
    lda #>ErrorBuffer
    sta BufferPositions + 1,x

    ;; TODO GE20
    ;; Also: GE20 (D4040)
    ErrorReady:
    lda #CHANNEL_TALK

    ;; TODO GE30
    ;; Also: GE30 (D4040)
    SetError:
    sta ChannelStatus + MESSAGE_CHANNEL
    lda DataByte
    sta ChannelByte + MESSAGE_CHANNEL
    rts
.endproc

;; TODO NXTBUF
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

    ;; TODO NXTB1
    ;; Also: NXTB1 (D4040)
    Done:
    rts
.endproc

.endscope

.scope Jobs continued

;; TODO DRTRD
;; Also: DRTRD (D4040)
.proc ReadTrackSector
    lda #JOB_READ
    bne WriteTrackSector::Start
.endproc

;; TODO DRTWRT
;; Also: DRTWRT (D4040)
.proc WriteTrackSector
    lda #JOB_WRITE

    ;; TODO DRT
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

;; TODO OPNIRD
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

;; TODO OPNIWR
;; Also: OPNIWR (D4040)
.proc OpenInternalWrite
    lda #INTERNAL_WRITE_SECONDARY
    sta SecondaryAddress
    jmp OpenWriteChannel
.endproc

.endscope

.scope Directory continued

;; TODO NXDRBK
;; Also: NXDRBK (D4040)
.proc NewBlock
    jsr Files::GetChannelBlock
    lda #1
    sta Temporary
    lda SectorInterleave
    pha
    lda #3 ; incr sector by 3 in directory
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

    ;; TODO NXDB1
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

;; TODO SETPNT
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

;; TODO FREICH
;; Also: FREICH (D4040)
.proc FreeInternalChannels
    lda #INTERNAL_READ_SECONDARY
    sta SecondaryAddress
    jsr FreeChannel
    lda #INTERNAL_WRITE_SECONDARY
    sta SecondaryAddress
    jmp FreeChannel
.endproc

;; TODO GETPNT
;; Also: GETPNT (D4040)
.proc GetPointer
    jsr GetActiveBuffer

    ;; TODO SETDIR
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

;; TODO DRDBYT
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

;; TODO BUFIND
;; Also: BUFIND (D4040)
BufferPages:
    .byte $11, $12, $13
    .byte $20, $21, $22, $23
    .byte $30, $31, $32, $33
    .byte $40, $41, $42, $43
.scope Jobs continued

;; TODO SETLJB
;; Also: SETLJB (D4040)
.proc StartOnLastDrive
    lda LastJobs,x
    and #1
    ora JobCommand
.endproc

;; TODO SETJOB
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
    sta JobCommand ; save sector
    lda JobHeaders + 2,x
    beq TrackSectorError
    cmp #TrackLimit
    bcs TrackSectorError ; track too large
    tax
    pla ; check for write
    pha
    and #$F0
    cmp #JOB_WRITE
    bne Queue ; not write,skip check
    pla
    pha
    lsr a
    bcs SecondDriveVersion ; drive 1
    lda Drive0Bam + 2 ; get version #
    bcc CheckVersion

    ;; TODO SJB2
    ;; Also: SJB2 (D4040)
    SecondDriveVersion:
    lda Drive1Bam + 2 ; get drive 1 ver#

    ;; TODO SJB3
    ;; Also: SJB3 (D4040)
    CheckVersion:
    beq CheckSector ; no # is ok, too
    cmp FormatType
    bne VersionError ; not same vernum #

    ;; TODO SJB4
    ;; Also: SJB4 (D4040)
    CheckSector:
    txa ; restore track #
    jsr SectorsOnTrack
    cmp JobCommand
    beq TrackSectorError
    bcs Queue ; sector is ok!
.endproc

;; TODO TSERR
;; Also: TSERR (D4040)
.proc TrackSectorError
    jsr LoadTrackSector

    ;; TODO TSER1
    ;; Also: TSER1 (D4040)
    Report:
    lda #ERROR_ILLEGAL_TRACK_SECTOR
    jmp Errors::Abort
.endproc

;; TODO HED2TS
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

;; TODO TSCHK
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

;; TODO VNERR
;; Also: VNERR (D4040)
.proc VersionError
    jsr LoadTrackSector
    lda #ERROR_DOS_VERSION ; write to wrong version
    jmp Errors::Abort
.endproc

;; TODO SJB1
;; Also: SJB1 (D4040)
.proc Queue
    ldx JobNumber
    lda Retries ; set recov count
    and #$1F
    sta ErrorCounts,x
    pla
    sta JobCommand
    sta JobQueue,x
    sta LastJobs,x
    rts

    ;; TODO DOIT
    ;; Also: DOIT (D4040)
    WithDrive:
    sta JobCommand

    ;; TODO DOIT2
    ;; Also: DOIT2 (D4040)
    Repeat:
    lda JobCommand
    jsr Start
    jmp Wait
.endproc

.endscope

.scope Directory continued

;; TODO ADDFIL
;; Also: ADDFIL (D4040)
.proc AddEntry
    lda SecondaryAddress ; save variables
    pha
    lda Channel
    pha
    lda Sector
    pha
    lda Track
    pha
    lda #INTERNAL_READ_SECONDARY
    sta SecondaryAddress
    jsr Files::GetChannelBlock ; use last accessed search
    lda FileType
    pha
    lda FileNameDrive
    and #1
    sta DriveNumber
    ldx JobNumber
    eor LastJobs,x
    lsr a
    bcc SameDrive ; same drive as required
    ldx #1
    stx FreeEntryIndex ; look for deleted entry
    jsr Search
    beq NewBlock ; all full, new sector
    bne WriteEntry ; found one

    ;; TODO AF08
    ;; Also: AF08 (D4040)
    SameDrive:
    lda FreeEntrySector
    beq SearchOn ; deleted entry not located
    cmp Sector
    beq WriteEntry ; sector is resident
    sta Sector
    jsr Jobs::ReadTrackSector ; read sector in
    jmp WriteEntry

    ;; TODO AF10
    ;; Also: AF10 (D4040)
    SearchOn:
    lda #1 ; find deleted entry
    sta FreeEntryIndex
    jsr Search::Next
    bne WriteEntry

    ;; TODO AF15
    ;; Also: AF15 (D4040)
    NewBlock:
    jsr Directory::NewBlock ; all full, new sector
    lda Sector
    sta FreeEntrySector
    lda #2
    sta FreeEntryIndex

    ;; TODO AF20
    ;; Also: AF20 (D4040)
    WriteEntry:
    lda FreeEntryIndex
    jsr Files::SetPointer
    pla
    sta FileType ; set type
    cmp #TYPE_RELATIVE
    bne StoreType
    ora #$80

    ;; TODO AF25
    ;; Also: AF25 (D4040)
    StoreType:
    jsr Files::PutByte
    pla
    sta FileNameTrack ; ...table & entry
    jsr Files::PutByte
    pla
    sta FileNameSector ; set sector link in...
    jsr Files::PutByte ; ...table & entry
    jsr Files::GetActiveBuffer
    tay
    lda FileNameStart
    tax
    lda #16
    jsr Commands::CopyName ; transfer name
    ldy #16
    lda #0 ; clear # of blocks &...

    ;; TODO AF30
    ;; Also: AF30 (D4040)
    ClearRest:
    sta (BufferPointer),y ; ...& replace links
    iny
    cpy #27
    bcc ClearRest
    lda FileType ; a relative file ?
    cmp #TYPE_RELATIVE
    bne WriteBlock ; no
    ldy #16 ; yes
    lda SideSectorTrack ; get ss track
    sta (BufferPointer),y ; put in directory
    iny
    lda SideSectorSector ; get ss sector
    sta (BufferPointer),y ; put in
    iny
    lda RecordSize ; get record size
    sta (BufferPointer),y

    ;; TODO AF50
    ;; Also: AF50 (D4040)
    WriteBlock:
    jsr Jobs::WriteTrackSector ; write it out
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

;; TODO OPEN
;; Also: OPEN (D4040)
.proc Open
    lda SecondaryAddress
    sta SavedSecondary
    jsr Commands::Prepare ; initiate cmd ptrs
    stx CommandNumber
    ldx CommandBuffer
    lda SavedSecondary
    bne NotLastProgram
    cpx #'*' ; load last?
    bne NotLastProgram
    lda LastProgramTrack
    beq NoLastProgram ; no last prog, init 0

    ;; TODO OP02
    ;; Also: OP02 (D4040)
    TbdOp02:
    lsr a ; load last program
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

    ;; TODO ENDRD
    ;; Also: ENDRD (D4040)
    SetType:
    ldx Channel
    sta ChannelFileType,y
    jmp Commands::Finish

    ;; TODO OP021
    ;; Also: OP021 (D4040)
    NotLastProgram:
    cpx #'$'
    bne NotDirectory
    lda SavedSecondary ; load directory
    bne DirectoryAsFile
    jmp LoadDirectory

    ;; TODO OP04
    ;; Also: OP04 (D4040)
    DirectoryAsFile:
    jsr Commands::ParseDriveOnly ; open dir as seq file
    lda #18
    sta Track
    lda #0
    sta Sector
    jsr OpenReadChannel
    lda DriveNumber
    ora #TYPE_SEQUENTIAL + TYPE_SEQUENTIAL
    jmp SetType

    ;; TODO OP041
    ;; Also: OP041 (D4040)
    NotDirectory:
    cpx #'#' ; "#" is direct access
    bne ParseName
    jmp OpenDirect

    ;; TODO OP0415
    ;; Also: OP0415 (D4040)
    NoLastProgram:
    lda #TYPE_PROGRAM + TYPE_PROGRAM ; program type
    sta MatchType
    lda #0
    sta DriveNumber
    sta LastDrive
    jsr Bam::InitializeDrive

    ;; TODO OP042
    ;; Also: OP042 (D4040)
    ParseName:
    jsr Commands::FindColon ; look for ":"
    bne HasColon
    ldx #0
    beq SetName

    ;; TODO OP049
    ;; Also: OP049 (D4040)
    HasColon:
    txa
    beq BeforeColon

    ;; TODO OP05
    ;; Also: OP05 (D4040)
    TbdOp05:
    lda #ERROR_SYNTAX ; something amiss
    jmp Commands::Fail

    ;; TODO OP10
    ;; Also: OP10 (D4040)
    BeforeColon:
    dey ; back up to ":"
    beq SetName ; 1st char is ":"
    dey

    ;; TODO OP20
    ;; Also: OP20 (D4040)
    SetName:
    sty FileNameStart ; save filename ptr
    lda #$8D ; look for cr-shifted
    jsr Commands::ScanFor
    inx
    stx SecondStreamEnd
    jsr Commands::SetFirstDrive
    jsr Directory::ChooseDrives
    jsr Directory::FindFile::First ; look for file entry
    ldx #0
    stx RecordSize
    stx Mode ; read mode
    stx FileType ; deleted
    inx
    cpx FirstStreamEnd
    bcs SetMode ; no parameters
    jsr ParseTypeAndMode ; check for type & mode
    inx
    cpx FirstStreamEnd
    bcs SetMode ; only one parameter
    cpy #TYPE_RELATIVE
    beq SetRecordSize ; set record size
    jsr ParseTypeAndMode ; set type/mode

    ;; TODO OP40
    ;; Also: OP40 (D4040)
    SetMode:
    ldx SavedSecondary
    stx SecondaryAddress ; set sa back
    cpx #2
    bcs DefaultType ; not load or save
    stx Mode ; mode=sa
    lda FileType
    bne ByMode ; type from parm
    lda #TYPE_PROGRAM
    sta FileType ; use prg

    ;; TODO OP45
    ;; Also: OP45 (D4040)
    DefaultType:
    lda FileType
    bne ByMode ; type from parm
    lda FileNameDrive
    and #TYPE_MASK
    lsr a
    sta FileType ; type from file
    lda FileNameTrack
    and #$3F
    bne ByMode ; yes, it exists
    lda #TYPE_SEQUENTIAL
    sta FileType ; default is seq

    ;; TODO OP50
    ;; Also: OP50 (D4040)
    ByMode:
    lda Mode
    cmp #MODE_WRITE
    beq ForWrite ; go write
    jmp ForRead

    ;; TODO OP60
    ;; Also: OP60 (D4040)
    SetRecordSize:
    ldy FileNameStart,x ; get record size
    lda CommandBuffer,y
    sta RecordSize
    lda FileNameTrack
    and #$3F
    bne SetMode ; it's here, read
    lda #MODE_WRITE ; use write to open
    sta Mode
    bne SetMode ; (bra)

    ;; TODO OP75
    ;; Also: OP75 (D4040)
    ForWrite:
    lda FileNameTrack
    and #$80
    tax
    bne Exists

    ;; TODO OP77
    ;; Also: OP77 (D4040)
    TbdOp77:
    lda #$20 ; open write
    bit FileNameDrive
    beq CheckExists
    jsr Directory::DeleteEntry ; created
    jmp OpenWrite

    ;; TODO OP80
    ;; Also: OP80 (D4040)
    CheckExists:
    lda FileNameTrack
    and #$3F
    bne Exists
    jmp OpenWrite ; not found, ok!

    ;; TODO OP81
    ;; Also: OP81 (D4040)
    Exists:
    lda CommandBuffer
    cmp #'@' ; check for replace
    beq Replace
    txa
    bne PatternName
    lda #ERROR_FILE_EXISTS
    jmp Commands::Fail

    ;; TODO OP815
    ;; Also: OP815 (D4040)
    PatternName:
    lda #ERROR_INVALID_NAME
    jmp Commands::Fail

    ;; TODO OP82
    ;; Also: OP82 (D4040)
    Replace:
    lda FileNameDrive ; replace
    and #TYPE_MASK
    lsr a
    cmp FileType
    bne TypeMismatch
    cmp #TYPE_RELATIVE
    beq TypeMismatch
    jsr OpenWriteChannel
    lda Channel
    sta WriteChannel
    lda #INTERNAL_READ_SECONDARY ; internal chan
    sta SecondaryAddress
    jsr FindReadChannel
    lda EntryOffset
    jsr SetPointer
    ldy #0
    lda (BufferPointer),y
    ora #$20 ; set replace bit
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

    ;; TODO OP90
    ;; Also: OP90 (D4040)
    ForRead:
    lda FileNameTrack ; open read (& load)
    and #$3F
    bne Found

    ;; TODO OP95
    ;; Also: OP95 (D4040)
    TbdOp95:
    lda #ERROR_FILE_NOT_FOUND ; track not recorded
    jmp Commands::Fail ; not found

    ;; TODO OP100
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

    ;; TODO OP110
    ;; Also: OP110 (D4040)
    CheckType:
    lda FileNameDrive
    lsr a
    and #$F ; type is in index table
    cmp FileType
    beq TypeMatches

    ;; TODO OP115
    ;; Also: OP115 (D4040)
    TypeMismatch:
    lda #ERROR_FILE_TYPE_MISMATCH ; type mismatch
    jmp Commands::Fail

    ;; TODO OP120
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

    ;; TODO OP125
    ;; Also: OP125 (D4040)
    ReadIt:
    jsr OpenRead
    lda Mode
    cmp #MODE_APPEND
    bne OpenWrite::Finish
    jsr Append
    jmp Commands::Finish
.endproc

;; TODO OPREAD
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

    ;; TODO OP130
    ;; Also: OP130 (D4040)
    OpenChannel:
    ldx SecondStreamStart
    lda FileNameTrack,x
    and #$3F
    sta Track
    lda FileNameSector,x
    sta Sector
    jsr OpenReadChannel
    ldy Channel ; open a read chnl
    ldx SecondStreamStart
    lda FileNameEntry,x
    sta ChannelEntry,y
    rts
.endproc

;; TODO OPWRIT
;; Also: OPWRIT (D4040)
.proc OpenWrite
    lda FileNameDrive
    and #1
    sta DriveNumber
    jsr OpenWriteChannel
    jsr Directory::AddEntry ; add to directory

    ;; TODO OPFIN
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

    ;; TODO OPF1
    ;; Also: OPF1 (D4040)
    Done:
    jmp Commands::Finish
.endproc

;; TODO CKTM
;; Also: CKTM (D4040)
.proc ParseTypeAndMode
    ldy FileNameStart,x ; get ptr
    lda CommandBuffer,y ; get char
    ldy #MODE_COUNT

    ;; TODO CKM1
    ;; Also: CKM1 (D4040)
    Mode:
    dey
    bmi NoMode ; no valid mode
    cmp FileModes,y
    bne Mode
    sty Files::Mode ; mode found

    ;; TODO CKM2
    ;; Also: CKM2 (D4040)
    NoMode:
    ldy #TYPE_COUNT

    ;; TODO CKT1
    ;; Also: CKT1 (D4040)
    Type:
    dey
    bmi Done ; no valid type
    cmp OpenTypeLetters,y
    bne Type
    sty FileType ; type found

    ;; TODO CKT2
    ;; Also: CKT2 (D4040)
    Done:
    rts
.endproc

;; TODO APPEND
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
    jsr WriteByte::NextBlock ; get another block
    lda #2

    ;; TODO AP30
    ;; Also: AP30 (D4040)
    SetEnd:
    jsr SetPointer
    ldx Channel
    lda #CHANNEL_LISTEN
    sta ChannelStatus,x
    lda #$80 ; chnl bit
    ora Channel
    ldx SecondaryAddress
    sta SecondaryChannels,x
    rts
.endproc

;; TODO LOADIR
;; Also: LOADIR (D4040)
.proc LoadDirectory
    lda #Commands::LOAD_STRUCTURE
    sta CommandNumber
    ldx CommandLength
    dex
    bne TbdLd01
    lda #'*' ; load both directories
    sta CommandBuffer
    lda #$80
    sta FileNameTrack
    ora LastDrive
    sta FileNameDrive
    inc FirstStreamEnd
    inc SecondStreamEnd
    bne Search ; (branch)

    ;; TODO LD01
    ;; Also: LD01 (D4040)
    TbdLd01:
    dex ; load by name
    bne ByName
    lda CommandBuffer + 1
    jsr Commands::DriveDigit
    bmi ByName

    ;; TODO LD02
    ;; Also: LD02 (D4040)
    AllFiles:
    and #1 ; load one dir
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
    bne Search ; (branch)

    ;; TODO LD03
    ;; Also: LD03 (D4040)
    ByName:
    jsr Commands::FindColon
    bne SetName ; found ":"
    jsr Commands::Prepare::ClearTables
    ldy #3

    ;; TODO LD05
    ;; Also: LD05 (D4040)
    SetName:
    dey
    dey
    sty FileNameStart
    jsr Commands::ParseNames::Equals ; parse & set tables
    jsr Commands::TakeType
    jsr Commands::SetDrives

    ;; TODO LD10
    ;; Also: LD10 (D4040)
    Search:
    jsr Directory::ChooseDrives ; new directory
    jsr Directory::HeaderLine
    jsr Directory::FindFile::First

    ;; TODO LD20
    ;; Also: LD20 (D4040)
    TbdLd20:
    jsr Directory::StartListing ; start directory
    jsr GetByte ; set 1st byte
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

;; TODO CLOSE
;; Also: CLOSE (D4040)
.proc Close
    lda SecondaryAddress
    bne NotLoad ; directory close
    lda #0
    sta ListingActive ; clear dir list
    jsr FreeChannel

    ;; TODO CLS05
    ;; Also: CLS05 (D4040)
    FreeInternal:
    jmp FreeInternalChannels

    ;; TODO CLS10
    ;; Also: CLS10 (D4040)
    NotLoad:
    cmp #$F
    beq CommandChannel ; close cmd chanl
    jsr CloseChannel ; close channel
    lda SecondaryAddress
    cmp #2
    bcc FreeInternal
    jmp Commands::Finish

    ;; TODO CLSALL
    ;; Also: CLSALL (D4040)
    CommandChannel:
    lda #14
    sta SecondaryAddress

    ;; TODO CLS20
    ;; Also: CLS20 (D4040)
    Next:
    jsr CloseChannel
    dec SecondaryAddress
    bpl Next
    jmp Commands::Finish
.endproc

;; TODO CLSCHN
;; Also: CLSCHN (D4040)
.proc CloseChannel
    ldx SecondaryAddress
    lda SecondaryChannels,x
    cmp #$FF
    bne Open
    rts

    ;; TODO CLSC28
    ;; Also: CLSC28 (D4040)
    Open:
    and #$F
    sta Channel
    jsr ChannelType
    cmp #TYPE_DIRECT
    beq WriteBam ; direct channel
    cmp #TYPE_RELATIVE
    beq RelativeFile
    jsr FindWriteChannel ; look for write channel
    bcs Free
    jsr CloseWrite ; close seq write
    jsr Directory::CloseEntry ; close directory

    ;; TODO CLSC30
    ;; Also: CLSC30 (D4040)
    WriteBam:
    jsr Bam::WriteForChannel ; write bam

    ;; TODO CLSC31
    ;; Also: CLSC31 (D4040)
    Free:
    jmp FreeChannel

    ;; TODO CLSREL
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

;; TODO CLSWRT
;; Also: CLSWRT (D4040)
.proc CloseWrite
    ldx Channel
    lda ChannelBlocks,x
    ora ChannelBlocksHigh,x
    bne NotEmpty ; at least 1 block written
    jsr GetPointer
    cmp #2
    bne NotEmpty ; at least 1 byte written
    lda #CARRIAGE_RETURN
    jsr PutByte

    ;; TODO CLSW10
    ;; Also: CLSW10 (D4040)
    NotEmpty:
    jsr GetPointer
    cmp #2
    bne SetLast ; not mt buffer
    jsr SwapBuffers ; switch bufs
    ldx Channel
    lda ChannelBlocks,x
    bne CountDown
    dec ChannelBlocksHigh,x

    ;; TODO CLSW15
    ;; Also: CLSW15 (D4040)
    CountDown:
    dec ChannelBlocks,x
    lda #0

    ;; TODO CLSW20
    ;; Also: CLSW20 (D4040)
    SetLast:
    sec
    sbc #1 ; back up 1
    pha ; save it
    lda #0
    jsr SetPointer
    jsr PutByte ; tlink=0
    pla ; lstchr count
    jsr PutByte
    jsr WriteFileBlock ; write out last buffer
    jsr Jobs::Wait ; finish job up
    jmp SwapBuffers ; make sure both bufs ok
.endproc

.endscope

.scope Bam continued

;; TODO MAPOUT
;; Also: MAPOUT (D4040)
.proc WriteForChannel
    jsr Files::GetActiveBuffer
    tax
    lda LastJobs,x

    ;; TODO MO10
    ;; Also: MO10 (D4040)
    TbdMo10:
    and #1
    pha ; check bam before writing
    tax
    lda #0
    sta Sector
    lda BamPages,x
    sta Temporary + 5
    lda #0
    sta Temporary + 4
    lda #1
    sta Track

    ;; TODO MAPCHK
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

;; TODO CLSDIR
;; Also: CLSDIR (D4040)
.proc CloseEntry
    ldx Channel ; save lindx
    stx WriteChannel ; &sa
    lda SecondaryAddress
    pha
    lda ChannelEntry,x ; get directory sector
    pha
    and #$1F
    sta Sector
    pla
    and #$E0 ; get sector offset
    ora #2
    sta EntryOffset
    lda ChannelFileType,x ; drv # in filtyp
    and #1
    sta DriveNumber
    lda #18
    sta Track
    jsr Files::GetActiveBuffer ; allocate a buffer
    pha
    sta JobNumber
    jsr Jobs::ReadTrackSector ; read directory sector
    ldy #0
    lda BufferPages,x ; .x is job#
    sta Work0 + 1
    lda EntryOffset
    sta Work0
    lda (Work0),y
    and #$20
    beq NotReplace
    jsr Files::ChannelType
    beq SetBlocks
    lda (Work0),y
    and #$8F ; replace file
    sta (Work0),y
    iny
    lda (Work0),y
    sta Track
    sty Temporary + 2
    ldy #27 ; extract replacement link
    lda (Work0),y ; to last sector
    pha
    dey
    lda (Work0),y
    bne Swap
    sta Track
    pla
    sta Sector
    lda #$67
    jsr Errors::Abort

    ;; TODO CLSD4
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
    jsr Bam::FreeChain ; delete old file
    jmp SetBlocks ; set close bit

    ;; TODO CLSD5
    ;; Also: CLSD5 (D4040)
    NotReplace:
    lda (Work0),y
    and #$F
    ora #$80
    sta (Work0),y

    ;; TODO CLSD6
    ;; Also: CLSD6 (D4040)
    SetBlocks:
    ldx WriteChannel
    ldy #28 ; set # of blocks
    lda ChannelBlocks,x
    sta (Work0),y
    iny
    lda ChannelBlocksHigh,x
    sta (Work0),y
    pla
    tax
    lda #JOB_WRITE ; write directory sector
    ora DriveNumber
    jsr Jobs::Queue::WithDrive
    pla
    sta SecondaryAddress
    jmp Files::FindWriteChannel
.endproc

.endscope

.scope Files continued

;; TODO OPNRCH
;; Also: OPNRCH (D4040)
.proc OpenReadChannel
    lda #2 ; get two data buffers
    jsr GetReadChannel
    jsr SetDriveOfBuffers ; clear pointers
    lda FileType
    pha
    asl a
    ora DriveNumber
    sta ChannelFileType,x ; set file type
    jsr StartDoubleRead ; read 1st one or two blocks
    ldx Channel
    lda Track
    bne NotLast
    lda Sector
    sta ChannelLastByte,x ; set last char ptr

    ;; TODO OR10
    ;; Also: OR10 (D4040)
    NotLast:
    pla
    cmp #TYPE_RELATIVE
    bne Sequential ; must be sequential stuff
    ldy SecondaryAddress
    lda SecondaryChannels,y ; set channel as r/w
    ora #$40
    sta SecondaryChannels,y
    lda RecordSize
    sta ChannelRecordSize,x ; set record size
    jsr GetBuffer ; get ss buffer
    bpl SideSector
    jmp GetReadChannel::NoBuffer ; no buffer

    ;; TODO OR20
    ;; Also: OR20 (D4040)
    SideSector:
    ldx Channel
    sta ChannelSideSector,x
    ldy SideSectorTrack ; set ss track
    sty Track
    ldy SideSectorSector ; set ss sector
    sty Sector
    jsr Jobs::SetHeader::ForBuffer ; set ss header
    jsr Relative::ReadSideSector ; read it in
    jsr Jobs::Wait

    ;; TODO OROW
    ;; Also: OROW (D4040)
    FirstRecord:
    ldx Channel
    lda #2
    sta ChannelNextRecord,x ; set for nxtrec
    lda #0
    jsr SetPointer ; set first data byte
    jsr Relative::ReadByte::LoadNextRecord ; set up 1st record
    jmp GetBufferBlock ; restore t&s

    ;; TODO OR30
    ;; Also: OR30 (D4040)
    Sequential:
    jsr ReadByte ; sequential set up
    ldx Channel
    sta ChannelByte,x
    lda #CHANNEL_TALK
    sta ChannelStatus,x
    rts
.endproc

;; TODO INTPNT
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

;; TODO OPNWCH
;; Also: OPNWCH (D4040)
.proc OpenWriteChannel
    jsr Bam::AllocateFirst ; get first track,sector
    lda #2
    jsr GetWriteChannel ; get 2 buffers for writing
    jsr Jobs::SetHeader ; set up buffer headers
    jsr SetDriveOfBuffers ; zropnt
    ldx Channel
    lda FileType
    pha
    asl a
    ora DriveNumber
    sta ChannelFileType,x ; set filtyp=seq
    pla
    cmp #TYPE_RELATIVE
    beq RelativeFile
    lda #CHANNEL_LISTEN ; active listener
    sta ChannelStatus,x
    rts

    ;; TODO OW10
    ;; Also: OW10 (D4040)
    RelativeFile:
    ldy SecondaryAddress
    lda SecondaryChannels,y
    and #$3F
    ora #$40
    sta SecondaryChannels,y ; set channel as r/w
    lda RecordSize
    sta ChannelRecordSize,x ; set record size
    jsr GetBuffer ; get ss buffer
    bpl SideSector
    jmp GetReadChannel::NoBuffer ; no buffer

    ;; TODO OW20
    ;; Also: OW20 (D4040)
    SideSector:
    ldx Channel
    sta ChannelSideSector,x
    jsr Relative::ClearBuffer
    jsr Bam::AllocateNext
    lda Track
    sta SideSectorTrack ; save ss t&s
    lda Sector
    sta SideSectorSector
    ldx Channel
    lda ChannelSideSector,x
    jsr Jobs::SetHeader::ForBuffer ; set ss header
    lda #0
    jsr Relative::SetSideSectorPointer
    lda #0 ; set null link
    jsr Relative::PutSideSectorByte
    lda #SIDE_SECTOR_POINTERS + 1 ; set last char
    jsr Relative::PutSideSectorByte
    lda #0 ; set this ss #
    jsr Relative::PutSideSectorByte
    lda RecordSize ; record size
    jsr Relative::PutSideSectorByte
    lda Track
    jsr Relative::PutSideSectorByte
    lda Sector
    jsr Relative::PutSideSectorByte
    lda #SIDE_SECTOR_POINTERS
    jsr Relative::SetSideSectorPointer
    jsr GetBufferBlock ; get first t&s
    lda Track
    jsr Relative::PutSideSectorByte
    lda Sector
    jsr Relative::PutSideSectorByte
    jsr Relative::WriteSideSector ; write it out
    jsr Jobs::Wait
    lda #2
    jsr SetPointer
    ldx Channel
    sec
    lda #0
    sbc ChannelRecordSize,x
    sta ChannelNextRecord,x
    jsr Relative::FillEmptyRecords ; null records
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

;; TODO PUTSS
;; Also: PUTSS (D4040)
.proc PutSideSectorByte
    pha
    ldx Channel
    lda ChannelSideSector,x
    jmp Files::PutByte::IntoBuffer
.endproc

.endscope

.scope Files continued

;; TODO SCFLG
;; Also: SCFLG (D4040)
.proc SetOrClearFlag
    bcc ClearFlag
.endproc

;; TODO SETFLG
;; Also: SETFLG (D4040)
.proc SetFlag
    ldx Channel
    ora ChannelFileType,x
    bne ClearFlag::Store
.endproc

;; TODO CLRFLG
;; Also: CLRFLG (D4040)
.proc ClearFlag
    ldx Channel
    eor #$FF
    and ChannelFileType,x

    ;; TODO CLRF10
    ;; Also: CLRF10 (D4040)
    Store:
    sta ChannelFileType,x
    rts
.endproc

;; TODO TSTFLG
;; Also: TSTFLG (D4040)
.proc TestFlag
    ldx Channel
    and ChannelFileType,x
    rts
.endproc

;; TODO TSTWRT
;; Also: TSTWRT (D4040)
.proc TestWriteJob
    jsr GetActiveBuffer
    tax
    lda LastJobs,x
    and #$F0
    cmp #$90
    rts
.endproc

;; TODO TSTCHN
;; Also: TSTCHN (D4040)
.proc TestEntryOpen
    ldx #0 ; start search at top

    ;; TODO TSTC20
    ;; Also: TSTC20 (D4040)
    Next:
    stx Temporary + 2 ; save to look on
    lda SecondaryChannels,x ; get lindx
    cmp #$FF
    bne Compare ; if plus test it

    ;; TODO TSTC30
    ;; Also: TSTC30 (D4040)
    Skip:
    ldx Temporary + 2 ; not active
    inx
    cpx #LAST_SECONDARY - 2 ; searched all
    bcc Next ; no

    ;; TODO TSTRTS
    ;; Also: TSTRTS (D4040)
    TbdTstrts:
    rts ; yes

    ;; TODO TSTC40
    ;; Also: TSTC40 (D4040)
    Compare:
    stx Temporary + 2 ; save x
    and #$3F
    tay ; use lindx as index
    lda ChannelFileType,y ; right drive # ?
    and #1
    sta Temporary + 1
    ldx EntryFound ; index entry found
    lda FileNameDrive,x
    and #1
    cmp Temporary + 1 ; same drive # ?
    bne Skip ; no
    lda ChannelEntry,y ; yes - same dir. entry ?
    cmp FileNameEntry,x
    bne Skip ; no
    clc ; set flag
    rts
.endproc

;; TODO SCRUB
;; Also: SCRUB (D4040)
.proc Flush
    jsr GetActiveBufferState
    bvc Clean ; not dirty
    jsr WriteBuffer
    jsr Jobs::Wait

    ;; TODO SCR1
    ;; Also: SCR1 (D4040)
    Clean:
    rts
.endproc

.endscope

.scope Relative continued

;; TODO SETLNK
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

;; TODO GETLNK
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

;; TODO NULLNK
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

;; TODO SET00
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

;; TODO CURBLK
;; Also: CURBLK (D4040)
.proc GetChannelBlock
    jsr FindReadChannel
.endproc

;; TODO GETHDR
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

;; TODO WRTAB
;; Also: WRTAB (D4040)
.proc WriteBlock
    lda #JOB_WRITE
    sta JobCommand
    bne StartBlockJob
.endproc

;; TODO RDAB
;; Also: RDAB (D4040)
.proc ReadBlock
    lda #JOB_READ
    sta JobCommand
    bne StartBlockJob
.endproc

;; TODO WRTOUT
;; Also: WRTOUT (D4040)
.proc WriteBuffer
    lda #JOB_WRITE
    sta JobCommand
    bne StartBlockJob::ClearDirty

    ;; TODO RDIN
    ;; Also: RDIN (D4040)
    TbdRdin:
    lda #JOB_READ
    sta JobCommand
    bne StartBlockJob::ClearDirty
.endproc

.endscope

.scope Relative continued

;; TODO WRTSS
;; Also: WRTSS (D4040)
.proc WriteSideSector
    lda #JOB_WRITE
    sta JobCommand
    bne ReadSideSector::SetCommand
.endproc

;; TODO RDSS
;; Also: RDSS (D4040)
.proc ReadSideSector
    lda #JOB_READ

    ;; TODO RDS5
    ;; Also: RDS5 (D4040)
    SetCommand:
    sta JobCommand
    ldx Channel
    lda ChannelSideSector,x
    tax
    bpl Files::StartBlockJob::Start ; was...bne sj30
.endproc

.endscope

.scope Files continued

;; TODO SJ10
;; Also: SJ10 (D4040)
.proc StartBlockJob
    jsr Jobs::SetHeader
    jsr GetActiveBuffer
    tax
    lda DriveNumber
    sta LastJobs,x

    ;; TODO SJ20
    ;; Also: SJ20 (D4040)
    ClearDirty:
    jsr MarkClean
    jsr GetActiveBuffer
    tax

    ;; TODO SJ30
    ;; Also: SJ30 (D4040)
    Start:
    jmp Jobs::StartOnLastDrive
.endproc

;; TODO RDLNK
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

;; TODO B0TOB0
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

    ;; TODO B02
    ;; Also: B02 (D4040)
    NextByte:
    lda (Temporary),y
    sta (Temporary + 2),y
    dey
    bpl NextByte
    rts
.endproc

;; TODO CLRBUF
;; Also: CLRBUF (D4040)
.proc ClearBuffer
    tay
    lda BufferPages,y
    sta Temporary + 1
    lda #0
    sta Temporary
    tay

    ;; TODO CB10
    ;; Also: CB10 (D4040)
    NextByte:
    sta (Temporary),y
    iny
    bne NextByte
    rts
.endproc

;; TODO SSSET
;; Also: SSSET (D4040)
.proc GetSideSectorNumber
    lda #0
    jsr PointAtSideSector
    ldy #2
    lda (BufferPointer),y
    rts
.endproc

;; TODO SSDIR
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

;; TODO SETSSP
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

;; TODO SSPOS
;; Also: SSPOS (D4040)
.proc PositionSideSector
    jsr TestSideSector
    bmi OutOfRange ; out of range
    bvc InRange ; er0:ok, in range
    ldx Channel ; er1: possibly in range
    lda ChannelSideSector,x
    jsr ReadLinkedSideSector ; read ss in
    jsr TestSideSector ; test again
    bpl InRange

    ;; TODO SSP10
    ;; Also: SSP10 (D4040)
    OutOfRange:
    jsr SeekEnd ; not in range,set end
    bit BitOverflow
    rts

    ;; TODO SSP20
    ;; Also: SSP20 (D4040)
    InRange:
    lda SideSectorIndex ; ok, set ptr w/ index
    jsr SetSideSectorPointer
    bit BitNeither
    rts
.endproc

;; TODO IBRD
;; Also: IBRD (D4040)
.proc ReadLinkedSideSector
    sta JobNumber
    lda #JOB_READ
    bne StartJob

    ;; TODO IBWT
    ;; Also: IBWT (D4040)
    TbdIbwt:
    sta JobNumber
    lda #JOB_WRITE

    ;; TODO IBOP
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

;; TODO GSSPNT
;; Also: GSSPNT (D4040)
.proc GetSideSectorPointer
    ldx Channel
    lda ChannelSideSector,x
    jmp Files::GetPointer::OfBuffer
.endproc

;; TODO SCAL1
;; Also: SCAL1 (D4040)
.proc CountBlocks
    lda #POINTERS_PER_SIDE_SECTOR
    jsr AddToCount ; add (#ss needed)*120

    ;; TODO SSCALC
    ;; Also: SSCALC (D4040)
    Start:
    dex
    bpl CountBlocks
    lda Temporary3 ; add (# ss indices needed)
    lsr a
    jsr AddToCount
    lda Temporary4 ; add (# ss blocks needed)
.endproc

;; TODO ADDT12
;; Also: ADDT12 (D4040)
.proc AddToCount
    clc ; add .a to t1,t2
    adc Temporary1
    sta Temporary1
    bcc Done
    inc Temporary2

    ;; TODO ADDRTS
    ;; Also: ADDRTS (D4040)
    Done:
    rts
.endproc

;; TODO SSTEST
;; Also: SSTEST (D4040)
.proc TestSideSector
    jsr GetSideSectorNumber ; set pointer & ss #
    cmp SideSectorNumber
    bne NotLoaded ; not this ss
    ldy SideSectorIndex
    lda (BufferPointer),y
    beq PastEnd
    bit BitNeither ; ok, resident
    rts

    ;; TODO ST10
    ;; Also: ST10 (D4040)
    PastEnd:
    bit BitNegative ; out of range, res
    rts

    ;; TODO ST20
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

    ;; TODO ST30
    ;; Also: ST30 (D4040)
    NoSuchSideSector:
    bit BitBoth ; way out of range
    rts

    ;; TODO ST40
    ;; Also: ST40 (D4040)
    Exists:
    bit BitOverflow ; not res, range???
    rts
.endproc

.endscope

.scope Files continued

;; TODO GETACT
;; Also: GETACT (D4040)
.proc GetActiveBuffer
    ldx Channel
    lda ChannelBuffer,x
    bpl StripDirty
    lda ChannelSecondBuffer,x

    ;; TODO GA1
    ;; Also: GA1 (D4040)
    StripDirty:
    and #$BF ; strip dirty bit
    rts
.endproc

;; TODO GAFLGS
;; Also: GAFLGS (D4040)
.proc GetActiveBufferState
    ldx Channel

    ;; TODO GA2
    ;; Also: GA2 (D4040)
    TbdGa2:
    stx ActiveBufferSlot ; save buf #
    lda ChannelBuffer,x
    bpl TestFlags
    txa
    clc
    adc #CHANNEL_COUNT
    sta ActiveBufferSlot
    lda ChannelSecondBuffer,x

    ;; TODO GA3
    ;; Also: GA3 (D4040)
    TestFlags:
    sta Temporary1
    and #$1F
    bit Temporary1
    rts
.endproc

.endscope

