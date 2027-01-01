; rom: $C0000-$C3FFF sha256=bf1583dd387d6e078ab3f5039bcb3f7020a66a63d5f0e57039883c5081dbbf9c
; data: $C0000-$C0002
; data: $C0005-$C002C
; data: $C010C-$C0147
; data: $C06EF-$C0CD6
; data: $C10C8-$C10CF
; data: $C11C1-$C11DA
; data: $C2067-$C206A
; data: $C20B7-$C20BE
; data: $C222F-$C3FFF
; port: BoardControl
; port: ColorModePort
; port: MonochromeModePort
; port: MonochromeStatus
; port: Timer0
; port: TimerControl
; number: AttributeController
; number: ColorCrtc
; number: ColorStatus
; number: GraphicsController
; number: GraphicsPosition1
; number: GraphicsPosition2
; number: MiscellaneousOutput
; number: MonochromeCrtc
; number: Sequencer
;; The names of the Enhanced Graphics Adapter's BIOS, $C0000-$C3FFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu I8086

;; In <EgaState>: the cursor's lines go to the EGA as they are, not changed from the CGA's.
PLAIN_CURSOR = 1

;; In <EgaState>: the EGA has a monochrome monitor.
MONOCHROME_MONITOR = 2

;; Which blocks of plane 2 the characters come from: bits 0 and 1 for an attribute whose bit 3 is 0, 2 and 3 for 1.
;; Also: S_CGEN (EGATR84)
CHARACTER_BLOCKS = 3

;; The high byte of the display adapters' ports.
EGA_PORTS = 3

;; Bits 0 to 2, how far a byte written is turned; 3 and 4, how it goes with what is there: <XOR_WITH_MEMORY>, or 0 to
;; take its place.
;; Also: G_DATA_ROT (EGATR84)
WRITE_FUNCTION = 3

;; In <EgaState>: text is read and written only when the picture is off, as a CGA needs in its 80 columns.
WAIT_FOR_RETRACE = 4

;; Sounds the speaker.
BELL = 7

;; Goes back a column.
BACKSPACE = 8

;; In <EgaState>: the display in use is the other adapter's.
OTHER_ADAPTER = 8

;; Goes to the next line.
LINE_FEED = 10

;; The mode numbers that <LoadCharacterSet> uses, first the one with a color monitor's signals, and then the one with a
;; monochrome monitor's. Neither shows a picture, and what is written goes to plane 2 alone.
LOADING_MODES = 11

;; Goes to the line's start.
CARRIAGE_RETURN = 13

;; Bit 0, graphics; 1, the monochrome monitor's attributes; 2, the line characters' ninth dot is their eighth again; 3,
;; the attribute's bit 7 blinks.
;; Also: P_MODE (EGATR84)
ATTRIBUTE_MODE = 16

;; For <WRITE_FUNCTION>: the exclusive or with what is there.
XOR_WITH_MEMORY = 24

;; In <Equipment>: the first display is a color one with 80 columns.
DISPLAY_COLOR_80 = 32

;; Added to a register's number: the picture is on.
PICTURE_ON = 32

;; In <Equipment>: the first display.
DISPLAY_BITS = 48

;; In <Equipment>: the first display is a monochrome one.
DISPLAY_MONOCHROME = 48

;; All of them.
VALUES_SIZE = 64

;; In <EgaState>: the EGA's memory: 0, 64K; $20, 128K; $40, 192K; $60, 256K.
MEMORY_BITS = 96

;; In <RestartFlag>: the machine starts again without the memory tests.
WARM_START = 4660

;; The segment that the planes are in, in the EGA's own graphics modes and while characters are loaded.
PLANES_SEGMENT = 40960

;; The segment that the ROM is in.
EGA_SEGMENT = 49152

;; The address of the segment that the ROM is in. A label less this is its offset there.
EGA_BASE = 786432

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

;; Interrupt $1F: the shapes of characters 128 to 255 in the CGA's graphics modes, 8 bytes each.
;; Also: EXT_PTR (EGATR84)
UpperFontVector = $7C

;; Interrupt $42: the PC's own display services, which the EGA's take the place of, for the other display adapter.
;; Also: PLANAR_VIDEO (EGATR84)
OtherDisplayVector = $0108

;; Interrupt $43: the shapes of the characters in the graphics modes, all 256 of them, or in the CGA's modes the first
;; 128.
;; Also: GRX_SET (EGATR84)
FontVector = $010C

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

;; Which bits of a byte the second graphics controller has.
;; Also: GRAPH_2_POS (EGATR84)
GraphicsPosition2 = $03CA

;; Which bits of a byte the first graphics controller has.
;; Also: GRAPH_1_POS (EGATR84)
GraphicsPosition1 = $03CC

;; The graphics controllers: a register's number. Its value goes to the next port.
;; Also: GRAPH_ADDR (EGATR84)
GraphicsController = $03CE

;; The CRT controller with a color monitor, or a CGA's 6845: a register's number. Its value goes to the next port.
;; Also: CRTC_ADDR (EGATR84)
ColorCrtc = $03D4

;; A CGA's mode register.
ColorModePort = $03D8

;; The status with a color monitor, or a CGA's: bit 0, the picture is off; 1, the light pen's trigger; 2, its switch is
;; open; 3, the vertical retrace; and on the EGA 4 and 5, two of the attribute controller's outputs. When written, bits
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

;; What the PC's BIOS of October 1982 looks for from $C0000 to $C7FFF to find a display adapter's ROM: these two bytes,
;; and then the ROM's size in units of 512 bytes. All its bytes must add up to 0. <Checksum> makes them.
Signature = $C0000

;; Where the PC's BIOS calls the ROM, with a far call.
;; Out: BP = 0, or 1 when a test failed
;; Also: VIDEO_SETUP (EGATR84)
StartAdapter = $C0003

;; The ROM's part number, the copyright and the date.
PartNumber = $C0005

;; Takes the display's interrupts over, reads the switches, sets a mode on each display and tests the EGA.
;; Out: BP = 0, or 1 when a test failed
;; Also: L1 (EGATR84)
SetUpAdapter = $C002D

;; Ends <StartAdapter>.
;; Also: SKIP (EGATR84)
ReturnToStartup = $C0091

;; Reads a switch.
;; In: AL = what goes to <MiscellaneousOutput>, whose bits 2 and 3 choose the switch; DX = its port
;; Out: AL = 8, or 0
;; Keeps: DX
;; Also: POR_1 (EGATR84)
ReadSwitch = $C0092

;; Reads the four switches. Bit 0 of what goes to the port keeps the CRT controller at $3D4.
;; Out: BL = the switches in bits 0 to 3, the other bits 0
;; Also: RD_SWS (EGATR84)
ReadSwitches = $C009B

;; Reads the feature connector's two inputs, twice: with its outputs 1, and with 2.
;; Out: AL = the first two in bits 4 and 5, the second two in bits 6 and 7, the other bits 0
;; Also: F_BTS (EGATR84)
ReadFeatures = $C00CE

;; Sets a mode on each of the two displays, as the EGA's switches say. The one that is set last is the first display,
;; which the machine then uses.
;; In: BL = the switches in bits 0 to 3
;; Also: MK_ENV (EGATR84)
SetUpDisplays = $C00F3

;; What <SaveTable> points to until a program changes it. Each entry is an address, the offset first, or 0 when there is
;; no such table:
;;
;; - The modes' values, as <ModeTables>.
;; - 17 bytes in RAM where the BIOS writes the palette whenever it changes, with the border's color at the end.
;; - A font for text: its height, the block, the characters, the first one, the address, the rows, and then the modes
;;   that it is for, with $FF at the end.
;; - A font for graphics: the rows, its height, the address, and then the modes that it is for, with $FF at the end.
;; - Three that aren't used.
;; Also: SAVE_TBL (EGATR84)
DefaultSaveTable = $C010C

;; What <SetUpDisplays> jumps to, by the switches. The last four settings aren't used.
;; Also: T5 (EGATR84)
DisplaySetups = $C0128

;; Makes the first display a color one with 40 columns, and sets mode 1.
;; Also: ENV_X (EGATR84)
StartColor40 = $C0148

;; Makes the first display a color one with 80 columns, and sets mode 3.
;; Also: ENV_0 (EGATR84)
StartColor80 = $C0158

;; Makes the first display a monochrome one, and sets mode 7.
;; Also: ENV_3 (EGATR84)
StartMonochrome = $C0168

;; Switches 0: an MDA, and the EGA with a color monitor in 40 columns.
;; In: AH = $FD, the mask that turns <MONOCHROME_MONITOR> off
;; Also: PST_0 (EGATR84)
MdaThenEga40 = $C0173

;; Switches 1 and 2: an MDA, and the EGA with a color monitor in 80 columns.
;; In: AH = $FD
;; Also: PST_1 (EGATR84), PST_2 (EGATR84)
MdaThenEga80 = $C017E

;; Switches 3: an MDA, and the EGA with an Enhanced Color Display in its 350 lines, which <IsEnhanced> tells.
;; In: AH = $FD
;; Also: PST_3 (EGATR84)
MdaThenEnhanced = $C0189

;; Switches 4: a CGA in 40 columns, and the EGA with a monochrome monitor.
;; In: AH = $FD
;; Also: PST_4 (EGATR84)
Cga40ThenEga = $C0194

;; Switches 5: a CGA in 80 columns, and the EGA with a monochrome monitor.
;; In: AH = $FD
;; Also: PST_5 (EGATR84)
Cga80ThenEga = $C01A8

;; Switches 6: the EGA with a color monitor in 40 columns, and an MDA.
;; In: AH = $FD
;; Also: PST_6 (EGATR84)
Ega40ThenMda = $C01BC

;; Switches 7 and 8: the EGA with a color monitor in 80 columns, and an MDA.
;; In: AH = $FD
;; Also: PST_7 (EGATR84), PST_8 (EGATR84)
Ega80ThenMda = $C01C7

;; Switches 9: the EGA with an Enhanced Color Display in its 350 lines, and an MDA.
;; In: AH = $FD
;; Also: PST_9 (EGATR84)
EnhancedThenMda = $C01D2

;; Switches 10: the EGA with a monochrome monitor, and a CGA in 40 columns.
;; In: AH = $FD
;; Also: PST_A (EGATR84)
EgaThenCga40 = $C01DD

;; Switches 11: the EGA with a monochrome monitor, and a CGA in 80 columns.
;; In: AH = $FD
;; Also: PST_B (EGATR84)
EgaThenCga80 = $C01F1

;; Switches 12 to 15: no mode is set.
;; Also: PST_OUT (EGATR84)
NoDisplays = $C0204

;; Looks for a CRT controller: writes $7F to a register of it and reads it back.
;;
;; It never finds one. <ReadCursorHigh> gives the port's high byte back in AH, so AX is at best $037F, and it is
;; compared with $007F. So <TestAdapters> goes on to the EGA at once, and all of <TestOtherAdapter> is never run.
;; In: AX = the controller's first port
;; Out: AX = 0; it should be 1 when there is one
;; Keeps: BX, DX
;; Also: CD_PRESENCE_TST (EGATR84)
FindAdapter = $C0205

;; Reads the high byte of the cursor's address from a CRT controller.
;; In: AX = the controller's first port
;; Out: AL = the byte, AH = the port's high byte
;; Keeps: BX, CX, DX
;; Also: RD_CURSOR (EGATR84)
ReadCursorHigh = $C022C

;; Writes $7F as the high byte of the cursor's address.
;; In: AX = the controller's first port
;; Keeps: AX, BX, CX, DX
;; Also: WR_CURSOR (EGATR84)
WriteCursorHigh = $C0236

;; Tests the other display adapter, if there is one, and then the EGA.
;; Out: BP = 0, or 1 when a test of the EGA failed
;; Also: POST (EGATR84)
TestAdapters = $C0244

;; Tests an MDA or a CGA, as the PC's BIOS tests its first display: the memory, a bar at the top of the screen, and the
;; two signals in the status. A fault only sounds, a long beep and two short ones. <FindAdapter> keeps it from ever
;; running.
;; In: AH = <DISPLAY_MONOCHROME> for an MDA, <DISPLAY_COLOR_80> for a CGA; DS = 0
;; Also: OVER (EGATR84)
TestOtherAdapter = $C0270

;; Tests 16K of memory, as <TestMemory> does. Nothing calls it.
;; In: DS = the memory's segment, ES = the same
;; Out: zero = clear, AL = the bits that were wrong
;; Also: STGTST (EGATR84)
TestMemory16K = $C02DC

;; Tests memory: fills it with $AA, and goes over it down and up by turns, reading what the last pass wrote and writing
;; something else.
;;
;; It ends only at a fault. In the PC's BIOS, which has the same test, `PassUp` gives DX new bytes to write, 1 and 0,
;; and the pass that reads 0 is the last. That instruction is missing here, so the bytes go on being $55 and $FF. No
;; machine comes to it, as <TestOtherAdapter> is never run.
;; In: CX = the number of bytes, DS = the memory's segment, ES = the same
;; Out: zero = clear, AL = the bits that were wrong
;; Also: STGTST_CNT (EGATR84)
TestMemory = $C02DF

;; Tests the EGA's signals in mode 7, or in mode 1 with a color monitor: that the vertical retrace comes and goes, how
;; many lines there are, how long a picture takes, and that the attribute controller gives out what is on the screen.
;; The memory comes next. A fault sounds a long beep and three short ones.
;;
;; Each fault puts a number in BL, 0 to 7 or $10 and $20 with the outputs that were read, but nothing uses it:
;; <ErrorBeep> changes BL.
;; Out: BP = 0, or 1 when a test failed
;; Also: POD14 (EGATR84)
TestEga = $C0317

;; Tests the EGA's memory, a plane at a time, and finds how much there is. Then the displays get their modes again. A
;; fault sounds a long beep and three short ones.
;; Out: BP = 0, or 1 when the memory failed
;; Also: MEM_TEST (EGATR84)
TestEgaMemory = $C0480

;; Sounds a fault of the EGA's memory and ends <TestEgaMemory>.
;; Out: BP = 1
;; Also: EGA_MEM_ERROR (EGATR84)
EgaMemoryFault = $C05CD

;; Tests the plane that is chosen, and adds its size to the total.
;; In: BP = <TestEgaMemory>'s numbers, where the word at BP+2 is the total and the one at BP+4 is the plane's size
;; Out: AH = 0 when it is good
;; Also: MEMORY_OK (EGATR84)
TestPlane = $C05D9

;; Tests the chosen plane, and leaves it full of zeros: every value in its first byte, and then $AA55 and $55AA in all
;; its words. A machine that starts again only gets the zeros.
;; In: CX = the number of words, ES = the segment
;; Out: AH = 0 when it is good
;; Also: PODSTG (EGATR84)
TestWords = $C05FB

;; Finds how much memory the chosen plane has, 16K at a time up to 64K, and fills it with zeros.
;;
;; When the first word already fails, AX has its wrong bits, so a fault that is only in the low byte leaves AH at 0,
;; with no memory counted. <TestWords> then finds it, unless the machine only starts again.
;; In: DS = <PLANES_SEGMENT>, BP = <TestEgaMemory>'s numbers, where the word at BP+4 is 0 and gets the size in units of
;;     1024 bytes
;; Out: AH = 0 when there is any memory
;; Also: HOW_BIG (EGATR84)
FindSize = $C068F

;; Sounds a fault: long beeps, and then short ones.
;; In: DH = the long beeps, DL = the short ones
;; Keeps: SI, DI, BP, DS, ES
;; Also: ERR_BEEP (EGATR84)
ErrorBeep = $C06C8

;; What <DisplayServices> jumps to, by AH.
;; Also: T2 (EGATR84)
DisplayFunctions = $C06EF

;; The values of modes 0 to 16, <VALUES_SIZE> bytes each.
;; Also: VIDEO_PARMS (EGATR84)
ModeTables = $C0717

;; The values of modes 15 and 16 with more than 64K.
;; Also: BASE_2 (EGATR84)
LargeMemoryModes = $C0B57

;; The values of modes 0 to 3 with 350 lines, for an Enhanced Color Display.
;; Also: BASE_3 (EGATR84)
EnhancedModes = $C0BD7

;; Interrupt $10: the display's services, for the EGA and for the other display adapter, as <Equipment> says which is in
;; use. Each gets the caller's AX, BX, CX, DX and BP, ES too, and 0 in DS. They end at <ReturnFromDisplay>, or by
;; themselves when they have something to give back in a register other than AX, as each says. An AH above $13 goes to
;; the PC's own services.
;; In: AH = 0 to set a mode, 1 to set the cursor's shape, 2 to move the cursor, 3 to read where it is, 4 to read the
;;     light pen, 5 to show a page, 6 to scroll up, 7 to scroll down, 8 to read a character, 9 to write one with its
;;     attribute, 10 to write one alone, 11 to set colors, 12 to write a dot, 13 to read a dot, 14 to write like a
;;     terminal, 15 to read the mode, $10 to set the palette, $11 for the characters' shapes, $12 for the EGA's state or
;;     another printing of the screen, $13 to write a string
;; Keeps: SI, DI, DS
;; Also: COMBO_VIDEO (EGATR84)
DisplayServices = $C0CD7

;; Sets DS to 0, where the variables are.
;; Out: DS = 0
;; Keeps: AX, BX, CX, DX, SI, DI, BP, ES
;; Also: DDS (EGATR84)
SetDataSegment = $C0CFE

;; Finds the status port that goes with <CrtcPort>.
;; Out: DX = <ColorStatus> or <MonochromeStatus>
;; Keeps: AX, BX, CX, SI, DI, BP, DS, ES
;; Also: WHAT_BASE (EGATR84)
LoadStatusPort = $C0D05

;; Writes a register of the sequencer, a graphics controller or a CRT controller: its number to a port, and its value to
;; the next.
;; In: AH = the register, AL = the value, DX = the first port
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
;; Also: OUT_DX (EGATR84)
OutIndexed = $C0D15

;; Writes a port, for <Beep>. The call and the return give the timer time.
;; In: AL = the value, DX = the port
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
;; Also: BP_1 (EGATR84)
OutForBeep = $C0D1E

;; Sounds the speaker, at 1193182 / $533 = 896 Hz.
;; In: BL = how long, in units of 65536 loops
;; Out: BL = 0, CX = 0
;; Keeps: DX, SI, DI, BP, DS, ES
;; Also: BEEP (EGATR84)
Beep = $C0D20

;; Finds the modes' values, the first table that <SaveTable> has.
;; Out: ES:BX = the values, DS = 0
;; Keeps: AX, CX, DX, SI, DI, BP
;; Also: SET_BASE (EGATR84)
LoadModeTables = $C0D4F

;; Finds the values of the mode in <DisplayMode>. Modes 15 and 16 have others with more than 64K, and modes 0 to 3 with
;; an Enhanced Color Display.
;; Out: ES:BX = the mode's <VALUES_SIZE> bytes, DS = 0
;; Keeps: CX, DX, SI, DI, BP
;; Also: MAKE_BASE (EGATR84)
FindModeValues = $C0D5A

;; Writes a mode's values to the EGA's registers. The picture stays off until <ShowPicture>.
;; In: DisplayMode = the mode
;; Out: DS = 0, CursorShape = the cursor's lines that the mode's values have
;; Also: SET_REGS (EGATR84)
SetRegisters = $C0DAB

;; Clears the display's memory after a mode is set, unless the program asked to keep it: with spaces in the text modes,
;; or zeros. In the EGA's own graphics modes the four planes are cleared together.
;; In: DS = 0
;; Also: BLANK (EGATR84)
ClearMemory = $C0E55

;; Calls <ShowPicture>.
;; Also: PH_5 (EGATR84)
ShowPictureAgain = $C0E96

;; Tells whether the switches say that the EGA has an Enhanced Color Display and is to use its 350 lines for text.
;; Out: carry = set when it does
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
;; Also: BRST_DET (EGATR84)
IsEnhanced = $C0E9A

;; Interrupt $10, AH = 0: sets a mode, on the EGA or on the other adapter. The first display in <Equipment> and the
;; EGA's monitor say which: a monochrome one is the EGA's when it has such a monitor, and a color one when it hasn't. A
;; mode for the other adapter goes to the PC's own services.
;; In: AL = the mode, with bit 7 set to keep what is in the memory
;; Also: AH0 (EGATR84)
SetMode = $C0EB3

;; What a CGA's mode register has in modes 0 to 6, and an MDA's in mode 7.
;; Also: COMPAT_MODE (EGATR84)
ModeRegisters = $C10C8

;; Changes the cursor's last line to what the EGA needs, which is the line after it, or 0 when the cursor goes to the
;; character's last line and starts below its first.
;; In: CH = the first line, CL = the last one
;; Out: CL = where the cursor ends
;; Keeps: AX, BX, DX, SI, DI, BP, DS, ES
;; Also: CALC_CURSOR (EGATR84)
FindCursorEnd = $C10D0

;; Interrupt $10, AH = 1: sets the cursor's lines. Programs give them for a CGA's characters of 8 lines. In modes 0 to 3
;; with an Enhanced Color Display, a line below the fifth is moved down by five, to fit characters of 14.
;; In: CH = the first line, and $20 for no cursor; CL = the last line
;; Also: AH1 (EGATR84)
SetCursorShape = $C10EF

;; Writes two registers of the CRT controller, one after the other.
;; In: AH = the first register, CH = its value, CL = the second one's
;; Out: AH = the second register, AL = its value, DX = <CrtcPort>
;; Keeps: BX, CX, SI, DI, BP, DS, ES
;; Also: M16 (EGATR84)
WriteCrtcPair = $C1135

;; Finds a character's place in a page of text.
;; In: AH = the row, AL = the column
;; Out: AX = the offset in bytes
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
;; Also: POSITION (EGATR84)
FindCharacter = $C1146

;; Interrupt $10, AH = 2: moves a page's cursor.
;; In: BH = the page, DH = the row, DL = the column
;; Also: AH2 (EGATR84)
MoveCursor = $C1157

;; Moves a page's cursor, on the screen too when the page is shown.
;; In: BH = the page, DH = the row, DL = the column
;; Also: SET_CPOS (EGATR84)
StoreCursor = $C115D

;; Moves the cursor on the screen.
;; In: AH = the row, AL = the column
;; Out: CX = its address, in characters
;; Also: M18 (EGATR84)
ShowCursor = $C1175

;; Interrupt $10, AH = 3: reads where a page's cursor is, and the cursor's shape.
;; In: BH = the page
;; Out: DH = the row, DL = the column, CH = the first line, CL = the last one
;; Also: AH3 (EGATR84)
ReadCursor = $C1186

;; Interrupt $10, AH = 4: reads where the light pen is. On the other adapter, the PC's own services do it.
;; Out: AH = 1 when the pen saw the screen, 0 when not; and then DH = the character's row, DL = its column, BX = the
;;     dot's column, and CX = the line, but in modes 4 to 6, and on the other adapter, CH = the line
;; Also: AH4 (EGATR84)
ReadPen = $C119D

;; How many characters late the pen's address is, by mode.
;; Also: V1 (EGATR84)
PenDelays = $C11C1

;; Reads the light pen on the EGA. It ends <ReadPen>, and gives what that says.
;; Also: READ_LPEN (EGATR84)
ReadEgaPen = $C11DB

;; Interrupt $10, AH = 5: shows a page.
;; In: AL = the page
;; Also: AH5 (EGATR84)
ShowPage = $C12A4

;; Makes the number of rows to scroll 0, which blanks the window, when it is all the rows that the window has.
;; In: AL = the rows to scroll, CH = the window's first row, DH = its last
;; Out: AL = the rows, or 0
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
;; Also: FLTA (EGATR84)
CheckLines = $C12D1

;; Copies lines of dots in the planes, one after the other down the screen.
;; In: DS:SI = where from, ES:DI = where to, CX = the lines, DL = the bytes in one
;; Out: SI = the line after the last one copied, DI = the line after the last one written
;; Keeps: AX, BX, DX, BP, DS, ES
;; Also: CRANK (EGATR84)
CopyLinesUp = $C12E0

;; Copies lines of dots in the planes, one after the other up the screen. The direction flag is set.
;; In: DS:SI = the end of the line to copy, ES:DI = the end of where it goes, CX = the lines, DL = the bytes in one
;; Out: SI = the line before the last one copied, DI = the line before the last one written
;; Keeps: AX, BX, DX, BP, DS, ES
;; Also: CRANK_4 (EGATR84)
CopyLinesDown = $C12FE

;; Fills a line of dots in the planes with a color.
;; In: ES:DI = where it starts, or ends when the direction flag is set; DL = its bytes; DH = the color
;; Keeps: BX, DX, SI, DI, BP, DS, ES
;; Also: PART_1 (EGATR84)
FillLine = $C131C

;; Lets the processor write all four planes.
;; Keeps: BX, CX, SI, DI, BP, DS, ES
;; Also: BLNK_2 (EGATR84)
ChooseAllPlanes = $C1348

;; Fills rows of characters in the planes with a color, going down.
;; In: ES:DI = the first line, BL = the rows, BH = the color, DL = the bytes in a line
;; Keeps: SI, BP, DS, ES
;; Also: BLNK_3 (EGATR84)
FillRowsDown = $C1353

;; Fills rows of characters in the planes with a color, going up. The direction flag is set.
;; In: ES:DI = the end of the last line, BL = the rows, BH = the color, DL = the bytes in a line
;; Keeps: SI, BP, DS, ES
;; Also: BLNK_4 (EGATR84)
FillRowsUp = $C137B

;; Scrolls a window up in the modes that a CGA or an MDA has too, on whichever adapter is in use.
;; In: AH = the mode, AL = the rows to scroll or 0 to blank the window, BH = the attribute for the new rows, CH and CL =
;;     the first row and column, DH and DL = the last ones, DS = 0
;; Also: SCROLL_UP (EGATR84)
ScrollTextUp = $C13A3

;; Turns a CGA's picture on again, after <FindWindow> turned it off, and ends the service.
;; Also: N5 (EGATR84)
EndTextScroll = $C13DA

;; Makes the rows to blank all those of the window, for <ScrollTextUp>.
;; In: DH = the window's rows
BlankAllUp = $C13EE

;; Finds a window's place in the memory, its size, and how far to move. On a CGA in 80 columns, it waits for the
;; vertical retrace and turns the picture off.
;; In: AH and AL = the row and column to start from, BL = the rows to scroll, CH and CL = the window's first row and
;;     column, DH and DL = its last ones, DS = 0, ES = the display's memory
;; Out: zero = set when BL is 0, AX = the bytes that BL's rows are, SI = DI = the address, DH = the window's rows, DL =
;;     its columns, CH = 0, BP = the bytes in a row, DS = ES
;; Also: SCROLL_POSITION (EGATR84)
FindWindow = $C13F2

;; Copies a row of a window of text.
;; In: DS:SI = where from, ES:DI = where to, DL = the columns, CH = 0
;; Keeps: AX, BX, DX, SI, DI, BP, DS, ES
;; Also: N10 (EGATR84)
CopyRow = $C1432

;; Fills a row of a window of text.
;; In: AX = the character and the attribute, ES:DI = the row, DL = the columns, CH = 0
;; Keeps: AX, BX, DX, SI, DI, BP, DS, ES
;; Also: N11 (EGATR84)
FillRow = $C143B

;; Scrolls a window down in the text modes. The window is gone over from its last character to its first.
;; In: AL = the rows to scroll or 0 to blank the window, BH = the attribute for the new rows, CH and CL = the first row
;;     and column, DH and DL = the last ones, DS = 0
;; Also: SCROLL_DOWN (EGATR84)
ScrollTextDown = $C1442

;; Scrolls a window up in modes 4 to 6. The even lines and the odd ones have 8K of the memory each.
;; In: AL = the rows to scroll or 0 to blank the window, BH = the byte for the new rows, CH and CL = the first row and
;;     column, DH and DL = the last ones, DS = 0, ES = the display's memory
;; Also: GRAPHICS_UP (EGATR84)
ScrollCgaUp = $C1474

;; Copies an even line and the odd one after it, in modes 4 to 6.
;; In: DS:SI = where from, ES:DI = where to, DL = the bytes, CH = 0
;; Out: SI = $2000 more, at the odd line, DI = the same more
;; Keeps: AX, BX, DX, BP, DS, ES
;; Also: R17 (EGATR84)
CopyLinePair = $C14CD

;; Fills an even line and the odd one after it, in modes 4 to 6.
;; In: AL = the byte, ES:DI = the line, DL = the bytes, CH = 0
;; Out: DI = $2000 more, at the odd line
;; Keeps: AX, BX, DX, SI, BP, DS, ES
;; Also: R18 (EGATR84)
FillLinePair = $C14E6

;; Tells whether the EGA has more than 64K. With 64K, modes 15 and 16 have only two planes, each made of a pair, with
;; the even addresses in one and the odd ones in the other.
;; Out: carry = set when it has more
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
;; Also: MEM_DET (EGATR84)
HasLargeMemory = $C14F7

;; Goes to <ScrollTextUp>, which is too far for the jump in <ScrollUp>.
;; Also: SC_2 (EGATR84)
ToScrollTextUp = $C150B

;; Interrupt $10, AH = 6: scrolls a window up.
;; In: AL = the rows to scroll or 0 to blank the window, BH = the attribute or the color for the new rows, CH and CL =
;;     the first row and column, DH and DL = the last ones
;; Also: AH6 (EGATR84)
ScrollUp = $C150E

;; Finds how the graphics controllers are to copy: in write mode 1, a byte that is read goes from the four planes to the
;; four planes.
;; In: AH = the mode
;; Out: DX = <PLANES_SEGMENT>, BP = the register and its value for <OutIndexed>
;; Keeps: AX, BX, CX, SI, DI, DS, ES
;; Also: GR_ST_1 (EGATR84)
ChooseCopyMode = $C1522

;; Scrolls a window up in the EGA's own graphics modes. It ends <ScrollUp>.
;; In: AH = the mode, AL = the rows to scroll or 0 to blank the window, BH = the color for the new rows, CH and CL = the
;;     first row and column, DH and DL = the last ones
;; Also: GRAPHICS_UP_2 (EGATR84)
ScrollPlanesUp = $C1536

;; Goes to <ScrollTextDown>, for the jumps in <ScrollDown>.
;; Also: SC_3 (EGATR84)
ToScrollTextDown = $C15AD

;; Interrupt $10, AH = 7: scrolls a window down. In modes 4 to 6, the PC's own services do it.
;; In: AL = the rows to scroll or 0 to blank the window, BH = the attribute or the color for the new rows, CH and CL =
;;     the first row and column, DH and DL = the last ones
;; Also: AH7 (EGATR84)
ScrollDown = $C15B0

;; Scrolls a window down in the EGA's own graphics modes, from its last byte to its first. It ends <ScrollDown>.
;; In: AH = the mode, AL = the rows to scroll or 0 to blank the window, BH = the color for the new rows, CH and CL = the
;;     first row and column, DH and DL = the last ones
;; Also: GRAPHICS_DN_2 (EGATR84)
ScrollPlanesDown = $C15D2

;; Finds the address of the character at a page's cursor, in the text modes.
;; In: BH = the page, DS = 0
;; Out: BX = the address, AX = the cursor's offset in its page, CX = 0
;; Keeps: DX, DI, BP, DS, ES
;; Also: FIND_POSITION (EGATR84)
FindTextAddress = $C1651

;; Makes a word of eight dots of a color, for modes 4 and 5.
;; In: BL = the color, 0 to 3
;; Out: BX = the dots
;; Keeps: CX, DX, SI, DI, BP, DS, ES
;; Also: S19 (EGATR84)
ExpandColor = $C166D

;; Makes two bits of each of a byte's, as modes 4 and 5 have two for a dot.
;; In: AL = the byte
;; Out: AX = the 16 bits
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
;; Also: S21 (EGATR84)
DoubleDots = $C1682

;; Finds the place of page 0's cursor in modes 4 to 6.
;; Out: AX = the offset of the character's first line, which modes 4 and 5 double
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
;; Also: S26 (EGATR84)
FindCgaCursor = $C16A4

;; Finds a character's place in modes 4 to 6: each row has four even lines of <Columns> bytes, or twice that in modes 4
;; and 5, and the odd ones are elsewhere.
;; In: AH = the row, AL = the column
;; Out: AX = the offset of the character's first line, which modes 4 and 5 double
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
;; Also: GRAPH_POSN (EGATR84)
FindCgaPlace = $C16A7

;; Finds the place of a page's cursor in the EGA's own graphics modes.
;; In: BH = the page
;; Out: AX = the offset of the character's first line
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
;; Also: GR_CUR (EGATR84)
FindPlanesCursor = $C16BA

;; Finds a character's place in the EGA's own graphics modes.
;; In: BH = the page, AH = the row, AL = the column
;; Out: AX = the offset of the character's first line
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
;; Also: GRX_PSN (EGATR84)
FindPlanesPlace = $C16C6

;; Puts the memory of the modes that a CGA or an MDA has too in ES.
;; Out: ES = $B800, or $B000 when the first display is a monochrome one; SI = the same
;; Keeps: AX, BX, CX, DX, BP, DS
;; Also: MK_ES (EGATR84)
ChooseMemory = $C16EB

;; Reads the character at a page's cursor, in the text modes. It ends <ReadCharacter>.
;; In: BH = the page
;; Out: AL = the character, AH = its attribute
;; Also: READ_AC_CURRENT (EGATR84)
ReadText = $C1701

;; Reads eight dots of modes 4 and 5 as a character's line: a dot of any color but 0 is a 1.
;; In: DS:SI = the two bytes, SS:BP = where the line goes
;; Out: BP = the next byte
;; Keeps: BX, SI, DI, DS, ES
;; Also: S23 (EGATR84)
ReadColorByte = $C1728

;; Reads the character at page 0's cursor in modes 4 to 6, by comparing its dots with the shapes of all 256. It ends
;; <ReadCharacter>.
;; Out: AL = the character, or 0 when nothing is like it
;; Also: GRAPHICS_READ (EGATR84)
ReadCgaCharacter = $C1745

;; Goes to <ReadText>, for the jumps in <ReadCharacter>.
;; Also: AH8S (EGATR84)
ToReadText = $C17CF

;; Interrupt $10, AH = 8: reads the character at a page's cursor.
;; In: BH = the page
;; Out: AL = the character, or 0 when no shape is like the dots; AH = the attribute in the text modes
;; Also: AH8 (EGATR84)
ReadCharacter = $C17D2

;; Reads the character at a page's cursor in modes 15 and 16 with 64K, where a plane is a pair, by comparing its dots
;; with the shapes. It ends <ReadCharacter>.
;; In: BH = the page
;; Out: AL = the character, or 0 when nothing is like it
;; Also: GRX_RD1 (EGATR84)
ReadPairedPlanes = $C17FE

;; Reads the character at a page's cursor in the EGA's own graphics modes, by comparing its dots with the shapes. It
;; ends <ReadCharacter>.
;; In: BH = the page
;; Out: AL = the character, or 0 when nothing is like it
;; Also: GRX_RD2 (EGATR84)
ReadPlanes = $C183F

;; Looks for a shape in the set at <FontVector>, for <ReadPlanes> and <ReadPairedPlanes>, and ends the service.
;; In: AX and DX = what <OutIndexed> writes to end read mode 1, BX = the character's lines, which are the last BX bytes
;;     on the stack, BP = the byte after them, DS = 0
;; Out: AL = the character, or 0 when nothing is like it
;; Also: GRX_RECG (EGATR84)
RecognizeCharacter = $C1870

;; Interrupt $10, AH = 9: writes a character, with its attribute, from a page's cursor on. The cursor stays.
;; In: AL = the character, BH = the page, BL = the attribute, or in the graphics modes the color, with bit 7 set for an
;;     exclusive or with what is there; CX = how many
;; Also: AH9 (EGATR84)
WriteWithAttribute = $C1899

;; Interrupt $10, AH = 10: writes a character from a page's cursor on, and leaves the attributes as they are. The cursor
;; stays.
;; In: AL = the character, BH = the page, BL = in the graphics modes the color, with bit 7 set for an exclusive or with
;;     what is there; CX = how many
;; Also: AHA (EGATR84)
WriteCharacter = $C18DD

;; Writes a character in the graphics modes. It ends <WriteWithAttribute> and <WriteCharacter>.
;; In: AH = the mode, AL = the character, BH = the page, BL = the color, with bit 7 set for an exclusive or; CX = how
;;     many, DS = 0
;; Also: GRAPHICS_WRITE (EGATR84)
WriteInGraphics = $C1920

;; Writes a character in the EGA's own graphics modes. It ends <WriteInGraphics>.
;; In: AH = the mode, AL = the character, BH = the page, BL = the color, with bit 7 set for an exclusive or; CX = how
;;     many, DS = 0
;; Also: GRX_WRT (EGATR84)
WriteInPlanes = $C19D7

;; Interrupt $10, AH = 11: sets the background and the border as a CGA's color register would, or colors 1 to 3 in the
;; graphics modes. In a monochrome mode it does nothing, and for a CGA the PC's own services do it.
;; In: BH = 0 for the background and the border, else for the set; BL = the color, 0 to 31, or the set, 0 or 1
;; Also: AHB (EGATR84)
SetColors = $C1A75

;; Finds a dot in the EGA's own graphics modes.
;; In: AX = the line, CX = the column, BH = the page
;; Out: BX = the byte's offset, AL = the dot's bit, CL = its number from the left, CH = the column's high byte
;; Keeps: SI, DI, BP, DS, ES
;; Also: DOT_SUP_1 (EGATR84)
FindDotInPlanes = $C1B60

;; Finds a dot in modes 4 to 6.
;; In: DX = the line, CX = the column, AL = a color
;; Out: SI = the byte's offset, AH = the dot's bits, CL = how far they are from the left, DH = the bits in a dot, AL =
;;     the color moved to the left end
;; Keeps: BX, DI, BP, DS, ES
;; Also: R3 (EGATR84)
FindCgaDot = $C1B88

;; Interrupt $10, AH = 12: writes a dot.
;; In: AL = the color, with bit 7 set for an exclusive or with what is there; DX = the line, CX = the column, BH = the
;;     page in the EGA's own modes
;; Also: AHC (EGATR84)
WriteDot = $C1BCB

;; Writes a dot in the EGA's own graphics modes. It ends <WriteDot>.
;; In: AL = the color, with bit 7 set for an exclusive or; DX = the line, CX = the column, BH = the page
;; Also: WRITE_DOT_2 (EGATR84)
WriteDotInPlanes = $C1BFC

;; Finds a dot in the planes, to read it with <ReadPlaneDot>.
;; In: DX = the line, CX = the column, BH = the page
;; Out: ES:BX = the byte, CH = how far the dot is from the right, AL = 0, DX = 0
;; Keeps: SI, DI, BP, DS
;; Also: RD_S (EGATR84)
StartReadDot = $C1C72

;; Reads a dot from one plane.
;; In: AL = the plane, ES:BX = the byte, CH = how far the dot is from the right
;; Out: AH = the bit
;; Keeps: AL, BX, DX, SI, DI, BP, DS, ES
;; Also: RD_1S (EGATR84)
ReadPlaneDot = $C1C89

;; Interrupt $10, AH = 13: reads a dot.
;; In: DX = the line, CX = the column, BH = the page in the EGA's own modes
;; Out: AL = the color
;; Also: AHD (EGATR84)
ReadDot = $C1C9F

;; Reads a dot in the EGA's own graphics modes. It ends <ReadDot>.
;; In: DX = the line, CX = the column, BH = the page
;; Out: AL = the color
ReadDotInPlanes = $C1CBE

;; Interrupt $10, AH = 14: writes a character on the page that is shown, and moves the cursor on, as a terminal does.
;; The screen scrolls when it is full.
;; In: AL = the character; BL = its color, in the graphics modes
;; Keeps: AL
;; Also: AHE (EGATR84)
WriteTerminal = $C1D01

;; Interrupt $10, AH = 15: reads the mode.
;; Out: AL = the mode, with bit 7 set when the EGA's last mode was set without clearing the memory; AH = the columns, BH
;;     = the page shown
;; Also: AHF (EGATR84)
ReadMode = $C1D85

;; Writes a register of the attribute controller during the vertical retrace, and leaves the picture on. Interrupts are
;; on after it.
;; In: AH = the register, AL = the value
;; Out: AL = <PICTURE_ON>, DX = <AttributeController>
;; Keeps: AH, BX, CX, SI, DI, BP, DS, ES
;; Also: PAL_SET (EGATR84)
WriteAttributeRegister = $C1D9F

;; Turns the picture on.
;; Out: AL = <PICTURE_ON>, DX = <AttributeController>
;; Keeps: AH, BX, CX, SI, DI, BP, DS, ES
;; Also: PAL_ON (EGATR84)
ShowPicture = $C1DB7

;; Makes the attribute controller take a register's number next.
;; Out: DX = the status port, AL = the status
;; Keeps: AH, BX, CX, SI, DI, BP, DS, ES
;; Also: PAL_INIT (EGATR84)
ResetAttributes = $C1DC0

;; Interrupt $10, AH = $10: sets a palette register, the border, both together, or what an attribute's bit 7 does. The
;; colors go to a program's copy of the palette too. It does nothing while the MDA is in use.
;; In: AL = 0 to set a register: BL = which, BH = the color; 1 to set the border: BH = the color; 2 to set all: ES:DX =
;;     the 16 colors and the border's; 3 for bit 7: BL = 0 for bright backgrounds, 1 for blinking
;; Also: AH10 (EGATR84)
SetPalette = $C1DC5

;; Loads shapes for the text modes into plane 2. The EGA goes into <LOADING_MODES> for it, which changes its registers:
;; the mode's own must be written afterwards.
;; In: AL = 0 for shapes that <LoadCharacters> takes, 1 for the ROM's of 14 lines, 2 for those of 8; BL = the block, 0
;;     to 3; and for AL = 0, the rest that <LoadCharacters> takes
;; Also: CH_GEN (EGATR84)
LoadCharacterSet = $C1EAE

;; Copies characters' shapes to plane 2, where each has 32 bytes and a block of 256 starts every 16K. The EGA must be in
;; one of <LOADING_MODES>.
;; In: ES:BP = the shapes, BH = the bytes of one, BL = the block, CX = how many, DX = the first character
;; Out: BL = 0, CX = 0, DS = the caller's ES, ES = <PLANES_SEGMENT>
;; Keeps: BH, BP
;; Also: DO_MAP2 (EGATR84)
LoadCharacters = $C1EF6

;; Makes the text rows as high as a new set's characters, for <SetCharacters>, and works out what follows from that.
;; In: AX = the characters' lines
;; Also: BRK_1 (EGATR84)
SetCharacterHeight = $C1F29

;; Interrupt $10, AH = $11: sets the characters' shapes.
;; In: AL = 0, 1 or 2 to load a set for text, as <LoadCharacterSet> takes it; 3 to choose the blocks that text uses: BL
;;     = <CHARACTER_BLOCKS>; $10, $11 or $12 to load one as 0, 1 and 2 do, and make the rows fit it; $20 to choose the
;;     upper 128 shapes of modes 4 to 6: ES:BP = where they are; $21 to choose the shapes for graphics: ES:BP = where,
;;     CX = the bytes of one; $22 or $23 to choose the ROM's of 14 lines, or 8; $30 to read about them: BH = what. For
;;     $21 to $23, BL = the rows: 1 for 14, 2 for 25, 3 for 43, or 0 for the number in DL
;; Out: for AL = $30, CX = the characters' lines, DL = the number of the last row, ES:BP = the address: with BH = 0 of
;;     the upper shapes of modes 4 to 6, 1 of the shapes for graphics, and in the ROM with 2 of those of 14 lines, 3 of
;;     those of 8, 4 of the upper half of those, 5 of the ones for 9 dots
;; Also: AH11 (EGATR84)
SetCharacters = $C1F98

;; Loads a set and makes the rows fit it, for <SetCharacters> with AL = $10 to $12.
;; In: AL = the function's number, and what <LoadCharacterSet> takes
;; Also: AH11_ALPHA1 (EGATR84)
LoadAndFit = $C1FD3

;; Chooses the shapes for the graphics modes, for <SetCharacters> with AL = $20 to $23.
;; In: AL = the function's number, and what it takes
;; Also: AH11_GRAPHICS (EGATR84)
ChooseGraphicsSet = $C1FFD

;; The rows of text on a graphics screen, by the number in BL. The first isn't used.
;; Also: RT (EGATR84)
RowCounts = $C2067

;; Tells about the characters' shapes, for <SetCharacters> with AL = $30.
;; In: AL = the function's number, BH = what to tell
;; Out: CX = the characters' lines, DL = the number of the last row, ES:BP = the address
;; Also: AH11_INFORM (EGATR84)
ReadAboutSets = $C206B

;; The ROM's shapes, for <ReadAboutSets>.
;; Also: TBL_5 (EGATR84)
RomSets = $C20B7

;; Interrupt $10, AH = $12: tells what the EGA has, or makes <PrintScreen> the one that prints the screen.
;; In: BL = $10 for the EGA's state, $20 for the printing
;; Out: for BL = $10, BH = 1 with a monochrome monitor, else 0; BL = the memory, 0 for 64K to 3 for 256K; CH = the
;;     feature connector's inputs, CL = the switches
;; Also: AH12 (EGATR84)
ReadStateOrPrint = $C20BF

;; Interrupt $10, AH = $13: writes a string. A backspace, a line feed, a carriage return and a bell do what they do on a
;; terminal.
;; In: AL = 0 or 1 for characters alone, with the attribute in BL; 2 or 3 for each with its attribute after it, except
;;     that those four have none; and 1 or 3 to leave the cursor at the end, 0 or 2 to put it back; ES:BP = the string,
;;     CX = the characters, BH = the page, DH and DL = the row and column to start at
;; Also: AH13 (EGATR84)
WriteString = $C2118

;; Ends a service: gives the caller's registers back, except AX.
;; Also: V_RET (EGATR84)
ReturnFromDisplay = $C219E

;; Interrupt 5, once a program has asked for it with <ReadStateOrPrint>: prints the screen's characters on the first
;; printer. Unlike the PC's own, it prints all the rows when there are more than 25.
;; Out: PrintScreenState = 0 when it is done, $FF when the printer failed; when another one is still printing, nothing
;;     happens
;; Keeps: AX, BX, CX, DX, DS
;; Also: PRINT_SCREEN (EGATR84)
PrintScreen = $C21A7

;; Ends a line on the first printer.
;; Out: AH = the printer's status, DX = 0
;; Also: CRLF (EGATR84)
EndPrinterLine = $C2220

;; All 256 characters with 14 bytes each, a line each from the top.
;; Also: CGMN (EGATR84)
TallFont = $C2230

;; The shapes that some characters of <TallFont> have in mode 7, where a character is 9 dots wide: each has its code and
;; 14 lines. <SetMode> reads the code together with the first line, which must be empty, and a 0 for both is the end.
;; Also: CGMN_FOG (EGATR84)
WideCharacters = $C3030

;; Characters 0 to 127, with 8 bytes each, a row each from the top. The diamond of April 1981, for which
;; `FIRST_FONT` is defined, has a stray dot below it.
;; Also: CRT_CHAR_GEN (PCTR83)
Font = $C3160

;; All 256 characters with 8 bytes each. The first 128 are the same as in the PC's BIOS, and the others as on the CGA.
;; Also: CGDDOT (EGATR84)
SmallFont = $C3160

;; Characters 128 to 255 with 8 bytes each, for interrupt $1F.
;; Also: INT_1F_1 (EGATR84)
UpperFont = $C3560

;; The rest of the 16K isn't used.
Unused = $C3960

;; What makes the sum of the ROM's bytes 0.
Checksum = $C3FFF

