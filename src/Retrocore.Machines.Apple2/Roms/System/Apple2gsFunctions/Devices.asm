; retrocore: style=strict
;; The devices' reset, and what makes the machine as the Control Panel's settings have it.

;; Starts the devices again after the ADB microcontroller has reset itself: what <MicroVector> jumps to. It is
;; <ResetDevices> with the firmware's cursor kept.
;; Out: carry = clear
.proc MicroInterrupt
    lda CursorCharacter
    pha
    jsr ResetDevices
    pla
    sta CursorCharacter
    clc
    rtl
.endproc

;; Resets the devices (function $A3, or $91 in ROM 00): the serial ports' clock, the firmware's memory, the settings and
;; the ADB microcontroller.
;;
;; When <SoftEntryVector> is valid, the machine was running: the slots stay as they are but for slot 3, and the Tool
;; Locator is reset. Otherwise the machine is starting, and the slots follow the settings too.
.proc ResetDevices
    lda #SCC_CLOCK_CONTROL
    sta SccCommandA
    lda #SCC_CLOCK_BY_CRYSTAL
    sta SccCommandA
    jsr ResetMemory
    jsl FIRMWARE_BANK + ReadSettings

    ; <ResetAdb> takes the vectors for the flush of the keyboard and for the microcontroller's abort, so they are kept.
    phb
    jsr SetFirmwareDataBank
.if ROM_VERSION = 3

    ; The slot of the network: 2 or 1, or 0 without one.
    stz a:NetworkSlots
    stz a:NetworkSlots + 1
    stz a:NetworkSlots + 2
    lda a:SettingSlots + 2
    cmp #SLOT_APPLETALK
    beq SetNetworkSlot
    lda a:SettingSlot1
    cmp #SLOT_APPLETALK
    bne KeepVectors
    .assert SLOT_APPLETALK - 1 = 1, "Slot 1 is the setting less 1, and slot 2 the setting."
    dec a

    ;; Stores it.
    SetNetworkSlot:
    sta a:NetworkSlots
    sta a:NetworkSlots + 1
    sta a:NetworkSlots + 2

    ;; Keeps the vectors.
    KeepVectors:
    ldx #KEPT_VECTOR_BYTES - 1

    ;; Pushes a byte of them.
    KeepVector:
    lda a:FlushVector,x
.else
    ldx #KEPT_VECTOR_BYTES - 1

    ;; Pushes a byte of them.
    KeepVector:
    lda l:FlushVector,x
.endif
    pha
    dex
    bpl KeepVector
    jsr ResetAdb
.if ROM_VERSION != 0
    jsr ResetAdb
.endif
    ldx #0

    ;; Pulls a byte of them.
    RestoreVector:
    pla
.if ROM_VERSION = 3
    sta a:FlushVector,x
.else
    sta l:FlushVector,x
.endif
    inx
    cpx #KEPT_VECTOR_BYTES
    bne RestoreVector
    plb
.if ROM_VERSION = 3

    ; Once after the power comes on, clears the slots' bytes in the screen's holes.
    lda SlotHolesCleared
    bne HolesClear
    lda #$FF
    sta SlotHolesCleared
    lda #0
    ldx #8

    ;; Clears a slot's eight bytes, from slot 7's down to slot 1's.
    ClearHoles:
    dex
    beq HolesClear
    sta SlotHoles,x
    sta SlotHoles + $80,x
    sta SlotHoles + $100,x
    sta SlotHoles + $180,x
    sta SlotHoles + $200,x
    sta SlotHoles + $280,x
    sta SlotHoles + $300,x
    sta SlotHoles + $380,x
    bra ClearHoles

    ;; They are clear.
    HolesClear:
.endif
    jsr CheckSoftEntry
    bne ColdStart
    lda SlotRomSettings
    jsr SelectSlots::Slot3

    ; Carry set leaves the slots alone. The byte after it is the opcode of bcc, which is not taken: its displacement is
    ; the clc.
    sec
    .byte BCC_OPCODE

    ;; The machine is starting: the slots follow the settings.
    ColdStart:
    clc
    jsl FIRMWARE_BANK + ApplySettings
    jsr CheckSoftEntry
    bne Done
    rep #%00110000
    .a16
    .i16
    ldx #TOOL_RESET_LOCATOR
    jsl ToolDispatcher
    sep #%00110000
    .a8
    .i8

    ;; Returns.
    Done:
    rts
.endproc

;; Finds whether <SoftEntryVector> is valid, as the reset handler does.
;; Out: zero = set when it is
;; Keeps: X, Y
.proc CheckSoftEntry
    lda SoftEntryVector + 1
    eor #SOFT_ENTRY_CHECK
    cmp SoftEntryCheck
    rts
.endproc

;; Reads the settings from the chip and makes the machine as they have it: the vector at $E10094 comes here.
;; In: carry = clear to select the slots too, set to leave them
;; Out: carry = clear
;; Also: TOBRAMSETUP (IIGSFR87)
.proc ApplySettings
    php
    sei

.if ROM_VERSION != 0
    ; The slots' ROMs, and ROM in the language card's area.
    lda StateRegister
    pha
    and #<~STATE_INTERNAL_ROM
    ora #STATE_LANGUAGE_CARD_ROM
    sta StateRegister
.endif
    php
    jsr ApplyMost
    plp
    bcs KeepSlots
    jsr SelectSlots

    ;; Sets the speed register, and the slots as <SlotRomSettings> has them.
    KeepSlots:
    jsr RestoreSlotsAndSpeed
.if ROM_VERSION != 0
    pla
    sta StateRegister
.endif
    plp
    clc
    rtl
.endproc

;; Gives each slot its card or its built-in firmware, as the settings have it.
;; Entry:
;;   Slot3 = selects slot 3's alone
.proc SelectSlots
    ldx #7
    lda #0

    ;; Adds a slot's bit, from slot 7 down to 1. Each slot's ends up as the bit with the slot's number.
    NextSlot:
    ora l:SettingSlots,x
    asl a
    dex
    bne NextSlot

    ; Bits 0 and 3 stay 0: slot 3 has soft switches of its own.
.if ROM_VERSION = 3
    and #%11110000

    ; Slots 1 and 2 have more values, and only one of them is a card's.
    tax
    lda SettingSlots + 2
    cmp #SLOT_CARD
    bne CheckSlot1
    txa
    ora #%00000100
    tax

    ;; Slot 1.
    CheckSlot1:
    lda SettingSlot1
    cmp #SLOT_CARD
    bne HaveSlots
    txa
    ora #%00000010
    tax

    ;; X has a bit for each card.
    HaveSlots:
    txa
.else
    and #%11110110
.endif
    sta SlotRomSelect
    sta SlotRomSettings

    ;; Selects slot 3's alone.
    Slot3:
    sta SlotC3RomOff
    lda SettingSlots + 3
    beq Done
    sta SlotC3RomOn

    ;; Returns.
    Done:
    rts
.endproc

;; Reads the settings, and applies all of them but the slots.
.proc ApplyMost
    jsl FIRMWARE_BANK + ReadSettings
    phb
    jsr SetFirmwareDataBank
    stz a:ShowingBreak

    ; Bit 0 to bit 7.
    clc
    lda a:SettingSpeed
    ror a
    ror a
    sta a:ProgramSpeed
    jsr ApplyDisplay
    lda SoundControl
    and #%11110000
    ora a:SettingVolume
    sta SoundControl
    lda a:SettingVolume
    sta a:SoundVolume
    asl a
    asl a
    asl a
    asl a
    sta a:ToolVolume
    jsr StartBlink
.if ROM_VERSION = 3
    jsr ResetAdb::SendAll
.else
    jsr SendAdbSettings
.endif
    plb
    rts
.endproc

;; Applies the display's settings: the colors, the border, 50 or 60 Hz, the character set's language, and color or
;; monochrome. The Control Panel calls it too.
.proc ApplyDisplay
    phb
    jsr SetFirmwareDataBank
    lda a:SettingTextColor
    asl a
    asl a
    asl a
    asl a
    ora a:SettingBackground
    sta TextColors

    ; The border's color is the low half of the clock's register.
    lda ClockControl
    and #%11110000
    ora a:SettingBorder
    sta ClockControl
    lda #%11110000
    trb LanguageSelect

    ; The language in bits 7-5, 50 Hz in bit 4, and bit 3 set to use the language.
    lda a:SettingLanguage
    asl a
    ora a:SettingFrequency
    asl a
    asl a
    asl a
    asl a
    ora #%00001000
    tsb LanguageSelect

    ; Bit 0 of the monochrome setting goes to bit 7 of its register, and to the bit of double hi-res.
    lda #VIDEO_DOUBLE_HI_RES_MONO
    trb VideoMode
.if ROM_VERSION != 0
    clc
.endif
    lda a:SettingMonochrome
    ror a
    ror a
    sta MonochromeSelect
    ror a
    ror a
    tsb VideoMode
    plb
    rts
.endproc
