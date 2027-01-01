; rom: $DBDF-$E700 sha256=7d5e76b3397511c1e2e6a6713a6e10443205138703c56b4e12be7d1e977fb06a
; bank: $FC
; a16: $DC0F-$DC30
; a16: $DC47-$DC57
; a16: $DC83-$DCB4
; a16: $E5A5-$E6EC
; i16: $DCE6-$E6E3
; data: $DBDF-$DC0A
; data: $DD1B-$E5A0
; data: $E68A-$E6A5
; data: $E6F9-$E6FE
; data: $E700-$E700
;; The names of the Apple IIgs's Scheduler, ROM 03, $DBDF-$E700
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu W65C816

;; The bit for GS/OS.
SYSTEM_IS_GSOS = 1

;; The bit of <SystemState> for a GS/OS that needs the patches: version 2.0.
SYSTEM_OLD_GSOS = 2

;; The tasks that the queue has room for.
MAXIMUM_TASKS = 4

;; The bytes of a task in the queue.
TASK_SIZE = 4

;; The bit for the look.
SYSTEM_LOOKED = 8

;; The code of a JML, which the vectors in bank $E1 start with.
JML_OPCODE = 92

;; The value of <LastTask> for an empty queue.
NO_TASKS = 255

;; The Scheduler's version: 3.0.
SCHEDULER_VERSION = 768

;; The bank that the code runs in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = 16515072

.scope CheckPatches

;; The caller's direct page.
KeptPage = $01

;; The drivers that are left.
Count = $03

;; The address of an entry of the list.
Entry = $05

.endscope

.scope SchVersion

;; The caller's result.
Result = $07

.endscope

.scope SchAddTask

;; The task's address, with the kept data bank on the stack.
Task = $08

.endscope

.scope CheckPatches continued

;; The address of a driver's record.
Driver = $09

.endscope

.scope SchAddTask continued

;; The caller's result: $00FF for a task in the queue, and 0 when it is full.
Result = $0C

.endscope


;; The address of the operating system's list of drivers.
PatchedDrivers = $BD24

;; Not 0 while the Scheduler runs its tasks.
SchedulerRunning = $E01DDE

;; The queue's tasks, a long address each.
SchedulerTasks = $E01DDF

;; The number of the last task in the queue, or <NO_TASKS>.
LastTask = $E01DEF

;; Inherit: <Apple2gsFunctions:IncrementBusyVector>
IncrementBusyVector = $E10064

;; Inherit: <Apple2gsFunctions:DecrementBusyVector>
DecrementBusyVector = $E10068

;; The operating system's entry for calls whose parameters follow the call. A jml is there when the system is.
SystemEntry = $E100A8

;; The operating system's entry for calls whose parameters are on the stack: the pointer to the parameter block and
;; the call's number.
SystemStackEntry = $E100B0

;; The operating system that runs: 1 for GS/OS, and 0 for ProDOS 8.
SystemKind = $E100BC

;; The operating system that the machine started with, as in <SystemKind>.
SystemStarted = $E100BD

;; What the ROM knows of the operating system: bits <SYSTEM_IS_GSOS>, <SYSTEM_OLD_GSOS> and <SYSTEM_LOOKED>, and bit 2,
;; with which a program may replace the tables of the Tool Locator and of the Desk Manager.
SystemState = $E100BE

;; The Scheduler's busy word: not 0 while a tool set or the firmware must not be called.
BusyWord = $E100FF

;; The functions of the Scheduler: the count of entries with this one, and each function's address less one.
SchedulerFunctions = $FCDBDF

;; SchBootInit: makes the busy word 0 and the queue empty, and points the busy word's vectors at the Scheduler. It
;; changes only the vectors' addresses: their jmls are there already.
;; Out: A = 0, carry = clear
;; Entry:
;;   SchReset = leaves the vectors as they are
;;   SchStartUp = does nothing, for SchShutDown too
SchBootInit = $FCDC0B

.scope SchBootInit

;; Sets the carry for a reset.
SchReset = $FCDC0E

;; Ends the call.
SchStartUp = $FCDC43

.endscope


;; SchVersion: puts the version, <SCHEDULER_VERSION>, in the caller's result.
;; Out: A = 0, carry = clear
;; Entry:
;;   SchStatus = puts $FFFF there, as the Scheduler is always active
SchVersion = $FCDC47

.scope SchVersion continued

;; It is active.
SchStatus = $FCDC4C

.endscope


;; SchFlush: empties the queue without running its tasks.
;; Out: A = 0, carry = clear
SchFlush = $FCDC55

;; SchAddTask: puts a task in the queue. <DecrementBusy> runs it.
;; Out: A = 0, carry = clear
SchAddTask = $FCDC60

;; Subtracts 1 from the busy word, and at 0 runs the tasks in the queue, first in first out: what
;; <DecrementBusyVector> jumps to. The word doesn't go below 0. A task that uses the busy word itself doesn't start
;; the queue again.
;;
;; It is called far with 16-bit registers. Each task is called far with 16-bit registers, the data bank $E0 and the
;; interrupts off, and returns with an rtl, with registers of either size.
;; Keeps: A, X, Y
DecrementBusy = $FCDC94

;; Adds 1 to the busy word: what <IncrementBusyVector> jumps to. It is called far with 16-bit registers.
;; Keeps: A, X, Y
IncrementBusy = $FCDD07

;; Gets the busy word. No code in the ROM calls it.
;; Out: A = the busy word
GetBusy = $FCDD16

;; What the font's handle points to: the font's address, and a handle's attributes, none.
SystemFontPointer = $FCDD1B

;; The part of the font's record that the IIgs adds. Its first word is the offset of the other part, in words.
SystemFontRecord = $FCDD21

;; The part that the Macintosh's fonts have too.
SystemFontHead = $FCDD2F

SystemFontWidthsOffset = $FCDD3F

;; The image of all characters side by side, 8 lines of 138 bytes.
SystemFontImage = $FCDD49

;; The column in the image where each character starts, then the missing character's, and the end of the image.
SystemFontPlaces = $FCE199

;; The offset from the pen, in the high byte, and the width of each character, and of the missing one. $FFFF is for a
;; character that the font does not have.
SystemFontWidths = $FCE39D

;; Looks once, when the program calls the Toolbox, at the operating system. In a GS/OS of version 2.0 it sets a word
;; of a driver that is as <DriverChecks> says.
;; Out: SystemState = with the bits that are set
CheckPatches = $FCE5A1

;; What the record of a driver for the patch has: the place and the value of each word.
DriverChecks = $FCE68A

;; Sets <SystemStackEntry> to <CallSystemFromStack>. <SystemStackJump> is the jump.
SetSystemStackEntry = $FCE6A6

;; The jump to <CallSystemFromStack>.
SystemStackJump = $FCE6B7

;; Calls the operating system with parameters that are on the stack: builds a call with them after it on the stack,
;; and runs that.
;; In: S = the return address, three bytes, then the call's number, two bytes, and the address of its parameters, four
;;   bytes
;; Out: A = 0 or the error, carry = set for an error, S = without the parameters
CallSystemFromStack = $FCE6BB

;; Goes to code on the stack.
;; In: A = its address, less one
GoToStack = $FCE6EE

;; The call that <CallSystemFromStack> copies: the parts for the number and the address are 0 here.
SystemCall = $FCE6F5

;; Inherit: <Apple2gsToolbox:Return0>
Return0 = $FEFBDF

;; Inherit: <Apple2gsToolbox:Return4>
Return4 = $FEFC0D

