; retrocore: style=strict
; COMMODORE 4040 DOS: STARTUP

;; TODO DCHKSM
;; Also: DCHKSM (D4040)
LowRomChecksum:
    .if REVISION = 1
    .byte $02
    .else
    .byte $25
    .endif
;; TODO CMDTBL
;; Also: CMDTBL (D4040)
CommandLetters:
    .byte "IVDMBUPCRSN"
;; TODO CJUMPL
;; Also: CJUMPL (D4040)
CommandRoutinesLow:
    .byte <Commands::Initialize, <Directory::Validate, <Commands::Duplicate
    .byte <Commands::Memory, <Commands::Block, <Commands::User
    .byte <Relative::PositionCommand
    .byte <Commands::Copy, <Commands::Rename, <Commands::Scratch, <Commands::New
    .assert * = CommandRoutinesLow + Commands::COUNT, "TODO"
;; TODO CJUMPH
;; Also: CJUMPH (D4040)
CommandRoutinesHigh:
    .byte >Commands::Initialize, >Directory::Validate, >Commands::Duplicate
    .byte >Commands::Memory, >Commands::Block, >Commands::User
    .byte >Relative::PositionCommand
    .byte >Commands::Copy, >Commands::Rename, >Commands::Scratch, >Commands::New
    .assert * = CommandRoutinesHigh + Commands::COUNT, "TODO"
    .byte %01010001 ; dskcpy
    .byte %11011101 ; rename
    .byte %00011100 ; scratch
    .byte %10011110 ; new
    .byte %00011100 ; load
;; TODO TRKTBL
;; Also: TRKTBL (D4040)
ZoneLastTracks:
    .byte 17, 24, 30, 35 ; trk/group table
;; TODO MODLST
;; Also: MODLST (D4040)
FileModes:
    .byte "RWAM" ; mode table
;; TODO TPLST
;; Also: TPLST (D4040)
OpenTypeLetters:
    .byte "DSPUL"
;; TODO TYPLST
;; Also: TYPLST (D4040)
TypeFirstLetters:
    .byte "DSPUR" ; del, seq, prog, user, relative
;; TODO TP1LST
;; Also: TP1LST (D4040)
TypeSecondLetters:
    .byte "EERSE"
;; TODO TP2LST
;; Also: TP2LST (D4040)
TypeThirdLetters:
    .byte "LQGRL"
;; TODO ER00
;; Also: ER00 (D4040)
BitZero:
    .byte 0
;; TODO ER0
;; Also: ER0 (D4040)
BitNeither:
    .byte $3F
;; TODO ER1
;; Also: ER1 (D4040)
BitOverflow:
    .byte $7F
;; TODO ER2
;; Also: ER2 (D4040)
BitNegative:
    .byte $BF
;; TODO ER3
;; Also: ER3 (D4040)
BitBoth:
    .byte $FF
;; TODO IPBM
;; Also: IPBM (D4040)
BamPages:
    .byte $41, $42
;; TODO SECTRK
;; Also: SECTRK (D4040)
ControllerTables:
    .byte 17, 18, 19, 21, 9, 2, FORMAT_2040
    .byte 14, 15, 16, 18, 28, 30, FORMAT_2030
    .assert * = ControllerTables + CONTROLLER_TABLE_SIZE + CONTROLLER_TABLE_SIZE, "TODO"
.scope Format continued
.using Controller

;; TODO TABJMP
;; Also: TABJMP (D4040)
.proc Stop
    sei
    lda #0
    sta $403
    jmp $FC04 ; jmp to wait loop
.endproc

.endscope

.scope Startup continued

;; TODO PEZRO
;; Also: PEZRO (D4040)
.proc BlinkFault
    ldx #0 ; error #1 for zero page
    .byte $2C ; skip next two bytes

    ;; TODO PERR
    ;; Also: PERR (D4040)
    Numbered:
    ldx Temporary ; get error #
    txs ; use stack as storage reg.

    ;; TODO PE20
    ;; Also: PE20 (D4040)
    Again:
    tsx ; restore error #

    ;; TODO PE30
    ;; Also: PE30 (D4040)
    Blink:
    lda #LED_ERROR + LED_DRIVE0 + LED_DRIVE1
    sta Riot2PortB ; turn on all three leds
    tya ; clear inner ctr

    ;; TODO PD10
    ;; Also: PD10 (D4040)
    OnOuter:
    clc

    ;; TODO PD20
    ;; Also: PD20 (D4040)
    OnInner:
    adc #1 ; count inner ctr
    bne OnInner
    dey ; done ?
    bne OnOuter ; no
    sty Riot2PortB ; turn off all leds

    ;; TODO PE40
    ;; Also: PE40 (D4040)
    Pause:
    tya ; clear inner ctr

    ;; TODO PD11
    ;; Also: PD11 (D4040)
    OffOuter:
    clc

    ;; TODO PD21
    ;; Also: PD21 (D4040)
    OffInner:
    adc #1 ; count inner ctr
    bne OffInner
    dey ; done ?
    bne OffOuter ; no
    dex ; blinked # ?
    bpl Blink ; no - blink again
    cpx #$FC ; waited between counts ?
    bne Pause ; no
    beq Again ; always - all again
.endproc

;; TODO DSKINT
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

    ;; TODO PU10
    ;; Also: PU10 (D4040)
    FillZeroPage:
    txa ; fill z-page accend pattern
    sta $0,x
    inx
    bne FillZeroPage

    ;; TODO PU20
    ;; Also: PU20 (D4040)
    CheckZeroPageByte:
    txa ; get x into y
    tay
    iny ; start y ctr one ahead of memory

    ;; TODO PU30
    ;; Also: PU30 (D4040)
    CountUp:
    inc $0,x ; bump memory around to $ff
    iny ; bump y around to $00
    bne CountUp ; not there yet
    ldy $0,x ; check if memory at $ff
    iny
    bne BlinkFault ; no - show error #
    inc $0,x ; yes - bump memory to $00
    bne BlinkFault ; not zero - show error #
    inx ; next memory location
    bne CheckZeroPageByte

    ;; TODO RM10
    ;; Also: RM10 (D4040)
    TestRom:
    inc Temporary ; next error #
    stx Pointer + 1 ; save page, start x=0
    lda #0
    sta Pointer ; zero lo indirect
    tay
    ldx #16 ; 16 pages in 4k rom
    clc

    ;; TODO RT10
    ;; Also: RT10 (D4040)
    NextPage:
    dec Pointer + 1 ; do it backwards

    ;; TODO RT20
    ;; Also: RT20 (D4040)
    AddByte:
    adc (Pointer),y ; total checksum in a
    iny
    bne AddByte
    dex
    bne NextPage
    adc #0 ; add in last carry
    tax ; save lower page in x
    cmp Pointer + 1 ; correct ?

    ;; TODO PERR2
    ;; Also: PERR2 (D4040)
    ToBlinkFault:
    bne BlinkFault::Numbered ; no - show error number
    cpx #$D0 ; done all three ?
    bne TestRom ; no

    ;; TODO RCON1
    ;; Also: RCON1 (D4040)
    TbdRcon1:
    lda Format::Stop,y ; transfer jmp to wait loop
    sta Buffers,y
    iny
    bne TbdRcon1
    lda #JOB_JUMP
    sta JobQueue ; send contrlr away
    inc Temporary

    ;; TODO CDELAY
    ;; Also: CDELAY (D4040)
    TbdCdelay:
    iny
    bne TbdCdelay
    lda JobQueue
    beq TbdCr20
    dex
    bmi TbdCdelay
    bne ToBlinkFault

    ;; TODO CR20
    ;; Also: CR20 (D4040)
    TbdCr20:
    lda #$10 ; start of 1st block

    ;; TODO CR30
    ;; Also: CR30 (D4040)
    TbdCr30:
    sta Pointer + 1 ; save page #
    inc Temporary ; bump error #

    ;; TODO RAMTST
    ;; Also: RAMTST (D4040)
    TbdRamtst:
    ldx #4 ; save page count

    ;; TODO RA10
    ;; Also: RA10 (D4040)
    FillRam:
    tya ; fill with adr sensitive pattern
    clc
    adc Pointer + 1
    sta (Pointer),y
    iny
    bne FillRam
    inc Pointer + 1
    dex
    bne FillRam
    ldx #4 ; restore page count

    ;; TODO RA30
    ;; Also: RA30 (D4040)
    CheckRamPage:
    dec Pointer + 1 ; check pattern backwards

    ;; TODO RA40
    ;; Also: RA40 (D4040)
    CheckRamByte:
    dey
    tya ; gen pattern again
    clc
    adc Pointer + 1
    cmp (Pointer),y ; ok ?
    bne ToBlinkFault ; no - show error #
    eor #$FF ; yes - test inverse pattern
    sta (Pointer),y
    eor (Pointer),y ; ok ?
    sta (Pointer),y ; leave memory zero
    bne ToBlinkFault ; no - show error #
    tya
    bne CheckRamByte
    dex
    bne CheckRamPage
    lda Pointer + 1 ; get first page of block
    clc
    adc #$10 ; no - next block
    cmp #$50 ; done ?
    bne TbdCr30 ; no

    ;; TODO DIAGOK
    ;; Also: DIAGOK (D4040)
    Initialize:
    ldx #$FF
    txs
    lda Riot2PortB ; clear leds
    and #255 - LED_ERROR - LED_DRIVE0 - LED_DRIVE1
    sta Riot2PortB
    lda Riot2PortB ; compute primary addr
    and #7
    ora #$48 ; talk address
    sta Ieee::TalkAddress
    eor #$60 ; listen address
    sta Ieee::ListenAddress

    ;; TODO INTTAB
    ;; Also: INTTAB (D4040)
    TbdInttab:
    ldx #0
    ldy #0

    ;; TODO INTT1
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
    lda #<CommandBuffer ; set pntr to cmdbuf
    sta BufferPositions,x
    inx
    lda #>CommandBuffer
    sta BufferPositions,x
    inx
    lda #<ErrorBuffer ; set pntr to errbuf
    sta BufferPositions,x
    inx
    lda #>ErrorBuffer
    sta BufferPositions,x
    lda #$FF
    ldx #LAST_SECONDARY

    ;; TODO DSKIN1
    ;; Also: DSKIN1 (D4040)
    ClearChannelTable:
    sta SecondaryChannels,x
    dex
    bpl ClearChannelTable
    ldx #CHANNEL_COUNT - 1

    ;; TODO DSKIN2
    ;; Also: DSKIN2 (D4040)
    FreeBuffers:
    sta ChannelBuffer,x ; set buffers as unused
    sta ChannelSecondBuffer,x
    sta ChannelSideSector,x
    dex
    bpl FreeBuffers
    lda #BUFFER_COUNT + 2 ; set buffer pointers
    sta ChannelBuffer + COMMAND_CHANNEL
    lda #BUFFER_COUNT + 3
    sta ChannelBuffer + MESSAGE_CHANNEL
    lda #MESSAGE_CHANNEL
    sta SecondaryChannels + MESSAGE_SECONDARY
    lda #COMMAND_CHANNEL + $80
    sta SecondaryChannels + COMMAND_SECONDARY
    lda #FREE_CHANNELS ; lindx 0 to 5 free
    sta FreeChannels
    lda #CHANNEL_LISTEN
    sta ChannelStatus + COMMAND_CHANNEL
    lda #CHANNEL_TALK
    sta ChannelStatus + MESSAGE_CHANNEL
    lda #0
    sta BuffersInUse
    lda #$F0
    sta BuffersInUse + 1
    jsr Commands::User::Reset ; init user jmp
    lda #<Initialize
    sta NmiVector
    lda #>Initialize
    sta NmiVector + 1
    lda #10 ; set up sector offset
    sta SectorInterleave
    sta Jobs::Retries
.endproc

;; TODO SETSEC
;; Also: SETSEC (D4040)
.proc SetControllerTables
    lda ControllerId ; look at ct id byte
    ldx #0 ; load index for 2040
    cmp #CONTROLLER_2040 ; is it the 2040?
    beq TbdSets30 ; jmp to load table

    ;; TODO SETS10
    ;; Also: SETS10 (D4040)
    TbdSets10:
    ldx #CONTROLLER_TABLE_SIZE ; load index for 2030
    cmp #CONTROLLER_2030
    beq TbdSets30 ; jmp to load table

    ;; TODO SETS20
    ;; Also: SETS20 (D4040)
    TbdSets20:
    inc Temporary
    jmp BlinkFault::Numbered ; not a good controller

    ;; TODO SETS30
    ;; Also: SETS30 (D4040)
    TbdSets30:
    ldy #0 ; set up table

    ;; TODO SETS40
    ;; Also: SETS40 (D4040)
    TbdSets40:
    lda ControllerTables,x ; load #sectors
    sta SectorsPerTrack,y ; store in table
    inx
    iny
    cpy #CONTROLLER_TABLE_SIZE ; done yet?
    bne TbdSets40 ; not yet

    ;; TODO SETERR
    ;; Also: SETERR (D4040)
    TbdSeterr:
    lda #$73
    jsr Errors::SetMessageWithoutBlock
.endproc

;; TODO PONBMP
;; Also: PONBMP (D4040)
.proc BumpBothDrives
    lda #1
    sta $1023
    sta $102B ; init track in hdr
    .if REVISION = 1
    lda #$C0
    sta $1003
    lda #$C1
    sta $1004 ; do the bumps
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

;; TODO IDLE
;; Also: IDLE (D4040)
.proc Loop
    lda CommandWaiting ; test for pending command
    beq Scan ; no command waiting
    sei
    lda #0
    sta CommandWaiting
    sta NmiDebounce ; clear debounce
    jsr Commands::Execute ; parse and xeq command

    ;; TODO IDLE2
    ;; Also: IDLE2 (D4040)
    Scan:
    cli ; test for drive running or openfile
    lda #14
    sta Temporary + 3
    lda #0 ; if file open, turn on act led
    sta Temporary
    sta Temporary + 1

    ;; TODO FILO1
    ;; Also: FILO1 (D4040)
    TbdFilo1:
    ldx Temporary + 3 ; look thru lintab
    lda SecondaryChannels,x ; for active file
    cmp #$FF
    beq TbdFilo2
    and #$3F
    sta Channel
    jsr Files::GetActiveBuffer
    tax
    lda LastJobs,x ; determine which drv it is on
    and #1
    tax
    inc Temporary,x

    ;; TODO FILO2
    ;; Also: FILO2 (D4040)
    TbdFilo2:
    dec Temporary + 3 ; set flag indicating drv
    bpl TbdFilo1 ; has file open

    ;; TODO TSTFIL
    ;; Also: TSTFIL (D4040)
    ScanJobs:
    ldy #BUFFER_COUNT - 1 ; look thru job que for

    ;; TODO FIL5
    ;; Also: FIL5 (D4040)
    TbdFil5:
    lda JobQueue,y ; for jobs still running
    bpl TbdFil6
    and #1
    tax
    inc Temporary,x ; set flag indicating drive

    ;; TODO FIL6
    ;; Also: FIL6 (D4040)
    TbdFil6:
    dey ; is active
    bpl TbdFil5
    lda Riot2PortB
    and #255 - LED_DRIVE1 - LED_DRIVE0
    pha
    lda Temporary
    beq TbdFilo3
    pla ; turn on led if drive flag
    ora #LED_DRIVE0 ; if not 0
    pha

    ;; TODO FILO3
    ;; Also: FILO3 (D4040)
    TbdFilo3:
    lda Temporary + 1
    beq TbdFilo4
    pla
    ora #LED_DRIVE1
    pha

    ;; TODO FILO4
    ;; Also: FILO4 (D4040)
    TbdFilo4:
    pla
    sta Riot2PortB
    jmp Scan ; back to top of lop
.endproc

.endscope

