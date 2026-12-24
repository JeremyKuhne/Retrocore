; retrocore: style=strict
;; The Apple IIgs's firmware functions ($86BB-$C0FF of ROM 01's bank $FF)
;;
;; What the Monitor and the 80-column firmware have <Apple2gsMonitor:CallFirmware> do, and the firmware around it in
;; the ROM's bank $FF, assembles byte-identically from these files, in address order:
;;
;; - Apple2gsFunctions/PanelMessageTable.asm, $86BB-$88C4: <MessageTable>, the addresses of the messages.
;; - Apple2gsFunctions/PanelTables.asm, $88C5-$89DB: the Control Panel's tables of its screens and settings.
;; - Apple2gsFunctions/PanelMessages.asm, $89DC-$91AB: the messages, <PanelMessages>.
;; - Apple2gsFunctions/StartupMenu.asm, $91AC-$9282: the Alternate Display Mode accessory and the startup menu.
;; - Apple2gsFunctions/PanelSettings.asm, $9283-$9611: the <ControlPanel>, and the keys that change its settings.
;; - Apple2gsFunctions/PanelScreens.asm, $9612-$9A4E: how it prints its screens.
;; - Apple2gsFunctions/PanelKeys.asm, $9A4F-$9AA7: its keys.
;; - Apple2gsFunctions/PanelInput.asm, $9AA8-$9BE1: its tables for a screen, and what the time and the text need.
;; - Apple2gsFunctions/PanelTime.asm, $9BE2-$9C50: the time each second, and the screen holes that it saves.
;; - Apple2gsFunctions/Mouse.asm, $9C51-$9F87: the mouse firmware, which slot 4's ROM calls.
;; - Apple2gsFunctions/Dispatcher.asm, $9F88-$A05C: <DispatchFunction> and its tables of the functions.
;; - Apple2gsFunctions/State.asm, $A05D-$A2A2: the bell, the standard registers, paddles, and what starts at power-up.
;; - Apple2gsFunctions/Registers.asm, $A2A3-$A4E5: the T, S and "=" commands, and the registers shown after a BRK.
;; - Apple2gsFunctions/Errors.asm, $A4E6-$A5D3: a fatal system error, and no startup device.
;; - Apple2gsFunctions/Arithmetic.asm, $A5D4-$A683: the "+", "-", "*" and "_" commands.
;; - Apple2gsFunctions/RomTools.asm, $A684-$A6A7: a ROM with tools in bank $F8.
;; - Apple2gsFunctions/Run.asm, $A6A8-$A830: the R, G, X and U commands.
;; - Apple2gsFunctions/Time.asm, $A831-$A8FB: the "=T" command.
;; - Apple2gsFunctions/BankZero.asm, $A8FC-$A98B: calls to the Monitor and the 80-column firmware in bank $00.
;; - Apple2gsFunctions/Accessories.asm, $A98C-$AA51: the heartbeat task that copies text page two, and the Monitor as a
;;   desk accessory.
;; - Apple2gsFunctions/Examine.asm, $AA52-$AACF: showing memory.
;; - Apple2gsFunctions/Disassembler.asm, $AAD0-$AF28: the L command.
;; - Apple2gsFunctions/Assembler.asm, $AF29-$B146: the "!" command, the mini-assembler.
;; - Apple2gsFunctions/Numbers.asm, $B147-$B254: numbers read from the input line, and stored.
;; - Apple2gsFunctions/Text.asm, $B255-$B362: the text screen.
;; - Apple2gsFunctions/Memory.asm, $B363-$B4F1: memory in any bank, and the Z, M, V, "\" and P commands.
;; - Apple2gsFunctions/BatteryRam.asm, $B4F2-$B685: the clock chip's memory and time.
;; - Apple2gsFunctions/Devices.asm, $B686-$B7B3: the devices' reset and the Control Panel's settings.
;; - Apple2gsFunctions/Interrupts.asm, $B7B4-$BB10: the interrupt handler.
;; - Apple2gsFunctions/Startup.asm, $BB11-$BD73: the copyright notices, and what the firmware's vectors start as.
;; - Apple2gsFunctions/Scheduler.asm, $BD74-$C069: the Super Hi-Res lines' addresses, and the Scheduler tool set.
;; - Apple2gsFunctions/InterruptEntries.asm, $C06A-$C07F: where the hardware's interrupt vectors go.
;; - Apple2gsFunctions/Messages.asm, $C080-$C0FF: printing the firmware's messages.
;;
;; The source assembles in bank $00, as the Monitor's does, and <FIRMWARE_BANK> is in the addresses that need the bank.
;; The functions run in bank $FF, in native mode with 8-bit registers, at the fast speed.
;;
;; `ROM_VERSION` picks the ROM: 0, 1 (the default) or 3. The address ranges here and at the top of the files are ROM
;; 01's.
;;
;; ROM 00 has this at $86CC-$C0FF of bank $FF, in the same order. Its Scheduler is in bank $FE, in
;; Apple2gsToolbox/SchedulerRom00.asm.
;;
;; ROM 03 has this at $7600-$C0FF of bank $FF, in the order of the includes below, with the Scheduler in bank $FC, and
;; these files of its own:
;;
;; - `Apple2gsFunctions/FirmwareVectors.asm`, $7600-$7628: the jumps in bank $E1 that the firmware itself uses.
;; - Apple2gsFunctions/SystemCalls.asm, $78D3-$795B: GS/OS's calls for the speed and the slots.
;; - `Apple2gsFunctions/SavedState.asm`, $7A2E-$7B6F: the program's state, between the steps of a program.
;; - Apple2gsFunctions/AdbReset.asm, $7F62-$81C1: the ADB microcontroller's start.
;; - Apple2gsFunctions/Stepping.asm, $9D60-$A2D5: the S and T commands, which run a program step by step.
;; - `Apple2gsFunctions/MoveInfo.asm`, $B541-$B760: GS/OS's data mover.
;;
;; Maintained by hand. Apple2gsSourceTests checks that it assembles byte-identically.

.ifndef ROM_VERSION
ROM_VERSION = 1
.endif
; Only the builds the digest tests check.
.assert ROM_VERSION = 0 || ROM_VERSION = 1 || ROM_VERSION = 3, "ROM_VERSION is 0, 1 or 3."
.cpu W65C816

; The functions run in native mode with 8-bit registers.
.a8
.i8

; Apple II text has bit 7 set, so this source's characters and strings assemble that way.
.repeat 128, character
.charmap character, character | $80
.endrepeat

; The IIe's page zero, soft switches and keys, and the Monitor's entry points.
.include "IIeEquates.asm"
.include "MonitorEntries.asm"

; The Apple IIgs's soft switches, the numbers of the functions, and the names of what this source does not have.
.include "Apple2gsMonitor/Equates.asm"
.include "Apple2gsMonitor/FirmwareFunctions.asm"
.include "Apple2gsFunctions/Equates.asm"
.include "Apple2gsFunctions/SlotEntries.asm"
.include "Apple2gsFunctions/PanelEquates.asm"

.if ROM_VERSION = 3
.org $7600

.include "Apple2gsFunctions/FirmwareVectors.asm"
.include "Apple2gsFunctions/Dispatcher.asm"
.include "Apple2gsFunctions/Mouse.asm"
.include "Apple2gsFunctions/SystemCalls.asm"
.include "Apple2gsFunctions/Accessories.asm"
.include "Apple2gsFunctions/SavedState.asm"
.include "Apple2gsFunctions/Startup.asm"
.include "Apple2gsFunctions/AdbReset.asm"
.include "Apple2gsFunctions/PanelTime.asm"
.include "Apple2gsFunctions/PanelKeys.asm"
.include "Apple2gsFunctions/PanelTables.asm"
.include "Apple2gsFunctions/PanelMessageTable.asm"
.include "Apple2gsFunctions/PanelMessages.asm"
.include "Apple2gsFunctions/StartupMenu.asm"
.include "Apple2gsFunctions/PanelSettings.asm"
.include "Apple2gsFunctions/PanelScreens.asm"
.include "Apple2gsFunctions/PanelInput.asm"
.include "Apple2gsFunctions/State.asm"
.include "Apple2gsFunctions/Registers.asm"
.include "Apple2gsFunctions/Errors.asm"
.include "Apple2gsFunctions/Arithmetic.asm"
.include "Apple2gsFunctions/RomTools.asm"
.include "Apple2gsFunctions/Run.asm"
.include "Apple2gsFunctions/Time.asm"
.include "Apple2gsFunctions/BankZero.asm"
.include "Apple2gsFunctions/Examine.asm"
.include "Apple2gsFunctions/Disassembler.asm"
.include "Apple2gsFunctions/Assembler.asm"
.include "Apple2gsFunctions/Numbers.asm"
.include "Apple2gsFunctions/Text.asm"
.include "Apple2gsFunctions/Memory.asm"
.include "Apple2gsFunctions/BatteryRam.asm"
.include "Apple2gsFunctions/Devices.asm"
.include "Apple2gsFunctions/Interrupts.asm"
.include "Apple2gsFunctions/InterruptEntries.asm"
.include "Apple2gsFunctions/Messages.asm"
.else
.if ROM_VERSION = 0
.org $86CC
.else
.org $86BB
.endif

.include "Apple2gsFunctions/PanelMessageTable.asm"
.include "Apple2gsFunctions/PanelTables.asm"
.include "Apple2gsFunctions/PanelMessages.asm"
.include "Apple2gsFunctions/StartupMenu.asm"
.include "Apple2gsFunctions/PanelSettings.asm"
.include "Apple2gsFunctions/PanelScreens.asm"
.include "Apple2gsFunctions/PanelKeys.asm"
.include "Apple2gsFunctions/PanelInput.asm"
.include "Apple2gsFunctions/PanelTime.asm"
.include "Apple2gsFunctions/Mouse.asm"
.include "Apple2gsFunctions/Dispatcher.asm"
.include "Apple2gsFunctions/State.asm"
.include "Apple2gsFunctions/Registers.asm"
.include "Apple2gsFunctions/Errors.asm"
.include "Apple2gsFunctions/Arithmetic.asm"
.include "Apple2gsFunctions/RomTools.asm"
.include "Apple2gsFunctions/Run.asm"
.include "Apple2gsFunctions/Time.asm"
.include "Apple2gsFunctions/BankZero.asm"
.include "Apple2gsFunctions/Accessories.asm"
.include "Apple2gsFunctions/Examine.asm"
.include "Apple2gsFunctions/Disassembler.asm"
.include "Apple2gsFunctions/Assembler.asm"
.include "Apple2gsFunctions/Numbers.asm"
.include "Apple2gsFunctions/Text.asm"
.include "Apple2gsFunctions/Memory.asm"
.include "Apple2gsFunctions/BatteryRam.asm"
.include "Apple2gsFunctions/Devices.asm"
.include "Apple2gsFunctions/Interrupts.asm"
.include "Apple2gsFunctions/Startup.asm"
.if ROM_VERSION = 1
.include "Apple2gsFunctions/Scheduler.asm"
.endif
.include "Apple2gsFunctions/InterruptEntries.asm"
.include "Apple2gsFunctions/Messages.asm"
.endif

; The functions the Monitor calls near, at the addresses it has.
.if ROM_VERSION = 1
.assert CallCharacterOut = $A959, "CallCharacterOut must stay at $A959."
.assert CallScreenOut = $A95E, "CallScreenOut must stay at $A95E."
.assert CallResetScreen = $A97B, "CallResetScreen must stay at $A97B."
.endif
