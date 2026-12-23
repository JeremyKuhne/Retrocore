; retrocore: style=strict
;; The Control Panel's keys.

;; What <GetPanelKey> returns after an up or down arrow.
KEY_NONE = 0

;; Waits for a key of the Control Panel's, and moves the inverse row for the up and down arrows, around the ends and
;; past the rows without a setting. In ROM 03 it does not stop at the row of a port's device either, and not at slots 3
;; to 6 on a machine where `CheckFixedSlots` says so.
;; Out: A = the key, or <KEY_NONE> for an arrow up or down; Panel::Row = the row
.proc GetPanelKey
    cli
.if ROM_VERSION = 3
    jsr IsDeviceRow
    beq SecondRow
.endif
    jsr WaitForPanelKey
    cmp #KEY_UP_ARROW
    beq Up
    cmp #KEY_DOWN_ARROW
    beq Down
    rts

    ;; Goes to the row above.
    Up:
    lda Panel::Row
    bne RowAbove
    lda Panel::RowCount
    sta Panel::Row

    ;; Goes up a row.
    RowAbove:
    dec Panel::Row
    ldx Panel::Row
    lda Panel::RowNumbers,x
    bmi Up
.if ROM_VERSION = 3
    jsr IsDeviceRow
    bne CheckSlotsUp
    lda Panel::Row
    bne Moved

    ; The first row is the port's device. The last one is the fifth with AppleTalk, and the twelfth with a device.
    jsr IsPrinterNetwork
    beq LastNetworkRow
    jsr IsModemNetwork
    beq LastNetworkRow
    lda #PORT_ROWS - 1
    bra SetRow

    ;; Goes to the last row that a port with AppleTalk has.
    LastNetworkRow:
    lda #NETWORK_PORT_ROWS - 1
    bra SetRow

    ;; Goes from slot 7 to slot 2.
    CheckSlotsUp:
    jsr CheckFixedSlots
    bcs Moved
    lda Panel::Row
    cmp #5
    bne Moved
    lda #1
    bra SetRow
.else
    bra Moved
.endif

    ;; Goes to the row below.
    Down:
    lda Panel::Row
    inc a
    cmp Panel::RowCount
    bcc RowBelow
    lda #$FF
    sta Panel::Row

    ;; Goes down a row.
    RowBelow:
    inc Panel::Row
    ldx Panel::Row
    lda Panel::RowNumbers,x
    bmi Down
.if ROM_VERSION = 3
    jsr IsDeviceRow
    bne CheckSlotsDown
    lda Panel::Row
    bne Moved

    ;; Goes to the second row.
    SecondRow:
    lda #1

    ;; Makes A the row.
    SetRow:
    sta Panel::Row
.endif

    ;; Says that the row changed.
    Moved:
    lda #KEY_NONE
    rts
.if ROM_VERSION = 3

    ;; Goes from slot 2 to slot 7.
    CheckSlotsDown:
    jsr CheckFixedSlots
    bcs Moved
    lda Panel::Row
    cmp #2
    bne Moved
    lda #6
    bra SetRow
.endif
.endproc

;; Waits for an arrow, Escape or Return, and rings the bell for the other keys.
;; Out: A = the key, carry = set for the left and right arrows, clear for the others
.proc WaitForPanelKey
    jsr TakeKey
    bpl WaitForPanelKey
.if ROM_VERSION = 3
    cmp #KEY_ESCAPE
    beq ClearCarry
    cmp #KEY_RETURN
    beq ClearCarry
.endif
    cmp #KEY_UP_ARROW
    beq ClearCarry
    cmp #KEY_DOWN_ARROW
    beq ClearCarry
    cmp #KEY_LEFT_ARROW
    beq Done
    cmp #KEY_RIGHT_ARROW
    beq Done
.if ROM_VERSION != 3
    cmp #KEY_ESCAPE
    beq ClearCarry
    cmp #KEY_RETURN
    beq ClearCarry
.endif
    jsr RingBell
    bra WaitForPanelKey

    ;; Returns with the carry clear.
    ClearCarry:
    clc
    Done:
    rts
.endproc
.if ROM_VERSION = 3

;; Finds whether the slots' screen leaves out slots 3 to 6, and "Your Card" for slots 1 and 2: when the ADB
;; microcontroller of a machine with 1 MB has bit 7 of <MicrocontrollerFlags> set.
;; Out: carry = clear when it does, set when it does not, and for the other screens
.proc CheckFixedSlots
    lda MicroVersion
    cmp #MICRO_VERSION_1_MB
    bcc AllSlots
    lda MicrocontrollerFlags
    bpl AllSlots
    lda Panel::Screen
    cmp #Screens::Slots
    bne AllSlots
    clc
    rts

    ;; All can change.
    AllSlots:
    sec
    rts
.endproc
.endif
