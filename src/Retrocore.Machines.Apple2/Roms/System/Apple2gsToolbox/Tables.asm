; retrocore: style=strict
;; The table of the tool sets in the ROM, and the Tool Locator's functions' ($012F-$01F2).

;; The tool pointer table: the count of its entries with this one, and the address of the function pointer table of
;; each tool set.
RomToolSets:
    .dword (RomToolSetsEnd - RomToolSets) / 4
    .dword FIRMWARE_BANK + LocatorFunctions
    .dword MemoryFunctions
    .dword FIRMWARE_BANK + MiscellaneousFunctions
    .dword FIRMWARE_BANK + QuickDrawFunctions
    .dword FIRMWARE_BANK + DeskFunctions
    .dword FIRMWARE_BANK + EventFunctions
    .dword SchedulerFunctions
    .dword SoundFunctions
    .dword AdbFunctions
    .dword FIRMWARE_BANK + SaneFunctions
    .dword FIRMWARE_BANK + MathFunctionTable
    .dword FIRMWARE_BANK + TextFunctions
    .dword RamDiskFunctions
    ; Tool sets 14 to 32 are not in the ROM.
    .repeat LAST_TOOL_SET - LAST_ROM_TOOL_SET
    .dword FIRMWARE_BANK + NoFunctions
    .endrepeat

;; The byte after <RomToolSets>.
RomToolSetsEnd:

;; The functions of the Tool Locator, tool set 1: the count of entries with this one, and each function's address less
;; one.
LocatorFunctions:
    .dword (LocatorFunctionsEnd - LocatorFunctions) / 4
    .dword FIRMWARE_BANK + TLBootInit - 1
    .dword FIRMWARE_BANK + TLShutDown - 1
    .dword FIRMWARE_BANK + TLShutDown - 1
    .dword FIRMWARE_BANK + TLVersion - 1
    .dword FIRMWARE_BANK + TLReset - 1
    .dword FIRMWARE_BANK + TLStatus - 1
    .dword FIRMWARE_BANK + IgnoreCall - 1
    .dword FIRMWARE_BANK + IgnoreCall - 1
    .dword FIRMWARE_BANK + GetTSPtr - 1
    .dword FIRMWARE_BANK + SetTSPtr - 1
    .dword FIRMWARE_BANK + GetFuncPtr - 1
    .dword FIRMWARE_BANK + GetWAP - 1
    .dword FIRMWARE_BANK + SetWAP - 1

;; The byte after <LocatorFunctions>.
LocatorFunctionsEnd:

;; The function pointer table of a tool set that is not there: a count of 0.
NoFunctions:
    .dword 0

;; The user's tool pointer table before a program has a tool set of its own: only the count of its entries.
NoUserTools:
    .dword 1
