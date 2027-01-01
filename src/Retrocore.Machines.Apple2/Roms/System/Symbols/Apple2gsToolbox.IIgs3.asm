; rom: $0000-$FFFF sha256=2e4381d4c31244ed8b7080efa2691c5e42e65122c0621734b2b700bf21234e18
; bank: $FE
; a16: $002D-$0787
; a16: $0831-$0A6E
; a16: $0AB8-$0C31
; a16: $0C65-$0C67
; a16: $0C83-$0D93
; a16: $0E14-$0E16
; a16: $0E50-$14FD
; a16: $1581-$532E
; a16: $536F-$A70F
; a16: $A7BA-$AA58
; a16: $AAC4-$ABC3
; a16: $AC81-$AC9E
; a16: $AD11-$AD13
; a16: $AD79-$AE56
; a16: $AEF9-$B0E2
; a16: $B2BC-$B2C7
; a16: $B335-$B337
; a16: $B4CE-$B4DA
; a16: $B618-$B758
; a16: $B7AD-$B7D0
; a16: $B8AC-$BEBF
; a16: $BF04-$C10E
; a16: $C140-$C145
; a16: $C1E9-$C1EB
; a16: $C20E-$C2A5
; a16: $C309-$C3A1
; a16: $C3D4-$C3F3
; a16: $C435-$C443
; a16: $C451-$C4A5
; a16: $C515-$C526
; a16: $C617-$C81A
; a16: $C857-$C938
; a16: $C974-$C9D7
; a16: $CAC7-$CAD6
; a16: $CAF8-$CB44
; a16: $CBF1-$CC29
; a16: $CDA5-$CF0D
; a16: $CF67-$D0DD
; a16: $D144-$D3FD
; a16: $D40A-$D433
; a16: $D45C-$D45E
; a16: $D49F-$D4AE
; a16: $D4E8-$D7C0
; a16: $D816-$D818
; a16: $D87D-$D8F2
; a16: $D91D-$DF11
; a16: $DF5C-$EC0A
; a16: $EC2E-$EC6B
; a16: $ECB9-$EDA5
; a16: $EDFF-$EEAB
; a16: $EED4-$F9C1
; a16: $FA02-$FA4F
; a16: $FA90-$FB81
; a16: $FBE5-$FD4B
; i16: $001E-$0A50
; i16: $0A7D-$0A7F
; i16: $0ACA-$A755
; i16: $A779-$A77B
; i16: $A8DC-$A9F5
; i16: $AAAF-$AD43
; i16: $AD97-$B0CE
; i16: $B62A-$C0EB
; i16: $C16B-$C4B7
; i16: $C61A-$CA75
; i16: $CA9F-$CAC2
; i16: $CB37-$D103
; i16: $D12F-$FD92
; data: $0139-$026C
; data: $0422-$0430
; data: $080C-$082F
; data: $0AA1-$0AB4
; data: $0B73-$0B7A
; data: $0E70-$0FA9
; data: $100C-$101B
; data: $1033-$103E
; data: $1527-$153E
; data: $1BB1-$1BD8
; data: $2BEA-$2C89
; data: $2E84-$2EA3
; data: $2EF5-$2EFE
; data: $348A-$349D
; data: $4BE8-$4C07
; data: $4C73-$4C92
; data: $4DAA-$4EC1
; data: $553C-$56CB
; data: $5FC2-$6001
; data: $6372-$6971
; data: $6AB4-$6AD3
; data: $7552-$755B
; data: $7CBE-$7CC3
; data: $7D74-$7D79
; data: $7F9A-$7FB1
; data: $7FE0-$7FE7
; data: $8004-$800B
; data: $8459-$845E
; data: $861D-$8624
; data: $9983-$9A56
; data: $A1AF-$A1B6
; data: $A5BD-$A698
; data: $A7D2-$A8D1
; data: $AC36-$AC42
; data: $B06A-$B0A5
; data: $B785-$B7A4
; data: $BF19-$BFAC
; data: $C53D-$C55C
; data: $C57B-$C606
; data: $CFA1-$D0CE
; data: $D4B0-$D4D2
; data: $D678-$D67B
; data: $D70B-$D73A
; data: $D98B-$D9AA
; data: $D9D7-$D9EA
; data: $DD94-$DDA5
; data: $E1CF-$E29F
; data: $F043-$F0EE
; data: $FDBC-$FFFF
;; The names of the Apple IIgs's Toolbox, ROM 03, $0000-$FFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu W65C816

;; The type of a device in a slot whose firmware has the entries for BASIC.
DEVICE_BASIC = 0

;; The kind for 1 to 64 bytes as they are.
PACKET_BYTES = 0

;; The operation of <SectRgn>, an offset in <RegionOperations>.
REGION_SECT = 0

;; The verb for a frame.
VERB_FRAME = 0

;; The command that reads a character.
COMMAND_READ = 1

;; The type of a device in a slot whose firmware has the entries for Pascal.
DEVICE_PASCAL = 1

;; The dispatcher's error for a tool set that is not there.
ERROR_NO_TOOL_SET = 1

;; Inherit: <Apple2gsFunctions:MOUSE_WAS_BUTTON_1>
MOUSE_WAS_BUTTON_1 = 1

;; The bit of <PortKnown> for a pen that isn't hidden.
PORT_PEN_SHOWN = 1

;; Inherit: <Apple2gsScheduler:SYSTEM_IS_GSOS>
SYSTEM_IS_GSOS = 1

;; The command that writes a character.
COMMAND_WRITE = 2

;; The type of a device with a program's driver in RAM.
DEVICE_RAM = 2

;; The dispatcher's error for a function that the set does not have.
ERROR_NO_FUNCTION = 2

;; The place of <DESK_STARTED> from <DeskStartUp> to <DeskShutDown>.
NDA_LIST_STARTED = 2

;; Inherit: <Apple2gsScheduler:SYSTEM_OLD_GSOS>
SYSTEM_OLD_GSOS = 2

;; The command that asks for the status.
COMMAND_STATUS = 3

;; Inherit: <Apple2gsMemory:ATTRIBUTE_PAGE>
ATTRIBUTE_PAGE = 4

;; The bit for <MouseInterrupt> when a button has changed.
MOUSE_BUTTON_CHANGED = 4

;; The place of a word that isn't 0 while <SystemEvent> shows the menu of the classic accessories.
NDA_LIST_MENU_SHOWS = 4

;; The verb for the caller's pattern.
VERB_FILL = 4

;; The bit of <VgcInterrupts> that turns the interrupt of the clock's second on.
VGC_SECOND_ENABLE = 4

;; The event for a window to draw.
EVENT_UPDATE = 6

;; The place of <RUN_ITEM_MARK>.
RUN_ITEM_SIGNATURE = 6

;; What the digits from A on have more than the others in their code.
LETTER_OFFSET = 7

;; Inherit: <Apple2gsMemory:ATTRIBUTE_NO_SPECIAL>
ATTRIBUTE_NO_SPECIAL = 8

;; The bit that goes with it, for the second half of <EntryOffsets>.
DRIVER_PASCAL_TABLE = 8

;; The event for a window that gets active or inactive.
EVENT_ACTIVATE = 8

;; The bit of <KeyModifiers> for a key that repeats.
KEY_REPEATED = 8

;; The operation of <InsetRgn>.
REGION_INSET = 8

;; Inherit: <Apple2gsMonitor:STATE_LANGUAGE_CARD_ROM>
STATE_LANGUAGE_CARD_ROM = 8

;; The place of the most pixels that a character may reach, from version $0101 on.
FONT_REACH = 10

;; The up arrow's key.
KEY_UP = 11

;; The place in a font of the high word of the offset to its widths, for fonts of more than 128 KB.
FONT_WIDTHS_HIGH = 12

;; Inherit: <Apple2gsFunctions:MOUSE_INTERRUPTS>
MOUSE_INTERRUPTS = 14

;; The bits of the mouse's mode that <SetMouse> takes.
MOUSE_MODES = 15

;; The place of the offset of the font's widths, in words from here.
FONT_WIDTHS = 16

;; Inherit: <Apple2gsFunctions:MOUSE_BUTTON_1>
MOUSE_BUTTON_1 = 16

;; The System Loader, a tool set that isn't loaded, and that the reset leaves alone.
LOADER_TOOLS = 17

;; The first of the parts of a window that <SystemClick> takes, from <Apple2gsWindowManager:FindWindow>: its content.
PART_CONTENT = 19

;; The place of the square of the width that the oval has, scaled, a number with 32 bits of fraction.
OVAL_SQUARE = 24

;; The vector's number for the update of the cursor, which <QDBootInit> sets to <MoveCursorAtInterrupt>.
VECTOR_CURSOR = 24

;; Inherit: <Apple2gsFunctions:MOUSE_MOVED>
MOUSE_MOVED = 32

;; The place of what a step of the width by a pixel adds to the square.
OVAL_STEP = 32

;; The kinds of shapes, from the line on: bit 7 is 1 for shapes with the third region, bit 6 for ovals, arcs,
;; rounded rectangles and polygons.
SHAPE_LINE = 32

;; The flag of a command for a device whose type is <DEVICE_PASCAL>.
DRIVER_PASCAL = 64

;; Inherit: <Apple2gsFunctions:LIMITS_AROUND_ZERO>
LIMITS_AROUND_ZERO = 64

;; The bit of the microcontroller's byte that is 1 with the jumper S1, which removes the text Control Panel from the
;; menu.
MICRO_PANEL_LOCKED = 64

;; Inherit: <Apple2gsFunctions:MOUSE_WAS_BUTTON_0>
MOUSE_WAS_BUTTON_0 = 64

;; The kind for a byte that repeats 3, 5, 6 or 7 times.
PACKET_REPEATED = 64

;; The words that <FlipWords> and <FillWords> can draw in one go: a line of the screen.
UNROLLED_WORDS = 80

;; The code of a JML, which the vectors in bank $E1 start with.
JML_OPCODE = 92

;; The place of the handle of the font.
PORT_FONT = 116

;; The place of the font flags.
PORT_FONT_FLAGS = 124

;; Inherit: <Apple2gsAppleTalk:ASCII_HIGH_BIT>
ASCII_HIGH_BIT = 128

;; The flag of a command for the error output.
DRIVER_ERROR_OUTPUT = 128

;; The bit of <KeyboardInterrupts>, and of the result of <GetIRQEnable>.
KEYBOARD_INTERRUPTS_ON = 128

;; Inherit: <Apple2gsFunctions:LIMITS_NEGATIVE>
LIMITS_NEGATIVE = 128

;; Inherit: <Apple2gsFunctions:MOUSE_BUTTON_0>
MOUSE_BUTTON_0 = 128

;; The value of <MouseSlot> without a mouse.
NO_MOUSE = 128

;; The kind for four bytes that repeat 1 to 64 times.
PACKET_FOURS = 128

;; Inherit: <Apple2gsMonitor:SPEED_FAST>
SPEED_FAST = 128

;; The transfer of pixels.
SHAPE_PIXELS = 144

;; The place of the rotation of arcs.
PORT_ARC_ROTATION = 160

;; The kind for a byte that repeats 4 to 256 times, in fours.
PACKET_REPEATED_FOURS = 192

;; The value of <SelectedItem> for Quit. 0 is the Control Panel, and the accessories follow from 1.
ITEM_QUIT = 255

;; The value of <AccessoriesShown> that lets the menu show.
NO_ACCESSORIES_SHOWN = 255

;; The version of the Tool Locator: 3.0.
LOCATOR_VERSION = 768

;; The error when no slot has mouse firmware.
ERROR_NO_DEVICE = 770

;; The error for a task without its signature in the heartbeat's list.
ERROR_LIST_DAMAGED = 773

;; The error of <ReadBRam> when the battery-powered memory was bad, and of <ReadTimeHex> when the clock gives no two
;; equal readings.
ERROR_CLOCK_FAILED = 775

;; The error when the mouse has no slot.
ERROR_NOT_CONNECTED = 777

;; The error when a type has no numbers left for an ID, or for an ID that is not there.
ERROR_NO_ID = 779

;; The error for an element that is not in the queue.
ERROR_NOT_IN_QUEUE = 896

;; The error for an element of a queue without <HEARTBEAT_SIGNATURE>.
ERROR_BAD_QUEUE_HEADER = 897

;; The error for an element that is in the queue already.
ERROR_IN_QUEUE = 898

;; Inherit: <Apple2gsFunctions:DEFAULT_MOUSE_LIMIT>
DEFAULT_MOUSE_LIMIT = 1023

;; The bytes of a text page.
TEXT_PAGE_SIZE = 1024

;; The bit of <PortKnown> for a pattern in <PatternWork> with the same words everywhere.
PORT_PATTERN_PLAIN = 2048

;; The number of the Toolbox's call NewHandle.
TOOL_NEW_HANDLE = 2306

;; The error for a divisor of 0.
ERROR_BAD_INPUT = 2817

;; The error for text with a character that is no digit.
ERROR_BAD_CHARACTER = 2818

;; The error for text that is too short for a number.
ERROR_TEXT_TOO_SHORT = 2820

;; The error for a device that is not there, or whose slot has no firmware for it.
ERROR_BAD_TEXT_DEVICE = 3073

;; The number of the Toolbox's call <SetWAP>.
TOOL_SET_WAP = 3329

;; The most entries of the queue.
MAXIMUM_QUEUE_COUNT = 3639

;; The number of the Toolbox's call <InstallCDA>.
TOOL_INSTALL_CDA = 3845

;; The number of the Toolbox's call DisposeHandle.
TOOL_DISPOSE_HANDLE = 4098

;; The number of the Toolbox's call <SetVector>.
TOOL_SET_VECTOR = 4099

;; The number of the Toolbox's call <Apple2gsToolLocator:MessageCenter>.
TOOL_MESSAGE_CENTER = 5377

;; The number of the Toolbox's call GetHandleSize.
TOOL_GET_HANDLE_SIZE = 6146

;; The number of the Toolbox's call <GetNewID>.
TOOL_GET_NEW_ID = 8195

;; The exponent of 1 in a SANE extended number.
EXTENDED_EXPONENT_BIAS = 16383

;; The word after a region's line, and after its last line.
REGION_END = 16383

;; The attribute of a block that can't be moved.
ATTRIBUTE_FIXED = 16384

;; The Miscellaneous Tools' own ID, the first in the table.
MISCELLANEOUS_OWNER = 16641

;; Inherit: <Apple2gsMemory:ATTRIBUTE_LOCKED>
ATTRIBUTE_LOCKED = 32768

;; The value of <NDA_LIST_STARTED> while the Desk Manager is started, of <NDA_LIST_MENU_SHOWS> while the menu shows,
;; and of the first word of an open accessory's record.
DESK_STARTED = 32768

;; The flag for the System Loader that keeps a tool set out of the special memory.
LOAD_NO_SPECIAL = 32768

;; The bit of <PortKnown> for a program that changes ports only through calls. The others count only with it, but
;; <FillPlainBox> looks at <PORT_PATTERN_PLAIN> alone.
PORT_FAST = 32768

;; The bit of a port's <PORT_ARC_ROTATION> for patterns of 16 pixels a line in 640 mode.
WIDE_PATTERNS = 32768

;; The signature of a heartbeat task, and in ROM 03 of an element of a queue.
HEARTBEAT_SIGNATURE = 42330

;; The value of <RUN_ITEM_SIGNATURE>.
RUN_ITEM_MARK = 42330

;; The bank that the code runs in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = 16646144

;; The top of the part of the shape that is drawn, in the port's coordinates.
DrawTop = $00

.scope Random

;; The seed, <RandomSeed>, on this direct page.
Seed = $00

.endscope


;; A record for the events that <StillDown> and <WaitMouseUp> look for, and a point.
ScratchEvent = $00

;; The height of the rectangle that is mapped to.
ToHeight = $00

.scope CallDriver

;; What <BasicOutput> had, while the error output has it.
OutputHook = $01

.endscope

.scope CallNdaInits

;; The count of the accessories that have been called.
Index = $01

.endscope

.scope CheckVersion

;; The set's version.
Found = $01

.endscope

.scope CloseAllNDAs

;; The count of the accessories that have been looked at.
Index = $01

.endscope

.scope Dec2Int

;; The number.
Value = $01

.endscope

.scope Dec2Long

;; The number.
Value = $01

.endscope

.scope DeleteID

;; The table's address.
Table = $01

.endscope

.scope DeskShutDown

;; The classic accessories that are left, less one.
Left = $01

.endscope

.scope DispatchTool

;; The work area pointer table, and then the tool set's work area.
WorkArea = $01

.endscope

.scope DivideFixed

;; The bits of the quotient, before the sign.
Quotient = $01

.endscope

.scope EnterTables

;; The caller's direct page.
OldPage = $01

.endscope

.scope FindByWindow

;; The window.
Wanted = $01

.endscope

.scope FixAppleMenu

;; The count of the accessories that are in it.
Index = $01

.endscope

.scope GetFuncPtr

;; The address of the tool pointer table.
Tools = $01

.endscope

.scope GetNewID

;; The table's address.
Table = $01

.endscope

.scope Hex2Int

;; The number.
Value = $01

.endscope

.scope Hex2Long

;; The number.
Value = $01

.endscope

.scope InitTextDev

;; What <BasicOutput> had, while the error output has it.
OutputHook = $01

.endscope

.scope InstallNDA

;; The list's new size, and then the ID of the accessory's memory.
NewSize = $01

.endscope

.scope Int2Dec

;; What is left of the number, and then the quotient.
Rest = $01

.endscope

.scope Int2Hex

;; What is left of the number.
Rest = $01

.endscope

.scope LoadFastFont

;; The font's address, or in <FindFastFont> the handle of the message.
Font = $01

.endscope

.scope LoadToolSet

;; The handle of the file's path, or 0.
PathHandle = $01

.endscope

.scope LoadTools

;; The number of sets that are done.
Count = $01

.endscope

.scope Long2Dec

;; What is left of the number, and then the quotient.
Rest = $01

.endscope

.scope Long2Hex

;; What is left of the number.
Rest = $01

.endscope

.scope Munger

;; The place in the text.
Place = $01

.endscope


;; The address of the list, from <LockNdaList>.
NdaList = $01

.scope PackBytes

;; The next byte to pack.
Source = $01

.endscope

.scope Random continued

;; The product of the seed's high word, and the high part of the low word's, on the stack.
HighProduct = $01

.endscope

.scope RemoveNDA

;; The list's new size.
NewSize = $01

.endscope

.scope SetDAStrPtr

;; The handle of the list, and then its address.
List = $01

.endscope

.scope SetTSPtr

;; The address of the tool pointer table before the call.
OldTools = $01

.endscope

.scope SetWAP

;; The address of the tool pointer table, for its count.
Tools = $01

.endscope

.scope StatusID

;; The table's address.
Table = $01

.endscope

.scope SystemTask

;; The count of the accessories that have been looked at.
Index = $01

.endscope

.scope TLBootInit

;; The address of the tool pointer table.
Tools = $01

.endscope

.scope TranslateKey

;; The address of the table of the tool sets' work areas.
WorkAreas = $01

.endscope

.scope UnPackBytes

;; The next byte of the packets.
Packet = $01

.endscope


;; The left edge of that part.
DrawLeft = $02

;; Its width.
ToWidth = $02

.scope CallDriver continued

;; What <StateRegister> had.
State = $03

.endscope

.scope CheckVersion continued

;; One byte of it.
Part = $03

.endscope

.scope DivideFixed continued

;; The remainder.
Remainder = $03

.endscope

.scope DrawPolygonLines

;; The address of the polygon.
PolygonData = $03

.endscope

.scope DropUserTools

;; The handle of the table of work areas.
Handle = $03

.endscope

.scope EndBusyCall

ReturnAddresses = $03

.endscope

.scope EnterTables continued

;; The address of the system's tool pointer table.
Tools = $03

.endscope

.scope FrameRegion

;; The handle of a copy of the region without the frame, and then of the frame.
Inner = $03

.endscope

.scope InstallCDA

;; The handle of the list.
List = $03

.endscope

.scope LoadTools continued

;; What <LoadToolSet> takes for the memory.
Special = $03

.endscope

.scope MakeUserWorkAreas

;; The table's handle, and then its address.
Table = $03

.endscope

.scope MoveCursorAtInterrupt

;; The address of the table of the sets' work areas.
WorkAreas = $03

.endscope

.scope PutString

;; The string's length and one.
End = $03

.endscope

.scope ReadAsciiTime

;; The time from <ReadTimeHex>, on the stack.
Second = $03

.endscope

.scope RemoveCDA

;; The handle of the list, and then its new size.
List = $03

.endscope

.scope RunEmulation

;; The state register.
State = $03

.endscope

.scope ScalePt

;; Not 0 for the column.
SecondNumber = $03

.endscope

.scope ScanLineInterrupt

;; The address of the table of the sets' work areas.
WorkAreas = $03

.endscope

.scope ScrollRect

;; The handle of the region that the pixels come from, and then of what they leave.
LeftRegion = $03

.endscope

.scope SendEvent

;; The address of the list.
List = $03

.endscope

.scope SystemEvent

;; The address of the list, from <GetNdaListAddress>.
List = $03

.endscope

.scope CallDriver continued

;; The command with its flags.
Command = $04

.endscope


;; The line below that part.
DrawBottom = $04

;; Half of the height of the first rectangle, to round.
HalfHeight = $04

;; Inherit: <Apple2gsMemory:HandleAttributes>
HandleAttributes = $04

.scope ReadAsciiTime continued

;; The minute.
Minute = $04

.endscope

.scope RunEmulation continued

;; The speed register.
Speed = $04

.endscope

.scope Dec2Int continued

;; A digit, and then the error.
Digit = $05

.endscope

.scope Dec2Long continued

;; A digit, and then the error.
Digit = $05

.endscope

.scope DeleteID continued

;; The table's bytes.
Size = $05

.endscope

.scope DispatchTool continued

;; The tool pointer table, then the tool set's function pointer table, and then the function's address less one,
;; for the rtl.
Functions = $05

.endscope

.scope FindInQueue

;; The parameters and the result.
Header = $05

.endscope

.scope GetFuncPtr continued

;; The address of the set's function pointer table.
Functions = $05

.endscope

.scope GetNewID continued

;; The place of the last ID in the table.
Last = $05

.endscope

.scope Hex2Int continued

;; A digit, and then the error.
Digit = $05

.endscope

.scope Hex2Long continued

;; A digit, and then the error.
Digit = $05

.endscope

.scope Int2Dec continued

;; The remainder.
Digit = $05

.endscope

.scope LoadFastFont continued

;; The address of the message about the font, and then in <FindFastFont> the font's handle.
Message = $05

.endscope

.scope LoadToolSet continued

;; The path's address.
Path = $05

.endscope

.scope LoadTools continued

;; The address of the next set's entry in the list.
Entry = $05

.endscope

.scope Long2Dec continued

;; The remainder.
Digit = $05

.endscope

.scope Munger continued

;; The bytes to look for, and later the text's end or the bytes to its place.
Target = $05

.endscope


;; The list's size, or an offset.
NdaWork = $05

.scope PackBytes continued

;; Where the next packet goes.
Packet = $05

.endscope

.scope ReadAsciiTime continued

;; The hour.
Hour = $05

.endscope

.scope RunEmulation continued

;; The data bank.
DataBank = $05

.endscope

.scope ScalePt continued

;; How many of the numbers were negative.
Negative = $05

.endscope

.scope SetTSPtr continued

;; The address of the set's function pointer table before the call.
OldFunctions = $05

.endscope

.scope StatusID continued

;; The table's bytes, and 0 when the ID is not there.
Size = $05

.endscope

.scope SystemTask continued

;; The tick, from the count that the interrupt keeps.
Now = $05

.endscope

.scope TLBootInit continued

;; The handle of the system's work area pointer table, and then its address.
Table = $05

.endscope

.scope UnPackBytes continued

;; Where the next byte goes.
Place = $05

.endscope


;; The column right of that part.
DrawRight = $06

;; Half of its width.
HalfWidth = $06

.scope ReadAsciiTime continued

;; The year, from 1900.
Year = $06

.endscope

.scope RunEmulation continued

;; The routine's A.
InA = $06

.endscope

.scope AddPt

;; The address of the second point, the result.
Second = $07

.endscope

.scope DeleteID continued

;; 1 when the ID was there, and then the bytes to take off.
Found = $07

.endscope

.scope DrawPolygonLines continued

;; The handle of the polygon.
PolygonHandle = $07

.endscope

.scope EnterTables continued

;; The address of the default one.
Defaults = $07

.endscope

.scope EqualPt

;; The address of the second point.
Second = $07

.endscope

.scope EqualRect

;; The address of the second rectangle.
Second = $07

.endscope

.scope FrameRegion continued

;; The handle of the region.
Whole = $07

.endscope

.scope GetAbsClamp

;; The caller's result for the high limit of Y.
HighY = $07

.endscope

.scope GetAddress

;; The number of the address.
Number = $07

.endscope

.scope GetColorEntry

;; The number of the color.
Entry = $07

.endscope

.scope GetNewID continued

;; The ID to look for.
Id = $07

.endscope

.scope GetSCB

;; The line.
ScanLine = $07

.endscope

.scope GetStandardSCB

;; The mode.
Result = $07

.endscope

.scope GetTwoDigits

;; The number, and at the end the characters.
Number = $07

.endscope

.scope InsetRect

;; The distance down and up.
Down = $07

.endscope

.scope InstallCDA continued

;; The address of the list.
Entries = $07

.endscope

.scope KillPoly

;; The handle of the polygon.
Polygon = $07

.endscope

.scope NotEmptyRect

;; The address of the rectangle.
Rectangle = $07

.endscope

.scope OffsetRect

;; The distance down.
Down = $07

.endscope

.scope Pt2Rect

;; The address of the rectangle.
Rectangle = $07

.endscope

.scope PtInRect

;; The address of the rectangle.
Rectangle = $07

.endscope

.scope QDStatus

;; $FFFF when QuickDraw II has started, or 0.
Result = $07

.endscope

.scope QDVersion

;; The version.
Result = $07

.endscope

.scope ReadAsciiTime continued

;; The day of the month, from 0.
Day = $07

.endscope

.scope RemoveCDA continued

;; The address of the list.
Entries = $07

.endscope

.scope RunEmulation continued

;; The routine's address less one, and later its A and its flags.
Routine = $07

.endscope

.scope ScrollRect continued

;; The handle of the region that the pixels go to.
MovedRegion = $07

.endscope

.scope SectRect

;; The address of the result.
Result = $07

.endscope

.scope SendEvent continued

;; The tool set's work area, the list's handle.
ListHandle = $07

.endscope

.scope SetAbsClamp

;; The caller's high limit of Y.
HighY = $07

.endscope

.scope SetAllSCBs

;; The mode.
NewMode = $07

.endscope

.scope SetColorEntry

;; The color.
NewColor = $07

.endscope

.scope SetPt

;; The line.
NewLine = $07

.endscope

.scope SetRect

;; The line below the rectangle.
NewBottom = $07

.endscope

.scope SetSCB

;; The mode.
NewMode = $07

.endscope

.scope SetStdProcs

;; The address of the record.
Record = $07

.endscope

.scope SubPt

;; The address of the second point, the result.
Second = $07

.endscope

.scope SystemEvent continued

;; The tool set's work area, the list's handle.
ListHandle = $07

.endscope

.scope UnionRect

;; The address of the result.
Result = $07

.endscope

.scope UnloadOneTool

;; The tool set's number, before the direct page.
ToolSet = $07

.endscope


;; The mode of the machine's screen that <QDStartUp> or <SetMasterSCB> set, a scan line control byte.
MasterScb = $08

.scope ReadAsciiTime continued

;; The month, from 0.
Month = $08

.endscope

.scope CStringBounds

;; The address for the rectangle.
Rectangle = $09

.endscope

.scope CStringWidth

;; The address of the text, which a zero byte ends.
GivenText = $09

.endscope

.scope CharBounds

;; The address for the rectangle.
Rectangle = $09

.endscope

.scope CharWidth

;; The character.
GivenCharacter = $09

.endscope

.scope ClampMouse

;; The caller's high limit of Y.
HighY = $09

.endscope

.scope ClearScreen

;; The word for all of the image.
NewWord = $09

.endscope

.scope ClipRect

;; The address of the rectangle.
Rectangle = $09

.endscope

.scope ClosePort

;; The address of the port.
ClosedPort = $09

.endscope

.scope CloseRgn

;; The handle of the caller's region.
Region = $09

.endscope

.scope CopyRgn

;; The handle of the copy.
TargetRegion = $09

.endscope

.scope DelHeartBeat

;; The task, and later the one after it.
Task = $09

.endscope

.scope DisposeRgn

;; The handle of the region.
Region = $09

.endscope

.scope DivideFixed continued

;; The divisor.
Divisor = $09

.endscope

.scope DrawCString

;; The address of the text, which a zero byte ends.
GivenText = $09

.endscope

.scope DrawChar

;; The character.
GivenCharacter = $09

.endscope

.scope DrawString

;; The address of the text: its length in a byte, and then the characters.
GivenText = $09

.endscope

.scope DrawText

;; The count of characters.
GivenLength = $09

.endscope

.scope EmptyRgn

;; The handle of the region.
Region = $09

.endscope

.scope EqualRgn

;; The handle of the one region.
Second = $09

.endscope

.scope EraseArc

;; The angle of the arc, in degrees.
GivenAngle = $09

.endscope

.scope EraseOval

;; The address of the oval's rectangle.
Rectangle = $09

.endscope

.scope EraseRRect

;; The height of an oval of the corners.
CornerHeight = $09

.endscope

.scope FWEntry

;; The routine's address.
Address = $09

.endscope

.scope FillArc

;; The address of the pattern.
Pattern = $09

.endscope

.scope FillOval

;; The address of the pattern.
Pattern = $09

.endscope

.scope FillPoly

;; The address of the pattern.
Pattern = $09

.endscope

.scope FillRRect

;; The address of the pattern.
Pattern = $09

.endscope

.scope FillRect

;; The address of the pattern.
Pattern = $09

.endscope

.scope FillRgn

;; The address of the pattern.
Pattern = $09

.endscope

.scope FindInQueue continued

Element = $09

.endscope

.scope FixATan2

;; The vertical coordinate, and then the quotient of the smaller coordinate and the larger one.
Vertical = $09

.endscope

.scope FixRatio

;; The divisor.
Divisor = $09

.endscope

.scope FixRound

;; The Fixed.
Number = $09

.endscope

.scope Frac2Fix

;; The number.
Number = $09

.endscope

.scope Frac2X

;; The address of the extended number: 8 bytes of a fraction with its one, and then the exponent with the sign.
Extended = $09

.endscope

.scope FracMul

;; The second number: the divisor of a division.
Second = $09

.endscope

.scope FracSin

;; The angle, and then half of what is left in its eighth of a turn, as a Frac.
Angle = $09

.endscope

.scope FracSqrt

;; The Frac, and then what is left of it, less the root's square. Its low word is half of the bit that is tried
;; for the root's low word.
Number = $09

.endscope

.scope FrameArc

;; The angle of the arc, in degrees.
GivenAngle = $09

.endscope

.scope FrameOval

;; The address of the oval's rectangle.
Rectangle = $09

.endscope

.scope FrameRRect

;; The height of an oval of the corners.
CornerHeight = $09

.endscope

.scope GetAbsClamp continued

;; The caller's result for the low limit of Y.
LowY = $09

.endscope

.scope GetAddress continued

;; The address.
Result = $09

.endscope

.scope GetArcRot

;; The value.
Result = $09

.endscope

.scope GetClip

;; The handle of the caller's region.
Region = $09

.endscope

.scope GetColorEntry continued

;; The number of the table.
Number = $09

.endscope

.scope GetColorTable

;; The address of the caller's table.
Table = $09

.endscope

.scope GetCursorAdr

;; The address.
Result = $09

.endscope

.scope GetFGSize

;; The size.
Result = $09

.endscope

.scope GetFontGlobals

;; The address for the record.
Record = $09

.endscope

.scope GetFontInfo

;; The address for the four words.
Record = $09

.endscope

.scope GetFontLore

;; The bytes that the caller has room for.
GivenSize = $09

.endscope

.scope GetIRQEnable

;; The caller's result.
Result = $09

.endscope

.scope GetInGlobals

;; The bits to set in a character.
OrMask = $09

.endscope

.scope GetKeyTranslation

;; The caller's result.
Number = $09

.endscope

.scope GetMasterSCB

;; The mode.
Result = $09

.endscope

.scope GetMouseClamp

;; The caller's result for the high limit of Y.
HighY = $09

.endscope

.scope GetNewID continued

;; The bytes of the table that the search has not matched yet.
Left = $09

.endscope

.scope GetPen

;; The address for the point.
Point = $09

.endscope

.scope GetPenSize

;; The address for the size.
Point = $09

.endscope

.scope GetPenState

;; The address for the pen's state.
Record = $09

.endscope

.scope GetPixel

;; The line.
PixelLine = $09

.endscope

.scope GetPort

;; The address of the port.
Result = $09

.endscope

.scope GetPortLoc

;; The address for the description of the image.
Record = $09

.endscope

.scope GetPortRect

;; The address for the rectangle.
Rectangle = $09

.endscope

.scope GetROMFont

;; The address for the description.
Record = $09

.endscope

.scope GetSCB continued

;; The mode.
Result = $09

.endscope

.scope GetSysFont

;; The handle of the font.
Result = $09

.endscope

.scope GetTSPtr

;; The tool set's number, and then the address of the tool pointer table.
Table = $09

.endscope

.scope GetVisHandle

;; The handle of the region.
Result = $09

.endscope

.scope GetVisRgn

;; The handle of the caller's region.
Region = $09

.endscope

.scope GetWAP

;; The tool set's number, and then the address of the work area pointer table.
Table = $09

.endscope

.scope GlobalToLocal

;; The address of the point.
Point = $09

.endscope

.scope InflateTextBuffer

;; The lines of the font.
NewHeight = $09

.endscope

.scope InitColorTable

;; The address of the caller's table.
Table = $09

.endscope

.scope InitPort

;; The address of the port.
NewPort = $09

.endscope

.scope InsetRect continued

;; The distance to the right and to the left.
Across = $09

.endscope

.scope InsetRgn

;; The distance down and up.
Down = $09

.endscope

.scope InvertArc

;; The angle of the arc, in degrees.
GivenAngle = $09

.endscope

.scope InvertOval

;; The address of the oval's rectangle.
Rectangle = $09

.endscope

.scope InvertPoly

;; The handle of the polygon.
Polygon = $09

.endscope

.scope InvertRRect

;; The height of an oval of the corners.
CornerHeight = $09

.endscope

.scope InvertRgn

;; The handle of the region.
Region = $09

.endscope

.scope Line

;; The distance down.
Down = $09

.endscope

.scope LineTo

;; The line of the end.
NewLine = $09

.endscope

.scope LoWord

;; The number.
Number = $09

.endscope

.scope LoadFastFont continued

;; Its handle.
MessageHandle = $09

.endscope

.scope LoadFile

;; The last word of the results, which the error replaces.
LastWord = $09

.endscope

.scope LoadOneTool

;; The lowest version that will do.
Version = $09

.endscope

.scope LocalToGlobal

;; The address of the point.
Point = $09

.endscope

.scope LongDivide

;; The divisor.
Divisor = $09

.endscope

.scope LongMul

;; One integer.
Multiplier = $09

.endscope

.scope MapPoly

;; The address of the rectangle that is mapped to.
TargetRectangle = $09

.endscope

.scope MapPt

;; The address of the rectangle that is mapped to.
TargetRectangle = $09

.endscope

.scope MapRect

;; The address of the rectangle that is mapped to.
TargetRectangle = $09

.endscope

.scope MapRgn

;; The address of the rectangle that is mapped to.
TargetRectangle = $09

.endscope

.scope Move

;; The distance down.
Down = $09

.endscope

.scope MoveCursor

;; The line.
MovedLine = $09

.endscope

.scope MovePortTo

;; The top.
NewTop = $09

.endscope

.scope MoveTo

;; The line.
NewLine = $09

.endscope

.scope Multiply

;; One integer.
Multiplier = $09

.endscope

.scope Munger continued

;; The text's start, and later the byte after the match.
TextAddress = $09

.endscope


;; The address of an accessory's entry in the list.
NdaEntry = $09

.scope NewRgn

;; The handle of the region.
NewRegion = $09

.endscope

.scope OffsetPoly

;; The distance down.
Down = $09

.endscope

.scope OffsetRect continued

;; The distance across.
Across = $09

.endscope

.scope OffsetRgn

;; The distance down.
Down = $09

.endscope

.scope OpenPoly

;; The handle of the polygon.
Result = $09

.endscope

.scope OpenPort

;; The address of the port.
NewPort = $09

.endscope

.scope OperateOnRegions

;; The handle of the region for the result.
Result = $09

.endscope

.scope PPToPort

;; The mode.
GivenMode = $09

.endscope

.scope PackBytes continued

;; The end of the room, less the bytes of the longest packet.
End = $09

.endscope

.scope PaintArc

;; The angle of the arc, in degrees.
GivenAngle = $09

.endscope

.scope PaintOval

;; The address of the oval's rectangle.
Rectangle = $09

.endscope

.scope PaintPixels

;; The address of the record.
Record = $09

.endscope

.scope PaintRRect

;; The height of an oval of the corners.
CornerHeight = $09

.endscope

.scope PosMouse

;; The caller's Y.
PlaceY = $09

.endscope

.scope PtInRgn

;; The handle of the region.
Region = $09

.endscope

.scope QDStartUp

;; The program's ID.
ProgramId = $09

.endscope

.scope ReadBRam

;; Where the bytes go.
Buffer = $09

.endscope

.scope ReadChar

;; Not 0 to write the character to the output too.
Echo = $09

.endscope

.scope ReadLine

;; Not 0 to write the characters to the output too.
Echo = $09

.endscope

.scope ReadMouse2

;; The caller's result for the mode.
Mode = $09

.endscope

.scope ReadMouse

;; The first of the caller's results: the mode in the low byte and the status in the high byte.
ModeAndStatus = $09

.endscope

.scope RectInRgn

;; The handle of the region.
Region = $09

.endscope

.scope RectRgn

;; The address of the rectangle.
Rectangle = $09

.endscope

.scope RestoreBufDims

;; The address of the caller's record.
Record = $09

.endscope

.scope SaveBufDims

;; The address of the caller's record.
Record = $09

.endscope

.scope ServeMouse

;; The caller's result.
Status = $09

.endscope

.scope SetAbsClamp continued

;; The caller's low limit of Y.
LowY = $09

.endscope

.scope SetArcRot

;; The value.
NewValue = $09

.endscope

.scope SetAutoKeyLimit

;; The caller's limit.
Limit = $09

.endscope

.scope SetBufDims

;; The widest character of the largest font, with what reaches over its box, in pixels.
NewExtra = $09

.endscope

.scope SetClip

;; The handle of the region.
Region = $09

.endscope

.scope SetColorEntry continued

;; The number of the color.
Entry = $09

.endscope

.scope SetColorTable

;; The address of the caller's table.
Table = $09

.endscope

.scope SetCursor

;; The address of the cursor's record.
NewCursor = $09

.endscope

.scope SetEmptyRgn

;; The handle of the region.
Region = $09

.endscope

.scope SetFont

;; The handle of the font.
NewFont = $09

.endscope

.scope SetFontID

;; The long.
NewLong = $09

.endscope

.scope SetHeartBeat

;; The task.
Task = $09

.endscope

.scope SetInGlobals

;; The bits to set in a character.
OrMask = $09

.endscope

.scope SetIntUse

;; 0 to move the cursor at once.
UseInterrupts = $09

.endscope

.scope SetKeyTranslation

;; The caller's number of the table: 0 for none, or a negative one for that of the setting.
Number = $09

.endscope

.scope SetMasterSCB

;; The mode.
NewMode = $09

.endscope

.scope SetMouse

;; The caller's mode.
NewMode = $09

.endscope

.scope SetOrigin

;; The top.
NewTop = $09

.endscope

.scope SetPenSize

;; The height.
NewHeight = $09

.endscope

.scope SetPenState

;; The address of the pen's state.
Record = $09

.endscope

.scope SetPort

;; The address of the port.
NewPort = $09

.endscope

.scope SetPortLoc

;; The address of the caller's description of an image.
Record = $09

.endscope

.scope SetPortRect

;; The address of the rectangle.
Rectangle = $09

.endscope

.scope SetPortSize

;; The height.
NewHeight = $09

.endscope

.scope SetPt continued

;; The column.
NewColumn = $09

.endscope

.scope SetRandSeed

;; The seed.
NewSeed = $09

.endscope

.scope SetRect continued

;; The column right of the rectangle.
NewRight = $09

.endscope

.scope SetRectRgn

;; The line below the rectangle.
NewBottom = $09

.endscope

.scope SetSCB continued

;; The line.
ScanLine = $09

.endscope

.scope SetSolidBackPat

;; The number of the color.
Color = $09

.endscope

.scope SetSolidPenPat

;; The number of the color.
Color = $09

.endscope

.scope SetSysFont

;; The handle of the font.
NewFont = $09

.endscope

.scope SetTSPtr continued

;; The address of the table in RAM.
Tools = $09

.endscope

.scope SetVisRgn

;; The handle of the region.
Region = $09

.endscope

.scope StringBounds

;; The address for the rectangle.
Rectangle = $09

.endscope

.scope StringWidth

;; The address of the text: its length in a byte, and then the characters.
GivenText = $09

.endscope

.scope TextBounds

;; The address for the rectangle.
Rectangle = $09

.endscope

.scope TextReadBlock

;; Not 0 to write the characters to the output too.
Echo = $09

.endscope

.scope TextWidth

;; The count of characters.
GivenLength = $09

.endscope

.scope TextWriteBlock

;; The count of characters.
Count = $09

.endscope

.scope TranslateKey continued

;; The key, in the caller's message, below the kept handle.
Key = $09

.endscope

.scope UDivide

;; The divisor.
Divisor = $09

.endscope

.scope UnPackBytes continued

;; The end of the packets.
End = $09

.endscope

.scope WriteBRam

;; The program's bytes.
Buffer = $09

.endscope

.scope WriteCString

;; The string's address.
String = $09

.endscope

.scope X2Frac

;; The address of the extended number, and then its exponent.
Extended = $09

.endscope

.scope CallDriver continued

;; The driver's parameter, and then its A.
Parameter = $0A

.endscope

.scope CtlTextDev

;; The control code.
Code = $0A

.endscope

.scope GetInputDevice

;; The device's slot, or the address of its driver in RAM.
Place = $0A

.endscope

.scope MoveCursorAtInterrupt continued

;; The line.
MovedLine = $0A

.endscope


;; The program's ID, for the memory that QuickDraw II takes.
QuickDrawOwner = $0A

.scope ReadAsciiTime continued

;; Where the characters go.
Buffer = $0A

.endscope

.scope ReadMouse2 continued

;; The caller's result for the status.
Status = $0A

.endscope

.scope SetInputDevice

;; The device's slot, or the address of its driver in RAM.
Place = $0A

.endscope

.scope StatusTextDev

;; The number of the request.
Request = $0A

.endscope

.scope AddPt continued

;; The address of the first point.
First = $0B

.endscope

.scope CharWidth continued

;; The width.
Width = $0B

.endscope

.scope ClampMouse continued

;; The caller's low limit of Y.
LowY = $0B

.endscope

.scope DivideFixed continued

;; The dividend.
Dividend = $0B

.endscope

.scope DrawText continued

;; The address of the text.
GivenText = $0B

.endscope

.scope EnterTables continued

;; The tool set's number.
ToolSet = $0B

.endscope

.scope EqualPt continued

;; The address of the first point.
First = $0B

.endscope

.scope EqualRect continued

;; The address of the first rectangle.
First = $0B

.endscope

.scope EraseArc continued

;; The angle where it starts.
GivenStart = $0B

.endscope

.scope EraseRRect continued

;; The width of that oval.
CornerWidth = $0B

.endscope

.scope FWEntry continued

;; The routine's Y.
InY = $0B

.endscope

.scope FixRatio continued

;; The dividend.
Dividend = $0B

.endscope

.scope FrameArc continued

;; The angle where it starts.
GivenStart = $0B

.endscope

.scope FrameRRect continued

;; The width of that oval.
CornerWidth = $0B

.endscope

.scope FrameRegion continued

;; The width of the pen.
PenAcross = $0B

.endscope

.scope GetAbsClamp continued

;; The caller's result for the high limit of X.
HighX = $0B

.endscope

.scope GetColorEntry continued

;; The color.
Result = $0B

.endscope

.scope GetFontLore continued

;; The address of the record.
Record = $0B

.endscope

.scope GetInGlobals continued

;; The bits to keep of it.
AndMask = $0B

.endscope

.scope GetMouseClamp continued

;; The caller's result for the low limit of Y.
LowY = $0B

.endscope

.scope GetPixel continued

;; The column.
PixelColumn = $0B

.endscope

.scope GetTSPtr continued

;; Bit 15 for a user's tool set.
UserOrSystem = $0B

.endscope

.scope GetWAP continued

;; Bit 15 for a user's tool set.
UserOrSystem = $0B

.endscope

.scope InflateTextBuffer continued

;; The width of the widest character.
NewWidth = $0B

.endscope

.scope InsetRect continued

;; The address of the rectangle.
Rectangle = $0B

.endscope

.scope InsetRgn continued

;; The distance to the right and to the left.
Across = $0B

.endscope

.scope InvertArc continued

;; The angle where it starts.
GivenStart = $0B

.endscope

.scope InvertRRect continued

;; The width of that oval.
CornerWidth = $0B

.endscope

.scope Line continued

;; The distance to the right.
Across = $0B

.endscope

.scope LineTo continued

;; The column of the end.
NewColumn = $0B

.endscope

.scope LoadOneTool continued

;; The tool set's number.
ToolSet = $0B

.endscope

.scope Move continued

;; The distance to the right.
Across = $0B

.endscope

.scope MoveCursor continued

;; The column.
MovedColumn = $0B

.endscope

.scope MovePortTo continued

;; The left edge.
NewLeft = $0B

.endscope

.scope MoveTo continued

;; The column.
NewColumn = $0B

.endscope

.scope Multiply continued

;; The other.
Multiplicand = $0B

.endscope

.scope NotEmptyRect continued

;; The caller's result.
HasInside = $0B

.endscope

.scope OffsetPoly continued

;; The distance to the right.
Across = $0B

.endscope

.scope OffsetRect continued

;; The address of the rectangle.
Rectangle = $0B

.endscope

.scope OffsetRgn continued

;; The distance to the right.
Across = $0B

.endscope

.scope PPToPort continued

;; The top in the port.
NewTop = $0B

.endscope

.scope PaintArc continued

;; The angle where it starts.
GivenStart = $0B

.endscope

.scope PaintRRect continued

;; The width of that oval.
CornerWidth = $0B

.endscope

.scope PosMouse continued

;; The caller's X.
PlaceX = $0B

.endscope

.scope Pt2Rect continued

;; The address of the second point.
Second = $0B

.endscope

.scope PtInRect continued

;; The address of the point.
Point = $0B

.endscope

.scope QDStartUp continued

;; The bytes of the widest line, or 0 for the screen's.
WidestImage = $0B

.endscope

.scope ReadAngles

;; The angle of the arc, in degrees.
GivenAngle = $0B

.endscope

.scope ReadChar continued

;; The caller's result.
Result = $0B

.endscope

.scope ReadCorners

;; The height of an oval of the corners.
CornerHeight = $0B

.endscope

.scope ReadLine continued

;; The character that ends the line, which is not kept.
EndCharacter = $0B

.endscope

.scope ReadMapRectangles

;; The address of the rectangle that is mapped to.
TargetRectangle = $0B

.endscope

.scope ReadMouse2 continued

;; The low byte of the caller's result for Y.
LowY = $0B

.endscope

.scope ReadMouse continued

;; The caller's result for Y.
PlaceY = $0B

.endscope

.scope ReadRectangle

;; The address of the rectangle.
Rectangle = $0B

.endscope

.scope ReadShape

;; The address of the rectangle.
Rectangle = $0B

.endscope

.scope ReadTimeHex

;; The result's second.
Second = $0B

.endscope

.scope ScrollRect continued

;; The address of the port.
ScrolledPort = $0B

.endscope

.scope SectRect continued

;; The address of the second rectangle.
Second = $0B

.endscope

.scope SetAbsClamp continued

;; The caller's high limit of X.
HighX = $0B

.endscope

.scope SetBufDims continued

;; The lines of the highest font.
NewHeight = $0B

.endscope

.scope SetColorEntry continued

;; The number of the table.
Number = $0B

.endscope

.scope SetInGlobals continued

;; The bits to keep of it.
AndMask = $0B

.endscope

.scope SetOrigin continued

;; The left edge.
NewLeft = $0B

.endscope

.scope SetPenSize continued

;; The width.
NewWidth = $0B

.endscope

.scope SetPortSize continued

;; The width.
NewWidth = $0B

.endscope

.scope SetPt continued

;; The address of the point.
Point = $0B

.endscope

.scope SetRect continued

;; The top.
NewTop = $0B

.endscope

.scope SetRectRgn continued

;; The column right of it.
NewRight = $0B

.endscope

.scope SubPt continued

;; The address of the first point.
First = $0B

.endscope

.scope TextReadBlock continued

;; The count of characters.
Count = $0B

.endscope

.scope TextWidth continued

;; The address of the text.
GivenText = $0B

.endscope

.scope TextWriteBlock continued

;; How far from the address they start, and then the count that is out.
Offset = $0B

.endscope

.scope TranslateKey continued

;; The modifiers, in the message's high word.
Modifiers = $0B

.endscope

.scope UDivide continued

;; The dividend.
Dividend = $0B

.endscope

.scope UnionRect continued

;; The address of the second rectangle.
Second = $0B

.endscope

.scope WriteTimeHex

;; The second.
Second = $0B

.endscope

.scope CtlTextDev continued

;; The device's number, 0 to 2.
Device = $0C

.endscope

.scope InitTextDev continued

;; The device's number, 0 to 2.
Device = $0C

.endscope

.scope MoveCursorAtInterrupt continued

;; The column.
MovedColumn = $0C

.endscope


;; The mode of the port's image: bit 7 is 1 for 640 pixels a line, 2 bits each.
PortScb = $0C

.scope ReadMouse2 continued

;; Its high byte.
HighY = $0C

.endscope

.scope ReadPattern

;; The address of the caller's pattern.
Pattern = $0C

.endscope

.scope ReadPenMask

;; The address of the caller's mask.
Mask = $0C

.endscope

.scope ReadTimeHex continued

;; The result's minute.
Minute = $0C

.endscope

.scope StatusTextDev continued

;; The device's number, 0 to 2.
Device = $0C

.endscope

.scope UnPackBytes continued

;; <Kind> as a high byte, for bit.
KindTest = $0C

.endscope

.scope WritePattern

;; The address for the pattern.
Pattern = $0C

.endscope

.scope WritePenMask

;; The address for the mask.
Mask = $0C

.endscope

.scope WriteTimeHex continued

;; The minute.
Minute = $0C

.endscope

.scope AddToQueue

;; The parameters: the header's address, and the new element's.
Header = $0D

.endscope

.scope CStringBounds continued

;; The address of the text, which a zero byte ends.
GivenText = $0D

.endscope

.scope CStringWidth continued

;; The width.
Width = $0D

.endscope

.scope CharBounds continued

;; The character.
GivenCharacter = $0D

.endscope

.scope ClampMouse continued

;; The caller's high limit of X.
HighX = $0D

.endscope

.scope CopyRgn continued

;; The handle of the region.
SourceRegion = $0D

.endscope

.scope DeleteFromQueue

;; The parameters: the header's address, and the element's.
Header = $0D

.endscope

.scope DivideFixed continued

;; The ratio.
Ratio = $0D

.endscope

.scope EmptyRgn continued

;; $FFFF when it is, or 0.
IsEmpty = $0D

.endscope

.scope EqualRgn continued

;; The handle of the other.
First = $0D

.endscope

.scope EraseArc continued

;; The address of the oval's rectangle.
Rectangle = $0D

.endscope

.scope EraseRRect continued

;; The address of the rectangle.
Rectangle = $0D

.endscope

.scope FWEntry continued

;; The routine's X.
InX = $0D

.endscope

.scope FillArc continued

;; The angle of the arc, in degrees.
GivenAngle = $0D

.endscope

.scope FillOval continued

;; The address of the oval's rectangle.
Rectangle = $0D

.endscope

.scope FillPoly continued

;; The handle of the polygon.
Polygon = $0D

.endscope

.scope FillRRect continued

;; The height of an oval of the corners.
CornerHeight = $0D

.endscope

.scope FillRect continued

;; The address of the rectangle.
Rectangle = $0D

.endscope

.scope FillRgn continued

;; The handle of the region.
Region = $0D

.endscope

.scope FindInQueue continued

Link = $0D

.endscope

.scope FixATan2 continued

;; The horizontal coordinate, then the quotient's square, and then the flags at <AddUp>.
Horizontal = $0D

.endscope

.scope FixRatio continued

;; The caller's result.
Quotient = $0D

.endscope

.scope FixRound continued

;; The caller's result.
Result = $0D

.endscope

.scope Frac2Fix continued

;; The caller's result.
Result = $0D

.endscope

.scope Frac2X continued

;; The Fixed or the Frac.
Number = $0D

.endscope

.scope FracMul continued

;; The first number: the dividend of a division, and then its remainder.
First = $0D

.endscope

.scope FracSin continued

;; The square of that, and then the caller's result.
Square = $0D

.endscope

.scope FracSqrt continued

;; The caller's result. While the high word is made, the low word has the bit that is tried.
Root = $0D

.endscope

.scope FrameArc continued

;; The address of the oval's rectangle.
Rectangle = $0D

.endscope

.scope FrameRRect continued

;; The address of the rectangle.
Rectangle = $0D

.endscope

.scope FrameRegion continued

;; The height of the pen.
PenDown = $0D

.endscope

.scope GetAbsClamp continued

;; The caller's result for the low limit of X.
LowX = $0D

.endscope

.scope GetColorTable continued

;; The number of the screen's table.
Number = $0D

.endscope

.scope GetMouseClamp continued

;; The caller's result for the high limit of X.
HighX = $0D

.endscope

.scope GetPixel continued

;; The color.
Result = $0D

.endscope

.scope GetTSPtr continued

;; The caller's result.
Result = $0D

.endscope

.scope GetWAP continued

;; The caller's result.
Result = $0D

.endscope

.scope InsetRgn continued

;; The handle of the region.
Region = $0D

.endscope

.scope Int2Hex continued

;; The text's length.
Length = $0D

.endscope

.scope InvertArc continued

;; The address of the oval's rectangle.
Rectangle = $0D

.endscope

.scope InvertRRect continued

;; The address of the rectangle.
Rectangle = $0D

.endscope

.scope LoWord continued

;; The caller's result.
Result = $0D

.endscope

.scope LoadFastFont continued

;; The number of the open file.
File = $0D

.endscope

.scope LoadToolSet continued

;; 0 when the set may be in the special memory, or <LOAD_NO_SPECIAL>.
Special = $0D

.endscope

.scope Long2Hex continued

;; The text's length.
Length = $0D

.endscope

.scope LongDivide continued

;; The dividend.
Dividend = $0D

.endscope

.scope LongMul continued

;; The other.
Multiplicand = $0D

.endscope

.scope MapPoly continued

;; The address of the rectangle that is mapped from.
FirstRectangle = $0D

.endscope

.scope MapPt continued

;; The address of the rectangle that is mapped from.
FirstRectangle = $0D

.endscope

.scope MapRect continued

;; The address of the rectangle that is mapped from.
FirstRectangle = $0D

.endscope

.scope MapRgn continued

;; The address of the rectangle that is mapped from.
FirstRectangle = $0D

.endscope

.scope Multiply continued

;; The caller's result. The multiplier goes out of it at the bottom as the product comes in.
Product = $0D

.endscope

.scope Munger continued

;; The text's size, and later the bytes after the match.
Left = $0D

.endscope


;; An accessory's handle, for <GetNdaRecord>.
NdaHandle = $0D

.scope OffsetPoly continued

;; The handle of the polygon.
Polygon = $0D

.endscope

.scope OffsetRgn continued

;; The handle of the region.
Region = $0D

.endscope

.scope OperateOnRegions continued

;; The handle of the second region.
Second = $0D

.endscope

.scope PPToPort continued

;; The left edge in the port.
NewLeft = $0D

.endscope

.scope PackBytes continued

;; The packet before, or -1.
LastPacket = $0D

.endscope

.scope PaintArc continued

;; The address of the oval's rectangle.
Rectangle = $0D

.endscope

.scope PaintRRect continued

;; The address of the rectangle.
Rectangle = $0D

.endscope

.scope PtInRgn continued

;; The address of the point.
Point = $0D

.endscope

.scope PutString continued

;; The string's address.
String = $0D

.endscope

.scope QDStartUp continued

;; The mode of the machine's screen.
NewMaster = $0D

.endscope

.scope ReadAngles continued

;; The angle where it starts.
GivenStart = $0D

.endscope

.scope ReadCorners continued

;; The width of that oval.
CornerWidth = $0D

.endscope

.scope ReadLine continued

;; The most characters.
Count = $0D

.endscope

.scope ReadMouse2 continued

;; The low byte of the caller's result for X.
LowX = $0D

.endscope

.scope ReadMouse continued

;; The caller's result for X.
PlaceX = $0D

.endscope

.scope ReadTimeHex continued

;; The result's hour.
Hour = $0D

.endscope

.scope RectInRgn continued

;; The address of the rectangle.
Rectangle = $0D

.endscope

.scope RectRgn continued

;; The handle of the region.
Region = $0D

.endscope

.scope ScalePt continued

;; The address of the rectangle that gives the new size.
TargetRectangle = $0D

.endscope

.scope ScrollRect continued

;; The distance down.
Down = $0D

.endscope

.scope SetAbsClamp continued

;; The caller's low limit of X.
LowX = $0D

.endscope

.scope SetBufDims continued

;; The bytes of the widest line of an image.
NewWidth = $0D

.endscope

.scope SetColorTable continued

;; The number of the screen's table.
Number = $0D

.endscope

.scope SetRect continued

;; The left edge.
NewLeft = $0D

.endscope

.scope SetRectRgn continued

;; Its top.
NewTop = $0D

.endscope

.scope SetTSPtr continued

;; The address of the work area pointer table.
WorkAreas = $0D

.endscope

.scope SetWAP continued

;; The address of the work area.
NewArea = $0D

.endscope

.scope SolidPattern

;; The number of the color.
Color = $0D

.endscope

.scope StringBounds continued

;; The address of the text: its length in a byte, and then the characters.
GivenText = $0D

.endscope

.scope StringWidth continued

;; The width.
Width = $0D

.endscope

.scope TextBounds continued

;; The count of characters.
GivenLength = $0D

.endscope

.scope TextReadBlock continued

;; How far from the address they go, and then the count that came.
Offset = $0D

.endscope

.scope TextWriteBlock continued

;; The address.
TextAddress = $0D

.endscope

.scope UDivide continued

;; The caller's quotient.
Quotient = $0D

.endscope

.scope UnPackBytes continued

;; The packet's first byte, and the one after it.
Kind = $0D

.endscope

.scope WriteTimeHex continued

;; The hour.
Hour = $0D

.endscope

.scope X2Frac continued

;; The caller's result.
Result = $0D

.endscope

.scope FindCursorSize

;; The address of the cursor's record.
NewCursor = $0E

.endscope

.scope GetInputDevice continued

;; Its type. The high byte stays as it was.
Type = $0E

.endscope


;; The address of the port's image.
PortImage = $0E

.scope ReadMouse2 continued

;; Its high byte.
HighX = $0E

.endscope

.scope ReadTimeHex continued

;; The result's year, from 1900.
Year = $0E

.endscope

.scope SetDAStrPtr continued

;; The caller's address of the table of texts.
Strings = $0E

.endscope

.scope SetInputDevice continued

;; <DEVICE_BASIC>, <DEVICE_PASCAL> or <DEVICE_RAM>. The code does not check it.
Type = $0E

.endscope

.scope WriteTimeHex continued

;; The year, from 1900.
Year = $0E

.endscope

.scope ClampMouse continued

;; The caller's low limit of X.
LowX = $0F

.endscope

.scope Dec2Int continued

;; Not 0 for a number that can have a sign.
IsSigned = $0F

.endscope

.scope Dec2Long continued

;; Not 0 for a number that can have a sign.
IsSigned = $0F

.endscope

.scope EqualPt continued

;; The caller's result.
Same = $0F

.endscope

.scope EqualRect continued

;; The caller's result.
Same = $0F

.endscope

.scope FWEntry continued

;; The routine's A.
InA = $0F

.endscope

.scope FillArc continued

;; The angle where it starts.
GivenStart = $0F

.endscope

.scope FillRRect continued

;; The width of that oval.
CornerWidth = $0F

.endscope

.scope GetFontLore continued

;; The bytes that are written.
WrittenSize = $0F

.endscope

.scope GetMouseClamp continued

;; The caller's result for the low limit of X.
LowX = $0F

.endscope

.scope Hex2Int continued

;; The text's length.
Length = $0F

.endscope

.scope Hex2Long continued

;; The text's length.
Length = $0F

.endscope

.scope Int2Dec continued

;; Not 0 for a number with a sign.
IsSigned = $0F

.endscope

.scope Int2Hex continued

;; The text's address.
TextAddress = $0F

.endscope

.scope LoadFastFont continued

;; The font's bytes. In <FindFastFont> this and the word before aren't in use.
Size = $0F

.endscope

.scope LoadToolSet continued

;; The lowest version that will do.
Version = $0F

.endscope

.scope Long2Dec continued

;; Not 0 for a number with a sign.
IsSigned = $0F

.endscope

.scope Long2Hex continued

;; The text's address.
TextAddress = $0F

.endscope

.scope Munger continued

;; Where the bytes after the match go, and later where the pad characters go.
NewPlace = $0F

.endscope

.scope PPToPort continued

;; The address of the rectangle in the source.
Rectangle = $0F

.endscope

.scope Pt2Rect continued

;; The address of the first point.
First = $0F

.endscope

.scope PtInRect continued

;; The caller's result.
Inside = $0F

.endscope

.scope QDStartUp continued

;; The address of the three pages in bank 0.
WorkArea = $0F

.endscope

.scope ReadLine continued

;; The address for the next one.
Buffer = $0F

.endscope

.scope ReadMapRectangles continued

;; The address of the rectangle that is mapped from.
FirstRectangle = $0F

.endscope

.scope ReadTimeHex continued

;; The result's day of the month, from 0.
Day = $0F

.endscope

.scope ScrollRect continued

;; The distance to the right.
Across = $0F

.endscope

.scope SectRect continued

;; The address of the first rectangle.
First = $0F

.endscope

.scope SetRect continued

;; The address of the rectangle.
Rectangle = $0F

.endscope

.scope SetRectRgn continued

;; Its left edge.
NewLeft = $0F

.endscope

.scope TextBounds continued

;; The address of the text.
GivenText = $0F

.endscope

.scope TextReadBlock continued

;; The address for the next one.
Buffer = $0F

.endscope

.scope TextWidth continued

;; The width.
Width = $0F

.endscope

.scope UDivide continued

;; The caller's remainder.
Remainder = $0F

.endscope

.scope UnionRect continued

;; The address of the first rectangle.
First = $0F

.endscope

.scope WriteTimeHex continued

;; The day of the month, from 0.
Day = $0F

.endscope


;; The address of the caller's event record.
EventRecord = $10

.scope ReadTimeHex continued

;; The result's month, from 0.
Month = $10

.endscope

.scope StatusID continued

;; The ID.
Tag = $10

.endscope

.scope WriteTimeHex continued

;; The month, from 0.
Month = $10

.endscope

.scope AddToQueue continued

NewElement = $11

.endscope

.scope Dec2Int continued

;; The text's length.
Length = $11

.endscope

.scope Dec2Long continued

;; The text's length.
Length = $11

.endscope

.scope DeleteFromQueue continued

Element = $11

.endscope

.scope EqualRgn continued

;; $FFFF when they are, or 0.
AreEqual = $11

.endscope

.scope FWEntry continued

;; What the routine leaves in Y.
OutY = $11

.endscope

.scope FillArc continued

;; The address of the oval's rectangle.
Rectangle = $11

.endscope

.scope FillRRect continued

;; The address of the rectangle.
Rectangle = $11

.endscope

.scope FixATan2 continued

;; The caller's result. The first word has the flags at first.
Result = $11

.endscope

.scope FracMul continued

;; The caller's result.
Result = $11

.endscope

.scope GetFuncPtr continued

;; The tool set's number, and the function's in the byte after it.
ToolSet = $11

.endscope

.scope Hex2Int continued

;; The text's address.
TextAddress = $11

.endscope

.scope Hex2Long continued

;; The text's address.
TextAddress = $11

.endscope

.scope InstallCDA continued

;; The caller's handle of the accessory.
Accessory = $11

.endscope

.scope Int2Dec continued

;; The text's length.
Length = $11

.endscope

.scope LoadToolSet continued

;; The tool set's number.
ToolSet = $11

.endscope

.scope LoadTools continued

;; The address of the list.
List = $11

.endscope

.scope Long2Dec continued

;; The text's length.
Length = $11

.endscope

.scope LongDivide continued

;; The caller's quotient.
Quotient = $11

.endscope

.scope LongMul continued

;; The caller's result. The multiplier goes out of it at the bottom as the product comes in.
Product = $11

.endscope

.scope MapPoly continued

;; The handle of the polygon.
Polygon = $11

.endscope

.scope MapPt continued

;; The address of the point.
Point = $11

.endscope

.scope MapRect continued

;; The address of the rectangle.
Rectangle = $11

.endscope

.scope MapRgn continued

;; The handle of the region.
Region = $11

.endscope


;; The address of the accessory itself.
NdaRecord = $11

.scope OperateOnRegions continued

;; The handle of the first region.
First = $11

.endscope

.scope PackBytes continued

;; The bytes that are left.
Left = $11

.endscope

.scope PtInRgn continued

;; 1 when the region has it, or 0. ROM 03 gives $FFFF.
IsInside = $11

.endscope

.scope RectInRgn continued

;; 1 when they do, or 0.
IsShared = $11

.endscope

.scope RemoveCDA continued

;; The caller's handle of the accessory.
Accessory = $11

.endscope

.scope ScalePt continued

;; The address of the rectangle that gives the old size.
SourceRectangle = $11

.endscope

.scope ScrollRect continued

;; The address of the rectangle.
GivenRectangle = $11

.endscope

.scope SendEvent continued

;; The event, which is the call's parameter.
Event = $11

.endscope

.scope SetRectRgn continued

;; The handle of the region.
Region = $11

.endscope

.scope SetTSPtr continued

;; A table's handle.
Handle = $11

.endscope

.scope SetWAP continued

;; The tool set's number, and then the address of the work area pointer table.
Table = $11

.endscope

.scope SystemTask continued

;; The address of that count.
Ticks = $11

.endscope

.scope UnPackBytes continued

;; The bytes of room that are left.
Left = $11

.endscope

.scope DeleteID continued

;; The ID.
Tag = $12

.endscope


;; The bytes from one line of the image to the next.
PortRowBytes = $12

.scope ReadTimeHex continued

;; The result's weekday, 1 for Sunday. The byte before it stays as it was.
Weekday = $12

.endscope

.scope SetDAStrPtr continued

;; The caller's handle of the accessory.
Accessory = $12

.endscope

.scope SystemEvent continued

;; The event's kind.
Kind = $12

.endscope

.scope Dec2Int continued

;; The text's address.
TextAddress = $13

.endscope

.scope Dec2Long continued

;; The text's address.
TextAddress = $13

.endscope

.scope FWEntry continued

;; What it leaves in X.
OutX = $13

.endscope

.scope GetFuncPtr continued

;; Bit 15 for a user's tool set.
UserOrSystem = $13

.endscope

.scope Int2Dec continued

;; The text's address.
TextAddress = $13

.endscope

.scope Int2Hex continued

;; The number.
Number = $13

.endscope

.scope LoadToolSet continued

;; What <Special> is for the next set.
NextSpecial = $13

.endscope

.scope Long2Dec continued

;; The text's address.
TextAddress = $13

.endscope

.scope Long2Hex continued

;; The number.
Number = $13

.endscope

.scope Munger continued

;; The pad character.
Pad = $13

.endscope

.scope PPToPort continued

;; The address of the source's description.
Record = $13

.endscope

.scope PackBytes continued

;; After a packet <PACKET_REPEATED_FOURS>: its byte, and the byte after it.
LastBytes = $13

.endscope

.scope ReadLine continued

;; The caller's result.
Result = $13

.endscope

.scope ScrollRect continued

;; The caller's region for what the pixels leave, or 0.
UpdateRegion = $13

.endscope

.scope SectRect continued

;; The caller's result.
Shared = $13

.endscope

.scope SetWAP continued

;; Bit 15 for a user's tool set.
UserOrSystem = $13

.endscope


;; The top of the image, in the port's coordinates.
BoundsTop = $14

.scope GetNewID continued

;; The caller's type, and the bits of its own.
Tag = $14

.endscope


;; The address of the data for the journal's driver.
JournalData = $14

.scope FWEntry continued

;; What it leaves in A.
OutA = $15

.endscope

.scope GetFuncPtr continued

;; The caller's result.
Result = $15

.endscope

.scope Hex2Int continued

;; The caller's result.
Result = $15

.endscope

.scope Hex2Long continued

;; The caller's result.
Result = $15

.endscope

.scope LongDivide continued

;; The caller's remainder.
Remainder = $15

.endscope

.scope Munger continued

;; The caller's D.
OldDirect = $15

.endscope


;; The list's handle, which is the Desk Manager's work area pointer.
NdaListHandle = $15

.scope PackBytes continued

;; The caller's D.
OldDirect = $15

.endscope

.scope ScalePt continued

;; The address of the point.
Point = $15

.endscope

.scope SetTSPtr continued

;; The two return addresses.
Returns = $15

.endscope

.scope UnPackBytes continued

;; The caller's D.
OldDirect = $15

.endscope


;; The left edge of the image, in the port's coordinates.
BoundsLeft = $16

.scope GetNewID continued

;; The caller's result.
Result = $16

.endscope

.scope Dec2Int continued

;; The caller's result.
Result = $17

.endscope

.scope Dec2Long continued

;; The caller's result.
Result = $17

.endscope

.scope FWEntry continued

;; Its flags, in the high byte, and in ROM 00 in the low one.
OutFlags = $17

.endscope

.scope Int2Dec continued

;; The number.
Number = $17

.endscope

.scope Long2Dec continued

;; The number.
Number = $17

.endscope


;; The line below the image.
BoundsBottom = $18

.scope LoadFastFont continued

;; The caller's long.
Result = $18

.endscope


;; The column right of the image.
BoundsRight = $1A

;; The offset of an entry in the queue.
QueueEntry = $1A

.scope ScrollRect continued

;; The distance down.
MoveDown = $1B

.endscope

.scope SetTSPtr continued

;; The function pointer table for the set.
NewFunctions = $1B

.endscope


;; The address of a record, or of a point.
EventPlace = $1C

;; The top of the port's rectangle.
PortTop = $1C

.scope Munger continued

;; The address of the word with the pad character.
PadAddress = $1D

.endscope

.scope PackBytes continued

;; The bytes of the room.
RoomSize = $1D

.endscope

.scope ScrollRect continued

;; The distance across.
MoveAcrossBy = $1D

.endscope

.scope UnPackBytes continued

;; The address of the count of bytes to unpack.
SizeAddress = $1D

.endscope


;; The left edge of the port's rectangle.
PortLeft = $1E

.scope PackBytes continued

;; Where the packets go.
Room = $1F

.endscope

.scope ScrollRect continued

;; The address of the rectangle.
Rectangle = $1F

.endscope

.scope SetTSPtr continued

;; The tool set's number.
ToolSet = $1F

.endscope


;; The flags of an activate event.
ActivateFlags = $20

;; The line below the port's rectangle.
PortBottom = $20

.scope AddToRunQ

;; The caller's address of the item.
Item = $21

.endscope

.scope CloseNDA

;; The caller's reference from <OpenNDA>.
Reference = $21

.endscope

.scope CloseNDAByWinPtr

;; The caller's window.
Window = $21

.endscope

.scope DeskStatus

;; The caller's result.
Status = $21

.endscope

.scope FixAppleMenu continued

;; The caller's number of the menu.
MenuNumber = $21

.endscope

.scope GetNumNDAs

;; The caller's result.
Count = $21

.endscope

.scope InstallNDA continued

;; The caller's handle of the accessory.
NewNda = $21

.endscope

.scope Munger continued

;; The count of the new bytes.
NewSize = $21

.endscope

.scope OpenNDA

;; The caller's number of the accessory, from 1.
Number = $21

.endscope

.scope RemoveFromRunQ

;; The caller's address of the item.
Item = $21

.endscope

.scope RemoveNDA continued

;; The caller's handle of the accessory.
OldNda = $21

.endscope

.scope SendEvent continued

;; The caller's result.
Used = $21

.endscope

.scope SetTSPtr continued

;; Bit 15 for a user's tool set.
UserOrSystem = $21

.endscope

.scope SystemClick

;; The part of the window, from `FindWindow`.
Part = $21

.endscope

.scope SystemEdit

;; The caller's code: 1 for undo, and then cut, copy, paste and clear.
EditCommand = $21

.endscope

.scope UnPackBytes continued

;; The address of the pointer to their place.
PointerAddress = $21

.endscope


;; The events that <PostEvent> takes, a bit each.
EventMask = $22

;; The column right of the port's rectangle.
PortRight = $22

.scope SystemEvent continued

;; The caller's result.
Used = $22

.endscope

.scope Munger continued

;; The new bytes.
New = $23

.endscope

.scope OpenNDA continued

;; The caller's result: the offset of its entry in the list.
Reference = $23

.endscope

.scope PackBytes continued

;; The address of the count of bytes to pack.
SizeAddress = $23

.endscope

.scope SystemClick continued

;; The window.
ClickedWindow = $23

.endscope

.scope SystemEdit continued

;; The caller's result: what the accessory gives, or 0 without one.
Used = $23

.endscope


;; The Monitor's cursor column, in page zero.
CursorColumn = $24

;; The address of the current port.
Port = $24

;; The handle of the queue.
QueueHandle = $24

;; The Monitor's cursor row, in page zero.
CursorRow = $25

.scope UnPackBytes continued

;; The bytes of the packets.
PacketsSize = $25

.endscope

.scope Munger continued

;; The count of the bytes to look for.
TargetSize = $27

.endscope

.scope PackBytes continued

;; The address of the pointer to them.
PointerAddress = $27

.endscope

.scope SystemClick continued

;; The address of the event.
ClickEvent = $27

.endscope

.scope UnPackBytes continued

;; The packets.
Packets = $27

.endscope


;; The bytes of the widest image, which gives the size of the masks.
MaximumWidth = $28

;; The address of the queue.
Queue = $28

.scope Munger continued

;; Those bytes, or 0 to replace the first bytes of the text.
TargetAddress = $29

.endscope

.scope DrawTextBuffer

;; The offset of the next word in the image.
ImagePlace = $2A

.endscope

.scope SlopeToAngle

;; The angle, in degrees from the top, clockwise.
Angle = $2A

.endscope


;; An address, or two words, of the routine at work.
Work = $2A

.scope PackBytes continued

;; The caller's result: the bytes of the packets.
Result = $2B

.endscope

.scope UnPackBytes continued

;; The caller's result: the bytes of the packets that are done.
Result = $2B

.endscope

.scope AddCharacter

;; The first bit of the character in the font's image.
ImagePlace = $2C

.endscope

.scope DrawTextBuffer continued

;; The offset of the next word in the text buffer.
BufferPlace = $2C

.endscope


;; The count of the queue's entries.
QueueCount = $2C

.scope SlopeToAngle continued

;; Not 0 when the slope is negative, or in <AngleToSlope> for an angle above 90 degrees.
IsMirrored = $2C

.endscope

.scope UnderlineText

;; $FFFF when the font has a line below the underline, or 0.
SecondLine = $2C

.endscope

.scope Munger continued

;; The address of the text's size.
SizeAddress = $2D

.endscope

.scope SendToFront

;; The event.
FrontEvent = $2D

.endscope

.scope SendToWindow

;; The event.
WindowEvent = $2D

.endscope

.scope AddCharacter continued

;; Its place in a word.
ImageBit = $2E

.endscope

.scope DrawTextBuffer continued

;; The text's color, for a whole word.
TextColor = $2E

.endscope


;; The offset of the oldest entry, or 0.
FirstEntry = $2E

.scope ReadPenSize

;; The height of the pen.
PenDown = $2E

.endscope

.scope SlopeToAngle continued

;; The slope of the line.
Slope = $2E

.endscope

.scope UnderlineText continued

;; The bit that goes to the next word.
CarryBit = $2E

.endscope


;; Another address, or two words.
Work2 = $2E

.scope DrawTextBuffer continued

;; The mode of the text. Bit 15 turns the text buffer over.
TextMode = $30

.endscope


;; The text's mode.
FastMode = $30

;; The offset of the newest entry, or 0.
LastEntry = $30

.scope ReadPenSize continued

;; The width of the pen.
PenAcross = $30

.endscope

.scope Munger continued

;; The address of the pointer to the text.
PointerAddress = $31

.endscope


;; The Monitor's mask for the characters, in page zero.
InverseFlag = $32

;; Not 0 while only the mouse events of <WantedButton> count.
OneButton = $32

;; The button that <StillDown> and <WaitMouseUp> have as their parameter.
WantedButton = $34

.scope Munger continued

;; The caller's result: -1 when the bytes are not in the text.
Result = $35

.endscope


;; The hook of the Monitor's character output.
BasicOutput = $36

;; Not 0 when a switch event is waiting.
SwitchPending = $36

;; The hook of the Monitor's character input.
BasicInput = $38

;; Not 0 when the Window Manager uses the Event Manager.
HaveWindows = $38

;; What to do with a shape: <VERB_FRAME> to <VERB_FILL>. For text, what the characters come from.
Verb = $38

;; The kind of shape, <SHAPE_LINE> to <SHAPE_PIXELS>.
Shape = $3A

;; Not 0 for <GetNextEvent>, and 0 for <EventAvail>.
TakeEvent = $3A

;; A handle for <GetFromHandle>, or the address of a table, in the direct page.
DeskHandle = $3C

;; The handle of the memory for the masks and the scans of the regions.
MaskHandle = $3C

;; Not 0 for <GetOSEvent>, and 0 for <OSEventAvail>.
TakeEntry = $3C

;; Not 0 when there is a mouse.
HaveMouse = $3E

;; The address from <GetFromHandle>, in the direct page.
DeskPointer = $40

;; The line that is drawn.
LineNumber = $40

;; Not 0 when <MouseTask> reads the mouse, because it has no interrupts here.
MousePolled = $40

;; The program's handler of the mouse's interrupt.
OldMouseHandler = $42

;; The shift of the pixels, or of a pattern.
PixelShift = $42

;; The handle of the text buffer.
TextBufferHandle = $44

;; The program's handler of the keyboard's interrupt.
OldKeyboardHandler = $46

;; The words of a line of the text buffer.
TextBufferWords = $48

;; The program's handler of Control-Apple-Escape.
OldDeskHandler = $4A

;; The lines of the text buffer.
TextBufferLines = $4A

;; The address of the mask of one line of the image: bits that are 1 may change.
PixelMask = $4C

;; The program's handler of the keyboard buffer's flush.
OldFlushHandler = $4E

;; The lines of a new text buffer.
NewBufferLines = $50

;; The handle of the first region: the port's clipping region, or a region that a call works on.
RegionA = $50

;; Negative when the cursor moves at a scan line's interrupt.
CursorInterrupts = $52

;; The width of a new text buffer, in pixels.
NewBufferWidth = $52

;; The program's handler of vertical blanking.
OldBlankHandler = $52

;; Not 0 while a move waits for the scan line's interrupt.
LineWaiting = $54

;; The words of a line of a new text buffer.
NewBufferWords = $54

;; The address of the first region.
RegionAData = $54

;; The Control Panel's setting for the keyboard's buffer.
KeyboardBuffered = $56

;; Not 0 for a text buffer whose size a program sets with <ForceBufDims>, or the widest character that
;; `InflateTextBuffer` has room for.
NewBufferForced = $56

;; The line of the cursor's hot spot.
PointerLine = $56

;; Whether the keyboard's interrupt was on.
KeyboardWasOn = $58

;; The column of the cursor's hot spot.
PointerColumn = $58

;; The address of the first region's scan.
ScanA = $58

;; Whether the interrupt of vertical blanking was on.
BlankWasOn = $5A

;; The line for the next interrupt.
NewLine = $5A

;; The address of the first region's mask, a bit for each pixel of a line.
MaskA = $5C

;; The column for the next interrupt.
NewColumn = $5C

;; The mouse's mode.
OldMouseMode = $5C

;; The lines of the cursor.
CursorHeight = $5E

;; The processor's status, twice.
OldStatus = $5E

;; The words of a line of the cursor.
CursorWords = $60

;; The program's ID.
EventOwner = $60

;; The handle of the second region: the port's visible region, or the other region of a call.
RegionB = $60

;; The top of the cursor on the screen.
CursorTop = $62

;; Not 0 when the caller's record keeps what it has if there is no event.
KeepRecord = $62

;; The entries that may be in the queue for a repeated key to go into it, plus 1.
AutoKeyLimit = $64

;; The left edge of the cursor on the screen.
CursorLeft = $64

;; The address of the second region.
RegionBData = $64

;; The line below the cursor.
CursorBottom = $66

;; The handle of the keystroke translation table, or 0 for none.
KeyTableHandle = $66

;; The column right of the cursor.
CursorRight = $68

;; The address of the second region's scan.
ScanB = $68

;; The mode of the screen for the cursor.
CursorScb = $6A

;; The dead key that waits for the next one, or 0.
DeadKey = $6A

;; The address of the cursor's record.
CursorRecord = $6C

;; The resource application of the caller, for <SetKeyTranslation>.
KeptResourceOwner = $6C

;; The address of the second region's mask.
MaskB = $6C

;; The addresses of the image and of the mask for each place of a pixel in a word, eight pairs.
CursorImages = $70

;; The address of a fast font's widths, with bit 31 set.
FastWidths = $70

;; The address of the font's record, the part that the IIgs adds.
FontHead = $70

;; The handle of the third region: a shape, or the mask that a program gives for its pixels.
RegionC = $70

;; The addresses of a fast font's four images.
FastImages = $74

;; The address of the font's part that the Macintosh has too.
FontData = $74

;; The address of the third region.
RegionCData = $74

;; The next column of the first line of spans.
ColumnA = $78

;; The address of the font's image.
FontBits = $78

;; The address of the third region's scan.
ScanC = $78

;; The next column of the second line.
ColumnB = $7A

;; The address of the table of places in the font's image, less what the first character's offset adds.
FontPlaces = $7C

;; Whether the columns so far are inside the first line's region, or outside for a union. Not 0 keeps the second
;; line's columns.
InsideA = $7C

;; The address of the third region's mask.
MaskC = $7C

;; The same for the second line, but outside for a difference.
InsideB = $7E

;; Not 0 when a window waits for its activate event. The Window Manager sets this and the rest.
ActivatePending = $80

;; The address of the table of offsets and widths.
FontWidths = $80

;; The column where the last span ends.
LastEnd = $80

;; The address of the region of the scan at work.
ScanRegion = $80

;; Not 0 when a window waits for its deactivate event.
DeactivatePending = $82

;; The window to activate.
ActiveWindow = $84

;; The lines above the base line.
FontAscent = $84

;; The address of the scan at work.
Scan = $84

;; The bytes of a line of the font's image.
FontRowBytes = $86

;; The first character of the font.
FirstCharacter = $88

;; The window to deactivate.
InactiveWindow = $88

;; The address of the mask of the scan at work.
ScanMask = $88

;; The last character of the font.
LastCharacter = $8A

;; How far a character may reach to the left of its place, 0 or negative.
FontKern = $8C

;; The word of that window with its kind in bit 15.
InactiveKind = $8C

;; The address of the next word of the region of the scan at work.
ScanPlace = $8C

;; The offset of the missing character in the font's tables.
MissingIndex = $8E

;; The first line of the text in the image.
FastLine = $90

;; The left edge of the part of the line that the scan looks at.
ScanLeft = $90

;; The place of the next character: a bit of the text buffer, or a column of the port.
TextPlace = $90

;; The character's column in the image.
FastColumn = $92

;; The column right of that part.
ScanRight = $92

;; The place of the first character.
TextStart = $92

;; The address of the character in the image of the port.
FastTarget = $94

;; The left edge of the image, for the scan.
ScanBoundsLeft = $94

;; The fraction of a pixel that the characters' widths have added up to.
WidthFraction = $94

;; The bits of the first word of a span.
ScanFirstBits = $96

;; The place where the text leaves the clip.
TextLimit = $96

;; The place of a character's image.
CharacterPlace = $98

;; The address of the character in the image of the font.
FastSource = $98

;; The bits of the last word of a span.
ScanLastBits = $98

;; A word of a character's image.
CharacterBits = $9A

;; The offset of the first word of a span.
ScanFirst = $9A

;; The offset of the first word of a character's image.
CharacterFirst = $9C

;; The mask of a character's first word.
FastFirstBits = $9C

;; The offset of the last word of a span.
ScanLast = $9C

;; The most pixels that a character may reach.
CharacterReach = $9E

;; The mask of a character's last word.
FastLastBits = $9E

;; How many of the regions have another mask than in the line before.
ScansChanged = $9E

;; The column of the port at the text buffer's left edge, less the edge's place.
BufferLeft = $A0

;; The bits of the first word of a line that belong to the shape.
FirstBits = $A0

;; The number of a line, which <MultiplyLine> multiplies. Then the address of the text's first line in the image.
LineProduct = $A0

;; The line of the port above the text buffer's first line.
BufferTop = $A2

;; The bits of the last word of a line that belong to the shape.
LastBits = $A2

;; The bytes of a line, for <MultiplyLine>.
LineFactor = $A2

;; The bits of the first word of a character's image.
CharacterFirstBits = $A4

;; The pixels before a character in its first word.
FastShift = $A4

;; How many of the regions are not rectangles. For 0, the clip is a rectangle and there is no mask.
RegionsClip = $A4

;; The bits of the last word of a character's image.
CharacterLastBits = $A6

;; A word of the mask of the image.
MaskBits = $A6

;; The top of the shape, or a corner of it.
ShapeTop = $A6

;; The left edge of the clip, with room for a character that reaches into it.
ClipLeft = $A8

;; What the image keeps of a word.
KeptBits = $A8

;; The left edge of the shape.
ShapeLeft = $A8

;; The right edge of the clip, with room for a character that reaches into it.
ClipRight = $AA

;; The offset of the first word in a line of the source.
FirstSource = $AA

;; Not 0 when <DrawCharactersFast> draws, which may have more characters.
MoreCharacters = $AA

;; The line below the shape.
ShapeBottom = $AA

;; The offset of the last word in a line of the source.
LastSource = $AC

;; The column of the pen.
PenLeft = $AC

;; The column right of the shape.
ShapeRight = $AC

;; The address of the text buffer.
BufferData = $AE

.scope FrameOval continued

;; The width of the oval. Nothing reads it.
OvalWidth = $AE

.endscope

.scope FrameRRect continued

;; The width of the corners. Nothing reads it.
OvalWidth = $AE

.endscope


;; Not 0 for an arc that is not all of its oval.
HasAngles = $AE

;; The top of the frame, or the point where a line starts.
OuterTop = $AE

;; The bytes from the first word to the last word of the source.
SourceSpan = $AE

;; The line where the line starts, the smaller one.
StartTop = $AE

;; The handle of the cursor's memory.
CursorHandle = $B0

.scope FrameOval continued

;; The height of the oval. Nothing reads it.
OvalHeight = $B0

.endscope

.scope FrameRRect continued

;; The height of the corners. Nothing reads it.
OvalHeight = $B0

.endscope


;; Not 0 when the pen leaves a hole in the frame.
HasHole = $B0

;; The left edge of the frame, or the column where a line starts.
OuterLeft = $B0

;; The offset of the source's word.
SourceIndex = $B0

;; The column where it starts.
StartLeft = $B0

;; The address of a line of the text buffer.
BufferLine = $B2

;; The line where it ends.
EndTop = $B2

;; 0 when the whole upper, or lower, half belongs to the arc.
MayBeEmpty = $B2

;; The line below the frame, or the point where a line ends.
OuterBottom = $B2

;; The address of the line in the source's image.
SourceLine = $B2

;; The address of the memory: the screen's pixels under the cursor, and then the images and masks.
CursorData = $B4

;; The column where it ends.
EndLeft = $B4

;; The line of the oval's center.
MiddleLine = $B4

;; The column right of the frame, or the column where a line ends.
OuterRight = $B4

;; The address of a line of a character's image.
CharacterLine = $B6

.scope DrawTextBuffer continued

;; The address of the line in the image.
ImageLine = $B6

.endscope


;; The mode of the pen.
DrawingMode = $B6

;; The offset of the first word in a line of the image.
FirstTarget = $B6

.scope InsetRgn continued

;; The distance down and up.
DownBy = $B6

.endscope

.scope OffsetRgn continued

;; The distance down.
DownBy = $B6

.endscope

.scope PlaceTextBuffer

;; The address of the line in the image.
ImageLine = $B6

.endscope

.scope UnderlineText continued

;; The address of the line above the underline.
BaseLine = $B6

.endscope


;; The bytes of an image or a mask.
CursorSize = $B8

;; The columns that <InsetRgn> takes from both sides.
InsetBy = $B8

.scope InsetRgn continued

;; The distance to the right and to the left.
AcrossBy = $B8

.endscope


;; The offset of the last word in a line of the image.
LastTarget = $B8

.scope OffsetRgn continued

;; The distance to the right.
AcrossBy = $B8

.endscope


;; The lines of the pen.
PenHeight = $B8

;; The offset of the text buffer's first word that is drawn.
BufferFirst = $BA

.scope CloseRgn continued

;; The error of the region's making.
MakerError = $BA

.endscope


;; The address of the line of the image.
ImageLine = $BA

.scope InsetAndTurn

;; The operation.
Operation = $BA

.endscope

.scope OperateOnRegions continued

;; The operation.
Operation = $BA

.endscope


;; The pixels of the pen across.
PenWidth = $BA

;; The operation on the regions, <REGION_SECT> to <REGION_INSET>.
RegionOperation = $BA

;; The bytes from the first word to the last word of the image.
TargetSpan = $BA

;; The offset of the image's word where it goes.
ImageFirst = $BC

;; The address of the line in the image.
LinePlace = $BC

;; The handle of a list of points: the open region's, or one that a call makes.
PointsHandle = $BC

.scope PtInRgn continued

;; The handle of the region.
TestedRegion = $BC

.endscope

.scope RectInRgn continued

;; The handle of a bit for each column of the shared part, or 0.
BitsHandle = $BC

.endscope


;; The offset of the image's word.
TargetIndex = $BC

;; The background's color, for a whole word.
BackColor = $BE

;; The address of the line of the mask.
MaskLine = $BE

;; The address of the line in the image.
TargetLine = $BE

.scope AddOvalPoint

;; The address of the points.
Points = $C0

.endscope

.scope AddOvalToRegion

;; The address of the points.
Points = $C0

.endscope


;; A word on its way to the image.
NewBits = $C0

;; The address of the list of points.
Points = $C0

.scope PtInRgn continued

;; The address of the region.
TestedLines = $C0

.endscope

.scope RectInRgn continued

;; The address of the bits. A bit is 1 where the region changes on the line.
ColumnBits = $C0

.endscope


;; A word for the image.
TextBits = $C0

;; The bits that the source's word before leaves for this word.
CarriedBits = $C2

;; The line of the hot spot in the cursor.
HotLine = $C2

;; What the image keeps of a word.
OldBits = $C2

;; What the image keeps of a word.
TextKeptBits = $C2

;; The bytes of a line of the text buffer.
BufferRowBytes = $C4

;; The offset of the first word of a line that changes.
FirstByte = $C4

;; The column of the hot spot in the cursor.
HotColumn = $C4

.scope InsetAndTurn continued

;; The offset after the last point.
PointsEnd = $C4

.endscope


;; The bits that this word leaves for the next one.
NextCarriedBits = $C4

;; How many points there are.
PointCount = $C4

.scope RectInRgn continued

;; The bytes of the bits.
BitsSize = $C4

.endscope

.scope AddLineToRegion

;; The offset of the next point.
PointPlace = $C6

.endscope

.scope AddOvalPoint continued

;; The offset of the next point.
PointPlace = $C6

.endscope

.scope AddOvalToRegion continued

;; The offset of the next point.
PointPlace = $C6

.endscope

.scope AddRegionToRegion

;; The offset of the next point.
PointPlace = $C6

.endscope


;; The words of a line that are drawn, less one.
BufferWords = $C6

;; The offset of the last word of a line that changes.
LastByte = $C6

;; The offset of the next point in the list of points.
PointPlace = $C6

.scope PointsToRegion

;; The offset of the next point.
PointPlace = $C6

.endscope

.scope RectInRgn continued

;; Not 0 when the region has the pixels at the left side of the part, or on the way down to its top those at its
;; right side.
InsideLeft = $C6

.endscope


;; The address of the line of the pixels under the cursor.
SavedLine = $C6

.scope SortPoints

;; Goes up from the first point of the part.
LowPlace = $C6

.endscope


;; A word of the source.
SourceBits = $C6

.scope AddRegionToRegion continued

;; The offset in the region.
RegionPlace = $C8

.endscope


;; The lines that are left.
LinesLeft = $C8

;; The bits of an offset that pick the pattern's word: 2 for 320 pixels a line, whose patterns have two words a line,
;; and 0 for 640.
PatternStep = $C8

;; The offset where the list needs more memory.
PointLimit = $C8

.scope PointsToRegion continued

;; The offset in the region.
RegionPlace = $C8

.endscope

.scope SortPoints continued

;; Goes down from the last point.
HighPlace = $C8

.endscope


;; Negative when the lines are copied from the last to the first, because the source and the image overlap.
Upward = $C8

.scope AddLineToRegion continued

;; The columns of the line, negative to the left.
LineAcross = $CA

.endscope


;; Negative when the words of a line are copied from the last to the first.
Backward = $CA

;; The lines of the font.
FontHeight = $CA

;; The pattern's two words for the line.
LinePattern = $CA

;; The next line where the first region changes.
NextLineA = $CA

.scope PointsToRegion continued

;; The left edge of the region.
LeftMost = $CA

.endscope


;; The address of the line in the screen's bank.
ScreenLine = $CA

.scope AddLineToRegion continued

;; The lines of the line.
LineDown = $CC

.endscope


;; The cursor's level: negative hides it.
CursorLevel = $CC

;; The next line where the second region changes.
NextLineB = $CC

.scope PointsToRegion continued

;; The right edge of the region.
RightMost = $CC

.endscope


;; The mode of the source's image.
SourceScb = $CC

;; The words of the line that are left.
WordsLeft = $CC

.scope AddLineToRegion continued

;; The columns for one line down, a fixed-point number.
Slope = $CE

.endscope


;; Negative while the cursor is hidden until it moves.
CursorObscured = $CE

;; The leftmost place that a character's image has.
InkLeft = $CE

;; The pen mask's two words for the line.
LineMask = $CE

.scope PointsToRegion continued

;; The line at work.
RegionLine = $CE

.endscope


;; The address of the source's image.
SourceImage = $CE

;; The line at work.
ThisLine = $CE

;; The offset of the cursor's first word in a line.
CursorFirst = $D0

;; The rightmost place that a character's image has.
InkRight = $D0

;; The address of the lines of the first region.
LinesA = $D0

.scope SortPoints continued

;; The offset of the first point of the part.
FirstPlace = $D0

.endscope

.scope AddLineToRegion continued

;; The column on the line, a fixed-point number.
Place = $D2

.endscope


;; The angle of the arc, in degrees.
ArcAngle = $D2

.scope GrowTextBuffer

;; Not 0 when the buffer is too small.
HasToGrow = $D2

.endscope


;; The columns for a line of the image, a fixed-point number.
LineSlope = $D2

;; The address of the caller's record, or the address of a line, or a size.
Result = $D2

;; The offset of a word of the screen.
ScreenIndex = $D2

.scope SizeTextBuffer

;; The most that the text may be wider than the image.
NewReach = $D2

.endscope

.scope SortPoints continued

;; The offset of the last point.
LastPlace = $D2

.endscope


;; The bytes from one line of the source to the next.
SourceRowBytes = $D2

.scope UnderlineText continued

;; The address of the line below the underline.
LineBelow = $D2

.endscope


;; The offset of a word of the cursor.
CursorIndex = $D4

.scope GrowTextBuffer continued

;; The pixels of a line.
NewBits = $D4

.endscope


;; The offset of the next word of the first region's lines.
PlaceA = $D4

.scope SortPoints continued

;; The line of the point in the middle.
MiddleLine = $D4

.endscope


;; The top of the source's image, in its coordinates.
SourceBoundsTop = $D4

;; The angle where the arc starts, in degrees from the top, clockwise.
StartAngle = $D4

.scope AddLineToRegion continued

;; The line at work.
PlaceLine = $D6

.endscope


;; The character.
Character = $D6

;; The lines that are left of a character.
FastLinesLeft = $D6

;; The line where the round corners of the top end.
LastRoundTop = $D6

;; The address of the lines of the second region.
LinesB = $D6

.scope PtInRgn continued

;; The line of the point.
PointLine = $D6

.endscope


;; The line of the screen.
ScreenRow = $D6

.scope SortPoints continued

;; Its column.
MiddleColumn = $D6

.endscope


;; The left edge of the source's image.
SourceBoundsLeft = $D6

;; The left edge of the pen's track on this line, a fixed-point number.
SpanLeft = $D6

.scope AddLineToRegion continued

;; The column on the line before.
LastColumn = $D8

.endscope


;; The line where the round corners of the bottom start.
FirstRoundBottom = $D8

;; The bits that a word leaves for the next one.
NextCarry = $D8

.scope PtInRgn continued

;; The column of the point.
PointColumn = $D8

.endscope

.scope SortPoints continued

;; The parts on the stack.
PartsWaiting = $D8

.endscope


;; The line below the source's image.
SourceBoundsBottom = $D8

;; The characters that are left.
TextLength = $D8

;; The bits that the word before has left.
Carry = $DA

.scope DropPairs

;; Not 0 once a point is gone.
HasGap = $DA

.endscope


;; The top of the rectangle that is mapped from.
FromTop = $DA

;; The address of the text.
OutputText = $DA

;; The offset of the next word of the second region's lines.
PlaceB = $DA

;; The column right of the source's image.
SourceBoundsRight = $DA

;; The right edge of the pen's track on this line, a fixed-point number.
SpanRight = $DA

;; The side of <StartEdge> that has the arc: negative for its right.
StartSide = $DA

.scope DropPairs continued

;; The offset of the point that is read.
ReadPlace = $DC

.endscope


;; The side of <EndEdge> that has the arc: negative for its left.
EndSide = $DC

;; Its left edge.
FromLeft = $DC

;; The address of the line that is shifted.
ShiftSource = $DC

;; The top of the rectangle that is copied.
SourceTop = $DC

;; The handle of the memory for the spans.
SpansHandle = $DC

.scope DropPairs continued

;; The offset for the next point that stays.
WritePlace = $DE

.endscope


;; The width of a character's image.
FastWidth = $DE

;; The line below it.
FromBottom = $DE

;; Half of <LineSlope>.
HalfSlope = $DE

;; The width of the text.
MeasuredWidth = $DE

;; The left edge of the rectangle that is copied.
SourceLeft = $DE

;; The columns for a line of the arc's first edge, a fixed-point number.
StartSlope = $DE

.scope DropPairs continued

;; The line of the point that waits for its pair.
PairLine = $E0

.endscope


;; The width of the widest character.
FontWidest = $E0

;; The column right of it.
FromRight = $E0

;; The address of the shifted line.
ShiftTarget = $E0

;; The line below the rectangle that is copied.
SourceBottom = $E0

;; The address of the memory for the spans.
Spans = $E0

.scope DropPairs continued

;; The column of that point.
PairColumn = $E2

.endscope


;; The columns for a line of the arc's second edge, a fixed-point number.
EndSlope = $E2

;; The lines below the base line.
FontDescent = $E2

;; <LineSlope> for the lines of the pen's height.
PenSlope = $E2

.scope SlopeToAngle continued

;; The tangent of the angle.
Tangent = $E2

.endscope


;; The column right of the rectangle that is copied.
SourceRight = $E2

;; The top of the rectangle that is mapped to.
ToTop = $E2

;; The lines between two lines of text.
FontLeading = $E4

;; The word that is shifted.
ShiftWordBits = $E4

;; The offset of the spans of the first region on this line.
SpansA = $E4

;; Its left edge.
ToLeft = $E4

;; The mode of the copy.
TransferMode = $E4

;; Negative to clip to the port's rectangle too, if the image is the port's.
ClipToPort = $E6

;; The offset of the spans of the second region.
SpansB = $E6

;; The column of the arc's first edge on this line, a fixed-point number.
StartEdge = $E6

;; The styles that the text has and the font does not, a bit each.
Style = $E6

;; The line below it.
ToBottom = $E6

;; Not 0 to find the bounds of the styled text without a change of its image.
BoundsOnly = $E8

;; The words of the line that are left, less one.
CursorWordsLeft = $E8

;; The fraction of the widths with a fast font, which adds up from one character to the next.
FastFraction = $E8

;; The offset of the spans of the result on the line before.
SpansResult = $E8

;; The column right of it.
ToRight = $E8

;; The lines that are left, less one.
CursorLinesLeft = $EA

;; The column of the arc's second edge on this line, a fixed-point number.
EndEdge = $EA

;; The offset after the last point.
PointsEnd = $EA

;; The bytes from the first word to the last word of a line.
RowSpan = $EA

;; The offset of the line of spans that is written.
SpansFree = $EA

;; The offset of the point.
PointAt = $EC

;; Twice the bits to shift.
ShiftBits = $EC

;; The port's extra width of a space, a fixed-point number.
SpaceExtra = $EC

;; The offset of the spans that change in the result.
SpansChanged = $EC

;; The offset of the next point.
PointAfter = $EE

;; Bit 15 while something is drawn to the screen, bit 14 when the cursor is off for that, and bit 13 when the cursor
;; moved.
ShieldState = $EE

;; The address of the first line of spans that is read.
Source = $EE

;; The left end of the arc on this line, without its edges. Before that: whether the shape is a frame, and the top of
;; the hole.
SpanStart = $EE

;; The port's extra width of a character, a fixed-point number.
CharacterExtra = $F0

;; The line of the point.
MapLine = $F0

;; The top of the part that the drawing and the cursor share.
SharedTop = $F0

;; The column right of the arc on this line. Before that: the angle where the arc ends, and the line below the hole.
SpanEnd = $F0

;; The left end of the hole on this line. Before that: the left edge of the hole, and the column of the oval's
;; center.
HoleStart = $F2

;; The column of the point.
MapColumn = $F2

;; The left edge of that part.
SharedLeft = $F2

;; The offset of the next column of the first line.
SourcePlace = $F2

;; 1 for bold text, whose characters are a pixel wider.
BoldExtra = $F4

;; The column right of the hole on this line.
HoleEnd = $F4

;; Not 0 for a distance that is negative.
MapNegative = $F4

;; The offset of the next column of the second line, in <Spans>.
SecondPlace = $F4

;; The line below that part.
SharedBottom = $F4

;; The port's font flags.
FontFlags = $F6

;; 0 when both rectangles have the same height.
HeightChange = $F6

;; The left end of the oval on this line.
OvalLeft = $F6

;; The column right of that part.
SharedRight = $F6

;; The offset of the next column that is written, in <Spans>.
TargetPlace = $F6

;; The top of the cursor's box.
BoxTop = $F8

;; The width of the character 0, for numbers with one width.
DigitWidth = $F8

;; The column right of the oval on this line.
OvalRight = $F8

;; 0 when both have the same width.
WidthChange = $F8

;; The left edge of the box, on a word's boundary.
BoxLeft = $FA

;; Whether the font has <FONT_WIDTHS_HIGH>.
FontHasHighWord = $FA

;; The height of the first rectangle.
FromHeight = $FA

;; The line below the box.
BoxBottom = $FC

;; Its width.
FromWidth = $FC

;; The column right of the box.
BoxRight = $FE

;; The seed of <Random>.
RandomSeed = $0100

;; The width that <ForceBufDims> or `InflateTextBuffer` set for the text buffer, or 0.
TextBufferForced = $0104

;; The handle of the screen's memory.
ScreenHandle = $0106

;; The handle of the port that <QDStartUp> makes.
DefaultPortHandle = $010A

;; A pattern on its way: to the port, from it or to the pen.
PatternWork = $010E

;; The pen's mask on its way, a word or two for each line.
MaskWork = $012E

;; The handle of the system's font.
SystemFont = $014E

;; The most that a character may reach over the clip, and one more.
TextReach = $0200

;; What QuickDraw II of ROM 03 knows of the current port, bit by bit, so that a call need not find it out again. Only
;; <PORT_FAST> stays when a call sets another port or changes this one as a whole.
PortKnown = $02EC

;; The handle of the fast font, or 0.
FastFontHandle = $02F0

;; The handle of the memory for the making of regions, which may be purged.
RegionWorkHandle = $02F4

;; Inherit: <Apple2gsFunctions:ClampLow>
ClampLow = $0478

;; The low byte of the mouse's X position, at the slot's place from here.
MouseX = $0478

;; Inherit: <Apple2gsFunctions:ClampHigh>
ClampHigh = $04F8

;; The low byte of the mouse's Y position.
MouseY = $04F8

;; Inherit: <Apple2gsFunctions:ClampLowHigh>
ClampLowHigh = $0578

;; The high byte of the mouse's X position.
MouseXHigh = $0578

;; Inherit: <Apple2gsFunctions:ClampHighHigh>
ClampHighHigh = $05F8

;; The high byte of the mouse's Y position.
MouseYHigh = $05F8

;; The slots' bytes of the screen's holes between those of <MouseYHigh> and <MouseStatus>.
SlotBytes6 = $0678

;; The slots' bytes after <SlotBytes6>.
SlotBytes7 = $06F8

;; The mouse's status.
MouseStatus = $0778

;; The mouse's mode.
MouseMode = $07F8

;; The high byte of the line's address that slot 3's built-in firmware keeps over a Pascal call, in the screen's holes.
SavedTextBaseHigh = $07FB

;; The keyboard: bit 7 set for a new key, and its code in the others.
Keyboard = $C000

;; Turns 80STORE off.
Store80Off = $C000

;; Turns 80STORE on.
Store80On = $C001

;; Shows the slots' own firmware.
InternalCxRomOff = $C006

;; Shows the built-in firmware in place of the slots'.
InternalCxRomOn = $C007

;; Selects slot 3's built-in firmware.
SlotC3RomOff = $C00A

;; Selects slot 3's card.
SlotC3RomOn = $C00B

;; Shows 40 columns.
Columns80Off = $C00C

;; Shows 80 columns.
Columns80On = $C00D

;; Shows the normal characters.
AlternateCharactersOff = $C00E

;; Shows the alternate characters.
AlternateCharactersOn = $C00F

;; Clears bit 7 of <Keyboard>.
KeyboardStrobe = $C010

;; Bit 7: whether <InternalCxRomOn> was the last.
InternalCxRomState = $C015

;; Bit 7: whether slot 3 has its card's firmware.
Slot3RomState = $C017

;; Bit 7: whether 80STORE is on.
Store80State = $C018

;; Bit 7: whether the display shows text. The mixed mode's state is next.
TextState = $C01A

;; Bit 7: whether page two is on. The state of hi-res is next.
Page2State = $C01C

;; Bit 7: whether the alternate characters are on. The state of 80 columns is next.
AlternateCharactersState = $C01E

;; Inherit: <Apple2gsFunctions:VgcInterrupts>
VgcInterrupts = $C023

;; The mouse's movement and button, from the Apple Desktop Bus: the column first, and then the line.
MouseData = $C024

;; The keyboard's modifier keys, a bit each: Shift from bit 0, then Control, Caps Lock, <KEY_REPEATED>, the keypad, a
;; change of these, Option and Apple.
KeyModifiers = $C025

;; Inherit: <Apple2gsMonitor:KeyboardMouseStatus>
KeyboardMouseStatus = $C027

;; Inherit: <Apple2gsMonitor:VideoMode>
VideoMode = $C029

;; Inherit: <Apple2gsMonitor:SlotRomSelect>
SlotRomSelect = $C02D

;; <VgcInterruptClear>: writing 0 to bit 5 ends the scan line's interrupt.
VgcInterruptClear = $C032

;; Inherit: <Apple2gsMonitor:SpeedRegister>
SpeedRegister = $C036

;; Inherit: <Apple2gsMonitor:MegaInterruptEnable>
MegaInterruptEnable = $C041

;; Inherit: <Apple2gsFunctions:MegaInterruptsOff>
MegaInterruptsOff = $C047

;; Shows graphics.
TextOff = $C050

;; Shows text.
TextOn = $C051

;; Turns the mixed mode off.
MixedOff = $C052

;; Turns the mixed mode on.
MixedOn = $C053

;; Selects page one.
Page2Off = $C054

;; Selects page two.
Page2On = $C055

;; Turns hi-res off.
HiResOff = $C056

;; Turns hi-res on.
HiResOn = $C057

;; Inherit: <Apple2gsMonitor:StateRegister>
StateRegister = $C068

;; The Monitor's routine that reads a key.
ReadKey = $FD0C

;; Inherit: <Apple2gsFunctions:CharacterOut>
CharacterOut = $FDED

;; Inherit: <Apple2gsFunctions:EmulationStack>
EmulationStack = $10100

;; The program's stack page.
KeptStackPage = $E00300

;; The program's four text pages.
KeptScreens = $E00C00

;; The program's page zero.
KeptZeroPage = $E01C00

;; The program's data bank.
KeptBank = $E01D00

;; Which copy <SaveAll> uses: 0 for <KeptInterrupts0> and <KeptRegisters0>, and above 0 for the other two.
KeptCopy = $E01D02

;; The state register.
KeptState = $E01D03

;; The state of 80STORE in bit 7.
Kept80Store = $E01D04

;; X's low limit of the mouse.
KeptLowX = $E01D05

;; Y's low limit.
KeptLowY = $E01D07

;; X's high limit.
KeptHighX = $E01D09

;; Y's high limit.
KeptHighY = $E01D0B

;; The word at <CursorCharacter>.
KeptCursor = $E01D16

;; The video mode.
KeptVideoMode = $E01D18

;; The states of text, mixed mode, page two, hi-res, the alternate characters and 80 columns, a byte each with bit 7.
KeptDisplay = $E01D1A

;; What the interrupt handler had, from <InterruptsSeen> on, for a <KeptCopy> above 0.
KeptInterrupts = $E01D20

;; The registers from <BreakVariables> on, for a <KeptCopy> above 0.
KeptRegisters = $E01D2D

;; What the interrupt handler had, for a <KeptCopy> of 0.
KeptInterrupts0 = $E01D39

;; The registers from <BreakVariables> on, for a <KeptCopy> of 0.
KeptRegisters0 = $E01D4C

;; <VerticalBlankForUser>, a byte for each <KeptCopy>.
KeptUserBlank = $E01D61

;; The program's D.
KeptDirect = $E01D63

;; The state of slot 3's firmware.
KeptSlot3 = $E01D65

;; The Control Panel's columns: 0 for 40.
MenuColumns = $E01D66

;; <NO_ACCESSORIES_SHOWN>, or 0 while the menu shows, which keeps it from showing twice: the high byte of a word that
;; is stored in <MenuColumns>.
AccessoriesShown = $E01D67

;; The mouse's mode, 0 for off, or $FFFF without a mouse.
KeptMouseMode = $E01D68

;; The mouse's slot.
KeptMouseSlot = $E01D6A

;; The page of a slot, for the search for the mouse.
SlotPage = $E01D6C

;; The row of the menu's first item.
FirstRow = $E01D6E

;; The row of Quit.
LastRow = $E01D70

;; The cursor's column.
MenuColumn = $E01D72

;; The cursor's row.
MenuRow = $E01D74

;; The frame's left column.
FrameLeft = $E01D76

;; The place of a character on the text page, from <FindPlace>. From $0400 on it is in bank $01.
ScreenPlace = $E01D76

;; The frame's top row.
FrameTop = $E01D78

;; The last row that Quit can have.
QuitRowLimit = $E01D7A

;; The count of the accessories.
AccessoryCount = $E01D7C

;; The column of the items, for ROM 03.
ItemColumn = $E01D7E

;; The column of the frame's left side.
SideLeft = $E01D7E

;; The item in the menu's first row, for ROM 03.
FirstShown = $E01D80

;; The column of the frame's right side.
SideRight = $E01D80

;; The Desk Manager's ID.
DeskOwner = $E01D82

;; The handle of the list of the accessories, whose entries are handles.
ListHandle = $E01D84

;; The places of the list that are free.
ListFree = $E01D88

;; The address of the routine that reads the menu's keys: <ReadKeyboard> or <ReadKeyEvent>.
KeyReader = $E01D8A

;; The event that <ReadKeyEvent> gets.
DeskEvent = $E01D8C

;; The program's stack pointer.
KeptStack = $E01D9C

;; The masks of the Text Tools' output.
KeptOutputMasks = $E01D9E

;; The Text Tools' output.
KeptOutput = $E01DA2

;; The address of the list of the accessories.
ListAddress = $E01DA8

;; The address of the table of the menu's texts, such as <DeskStrings>.
DeskStringTable = $E01DAC

;; The item that is selected.
SelectedItem = $E01DB0

;; The Text Tools' input.
KeptInput = $E01DB4

;; The masks of the Text Tools' input.
KeptInputMasks = $E01DBA

;; The vector of the routine that draws one line of a shape, for the mode and the kind of clipping.
DrawSlabVector = $E01E00

;; QuickDraw II's vectors: 127 `jml` instructions and the address that <KeptCursorVector> holds.
QuickDrawVectors = $E01E00

;; The vector of <StdText>.
StdTextVector = $E01E04

;; The vector of <StdLine>.
StdLineVector = $E01E08

;; The vector of <StdRect>.
StdRectVector = $E01E0C

;; The vector of <StdRRect>.
StdRRectVector = $E01E10

;; The vector of <StdOval>.
StdOvalVector = $E01E14

;; The vector of `StdArc`. ROM 00 has <StdRect> there.
StdArcVector = $E01E18

;; The vector of <StdPoly>.
StdPolyVector = $E01E1C

;; The vector of <StdRgn>.
StdRgnVector = $E01E20

;; The vector of <StdPixels>.
StdPixelsVector = $E01E24

;; The vector of the call StdComment, which only gives an error in the ROM: <IgnoreCall>.
StdCommentVector = $E01E28

;; The vector of <StdTxMeas>.
StdTxMeasVector = $E01E2C

;; The vector of <StdTxBnds>.
StdTxBndsVector = $E01E30

;; The vector of the call StdGetPic, which only gives an error in the ROM: <IgnoreCall>.
StdGetPicVector = $E01E34

;; The vector of the call StdPutPic, which only gives an error in the ROM: <IgnoreCall>.
StdPutPicVector = $E01E38

;; The vector of <CopyPortHead>.
CopyPortHeadVector = $E01E3C

;; The vector of <ReadPattern>.
ReadPatternVector = $E01E40

;; The vector of <PreparePenPattern>.
PreparePenPatternVector = $E01E44

;; The vector of <PrepareBackPattern>.
PrepareBackPatternVector = $E01E48

;; The vector of <CopyPenPattern>.
CopyPenPatternVector = $E01E4C

;; The vector of <CopyBackPattern>.
CopyBackPatternVector = $E01E50

;; The vector of <ShiftPattern>.
ShiftPatternVector = $E01E54

;; The vector of <PreparePenMask>.
PreparePenMaskVector = $E01E58

;; The vector of <CopyPenMask>.
CopyPenMaskVector = $E01E5C

;; The vector of <ExpandPenMask>.
ExpandPenMaskVector = $E01E60

;; The vector of <ShiftPenMask>.
ShiftPenMaskVector = $E01E64

;; The vector of <RotateBits>.
RotateBitsVector = $E01E68

;; The vector of <PreparePen>.
PreparePenVector = $E01E6C

;; The vector of <FindEdges>.
FindEdgesVector = $E01E70

;; The vector of <FillBox>.
FillBoxVector = $E01E74

;; The vector of <FillBox> for a shape. ROM 00 and ROM 01 have the same routine in both, and ROM 03 has
;; <FillBox::Visible> here.
FillShapeVector = $E01E78

;; The vector of <FindPixelBytes>.
FindPixelBytesVector = $E01E7C

;; The vector of <ShiftWord>.
ShiftWordVector = $E01E80

;; The vector of <ShiftWordBy>.
ShiftWordByVector = $E01E84

;; The vector of <ShiftCarry>.
ShiftCarryVector = $E01E88

;; The vector of <ShiftCarryBy>.
ShiftCarryByVector = $E01E8C

;; The vector of <ClipShape>.
ClipShapeVector = $E01E90

;; The vector of <ClipDrawBounds>.
ClipDrawBoundsVector = $E01E94

;; The vector of <ShieldCursor>.
ShieldCursorVector = $E01E98

;; The vector of <UnshieldCursor>.
UnshieldCursorVector = $E01E9C

;; The vector of <LockPortRegions>.
LockPortRegionsVector = $E01EA0

;; The vector of <PlaceScans>.
PlaceScansVector = $E01EA4

;; The vector of <UnlockAllRegions::PortRegions>, or in ROM 03 of `UnlockClippingRegions`.
UnlockClippingRegionsVector = $E01EA8

;; The vector of <UnlockAllRegions::ClipRegion>.
UnlockClipRegionVector = $E01EAC

;; The vector of <UnlockAllRegions::PortRegions>.
UnlockPortRegionsVector = $E01EB0

;; The vector of <UnlockAllRegions>.
UnlockAllRegionsVector = $E01EB4

;; The vector of <FontGlobalsSize>.
FontGlobalsSizeVector = $E01EB8

;; The vector of <StartScan>.
StartScanVector = $E01EBC

;; The vector of <StartTwoScans>.
StartTwoScansVector = $E01EC0

;; The vector of <StartThreeScans>.
StartThreeScansVector = $E01EC4

;; The vector of <NextScan>.
NextScanVector = $E01EC8

;; The vector of <NextTwoScans>.
NextTwoScansVector = $E01ECC

;; The vector of <NextThreeScans>.
NextThreeScansVector = $E01ED0

;; The vector of <StartRegionScan>.
StartRegionScanVector = $E01ED4

;; The vector of <NextRegionLine>.
NextRegionLineVector = $E01ED8

;; The vector of <ExpandMask>.
ExpandMaskVector = $E01EDC

;; The vector of <ExpandTwoMasks>.
ExpandTwoMasksVector = $E01EE0

;; The vector of <ExpandThreeMasks>.
ExpandThreeMasksVector = $E01EE4

;; The vector of <ChooseSlab>.
ChooseSlabVector = $E01EE8

;; The vector of <ChoosePixelSlab>.
ChoosePixelSlabVector = $E01EEC

;; The vector of <ChooseTextSlab>.
ChooseTextSlabVector = $E01EF0

;; The vector of <DrawTextBuffer>.
DrawTextBufferVector = $E01EF4

;; The vector of <ShapeHook>.
ShapeHookVector = $E01EF8

;; The vector of <AddToPolygon>.
AddToPolygonVector = $E01EFC

;; The vector of <OpenPicture>.
OpenPictureVector = $E01F00

;; The vector of <PicComment>.
PicCommentVector = $E01F04

;; The vector of <ClosePicture>.
ClosePictureVector = $E01F08

;; The vector of <DrawPicture>.
DrawPictureVector = $E01F0C

;; The vector of <KillPicture>.
KillPictureVector = $E01F10

;; The vector of <ReadVersion>.
ReadVersionVector = $E01F14

;; The vector of <FrameRegion>.
FrameRegionVector = $E01F18

;; The vector of the routine that draws a region for <PaintRgn>.
PaintRegionVector = $E01F1C

;; The vector of the routine that draws a region for <EraseRgn>.
EraseRegionVector = $E01F20

;; The vector of the routine that draws a region for <InvertRgn>.
InvertRegionVector = $E01F24

;; The vector of the routine that draws a region for <FillRgn>.
FillRegionVector = $E01F28

;; The vector of <FrameRectangle>.
FrameRectangleVector = $E01F2C

;; The vector of the routine that draws a rectangle for <PaintRect>.
PaintRectangleVector = $E01F30

;; The vector of the routine that draws a rectangle for <EraseRect>.
EraseRectangleVector = $E01F34

;; The vector of the routine that draws a rectangle for <InvertRect>.
InvertRectangleVector = $E01F38

;; The vector of the routine that draws a rectangle for <FillRect>.
FillRectangleVector = $E01F3C

;; The vector of <DrawOneCharacter>.
DrawOneCharacterVector = $E01F40

;; The vector of <DrawCharacters>.
DrawCharactersVector = $E01F44

;; The vector of <OneCharacterBounds>.
OneCharacterBoundsVector = $E01F48

;; The vector of <CharactersBounds>.
CharactersBoundsVector = $E01F4C

;; The vector of <FindCharacter>.
FindCharacterVector = $E01F50

;; The vector of <NextCharacter>.
NextCharacterVector = $E01F54

;; The vector of <ClipText>.
ClipTextVector = $E01F58

;; The vector of <ClipTextBuffer>.
ClipTextBufferVector = $E01F5C

;; The vector of <PlaceTextBuffer>.
PlaceTextBufferVector = $E01F60

;; The vector of <ReadFont>.
ReadFontVector = $E01F64

;; The vector of <StartTextBuffer>.
StartTextBufferVector = $E01F68

;; The vector of <NewTextBuffer>.
NewTextBufferVector = $E01F6C

;; The vector of <ClearTextBuffer>.
ClearTextBufferVector = $E01F70

;; The vector of <AddCharacter>.
AddCharacterVector = $E01F74

;; The vector of <SkipCharacters>.
SkipCharactersVector = $E01F78

;; The vector of <ClearUsedText>.
ClearUsedTextVector = $E01F7C

;; The vector of <AddLineToRegion>.
AddLineToRegionVector = $E01F80

;; The vector of <AddRegionToRegion>.
AddRegionToRegionVector = $E01F84

;; The vector of <AddRectToRegion>.
AddRectToRegionVector = $E01F88

;; The vector of <DropPairs>.
DropPairsVector = $E01F8C

;; The vector of <SortPoints>.
SortPointsVector = $E01F90

;; The vector of <PointsToRegion>.
PointsToRegionVector = $E01F94

;; The vector of <CombineRegions>.
CombineRegionsVector = $E01F98

;; The vector of <AddOvalToRegion>.
AddOvalToRegionVector = $E01F9C

;; The vector of <StepOval>.
StepOvalVector = $E01FA0

;; The vector of <StartOval>.
StartOvalVector = $E01FA4

;; The vector of <SizeTextBuffer>.
SizeTextBufferVector = $E01FA8

;; The vector of <SetTextBuffer>.
SetTextBufferVector = $E01FAC

;; The vector of <StyleText>.
StyleTextVector = $E01FB0

;; The vector of <StyleBounds>.
StyleBoundsVector = $E01FB4

;; The vector of <EmboldenText>.
EmboldenTextVector = $E01FB8

;; The vector of <UnderlineText>.
UnderlineTextVector = $E01FBC

;; The vector of <DrawArcShape>.
DrawArcShapeVector = $E01FC0

;; The vector of <FillArcShape>.
FillArcShapeVector = $E01FC4

;; The vector of <FindMapSizes>.
FindMapSizesVector = $E01FC8

;; The vector of <PutCursor>.
PutCursorVector = $E01FCC

;; The vector of <TakeCursorAway>.
TakeCursorAwayVector = $E01FD0

;; The vector of <SlopeToAngle>.
SlopeToAngleVector = $E01FD4

;; The vector of <AngleToSlope>.
AngleToSlopeVector = $E01FD8

;; The vector of <CopyPixels>.
CopyPixelsVector = $E01FDC

;; The vector of <ClipPixels>.
ClipPixelsVector = $E01FE0

;; The vector of <JoinRectangles>.
JoinRectanglesVector = $E01FE4

;; The vector of <CharacterEntry>.
CharacterEntryVector = $E01FE8

;; The vector of <StyleWidth>.
StyleWidthVector = $E01FEC

;; The vector of <AddExtraWidth>.
AddExtraWidthVector = $E01FF0

;; The vector of <FindTextReach>.
FindTextReachVector = $E01FF4

;; The vector of <ReadFontInfo>.
ReadFontInfoVector = $E01FF8

;; The program's handler of the interrupt that <QDStartUp> takes for the cursor, a long.
KeptCursorVector = $E01FFC

;; The register for what the hardware copies from banks $00 and $01 to the slow memory.
ShadowRegister = $E0C035

;; The vector that goes to a function of a system tool set. A program calls it with the function's number in X, whose
;; low byte is the tool set's.
ToolDispatcher = $E10000

;; The same for code that was called with a jsl itself, so that a second return address is on the stack.
ToolDispatcherFromGlue = $E10004

;; The same as <ToolDispatcher> for the user's tool sets.
UserToolDispatcher = $E10008

;; The same as <ToolDispatcherFromGlue> for the user's tool sets.
UserToolDispatcherFromGlue = $E1000C

;; Inherit: <Apple2gsFunctions:SystemDeathVector>
SystemDeathVector = $E1001C

;; Inherit: <Apple2gsFunctions:VerticalBlankVector>
VerticalBlankVector = $E10030

;; Inherit: <Apple2gsFunctions:KeyboardVector>
KeyboardVector = $E1003C

;; The vector to the cursor's drawing, with the mouse's place on the stack. QuickDraw sets it.
CursorVector = $E10060

;; Inherit: <Apple2gsFunctions:IncrementBusyVector>
IncrementBusyVector = $E10064

;; Inherit: <Apple2gsFunctions:DecrementBusyVector>
DecrementBusyVector = $E10068

;; Inherit: <Apple2gsFunctions:RomToolsVector>
RomToolsVector = $E1007C

;; Inherit: <Apple2gsFunctions:WriteSettingsVector>
WriteSettingsVector = $E10080

;; The vector to the firmware's read of the battery-powered memory to <Settings>.
ReadSettingsVector = $E10084

;; The vector to the firmware's write of <ClockNewTime> to the clock chip.
WriteTimeVector = $E10088

;; The vector to the firmware's read of the clock chip to <ClockTime>.
ReadTimeVector = $E1008C

;; The vector to the Control Panel.
ControlPanelVector = $E10090

;; Inherit: <Apple2gsFunctions:ApplySettingsVector>
ApplySettingsVector = $E10094

;; The vector to the firmware's change of the alternate display.
AlternateDisplayVector = $E100A4

;; The operating system's entry for calls whose parameters are on the stack: the pointer to the parameter block and
;; the call's number.
SystemStackEntry = $E100B0

;; The operating system that runs: 1 for GS/OS, and 0 for ProDOS 8.
SystemKind = $E100BC

;; Inherit: <Apple2gsScheduler:SystemState>
SystemState = $E100BE

;; What the interrupt handler saw, seven bytes. <GetAddr> gives the addresses of five of them, for numbers that Apple's
;; guide calls reserved.
InterruptsSeen = $E100C3

;; Inherit: <Apple2gsFunctions:SoundVolume>
SoundVolume = $E100CA

;; Inherit: <Apple2gsFunctions:InterruptDepth>
InterruptDepth = $E100CB

;; Inherit: <Apple2gsFunctions:SoundInterruptSeen>
SoundInterruptSeen = $E100CC

;; A byte that <MTBootInit> and <MTReset> set to $FF. This ROM does not read it.
MiscellaneousFlag = $E100CF

;; Inherit: <Apple2gsFunctions:VerticalBlankForUser>
VerticalBlankForUser = $E100D7

;; The address of the heartbeat's first task, or 0.
HeartBeatTasks = $E100D8

;; The count of vertical blankings that <HeartBeatInterrupt> has handled, a long.
TickCounter = $E100DC

;; The slot of the mouse's firmware, or <NO_MOUSE>.
MouseSlot = $E100E0

;; The Event Manager's journal: a flag word and a jump to the driver.
JournalFlag = $E100E1

;; The journal's driver, a jump.
JournalDriver = $E100E3

;; The mouse's state from <ReadMouse>: its mode in the low byte and its status in the high byte.
MouseState = $E100E7

;; The mouse's X position on the screen.
MousePlaceX = $E100E9

;; The mouse's Y position on the screen.
MousePlaceY = $E100EB

;; The heartbeat task that jumps to <MouseTask>.
MouseHeartBeat = $E100ED

;; The Scheduler's busy word: not 0 while a tool set or the firmware must not be called.
BusyWord = $E100FF

;; Inherit: <Apple2gsFunctions:SerialInterrupts>
SerialInterrupts = $E10104

;; What the interrupt handler kept of the program at a BRK.
BreakVariables = $E10108

;; Inherit: <Apple2gsFunctions:BreakSpeed>
BreakSpeed = $E1011A

;; The cursor's character, and after it a byte of the text firmware's state.
CursorCharacter = $E10135

;; Inherit: <Apple2gsMonitor:ProgramSpeed>
ProgramSpeed = $E10138

;; The heartbeat task that jumps to <KeyboardTask>.
KeyboardHeartBeat = $E1014C

;; Where a function of a tool set ends that made the system busy: it has the system be not busy again, and goes on as
;; <ToStrip>.
;; In: X = the error or 0, Y = the bytes of the parameters
ToBusyStrip = $E10180

;; Where a function of a tool set ends: it moves the two return addresses over the parameters.
;; In: X = the error or 0, Y = the bytes of the parameters
ToStrip = $E10184

;; The address of the tool pointer table that <TLShutDown> goes back to in ROM 03, which <SetDefaultTPT> makes. It is
;; 0 until the first one is made.
DefaultTools = $E10188

;; Inherit: <Apple2gsFunctions:ToolMouseX>
ToolMouseX = $E10190

;; Inherit: <Apple2gsFunctions:ToolMouseY>
ToolMouseY = $E10191

;; Inherit: <Apple2gsFunctions:ToolMouseXHigh>
ToolMouseXHigh = $E10192

;; Inherit: <Apple2gsFunctions:ToolMouseYHigh>
ToolMouseYHigh = $E10193

;; Inherit: <Apple2gsFunctions:ToolMouseLimitsY>
ToolMouseLimitsY = $E10194

;; The high byte that the position being limited had before it moved.
ToolMouseOldHigh = $E10195

;; Inherit: <Apple2gsFunctions:ToolMouseStatus>
ToolMouseStatus = $E10196

;; Inherit: <Apple2gsFunctions:ToolMouseMode>
ToolMouseMode = $E10197

;; The byte that <IsPanelLocked> reads from the ADB microcontroller.
MicroMemoryByte = $E101A5

;; Inherit: <Apple2gsFunctions:MidiPollVector>
MidiPollVector = $E101B2

;; A vector in RAM for three routines of the Control and Window Managers, so that a patch can take them. X has which:
;; 0 for the Control Manager's `SendMessage`, and 2 and 4 for two of the Window Manager's. The ROM has it go to a
;; table in bank $FE with where each goes on.
ToolPatchVector = $E101BC

;; Inherit: <Apple2gsFunctions:MoveInfoVector>
MoveInfoVector = $E10200

;; The vector of the slot arbiter, which selects a slot's own firmware or the built-in one.
SlotArbiterVector = $E10208

;; Inherit: <Apple2gsFunctions:MouseLowLimits>
MouseLowLimits = $E102B8

;; Inherit: <Apple2gsFunctions:MouseHighLimits>
MouseHighLimits = $E102BC

;; Inherit: <Apple2gsFunctions:Settings>
Settings = $E102C0

;; Inherit: <Apple2gsFunctions:SettingDateFormat>
SettingDateFormat = $E102F4

;; Inherit: <Apple2gsFunctions:SettingTimeFormat>
SettingTimeFormat = $E102F5

;; The address of the system's tool pointer table, which starts with the count of its entries and has the address of
;; each tool set's function pointer table.
SystemTools = $E103C0

;; The address of the user's tool pointer table.
UserTools = $E103C4

;; The address of the system's work area pointer table, with an entry for each tool set.
SystemWorkAreas = $E103C8

;; The address of the user's work area pointer table.
UserWorkAreas = $E103CC

;; Inherit: <Apple2gsFunctions:ClockTime>
ClockTime = $E103E1

;; Inherit: <Apple2gsFunctions:ClockNewTime>
ClockNewTime = $E103E5

;; Five longs that <ReadTimeHex> and <WriteTimeHex> work in.
TimeWork = $E103E9

;; The handle of the table of IDs.
IdTableHandle = $E10FD0

;; The keyboard's interrupt: <KEYBOARD_INTERRUPTS_ON> or 0.
KeyboardInterrupts = $E10FD4

;; The masks of the three devices: for each the bits to keep of a character, and then the bits to set.
TextMasks = $E115AA

;; The types of the three devices, a byte each.
TextDeviceTypes = $E115B0

;; The slots of the three devices, or the addresses of their drivers, 4 bytes each.
TextDevicePlaces = $E115B3

;; The hook of an error output with BASIC entries, which <BasicOutput> has during its calls.
ErrorOutputHook = $E115BF

;; Inherit: <Apple2gsMemory:MemoryVectors>
MemoryVectors = $E11680

;; The low limits of an absolute device: X's, then Y's, 16 bits each.
AbsoluteLowLimits = $E11DD0

;; The high limits of an absolute device: X's, then Y's.
AbsoluteHighLimits = $E11DD4

;; The image of the super high-resolution screen.
Screen = $E12000

;; The scan line control bytes of the screen, one for each line.
ScreenControlBytes = $E19D00

;; The sixteen color tables of the screen.
ColorTables = $E19E00

;; The function pointer table of the Memory Manager, tool set 2.
MemoryFunctions = $FC0000

;; The function pointer table of the RAM disk, tool set 13.
RamDiskFunctions = $FC00C0

;; Inherit: <Apple2gsMemory:InstallMemoryPeeker>
InstallMemoryPeeker = $FC178A

;; The function pointer table of SANE, tool set 10, for the rest of the Toolbox: Apple2gsSane.asm has the table itself.
SaneFunctions = $FC1AE7

;; The function pointer table of LineEdit, tool set 20.
LineEditFunctions = $FC4765

;; The function pointer table of the Dialog Manager, tool set 21.
DialogFunctions = $FC6656

;; The function pointer table of the Scrap Manager, tool set 22.
ScrapFunctions = $FC9382

;; The function pointer table of the Font Manager, tool set 27.
FontFunctions = $FC9E1E

;; The function pointer table of the sound tools, tool set 8.
SoundFunctions = $FCCB53

;; The function pointer table of the Apple Desktop Bus tools, tool set 9.
AdbFunctions = $FCD6B2

;; Inherit: <Apple2gsAdb:SendMicroCommand>
SendMicroCommand = $FCD94E

;; The function pointer table of the Scheduler, tool set 7.
SchedulerFunctions = $FCDBDF

;; What the ROM font's handle points to: the font's address, and a handle's attributes, none.
SystemFontPointer = $FCDD1B

;; ROM 03's check of what GS/OS runs, for its driver (Apple2gsScheduler.asm).
CheckPatches = $FCE5A1

;; Inherit: <Apple2gsScheduler:SetSystemStackEntry>
SetSystemStackEntry = $FCE6A6

;; The function pointer table of the List Manager, tool set 28.
ListFunctions = $FCE701

;; The function pointer table of QuickDraw II, tool set 4.
QuickDrawFunctions = $FCFAEB

;; Inherit: <Apple2gsToolCalls:GetCodeResConverter>
GetCodeResConverter = $FCFE53

;; Inherit: <Apple2gsToolCalls:GetInterruptState>
GetInterruptState = $FCFF2F

;; Inherit: <Apple2gsToolCalls:SetInterruptState>
SetInterruptState = $FCFF54

;; Inherit: <Apple2gsToolCalls:GetIntStateRecSize>
GetIntStateRecSize = $FCFF79

;; The function pointer table of the Window Manager, tool set 14.
WindowFunctions = $FD0000

;; `Activate::Start` of the Window Manager.
ActivateStart = $FD1ECE

;; `Deactivate::Start` of the Window Manager.
DeactivateStart = $FD1EDF

;; The function pointer table of the Menu Manager, tool set 15.
MenuFunctions = $FD554A

;; The function pointer table of the Control Manager, tool set 16.
ControlFunctions = $FD9020

;; `SendMessage::Start` of the Control Manager.
SendMessageStart = $FD9C37

;; Inherit: <Apple2gsToolLocator:MessageByName>
MessageByName = $FDBFB5

;; Inherit: <Apple2gsToolLocator:MessageCenter>
MessageCenter = $FDC13E

;; Inherit: <Apple2gsToolLocator:StartUpTools>
StartUpTools = $FDC2D7

;; Inherit: <Apple2gsToolLocator:ShutDownTools>
ShutDownTools = $FDC502

;; Inherit: <Apple2gsToolLocator:SaveTextState>
SaveTextState = $FDC8D6

;; Inherit: <Apple2gsToolLocator:RestoreTextState>
RestoreTextState = $FDCA4C

;; Inherit: <Apple2gsToolLocator:TLMountVolume>
TLMountVolume = $FDCC4E

;; Inherit: <Apple2gsToolLocator:TLTextMountVolume>
TLTextMountVolume = $FDD0C1

;; Inherit: <Apple2gsToolLocator:GetROMResource>
GetROMResource = $FDD819

;; Inherit: <Apple2gsToolLocator:ReleaseROMResource>
ReleaseROMResource = $FDD8AD

;; Inherit: <Apple2gsAppleTalk:PrepareNetwork>
PrepareNetwork = $FDE3FD

;; Inherit: <Apple2gsAppleTalk:ResetNetwork>
ResetNetwork = $FDE400

;; The entries that the rest of the ROM, and programs, call in this bank. They keep their places.
ToolboxEntries = $FE0000

;; Starts the Toolbox: sets its vectors, the Tool Locator's tables, and boots the tool sets that are in the ROM. The
;; firmware calls it as the machine starts. Far: a jsl calls it.
;; Out: carry = set when the Toolbox did not start, A = 8 bits wide, X = 8 bits wide
StartRomTools = $FE001C

.scope StartRomTools

;; Returns with carry.
Return = $FE007E

.endscope


;; What <ToolDispatcher>, <ToolDispatcherFromGlue>, <UserToolDispatcher> and <UserToolDispatcherFromGlue> get at the
;; start.
DispatcherVectors = $FE0081

;; What <ToBusyStrip> and <ToStrip> get at the start: the second has the jump alone.
ReturnVectors = $FE0091

;; What <ToolPatchVector> gets at the start.
PatchVector = $FE0099

;; Goes to a function of a user's tool set, from code that was called with a jsl itself: a second return address is on
;; the stack already.
;; In: X = the function's number in the high byte, the tool set's in the low byte
;; Out: A = the low word of the set's work area, Y = the high word, X = the number
DispatchUserToolFromGlue = $FE009D

;; Goes to a function of a user's tool set.
;; In: X = the function's number in the high byte, the tool set's in the low byte
;; Out: A = the low word of the set's work area, Y = the high word, X = the number
;; Entry:
;;   LoadTables = takes the user's tables, for code that was called with a jsl itself
DispatchUserTool = $FE00A0

.scope DispatchUserTool

;; Takes the user's tables.
LoadTables = $FE00A6

.endscope


;; Goes to a function of a system tool set, from code that was called with a jsl itself: a second return address is on
;; the stack already.
;; In: X = the function's number in the high byte, the tool set's in the low byte
;; Out: A = the low word of the set's work area, Y = the high word, X = the number
DispatchToolFromGlue = $FE00C2

;; Goes to a function of a system tool set. The function gets two return addresses on the stack,
;; <DispatchTool::Return>'s and the caller's, and the caller's parameters are above them.
;; In: X = the function's number in the high byte, the tool set's in the low byte
;; Out: A = the low word of the set's work area, Y = the high word, X = the number
;; Entry:
;;   LoadTables = takes the system's tables, for code that was called with a jsl itself
;;   FindFunction = finds the function in the tables that <DispatchTool::Functions> and <DispatchTool::WorkArea> have
DispatchTool = $FE00C5

.scope DispatchTool continued

;; Takes the system's tables.
LoadTables = $FE00CB

;; Finds the tool set, and then the function.
FindFunction = $FE00E5

;; Returns to the program. A function comes back here.
Return = $FE0138

.endscope


;; The tool pointer table: the count of its entries with this one, and the address of the function pointer table of
;; each tool set.
RomToolSets = $FE0139

;; The functions of the Tool Locator, tool set 1: the count of entries with this one, and each function's address less
;; one.
LocatorFunctions = $FE01FD

;; The byte after <RomToolSets>.
RomToolSetsEnd = $FE01FD

;; The byte after <LocatorFunctions>.
LocatorFunctionsEnd = $FE0265

;; The function pointer table of a tool set that is not there: a count of 0.
NoFunctions = $FE0265

;; The user's tool pointer table before a program has a tool set of its own: only the count of its entries.
NoUserTools = $FE0269

;; TLBootInit: starts the Memory Manager, makes the tables of work areas, and boots the other tool sets.
;; Out: A = 0 or the first error, X = the same, carry = set for an error
TLBootInit = $FE026D

;; Makes the user's work area pointer table, with one entry.
;; Out: carry = set for an error, A = the error then
MakeUserWorkAreas = $FE0312

;; TLShutDown: ends the program's use of the Toolbox, which drops its patches and the user's tool sets.
;; Out: A = 0, carry = clear
TLShutDown = $FE0342

;; Forgets the user's tool sets: frees their tool pointer table, and cuts their work area pointer table to one entry.
;; In ROM 03 it is the end of <TLShutDown>, and ends the call.
;; Out: A = 16 bits wide
DropUserTools = $FE0345

;; TLStartUp: forgets the user's tool sets: frees their tool pointer table, and cuts their work area pointer table to
;; one entry.
;; Out: A = 0, carry = clear
TLStartUp = $FE0345

;; TLReset: resets the tool sets. When one has an error the Toolbox boots again, and the machine stops with
;; <ResetFailed>.
;; Out: A = 0, carry = clear
TLReset = $FE03D4

;; The text before the error's number when <TLReset> fails, with its length.
ResetFailed = $FE0422

;; TLStatus: puts "true" in the caller's result, as the Tool Locator is always active.
;; Out: A = 0, carry = clear
TLStatus = $FE0431

;; TLVersion: puts the version, <LOCATOR_VERSION>, in the caller's result.
;; Out: A = 0, carry = clear
;; Entry:
;;   SetResult = puts A there
TLVersion = $FE0436

.scope TLVersion

;; Puts A in the caller's result.
SetResult = $FE0439

.endscope


;; GetTSPtr: puts the address of a tool set's function pointer table in the caller's result.
;; Out: A = 0, carry = clear
GetTSPtr = $FE043E

;; SetTSPtr: gives a tool set a function pointer table, and calls its boot function. The first time it makes a copy of
;; the tool pointer table in RAM, and it makes the tables larger for a number past their end.
;; Out: A = 0, carry = clear
SetTSPtr = $FE0473

;; Makes <SetTSPtr>'s table in RAM the tool pointer table.
SetToolTable = $FE05A3

;; Makes both of <SetTSPtr>'s tables large enough for its tool set. The new entries have <NoFunctions> and no work
;; area.
GrowTables = $FE05C2

;; GetFuncPtr: puts a function's entry of its function pointer table, its address less one, in the caller's result.
;; Out: A = 0 or the error, carry = set for an error
GetFuncPtr = $FE06AB

;; GetWAP: puts the address of a tool set's work area in the caller's result.
;; Out: A = 0, carry = clear
GetWAP = $FE0710

;; SetWAP: gives a tool set a work area.
;; Out: A = 0 or the error, carry = set for an error
SetWAP = $FE0745

;; Asks the Memory Manager for a locked block for a table.
;; In: A = its size
;; Out: carry = set for an error, A = the error then. In ROM 01 X = the handle's low word and Y = its high word, and in
;;   ROM 03 A = its low word and X = its high word
MakeTable = $FE07A8

;; Plays the credits' sound with the first sound generator. It starts the Sound Tools when they aren't started.
;; Out: A = the error of SoundStartUp or of FFStartSound, or 0, M and X as the caller has them
PlayCreditsSound = $FE07C6

;; The first part of the credits' sound for FFStartSound: the wave's address and its pages, the frequency, where the
;; sound chip's memory has it, the size of the buffer there, the next wave, and the volume.
CreditsWave = $FE080C

;; The rest of it.
CreditsWave2 = $FE081E

;; LoadTools: loads each tool set of a list that isn't there already, or is too old. The list has a word with the
;; number of the sets, and the number and the lowest version of each.
;; Out: A = 0 or the first error, carry = set for an error
LoadTools = $FE0830

;; LoadOneTool: loads a tool set that isn't there already, or is too old.
;; Out: A = 0 or the error, carry = set for an error
LoadOneTool = $FE088F

;; UnloadOneTool: gives a tool set the entry of the default tool pointer table back, and lets go of the one that was
;; loaded.
;; Out: A = the last thing <ResetToolSet> had in it, carry = set when it isn't 0
UnloadOneTool = $FE08AC

;; SetDefaultTPT: makes a copy of the system's tool pointer table the default one, so that a patch stays when a
;; program ends.
;; Out: A = 0, carry = clear
SetDefaultTPT = $FE08C5

;; Finds out whether a tool set may load into the special memory, the banks with the screens.
;; Out: A = 0 if it may, as on a machine with 256 KB or with little free memory, or <LOAD_NO_SPECIAL>
ChooseMemory = $FE0925

;; Makes sure that a tool set is there and new enough. When it isn't, it has the System Loader start the copy that is
;; still in memory, or load the file, and sets the tool set's table. The parameters come off the stack, but for the
;; last word, which gets the new <LoadToolSet::Special>.
;;
;; A bug of Apple's: before it loads the set it compares the error with <LOADER_TOOLS>, and not the set's number.
;; Out: A = 0 or the error, carry = set for an error
LoadToolSet = $FE094D

;; Has the System Loader load the tool set's file.
;; Out: X = the low word of its address, Y = the high word, A = 0 or the error, carry = set for an error
LoadFile = $FE09D5

;; Asks the tool set for its version, and compares it with <LoadToolSet::Version>. Bit 15 of the set's, for a
;; version that isn't finished, doesn't count.
;; Out: A = 0 or the error, carry = set for an error
CheckVersion = $FE09F5

;; Makes the path of the tool set's file, <ToolPath> with the number at its end.
;; Out: carry = set for an error, A = the error then
MakePath = $FE0A3A

;; The path of a tool set's file, with its length and without the number.
ToolPath = $FE0AA1

;; Gives each of the system's tool sets the entry of the default tool pointer table back.
ResetTools = $FE0AB5

;; Gives a tool set but the System Loader's the entry of the default tool pointer table back. When the default table
;; doesn't have it, it gets <NoFunctions>. Then it lets go of the set's memory, unless ProDOS 8 runs or it had the
;; default table's entry already.
;;
;; A bug of Apple's: Y isn't always 0 at the look at the system table's count, so that it compares the number with a
;; word from another place in the table.
ResetToolSet = $FE0AD4

;; Makes a direct page on the stack with the two tables for a caller that has returned from it.
;; In: A = the tool set's number
;; Out: A = the same, Y = the same
EnterTables = $FE0B30

;; Takes the direct page of <EnterTables> away.
;; Keeps: A
LeaveTables = $FE0B55

;; Copies an entry of the default table to the system's.
;; In: Y = its place
CopyEntry = $FE0B5E

;; Makes the user ID of a tool set that is loaded.
;; In: A = the tool set's number
;; Out: A = the user ID
MakeToolId = $FE0B69

;; Goes to a routine by its number times 2 in X. <ToolPatchVector> comes here, so that a patch can take the three
;; routines.
PatchedRoutines = $FE0B70

;; The jump for each routine. The last one stops the machine.
PatchedRoutineTable = $FE0B73

;; Goes on with the Control Manager's `SendMessage`.
GoToSendMessage = $FE0B7B

;; Goes on with the Window Manager's `Activate`.
GoToActivate = $FE0B7F

;; Goes on with the Window Manager's `Deactivate`.
GoToDeactivate = $FE0B83

;; Stops the machine, as there is no such routine.
NoPatchedRoutine = $FE0B87

;; QDBootInit: sets the vector of the cursor's update, and copies <VectorImage> to <QuickDrawVectors>.
;; Out: A = 0, carry = clear
QDBootInit = $FE0B89

;; QDStartUp: starts QuickDraw II for a program: takes the screen's memory, turns the super high-resolution screen on,
;; clears it, and makes the first port, the cursor and the memory for text and for masks.
;; Out: A = 0 or the error, carry = set for an error
QDStartUp = $FE0BB5

;; Finds the size of the memory for the masks: three masks with a bit for each pixel, which have half the bytes of the
;; image's line, a mask of the pixels as wide as the line, and three scans.
;; In: A = the bytes of the widest image
;; Out: A = the size
FindMaskSize = $FE0D6E

;; QDShutDown: disposes of all that <QDStartUp> made, and turns the super high-resolution screen off. In ROM
;; 03 the fast font stays for the next start, but it may be purged. When QuickDraw II has not started, there is no error
;; after ROM 00.
;; Out: A = 0, carry = clear
QDShutDown = $FE0D7E

;; QDVersion: puts the version in the caller's result.
;; Out: A = 0, carry = clear
QDVersion = $FE0E43

;; Gives QuickDraw II's version, through <ReadVersionVector>.
;; Out: A = the version
ReadVersion = $FE0E50

;; QDReset: shuts QuickDraw II down.
;; Out: A = 0, carry = clear
QDReset = $FE0E54

;; QDStatus: whether QuickDraw II has started.
;; Out: A = 0, carry = clear
QDStatus = $FE0E5E

;; A new port for a screen with 320 pixels a line, as <InitPort> makes it. The image is the screen, the pen is one
;; pixel and black, the background is white, the clipping region is the largest rectangle and the visible region is
;; the image's.
NewPort320 = $FE0E70

;; The start of a new port for a screen with 640 pixels a line. The rest is that of <NewPort320>.
NewPort640 = $FE0F1A

;; The standard colors for 320 pixels a line, four bits each of red, green and blue.
Colors320 = $FE0F32

;; The standard colors for 640 pixels a line. A pixel's column gives the group of four colors that it has.
Colors640 = $FE0F52

;; The standard procedures of <SetStdProcs>, addresses less one: the vectors of text, lines, rectangles, rounded
;; rectangles, ovals, arcs, polygons, regions, pixels, comments, the width and the bounds of text, and pictures.
StandardProcedures = $FE0F72

;; Starts a function: the system is busy, and the direct page is the work area. The caller's D goes under the return
;; address of this call, so the function's parameters start at 9,s.
;; In: A = the address of the work area
;; Out: A = the address of the work area, D = the address of the work area
StartCall = $FE0FAA

;; Finds the program's own standard procedures. When there are none <PortKnown> says so.
;; Out: carry = set when the port has some, Work = their address
FindProcedures = $FE0FC3

;; Lets the drawing of a shape go on. Tool set 18 replaces <ShapeHookVector> to put the shape in a picture.
;; In: A = the shape's kind
;; Out: A = 0, carry = clear to go on
ShapeHook = $FE0FE7

;; SetStdProcs: fills a record with <StandardProcedures>.
;; Out: A = 0, carry = clear
SetStdProcs = $FE0FF8

;; A pointer that stands in for a region's handle, and the handle's attributes: the largest rectangle.
EverywhereRegion = $FE100C

;; The region that is the largest rectangle.
EverywhereData = $FE1012

;; GetAddress: gives the address of a table of QuickDraw II: 1 for the addresses of the screen's lines, 2 for
;; <PixelMasks320> and 3 for <PixelMasks640>. The number is not checked.
;; Out: A = 0, carry = clear
GetAddress = $FE101C

;; The tables of <GetAddress>.
TableAddresses = $FE1033

;; SetSysFont: sets the font of new ports.
;; Out: A = 0, carry = clear
SetSysFont = $FE103F

;; GetSysFont: gives the font of new ports.
;; Out: A = 0, carry = clear
GetSysFont = $FE1050

;; SetBufDims: gives the masks and the text buffer other sizes.
;; Out: A = 0 or the error, carry = set for an error
SetBufDims = $FE1061

;; ForceBufDims: is <SetBufDims> for a text buffer whose width is the parameter as it is, without room for a character
;; that reaches out.
;; Out: A = 0 or the error, carry = set for an error
ForceBufDims = $FE1099

;; SaveBufDims: writes the sizes of the masks and the text buffer to an eight-byte record.
;; Out: A = 0, carry = clear
SaveBufDims = $FE10A3

;; RestoreBufDims: gives the masks and the text buffer the sizes of a record of <SaveBufDims>.
;; Out: A = 0 or the error, carry = set for an error
RestoreBufDims = $FE10CB

;; What <QDBootInit> copies to <QuickDrawVectors>. The first jump gets its address for each shape.
VectorImage = $FE1114

;; OpenPicture: does nothing in the ROM. Tool set 18 has the function, and sets its vector.
;; Out: A = 0, carry = clear
OpenPicture = $FE1310

;; The byte after <VectorImage>.
VectorImageEnd = $FE1310

;; PicComment: does nothing in the ROM.
;; Out: A = 0, carry = clear
PicComment = $FE1313

;; ClosePicture: does nothing in the ROM.
;; Out: A = 0, carry = clear
ClosePicture = $FE1316

;; DrawPicture: does nothing in the ROM.
;; Out: A = 0, carry = clear
DrawPicture = $FE1319

;; KillPicture: does nothing in the ROM.
;; Out: A = 0, carry = clear
KillPicture = $FE131C

;; Calls NewHandle with the dispatcher's entry for a caller that has its return address on the stack too.
;; Out: A = 0 or the error, carry = set for an error
NewHandleFromRom = $FE131F

;; Calls DisposeHandle the same way.
;; Out: A = 0 or the error, carry = set for an error
DisposeHandleFromRom = $FE1327

;; Calls <CopyRgn> the same way. Nothing in the ROM runs this.
;; Out: A = 0 or the error, carry = set for an error
CopyRegionFromRom = $FE132C

;; Calls <SetVector> the same way.
;; Out: A = 0 or the error, carry = set for an error
SetVectorFromRom = $FE1331

;; Calls <GetVector> the same way.
;; Out: A = 0 or the error, carry = set for an error
GetVectorFromRom = $FE1336

;; Asks for memory.
;; In: A = the size, X = the owner's ID, Y = the attributes
;; Out: X = the low word of the handle, Y = the high word of the handle, A = the error, carry = set for an error
MakeHandle = $FE133B

;; Finds the fast font in memory from the last time, or loads it from <FastFontPath>. Then the Message Center has its
;; handle for the next time. Far: a jsl calls it.
;; In: A = QuickDraw II's direct page
;; Out: the font's handle in the caller's long on the stack, with bit 31 set, carry = set when there is no font
LoadFastFont = $FE134C

;; Asks the Message Center for the font of the last time, and has it stay in memory if it is there still. Then it
;; takes away the block with the message.
;; Out: A = the low word of the font's handle, X = the high word, carry = set when there is none
FindFastFont = $FE144B

;; Gives the Message Center a message with the font's handle.
KeepFastFont = $FE14DA

;; The path of the font's file, with its length.
FastFontPath = $FE1527

;; Disposes of a handle.
;; In: A = its low word, X = its high word
DropFastHandle = $FE153F

;; Asks for a block of memory.
;; In: A = its size, X = its attributes
;; Out: A = the low word of its handle, X = the high word, carry = set for an error
NewFastHandle = $FE1549

;; GrafOn: turns the super high-resolution screen on.
;; Out: A = 0, carry = clear
GrafOn = $FE155F

;; GrafOff: turns the super high-resolution screen off.
;; Out: A = 0, carry = clear
GrafOff = $FE1570

;; GetStandardSCB: gives the control byte for 320 pixels a line, color table 0 and no interrupt, which is 0.
;; Out: A = 0, carry = clear
GetStandardSCB = $FE1581

;; InitColorTable: writes the standard colors for the screen's mode to the caller's table.
;; Out: A = 0, carry = clear
InitColorTable = $FE1589

;; SetColorTable: copies the caller's table to one of the screen's sixteen.
;; Out: A = 0 or the error, carry = set for an error
SetColorTable = $FE15B9

;; GetColorTable: copies one of the screen's sixteen color tables to the caller's.
;; Out: A = 0 or the error, carry = set for an error
GetColorTable = $FE15E8

;; SetColorEntry: sets a color of one of the screen's tables.
;; Out: A = 0 or the error, carry = set for an error
SetColorEntry = $FE1617

;; GetColorEntry: gives a color of one of the screen's tables.
;; Out: A = 0 or the error, carry = set for an error
GetColorEntry = $FE164E

;; SetSCB: sets the control byte of a line of the screen.
;; Out: A = 0 or the error, carry = set for an error
SetSCB = $FE1685

;; GetSCB: gives the control byte of a line of the screen.
;; Out: A = 0 or the error, carry = set for an error
GetSCB = $FE16A5

;; SetAllSCBs: sets the control bytes of all the lines.
;; Out: A = 0, carry = clear
SetAllSCBs = $FE16C5

;; ClearScreen: fills the screen with a word, without the cursor.
;; Out: A = 0, carry = clear
ClearScreen = $FE16D8

;; SetMasterSCB: sets the mode that new ports and colors are for. The screen does not change.
;; Out: A = 0, carry = clear
SetMasterSCB = $FE1708

;; GetMasterSCB: gives the mode that new ports and colors are for.
;; Out: A = 0, carry = clear
GetMasterSCB = $FE1712

;; OpenPort: makes the regions of a port and starts it as <InitPort> does. The port becomes the current one.
;; Out: A = 0 or the error, carry = set for an error
OpenPort = $FE171C

;; InitPort: gives the fields of a port that has its regions the values of <NewPort320> or <NewPort640>, and makes it
;; the current one.
;; Out: A = 0 or the error, carry = set for an error
InitPort = $FE1761

;; ClosePort: disposes of the regions of a port.
;; Out: A = 0 or the error, carry = set for an error
ClosePort = $FE1808

;; SetPort: makes a port the current one.
;; Out: A = 0, carry = clear
SetPort = $FE1832

;; GetPort: gives the address of the current port.
;; Out: A = 0, carry = clear
GetPort = $FE184A

;; SetPortLoc: gives the current port another image: its mode, address, line size and rectangle.
;; Out: A = 0, carry = clear
SetPortLoc = $FE185B

;; GetPortLoc: writes the description of the current port's image to the caller's record.
;; Out: A = 0, carry = clear
GetPortLoc = $FE187E

;; SetPortRect: sets the rectangle of the current port.
;; Out: A = 0, carry = clear
SetPortRect = $FE1897

;; GetPortRect: writes the rectangle of the current port to the caller's.
;; Out: A = 0, carry = clear
GetPortRect = $FE18C2

;; SetPortSize: gives the port's rectangle another height and width. Its top left corner stays.
;; Out: A = 0, carry = clear
SetPortSize = $FE18E3

;; MovePortTo: moves the port's rectangle to a point. Its size stays.
;; Out: A = 0, carry = clear
MovePortTo = $FE1909

;; SetOrigin: gives the top left corner of the port's rectangle other coordinates. The rectangle of the image and the
;; visible region move with it, and the clipping region does not.
;; Out: A = 0 or the error, carry = set for an error
SetOrigin = $FE193D

;; SetClip: copies a region to the clipping region.
;; Out: A = 0 or the error, carry = set for an error
SetClip = $FE19B2

;; GetClip: copies the clipping region to a region.
;; Out: A = 0 or the error, carry = set for an error
GetClip = $FE19D2

;; ClipRect: makes the clipping region a rectangle.
;; Out: A = 0 or the error, carry = set for an error
ClipRect = $FE19F2

;; SetVisRgn: copies a region to the visible region.
;; Out: A = 0 or the error, carry = set for an error
SetVisRgn = $FE1A12

;; GetVisRgn: copies the visible region to a region.
;; Out: A = 0 or the error, carry = set for an error
GetVisRgn = $FE1A32

;; HidePen: lowers the pen's level by one, so that nothing is drawn while it is negative.
;; Out: A = 0, carry = clear
HidePen = $FE1A52

;; ShowPen: raises the pen's level by one.
;; Out: A = 0, carry = clear
ShowPen = $FE1A6C

;; GetPen: writes the pen's place to the caller's point.
;; Out: A = 0, carry = clear
GetPen = $FE1A7A

;; GetPenState: writes the pen's place, size, mode, pattern and mask to the caller's record.
;; Out: A = 0, carry = clear
GetPenState = $FE1A98

;; SetPenState: sets the pen's place, size, mode, pattern and mask from a record.
;; Out: A = 0, carry = clear
SetPenState = $FE1AB9

;; SetPenPat: sets the pen's pattern.
;; Out: A = 0, carry = clear
SetPenPat = $FE1AE4

;; GetPenPat: writes the pen's pattern to the caller's.
;; Out: A = 0, carry = clear
GetPenPat = $FE1AF2

;; SetSolidPenPat: gives the pen a pattern of one color.
;; Out: A = 0, carry = clear
SetSolidPenPat = $FE1B00

;; SetPenMask: sets the pen's mask, eight bytes with a bit for each pixel.
;; Out: A = 0, carry = clear
SetPenMask = $FE1B12

;; GetPenMask: writes the pen's mask to the caller's.
;; Out: A = 0, carry = clear
GetPenMask = $FE1B2A

;; SetBackPat: sets the background's pattern.
;; Out: A = 0, carry = clear
SetBackPat = $FE1B38

;; GetBackPat: writes the background's pattern to the caller's.
;; Out: A = 0, carry = clear
GetBackPat = $FE1B46

;; SetSolidBackPat: gives the background a pattern of one color.
;; Out: A = 0, carry = clear
SetSolidBackPat = $FE1B54

;; SolidPattern: fills the caller's pattern with a color, for the machine's screen mode.
;; Out: A = 0, carry = clear
SolidPattern = $FE1B66

;; Fills <PatternWork> with a color.
;; In: X = the color, A = the mode of the image
FillPatternWork = $FE1B78

;; Repeats a color for the pixels of a word.
;; In: X = the color, A = the mode of the image
;; Out: A = the word
ColorToWord = $FE1B96

;; A word of pixels for each color at 640 pixels a line.
ColorWords640 = $FE1BB1

;; A word of pixels for each color at 320 pixels a line.
ColorWords320 = $FE1BB9

;; SetPenSize: sets the height and the width of the pen.
;; Out: A = 0, carry = clear
SetPenSize = $FE1BD9

;; GetPenSize: writes the pen's height and width to the caller's point.
;; Out: A = 0, carry = clear
GetPenSize = $FE1BEC

;; PenNormal: gives the pen its first size, mode, pattern and mask. Its place stays.
;; Out: A = 0, carry = clear
PenNormal = $FE1C0A

;; MoveTo: moves the pen to a point.
;; Out: A = 0, carry = clear
MoveTo = $FE1C2F

;; Move: moves the pen by a distance.
;; Out: A = 0, carry = clear
Move = $FE1C42

;; SetFont: sets the port's font, and gives it the ID 0.
;; Out: A = 0, carry = clear
SetFont = $FE1C5B

.scope SetFont continued

;; Takes the fast font for the ROM's, if there is one. Nothing comes here: it is a bug of Apple's.
RomFont = $FE1C86

.endscope


;; SetPenMode: sets the mode of the pen of the current port.
;; Out: A = 0, carry = clear
SetPenMode = $FE1C9F

;; SetTextSize: sets the size of the text of the current port.
;; Out: A = 0, carry = clear
SetTextSize = $FE1CA4

;; SetFontFlags: sets the font flags of the current port.
;; Out: A = 0, carry = clear
SetFontFlags = $FE1CA9

;; SetTextFace: sets the style of the text of the current port.
;; Out: A = 0, carry = clear
SetTextFace = $FE1CAE

;; SetTextMode: sets the mode of the text of the current port.
;; Out: A = 0, carry = clear
SetTextMode = $FE1CB3

;; SetForeColor: sets the color of the text of the current port.
;; Out: A = 0, carry = clear
SetForeColor = $FE1CB8

;; SetBackColor: sets the background color of the text of the current port.
;; Out: A = 0, carry = clear
SetBackColor = $FE1CBD

;; SetArcRot: sets the rotation of arcs, which is not used. ROM 03 has the bit `WIDE_PATTERNS` in it.
;; Out: A = 0, carry = clear
SetArcRot = $FE1CC2

;; SetSpaceExtra: sets the extra width of a space, a fixed-point number.
;; Out: A = 0, carry = clear
SetSpaceExtra = $FE1CCF

;; SetCharExtra: sets the extra width of a character, a fixed-point number.
;; Out: A = 0, carry = clear
SetCharExtra = $FE1CD4

;; SetPicSave: sets the handle of the open picture of the current port.
;; Out: A = 0, carry = clear
SetPicSave = $FE1CD9

;; SetRgnSave: sets the handle of the open region of the current port.
;; Out: A = 0, carry = clear
SetRgnSave = $FE1CDE

;; SetPolySave: sets the handle of the open polygon of the current port.
;; Out: A = 0, carry = clear
SetPolySave = $FE1CE3

;; SetGrafProcs: sets the address of the program's own standard procedures.
;; Out: A = 0, carry = clear
SetGrafProcs = $FE1CE8

;; SetUserField: sets the program's long.
;; Out: A = 0, carry = clear
SetUserField = $FE1CFA

;; SetSysField: sets the system's long.
;; Out: A = 0, carry = clear
SetSysField = $FE1CFF

;; SetClipHandle: sets the handle of the clipping region of the current port.
;; Out: A = 0, carry = clear
SetClipHandle = $FE1D04

;; SetVisHandle: sets the handle of the visible region of the current port.
;; Out: A = 0, carry = clear
SetVisHandle = $FE1D09

;; SetFontID: sets the ID of the font of the current port.
;; Out: A = 0, carry = clear
SetFontID = $FE1D0E

;; GetPenMode: gives the mode of the pen of the current port.
;; Out: A = 0, carry = clear
GetPenMode = $FE1D21

;; GetTextSize: gives the size of the text of the current port.
;; Out: A = 0, carry = clear
GetTextSize = $FE1D26

;; GetFontFlags: gives the font flags of the current port.
;; Out: A = 0, carry = clear
GetFontFlags = $FE1D2B

;; GetTextFace: gives the style of the text of the current port.
;; Out: A = 0, carry = clear
GetTextFace = $FE1D30

;; GetTextMode: gives the mode of the text of the current port.
;; Out: A = 0, carry = clear
GetTextMode = $FE1D35

;; GetForeColor: gives the color of the text of the current port.
;; Out: A = 0, carry = clear
GetForeColor = $FE1D3A

;; GetBackColor: gives the background color of the text of the current port.
;; Out: A = 0, carry = clear
GetBackColor = $FE1D3F

;; GetArcRot: gives the rotation of arcs, which is not used. ROM 03 has the bit `WIDE_PATTERNS` in it.
;; Out: A = 0, carry = clear
GetArcRot = $FE1D44

;; GetFont: gives the handle of the font of the current port.
;; Out: A = 0, carry = clear
GetFont = $FE1D51

;; GetFontID: gives the ID of the font of the current port.
;; Out: A = 0, carry = clear
GetFontID = $FE1D56

;; GetSpaceExtra: gives the extra width of a space, a fixed-point number.
;; Out: A = 0, carry = clear
GetSpaceExtra = $FE1D5B

;; GetCharExtra: gives the extra width of a character, a fixed-point number.
;; Out: A = 0, carry = clear
GetCharExtra = $FE1D60

;; GetPicSave: gives the handle of the open picture of the current port.
;; Out: A = 0, carry = clear
GetPicSave = $FE1D65

;; GetRgnSave: gives the handle of the open region of the current port.
;; Out: A = 0, carry = clear
GetRgnSave = $FE1D6A

;; GetPolySave: gives the handle of the open polygon of the current port.
;; Out: A = 0, carry = clear
GetPolySave = $FE1D6F

;; GetGrafProcs: gives the address of the program's own standard procedures.
;; Out: A = 0, carry = clear
GetGrafProcs = $FE1D74

;; GetUserField: gives the program's long.
;; Out: A = 0, carry = clear
GetUserField = $FE1D79

;; GetSysField: gives the system's long.
;; Out: A = 0, carry = clear
GetSysField = $FE1D7E

;; GetClipHandle: gives the handle of the clipping region of the current port.
;; Out: A = 0, carry = clear
GetClipHandle = $FE1D83

;; GetVisHandle: gives the handle of the visible region of the current port.
;; Out: A = 0, carry = clear
GetVisHandle = $FE1D88

;; Copies the port's image description and rectangle to the direct page, from <PortScb> to <PortRight>, through
;; <CopyPortHeadVector>.
CopyPortHead = $FE1D9B

;; Copies the direct page's image description and rectangle back to the port.
StorePortHead = $FE1DEC

;; Copies the caller's pattern to <PatternWork>, through <ReadPatternVector>.
;; In: 12,s = the address of the pattern, a long
ReadPattern = $FE1DF9

;; Copies <PatternWork> to the caller's pattern.
;; In: 12,s = the address of the pattern, a long
WritePattern = $FE1E1F

;; Makes <PatternWork> the pen's pattern, shifted for the image's left edge, through <PreparePenPatternVector>.
PreparePenPattern = $FE1E3B

;; The same with the background's pattern, through <PrepareBackPatternVector>.
PrepareBackPattern = $FE1E6E

;; Copies the pen's pattern to <PatternWork>, through <CopyPenPatternVector>.
;; <PORT_PATTERN_PLAIN> gets whether all its words are the same.
CopyPenPattern = $FE1EA1

;; Copies the background's pattern to <PatternWork>, through <CopyBackPatternVector>.
;; <PORT_PATTERN_PLAIN> gets whether all its words are the same.
CopyBackPattern = $FE1EE4

;; Copies <PatternWork> to the pen's pattern.
StorePenPattern = $FE1F27

;; Copies <PatternWork> to the background's pattern.
StoreBackPattern = $FE1F3B

;; Shifts each line of <PatternWork> to the left, around, through <ShiftPatternVector>. A pattern starts at the port's
;; column 0, not at the image's edge.
;; In: Y = the pixels
;;
;; With 640 pixels a line, a pattern whose lines have 8 pixels becomes one with 16 first.
ShiftPattern = $FE1F4F

;; Makes <MaskWork> the pen's mask with a pixel's bits for each bit, shifted for the image's left edge, through
;; <PreparePenMaskVector>.
PreparePenMask = $FE1FBD

;; Copies the caller's mask to <MaskWork>.
;; In: 12,s = the address of the mask, a long
ReadPenMask = $FE1FE2

;; Copies <MaskWork> to the caller's mask.
;; In: 12,s = the address of the mask, a long
WritePenMask = $FE1FFE

;; Copies <MaskWork> to the pen's mask.
StorePenMask = $FE201A

;; Copies the pen's mask to <MaskWork>, through <CopyPenMaskVector>.
CopyPenMask = $FE202E

;; Gives each bit of <MaskWork> all the bits of its pixel, through <ExpandPenMaskVector>, from the last byte to the
;; first.
ExpandPenMask = $FE2042

;; Shifts each line of <MaskWork> to the left, around, through <ShiftPenMaskVector>.
;; In: A = the pixels
;;
;; With 640 pixels a line, the mask's lines of 8 pixels become 16 first, but not in a port with <WIDE_PATTERNS>.
ShiftPenMask = $FE20A5

;; Turns the 32 bits of two words of an image to the left, around, through <RotateBitsVector>. The first byte of an
;; image's word is the left one, so the bytes change places before and after.
;; In: A = the first word, Y = the second word, PixelShift = the bits
;; Out: A = the first word, Y = the second word
RotateBits = $FE210F

;; SetRect: writes four coordinates to a rectangle.
;; Out: A = 0, carry = clear
SetRect = $FE212C

;; OffsetRect: moves a rectangle.
;; Out: A = 0, carry = clear
OffsetRect = $FE2149

;; InsetRect: moves the sides of a rectangle inward.
;; Out: A = 0, carry = clear
InsetRect = $FE2166

;; SectRect: finds the rectangle that two rectangles share, and whether there is one. Without one the result is all
;; zero.
;; Out: A = 0, carry = clear
SectRect = $FE218F

;; UnionRect: finds the smallest rectangle around two rectangles.
;; Out: A = 0, carry = clear
UnionRect = $FE21E1

;; PtInRect: whether a point is in a rectangle.
;; Out: A = 0, carry = clear
PtInRect = $FE220C

;; Pt2Rect: makes a rectangle from its top left and its bottom right corner.
;; Out: A = 0, carry = clear
Pt2Rect = $FE2238

;; EqualRect: whether two rectangles are the same.
;; Out: A = 0, carry = clear
EqualRect = $FE2256

;; NotEmptyRect: whether a rectangle has a height and a width above 0.
;; Out: A = 0, carry = clear
NotEmptyRect = $FE2273

;; Random: gives a random number from -32767 to 32767. The seed becomes 16807 times itself, modulo 2147483647, or
;; almost.
;;
;; A bug of Apple's: the carry out of the last addition to the seed's low word is lost, so the seed is 65536 too low
;; then.
;; Out: A = 0, carry = clear
Random = $FE2297

;; SetRandSeed: sets the seed of <Random>.
;; Out: A = 0, carry = clear
SetRandSeed = $FE231C

;; AddPt: adds the first point to the second.
;; Out: A = 0, carry = clear
AddPt = $FE232D

;; SubPt: subtracts the first point from the second.
;; Out: A = 0, carry = clear
SubPt = $FE2341

;; SetPt: writes two coordinates to a point.
;; Out: A = 0, carry = clear
SetPt = $FE2355

;; EqualPt: whether two points are the same.
;; Out: A = 0, carry = clear
EqualPt = $FE2366

;; LocalToGlobal: gives a point of the current port the coordinates of its image, whose top left corner is 0, 0.
;; Out: A = 0, carry = clear
LocalToGlobal = $FE2383

;; GlobalToLocal: gives a point of the image the coordinates of the current port.
;; Out: A = 0, carry = clear
GlobalToLocal = $FE23AA

;; GetPixel: gives the color of a point of the port's image. It does not check that the point is in the image.
;; Out: A = 0, carry = clear
GetPixel = $FE23D1

;; ScalePt: scales a point by the sizes of two rectangles: its line by their heights and its column by their widths.
;; Out: A = 0, carry = clear
ScalePt = $FE2431

;; Copies the pattern, where the mask of the clip and the pen's mask let it.
DrawCopyMasked = $FE24D0

;; Turns the bits of the pattern on (OR), where the mask of the clip and the pen's mask let it.
DrawOrMasked = $FE2568

;; Turns the bits of the pattern over (exclusive OR), where the mask of the clip and the pen's mask let it.
DrawExclusiveOrMasked = $FE25F6

;; Turns the bits of the pattern off (BIC), where the mask of the clip and the pen's mask let it.
DrawBitClearMasked = $FE2684

;; Turns the bits of the pattern over (exclusive OR).
DrawExclusiveOr = $FE2721

.scope DrawExclusiveOr

;; Do the words fit in one go?
;;
;; A bug of Apple's: a part has <UNROLLED_WORDS> words, but the count goes down by one less. So each part draws
;; one word too many: the first one is all of the last word, and those of further parts are past the end.
NextPart = $FE27AF

.endscope


;; Turns bits over in <UNROLLED_WORDS> words, from the last one down.
;; In: X = the bits, Y = the place before the first word, in the data bank
;; Entry:
;;   Return = returns
FlipWords = $FE27F5

.scope FlipWords

;; Returns.
Return = $FE2A25

.endscope


;; Copies the pattern.
DrawCopy = $FE2A26

;; Fills <UNROLLED_WORDS> words, from the last one down.
;; In: A = the bits, Y = the place before the first word, in the data bank
;; Entry:
;;   Return = returns
FillWords = $FE2AF9

.scope FillWords

;; Returns.
Return = $FE2BE9

.endscope


;; Where to go into <FillWords> for each number of words: the last ones store the first words.
FillEntries = $FE2BEA

;; Makes the next bank the data bank.
NextDataBank = $FE2C8A

;; Turns the bits of the pattern on (OR).
DrawOr = $FE2C90

;; Turns the bits of the pattern off (BIC).
DrawBitClear = $FE2D09

;; Sets the first of <QuickDrawVectors> for the pen's mode, through <ChooseSlabVector>: with masks for a clip that is
;; not a rectangle, or a pen's mask that is not all of its bits.
;; Out: in ROM 03, carry = set for the routines with masks, and clear for the others
ChooseSlab = $FE2D92

;; The jumps of <ChooseSlab>, with masks and then without: copy, OR, exclusive OR and bit clear.
SlabJumps = $FE2DD9

;; Gets the port, the pen's pattern, its mask and its mode ready for a line or a rectangle's frame, through
;; <PreparePenVector>.
PreparePen = $FE2DF9

;; Finds the first and the last word of a line from <ShapeLeft> to <ShapeRight>, and their bits, through
;; <FindEdgesVector>.
FindEdges = $FE2E1A

;; The bits of a word from a pixel on to the right, for 640 pixels a line, as bytes. Every other one is for 320.
FirstEdges = $FE2E84

;; The bits of a word up to a pixel.
LastEdges = $FE2E94

;; Draws a shape with the verb: finds the clip and the pattern, and fills it.
;; Out: A = 0 or the error, carry = set for an error
DrawShape = $FE2EA4

;; The routine that finds the pattern and the mode of each verb.
VerbRoutines = $FE2EF5

;; Has the pen's pattern and mode for framing and painting.
;; Out: A = the mode
UsePenPattern = $FE2EFF

;; Has the background's pattern for erasing.
;; Out: A = the mode copy
UseBackground = $FE2F09

;; Has a pattern with all bits 1 for turning over.
;; Out: A = the mode exclusive OR
UseInversion = $FE2F11

;; Has the caller's pattern for filling.
;; Out: A = the mode copy
UseFillPattern = $FE2F3A

;; Draws the lines of the shape: a region with the scans, a round shape line by line, or a box.
DrawWithScans = $FE2F48

;; FrameRect: draws the frame of a rectangle with the pen.
;; Out: A = 0 or the error, carry = set for an error
FrameRect = $FE2F5A

;; PaintRect: fills a rectangle with the pen's pattern.
;; Out: A = 0 or the error, carry = set for an error
PaintRect = $FE2F5F

;; EraseRect: fills a rectangle with the background's pattern.
;; Out: A = 0 or the error, carry = set for an error
EraseRect = $FE2F64

;; InvertRect: turns the pixels of a rectangle over.
;; Out: A = 0 or the error, carry = set for an error
InvertRect = $FE2F69

;; FillRect: fills a rectangle with a pattern.
;; Out: A = 0 or the error, carry = set for an error
FillRect = $FE2F87

;; Copies the caller's rectangle to <ShapeTop>.
;; In: 11,s = the address of the rectangle, a long
ReadRectangle = $FE2FAD

;; Goes to the standard procedure of rectangles: the vector or the program's own, whose address goes on the stack
;; under the bank.
;; In: X = the verb
CallRectangle = $FE2FC2

;; Draws a rectangle without the hook, for a pen that isn't hidden and a port without an open region.
;; Out: A = 0 or the error, carry = set for an error
DrawRectangleAtOnce = $FE2FEC

;; Draws a rectangle, through <StdRectVector>. A frame goes into the open region.
;; Out: A = 0 or the error, carry = set for an error, or with A = 0 when nothing shows
StdRect = $FE2FF6

;; Fills a rectangle, through <PaintRectangleVector> and the three after it.
;; Out: A = 0 or the error, carry = set for an error
FillOneRectangle = $FE3015

;; Draws the frame of a rectangle as four boxes, or as one when the pen is larger than half of the rectangle, through
;; <FrameRectangleVector>.
;; Out: A = 0 or the error, carry = set for an error, or with A = 0 when nothing shows
FrameRectangle = $FE301D

;; Fills the part of a box that shows, line by line, through <FillBoxVector> and <FillShapeVector>.
FillBox = $FE30C6

.scope FillBox

;; A part of it shows.
Visible = $FE30D0

.endscope


;; Fills the box line by line. With the modes copy and exclusive OR and a plain pattern it doesn't call the slab's
;; routine for each line: there is a loop for boxes of one word, of two words, and of more.
;; Keeps: ShapeBottom
FillPlainBox = $FE310C

;; Finds the pattern's line for the first line of the box.
;; Out: X = the place of the line from <PatternWork>, LineNumber = the same
FindPatternLine = $FE3409

;; Returns to the caller's caller when the pen is hidden.
ReturnIfPenHidden = $FE3417

;; Gets the size of the pen, or returns to the caller's caller when it has no height or no width.
ReturnIfPenEmpty = $FE342F

;; Finds the address of the line <ShapeTop> in the image, and makes its bank the data bank, which the caller keeps.
;; Out: LineNumber = the line, LinePlace = the address of the line
FindFirstLine = $FE3447

;; Gets the words of the pattern and of the mask for the line. The pattern turns over for a mode with bit 15 set.
PickPatternLine = $FE34C5

;; Goes to the next line of the image, and to the next bank with it.
NextImageLine = $FE34F4

;; LineTo: draws a line from the pen to a point, and leaves the pen there.
;; Out: A = 0 or the error, carry = set for an error
LineTo = $FE3505

;; Line: draws a line from the pen over a distance, and leaves the pen there.
;; Out: A = 0 or the error, carry = set for an error
Line = $FE3522

;; Goes to the standard procedure of lines: the vector or the program's own.
CallLine = $FE353C

;; Draws a line without the hook, when the pen isn't hidden, no region is open, and all is ready. An open
;; polygon isn't looked for.
;; Out: A = 0 or the error, carry = set for an error
DrawLineAtOnce = $FE355F

;; Draws a line from <StartTop> and <StartLeft> to <EndTop> and <EndLeft>, through <StdLineVector>. The line goes into
;; the open polygon and the open region.
;;
;; The pen hangs to the right of and below each point. The two edges of its track are fixed-point numbers, and each
;; line of the image has the pixels between them. A straight line is a box.
;; Out: A = 0 or the error, carry = set for an error
StdLine = $FE356D

;; Draws the spans of a line, from its first row to its last. With a pattern whose words are all the same it doesn't
;; look for each row's. For exclusive OR it draws a span within one word itself.
;; In: Work = bit 14 set for exclusive OR. The modes OR and bit clear come with what the word had before
DrawPlainLine = $FE3794

;; Copies the pen's place to the start of the line, and to the shape's rectangle.
ReadPenPlace = $FE38C7

;; Sets the pen's place to the end of the line.
MovePen = $FE38D9

;; Divides two integers and gives the ratio as a fixed-point number, as <FixRatio> does. It calls the
;; Toolbox's <LongDivide> only for a fraction.
;; In: 5,s = the dividend, 3,s = the divisor
;; Out: 3,s = the ratio, a long, in place of the space before the dividend: it is $7FFF in the high word for a divisor
;; of 0, and the low word isn't set; the two parameters are off the stack
DivideFixed = $FE38E7

;; Copies a line, shifted.
CopyShiftedForward = $FE3985

;; Turns the bits of a line on (OR), shifted.
OrShiftedForward = $FE39FD

;; Turns the bits of a line over (exclusive OR), shifted.
ExclusiveOrShiftedForward = $FE3A70

;; Turns the bits of a line off (bit clear), shifted.
BitClearShiftedForward = $FE3AE3

;; Copies a line from the last word to the first, shifted.
CopyShiftedBackward = $FE3B5C

;; Turns the bits of a line on (OR) from the last word to the first, shifted.
OrShiftedBackward = $FE3BCF

;; Turns the bits of a line over (exclusive OR) from the last word to the first, shifted.
ExclusiveOrShiftedBackward = $FE3C3B

;; Turns the bits of a line off (bit clear) from the last word to the first, shifted.
BitClearShiftedBackward = $FE3CA7

;; Copies a line, where the source and the image have the pixels at the same places.
CopyStraightForward = $FE3D19

;; Turns the bits of a line on (OR), where the source and the image have the pixels at the same places.
OrStraightForward = $FE3D6B

;; Turns the bits of a line over (exclusive OR), where the source and the image have the pixels at the same places.
ExclusiveOrStraightForward = $FE3DB8

;; Turns the bits of a line off (bit clear), where the source and the image have the pixels at the same places.
BitClearStraightForward = $FE3E05

;; Copies a line from the last word to the first, where the source and the image have the pixels at the same places.
CopyStraightBackward = $FE3E58

;; Turns the bits of a line on (OR) from the last word to the first, where the source and the image have the pixels at
;; the same places.
OrStraightBackward = $FE3EA3

;; Turns the bits of a line over (exclusive OR) from the last word to the first, where the source and the image have
;; the pixels at the same places.
ExclusiveOrStraightBackward = $FE3EE9

;; Turns the bits of a line off (bit clear) from the last word to the first, where the source and the image have the
;; pixels at the same places.
BitClearStraightBackward = $FE3F2F

;; Copies a line in the same mode of pixels, when the clip is a rectangle and the image is the screen. The first word
;; and the last one have their masks, and <CopyWordsForward> copies the words between them.
CopyFastForward = $FE3F7B

;; Copies the last word of the line, after <CopyFastForward>.
CopyLastWord = $FE3FD4

;; Copies up to 79 words, the last ones of the list. <CopyFastForward> goes to the place for its count.
;; In: X = the source's address, Y = the image's address
CopyWordsForward = $FE3FFC

;; The same from the last word to the first.
CopyFastBackward = $FE41D7

;; Copies the first word of the line, after <CopyFastBackward>.
CopyFirstWord = $FE4228

;; Copies up to 79 words, the first ones of a line, from the last to the first.
;; In: X = the source's address, Y = the image's address
CopyWordsBackward = $FE4250

;; Copies pixels, through <StdPixelsVector>, and gives the call to the hook when the target is the port's image.
;; Nothing happens while the pen is hidden.
;; Out: A = 0 or the error, carry = set for an error
StdPixels = $FE442B

;; Copies pixels from one image to another, through `CopyPixelsVector`, but not in ROM 00. When the source and the image
;; overlap, the lines and words go in the order that does not lose pixels.
;; Out: A = 0 or the error, carry = set for an error
CopyPixels = $FE4441

;; Finds the part of the target that shows: in the target's rectangle, in the third region, and in the port's
;; rectangle and regions, through <ClipPixelsVector>.
;; Out: carry = clear when a part shows
ClipPixels = $FE462F

;; When the image is the source too, makes the part for the cursor's shield the smallest rectangle around the source
;; and the target, through <JoinRectanglesVector>.
JoinRectangles = $FE46A0

;; PPToPort: copies pixels from an image to the current port, clipped by the port and its regions. The coordinates are
;; the port's.
;; Out: A = 0 or the error, carry = set for an error
PPToPort = $FE46CE

;; ScrollRect: moves the pixels of a rectangle in the port, erases what they leave, and gives that part as a region.
;; Out: A = 0 or the error, carry = set for an error
ScrollRect = $FE4747

;; PaintPixels: copies pixels between two images that a record describes, clipped by a region of the caller's or by
;; nothing.
;; Out: A = 0 or the error, carry = set for an error
PaintPixels = $FE494D

;; Finds the first and last words of a line in the source and in the image, and the shift between them, through
;; <FindPixelBytesVector>.
;; Out: PixelShift = twice the bits to shift the source to the right
FindPixelBytes = $FE4A0D

;; Goes to the standard procedure of pixels: the vector, or the program's own when the image is the port's.
CallPixels = $FE4ADE

;; Whether the target is the image of the port.
;; Out: carry = set when it is
IsPortImage = $FE4AF9

;; Sets the first of <QuickDrawVectors> for the mode, the direction and the shift of a transfer, through
;; <ChoosePixelSlabVector>.
ChoosePixelSlab = $FE4B0B

;; The jumps of <ChoosePixelSlab>: four modes each shifted forward, shifted backward, straight forward and straight
;; backward, and then the two fast ones.
PixelSlabJumps = $FE4B9B

;; Shifts a word of an image to the right by <PixelShift>, through <ShiftWordVector>: the bits that stay in the word.
;; Goes on into <ShiftWordBy>.
;; In: A = the word
;; Out: A = the bits
ShiftWord = $FE4BE3

;; The same with a shift of the caller's, through <ShiftWordByVector>.
;; In: A = the word, X = twice the bits
;; Out: A = the bits
ShiftWordBy = $FE4BE5

;; The routine of <ShiftWordBy> for each count of bits, 0 to 15.
ShiftWordByRoutines = $FE4BE8

;; Shifts for 15 bits.
Right15 = $FE4C08

;; Shifts for 14 bits.
Right14 = $FE4C0D

;; Shifts for 13 bits.
Right13 = $FE4C13

;; Shifts for 12 bits.
Right12 = $FE4C1A

;; Shifts for 11 bits.
Right11 = $FE4C22

;; Shifts for 10 bits.
Right10 = $FE4C2A

;; Shifts for 9 bits.
Right9 = $FE4C31

;; Shifts for 8 bits.
Right8 = $FE4C37

;; Shifts for 7 bits.
Right7 = $FE4C3C

;; Shifts for 6 bits.
Right6 = $FE4C46

;; Shifts for 5 bits.
Right5 = $FE4C4F

;; Shifts for 4 bits.
Right4 = $FE4C57

;; Shifts for 3 bits.
Right3 = $FE4C5E

;; Shifts for 2 bits.
Right2 = $FE4C64

;; Shifts for 1 bit.
Right1 = $FE4C69

;; Shifts for 0 bits.
Right0 = $FE4C6D

;; The bits of a word of an image that go to the next word in a shift to the right by <PixelShift>, through
;; <ShiftCarryVector>. Goes on into <ShiftCarryBy>.
;; In: A = the word
;; Out: A = the bits
ShiftCarry = $FE4C6E

;; The same with a shift of the caller's, through <ShiftCarryByVector>.
;; In: A = the word, X = twice the bits
;; Out: A = the bits
ShiftCarryBy = $FE4C70

;; The routine of <ShiftCarryBy> for each count of bits, 0 to 15.
ShiftCarryByRoutines = $FE4C73

;; Shifts for 0 bits.
Carry0 = $FE4C93

;; Shifts for 1 bit.
Carry1 = $FE4C97

;; Shifts for 2 bits.
Carry2 = $FE4C9C

;; Shifts for 3 bits.
Carry3 = $FE4CA2

;; Shifts for 4 bits.
Carry4 = $FE4CA9

;; Shifts for 5 bits.
Carry5 = $FE4CB1

;; Shifts for 6 bits.
Carry6 = $FE4CB9

;; Shifts for 7 bits.
Carry7 = $FE4CC0

;; Shifts for 8 bits.
Carry8 = $FE4CC6

;; Shifts for 9 bits.
Carry9 = $FE4CCB

;; Shifts for 10 bits.
Carry10 = $FE4CD5

;; Shifts for 11 bits.
Carry11 = $FE4CDE

;; Shifts for 12 bits.
Carry12 = $FE4CE6

;; Shifts for 13 bits.
Carry13 = $FE4CED

;; Shifts for 14 bits.
Carry14 = $FE4CF3

;; Shifts for 15 bits.
Carry15 = $FE4CF8

;; Finds the part of a shape that shows, through <ClipShapeVector>. Goes on into <ClipDrawBounds>.
;; Out: carry = clear when a part shows
ClipShape = $FE4CFC

;; Cuts the rectangle at <DrawTop> to the port's rectangle, its image, and the rectangles of its two regions, through
;; <ClipDrawBoundsVector>.
;; Out: carry = clear when a part shows
ClipDrawBounds = $FE4CFF

;; Makes the part that shows the rectangle at <ShapeTop>.
CopyClippedToShape = $FE4D88

;; Copies the rectangle at <ShapeTop> to <DrawTop>.
CopyShapeToDraw = $FE4D99

;; The arrow for 320 pixels a line, 11 lines of four words. The image, the mask and the hot spot.
ArrowCursor320 = $FE4DAA

;; The arrow for 640 pixels a line, 11 lines of two words. The image, the mask and the hot spot.
ArrowCursor640 = $FE4E62

;; Makes the cursor's memory, takes the scan line's interrupt, and sets the arrow.
;; Out: A = 0 or the error, carry = set for an error
StartCursor = $FE4EC2

;; Hides the cursor, and gives it the arrow for the screen's mode.
;; Out: A = 0 or the error, carry = set for an error
SetArrow = $FE4F3E

;; InitCursor: gives the cursor the arrow, and shows it.
;; Out: A = 0 or the error, carry = set for an error
InitCursor = $FE4F6B

;; Locks the cursor's memory.
;; Out: CursorData = its address
LockCursorData = $FE4F91

;; Unlocks the cursor's memory.
UnlockCursorData = $FE4FA7

;; Ends the scan line's interrupts, disposes of the cursor's memory, and after ROM 00 gives the program its handler
;; back.
StopCursor = $FE4FB2

;; Makes the cursor's image and mask for the other places of its left pixel in a word.
MakeShiftedCursors = $FE4FE6

;; Makes the mask and the image for a shift.
;; In: X = the offset of the shift's addresses less eight, ShiftBits = twice the bits
;; Out: X = the offset of the next one
MakeShiftedCursor = $FE5019

;; Shifts an image or a mask of the cursor to the right.
;; In: ShiftSource = the address of the image, ShiftTarget = the address for the shifted one
ShiftCursor = $FE504A

;; SetCursor: gives the cursor an image, a mask and a hot spot of the caller's, and makes its shifted copies.
;; Out: A = 0 or the error, carry = set for an error
SetCursor = $FE508E

;; Finds the size of the caller's cursor, with a word more for each line, for the pixels under it.
;; In: 12,s = the address of the cursor's record, a long
;; Out: A = the size
FindCursorSize = $FE515A

;; GetCursorAdr: gives the address of the cursor's record.
;; Out: A = 0, carry = clear
GetCursorAdr = $FE5179

;; ShowCursor: raises the cursor's level by one, up to 0, and draws the cursor at 0. After ROM 00 it ends
;; <ObscureCursor> too.
;; Out: A = 0, carry = clear
ShowCursor = $FE518C

;; HideCursor: lowers the cursor's level by one, and takes the cursor from the screen.
;; Out: A = 0, carry = clear
HideCursor = $FE51B4

;; ObscureCursor: takes the cursor from the screen until it moves.
;; Out: A = 0, carry = clear
ObscureCursor = $FE51D0

;; Takes the cursor from the screen when the drawing will touch it, and has interrupts leave it alone, through
;; <ShieldCursorVector>.
;; Out: ShieldState = what <UnshieldCursor> has to do
ShieldCursor = $FE51EF

;; Draws the cursor again after a drawing that took it from the screen, or during which it moved, through
;; <UnshieldCursorVector>.
UnshieldCursor = $FE525D

;; Moves the cursor to a point at once. This is function $93, which the reference does not have.
;; Out: A = 0, carry = clear
MoveCursor = $FE527C

;; SetIntUse: whether the cursor moves at a scan line's interrupt, so that it does not flicker, or at once.
;; Out: A = 0, carry = clear
SetIntUse = $FE52A9

;; Moves the cursor for an interrupt, from the vector <VECTOR_CURSOR>: at once, or by asking for the interrupt of the
;; scan line at the cursor's place.
;; In: 4,s = the line, a word, 6,s = the column, a word
MoveCursorAtInterrupt = $FE52C0

;; Moves the cursor to the place that <MoveCursorAtInterrupt> keeps, at the interrupt of the scan line.
;; Out: carry = clear, the interrupt is served
ScanLineInterrupt = $FE5316

;; Moves the cursor to the place in <NewLine>. When something is drawn, <UnshieldCursor> draws it.
MoveToNewPlace = $FE5342

;; Ends the request for the interrupt of the line in <NewLine>.
ClearLineInterrupt = $FE537A

;; Draws the cursor, and saves the pixels under it, through `PutCursorVector`, but not in ROM 00.
PutCursor = $FE5393

;; Puts the pixels under the cursor back, through `TakeCursorAwayVector`, but not in ROM 00.
TakeCursorAway = $FE54B6

;; The addresses of the screen's lines in its bank, for <GetAddress> and the cursor.
ScreenLines = $FE553C

;; The table of the addresses of the screen's lines.
SuperHiResLines = $FE553C

;; FrameRgn: draws the frame of a region with the pen, inside of the region.
;; Out: A = 0 or the error, carry = set for an error
FrameRgn = $FE56CC

;; PaintRgn: fills a region with the pen's pattern.
;; Out: A = 0 or the error, carry = set for an error
PaintRgn = $FE56D1

;; EraseRgn: fills a region with the background's pattern.
;; Out: A = 0 or the error, carry = set for an error
EraseRgn = $FE56D6

;; InvertRgn: turns the pixels of a region over.
;; Out: A = 0 or the error, carry = set for an error
InvertRgn = $FE56DB

;; FillRgn: fills a region with a pattern.
;; Out: A = 0 or the error, carry = set for an error
FillRgn = $FE56F1

;; Goes to the standard procedure of regions: the vector or the program's own, whose address goes on the stack under
;; the bank.
;; In: X = the verb
CallRegion = $FE570B

;; Draws a region, through <StdRgnVector>.
;;
;; A bug of Apple's: with a region open, a frame should add its points to it. But the points come from <RegionA>,
;; which has what an earlier call left there, and this region is <RegionC>.
;; Out: A = 0 or the error, carry = set for an error, or with A = 0 when nothing of a rectangle shows
StdRgn = $FE5723

;; Fills a region, through <PaintRegionVector> and the three after it.
;; Out: A = 0 or the error, carry = set for an error
FillOneRegion = $FE5770

;; Draws the frame of a region: a rectangle's like <FrameRectangle>, and else the region without its inner part,
;; through <FrameRegionVector>.
;; Out: A = 0 or the error, carry = set for an error, or with A = 0 when nothing of a rectangle shows
FrameRegion = $FE5777

;; Draws the lines of a shape in a region, clipped by the port's regions.
DrawRegionLines = $FE581A

;; Copies the rectangle of the third region to <DrawTop>.
ReadRegionBounds = $FE5845

;; NewRgn: makes a region, which is empty.
;; Out: A = 0 or the error, carry = set for an error
NewRgn = $FE5859

;; DisposeRgn: disposes of the memory of a region.
;; Out: A = 0 or the error, carry = set for an error
DisposeRgn = $FE5888

;; SetEmptyRgn: makes a region empty.
;; Out: A = 0 or the error, carry = set for an error
SetEmptyRgn = $FE589D

;; Clears the rectangle of the first region.
ClearRegionBounds = $FE58C4

;; SetRectRgn: makes a region a rectangle, from four coordinates.
;; Out: A = 0 or the error, carry = set for an error
SetRectRgn = $FE58D4

;; Makes the first region empty when its rectangle has no line or no column.
CheckRegionBounds = $FE5914

;; RectRgn: makes a region a rectangle.
;; Out: A = 0 or the error, carry = set for an error
RectRgn = $FE5932

;; CopyRgn: copies a region to another.
;; Out: A = 0 or the error, carry = set for an error
CopyRgn = $FE596F

;; EqualRgn: whether two regions are the same.
;; Out: A = 0, carry = clear
EqualRgn = $FE59DC

;; EmptyRgn: whether a region is empty.
;; Out: A = 0, carry = clear
EmptyRgn = $FE5A1B

;; Locks a handle.
;; In: A = its low word, X = its high word
;; Out: A = the low word of the address, X = the high word
LockHandle = $FE5A58

;; Unlocks a handle.
;; In: A = its low word, X = its high word
UnlockHandle = $FE5A6E

;; Locks the first region, and gets its address.
LockRegionA = $FE5A7D

;; Unlocks the first region.
UnlockRegionA = $FE5A93

;; Locks the second region, and gets its address.
LockRegionB = $FE5A9E

;; Unlocks the second region.
UnlockRegionB = $FE5AB4

;; Locks the third region, and gets its address.
LockRegionC = $FE5ABF

;; Unlocks the third region.
UnlockRegionC = $FE5AD5

;; Gives the first region another size, and locks it again.
;; In: A = the size
;; Out: carry = set for an error, A = the size or the error
SizeRegionA = $FE5AE0

;; Gives the second region another size, and locks it again.
;; In: A = the size
;; Out: carry = set for an error, A = the size or the error
SizeRegionB = $FE5AEF

;; Gives the third region another size, and locks it again. Nothing calls it.
;; In: A = the size
;; Out: carry = set for an error, A = the size or the error
SizeRegionC = $FE5AFE

;; Locks the handle at an offset in the direct page.
;; In: X = the offset
;; Out: A = the low word of the address, X = the high word
LockRegion = $FE5B0D

;; Unlocks the handle at an offset in the direct page.
;; In: X = the offset
UnlockRegion = $FE5B28

;; Gives the handle at an offset in the direct page another size, locks it, and writes the size to the first word of
;; the memory.
;; In: A = the size, X = the offset
;; Out: carry = set for an error, A = the low word of the address or the error, X = the high word
SizeRegion = $FE5B3B

;; Makes a handle at an offset in the direct page, locks it, and writes the size to the first word of the memory.
;; In: A = the size, X = the offset
;; Out: carry = set for an error, A = the low word of the address or the error, X = the high word
NewRegionMemory = $FE5B62

;; Locks the port's regions and the memory of the masks, through <LockPortRegionsVector>.
LockPortRegions = $FE5B7E

;; Unlocks the three regions and the memory of the masks, through <UnlockAllRegionsVector>.
UnlockAllRegions = $FE5BC3

.scope UnlockAllRegions

;; Unlocks the port's two regions and the memory, through <UnlockPortRegionsVector>, and in ROM 00 and ROM 01
;; through <UnlockClippingRegionsVector> too.
PortRegions = $FE5BC6

;; Unlocks the clipping region and the memory, through <UnlockClipRegionVector>.
ClipRegion = $FE5BC9

.endscope


;; Unlocks the port's two regions and the memory of the masks, through <UnlockClippingRegionsVector>.
UnlockClippingRegions = $FE5BD1

;; Has the port's clipping region as the first region, and locks it.
LockClipRegion = $FE5BEA

;; Has the port's visible region as the second region, and locks it.
LockVisibleRegion = $FE5BFA

;; Locks the memory of the masks, and finds the places in it: the mask of the pixels, the masks of the three regions,
;; and their scans, through <PlaceScansVector>.
PlaceScans = $FE5C0A

;; Unlocks the memory of the masks.
UnlockMasks = $FE5C5B

;; Starts the scans of the three regions, through <StartThreeScansVector>.
;; In: DrawLeft, DrawRight = the part of the lines
StartThreeScans = $FE5C63

;; Starts the scans of the three regions for a copy from the last line up.
;; In: DrawLeft, DrawRight = the part of the lines
StartThreeScansUp = $FE5CC6

;; Goes to the line in <LineNumber> in the three regions, and makes the mask of the pixels when one of them has
;; changed, through <NextThreeScansVector>.
NextThreeScans = $FE5D29

;; Starts the scans of the port's two regions, through <StartTwoScansVector>.
;; In: DrawLeft, DrawRight = the part of the lines
StartTwoScans = $FE5D67

;; Goes to the line in <LineNumber> in the port's two regions, and makes the mask of the pixels when one of them has
;; changed, through <NextTwoScansVector>.
NextTwoScans = $FE5DAE

;; Starts the scan of the first region, through <StartScanVector>.
;; In: DrawLeft, DrawRight = the part of the lines
StartScan = $FE5DDC

;; Goes to the line in <LineNumber> in the first region, and makes the mask of the pixels when it has changed, through
;; <NextScanVector>.
NextScan = $FE5E07

;; Finds the first and last words of the masks for the part of the lines.
FindMaskWords = $FE5E1D

;; Starts the scan of a region, through <StartRegionScanVector>: clears its mask, and finds its first line.
;; In: ScanRegion = the region's address, Scan = the scan's, ScanMask = the mask's
StartRegionScan = $FE5E39

;; Writes the mask's address and size to the scan.
SetScanMask = $FE5ECB

;; Starts the scan of a region for a copy from the last line up: clears its mask, and finds its last line.
;; In: ScanRegion = the region's address, Scan = the scan's, ScanMask = the mask's
StartRegionScanUp = $FE5EE1

;; Has the scan start with the region's first line.
SetScanPlace = $FE5F65

;; Clears the mask of the scan, for the words of the part.
ClearScanMask = $FE5F7B

;; Finds the words of a span in a mask, and the bits of the first and the last word.
;; In: X = the left edge, A = the column right of it
;; Out: ScanFirst = the first word, ScanLast = the last word, ScanFirstBits = the bits of the first, ScanLastBits =
;;   those of the last
FindSpan = $FE5F8F

;; The bits of a word from a pixel on. The first byte of a word has the pixels to the left.
SpanFirstBits = $FE5FC2

;; The bits of a word up to a pixel.
SpanLastBits = $FE5FE2

;; Goes to the line in <LineNumber> in a region, through <NextRegionLineVector>, and changes the mask for the lines on
;; the way.
;; In: Scan = the scan's address
;; Out: zero = set when the mask stays as it was
NextRegionLine = $FE6002

;; Goes to the line in <LineNumber> in a region with lines, for a copy from the last line up, and changes the mask for
;; the lines on the way. <NextRegionLine> comes here.
;; In: Scan = the scan's address, ScanRegion = the region's
;; Out: zero = set when the mask stays as it was
NextRegionLineUp = $FE6124

;; Gets the part of the line and the place in the region from the scan.
ReadScan = $FE61E7

;; Turns the bits of a rectangle's span over in its mask. Goes on into <InvertSpan>.
InvertRectangleSpan = $FE620B

;; Turns the bits of a span over in the scan's mask.
;; In: ScanFirst = the first word, ScanLast = the last word, ScanFirstBits = the bits of the first, ScanLastBits =
;;   those of the last
InvertSpan = $FE6227

;; Finds the region's line above the one that a scan from the last line up has.
;; In: Scan = the scan's address, ScanRegion = the region's
FindLineAbove = $FE623B

;; Turns the bits of a span over, with the mask's bank as the data bank.
InvertWords = $FE6262

;; Makes the mask of the pixels from the masks of the three regions, through <ExpandThreeMasksVector>: two bits for a
;; pixel of 640 a line, or four for 320.
ExpandThreeMasks = $FE6288

;; Makes the mask of the pixels from the masks of the port's two regions, through <ExpandTwoMasksVector>: two bits for
;; a pixel of 640 a line, or four for 320.
ExpandTwoMasks = $FE62B9

;; Makes the mask of the pixels from the mask of the first region, through <ExpandMaskVector>: two bits for a pixel of
;; 640 a line, or four for 320.
ExpandMask = $FE62E6

;; Writes the pixels of 16 bits of a mask, for 640 pixels a line.
;; In: A = the bits, Y = the offset in the mask
;; Out: Y = the offset of the next word
ExpandWide = $FE630F

;; The same for 320 pixels a line.
;; In: A = the bits, Y = the offset in the mask
;; Out: Y = the offset of the next word
ExpandNarrow = $FE6334

;; The eight pixels of four bits for each byte of a region's mask.
PixelMasks320 = $FE6372

;; The eight pixels of two bits for each byte of a region's mask.
PixelMasks640 = $FE6772

;; PtInRgn: whether a region has a pixel.
;; Out: A = 0, carry = clear
PtInRgn = $FE6972

;; RectInRgn: whether a region and a rectangle share pixels.
;;
;; A bug of Apple's: the end takes the error from X, and the Memory Manager's is in A.
;; Out: A = 0 or the error, carry = set for an error
RectInRgn = $FE69EC

;; The bit of a column in a word: bit 15 for the leftmost one.
ColumnBit = $FE6AB4

;; The rest of <RectInRgn>: looks at the bits of the first line, and at the lines that follow.
FinishRectInRgn = $FE6AD4

;; Whether a region is open.
;; Out: carry = set when it is, PointsHandle = the handle of its points
FindOpenRegion = $FE6B45

;; Adds a point to a list.
;; In: A = the line, X = the column, Y = the offset
;; Out: Y = the next offset
AddPoint = $FE6B69

;; Adds the corners of the rectangle at <ShapeTop> to the open region, through <AddRectToRegionVector>.
;;
;; A bug of Apple's: with an error, the offset of the points is still on the stack, so the return goes wrong.
;; Out: A = the error, carry = set for an error
AddRectToRegion = $FE6B73

;; Adds a line to the open region, through <AddLineToRegionVector>: two points for each place where it goes to another
;; column.
;; In: ShapeTop = the line of the start, ShapeLeft = its column, ShapeBottom = the line of the end, ShapeRight = its
;;   column
;; Out: A = the error, carry = set for an error
AddLineToRegion = $FE6BD5

;; Adds the points of the first region to the open one, through <AddRegionToRegionVector>.
;; In: RegionA = the handle
;; Out: A = the error, carry = set for an error
AddRegionToRegion = $FE6D37

;; Removes the points that a list has twice, or any even number of times, and keeps one of the others, through
;; <DropPairsVector>.
;; In: Points = the list, in order, PointCount = the count
;; Out: PointCount = the new count
DropPairs = $FE6E20

;; Sorts the points by line and column, through <SortPointsVector>. It is a quicksort, which has the parts that wait
;; on the stack.
;; In: Points = the list, PointCount = the count
SortPoints = $FE6ED4

;; Makes the first region from a list of points in order, through <PointsToRegionVector>.
;; In: Points = the list, PointCount = the count, RegionA = the region's handle, RegionAData = its address
;; Out: carry = set for an error
PointsToRegion = $FE6FDB

;; OpenRgn: from now on lines and frames add to a region, and nothing is drawn.
;; Out: A = 0 or the error, carry = set for an error
OpenRgn = $FE70EA

;; CloseRgn: ends the open region, and makes the caller's region from its points.
;; Out: A = 0 or the error, carry = set for an error
CloseRgn = $FE7138

;; Finds the lines of the first region. A rectangle gets its lines in the memory of the spans.
;; Out: LinesA = the address, PlaceA = the offset of the first line
PlaceLinesA = $FE71BE

;; The same for the second region.
;; Out: LinesB = the address, PlaceB = the offset of the first line
PlaceLinesB = $FE721C

;; The columns that both lines of spans have.
SectSpans = $FE7283

;; The columns of the first line that the second one does not have.
SubtractSpans = $FE7289

;; The columns that one of the lines has.
JoinSpans = $FE7290

;; Takes <InsetBy> columns from both ends of each span, or adds them for a negative one.
;;
;; A bug of Apple's in ROM 00 and ROM 01: for a span that now meets the last one, its start becomes the end of the last
;; one, not its end.
InsetSpans = $FE733D

;; The columns that only one of the lines has.
;; In: Source = the first line, SecondPlace = the second one, TargetPlace = the result
ExclusiveOrSpans = $FE73BE

;; Makes a list of points from the first and the second region, or from the first one for <InsetRgn>, through
;; <CombineRegionsVector>.
;; In: X = the columns of an inset, RegionOperation = the operation, PointCount = the size for the list
;; Out: A = the error, carry = set for an error
CombineRegions = $FE7411

;; The routine for the spans of each operation.
RegionOperations = $FE7552

;; The rest of <CombineRegions>: adds the points where the result changes against the line before.
;;
;; A bug of Apple's in ROM 00 and ROM 01: the way out for an error calls code that ends with rtl, which takes a byte of
;; the error for the bank. So an error does not come back.
;; Out: A = the error, carry = set for an error
CombineResult = $FE755C

;; Whether the first region has pixels.
;; Out: negative = set when it has
HasAreaA = $FE75E7

;; Whether the second region has pixels.
;; Out: negative = set when it has
HasAreaB = $FE75FE

;; Finds the rectangle that the rectangles of the first and the second region share.
;; Out: OuterTop, OuterLeft, OuterBottom, OuterRight = the rectangle
SectBounds = $FE7615

;; SectRgn: finds the pixels that two regions share.
;; Out: A = 0 or the error, carry = set for an error
SectRgn = $FE764A

;; UnionRgn: finds the pixels that one of two regions has.
;; Out: A = 0 or the error, carry = set for an error
UnionRgn = $FE7653

;; DiffRgn: finds the pixels of a region that another one does not have.
;; Out: A = 0 or the error, carry = set for an error
DiffRgn = $FE765C

;; XorRgn: finds the pixels that only one of two regions has.
;; Out: A = 0 or the error, carry = set for an error
XorRgn = $FE7665

;; Finds the result of an operation on two regions.
;; In: A = the operation
;; Out: A = 0 or the error, carry = set for an error
OperateOnRegions = $FE766E

;; Unlocks the first and the second region.
UnlockBothRegions = $FE77D2

;; InsetRgn: moves the sides of a region inward, or outward for negative distances.
;; Out: A = 0 or the error, carry = set for an error
InsetRgn = $FE77DF

;; Moves the left and right sides of the first region, and exchanges its lines and columns.
;; In: X = the distance
InsetAndTurn = $FE784D

;; OffsetRgn: moves a region.
;; Out: A = 0, carry = clear
OffsetRgn = $FE791E

;; MapRgn: moves and stretches a region like one rectangle to another.
;; Out: A = 0 or the error, carry = set for an error
MapRgn = $FE799F

;; Gets the two rectangles of the caller.
;; In: 11,s = the address of the rectangle that is mapped to, 15,s = that of the rectangle that is mapped from
ReadMapRectangles = $FE7AAA

;; Finds the sizes of the two rectangles, through `FindMapSizesVector`, but not in ROM 00.
;;
;; A bug of Apple's in ROM 00: <HalfHeight>, <ToWidth> and <HalfWidth> are not in the direct page there but at $0100 to
;; $0105 of the program's data bank.
FindMapSizes = $FE7AED

;; Maps the point in <MapLine> and <MapColumn>.
MapPoint = $FE7B1A

;; Maps a point in memory.
;; In: RegionBData = the address, Y = the offset of the point
MapPointAt = $FE7BD5

;; MapRect: moves and stretches a rectangle like one rectangle to another.
;; Out: A = 0, carry = clear
MapRect = $FE7BEF

;; MapPt: moves a point like one rectangle to another.
;; Out: A = 0, carry = clear
MapPt = $FE7C10

;; CharWidth: gives the width of a character.
;; Out: A = 0, carry = clear
CharWidth = $FE7C2B

;; StringWidth: gives the width of a string with its length.
;; Out: A = 0, carry = clear
StringWidth = $FE7C43

;; TextWidth: gives the width of a count of characters.
;; Out: A = 0, carry = clear
TextWidth = $FE7C69

;; CStringWidth: gives the width of a string that a zero byte ends.
;; Out: A = 0, carry = clear
CStringWidth = $FE7C86

;; Goes to the standard procedure that measures text: the vector or the program's own.
;; In: A = the kind of text
;; Out: MeasuredWidth = the width
CallMeasure = $FE7C9F

;; Measures text, through <StdTxMeasVector>.
;; In: Verb = the kind of text
;; Out: MeasuredWidth = the width
StdTxMeas = $FE7CB7

;; The routine for each kind of text.
MeasureRoutines = $FE7CBE

;; Measures one character.
;; Out: MeasuredWidth = the width
MeasureCharacter = $FE7CC4

;; Measures a text.
;; Out: MeasuredWidth = the width
MeasureCharacters = $FE7CD5

;; DrawChar: draws a character.
;; Out: A = 0, carry = clear
DrawChar = $FE7CED

;; DrawString: draws a string with its length.
;; Out: A = 0, carry = clear
DrawString = $FE7CFE

;; DrawText: draws a count of characters.
;; Out: A = 0, carry = clear
DrawText = $FE7D20

;; DrawCString: draws a string that a zero byte ends.
;; Out: A = 0, carry = clear
DrawCString = $FE7D39

;; Goes to the standard procedure that draws text: the vector or the program's own.
;; In: A = the kind of text
CallText = $FE7D4E

;; Draws text, through <StdTextVector>.
;; In: Verb = the kind of text
StdText = $FE7D66

;; The routine for each kind of text.
TextRoutines = $FE7D74

;; Draws one character, through <DrawOneCharacterVector>.
DrawOneCharacter = $FE7D7A

;; Draws one character with the fast font, when all of it is in the clip and in the image. Otherwise it goes back to
;; <DrawOneCharacter>, which draws it with the text buffer. <DrawTop> and the three after it get the character's box,
;; for the cursor's shield.
;; In: PenLeft = the pen's column
DrawOneFast = $FE7DED

;; Gets the fast font of the port, whose handle has bit 31 set, and goes on as <ReadFastFont>, whose results it
;; has. Far: a jsl calls it.
ReadPortFastFont = $FE7F05

;; Finds the parts of a fast font. Far: a jsl calls it.
;; In: FastWidths = the font's handle
;; Out: FastWidths = the address of the characters' widths, with bit 31 set, FastImages = the addresses of the four
;;   images, FontAscent = the lines above the base line, FontDescent = the lines below it, FontRowBytes = the bytes of
;;   an image's line, FontWidest = the widest character
ReadFastFont = $FE7F12

;; Multiplies the line's number by the size of a line.
;;
;; A bug of Apple's: the bits that <LineFactor> loses as it doubles are lost for X too, and the carry can come back set.
;; So this is right only for products below 65,536.
;; In: LineProduct = the line's number, LineFactor = the bytes of a line
;; Out: A = the product's low word, X = its high word
MultiplyLine = $FE7F7B

;; The bits of a character's first word for a start at each of the four pixels.
FastFirstMasks = $FE7F9A

;; The bits of its last word, for the count of its pixels in there.
FastLastMasks = $FE7FA2

;; Copies the image of a character to the screen, or with the mode foreCopy hands on to <DrawBlackImage>. A character
;; of one, two or three words has its own routine.
;;
;; A character without a width at the start of a byte would go wrong here: the first entry of <AlignedRoutines> is the
;; end of its caller, which takes a byte of the return address for the data bank. The font has no such character.
;; In: FastTarget = the address in the image, FastSource = the address in the font, FastShift = the pixels before the
;;   character in its first byte, FastWidth = its pixels, FastFirstBits = the mask of the first word if <FastShift>
;;   isn't 0, FastLastBits = the one of the last word
DrawFastImage = $FE7FB2

;; The routine of <DrawFastImage> for each count of words.
AlignedRoutines = $FE7FE0

;; Copies the image of a character that doesn't start with a word, for <DrawFastImage>. The mask is kept for the next
;; character.
DrawShiftedImage = $FE7FE8

;; The routine of <DrawShiftedImage> for each count of words.
ShiftedRoutines = $FE8004

;; Copies the lines of a character of four words or more, for <DrawFastImage>.
;;
;; Nothing gets here: a character is 12 pixels wide at most, which is two words with any shift. Without a shift it
;; would use the first word's mask of the last character that had one.
;; In: A = the count of the words
CopyManyWords = $FE800C

;; Copies the lines of a character that is one word wide and starts with the word.
CopyOneWord = $FE8050

;; Copies the lines of a character that is two words wide and starts with a word.
CopyTwoWords = $FE8078

;; Copies the lines of a character that is three words wide and starts with a word. No character is that wide.
CopyThreeWords = $FE80A7

;; Copies the lines of a character that is within one word.
ShiftOneWord = $FE80DD

;; Copies the lines of a character that is within two words, and doesn't start with the first pixel.
ShiftTwoWords = $FE80E6

;; Copies the lines of a character that is within three words, and doesn't start with the first pixel. No character is
;; that wide.
ShiftThreeWords = $FE811B

;; Makes the next bank the data bank, for the image's lines after a bank's end.
;; Out: carry = clear
NextTargetBank = $FE8157

;; Draws the black pixels of a character, for the mode foreCopy. The others stay. It takes what <DrawFastImage>
;; does, with the image's bank as the data bank, and the caller's on the stack.
DrawBlackImage = $FE815E

;; Draws a text, through <DrawCharactersVector>. Characters left of the clip only move the pen, and the text buffer
;; has those up to the clip's right edge.
DrawCharacters = $FE81E1

;; Draws a text with the fast font, as far as its characters are in the clip and in the image. <DrawCharacters> draws
;; the rest with the text buffer.
;; In: PenLeft = the pen's column, Character = the first character
DrawCharactersFast = $FE82B3

;; Finds how far a character may reach over the clip: the most that the font has, and the port's extra widths, through
;; <FindTextReachVector>.
;; Out: TextReach = the reach, and one more
FindTextReach = $FE8390

;; CharBounds: finds the rectangle around a character, as it would be drawn at the pen.
;; Out: A = 0, carry = clear
CharBounds = $FE83B9

;; StringBounds: finds the rectangle around a string with its length.
;; Out: A = 0, carry = clear
StringBounds = $FE83D2

;; TextBounds: finds the rectangle around a count of characters.
;; Out: A = 0, carry = clear
TextBounds = $FE83FC

;; CStringBounds: finds the rectangle around a string that a zero byte ends.
;; Out: A = 0, carry = clear
CStringBounds = $FE841D

;; Goes to the standard procedure that finds the bounds of text: the vector or the program's own.
;; In: A = the kind of text
CallTextBounds = $FE843A

;; Finds the bounds of text, through <StdTxBndsVector>.
;; In: Verb = the kind of text, Result = the rectangle's address
StdTxBnds = $FE8452

;; The routine for each kind of text.
BoundsRoutines = $FE8459

;; Finds the bounds of one character: its image, and what the pen moves, through <OneCharacterBoundsVector>.
OneCharacterBounds = $FE845F

;; Finds the bounds of a text, through <CharactersBoundsVector>.
CharactersBounds = $FE84D8

;; GetFontInfo: gives the lines above and below the base line, the widest character, and the lines between two lines
;; of text.
;; Out: A = 0, carry = clear
GetFontInfo = $FE8577

;; Writes the four words of <GetFontInfo>, through <ReadFontInfoVector>.
;; In: Work2 = the address
ReadFontInfo = $FE8589

;; GetFGSize: gives the size of the font's record for <GetFontGlobals>.
;; Out: A = 0, carry = clear
GetFGSize = $FE85AD

;; Gives the size of the record, through <FontGlobalsSizeVector>.
;; Out: A = the size
FontGlobalsSize = $FE85B9

;; Gets the address of a handle.
;; In: A = the low word of the handle, X = the high word
;; Out: A = the low word of the address, X = the high word
ReadHandle = $FE85BD

;; GetROMFont: describes the font in the ROM.
;; Out: A = 0, carry = clear
GetROMFont = $FE85CA

;; Writes the description of the ROM's font.
;; In: Result = the address
DescribeRomFont = $FE85DF

;; The name of the ROM's font, with its length.
RomFontName = $FE861D

;; Finds the font of the port. For a fast font it is the one that has the text it can't draw.
;; Out: FontHead = the font's address
FindFontHead = $FE8625

;; GetFontLore: gives as much of the record of <GetFontGlobals> as the caller has room for.
;; Out: A = 0, carry = clear
GetFontLore = $FE8664

;; Writes the font's family, style, size, version, widest character and reach, and in ROM 03 the high word of the
;; offset to its widths.
;; In: Result = the address, Work2 = the bytes to write
;; Out: Work2 = the bytes that are written
ReadFontLore = $FE867F

;; InflateTextBuffer: makes the text buffer larger when a font needs it. An error is lost.
;; Out: A = 0, carry = clear
InflateTextBuffer = $FE872C

;; Makes the text buffer larger when it has not enough lines or words.
;; In: NewBufferLines = the lines, NewBufferForced = the widest character
GrowTextBuffer = $FE8741

;; GetFontGlobals: gives the font's family, style, size, version, widest character and reach, and in ROM
;; 03 the high word of the offset to its widths.
;; Out: A = 0, carry = clear
GetFontGlobals = $FE879D

;; Finds the character's offset and width, with the text's style and the port's extra widths, through
;; <FindCharacterVector>.
;; In: Character = the character
;; Out: A = the offset in the high byte and the width in the low byte, Y = the character's offset in the tables. For a
;;   fast font in ROM 03, A = the width, Y = the character
FindCharacter = $FE87B6

;; Finds the character's entry in the font's table, or the one of the missing character, through
;; <CharacterEntryVector>.
;; In: A = the character
;; Out: A = the entry, Y = its offset
CharacterEntry = $FE8811

;; Gives the character the width that the port's font flags ask for, through <StyleWidthVector>.
;; In: A = the entry
;; Out: A = the entry with that width
StyleWidth = $FE882F

;; Adds the width for bold text, and the port's extra widths, through <AddExtraWidthVector>.
;; In: A = the entry
;; Out: A = the entry with the new width
AddExtraWidth = $FE884C

;; Gets the next character of the text, through <NextCharacterVector>.
;; Out: carry = set at the end, Character = the character
NextCharacter = $FE886D

;; Moves the pen over the rest of the text, through <SkipCharactersVector>.
SkipCharacters = $FE889C

;; Finds the part of the port that text may change, through <ClipTextVector>.
;; Out: carry = set when there is none, or when the pen is hidden, overflow = set in ROM 03 for text that a fast
;;   font can draw: plain black text on white with 640 pixels a line, and a clip that is a rectangle
ClipText = $FE88AF

;; Cuts the part to what the text buffer has, through <ClipTextBufferVector>.
;; Out: carry = set when nothing shows
ClipTextBuffer = $FE8911

;; Finds the addresses of the first lines in the image and in the text buffer, and the first word and the count of
;; words of a line, through <PlaceTextBufferVector>.
PlaceTextBuffer = $FE8962

;; Gets all that text needs of the port's font, through <ReadFontVector>. In ROM 03, A is $FFFF for a caller that can
;; draw with a fast font, and 0 for one that needs the font itself.
ReadFont = $FE89EE

;; Gets the text buffer, and finds its place so that the pen has the same place in a word, through
;; <StartTextBufferVector>.
StartTextBuffer = $FE8BFB

;; Makes the handle of the text buffer, through <NewTextBufferVector>.
;; Out: A = 0 or the error, carry = set for an error
NewTextBuffer = $FE8C44

;; Clears the words from <InkLeft> to <InkRight> in the text buffer, through <ClearTextBufferVector>.
;; In: InkLeft = the first word, InkRight = the last word
ClearTextBuffer = $FE8C72

;; Clears what the last text has left in the text buffer, through <ClearUsedTextVector>.
ClearUsedText = $FE8CBB

;; Makes the text bold and underlined, through <StyleTextVector>.
StyleText = $FE8CD6

;; Finds the bounds of bold and underlined text, through <StyleBoundsVector>.
StyleBounds = $FE8CDA

;; Makes the text bold: turns on the pixel right of each pixel, through <EmboldenTextVector>. A bug of Apple's in ROM
;; 00: in a line of more than one word, the pixel right of the last one is lost when it is in the next word.
EmboldenText = $FE8CF8

;; Underlines the text on the second line below the base line, through <UnderlineTextVector>. The line stays away from
;; the pixels that reach below it.
UnderlineText = $FE8D9D

;; Adds the image of a character to the text buffer, and moves the place, through <AddCharacterVector>.
;; In: Character = the character
AddCharacter = $FE8EE9

;; Gives the text buffer the size for characters of <NewBufferWidth> and <NewBufferLines>, through
;; <SizeTextBufferVector>.
;; Out: A = 0 or the error, carry = set for an error
SizeTextBuffer = $FE904A

;; Gives the text buffer lines and words, through <SetTextBufferVector>.
;; Out: A = 0 or the error, carry = set for an error
SetTextBuffer = $FE90CC

;; Draws the text buffer to the image, through <DrawTextBufferVector>. The modes from 4 on change only the pixels of
;; the characters, and skip words without any unless the text is inverted.
DrawTextBuffer = $FE911D

;; The jumps of <ChooseTextSlab>: eight modes for 640 pixels a line, and eight for 320.
TextSlabJumps = $FE92A0

;; Sets the first of <QuickDrawVectors> for the mode of the text, through <ChooseTextSlabVector>.
;; In: A = the mode
ChooseTextSlab = $FE92E0

;; Copies the text's color and the background's. For 320 pixels a line: eight pixels, two words of the image.
;; In: A = the eight bits of the text buffer
TextCopy320 = $FE9312

;; Copies the text's color and the background's. For 640 pixels a line: eight pixels, a word of the image.
;; In: A = the eight bits of the text buffer
TextCopy640 = $FE936B

;; Turns on the bits of the text's color and the background's (OR). For 320 pixels a line: eight pixels, two words of
;; the image.
;; In: A = the eight bits of the text buffer
TextOr320 = $FE939B

;; Turns on the bits of the text's color and the background's (OR). For 640 pixels a line: eight pixels, a word of the
;; image.
;; In: A = the eight bits of the text buffer
TextOr640 = $FE93DA

;; Turns the image over with the bits of the text's color and the background's (exclusive OR). For 320 pixels a line:
;; eight pixels, two words of the image.
;; In: A = the eight bits of the text buffer
TextExclusiveOr320 = $FE93FD

;; Turns the image over with the bits of the text's color and the background's (exclusive OR). For 640 pixels a line:
;; eight pixels, a word of the image.
;; In: A = the eight bits of the text buffer
TextExclusiveOr640 = $FE943C

;; Turns off the bits of the text's color and the background's (bit clear). For 320 pixels a line: eight pixels, two
;; words of the image.
;; In: A = the eight bits of the text buffer
TextBitClear320 = $FE945F

;; Turns off the bits of the text's color and the background's (bit clear). For 640 pixels a line: eight pixels, a
;; word of the image.
;; In: A = the eight bits of the text buffer
TextBitClear640 = $FE94A4

;; Copies the text's color to the pixels of the characters. For 320 pixels a line: eight pixels, two words of the
;; image.
;; In: A = the eight bits of the text buffer
TextForeCopy320 = $FE94CA

;; Copies the text's color to the pixels of the characters. For 640 pixels a line: eight pixels, a word of the image.
;; In: A = the eight bits of the text buffer
TextForeCopy640 = $FE9511

;; Turns on the bits of the text's color in the pixels of the characters (OR). For 320 pixels a line: eight pixels,
;; two words of the image.
;; In: A = the eight bits of the text buffer
TextForeOr320 = $FE9538

;; Turns on the bits of the text's color in the pixels of the characters (OR). For 640 pixels a line: eight pixels, a
;; word of the image.
;; In: A = the eight bits of the text buffer
TextForeOr640 = $FE9562

;; Turns the image over with the text's color in the pixels of the characters (exclusive OR). For 320 pixels a line:
;; eight pixels, two words of the image.
;; In: A = the eight bits of the text buffer
TextForeExclusiveOr320 = $FE957A

;; Turns the image over with the text's color in the pixels of the characters (exclusive OR). For 640 pixels a line:
;; eight pixels, a word of the image.
;; In: A = the eight bits of the text buffer
TextForeExclusiveOr640 = $FE95A4

;; Turns off the bits of the text's color in the pixels of the characters (bit clear). For 320 pixels a line: eight
;; pixels, two words of the image.
;; In: A = the eight bits of the text buffer
TextForeBitClear320 = $FE95BC

;; Turns off the bits of the text's color in the pixels of the characters (bit clear). For 640 pixels a line: eight
;; pixels, a word of the image.
;; In: A = the eight bits of the text buffer
TextForeBitClear640 = $FE95EC

;; FrameOval: draws the frame of an oval with the pen, inside of its rectangle.
;; Out: A = 0 or the error, carry = set for an error
FrameOval = $FE9607

;; PaintOval: fills an oval with the pen's pattern.
;; Out: A = 0 or the error, carry = set for an error
PaintOval = $FE9629

;; EraseOval: fills an oval with the background's pattern.
;; Out: A = 0 or the error, carry = set for an error
EraseOval = $FE963D

;; InvertOval: turns the pixels of an oval over.
;; Out: A = 0 or the error, carry = set for an error
InvertOval = $FE9651

;; FillOval: fills an oval with a pattern.
;; Out: A = 0 or the error, carry = set for an error
FillOval = $FE9665

;; Goes to the standard procedure of ovals: the vector or the program's own.
;; In: X = the verb
CallOval = $FE9685

;; Draws an arc, through <StdArcVector>.
;; In: Verb = the verb
;; Out: A = 0 or the error, carry = set for an error
StdArc = $FE96B5

;; Draws an oval, through <StdOvalVector>.
;; In: Verb = the verb
;; Out: A = 0 or the error, carry = set for an error
StdOval = $FE96BA

;; Draws a rounded rectangle, through <StdRRectVector>. Goes on into <DrawArcShape>.
;; In: Verb = the verb
;; Out: A = 0 or the error, carry = set for an error
StdRRect = $FE96BF

;; Draws an oval, a rounded rectangle or an arc, through <DrawArcShapeVector>.
;; In: A = the kind of shape, Verb = the verb
;; Out: A = 0 or the error, carry = set for an error
DrawArcShape = $FE96C2

;; FrameRRect: draws the frame of a rounded rectangle with the pen, inside of its rectangle.
;; Out: A = 0 or the error, carry = set for an error
FrameRRect = $FE96EC

;; PaintRRect: fills a rounded rectangle with the pen's pattern.
;; Out: A = 0 or the error, carry = set for an error
PaintRRect = $FE9716

;; EraseRRect: fills a rounded rectangle with the background's pattern.
;; Out: A = 0 or the error, carry = set for an error
EraseRRect = $FE9735

;; InvertRRect: turns the pixels of a rounded rectangle over.
;; Out: A = 0 or the error, carry = set for an error
InvertRRect = $FE9754

;; FillRRect: fills a rounded rectangle with a pattern.
;; Out: A = 0 or the error, carry = set for an error
FillRRect = $FE9773

;; Goes to the standard procedure of rounded rectangles: the vector or the program's own.
;; In: X = the verb
CallRoundRectangle = $FE979E

;; FrameArc: draws the frame of a part of an oval, like a piece of pie, with the pen, inside of its rectangle.
;; Out: A = 0 or the error, carry = set for an error
FrameArc = $FE97BD

;; PaintArc: fills a part of an oval, like a piece of pie, with the pen's pattern.
;; Out: A = 0 or the error, carry = set for an error
PaintArc = $FE97DC

;; EraseArc: fills a part of an oval, like a piece of pie, with the background's pattern.
;; Out: A = 0 or the error, carry = set for an error
EraseArc = $FE97FB

;; InvertArc: turns the pixels of a part of an oval, like a piece of pie, over.
;; Out: A = 0 or the error, carry = set for an error
InvertArc = $FE981A

;; FillArc: fills a part of an oval, like a piece of pie, with a pattern.
;; Out: A = 0 or the error, carry = set for an error
FillArc = $FE9839

;; Goes to the standard procedure of arcs: the vector or the program's own.
;; In: X = the verb
CallArc = $FE9861

;; Copies the caller's rectangle to <ShapeTop> and to the oval's record.
ReadShape = $FE988A

;; Copies the size of the corners to the oval's record.
ReadCorners = $FE98A8

;; Gets the angles of an arc.
ReadAngles = $FE98B4

;; Finds the angle of a line, through <SlopeToAngleVector>. Nothing in the ROM calls it.
;; In: SlopeToAngle::Slope = the columns for one line up, a fixed-point number
;; Out: SlopeToAngle::Angle = the angle in degrees
SlopeToAngle = $FE98BD

;; Finds the slope of a line, through <AngleToSlopeVector>.
;; In: SlopeToAngle::Angle = the angle in degrees
;; Out: SlopeToAngle::Tangent = the columns for one line down, a fixed-point number
AngleToSlope = $FE9906

;; Finds the tangent of an angle from 0 to 90 degrees.
;; In: SlopeToAngle::Angle = the angle
;; Out: SlopeToAngle::Tangent = the tangent, a fixed-point number
FindTangent = $FE994C

;; The whole part of the tangent for 60 to 89 degrees.
TangentWholes = $FE9983

;; The fraction of the tangent for 0 to 90 degrees.
TangentFractions = $FE99A1

;; Prepares an oval, or a rectangle with round corners, for <StepOval>, through <StartOvalVector>.
;; In: X = the offset of the oval in the work area, with its rectangle and the size of its corners
StartOval = $FE9A57

;; Goes to the next line of an oval: moves both ends until the square of the width fits, through <StepOvalVector>.
;; In: X = the offset of the oval in the work area, LineNumber = the line
StepOval = $FE9B21

;; Draws the frame of an arc's shape, unless the pen has no size.
FrameArcShape = $FE9C07

;; Gets the size of the pen, or returns to the caller's caller when it is empty.
;; Out: ReadPenSize::PenAcross = the width, ReadPenSize::PenDown = the height
ReadPenSize = $FE9C0D

;; Draws an oval, a rounded rectangle or an arc line by line, through <FillArcShapeVector>.
FillArcShape = $FE9C25

;; Brings an angle to the range from 0 to 359.
;; In: A = the angle, negative = its sign
;; Out: A = the angle
ToFullTurn = $FE9FFD

;; Exchanges the two edges of an arc for the lower half.
SwapEdges = $FEA010

;; Draws the part of a line that shows, from <ShapeLeft> to <ShapeRight>.
DrawSpan = $FEA039

;; Adds the points of an oval to the open region, through <AddOvalToRegionVector>.
;; Out: carry = set for an error
AddOvalToRegion = $FEA064

;; Adds a point on this line, or returns to the caller's caller for an error.
;; In: A = the column
;; Out: X = the offset of the oval in the work area
AddOvalPoint = $FEA0FF

;; FramePoly: draws the lines of a polygon with the pen.
;; Out: A = 0 or the error, carry = set for an error
FramePoly = $FEA144

;; PaintPoly: fills a polygon with the pen's pattern.
;; Out: A = 0 or the error, carry = set for an error
PaintPoly = $FEA149

;; ErasePoly: fills a polygon with the background's pattern.
;; Out: A = 0 or the error, carry = set for an error
ErasePoly = $FEA14E

;; InvertPoly: turns the pixels of a polygon over.
;; Out: A = 0 or the error, carry = set for an error
InvertPoly = $FEA153

;; FillPoly: fills a polygon with a pattern.
;; Out: A = 0 or the error, carry = set for an error
FillPoly = $FEA169

;; Goes to the standard procedure of polygons: the vector or the program's own.
;; In: X = the verb
CallPolygon = $FEA183

;; Draws a polygon, through <StdPolyVector>. For the frame, ROM 00 has the bug of <FramePolygon>.
;; In: Verb = the verb, RegionA = the polygon's handle
;; Out: A = 0 or the error, carry = set for an error
StdPoly = $FEA19B

;; The routine of each verb but the frame's.
PolygonRoutines = $FEA1AF

;; Draws the lines of a polygon. In ROM 01 their errors are lost. A bug of Apple's in ROM 00: without an error A is the
;; low word of the polygon's handle, which <FramePoly> gives as an error.
;;
;; A bug of Apple's in ROM 03: it has lost its return, so it goes on into <PaintPolygon>, and the polygon is painted
;; too.
;; Out: A = 0, carry = clear, in ROM 01. In ROM 00 A = the error or the handle's low word, or 0 for a hidden pen
FramePolygon = $FEA1B7

;; Paints a polygon as a region.
;; Out: A = 0 or the error, carry = set for an error
PaintPolygon = $FEA1BE

;; Erases a polygon as a region.
;; Out: A = 0 or the error, carry = set for an error
ErasePolygon = $FEA1D4

;; Inverts a polygon as a region.
;; Out: A = 0 or the error, carry = set for an error
InvertPolygon = $FEA1EA

;; Fills a polygon as a region.
;; Out: A = 0 or the error, carry = set for an error
FillPolygon = $FEA200

;; Returns to the caller's caller when the pen is hidden, as <ReturnIfPenHidden> does, but it doesn't set
;; <PORT_PEN_SHOWN>.
ReturnIfPenIsHidden = $FEA216

;; Gives the port the pen's level and the open region that <SaveOpenRegion> has put on the stack.
;; In: A = 0 or the error
;; Out: A = 0 or the error, carry = set for an error
RestoreOpenRegion = $FEA224

;; Puts the port's open region and the pen's level on the stack, below the return address, and leaves the port without
;; a region and with a pen that draws.
SaveOpenRegion = $FEA23B

;; Makes a region from the lines of a polygon.
;;
;; A bug of Apple's in ROM 00 and ROM 01: without the memory for the region, the space for its handle stays on the stack
;; and the return goes wrong.
;; Out: RegionC = the region's handle, carry = set for an error, A = the error
MakePolygonRegion = $FEA25D

;; Disposes of the region of a polygon.
DisposePolygonRegion = $FEA2B9

;; Draws the lines of a polygon, and the one from its last to its first point.
;;
;; A bug of Apple's in ROM 00 and ROM 01: a polygon without points gives a set carry, and the end takes A from the
;; stack. So for that and for an error of the last line A is the low word of the handle. ROM 03 gives no error for
;; either.
;; In: A = the low word of the handle, X = the high word
;; Out: carry = set for an error, A = the error of a line but the last. In ROM 03 A = 0, carry = clear otherwise
DrawPolygonLines = $FEA2C5

;; OpenPoly: makes a polygon, to which lines add from now on, and nothing is drawn.
;; Out: A = 0 or the error, carry = set for an error
OpenPoly = $FEA350

;; ClosePoly: ends the open polygon, and finds its rectangle.
;; Out: A = 0 or the error, carry = set for an error
ClosePoly = $FEA3B1

;; KillPoly: disposes of a polygon.
;; Out: A = 0 or the error, carry = set for an error
KillPoly = $FEA45D

;; OffsetPoly: moves a polygon.
;; Out: A = 0, carry = clear
OffsetPoly = $FEA46F

;; MapPoly: moves and stretches a polygon like one rectangle to another.
;; Out: A = 0, carry = clear
MapPoly = $FEA49D

;; Adds a line to the open polygon, if there is one, through <AddToPolygonVector>.
;; In: ShapeTop = the line of the start, ShapeLeft = its column, ShapeBottom = the line of the end, ShapeRight = its
;;   column
;; Out: A = 0 or the error, carry = set for an error
AddToPolygon = $FEA4D0

;; The functions of the Miscellaneous Tools: the count of entries with this one, and each function's address less one.
MiscellaneousFunctions = $FEA5BD

;; MTBootInit: starts with no heartbeat tasks, the tick counter at 0, no mouse and a table of IDs: with one, the
;; Miscellaneous Tools' own, in ROM 01, and with none in ROM 00 and ROM 03. Without the memory for the table the machine
;; stops. A bug of Apple's: the parameters for <SysFailMgr> are the wrong way about, so the error is 0 and the message's
;; address $000025.
;; Out: A = 0, carry = clear
MTBootInit = $FEA699

;; The byte after <MiscellaneousFunctions>.
MiscellaneousFunctionsEnd = $FEA699

;; MTStartUp: does nothing. MTShutDown and functions 7 and 8 do the same.
;; Out: A = 0, carry = clear
MTStartUp = $FEA6E7

;; MTReset: drops the heartbeat tasks and the mouse. The tick counter and the IDs stay.
;; Out: A = 0, carry = clear
MTReset = $FEA6EA

;; MTVersion: puts the version in the caller's result: 1.0 in ROM 00, 2.0 in ROM 01, and 3.0 in ROM 03.
;; Out: A = 0, carry = clear
MTVersion = $FEA705

;; MTStatus: puts "true" in the caller's result.
;; Out: A = 0, carry = clear
MTStatus = $FEA70D

;; Gets the address of the table of IDs, from its handle.
;; Out: X = the address, Y = its bank, B = its bank
FindIdTable = $FEA715

;; Gets the size of the table of IDs.
;; Out: A = the size, X = its high word
GetIdTableSize = $FEA72F

;; Sets the size of the table of IDs.
;; In: A = the size, below 64K
;; Out: carry = set for an error, A = the error
SetIdTableSize = $FEA745

;; WriteBRam: writes the whole of the battery-powered memory from 256 bytes of a program's.
;; Out: A = 0, carry = clear
;; Entry:
;;   Failed = ends a function that gets D off the stack, with <ERROR_CLOCK_FAILED>
WriteBRam = $FEA75B

.scope WriteBRam continued

;; The memory was bad. All its settings have their standard values now.
Failed = $FEA779

.endscope


;; ReadBRam: reads the whole of the battery-powered memory into 256 bytes of a program's. In ROM 03 they come from the
;; copy in memory, without an error.
;; Out: A = 0 or the error, carry = set for an error
ReadBRam = $FEA77F

;; WriteBParam: writes a byte of the battery-powered memory. It reads the whole memory first, and writes the whole
;; memory. An error of the read is lost, and the write has none. In ROM 00 the return goes wrong after an error of the
;; read.
;; Out: A = 0, carry = clear
WriteBParam = $FEA797

;; ReadBParam: reads a byte of the battery-powered memory. In ROM 03 it comes from the copy in memory, without
;; an error.
;; Out: A = 0 or the error, carry = set for an error
ReadBParam = $FEA7B8

;; The place in the battery-powered memory of each number that a program gives. ROM 03's Control Panel has some of its
;; settings elsewhere. The numbers $21 and $58 have the same place, and no number has the place $21.
ParameterPlaces = $FEA7D2

;; ReadTimeHex: reads the time into the 8 bytes of the caller's result. Days and months count from 0, the weekday from
;; 1 for Sunday, and the year from 1900.
;;
;; The month comes from the day of the year by a division: from March on, a month starts about 30.6 days after the one
;; before it. 3919/128 is 30.6.
;; Out: A = 0 or the error, carry = set for an error
;; Uses: TimeWork
ReadTimeHex = $FEA8D2

;; Calls <LongDivide>, which wants the return addresses that the dispatcher leaves.
CallLongDivide = $FEAA7A

;; Calls <UDivide> in the same way.
CallUDivide = $FEAA7F

;; WriteTimeHex: sets the clock. The day has to be one of its month, but the code does not check the month, the hour,
;; the minute or the second.
;; Out: A = 0 or the error, carry = set for an error
;; Uses: TimeWork
WriteTimeHex = $FEAA84

;; Calls <Multiply>, which wants the return addresses that the dispatcher leaves.
CallMultiply = $FEAC31

;; The days of the months, and after them those of February in a leap year.
MonthLengths = $FEAC36

;; ReadAsciiTime: writes the date and the time as 20 characters with their high bit set, in the order and with the
;; hours that the Control Panel has. "12/31/86 11:59:59 PM" has all of them.
;; Out: A = 0 or the error, carry = set for an error
ReadAsciiTime = $FEAC43

;; Calls <ReadTimeHex>, which wants the return addresses that the dispatcher leaves.
CallReadTimeHex = $FEAD47

;; Makes the last two decimal digits of a number.
;; In: A = the number, a byte
;; Out: A = the digits' characters with their high bit set, the first in the low byte
;; Keeps: X, Y
GetTwoDigits = $FEAD4C

;; SetVector: sets one of the vectors in bank $E1, a jump each. ROM 03 does not look whether there is such a vector.
;; Out: A = 0 or the error, carry = set for an error
SetVector = $FEAD77

;; GetVector: gives the address in one of the vectors in bank $E1. ROM 03 does not look whether there is such a vector.
;; Out: A = 0 or the error, carry = set for an error
GetVector = $FEAD9D

;; SetHeartBeat: adds a task at the end of the heartbeat's list, and has <HeartBeatInterrupt> handle vertical
;; blanking. The call does not turn the interrupt on.
;;
;; A task starts with the address of the next, a count of ticks and <HEARTBEAT_SIGNATURE>, and its code follows.
;; Out: A = 0 or the error, carry = set for an error
SetHeartBeat = $FEADC0

;; DelHeartBeat: takes a task out of the heartbeat's list.
;; Out: A = 0 or the error, carry = set for an error
DelHeartBeat = $FEAEA0

;; ClrHeartBeat: takes all tasks out of the heartbeat's list.
;; Out: A = 0, carry = clear
ClrHeartBeat = $FEAF60

;; Turns the interrupt of vertical blanking off, when the heartbeat's list is empty, <HeartBeatInterrupt> is still the
;; interrupt's handler, and the mouse's mode doesn't ask for it.
StopBlanking = $FEAF71

;; Handles vertical blanking for the heartbeat: counts a tick, and takes 1 off the count of each task whose count is
;; not 0 yet. A task whose count gets to 0 runs, and sets its count again if it wants to go on.
;; Out: carry = clear
HeartBeatInterrupt = $FEAFAC

;; SysFailMgr: stops the machine, with an error's number and a message, or the firmware's own message for the address
;; 0. It goes to <SystemDeathVector> and never returns.
;;
;; A bug of Apple's in ROM 00 and ROM 01: the test looks at the low word of the message's address twice, so a message at
;; the start of a bank counts as none.
SysFailMgr = $FEB03C

;; GetAddr: gives the address of one of the firmware's variables.
;; Out: A = 0 or the error, carry = set for an error
GetAddr = $FEB04B

;; The addresses that <GetAddr> gives.
FirmwareAddresses = $FEB06A

;; Makes $E1 the data bank.
UseBankE1 = $FEB0A6

;; ReadMouse: reads the mouse's position, status and mode into the caller's results. While the Event Manager's journal
;; runs, its driver sees them, or gives its own.
;; Out: A = 0, carry = clear
ReadMouse = $FEB0AC

;; ReadMouse2: reads the mouse as <ReadMouse> does, but without the journal. It adds the movement to the position
;; within the limits, and keeps the buttons' state.
;;
;; The mouse gives two bytes, X's movement and Y's in 7 bits with a sign. Bit 7 is clear while a button is down:
;; button 1 in the first, button 0 in the second. Without new data it uses no movement and the buttons as they were.
;; Out: A = 0, carry = clear
;; Entry:
;;   ReadIt = the same with the processor's status and the data bank pushed already, and interrupts off
ReadMouse2 = $FEB0F9

.scope ReadMouse2 continued

;; Has the mouse new data?
ReadIt = $FEB0FF

.endscope


;; Reads the mouse's two bytes, if there are new ones.
;; Out: carry = clear when X has the first byte and Y the second, and set when there are none
ReadMouseData = $FEB1E1

;; Keeps the new X position within its limits.
;;
;; When X's position overflows with a positive low limit and a negative high one, it goes on with the signs of Y's
;; limits.
;; In: A = the position's high byte, overflow = set when the movement overflowed, ToolMouseOldHigh = the high byte
;;   before the movement
;; Entry:
;;   Vertical = does so for the Y position
LimitMouse = $FEB1FD

.scope LimitMouse

;; Gets Y's position and limits.
Vertical = $FEB212

.endscope


;; InitMouse: puts the mouse at 0, with the limits 0 to 1023 for both axes. It takes the built-in mouse, whatever slot
;; the caller asks for.
;; Out: A = 0, carry = clear
InitMouse = $FEB2B6

;; SetMouse: sets the mouse's mode, and turns the mouse's interrupt on or off for it. The one of vertical blanking is
;; only turned on.
;; Out: A = 0, carry = clear, but A = 3 and carry = set for a mode above 15
SetMouse = $FEB2ED

;; HomeMouse: moves the mouse to its low limits.
;;
;; A bug of Apple's: the two bytes of each limit change places, so that a limit of 1 moves the mouse to 256.
;; Out: A = 0, carry = clear
HomeMouse = $FEB33E

;; ClearMouse: moves the mouse to 0 and clears its status.
;; Out: A = 0, carry = clear
ClearMouse = $FEB368

;; ClampMouse: sets the mouse's limits, and reads the mouse, so that its position is within them.
;; Out: A = 0, carry = clear
ClampMouse = $FEB389

;; GetMouseClamp: puts the mouse's limits in the caller's results.
;; Out: A = 0, carry = clear
GetMouseClamp = $FEB3C3

;; PosMouse: moves the mouse to a place. It doesn't look at the limits.
;; Out: A = 0, carry = clear
PosMouse = $FEB3E2

;; ServeMouse: puts the mouse's status in the caller's result, with the interrupts that there are. The code also sets
;; the carry when there is none, but <Return0> clears it.
;; Out: A = 0, carry = clear
ServeMouse = $FEB408

;; GetAbsClamp: puts the limits of an absolute device in the caller's results.
;; Out: A = 0, carry = clear
GetAbsClamp = $FEB44D

;; SetAbsClamp: sets the limits of an absolute device.
;; Out: A = 0, carry = clear
SetAbsClamp = $FEB468

;; The function $2D, which Apple's books don't have: keeps the signs of the mouse's limits, after something else has
;; set those.
;; Out: A = 0, carry = clear
SignMouseLimits = $FEB483

;; Keeps the signs of both axes' limits, and puts the limits in order.
;;
;; Limits of the same sign in the wrong order change places, but for a positive low one from $80 to $FF: that becomes
;; the negative number of 8 bits.
;; In: B = $E1
KeepLimitSigns = $FEB493

;; Puts an axis's limits in order, once the low one is above the high one as numbers without a sign. It leaves limits
;; around 0 as they are.
;; In: X = 0 for X, 2 for Y, negative = bit 7 of the limits' signs, overflow = bit 6
OrderLimits = $FEB4C1

;; Gets the signs of an axis's limits.
;; In: X = 0 for X, 2 for Y
;; Out: A = the bits
;; Keeps: X, Y
LimitSigns = $FEB4FC

;; Compares an axis's limits as numbers without a sign.
;; In: X = 0 for X, 2 for Y
;; Out: carry = set when the high limit is not below the low one
;; Keeps: X, Y
CompareLimits = $FEB517

;; Runs a routine in bank $00 in emulation mode, from native mode. The caller pushes the routine's address less one
;; and jumps here, and the return takes it off.
;;
;; The routine runs with the slots' firmware as a program sees it, on the stack page: a stack pointer that is
;; elsewhere gives way to the one that the firmware keeps for emulation mode. It runs at the program's speed. The code
;; also asks for the slow one for a routine in a slot with a card, but then sets the program's again.
;; In: A = the routine's A, X = its X, Y = its Y
;; Out: A = what the routine leaves in it, X = the same, Y = the same, carry = the routine's, overflow = the same
RunEmulation = $FEB522

.scope RunEmulation continued

;; The routine has ended, with 8-bit registers. Puts everything back.
Finish = $FEB5AF

.endscope


;; GetNewID: makes a new ID of a type: the first number from 1 to 255 that no ID of the type has.
;;
;; The IDs are words in a block that grows by one for each. The number is in the low byte, and the type in bits 15-12.
;; Bits 11-8 are the program's, and don't count for the comparison. A bug of Apple's: with one ID in the table it is
;; not compared at all, so the new one can be the same. In ROM 03, whose table is empty at first, the first ID also goes
;; to the word after the table, and the second one takes its place.
;;
;; ROM 03 gives no IDs of the types of the tool sets, the System Loader and the Tool Locator.
;; Out: A = 0 or the error, carry = set for an error
GetNewID = $FEB616

;; DeleteID: takes an ID out of the table, the first with the parameter's type and number. An ID that is not there is
;; no error.
;;
;; The guide has it delete all IDs with that type and number.
;; Out: A = 0, carry = clear
DeleteID = $FEB6C4

;; StatusID: asks whether an ID is in the table.
;; Out: A = 0 or <ERROR_NO_ID>, carry = set for an error
StatusID = $FEB71F

;; IntSource: turns a source of interrupts on or off.
;; Out: A = 0 or the error, carry = set for an error
IntSource = $FEB764

;; The routines of <IntSource>, their addresses less one.
InterruptSwitches = $FEB785

;; Turns the keyboard's interrupt on. The hardware has none, so <KeyboardTask> looks at the keyboard at every vertical
;; blanking, whose interrupt this turns on too, but for ROM 00's bug: that returns before it does. A second call finds
;; the task in the list, which is no error here.
;; Out: carry = clear
KeyboardOn = $FEB7A5

;; The heartbeat task that makes the keyboard interrupt: goes to <KeyboardVector> when a key is waiting, and runs
;; again at the next tick.
KeyboardTask = $FEB7E8

;; Turns the keyboard's interrupt off. The one of vertical blanking stays on in ROM 00 and ROM 01. In ROM 03
;; <DelHeartBeat> turns it off when nothing else needs it. Without the task in the list, <IntSource> gives an error.
;; Out: carry = set for an error
KeyboardOff = $FEB7F9

;; Turns the interrupt of vertical blanking on.
VerticalBlankOn = $FEB80F

;; Turns the interrupt of vertical blanking off.
VerticalBlankOff = $FEB81A

;; Turns the quarter-second timer's interrupt on.
QuarterSecondOn = $FEB825

;; Turns the quarter-second timer's interrupt off.
QuarterSecondOff = $FEB830

;; Turns the interrupt of the clock's second on.
SecondOn = $FEB83B

;; Turns the interrupt of the clock's second off.
SecondOff = $FEB846

;; Turns the scan line interrupt on.
ScanLineOn = $FEB851

;; Turns the scan line interrupt off.
ScanLineOff = $FEB85C

;; Turns the video chip's external interrupt on.
ExternalOn = $FEB867

;; Turns the video chip's external interrupt off.
ExternalOff = $FEB872

;; Does nothing, for source 8, which Apple reserves.
NoSwitch1 = $FEB87D

;; Does nothing, for source 9, which Apple reserves.
NoSwitch2 = $FEB87E

;; Turns the interrupt of the Apple Desktop Bus's data on.
AdbOn = $FEB87F

;; Turns the interrupt of the Apple Desktop Bus's data off.
AdbOff = $FEB88A

;; GetTick: gives the count of vertical blankings that the heartbeat has handled.
;; Out: A = 0, carry = clear
GetTick = $FEB895

;; FWEntry: calls a routine in bank $00 in emulation mode, with A, X and Y from the caller, and gives what it leaves
;; in them and its flags. ROM 03 tells the Slot Arbiter first whether the routine is in a slot's page, and has it put
;; the slots back after it.
;; Out: A = 0, carry = clear
FWEntry = $FEB8A7

;; PackBytes: packs bytes until they or the room for them end. It moves the caller's pointer and size on, for the next
;; call.
;;
;; It looks for 8 bytes whose halves are equal. Without them at the next four places, it writes the bytes before them.
;; Out: A = 0, or in ROM 00 the stack pointer, carry = clear
PackBytes = $FEB8FA

;; Counts the equal bytes from <PackBytes::Source> on.
;; In: Y = 0
;; Out: X = 1 to 4, zero = set for 4
CountEqual = $FEBB22

;; Compares the four bytes at <PackBytes::Source> and Y with the next four.
;;
;; The test of the size takes one of 32,776 or more bytes for a negative one, so a repeat of four bytes only counts
;; below that.
;; In: Y = the offset
;; Out: carry = clear if they are equal and 8 bytes are left
;; Keeps: X, Y
CheckFours = $FEBB3D

;; UnPackBytes: unpacks packets until they or the room for the bytes end. It moves the caller's pointer and size on,
;; for the next call.
;;
;; A bug of Apple's: the check of the room takes a packet of <PACKET_FOURS> for half as long as it is, so it can write
;; past the end.
;; Out: A = 0, or in ROM 00 the stack pointer, carry = clear
UnPackBytes = $FEBB62

;; Munger: looks for bytes in a text and puts others in their place. The text keeps its size: what gets too long is
;; lost, and a text that gets shorter ends with the pad character. A text that is shorter than the bytes to look for
;; is taken as a match when it is the start of them.
;;
;; The caller's word with the pad character serves as a variable: it has the difference of the two sizes after a
;; replacement, and 0 after the others.
;;
;; Bugs of Apple's: after a replacement the result stays as the caller pushed it. With 0 for the address of the new
;; bytes the call only moves the pointer, but by the size of the new bytes and not of the ones found.
;; Out: A = 0, or in ROM 00 the stack pointer, carry = clear
Munger = $FEBCC6

;; Goes to the byte after the match, in <Munger::TextAddress> and <Munger::NewPlace>, and has the bytes from there in
;; <Munger::Left>.
PassMatch = $FEBE55

;; Compares the bytes to look for with those at <Munger::Place>.
;; In: A = their count
;; Out: zero = set if they are equal
;; Keeps: X
CompareTarget = $FEBE7A

;; GetIRQEnable: tells which of the interrupts of <IntSource> are on, a bit each.
;; Out: A = 0, carry = clear
GetIRQEnable = $FEBEC2

;; SysBeep: rings the bell, with <FWEntry> and the Monitor's routine for it.
;; Out: A = 0, carry = clear
SysBeep = $FEBF01

;; The functions of the Text Tools: the count of entries with this one, and each function's address less one.
TextFunctions = $FEBF19

;; TextBootInit: makes slot 3 the three devices, for the BASIC entries of its firmware, with the high bit set in each
;; character. TextReset does the same.
;; Out: A = 0, carry = clear
TextBootInit = $FEBFAD

;; The byte after <TextFunctions>.
TextFunctionsEnd = $FEBFAD

;; TextStartUp: does nothing. TextShutDown and functions 7 and 8 do the same.
;; Out: A = 0, carry = clear
TextStartUp = $FEBFD9

;; TextVersion: puts the version in the caller's result: 1.0 in ROM 00, 2.0 in ROM 01, and 3.0 in ROM 03.
;; Out: A = 0, carry = clear
TextVersion = $FEBFDC

;; TextStatus: puts "true" in the caller's result.
;; Out: A = 0, carry = clear
TextStatus = $FEBFE4

;; SetInGlobals: sets the masks for the input's characters.
;; Out: A = 0, carry = clear
;; Entry:
;;   SetMasks = X is the device, times 2
SetInGlobals = $FEBFEC

.scope SetInGlobals continued

;; Sets the masks of a device.
SetMasks = $FEBFEF

.endscope


;; SetOutGlobals: sets the masks for the output's characters.
;; Out: A = 0, carry = clear
SetOutGlobals = $FEC00A

;; SetErrGlobals: sets the masks for the error output's characters.
;; Out: A = 0, carry = clear
SetErrGlobals = $FEC00F

;; GetInGlobals: puts the masks for the input's characters in the caller's results.
;; Out: A = 0, carry = clear
;; Entry:
;;   GetMasks = X is the device, times 2
GetInGlobals = $FEC014

.scope GetInGlobals continued

;; Gets the masks of a device.
GetMasks = $FEC017

.endscope


;; GetOutGlobals: puts the masks for the output's characters in the caller's results.
;; Out: A = 0, carry = clear
GetOutGlobals = $FEC032

;; GetErrGlobals: puts the masks for the error output's characters in the caller's results.
;; Out: A = 0, carry = clear
GetErrGlobals = $FEC037

;; SetInputDevice: sets the input.
;; Out: A = 0, carry = clear
;; Entry:
;;   SetDevice = X is the device
SetInputDevice = $FEC03C

.scope SetInputDevice continued

;; Sets a device.
SetDevice = $FEC03F

.endscope


;; SetOutputDevice: sets the output.
;; Out: A = 0, carry = clear
SetOutputDevice = $FEC08E

;; SetErrorDevice: sets the error output.
;; Out: A = 0, carry = clear
SetErrorDevice = $FEC093

;; GetInputDevice: puts the input's place and type in the caller's results.
;; Out: A = 0, carry = clear
;; Entry:
;;   GetDevice = X is the device
GetInputDevice = $FEC098

.scope GetInputDevice continued

;; Gets a device.
GetDevice = $FEC09B

.endscope


;; GetOutputDevice: puts the output's place and type in the caller's results.
;; Out: A = 0, carry = clear
GetOutputDevice = $FEC0CD

;; GetErrorDevice: puts the error output's place and type in the caller's results.
;; Out: A = 0, carry = clear
GetErrorDevice = $FEC0D2

;; InitTextDev: starts a device.
;; Out: A = 0 or the error, carry = set for an error
InitTextDev = $FEC0D7

;; CtlTextDev: gives a control code to a device. Those with BASIC entries have none.
;; Out: A = 0 or the error, carry = set for an error
CtlTextDev = $FEC15D

;; StatusTextDev: asks a device for its status.
;; Out: A = 0 or the error, carry = set for an error
StatusTextDev = $FEC193

;; WriteChar: writes a character to the output.
;; Out: A = 0, carry = clear
;; Entry:
;;   ErrWriteChar = writes to the error output
WriteChar = $FEC1BF

.scope WriteChar

;; ErrWriteChar: writes a character to the error output.
ErrWriteChar = $FEC1C2

.endscope


;; Writes a character, with the device's masks.
;;
;; A bug of Apple's: getting overflow back for the caller changes the carry, which is clear then. So an error of the
;; driver is lost. Without firmware in the slot, overflow comes back clear, and in ROM 00 the carry is bit 0 of the
;; count of comparisons that <CallDriver> had left: when it is set, the caller stops there, without an error.
;; In: A = the character, overflow = set for the error output
;; Out: X = 0, or in ROM 00 what <CallDriver> gives, Y = the driver's <flags at DRIVER_PASCAL> if there is firmware,
;;   carry = clear, but in ROM 00 either way without firmware, overflow = as it was if there is firmware
PutCharacter = $FEC1CD

;; WriteLine: writes a string with its length in its first byte, and a return. A device with Pascal entries gets a
;; line feed too.
;; Out: A = 0, carry = clear
;; Entry:
;;   ErrWriteLine = writes to the error output
;;   Finish = ends the function, after ROM 00 with the error in X
WriteLine = $FEC214

.scope WriteLine

;; ErrWriteLine: writes the line to the error output.
ErrWriteLine = $FEC217

;; Ends the function.
Finish = $FEC232

.endscope


;; WriteString: writes a string with its length in its first byte. A bug of Apple's after ROM 00: for an empty string X
;; still has the function's number, which the program then gets as an error.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   ErrWriteString = writes to the error output
WriteString = $FEC236

.scope WriteString

;; ErrWriteString: writes the string to the error output.
ErrWriteString = $FEC239

.endscope


;; Writes the string that the calling function has as its parameter.
;; In: overflow = set for the error output
;; Out: X = as after <PutCharacter>, but unchanged for an empty string, carry = clear, but in ROM 00 either way without
;;   firmware
PutString = $FEC241

;; TextWriteBlock: writes characters from memory. With a count of 0 it has, after ROM 00, the bug of <WriteString>.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   ErrWriteBlock = writes to the error output
TextWriteBlock = $FEC264

.scope TextWriteBlock continued

;; ErrWriteBlock: writes the characters to the error output.
ErrWriteBlock = $FEC267

.endscope


;; WriteCString: writes a string that a 0 ends. In ROM 01, with an empty one it has the bug of
;; <WriteString>.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   ErrWriteCString = writes to the error output
WriteCString = $FEC293

.scope WriteCString continued

;; ErrWriteCString: writes the string to the error output.
ErrWriteCString = $FEC296

.endscope


;; ReadChar: reads a character from the input, with its masks, and puts it in the caller's result.
;; Out: A = 0, carry = clear
ReadChar = $FEC2B6

;; Reads a character from the input.
;;
;; A bug of Apple's: the shift of the driver's flags changes the carry, which is always clear then. So an error of the
;; driver is lost.
;; Out: A = the character, X = the low byte of <CallDriver>'s error, carry = clear
GetCharacter = $FEC2DB

;; TextReadBlock: reads characters to memory. It reads one before it compares the count, so that a count of 0 is
;; 65,536.
;; Out: A = 0, carry = clear
TextReadBlock = $FEC2FE

;; Calls <ReadChar> as the dispatcher does, with two return addresses on the stack. Far: a jsl calls it.
;; Out: A = 0, carry = clear
CallReadChar = $FEC345

;; ReadLine: reads characters to memory up to the one that ends the line, or up to a count, and puts how many came in
;; the caller's result.
;; Out: A = 0 or the error, carry = set for an error
ReadLine = $FEC34A

;; Calls a device.
;; The stack has the parameter for the driver, a word, which gets the driver's A.
;; In: A = the command with its flags, from <GetDriverFlags>, Y = the device
;; Out: X = the driver's error or 0 without firmware, or in ROM 03 0 or <ERROR_BAD_TEXT_DEVICE> without firmware,
;;   Y = the command with its flags if there is firmware, A = 16 bits wide, X = 16 bits wide, carry = set for an error
CallDriver = $FEC389

;; For each command the low byte of an address in the slot's page, in a word: the page's start for the BASIC entry that
;; starts the device, the hooks' routines or in ROM 00 `BASIC_OUTPUT`, and then where the Pascal entries' offsets are.
EntryOffsets = $FEC53D

;; Adds the flags of a device to a command.
;; In: A = the command, Y = the device
;; Out: A = the command with <DRIVER_PASCAL>, <DRIVER_PASCAL_TABLE> and <DRIVER_ERROR_OUTPUT>
;; Keeps: B, X, Y
GetDriverFlags = $FEC55D

;; The functions of the Desk Manager: the count of entries with this one, and each function's address less one.
DeskFunctions = $FEC57B

;; DeskBootInit: makes the lists of the classic and of the new desk accessories.
;; Out: A = 0, carry = clear
DeskBootInit = $FEC607

;; Makes the list of the new desk accessories, which is empty, and has it as the Desk Manager's work area.
BootNdaList = $FEC614

;; Sets `DeskManagerVector` to <ShowAccessories>, and makes the list of the classic accessories with the ROM's own.
BootCdaList = $FEC676

;; Allocates a block for the Desk Manager.
;; In: A = the size, X = the attributes
;; Out: carry = set for an error, A = the low word of the handle, or the error, X = the handle's high word without an
;;   error
NewDeskHandle = $FEC6F1

;; DeskStartUp: starts the Desk Manager, and calls the new accessories' routines for that.
;; Out: A = 0, carry = clear
DeskStartUp = $FEC70E

;; DeskShutDown: closes the new accessories and calls the routines of all accessories for the shutdown, but for the
;; classic ones in ROM.
;; Out: A = 0, carry = clear
DeskShutDown = $FEC729

;; Calls a classic accessory's shutdown, whose own rtl returns to the caller. Its address is the second one after the
;; name.
;; In: NdaRecord = the accessory
ShutDownCda = $FEC7C8

;; Calls the routine of each new accessory for the Desk Manager's start or end.
;; In: A = 0 for the end, NdaList = the list
CallNdaInits = $FEC7DD

;; DeskVersion: puts the version in the caller's result: 3.0.
;; Out: A = 0, carry = clear
DeskVersion = $FEC818

;; DeskReset: forgets that the accessories' menu was there.
;; Out: A = 0, carry = clear
DeskReset = $FEC821

;; DeskStatus: puts <NDA_LIST_STARTED> in the caller's result.
;; Out: A = 0, carry = clear
DeskStatus = $FEC82F

;; SaveScrn: keeps the four text pages: text page one of banks $00, $01, $E0 and $E1. After ROM 00 the firmware's
;; <Apple2gsFunctions:ShowBreak> calls it. In ROM 00 the return goes wrong.
;; Out: A = 0, carry = clear
SaveScrn = $FEC846

;; Keeps the four text pages, for <SaveScrn> and <SaveAll>.
;; Out: B = $E0
KeepScreen = $FEC84F

;; RestScrn: puts the text pages back that <SaveScrn> kept. The mouse's slot is a word in bank $E0, so the caller has to
;; have that data bank; the function does not set it. In ROM 00 the return goes wrong.
;; Out: A = 0, carry = clear
RestScrn = $FEC882

;; Puts the text pages back, for <RestScrn> and <RestAll>. The slots' bytes in the screen's holes stay as they are
;; now, but for the mouse card's and slot 3's.
;; In: B = $E0, for the mouse's slot
;; Out: B = $E1
PutScreenBack = $FEC88B

;; Copies a slot's eight bytes of the screen's holes to the text pages that <PutScreenBack> puts back in banks $00 and
;; $E0.
;; In: X = the slot
;; Keeps: X
KeepSlotBytes = $FEC8D1

;; SaveAll: keeps the state of the program and sets up the text screen. Only the Desk Manager calls it.
;;
;; The code can keep two copies of some of the firmware's memory, and <KeptCopy> says which one to use, but it is
;; always 0 here. The room for the second one is not all free.
;; Out: A = 0, carry = clear, B = 0, D = 0
SaveAll = $FEC936

;; Looks for a mouse card, turns its mouse off, and keeps its mode and limits. The built-in mouse counts as one.
;; In: B = $E0
KeepMouse = $FECAD4

;; Gives the mouse its mode and its limits again.
;; In: B = $E0
PutMouseBack = $FECB77

;; RestAll: gives the program its state back. Only the Desk Manager calls it.
;;
;; A bug of Apple's: the data bank is $E1 when it calls <PutScreenBack>, so that does not find the mouse's slot.
;; Out: A = 0, carry = clear
RestAll = $FECBBA

;; InstallCDA: adds an accessory to the menu.
;; Out: A = 0, carry = clear
InstallCDA = $FECD32

;; Gets the list's address, with the direct page of <InstallCDA> or <RemoveCDA>.
GetCdaEntries = $FECD76

;; Makes the list of the accessories 8 places longer. It unlocks the list first.
GrowList = $FECD82

;; RemoveCDA: takes an accessory out of the menu, but leaves its memory alone.
;; Out: A = 0 or the error, carry = set for an error
RemoveCDA = $FECDCB

;; SetDAStrPtr: sets the menu's texts, and the handle of the first accessory, which is the alternate display.
;; Out: A = 0, carry = clear
SetDAStrPtr = $FECEBC

;; GetDAStrPtr: gives the address of the table of the menu's texts.
;; Out: A = 0, carry = clear
GetDAStrPtr = $FECF18

;; Handles Control-Apple-Escape: shows the accessories' menu, or has the Scheduler do it later while the system is
;; busy.
;; Out: carry = clear
ShowAccessories = $FECF28

;; Shows the accessories' menu, and then goes back to the program. It runs with the system's stack page. The program's
;; one is in <KeptStackPage> until then.
RunMenu = $FECF58

;; The menu's frame, whose lines have MouseText letters, and its text. Each line ends with a 0.
MenuText = $FECFA1

;; The title, "Desk Accessories".
MenuTitle = $FECFCA

;; The line under the title.
MenuTitleLine = $FECFF3

;; "Select:" with two arrows, and "Open:" with the return's sign.
MenuKeys = $FED01C

;; The last line.
MenuBottomLine = $FED045

;; What the row above the items has when there are more before them: "more" between diamonds.
MoreAbove = $FED06D

;; What the row below the items has when there are more after them.
MoreBelow = $FED07A

;; An empty row.
BlankItem = $FED087

;; The addresses of the menu's title, of the names of the first and the last item, and of the line with the keys.
;; <SetDAStrPtr> can give others.
DeskStrings = $FED0AC

;; "Control Panel".
ControlPanelName = $FED0BC

;; "Quit".
QuitName = $FED0CA

;; ChooseCDA: shows the menu, and runs the accessories that the user picks until Quit. Only the Desk Manager calls it.
;;
;; The items are the Control Panel, the accessories of the list, and Quit.
;; Out: A = 0, carry = clear
;; Entry:
;;   Redraw = shows the menu again, with the caller's data bank and the slots of <SlotArbiterVector> on the stack
;;   EndMenu = ends the call, with the same on the stack
ChooseCDA = $FED0CF

.scope ChooseCDA

;; Draws the whole menu.
Redraw = $FED0E3

;; A has the key.
HandleKey = $FED23A

;; Puts the slots back and ends the call.
EndMenu = $FED401

.endscope


;; Sets the menu's places for 80 columns, locks the list, and turns 80 columns on.
SetUpMenu = $FED425

;; Runs the item that is selected and shows the menu again, or ends for Quit.
OpenSelected = $FED455

;; Waits for a key.
;; Out: A = the key, with its high bit set
ReadKeyboard = $FED479

;; Waits for a key as an event, for a menu that came from an event. <SystemEvent> counts on its place after
;; <ReadKeyboard>.
;; Out: A = the key
ReadKeyEvent = $FED486

;; The accessory that shows text page two, for programs that use it: the address of its record serves as a handle.
AlternateDisplay = $FED4B0

;; The record: the name with its length first, "Alternate Display Mode", and the addresses of the code and of the
;; shutdown, which does nothing.
AlternateDisplayRecord = $FED4B4

;; Turns the alternate display on or off.
ShowAlternateDisplay = $FED4D3

;; Draws the menu's items from <FirstShown> on, none of them inverse, and Quit if it shows.
DrawItems = $FED4E2

;; Draws accessories' names from the cursor's row on, with spaces after each.
;; In: X = the count of them, Y = the first
DrawAccessories = $FED613

;; Looks if the jumper S1 on the board removes the Control Panel from the menu (the technical notes' changes to the
;; *Hardware Reference*, "Control Panel Control Jumper"). The ADB microcontroller reads it.
;; Out: carry = set if it does
;; Keeps: A, X, Y
IsPanelLocked = $FED64E

;; The address in the microcontroller's memory of the byte with <MICRO_PANEL_LOCKED>.
JumperAddress = $FED678

;; <DeskBootInit> calls this. It does nothing.
FinishBoot = $FED67C

;; Writes a character with <CharacterOut>.
;; In: A = the character
WriteMenuCharacter = $FED67D

;; Puts a character on the screen at <MenuColumn> and <MenuRow>.
;; In: A = the character
DrawMenuCharacter = $FED69F

;; Finds the place of <MenuColumn> and <MenuRow> on the text page. In 80 columns an even column is in bank $01.
;; Out: ScreenPlace = the place
FindPlace = $FED6D1

;; The place of each row's start on the text page.
RowOffsets = $FED70B

;; Draws an accessory's name at the cursor, normal or inverse as <InverseFlag> says.
;; In: DeskPointer = the name, with its length first
DrawMenuName = $FED73B

;; Draws a text at the cursor, normal or inverse as <InverseFlag> says, and moves the cursor back to its start.
;; In: DeskPointer = the text, which ends with a 0
;; Out: A = 0
;; Entry:
;;   Finish = moves the cursor back to the column on the stack
DrawMenuText = $FED76F

.scope DrawMenuText

;; The text ends.
Finish = $FED7A0

.endscope


;; Draws a text with MouseText at the cursor as it is, and moves the cursor back to its start.
;; In: DeskPointer = the text, which ends with a 0
;; Out: A = 0
DrawFrameText = $FED7A5

;; Draws an item's name at the cursor.
;; In: A = 0 for normal text, and anything else for inverse, Y = the item: 0 for the Control Panel, <ITEM_QUIT>, or an
;;   accessory from 1
;; Out: A = the length of an accessory's name
DrawItem = $FED7BE

;; Draws one of the texts of <DeskStringTable>.
;; In: Y = the place of the high word of the text's address
DrawDeskString = $FED81A

;; Locks the list of the accessories, and gets its address in <ListAddress>.
LockList = $FED834

;; Runs an accessory of the list, whose own rtl returns to the caller.
;; In: A = the accessory, from 1
OpenAccessory = $FED855

;; Gets the address from a handle.
;; In: DeskHandle = the handle
;; Out: DeskPointer = the address
GetFromHandle = $FED897

;; SystemEvent: takes an event from the Event Manager. For the desk accessories' one it shows the menu of the classic
;; accessories, and it gives the others to the new accessories. The caller's result says whether the event was used.
;; Out: A = 0, carry = clear
;; Entry:
;;   Finish = ends the call, with the first direct page of the call
SystemEvent = $FED8A3

.scope SystemEvent continued

;; Ends the call.
Finish = $FED935

.endscope


;; Gets the list's address, with the direct page of <SystemEvent>.
GetNdaListAddress = $FED93F

;; The rest of <SystemEvent>: gives the event to an accessory, with a new direct page.
SendEvent = $FED94B

;; The routine for each kind of event, from 0.
SystemEventRoutines = $FED98B

;; An event that no accessory takes.
;; Out: A = 0
NoAccessory = $FED9AB

;; Gives an event to the front window's accessory, if it wants its kind.
;; Out: A = 0, or $8000 if the event was used
;; Entry:
;;   Nobody = ends for an event that no accessory takes, after <StartNdaCall>
SendToFront = $FED9AF

.scope SendToFront continued

;; No accessory takes it.
Nobody = $FED9CD

.endscope


;; The bit in an accessory's mask for each kind of event.
NdaEventBits = $FED9D7

;; Gives an event to the accessory whose window is in its message.
;; Out: A = 0, or $8000 if the event was used
;; Entry:
;;   SendIt = gives the event to the accessory of <NdaEntry>, after <StartNdaCall>
SendToWindow = $FED9EB

.scope SendToWindow continued

;; Its address, for the accessory, is on the stack in bank $00.
SendIt = $FED9FE

.endscope


;; Shows the menu of the classic accessories, for <SystemEvent>. It runs with the system's stack page. The program's
;; one is in <KeptStackPage> until then.
ShowMenuNow = $FEDA1E

;; InstallNDA: adds a new desk accessory to the list. The Apple menu has it from the next <FixAppleMenu> on.
;; Out: A = 0 or the error, carry = set for an error
InstallNDA = $FEDA5E

;; OpenNDA: opens a new desk accessory, or brings its window to the front if it is open.
;; Out: A = 0 or the error, carry = set for an error
OpenNDA = $FEDB1C

;; CloseNDA: closes a new desk accessory if it is open.
;; Out: A = 0, carry = clear
CloseNDA = $FEDBB7

;; CloseNDAByWinPtr: closes the new desk accessory that has a window.
;; Out: A = 0 or the error, carry = set for an error
CloseNDAByWinPtr = $FEDBDC

;; CloseAllNDAs: closes all new desk accessories that are open.
;; Out: A = 0, carry = clear
CloseAllNDAs = $FEDC02

;; Calls the routine of an accessory that closes it.
;; In: NdaEntry = its entry
CloseEntry = $FEDC45

;; SystemTask: calls the front window's accessory for the cursor, and each open accessory and each item of the run
;; queue whose period is over.
;; Out: A = 0, carry = clear
SystemTask = $FEDC61

;; SystemClick: handles a click in the window of a new desk accessory.
;; Out: A = 0, carry = clear
SystemClick = $FEDD76

;; The routine for each part of a window, from <PART_CONTENT>.
SystemClickRoutines = $FEDD94

;; Gives a click to the accessory of the front window, or brings the window to the front.
ClickContent = $FEDDA6

;; Brings the window of the click to the front.
SelectClickedWindow = $FEDDC8

;; Moves the window. It comes to the front first, unless the Apple key is down.
ClickDrag = $FEDDD6

;; Changes the window's size, or brings the window to the front.
ClickGrow = $FEDE21

;; Closes the accessory, if the button comes up in the close box.
ClickGoAway = $FEDE5A

;; Zooms the window, if the button comes up in the zoom box.
ClickZoom = $FEDE83

;; SystemEdit: gives a command of the Edit menu to the front window's accessory.
;; Out: A = 0, carry = clear
SystemEdit = $FEDEAF

;; FixAppleMenu: puts the names of the new desk accessories in a menu, after its items. Each name gets the accessory's
;; number, from 1, after its `H`, which is the item's number.
;; Out: A = 0, carry = clear
;; Entry:
;;   Fail = ends in <SysFailMgr>
FixAppleMenu = $FEDEDB

.scope FixAppleMenu continued

;; A name has no `H`, or <DeskBootInit> got no memory.
Fail = $FEDF77

.endscope


;; GetNumNDAs: gives the count of the new desk accessories. It leaves the list locked.
;; Out: A = 0, carry = clear
GetNumNDAs = $FEDF90

;; Locks the list, or another handle in <NdaListHandle>.
;; Out: NdaList = the address
LockNdaList = $FEDFA1

;; Unlocks what <LockNdaList> locked.
UnlockNdaList = $FEDFB6

;; Gets an accessory's address.
;; In: NdaHandle = its handle
;; Out: NdaRecord = the address
GetNdaRecord = $FEDFC1

;; Finds the accessory that has a window.
;; In: A = the low word of the window, X = its high word
;; Out: carry = set if there is one, NdaEntry = its entry
FindByWindow = $FEDFCD

;; Finds the accessory of the front window.
;; Out: carry = set if there is one, NdaEntry = its entry
FindFront = $FEE017

;; Makes an accessory the current resource application, if the Resource Manager is started. The one of before goes on
;; the stack, for <PutResourcesBack>.
;; In: NdaEntry = the accessory's entry
UseNdaResources = $FEE022

;; Takes the resource application from the stack that <UseNdaResources> left there.
PutResourcesBack = $FEE04D

;; Calls the routine of an accessory that opens it, whose own rtl returns to the caller. It puts the window's address in
;; the 4 bytes that the caller has on the stack for it.
;; The routine gets A, X and Y as they are.
;; In: NdaEntry = the accessory's entry
;; Entry:
;;   GoThere = calls the routine whose address ends at the place in Y, with A, a byte, A and Y pushed
CallOpen = $FEE06B

.scope CallOpen

;; The address less one goes under A and Y, for the rtl.
GoThere = $FEE072

.endscope


;; Calls the routine of an accessory that closes it, whose own rtl returns to the caller.
;; In: NdaEntry = the accessory's entry
CallClose = $FEE07F

;; Calls the routine of an accessory for the Desk Manager's start or end, whose own rtl returns to the caller.
;; In: A = 0 for the end, NdaEntry = the accessory's entry
CallInit = $FEE088

;; Calls the routine of an accessory for an action, whose own rtl returns to the caller.
;; In: A = the action, X, Y = what it takes, NdaEntry = the accessory's entry
CallAction = $FEE091

;; Starts a function: makes the system busy, and gets a direct page on the stack, whose bytes from $15 on are the work
;; area, the caller's direct page and the return addresses.
;; In: A, Y = the tool set's work area
;; Out: D = the direct page, B = this bank
StartNdaCall = $FEE09A

;; Ends what <StartNdaCall> began.
;; Keeps: X
EndNdaCall = $FEE0AE

;; AddToRunQ: adds an item to the run queue. It leaves the list locked.
;; Out: A = 0 or the error, carry = set for an error
AddToRunQ = $FEE0BD

;; RemoveFromRunQ: takes an item out of the run queue. It leaves the list locked.
;; Out: A = 0 or the error, carry = set for an error
RemoveFromRunQ = $FEE0E4

;; Runs an item of the run queue, whose own rtl returns to the caller.
;; In: NdaEntry = the item
CallRunItem = $FEE10B

;; RemoveNDA: takes a new desk accessory out of the list, but leaves its memory alone.
;;
;; A bug of Apple's: it doesn't move its own place in the list as it moves the entries down, so with two or more
;; accessories after this one, the first of them comes twice and the last one is lost.
;; Out: A = 0 or the error, carry = set for an error
RemoveNDA = $FEE11F

;; Gets the front window.
;; Out: A = the low word of it, X = its high word
GetFrontWindow = $FEE1C3

;; The functions of the Event Manager: the count of entries with this one, and each function's address less one.
EventFunctions = $FEE1CF

;; The bits of <MouseState> for buttons 0 and 1.
ButtonBits = $FEE243

;; The byte after <EventFunctions>.
EventFunctionsEnd = $FEE243

;; The bit of an event mask for each kind of event.
EventBits = $FEE247

;; The modifier flags of an event for each bit of <KeyModifiers> from bit 0 up: Shift, Control, Caps Lock, a repeated
;; key, the keypad, a change of these, Option and Apple. The repeat and the change have none.
ModifierBits = $FEE267

;; The ticks between two clicks for each of the Control Panel's settings.
DoubleClickTimes = $FEE277

;; The ticks between two blinks of the caret for each of the Control Panel's settings. The first does not blink.
CaretTimes = $FEE28B

;; The mode of the ADB microcontroller that <EMStartUp> sets, for a keyboard buffer.
BufferingMode = $FEE29F

;; EMBootInit: does nothing.
;; Out: A = 0, carry = clear
EMBootInit = $FEE2A0

;; EMStartUp: starts the Event Manager for a program, with its handlers for the interrupts of the mouse and the
;; keyboard. In ROM 00 and ROM 01 a mouse that gives no interrupts has a heartbeat task.
;; Out: A = 0 or the error, carry = set for an error
EMStartUp = $FEE2A3

;; EMShutDown: gives the program its handlers and interrupts back, and disposes of the queue.
;; Out: A = 0 or the error, carry = set for an error
EMShutDown = $FEE4B7

;; EMVersion: puts the version in the caller's result: 1.0 in ROM 00, 2.0 in ROM 01, and 3.0 in ROM 03.
;; Out: A = 0, carry = clear
EMVersion = $FEE59D

;; EMReset: is an error once the Event Manager has started, because it cannot give the machine its state back.
;; Out: A = 0 or the error, carry = set for an error
EMReset = $FEE5A5

;; EMStatus: puts the direct page's address in the caller's result, which is 0 when the Event Manager has not started.
;; Out: A = 0, carry = clear
EMStatus = $FEE5B3

;; DoWindows: gives the Window Manager the direct page, whose upper half it uses, and has <GetNextEvent> look for
;; update events from now on.
;; Out: A = 0 or the error, carry = set for an error
DoWindows = $FEE5B8

;; GetNextEvent: gives the next event that the mask lets through, and takes it. The order is: activate, switch, the
;; queue's events and update. The Desk Manager sees each event first, and may keep it.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   Look = is <EventAvail>, which looks without taking
GetNextEvent = $FEE5CC

.scope GetNextEvent

;; Fills the record, and looks for an event.
Look = $FEE5D8

.endscope


;; Fills the caller's record as an event of kind 0, by asking for no kind of event.
;; Out: A = 0
FillRecord = $FEE636

;; Looks for a window to deactivate, and then for one to activate.
;; In: 15,s = the event mask
;; Out: zero = clear if there is one
GetActivate = $FEE63D

;; Looks for a switch event. An update event goes before it.
;; In: 15,s = the event mask
;; Out: zero = clear if there is one
GetSwitch = $FEE6A7

;; Looks for an event in the queue. A journal's driver can change or replace it.
;; In: 15,s = the event mask
;; Out: A = the event's kind, zero = clear if there is one
GetQueued = $FEE6C8

;; Asks the Window Manager for an update event.
;; In: 15,s = the event mask
;; Out: zero = clear if there is one
;; Entry:
;;   WithMask = A is the event mask
GetUpdate = $FEE6E8

.scope GetUpdate

;; Has the mask.
WithMask = $FEE6EA

.endscope


;; Calls <GetOSEvent> or <OSEventAvail> for the caller's record.
;; In: A = the event mask
;; Out: A = the call's result
CallQueue = $FEE705

;; Calls <GetMouse> without the dispatcher.
CallGetMouse = $FEE71F

;; Calls <GetOSEvent> without the dispatcher.
CallGetOSEvent = $FEE725

;; Calls <OSEventAvail> without the dispatcher.
CallOSEventAvail = $FEE72B

;; Starts without a keystroke translation table, and gets that of the setting.
StartKeyTranslation = $FEE731

;; EventAvail: does as <GetNextEvent>, but the event stays, and the Desk Manager does not see it.
;; Out: A = 0 or the error, carry = set for an error
EventAvail = $FEE742

;; GetMouse: gives the mouse's place in the current port's coordinates.
;; Out: A = 0 or the error, carry = set for an error
GetMouse = $FEE74F

;; Button: tells whether a mouse button is down.
;; Out: A = 0 or the error, carry = set for an error
Button = $FEE78E

;; StillDown: tells whether a mouse button is still down after its event: it is down, and the queue has no other event
;; of it.
;; Out: A = 0 or the error, carry = set for an error
StillDown = $FEE7CE

;; Calls <Button> without the dispatcher.
CallButton = $FEE81B

;; Calls <EventAvail> without the dispatcher.
CallEventAvail = $FEE821

;; WaitMouseUp: does as <StillDown>, and takes the button's event when it is up.
;; Out: A = 0 or the error, carry = set for an error
WaitMouseUp = $FEE827

;; Calls <StillDown> without the dispatcher.
CallStillDown = $FEE86D

;; Calls <GetNextEvent> without the dispatcher.
CallGetNextEvent = $FEE873

;; TickCount: gives the count of ticks. A journal's driver can change it.
;;
;; A bug of Apple's in ROM 00 and ROM 01: the function does not set its direct page, so with a journal it uses
;; <JournalData> in the caller's direct page. ROM 03 does, but then the caller's D is on the stack too, and the address
;; that the journal gets for the count is two bytes too low.
;; Out: A = 0 or the error, carry = set for an error
TickCount = $FEE879

;; GetDblTime: gives the most ticks between the clicks of a double click, from the Control Panel's setting.
;; Out: A = 0 or the error, carry = set for an error
GetDblTime = $FEE8AD

;; GetCaretTime: gives the ticks between two blinks of the caret, from the Control Panel's setting.
;; Out: A = 0 or the error, carry = set for an error
GetCaretTime = $FEE8DA

;; SetSwitch: has <GetNextEvent> give a switch event.
;; Out: A = 0 or the error, carry = set for an error
SetSwitch = $FEE907

;; PostEvent: puts an event in the queue, with the time and the mouse's place. The caller's result is 1 if the event
;; mask does not let it through. When the queue is full, the oldest event is lost.
;; Out: A = 0 or the error, carry = set for an error
PostEvent = $FEE919

;; FlushEvents: takes the events of a mask out of the queue, up to one of a second mask. The caller's result is that
;; one's kind, or 0.
;; Out: A = 0 or the error, carry = set for an error
FlushEvents = $FEE9B8

;; GetOSEvent: gives the oldest event in the queue that the mask lets through, and takes it.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   Look = is <OSEventAvail>, which looks without taking
GetOSEvent = $FEEA15

.scope GetOSEvent

;; Starts with the oldest one.
Look = $FEEA21

.endscope


;; OSEventAvail: does as <GetOSEvent>, but the event stays in the queue.
;; Out: A = 0 or the error, carry = set for an error
OSEventAvail = $FEEADC

;; SetEventMask: sets the events that <PostEvent> takes.
;; Out: A = 0 or the error, carry = set for an error
SetEventMask = $FEEAE9

;; FakeMouse: gives the Event Manager a mouse's state from another device, as if the mouse had it.
;; Out: A = 0 or the error, carry = set for an error
FakeMouse = $FEEAFA

;; Posts the events for a mouse's state, for <FakeMouse>.
;; In: A = <MOUSE_BUTTON_CHANGED> if the buttons changed, X = the modifiers in the high byte
PostMouse = $FEEB48

;; Puts the entry at <QueueEntry> at the queue's end.
AddEntry = $FEEB4D

;; Takes the entry at <QueueEntry> out of the queue.
RemoveEntry = $FEEB69

;; Locks the queue, and gets its address. Without a handle the machine stops.
LockQueue = $FEEBA0

;; Unlocks the queue.
UnlockQueue = $FEEBCC

;; Gives the event at <EventPlace> its time, the mouse's place and the modifiers. The mouse's and the keyboard's
;; events have the modifiers in the high word of their message, where the handlers put them.
FillEvent = $FEEBED

;; Writes the mouse's place as a point.
;; In: Y = the offset from <EventPlace>
StoreMousePlace = $FEEC37

;; Makes an event's modifier flags from the mouse's buttons and the keyboard's.
;; In: 3,s = the byte from <KeyModifiers> in the high byte
;; Out: Y = the flags
MakeModifiers = $FEEC46

;; Calls the journal's driver, if there is one.
;; In: X = what the data is, JournalData = the data's address
CallJournal = $FEEC86

;; Handles the keyboard's interrupt: posts an event with the key.
;; Out: carry = clear
KeyboardInterrupt = $FEEC99

;; Translates the key that <KeyboardInterrupt> is about to post. A dead key waits for the next one, and the two make a
;; character together. When they don't, the dead key gets an event of its own first.
;; Out: carry = set for a dead key, which gets no event yet, and without the Event Manager
TranslateKey = $FEECDF

;; Handles the mouse's interrupt: moves the cursor, and posts an event for a button that has changed.
;; Out: carry = clear
;; Entry:
;;   TakeState = the stack has the mouse's state, the modifiers and <MOUSE_BUTTON_CHANGED>
;;   PostIt = the stack has only the last two
MouseInterrupt = $FEEDB8

.scope MouseInterrupt

;; Keeps the state.
TakeState = $FEEDE0

;; Moves the cursor.
PostIt = $FEEDEF

.endscope


;; Handles Control-Apple-Escape: posts an event for the desk accessories' menu.
;; Out: carry = clear
DeskInterrupt = $FEEE76

;; Handles the flush of the keyboard's buffer: takes the keys' events out of the queue.
;; Out: carry = clear
FlushInterrupt = $FEEE90

;; The heartbeat task that reads a mouse without interrupts. It goes on as <MouseInterrupt> if the mouse has moved or
;; a button has changed.
MouseTask = $FEEEA7

;; SetAutoKeyLimit: sets how many events may be in the queue for a repeated key to go into it.
;; Out: A = 0 or the error, carry = set for an error
SetAutoKeyLimit = $FEEF17

;; GetKeyTranslation: gives the number of the keystroke translation table, from the Control Panel's settings.
;; Out: A = 0 or the error, carry = set for an error
GetKeyTranslation = $FEEF2B

;; SetKeyTranslation: gets a keystroke translation table from the resources, and keeps its number in the Control
;; Panel's settings. Without that table it takes the standard one, and else none.
;; Out: A = 0 or the error, carry = set for an error
SetKeyTranslation = $FEEF4F

;; The functions of the Integer Math Tool Set: the count of entries with this one, and each function's address less
;; one.
MathFunctionTable = $FEF043

;; Ends a function that the set does not have, with the error $FFFF, as <IgnoreCall>. Only ROM 00's table has it.
;; Out: A = $FFFF, carry = set
IgnoreMathCall = $FEF0EF

;; The byte after <MathFunctionTable>.
MathFunctionTableEnd = $FEF0EF

;; IMVersion: puts the version in the caller's result: 1.0 in ROM 00, 2.0 in ROM 01, and 3.0 in ROM 03.
;; Out: A = 0, carry = clear
IMVersion = $FEF0F5

;; IMStatus: puts "true" in the caller's result.
;; Out: A = 0, carry = clear
IMStatus = $FEF0FD

;; Multiply: multiplies two integers without signs, and puts the 32-bit product in the caller's result.
;; Out: A = 0, carry = clear
Multiply = $FEF105

;; UDivide: divides an integer by another, without signs, and puts the quotient and the remainder in the caller's
;; results.
;; Out: A = 0 or <ERROR_BAD_INPUT> for a divisor of 0, carry = set for an error
UDivide = $FEF123

;; SDivide: divides an integer by another, with signs. The quotient goes toward 0, and the remainder has the dividend's
;; sign. A bug of Apple's in ROM 00: for a divisor of 0 the two signs stay on the stack, so the return goes wrong.
;; Out: A = 0 or <ERROR_BAD_INPUT> for a divisor of 0, carry = set for an error
SDivide = $FEF135

;; Divides the integers in the frame of <UDivide> without signs. Far: a jsl calls it.
;; Out: carry = set for a divisor of 0
DivideWords = $FEF179

;; LongMul: multiplies two 32-bit integers without signs, and puts the 64-bit product in the caller's result.
;; Out: A = 0, carry = clear
LongMul = $FEF19D

;; LongDivide: divides a 32-bit integer by another, without signs, and puts the quotient and the remainder in the
;; caller's results.
;; Out: A = 0 or <ERROR_BAD_INPUT> for a divisor of 0, carry = set for an error
LongDivide = $FEF1CD

;; FixRatio: divides an integer by another, with signs, and puts the quotient as a Fixed, with 16 bits of fraction, in
;; the caller's result. It does not round. With a divisor of 0 the high word is $7FFF for either sign, and the low
;; word is not set.
;; Out: A = 0, carry = clear
FixRatio = $FEF211

;; FixDiv: divides a 32-bit number by another of the same kind, with signs, and puts the rounded quotient as a Fixed
;; in the caller's result. One that does not fit, and a divisor of 0, give the highest or the lowest Fixed.
;; Out: A = 0, carry = clear
FixDiv = $FEF283

;; FracDiv: divides a 32-bit number by another of the same kind, with signs, and puts the rounded quotient as a Frac,
;; with 30 bits of fraction, in the caller's result. One that does not fit, and a divisor of 0, give the highest or
;; the lowest Frac.
;; Out: A = 0, carry = clear
FracDiv = $FEF288

;; FixMul: multiplies two Fixed numbers, and puts the rounded product in the caller's result. One that does not fit
;; gives the highest or the lowest Fixed.
;; Out: A = 0, carry = clear
FixMul = $FEF28D

;; FracMul: multiplies two Frac numbers, and puts the rounded product in the caller's result. One that does not fit
;; gives the highest or the lowest Frac.
;; Out: A = 0, carry = clear
;; Entry:
;;   Calculate = does the call that Y stands for: 0 for <FixMul>, a negative number for <FracMul>, and for a division
;;     the quotient's bits of fraction
FracMul = $FEF292

.scope FracMul continued

;; Takes the signs off the numbers.
Calculate = $FEF295

.endscope


;; Fix2X: makes a SANE extended number of a Fixed.
;; Out: A = 0, carry = clear
Fix2X = $FEF3A6

;; Frac2X: makes a SANE extended number of a Frac.
;; Out: A = 0, carry = clear
;; Entry:
;;   MakeExtended = X has the exponent of a number with bit 31 set
Frac2X = $FEF3AB

.scope Frac2X continued

;; Clears the low 4 bytes of the fraction.
MakeExtended = $FEF3AE

.endscope


;; FixRound: rounds a Fixed to an integer, and puts it in the caller's result. The highest integer stays.
;; Out: A = 0, carry = clear
FixRound = $FEF406

;; FracSqrt: puts the rounded square root of a Frac, which it takes as a number from 0 to 4, in the caller's result.
;; Out: A = 0, carry = clear
FracSqrt = $FEF41C

;; FracCos: puts the cosine of a Fixed, an angle in radians, as a Frac in the caller's result.
;; Out: A = 0, carry = clear
FracCos = $FEF4CF

;; FracSin: puts the sine of a Fixed, an angle in radians, as a Frac in the caller's result.
;; Out: A = 0, carry = clear
;; Entry:
;;   MakePositive = X has the eighths of a turn to add
;;   Reduce = the same, for a positive angle
FracSin = $FEF4DB

.scope FracSin continued

;; Makes the angle positive.
MakePositive = $FEF4E8

;; Divides it by an eighth of a turn.
Reduce = $FEF4F7

.endscope


;; FixATan2: puts the angle of a point from the horizontal, in radians, as a Fixed in the caller's result. With a
;; coordinate of 0 the quotient is 0, so the coordinates 0 and 0 give an angle too.
;; Out: A = 0, carry = clear
FixATan2 = $FEF5F7

.scope FixATan2 continued

;; Bit 15 is set for a horizontal coordinate that is at least the vertical one, bit 14 when it was negative, and
;; bit 13 when the vertical one was.
AddUp = $FEF725

.endscope


;; HiWord: puts the high word of a 32-bit number in the caller's result.
;; Out: A = 0, carry = clear
HiWord = $FEF760

;; LoWord: puts the low word of a 32-bit number in the caller's result.
;; Out: A = 0, carry = clear
;; Entry:
;;   SetResult = A is the word
LoWord = $FEF767

.scope LoWord continued

;; Sets the result.
SetResult = $FEF76C

.endscope


;; Long2Fix: makes a Fixed of a 32-bit integer. One that does not fit gives the highest or the lowest Fixed.
;; Out: A = 0, carry = clear
Long2Fix = $FEF771

;; Fix2Frac: makes a Frac of a Fixed. One that does not fit gives the highest or the lowest Frac.
;; Out: A = 0, carry = clear
;; Entry:
;;   ShiftUp = X has the bits to shift the number up, less one
Fix2Frac = $FEF776

.scope Fix2Frac

;; Takes the sign off the number.
ShiftUp = $FEF779

.endscope


;; Fix2Long: makes a rounded 32-bit integer of a Fixed.
;; Out: A = 0, carry = clear
Fix2Long = $FEF7A3

;; Frac2Fix: makes a rounded Fixed of a Frac.
;; Out: A = 0, carry = clear
;; Entry:
;;   ShiftDown = X has the bits to shift the number down, less one
;;   Overflow = gives the highest or the lowest number, by the sign on the stack
;;   Zero = gives 0, with the sign on the stack
Frac2Fix = $FEF7A8

.scope Frac2Fix continued

;; Takes the sign off the number.
ShiftDown = $FEF7AB

;; The number does not fit.
Overflow = $FEF7CB

;; The number is too small.
Zero = $FEF7DB

.endscope


;; X2Fix: makes a rounded Fixed of a SANE extended number. One that does not fit gives the highest or the lowest
;; Fixed.
;; Out: A = 0, carry = clear
X2Fix = $FEF7E2

;; X2Frac: makes a rounded Frac of a SANE extended number. One that does not fit gives the highest or the lowest Frac.
;; Out: A = 0, carry = clear
;; Entry:
;;   MakeNumber = X has the exponent of a number with bit 31 set
;;   ShiftResult = A has the bits to shift the result down, less one, and the sign is on the stack
;;   SetSign = gives the result the sign on the stack
;;   Finish = ends without an error
X2Frac = $FEF7E7

.scope X2Frac continued

;; Takes the high 4 bytes of the fraction, and the exponent. The low 4 bytes do not count.
MakeNumber = $FEF7EA

;; Shifts the result down by a bit.
ShiftResult = $FEF80F

;; Gives the result its sign.
SetSign = $FEF822

;; Ends without an error.
Finish = $FEF834

.endscope


;; Int2Hex: writes an integer in hexadecimal, with zeros in front up to the text's length. The function takes the low
;; byte of the length.
;; Out: A = 0 or <ERROR_TEXT_TOO_SHORT>, carry = set for an error
Int2Hex = $FEF837

;; Long2Hex: writes a 32-bit integer in hexadecimal, with zeros in front up to the text's length. The function takes
;; the low byte of the length.
;; Out: A = 0 or <ERROR_TEXT_TOO_SHORT>, carry = set for an error
Long2Hex = $FEF854

;; Writes the number in the frame of <Int2Hex> or <Long2Hex>, from the last digit on.
;; Out: X = 0 or <ERROR_TEXT_TOO_SHORT>
WriteHex = $FEF875

;; Makes the character of a digit.
;; In: A = the digit, 0 to 15
;; Out: A = the character
MakeHexDigit = $FEF8A2

;; Hex2Int: reads an integer from text in hexadecimal. Spaces may come before it, and no digits are 0.
;; Out: A = 0 or the error, carry = set for an error
Hex2Int = $FEF8AF

;; Hex2Long: reads a 32-bit integer from text in hexadecimal. Spaces may come before it, and no digits are 0.
;; Out: A = 0 or the error, carry = set for an error
Hex2Long = $FEF8D1

;; Reads the text of <Hex2Int> or <Hex2Long>.
;; Out: X = 0 or the error, which is in the frame too
;; Entry:
;;   Finish = ends with the error in X
ReadHex = $FEF8EF

.scope ReadHex

;; Sets the error.
Finish = $FEF93C

.endscope


;; Makes the number of a digit. For another character it drops its return address, and ends <ReadHex> with
;; <ERROR_BAD_CHARACTER>.
;; In: A = the character
;; Out: A = the number
TakeHexDigit = $FEF93F

;; Int2Dec: writes an integer in decimal, at the right of a text, with spaces before it.
;; Out: A = 0 or <ERROR_TEXT_TOO_SHORT>, carry = set for an error
Int2Dec = $FEF968

;; Long2Dec: writes a 32-bit integer in decimal, at the right of a text, with spaces before it.
;; Out: A = 0 or <ERROR_TEXT_TOO_SHORT>, carry = set for an error
Long2Dec = $FEF9E5

;; Dec2Int: reads an integer from text in decimal. Spaces may come before it, and no digits are 0.
;; Out: A = 0 or the error, carry = set for an error
Dec2Int = $FEFA75

;; Dec2Long: reads a 32-bit integer from text in decimal. Spaces may come before it, and no digits are 0.
;; Out: A = 0 or the error, carry = set for an error
Dec2Long = $FEFAB5

;; Reads the text of <Dec2Int> or <Dec2Long>. A text of spaces alone gives no error, and its length as the sign.
;; Out: X = 0 or the error, which is in the frame too, Y = not 0 for a negative number
ReadDecimal = $FEFB02

;; HexIt: puts the four hexadecimal digits of an integer in the caller's result.
;; Out: A = 0, carry = clear
HexIt = $FEFB9C

;; Makes the character of a digit.
;; In: A = the digit, 0 to 15, 8 bits wide
;; Out: A = the character
MakeHexDigit8 = $FEFBCF

;; Ends a function that a tool set does not have, with the error $FFFF.
;; Out: A = $FFFF, carry = set
IgnoreCall = $FEFBD9

;; Ends a function with no bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
Return0 = $FEFBDF

.scope Return0

;; There is no error.
PullPage = $FEFBE0

;; Takes D off the stack.
PullPageWithError = $FEFBE3

;; Returns the error.
WithError = $FEFBE4

.endscope


;; Ends a function with no bytes of parameters, and has the system be not busy again.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
ReturnBusy0 = $FEFBE9

.scope ReturnBusy0

;; There is no error.
PullPage = $FEFBEA

;; Takes D off the stack.
PullPageWithError = $FEFBED

.endscope


;; Ends a function with 2 bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
Return2 = $FEFBF7

.scope Return2

;; There is no error.
PullPage = $FEFBF8

;; Takes D off the stack.
PullPageWithError = $FEFBFB

;; Sets the size.
WithError = $FEFBFC

.endscope


;; Ends a function with 2 bytes of parameters, and has the system be not busy again.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
ReturnBusy2 = $FEFC02

.scope ReturnBusy2

;; There is no error.
PullPage = $FEFC03

;; Takes D off the stack.
PullPageWithError = $FEFC06

;; Sets the size.
WithError = $FEFC07

.endscope


;; Ends a function with 4 bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
Return4 = $FEFC0D

.scope Return4

;; There is no error.
PullPage = $FEFC0E

;; Takes D off the stack.
PullPageWithError = $FEFC11

;; Sets the size.
WithError = $FEFC12

.endscope


;; Ends a function with 4 bytes of parameters, and has the system be not busy again.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
ReturnBusy4 = $FEFC18

.scope ReturnBusy4

;; There is no error.
PullPage = $FEFC19

;; Takes D off the stack.
PullPageWithError = $FEFC1C

;; Sets the size.
WithError = $FEFC1D

.endscope


;; Ends a function with 6 bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
Return6 = $FEFC23

.scope Return6

;; There is no error.
PullPage = $FEFC24

;; Takes D off the stack.
PullPageWithError = $FEFC27

;; Sets the size.
WithError = $FEFC28

.endscope


;; Ends a function with 6 bytes of parameters, and has the system be not busy again.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
ReturnBusy6 = $FEFC2E

.scope ReturnBusy6

;; There is no error.
PullPage = $FEFC2F

;; Takes D off the stack.
PullPageWithError = $FEFC32

;; Sets the size.
WithError = $FEFC33

.endscope


;; Ends a function with 8 bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
Return8 = $FEFC39

.scope Return8

;; There is no error.
PullPage = $FEFC3A

;; Takes D off the stack.
PullPageWithError = $FEFC3D

;; Sets the size.
WithError = $FEFC3E

.endscope


;; Ends a function with 8 bytes of parameters, and has the system be not busy again.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
ReturnBusy8 = $FEFC44

.scope ReturnBusy8

;; There is no error.
PullPage = $FEFC45

;; Takes D off the stack.
PullPageWithError = $FEFC48

;; Sets the size.
WithError = $FEFC49

.endscope


;; Ends a function with 10 bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
Return10 = $FEFC4F

.scope Return10

;; There is no error.
PullPage = $FEFC50

;; Takes D off the stack.
PullPageWithError = $FEFC53

;; Sets the size.
WithError = $FEFC54

.endscope


;; Ends a function with 10 bytes of parameters, and has the system be not busy again.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
ReturnBusy10 = $FEFC5A

.scope ReturnBusy10

;; There is no error.
PullPage = $FEFC5B

;; Takes D off the stack.
PullPageWithError = $FEFC5E

;; Sets the size.
WithError = $FEFC5F

.endscope


;; Ends a function with 12 bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
Return12 = $FEFC65

.scope Return12

;; There is no error.
PullPage = $FEFC66

;; Takes D off the stack.
PullPageWithError = $FEFC69

;; Sets the size.
WithError = $FEFC6A

.endscope


;; Ends a function with 12 bytes of parameters, and has the system be not busy again.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
ReturnBusy12 = $FEFC70

.scope ReturnBusy12

;; There is no error.
PullPage = $FEFC71

;; Takes D off the stack.
PullPageWithError = $FEFC74

;; Sets the size.
WithError = $FEFC75

.endscope


;; Ends a function with 14 bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
Return14 = $FEFC7B

.scope Return14

;; There is no error.
PullPage = $FEFC7C

;; Takes D off the stack.
PullPageWithError = $FEFC7F

;; Sets the size.
WithError = $FEFC80

.endscope


;; Ends a function with 14 bytes of parameters, and has the system be not busy again.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
ReturnBusy14 = $FEFC86

.scope ReturnBusy14

;; There is no error.
PullPage = $FEFC87

;; Takes D off the stack.
PullPageWithError = $FEFC8A

;; Sets the size.
WithError = $FEFC8B

.endscope


;; Ends a function with 16 bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
Return16 = $FEFC91

.scope Return16

;; There is no error.
PullPage = $FEFC92

;; Takes D off the stack.
PullPageWithError = $FEFC95

;; Sets the size.
WithError = $FEFC96

.endscope


;; Ends a function with 16 bytes of parameters, and has the system be not busy again.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
ReturnBusy16 = $FEFC9C

.scope ReturnBusy16

;; There is no error.
PullPage = $FEFC9D

;; Takes D off the stack.
PullPageWithError = $FEFCA0

;; Sets the size.
WithError = $FEFCA1

.endscope


;; Ends a function that made the system busy.
;; In: Y = the bytes of the parameters, and D is on the stack
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   WithError = X has the error
;;   ReturnGood = the system is not busy, and there is no error
;;   ReturnWithPage = the same, and X has the error
;;   ReturnToCaller = the same, with D off the stack
EndBusyCall = $FEFCA7

.scope EndBusyCall continued

;; Has the system be not busy again.
WithError = $FEFCAA

;; There is no error. Nothing in the ROM comes here.
ReturnGood = $FEFCB0

;; Takes D off the stack.
ReturnWithPage = $FEFCB3

;; Removes the parameters and returns.
ReturnToCaller = $FEFCB4

.endscope


;; Ends a function that made the system busy, with D off the stack.
;; In: Y = the bytes of the parameters
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   WithError = X has the error
EndBusyCallHere = $FEFCE4

.scope EndBusyCallHere

;; Has the system be not busy again.
WithError = $FEFCE7

.endscope


;; Ends a function without an error, with D off the stack.
;; In: Y = the bytes of the parameters
;; Out: A = 0, carry = clear
ReturnGoodHere = $FEFCED

;; AddToQueue: puts an element at the end of a queue. A queue has a header, the address of its first element, and each
;; element starts with the address of the next one, a word, and <HEARTBEAT_SIGNATURE>.
;; Out: A = 0, <ERROR_IN_QUEUE> or <ERROR_BAD_QUEUE_HEADER>, carry = set for an error
AddToQueue = $FEFCF2

;; DeleteFromQueue: takes an element out of a queue.
;; Out: A = 0, <ERROR_NOT_IN_QUEUE> or <ERROR_BAD_QUEUE_HEADER>, carry = set for an error
DeleteFromQueue = $FEFD3F

;; Looks for an element in a queue. The stack has room for the result, the element's address and the header's.
;; Out: the address of the link to the element on the stack, or of the last link, carry = set when it is not there
FindInQueue = $FEFD85

;; The bytes after the last one in use.
BankEnd = $FEFDBC

;; The first part of the sound of the credits, in Apple2gsSamples.asm.
CreditsSound1 = $FF1000

;; The second part.
CreditsSound2 = $FF1D00

;; The end of a function in the Scheduler's code: ToolReturn::WithError.
;; In: X = the error or 0, Y = the bytes of the parameters
ToolReturnWithError = $FFBF0B

;; Inherit: <Apple2gsFunctions:ReinstallAccessoriesEntry>
ReinstallAccessories = $FFC06E

