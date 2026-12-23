; retrocore: style=strict
;; The start from a disk, and SmartPort's own ($6FC8-$70A9).

;; Reads block 0 of the first device to $0800, for the start of the machine and `PR#5`. Goes to <ShowStartError> after
;; an error, and when it is not a boot block, whose first byte is 1 and whose second is not 0.
;; Out: carry = clear, with X = <PRODOS_UNIT>, the unit for the boot block; set when nothing starts, with A = <ERROR_IO>
;; Out: DBR = $E1, or 0 after a message
.proc StartFromDisk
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

    ;; Prints the message, and puts the switches back.
    Print:
    txa
    jsr PrintMessage
    pla
    sta StateRegister
    pla
    sta SlotRomSelect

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
    and #<(~SPEED_SLOT_6_MOTOR)
    ora #SPEED_FAST
    sta SpeedRegister
    phb
    lda #$FF
    sta SmartPortValid
    lda #BUS_READY
    sta l:BusState
    lda #0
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
