; retrocore: style=strict
;; Constants and names of the Scheduler and the system patches.

;; The bank that the code runs in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = $FC0000

; The Toolbox in bank $FE.

;; Inherit: <Apple2gsToolbox:Return0>
Return0 = $FEFBDF

;; Inherit: <Apple2gsToolbox:Return4>
Return4 = $FEFC0D

; The machine and its firmware.

;; The address of the operating system's list of drivers.
PatchedDrivers = $BD24

;; Not 0 while the Scheduler runs its tasks.
SchedulerRunning = $E01DDE

;; The queue's tasks, a long address each.
SchedulerTasks = $E01DDF

;; The number of the last task in the queue, or <NO_TASKS>.
LastTask = $E01DEF

; The Toolbox and the operating system in RAM.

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

; Values.

;; The bank whose memory is the Scheduler's data.
BUS_BANK = $E00000

;; The bytes of <DriverChecks>.
DRIVER_CHECKS_SIZE = 28

;; The bytes of an entry of the list.
DRIVER_ENTRY = 8

;; The place in the list of the first entry, after the count.
DRIVER_FIRST = 4

;; The place of the word that the patch makes 2.
DRIVER_PATCHED = $4A

;; The place in a driver's record of a word that is 1 for one without the patch.
DRIVER_PATCH_TEST = $30

;; The place in an entry of the address of the driver's record.
DRIVER_RECORD = 0

;; The place of a word that is 0 for the drivers that the patch is for.
DRIVER_STATE = 6

;; GS/OS's call GetVersion, in class 0.
GET_VERSION = $2A

;; The code of a JML, which the vectors in bank $E1 start with.
JML_OPCODE = $5C

;; The value of <SystemStarted> and <SystemKind> for GS/OS.
KIND_GSOS = 1

;; The value of <SystemKind> while no system runs.
KIND_NONE = $FF

;; The tasks that the queue has room for.
MAXIMUM_TASKS = 4

;; The value of <LastTask> for an empty queue.
NO_TASKS = $FF

;; The version of GS/OS that needs the patch.
OLD_GSOS_VERSION = $0200

;; The Scheduler's version: 3.0.
SCHEDULER_VERSION = $0300

;; The bytes of <SystemCall>.
SYSTEM_CALL_SIZE = 12

;; The bits of <SystemState> that <CheckPatches> sets when it has looked at the operating system: it is GS/OS, and it
;; needn't look again.
SYSTEM_CHECKED = %0000000000001001

;; The bit for GS/OS.
SYSTEM_IS_GSOS = %0000000000000001

;; The bit for the look.
SYSTEM_LOOKED = %0000000000001000

;; The bit of <SystemState> for a GS/OS that needs the patches: version 2.0.
SYSTEM_OLD_GSOS = %0000000000000010

;; The bytes of a task in the queue.
TASK_SIZE = 4
