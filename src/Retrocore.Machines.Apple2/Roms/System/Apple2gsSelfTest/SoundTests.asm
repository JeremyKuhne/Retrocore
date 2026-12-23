; retrocore: style=strict
;; The sound's test ($7D35-$7FFF).

;; Test 12: the sound chip and its RAM. Page zero is on the stack while it runs.
;; Out: TestDetail2 = the error: 1 for the RAM, 2 for its addresses, 3 for a register, 4 for the control register, 5 for
;;   the interrupts
.proc SoundTest
    clc
    xce
    rep #%00110000
    .a16
    .i16

    ; A page zero of 16 bytes on the stack.
    phb
    phd
    tsc
    sec
    sbc #16
    tcs
    inc a
    pha
    pld
    pea 0
    plb
    plb
    jsr ResetSound
    sep #%00110000
    .a8
    .i8
    jsr TestSoundMemory
    bcc CheckAddresses
    lda #1
    bcs Finish

    ;; The RAM's addresses.
    CheckAddresses:
    jsr TestSoundAddresses
    bcc CheckRegisters
    lda #2
    bcs Finish

    ;; The registers.
    CheckRegisters:
    jsr TestSoundRegisters
    bcc CheckControl
    lda #3
    bcs Finish

    ;; The control register.
    CheckControl:
    jsr TestSoundControl
    bcc CheckInterrupts
    lda #4
    bcs Finish

    ;; The interrupts.
    CheckInterrupts:
    jsr TestSoundInterrupts

    ;; Gives the error in A, and leaves the chip quiet. The carry is set for an error.
    Finish:
    sep #%00110000
    stz TestCode
    stz TestDetail
    sta TestDetail2
    lda #TEST_COUNT
    sta TestNumber
    php
    jsr ResetSound
    plx
    tsc
    clc
    adc #16
    tcs
    phx
    plp
    pld
    plb
    rtl
.endproc

;; Writes a 1 in each bit of each byte of the sound RAM, and reads it.
;; Out: carry = set for an error
;; Out: A, X, Y = 8 bits wide
.proc TestSoundMemory
    rep #%00010000
    .i16
    stz SoundAddress
    stz SoundAddress + 1
    lda #SOUND_MEMORY
    sta SoundControl
    lda SoundControl
    lda SoundData
    ldy #0

    ;; The next byte of the RAM, from address 0 and then down from $FFFF.
    NextAddress:
.if ROM_VERSION = 3
    lda #%00000001
    sta SoundBit
    ldx #7

    ;; The next bit.
    NextBit:
    lda SoundBit
    sta SoundData
    jsr ReadSoundData
    cmp SoundBit
    bne TestSoundAddresses::Bad
    asl SoundBit
    bne NextBit
.else
    ldx #7

    ;; The next bit.
    NextBit:
    lda l:FIRMWARE_BANK + BitValues,x
    sta SoundData
    jsr ReadSoundData
    cmp l:FIRMWARE_BANK + BitValues,x
    bne TestSoundAddresses::Bad
    dex
    bpl NextBit
.endif
    dey
    sty SoundAddress
    bne NextAddress
    sep #%00010000
    .i8
    clc
    rts
.endproc

;; Reads a byte through the sound registers: the first read only has it fetched.
;; Out: A = the byte
.proc ReadSoundData
    lda SoundData
    lda SoundData
    rts
.endproc

.if ROM_VERSION != 3
;; A byte for each bit.
BitValues:
    .byte $01, $02, $04, $08, $10, $20, $40, $80
.endif

;; Writes one byte at each address that has one bit set, and looks for it in all of the sound RAM: it must not be at
;; another address. When it is nowhere, that is no error.
;; Out: carry = set for an error
;; Out: A, X, Y = 8 bits wide
.proc TestSoundAddresses
    lda #SOUND_MEMORY | SOUND_ADDRESS_STEP
    sta SoundControl
    lda SoundControl
    lda SoundData
    rep #%00010000
    .i16
    ldx #1

    ;; The next address line.
    NextLine:
    jsr ClearSoundMemory

    ; One byte at the address with this line.
    stx SoundAddress
    lda #$A5
    sta SoundData
    stz SoundAddress
    stz SoundAddress + 1

    ; The first read has the first byte fetched.
    ldy #0
    lda SoundData

    ;; The next byte of the RAM.
    CompareNext:
    lda SoundData
    cmp #$A5
    beq Found

    ;; All 65,536 bytes.
    CountByte:
    dey
    bne CompareNext
    rep #%00100000
    .a16
    txa
    asl a
    tax
    sep #%00100000
    .a8
    bcc NextLine
    sep #%00110000
    .i8
    clc
    rts

    ;; The byte is here: the address register is 2 ahead of it.
    Found:
    inx
    inx
    cpx SoundAddress
    php
    dex
    dex
    plp
    beq CountByte

    ;; The byte is at another address. The carry is set.
    Bad:
    sep #%00110001
    rts
.endproc

;; Clears the sound RAM.
;; In: SoundControl = the RAM, with the address going up by itself, X, Y = 16 bits wide
;; Keeps: X, Y
.proc ClearSoundMemory
    .i16
    phx
    ldx #0
    stz SoundAddress
    stz SoundAddress + 1

    ;; The next byte.
    ClearNext:
    stz SoundData
    dex
    bne ClearNext
    plx
    rts
.endproc
.i8

;; Writes a 1 in each bit of the sound chip's registers, up to $DF, and compares the bits that <SoundRegisterMasks> has.
;; Out: carry = set for an error
.proc TestSoundRegisters
    stz SoundAddress
    stz SoundControl
    lda SoundData
.if ROM_VERSION = 3
    ldx #0

    ;; The next register, with its row in X.
    NextRegister:
    lda #%00000001
    sta SoundBit

    ;; The next bit.
    NextBit:
    lda SoundBit
    and l:FIRMWARE_BANK + SoundRegisterMasks,x
    sta SoundExpected
    sta SoundData
    jsr ReadSoundData
    and l:FIRMWARE_BANK + SoundRegisterMasks,x
    cmp SoundExpected
    bne Bad
    asl SoundBit
    bne NextBit
.else
    ldy #0

    ;; The next register, with its row in Y.
    NextRegister:
    ldx #7

    ;; The next bit.
    NextBit:
    lda l:FIRMWARE_BANK + BitValues,x
    phx
    tyx
    and l:FIRMWARE_BANK + SoundRegisterMasks,x
    sta SoundExpected
    sta SoundData
    jsr ReadSoundData
    and l:FIRMWARE_BANK + SoundRegisterMasks,x
    plx
    cmp SoundExpected
    bne Bad
    dex
    bpl NextBit
.endif
    inc SoundAddress
    lda SoundAddress
    cmp #SOUND_CHIP_INTERRUPT
    beq Good
    rol a
    rol a
    rol a
    rol a
    and #%00000111
.if ROM_VERSION = 3
    tax
.else
    tay
.endif
    bra NextRegister

    ;; No error.
    Good:
    clc
    rts

    ;; The register gave another value.
    Bad:
    sec
    rts
.endproc

;; The bits that <TestSoundRegisters> compares in each row of 32 registers: the pitches' two bytes, the volumes, the
;; current values, which only read, the waves' addresses, the controls and the sizes. The last row has none of them.
SoundRegisterMasks:
    .byte $FF, $FF, $FF, $00, $FF, $F6, $7F, $00

;; Writes a register and a byte of the RAM with the same address, and reads both back.
;; Out: carry = set for an error
.proc TestSoundControl
    stz SoundAddress
    stz SoundAddress + 1
    stz SoundControl
    lda #$A5
    sta SoundData
    lda #SOUND_MEMORY
    sta SoundControl
    lda #$5A
    sta SoundData
    stz SoundControl
    jsr ReadSoundData
    cmp #$A5
    bne Bad

    ; The register gets the first value again.
    sta SoundData
    lda #SOUND_MEMORY
    sta SoundControl
    jsr ReadSoundData
    cmp #$5A
    bne Bad
    clc
    rts

    ;; One of them has the other's value.
    Bad:
    sec
    rts
.endproc

;; Starts the 32 oscillators, each after the one before has made its interrupt.
;; In: DBR = 0
;; Out: A = 0, or 5 when an interrupt does not come
;; Out: carry = set for an error
.proc TestSoundInterrupts
    php
    sep #%00110000
    jsr ResetSound
    jsr FillSoundMemory
    stz SoundInterrupts
    stz SoundWait
    stz SoundWait + 1
    lda #OSCILLATORS
    sta SoundStarted
    rep #%00100000
    .a16
    lda #SoundInterrupt
    sta InterruptVectors + 1
    lda #FIRMWARE_BANK >> 8 | >SoundInterrupt
    sta InterruptVectors + 2
    sep #%00100000
    .a8
    cli

    ; The volume.
    lda #128
    ldx #SOUND_CHIP_VOLUMES
    ldy #OSCILLATORS
    jsr FillSoundRegisters
    lda #8
    ldx #SOUND_CHIP_PITCHES_HIGH

    ;; The next oscillator is a bit higher than the one before.
    NextPitch:
    jsr SetSoundRegister
    inc a
    inx
    dec SoundStarted
    bne NextPitch

    ;; <SoundStarted> is 0 at first, and when an interrupt has come.
    Wait:
    bit SoundStarted
    bne CountWait
    lda SoundInterrupts
    cmp #OSCILLATORS
    bcc StartNext
    ldx #0
    plp
    clc
    bcc Finish

    ;; Starts the next oscillator, with an interrupt at the end of its wave.
    StartNext:
    lda SoundInterrupts
    clc
    adc #SOUND_CHIP_CONTROLS
    tax
    lda #OSCILLATOR_INTERRUPT
    jsr SetSoundRegister
    lda #$FF
    sta SoundStarted

    ;; 65,536 loops for each.
    CountWait:
    rep #%00100000
    .a16
    dec SoundWait
    sep #%00100000
    .a8
    bne Wait
    ldx #5
    plp
    sec

    ;; Sets the volume. The error is in X.
    Finish:
    php
    sep #%00100000
    lda SoundControl
    and #SOUND_CONTROL_BITS
    ora #NORMAL_VOLUME
    sta SoundControl
    txa
    plp
    rts
.endproc

;; Sets the sound chip's registers: all 32 oscillators on but halted, no volume, and no interrupt left. The border's
;; color changes.
.proc ResetSound
    php
    sep #%00110000

    ; All 32 oscillators are on.
    lda #2 * (OSCILLATORS - 1)
    ldx #SOUND_CHIP_ENABLE
    jsr SetSoundRegister

    ; The pitch and the volume are 0.
    lda #0
    tax
    ldy #3 * OSCILLATORS
    jsr FillSoundRegisters

    ; The size of the waves.
    lda #%00111111
    ldx #SOUND_CHIP_WAVE_SIZES
    ldy #OSCILLATORS
    jsr FillSoundRegisters

    ; The waves of the first half are at $0000, and of the second at $8000.
    lda #0
    ldx #SOUND_CHIP_WAVES
    ldy #OSCILLATORS / 2
    jsr FillSoundRegisters
    lda #$80
    ldx #SOUND_CHIP_WAVES + OSCILLATORS / 2
    ldy #OSCILLATORS / 2
    jsr FillSoundRegisters

    ; The oscillators are halted.
    lda #OSCILLATOR_HALTED
    ldx #SOUND_CHIP_CONTROLS
    ldy #OSCILLATORS
    jsr FillSoundRegisters
    lda #TEST_VOLUME
    sta SoundControl
    lda #SOUND_CHIP_INTERRUPT
    sta SoundAddress
    ldx #34

    ;; Each read takes one oscillator's interrupt away.
    NextInterrupt:
    lda SoundData
    dex
    bpl NextInterrupt
    plp
    inc ClockControl
    rts
.endproc

;; Writes one value to a row of the sound chip's registers.
;; In: A = the value, X = the first register, Y = their count
;; Keeps: A, X
.proc FillSoundRegisters
    phx
    php
    sep #%00110000
    stx SoundAddress
    ldx #SOUND_ADDRESS_STEP | TEST_VOLUME
    stx SoundControl

    ;; The next register: the address goes up by itself.
    NextRegister:
    sta SoundData
    dey
    bne NextRegister
    plp
    plx
    rts
.endproc

;; Reads a register of the sound chip.
;; In: X = the register
;; Out: A = its value
.proc ReadSoundRegister
    php
    sep #%00110000
    stx SoundAddress
    lda #SOUND_ADDRESS_STEP | TEST_VOLUME
    sta SoundControl
    lda SoundData
    lda SoundData
    plp
    rts
.endproc

;; Writes a register of the sound chip.
;; In: A = the value, X = the register
;; Keeps: A, X, P
.proc SetSoundRegister
    php
    rep #%00110000
    .a16
    .i16
    ldy #1
    jsr FillSoundRegisters
    plp
    rts
.endproc
.a8
.i8

;; Fills the sound RAM with values that go up by one. A 0, which stops an oscillator, is a 1.
;; Keeps: A, X
.proc FillSoundMemory
    pha
    phx
    php
    rep #%00010000
    .i16
    sep #%00100000
    ldx #0
    stx SoundAddress
    lda #SOUND_MEMORY | SOUND_ADDRESS_STEP | TEST_VOLUME
    sta SoundControl
    lda #0

    ;; The next byte.
    NextByte:
    cmp #0
    bne Write
    inc a
    sta SoundData
    dex

    ;; Writes it.
    Write:
    sta SoundData
    inc a
    dex
    bne NextByte
    plp
    plx
    pla
    rts
.endproc
.i8

;; Takes the sound chip's interrupts: halts the oscillator that made one, counts it, and has <TestSoundInterrupts> start
;; the next.
.proc SoundInterrupt
    pha
    phx
    php
    sep #%00110000
    ldx #SOUND_CHIP_INTERRUPT
    jsr ReadSoundRegister
    asl a
    bcs Return
    lsr a
    lsr a
    and #%00011111
    stz SoundWait
    stz SoundWait + 1
    clc
    adc #SOUND_CHIP_CONTROLS
    tax
    lda #OSCILLATOR_HALTED
    jsr SetSoundRegister
    inc SoundInterrupts
    stz SoundStarted

    ;; The carry is clear, but RTI has its own.
    Return:
    plp
    plx
    pla
    clc
    rti
.endproc

.if ROM_VERSION = 3
    ; Unused.
    .res $7600 - *, 0
.else
    ; Not used.
    .byte 0, 0

;; The address of <SelfTestTable>, which nothing in the ROM uses.
SelfTestPointer:
    .word SelfTestTable
.endif
