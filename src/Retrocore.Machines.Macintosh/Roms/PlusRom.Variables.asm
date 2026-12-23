; retrocore: style=strict
;; Low memory that the Macintosh Plus's ROM keeps and *Inside Macintosh*'s Volumes III and IV don't list
;;
;; The names are this source's own, for how the ROM uses each. The documented ones are in `LowMemory.asm` and
;; `LowMemory128KRom.asm`. Where no size is given, a variable is a long.

;; The bytes in a line of the screen: a word.
;; Also: screenRow (MACTN87)
ScreenRow = $0106

;; The lowest the stack pointer has been, which the vertical blanking's handler follows, or 0 for it not to.
StackLow = $0110

;; The debugger that system errors can enter: an interrupt that the ROM doesn't expect always, and the others by its
;; high byte, which has flags (<DebuggerFlag>).
Debugger = $0120

;; Nonzero while the disk driver reads to compare with memory: a byte. The startup clears the long here.
ComparingRead = $012C

;; The last speed the disk driver set for a 400K drive, or -1 for none: a word.
LastDriveSpeed = $0138

;; A routine the disk driver calls, or 0 for none.
DiskHook = $013E

;; The memory that the event queue's entries are in.
EventBuffer = $0146

;; The event queue's entries less one: a word.
EventLimit = $0154

;; The System file's version, which its own code sets: a word.
SystemVersion = $015A

;; Bit 7 is clear while the windows that a system error's alert was over have yet to be drawn again, which the event
;; manager does: a byte.
AlertUncovered = $015D

;; The tick the mouse's button last went up or down at.
MouseButtonTicks = $016E

;; The mouse's button, in bit 7: 0 while it is down. A byte.
MouseButton = $0172

;; The keys that are held, a bit each by the key's code: 16 bytes.
KeysHeld = $0174

;; The key that repeats while it is held, its code and its character, or 0: a word.
RepeatingKey = $0184

;; The tick that <RepeatingKey> went down at.
KeyDownTicks = $0186

;; The tick that <RepeatingKey> went down or last repeated at.
KeyRepeatTicks = $018A

;; How many entries the unit table has room for: a word.
;; Also: UnitNtryCnt (MACTN86)
UnitCount = $01D2

;; The IWM's first address, <IwmBase>.
;; Also: IWM (INSIDEMAC3)
IwmAddress = $01E0

;; Nonzero when the keyboard has answered since <KeyboardTask> last looked: a byte.
KeyboardAnswered = $0216

;; Nonzero while the next key is the keypad's: a byte.
KeypadKey = $0217

;; Nonzero until the keyboard has told its model number: a byte.
KeyboardModelAwaited = $0218

;; The keyboard driver's routine that the vertical blanking's handler calls every 32 ticks, or 0.
KeyboardTask = $021A

;; The alarm's state: a byte. Bit 7 is clear while the Apple menu's title is inverted, bit 6 asks for a beep, bit 5 is
;; cleared each second to have <FlashAlarm> look, and bits 1 and 0 are clear when the alarm has gone off.
AlarmState = $021F

;; The events that <FlushEvents> may remove: a word.
RemovableEvents = $025E

;; Nonzero while the sound driver plays: a byte.
SoundPlaying = $027E

;; A table of the low memory that belongs to one program, which <StartSystem> makes.
ProgramMemoryTable = $0286

;; What has serial port A now, as <PortBUse> has it for port B: a byte.
PortAUse = $0290

;; The routine that the event manager calls for the alarm, <FlashAlarm>.
AlarmHook = $029A

;; The routine that turns a key of the keyboard into a character, or 0, which <TranslateKey> calls. The System file
;; sets it, and the *Macintosh Technical Notes* (MACTN87) have the name.
Key1Trans = $029E

;; The routine that turns a key of the keypad into a character, or 0.
Key2Trans = $02A2

;; The lines of the SCC's channel A at its last external or status interrupt: a byte.
SccLinesA = $02CE

;; The lines of the SCC's channel B at its last external or status interrupt: a byte.
SccLinesB = $02CF

;; What the keyboard driver posts as the character of a key that has none, or, below 0, to have it post nothing: a
;; byte. It is $FF from the start, and the driver sets it to that again when it posts such a key.
NoCharacter = $02F9

;; The address of the first of the drive speed's bytes, which are among the sound's words at the end of memory.
SpeedBytes = $0312

;; A routine that <DrawAlertBox> goes to once instead of drawing a system error's alert, or not above 0 for none. Its
;; top bit is set when it has.
AlertHook = $0334

;; A routine that <EjectDrive> asks first whether it is to eject a disk, or not above 0 for none.
EjectHook = $0338

;; A routine told of each new application heap, or 0.
;; Also: IAZNotify (MACTN87)
HeapNotify = $033C

;; The File Manager's variables, which <InitFileSystem> clears: 81 words from here.
FileVariables = $0340

;; Nonzero while the call that the File Manager runs is asynchronous: a byte.
FileCallAsynchronous = $0342

;; Nonzero for a call that writes out what a file or a volume has changed and keeps it open, and 0 for one that closes
;; it: a byte.
KeepsOpen = $0346

;; Of the File Manager's variables, nonzero to have asynchronous calls wait for their end too: a byte. Nothing in the
;; ROM sets it.
FileCallsWait = $0349

;; Nonzero while the volume that is being mounted has a new control block, which goes again when that fails: a byte. It
;; is 0 once the disk turned out to be of a volume that was mounted already.
NewVolume = $034A

;; For the calls that eject a disk or put a volume offline, a byte: 0 to eject the disk, $FF to leave the drive alone,
;; and 1 to have the volume offline and tell the driver.
OnlyOffline = $034B

;; Of the File Manager's variables, what it sets to 2 at the start: a word.
FileVariable034C = $034C

;; The top of the File Manager's own stack.
FileStack = $036A

;; The working directories' control blocks, after a word with their size.
WorkingDirectories = $0372

;; The File Manager's flags: a byte. Bit 6 is set to have no call search <SearchPath>, and bit 5 for the call that runs.
FileFlags = $0376

;; Nonzero to have the catalogs' cache write its changed buffers without first looking whether enough others are free: a
;; byte. It is cleared at each call's end.
CacheChecksOff = $0377

;; The cache for the volumes' bitmaps.
BitmapCache = $0378

;; The cache for the volumes' other blocks.
VolumeCache = $037C

;; The cache for the catalogs and extents.
CatalogCache = $0380

;; The default volume's reference number, or that of the working directory which a program made the default: a word.
DefaultNumber = $0384

;; The address of a table of the directories that the File Manager also looks for a file in: how many bytes are for it,
;; and then for each directory its volume, a word, and its number, a long. The word before it is how far a search is.
SearchPath = $0386

;; The File Manager's last error that the caller didn't get as it was: one of its own, above 0, for which the caller got
;; <ERROR_INTERNAL>, or what kept it from mounting a volume. A word.
InternalFileError = $0392

;; The File Manager's own parameter block for calls of the disk's driver: <IO_PARAM_BYTES>.
DiskParameters = $03A4

;; A routine that the File Manager calls at the start of each call, or not above 0 for none.
FileCallHook = $03E2

;; A routine that the File Manager calls at the end of each call, or not above 0 for none.
FileDoneHook = $03E6

;; The routine the File Manager calls when a volume's disk isn't in a drive, <AskForDisk>.
DiskSwitchHook = $03EA

;; The volume control block of the volume that the File Manager's last call used, for <AskForDisk>.
CallVolume = $03EE

;; Eight routines that draw and hide the cursor, set from <CursorVectors>.
CursorRoutines = $0800

;; Of <CursorRoutines>, the one that shows the cursor.
ShowCursorRoutine = $0804

;; Of <CursorRoutines>, the one that hides the cursor in a rectangle.
ShieldCursorRoutine = $0808

;; The mouse's position by its movements, as a point.
MouseMoved = $0828

;; The mouse's position as it is, a point.
MouseRaw = $082C

;; The mouse's position after the screen's edges and the grid, a point.
MousePosition = $0830

;; The rectangle the cursor stays in: 8 bytes.
CursorLimits = $0834

;; Where the cursor is on the screen: a rectangle 32 columns wide, or all 0: 8 bytes.
CursorRect = $083C

;; The cursor's image, 16 words, which is inverted on the screen after <CursorMask> has been cleared.
CursorImage = $0844

;; The cursor's mask, 16 words.
CursorMask = $0864

;; The point of the cursor's image that is at the mouse: down and across, words.
CursorHotSpot = $0884

;; The screen's address of <CursorRect>'s first long.
CursorAddress = $0888

;; What is on the screen under the cursor, a long for each of its lines: 64 bytes.
CursorSaved = $088C

;; Nonzero while the cursor is on the screen: a byte.
CursorDrawn = $08CC

;; Nonzero while a routine changes the cursor, for the vertical blanking's to leave it alone: a byte.
CursorBusy = $08CD

;; Nonzero when the mouse has moved since the cursor was drawn: a byte. The startup sets this byte and
;; <CursorFollows>.
CursorMoved = $08CE

;; Nonzero to have the cursor follow the mouse: a byte.
CursorFollows = $08CF

;; How often the cursor has been hidden and not shown again, below 0: a word.
CursorLevel = $08D0

;; Nonzero while the cursor is hidden until the mouse moves: a byte.
CursorObscured = $08D2

;; Whether the mouse's fast movements are doubled: a byte.
MouseScaling = $08D3

;; The bits of the mouse's position that are kept, as a point: all, or fewer for a grid.
MouseGrid = $08D6

;; What is added to the mouse's position after <MouseGrid>, a point, or 0. Nothing in the ROM sets it.
MouseOffset = $08DA

;; The routine that the vertical blanking's handler calls to move the cursor.
CursorTask = $08EE

;; Nonzero until the Window Manager is set up: a byte.
NoWindows = $08F2

;; Nonzero until QuickDraw is set up: a byte.
NoQuickDraw = $08F3

;; The name of the scrap's file, which <ScrapName> points at: 16 bytes.
ScrapNameText = $0970

;; Code that <AskForDisk> makes to repeat a call: its trap word and a return.
RepeatedTrap = $0B00

;; The address of the drive speed's bytes that the disk driver writes, which the startup sets as <SpeedBytes>.
SpeedBytesInUse = $0B0A

;; The drives that can be started from, a bit each by number, which the ones that failed lose: a word.
StartupDrives = $0B0E

;; What the computer has: a byte. Bit 7 is set for a SCSI controller.
;; Also: HWCfgFlags (GMFH)
HardwareFlags = $0B22

;; The variables for the tasks that a program has run after a while: 8 bytes and the tasks' queue.
TimeManager = $0B30

;; The driver of the drive being started from: a word.
StartupDriver = $0B34

;; A5 and A6 while an 'INIT' resource runs: 8 bytes.
StartupRegisters = $0B36

;; The width added to each space when the fonts' widths were last looked up, or -1 to have them looked up again.
LastExtraSpace = $0B4C

;; Where TextEdit starts when it breaks a text into lines again: a byte, 0 for the start of the selection.
LineBreakStart = $0BA5

;; A word the startup clears, and nothing else in the ROM uses.
Variable0BAC = $0BAC
