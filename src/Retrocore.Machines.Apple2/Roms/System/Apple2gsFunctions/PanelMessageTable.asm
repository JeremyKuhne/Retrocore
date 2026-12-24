; retrocore: style=strict
;; The table of the firmware's messages, $86BB-$88C4.

;; The address of each message, by number, for <PrintMessage>: <MessagePointer> starts as this table's address.
;;
;; Most messages are in <PanelMessages>. The credits, and what the screen shows as the machine starts, are in
;; Startup.asm.
MessageTable:
.if ROM_VERSION = 3
    ; What stops the start: messages $00-$03, by the disk firmware's error.
    .word PanelMessages::IoError, PanelMessages::NotStartupDisk, PanelMessages::NoDevice
    .word PanelMessages::CheckStartup

    ; The Monitor's: messages $04-$0C.
    .word PanelMessages::MonitorTime, PanelMessages::MonitorStep, PanelMessages::MonitorTrace
    .word PanelMessages::MonitorBank, PanelMessages::MonitorDecimal, PanelMessages::MonitorHex
    .word PanelMessages::MonitorArrow, PanelMessages::ToolError, PanelMessages::FatalError

    ; The startup menu, and the frame of the Control Panel: messages $0D-$1A.
    .word PanelMessages::StartupMenu, PanelMessages::PanelTitle, PanelMessages::Select
    .word PanelMessages::UpDownArrows, PanelMessages::LeftRightArrows, PanelMessages::Open, PanelMessages::Save
    .word PanelMessages::Cancel, PanelMessages::TimeSides, PanelMessages::TimeTop, PanelMessages::TimeBottom
    .word PanelMessages::PortWarning1, PanelMessages::PortWarning2, PanelMessages::NetworkWarning

    ; The screens of the Control Panel, by number: messages $1B-$26.
    .word PanelMessages::Display, PanelMessages::Sound, PanelMessages::SystemSpeed, PanelMessages::Clock
    .word PanelMessages::Options, PanelMessages::Slots, PanelMessages::PrinterPort, PanelMessages::ModemPort
    .word PanelMessages::RamDisk, PanelMessages::Mouse, PanelMessages::Blank, PanelMessages::Quit

    ; The rows of both ports' screens: messages $27-$32.
    .word PanelMessages::DeviceConnected, PanelMessages::LineLength, PanelMessages::DeleteLineFeed
    .word PanelMessages::AddLineFeed, PanelMessages::Echo, PanelMessages::Buffering, PanelMessages::Baud
    .word PanelMessages::DataStopBits, PanelMessages::Parity, PanelMessages::DcdHandshake
    .word PanelMessages::DsrHandshake, PanelMessages::XonHandshake

    ; The display's rows: messages $33-$3B.
    .word PanelMessages::Type, PanelMessages::Columns, PanelMessages::ScreenColors, PanelMessages::TextRow
    .word PanelMessages::Background, PanelMessages::Border, PanelMessages::Standards, PanelMessages::Blank
    .word PanelMessages::Hertz

    ; The system speed's row: message $3C.
    .word PanelMessages::SystemSpeed

    ; The slots' rows: messages $3D-$45.
    .word PanelMessages::Slot1, PanelMessages::Slot2, PanelMessages::Slot3, PanelMessages::Slot4
    .word PanelMessages::Slot5, PanelMessages::Slot6, PanelMessages::Slot7, PanelMessages::Blank
    .word PanelMessages::StartupSlot

    ; The keyboard's rows: messages $46-$50.
    .word PanelMessages::DisplayLanguage, PanelMessages::KeyboardLayout, PanelMessages::KeyboardBuffering
    .word PanelMessages::RepeatSpeed, PanelMessages::RepeatDelay, PanelMessages::CursorFlash
    .word PanelMessages::Blank, PanelMessages::AdvancedFeatures, PanelMessages::ShiftCaps
    .word PanelMessages::FastSpace, PanelMessages::DualSpeedKeys

    ; The clock's rows: messages $51-$59.
    .word PanelMessages::Month, PanelMessages::Day, PanelMessages::Year, PanelMessages::Format
    .word PanelMessages::Blank, PanelMessages::Hour, PanelMessages::Minute, PanelMessages::Second
    .word PanelMessages::Format

    ; The RAM disk's rows: messages $5A-$62.
    .word PanelMessages::SelectRamDisk, PanelMessages::LargestSelectable, PanelMessages::Blank
    .word PanelMessages::RamStatus, PanelMessages::RamDiskSize, PanelMessages::RamInUse, PanelMessages::RamFree
    .word PanelMessages::Blank, PanelMessages::ResizeAfterReset

    ; The sound's rows: messages $63-$65.
    .word PanelMessages::Volume, PanelMessages::Blank, PanelMessages::Pitch

    ; The mouse's rows: messages $66-$6C.
    .word PanelMessages::MouseTracking, PanelMessages::DoubleClick, PanelMessages::Blank
    .word PanelMessages::KeyboardMouse, PanelMessages::DelayToStart, PanelMessages::Acceleration
    .word PanelMessages::MaximumSpeed

    ; The device connected to a port: messages $6D-$70.
    .word PanelMessages::PrinterConnected, PanelMessages::ModemConnected, PanelMessages::AppleTalkConnected
    .word PanelMessages::YourCardConnected

    ; A port's line length: messages $71-$75.
    .word PanelMessages::Unlimited, PanelMessages::N40, PanelMessages::N72, PanelMessages::N80
    .word PanelMessages::N132

    ; A setting that is off or on: messages $76 and $77.
    .word PanelMessages::No, PanelMessages::Yes

    ; The baud rates: messages $78-$86.
    .word PanelMessages::N50, PanelMessages::N75, PanelMessages::N110, PanelMessages::N134, PanelMessages::N150
    .word PanelMessages::N300, PanelMessages::N600, PanelMessages::N1200, PanelMessages::N1800
    .word PanelMessages::N2400, PanelMessages::N3600, PanelMessages::N4800, PanelMessages::N7200
    .word PanelMessages::N9600, PanelMessages::N19200

    ; The data and stop bits: messages $87-$8E.
    .word PanelMessages::Bits51, PanelMessages::Bits52, PanelMessages::Bits61, PanelMessages::Bits62
    .word PanelMessages::Bits71, PanelMessages::Bits72, PanelMessages::Bits81, PanelMessages::Bits82

    ; The parity: messages $8F-$91.
    .word PanelMessages::Odd, PanelMessages::Even, PanelMessages::None

    ; The display's type: messages $92 and $93.
    .word PanelMessages::Color, PanelMessages::Monochrome

    ; The display's columns: messages $94 and $95.
    .word PanelMessages::N40, PanelMessages::N80

    ; The colors: messages $96-$A5.
    .word PanelMessages::Black, PanelMessages::DeepRed, PanelMessages::DarkBlue, PanelMessages::Purple
    .word PanelMessages::DarkGreen, PanelMessages::DarkGray, PanelMessages::MediumBlue, PanelMessages::LightBlue
    .word PanelMessages::Brown, PanelMessages::Orange, PanelMessages::LightGray, PanelMessages::Pink
    .word PanelMessages::LightGreen, PanelMessages::Yellow, PanelMessages::Aquamarine, PanelMessages::White

    ; The display's frequency: messages $A6 and $A7.
    .word PanelMessages::N60, PanelMessages::N50

    ; The languages: messages $A8-$C7.
    .word PanelMessages::UnitedStates, PanelMessages::UnitedKingdom, PanelMessages::French
    .word PanelMessages::Danish, PanelMessages::Spanish, PanelMessages::Italian, PanelMessages::German
    .word PanelMessages::Swedish, PanelMessages::Dvorak, PanelMessages::FrenchCanadian, PanelMessages::Flemish
    .word PanelMessages::Hebrew, PanelMessages::Japanese, PanelMessages::Arabic, PanelMessages::Greek
    .word PanelMessages::Turkish, PanelMessages::Finnish, PanelMessages::Portuguese, PanelMessages::Tamil
    .word PanelMessages::Hindu, PanelMessages::T1, PanelMessages::T2, PanelMessages::T3, PanelMessages::T4
    .word PanelMessages::T5, PanelMessages::T6, PanelMessages::L1, PanelMessages::L2, PanelMessages::L3
    .word PanelMessages::L4, PanelMessages::L5, PanelMessages::L6

    ; The sliders of ten places: messages $C8-$D1.
    .word PanelMessages::Slider0, PanelMessages::Slider1, PanelMessages::Slider2, PanelMessages::Slider3
    .word PanelMessages::Slider4, PanelMessages::Slider6, PanelMessages::Slider8, PanelMessages::Slider10
    .word PanelMessages::Slider12, PanelMessages::Slider14

    ; The sliders of five places: messages $D2-$D6.
    .word PanelMessages::Slider0, PanelMessages::Slider3, PanelMessages::Slider7, PanelMessages::Slider10
    .word PanelMessages::Slider14

    ; The speeds: messages $D7 and $D8.
    .word PanelMessages::Normal, PanelMessages::Fast

    ; The sliders of the volume and the pitch: messages $D9-$E7.
    .word PanelMessages::Slider0, PanelMessages::Slider1, PanelMessages::Slider2, PanelMessages::Slider3
    .word PanelMessages::Slider4, PanelMessages::Slider5, PanelMessages::Slider6, PanelMessages::Slider7
    .word PanelMessages::Slider8, PanelMessages::Slider9, PanelMessages::Slider10, PanelMessages::Slider11
    .word PanelMessages::Slider12, PanelMessages::Slider13, PanelMessages::Slider14

    ; The formats of the date and the time: messages $E8-$EC.
    .word PanelMessages::MonthFirst, PanelMessages::DayFirst, PanelMessages::YearFirst, PanelMessages::AmPm
    .word PanelMessages::Hours24

    ; The accessories: messages $ED-$F2.
    .word PanelMessages::Turn, PanelMessages::AlternateMode, PanelMessages::On, PanelMessages::Off
    .word PanelMessages::Accept, PanelMessages::Welcome

    ; The names of the people who made the machine: messages $F3 and $F4.
    .word Credits, HardwareCredits

    ; What the machine shows as it starts: messages $F5-$FA.
    .word StartupMessages::MachineName, StartupMessages::AppleCopyright, StartupMessages::Empty1
    .word StartupMessages::Empty2, StartupMessages::AllRights, StartupMessages::RomVersion

    ; Messages $FB-$FF have nothing.
    .res 10, $00

    ; What slot 1 has, by its setting: messages $100-$103.
    .word PanelMessages::Printer, PanelMessages::YourCard, PanelMessages::AppleTalk, PanelMessages::Modem

    ; What slot 2 has: messages $104-$107.
    .word PanelMessages::Modem, PanelMessages::YourCard, PanelMessages::AppleTalk, PanelMessages::Printer

    ; What slots 3-7 have, two for each: messages $108-$111.
    .word PanelMessages::BuiltInText, PanelMessages::YourCard, PanelMessages::MousePort, PanelMessages::YourCard
    .word PanelMessages::SmartPort, PanelMessages::YourCard, PanelMessages::DiskPort, PanelMessages::YourCard
    .word PanelMessages::AppleTalk, PanelMessages::YourCard

    ; The startup slot: messages $112-$11C.
    .word PanelMessages::Scan, PanelMessages::Slot1, PanelMessages::Slot2, PanelMessages::Slot3
    .word PanelMessages::Slot4, PanelMessages::Slot5, PanelMessages::Slot6, PanelMessages::Slot7
    .word PanelMessages::RamDisk, PanelMessages::RomDisk, PanelMessages::AppleTalk
.else
    ; What stops the start: messages $00-$03, by the disk firmware's error.
    .word PanelMessages::IoError, PanelMessages::NotStartupDisk, PanelMessages::NoDevice
    .word PanelMessages::CheckStartup

    ; The Monitor's: messages $04-$0C.
    .word PanelMessages::MonitorTime, PanelMessages::MonitorStep, PanelMessages::MonitorTrace
    .word PanelMessages::MonitorBank, PanelMessages::MonitorDecimal, PanelMessages::MonitorHex
    .word PanelMessages::MonitorArrow, PanelMessages::ToolError, PanelMessages::FatalError

    ; The startup menu, and the frame of the Control Panel: messages $0D-$19.
    .word PanelMessages::StartupMenu, PanelMessages::PanelTitle, PanelMessages::Select
    .word PanelMessages::UpDownArrows, PanelMessages::LeftRightArrows, PanelMessages::Open, PanelMessages::Save
    .word PanelMessages::Cancel, PanelMessages::TimeSides, PanelMessages::TimeTop, PanelMessages::TimeBottom
    .word PanelMessages::PortWarning1, PanelMessages::PortWarning2

    ; The screens of the Control Panel, by number: messages $1A-$24.
    .word PanelMessages::Display, PanelMessages::Sound, PanelMessages::SystemSpeed, PanelMessages::Clock
    .word PanelMessages::Options, PanelMessages::Slots, PanelMessages::PrinterPort, PanelMessages::ModemPort
    .word PanelMessages::RamDisk, PanelMessages::Blank, PanelMessages::Quit

    ; The rows of both ports' screens: messages $25-$30.
    .word PanelMessages::DeviceConnected, PanelMessages::LineLength, PanelMessages::DeleteLineFeed
    .word PanelMessages::AddLineFeed, PanelMessages::Echo, PanelMessages::Buffering, PanelMessages::Baud
    .word PanelMessages::DataStopBits, PanelMessages::Parity, PanelMessages::DcdHandshake
    .word PanelMessages::DsrHandshake, PanelMessages::XonHandshake

    ; The display's rows: messages $31-$39.
    .word PanelMessages::Type, PanelMessages::Columns, PanelMessages::ScreenColors, PanelMessages::TextRow
    .word PanelMessages::Background, PanelMessages::Border, PanelMessages::Standards, PanelMessages::Blank
    .word PanelMessages::Hertz

    ; The system speed's row: message $3A.
    .word PanelMessages::SystemSpeed

    ; The slots' rows: messages $3B-$43.
    .word PanelMessages::Slot1, PanelMessages::Slot2, PanelMessages::Slot3, PanelMessages::Slot4
    .word PanelMessages::Slot5, PanelMessages::Slot6, PanelMessages::Slot7, PanelMessages::Blank
    .word PanelMessages::StartupSlot

    ; The options' rows: messages $44-$4F.
    .word PanelMessages::DisplayLanguage, PanelMessages::KeyboardLayout, PanelMessages::KeyboardBuffering
    .word PanelMessages::RepeatSpeed, PanelMessages::RepeatDelay, PanelMessages::DoubleClick
    .word PanelMessages::CursorFlash, PanelMessages::AdvancedFeatures, PanelMessages::ShiftCaps
    .word PanelMessages::FastSpace, PanelMessages::DualSpeedKeys, PanelMessages::HighSpeedMouse

    ; The clock's rows: messages $50-$58.
    .word PanelMessages::Month, PanelMessages::Day, PanelMessages::Year, PanelMessages::Format
    .word PanelMessages::Blank, PanelMessages::Hour, PanelMessages::Minute, PanelMessages::Second
    .word PanelMessages::Format

    ; The RAM disk's rows: messages $59-$60.
    .word PanelMessages::MinimumRamDisk, PanelMessages::MaximumRamDisk, PanelMessages::LargestSelectable
    .word PanelMessages::Blank, PanelMessages::RamStatus, PanelMessages::RamDiskSize, PanelMessages::RamInUse
    .word PanelMessages::RamFree

    ; The sound's rows: messages $61-$63.
    .word PanelMessages::Volume, PanelMessages::Blank, PanelMessages::Pitch

    ; The device connected to a port: messages $64 and $65.
    .word PanelMessages::Printer, PanelMessages::Modem

    ; A port's line length: messages $66-$6A.
    .word PanelMessages::Unlimited, PanelMessages::N40, PanelMessages::N72, PanelMessages::N80
    .word PanelMessages::N132

    ; A setting that is off or on: messages $6B and $6C.
    .word PanelMessages::No, PanelMessages::Yes

    ; The baud rates: messages $6D-$7B.
    .word PanelMessages::N50, PanelMessages::N75, PanelMessages::N110, PanelMessages::N134, PanelMessages::N150
    .word PanelMessages::N300, PanelMessages::N600, PanelMessages::N1200, PanelMessages::N1800
    .word PanelMessages::N2400, PanelMessages::N3600, PanelMessages::N4800, PanelMessages::N7200
    .word PanelMessages::N9600, PanelMessages::N19200

    ; The data and stop bits: messages $7C-$83.
    .word PanelMessages::Bits51, PanelMessages::Bits52, PanelMessages::Bits61, PanelMessages::Bits62
    .word PanelMessages::Bits71, PanelMessages::Bits72, PanelMessages::Bits81, PanelMessages::Bits82

    ; The parity: messages $84-$86.
    .word PanelMessages::Odd, PanelMessages::Even, PanelMessages::None

    ; The display's type: messages $87 and $88.
    .word PanelMessages::Color, PanelMessages::Monochrome

    ; The display's columns: messages $89 and $8A.
    .word PanelMessages::N40, PanelMessages::N80

    ; The colors: messages $8B-$9A.
    .word PanelMessages::Black, PanelMessages::DeepRed, PanelMessages::DarkBlue, PanelMessages::Purple
    .word PanelMessages::DarkGreen, PanelMessages::DarkGray, PanelMessages::MediumBlue, PanelMessages::LightBlue
    .word PanelMessages::Brown, PanelMessages::Orange, PanelMessages::LightGray, PanelMessages::Pink
    .word PanelMessages::LightGreen, PanelMessages::Yellow, PanelMessages::Aquamarine, PanelMessages::White

    ; The vertical frequency: messages $9B and $9C.
    .word PanelMessages::N60, PanelMessages::N50

    ; The display's languages, by the numbers that the ADB microcontroller gives: messages $9D-$BC.
    .word PanelMessages::UnitedStates, PanelMessages::UnitedKingdom, PanelMessages::French
    .word PanelMessages::Danish, PanelMessages::Spanish, PanelMessages::Italian, PanelMessages::German
    .word PanelMessages::Swedish, PanelMessages::Dvorak, PanelMessages::FrenchCanadian, PanelMessages::Flemish
    .word PanelMessages::Hebrew, PanelMessages::Japanese, PanelMessages::Arabic, PanelMessages::Greek
    .word PanelMessages::Turkish, PanelMessages::Finnish, PanelMessages::Portuguese, PanelMessages::Tamil
    .word PanelMessages::Hindu, PanelMessages::T1, PanelMessages::T2, PanelMessages::T3, PanelMessages::T4
    .word PanelMessages::T5, PanelMessages::T6, PanelMessages::L1, PanelMessages::L2, PanelMessages::L3
    .word PanelMessages::L4, PanelMessages::L5, PanelMessages::L6

    ; The repeat speed, on eight of the sliders below: messages $BD-$C4.
    .word PanelMessages::Slider0, PanelMessages::Slider2, PanelMessages::Slider4, PanelMessages::Slider6
    .word PanelMessages::Slider8, PanelMessages::Slider10, PanelMessages::Slider12, PanelMessages::Slider14

    ; The repeat delay, the double click and the cursor's flash, on five sliders: messages $C5-$C9.
    .word PanelMessages::Slider0, PanelMessages::Slider3, PanelMessages::Slider7, PanelMessages::Slider10
    .word PanelMessages::Slider14

    ; The system speed: messages $CA and $CB.
    .word PanelMessages::Normal, PanelMessages::Fast

    ; The volume and the pitch: messages $CC-$DA.
    .word PanelMessages::Slider0, PanelMessages::Slider1, PanelMessages::Slider2, PanelMessages::Slider3
    .word PanelMessages::Slider4, PanelMessages::Slider5, PanelMessages::Slider6, PanelMessages::Slider7
    .word PanelMessages::Slider8, PanelMessages::Slider9, PanelMessages::Slider10, PanelMessages::Slider11
    .word PanelMessages::Slider12, PanelMessages::Slider13, PanelMessages::Slider14

    ; Each slot's built-in firmware and card, from slot 1 on: messages $DB-$E8.
    .word PanelMessages::PrinterPort2, PanelMessages::YourCard, PanelMessages::ModemPort2
    .word PanelMessages::YourCard, PanelMessages::BuiltInText, PanelMessages::YourCard, PanelMessages::MousePort
    .word PanelMessages::YourCard, PanelMessages::SmartPort, PanelMessages::YourCard, PanelMessages::DiskPort
    .word PanelMessages::YourCard, PanelMessages::AppleTalk, PanelMessages::YourCard

    ; The startup slot: messages $E9-$F2.
    .word PanelMessages::Scan, PanelMessages::Digit1, PanelMessages::Digit2, PanelMessages::Digit3
    .word PanelMessages::Digit4, PanelMessages::Digit5, PanelMessages::Digit6, PanelMessages::Digit7
    .word PanelMessages::RamDisk, PanelMessages::RomDisk

    ; The formats of the date and the time: messages $F3-$F7.
    .word PanelMessages::MonthFirst, PanelMessages::DayFirst, PanelMessages::YearFirst, PanelMessages::AmPm
    .word PanelMessages::Hours24

    ; The Alternate Display Mode accessory: messages $F8-$FC.
    .word PanelMessages::Turn, PanelMessages::AlternateMode, PanelMessages::On, PanelMessages::Off
    .word PanelMessages::Accept

.if ROM_VERSION = 0
    ; The credits: messages $FD and $FE.
    .word FirmwareCredits, HardwareCredits
.else
    ; The Monitor's accessory, the credits, and what the screen shows as the machine starts: messages $FD-$104.
    .word PanelMessages::Welcome, Credits, StartupMessages::MachineName, StartupMessages::AppleCopyright
    .word StartupMessages::Empty1, StartupMessages::Empty2, StartupMessages::AllRights
    .word StartupMessages::RomVersion
.endif
.endif
