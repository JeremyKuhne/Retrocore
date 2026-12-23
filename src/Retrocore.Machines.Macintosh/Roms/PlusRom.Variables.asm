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

;; The debugger that system errors can enter: an interrupt that the ROM doesn't expect always, and the others while bit
;; 6 of its high byte is set. Bit 7 is set while a system error is shown, and <DebuggerFlag> has the startup's bit.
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

;; The tick the mouse's button last went up or down at.
MouseButtonTicks = $016E

;; The mouse's button, in bit 7: 0 while it is down. A byte.
MouseButton = $0172

;; The key that repeats while it is held, or 0: a word.
RepeatingKey = $0184

;; How many entries the unit table has room for: a word.
;; Also: UnitNtryCnt (MACTN86)
UnitCount = $01D2

;; The IWM's first address, <IwmBase>.
;; Also: IWM (INSIDEMAC3)
IwmAddress = $01E0

;; The keyboard driver's routine that the vertical blanking's handler calls twice a second, or 0.
KeyboardTask = $021A

;; The alarm's state: a byte. Bit 7 is clear while the Apple menu's title is inverted, bit 6 asks for a beep, bit 5 is
;; cleared each second to have <FlashAlarm> look, and bits 1 and 0 are clear when the alarm has gone off.
AlarmState = $021F

;; The events that a flush of the event queue, the FlushEvents trap, may remove: a word.
RemovableEvents = $025E

;; A table of the low memory that belongs to one program, which <StartSystem> makes.
ProgramMemoryTable = $0286

;; The routine that the event manager calls for the alarm, <FlashAlarm>.
AlarmHook = $029A

;; The address of the first of the drive speed's bytes, which are among the sound's words at the end of memory.
SpeedBytes = $0312

;; A routine told of each new application heap, or 0.
;; Also: IAZNotify (MACTN87)
HeapNotify = $033C

;; The File Manager's variables, which <InitFileSystem> clears: 81 words from here.
FileVariables = $0340

;; Of the File Manager's variables, what it sets to 2 at the start: a word.
FileVariable034C = $034C

;; The top of the File Manager's own stack.
FileStack = $036A

;; The working directories' control blocks, after a word with their size.
WorkingDirectories = $0372

;; The cache for the volumes' bitmaps.
BitmapCache = $0378

;; The cache for the volumes' other blocks.
VolumeCache = $037C

;; The cache for the catalogs and extents.
CatalogCache = $0380

;; The directories that the File Manager also looks for a file in, as a table: how many bytes are for it, and then for
;; each directory its volume, a word, and its number, a long. The word before it is how far a search is.
SearchPath = $0386

;; The routine the File Manager calls when a volume's disk isn't in a drive, <AskForDisk>.
DiskSwitchHook = $03EA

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

;; Nonzero when the mouse has moved since the cursor was drawn: a byte. The startup sets this byte and
;; <CursorFollows>.
CursorMoved = $08CE

;; Nonzero to have the cursor follow the mouse: a byte.
CursorFollows = $08CF

;; Whether the mouse's fast movements are doubled: a byte.
MouseScaling = $08D3

;; The bits of the mouse's position that are kept, as a point: all, or fewer for a grid.
MouseGrid = $08D6

;; The routine that the vertical blanking's handler calls to move the cursor.
CursorTask = $08EE

;; Nonzero until the Window Manager is set up: a byte.
NoWindows = $08F2

;; The name of the scrap's file, which <ScrapName> points at: 16 bytes.
ScrapNameText = $0970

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

;; Where TextEdit starts when it breaks a text into lines again: a byte, 0 for the start of the selection.
LineBreakStart = $0BA5

;; A word the startup clears, and nothing else in the ROM uses.
Variable0BAC = $0BAC
