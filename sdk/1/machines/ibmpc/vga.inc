; retrocore: style=strict
;; IBM's VGA, the Video Graphics Array, for the IBM PC, the PC XT, the PC AT and the Tandy 1000 SX
;;
;; A program for a target whose `displayAdapter` option is `vga` includes it as `<machines/ibmpc/vga.inc>`. The services
;; are <INT_VIDEO>'s, more than the PC's own BIOS has. A name such as <VGA_SET_COLORS> goes in AX, as it has both the
;; function, for AH, and which part of it, for AL. A program finds the VGA with <VIDEO_READ_DISPLAYS>.
;;
;; In <MODE_VGA_320_200> a dot is a byte at <VGA_SEGMENT>, 320 to a line, and the byte is the number of one of the 256
;; colors. In the modes with 16 colors a dot is a bit in each of four planes, at the same addresses: 80 bytes to a line
;; of 640 dots, and the leftmost dot in a byte's bit 7. <VGA_WRITE_PLANES> chooses the planes that a program writes.
;; The text modes with color have the CGA's memory, at <CGA_SEGMENT>, and start with characters of 16 lines.
;;
;; Four of the chip's parts have many registers. A program writes a register's number to the part's port, and its value
;; to the next port, and one `OUT DX,AX` does both with the number in AL and the value in AH. <VGA_ATTRIBUTES> takes
;; both at the same port.

.ifndef RC_VGA_INC

;; Set once a build has included this header, so its body is assembled once.
RC_VGA_INC = 1

.assert .defined(RC_MACHINE_IBMPC) || .defined(RC_MODEL_TANDY1000SX), "vga.inc is for the PC, XT, AT and Tandy 1000 SX."

; The video modes that <VIDEO_SET_MODE> sets besides the PC's.

;; Text, 80 by 25, in the monochrome adapter's attributes, at $B000. The BIOS sets it only while bits 4 and 5 of
;; <EquipmentFlags> are 1, for a monochrome display, as they start with such a monitor. With a VGA at the color ports it
;; sets <MODE_MONO_40> instead.
MODE_VGA_TEXT_MONO = $07

;; Graphics, 320 by 200 dots in 16 colors, 40 bytes to a line. The EGA has it too.
MODE_EGA_320_200 = $0D

;; Graphics, 640 by 200 dots in 16 colors. The EGA has it too.
MODE_EGA_640_200 = $0E

;; Graphics, 640 by 350 dots in black, white, bright and blinking. The EGA has it too. The BIOS sets it only
;; when it would set <MODE_VGA_TEXT_MONO>.
MODE_EGA_640_350_MONO = $0F

;; Graphics, 640 by 350 dots in 16 colors. The EGA has it too, with 4 colors if it has only 64K.
MODE_EGA_640_350 = $10

;; Graphics, 640 by 480 dots in 2 colors.
MODE_VGA_640_480_2 = $11

;; Graphics, 640 by 480 dots in 16 colors.
MODE_VGA_640_480 = $12

;; Graphics, 320 by 200 dots in 256 colors.
MODE_VGA_320_200 = $13

;; Added to a mode, sets it without clearing the memory.
MODE_KEEP_MEMORY = $80

; The services, for AX.

;; Sets one of the 16 registers of the palette, in BL, to the value in BH. Does nothing in <MODE_VGA_320_200>.
VGA_SET_PALETTE = $1000

;; Sets the border's color, in BH.
VGA_SET_BORDER = $1001

;; Has bit 7 of a character's attribute choose a bright background, with BL 0, or make the character blink, with BL 1.
VGA_SET_BLINK = $1003

;; Sets the one of the 256 colors in BX to the red in DH, green in CH and blue in CL, 0 to 63 each.
VGA_SET_COLOR = $1010

;; Sets as many of the 256 colors as CX says, from the one in BX on, to those at ES:DX: a byte each of red, green and
;; blue, 0 to 63.
VGA_SET_COLORS = $1012

;; Returns the red of the color in BX in DH, its green in CH and its blue in CL.
VGA_READ_COLOR = $1015

;; Copies as many of the 256 colors as CX says, from the one in BX on, to ES:DX, as <VGA_SET_COLORS> takes them.
VGA_READ_COLORS = $1017

;; Makes as many of the 256 colors as CX says, from the one in BX on, gray.
VGA_MAKE_GRAY = $101B

;; Gives text the program's characters at ES:BP, and as many rows as fit: BH is the lines of one, CX how many there
;; are, DX the first one's code, and BL 0. The set for text has room for 256 of up to 32 lines.
VGA_LOAD_FONT = $1110

;; Gives text the ROM's characters of 14 lines, with BL 0: 28 rows of them in 400 lines.
VGA_USE_FONT_14 = $1111

;; Gives text the ROM's characters of 8 lines, with BL 0: 50 rows of them in 400 lines.
VGA_USE_FONT_8 = $1112

;; Gives text the ROM's characters of 16 lines, with BL 0: 25 rows of them in 400 lines, as a mode starts.
VGA_USE_FONT_16 = $1114

;; Returns the lines of a character in CX, the number of the last row in DL, and in ES:BP where the characters are that
;; BH asks for, such as <VGA_FONT_8>.
VGA_READ_FONT = $1130

;; For <VGA_READ_FONT>, the ROM's characters of 14 lines.
VGA_FONT_14 = 2

;; For <VGA_READ_FONT>, the ROM's characters $00 to $7F of 8 lines.
VGA_FONT_8 = 3

;; For <VGA_READ_FONT>, the ROM's characters $80 to $FF of 8 lines.
VGA_FONT_8_UPPER = 4

;; For <VGA_READ_FONT>, the ROM's characters of 16 lines.
VGA_FONT_16 = 6

;; Has the color text modes set after it use 200 lines, with BL <VGA_OPTION_TEXT_LINES>.
VGA_TEXT_200_LINES = $1200

;; Has the text modes set after it use 350 lines, with BL <VGA_OPTION_TEXT_LINES>.
VGA_TEXT_350_LINES = $1201

;; Has the text modes set after it use 400 lines, as they do at the start, with BL <VGA_OPTION_TEXT_LINES>.
VGA_TEXT_400_LINES = $1202

;; In BL, what <VGA_TEXT_200_LINES> and the two after it set.
VGA_OPTION_TEXT_LINES = $30

;; Shows the picture again, with BL <VGA_OPTION_PICTURE>.
VGA_SHOW_PICTURE = $1200

;; Leaves the screen black, so that the program has all of the memory's time, with BL <VGA_OPTION_PICTURE>.
VGA_HIDE_PICTURE = $1201

;; In BL, what <VGA_SHOW_PICTURE> and <VGA_HIDE_PICTURE> set.
VGA_OPTION_PICTURE = $36

;; Returns the display in use in BL, such as <DISPLAY_VGA_COLOR>, and in BH the machine's other one, or 0. AL is $1A
;; then. A BIOS without the service, such as the EGA's, returns another AL. On a Tandy 1000 SX, BL is
;; <DISPLAY_NOT_KNOWN>.
VIDEO_READ_DISPLAYS = $1A00

;; From <VIDEO_READ_DISPLAYS>, a VGA that started at the monochrome ports, as with a monochrome monitor. Setting a
;; mode doesn't change it.
DISPLAY_VGA_MONO = $07

;; From <VIDEO_READ_DISPLAYS>, a VGA that started at the color ports. Setting a mode doesn't change it.
DISPLAY_VGA_COLOR = $08

;; From <VIDEO_READ_DISPLAYS>, a VGA that has lost which displays there are. The Tandy 1000 SX's BIOS keeps a number of
;; its own at $048A, where the VGA's has them. The mode that <VIDEO_GET_MODE> gives tells the monitor then: 7 is a
;; monochrome one's.
DISPLAY_NOT_KNOWN = $FF

; The BIOS's data, by address from 0.

;; The number of the last row of characters, the rows less 1. The PC's BIOS and the AT's first one don't set it.
;; Also: ROWS (EGATR84)
VideoLastRow = $0484

;; A word, the lines of a character. Only the EGA's and the VGA's BIOS set it.
;; Also: POINTS (EGATR84)
VideoCharacterHeight = $0485

; The memory.

;; The segment of the 64K of the graphics modes from <MODE_EGA_320_200> on.
VGA_SEGMENT = $A000

; The ports. The CRT controller's and the status's are the CGA's, but at $3B4, $3B5 and $3BA in a monochrome mode.

;; The port of the attribute controller, for a register's number and then its value. Reading <VGA_STATUS> makes the next
;; byte a number. There is no picture until a number with <VGA_ATTRIBUTES_SHOWN> is written.
VGA_ATTRIBUTES = $03C0

;; The port that reads the register of the attribute controller whose number was written last.
VGA_ATTRIBUTES_READ = $03C1

;; Added to a register's number for <VGA_ATTRIBUTES>, has the palette make the picture.
VGA_ATTRIBUTES_SHOWN = $20

;; The port of the dots' clock and the signals' polarity, written.
VGA_MISCELLANEOUS = $03C2

;; The port that reads what was written to <VGA_MISCELLANEOUS>.
VGA_MISCELLANEOUS_READ = $03CC

;; The port of the number of the sequencer's register, such as <VGA_WRITE_PLANES>. Its value is at the next port.
VGA_SEQUENCER = $03C4

;; The port of the mask that every color's number goes through, $FF to leave it as it is.
VGA_COLOR_MASK = $03C6

;; The port that takes the number of the color that <VGA_COLOR_DATA> reads next.
VGA_COLOR_READ = $03C7

;; The port that takes the number of the color that <VGA_COLOR_DATA> writes next.
VGA_COLOR_WRITE = $03C8

;; The port of a color's red, its green and its blue, 0 to 63 each, one after the other. The next color's follow. A
;; change while dots are drawn can be seen, so a program waits for <VGA_STATUS_RETRACE> first.
VGA_COLOR_DATA = $03C9

;; The port of the number of the graphics controller's register, such as <VGA_BIT_MASK>. Its value is at the next port.
VGA_GRAPHICS = $03CE

;; The port of the number of the CRT controller's register, such as <VGA_START_HIGH>. Its value is at the next port.
VGA_CRTC = $03D4

;; The port of the status, read: <VGA_STATUS_BLANK> and <VGA_STATUS_RETRACE>.
VGA_STATUS = $03DA

;; In <VGA_STATUS>, no dots are drawn.
VGA_STATUS_BLANK = $01

;; In <VGA_STATUS>, the vertical retrace, 70 times a second, or 60 in the modes of 480 lines.
VGA_STATUS_RETRACE = $08

; The sequencer's registers.

;; A bit for each of the four planes, 0 to 3, that a write changes.
VGA_WRITE_PLANES = $02

;; Where text's characters are in plane 2: a set for those whose attribute's bit 3 is 0, and one for 1.
VGA_FONT_SETS = $03

;; How the planes make addresses: $08 for the four one after another, as <MODE_VGA_320_200> has them, $04 for no
;; planes of odd and even addresses, and $02 for all of the memory, which every mode of the BIOS has.
VGA_MEMORY_MODE = $04

; The graphics controller's registers.

;; The bits of the color that write mode 0 gives the planes that <VGA_SET_RESET_ENABLE> has.
VGA_SET_RESET = $00

;; A bit for each plane that takes <VGA_SET_RESET>, not the program's byte, in write mode 0.
VGA_SET_RESET_ENABLE = $01

;; The color that read mode 1 looks for, a bit for each plane.
VGA_COMPARE = $02

;; How a write goes with what was last read: $00 takes its place, $08 AND, $10 OR and $18 exclusive OR. Bits 0 to 2 are
;; how far it turns the program's byte right.
VGA_FUNCTION = $03

;; The plane that a program reads, 0 to 3, in read mode 0.
VGA_READ_PLANE = $04

;; The write mode in bits 0 and 1, and $08 for read mode 1. The other bits belong to the video mode.
VGA_ACCESS_MODE = $05

;; A bit for each plane that read mode 1 compares.
VGA_COMPARE_PLANES = $07

;; A bit for each of the eight dots of a byte that a write changes. The others get what was last read.
VGA_BIT_MASK = $08

; The CRT controller's registers.

;; Bits 0 to 4 are the line of its characters that the picture's first row starts at, which moves the picture up. In
;; <MODE_VGA_320_200> a dot is two such lines high. Bits 5 and 6 move the picture left, for modes that the BIOS hasn't,
;; and are 0 in the BIOS's.
VGA_PRESET_ROW = $08

;; The high byte of where in the memory the picture starts: in bytes in the modes with 16 colors, in words in text and
;; the CGA's modes with 4 colors, and in fours of bytes in <MODE_VGA_320_200>.
VGA_START_HIGH = $0C

;; The low byte of <VGA_START_HIGH>'s number.
VGA_START_LOW = $0D

;; How far a line's address is from the last one's: half the bytes in the modes with 16 colors, a quarter in text and an
;; eighth in <MODE_VGA_320_200>.
VGA_LINE_OFFSET = $13

;; The low eight bits of the line after which the picture goes on from address 0. The modes of 200 lines draw each one
;; twice, and both count. Bit 8 is bit 4 of register $07, and bit 9 bit 6 of register $09.
VGA_SPLIT = $18

; The attribute controller's registers from the 16 of the palette on.

;; What makes the picture: $08 for attributes that blink, and $20 to hold the picture below <VGA_SPLIT> still while
;; <VGA_PANNING> moves the rest, and $80 for bits 0 and 1 of <VGA_COLOR_PAGE> to count. The other bits belong to the
;; video mode.
VGA_ATTRIBUTE_MODE = $10

;; The number of the border's color.
VGA_BORDER = $11

;; A bit for each plane that is shown.
VGA_SHOWN_PLANES = $12

;; How many dots left the picture is, 0 to 7. In text of 9 dots 8 is none and 0 to 7 are 1 to 8, and in
;; <MODE_VGA_320_200> it is twice the dots.
VGA_PANNING = $13

;; Bits 4 to 7 of a color's number in the modes with 16 colors, in bits 0 to 3. The palette has bits 4 and 5 unless
;; <VGA_ATTRIBUTE_MODE> says otherwise.
VGA_COLOR_PAGE = $14

.endif
