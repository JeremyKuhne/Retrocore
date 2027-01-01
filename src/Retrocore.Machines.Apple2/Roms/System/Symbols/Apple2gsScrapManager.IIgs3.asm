; rom: $9382-$9E1D sha256=737cd13d82c5ebbca2e6ff88b242ab9b2b921156e3bcbd7a712ccd2fa7e6f926
; bank: $FC
; a16: $93F4-$9E15
; i16: $93DA-$9E00
; data: $9382-$93D1
; data: $9578-$958A
;; The names of the Apple IIgs's ScrapManager, ROM 03, $9382-$9E1D
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu W65C816

;; A block that isn't in the special memory of banks $00, $01, $E0 and $E1.
ATTRIBUTE_NO_SPECIAL = 8

;; The number of the Toolbox's call NewHandle.
TOOL_NEW_HANDLE = 2306

;; The number of the Toolbox's call `SetWAP`.
TOOL_SET_WAP = 3329

;; The number of the Toolbox's call DisposeHandle.
TOOL_DISPOSE_HANDLE = 4098

;; The error of the functions that the tool set doesn't have.
ERROR_NO_FUNCTION = 5887

;; The number of the Toolbox's call GetHandleSize.
TOOL_GET_HANDLE_SIZE = 6146

;; The attribute of a block that can't be moved.
ATTRIBUTE_LOCKED = 32768

;; The bank that the code runs in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = 16515072

.scope BeginCall

;; The pointer to the table of entries.
TablePointer = $01

.endscope

.scope ScrapBootInit

;; The pointer to the work area.
Area = $01

.endscope

.scope GetScrapCount

;; The work area's handle, then the pointer to it.
Area = $03

.endscope

.scope GetScrapPath

;; The work area's handle, then the pointer to it.
Area = $03

.endscope

.scope GetScrapState

;; The work area's handle, then the pointer to it.
Area = $03

.endscope

.scope SetScrapPath

;; The work area's handle, then the pointer to it.
Area = $03

.endscope

.scope BeginCall continued

;; The place of an entry in the table, or the size of the table.
Place = $05

.endscope

.scope ScrapBootInit continued

;; The pointer to the table.
TablePointer = $05

.endscope

.scope BeginCall continued

;; The pointer to an entry.
Entry = $09

.endscope

.scope ScrapBootInit continued

;; The table's handle.
TableHandle = $09

.endscope

.scope BeginCall continued

;; The handle of an entry's data.
DataHandle = $0D

.endscope

.scope GetScrapCount continued

;; The number of changes.
Result = $0D

.endscope

.scope GetScrapPath continued

;; The pointer to the path.
Result = $0D

.endscope

.scope GetScrapState continued

;; 1 or 0.
Result = $0D

.endscope

.scope ScrapBootInit continued

;; The work area's handle.
AreaHandle = $0D

.endscope

.scope SetScrapPath continued

;; The pointer to the path.
Path = $0D

.endscope

.scope BeginCall continued

;; The pointer to them.
Data = $11

;; The work area's handle.
AreaHandle = $19

;; The pointer to the work area.
Area = $1D

.endscope

.scope GetScrap

;; The type of the data.
Type = $2D

.endscope

.scope GetScrapHandle

;; The type of the data.
Type = $2D

.endscope

.scope GetScrapSize

;; The type of the data.
Type = $2D

.endscope

.scope PutScrap

;; The pointer to the data.
Source = $2D

.endscope

.scope GetScrap continued

;; The handle of the program's block.
Destination = $2F

.endscope

.scope GetScrapHandle continued

;; The handle.
Result = $2F

.endscope

.scope GetScrapSize continued

;; The number of bytes.
Result = $2F

.endscope

.scope PutScrap continued

;; The type of the data.
Type = $31

;; The number of bytes.
Size = $33

.endscope


;; The vector that goes to a function of a system tool set. A program calls it with the function's number in X, whose
;; low byte is the tool set's.
ToolDispatcher = $E10000

;; The vector that makes the system busy, so that the Scheduler puts its tasks off.
IncrementBusyVector = $E10064

;; The operating system's entry for calls whose parameters follow the call. A jml is there when the system is.
SystemEntry = $E100A8

;; The operating system's entry for calls whose parameters are on the stack: the pointer to the parameter block and
;; the call's number.
SystemStackEntry = $E100B0

;; A word that is 0 when GS/OS has started.
SystemReserved = $E100BA

;; The operating system that runs: 1 for GS/OS, and 0 for ProDOS 8.
SystemKind = $E100BC

;; The operating system that the machine started with, as in <SystemKind>.
SystemStarted = $E100BD

;; The functions of the tool set, for the Tool Locator: the count and the address before each.
ScrapFunctions = $FC9382

;; ScrapBootInit: makes the work area and an empty table. The scrap is in memory if there is no file for it, or if
;; GS/OS isn't running, and in the file otherwise.
;;
;; With a work area from before, the call only has the standard path be the file's again.
;; In: A = the low word of the work area's handle or 0, Y = its high word
ScrapBootInit = $FC93D2

;; ScrapStartUp: does nothing.
ScrapStartUp = $FC952A

;; ScrapShutDown: does nothing.
ScrapShutDown = $FC9531

;; ScrapVersion: puts the version in the caller's result: 3.0.
;; Out: A = 0, carry = clear
ScrapVersion = $FC9538

;; ScrapReset: disposes of all the scrap's blocks, and starts the tool set again. A and Y have what <TOOL_SET_WAP>
;; returns with, instead of the work area's handle 0.
ScrapReset = $FC9542

;; ScrapStatus: puts $FFFF for true in the caller's result.
ScrapStatus = $FC9562

;; Ends a call that the tool set doesn't have with <ERROR_NO_FUNCTION>.
ScrapNoFunction = $FC956E

;; The path of the scrap's file on the startup disk, after its length.
ScrapPath = $FC9578

;; UnloadScrap: writes the scrap to its file, if it is in memory, and frees its data.
UnloadScrap = $FC958B

;; LoadScrap: reads the scrap from its file, if it is there. It is no error if there is no file.
LoadScrap = $FC95A5

;; ZeroScrap: empties the scrap, in memory or on the disk, and counts the change.
ZeroScrap = $FC95D0

;; PutScrap: adds data to the scrap's entry of a type, or makes the entry. A scrap on the disk is loaded first.
PutScrap = $FC9606

;; GetScrap: copies the scrap's data of a type to the program's block, which gets their size.
GetScrap = $FC9753

;; GetScrapHandle: puts the handle of the scrap's data of a type in the caller's result.
GetScrapHandle = $FC97CE

;; GetScrapSize: puts the size of the scrap's data of a type in the caller's result.
GetScrapSize = $FC981B

;; GetScrapPath: puts the pointer to the path of the scrap's file in the caller's result.
GetScrapPath = $FC9868

;; SetScrapPath: sets the pointer to the path of the scrap's file. The path isn't copied.
SetScrapPath = $FC9891

;; GetScrapCount: puts the number of changes to the scrap in the caller's result.
GetScrapCount = $FC98BA

;; GetScrapState: puts 1 in the caller's result when the scrap is in memory, or 0 when it is on the disk.
GetScrapState = $FC98DD

;; Begins a call: makes the direct page on the stack, over the work area's handle that the caller pushed, locks the
;; work area, and makes the system busy.
BeginCall = $FC9900

;; Unlocks the work area, and takes away what <BeginCall> pushed but for the direct page.
;; Keeps: X
FinishCall = $FC992F

;; Locks the table of entries, and loads the pointer to it.
LockTable = $FC9949

;; Unlocks the table of entries.
UnlockTable = $FC996C

;; Locks an entry's data, and loads the pointer to them.
LockData = $FC9984

;; Unlocks an entry's data.
UnlockData = $FC9999

;; Finds the entry of a type in the table, and stores its place.
;; In: A = the type
;; Out: carry = set when there is none
FindEntry = $FC99A4

;; Disposes of the data of all entries, and makes the table empty.
;; Out: carry = set for an error in A
EmptyTable = $FC99CA

;; Deletes the scrap's file.
DeleteScrapFile = $FC9A2B

;; Reads the scrap from its file: the table, then the data of each entry. The file is then deleted.
;; Out: carry = set for an error in A
ReadScrap = $FC9A55

;; Reads the data of an entry into a new block, 65,535 bytes at a time.
;; Out: carry = set for an error in A
ReadEntry = $FC9BAE

;; Writes the scrap to a new file: the table, then the data of each entry. The entries are then freed.
;; Out: carry = set for an error in A
WriteScrap = $FC9C59

;; Writes the data of an entry. With more than 65,535 bytes it doesn't end before an error, a bug of Apple's: the
;; count for a part goes to the high word of the bytes that are left, so there are always more, and each part starts
;; at the data's start.
;; Out: carry = set for an error in A
WriteEntry = $FC9D94

;; Ends a call that made the system busy, with the direct page to pull. X has the error or 0, and Y the bytes of the
;; parameters.
EndBusyCall = $FEFCAA

;; Ends a call: moves the two return addresses over the parameters, and returns with the error in A and the carry set
;; if there is one. X has the error or 0, and Y the bytes of the parameters.
EndCall = $FEFCB4

;; Ends a call without an error. Y has the bytes of the parameters.
EndPlainCall = $FEFCED

