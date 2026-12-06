; retrocore: style=strict
; COMMODORE 4040 DOS: STARTUP

;; TODO
;; Also: DCHKSM (D4040)
LowRomChecksum:
    .if REVISION = 1
    .byte $02
    .else
    .byte $25
    .endif
;; TODO
;; Also: CMDTBL (D4040)
CommandLetters:
    .byte "IVDMBUPCRSN"
;; TODO
;; Also: CJUMPL (D4040)
CommandRoutinesLow:
    .byte <Commands::Initialize, <Directory::Validate, <Commands::Duplicate
    .byte <Commands::Memory, <Commands::Block, <Commands::User
    .byte <Relative::PositionCommand
    .byte <Commands::Copy, <Commands::Rename, <Commands::Scratch, <Commands::New
    .assert * = CommandRoutinesLow + Commands::COUNT, "TODO"
;; TODO
;; Also: CJUMPH (D4040)
CommandRoutinesHigh:
    .byte >Commands::Initialize, >Directory::Validate, >Commands::Duplicate
    .byte >Commands::Memory, >Commands::Block, >Commands::User
    .byte >Relative::PositionCommand
    .byte >Commands::Copy, >Commands::Rename, >Commands::Scratch, >Commands::New
    .assert * = CommandRoutinesHigh + Commands::COUNT, "TODO"
    .byte %01010001
    .byte %11011101
    .byte %00011100
    .byte %10011110
    .byte %00011100
;; TODO
;; Also: TRKTBL (D4040)
ZoneLastTracks:
    .byte 17, 24, 30, 35
;; TODO
;; Also: MODLST (D4040)
FileModes:
    .byte "RWAM"
;; TODO
;; Also: TPLST (D4040)
OpenTypeLetters:
    .byte "DSPUL"
;; TODO
;; Also: TYPLST (D4040)
TypeFirstLetters:
    .byte "DSPUR"
;; TODO
;; Also: TP1LST (D4040)
TypeSecondLetters:
    .byte "EERSE"
;; TODO
;; Also: TP2LST (D4040)
TypeThirdLetters:
    .byte "LQGRL"
;; TODO
;; Also: ER00 (D4040)
BitZero:
    .byte 0
;; TODO
;; Also: ER0 (D4040)
BitNeither:
    .byte $3F
;; TODO
;; Also: ER1 (D4040)
BitOverflow:
    .byte $7F
;; TODO
;; Also: ER2 (D4040)
BitNegative:
    .byte $BF
;; TODO
;; Also: ER3 (D4040)
BitBoth:
    .byte $FF
;; TODO
;; Also: IPBM (D4040)
BamPages:
    .byte $41, $42
;; TODO
;; Also: SECTRK (D4040)
ControllerTables:
    .byte 17, 18, 19, 21, 9, 2, FORMAT_2040
    .byte 14, 15, 16, 18, 28, 30, FORMAT_2030
    .assert * = ControllerTables + CONTROLLER_TABLE_SIZE + CONTROLLER_TABLE_SIZE, "TODO"
.scope Format continued
.using Controller

;; TODO
;; Also: TABJMP (D4040)
.proc Stop
    sei
    lda #0
    sta $403
    jmp $FC04
.endproc

.endscope

.scope Startup continued

;; TODO
;; Also: PEZRO (D4040)
.proc BlinkFault
    ldx #0
    .byte $2C

    ;; TODO
    ;; Also: PERR (D4040)
    Numbered:
    ldx Temporary
    txs

    ;; TODO
    ;; Also: PE20 (D4040)
    Again:
    tsx

    ;; TODO
    ;; Also: PE30 (D4040)
    Blink:
    lda #LED_ERROR + LED_DRIVE0 + LED_DRIVE1
    sta Riot2PortB
    tya

    ;; TODO
    ;; Also: PD10 (D4040)
    OnOuter:
    clc

    ;; TODO
    ;; Also: PD20 (D4040)
    OnInner:
    adc #1
    bne OnInner
    dey
    bne OnOuter
    sty Riot2PortB

    ;; TODO
    ;; Also: PE40 (D4040)
    Pause:
    tya

    ;; TODO
    ;; Also: PD11 (D4040)
    OffOuter:
    clc

    ;; TODO
    ;; Also: PD21 (D4040)
    OffInner:
    adc #1
    bne OffInner
    dey
    bne OffOuter
    dex
    bpl Blink
    cpx #$FC
    bne Pause
    beq Again
.endproc

;; TODO
;; Also: DSKINT (D4040)
.proc Reset
    sei
    cld
    ldx #$FF
    stx Riot1PortB
    stx Riot1DirectionB
    inx
    stx Riot2PortB
    lda #IEEE_DAV_OUT + IEEE_EOI_OUT + IEEE_NRFD_OUT
    sta Riot2PortA
    lda #$1F
    sta Riot2DirectionA
    lda #LED_ERROR + LED_DRIVE0 + LED_DRIVE1
    sta Riot2DirectionB

    ;; TODO
    ;; Also: PU10 (D4040)
    FillZeroPage:
    txa
    sta $0,x
    inx
    bne FillZeroPage

    ;; TODO
    ;; Also: PU20 (D4040)
    CheckZeroPageByte:
    txa
    tay
    iny

    ;; TODO
    ;; Also: PU30 (D4040)
    CountUp:
    inc $0,x
    iny
    bne CountUp
    ldy $0,x
    iny
    bne BlinkFault
    inc $0,x
    bne BlinkFault
    inx
    bne CheckZeroPageByte

    ;; TODO
    ;; Also: RM10 (D4040)
    TestRom:
    inc Temporary
    stx Pointer + 1
    lda #0
    sta Pointer
    tay
    ldx #16
    clc

    ;; TODO
    ;; Also: RT10 (D4040)
    NextPage:
    dec Pointer + 1

    ;; TODO
    ;; Also: RT20 (D4040)
    AddByte:
    adc (Pointer),y
    iny
    bne AddByte
    dex
    bne NextPage
    adc #0
    tax
    cmp Pointer + 1

    ;; TODO
    ;; Also: PERR2 (D4040)
    ToBlinkFault:
    bne BlinkFault::Numbered
    cpx #$D0
    bne TestRom

    ;; TODO
    ;; Also: RCON1 (D4040)
    TbdRcon1:
    lda Format::Stop,y
    sta Buffers,y
    iny
    bne TbdRcon1
    lda #JOB_JUMP
    sta JobQueue
    inc Temporary

    ;; TODO
    ;; Also: CDELAY (D4040)
    TbdCdelay:
    iny
    bne TbdCdelay
    lda JobQueue
    beq TbdCr20
    dex
    bmi TbdCdelay
    bne ToBlinkFault

    ;; TODO
    ;; Also: CR20 (D4040)
    TbdCr20:
    lda #$10

    ;; TODO
    ;; Also: CR30 (D4040)
    TbdCr30:
    sta Pointer + 1
    inc Temporary

    ;; TODO
    ;; Also: RAMTST (D4040)
    TbdRamtst:
    ldx #4

    ;; TODO
    ;; Also: RA10 (D4040)
    FillRam:
    tya
    clc
    adc Pointer + 1
    sta (Pointer),y
    iny
    bne FillRam
    inc Pointer + 1
    dex
    bne FillRam
    ldx #4

    ;; TODO
    ;; Also: RA30 (D4040)
    CheckRamPage:
    dec Pointer + 1

    ;; TODO
    ;; Also: RA40 (D4040)
    CheckRamByte:
    dey
    tya
    clc
    adc Pointer + 1
    cmp (Pointer),y
    bne ToBlinkFault
    eor #$FF
    sta (Pointer),y
    eor (Pointer),y
    sta (Pointer),y
    bne ToBlinkFault
    tya
    bne CheckRamByte
    dex
    bne CheckRamPage
    lda Pointer + 1
    clc
    adc #$10
    cmp #$50
    bne TbdCr30

    ;; TODO
    ;; Also: DIAGOK (D4040)
    Initialize:
    ldx #$FF
    txs
    lda Riot2PortB
    and #255 - LED_ERROR - LED_DRIVE0 - LED_DRIVE1
    sta Riot2PortB
    lda Riot2PortB
    and #7
    ora #$48
    sta Ieee::TalkAddress
    eor #$60
    sta Ieee::ListenAddress

    ;; TODO
    ;; Also: INTTAB (D4040)
    TbdInttab:
    ldx #0
    ldy #0

    ;; TODO
    ;; Also: INTT1 (D4040)
    NextBuffer:
    lda #0
    sta BufferPositions,x
    inx
    lda BufferPages,y
    sta BufferPositions,x
    inx
    iny
    cpy #BUFFER_COUNT + 2
    bne NextBuffer
    lda #<CommandBuffer
    sta BufferPositions,x
    inx
    lda #>CommandBuffer
    sta BufferPositions,x
    inx
    lda #<ErrorBuffer
    sta BufferPositions,x
    inx
    lda #>ErrorBuffer
    sta BufferPositions,x
    lda #$FF
    ldx #LAST_SECONDARY

    ;; TODO
    ;; Also: DSKIN1 (D4040)
    ClearChannelTable:
    sta SecondaryChannels,x
    dex
    bpl ClearChannelTable
    ldx #CHANNEL_COUNT - 1

    ;; TODO
    ;; Also: DSKIN2 (D4040)
    FreeBuffers:
    sta ChannelBuffer,x
    sta ChannelSecondBuffer,x
    sta ChannelSideSector,x
    dex
    bpl FreeBuffers
    lda #BUFFER_COUNT + 2
    sta ChannelBuffer + COMMAND_CHANNEL
    lda #BUFFER_COUNT + 3
    sta ChannelBuffer + MESSAGE_CHANNEL
    lda #MESSAGE_CHANNEL
    sta SecondaryChannels + MESSAGE_SECONDARY
    lda #COMMAND_CHANNEL + $80
    sta SecondaryChannels + COMMAND_SECONDARY
    lda #FREE_CHANNELS
    sta FreeChannels
    lda #CHANNEL_LISTEN
    sta ChannelStatus + COMMAND_CHANNEL
    lda #CHANNEL_TALK
    sta ChannelStatus + MESSAGE_CHANNEL
    lda #0
    sta BuffersInUse
    lda #$F0
    sta BuffersInUse + 1
    jsr Commands::User::Reset
    lda #<Initialize
    sta NmiVector
    lda #>Initialize
    sta NmiVector + 1
    lda #10
    sta SectorInterleave
    sta Jobs::Retries
.endproc

;; TODO
;; Also: SETSEC (D4040)
.proc SetControllerTables
    lda ControllerId
    ldx #0
    cmp #CONTROLLER_2040
    beq TbdSets30

    ;; TODO
    ;; Also: SETS10 (D4040)
    TbdSets10:
    ldx #CONTROLLER_TABLE_SIZE
    cmp #CONTROLLER_2030
    beq TbdSets30

    ;; TODO
    ;; Also: SETS20 (D4040)
    TbdSets20:
    inc Temporary
    jmp BlinkFault::Numbered

    ;; TODO
    ;; Also: SETS30 (D4040)
    TbdSets30:
    ldy #0

    ;; TODO
    ;; Also: SETS40 (D4040)
    TbdSets40:
    lda ControllerTables,x
    sta SectorsPerTrack,y
    inx
    iny
    cpy #CONTROLLER_TABLE_SIZE
    bne TbdSets40

    ;; TODO
    ;; Also: SETERR (D4040)
    TbdSeterr:
    lda #$73
    jsr Errors::SetMessageWithoutBlock
.endproc

;; TODO
;; Also: PONBMP (D4040)
.proc BumpBothDrives
    lda #1
    sta $1023
    sta $102B
    .if REVISION = 1
    lda #$C0
    sta $1003
    lda #$C1
    sta $1004
    sta Riot2RisingEdgeInterrupt
    .else
    ldx #$C0
    stx $1003
    inx
    stx $1004
    stx Riot2RisingEdgeInterrupt
    .endif
.endproc

.endscope

.scope Idle continued

;; TODO
;; Also: IDLE (D4040)
.proc Loop
    lda CommandWaiting
    beq Scan
    sei
    lda #0
    sta CommandWaiting
    sta NmiDebounce
    jsr Commands::Execute

    ;; TODO
    ;; Also: IDLE2 (D4040)
    Scan:
    cli
    lda #14
    sta Temporary + 3
    lda #0
    sta Temporary
    sta Temporary + 1

    ;; TODO
    ;; Also: FILO1 (D4040)
    TbdFilo1:
    ldx Temporary + 3
    lda SecondaryChannels,x
    cmp #$FF
    beq TbdFilo2
    and #$3F
    sta Channel
    jsr Files::GetActiveBuffer
    tax
    lda LastJobs,x
    and #1
    tax
    inc Temporary,x

    ;; TODO
    ;; Also: FILO2 (D4040)
    TbdFilo2:
    dec Temporary + 3
    bpl TbdFilo1

    ;; TODO
    ;; Also: TSTFIL (D4040)
    ScanJobs:
    ldy #BUFFER_COUNT - 1

    ;; TODO
    ;; Also: FIL5 (D4040)
    TbdFil5:
    lda JobQueue,y
    bpl TbdFil6
    and #1
    tax
    inc Temporary,x

    ;; TODO
    ;; Also: FIL6 (D4040)
    TbdFil6:
    dey
    bpl TbdFil5
    lda Riot2PortB
    and #255 - LED_DRIVE1 - LED_DRIVE0
    pha
    lda Temporary
    beq TbdFilo3
    pla
    ora #LED_DRIVE0
    pha

    ;; TODO
    ;; Also: FILO3 (D4040)
    TbdFilo3:
    lda Temporary + 1
    beq TbdFilo4
    pla
    ora #LED_DRIVE1
    pha

    ;; TODO
    ;; Also: FILO4 (D4040)
    TbdFilo4:
    pla
    sta Riot2PortB
    jmp Scan
.endproc

.endscope

