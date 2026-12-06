; retrocore: style=strict
; COMMODORE 2040 DOS 1.2: START-UP AND THE IDLE LOOP ($E181-$E2D5)
;
; The reset with its self-test, the set-up of the DOS's tables, and the idle loop the DOS waits in. DOS 1.2's self-test
; is smaller than DOS 2.0's: it tests the zero page and sums the two ROM chips, and a failure hangs with the LEDs lit
; rather than blinking a count; it does not test the controller or the shared RAM, sets no start-up message, and does
; not bump the heads. It hands the machine to an expansion ROM in the board's empty $D000 socket when one is fitted.

.scope Startup continued

;; The value each zero-page byte is filled with, then shifted to its complement, by the self-test.
ZERO_PAGE_PATTERN = $55

;; The pages of a 4 KB ROM chip, which <SumRom> adds.
ROM_PAGES = 16

;; Tells whether an expansion ROM is fitted in the $D000 socket: its first byte, <ExpansionRom>, must read
;; <EXPANSION_ROM_SIGNATURE> 256 times running, so that an empty socket's floating bus can't pass by chance.
;; Out: zero = set when the ROM is fitted, A = <EXPANSION_ROM_SIGNATURE>, X = 0 when fitted
;; Keeps: Y
.proc HasExpansionRom
    ldx #0
    lda #EXPANSION_ROM_SIGNATURE

    ; Each read must match; the 256th match leaves X 0, and zero set.
    ReadAgain:
    cmp ExpansionRom
    bne Done
    dex
    bne ReadAgain
    Done:
    rts
.endproc

;; Starts the DOS from power-on, the processor's reset: lets the bus's lines go, lights all three LEDs, tests the zero
;; page (hanging in <ZeroPageFault> at a bad byte), and leaves it clear. Then, with an expansion ROM fitted
;; (<HasExpansionRom>), it jumps to the ROM's start, <ExpansionRomReset>; otherwise it goes on to the ROMs' test and the
;; set-up, <Initialize>. Never returns.
.proc Reset
    cld
    sei
    ldx #$FF
    txs

    ; The bus's lines let go: the data lines high and driven, DAV, EOI and NRFD high, NDAC held low, ATNA clear; and all
    ; three LEDs lit, until the ROMs' test.
    stx Riot1PortB
    stx Riot1DirectionB
    lda #IEEE_DAV_OUT + IEEE_EOI_OUT + IEEE_NRFD_OUT
    sta Riot2PortA
    lda #IEEE_ATN_ACKNOWLEDGE + IEEE_NDAC_OUT + IEEE_NRFD_OUT + IEEE_EOI_OUT + IEEE_DAV_OUT
    sta Riot2DirectionA
    lda #LED_ERROR + LED_DRIVE0 + LED_DRIVE1
    sta Riot2PortB
    sta Riot2DirectionB

    ; The zero page's test: every byte set to the pattern...
    ldx #0
    txa
    FillZeroPage:
    ldy #ZERO_PAGE_PATTERN
    sty $0,x
    dex
    bne FillZeroPage

    ; ...then each shifted left, which must give its complement, and left 0.
    tax
    CheckZeroPageByte:
    lda #ZERO_PAGE_PATTERN ^ $FF
    asl $0,x
    eor $0,x
    sta $0,x
    bne ZeroPageFault
    dex
    bne CheckZeroPageByte

    ; The expansion ROM, if fitted, takes over.
    jsr HasExpansionRom
    bne Initialize
    jmp ExpansionRomReset
.endproc

;; Adds the bytes of a 4 KB ROM chip, its <ROM_PAGES> pages from <Pointer>, with ADC, each carry added into the next
;; byte and the last dropped. The chips are made to sum to 0.
;; In: Pointer = the chip's first byte, a page's start
;; Out: A = the sum, X = 0, Y = 0, Pointer+1 = the chip's last page
.proc SumRom
    ldx #ROM_PAGES
    ldy #0
    tya
    clc

    ; Each page, then the next, until the last is added.
    AddByte:
    adc (Pointer),y
    iny
    bne AddByte
    dex
    beq Done
    inc Pointer + 1
    bne AddByte                     ; always: the page is not 0
    Done:
    rts
.endproc

;; Hangs at a zero-page byte that failed the test, storing $FF into it forever, with the three LEDs lit as the reset
;; left them. Never returns.
;; In: X = the byte's address
.proc ZeroPageFault
    lda #$FF
    sta $0,x
    bne ZeroPageFault               ; always
.endproc

;; Tests the two ROM chips' sums (<SumRom>), hanging at a bad chip, then sets up the DOS: the device number, the
;; channel tables, the buffers' pointers, the U commands' table, the interleave, and ATN's interrupt. Never returns: it
;; falls into the idle loop (<Idle::Loop>).
;;
;; A bad chip hangs in a loop storing to its first byte, <LowRom> or <HighRom>, which a logic probe can catch, with the
;; error LED lit and drive 0's LED for the $E000 chip or drive 1's for the $F000 chip.
;;
;; The set-up relies on the reset's zero-page test, which left the zero page clear: the command buffer's pointer, the
;; channels' last bytes and the flags start at 0. Unlike DOS 2.0 it sets no start-up message, so until the first
;; command ends the error channel reads whatever the message buffer holds, and it bumps no head.
.proc Initialize
    ; The $E000 chip, with the error LED and drive 0's lit.
    lda #LED_ERROR + LED_DRIVE0
    sta Riot2PortB
    lda #>LowRom
    sta Pointer + 1
    lda #0
    sta Pointer
    jsr SumRom
    cmp #0
    beq LowRomGood
    LowRomBad:
    sta LowRom
    jmp LowRomBad

    ; The $F000 chip, with the error LED and drive 1's lit.
    LowRomGood:
    lda #LED_ERROR + LED_DRIVE1
    sta Riot2PortB
    lda #>HighRom
    sta Pointer + 1
    jsr SumRom
    cmp #0
    beq HighRomGood
    HighRomBad:
    sta HighRom
    jmp HighRomBad

    ; The LEDs off, and the device number from the jumpers, 8 to 15, for the TALK and LISTEN commands the drive
    ; answers.
    HighRomGood:
    lda #0
    sta Riot2PortB
    lda Riot2PortB
    and #Ieee::DEVICE_JUMPERS
    ora #Ieee::KIND_TALK + Ieee::FIRST_DEVICE
    sta Ieee::TalkAddress
    eor #Ieee::KIND_TALK ^ Ieee::KIND_LISTEN
    sta Ieee::ListenAddress

    ; A leftover: the command channel's status and byte set as for a direct channel at its last byte, "0". The status is
    ; set again below, and nothing sends the command channel's byte, as reading secondary address 15 reads the error
    ; channel.
    lda #CHANNEL_RANDOM_LAST
    sta ChannelStatus + COMMAND_CHANNEL
    lda #'0'
    sta ChannelByte + COMMAND_CHANNEL

    ; The buffers' pointers, and no secondary address with a channel...
    jsr SetBufferPointers
    lda #$FF
    ldx #LAST_SECONDARY * 2 + 1
    ClearChannelTable:
    sta SecondaryChannels,x
    dex
    bpl ClearChannelTable

    ; ...but 15's: reading it reaches the error channel, and writing it the command channel, with their buffers, the
    ; command buffer's and the error message's entries of <BufferPositions>, and no second buffers.
    lda #MESSAGE_CHANNEL
    sta SecondaryChannels + COMMAND_SECONDARY * 2
    lda #COMMAND_CHANNEL
    sta SecondaryChannels + COMMAND_SECONDARY * 2 + 1
    lda #FREE_CHANNELS
    sta FreeChannels
    lda #BUFFER_COUNT + 2
    sta ChannelBuffer + COMMAND_CHANNEL * 2
    lda #BUFFER_COUNT + 3
    sta ChannelBuffer + MESSAGE_CHANNEL * 2
    lda #$FF
    sta ChannelSecondBuffer + COMMAND_CHANNEL * 2
    sta ChannelSecondBuffer + MESSAGE_CHANNEL * 2
    lda #CHANNEL_TALK
    sta ChannelStatus + MESSAGE_CHANNEL
    lda #CHANNEL_LISTEN
    sta ChannelStatus + COMMAND_CHANNEL

    ; The data buffers free; buffers 13 and 14, the BAMs', and 15, the command buffer's entry, taken.
    lda #0
    sta BuffersInUse
    lda #%11100000
    sta BuffersInUse + 1

    ; The U commands' table, the interleave, and ATN's interrupt on: any write to the edge control turns it on.
    jsr Commands::User::L_FD49
    lda #10
    sta SectorInterleave
    sta Riot2RisingEdgeInterrupt
    ; Falls into Idle::Loop.
    .assert * = Idle::Loop, "Initialize falls into the idle loop."
.endproc

.endscope

.scope Idle continued

;; The idle loop, where the DOS waits for the bus: it runs a command waiting from the command channel, then, forever,
;; lights each drive's LED while a file is open on it (a channel on secondary addresses 0-14, read or write) or a job of
;; the job queue runs on it. The ATN interrupt (<Ieee::AtnInterrupt>) leaves it, and ends by jumping back here, so a
;; command written to the command channel runs after the bus's next ATN, its UNLISTEN. Never returns.
;;
;; A file's drive is that of its channel's active buffer's last job (<LastJobs>). The scan counts the jobs of all 15
;; buffers, the BAMs' too, where DOS 2.0 counts only the data buffers'.
.proc Loop
    lda CommandWaiting
    beq Scan
    lda #0
    sta CommandWaiting
    sei
    jsr Commands::Execute

    ; The LEDs' scan, with ATN's interrupt on.
    Scan:
    cli
    lda #COMMAND_SECONDARY * 2 - 1
    sta SecondaryIndex
    lda #0
    sta DriveUse
    sta DriveUse + 1

    ; Counts a secondary address's channel on its drive.
    CheckSecondary:
    ldx SecondaryIndex
    lda SecondaryChannels,x
    cmp #$FF
    beq NextSecondary
    sta Channel
    jsr Files::GetActiveBuffer
    tax
    lda LastJobs,x
    and #JOB_DRIVE
    tax
    inc DriveUse,x

    ; The next entry down, the write channels' and the read channels'.
    NextSecondary:
    dec SecondaryIndex
    bpl CheckSecondary

    ; Counts each job still running (bit 7 set), on its drive.
    ldy #BAM_BUFFER + 1
    CheckJob:
    lda JobQueue,y
    bpl NextJob
    and #JOB_DRIVE
    tax
    inc DriveUse,x
    NextJob:
    dey
    bpl CheckJob

    ; Both drives' LEDs off, then each one's on if it has a use.
    lda Riot2PortB
    and #255 - LED_DRIVE1 - LED_DRIVE0
    sta Riot2PortB
    lda DriveUse
    beq CheckDrive1
    lda Riot2PortB
    ora #LED_DRIVE0
    sta Riot2PortB
    CheckDrive1:
    lda DriveUse + 1
    beq Again
    lda Riot2PortB
    ora #LED_DRIVE1
    sta Riot2PortB
    Again:
    jmp Scan
.endproc

.endscope
