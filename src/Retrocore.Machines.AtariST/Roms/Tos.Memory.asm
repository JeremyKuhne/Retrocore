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

;; How often <RunGemdosCall> has started the call: a word.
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

;; <RunGemdosCall>'s place, for an error in the call.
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
