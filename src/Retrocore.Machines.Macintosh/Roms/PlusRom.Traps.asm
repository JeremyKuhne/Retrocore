; retrocore: style=strict
;; The trap words the Macintosh Plus's ROM itself uses
;;
;; The names are those of *Inside Macintosh*, Volume III, appendix C (INSIDEMAC3) and Volume IV, appendix B
;; (INSIDEMAC4), whose macros have a line under before them: `_NewPtr` there is `Trap NewPtr` here. They don't list
;; <Traps::InitFileSystem>, <Traps::InitEventQueue> and <Traps::GetScreenBits>, whose names are this source's own.

;; Calls a routine of the Operating System or the Toolbox by its trap word.
;; Parameters:
;;   name = the routine, one of <Traps>' names
;;   flags = for a routine of the Operating System, what else to ask of it, such as <IN_SYSTEM>
.macro Trap name, flags
    .ifblank flags
        .dbyt Traps::name
    .else
        .dbyt Traps::name | (flags)
    .endif
.endmacro

;; For a memory call, uses the system heap instead of the current one. For most others it is a flag of their own.
IN_SYSTEM = $0400

;; For a memory call that makes a block, clears the block.
CLEAR = $0200

;; For a File Manager's or a driver's call, doesn't wait until it is done.
;; Also: ASYNC (INSIDEMAC2)
ASYNCHRONOUS = $0400

;; For <Traps::CmpString>, takes letters with marks, such as accents, as those without.
;; Also: MARKS (INSIDEMAC3)
IGNORE_MARKS = $0200

;; For <Traps::CmpString>, takes small letters as other ones than the capitals.
;; Also: CASE (INSIDEMAC3)
MATCH_CASE = $0400

;; The trap words. One from $A800 calls the Toolbox, which takes its parameters on the stack. One below calls the
;; Operating System, which takes them in registers; the dispatcher keeps A0 for the caller unless the word has $0100.
.scope Traps

;; Opens a file or a driver.
Open = $A000

;; Closes a file or a driver.
Close = $A001

;; Reads from a file or a driver.
Read = $A002

;; Writes to a file or a driver.
Write = $A003

;; Asks something of a driver, by a code.
Control = $A004

;; Gets something from a driver, by a code.
Status = $A005

;; Gets a file's information.
GetFileInfo = $A00C

;; Mounts the volume in a drive.
MountVol = $A00F

;; Gets a file's length.
GetEOF = $A011

;; Gets the volume that is used when none is named.
GetVol = $A014

;; Sets the volume that is used when none is named.
SetVol = $A015

;; Ejects a volume's disk.
Eject = $A017

;; Makes a heap zone.
InitZone = $A019

;; Gives a block back that isn't to move.
DisposPtr = $A01F

;; Changes the size of a block that isn't to move.
SetPtrSize = $A020

;; Frees a relocatable block, by its handle.
DisposHandle = $A023

;; Changes the size of a handle's block.
SetHandleSize = $A024

;; Gives a handle a new block, in place of one that was purged.
ReallocHandle = $A027

;; Keeps a handle's block from moving.
HLock = $A029

;; Lets a handle's block move again.
HUnlock = $A02A

;; Makes the application's heap zone afresh.
InitApplZone = $A02C

;; Copies bytes: D0 of them, from (A0) to (A1).
BlockMove = $A02E

;; Puts an event in the event queue.
PostEvent = $A02F

;; Takes an event from the event queue.
GetOSEvent = $A031

;; Puts a volume offline: its files stay open, but the disk is no longer in a drive to the File Manager.
Offline = $A035

;; Waits a number of ticks.
Delay = $A03B

;; Compares two strings.
CmpString = $A03C

;; Makes a driver's device control entry.
DrvrInstall = $A03D

;; Copies the clock chip's parameter memory and time to low memory.
InitUtil = $A03F

;; Makes room for a block as low as it can be in the heap.
ResrvMem = $A040

;; Discards blocks of the heap that may be read again.
PurgeMem = $A04D

;; Goes over the drivers in RAM again, after a heap has been made afresh.
RDrvrInstall = $A04F

;; Compares two strings for their order.
RelString = $A050

;; Sets where the application's heap starts, after the system's.
SetAppBase = $A057

;; Calls the hierarchical file system's routines, by a number.
HFSDispatch = $A060

;; Sets up the File Manager: <InitFileSystem>.
InitFileSystem = $A06C

;; Sets up the event queue: <InitEventQueue>.
InitEventQueue = $A06D

;; Makes a block that doesn't move, of D0 bytes, and gives its address in A0.
NewPtr = $A11E

;; Makes a block that may move, of D0 bytes, and gives its handle in A0.
NewHandle = $A122

;; Gets the address of a trap's routine.
GetTrapAddress = $A146

;; Gets a volume's information, with what the hierarchical file system adds.
HGetVInfo = $A207

;; Makes a directory a working directory: <HFSDispatch> with 1 in D0.
OpenWD = $A260

;; Calls the SCSI Manager's routines, by a number on the stack: a <ScsiCall>.
SCSIDispatch = $A815

;; Gets the screen as a bit map.
GetScreenBits = $A833

;; Sets the cursor's image.
SetCursor = $A851

;; Hides the cursor.
HideCursor = $A852

;; Shows the cursor again.
ShowCursor = $A853

;; Multiplies two longs.
LongMul = $A867

;; Multiplies two fixed-point numbers.
FixMul = $A868

;; Divides two words to a fixed-point number.
FixRatio = $A869

;; Sets up a drawing port, whose regions the caller has made.
InitPort = $A86D

;; Sets up QuickDraw.
InitGraf = $A86E

;; Opens a drawing port for the whole screen.
OpenPort = $A86F

;; Makes a drawing port the current one.
SetPort = $A873

;; Moves the drawing port's rectangle to a point of its bits.
MovePortTo = $A877

;; Closes a drawing port.
ClosePort = $A87D

;; Draws a character.
DrawChar = $A883

;; Draws a string, whose first byte is its length.
DrawString = $A884

;; Draws characters.
DrawText = $A885

;; Gets a character's width.
CharWidth = $A88D

;; Moves the pen to a point.
MoveTo = $A893

;; Moves the pen by a distance.
Move = $A894

;; Gets the pen's place.
GetPen = $A89A

;; Sets the pen's size.
PenSize = $A89B

;; Sets the pen to one black pixel.
PenNormal = $A89E

;; Draws a rectangle's outline.
FrameRect = $A8A1

;; Fills a rectangle with the pen's pattern.
PaintRect = $A8A2

;; Fills a rectangle with the background.
EraseRect = $A8A3

;; Moves a rectangle.
OffsetRect = $A8A8

;; Makes a rectangle smaller on every side, or larger.
InsetRect = $A8A9

;; Tells whether a point is in a rectangle.
PtInRect = $A8AD

;; Draws the outline of a rectangle with round corners.
FrameRoundRect = $A8B0

;; Inverts a rectangle with round corners.
InverRoundRect = $A8B3

;; Fills a rectangle with round corners.
FillRoundRect = $A8B4

;; Copies an image.
CopyBits = $A8EC

;; Sets up the Font Manager.
InitFonts = $A8FE

;; Gets the font for a text.
FMSwapFont = $A901

;; Draws an icon in a rectangle.
PlotIcon = $A94B

;; Inverts the menu bar, or a menu's title.
FlashMenuBar = $A94C

;; Gets the next event.
GetNextEvent = $A970

;; Has the Resource Manager forget a resource, which stays in memory.
DetachResource = $A992

;; Opens the System file's resources.
InitResources = $A995

;; Gets a resource, by its type and number.
GetResource = $A9A0

;; Gets a resource by its type and name.
GetNamedResource = $A9A1

;; Loads a resource whose block was purged.
LoadResource = $A9A2

;; Gives back a resource's memory.
ReleaseResource = $A9A3

;; Gets a resource's number, type and name.
GetResInfo = $A9A8

;; Beeps.
SysBeep = $A9C8

;; Shows a system error.
SysError = $A9C9

;; Starts a program.
Launch = $A9F2

;; Enters the debugger.
Debugger = $A9FF

.endscope
