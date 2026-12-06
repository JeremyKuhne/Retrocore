; retrocore: style=strict
; COMMODORE 4040 DOS: THE ROM'S TABLES, START-UP AND THE IDLE LOOP ($D2A0-$D50A; $D2A0-$D509 IN REVISION 2)
;
; The ROM's tables (the commands', the modes' and the types', the controllers'), the controller's stop routine, the
; reset with its self-test and the set-up of the DOS's tables, and the idle loop the DOS waits in.

;; The $D000 chip's checksum byte, chosen so that the start-up's sum of the chip's bytes (<Startup::Reset::TestRom>)
;; comes to the chip's first page, $D0. Each revision's chip has its own.
;; Also: DCHKSM (D4040)
LowRomChecksum:
    .if REVISION = 1
    .byte $02
    .else
    .byte $25
    .endif

;; The commands' letters, IVDMBUPCRSN; the parser's command number is the index: I initialize, V validate, D
;; duplicate, M memory, B block, U user, P position, C copy, R rename, S scratch, N new.
;; Also: CMDTBL (D4040)
CommandLetters:
    .byte "IVDMBUPCRSN"

;; Each command's routine, low bytes.
;; Also: CJUMPL (D4040)
CommandRoutinesLow:
    .byte <Commands::Initialize, <Directory::Validate, <Commands::Duplicate
    .byte <Commands::Memory, <Commands::Block, <Commands::User
    .byte <Relative::PositionCommand
    .byte <Commands::Copy, <Commands::Rename, <Commands::Scratch, <Commands::New
    .assert * = CommandRoutinesLow + Commands::COUNT, "A routine for each of the command table's letters."

;; And high bytes.
;; Also: CJUMPH (D4040)
CommandRoutinesHigh:
    .byte >Commands::Initialize, >Directory::Validate, >Commands::Duplicate
    .byte >Commands::Memory, >Commands::Block, >Commands::User
    .byte >Relative::PositionCommand
    .byte >Commands::Copy, >Commands::Rename, >Commands::Scratch, >Commands::New
    .assert * = CommandRoutinesHigh + Commands::COUNT, "A routine for each of the command table's letters."

;; The patterns of the commands that take names: copy, rename, scratch and new, then LOAD's. Each byte holds the bits of
;; <Commands::Structure> that the command forbids, which the parser checks (<Commands::ParseNames>). The bits are: 7 a
;; pattern in the first names, 6 more than one first name, 5 first names given; 3 a pattern in the second names, 2 more
;; than one second name, 1 second names given; 0 no second names. Bit 4, set in some patterns, is never set in the
;; structure. <PATTERN_ORIGIN> indexes the table by the command's number.
CommandPatterns:
    .byte %01010001
    .byte %11011101
    .byte %00011100
    .byte %10011110
    .byte %00011100

;; Where <CommandPatterns> would start if it held a pattern for command 0, so that the command's number indexes the
;; table (LOAD's is <Commands::LOAD_STRUCTURE>, 11): the table's address less 7, copy's number. The listing's STRUCT
;; is this address, the byte after copy's pattern less <Commands::FIRST_PARSED>; its bytes are the end of
;; <CommandRoutinesHigh>.
;; Also: STRUCT (D4040)
PATTERN_ORIGIN = CommandPatterns + 1 - Commands::FIRST_PARSED

;; The last track of each zone, 17, 24, 30 and 35. Nothing reads it; <SectorsOnTrack> uses <ZoneLimits>.
;; Also: TRKTBL (D4040)
ZoneLastTracks:
    .byte 17, 24, 30, 35

;; OPEN's modes: R, W, A, M.
;; Also: MODLST (D4040)
FileModes:
    .byte "RWAM"

;; The types OPEN takes: D, S, P, U, L.
;; Also: TPLST (D4040)
OpenTypeLetters:
    .byte "DSPUL"

;; The types' names' first letters, DSPUR (DEL, SEQ, PRG, USR, REL)...
;; Also: TYPLST (D4040)
TypeFirstLetters:
    .byte "DSPUR"

;; ...second, EERSE...
;; Also: TP1LST (D4040)
TypeSecondLetters:
    .byte "EERSE"

;; ...and third, LQGRL.
;; Also: TP2LST (D4040)
TypeThirdLetters:
    .byte "LQGRL"

; Bytes for BIT to test, which sets negative and overflow from a byte's bits 7 and 6 and zero from the AND with A: a
; routine ends with one to return its answer in the flags.

;; 0: BIT clears negative and overflow and sets zero.
;; Also: ER00 (D4040)
BitZero:
    .byte 0

;; $3F: BIT clears negative and overflow.
;; Also: ER0 (D4040)
BitNeither:
    .byte $3F

;; $7F: overflow set, negative clear.
;; Also: ER1 (D4040)
BitOverflow:
    .byte $7F

;; $BF: negative set, overflow clear.
;; Also: ER2 (D4040)
BitNegative:
    .byte $BF

;; $FF: negative and overflow set.
;; Also: ER3 (D4040)
BitBoth:
    .byte $FF

;; Each drive's BAM page: $41 for drive 0 (<Drive0Bam>), $42 for drive 1 (<Drive1Bam>).
;; Also: IPBM (D4040)
BamPages:
    .byte $41, $42

;; The controllers' tables, a row of <CONTROLLER_TABLE_SIZE> bytes each, one of which the start-up copies to
;; <SectorsPerTrack> (<Startup::SetControllerTables>): the sectors on a track in each zone, innermost first, then the
;; gap after a header, the smallest gap count after each sector, and the format's letter. The first row is the 2040's
;; and 4040's (17, 18, 19 and 21 sectors, "A"), the second for the controller the listing calls the 2030's (14, 15, 16
;; and 18, "B").
;; Also: SECTRK (D4040)
ControllerTables:
    .byte 17, 18, 19, 21, 9, 2, FORMAT_2040
    .byte 14, 15, 16, 18, 28, 30, FORMAT_2030
    .assert * = ControllerTables + CONTROLLER_TABLE_SIZE + CONTROLLER_TABLE_SIZE, "Two controllers' tables."

; The Format family's second piece: the stop routine, which the start-up copies to buffer 0 for the controller.
.scope Format continued
.using Controller

;; The controller's stop: 6504 code that <Startup::Reset> copies, with the bytes after it, to buffer 0 and runs as a
;; jump job before it tests the shared RAM. It clears job 0's queue byte, which tells the DOS the controller answered,
;; then waits with interrupts off in the controller ROM's halt loop (<Controller::HaltEntry>) until the RAM test leaves
;; <Controller::ControllerId> 0, when the controller falls into its reset and starts afresh. <Commands::Format>'s copy
;; puts its first eight bytes at $07F8 too (the copy ends before its last), where nothing runs it.
;; Also: TABJMP (D4040), ROM1 (D4040)
.proc Stop
    sei
    lda #0
    sta Controller::JobQueue
    jmp Controller::HaltEntry
.endproc

.endscope

; Start-up's first piece: the self-test, the reset and the set-up. The NMI's entry is with the vectors.
.scope Startup continued

;; The self-test's error number: 0 for the zero page, then one more for each test begun, which <BlinkFault> blinks.
FaultNumber = Temporary

;; Shows a self-test's failure, forever: it blinks all three LEDs (the error LED and both drives') the error number plus
;; one times, a third of a second on and a third off at 1 MHz, stays dark three periods more, and blinks it again. The
;; stack pointer holds the number, so the blinking uses no RAM, which may be what failed. Never returns. The blinks:
;; - 1: the zero page.
;; - 2, 3 and 4: the ROM at $F000, $E000 and $D000 (its checksum).
;; - 5: the controller, which didn't answer.
;; - 6, 7, 8 and 9: the shared RAM at $1000, $2000, $3000 and $4000.
;; - 10: a controller whose ID is neither of the two known. After UI or U9, which skip the self-test, the blinks are
;;   two more than whatever <Temporary> held instead.
;; In: Y = the first delay's count (any)
;; Entry:
;;   Numbered = blinks <FaultNumber>
;; Also: PEZRO (D4040)
.proc BlinkFault
    ldx #0
    .byte OPCODE_BIT                ; BIT absolute takes Numbered's LDX as its operand

    ;; Blinks <FaultNumber>.
    ;; Also: PERR (D4040)
    Numbered:
    ldx FaultNumber
    txs

    ;; The number again, for each round.
    ;; Also: PE20 (D4040)
    Again:
    tsx

    ;; One blink: all three LEDs on for 256 counts of 256.
    ;; Also: PE30 (D4040)
    Blink:
    lda #LED_ERROR + LED_DRIVE0 + LED_DRIVE1
    sta Riot2PortB
    tya

    ;; Counts A up to 0, Y times (256 once Y is 0).
    ;; Also: PD10 (D4040)
    OnOuter:
    clc

    ;; The count up.
    ;; Also: PD20 (D4040)
    OnInner:
    adc #1
    bne OnInner
    dey
    bne OnOuter

    ; The LEDs off (Y is 0).
    sty Riot2PortB

    ;; Then as long off.
    ;; Also: PE40 (D4040)
    Pause:
    tya

    ;; Counts A up to 0, 256 times.
    ;; Also: PD11 (D4040)
    OffOuter:
    clc

    ;; The count up.
    ;; Also: PD21 (D4040)
    OffInner:
    adc #1
    bne OffInner
    dey
    bne OffOuter

    ; The next blink, until the number plus one have blinked; then three more pauses (X from $FF to $FC) between the
    ; rounds.
    dex
    bpl Blink
    cpx #$FC
    bne Pause
    beq Again
.endproc

;; Starts the DOS from power-on, the processor's reset: sets the RIOTs' ports, tests the zero page, the ROMs, the
;; controller and the shared RAM (blinking the LEDs forever at a failure, <BlinkFault>), then sets up the DOS's
;; tables. The controller starts on its own at the same time, from its own ROM, so the test of the controller is a
;; handshake: the DOS copies the controller's stop routine (<Format::Stop>) to buffer 0 and gives it a jump job; the
;; routine ends the job and parks the controller in its ROM, where it waits while <ControllerId> is non-zero. The test
;; of the first shared RAM leaves it zero, which lets the controller restart from its reset, clearing the job queue and
;; writing its ID, which <SetControllerTables> then checks. Never returns: it falls through the set-up into the idle
;; loop (<Idle::Loop>).
;; Entry:
;;   Initialize = sets up the tables without the self-test; <NmiVector> points here, for UI and U9
;; Also: DSKINT (D4040)
.proc Reset
    sei
    cld

    ; The bus's lines let go: the data lines high and driven, DAV, EOI and NRFD high, NDAC not pulled, ATNA clear; and
    ; the LEDs off.
    ldx #$FF
    stx Riot1PortB
    stx Riot1DirectionB
    inx
    stx Riot2PortB
    lda #IEEE_DAV_OUT + IEEE_EOI_OUT + IEEE_NRFD_OUT
    sta Riot2PortA
    lda #IEEE_ATN_ACKNOWLEDGE + IEEE_NDAC_OUT + IEEE_NRFD_OUT + IEEE_EOI_OUT + IEEE_DAV_OUT
    sta Riot2DirectionA
    lda #LED_ERROR + LED_DRIVE0 + LED_DRIVE1
    sta Riot2DirectionB

    ;; The zero page test: each byte is first set to its own address...
    ;; Also: PU10 (D4040)
    FillZeroPage:
    txa
    sta $0,x
    inx
    bne FillZeroPage

    ;; ...then counted up to $FF, checked, and one more to 0, so the zero page ends clear (<FaultNumber> 0 with it).
    ;; Also: PU20 (D4040)
    CheckZeroPageByte:
    txa
    tay
    iny

    ;; Increments the byte until Y, one ahead of it, wraps.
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

    ;; Tests a 4 KB ROM chip, from the one at $F000 down to $D000: sums its bytes from its last page down, adding each
    ;; carry back in, and the sum must be the chip's first page (its checksum byte makes it so).
    ;; In: X = the page after the chip, 0 for the first
    ;; Also: RM10 (D4040)
    TestRom:
    inc FaultNumber
    stx Pointer + 1
    lda #0
    sta Pointer
    tay
    ldx #16
    clc

    ;; The chip's next page down.
    ;; Also: RT10 (D4040)
    NextPage:
    dec Pointer + 1

    ;; Adds the page's bytes.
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

    ;; Blinks <FaultNumber> if not equal.
    ;; Also: PERR2 (D4040)
    ToBlinkFault:
    bne BlinkFault::Numbered
    cpx #$D0
    bne TestRom

    ;; The controller's test: <Format::Stop>'s page to buffer 0 (Y is 0)...
    ;; Also: RCON1 (D4040)
    CopyStop:
    lda Format::Stop,y
    sta Buffers,y
    iny
    bne CopyStop

    ; ...and a jump job for it.
    lda #JOB_JUMP
    sta JobQueue
    inc FaultNumber

    ;; Waits about a tenth of a second for the job's byte to clear: X counts from $D0 (the last ROM's page) down past
    ;; $80, a pass of 256 counts each.
    ;; Also: CDELAY (D4040)
    WaitForController:
    iny
    bne WaitForController
    lda JobQueue
    beq TestRam
    dex
    bmi WaitForController
    bne ToBlinkFault

    ;; The shared RAM's test, its four 1 KB chips from $1000.
    ;; Also: CR20 (D4040)
    TestRam:
    lda #$10

    ;; Tests the chip at page A.
    ;; Also: CR30 (D4040)
    NextChip:
    sta Pointer + 1
    inc FaultNumber

    ;; Fills its four pages with each byte's offset plus its page...
    ;; Also: RAMTST (D4040)
    FillChip:
    ldx #4

    ;; Fills a byte, and the next page after 256.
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

    ;; ...then, from the top down, checks each byte, writes its inverse and checks that, and leaves it 0.
    ;; Also: RA30 (D4040)
    CheckRamPage:
    dec Pointer + 1

    ;; Checks a byte, downward.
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

    ; The next chip, until $4000's is done.
    lda Pointer + 1
    clc
    adc #$10
    cmp #$50
    bne NextChip

    ;; The set-up, which UI and U9 enter through <NmiVector>: a new stack, and the LEDs off.
    ;; Also: DIAGOK (D4040)
    Initialize:
    ldx #$FF
    txs
    lda Riot2PortB
    and #255 - LED_ERROR - LED_DRIVE0 - LED_DRIVE1
    sta Riot2PortB

    ; The device number from the jumpers, 8 to 15, for the TALK and LISTEN commands the drive answers.
    lda Riot2PortB
    and #7
    ora #Ieee::KIND_TALK + Ieee::FIRST_DEVICE
    sta Ieee::TalkAddress
    eor #Ieee::KIND_TALK ^ Ieee::KIND_LISTEN
    sta Ieee::ListenAddress

    ;; Sets <BufferPositions>: each data and BAM buffer's pointer to its page's start, from <BufferPages>...
    ;; Also: INTTAB (D4040)
    SetBufferPointers:
    ldx #0
    ldy #0

    ;; Sets buffer Y's pointer, at X.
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

    ; ...then the command buffer's and the error message's.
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

    ; No secondary address has a channel...
    lda #$FF
    ldx #LAST_SECONDARY

    ;; Clears an entry of <SecondaryChannels>.
    ;; Also: DSKIN1 (D4040)
    ClearChannelTable:
    sta SecondaryChannels,x
    dex
    bpl ClearChannelTable

    ; ...and no channel a buffer or a side sector.
    ldx #CHANNEL_COUNT - 1

    ;; Frees a channel's buffers and side sector.
    ;; Also: DSKIN2 (D4040)
    FreeBuffers:
    sta ChannelBuffer,x
    sta ChannelSecondBuffer,x
    sta ChannelSideSector,x
    dex
    bpl FreeBuffers

    ; The command channel and the error channel, with their buffers 14 and 15, on secondary address 15: writing it
    ; reaches the command channel, and reading it the error channel, through MESSAGE_SECONDARY.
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

    ; The data buffers free, buffers 12-15 taken.
    lda #0
    sta BuffersInUse
    lda #$F0
    sta BuffersInUse + 1

    ; The user commands' table, UI's entry, and the interleave and retries.
    jsr Commands::User::Reset
    lda #<Initialize
    sta NmiVector
    lda #>Initialize
    sta NmiVector + 1
    lda #10
    sta SectorInterleave
    sta Jobs::Retries
    ; Falls into SetControllerTables.
.endproc

;; Copies the controller's table for the controller's ID to <SectorsPerTrack>, and sets the start-up message, 73, with
;; <Track> and <Sector> 0. A controller that wrote neither ID blinks a fault forever (<BlinkFault>). After the power-on
;; self-test it is error 9, ten blinks. After UI or U9, which skip the test, it is one more than whatever <Temporary>
;; held, so two more blinks. Never returns: it falls into <BumpBothDrives> and the idle loop.
;; Also: SETSEC (D4040)
.proc SetControllerTables
    lda ControllerId
    ldx #0
    cmp #CONTROLLER_2040
    beq Known

    ;; Or the 2030's, the second row.
    ;; Also: SETS10 (D4040)
    Check2030:
    ldx #CONTROLLER_TABLE_SIZE
    cmp #CONTROLLER_2030
    beq Known

    ;; Neither: blinks the next error number.
    ;; Also: SETS20 (D4040)
    Unknown:
    inc FaultNumber
    jmp BlinkFault::Numbered

    ;; Copies the row from X.
    ;; Also: SETS30 (D4040)
    Known:
    ldy #0

    ;; Copies a byte.
    ;; Also: SETS40 (D4040)
    CopyTable:
    lda ControllerTables,x
    sta SectorsPerTrack,y
    inx
    iny
    cpy #CONTROLLER_TABLE_SIZE
    bne CopyTable

    ;; The start-up message, 73, `CBM DOS V2`, for the error channel.
    ;; Also: SETERR (D4040)
    PowerOnMessage:
    lda #ERROR_DOS_VERSION
    jsr Errors::SetMessageWithoutBlock
    ; Falls into BumpBothDrives.
.endproc

;; Bumps both drives' heads, to find track 1 (each job's header's track is set to 1), and lets ATN interrupt; the
;; bumps run while the idle loop waits. Never returns: it falls into the idle loop (<Idle::Loop>).
;; Also: PONBMP (D4040)
.proc BumpBothDrives
    lda #1
    sta JobHeaders + 2
    sta JobHeaders + JOB_HEADER_SIZE + 2

    ; A bump on buffer 0 for drive 0 and one on buffer 1 for drive 1; revision 2 counts in X, a byte shorter. Any write
    ; to <Riot2RisingEdgeInterrupt> turns ATN's interrupt on.
    .if REVISION = 1
    lda #JOB_BUMP
    sta JobQueue
    lda #JOB_BUMP + 1
    sta JobQueue + 1
    sta Riot2RisingEdgeInterrupt
    .else
    ldx #JOB_BUMP
    stx JobQueue
    inx
    stx JobQueue + 1
    stx Riot2RisingEdgeInterrupt
    .endif
    ; Falls into Idle::Loop.
.endproc

.endscope

.scope Idle continued

;; Two bytes, one a drive: the files open and the jobs running on drive 0 and on drive 1, counted for its LED.
DriveUse = Temporary
;; The secondary address the scan looks at.
SecondaryIndex = Temporary3

;; The idle loop, where the DOS waits for the bus: it runs a command waiting from the command channel or an OPEN's name,
;; then, forever, lights each drive's LED while a file is open on it (on secondary addresses 0-14) or a job of the job
;; queue runs on it. The ATN interrupt (<Ieee::AtnInterrupt>) leaves it, and ends by jumping back here, so a command
;; written to the command channel runs after the bus's next ATN, its UNLISTEN.
;; Also: IDLE (D4040)
.proc Loop
    lda CommandWaiting
    beq Scan
    sei
    lda #0
    sta CommandWaiting
    sta NmiDebounce
    jsr Commands::Execute

    ;; The LEDs' scan, with ATN's interrupt on.
    ;; Also: IDLE2 (D4040)
    Scan:
    cli
    lda #COMMAND_SECONDARY - 1
    sta SecondaryIndex
    lda #0
    sta DriveUse
    sta DriveUse + 1

    ;; Counts a secondary address's open file on its drive: the drive of its active buffer's last job.
    ;; Also: FILO1 (D4040)
    CheckSecondary:
    ldx SecondaryIndex
    lda SecondaryChannels,x
    cmp #$FF
    beq NextSecondary
    and #$3F
    sta Channel
    jsr Files::GetActiveBuffer
    tax
    lda LastJobs,x
    and #1
    tax
    inc DriveUse,x

    ;; The next secondary address down.
    ;; Also: FILO2 (D4040)
    NextSecondary:
    dec SecondaryIndex
    bpl CheckSecondary

    ;; Counts each job still running, on its drive, in the data buffers' entries.
    ;; Also: TSTFIL (D4040)
    ScanJobs:
    ldy #BUFFER_COUNT - 1

    ;; Counts buffer Y's job if it is running (bit 7 set).
    ;; Also: FIL5 (D4040)
    CheckJob:
    lda JobQueue,y
    bpl NextJob
    and #1
    tax
    inc DriveUse,x

    ;; The next buffer down.
    ;; Also: FIL6 (D4040)
    NextJob:
    dey
    bpl CheckJob

    ; The LED bits built on the stack: both off, then each drive's on if it has a use.
    lda Riot2PortB
    and #255 - LED_DRIVE1 - LED_DRIVE0
    pha
    lda DriveUse
    beq CheckDrive1
    pla
    ora #LED_DRIVE0
    pha

    ;; Drive 1's LED.
    ;; Also: FILO3 (D4040)
    CheckDrive1:
    lda DriveUse + 1
    beq SetLeds
    pla
    ora #LED_DRIVE1
    pha

    ;; Writes the LEDs, and scans again.
    ;; Also: FILO4 (D4040)
    SetLeds:
    pla
    sta Riot2PortB
    jmp Scan
.endproc

.endscope
