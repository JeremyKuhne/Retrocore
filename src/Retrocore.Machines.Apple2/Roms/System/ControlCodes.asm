; retrocore: style=strict
;; The control codes with bit 7 clear, as the IIe's firmware and Pascal take them. The IIc's sets the bit in most.
;;
;; The IIe's firmware of both models includes this through FirmwareEquates.asm, and the IIc's directly. A code that
;; only some of them have says so.

.include <ascii.inc>

;; Control-D: on the Enhanced IIe and the IIc, typed after the escape key, disables the control characters.
;; Also: CTRL_D (UNKN)
CONTROL_D = Ascii::EOT

;; Control-E: on the Enhanced IIe and the IIc, Pascal's cursor on, and typed after the escape key, enables the control
;; characters.
;; Also: CTRL_E (UNKN)
CONTROL_E = Ascii::ENQ

;; Control-F: on the Enhanced IIe and the IIc, Pascal's cursor off.
;; Also: CTRL_F (UNKN)
CONTROL_F = Ascii::ACK

;; Control-G: the bell.
;; Also: CTRL_G (UNKN)
CONTROL_G = Ascii::BEL

;; Control-H: the cursor left, a backspace.
;; Also: CTRL_H (UNKN)
CONTROL_H = Ascii::BS

;; Control-J: the cursor down, a line feed.
;; Also: CTRL_J (UNKN)
CONTROL_J = Ascii::LF

;; Control-K: clears to the end of the window.
;; Also: CTRL_K (UNKN)
CONTROL_K = Ascii::VT

;; Control-L: homes the cursor and clears the window.
;; Also: CTRL_L (UNKN)
CONTROL_L = Ascii::FF

;; Control-M: a return.
;; Also: CTRL_M (UNKN)
CONTROL_M = Ascii::CR

;; Control-N: normal text.
;; Also: CTRL_N (UNKN)
CONTROL_N = Ascii::SO

;; Control-O: inverse text.
;; Also: CTRL_O (UNKN)
CONTROL_O = Ascii::SI

;; Control-Q: 40 columns; typed after the escape key, quits the 80-column firmware.
;; Also: CTRL_Q (UNKN)
CONTROL_Q = Ascii::DC1

;; Control-R: 80 columns.
;; Also: CTRL_R (UNKN)
CONTROL_R = Ascii::DC2

;; Control-U: quits the 80-column firmware.
;; Also: CTRL_U (UNKN)
CONTROL_U = Ascii::NAK

;; Control-V: scrolls the window down a line.
;; Also: CTRL_V (UNKN)
CONTROL_V = Ascii::SYN

;; Control-W: scrolls the window up a line.
;; Also: CTRL_W (UNKN)
CONTROL_W = Ascii::ETB

;; Control-X: on the Enhanced IIe and the IIc, MouseText off.
;; Also: CTRL_X (UNKN)
CONTROL_X = Ascii::CAN

;; Control-Y: homes the cursor.
;; Also: CTRL_Y (UNKN)
CONTROL_Y = Ascii::EM

;; Control-Z: clears the line.
;; Also: CTRL_Z (UNKN)
CONTROL_Z = Ascii::SUB

;; The escape key's code as a control character, Control-[: on the Enhanced IIe and the IIc, MouseText on.
;; Also: CTRL_ESC (UNKN)
CONTROL_ESCAPE = Ascii::ESC

;; Control-\: the cursor right.
;; Also: CTRL_BACKSLASH (UNKN)
CONTROL_BACKSLASH = Ascii::FS

;; Control-]: clears to the end of the line.
;; Also: CTRL_RBRACKET (UNKN)
CONTROL_RIGHT_BRACKET = Ascii::GS

;; Control-^: starts Pascal's GOTOXY, whose column and line follow.
;; Also: CTRL_CARET (UNKN)
CONTROL_CARET = Ascii::RS

;; Control-_: the cursor up.
;; Also: CTRL_UNDERSCORE (UNKN)
CONTROL_UNDERSCORE = Ascii::US
