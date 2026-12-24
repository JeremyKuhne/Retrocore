; retrocore: style=strict
;; How the Control Panel prints its screens, $9612-$9A4E: the frame, the time, and each screen's rows and values.

; Where the parts of the screen are. The columns are of a screen of 40, or of the 40 in the middle of 80.

;; The columns of a screen of 40.
SCREEN_COLUMNS = 40

;; The first column of the 40 in the middle of 80.
MIDDLE_COLUMN = 20

;; The column of the frame's right side, the last.
LAST_PANEL_COLUMN = SCREEN_COLUMNS - 1

;; The line above the one that names the keys. The frame's sides reach the keys' line.
LAST_FRAME_LINE = 21

;; The line of the first row.
FIRST_ROW_LINE = 5

;; The column of each row's text.
ROW_COLUMN = 4

;; The column of the check mark before a standard value.
CHECK_COLUMN = 2

;; The column of the frame around the time.
TIME_COLUMN = 23

;; The line of the top of the frame around the time.
TIME_LINE = 5

.if ROM_VERSION = 3
;; The line of the first half of the slots' warning.
WARNING_LINE = 16
.else
;; The line of the first half of the slots' warning.
WARNING_LINE = 15
.endif

;; Moves the cursor to the start of a line of a screen of 40 columns, or of 40 in the middle of 80. In ROM 00 it goes to
;; column X, as from `Column`.
;; In: Y = the line
;; Keeps: A
;; Entry:
;;   Column = moves it to column X of the 40
.proc MoveToLine
.if ROM_VERSION != 0
    ldx #0
.endif

    ;; Moves it to column X of the 40.
    Column:
    pha
    txa
    clc
    bit Columns80State
    bpl Move
    adc #MIDDLE_COLUMN

    ;; Moves it to column A.
    Move:
    tax
    jsr MoveCursor
    pla
    rts
.endproc

;; Prints the top of the frame around the time.
;; In: Y = the line
.proc PrintTimeTop
    lda #MESSAGE_TIME_TOP
    ; Falls into PrintInTimeFrame.
.endproc

;; Prints a message at <TIME_COLUMN>.
;; In: A = the message, Y = the line
.proc PrintInTimeFrame
    ldx #TIME_COLUMN
    ; Falls into PrintMessageAt.
.endproc

;; Prints a message at a column and a line.
;; In: A = the message, X = the column, Y = the line
;; Entry:
;;   AtCursor = prints it at the cursor
.proc PrintMessageAt
    jsr MoveToLine::Column

    ;; Prints it at the cursor.
    AtCursor:
    jmp PrintMessage
.endproc

;; Prints "Control Panel" on line 1.
.proc PrintTitle
    ldx #1
    ldy #1
    lda #MESSAGE_PANEL_TITLE
    bra PrintMessageAt
.endproc

;; Prints the name of a setting's value.
;; In: Y = the setting, of <Panel::RowSettings>
.proc PrintValueName
    clc
    lda [Panel::ValueMessages],y
    adc [Panel::Settings],y
    bra PrintMessageAt::AtCursor
.endproc

;; Prints the frame's sides, from line 1 to the one after <LAST_FRAME_LINE>, which names the keys.
.proc PrintSides
    ldy #1

    ;; Prints a line's two sides.
    NextLine:
    phy
.if ROM_VERSION = 0
    ldx #0
.endif
    jsr MoveToLine
    lda #MOUSETEXT_RIGHT_BAR
    jsr CallCharacterOut
    ply
    phy
    ldx #LAST_PANEL_COLUMN
    jsr MoveToLine::Column
    lda #MOUSETEXT_LEFT_BAR
    jsr CallCharacterOut
    ply
    iny
    cpy #LAST_FRAME_LINE + 1
    bcc NextLine
    beq NextLine
    rts
.endproc

;; Prints the frame's sides, the keys that the screen takes and the bottom line, and the time where the screen shows it.
.proc PrintScreenFrame
    jsr PrintSides
    ldx #2
    ldy #LAST_FRAME_LINE + 1
    lda #MESSAGE_SELECT
    jsr PrintMessageAt

    ; The left and right arrows change a value, and the up and down arrows need another row.
    lda Panel::Screen
    cmp #Screens::Menu
    beq PrintUpDown
    lda #MESSAGE_LEFT_RIGHT
    jsr PrintMessage
    lda Panel::RowCount
    cmp #1
    beq CheckKeys

    ;; Prints the arrows up and down.
    PrintUpDown:
    lda #MESSAGE_UP_DOWN
    jsr PrintMessage

    ;; Prints what Return and Escape do. The bit for the time goes to the carry flag, and <SCREEN_SAVES> to the negative
    ;; flag.
    CheckKeys:
    lda Panel::Flags
    and #SCREEN_SHOWS_TIME | SCREEN_SAVES
    asl a
    asl a
    asl a
    php
    bmi PrintSave
    lda #MESSAGE_OPEN
    bra PrintReturn

    ;; Escape cancels, and Return saves.
    PrintSave:
    lda #MESSAGE_CANCEL
    jsr PrintMessage
    lda #MESSAGE_SAVE

    ;; Prints what Return does.
    PrintReturn:
    jsr PrintMessage
    plp
    bcc PrintBottomLine
    jsr PrintTimeFrame
    ; Falls into PrintBottomLine.
.endproc

;; Prints the frame's bottom, a line along the top of the screen's last line.
.proc PrintBottomLine
    ldy #LAST_FRAME_LINE + 2
    ; Falls into PrintOverlines.
.endproc

;; Prints a line along the top of a line.
;; In: Y = the line
.proc PrintOverlines
    ldx #1
    jsr MoveToLine::Column
    lda #MOUSETEXT_OVERLINE
    jmp FillLine::First
.endproc

;; Prints the frame around the time, with the time in it.
.proc PrintTimeFrame
    ldy #TIME_LINE
    jsr PrintTimeTop
    ldy #TIME_LINE + 1
    lda #MESSAGE_TIME_SIDES
    jsr PrintInTimeFrame
    ldy #TIME_LINE + 2
    lda #MESSAGE_TIME_SIDES
    jsr PrintInTimeFrame
    ; Falls into PrintTimeAndFrame.
.endproc

;; Where the time is in <Panel::ClockText>, after the date and a blank.
CLOCK_TEXT_TIME = 9

;; The bytes of <Panel::ClockText>.
CLOCK_TEXT_SIZE = 20

;; The bytes of the date in <Panel::ClockText>.
CLOCK_TEXT_DATE_SIZE = 8

;; Prints the time and the date in their frame, by the settings' formats, and the frame's bottom.
.proc PrintTimeAndFrame
    php
    sei
    rep #%00110000
    .a16
    .i16
    pea 0
    pea Panel::ClockText
    ldx #TOOL_READ_ASCII_TIME
    jsl ToolDispatcher
    sep #%00110000
    .a8
    .i8
    ldx #TIME_COLUMN + 2
    ldy #TIME_LINE + 1
    jsr MoveToLine::Column

    ; Without AM or PM, the time starts a column further.
    lda SettingTimeFormat
    beq PrintTimeText
    jsr PrintBlank

    ;; Prints the time.
    PrintTimeText:
    ldx #CLOCK_TEXT_TIME

    ;; Prints a character of it.
    NextTimeCharacter:
    lda l:Panel::ClockText,x
    phx
    jsr CallCharacterOut
    plx
    inx
    cpx #CLOCK_TEXT_SIZE
    bcc NextTimeCharacter
    ldx #TIME_COLUMN + 3
    ldy #TIME_LINE + 2
    jsr MoveToLine::Column
    ldx #0

    ;; Prints a character of the date.
    NextDateCharacter:
    lda l:Panel::ClockText,x
    phx
    jsr CallCharacterOut
    plx
    inx
    cpx #CLOCK_TEXT_DATE_SIZE
    bcc NextDateCharacter
    plp
    ldy #TIME_LINE + 3
    lda #MESSAGE_TIME_BOTTOM
    jmp PrintInTimeFrame
.endproc

;; Fills the line from the cursor up to the column before the frame's right side.
;; Entry:
;;   BarAndDoubleLine = prints a line down the right side of a column, then fills with lines at the top and the bottom
;;   Overline = fills with lines along the top
;;   BarAndBlanks = prints a line down the right side of a column, then fills with inverse blanks
;;   Blanks = fills with blanks
;;   First = prints the character in A, then fills with it
.scope FillLine

;; Prints a line down the right side of a column, then fills with lines at the top and the bottom.
BarAndDoubleLine:
    lda #MOUSETEXT_TOP_AND_BOTTOM
    bra Bar

;; Fills with lines along the top.
Overline:
    lda #MOUSETEXT_OVERLINE
    bra Fill

;; Prints a line down the right side of a column, then fills with inverse blanks.
BarAndBlanks:
    lda #' ' & $7F
    bra Bar

;; Fills with blanks.
Blanks:
    lda #' '
    bra Fill

;; Prints the character in A, then fills with it.
First:
    pha
    bra Print

;; Prints the line down the right side, then fills with A.
Bar:
    pha
    lda #MOUSETEXT_RIGHT_BAR

;; Prints A, then fills with the character on the stack.
Print:
    jsr CallCharacterOut
    pla

;; Fills with A, from the cursor's column on: the 80-column firmware's, less the columns to the left of the 40.
Fill:
    pha
    lda CursorColumn
    bit Columns80State
    bpl SetColumn
    lda EightyColumns::CursorColumn
    sec
    sbc #MIDDLE_COLUMN

;; Counts in X.
SetColumn:
    tax
    pla

;; Prints a character.
NextColumn:
    cpx #LAST_PANEL_COLUMN
    bcs PrintRowKilobytes::Done
    phx
    pha
    jsr CallCharacterOut
    pla
    plx
    inx
    bra NextColumn
.endscope

;; The unit of the RAM disk's settings, 32 KB.
RAM_DISK_UNIT = $8000

.if ROM_VERSION = 3
;; The rows of the RAM disk's screen.
.enum RamDiskRows
    ;; The size to select.
    Minimum
    ;; The largest size that can be selected.
    Largest
    ;; An empty row.
    Blank
    ;; The heading "RAM Status".
    Status
    ;; The RAM disk's size.
    Size
    ;; The memory in use.
    Used
    ;; The free memory.
    Free
    ;; Another empty row.
    Blank2
    ;; Whether the next reset makes the RAM disk again.
    Resize
.endenum
.else
;; The rows of the RAM disk's screen.
.enum RamDiskRows
    ;; The smallest size.
    Minimum
    ;; The largest size.
    Maximum
    ;; The largest size that can be selected.
    Largest
    ;; An empty row.
    Blank
    ;; The heading "RAM Status".
    Status
    ;; The RAM disk's size.
    Size
    ;; The memory in use.
    Used
    ;; The free memory.
    Free
.endenum
.endif

;; Prints the kilobytes of a row of the RAM disk's screen, unless it has none.
;; In: X = the row
;; Uses: A, X, Y
.proc PrintRowKilobytes
    jsr GetRowValue::Row
    tay
.if ROM_VERSION = 3
    txa
    .assert RamDiskRows::Minimum = 0, "The size to select is row 0."
    beq Multiply
    rep #%00100000
    .a16
    cpx #RamDiskRows::Largest
    beq GetLargest
    cpx #RamDiskRows::Size
    beq GetSize
    cpx #RamDiskRows::Used
    beq GetUsed
    cpx #RamDiskRows::Free
.else
    rep #%00100000
    .a16
    cpx #RamDiskRows::Largest
    bcc Multiply
    beq GetLargest
    cpx #RamDiskRows::Size
    beq GetSize
    cpx #RamDiskRows::Used
    beq GetUsed
    cpx #RamDiskRows::Free
.endif
    beq GetFree
    sep #%00110000
    Done:
    rts

    ; Bits 8-23 of a size, which are the pages.

    ;; The memory that the RAM disk can have.
    GetLargest:
    lda Panel::ExpansionRam + 1
    bra PagesToKilobytes

    ;; The RAM disk's size.
    GetSize:
    lda Panel::RamDiskSize + 1
    bra PagesToKilobytes

    ;; The memory in use.
    GetUsed:
    lda Panel::UsedRam + 1
    bra PagesToKilobytes

    ;; The free memory.
    GetFree:
    lda Panel::FreeRam + 1

    ;; Four pages are a kilobyte.
    PagesToKilobytes:
    lsr a
    lsr a
    bra PrintNumber

    ;; Multiplies a setting, in Y, by <RAM_DISK_UNIT>, by adding.
    Multiply:
    rep #%00100000
    lda #RAM_DISK_UNIT
    sta Panel::Bytes
    stz Panel::Bytes + 2
    pea 0
    pea 0
    clc

    ;; Adds the unit once more.
    NextUnit:
    dey
.if ROM_VERSION = 0
    bmi PullPages
.else
    cpy #$FF
    beq PullPages
.endif
    lda 1,s
    adc Panel::Bytes
    sta 1,s
    lda 3,s
    adc Panel::Bytes + 2
    sta 3,s
    ; The sum isn't used, and leaves the carry clear.
    adc 1,s
    bra NextUnit

    ;; Pulls the pages, and the bytes around them.
    PullPages:
    plx
    pla
    lsr a
    lsr a
    plx

    ;; Prints A, with blanks for the zeros before it.
    PrintNumber:
    sep #%00110000
    .a8
    xba
    tax
    xba
    clc
    ; Falls into PrintDecimalWord.
.endproc

;; How many digits <PrintDecimalWord> has room for.
DECIMAL_DIGITS = 5

;; Prints a number in decimal.
;;
;; It divides the number by 10 for each of five digits, and pushes the digits.
;; In: X = the high byte, A = the low byte, carry = clear for blanks in place of the zeros before the number, set to
;;     leave them out
.proc PrintDecimalWord
    sta Panel::Number
    stx Panel::Number + 1
    ror Panel::KeepNoZeros
    ldy #DECIMAL_DIGITS

    ;; Divides the number by 10.
    NextDigit:
    ldx #17
    lda #0
    clc

    ;; Shifts the remainder left, with the number's next bit, and a bit of the quotient into the number.
    NextBit:
    rol a
    cmp #10
    bcc ShiftNumber
    sbc #10

    ;; Shifts the number.
    ShiftNumber:
    rol Panel::Number
    rol Panel::Number + 1
    dex
    bne NextBit
    ora #'0'
    pha
    dey
    bne NextDigit
    ldy #DECIMAL_DIGITS - 1

    ;; Pulls a digit, and passes a zero before the number.
    SkipZero:
    pla
    cmp #'0'
    bne PrintDigit
    bit Panel::KeepNoZeros
    bmi Next
    tyx
    beq PrintLast
    phy
    pha
    jsr PrintBlank
    pla
    ply

    ;; Goes on to the next digit.
    Next:
    dey
    bpl SkipZero

    ;; Prints the last digit, a 0.
    PrintLast:
    jmp CallCharacterOut

    ;; Pulls the next digit.
    PullDigit:
    pla

    ;; Prints the digit, and the rest.
    PrintDigit:
    phy
    jsr CallCharacterOut
    ply
    dey
    bpl PullDigit
    rts
.endproc

;; Finds whether the slots' screen may not be left, and prints a warning for that, or clears its lines. The AppleTalk
;; network, slot 7's, needs one of the ports: in ROM 00 and ROM 01 slots 1, 2 and 7 may not all have their built-in
;; firmware. In ROM 03 slot 7 or the startup slot may not have AppleTalk without slot 1 or 2, nor may both of those.
;; There this also clears the flag of a port on the port's own screen.
;; Out: carry = set when it may not be left
.proc CheckPorts
    lda Panel::Screen
.if ROM_VERSION = 3
    ; A port's screen clears the byte for its port, and shows fewer rows with AppleTalk.
    cmp #Screens::Printer
    bne CheckModem
    lda #0
    sta PrinterPortFlag
    jsr SetScreenRows
    lda SettingPrinterDevice
    cmp #DEVICE_APPLETALK
    bne Good
    jsr ClearRows

    ;; Does the same for the modem port.
    CheckModem:
    cmp #Screens::Modem
    bne CheckSlots
    lda #0
    sta ModemPortFlag
    jsr SetScreenRows
    lda SettingModemDevice
    cmp #DEVICE_APPLETALK
    bne Good
    jsr ClearRows

    ;; Looks at the slots.
    CheckSlots:
    lda Panel::Screen
.endif
    cmp #Screens::Slots
.if ROM_VERSION = 3
    bne ClearWarning

    ; Both ports cannot have AppleTalk.
    lda SettingSlots + 1
    cmp #SLOT_APPLETALK
    bne CheckNetworkPort
    eor SettingSlots + 2
    bne CheckNetworkPort
    lda #MESSAGE_NETWORK_WARNING
    ldy #WARNING_LINE
    bra PrintWarning

    ;; AppleTalk in slot 7, or as the startup slot, needs it in one of the ports.
    CheckNetworkPort:
    lda SettingSlots + 7
    beq NeedNetwork
    lda SettingStartup
    cmp #STARTUP_APPLETALK
    bne ClearWarning

    ;; Looks for it there.
    NeedNetwork:
    lda #SLOT_APPLETALK
    cmp SettingSlots + 1
    beq ClearWarning
    cmp SettingSlots + 2
    beq ClearWarning
.else
    bne Good
    lda SettingSlots + 1
    ora SettingSlots + 2
    ora SettingSlots + 7
    bne ClearWarning
.endif
    lda #MESSAGE_PORT_WARNING_1
    ldy #WARNING_LINE
    jsr PrintWarning
    lda #MESSAGE_PORT_WARNING_2
    ldy #WARNING_LINE + 1

    ;; Prints half of the warning.
    PrintWarning:
    ldx #1
    jsr PrintMessageAt
    sec
    rts

    ;; Clears the warning's lines.
    ClearWarning:
    ldy #WARNING_LINE
    jsr ClearLine
    ldy #WARNING_LINE + 1

    ;; Clears line Y.
    ClearLine:
    ldx #1
    jsr MoveToLine::Column
    lda #' '
    jsr FillLine::First

    ;; The slots are good.
    Good:
    clc
.if ROM_VERSION = 3
    rts
.endproc

;; Clears the rows below the ones that a port with AppleTalk has, and prints the frame again. It leaves a value in A
;; that is not one of <Screens>.
.proc ClearRows
    ldy #FIRST_ROW_LINE + NETWORK_PORT_ROWS
    jsr ClearFromLine
    jsr PrintScreenFrame
.endif
    rts
.endproc

;; Prints MouseText's line across the middle.
.proc PrintMidline
    lda #MOUSETEXT_MIDLINE
    jmp CallCharacterOut
.endproc

;; Prints the frame of a screen without the panel's keys: its top line, its sides and its bottom line.
.proc PrintFrame
    ldx #1
    ldy #0
    jsr MoveToLine::Column
    lda #'_'
    jsr FillLine::First
    jsr PrintSides
    jmp PrintBottomLine
.endproc

;; Finishes the title's line after the title, and prints a line under it.
.proc PrintTitleLine
    jsr FillLine::BarAndBlanks
    ldx #1
    ldy #2
    jsr MoveToLine::Column
    lda #MOUSETEXT_OVERLINE
    jmp FillLine::First
.endproc

;; Prints the rows of a screen that has its own way to print them.
;; Entry:
;;   Display = the display's rows
;;   Clock = the clock's rows
;;   RamDisk = the RAM disk's rows
.scope PrintOwnRows

;; The display's rows.
Display:
    jmp PrintDisplayRows

;; The clock's rows.
Clock:
    jmp PrintClockRows

;; The RAM disk's rows.
RamDisk:
    jmp PrintRamDiskRows
.endscope

;; Prints the screen's rows, and their values.
.proc PrintRows
    ldy #FIRST_ROW_LINE
    sty CV
    ldx Panel::Screen
    .assert Screens::Display = 0, "The display's screen is number 0."
    beq PrintOwnRows::Display
    cpx #Screens::Clock
    beq PrintOwnRows::Clock
    cpx #Screens::RamDisk
    beq PrintOwnRows::RamDisk
    jsr GetFirstRowMessage
    ldx #0

    ;; Prints a row.
    NextRow:
    jsr PrintRow
    bit Panel::RowNumbers,x
    bmi Next
    jsr PrintValue

    ;; Goes on to the next row.
    Next:
    inc CV
    inc a
    inx
    cpx Panel::RowCount
    bcc NextRow
    rts
.endproc

;; Prints a row's name, inverse for <Panel::InverseRow>, and a colon and a blank when it has a setting. For such a row
;; it also makes the row <Panel::Row> and sets the pointers by <SetRowPointers>.
;; In: X = the row, A = the message
;; Keeps: A, X
.proc PrintRow
    pha
    phx
    lda Panel::RowNumbers,x
    php
    lda 2,s
    cmp Panel::InverseRow
    bne PrintName
    jsr SetInverse

    ;; Prints the name on the row's line.
    PrintName:
    clc
    lda #FIRST_ROW_LINE
    adc 2,s
    tay
    ldx #ROW_COLUMN
    lda 3,s
    jsr PrintMessageAt
    plp
    php
    bmi Done
    lda #':'
    jsr CallCharacterOut
    jsr SetNormalText
    jsr PrintBlank
    lda 2,s
    sta Panel::Row
    jsr SetRowPointers

    ;; Returns the row and the message.
    Done:
    plp
    plx
    pla
    rts
.endproc

;; Prints the name of a row's value, clears the rest of the line, and marks a standard value.
;;
;; The settings for the display's language and the keyboard's layout count in the lists that the ADB microcontroller
;; gave, <SettingLanguages> and <SettingLayouts>, which have the values' numbers.
;; In: Panel::Row = the row
;; Keeps: A, X
;; Entry:
;;   PrintLowMessage = prints message A, which is the row's value. X and A are on the stack
;;   Finish = clears the rest of the line, and marks a standard value. X and A are on the stack
.proc PrintValue
    pha
    phx
    ldx Panel::Row
    ldy Panel::RowSettings,x
    lda [Panel::Settings],y
    ldx Panel::Screen
    cpx #Screens::Options
    bne PrintName
    tyx
    beq GetLanguage
    cpy #2
    bcs PrintName
    tax
    lda SettingLayouts,x
    bra PrintName

    ;; Gets the display language's number.
    GetLanguage:
    tax
    lda SettingLanguages,x

    ;; Prints the value's name.
    PrintName:
    clc
    adc [Panel::ValueMessages],y
.if ROM_VERSION = 3
    ; The slots' names are in messages $100 and up.
    ldx Panel::Screen
    cpx #Screens::Slots
    bne PrintLowMessage
    pha
    lda #1
    xba
    pla
    rep #%00110000
    jsr PrintMessage::Message16
    bra CheckStandard

.endif

    ;; Prints message A.
    PrintLowMessage:
    jsr PrintMessage

    ;; Gets the setting again.
    CheckStandard:
    ldx Panel::Row
    ldy Panel::RowSettings,x

    ;; Clears the rest of the line, and marks a standard value.
    ;; In: Y = the setting, of <Panel::RowSettings>, X and A on the stack
    Finish:
    jsr FillLine::Blanks
    jsr MarkStandard
    plx
    pla
    rts
.endproc

;; Prints a check mark on the cursor's line when a setting has its standard value, or a blank.
;; In: Y = the setting, of <Panel::RowSettings>, CV = the line
;; Entry:
;;   Print = prints the check mark for the zero flag
.proc MarkStandard
    lda [Panel::Settings],y
    cmp [Panel::Defaults],y

    ;; Prints the check mark for the zero flag.
    ;; In: zero = set for the check mark, clear for a blank
    Print:
    php
.if ROM_VERSION != 3
    lda #' '
.endif
    ldx #CHECK_COLUMN
    ldy CV
    jsr MoveToLine::Column
    plp
.if ROM_VERSION = 3
    bne PrintNoMark
    jsr IsDeviceRow
    beq PrintNoMark
    lda #MOUSETEXT_CHECK
    bra PrintMark

    ;; Prints a blank.
    PrintNoMark:
    lda #' '
.else
    bne PrintMark
    lda #MOUSETEXT_CHECK
.endif

    ;; Prints A.
    PrintMark:
    jmp CallCharacterOut
.endproc

;; Prints the display's rows, with "Yes" in the standards' when all three colors are the standard ones, and makes the
;; display as they say.
.proc PrintDisplayRows
    jsr GetFirstRowMessage
    ldx #0

    ;; Prints a row.
    NextRow:
    jsr PrintRow
    pha
    phx
    cpx #ROW_HERTZ
    bne CheckRow
    lda SettingFrequency
    bne Print50
    lda #MESSAGE_60
    bra PrintHertz

    ;; The frequency is 50 Hz.
    Print50:
    lda #MESSAGE_50

    ;; Prints the frequency.
    PrintHertz:
    jsr PrintMessage
    jsr PrintMidline
    bra Next

    ;; A row but the last one.
    CheckRow:
    plx
    pla
    bit Panel::RowNumbers,x
    bmi NextWithoutPull
    pha
    phx
    lda Panel::RowNumbers,x
    cmp #ROW_STANDARDS
    bne CheckValue

    ; The three colors.
    ldx #ROW_FIRST_COLOR
    jsr GetRowValue::Row
    cmp [Panel::Defaults],y
    bne PrintNo
    ldx #ROW_FIRST_COLOR + 1
    jsr GetRowValue::Row
    cmp [Panel::Defaults],y
    bne PrintNo
    ldx #ROW_FIRST_COLOR + 2
    jsr GetRowValue::Row
    cmp [Panel::Defaults],y
    bne PrintNo
    lda #MESSAGE_YES
    sep #%00000010
    bra PrintStandards

    ;; A color isn't the standard one. The zero flag is clear for <MarkStandard::Print>: a message's number isn't 0.
    PrintNo:
    lda #MESSAGE_NO

    ;; Prints "Yes" or "No", and marks the first.
    PrintStandards:
    php
    jsr PrintMessage
    jsr PrintBlank
    plp
    jsr MarkStandard::Print
    bra Next

    ;; A row with a value of its own, which the rows after the standards' are not.
    CheckValue:
    cmp #ROW_SCREEN_COLORS
    bcc PrintRowValue
    cmp #ROW_STANDARDS
    bcs Next

    ;; Prints the value.
    PrintRowValue:
    jsr PrintValue

    ;; Goes on to the next row.
    Next:
    plx
    pla

    ;; Goes on to the next row, with X and A off the stack.
    NextWithoutPull:
    inc CV
    inc a
    inx
    cpx Panel::RowCount
    bcc NextRow
    jmp ApplyDisplay
.endproc

.if ROM_VERSION = 3
;; Prints X + 1 of the character $41, MouseText's open apple, then goes on with <MarkStandard::Print>, or returns when
;; bit 7 of <Panel::Screen> is set, which no screen has. Nothing calls it.
.proc PrintApples
    phx
    lda #MOUSETEXT_OPEN_APPLE
    jsr CallCharacterOut
    plx
    dex
    bpl PrintApples
    lda Panel::Screen
    bmi Done
    plp
    jmp MarkStandard::Print

    ;; Returns.
    Done:
    rts
.endproc
.endif

;; Prints the RAM disk's rows.
.proc PrintRamDiskRows
    ldy #FIRST_ROW_LINE
    sty CV
    jsr GetFirstRowMessage
    ldx #0

    ;; Prints a row.
    NextRow:
    phx
    pha
    jsr PrintRow
    jsr PrintRowKilobytes
    lda 2,s
    cmp #RamDiskRows::Blank
    beq CheckSetting
    cmp #RamDiskRows::Status
    beq CheckSetting
.if ROM_VERSION = 3
    cmp #RamDiskRows::Blank2
    beq CheckSetting
    cmp #RamDiskRows::Resize
    beq PrintResize
.endif
    lda #'K'
    jsr CallCharacterOut
    lda 2,s
    cmp #RamDiskRows::Largest
    bne CheckSetting
    jsr PrintMidline

    ;; Marks a setting's standard value. The setting has the row's number.
    CheckSetting:
    lda 2,s
    tax
    lda 1,s
.if ROM_VERSION != 3
    cpx #RamDiskRows::Maximum
    beq Mark
.endif
    cpx #RamDiskRows::Minimum
    bne Next

    ;; Marks it.
    Mark:
    txy
    jsr MarkStandard

    ;; Goes on to the next row.
    Next:
    inc CV
    pla
    inc a
    plx
    inx
    cpx Panel::RowCount
    bcc NextRow
    rts
.if ROM_VERSION = 3

    ;; Prints "No" or "Yes" in the last row, which ends the screen: <PrintValue> pulls what this row pushed.
    PrintResize:
    lda SettingRamDiskMinimum + 1
    bne PrintYes
    lda #MESSAGE_NO
    bra PrintAnswer

    ;; Prints "Yes".
    PrintYes:
    lda #MESSAGE_YES

    ;; Prints A.
    PrintAnswer:
    jmp PrintValue::PrintLowMessage
.endif
.endproc

;; The rows of the clock's screen.
.enum ClockRows
    ;; The month.
    Month
    ;; The day.
    Day
    ;; The year.
    Year
    ;; The date's format.
    DateFormat
    ;; An empty row.
    Blank
    ;; The hour.
    Hour
    ;; The minute.
    Minute
    ;; The second.
    Second
    ;; The time's format.
    TimeFormat
.endenum

;; Prints the clock's rows, from <Panel::Time>.
.proc PrintClockRows
    lda SettingTimeFormat
    beq GetHalfDay

    ; 24 hours: blanks for AM and PM.
    ldy #' '
    tyx
    lda Panel::Hour
    bra StoreHour

    ;; AM or PM: 12 comes before 1.
    GetHalfDay:
    ldx #'P'
    lda Panel::Hour
    cmp #12
    bcc Morning
    beq StoreM
    sbc #12
    bra StoreM

    ;; The morning, with 12 for hour 0.
    Morning:
    tax
    bne StoreA
    lda #12

    ;; AM.
    StoreA:
    ldx #'A'

    ;; The M of both.
    StoreM:
    ldy #'M'

    ;; Stores the hour to show and the two characters after it.
    StoreHour:
    stx Panel::HalfDay
    sty Panel::HalfDay + 1
    sta Panel::ShownHour
    ldy #FIRST_ROW_LINE
    sty CV
    ldx Panel::Screen
    jsr GetFirstRowMessage
    ldx #0

    ;; Prints a row.
    NextRow:
    pha
    phx
    jsr PrintRow
    jsr GetRowValue::Row
    cpx #ClockRows::DateFormat
    beq PrintDateFormat
    cpx #ClockRows::Blank
    beq CheckHour
    cpx #ClockRows::TimeFormat
    beq PrintTimeFormat

    ; A number. The month and the day count from 0 in <Panel::Time>.
    ldx Panel::Row
    cpx #ClockRows::Hour
    bne GetNumber
    ldy #Panel::ShownHour - Panel::Time

    ;; Gets the number.
    GetNumber:
    lda a:Panel::Time,y
    cpy #Panel::Month - Panel::Time
    beq AddOne
    cpy #Panel::Day - Panel::Time
    bne PrintNumber

    ;; Counts from 1.
    AddOne:
    inc a

    ;; Prints it.
    PrintNumber:
    ldx #0
    sec
    jsr PrintDecimalWord
    jsr PrintBlank
    bra CheckHour

    ;; Prints the time's format, which ends the screen: <PrintValue::Finish> pulls what this row pushed.
    PrintTimeFormat:
    ldy #SETTING_TIME_FORMAT - SETTING_FORMATS
    jsr PrintValueName
    ldy #SETTING_TIME_FORMAT - SETTING_FORMATS
    jmp PrintValue::Finish

    ;; Prints the date's format.
    PrintDateFormat:
    ldy #0
    jsr PrintValueName
    ldy #0
    jsr MarkStandard

    ;; Prints AM or PM after the hour.
    CheckHour:
    plx
    phx
    cpx #ClockRows::Hour
    bne Next
    lda Panel::HalfDay
    jsr CallCharacterOut
    lda Panel::HalfDay + 1
    jsr CallCharacterOut
    jsr PrintBlank

    ;; Goes on to the next row.
    Next:
    plx
    pla
    inc a
    inx
    inc CV
    cpx Panel::RowCount
    bcc NextRow
    rts
.endproc
