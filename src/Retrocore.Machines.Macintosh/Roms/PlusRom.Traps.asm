; retrocore: style=strict
;; The trap words the Macintosh Plus's ROM itself uses
;;
;; The names are those of *Inside Macintosh*, Volume III, appendix C (INSIDEMAC3) and Volume IV, appendix B
;; (INSIDEMAC4), whose macros have a line under before them: `_NewPtr` there is `Trap NewPtr` here. They don't list
;; <Traps::InitFileSystem> and <Traps::InitEventQueue>, whose names are this source's own.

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

;; The trap words. One from $A800 calls the Toolbox, which takes its parameters on the stack. One below calls the
;; Operating System, which takes them in registers; the dispatcher keeps A0 for the caller unless the word has $0100.
.scope Traps

;; Opens a file or a driver.
Open = $A000

;; Closes a file or a driver.
Close = $A001

;; Reads from a file or a driver.
Read = $A002

;; Asks something of a driver, by a code.
Control = $A004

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

;; Makes a heap zone.
InitZone = $A019

;; Makes the application's heap zone afresh.
InitApplZone = $A02C

;; Copies bytes: D0 of them, from (A0) to (A1).
BlockMove = $A02E

;; Copies the clock chip's parameter memory and time to low memory.
InitUtil = $A03F

;; Discards blocks of the heap that may be read again.
PurgeMem = $A04D

;; Goes over the drivers in RAM again, after a heap has been made afresh.
RDrvrInstall = $A04F

;; Sets where the application's heap starts, after the system's.
SetAppBase = $A057

;; Sets up the File Manager: <InitFileSystem>.
InitFileSystem = $A06C

;; Sets up the event queue: <InitEventQueue>.
InitEventQueue = $A06D

;; Makes a block that doesn't move, of D0 bytes, and gives its address in A0.
NewPtr = $A11E

;; Makes a block that may move, of D0 bytes, and gives its handle in A0.
NewHandle = $A122

;; Gets a volume's information, with what the hierarchical file system adds.
HGetVInfo = $A207

;; Makes a directory a working directory: HFSDispatch with 1 in D0.
OpenWD = $A260

;; Sets the cursor's image.
SetCursor = $A851

;; Hides the cursor.
HideCursor = $A852

;; Shows the cursor again.
ShowCursor = $A853

;; Sets up QuickDraw.
InitGraf = $A86E

;; Opens a drawing port for the whole screen.
OpenPort = $A86F

;; Closes a drawing port.
ClosePort = $A87D

;; Fills a rectangle with the pen's pattern.
PaintRect = $A8A2

;; Fills a rectangle with round corners.
FillRoundRect = $A8B4

;; Copies an image.
CopyBits = $A8EC

;; Sets up the Font Manager.
InitFonts = $A8FE

;; Gets the next event.
GetNextEvent = $A970

;; Has the Resource Manager forget a resource, which stays in memory.
DetachResource = $A992

;; Opens the System file's resources.
InitResources = $A995

;; Gets a resource, by its type and number.
GetResource = $A9A0

;; Gives back a resource's memory.
ReleaseResource = $A9A3

;; Beeps.
SysBeep = $A9C8

;; Shows a system error.
SysError = $A9C9

;; Starts a program.
Launch = $A9F2

;; Enters the debugger.
Debugger = $A9FF

.endscope
