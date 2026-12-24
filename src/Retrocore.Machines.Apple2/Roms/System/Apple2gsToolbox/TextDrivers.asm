; retrocore: style=strict
;; The calls of the Text Tools to a device's driver: firmware in a slot, which runs in emulation mode, or a program's
;; routine ($AB6F-$AD16).

;; Calls a device.
;; The stack has the parameter for the driver, a word, which gets the driver's A.
;; In: A = the command with its flags, from <GetDriverFlags>, Y = the device
;; Out: X = the driver's error or 0 without firmware, or in ROM 03 0 or <ERROR_BAD_TEXT_DEVICE> without firmware,
;;   Y = the command with its flags if there is firmware, A = 16 bits wide, X = 16 bits wide, carry = set for an error
.proc CallDriver
    ;; What <BasicOutput> had, while the error output has it.
    OutputHook = $01

    ;; What <StateRegister> had.
    State = $03

    ;; The command with its flags.
    Command = $04

    ;; The driver's parameter, and then its A.
    Parameter = $0A

.if ROM_VERSION = 3
    ; Makes room under the driver's parameter for the slots as they are, and selects the device's.
    pha
    tax
    lda 3,s
    sta 1,s
    lda 5,s
    sta 3,s
    phx
    phy
    tya
    and #3
    asl a
    asl a
    tax
    lda a:TextDevicePlaces & $FFFF,x
    and #SLOT_CARD | SLOT_CARD - 1
    jsl SlotArbiterVector
    txa
    ply
    plx
    sta 5,s
    txa
.endif
    phb
    phd
    sep #%00100000
    .a8
    pha
    pea $E115
    plb
    plb
    lda a:TextDeviceTypes,y
    cmp #DEVICE_RAM
    bne CallFirmware

    ; The routine for a command is a jump at 3 times its number, from the driver's address on. The rtl goes there, and
    ; the routine's rtl comes back to <Returned>.
    sep #%00010000
    .i8
    tya
    asl a
    asl a
    tax
    rep #%00010000
    .i16
    lda 1,s
    pha
    and #COMMAND_MASK
    sta 1,s
    asl a
    clc
    adc 1,s
    sta 1,s
    rep #%00100000
    .a16
    and #$00FF
    clc
    adc a:TextDevicePlaces,x
    tay
    lda #0
    adc a:TextDevicePlaces + 2,x
    tax
    phk
    pea Returned - 1
    sep #%00100000
    .a8
    txa
    pha
    phy
    rep #%00100000
    .a16
    sec
    lda 1,s
    sbc #1
    sta 1,s
    sep #%00100000
    .a8
    lda 3,s
    sbc #0
    sta 3,s
    rep #%00100000
    .a16
    lda 14,s
    rtl

    ;; A program's routine returns here.
    Returned:
    sta 8,s
    sep #%00100000
    .a8
    pla
    pla
    tay
    rep #%00100000
    .a16
.if ROM_VERSION = 3
    brl ReturnGood
.else
    pld
    plb
    rts
.endif

    ;; The device is a slot's firmware.
    CallFirmware:
    .a8
    lda l:StateRegister
    pha
    lda #STATE_LANGUAGE_CARD_ROM
    sta l:StateRegister
    pea 0
    tsc
    tcd
    lda #0
    xba
    tya
    asl a
    asl a
    tay
    lda Command
    and #COMMAND_MASK | DRIVER_PASCAL_TABLE
    asl a
    tax
    bit Command
    lda Command
    dec a
    rep #%00110000
    .a16
    bne NotRead
    lda #ReadKey
    bra CallEntry

    ;; Looks for <COMMAND_WRITE>, to either output. ROM 00 does not: it writes with the firmware of the device's slot,
    ;; and not by the hook.
    NotRead:
.if ROM_VERSION != 0
    sep #%00100000
    .a8
    dec a
    rep #%00100000
    .a16
    bne NotWrite

    ;; Writes by the hook.
    WriteBasic:
    lda #CharacterOut
    bra CallEntry

    ;; It is another command.
    NotWrite:
    sep #%00100000
    .a8
    and #COMMAND_MASK | DRIVER_PASCAL_TABLE
    rep #%00100000
    .a16
    beq WriteBasic
.endif
    lda a:TextDevicePlaces,y
.if ROM_VERSION = 3
    and #SLOT_CARD - 1
.endif
    xba
    ora #SLOT_ROM_START
    sep #%00100000
    .a8
    phk
    plb
    ora a:EntryOffsets,x
    bvc CallEntry
    tax
    lda l:0,x

    ;; A has the address of the entry.
    CallEntry:
    .a16
    rep #%00100000
    pea FirmwareReturned - 1

    ; <RunEmulation> calls the entry, and then comes back to <FirmwareReturned>.
    dec a
    pha
    inc a
    xba
    tax
    asl a
    asl a
    asl a
    asl a
    tay
    lda 1,s
    inc a
    and #$FF00
    phx
    phy
    tax
    bvc CheckBasic

    ; The Pascal entries need the two bytes that say that the page has them.
    sep #%00100000
    .a8
    lda l:PASCAL_ID_1,x
    xba
    lda l:PASCAL_ID_2,x
    rep #%00100000
    .a16
    cmp #PASCAL_ID_1_VALUE << 8 | PASCAL_ID_2_VALUE
    beq Found

    ;; The slot has no such firmware. ROM 00 and ROM 01 lose the error in A.
    NoDevice:
    rep #%00110000
    pla
    pla
    pla
    pla
    pla
    sep #%00110000
    .a8
    .i8
    pla
    sta l:StateRegister
    pla
.if ROM_VERSION != 3
    pld
    plb
.endif
    rep #%00110000
    .a16
    .i16
    lda #ERROR_BAD_TEXT_DEVICE
.if ROM_VERSION = 3
    brl ReturnWithError
.else
    sec
    rts
.endif

    ;; Looks whether a slot's page has firmware, but not for a command that goes by a hook.
    CheckBasic:
    sep #%00100000
    .a8
    lda Command
.if ROM_VERSION != 0
    and #COMMAND_MASK | DRIVER_PASCAL_TABLE
    dec a
    beq Found
.endif
    dec a
    beq Found
    ldy #10
    lda l:0,x
    beq NoDevice

    ;; Reads the first byte again, up to 11 times: without firmware it changes, as the bus has other bytes.
    CompareNext:
    cmp l:0,x
    bne NoDevice
    dey
    bpl CompareNext

    ;; The slot has it.
    Found:
    .a16
    sep #%00100000
    .a8
    ply
    plx
    bit Command
    rep #%00100000
    .a16
    bpl GoOn

    ; The error output has a hook of its own.
    lda l:BasicOutput
    sta OutputHook
    lda ErrorOutputHook
    sta l:BasicOutput

    ;; Calls it with the parameter in A. X has the slot's page and Y the slot times 16.
    GoOn:
    lda Parameter
    brl RunEmulation

    ;; The firmware returns here.
    FirmwareReturned:
    sta Parameter

    ; Only the status of the Pascal entries has its carry kept. ROM 03 loses it later, at <ReturnGood>.
    php
    sep #%00100000
    .a8
    lda Command
    cmp #DRIVER_PASCAL | DRIVER_PASCAL_TABLE | COMMAND_STATUS
    beq TakeHook
    plp
    .a16
    clc
    php

    ;; Takes the hook back that the error output's call left.
    TakeHook:
    sep #%00100000
    .a8
    bit Command
    rep #%00100000
    .a16
    bpl Finish
    lda l:BasicOutput
    sta ErrorOutputHook
    lda OutputHook
    sta l:BasicOutput

    ;; Puts the machine's state back.
    Finish:
    plp
    pla
    sep #%00100000
    .a8
    pla
    sta l:StateRegister
    pla
    tay
    rep #%00110000
    .a16
.if ROM_VERSION = 3
    ;; There is no error.
    ReturnGood:
    lda #0

    ;; A has the error. Puts the slots back, and moves the return address and the parameter back up.
    ReturnWithError:
    cmp #1
    pld
    plb
    tax
    lda 5,s
    phx
    php
    tax
    phy
    lda #SLOTS_BACK
    jsl SlotArbiterVector
    ply
    plp
    plx
    lda 3,s
    sta 5,s
    lda 1,s
    sta 3,s
    pla
    txa

    ; This does nothing: the address is in ROM.
    sta $FF0010
.else
    pld
    plb
.endif
    rts
.endproc

.if ROM_VERSION = 0
;; The offset of the BASIC entry for output in a slot's ROM.
BASIC_OUTPUT = 7
.endif

;; For each command the low byte of an address in the slot's page, in a word: the page's start for the BASIC entry that
;; starts the device, the hooks' routines or in ROM 00 `BASIC_OUTPUT`, and then where the Pascal entries' offsets are.
EntryOffsets:
    .word SLOT_ROM_START
    .word ReadKey
.if ROM_VERSION = 0
    .word SLOT_ROM_START + BASIC_OUTPUT
.else
    .word CharacterOut
.endif
    .word 0, 0, 0, 0, 0
    .word SLOT_ROM_START + PASCAL_START
    .word SLOT_ROM_START + PASCAL_READ
    .word SLOT_ROM_START + PASCAL_WRITE
    .word SLOT_ROM_START + PASCAL_STATUS
    .word SLOT_ROM_START + PASCAL_CONTROL
    .word 0, 0, 0

;; Adds the flags of a device to a command.
;; In: A = the command, Y = the device
;; Out: A = the command with <DRIVER_PASCAL>, <DRIVER_PASCAL_TABLE> and <DRIVER_ERROR_OUTPUT>
;; Keeps: B, X, Y
.proc GetDriverFlags
    .a8
    .i8
    phb
    pea $E115
    plb
    plb
    pha
    lda a:TextDeviceTypes,y
    beq CheckOutput
    dec a
    bne CheckOutput
    pla
    ora #DRIVER_PASCAL | DRIVER_PASCAL_TABLE
    pha

    ;; Looks whether it is the error output.
    CheckOutput:
    cpy #TEXT_ERROR_OUTPUT
    bne Return
    pla
    ora #DRIVER_ERROR_OUTPUT
    pha

    ;; Returns.
    Return:
    pla
    plb
    rts
.endproc
.a16
.i16
