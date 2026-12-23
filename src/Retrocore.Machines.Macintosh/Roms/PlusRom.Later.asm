; retrocore: style=strict
;; The routines and tables of the Macintosh Plus's ROM that its source doesn't have yet
;;
;; Each moves to its own module as the source reaches it.

;; The handlers of the 68000's exceptions: calls of one routine, two bytes each, which tells the error's number from
;; the one that called it. The first ten have a vector each, the eleventh has several, and the twelfth has none.
Exceptions = $401128

;; The handler of the interrupts that the ROM doesn't expect, the last of the calls at <Exceptions>.
UnexpectedInterrupt = $401140

;; Shows a system error, or a line of the greeting: the SysError trap.
;; In: d0 = the error, such as <SystemError::GREETING>
SysError = $401142

;; The debugger in the ROM, for when no other is loaded.
RomDebugger = $4017E0

;; Empties a queue.
;; In: a1 = the queue's header
;; Keeps: d0-d7, a0, a1
ClearQueue = $401A38

;; The level 1 interrupt's handler: the VIA's, through <Lvl1DT>.
ViaInterrupt = $401A42

;; The level 2 interrupt's handler: the SCC's, through <Lvl2DT>.
SccInterrupt = $401A84

;; The level 3 interrupt's handler, which returns.
ReturnFromInterrupt = $401AB4

;; The handler of the SCC's external and status interrupts for channel B, through <ExtStsDT>.
SccStatusB = $401AB6

;; The handler of the SCC's external and status interrupts for channel A, through <ExtStsDT>.
SccStatusA = $401AC2

;; The VIA's handler for the clock chip's second.
SecondInterrupt = $401AE8

;; An interrupt's handler that does nothing.
NoHandler = $401B10

;; The VIA's handler for the screen's vertical blanking.
VerticalBlanking = $401B12

;; The SCC's status handler for the mouse's movement across, on channel A.
MouseMovedAcross = $401BD8

;; The SCC's status handler for the mouse's movement down and up, on channel B.
MouseMovedDown = $401C00

;; Where <CursorRoutines> are, as <SetVectors> takes them.
CursorVectors = $401C8A

;; Moves the cursor to the mouse, for <CursorTask>.
MoveCursor = $401E86

;; The trap dispatcher's entry on a 68010 or later, whose exceptions put another word on the stack.
TrapDispatcher68010 = $401F4A

;; The trap dispatcher's entry on a 68000.
TrapDispatcher = $401F52

;; Where the disk driver's three vectors from <JFetch> are, as <SetVectors> takes them.
DriverVectors = $402030

;; Sets up the keyboard driver.
InitKeyboard = $402568

;; Mounts a volume whose disk isn't in a drive again, asking for the disk if it has to, and then runs the call that
;; needed it again, for <DiskSwitchHook>.
AskForDisk = $402A86

;; Ejects a disk, with a beep if the drive can't.
EjectDrive = $402C1C

;; Makes a cache.
;; In: d0 = its buffers, d1 = the bytes in each, a6 = a second stack, which it saves registers on
;; Out: d0 = 0, or an error, zero = set when there is none, a1 = the cache
MakeCache = $40799A

;; Looks for SCSI disks and starts their drivers.
StartScsiDisks = $407D40

;; The addresses of the traps' routines, packed (see <StartSystem>).
PackedTraps = $407E58

;; Sets up the SCSI Manager, and starts the disks' drivers.
InitScsi = $41FFC0
