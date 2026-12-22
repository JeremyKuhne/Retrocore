;; SOS .GRAFIX DRIVER 1.00
;;
;; The first release of the Apple III's graphics driver for SOS, of 1980, from the Business BASIC 1.0 and SOS 1.0
;; System Utilities disks. ../Grafix has 1.10 and 1.30, and its Grafix.asm describes what .GRAFIX does: the modes, the
;; requests and the control codes. GrafixEqu.asm has what the two sources share.
;;
;; This one draws one dot at a time, with one pointer to the screen (<ROW>) that it moves between a mode's two pages.
;; 1.10 has a pointer for each, clears whole bytes, and has its data and about two fifths of its code written again. It
;; also differs in these ways:
;;
;; - Transfer modes 4-7 invert the color. Here they are 0-3 again (<APPLY_STATE>).
;; - BIC clears the color's bits. Here it does so only for mode 1's color bytes, and otherwise ANDs (<TRANSFER>).
;; - Plot Point moves the pen. Here it doesn't (<PLOT_POINT>).
;; - Set Color Operator Table takes each mask's high byte first. Here the low byte is first, and the table is used for
;;   the wrong colors (<SET_COLORS>, <OPERATE>).
;; - A 0 bit of a character or block draws the fill color in mode 1 too. Here it draws nothing (<DRAW_BITMAP>), and the
;;   dots drawn there don't use the color operator table (<PLOT_COLOR280>).
;; - A character set can say its bit order and take any number of bytes to a character. Here bit 0 is always the first
;;   dot, and a character has eight bytes (<DRAW_CHAR>). So the status table, <STATE>, is a byte shorter. The
;;   configuration block has no color operator table.
;; - Reversed viewport edges are swapped, and a negative one becomes 0. Here one takes the other's place, a negative
;;   left or bottom edge too (<APPLY_STATE>).
;; - X = 507-511 in 560-dot mode is drawn in its place. Here it is 255 dots to the left (<SET_COLUMN>).
;; - Characters 160-255 can be another half of the character set. Here they are 32-127 again (<DRAW_CHAR>).
;; - A write fails when SOS has not set aside the mode's graphics memory. Here nothing checks (<GR_WRITE>).
;; - Characters and blocks are cut right at the viewport's right and bottom edges. <DRAW_BITMAP> says what goes wrong
;;   here.
;;
;; Labels and comments are ours: Apple published no source for this driver. The names are ../Grafix's where the two have
;; the same routine or data.
;;
;; Maintained by hand; SOS driver tests check it assembles byte-identically to Apple's .GRAFIX 1.00.

.cpu Mos6502

    .include "../Grafix/GrafixEqu.asm"

;; The driver's release as SOS reports it, in BCD: 1.00.
RELEASE = $1000

    .include "GrafixData.asm"
    .include "GrafixMain.asm"
    .include "GrafixWrite.asm"
    .include "GrafixDraw.asm"
