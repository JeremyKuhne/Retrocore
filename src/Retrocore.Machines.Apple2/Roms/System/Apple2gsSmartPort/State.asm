; retrocore: style=strict
;; The data bank, the caller's page zero, and the drivers' parameters ($6F42-$6FC7).

.if ROM_VERSION = 3
;; Makes bank 0 the data bank.
;; Out: DBR = 0
;; Keeps: A, X, Y
.proc UseBank0
    pea 0
    bra UseBankE1::SetBank
.endproc

;; Makes bank $E1 the data bank, where the firmware's memory and the switches are.
;; Out: DBR = $E1
;; Keeps: A, X, Y
;; Entry:
;;   SetBank = with the bank twice on the stack
.proc UseBankE1
    pea (MEMORY_BANK >> 16) * $0101

    ;; Takes the bank from the stack, twice.
    SetBank:
    plb
    plb
    rts
.endproc
.else
;; Makes bank $E1 the data bank, where the firmware's memory and the switches are.
;; Out: DBR = $E1
;; Keeps: A, X, Y
.proc UseBankE1
    pea (MEMORY_BANK >> 16) * $0101
    bra UseBank0::SetBank
.endproc

;; Makes bank 0 the data bank.
;; Out: DBR = 0
;; Keeps: A, X, Y
;; Entry:
;;   SetBank = with the bank twice on the stack
.proc UseBank0
    pea 0

    ;; Takes the bank from the stack, twice.
    SetBank:
    plb
    plb
    rts
.endproc
.endif

;; Saves the caller's page zero from <SavedPage> on, and turns the internal ROM of slot 6 on, and in ROM 00 and ROM 01
;; slot 5's too.
;; Keeps: DBR
.proc SaveZeroPage
    phb
    rep #%00110000
    .a16
    .i16
    lda #SAVED_PAGE_SIZE - 1
    ldy #.loword(SavedZeroPage)
    ldx #SavedPage
    mvn 0, .bankbyte(SavedZeroPage)
    sep #%00110000
    .a8
    .i8
.if ROM_VERSION = 3
    jsr UseBankE1
    lda SlotRomSelect
    sta a:SavedSlotRoms

    ; Asks for the disk port in slot 6.
    rep #%00110000
    .a16
    .i16
    lda #ARBITER_INTERNAL_SLOT_6
    jsl SlotArbiterVector
    stx a:SavedArbiterSlots
    sep #%00110000
    .a8
    .i8
    lda a:SavedSlotRoms
    and #<(~SLOT_6_ROM)
    sta SlotRomSelect
.else
    pea (MEMORY_BANK >> 16) * $0101
    plb
    plb
    lda SlotRomSelect
    sta a:SavedSlotRoms
    and #<(~SLOTS_5_6_ROMS)
    sta SlotRomSelect
.endif
    plb
    rts
.endproc

;; Puts back what <SaveZeroPage> saved.
;; Keeps: DBR
.proc RestoreZeroPage
    phb
    rep #%00110000
    .a16
    .i16
    lda #SAVED_PAGE_SIZE - 1
    ldx #.loword(SavedZeroPage)
    ldy #SavedPage
    mvn .bankbyte(SavedZeroPage), 0
.if ROM_VERSION = 3
    jsr UseBankE1
    ldx a:SavedArbiterSlots
    lda #ARBITER_PUT_BACK
    jsl SlotArbiterVector
    sep #%00110000
    .a8
    .i8
.else
    sep #%00110000
    .a8
    .i8
    jsr UseBankE1
.endif
    lda a:SavedSlotRoms
    sta SlotRomSelect
    plb
    rts
.endproc

;; Saves SmartPort's own page zero while the interrupts have the caller's.
;; Keeps: DBR
.proc SaveOwnZeroPage
    phb
    rep #%00110000
    .a16
    .i16
    lda #SAVED_PAGE_SIZE - 1
    ldy #.loword(OwnZeroPage)
    ldx #SavedPage
    mvn 0, .bankbyte(OwnZeroPage)
    sep #%00110000
    .a8
    .i8
    plb
    rts
.endproc

;; Puts back what <SaveOwnZeroPage> saved.
;; Keeps: DBR
.proc RestoreOwnZeroPage
    phb
    rep #%00110000
    .a16
    .i16
    lda #SAVED_PAGE_SIZE - 1
    ldx #.loword(OwnZeroPage)
    ldy #SavedPage
    mvn .bankbyte(OwnZeroPage), 0
    sep #%00110000
    .a8
    .i8
    plb
    rts
.endproc

;; Gets ready to call the code of a device that is not on the bus. ProDOS's status goes to <DeviceParameters>, for
;; <EndCall>.
;; In: DBR = $E1
;; Keeps: DBR
;; Out: A = the count of parameters, X = the unit
.proc PrepareDriver
    lda a:SmartPortCallKind
    bpl GetCount
    lda Command
    bne GetCount
    lda #<DeviceParameters
    ldx #>DeviceParameters
    sta BufferPointer
    stx BufferPointer + 1

    ;; The unit, and the count of parameters.
    GetCount:
    ldx Unit
    lda ParameterCount
    rts
.endproc
