; retrocore: style=strict
;; VIDEX VIDEOTERM FIRMWARE, VERSION 2.4
;;
;; The 6502 firmware of Videx's Videoterm, a card that gives the Apple II and II Plus a screen of 80 columns by 24 rows
;; with lowercase letters. The card has a 6845 video controller, 2 KB of screen memory, this 1 KB ROM and a character
;; generator, in VideotermCharacters.asm. Darrell Aldrich wrote the firmware in 1981.
;;
;; Assembles byte-identically to the 60 Hz version of the ROM (1024 bytes, SHA-1 of a dump's first 1 KB
;; 123caa26c044d73ec94fcd97d90baef968d9df44). Maintained by hand; VideotermSourceTests pins it by digest. The emulator's
;; card runs it.
;;
;; WHERE IT RUNS
;;
;; The ROM answers at $C800-$CBFF, in the space every card shares, once an access to the card's own page has given it to
;; this card. Its last page is that own page too, so it is written here at $C300: this version works in slot 3 alone.
;; Its variables and ports are at slot 3's addresses, and <StartCall::SetHooks> puts $C3 in BASIC's hooks.
;;
;; THE SCREEN
;;
;; The 6845 shows 1920 characters from <ScreenStart> on, going round in the 2 KB. Scrolling moves <ScreenStart> by a row
;; and clears the row that comes in, and moves no characters. The 6502 sees 512 bytes at a time, at <ScreenMemory>:
;; <FindCharacter> works out which, and where.
;;
;; THE CALLS
;;
;;   $C300 - `PR#3` and `IN#3` come here: <BasicInitialize> sets the card up and points BASIC's hooks at the next two.
;;   $C305 - <BasicOutput::InputEntry>, a character in, which the card then reaches through <ReadHook>.
;;   $C307 - <BasicOutput>, a character out.
;;   $C30D-$C310 - where Pascal 1.1's four routines start in the page: initialize, read, write and status.
;;   $C800, $C84D, $C9AA - <SetUp>, <ReadKey::Poll> and <PascalOutput::Show>, which Pascal 1.0 calls directly.
;;
;; WHAT IT TAKES
;;
;; The control characters are in <ControlTable>, and the keys after ESC in <EscapeTable> and <EscapeKeyTable>.
;;
;; NAMES
;;
;; The names are the SDK's own. The historical names are those of Videx's listing in the card's manual (VTERM82),
;; chapter 5.

.cpu Mos6502

.include "../System/IIeEquates.asm"
.include "../System/MonitorEntries.asm"
.include "VideotermEquates.asm"

.org $C800

.include "VideotermScreen.asm"

.assert * = $CB00, "The shared pages that are not the card's own end at $CB00."

; The card's own page, the ROM's last, which runs at $C300.
.logicalorg $C300

.include "VideotermPage.asm"

.assert * = $C400, "The card's page is 256 bytes."
