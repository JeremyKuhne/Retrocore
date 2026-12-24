; retrocore: style=strict
;; The interrupts of the sound chip, the refill of the generators' buffers, and the function that tells whether one
;; plays ($4616-$47FF).

;; The handler of the sound chip's interrupts, for the time that the tools are started. It goes on for as long as an
;; oscillator has one.
;; In: SoundInterruptSeen = what the interrupt handler read from <SOUND_CHIP_INTERRUPT>
;; Out: carry = clear, for an interrupt that was handled
.proc HandleSoundInterrupt
    .a8
    phd
    lda ToolPage + 1
    pha
    lda ToolPage
    pha
    pld
    lda SoundInterruptSeen

    ;; Handles the interrupt of an oscillator.
    NextInterrupt:
    sep #%00110000
    .i8
    clc

    ; The oscillator is in bits 1-5.
    ror a
    and #OSCILLATORS - 1
    sta Oscillator
.if ROM_VERSION != 0
    cmp #2 * GENERATOR_COUNT
    bcc FindGenerator
    jsl l:FIRMWARE_BANK + CallUnclaimedVector
    bra CheckInterrupt
.endif

    ;; A generator has the oscillator.
    FindGenerator:
    tax
    lda l:FIRMWARE_BANK + OscillatorGenerators,x
    tax
    lda l:FIRMWARE_BANK + GeneratorBlocks,x
    tax
    php
    jsr ServeGenerator
    plp

    ;; Looks whether another oscillator has one.
    CheckInterrupt:
    sep #%00100000
    lda SoundVolume
    sta l:SLOW_BANK + SoundControl
    lda #SOUND_CHIP_INTERRUPT
    sta l:SLOW_BANK + SoundAddress
    lda l:SLOW_BANK + SoundData
    lda l:SLOW_BANK + SoundData
    bpl NextInterrupt
    pld
    clc
    rtl
.endproc
.a16
.i16

.if ROM_VERSION != 0
;; Goes to <UnclaimedVector>, for the oscillators that no generator has.
.proc CallUnclaimedVector
    .a8
    .i8
    jml UnclaimedVector
.endproc
.endif
.a16
.i16

;; Goes on with the wave of a generator, one of whose oscillators has played its half of the buffer. The interrupt of a
;; generator that does not play goes nowhere, and that of one with another mode goes to <UserSoundVector>.
;; In: X = the generator's block, Oscillator = the oscillator
;; Entry:
;;   StartNextWave = loads the next wave's parameters, and fills the oscillator's half with it
.proc ServeGenerator
    .a8
    .i8
    lda GeneratorMode,x
    beq Return
    and #GENERATOR_MODE
    cmp #MODE_WAVE
    bne CallUserHandler
    lda GeneratorMode,x
    bpl FillBuffer
    rep #%00100000
    .a16
    lda GeneratorNext,x
    ora GeneratorNext + 1,x
    beq EndWave

    ;; Takes the next wave.
    StartNextWave:
    lda GeneratorMode,x
    and #~GENERATOR_LAST_PAGES & $FFFF

    ; Makes the stack that <LoadParameters> expects, with the block of the next wave.
    pha
    lda GeneratorNext + 2,x
    and #$00FF
    pha
    lda GeneratorNext,x
    pha
    lda #0
    sta GeneratorMode,x

    ; The bytes where a call has its return addresses, the flags and the page.
    tsc
    sec
    sbc #9
    tcs
    jsr LoadParameters

    ; Takes it all from the stack again.
    tsc
    clc
    adc #$000F
    tcs
    sep #%00100000
    .a8
    lda #GENERATOR_BOTH_HALVES
    sta GeneratorHalves,x
    jsr FillBuffer
    bra Return

    ;; The wave has no pages for this half: the oscillator stays stopped. When the last pages were in the other half,
    ;; the other oscillator plays them now.
    EndWave:
    sep #%00100000
    lda #OSCILLATOR_HALTED
    jsr SetOscillatorControl

    ;; Returns.
    Return:
    rts

    ;; The generator has another mode.
    CallUserHandler:
    jsl UserSoundVector
    rts
.endproc
.a16
.i16

;; Fills an oscillator's half of the generator's buffer with the wave's next pages. When the wave ends there,
;; <GENERATOR_LAST_PAGES> is set in <GeneratorMode>, and zeros after the wave stop the oscillator when it ended before
;; the last page of the half. A wave of 0 pages gets no zeros in a half of one page. When there is no wave after it, the
;; oscillator is set to play once; one that is not set up yet is left that way.
;; In: X = the generator's block, Oscillator = the oscillator
;; Out: A, X, Y = 16 bits wide
.proc FillBuffer
    .a8
    .i8
    lda #SOUND_MEMORY | SOUND_ADDRESS_STEP
    ora SoundVolume
    sta l:SLOW_BANK + SoundControl

    ; The second oscillator has the second half.
    lda Oscillator
    rep #%00110000
    .a16
    .i16
    ror a
    lda GeneratorBuffer,x
    bcc SetAddress
    clc
    adc GeneratorHalfSize,x

    ;; Sets the address.
    SetAddress:
    sta l:SLOW_BANK + SoundAddress
    php

    ; Takes the wave's address, and the pages of a half.
    lda GeneratorWave,x
    sta WaveAddress
    lda GeneratorWave + 1,x
    sta WaveAddress + 1
    lda GeneratorHalfSize,x
    xba
    sta PagesLeft
    ldy #0
    lda GeneratorPages,x
    beq EndBuffer

    ;; Copies a page of the wave.
    CopyPage:
    sep #%00110000

    ;; Copies a byte.
    CopyByte:
    .a8
    .i8
    lda [WaveAddress],y
    sta l:SLOW_BANK + SoundData
    iny
    bne CopyByte
    rep #%00100000
    .a16

    ; Goes on with the next page, for as long as the wave has one and there is room.
    inc WaveAddress + 1
    dec GeneratorPages,x
    beq EndBuffer
    dec PagesLeft
    bne CopyPage

    ; Keeps the address for the next time.
    lda WaveAddress
    sta GeneratorWave,x
    lda WaveAddress + 1
    sta GeneratorWave + 1,x
    bra SetUpOscillator

    ;; The wave ends here. 64 zeros follow it, but not when only the last page of the half was left: the oscillator
    ;; stops at a 0.
    EndBuffer:
    lda PagesLeft
    dec a
    beq MarkLast
    sep #%00110000
    .a8
    lda #0
    ldy #$40

    ;; Writes a 0.
    FillZeros:
    sta l:SLOW_BANK + SoundData
    dey
    bne FillZeros

    ;; The last pages of the wave are in the buffer.
    MarkLast:
    sep #%00100000
    lda #GENERATOR_LAST_PAGES
    ora GeneratorMode,x
    sta GeneratorMode,x
    rep #%00100000
    .a16
    lda GeneratorNext,x
    ora GeneratorNext + 1,x
    bne SetUpOscillator
    sep #%00100000
    .a8
    lda #OSCILLATOR_ONCE | OSCILLATOR_HALTED
    jsr SetOscillatorControl
    bra Return

    ;; Sets up the oscillator when that was not done yet since the wave's start.
    SetUpOscillator:
    .a16
    .i16
    sep #%00100000
    .a8
    lda Oscillator
    and #%00000001
    clc
    bne MarkHalf
    sec

    ;; Bit 0 is for the first oscillator, and bit 1 for the second.
    MarkHalf:
    rol a
    and GeneratorHalves,x
    beq Return
    eor GeneratorHalves,x
    sta GeneratorHalves,x
    jsr SetOscillator

    ;; Takes the flags, and with them the widths.
    Return:
    plp
    rts
.endproc
.a16

;; Sets an oscillator's control register.
;; In: A = the byte, Oscillator = the oscillator
.proc SetOscillatorControl
    .a8
    pha

    ; <SoundAddress> stays where it is after a byte.
    lda #0
    ora SoundVolume
    sta l:SLOW_BANK + SoundControl
    clc
    lda Oscillator
    adc #SOUND_CHIP_CONTROLS
    sta l:SLOW_BANK + SoundAddress
    pla
    sta l:SLOW_BANK + SoundData
    rts
.endproc
.a16

;; FFSoundDoneStatus: puts $FFFF in the caller's result when both of a generator's oscillators are stopped, and 0 when
;; it plays. They swap, so it looks twice.
;; The stack has the generator.
;; Out: A = 0 or the error, carry = set for an error
.proc GetDoneStatus
    php
    sei
    lda 8,s
    cmp #GENERATOR_COUNT
    bcs BadGenerator
    tax
    lda l:FIRMWARE_BANK + GeneratorOscillators,x
    and #$00FF
    adc #SOUND_CHIP_CONTROLS
    tax
    tay

    ; The controls of both oscillators.
    sep #%00100000
    .a8
    jsl l:FIRMWARE_BANK + ReadSoundRegister
    sta 10,s
    jsl l:FIRMWARE_BANK + ReadSoundRegister::ReadNextSound
    and #OSCILLATOR_HALTED
    and 10,s
    beq GiveStatus
    ldx #8

    ;; Waits, for the other oscillator to start.
    Wait:
    dex
    bne Wait
    tyx
    jsl l:FIRMWARE_BANK + ReadSoundRegister
    sta 10,s
    jsl l:FIRMWARE_BANK + ReadSoundRegister::ReadNextSound
    and #OSCILLATOR_HALTED
    and 10,s
    beq GiveStatus
    lda #$FF

    ;; A is 0 when an oscillator plays.
    GiveStatus:
    sta 10,s
    sta 11,s
    plp
    .a16
    ldy #2
    jmp LeaveSoundCall::LeaveGood

    ;; The number is not one of a generator.
    BadGenerator:
    plp
    ldx #SOUND_ERROR_GENERATOR
    ldy #2
    jmp LeaveSoundCall::LeaveWithErrorOnly
.endproc
.if ROM_VERSION != 3

    .res $4800 - *, 0
.endif
