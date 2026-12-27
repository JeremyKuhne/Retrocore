; retrocore: style=strict

;; The VGA's ports, the numbers of its registers and the segments of its memory. The display adapters' ports have
;; <VGA_PORTS> as their high byte, so the BIOS mostly changes only the low one.

;; The address of the segment that the ROM is in. A label less this is its offset there.
VGA_BASE = $C0000

;; The segment that the ROM is in.
VGA_SEGMENT = VGA_BASE>>4

;; The segment that the planes are in, in the graphics modes that the EGA and the VGA brought and while
;; characters are loaded.
PLANES_SEGMENT = $A000

;; The high byte of the display adapters' ports.
VGA_PORTS = $03

;; The attribute controller: a register's number, and then at the same port its value. Reading <ColorStatus> or
;; <MonochromeStatus> makes the next byte a number. While bit 5 of the number is 0 there is no picture.
;; Also: ATTR_WRITE (EGATR84)
AttributeController = $03C0

;; When written, bit 0, the CRT controller is at $3D4, not $3B4; 1, the processor sees the memory; 2 and 3, the dots'
;; clock, and which switch <SwitchStatus> shows; 5, which half of the memory the odd and even addresses use; 6 and 7,
;; the signals' polarity.
;; Also: MISC_OUTPUT (EGATR84)
MiscellaneousOutput = $03C2

;; When read, bit 4, a switch; 5 and 6, two inputs of the feature connector.
;; Also: IN_STAT_0 (EGATR84)
SwitchStatus = $03C2

;; The sequencer: a register's number. Its value goes to the next port.
;; Also: SEQ_ADDR (EGATR84)
Sequencer = $03C4

;; Which bits of a color's number go to the converters: $FF for all 8.
ColorMask = $03C6

;; When written, the number of the color that is read next, from <ColorData>. When read, bits 0 and 1 are 0 when the
;; last number went to <ColorWriteIndex>, or 3 when it went here.
ColorReadIndex = $03C7

;; The number of the color that is written next, to <ColorData>.
ColorWriteIndex = $03C8

;; A color's red, its green and its blue, 6 bits each, one after the other. Then comes the next color.
ColorData = $03C9

;; When read, the feature connector's outputs. They are written to <ColorStatus> or <MonochromeStatus>.
FeatureState = $03CA

;; When read, what was written to <MiscellaneousOutput>.
MiscellaneousState = $03CC

;; The graphics controller: a register's number. Its value goes to the next port.
;; Also: GRAPH_ADDR (EGATR84)
GraphicsController = $03CE

;; The CRT controller with a color monitor, or a CGA's 6845: a register's number. Its value goes to the next port.
;; Also: CRTC_ADDR (EGATR84)
ColorCrtc = $03D4

;; A CGA's mode register.
ColorModePort = $03D8

;; The status with a color monitor, or a CGA's: bit 0, the picture is off; 1, the light pen's trigger; 2, its switch is
;; open; 3, the vertical retrace; and on the VGA 4 and 5, two of the attribute controller's outputs. When written, bits
;; 0 and 1 are the feature connector's outputs.
;; Also: ATTR_READ (EGATR84), INPUT_STATUS (EGATR84)
ColorStatus = $03DA

;; The CRT controller with a monochrome monitor, or an MDA's 6845.
;; Also: CRTC_ADDR_B (EGATR84)
MonochromeCrtc = $03B4

;; An MDA's mode register.
MonochromeModePort = $03B8

;; <ColorStatus> with a monochrome monitor, or an MDA's status.
;; Also: INPUT_STATUS_B (EGATR84)
MonochromeStatus = $03BA

;; The adapter's place among the board's cards. Bit 3, it answers the processor; 4, it is in its setup mode, where
;; <SetupEnable> is. The BIOS also sets bits 1 and 2, but for the 0 that function $12's $32 writes. The BIOS's ROM
;; answers all the time.
DisplayEnable = $46E8

;; In the setup mode, bit 0 turns the adapter on.
SetupEnable = $0102

;; The 8514/A's control: 0 lets the VGA's picture go to its monitor.
Adapter8514Control = $4AE8

;; For <DisplayEnable>: the adapter answers.
DISPLAY_ENABLED = $0E

;; For <DisplayEnable>: the adapter is in its setup mode.
DISPLAY_ENABLED_SETUP = $16

;; For <DisplayEnable>: it doesn't answer.
DISPLAY_DISABLED = $06

; The sequencer's registers.

;; 1 holds the sequencer, 3 lets it run.
;; Also: S_RESET (EGATR84)
SEQUENCER_RESET = 0

;; A bit for each plane that the processor writes.
;; Also: S_MAP (EGATR84)
MAP_MASK = 2

;; Which blocks of plane 2 the characters come from: bits 0 and 1 for an attribute whose bit 3 is 0, 2 and 3 for 1.
;; Also: S_CGEN (EGATR84)
CHARACTER_BLOCKS = 3

;; Bit 0, 8 dots in a character, not 9; 2 and 4, how often the planes are read; 3, half the dots' frequency; 5, no
;; picture, so that the processor has all of the memory's time.
CLOCKING_MODE = 1

;; For <SetPicture>, the bit of <CLOCKING_MODE> that hides the picture.
HIDE_PICTURE = $20

;; For <SetPicture>, the picture is seen.
SHOW_PICTURE = 0

;; Bit 1, more than 64K; 2, 0 when odd and even addresses have planes of their own; 3, four planes that follow one
;; another in the addresses.
MEMORY_MODE = 4

; The CRT controller's registers.

;; The characters in a line, less 1.
;; Also: C_HRZ_DSP (EGATR84)
CRTC_LAST_COLUMN = $01

;; A character's lines, less 1.
;; Also: C_MAX_SCAN_LN (EGATR84)
CRTC_LAST_LINE = $09

;; The cursor's first line. The register after it is where the cursor ends.
;; Also: C_CRSR_START (EGATR84)
CRTC_CURSOR_START = $0A

;; The high byte of the address that the picture starts at. The low one is in the next register.
;; Also: C_STRT_HGH (EGATR84)
CRTC_START = $0C

;; The high byte of the cursor's address. The low one is in the next register.
;; Also: C_CRSR_LOC_HGH (EGATR84)
CRTC_CURSOR = $0E

;; When read, the high byte of the address that the light pen saw. The low one is in the next register.
;; Also: C_LGHT_PEN_HGH (EGATR84)
CRTC_PEN = $10

;; The low eight bits of the picture's last line.
;; Also: C_VRT_DSP_END (EGATR84)
CRTC_LAST_SCAN_LINE = $12

;; The end of the vertical retrace in bits 0 to 3. Bit 7 protects the first eight registers; 5 and 4 are the interrupt.
CRTC_RETRACE_END = $11

;; The line of a character that has the underline.
;; Also: C_UNDERLN_LOC (EGATR84)
CRTC_UNDERLINE = $14

; The attribute controller's registers. The first 16 are the palette.

;; Bit 0, graphics; 1, the monochrome monitor's attributes; 2, the line characters' ninth dot is their eighth again; 3,
;; the attribute's bit 7 blinks; 5, only the part of the picture above the split goes by <DOT_PANNING>; 6, 256 colors;
;; 7, bits 0 and 1 of <COLOR_PAGE> take the place of the palette's bits 4 and 5.
;; Also: P_MODE (EGATR84)
ATTRIBUTE_MODE = $10

;; The border's color.
;; Also: P_OVERSC (EGATR84)
OVERSCAN = $11

;; Bits 0 to 3, the planes that are shown; 4 and 5, which outputs bits 4 and 5 of the status have.
;; Also: P_CPLANE (EGATR84)
COLOR_PLANES = $12

;; How many dots the picture goes to the left.
DOT_PANNING = $13

;; Bits 4 to 7 of a color's number, in modes with 16 colors: 2 and 3 are its bits 6 and 7, and 0 and 1 its bits 4 and 5
;; when <ATTRIBUTE_MODE> says so.
COLOR_PAGE = $14

;; Added to a register's number: the picture is on.
PICTURE_ON = $20

; The graphics controller's registers.

;; Bits 0 to 2, how far a byte written is turned; 3 and 4, how it goes with what is there: <XOR_WITH_MEMORY>, or 0 to
;; take its place.
;; Also: G_DATA_ROT (EGATR84)
WRITE_FUNCTION = 3

;; The plane that is read in read mode 0.
;; Also: G_READ_MAP (EGATR84)
READ_PLANE = 4

;; Bits 0 and 1, the write mode; 3, the read mode; 4, odd and even addresses have planes of their own; 5, the dots are
;; in pairs of bits, as in a CGA's four colors; 6, 256 colors.
;; Also: G_MODE (EGATR84)
GRAPHICS_MODE = 5

;; Bit 0, graphics; 1, odd and even addresses have planes of their own; 2 and 3, where the memory is: 0, $A0000 for
;; 128K; 1, $A0000; 2, $B0000; 3, $B8000.
GRAPHICS_WINDOW = 6

;; A bit for each plane that a comparison of colors looks at, in read mode 1.
;; Also: G_COLOR (EGATR84)
COMPARED_PLANES = 7

;; A bit for each dot of a byte that is written.
;; Also: G_BIT_MASK (EGATR84)
BIT_MASK = 8

;; For <WRITE_FUNCTION>: the exclusive or with what is there.
XOR_WITH_MEMORY = $18

; The board's timer, an 8253, and the port that lets it drive the speaker.

;; Counter 0, which is the timer's interrupt.
;; Also: TIMER (EGATR84)
Timer0 = $40

;; Counter 2, the speaker's.
Timer2 = $42

;; The counters' modes.
TimerControl = $43

;; Bit 0, counter 2 counts; 1, it drives the speaker.
;; Also: PORT_B (EGATR84)
BoardControl = $61

;; For <TimerControl>: counter 0 counts once, from a count of two bytes.
TIMER0_ONCE = %00110000

;; For <TimerControl>: hold counter 0's count to be read.
TIMER0_LATCH = %00000000

;; For <TimerControl>: counter 0 makes a square wave, with a count of two bytes.
TIMER0_SQUARE = %00110110

;; For <TimerControl>: counter 2 makes a square wave, with a count of two bytes.
TIMER2_SQUARE = %10110110

; Characters.

;; Sounds the speaker.
BELL = 7

;; Goes back a column.
BACKSPACE = 8

;; Goes to the next line.
LINE_FEED = 10

;; Goes to the line's start.
CARRIAGE_RETURN = 13

;; For counter 2: the frequency of the sound for an error, 1,193,182 divided by this, about 896 Hz.
ERROR_TONE = $0533
