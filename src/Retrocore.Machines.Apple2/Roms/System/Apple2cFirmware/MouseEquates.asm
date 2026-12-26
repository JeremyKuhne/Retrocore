; retrocore: style=strict
;; The IIc mouse firmware's equates: its bytes in the screen holes, and their bits.

;; $CnFB of the mouse's port: the firmware is a mouse's.
MOUSE_SIGNATURE = $D6

;; Where <Mouse::PositionX> and the bytes after it are, past the screen holes of port 4: they moved to port 7's in the
;; third ROM ($03), which has the memory card in port 4.
.if ROM_VERSION >= 3 && ROM_VERSION <= 5
MOUSE_HOLE = 3
.else
MOUSE_HOLE = 0
.endif

;; The mouse's firmware and its bytes in the screen holes of its port, 4 or 7, and of port 5.
;;
;; The mouse has no microcontroller: each step it moves interrupts, and `Mouse::HandleInterrupt` counts it. Its bytes
;; for Y are $80 above those for X, so X = $00 or <Mouse::Y_AXIS> picks the axis.
.scope Mouse

;; X for the mouse's vertical position and bounds.
Y_AXIS = $80

;; The low byte of the lower bound that <Mouse::SetBounds> is given.
;; Also: MINL (IICREF84)
NewMinimum = $0478

;; The low byte of the upper bound that <Mouse::SetBounds> is given.
;; Also: MAXL (IICREF84)
NewMaximum = $04F8

;; The high byte of <Mouse::NewMinimum>.
;; Also: MINH (IICREF84)
NewMinimumHigh = $0578

;; The high byte of <Mouse::NewMaximum>.
;; Also: MAXH (IICREF84)
NewMaximumHigh = $05F8

;; The low byte of the position's lower bound. The vertical one's is at $04FD.
;; Also: MINXL (IICREF84)
Minimum = $047D

;; The high byte of <Mouse::Minimum>. The vertical one's is at $05FD.
;; Also: MINXH (IICREF84)
MinimumHigh = $057D

;; The low byte of the position's upper bound. The vertical one's is at $06FD.
;; Also: MAXXL (IICREF84)
Maximum = $067D

;; The high byte of <Mouse::Maximum>. The vertical one's is at $07FD.
;; Also: MAXXH (IICREF84)
MaximumHigh = $077D

;; The low byte of the horizontal position.
;; Also: MOUXL (IICREF84)
PositionX = $047C + MOUSE_HOLE

;; The low byte of the vertical position.
;; Also: MOUYL (IICREF84)
PositionY = $04FC + MOUSE_HOLE

;; The high byte of <Mouse::PositionX>.
;; Also: MOUXH (IICREF84)
PositionXHigh = $057C + MOUSE_HOLE

;; The high byte of <Mouse::PositionY>.
;; Also: MOUYH (IICREF84)
PositionYHigh = $05FC + MOUSE_HOLE

;; What happened since the last look: <Mouse::MOVED>, and <Mouse::MODE_MOVE_INTERRUPT> for the next vertical blanking.
;; Also: MOUARM (IICREF84)
Pending = $067C + MOUSE_HOLE

;; The mouse's status for the program: the button in bits 7 and 6, the movement in bit 5, and what interrupted in bits 3
;; to 1, which are <Mouse::Mode>'s.
;; Also: MOUSTAT (IICREF84)
MouseStatus = $077C + MOUSE_HOLE

;; The mouse's mode, 0 to $0F: <Mouse::MODE_ON> and the bits for what interrupts the program.
;; Also: MOUMODE (IICREF84)
Mode = $07FC + MOUSE_HOLE

; <Mouse::Mode>'s bits. Bits 1 to 3 have the same meaning in <Mouse::MouseStatus>.

;; The mouse is on.
MODE_ON = %00000001

;; The program gets an interrupt at the vertical blanking after the mouse has moved.
;; Also: MOVMODE (IICREF84)
MODE_MOVE_INTERRUPT = %00000010

;; The program gets an interrupt at each vertical blanking while the button is down.
;; Also: BUTMODE (IICREF84)
MODE_BUTTON_INTERRUPT = %00000100

;; The program gets an interrupt at each vertical blanking.
MODE_BLANK_INTERRUPT = %00001000

;; The modes that need an interrupt at every vertical blanking.
;; Also: VBLMODE (IICREF84)
MODE_EVERY_BLANK = MODE_BUTTON_INTERRUPT | MODE_BLANK_INTERRUPT

;; The bits of <Mouse::Mode> and <Mouse::MouseStatus> for what interrupts the program.
MODE_INTERRUPTS = MODE_MOVE_INTERRUPT | MODE_EVERY_BLANK

;; The first value that is no mode.
MODE_COUNT = $10

; <Mouse::MouseStatus>'s other bits, the first of which <Mouse::Pending> has too.

;; The mouse has moved since the program last read it.
;; Also: MOVARM (IICREF84)
MOVED = %00100000

;; The button was down at the read before.
BUTTON_WAS_DOWN = %01000000

;; The button is down.
BUTTON_DOWN = %10000000

.if ROM_VERSION != $FF

;; <Mouse::Mode>'s bit 7, which only a program sets, in the byte itself: the program keeps the position, and the button
;; in <Mouse::MouseStatus>, so the firmware does not count the mouse's movement or read its button for them.
;; The second ROM's ($00) mouse for `BASIC` reads the button all the same.
MODE_PROGRAM_HANDLES = %10000000
.endif

;; Added with the carry to bits that a mask has left, it leaves the carry set if any of them is 1.
CARRY_IF_ANY = $FE

.endscope
