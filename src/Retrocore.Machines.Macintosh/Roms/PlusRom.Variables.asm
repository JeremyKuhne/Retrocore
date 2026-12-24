; retrocore: style=strict
;; Low memory that the Macintosh Plus's ROM keeps and *Inside Macintosh*'s Volumes III and IV don't list
;;
;; The names are this source's own, for how the ROM uses each. The documented ones are in `LowMemory.asm` and
;; `LowMemory128KRom.asm`. Where no size is given, a variable is a long. The 64K ROM's source uses this file too, and
;; keeps what only that ROM has in `Rom64K.Variables.asm`.

;; The bytes in a line of the screen: a word.
;; Also: screenRow (MACTN87)
ScreenRow = $0106

;; The lowest the stack pointer has been, which the vertical blanking's handler follows, or 0 for it not to.
StackLow = $0110

;; The debugger that system errors can enter: an interrupt that the ROM doesn't expect always, and the others by its
;; high byte, which has flags (<DebuggerFlag>).
Debugger = $0120

;; Where the disk's driver goes on, when it has waited or its work with the drive is done.
DiskResume = $0124

;; While <GiveModemCharacters> runs, where it returns to: its own characters are on the stack.
ModemReturn = $0128

;; Nonzero while the disk driver reads to compare with memory: a byte. The startup clears the long here.
ComparingRead = $012C

;; Not 0 to have <LoadSeg> call the debugger before the segment's routine runs: a byte.
BreakOnLoad = $012D

;; The address of the disk driver's variables, a <DiskVariable>.
DiskVariables = $0134

;; The last speed the disk driver set for a 400K drive, or -1 for none: a word.
LastDriveSpeed = $0138

;; What the stack pointer is when the bytes that the disk's driver took from serial port A meanwhile are off the stack.
PolledBytesEnd = $013A

;; A routine the disk driver calls, or 0 for none.
DiskHook = $013E

;; The disk driver's last error: a word. <GoToTrackNow> and the like wait here until a routine is done, but not in the
;; Macintosh Classic's ROM, and formatting a disk keeps its results here.
;; Also: DskErr (INSIDEMAC2)
DriverError = $0142

;; The memory that the event queue's entries are in.
EventBuffer = $0146

;; The event queue's entries less one: a word.
EventLimit = $0154

;; The System file's version, which its own code sets: a word.
SystemVersion = $015A

;; Bit 7 is clear while the windows that a system error's alert was over have yet to be drawn again, which the event
;; manager does: a byte.
AlertUncovered = $015D

;; Bit 7 of this byte is clear if the disk's driver is to let interrupts through more often between sectors. The driver
;; sets it whenever it has looked at it.
DiskPauses = $015F

;; The tick the mouse's button last went up or down at.
MouseButtonTicks = $016E

;; The mouse's button, in bit 7: 0 while it is down. A byte.
MouseButton = $0172

;; The keys that are held, a bit each by the key's code: 16 bytes.
KeysHeld = $0174

;; The key that repeats while it is held, its code and its character, or 0: a word. The Macintosh SE has
;; `LastKeyboard` here.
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

;; The keyboard driver's routine that the vertical blanking's handler calls every 32 ticks, or 0. The Macintosh SE's
;; handler doesn't.
KeyboardTask = $021A

;; The alarm's state: a byte. Bit 7 is clear while the Apple menu's title is inverted, bit 6 asks for a beep, bit 5 is
;; cleared each second to have <FlashAlarm> look, and bits 1 and 0 are clear when the alarm has gone off.
AlarmState = $021F

;; The routine that measures the speed of a drive, <MeasureSpeed>.
;; Also: JFigTrkSpeed (INSIDEMAC2)
MeasureSpeedVector = $0222

;; The routine that reads and writes disks, <TransferDisk>.
;; Also: JDiskPrime (INSIDEMAC2)
TransferVector = $0226

;; The routine that reads a sector's address, <FindAddress>.
;; Also: JRdAddr (INSIDEMAC2)
FindAddressVector = $022A

;; The routine that reads a sector's data, <ReadSectorData>.
;; Also: JRdData (INSIDEMAC2)
ReadSectorVector = $022E

;; The routine that writes a sector's data, <WriteSectorData>.
;; Also: JWrData (INSIDEMAC2)
WriteSectorVector = $0232

;; The routine that moves the heads to a track, <MoveHeads>.
;; Also: JSeek (INSIDEMAC2)
SeekVector = $0236

;; The routine that gets ready to take the serial port's bytes, <PreparePolling>.
;; Also: JSetUpPoll (INSIDEMAC2)
PreparePollingVector = $023A

;; The routine that moves the heads to track 0, <FindTrack0>.
;; Also: JRecal (INSIDEMAC2)
FindTrack0Vector = $023E

;; The routine for the disk driver's control calls, <ControlDisk>.
;; Also: JControl (INSIDEMAC2)
DiskControlVector = $0242

;; The routine that has the disk's driver wait, <WaitWithTimer>.
;; Also: JWakeUp (INSIDEMAC2)
DiskWaitVector = $0246

;; The routine that reads or writes a track's sectors, <TransferTrack>.
;; Also: JReSeek (INSIDEMAC2)
TransferTrackVector = $024A

;; The routine that finds a drive's speeds, <FindSpeeds>.
;; Also: JMakeSpdTbl (INSIDEMAC2)
FindSpeedsVector = $024E

;; The routine that sets a drive's lines, <SetDriveLine>.
;; Also: JAdrDisk (INSIDEMAC2)
DriveLineVector = $0252

;; The routine that sets a drive's speed for a track, <SetTrackSpeed>.
;; Also: JSetSpeed (INSIDEMAC2)
TrackSpeedVector = $0256

;; The address of <NibbleTable>.
;; Also: NiblTbl (INSIDEMAC2)
NibbleTableAddress = $025A

;; The events that <FlushEvents> may remove: a word.
RemovableEvents = $025E

;; The sound driver's task for the vertical blanking, a <Task>: 14 bytes.
SoundTask = $026A

;; The sound driver's <DeviceEntry>.
SoundDevice = $027A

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

;; The routine of <ExtStsDT> for channel B's DCD line, in the Macintosh Plus the mouse's: down and up.
MouseLinesRoutine = $02C2

;; The lines of the SCC's channel A at its last external or status interrupt: a byte.
SccLinesA = $02CE

;; The lines of the SCC's channel B at its last external or status interrupt: a byte.
SccLinesB = $02CF

;; The serial drivers' <SerialVariable> for the modem port, or 0. For the printer port, <ABusVars> has it.
PortAVariables = $02D0

;; The <DeviceEntry> of the serial driver .AIn.
PortAInput = $02D4

;; The <DeviceEntry> of what has the printer port: AppleTalk's driver .MPP, or the serial driver .BIn. For the serial
;; drivers, <ABusVars> is the address of their <SerialVariable>.
PortBInput = $02DC

;; What the keyboard driver posts as the character of a key that has none, or, below 0, to have it post nothing: a
;; byte. It is $FF from the start, and the driver sets it to that again when it posts such a key.
NoCharacter = $02F9

;; The number of the sector that the disk's driver works on: a word.
DiskSector = $02FA

;; The address of the first of the drive speed's bytes, which are among the sound's words at the end of memory.
SpeedBytes = $0312

;; The word of flags that <InitZoneRoutine> gives a new heap zone, <Zone::FLAGS>.
ZoneFlags = $0326

;; The data of a block that is being made larger, which a grow zone function must leave where it is, or 0. <GZRootHnd>
;; is its handle, or 0 for a nonrelocatable one.
;; Also: gzRootPtr (INSIDEMAC2)
GrowRootBlock = $032C

;; A handle to the relocatable block that is being moved, which a grow zone function must not release, or 0.
;; Also: gzMoveHnd (INSIDEMAC2)
MovedHandle = $0330

;; A routine that <DrawAlertBox> goes to once instead of drawing a system error's alert, or not above 0 for none. Its
;; top bit is set when it has.
AlertHook = $0334

;; A routine that <EjectDrive> asks first whether it is to eject a disk, or not above 0 for none.
EjectHook = $0338

;; A routine told of each new application heap, or 0.
;; Also: IAZNotify (MACTN87)
HeapNotify = $033C

;; The block of a flat volume's directory that was got last, or for the 64K ROM, that was in the volume's buffer when
;; the search started, or 0: a word.
ListBlock = $0340

;; The File Manager's variables, which <InitFileSystem> clears: 81 words from here.
FileVariables = $0340

;; Nonzero while the call that the File Manager runs is asynchronous: a byte.
FileCallAsynchronous = $0342

;; The block after a flat volume's directory: a word.
ListEnd = $0344

;; Nonzero for a call that writes out what a file or a volume has changed and keeps it open, and 0 for one that closes
;; it: a byte.
KeepsOpen = $0346

;; Of the call that opens a file, $FF for its data fork and 0 for its resource fork: a byte.
OpensDataFork = $0347

;; Of the call that locks or unlocks a file, $FF to lock it and 0 to unlock it: a byte.
LocksFile = $0348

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

;; The File Manager's own stack while the disk's driver works for a call.
DiskCallStack = $036E

;; The working directories' control blocks, after a word with their size.
WorkingDirectories = $0372

;; The File Manager's flags: a byte. Bit 6 is set to have no call search <SearchPath>, and bit 5 for the call that runs.
;; Bit 7 is for <TransferBlocks>, bit 1 is set while a call is about a directory and not a file, and bit 0 for
;; <GetCatInfo>, which tells about directories too.
FileFlags = $0376

;; Nonzero to have the catalogs' cache write its changed buffers without first looking whether enough others are free: a
;; byte. It is cleared at each call's end.
CacheChecksOff = $0377

;; The cache for the volumes' bitmaps.
BitmapCache = $0378

;; The cache for the volumes' other blocks: their information and their files'.
VolumeCache = $037C

;; The cache for the catalogs and extents, and for the directories of flat volumes.
CatalogCache = $0380

;; The default volume's reference number, or that of the working directory which a program made the default: a word.
DefaultNumber = $0384

;; The address of a table of the directories that the File Manager also looks for a file in: how many bytes are for it,
;; and then for each directory its volume, a word, and its number, a long. The word before it is how far a search is.
SearchPath = $0386

;; The type of the file that a block is of, for the tags that the disk's driver writes with it.
TagFileType = $038A

;; The number of the directory of the file that a block is of, for the tags.
TagDirectory = $038E

;; The File Manager's last error that the caller didn't get as it was: one of its own, above 0, for which the caller got
;; <ERROR_INTERNAL>, or what kept it from mounting a volume. A word.
InternalFileError = $0392

;; The File Manager's own parameter block for calls of the disk's driver: <IO_PARAM_BYTES>.
DiskParameters = $03A4

;; While a file is renamed, the new name's length and its address, two longs. While one is moved, its own name's.
NewName = $03D6

;; The driver's last error for which a call got <ERROR_IO>: a word.
DiskError = $03DE

;; A routine that the File Manager calls at the start of each call, or not above 0 for none.
FileCallHook = $03E2

;; A routine that the File Manager calls at the end of each call, or not above 0 for none.
FileDoneHook = $03E6

;; The routine the File Manager calls when a volume's disk isn't in a drive: the 128 KB ROM's own is <AskForDisk>,
;; and the 64 KB ROM has none.
DiskSwitchHook = $03EA

;; The volume control block of the volume that the File Manager's last call used, for the routine at
;; <DiskSwitchHook>.
CallVolume = $03EE

;; Where <SystemTable> has <ClockCommand>.
ClockCommandVector = $054C

;; Where <SystemTable> has <StartProgram>.
StartProgramVector = $07E0

;; The routine behind <LoadAtOnce>, which a System can change: trap $A0F9's entry.
LoadAtOnceVector = $07E4

;; The routine behind <UpdateResFileRoutine>'s compaction, which a System can change: trap $A0FA's entry.
CompactVector = $07E8

;; The routine behind <OpenResourceMap>, which a System can change: trap $A0FB's entry.
OpenMapVector = $07EC

;; The routine behind <LoadData>, which a System can change: trap $A0FC's entry.
LoadDataVector = $07F0

;; The routine behind <MeasureLine>, which a System can change: trap $A0FD's entry.
MeasureLineVector = $07F4

;; The routine behind <FindWord>, which a System can change: trap $A0FE's entry.
FindWordVector = $07F8

;; The routine behind <FindLineEnd>, which a System can change: trap $A0FF's entry.
FindLineEndVector = $07FC

;; Eight routines that draw and hide the cursor, set from <CursorVectors>.
CursorRoutines = $0800

;; Of <CursorRoutines>, the one that shows the cursor.
ShowCursorRoutine = $0804

;; Of <CursorRoutines>, the one that hides the cursor in a rectangle.
ShieldCursorRoutine = $0808

;; Of <CursorRoutines>, the one that sets the cursor up.
InitCursorRoutine = $0814

;; Of <CursorRoutines>, the one that sets the cursor's image.
SetCursorRoutine = $0818

;; Of <CursorRoutines>, the one that hides the cursor until the mouse moves.
ObscureCursorRoutine = $081C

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

;; The routine that QuickDraw asks for a font: the one of the trap <Traps::FMSwapFont>, which can be patched, or what
;; does its work in the ROM.
SwapFontRoutine = $08E0

;; Nonzero until QuickDraw is set up: a byte.
NoQuickDraw = $08F3

;; Whether a program is being launched, $FF00, or chained to, 0: a word.
IsLaunch = $0902

;; A handle to segment 0 of the program that is being started, a <SegmentZero>.
SegmentZeroHandle = $0930

;; What <ExitToShell> gives <ChainRoutine::LaunchRoutine> to start the Finder, 8 bytes: a <LaunchBlock> up to its
;; options.
FinderLaunch = $093A

;; The name of the scrap's file, which <ScrapName> points at: 16 bytes.
ScrapNameText = $0970

;; The <BitMap> of the icon that <PlotIconRoutine> draws, 14 bytes.
IconImage = $0A0E

;; The <WindowRecord::KIND> of the window that <CurDeactive> got last, or of a front window that was closed since:
;; a word.
DeactivatedKind = $0A22

;; A handle to what was on the screen under the menu that is open.
UnderMenu = $0A28

;; What a Toolbox routine tells another that it calls: a word. <SelectWindow> and <BringToFront> have the first byte 0,
;; but it isn't 0 for the calls of <MoveWindow> and <ZoomWindow>, which paint the window themselves. For <DragControl>
;; it is 0, and not 0 while <TrackControl> has it drag a scroll bar's box.
ToolboxFlag = $0A44

;; The routine that <TrackControl> has <DragControl> call while a control's part is dragged, or 0.
DragAction = $0A46

;; The state of the floating point arithmetic: a word. <InitAllPacksRoutine> sets it to 0, and package 4 uses it.
FloatingState = $0A4A

;; The routine that is called when floating point arithmetic is to stop at an error.
FloatingHaltVector = $0A4C

;; Bit 7 is set while <SystemTaskRoutine> gives the desk accessories their time: a byte.
InSystemTask = $0A62

;; A routine that <SystemClick> calls for a click in the close box of a desk accessory's window, or 0 for it to close
;; the accessory.
AccessoryCloseHook = $0A88

;; What <TextRecord::WORD_BREAK> of a new text gets: the routine that finds if a character ends a word.
WordBreakRoutine = $0AF6

;; Code that <AskForDisk> makes to repeat a call: its trap word and a return.
RepeatedTrap = $0B00

;; A handle to the map of the ROM's resources.
RomMapHandle = $0B06

;; The address of the drive speed's bytes that the disk driver writes, which the startup sets as <SpeedBytes>.
SpeedBytesInUse = $0B0A

;; The drives that can be started from, a bit each by number, which the ones that failed lose: a word.
StartupDrives = $0B0E

;; A routine that is called before each control call of the driver .MPP, or 0 or a negative number for none.
AppleTalkCallHook = $0B14

;; A routine that is called before AppleTalk sends each packet, with the node that it goes to in D2, or 0 or a negative
;; number for none.
AppleTalkSendHook = $0B18

;; What the computer has: a byte. Bit 7 is set for a SCSI controller.
;; Also: HWCfgFlags (GMFH)
HardwareFlags = $0B22

;; The number of the item at the top of the open menu, when a long one has been scrolled: a word. In the Macintosh SE it
;; is the line of the screen where the menu's first item starts, which can be above the menu.
MenuTopItem = $0B26

;; Whether the open menu's last item is drawn: a word whose high byte isn't 0 if so. In the Macintosh SE it is the line
;; of the screen where the last item ends.
MenuAtEnd = $0B28

;; The SCSI disks whose drivers have been started, a bit each by number: a byte.
StartedDisks = $0B2E

;; The address of the variables for the tasks that a program has run after a while, <TimerVariables>: a long.
TimeManager = $0B30

;; The driver of the drive being started from: a word.
StartupDriver = $0B34

;; A5 and A6 while an 'INIT' resource runs: 8 bytes.
StartupRegisters = $0B36

;; Whether the VIA's timer 1, which makes the square wave, is stopped: a byte. 0 while it runs, $FF when the sound
;; driver has stopped it, and else, with the top bit clear, the driver leaves it to the program that has set this.
SoundTimerStopped = $0B3F

;; The routine that selects a drive, <ChooseDrive>.
SelectDriveVector = $0B40

;; The routine that sends a command to a Hard Disk 20, <SendCommandToDisk>.
SendToDiskVector = $0B44

;; The routine that resets a Hard Disk 20, <ResetHardDisk>.
ResetDiskVector = $0B48

;; The width added to each space when the fonts' widths were last looked up, or -1 to have them looked up again.
LastExtraSpace = $0B4C

;; Where the Resource Manager found a resource last, a <FoundResource>. While a file is opened, its first long is how
;; many bytes of resources <LoadAtOnce> can read together, or 0.
LastResource = $0B80

;; Whether the Resource Manager's call looks only in the current file: a byte.
OneFileOnly = $0B9A

;; What <OneFileOnly> was for <LastIndex>: a byte.
LastOneFileOnly = $0B9B

;; The index that <GetIndResourceRoutine> takes to follow <LastResource>, or -1: a word.
LastIndex = $0B9C

;; What <OpenResFileRoutine> may do with the file, <IoParam::PERMISSION>: a byte, which it clears.
ResourcePermission = $0BA4

;; Where TextEdit starts to draw after it has broken a text at the left into lines again: a byte, more than 0 for the
;; character before the word at the change, 0 for that before the start of the selection, and less than 0 for the
;; line's start.
LineBreakStart = $0BA5

;; At which side the text of a menu's items starts: 0 for the left, or negative for the right. <MenuDefinition> uses the
;; word's low byte.
MenuTextSide = $0BAC

;; The highest address that a heap zone under the stack ends at, or <ApplLimit> if that was set later: a long.
HeapCeiling = $0BAE

;; Not 0 to have <LoadSeg> move a segment to the end of the heap before it locks it there: a byte.
MoveSegmentsHigh = $0BB2

;; Not 0 to go by a font family's own widths for styles on devices other than the screen, too: a byte that nothing in
;; the ROM sets.
Variable0BB3 = $0BB3

; The Font Manager's variables.

.if SE_ROM = 0

;; Not 0 once <FindFont> has tried its first choice of a font's family: a byte.
SecondFamily = $015E

;; Not 0 once the Font Manager has asked for a font: a byte. The 128 KB ROM sets it and never looks at it. The 64 KB ROM
;; clears it for a font that it has only the widths of, and keeps it in <LastFontRequest>.
FontAsked = $0986

.endif

;; The size of text whose port has none, unless it is in the system's font and <SysFontSize> has one: a byte, 12.
;; The 64 KB ROM takes it for every font.
DefaultFontSize = $0987

;; The last <FontRequest>. Its family is -1 if the tables of widths no longer hold, and -2 while a font is looked up.
;; The 64 KB ROM only has the -1, from <InitFonts> until the first request.
LastFontRequest = $0988

;; What <FMSwapFont> gave for it, a <FontAnswer>.
LastFontAnswer = $0998

;; The <FontDevice> of the device in use.
FontDeviceTable = $09B2

;; The number of the family of <LastFOND>, or of a font without a family: a word, -1 for none.
LastFamily = $0BC6

;; The handles of the packages 8 to 15, which are resources.
MorePackageHandles = $0BC8

;; The routine that <CallMethod> goes to if no class has the routine.
MissingMethod = $0BE8

;; A handle to a word for each class of a program in Object Pascal: the number of the class that it comes from, or 0.
;; The class's number is where its word is.
ClassTable = $0BEC

;; Not 0 if the widths in use are fractional: a byte.
FractionalWidths = $0BF5

;; With <FScaleDisable>, what the letters' widths are enlarged by: a fixed-point number.
AcrossFactor = $0BF6

;; The same for the lines' heights.
DownFactor = $0BFA

; The entries of <SystemTable> through which the File Manager calls its own routines, so that a patch can put another in
; the place of one: the traps $A0BF to $A0E5, which no document names.

;; Where <SystemTable> has the routine of the BlockMove trap.
BlockMoveVector = $04B8

;; Where <SystemTable> has <FindBlocks>.
FindBlocksVector = $06FC

;; Where <SystemTable> has <FlushCache>.
FlushCacheVector = $0700

;; Where <SystemTable> has <GetCacheBlock>.
GetCacheBlockVector = $0704

;; Where <SystemTable> has <MarkCacheBlockChanged>.
MarkCacheBlockChangedVector = $0708

;; Where <SystemTable> has <ReleaseCacheBlock>.
ReleaseCacheBlockVector = $070C

;; Where <SystemTable> has <ForgetBlocks>.
ForgetBlocksVector = $0710

;; Where <SystemTable> has <ForgetCache>.
ForgetCacheVector = $0714

;; Where <SystemTable> has <WriteBlocks>.
WriteBlocksVector = $0718

;; Where <SystemTable> has <ReadBlocks>.
ReadBlocksVector = $071C

;; Where <SystemTable> has <TransferBlocks::Routine>.
TransferBlocksVector = $0720

;; Where <SystemTable> has <ReadDiskBlocks>.
ReadDiskBlocksVector = $0724

;; Where <SystemTable> has <WriteDiskBlocks>.
WriteDiskBlocksVector = $0728

;; Where <SystemTable> has <SetTags>.
SetTagsVector = $072C

;; Where <SystemTable> has <CloseTree>.
CloseTreeVector = $0730

;; Where <SystemTable> has <RemoveTreeRecord>.
RemoveTreeRecordVector = $0734

;; Where <SystemTable> has <FlushTree>.
FlushTreeVector = $0738

;; Where <SystemTable> has <GetTreeRecord>.
GetTreeRecordVector = $073C

;; Where <SystemTable> has <AddTreeRecord>.
AddTreeRecordVector = $0740

;; Where <SystemTable> has <OpenTree>.
OpenTreeVector = $0744

;; Where <SystemTable> has <FindTreeRecord>.
FindTreeRecordVector = $0748

;; Where <SystemTable> has <UpdateTreeRecord>.
UpdateTreeRecordVector = $074C

;; Where <SystemTable> has <GetTreeNode>.
GetTreeNodeVector = $0750

;; Where <SystemTable> has <ReleaseTreeNode>.
ReleaseTreeNodeVector = $0754

;; Where <SystemTable> has <AllocateTreeNode>.
AllocateTreeNodeVector = $0758

;; Where <SystemTable> has <FreeTreeNode>.
FreeTreeNodeVector = $075C

;; Where <SystemTable> has <ExtendTree>.
ExtendTreeVector = $0760

;; Where <SystemTable> has <FreeFileExtents>.
FreeFileExtentsVector = $0764

;; Where <SystemTable> has <AddExtents>.
AddExtentsVector = $0768

;; Where <SystemTable> has <SetFileSpace>.
SetFileSpaceVector = $076C

;; Where <SystemTable> has <TakeCatalogWork>.
TakeCatalogWorkVector = $0770

;; Where <SystemTable> has <AllocateBits>.
AllocateBitsVector = $077C

;; Where <SystemTable> has <FreeBits>.
FreeBitsVector = $0780

;; Where <SystemTable> has <OpenFile>.
OpenFileVector = $0784

;; Where <SystemTable> has <CheckOpenPermission>.
CheckOpenPermissionVector = $0788

;; Where <SystemTable> has <FindFile>.
FindFileVector = $078C

;; Where <SystemTable> has <FindCallFile>.
FindCallFileVector = $0790

;; Where <SystemTable> has <ShareFileState>.
ShareFileStateVector = $0794

.if ROM_BYTES > $010000

;; Where <ToolboxTable> has <StdText>.
StdTextVector = ToolboxTable + $0208

;; Where <ToolboxTable> has <StdLine>.
StdLineVector = ToolboxTable + $0240

;; Where <ToolboxTable> has <StdRect>.
StdRectVector = ToolboxTable + $0280

;; Where <ToolboxTable> has <StdRRect>.
StdRRectVector = ToolboxTable + $02BC

;; Where <ToolboxTable> has <StdOval>.
StdOvalVector = ToolboxTable + $02D8

;; Where <ToolboxTable> has <StdArc>.
StdArcVector = ToolboxTable + $02F4

;; Where <ToolboxTable> has <StdPoly>.
StdPolyVector = ToolboxTable + $0314

;; Where <ToolboxTable> has <StdRgn>.
StdRgnVector = ToolboxTable + $0344

;; Where <ToolboxTable> has <StdBits>.
StdBitsVector = ToolboxTable + $03AC

;; Where <ToolboxTable> has <StdTxMeas>.
StdTxMeasVector = ToolboxTable + $03B4

;; Where <ToolboxTable> has <StdGetPic>.
StdGetPicVector = ToolboxTable + $03B8

;; Where <ToolboxTable> has <StdPutPic>.
StdPutPicVector = ToolboxTable + $03C0

;; Where <ToolboxTable> has <StdComment>.
StdCommentVector = ToolboxTable + $03C4
.endif
