; retrocore: style=strict
;; The Macintosh SE's own low-memory globals
;;
;; The variables that the Macintosh SE's 256K ROM, or a system it starts, keeps and the 128K ROM doesn't, by the names
;; and at the addresses of *Inside Macintosh*, Volume V's appendix D (INSIDEMAC5). The descriptions are Retrocore's.
;; The earlier ones are in `LowMemory.asm` and `LowMemory128KRom.asm`. The appendix's other names are left out: most are
;; the Macintosh II's, and some, such as `TimeSCSIDB`, this ROM leaves unset.

.cpu M68000

;; The Apple Desktop Bus address of the keyboard that was used last, as System 6 keeps it: a byte. The ROM's own
;; keyboard driver has the auto-key event's key code there.
KbdLast = $0218

;; How many times the processor runs a DBRA instruction in a millisecond: a word.
TimeDBRA = $0D00

;; How many times the processor can reach the serial controller in a millisecond: a word.
TimeSCCDB = $0D02
