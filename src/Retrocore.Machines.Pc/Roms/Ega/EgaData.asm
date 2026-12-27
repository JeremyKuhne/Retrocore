; retrocore: style=strict

;; The memory that the EGA's BIOS shares with the PC's: the vectors, and the variables from $00400. The EGA's BIOS sets
;; DS to 0 for them, so they are addresses from the start of memory.

; The interrupts' vectors, an offset and a segment each.

;; Interrupt 5: the printing of the screen.
;; Also: INT5_PTR (EGATR84)
PrintScreenVector = $05*4

;; Interrupt $10: the display's services.
;; Also: VIDEO (EGATR84)
DisplayVector = $10*4

;; Interrupt $1F: the shapes of characters 128 to 255 in the CGA's graphics modes, 8 bytes each.
;; Also: EXT_PTR (EGATR84)
UpperFontVector = $1F*4

;; Interrupt $42: the PC's own display services, which the EGA's take the place of, for the other display adapter.
;; Also: PLANAR_VIDEO (EGATR84)
OtherDisplayVector = $42*4

;; Interrupt $43: the shapes of the characters in the graphics modes, all 256 of them, or in the CGA's modes the first
;; 128.
;; Also: GRX_SET (EGATR84)
FontVector = $43*4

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

;; What the EGA is doing. Bit 7: its last mode was set without clearing the memory; 5 and 6, <MEMORY_BITS>; 3,
;; <OTHER_ADAPTER>; 2, <WAIT_FOR_RETRACE>; 1, <MONOCHROME_MONITOR>; 0, <PLAIN_CURSOR>.
;; Also: INFO (EGATR84)
EgaState = $0487

;; The EGA's four switches in bits 0 to 3, and its feature connector's inputs in bits 4 to 7.
;; Also: INFO_3 (EGATR84)
EgaSwitches = $0488

;; The address of a table of seven addresses, two words each, by which a program may give the BIOS tables of its own.
;; <DefaultSaveTable> says what they are.
;; Also: SAVE_PTR (EGATR84)
SaveTable = $04A8

;; Whether the screen is being printed: 0, not; 1, now; $FF, the printer failed.
;; Also: STATUS_BYTE (EGATR84)
PrintScreenState = $0500

; Their values.

;; In <EgaState>: the EGA's last mode was set without clearing the memory.
MEMORY_KEPT = $80

;; In <EgaState>: the EGA's memory: 0, 64K; $20, 128K; $40, 192K; $60, 256K.
MEMORY_BITS = $60

;; In <EgaState>: the display in use is the other adapter's.
OTHER_ADAPTER = $08

;; In <EgaState>: text is read and written only when the picture is off, as a CGA needs in its 80 columns.
WAIT_FOR_RETRACE = $04

;; In <EgaState>: the EGA has a monochrome monitor.
MONOCHROME_MONITOR = $02

;; In <EgaState>: the cursor's lines go to the EGA as they are, not changed from the CGA's.
PLAIN_CURSOR = $01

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
