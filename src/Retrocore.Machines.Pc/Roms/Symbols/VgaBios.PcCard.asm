; rom: $C0000-$C5FFF sha256=14b8506381837caa7b1b99be671fa5fac650cc74cf1de28b2d13ad1101f51a3d
; data: $C0000-$C0002
; data: $C0005-$C003A
; data: $C0428-$C046B
; data: $C05C6-$C05FB
; data: $C06A7-$C06E0
; data: $C0711-$C0712
; data: $C071C-$C0721
; data: $C075E-$C0785
; data: $C0AD3-$C0AF6
; data: $C0C55-$C0CA0
; data: $C0E8C-$C0E93
; data: $C0EFF-$C0F1A
; data: $C1290-$C1A81
; data: $C1E80-$C1E97
; data: $C2007-$C2010
; data: $C22DB-$C22E4
; data: $C251F-$C2528
; data: $C2761-$C276A
; data: $C29BB-$C29C4
; data: $C2A35-$C2A3A
; data: $C2B7C-$C2BB3
; data: $C2FB1-$C31F8
; data: $C3268-$C3271
; data: $C3326-$C332F
; data: $C36A4-$C36A7
; data: $C3781-$C5FFF
; port: Adapter8514Control
; port: AttributeController
; port: BoardControl
; port: ColorCrtc
; port: ColorData
; port: ColorMask
; port: ColorModePort
; port: ColorReadIndex
; port: ColorWriteIndex
; port: DisplayEnable
; port: GraphicsController
; port: MiscellaneousOutput
; port: MiscellaneousState
; port: MonochromeCrtc
; port: MonochromeModePort
; port: Sequencer
; port: SetupEnable
; port: Timer0
; port: Timer2
; port: TimerControl
; number: ColorStatus
; number: FeatureState
; number: SwitchStatus
;; The names of the PS/2 Display Adapter's BIOS, $C0000-$C5FFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu I8086

;; No display.
NO_DISPLAY = 0

;; For <SetPicture>, the picture is seen.
SHOW_PICTURE = 0

;; Bit 0, 8 dots in a character, not 9; 2 and 4, how often the planes are read; 3, half the dots' frequency; 5, no
;; picture, so that the processor has all of the memory's time.
CLOCKING_MODE = 1

;; An MDA with its monitor.
MDA_DISPLAY = 1

;; In <VgaState>: there is no second display adapter.
ONLY_ADAPTER = 1

;; In <EgaState>: the cursor's lines go to the VGA as they are, not changed from the CGA's.
PLAIN_CURSOR = 1

;; In <VgaState>: the BIOS makes the colors that it sets gray.
GRAY_COLORS = 2

;; In <EgaState>: the VGA's ports are the monochrome ones, $3B4 to $3BA.
MONOCHROME_PORTS = 2

;; Which blocks of plane 2 the characters come from: bits 0 and 1 for an attribute whose bit 3 is 0, 2 and 3 for 1.
;; Also: S_CGEN (EGATR84)
CHARACTER_BLOCKS = 3

;; The high byte of the display adapters' ports.
VGA_PORTS = 3

;; Bits 0 to 2, how far a byte written is turned; 3 and 4, how it goes with what is there: <XOR_WITH_MEMORY>, or 0 to
;; take its place.
;; Also: G_DATA_ROT (EGATR84)
WRITE_FUNCTION = 3

;; In <VgaState>: the VGA has a monochrome monitor.
MONOCHROME_MONITOR = 4

;; The numbers of the sequencer's, the CRT controller's, the graphics controller's and the attribute controller's
;; registers come first. Then the feature connector's outputs.
SAVED_FEATURES = 4

;; In <EgaState>: text is read and written only when the picture is off, as a CGA needs in its 80 columns.
WAIT_FOR_RETRACE = 4

;; Sounds the speaker.
BELL = 7

;; Goes back a column.
BACKSPACE = 8

;; In <VgaState>: setting a mode leaves the palette and the colors as they are.
KEEP_COLORS = 8

;; In <EgaState>: the display in use is the other adapter's.
OTHER_ADAPTER = 8

;; Goes to the next line.
LINE_FEED = 10

;; Goes to the line's start.
CARRIAGE_RETURN = 13

;; Bit 0, graphics; 1, the monochrome monitor's attributes; 2, the line characters' ninth dot is their eighth again; 3,
;; the attribute's bit 7 blinks; 5, only the part of the picture above the split goes by <DOT_PANNING>; 6, 256 colors;
;; 7, bits 0 and 1 of <COLOR_PAGE> take the place of the palette's bits 4 and 5.
;; Also: P_MODE (EGATR84)
ATTRIBUTE_MODE = 16

;; In <VgaState>: the text modes have 400 lines.
LINES_400 = 16

;; How many dots the picture goes to the left.
DOT_PANNING = 19

;; Bits 4 to 7 of a color's number, in modes with 16 colors: 2 and 3 are its bits 6 and 7, and 0 and 1 its bits 4 and 5
;; when <ATTRIBUTE_MODE> says so.
COLOR_PAGE = 20

;; For <WRITE_FUNCTION>: the exclusive or with what is there.
XOR_WITH_MEMORY = 24

;; In <Equipment>: the first display is a color one with 80 columns.
DISPLAY_COLOR_80 = 32

;; For <SetPicture>, the bit of <CLOCKING_MODE> that hides the picture.
HIDE_PICTURE = 32

;; Added to a register's number: the picture is on.
PICTURE_ON = 32

;; The bytes before the first part.
STATE_HEADER = 32

;; In <Equipment>: the first display.
DISPLAY_BITS = 48

;; In <Equipment>: the first display is a monochrome one.
DISPLAY_MONOCHROME = 48

;; In <VgaState>: function $12 may switch between the VGA and the board's display.
DISPLAY_SWITCH = 64

;; All of them.
VALUES_SIZE = 64

;; In <EgaState>: the adapter's memory: 0, 64K; $20, 128K; $40, 192K; $60, 256K, which the VGA
;; always has.
MEMORY_BITS = 96

;; The interrupt with the VGA's display services.
VGA_INTERRUPT = 109

;; In <VgaState>: 200 lines, each shown twice, were chosen for the text modes with the VGA alone. <SetMode> chooses
;; <EgaSwitches> by it when it goes to the color ports; <LINES_400> and the switches give a mode its lines.
LINES_200 = 128

;; In <RestartFlag>: the machine starts again without the memory tests.
WARM_START = 4660

;; The segment that the planes are in, in the graphics modes that the EGA and the VGA brought and while
;; characters are loaded.
PLANES_SEGMENT = 40960

;; The segment that the ROM is in.
VGA_SEGMENT = 49152

;; The address of the segment that the ROM is in. A label less this is its offset there.
VGA_BASE = 786432

;; Interrupt 5: the printing of the screen.
;; Also: INT5_PTR (EGATR84)
PrintScreenVector = $14

;; Interrupt $10: the display's services.
;; Also: VIDEO (EGATR84)
DisplayVector = $40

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

;; Interrupt $1D: the address of the 6845's values for the modes, which the PC's BIOS uses.
ModeParameterVector = $74

;; Interrupt $1F: the shapes of characters 128 to 255 in the CGA's graphics modes, 8 bytes each.
;; Also: EXT_PTR (EGATR84)
UpperFontVector = $7C

;; In the setup mode, bit 0 turns the adapter on.
SetupEnable = $0102

;; Interrupt $42: the PC's own display services, which the VGA's take the place of, for the other display adapter.
;; Also: PLANAR_VIDEO (EGATR84)
OtherDisplayVector = $0108

;; Interrupt $43: the shapes of the characters in the graphics modes, all 256 of them, or in the CGA's modes the first
;; 128.
;; Also: GRX_SET (EGATR84)
FontVector = $010C

;; Interrupt $6D: the VGA's own display services. The VGA's interrupt $10 only calls it. When function $12 switches the
;; displays, the board's own services are here, and the VGA's at interrupt $42.
VgaDisplayVector = $01B4

;; The CRT controller with a monochrome monitor, or an MDA's 6845.
;; Also: CRTC_ADDR_B (EGATR84)
MonochromeCrtc = $03B4

;; An MDA's mode register.
MonochromeModePort = $03B8

;; <ColorStatus> with a monochrome monitor, or an MDA's status.
;; Also: INPUT_STATUS_B (EGATR84)
MonochromeStatus = $03BA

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

;; The adapter's place among the board's cards. Bit 3, it answers the processor; 4, it is in its setup mode, where
;; <SetupEnable> is. The BIOS also sets bits 1 and 2, but for the 0 that function $12's $32 writes. The BIOS's ROM
;; answers all the time.
DisplayEnable = $46E8

;; The 8514/A's control: 0 lets the VGA's picture go to its monitor.
Adapter8514Control = $4AE8

;; What the PC's BIOS looks for from $C0000 on to find a display adapter's ROM: these two bytes, and then the ROM's size
;; in units of 512 bytes. All its bytes must add up to 0. <Checksum> makes them.
Signature = $C0000

;; Where the PC's BIOS calls the ROM, with a far call.
;; Out: BP = its value from before, or 2 or 3 when a test other than the monitor load's failed
StartAdapter = $C0003

;; The ROM's part number, the copyright and the date.
PartNumber = $C0005

;; Takes the display's interrupts over, finds out about a second adapter, tests the VGA and sets a mode on each display.
;;
;; A test that fails leaves an error in BP, and the startup goes on. Only the first one that fails sounds the speaker.
;; When only the monitor's load is wrong, BP is 1 and the caller doesn't get it.
;; Out: BP = its value from before, or 2 or 3 when another test failed
SetUpAdapter = $C003B

;; Finds out whether there is a second display adapter, a CGA or an MDA, by looking for its CRT controller while the
;; VGA's is at the other address. If there is, the VGA takes the address that is left, and the other adapter gets its
;; mode now.
;;
;; In: DS = 0
FindOtherAdapter = $C0100

;; Sets the first mode on the VGA, by its monitor and by what the other adapter leaves. When <TestConverters> found no
;; monitor on the VGA and there is another adapter, that one gets a mode after it, so that it is the display in use.
;; In: DS = 0, bit 3 of <EgaState> = 1 when the VGA has no monitor
SetFirstModes = $C014B

;; Tests the VGA's signals: the time from the start of one vertical retrace to the start of the next and the lines
;; between them, and then six of the attribute controller's outputs. The test mode has 400 lines with half the dots'
;; frequency, so a line takes twice its usual time.
;; Out: BP = 2 when the test failed
;; Errors: a long sound and three short ones
TestSignals = $C01E5

;; Finds whether there is a CRT controller at an address: it writes the low byte of the cursor's address and reads it
;; back, twice.
;; In: DX = the controller's first port
;; Out: zero = 1 when there is one, DX = the port after it
;; Keeps: CX
HasCrtController = $C02B6

;; Tests the first 64K of each plane, all four of them at once: the test mode writes them all, and a dot
;; reads as 1 when it is 1 in all of them.
;; Out: BP = 2 when the test failed
;; Errors: a long sound and three short ones
TestMemory = $C02D6

;; Tests memory: writes $AAAA to all its words and looks for it, then $5555, and then fills it.
;; In: ES = its segment, BX = the words, SI = what to fill it with
;; Out: zero = 1 when it is good
;; Keeps: BX, DX, SI
TestWords = $C02F0

;; Finds whether the color adapter at $3D4 is the one of the Professional Graphics Controller, which shows the CGA's
;; registers in memory from $C6000 too. It writes to $C63D4 and reads port $3D4.
;; Out: zero = 1 when it is
;; Keeps: BX, CX
HasProfessionalGraphics = $C031C

;; Puts which two displays the machine has in <DisplayCombination>, as function $1A gives them.
;; In: DS = 0
FindCombination = $C0337

;; Tests the digital to analog converters' colors, and then finds out what monitor there is, by the load that it puts on
;; the three signals. Bits 1 and 2 of <VgaState> and bit 3 of <EgaState> get the answer: a color monitor, none; a
;; monochrome one, <GRAY_COLORS> and <MONOCHROME_MONITOR>; no monitor, all three.
;; Out: BP = 2 when the colors can't be written and read, 1 more when the load isn't what the monitor should give
;; Errors: a long sound and three short ones
TestConverters = $C0364

;; Writes the same value to all 768 values of the converters' colors.
;; In: AH = the value
;; Keeps: AH, BX
FillColors = $C03E6

;; Reads the converters' colors and looks for one value.
;; In: AH = the value
;; Out: zero = 1 when all 768 values are it
;; Keeps: AH, BX
CompareColors = $C03FA

;; Puts colors at the monitor's plug one after the other, and compares what the comparator says with what it should.
;; In: SI = the first of the probes, less <VGA_BASE>; CX = how many there are
;; Out: zero = 1 when all are as they should be
TryProbes = $C040C

;; What <TryProbes> goes through: red, green and blue, and what bit 4 of <SwitchStatus> should be. These five are for a
;; color monitor: 1 only while all three signals are low.
ColorProbes = $C0428

;; The five for a monochrome monitor, which has a load on green only.
MonochromeProbes = $C043C

;; The one that tells a monochrome monitor.
MonochromeProbe = $C0450

;; The one that tells a color monitor.
ColorProbe = $C0454

;; The five for no monitor, where a lower level already is too high.
NoMonitorProbes = $C0458

;; Shows a color all over the screen and reads the comparator, which sees whether the three signals are under its limit.
;; In: AL = red, AH = green, BL = blue; the mask of the colors is 0
;; Out: AL = $10 when they are, or 0
;; Keeps: SI, DI, BP
ReadComparator = $C046C

;; Tests the other adapter's memory, and then the signals in its status: with a CGA the vertical retrace and the
;; horizontal one, with an MDA only the horizontal one.
;; Out: BP = 2 when the test failed
;; Errors: a long sound and two short ones
TestOtherAdapter = $C04C0

;; Sets all of the attribute controller's registers for the tests, and shows the picture.
;; In: DX = the status port, <ColorStatus> or <MonochromeStatus>
LoadTestPalette = $C0547

;; Reads the feature connector's two inputs, twice: with its outputs 1, and with 2.
;; In: DS = 0
;; Out: AL = the first two in bits 4 and 5, the second two in bits 6 and 7, the other bits 0
ReadFeatures = $C0568

;; Sounds the speaker for an error: long sounds, and then short ones. After an earlier error it says nothing.
;; In: DH = the long sounds, DL = the short ones, BP = 0 when there was no error
;; Out: DX = 0
;; Keeps: BP
SoundError = $C0590

;; What <SaveTable> points to until a program changes it. Each entry is an address, the offset first, or 0 when there is
;; no such table:
;;
;; - The modes' values, as <ModeTables>.
;; - 17 bytes in RAM where the BIOS writes the palette whenever it changes, with the border's color at the end.
;; - A font for text: its height, the block, the characters, the first one, the address, the rows, and then the modes
;;   that it is for, with $FF at the end.
;; - A font for graphics: the rows, its height, the address, and then the modes that it is for, with $FF at the end.
;; - <SecondSaveTable>, which only the VGA has.
;; - Two that aren't used.
DefaultSaveTable = $C05C6

;; The VGA's own table of addresses. It starts with its length in bytes. Each entry is an address or 0:
;;
;; - The combinations of displays, <DisplayCombinations>.
;; - A second font for text, for the characters whose attribute has bit 3 set: its height, the block, a byte that isn't
;;   used, the address, and then the modes that it is for, with $FF at the end.
;; - A palette and colors: the underline's line, a byte that isn't used, a word that isn't used, how many registers, the
;;   first one, the address of their values, how many colors, the first one, the address of theirs, and then the modes
;;   that they are for, with $FF at the end.
;; - Three that aren't used.
SecondSaveTable = $C05E2

;; Interrupt 5, once a program has asked for it with <SetOptions>: prints the screen's characters on the first printer.
;; Unlike the PC's own, it prints all the rows when there are more than 25.
;; Out: PrintScreenState = 0 when it is done, $FF when the printer failed; when another one is still printing, nothing
;;     happens
;; Keeps: AX, BX, CX, DX, DS
PrintScreen = $C05FC

;; Ends a line on the first printer.
;; Out: AH = the printer's status, DX = 0
EndPrinterLine = $C0677

;; Sounds the speaker.
;; In: BL = how long, in units of 65536 loops, CX = what the timer divides 1,193,182 Hz by
;; Out: AL = AH = what <BoardControl> was, BL = 0, CX = 0
;; Keeps: DX, SI, DI, BP, DS, ES
Beep = $C0686

;; What <HandleServices> jumps to, by AH.
DisplayFunctions = $C06A7

;; Interrupt $10. The services are at <VGA_INTERRUPT>, <VgaDisplayVector>, so that the VGA can be reached when another
;; program has taken interrupt $10.
DisplayServices = $C06E1

;; The display's services, for the VGA and for the other display adapter, as <Equipment> says which is in use. Each gets
;; the caller's AX, BX, CX, DX and BP, ES too, and 0 in DS. They end at <ReturnFromDisplay>, or by themselves when they
;; have something to give back in a register other than AX, as each says. An AH above $1C goes to the PC's own services.
;; In: AH = 0 to set a mode, 1 to set the cursor's shape, 2 to move the cursor, 3 to read where it is, 4 to read the
;;     light pen, 5 to show a page, 6 to scroll up, 7 to scroll down, 8 to read a character, 9 to write one with its
;;     attribute, 10 to write one alone, 11 to set colors, 12 to write a dot, 13 to read a dot, 14 to write like a
;;     terminal, 15 to read the mode, $10 for the palette and the colors, $11 for the characters' shapes, $12 for the
;;     VGA's options, $13 to write a string, $1A for the combination of displays, $1B to read the state, $1C to save it
;;     or put it back
;; Keeps: SI, DI, DS
HandleServices = $C06E4

;; Nothing uses these two bytes, a jump to the next address.
UnusedJump = $C0711

;; Ends a service: gives the caller's registers back, except AX.
ReturnFromDisplay = $C0713

;; The segment that the vectors and the variables are in, for DS.
ZeroSegment = $C071C

;; <PLANES_SEGMENT>, for DS or ES.
PlanesSegmentWord = $C071E

;; The segment of the CGA's memory, for DS or ES.
ColorSegmentWord = $C0720

;; Finds the status port that goes with <CrtcPort>.
;; Out: DX = <ColorStatus> or <MonochromeStatus>
;; Keeps: AX, BX, CX, SI, DI, BP, DS, ES
LoadStatusPort = $C0722

;; Finds the modes' values, the first table that <SaveTable> has.
;; Out: ES:BX = the values, DS = 0
;; Keeps: AX, CX, DX, SI, DI, BP
LoadModeTables = $C0731

;; Finds how many lines a mode with text has: what <VgaState> chose for modes 0 to 3 and 7, and in the others what the
;; mode itself has.
;; In: AH = the mode
;; Out: AL = 0 for 200 lines, 1 for 350, 2 for 400, 3 for 480
;; Keeps: AH, BX, CX, DX, DI, BP, DS, ES
FindTextLines = $C073E

;; Where <FindTextLines> goes, by the mode.
TextLines = $C075E

;; The rest of <FindTextLines>, after its table.
;; In: AH = the mode, the caller's SI on the stack
;; Out: AL = 0 to 3, SI = the caller's
FindChosenLines = $C0786

;; Clears the display's memory after a mode is set, unless the program asked to keep it: with spaces in the text modes,
;; or zeros. In the modes at <PLANES_SEGMENT> each byte is cleared in all four planes together, but in mode 19
;; in one of them.
;; In: DS = 0
ClearMemory = $C07B2

;; Copies a mode's palette and the border's color to the program's own copy, the second table that <SaveTable> has, if
;; there is one.
;; In: ES:BX = the mode's values
;; Out: SI = 53 more than BX, or 35 more when there is no copy
;; Keeps: BX, DX, BP, DS, ES
CopyPalette = $C07F3

;; Interrupt $10, AH = 15: reads the mode.
;; Out: AL = the mode, with bit 7 set when the last mode was set without clearing the memory; AH = the columns, BH = the
;;     page shown
ReadMode = $C0814

;; Interrupt $10, AH = $12: tells what the EGA's variables say, or sets one of the VGA's options.
;; In: BL = $10 to read the state, $20 to make <PrintScreen> the one that prints the screen; $30 for the lines of the
;;     text modes from the next mode on: AL = 0 for 200, 1 for 350, 2 for 400; $31 for setting the palette and the
;;     colors with a mode: AL = 0 to do it, 1 not to; $32 for the processor's use of the adapter: AL = 0 to allow it, 1
;;     not to; $33 for gray colors: AL = 0 to make them, 1 not to; $34 for the change of the cursor's lines from a
;;     CGA's: AL = 0 to do it, 1 not to; $35 to switch between the board's display and the VGA: AL = 0 to switch the VGA
;;     off the first time, 1 to switch the board's display on then, 2 to switch the display in use off, 3 to switch the
;;     other one on, ES:DX = 128 bytes for its variables; $36 for the picture: AL = 0 to show it, 1 not to
;; Out: for BL = $10, BH = 1 at the monochrome ports, else 0; BL = the memory, 0 for 64K to 3 for 256K; CH = the feature
;;     connector's inputs, CL = the switches; for BL = $30 to $36, AL = $12 when it was done, or 0
SetOptions = $C082E

;; <SetOptions> with BL = $10: tells what an EGA would have.
;; Out: BH = 1 at the monochrome ports, else 0; BL = the memory, 0 for 64K to 3 for 256K; CH = the feature connector's
;;     inputs, CL = the switches, AL = BL
ReadEgaState = $C0870

;; Ends <SetOptions> for what isn't there, with AL = 0.
;; Out: AL = 0
RefuseOption = $C08A4

;; <SetOptions> with BL = $20: makes <PrintScreen> interrupt 5.
InstallPrintScreen = $C08A9

;; <SetOptions> with BL = $30: chooses the lines for the text modes. It writes the switches that an EGA with those lines
;; would have, and <LINES_400>, and with the VGA alone <LINES_200>. The next mode that is set uses them.
;; In: AL = 0 for 200 lines, 1 for 350, 2 for 400
;; Out: AL = $12, or 0 when the other adapter is in use, for another AL, or for 200 lines at the monochrome ports beside
;;     a second adapter
SetTextLines = $C08B8

;; Ends <SetOptions> for what was done, with AL = $12.
;; Out: AL = $12
AcceptOption = $C0950

;; <SetOptions> with BL = $31: tells whether <SetMode> sets the palette and the colors.
;; In: AL = 0 when it does, 1 when not
;; Out: AL = $12, or 0 for another AL
SetPaletteLoading = $C0955

;; <SetOptions> with BL = $32: lets the processor use the adapter's memory and ports, or not.
;; In: AL = 0 to let it, 1 not to
;; Out: AL = $12, or 0 for another AL
AllowAccess = $C096B

;; <SetOptions> with BL = $33: tells whether the BIOS makes the colors that it sets gray.
;; In: AL = 0 when it does, 1 when not
;; Out: AL = $12, or 0 for another AL
SetGrayColors = $C0980

;; <SetOptions> with BL = $34: tells whether <SetCursorShape> changes the lines from a CGA's.
;; In: AL = 0 when it does, 1 when not
;; Out: AL = $12, or 0 for another AL
SetCursorChange = $C0996

;; <SetOptions> with BL = $35: switches between the VGA and a display that the board has itself, as a PS/2's, when their
;; addresses are the same.
;;
;; Switching the board's display on the first time, AL = 1, is for the board's own services: the VGA's are off then.
;; In: AL = 0 to switch the VGA off the first time, 2 to switch the display in use off, 3 to switch the other one on;
;;     ES:DX = 128 bytes for its variables
;; Out: AL = $12, or 0 for another AL, when the board can't switch, or for AL = 0 when it already did
SwitchDisplays = $C09B1

;; Switches the VGA off, for <SwitchDisplays>: saves the variables and the vectors, puts the board's services at
;; <VgaDisplayVector> and its own at <OtherDisplayVector>, and stops answering.
;; In: ES:DX = 128 bytes for the variables, DS = 0
SwitchOff = $C09F5

;; <SetOptions> with BL = $36: shows the picture, or not.
;; In: AL = 0 to show it, 1 not to
;; Out: AL = $12, for any AL
SwitchPicture = $C0A1B

;; Interrupt $10, AH = $1A: tells which two displays the machine has, or changes that.
;; In: AL = 0 to read it, 1 to change it: BL = the display in use, BH = the other one
;; Out: AL = $1A, or as it was when it isn't 0 or 1; for AL = 0, BL = the display in use, BH = the other one:
;;     <NO_DISPLAY>, <MDA_DISPLAY> and so on, or $FF for both when <DisplayCombination> is $FF
ReadCombination = $C0A2D

;; Looks for two displays in the table of combinations, in either order.
;; In: BL and BH = the displays, DS = 0
;; Out: AL = their place in it, or $FF
;; Keeps: DI, BP, DS
FindCombinationNumber = $C0A5C

;; Finds the table of combinations, the first that <SecondSaveTable> has.
;; In: DS = 0
;; Out: ES:SI = the table
;; Keeps: AX, BX, CX, DX, DI, BP, DS
LoadCombinations = $C0A87

;; Reads two displays from the table of combinations.
;; In: AL = their place in it, DS = 0
;; Out: BX = $FFFF when the table doesn't have it; or BL = a display, BH = another one or <NO_DISPLAY>
;; Keeps: CX, DX, DI, BP, DS
LoadCombination = $C0A96

;; Puts the display in use first, by whether it is a monochrome one: their numbers are odd.
;; In: BL and BH = the displays, DS = 0
;; Out: BL = the one in use, BH = the other one
;; Keeps: AH, CX, DX, SI, DI, BP, DS, ES
PutActiveFirst = $C0AB6

;; The two displays that a machine can have together: how many pairs, the table's version, the highest number of a
;; display, a byte that isn't used, and the pairs. The first of a pair is 0 when there is only one.
DisplayCombinations = $C0AD3

;; Ends <ReadState> when BX isn't 0.
;; Out: AL = 0
RefuseState = $C0AF7

;; Interrupt $10, AH = $1B: tells what the VGA does and what it can do.
;;
;; The 64 bytes: the address of <Abilities>; the mode, the columns, the page's length and start, the eight cursors, the
;; cursor's shape, the page shown, the CRT controller's port, <ModeRegister> and <ColorRegister>; the rows, the
;; characters' height; the two displays, as <LoadCombination> gives them; the mode's colors and pages; its lines, as
;; <FindTextLines> gives them; the blocks of the characters whose attribute's bit 3 is 0, and 1; bits; three bytes that
;; are 0; the memory; which tables the program has given; and 13 bytes that are 0.
;;
;; The bits: 0, all modes on all monitors, but it is <ONLY_ADAPTER>; 1, gray colors; 2, a monochrome monitor; 3, a mode
;; leaves the colors as they are; 4, the cursor's lines are changed; 5, blinking.
;; In: BX = 0, ES:DI = where the 64 bytes go
;; Out: AL = $1B, or 0 when BX isn't 0
ReadState = $C0AFC

;; How many colors the modes from 0 to $13 have, for <ReadState>: 0 for a monochrome monitor's, for mode 8, or for no
;; such mode.
ModeColors = $C0C55

;; How many pages the modes from 0 to $13 have, for <ReadState>.
ModePages = $C0C7D

;; What the VGA can do, for <ReadState>: a bit for each mode from 0 to $13, in three bytes; four bytes that are 0; bits
;; for 200, 350 and 400 lines; the blocks of characters that text can use at once, and all of them; two bytes of bits
;; for the services; two that are 0; a byte of bits for the tables that <SaveTable> can have; and a last 0.
;;
;; The services: bit 0, all modes on all monitors; 1, gray colors; 2, the characters' shapes; 3, setting the colors with
;; a mode; 4, changing the cursor's lines; 5, 64 colors in the palette; 6, 256 colors; 7, choosing 16 of the 256. In the
;; second byte, bit 0 would be the light pen, 1 is saving the state, 2 blinking, and 3 the combinations of displays.
Abilities = $C0C91

;; Interrupt $10, AH = $1C: saves what the VGA does, or puts it back.
;; In: AL = 0 to tell how much memory that takes, 1 to save, 2 to put back; CX = a bit for each part: 0, the registers;
;;     1, the variables; 2, the converters' colors; ES:BX = the memory
;; Out: AL = $1C, or 0 when there is nothing to do, or for AL = 1 and 2 without the colors; for AL = 0, BX = the memory
;;     in units of 64 bytes
SaveState = $C0CA1

;; Ends <SaveState>.
;; Out: AL = $1C
EndState = $C0CB4

;; <SaveState> with AL = 0: tells how much memory it takes.
;; In: CX = the parts
;; Out: AL = $1C, BX = the memory in units of 64 bytes; or AL = 0 without any part
FindStateSize = $C0CB9

;; Ends <SaveState> with nothing done.
;; Out: AL = 0
RefuseSave = $C0D00

;; <SaveState> with AL = 1: saves the parts one after the other. The memory starts with <STATE_HEADER> bytes, which have
;; the offset of each part.
;; In: CX = the parts, ES:BX = the memory
;; Out: AL = $1C, or 0 when the colors aren't one of the parts
SaveParts = $C0D05

;; <SaveState> with AL = 2: puts the parts back.
;; In: CX = the parts, ES:BX = the memory
;; Out: AL = $1C, or 0 when the colors aren't one of the parts
RestoreParts = $C0D5D

;; Saves the display's variables and vectors: the display's bits of <Equipment>; from <DisplayMode> on, 30 bytes; from
;; <LastRow> on, seven; <SaveTable>; and the vectors of interrupts 5, $1D, $1F and $43.
;; In: ES:BX = where they go, DS = 0
;; Out: DI = the byte after them
;; Keeps: BX, DX, BP, DS, ES
SaveVariables = $C0D9C

;; Puts back what <SaveVariables> saved.
;; In: ES:BX = what was saved, DS = 0
;; Out: DS = the caller's ES
;; Keeps: BX, DX, BP, ES
RestoreVariables = $C0DE1

;; Copies an address.
;; In: DS:SI = where it is, ES:DI = where it goes; the direction flag is 0
;; Out: SI and DI = 4 more, CX = 0
;; Keeps: AX, BX, DX, BP, DS, ES
CopyVector = $C0E30

;; Finds a mode's values.
;; In: ES:BX = the table with the values, like <ModeTables>; AH = the mode, AL = its lines, as <FindTextLines> gives
;;     them
;; Out: ES:BX = the mode's <VALUES_SIZE> bytes
;; Keeps: AX, CX, DX, SI, DI, BP, DS, ES
FindModeValues = $C0E36

;; Finds the ROM's characters for a text mode.
;; In: AH = the mode, AL = its lines, as <FindTextLines> gives them; BL = the block
;; Out: CS:BP = DS:BP = the shapes, BH = the bytes of one, BL = the block, with bit 7 set when others for 9 dots,
;;     which come after them, are to be loaded too; CX = 256, DX = 0, DS = <VGA_SEGMENT>
;; Keeps: AX, SI, DI, ES
FindTextFont = $C0E5D

;; The high bytes of the addresses in plane 2 where the blocks of characters start. The EGA had the first four.
BlockAddresses = $C0E8C

;; Copies characters' shapes to plane 2, where each has 32 bytes. The planes must be as <OpenFonts> leaves them.
;; In: DS:BP = the shapes, AX = <PLANES_SEGMENT>, BH = the bytes of one, BL = the block, and bit 7 set when a list for 9
;;     dots comes after them; CX = how many, DX = the first character
;; Out: CX = 0, ES = <PLANES_SEGMENT>
;; Keeps: BX, DS
LoadCharacters = $C0E94

;; Finds the ROM's characters for a graphics mode.
;; In: AH = the mode
;; Out: AX = the shapes' offset in <VGA_SEGMENT>, or $FFFF for a text mode
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
LoadGraphicsFont = $C0EE8

;; The sets of characters for the graphics modes: none, and those of 8, 14 and 16 lines.
FontAddresses = $C0EFF

;; Which of <FontAddresses> the modes from 0 to $13 have: 0 for a text mode.
GraphicsFonts = $C0F07

;; Tells whether a mode is a text mode.
;; In: AH = the mode
;; Out: zero = 1 when it is
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
IsTextMode = $C0F1B

;; Saves all registers but the converters' and <COLOR_PAGE>, and what the planes gave the graphics controller last.
;; In: ES:BX = where they go, DI = the CRT controller's first port, DS = <PLANES_SEGMENT>
SaveRegisters = $C0F2C

;; Saves the converters' state, mask and 256 colors.
;; In: ES:BX = where they go, DI = the CRT controller's first port, DS = 0
SaveColors = $C0F44

;; Saves which color the converters are at, and the mask.
;;
;; <COLOR_PAGE> goes to byte 65, where <SaveColors> then puts the blue of color 20. The picture is off afterwards.
;; In: ES:BX = where they go, DI = the CRT controller's first port, DS = 0
;; Keeps: BX, CX, SI, DI, BP, DS, ES
SaveColorState = $C0F53

;; Saves the registers' values in the order of a mode's values, except the palette's and the border's, and
;; <SAVED_FEATURES>.
;; In: ES:BX = where they go, DI = the CRT controller's first port
;; Keeps: BX, SI, DI, BP, DS, ES
SaveRegisterValues = $C0F89

;; Saves which register each controller is at, and the CRT controller's port.
;; In: ES:BX = where they go, DI = the CRT controller's first port
;; Keeps: BX, CX, SI, DI, BP, DS, ES
SaveRegisterNumbers = $C0FF6

;; Saves the four bytes that the graphics controller has from the planes' last read. It writes them to the last byte of
;; the planes and reads that from each plane.
;; In: ES:BX = the saved registers' place, DS = <PLANES_SEGMENT>
;; Keeps: BX, CX, DI, BP, DS, ES
SaveLatches = $C1020

;; Reads registers that follow one another.
;; In: AL = the first one, CX = how many, DX = the controller's first port, ES:BX = where they go
;; Out: AL = the register after them, BX = the byte after them, CX = 0
;; Keeps: DX, SI, DI, BP, DS, ES
ReadRegisters = $C10AA

;; Puts back what <SaveRegisters> saved.
;; In: ES:BX = what was saved, DS = <PLANES_SEGMENT>
RestoreRegisters = $C10BD

;; Puts back what <SaveColors> saved.
;; In: ES:BX = what was saved, DI = the CRT controller's first port
RestoreColors = $C10E5

;; Puts back which color the converters are at.
;;
;; <COLOR_PAGE> isn't written. The word that should do it goes to <AttributeController> and the port after it, which is
;; only for reading, and its value is the byte that says whether the color is one to read or to write. The attribute
;; controller is left at that register's number, without <PICTURE_ON>, so the picture is off.
;; In: ES:BX = what was saved, DI = the CRT controller's first port
;; Keeps: BX, CX, SI, DI, BP, DS, ES
RestoreColorState = $C1103

;; Writes a mode's values to all registers, but not the palette and the border's color. The screen is off until
;; something sets <PICTURE_ON>.
;; In: ES:BX = the values, DI = the CRT controller's first port
;; Out: DX = the status port
;; Keeps: BX, SI, DI, BP, DS, ES
WriteValues = $C1127

;; Puts back which register each controller was at.
;; In: ES:BX = what <SaveRegisters> saved
;; Keeps: BX, CX, SI, DI, BP, DS, ES
RestoreRegisterNumbers = $C1194

;; Gives the graphics controller the four bytes back that it had from the planes: writes them to the last byte of the
;; planes, and reads it.
;;
;; The planes should be 0 to 3 in turn, but the masks are 0, 1, 2 and 4: the first byte goes to none, the others to the
;; plane before theirs, and plane 3 gives what it had there.
;; In: ES:BX = what <SaveRegisters> saved, DS = <PLANES_SEGMENT>
;; Keeps: BX, CX, DI, BP, DS, ES
RestoreLatches = $C11BC

;; Writes registers that follow one another.
;; In: AL = the first one, CX = how many, DX = the controller's first port, ES:BX = the values
;; Out: AL = the register after them, BX = the byte after them, CX = 0
;; Keeps: DX, SI, DI, BP, DS, ES
WriteRegisters = $C1201

;; Lets the processor use plane 2, where the text modes' characters are, at <PLANES_SEGMENT>, and turns the picture off.
;; In: CX = <CrtcPort>
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
OpenFonts = $C120C

;; Gives the planes back to the text modes after <OpenFonts>.
;; In: CX = <CrtcPort>
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
CloseFonts = $C1238

;; Chooses the blocks of plane 2 that the text's characters come from.
;; In: BL = what goes to <CHARACTER_BLOCKS>
;; Out: AL = <CHARACTER_BLOCKS>, AH = BL, DX = <Sequencer>
;; Keeps: BX, CX, SI, DI, BP, DS, ES
ChooseBlocks = $C125F

;; Looks for a mode in a list that ends with $FF, as the tables that a program gives have.
;; In: AH = the mode, ES:BX = the table, SI = where the list starts in it
;; Out: carry = clear when the mode is there
;; Keeps: AH, BX, CX, DX, DI, BP, DS, ES
FindModeInList = $C1268

;; Turns the picture on or off by the sequencer, without touching the rest of its register.
;; In: AH = <SHOW_PICTURE> or <HIDE_PICTURE>; other bits have no effect
;; Out: AH = what the register was, whose bit 5 puts the picture back as it was; DX = <Sequencer>
;; Keeps: BX, CX, SI, DI, BP, DS, ES
SetPicture = $C127A

;; How the memory of the modes from 0 to $13 is laid out, a word each: 0, there is no such mode; 1, text; 2, the CGA's
;; graphics; 3, the four planes; 4, a byte for a dot. Mode 8 has 3, though IBM's documents don't have it.
MemoryKinds = $C1290

;; The next four tables, by the lines that <FindTextLines> gives.
ModesByLines = $C12B8

;; The modes with 200 lines, 0 to 19.
ModesWith200 = $C12C0

;; The modes with 350 lines, 0 to 16. The last one is mode 16.
ModesWith350 = $C12E8

;; The modes with 400 lines, 0 to 8. The last one is mode 8.
ModesWith400 = $C130A

;; The modes with 480 lines, 0 to 18. Only 17 and 18 have any.
ModesWith480 = $C131C

;; The values of the modes, <VALUES_SIZE> bytes each. <ModesByLines> says which is which.
ModeTables = $C1342

;; The values for the tests at startup at the monochrome ports: 640 by 400 dots without a picture, with half the dots'
;; frequency. An EGA has its values for loading characters here.
MonochromeTestMode = $C1602

;; The same at the color ports.
ColorTestMode = $C1642

;; Interrupt $10, AH = 0: sets a mode, on the VGA or on the other adapter. The first display in <Equipment> says which.
;; When it isn't one that the VGA's ports are for, the mode is the other adapter's, and goes to the PC's own services. A
;; VGA that is alone goes to the other ports when the mode needs them.
;;
;; A program can give a font, a second font, a palette and colors for some modes by <SaveTable>, and the mode gets them
;; here.
;; In: AL = the mode, with bit 7 set to keep what is in the memory
SetMode = $C1A82

;; What a CGA's or an MDA's mode register would have for modes 0 to 7.
ModeRegisters = $C1E80

;; What the switches become when the VGA goes to its other ports, by what they are: $FF for those that the BIOS doesn't
;; use. From the color ports, 6 to 9, it is 11, with bit 7 set for those with 200 lines. From the monochrome ones it is
;; 8, for 200 lines, with bit 6 set, which nothing uses.
SwitchesForOtherPorts = $C1E88

;; Interrupt $10, AH = 1: sets the cursor's lines. Programs give them for a CGA's characters of 8 lines, and <FitCursor>
;; makes them fit higher ones.
;; In: CH = the first line, and $20 for no cursor; CL = the last line
SetCursorShape = $C1E98

;; Does what <SetCursorShape> says.
;; In: CX = the lines, DS = 0
ChangeCursorShape = $C1E9E

;; Changes the cursor's lines from those for a CGA's characters to where the same ones are in higher characters.
;;
;; Lines that are at the bottom already stay, and so do a last line up to 3 and numbers above 31. If the last line is
;; above the first, the cursor goes from the last one to the bottom, except when it is 0. A cursor of up to three lines
;; goes to the bottom, and in characters of 14 lines or more a line higher. Others go to the bottom, from the middle if
;; they start below line 2.
;; In: CH = the first line, CL = the last one, AL = the characters' height
;; Out: CX = the lines
;; Keeps: AL, BX, SI, DI, BP, DS, ES
FitCursor = $C1ED2

;; Interrupt $10, AH = 2: moves a page's cursor.
;; In: BH = the page, DH = the row, DL = the column
MoveCursor = $C1F2F

;; Moves a page's cursor, on the screen too when the page is shown.
;; In: BH = the page, DH = the row, DL = the column
StoreCursor = $C1F35

;; Moves the cursor on the screen.
;; In: AH = the row, AL = the column, DS = 0
;; Out: CX = its address, in characters
ShowCursor = $C1F4D

;; Writes two registers of the CRT controller, one after the other.
;; In: AL = the first register, CH = its value, CL = the second one's, DS = 0
;; Out: AL = the second register, AH = CL, DX = <CrtcPort>
;; Keeps: BX, CX, SI, DI, BP, DS, ES
WriteCrtcPair = $C1F5A

;; Finds a character's place in a page of text.
;; In: AH = the row, AL = the column
;; Out: AX = the offset in bytes
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
FindCharacter = $C1F67

;; Interrupt $10, AH = 3: reads where a page's cursor is, and the cursor's shape.
;; In: BH = the page
;; Out: DH = the row, DL = the column, CH = the first line, CL = the last one
ReadCursor = $C1F78

;; Interrupt $10, AH = 4: reads where the light pen is. The VGA hasn't got one. On the other adapter, the PC's own
;; services do it.
;; Out: AH = 0 on the VGA; else what the PC's own services give
ReadPen = $C1F8F

;; Interrupt $10, AH = 5: shows a page.
;; In: AL = the page
ShowPage = $C1FA8

;; Interrupt $10, AH = 6: scrolls a window up.
;; In: AL = the rows to scroll or 0 to blank the window, BH = the attribute or the color for the new rows, CH and CL =
;;     the first row and column, DH and DL = the last ones
ScrollUp = $C1FD3

;; Does what <ScrollUp> says, for <WriteTerminal> too.
;; In: what <ScrollUp> takes, DS = 0
ScrollWindowUp = $C1FD9

;; What scrolls up, by the kind of memory.
ScrollsUp = $C2007

;; Scrolls a window up in the text modes, on whichever adapter is in use.
;; In: AL = the rows to scroll or 0 to blank the window, BH = the attribute for the new rows, CH and CL = the first row
;;     and column, DH and DL = the last ones, DS = 0
ScrollTextUp = $C2011

;; Moves the rows of a window of text up, and blanks the new ones.
;; In: what <FindWindow> gives, BL = the rows to scroll, or 0; BH = the attribute for the new rows
;; Out: DS = 0
MoveTextUp = $C201F

;; Copies a row of a window of text.
;; In: DS:SI = where from, ES:DI = where to, DL = the columns, CH = 0
;; Keeps: AX, BX, DX, SI, DI, BP, DS, ES
CopyRow = $C205C

;; Fills a row of a window of text.
;; In: AX = the character and the attribute, ES:DI = the row, DL = the columns, CH = 0
;; Keeps: AX, BX, DX, SI, DI, BP, DS, ES
FillRow = $C2065

;; Finds a window's place in the memory, its size, and how far to move. On a CGA in 80 columns, it waits for the
;; vertical retrace and turns the picture off.
;; In: AH and AL = the row and column to start from, BL = the rows to scroll, CH and CL = the window's first row and
;;     column, DH and DL = its last ones, DS = 0, ES = the display's memory
;; Out: AX = the bytes that BL's rows are, SI = DI = the address, DH = the window's rows, DL = its columns, BP = the
;;     bytes in a row, DS = ES
;; Keeps: BX, CX, ES
FindWindow = $C206C

;; Scrolls a window up in modes 4 to 6. The even lines and the odd ones have 8K of the memory each.
;; In: AL = the rows to scroll or 0 to blank the window, BH = the byte for the new rows, CH and CL = the first row and
;;     column, DH and DL = the last ones, DS = 0
ScrollCgaUp = $C20A7

;; Moves the rows of a window up in modes 4 to 6, and fills the new ones.
;; In: ES:DI = the window's first line, BL = the rows to scroll or 0, BH = the byte for the new ones, DH = the window's
;;     pairs of lines, DL = its bytes in a line
;; Out: DS = ES
MoveCgaUp = $C20CC

;; Copies an even line and the odd one after it, in modes 4 to 6.
;; In: DS:SI = where from, ES:DI = where to, DL = the bytes, CH = 0
;; Out: SI = $2000 more, at the odd line, DI = the same more
;; Keeps: AX, BX, DX, BP, DS, ES
CopyLinePair = $C2105

;; Fills an even line and the odd one after it, in modes 4 to 6.
;; In: AL = the byte, ES:DI = the line, DL = the bytes, CH = 0
;; Out: DI = $2000 more, at the odd line
;; Keeps: AX, BX, DX, SI, BP, DS, ES
FillLinePair = $C211E

;; Scrolls a window up in the modes with four planes.
;; In: AL = the rows to scroll or 0 to blank the window, BH = the color for the new rows, CH and CL = the first row and
;;     column, DH and DL = the last ones, DS = 0
ScrollPlanesUp = $C212F

;; Moves the rows of a window up in the planes, and fills the new ones.
;; In: ES:DI = the window's first line, BL = the rows to scroll or 0, BH = the color for the new ones, DH = the window's
;;     rows, DL = its columns, BP = a character's lines, CX = the bytes in a line
;; Out: DS = ES
MovePlanesUp = $C2155

;; Copies lines one after the other down the screen.
;; In: DS:SI = where from, ES:DI = where to, CX = the lines, DL = the bytes to copy in one, AX = the bytes from one to
;;     the next
;; Out: CX = 0, SI and DI = the lines after the last ones
;; Keeps: AX, BX, DX, BP, DS, ES
CopyLinesUp = $C219E

;; Fills rows of characters in the planes with a color, going down.
;; In: ES:DI = the first line, BL = the rows, BH = the color, DL = the bytes to fill in a line, BP = a character's
;;     lines, AX = the bytes from a line to the next
;; Out: BX = 0
FillRowsDown = $C21B1

;; Fills a line in the planes with a color: with zeros in all four, and then with ones in the color's.
;; In: ES:DI = where it starts, or ends when the direction flag is set; DL = its bytes; DH = the color
;; Out: AL = $FF, CX = 0
;; Keeps: BX, DX, SI, DI, BP, DS, ES
FillLine = $C21D1

;; Scrolls a window up in mode 19, where a byte is a dot.
;; In: AL = the rows to scroll or 0 to blank the window, BH = the color for the new rows, CH and CL = the first row and
;;     column, DH and DL = the last ones, DS = 0
ScrollBytesUp = $C21F7

;; Moves the rows of a window up in mode 19, and fills the new ones.
;; In: ES:DI = the window's first line, BL = the rows to scroll or 0, BH = the color for the new ones, DH = the window's
;;     rows, DL = its columns, BP = a character's lines, CX = the columns in a line
;; Out: DS = ES
MoveBytesUp = $C221B

;; Copies lines one after the other down the screen, in mode 19.
;; In: DS:SI = where from, ES:DI = where to, CX = the lines, DL = the columns to copy, AX = the columns in a line
;; Out: CX = 0, SI and DI = the lines after the last ones
;; Keeps: AX, BX, DX, BP, DS, ES
CopyByteLinesUp = $C2252

;; Fills rows of characters with a color in mode 19, going down.
;; In: ES:DI = the first line, BL = the rows, BH = the color, DL = the columns to fill, BP = a character's lines, AX =
;;     the columns in a line
;; Out: BX = 0
FillByteRowsDown = $C2273

;; Fills a line with a color in mode 19.
;; In: ES:DI = where it starts, or ends when the direction flag is set; DL = its columns; DH = the color
;; Out: CX = 0
;; Keeps: AX, BX, DX, SI, DI, BP, DS, ES
FillByteLine = $C2292

;; Interrupt $10, AH = 7: scrolls a window down.
;; In: AL = the rows to scroll or 0 to blank the window, BH = the attribute or the color for the new rows, CH and CL =
;;     the first row and column, DH and DL = the last ones
ScrollDown = $C22A7

;; Does what <ScrollDown> says.
;; In: what <ScrollDown> takes, DS = 0
ScrollWindowDown = $C22AD

;; What scrolls down, by the kind of memory.
ScrollsDown = $C22DB

;; Scrolls a window down in the text modes, going from its last character to its first.
;; In: AL = the rows to scroll or 0 to blank the window, BH = the attribute for the new rows, CH and CL = the first row
;;     and column, DH and DL = the last ones, DS = 0
ScrollTextDown = $C22E5

;; Moves the rows of a window of text down, and blanks the new ones.
;; In: what <FindWindow> gives for the last row and column, BL = the rows to scroll, or 0; BH = the attribute for the
;;     new rows; the direction flag is set
;; Out: DS = 0
MoveTextDown = $C22F4

;; Scrolls a window down in modes 4 to 6, going from its last byte to its first.
;; In: AL = the rows to scroll or 0 to blank the window, BH = the byte for the new rows, CH and CL = the first row and
;;     column, DH and DL = the last ones, DS = 0
ScrollCgaDown = $C2331

;; Moves the rows of a window down in modes 4 to 6, and fills the new ones.
;; In: ES:DI = the end of the first line of the window's last row, BL = the rows to scroll or 0, BH = the byte for the
;;     new ones, DH = the window's pairs of lines, DL = its bytes in a line; the direction flag is set
;; Out: DS = ES, the direction flag is 0
MoveCgaDown = $C2358

;; Scrolls a window down in the modes with four planes, going from its last byte to its first.
;; In: AL = the rows to scroll or 0 to blank the window, BH = the color for the new rows, CH and CL = the first row and
;;     column, DH and DL = the last ones, DS = 0
ScrollPlanesDown = $C2396

;; Moves the rows of a window down in the planes, and fills the new ones.
;; In: ES:DI = the end of the window's last line, BL = the rows to scroll or 0, BH = the color for the new ones, DH =
;;     the window's rows, DL = its columns, BP = a character's lines, CX = the bytes in a line; the direction flag is
;;     set
;; Out: DS = ES, the direction flag is 0
MovePlanesDown = $C23C3

;; Copies lines one after the other up the screen. The direction flag is set.
;; In: DS:SI = the end of the line to copy, ES:DI = the end of where it goes, CX = the lines, DL = the bytes to copy in
;;     one, AX = the bytes from one to the next
;; Out: CX = 0, SI and DI = the ends of the lines before the last ones
;; Keeps: AX, BX, DX, BP, DS, ES
CopyLinesDown = $C240D

;; Fills rows of characters in the planes with a color, going up. The direction flag is set.
;; In: ES:DI = the end of the last line, BL = the rows, BH = the color, DL = the bytes to fill in a line, BP = a
;;     character's lines, AX = the bytes from a line to the next
;; Out: BX = 0
FillRowsUp = $C2420

;; Scrolls a window down in mode 19, going from its last byte to its first.
;; In: AL = the rows to scroll or 0 to blank the window, BH = the color for the new rows, CH and CL = the first row and
;;     column, DH and DL = the last ones, DS = 0
ScrollBytesDown = $C2440

;; Moves the rows of a window down in mode 19, and fills the new ones.
;; In: ES:DI = the end of the window's last line, BL = the rows to scroll or 0, BH = the color for the new ones, DH =
;;     the window's rows, DL = its columns, BP = a character's lines, CX = the columns in a line; the direction flag is
;;     set
;; Out: DS = ES, the direction flag is 0
MoveBytesDown = $C2476

;; Copies lines one after the other up the screen, in mode 19. The direction flag is set.
;; In: DS:SI = the end of the line to copy, ES:DI = the end of where it goes, CX = the lines, DL = the columns to copy,
;;     AX = the columns in a line
;; Out: CX = 0, SI and DI = the ends of the lines before the last ones
;; Keeps: AX, BX, DX, BP, DS, ES
CopyByteLinesDown = $C24AE

;; Fills rows of characters with a color in mode 19, going up. The direction flag is set.
;; In: ES:DI = the end of the last line, BL = the rows, BH = the color, DL = the columns to fill, BP = a character's
;;     lines, AX = the columns in a line
;; Out: BX = 0
FillByteRowsUp = $C24CF

;; Makes the number of rows to scroll 0, which blanks the window, when it is all the rows that the window has.
;; In: AL = the rows to scroll, CH = the window's first row, DH = its last
;; Out: AL = the rows, or 0
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
CheckLines = $C24EE

;; Interrupt $10, AH = 8: reads the character at a page's cursor.
;; In: BH = the page
;; Out: AL = the character, or 0 when no shape is like the dots; AH = the attribute in the text modes
ReadCharacter = $C24FD

;; Does what <ReadCharacter> says, for <WriteTerminal> too.
;; In: BH = the page, DS = 0
;; Out: AL = the character, AH = its attribute in the text modes
ReadHere = $C2503

;; What reads a character, by the kind of memory.
ReadsCharacter = $C251F

;; Reads the character at a page's cursor, in the text modes.
;; In: BH = the page, DS = 0
;; Out: AL = the character, AH = its attribute; interrupts are off after it on a CGA in 80 columns
ReadText = $C2529

;; Finds a character's place in the text modes.
;; In: AH = the row, AL = the column, CX = the page, BX = the bytes in a page, DL = the columns in a row
;; Out: DI = its address, CX = the column
;; Keeps: BX, DX, SI, BP, DS, ES
FindTextPlace = $C2562

;; Reads the character at page 0's cursor in modes 4 to 6, by comparing its dots with the shapes of all 256.
;; In: DS = 0
;; Out: AL = the character, or 0 when nothing is like it
ReadCgaCharacter = $C2579

;; Finds a character's place in modes 4 to 6: each row has four even lines of <Columns> bytes, or twice that in modes 4
;; and 5, and the odd ones are elsewhere.
;; In: AH = the row, AL = the column
;; Out: AX = the offset of the character's first line, which modes 4 and 5 double
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
FindCgaPlace = $C25C5

;; Reads a character's eight lines in modes 4 to 6.
;; In: DS:SI = the first line, which modes 4 and 5 double here; AH = the mode, SS:BP = where the lines go
;; Keeps: BX, DI, BP, DS, ES
ReadCgaShape = $C25D8

;; Reads eight dots of modes 4 and 5 as a character's line: a dot of any color but 0 is a 1.
;; In: DS:SI = the two bytes, SS:BP = where the line goes
;; Out: BP = the next byte
;; Keeps: BX, SI, DI, DS, ES
ReadColorByte = $C2610

;; Reads the character at a page's cursor in the modes with four planes, by comparing its dots with the shapes. A dot of
;; color 0 is a 0, and any other one a 1.
;; In: BH = the page, DS = 0
;; Out: AL = the character, or 0 when nothing is like it
ReadPlanes = $C262D

;; Finds a character's place in the modes with four planes.
;; In: BH = the page, AH = the row, AL = the column, DS = 0
;; Out: AX = the offset of the character's first line
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
FindPlanesPlace = $C2679

;; Reads a character's lines from the planes in read mode 1, turned to ones for the dots that aren't of color 0.
;; In: ES:SI = the first line, CX = the bytes in a line, BX = the character's lines, SS:BP = where they go
;; Keeps: BX, CX, DX, DI, BP, DS, ES
ReadPlanesShape = $C269E

;; Reads the character at page 0's cursor in mode 19, by comparing its dots with the shapes. A dot of color 0 is a 0,
;; and any other one a 1.
;; In: DS = 0
;; Out: AL = the character, or 0 when nothing is like it
ReadBytes = $C26B1

;; Finds a character's place in mode 19.
;; In: AH = the row, AL = the column, DS = 0
;; Out: AX = the offset of the character's first line, BX = the row and the column
;; Keeps: CX, SI, DI, BP, DS, ES
FindBytesPlace = $C26DD

;; Reads a character's lines in mode 19.
;; In: ES:SI = the first line, DX = the columns in a line, BX = the character's lines, SS:BP = where they go
;; Keeps: BX, DX, DI, BP, DS, ES
ReadBytesShape = $C26F5

;; Interrupt $10, AH = 9: writes a character, with its attribute, from a page's cursor on. The cursor stays.
;; In: AL = the character, BH = the page, or in mode 19 the background's color; BL = the attribute, or in the graphics
;;     modes the color, whose bit 7 asks for an exclusive or with what is there, but not in mode 19; CX = how many
WriteWithAttribute = $C2725

;; Does what <WriteWithAttribute> says, for <WriteString> too.
;; In: what <WriteWithAttribute> takes, DS = 0
WriteHere = $C272B

;; What writes a character with its attribute, by the kind of memory.
WritesWithAttribute = $C2761

;; Writes a character and its attribute from a page's cursor on, in the text modes.
;; In: AL = the character, BL = the attribute, BH = the page, CX = how many, DS = 0
WriteText = $C276B

;; Writes a character from page 0's cursor on in modes 4 to 6.
;; In: AL = the character, BL = the color, with bit 7 set for an exclusive or; CX = how many, DS = 0
WriteInCga = $C27AB

;; Writes a character in mode 6.
;; In: AX = the character, DS:SI = the shapes, ES:DI = the place, BL = bit 7 set for an exclusive or, CX = how many
WriteInMode6 = $C27DC

;; Writes a character in modes 4 and 5.
;; In: AX = the character, DS:SI = the shapes, ES:DI = the place, not doubled; BL = the color, with bit 7 set for an
;;     exclusive or; CX = how many
WriteInColor = $C280E

;; Makes two bits of each of a byte's, as modes 4 and 5 have two for a dot.
;; In: AL = the byte
;; Out: AX = the 16 bits
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
DoubleDots = $C2878

;; Writes a character from a page's cursor on in the modes with four planes.
;; In: AL = the character, BH = the page, BL = the color, with bit 7 set for an exclusive or; CX = how many, DS = 0
WriteInPlanes = $C289A

;; Draws a character in the planes, several times one after the other. Without the exclusive or, its place becomes all
;; zeros first.
;; In: DS:SI = the shape, ES:DI = the place, DX = the character's lines, BP = the bytes in a line, BL = the color, with
;;     bit 7 set for an exclusive or; CX = how many
DrawInPlanes = $C28D6

;; Writes a character from page 0's cursor on in mode 19.
;; In: AL = the character, BL = the color, BH = the background's color, CX = how many, DS = 0
WriteInBytes = $C2932

;; Draws a character in mode 19.
;; In: DS:SI = the shape, ES:DI = the place, DX = the character's lines, BP = the columns in a line, BL = the color, BH
;;     = the background's
;; Keeps: BX, DX, BP, DS, ES
DrawInBytes = $C2966

;; Interrupt $10, AH = 10: writes a character from a page's cursor on, and leaves the attributes as they are. The cursor
;; stays.
;; In: AL = the character, BH = the page, or in mode 19 the background's color; BL = in the graphics modes the color,
;;     whose bit 7 asks for an exclusive or with what is there, but not in mode 19; CX = how many
WriteCharacter = $C298A

;; Does what <WriteCharacter> says, for <WriteTerminal> too.
;; In: what <WriteCharacter> takes, DS = 0
WriteAlone = $C2990

;; What writes a character, by the kind of memory.
WritesCharacter = $C29BB

;; Writes a character from a page's cursor on in the text modes, and leaves the attributes as they are.
;; In: AL = the character, BH = the page, CX = how many, DS = 0
WriteTextAlone = $C29C5

;; Looks for a character's lines in a set of shapes.
;; In: SS:BP = the lines, ES:DI = the shapes, BX = the bytes of one, AX = the first one's number, DX = how many
;; Out: carry = set when it is there, AL = its number; or AL = 0; DS = SS
;; Keeps: BX, BP, ES
RecognizeCharacter = $C2A04

;; Puts the memory of the modes that a CGA or an MDA has too in ES.
;; In: DS = 0
;; Out: ES = $B800, or $B000 when the first display is a monochrome one; SI = the same, DI = the display's bits of
;;     <Equipment>
;; Keeps: AX, BX, CX, DX, BP, DS
ChooseMemory = $C2A1F

;; How much of red, green and blue a gray has, for <MakeGray>: 30, 59 and 11 percent of 32768.
GrayWeights = $C2A35

;; Interrupt $10, AH = 11: sets the background and the border as a CGA's color register would, or colors 1 to 3 in the
;; graphics modes. At the monochrome ports it does nothing, and for a CGA the PC's own services do it.
;; In: BH = 0 for the background and the border, else for the set; BL = the color, 0 to 31, or the set, 0 or 1
SetColors = $C2A3B

;; Waits for a vertical retrace, or until 327,680 looks at the status found none.
;; In: DX = the status port
;; Out: carry = set when there was none, AL = the last status, AH = 0 to 5
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
WaitForRetrace = $C2B1D

;; Writes a register of the attribute controller during the vertical retrace, and leaves the picture on.
;; In: AH = the register, AL = the value, DX = the status port
;; Out: AL = <PICTURE_ON>
;; Keeps: AH, BX, CX, DX, SI, DI, BP, DS, ES
WriteAttributeRegister = $C2B30

;; Reads a register of the attribute controller during the vertical retrace, and leaves the picture on.
;; In: AL = the register, DX = the status port
;; Out: AH = the value, AL = <PICTURE_ON>
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
ReadAttributeRegister = $C2B4B

;; Turns the picture on.
;; Out: AL = <PICTURE_ON>, DX = <AttributeController>
;; Keeps: AH, BX, CX, SI, DI, BP, DS, ES
ShowPicture = $C2B6E

;; Makes the attribute controller take a register's number next.
;; Out: DX = the status port, AL = the status
;; Keeps: AH, BX, CX, SI, DI, BP, DS, ES
ResetAttributes = $C2B77

;; What <SetPalette> jumps to, by AL.
PaletteFunctions = $C2B7C

;; Interrupt $10, AH = $10: sets or reads the palette and the colors. The palette's colors go to a program's copy of it
;; too, if <SaveTable> has one.
;; In: AL = 0 to set a palette register, 1 the border, 2 all of them, 3 what an attribute's bit 7 does; 7 to read a
;;     palette register, 8 the border, 9 all of them; $10 to set a color, $12 several, $13 how the palette chooses among
;;     the 256; $15 to read a color, $17 several; $18 to set <ColorMask>, $19 to read it; $1A to read what $13 set, $1B
;;     to make colors gray; and what each takes
SetPalette = $C2BB4

;; <SetPalette> with AL = 0: sets a register of the palette. In mode 19 it does nothing.
;; In: BL = the register, BH = the color
SetPaletteRegister = $C2BC3

;; <SetPalette> with AL = 1: sets the border's color.
;; In: BH = the color
SetBorder = $C2BFD

;; <SetPalette> with AL = 2: sets the 16 registers and the border. In mode 19 it does nothing.
;; In: ES:DX = the 16 colors and the border's
SetWholePalette = $C2C2D

;; <SetPalette> with AL = 3: tells what an attribute's bit 7 does.
;; In: BL = 0 for bright backgrounds, 1 for blinking
SetBlinking = $C2C67

;; <SetPalette> with AL = 7: reads a register of the palette.
;; In: BL = the register
;; Out: BH = its color
ReadPaletteRegister = $C2C9B

;; <SetPalette> with AL = 8: reads the border's color.
;; Out: BH = the color
ReadBorder = $C2CA8

;; <SetPalette> with AL = 9: reads the 16 registers and the border's color.
;; In: ES:DX = where the 17 bytes go
ReadWholePalette = $C2CB5

;; <SetPalette> with AL = $10: sets one of the 256 colors, gray when <GRAY_COLORS> is set or the monitor is a monochrome
;; one.
;; In: BX = the color's number, DH = red, CH = green, CL = blue, 0 to 63 each
SetColor = $C2CC2

;; <SetPalette> with AL = $12: sets several of the 256 colors.
;; In: BX = the first one's number, CX = how many, ES:DX = red, green and blue of each
SetColorBlock = $C2CDA

;; <SetPalette> with AL = $13: chooses how the palette's 64 values find their place among the 256 colors: four pages of
;; 64 colors, or 16 of 16, where only the palette's bits 0 to 3 count.
;; In: BL = 0 to choose the pages' size: BH = 0 for 64, 1 for 16; or another BL to choose the page: BH = its number
ChooseColorPage = $C2CF7

;; <SetPalette> with AL = $15: reads one of the 256 colors.
;; In: BX = its number
;; Out: DH = red, CH = green, CL = blue
ReadColor = $C2D3A

;; <SetPalette> with AL = $17: reads several of the 256 colors.
;; In: BX = the first one's number, CX = how many, ES:DX = where red, green and blue of each go
ReadColorBlock = $C2D4E

;; <SetPalette> with AL = $18: sets the mask that every color's number goes through.
;; In: BL = the mask
SetColorMask = $C2D62

;; <SetPalette> with AL = $19: reads the mask.
;; Out: BX = the mask
ReadColorMask = $C2D6B

;; Ends a service as <ReturnFromDisplay> does, but BX goes back as it is.
ReturnWithBx = $C2D73

;; <SetPalette> with AL = $1A: reads what <ChooseColorPage> chose.
;; Out: BL = 0 for pages of 64 colors, 1 for 16; BH = the page
ReadColorPage = $C2D7C

;; <SetPalette> with AL = $1B: makes several of the 256 colors gray.
;; In: BX = the first one's number, CX = how many
MakeBlockGray = $C2DA9

;; Makes colors gray.
;; In: BX = the first one's number, CX = how many
;; Out: BX = the number after the last one, CX = 0
MakeColorsGray = $C2DB9

;; Reads one of the 256 colors.
;; In: BL = its number
;; Out: DH = red, CH = green, CL = blue, DL = 0
;; Keeps: BX, SI, DI, BP, DS, ES
ReadColorValue = $C2DCA

;; Turns a color into the gray that is as bright, by <GrayWeights>.
;; In: DH = red, CH = green, CL = blue
;; Out: DH = CH = CL = the gray
;; Keeps: BX, SI, DI, BP, DS, ES
MakeGray = $C2DF0

;; Writes one of the 256 colors.
;; In: BL = its number, DH = red, CH = green, CL = blue
;; Out: DL = blue
;; Keeps: BX, CX, DH, SI, DI, BP, DS, ES
WriteColorValue = $C2E34

;; Sets the colors that a mode starts with: the 64 of an EGA; those of a CGA for 200 lines; black, gray and white for
;; modes 7 and 15; or the 248 of mode 19. <ColorMask> becomes $FF if it isn't.
;; In: AH = the mode, AL = 0, or not 0 for gray, BL = its lines, as <FindTextLines> gives them
LoadModeColors = $C2E52

;; Writes several of the 256 colors.
;; In: ES:BX = red, green and blue of each, CX = how many, DI = the first one's number, DX = bits 0 and 1 not both 0 to
;;     make them gray
;; Out: BX = the byte after them, CX = 0, DI = the number after the last one
;; Keeps: SI, BP, DS, ES
WriteColors = $C2ED3

;; Reads several of the 256 colors.
;; In: ES:BX = where red, green and blue of each go, CX = how many, DI = the first one's number
;; Out: BX = the byte after them, CX = 0, DI = the number after the last one
;; Keeps: SI, BP, DS, ES
ReadColors = $C2EF8

;; Writes registers of the palette that follow one another, and after the last one of the 16 the border's color. When
;; they end before that, the byte after them still is written, to the second register after the last one.
;; In: ES:BX = the colors, CX = how many registers, DI = the first one, DX = the status port, BP = 1 when a byte that
;;     isn't a color comes before the border's, as in a mode's values, else 0
;; Keeps: DX, SI, DI, BP, DS, ES
WritePalette = $C2F11

;; Reads the palette's 16 registers and the border's color.
;; In: ES:BX = where they go, DX = the status port, BP = 1 to leave out a byte before the border's, as in a mode's
;;     values, else 0
;; Keeps: CX, DX, SI, BP, DS, ES
ReadPalette = $C2F3C

;; Sets the colors from 0 on from an EGA's six bits each: bits 2, 1 and 0 are two thirds of red, green and blue, and
;; bits 5, 4 and 3 one third.
;; In: CS:SI = the colors, CL = how many
;; Out: SI = the byte after them, BL = CL
LoadEgaColors = $C2F5E

;; Sets colors to grays.
;; In: CS:SI = the grays, BX = the first color, CX = how many
;; Out: SI = the byte after them, BX = CX = the color after the last one
LoadGrays = $C2F98

;; The 64 colors of an EGA, for <LoadEgaColors>, and then their grays.
EgaColors = $C2FB1

;; The colors for 200 lines, for <LoadEgaColors>, and then their grays. In a palette for them, bit 4 is the intensity,
;; and bits 3 and 5 have no effect. Color 6 is a brown.
CgaColors = $C3031

;; The colors for modes 7 and 15, for <LoadEgaColors>: a palette's bits 3 and 4 choose black, gray or white.
MonochromeColors = $C30B1

;; Mode 19's first 16 colors, for <LoadEgaColors>, and then their grays.
FirstColors = $C30F1

;; Mode 19's colors 16 to 31.
GrayScale = $C3111

;; How strong red is in the 24 hues of mode 19, for <LoadHues>: three sets with the whole strength, about half and about
;; a quarter of it, and in each the colors strong, paler and palest.
HueStrengths = $C3121

;; Sets mode 19's nine sets of 24 colors. Each goes around the hues from blue to red to green. Blue is as strong as red
;; is 8 colors on, and green as red is 16 on.
;; In: BX = the first color, AL = 0, or not 0 for gray
LoadHues = $C31F9

;; Interrupt $10, AH = 12: writes a dot.
;; In: AL = the color, whose bit 7 asks for an exclusive or with what is there, but not in mode 19; DX = the line, CX =
;;     the column, BH = the page in modes 13 to 18
WriteDot = $C3245

;; What writes a dot, by the kind of memory.
WritesDot = $C3268

;; Writes a dot in modes 4 to 6.
;; In: AL = the color, with bit 7 set for an exclusive or; DX = the line, CX = the column, DS = 0
WriteCgaDot = $C3272

;; Writes a dot in the modes with four planes.
;; In: AL = the color, with bit 7 set for an exclusive or; DX = the line, CX = the column, BH = the page, DS = 0
WriteDotInPlanes = $C329A

;; Writes a dot in mode 19.
;; In: AL = the color, DX = the line, CX = the column
WriteDotInBytes = $C32EB

;; Interrupt $10, AH = 13: reads a dot.
;; In: DX = the line, CX = the column, BH = the page in modes 13 to 18
;; Out: AL = the color
ReadDot = $C3303

;; What reads a dot, by the kind of memory.
ReadsDot = $C3326

;; Reads a dot in modes 4 to 6.
;; In: DX = the line, CX = the column, DS = 0
;; Out: AL = the color
ReadCgaDot = $C3330

;; Reads a dot in the modes with four planes.
;; In: DX = the line, CX = the column, BH = the page, DS = 0
;; Out: AL = the color
ReadDotInPlanes = $C3346

;; Reads a dot in mode 19.
;; In: DX = the line, CX = the column
;; Out: AL = the color
ReadDotInBytes = $C337B

;; Finds a dot in modes 4 to 6.
;; In: DX = the line, CX = the column, AL = a color
;; Out: SI = the byte's offset, AH = the dot's bits, CL = how far they are from the left, DH = the bits in a dot, AL =
;;     the color moved to the left end
;; Keeps: BX, DI, BP, DS, ES
FindCgaDot = $C3393

;; Finds a dot in the modes with four planes.
;; In: AX = the line, CX = the column, BH = the page, DS = 0
;; Out: BX = the byte's offset, AL = the dot's bit, CL = its number from the left, CH = the column's high byte
;; Keeps: SI, DI, BP, DS, ES
FindDotInPlanes = $C33D6

;; Interrupt $10, AH = 14: writes a character on the page that is shown, and moves the cursor on, as a terminal does.
;; The screen scrolls when it is full.
;; In: AL = the character; BL = its color, in the graphics modes
WriteTerminal = $C33FE

;; Does what <WriteTerminal> says, on any page, but for scrolling a text mode's page that isn't shown.
;; In: AL = the character, BL = its color, BH = the page, DH and DL = the row and column of its cursor, DS = 0
;; Out: AL = the character
;; Keeps: AH
WriteOnPage = $C3414

;; Interrupt $10, AH = $13: writes a string. A backspace, a line feed, a carriage return and a bell do what they do on a
;; terminal.
;; In: AL = 0 or 1 for characters alone, with the attribute in BL; 2 or 3 for each with its attribute after it, except
;;     that those four have none; and 1 or 3 to leave the cursor at the end, 0 or 2 to put it back; ES:BP = the string,
;;     CX = the characters, BH = the page, DH and DL = the row and column to start at
WriteString = $C34A3

;; Interrupt $10, AH = $11: sets the characters' shapes.
;; In: AL = 0, 1, 2 or 4 to load a set for text: ES:BP = a program's, with BH = the bytes of one, CX = how many and DX =
;;     the first character, or the ROM's of 14, 8 or 16 lines; BL = the block, 0 to 7; 3 to choose the blocks that text
;;     uses: BL = <CHARACTER_BLOCKS>; $10, $11, $12 or $14 to load one as 0, 1, 2 and 4 do, and make the rows fit it;
;;     $20 to choose the upper 128 shapes of modes 4 to 6: ES:BP = where they are; $21 to choose the shapes for
;;     graphics: ES:BP = where, CX = the bytes of one; $22, $23 or $24 to choose the ROM's of 14, 8 or 16 lines; $30 to
;;     read about them: BH = what. For $21 to $24, BL = the rows: 1 for 14, 2 for 25, 3 for 43, or 0 for the number in
;;     DL
;; Out: for AL = $30, CX = the characters' lines, DL = the number of the last row, ES:BP = the address: with BH = 0 of
;;     the upper shapes of modes 4 to 6, 1 of the shapes for graphics, and in the ROM with 2 of those of 14 lines, 3 of
;;     those of 8, 4 of the upper half of those, 5 of the ones of 14 lines for 9 dots, 6 of those of 16 lines, 7 of the
;;     ones of 16 lines for 9 dots
SetCharacters = $C3559

;; <SetCharacters> with AL = 0, 1, 2 or 4: loads a set for text.
;; In: AL = 0 to 3 for <LoadCharacterSet>, and what it takes
LoadSet = $C35C8

;; <SetCharacters> with AL = 3: chooses the blocks that text uses.
;; In: BL = <CHARACTER_BLOCKS>
SetBlocks = $C35D0

;; <SetCharacters> with AL = $10, $11, $12 or $14: loads a set and makes the rows fit it.
;; In: AL = $10 to $13, and what <LoadCharacterSet> takes
LoadAndFit = $C35D6

;; Loads a set of characters for text into a block of plane 2.
;; In: AH = 0 for shapes at DS:BP, 1 for the ROM's of 14 lines, 2 for those of 8, 3 for those of 16; BL = the block; for
;;     AH = 0, BH = the bytes of one, CX = how many, DX = the first character; bit 4 of AL = 1 to make the rows fit
;; Out: DS = 0
LoadCharacterSet = $C35E1

;; <SetCharacters> with AL = $20: chooses the upper 128 shapes of modes 4 to 6.
;; In: ES:BP = where they are
ChooseUpperShapes = $C3639

;; <SetCharacters> with AL = $21 to $24: chooses the shapes for the graphics modes, and how many rows of them there are.
;; In: AL = $21 for a program's: ES:BP = where, CX = the bytes of one; $22, $23 or $24 for the ROM's of 14, 8 or 16
;;     lines; BL = the rows: 1 for 14, 2 for 25, 3 for 43, or 0 for the number in DL
ChooseGraphicsSet = $C364D

;; The rows, by the number that <ChooseGraphicsSet> takes. 0 isn't used.
RowCounts = $C36A4

;; <SetCharacters> with AL = $30: tells about the characters' shapes.
;; In: BH = what to tell
;; Out: CX = the characters' lines, DL = the number of the last row, ES:BP = the address
ReadAboutSets = $C36A8

;; Makes the text's rows as high as a new set's characters: the characters' height, the underline in mode 7, the cursor
;; on the two lines above the last one, or on the last two of characters with less than 14, the number of the last row,
;; the picture's last line and the length of a page.
;; In: BH = the characters' lines
;; Out: DS = 0
FitCharacters = $C36EC

;; What <ReadAboutSets> tells for BH = 2 to 7.
RomSets = $C3781

;; Characters 0 to 127, with 8 bytes each, a row each from the top. The diamond of April 1981, for which
;; `FIRST_FONT` is defined, has a stray dot below it.
;; Also: CRT_CHAR_GEN (PCTR83)
Font = $C378D

;; All 256 characters with 8 bytes each. The first 128 are the same as in the PC's BIOS, and the others as on the CGA.
SmallFont = $C378D

;; Characters 128 to 255 with 8 bytes each, for interrupt $1F.
UpperFont = $C3B8D

;; All 256 characters with 14 bytes each, a line each from the top.
TallFont = $C3F8D

;; The shapes that some characters of <TallFont> have in 9 dots, each with its code and 14 lines. <LoadCharacters> takes
;; them for mode 7 with 350 lines. A 0 is the end.
WideCharacters = $C4D8D

;; All 256 characters with 16 bytes each, a line each from the top.
TextFont = $C4EBA

;; The shapes that some characters of <TextFont> have in 9 dots, each with its code and 16 lines. <LoadCharacters> takes
;; them for the text modes with 400 lines. A 0 is the end.
WideTextCharacters = $C5EBA

;; The rest of the 24K isn't used.
Unused = $C5FFE

;; What makes the sum of the ROM's bytes 0.
Checksum = $C5FFF

