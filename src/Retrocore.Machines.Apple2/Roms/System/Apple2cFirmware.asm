; retrocore: style=strict
;; APPLE IIC FIRMWARE ($C100-$CFFF)
;;
;; The $C100-$CFFF ROM of the Apple IIc and the IIc Plus, by ROM_VERSION, the ROM's own version byte at $FBBF:
;;
;; - $FF, the default: the first ROM, of 1984, 16K.
;; - 0: the second, of 1985, 32K, with SmartPort for the UniDisk 3.5.
;; - 3: the third, of 1986, with the memory expansion card, which takes port 4 from the mouse. The mouse is in port 7.
;; - 4: the fourth, which corrects the third.
;; - 5: the IIc Plus's, of 1988, with its accelerator and its built-in 3.5-inch drive.
;;
;; A 32K ROM has two banks. This is the first one's, the bank that is in after a reset. The IIc has no slots, so no
;; card's ROM takes its place: each page serves as a port. It assembles byte-identically from these files, in address
;; order. Those that all the ROMs have:
;;
;; - Apple2cFirmware/SerialPages.asm, $C100-$C2FF: port 1, for a printer, and port 2, for a modem.
;; - Apple2cFirmware/VideoEntry.asm, $C300-$C3FF: port 3, the 40 and 80-column video firmware's entries, <Port3>, with
;;   the 128K routines <Port3::AuxMove> and <Port3::AuxTransfer>.
;; - Apple2cFirmware/DiskBoot.asm, from $C600: port 6, the disk's start, and in the first ROM the external drive's.
;; - Apple2cFirmware/VideoScreen.asm, VideoControl.asm, VideoMode.asm and Pascal.asm, $CB30-$CF85: the video firmware:
;;   scrolling and clearing, the cursor, the escape sequences and control characters, 40 and 80 columns, and Pascal's
;;   screen.
;;
;; The first ROM's other files:
;;
;; - Apple2cFirmware/MouseEntries.asm, MouseRoutines.asm and MouseInterrupts.asm, $C400-$C5FF: port 4, the mouse.
;;   `WriteNumber.asm` is in it.
;; - Apple2cFirmware/SelfTestPage.asm, $C740-$C7FF: the memory exercise that a reset with both Apple keys held starts,
;;   and the mouse for `BASIC`. `ReadMouseLine.asm` is in it.
;; - Apple2cFirmware/Interrupts.asm, $C800-$C9C6: <HandleInterrupt>, where the IRQ vector at $FFFE points, and the
;;   buffers of the keyboard and the serial ports.
;; - Apple2cFirmware/SerialCommands.asm, with SerialSettings.asm, $C9C7-$CB2F: the commands typed to a serial port.
;; - Apple2cFirmware/AuxiliaryMoves.asm, $CF86-$CFFF: the 128K routines.
;;
;; The later ROMs', most of whose serial, mouse and disk routines are in the second bank (Apple2cSecondBank.asm):
;;
;; - Apple2cFirmware/MouseEntries.asm and MouseRoutines.asm in port 4, $C400-$C4FF, in ROM 0, and from ROM 3 on
;;   MemoryCardPage.asm there, and MouseEntries.asm with MouseCalls.asm in port 7, $C700-$C77F.
;; - Apple2cFirmware/SmartPortPage.asm, $C500-$C5FF: port 5, SmartPort.
;; - Apple2cFirmware/AppleTalkPage.asm, $C700-$C77F in ROM 0: port 7, the start from an AppleTalk network.
;; - Apple2cFirmware/BankCalls.asm, $C780-$C7FF: the ways into the second bank and back.
;; - Apple2cFirmware/InterruptsTwoBanks.asm, $C800-$C91C: <HandleInterrupt>, and reading the keyboard.
;; - `Apple2cFirmware/MiniAssembler.asm`, $C91D-$CA42, and Stepper.asm, $CA43-$CB2F: the Monitor's `!`
;;   command, and its step and trace.
;; - Apple2cFirmware/FirmwareEnd.asm, $CF86-$CFFF: tables, and routines with no room elsewhere.
;;
;; The Monitor of the same ROM (Monitor.asm with MONITOR 3) calls into it at fixed addresses, and it calls the Monitor
;; at those in Apple2cFirmware/Equates.asm and MonitorEntriesLater.asm. The names come from Apple's own listing of the
;; first ROM (IICREF84), which each one's Also line gives, and the mini-assembler's and the stepper's from those of the
;; Enhanced IIe and the Apple II. The code's comments and structure are Retrocore's.
;;
;; Maintained by hand. The SystemSourceTests digests check that it assembles byte-identically.

.cpu Ncr65C02

; Apple II text has bit 7 set, so this source's characters and strings assemble that way.
.repeat 128, character
.charmap character, character | $80
.endrepeat

; The ROM's version, which the SDK predefines; this is the default.
.ifndef ROM_VERSION
ROM_VERSION = $FF
.endif
.assert ROM_VERSION = $FF || ROM_VERSION = 0 || (ROM_VERSION >= 3 && ROM_VERSION <= 5), "There is no such IIc ROM."

; The page zero, soft switches and keys the IIc shares with the IIe, the names of the control characters, what the
; Monitor and the firmware share, and the firmware's own equates.
.include "IIeEquates.asm"
.include "ControlCodes.asm"
.include "Apple2cMemory.asm"
.include "Apple2cFirmware/Equates.asm"
.include "Apple2cFirmware/MouseEquates.asm"
.include "Apple2cFirmware/DiskBootEquates.asm"
.if ROM_VERSION != $FF
.include "Apple2cFirmware/MonitorEntriesLater.asm"
.include "Apple2cFirmware/SecondBank.asm"
.endif

.org $C100
.include "Apple2cFirmware/SerialPages.asm"
.include "Apple2cFirmware/VideoEntry.asm"
.if ROM_VERSION = $FF
.include "Apple2cFirmware/MouseEntries.asm"
.include "Apple2cFirmware/MouseRoutines.asm"
.include "Apple2cFirmware/MouseInterrupts.asm"
.include "Apple2cFirmware/DiskBoot.asm"
.include "Apple2cFirmware/SelfTestPage.asm"
.include "Apple2cFirmware/Interrupts.asm"
.include "Apple2cFirmware/SerialCommands.asm"
.else
.if ROM_VERSION = 0
.include "Apple2cFirmware/MouseEntries.asm"
.include "Apple2cFirmware/MouseRoutines.asm"
.else
.include "Apple2cFirmware/MemoryCardPage.asm"
.endif
.include "Apple2cFirmware/SmartPortPage.asm"
.include "Apple2cFirmware/DiskBoot.asm"
.if ROM_VERSION = 0
.include "Apple2cFirmware/AppleTalkPage.asm"
.else
.include "Apple2cFirmware/MouseEntries.asm"
.include "Apple2cFirmware/MouseCalls.asm"
.endif
.include "Apple2cFirmware/BankCalls.asm"
.include "Apple2cFirmware/InterruptsTwoBanks.asm"
.include "Apple2cFirmware/MiniAssembler.asm"
.include "Apple2cFirmware/Stepper.asm"
.endif
.include "Apple2cFirmware/VideoScreen.asm"
.include "Apple2cFirmware/VideoControl.asm"
.include "Apple2cFirmware/VideoMode.asm"
.include "Apple2cFirmware/Pascal.asm"
.if ROM_VERSION = $FF
.include "Apple2cFirmware/AuxiliaryMoves.asm"
.else
.include "Apple2cFirmware/FirmwareEnd.asm"
.endif
