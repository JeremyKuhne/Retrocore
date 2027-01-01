; rom: $FC0000-$FC3FFF sha256=09be1e26ef8b62a12680947fe3ea442a5efdbfc202add60c7839277ef385aa73
; data: $FC0002-$FC0007
; data: $FC0304-$FC0323
; data: $FC0406-$FC0459
; data: $FC104C-$FC1055
; data: $FC138C-$FC13D3
; data: $FC1504-$FC2745
; data: $FC2754-$FC278F
; data: $FC2A14-$FC2A15
; data: $FC2B18-$FC2B19
; data: $FC2C54-$FC2CE3
; data: $FC2D74-$FC2DB3
; data: $FC2E00-$FC2E21
; data: $FC2E4E-$FC2E4F
; data: $FC2FB0-$FC2FB3
; data: $FC2FC4-$FC2FC5
; data: $FC2FF6-$FC2FF9
; data: $FC300C-$FC300D
; data: $FC3016-$FC301B
; data: $FC3038-$FC303B
; data: $FC3056-$FC305D
; data: $FC3288-$FC329F
; data: $FC3580-$FC3617
; data: $FC3722-$FC372B
; data: $FC3886-$FC38C1
; data: $FC38EE-$FC390D
; data: $FC3936-$FC393B
; data: $FC39DE-$FC3FFF
;; The names of the first Atari ST's boot ROM, $FC0000-$FC3FFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu M68000

.include "../SystemVariables.asm"

.include "../Hardware.asm"

;; <FlipRequest>: the two screens are to change places at the next vertical blanking.
FLIP_BIT = 0

;; <PointerOver>: the pointer is in the OK box's inner part.
IN_INNER_BOX_BIT = 0

;; <PointerMoved>: the pointer is to be drawn at its new place.
MOVED_BIT = 0

;; <PointerSaved>: <SavedDots> has what is under the pointer.
SAVED_BIT = 0

;; `Rwabs`'s direction: bit 0 is set to write.
WRITES_BIT = 0

;; <LoadBootSector>'s answer: there is no drive to start from.
BOOT_NO_DRIVE = 1

;; <PointerOver>: the pointer is in the message's box.
IN_OUTER_BOX_BIT = 1

;; <PointerSaved>: two words of each line and plane are saved, and not one.
SAVED_LONGS_BIT = 1

;; `Rwabs`'s direction: from here on, a change of the disk doesn't matter.
ANY_DISK = 2

;; <LoadBootSector>'s answer: the disk can't be read.
BOOT_UNREADABLE = 3

;; <MouseButtons>: the left and the right button, 1 when down.
BUTTONS = 3

;; <LoadBootSector>'s answer: the disk's first sector isn't a program.
BOOT_NOT_A_PROGRAM = 4

;; The interrupts from one change of the colors to the next.
COLOR_TICKS = 5

;; <MouseButtons>: the mouse moved with the last report.
MOUSE_MOVED_BIT = 5

;; The size of a `Blit`, and so what A6 is past its start in <CopyBlock>.
BLOCK = 76

;; The changes that the lists of colors are for. The signs' colors then start again, and <BackgroundColors> from its
;; second.
COLOR_CHANGES = 180

;; <MouseButtons>: the buttons that changed with the last report, bits 6 and 7.
BUTTONS_CHANGED = 192

.scope Blit

;; The operations (`Raster`) for the four pairs of a bit of the first color and one of the second: four bytes.
OPERATIONS = 10

.endscope

.scope Bpb

;; Flags, which the program doesn't use: a word.
;; Also: bflags (GEMDOS90)
FLAGS = 16

;; The disk's serial number, three bytes, which tells one disk from another.
SERIAL = 28

.endscope

.scope DriveState

;; The track the drive's head is on: a word.
TRACK = 2

;; The drive's step rate, in the floppy controller's code: a word.
STEP_RATE = 4

.endscope

.scope Raster

;; 0.
CLEAR = 0

;; The source.
REPLACE = 3

;; 0 where the source is 1.
ERASE = 4

;; No change.
KEEP = 5

;; 1 where the source is 1.
PAINT = 7

;; The source's opposite.
INVERSE = 12

;; 1.
SET = 15

.endscope

.scope TransferFrame

;; 1 when the address of the sectors is odd, which the DMA chip can't do: a word.
ODD = -2

;; The address of the sectors in memory: a long.
BUFFER = 10

.endscope


;; The first byte that a cold start or a warm one clears.
FirstCleared = $0400

;; The end of the room for the registers that a BIOS call saves, which go down from here.
CallSaves = $0550

;; Where the boot sector and every other sector that the program itself needs is read, and the bottom of the stack.
SectorBuffer = $0D50

;; How many more times a read is to be tried: a word.
RetriesLeft = $1150

;; Not zero while a read or a move of the head is going on, which keeps <WatchDrives> away: a word.
FloppyBusy = $1152

;; Whether each drive's disk was write protected when <WatchDrives> last looked: two bytes, 0 or $FF.
ProtectedNow = $1154

;; Whether each drive's disk was write protected at any time since the disk was last looked at: two bytes. Taking a disk
;; out covers the sensor for a moment, so a set byte may mean another disk.
ProtectedSince = $1156

;; Not zero while a drive's motor may run: a word.
MotorOn = $1158

;; Not zero once <WatchDrives> has deselected the drives: a word.
DrivesOff = $115A

;; The drive of the read: a word.
FloppyDrive = $115C

;; The track of the read: a word.
FloppyTrack = $115E

;; The first sector of the read: a word.
FloppySector = $1160

;; The side of the read: a word.
FloppySide = $1162

;; The number of sectors of the read: a word.
FloppyCount = $1164

;; Where the read's sectors go: a long.
FloppyBuffer = $1166

;; Where the read's sectors end: a long.
FloppyEnd = $116A

;; Where the DMA chip has come to: a long.
DmaPlace = $1174

;; The code for an error that nothing better is known of: a word.
UsualError = $1178

;; The code of the last error: a word.
FloppyError = $117A

;; The registers that a call of the floppy driver restores: nine longs.
FloppyRegisters = $117C

;; Which report is coming, from 1 on in the order of their first bytes, or 0 between two: a byte.
ReportKind = $11A0

;; The bytes that the report still needs: a byte.
ReportLeft = $11A1

;; The report of the keyboard's state: seven bytes.
StatusReport = $11A2

;; The report of the mouse's place: five bytes.
AbsoluteMouseReport = $11A9

;; The report of the mouse's movement: its first byte, the columns and the lines.
MouseReport = $11AE

;; The time's report: six bytes.
TimeReport = $11B1

;; The joysticks' report. Both joysticks' two bytes come here; a report of one goes to the byte after this one or, for
;; joystick 1, to the next.
JoystickReport = $11B7

;; Where joystick 0's own report goes.
Joystick0Report = $11B8

;; The end of <JoystickReport> for both joysticks' bytes.
JoystickReportEnd = $11B9

;; The address of the routine for the keyboard's state: a long. Each of these gets the report's address in A0.
StatusRoutine = $11BA

;; The address of the routine for the mouse: a long.
MouseRoutine = $11BE

;; The address of the routine for the time: a long.
TimeRoutine = $11C2

;; The address of the routine for the joysticks: a long.
JoystickRoutine = $11C6

;; The addresses of two more routines, which the program sets and never calls: two longs.
UnusedRoutines = $11CA

;; The address of <ColorPictures> or <MonochromePictures>: a long.
Pictures = $11D2

;; Two boxes that <FindBox> looks for the pointer in, the message's and in it the OK box's inner part: each has its
;; first and last column and its first and last line, words.
Boxes = $11D6

;; The second of the <Boxes>.
InnerBox = $11DE

;; Which of the <Boxes> the pointer is in: <IN_OUTER_BOX_BIT> and <IN_INNER_BOX_BIT>. A byte.
PointerOver = $11E6

;; The parameters of the block to copy (`Blit`).
BlockParameters = $11E8

;; The address of the pointer's shape (`PointerHeader`), for <SetPointerShape>: a long.
PointerShape = $123A

;; <FLIP_BIT>: a byte.
FlipRequest = $123E

;; The address of the screen that the pictures are drawn on: a long.
DrawnScreen = $1240

;; The address of the screen that isn't shown: a long.
HiddenScreen = $1244

;; The number of the screen's planes: a word.
Planes = $1248

;; The bytes of a line of the screen: a word.
LineBytes = $124A

;; The screen's last column: a word.
LastColumn = $124C

;; The screen's last line: a word.
LastLine = $124E

;; The number of the screen's colors: a word.
Colors = $1266

;; How many times the pointer was hidden without being shown again: a word.
PointerHidden = $12A6

;; The buttons as last reported: a word.
LastButtons = $12A8

;; The mouse's column: a word.
MouseColumn = $12AA

;; The mouse's line: a word.
MouseLine = $12AC

;; The pointer's column that points: a word.
PointColumn = $12AE

;; The pointer's line that points: a word.
PointLine = $12B0

;; The color of the pointer's mask, a bit for each plane: a word.
MaskColor = $12B4

;; The color of the pointer's shape, a bit for each plane: a word.
ShapeColor = $12B6

;; The pointer's lines: 16 times a word of the mask and one of the shape.
PointerLines = $12B8

;; Where on the screen the dots in <SavedDots> are from: a long.
SavedPlace = $12F8

;; How many lines of dots <SavedDots> has: a word.
SavedLines = $12FC

;; The dots under the pointer, a plane at a time: 256 bytes.
SavedDots = $12FE

;; <SAVED_BIT> and <SAVED_LONGS_BIT>: a byte.
PointerSaved = $13FE

;; Not zero while the pointer is worked on, which the interrupts then leave alone: a byte.
PointerBusy = $1400

;; <BUTTONS>, <MOUSE_MOVED_BIT> and <BUTTONS_CHANGED>: a byte.
MouseButtons = $1402

;; $FF when the last key was Return, and otherwise 0: a byte.
ReturnPressed = $1404

;; The address of a routine to call when a button changes, with the buttons in D0: a long.
ButtonRoutine = $1406

;; The address of a routine to call when the mouse moves, with its column in D0 and its line in D1: a long.
MoveRoutine = $140A

;; The address of a routine that moves the pointer to column D0 and line D1: a long.
PointerRoutine = $140E

;; The column to draw the pointer at: a word.
PointerColumn = $1412

;; <MOVED_BIT>: a byte.
PointerMoved = $1416

;; The disk's outline, filled: 36 lines of 6 bytes.
DiskMask = $1418

;; The drive's outline, filled: 74 lines of 8 bytes.
DriveMask = $14F0

;; The drive's shadow: 62 lines of 8 bytes.
DriveShadow = $1740

;; The address of the font: a long.
Font = $1930

;; The lines of the font: a word.
FontLines = $1934

;; The bytes of a line of the font: a word.
FontLineBytes = $1936

;; The address of the rest of the sound list that plays, or 0: a long.
SoundPlace = $1938

;; The interrupts to wait before the next of the sound list: a byte.
SoundDelay = $193C

;; The value of a sound list's sweep: a byte.
SoundValue = $193E

;; The interrupts to the next change of the colors: a word.
ColorCountdown = $1940

;; The place in <RainbowColors>, in bytes: a word.
RainbowPlace = $1942

;; The place in <BackgroundColors>, in bytes: a word.
BackgroundPlace = $1944

;; Whether each drive's disk may have been changed: two bytes, 0, <MAYBE_CHANGED> or <SURELY_CHANGED>.
DiskChanged = $1946

;; The two drives' parameters (`Bpb`).
DriveBpbs = $1948

;; The drive that the only drive stands for now: a word.
SharedDrive = $19A8

;; What <ResetDrive> answered for each drive: two words, 0 for a drive that is there.
DriveErrors = $19AA

;; The start of the memory that programs can use.
FirstFree = $8900

;; The title picture's screen that is shown first, still empty. The picture is drawn on the other.
FirstScreen = $10000

;; The title picture's other screen.
SecondScreen = $18000

;; The start of the ROM, whose first eight bytes the 68000 also sees at address 0 as it is reset: the long at 4 is where
;; it starts, <Start>. The first is no useful stack pointer, so <ClearMemory> sets one.
RomStart = $FC0000

;; Starts the machine, after power-on, after a reset and after an exception that nothing handles. A cartridge can take
;; over at once, and then a program that left its address in <resvector>. Each gets its return address in A6, as there
;; is no stack yet.
Start = $FC0008

;; Sets the sound chip's ports, the picture's timing and the colors. Memory that a start has already sized keeps its
;; size and is not tested.
;; Out: D5 = the end of the memory, when it is known; D6 = the memory controller's configuration, when it is known
SetUpHardware = $FC004C

;; Finds the size of the two banks of memory. With the memory controller set for two banks of 2 MB, a smaller bank
;; appears again and again in its 2 MB: a pattern at the bank's start shows again 512 bytes on in a bank of 128 KB, and
;; 1 KB on in a bank of 512 KB.
;; Out: D5 = the end of the memory; D6 = the memory controller's configuration
SizeMemory = $FC00A8

;; Clears the memory from its end down to <FirstCleared>, and sets the system's variables and the stack.
;; In: D5 = the end of the memory; D6 = the memory controller's configuration
ClearMemory = $FC0120

;; Shows the screen at the end of the memory, and sets the exceptions' vectors. An exception that nothing handles starts
;; the machine again: every vector has <Start>'s address, with the exception's number in the high byte that the 68000
;; doesn't put out. A cartridge that took over at the start has set its own.
SetVectors = $FC0190

;; Makes the queue of the vertical blanking interrupt's routines, sets the resolution after the monitor, and lets the
;; interrupts through. Then the title picture has the machine.
StartScreen = $FC0212

;; Tries to start from a floppy disk. The boot sector's program may return, and then this does.
;; Out: D0 = what the boot sector's program left there, or <LoadBootSector>'s answer if none ran
StartFromDisk = $FC028A

;; Calls the applications of a cartridge that want to be set up at this moment.
;; In: D0 = the moment, a bit of <Application::INITIALIZE>
RunApplications = $FC02A0

;; The XBIOS call `Ssbrk`, which takes memory from the end of what is free.
;; In: A7 = the stack, which after the return address has the number of bytes, a word
;; Out: D0 = the address of the memory
SetSystemBreak = $FC02CA

;; Takes memory from the end of what is free, an even number of bytes.
;; In: D0 = the number of bytes, a word
;; Out: A0, D0 = the address of the memory
TakeMemory = $FC02CE

;; What a vector or a call that has no routine leads to.
Nothing = $FC02EC

;; Looks for <SizeMemory>'s pattern.
;; In: A0 = the distance in the bank to look at; D1 = the bank's start; A5 = the address to return to
;; Out: zero = set if the pattern is there
TestBank = $FC02EE

;; The 16 colors at the start: all black.
StartColors = $FC0304

;; The vertical blanking interrupt: it counts, watches the monitor, and does the title picture's work (<DoPictureWork>)
;; and the floppy drives' (<WatchDrives>). <vblsem> keeps it from running inside itself.
BlankInterrupt = $FC0324

;; What an interrupt or a trap that has no routine leads to.
IgnoreInterrupt = $FC0396

;; Waits for the next vertical blanking interrupt.
WaitForBlank = $FC0398

;; Has <etv_critic>'s routine handle a disk's error. The routine returns to this one's caller.
;; In: A7 = the stack, which after the return address has the error and the drive, words
;; Out: D0 = that routine's answer: an error's code, or <RETRY> to try again
ReportDiskError = $FC03B0

;; <etv_critic>'s routine at the start: every error stands.
;; Out: D0 = <ERROR_GENERAL>
IgnoreDiskError = $FC03B6

;; The XBIOS's calls, `trap #14`.
;; In: A7 = the trap's frame, after the call's number and arguments, which are on the caller's own stack
;; Out: D0 = the call's answer
XbiosTrap = $FC03BA

;; The BIOS's calls, `trap #13`.
;; In: A7 = the trap's frame, after the call's number and arguments, which are on the caller's own stack
;; Out: D0 = the call's answer
BiosTrap = $FC03C0

;; Runs a call, with the caller's registers and return address saved where <savptr> says, not on the stack, so that a
;; call's routine can itself make calls.
;; In: A0 = the calls' table: their number, a word, and then their routines' addresses
RunCall = $FC03C4

;; The BIOS's calls, by their numbers. A disk can be read, but not checked for a change, and there is no character
;; device.
BiosCalls = $FC0406

;; The XBIOS's calls, by their numbers. Atari's documents name call 11 `Dbmsg`; here it is <GetDriveState>.
XbiosCalls = $FC0428

;; Copies a sector a byte at a time, as one of its addresses can be odd.
CopySector = $FC045A

;; Where TOS writes sectors: this ROM can't, and says that it failed.
;; Out: D0 = <ERROR_GENERAL>
WriteFloppy = $FC047C

;; Looks for the floppy drives, and clears what is known of them.
;; Out: _nflops = the number of drives; _drvbits = drives A and B, if there is one
FindDrives = $FC0480

;; The XBIOS call 11, which gives the address of a floppy drive's `DriveState`, for `Floprd`. For another drive it is
;; the answer of the routine that <swv_vec> has.
;; In: A7 = the stack, which after the return address has the drive, a word
;; Out: D0 = the address
GetDriveState = $FC0540

;; The BIOS call `Getbpb`, which reads a disk's first sector and works out the disk's parameters from it.
;; In: A7 = the stack, which after the return address has the drive, a word
;; Out: D0 = the address of the drive's `Bpb`, or 0 if the disk can't be read or has none
GetParameters = $FC0570

;; Finds out whether a drive's disk may have been changed, as the BIOS call `Mediach` does in TOS. The write
;; protection's sensor tells: it is covered for a moment as a disk is taken out.
;; In: A7 = the stack, which after the return address has the drive, a word
;; Out: D0 = 0, <MAYBE_CHANGED> or <SURELY_CHANGED>
CheckMediaChange = $FC072C

;; The BIOS call `Rwabs`, which reads sectors by their numbers on the disk. Writing always fails (<WriteFloppy>).
;; In: A7 = the stack, which after the return address has `RwabsFrame`'s arguments
;; Out: D0 = 0, or the error's code
ReadWriteSectors = $FC078A

;; Reads or writes sectors of a floppy disk, a track's worth at a time, and tells <etv_critic>'s routine of errors.
;; Sectors for an odd address go through <SectorBuffer>, one at a time.
;; In: A7 = the stack, which after the return address has `TransferFrame`'s arguments
;; Out: D0 = 0, or the error's code
TransferSectors = $FC08C0

;; Reads the first sector of the disk in drive A, or if that can't be started, in drive B.
;; Out: D0 = 0 when <SectorBuffer> has a program to start, and otherwise <BOOT_NO_DRIVE>, <BOOT_UNREADABLE> or
;;   <BOOT_NOT_A_PROGRAM>
LoadBootSector = $FC0A84

;; Reads a disk's first sector, and sees whether it is a program: its words add up to <BOOT_CHECKSUM>.
;; In: A7 = the stack, which after the return address has the drive, a word
;; Out: D0 = 0, <BOOT_UNREADABLE> or <BOOT_NOT_A_PROGRAM>
ReadFirstSector = $FC0ACE

;; Adds words.
;; In: A7 = the stack, which after the return address has `SumFrame`'s arguments
;; Out: D0 = the sum
SumWords = $FC0B3C

;; Reads a word that has its low byte first, at any address, such as those of a disk's first sector.
;; In: A7 = the stack, which after the return address has `SwapFrame`'s argument
;; Out: D0 = the word
GetSwappedWord = $FC0B6C

;; Moves a drive's head to track 0, and so finds out whether there is a drive.
;; In: A7 = the stack, which after the return address has `FloprdFrame`'s arguments, of which only the state and the
;;   drive matter
;; Out: D0 = 0, or the error's code
ResetDrive = $FC0B92

;; The XBIOS call `Floprd`, which reads sectors of one track.
;; In: A7 = the stack, which after the return address has `FloprdFrame`'s arguments
;; Out: D0 = 0, or the error's code
ReadFloppy = $FC0BCE

;; Makes an error's code of the floppy controller's status. The last test is the wrong way round: data that is wrong by
;; its check bytes gives <UsualError>, and a byte that was lost gives <ERROR_CHECK>. The first test never finds
;; anything, as the bit isn't one of <READ_ERRORS>.
;; In: D0 = the status's <READ_ERRORS>
;; Out: FloppyError = the code
;; Out: D1 = the code
SetFloppyError = $FC0CB8

;; Watches the floppy drives while nothing is read, at each vertical blanking: it looks at the write protection of a
;; drive every eighth time, and deselects the drives once the motor has stopped.
WatchDrives = $FC0CE4

;; Begins a call of the floppy driver: keeps the registers, takes the arguments, and moves the head to track 0 if the
;; drive's track isn't known.
;; In: D0 = the code for an error that nothing better is known of; A7 = the stack, which after two return addresses has
;;   `FloprdFrame`'s arguments
;; Out: A1 = the address of the drive's `DriveState`
StartFloppy = $FC0D76

;; Ends a call of the floppy driver that failed.
;; Out: D0 = the error's code
EndWithError = $FC0E04

;; Ends a call of the floppy driver that went well. A last move to the track that the head is on already has the motor
;; stop after a while.
;; Out: D0 = 0
EndFloppy = $FC0E0E

;; Gives the caller of the floppy driver its registers back.
;; In: D0 = the answer
RestoreRegisters = $FC0E28

;; Moves the head to the read's track. Nothing calls this.
SeekWithoutCheck = $FC0E3A

;; Moves the head, without looking whether it is the right track.
;; In: D7 = the track
;; Out: zero = clear if the drive doesn't answer
SeekTrack = $FC0E40

;; Moves the head to the read's track by way of track 0 and <RESEEK_TRACK>, for when the head isn't where it should be.
;; Out: zero = clear if it failed
ReseekTrack = $FC0E5C

;; Moves the head to the read's track, and sees by a sector's header that it is there.
;; Out: zero = clear if it failed
GoToTrack = $FC0E98

;; Moves the head to track 0.
;; Out: zero = clear if it failed
GoToTrack0 = $FC0EC6

;; Runs a command that moves the head, at the drive's step rate, and waits for its end.
;; In: D6 = the command
;; Out: D7 = the floppy controller's status; D6 = 0, or 1 if the drive didn't answer; zero = set if it did
RunFdcCommand = $FC0ED6

;; Stops the floppy controller's command.
;; Out: D7 = the status
StopFdc = $FC0F20

;; Selects the read's drive and side, and gives the floppy controller its track and sector, and the DMA chip the
;; address.
SelectDrive = $FC0F3E

;; Sets port A's <DRIVE_LINES>, and leaves its other lines as they are.
;; In: D0 = the lines
;; Out: D2 = port A's value before
SetDriveLines = $FC0FA2

;; Writes a command to the floppy controller.
;; In: D6 = the command
WriteCommand = $FC0FC8

;; Writes to the floppy controller's or the DMA chip's register that <DmaMode> has selected.
;; In: D7 = the value
WriteFdc = $FC0FD2

;; Reads the register that <DmaMode> has selected.
;; Out: D7 = the value
ReadFdc = $FC0FDC

;; Reads the register that <DmaMode> has selected, the status in every place that calls this.
;; Out: D0 = the value
ReadStatus = $FC0FE6

;; Waits a moment, as the floppy controller needs between two uses.
;; Keeps: D7
WaitForFdc = $FC0FEE

;; Has the only drive stand for both: when a read is for the drive that it doesn't stand for now, <etv_critic>'s routine
;; gets <ERROR_OTHER_DISK>, to ask for the other disk. The read's drive then becomes A.
;; In: A7 = the stack, which after two return addresses has `FloprdFrame`'s arguments
ChooseDisk = $FC1000

;; Notes for the read's drive whether its disk may have been changed. Nothing calls this.
;; In: D0 = 0, <MAYBE_CHANGED> or <SURELY_CHANGED>
MarkDisk = $FC1038

;; Ten bytes that nothing uses, and that aren't a program.
LeftOver = $FC104C

;; Calls <hdv_init>'s routine.
;; Out: D0 = the routine's answer, or <ERROR_NO_DEVICE> if the vector is 0
InitializeDrives = $FC1056

;; Goes to a vector's routine, for a drive that isn't a floppy drive.
;; In: A7 = the stack, which has the vector, a long, over the caller's return address
;; Out: D0 = the routine's answer, or <ERROR_NO_DEVICE> if the vector is 0
CallOrFail = $FC105C

;; Goes to a vector's routine, or returns if the vector is 0.
;; In: A7 = the stack, which has the vector, a long, over the caller's return address; D0 = the answer if the vector is
;;   0
;; Out: D0 = the routine's answer
CallVector = $FC105E

;; Calls <swv_vec>'s routine, for <GetDriveState>.
;; Out: D0 = the routine's answer, or 0
CallSwitchVector = $FC1066

;; Calls <hdv_bpb>'s routine.
;; Out: D0 = the routine's answer, or 0
CallParameters = $FC1070

;; Calls <hdv_rw>'s routine.
;; Out: D0 = the routine's answer, or <ERROR_NO_DEVICE>
CallReadWrite = $FC107A

;; Calls <hdv_boot>'s routine.
;; Out: D0 = the routine's answer, or <ERROR_NO_DEVICE>
CallBoot = $FC1082

;; Calls <hdv_mediach>'s routine.
;; Out: D0 = the routine's answer, or 0
CallMediaChange = $FC108A

;; Sets everything up for the picture and draws its background. Then it tries to start from a disk, says what to do, and
;; waits for the OK box or Return to try again, without end.
ShowTitle = $FC1094

;; <Boxes> for the monochrome picture.
MonochromeBoxes = $FC138C

;; <Boxes> for the color picture.
ColorBoxes = $FC139C

;; The monochrome pictures, in `Picture`'s order.
MonochromePictures = $FC13AC

;; The color pictures, in `Picture`'s order.
ColorPictures = $FC13C0

;; The picture's part of the vertical blanking interrupt: the screens, the pointer, the colors and the sound.
DoPictureWork = $FC13D4

;; Has the two screens change places, if <FlipRequest> says so. The Shifter takes the address at its next picture.
;; Keeps: D1-D7, A0-A6
FlipScreens = $FC13F6

;; Shows the screen that was drawn on, with the pointer.
ShowDrawnScreen = $FC1428

;; Has the screens change places, and waits until they have.
RequestFlip = $FC1434

;; Ends the sound list that plays, without silencing the sound chip.
StopSound = $FC1448

;; Goes on with a sound list, at each vertical blanking: it sets registers up to the next wait. A list has pairs of a
;; register and a value, and the commands from <SOUND_SET> on. This is what the XBIOS call `Dosound` does in TOS.
PlaySound = $FC1464

;; The sound with a message: a tone on voice A that fades away.
BellSound = $FC1504

;; The sound for a click outside the message: <BellSound>, but shorter.
ErrorSound = $FC1522

;; Makes the shapes of the drive, the disk and the drive's shadow, which the pictures use.
MaskShapes = $FC1540

;; The monochrome screen without a message: the menu bar over a gray of dots.
MonochromeBackground = $FC1566

;; The monochrome message for when there is no drive.
MonochromeConnect = $FC15A2

;; The monochrome message for a disk that can't be read or has no program to start.
MonochromeInsert = $FC15D2

;; The monochrome box, with the shadows in it.
MonochromeBox = $FC1602

;; The paper that the first two lines of the monochrome message are on.
MonochromePaper = $FC1688

;; The rest of the monochrome message: a cable, the second paper with its text, the drive, the disk and the OK box.
MonochromeRest = $FC16A2

;; The monochrome OK box.
MonochromeOkUp = $FC1800

;; The monochrome OK box, pressed.
MonochromeOkDown = $FC182E

;; "OK" for the monochrome OK box, 16 by 12 dots.
TallOk = $FC1850

;; The color screen without a message: rows of Atari's sign, each sign in another color, under the menu bar. The first
;; row is drawn. The second, and then every other one, is the row above moved half a sign to the left, and the rest are
;; the row two above moved a whole one. A sign in the next color, or half of it, fills each at its end.
ColorBackground = $FC1868

;; The color message for when there is no drive. <HiddenText> is covered again at once.
ColorConnect = $FC1A40

;; The color message for a disk that can't be read or has no program to start.
ColorInsert = $FC1A84

;; The color box: the background shows through its dots. It has the shadows in it.
ColorBox = $FC1AC8

;; The paper that the first two lines of the color message are on.
ColorPaper = $FC1BCA

;; The rest of the color message: a cable, the second paper with its text, the drive, the disk and the OK box.
ColorRest = $FC1BE4

;; The color OK box.
ColorOkUp = $FC1D16

;; The color OK box, pressed.
ColorOkDown = $FC1D44

;; "OK" for the color OK box, 16 by 7 dots.
SmallOk = $FC1D72

;; Atari's sign, 40 by 23 dots.
AtariSign = $FC1D80

;; A pattern of single dots, two lines.
Dots = $FC1E0A

;; The disk's outline: for each line the columns before the piece and its width, up to a width of 0.
DiskOutline = $FC1E0E

;; The disk, 48 by 34 dots.
Disk = $FC1E5A

;; The drive's outline.
DriveOutline = $FC1F26

;; The disk drive, 64 by 74 dots.
Drive = $FC1FBC

;; The drive's shadow's outline.
DriveShadowOutline = $FC220C

;; The menu bar. No menu comes down from it.
MenuText = $FC228A

;; The first line for a drive that isn't there.
ConnectText1 = $FC22A1

;; The second line for a drive that isn't there.
ConnectText2 = $FC22B8

;; The first line for a disk without a program.
InsertText1 = $FC22D0

;; The second line for a disk without a program.
InsertText2 = $FC22E6

;; The first line of what to do then.
ClickText1 = $FC22FC

;; The second line of what to do then.
ClickText2 = $FC2314

;; The third line of what to do then.
ClickText3 = $FC232D

;; The fourth line of what to do then.
ClickText4 = $FC2348

;; Two lines of small print, 96 by 16 dots, that <ColorConnect> and <ColorInsert> draw where their second paper then
;; covers them.
HiddenText = $FC235E

;; The font for color, 8 lines of 8 by 8 dots for 38 letters: a byte of each letter, and then the next line. The letters
;; are those of the <MenuText> and the others, and after them j and a blank.
SmallFont = $FC241E

;; The font for monochrome, 14 lines of 36 letters.
TallFont = $FC254E

;; Draws a picture on the screen at <DrawnScreen>.
;; In: A0 = the address of the picture's list of commands
DrawPicture = $FC2746

;; Goes on with the next command of a picture's list.
;; In: A0 = the command's address; A6 = <BlockParameters>
NextCommand = $FC274C

;; The commands' routines, in `Draw`'s order.
DrawCommands = $FC2754

;; `EndPicture`: returns to <DrawPicture>'s caller.
EndList = $FC2790

;; `Part`: goes to another list. The place in this one waits on the stack.
DrawPart = $FC2792

;; `EndPart`: goes on after the `Part` command that this list was called by.
ReturnFromPart = $FC2798

;; `HorizontalLine`: a box with a height of 1.
DrawHorizontalLine = $FC279E

;; `VerticalLine`: a box with a width of 1.
DrawVerticalLine = $FC27C4

;; `Box`. With the operations of a solid color, a plane is all zeros or all ones, and there is no source.
DrawBox = $FC27EA

;; `PatternedBox`. The source is one word of ones that is read again and again, and the pattern masks it.
DrawPatternedBox = $FC280E

;; `Bitmap`.
DrawBitmap = $FC2860

;; Draws a bitmap, from the place in it that is already in the block's parameters.
DrawFromBitmap = $FC2868

;; `MixedBitmap`.
DrawMixedBitmap = $FC28A2

;; Draws a part of a bitmap, which no picture has.
DrawBitmapPart = $FC28E0

;; `CopyArea`. The source is the screen itself, with all of its planes.
DrawCopyArea = $FC28EC

;; `DottedBox`.
DrawDottedBox = $FC2942

;; `DottedShape`.
DrawDottedShape = $FC2992

;; Copies the block to <DrawnScreen>, and goes on with the list.
;; In: A0 = the next command's address; A6 = <BlockParameters>, but for the target
DrawOnScreen = $FC29DE

;; A line of ones, the source of a box.
AllOnes = $FC2A14

;; `FillShape`: draws the pieces of an outline, one line of ones after the other, in memory with one plane.
DrawFilledShape = $FC2A16

;; `Text`: draws the letters of a text, each as a bitmap out of the font, whose line has all letters side by side.
DrawText = $FC2A76

;; Copies a block of dots, as the line A call `BITBLT` does in TOS.
;; In: A6 = the address of the block's parameters (`Blit`)
;; Out: A6 = the address after them
CopyBlock = $FC2B1A

;; The routines for a line of one word from a source of one word: by the two lowest bits of the case, a shift to the
;; right and one of eight or more.
WordReaders = $FC2C54

;; The routines for a line, by the case: the one for its first word, and the one for the next. The last eight are for a
;; source that has another number of words in a line than the target.
LineReaders = $FC2C64

;; The rest of <CopyBlock>: copies the block a plane at a time.
;; In: A6 = the end of the block's parameters; A3, A4 = the routines from <LineReaders> or <WordReaders>, or
;;   <EndWordLine> in A3 for lines of one word; D2-D4, D6 = as the routines need them
CopyPlanes = $FC2CE4

;; The routines of the operations, by `Raster`'s numbers. Six of them have one; the others have the address of
;; <RasterClear>'s first instruction.
RasterRoutines = $FC2D74

;; Does an operation that needs no source for a plane. One of them, 5, leaves the target as it is.
FillPlane = $FC2DB4

;; Makes the masks for a line's first and last word.
;; Out: D6 = the mask for the first word in the low half, and for the last word in the high half
MakeMasks = $FC2DDE

;; <LastMasks> from one entry earlier: the ones of the dots before a column. The mask of a first word is an entry's
;; opposite.
LineMasks = $FC2E00

;; The ones of the dots up to a column.
LastMasks = $FC2E02

;; Finds the word of the source that has a dot.
;; In: D0 = the column; D1 = the line
;; Out: A0 = the word's address; D3 = the bytes of a line
FindSource = $FC2E22

;; Finds the word of the target that has a dot.
;; In: D0 = the column; D1 = the line
;; Out: A1 = the word's address; D3 = the bytes of a line
FindTarget = $FC2E38

;; Reads the pattern's word for a line, before the line's first word.
;; Out: D7 = the pattern's word
ReadPattern = $FC2E50

;; Reads a line's only word, for a shift to the left.
ReadWordLeft = $FC2E6C

;; Reads a line's only word, for a shift to the right.
ReadWordRight = $FC2E74

;; Reads the first two words of a line, from the end to the start, for a shift to the right.
StartBackwardRight = $FC2E7C

;; Reads the first two words of a line, from the end to the start, for a shift to the left.
StartBackwardLeft = $FC2E8E

;; Reads the first two words of a line, from the start to the end, for a shift to the right.
StartForwardRight = $FC2EA0

;; Reads the first two words of a line, from the start to the end, for a shift to the left.
StartForwardLeft = $FC2EB2

;; Reads a line's next word, from the end to the start, for a shift to the right.
ReadBackwardRight = $FC2EC4

;; Reads a line's next word, from the end to the start, for a shift to the left.
ReadBackwardLeft = $FC2ED4

;; Reads a line's next word, from the start to the end, for a shift to the right.
ReadForwardRight = $FC2EE4

;; Reads a line's next word, from the start to the end, for a shift to the left.
ReadForwardLeft = $FC2EF4

;; Goes on in a line whose last word needs one more of the source, for <ReadBackwardRight>.
NextBackwardRight = $FC2F04

;; Goes on in a line whose last word needs one more of the source, for <ReadBackwardLeft>.
NextBackwardLeft = $FC2F12

;; Goes on in a line whose last word needs one more of the source, for <ReadForwardRight>.
NextForwardRight = $FC2F20

;; Goes on in a line whose last word needs one more of the source, for <ReadForwardLeft>.
NextForwardLeft = $FC2F2E

;; Goes on in a line whose last word needs no more of the source, for <ReadBackwardRight>.
NextBackwardRightShort = $FC2F3C

;; Goes on in a line whose last word needs no more of the source, for <ReadBackwardLeft>.
NextBackwardLeftShort = $FC2F42

;; Goes on in a line whose last word needs no more of the source, for <ReadForwardRight>.
NextForwardRightShort = $FC2F48

;; Goes on in a line whose last word needs no more of the source, for <ReadForwardLeft>.
NextForwardLeftShort = $FC2F4E

;; Has a line's last word written: the one in the high half of D0.
WriteOtherHalf = $FC2F52

;; Has a line's last word written, from D0.
WriteLast = $FC2F54

;; Goes to the next line of the plane, after a line of more than one word.
EndLine = $FC2F5C

;; Goes to the next line of the plane, or returns after the last.
EndWordLine = $FC2F62

;; Has a line's first word written, for an operation without a source.
FillFirst = $FC2F76

;; Has a line's next word written, for an operation without a source.
FillWord = $FC2F7A

;; Goes on in a line, for an operation without a source.
FillNext = $FC2F7E

;; Goes to the next line of the plane, for an operation without a source.
EndFillLine = $FC2F8A

;; Goes to the next line of the plane, or returns after the last, for an operation without a source and lines of one
;; word.
EndFillWordLine = $FC2F90

;; <Raster::CLEAR>, and what every operation without a routine comes out as, but <Raster::KEEP>. This routine and the
;; next ones each have their `RasterPart`s at the same distances from Whole, with bytes between them that nothing runs.
RasterClear = $FC2F9E

;; <Raster::REPLACE>.
RasterReplace = $FC2FBE

;; <Raster::ERASE>.
RasterErase = $FC2FE4

;; <Raster::PAINT>.
RasterPaint = $FC3006

;; <Raster::INVERSE>.
RasterInverse = $FC3026

;; <Raster::SET>.
RasterSet = $FC3048

;; Sets the routines for the mouse and the first pointer.
StartPointer = $FC3066

;; What <ButtonRoutine> leads to: nothing is done with the buttons.
NoButtonRoutine = $FC30B4

;; Takes a report of the mouse's movement, in the keyboard's interrupt: the buttons, and the mouse's place, which it
;; keeps on the screen.
;; In: A0 = the report's address
HandleMouse = $FC30B6

;; Keeps a place on the screen.
;; In: D0 = the column; D1 = the line
;; Out: D0 = the column; D1 = the line
KeepOnScreen = $FC318A

;; Draws the pointer, and keeps what is under it in <SavedDots>. A pointer over an edge of the screen is drawn in part.
;; In: D0 = the column of the dot that points; D1 = its line
DrawPointer = $FC31B8

;; The routines that draw the pointer's lines, by the words that it is in: both, only the right one, or only the left
;; one.
PointerWriters = $FC3288

;; Draws the pointer in a plane, by the mask's and the shape's bits for it, and goes on with the next. This is the rest
;; of <DrawPointer>.
;; In: D0 = the plane; D2 = the planes left
DrawPlane = $FC32A0

;; Draws the pointer's lines in two words of the screen.
WriteBoth = $FC32F0

;; Draws the pointer's lines in the right word, at the screen's left edge.
WriteRight = $FC330C

;; Draws the pointer's lines in the left word, at the screen's right edge.
WriteLeft = $FC331C

;; Puts a line of the mask in D0 and one of the shape in D1, for a pointer that starts eight dots or more into a word:
;; they are shifted from the right word to the left by D6 dots.
ShiftLeft = $FC3330

;; Puts a line of the mask in D0 and one of the shape in D1, for a pointer that starts less than eight dots into a word:
;; they are shifted from the left word to the right by D6 dots.
ShiftRight = $FC333E

;; Mixes a line for a plane where the mask's color and the shape's have a 0.
MixClearClear = $FC3350

;; Mixes a line for a plane where the mask's color has a 1 and the shape's a 0.
MixSetClear = $FC335A

;; Mixes a line for a plane where the mask's color has a 0 and the shape's a 1.
MixClearSet = $FC3362

;; Mixes a line for a plane where both colors have a 1.
MixSetSet = $FC336A

;; Puts back what was under the pointer, if it is on the screen.
RemovePointer = $FC3370

;; Takes the pointer from the screen, until <ShowPointer> is called as often as this.
;; Keeps: A6
HidePointer = $FC3414

;; Shows the pointer again, if it was hidden once.
;; Keeps: A6
ShowPointer = $FC343A

;; Has the pointer drawn at another place at the next vertical blanking.
;; In: D0 = the column; D1 = the line
MovePointer = $FC346C

;; Draws the pointer at its new place, at a vertical blanking.
MovePointerNow = $FC347C

;; Takes over the shape at <PointerShape>.
SetPointerShape = $FC34BA

;; Finds out which of the <Boxes> the pointer is in, as the mouse moves.
;; In: D0 = the column; D1 = the line
;; Out: PointerOver = the boxes
FindBox = $FC352E

;; The arrow.
ArrowShape = $FC3584

;; The bee, which means that the program is busy.
BeeShape = $FC35CE

;; Sends a byte to the keyboard, when there is room for it.
;; In: D1 = the byte
;; Keeps: D7
SendByte = $FC3618

;; Sends bytes to the keyboard.
;; In: A2 = the bytes' address; D2 = their number, less one
SendCommands = $FC3630

;; Sets up the 68901 and the serial chips, and sends the keyboard two lots of commands. They are meant to be those of
;; <KeyboardCommands>, but the program takes the bytes there for the commands' address. So the first lot comes from
;; $01080B, in the memory of the title picture's screen, which is still all zeros, and the second from $0B0101, past the
;; end of a 520ST's memory. That does no harm: the keyboard is left as its own start has set it, and reports the mouse's
;; movement and its buttons as the program needs.
StartKeyboard = $FC363A

;; What the routines for the reports lead to that the program doesn't use.
NoReportRoutine = $FC3720

;; Commands for the keyboard, which it never gets (<StartKeyboard>): a reset ($80, $01), relative mouse reports ($08), a
;; threshold of one step on both axes ($0B, $01, $01), a 0, and the mouse's buttons reported as the mouse's, not as keys
;; ($07, $00). The last byte is not used.
KeyboardCommands = $FC3722

;; The interrupt for a byte from the keyboard.
SerialInterrupt = $FC372C

;; Takes a byte from the keyboard: a key, or a byte of a report. Once a report is whole, its routine is called.
ReadKeyboard = $FC3764

;; The reports of several bytes, by <ReportKind> from 1 on: the state, the mouse's place, its movement, the time and
;; both joysticks.
ReportKinds = $FC3886

;; Takes the byte of a report of one joystick.
;; In: D0 = the byte
TakeJoystick = $FC38C2

;; Takes a key. Only Return matters, and only until the next key or its own release.
;; In: D0 = the key's code
TakeKey = $FC38E2

;; The colors' bits for the planes, by their numbers: each is its own number here.
ColorBits = $FC38EE

;; Finds the word of the screen that has a dot, as a distance from the screen's start.
;; In: D0 = the column; D1 = the line
;; Out: D0 = the column in the word; D1 = the distance
;; Keeps: D2, D3
FindDot = $FC390E

;; How far to shift a column for the bytes to its word, by the planes from 0 to 4: 0 where no screen has that many. The
;; last byte is not used.
PlaneShifts = $FC3936

;; Sets the color picture's colors: three that stay, the one behind the signs, and then 12 of the <RainbowColors>.
SetColors = $FC393C

;; Changes the color picture's colors every <COLOR_TICKS> vertical blankings: the colors of the signs move on by one
;; sign, and the color behind them goes from one of the <BackgroundColors> to the next.
CycleColors = $FC3978

;; Colors 0 to 2: gray, black and white.
FixedColors = $FC39DE

;; Color 3, behind the signs, for each of <COLOR_CHANGES>.
BackgroundColors = $FC39E4

;; The colors of the signs, colors 4 to 15, which are twelve in a row from here. The place of the first moves back by
;; one with each change, and the last twelve are the first again.
RainbowColors = $FC3B4C

;; The ROM's end is not used.
FreeSpace = $FC3CCC

