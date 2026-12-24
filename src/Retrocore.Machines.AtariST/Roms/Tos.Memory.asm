; retrocore: style=strict
;; TOS 1.04: THE MEMORY
;;
;; TOS's own variables, by address. The variables that programs can rely on are in SystemVariables.asm. Tos.asm
;; describes the system as a whole.
;;

; The queue of the vertical blanking interrupt.

;; The room for the queue at <_vblqueue>: eight addresses of routines.
BlankQueue = $04CE

; The BIOS: the start, and a copy of the ROM's header.

;; The environment of the first program: `PATH=` and the start disk's root.
StartEnvironment = $0840

;; The end of the room for the registers that a BIOS call saves, which go down from here.
CallSavesEnd = $093A

;; A copy of the ROM's header, for <_sysbase>, with a jump to <Restart> before it.
HeaderCopy = $0940

;; <RunAutoFolder>'s return address: a long.
AutoReturn = $0980

;; The pattern of the programs in the AUTO folder, with its path: a long.
AutoPattern = $0984

;; Where the name starts in <AutoPattern>'s text: a long.
AutoName = $0988

;; What `Fsfirst` finds in the AUTO folder.
AutoMatch = $098C

;; The path of the AUTO folder's program to run: 32 bytes.
AutoPath = $09B8

; Printing the screen.

;; What Alt and Help have `Prtblk` print: the screen.
ScreenJob = $09D8

; The floppy drives.

;; How many more times to try: a word.
RetriesLeft = $09F6

;; Whether each drive's disk was write protected when <WatchDrives> last looked: two bytes, 0 or $FF.
ProtectedNow = $09F8

;; Whether each drive's disk was write protected at any time since the disk was last looked at: two bytes. Taking a disk
;; out covers the sensor for a moment, so a set byte may mean another disk.
ProtectedSince = $09FA

;; <_frclock> at each drive's last use: two longs.
LastUses = $09FC

;; Not zero while a drive's motor may run: a byte.
MotorOn = $0A04

;; Not zero once <WatchDrives> has deselected the drives: a word.
DrivesOff = $0A06

;; The drive of the call: a word.
FloppyDrive = $0A08

;; The track of the call: a word.
FloppyTrack = $0A0A

;; The next sector of the call: a word.
FloppySector = $0A0C

;; The side of the call: a word.
FloppySide = $0A0E

;; The number of sectors that are left: a word.
FloppyCount = $0A10

;; Where the next sector comes from or goes to: a long.
FloppyBuffer = $0A12

;; The sectors of the track to format: a word.
FormatSectors = $0A16

;; The distance between two sectors' numbers in the track to format, or a negative number when a table has their order:
;; a word.
FormatInterleave = $0A18

;; What the new sectors are filled with: a word.
FormatFill = $0A1A

;; The address of the table with the sectors' order: a long.
FormatOrder = $0A1C

;; <SelectDrive> clears this byte, which nothing reads.
DmaHighCleared = $0A20

;; The code for an error that nothing better is known of: a word.
UsualError = $0A24

;; The code of the last error: a word.
FloppyError = $0A26

;; The registers that a call of the floppy driver restores: nine longs.
FloppyRegisters = $0A28

;; The state of the two drives.
DriveStates = $0A4C

; The clock chip.

;; The time as the clock chip's 13 digits: the year first, and the seconds last.
ClockDigits = $0A54

;; A second reading of the digits, to see that none has changed between.
OtherClockDigits = $0A61

; The serial, keyboard and MIDI ports.

;; The serial port's speed, as `Rsconf` has it: a word.
SerialSpeed = $0A6E

;; The room for the serial port's received bytes: 256 bytes.
ReceivedBytes = $0A70

;; The room for the serial port's bytes to send: 256 bytes.
BytesToSend = $0B70

;; The serial port's record.
Serial = $0C70

;; The queue of keys. Each is a long.
KeyQueue = $0C92

;; The room for the keys: 256 bytes.
KeyboardKeys = $0CA0

;; The queue of the MIDI port's received bytes.
Midi = $0DA0

;; The room for the MIDI port's received bytes: 128 bytes.
MidiBytes = $0DAE

; The routines that `Kbdvbase` gives the addresses of.

;; The routine for a byte from the MIDI port: a long.
;; Also: midivec (HITCHHIKER90)
MidiRoutine = $0E2E

;; The routine for a keyboard byte that was lost: a long.
;; Also: vkbderr (HITCHHIKER90)
KeyboardErrorRoutine = $0E32

;; The routine for a MIDI byte that was lost: a long.
;; Also: vmiderr (HITCHHIKER90)
MidiErrorRoutine = $0E36

;; The routine for the keyboard's status reports: a long.
;; Also: statvec (HITCHHIKER90)
StatusRoutine = $0E3A

;; The routine for the keyboard's mouse reports: a long.
;; Also: mousevec (HITCHHIKER90)
MouseRoutine = $0E3E

;; The routine for the keyboard's time report: a long.
;; Also: clockvec (HITCHHIKER90)
TimeRoutine = $0E42

;; The routine for the keyboard's joystick reports: a long.
;; Also: joyvec (HITCHHIKER90)
JoystickRoutine = $0E46

;; The routine for the MIDI port's interrupt: a long.
;; Also: midisys (HITCHHIKER90)
MidiSystem = $0E4A

;; The routine for the keyboard's interrupt: a long.
;; Also: ikbdsys (HITCHHIKER90)
KeyboardSystem = $0E4E

;; The kind of the report that the keyboard is sending, or 0: a byte.
ReportKind = $0E52

;; How many bytes of it are to come: a byte.
ReportLeft = $0E53

;; A status report: seven bytes.
StatusReport = $0E54

;; The mouse's place: five bytes.
AbsoluteMouseReport = $0E5B

;; The mouse's movement: three bytes.
MouseReport = $0E60

;; The time: six bytes.
TimeReport = $0E63

;; The joysticks' report: its first byte, and then a byte for each joystick.
JoystickReport = $0E69

;; The time that the keyboard has sent, as GEMDOS keeps it: a long, the date first.
KeyboardTime = $0E6C

;; The time to set the keyboard's clock to: a long.
TimeToSet = $0E70

;; The time to send to the keyboard: six bytes, each of two digits.
TimeDigits = $0E74

;; A mouse report made of keys: three bytes. <TimeDigits> ends here.
KeyMouseReport = $0E7A

;; The shift keys that are down, as `Kbshift` has them: a byte.
ShiftKeys = $0E7D

;; The tables of the keys.
Keys = $0E7E

;; The bytes that set the keyboard's mouse mode: 17 bytes.
MouseCommand = $0E8A

;; The number of the key that is held down, or 0: a byte.
RepeatedKey = $0E9B

;; The time until the held key repeats: a byte.
DelayLeft = $0E9C

;; The time until its next repeat: a byte.
RateLeft = $0E9D

;; The time until a held key repeats, in fiftieths of a second: a byte.
RepeatDelay = $0E9E

;; The time between two repeats, in fiftieths of a second: a byte.
RepeatRate = $0E9F

;; <_hz_200> when <PrinterOutput> last failed, also without asking the printer: a long.
PrinterFailed = $0EA0

;; A bit in each four, which goes around: the system timer calls at every fourth tick. A word.
TickBits = $0EA4

; The sound list, the printer and more.

;; The next command of the sound list, or 0: a long.
SoundPlace = $0EA6

;; The time until it, in fiftieths of a second: a byte.
SoundDelay = $0EAA

;; The value that the list's <SOUND_SWEEP> changes: a byte.
SoundValue = $0EAB

;; The printer's settings, as `Setprt` has them: a word.
PrinterSettings = $0EAC

;; Not zero until the keyboard's time has come: a byte.
TimeAwaited = $0EAE

;; The last random number, before it was cut: a long.
RandomSeed = $0EB0

; Printing a picture (<PrintPicture>).

;; 1 to print on the printer's port, and 0 on the serial port: a byte.
ToPrinterPort = $0EB4

;; The byte of dots for the printer: a byte.
PrintByte = $0EB6

;; The blue of the color in hand: a word.
ColorBlue = $0EB8

;; 1 while no dot has been seen in the columns looked at: a byte.
BandIsEmpty = $0EBA

;; 1 with the BIOS's half-tones, whose last is empty: a byte. The columns at the right without dots aren't printed then.
UsesBiosMasks = $0EBC

;; The hues (<ColorHues>) of a column's dots: four words.
DotHues = $0EBE

;; How long after a drive's last use its disk can't have been changed, in frames: a long.
ChangeDelay = $0EC6

;; The columns to print of the band: a word.
BandColumns = $0ECA

;; For each drive, 0, <MAYBE_CHANGED> or <SURELY_CHANGED>: two bytes.
DiskStates = $0ECC

;; The words of memory of a band: a word.
BandWords = $0ECE

;; The low byte of the number of dots that a band has across: a byte.
GraphicsLow = $0ED0

;; Its high byte.
GraphicsHigh = $0ED2

;; The drive that the only drive stands for: a word.
DriveInUse = $0ED4

;; The words of memory of a line: a word.
LineWords = $0ED6

;; The first word of the band: a long.
BandPlace = $0ED8

;; The word of the dot in hand, in the plane in hand: a long.
PlanePlace = $0EDC

;; The number of the pass over the band, of which the final quality has two: a word.
PrintPass = $0EE0

;; The word of the dot in hand, in the first plane: a long.
DotPlace = $0EE2

;; The green of the color in hand: a word.
ColorGreen = $0EE6

;; The word of the column in hand, in the band's first line: a long.
ColumnPlace = $0EE8

;; What a bit of the plane in hand counts: a word.
PlaneValue = $0EEC

;; The number of the dot's color: a word.
DotColor = $0EEE

;; The bit of the dots that are printed in high resolution: a word.
InkBit = $0EF0

;; The number of the pass of the color printer, each with a ribbon of its own: a word.
Ribbon = $0EF2

;; The number of the column in hand: a word.
PrintColumn = $0EF4

;; The red of the color in hand: a word.
ColorRed = $0EF6

;; What is to be printed.
Job = $0EF8

;; The parameters of the two drives' disks.
DriveBpbs = $0F16

;; The lines printed: a word.
LinesDone = $0F56

;; For each of the 16 colors, the three bits of its hue, red the highest: words.
ColorHues = $0F58

;; The planes of the picture: a word.
Planes = $0F78

;; The first dot's place in its word: a word.
FirstBit = $0F7A

;; The color in hand: a word.
Color = $0F7C

;; 1 to print on a color printer: a byte.
IsColorPrinter = $0F7E

;; For each of the 16 colors, one more than the largest of its red, green and blue, or 8 without a color printer: words.
ColorPeaks = $0F80

;; 1 to print on an Epson: a byte.
IsEpson = $0FA0

;; The half-tones of a column's dots: eight bytes.
DotMasks = $0FA2

;; What <ResetDrive> has said of each drive as the BIOS looked for them: two words.
DriveErrors = $0FAA

;; The lines of the band: a word.
BandLines = $0FAE

;; The peaks (<ColorPeaks>) of a column's dots: four words.
DotPeaks = $0FB0

;; 1 for a picture in high resolution: a byte.
IsHighResolution = $0FB8

;; 1 for a picture in medium resolution: a byte.
IsMediumResolution = $0FBA

;; 1 when the ribbon in hand prints only the dot's share of black, the half-tone of its peak (<DotPeaks>): a byte.
LeavesDot = $0FBC

;; The lines of a full band: a word.
FullBandLines = $0FBE

;; The column's place in its word: a word.
ColumnBit = $0FC0

;; What the printer's needle in hand counts in <PrintByte>: a word.
NeedleValue = $0FC2

;; The bytes that a column has across: a word.
ColumnBytes = $0FC4

;; 1 at every second byte: a byte.
OddByte = $0FC6

;; For each of the 16 colors, the number of its half-tone, 0 to 8: how light it is, or with a color printer the least of
;; its red, green and blue, and 8 for white. Words.
ColorLevels = $0FC8

;; 1 for the draft quality: a byte.
IsDraft = $0FE8

;; 1 for a daisy wheel printer: a byte.
IsDaisyWheel = $0FEA

;; 1 for a picture in low resolution: a byte.
IsLowResolution = $0FEC

;; 1 when the last band was a full one: a byte.
WasFullBand = $0FEE

;; The buffer at <_dskbufp>: for one sector, and for the VDI's drawing.
DiskBuffer = $181C

; GEMDOS. The start's and each program's supervisor stack goes down from <CurrentTime>, a call's from <GemdosStackEnd>.

;; <CallBios>'s return address: a long.
BiosReturn = $0FF2

;; <InstallTraps> keeps the status register here: a word.
SavedStatus = $0FFA

;; The end of the stack for GEMDOS's calls.
GemdosStackEnd = $1810

;; The routine that <etv_timer> had before GEMDOS's: a long.
OldTimerRoutine = $1814

;; The routine that the trap 2 had before: a long.
OldTrap2 = $1818

;; The milliseconds since <CurrentTime> last changed: a word.
TickedTime = $2B88

;; The time, as GEMDOS keeps it: seconds by two in the low five bits, then six bits for the minute and five for the
;; hour. A word.
CurrentTime = $378A

;; What the ROM's header gives as the start of GEMDOS's own memory. Only the long at its $10, <AddedMemory>, is used: a
;; program like `FOLDR100.PRG` puts its memory there.
OwnMemoryRoot = $378C

;; The memory that a program such as `FOLDR100.PRG` has given GEMDOS for records, or 0: a long.
AddedMemory = $379C

;; The characters typed ahead at the three devices: 80 longs for each, the printer's first.
TypedKeys = $37DC

;; The first piece (<RecordGroup>) of GEMDOS's own memory: a long.
Groups = $3B9C

;; The column that the cursor of each of the three devices is in: words.
Columns = $3BA0

;; The number of the sector of a file allocation table that was used last: a word.
TableSector = $3BA6

;; Whether <GetTableSector> was last asked for that sector to change it, and so has marked its buffer: a word.
TableSectorChanges = $3BA8

;; The disk of that sector: a long.
TableDisk = $3CDE

;; Not 0 when that sector must be looked for again: a word.
TableSectorIsOld = $3CE2

;; GEMDOS's own memory: 80 pieces.
OwnMemory = $3CE4

;; <DivideLongs>'s remainder: a long.
Remainder = $52C4

;; How often <AskGemdos> has started the call: a word.
Tries = $52C8

;; The last answer of the BIOS's disk calls: a long.
LastError = $5324

;; The memory for programs.
Memory = $5328

;; The handles from <FIRST_HANDLE> on.
Handles = $5334

;; The base page of the program that runs: a long.
CurrentProgram = $5622

;; The number of characters typed ahead at each device: bytes.
TypedCounts = $5680

;; `Pexec`'s caller's place, for an error while the program starts.
StartReturnPoint = $5684

;; The four buffers of 512 bytes, of which two are for the tables and the root directories.
TableBuffer = $5690

;; The second.
TableBuffer2 = $5890

;; The first of the two for the files.
FileBuffer = $5A90

;; The second.
FileBuffer2 = $5C90

;; Counts GEMDOS's calls: a byte.
CallCount = $5E90

;; The address of the bytes of <TableSector>: a long.
TableSectorBytes = $5E92

;; The directories that are some program's current one: 40 longs. Number 0 isn't used.
Directories = $5E96

;; <AskGemdos>'s place, for an error in the call.
CallReturnPoint = $5F36

;; How many programs have each of <Directories>: bytes.
DirectoryUses = $5F42

;; The disks that have been used, by the drives' numbers: 16 longs.
Disks = $5F6A

;; The drives that are in <Disks>, as bits: a word.
UsedDrives = $5FAA

;; All the milliseconds that <CountTime> has had: a long.
TickedLong = $5FAC

;; The drive of <LastError>: a word.
ErrorDrive = $5FB0

;; The base page that stands for the system itself.
FirstProgram = $5FB2

;; Where in <TypedKeys> each device's next character is: longs.
TypedStarts = $60B2

;; The date: the day in the low five bits, then four for the month and seven for the years since 1980. A word.
CurrentDate = $60BE

;; The first of the two buffers for the tables and the root directories.
TableBuffers = $60C0

;; The second.
TableBuffers2 = $60D4

;; The first of the two buffers for the files.
FileBuffers = $60E8

;; The second.
FileBuffers2 = $60FC

;; Where in <TypedKeys> each device's next character goes: longs.
TypedEnds = $6110

;; The start of the memory for programs.
SystemEnd = $611C

;; The routine that takes the next character for the text screen, and so what the characters before it mean: a long. It
;; is one of <TakeAnyCharacter>, <TakeEscape>, <TakeRow>, <TakeColumn>, <TakeTextColor> and <TakeBackColor>.
;; Also: con_state (COMPENDIUM92)
ConsoleState = $04A8

;; The row of an ESC Y whose column is still to come: a word.
;; Also: save_row (COMPENDIUM92)
AskedRow = $04AC

; The VDI's room for drawing, which the text's effects, the polygons' edges and the contour fill share.

;; The columns where a polygon's edges cross the line in hand: words.
RowCrossings = $181C

;; 0 when a contour fill ends where the color <FillLimit> is, and 1 when it covers only what has that color: a word.
FillsOneColor = $181C

;; The color that ends a contour fill, or that it covers: a word.
FillLimit = $181E

;; The contour fill's queue: the number of its first word in <FillQueue>, always 0. A word.
FillFirst = $1820

;; The number of the first word after the queue's last piece: a word.
FillEnd = $1822

;; The number of the next piece to look at: a word.
FillNext = $1824

;; The number of the piece in hand while the queue is searched: a word.
FillSlot = $1826

;; The number of the first free place in the queue, or -1: a word.
FillFree = $1828

;; The line of the piece in hand, with <COMES_FROM_ABOVE> as its bit 15: a word.
FillLine = $182A

;; The first column of the piece in hand: a word.
FillLeft = $182C

;; The last column of the piece in hand: a word.
FillRight = $182E

;; The first column of the piece found on the next line: a word.
NextLeft = $1830

;; The last column of the piece found on the next line: a word.
NextRight = $1832

;; The first column of the piece looked for: a word.
SeekLeft = $1834

;; The last column of the piece looked for: a word.
SeekRight = $1836

;; What leads from <FillLine> to the next line, 1 or -1: a word.
FillStep = $1838

;; Not 0 when the contour fill is to end: a word.
FillStops = $183A

;; Not 0 when the piece found on the next line is still to fill: a word.
NextIsNew = $183C

;; The line of the pieces at the left, as <FillLine>: a word.
LeftLine = $183E

;; <FillStep> for the pieces at the left: a word.
LeftStep = $1840

;; <NextIsNew> for the pieces at the left: a word.
LeftIsNew = $1842

;; <NextWasQueued> for the pieces at the left: a word.
LeftWasQueued = $1844

;; 1 when the piece found was in the queue already, and has been filled and taken out: a word.
NextWasQueued = $1846

;; Where the text's place is across it, <TextAlign>: a word.
TextAlignX = $1844

;; Which of the text's lines its place is on, 0 to 5: a word.
TextAlignY = $1846

;; The contour fill's queue: three words for each piece, <FillLine>, <FillLeft> and <FillRight>, or -1 as the first for
;; a free place.
FillQueue = $1848

;; The first column of the queue's first piece: a word.
FillQueueLeft = $184A

;; The last column of the queue's first piece: a word.
FillQueueRight = $184C

;; What each blank of justified text is wider by, across the screen: a word.
SpaceX = $184C

;; The same down the screen: a word.
SpaceY = $184E

;; The number of blanks that get a pixel more: a word.
SpaceRest = $1850

;; That pixel's step across the screen: a word.
SpaceRestX = $1852

;; That pixel's step down the screen: a word.
SpaceRestY = $1854

;; What each character of justified text is wider by, across the screen: a word.
LetterX = $1856

;; The same down the screen: a word.
LetterY = $1858

;; The number of characters that get a pixel more: a word.
LetterRest = $185A

;; That pixel's step across the screen: a word.
LetterRestX = $185C

;; That pixel's step down the screen: a word.
LetterRestY = $185E

;; What <VdiTrap> returns in D0: 0, or 1 after a call that has set it because its answer of points has sizes in it. Not
;; all such calls do. It lies in <FillQueue> and behind <RowCrossings>: after a contour fill with five pieces or more in
;; the queue, <VdiTrap> returns what is left of them, as a rule $FFFF, and after a polygon with more than 34 crossings
;; on a line, a column. A word.
AnswersSizes = $1860

;; The VDI's own room for text with effects: two buffers, the second <SecondTextRoom> bytes on.
TextRoom = $1908

;; A copy of the call's points: two words each, up to <MOST_POINTS> points. The call works on the copy.
CallPoints = $1B1C

;; The length of the text in pixels: a word.
TextLength = $0EF4

;; The lines that the text needs, with its effects: a word.
TextLines = $0F56

; The VDI: arcs, wide lines and polygons.

;; The angle in hand, in tenths of a degree: a word.
ArcAngle = $274E

;; The angle at which the arc starts: a word.
ArcStart = $2750

;; The angle from the arc's start to its end: a word.
ArcSpan = $2756

;; The angle at which the arc ends: a word.
ArcEnd = $275E

;; How many of a polygon's edges cross the line in hand: a word.
Crossings = $2760

;; The polygon's last line: a word.
PolygonBottom = $2762

;; The polygon's first line: a word.
PolygonTop = $2764

;; The number of straight pieces to draw the arc with: a word.
ArcSteps = $2766

;; <Workstation::LINE_START>, kept by <KeepFillSettings>: a word.
KeptLineStart = $276A

;; <Workstation::LINE_END>, kept by <KeepFillSettings>: a word.
KeptLineEnd = $276C

;; <Workstation::FILL_COLOR>, kept by <KeepFillSettings>: a word.
KeptFillColor = $276E

;; <Workstation::OUTLINES_FILLS>, kept by <KeepFillSettings>: a word.
KeptOutlines = $2770

;; A copy of <ArcStart>: a word.
ArcFirst = $2778

;; The column of the arc's center: a word.
CenterX = $277A

;; The arc's radius across the screen: a word.
RadiusX = $277C

;; The line of the arc's center: a word.
CenterY = $2780

;; The arc's radius down the screen: a word.
RadiusY = $2782

; The VDI: the line-A variables. The word $A000 returns the address of <ScreenPlanes>, and the documents count from it.

;; The font in use: a long.
;; Also: CUR_FONT (SALAD87)
CurrentFont = $2752

;; The column of the pointer's hot spot in its form: a word.
;; Also: M_POS_HX (SALAD87)
PointerHotX = $2784

;; The line of the pointer's hot spot in its form: a word.
;; Also: M_POS_HY (SALAD87)
PointerHotY = $2786

;; How the pointer is drawn: 1 for a form with a mask, or -1 to invert what is under it. A word.
;; Also: M_PLANES (SALAD87)
PointerMode = $2788

;; The color of the pointer's mask: a word.
;; Also: M_CDB_BG (SALAD87)
PointerBackColor = $278A

;; The color of the pointer's form: a word.
;; Also: M_CDB_FG (SALAD87)
PointerFrontColor = $278C

;; The pointer's mask and form: for each of its 16 lines a word of the mask, and then a word of the form.
;; Also: MASK_FORM (SALAD87)
PointerForm = $278E

;; What `vq_extnd` answers about the screen: 45 words.
;; Also: INQ_TAB (SALAD87)
DeviceDetails = $27CE

;; The number of colors for the background: a word.
DeviceBackgrounds = $27D0

;; The effects of text that there are, <TextEffect>: a word.
DeviceEffects = $27D2

;; The number of planes: a word.
DevicePlanes = $27D6

;; 1 when the colors go through a palette, or 0: a word.
DeviceHasPalette = $27D8

;; The most points of a call: a word.
DeviceMostPoints = $27EA

;; Whether drawing keeps to a rectangle: a word.
DeviceClips = $27F4

;; What `v_opnwk` answers about the screen: 45 words. The first is the number of its last column.
;; Also: DEV_TAB (SALAD87)
DeviceTable = $2828

;; The number of the screen's last line, <DeviceTable>'s second word.
LastLine = $282A

;; The width of a pixel in thousandths of a millimeter: a word.
PixelWidth = $282E

;; The height of a pixel in thousandths of a millimeter: a word.
PixelHeight = $2830

;; The number of sizes of text: a word.
DeviceTextSizes = $2832

;; The number of typefaces, of this workstation once a call has started: a word.
DeviceFaces = $283C

;; The number of colors: a word.
DeviceColors = $2842

;; 1 for a screen in color, or 0: a word.
DeviceHasColor = $286E

;; The number of colors to choose from, or 0 for more than 32767: a word.
DeviceShades = $2876

;; The column of the pointer's hot spot on the screen: a word.
;; Also: GCURX (SALAD87)
PointerX = $2882

;; The line of the pointer's hot spot on the screen: a word.
;; Also: GCURY (SALAD87)
PointerY = $2884

;; How often the pointer has been hidden without being shown again: a word.
;; Also: M_HID_CT (SALAD87)
PointerHides = $2886

;; The mouse's buttons that are down: bit 0 for the left one, and bit 1 for the right one. A word.
;; Also: MOUSE_BT (SALAD87)
PointerButtons = $2888

;; The red, green and blue that a program asked for, for each of the 16 colors: 48 words.
;; Also: REQ_COL (SALAD87)
RequestedColors = $288A

;; The sizes of text, lines and markers: 15 words, of which `v_opnwk` answers the first 12.
;; Also: SIZ_TAB (SALAD87)
DeviceSizes = $28EA

;; The height of the lowest character: a word.
LowestCharacter = $28EC

;; The width of the widest character: a word.
WidestCharacter = $28EE

;; The height of the highest character: a word.
HighestCharacter = $28F0

;; The width of the thinnest line: a word.
ThinnestLine = $28F2

;; The width of the thickest line: a word.
ThickestLine = $28F6

;; The width of the smallest marker: a word.
NarrowestMarker = $28FA

;; The height of the smallest marker: a word.
LowestMarker = $28FC

;; The height of the largest marker: a word.
HighestMarker = $2900

;; The key or button of the call for input: a word.
InputCharacter = $2908

;; How the choice device answers, <InputMode>: a word.
ChoiceMode = $290A

;; The workstation of the call: a long.
;; Also: CUR_WORK (SALAD87)
CurrentWorkstation = $290C

;; The font that a new workstation starts with: a long.
;; Also: DEF_FONT (SALAD87)
DefaultFont = $2910

;; The first fonts of the lists to look through: longs, up to one of 0.
;; Also: FONT_RING (SALAD87)
FontLists = $2914

;; <FontLists>'s second: the fonts whose headers were copied to memory.
MiddleFonts = $2918

;; <FontLists>'s third: the fonts that the workstation has loaded.
LoadedFonts = $291C

;; <FontLists>'s fourth, 0.
FontListsEnd = $2920

;; The number of typefaces in the lists, without loaded ones: a word.
;; Also: FONT_COUNT (SALAD87)
FontCount = $2924

;; The width of the lines that <RoundHalves> is for, or -1: a word.
RoundWidth = $2926

;; How the locator answers, <InputMode>: a word.
LocatorMode = $2928

;; The words in <RoundHalves>: a word.
RoundLines = $292A

;; For each line from the middle of a wide line's round end, half its width: words.
RoundHalves = $292C

;; How the keyboard answers, <InputMode>: a word.
StringMode = $297C

;; How the valuator answers, <InputMode>: a word.
ValuatorMode = $297E

;; The mouse's buttons: the left one in bit 0 and the right one in bit 1. Bit 5 is set when it has moved, bit 6 when the
;; left button has changed, and bit 7 when the right one has: a byte.
;; Also: CUR_MS_STAT (SALAD87)
MouseState = $2980

;; How often the text cursor has been hidden without being shown again: a word.
;; Also: V_HID_CNT (SALAD87)
CursorHides = $2982

;; The column where the next vertical blanking draws the pointer: a word.
;; Also: CUR_X (SALAD87)
NewPointerX = $2984

;; The line where the next vertical blanking draws the pointer: a word.
;; Also: CUR_Y (SALAD87)
NewPointerY = $2986

;; Not 0 when the next vertical blanking is to draw the pointer in its new place: a byte.
;; Also: CUR_FLAG (SALAD87)
PointerMoved = $2988

;; Not 0 while the vertical blanking isn't to draw the pointer, as while its form changes: a byte.
;; Also: MOUSE_FLAG (SALAD87)
PointerIsBusy = $2989

;; <CallGemdosFromC>'s return address: a long.
VdiReturn = $298A

;; The text cursor's column that ESC j keeps: a word.
;; Also: V_SAV_XY (SALAD87)
SavedColumn = $298E

;; The text cursor's row that ESC j keeps: a word.
SavedRow = $2990

;; The number of lines that were saved from under the pointer: a word.
;; Also: SAVE_LEN (SALAD87)
PointerSaveLines = $2992

;; The address on the screen of what was saved from under the pointer: a long.
;; Also: SAVE_ADDR (SALAD87)
PointerSavePlace = $2994

;; What <PointerSave> holds (<POINTER_IS_SAVED>, <POINTER_IS_WIDE>): bits of a byte.
;; Also: SAVE_STAT (SALAD87)
PointerSaveState = $2998

;; The piece of the screen that is under the pointer: room for four planes of 16 longs.
;; Also: SAVE_AREA (SALAD87)
PointerSave = $299A

;; A program's routine for each tick of the timer, which <VdiTimer> calls: a long.
;; Also: USER_TIM (SALAD87)
UserTimer = $2A9A

;; The timer's routine from before, to which <VdiTimer> goes on: a long.
;; Also: NEXT_TIM (SALAD87)
NextTimer = $2A9E

;; A program's routine for a change of the mouse's buttons: a long.
;; Also: USER_BUT (SALAD87)
UserButton = $2AA2

;; A program's routine that draws the pointer: a long.
;; Also: USER_CUR (SALAD87)
UserPointer = $2AA6

;; A program's routine for a movement of the mouse: a long.
;; Also: USER_MOT (SALAD87)
UserMotion = $2AAA

;; The lines of a character on the text screen: a word.
;; Also: V_CEL_HT (SALAD87)
CellHeight = $2AAE

;; The number of the text screen's last column: a word.
;; Also: V_CEL_MX (SALAD87)
LastColumn = $2AB0

;; The number of the text screen's last row: a word.
;; Also: V_CEL_MY (SALAD87)
LastRow = $2AB2

;; The bytes from a row of text to the next: a word.
;; Also: V_CEL_WR (SALAD87)
RowBytes = $2AB4

;; The color of the text screen's background: a word.
;; Also: V_COL_BG (SALAD87)
TextBackColor = $2AB6

;; The color of the text screen's characters: a word.
;; Also: V_COL_FG (SALAD87)
TextColor = $2AB8

;; The text cursor's address on the screen: a long.
;; Also: V_CUR_AD (SALAD87)
CursorPlace = $2ABA

;; The bytes from the screen's start to the text screen's first row: a word.
;; Also: V_CUR_OF (SALAD87)
TextOffset = $2ABE

;; The text cursor's column: a word.
;; Also: V_CUR_XY (SALAD87)
CursorColumn = $2AC0

;; The text cursor's row: a word.
CursorRow = $2AC2

;; The vertical blankings between two changes of the blinking text cursor: a byte.
;; Also: V_PERIOD (SALAD87)
BlinkPeriod = $2AC4

;; The vertical blankings until the next change of the text cursor: a byte.
;; Also: V_CUR_CT (SALAD87)
BlinkCount = $2AC5

;; The address of the pictures of the text screen's characters: a long.
;; Also: V_FNT_AD (SALAD87)
TextFontData = $2AC6

;; The last character that the text screen's font has: a word.
;; Also: V_FNT_ND (SALAD87)
TextFontLast = $2ACA

;; The first character that the text screen's font has: a word.
;; Also: V_FNT_ST (SALAD87)
TextFontFirst = $2ACC

;; The bytes across the pictures of the text screen's font: a word.
;; Also: V_FNT_WD (SALAD87)
TextFontWidth = $2ACE

;; The pixels across the screen: a word.
;; Also: V_REZ_HZ (SALAD87)
ScreenWidth = $2AD0

;; The address of the table that has the place of each character in the text screen's font: a long.
;; Also: V_OFF_AD (SALAD87)
TextFontPlaces = $2AD2

;; The state of the text screen (<TextFlag>): a byte.
TextFlags = $2AD6

;; What `Cursconf`'s function 6 sets, and what <BlinkCount> starts from after a character is written, when it isn't 0: a
;; byte.
CursorDelay = $2AD7

;; The lines of the screen: a word.
;; Also: V_REZ_VT (SALAD87)
ScreenHeight = $2AD8

;; The bytes from a line of the screen to the next: a word.
;; Also: BYTES_LIN (SALAD87)
LineBytes = $2ADA

;; The screen's planes: a word.
;; Also: PLANES (SALAD87)
ScreenPlanes = $2ADC

;; The bytes across the screen, for drawing: a word.
;; Also: WIDTH (SALAD87)
FormBytes = $2ADE

;; The call's control array: a long.
;; Also: CONTRL (SALAD87)
CallControl = $2AE0

;; The call's input of words: a long.
;; Also: INTIN (SALAD87)
IntegerInput = $2AE4

;; The call's input of points: a long.
;; Also: PTSIN (SALAD87)
PointInput = $2AE8

;; Where the call's answer of words goes: a long.
;; Also: INTOUT (SALAD87)
IntegerOutput = $2AEC

;; Where the call's answer of points goes: a long.
;; Also: PTSOUT (SALAD87)
PointOutput = $2AF0

;; Not 0 when the color to draw in has its bit of plane 0 set: a word.
;; Also: COLBIT0 (SALAD87)
ColorBit0 = $2AF4

;; The same for plane 1.
;; Also: COLBIT1 (SALAD87)
ColorBit1 = $2AF6

;; The same for plane 2.
;; Also: COLBIT2 (SALAD87)
ColorBit2 = $2AF8

;; The same for plane 3.
;; Also: COLBIT3 (SALAD87)
ColorBit3 = $2AFA

;; 0 for a line that another follows from its last pixel, and not 0 otherwise. Drawn with exclusive or, a line with 0
;; leaves that pixel out, which the next would invert back. A word.
;; Also: LSTLIN (SALAD87)
IsLastLine = $2AFC

;; The pattern to draw a line with: a word.
;; Also: LNMASK (SALAD87)
LineMask = $2AFE

;; How to draw, <WriteModes>: a word.
;; Also: WMODE (SALAD87)
WriteMode = $2B00

;; A drawing's first column: a word.
X1 = $2B02

;; A drawing's first line: a word.
Y1 = $2B04

;; A drawing's last column: a word.
X2 = $2B06

;; A drawing's last line: a word.
Y2 = $2B08

;; The address of the pattern to fill with: a long.
;; Also: PATPTR (SALAD87)
PatternPlace = $2B0A

;; The bits of a line's number that count in the pattern: a word.
;; Also: PATMSK (SALAD87)
PatternMask = $2B0E

;; Not 0 when the pattern has words for each of the planes: a word.
;; Also: MFILL (SALAD87)
PatternPlanes = $2B10

;; Not 0 when drawing keeps to the rectangle that follows: a word.
;; Also: CLIP (SALAD87)
Clips = $2B12

;; The first column to draw in: a word.
;; Also: XMINCL (SALAD87)
ClipLeft = $2B14

;; The first line to draw in: a word.
;; Also: YMINCL (SALAD87)
ClipTop = $2B16

;; The last column to draw in: a word.
;; Also: XMAXCL (SALAD87)
ClipRight = $2B18

;; The last line to draw in: a word.
;; Also: YMAXCL (SALAD87)
ClipBottom = $2B1A

;; The fractions that add up while text is scaled: a word. The VDI's own text starts with $7FFF, and programs are told
;; to start with $8000.
;; Also: XDDA (SALAD87)
ScaleSum = $2B1C

;; What each pixel of scaled text adds to <ScaleSum>: a word.
;; Also: DDAINC (SALAD87)
ScaleStep = $2B1E

;; Not 0 when text is made larger, 0 when it is made smaller: a word.
;; Also: SCALDIR (SALAD87)
ScalesUp = $2B20

;; Not 0 when all characters of the font are equally wide: a word.
;; Also: MONO (SALAD87)
IsMonospaced = $2B22

;; The column of the character in the font's picture: a word.
;; Also: SOURCEX (SALAD87)
SourceX = $2B24

;; The line of the character in the font's picture: a word.
;; Also: SOURCEY (SALAD87)
SourceY = $2B26

;; The column of the character on the screen: a word.
;; Also: DESTX (SALAD87)
TextX = $2B28

;; The line of the character on the screen: a word.
;; Also: DESTY (SALAD87)
TextY = $2B2A

;; The width of the character: a word.
;; Also: DELX (SALAD87)
TextWidth = $2B2C

;; The height of the character: a word.
;; Also: DELY (SALAD87)
TextHeight = $2B2E

;; The address of the font's picture: a long.
;; Also: FBASE (SALAD87)
FontData = $2B30

;; The bytes across the font's picture: a word.
;; Also: FWIDTH (SALAD87)
FontBytes = $2B34

;; The effects of the text, <TextEffect>: a word.
;; Also: STYLE (SALAD87)
TextEffects = $2B36

;; The pattern that light text is thinned with: a word.
;; Also: LITEMASK (SALAD87)
LightMask = $2B38

;; The pattern whose bits say on which lines slanted text moves by a pixel: a word.
;; Also: SKEWMASK (SALAD87)
SkewMask = $2B3A

;; The pixels that thick text is wider: a word.
;; Also: WEIGHT (SALAD87)
ThickPixels = $2B3C

;; What slanted text needs to the right, above its base line: a word.
;; Also: ROFF (SALAD87)
SkewRight = $2B3E

;; What slanted text needs to the left, below its base line: a word.
;; Also: LOFF (SALAD87)
SkewLeft = $2B40

;; Not 0 when text is scaled: a word.
;; Also: SCALE (SALAD87)
Scales = $2B42

;; The angle that text is turned by, in tenths of a degree: 0, 900, 1800, 2700, or by a fault of <SetTextAngle> 3600. A
;; word.
;; Also: CHUP (SALAD87)
TextAngle = $2B44

;; The color of the text: a word.
;; Also: TEXTFG (SALAD87)
TextFront = $2B46

;; The address of two buffers in which text gets its effects: a long.
;; Also: SCRTCHP (SALAD87)
EffectBuffer = $2B48

;; The bytes from <EffectBuffer>'s address to the second buffer: a word.
;; Also: SCRPT2 (SALAD87)
EffectBuffer2 = $2B4C

;; The color of the text's background: a word.
;; Also: TEXTBG (SALAD87)
TextBack = $2B4E

;; Not 0 when `Copy raster form` is to turn a form of one plane into colors: a word.
;; Also: COPYTRAN (SALAD87)
CopiesTransparent = $2B50

;; The routine that a contour fill calls now and then, when it comes to its queue's end, and that ends the fill with an
;; answer that isn't 0: a long.
;; Also: SEEDABORT (SALAD87)
FillAbort = $2B52

;; The ten routines that depend on the blitter, which <SetBlitterUse> chooses: the one that draws a character of the
;; text screen. Longs.
DrawCharacterRoutine = $2B56

;; The routine that moves the text screen's rows up.
ScrollUpRoutine = $2B5A

;; The routine that moves the text screen's rows down.
ScrollDownRoutine = $2B5E

;; The routine that clears a rectangle of the text screen.
ClearCellsRoutine = $2B62

;; The routine that copies a rectangle of pixels.
CopyFormRoutine = $2B66

;; The routine that draws a text whose characters start at a byte.
DrawFastTextRoutine = $2B6A

;; The routine that fills a rectangle.
DrawRectangleRoutine = $2B6E

;; The routine that draws a vertical line.
DrawLineRoutine = $2B72

;; The routine that draws a horizontal line.
DrawRowRoutine = $2B76

;; The routine that draws a character of the VDI's text.
DrawTextRoutine = $2B7A

;; The address of <WithBlitter>: a long.
BlitterRoutines = $2B7E

;; The address of <WithoutBlitter>: a long.
PlainRoutines = $2B82

;; Bit 0 is set when the blitter is in use: a word.
UsesBlitter = $2B86

;; The screen's workstation, which the others follow.
FirstWorkstation = $3BAA

;; A copy of <Font8x8>'s header.
MiddleFont = $52CA

;; A copy of <Font8x16>'s header.
LargeFont = $5626

; The AES: calls and interrupts.

;; The return address of <AskGemdos>: a long.
GemdosReturn = $611E

;; The status register while the dispatcher changes from one process to another: a word.
SwitchStatus = $63C8

;; The status register while <LockInterrupts> keeps the interrupts out: a word.
GemStatus = $63CA

;; The status register while <PushStart> keeps the interrupts out: a word.
SwitchStatus2 = $63CC

;; Where the stack of the dispatcher starts, which goes down from here to <SwitchStatus2>.
DispatcherStack = $664E

;; The return address of a routine that adds a call's number to its caller's arguments: a long.
CallReturn = $6652

;; The return address of <TrapGemdos>: a long.
GemdosReturn2 = $6656

;; GEMDOS's routine for critical errors from before the AES: a long.
OldErrorRoutine = $665A

;; <ProcessContext::STACK> while <ShowCriticalError> runs: a long.
StackBeforeError = $665E

;; The vector of the trap 2 from before the AES, which is the VDI's: a long.
OldGemTrap = $6662

;; <ProcessContext::STACK> while a program runs: a long.
StackBeforeProgram = $6666

;; The stack pointer while <DrawListedFile> has its own: a long.
StackBeforeDrawing = $666E

;; What the last <DivideNumbers> has left, or $80000000 after a division by 0: a long.
DivisionRemainder = $6672

;; The stack pointer while <ShowCriticalError> has its own: a long.
StackBeforeAlert = $6676

;; Where the stack for critical errors starts, which goes down from here.
ErrorStack = $6A7A

;; The routine that draws the mouse pointer while <PlayEvents> moves it, which is the VDI's: a long.
PointerRoutine = $6B02

;; The address of the AES's routine for the timer's interrupt: a long.
TickRoutine = $6B06

;; The address of the routine that the timer's interrupt had before: a long.
OldTickRoutine = $6B12

;; The address of the assembly routine that draws a file's line of text in a window, by way of <DrawFileText>: a long.
FileTextDrawing = $666A

;; The time between two of the timer's interrupts, in milliseconds: a word.
TickLength = $6E18

;; What the last GEMDOS call has returned, the low word: a word.
GemdosAnswer = $6E20

;; 1 when the last GEMDOS call returned something below 0, and otherwise 0: a word.
GemdosFailed = $742A

;; Where the stack for the VDI's calls starts. It goes down from here for 1024 bytes: a long.
CallStack = $70BC

; The AES: the start, and the programs that it runs.

;; The screen's resolution as the number of the VDI's device: 2 to 4 for the low to the high one. At the first start it
;; is 1. A word.
NextResolution = $6122

;; Not 0 when GEM ends to start again in another resolution: a word.
ChangesResolution = $6124

;; 1 when DESKTOP.INF can be read from the disk, and 0 after a start disk that couldn't be read: a word.
ReadsDesktopFile = $61AA

;; The path of the program that is started with the system, without its name.
StartFolder = $61AC

;; Not 0 when a <GemMessageKind::STEP> of a held scroll arrow was sent and no program has taken a message since: a word.
StepIsSent = $6FEE

;; Not 0 when the shell has a program to run, and 0 for the Desktop: a word.
RunsProgram = $7006

;; Not 0 when the program to run is in the cartridge: a word.
FromCartridge = $6DE0

;; The address of the environment that GEM was started with: a long.
GemEnvironment = $6E28

;; 1 from the start until DESKTOP.INF has been read for the first time, for what is only read then: a word.
FirstStart = $708A

;; Not 0 when the program to run uses GEM: a word.
WantsGraphics = $6F0C

;; Not 0 while the screen is prepared for GEM: a word.
InGraphics = $A7C4

;; Not 0 when the program that is started with the system uses GEM: a word.
AutoStartsGem = $A7C2

;; The path of the program that is started with the system, or an empty text.
AutoStartProgram = $6E8C

;; The address of <GemMemory::PROGRAM>: a long.
ProgramPath = $6D88

;; The address of <GemMemory::COMMAND>: a long.
ProgramCommand = $6DC2

;; The address of <GemMemory::SEARCH_PATH>: a long.
SearchedPath = $6DB6

;; The address of <GemMemory::ARRAYS>, the <GlobalArray> of the AES: a long.
GemGlobals = $700A

; The AES: the processes and what they wait for.

;; The first <ProcessRecord> of those that have become ready, and that the dispatcher still has to put behind
;; <CurrentProcess>: a long.
ReadyList = $745A

;; The first <ProcessRecord> of those that wait: a long.
WaitingList = $A78E

;; The <ProcessRecord> that runs: a long.
CurrentProcess = $A792

;; How many records of <GemMemory::PROCESSES> are in use, up to 3: a word.
ProcessCount = $A81C

;; Not 0 to keep other processes from running: a byte.
KeepsProcess = $A81E

;; 1 while the calls of <GemMemory::CALLS> are run. Nothing reads it: a byte.
RunsPendingCalls = $A820

;; The <ProcessInput> of the process that runs: a long.
CurrentInput = $725E

;; The <ProcessRecord> of the screen manager, which handles the menus and the windows' borders: a long.
ScreenManager = $A7CC

;; The <ProcessRecord> that gets the keys: a long.
KeyboardOwner = $7052

;; The <ProcessRecord> that gets the mouse's buttons: a long.
MouseOwner = $7060

;; The mouse's buttons as they were at the last interrupt: a word.
ButtonsNow = $7040

;; The buttons whose clicks are counted: a word.
ClickedButtons = $6DB2

;; The interrupts that are left to click again: a word.
ClickTicks = $6CEC

;; The clicks so far: a word.
ClickCount = $6D56

;; The first <EventBlock> that isn't used: a long.
FreeEvents = $A782

;; The first <EventBlock> of those that have happened and whose answer wasn't fetched yet: a long.
FinishedEvents = $A7BE

;; How far <EventBlock::NEXT> is from the record's start, as a link to the block before counts it: a long.
LinkDistance = $6FF8

;; The first <EventBlock> that waits for a time: a long.
TimerEvents = $7456

;; How many calls wait in <GemMemory::CALLS>: a word.
PendingCount = $70E8

;; Where the next call goes: a word.
PendingIn = $A78C

;; Where the next call to run is: a word.
PendingOut = $7454

;; What `wind_update` takes: the right to draw on the screen.
ScreenLock = $706A

;; The address of <ScreenLock>: a long.
ScreenLockAddress = $6DD0

;; The number of the resource's text about a printer that doesn't answer, 18: a word.
PrintAlert = $A81A

;; The number of the resource's text about a call that the AES doesn't have, 26: a word.
BadCallAlert = $A7CA

;; Not 0 while `appl_trecord` records events: a word.
IsRecording = $6DB0

;; How many more events there is room for: a word.
RecordRoom = $6F14

;; Where the next event is recorded: a long.
RecordAddress = $6E52

; The AES: the screen.

;; The screen's width in pixels: a word.
GemScreenWidth = $7008

;; The screen's height in pixels: a word.
GemScreenHeight = $6D90

;; The screen's planes: a word.
ScreenPlaneCount = $6E1A

;; How many characters fit in a line of the screen: a word.
TextColumns = $6E24

;; How many lines of text fit on the screen: a word.
TextRows = $7080

;; The width of a character with the space around it: a word.
LetterWidth = $6DCE

;; The height of a character with the space around it: a word.
LetterHeight = $6CE2

;; The same for the small font: a word.
SmallLetterWidth = $6FF0

;; The same for the small font: a word.
SmallLetterHeight = $6DDE

;; The width of a window's boxes, so that they look square: a word.
BoxWidth = $705A

;; The height of a menu bar and of a window's boxes, <LetterHeight> and 3: a word.
BoxHeight = $6F18

;; The width of a character without the space: a word.
LetterInkWidth = $70BA

;; How far a character's baseline is under its top: a word.
LetterBaseline = $7058

;; The width of a small character without the space: a word.
SmallInkWidth = $70B8

;; How far a small character's baseline is under its top: a word.
SmallBaseline = $7056

;; The whole screen.
ScreenArea = $702C

;; The screen without the menu bar.
DesktopArea = $700E

;; The menu bar.
MenuBarArea = $6F1E

;; A rectangle of nothing.
NoArea = $7074

;; A box in the middle of the screen, where growing boxes start that have no other place.
CenterArea = $6E08

;; The rectangle that drawing keeps to, its first column: a word.
ClipX = $6F0E

;; Its first line: a word.
ClipY = $6F16

;; Its width, or 0 to draw everywhere: a word.
ClipWidth = $6E8A

;; Its height, or 0 to draw everywhere: a word.
ClipHeight = $6DBE

;; The color that the VDI draws lines in, or -1: a word.
LineColorNow = $6E12

;; The color that the VDI writes in, or -1: a word.
TextColorNow = $6F26

;; Set to -1 and not used: a word.
FillColorNow = $6E22

;; <WriteMode>'s number for the VDI, or -1: a word.
WriteModeNow = $6DD8

;; The font that the VDI writes in, 3 or 5, or -1: a word.
FontNow = $7000

;; The kind of the VDI's fills, <FillKind>, or -1: a word.
FillKindNow = $A7C8

;; The pattern of the VDI's fills, or -1: a word.
FillPatternNow = $7016

;; What is copied.
SourceForm = $A7D0

;; Where it is copied to.
TargetForm = $A7EC

;; The memory for what is under a menu or an alert.
MenuSave = $A804

;; The size of this memory: a long.
MenuSaveBytes = $6E1C

;; A copy of the icon that is drawn.
IconToDraw = $6D22

;; A copy of the <PictureDetails> of the picture that is drawn, or of one of the windows' borders that is made ready at
;; the start.
GadgetPicture = $6D44

;; The address of the tree <TITLE_TREE>, the line at the top with a program's name: a long.
TitleTree = $6DC6

;; The address of the mouse pointer's shape while something takes time, a bee: a long.
BusyShape = $6D06

;; The address of the mouse pointer's normal shape, an arrow: a long.
ArrowShape = $6D5E

;; The address of the resource's text that is the file selector's usual title: a long.
SelectorTitle = $6D64

; The AES: the calls of the VDI.

;; The VDI's handle for the AES's workstation: a word.
VdiHandle = $6D5C

;; The VDI calls' control array.
VdiControl = $A828

;; The VDI calls' input words.
VdiWords = $715E

;; The address of <VdiWords>: a long.
VdiWordsAddress = $6DDA

;; The VDI calls' points, two words for each.
VdiPoints = $742C

;; The points that the VDI's calls answer with.
VdiAnsweredPoints = $6C6A

;; The first of the 57 words that the VDI tells about the opened workstation, the number of the screen's last column: a
;; word.
GemLastColumn = $70EA

;; The number of the screen's last line: a word.
GemLastLine = $70EC

;; 0 when the device can scale pictures exactly, and otherwise 1: a word.
GemScaling = $70EE

;; The width of a pixel in micrometers: a word.
GemPixelWidth = $70F0

;; The height of a pixel in micrometers: a word.
GemPixelHeight = $70F2

;; The number of the colors that can be shown at a time: a word.
ColorCount = $7104

;; The height of the smallest characters, for the small font: a word.
SmallFontHeight = $7146

;; The height of the largest characters, and then of the normal font: a word.
NormalFontHeight = $714A

; The Desktop.

;; The address of the memory that the Desktop works with: a long.
DesktopState = $A788

;; The Desktop's number as a program, from `appl_init`: a word.
DesktopId = $6DB4

;; The Desktop's <GlobalArray>.
DesktopGlobals = $6E6C

;; The drives that have an icon on the desktop, from bit 15 for A down: a word.
IconDrives = $6DD4

;; What <KeepDriveBits> gets second, always 0: a word.
NoDrives = $6DC0

;; The address of 512 bytes for a text that is being put together: a long.
DesktopBuffer = $A7B6

;; The address of the four <DesktopWindow> records: a long.
DesktopWindows = $A7BA

;; How many folders deep the one in hand is, from the disk's root, which is 0; to copy or move, at its new place. It
;; also chooses among <DesktopData::SEARCHES>: a word.
FolderDepth = $A786

;; How many of the Desktop's windows are open, and so the place in <WindowPlaces> of the next one: a word.
OpenedWindows = $63C6

;; The places of the windows, a <Rectangle> for each of the four.
WindowPlaces = $7098

;; The path of the files that <WorkOnFiles> is given.
WorkSource = $622C

;; The path that they go to.
WorkTarget = $62AC

;; The name of the folder that is copied, as it is called at its new place.
FolderNow = $632C

;; The name of the folder that is copied, as it is called at its old place.
NameNow = $633C

;; The path that files were copied to: 128 bytes.
RefreshedPath = $634C

;; Where <LeaveGem> reads messages that nobody looks at.
DiscardedMessages = $8FFE

;; The keys Shift, Control and Alternate that are held, as bits: a word.
HeldKeys = $70C2

;; The vector of the vertical blanking while <StartRainbow> has it: a long.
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

;; The offset in <RainbowColors> from which a picture's colors go down: its second line has the one before it, and its
;; first line what the picture before has left: a word.
RainbowStart = $0812

;; The offset of the next line's color in <RainbowColors>: a word.
RainbowColor = $0814

;; The interrupts of the timer since <TimerEvents> was last brought up to date: a long. It only counts while <TicksLeft>
;; isn't 0.
TicksPassed = $6B16

;; The interrupts until the first of <TimerEvents> has happened, or 0 when none waits: a long.
TicksLeft = $6B1A

;; The interrupts of the timer since the start: a long.
TickCount = $6B1E

;; The mouse pointer's place from the left, as the AES knows it: a word.
GemMouseX = $6CDE

;; Its place from the top: a word.
GemMouseY = $6CE0

;; The mouse's buttons, as the AES knows them, the left one in bit 0: a word.
GemButtons = $A84C

;; How often they were clicked for that: a word.
GemClicks = $A7C6

;; <GemMouseX> at the last change of the buttons: a word.
MouseXBefore = $7094

;; <GemMouseY> at that time: a word.
MouseYBefore = $70C0

;; <GemButtons> before that change: a word.
ButtonsBefore = $7096

;; <GemClicks> before that change: a word.
ClicksBefore = $6FEC

;; How often the buttons have changed since a process was last told about the mouse: a word.
ButtonChanges = $A848

;; The buttons of the event that was taken last, for the process's answer: a word.
AnsweredButtons = $70E0

;; How many wait for more than one click. While there are none, a click isn't held back to see if another follows: a
;; word.
ClickWaiters = $6DD6

;; The base page of the accessory that uses the third of <GemMemory::PROCESSES>: a long.
FirstAccessory = $6F1A

;; How many accessories have a <ProcessRecord> in memory of their own: a word.
AccessoryCount = $6CE4

;; Their base pages: longs.
AccessoryPages = $6CBA

;; Their memory, which starts with the <ProcessRecord>: longs.
AccessoryRecords = $6CEE

;; How many lines of the menu belong to accessories: a word.
AccessoryNameCount = $6CE8

;; The texts of these lines: longs.
AccessoryNames = $6D0A

;; The numbers of their processes: words.
AccessoryOwners = $6E2C

;; The object of the first of these lines in the menu's tree: a word.
FirstAccessoryLine = $6CB8

;; The message that the screen manager sends.
ManagerMessage = $701A

;; The number of the window on top, or -1: a word.
TopWindow = $708C

;; The address of <BorderObjects>: a long.
BorderTree = $6E4A

;; The tree of the window in hand, made for each anew (<WindowObject>).
BorderObjects = $7262

;; The address of <WindowObjects>: a long.
WindowTree = $7066

;; The windows as a tree, the lowest one first. Its root is the desktop, which is window 0.
WindowObjects = $6F28

;; Not 0 to draw no windows and send no messages about them: a word.
StopsWindows = $6E26

;; 1 when the window that is to come to the top wasn't covered by others: a word.
WasUncovered = $6E3C

;; The tree that the program wants to have behind the windows, or 0: a long.
OwnDesktop = $6E38

;; The object of that tree that drawing starts with: a word.
OwnDesktopObject = $703A

;; The title of the window in <BorderObjects>.
TitleText = $6D68

;; Its information line.
InfoText = $6D92

;; The interrupts that a click has to be followed by another in: a word.
ClickTime = $6D62

;; The number for that from `evnt_dclick`, 0 to 4: a word.
ClickSpeed = $6DAE

;; How many buttons' events the screen manager is to ignore, as <ShowMenuBar> has made them up: a word.
SkippedClicks = $6CEA

;; The tree of the menu, or 0 when there is none: a long.
MenuTree = $705C

;; Where the menu's titles are.
MenuTitlesArea = $6E3E

;; What the screen manager waits for with the mouse, as <EventKind::PLACE> has it: 0 for entering, a word, and then
;; <MenuArea>.
LeavesMenu = $6E62

;; Where the mouse opens the menus.
MenuArea = $6E64

;; The number of the process that has shown the menu. <ShowMenuBar> writes a long, whose low word has the number, but
;; <HandleMenuBar> reads the high word, which is 0.
MenuProcess = $6FE8

;; The object that is the first menu's box, behind which its lines are: a word.
MenusObject = $6CE6

;; Where a click belongs to <AreaOwner>.
OwnedArea = $6C7E

;; The process that gets the clicks in <OwnedArea>: a long.
AreaOwner = $6FFC

;; Not 0 while the mouse pointer is shown: a word.
MouseIsShown = $707C

;; <MouseIsShown> from before <TakePointer>: a word.
WasMouseShown = $A84A

;; How often the mouse pointer was hidden without being shown again: a word.
MouseHides = $6E06

;; <MouseHides> from before <TakePointer>: a word.
MouseHidesBefore = $7082

;; How many times <TakeMouse> was called without giving it back: a word.
DialogDepth = $702A

;; <MenuTree> from before <TakeMouse>: a long.
MenuBefore = $6A7E

;; <OwnedArea> from that time.
OwnedAreaBefore = $6A82

;; <MouseOwner> from that time, which nothing reads: a long.
MouseOwnerBefore = $6A8A

;; <KeyboardOwner> from that time: a long.
KeyboardOwnerBefore = $6A8E

;; The words that the VDI's calls answer with. The array goes on up to <VdiAnsweredPoints>.
VdiAnswerWords = $6C56

;; The keys Shift, Control and Alternate that are held, as the VDI's function 128 tells them: a word.
ShiftKeysNow = $A822

;; Not 0 while <PlayEvents> moves the mouse: a word.
PlaysEvents = $6FF6

;; The VDI's routine for the mouse's movements from before <PlayEvents>: a long.
OldMoveRoutine = $7084

;; <GemMouseX> at the start of <PlayEvents>, which nothing reads: a word.
PlayStartX = $70E4

;; <GemMouseY> at that time, which nothing reads either: a word.
PlayStartY = $70E6

;; The first <VisiblePiece> that isn't used: a long.
FreePieces = $A796

;; The place of a window as a <VisiblePiece>, for which <FindPieces> has <CutPieces> cut the lower windows. Its first
;; long is only cleared.
CoveringPiece = $6E56

;; The place in <CoveringPiece>: the window's rectangle with its shadow.
CoveringArea = $6E5A

;; Not 0 while <KeepMouseShape> has the mouse pointer's shape: where it is in the VDI's memory, a long. The AES's
;; `graf_mouse` ends <TakePointer> for its change, and sets the first byte alone meanwhile, to know that it has to take
;; the pointer again.
KeptMouseShape = $6C00

;; What the AES's `rsrc_gaddr` has found: a long.
FoundResource = $6A94

;; The file selector's tree, <FileSelector>: a long.
SelectorTree = $6F10

;; Where the file selector is on the screen, with its frame.
SelectorArea = $A7E4

;; The drive that the file selector shows, 0 for A: a word.
SelectorDrive = $6AEC

;; How many names there is memory for in <SelectorNames>: a long.
MostNames = $703C

;; The address of the file selector's list: 16 bytes for each name, first a 7 for a folder and a space for a file, and
;; then the name as <SplitFileName> makes it: a long.
SelectorNames = $6D52

;; The address of the path that can be typed in, the text of <FileSelector::PATH>: a long.
SelectorPath = $6D8C

;; The address of the pattern above the list, the text of <FileSelector::PATTERN>: a long.
SelectorPattern = $6E4E

;; The address of the name that was chosen, the text of <FileSelector::NAME>: a long.
SelectorName = $6D58

;; The number of the name in the list's first line: a word.
FirstName = $7088

;; The number of names in <SelectorNames>: a word.
NameCount = $7038

;; The address of the last path that could be read: a long.
ShownPath = $6AE8

;; The end of the path from the last `\` on, 40 bytes.
PathEndText = $6AC0

;; The pattern to go on with in another folder, with a `\` before it, 40 bytes.
PatternWithSlash = $6A98

;; The address of the file selector's memory for paths, and then the place 128 bytes behind it, which nothing uses: a
;; long.
SelectorMemory = $A844

;; The address of what `Fsfirst` finds for the file selector: a long.
SelectorMatch = $6DCA

;; Not 0 until the file selector has read a folder for the first time, which leaves the name as the program has given
;; it: a word.
KeepsName = $7018

;; Not 0 while the screen is that for graphics, <SetScreenKind>: a word.
ShowsGraphics = $6E10

;; The VDI's routine for the mouse's buttons from before the AES's: a long.
OldButtonRoutine = $6DBA

;; The VDI's routine for the mouse's movements from before the AES's: a long.
OldMouseRoutine = $6E14

;; What <VdiTrap> is given: the addresses of the arrays.
VdiArrays = $6AEE

;; The shape that <KeepMouseShape> has kept: 37 words.
KeptShape = $6C04

;; The program's stack pointer during <ButtonInterrupt> and <MoveInterrupt>: a long.
MouseStack = $6B0A

;; The program's stack pointer during <CountTick>: a long.
TimerStack = $6B0E

;; The cartridge's program to look at next, or 0: a long.
CartridgeProgram = $7034

;; Where <FindFirstCartridge> and <FindNextCartridge> put what they find: a long.
CartridgeMatch = $6E46

;; A copy of the text object that is drawn or typed in.
FieldDetails = $70C4

;; The <GlobalArray> of the program whose resource is worked on: a long.
ResourceOwner = $6FF2

;; The address of that resource: a long.
ResourceNow = $A800

;; The header of a resource file, to learn its size.
HeaderRoom = $6DE2

;; The message of <SendRedraw>.
RedrawMessage = $7042

;; How many pixels the bar of <DesktopDialog::FORMAT> gets longer for a track: a word.
BarStep = $6BE2

;; The width of the whole bar: a word.
BarWidth = $6BE4

;; The path of the file that <RenewDisk> opens, `A:\\X` for drive A.
RenewedPath = $6BE6

;; The drive of <RenewDisk>: a word.
RenewedDrive = $6BEE

;; <hdv_bpb> from before <RenewDisk>: a long.
KeptParametersRoutine = $6BF0

;; <hdv_mediach> from before <RenewDisk>: a long.
KeptMediaRoutine = $6BF4

;; <hdv_rw> from before <RenewDisk>: a long.
KeptSectorsRoutine = $6BF8

;; The return address of <AskBios> during the call: a long.
AskBiosReturn = $6C4E

;; The return address of <AskXbios> during the call: a long.
AskXbiosReturn = $6C52

;; The end of the stack for <ButtonInterrupt> and <MoveInterrupt>.
MouseStackEnd = $6B7E

;; The end of the stack for <CountTick>.
TimerStackEnd = $6BDE

;; The address of the copy of the ROM's resources, or 0 without memory for it: a long.
ResourceMemory = $7002

;; Where the AES's resource ends, from the start of <RomResources>: a word.
AesResourceSize = $7064

;; The length of the text of the ROM's DESKTOP.INF: a word.
SettingsSize = $707E

;; The size of the Desktop's resource: a word.
DesktopResourceSize = $708E

;; The address of the Desktop's resource: a long.
DesktopResource = $7090

;; 1 when the AES's resource was prepared: a word.
IsAesResourceReady = $70E2

;; 1 when the Desktop's resource was prepared: a word.
IsDesktopResourceReady = $A818

;; The address of the AES's resource: a long.
AesResource = $A824

;; The address of the text of the ROM's DESKTOP.INF: a long.
RomSettings = $A840

;; The end of GEM's memory, where the free memory starts while GEM is there.
GemMemoryEnd = $A84E
