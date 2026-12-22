; retrocore: style=strict
;; The Control Panel's keys, the tables of the screen it shows, and the time that it shows each second, $9A4F-$9C50.

;; What <GetPanelKey> returns after an up or down arrow.
KEY_NONE = 0

;; Waits for a key of the Control Panel's, and moves the inverse row for the up and down arrows, around the ends and
;; past the rows without a setting.
;; Out: A = the key, or <KEY_NONE> for an arrow up or down; Panel::Row = the row
.proc GetPanelKey
    cli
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
    bra Moved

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

    ;; Says that the row changed.
    Moved:
    lda #KEY_NONE
    rts
.endproc

;; Waits for an arrow, Escape or Return, and rings the bell for the other keys.
;; Out: A = the key, carry = set for the left and right arrows, clear for the others
.proc WaitForPanelKey
    jsr TakeKey
    bpl WaitForPanelKey
    cmp #KEY_UP_ARROW
    beq ClearCarry
    cmp #KEY_DOWN_ARROW
    beq ClearCarry
    cmp #KEY_LEFT_ARROW
    beq Done
    cmp #KEY_RIGHT_ARROW
    beq Done
    cmp #KEY_ESCAPE
    beq ClearCarry
    cmp #KEY_RETURN
    beq ClearCarry
    jsr RingBell
    bra WaitForPanelKey

    ;; Returns with the carry clear.
    ClearCarry:
    clc
    Done:
    rts
.endproc

;; Clears the screen from a line down.
;; In: Y = the line
.proc ClearFromLine
    lda WindowTop
    pha
    stz CursorColumn
    sty CV
    sty WindowTop
    jsr CallVerticalTab
    jsr CallHome
    pla
    sta WindowTop
    rts
.endproc

;; Sets <Panel::Flags>, <Panel::RowCount>, <Panel::RowNumbers> and <Panel::RowSettings> for the screen.
.proc SetScreenRows
    ldx Panel::Screen
    lda l:FIRMWARE_BANK + ScreenFlags,x
    sta Panel::Flags
    and #SCREEN_ROWS
    sta Panel::RowCount
    txa
    asl a
    tax
    lda l:FIRMWARE_BANK + RowsWithoutSettings + 1,x
    xba
    lda l:FIRMWARE_BANK + RowsWithoutSettings,x
    ldx #0

    ;; Rows 0-7.
    LowRow:
    jsr SetRowNumber
    cpx #8
    bcc LowRow
    xba

    ;; Rows 8-15.
    HighRow:
    jsr SetRowNumber
    cpx #16
    bcc HighRow

    ; Counts the settings.
    ldx #0
    txy

    ;; Sets a row's setting.
    NextRow:
    lda Panel::RowNumbers,x
    cmp #ROW_WITHOUT_SETTING
    sty Panel::RowSettings,x
    inx
    bcs CheckEnd
    iny

    ;; Goes on to the next row.
    CheckEnd:
    cpx #16
    bcc NextRow
    rts
.endproc

;; Sets an entry of <Panel::RowNumbers>.
;; In: X = the row, A = its bit of <RowsWithoutSettings> in bit 0
;; Out: X = the next row, A = its bit in bit 0
.proc SetRowNumber
    lsr a
    pha
    ldy #ROW_WITHOUT_SETTING
    bcs Store
    txy

    ;; Stores the number.
    Store:
    sty Panel::RowNumbers,x
    pla
    inx
    rts
.endproc

;; Sets the four pointers from <Panel::ValueMessages> on for the screen.
;; Out: X = twice the screen
.proc SetRowPointers
    phb
    phk
    plb
    ldx Panel::Screen
    lda a:ScreenMessages,x
    sta Panel::ValueMessages
    lda a:ScreenDefaults,x
    sta Panel::Defaults
    lda a:ScreenSettings,x
    sta Panel::Settings
    lda a:ScreenLimits,x
    sta Panel::Limits
    lda #.bankbyte(Settings)
    sta Panel::Settings + 2
    phk
    pla
    sta Panel::ValueMessages + 2
    sta Panel::Defaults + 2
    sta Panel::Limits + 2
    lda #>SettingMessages::Port
    .assert >SettingMessages::Port = >SettingLimits, "The tables are in one page."
    .assert >SettingMessages::Port = >(SettingDefaults + SETTING_RAM_DISK_MAXIMUM), "The tables are in one page."
    sta Panel::ValueMessages + 1
    sta Panel::Defaults + 1
    sta Panel::Limits + 1
    lda #>.loword(Settings)
    sta Panel::Settings + 1
    txa
    asl a
    tax
    plb
    rts
.endproc

;; Gets the message with the name of the screen's first row.
;; Out: A, Panel::FirstRowMessage = the message, X = the screen
.proc GetFirstRowMessage
    ldx Panel::Screen
    lda l:FIRMWARE_BANK + FirstRowMessages,x
    sta Panel::FirstRowMessage
    rts
.endproc

;; The first size of the RAM disk that a byte can't count in <RAM_DISK_UNIT>, in banks: 8 MB.
RAM_DISK_LIMIT_BANKS = $80

;; Gets the value of a row's setting, and its limit.
;; In: Panel::Row = the row
;; Out: A = the value, Y = the setting, of <Panel::RowSettings>, X = the row, Panel::ValueLimit = its limit
;; Entry:
;;   Row = makes X the row first
.proc GetRowValue
    ldx Panel::Row

    ;; Makes X the row.
    Row:
    stx Panel::Row
    jsr SetRowPointers
    ldx Panel::Row
    ldy Panel::RowSettings,x
    lda [Panel::Limits],y
    bpl SetLimit
    pha
    lda Panel::Screen
    cmp #Screens::Clock
    beq GetClockLimit
    cmp #Screens::Options
    beq GetListLimit

    ; The RAM disk's sizes: counts the units of the expansion memory, and one more for 0.
    phy
    ldy #$FF
    rep #%00100000
    .a16
    pea 0
    pea RAM_DISK_UNIT
    lda Panel::ExpansionRam
    sta Panel::Bytes
    lda Panel::ExpansionRam + 2
    sta Panel::Bytes + 2
    cmp #RAM_DISK_LIMIT_BANKS
    bcs StoreCount
    iny

    ;; Subtracts a unit.
    NextUnit:
    sec
    iny
    lda Panel::Bytes
    sbc 1,s
    sta Panel::Bytes
    lda Panel::Bytes + 2
    sbc 3,s
    sta Panel::Bytes + 2
    bcs NextUnit

    ;; Stores the count, or 255 for 8 MB and more.
    StoreCount:
    sty Panel::ValueLimit
    pla
    pla
    sep #%00110000
    .a8
    ply
    pla
    bra GetValue

    ;; A limit of the clock's above 127, which none is.
    GetClockLimit:
    pla
    phb
    phk
    plb
    lda a:ClockLimits,y
    plb
    bra SetLimit

    ;; The count of the languages or the layouts, by bit 6 of the limit.
    GetListLimit:
    pla
    asl a
    bmi GetLayoutLimit
    lda SettingLanguageCount
    bra SetLimit

    ;; The count of the layouts.
    GetLayoutLimit:
    lda SettingLayoutCount

    ;; Stores the limit.
    SetLimit:
    sta Panel::ValueLimit

    ;; Gets the value.
    GetValue:
    lda [Panel::Settings],y
    rts
.endproc

;; Stores a color, and finds whether the text and the background have the same one now.
;; In: A = the color, Y = the setting, of <Panel::RowSettings>, Panel::Row = the row
;; Out: carry = set when they have, clear for other colors or the border's
;; Keeps: A, Y
.proc StoreColor
    pha
    sta [Panel::Settings],y
    ldx Panel::Row
    cpx #ROW_FIRST_COLOR
    beq Compare
    cpx #ROW_FIRST_COLOR + 1
    beq Compare

    ;; The color is good.
    Good:
    pla
    clc
    rts

    ;; Compares the text's with the background's.
    Compare:
    lda SettingTextColor
    cmp SettingBackground
    bne Good
    pla
    sec
    rts
.endproc

;; Prints normal characters from here on, and capitals without bit 7 as MouseText.
;; Keeps: A, X, Y
;; Entry:
;;   Print = prints A, and pulls Y, X and A
;;   PullRegisters = pulls Y, X and A
.proc SetNormalText
    pha
    phx
    phy
    jsr SetNormal
    lda #MOUSETEXT_ON

    ;; Prints A, and pulls Y, X and A.
    Print:
    jsr CallCharacterOut

    ;; Pulls Y, X and A.
    PullRegisters:
    ply
    plx
    pla
    rts
.endproc

;; Prints inverse characters from here on, without MouseText.
;; Keeps: A, X, Y
.proc SetInverse
    pha
    phx
    phy
    lda #INVERSE_WITHOUT_MOUSETEXT
    sta InverseMask
    lda #MOUSETEXT_OFF
    bra SetNormalText::Print
.endproc

;; What <SetInverse> puts in <InverseMask>, for <EightyColumns::Mode> to have inverse on: bit 7 clear.
INVERSE_WITHOUT_MOUSETEXT = %01111111

;; Prints the time on the screens that show it: <SecondVector> comes here for the clock's interrupt while the Control
;; Panel runs.
;; Out: carry = clear, as the interrupt is dealt with
.proc ShowTimeEachSecond
    jsr SaveScreenHoles
    pei (TextBase)
    pei (CursorColumn)
    ldx Panel::Screen
    lda l:FIRMWARE_BANK + ScreenFlags,x
    asl a
    asl a
    bpl RestoreCursor
    stz EightyColumns::LastCursorColumn
    lda InverseMask
    pha
    jsr SetNormalText
    jsr PrintTimeAndFrame
    pla
    bmi RestoreCursor
    jsr SetInverse

    ;; Puts the cursor and the screen holes back.
    RestoreCursor:
    rep #%00110000
    .a16
    .i16
    pla
    sta CursorColumn
    pla
    sta TextBase
    sep #%00110000
    .a8
    .i8
    jsr RestoreScreenHoles
    stz VgcInterruptsOff
    clc
    rtl
.endproc

;; Saves sixteen of text page one's screen holes in page zero, slot 0's and slot 3's: $0478, $04F8 and the same in the
;; pages up to $07F8, and the four pairs that start at $047B.
;;
;; The branch before <RestoreScreenHoles> is never taken, and takes its clv as an operand.
.proc SaveScreenHoles
    sep #%01000000
    .byte BVC_OPCODE
    ; Falls into RestoreScreenHoles.
.endproc

;; Puts back the screen holes that <SaveScreenHoles> saved.
;; Entry:
;;   Copy = saves them with the overflow flag set, and puts them back with it clear
.proc RestoreScreenHoles
    clv

    ;; Saves them with the overflow flag set, and puts them back with it clear.
    Copy:
    ldx #0
    ldy #<HOLES_SLOT_0

    ;; Copies the holes of a slot.
    NextSlot:
    lda #>HOLES_SLOT_0
    sty Panel::HolePointer

    ;; Copies the two of a page.
    NextPage:
    sta Panel::HolePointer + 1
    ldy #0
    bvc PutBackFirst
    lda (Panel::HolePointer),y
    sta Panel::SavedHoles,x
    bra Second

    ;; Puts the first one back.
    PutBackFirst:
    lda Panel::SavedHoles,x
    sta (Panel::HolePointer),y

    ;; Goes on to the second.
    Second:
    inx
    ldy #$80
    bvc PutBackSecond
    lda (Panel::HolePointer),y
    sta Panel::SavedHoles,x
    bra Next

    ;; Puts the second one back.
    PutBackSecond:
    lda Panel::SavedHoles,x
    sta (Panel::HolePointer),y

    ;; Goes on to the next page.
    Next:
    inx
    lda Panel::HolePointer + 1
    inc a
    cmp #$08
    bcc NextPage
    ldy #<EightyColumns::LastCursorColumn
    cpy Panel::HolePointer
    bne NextSlot
    rts
.endproc

;; The first screen hole, slot 0's in page four.
HOLES_SLOT_0 = $0478
