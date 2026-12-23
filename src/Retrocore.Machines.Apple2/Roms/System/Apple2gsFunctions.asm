; retrocore: style=strict
;; The Apple IIgs's firmware functions, ROM 01 ($86BB-$C0FF of bank $FF)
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
;; - Apple2gsFunctions/PanelInput.asm, $9A4F-$9C50: its keys, its tables for a screen, and the time each second.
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
;; `ROM_VERSION` is 1: ROM 00 and ROM 03 have other versions of this code, which this source does not build.
;;
;; Maintained by hand. Apple2gsSourceTests checks that it assembles byte-identically.

.ifndef ROM_VERSION
ROM_VERSION = 1
.endif
; Only the build the digest test checks.
.assert ROM_VERSION = 1, "ROM_VERSION is 1."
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

.org $86BB

.include "Apple2gsFunctions/PanelMessageTable.asm"
.include "Apple2gsFunctions/PanelTables.asm"
.include "Apple2gsFunctions/PanelMessages.asm"
.include "Apple2gsFunctions/StartupMenu.asm"
.include "Apple2gsFunctions/PanelSettings.asm"
.include "Apple2gsFunctions/PanelScreens.asm"
.include "Apple2gsFunctions/PanelInput.asm"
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
.include "Apple2gsFunctions/Scheduler.asm"
.include "Apple2gsFunctions/InterruptEntries.asm"
.include "Apple2gsFunctions/Messages.asm"

; The functions the Monitor calls near, at the addresses it has.
.assert CallCharacterOut = $A959, "CallCharacterOut must stay at $A959."
.assert CallScreenOut = $A95E, "CallScreenOut must stay at $A95E."
.assert CallResetScreen = $A97B, "CallResetScreen must stay at $A97B."
