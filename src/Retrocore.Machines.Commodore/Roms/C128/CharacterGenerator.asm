;; COMMODORE 128 CHARACTER ROM 390059-01
;;
;; The 128's character ROM is 8K: the 64's 901225-01 for C64 mode, then the 128's own sets, the 64's with sixteen
;; lowercase letters drawn again (see the shared source's header). C64 mode draws from the first half and 128 mode
;; from the second.
;;
;; Maintained by hand; C128RomSourceTests checks that it assembles byte-identically.

C128 = 1

.include "../C64/CharacterGenerator.asm"
