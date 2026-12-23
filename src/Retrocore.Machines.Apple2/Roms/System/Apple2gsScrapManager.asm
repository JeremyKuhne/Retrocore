; retrocore: style=strict
;; The Apple IIgs's Scrap Manager, ROM 03 ($9382-$9E1D of bank $FC)
;;
;; Tool set 22, which keeps what the user cuts and copies, assembles byte-identically from these files, in address
;; order:
;;
;; - Apple2gsScrapManager/Calls.asm, $9382-$98FF: <ScrapFunctions>, <ScrapBootInit>, <PutScrap>, <GetScrap> and the
;;   other calls.
;; - Apple2gsScrapManager/ScrapFile.asm, $9900-$9E1D: <BeginCall>, <FindEntry>, <ReadScrap> and <WriteScrap>.
;;
;; The *Toolbox Reference* has the calls, in volume 2's chapter 20. ROM 01 doesn't have this tool set: a program on it
;; loads the set from its system disk.
;;
;; The scrap has an entry for each type of data in it. It is in memory, or in a file of the startup disk.
;;
;; The source assembles in bank $00, and <FIRMWARE_BANK> is in the addresses that need the bank.
;;
;; Maintained by hand. Apple2gsToolSetSourceTests checks that it assembles byte-identically.

.ifndef ROM_VERSION
ROM_VERSION = 3
.endif
; Only the build the digest test checks.
.assert ROM_VERSION = 3, "ROM_VERSION is 3."
.cpu W65C816

; The calls run in native mode with 16-bit registers.
.a16
.i16

.include "Apple2gsScrapManager/Equates.asm"

.org $9382

.include "Apple2gsScrapManager/Calls.asm"
.include "Apple2gsScrapManager/ScrapFile.asm"
