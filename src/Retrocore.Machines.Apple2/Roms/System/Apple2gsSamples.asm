; retrocore: style=strict
;; The Apple IIgs's sampled sound for the credits, ROM 03 ($1000-$3BFF of bank $FF)
;;
;; The sound that ROM 03 plays with the names of the people who made the machine assembles byte-identically from these
;; files, in address order:
;;
;; - Apple2gsSamples/FirstSound.asm, $1000-$1CFF: <CreditsSound1>, and a jump for ROM 01's programs.
;; - Apple2gsSamples/SecondSound.asm, $1D00-$3BFF: <CreditsSound2>.
;;
;; The Toolbox, in bank $FE, plays them with the Sound Tool Set's FFStartSound, one after the other: $0C pages and then
;; $1F, both with the frequency $F6. A sample is a byte, with $80 for silence. The *Toolbox Reference* has the call, in
;; volume 2's chapter 21.
;;
;; ROMs 00 and 01 show the credits without a sound.
;;
;; The source assembles in bank $00.
;;
;; Maintained by hand. Apple2gsToolSetSourceTests checks that it assembles byte-identically.

.ifndef ROM_VERSION
ROM_VERSION = 3
.endif
; Only the build the digest test checks.
.assert ROM_VERSION = 3, "ROM_VERSION is 3."
.cpu W65C816

.org $1000

.include "Apple2gsSamples/FirstSound.asm"
.include "Apple2gsSamples/SecondSound.asm"
