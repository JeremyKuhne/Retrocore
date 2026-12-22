; retrocore: style=strict
;; The tables of the Control Panel, $88C5-$89DB: what each screen has, and the settings' limits and standard values.

; Four addresses for each screen from <Screens::Display> to <Screens::RamDisk>, whose high bytes and banks
; <SetRowPointers> has.

;; The low byte of where <SettingMessages> has the screen's settings. The RAM disk's screen, whose values are numbers,
;; has the next table's first byte.
ScreenMessages:
    .byte <SettingMessages::Display, <SettingMessages::Sound, <SettingMessages::Speed
    .byte <SettingMessages::Formats, <SettingMessages::Options, <SettingMessages::Slots
    .byte <SettingMessages::Port, <SettingMessages::Port

;; The low byte of where <SettingLimits>, or <ClockLimits>, has the screen's settings.
ScreenLimits:
    .byte <(SettingLimits + SETTING_DISPLAY), <(SettingLimits + SETTING_SOUND)
    .byte <(SettingLimits + SETTING_SPEED), <ClockLimits
    .byte <(SettingLimits + SETTING_LANGUAGE), <(SettingLimits + SETTING_SLOTS)
    .byte <(SettingLimits + SETTING_PRINTER), <(SettingLimits + SETTING_PRINTER)
    .byte <(SettingLimits + SETTING_RAM_DISK_MINIMUM)

;; The low byte of where <SettingDefaults> has the screen's settings.
ScreenDefaults:
    .byte <(SettingDefaults + SETTING_DISPLAY), <(SettingDefaults + SETTING_SOUND)
    .byte <(SettingDefaults + SETTING_SPEED), <(SettingDefaults + SETTING_FORMATS)
    .byte <(SettingDefaults + SETTING_LANGUAGE), <(SettingDefaults + SETTING_SLOTS)
    .byte <(SettingDefaults + SETTING_PRINTER), <(SettingDefaults + SETTING_MODEM)
    .byte <(SettingDefaults + SETTING_RAM_DISK_MINIMUM)

;; The low byte of where <Settings> has the screen's settings.
ScreenSettings:
    .byte <(Settings + SETTING_DISPLAY), <(Settings + SETTING_SOUND), <(Settings + SETTING_SPEED)
    .byte <(Settings + SETTING_FORMATS), <(Settings + SETTING_LANGUAGE), <(Settings + SETTING_SLOTS)
    .byte <(Settings + SETTING_PRINTER), <(Settings + SETTING_MODEM), <(Settings + SETTING_RAM_DISK_MINIMUM)

; Two tables for each of <Screens>.

;; The rows without a setting to change, a bit each from row 0 in bit 0.
RowsWithoutSettings:
    .word %1111111110000100, %1111111111110010, %1111111111111110, %1111111000010000
    .word %1111000010000000, %1111111010000000, %1111000000000000, %1111000000000000
    .word %1111111111111100, %1111111111111111, %1111101000000000

;; The bits from <SCREEN_ROWS> on for each screen.
ScreenFlags:
    .byte SCREEN_OWN_ROWS | SCREEN_OWN_KEYS | SCREEN_SAVES | 9
    .byte SCREEN_OWN_KEYS | SCREEN_SAVES | 3
    .byte SCREEN_SAVES | 1
    .byte SCREEN_OWN_ROWS | SCREEN_OWN_KEYS | SCREEN_SHOWS_TIME | SCREEN_SAVES | 9
    .byte SCREEN_SAVES | 12
    .byte SCREEN_SAVES | 9
    .byte SCREEN_SAVES | 12
    .byte SCREEN_SAVES | 12
    .byte SCREEN_OWN_ROWS | SCREEN_OWN_KEYS | SCREEN_SAVES | 8
    .byte 0
    .byte SCREEN_SHOWS_TIME | MENU_ROWS

;; The message with the name of the first row, for each screen from <Screens::Display> to <Screens::RamDisk>.
FirstRowMessages:
    .byte $31, $61, $3A, $50, $44, $3B, $25, $25, $59

;; The message with the name of each setting's first value. The other values' follow it.
.scope SettingMessages

;; The ports' twelve settings: the device, the line length, four that are off or on, the baud rate, the data and stop
;; bits, the parity, and three handshakes that are off or on.
Port:
    .byte $64, $66, MESSAGE_NO, MESSAGE_NO, MESSAGE_NO, MESSAGE_NO, $6D, $7C, $84, MESSAGE_NO, MESSAGE_NO, MESSAGE_NO

;; The display's: the type, the columns, the three colors, a "No" for the standards, and the frequency.
Display:
    .byte $87, $89, $8B, $8B, $8B, MESSAGE_NO, MESSAGE_60

;; The options': the display language, the keyboard layout, the buffering, the repeat speed and delay, the double click,
;; the cursor's flash, the capitals, the fast keys, the dual speed keys, and the mouse's speed.
Options:
    .byte $9D, $9D, MESSAGE_NO, $BD, $C5, $C5, $C5, MESSAGE_NO, MESSAGE_NO, $CA, MESSAGE_NO

;; The volume and the pitch.
Sound:
    .byte $CC, $CC

;; The slots from slot 1 on, and the startup slot.
Slots:
    .byte $DB, $DD, $DF, $E1, $E3, $E5, $E7, $E9

;; The formats of the date and of the time.
Formats:
    .byte $F3, $F6

;; The system speed.
Speed:
    .byte $CA

.endscope

;; The limit of a setting that <GetRowValue> works out: for the display language, the count of the languages.
LIMIT_LANGUAGES = %10000000

;; The limit of the keyboard layout: the count of the layouts.
LIMIT_LAYOUTS = %11000000

;; The limit of the RAM disk's sizes: what the memory has room for.
LIMIT_RAM_DISK = %10000000

;; The first value that is too high for each setting. <ReadSettings> has limits of its own for a few of them.
SettingLimits:
    ; The printer port: the device, the line length, the line feeds, the echo, the buffering, the baud rate, the data
    ; and stop bits, the parity, and the three handshakes.
    .byte 2, 5, 2, 2, 2, 2, 15, 8, 3, 2, 2, 2
    ; The modem port, the same.
    .byte 2, 5, 2, 2, 2, 2, 15, 8, 3, 2, 2, 2
    ; The display: the type, the columns, the colors of the text, the background and the border, and the frequency.
    .byte 2, 2, 16, 16, 16, 2
    ; The volume and the pitch.
    .byte 15, 15
    ; The system speed.
    .byte 2
    ; The slots 1-7, and the startup slot.
    .byte 2, 2, 2, 2, 2, 2, 2, 10
    ; The options: the display language, the keyboard layout, the buffering, the repeat speed and delay, the double
    ; click, the cursor's flash, the capitals, the fast keys, the dual speed keys, and the mouse's speed.
    .byte LIMIT_LANGUAGES, LIMIT_LAYOUTS, 2, 8, 5, 5, 5, 2, 2, 2, 2
    ; The formats of the date and the time.
    .byte 3, 2
    ; The RAM disk's smallest and largest size, in units of 32 KB.
    .byte LIMIT_RAM_DISK, LIMIT_RAM_DISK

;; The first value that is too high for each row of the clock's screen but the empty one: the month, the day in a month
;; of 31, the year, the date's format, the hour, the minute, the second, and the time's format.
ClockLimits:
    .byte 12, 31, 100, 3, 24, 60, 60, 2

;; The days of each month.
MonthLengths:
    .byte 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31

;; The days of February in a leap year, right after the others: month 12.
LeapFebruary:
    .byte 29

;; Each setting's standard value.
SettingDefaults:
    ; The printer port: the device, the line length, the line feeds, the echo, the buffering, the baud rate, the data
    ; and stop bits, the parity, and the three handshakes.
    .byte 0, 0, 0, 1, 0, 0, 13, 6, 2, 1, 1, 0
    ; The modem port, the same.
    .byte 1, 0, 0, 0, 0, 0, 7, 6, 2, 1, 1, 0
    ; The display: the type, the columns, the colors of the text, the background and the border, and the frequency.
    .byte 0, 0, 15, 6, 6, 0
    ; The volume and the pitch.
    .byte 5, 6
    ; The system speed.
    .byte 1
    ; The slots 1-7, and the startup slot.
    .byte 0, 0, 0, 0, 0, 0, 1, 0
    ; The options: the display language, the keyboard layout, the buffering, the repeat speed and delay, the double
    ; click, the cursor's flash, the capitals, the fast keys, the dual speed keys, and the mouse's speed.
    .byte 0, 0, 0, 3, 2, 2, 2, 0, 0, 0, 0
    ; The formats of the date and the time.
    .byte 0, 0
    ; The RAM disk's smallest and largest size, in units of 32 KB.
    .byte 0, 0
    ; How many display languages there are, and their numbers.
    .byte 8, 0, 1, 2, 3, 4, 5, 6, 7
    ; How many keyboard layouts there are, and the numbers of all that there can be.
    .byte 10, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15
