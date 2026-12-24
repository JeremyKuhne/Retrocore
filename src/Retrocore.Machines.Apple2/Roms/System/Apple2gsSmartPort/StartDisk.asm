; retrocore: style=strict
;; The start from a disk, and SmartPort's own ($6FC8-$70A9).

;; Reads block 0 of the first device to $0800, for the start of the machine and `PR#5`. Goes to <ShowStartError> after
;; an error, and when it is not a boot block, whose first byte is 1 and whose second is not 0.
;; Out: carry = clear, with X = <PRODOS_UNIT>, the unit for the boot block; set when nothing starts, with A = <ERROR_IO>
;; Out: DBR = $E1, or 0 after a message
.proc StartFromDisk
.if ROM_VERSION = 3
    lda SettingStartup
    cmp StartupUsed
    beq MakeCall

    ; Has the devices found again: the check byte does not go with this.
    lda #$EE
    sta SmartPortValid

    ;; Reads the block as ProDOS does.
    MakeCall:
    ldx #START_CALL_SIZE - 1

    ;; The next byte of the call.
    NextParameter:
    lda l:FIRMWARE_BANK + StartCall,x
    sta l:ProDosCall,x
    dex
    bpl NextParameter

    ; With a 2 at the entry of ProDOS 8, a RAM disk without a directory gets ProDOS's when it starts the machine.
    lda RamDiskUnit
    beq Read
    cmp UnitMap
    bne Read
    lda RamDiskFormatted
    bmi Read
    lda #2
    sta l:PRODOS_ENTRY

    ;; Reads block 0.
    Read:
.else
    lda #BUS_READY
    sta l:BusState
    lda SmartPortValid
    cmp #SMARTPORT_VALID
    bne FindAgain
    eor #$FF
    eor SmartPortValidCheck
    bne FindAgain
    lda SettingStartup
    cmp StartupUsed
    beq MakeCall

    ;; Has the devices found again.
    FindAgain:
    lda #$AA
    sta SmartPortValid

    ;; Reads the block as ProDOS does.
    MakeCall:
    ldy #START_CALL_SIZE - 1

    ;; The next byte of the call.
    NextParameter:
    lda a:StartCall,y
    jsr UseBank0
    sta a:ProDosCall,y
    phk
    plb
    dey
    bpl NextParameter
.endif
    jsl FIRMWARE_BANK + RunCall
    bcs ShowStartError
    lda l:BootSector
    tax
    dex
    bne ShowStartError
    lda l:BootSector + 1
    beq ShowStartError
    ldx #PRODOS_UNIT
    clc
    rtl
.endproc

;; Clears the screen and says why no disk starts, unless the start of the machine looks at one slot after another:
;; <SlotPointer> is at the slot's ROM page then.
;; In: DiskError = the error
;; Out: A = <ERROR_IO>, carry = set
;; Out: DBR = 0 after a message, and otherwise the caller's
.proc ShowStartError
    clc
    xce
    php
    sep #%00110000
    lda SlotPointer + 1
    cmp l:ExpansionRomSlot
    beq Return
    jsr UseBank0

    ; The internal ROM, and main memory with the ROM in the language card's place.
    lda SlotRomSelect
    pha
    and #<(~SLOTS_5_6_ROMS)
    sta SlotRomSelect
    lda StateRegister
    pha
    lda #STATE_LANGUAGE_CARD_ROM
    sta StateRegister

    ; <ClearForMessage> runs in emulation mode.
    sec
    xce
    php
    jsl ClearForMessage
    plp
    xce
.if ROM_VERSION = 0

    ; Puts the switches back.
    pla
    sta StateRegister
    pla
    sta SlotRomSelect
.endif
    ldx #MESSAGE_IO_ERROR
    lda DiskError
    bne CheckNoDrive
    ldx #MESSAGE_NOT_STARTUP

    ;; No drive.
    CheckNoDrive:
    cmp #ERROR_NO_DRIVE
    bne CheckOffLine
    ldx #MESSAGE_NO_DEVICE

    ;; No disk.
    CheckOffLine:
    cmp #ERROR_OFFLINE
    bne Print
    ldx #MESSAGE_CHECK_STARTUP

    ;; Prints the message.
    Print:
    txa
    jsr PrintMessage
.if ROM_VERSION != 0

    ; Puts the switches back.
    pla
    sta StateRegister
    pla
    sta SlotRomSelect
.endif

    ;; The caller's mode, and the carry.
    Return:
    lda #ERROR_IO
    plp
    xce
    sec
    rtl
.endproc

;; ProDOS's call to read the first block: `ReadBlock`, slot 5's first unit, the buffer and the block.
StartCall:
    .byte $01, PRODOS_UNIT
    .word BootSector, 0

;; The bytes of <StartCall>.
START_CALL_SIZE = * - StartCall

;; Starts SmartPort as the power comes on, and finds the devices.
;; Keeps: DBR
.proc InitializeSmartPort
    php
    sei
    lda 1,s
    sta CallerStatus
    phb
    jsr UseBankE1
    jsr SaveZeroPage
    lda l:SpeedRegister
    pha
.if ROM_VERSION = 0
    lda #SPEED_FAST | SPEED_MOTORS & ~SPEED_SLOT_6_MOTOR
.else
    and #<(~SPEED_SLOT_6_MOTOR)
    ora #SPEED_FAST
.endif
    sta SpeedRegister
    phb
.if ROM_VERSION = 3
    lda #0
    sta ClearedAtStart
    sta ClearedAtStart + 1

    ; Init's parameter says whether the devices were known.
    lda SmartPortValid
    eor #$FF
    cmp SmartPortValidCheck
    bne First
    lda #INIT_AGAIN
    bra Find

    ;; The power has come on.
    First:
    lda #0

    ;; Finds the devices.
    Find:
.else
    lda #$FF
    sta SmartPortValid
    lda #BUS_READY
    sta l:BusState
    lda #0
.endif
    jsr FindDevices
    jsr ReleaseIwm
    plb
    pla
    sta SpeedRegister
    jsr RestoreZeroPage
    plb
    plp
    rts
.endproc
