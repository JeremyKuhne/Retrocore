; retrocore: style=strict
;; The Commodore 64's screen, colour RAM and chips, and its kernal's jump table
;;
;; A project includes it as <machine.inc> on the 64. The screen is 40 columns by 25 rows of screen codes from $0400,
;; each with a colour in the colour RAM from $D800. The VIC-II, the SID and the two CIAs are at $D000, $D400, $DC00 and
;; $DD00, in the I/O the 6510's port leaves switched in at power-on, with BASIC's ROM at $A000 and the kernal's at
;; $E000. The kernal's jump table, from $FF81, is at the same addresses in every revision of the 64's kernal, and its
;; calls for the screen and keyboard are the VIC-20's and, for those they share, the PET's; each keeps the names the
;; ROM sources give them, with Commodore's listings' and *Mapping the Commodore 64*'s.
;;
;; The screen and keyboard take PETSCII, not ASCII: letters from $41 to $5A are capitals, and $0D is Return.

.ifndef RC_MACHINE_INC

;; Set once a build has included the target's machine header, so its body is assembled once, however many sources
;; and `rc.inc` include it.
RC_MACHINE_INC = 1

.assert .defined(RC_MACHINE_C64), "machine.inc for the Commodore 64 is for targets whose machine is a 64."

; The screen.

;; The screen's first character, its top left: 1000 screen codes, a row of 40 after another, which the VIC-II draws
;; from the character ROM. The screen editor writes PETSCII here as screen codes.
;; Also: VICSCN (K64R1, K64R2, K64R3, M64, M64C)
ScreenMemory = $0400

;; The colour of the screen's first character: a colour, 0-15, in the low four bits of a byte for each of the 1000
;; characters.
;; Also: VICCOL (K64R1, K64R2, K64R3)
ColourMemory = $D800

;; The screen's width in characters.
SCREEN_COLUMNS = 40

;; The screen's height in characters.
SCREEN_ROWS = 25

; The chips.

;; The VIC-II's first register: the sprites' places from here, then its control, raster and colour registers.
;; Also: VICREG (K64R1, K64R2, K64R3)
VicRegisters = $D000

;; The VIC-II's border colour, 0-15.
;; Also: EXTCOL (M64, M64C)
VicBorderColour = $D020

;; The VIC-II's background colour, 0-15, behind the characters.
;; Also: BGCOL0 (M64, M64C)
VicBackgroundColour = $D021

;; The SID's first register: three voices of seven registers, then the filter's and the volume.
;; Also: SIDREG (K64R1, K64R2, K64R3)
SidRegisters = $D400

;; CIA 1's port A: writes select the keyboard's columns (a 0 bit drives its column), and reads joystick 2.
;; Also: COLM (K64R1, K64R2, K64R3)
KeyboardColumns = $DC00

;; CIA 1's port B: reads the keyboard's rows in the columns port A drives (a 0 bit is a key down), and joystick 1.
;; Also: ROWS (K64R1, K64R2, K64R3)
KeyboardRows = $DC01

; The kernal's jump table.

;; $FFCF: reads a character from the input channel, the keyboard unless a program changed it: the first call waits
;; while a line is typed and Return pressed, then the line comes back a character at a time, ending with <RETURN>.
;; Out: A = the character, carry = clear
;; Errors: carry = set, A = 0, from the tape when STOP is pressed while a block is wanted
;; Keeps: X
;; Also: BASIN (K64R1, K64R2, K64R3), CHRIN (M64, M64C, C64PRG)
KernalCharacterIn = $FFCF

;; $FFD2: writes the character in A to the output channel, the screen unless a program changed it, which prints it
;; at the cursor or carries out its control code.
;; In: A = the character
;; Out: A = the character, carry = clear
;; Errors: carry = set, A = 0, from the tape when STOP is pressed while a full buffer is written
;; Keeps: X, Y
;; Also: BSOUT (K64R1, K64R2, K64R3), CHROUT (M64, M64C, C64PRG)
KernalCharacterOut = $FFD2

;; $FFE1: tells whether the STOP key was down at the last jiffy; if it was, the channels are reset and the keyboard
;; buffer emptied.
;; Out: zero = set if STOP is down, A = 0 if it is
;; Keeps: Y
;; Also: STOP (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
KernalTestStopKey = $FFE1

;; $FFE4: gets a character from the input channel without waiting for one: from the keyboard, the keyboard buffer's
;; first key, or 0 when it is empty.
;; Out: A = the character, or 0 for none
;; Also: GETIN (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
KernalGetInput = $FFE4

;; $FFED: returns the screen's size.
;; Out: X = 40, the columns, Y = 25, the rows
;; Keeps: A
;; Also: JSCROG (K64R1, K64R2, K64R3), SCREEN (M64, M64C, C64PRG)
KernalScreenSize = $FFED

;; $FFF0: reads the cursor's row and column, with carry set, or moves the cursor to row X, column Y, with carry
;; clear.
;; In: carry = set to read the place, clear to move the cursor, X = the row, Y = the column (to move)
;; Out: X = the cursor's row, 0-24, Y = its column in its logical line, 0-79
;; Keeps: carry
;; Also: JPLOT (K64R1, K64R2, K64R3), PLOT (M64, M64C, C64PRG)
KernalPlot = $FFF0

; PETSCII.

;; Clears the screen and homes the cursor, written with <KernalCharacterOut>.
CLEAR_SCREEN = $93

;; Ends a line, written with <KernalCharacterOut>, and the key <KernalGetInput> gives for RETURN.
RETURN = $0D

.endif
