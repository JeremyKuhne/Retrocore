; retrocore: style=strict
;; The Tandy 1000's BIOS services, its data and its chips
;;
;; A project includes it as <machine.inc> on the Tandy 1000 and 1000 SX. They have the IBM PC's services, data and
;; graphics, which the header it includes names, and modes with more colors and a sound chip, which are here. The video
;; shares the machine's RAM: its 16K, or 32K in <MODE_GRAPHICS_320_16> and <MODE_GRAPHICS_640_4>, is the end of it.

.ifndef RC_MACHINE_INC

;; Set once a build has included the target's machine header, so its body is assembled once, however many sources
;; and `rc.inc` include it.
RC_MACHINE_INC = 1

.assert .defined(RC_MACHINE_TANDY1000), "machine.inc for the Tandy 1000 is for targets whose machine is a Tandy 1000."

.include <machines/ibmpc/bios.inc>

; The video modes that <VIDEO_SET_MODE> sets besides the PC's. Their memory is at <CGA_SEGMENT> too.

;; Graphics, 160 by 200 dots in 16 colors, two dots to a byte.
MODE_GRAPHICS_160_16 = 8

;; Graphics, 320 by 200 dots in 16 colors, two dots to a byte. Lines are in four banks <CGA_ODD_LINES> apart, 160 bytes
;; to a line.
MODE_GRAPHICS_320_16 = 9

;; Graphics, 640 by 200 dots in 4 colors. Lines are in four banks <CGA_ODD_LINES> apart, 160 bytes to a line.
MODE_GRAPHICS_640_4 = 10

; The chips.

;; The port of the sound chip, an SN76496: writes set its three tones, its noise and their volumes. It keeps the
;; processor waiting while it takes each.
SOUND_DATA = $C0

;; The port that chooses the register of the video chip that <VIDEO_ARRAY_DATA> writes. Reading it is <CGA_STATUS>. The
;; palette's 16 colors are registers $10 to $1F. While one is chosen the picture is disturbed: a program chooses them
;; while the beam is blanked, and a register below $10 after them.
VIDEO_ARRAY_INDEX = $03DA

;; The port that writes the register that <VIDEO_ARRAY_INDEX> chose.
VIDEO_ARRAY_DATA = $03DE

;; The first of the registers of the palette, for color 0: $01 blue, $02 green, $04 red and $08 bright.
VIDEO_ARRAY_PALETTE = $10

;; The port that says which 16K of the RAM the video shows, in its low three bits, and which one a program finds at
;; <CGA_SEGMENT>, in the next three.
VIDEO_PAGES = $03DF

.endif
