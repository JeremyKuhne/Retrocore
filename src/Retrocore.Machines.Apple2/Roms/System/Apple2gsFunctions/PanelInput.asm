; retrocore: style=strict
;; The tables of the Control Panel's screen, and what the time and the text need.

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
.if ROM_VERSION = 3
    ; A port with AppleTalk has the first five rows alone. The mouse has all its rows with the microcontroller of a
    ; machine with 1 MB alone, and the first two with another.
    jsr IsPrinterNetwork
    beq NetworkRows
    jsr IsModemNetwork
    bne CheckMouse

    ;; Leaves out the others.
    NetworkRows:
    sec
    lda Panel::RowCount
    sbc #PORT_ROWS - NETWORK_PORT_ROWS
    sta Panel::RowCount
    sec
    php
    bra GetRows

    ;; Looks at the microcontroller. The carry on the stack is set for the one of a machine with 1 MB.
    CheckMouse:
    lda MicroVersion
    cmp #MICRO_VERSION_1_MB
    php
    bcs GetRows
    cpx #Screens::Mouse
    bne GetRows
    sec
    lda Panel::RowCount
    sbc #KEYBOARD_MOUSE_ROWS
    sta Panel::RowCount

    ;; Gets the rows without a setting.
    GetRows:
.endif
    txa
    asl a
    tax
    lda l:FIRMWARE_BANK + RowsWithoutSettings + 1,x
    xba
    lda l:FIRMWARE_BANK + RowsWithoutSettings,x
.if ROM_VERSION = 3
    plp
    bcs CheckNetwork

    ; This was to leave out the keyboard's two fast settings with an older microcontroller. Their rows are 9 and 10,
    ; and it takes 11 and 12, which the screen does not have.
    cpx #Screens::Options * 2
    bne CheckMouseRows
    xba
    ora #%00011000
    xba

    ;; The keyboard mouse's rows have no setting with an older microcontroller.
    CheckMouseRows:
    cpx #Screens::Mouse * 2
    bne CheckNetwork
    ora #%01110000

    ;; A port with AppleTalk has settings in its first rows alone.
    CheckNetwork:
    cpx #Screens::Printer * 2
    bne CheckModem
    pha
    lda SettingPrinterDevice
    bra CheckDevice

    ;; Does the same for the modem port.
    CheckModem:
    cpx #Screens::Modem * 2
    bne SetRows
    pha
    lda SettingModemDevice

    ;; Looks whether the port has AppleTalk.
    CheckDevice:
    cmp #DEVICE_APPLETALK
    beq NetworkSettings
    pla
    bra SetRows

    ;; Leaves out the settings from the sixth row on.
    NetworkSettings:
    pla
    ora #%11100000
    xba
    ora #%11111111
    xba

    ;; Sets the rows.
    SetRows:
.endif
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
.if ROM_VERSION != 0
    ldy #$FF
.endif
    rep #%00100000
    .a16
    pea 0
    pea RAM_DISK_UNIT
    lda Panel::ExpansionRam
    sta Panel::Bytes
    lda Panel::ExpansionRam + 2
    sta Panel::Bytes + 2
.if ROM_VERSION = 0
    ldy #0
.else
    cmp #RAM_DISK_LIMIT_BANKS
    bcs StoreCount
    iny
.endif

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

    ;; Stores the count, or after ROM 00 255 for 8 MB and more.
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
    lda #INVERSE_MASK
    sta InverseMask
    lda #MOUSETEXT_OFF
    bra SetNormalText::Print
.endproc
.if ROM_VERSION = 3

;; Finds whether the screen is the printer port's and it has AppleTalk.
;; Out: zero = set when it does
.proc IsPrinterNetwork
    lda Panel::Screen
    cmp #Screens::Printer
    bne IsModemNetwork::Done
    lda SettingPrinterDevice
    bra IsModemNetwork::Compare
.endproc

;; Finds whether the screen is the modem port's and it has AppleTalk.
;; Out: zero = set when it does
.proc IsModemNetwork
    lda Panel::Screen
    cmp #Screens::Modem
    bne Done
    lda SettingModemDevice

    ;; Compares the device in A.
    Compare:
    cmp #DEVICE_APPLETALK

    ;; Returns.
    Done:
    rts
.endproc

;; Finds whether the row is the first of a port's screen, which shows the port's device.
;; Out: zero = set when it is
.proc IsDeviceRow
    lda Panel::Row
    bne Done
    lda Panel::Screen
    cmp #Screens::Printer
    beq Done
    cmp #Screens::Modem

    ;; Returns.
    Done:
    rts
.endproc
.endif

;; What <SetInverse> puts in <InverseMask>: with bit 7 clear, the 80-column firmware prints inverse.
INVERSE_MASK = %01111111
