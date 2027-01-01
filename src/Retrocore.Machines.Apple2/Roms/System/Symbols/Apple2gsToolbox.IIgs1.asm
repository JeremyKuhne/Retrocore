; rom: $0000-$FFFF sha256=f0d79536988345c74190e0c178df1fef18cea0c2605c1ac78a0122cb4cf7c9e1
; bank: $FE
; a16: $0011-$0AF4
; a16: $0B32-$0C31
; a16: $0C59-$0E87
; a16: $1157-$4095
; a16: $40A6-$935D
; a16: $93C9-$94C8
; a16: $9586-$95A3
; a16: $9616-$9618
; a16: $967E-$975F
; a16: $9802-$9A1B
; a16: $9B7E-$9B80
; a16: $9BC4-$9BEB
; a16: $9C2C-$9C3F
; a16: $9DB4-$9F76
; a16: $9FCB-$9FEE
; a16: $A0D9-$A6B5
; a16: $A732-$A814
; a16: $A8FA-$A8FC
; a16: $A92D-$A932
; a16: $A9D2-$A9D4
; a16: $A9F7-$AA8B
; a16: $AAEF-$AAF1
; a16: $AB97-$ABB6
; a16: $ABF8-$AC06
; a16: $AC15-$AC67
; a16: $AD29-$AD40
; a16: $ADFD-$AE52
; a16: $AE65-$AF61
; a16: $B002-$B065
; a16: $B155-$B163
; a16: $B185-$B1D1
; a16: $B27E-$B2B6
; a16: $B3C2-$B3E8
; a16: $B555-$B733
; a16: $B797-$B7D4
; a16: $B81D-$B827
; a16: $B85B-$B964
; a16: $BA20-$C4FE
; a16: $C522-$C55F
; a16: $C5AD-$C5AF
; a16: $C60F-$C6BB
; a16: $C6E4-$D0A5
; a16: $D0E6-$D133
; a16: $D172-$D263
; a16: $D320-$E076
; a16: $E170-$E200
; a16: $E381-$E935
; a16: $EFF0-$EFF2
; a16: $F079-$F07F
; a16: $F18E-$F190
; a16: $F479-$F488
; a16: $F5B6-$F5C5
; a16: $F921-$F923
; i16: $0002-$90FC
; i16: $917B-$917D
; i16: $91D1-$92FA
; i16: $93B4-$9648
; i16: $969E-$A8DF
; i16: $A9C0-$AC78
; i16: $AD22-$B103
; i16: $B12D-$B150
; i16: $B1C4-$B506
; i16: $B536-$DF6B
; i16: $E1BC-$E1BE
; i16: $E3EC-$E97F
; i16: $EC1C-$EC38
; i16: $F0E4-$F110
; i16: $F179-$F17B
; i16: $F20C-$F20E
; i16: $F27A-$F27C
; i16: $F74E-$F750
; i16: $FF1F-$FFF0
; data: $012F-$01F2
; data: $0306-$0314
; data: $06FD-$0A64
; data: $0C79-$0DB2
; data: $0DF5-$0E04
; data: $0E1C-$0E27
; data: $16F4-$171B
; data: $218B-$21AA
; data: $21FC-$2205
; data: $38E3-$3902
; data: $396E-$398D
; data: $3AA5-$3BBC
; data: $4987-$49C6
; data: $4C3B-$523A
; data: $5390-$53AF
; data: $5DFD-$5E06
; data: $655D-$6562
; data: $660D-$6612
; data: $67EE-$67F3
; data: $69A9-$69B0
; data: $77E0-$8063
; data: $83E9-$84BC
; data: $8C0B-$8C12
; data: $900A-$90BD
; data: $953B-$9547
; data: $9928-$9963
; data: $9FA3-$9FC2
; data: $A747-$A7DA
; data: $ACD9-$ACF8
; data: $AE6D-$AEDC
; data: $B3EF-$B4E3
; data: $B829-$B847
; data: $BAA6-$BB6A
; data: $C727-$C7D2
; data: $D2BB-$D2EA
; data: $D332-$D3B7
; data: $D489-$D4C8
; data: $E49E-$E547
; data: $EF0B-$EF14
; data: $EFCE-$EFDE
; data: $F090-$F0B1
; data: $F942-$FCA7
; data: $FFF4-$FFFF
;; The names of the Apple IIgs's Toolbox, ROM 01, $0000-$FFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu W65C816

;; The style of a decform record for one digit before the point, and an exponent.
DECFORM_FLOATING = 0

;; The type of a device in a slot whose firmware has the entries for BASIC.
DEVICE_BASIC = 0

;; The high byte of an opword for each format: extended, 80 bits.
FORMAT_EXTENDED = 0

;; The kind for 1 to 64 bytes as they are.
PACKET_BYTES = 0

;; The operation of <SectRgn>, an offset in <RegionOperations>.
REGION_SECT = 0

;; The verb for a frame.
VERB_FRAME = 0

;; The command that reads a character.
COMMAND_READ = 1

;; The style of a decform record for a count of digits after the point.
DECFORM_FIXED = 1

;; The type of a device in a slot whose firmware has the entries for Pascal.
DEVICE_PASCAL = 1

;; The dispatcher's error for a tool set that is not there.
ERROR_NO_TOOL_SET = 1

;; The command that writes a character.
COMMAND_WRITE = 2

;; The type of a device with a program's driver in RAM.
DEVICE_RAM = 2

;; The dispatcher's error for a function that the set does not have.
ERROR_NO_FUNCTION = 2

;; What it returns for equal numbers.
RELATION_EQUAL = 2

;; The command that asks for the status.
COMMAND_STATUS = 3

;; Inherit: <Apple2gsMemory:ATTRIBUTE_PAGE>
ATTRIBUTE_PAGE = 4

;; The bit for <MouseInterrupt> when a button has changed.
MOUSE_BUTTON_CHANGED = 4

;; The verb for the caller's pattern.
VERB_FILL = 4

;; The bit of <VgcInterrupts> that turns the interrupt of the clock's second on.
VGC_SECOND_ENABLE = 4

;; The event for a window to draw.
EVENT_UPDATE = 6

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

;; The bits of the mouse's mode that <SetMouse> takes.
MOUSE_MODES = 15

;; The place of the offset of the font's widths, in words from here.
FONT_WIDTHS = 16

;; The place of the square of the width that the oval has, scaled, a number with 32 bits of fraction.
OVAL_SQUARE = 24

;; The vector's number for the update of the cursor, which <QDBootInit> sets to <MoveCursorAtInterrupt>.
VECTOR_CURSOR = 24

;; The place of what a step of the width by a pixel adds to the square.
OVAL_STEP = 32

;; The kinds of shapes, from the line on: bit 7 is 1 for shapes with the third region, bit 6 for ovals, arcs,
;; rounded rectangles and polygons.
SHAPE_LINE = 32

;; The flag of a command for a device whose type is <DEVICE_PASCAL>.
DRIVER_PASCAL = 64

;; The kind for a byte that repeats 3, 5, 6 or 7 times.
PACKET_REPEATED = 64

;; The most characters in the string of <FormatDecimal>.
MOST_CHARACTERS = 80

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

;; The value of <MouseSlot> without a mouse.
NO_MOUSE = 128

;; The kind for four bytes that repeat 1 to 64 times.
PACKET_FOURS = 128

;; Inherit: <Apple2gsMonitor:SPEED_FAST>
SPEED_FAST = 128

;; The argument flag of a function with two arguments.
TWO_ARGUMENTS = 128

;; The transfer of pixels.
SHAPE_PIXELS = 144

;; The place of the rotation of arcs.
PORT_ARC_ROTATION = 160

;; The kind for a byte that repeats 4 to 256 times, in fours.
PACKET_REPEATED_FOURS = 192

;; The argument flags of a function with three arguments.
THREE_ARGUMENTS = 192

;; The value of <SelectedItem> for Quit. 0 is the Control Panel, and the accessories follow from 1.
ITEM_QUIT = 255

;; The value of <AccessoriesShown> that lets the menu show.
NO_ACCESSORIES_SHOWN = 255

;; The version of the Tool Locator: 2.0.
LOCATOR_VERSION = 512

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

;; The bytes of a text page.
TEXT_PAGE_SIZE = 1024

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

;; The number of the Toolbox's call DisposeHandle.
TOOL_DISPOSE_HANDLE = 4098

;; The number of the Toolbox's call <SetVector>.
TOOL_SET_VECTOR = 4099

;; The number of the Toolbox's call GetHandleSize.
TOOL_GET_HANDLE_SIZE = 6146

;; The number of the Toolbox's call <GetNewID>.
TOOL_GET_NEW_ID = 8195

;; The exponent of 1 in a SANE extended number.
EXTENDED_EXPONENT_BIAS = 16383

;; The word after a region's line, and after its last line.
REGION_END = 16383

;; What a comparison returns in X for a source greater than the destination.
RELATION_GREATER = 16448

;; The Miscellaneous Tools' own ID, the first in the table.
MISCELLANEOUS_OWNER = 16641

;; Inherit: <Apple2gsMemory:ATTRIBUTE_LOCKED>
ATTRIBUTE_LOCKED = 32768

;; What it returns for a source less than the destination.
RELATION_LESS = 32896

;; The signature of a heartbeat task, and in ROM 03 of an element of a queue.
HEARTBEAT_SIGNATURE = 42330

;; The kind of an unpacked zero.
KIND_ZERO = 65535

;; The bank that the code runs in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = 16646144

;; The top of the part of the shape that is drawn, in the port's coordinates.
DrawTop = $00

.scope Random

;; The seed, <RandomSeed>, on this direct page.
Seed = $00

.endscope


;; The return addresses of the call to the tool set, and of the program's.
SaneReturns = $00

;; A record for the events that <StillDown> and <WaitMouseUp> look for, and a point.
ScratchEvent = $00

;; The height of the rectangle that is mapped to.
ToHeight = $00

.scope CallDriver

;; What <BasicOutput> had, while the error output has it.
OutputHook = $01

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

.scope DispatchTool

;; The work area pointer table, and then the tool set's work area.
WorkArea = $01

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

.scope Int2Dec

;; What is left of the number, and then the quotient.
Rest = $01

.endscope

.scope Int2Hex

;; What is left of the number.
Rest = $01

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

.scope PackBytes

;; The next byte to pack.
Source = $01

.endscope

.scope Random continued

;; The product of the seed's high word, and the high part of the low word's, on the stack.
HighProduct = $01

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

.scope TLBootInit

;; The address of the tool pointer table.
Tools = $01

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

.scope DrawPolygonLines

;; The address of the polygon.
PolygonData = $03

.endscope

.scope DropUserTools

;; The handle of the table of work areas.
Handle = $03

.endscope

.scope FrameRegion

;; The handle of a copy of the region without the frame, and then of the frame.
Inner = $03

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

.scope CallMouse

;; The address of the routine's offset, and then of the routine less one, for the rts.
Place = $05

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

.scope Long2Dec continued

;; The remainder.
Digit = $05

.endscope

.scope Munger continued

;; The bytes to look for, and later the text's end or the bytes to its place.
Target = $05

.endscope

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

.scope TLBootInit continued

;; The handle of the system's work area pointer table, and then its address.
Table = $05

.endscope

.scope UnPackBytes continued

;; Where the next byte goes.
Place = $05

.endscope


;; The program's direct page.
CallerDirectPage = $06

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

.scope UnionRect

;; The address of the result.
Result = $07

.endscope


;; The program's data bank, in both bytes.
CallerDataBank = $08

.scope DispatchTool continued

;; The address of <Return>, less one, for the rtl of the function. The entries for glue do not have it.
ReturnAddress = $08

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

.scope GetMasterSCB

;; The mode.
Result = $09

.endscope

.scope GetMouseClamp

;; Y's high limit.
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

.scope SetArcRot

;; The value.
NewValue = $09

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

.scope SetMasterSCB

;; The mode.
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


;; The opword of the call: the operation in the low byte, and formats in the high byte.
Opword = $0A

;; The program's ID, for the memory that QuickDraw II takes.
QuickDrawOwner = $0A

.scope ReadAsciiTime continued

;; Where the characters go.
Buffer = $0A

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

.scope DrawText continued

;; The address of the text.
GivenText = $0B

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

;; Y's low limit.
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


;; "C": the address of the number that the operation changes, or of the decform record.
DestinationAddress = $0C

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

.scope CopyRgn continued

;; The handle of the region.
SourceRegion = $0D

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

.scope GetColorTable continued

;; The number of the screen's table.
Number = $0D

.endscope

.scope GetMouseClamp continued

;; X's high limit.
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

.scope ReadTimeHex continued

;; The result's year, from 1900.
Year = $0E

.endscope

.scope SetInputDevice continued

;; <DEVICE_BASIC>, <DEVICE_PASCAL> or <DEVICE_RAM>. The code does not check it.
Type = $0E

.endscope

.scope WriteTimeHex continued

;; The year, from 1900.
Year = $0E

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

;; X's low limit.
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


;; "B": the address of the number that the operation reads.
SourceAddress = $10

.scope StatusID continued

;; The ID.
Tag = $10

.endscope

.scope WriteTimeHex continued

;; The month, from 0.
Month = $10

.endscope

.scope Dec2Int continued

;; The text's length.
Length = $11

.endscope

.scope Dec2Long continued

;; The text's length.
Length = $11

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

.scope Int2Dec continued

;; The text's length.
Length = $11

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

.scope ScalePt continued

;; The address of the rectangle that gives the old size.
SourceRectangle = $11

.endscope

.scope ScrollRect continued

;; The address of the rectangle.
GivenRectangle = $11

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

;; "A": the address of the decimal record.
DecimalAddress = $14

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

;; The address of the program's halt handler, or 0.
HaltVector = $18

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


;; The environment word: the rounding direction, the exceptions so far, the rounding precision and the halts.
Environment = $1C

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


;; The exceptions of this call.
PendingExceptions = $1E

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

;; What the call returns in X. Its high byte is also the low byte of Y.
PendingX = $20

;; The line below the port's rectangle.
PortBottom = $20

.scope Munger continued

;; The count of the new bytes.
NewSize = $21

.endscope

.scope SetTSPtr continued

;; Bit 15 for a user's tool set.
UserOrSystem = $21

.endscope

.scope UnPackBytes continued

;; The address of the pointer to their place.
PointerAddress = $21

.endscope


;; The events that <PostEvent> takes, a bit each.
EventMask = $22

;; The high byte of what the call returns in Y.
PendingY = $22

;; The column right of the port's rectangle.
PortRight = $22

.scope Munger continued

;; The new bytes.
New = $23

.endscope

.scope PackBytes continued

;; The address of the count of bytes to pack.
SizeAddress = $23

.endscope

.scope BinaryToDecimal

;; The offset after the last digit in the record; the bits of a word before that; the power of ten for
;; <ScaleByTen>.
LastPlace = $24

.endscope

.scope CompareNumbers

;; The destination's rank; then the last word of the longer number.
Rank = $24

.endscope


;; The Monitor's cursor column, in page zero.
CursorColumn = $24

.scope DecimalToBinary

;; The offset of a digit in the record; the power of ten for <ScaleByTen>.
DigitPlace = $24

.endscope

.scope DivideNumbers

;; The last 16 bits of the quotient.
QuotientBits = $24

.endscope

.scope FindRemainder

;; The last bits of the quotient, with one for the rounding.
QuotientBits = $24

.endscope

.scope FindSquareRoot

;; The bit of the root in work.
RootBit = $24

.endscope

.scope GetPowerOfTen

;; The power, times 2.
TwicePower = $24

.endscope

.scope GuessExponent

;; Log10(2).
Factor = $24

.endscope

.scope MultiplyNumbers

;; A word of the source.
SourceWord = $24

.endscope


;; The address of the current port.
Port = $24

;; The handle of the queue.
QueueHandle = $24

.scope RoundResult

;; Not 0 for a rest of a half or more.
HalfBit = $24

.endscope

.scope RoundToInteger

;; Not 0 for a fraction of a half or more.
HalfBit = $24

.endscope

.scope ScaleByTen

;; The power of ten, with its sign.
Power = $24

.endscope


;; A word that means something else in each routine.
Scratch0 = $24

;; The Monitor's cursor row, in page zero.
CursorRow = $25

.scope UnPackBytes continued

;; The bytes of the packets.
PacketsSize = $25

.endscope

.scope AddNumbers

;; The offset of the last word to keep of the smaller number.
LastWord = $26

.endscope

.scope BinaryToDecimal continued

;; The bits still to do.
BitsLeft = $26

.endscope

.scope DecimalToBinary continued

;; The offset of the last digit.
LastDigit = $26

.endscope

.scope DivideNumbers continued

;; The whole words of the quotient still to find.
WordsLeft = $26

.endscope

.scope GuessExponent continued

;; The exponent for the base 2, and a copy for its sign.
BinaryExponent = $26

.endscope

.scope MultiplyNumbers continued

;; Half the offset of the product's last word.
LongestShift = $26

.endscope

.scope RoundResult continued

;; Not 0 for an odd last bit.
OddBit = $26

.endscope

.scope RoundToInteger continued

;; Not 0 for an odd integer.
OddBit = $26

.endscope


;; Another.
Scratch1 = $26

.scope ShiftResultDown

;; The offset of the last word to keep.
LastWord = $26

.endscope

.scope Munger continued

;; The count of the bytes to look for.
TargetSize = $27

.endscope

.scope PackBytes continued

;; The address of the pointer to them.
PointerAddress = $27

.endscope

.scope UnPackBytes continued

;; The packets.
Packets = $27

.endscope

.scope BinaryToDecimal continued

;; The words of the decimal number, less one.
LastPair = $28

.endscope

.scope DecimalToBinary continued

;; Bit 15 is 1 when a word has its four digits.
NanBits = $28

.endscope

.scope DivideNumbers continued

;; The bits of the last word.
BitsLeft = $28

.endscope


;; The bytes of the widest image, which gives the size of the masks.
MaximumWidth = $28

;; The address of the queue.
Queue = $28

.scope RoundResult continued

;; Not 0 for bits below the half.
LowRest = $28

.endscope


;; Another.
Scratch2 = $28

.scope ShiftResultDown continued

;; The bits that go into the highest word.
HighWord = $28

.endscope

.scope Munger continued

;; Those bytes, or 0 to replace the first bytes of the text.
TargetAddress = $29

.endscope

.scope BinaryToDecimal continued

;; The bits of the last word, less one.
LastBits = $2A

.endscope

.scope DrawTextBuffer

;; The offset of the next word in the image.
ImagePlace = $2A

.endscope

.scope FindRemainder continued

;; The last bits of the rounded quotient.
Quotient = $2A

.endscope

.scope GuessExponent continued

;; The highest word of the significand.
Fraction = $2A

.endscope

.scope RoundResult continued

;; The offset of the format's last word.
NewLast = $2A

.endscope

.scope RoundToInteger continued

;; The bit of the units in its word.
UnitBit = $2A

.endscope


;; Another.
Scratch3 = $2A

.scope ShiftResultDown continued

;; Not 0 for bits that went out with a word.
Rest = $2A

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

.scope BinaryToDecimal continued

;; The words of the integer still to do.
WordsLeft = $2C

.endscope

.scope DrawTextBuffer continued

;; The offset of the next word in the text buffer.
BufferPlace = $2C

.endscope


;; The count of the queue's entries.
QueueCount = $2C

.scope ScaleByTen continued

;; The power with the other sign.
OtherPower = $2C

.endscope


;; Another.
Scratch4 = $2C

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

;; The format of the number in work, times 2: <FORMAT_EXTENDED> and the others.
Format = $2E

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

;; The format of the destination, times 2.
DestinationFormat = $30

.scope DrawTextBuffer continued

;; The mode of the text. Bit 15 turns the text buffer over.
TextMode = $30

.endscope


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

;; The source's format during a start, and the format that sets the precision during rounding.
KeptFormat = $32

;; Not 0 while only the mouse events of <WantedButton> count.
OneButton = $32

.scope RoundResult continued

;; The format that sets the precision, times 2.
PrecisionFormat = $32

.endscope

.scope ScaleByTen continued

;; The rounding direction and the signs of the power and of the number, times 2.
Direction = $32

.endscope


;; The offset of the last word that an addition or a multiplication may keep.
LongestLast = $34

.scope NextAfter

;; The rounding direction.
KeptDirection = $34

.endscope

.scope TruncateOperation

;; The rounding direction.
KeptDirection = $34

.endscope


;; The button that <StillDown> and <WaitMouseUp> have as their parameter.
WantedButton = $34

.scope Munger continued

;; The caller's result: -1 when the bytes are not in the text.
Result = $35

.endscope


;; The hook of the Monitor's character output.
BasicOutput = $36

;; The operation: the low 5 bits of the opword.
Operation = $36

;; Not 0 when a switch event is waiting.
SwitchPending = $36

;; The hook of the Monitor's character input.
BasicInput = $38

;; Not 0 when the Window Manager uses the Event Manager.
HaveWindows = $38

;; What to do with a shape: <VERB_FRAME> to <VERB_FILL>. For text, what the characters come from.
Verb = $38

;; Always 0 here, for additions of a carry alone.
Zero = $38

;; The kind of the destination's number: <KIND_ZERO> and the others, or 0 or 1 for a number.
DestinationKind = $3A

;; The kind of shape, <SHAPE_LINE> to <SHAPE_PIXELS>.
Shape = $3A

;; Not 0 for <GetNextEvent>, and 0 for <EventAvail>.
TakeEvent = $3A

;; A handle for <GetFromHandle>, or the address of a table, in the direct page.
DeskHandle = $3C

;; Its sign: 1 for minus.
DestinationSign = $3C

;; The handle of the memory for the masks and the scans of the regions.
MaskHandle = $3C

;; Not 0 for <GetOSEvent>, and 0 for <OSEventAvail>.
TakeEntry = $3C

;; Its exponent, with <EXTENDED_EXPONENT_BIAS> added.
DestinationExponent = $3E

;; Not 0 when there is a mouse.
HaveMouse = $3E

;; The address from <GetFromHandle>, in the direct page.
DeskPointer = $40

;; The line that is drawn.
LineNumber = $40

;; Not 0 when <MouseTask> reads the mouse, because it has no interrupts here.
MousePolled = $40

;; The offset of its last word that is not 0, or a negative number.
DestinationLast = $42

;; The program's handler of the mouse's interrupt.
OldMouseHandler = $42

;; The shift of the pixels, or of a pattern.
PixelShift = $42

;; The kind of the source's number.
SourceKind = $44

;; The handle of the text buffer.
TextBufferHandle = $44

;; The program's handler of the keyboard's interrupt.
OldKeyboardHandler = $46

;; Its sign.
SourceSign = $46

;; Its exponent.
SourceExponent = $48

;; The words of a line of the text buffer.
TextBufferWords = $48

;; The program's handler of Control-Apple-Escape.
OldDeskHandler = $4A

;; The lines of the text buffer.
TextBufferLines = $4A

;; The address of the mask of one line of the image: bits that are 1 may change.
PixelMask = $4C

;; The offset of its last word that is not 0.
SourceLast = $4C

;; The program's handler of the keyboard buffer's flush.
OldFlushHandler = $4E

;; The kind of the result.
ResultKind = $4E

;; The lines of a new text buffer.
NewBufferLines = $50

;; The handle of the first region: the port's clipping region, or a region that a call works on.
RegionA = $50

;; Its sign.
ResultSign = $50

;; Negative when the cursor moves at a scan line's interrupt.
CursorInterrupts = $52

;; The width of a new text buffer, in pixels.
NewBufferWidth = $52

;; The program's handler of vertical blanking.
OldBlankHandler = $52

;; Its exponent.
ResultExponent = $52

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

;; The offset of its last word that is not 0.
ResultLast = $56

.scope BinaryToDecimal continued

;; The decimal number, two digits a byte, lowest first.
DecimalPairs = $58

.endscope


;; The destination's significand.
DestinationSignificand = $58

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

;; The function: half its opword.
FunctionIndex = $62

;; Not 0 when the caller's record keeps what it has if there is no event.
KeepRecord = $62

;; <TWO_ARGUMENTS> and <THREE_ARGUMENTS>.
ArgumentFlags = $63

;; The left edge of the cursor on the screen.
CursorLeft = $64

;; The address of the second region.
RegionBData = $64

;; Exceptions for the calls that test and set them.
TestedExceptions = $64

;; The program's environment.
CallerEnvironment = $66

;; The line below the cursor.
CursorBottom = $66

;; The column right of the cursor.
CursorRight = $68

;; The place where the arithmetic keeps the program's environment.
KeptEnvironment = $68

;; The address of the second region's scan.
ScanB = $68

;; The class of the second argument.
ClassOfY = $6A

;; The mode of the screen for the cursor.
CursorScb = $6A

;; Its sign, in bit 7.
SignOfY = $6B

;; The class of the first argument, or of the rate.
ClassOfX = $6C

;; The address of the cursor's record.
CursorRecord = $6C

;; The address of the second region's mask.
MaskB = $6C

;; Its sign, in bit 7.
SignOfX = $6D

;; The code of a NaN result.
NanCode = $6E

;; The sign of a NaN result: not 0 for minus.
NanSign = $6F

;; The addresses of the image and of the mask for each place of a pixel in a word, eight pairs.
CursorImages = $70

;; The address of the font's record, the part that the IIgs adds.
FontHead = $70

;; The integer power of <PowerOfInteger>.
IntegerPower = $70

;; The handle of the third region: a shape, or the mask that a program gives for its pixels.
RegionC = $70

;; The source's significand.
SourceSignificand = $72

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

.scope EvaluatePolynomial

;; The address of the variable.
Variable = $7C

.endscope


;; The address of the table of places in the font's image, less what the first character's offset adds.
FontPlaces = $7C

;; Whether the columns so far are inside the first line's region, or outside for a union. Not 0 keeps the second
;; line's columns.
InsideA = $7C

;; The address of the third region's mask.
MaskC = $7C

;; The address of a number, for a call. The low byte also holds an operation.
ValuePlace = $7C

;; The same for the second line, but outside for a difference.
InsideB = $7E

.scope EvaluatePolynomial continued

;; The address of the next coefficient.
Coefficient = $7F

.endscope


;; The address of another number, or of a polynomial.
OtherPlace = $7F

;; Not 0 when a window waits for its activate event. The Window Manager sets this and the rest.
ActivatePending = $80

;; The address of the table of offsets and widths.
FontWidths = $80

.scope FormatDecimal

;; The decform record's style, in its low byte: 0 is the floating one. The return address passes through here
;; first.
Style = $80

.endscope


;; The column where the last span ends.
LastEnd = $80

.scope ScanDecimal

;; The address of the flag for a string that is a number, or the start of one.
ValidAddress = $80

.endscope


;; The address of the region of the scan at work.
ScanRegion = $80

.scope FormatDecimal continued

;; The digits that the decform record asks for.
Digits = $81

.endscope


;; The first argument, and the result.
ArgumentX = $82

;; Not 0 when a window waits for its deactivate event.
DeactivatePending = $82

.scope FormatDecimal continued

;; The address of the string.
StringAddress = $82

.endscope


;; The window to activate.
ActiveWindow = $84

;; The lines above the base line.
FontAscent = $84

;; The address of the scan at work.
Scan = $84

.scope ScanDecimal continued

;; The address of the decimal record.
RecordAddress = $84

.endscope


;; The bytes of a line of the font's image.
FontRowBytes = $86

.scope FormatDecimal continued

;; The address of the decimal record; later that of the digits, less one. The exponent as a decimal number uses it
;; last.
RecordAddress = $86

.endscope


;; The first character of the font.
FirstCharacter = $88

;; The window to deactivate.
InactiveWindow = $88

.scope ScanDecimal continued

;; The address of the index.
IndexAddress = $88

.endscope


;; The address of the mask of the scan at work.
ScanMask = $88

.scope FormatDecimal continued

;; The address of the decform record, before the record's copy.
DecformAddress = $8A

;; The record's sign.
RecordSign = $8A

.endscope


;; The last character of the font.
LastCharacter = $8A

.scope FormatDecimal continued

;; Negative while zeros at the front of an exponent are left out.
ZerosSkipped = $8B

.endscope


;; How far a character may reach to the left of its place, 0 or negative.
FontKern = $8C

.scope FormatDecimal continued

;; The record's exponent.
RecordExponent = $8C

.endscope


;; The word of that window with its kind in bit 15.
InactiveKind = $8C

;; The result's significand.
ResultSignificand = $8C

.scope ScanDecimal continued

;; The address of the string.
StringAddress = $8C

.endscope


;; The address of the next word of the region of the scan at work.
ScanPlace = $8C

.scope FormatDecimal continued

;; The count of the record's digits still to do.
RecordLength = $8E

.endscope


;; The offset of the missing character in the font's tables.
MissingIndex = $8E

.scope FormatDecimal continued

;; The record's first digit.
FirstDigit = $8F

.endscope

.scope ScanDecimal continued

;; The address of the count of digits in the record.
LengthAddress = $90

.endscope


;; The left edge of the part of the line that the scan looks at.
ScanLeft = $90

;; The place of the next character: a bit of the text buffer, or a column of the port.
TextPlace = $90

;; The column right of that part.
ScanRight = $92

;; The place of the first character.
TextStart = $92

;; The left edge of the image, for the scan.
ScanBoundsLeft = $94

;; The fraction of a pixel that the characters' widths have added up to.
WidthFraction = $94

;; The second argument.
ArgumentY = $96

;; The bits of the first word of a span.
ScanFirstBits = $96

;; The place where the text leaves the clip.
TextLimit = $96

;; The place of a character's image.
CharacterPlace = $98

;; The bits of the last word of a span.
ScanLastBits = $98

;; A word of a character's image.
CharacterBits = $9A

;; The offset of the first word of a span.
ScanFirst = $9A

;; The offset of the first word of a character's image.
CharacterFirst = $9C

;; The offset of the last word of a span.
ScanLast = $9C

;; The most pixels that a character may reach.
CharacterReach = $9E

;; How many of the regions have another mask than in the line before.
ScansChanged = $9E

;; The rate of <Compound> and <Annuity>. For the others a copy of the first argument.
ArgumentRate = $A0

;; The column of the port at the text buffer's left edge, less the edge's place.
BufferLeft = $A0

;; The bits of the first word of a line that belong to the shape.
FirstBits = $A0

.scope ScanDecimal continued

;; The index of the next character.
ScanIndex = $A0

.endscope


;; The line of the port above the text buffer's first line.
BufferTop = $A2

;; The bits of the last word of a line that belong to the shape.
LastBits = $A2

.scope ScanDecimal continued

;; The index of the last place where a number ended, or $FFFF while every place is good.
GoodIndex = $A2

.endscope


;; The bits of the first word of a character's image.
CharacterFirstBits = $A4

;; How many of the regions are not rectangles. For 0, the clip is a rectangle and there is no mask.
RegionsClip = $A4

.scope ScanDecimal continued

;; The length of a Pascal string.
StringLength = $A4

;; The code of a NaN.
CodeRead = $A5

.endscope


;; The bits of the last word of a character's image.
CharacterLastBits = $A6

;; The count of decimal digits.
DigitCount = $A6

;; A word of the mask of the image.
MaskBits = $A6

.scope ScanDecimal continued

;; Not 0 after a digit.
HaveDigit = $A6

.endscope


;; The top of the shape, or a corner of it.
ShapeTop = $A6

.scope ScanDecimal continued

;; 1 when the string ended before anything wrong.
IsValid = $A7

.endscope


;; The left edge of the clip, with room for a character that reaches into it.
ClipLeft = $A8

;; The guess at a number's exponent for the base 10.
DecimalExponent = $A8

;; What the image keeps of a word.
KeptBits = $A8

.scope ScanDecimal continued

;; Not 0 for a negative exponent.
ExponentIsNegative = $A8

.endscope


;; The left edge of the shape.
ShapeLeft = $A8

.scope ScanDecimal continued

;; The bytes of return addresses to take off at the string's end.
BytesToDrop = $A9

.endscope


;; The address of the first argument in the program, where the result goes.
ArgumentAddress = $AA

;; The right edge of the clip, with room for a character that reaches into it.
ClipRight = $AA

;; The offset of the first word in a line of the source.
FirstSource = $AA

;; The power of ten that a number needs.
PowerOfTen = $AA

.scope ScanDecimal continued

;; The count of digits in the record.
DigitsKept = $AA

.endscope


;; The line below the shape.
ShapeBottom = $AA

.scope ScanDecimal continued

;; The exponent in the string.
ExponentRead = $AB

.endscope


;; The style of the decform record: <DECFORM_FLOATING> or <DECFORM_FIXED>.
DecformStyle = $AC

;; The offset of the last word in a line of the source.
LastSource = $AC

;; The column of the pen.
PenLeft = $AC

;; The column right of the shape.
ShapeRight = $AC

;; The address of another argument.
OtherAddress = $AD

.scope ScanDecimal continued

;; What the place of the point and the digits left out add to the exponent.
PointMoves = $AD

.endscope


;; The address of the text buffer.
BufferData = $AE

;; The digits that the decform record asks for.
DecformDigits = $AE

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

.scope ScanDecimal continued

;; A part of a number in work.
ReadPart = $AF

.endscope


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

;; The bytes from <ClassOfY> to <SignOfX> as they were before the call.
KeptClasses = $B0

;; The number of a decimal conversion, while a power of ten is made: its kind.
KeptKind = $B0

;; The left edge of the frame, or the column where a line starts.
OuterLeft = $B0

.scope ScanDecimal continued

;; Not 0 for a Pascal string.
IsPascalString = $B0

.endscope


;; The offset of the source's word.
SourceIndex = $B0

;; The column where it starts.
StartLeft = $B0

;; The address of a line of the text buffer.
BufferLine = $B2

;; The line where it ends.
EndTop = $B2

;; Its sign.
KeptSign = $B2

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

;; Its exponent.
KeptExponent = $B4

;; The line of the oval's center.
MiddleLine = $B4

;; The column right of the frame, or the column where a line ends.
OuterRight = $B4

;; The logarithm or the power inside another function.
PowerPart = $B4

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


;; The offset of its last word.
KeptLast = $B8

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

;; The power of ten as far as it goes: its kind.
PowerKind = $BA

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

;; Its sign.
PowerSign = $BC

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

.scope AddNumbers continued

;; The exponent of the greater number less that of the smaller one.
ExponentDifference = $BE

.endscope


;; The background's color, for a whole word.
BackColor = $BE

;; The address of the line of the mask.
MaskLine = $BE

;; Its exponent. Shifts use this for their count.
PowerExponent = $BE

.scope RoundToInteger continued

;; The offset of the word with the units; before that the exponent.
UnitWord = $BE

.endscope

.scope ShiftResultDown continued

;; The count of bits.
ShiftCount = $BE

.endscope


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

.scope RoundToInteger continued

;; The high word of the exponent: negative for a number less than 1.
LargeExponent = $C0

.endscope


;; A word for the image.
TextBits = $C0

.scope BinaryToDecimal continued

;; The offset of the next word of the integer.
NextOffset = $C2

.endscope


;; The bits that the source's word before leaves for this word.
CarriedBits = $C2

;; The line of the hot spot in the cursor.
HotLine = $C2

;; What the image keeps of a word.
OldBits = $C2

;; The offset of its last word.
PowerLast = $C2

;; What the image keeps of a word.
TextKeptBits = $C2

;; The operand number of a polynomial, or the environment.
PolynomialPlace = $C3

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


;; The significand of the number.
KeptSignificand = $C4

;; The bits that this word leaves for the next one.
NextCarriedBits = $C4

;; How many points there are.
PointCount = $C4

.scope RectInRgn continued

;; The bytes of the bits.
BitsSize = $C4

.endscope


;; A power of two, for a scale.
ScalePower = $C5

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

;; A number in work.
Term1 = $C7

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


;; Another.
Term2 = $D1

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

;; Another.
Term3 = $DB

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


;; The line below it.
FromBottom = $DE

;; Half of <LineSlope>.
HalfSlope = $DE

;; The width of the text.
MeasuredWidth = $DE

;; The significand of the power.
PowerSignificand = $DE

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

;; Another.
Term4 = $E5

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

;; The address of the number that a polynomial or a scale works on. <SANEElems816> has the return addresses here
;; before.
ChangedPlace = $EF

.scope EvaluatePolynomial continued

;; The address of the value.
Value = $EF

.endscope

.scope FinishFunction

;; The lowest word of the return addresses.
ReturnLowest = $EF

.endscope

.scope SANEElems816

;; The highest word of the return addresses.
ReturnHigh = $EF

.endscope


;; The port's extra width of a character, a fixed-point number.
CharacterExtra = $F0

;; The line of the point.
MapLine = $F0

;; The top of the part that the drawing and the cursor share.
SharedTop = $F0

;; The column right of the arc on this line. Before that: the angle where the arc ends, and the line below the hole.
SpanEnd = $F0

.scope SANEElems816 continued

;; The word below.
ReturnMiddleWord = $F1

.endscope

.scope EvaluatePolynomial continued

;; The count of the terms still to add.
TermsLeft = $F2

.endscope


;; The left end of the hole on this line. Before that: the left edge of the hole, and the column of the oval's
;; center.
HoleStart = $F2

;; The column of the point.
MapColumn = $F2

;; The bits of an integer power still to do.
PowerLeft = $F2

;; The left edge of that part.
SharedLeft = $F2

;; The offset of the next column of the first line.
SourcePlace = $F2

.scope FinishFunction continued

;; The highest word.
ReturnHighest = $F3

.endscope

.scope SANEElems816 continued

;; The lowest word.
ReturnLow = $F3

.endscope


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

;; The quarter turns of an angle, or what an arctangent still has to do.
TurnQuarter = $F4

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

;; The frame's top row.
FrameTop = $E01D78

;; The last row that Quit can have.
QuitRowLimit = $E01D7A

;; The count of the accessories.
AccessoryCount = $E01D7C

;; The column of the frame's left side.
SideLeft = $E01D7E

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
CursorCharacter = $E10134

;; Inherit: <Apple2gsMonitor:ProgramSpeed>
ProgramSpeed = $E10137

;; The heartbeat task that jumps to <KeyboardTask>.
KeyboardHeartBeat = $E1014C

;; Where a function of a tool set ends that made the system busy: it has the system be not busy again, and goes on as
;; <ToStrip>.
;; In: X = the error or 0, Y = the bytes of the parameters
ToBusyStrip = $E10180

;; Where a function of a tool set ends: it moves the two return addresses over the parameters.
;; In: X = the error or 0, Y = the bytes of the parameters
ToStrip = $E10184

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

;; Starts the Toolbox: sets its vectors, the Tool Locator's tables, and boots the tool sets that are in the ROM. The
;; firmware calls it as the machine starts. Far: a jsl calls it.
;; Out: carry = set when the Toolbox did not start, A = 8 bits wide, X = 8 bits wide
StartRomTools = $FE0000

.scope StartRomTools

;; Returns with carry.
Return = $FE004E

.endscope


;; What <ToolDispatcher>, <ToolDispatcherFromGlue>, <UserToolDispatcher> and <UserToolDispatcherFromGlue> get at the
;; start.
DispatcherVectors = $FE0051

;; What <ToBusyStrip> and <ToStrip> get at the start: the second has the jump alone.
ReturnVectors = $FE0061

;; Goes to a function of a user's tool set, from code that was called with a jsl itself: a second return address is on
;; the stack already.
;; In: X = the function's number in the high byte, the tool set's in the low byte
;; Out: A = the low word of the set's work area, Y = the high word, X = the number
DispatchUserToolFromGlue = $FE0069

;; Goes to a function of a user's tool set.
;; In: X = the function's number in the high byte, the tool set's in the low byte
;; Out: A = the low word of the set's work area, Y = the high word, X = the number
;; Entry:
;;   LoadTables = takes the user's tables, for code that was called with a jsl itself
DispatchUserTool = $FE0075

.scope DispatchUserTool

;; Takes the user's tables.
LoadTables = $FE0089

.endscope


;; Goes to a function of a system tool set, from code that was called with a jsl itself: a second return address is on
;; the stack already.
;; In: X = the function's number in the high byte, the tool set's in the low byte
;; Out: A = the low word of the set's work area, Y = the high word, X = the number
DispatchToolFromGlue = $FE00A3

;; Goes to a function of a system tool set. The function gets two return addresses on the stack,
;; <DispatchTool::Return>'s and the caller's, and the caller's parameters are above them.
;; In: X = the function's number in the high byte, the tool set's in the low byte
;; Out: A = the low word of the set's work area, Y = the high word, X = the number
;; Entry:
;;   LoadTables = takes the system's tables, for code that was called with a jsl itself
;;   FindFunction = finds the function in the tables that <DispatchTool::Functions> and <DispatchTool::WorkArea> have
DispatchTool = $FE00AF

.scope DispatchTool continued

;; Takes the system's tables.
LoadTables = $FE00C3

;; Finds the tool set, and then the function.
FindFunction = $FE00DB

;; Returns to the program. A function comes back here.
Return = $FE012E

.endscope


;; The tool pointer table: the count of its entries with this one, and the address of the function pointer table of
;; each tool set.
RomToolSets = $FE012F

;; The functions of the Tool Locator, tool set 1: the count of entries with this one, and each function's address less
;; one.
LocatorFunctions = $FE01B3

;; The byte after <RomToolSets>.
RomToolSetsEnd = $FE01B3

;; The byte after <LocatorFunctions>.
LocatorFunctionsEnd = $FE01EB

;; The function pointer table of a tool set that is not there: a count of 0.
NoFunctions = $FE01EB

;; The user's tool pointer table before a program has a tool set of its own: only the count of its entries.
NoUserTools = $FE01EF

;; TLBootInit: starts the Memory Manager, makes the tables of work areas, and boots the other tool sets.
;; Out: A = 0 or the first error, X = the same, carry = set for an error
TLBootInit = $FE01F3

;; Makes the user's work area pointer table, with one entry.
;; Out: carry = set for an error, A = the error then
MakeUserWorkAreas = $FE0286

;; TLShutDown: ends the program's use of the Toolbox, which drops the user's tool sets. The function at the start of a
;; program, `TLStartUp`, does the same.
;; Out: A = 0, carry = clear
TLShutDown = $FE02B6

;; TLReset: resets the tool sets. When one has an error the Toolbox boots again, and the machine stops with
;; <ResetFailed>.
;; Out: A = 0, carry = clear
TLReset = $FE02BC

;; The text before the error's number when <TLReset> fails, with its length.
ResetFailed = $FE0306

;; TLStatus: puts "true" in the caller's result, as the Tool Locator is always active. A bug of Apple's in ROM 00: it
;; goes a byte too low, over the bank of the return address, so the return goes to bank $FF.
;; Out: A = 0, carry = clear
;; Entry:
;;   SetResult = puts A there
TLStatus = $FE0315

.scope TLStatus

;; Puts A in the caller's result.
SetResult = $FE0318

.endscope


;; TLVersion: puts the version, <LOCATOR_VERSION>, in the caller's result.
;; Out: A = 0, carry = clear
TLVersion = $FE031D

;; Forgets the user's tool sets: frees their tool pointer table, and cuts their work area pointer table to one entry.
;; In ROM 03 it is the end of <TLShutDown>, and ends the call.
;; Out: A = 16 bits wide
DropUserTools = $FE0322

;; GetTSPtr: puts the address of a tool set's function pointer table in the caller's result.
;; Out: A = 0, carry = clear
GetTSPtr = $FE03B0

;; SetTSPtr: gives a tool set a function pointer table, and calls its boot function. The first time it makes a copy of
;; the tool pointer table in RAM, and it makes the tables larger for a number past their end.
;; Out: A = 0, carry = clear
SetTSPtr = $FE03E5

;; Makes <SetTSPtr>'s table in RAM the tool pointer table.
SetToolTable = $FE04E0

;; Makes both of <SetTSPtr>'s tables large enough for its tool set. The new entries have <NoFunctions> and no work
;; area.
GrowTables = $FE04FF

;; GetFuncPtr: puts a function's entry of its function pointer table, its address less one, in the caller's result.
;; Out: A = 0 or the error, carry = set for an error
GetFuncPtr = $FE05E8

;; GetWAP: puts the address of a tool set's work area in the caller's result.
;; Out: A = 0, carry = clear
GetWAP = $FE064D

;; SetWAP: gives a tool set a work area.
;; Out: A = 0 or the error, carry = set for an error
SetWAP = $FE0682

;; Asks the Memory Manager for a locked block for a table.
;; In: A = its size
;; Out: carry = set for an error, A = the error then. In ROM 01 X = the handle's low word and Y = its high word, and in
;;   ROM 03 A = its low word and X = its high word
MakeTable = $FE06E5

;; The functions of QuickDraw II: the count of entries with this one, and each function's address less one. Those of
;; pictures are vectors, which tool set 18 sets, the auxiliary part of QuickDraw II.
QuickDrawFunctions = $FE06FD

;; QDBootInit: sets the vector of the cursor's update, and copies <VectorImage> to <QuickDrawVectors>.
;; Out: A = 0, carry = clear
QDBootInit = $FE0A65

;; The byte after <QuickDrawFunctions>.
QuickDrawFunctionsEnd = $FE0A65

;; QDStartUp: starts QuickDraw II for a program: takes the screen's memory, turns the super high-resolution screen on,
;; clears it, and makes the first port, the cursor and the memory for text and for masks.
;; Out: A = 0 or the error, carry = set for an error
QDStartUp = $FE0A91

;; Finds the size of the memory for the masks: three masks with a bit for each pixel, which have half the bytes of the
;; image's line, a mask of the pixels as wide as the line, and three scans.
;; In: A = the bytes of the widest image
;; Out: A = the size
FindMaskSize = $FE0BD0

;; QDShutDown: disposes of all that <QDStartUp> made, and turns the super high-resolution screen off. In ROM
;; 03 the fast font stays for the next start, but it may be purged. When QuickDraw II has not started, there is no error
;; after ROM 00.
;; Out: A = 0, carry = clear
QDShutDown = $FE0BE0

;; QDVersion: puts the version in the caller's result.
;; Out: A = 0, carry = clear
QDVersion = $FE0C50

;; Gives QuickDraw II's version, through <ReadVersionVector>.
;; Out: A = the version
ReadVersion = $FE0C59

;; QDReset: shuts QuickDraw II down.
;; Out: A = 0, carry = clear
QDReset = $FE0C5D

;; QDStatus: whether QuickDraw II has started.
;; Out: A = 0, carry = clear
QDStatus = $FE0C67

;; A new port for a screen with 320 pixels a line, as <InitPort> makes it. The image is the screen, the pen is one
;; pixel and black, the background is white, the clipping region is the largest rectangle and the visible region is
;; the image's.
NewPort320 = $FE0C79

;; The start of a new port for a screen with 640 pixels a line. The rest is that of <NewPort320>.
NewPort640 = $FE0D23

;; The standard colors for 320 pixels a line, four bits each of red, green and blue.
Colors320 = $FE0D3B

;; The standard colors for 640 pixels a line. A pixel's column gives the group of four colors that it has.
Colors640 = $FE0D5B

;; The standard procedures of <SetStdProcs>, addresses less one: the vectors of text, lines, rectangles, rounded
;; rectangles, ovals, arcs, polygons, regions, pixels, comments, the width and the bounds of text, and pictures.
StandardProcedures = $FE0D7B

;; Starts a function: the system is busy, and the direct page is the work area. The caller's D goes under the return
;; address of this call, so the function's parameters start at 9,s.
;; In: A = the address of the work area
;; Out: A = the address of the work area, D = the address of the work area
StartCall = $FE0DB3

;; Finds the program's own standard procedures.
;; Out: carry = set when the port has some, Work = their address
FindProcedures = $FE0DC5

;; Lets the drawing of a shape go on. Tool set 18 replaces <ShapeHookVector> to put the shape in a picture.
;; In: A = the shape's kind
;; Out: A = 0, carry = clear to go on
ShapeHook = $FE0DDC

;; SetStdProcs: fills a record with <StandardProcedures>.
;; Out: A = 0, carry = clear
SetStdProcs = $FE0DE1

;; A pointer that stands in for a region's handle, and the handle's attributes: the largest rectangle.
EverywhereRegion = $FE0DF5

;; The region that is the largest rectangle.
EverywhereData = $FE0DFB

;; GetAddress: gives the address of a table of QuickDraw II: 1 for the addresses of the screen's lines, 2 for
;; <PixelMasks320> and 3 for <PixelMasks640>. The number is not checked.
;; Out: A = 0, carry = clear
GetAddress = $FE0E05

;; The tables of <GetAddress>.
TableAddresses = $FE0E1C

;; SetSysFont: sets the font of new ports.
;; Out: A = 0, carry = clear
SetSysFont = $FE0E28

;; GetSysFont: gives the font of new ports.
;; Out: A = 0, carry = clear
GetSysFont = $FE0E39

;; SetBufDims: gives the masks and the text buffer other sizes.
;; Out: A = 0 or the error, carry = set for an error
SetBufDims = $FE0E4A

;; ForceBufDims: is <SetBufDims> for a text buffer whose width is the parameter as it is, without room for a character
;; that reaches out.
;; Out: A = 0 or the error, carry = set for an error
ForceBufDims = $FE0E82

;; SaveBufDims: writes the sizes of the masks and the text buffer to an eight-byte record.
;; Out: A = 0, carry = clear
SaveBufDims = $FE0E8C

;; RestoreBufDims: gives the masks and the text buffer the sizes of a record of <SaveBufDims>.
;; Out: A = 0 or the error, carry = set for an error
RestoreBufDims = $FE0EB4

;; What <QDBootInit> copies to <QuickDrawVectors>. The first jump gets its address for each shape.
VectorImage = $FE0EFD

;; OpenPicture: does nothing in the ROM. Tool set 18 has the function, and sets its vector.
;; Out: A = 0, carry = clear
OpenPicture = $FE10F9

;; The byte after <VectorImage>.
VectorImageEnd = $FE10F9

;; PicComment: does nothing in the ROM.
;; Out: A = 0, carry = clear
PicComment = $FE10FC

;; ClosePicture: does nothing in the ROM.
;; Out: A = 0, carry = clear
ClosePicture = $FE10FF

;; DrawPicture: does nothing in the ROM.
;; Out: A = 0, carry = clear
DrawPicture = $FE1102

;; KillPicture: does nothing in the ROM.
;; Out: A = 0, carry = clear
KillPicture = $FE1105

;; Calls NewHandle with the dispatcher's entry for a caller that has its return address on the stack too.
;; Out: A = 0 or the error, carry = set for an error
NewHandleFromRom = $FE1108

;; Calls DisposeHandle the same way.
;; Out: A = 0 or the error, carry = set for an error
DisposeHandleFromRom = $FE1110

;; Calls <CopyRgn> the same way. Nothing in the ROM runs this.
;; Out: A = 0 or the error, carry = set for an error
CopyRegionFromRom = $FE1115

;; Calls <SetVector> the same way.
;; Out: A = 0 or the error, carry = set for an error
SetVectorFromRom = $FE111A

;; Calls <GetVector> the same way.
;; Out: A = 0 or the error, carry = set for an error
GetVectorFromRom = $FE111F

;; Asks for memory.
;; In: A = the size, X = the owner's ID, Y = the attributes
;; Out: X = the low word of the handle, Y = the high word of the handle, A = the error, carry = set for an error
MakeHandle = $FE1124

;; GrafOn: turns the super high-resolution screen on.
;; Out: A = 0, carry = clear
GrafOn = $FE1135

;; GrafOff: turns the super high-resolution screen off.
;; Out: A = 0, carry = clear
GrafOff = $FE1146

;; GetStandardSCB: gives the control byte for 320 pixels a line, color table 0 and no interrupt, which is 0.
;; Out: A = 0, carry = clear
GetStandardSCB = $FE1157

;; InitColorTable: writes the standard colors for the screen's mode to the caller's table.
;; Out: A = 0, carry = clear
InitColorTable = $FE115F

;; SetColorTable: copies the caller's table to one of the screen's sixteen.
;; Out: A = 0 or the error, carry = set for an error
SetColorTable = $FE118F

;; GetColorTable: copies one of the screen's sixteen color tables to the caller's.
;; Out: A = 0 or the error, carry = set for an error
GetColorTable = $FE11BE

;; SetColorEntry: sets a color of one of the screen's tables.
;; Out: A = 0 or the error, carry = set for an error
SetColorEntry = $FE11ED

;; GetColorEntry: gives a color of one of the screen's tables.
;; Out: A = 0 or the error, carry = set for an error
GetColorEntry = $FE1224

;; SetSCB: sets the control byte of a line of the screen.
;; Out: A = 0 or the error, carry = set for an error
SetSCB = $FE125B

;; GetSCB: gives the control byte of a line of the screen.
;; Out: A = 0 or the error, carry = set for an error
GetSCB = $FE127B

;; SetAllSCBs: sets the control bytes of all the lines.
;; Out: A = 0, carry = clear
SetAllSCBs = $FE129B

;; ClearScreen: fills the screen with a word, without the cursor.
;; Out: A = 0, carry = clear
ClearScreen = $FE12AE

;; SetMasterSCB: sets the mode that new ports and colors are for. The screen does not change.
;; Out: A = 0, carry = clear
SetMasterSCB = $FE12D0

;; GetMasterSCB: gives the mode that new ports and colors are for.
;; Out: A = 0, carry = clear
GetMasterSCB = $FE12DA

;; OpenPort: makes the regions of a port and starts it as <InitPort> does. The port becomes the current one.
;; Out: A = 0 or the error, carry = set for an error
OpenPort = $FE12E4

;; InitPort: gives the fields of a port that has its regions the values of <NewPort320> or <NewPort640>, and makes it
;; the current one.
;; Out: A = 0 or the error, carry = set for an error
InitPort = $FE1329

;; ClosePort: disposes of the regions of a port.
;; Out: A = 0 or the error, carry = set for an error
ClosePort = $FE13B5

;; SetPort: makes a port the current one.
;; Out: A = 0, carry = clear
SetPort = $FE13DF

;; GetPort: gives the address of the current port.
;; Out: A = 0, carry = clear
GetPort = $FE13ED

;; SetPortLoc: gives the current port another image: its mode, address, line size and rectangle.
;; Out: A = 0, carry = clear
SetPortLoc = $FE13FE

;; GetPortLoc: writes the description of the current port's image to the caller's record.
;; Out: A = 0, carry = clear
GetPortLoc = $FE1417

;; SetPortRect: sets the rectangle of the current port.
;; Out: A = 0, carry = clear
SetPortRect = $FE1430

;; GetPortRect: writes the rectangle of the current port to the caller's.
;; Out: A = 0, carry = clear
GetPortRect = $FE1451

;; SetPortSize: gives the port's rectangle another height and width. Its top left corner stays.
;; Out: A = 0, carry = clear
SetPortSize = $FE1472

;; MovePortTo: moves the port's rectangle to a point. Its size stays.
;; Out: A = 0, carry = clear
MovePortTo = $FE148E

;; SetOrigin: gives the top left corner of the port's rectangle other coordinates. The rectangle of the image and the
;; visible region move with it, and the clipping region does not.
;; Out: A = 0 or the error, carry = set for an error
SetOrigin = $FE14B8

;; SetClip: copies a region to the clipping region.
;; Out: A = 0 or the error, carry = set for an error
SetClip = $FE1523

;; GetClip: copies the clipping region to a region.
;; Out: A = 0 or the error, carry = set for an error
GetClip = $FE1543

;; ClipRect: makes the clipping region a rectangle.
;; Out: A = 0 or the error, carry = set for an error
ClipRect = $FE1563

;; SetVisRgn: copies a region to the visible region.
;; Out: A = 0 or the error, carry = set for an error
SetVisRgn = $FE1583

;; GetVisRgn: copies the visible region to a region.
;; Out: A = 0 or the error, carry = set for an error
GetVisRgn = $FE15A3

;; HidePen: lowers the pen's level by one, so that nothing is drawn while it is negative.
;; Out: A = 0, carry = clear
HidePen = $FE15C3

;; ShowPen: raises the pen's level by one.
;; Out: A = 0, carry = clear
ShowPen = $FE15D1

;; GetPen: writes the pen's place to the caller's point.
;; Out: A = 0, carry = clear
GetPen = $FE15DF

;; GetPenState: writes the pen's place, size, mode, pattern and mask to the caller's record.
;; Out: A = 0, carry = clear
GetPenState = $FE15FD

;; SetPenState: sets the pen's place, size, mode, pattern and mask from a record.
;; Out: A = 0, carry = clear
SetPenState = $FE161E

;; SetPenPat: sets the pen's pattern.
;; Out: A = 0, carry = clear
SetPenPat = $FE163F

;; GetPenPat: writes the pen's pattern to the caller's.
;; Out: A = 0, carry = clear
GetPenPat = $FE164D

;; SetSolidPenPat: gives the pen a pattern of one color.
;; Out: A = 0, carry = clear
SetSolidPenPat = $FE165B

;; SetPenMask: sets the pen's mask, eight bytes with a bit for each pixel.
;; Out: A = 0, carry = clear
SetPenMask = $FE166D

;; GetPenMask: writes the pen's mask to the caller's.
;; Out: A = 0, carry = clear
GetPenMask = $FE167B

;; SetBackPat: sets the background's pattern.
;; Out: A = 0, carry = clear
SetBackPat = $FE1689

;; GetBackPat: writes the background's pattern to the caller's.
;; Out: A = 0, carry = clear
GetBackPat = $FE1697

;; SetSolidBackPat: gives the background a pattern of one color.
;; Out: A = 0, carry = clear
SetSolidBackPat = $FE16A5

;; SolidPattern: fills the caller's pattern with a color, for the machine's screen mode.
;; Out: A = 0, carry = clear
SolidPattern = $FE16B7

;; Fills <PatternWork> with a color.
;; In: X = the color, A = the mode of the image
FillPatternWork = $FE16C9

;; Repeats a color for the pixels of a word.
;; In: X = the color, A = the mode of the image
;; Out: A = the word
ColorToWord = $FE16D9

;; A word of pixels for each color at 640 pixels a line.
ColorWords640 = $FE16F4

;; A word of pixels for each color at 320 pixels a line.
ColorWords320 = $FE16FC

;; SetPenSize: sets the height and the width of the pen.
;; Out: A = 0, carry = clear
SetPenSize = $FE171C

;; GetPenSize: writes the pen's height and width to the caller's point.
;; Out: A = 0, carry = clear
GetPenSize = $FE172F

;; PenNormal: gives the pen its first size, mode, pattern and mask. Its place stays.
;; Out: A = 0, carry = clear
PenNormal = $FE174D

;; MoveTo: moves the pen to a point.
;; Out: A = 0, carry = clear
MoveTo = $FE1768

;; Move: moves the pen by a distance.
;; Out: A = 0, carry = clear
Move = $FE177B

;; SetFont: sets the port's font, and gives it the ID 0.
;; Out: A = 0, carry = clear
SetFont = $FE1794

;; SetPenMode: sets the mode of the pen of the current port.
;; Out: A = 0, carry = clear
SetPenMode = $FE17B3

;; SetTextSize: sets the size of the text of the current port.
;; Out: A = 0, carry = clear
SetTextSize = $FE17B8

;; SetFontFlags: sets the font flags of the current port.
;; Out: A = 0, carry = clear
SetFontFlags = $FE17BD

;; SetTextFace: sets the style of the text of the current port.
;; Out: A = 0, carry = clear
SetTextFace = $FE17C2

;; SetTextMode: sets the mode of the text of the current port.
;; Out: A = 0, carry = clear
SetTextMode = $FE17C7

;; SetForeColor: sets the color of the text of the current port.
;; Out: A = 0, carry = clear
SetForeColor = $FE17CC

;; SetBackColor: sets the background color of the text of the current port.
;; Out: A = 0, carry = clear
SetBackColor = $FE17D1

;; SetArcRot: sets the rotation of arcs, which is not used. ROM 03 has the bit `WIDE_PATTERNS` in it.
;; Out: A = 0, carry = clear
SetArcRot = $FE17D6

;; SetSpaceExtra: sets the extra width of a space, a fixed-point number.
;; Out: A = 0, carry = clear
SetSpaceExtra = $FE17E3

;; SetCharExtra: sets the extra width of a character, a fixed-point number.
;; Out: A = 0, carry = clear
SetCharExtra = $FE17E8

;; SetPicSave: sets the handle of the open picture of the current port.
;; Out: A = 0, carry = clear
SetPicSave = $FE17ED

;; SetRgnSave: sets the handle of the open region of the current port.
;; Out: A = 0, carry = clear
SetRgnSave = $FE17F2

;; SetPolySave: sets the handle of the open polygon of the current port.
;; Out: A = 0, carry = clear
SetPolySave = $FE17F7

;; SetGrafProcs: sets the address of the program's own standard procedures.
;; Out: A = 0, carry = clear
SetGrafProcs = $FE17FC

;; SetUserField: sets the program's long.
;; Out: A = 0, carry = clear
SetUserField = $FE1801

;; SetSysField: sets the system's long.
;; Out: A = 0, carry = clear
SetSysField = $FE1806

;; SetClipHandle: sets the handle of the clipping region of the current port.
;; Out: A = 0, carry = clear
SetClipHandle = $FE180B

;; SetVisHandle: sets the handle of the visible region of the current port.
;; Out: A = 0, carry = clear
SetVisHandle = $FE1810

;; SetFontID: sets the ID of the font of the current port.
;; Out: A = 0, carry = clear
SetFontID = $FE1815

;; GetPenMode: gives the mode of the pen of the current port.
;; Out: A = 0, carry = clear
GetPenMode = $FE1828

;; GetTextSize: gives the size of the text of the current port.
;; Out: A = 0, carry = clear
GetTextSize = $FE182D

;; GetFontFlags: gives the font flags of the current port.
;; Out: A = 0, carry = clear
GetFontFlags = $FE1832

;; GetTextFace: gives the style of the text of the current port.
;; Out: A = 0, carry = clear
GetTextFace = $FE1837

;; GetTextMode: gives the mode of the text of the current port.
;; Out: A = 0, carry = clear
GetTextMode = $FE183C

;; GetForeColor: gives the color of the text of the current port.
;; Out: A = 0, carry = clear
GetForeColor = $FE1841

;; GetBackColor: gives the background color of the text of the current port.
;; Out: A = 0, carry = clear
GetBackColor = $FE1846

;; GetArcRot: gives the rotation of arcs, which is not used. ROM 03 has the bit `WIDE_PATTERNS` in it.
;; Out: A = 0, carry = clear
GetArcRot = $FE184B

;; GetFont: gives the handle of the font of the current port.
;; Out: A = 0, carry = clear
GetFont = $FE1858

;; GetFontID: gives the ID of the font of the current port.
;; Out: A = 0, carry = clear
GetFontID = $FE185D

;; GetSpaceExtra: gives the extra width of a space, a fixed-point number.
;; Out: A = 0, carry = clear
GetSpaceExtra = $FE1862

;; GetCharExtra: gives the extra width of a character, a fixed-point number.
;; Out: A = 0, carry = clear
GetCharExtra = $FE1867

;; GetPicSave: gives the handle of the open picture of the current port.
;; Out: A = 0, carry = clear
GetPicSave = $FE186C

;; GetRgnSave: gives the handle of the open region of the current port.
;; Out: A = 0, carry = clear
GetRgnSave = $FE1871

;; GetPolySave: gives the handle of the open polygon of the current port.
;; Out: A = 0, carry = clear
GetPolySave = $FE1876

;; GetGrafProcs: gives the address of the program's own standard procedures.
;; Out: A = 0, carry = clear
GetGrafProcs = $FE187B

;; GetUserField: gives the program's long.
;; Out: A = 0, carry = clear
GetUserField = $FE1880

;; GetSysField: gives the system's long.
;; Out: A = 0, carry = clear
GetSysField = $FE1885

;; GetClipHandle: gives the handle of the clipping region of the current port.
;; Out: A = 0, carry = clear
GetClipHandle = $FE188A

;; GetVisHandle: gives the handle of the visible region of the current port.
;; Out: A = 0, carry = clear
GetVisHandle = $FE188F

;; Copies the port's image description and rectangle to the direct page, from <PortScb> to <PortRight>, through
;; <CopyPortHeadVector>.
CopyPortHead = $FE18A2

;; Copies the direct page's image description and rectangle back to the port.
StorePortHead = $FE18AF

;; Copies the caller's pattern to <PatternWork>, through <ReadPatternVector>.
;; In: 12,s = the address of the pattern, a long
ReadPattern = $FE18BC

;; Copies <PatternWork> to the caller's pattern.
;; In: 12,s = the address of the pattern, a long
WritePattern = $FE18D8

;; Makes <PatternWork> the pen's pattern, shifted for the image's left edge, through <PreparePenPatternVector>.
PreparePenPattern = $FE18F4

;; The same with the background's pattern, through <PrepareBackPatternVector>.
PrepareBackPattern = $FE1903

;; Copies the pen's pattern to <PatternWork>, through <CopyPenPatternVector>.
CopyPenPattern = $FE1912

;; Copies the background's pattern to <PatternWork>, through <CopyBackPatternVector>.
CopyBackPattern = $FE1926

;; Copies <PatternWork> to the pen's pattern.
StorePenPattern = $FE193A

;; Copies <PatternWork> to the background's pattern.
StoreBackPattern = $FE194E

;; Shifts each line of <PatternWork> to the left, around, through <ShiftPatternVector>. A pattern starts at the port's
;; column 0, not at the image's edge.
;; In: Y = the pixels
ShiftPattern = $FE1962

;; Makes <MaskWork> the pen's mask with a pixel's bits for each bit, shifted for the image's left edge, through
;; <PreparePenMaskVector>.
PreparePenMask = $FE19A5

;; Copies the caller's mask to <MaskWork>.
;; In: 12,s = the address of the mask, a long
ReadPenMask = $FE19B7

;; Copies <MaskWork> to the caller's mask.
;; In: 12,s = the address of the mask, a long
WritePenMask = $FE19D3

;; Copies <MaskWork> to the pen's mask.
StorePenMask = $FE19EF

;; Copies the pen's mask to <MaskWork>, through <CopyPenMaskVector>.
CopyPenMask = $FE1A03

;; Gives each bit of <MaskWork> all the bits of its pixel, through <ExpandPenMaskVector>, from the last byte to the
;; first.
ExpandPenMask = $FE1A17

;; Shifts each line of <MaskWork> to the left, around, through <ShiftPenMaskVector>.
;; In: A = the pixels
ShiftPenMask = $FE1A7A

;; Turns the 32 bits of two words of an image to the left, around, through <RotateBitsVector>. The first byte of an
;; image's word is the left one, so the bytes change places before and after.
;; In: A = the first word, Y = the second word, PixelShift = the bits
;; Out: A = the first word, Y = the second word
RotateBits = $FE1ABC

;; SetRect: writes four coordinates to a rectangle.
;; Out: A = 0, carry = clear
SetRect = $FE1AD9

;; OffsetRect: moves a rectangle.
;; Out: A = 0, carry = clear
OffsetRect = $FE1AF6

;; InsetRect: moves the sides of a rectangle inward.
;; Out: A = 0, carry = clear
InsetRect = $FE1B13

;; SectRect: finds the rectangle that two rectangles share, and whether there is one. Without one the result is all
;; zero.
;; Out: A = 0, carry = clear
SectRect = $FE1B3C

;; UnionRect: finds the smallest rectangle around two rectangles.
;; Out: A = 0, carry = clear
UnionRect = $FE1B8E

;; PtInRect: whether a point is in a rectangle.
;; Out: A = 0, carry = clear
PtInRect = $FE1BB9

;; Pt2Rect: makes a rectangle from its top left and its bottom right corner.
;; Out: A = 0, carry = clear
Pt2Rect = $FE1BE5

;; EqualRect: whether two rectangles are the same.
;; Out: A = 0, carry = clear
EqualRect = $FE1C03

;; NotEmptyRect: whether a rectangle has a height and a width above 0.
;; Out: A = 0, carry = clear
NotEmptyRect = $FE1C20

;; Random: gives a random number from -32767 to 32767. The seed becomes 16807 times itself, modulo 2147483647, or
;; almost.
;;
;; A bug of Apple's: the carry out of the last addition to the seed's low word is lost, so the seed is 65536 too low
;; then.
;; Out: A = 0, carry = clear
Random = $FE1C44

;; SetRandSeed: sets the seed of <Random>.
;; Out: A = 0, carry = clear
SetRandSeed = $FE1CC9

;; AddPt: adds the first point to the second.
;; Out: A = 0, carry = clear
AddPt = $FE1CDA

;; SubPt: subtracts the first point from the second.
;; Out: A = 0, carry = clear
SubPt = $FE1CEE

;; SetPt: writes two coordinates to a point.
;; Out: A = 0, carry = clear
SetPt = $FE1D02

;; EqualPt: whether two points are the same.
;; Out: A = 0, carry = clear
EqualPt = $FE1D13

;; LocalToGlobal: gives a point of the current port the coordinates of its image, whose top left corner is 0, 0.
;; Out: A = 0, carry = clear
LocalToGlobal = $FE1D30

;; GlobalToLocal: gives a point of the image the coordinates of the current port.
;; Out: A = 0, carry = clear
GlobalToLocal = $FE1D57

;; GetPixel: gives the color of a point of the port's image. It does not check that the point is in the image.
;; Out: A = 0, carry = clear
GetPixel = $FE1D7E

;; ScalePt: scales a point by the sizes of two rectangles: its line by their heights and its column by their widths.
;; Out: A = 0, carry = clear
ScalePt = $FE1DDE

;; Copies the pattern, where the mask of the clip and the pen's mask let it.
DrawCopyMasked = $FE1E7D

;; Turns the bits of the pattern on (OR), where the mask of the clip and the pen's mask let it.
DrawOrMasked = $FE1EEA

;; Turns the bits of the pattern over (exclusive OR), where the mask of the clip and the pen's mask let it.
DrawExclusiveOrMasked = $FE1F2B

;; Turns the bits of the pattern off (bit clear), where the mask of the clip and the pen's mask let it.
DrawBitClearMasked = $FE1F6C

;; Copies the pattern. The clip is a rectangle, and the pen has all of its mask.
DrawCopy = $FE1FB6

;; Turns the bits of the pattern on (OR). The clip is a rectangle, and the pen has all of its mask.
DrawOr = $FE1FFD

;; Turns the bits of the pattern over (exclusive OR). The clip is a rectangle, and the pen has all of its mask.
DrawExclusiveOr = $FE2032

;; Turns the bits of the pattern off (bit clear). The clip is a rectangle, and the pen has all of its mask.
DrawBitClear = $FE2067

;; Sets the first of <QuickDrawVectors> for the pen's mode, through <ChooseSlabVector>: with masks for a clip that is
;; not a rectangle, or a pen's mask that is not all of its bits.
;; Out: in ROM 03, carry = set for the routines with masks, and clear for the others
ChooseSlab = $FE20A5

;; The jumps of <ChooseSlab>, with masks and then without: copy, OR, exclusive OR and bit clear.
SlabJumps = $FE20E4

;; Gets the port, the pen's pattern, its mask and its mode ready for a line or a rectangle's frame, through
;; <PreparePenVector>.
PreparePen = $FE2104

;; Finds the first and the last word of a line from <ShapeLeft> to <ShapeRight>, and their bits, through
;; <FindEdgesVector>.
FindEdges = $FE2118

;; The bits of a word from a pixel on to the right, for 640 pixels a line, as bytes. Every other one is for 320.
FirstEdges = $FE218B

;; The bits of a word up to a pixel.
LastEdges = $FE219B

;; Draws a shape with the verb: finds the clip and the pattern, and fills it.
;; Out: A = 0 or the error, carry = set for an error
DrawShape = $FE21AB

;; The routine that finds the pattern and the mode of each verb.
VerbRoutines = $FE21FC

;; Has the pen's pattern and mode for framing and painting.
;; Out: A = the mode
UsePenPattern = $FE2206

;; Has the background's pattern for erasing.
;; Out: A = the mode copy
UseBackground = $FE2210

;; Has a pattern with all bits 1 for turning over.
;; Out: A = the mode exclusive OR
UseInversion = $FE2218

;; Has the caller's pattern for filling.
;; Out: A = the mode copy
UseFillPattern = $FE222B

;; Draws the lines of the shape: a region with the scans, a round shape line by line, or a box.
DrawWithScans = $FE2239

;; FrameRect: draws the frame of a rectangle with the pen.
;; Out: A = 0 or the error, carry = set for an error
FrameRect = $FE224B

;; PaintRect: fills a rectangle with the pen's pattern.
;; Out: A = 0 or the error, carry = set for an error
PaintRect = $FE2250

;; EraseRect: fills a rectangle with the background's pattern.
;; Out: A = 0 or the error, carry = set for an error
EraseRect = $FE2255

;; InvertRect: turns the pixels of a rectangle over.
;; Out: A = 0 or the error, carry = set for an error
InvertRect = $FE225A

;; FillRect: fills a rectangle with a pattern.
;; Out: A = 0 or the error, carry = set for an error
FillRect = $FE226F

;; Copies the caller's rectangle to <ShapeTop>.
;; In: 11,s = the address of the rectangle, a long
ReadRectangle = $FE228C

;; Goes to the standard procedure of rectangles: the vector or the program's own, whose address goes on the stack
;; under the bank.
;; In: X = the verb
CallRectangle = $FE22A1

;; Draws a rectangle, through <StdRectVector>. A frame goes into the open region.
;; Out: A = 0 or the error, carry = set for an error, or with A = 0 when nothing shows
StdRect = $FE22B9

;; Fills a rectangle, through <PaintRectangleVector> and the three after it.
;; Out: A = 0 or the error, carry = set for an error
FillOneRectangle = $FE22D8

;; Draws the frame of a rectangle as four boxes, or as one when the pen is larger than half of the rectangle, through
;; <FrameRectangleVector>.
;; Out: A = 0 or the error, carry = set for an error, or with A = 0 when nothing shows
FrameRectangle = $FE22E0

;; Copies the rectangle from <OuterTop> to <ShapeTop>.
RestoreRectangle = $FE237F

;; Fills the part of a box that shows, line by line, through <FillBoxVector> and <FillShapeVector>.
FillBox = $FE238B

.scope FillBox

;; A part of it shows.
Visible = $FE2395

.endscope


;; Returns to the caller's caller when the pen is hidden.
ReturnIfPenHidden = $FE23C0

;; Gets the size of the pen, or returns to the caller's caller when it has no height or no width.
ReturnIfPenEmpty = $FE23CE

;; Finds the address of the line <ShapeTop> in the image, and makes its bank the data bank, which the caller keeps.
;; Out: LineNumber = the line, LinePlace = the address of the line
FindFirstLine = $FE23E6

;; Gets the words of the pattern and of the mask for the line. The pattern turns over for a mode with bit 15 set.
PickPatternLine = $FE240E

;; Goes to the next line of the image, and to the next bank with it.
NextImageLine = $FE2441

;; LineTo: draws a line from the pen to a point, and leaves the pen there.
;; Out: A = 0 or the error, carry = set for an error
LineTo = $FE2454

;; Line: draws a line from the pen over a distance, and leaves the pen there.
;; Out: A = 0 or the error, carry = set for an error
Line = $FE2471

;; Goes to the standard procedure of lines: the vector or the program's own.
CallLine = $FE248B

;; Draws a line from <StartTop> and <StartLeft> to <EndTop> and <EndLeft>, through <StdLineVector>. The line goes into
;; the open polygon and the open region.
;;
;; The pen hangs to the right of and below each point. The two edges of its track are fixed-point numbers, and each
;; line of the image has the pixels between them. A straight line is a box.
;; Out: A = 0 or the error, carry = set for an error
StdLine = $FE24A1

;; Copies the pen's place to the start of the line, and to the shape's rectangle.
ReadPenPlace = $FE2689

;; Sets the pen's place to the end of the line.
MovePen = $FE269B

;; Copies a line, shifted.
CopyShiftedForward = $FE26A9

;; Turns the bits of a line on (OR), shifted.
OrShiftedForward = $FE2721

;; Turns the bits of a line over (exclusive OR), shifted.
ExclusiveOrShiftedForward = $FE2794

;; Turns the bits of a line off (bit clear), shifted.
BitClearShiftedForward = $FE2807

;; Copies a line from the last word to the first, shifted.
CopyShiftedBackward = $FE2880

;; Turns the bits of a line on (OR) from the last word to the first, shifted.
OrShiftedBackward = $FE28F1

;; Turns the bits of a line over (exclusive OR) from the last word to the first, shifted.
ExclusiveOrShiftedBackward = $FE295D

;; Turns the bits of a line off (bit clear) from the last word to the first, shifted.
BitClearShiftedBackward = $FE29C9

;; Copies a line, where the source and the image have the pixels at the same places.
CopyStraightForward = $FE2A3B

;; Turns the bits of a line on (OR), where the source and the image have the pixels at the same places.
OrStraightForward = $FE2A8D

;; Turns the bits of a line over (exclusive OR), where the source and the image have the pixels at the same places.
ExclusiveOrStraightForward = $FE2ADA

;; Turns the bits of a line off (bit clear), where the source and the image have the pixels at the same places.
BitClearStraightForward = $FE2B27

;; Copies a line from the last word to the first, where the source and the image have the pixels at the same places.
CopyStraightBackward = $FE2B7A

;; Turns the bits of a line on (OR) from the last word to the first, where the source and the image have the pixels at
;; the same places.
OrStraightBackward = $FE2BC5

;; Turns the bits of a line over (exclusive OR) from the last word to the first, where the source and the image have
;; the pixels at the same places.
ExclusiveOrStraightBackward = $FE2C0B

;; Turns the bits of a line off (bit clear) from the last word to the first, where the source and the image have the
;; pixels at the same places.
BitClearStraightBackward = $FE2C51

;; Copies a line in the same mode of pixels, when the clip is a rectangle and the image is the screen. The first word
;; and the last one have their masks, and <CopyWordsForward> copies the words between them.
CopyFastForward = $FE2C9D

;; Copies the last word of the line, after <CopyFastForward>.
CopyLastWord = $FE2CF6

;; Copies up to 79 words, the last ones of the list. <CopyFastForward> goes to the place for its count.
;; In: X = the source's address, Y = the image's address
CopyWordsForward = $FE2D1E

;; The same from the last word to the first.
CopyFastBackward = $FE2EF9

;; Copies the first word of the line, after <CopyFastBackward>.
CopyFirstWord = $FE2F4A

;; Copies up to 79 words, the first ones of a line, from the last to the first.
;; In: X = the source's address, Y = the image's address
CopyWordsBackward = $FE2F72

;; Copies pixels, through <StdPixelsVector>, and gives the call to the hook when the target is the port's image.
;; Nothing happens while the pen is hidden.
;; Out: A = 0 or the error, carry = set for an error
StdPixels = $FE314D

;; Copies pixels from one image to another, through `CopyPixelsVector`, but not in ROM 00. When the source and the image
;; overlap, the lines and words go in the order that does not lose pixels.
;; Out: A = 0 or the error, carry = set for an error
CopyPixels = $FE3163

;; Whether the target is the image of the port.
;; Out: carry = set when it is
IsPortImage = $FE3341

;; Finds the part of the target that shows: in the target's rectangle, in the third region, and in the port's
;; rectangle and regions, through <ClipPixelsVector>.
;; Out: carry = clear when a part shows
ClipPixels = $FE3353

;; When the image is the source too, makes the part for the cursor's shield the smallest rectangle around the source
;; and the target, through <JoinRectanglesVector>.
JoinRectangles = $FE33C4

;; PPToPort: copies pixels from an image to the current port, clipped by the port and its regions. The coordinates are
;; the port's.
;; Out: A = 0 or the error, carry = set for an error
PPToPort = $FE33F2

;; Goes to the standard procedure of pixels: the vector, or the program's own when the image is the port's.
CallPixels = $FE345F

;; ScrollRect: moves the pixels of a rectangle in the port, erases what they leave, and gives that part as a region.
;; Out: A = 0 or the error, carry = set for an error
ScrollRect = $FE3486

;; PaintPixels: copies pixels between two images that a record describes, clipped by a region of the caller's or by
;; nothing.
;; Out: A = 0 or the error, carry = set for an error
PaintPixels = $FE3682

;; Finds the first and last words of a line in the source and in the image, and the shift between them, through
;; <FindPixelBytesVector>.
;; Out: PixelShift = twice the bits to shift the source to the right
FindPixelBytes = $FE3738

;; Sets the first of <QuickDrawVectors> for the mode, the direction and the shift of a transfer, through
;; <ChoosePixelSlabVector>.
ChoosePixelSlab = $FE3809

;; The jumps of <ChoosePixelSlab>: four modes each shifted forward, shifted backward, straight forward and straight
;; backward, and then the two fast ones.
PixelSlabJumps = $FE3896

;; Shifts a word of an image to the right by <PixelShift>, through <ShiftWordVector>: the bits that stay in the word.
;; Goes on into <ShiftWordBy>.
;; In: A = the word
;; Out: A = the bits
ShiftWord = $FE38DE

;; The same with a shift of the caller's, through <ShiftWordByVector>.
;; In: A = the word, X = twice the bits
;; Out: A = the bits
ShiftWordBy = $FE38E0

;; The routine of <ShiftWordBy> for each count of bits, 0 to 15.
ShiftWordByRoutines = $FE38E3

;; Shifts for 15 bits.
Right15 = $FE3903

;; Shifts for 14 bits.
Right14 = $FE3908

;; Shifts for 13 bits.
Right13 = $FE390E

;; Shifts for 12 bits.
Right12 = $FE3915

;; Shifts for 11 bits.
Right11 = $FE391D

;; Shifts for 10 bits.
Right10 = $FE3925

;; Shifts for 9 bits.
Right9 = $FE392C

;; Shifts for 8 bits.
Right8 = $FE3932

;; Shifts for 7 bits.
Right7 = $FE3937

;; Shifts for 6 bits.
Right6 = $FE3941

;; Shifts for 5 bits.
Right5 = $FE394A

;; Shifts for 4 bits.
Right4 = $FE3952

;; Shifts for 3 bits.
Right3 = $FE3959

;; Shifts for 2 bits.
Right2 = $FE395F

;; Shifts for 1 bit.
Right1 = $FE3964

;; Shifts for 0 bits.
Right0 = $FE3968

;; The bits of a word of an image that go to the next word in a shift to the right by <PixelShift>, through
;; <ShiftCarryVector>. Goes on into <ShiftCarryBy>.
;; In: A = the word
;; Out: A = the bits
ShiftCarry = $FE3969

;; The same with a shift of the caller's, through <ShiftCarryByVector>.
;; In: A = the word, X = twice the bits
;; Out: A = the bits
ShiftCarryBy = $FE396B

;; The routine of <ShiftCarryBy> for each count of bits, 0 to 15.
ShiftCarryByRoutines = $FE396E

;; Shifts for 0 bits.
Carry0 = $FE398E

;; Shifts for 1 bit.
Carry1 = $FE3992

;; Shifts for 2 bits.
Carry2 = $FE3997

;; Shifts for 3 bits.
Carry3 = $FE399D

;; Shifts for 4 bits.
Carry4 = $FE39A4

;; Shifts for 5 bits.
Carry5 = $FE39AC

;; Shifts for 6 bits.
Carry6 = $FE39B4

;; Shifts for 7 bits.
Carry7 = $FE39BB

;; Shifts for 8 bits.
Carry8 = $FE39C1

;; Shifts for 9 bits.
Carry9 = $FE39C6

;; Shifts for 10 bits.
Carry10 = $FE39D0

;; Shifts for 11 bits.
Carry11 = $FE39D9

;; Shifts for 12 bits.
Carry12 = $FE39E1

;; Shifts for 13 bits.
Carry13 = $FE39E8

;; Shifts for 14 bits.
Carry14 = $FE39EE

;; Shifts for 15 bits.
Carry15 = $FE39F3

;; Finds the part of a shape that shows, through <ClipShapeVector>. Goes on into <ClipDrawBounds>.
;; Out: carry = clear when a part shows
ClipShape = $FE39F7

;; Cuts the rectangle at <DrawTop> to the port's rectangle, its image, and the rectangles of its two regions, through
;; <ClipDrawBoundsVector>.
;; Out: carry = clear when a part shows
ClipDrawBounds = $FE39FA

;; Makes the part that shows the rectangle at <ShapeTop>.
CopyClippedToShape = $FE3A83

;; Copies the rectangle at <ShapeTop> to <DrawTop>.
CopyShapeToDraw = $FE3A94

;; The arrow for 320 pixels a line, 11 lines of four words. The image, the mask and the hot spot.
ArrowCursor320 = $FE3AA5

;; The arrow for 640 pixels a line, 11 lines of two words. The image, the mask and the hot spot.
ArrowCursor640 = $FE3B5D

;; Makes the cursor's memory, takes the scan line's interrupt, and sets the arrow.
;; Out: A = 0 or the error, carry = set for an error
StartCursor = $FE3BBD

;; Hides the cursor, and gives it the arrow for the screen's mode.
;; Out: A = 0 or the error, carry = set for an error
SetArrow = $FE3C39

;; InitCursor: gives the cursor the arrow, and shows it.
;; Out: A = 0 or the error, carry = set for an error
InitCursor = $FE3C66

;; Locks the cursor's memory.
;; Out: CursorData = its address
LockCursorData = $FE3C8C

;; Unlocks the cursor's memory.
UnlockCursorData = $FE3CA2

;; Ends the scan line's interrupts, disposes of the cursor's memory, and after ROM 00 gives the program its handler
;; back.
StopCursor = $FE3CAD

;; Makes the cursor's image and mask for the other places of its left pixel in a word.
MakeShiftedCursors = $FE3CE1

;; Makes the mask and the image for a shift.
;; In: X = the offset of the shift's addresses less eight, ShiftBits = twice the bits
;; Out: X = the offset of the next one
MakeShiftedCursor = $FE3D14

;; Shifts an image or a mask of the cursor to the right.
;; In: ShiftSource = the address of the image, ShiftTarget = the address for the shifted one
ShiftCursor = $FE3D45

;; SetCursor: gives the cursor an image, a mask and a hot spot of the caller's, and makes its shifted copies.
;; Out: A = 0 or the error, carry = set for an error
SetCursor = $FE3D89

;; Finds the size of the caller's cursor, with a word more for each line, for the pixels under it.
;; In: 12,s = the address of the cursor's record, a long
;; Out: A = the size
FindCursorSize = $FE3E55

;; GetCursorAdr: gives the address of the cursor's record.
;; Out: A = 0, carry = clear
GetCursorAdr = $FE3E74

;; ShowCursor: raises the cursor's level by one, up to 0, and draws the cursor at 0. After ROM 00 it ends
;; <ObscureCursor> too.
;; Out: A = 0, carry = clear
ShowCursor = $FE3E87

;; HideCursor: lowers the cursor's level by one, and takes the cursor from the screen.
;; Out: A = 0, carry = clear
HideCursor = $FE3EAF

;; ObscureCursor: takes the cursor from the screen until it moves.
;; Out: A = 0, carry = clear
ObscureCursor = $FE3ECB

;; Takes the cursor from the screen when the drawing will touch it, and has interrupts leave it alone, through
;; <ShieldCursorVector>.
;; Out: ShieldState = what <UnshieldCursor> has to do
ShieldCursor = $FE3EEA

;; Draws the cursor again after a drawing that took it from the screen, or during which it moved, through
;; <UnshieldCursorVector>.
UnshieldCursor = $FE3F6B

;; Moves the cursor to a point at once. This is function $93, which the reference does not have.
;; Out: A = 0, carry = clear
MoveCursor = $FE3F8A

;; SetIntUse: whether the cursor moves at a scan line's interrupt, so that it does not flicker, or at once.
;; Out: A = 0, carry = clear
SetIntUse = $FE3FB7

;; Moves the cursor for an interrupt, from the vector <VECTOR_CURSOR>: at once, or by asking for the interrupt of the
;; scan line at the cursor's place.
;; In: 4,s = the line, a word, 6,s = the column, a word
MoveCursorAtInterrupt = $FE3FCE

;; Moves the cursor to the place that <MoveCursorAtInterrupt> keeps, at the interrupt of the scan line.
;; Out: carry = clear, the interrupt is served
ScanLineInterrupt = $FE404E

;; Ends the request for the interrupt of the line in <NewLine>.
ClearLineInterrupt = $FE40A4

;; Draws the cursor, and saves the pixels under it, through `PutCursorVector`, but not in ROM 00.
PutCursor = $FE40BD

;; Puts the pixels under the cursor back, through `TakeCursorAwayVector`, but not in ROM 00.
TakeCursorAway = $FE41D2

;; FrameRgn: draws the frame of a region with the pen, inside of the region.
;; Out: A = 0 or the error, carry = set for an error
FrameRgn = $FE424A

;; PaintRgn: fills a region with the pen's pattern.
;; Out: A = 0 or the error, carry = set for an error
PaintRgn = $FE424F

;; EraseRgn: fills a region with the background's pattern.
;; Out: A = 0 or the error, carry = set for an error
EraseRgn = $FE4254

;; InvertRgn: turns the pixels of a region over.
;; Out: A = 0 or the error, carry = set for an error
InvertRgn = $FE4259

;; FillRgn: fills a region with a pattern.
;; Out: A = 0 or the error, carry = set for an error
FillRgn = $FE426F

;; Goes to the standard procedure of regions: the vector or the program's own, whose address goes on the stack under
;; the bank.
;; In: X = the verb
CallRegion = $FE4289

;; Draws a region, through <StdRgnVector>.
;;
;; A bug of Apple's: with a region open, a frame should add its points to it. But the points come from <RegionA>,
;; which has what an earlier call left there, and this region is <RegionC>.
;; Out: A = 0 or the error, carry = set for an error, or with A = 0 when nothing of a rectangle shows
StdRgn = $FE42A1

;; Fills a region, through <PaintRegionVector> and the three after it.
;; Out: A = 0 or the error, carry = set for an error
FillOneRegion = $FE42C0

;; Draws the frame of a region: a rectangle's like <FrameRectangle>, and else the region without its inner part,
;; through <FrameRegionVector>.
;; Out: A = 0 or the error, carry = set for an error, or with A = 0 when nothing of a rectangle shows
FrameRegion = $FE42C8

;; Draws the lines of a shape in a region, clipped by the port's regions.
DrawRegionLines = $FE436B

;; Copies the rectangle of the third region to <DrawTop>.
ReadRegionBounds = $FE4396

;; NewRgn: makes a region, which is empty.
;; Out: A = 0 or the error, carry = set for an error
NewRgn = $FE43AA

;; DisposeRgn: disposes of the memory of a region.
;; Out: A = 0 or the error, carry = set for an error
DisposeRgn = $FE43D9

;; SetEmptyRgn: makes a region empty.
;; Out: A = 0 or the error, carry = set for an error
SetEmptyRgn = $FE43EE

;; Clears the rectangle of the first region.
ClearRegionBounds = $FE4415

;; SetRectRgn: makes a region a rectangle, from four coordinates.
;; Out: A = 0 or the error, carry = set for an error
SetRectRgn = $FE4425

;; Makes the first region empty when its rectangle has no line or no column.
CheckRegionBounds = $FE4465

;; RectRgn: makes a region a rectangle.
;; Out: A = 0 or the error, carry = set for an error
RectRgn = $FE4483

;; CopyRgn: copies a region to another.
;; Out: A = 0 or the error, carry = set for an error
CopyRgn = $FE44C0

;; EqualRgn: whether two regions are the same.
;; Out: A = 0, carry = clear
EqualRgn = $FE4506

;; EmptyRgn: whether a region is empty.
;; Out: A = 0, carry = clear
EmptyRgn = $FE4545

;; Locks a handle.
;; In: A = its low word, X = its high word
;; Out: A = the low word of the address, X = the high word
LockHandle = $FE4582

;; Unlocks a handle.
;; In: A = its low word, X = its high word
UnlockHandle = $FE4598

;; Locks the first region, and gets its address.
LockRegionA = $FE45A7

;; Unlocks the first region.
UnlockRegionA = $FE45B2

;; Locks the second region, and gets its address.
LockRegionB = $FE45B8

;; Unlocks the second region.
UnlockRegionB = $FE45C3

;; Locks the third region, and gets its address.
LockRegionC = $FE45C9

;; Unlocks the third region.
UnlockRegionC = $FE45D4

;; Gives the first region another size, and locks it again.
;; In: A = the size
;; Out: carry = set for an error, A = the size or the error
SizeRegionA = $FE45DA

;; Gives the second region another size, and locks it again.
;; In: A = the size
;; Out: carry = set for an error, A = the size or the error
SizeRegionB = $FE45E9

;; Gives the third region another size, and locks it again. Nothing calls it.
;; In: A = the size
;; Out: carry = set for an error, A = the size or the error
SizeRegionC = $FE45F8

;; Locks the handle at an offset in the direct page.
;; In: X = the offset
;; Out: A = the low word of the address, X = the high word
LockRegion = $FE4607

;; Unlocks the handle at an offset in the direct page.
;; In: X = the offset
UnlockRegion = $FE4622

;; Gives the handle at an offset in the direct page another size, locks it, and writes the size to the first word of
;; the memory.
;; In: A = the size, X = the offset
;; Out: carry = set for an error, A = the low word of the address or the error, X = the high word
SizeRegion = $FE4635

;; Makes a handle at an offset in the direct page, locks it, and writes the size to the first word of the memory.
;; In: A = the size, X = the offset
;; Out: carry = set for an error, A = the low word of the address or the error, X = the high word
NewRegionMemory = $FE465C

;; Locks the port's regions and the memory of the masks, through <LockPortRegionsVector>.
LockPortRegions = $FE4678

;; Unlocks the three regions and the memory of the masks, through <UnlockAllRegionsVector>.
UnlockAllRegions = $FE4683

.scope UnlockAllRegions

;; Unlocks the port's two regions and the memory, through <UnlockPortRegionsVector>, and in ROM 00 and ROM 01
;; through <UnlockClippingRegionsVector> too.
PortRegions = $FE4686

;; Unlocks the clipping region and the memory, through <UnlockClipRegionVector>.
ClipRegion = $FE4689

.endscope


;; Has the port's clipping region as the first region, and locks it.
LockClipRegion = $FE4691

;; Has the port's visible region as the second region, and locks it.
LockVisibleRegion = $FE46A2

;; Locks the memory of the masks, and finds the places in it: the mask of the pixels, the masks of the three regions,
;; and their scans, through <PlaceScansVector>.
PlaceScans = $FE46B3

;; Unlocks the memory of the masks.
UnlockMasks = $FE4716

;; Starts the scans of the three regions, through <StartThreeScansVector>.
;; In: DrawLeft, DrawRight = the part of the lines
StartThreeScans = $FE471E

;; Goes to the line in <LineNumber> in the three regions, and makes the mask of the pixels when one of them has
;; changed, through <NextThreeScansVector>.
NextThreeScans = $FE4781

;; Starts the scans of the port's two regions, through <StartTwoScansVector>.
;; In: DrawLeft, DrawRight = the part of the lines
StartTwoScans = $FE47BF

;; Goes to the line in <LineNumber> in the port's two regions, and makes the mask of the pixels when one of them has
;; changed, through <NextTwoScansVector>.
NextTwoScans = $FE4806

;; Starts the scan of the first region, through <StartScanVector>.
;; In: DrawLeft, DrawRight = the part of the lines
StartScan = $FE4834

;; Goes to the line in <LineNumber> in the first region, and makes the mask of the pixels when it has changed, through
;; <NextScanVector>.
NextScan = $FE485F

;; Finds the first and last words of the masks for the part of the lines.
FindMaskWords = $FE4875

;; Starts the scan of a region, through <StartRegionScanVector>: clears its mask, and finds its first line.
;; In: ScanRegion = the region's address, Scan = the scan's, ScanMask = the mask's
StartRegionScan = $FE4891

;; Writes the mask's address and size to the scan.
SetScanMask = $FE4916

;; Has the scan start with the region's first line.
SetScanPlace = $FE492A

;; Clears the mask of the scan, for the words of the part.
ClearScanMask = $FE493F

;; Finds the words of a span in a mask, and the bits of the first and the last word.
;; In: X = the left edge, A = the column right of it
;; Out: ScanFirst = the first word, ScanLast = the last word, ScanFirstBits = the bits of the first, ScanLastBits =
;;   those of the last
FindSpan = $FE4953

;; The bits of a word from a pixel on. The first byte of a word has the pixels to the left.
SpanFirstBits = $FE4987

;; The bits of a word up to a pixel.
SpanLastBits = $FE49A7

;; Goes to the line in <LineNumber> in a region, through <NextRegionLineVector>, and changes the mask for the lines on
;; the way.
;; In: Scan = the scan's address
;; Out: zero = set when the mask stays as it was
NextRegionLine = $FE49C7

;; Gets the part of the line and the place in the region from the scan.
ReadScan = $FE4ADB

;; Turns the bits of a rectangle's span over in its mask. Goes on into <InvertSpan>.
InvertRectangleSpan = $FE4AFE

;; Turns the bits of a span over in the scan's mask.
;; In: ScanFirst = the first word, ScanLast = the last word, ScanFirstBits = the bits of the first, ScanLastBits =
;;   those of the last
InvertSpan = $FE4B17

;; Turns the bits of a span over, with the mask's bank as the data bank.
InvertWords = $FE4B2B

;; Makes the mask of the pixels from the masks of the three regions, through <ExpandThreeMasksVector>: two bits for a
;; pixel of 640 a line, or four for 320.
ExpandThreeMasks = $FE4B51

;; Makes the mask of the pixels from the masks of the port's two regions, through <ExpandTwoMasksVector>: two bits for
;; a pixel of 640 a line, or four for 320.
ExpandTwoMasks = $FE4B82

;; Makes the mask of the pixels from the mask of the first region, through <ExpandMaskVector>: two bits for a pixel of
;; 640 a line, or four for 320.
ExpandMask = $FE4BAF

;; Writes the pixels of 16 bits of a mask, for 640 pixels a line.
;; In: A = the bits, Y = the offset in the mask
;; Out: Y = the offset of the next word
ExpandWide = $FE4BD8

;; The same for 320 pixels a line.
;; In: A = the bits, Y = the offset in the mask
;; Out: Y = the offset of the next word
ExpandNarrow = $FE4BFD

;; The eight pixels of four bits for each byte of a region's mask.
PixelMasks320 = $FE4C3B

;; The eight pixels of two bits for each byte of a region's mask.
PixelMasks640 = $FE503B

;; PtInRgn: whether a region has a pixel.
;; Out: A = 0, carry = clear
PtInRgn = $FE523B

;; RectInRgn: whether a region and a rectangle share pixels.
;;
;; A bug of Apple's: the end takes the error from X, and the Memory Manager's is in A.
;; Out: A = 0 or the error, carry = set for an error
RectInRgn = $FE52C8

;; The bit of a column in a word: bit 15 for the leftmost one.
ColumnBit = $FE5390

;; The rest of <RectInRgn>: looks at the bits of the first line, and at the lines that follow.
FinishRectInRgn = $FE53B0

;; Whether a region is open.
;; Out: carry = set when it is, PointsHandle = the handle of its points
FindOpenRegion = $FE5421

;; Adds a point to a list.
;; In: A = the line, X = the column, Y = the offset
;; Out: Y = the next offset
AddPoint = $FE5436

;; Adds the corners of the rectangle at <ShapeTop> to the open region, through <AddRectToRegionVector>.
;;
;; A bug of Apple's: with an error, the offset of the points is still on the stack, so the return goes wrong.
;; Out: A = the error, carry = set for an error
AddRectToRegion = $FE5440

;; Adds a line to the open region, through <AddLineToRegionVector>: two points for each place where it goes to another
;; column.
;; In: ShapeTop = the line of the start, ShapeLeft = its column, ShapeBottom = the line of the end, ShapeRight = its
;;   column
;; Out: A = the error, carry = set for an error
AddLineToRegion = $FE54A2

;; Adds the points of the first region to the open one, through <AddRegionToRegionVector>.
;; In: RegionA = the handle
;; Out: A = the error, carry = set for an error
AddRegionToRegion = $FE5604

;; Removes the points that a list has twice, or any even number of times, and keeps one of the others, through
;; <DropPairsVector>.
;; In: Points = the list, in order, PointCount = the count
;; Out: PointCount = the new count
DropPairs = $FE56ED

;; Sorts the points by line and column, through <SortPointsVector>. It is a quicksort, which has the parts that wait
;; on the stack.
;; In: Points = the list, PointCount = the count
SortPoints = $FE57A1

;; Makes the first region from a list of points in order, through <PointsToRegionVector>.
;; In: Points = the list, PointCount = the count, RegionA = the region's handle, RegionAData = its address
;; Out: carry = set for an error
PointsToRegion = $FE58A8

;; OpenRgn: from now on lines and frames add to a region, and nothing is drawn.
;; Out: A = 0 or the error, carry = set for an error
OpenRgn = $FE59B7

;; CloseRgn: ends the open region, and makes the caller's region from its points.
;; Out: A = 0 or the error, carry = set for an error
CloseRgn = $FE5A05

;; Finds the lines of the first region. A rectangle gets its lines in the memory of the spans.
;; Out: LinesA = the address, PlaceA = the offset of the first line
PlaceLinesA = $FE5A86

;; The same for the second region.
;; Out: LinesB = the address, PlaceB = the offset of the first line
PlaceLinesB = $FE5AE4

;; The columns that both lines of spans have.
SectSpans = $FE5B4B

;; The columns of the first line that the second one does not have.
SubtractSpans = $FE5B51

;; The columns that one of the lines has.
JoinSpans = $FE5B58

;; Takes <InsetBy> columns from both ends of each span, or adds them for a negative one.
;;
;; A bug of Apple's in ROM 00 and ROM 01: for a span that now meets the last one, its start becomes the end of the last
;; one, not its end.
InsetSpans = $FE5C05

;; The columns that only one of the lines has.
;; In: Source = the first line, SecondPlace = the second one, TargetPlace = the result
ExclusiveOrSpans = $FE5C84

;; Makes a list of points from the first and the second region, or from the first one for <InsetRgn>, through
;; <CombineRegionsVector>.
;; In: X = the columns of an inset, RegionOperation = the operation, PointCount = the size for the list
;; Out: A = the error, carry = set for an error
CombineRegions = $FE5CD4

;; The routine for the spans of each operation.
RegionOperations = $FE5DFD

;; The rest of <CombineRegions>: adds the points where the result changes against the line before.
;;
;; A bug of Apple's in ROM 00 and ROM 01: the way out for an error calls code that ends with rtl, which takes a byte of
;; the error for the bank. So an error does not come back.
;; Out: A = the error, carry = set for an error
CombineResult = $FE5E07

;; Whether the first region has pixels.
;; Out: negative = set when it has
HasAreaA = $FE5E9B

;; Whether the second region has pixels.
;; Out: negative = set when it has
HasAreaB = $FE5EB2

;; Finds the rectangle that the rectangles of the first and the second region share.
;; Out: OuterTop, OuterLeft, OuterBottom, OuterRight = the rectangle
SectBounds = $FE5EC9

;; SectRgn: finds the pixels that two regions share.
;; Out: A = 0 or the error, carry = set for an error
SectRgn = $FE5EFE

;; UnionRgn: finds the pixels that one of two regions has.
;; Out: A = 0 or the error, carry = set for an error
UnionRgn = $FE5F07

;; DiffRgn: finds the pixels of a region that another one does not have.
;; Out: A = 0 or the error, carry = set for an error
DiffRgn = $FE5F10

;; XorRgn: finds the pixels that only one of two regions has.
;; Out: A = 0 or the error, carry = set for an error
XorRgn = $FE5F19

;; Finds the result of an operation on two regions.
;; In: A = the operation
;; Out: A = 0 or the error, carry = set for an error
OperateOnRegions = $FE5F22

;; Unlocks the first and the second region.
UnlockBothRegions = $FE6078

;; InsetRgn: moves the sides of a region inward, or outward for negative distances.
;; Out: A = 0 or the error, carry = set for an error
InsetRgn = $FE6085

;; Moves the left and right sides of the first region, and exchanges its lines and columns.
;; In: X = the distance
InsetAndTurn = $FE60F3

;; OffsetRgn: moves a region.
;; Out: A = 0, carry = clear
OffsetRgn = $FE61C4

;; MapRgn: moves and stretches a region like one rectangle to another.
;; Out: A = 0 or the error, carry = set for an error
MapRgn = $FE6245

;; Gets the two rectangles of the caller.
;; In: 11,s = the address of the rectangle that is mapped to, 15,s = that of the rectangle that is mapped from
ReadMapRectangles = $FE634C

;; Finds the sizes of the two rectangles, through `FindMapSizesVector`, but not in ROM 00.
;;
;; A bug of Apple's in ROM 00: <HalfHeight>, <ToWidth> and <HalfWidth> are not in the direct page there but at $0100 to
;; $0105 of the program's data bank.
FindMapSizes = $FE638F

;; Maps the point in <MapLine> and <MapColumn>.
MapPoint = $FE63BC

;; Maps a point in memory.
;; In: RegionBData = the address, Y = the offset of the point
MapPointAt = $FE6477

;; MapRect: moves and stretches a rectangle like one rectangle to another.
;; Out: A = 0, carry = clear
MapRect = $FE6491

;; MapPt: moves a point like one rectangle to another.
;; Out: A = 0, carry = clear
MapPt = $FE64B2

;; CharWidth: gives the width of a character.
;; Out: A = 0, carry = clear
CharWidth = $FE64CD

;; StringWidth: gives the width of a string with its length.
;; Out: A = 0, carry = clear
StringWidth = $FE64E2

;; TextWidth: gives the width of a count of characters.
;; Out: A = 0, carry = clear
TextWidth = $FE6508

;; CStringWidth: gives the width of a string that a zero byte ends.
;; Out: A = 0, carry = clear
CStringWidth = $FE6525

;; Goes to the standard procedure that measures text: the vector or the program's own.
;; In: A = the kind of text
;; Out: MeasuredWidth = the width
CallMeasure = $FE653E

;; Measures text, through <StdTxMeasVector>.
;; In: Verb = the kind of text
;; Out: MeasuredWidth = the width
StdTxMeas = $FE6556

;; The routine for each kind of text.
MeasureRoutines = $FE655D

;; Measures one character.
;; Out: MeasuredWidth = the width
MeasureCharacter = $FE6563

;; Measures a text.
;; Out: MeasuredWidth = the width
MeasureCharacters = $FE6571

;; DrawChar: draws a character.
;; Out: A = 0, carry = clear
DrawChar = $FE6586

;; DrawString: draws a string with its length.
;; Out: A = 0, carry = clear
DrawString = $FE6597

;; DrawText: draws a count of characters.
;; Out: A = 0, carry = clear
DrawText = $FE65B9

;; DrawCString: draws a string that a zero byte ends.
;; Out: A = 0, carry = clear
DrawCString = $FE65D2

;; Goes to the standard procedure that draws text: the vector or the program's own.
;; In: A = the kind of text
CallText = $FE65E7

;; Draws text, through <StdTextVector>.
;; In: Verb = the kind of text
StdText = $FE65FF

;; The routine for each kind of text.
TextRoutines = $FE660D

;; Draws one character, through <DrawOneCharacterVector>.
DrawOneCharacter = $FE6613

;; Draws a text, through <DrawCharactersVector>. Characters left of the clip only move the pen, and the text buffer
;; has those up to the clip's right edge.
DrawCharacters = $FE666E

;; Finds how far a character may reach over the clip: the most that the font has, and the port's extra widths, through
;; <FindTextReachVector>.
;; Out: TextReach = the reach, and one more
FindTextReach = $FE6725

;; CharBounds: finds the rectangle around a character, as it would be drawn at the pen.
;; Out: A = 0, carry = clear
CharBounds = $FE674E

;; StringBounds: finds the rectangle around a string with its length.
;; Out: A = 0, carry = clear
StringBounds = $FE6767

;; TextBounds: finds the rectangle around a count of characters.
;; Out: A = 0, carry = clear
TextBounds = $FE6791

;; CStringBounds: finds the rectangle around a string that a zero byte ends.
;; Out: A = 0, carry = clear
CStringBounds = $FE67B2

;; Goes to the standard procedure that finds the bounds of text: the vector or the program's own.
;; In: A = the kind of text
CallTextBounds = $FE67CF

;; Finds the bounds of text, through <StdTxBndsVector>.
;; In: Verb = the kind of text, Result = the rectangle's address
StdTxBnds = $FE67E7

;; The routine for each kind of text.
BoundsRoutines = $FE67EE

;; Finds the bounds of one character: its image, and what the pen moves, through <OneCharacterBoundsVector>.
OneCharacterBounds = $FE67F4

;; Finds the bounds of a text, through <CharactersBoundsVector>.
CharactersBounds = $FE686A

;; GetFontInfo: gives the lines above and below the base line, the widest character, and the lines between two lines
;; of text.
;; Out: A = 0, carry = clear
GetFontInfo = $FE6906

;; Writes the four words of <GetFontInfo>, through <ReadFontInfoVector>.
;; In: Work2 = the address
ReadFontInfo = $FE6918

;; GetFGSize: gives the size of the font's record for <GetFontGlobals>.
;; Out: A = 0, carry = clear
GetFGSize = $FE6939

;; Gives the size of the record, through <FontGlobalsSizeVector>.
;; Out: A = the size
FontGlobalsSize = $FE6945

;; Gets the address of a handle.
;; In: A = the low word of the handle, X = the high word
;; Out: A = the low word of the address, X = the high word
ReadHandle = $FE6949

;; GetROMFont: describes the font in the ROM.
;; Out: A = 0, carry = clear
GetROMFont = $FE6956

;; Writes the description of the ROM's font.
;; In: Result = the address
DescribeRomFont = $FE696B

;; The name of the ROM's font, with its length.
RomFontName = $FE69A9

;; GetFontLore: gives as much of the record of <GetFontGlobals> as the caller has room for.
;; Out: A = 0, carry = clear
GetFontLore = $FE69B1

;; Writes the font's family, style, size, version, widest character and reach, and in ROM 03 the high word of the
;; offset to its widths.
;; In: Result = the address, Work2 = the bytes to write
;; Out: Work2 = the bytes that are written
ReadFontLore = $FE69CE

;; InflateTextBuffer: makes the text buffer larger when a font needs it. An error is lost.
;; Out: A = 0, carry = clear
InflateTextBuffer = $FE6A78

;; Makes the text buffer larger when it has not enough lines or words.
;; In: NewBufferLines = the lines, NewBufferForced = the widest character
GrowTextBuffer = $FE6A8D

;; GetFontGlobals: gives the font's family, style, size, version, widest character and reach, and in ROM
;; 03 the high word of the offset to its widths.
;; Out: A = 0, carry = clear
GetFontGlobals = $FE6AE9

;; Finds the character's offset and width, with the text's style and the port's extra widths, through
;; <FindCharacterVector>.
;; In: Character = the character
;; Out: A = the offset in the high byte and the width in the low byte, Y = the character's offset in the tables. For a
;;   fast font in ROM 03, A = the width, Y = the character
FindCharacter = $FE6B04

;; Finds the character's entry in the font's table, or the one of the missing character, through
;; <CharacterEntryVector>.
;; In: A = the character
;; Out: A = the entry, Y = its offset
CharacterEntry = $FE6B1C

;; Gives the character the width that the port's font flags ask for, through <StyleWidthVector>.
;; In: A = the entry
;; Out: A = the entry with that width
StyleWidth = $FE6B3A

;; Adds the width for bold text, and the port's extra widths, through <AddExtraWidthVector>.
;; In: A = the entry
;; Out: A = the entry with the new width
AddExtraWidth = $FE6B57

;; Gets the next character of the text, through <NextCharacterVector>.
;; Out: carry = set at the end, Character = the character
NextCharacter = $FE6B78

;; Moves the pen over the rest of the text, through <SkipCharactersVector>.
SkipCharacters = $FE6BA7

;; Finds the part of the port that text may change, through <ClipTextVector>.
;; Out: carry = set when there is none, or when the pen is hidden, overflow = set in ROM 03 for text that a fast
;;   font can draw: plain black text on white with 640 pixels a line, and a clip that is a rectangle
ClipText = $FE6BBA

;; Cuts the part to what the text buffer has, through <ClipTextBufferVector>.
;; Out: carry = set when nothing shows
ClipTextBuffer = $FE6BD9

;; Finds the addresses of the first lines in the image and in the text buffer, and the first word and the count of
;; words of a line, through <PlaceTextBufferVector>.
PlaceTextBuffer = $FE6C2A

;; Gets all that text needs of the port's font, through <ReadFontVector>. In ROM 03, A is $FFFF for a caller that can
;; draw with a fast font, and 0 for one that needs the font itself.
ReadFont = $FE6CB6

;; Gets the text buffer, and finds its place so that the pen has the same place in a word, through
;; <StartTextBufferVector>.
StartTextBuffer = $FE6DCE

;; Makes the handle of the text buffer, through <NewTextBufferVector>.
;; Out: A = 0 or the error, carry = set for an error
NewTextBuffer = $FE6E17

;; Clears the words from <InkLeft> to <InkRight> in the text buffer, through <ClearTextBufferVector>.
;; In: InkLeft = the first word, InkRight = the last word
ClearTextBuffer = $FE6E45

;; Clears what the last text has left in the text buffer, through <ClearUsedTextVector>.
ClearUsedText = $FE6E8E

;; Makes the text bold and underlined, through <StyleTextVector>.
StyleText = $FE6EA9

;; Finds the bounds of bold and underlined text, through <StyleBoundsVector>.
StyleBounds = $FE6EAD

;; Makes the text bold: turns on the pixel right of each pixel, through <EmboldenTextVector>. A bug of Apple's in ROM
;; 00: in a line of more than one word, the pixel right of the last one is lost when it is in the next word.
EmboldenText = $FE6ECB

;; Underlines the text on the second line below the base line, through <UnderlineTextVector>. The line stays away from
;; the pixels that reach below it.
UnderlineText = $FE6F70

;; Adds the image of a character to the text buffer, and moves the place, through <AddCharacterVector>.
;; In: Character = the character
AddCharacter = $FE70BC

;; Gives the text buffer the size for characters of <NewBufferWidth> and <NewBufferLines>, through
;; <SizeTextBufferVector>.
;; Out: A = 0 or the error, carry = set for an error
SizeTextBuffer = $FE721D

;; Gives the text buffer lines and words, through <SetTextBufferVector>.
;; Out: A = 0 or the error, carry = set for an error
SetTextBuffer = $FE72A2

;; Draws the text buffer to the image, through <DrawTextBufferVector>. The modes from 4 on change only the pixels of
;; the characters, and skip words without any unless the text is inverted.
DrawTextBuffer = $FE72F6

;; The jumps of <ChooseTextSlab>: eight modes for 640 pixels a line, and eight for 320.
TextSlabJumps = $FE7479

;; Sets the first of <QuickDrawVectors> for the mode of the text, through <ChooseTextSlabVector>.
;; In: A = the mode
ChooseTextSlab = $FE74B9

;; Copies the text's color and the background's. For 320 pixels a line: eight pixels, two words of the image.
;; In: A = the eight bits of the text buffer
TextCopy320 = $FE74EB

;; Copies the text's color and the background's. For 640 pixels a line: eight pixels, a word of the image.
;; In: A = the eight bits of the text buffer
TextCopy640 = $FE7544

;; Turns on the bits of the text's color and the background's (OR). For 320 pixels a line: eight pixels, two words of
;; the image.
;; In: A = the eight bits of the text buffer
TextOr320 = $FE7574

;; Turns on the bits of the text's color and the background's (OR). For 640 pixels a line: eight pixels, a word of the
;; image.
;; In: A = the eight bits of the text buffer
TextOr640 = $FE75B3

;; Turns the image over with the bits of the text's color and the background's (exclusive OR). For 320 pixels a line:
;; eight pixels, two words of the image.
;; In: A = the eight bits of the text buffer
TextExclusiveOr320 = $FE75D6

;; Turns the image over with the bits of the text's color and the background's (exclusive OR). For 640 pixels a line:
;; eight pixels, a word of the image.
;; In: A = the eight bits of the text buffer
TextExclusiveOr640 = $FE7615

;; Turns off the bits of the text's color and the background's (bit clear). For 320 pixels a line: eight pixels, two
;; words of the image.
;; In: A = the eight bits of the text buffer
TextBitClear320 = $FE7638

;; Turns off the bits of the text's color and the background's (bit clear). For 640 pixels a line: eight pixels, a
;; word of the image.
;; In: A = the eight bits of the text buffer
TextBitClear640 = $FE767D

;; Copies the text's color to the pixels of the characters. For 320 pixels a line: eight pixels, two words of the
;; image.
;; In: A = the eight bits of the text buffer
TextForeCopy320 = $FE76A3

;; Copies the text's color to the pixels of the characters. For 640 pixels a line: eight pixels, a word of the image.
;; In: A = the eight bits of the text buffer
TextForeCopy640 = $FE76EA

;; Turns on the bits of the text's color in the pixels of the characters (OR). For 320 pixels a line: eight pixels,
;; two words of the image.
;; In: A = the eight bits of the text buffer
TextForeOr320 = $FE7711

;; Turns on the bits of the text's color in the pixels of the characters (OR). For 640 pixels a line: eight pixels, a
;; word of the image.
;; In: A = the eight bits of the text buffer
TextForeOr640 = $FE773B

;; Turns the image over with the text's color in the pixels of the characters (exclusive OR). For 320 pixels a line:
;; eight pixels, two words of the image.
;; In: A = the eight bits of the text buffer
TextForeExclusiveOr320 = $FE7753

;; Turns the image over with the text's color in the pixels of the characters (exclusive OR). For 640 pixels a line:
;; eight pixels, a word of the image.
;; In: A = the eight bits of the text buffer
TextForeExclusiveOr640 = $FE777D

;; Turns off the bits of the text's color in the pixels of the characters (bit clear). For 320 pixels a line: eight
;; pixels, two words of the image.
;; In: A = the eight bits of the text buffer
TextForeBitClear320 = $FE7795

;; Turns off the bits of the text's color in the pixels of the characters (bit clear). For 640 pixels a line: eight
;; pixels, a word of the image.
;; In: A = the eight bits of the text buffer
TextForeBitClear640 = $FE77C5

;; What the font's handle points to: the font's address, and a handle's attributes, none.
SystemFontPointer = $FE77E0

;; The part of the font's record that the IIgs adds. Its first word is the offset of the other part, in words.
SystemFontRecord = $FE77E6

;; The part that the Macintosh's fonts have too.
SystemFontHead = $FE77F2

SystemFontWidthsOffset = $FE7802

;; The image of all characters side by side, 8 lines of 138 bytes.
SystemFontImage = $FE780C

;; The column in the image where each character starts, then the missing character's, and the end of the image.
SystemFontPlaces = $FE7C5C

;; The offset from the pen, in the high byte, and the width of each character, and of the missing one. $FFFF is for a
;; character that the font does not have.
SystemFontWidths = $FE7E60

;; FrameOval: draws the frame of an oval with the pen, inside of its rectangle.
;; Out: A = 0 or the error, carry = set for an error
FrameOval = $FE8064

;; PaintOval: fills an oval with the pen's pattern.
;; Out: A = 0 or the error, carry = set for an error
PaintOval = $FE8086

;; EraseOval: fills an oval with the background's pattern.
;; Out: A = 0 or the error, carry = set for an error
EraseOval = $FE809A

;; InvertOval: turns the pixels of an oval over.
;; Out: A = 0 or the error, carry = set for an error
InvertOval = $FE80AE

;; FillOval: fills an oval with a pattern.
;; Out: A = 0 or the error, carry = set for an error
FillOval = $FE80C2

;; Goes to the standard procedure of ovals: the vector or the program's own.
;; In: X = the verb
CallOval = $FE80E2

;; Draws an arc, through <StdArcVector>.
;; In: Verb = the verb
;; Out: A = 0 or the error, carry = set for an error
StdArc = $FE8115

;; Draws an oval, through <StdOvalVector>.
;; In: Verb = the verb
;; Out: A = 0 or the error, carry = set for an error
StdOval = $FE811A

;; Draws a rounded rectangle, through <StdRRectVector>. Goes on into <DrawArcShape>.
;; In: Verb = the verb
;; Out: A = 0 or the error, carry = set for an error
StdRRect = $FE811F

;; Draws an oval, a rounded rectangle or an arc, through <DrawArcShapeVector>.
;; In: A = the kind of shape, Verb = the verb
;; Out: A = 0 or the error, carry = set for an error
DrawArcShape = $FE8122

;; FrameRRect: draws the frame of a rounded rectangle with the pen, inside of its rectangle.
;; Out: A = 0 or the error, carry = set for an error
FrameRRect = $FE814C

;; PaintRRect: fills a rounded rectangle with the pen's pattern.
;; Out: A = 0 or the error, carry = set for an error
PaintRRect = $FE8176

;; EraseRRect: fills a rounded rectangle with the background's pattern.
;; Out: A = 0 or the error, carry = set for an error
EraseRRect = $FE8195

;; InvertRRect: turns the pixels of a rounded rectangle over.
;; Out: A = 0 or the error, carry = set for an error
InvertRRect = $FE81B4

;; FillRRect: fills a rounded rectangle with a pattern.
;; Out: A = 0 or the error, carry = set for an error
FillRRect = $FE81D3

;; Goes to the standard procedure of rounded rectangles: the vector or the program's own.
;; In: X = the verb
CallRoundRectangle = $FE81FE

;; FrameArc: draws the frame of a part of an oval, like a piece of pie, with the pen, inside of its rectangle.
;; Out: A = 0 or the error, carry = set for an error
FrameArc = $FE8220

;; PaintArc: fills a part of an oval, like a piece of pie, with the pen's pattern.
;; Out: A = 0 or the error, carry = set for an error
PaintArc = $FE823F

;; EraseArc: fills a part of an oval, like a piece of pie, with the background's pattern.
;; Out: A = 0 or the error, carry = set for an error
EraseArc = $FE825E

;; InvertArc: turns the pixels of a part of an oval, like a piece of pie, over.
;; Out: A = 0 or the error, carry = set for an error
InvertArc = $FE827D

;; FillArc: fills a part of an oval, like a piece of pie, with a pattern.
;; Out: A = 0 or the error, carry = set for an error
FillArc = $FE829C

;; Goes to the standard procedure of arcs: the vector or the program's own.
;; In: X = the verb
CallArc = $FE82C4

;; Copies the caller's rectangle to <ShapeTop> and to the oval's record.
ReadShape = $FE82F0

;; Copies the size of the corners to the oval's record.
ReadCorners = $FE830E

;; Gets the angles of an arc.
ReadAngles = $FE831A

;; Finds the angle of a line, through <SlopeToAngleVector>. Nothing in the ROM calls it.
;; In: SlopeToAngle::Slope = the columns for one line up, a fixed-point number
;; Out: SlopeToAngle::Angle = the angle in degrees
SlopeToAngle = $FE8323

;; Finds the slope of a line, through <AngleToSlopeVector>.
;; In: SlopeToAngle::Angle = the angle in degrees
;; Out: SlopeToAngle::Tangent = the columns for one line down, a fixed-point number
AngleToSlope = $FE836C

;; Finds the tangent of an angle from 0 to 90 degrees.
;; In: SlopeToAngle::Angle = the angle
;; Out: SlopeToAngle::Tangent = the tangent, a fixed-point number
FindTangent = $FE83B2

;; The whole part of the tangent for 60 to 89 degrees.
TangentWholes = $FE83E9

;; The fraction of the tangent for 0 to 90 degrees.
TangentFractions = $FE8407

;; Prepares an oval, or a rectangle with round corners, for <StepOval>, through <StartOvalVector>.
;; In: X = the offset of the oval in the work area, with its rectangle and the size of its corners
StartOval = $FE84BD

;; Goes to the next line of an oval: moves both ends until the square of the width fits, through <StepOvalVector>.
;; In: X = the offset of the oval in the work area, LineNumber = the line
StepOval = $FE8587

;; Draws the frame of an arc's shape, unless the pen has no size.
FrameArcShape = $FE866D

;; Gets the size of the pen, or returns to the caller's caller when it is empty.
;; Out: ReadPenSize::PenAcross = the width, ReadPenSize::PenDown = the height
ReadPenSize = $FE8673

;; Draws an oval, a rounded rectangle or an arc line by line, through <FillArcShapeVector>.
FillArcShape = $FE868B

;; Brings an angle to the range from 0 to 359.
;; In: A = the angle, negative = its sign
;; Out: A = the angle
ToFullTurn = $FE8A59

;; Exchanges the two edges of an arc for the lower half.
SwapEdges = $FE8A6C

;; Draws the part of a line that shows, from <ShapeLeft> to <ShapeRight>.
DrawSpan = $FE8A95

;; Adds the points of an oval to the open region, through <AddOvalToRegionVector>.
;; Out: carry = set for an error
AddOvalToRegion = $FE8AC0

;; Adds a point on this line, or returns to the caller's caller for an error.
;; In: A = the column
;; Out: X = the offset of the oval in the work area
AddOvalPoint = $FE8B5B

;; FramePoly: draws the lines of a polygon with the pen.
;; Out: A = 0 or the error, carry = set for an error
FramePoly = $FE8BA0

;; PaintPoly: fills a polygon with the pen's pattern.
;; Out: A = 0 or the error, carry = set for an error
PaintPoly = $FE8BA5

;; ErasePoly: fills a polygon with the background's pattern.
;; Out: A = 0 or the error, carry = set for an error
ErasePoly = $FE8BAA

;; InvertPoly: turns the pixels of a polygon over.
;; Out: A = 0 or the error, carry = set for an error
InvertPoly = $FE8BAF

;; FillPoly: fills a polygon with a pattern.
;; Out: A = 0 or the error, carry = set for an error
FillPoly = $FE8BC5

;; Goes to the standard procedure of polygons: the vector or the program's own.
;; In: X = the verb
CallPolygon = $FE8BDF

;; Draws a polygon, through <StdPolyVector>. For the frame, ROM 00 has the bug of <FramePolygon>.
;; In: Verb = the verb, RegionA = the polygon's handle
;; Out: A = 0 or the error, carry = set for an error
StdPoly = $FE8BF7

;; The routine of each verb but the frame's.
PolygonRoutines = $FE8C0B

;; Draws the lines of a polygon. In ROM 01 their errors are lost. A bug of Apple's in ROM 00: without an error A is the
;; low word of the polygon's handle, which <FramePoly> gives as an error.
;;
;; A bug of Apple's in ROM 03: it has lost its return, so it goes on into <PaintPolygon>, and the polygon is painted
;; too.
;; Out: A = 0, carry = clear, in ROM 01. In ROM 00 A = the error or the handle's low word, or 0 for a hidden pen
FramePolygon = $FE8C13

;; Paints a polygon as a region.
;; Out: A = 0 or the error, carry = set for an error
PaintPolygon = $FE8C22

;; Erases a polygon as a region.
;; Out: A = 0 or the error, carry = set for an error
ErasePolygon = $FE8C38

;; Inverts a polygon as a region.
;; Out: A = 0 or the error, carry = set for an error
InvertPolygon = $FE8C4E

;; Fills a polygon as a region.
;; Out: A = 0 or the error, carry = set for an error
FillPolygon = $FE8C64

;; Gives the port the pen's level and the open region that <SaveOpenRegion> has put on the stack.
;; In: A = 0 or the error
;; Out: A = 0 or the error, carry = set for an error
RestoreOpenRegion = $FE8C77

;; Puts the port's open region and the pen's level on the stack, below the return address, and leaves the port without
;; a region and with a pen that draws.
SaveOpenRegion = $FE8C8E

;; Makes a region from the lines of a polygon.
;;
;; A bug of Apple's in ROM 00 and ROM 01: without the memory for the region, the space for its handle stays on the stack
;; and the return goes wrong.
;; Out: RegionC = the region's handle, carry = set for an error, A = the error
MakePolygonRegion = $FE8CB0

;; Disposes of the region of a polygon.
DisposePolygonRegion = $FE8D0A

;; Draws the lines of a polygon, and the one from its last to its first point.
;;
;; A bug of Apple's in ROM 00 and ROM 01: a polygon without points gives a set carry, and the end takes A from the
;; stack. So for that and for an error of the last line A is the low word of the handle. ROM 03 gives no error for
;; either.
;; In: A = the low word of the handle, X = the high word
;; Out: carry = set for an error, A = the error of a line but the last. In ROM 03 A = 0, carry = clear otherwise
DrawPolygonLines = $FE8D16

;; OpenPoly: makes a polygon, to which lines add from now on, and nothing is drawn.
;; Out: A = 0 or the error, carry = set for an error
OpenPoly = $FE8D9D

;; ClosePoly: ends the open polygon, and finds its rectangle.
;; Out: A = 0 or the error, carry = set for an error
ClosePoly = $FE8DFE

;; KillPoly: disposes of a polygon.
;; Out: A = 0 or the error, carry = set for an error
KillPoly = $FE8EAA

;; OffsetPoly: moves a polygon.
;; Out: A = 0, carry = clear
OffsetPoly = $FE8EBC

;; MapPoly: moves and stretches a polygon like one rectangle to another.
;; Out: A = 0, carry = clear
MapPoly = $FE8EEA

;; Adds a line to the open polygon, if there is one, through <AddToPolygonVector>.
;; In: ShapeTop = the line of the start, ShapeLeft = its column, ShapeBottom = the line of the end, ShapeRight = its
;;   column
;; Out: A = 0 or the error, carry = set for an error
AddToPolygon = $FE8F1D

;; The functions of the Miscellaneous Tools: the count of entries with this one, and each function's address less one.
MiscellaneousFunctions = $FE900A

;; MTBootInit: starts with no heartbeat tasks, the tick counter at 0, no mouse and a table of IDs: with one, the
;; Miscellaneous Tools' own, in ROM 01, and with none in ROM 00 and ROM 03. Without the memory for the table the machine
;; stops. A bug of Apple's: the parameters for <SysFailMgr> are the wrong way about, so the error is 0 and the message's
;; address $000025.
;; Out: A = 0, carry = clear
MTBootInit = $FE90BE

;; The byte after <MiscellaneousFunctions>.
MiscellaneousFunctionsEnd = $FE90BE

;; MTStartUp: does nothing. MTShutDown and functions 7 and 8 do the same.
;; Out: A = 0, carry = clear
MTStartUp = $FE9115

;; MTReset: drops the heartbeat tasks and the mouse. The tick counter and the IDs stay.
;; Out: A = 0, carry = clear
MTReset = $FE9118

;; MTVersion: puts the version in the caller's result: 1.0 in ROM 00, 2.0 in ROM 01, and 3.0 in ROM 03.
;; Out: A = 0, carry = clear
MTVersion = $FE9133

;; MTStatus: puts "true" in the caller's result.
;; Out: A = 0, carry = clear
MTStatus = $FE913B

;; Gets the address of the table of IDs, from its handle.
;; Out: X = the address, Y = its bank, B = its bank
FindIdTable = $FE9143

;; WriteBRam: writes the whole of the battery-powered memory from 256 bytes of a program's.
;; Out: A = 0, carry = clear
;; Entry:
;;   Failed = ends a function that gets D off the stack, with <ERROR_CLOCK_FAILED>
WriteBRam = $FE915D

.scope WriteBRam continued

;; The memory was bad. All its settings have their standard values now.
Failed = $FE917B

.endscope


;; ReadBRam: reads the whole of the battery-powered memory into 256 bytes of a program's. In ROM 03 they come from the
;; copy in memory, without an error.
;; Out: A = 0 or the error, carry = set for an error
ReadBRam = $FE9181

;; WriteBParam: writes a byte of the battery-powered memory. It reads the whole memory first, and writes the whole
;; memory. An error of the read is lost, and the write has none. In ROM 00 the return goes wrong after an error of the
;; read.
;; Out: A = 0, carry = clear
WriteBParam = $FE91A3

;; ReadBParam: reads a byte of the battery-powered memory. In ROM 03 it comes from the copy in memory, without
;; an error.
;; Out: A = 0 or the error, carry = set for an error
ReadBParam = $FE91BB

;; ReadTimeHex: reads the time into the 8 bytes of the caller's result. Days and months count from 0, the weekday from
;; 1 for Sunday, and the year from 1900.
;;
;; The month comes from the day of the year by a division: from March on, a month starts about 30.6 days after the one
;; before it. 3919/128 is 30.6.
;; Out: A = 0 or the error, carry = set for an error
;; Uses: TimeWork
ReadTimeHex = $FE91D7

;; Calls <LongDivide>, which wants the return addresses that the dispatcher leaves.
CallLongDivide = $FE937F

;; Calls <UDivide> in the same way.
CallUDivide = $FE9384

;; WriteTimeHex: sets the clock. The day has to be one of its month, but the code does not check the month, the hour,
;; the minute or the second.
;; Out: A = 0 or the error, carry = set for an error
;; Uses: TimeWork
WriteTimeHex = $FE9389

;; Calls <Multiply>, which wants the return addresses that the dispatcher leaves.
CallMultiply = $FE9536

;; The days of the months, and after them those of February in a leap year.
MonthLengths = $FE953B

;; ReadAsciiTime: writes the date and the time as 20 characters with their high bit set, in the order and with the
;; hours that the Control Panel has. "12/31/86 11:59:59 PM" has all of them.
;; Out: A = 0 or the error, carry = set for an error
ReadAsciiTime = $FE9548

;; Calls <ReadTimeHex>, which wants the return addresses that the dispatcher leaves.
CallReadTimeHex = $FE964C

;; Makes the last two decimal digits of a number.
;; In: A = the number, a byte
;; Out: A = the digits' characters with their high bit set, the first in the low byte
;; Keeps: X, Y
GetTwoDigits = $FE9651

;; SetVector: sets one of the vectors in bank $E1, a jump each. ROM 03 does not look whether there is such a vector.
;; Out: A = 0 or the error, carry = set for an error
SetVector = $FE967C

;; GetVector: gives the address in one of the vectors in bank $E1. ROM 03 does not look whether there is such a vector.
;; Out: A = 0 or the error, carry = set for an error
GetVector = $FE96A4

;; SetHeartBeat: adds a task at the end of the heartbeat's list, and has <HeartBeatInterrupt> handle vertical
;; blanking. The call does not turn the interrupt on.
;;
;; A task starts with the address of the next, a count of ticks and <HEARTBEAT_SIGNATURE>, and its code follows.
;; Out: A = 0 or the error, carry = set for an error
SetHeartBeat = $FE96C9

;; DelHeartBeat: takes a task out of the heartbeat's list.
;; Out: A = 0 or the error, carry = set for an error
DelHeartBeat = $FE97A9

;; ClrHeartBeat: takes all tasks out of the heartbeat's list.
;; Out: A = 0, carry = clear
ClrHeartBeat = $FE9866

;; Handles vertical blanking for the heartbeat: counts a tick, and takes 1 off the count of each task whose count is
;; not 0 yet. A task whose count gets to 0 runs, and sets its count again if it wants to go on.
;; Out: carry = clear
HeartBeatInterrupt = $FE9874

;; SysFailMgr: stops the machine, with an error's number and a message, or the firmware's own message for the address
;; 0. It goes to <SystemDeathVector> and never returns.
;;
;; A bug of Apple's in ROM 00 and ROM 01: the test looks at the low word of the message's address twice, so a message at
;; the start of a bank counts as none.
SysFailMgr = $FE98FA

;; GetAddr: gives the address of one of the firmware's variables.
;; Out: A = 0 or the error, carry = set for an error
GetAddr = $FE9909

;; The addresses that <GetAddr> gives.
FirmwareAddresses = $FE9928

;; ReadMouse: reads the mouse's position, status and mode into the caller's results.
;; Out: A = 0 or the error, carry = set for an error
ReadMouse = $FE9964

;; SetMouse: sets the mouse's mode.
;; Out: A = 0 or the error, carry = set for an error
SetMouse = $FE99A2

;; ClampMouse: sets the limits of the mouse's position.
;; Out: A = 0 or the error, carry = set for an error
ClampMouse = $FE99B8

;; PosMouse: sets the mouse's position.
;; Out: A = 0 or the error, carry = set for an error
PosMouse = $FE9A23

;; ServeMouse: asks whether the mouse interrupted, and gives its status.
;; Out: A = 0 or the error, carry = set for an error
ServeMouse = $FE9A55

;; GetMouseClamp: gives the limits of the mouse's position. For the built-in mouse they are the ones that the firmware
;; keeps. A mouse card gives them itself, a byte at a time.
;; Out: A = 0 or the error, carry = set for an error
GetMouseClamp = $FE9A75

;; Asks a mouse card for a byte of its limits.
;; In: ClampLow = the byte's number
;; Out: A = the byte
GetClampByte = $FE9B1D

;; ClearMouse: sets the mouse's position to 0.
;; Out: A = 0 or the error, carry = set for an error
ClearMouse = $FE9B36

;; HomeMouse: sets the mouse's position to its low limits.
;; Out: A = 0 or the error, carry = set for an error
HomeMouse = $FE9B47

;; InitMouse: finds the mouse firmware in the slot of the parameter, or for 0 in the highest slot with one, and starts
;; it.
;; Out: A = 0 or the error, carry = set for an error
InitMouse = $FE9B58

;; Checks that the mouse has a slot, and that the slot still has mouse firmware.
;; Out: carry = set for an error, X = <ERROR_NOT_CONNECTED> then
CheckMouse = $FE9B6A

;; Calls a routine of the mouse firmware, whose offset in the slot's page is in a table in that page. The end goes on
;; into <RunEmulation>, which returns to the caller.
;; In: A = the parameter, for the routine's A
;; Out: carry = set if the routine has an error
;; Entry:
;;   Set = calls SETMOUSE
;;   Serve = calls SERVEMOUSE
;;   Read = calls READMOUSE
;;   Clear = calls CLEARMOUSE
;;   Position = calls POSMOUSE
;;   Clamp = calls CLAMPMOUSE
;;   Home = calls HOMEMOUSE
;;   GetClamp = calls the routine for the limits
;;   Init = finds the mouse and calls INITMOUSE; the slot is the function's parameter
CallMouse = $FE9B8C

.scope CallMouse continued

;; Calls SETMOUSE.
Set = $FE9B8C

;; Calls SERVEMOUSE.
Serve = $FE9B91

;; Calls READMOUSE.
Read = $FE9B96

;; Calls CLEARMOUSE.
Clear = $FE9B9B

;; Calls POSMOUSE.
Position = $FE9BA0

;; Calls CLAMPMOUSE.
Clamp = $FE9BA5

;; Calls HOMEMOUSE.
Home = $FE9BAA

;; Calls the routine for the limits.
GetClamp = $FE9BAF

;; Finds the mouse, and calls INITMOUSE.
Init = $FE9BB4

.endscope


;; Runs a routine in bank $00 in emulation mode, from native mode. The caller pushes the routine's address less one
;; and jumps here, and the return takes it off.
;;
;; The routine runs with the slots' firmware as a program sees it, on the stack page: a stack pointer that is
;; elsewhere gives way to the one that the firmware keeps for emulation mode. It runs at the program's speed. The code
;; also asks for the slow one for a routine in a slot with a card, but then sets the program's again.
;; In: A = the routine's A, X = its X, Y = its Y
;; Out: A = what the routine leaves in it, X = the same, Y = the same, carry = the routine's, overflow = the same
RunEmulation = $FE9C5E

.scope RunEmulation continued

;; The routine has ended, with 8-bit registers. Puts everything back.
Finish = $FE9CEB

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
GetNewID = $FE9D52

;; DeleteID: takes an ID out of the table, the first with the parameter's type and number. An ID that is not there is
;; no error.
;;
;; The guide has it delete all IDs with that type and number.
;; Out: A = 0, carry = clear
DeleteID = $FE9E5A

;; StatusID: asks whether an ID is in the table.
;; Out: A = 0 or <ERROR_NO_ID>, carry = set for an error
StatusID = $FE9F09

;; IntSource: turns a source of interrupts on or off.
;; Out: A = 0 or the error, carry = set for an error
IntSource = $FE9F82

;; The routines of <IntSource>, their addresses less one.
InterruptSwitches = $FE9FA3

;; Turns the keyboard's interrupt on. The hardware has none, so <KeyboardTask> looks at the keyboard at every vertical
;; blanking, whose interrupt this turns on too, but for ROM 00's bug: that returns before it does. A second call finds
;; the task in the list, which is no error here.
;; Out: carry = clear
KeyboardOn = $FE9FC3

;; The heartbeat task that makes the keyboard interrupt: goes to <KeyboardVector> when a key is waiting, and runs
;; again at the next tick.
KeyboardTask = $FEA006

;; Turns the keyboard's interrupt off. The one of vertical blanking stays on in ROM 00 and ROM 01. In ROM 03
;; <DelHeartBeat> turns it off when nothing else needs it. Without the task in the list, <IntSource> gives an error.
;; Out: carry = set for an error
KeyboardOff = $FEA017

;; Turns the interrupt of vertical blanking on.
VerticalBlankOn = $FEA02D

;; Turns the interrupt of vertical blanking off.
VerticalBlankOff = $FEA038

;; Turns the quarter-second timer's interrupt on.
QuarterSecondOn = $FEA043

;; Turns the quarter-second timer's interrupt off.
QuarterSecondOff = $FEA04E

;; Turns the interrupt of the clock's second on.
SecondOn = $FEA059

;; Turns the interrupt of the clock's second off.
SecondOff = $FEA064

;; Turns the scan line interrupt on.
ScanLineOn = $FEA06F

;; Turns the scan line interrupt off.
ScanLineOff = $FEA07A

;; Turns the video chip's external interrupt on.
ExternalOn = $FEA085

;; Turns the video chip's external interrupt off.
ExternalOff = $FEA090

;; Does nothing, for source 8, which Apple reserves.
NoSwitch1 = $FEA09B

;; Does nothing, for source 9, which Apple reserves.
NoSwitch2 = $FEA09C

;; Turns the interrupt of the Apple Desktop Bus's data on.
AdbOn = $FEA09D

;; Turns the interrupt of the Apple Desktop Bus's data off.
AdbOff = $FEA0A8

;; GetTick: gives the count of vertical blankings that the heartbeat has handled.
;; Out: A = 0, carry = clear
GetTick = $FEA0B3

;; FWEntry: calls a routine in bank $00 in emulation mode, with A, X and Y from the caller, and gives what it leaves
;; in them and its flags. ROM 03 tells the Slot Arbiter first whether the routine is in a slot's page, and has it put
;; the slots back after it.
;; Out: A = 0, carry = clear
FWEntry = $FEA0C5

;; PackBytes: packs bytes until they or the room for them end. It moves the caller's pointer and size on, for the next
;; call.
;;
;; It looks for 8 bytes whose halves are equal. Without them at the next four places, it writes the bytes before them.
;; Out: A = 0, or in ROM 00 the stack pointer, carry = clear
PackBytes = $FEA0F0

;; Counts the equal bytes from <PackBytes::Source> on.
;; In: Y = 0
;; Out: X = 1 to 4, zero = set for 4
CountEqual = $FEA318

;; Compares the four bytes at <PackBytes::Source> and Y with the next four.
;;
;; The test of the size takes one of 32,776 or more bytes for a negative one, so a repeat of four bytes only counts
;; below that.
;; In: Y = the offset
;; Out: carry = clear if they are equal and 8 bytes are left
;; Keeps: X, Y
CheckFours = $FEA333

;; UnPackBytes: unpacks packets until they or the room for the bytes end. It moves the caller's pointer and size on,
;; for the next call.
;;
;; A bug of Apple's: the check of the room takes a packet of <PACKET_FOURS> for half as long as it is, so it can write
;; past the end.
;; Out: A = 0, or in ROM 00 the stack pointer, carry = clear
UnPackBytes = $FEA358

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
Munger = $FEA4BC

;; Goes to the byte after the match, in <Munger::TextAddress> and <Munger::NewPlace>, and has the bytes from there in
;; <Munger::Left>.
PassMatch = $FEA64B

;; Compares the bytes to look for with those at <Munger::Place>.
;; In: A = their count
;; Out: zero = set if they are equal
;; Keeps: X
CompareTarget = $FEA670

;; GetIRQEnable: tells which of the interrupts of <IntSource> are on, a bit each.
;; Out: A = 0, carry = clear
GetIRQEnable = $FEA6B8

;; SetAbsClamp: sets the limits for the position of an absolute device, such as a tablet.
;; Out: A = 0, carry = clear
SetAbsClamp = $FEA6F7

;; GetAbsClamp: gives the limits for the position of an absolute device.
;; Out: A = 0, carry = clear
GetAbsClamp = $FEA713

;; SysBeep: rings the bell, with <FWEntry> and the Monitor's routine for it.
;; Out: A = 0, carry = clear
SysBeep = $FEA72F

;; The functions of the Text Tools: the count of entries with this one, and each function's address less one.
TextFunctions = $FEA747

;; TextBootInit: makes slot 3 the three devices, for the BASIC entries of its firmware, with the high bit set in each
;; character. TextReset does the same.
;; Out: A = 0, carry = clear
TextBootInit = $FEA7DB

;; The byte after <TextFunctions>.
TextFunctionsEnd = $FEA7DB

;; TextStartUp: does nothing. TextShutDown and functions 7 and 8 do the same.
;; Out: A = 0, carry = clear
TextStartUp = $FEA807

;; TextVersion: puts the version in the caller's result: 1.0 in ROM 00, 2.0 in ROM 01, and 3.0 in ROM 03.
;; Out: A = 0, carry = clear
TextVersion = $FEA80A

;; TextStatus: puts "true" in the caller's result.
;; Out: A = 0, carry = clear
TextStatus = $FEA812

;; SetInGlobals: sets the masks for the input's characters.
;; Out: A = 0, carry = clear
;; Entry:
;;   SetMasks = X is the device, times 2
SetInGlobals = $FEA81A

.scope SetInGlobals continued

;; Sets the masks of a device.
SetMasks = $FEA81D

.endscope


;; SetOutGlobals: sets the masks for the output's characters.
;; Out: A = 0, carry = clear
SetOutGlobals = $FEA838

;; SetErrGlobals: sets the masks for the error output's characters.
;; Out: A = 0, carry = clear
SetErrGlobals = $FEA83D

;; GetInGlobals: puts the masks for the input's characters in the caller's results.
;; Out: A = 0, carry = clear
;; Entry:
;;   GetMasks = X is the device, times 2
GetInGlobals = $FEA842

.scope GetInGlobals continued

;; Gets the masks of a device.
GetMasks = $FEA845

.endscope


;; GetOutGlobals: puts the masks for the output's characters in the caller's results.
;; Out: A = 0, carry = clear
GetOutGlobals = $FEA860

;; GetErrGlobals: puts the masks for the error output's characters in the caller's results.
;; Out: A = 0, carry = clear
GetErrGlobals = $FEA865

;; SetInputDevice: sets the input.
;; Out: A = 0, carry = clear
;; Entry:
;;   SetDevice = X is the device
SetInputDevice = $FEA86A

.scope SetInputDevice continued

;; Sets a device.
SetDevice = $FEA86D

.endscope


;; SetOutputDevice: sets the output.
;; Out: A = 0, carry = clear
SetOutputDevice = $FEA891

;; SetErrorDevice: sets the error output.
;; Out: A = 0, carry = clear
SetErrorDevice = $FEA896

;; GetInputDevice: puts the input's place and type in the caller's results.
;; Out: A = 0, carry = clear
;; Entry:
;;   GetDevice = X is the device
GetInputDevice = $FEA89B

.scope GetInputDevice continued

;; Gets a device.
GetDevice = $FEA89E

.endscope


;; GetOutputDevice: puts the output's place and type in the caller's results.
;; Out: A = 0, carry = clear
GetOutputDevice = $FEA8C2

;; GetErrorDevice: puts the error output's place and type in the caller's results.
;; Out: A = 0, carry = clear
GetErrorDevice = $FEA8C7

;; InitTextDev: starts a device.
;; Out: A = 0 or the error, carry = set for an error
InitTextDev = $FEA8CC

;; CtlTextDev: gives a control code to a device. Those with BASIC entries have none.
;; Out: A = 0 or the error, carry = set for an error
CtlTextDev = $FEA94C

;; StatusTextDev: asks a device for its status.
;; Out: A = 0 or the error, carry = set for an error
StatusTextDev = $FEA97F

;; WriteChar: writes a character to the output.
;; Out: A = 0, carry = clear
;; Entry:
;;   ErrWriteChar = writes to the error output
WriteChar = $FEA9A8

.scope WriteChar

;; ErrWriteChar: writes a character to the error output.
ErrWriteChar = $FEA9AB

.endscope


;; Writes a character, with the device's masks.
;;
;; A bug of Apple's: getting overflow back for the caller changes the carry, which is clear then. So an error of the
;; driver is lost. Without firmware in the slot, overflow comes back clear, and in ROM 00 the carry is bit 0 of the
;; count of comparisons that <CallDriver> had left: when it is set, the caller stops there, without an error.
;; In: A = the character, overflow = set for the error output
;; Out: X = 0, or in ROM 00 what <CallDriver> gives, Y = the driver's <flags at DRIVER_PASCAL> if there is firmware,
;;   carry = clear, but in ROM 00 either way without firmware, overflow = as it was if there is firmware
PutCharacter = $FEA9B6

;; WriteLine: writes a string with its length in its first byte, and a return. A device with Pascal entries gets a
;; line feed too.
;; Out: A = 0, carry = clear
;; Entry:
;;   ErrWriteLine = writes to the error output
;;   Finish = ends the function, after ROM 00 with the error in X
WriteLine = $FEA9FD

.scope WriteLine

;; ErrWriteLine: writes the line to the error output.
ErrWriteLine = $FEAA00

;; Ends the function.
Finish = $FEAA1B

.endscope


;; WriteString: writes a string with its length in its first byte. A bug of Apple's after ROM 00: for an empty string X
;; still has the function's number, which the program then gets as an error.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   ErrWriteString = writes to the error output
WriteString = $FEAA1F

.scope WriteString

;; ErrWriteString: writes the string to the error output.
ErrWriteString = $FEAA22

.endscope


;; Writes the string that the calling function has as its parameter.
;; In: overflow = set for the error output
;; Out: X = as after <PutCharacter>, but unchanged for an empty string, carry = clear, but in ROM 00 either way without
;;   firmware
PutString = $FEAA2A

;; TextWriteBlock: writes characters from memory. With a count of 0 it has, after ROM 00, the bug of <WriteString>.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   ErrWriteBlock = writes to the error output
TextWriteBlock = $FEAA4D

.scope TextWriteBlock continued

;; ErrWriteBlock: writes the characters to the error output.
ErrWriteBlock = $FEAA50

.endscope


;; WriteCString: writes a string that a 0 ends. In ROM 01, with an empty one it has the bug of
;; <WriteString>.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   ErrWriteCString = writes to the error output
WriteCString = $FEAA7C

.scope WriteCString continued

;; ErrWriteCString: writes the string to the error output.
ErrWriteCString = $FEAA7F

.endscope


;; ReadChar: reads a character from the input, with its masks, and puts it in the caller's result.
;; Out: A = 0, carry = clear
ReadChar = $FEAA9C

;; Reads a character from the input.
;;
;; A bug of Apple's: the shift of the driver's flags changes the carry, which is always clear then. So an error of the
;; driver is lost.
;; Out: A = the character, X = the low byte of <CallDriver>'s error, carry = clear
GetCharacter = $FEAAC1

;; TextReadBlock: reads characters to memory. It reads one before it compares the count, so that a count of 0 is
;; 65,536.
;; Out: A = 0, carry = clear
TextReadBlock = $FEAAE4

;; Calls <ReadChar> as the dispatcher does, with two return addresses on the stack. Far: a jsl calls it.
;; Out: A = 0, carry = clear
CallReadChar = $FEAB2B

;; ReadLine: reads characters to memory up to the one that ends the line, or up to a count, and puts how many came in
;; the caller's result.
;; Out: A = 0 or the error, carry = set for an error
ReadLine = $FEAB30

;; Calls a device.
;; The stack has the parameter for the driver, a word, which gets the driver's A.
;; In: A = the command with its flags, from <GetDriverFlags>, Y = the device
;; Out: X = the driver's error or 0 without firmware, or in ROM 03 0 or <ERROR_BAD_TEXT_DEVICE> without firmware,
;;   Y = the command with its flags if there is firmware, A = 16 bits wide, X = 16 bits wide, carry = set for an error
CallDriver = $FEAB6F

;; For each command the low byte of an address in the slot's page, in a word: the page's start for the BASIC entry that
;; starts the device, the hooks' routines or in ROM 00 `BASIC_OUTPUT`, and then where the Pascal entries' offsets are.
EntryOffsets = $FEACD9

;; Adds the flags of a device to a command.
;; In: A = the command, Y = the device
;; Out: A = the command with <DRIVER_PASCAL>, <DRIVER_PASCAL_TABLE> and <DRIVER_ERROR_OUTPUT>
;; Keeps: B, X, Y
GetDriverFlags = $FEACF9

;; DeskBootInit: sets `DeskManagerVector` to <ShowAccessories>, and makes the list of the accessories with the ROM's
;; own.
;; Out: A = 0, carry = clear
DeskBootInit = $FEAD17

;; Calls <InstallCDA>, which wants the return addresses that the dispatcher leaves.
CallInstallCDA = $FEADAB

;; The task for the Scheduler when the system was busy: shows the accessories' menu.
ShowLater = $FEADB0

;; Handles Control-Apple-Escape, or the Event Manager's event for it: shows the accessories' menu, and then goes back
;; to the program. While the system is busy the Scheduler does it later.
;;
;; The menu runs with the system's stack page and direct page. The program's stack page is in <KeptStackPage> until
;; then.
;; Out: carry = clear
ShowAccessories = $FEADB9

;; DeskStartUp: does nothing in this ROM.
;; Out: A = 0, carry = clear
DeskStartUp = $FEAE4A

;; DeskShutDown: does nothing in this ROM.
;; Out: A = 0, carry = clear
DeskShutDown = $FEAE4D

;; DeskVersion: puts the version in the caller's result: 1.0 in ROM 00, and 2.0 in ROM 01.
;; Out: A = 0, carry = clear
DeskVersion = $FEAE50

;; DeskReset: forgets that the accessories' menu was there.
;; Out: A = 0, carry = clear
DeskReset = $FEAE58

;; DeskStatus: puts "true" in the caller's result.
;; Out: A = 0, carry = clear
DeskStatus = $FEAE65

;; The functions of the Desk Manager: the count of entries with this one, and each function's address less one.
DeskFunctions = $FEAE6D

;; The byte after <DeskFunctions>.
DeskFunctionsEnd = $FEAEDD

;; SaveScrn: keeps the four text pages: text page one of banks $00, $01, $E0 and $E1. After ROM 00 the firmware's
;; <Apple2gsFunctions:ShowBreak> calls it. In ROM 00 the return goes wrong.
;; Out: A = 0, carry = clear
SaveScrn = $FEAEDD

;; Keeps the four text pages, for <SaveScrn> and <SaveAll>.
;; Out: B = $E0
KeepScreen = $FEAEE5

;; RestScrn: puts the text pages back that <SaveScrn> kept. The mouse's slot is a word in bank $E0, so the caller has to
;; have that data bank; the function does not set it. In ROM 00 the return goes wrong.
;; Out: A = 0, carry = clear
RestScrn = $FEAF18

;; Puts the text pages back, for <RestScrn> and <RestAll>. The slots' bytes in the screen's holes stay as they are
;; now, but for the mouse card's and slot 3's.
;; In: B = $E0, for the mouse's slot
;; Out: B = $E1
PutScreenBack = $FEAF20

;; Copies a slot's eight bytes of the screen's holes to the text pages that <PutScreenBack> puts back in banks $00 and
;; $E0.
;; In: X = the slot
;; Keeps: X
KeepSlotBytes = $FEAF66

;; SaveAll: keeps the state of the program and sets up the text screen. Only the Desk Manager calls it.
;;
;; The code can keep two copies of some of the firmware's memory, and <KeptCopy> says which one to use, but it is
;; always 0 here. The room for the second one is not all free.
;; Out: A = 0, carry = clear, B = 0, D = 0
SaveAll = $FEAFCB

;; Looks for a mouse card, turns its mouse off, and keeps its mode and limits. The built-in mouse counts as one.
;; In: B = $E0
KeepMouse = $FEB161

;; Gives the mouse its mode and its limits again.
;; In: B = $E0
PutMouseBack = $FEB204

;; RestAll: gives the program its state back. Only the Desk Manager calls it.
;;
;; A bug of Apple's: the data bank is $E1 when it calls <PutScreenBack>, so that does not find the mouse's slot.
;; Out: A = 0, carry = clear
RestAll = $FEB247

;; SystemEvent: takes the event for the desk accessories from the Event Manager, and shows their menu, which reads its
;; keys as events then. The caller's result says whether the event was that.
;; Out: A = 0, carry = clear
SystemEvent = $FEB3BE

;; The menu's frame, whose lines have MouseText letters, and its text. Each line ends with a 0.
MenuText = $FEB3EF

;; The title, "Desk Accessories".
MenuTitle = $FEB418

;; The line under the title.
MenuTitleLine = $FEB441

;; "Select:" with two arrows, and "Open:" with the return's sign.
MenuKeys = $FEB470

;; The last line.
MenuBottomLine = $FEB499

;; The addresses of the menu's title, of the names of the first and the last item, and of the line with the keys.
;; <SetDAStrPtr> can give others.
DeskStrings = $FEB4C1

;; "Control Panel".
ControlPanelName = $FEB4D1

;; "Quit".
QuitName = $FEB4DF

;; ChooseCDA: shows the menu, and runs the accessories that the user picks until Quit. Only the Desk Manager calls it.
;; The items are the Control Panel, the accessories of the list, and Quit.
;; Out: A = 0, carry = clear
;; Entry:
;;   EndMenu = ends the call, with the caller's data bank on the stack
ChooseCDA = $FEB4E4

.scope ChooseCDA

;; A has the key.
HandleKey = $FEB671

;; Ends the call.
EndMenu = $FEB73E

.endscope


;; Moves the cursor to <MenuColumn> and <MenuRow>, with the Monitor's routine for the row.
MoveTextCursor = $FEB74A

;; Moves the cursor a row down.
NextRow = $FEB76E

;; Writes a character with <CharacterOut>.
;; In: A = the character
WriteMenuCharacter = $FEB775

;; Sets the menu's places for 80 columns: the frame is 40 columns wide in the middle of the screen.
SetWindow = $FEB797

;; Runs the item that is selected and shows the menu again, or ends for Quit.
OpenSelected = $FEB7CB

;; Waits for a key.
;; Out: A = the key, with its high bit set
ReadKeyboard = $FEB7F7

;; Waits for a key as an event, for a menu that came from an event.
;; Out: A = the key
ReadKeyEvent = $FEB804

;; The accessory that shows text page two, for programs that use it: the address of its record serves as a handle.
AlternateDisplay = $FEB829

;; The record: the name with its length first, "Alternate Display Mode", and the address of the code.
AlternateDisplayRecord = $FEB82D

;; Turns the alternate display on or off.
ShowAlternateDisplay = $FEB848

;; InstallCDA: adds an accessory to the menu, up to 13 with the ROM's own.
;;
;; A bug of Apple's: the function uses eight bytes of the caller's direct page, from $3C on, and does not put them
;; back.
;; Out: A = 0 or the error, carry = set for an error
InstallCDA = $FEB857

;; Gets the address from a handle.
;; In: DeskHandle = the handle
;; Out: DeskPointer = the address
GetFromHandle = $FEB8BB

;; Makes the list of the accessories 8 places longer.
GrowList = $FEB8C7

;; Draws the menu's items, with Quit inverse.
DrawItems = $FEB911

;; Draws an item's name at the cursor.
;; In: A = 0 for normal text, and anything else for inverse, Y = the item: 0 for the Control Panel, <ITEM_QUIT>, or an
;;   accessory from 1
DrawItem = $FEB962

;; Writes one of the texts of <DeskStringTable>.
;; In: Y = the place of the high word of the text's address
DrawDeskString = $FEB9BB

;; Locks the list of the accessories, and gets its address in <ListAddress>.
LockList = $FEB9D7

;; Runs an accessory of the list, whose own rtl returns to the caller.
;; In: A = the accessory, from 1
OpenAccessory = $FEB9F8

;; SetDAStrPtr: sets the menu's texts, and the handle of the first accessory, which is the alternate display.
;; Out: A = 0, carry = clear
SetDAStrPtr = $FEBA3A

;; GetDAStrPtr: gives the address of the table of the menu's texts.
;; Out: A = 0, carry = clear
GetDAStrPtr = $FEBA97

;; The bits of <MouseState> for buttons 0 and 1.
ButtonBits = $FEBAA6

;; The bit of an event mask for each kind of event.
EventBits = $FEBAAA

;; The modifier flags of an event for each bit of <KeyModifiers> from bit 0 up: Shift, Control, Caps Lock, a repeated
;; key, the keypad, a change of these, Option and Apple. The repeat and the change have none.
ModifierBits = $FEBACA

;; The ticks between two clicks for each of the Control Panel's settings.
DoubleClickTimes = $FEBADA

;; The ticks between two blinks of the caret for each of the Control Panel's settings. The first does not blink.
CaretTimes = $FEBAEE

;; The mode of the ADB microcontroller that <EMStartUp> sets, for a keyboard buffer.
BufferingMode = $FEBB02

;; The functions of the Event Manager: the count of entries with this one, and each function's address less one.
EventFunctions = $FEBB03

;; EMBootInit: does nothing.
;; Out: A = 0, carry = clear
EMBootInit = $FEBB6B

;; The byte after <EventFunctions>.
EventFunctionsEnd = $FEBB6B

;; EMStartUp: starts the Event Manager for a program, with its handlers for the interrupts of the mouse and the
;; keyboard. In ROM 00 and ROM 01 a mouse that gives no interrupts has a heartbeat task.
;; Out: A = 0 or the error, carry = set for an error
EMStartUp = $FEBB6E

;; EMShutDown: gives the program its handlers and interrupts back, and disposes of the queue.
;; Out: A = 0 or the error, carry = set for an error
EMShutDown = $FEBDDF

;; EMVersion: puts the version in the caller's result: 1.0 in ROM 00, 2.0 in ROM 01, and 3.0 in ROM 03.
;; Out: A = 0, carry = clear
EMVersion = $FEBEA1

;; EMReset: is an error once the Event Manager has started, because it cannot give the machine its state back.
;; Out: A = 0 or the error, carry = set for an error
EMReset = $FEBEA9

;; EMStatus: puts the direct page's address in the caller's result, which is 0 when the Event Manager has not started.
;; Out: A = 0, carry = clear
EMStatus = $FEBEB7

;; DoWindows: gives the Window Manager the direct page, whose upper half it uses, and has <GetNextEvent> look for
;; update events from now on.
;; Out: A = 0 or the error, carry = set for an error
DoWindows = $FEBEBC

;; GetNextEvent: gives the next event that the mask lets through, and takes it. The order is: activate, switch, the
;; queue's events and update. The Desk Manager sees each event first, and may keep it.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   Look = is <EventAvail>, which looks without taking
GetNextEvent = $FEBED0

.scope GetNextEvent

;; Fills the record, and looks for an event.
Look = $FEBEDC

.endscope


;; Fills the caller's record as an event of kind 0, by asking for no kind of event.
;; Out: A = 0
FillRecord = $FEBF3A

;; Looks for a window to deactivate, and then for one to activate.
;; In: 15,s = the event mask
;; Out: zero = clear if there is one
GetActivate = $FEBF41

;; Looks for a switch event. An update event goes before it.
;; In: 15,s = the event mask
;; Out: zero = clear if there is one
GetSwitch = $FEBFAB

;; Looks for an event in the queue. A journal's driver can change or replace it.
;; In: 15,s = the event mask
;; Out: A = the event's kind, zero = clear if there is one
GetQueued = $FEBFCC

;; Asks the Window Manager for an update event.
;; In: 15,s = the event mask
;; Out: zero = clear if there is one
;; Entry:
;;   WithMask = A is the event mask
GetUpdate = $FEBFEC

.scope GetUpdate

;; Has the mask.
WithMask = $FEBFEE

.endscope


;; Calls <GetOSEvent> or <OSEventAvail> for the caller's record.
;; In: A = the event mask
;; Out: A = the call's result
CallQueue = $FEC009

;; Calls <GetMouse> without the dispatcher.
CallGetMouse = $FEC023

;; Calls <GetOSEvent> without the dispatcher.
CallGetOSEvent = $FEC029

;; Calls <OSEventAvail> without the dispatcher.
CallOSEventAvail = $FEC02F

;; EventAvail: does as <GetNextEvent>, but the event stays, and the Desk Manager does not see it.
;; Out: A = 0 or the error, carry = set for an error
EventAvail = $FEC035

;; GetMouse: gives the mouse's place in the current port's coordinates.
;; Out: A = 0 or the error, carry = set for an error
GetMouse = $FEC042

;; Button: tells whether a mouse button is down.
;; Out: A = 0 or the error, carry = set for an error
Button = $FEC081

;; StillDown: tells whether a mouse button is still down after its event: it is down, and the queue has no other event
;; of it.
;; Out: A = 0 or the error, carry = set for an error
StillDown = $FEC0C1

;; Calls <Button> without the dispatcher.
CallButton = $FEC10E

;; Calls <EventAvail> without the dispatcher.
CallEventAvail = $FEC114

;; WaitMouseUp: does as <StillDown>, and takes the button's event when it is up.
;; Out: A = 0 or the error, carry = set for an error
WaitMouseUp = $FEC11A

;; Calls <StillDown> without the dispatcher.
CallStillDown = $FEC160

;; Calls <GetNextEvent> without the dispatcher.
CallGetNextEvent = $FEC166

;; TickCount: gives the count of ticks. A journal's driver can change it.
;;
;; A bug of Apple's in ROM 00 and ROM 01: the function does not set its direct page, so with a journal it uses
;; <JournalData> in the caller's direct page. ROM 03 does, but then the caller's D is on the stack too, and the address
;; that the journal gets for the count is two bytes too low.
;; Out: A = 0 or the error, carry = set for an error
TickCount = $FEC16C

;; GetDblTime: gives the most ticks between the clicks of a double click, from the Control Panel's setting.
;; Out: A = 0 or the error, carry = set for an error
GetDblTime = $FEC19B

;; GetCaretTime: gives the ticks between two blinks of the caret, from the Control Panel's setting.
;; Out: A = 0 or the error, carry = set for an error
GetCaretTime = $FEC1C8

;; SetSwitch: has <GetNextEvent> give a switch event.
;; Out: A = 0 or the error, carry = set for an error
SetSwitch = $FEC1F5

;; PostEvent: puts an event in the queue, with the time and the mouse's place. The caller's result is 1 if the event
;; mask does not let it through. When the queue is full, the oldest event is lost.
;; Out: A = 0 or the error, carry = set for an error
PostEvent = $FEC207

;; FlushEvents: takes the events of a mask out of the queue, up to one of a second mask. The caller's result is that
;; one's kind, or 0.
;; Out: A = 0 or the error, carry = set for an error
FlushEvents = $FEC292

;; GetOSEvent: gives the oldest event in the queue that the mask lets through, and takes it.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   Look = is <OSEventAvail>, which looks without taking
GetOSEvent = $FEC2EF

.scope GetOSEvent

;; Starts with the oldest one.
Look = $FEC2FB

.endscope


;; OSEventAvail: does as <GetOSEvent>, but the event stays in the queue.
;; Out: A = 0 or the error, carry = set for an error
OSEventAvail = $FEC3B2

;; SetEventMask: sets the events that <PostEvent> takes.
;; Out: A = 0 or the error, carry = set for an error
SetEventMask = $FEC3BF

;; FakeMouse: gives the Event Manager a mouse's state from another device, as if the mouse had it.
;; Out: A = 0 or the error, carry = set for an error
FakeMouse = $FEC3D0

;; Posts the events for a mouse's state, for <FakeMouse>.
;; In: A = <MOUSE_BUTTON_CHANGED> if the buttons changed, X = the modifiers in the high byte
PostMouse = $FEC43C

;; Puts the entry at <QueueEntry> at the queue's end.
AddEntry = $FEC441

;; Takes the entry at <QueueEntry> out of the queue.
RemoveEntry = $FEC45D

;; Locks the queue, and gets its address. Without a handle the machine stops.
LockQueue = $FEC494

;; Unlocks the queue.
UnlockQueue = $FEC4C0

;; Gives the event at <EventPlace> its time, the mouse's place and the modifiers. The mouse's and the keyboard's
;; events have the modifiers in the high word of their message, where the handlers put them.
FillEvent = $FEC4E1

;; Writes the mouse's place as a point.
;; In: Y = the offset from <EventPlace>
StoreMousePlace = $FEC52B

;; Makes an event's modifier flags from the mouse's buttons and the keyboard's.
;; In: 3,s = the byte from <KeyModifiers> in the high byte
;; Out: Y = the flags
MakeModifiers = $FEC53A

;; Calls the journal's driver, if there is one.
;; In: X = what the data is, JournalData = the data's address
CallJournal = $FEC57A

;; Handles the keyboard's interrupt: posts an event with the key.
;; Out: carry = clear
KeyboardInterrupt = $FEC58D

;; Handles the mouse's interrupt: moves the cursor, and posts an event for a button that has changed.
;; Out: carry = clear
;; Entry:
;;   TakeState = the stack has the mouse's state, the modifiers and <MOUSE_BUTTON_CHANGED>
;;   PostIt = the stack has only the last two
MouseInterrupt = $FEC5C8

.scope MouseInterrupt

;; Keeps the state.
TakeState = $FEC5F0

;; Moves the cursor.
PostIt = $FEC5FF

.endscope


;; Handles Control-Apple-Escape: posts an event for the desk accessories' menu.
;; Out: carry = clear
DeskInterrupt = $FEC686

;; Handles the flush of the keyboard's buffer: takes the keys' events out of the queue.
;; Out: carry = clear
FlushInterrupt = $FEC6A0

;; The heartbeat task that reads a mouse without interrupts. It goes on as <MouseInterrupt> if the mouse has moved or
;; a button has changed.
MouseTask = $FEC6B7

;; The functions of the Integer Math Tool Set: the count of entries with this one, and each function's address less
;; one.
MathFunctionTable = $FEC727

;; Ends a function that the set does not have, with the error $FFFF, as <IgnoreCall>. Only ROM 00's table has it.
;; Out: A = $FFFF, carry = set
IgnoreMathCall = $FEC7D3

;; The byte after <MathFunctionTable>.
MathFunctionTableEnd = $FEC7D3

;; IMVersion: puts the version in the caller's result: 1.0 in ROM 00, 2.0 in ROM 01, and 3.0 in ROM 03.
;; Out: A = 0, carry = clear
IMVersion = $FEC7D9

;; IMStatus: puts "true" in the caller's result.
;; Out: A = 0, carry = clear
IMStatus = $FEC7E1

;; Multiply: multiplies two integers without signs, and puts the 32-bit product in the caller's result.
;; Out: A = 0, carry = clear
Multiply = $FEC7E9

;; UDivide: divides an integer by another, without signs, and puts the quotient and the remainder in the caller's
;; results.
;; Out: A = 0 or <ERROR_BAD_INPUT> for a divisor of 0, carry = set for an error
UDivide = $FEC807

;; SDivide: divides an integer by another, with signs. The quotient goes toward 0, and the remainder has the dividend's
;; sign. A bug of Apple's in ROM 00: for a divisor of 0 the two signs stay on the stack, so the return goes wrong.
;; Out: A = 0 or <ERROR_BAD_INPUT> for a divisor of 0, carry = set for an error
SDivide = $FEC819

;; Divides the integers in the frame of <UDivide> without signs. Far: a jsl calls it.
;; Out: carry = set for a divisor of 0
DivideWords = $FEC85D

;; LongMul: multiplies two 32-bit integers without signs, and puts the 64-bit product in the caller's result.
;; Out: A = 0, carry = clear
LongMul = $FEC881

;; LongDivide: divides a 32-bit integer by another, without signs, and puts the quotient and the remainder in the
;; caller's results.
;; Out: A = 0 or <ERROR_BAD_INPUT> for a divisor of 0, carry = set for an error
LongDivide = $FEC8B1

;; FixRatio: divides an integer by another, with signs, and puts the quotient as a Fixed, with 16 bits of fraction, in
;; the caller's result. It does not round. With a divisor of 0 the high word is $7FFF for either sign, and the low
;; word is not set.
;; Out: A = 0, carry = clear
FixRatio = $FEC8F5

;; FixDiv: divides a 32-bit number by another of the same kind, with signs, and puts the rounded quotient as a Fixed
;; in the caller's result. One that does not fit, and a divisor of 0, give the highest or the lowest Fixed.
;; Out: A = 0, carry = clear
FixDiv = $FEC967

;; FracDiv: divides a 32-bit number by another of the same kind, with signs, and puts the rounded quotient as a Frac,
;; with 30 bits of fraction, in the caller's result. One that does not fit, and a divisor of 0, give the highest or
;; the lowest Frac.
;; Out: A = 0, carry = clear
FracDiv = $FEC96C

;; FixMul: multiplies two Fixed numbers, and puts the rounded product in the caller's result. One that does not fit
;; gives the highest or the lowest Fixed.
;; Out: A = 0, carry = clear
FixMul = $FEC971

;; FracMul: multiplies two Frac numbers, and puts the rounded product in the caller's result. One that does not fit
;; gives the highest or the lowest Frac.
;; Out: A = 0, carry = clear
;; Entry:
;;   Calculate = does the call that Y stands for: 0 for <FixMul>, a negative number for <FracMul>, and for a division
;;     the quotient's bits of fraction
FracMul = $FEC976

.scope FracMul continued

;; Takes the signs off the numbers.
Calculate = $FEC979

.endscope


;; Fix2X: makes a SANE extended number of a Fixed.
;; Out: A = 0, carry = clear
Fix2X = $FECA8A

;; Frac2X: makes a SANE extended number of a Frac.
;; Out: A = 0, carry = clear
;; Entry:
;;   MakeExtended = X has the exponent of a number with bit 31 set
Frac2X = $FECA8F

.scope Frac2X continued

;; Clears the low 4 bytes of the fraction.
MakeExtended = $FECA92

.endscope


;; FixRound: rounds a Fixed to an integer, and puts it in the caller's result. The highest integer stays.
;; Out: A = 0, carry = clear
FixRound = $FECAEA

;; FracSqrt: puts the rounded square root of a Frac, which it takes as a number from 0 to 4, in the caller's result.
;; Out: A = 0, carry = clear
FracSqrt = $FECB00

;; FracCos: puts the cosine of a Fixed, an angle in radians, as a Frac in the caller's result.
;; Out: A = 0, carry = clear
FracCos = $FECBB3

;; FracSin: puts the sine of a Fixed, an angle in radians, as a Frac in the caller's result.
;; Out: A = 0, carry = clear
;; Entry:
;;   MakePositive = X has the eighths of a turn to add
;;   Reduce = the same, for a positive angle
FracSin = $FECBBF

.scope FracSin continued

;; Makes the angle positive.
MakePositive = $FECBCC

;; Divides it by an eighth of a turn.
Reduce = $FECBDB

.endscope


;; FixATan2: puts the angle of a point from the horizontal, in radians, as a Fixed in the caller's result. With a
;; coordinate of 0 the quotient is 0, so the coordinates 0 and 0 give an angle too.
;; Out: A = 0, carry = clear
FixATan2 = $FECCDB

.scope FixATan2 continued

;; Bit 15 is set for a horizontal coordinate that is at least the vertical one, bit 14 when it was negative, and
;; bit 13 when the vertical one was.
AddUp = $FECE09

.endscope


;; HiWord: puts the high word of a 32-bit number in the caller's result.
;; Out: A = 0, carry = clear
HiWord = $FECE44

;; LoWord: puts the low word of a 32-bit number in the caller's result.
;; Out: A = 0, carry = clear
;; Entry:
;;   SetResult = A is the word
LoWord = $FECE4B

.scope LoWord continued

;; Sets the result.
SetResult = $FECE50

.endscope


;; Long2Fix: makes a Fixed of a 32-bit integer. One that does not fit gives the highest or the lowest Fixed.
;; Out: A = 0, carry = clear
Long2Fix = $FECE55

;; Fix2Frac: makes a Frac of a Fixed. One that does not fit gives the highest or the lowest Frac.
;; Out: A = 0, carry = clear
;; Entry:
;;   ShiftUp = X has the bits to shift the number up, less one
Fix2Frac = $FECE5A

.scope Fix2Frac

;; Takes the sign off the number.
ShiftUp = $FECE5D

.endscope


;; Fix2Long: makes a rounded 32-bit integer of a Fixed.
;; Out: A = 0, carry = clear
Fix2Long = $FECE87

;; Frac2Fix: makes a rounded Fixed of a Frac.
;; Out: A = 0, carry = clear
;; Entry:
;;   ShiftDown = X has the bits to shift the number down, less one
;;   Overflow = gives the highest or the lowest number, by the sign on the stack
;;   Zero = gives 0, with the sign on the stack
Frac2Fix = $FECE8C

.scope Frac2Fix continued

;; Takes the sign off the number.
ShiftDown = $FECE8F

;; The number does not fit.
Overflow = $FECEAF

;; The number is too small.
Zero = $FECEBF

.endscope


;; X2Fix: makes a rounded Fixed of a SANE extended number. One that does not fit gives the highest or the lowest
;; Fixed.
;; Out: A = 0, carry = clear
X2Fix = $FECEC6

;; X2Frac: makes a rounded Frac of a SANE extended number. One that does not fit gives the highest or the lowest Frac.
;; Out: A = 0, carry = clear
;; Entry:
;;   MakeNumber = X has the exponent of a number with bit 31 set
;;   ShiftResult = A has the bits to shift the result down, less one, and the sign is on the stack
;;   SetSign = gives the result the sign on the stack
;;   Finish = ends without an error
X2Frac = $FECECB

.scope X2Frac continued

;; Takes the high 4 bytes of the fraction, and the exponent. The low 4 bytes do not count.
MakeNumber = $FECECE

;; Shifts the result down by a bit.
ShiftResult = $FECEF3

;; Gives the result its sign.
SetSign = $FECF06

;; Ends without an error.
Finish = $FECF18

.endscope


;; Int2Hex: writes an integer in hexadecimal, with zeros in front up to the text's length. The function takes the low
;; byte of the length.
;; Out: A = 0 or <ERROR_TEXT_TOO_SHORT>, carry = set for an error
Int2Hex = $FECF1B

;; Long2Hex: writes a 32-bit integer in hexadecimal, with zeros in front up to the text's length. The function takes
;; the low byte of the length.
;; Out: A = 0 or <ERROR_TEXT_TOO_SHORT>, carry = set for an error
Long2Hex = $FECF38

;; Writes the number in the frame of <Int2Hex> or <Long2Hex>, from the last digit on.
;; Out: X = 0 or <ERROR_TEXT_TOO_SHORT>
WriteHex = $FECF59

;; Makes the character of a digit.
;; In: A = the digit, 0 to 15
;; Out: A = the character
MakeHexDigit = $FECF86

;; Hex2Int: reads an integer from text in hexadecimal. Spaces may come before it, and no digits are 0.
;; Out: A = 0 or the error, carry = set for an error
Hex2Int = $FECF93

;; Hex2Long: reads a 32-bit integer from text in hexadecimal. Spaces may come before it, and no digits are 0.
;; Out: A = 0 or the error, carry = set for an error
Hex2Long = $FECFB5

;; Reads the text of <Hex2Int> or <Hex2Long>.
;; Out: X = 0 or the error, which is in the frame too
;; Entry:
;;   Finish = ends with the error in X
ReadHex = $FECFD3

.scope ReadHex

;; Sets the error.
Finish = $FED020

.endscope


;; Makes the number of a digit. For another character it drops its return address, and ends <ReadHex> with
;; <ERROR_BAD_CHARACTER>.
;; In: A = the character
;; Out: A = the number
TakeHexDigit = $FED023

;; Int2Dec: writes an integer in decimal, at the right of a text, with spaces before it.
;; Out: A = 0 or <ERROR_TEXT_TOO_SHORT>, carry = set for an error
Int2Dec = $FED04C

;; Long2Dec: writes a 32-bit integer in decimal, at the right of a text, with spaces before it.
;; Out: A = 0 or <ERROR_TEXT_TOO_SHORT>, carry = set for an error
Long2Dec = $FED0C9

;; Dec2Int: reads an integer from text in decimal. Spaces may come before it, and no digits are 0.
;; Out: A = 0 or the error, carry = set for an error
Dec2Int = $FED157

;; Dec2Long: reads a 32-bit integer from text in decimal. Spaces may come before it, and no digits are 0.
;; Out: A = 0 or the error, carry = set for an error
Dec2Long = $FED197

;; Reads the text of <Dec2Int> or <Dec2Long>. A text of spaces alone gives no error, and its length as the sign.
;; Out: X = 0 or the error, which is in the frame too, Y = not 0 for a negative number
ReadDecimal = $FED1E4

;; HexIt: puts the four hexadecimal digits of an integer in the caller's result.
;; Out: A = 0, carry = clear
HexIt = $FED27E

;; Makes the character of a digit.
;; In: A = the digit, 0 to 15, 8 bits wide
;; Out: A = the character
MakeHexDigit8 = $FED2B1

;; The functions of the SANE Tool Set: the count of entries with this one, and each function's address less one.
SaneFunctions = $FED2BB

;; SANEStartUp: starts SANE with the program's direct page: the default environment, and no halts.
;; Out: A = 0, carry = clear
SANEStartUp = $FED2EB

;; The byte after <SaneFunctions>.
SaneFunctionsEnd = $FED2EB

;; SANEShutDown: forgets the direct page.
;; Out: A = 0, carry = clear
SANEShutDown = $FED30A

;; SANEVersion: puts the version in the caller's result: 1.0 in ROM 00, 2.0 in ROM 01, and 3.0 in ROM 03.
;; Out: A = 0, carry = clear
SANEVersion = $FED320

;; SANEStatus: puts "true" in the caller's result when SANE has a direct page.
;;
;; In: A = the direct page's address or 0
;; Out: A = 0, carry = clear
SANEStatus = $FED328

;; The offset of each format's highest word: extended, double, single, long, integer, comp, and the ROM's own two with
;; 192 and 96 bits of significand. The tables of formats have a word for each.
FormatTops = $FED332

;; The offset of the last word of a significand for each format.
FormatLasts = $FED342

;; The offset of the last word of a significand to keep before the rounding for each format, with a word below the
;; format's own, but for a double and a single, whose last word has room.
FormatRoom = $FED352

;; The bits of significand in the highest word of a double and of a single.
FractionShifts = $FED362

;; The difference between the exponents of an extended number and of a double and a single.
ExponentChanges = $FED366

;; The exponent of an infinity in a double and a single. The first word is not used.
ExponentTops = $FED36A

;; The least exponent of each format, as an extended number's. The integers have that of their lowest bit at the
;; significand's end.
LeastExponents = $FED370

;; The bits of significand of each format and two more, for a division, a square root and a shift. For the format with
;; 192 bits it has 96.
FormatBits = $FED37E

;; The exponent of an infinity in each format, as an extended number's. The integers have that of their highest bit.
GreatestExponents = $FED38E

;; The first character of the digits in a decimal record for a zero, an infinity, and both kinds of NaN.
KindLetters = $FED39C

;; The changes of <Environment> for the rounding of a power of ten: four words for each rounding direction but the
;; nearest, by the signs of the power and of the number. The number itself is rounded only once then, in the direction
;; asked for.
DirectionChanges = $FED3A0

;; SANEFP816: does an operation of the arithmetic, a conversion, or a call for the environment and the halts. The
;; parameters are on the stack: the addresses, and the opword last. It goes on in the operation's own routine, and all
;; of them end in <FinishOperation>.
;;
;; The arithmetic and the comparisons read two numbers here. A NaN among them is the result of the arithmetic.
;;
;; A bug of Apple's: the end takes A from <Zero> after it has put the caller's direct page back, so A is not 0 there. In
;; ROM 00 A has the address of the caller's direct page.
;; In: A = the direct page's address
;; Out: A = the word at <Zero> in the caller's direct page, or in ROM 00 its address, X = relation, class, sign and
;;   quotient, or half the halt vector, Y = the high byte of X, and the halt vector's bank, carry = clear, negative =
;;   the high bit of X, overflow = the next one, zero = set for a low byte alone
SANEFP816 = $FED3B8

;; The even operations, from 0 up: each routine's address less one.
EvenOperations = $FED489

;; Two returns for the operations: to pack the result, and to end without one.
FinishReturns = $FED4A9

;; The odd operations, from 1 up: each routine's address less one. There is no operation $13.
OddOperations = $FED4AD

;; Compares the source with the destination. Neither is a NaN.
;;
;; Each number has a rank by its sign and its kind first: 0, 1 for a number, and 2 for an infinity. Only equal ranks
;; of numbers need the significands.
;; Out: X = <RELATION_GREATER>, <RELATION_LESS> or <RELATION_EQUAL>, also in <PendingX>
CompareNumbers = $FED4C9

;; Converts a number of any format to an extended number.
ToExtended = $FED55F

;; Converts an extended number to one of any format.
FromExtended = $FED56E

;; Replaces an extended number by its square root.
SquareRoot = $FED589

;; Multiplies an extended number by 2 to the power of an integer, which is on the stack.
ScaleNumber = $FED59E

;; Rounds an extended number to an integer in the rounding direction.
RoundOperation = $FED5CB

;; Rounds an extended number to an integer toward 0.
TruncateOperation = $FED5E3

;; Replaces an extended number by its exponent, as an extended number. Zero gives minus infinity and a division by
;; zero, and an infinity gives infinity.
FindLogb = $FED614

;; Finds the class and the sign of a number of any format.
ClassifyNumber = $FED67A

;; Replaces the destination by the next number of its format in the direction of the source.
;;
;; It adds a number too small to count, with the rounding toward the source, and drops the exceptions that do not
;; belong.
NextAfter = $FED68B

;; Makes the result a zero.
;; Out: ResultKind = the kind
MakeSpecial = $FED702

;; Sets the environment to the word on the stack.
SetEnvironment = $FED726

;; Returns the environment in X.
GetEnvironment = $FED72C

;; Sets the halt vector to the address on the stack.
SetHaltVector = $FED733

;; Returns the halt vector in X and Y.
GetHaltVector = $FED73C

;; Changes the sign of a number of any format in its place.
NegateNumber = $FED747

;; Makes a number of any format positive in its place.
AbsoluteValue = $FED777

;; Copies the source's sign to the destination, each of any format.
;;
;; The manual has an extended number alone as the destination. For an integer there this compares the source's sign
;; with a word of the source, and negates the source.
CopySign = $FED79A

;; Makes the exceptions in the word on the stack happen.
;;
;; A bug of Apple's: they are not in <PendingExceptions>, so with a halt they are lost.
SetExceptions = $FED7D0

;; Finds which of the exceptions in the word on the stack are set in the environment.
TestExceptions = $FED7D6

;; Puts the environment at the address on the stack, and sets the default one.
ProcedureEntry = $FED7DF

;; Sets the environment to the word on the stack, and makes the exceptions so far happen again there.
ProcedureExit = $FED7F0

;; Ends an operation: rounds and packs the result, adds the exceptions to the environment, and calls the program's
;; halt handler if one of them has a halt.
;; Out: A = the word at <Zero> in the caller's direct page, or in ROM 00 its address, X = <PendingX>, Y = the word a
;;   byte above it, carry = clear
FinishOperation = $FED7FB

;; Makes the destination the result.
ResultFromDestination = $FED84E

;; Copies the source to the destination.
DestinationFromSource = $FED86D

;; Makes the source the result.
ResultFromSource = $FED88C

;; Unpacks the number of the format <Format> whose address is on the stack below the return address.
;; Out: SourceKind = its kind, SourceSign = its sign, SourceSignificand = its significand, with its highest bit set
;;   for a number
UnpackNumber = $FED8AB

;; Rounds the result, and puts it at <DestinationAddress> in the format <Format>.
PackResult = $FED9F6

;; Rounds the result to its format, or to the rounding precision if that is less, and finds an underflow, an overflow
;; and a rounded result.
RoundResult = $FEDAB8

;; Subtracts the source from the destination: changes the source's sign, and adds.
;; Out: ResultSignificand = the sum, before the rounding
AddNumbers = $FEDC93

.scope AddNumbers continued

;; The signs differ.
Subtract = $FEDD95

.endscope


;; Divides the destination by the source.
;; Out: ResultSignificand = the quotient, before the rounding
DivideNumbers = $FEDE0C

;; Moves the destination and the source down by a bit, so that additions have room, and makes the destination as long
;; as the source.
;; Uses: A, X
MakeRoom = $FEDEEA

;; Replaces the destination by the remainder of its division by the source, for the quotient rounded to the nearest
;; integer, and to the even one from the middle.
;; Out: PendingX = the quotient's sign and its low 7 bits
FindRemainder = $FEDF21

;; Makes the source's square root the result, a bit at a time.
FindSquareRoot = $FEE025

;; Converts a number of any format to a decimal record, as a decform record asks for.
;;
;; It multiplies the number by a power of ten, rounds it to an integer, and takes that apart into digits. A guess at
;; the exponent that was too small gives a digit too many, and it starts again.
BinaryToDecimal = $FEE0EF

;; Copies the source to the kept number.
KeepNumber = $FEE27C

;; Copies the source to the power of ten.
PowerFromSource = $FEE29B

;; Copies the result to the source.
SourceFromResult = $FEE2BA

;; Copies the result to the power of ten.
PowerFromResult = $FEE2D9

;; Copies the kept number to the destination.
DestinationFromKept = $FEE2F8

;; Copies the kept number to the source.
SourceFromKept = $FEE317

;; Copies the power of ten to the destination.
DestinationFromPower = $FEE336

;; Copies the power of ten to the source.
SourceFromPower = $FEE355

;; Multiplies the kept number by a power of ten, in <PowerOfTen>. The source has the same number.
;;
;; In: A = the power with the other sign, Scratch0 = the power
;; Out: ResultSignificand = the product, before the rounding
ScaleByTen = $FEE374

;; Guesses the exponent of the source for the base 10, from its exponent and the highest word of its significand. The
;; guess may be too small by one.
;; Out: DecimalExponent = the guess
GuessExponent = $FEE3D2

;; Makes a power of ten with 96 bits of significand.
;;
;; In: PowerOfTen = the power, positive
;; Out: SourceSignificand = 10 to the power
MakePowerOfTen = $FEE411

;; Gets 10 to the power in the low 4 bits of A from the table, as an unpacked number.
;;
;; In: A = the power
;; Out: SourceSignificand = the number
GetPowerOfTen = $FEE462

;; 10^0 to 10^16, as extended numbers.
PowersOfTen = $FEE49E

;; Rounds the result, a number, to an integer in the rounding direction.
;; Out: ResultSignificand = the integer
RoundToInteger = $FEE548

;; Converts a decimal record to a number of any format.
DecimalToBinary = $FEE633

;; Makes the source longer by a word at the top with 1 in it, for a carry.
;;
;; A number that does not fit gives a NaN, but that is not possible with 28 digits.
;; Uses: A, X
AddWord = $FEE7BD

;; Multiplies the destination by the source.
;; Out: ResultSignificand = the product, before the rounding
MultiplyNumbers = $FEE7DD

;; Moves the result down by the bits in <PowerExponent>. The lowest bit stands for all that goes out.
;; Uses: A, X, Y
ShiftResultDown = $FEE88C

;; SANEDecStr816: converts a decimal record to a string, or a string to a decimal record. The parameters are on the
;; stack: the addresses, and the opword last. It has no exceptions.
;;
;; The opword is 0 for a Pascal string, 1 for the way to a string, and 2 or more for a C string. The Apple Numerics
;; Manual has 2, 3 and 4 for these, and with those numbers every call reads a C string.
;; In: A = the direct page's address
;; Out: carry = clear
SANEDecStr816 = $FEE947

;; Makes a Pascal string of a decimal record, in the style of a decform record. A number that does not fit in
;; <MOST_CHARACTERS> characters gives "?", and so does a record with bad digits.
FormatDecimal = $FEE975

;; Reads a number at an index into a string, and makes a decimal record of it. The index goes behind the number, or
;; stays without one, but a Pascal string's loses its high byte when it is above 255.
;;
;; The routine for the next character takes return addresses off the stack at the string's end, and ends the scan.
ScanDecimal = $FEEC1C

;; The decimal record before a number is found: a NaN with the code of a bad text.
NanRecord = $FEEF0B

;; SANEElems816: replaces a number by one of the elementary functions of it. The parameters are on the stack: the
;; addresses, or an integer, and the opword last.
;;
;; It keeps the return addresses, and reads the arguments. A NaN among them is the result. The functions use the
;; arithmetic with the default environment, and all end in <FinishFunction>.
;; In: A = the direct page's address
;; Out: A = the word at <Zero> in the caller's direct page, or in ROM 00 its address, carry = clear
SANEElems816 = $FEEF15

;; The arguments of each function, for <ArgumentFlags>.
FunctionArguments = $FEEFCE

;; Finds the class and the sign of the number at <ValuePlace>.
;; Out: X = the class, A = the sign in bit 7
ClassifyPlace = $FEEFDF

;; Starts a function with one or two arguments, and all of them at <StartFunction::CheckNans>.
StartFunction = $FEEFF6

.scope StartFunction

;; Finds the class of the last argument, sets the default environment, and keeps on the stack what the end needs.
CheckNans = $FEF00F

.endscope


;; Keeps the environment in <KeptEnvironment>, and sets the default one.
EnterProcedure = $FEF072

;; Goes to the function's routine.
GoToFunction = $FEF083

;; The elementary functions by their opwords, from 0 up: each routine's address less one.
ElementaryFunctions = $FEF090

;; The calls of the arithmetic. The operand numbers in X and Y are offsets into <OperandPlaces>: the operand in X is
;; the source, and that in Y is the destination.
;;
;; This one multiplies the result by <Term2>.
;; Out: P = the flags from the arithmetic
ElementaryCalls = $FEF0B2

;; Finds the value of the polynomial in Y for <Term2>, and puts it in the operand in X.
;;
;; Horner's rule: multiplies by the variable and adds the next coefficient. A polynomial has the count of its terms
;; after the first one in a word, and then the coefficients, that of the highest power first.
EvaluatePolynomial = $FEF17E

;; The calls for the exceptions. This one clears an underflow.
ExceptionCalls = $FEF1FA

;; Copies the operand in X to the result.
;; Uses: A, X, Y
CopyToX = $FEF263

;; Changes the sign of <ScalePower>.
NegateScale = $FEF288

;; Multiplies the number at <ChangedPlace> by 2 to the power of the integral number at <OtherPlace>.
;;
;; A scale takes an integer. A power above 32,767 takes a scale by 32,767 and one by the rest. One above 65,534 takes
;; two by 32,767, and what is left cannot matter.
ScaleValue = $FEF296

;; Compares <Term3> with 32,767.
;; Out: negative = 32,767 is less, overflow = it is greater, zero = the two are equal
CompareWithGreatest = $FEF306

;; Ends a function with 0 as the result.
FinishWithConstant = $FEF30F

;; Ends a function: puts the result in its place, and goes to the arithmetic to restore the environment, which makes
;; the exceptions happen there too. That returns to the program.
FinishFunction = $FEF356

;; Calls an elementary function. The return addresses are as many as for a call of the tool set.
CallFunctionFar = $FEF39F

;; Calls the arithmetic in the same way.
CallArithmeticFar = $FEF3A4

;; Finds a logarithm: to the base e or 2, of x or of 1 + x. A negative number gives a NaN, and 0 gives minus infinity
;; and a division by zero.
Logarithm = $FEF3A9

;; Raises e or 2 to a power.
;;
;; It splits the power into an integer, in <Term1>, and a rest of at most a half for 2 to a power less 1. The result
;; of a power out of range is an infinity or 0.
Exponential = $FEF4D6

;; Raises e or 2 to a power, and subtracts 1. It is exact for small powers too.
ExponentialLess1 = $FEF553

;; Replaces the result by 2 to its power less 1, for a power from -1/2 to 1/2.
;;
;; It is 2 x P / (Q - x P), where P and Q are polynomials in the square of x.
Exp2Less1 = $FEF5CF

;; Raises a number to an integer power. Any number to the power 0 is 1, 0 and an infinity too.
PowerOfInteger = $FEF614

;; Finds the class and the sign of the result.
;; Out: X = the class, Y = the sign in bit 7, negative = the sign
ClassifyX = $FEF67F

;; Raises the result to the power in <PowerLeft>, of 8 bits, and divides 1 by it for a negative <IntegerPower>.
;;
;; If the power itself has an underflow or an overflow, it starts again with 1 divided by the number.
PowerByMultiplying = $FEF698

;; Raises the result to the power <ArgumentY>, by way of logarithms to the base 2.
PowerByLogarithm = $FEF6F0

;; Raises a number to the power of another one. A negative number needs an integral power.
PowerOfNumber = $FEF70E

;; Finds what a sum of 1 grows to: 1 and the rate, to the power of the number of periods. A rate less than -1 is
;; invalid.
Compound = $FEF803

;; Finds the present value of payments of 1: (1 - (1 + rate) ^ -periods) / rate. A rate of 0 gives the number of
;; periods.
Annuity = $FEF86D

;; The polynomial above the line for the logarithm to the base 2 of 1 + x, of degree 5. Its coefficients are about
;; 0.00282706, 0.0181828, 0.107711, 1.24702, -6.41941, 5.64106.
LogNumerator = $FEF942

;; The polynomial below the line for the logarithm to the base 2 of 1 + x, of degree 2. Its coefficients are about 1,
;; -2.87648, 1.95504.
LogDenominator = $FEF980

;; The polynomial above the line for 2^x - 1, of degree 3. Its coefficients are about -1.5231e-05, 0.0266554, 18.9784,
;; 1372.2.
ExpNumerator = $FEF9A0

;; The polynomial below the line for 2^x - 1, of degree 2. Its coefficients are about 1, 213.283, 3959.34.
ExpDenominator = $FEF9CA

;; 1.
NumberOne = $FEF9EA

;; -1.
MinusOne = $FEF9F4

;; 2.
NumberTwo = $FEF9FE

;; 3.
NumberThree = $FEFA08

;; 32,767.
GreatestScale = $FEFA12

;; The square root of 2.
Root2 = $FEFA1C

;; 1/2.
NumberHalf = $FEFA26

;; The square root of 1/2.
RootHalf = $FEFA30

;; 1/4.
NumberQuarter = $FEFA3A

;; 3/4.
NumberThreeQuarters = $FEFA44

;; 7/8.
SevenEighths = $FEFA4E

;; Pi/2.
HalfPi = $FEFA58

;; Pi/4.
QuarterPi = $FEFA62

;; The base of natural logarithms, 2.71828....
NumberE = $FEFA6C

;; The natural logarithm of 2, 0.693147....
Ln2 = $FEFA76

;; 0.
NumberZero = $FEFA80

;; -0.
MinusZero = $FEFA8A

;; Infinity.
NumberInfinity = $FEFA94

;; Minus infinity.
MinusInfinity = $FEFA9E

;; 32,767 as an integer, and a word that nothing reads.
GreatestPower = $FEFAA8

;; The polynomial below the line for the sine, of degree 3. Its coefficients are about 1, 273.693, 35349.5,
;; 2.05344e+06.
SineDenominator = $FEFAAC

;; The polynomial above the line for the sine, of degree 3. Its coefficients are about -0.759041, 158.465, -11220.4,
;; 342240.
SineNumerator = $FEFAD6

;; The polynomial below the line for the cosine, of degree 3. Its coefficients are about 1, 333.699, 51111.9,
;; 3.44771e+06.
CosineDenominator = $FEFB00

;; The polynomial above the line for the cosine, of degree 3. Its coefficients are about -0.104244, 28.4241, -2658.83,
;; 143655.
CosineNumerator = $FEFB2A

;; The polynomial below the line for the tangent, of degree 3. Its coefficients are about -1, 90.5371, -1679.99,
;; 3609.04.
TangentDenominator = $FEFB54

;; The polynomial above the line for the tangent, of degree 3. Its coefficients are about -3.31523e-07, 0.333232,
;; -29.2254, 481.205.
TangentNumerator = $FEFB7E

;; The polynomial below the line for the arctangent, of degree 4. Its coefficients are about 1.19394, 17.9342,
;; 71.1092, 102.822, 49.0055.
ArcDenominator = $FEFBA8

;; The polynomial above the line for the arctangent, of degree 4. Its coefficients are about 1, 10.1395, 24.4728,
;; 16.3352, 0.
ArcNumerator = $FEFBDC

;; The tangent of 30 degrees, 0.577350....
Tangent30 = $FEFC10

;; The tangent of 30 degrees less pi/6, 0.0537515....
ArcCorrection = $FEFC1A

;; The tangent of 15 degrees, 0.267949....
Tangent15 = $FEFC24

;; 16,807.
RandomMultiplier = $FEFC2E

;; 2^31 - 1.
RandomModulus = $FEFC38

;; The places of the operands: offsets in the direct page, and the addresses of the polynomials and the constants. The
;; last entry has no use.
OperandPlaces = $FEFC42

;; Finds the sine of an angle in radians. An infinity gives a NaN.
Sine = $FEFCA8

;; Prepares a NaN with the sign of the angle.
SetNanSign = $FEFCF2

;; Finds the cosine of an angle in radians, as the sine of a quarter turn more.
Cosine = $FEFCFB

;; Replaces the angle by its remainder for a quarter turn, and adds the count of the quarters to <TurnQuarter>.
TakeQuarters = $FEFD0E

;; Replaces the result by its sine, for an angle up to an eighth of a turn.
;;
;; It is x - x^3 P / Q, where P and Q are polynomials in the square of x.
SineOfX = $FEFD2F

.scope SineOfX

;; Puts the square of the result in <Term1>, its third power in <PowerPart>, and in <Term2> the quotient of two
;; polynomials for the square: the one after the operand in A by the operand in A.
FindQuotient = $FEFD4B

.endscope


;; Replaces the result by its cosine, for an angle up to an eighth of a turn. Large angles take another order of the
;; same sums, to keep their bits.
CosineOfX = $FEFD74

;; Finds the tangent of an angle in radians. An infinity gives a NaN.
Tangent = $FEFDBE

;; Replaces the result by its tangent, for an angle up to an eighth of a turn.
TangentOfX = $FEFDF2

;; Finds the arctangent of a number, in radians.
Arctangent = $FEFE48

;; Replaces the result, a positive number, by its arctangent.
;;
;; A number above 1 takes that of 1 divided by it, and one above the tangent of 15 degrees takes 30 degrees off.
ArctangentOfX = $FEFE72

;; Replaces a number from 1 to 2^31 - 2 by the next one of a sequence: 16,807 times it, modulo 2^31 - 1.
NextRandom = $FEFF08

;; Ends a function that made the system busy.
;; In: Y = the bytes of the parameters
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   WithError = X has the error
;;   ReturnGood = the system is not busy, and there is no error
;;   ReturnWithPage = the same, and X has the error
;;   ReturnToCaller = the same, with D off the stack
EndBusyCall = $FEFF1F

.scope EndBusyCall

;; Has the system be not busy again.
WithError = $FEFF22

;; There is no error. Nothing in the ROM comes here.
ReturnGood = $FEFF28

;; Takes D off the stack.
ReturnWithPage = $FEFF2B

;; Removes the parameters and returns.
ReturnToCaller = $FEFF2C

.endscope


;; Ends a function that made the system busy, with D off the stack.
;; In: Y = the bytes of the parameters
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   WithError = X has the error
EndBusyCallHere = $FEFF30

.scope EndBusyCallHere

;; Has the system be not busy again.
WithError = $FEFF33

.endscope


;; Ends a function without an error. Nothing in the ROM comes here.
;; In: Y = the bytes of the parameters
ReturnGoodHere = $FEFF39

;; Ends a function with no bytes of parameters, and has the system be not busy again.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
ReturnBusy0 = $FEFF3E

.scope ReturnBusy0

;; There is no error.
PullPage = $FEFF3F

;; Takes D off the stack.
PullPageWithError = $FEFF42

.endscope


;; Ends a function with 10 bytes of parameters, and has the system be not busy again.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
ReturnBusy10 = $FEFF49

.scope ReturnBusy10

;; There is no error.
PullPage = $FEFF4A

;; Takes D off the stack.
PullPageWithError = $FEFF4D

.endscope


;; Ends a function with 12 bytes of parameters, and has the system be not busy again.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
ReturnBusy12 = $FEFF54

.scope ReturnBusy12

;; There is no error.
PullPage = $FEFF55

;; Takes D off the stack.
PullPageWithError = $FEFF58

.endscope


;; Ends a function with 2 bytes of parameters, and has the system be not busy again.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
ReturnBusy2 = $FEFF5F

.scope ReturnBusy2

;; There is no error.
PullPage = $FEFF60

;; Takes D off the stack.
PullPageWithError = $FEFF63

.endscope


;; Ends a function with 4 bytes of parameters, and has the system be not busy again.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
ReturnBusy4 = $FEFF6A

.scope ReturnBusy4

;; There is no error.
PullPage = $FEFF6B

;; Takes D off the stack.
PullPageWithError = $FEFF6E

.endscope


;; Ends a function with 6 bytes of parameters, and has the system be not busy again.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
ReturnBusy6 = $FEFF75

.scope ReturnBusy6

;; There is no error.
PullPage = $FEFF76

;; Takes D off the stack.
PullPageWithError = $FEFF79

.endscope


;; Ends a function with 8 bytes of parameters, and has the system be not busy again.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
ReturnBusy8 = $FEFF80

.scope ReturnBusy8

;; There is no error.
PullPage = $FEFF81

;; Takes D off the stack.
PullPageWithError = $FEFF84

;; Has the system be not busy again.
WithError = $FEFF85

.endscope


;; Ends a function with no bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
Return0 = $FEFF8B

.scope Return0

;; There is no error.
PullPage = $FEFF8C

;; Takes D off the stack.
PullPageWithError = $FEFF8F

;; Sets the size.
WithError = $FEFF90

.endscope


;; Ends a function with 10 bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
Return10 = $FEFF96

.scope Return10

;; There is no error.
PullPage = $FEFF97

;; Takes D off the stack.
PullPageWithError = $FEFF9A

.endscope


;; Ends a function with 12 bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
Return12 = $FEFFA1

.scope Return12

;; There is no error.
PullPage = $FEFFA2

;; Takes D off the stack.
PullPageWithError = $FEFFA5

.endscope


;; Ends a function with 14 bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
Return14 = $FEFFAC

.scope Return14

;; There is no error.
PullPage = $FEFFAD

;; Takes D off the stack.
PullPageWithError = $FEFFB0

;; Sets the size.
WithError = $FEFFB1

.endscope


;; Ends a function with 2 bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
Return2 = $FEFFB7

.scope Return2

;; There is no error.
PullPage = $FEFFB8

;; Takes D off the stack.
PullPageWithError = $FEFFBB

;; Sets the size.
WithError = $FEFFBC

.endscope


;; Ends a function with 4 bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
Return4 = $FEFFC2

.scope Return4

;; There is no error.
PullPage = $FEFFC3

;; Takes D off the stack.
PullPageWithError = $FEFFC6

;; Sets the size.
WithError = $FEFFC7

.endscope


;; Ends a function with 6 bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
Return6 = $FEFFCD

.scope Return6

;; There is no error.
PullPage = $FEFFCE

;; Takes D off the stack.
PullPageWithError = $FEFFD1

;; Sets the size.
WithError = $FEFFD2

.endscope


;; Ends a function with 8 bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
;;   WithError = X has the error
Return8 = $FEFFD8

.scope Return8

;; There is no error.
PullPage = $FEFFD9

;; Takes D off the stack.
PullPageWithError = $FEFFDC

;; Sets the size.
WithError = $FEFFDD

.endscope


;; Ends a function that a tool set does not have, with the error $FFFF.
;; Out: A = $FFFF, carry = set
IgnoreCall = $FEFFE3

;; Ends a function with 16 bytes of parameters.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   PullPage = D is on the stack, and there is no error
;;   PullPageWithError = D is on the stack, and X has the error
Return16 = $FEFFE9

.scope Return16

;; There is no error.
PullPage = $FEFFEA

;; Takes D off the stack.
PullPageWithError = $FEFFED

.endscope


;; The bytes after the last one in use.
BankEnd = $FEFFF4

;; The function pointer table of the Memory Manager, tool set 2.
MemoryFunctions = $FF0000

;; The function pointer table of the RAM disk, tool set 13.
RamDiskFunctions = $FF00C0

;; The function pointer table of the sound tools, tool set 8.
SoundFunctions = $FF3E00

;; The function pointer table of the Apple Desktop Bus tools, tool set 9.
AdbFunctions = $FF8000

;; The addresses of the screen's lines in bank $E1, a word each, in bank $FF.
;; Inherit: <Apple2gsFunctions:SuperHiResLines>
SuperHiResLines = $FFBD74

;; The end of a function in the Scheduler's code: ToolReturn::WithError.
;; In: X = the error or 0, Y = the bytes of the parameters
ToolReturnWithError = $FFBF0B

;; The function pointer table of the Scheduler, tool set 7.
SchedulerFunctions = $FFBF45

;; Inherit: <Apple2gsFunctions:ReinstallAccessoriesEntry>
ReinstallAccessories = $FFC06E

