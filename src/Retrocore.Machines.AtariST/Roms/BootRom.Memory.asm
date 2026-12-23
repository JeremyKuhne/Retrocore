; retrocore: style=strict
;; THE FIRST ATARI ST'S BOOT ROM: THE MEMORY
;;
;; The program's own variables, which start after the stack's and the first sector's room. The system's variables, which
;; other programs can use, are in SystemVariables.asm. BootRom.asm describes the program as a whole.

; The floppy disks.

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

; The keyboard.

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
Joystick0Report = JoystickReport + 1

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

; The title picture.

;; The address of <ColorPictures> or <MonochromePictures>: a long.
Pictures = $11D2

;; Two boxes that <FindBox> looks for the pointer in, the message's and in it the OK box's inner part: each has its
;; first and last column and its first and last line, words.
Boxes = $11D6

;; The second of the <Boxes>.
InnerBox = Boxes + 8

;; Which of the <Boxes> the pointer is in: <IN_OUTER_BOX_BIT> and <IN_INNER_BOX_BIT>. A byte.
PointerOver = $11E6

;; The parameters of the block to copy (<Blit>).
BlockParameters = $11E8

;; The address of the pointer's shape (<PointerHeader>), for <SetPointerShape>: a long.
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

; The pointer.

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

; What <MaskShapes> draws, for the pictures.

;; The disk's outline, filled: 36 lines of 6 bytes.
DiskMask = $1418

;; The drive's outline, filled: 74 lines of 8 bytes.
DriveMask = $14F0

;; The drive's shadow: 62 lines of 8 bytes.
DriveShadow = $1740

; The texts, the sounds and the colors.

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

; The drives.

;; Whether each drive's disk may have been changed: two bytes, 0, <MAYBE_CHANGED> or <SURELY_CHANGED>.
DiskChanged = $1946

;; The two drives' parameters (<Bpb>).
DriveBpbs = $1948

;; The drive that the only drive stands for now: a word.
SharedDrive = $19A8

;; What <ResetDrive> answered for each drive: two words, 0 for a drive that is there.
DriveErrors = $19AA
