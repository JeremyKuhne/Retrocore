; retrocore: style=strict
;; The Event Manager's function table, tool set 6. ROM 03 has it before <ButtonBits> and the other small tables, and
;; ROM 01 after them.

;; The functions of the Event Manager: the count of entries with this one, and each function's address less one.
EventFunctions:
    .dword (EventFunctionsEnd - EventFunctions) / 4
    .dword FIRMWARE_BANK + EMBootInit - 1
    .dword FIRMWARE_BANK + EMStartUp - 1
    .dword FIRMWARE_BANK + EMShutDown - 1
    .dword FIRMWARE_BANK + EMVersion - 1
    .dword FIRMWARE_BANK + EMReset - 1
    .dword FIRMWARE_BANK + EMStatus - 1
    .dword FIRMWARE_BANK + Return0 - 1
    .dword FIRMWARE_BANK + Return0 - 1
    .dword FIRMWARE_BANK + DoWindows - 1
    .dword FIRMWARE_BANK + GetNextEvent - 1
    .dword FIRMWARE_BANK + EventAvail - 1
    .dword FIRMWARE_BANK + GetMouse - 1
    .dword FIRMWARE_BANK + Button - 1
    .dword FIRMWARE_BANK + StillDown - 1
    .dword FIRMWARE_BANK + WaitMouseUp - 1
    .dword FIRMWARE_BANK + TickCount - 1
    .dword FIRMWARE_BANK + GetDblTime - 1
    .dword FIRMWARE_BANK + GetCaretTime - 1
    .dword FIRMWARE_BANK + SetSwitch - 1
    .dword FIRMWARE_BANK + PostEvent - 1
    .dword FIRMWARE_BANK + FlushEvents - 1
    .dword FIRMWARE_BANK + GetOSEvent - 1
    .dword FIRMWARE_BANK + OSEventAvail - 1
    .dword FIRMWARE_BANK + SetEventMask - 1
    .dword FIRMWARE_BANK + FakeMouse - 1
.if ROM_VERSION = 3
    .dword FIRMWARE_BANK + SetAutoKeyLimit - 1
    .dword FIRMWARE_BANK + GetKeyTranslation - 1
    .dword FIRMWARE_BANK + SetKeyTranslation - 1
.endif

;; The byte after <EventFunctions>.
EventFunctionsEnd:
