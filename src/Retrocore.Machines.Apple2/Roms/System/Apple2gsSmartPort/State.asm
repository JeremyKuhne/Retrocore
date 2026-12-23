; retrocore: style=strict
;; The data bank, the caller's page zero, and the drivers' parameters ($6F42-$6FC7).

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

;; Saves the caller's page zero from <SavedPage> on, and turns the internal ROM of slots 5 and 6 on.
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
    pea (MEMORY_BANK >> 16) * $0101
    plb
    plb
    lda SlotRomSelect
    sta a:SavedSlotRoms
    and #<(~SLOTS_5_6_ROMS)
    sta SlotRomSelect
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
    sep #%00110000
    .a8
    .i8
    jsr UseBankE1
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
