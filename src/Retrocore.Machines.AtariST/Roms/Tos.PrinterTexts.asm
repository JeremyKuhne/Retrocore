; retrocore: style=strict
;; TOS: THE PRINTERS' TEXTS
;;
;; What a hard copy uses and sends to the printers. Tos.asm describes the system as a whole.

;; The half-tones that a hard copy uses unless the call has its own: nine pairs of bytes, from black to white.
PrinterMasks:
    .byte $0F, $0F
    .byte $0D, $06
    .byte $09, $06
    .byte $08, $06
    .byte $08, $02
    .byte $08, 0
    .byte $08, 0
    .byte $08, 0
    .byte 0, 0

;; Has a color printer use the first of its ribbons. Like all of the printer's texts, it ends with $FF, and a 0 that
;; nothing needs.
FirstRibbon:
    .byte ESCAPE, "X", 6, $FF, 0

;; The second ribbon.
SecondRibbon:
    .byte ESCAPE, "X", 5, $FF, 0

;; The third ribbon.
ThirdRibbon:
    .byte ESCAPE, "X", 3, $FF, 0

;; Starts an Epson's graphics. The number of dots follows.
EpsonGraphics:
    .byte ESCAPE, "L", $FF, 0

;; Starts an Atari printer's graphics.
AtariGraphics:
    .byte ESCAPE, "Y", $FF, 0

;; Sets the paper's step to its smallest, for the step after each pass.
SmallStep:
    .byte ESCAPE, "3", 1, $FF, 0

;; The same, for a draft: the step in place of the second pass, and one more on an Epson.
SmallStep2:
    .byte ESCAPE, "3", 1, $FF, 0

;; Sets the paper's step to what is left of a band after the small steps.
BandStep:
    .byte ESCAPE, "1", $FF, 0

;; The smallest step again, for a band that isn't full.
SmallStep3:
    .byte ESCAPE, "3", 1, $FF, 0

;; Sets the paper's step to that of a line of text.
NormalStep:
    .byte ESCAPE, "2", $FF, 0

;; Has a color printer use its black ribbon again.
BlackRibbon:
    .byte ESCAPE, "X", 0, $FF, 0, 0
