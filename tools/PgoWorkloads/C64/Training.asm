; retrocore: style=strict
;; The 64's workload for training the Desktop's profile: an 8K cartridge at $8000 that starts itself at power-on.
;;
;; It keeps the chips that cost the 64 most busy the way a demo or game does. A raster interrupt splits each frame
;; between two graphics modes, which change every 32 frames through text, multicolour text, bitmap, multicolour bitmap
;; and extended colour; moves eight sprites, some multicolour, some expanded and some behind the graphics; and plays
;; three SID voices, among them noise, sync, ring modulation and the filter. Meanwhile the main loop loads a file from
;; the 1541 on device 8 over and over through the kernal, with the sprites off, counting the loads and the failures
;; in the screen's top left corner, in hexadecimal; between loads, the sprites show for <SHOW_FRAMES> frames.
;;
;; tools/Update-DesktopPgoCorpus.ps1 assembles it with `--assemble Training.asm Training.bin --origin $8000` and
;; puts its first 2K on a disk as the file it loads.
.cpu Mos6502

; The kernal's entries, through its jump table, and its interrupt vector.

;; Sets up the CIAs, the SID's volume and the 6510's port, as the kernal's reset does.
;; Also: IOINIT (K64R1, K64R2, K64R3)
InitializeIo = $FF84

;; Clears zero page and pages 2 and 3, and finds the top of RAM, as the kernal's reset does.
;; Also: RAMTAS (K64R1, K64R2, K64R3)
TestMemory = $FF87

;; Sets the kernal's RAM vectors to their defaults, as the kernal's reset does.
;; Also: RESTOR (K64R1, K64R2, K64R3)
RestoreVectors = $FF8A

;; Sets up the VIC-II and clears the screen, as the kernal's reset does.
;; Also: CINT (K64R1, K64R2, K64R3)
InitializeScreen = $FF81

;; Names a file for the next open, load or save.
;; In: A = the name's length, X = its address's low byte, Y = its high byte
;; Also: SETNAM (K64R1, K64R2, K64R3)
SetFileName = $FFBD

;; Sets the logical file, the device and the secondary address for the next open, load or save.
;; In: A = the logical file, X = the device, Y = the secondary address
;; Also: SETLFS (K64R1, K64R2, K64R3)
SetFile = $FFBA

;; Loads the named file; with secondary address 0, to the address given here.
;; In: A = 0 to load, X = the address's low byte, Y = its high byte
;; Out: carry = set on a failure
;; Also: LOAD (K64R1, K64R2, K64R3)
Load = $FFD5

;; Where the kernal's IRQ entry goes, after pushing A, X and Y.
;; Also: CINV (K64R1, K64R2, K64R3)
IrqVector = $0314

;; The kernal's IRQ routine, the vector's default: the clock, the cursor and the keyboard, then the return.
;; Also: KEY (K64R1, K64R2, K64R3)
KernalIrq = $EA31

;; The end of <KernalIrq>, past its read of CIA 1's flags: restores Y, X and A and returns from the interrupt. The
;; listings' KPREND is the read, three bytes before.
KernalIrqReturn = $EA81

; The VIC-II's registers.

;; The sprites' X positions' low bytes, and their Y positions, alternately from here.
SpritePositions = $D000

;; The sprites' X positions' ninth bits.
SpriteXHigh = $D010

;; Extended colour (bit 6), bitmap (bit 5), display on (bit 4), 25 rows (bit 3) and the vertical scroll.
ScreenControl1 = $D011

;; The raster line that raises the raster interrupt.
RasterCompare = $D012

;; The sprites shown.
SpriteEnable = $D015

;; Multicolour (bit 4), 40 columns (bit 3) and the horizontal scroll.
ScreenControl2 = $D016

;; The sprites twice as tall.
SpriteExpandY = $D017

;; Where the screen (bits 7-4) and the characters or bitmap (bits 3-1) are, in the VIC-II's bank.
MemorySetup = $D018

;; The interrupts raised; writing a 1 clears one.
InterruptFlags = $D019

;; The interrupts enabled.
InterruptEnable = $D01A

;; The sprites behind the graphics.
SpritePriority = $D01B

;; The sprites in multicolour.
SpriteMulticolour = $D01C

;; The sprites twice as wide.
SpriteExpandX = $D01D

;; The border's colour.
BorderColour = $D020

;; The background's colour.
BackgroundColour = $D021

;; The sprites' first shared multicolour.
SpriteShared1 = $D025

;; The sprites' second shared multicolour.
SpriteShared2 = $D026

;; The sprites' own colours, one a sprite.
SpriteColours = $D027

;; The sprites.
SPRITE_COUNT = 8

;; All eight sprites, in <SpriteEnable>.
ALL_SPRITES = $FF

;; The sprites in multicolour: the last four.
MULTICOLOUR_SPRITES = %11110000

;; The sprites twice as wide: every other one.
WIDE_SPRITES = %01010101

;; The sprites twice as tall: two on, two off.
TALL_SPRITES = %00110011

;; The sprites behind the graphics: the first four.
SPRITES_BEHIND = %00001111

;; The sprites' first shared multicolour: red.
SHARED_COLOUR_1 = 2

;; The sprites' second shared multicolour: green.
SHARED_COLOUR_2 = 5

;; <ScreenControl1>'s vertical scroll as the kernal leaves it.
DEFAULT_SCROLL_Y = 3

;; <ScreenControl1>'s 25 rows.
ROWS_25 = %00001000

;; <ScreenControl1>'s display on.
DISPLAY_ON = %00010000

;; <ScreenControl1>'s bitmap mode.
BITMAP_MODE = %00100000

;; <ScreenControl1>'s extended colour mode.
EXTENDED_COLOUR = %01000000

;; <ScreenControl2>'s unused bits, which the kernal sets.
CONTROL2_UNUSED = %11000000

;; <ScreenControl2>'s 40 columns.
COLUMNS_40 = %00001000

;; <ScreenControl2>'s multicolour mode.
MULTICOLOUR = %00010000

;; <MemorySetup>'s screen at $0400.
SCREEN_AT_0400 = $10

;; <MemorySetup>'s characters from the character ROM's image at $1000.
CHARACTERS_AT_1000 = $04

;; <MemorySetup>'s bitmap at $2000.
BITMAP_AT_2000 = $08

;; The raster interrupt's bit in <InterruptFlags> and <InterruptEnable>.
RASTER_INTERRUPT = %00000001

;; <ScreenControl1>'s bit 7, the raster compare's ninth bit, which the splits leave clear.
RASTER_HIGH = %10000000

; The SID's registers.

;; The first voice's registers: frequency (2), pulse width (2), control, attack and decay, sustain and release.
Voice1 = $D400

;; The second voice's registers, as <Voice1>'s.
Voice2 = $D407

;; The third voice's registers, as <Voice1>'s.
Voice3 = $D40E

;; The offset of a voice's frequency's high byte.
VOICE_FREQUENCY_HIGH = 1

;; The offset of a voice's pulse width's high byte.
VOICE_PULSE_HIGH = 3

;; The offset of a voice's control register.
VOICE_CONTROL = 4

;; The offset of a voice's attack and decay.
VOICE_ATTACK_DECAY = 5

;; The offset of a voice's sustain and release.
VOICE_SUSTAIN_RELEASE = 6

;; The filter's cutoff's high eight bits.
FilterCutoff = $D416

;; The filter's resonance (bits 7-4) and the voices it takes (bits 2-0).
FilterRouting = $D417

;; The filter's modes (bits 6-4) and the volume (bits 3-0).
ModeVolume = $D418

;; The first voice's attack and decay: attack 0 (2 ms) and decay 9 (750 ms).
VOICE1_ATTACK_DECAY = $09

;; The first voice's sustain and release: sustain 0 and release 0 (6 ms), a short pluck.
VOICE1_SUSTAIN_RELEASE = $00

;; The second voice's attack and decay: attack 2 (16 ms) and decay 2 (48 ms).
VOICE2_ATTACK_DECAY = $22

;; The second voice's sustain and release: sustain 10 and release 6 (204 ms).
VOICE2_SUSTAIN_RELEASE = $A6

;; The third voice's attack and decay: attack 0 (2 ms) and decay 0 (6 ms).
VOICE3_ATTACK_DECAY = $00

;; The third voice's sustain and release: sustain 15, the peak, and release 4 (114 ms).
VOICE3_SUSTAIN_RELEASE = $F4

;; The second voice's pulse width's high byte: a square wave, half the 12-bit width.
SQUARE_PULSE_HIGH = $08

;; <FilterRouting>'s resonance at its most and the first voice through the filter.
RESONANT_FIRST_VOICE = $F0 | $01

;; <ModeVolume>'s low pass and full volume.
LOW_PASS_FULL_VOLUME = $10 | $0F

;; A control register's gate.
GATE = %00000001

;; A control register's sync with the voice before.
SYNC = %00000010

;; A control register's ring modulation by the voice before.
RING = %00000100

;; A control register's triangle.
TRIANGLE = %00010000

;; A control register's sawtooth.
SAWTOOTH = %00100000

;; A control register's pulse.
PULSE = %01000000

;; A control register's noise.
NOISE = %10000000

; Memory.

;; The screen, where the counts show and the bitmap modes take their colours.
Screen = $0400

;; The screen's size, in bytes.
SCREEN_SIZE = 1000

;; The colour RAM, the colours of the screen's characters and of the multicolour modes' third colour.
ColourRam = $D800

;; The sprites' data pointers, at the end of the screen's page.
SpritePointers = Screen + $03F8

;; The bitmap, from the start of the VIC-II's second half-bank, where the sprites' data are too.
Bitmap = $2000

;; The bitmap's pages, to the end of the VIC-II's half-bank.
BITMAP_PAGES = $20

;; The sprites' data, in the bitmap's second half.
SpriteData = Bitmap + $1000

;; <SpriteData> as a sprite's data pointer: its address over 64.
SPRITE_DATA = SpriteData / 64

;; Where the file loads, above BASIC's RAM.
LoadAddress = $C000

;; A pointer for filling memory, in zero page's bytes kept free for programs.
FillPointer = $FB

; The workload's own variables, above the file's load.

;; The frames counted by the raster interrupt.
Frame = $CF00

;; The next split, 0 to <SPLIT_COUNT> - 1.
Split = $CF01

;; The top half's graphics mode, 0 to <MODE_COUNT> - 1.
TopMode = $CF02

;; The bottom half's graphics mode, 0 to <MODE_COUNT> - 1.
BottomMode = $CF03

;; The note playing, 0 to <NOTE_COUNT> - 1.
Note = $CF04

;; The loads that succeeded.
Loads = $CF05

;; The loads that failed.
Failures = $CF06

;; The first voice's waveform, which <StepSound> switches each note between sawtooth and noise.
Voice1Waveform = $CF07

;; The frame <ShowSprites> waits for.
ShowUntil = $CF08

; Timing.

;; The splits each frame.
SPLIT_COUNT = 3

;; The split at the top half's start.
SPLIT_TOP = 1

;; The split at the bottom half's start.
SPLIT_BOTTOM = 2

;; The bitmap mode, the bottom half's first.
MODE_BITMAP = 2

;; The frames each pair of modes lasts, less 1: a power of 2, less 1, as a mask.
MODE_FRAMES = 31

;; The frames each note lasts, less 1, as a mask.
NOTE_FRAMES = 7

;; The frame within a note when its gate goes off.
GATE_OFF_FRAME = 4

;; The frames the sprites show between loads, about 4 seconds.
SHOW_FRAMES = 200

; The file.

;; The logical file number the load uses.
LOGICAL_FILE = 1

;; The disk drive's device number.
DRIVE = 8

;; The secondary address that loads to the address <Load> is given.
LOAD_TO_ADDRESS = 0

;; The column of the screen where the loads show.
COUNT_COLUMN = 0

;; The column where the failures show, after the loads' two digits and a space.
FAILURES_COLUMN = COUNT_COLUMN + 3

;; A byte's low nibble.
LOW_NIBBLE = $0F

;; The cartridge's signature, after its two vectors, which the kernal checks at reset: CBM, with their high bits
;; set, then 80.
.macro CartridgeSignature
    .byte 'C' | $80, 'B' | $80, 'M' | $80, "80"
.endmacro

.org $8000

    ; The cartridge's header: where reset and the RESTORE key go, then its signature.
    .word Start
    .word Start
    CartridgeSignature

;; Starts the workload at power-on: the kernal's reset steps, which a cartridge that starts itself must run, the
;; screen, sprites and sound, the raster interrupt, then the loads forever.
.proc Start
    jsr InitializeIo
    jsr TestMemory
    jsr RestoreVectors
    jsr InitializeScreen
    jsr FillMemory
    jsr SetUpSprites
    jsr SetUpSound

    ; The raster interrupt, at the first split, with the kernal's timer interrupt kept beside it.
    sei
    lda #<RasterInterrupt
    sta IrqVector
    lda #>RasterInterrupt
    sta IrqVector + 1
    lda #0
    sta Split
    sta Frame
    sta TopMode
    sta Note
    sta Loads
    sta Failures
    lda #MODE_BITMAP
    sta BottomMode
    lda #SAWTOOTH
    sta Voice1Waveform
    lda Splits
    sta RasterCompare
    lda ScreenControl1
    and #$FF - RASTER_HIGH
    sta ScreenControl1
    lda #RASTER_INTERRUPT
    sta InterruptEnable
    cli

    ; Shows the sprites for a while, then loads the file, over and over.
    Loop:
    jsr ShowSprites
    jsr LoadFile
    jmp Loop
.endproc

;; Fills the bitmap, which holds the sprites' data too, the screen and the colour RAM with patterns, so each mode
;; has pixels and colours of every kind to show.
.proc FillMemory
    ; The bitmap: each byte its offset in its page, exclusive-or its page.
    lda #<Bitmap
    sta FillPointer
    lda #>Bitmap
    sta FillPointer + 1
    ldx #BITMAP_PAGES
    NextPage:
    ldy #0
    NextByte:
    tya
    eor FillPointer + 1
    sta (FillPointer),y
    iny
    bne NextByte
    inc FillPointer + 1
    dex
    bne NextPage

    ; The screen and the colour RAM: each byte its offset, through all four pages of each.
    ldx #0
    NextScreenByte:
    txa
    sta Screen,x
    sta Screen + $0100,x
    sta Screen + $0200,x
    sta ColourRam,x
    sta ColourRam + $0100,x
    sta ColourRam + $0200,x
    sta ColourRam + $0300,x
    cpx #<(SCREEN_SIZE - $0300)
    bcs SkipLastPage
    sta Screen + $0300,x
    SkipLastPage:
    inx
    bne NextScreenByte
    rts
.endproc

;; Shows all eight sprites, from the bitmap's data, with each kind of each setting among them.
;; Keeps: Y
.proc SetUpSprites
    ldx #SPRITE_COUNT - 1
    NextSprite:
    lda #SPRITE_DATA
    sta SpritePointers,x
    txa
    sta SpriteColours,x
    dex
    bpl NextSprite

    lda #ALL_SPRITES
    sta SpriteEnable
    lda #MULTICOLOUR_SPRITES
    sta SpriteMulticolour
    lda #WIDE_SPRITES
    sta SpriteExpandX
    lda #TALL_SPRITES
    sta SpriteExpandY
    lda #SPRITES_BEHIND
    sta SpritePriority
    lda #SHARED_COLOUR_1
    sta SpriteShared1
    lda #SHARED_COLOUR_2
    sta SpriteShared2
    rts
.endproc

;; Sets the voices' envelopes and pulse width, and the filter on the first voice.
;; Keeps: X, Y
.proc SetUpSound
    lda #VOICE1_ATTACK_DECAY
    sta Voice1 + VOICE_ATTACK_DECAY
    lda #VOICE1_SUSTAIN_RELEASE
    sta Voice1 + VOICE_SUSTAIN_RELEASE
    lda #VOICE2_ATTACK_DECAY
    sta Voice2 + VOICE_ATTACK_DECAY
    lda #VOICE2_SUSTAIN_RELEASE
    sta Voice2 + VOICE_SUSTAIN_RELEASE
    lda #VOICE3_ATTACK_DECAY
    sta Voice3 + VOICE_ATTACK_DECAY
    lda #VOICE3_SUSTAIN_RELEASE
    sta Voice3 + VOICE_SUSTAIN_RELEASE
    lda #SQUARE_PULSE_HIGH
    sta Voice2 + VOICE_PULSE_HIGH
    lda #RESONANT_FIRST_VOICE
    sta FilterRouting
    lda #LOW_PASS_FULL_VOLUME
    sta ModeVolume
    rts
.endproc

;; The interrupt: on a raster interrupt, the next split's work, or else the kernal's own.
.proc RasterInterrupt
    lda InterruptFlags
    and #RASTER_INTERRUPT
    bne Raster
    jmp KernalIrq

    ; Clears the raster interrupt, sets the next split's line, and does this one's work.
    Raster:
    sta InterruptFlags
    ldx Split
    ldy NextSplits,x
    sty Split
    lda Splits,y
    sta RasterCompare
    cpx #SPLIT_TOP
    beq Top
    cpx #SPLIT_BOTTOM
    beq Bottom
    jsr EndFrame
    jmp KernalIrqReturn
    Top:
    ldx TopMode
    jsr SetMode
    jmp KernalIrqReturn
    Bottom:
    ldx BottomMode
    jsr SetMode
    jmp KernalIrqReturn
.endproc

;; The raster lines of the splits: the frame's end, the top half's start, and the bottom half's start, in the order
;; the interrupt comes to them after the first.
Splits:
    .byte 250, 51, 150
.assert * - Splits = SPLIT_COUNT, "One line for each split."

;; The split after each split.
NextSplits:
    .byte 1, 2, 0
.assert * - NextSplits = SPLIT_COUNT, "One for each split."

;; Sets a graphics mode.
;; In: X = the mode, 0 to <MODE_COUNT> - 1
;; Keeps: X, Y
.proc SetMode
    lda ModeControl1,x
    sta ScreenControl1
    lda ModeControl2,x
    sta ScreenControl2
    lda ModeMemory,x
    sta MemorySetup
    rts
.endproc

;; The graphics modes: text, multicolour text, bitmap, multicolour bitmap and extended colour.
MODE_COUNT = 5

;; <ScreenControl1> as every mode has it: the display on, 25 rows and the default scroll.
CONTROL1 = DISPLAY_ON | ROWS_25 | DEFAULT_SCROLL_Y

;; <ScreenControl2> as every mode has it: 40 columns.
CONTROL2 = CONTROL2_UNUSED | COLUMNS_40

;; The modes' <ScreenControl1> values.
ModeControl1:
    .byte CONTROL1, CONTROL1, CONTROL1 | BITMAP_MODE, CONTROL1 | BITMAP_MODE, CONTROL1 | EXTENDED_COLOUR
.assert * - ModeControl1 = MODE_COUNT, "One for each mode."

;; The modes' <ScreenControl2> values, multicolour or not.
ModeControl2:
    .byte CONTROL2, CONTROL2 | MULTICOLOUR, CONTROL2, CONTROL2 | MULTICOLOUR, CONTROL2
.assert * - ModeControl2 = MODE_COUNT, "One for each mode."

;; The modes' <MemorySetup> values: the screen at $0400, with the character ROM's image or the bitmap.
ModeMemory:
    .byte SCREEN_AT_0400 | CHARACTERS_AT_1000, SCREEN_AT_0400 | CHARACTERS_AT_1000, SCREEN_AT_0400 | BITMAP_AT_2000
    .byte SCREEN_AT_0400 | BITMAP_AT_2000, SCREEN_AT_0400 | CHARACTERS_AT_1000
.assert * - ModeMemory = MODE_COUNT, "One for each mode."

;; The frame's end: moves the sprites, steps the sound, and every so often changes the modes.
.proc EndFrame
    inc Frame
    inc BorderColour
    jsr MoveSprites
    jsr StepSound

    ; Every <MODE_FRAMES> + 1 frames, each half takes the next mode.
    lda Frame
    and #MODE_FRAMES
    bne Done
    ldx TopMode
    jsr NextMode
    stx TopMode
    ldx BottomMode
    jsr NextMode
    stx BottomMode
    Done:
    rts
.endproc

;; The mode after a mode, wrapping.
;; In: X = the mode
;; Out: X = the next
;; Keeps: Y
.proc NextMode
    inx
    cpx #MODE_COUNT
    bcc Done
    ldx #0
    Done:
    rts
.endproc

;; Moves each sprite right by its number plus 1, and down a line every other frame, with the X positions' ninth bits
;; turning over every 256 frames.
.proc MoveSprites
    ldx #0
    ldy #0
    NextSprite:
    tya
    sec
    adc SpritePositions,x
    sta SpritePositions,x
    lda Frame
    and #1
    clc
    adc SpritePositions + 1,x
    sta SpritePositions + 1,x
    inx
    inx
    iny
    cpy #SPRITE_COUNT
    bne NextSprite

    lda Frame
    bne Done
    lda SpriteXHigh
    eor #$FF
    sta SpriteXHigh
    Done:
    rts
.endproc

;; Plays the next note each <NOTE_FRAMES> + 1 frames, its gates off a few frames in, and sweeps the filter: the first
;; voice alternates sawtooth and noise, the second is a pulse synced to the first, and the third a triangle ringed by
;; the second.
.proc StepSound
    lda Frame
    sta FilterCutoff
    and #NOTE_FRAMES
    beq NextNote
    cmp #GATE_OFF_FRAME
    bne Done

    ; The gates off, for the release.
    lda Voice1Waveform
    sta Voice1 + VOICE_CONTROL
    lda #PULSE | SYNC
    sta Voice2 + VOICE_CONTROL
    lda #TRIANGLE | RING
    sta Voice3 + VOICE_CONTROL
    Done:
    rts

    ; The next note's pitches, the second voice an octave below the first and the third an octave above, and the
    ; gates on.
    NextNote:
    ldx Note
    inx
    cpx #NOTE_COUNT
    bcc Play
    ldx #0
    Play:
    stx Note
    lda Notes,x
    sta Voice1 + VOICE_FREQUENCY_HIGH
    lsr a
    sta Voice2 + VOICE_FREQUENCY_HIGH
    asl a
    asl a
    sta Voice3 + VOICE_FREQUENCY_HIGH
    lda Voice1Waveform
    eor #SAWTOOTH | NOISE
    sta Voice1Waveform
    ora #GATE
    sta Voice1 + VOICE_CONTROL
    lda #PULSE | SYNC | GATE
    sta Voice2 + VOICE_CONTROL
    lda #TRIANGLE | RING | GATE
    sta Voice3 + VOICE_CONTROL
    rts
.endproc

;; The notes' frequencies' high bytes, from about 120 to 480 Hz on a PAL 64, each even so that the voices halving
;; and doubling it stay octaves apart.
Notes:
    .byte $08, $0A, $0C, $0E, $10, $12, $16, $18, $1C, $20, $1C, $18, $16, $12, $10, $0E

;; The notes.
NOTE_COUNT = * - Notes

;; Waits about <SHOW_FRAMES> frames with the sprites on, while the raster interrupt moves them, switches the modes
;; and plays the sound.
;; Keeps: X, Y
.proc ShowSprites
    lda Frame
    clc
    adc #SHOW_FRAMES
    sta ShowUntil
    Wait:
    lda Frame
    cmp ShowUntil
    bne Wait
    rts
.endproc

;; Loads the file to <LoadAddress> through the kernal, and counts it on the screen as loaded or failed.
.proc LoadFile
    lda #FILE_NAME_LENGTH
    ldx #<FileName
    ldy #>FileName
    jsr SetFileName
    lda #LOGICAL_FILE
    ldx #DRIVE
    ldy #LOAD_TO_ADDRESS
    jsr SetFile

    ; Without the sprites while it loads: the kernal's serial bus misses bits when all eight sprites' fetches join
    ; the bad lines' in taking the processor's cycles, and waits for the drive forever, in VICE as here.
    lda #0
    sta SpriteEnable
    ldx #<LoadAddress
    ldy #>LoadAddress
    jsr Load
    php
    lda #ALL_SPRITES
    sta SpriteEnable
    plp
    bcs Failed
    inc Loads
    jmp Show
    Failed:
    inc Failures

    ; The counts, in the screen's top left corner.
    Show:
    lda Loads
    ldx #COUNT_COLUMN
    jsr ShowHex
    lda Failures
    ldx #FAILURES_COLUMN
    ; Falls into ShowHex.
.endproc

;; Shows a byte as two hexadecimal digits on the screen's top row.
;; In: A = the byte, X = the column
;; Keeps: X
.proc ShowHex
    pha
    lsr a
    lsr a
    lsr a
    lsr a
    tay
    lda Digits,y
    sta Screen,x
    pla
    and #LOW_NIBBLE
    tay
    lda Digits,y
    sta Screen + 1,x
    rts
.endproc

;; The hexadecimal digits, as screen codes: 0-9 are $30-$39, and A-F the letters' $01-$06.
Digits:
    .byte $30, $31, $32, $33, $34, $35, $36, $37, $38, $39, $01, $02, $03, $04, $05, $06

;; The file's name, which the training script gives the cartridge's first 2K on the disk.
FileName:
    .byte "TRAINING"

;; The name's length.
FILE_NAME_LENGTH = * - FileName

;; The end of the cartridge's 8K, which the rest fills.
CartridgeEnd = $A000
    .res CartridgeEnd - *
