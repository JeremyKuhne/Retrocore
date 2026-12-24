; retrocore: style=strict
;; The Control Panel: the menu, a screen for each group of settings, and the keys that change them, $9283-$9611.

;; The logic board's memory, 256 KB, in banks. ROM 03 has the same number, though its own machine has 1 MB on the board.
BOARD_BANKS = 4

;; The words of the time that <TOOL_READ_TIME> leaves.
TIME_WORDS = 4

;; The first year that <Panel::Year> has for the 1900s; the ones below it are in the 2000s.
FIRST_1900_YEAR = 40

;; February in <Panel::Month>.
FEBRUARY = 1

;; How many settings of the display are colors.
COLOR_SETTINGS = 3

; The display's rows.

;; The row with the heading "Screen Colors", before the colors'.
ROW_SCREEN_COLORS = 2

;; The first of the three rows with colors.
ROW_FIRST_COLOR = 3

;; The row that says whether the three colors are the standard ones.
ROW_STANDARDS = 6

;; The row that shows the frequency.
ROW_HERTZ = 8

;; The Control Panel, a classic desk accessory: the vector at $E10090 comes here. The Desk Manager keeps page zero and
;; the screen for it.
;;
;; Its menu has the name of each of <Screens>. Return in a screen writes the settings to the battery-powered memory, and
;; Escape reads them back from there. Both apply the settings but the slots'.
;; Also: TOCTRLPANEL (IIGSFR87)
.proc ControlPanel
    lda InternalCxRomState
    pha
    php
    sei
    lda KeyboardMouseStatus
    sta Panel::SavedKeyboardStatus
    lda VgcInterrupts
    sta Panel::SavedInterrupts

    ; Keys do not interrupt, and the clock's second does.
    lda #KEYBOARD_INTERRUPT
    .assert KEYBOARD_INTERRUPT = VGC_SECOND_ENABLE, "The two registers' bits are the same."
    trb KeyboardMouseStatus
    tsb VgcInterrupts
    stz VgcInterruptsOff
    rep #%00100000
    .a16
    lda SecondVector
    sta Panel::SavedVector
    lda SecondVector + 2
    sta Panel::SavedVector + 2

    ; The bank and the high byte of <ShowTimeEachSecond>.
    phk
    ldx #>ShowTimeEachSecond
    phx
    pla
    sta SecondVector + 2
    lda #<ShowTimeEachSecond << 8 | JML_OPCODE
    sta SecondVector
    sep #%00110000
    .a8
    plp
    jsl FIRMWARE_BANK + ReadSettings
    sec
    jsl ApplySettingsVector

    ; The sizes of the memory. Each function leaves a long.
    ldx #2
    jsr PushZeros::Words
    .a16
    .i16
    ldx #TOOL_RAM_DISK_SIZE
    jsl ToolDispatcher
    lda 1,s
    sta Panel::RamDiskSize
    lda 3,s
    sta Panel::RamDiskSize + 2
    ldx #TOOL_TOTAL_MEMORY
    jsl ToolDispatcher
    lda 1,s
    sta Panel::TotalRam
    sta Panel::ExpansionRam
    lda 3,s
    sta Panel::TotalRam + 2
    sec
    sbc #BOARD_BANKS
    sta Panel::ExpansionRam + 2
    bne GetFreeRam

    ; Without expansion memory, both sizes of the RAM disk become 0.
    sta SettingRamDiskMinimum
    sep #%00110000
    jsl WriteSettingsVector
    rep #%00110000

    ;; Gets the free memory, and works out the memory in use.
    GetFreeRam:
    ldx #TOOL_FREE_MEMORY
    jsl ToolDispatcher
    lda 1,s
    sta Panel::FreeRam
    lda 3,s
    sta Panel::FreeRam + 2
    lda Panel::TotalRam
    sec
    sbc Panel::FreeRam
    sta Panel::UsedRam
    lda Panel::TotalRam + 2
    sbc Panel::FreeRam + 2
    sta Panel::UsedRam + 2
    pla
    pla
    sep #%00110000
    .a8
    .i8
    jsr SetNormalText
    ldy #0
    jsr ClearFromLine
    ldx #1
    ldy #0
    jsr MoveToLine::Column
    lda #'_'
    jsr FillLine::First
    lda #Screens::Menu
    sta Panel::Screen
    ; Falls into ShowMenu.
.endproc

;; Shows the menu, with the last screen's name inverse, and takes its keys.
.proc ShowMenu
    sei
    lda Panel::Screen
    sta Panel::Row
    lda #Screens::Menu
    sta Panel::Screen
    ldy #1
    jsr ClearFromLine
    jsr PrintTitle
    jsr PrintTitleLine
    jsr SetScreenRows
    jsr PrintScreenFrame

    ;; Prints the screens' names.
    PrintNames:
    lda #FIRST_ROW_LINE - 1
    sta CV
    lda #MESSAGE_SCREENS

    ;; Prints a name.
    NextName:
    pha
    inc CV
    sec
    sbc #MESSAGE_SCREENS
    cmp Panel::Row
    bne PrintName
    jsr SetInverse

    ;; Prints it on its line.
    PrintName:
    ldy CV
    ldx #ROW_COLUMN
    lda 1,s
    jsr PrintMessageAt
    jsr SetNormalText
    pla
    inc a
    cmp #MESSAGE_SCREENS + MENU_ROWS
    bcc NextName
    jsr GetPanelKey
    cmp #KEY_RETURN
    beq Open
    cmp #KEY_ESCAPE
    beq GoToQuit
    cmp #KEY_NONE
    beq PrintNames
    jsr RingBell
    bra PrintNames

    ;; Escape goes to the last row, "Quit".
    GoToQuit:
    lda #Screens::Menu
    sta Panel::Row
    bra PrintNames

    ;; Return opens the row's screen, or leaves.
    Open:
    ldx Panel::Row
    stx Panel::Screen
    cpx #Screens::Menu
    bne ShowScreen
    php
    sei
    lda Panel::SavedInterrupts
    sta VgcInterrupts
    lda Panel::SavedKeyboardStatus
    sta KeyboardMouseStatus
    rep #%00110000
    .a16
    .i16
    lda Panel::SavedVector
    sta SecondVector
    lda Panel::SavedVector + 2
    sta SecondVector + 2
    sep #%00110000
    .a8
    .i8
    plp
    sec
    jsl ApplySettingsVector
    ; Falls into RestoreSlotRomsAndReturn.
.endproc

;; Pulls what <InternalCxRomState> was, shows the slots' ROMs again when they showed, and returns far.
;; In: S = the stack, with <InternalCxRomState> as it was on top
.proc RestoreSlotRomsAndReturn
    pla
    bmi Done
    sta InternalCxRomOff
    Done:
    rtl
.endproc

;; Shows the screen in <Panel::Screen>, and changes its settings by the keys.
;; Entry:
;;   NextKey = prints the rows with <Panel::Row> inverse, and takes a key
.proc ShowScreen
    sei
.if ROM_VERSION = 3
    ; The RAM disk's second setting and slot 1's work on copies: the settings that they are kept in are elsewhere.
    lda SettingResizeRamDisk
    sta SettingRamDiskMinimum + 1
    lda SettingSlot1
    sta SettingSlots + 1
.endif
    jsr PrintTitle
    jsr FillLine::Blanks
    ldx #0
    ldy #2
    jsr MoveToLine::Column
    jsr FillLine::BarAndDoubleLine

    ; This fills nothing: the cursor is already at the line's end, and the line it was to go to is not used.
    ldx #1
    ldy #4
    jsr FillLine::Overline
    ldx #1
    ldy #3
    jsr MoveToLine::Column
    jsr PrintBlank
    clc
    lda Panel::Screen
    adc #MESSAGE_SCREENS
    jsr PrintMessage
    jsr FillLine::BarAndBlanks
    stz Panel::Row
    ldy #4
    jsr ClearFromLine
    ldy #4
    jsr PrintOverlines
    jsr SetScreenRows
    jsr PrintScreenFrame

    ; The time: eight bytes, with the second first and the day of the week last.
    ldx #TIME_WORDS
    jsr PushZeros::Words
    .a16
    .i16
    ldx #TOOL_READ_TIME
    jsl ToolDispatcher
    sep #%00110000
    .a8
    .i8
    pla
    sta Panel::Second
    pla
    sta Panel::Minute
    pla
    sta Panel::Hour
    pla
    cmp #100
    bcc StoreYear
    sbc #100

    ;; Stores the year in its century.
    StoreYear:
    sta Panel::Year
    pla
    sta Panel::Day
    pla
    sta Panel::Month
    pla
    pla
    lda SettingDateFormat
    sta Panel::DateFormat
    lda SettingTimeFormat
    sta Panel::TimeFormat
.if ROM_VERSION = 3
    jsr IsDeviceRow
    bne PrintAllRows
    jsr GetPanelKey
    bra NextKey

    ;; Prints all the rows.
    PrintAllRows:
.endif
    stz Panel::InverseRow
    jsr PrintRows
    stz Panel::Row

    ;; Prints the rows with <Panel::Row> inverse, and takes a key.
    NextKey:
    lda Panel::Row
    sta Panel::InverseRow
    pha
    jsr PrintRows
    pla
    sta Panel::Row
    jsr GetPanelKey
    cmp #KEY_NONE
    beq NextKey
    cmp #KEY_ESCAPE
    bne CheckReturn

    ;; Leaves the screen: the settings are what the battery-powered memory has.
    Leave:
    sec
    jsl ApplySettingsVector
    jmp ShowMenu

    ;; Return keeps the settings.
    CheckReturn:
    cmp #KEY_RETURN
.if ROM_VERSION = 3
    beq Keep
    jmp ChangeSetting

    ;; Keeps the settings.
    Keep:
    lda Panel::Screen
.else
    bne ChangeSetting
    lda Panel::Screen
    cmp #Screens::Printer
    bne CheckModem
    lda #0
    sta PrinterPortFlag

    ;; A port's screen also clears the byte for its port.
    CheckModem:
    cmp #Screens::Modem
    bne CheckClock
    lda #0
    sta ModemPortFlag
.endif

    ;; The clock's screen sets the clock. The Toolbox takes the bytes in the order in which it gave them, but for the
    ;; last two. The years up to 39 are 2000's.
    CheckClock:
    cmp #Screens::Clock
    bne CheckRamDisk
    lda Panel::Month
    pha
    lda Panel::Day
    pha
    lda Panel::Year
    cmp #FIRST_1900_YEAR
    bcs PushYear
    clc
    adc #100

    ;; Pushes the year from 1900, and the time.
    PushYear:
    pha
    lda Panel::Hour
    pha
    lda Panel::Minute
    pha
    lda Panel::Second
    pha
    rep #%00110000
    .a16
    .i16
    ldx #TOOL_WRITE_TIME
    jsl ToolDispatcher
    sep #%00110000
    .a8
    .i8
    bra Save

    ;; The RAM disk's screen calls a function of the RAM disk's tools, which does nothing in this ROM.
    CheckRamDisk:
    cmp #Screens::RamDisk
    bne Save
    rep #%00110000
    .a16
    .i16
    ldx #TOOL_RAM_DISK_CHANGED
    jsl ToolDispatcher
    sep #%00110000
    .a8
    .i8

    ;; Writes the settings, unless the slots' screen cannot be left yet.
    Save:
    jsr CheckPorts
    bcs NextKey
.if ROM_VERSION = 3
    ; The next reset starts the tools again, and so makes the RAM disk again, when the RAM disk's row says so.
    lda SettingRamDiskMinimum + 1
    sta SettingResizeRamDisk
    beq KeepSize
    lda #0
    sta ToolsLoadedFlag

    ;; The largest size is the smallest one.
    KeepSize:
    lda SettingRamDiskMinimum
    sta SettingRamDiskMinimum + 1

    ; Each port's device follows from what its slot has. For slot 1: 0 is the printer, 1 a card, 2 AppleTalk and 3 the
    ; modem, and the devices are 0 for a printer, 1 for a modem, 2 for AppleTalk and 3 for a card.
    lda SettingSlots + 1
    sta SettingSlot1
    tax
    beq StorePrinter
    dec a
    beq PrinterCard
    dec a
    beq PrinterNetwork
    dec a
    beq PrinterModem
    dec a

    ;; Slot 1 has a card.
    PrinterCard:
    inc a

    ;; Slot 1 has AppleTalk.
    PrinterNetwork:
    inc a

    ;; Slot 1 has a modem.
    PrinterModem:
    inc a

    ;; Stores the printer port's device.
    StorePrinter:
    sta SettingPrinterDevice

    ; For slot 2, 0 is the modem and 3 the printer.
    lda SettingSlots + 2
    beq ModemModem
    dec a
    beq ModemCard
    dec a
    beq ModemNetwork
    dec a
    beq StoreModem
    dec a

    ;; Slot 2 has a card.
    ModemCard:
    inc a

    ;; Slot 2 has AppleTalk.
    ModemNetwork:
    inc a

    ;; Slot 2 has a modem.
    ModemModem:
    inc a

    ;; Stores the modem port's device.
    StoreModem:
    sta SettingModemDevice

    ; With AppleTalk in slot 7, slot 1's setting says where the network is, as ROM 00 and ROM 01 have it: 1, for a card,
    ; when it is there, and 0 when it is on slot 2.
    lda SettingSlots + 7
    bne Write
    txa
    cmp #SLOT_APPLETALK
    beq StoreSlot1
    lda #1

    ;; Stores slot 1's setting.
    StoreSlot1:
    dec a
    sta SettingSlots + 1

    ;; Writes the settings.
    Write:
    jsl WriteSettingsVector
    jmp Leave
.else
    jsl WriteSettingsVector
    bra Leave
.endif

    ;; An arrow key to the left or right changes the row's value.
    ;; In: A = the key
    ChangeSetting:
    pha
    bit Panel::Flags
    bvs ChangeOwnSetting
    ; Falls into ChangePlainSetting.
.endproc

;; Changes the value of a row, and prints the row and the slots' warning.
;; In: S = the stack, with the key on top
.proc ChangePlainSetting
    jsr GetRowValue
    plx
    jsr StepValue
    jsr CheckPorts
    jmp ShowScreen::NextKey
.endproc

;; Stores a row's next value or the one before, around the ends, and prints the row.
;; In: X = the key, A = the value, Y = the setting's number in <Panel::RowSettings>, Panel::ValueLimit = its limit
.proc StepValue
    cpx #KEY_LEFT_ARROW
    beq Previous
.if ROM_VERSION = 3
    ; On a machine with fixed slots, slots 1 and 2 pass "Your Card".
    tax
    jsr CheckFixedSlots
    bcs NextPlain
    lda Panel::Row
    beq PassCard
    cmp #1
    bne NextPlain

    ;; Goes from 0 to 2.
    PassCard:
    txa
    bne Next
    inc a
    bra Next

    ;; Goes to the next value.
    NextPlain:
    txa

    ;; Adds 1.
    Next:
.endif
    inc a
    cmp Panel::ValueLimit
    bcc Store
    lda #0

    ;; Stores the value, and prints the row.
    Store:
    sta [Panel::Settings],y
    clc
    lda Panel::Row
    tax
    adc Panel::FirstRowMessage
    jsr PrintRow
    jmp PrintValue

    ;; Goes back.
    Previous:
    tax
.if ROM_VERSION = 3
    bne PreviousValue
    lda Panel::ValueLimit
    bra Decrement

    ;; On a machine with fixed slots, slots 1 and 2 pass "Your Card".
    PreviousValue:
    jsr CheckFixedSlots
    bcs PreviousPlain
    lda Panel::Row
    beq PassCardBack
    cmp #1
    bne PreviousPlain

    ;; Goes from 2 to 0.
    PassCardBack:
    txa
    cmp #2
    bne Decrement
    dec a
    bra Decrement

    ;; Goes to the value before.
    PreviousPlain:
    txa
.else
    bne Decrement
    lda Panel::ValueLimit
.endif

    ;; Goes to the value before.
    Decrement:
    dec a
    bra Store
.endproc

;; Changes a value on the screens that have <SCREEN_OWN_KEYS>: the display's, the sound's, the clock's and the RAM
;; disk's.
;; In: S = the stack, with the key on top
.proc ChangeOwnSetting
    jsr GetRowValue
    ldx Panel::Screen
    .assert Screens::Display = 0, "The display's screen is number 0."
    beq ChangeDisplay
    cpx #Screens::Sound
    beq ChangeSound
    cpx #Screens::Clock
    beq GoToClock
    cpx #Screens::RamDisk
    beq GoToRamDisk
    ; No other screen has the flag.
    pla
    jmp ShowMenu

    ;; Goes to the clock's.
    GoToClock:
    jmp ChangeTime

    ;; Goes to the RAM disk's.
    GoToRamDisk:
    jmp ChangeRamDisk
.endproc

;; Changes a value of the display's screen: <ROW_STANDARDS> gives the three colors their standard values, and the text
;; and the background never have the same color.
;; In: S = the stack, with the key on top
.proc ChangeDisplay
    lda Panel::Row
    cmp #ROW_STANDARDS
    bne ChangeColor
    pla
    ldx #COLOR_SETTINGS - 1

    ;; Copies a standard color.
    CopyColor:
    lda l:FIRMWARE_BANK + SettingDefaults + SETTING_TEXT_COLOR,x
    sta SettingTextColor,x
    dex
    bpl CopyColor
    bra PrintAgain

    ;; The rows before the colors' are plain.
    ChangeColor:
    cmp #ROW_SCREEN_COLORS
    bcs GetColor
    jmp ChangePlainSetting

    ;; Goes to a color by the key.
    GetColor:
    jsr GetRowValue
    plx
    cpx #KEY_LEFT_ARROW
    beq PreviousColor

    ;; Goes to the next color, past one that both would have.
    NextColor:
    inc a
    cmp Panel::ValueLimit
    bcc StoreNext
    lda #0

    ;; Stores it.
    StoreNext:
    jsr StoreColor
    bcs NextColor

    ;; Prints the screen's rows again, for the standards'.
    PrintAgain:
    lda Panel::Row
    pha
    ldy #FIRST_ROW_LINE
    sty CV
    stz Panel::Row
    jsr PrintDisplayRows
    bra ChangeRamDisk::RestoreRow

    ;; Goes to the color before, past one that both would have.
    PreviousColor:
    tax
    bne StorePrevious
    lda Panel::ValueLimit

    ;; Stores it.
    StorePrevious:
    dec a
    jsr StoreColor
    bcs PreviousColor
    bra PrintAgain
.endproc

;; Changes the volume or the pitch, and rings the bell.
;; In: S = the stack, with the key on top, A = the value, Y = the setting, Panel::ValueLimit = its limit
.proc ChangeSound
    plx
    jsr StepValue
    lda SoundControl
    and #%11110000
    ora SettingVolume
    sta SoundControl
    and #%00001111
    sta SoundVolume
    asl a
    asl a
    asl a
    asl a
    sta ToolVolume
    jsr RingBell
    bra ChangeRamDisk::NextKey
.endproc

;; Changes one of the RAM disk's two settings. In ROM 00 and ROM 01 they are its smallest and its largest size, and the
;; other one changes too when the smallest would be above the largest. In ROM 03 they are its size and whether the next
;; reset makes it again.
;; In: S = the stack, with the key on top, A = the value, Y = the setting, 0 or 1, Panel::ValueLimit = its limit, or 0
;;     for 256
.proc ChangeRamDisk
    plx
    cpx #KEY_LEFT_ARROW
    beq Previous
    inc a
    ldx Panel::ValueLimit
    beq Store
    cmp Panel::ValueLimit
    bcc Store
    lda #0

    ;; Stores the size.
    Store:
    sta [Panel::Settings],y
.if ROM_VERSION != 3
    cpy #1
    beq CheckMinimum
    iny
    cmp [Panel::Settings],y
    bcc PrintSizes
    beq PrintSizes

    ;; Gives the other setting the same size.
    StoreOther:
    sta [Panel::Settings],y
    bra PrintSizes

    ;; The largest size changed.
    CheckMinimum:
    dey
    cmp [Panel::Settings],y
    bcc StoreOther
.endif

    ;; Prints the screen's rows again.
    PrintSizes:
    lda Panel::Row
    pha
    stz Panel::Row
    jsr PrintRamDiskRows

    ;; Goes back to the row that was inverse.
    ;; In: S = the stack, with the row on top
    RestoreRow:
    pla
    sta Panel::Row

    ;; Takes the next key.
    NextKey:
    jmp ShowScreen::NextKey

    ;; Goes back a size. Below 0 comes the limit less 1, or 255 for a limit of 256.
    Previous:
    tax
    bne Decrement
    ldx Panel::ValueLimit
    beq Decrement
    lda Panel::ValueLimit

    ;; Goes to the size before.
    Decrement:
    dec a
    bra Store
.endproc

;; Changes a part of the date or the time, or one of their formats. The rows' time stands still, while the framed one
;; goes on.
;; In: S = the stack, with the key on top, Y = the part, of <Panel::Time>, Panel::ValueLimit = its limit
.proc ChangeTime
    jsr LimitDay
    lda a:Panel::Time,y
    plx
    cpx #KEY_LEFT_ARROW
    beq Previous
    inc a
    cmp Panel::ValueLimit
    bcc Store
    lda #0

    ;; Stores the part, copies the formats to the settings, and prints the rows again.
    Store:
    sta a:Panel::Time,y
    lda Panel::DateFormat
    sta SettingDateFormat
    lda Panel::TimeFormat
    sta SettingTimeFormat
    lda Panel::Row
    pha
    stz Panel::Row
    jsr LimitDay
    jsr PrintClockRows
    bra ChangeRamDisk::RestoreRow

    ;; Goes back.
    Previous:
    tax
    bne Decrement
    lda Panel::ValueLimit

    ;; Goes to the value before.
    Decrement:
    dec a
    bra Store
.endproc

;; Keeps the day within the month, for a change of the month, the day or the year. For the day, the month's days are the
;; limit too.
;; In: Y = the part of <Panel::Time> that changes
;; Out: Panel::ValueLimit = the month's days, when Y is the day
;; Keeps: Y
.proc LimitDay
    cpy #Panel::DateFormat - Panel::Time
    bcs Done
    ldx Panel::Month
    lda Panel::Year
    and #%00000011
    bne GetLength
    cpx #FEBRUARY
    bne GetLength
    ldx #LeapFebruary - MonthLengths

    ;; Compares the day, which counts from 0, with the month's last one.
    GetLength:
    lda l:FIRMWARE_BANK + MonthLengths,x
    cpy #Panel::Day - Panel::Time
    bne GetLastDay
    sta Panel::ValueLimit

    ;; Gets the last day.
    GetLastDay:
    dec a
    cmp Panel::Day
    bcs Done
    sta Panel::Day
    Done:
    rts
.endproc
