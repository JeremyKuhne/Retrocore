; retrocore: style=strict
;; The Apple IIgs Monitor ($F800-$FFFF of bank $FF)
;;
;; The Apple IIgs's Monitor keeps the IIe's entry points for programs in emulation mode, in the top 2 KB of ROM bank
;; $FF, which the language card's switches also show in bank $00. Its lo-res graphics, line input and command search are
;; still 8-bit code here. The rest is in the other 62 KB of the bank: the Monitor loads a function number into Y
;; (FirmwareFunctions.asm) and goes to <CallFirmware>, which turns native mode and the fast speed on and calls the
;; firmware's dispatcher, then puts both back. This file builds three Monitors, one for each ROM:
;;
;; - ROM 00 (1986), on the first Apple IIgs.
;; - ROM 01 (1987), its replacement.
;; - ROM 03 (1989), of the 1 MB logic board.
;;
;; The firmware runs with 65C816 registers and banks the IIe does not have. The entries here expect what Apple's
;; *Apple IIgs Firmware Reference* asks of a caller: emulation mode, binary arithmetic, and the program bank, the data
;; bank and the direct page all 0. The reference lists the entry points Apple promised to keep, and each has an
;; `.assert` for its address.
;;
;; The commands are more than the IIe's: they work on 24-bit addresses, show and set the 65C816's registers, fill and
;; search memory, assemble, disassemble 65C816 code, call the Toolbox, and do 32-bit arithmetic. Almost all of them run
;; in the firmware (<Commands::RunFirmwareCommand>).
;;
;; `ROM_VERSION` picks the ROM: 0, 1 (the default) or 3. Each build assembles byte-identically to $F800-$FFFF of that
;; ROM's bank $FF. The source uses the names of the IIe's Monitor for what kept its place and its job, and shares its
;; lo-res graphics (Monitor/LowRes.asm), which did not change, and its page zero and soft switches (IIeEquates.asm).
;;
;; The address ranges at the top of the files are ROM 01's; those of the others start or end a few bytes away in places.
;;
;; Maintained by hand. Apple2gsSourceTests checks that every build assembles byte-identically, and the root refuses any
;; other `ROM_VERSION`.

.ifndef ROM_VERSION
ROM_VERSION = 1
.endif
; Only the three builds the digest tests check.
.assert ROM_VERSION = 0 || ROM_VERSION = 1 || ROM_VERSION = 3, "ROM_VERSION is 0, 1 or 3."
.cpu W65C816

; The Monitor is entered in emulation mode, where every register but S and the program counter is 8 bits.
.a8
.i8

; Apple II text has bit 7 set, so this source's characters and strings assemble that way.
.repeat 128, character
.charmap character, character | $80
.endrepeat

; The IIe's page zero, low memory, soft switches and keys.
.include "IIeEquates.asm"

; Page zero not in IIeEquates.asm, because DOS has names of its own spelled the same.

;; The high byte of the pointer at <SlotPointer>: <Startup::PowerUp> counts it down from the page of the first slot it
;; tries to $C1.
;; See: <SlotPointer>, <ExpansionRomSlot>
LOC1 = $01

;; The cursor's line on the screen, 0-23.
;;
;; It counts from the top of the screen, not of the window. <VerticalTabTo>, <CursorUp> and <LineFeed> change it, and
;; <VerticalTab> sets <TextBase>/<TextBaseHigh> for it.
;; See: <CursorColumn>, <TextBase>, <WindowTop>, <WindowBottom>, <VerticalTab>
CV = $25

; The Apple IIgs's soft switches, the firmware's memory in bank $E1 and the entries the Monitor calls.
.include "Apple2gsMonitor/Equates.asm"
.include "Apple2gsMonitor/FunctionEntries.asm"

; The numbers of the functions the Monitor has the firmware run.
.include "Apple2gsMonitor/FirmwareFunctions.asm"

; Values several of the Monitor's files use.

;; <InverseMask> for normal text: printable characters print as they are.
TEXT_NORMAL = $FF

;; Added to a slot number to make the high byte of its ROM's page, $Cn00.
SLOT_ROM_PAGE = $C0

.org $F800

.include "Monitor/LowRes.asm"
.include "Apple2gsMonitor/FirmwareCalls.asm"
.include "Apple2gsMonitor/PowerUp.asm"
.include "Apple2gsMonitor/CommandTables.asm"
.include "Apple2gsMonitor/Reset.asm"
.include "Apple2gsMonitor/Screen.asm"
.include "Apple2gsMonitor/LineInput.asm"
.include "Apple2gsMonitor/Commands.asm"
.include "Apple2gsMonitor/CommandLine.asm"
