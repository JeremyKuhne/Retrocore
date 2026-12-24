; retrocore: style=strict
;; The routines for the sound chip's registers and memory, and the functions for blocks of memory and for volumes
;; ($407B-$425A).

;; The routines and tables that a program can use directly, by the address that <GetRoutineTable> gives. The order is
;; Apple's.
SoundRoutines:
    .dword FIRMWARE_BANK + ReadSoundRegister
    .dword FIRMWARE_BANK + WriteSoundRegister
    .dword FIRMWARE_BANK + ReadSoundRegister::ReadSoundMemory
    .dword FIRMWARE_BANK + WriteSoundRegister::WriteSoundMemory
    .dword FIRMWARE_BANK + ReadSoundRegister::ReadNextSound
    .dword FIRMWARE_BANK + WriteSoundRegister::WriteNextSound
    .dword FIRMWARE_BANK + GeneratorOscillators
    .dword FIRMWARE_BANK + OscillatorGenerators
    .dword FIRMWARE_BANK + GeneratorBlocks
.if ROM_VERSION != 0
    .dword FIRMWARE_BANK + StopAddressStep
.endif

;; Reads a register of the sound chip. A program calls it by <SoundRoutines>. <SoundData> gives what the read before it
;; asked for, so it reads twice.
;; In: X = the register
;; Out: A = the byte
;; Entry:
;;   ReadSoundMemory = reads the sound RAM at the address in X
;;   ReadNextSound = reads the next register or byte
.proc ReadSoundRegister
    .a8
    jsr SelectSoundMemory::SelectSoundRegister
    bra ReadTwice

    ;; Reads the sound RAM.
    ReadSoundMemory:
    jsr SelectSoundMemory

    ;; The first read gives an old byte.
    ReadTwice:
    lda l:SLOW_BANK + SoundData

    ;; Reads the byte that the read before it asked for.
    ReadNextSound:
    lda l:SLOW_BANK + SoundData
    rtl
.endproc
.a16

;; Writes a register of the sound chip.
;; In: A = the byte, X = the register
;; Entry:
;;   WriteSoundMemory = writes the sound RAM at the address in X
;;   WriteNextSound = writes the next register or byte
.proc WriteSoundRegister
    .a8
    jsr SelectSoundMemory::SelectSoundRegister
    bra WriteNextSound

    ;; Writes the sound RAM.
    WriteSoundMemory:
    jsr SelectSoundMemory

    ;; Writes the byte.
    WriteNextSound:
    sta l:SLOW_BANK + SoundData
    rtl
.endproc
.a16

;; Sets <SoundAddress> for the sound RAM, and has it go up with each byte.
;; In: X = the address
;; Keeps: A
;; Entry:
;;   SelectSoundRegister = does it for the sound chip's register in X
.proc SelectSoundMemory
    .a8
    pha
.if ROM_VERSION != 0
    rep #%00100000
    .a16
.endif
    txa

    ; In ROM 00 A is 8 bits wide, so the address's high byte stays as it was.
    sta l:SLOW_BANK + SoundAddress
.if ROM_VERSION != 0
    sep #%00100000
.endif
    .a8
    lda #SOUND_MEMORY | SOUND_ADDRESS_STEP
    bra SetControl

    ;; Does it for a register.
    SelectSoundRegister:
    pha
    txa
    sta l:SLOW_BANK + SoundAddress
    lda #SOUND_ADDRESS_STEP

    ;; Adds the volume, which is in the same register.
    SetControl:
    ora SoundVolume
    sta l:SLOW_BANK + SoundControl
    pla
    rts
.endproc
.a16

.if ROM_VERSION != 0
;; Has <SoundAddress> stay where it is after a byte.
.proc StopAddressStep
    .a8
    lda l:SLOW_BANK + SoundControl
    and #~(SOUND_ADDRESS_STEP | %00001111) & $FF
    ora SoundVolume
    sta l:SLOW_BANK + SoundControl
    rtl
.endproc
.endif
.a16

;; The first oscillator of each generator; the second comes after it. The last one is of the system's two oscillators.
GeneratorOscillators:
    .byte 0, 16, 8, 24, 4, 20, 12, 28, 2, 18, 10, 26, 6, 22, 14, 30

;; The generator of each oscillator.
OscillatorGenerators:
    .byte 0, 0, 8, 8, 4, 4, 12, 12, 2, 2, 10, 10, 6, 6, 14, 14
    .byte 1, 1, 9, 9, 5, 5, 13, 13, 3, 3, 11, 11, 7, 7, 15, 15

;; The offset of each generator's block in the tools' page.
GeneratorBlocks:
    .byte $00, $10, $20, $30, $40, $50, $60, $70, $80, $90, $A0, $B0, $C0, $D0, $E0

.if ROM_VERSION != 0
;; Fills the sound RAM with <SOUND_ZERO>, from address 0. The count of bytes comes from X, which <BootSoundTools> does
;; not set: X is 0 for all 64 KB, and otherwise the last X bytes stay.
;; In: X = 0 less the count of bytes
.proc FillSoundMemory
    sep #%00100000
    .a8
    rep #%00010000
    lda #0
    sta l:SLOW_BANK + SoundAddress
    sta l:SLOW_BANK + SoundAddress + 1
    lda #SOUND_MEMORY | SOUND_ADDRESS_STEP
    ora SoundVolume
    sta l:SLOW_BANK + SoundControl
    lda #SOUND_ZERO

    ;; Fills a byte.
    FillByte:
    sta l:SLOW_BANK + SoundData
    inx
    bne FillByte
    rep #%00110000
    .a16
    rts
.endproc
.endif

;; `ReadRamBlock`: copies bytes of the sound RAM to the machine's memory.
;; The stack has the memory's address, the sound RAM's address and the count of bytes. The page zero is on the stack
;; too, so that <CopyAddress> is the argument.
;; Out: A = 0 or the error, carry = set for an error
.proc ReadSoundBlock
    lda NoSoundChip
    and #$00FF
    beq CheckRange
    ldx #SOUND_ERROR_NO_CHIP
    ldy #8
    jmp LeaveSoundCall::LeaveWithErrorOnly

    ;; There is a sound chip.
    CheckRange:
    phd
    lda 9,s
    tax
    dec a
    clc
    adc 11,s
    bcc Copy

    ; The bytes go over the end of the sound RAM.
    ldx #SOUND_ERROR_RANGE
    ldy #8
    jmp LeaveSoundCall::LeaveWithError

    ;; The bytes are in the sound RAM.
    Copy:
    ldy #0
    lda 11,s
    sta l:SLOW_BANK + SoundAddress

    ; The page zero is the stack.
    tsc
    tcd
    sep #%00100000
    .a8
    lda #SOUND_MEMORY | SOUND_ADDRESS_STEP
    ora SoundVolume
    sta l:SLOW_BANK + SoundControl
    lda l:SLOW_BANK + SoundData

    ;; Copies a byte.
    CopyByte:
    lda l:SLOW_BANK + SoundData
    sta [CopyAddress],y
    iny
    dex
    bne CopyByte
    rep #%00100000
    .a16
    ldy #8
    jmp LeaveSoundCall
.endproc

;; `WriteRamBlock`: copies bytes of the machine's memory to the sound RAM.
;; The stack has the arguments of <ReadSoundBlock>.
;; Out: A = 0 or the error, carry = set for an error
.proc WriteSoundBlock
    lda NoSoundChip
    and #$00FF
    beq CheckRange

    ; The error goes in A here and not in X, so the caller gets another one.
    lda #SOUND_ERROR_NO_CHIP
    ldy #8
    jmp LeaveSoundCall::LeaveWithErrorOnly

    ;; There is a sound chip.
    CheckRange:
    phd
    lda 9,s
    tax
    dec a
    clc
    adc 11,s
    bcc Copy

    ; The bytes go over the end of the sound RAM.
    ldx #SOUND_ERROR_RANGE
    ldy #8
    jmp LeaveSoundCall::LeaveWithError

    ;; The bytes are in the sound RAM.
    Copy:
    ldy #0
    lda 11,s
    sta l:SLOW_BANK + SoundAddress

    ; The page zero is the stack.
    tsc
    tcd
    sep #%00100000
    .a8
    lda #SOUND_MEMORY | SOUND_ADDRESS_STEP
    ora SoundVolume
    sta l:SLOW_BANK + SoundControl

    ;; Copies a byte.
    CopyByte:
    lda [CopyAddress],y
    sta l:SLOW_BANK + SoundData
    iny
    dex
    bne CopyByte
    rep #%00100000
    .a16
    ldy #8
    jmp LeaveSoundCall
.endproc

;; SetSoundVolume: sets the volume of a generator, or the machine's for a number from <GENERATOR_COUNT> up.
;; The stack has the volume and the generator.
;; Out: A = 0, carry = clear
.proc ChangeVolume
    jsr FindVolume
    .a8
    lda 9,s
    bcs SetMachineVolume

    ; Both of the generator's oscillators get it.
    sta l:SLOW_BANK + SoundData
    sta l:SLOW_BANK + SoundData

    ;; Returns.
    Leave:
    rep #%00100000
    .a16
    ldy #4
    jmp LeaveSoundCall::LeaveGood

    ;; The volume of the machine is in bits 7-4.
    SetMachineVolume:
    sta ToolVolume
    lsr a
    lsr a
    lsr a
    lsr a
    sta SoundVolume
    sta l:SLOW_BANK + SoundControl
    bra Leave
.endproc

;; GetSoundVolume: puts a generator's volume, or the machine's, in the low byte of the caller's result. The high byte
;; stays as the caller left it.
;; The stack has the generator.
;; Out: A = 0, carry = clear
.proc ReadVolume
    jsr FindVolume
    .a8
    bcs MachineVolume
    lda l:SLOW_BANK + SoundData
    lda l:SLOW_BANK + SoundData
    bra GiveVolume

    ;; The volume of the machine.
    MachineVolume:
    lda ToolVolume

    ;; Puts it in the result.
    GiveVolume:
    sta 9,s
    rep #%00100000
    .a16
    ldy #2
    jmp LeaveSoundCall::LeaveGood
.endproc

;; Sets <SoundAddress> to the volume of a generator's first oscillator. The number of the generator is the last argument
;; of the function that calls it.
;; Out: carry = set for the machine's volume, A = 8 bits wide
.proc FindVolume
    sep #%00100000
    .a8
    lda 9,s
    cmp #GENERATOR_COUNT
    bcs Return
    xba
    lda #0
    xba
    tax
    lda l:FIRMWARE_BANK + GeneratorOscillators,x
    adc #SOUND_CHIP_VOLUMES
    sta l:SLOW_BANK + SoundAddress
    lda #SOUND_ADDRESS_STEP
    ora SoundVolume
    sta l:SLOW_BANK + SoundControl

    ;; The carry is set for the machine's volume.
    Return:
    rts
.endproc
.a16
