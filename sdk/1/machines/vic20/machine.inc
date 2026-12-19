; retrocore: style=strict
;; The VIC-20's screen, colour RAM and chips, and its kernal's jump table
;;
;; A project includes it as <machine.inc> on the VIC-20. The screen is 22 columns by 23 rows of screen codes, each with
;; a colour in the colour RAM. Where they are follows the RAM: the kernal finds the RAM as it starts and, with RAM in
;; block 1 ($2000, an expansion of 8K or more), moves the screen down to $1000 and its colours to $9400; otherwise the
;; screen is at $1E00 and its colours at $9600. The names here follow the target's RAM, <RC_RAM_KB>, as its
;; `ramExpansion` sets it; a program that must not depend on it reads the screen's page from <ScreenPage>. The VIC is
;; at $9000 and the two VIAs at $9110 and $9120, with BASIC's ROM at $C000 and the kernal's at $E000. The kernal's
;; jump table, from $FF8A, has the 64's calls at the same addresses; each keeps the names the ROM sources give them,
;; with Commodore's listing's and *Mapping the VIC*'s.
;;
;; The screen and keyboard take PETSCII, not ASCII: letters from $41 to $5A are capitals, and $0D is Return.

.ifndef RC_MACHINE_INC

;; Set once a build has included the target's machine header, so its body is assembled once, however many sources
;; and `rc.inc` include it.
RC_MACHINE_INC = 1

.assert .defined(RC_MACHINE_VIC20), "machine.inc for the VIC-20 is for targets whose machine is a VIC-20."

; The screen.

.if RC_RAM_KB > 8
;; The screen's first character, its top left, with RAM in block 1: 506 screen codes, a row of 22 after another,
;; which the VIC draws from the character ROM. The screen editor writes PETSCII here as screen codes.
;; Also: VICSCN (KV20)
ScreenMemory = $1000

;; The colour of the screen's first character, with RAM in block 1: a colour, 0-7, in the low bits of a byte for each
;; of the 506 characters, whose bit 3 sets the character multicolour.
;; Also: VICCOL (KV20)
ColourMemory = $9400
.else
;; The screen's first character, its top left, with no RAM in block 1: 506 screen codes, a row of 22 after another,
;; which the VIC draws from the character ROM. The screen editor writes PETSCII here as screen codes. Commodore's
;; VICSCN is not this address but $1000, the screen's with RAM in block 1, so it is not named here.
ScreenMemory = $1E00

;; The colour of the screen's first character, with no RAM in block 1: a colour, 0-7, in the low bits of a byte for
;; each of the 506 characters, whose bit 3 sets the character multicolour. Commodore's VICCOL is $9400, the colours'
;; with RAM in block 1, so it is not named here.
ColourMemory = $9600
.endif

;; The page the screen starts at, which the kernal sets as it starts: $10 with RAM in block 1, else $1E.
;; Also: HIBASE (KV20, MTV)
ScreenPage = $0288

;; The screen's width in characters.
SCREEN_COLUMNS = 22

;; The screen's height in characters.
SCREEN_ROWS = 23

; The chips.

;; The VIC's first register: the screen's place and size, then the raster, the light pen, the paddles, the four
;; voices and the volume, and the colours.
;; Also: VICREG (KV20)
VicRegisters = $9000

;; The volume in bits 0-3, and in bits 4-7 the auxiliary colour of multicolour characters.
;; Also: VICCRE (MTV)
VicVolume = $900E

;; The border's colour in bits 0-2; bit 3 clear for reversed characters; the background's colour in bits 4-7.
;; Also: VICCRF (MTV)
VicBackgroundAndBorder = $900F

;; VIA 2's port B: writes select the keyboard's columns (a 0 bit drives its column); bit 7 reads the joystick's right.
;; Also: COLM (KV20)
KeyboardColumns = $9120

;; VIA 2's port A: reads the keyboard's rows in the columns port B drives (a 0 bit is a key down).
;; Also: ROWS (KV20)
KeyboardRows = $9121

; The kernal's jump table.

;; $FFCF: reads a character from the input channel, the keyboard unless a program changed it: the first call waits
;; while a line is typed and Return pressed, then the line comes back a character at a time, ending with <RETURN>.
;; Out: A = the character, carry = clear
;; Errors: carry = set, A = 0, from the tape when STOP is pressed while a block is wanted
;; Keeps: X
;; Also: BASIN (KV20), CHRIN (MTV, V20PRG)
KernalCharacterIn = $FFCF

;; $FFD2: writes the character in A to the output channel, the screen unless a program changed it, which prints it
;; at the cursor or carries out its control code.
;; In: A = the character
;; Out: carry = clear
;; Errors: carry = set, A = 0, from the tape when STOP is pressed while a full buffer is written
;; Keeps: X, Y
;; Also: BSOUT (KV20), CHROUT (V20PRG)
KernalCharacterOut = $FFD2

;; $FFE1: tells whether the STOP key was down at the last jiffy; if it was, the channels are reset and the keyboard
;; buffer emptied.
;; Out: zero = set if STOP is down, A = 0 if it is
;; Keeps: Y
;; Also: STOP (KV20, MTV, V20PRG)
KernalTestStopKey = $FFE1

;; $FFE4: gets a character from the input channel without waiting for one: from the keyboard, the keyboard buffer's
;; first key, or 0 when it is empty.
;; Out: A = the character, or 0 for none
;; Also: GETIN (KV20, MTV, V20PRG)
KernalGetInput = $FFE4

;; $FFED: returns the screen's size.
;; Out: X = 22, the columns, Y = 23, the rows
;; Keeps: A
;; Also: JSCROG (KV20), SCREEN (V20PRG)
KernalScreenSize = $FFED

;; $FFF0: reads the cursor's row and column, with carry set, or moves the cursor to row X, column Y, with carry
;; clear.
;; In: carry = set to read the place, clear to move the cursor, X = the row, Y = the column (to move)
;; Out: X = the cursor's row, 0-22, Y = its column in its logical line, 0-87
;; Keeps: carry
;; Also: JPLOT (KV20), PLOT (MTV, V20PRG)
KernalPlot = $FFF0

; PETSCII.

;; Clears the screen and homes the cursor, written with <KernalCharacterOut>.
CLEAR_SCREEN = $93

;; Ends a line, written with <KernalCharacterOut>, and the key <KernalGetInput> gives for RETURN.
RETURN = $0D

.endif
