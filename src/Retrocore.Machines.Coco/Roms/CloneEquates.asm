;; TRS-80 COLOR COMPUTER CLONE EQUATES: WHOSE ROM A BUILD MAKES
;;
;; The Brazilian and Mexican makers of Color Computers of their own took Tandy's ROMs, changed the messages, and
;; mended or added a few instructions. ColorBasic.asm, ExtendedBasic.asm, DiskBasic.asm and Coco3.asm include
;; this file and build each maker's ROM where CLONE names it, from the version it was made from.
;;
;; Maintained by hand. CocoRomSourceTests check that each clone's ROMs assemble byte-identically.

;; Tandy's own ROMs, the default.
CLONE_NONE = 0
;; Prológica's CP 400, from Brazil: Color BASIC 1.1 and Extended BASIC 1.1, and its CP 450 controller's Disk BASIC,
;; from 1.1, with Cp450.asm.
CLONE_CP400 = 1
;; Dynacom's MX-1600, from Brazil: Color BASIC 1.2 and Extended BASIC 1.1.
CLONE_MX1600 = 2
;; LZ's Color 64, from Brazil, whose ROM names Novo Tempo: Color BASIC 1.1 and Extended BASIC 1.0.
CLONE_COLOR64 = 3
;; Codimex's CD-6809, from Brazil, as its ROMs of 1984 are: Color BASIC 1.1 and Extended BASIC 1.0. Its
;; controller's Disk BASIC, of 1986, is from 1.0, with Ados.asm.
CLONE_CD6809 = 4
;; The Micro-SEP Model 3, from Mexico: the CoCo 3's ROM.
CLONE_MICROSEP3 = 5
;; The Micro-SEP 1600, from Mexico: Color BASIC 1.2 and Extended BASIC 1.1, with SpanishBasic.asm above them.
CLONE_MICROSEP1600 = 6

.ifndef CLONE
CLONE = CLONE_NONE
.endif
.assert (CLONE >= CLONE_NONE) & (CLONE <= CLONE_MICROSEP1600), "CLONE is one of the CLONE_ values."
