; retrocore: style=strict
;; The functions that start and stop generators, and most of those that tell about them ($425B-$4615).

;; FFStopSound: stops generators and frees them. In ROM 01 one stays in use when it also has to stop another of the 8
;; generators below it. A generator that is not in <ActiveGenerators> is left alone.
;; The stack has a bit for each generator to stop.
;; In: A = the tools' page, or 0 when they are not started
;; Out: A = 0, carry = clear
.proc StopGenerators
    phd
    phb
    php
    sei

    ; The page zero is the tools' page.
.if ROM_VERSION = 3
    tcd
.else
    pha
    pld
.endif
    sep #%00100000
    .a8
    lda #.bankbyte(SLOW_BANK)
    pha
    plb

.if ROM_VERSION = 3
    ; <SoundAddress> goes up after each byte from here on.
    lda a:SoundControl
    and #%11110000
    ora SoundVolume
    pha
    and #%00001111
    ora #SOUND_ADDRESS_STEP
    sta a:SoundControl
.else
    ; <SoundAddress> stays where it is after a byte from here on.
    lda l:SLOW_BANK + SoundControl
    and #%11110000
    ora SoundVolume
    pha
    and #%00001111
    sta l:SLOW_BANK + SoundControl
.endif
    rep #%00100000
    .a16

    ; Takes the generators that are to stop and that are in use.
    lda ActiveGenerators
    and 12,s
    sta StoppingGenerators
    eor ActiveGenerators
    sta ActiveGenerators
    ldx #16

    ;; Goes on with the generator below, for as long as there are bits.
    NextGenerator:
    dex
    rep #%00100000
    lda StoppingGenerators
    asl a
    sta StoppingGenerators
    bcs StopGenerator
    beq Leave
    bra NextGenerator

    ;; Stops the generator in X.
    StopGenerator:
    sep #%00100000
    .a8
    lda l:FIRMWARE_BANK + GeneratorOscillators,x

.if ROM_VERSION = 3
    ; Both oscillators' pitches get 0.
    pha
    clc
    adc #SOUND_CHIP_PITCHES
    sta a:SoundAddress
    stz a:SoundData
    stz a:SoundData
    lda 1,s
    clc
    adc #SOUND_CHIP_PITCHES_HIGH
    sta a:SoundAddress
    stz a:SoundData
    stz a:SoundData
    lda 1,s
    clc
    adc #SOUND_CHIP_CONTROLS

    ;; Stops both oscillators, without an interrupt, until both say that they are. B has the address during a transfer.
    StopBoth:
    sta a:SoundAddress
    xba
    lda #OSCILLATOR_HALTED
    xba
    sta a:SoundAddress
    xba
    sta a:SoundData
    sta a:SoundData

    ; The first read only has the first register fetched.
    xba
    sta a:SoundAddress
    xba
    lda a:SoundData
    lda a:SoundData
    and #OSCILLATOR_HALTED
    and a:SoundData
    bne Stopped
    lda #20

    ;; Waits before the next try.
    Wait:
    dec a
    bne Wait
    xba
    bra StopBoth

    ;; Their volumes get 0.
    Stopped:
    pla
    clc
    adc #SOUND_CHIP_VOLUMES
    sta a:SoundAddress
    stz a:SoundData
    stz a:SoundData

    ; Frees the generator.
    lda ToolsStarted
    beq NextGenerator
    phx
    lda #0
    xba
    lda l:FIRMWARE_BANK + GeneratorBlocks,x
    tax
    stz GeneratorMode,x
    stz GeneratorChannel,x
    plx
    brl NextGenerator
.else
    pha
    clc
.if ROM_VERSION != 0

    ; The low byte of the first oscillator's pitch gets 0, twice.
    adc #SOUND_CHIP_PITCHES
    sta l:SLOW_BANK + SoundAddress
    lda #0
    sta l:SLOW_BANK + SoundData
    sta l:SLOW_BANK + SoundData

    ; This adds the byte of page zero at the address of <SOUND_CHIP_PITCHES_HIGH>, and not the number. The byte is
    ; <GeneratorMode> of generator 2, so the pitch's high byte never gets the 0.
    lda 1,s
    clc
    adc 2 * GENERATOR_SIZE + GeneratorMode
    sta l:SLOW_BANK + SoundAddress
    lda #0
    sta l:SLOW_BANK + SoundData
    sta l:SLOW_BANK + SoundData
    lda #20

    ;; Waits, for the oscillators to take the pitch.
    Wait:
    dec a
    bne Wait

    lda 1,s
    clc
.endif

    ; Stops both oscillators, without an interrupt. Both get the first one's mode. In swap mode, stopping the second
    ; starts the first again.
    adc #SOUND_CHIP_CONTROLS
    sta l:SLOW_BANK + SoundAddress
    lda l:SLOW_BANK + SoundData
    lda l:SLOW_BANK + SoundData
    and #~OSCILLATOR_INTERRUPT & $FF
    ora #OSCILLATOR_HALTED
    sta l:SLOW_BANK + SoundData
    inc a:SoundAddress
    sta l:SLOW_BANK + SoundData

    ; Their volumes get 0.
    pla
    adc #SOUND_CHIP_VOLUMES
    sta l:SLOW_BANK + SoundAddress
    lda #0
    sta l:SLOW_BANK + SoundData
    inc a:SoundAddress
    sta l:SLOW_BANK + SoundData

    ; Frees the generator, or not: X gets the high byte of A too, which is still that of <StoppingGenerators>: when it
    ; is not 0, the zeros go to another place.
    lda ToolsStarted
    beq NextGenerator
.if ROM_VERSION != 0
    phx
.endif
    lda l:FIRMWARE_BANK + GeneratorBlocks,x
    tax
    lda #0
    sta GeneratorMode,x
    sta GeneratorChannel,x
.if ROM_VERSION = 0

    ; X stays the block's offset, so when another generator is to stop, <NextGenerator> goes on with a wrong number.
    bra NextGenerator
.else
    plx
    brl NextGenerator
.endif
.endif

    ;; No generator is left.
    Leave:
    sep #%00100000
    pla
.if ROM_VERSION = 3
    sta a:SoundControl
.else
    sta l:SLOW_BANK + SoundControl
.endif
    plp
    .a16
    plb
    ldy #2
    jmp LeaveSoundCall
.endproc

;; SoundToolStatus: puts $FFFF in the caller's result when the tools are started, and 0 otherwise.
;; Out: A = 0, carry = clear
.proc GetSoundStatus
    sep #%00100000
    .a8
    lda ToolStatus
    sta 7,s
    sta 8,s
    rep #%00100000
    .a16
    ldy #0
    jmp LeaveSoundCall::LeaveGood
.endproc

;; FFSoundStatus: puts <ActiveGenerators> in the caller's result.
;; Out: A = 0, carry = clear
.proc GetActiveGenerators
    lda ActiveGenerators
    sta 7,s
    ldy #0
    jmp LeaveSoundCall::LeaveGood
.endproc

;; FFGeneratorStatus: puts the first two bytes of a generator's block in the caller's result, the <GeneratorMode> in the
;; high byte.
;; The stack has the generator.
;; In: A = the tools' page, or 0 when they are not started
;; Out: A = 0 or the error, carry = set for an error
.proc GetGeneratorStatus
    cmp #0
    beq NotStarted
    phd
    pha
    pld
    lda 9,s
    cmp #GENERATOR_COUNT
    bcc ReadStatus
    ldx #SOUND_ERROR_GENERATOR
    ldy #2
    jmp LeaveSoundCall::LeaveWithError

    ;; The number is good.
    ReadStatus:
    tax
    sep #%00110000
    .a8
    .i8
    lda #$FF
    xba
    lda l:FIRMWARE_BANK + GeneratorBlocks,x
    tax
    rep #%00110000
    .a16
    .i16
    lda GeneratorMode,x
    xba
    rep #%00110000
    sta 11,s
    ldy #2
    jmp LeaveSoundCall

    ;; The tools are not started.
    NotStarted:
    ldx #SOUND_ERROR_NOT_STARTED
    ldy #2
    jmp LeaveSoundCall::LeaveWithErrorOnly
.endproc

;; SetSoundMIRQV: sets the routine that handles all the sound chip's interrupts.
;; The stack has its address.
;; Out: A = 0 or the error, carry = set for an error
.proc SetMasterHandler
    lda ToolsStarted
    and #$00FF
    bne SetVector
    ldx #SOUND_ERROR_NOT_STARTED
    ldy #4
    jmp LeaveSoundCall::LeaveWithErrorOnly

    ;; The tools are started.
    SetVector:
    pea VECTOR_SOUND
    lda 11,s
    pha
    lda 11,s
    pha
    ldx #TOOL_SET_VECTOR
    jsl ToolDispatcher
    sep #%00100000
    .a8
    lda #$FF
    sta HandlerSet
    rep #%00100000
    .a16
    ldy #4
    jmp LeaveSoundCall::LeaveGood
.endproc

;; SetUserSoundIRQV: sets the routine that handles the interrupts of generators that do not play a wave by
;; <StartGenerator>, and puts the one before it in the caller's result.
;; The stack has its address.
;; Out: A = 0 or the error, carry = set for an error
.proc SetUserHandler
    lda ToolsStarted
    and #$00FF
    bne SwapVector
    ldx #SOUND_ERROR_NOT_STARTED
    ldy #4
    jmp LeaveSoundCall::LeaveWithErrorOnly

    ;; The tools are started.
    SwapVector:
    lda UserSoundVector + 1
    sta 11,s
    lda UserSoundVector + 3
    and #$00FF
    sta 13,s
    lda 7,s
    sta UserSoundVector + 1
    lda 8,s
    sta UserSoundVector + 2

    ; The jump's opcode.
    php
    sep #%00100000
    .a8
    lda #JMP_LONG_OPCODE
    sta UserSoundVector
    plp
    ldy #4
    jmp LeaveSoundCall::LeaveGood
.endproc
.a16

.if ROM_VERSION = 3
;; FFSetupSound: does all that <StartGenerator> does but start the first oscillator, for <StartSetGenerators>.
;; The stack has the word for <GeneratorMode> and the block's address.
;; In: A = the tools' page, or 0 when they are not started
;; Out: A = 0 or the error, carry = set for an error
.proc SetUpGenerator
    phd
    php
    tcd
    bne Started
    lda #SOUND_ERROR_NOT_STARTED
    jmp StartGenerator::LeaveWithError

    ;; The tools are started.
    Started:
    sei
    stz SoundFlags
    bra StartGenerator::SetUp
.endproc
.endif

;; FFStartSound: has a generator play the wave of a parameter block, and those of the blocks that it leads to.
;; The stack has the word for <GeneratorMode> and the block's address.
;; In: A = the tools' page, or 0 when they are not started (only ROM 03 looks at it)
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   LeaveWithError = gives the error in A
.proc StartGenerator
    phd
    php
.if ROM_VERSION = 3
    tcd
    bne Started
    lda #SOUND_ERROR_NOT_STARTED
    bra LeaveWithError

    ;; The tools are started.
    Started:
    sei
    lda #SOUND_START
    sta SoundFlags

    ;; Goes on for <SetUpGenerator> too.
    SetUp:
.else
    sei
.endif
    jsr LoadParameters
    bcs LeaveWithError
    phx
    jsr LoadWave

    ; Starts the first oscillator. In swap mode the second starts when the first has played its half.
    plx
    sep #%00110000
    .a8
    .i8
    phx
    lda GeneratorChannel,x
    and #%00001111
    tax
    lda l:FIRMWARE_BANK + GeneratorOscillators,x
    clc
    adc #SOUND_CHIP_CONTROLS
    sta l:SLOW_BANK + SoundAddress
    lda SoundVolume
    sta l:SLOW_BANK + SoundControl
    plx
    lda GeneratorChannel,x
    and #OSCILLATOR_CHANNEL
    ora #OSCILLATOR_INTERRUPT | OSCILLATOR_SWAP
    bit OneOscillator
.if ROM_VERSION = 3
    bpl CheckStart
    and #ONE_OSCILLATOR_CONTROLS

    ;; V is set to start now.
    CheckStart:
    bit OneOscillator
    bvs StartOscillator

    ; Both oscillators stay stopped, without their mode and interrupt: the second one gets that first.
    phx
    and #~(OSCILLATOR_INTERRUPT | OSCILLATOR_SWAP) & $FF
    ora #OSCILLATOR_HALTED
    tax
    lda l:SLOW_BANK + SoundAddress
    tay
    inc a
    sta l:SLOW_BANK + SoundAddress
    txa
    sta l:SLOW_BANK + SoundData
    tya
    sta l:SLOW_BANK + SoundAddress
    txa
    plx
.else
    beq StartOscillator
    and #ONE_OSCILLATOR_CONTROLS
.endif

    ;; Starts it.
    StartOscillator:
    sta l:SLOW_BANK + SoundData
    rep #%00110000
    .a16
    .i16

    ; Marks the generator as in use.
    lda GeneratorChannel,x
    and #%00001111
    tay
    lda #0
    sec

    ;; Moves the bit up, once more than the number of the generator.
    ShiftBit:
    rol a
    clc
    dey
    bpl ShiftBit
    ora ActiveGenerators
    sta ActiveGenerators
    ldx #0
    plp
    ldy #6
    jmp LeaveSoundCall

    ;; The error is in A.
    LeaveWithError:
    tax
    plp
    ldy #6
    jmp LeaveSoundCall::LeaveWithError
.endproc

.if ROM_VERSION = 3
;; FFStartPlaying: starts the generators that <SetUpGenerator> has set up. With no generator it never ends.
;; The stack has a bit for each generator to start.
;; In: A = the tools' page, or 0 when they are not started
;; Out: A = 0 or the error, carry = set for an error
.proc StartSetGenerators
    phd
    tcd
    beq NotStarted
    php
    sei
    ldx #16
    lda 10,s

    ;; Goes on with the generator below, for as long as there are bits.
    NextGenerator:
    dex
    asl a
    bcc NextGenerator
    pha

    ; The first oscillator's control register. The first read only has it fetched.
    sep #%00100000
    .a8
    lda l:FIRMWARE_BANK + GeneratorOscillators,x
    clc
    adc #SOUND_CHIP_CONTROLS
    sta l:SLOW_BANK + SoundAddress
    lda SoundVolume
    sta l:SLOW_BANK + SoundControl
    lda l:SLOW_BANK + SoundData
    lda l:SLOW_BANK + SoundData
    tay
    and #OSCILLATOR_INTERRUPT | OSCILLATOR_SWAP
    bne HasMode

    ; Without a mode both get the one that <StartGenerator> gives two oscillators, also for a wave that one of them is
    ; to play alone. The second stays stopped until the first has played its half.
    tya
    ora #OSCILLATOR_INTERRUPT | OSCILLATOR_SWAP
    tay
    lda l:SLOW_BANK + SoundAddress
    pha
    inc a
    sta l:SLOW_BANK + SoundAddress
    tya
    sta l:SLOW_BANK + SoundData
    pla
    sta l:SLOW_BANK + SoundAddress
    tya
    and #~OSCILLATOR_HALTED & $FF
    bra StartOscillator

    ;; It has a mode already.
    HasMode:
    tya
    and #~OSCILLATOR_HALTED & $FF

    ;; Starts it.
    StartOscillator:
    sta l:SLOW_BANK + SoundData
    rep #%00100000
    .a16
    pla
    bne NextGenerator
    ldx #0
    plp
    ldy #2
    jmp LeaveSoundCall

    ;; The tools are not started.
    NotStarted:
    ldx #SOUND_ERROR_NOT_STARTED
    ldy #2
    jmp LeaveSoundCall::LeaveWithError
.endproc

;; ReadDOCReg: reads the registers of a generator's oscillators.
;;
;; Apple's documents have it give the generator's mode in bits 0-3 of the block's first word. It gets the mode and puts
;; it nowhere.
;; The stack has the address of a register block, <ChipBlockWord> and the bytes after it.
;; In: A = the tools' page, or 0 when they are not started
;; Out: A = 0 or the error, carry = set for an error
.proc ReadChipRegisters
    phd
    tcd
    bne Started
    brl WriteChipRegisters::NotStarted

    ;; The tools are started.
    Started:
    stz SoundFlags
    bra WriteChipRegisters::Transfer
.endproc

;; SetDOCReg: writes the registers of a generator's oscillators, and the generator's mode.
;; The stack has the address of a register block, <ChipBlockWord> and the bytes after it.
;; In: A = the tools' page, or 0 when they are not started
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   Transfer = reads or writes, as <SoundFlags> says
;;   NotStarted = gives the error
.proc WriteChipRegisters
    phd
    tcd
    beq NotStarted
    lda #CHIP_WRITE
    sta SoundFlags

    Transfer:
    php
    sei

    ; <ParameterBlock> has the address during the call.
    lda ParameterBlock
    pha
    lda ParameterBlock + 2
    pha
    lda 14,s
    sta ParameterBlock
    lda 15,s
    sta ParameterBlock + 1

    ; The generator's block is at 16 times its number.
    lda [ParameterBlock]
    and #CHIP_BLOCK_GENERATOR
    xba
    pha
    asl a
    asl a
    asl a
    asl a
    tax
    bit SoundFlags
    bmi SetMode
    lda GeneratorMode,x
    and #GENERATOR_MODE
    ora [ParameterBlock]
    bra Oscillators

    ;; The mode, and the generator's number in <GeneratorChannel>.
    SetMode:
    lda [ParameterBlock]
    and #CHIP_BLOCK_GENERATOR | GENERATOR_MODE
    sta GeneratorMode,x

    ;; The first oscillator, when it is asked for.
    Oscillators:
    plx
    lda l:FIRMWARE_BANK + GeneratorOscillators,x
    and #$00FF
    tax
    lda [ParameterBlock]
    pha
    bpl CheckSecond
    jsl FIRMWARE_BANK + TransferOscillator

    ;; The second.
    CheckSecond:
    inx
    pla
    and #CHIP_BLOCK_SECOND
    beq Done
    lda ParameterBlock
    clc
    adc #CHIP_BLOCK_REGISTERS
    sta ParameterBlock
    lda ParameterBlock + 2
    adc #0
    sta ParameterBlock + 2
    jsl FIRMWARE_BANK + TransferOscillator

    ;; Puts <ParameterBlock> back.
    Done:
    pla
    sta ParameterBlock + 2
    pla
    sta ParameterBlock
    plp
    ldy #4
    jmp LeaveSoundCall

    NotStarted:
    ldx #SOUND_ERROR_NOT_STARTED
    ldy #4
    jmp LeaveSoundCall::LeaveWithError
.endproc

;; Reads or writes the six registers of an oscillator.
;; In: X = the oscillator, SoundFlags = <CHIP_WRITE> to write
;; In: ParameterBlock = the address of the word before the registers
;; Keeps: X
.proc TransferOscillator
    php
    sei
    phx
    jsl MidiPollVector
    plx
    sep #%00100000
    .a8
    lda SoundVolume
    sta l:SLOW_BANK + SoundControl
    txa
    sta l:SLOW_BANK + SoundAddress
    ldy #ChipBlockRegisters

    ;; The next register. What was written is read back into the block too. The first read only has it fetched.
    NextRegister:
    bit SoundFlags + 1
    bpl Read
    lda [ParameterBlock],y
    sta l:SLOW_BANK + SoundData

    ;; Reads it.
    Read:
    lda l:SLOW_BANK + SoundData
    lda l:SLOW_BANK + SoundData
    sta [ParameterBlock],y
    iny
    cpy #ChipBlockRegisters + CHIP_BLOCK_REGISTERS
    beq Done

    ; The next row. The one after the volumes is left out: it only gives the byte that plays.
    lda l:SLOW_BANK + SoundAddress
    cpy #ChipBlockWave
    beq SkipRow
    clc
    adc #OSCILLATORS
    sta l:SLOW_BANK + SoundAddress
    bra NextRegister

    ;; Goes on two rows.
    SkipRow:
    clc
    adc #2 * OSCILLATORS
    sta l:SLOW_BANK + SoundAddress
    bra NextRegister

    ;; The six are done.
    Done:
    plp
    .a16
    rtl
.endproc
.endif

;; Sets up a generator's block for a wave.
;; The stack has the arguments of <StartGenerator>, with 9 bytes between them and the return address.
;; Out: carry = clear, D = the tools' page, X = the generator's block; or carry = set, A = the error
.proc LoadParameters
    sep #%00110000
    .a8
    .i8
    lda 17,s
    and #%00001111
    cmp #GENERATOR_COUNT
    bcc CheckTools
    brl BadGenerator

    ;; The number is good.
    CheckTools:
    tax
    lda l:FIRMWARE_BANK + GeneratorBlocks,x
    tax
    lda ToolsStarted
    bne CheckGenerator
    brl NotStarted

    ;; The tools are started.
    CheckGenerator:
    lda ToolPage + 1
    pha
    lda ToolPage
    pha
    pld
    lda GeneratorMode,x
    and #GENERATOR_MODE
    beq CheckHandler
    brl InUse

    ;; The generator is free.
    CheckHandler:
    ora HandlerSet
    bne CopyParameters
    brl NoHandler

    ;; There is a handler for the interrupts.
    CopyParameters:
    rep #%00100000
    .a16

    ; Takes the address of the parameter block.
    lda 12,s
    sta ParameterBlock
    lda 13,s
    sta ParameterBlock + 1

    ; The address of the next block, and the volume.
    ldy #ParameterNext
    lda [ParameterBlock],y
    sta GeneratorNext,x
    iny
    lda [ParameterBlock],y
    sta GeneratorNext + 1,x
    iny
    iny
    iny
    sep #%00100000
    .a8
    lda [ParameterBlock],y
    sta GeneratorVolume,x
    rep #%00100000
    .a16

    ; Only the mode for waves is known here.
    lda 16,s
    and #$00FF
    cmp #MODE_WAVE
    bne BadMode
    lda 16,s
    sta GeneratorMode,x

    ; The address and the pages of the wave, and the address of its buffer.
    ldy #ParameterWave
    lda [ParameterBlock],y
    sta GeneratorWave,x
    iny
    lda [ParameterBlock],y
    sta GeneratorWave + 1,x
    iny
    iny
    iny
    lda [ParameterBlock],y
    sta GeneratorPages,x
    ldy #ParameterBuffer
    lda [ParameterBlock],y
    sta GeneratorBuffer,x

    ; The size of a half of the buffer, by its number.
    sep #%00110000
    .a8
    ldy #ParameterSize
    lda [ParameterBlock],y
    rep #%00110000
    .a16
    .i16
    and #SIZE_NUMBER
    phx
    asl a
    tax
    lda l:FIRMWARE_BANK + HalfSizes,x
    plx
    sta GeneratorHalfSize,x
    rts

    ;; The tools are not started.
    NotStarted:
    .a8
    .i8
    rep #%00100000
    .a16
    lda #SOUND_ERROR_NOT_STARTED
    sec
    rts

    ;; The generator is in use.
    InUse:
    .a8
    rep #%00100000
    .a16
    lda #SOUND_ERROR_IN_USE
    sec
    rts

    ;; The number is not one of a generator.
    BadGenerator:
    .a8
    rep #%00100000
    .a16
    lda #SOUND_ERROR_GENERATOR
    sec
    rts

    ;; The mode is another one.
    BadMode:
    rep #%00100000
    lda #SOUND_ERROR_MODE
    sec
    rts

    ;; Nothing handles the interrupts.
    NoHandler:
    .a8
    rep #%00100000
    .a16
    lda #SOUND_ERROR_NO_HANDLER
    sec
    rts
    .a8

    ; Nothing comes here. The error is not in Apple's documents.
    rep #%00100000
    .a16
    lda #SOUND_ERROR_16
    sec
    rts
.endproc
.i16

;; The bytes of a half of the buffer for each number of <ParameterSize>.
HalfSizes:
    .word $0100, $0200, $0400, $0800, $1000, $2000, $4000, $8000

;; Puts the start of a wave in both halves of a generator's buffer, and sets up its oscillators. When the wave ends in
;; the first half, the wave after it goes in the second, and when there is none, one oscillator plays alone. When the
;; first wave ends in the second half and none comes after it, the second oscillator gets its control register alone: it
;; keeps its pitch, volume and address.
;; In: X = the generator's block
;; Out: OneOscillator = bit 7 set when the second oscillator does not play, clear when it plays the same wave; it stays
;;   as it was when the second oscillator plays the next wave
.proc LoadWave
    rep #%00110000

    ; Finds the first oscillator.
    ldy #0
    tya
    sep #%00100000
    .a8
    phx
    lda GeneratorChannel,x
    and #%00001111
    tax
    lda l:FIRMWARE_BANK + GeneratorOscillators,x
    plx
    pha
    sta Oscillator
    lda #GENERATOR_BOTH_HALVES
    sta GeneratorHalves,x
    jsr FillBuffer

    ; Goes on with the second.
    sep #%00100000
    pla
    inc a
    sta Oscillator
    lda GeneratorMode,x
    bpl FillSecondHalf

    ; The wave ended in the first half.
    rep #%00100000
    .a16
    lda GeneratorNext,x
    ora GeneratorNext + 1,x
    bne LoadSecondWave
    dec Oscillator
    jsr SetOscillator
.if ROM_VERSION = 3
    lda SoundFlags
    ora #SOUND_ONE_OSCILLATOR
    sta SoundFlags
    sep #%00100000
    .a8
.else
    sep #%00100000
    .a8
    lda #$FF
    sta OneOscillator
.endif
    bra Return

    ;; The next wave goes in the second half.
    LoadSecondWave:
    .a16
    jsr ServeGenerator::StartNextWave
    sep #%00100000
    .a8
    bit GeneratorMode,x
    bpl TwoOscillators
    jsr SetOscillator

    ; The second wave ended too. When none comes after it, its oscillator plays once.
    rep #%00100000
    .a16
    lda GeneratorNext,x
    ora GeneratorNext + 1,x
    bne TwoOscillators
    sep #%00100000
    .a8
    lda #OSCILLATOR_ONCE | OSCILLATOR_HALTED
    jsr SetOscillatorControl

    ;; Both oscillators play.
    TwoOscillators:
    bra Return

    ;; The wave goes on in the second half.
    FillSecondHalf:
    jsr FillBuffer
.if ROM_VERSION = 3
    rep #%00100000
    .a16
    lda SoundFlags
    and #~SOUND_ONE_OSCILLATOR & $FFFF
    sta SoundFlags
    sep #%00100000
    .a8
.else
    stz OneOscillator
.endif

    ;; Returns.
    Return:
    rts
.endproc
.a16

;; Sets all the registers of an oscillator and leaves it stopped, in swap mode with an interrupt. The pitch, the volume
;; and the buffer's size come from the block that <ParameterBlock> has at the time, whichever generator that was for.
;; In: X = the generator's block, Oscillator = the oscillator
;; Keeps: X
.proc SetOscillator
    .a8
    .i8
    php
    phb
    stx GeneratorBlock
    sep #%00110000
    lda #.bankbyte(SLOW_BANK)
    pha
    plb

    ; <SoundAddress> stays where it is after a byte.
    lda #0
    ora SoundVolume
    sta a:SoundControl

    ; The sizes of the wave and the resolution come from the same number.
    ldy #ParameterSize
    lda [ParameterBlock],y
    and #SIZE_NUMBER
    asl a
    asl a
    asl a
    ora [ParameterBlock],y
    xba
    lda Oscillator
    clc
    adc #SOUND_CHIP_WAVE_SIZES
    tax
    xba
    stx a:SoundAddress
    sta a:SoundData

    ; The pitch.
    lda #SOUND_CHIP_PITCHES
    clc
    adc Oscillator
    tax
    ldy #ParameterPitch
    lda [ParameterBlock],y
    stx a:SoundAddress
    sta a:SoundData
    lda #SOUND_CHIP_PITCHES_HIGH
    clc
    adc Oscillator
    tax
    ldy #ParameterPitch + 1
    lda [ParameterBlock],y
    stx a:SoundAddress
    sta a:SoundData

    ; The volume, but not a volume of 0.
    lda #SOUND_CHIP_VOLUMES
    clc
    adc Oscillator
    tax
    ldy #ParameterVolume
    lda [ParameterBlock],y
    beq SetAddress
    stx a:SoundAddress
    sta a:SoundData

    ;; The address of the half of the buffer, a page.
    SetAddress:
    lda #SOUND_CHIP_WAVES
    clc
    adc Oscillator
    tay
    ldx GeneratorBlock
    lda GeneratorBuffer + 1,x
    pha
    tya
    ror a
    pla
    bcc WriteAddress
    clc
    adc GeneratorHalfSize + 1,x

    ;; Writes it.
    WriteAddress:
    tyx
    stx a:SoundAddress
    sta a:SoundData

    ; The control: stopped, in swap mode, with an interrupt, and with the channel of the generator.
    lda #SOUND_CHIP_CONTROLS
    clc
    adc Oscillator
    pha
    ldx GeneratorBlock
    lda GeneratorChannel,x
    and #OSCILLATOR_CHANNEL
    ora #OSCILLATOR_INTERRUPT | OSCILLATOR_SWAP | OSCILLATOR_HALTED
    plx
    stx a:SoundAddress
    sta a:SoundData
    ldx GeneratorBlock
    plb
    plp
    rts
.endproc
.a16
.i16
