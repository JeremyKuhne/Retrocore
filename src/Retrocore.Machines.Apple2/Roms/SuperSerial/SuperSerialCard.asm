; retrocore: style=strict
;; APPLE SUPER SERIAL CARD FIRMWARE (341-0065-A)
;;
;; The 6502 firmware of Apple's Super Serial Card for the Apple II, in its 2 KB ROM. The card is a 6551 serial chip,
;; two blocks of switches and this ROM. Larry Kenyon wrote the firmware between January and April 1981.
;;
;; Assembles byte-identically to the 341-0065-A ROM (2048 bytes, SHA-1 6dab633470c6bc4cb3e81d09fda46597caf8ee57).
;; Maintained by hand; SuperSerialSourceTests pins it by digest. The emulator's card runs it.
;;
;; WHERE IT RUNS
;;
;; The ROM's first seven pages answer at $C800-$CEFF, the space every card shares, once an access to the card's own
;; page, $Cn00, has given it to this card. Its last page is that own page, so it runs at $Cn00 for slot n and holds
;; no absolute address in itself. It is written here at $C700, as if the card were in slot 7. The card gives the
;; shared space up on any access to $CF00-$CFFF, which is why the ROM leaves that page alone.
;;
;; THE MODES
;;
;; Two switches, SW1-5 and SW1-6, choose what the card stands in for:
;;
;;   Printer - formats output for a printer: a line width, a carriage return at the end of a long line, tabs. Apple's
;;     listing calls it PPC, after the Parallel Printer Card.
;;   Communications - talks to a modem or another computer, with a terminal mode. The listing calls it CIC, after the
;;     Communications Interface Card.
;;   P8 and P8A emulation - behave as the older Serial Interface Card with its P8 or P8A firmware. P8A waits for the
;;     printer to acknowledge each block of characters. The listing calls them SIC.
;;
;; THE CALLS
;;
;;   $Cn00 - `PR#n` and `IN#n` come here: <BasicInitialize> sets the card up and points BASIC's hooks at the next two.
;;   $Cn05 - <BasicInput>, a character in.
;;   $Cn07 - <BasicOutput>, a character out.
;;   $Cn0D-$Cn10 - where Pascal 1.1's four routines start in the page: initialize, read, write and status.
;;   $C800, $C84D, $C9AA - <PascalInitialize>, <SetUpCard::PascalReadOld> and <PascalWrite>, which Pascal 1.0
;;       calls directly.
;;   $C93D, $C941 - <WriteForBasic::BatchReceive> and <WriteForBasic::BatchSend>, which move a block of memory.
;;
;; Inside, X holds $Cn, to reach the slot's screen holes, and Y holds $n0, to reach the card's ports, whenever a
;; routine needs them. <Character> holds the character being sent or received, and <SlotOffset> holds $n0.
;;
;; NAMES
;;
;; The names are the SDK's own. The old names, in each definition's historical names, are those of Apple's listing in
;; the card's manual (SSCM81), appendix A.

.cpu Mos6502

.include "../System/IIeEquates.asm"
.include "../System/MonitorEntries.asm"
.include "SuperSerialEquates.asm"

.org $C800

.include "SuperSerialSetup.asm"
.include "SuperSerialBasic.asm"
.include "SuperSerialTerminal.asm"
.include "SuperSerialPort.asm"
.include "SuperSerialScreen.asm"
.include "SuperSerialCommands.asm"

.assert * = $CF00, "The shared pages end below $CF00, where an access gives them up."

; The card's own page, the ROM's last, which runs at $Cn00.
.logicalorg $C700

.include "SuperSerialPage.asm"

.assert * = $C800, "The card's page is 256 bytes."
