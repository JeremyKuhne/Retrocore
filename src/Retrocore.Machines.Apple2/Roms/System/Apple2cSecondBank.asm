; retrocore: style=strict
;; APPLE IIC FIRMWARE, SECOND BANK ($C100-$FFFF)
;;
;; The second bank of the later Apple IIc ROMs, by ROM_VERSION, the ROM's own version byte at $FBBF: 0, the default, for
;; the second ROM, of 1985; 3 for the third, of 1986, which has the memory expansion card in port 4; 4 for the
;; fourth, which corrects the third; and 5 for the IIc Plus's, of 1988.
;;
;; A 32K ROM has two banks of 16K, and any access to <RomBankToggle> swaps them for the whole of $C100-$FFFF. The first
;; bank (Apple2cFirmware.asm, AppleSoft.asm and Monitor.asm) is in after a reset, and calls this one for most of the
;; work of the serial ports, the mouse, the disk drives and the memory card. Below $C100 are the switches: no program
;; sees the bank's first 256 bytes, which are 0.
;;
;; It assembles byte-identically from these files, in address order. Those that all four ROMs have, some with other
;; parts for the IIc Plus:
;;
;; - Apple2cSecondBank/Interrupts.asm, $C100-$C34D: the interrupts of the mouse, the serial ports and the keyboard, and
;;   sending and receiving at the serial ports.
;; - Apple2cFirmware/AuxiliaryMoves.asm, $C34E-$C3C5: the 128K routines, which the first ROM has too.
;; - Apple2cSecondBank/SelfTest.asm, from $C3C6: the self-test, which starts in SelfTestStart.asm and has its tables in
;;   SelfTestTables.asm.
;; - Apple2cSecondBank/BankCalls.asm, $C780-$C829: the ways between the banks.
;; - Apple2cSecondBank/SerialCommands.asm, $D000-$D248: the commands typed to a serial port.
;; - Apple2cSecondBank/MouseLine.asm, SelfTestStart.asm and Names.asm, from $D400: the mouse for `BASIC`, the start of
;;   the self-test, and the names of the people who made the machine.
;;
;; All but the IIc Plus's have Apple2cSecondBank/SmartPort.asm, with SmartPortPackets.asm and SmartPortCalls.asm,
;; $C880-$CFFF: the UniDisk 3.5 and other devices on the disk port's bus.
;;
;; The second ROM alone has Apple2cSecondBank/AppleTalk.asm, $C580-$C77F: the AppleTalk network. The later ones have
;; instead, with the IIc Plus's addresses in brackets where they differ:
;;
;; - Apple2cSecondBank/MemoryCardTransfers.asm, $C580-$C6C1 ($C58E-$C6CE): copying to and from the memory card, and its
;;   tables.
;; - Apple2cSecondBank/MouseCalls.asm, up to $C77F: the calls of the mouse from the first bank.
;; - Apple2cFirmware/MouseRoutines.asm, $D600-$D6CD: the mouse's calls, which the first two ROMs have in port 4's page.
;; - Apple2cSecondBank/MemoryCard.asm, from $D800 to $DB58 or, from the fourth on, $DB62: the memory card as a disk.
;; - Apple2cSecondBank/MemoryCardTest.asm, $DC00-$DF3C ($F800-$FB3C): the memory card's test.
;;
;; The IIc Plus's own files, for the MIG that shares the disk controller among its drives, and for the accelerator:
;;
;; - Apple2cPlus/BootCalls.asm, $C57A-$C58D: calls between the banks for the drives.
;; - Apple2cPlus/PacketSending.asm, ProgramMemory.asm, Disk525Writing.asm and DiskTables.asm, $C880-$CDFF: what reads
;;   the program's memory, and tables.
;; - `Apple2cPlus/RomTest.asm`, $D249-$D3B3: the self-test's test of the ROM.
;; - Apple2cPlus/Disk525Reading.asm, $DC00-$DDFF, and Disk525Calls.asm, $F3E5-$F7EC: the 5.25-inch drives.
;; - Apple2cPlus/Disk35Fields.asm, SmartPortDisks.asm, Disk35Calls.asm and Disk35Drive.asm, $E000-$EE3B: the 3.5-inch
;;   drives, and the calls to all of them.
;; - Apple2cPlus/SmartPortBus.asm, $EE3C-$F3E4: the start from a disk, and the devices on the disk port's bus.
;; - `Apple2cPlus/NoDisk.asm`, $FC00-$FC3B: what shows that no disk starts.
;; - Apple2cPlus/Accelerator.asm, $FCA8-$FE95: the accelerator.
;;
;; What is at $D000 and above only runs with the ROM read there and not the language card's RAM. The rest of the bank is
;; 0, up to the vectors and, in the IIc Plus, the ROM's checksum before them.
;;
;; The names come from Apple's own listing of the first ROM (IICREF84), where that has the same code, as each one's Also
;; line gives, and the memory card's from its manual's map of the ROM (IICMEM87). No listing of the later ROMs was
;; found. The code's comments and structure are Retrocore's.
;;
;; Maintained by hand. The SystemSourceTests digests check that it assembles byte-identically.

.cpu Ncr65C02

; Apple II text has bit 7 set, so this source's characters and strings assemble that way.
.repeat 128, character
.charmap character, character | $80
.endrepeat

; The ROM's version, which the SDK predefines; this is the default.
.ifndef ROM_VERSION
ROM_VERSION = 0
.endif
.assert ROM_VERSION = 0 || ROM_VERSION >= 3 && ROM_VERSION <= 5, "There is no source of such an IIc ROM's second bank."

.include "IIeEquates.asm"
.include "ControlCodes.asm"
.include "Apple2cMemory.asm"
.include "Apple2cFirmware/Equates.asm"
.include "Apple2cFirmware/MouseEquates.asm"
.if ROM_VERSION = 5
.include "IwmSwitches.asm"
.include "Apple2cSecondBank/SmartPortEquates.asm"
.include "Apple2cPlus/Equates.asm"
.else
.include "../DiskII/Switches.asm"
.endif
.include "Apple2cFirmware/SecondBank.asm"
.include "Apple2cSecondBank/Macros.asm"
.if ROM_VERSION != 0
.include "Apple2cSecondBank/MonitorEntries.asm"
.endif

;; The Monitor's reset, where the reset vector points, in the first bank.
ResetEntry = $FA62

.scope Mouse continued

;; The first bank's input entry of the mouse, for `BASIC`: its low byte is the same for ports 4 and 7.
InputEntry = $C405

.endscope

.org $C100
.include "Apple2cSecondBank/Interrupts.asm"
.include "Apple2cFirmware/AuxiliaryMoves.asm"
.include "Apple2cSecondBank/SelfTest.asm"

    ; Unused.
.if ROM_VERSION = 5
    .res $C57A - *
.include "Apple2cPlus/BootCalls.asm"
.else
    .res $C580 - *
.endif
.if ROM_VERSION = 0
.include "Apple2cSecondBank/AppleTalk.asm"
.else
.include "Apple2cSecondBank/MemoryCardTransfers.asm"
.include "Apple2cSecondBank/MouseCalls.asm"
.endif
.include "Apple2cSecondBank/BankCalls.asm"
.include "Apple2cSecondBank/SelfTestTables.asm"
.if ROM_VERSION = 5
.include "Apple2cPlus/PacketSending.asm"
.include "Apple2cPlus/ProgramMemory.asm"
.include "Apple2cPlus/Disk525Writing.asm"
.include "Apple2cPlus/DiskTables.asm"
.else
.include "Apple2cSecondBank/SmartPort.asm"
.endif

    ; Unused.
    .res $D000 - *
.include "Apple2cSecondBank/SerialCommands.asm"
.if ROM_VERSION = 5
.include "Apple2cPlus/RomTest.asm"
.endif

    ; Unused.
    .res $D400 - *
.include "Apple2cSecondBank/MouseLine.asm"
.include "Apple2cSecondBank/SelfTestStart.asm"
.include "Apple2cSecondBank/Names.asm"
.if ROM_VERSION != 0

    ; Unused.
    .res $D600 - *
.include "Apple2cFirmware/MouseRoutines.asm"

    ; Unused.
    .res $D800 - *
.include "Apple2cSecondBank/MemoryCard.asm"

    ; Unused.
    .res $DC00 - *
.if ROM_VERSION = 5
.include "Apple2cPlus/Disk525Reading.asm"

    ; Unused.
    .res $E000 - *
.include "Apple2cPlus/Disk35Fields.asm"
.include "Apple2cPlus/SmartPortDisks.asm"
.include "Apple2cPlus/Disk35Calls.asm"
.include "Apple2cPlus/Disk35Drive.asm"
.include "Apple2cPlus/SmartPortBus.asm"
.include "Apple2cPlus/Disk525Calls.asm"

    ; Unused.
    .res $F800 - *
.endif
.include "Apple2cSecondBank/MemoryCardTest.asm"
.if ROM_VERSION = 5

    ; Unused.
    .res $FC00 - *
.include "Apple2cPlus/NoDisk.asm"

    ; Unused.
    .res $FCA8 - *
.include "Apple2cPlus/Accelerator.asm"

    ; Unused.
    .res $FFF7 - *

;; The sum of both banks for <SelfTest::TestRom>, low byte first, and the exclusive OR of the sums.
RomChecksum:
    .byte $B2, $E6, $60
.endif
.endif

    ; Unused.
    .res $FFFA - *

;; The processor's vectors for NMI, reset, and IRQ and BRK, while this bank is in.
Vectors:
    .word ResetInFirstBank, ResetInFirstBank, InterruptInFirstBank
