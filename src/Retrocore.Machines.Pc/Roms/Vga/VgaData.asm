; retrocore: style=strict

;; The memory that the VGA's BIOS shares with the PC's and the EGA's: the vectors, and the variables from $00400. The
;; VGA's BIOS sets DS to 0 for them, so they are addresses from the start of memory.

; The interrupts' vectors, an offset and a segment each.

;; Interrupt 5: the printing of the screen.
;; Also: INT5_PTR (EGATR84)
PrintScreenVector = $05*4

;; Interrupt $10: the display's services.
;; Also: VIDEO (EGATR84)
DisplayVector = $10*4

;; Interrupt $1D: the address of the 6845's values for the modes, which the PC's BIOS uses.
ModeParameterVector = $1D*4

;; Interrupt $1F: the shapes of characters 128 to 255 in the CGA's graphics modes, 8 bytes each.
;; Also: EXT_PTR (EGATR84)
UpperFontVector = $1F*4

;; Interrupt $42: the PC's own display services, which the VGA's take the place of, for the other display adapter.
;; Also: PLANAR_VIDEO (EGATR84)
OtherDisplayVector = $42*4

;; Interrupt $43: the shapes of the characters in the graphics modes, all 256 of them, or in the CGA's modes the first
;; 128.
;; Also: GRX_SET (EGATR84)
FontVector = $43*4

;; Interrupt $6D: the VGA's own display services. The VGA's interrupt $10 only calls it. When function $12 switches the
;; displays, the board's own services are here, and the VGA's at interrupt $42.
VgaDisplayVector = VGA_INTERRUPT*4

; The variables, which are the PC's until <LastRow>.

;; What the board's switches say that the machine has. Bits 4 and 5 are the display: <DISPLAY_BITS>.
;; Also: EQUIP_FLAG (EGATR84), EQUIP_LOW (EGATR84)
Equipment = $0410

;; The display's mode.
;; Also: CRT_MODE (EGATR84)
DisplayMode = $0449

;; The characters in a line, a word.
;; Also: CRT_COLS (EGATR84)
Columns = $044A

;; The bytes of a page, a word.
;; Also: CRT_LEN (EGATR84)
PageLength = $044C

;; Where the page shown starts in the display's memory, a word.
;; Also: CRT_START (EGATR84)
PageStart = $044E

;; The cursor's place in each of eight pages, a word each: the column, then the row.
;; Also: CURSOR_POSN (EGATR84)
CursorPositions = $0450

;; The cursor's shape as the program set it: its last line, then its first.
;; Also: CURSOR_MODE (EGATR84)
CursorShape = $0460

;; The page shown.
;; Also: ACTIVE_PAGE (EGATR84)
DisplayPage = $0462

;; The CRT controller's first port: $3B4 or $3D4.
;; Also: ADDR_6845 (EGATR84)
CrtcPort = $0463

;; What a CGA's or an MDA's mode register would have for the mode.
;; Also: CRT_MODE_SET (EGATR84)
ModeRegister = $0465

;; What a CGA's color register would have.
;; Also: CRT_PALETTE (EGATR84)
ColorRegister = $0466

;; <WARM_START> when the machine starts again without the memory tests, a word.
;; Also: RESET_FLAG (EGATR84)
RestartFlag = $0472

;; The number of the last row of characters: the rows less 1. The PC's BIOS doesn't have it.
;; Also: ROWS (EGATR84)
LastRow = $0484

;; The lines of a character, a word.
;; Also: POINTS (EGATR84)
CharacterHeight = $0485

;; What the display is doing, as the EGA's BIOS has it. Bit 7: its last mode was set without clearing the memory; 5 and
;; 6, <MEMORY_BITS>; 3, <OTHER_ADAPTER>; 2, <WAIT_FOR_RETRACE>; 1, <MONOCHROME_PORTS>; 0, <PLAIN_CURSOR>.
;; Also: INFO (EGATR84)
EgaState = $0487

;; The four switches that an EGA would have, in bits 0 to 3, and the feature connector's inputs in bits 4 to 7. The VGA
;; has no switches: its BIOS puts here what an EGA's would be for the same displays and lines.
;; Also: INFO_3 (EGATR84)
EgaSwitches = $0488

;; What the VGA is doing. Bits 7 and 4, <LINES_200> and <LINES_400>; 6, <DISPLAY_SWITCH>; 3, <KEEP_COLORS>; 2,
;; <MONOCHROME_MONITOR>; 1, <GRAY_COLORS>; 0, <ONLY_ADAPTER>.
VgaState = $0489

;; Which two displays the machine has, as a place in <DisplayCombinations>, or $FF.
DisplayCombination = $048A

;; The address of a table of seven addresses, two words each, by which a program may give the BIOS tables of its own.
;; <DefaultSaveTable> says what they are.
;; Also: SAVE_PTR (EGATR84)
SaveTable = $04A8

;; Whether the screen is being printed: 0, not; 1, now; $FF, the printer failed.
;; Also: STATUS_BYTE (EGATR84)
PrintScreenState = $0500

; Their values.

;; In <EgaState>: the last mode was set without clearing the memory.
MEMORY_KEPT = $80

;; In <EgaState>: the adapter's memory: 0, 64K; $20, 128K; $40, 192K; $60, 256K, which the VGA
;; always has.
MEMORY_BITS = $60

;; In <EgaState>: the display in use is the other adapter's.
OTHER_ADAPTER = $08

;; In <EgaState>: text is read and written only when the picture is off, as a CGA needs in its 80 columns.
WAIT_FOR_RETRACE = $04

;; In <EgaState>: the VGA's ports are the monochrome ones, $3B4 to $3BA.
MONOCHROME_PORTS = $02

;; In <EgaState>: the cursor's lines go to the VGA as they are, not changed from the CGA's.
PLAIN_CURSOR = $01

;; In <EgaSwitches>: the switches.
SWITCH_BITS = $0F

;; In <VgaState>: 200 lines, each shown twice, were chosen for the text modes with the VGA alone. <SetMode> chooses
;; <EgaSwitches> by it when it goes to the color ports; <LINES_400> and the switches give a mode its lines.
LINES_200 = $80

;; In <VgaState>: function $12 may switch between the VGA and the board's display.
DISPLAY_SWITCH = $40

;; In <VgaState>: the text modes have 400 lines.
LINES_400 = $10

;; In <VgaState>: setting a mode leaves the palette and the colors as they are.
KEEP_COLORS = $08

;; In <VgaState>: the VGA has a monochrome monitor.
MONOCHROME_MONITOR = $04

;; In <VgaState>: the BIOS makes the colors that it sets gray.
GRAY_COLORS = $02

;; In <VgaState>: there is no second display adapter.
ONLY_ADAPTER = $01

;; In <Equipment>: the first display.
DISPLAY_BITS = $30

;; In <Equipment>: the first display is a color one with 40 columns.
DISPLAY_COLOR_40 = $10

;; In <Equipment>: the first display is a color one with 80 columns.
DISPLAY_COLOR_80 = $20

;; In <Equipment>: the first display is a monochrome one.
DISPLAY_MONOCHROME = $30

;; In <RestartFlag>: the machine starts again without the memory tests.
WARM_START = $1234

;; In <RestartFlag>: another value that leaves the memory test out. The PC's BIOS never sets it.
OTHER_WARM_START = $4321

; The displays, as function $1A gives them.

;; No display.
NO_DISPLAY = $00

;; An MDA with its monitor.
MDA_DISPLAY = $01

;; A CGA with its monitor.
CGA_DISPLAY = $02

;; An EGA with a color monitor.
EGA_COLOR_DISPLAY = $04

;; An EGA with a monochrome monitor.
EGA_MONOCHROME_DISPLAY = $05

;; A Professional Graphics Controller with its monitor.
PROFESSIONAL_DISPLAY = $06

;; A VGA at the monochrome ports.
VGA_MONOCHROME_DISPLAY = $07

;; A VGA at the color ports.
VGA_COLOR_DISPLAY = $08

; Others.

;; The interrupt with the VGA's display services.
VGA_INTERRUPT = $6D

;; Function $12's subfunction that lets the processor use the adapter, or not.
ADAPTER_ACCESS = $32

;; A blank with the usual attribute.
BLANK = $0720

;; A blank in black on white.
WHITE_BLANK = $7020

; Where a mode's values in <ModeTables> have what.

;; The columns are first. Here is the number of the last row of text.
VALUES_LAST_ROW = 1

;; The lines of a character.
VALUES_HEIGHT = 2

;; The bytes of a page, a word.
VALUES_PAGE_LENGTH = 3

;; The sequencer's registers 1 to 4, and then the byte for <MiscellaneousOutput>.
VALUES_SEQUENCER = 5

;; The CRT controller's registers 0 to 24.
VALUES_CRTC = 10

;; The attribute controller's registers 0 to 19: 16 of the palette, and four more.
VALUES_ATTRIBUTES = 35

;; The graphics controller's registers 0 to 8.
VALUES_GRAPHICS = 55

;; All of them.
VALUES_SIZE = 64

; What function $1C saves. The offsets of its three parts come first.

;; The bytes before the first part.
STATE_HEADER = 32

;; The registers' bytes.
STATE_REGISTERS = 70

;; The variables' bytes.
STATE_VARIABLES = 58

;; The colors' bytes: 3 for the converters' state, and 256 colors.
STATE_COLORS = 771

; Where the registers' part has what. From byte 5 on it is like a mode's values.

;; The numbers of the sequencer's, the CRT controller's, the graphics controller's and the attribute controller's
;; registers come first. Then the feature connector's outputs.
SAVED_FEATURES = 4

;; The CRT controller's first port, a word.
SAVED_PORT = 64

;; The bytes that the graphics controller had from planes 0 to 3.
SAVED_LATCHES = 66
