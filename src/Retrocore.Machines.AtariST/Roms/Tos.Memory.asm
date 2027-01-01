; retrocore: style=strict
;; TOS: THE MEMORY
;;
;; TOS's own variables, by address. The variables that programs can rely on are in SystemVariables.asm. Tos.asm
;; describes the system as a whole.

.if TOS_VERSION >= $106

;; The cookie jar, where <p_cookies> leads at the start: <COOKIES> pairs of longs, a cookie's name and its value.
CookieJar = $0980

.endif

;; How much further up the VDI's variables, from <RowCrossings> on, are than in TOS 1.04. The versions place the other
;; variables each in its own way: Tos.Addresses.asm has their addresses.
VDI_MEMORY = At::VDI_SHIFT

; The queue of the vertical blanking interrupt.

;; The room for the queue at <_vblqueue>: eight addresses of routines.
BlankQueue = $04CE

; The BIOS: the start, and a copy of the ROM's header.

;; The environment of the first program: `PATH=` and the start disk's root.
StartEnvironment = $0840

;; The end of the room for the registers that a BIOS call saves, which go down from here.
CallSavesEnd = $093A

.if TOS_VERSION >= $102
;; A copy of the ROM's header, for <_sysbase>, with a jump to <Restart> before it.
HeaderCopy = $0940
.endif

;; <RunAutoFolder>'s return address: a long.
AutoReturn = At::AutoReturn

;; The pattern of the programs in the AUTO folder, with its path: a long.
AutoPattern = At::AutoPattern

;; Where the name starts in <AutoPattern>'s text: a long.
AutoName = At::AutoName

;; What `Fsfirst` finds in the AUTO folder.
AutoMatch = At::AutoMatch

;; The path of the AUTO folder's program to run: 32 bytes.
AutoPath = At::AutoPath

; Printing the screen.

;; What Alt and Help have `Prtblk` print: the screen.
ScreenJob = At::ScreenJob

; The floppy drives.

;; How many more times to try: a word.
RetriesLeft = At::RetriesLeft

;; Whether each drive's disk was write protected when <WatchDrives> last looked: two bytes, 0 or $FF.
ProtectedNow = At::ProtectedNow

;; Whether each drive's disk was write protected at any time since the disk was last looked at: two bytes. Taking a disk
;; out covers the sensor for a moment, so a set byte may mean another disk.
ProtectedSince = At::ProtectedSince

;; <_frclock>, or up to TOS 1.02 <_hz_200>, at each drive's last use: two longs.
LastUses = At::LastUses

;; Not zero while a drive's motor may run: a byte.
MotorOn = At::MotorOn

;; Not zero once <WatchDrives> has deselected the drives: a word.
DrivesOff = At::DrivesOff

;; The drive of the call: a word.
FloppyDrive = At::FloppyDrive

;; The track of the call: a word.
FloppyTrack = At::FloppyTrack

;; The next sector of the call: a word.
FloppySector = At::FloppySector

;; The side of the call: a word.
FloppySide = At::FloppySide

;; The number of sectors that are left: a word.
FloppyCount = At::FloppyCount

;; Where the next sector comes from or goes to: a long.
FloppyBuffer = At::FloppyBuffer

;; The sectors of the track to format: a word.
FormatSectors = At::FormatSectors

;; The distance between two sectors' numbers in the track to format, or from TOS 1.02 on a negative number when a table
;; has their order: a word.
FormatInterleave = At::FormatInterleave

;; What the new sectors are filled with: a word.
FormatFill = At::FormatFill

;; The address of the table with the sectors' order: a long.
FormatOrder = At::FormatOrder

;; <SelectDrive> clears this byte, which nothing reads.
DmaHighCleared = At::DmaHighCleared

;; The code for an error that nothing better is known of: a word.
UsualError = At::UsualError

;; The code of the last error: a word.
FloppyError = At::FloppyError

;; The registers that a call of the floppy driver restores: nine longs.
FloppyRegisters = At::FloppyRegisters

;; The state of the two drives.
DriveStates = At::DriveStates

; The clock chip.

;; The time as the clock chip's 13 digits: the year first, and the seconds last.
ClockDigits = At::ClockDigits

;; A second reading of the digits, to see that none has changed between.
OtherClockDigits = At::OtherClockDigits

; The serial, keyboard and MIDI ports.

.if TOS_VERSION >= $104 && TOS_VERSION < $200
;; The serial port's speed, as `Rsconf` has it: a word.
SerialSpeed = At::SerialSpeed
.endif

;; The room for the serial port's received bytes: 256 bytes.
ReceivedBytes = At::ReceivedBytes

;; The room for the serial port's bytes to send: 256 bytes.
BytesToSend = At::BytesToSend

;; The serial port's record.
Serial = At::Serial

;; The queue of keys. Each is a long.
KeyQueue = At::KeyQueue

;; The room for the keys: 256 bytes.
KeyboardKeys = At::KeyboardKeys

;; The queue of the MIDI port's received bytes.
Midi = At::Midi

;; The room for the MIDI port's received bytes: 128 bytes.
MidiBytes = At::MidiBytes

; The routines that `Kbdvbase` gives the addresses of.

;; The routine for a byte from the MIDI port: a long.
;; Also: midivec (HITCHHIKER90)
MidiRoutine = At::MidiRoutine

;; The routine for a keyboard byte that was lost: a long.
;; Also: vkbderr (HITCHHIKER90)
KeyboardErrorRoutine = At::KeyboardErrorRoutine

;; The routine for a MIDI byte that was lost: a long.
;; Also: vmiderr (HITCHHIKER90)
MidiErrorRoutine = At::MidiErrorRoutine

;; The routine for the keyboard's status reports: a long.
;; Also: statvec (HITCHHIKER90)
StatusRoutine = At::StatusRoutine

;; The routine for the keyboard's mouse reports: a long.
;; Also: mousevec (HITCHHIKER90)
MouseRoutine = At::MouseRoutine

;; The routine for the keyboard's time report: a long.
;; Also: clockvec (HITCHHIKER90)
TimeRoutine = At::TimeRoutine

;; The routine for the keyboard's joystick reports: a long.
;; Also: joyvec (HITCHHIKER90)
JoystickRoutine = At::JoystickRoutine

;; The routine for the MIDI port's interrupt: a long.
;; Also: midisys (HITCHHIKER90)
MidiSystem = At::MidiSystem

;; The routine for the keyboard's interrupt: a long.
;; Also: ikbdsys (HITCHHIKER90)
KeyboardSystem = At::KeyboardSystem

;; The kind of the report that the keyboard is sending, or 0: a byte.
ReportKind = At::ReportKind

;; How many bytes of it are to come: a byte.
ReportLeft = At::ReportLeft

;; A status report: seven bytes.
StatusReport = At::StatusReport

;; The mouse's place: five bytes.
AbsoluteMouseReport = At::AbsoluteMouseReport

;; The mouse's movement: three bytes.
MouseReport = At::MouseReport

;; The time: six bytes.
TimeReport = At::TimeReport

;; The joysticks' report: its first byte, and then a byte for each joystick.
JoystickReport = At::JoystickReport

;; The time that the keyboard has sent, as GEMDOS keeps it: a long, the date first.
KeyboardTime = At::KeyboardTime

;; The time to set the keyboard's clock to: a long.
TimeToSet = At::TimeToSet

;; The time to send to the keyboard: six bytes, each of two digits.
TimeDigits = At::TimeDigits

;; A mouse report made of keys: three bytes. <TimeDigits> ends here.
KeyMouseReport = At::KeyMouseReport

;; The shift keys that are down, as `Kbshift` has them: a byte.
ShiftKeys = At::ShiftKeys

;; The tables of the keys.
Keys = At::Keys

;; The bytes that set the keyboard's mouse mode: 17 bytes.
MouseCommand = At::MouseCommand

;; The number of the key that is held down, or 0: a byte.
RepeatedKey = At::RepeatedKey

;; The time until the held key repeats: a byte.
DelayLeft = At::DelayLeft

;; The time until its next repeat: a byte.
RateLeft = At::RateLeft

;; The time until a held key repeats, in fiftieths of a second: a byte.
RepeatDelay = At::RepeatDelay

;; The time between two repeats, in fiftieths of a second: a byte.
RepeatRate = At::RepeatRate

;; <_hz_200> when <PrinterOutput> last failed, also without asking the printer: a long.
PrinterFailed = At::PrinterFailed

;; A bit in each four, which goes around: the system timer calls at every fourth tick. A word.
TickBits = At::TickBits

; The sound list, the printer and more.

;; The next command of the sound list, or 0: a long.
SoundPlace = At::SoundPlace

;; The time until it, in fiftieths of a second: a byte.
SoundDelay = At::SoundDelay

;; The value that the list's <SOUND_SWEEP> changes: a byte.
SoundValue = At::SoundValue

;; The printer's settings, as `Setprt` has them: a word.
PrinterSettings = At::PrinterSettings

;; Not zero until the keyboard's time has come: a byte.
TimeAwaited = At::TimeAwaited

;; The last random number, before it was cut: a long.
RandomSeed = At::RandomSeed

; Printing a picture (<PrintPicture>).

;; 1 to print on the printer's port, and 0 on the serial port: a byte.
ToPrinterPort = At::ToPrinterPort

;; The byte of dots for the printer: a byte.
PrintByte = At::PrintByte

;; The blue of the color in hand: a word.
ColorBlue = At::ColorBlue

;; 1 while no dot has been seen in the columns looked at: a byte.
BandIsEmpty = At::BandIsEmpty

;; 1 with the BIOS's half-tones, whose last is empty: a byte. The columns at the right without dots aren't printed then.
UsesBiosMasks = At::UsesBiosMasks

;; The hues (<ColorHues>) of a column's dots: four words.
DotHues = At::DotHues

;; How long after a drive's last use its disk can't have been changed, in frames, or up to TOS 1.02 in <_hz_200>'s
;; ticks: a long.
ChangeDelay = At::ChangeDelay

;; The columns to print of the band: a word.
BandColumns = At::BandColumns

;; For each drive, 0, <MAYBE_CHANGED> or <SURELY_CHANGED>: two bytes.
DiskStates = At::DiskStates

;; The words of memory of a band: a word.
BandWords = At::BandWords

;; The low byte of the number of dots that a band has across: a byte.
GraphicsLow = At::GraphicsLow

;; Its high byte.
GraphicsHigh = At::GraphicsHigh

;; The drive that the only drive stands for: a word.
DriveInUse = At::DriveInUse

;; The words of memory of a line: a word.
LineWords = At::LineWords

;; The first word of the band: a long.
BandPlace = At::BandPlace

;; The word of the dot in hand, in the plane in hand: a long.
PlanePlace = At::PlanePlace

;; The number of the pass over the band, of which the final quality has two: a word.
PrintPass = At::PrintPass

;; The word of the dot in hand, in the first plane: a long.
DotPlace = At::DotPlace

;; The green of the color in hand: a word.
ColorGreen = At::ColorGreen

;; The word of the column in hand, in the band's first line: a long.
ColumnPlace = At::ColumnPlace

;; What a bit of the plane in hand counts: a word.
PlaneValue = At::PlaneValue

;; The number of the dot's color: a word.
DotColor = At::DotColor

;; The bit of the dots that are printed in high resolution: a word.
InkBit = At::InkBit

;; The number of the pass of the color printer, each with a ribbon of its own: a word.
Ribbon = At::Ribbon

;; The number of the column in hand: a word.
PrintColumn = At::PrintColumn

;; The red of the color in hand: a word.
ColorRed = At::ColorRed

;; What is to be printed.
Job = At::Job

;; The parameters of the two drives' disks.
DriveBpbs = At::DriveBpbs

;; The lines printed: a word.
LinesDone = At::LinesDone

;; For each of the 16 colors, the three bits of its hue, red the highest: words.
ColorHues = At::ColorHues

;; The planes of the picture: a word.
Planes = At::Planes

;; The first dot's place in its word: a word.
FirstBit = At::FirstBit

;; The color in hand: a word.
Color = At::Color

;; 1 to print on a color printer: a byte.
IsColorPrinter = At::IsColorPrinter

;; For each of the 16 colors, one more than the largest of its red, green and blue, or 8 without a color printer: words.
ColorPeaks = At::ColorPeaks

;; 1 to print on an Epson: a byte.
IsEpson = At::IsEpson

;; The half-tones of a column's dots: eight bytes.
DotMasks = At::DotMasks

;; What <ResetDrive> has said of each drive as the BIOS looked for them: two words.
DriveErrors = At::DriveErrors

;; The lines of the band: a word.
BandLines = At::BandLines

;; The peaks (<ColorPeaks>) of a column's dots: four words.
DotPeaks = At::DotPeaks

;; 1 for a picture in high resolution: a byte.
IsHighResolution = At::IsHighResolution

;; 1 for a picture in medium resolution: a byte.
IsMediumResolution = At::IsMediumResolution

;; 1 when the ribbon in hand prints only the dot's share of black, the half-tone of its peak (<DotPeaks>): a byte.
LeavesDot = At::LeavesDot

;; The lines of a full band: a word.
FullBandLines = At::FullBandLines

;; The column's place in its word: a word.
ColumnBit = At::ColumnBit

;; What the printer's needle in hand counts in <PrintByte>: a word.
NeedleValue = At::NeedleValue

;; The bytes that a column has across: a word.
ColumnBytes = At::ColumnBytes

;; 1 at every second byte: a byte.
OddByte = At::OddByte

;; For each of the 16 colors, the number of its half-tone, 0 to 8: how light it is, or with a color printer the least of
;; its red, green and blue, and 8 for white. Words.
ColorLevels = At::ColorLevels

;; 1 for the draft quality: a byte.
IsDraft = At::IsDraft

;; 1 for a daisy wheel printer: a byte.
IsDaisyWheel = At::IsDaisyWheel

;; 1 for a picture in low resolution: a byte.
IsLowResolution = At::IsLowResolution

;; 1 when the last band was a full one: a byte.
WasFullBand = At::WasFullBand

;; The buffer at <_dskbufp>: for one sector, and for the VDI's drawing.
DiskBuffer = At::DiskBuffer

; GEMDOS. The start's and each program's supervisor stack goes down from <FirstStackEnd>, a call's from
; <GemdosStackEnd>.

;; <CallBios>'s return address: a long.
BiosReturn = At::BiosReturn

;; <InstallTraps> keeps the status register here: a word.
SavedStatus = At::SavedStatus

;; The end of the stack for GEMDOS's calls.
GemdosStackEnd = At::GemdosStackEnd

;; The routine that <etv_timer> had before GEMDOS's: a long.
OldTimerRoutine = At::OldTimerRoutine

;; The routine that the trap 2 had before: a long.
OldTrap2 = At::OldTrap2

;; The milliseconds since <CurrentTime> last changed: a word.
TickedTime = At::TickedTime

;; The start's stack and each program's supervisor stack go down from here.
FirstStackEnd = At::FirstStackEnd

;; The time, as GEMDOS keeps it: seconds by two in the low five bits, then six bits for the minute and five for the
;; hour. A word.
CurrentTime = At::CurrentTime

;; What the ROM's header gives as the start of GEMDOS's own memory. Only the long at its $10, <AddedMemory>, is used: a
;; program like `FOLDR100.PRG` puts its memory there. Up to TOS 1.02 it has the lists of the freed records, a long for
;; each size.
OwnMemoryRoot = At::OwnMemoryRoot

;; The memory that a program such as `FOLDR100.PRG` has given GEMDOS for records, or 0: a long.
AddedMemory = At::AddedMemory

;; The characters typed ahead at the three devices: 80 longs for each, the printer's first.
TypedKeys = At::TypedKeys

;; The first piece (<RecordGroup>) of GEMDOS's own memory: a long.
Groups = At::Groups

;; The column that the cursor of each of the three devices is in: words.
Columns = At::Columns

;; The number of the sector of a file allocation table that was used last: a word.
TableSector = At::TableSector

;; Whether `GetTableSector` was last asked for that sector to change it, and so has marked its buffer: a word.
TableSectorChanges = At::TableSectorChanges

;; The disk of that sector: a long.
TableDisk = At::TableDisk

;; Not 0 when that sector must be looked for again: a word.
TableSectorIsOld = At::TableSectorIsOld

;; GEMDOS's own memory: 80 pieces, or 3000 words in TOS 1.00 and 8000 in TOS 1.02.
OwnMemory = At::OwnMemory

;; `DivideLongs`'s remainder: a long.
Remainder = At::Remainder

;; How often <AskGemdos> has started the call: a word.
Tries = At::Tries

;; The last answer of the BIOS's disk calls: a long.
LastError = At::LastError

;; The memory for programs.
Memory = At::Memory

;; The handles from <FIRST_HANDLE> on.
Handles = At::Handles

;; The base page of the program that runs: a long.
CurrentProgram = At::CurrentProgram

;; The number of characters typed ahead at each device: bytes.
TypedCounts = At::TypedCounts

;; `Pexec`'s caller's place, for an error while the program starts.
StartReturnPoint = At::StartReturnPoint

;; The four buffers of 512 bytes, of which two are for the tables and the root directories.
TableBuffer = At::TableBuffer

;; The second.
TableBuffer2 = At::TableBuffer2

;; The first of the two for the files.
FileBuffer = At::FileBuffer

;; The second.
FileBuffer2 = At::FileBuffer2

;; Counts GEMDOS's calls: a byte.
CallCount = At::CallCount

;; The address of the bytes of <TableSector>: a long.
TableSectorBytes = At::TableSectorBytes

;; The directories that are some program's current one: 40 longs. Number 0 isn't used.
Directories = At::Directories

;; <AskGemdos>'s place, for an error in the call.
CallReturnPoint = At::CallReturnPoint

;; How many programs have each of <Directories>: bytes.
DirectoryUses = At::DirectoryUses

;; The disks that have been used, by the drives' numbers: 16 longs.
Disks = At::Disks

;; The drives that are in <Disks>, as bits: a word.
UsedDrives = At::UsedDrives

;; All the milliseconds that <CountTime> has had: a long.
TickedLong = At::TickedLong

;; The drive of <LastError>: a word.
ErrorDrive = At::ErrorDrive

;; The base page that stands for the system itself.
FirstProgram = At::FirstProgram

;; Where in <TypedKeys> each device's next character is: longs.
TypedStarts = At::TypedStarts

;; The date: the day in the low five bits, then four for the month and seven for the years since 1980. A word.
CurrentDate = At::CurrentDate

;; The first of the two buffers for the tables and the root directories.
TableBuffers = At::TableBuffers

;; The second.
TableBuffers2 = At::TableBuffers2

;; The first of the two buffers for the files.
FileBuffers = At::FileBuffers

;; The second.
FileBuffers2 = At::FileBuffers2

;; Where in <TypedKeys> each device's next character goes: longs.
TypedEnds = At::TypedEnds

;; The start of the memory for programs.
SystemEnd = At::SystemEnd

;; The routine that takes the next character for the text screen, and so what the characters before it mean: a long. It
;; is one of <TakeAnyCharacter>, <TakeEscape>, <TakeRow>, <TakeColumn>, <TakeTextColor> and <TakeBackColor>.
;; Also: con_state (COMPENDIUM92)
ConsoleState = $04A8

;; The row of an ESC Y whose column is still to come: a word.
;; Also: save_row (COMPENDIUM92)
AskedRow = $04AC

; The VDI's room for drawing, which the text's effects, the polygons' edges and the contour fill share.

;; The columns where a polygon's edges cross the line in hand: words.
RowCrossings = VDI_MEMORY + $181C

;; 0 when a contour fill ends where the color <FillLimit> is, and 1 when it covers only what has that color: a word.
FillsOneColor = VDI_MEMORY + $181C

;; The color that ends a contour fill, or that it covers: a word.
FillLimit = VDI_MEMORY + $181E

;; The contour fill's queue: the number of its first word in <FillQueue>, always 0. A word.
FillFirst = VDI_MEMORY + $1820

;; The number of the first word after the queue's last piece: a word.
FillEnd = VDI_MEMORY + $1822

;; The number of the next piece to look at: a word.
FillNext = VDI_MEMORY + $1824

;; The number of the piece in hand while the queue is searched: a word.
FillSlot = VDI_MEMORY + $1826

;; The number of the first free place in the queue, or -1: a word.
FillFree = VDI_MEMORY + $1828

;; The line of the piece in hand, with <COMES_FROM_ABOVE> as its bit 15: a word.
FillLine = VDI_MEMORY + $182A

;; The first column of the piece in hand: a word.
FillLeft = VDI_MEMORY + $182C

;; The last column of the piece in hand: a word.
FillRight = VDI_MEMORY + $182E

;; The first column of the piece found on the next line: a word.
NextLeft = VDI_MEMORY + $1830

;; The last column of the piece found on the next line: a word.
NextRight = VDI_MEMORY + $1832

;; The first column of the piece looked for: a word.
SeekLeft = VDI_MEMORY + $1834

;; The last column of the piece looked for: a word.
SeekRight = VDI_MEMORY + $1836

;; What leads from <FillLine> to the next line, 1 or -1: a word.
FillStep = VDI_MEMORY + $1838

;; Not 0 when the contour fill is to end: a word.
FillStops = VDI_MEMORY + $183A

;; Not 0 when the piece found on the next line is still to fill: a word.
NextIsNew = VDI_MEMORY + $183C

;; The line of the pieces at the left, as <FillLine>: a word.
LeftLine = VDI_MEMORY + $183E

;; <FillStep> for the pieces at the left: a word.
LeftStep = VDI_MEMORY + $1840

;; <NextIsNew> for the pieces at the left: a word.
LeftIsNew = VDI_MEMORY + $1842

;; <NextWasQueued> for the pieces at the left: a word.
LeftWasQueued = VDI_MEMORY + $1844

;; 1 when the piece found was in the queue already, and has been filled and taken out: a word.
NextWasQueued = VDI_MEMORY + $1846

;; Where the text's place is across it, <TextAlign>: a word.
TextAlignX = VDI_MEMORY + $1844

;; Which of the text's lines its place is on, 0 to 5: a word.
TextAlignY = VDI_MEMORY + $1846

;; The contour fill's queue: three words for each piece, <FillLine>, <FillLeft> and <FillRight>, or -1 as the first for
;; a free place.
FillQueue = VDI_MEMORY + $1848

;; The first column of the queue's first piece: a word.
FillQueueLeft = VDI_MEMORY + $184A

;; The last column of the queue's first piece: a word.
FillQueueRight = VDI_MEMORY + $184C

;; What each blank of justified text is wider by, across the screen: a word.
SpaceX = VDI_MEMORY + $184C

;; The same down the screen: a word.
SpaceY = VDI_MEMORY + $184E

;; The number of blanks that get a pixel more: a word.
SpaceRest = VDI_MEMORY + $1850

;; That pixel's step across the screen: a word.
SpaceRestX = VDI_MEMORY + $1852

;; That pixel's step down the screen: a word.
SpaceRestY = VDI_MEMORY + $1854

;; What each character of justified text is wider by, across the screen: a word.
LetterX = VDI_MEMORY + $1856

;; The same down the screen: a word.
LetterY = VDI_MEMORY + $1858

;; The number of characters that get a pixel more: a word.
LetterRest = VDI_MEMORY + $185A

;; That pixel's step across the screen: a word.
LetterRestX = VDI_MEMORY + $185C

;; That pixel's step down the screen: a word.
LetterRestY = VDI_MEMORY + $185E

;; What <VdiTrap> returns in D0: 0, or 1 after a call that has set it because its answer of points has sizes in it. Not
;; all such calls do. It lies in <FillQueue> and behind <RowCrossings>: after a contour fill with five pieces or more in
;; the queue, <VdiTrap> returns what is left of them, as a rule $FFFF, and after a polygon with more than 34 crossings
;; on a line, a column. A word.
AnswersSizes = VDI_MEMORY + $1860

;; The VDI's own room for text with effects: two buffers, the second <SecondTextRoom> bytes on.
TextRoom = VDI_MEMORY + $1908

;; A copy of the call's points: two words each, up to <MOST_POINTS> points, or 128 in TOS 1.00. The call works on the
;; copy.
CallPoints = VDI_MEMORY + $1B1C

;; The length of the text in pixels: a word.
TextLength = At::TextLength

;; The lines that the text needs, with its effects: a word.
TextLines = At::TextLines

; The VDI: arcs, wide lines and polygons.

;; The angle in hand, in tenths of a degree: a word.
ArcAngle = VDI_MEMORY + $274E

;; The angle at which the arc starts: a word.
ArcStart = VDI_MEMORY + $2750

;; The angle from the arc's start to its end: a word.
ArcSpan = VDI_MEMORY + $2756

;; The angle at which the arc ends: a word.
ArcEnd = VDI_MEMORY + $275E

;; How many of a polygon's edges cross the line in hand: a word.
Crossings = VDI_MEMORY + $2760

;; The polygon's last line: a word.
PolygonBottom = VDI_MEMORY + $2762

;; The polygon's first line: a word.
PolygonTop = VDI_MEMORY + $2764

;; The number of straight pieces to draw the arc with: a word.
ArcSteps = VDI_MEMORY + $2766

;; <Workstation::LINE_START>, kept by <KeepFillSettings>: a word.
KeptLineStart = VDI_MEMORY + $276A

;; <Workstation::LINE_END>, kept by <KeepFillSettings>: a word.
KeptLineEnd = VDI_MEMORY + $276C

;; <Workstation::FILL_COLOR>, kept by <KeepFillSettings>: a word.
KeptFillColor = VDI_MEMORY + $276E

;; <Workstation::OUTLINES_FILLS>, kept by <KeepFillSettings>: a word.
KeptOutlines = VDI_MEMORY + $2770

;; A copy of <ArcStart>: a word.
ArcFirst = VDI_MEMORY + $2778

;; The column of the arc's center: a word.
CenterX = VDI_MEMORY + $277A

;; The arc's radius across the screen: a word.
RadiusX = VDI_MEMORY + $277C

;; The line of the arc's center: a word.
CenterY = VDI_MEMORY + $2780

;; The arc's radius down the screen: a word.
RadiusY = VDI_MEMORY + $2782

; The VDI: the line-A variables. The word $A000 returns the address of <ScreenPlanes>, and the documents count from it.

;; The font in use: a long.
;; Also: CUR_FONT (SALAD87)
CurrentFont = VDI_MEMORY + $2752

;; The column of the pointer's hot spot in its form: a word.
;; Also: M_POS_HX (SALAD87)
PointerHotX = VDI_MEMORY + $2784

;; The line of the pointer's hot spot in its form: a word.
;; Also: M_POS_HY (SALAD87)
PointerHotY = VDI_MEMORY + $2786

;; How the pointer is drawn: 1 for a form with a mask, or -1 to invert what is under it. A word.
;; Also: M_PLANES (SALAD87)
PointerMode = VDI_MEMORY + $2788

;; The color of the pointer's mask: a word.
;; Also: M_CDB_BG (SALAD87)
PointerBackColor = VDI_MEMORY + $278A

;; The color of the pointer's form: a word.
;; Also: M_CDB_FG (SALAD87)
PointerFrontColor = VDI_MEMORY + $278C

;; The pointer's mask and form: for each of its 16 lines a word of the mask, and then a word of the form.
;; Also: MASK_FORM (SALAD87)
PointerForm = VDI_MEMORY + $278E

;; What `vq_extnd` answers about the screen: 45 words.
;; Also: INQ_TAB (SALAD87)
DeviceDetails = VDI_MEMORY + $27CE

;; The number of colors for the background: a word.
DeviceBackgrounds = VDI_MEMORY + $27D0

;; The effects of text that there are, <TextEffect>: a word.
DeviceEffects = VDI_MEMORY + $27D2

;; The number of planes: a word.
DevicePlanes = VDI_MEMORY + $27D6

;; 1 when the colors go through a palette, or 0: a word.
DeviceHasPalette = VDI_MEMORY + $27D8

;; The most points of a call: a word.
DeviceMostPoints = VDI_MEMORY + $27EA

;; Whether drawing keeps to a rectangle: a word.
DeviceClips = VDI_MEMORY + $27F4

;; What `v_opnwk` answers about the screen: 45 words. The first is the number of its last column.
;; Also: DEV_TAB (SALAD87)
DeviceTable = VDI_MEMORY + $2828

;; The number of the screen's last line, <DeviceTable>'s second word.
LastLine = VDI_MEMORY + $282A

;; The width of a pixel in thousandths of a millimeter: a word.
PixelWidth = VDI_MEMORY + $282E

;; The height of a pixel in thousandths of a millimeter: a word.
PixelHeight = VDI_MEMORY + $2830

;; The number of sizes of text: a word.
DeviceTextSizes = VDI_MEMORY + $2832

;; The number of typefaces, of this workstation once a call has started: a word.
DeviceFaces = VDI_MEMORY + $283C

;; The number of colors: a word.
DeviceColors = VDI_MEMORY + $2842

;; 1 for a screen in color, or 0: a word.
DeviceHasColor = VDI_MEMORY + $286E

;; The number of colors to choose from, or 0 for more than 32767: a word.
DeviceShades = VDI_MEMORY + $2876

;; The column of the pointer's hot spot on the screen: a word.
;; Also: GCURX (SALAD87)
PointerX = VDI_MEMORY + $2882

;; The line of the pointer's hot spot on the screen: a word.
;; Also: GCURY (SALAD87)
PointerY = VDI_MEMORY + $2884

;; How often the pointer has been hidden without being shown again: a word.
;; Also: M_HID_CT (SALAD87)
PointerHides = VDI_MEMORY + $2886

;; The mouse's buttons that are down: bit 0 for the left one, and bit 1 for the right one. A word.
;; Also: MOUSE_BT (SALAD87)
PointerButtons = VDI_MEMORY + $2888

;; The red, green and blue that a program asked for, for each of the 16 colors: 48 words.
;; Also: REQ_COL (SALAD87)
RequestedColors = VDI_MEMORY + $288A

;; The sizes of text, lines and markers: 15 words, of which `v_opnwk` answers the first 12.
;; Also: SIZ_TAB (SALAD87)
DeviceSizes = VDI_MEMORY + $28EA

;; The height of the lowest character: a word.
LowestCharacter = VDI_MEMORY + $28EC

;; The width of the widest character: a word.
WidestCharacter = VDI_MEMORY + $28EE

;; The height of the highest character: a word.
HighestCharacter = VDI_MEMORY + $28F0

;; The width of the thinnest line: a word.
ThinnestLine = VDI_MEMORY + $28F2

;; The width of the thickest line: a word.
ThickestLine = VDI_MEMORY + $28F6

;; The width of the smallest marker: a word.
NarrowestMarker = VDI_MEMORY + $28FA

;; The height of the smallest marker: a word.
LowestMarker = VDI_MEMORY + $28FC

;; The height of the largest marker: a word.
HighestMarker = VDI_MEMORY + $2900

;; The key or button of the call for input: a word.
InputCharacter = VDI_MEMORY + $2908

;; How the choice device answers, <InputMode>: a word.
ChoiceMode = VDI_MEMORY + $290A

;; The workstation of the call: a long.
;; Also: CUR_WORK (SALAD87)
CurrentWorkstation = VDI_MEMORY + $290C

;; The font that a new workstation starts with: a long.
;; Also: DEF_FONT (SALAD87)
DefaultFont = VDI_MEMORY + $2910

;; The first fonts of the lists to look through: longs, up to one of 0.
;; Also: FONT_RING (SALAD87)
FontLists = VDI_MEMORY + $2914

;; <FontLists>'s second: the fonts whose headers were copied to memory.
MiddleFonts = VDI_MEMORY + $2918

;; <FontLists>'s third: the fonts that the workstation has loaded.
LoadedFonts = VDI_MEMORY + $291C

;; <FontLists>'s fourth, 0.
FontListsEnd = VDI_MEMORY + $2920

;; The number of typefaces in the lists, without loaded ones: a word.
;; Also: FONT_COUNT (SALAD87)
FontCount = VDI_MEMORY + $2924

;; The width of the lines that <RoundHalves> is for, or -1: a word.
RoundWidth = VDI_MEMORY + $2926

;; How the locator answers, <InputMode>: a word.
LocatorMode = VDI_MEMORY + $2928

;; The words in <RoundHalves>: a word.
RoundLines = VDI_MEMORY + $292A

;; For each line from the middle of a wide line's round end, half its width: words.
RoundHalves = VDI_MEMORY + $292C

;; How the keyboard answers, <InputMode>: a word.
StringMode = VDI_MEMORY + $297C

;; How the valuator answers, <InputMode>: a word.
ValuatorMode = VDI_MEMORY + $297E

;; The mouse's buttons: the left one in bit 0 and the right one in bit 1. Bit 5 is set when it has moved, bit 6 when the
;; left button has changed, and bit 7 when the right one has: a byte.
;; Also: CUR_MS_STAT (SALAD87)
MouseState = VDI_MEMORY + $2980

;; How often the text cursor has been hidden without being shown again: a word.
;; Also: V_HID_CNT (SALAD87)
CursorHides = VDI_MEMORY + $2982

;; The column where the next vertical blanking draws the pointer: a word.
;; Also: CUR_X (SALAD87)
NewPointerX = VDI_MEMORY + $2984

;; The line where the next vertical blanking draws the pointer: a word.
;; Also: CUR_Y (SALAD87)
NewPointerY = VDI_MEMORY + $2986

;; Not 0 when the next vertical blanking is to draw the pointer in its new place: a byte.
;; Also: CUR_FLAG (SALAD87)
PointerMoved = VDI_MEMORY + $2988

;; Not 0 while the vertical blanking isn't to draw the pointer, as while its form changes: a byte.
;; Also: MOUSE_FLAG (SALAD87)
PointerIsBusy = VDI_MEMORY + $2989

;; <CallGemdosFromC>'s return address: a long.
VdiReturn = VDI_MEMORY + $298A

;; The text cursor's column that ESC j keeps: a word.
;; Also: V_SAV_XY (SALAD87)
SavedColumn = VDI_MEMORY + $298E

;; The text cursor's row that ESC j keeps: a word.
SavedRow = VDI_MEMORY + $2990

;; The number of lines that were saved from under the pointer: a word.
;; Also: SAVE_LEN (SALAD87)
PointerSaveLines = VDI_MEMORY + $2992

;; The address on the screen of what was saved from under the pointer: a long.
;; Also: SAVE_ADDR (SALAD87)
PointerSavePlace = VDI_MEMORY + $2994

;; What <PointerSave> holds (<POINTER_IS_SAVED>, <POINTER_IS_WIDE>): bits of a byte.
;; Also: SAVE_STAT (SALAD87)
PointerSaveState = VDI_MEMORY + $2998

;; The piece of the screen that is under the pointer: room for four planes of 16 longs.
;; Also: SAVE_AREA (SALAD87)
PointerSave = VDI_MEMORY + $299A

;; A program's routine for each tick of the timer, which <VdiTimer> calls: a long.
;; Also: USER_TIM (SALAD87)
UserTimer = VDI_MEMORY + $2A9A

;; The timer's routine from before, to which <VdiTimer> goes on: a long.
;; Also: NEXT_TIM (SALAD87)
NextTimer = VDI_MEMORY + $2A9E

;; A program's routine for a change of the mouse's buttons: a long.
;; Also: USER_BUT (SALAD87)
UserButton = VDI_MEMORY + $2AA2

;; A program's routine that draws the pointer: a long.
;; Also: USER_CUR (SALAD87)
UserPointer = VDI_MEMORY + $2AA6

;; A program's routine for a movement of the mouse: a long.
;; Also: USER_MOT (SALAD87)
UserMotion = VDI_MEMORY + $2AAA

;; The lines of a character on the text screen: a word.
;; Also: V_CEL_HT (SALAD87)
CellHeight = VDI_MEMORY + $2AAE

;; The number of the text screen's last column: a word.
;; Also: V_CEL_MX (SALAD87)
LastColumn = VDI_MEMORY + $2AB0

;; The number of the text screen's last row: a word.
;; Also: V_CEL_MY (SALAD87)
LastRow = VDI_MEMORY + $2AB2

;; The bytes from a row of text to the next: a word.
;; Also: V_CEL_WR (SALAD87)
RowBytes = VDI_MEMORY + $2AB4

;; The color of the text screen's background: a word.
;; Also: V_COL_BG (SALAD87)
TextBackColor = VDI_MEMORY + $2AB6

;; The color of the text screen's characters: a word.
;; Also: V_COL_FG (SALAD87)
TextColor = VDI_MEMORY + $2AB8

;; The text cursor's address on the screen: a long.
;; Also: V_CUR_AD (SALAD87)
CursorPlace = VDI_MEMORY + $2ABA

;; The bytes from the screen's start to the text screen's first row: a word.
;; Also: V_CUR_OF (SALAD87)
TextOffset = VDI_MEMORY + $2ABE

;; The text cursor's column: a word.
;; Also: V_CUR_XY (SALAD87)
CursorColumn = VDI_MEMORY + $2AC0

;; The text cursor's row: a word.
CursorRow = VDI_MEMORY + $2AC2

;; The vertical blankings between two changes of the blinking text cursor: a byte.
;; Also: V_PERIOD (SALAD87)
BlinkPeriod = VDI_MEMORY + $2AC4

;; The vertical blankings until the next change of the text cursor: a byte.
;; Also: V_CUR_CT (SALAD87)
BlinkCount = VDI_MEMORY + $2AC5

;; The address of the pictures of the text screen's characters: a long.
;; Also: V_FNT_AD (SALAD87)
TextFontData = VDI_MEMORY + $2AC6

;; The last character that the text screen's font has: a word.
;; Also: V_FNT_ND (SALAD87)
TextFontLast = VDI_MEMORY + $2ACA

;; The first character that the text screen's font has: a word.
;; Also: V_FNT_ST (SALAD87)
TextFontFirst = VDI_MEMORY + $2ACC

;; The bytes across the pictures of the text screen's font: a word.
;; Also: V_FNT_WD (SALAD87)
TextFontWidth = VDI_MEMORY + $2ACE

;; The pixels across the screen: a word.
;; Also: V_REZ_HZ (SALAD87)
ScreenWidth = VDI_MEMORY + $2AD0

;; The address of the table that has the place of each character in the text screen's font: a long.
;; Also: V_OFF_AD (SALAD87)
TextFontPlaces = VDI_MEMORY + $2AD2

;; The state of the text screen (<TextFlag>): a byte.
TextFlags = VDI_MEMORY + $2AD6

;; What `Cursconf`'s function 6 sets, and what <BlinkCount> starts from after a character is written, when it isn't 0: a
;; byte.
CursorDelay = VDI_MEMORY + $2AD7

;; The lines of the screen: a word.
;; Also: V_REZ_VT (SALAD87)
ScreenHeight = VDI_MEMORY + $2AD8

;; The bytes from a line of the screen to the next: a word.
;; Also: BYTES_LIN (SALAD87)
LineBytes = VDI_MEMORY + $2ADA

;; The screen's planes: a word.
;; Also: PLANES (SALAD87)
ScreenPlanes = VDI_MEMORY + $2ADC

;; The bytes across the screen, for drawing: a word.
;; Also: WIDTH (SALAD87)
FormBytes = VDI_MEMORY + $2ADE

;; The call's control array: a long.
;; Also: CONTRL (SALAD87)
CallControl = VDI_MEMORY + $2AE0

;; The call's input of words: a long.
;; Also: INTIN (SALAD87)
IntegerInput = VDI_MEMORY + $2AE4

;; The call's input of points: a long.
;; Also: PTSIN (SALAD87)
PointInput = VDI_MEMORY + $2AE8

;; Where the call's answer of words goes: a long.
;; Also: INTOUT (SALAD87)
IntegerOutput = VDI_MEMORY + $2AEC

;; Where the call's answer of points goes: a long.
;; Also: PTSOUT (SALAD87)
PointOutput = VDI_MEMORY + $2AF0

;; Not 0 when the color to draw in has its bit of plane 0 set: a word.
;; Also: COLBIT0 (SALAD87)
ColorBit0 = VDI_MEMORY + $2AF4

;; The same for plane 1.
;; Also: COLBIT1 (SALAD87)
ColorBit1 = VDI_MEMORY + $2AF6

;; The same for plane 2.
;; Also: COLBIT2 (SALAD87)
ColorBit2 = VDI_MEMORY + $2AF8

;; The same for plane 3.
;; Also: COLBIT3 (SALAD87)
ColorBit3 = VDI_MEMORY + $2AFA

;; 0 for a line that another follows from its last pixel, and not 0 otherwise. Drawn with exclusive or, a line with 0
;; leaves that pixel out, which the next would invert back. A word.
;; Also: LSTLIN (SALAD87)
IsLastLine = VDI_MEMORY + $2AFC

;; The pattern to draw a line with: a word.
;; Also: LNMASK (SALAD87)
LineMask = VDI_MEMORY + $2AFE

;; How to draw, <WriteModes>: a word.
;; Also: WMODE (SALAD87)
WriteMode = VDI_MEMORY + $2B00

;; A drawing's first column: a word.
X1 = VDI_MEMORY + $2B02

;; A drawing's first line: a word.
Y1 = VDI_MEMORY + $2B04

;; A drawing's last column: a word.
X2 = VDI_MEMORY + $2B06

;; A drawing's last line: a word.
Y2 = VDI_MEMORY + $2B08

;; The address of the pattern to fill with: a long.
;; Also: PATPTR (SALAD87)
PatternPlace = VDI_MEMORY + $2B0A

;; The bits of a line's number that count in the pattern: a word.
;; Also: PATMSK (SALAD87)
PatternMask = VDI_MEMORY + $2B0E

;; Not 0 when the pattern has words for each of the planes: a word.
;; Also: MFILL (SALAD87)
PatternPlanes = VDI_MEMORY + $2B10

;; Not 0 when drawing keeps to the rectangle that follows: a word.
;; Also: CLIP (SALAD87)
Clips = VDI_MEMORY + $2B12

;; The first column to draw in: a word.
;; Also: XMINCL (SALAD87)
ClipLeft = VDI_MEMORY + $2B14

;; The first line to draw in: a word.
;; Also: YMINCL (SALAD87)
ClipTop = VDI_MEMORY + $2B16

;; The last column to draw in: a word.
;; Also: XMAXCL (SALAD87)
ClipRight = VDI_MEMORY + $2B18

;; The last line to draw in: a word.
;; Also: YMAXCL (SALAD87)
ClipBottom = VDI_MEMORY + $2B1A

;; The fractions that add up while text is scaled: a word. The VDI's own text starts with $7FFF, and programs are told
;; to start with $8000.
;; Also: XDDA (SALAD87)
ScaleSum = VDI_MEMORY + $2B1C

;; What each pixel of scaled text adds to <ScaleSum>: a word.
;; Also: DDAINC (SALAD87)
ScaleStep = VDI_MEMORY + $2B1E

;; Not 0 when text is made larger, 0 when it is made smaller: a word.
;; Also: SCALDIR (SALAD87)
ScalesUp = VDI_MEMORY + $2B20

;; Not 0 when all characters of the font are equally wide: a word.
;; Also: MONO (SALAD87)
IsMonospaced = VDI_MEMORY + $2B22

;; The column of the character in the font's picture: a word.
;; Also: SOURCEX (SALAD87)
SourceX = VDI_MEMORY + $2B24

;; The line of the character in the font's picture: a word.
;; Also: SOURCEY (SALAD87)
SourceY = VDI_MEMORY + $2B26

;; The column of the character on the screen: a word.
;; Also: DESTX (SALAD87)
TextX = VDI_MEMORY + $2B28

;; The line of the character on the screen: a word.
;; Also: DESTY (SALAD87)
TextY = VDI_MEMORY + $2B2A

;; The width of the character: a word.
;; Also: DELX (SALAD87)
TextWidth = VDI_MEMORY + $2B2C

;; The height of the character: a word.
;; Also: DELY (SALAD87)
TextHeight = VDI_MEMORY + $2B2E

;; The address of the font's picture: a long.
;; Also: FBASE (SALAD87)
FontData = VDI_MEMORY + $2B30

;; The bytes across the font's picture: a word.
;; Also: FWIDTH (SALAD87)
FontBytes = VDI_MEMORY + $2B34

;; The effects of the text, <TextEffect>: a word.
;; Also: STYLE (SALAD87)
TextEffects = VDI_MEMORY + $2B36

;; The pattern that light text is thinned with: a word.
;; Also: LITEMASK (SALAD87)
LightMask = VDI_MEMORY + $2B38

;; The pattern whose bits say on which lines slanted text moves by a pixel: a word.
;; Also: SKEWMASK (SALAD87)
SkewMask = VDI_MEMORY + $2B3A

;; The pixels that thick text is wider: a word.
;; Also: WEIGHT (SALAD87)
ThickPixels = VDI_MEMORY + $2B3C

;; What slanted text needs to the right, above its base line: a word.
;; Also: ROFF (SALAD87)
SkewRight = VDI_MEMORY + $2B3E

;; What slanted text needs to the left, below its base line: a word.
;; Also: LOFF (SALAD87)
SkewLeft = VDI_MEMORY + $2B40

;; Not 0 when text is scaled: a word.
;; Also: SCALE (SALAD87)
Scales = VDI_MEMORY + $2B42

;; The angle that text is turned by, in tenths of a degree: 0, 900, 1800, 2700, or by a fault of <SetTextAngle> 3600. A
;; word.
;; Also: CHUP (SALAD87)
TextAngle = VDI_MEMORY + $2B44

;; The color of the text: a word.
;; Also: TEXTFG (SALAD87)
TextFront = VDI_MEMORY + $2B46

;; The address of two buffers in which text gets its effects: a long.
;; Also: SCRTCHP (SALAD87)
EffectBuffer = VDI_MEMORY + $2B48

;; The bytes from <EffectBuffer>'s address to the second buffer: a word.
;; Also: SCRPT2 (SALAD87)
EffectBuffer2 = VDI_MEMORY + $2B4C

;; The color of the text's background: a word.
;; Also: TEXTBG (SALAD87)
TextBack = VDI_MEMORY + $2B4E

;; Not 0 when `Copy raster form` is to turn a form of one plane into colors: a word.
;; Also: COPYTRAN (SALAD87)
CopiesTransparent = VDI_MEMORY + $2B50

;; The routine that a contour fill calls now and then, when it comes to its queue's end, and that ends the fill with an
;; answer that isn't 0: a long.
;; Also: SEEDABORT (SALAD87)
FillAbort = VDI_MEMORY + $2B52

.if TOS_VERSION >= $102
;; The ten routines that depend on the blitter, which `SetBlitterUse` chooses: the one that draws a character of the
;; text screen. Longs.
DrawCharacterRoutine = VDI_MEMORY + $2B56

;; The routine that moves the text screen's rows up.
ScrollUpRoutine = VDI_MEMORY + $2B5A

;; The routine that moves the text screen's rows down.
ScrollDownRoutine = VDI_MEMORY + $2B5E

;; The routine that clears a rectangle of the text screen.
ClearCellsRoutine = VDI_MEMORY + $2B62

;; The routine that copies a rectangle of pixels.
CopyFormRoutine = VDI_MEMORY + $2B66

;; The routine that draws a text whose characters start at a byte.
DrawFastTextRoutine = VDI_MEMORY + $2B6A

;; The routine that fills a rectangle.
DrawRectangleRoutine = VDI_MEMORY + $2B6E

;; The routine that draws a vertical line.
DrawLineRoutine = VDI_MEMORY + $2B72

;; The routine that draws a horizontal line.
DrawRowRoutine = VDI_MEMORY + $2B76

;; The routine that draws a character of the VDI's text.
DrawTextRoutine = VDI_MEMORY + $2B7A

;; The address of `WithBlitter`: a long.
BlitterRoutines = VDI_MEMORY + $2B7E

;; The address of `WithoutBlitter`: a long.
PlainRoutines = VDI_MEMORY + $2B82

;; Bit 0 is set when the blitter is in use: a word.
UsesBlitter = VDI_MEMORY + $2B86
.endif

;; The screen's workstation, which the others follow.
FirstWorkstation = At::FirstWorkstation

;; A copy of <Font8x8>'s header.
MiddleFont = At::MiddleFont

;; A copy of <Font8x16>'s header.
LargeFont = At::LargeFont

; The AES: calls and interrupts.

;; The return address of <AskGemdos>: a long.
GemdosReturn = At::GemdosReturn

.if TOS_VERSION >= $106
;; A0 while <GiveWay> keeps the registers: a long.
SwitchA0 = At::SwitchA0
.endif

;; The status register while the dispatcher changes from one process to another: a word.
SwitchStatus = At::SwitchStatus

;; The status register while <LockInterrupts> keeps the interrupts out: a word.
GemStatus = At::GemStatus

;; The status register while <PushStart> keeps the interrupts out: a word.
SwitchStatus2 = At::SwitchStatus2

;; Where the stack of the dispatcher starts, which goes down from here to <SwitchStatus2>.
DispatcherStack = At::DispatcherStack

;; The return address of a routine that adds a call's number to its caller's arguments: a long.
CallReturn = At::CallReturn

;; The return address of `TrapGemdos`: a long.
GemdosReturn2 = At::GemdosReturn2

;; GEMDOS's routine for critical errors from before the AES: a long.
OldErrorRoutine = At::OldErrorRoutine

;; <ProcessContext::STACK> while <ShowCriticalError> runs: a long.
StackBeforeError = At::StackBeforeError

;; The vector of the trap 2 from before the AES, which is the VDI's: a long.
OldGemTrap = At::OldGemTrap

;; <ProcessContext::STACK> while a program runs: a long.
StackBeforeProgram = At::StackBeforeProgram

;; The stack pointer while `DrawListedFile` has its own: a long.
StackBeforeDrawing = At::StackBeforeDrawing

;; What the last <DivideNumbers> has left, or $80000000 after a division by 0: a long.
DivisionRemainder = At::DivisionRemainder

;; The stack pointer while <ShowCriticalError> has its own: a long.
StackBeforeAlert = At::StackBeforeAlert

;; Where the stack for critical errors starts, which goes down from here.
ErrorStack = At::ErrorStack

;; The routine that draws the mouse pointer while <PlayEvents> moves it, which is the VDI's: a long.
PointerRoutine = At::PointerRoutine

;; The address of the AES's routine for the timer's interrupt: a long.
TickRoutine = At::TickRoutine

;; The address of the routine that the timer's interrupt had before: a long.
OldTickRoutine = At::OldTickRoutine

;; The address of the assembly routine that draws a file's line of text in a window, by way of `DrawFileText`: a long.
FileTextDrawing = At::FileTextDrawing

;; The time between two of the timer's interrupts, in milliseconds: a word.
TickLength = At::TickLength

;; What the last GEMDOS call has returned, the low word: a word.
GemdosAnswer = At::GemdosAnswer

;; 1 when the last GEMDOS call returned something below 0, and otherwise 0: a word.
GemdosFailed = At::GemdosFailed

;; Where the stack for the VDI's calls starts. It goes down from here for 1024 bytes: a long.
CallStack = At::CallStack

; The AES: the start, and the programs that it runs.

;; The screen's resolution. Up to TOS 1.06 as the number of the VDI's device: 2 to 4 for the low to the high one. From
;; TOS 1.62 on 1 to 3 for them. At the first start it is 1. A word.
NextResolution = At::NextResolution

;; Not 0 when GEM ends to start again in another resolution: a word.
ChangesResolution = At::ChangesResolution

;; 1 when DESKTOP.INF can be read from the disk, and 0 after a start disk that couldn't be read: a word.
ReadsDesktopFile = At::ReadsDesktopFile

;; The path of the program that is started with the system, without its name.
StartFolder = At::StartFolder

;; Not 0 when a <GemMessageKind::STEP> of a held scroll arrow was sent and no program has taken a message since: a word.
StepIsSent = At::StepIsSent

;; Not 0 when the shell has a program to run, and 0 for the Desktop: a word.
RunsProgram = At::RunsProgram

;; Not 0 when the program to run is in the cartridge: a word.
FromCartridge = At::FromCartridge

;; The address of the environment that GEM was started with: a long.
GemEnvironment = At::GemEnvironment

;; 1 from the start until DESKTOP.INF has been read for the first time, for what is only read then: a word.
FirstStart = At::FirstStart

;; Not 0 when the program to run uses GEM: a word.
WantsGraphics = At::WantsGraphics

;; Not 0 while the screen is prepared for GEM: a word.
InGraphics = At::InGraphics

;; Not 0 when the program that is started with the system uses GEM: a word.
AutoStartsGem = At::AutoStartsGem

;; The path of the program that is started with the system, or an empty text.
AutoStartProgram = At::AutoStartProgram

;; The address of <GemMemory::PROGRAM>: a long.
ProgramPath = At::ProgramPath

;; The address of <GemMemory::COMMAND>: a long.
ProgramCommand = At::ProgramCommand

;; The address of <GemMemory::SEARCH_PATH>: a long.
SearchedPath = At::SearchedPath

;; The address of <GemMemory::ARRAYS>, the <GlobalArray> of the AES: a long.
GemGlobals = At::GemGlobals

; The AES: the processes and what they wait for.

;; The first <ProcessRecord> of those that have become ready, and that the dispatcher still has to put behind
;; <CurrentProcess>: a long.
ReadyList = At::ReadyList

;; The first <ProcessRecord> of those that wait: a long.
WaitingList = At::WaitingList

;; The <ProcessRecord> that runs: a long.
CurrentProcess = At::CurrentProcess

;; How many records of <GemMemory::PROCESSES> are in use, up to 3: a word.
ProcessCount = At::ProcessCount

;; Not 0 to keep other processes from running: a byte.
KeepsProcess = At::KeepsProcess

;; 1 while the calls of <GemMemory::CALLS> are run. Nothing reads it: a byte.
RunsPendingCalls = At::RunsPendingCalls

;; The <ProcessInput> of the process that runs: a long.
CurrentInput = At::CurrentInput

;; The <ProcessRecord> of the screen manager, which handles the menus and the windows' borders: a long.
ScreenManager = At::ScreenManager

;; The <ProcessRecord> that gets the keys: a long.
KeyboardOwner = At::KeyboardOwner

;; The <ProcessRecord> that gets the mouse's buttons: a long.
MouseOwner = At::MouseOwner

;; The mouse's buttons as they were at the last interrupt: a word.
ButtonsNow = At::ButtonsNow

;; The buttons whose clicks are counted: a word.
ClickedButtons = At::ClickedButtons

;; The interrupts that are left to click again: a word.
ClickTicks = At::ClickTicks

;; The clicks so far: a word.
ClickCount = At::ClickCount

;; The first <EventBlock> that isn't used: a long.
FreeEvents = At::FreeEvents

;; The first <EventBlock> of those that have happened and whose answer wasn't fetched yet: a long.
FinishedEvents = At::FinishedEvents

;; How far <EventBlock::NEXT> is from the record's start, as a link to the block before counts it: a long.
LinkDistance = At::LinkDistance

;; The first <EventBlock> that waits for a time: a long.
TimerEvents = At::TimerEvents

;; How many calls wait in <GemMemory::CALLS>: a word.
PendingCount = At::PendingCount

;; Where the next call goes: a word.
PendingIn = At::PendingIn

;; Where the next call to run is: a word.
PendingOut = At::PendingOut

;; What `wind_update` takes: the right to draw on the screen.
ScreenLock = At::ScreenLock

;; The address of <ScreenLock>: a long.
ScreenLockAddress = At::ScreenLockAddress

;; The number of the resource's text about a printer that doesn't answer, 18: a word.
PrintAlert = At::PrintAlert

;; The number of the resource's text about a call that the AES doesn't have, 26: a word.
BadCallAlert = At::BadCallAlert

;; Not 0 while `appl_trecord` records events: a word.
IsRecording = At::IsRecording

;; How many more events there is room for: a word.
RecordRoom = At::RecordRoom

;; Where the next event is recorded: a long.
RecordAddress = At::RecordAddress

; The AES: the screen.

;; The screen's width in pixels: a word.
GemScreenWidth = At::GemScreenWidth

;; The screen's height in pixels: a word.
GemScreenHeight = At::GemScreenHeight

;; The screen's planes: a word.
ScreenPlaneCount = At::ScreenPlaneCount

;; How many characters fit in a line of the screen: a word.
TextColumns = At::TextColumns

;; How many lines of text fit on the screen: a word.
TextRows = At::TextRows

;; The width of a character with the space around it: a word.
LetterWidth = At::LetterWidth

;; The height of a character with the space around it: a word.
LetterHeight = At::LetterHeight

;; The same for the small font: a word.
SmallLetterWidth = At::SmallLetterWidth

;; The same for the small font: a word.
SmallLetterHeight = At::SmallLetterHeight

;; The width of a window's boxes, so that they look square: a word.
BoxWidth = At::BoxWidth

;; The height of a menu bar and of a window's boxes, <LetterHeight> and 3: a word.
BoxHeight = At::BoxHeight

;; The width of a character without the space: a word.
LetterInkWidth = At::LetterInkWidth

;; How far a character's baseline is under its top: a word.
LetterBaseline = At::LetterBaseline

;; The width of a small character without the space: a word.
SmallInkWidth = At::SmallInkWidth

;; How far a small character's baseline is under its top: a word.
SmallBaseline = At::SmallBaseline

;; The whole screen.
ScreenArea = At::ScreenArea

;; The screen without the menu bar.
DesktopArea = At::DesktopArea

;; The menu bar.
MenuBarArea = At::MenuBarArea

;; A rectangle of nothing.
NoArea = At::NoArea

;; A box in the middle of the screen, where growing boxes start that have no other place.
CenterArea = At::CenterArea

;; The rectangle that drawing keeps to, its first column: a word.
ClipX = At::ClipX

;; Its first line: a word.
ClipY = At::ClipY

;; Its width, or 0 to draw everywhere: a word.
ClipWidth = At::ClipWidth

;; Its height, or 0 to draw everywhere: a word.
ClipHeight = At::ClipHeight

;; The color that the VDI draws lines in, or -1: a word.
LineColorNow = At::LineColorNow

;; The color that the VDI writes in, or -1: a word.
TextColorNow = At::TextColorNow

;; Set to -1 and not used: a word.
FillColorNow = At::FillColorNow

;; <WriteMode>'s number for the VDI, or -1: a word.
WriteModeNow = At::WriteModeNow

;; The font that the VDI writes in, 3 or 5, or -1: a word.
FontNow = At::FontNow

;; The kind of the VDI's fills, <FillKind>, or -1: a word.
FillKindNow = At::FillKindNow

;; The pattern of the VDI's fills, or -1: a word.
FillPatternNow = At::FillPatternNow

;; What is copied.
SourceForm = At::SourceForm

;; Where it is copied to.
TargetForm = At::TargetForm

;; The memory for what is under a menu or an alert.
MenuSave = At::MenuSave

;; The size of this memory: a long.
MenuSaveBytes = At::MenuSaveBytes

;; A copy of the icon that is drawn.
IconToDraw = At::IconToDraw

;; A copy of the <PictureDetails> of the picture that is drawn, or of one of the alerts' icons that is made ready at the
;; start.
GadgetPicture = At::GadgetPicture

;; The address of the tree <TITLE_TREE>, the line at the top with a program's name: a long.
TitleTree = At::TitleTree

;; The address of the mouse pointer's shape while something takes time, a bee: a long.
BusyShape = At::BusyShape

;; The address of the mouse pointer's normal shape, an arrow: a long.
ArrowShape = At::ArrowShape

;; The address of the resource's text that is the file selector's usual title: a long.
SelectorTitle = At::SelectorTitle

; The AES: the calls of the VDI.

;; The VDI's handle for the AES's workstation: a word.
VdiHandle = At::VdiHandle

;; The VDI calls' control array.
VdiControl = At::VdiControl

;; The VDI calls' input words.
VdiWords = At::VdiWords

;; The address of <VdiWords>: a long.
VdiWordsAddress = At::VdiWordsAddress

;; The VDI calls' points, two words for each.
VdiPoints = At::VdiPoints

;; The points that the VDI's calls answer with.
VdiAnsweredPoints = At::VdiAnsweredPoints

;; The first of the 57 words that the VDI tells about the opened workstation, the number of the screen's last column: a
;; word.
GemLastColumn = At::GemLastColumn

;; The number of the screen's last line: a word.
GemLastLine = At::GemLastLine

;; 0 when the device can scale pictures exactly, and otherwise 1: a word.
GemScaling = At::GemScaling

;; The width of a pixel in micrometers: a word.
GemPixelWidth = At::GemPixelWidth

;; The height of a pixel in micrometers: a word.
GemPixelHeight = At::GemPixelHeight

;; The number of the colors that can be shown at a time: a word.
ColorCount = At::ColorCount

;; The height of the smallest characters, for the small font: a word.
SmallFontHeight = At::SmallFontHeight

;; The height of the largest characters, and then of the normal font: a word.
NormalFontHeight = At::NormalFontHeight

; The Desktop.

;; The address of the memory that the Desktop works with: a long.
DesktopState = At::DesktopState

;; The Desktop's number as a program, from `appl_init`: a word.
DesktopId = At::DesktopId

;; The Desktop's <GlobalArray>.
DesktopGlobals = At::DesktopGlobals

;; The drives that have an icon on the desktop, from bit 15 for A down: a word. From TOS 2.05 on nothing sets it.
IconDrives = At::IconDrives

;; What <KeepDriveBits> gets second, always 0: a word.
NoDrives = At::NoDrives

;; The address of 512 bytes for a text that is being put together: a long.
DesktopBuffer = At::DesktopBuffer

;; The address of the four <DesktopWindow> records: a long.
DesktopWindows = At::DesktopWindows

;; How many folders deep the one in hand is, from the disk's root, which is 0; to copy or move, at its new place. It
;; also chooses among <DesktopData::SEARCHES>. In TOS 1.00 and 1.02 it is how many folders are in each other at most in
;; what the last search went through. A word.
FolderDepth = At::FolderDepth

;; How many of the Desktop's windows are open, and so the place in <WindowPlaces> of the next one: a word.
OpenedWindows = At::OpenedWindows

;; The places of the windows, a <Rectangle> for each of the four.
WindowPlaces = At::WindowPlaces

;; The path of the files that `WorkOnFiles` is given.
WorkSource = At::WorkSource

;; The path that they go to.
WorkTarget = At::WorkTarget

;; The name of the folder that is copied, as it is called at its new place.
FolderNow = At::FolderNow

;; The name of the folder that is copied, as it is called at its old place.
NameNow = At::NameNow

;; The path that files were copied to: 128 bytes.
RefreshedPath = At::RefreshedPath

;; Where <LeaveGem> reads messages that nobody looks at.
DiscardedMessages = At::DiscardedMessages

;; The keys Shift, Control and Alternate that are held, as bits: a word.
HeldKeys = At::HeldKeys

.if TOS_VERSION >= $104 && TOS_VERSION < $200
;; The vector of the vertical blanking while `StartRainbow` has it: a long.
SavedVerticalBlank = $0800

;; The vector of the keyboard's and the MIDI's interrupt in the same time: a long.
SavedKeyboardVector = $0804

;; The vector of timer B's interrupt in the same time: a long.
SavedTimerB = $0808

;; The palette's color 1 in the same time: a word.
SavedColor = $080C

;; How many lines of the emblem are still to be colored in this picture: a word.
RainbowLines = $080E

;; How many pictures it takes until the colors move: a word.
RainbowDelay = $0810

;; The offset in `RainbowColors` from which a picture's colors go down: its second line has the one before it, and its
;; first line what the picture before has left: a word.
RainbowStart = $0812

;; The offset of the next line's color in `RainbowColors`: a word.
RainbowColor = $0814
.endif

;; The interrupts of the timer since <TimerEvents> was last brought up to date: a long. It only counts while <TicksLeft>
;; isn't 0.
TicksPassed = At::TicksPassed

;; The interrupts until the first of <TimerEvents> has happened, or 0 when none waits: a long.
TicksLeft = At::TicksLeft

;; The interrupts of the timer since the start: a long.
TickCount = At::TickCount

;; The mouse pointer's place from the left, as the AES knows it: a word.
GemMouseX = At::GemMouseX

;; Its place from the top: a word.
GemMouseY = At::GemMouseY

;; The mouse's buttons, as the AES knows them, the left one in bit 0: a word.
GemButtons = At::GemButtons

;; How often they were clicked for that: a word.
GemClicks = At::GemClicks

;; <GemMouseX> at the last change of the buttons: a word.
MouseXBefore = At::MouseXBefore

;; <GemMouseY> at that time: a word.
MouseYBefore = At::MouseYBefore

;; <GemButtons> before that change: a word.
ButtonsBefore = At::ButtonsBefore

;; <GemClicks> before that change: a word.
ClicksBefore = At::ClicksBefore

;; How often the buttons have changed since a process was last told about the mouse: a word.
ButtonChanges = At::ButtonChanges

;; The buttons of the event that was taken last, for the process's answer: a word.
AnsweredButtons = At::AnsweredButtons

;; How many wait for more than one click. While there are none, a click isn't held back to see if another follows: a
;; word.
ClickWaiters = At::ClickWaiters

;; The base page of the accessory that uses the third of <GemMemory::PROCESSES>: a long.
FirstAccessory = At::FirstAccessory

;; How many accessories have a <ProcessRecord> in memory of their own: a word.
AccessoryCount = At::AccessoryCount

;; Their base pages: longs.
AccessoryPages = At::AccessoryPages

;; Their memory, which starts with the <ProcessRecord>: longs.
AccessoryRecords = At::AccessoryRecords

;; How many lines of the menu belong to accessories: a word.
AccessoryNameCount = At::AccessoryNameCount

;; The texts of these lines: longs.
AccessoryNames = At::AccessoryNames

;; The numbers of their processes: words.
AccessoryOwners = At::AccessoryOwners

;; The object of the first of these lines in the menu's tree: a word.
FirstAccessoryLine = At::FirstAccessoryLine

;; The message that the screen manager sends.
ManagerMessage = At::ManagerMessage

;; The number of the window on top, or -1: a word.
TopWindow = At::TopWindow

;; The address of <BorderObjects>: a long.
BorderTree = At::BorderTree

;; The tree of the window in hand, made for each anew (<WindowObject>).
BorderObjects = At::BorderObjects

;; The address of <WindowObjects>: a long.
WindowTree = At::WindowTree

;; The windows as a tree, the lowest one first. Its root is the desktop, which is window 0.
WindowObjects = At::WindowObjects

;; Not 0 to draw no windows and send no messages about them: a word.
StopsWindows = At::StopsWindows

;; 1 when the window that is to come to the top wasn't covered by others: a word.
WasUncovered = At::WasUncovered

;; The tree that the program wants to have behind the windows, or 0: a long.
OwnDesktop = At::OwnDesktop

;; The object of that tree that drawing starts with: a word.
OwnDesktopObject = At::OwnDesktopObject

;; The title of the window in <BorderObjects>.
TitleText = At::TitleText

;; Its information line.
InfoText = At::InfoText

;; The interrupts that a click has to be followed by another in: a word.
ClickTime = At::ClickTime

;; The number for that from `evnt_dclick`, 0 to 4: a word.
ClickSpeed = At::ClickSpeed

;; How many buttons' events the screen manager is to ignore, as <ShowMenuBar> has made them up: a word.
SkippedClicks = At::SkippedClicks

;; The tree of the menu, or 0 when there is none: a long.
MenuTree = At::MenuTree

;; Where the menu's titles are.
MenuTitlesArea = At::MenuTitlesArea

;; What the screen manager waits for with the mouse, as <EventKind::PLACE> has it: 0 for entering, a word, and then
;; <MenuArea>.
LeavesMenu = At::LeavesMenu

;; Where the mouse opens the menus.
MenuArea = At::MenuArea

;; The number of the process that has shown the menu. <ShowMenuBar> writes a long, whose low word has the number, but
;; <HandleMenuBar> reads the high word, which is 0.
MenuProcess = At::MenuProcess

;; The object that is the first menu's box, behind which its lines are: a word.
MenusObject = At::MenusObject

;; Where a click belongs to <AreaOwner>. In TOS 1.00 and 1.02 `TakeMouse` keeps the <MouseOwner> from before here, and
;; nothing reads it; their area is `MouseArea`.
OwnedArea = At::OwnedArea

;; The process that gets the clicks in <OwnedArea>: a long.
AreaOwner = At::AreaOwner

;; Not 0 while the mouse pointer is shown: a word.
MouseIsShown = At::MouseIsShown

;; <MouseIsShown> from before `TakePointer`: a word.
WasMouseShown = At::WasMouseShown

;; How often the mouse pointer was hidden without being shown again: a word.
MouseHides = At::MouseHides

;; <MouseHides> from before `TakePointer`: a word.
MouseHidesBefore = At::MouseHidesBefore

;; How many times <TakeMouse> was called without giving it back: a word.
DialogDepth = At::DialogDepth

;; <MenuTree> from before <TakeMouse>: a long.
MenuBefore = At::MenuBefore

;; <OwnedArea> from that time.
OwnedAreaBefore = At::OwnedAreaBefore

;; <MouseOwner> from that time, which nothing reads: a long.
MouseOwnerBefore = At::MouseOwnerBefore

;; <KeyboardOwner> from that time: a long.
KeyboardOwnerBefore = At::KeyboardOwnerBefore

;; The words that the VDI's calls answer with. The array goes on up to <VdiAnsweredPoints>.
VdiAnswerWords = At::VdiAnswerWords

;; The keys Shift, Control and Alternate that are held, as the VDI's function 128 tells them: a word.
ShiftKeysNow = At::ShiftKeysNow

;; Not 0 while <PlayEvents> moves the mouse: a word.
PlaysEvents = At::PlaysEvents

;; The VDI's routine for the mouse's movements from before <PlayEvents>: a long.
OldMoveRoutine = At::OldMoveRoutine

;; <GemMouseX> at the start of <PlayEvents>, which nothing reads: a word.
PlayStartX = At::PlayStartX

;; <GemMouseY> at that time, which nothing reads either: a word.
PlayStartY = At::PlayStartY

;; The first <VisiblePiece> that isn't used: a long.
FreePieces = At::FreePieces

;; The place of a window as a <VisiblePiece>, for which <FindPieces> has <CutPieces> cut the lower windows. Its first
;; long is only cleared.
CoveringPiece = At::CoveringPiece

;; The place in <CoveringPiece>: the window's rectangle with its shadow.
CoveringArea = At::CoveringArea

;; Not 0 while `KeepMouseShape` has the mouse pointer's shape: where it is in the VDI's memory, a long. The AES's
;; `graf_mouse` ends `TakePointer` for its change, and sets the first byte alone meanwhile, or from TOS 2.05 on the long
;; to 1, to know that it has to take the pointer again.
KeptMouseShape = At::KeptMouseShape

;; What the AES's `rsrc_gaddr` has found: a long.
FoundResource = At::FoundResource

;; The file selector's tree, <FileSelector>: a long.
SelectorTree = At::SelectorTree

;; Where the file selector is on the screen, with its frame.
SelectorArea = At::SelectorArea

;; The drive that the file selector shows, 0 for A: a word.
SelectorDrive = At::SelectorDrive

;; How many names there is memory for in <SelectorNames>: a long.
MostNames = At::MostNames

;; The address of the file selector's list: 16 bytes for each name, first a 7 for a folder and a space for a file, and
;; then the name as <SplitFileName> makes it: a long. Up to TOS 1.02 each takes only its own length, and
;; `SelectorPlaces` says where it is; the name is as `Fsfirst` gives it.
SelectorNames = At::SelectorNames

;; The address of the path that can be typed in, the text of <FileSelector::PATH>: a long.
SelectorPath = At::SelectorPath

;; The address of the pattern above the list, the text of <FileSelector::PATTERN>: a long.
SelectorPattern = At::SelectorPattern

;; The address of the name that was chosen, the text of <FileSelector::NAME>: a long.
SelectorName = At::SelectorName

;; The number of the name in the list's first line: a word.
FirstName = At::FirstName

;; The number of names in <SelectorNames>: a word.
NameCount = At::NameCount

;; The address of the last path that could be read: a long.
ShownPath = At::ShownPath

;; The end of the path from the last `\` on, 40 bytes.
PathEndText = At::PathEndText

;; The pattern to go on with in another folder, with a `\` before it, 40 bytes.
PatternWithSlash = At::PatternWithSlash

;; The address of the file selector's memory for paths, and then the place 128 bytes behind it, which nothing uses: a
;; long.
SelectorMemory = At::SelectorMemory

;; The address of what `Fsfirst` finds for the file selector: a long.
SelectorMatch = At::SelectorMatch

;; Not 0 until the file selector has read a folder for the first time, which leaves the name as the program has given
;; it: a word.
KeepsName = At::KeepsName

;; Not 0 while the screen is that for graphics, <SetScreenKind>: a word.
ShowsGraphics = At::ShowsGraphics

;; The VDI's routine for the mouse's buttons from before the AES's: a long.
OldButtonRoutine = At::OldButtonRoutine

;; The VDI's routine for the mouse's movements from before the AES's: a long.
OldMouseRoutine = At::OldMouseRoutine

;; What <VdiTrap> is given: the addresses of the arrays.
VdiArrays = At::VdiArrays

;; The shape that `KeepMouseShape` has kept: 37 words.
KeptShape = At::KeptShape

;; The program's stack pointer during <ButtonInterrupt> and <MoveInterrupt>: a long.
MouseStack = At::MouseStack

;; The program's stack pointer during <CountTick>: a long.
TimerStack = At::TimerStack

;; The cartridge's program to look at next, or 0: a long.
CartridgeProgram = At::CartridgeProgram

;; Where <FindFirstCartridge> and <FindNextCartridge> put what they find: a long.
CartridgeMatch = At::CartridgeMatch

;; A copy of the text object that is drawn or typed in.
FieldDetails = At::FieldDetails

;; The <GlobalArray> of the program whose resource is worked on: a long.
ResourceOwner = At::ResourceOwner

;; The address of that resource: a long.
ResourceNow = At::ResourceNow

;; The header of a resource file, to learn its size.
HeaderRoom = At::HeaderRoom

;; The message of <SendRedraw>.
RedrawMessage = At::RedrawMessage

;; How many pixels the bar of `DesktopDialog::FORMAT` gets longer for a track: a word.
BarStep = At::BarStep

;; The width of the whole bar: a word.
BarWidth = At::BarWidth

;; The path of the file that `RenewDisk` opens, `A:\\X` for drive A, or in TOS 2.06 `A:\X`.
RenewedPath = At::RenewedPath

;; The drive of `RenewDisk`: a word.
RenewedDrive = At::RenewedDrive

;; <hdv_bpb> from before `RenewDisk`: a long.
KeptParametersRoutine = At::KeptParametersRoutine

;; <hdv_mediach> from before `RenewDisk`: a long.
KeptMediaRoutine = At::KeptMediaRoutine

;; <hdv_rw> from before `RenewDisk`: a long.
KeptSectorsRoutine = At::KeptSectorsRoutine

;; The return address of <AskBios> during the call: a long.
AskBiosReturn = At::AskBiosReturn

;; The return address of <AskXbios> during the call: a long.
AskXbiosReturn = At::AskXbiosReturn

;; The end of the stack for <ButtonInterrupt> and <MoveInterrupt>.
MouseStackEnd = At::MouseStackEnd

;; The end of the stack for <CountTick>.
TimerStackEnd = At::TimerStackEnd

;; The address of the copy of the ROM's resources, or 0 without memory for it: a long.
ResourceMemory = At::ResourceMemory

;; Where the AES's resource ends, from the start of <RomResources>: a word.
AesResourceSize = At::AesResourceSize

;; The length of the text of the ROM's DESKTOP.INF: a word.
SettingsSize = At::SettingsSize

;; The size of the Desktop's resource: a word.
DesktopResourceSize = At::DesktopResourceSize

;; The address of the Desktop's resource: a long.
DesktopResource = At::DesktopResource

;; 1 when the AES's resource was prepared: a word. In TOS 1.00 and 1.02 it is 1 while the resource still has to be
;; prepared, then 0, and 2 when it also fits the screen.
IsAesResourceReady = At::IsAesResourceReady

;; 1 when the Desktop's resource was prepared: a word. In TOS 1.00 and 1.02 it is 1 while the resource still has to be
;; prepared, and then 0.
IsDesktopResourceReady = At::IsDesktopResourceReady

;; The address of the AES's resource: a long.
AesResource = At::AesResource

;; The address of the text of the ROM's DESKTOP.INF: a long.
RomSettings = At::RomSettings

;; The end of GEM's memory, where the free memory starts while GEM is there.
GemMemoryEnd = At::GemMemoryEnd
