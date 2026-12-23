; retrocore: style=strict
;; Constants and names of the Scrap Manager.

; The machine.

;; The bank that the code runs in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = $FC0000

;; The operating system's entry for calls whose parameters are on the stack: the pointer to the parameter block and
;; the call's number.
SystemStackEntry = $E100B0

;; The operating system's entry for calls whose parameters follow the call. A jml is there when the system is.
SystemEntry = $E100A8

;; A word that is 0 when GS/OS has started.
SystemReserved = $E100BA

;; The operating system that runs: 1 for GS/OS, and 0 for ProDOS 8.
SystemKind = $E100BC

;; The operating system that the machine started with, as in <SystemKind>.
SystemStarted = $E100BD

; The Toolbox. The *Toolbox Reference* has the calls and the tables, in volume 2's appendix A.

;; The vector that goes to a function of a system tool set. A program calls it with the function's number in X, whose
;; low byte is the tool set's.
ToolDispatcher = $E10000

;; The vector that makes the system busy, so that the Scheduler puts its tasks off.
IncrementBusyVector = $E10064

; The ends of the calls, in ROM 03's bank $FE.

;; Ends a call that made the system busy, with the direct page to pull. X has the error or 0, and Y the bytes of the
;; parameters.
EndBusyCall = $FEFCAA

;; Ends a call: moves the two return addresses over the parameters, and returns with the error in A and the carry set
;; if there is one. X has the error or 0, and Y the bytes of the parameters.
EndCall = $FEFCB4

;; Ends a call without an error. Y has the bytes of the parameters.
EndPlainCall = $FEFCED

; The tool set's work area, which its work area pointer has the handle of. The first fields are parameter blocks for
; the operating system.

;; The place of the open file's number, where the parameter block of the calls for it starts.
SCRAP_FILE_NUMBER = 0

;; The place of the pointer to the path, or to the data to read or write.
SCRAP_FILE_POINTER = 2

;; The place of the number of bytes to read or write.
SCRAP_FILE_COUNT = 6

;; The place of the pointer to the path of the file to create, where that call's parameter block starts.
SCRAP_CREATE_PATH = $0E

;; The place of the access to the new file.
SCRAP_CREATE_ACCESS = $12

;; The place of its type.
SCRAP_CREATE_FILE_TYPE = $14

;; The place of its auxiliary type.
SCRAP_CREATE_AUXILIARY = $16

;; The place of its storage type.
SCRAP_CREATE_STORAGE = $1A

;; The place of its date.
SCRAP_CREATE_DATE = $1C

;; The place of its time.
SCRAP_CREATE_TIME = $1E

;; The place of the pointer to the path of the file to delete, the only parameter of that call.
SCRAP_DESTROY_PATH = $20

;; The place of the number of bytes of an entry that are still to write.
SCRAP_WRITE_LEFT = $24

;; The place of the number of bytes of an entry that are still to read.
SCRAP_READ_LEFT = $28

;; The place of the number of entries in the file.
SCRAP_ENTRIES_READ = $2C

;; The place of the handle of the table of entries.
SCRAP_TABLE = $2E

;; The place of 1 when the scrap is in memory, or 0 when it is in the file.
SCRAP_IN_MEMORY = $32

;; The place of the count of the changes.
SCRAP_CHANGES = $34

;; The place of the pointer to the file's path.
SCRAP_PATH = $3A

;; The place of the pointer to the path for the call that asks for the file's information, where its parameter block
;; starts.
SCRAP_INFO_PATH = $3E

; An entry of the scrap's table, which has them after a word with their number.

;; The place of the number of bytes.
ENTRY_SIZE = 2

;; The place of the handle of the data.
ENTRY_DATA = 6

; The Memory Manager's handles, from the *Toolbox Reference*'s chapter 12.

;; The place of a handle's attributes in its record, after the block's address.
HANDLE_ATTRIBUTES = 4

;; The attribute of a block that can't be moved.
ATTRIBUTE_LOCKED = $8000

; The operating system's calls of class 0, those of ProDOS 16, from the *GS/OS Reference*.

;; Creates a file.
SYSTEM_CREATE = $0001

;; Deletes a file.
SYSTEM_DESTROY = $0002

;; Reads what a file's directory entry has.
SYSTEM_GET_FILE_INFO = $0006

;; Opens a file.
SYSTEM_OPEN = $0010

;; Reads from a file.
SYSTEM_READ = $0012

;; Writes to a file.
SYSTEM_WRITE = $0013

;; Closes a file.
SYSTEM_CLOSE = $0014

;; The operating system's error for a file that isn't there.
SYSTEM_ERROR_NOT_FOUND = $46

; The machine's instructions.

;; The opcode of a jml, which starts a vector that is ready.
JUMP_LONG = $5C

; The Memory Manager's attributes, from the *Toolbox Reference*'s chapter 12.

;; A block that isn't in the special memory of banks $00, $01, $E0 and $E1.
ATTRIBUTE_NO_SPECIAL = $0008

; The Scrap Manager's work area and table.

;; The bytes of the work area.
SCRAP_AREA_SIZE = $5B

;; The Memory Manager's identifier for the scrap's blocks.
SCRAP_OWNER = $4201

;; The tool set's number.
SCRAP_TOOL_SET = 22

;; The place of the first entry in the table.
ENTRIES_OFFSET = 2

;; The bytes of an entry.
ENTRY_BYTES = 10

;; The access to a file that can be deleted, renamed, written and read.
FILE_ACCESS_ALL = $C3

;; The error for a type that the scrap has no data of: badScrapType.
ERROR_BAD_SCRAP_TYPE = $1610

;; The error of the functions that the tool set doesn't have.
ERROR_NO_FUNCTION = $16FF

; The Toolbox's calls that this code makes.

;; The number of the Toolbox's call <SetWAP>.
TOOL_SET_WAP = $0D01

;; The number of the Toolbox's call NewHandle.
TOOL_NEW_HANDLE = $0902

;; The number of the Toolbox's call DisposeHandle.
TOOL_DISPOSE_HANDLE = $1002

;; The number of the Toolbox's call DisposeAll.
TOOL_DISPOSE_ALL = $1102

;; The number of the Toolbox's call GetHandleSize.
TOOL_GET_HANDLE_SIZE = $1802

;; The number of the Toolbox's call SetHandleSize.
TOOL_SET_HANDLE_SIZE = $1902

;; The number of the Toolbox's call HandToHand.
TOOL_HAND_TO_HAND = $2A02

;; The number of the Toolbox's call BlockMove.
TOOL_BLOCK_MOVE = $2B02

;; The number of the Toolbox's call <Multiply>.
TOOL_MULTIPLY = $090B
