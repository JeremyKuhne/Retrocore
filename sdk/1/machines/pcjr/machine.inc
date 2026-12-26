; retrocore: style=strict
;; The IBM PCjr's BIOS services, its data and its chips
;;
;; A project includes it as <machine.inc> on the PCjr. It has the IBM PC's services, data and graphics, which the header
;; it includes names, and more of them, modes with more colors and a sound chip, which are here. The video shares the
;; machine's RAM: its 16K, or 32K in <MODE_GRAPHICS_320_16> and <MODE_GRAPHICS_640_4>, is the end of it.

.ifndef RC_MACHINE_INC

;; Set once a build has included the target's machine header, so its body is assembled once, however many sources
;; and `rc.inc` include it.
RC_MACHINE_INC = 1

.assert .defined(RC_MACHINE_PCJR), "machine.inc for the PCjr is for targets whose machine is a PCjr."

.include <machines/ibmpc/bios.inc>

; The video modes that <VIDEO_SET_MODE> sets besides the PC's.

;; Graphics, 160 by 200 dots in 16 colors, two dots to a byte, at <CGA_SEGMENT>.
MODE_GRAPHICS_160_16 = 8

;; Graphics, 320 by 200 dots in 16 colors, two dots to a byte. Lines are in four banks <CGA_ODD_LINES> apart, 160 bytes
;; to a line, at <VIDEO_SEGMENT_32K>.
MODE_GRAPHICS_320_16 = 9

;; Graphics, 640 by 200 dots in 4 colors. Lines are in four banks <CGA_ODD_LINES> apart, 160 bytes to a line, at
;; <VIDEO_SEGMENT_32K>.
MODE_GRAPHICS_640_4 = 10

;; The segment of the 32K that the BIOS gives <MODE_GRAPHICS_320_16> and <MODE_GRAPHICS_640_4>, the last of 128K. Only
;; its first 16K is at <CGA_SEGMENT>, twice.
VIDEO_SEGMENT_32K = $1800

; The functions of <INT_VIDEO> besides the PC's.

;; Sets the palette, by the number in AL: <PALETTE_ONE>, <PALETTE_BORDER> or <PALETTE_ALL>. A color is $01 blue, $02
;; green, $04 red and $08 bright.
VIDEO_SET_PALETTE = $10

;; With <VIDEO_SET_PALETTE>, shows the color in BL, 0 to 15, as the one in BH.
PALETTE_ONE = 0

;; With <VIDEO_SET_PALETTE>, makes the border the color in BH.
PALETTE_BORDER = 1

;; With <VIDEO_SET_PALETTE>, sets all 16 colors and then the border, from the 17 bytes at DS:DX. IBM's
;; manual says ES:DX, but its BIOS takes DS.
PALETTE_ALL = 2

; The functions of <INT_KEYBOARD> besides the PC's.

;; Sets how keys repeat, by AL: 0 as they start, 1 later, 2 at half the rate, 3 both, and 4 not at all.
KEYBOARD_SET_REPEAT = $03

;; Turns the click of each key on, with 1 in AL, or off, with 0.
KEYBOARD_SET_CLICK = $04

; The functions of <INT_CLOCK> besides the PC's.

;; Chooses what the audio output plays, by AL: <SOUND_FROM_TIMER>, <SOUND_FROM_CASSETTE>, <SOUND_FROM_CHANNEL> or
;; <SOUND_FROM_CHIP>. Changes AX.
CLOCK_SET_SOUND_SOURCE = $80

;; With <CLOCK_SET_SOUND_SOURCE>, the timer's tone, which the BIOS starts with.
SOUND_FROM_TIMER = 0

;; With <CLOCK_SET_SOUND_SOURCE>, the cassette.
SOUND_FROM_CASSETTE = 1

;; With <CLOCK_SET_SOUND_SOURCE>, the I/O channel's audio line.
SOUND_FROM_CHANNEL = 2

;; With <CLOCK_SET_SOUND_SOURCE>, the sound chip, <SOUND_DATA>.
SOUND_FROM_CHIP = 3

; The BIOS's data besides the PC's.

;; A word, all of the RAM in kilobytes, the video's too.
;; Also: TRUE_MEM (PCJR83)
TotalKilobytes = $0415

;; What the BIOS wrote last to <VIDEO_PAGES>, which can't be read.
;; Also: PAGDAT (PCJR83)
VideoPages = $048A

; The chips.

;; The port of the sound chip, an SN76496: writes set its three tones, its noise and their volumes. It keeps the
;; processor waiting while it takes each. A read stops the processor for good. It is heard once
;; <CLOCK_SET_SOUND_SOURCE> has chosen it.
SOUND_DATA = $C0

;; The port that chooses the register of the video gate array that <VIDEO_ARRAY_DATA> writes. Reading it is
;; <CGA_STATUS>, and makes the next write a choice. The palette's 16 colors are registers $10 to $1F. While one is
;; chosen the picture is off: a program chooses them while the beam is blanked, and a register below $10 after them.
VIDEO_ARRAY_INDEX = $03DA

;; The port that writes the register that <VIDEO_ARRAY_INDEX> chose: the same one, whose writes are in turn a choice
;; and its data.
VIDEO_ARRAY_DATA = $03DA

;; The first of the registers of the palette, for color 0: $01 blue, $02 green, $04 red and $08 bright.
VIDEO_ARRAY_PALETTE = $10

;; The port that says which 16K of the RAM the video shows, in its low three bits, and which one a program finds at
;; <CGA_SEGMENT>, in the next three.
VIDEO_PAGES = $03DF

;; The port that lets the keyboard's interrupt come, with $80, or not, with 0. It is the one that can't be masked, and
;; the BIOS's routine for it runs for as long as the key's bits take to come. A read of the port clears the interrupt.
KEYBOARD_ENABLE = $A0

.endif
