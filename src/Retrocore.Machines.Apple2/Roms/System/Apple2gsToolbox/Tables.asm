; retrocore: style=strict
;; The table of the tool sets in the ROM, and the Tool Locator's functions' ($012F-$01F2).

;; The tool pointer table: the count of its entries with this one, and the address of the function pointer table of
;; each tool set.
RomToolSets:
.if ROM_VERSION = 3
    .dword (RomToolSetsEnd - RomToolSets) / 4
    .dword FIRMWARE_BANK + LocatorFunctions
    .dword MemoryFunctions
    .dword FIRMWARE_BANK + MiscellaneousFunctions
    .dword QuickDrawFunctions
    .dword FIRMWARE_BANK + DeskFunctions
    .dword FIRMWARE_BANK + EventFunctions
    .dword SchedulerFunctions
    .dword SoundFunctions
    .dword AdbFunctions
    .dword SaneFunctions
    .dword FIRMWARE_BANK + MathFunctionTable
    .dword FIRMWARE_BANK + TextFunctions
    .dword RamDiskFunctions
    .dword WindowFunctions
    .dword MenuFunctions
    .dword ControlFunctions
    ; The System Loader, and QuickDraw's auxiliary set and the Print Manager, are not in the ROM.
    .repeat 3
    .dword FIRMWARE_BANK + NoFunctions
    .endrepeat
    .dword LineEditFunctions
    .dword DialogFunctions
    .dword ScrapFunctions
    ; Nor are the Standard File Operations, a set without a name, and the two sets for music.
    .repeat 4
    .dword FIRMWARE_BANK + NoFunctions
    .endrepeat
    .dword FontFunctions
    .dword ListFunctions
    ; Tool sets 29 to 48 are not in the ROM.
    .repeat LAST_TOOL_SET - LAST_ROM_TOOL_SET
    .dword FIRMWARE_BANK + NoFunctions
    .endrepeat
.else
    .dword (RomToolSetsEnd - RomToolSets) / 4
    .dword FIRMWARE_BANK + LocatorFunctions
    .dword MemoryFunctions
    .dword FIRMWARE_BANK + MiscellaneousFunctions
    .dword FIRMWARE_BANK + QuickDrawFunctions
    .dword FIRMWARE_BANK + DeskFunctions
    .dword FIRMWARE_BANK + EventFunctions
.if ROM_VERSION = 0
    .dword FIRMWARE_BANK + SchedulerFunctions
.else
    .dword SchedulerFunctions
.endif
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
.endif

;; The byte after <RomToolSets>.
RomToolSetsEnd:

;; The functions of the Tool Locator, tool set 1: the count of entries with this one, and each function's address less
;; one.
LocatorFunctions:
    .dword (LocatorFunctionsEnd - LocatorFunctions) / 4
    .dword FIRMWARE_BANK + TLBootInit - 1
.if ROM_VERSION = 3
    .dword FIRMWARE_BANK + TLStartUp - 1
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
    .dword FIRMWARE_BANK + LoadTools - 1
    .dword FIRMWARE_BANK + LoadOneTool - 1
    .dword FIRMWARE_BANK + UnloadOneTool - 1
    .dword TLMountVolume - 1
    .dword TLTextMountVolume - 1
    .dword SaveTextState - 1
    .dword RestoreTextState - 1
    .dword MessageCenter - 1
    .dword FIRMWARE_BANK + SetDefaultTPT - 1
    .dword MessageByName - 1
    .dword StartUpTools - 1
    .dword ShutDownTools - 1
.else
.if ROM_VERSION = 0
    .dword FIRMWARE_BANK + TLStartUp - 1
.else
    .dword FIRMWARE_BANK + TLShutDown - 1
.endif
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
.endif

;; The byte after <LocatorFunctions>.
LocatorFunctionsEnd:

;; The function pointer table of a tool set that is not there: a count of 0.
NoFunctions:
    .dword 0

;; The user's tool pointer table before a program has a tool set of its own: only the count of its entries.
NoUserTools:
    .dword 1
