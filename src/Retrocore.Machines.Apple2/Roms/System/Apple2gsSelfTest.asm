; retrocore: style=strict
;; The Apple IIgs's self-test ($7140-$7FFF of ROM 01's bank $FF)
;;
;; The twelve tests that run when the machine comes on, or is reset, with Open Apple and Option down, or for a burn-in,
;; assemble byte-identically from these files, in address order:
;;
;; - Apple2gsSelfTest/Runner.asm, $7140-$737A: <SelfTest>, the tests' table and the messages.
;; - Apple2gsSelfTest/Display.asm, $737B-$74AB: the screen, the burn-in's record and the printer.
;; - Apple2gsSelfTest/MemoryTests.asm, $74AC-$7641: <MemoryTest>.
;; - Apple2gsSelfTest/SerialTests.asm, $7642-$7796: <SerialTest>.
;; - Apple2gsSelfTest/SwitchTests.asm, $7797-$7873: <SwitchTest> and <SpeedTest>.
;; - Apple2gsSelfTest/InterruptTests.asm, $7874-$79E6: <InterruptTest>.
;; - Apple2gsSelfTest/RomTests.asm, $79E7-$7B0A: <RomTest>, <ClockTest> and <ShadowTest>.
;; - Apple2gsSelfTest/BatteryTests.asm, $7B0B-$7C85: <BatteryTest> and <AdbTest>.
;; - Apple2gsSelfTest/AddressTests.asm, $7C86-$7D34: <AddressTest>.
;; - Apple2gsSelfTest/SoundTests.asm, $7D35-$7FFF: `SoundTest`.
;;
;; Apple II technical note IIgs #95 has the tests and their codes. The names here are Retrocore's, except those with an
;; "Also:" line.
;;
;; A test starts with interrupts off, in native mode with 8-bit registers and with the data bank 0, and may change them.
;; The source assembles in bank $00, and <FIRMWARE_BANK> is in the addresses that need the bank.
;;
;; `ROM_VERSION` picks the ROM: 0, 1 (the default) or 3. The address ranges here and at the top of the files are ROM
;; 01's. In bank $FF, ROM 00 has this at $7400-$7FFF, without the last file and its test, and ROM 03 at $6400-$75FF.
;;
;; Maintained by hand. Apple2gsSourceTests checks that every build assembles byte-identically.

.ifndef ROM_VERSION
ROM_VERSION = 1
.endif
; Only the builds the digest test checks.
.assert ROM_VERSION = 0 || ROM_VERSION = 1 || ROM_VERSION = 3, "ROM_VERSION is 0, 1 or 3."
.cpu W65C816

; The firmware runs in native mode with 8-bit registers.
.a8
.i8

; The Apple IIgs's soft switches, slot 6's, and the self-test's memory.
.include "IIeEquates.asm"
.include "MonitorEntries.asm"
.include "Apple2gsMonitor/Equates.asm"
.include "../DiskII/Switches.asm"
.include "Apple2gsSelfTest/Equates.asm"

.if ROM_VERSION = 3
.org $6400
.elseif ROM_VERSION = 0
.org $7400
.else
.org $7140
.endif

.include "Apple2gsSelfTest/Runner.asm"
.include "Apple2gsSelfTest/Display.asm"
.include "Apple2gsSelfTest/MemoryTests.asm"
.include "Apple2gsSelfTest/SerialTests.asm"
.include "Apple2gsSelfTest/SwitchTests.asm"
.include "Apple2gsSelfTest/InterruptTests.asm"
.include "Apple2gsSelfTest/RomTests.asm"
.include "Apple2gsSelfTest/BatteryTests.asm"
.include "Apple2gsSelfTest/AddressTests.asm"
.if ROM_VERSION != 0
.include "Apple2gsSelfTest/SoundTests.asm"
.endif
