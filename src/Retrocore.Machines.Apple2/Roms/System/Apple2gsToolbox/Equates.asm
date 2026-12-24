; retrocore: style=strict
;; Constants and names of the Toolbox's bank.

; The machine.

;; The bank that the code runs in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = $FE0000

; The Toolbox. The *Toolbox Reference* has the calls and the tables, in volume 2's appendix A.

;; The vector that goes to a function of a system tool set. A program calls it with the function's number in X, whose
;; low byte is the tool set's.
ToolDispatcher = $E10000

;; The same for code that was called with a jsl itself, so that a second return address is on the stack.
ToolDispatcherFromGlue = $E10004

;; The same as <ToolDispatcher> for the user's tool sets.
UserToolDispatcher = $E10008

;; The same as <ToolDispatcherFromGlue> for the user's tool sets.
UserToolDispatcherFromGlue = $E1000C

;; The bytes of the four vectors.
DISPATCHER_VECTORS_SIZE = 16

;; Inherit: <Apple2gsFunctions:IncrementBusyVector>
IncrementBusyVector = $E10064

;; Inherit: <Apple2gsFunctions:DecrementBusyVector>
DecrementBusyVector = $E10068

;; Inherit: <Apple2gsFunctions:RomToolsVector>
RomToolsVector = $E1007C

;; Where a function of a tool set ends that made the system busy: it has the system be not busy again, and goes on as
;; <ToStrip>.
;; In: X = the error or 0, Y = the bytes of the parameters
ToBusyStrip = $E10180

;; Where a function of a tool set ends: it moves the two return addresses over the parameters.
;; In: X = the error or 0, Y = the bytes of the parameters
ToStrip = $E10184

;; The bytes of the code at <ToBusyStrip>.
RETURN_VECTORS_SIZE = 8

;; The address of the system's tool pointer table, which starts with the count of its entries and has the address of
;; each tool set's function pointer table.
SystemTools = $E103C0

;; The address of the user's tool pointer table.
UserTools = $E103C4

;; The address of the system's work area pointer table, with an entry for each tool set.
SystemWorkAreas = $E103C8

;; The address of the user's work area pointer table.
UserWorkAreas = $E103CC

;; The end of a function in the Scheduler's code: ToolReturn::WithError.
;; In: X = the error or 0, Y = the bytes of the parameters
ToolReturnWithError = $FFBF0B

.if ROM_VERSION = 3
;; The highest number of a tool set in the ROM's table.
LAST_TOOL_SET = 48
.else
;; The highest number of a tool set in the ROM's table.
LAST_TOOL_SET = 32
.endif

.if ROM_VERSION = 3
;; The highest number of a tool set that is in the ROM.
LAST_ROM_TOOL_SET = 28
.else
;; The highest number of a tool set that is in the ROM.
LAST_ROM_TOOL_SET = 13
.endif

;; The first tool set that <TLBootInit> boots and <TLReset> resets: the Miscellaneous Tools.
MISCELLANEOUS_TOOLS = 3

;; The boot function of each tool set, in a function's number.
FUNCTION_BOOT = $0100

;; The reset function of each tool set, in a function's number.
FUNCTION_RESET = $0500

;; The dispatcher's error for a tool set that is not there.
ERROR_NO_TOOL_SET = 1

;; The dispatcher's error for a function that the set does not have.
ERROR_NO_FUNCTION = 2

.if ROM_VERSION = 3
;; The error of the Tool Locator's own functions for a tool set that is not there.
ERROR_NO_TOOL_SET_HERE = $0111
.else
;; The error of the Tool Locator's own functions for a tool set that is not there. The guide has <ERROR_NO_TOOL_SET>.
ERROR_NO_TOOL_SET_HERE = $11
.endif

.if ROM_VERSION = 3
;; The error of the Tool Locator's own functions for a function that is not there.
ERROR_NO_FUNCTION_HERE = $0112
.else
;; The error of the Tool Locator's own functions for a function that is not there. The guide has <ERROR_NO_FUNCTION>.
ERROR_NO_FUNCTION_HERE = $12
.endif

.if ROM_VERSION = 0
;; What the system's work area pointer table is before <TLBootInit> makes one: 256 of the zeros at the end of the bank.
EmptyWorkAreas = $FF00
.endif

;; The bytes that <DispatchTool> takes on the stack.
DISPATCH_FRAME = 10

.if ROM_VERSION = 3
;; The version of the Tool Locator: 3.0.
LOCATOR_VERSION = $0300
.elseif ROM_VERSION = 0
;; The version of the Tool Locator: 1.0.
LOCATOR_VERSION = $0100
.else
;; The version of the Tool Locator: 2.0.
LOCATOR_VERSION = $0200
.endif

;; The owner of the Tool Locator's memory.
LOCATOR_OWNER = $9000

; The tool sets of bank $FF.

.if ROM_VERSION = 3
;; The function pointer table of the Memory Manager, tool set 2.
MemoryFunctions = $FC0000
.else
;; The function pointer table of the Memory Manager, tool set 2.
MemoryFunctions = $FF0000
.endif

.if ROM_VERSION = 3
;; The function pointer table of the Scheduler, tool set 7.
SchedulerFunctions = $FCDBDF
.elseif ROM_VERSION = 1
;; The function pointer table of the Scheduler, tool set 7.
SchedulerFunctions = $FFBF45
.endif

.if ROM_VERSION = 3
;; The function pointer table of the sound tools, tool set 8.
SoundFunctions = $FCCB53
.else
;; The function pointer table of the sound tools, tool set 8.
SoundFunctions = $FF3E00
.endif

.if ROM_VERSION = 3
;; The function pointer table of the Apple Desktop Bus tools, tool set 9.
AdbFunctions = $FCD6B2
.else
;; The function pointer table of the Apple Desktop Bus tools, tool set 9.
AdbFunctions = $FF8000
.endif

.if ROM_VERSION = 3
;; The function pointer table of the RAM disk, tool set 13.
RamDiskFunctions = $FC00C0
.else
;; The function pointer table of the RAM disk, tool set 13.
RamDiskFunctions = $FF00C0
.endif

;; Inherit: <Apple2gsMemory:HandleAttributes>
HandleAttributes = 4

;; Inherit: <Apple2gsMemory:ATTRIBUTE_LOCKED>
ATTRIBUTE_LOCKED = %1000000000000000

;; Inherit: <Apple2gsMemory:ATTRIBUTE_NO_SPECIAL>
ATTRIBUTE_NO_SPECIAL = %0000000000001000

;; Inherit: <Apple2gsMemory:MemoryVectors>
MemoryVectors = $E11680

; The Text Tools.

;; Inherit: <Apple2gsAppleTalk:ASCII_HIGH_BIT>
ASCII_HIGH_BIT = %10000000

;; Inherit: <Apple2gsMonitor:StateRegister>
StateRegister = $C068

;; Inherit: <Apple2gsMonitor:STATE_LANGUAGE_CARD_ROM>
STATE_LANGUAGE_CARD_ROM = %00001000

;; The hook of the Monitor's character output.
BasicOutput = $36

;; The hook of the Monitor's character input.
BasicInput = $38

;; The Monitor's routine that reads a key.
ReadKey = $FD0C

;; Inherit: <Apple2gsFunctions:CharacterOut>
CharacterOut = $FDED

;; The start of the slots' pages: slot 1's is at $C100.
SLOT_ROM_START = $C000

;; The slot of the 80-column screen and the keyboard.
SLOT_80_COLUMNS = 3

;; The low byte of the first address that says that a slot's page has the Pascal entries.
PASCAL_ID_1 = $05

;; The value there.
PASCAL_ID_1_VALUE = $38

;; The low byte of the second address.
PASCAL_ID_2 = $07

;; The value there.
PASCAL_ID_2_VALUE = $18

;; The low byte of the address with the low byte of the Pascal entry that starts the slot's device.
PASCAL_START = $0D

;; The same for the one that reads.
PASCAL_READ = $0E

;; The same for the one that writes.
PASCAL_WRITE = $0F

;; The same for the one that gives the status.
PASCAL_STATUS = $10

;; The same for the one that takes a control code.
PASCAL_CONTROL = $12

;; Bank $E1, which has the vectors, the text screen and the memory of the Text Tools.
BANK_E1 = $E10000

;; The masks of the three devices: for each the bits to keep of a character, and then the bits to set.
TextMasks = $E115AA

;; The types of the three devices, a byte each.
TextDeviceTypes = $E115B0

;; The slots of the three devices, or the addresses of their drivers, 4 bytes each.
TextDevicePlaces = $E115B3

;; The hook of an error output with BASIC entries, which <BasicOutput> has during its calls.
ErrorOutputHook = $E115BF

;; The bytes from <TextDeviceTypes> on that <TextBootInit> clears. The last is the first of <ErrorOutputHook>.
TEXT_DEVICES_SIZE = 16

;; The type of a device in a slot whose firmware has the entries for BASIC.
DEVICE_BASIC = 0

;; The type of a device in a slot whose firmware has the entries for Pascal.
DEVICE_PASCAL = 1

;; The type of a device with a program's driver in RAM.
DEVICE_RAM = 2

;; The number of the input.
TEXT_INPUT = 0

;; The number of the output.
TEXT_OUTPUT = 1

;; The number of the error output.
TEXT_ERROR_OUTPUT = 2

;; The count of the devices.
TEXT_DEVICES = 3

;; The command that starts a device.
COMMAND_START = 0

;; The command that reads a character.
COMMAND_READ = 1

;; The command that writes a character.
COMMAND_WRITE = 2

;; The command that asks for the status.
COMMAND_STATUS = 3

;; The command that gives a control code.
COMMAND_CONTROL = 4

;; The bits of a command's number.
COMMAND_MASK = %00000111

;; The flag of a command for a device whose type is <DEVICE_PASCAL>.
DRIVER_PASCAL = %01000000

;; The bit that goes with it, for the second half of <EntryOffsets>.
DRIVER_PASCAL_TABLE = %00001000

;; The flag of a command for the error output.
DRIVER_ERROR_OUTPUT = %10000000

;; Overflow's bit in the processor's status.
STATUS_OVERFLOW = %01000000

;; The high byte of the Text Tools' errors. The driver's error is the low byte.
TEXT_ERRORS = $0C00

;; The error for a device that is not there, or whose slot has no firmware for it.
ERROR_BAD_TEXT_DEVICE = $0C01

;; The code of a return.
RETURN = 13

;; The code of a line feed.
LINE_FEED = 10

.if ROM_VERSION = 3
;; The version of the Text Tools: 3.0.
TEXT_VERSION = $0300
.elseif ROM_VERSION = 0
;; The version of the Text Tools: 1.0.
TEXT_VERSION = $0100
.else
;; The version of the Text Tools: 2.0.
TEXT_VERSION = $0200
.endif

; The Integer Math Tool Set.

.if ROM_VERSION = 3
;; The version of the Integer Math Tool Set: 3.0.
MATH_VERSION = $0300
.elseif ROM_VERSION = 0
;; The version of the Integer Math Tool Set: 1.0.
MATH_VERSION = $0100
.else
;; The version of the Integer Math Tool Set: 2.0.
MATH_VERSION = $0200
.endif

;; The error for a divisor of 0.
ERROR_BAD_INPUT = $0B01

;; The error for text with a character that is no digit.
ERROR_BAD_CHARACTER = $0B02

;; The error for text with a number that does not fit.
ERROR_NUMBER_OVERFLOW = $0B03

;; The error for text that is too short for a number.
ERROR_TEXT_TOO_SHORT = $0B04

;; What the digits from A on have more than the others in their code.
LETTER_OFFSET = 'A' - '9' - 1

;; The bits of fraction of a Fixed.
FIXED_FRACTION_BITS = 16

;; The bits of fraction of a Frac.
FRAC_FRACTION_BITS = 30

;; 1 as a Frac.
FRAC_ONE = $40000000

;; The exponent of 1 in a SANE extended number.
EXTENDED_EXPONENT_BIAS = $3FFF

;; The exponent of a Fixed with bit 31 set, 32,768.
FIXED_EXPONENT = EXTENDED_EXPONENT_BIAS + 32 - FIXED_FRACTION_BITS - 1

;; The exponent of a Frac with bit 31 set, 2.
FRAC_EXPONENT = EXTENDED_EXPONENT_BIAS + 32 - FRAC_FRACTION_BITS - 1

;; An eighth of a turn in radians, with 16 bits of fraction.
EIGHTH_OF_TURN = $C910

;; A quarter of a turn, as a Fixed.
QUARTER_TURN = $00019220

;; Half a turn, as a Fixed.
HALF_TURN = $00032440

;; The first term of `FracSin` for a sine, about 2, as a Frac without a sign.
SINE_TERM_1 = $7FFFD609

;; The second, about -1.333, for the square of the angle.
SINE_TERM_2 = $AAB3314D

;; The third, about 0.26.
SINE_TERM_3 = $10A208E5

;; The first term for a cosine after 1, about -2, as a Frac.
COSINE_TERM_1 = $800011A7

;; The second, about 0.6665.
COSINE_TERM_2 = $2AA7F29A

;; The third, about -0.087.
COSINE_TERM_3 = $FA6E2A42

;; The first term of `FixATan2`, about 1, as a Frac.
ARC_TERM_1 = $3FFFA073

;; The second, about -0.3326, for the square of the quotient.
ARC_TERM_2 = $EAB64EBE

;; The third, about 0.1935.
ARC_TERM_3 = $0C62F72C

;; The fourth, about -0.1164.
ARC_TERM_4 = $F88C77F2

;; The fifth, about 0.0526.
ARC_TERM_5 = $035E92FE

;; The sixth, about -0.0117.
ARC_TERM_6 = $FF3FFE62

;; QuickDraw II's vectors: 127 `jml` instructions and the address that <KeptCursorVector> holds.
QuickDrawVectors = $E01E00

; The Desk Manager.

.if ROM_VERSION = 3
;; The version of the Desk Manager: 3.0.
DESK_VERSION = $0300
.elseif ROM_VERSION = 0
;; The version of the Desk Manager: 1.0.
DESK_VERSION = $0100
.else
;; The version of the Desk Manager: 2.0.
DESK_VERSION = $0200
.endif

;; The type of the Desk Manager's ID, for a desk accessory.
DESK_OWNER = $5000

;; The error of <InstallCDA> for a full menu. The program gets the call's number in its place.
ERROR_TOO_MANY_ACCESSORIES = $0501

;; The number of <DeskManagerVector> for <SetVector>.
DESK_MANAGER_VECTOR = $12

;; The number of the Toolbox's call <SaveAll>.
TOOL_SAVE_ALL = $0B05

;; The number of the Toolbox's call <RestAll>.
TOOL_REST_ALL = $0C05

;; The number of the Toolbox's call <ChooseCDA>.
TOOL_CHOOSE_CDA = $1105

;; Inherit: <Apple2gsFunctions:ReinstallAccessoriesEntry>
ReinstallAccessories = $FFC06E

;; Inherit: <Apple2gsFunctions:ApplySettingsVector>
ApplySettingsVector = $E10094

;; The vector to the Control Panel.
ControlPanelVector = $E10090

;; The vector to the firmware's change of the alternate display.
AlternateDisplayVector = $E100A4

;; The Scheduler's busy word: not 0 while a tool set or the firmware must not be called.
BusyWord = $E100FF

;; Inherit: <Apple2gsFunctions:VerticalBlankForUser>
VerticalBlankForUser = $E100D7

;; Inherit: <Apple2gsFunctions:BreakSpeed>
BreakSpeed = $E1011A

.if ROM_VERSION = 3
;; The cursor's character, and after it a byte of the text firmware's state.
CursorCharacter = $E10135
.else
;; The cursor's character, and after it a byte of the text firmware's state.
CursorCharacter = $E10134
.endif

;; The bank of the Desk Manager's memory.
BANK_E0 = $E00000

;; The bytes of a handle.
HANDLE_SIZE = 4

;; How many accessories the list grows for at once.
ACCESSORIES_ADDED = 8

;; The most accessories in the menu.
MAXIMUM_ACCESSORIES = 13

;; The stack's page.
STACK_PAGE = $0100

;; Text page one.
TEXT_PAGE = $0400

;; The bytes of a text page.
TEXT_PAGE_SIZE = $0400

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

;; The bytes of <KeptInterrupts>.
KEPT_INTERRUPTS_SIZE = 13

;; The bytes of <KeptRegisters>.
KEPT_REGISTERS_SIZE = 20

;; <VerticalBlankForUser>, a byte for each <KeptCopy>.
KeptUserBlank = $E01D61

;; The program's D.
KeptDirect = $E01D63

;; The state of slot 3's firmware.
KeptSlot3 = $E01D65

.if ROM_VERSION = 3
;; The high byte of the line's address that slot 3's built-in firmware keeps over a Pascal call, in the screen's holes.
SavedTextBaseHigh = $07FB
.endif

;; The Control Panel's columns: 0 for 40.
MenuColumns = $E01D66

;; <NO_ACCESSORIES_SHOWN>, or 0 while the menu shows, which keeps it from showing twice: the high byte of a word that
;; is stored in <MenuColumns>.
AccessoriesShown = $E01D67

;; The value of <AccessoriesShown> that lets the menu show.
NO_ACCESSORIES_SHOWN = $00FF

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

;; The place in <DeskStrings> of the Control Panel's name.
DESK_STRING_CONTROL_PANEL = 1

;; The place in <DeskStrings> of the name of Quit.
DESK_STRING_QUIT = 2

;; The place in <DeskStrings> of the line with the keys.
DESK_STRING_KEYS = 3

;; The item that is selected.
SelectedItem = $E01DB0

;; The value of <SelectedItem> for Quit. 0 is the Control Panel, and the accessories follow from 1.
ITEM_QUIT = $00FF

;; The Text Tools' input.
KeptInput = $E01DB4

;; The masks of the Text Tools' input.
KeptInputMasks = $E01DBA

;; The lines between the menu's title and its keys.
MENU_LINES = 19

;; A handle for <GetFromHandle>, or the address of a table, in the direct page.
DeskHandle = $3C

;; The address from <GetFromHandle>, in the direct page.
DeskPointer = $40

;; The Monitor's cursor column, in page zero.
CursorColumn = $24

;; The Monitor's cursor row, in page zero.
CursorRow = $25

;; The Monitor's mask for the characters, in page zero.
InverseFlag = $32

;; The value of <InverseFlag> for normal text.
INVERSE_FLAG_NORMAL = $FF

;; The value of <InverseFlag> for inverse text.
INVERSE_FLAG_INVERSE = $7F

;; The Monitor's routine that goes to the cursor's row.
SET_ROW = $FC22

;; The number of the Control Panel's setting for the columns, for <ReadBParam>.
SETTING_COLUMNS = $19

;; The number of the setting for the volume.
SETTING_VOLUME = $1E

;; The number of the setting for the speed.
SETTING_SPEED = $20

;; The low byte of the first address that says that a slot has a mouse card.
MOUSE_CARD_ID_1 = $0C

;; The value there.
MOUSE_CARD_ID_1_VALUE = $20

;; The low byte of the second address.
MOUSE_CARD_ID_2 = $FB

;; The value there.
MOUSE_CARD_ID_2_VALUE = $D6

;; The slots' bytes of the screen's holes between those of <MouseYHigh> and <MouseStatus>.
SlotBytes6 = $0678

;; The slots' bytes after <SlotBytes6>.
SlotBytes7 = $06F8

;; The event for a key.
EVENT_KEY_DOWN = 3

;; The event for the desk accessories' menu.
EVENT_DESK_ACCESSORY = 10

;; The up arrow's key.
KEY_UP = 11

;; The Escape key.
KEY_ESCAPE = 27

;; The character that rings the bell.
CHARACTER_BELL = 7

;; The character that clears the screen.
CHARACTER_CLEAR = 12

;; The character that sets 40 columns.
CHARACTER_40_COLUMNS = 17

;; The character that turns MouseText off.
CHARACTER_MOUSETEXT_OFF = 24

;; The character that turns MouseText on.
CHARACTER_MOUSETEXT = 27

;; The bit of the state register for the language card's bank 2.
STATE_BANK_2 = %00000100

;; The bit of <VideoMode> for super hi-res.
VIDEO_SUPER_HI_RES = %10000000

;; The bit of <VideoMode> for memory without the hi-res screen's order.
VIDEO_LINEAR = %01000000

;; Turns 80STORE off.
Store80Off = $C000

;; Turns 80STORE on.
Store80On = $C001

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

;; Bit 7: whether 80STORE is on.
Store80State = $C018

;; Bit 7: whether the display shows text. The mixed mode's state is next.
TextState = $C01A

;; Bit 7: whether page two is on. The state of hi-res is next.
Page2State = $C01C

;; Bit 7: whether the alternate characters are on. The state of 80 columns is next.
AlternateCharactersState = $C01E

;; Inherit: <Apple2gsMonitor:VideoMode>
VideoMode = $C029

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

; The Event Manager.

.if ROM_VERSION = 3
;; The version of the Event Manager: 3.0.
EVENT_VERSION = $0300
.elseif ROM_VERSION = 0
;; The version of the Event Manager: 1.0.
EVENT_VERSION = $0100
.else
;; The version of the Event Manager: 2.0.
EVENT_VERSION = $0200
.endif

;; The Event Manager's number, for <SetWAP>.
EVENT_MANAGER = 6

;; The error for a second start.
ERROR_EVENTS_STARTED = $0601

;; The error of <EMReset> once the Event Manager has started.
ERROR_CANNOT_RESET = $0602

;; The error for a call before the start.
ERROR_EVENTS_NOT_STARTED = $0603

;; The error for a kind of event that is not there.
ERROR_BAD_EVENT = $0604

;; The error for a button that is not there.
ERROR_BAD_BUTTON = $0605

;; The error for a queue with more than <MAXIMUM_QUEUE_COUNT> entries.
ERROR_QUEUE_TOO_LARGE = $0606

;; The error when there is no memory for the queue.
ERROR_NO_QUEUE_MEMORY = $0607

;; The machine's failure for an entry with a kind that is not there.
ERROR_QUEUE_DAMAGED = $0681

;; The machine's failure for a queue without a handle.
ERROR_QUEUE_HANDLE = $0682

;; The count of the queue's entries for a program that asks for 0.
DEFAULT_QUEUE_COUNT = 20

;; The most entries of the queue.
MAXIMUM_QUEUE_COUNT = 3639

;; The bytes of a queue's entry.
ENTRY_SIZE = 18

;; The place of the event's kind in an entry. The event's other fields follow.
ENTRY_KIND = 2

;; The kind of an entry that is free.
ENTRY_FREE = $FFFF

;; The bytes of an event record.
EVENT_SIZE = 16

;; The place of the message in an event record, a long. The kind is before it.
EVENT_MESSAGE = 2

;; The place of the time in an event record, a long.
EVENT_WHEN = 6

;; The place of the mouse's place in an event record, a point.
EVENT_WHERE = 10

;; The place of the modifiers in an event record.
EVENT_MODIFIERS = 14

;; The count of the kinds of events.
EVENT_KINDS = 16

;; The event for a mouse button that goes down.
EVENT_MOUSE_DOWN = 1

;; The event for a mouse button that goes up.
EVENT_MOUSE_UP = 2

;; The event for a key that repeats.
EVENT_AUTO_KEY = 5

;; The event for a window to draw.
EVENT_UPDATE = 6

;; The event for a window that gets active or inactive.
EVENT_ACTIVATE = 8

;; The event for another program.
EVENT_SWITCH = 9

;; The mask that <StillDown> looks for: the null event's bit and the mouse's.
MOUSE_EVENTS = %00000111

;; The modifier flag of an activate event for a window that gets active.
ACTIVATE_FLAG = %00000001

;; The modifier flag for a change between the program's windows and the system's.
ACTIVATE_CHANGE = %00000010

;; The modifier flag for button 0 up.
BUTTON_0_UP = %10000000

;; The modifier flag for button 1 up.
BUTTON_1_UP = %01000000

;; What the journal's driver gets for <TickCount>.
JOURNAL_TICKS = 0

;; What the journal's driver gets for <GetMouse>.
JOURNAL_MOUSE = 1

;; What the journal's driver gets for <Button>.
JOURNAL_BUTTON = 2

;; What the journal's driver gets for an event.
JOURNAL_EVENT = 4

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

;; The vector to the cursor's drawing, with the mouse's place on the stack. QuickDraw sets it.
CursorVector = $E10060

;; The bit of <MouseState> for button 0.
MOUSE_BUTTON_0_DOWN = $8000

;; The bit of <MouseState> for button 1.
MOUSE_BUTTON_1_DOWN = $1000

;; The bit of <MouseState> for a mouse that has moved.
MOUSE_HAS_MOVED = $2000

;; The bit for <MouseInterrupt> when the mouse has moved, the same as the mouse firmware's for its interrupt.
MOUSE_PLACE_CHANGED = %00000010

;; The bit for <MouseInterrupt> when a button has changed.
MOUSE_BUTTON_CHANGED = %00000100

;; The mouse's mode for on, without interrupts.
MOUSE_ON = 1

;; The mouse's mode for on, with interrupts when it moves and when a button changes.
MOUSE_ON_WITH_INTERRUPTS = 7

;; The bit of <SlotRomSelect> for a card in slot 4.
SLOT_4_CARD = %00010000

;; The number of the mouse's vector for <SetVector>.
VECTOR_MOUSE = 13

;; The number of the keyboard's vector.
VECTOR_KEYBOARD = 15

;; The number of the vector of the keyboard buffer's flush.
VECTOR_FLUSH = 19

;; The number of the vector of vertical blanking.
VECTOR_VERTICAL_BLANK = 12

;; The number of <KeyboardOn> for <IntSource>.
SOURCE_KEYBOARD_ON = 0

;; The number of <KeyboardOff>.
SOURCE_KEYBOARD_OFF = 1

;; The number of <VerticalBlankOn>.
SOURCE_VERTICAL_BLANK_ON = 2

;; The number of <VerticalBlankOff>.
SOURCE_VERTICAL_BLANK_OFF = 3

;; The number of <AdbOn>.
SOURCE_ADB_ON = 10

;; The number of the Control Panel's setting for the keyboard's buffer, for <ReadBParam>.
SETTING_KEYBOARD_BUFFER = $2B

;; The number of the setting for double clicks.
SETTING_DOUBLE_CLICK = $2E

;; The number of the setting for the caret's blinks.
SETTING_CARET_BLINK = $2F

;; The ADB microcontroller's command that sets modes, for the Toolbox's SendInfo.
ADB_SET_MODES = 4

;; The ADB microcontroller's command that clears modes.
ADB_CLEAR_MODES = 5

;; The number of the Toolbox's call <SystemEvent>.
TOOL_SYSTEM_EVENT = $1A05

;; Inherit: <Apple2gsMemory:ATTRIBUTE_PAGE>
ATTRIBUTE_PAGE = %0000000000000100

;; The keyboard's modifier keys, a bit each: Shift from bit 0, then Control, Caps Lock, <KEY_REPEATED>, the keypad, a
;; change of these, Option and Apple.
KeyModifiers = $C025

;; The bit of <KeyModifiers> for a key that repeats.
KEY_REPEATED = %00001000

; The Miscellaneous Tools.

.if ROM_VERSION = 3
;; The version of the Miscellaneous Tools: 3.0.
MISCELLANEOUS_VERSION = $0300
.elseif ROM_VERSION = 0
;; The version of the Miscellaneous Tools: 1.0.
MISCELLANEOUS_VERSION = $0100
.else
;; The version of the Miscellaneous Tools: 2.0.
MISCELLANEOUS_VERSION = $0200
.endif

.if ROM_VERSION = 0
;; The Miscellaneous Tools' own ID, which is not in the table.
MISCELLANEOUS_OWNER = $4100
.else
;; The Miscellaneous Tools' own ID, the first in the table.
MISCELLANEOUS_OWNER = $4101
.endif

;; The error for a parameter that is out of range.
ERROR_BAD_PARAMETER = $0301

;; The error when no slot has mouse firmware.
ERROR_NO_DEVICE = $0302

;; The error for a heartbeat task that is in the list already.
ERROR_TASK_IN_LIST = $0303

;; The error for a heartbeat task without its signature.
ERROR_NO_SIGNATURE = $0304

.if ROM_VERSION = 3
;; The error for an element that is not in the queue.
ERROR_NOT_IN_QUEUE = $0380

;; The error for an element of a queue without <HEARTBEAT_SIGNATURE>.
ERROR_BAD_QUEUE_HEADER = $0381

;; The error for an element that is in the queue already.
ERROR_IN_QUEUE = $0382
.endif

;; The error for a task without its signature in the heartbeat's list.
ERROR_LIST_DAMAGED = $0305

;; What <SetHeartBeat> gives for <ERROR_LIST_DAMAGED>, without the tool set's number.
ERROR_LIST_DAMAGED_WITHOUT_SET = 5

;; The error for a heartbeat task that is not in the list.
ERROR_TASK_NOT_IN_LIST = $0306

;; The error of <ReadBRam> when the battery-powered memory was bad, and of <ReadTimeHex> when the clock gives no two
;; equal readings.
ERROR_CLOCK_FAILED = $0307

;; The machine's failure for a task without its signature, at vertical blanking.
ERROR_LIST_DAMAGED_AT_TICK = $0308

;; The error when the mouse has no slot.
ERROR_NOT_CONNECTED = $0309

;; The error when a type has no numbers left for an ID, or for an ID that is not there.
ERROR_NO_ID = $030B

;; The error of <ReadBParam> when the battery-powered memory was bad.
ERROR_BYTE_NOT_READ = $0133

;; The machine's failure when a tool set gets no memory as it starts.
ERROR_OUT_OF_MEMORY = $25

;; The code of a JML, which the vectors in bank $E1 start with.
JML_OPCODE = $5C

;; The count of the vectors from <ToolDispatcher> on.
VECTOR_COUNT = 45

;; Inherit: <Apple2gsFunctions:SystemDeathVector>
SystemDeathVector = $E1001C

;; Inherit: <Apple2gsFunctions:VerticalBlankVector>
VerticalBlankVector = $E10030

;; Inherit: <Apple2gsFunctions:KeyboardVector>
KeyboardVector = $E1003C

;; Inherit: <Apple2gsFunctions:WriteSettingsVector>
WriteSettingsVector = $E10080

;; The vector to the firmware's read of the battery-powered memory to <Settings>.
ReadSettingsVector = $E10084

;; The vector to the firmware's write of <ClockNewTime> to the clock chip.
WriteTimeVector = $E10088

;; The vector to the firmware's read of the clock chip to <ClockTime>.
ReadTimeVector = $E1008C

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

;; The address of the heartbeat's first task, or 0.
HeartBeatTasks = $E100D8

;; The count of vertical blankings that <HeartBeatInterrupt> has handled, a long.
TickCounter = $E100DC

;; The slot of the mouse's firmware, or <NO_MOUSE>.
MouseSlot = $E100E0

;; The Event Manager's journal: a flag word and a jump to the driver.
JournalFlag = $E100E1

;; Inherit: <Apple2gsFunctions:SerialInterrupts>
SerialInterrupts = $E10104

;; What the interrupt handler kept of the program at a BRK.
BreakVariables = $E10108

.if ROM_VERSION = 3
;; Inherit: <Apple2gsMonitor:ProgramSpeed>
ProgramSpeed = $E10138
.else
;; Inherit: <Apple2gsMonitor:ProgramSpeed>
ProgramSpeed = $E10137
.endif

;; The heartbeat task that jumps to <KeyboardTask>.
KeyboardHeartBeat = $E1014C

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

;; The low limits of an absolute device: X's, then Y's, 16 bits each.
AbsoluteLowLimits = $E11DD0

;; The high limits of an absolute device: X's, then Y's.
AbsoluteHighLimits = $E11DD4

;; The year that the clock chip's count starts with.
CLOCK_YEAR = 1904

;; The days from a Sunday to the day that the clock's count starts with, a Friday.
CLOCK_WEEKDAY = 5

;; The seconds of an hour.
SECONDS_OF_HOUR = 60 * 60

;; The seconds of a day.
SECONDS_OF_DAY = 24 * SECONDS_OF_HOUR

;; The days of four years.
DAYS_OF_FOUR_YEARS = 4 * 365 + 1

;; The days of a month, about 30.6, times 128.
MONTH_DAYS_SCALED = 3919

;; What <ReadTimeHex> adds to 128 times the day so that each month gets its days.
MONTH_ROUNDING = 71

;; What <WriteTimeHex> adds to 128 times the days before a month.
MONTH_ROUNDING_BACK = 52

;; The place in <MonthLengths> of a leap year's February.
LEAP_FEBRUARY = 12

;; "AM" with the characters' high bits set.
MORNING_TEXT = $CDC1

;; "PM" with the characters' high bits set.
AFTERNOON_TEXT = $CDD0

;; Two spaces with the characters' high bits set, for the 24-hour clock.
SPACES_TEXT = $A0A0

;; The signature of a heartbeat task, and in ROM 03 of an element of a queue.
HEARTBEAT_SIGNATURE = $A55A

;; The place of the count of ticks in a heartbeat task, a word.
HEARTBEAT_COUNT = 4

;; The place of <HEARTBEAT_SIGNATURE> in a heartbeat task.
HEARTBEAT_SIGNATURE_PLACE = 6

;; The place of a heartbeat task's code.
HEARTBEAT_CODE = 8

.if ROM_VERSION = 0
;; The count of the addresses in <FirmwareAddresses>.
FIRMWARE_ADDRESS_COUNT = 14
.else
;; The count of the addresses in <FirmwareAddresses>.
FIRMWARE_ADDRESS_COUNT = 15
.endif

; The mouse firmware, whose X is the slot here.

;; The low byte of the mouse's X position, at the slot's place from here.
MouseX = $0478

;; The low byte of the mouse's Y position.
MouseY = $04F8

;; The high byte of the mouse's X position.
MouseXHigh = $0578

;; The high byte of the mouse's Y position.
MouseYHigh = $05F8

;; The mouse's status.
MouseStatus = $0778

;; The mouse's mode.
MouseMode = $07F8

;; Inherit: <Apple2gsFunctions:ClampLow>
ClampLow = $0478

;; Inherit: <Apple2gsFunctions:ClampLowHigh>
ClampLowHigh = $0578

;; Inherit: <Apple2gsFunctions:ClampHigh>
ClampHigh = $04F8

;; Inherit: <Apple2gsFunctions:ClampHighHigh>
ClampHighHigh = $05F8

;; What <ClampLow> has for the first byte of a mouse card's limits. The others count down from it.
FIRST_CLAMP = $4E

;; The bits of the mouse's mode that <SetMouse> takes.
MOUSE_MODES = %00001111

;; The value of <MouseSlot> without a mouse.
NO_MOUSE = %10000000

;; The place in a slot's page of the two bytes that say that it has mouse firmware.
MOUSE_ID_PLACE = $0B

;; The two bytes there: the Pascal entries' signature, and the kind of the device, a mouse.
MOUSE_ID = $2001

;; Slot 0's address of the table that has the offsets of the mouse firmware's routines, in the order of
;; `CallMouse`'s entries: SETMOUSE, SERVEMOUSE, READMOUSE, CLEARMOUSE, POSMOUSE, CLAMPMOUSE, HOMEMOUSE and INITMOUSE,
;; and then one for the limits.
MOUSE_ROUTINES = SLOT_ROM_START + $12

; The IDs.

;; The bytes of an ID.
ID_SIZE = 2

;; The bits of an ID's type.
ID_TYPE = $F000

;; The bits of an ID that a program uses as it likes.
ID_AUXILIARY = $0F00

;; The bits of an ID's number.
ID_NUMBER = $00FF

; The registers and their bits.

;; The keyboard: bit 7 set for a new key, and its code in the others.
Keyboard = $C000

;; Shows the slots' own firmware.
InternalCxRomOff = $C006

;; Shows the built-in firmware in place of the slots'.
InternalCxRomOn = $C007

;; Bit 7: whether <InternalCxRomOn> was the last.
InternalCxRomState = $C015

;; Bit 7: whether slot 3 has its card's firmware.
Slot3RomState = $C017

;; The bit of <Slot3RomState>.
SLOT_3_CARD = %10000000

;; Inherit: <Apple2gsFunctions:VgcInterrupts>
VgcInterrupts = $C023

;; Inherit: <Apple2gsMonitor:KeyboardMouseStatus>
KeyboardMouseStatus = $C027

;; Inherit: <Apple2gsMonitor:SlotRomSelect>
SlotRomSelect = $C02D

;; Inherit: <Apple2gsMonitor:SpeedRegister>
SpeedRegister = $C036

;; Inherit: <Apple2gsMonitor:SPEED_FAST>
SPEED_FAST = %10000000

;; Inherit: <Apple2gsMonitor:MegaInterruptEnable>
MegaInterruptEnable = $C041

;; Inherit: <Apple2gsFunctions:MegaInterruptsOff>
MegaInterruptsOff = $C047

;; The bit of <MegaInterruptEnable> for vertical blanking.
MEGA_VERTICAL_BLANK = %00001000

;; The bit of <MegaInterruptEnable> for the quarter-second timer.
MEGA_QUARTER_SECOND = %00010000

;; The bit of <VgcInterrupts> that turns the external interrupt on.
VGC_EXTERNAL_ENABLE = %00000001

;; The bit of <VgcInterrupts> that turns the scan line interrupt on.
VGC_SCAN_LINE_ENABLE = %00000010

;; The bit of <VgcInterrupts> that turns the interrupt of the clock's second on.
VGC_SECOND_ENABLE = %00000100

;; The bit of <KeyboardMouseStatus> that turns the interrupt of the Apple Desktop Bus's data on.
ADB_DATA_INTERRUPT = %00010000

;; The bit of <KeyboardInterrupts>, and of the result of <GetIRQEnable>.
KEYBOARD_INTERRUPTS_ON = %10000000

;; The bit of the result of <GetIRQEnable> for vertical blanking.
STATUS_VERTICAL_BLANK = %01000000

;; The count of the routines in <InterruptSwitches>.
INTERRUPT_SWITCH_COUNT = 16

; The Monitor.

;; Inherit: <Apple2gsFunctions:EmulationStack>
EmulationStack = $010100

;; The Monitor's way from native to emulation mode, `EmulationReturn`, whose rts goes to the routine.
EMULATION_RETURN = $F8B5

;; The Monitor's way back, `NativeReturn`, whose rtl goes to the caller.
NATIVE_RETURN = $F8D4

;; The Monitor's routine that rings the bell.
RING_BELL = $FBDD

;; The bits of the processor's status that <FWEntry> gives: negative, overflow, interrupts off, zero and carry.
PROGRAM_FLAGS = %11000111

; The packets of <PackBytes>.

;; The bits of a packet's first byte for its kind.
PACKET_KINDS = %11000000

;; The kind for 1 to 64 bytes as they are.
PACKET_BYTES = %00000000

;; The kind for a byte that repeats 3, 5, 6 or 7 times.
PACKET_REPEATED = %01000000

;; The kind for four bytes that repeat 1 to 64 times.
PACKET_FOURS = %10000000

;; The kind for a byte that repeats 4 to 256 times, in fours.
PACKET_REPEATED_FOURS = %11000000

;; How many counts there are.
PACKET_COUNTS = 64

;; The bytes of the longest packet that <PackBytes> writes at once.
LONGEST_PACKET = 5

; QuickDraw II's vectors, a `jml` each, that it copies to bank $E0 at the start of the machine from <VectorImage>. A
; program, or a patch of the ROM's code, may replace each of them.

;; The vector of the routine that draws one line of a shape, for the mode and the kind of clipping.
DrawSlabVector = QuickDrawVectors + $000

;; The vector of <StdText>.
StdTextVector = QuickDrawVectors + $004

;; The vector of <StdLine>.
StdLineVector = QuickDrawVectors + $008

;; The vector of <StdRect>.
StdRectVector = QuickDrawVectors + $00C

;; The vector of <StdRRect>.
StdRRectVector = QuickDrawVectors + $010

;; The vector of <StdOval>.
StdOvalVector = QuickDrawVectors + $014

;; The vector of `StdArc`. ROM 00 has <StdRect> there.
StdArcVector = QuickDrawVectors + $018

;; The vector of <StdPoly>.
StdPolyVector = QuickDrawVectors + $01C

;; The vector of <StdRgn>.
StdRgnVector = QuickDrawVectors + $020

;; The vector of <StdPixels>.
StdPixelsVector = QuickDrawVectors + $024

;; The vector of the call StdComment, which only gives an error in the ROM: <IgnoreCall>.
StdCommentVector = QuickDrawVectors + $028

;; The vector of <StdTxMeas>.
StdTxMeasVector = QuickDrawVectors + $02C

;; The vector of <StdTxBnds>.
StdTxBndsVector = QuickDrawVectors + $030

;; The vector of the call StdGetPic, which only gives an error in the ROM: <IgnoreCall>.
StdGetPicVector = QuickDrawVectors + $034

;; The vector of the call StdPutPic, which only gives an error in the ROM: <IgnoreCall>.
StdPutPicVector = QuickDrawVectors + $038

;; The vector of <CopyPortHead>.
CopyPortHeadVector = QuickDrawVectors + $03C

;; The vector of <ReadPattern>.
ReadPatternVector = QuickDrawVectors + $040

;; The vector of <PreparePenPattern>.
PreparePenPatternVector = QuickDrawVectors + $044

;; The vector of <PrepareBackPattern>.
PrepareBackPatternVector = QuickDrawVectors + $048

;; The vector of <CopyPenPattern>.
CopyPenPatternVector = QuickDrawVectors + $04C

;; The vector of <CopyBackPattern>.
CopyBackPatternVector = QuickDrawVectors + $050

;; The vector of <ShiftPattern>.
ShiftPatternVector = QuickDrawVectors + $054

;; The vector of <PreparePenMask>.
PreparePenMaskVector = QuickDrawVectors + $058

;; The vector of <CopyPenMask>.
CopyPenMaskVector = QuickDrawVectors + $05C

;; The vector of <ExpandPenMask>.
ExpandPenMaskVector = QuickDrawVectors + $060

;; The vector of <ShiftPenMask>.
ShiftPenMaskVector = QuickDrawVectors + $064

;; The vector of <RotateBits>.
RotateBitsVector = QuickDrawVectors + $068

;; The vector of <PreparePen>.
PreparePenVector = QuickDrawVectors + $06C

;; The vector of <FindEdges>.
FindEdgesVector = QuickDrawVectors + $070

;; The vector of <FillBox>.
FillBoxVector = QuickDrawVectors + $074

;; The vector of <FillBox> for a shape. ROM 00 and ROM 01 have the same routine in both, and ROM 03 has
;; <FillBox::Visible> here.
FillShapeVector = QuickDrawVectors + $078

;; The vector of <FindPixelBytes>.
FindPixelBytesVector = QuickDrawVectors + $07C

;; The vector of <ShiftWord>.
ShiftWordVector = QuickDrawVectors + $080

;; The vector of <ShiftWordBy>.
ShiftWordByVector = QuickDrawVectors + $084

;; The vector of <ShiftCarry>.
ShiftCarryVector = QuickDrawVectors + $088

;; The vector of <ShiftCarryBy>.
ShiftCarryByVector = QuickDrawVectors + $08C

;; The vector of <ClipShape>.
ClipShapeVector = QuickDrawVectors + $090

;; The vector of <ClipDrawBounds>.
ClipDrawBoundsVector = QuickDrawVectors + $094

;; The vector of <ShieldCursor>.
ShieldCursorVector = QuickDrawVectors + $098

;; The vector of <UnshieldCursor>.
UnshieldCursorVector = QuickDrawVectors + $09C

;; The vector of <LockPortRegions>.
LockPortRegionsVector = QuickDrawVectors + $0A0

;; The vector of <PlaceScans>.
PlaceScansVector = QuickDrawVectors + $0A4

;; The vector of <UnlockAllRegions::PortRegions>, or in ROM 03 of `UnlockClippingRegions`.
UnlockClippingRegionsVector = QuickDrawVectors + $0A8

;; The vector of <UnlockAllRegions::ClipRegion>.
UnlockClipRegionVector = QuickDrawVectors + $0AC

;; The vector of <UnlockAllRegions::PortRegions>.
UnlockPortRegionsVector = QuickDrawVectors + $0B0

;; The vector of <UnlockAllRegions>.
UnlockAllRegionsVector = QuickDrawVectors + $0B4

.if ROM_VERSION = 0
;; The vector of <UnlockMasks>.
UnlockMasksVector = QuickDrawVectors + $0B8
.else
;; The vector of <FontGlobalsSize>.
FontGlobalsSizeVector = QuickDrawVectors + $0B8
.endif

;; The vector of <StartScan>.
StartScanVector = QuickDrawVectors + $0BC

;; The vector of <StartTwoScans>.
StartTwoScansVector = QuickDrawVectors + $0C0

;; The vector of <StartThreeScans>.
StartThreeScansVector = QuickDrawVectors + $0C4

;; The vector of <NextScan>.
NextScanVector = QuickDrawVectors + $0C8

;; The vector of <NextTwoScans>.
NextTwoScansVector = QuickDrawVectors + $0CC

;; The vector of <NextThreeScans>.
NextThreeScansVector = QuickDrawVectors + $0D0

;; The vector of <StartRegionScan>.
StartRegionScanVector = QuickDrawVectors + $0D4

;; The vector of <NextRegionLine>.
NextRegionLineVector = QuickDrawVectors + $0D8

;; The vector of <ExpandMask>.
ExpandMaskVector = QuickDrawVectors + $0DC

;; The vector of <ExpandTwoMasks>.
ExpandTwoMasksVector = QuickDrawVectors + $0E0

;; The vector of <ExpandThreeMasks>.
ExpandThreeMasksVector = QuickDrawVectors + $0E4

;; The vector of <ChooseSlab>.
ChooseSlabVector = QuickDrawVectors + $0E8

;; The vector of <ChoosePixelSlab>.
ChoosePixelSlabVector = QuickDrawVectors + $0EC

;; The vector of <ChooseTextSlab>.
ChooseTextSlabVector = QuickDrawVectors + $0F0

;; The vector of <DrawTextBuffer>.
DrawTextBufferVector = QuickDrawVectors + $0F4

;; The vector of <ShapeHook>.
ShapeHookVector = QuickDrawVectors + $0F8

;; The vector of <AddToPolygon>.
AddToPolygonVector = QuickDrawVectors + $0FC

;; The vector of <OpenPicture>.
OpenPictureVector = QuickDrawVectors + $100

;; The vector of <PicComment>.
PicCommentVector = QuickDrawVectors + $104

;; The vector of <ClosePicture>.
ClosePictureVector = QuickDrawVectors + $108

;; The vector of <DrawPicture>.
DrawPictureVector = QuickDrawVectors + $10C

;; The vector of <KillPicture>.
KillPictureVector = QuickDrawVectors + $110

;; The vector of <ReadVersion>.
ReadVersionVector = QuickDrawVectors + $114

;; The vector of <FrameRegion>.
FrameRegionVector = QuickDrawVectors + $118

;; The vector of the routine that draws a region for <PaintRgn>.
PaintRegionVector = QuickDrawVectors + $11C

;; The vector of the routine that draws a region for <EraseRgn>.
EraseRegionVector = QuickDrawVectors + $120

;; The vector of the routine that draws a region for <InvertRgn>.
InvertRegionVector = QuickDrawVectors + $124

;; The vector of the routine that draws a region for <FillRgn>.
FillRegionVector = QuickDrawVectors + $128

;; The vector of <FrameRectangle>.
FrameRectangleVector = QuickDrawVectors + $12C

;; The vector of the routine that draws a rectangle for <PaintRect>.
PaintRectangleVector = QuickDrawVectors + $130

;; The vector of the routine that draws a rectangle for <EraseRect>.
EraseRectangleVector = QuickDrawVectors + $134

;; The vector of the routine that draws a rectangle for <InvertRect>.
InvertRectangleVector = QuickDrawVectors + $138

;; The vector of the routine that draws a rectangle for <FillRect>.
FillRectangleVector = QuickDrawVectors + $13C

;; The vector of <DrawOneCharacter>.
DrawOneCharacterVector = QuickDrawVectors + $140

;; The vector of <DrawCharacters>.
DrawCharactersVector = QuickDrawVectors + $144

;; The vector of <OneCharacterBounds>.
OneCharacterBoundsVector = QuickDrawVectors + $148

;; The vector of <CharactersBounds>.
CharactersBoundsVector = QuickDrawVectors + $14C

;; The vector of <FindCharacter>.
FindCharacterVector = QuickDrawVectors + $150

;; The vector of <NextCharacter>.
NextCharacterVector = QuickDrawVectors + $154

;; The vector of <ClipText>.
ClipTextVector = QuickDrawVectors + $158

;; The vector of <ClipTextBuffer>.
ClipTextBufferVector = QuickDrawVectors + $15C

;; The vector of <PlaceTextBuffer>.
PlaceTextBufferVector = QuickDrawVectors + $160

;; The vector of <ReadFont>.
ReadFontVector = QuickDrawVectors + $164

;; The vector of <StartTextBuffer>.
StartTextBufferVector = QuickDrawVectors + $168

;; The vector of <NewTextBuffer>.
NewTextBufferVector = QuickDrawVectors + $16C

;; The vector of <ClearTextBuffer>.
ClearTextBufferVector = QuickDrawVectors + $170

;; The vector of <AddCharacter>.
AddCharacterVector = QuickDrawVectors + $174

;; The vector of <SkipCharacters>.
SkipCharactersVector = QuickDrawVectors + $178

;; The vector of <ClearUsedText>.
ClearUsedTextVector = QuickDrawVectors + $17C

;; The vector of <AddLineToRegion>.
AddLineToRegionVector = QuickDrawVectors + $180

;; The vector of <AddRegionToRegion>.
AddRegionToRegionVector = QuickDrawVectors + $184

;; The vector of <AddRectToRegion>.
AddRectToRegionVector = QuickDrawVectors + $188

;; The vector of <DropPairs>.
DropPairsVector = QuickDrawVectors + $18C

;; The vector of <SortPoints>.
SortPointsVector = QuickDrawVectors + $190

;; The vector of <PointsToRegion>.
PointsToRegionVector = QuickDrawVectors + $194

;; The vector of <CombineRegions>.
CombineRegionsVector = QuickDrawVectors + $198

;; The vector of <AddOvalToRegion>.
AddOvalToRegionVector = QuickDrawVectors + $19C

;; The vector of <StepOval>.
StepOvalVector = QuickDrawVectors + $1A0

;; The vector of <StartOval>.
StartOvalVector = QuickDrawVectors + $1A4

;; The vector of <SizeTextBuffer>.
SizeTextBufferVector = QuickDrawVectors + $1A8

;; The vector of <SetTextBuffer>.
SetTextBufferVector = QuickDrawVectors + $1AC

;; The vector of <StyleText>.
StyleTextVector = QuickDrawVectors + $1B0

;; The vector of <StyleBounds>.
StyleBoundsVector = QuickDrawVectors + $1B4

;; The vector of <EmboldenText>.
EmboldenTextVector = QuickDrawVectors + $1B8

;; The vector of <UnderlineText>.
UnderlineTextVector = QuickDrawVectors + $1BC

.if ROM_VERSION != 0
;; The vector of <DrawArcShape>.
DrawArcShapeVector = QuickDrawVectors + $1C0

;; The vector of <FillArcShape>.
FillArcShapeVector = QuickDrawVectors + $1C4

;; The vector of <FindMapSizes>.
FindMapSizesVector = QuickDrawVectors + $1C8

;; The vector of <PutCursor>.
PutCursorVector = QuickDrawVectors + $1CC

;; The vector of <TakeCursorAway>.
TakeCursorAwayVector = QuickDrawVectors + $1D0

;; The vector of <SlopeToAngle>.
SlopeToAngleVector = QuickDrawVectors + $1D4

;; The vector of <AngleToSlope>.
AngleToSlopeVector = QuickDrawVectors + $1D8

;; The vector of <CopyPixels>.
CopyPixelsVector = QuickDrawVectors + $1DC

;; The vector of <ClipPixels>.
ClipPixelsVector = QuickDrawVectors + $1E0

;; The vector of <JoinRectangles>.
JoinRectanglesVector = QuickDrawVectors + $1E4

;; The vector of <CharacterEntry>.
CharacterEntryVector = QuickDrawVectors + $1E8

;; The vector of <StyleWidth>.
StyleWidthVector = QuickDrawVectors + $1EC

;; The vector of <AddExtraWidth>.
AddExtraWidthVector = QuickDrawVectors + $1F0

;; The vector of <FindTextReach>.
FindTextReachVector = QuickDrawVectors + $1F4

;; The vector of <ReadFontInfo>.
ReadFontInfoVector = QuickDrawVectors + $1F8
.endif

;; The program's handler of the interrupt that <QDStartUp> takes for the cursor, a long.
KeptCursorVector = QuickDrawVectors + $1FC

; QuickDraw II.

;; QuickDraw II's number, for <SetWAP>.
QUICKDRAW = 4

.if ROM_VERSION = 3
;; The version of QuickDraw II: 3.0.
QUICKDRAW_VERSION = $0300
.elseif ROM_VERSION = 0
;; The version of QuickDraw II: 1.0.
QUICKDRAW_VERSION = $0100
.else
;; The version of QuickDraw II: 2.0.
QUICKDRAW_VERSION = $0200
.endif

;; The offset of the second page of QuickDraw II's work area.
QUICKDRAW_PAGE_1 = $0100

;; The offset of the third page of QuickDraw II's work area.
QUICKDRAW_PAGE_2 = $0200

;; The offset of the inner oval of a frame in QuickDraw II's work area.
INNER_OVAL = $0232

.if ROM_VERSION = 0
;; The error of QuickDraw II's functions before <QDStartUp>.
ERROR_QUICKDRAW_NOT_STARTED = $0403

;; The address of QuickDraw II's work area, or 0. Nothing in the ROM reads it.
QuickDrawWorkArea = $E01FFA
.endif

;; The error for a second start of QuickDraw II.
ERROR_QUICKDRAW_STARTED = $0401

;; The error for screen memory that a program has.
ERROR_SCREEN_RESERVED = $0410

;; The error for a source and an image with other sizes of pixels.
ERROR_PIXELS_DIFFER = $0420

.if ROM_VERSION = 3
;; A region is open.
ERROR_REGION_OPEN = $0430
.else
;; What <OpenRgn> gives when a region is open: the guide's error $0430 is not what the code has.
ERROR_REGION_OPEN = $4031
.endif

;; The error of a region that would be larger than 64 KB.
ERROR_REGION_FULL = $0433

;; The error of <OpenPoly> when a polygon is open.
ERROR_POLYGON_OPEN = $0440

;; The error of <ClosePoly> without an open polygon.
ERROR_NO_POLYGON = $0441

;; The error of a polygon with too many points.
ERROR_POLYGON_TOO_BIG = $0442

;; The error for a color table's number over 15.
ERROR_BAD_TABLE = $0450

;; The error for a color's number over 15.
ERROR_BAD_COLOR = $0451

;; The error for a line over 199.
ERROR_BAD_SCAN_LINE = $0452

;; The image of the super high-resolution screen.
Screen = $E12000

;; The scan line control bytes of the screen, one for each line.
ScreenControlBytes = $E19D00

;; The sixteen color tables of the screen.
ColorTables = $E19E00

;; The bank of the super high-resolution screen.
SCREEN_BANK = $E1

;; The bytes of the screen: its image, its control bytes and its color tables.
SCREEN_SIZE = $8000

;; The bytes of the screen's image.
SCREEN_IMAGE_SIZE = $7D00

;; The lines of the screen.
SCREEN_LINES = 200

;; The bytes of a line of the screen.
SCREEN_ROW_BYTES = 160

;; The bytes of a color table.
COLOR_TABLE_SIZE = 32

;; The bit of a scan line control byte that asks for an interrupt on the line.
CONTROL_INTERRUPT = %01000000

;; The bit of a scan line control byte for 640 pixels.
CONTROL_640 = %10000000

.if ROM_VERSION != 1
;; The table of the addresses of the screen's lines.
SuperHiResLines = FIRMWARE_BANK + ScreenLines
.else
;; The addresses of the screen's lines in bank $E1, a word each, in bank $FF.
;; Inherit: <Apple2gsFunctions:SuperHiResLines>
SuperHiResLines = $FFBD74
.endif

;; <VgcInterruptClear>: writing 0 to bit 5 ends the scan line's interrupt.
VgcInterruptClear = $C032

;; The value for <VgcInterruptClear> that ends the scan line's interrupt.
CLEAR_SCAN_LINE = %11011111

;; The vector's number for the scan line's interrupt of the cursor.
VECTOR_SCAN_LINE = 10

;; The vector's number for the update of the cursor, which <QDBootInit> sets to <MoveCursorAtInterrupt>.
VECTOR_CURSOR = 24

;; The parameter of <IntSource> that turns the scan line's interrupts on.
SOURCE_SCAN_LINE_ON = 12

;; The parameter of <IntSource> that turns the scan line's interrupts off.
SOURCE_SCAN_LINE_OFF = 13

.if ROM_VERSION = 0
;; Locked, and at the address that the call gives.
ATTRIBUTE_SCREEN = $8002
.else
;; Locked, fixed, and at the address that the call gives.
ATTRIBUTE_SCREEN = $C002
.endif

;; The bytes of a port.
PORT_SIZE = $AA

;; The place of the mode of a port's image.
PORT_SCB = 0

;; The place of the address of a port's image, a long.
PORT_IMAGE = 2

;; The place of the bytes from one line to the next.
PORT_ROW_BYTES = 6

;; The place of the rectangle of the image in the port's coordinates.
PORT_BOUNDS = 8

;; The place of the port's rectangle.
PORT_RECTANGLE = $10

;; The place of the handle of the clipping region.
PORT_CLIP_REGION = $18

;; The place of the handle of the visible region.
PORT_VISIBLE_REGION = $1C

;; The place of the background's pattern, 32 bytes.
PORT_BACK_PATTERN = $20

;; The place of the pen's place, a point.
PORT_PEN_PLACE = $40

;; The place of the pen's size: the height, then the width.
PORT_PEN_SIZE = $44

;; The place of the pen's mode.
PORT_PEN_MODE = $48

;; The place of the pen's pattern, 32 bytes.
PORT_PEN_PATTERN = $4A

;; The place of the pen's mask, 8 bytes.
PORT_PEN_MASK = $6A

;; The place of the pen's level: 0 or more draws.
PORT_PEN_HIDDEN = $72

;; The place of the handle of the font.
PORT_FONT = $74

;; The place of the font's ID, a long.
PORT_FONT_ID = $78

;; The place of the font flags.
PORT_FONT_FLAGS = $7C

;; The place of the size of the text.
PORT_TEXT_SIZE = $7E

;; The place of the style of the text.
PORT_TEXT_FACE = $80

;; The place of the mode of the text.
PORT_TEXT_MODE = $82

;; The place of the extra width of a space, a fixed-point number.
PORT_SPACE_EXTRA = $84

;; The place of the extra width of a character, a fixed-point number.
PORT_CHARACTER_EXTRA = $88

;; The place of the color of the text.
PORT_TEXT_COLOR = $8C

;; The place of the background color of the text.
PORT_TEXT_BACK = $8E

;; The place of the handle of the open picture.
PORT_PICTURE = $90

;; The place of the handle of the open region's points.
PORT_REGION = $94

;; The place of the handle of the open polygon.
PORT_POLYGON = $98

;; The place of the address of the program's own standard procedures.
PORT_PROCEDURES = $9C

;; The place of the rotation of arcs.
PORT_ARC_ROTATION = $A0

;; The place of the program's long.
PORT_USER = $A2

;; The place of the system's long.
PORT_SYSTEM = $A6

;; The place of the top of a region's, or a polygon's, rectangle. Its size is before it.
REGION_TOP = 2

;; The place of the left edge of a region's rectangle.
REGION_LEFT = 4

;; The place of the line below a region.
REGION_BOTTOM = 6

;; The place of the column right of a region.
REGION_RIGHT = 8

;; The place of a region's lines. Each has its number, the columns where the region changes from the line above,
;; and <REGION_END>. A second <REGION_END> ends the region.
REGION_LINES = 10

;; The size of a region that is a rectangle, and has no lines.
REGION_RECTANGLE_SIZE = 10

;; The word after a region's line, and after its last line.
REGION_END = $3FFF

;; The size of a polygon without points: its size and its rectangle.
POLYGON_HEAD_SIZE = 10

;; The count of points for the region of a polygon that is too large, in pairs. The count is in the first coordinate
;; while the polygon is open.
POLYGON_MOST = $1FF8

;; The smallest coordinate that QuickDraw II has.
LOWEST_COORDINATE = $C001

;; The greatest coordinate that QuickDraw II has.
HIGHEST_COORDINATE = $3FFF

;; The verb for a frame.
VERB_FRAME = 0

;; The verb for the pen's pattern.
VERB_PAINT = 1

;; The verb for the background's pattern.
VERB_ERASE = 2

;; The verb that turns the pixels over.
VERB_INVERT = 3

;; The verb for the caller's pattern.
VERB_FILL = 4

;; The kinds of shapes, from the line on: bit 7 is 1 for shapes with the third region, bit 6 for ovals, arcs,
;; rounded rectangles and polygons.
SHAPE_LINE = $20

;; A rectangle.
SHAPE_RECTANGLE = $30

;; A rounded rectangle.
SHAPE_ROUND_RECTANGLE = $40

;; An oval.
SHAPE_OVAL = $50

;; An arc.
SHAPE_ARC = $60

;; A polygon.
SHAPE_POLYGON = $70

;; A region.
SHAPE_REGION = $80

;; The transfer of pixels.
SHAPE_PIXELS = $90

;; The mode that copies the pattern.
MODE_COPY = 0

;; The mode of exclusive or.
MODE_EXCLUSIVE_OR = 2

;; The bit of a mode that turns the pattern over.
MODE_INVERTED = $8000

;; Text from one character.
TEXT_CHARACTER = 0

;; Text with a count of characters.
TEXT_COUNTED = 1

;; Text that a zero byte ends.
TEXT_ZERO_ENDED = 2

;; The flag in <PORT_FONT_FLAGS> that gives each character the width of the widest one.
FONT_FLAG_FIXED_WIDTH = 1

;; The flag in <PORT_FONT_FLAGS> that gives each character the width of the digit 0.
FONT_FLAG_DIGIT_WIDTH = 2

;; The font flag for the text's colors as a whole word, not a pixel's color.
FONT_FLAG_WORD_COLORS = 4

;; The style of bold text.
STYLE_BOLD = 1

;; The style of underlined text.
STYLE_UNDERLINE = 4

;; The place of the offset to the Macintosh's part in a font's record, in words.
FONT_HEAD_SIZE = 0

;; The place of the font's family.
FONT_FAMILY = 2

;; The place of the font's style.
FONT_STYLE = 4

;; The place of the font's size.
FONT_SIZE = 6

;; The place of the version of the record.
FONT_VERSION = 8

;; The place of the most pixels that a character may reach, from version $0101 on.
FONT_REACH = 10

;; The version of a font's record from which on it has <FONT_REACH>.
FONT_VERSION_WITH_REACH = $0101

;; The place of the first character in the font's second part.
FONT_FIRST = 2

;; The place of the last character.
FONT_LAST = 4

;; The place of the width of the widest character.
FONT_WIDEST = 6

;; The place of the reach to the left.
FONT_KERN = 8

;; The place of the width of the font's rectangle.
FONT_BOX_WIDTH = 12

;; The place of the height of the font's rectangle.
FONT_BOX_HEIGHT = 14

;; The place of the offset of the font's widths, in words from here.
FONT_WIDTHS = 16

;; The place of the lines above the base line.
FONT_ASCENT = 18

;; The place of the lines below the base line.
FONT_DESCENT = 20

;; The place of the lines between two lines of text.
FONT_LEADING = 22

;; The place of the words of a line of the font's image.
FONT_ROW_WORDS = 24

;; The place of the font's image.
FONT_IMAGE = 26

.if ROM_VERSION = 3
;; What each region's scan has in the memory of the masks, after the masks: 32 bytes.
SCAN_SIZE = 32
.else
;; What each region's scan has in the memory of the masks, after the masks: 26 bytes.
SCAN_SIZE = 26
.endif

;; The place of the kind of a scan: 0 for a region with lines, negative for a rectangle. Bit 0 is 1 while a
;; rectangle's mask has its bits.
SCAN_KIND = 0

;; The place of the address of a scan's region, or of the offset of the first word of a rectangle's mask.
SCAN_REGION = 2

;; The place of the bits of the first word of a rectangle's mask.
SCAN_FIRST_BITS = 4

;; The place of the address of the next line in a region, or of the offset of the last word of a rectangle's mask.
SCAN_PLACE = 6

;; The place of the bits of the last word of a rectangle's mask.
SCAN_LAST_BITS = 8

;; The place of the address of a scan's mask.
SCAN_MASK = 10

;; The place of the line that a scan's mask is for, or the top of the rectangle.
SCAN_LINE = 16

;; The place of the line where the mask changes, or of the line below the rectangle.
SCAN_NEXT_LINE = 18

;; The place of the left edge of the part of a line that a scan looks at.
SCAN_LEFT = 20

;; The place of the column right of that part.
SCAN_RIGHT = 22

;; The place of the left edge of the image.
SCAN_BOUNDS_LEFT = 24

;; The place of the bytes in use in a list of points, the open region's or a polygon's. The list has its size before.
POINTS_USED = 2

;; The place of the first point in a list of points.
POINTS_FIRST = 4

;; The place of the lines of spans in the memory of <CombineRegions>, after the lines of two rectangles.
SPANS = $24

;; The bytes for a line of spans.
SPAN_SIZE = $0800

;; The operation of <SectRgn>, an offset in <RegionOperations>.
REGION_SECT = 0

;; The operation of <DiffRgn>.
REGION_DIFF = 2

;; The operation of <UnionRgn>.
REGION_UNION = 4

;; The operation of <XorRgn>.
REGION_XOR = 6

;; The operation of <InsetRgn>.
REGION_INSET = 8

; What ovals, rounded rectangles and arcs have of their own.

;; Not 0 for an arc that is not all of its oval.
HasAngles = $AE

;; Not 0 when the pen leaves a hole in the frame.
HasHole = $B0

;; 0 when the whole upper, or lower, half belongs to the arc.
MayBeEmpty = $B2

;; The line of the oval's center.
MiddleLine = $B4

.if ROM_VERSION = 0
;; The angle of the arc, in degrees.
ArcAngle = $AE
.else
;; The angle of the arc, in degrees.
ArcAngle = $D2
.endif

.if ROM_VERSION = 0
;; The angle where the arc starts, in degrees from the top, clockwise.
StartAngle = $B0
.else
;; The angle where the arc starts, in degrees from the top, clockwise.
StartAngle = $D4
.endif

;; The line where the round corners of the top end.
LastRoundTop = $D6

;; The line where the round corners of the bottom start.
FirstRoundBottom = $D8

;; The side of <StartEdge> that has the arc: negative for its right.
StartSide = $DA

;; The side of <EndEdge> that has the arc: negative for its left.
EndSide = $DC

;; The columns for a line of the arc's first edge, a fixed-point number.
StartSlope = $DE

;; The columns for a line of the arc's second edge, a fixed-point number.
EndSlope = $E2

;; The column of the arc's first edge on this line, a fixed-point number.
StartEdge = $E6

;; The column of the arc's second edge on this line, a fixed-point number.
EndEdge = $EA

;; The left end of the arc on this line, without its edges. Before that: whether the shape is a frame, and the top of
;; the hole.
SpanStart = $EE

;; The column right of the arc on this line. Before that: the angle where the arc ends, and the line below the hole.
SpanEnd = $F0

;; The left end of the hole on this line. Before that: the left edge of the hole, and the column of the oval's
;; center.
HoleStart = $F2

;; The column right of the hole on this line.
HoleEnd = $F4

;; The left end of the oval on this line.
OvalLeft = $F6

;; The column right of the oval on this line.
OvalRight = $F8

; CombineRegions, which works on spans: lines of columns where a region starts and ends in turn.

;; The next column of the first line of spans.
ColumnA = $78

;; The next column of the second line.
ColumnB = $7A

;; Whether the columns so far are inside the first line's region, or outside for a union. Not 0 keeps the second
;; line's columns.
InsideA = $7C

;; The same for the second line, but outside for a difference.
InsideB = $7E

;; The column where the last span ends.
LastEnd = $80

;; The columns that <InsetRgn> takes from both sides.
InsetBy = $B8

;; The operation on the regions, <REGION_SECT> to <REGION_INSET>.
RegionOperation = $BA

;; The offset of the next point in the list of points.
PointPlace = $C6

;; The offset where the list needs more memory.
PointLimit = $C8

;; The next line where the first region changes.
NextLineA = $CA

;; The next line where the second region changes.
NextLineB = $CC

;; The line at work.
ThisLine = $CE

;; The address of the lines of the first region.
LinesA = $D0

;; The offset of the next word of the first region's lines.
PlaceA = $D4

;; The address of the lines of the second region.
LinesB = $D6

;; The offset of the next word of the second region's lines.
PlaceB = $DA

;; The handle of the memory for the spans.
SpansHandle = $DC

;; The address of the memory for the spans.
Spans = $E0

;; The offset of the spans of the first region on this line.
SpansA = $E4

;; The offset of the spans of the second region.
SpansB = $E6

;; The offset of the spans of the result on the line before.
SpansResult = $E8

;; The offset of the line of spans that is written.
SpansFree = $EA

;; The offset of the spans that change in the result.
SpansChanged = $EC

;; The address of the first line of spans that is read.
Source = $EE

;; The offset of the next column of the first line.
SourcePlace = $F2

;; The offset of the next column of the second line, in <Spans>.
SecondPlace = $F4

;; The offset of the next column that is written, in <Spans>.
TargetPlace = $F6

; The cursor's part of QuickDraw II's work area. Its routines have the area's second page as their direct page.

;; Negative when the cursor moves at a scan line's interrupt.
CursorInterrupts = $52

;; Not 0 while a move waits for the scan line's interrupt.
LineWaiting = $54

;; The line of the cursor's hot spot.
PointerLine = $56

;; The column of the cursor's hot spot.
PointerColumn = $58

;; The line for the next interrupt.
NewLine = $5A

;; The column for the next interrupt.
NewColumn = $5C

;; The lines of the cursor.
CursorHeight = $5E

;; The words of a line of the cursor.
CursorWords = $60

;; The top of the cursor on the screen.
CursorTop = $62

;; The left edge of the cursor on the screen.
CursorLeft = $64

;; The line below the cursor.
CursorBottom = $66

;; The column right of the cursor.
CursorRight = $68

;; The mode of the screen for the cursor.
CursorScb = $6A

;; The address of the cursor's record.
CursorRecord = $6C

;; The addresses of the image and of the mask for each place of a pixel in a word, eight pairs.
CursorImages = $70

;; The handle of the cursor's memory.
CursorHandle = $B0

;; The address of the memory: the screen's pixels under the cursor, and then the images and masks.
CursorData = $B4

;; The bytes of an image or a mask.
CursorSize = $B8

;; The address of the line of the image.
ImageLine = $BA

;; The address of the line of the mask.
MaskLine = $BE

;; The line of the hot spot in the cursor.
HotLine = $C2

;; The column of the hot spot in the cursor.
HotColumn = $C4

;; The address of the line of the pixels under the cursor.
SavedLine = $C6

;; The address of the line in the screen's bank.
ScreenLine = $CA

;; The cursor's level: negative hides it.
CursorLevel = $CC

;; Negative while the cursor is hidden until it moves.
CursorObscured = $CE

;; The offset of the cursor's first word in a line.
CursorFirst = $D0

;; The offset of a word of the screen.
ScreenIndex = $D2

;; The offset of a word of the cursor.
CursorIndex = $D4

;; The line of the screen.
ScreenRow = $D6

;; The bits that a word leaves for the next one.
NextCarry = $D8

;; The bits that the word before has left.
Carry = $DA

;; The address of the line that is shifted.
ShiftSource = $DC

;; The address of the shifted line.
ShiftTarget = $E0

;; The word that is shifted.
ShiftWordBits = $E4

;; The words of the line that are left, less one.
CursorWordsLeft = $E8

;; The lines that are left, less one.
CursorLinesLeft = $EA

;; Twice the bits to shift.
ShiftBits = $EC

;; Bit 15 while something is drawn to the screen, bit 14 when the cursor is off for that, and bit 13 when the cursor
;; moved.
ShieldState = $EE

;; The top of the part that the drawing and the cursor share.
SharedTop = $F0

;; The left edge of that part.
SharedLeft = $F2

;; The line below that part.
SharedBottom = $F4

;; The column right of that part.
SharedRight = $F6

;; The top of the cursor's box.
BoxTop = $F8

;; The left edge of the box, on a word's boundary.
BoxLeft = $FA

;; The line below the box.
BoxBottom = $FC

;; The column right of the box.
BoxRight = $FE

; The Event Manager's direct page.

;; A record for the events that <StillDown> and <WaitMouseUp> look for, and a point.
ScratchEvent = $00

;; The address of the caller's event record.
EventRecord = $10

;; The address of the data for the journal's driver.
JournalData = $14

;; The offset of an entry in the queue.
QueueEntry = $1A

;; The address of a record, or of a point.
EventPlace = $1C

;; The flags of an activate event.
ActivateFlags = $20

;; The events that <PostEvent> takes, a bit each.
EventMask = $22

;; The handle of the queue.
QueueHandle = $24

;; The address of the queue.
Queue = $28

;; The count of the queue's entries.
QueueCount = $2C

;; The offset of the oldest entry, or 0.
FirstEntry = $2E

;; The offset of the newest entry, or 0.
LastEntry = $30

;; Not 0 while only the mouse events of <WantedButton> count.
OneButton = $32

;; The button that <StillDown> and <WaitMouseUp> have as their parameter.
WantedButton = $34

;; Not 0 when a switch event is waiting.
SwitchPending = $36

;; Not 0 when the Window Manager uses the Event Manager.
HaveWindows = $38

;; Not 0 for <GetNextEvent>, and 0 for <EventAvail>.
TakeEvent = $3A

;; Not 0 for <GetOSEvent>, and 0 for <OSEventAvail>.
TakeEntry = $3C

;; Not 0 when there is a mouse.
HaveMouse = $3E

;; Not 0 when <MouseTask> reads the mouse, because it has no interrupts here.
MousePolled = $40

;; The program's handler of the mouse's interrupt.
OldMouseHandler = $42

;; The program's handler of the keyboard's interrupt.
OldKeyboardHandler = $46

;; The program's handler of Control-Apple-Escape.
OldDeskHandler = $4A

;; The program's handler of the keyboard buffer's flush.
OldFlushHandler = $4E

;; The program's handler of vertical blanking.
OldBlankHandler = $52

;; The Control Panel's setting for the keyboard's buffer.
KeyboardBuffered = $56

;; Whether the keyboard's interrupt was on.
KeyboardWasOn = $58

;; Whether the interrupt of vertical blanking was on.
BlankWasOn = $5A

;; The mouse's mode.
OldMouseMode = $5C

;; The processor's status, twice.
OldStatus = $5E

;; The program's ID.
EventOwner = $60

;; Not 0 when the caller's record keeps what it has if there is no event.
KeepRecord = $62

;; Not 0 when a window waits for its activate event. The Window Manager sets this and the rest.
ActivatePending = $80

;; Not 0 when a window waits for its deactivate event.
DeactivatePending = $82

;; The window to activate.
ActiveWindow = $84

;; The window to deactivate.
InactiveWindow = $88

;; The word of that window with its kind in bit 15.
InactiveKind = $8C

; What <StdLine> has of its own.

;; The line where the line starts, the smaller one.
StartTop = $AE

;; The column where it starts.
StartLeft = $B0

;; The line where it ends.
EndTop = $B2

;; The column where it ends.
EndLeft = $B4

;; The columns for a line of the image, a fixed-point number.
LineSlope = $D2

;; The left edge of the pen's track on this line, a fixed-point number.
SpanLeft = $D6

;; The right edge of the pen's track on this line, a fixed-point number.
SpanRight = $DA

;; Half of <LineSlope>.
HalfSlope = $DE

;; <LineSlope> for the lines of the pen's height.
PenSlope = $E2

; MapPt, MapRect, MapRgn and MapPoly.

.if ROM_VERSION = 0
;; The height of the rectangle that is mapped to.
ToHeight = $FE

;; Its width.
ToWidth = $0100

;; Half of the height of the first rectangle, to round.
HalfHeight = $0102

;; Half of its width.
HalfWidth = $0104
.else
;; The height of the rectangle that is mapped to.
ToHeight = $00

;; Its width.
ToWidth = $02

;; Half of the height of the first rectangle, to round.
HalfHeight = $04

;; Half of its width.
HalfWidth = $06
.endif

;; The top of the rectangle that is mapped from.
FromTop = $DA

;; Its left edge.
FromLeft = $DC

;; The line below it.
FromBottom = $DE

;; The column right of it.
FromRight = $E0

;; The top of the rectangle that is mapped to.
ToTop = $E2

;; Its left edge.
ToLeft = $E4

;; The line below it.
ToBottom = $E6

;; The column right of it.
ToRight = $E8

;; The offset after the last point.
PointsEnd = $EA

;; The offset of the point.
PointAt = $EC

;; The offset of the next point.
PointAfter = $EE

;; The line of the point.
MapLine = $F0

;; The column of the point.
MapColumn = $F2

;; Not 0 for a distance that is negative.
MapNegative = $F4

;; 0 when both rectangles have the same height.
HeightChange = $F6

;; 0 when both have the same width.
WidthChange = $F8

;; The height of the first rectangle.
FromHeight = $FA

;; Its width.
FromWidth = $FC

; What the copying of pixels has of its own. The port's rectangle is where the pixels go.

;; A word of the mask of the image.
MaskBits = $A6

;; What the image keeps of a word.
KeptBits = $A8

;; The offset of the first word in a line of the source.
FirstSource = $AA

;; The offset of the last word in a line of the source.
LastSource = $AC

;; The bytes from the first word to the last word of the source.
SourceSpan = $AE

;; The offset of the source's word.
SourceIndex = $B0

;; The address of the line in the source's image.
SourceLine = $B2

;; The offset of the first word in a line of the image.
FirstTarget = $B6

;; The offset of the last word in a line of the image.
LastTarget = $B8

;; The bytes from the first word to the last word of the image.
TargetSpan = $BA

;; The offset of the image's word.
TargetIndex = $BC

;; The address of the line in the image.
TargetLine = $BE

;; The bits that the source's word before leaves for this word.
CarriedBits = $C2

;; The bits that this word leaves for the next one.
NextCarriedBits = $C4

;; A word of the source.
SourceBits = $C6

;; Negative when the lines are copied from the last to the first, because the source and the image overlap.
Upward = $C8

;; Negative when the words of a line are copied from the last to the first.
Backward = $CA

;; The mode of the source's image.
SourceScb = $CC

;; The address of the source's image.
SourceImage = $CE

;; The bytes from one line of the source to the next.
SourceRowBytes = $D2

;; The top of the source's image, in its coordinates.
SourceBoundsTop = $D4

;; The left edge of the source's image.
SourceBoundsLeft = $D6

;; The line below the source's image.
SourceBoundsBottom = $D8

;; The column right of the source's image.
SourceBoundsRight = $DA

;; The top of the rectangle that is copied.
SourceTop = $DC

;; The left edge of the rectangle that is copied.
SourceLeft = $DE

;; The line below the rectangle that is copied.
SourceBottom = $E0

;; The column right of the rectangle that is copied.
SourceRight = $E2

;; The mode of the copy.
TransferMode = $E4

;; Negative to clip to the port's rectangle too, if the image is the port's.
ClipToPort = $E6

; The making of regions from lists of points.

;; The handle of a list of points: the open region's, or one that a call makes.
PointsHandle = $BC

;; The address of the list of points.
Points = $C0

;; How many points there are.
PointCount = $C4

; QuickDraw II's direct page: what all of it uses. Every call copies the start of the current port here, up to its
; rectangle.

;; The top of the part of the shape that is drawn, in the port's coordinates.
DrawTop = $00

;; The left edge of that part.
DrawLeft = $02

;; The line below that part.
DrawBottom = $04

;; The column right of that part.
DrawRight = $06

;; The mode of the machine's screen that <QDStartUp> or <SetMasterSCB> set, a scan line control byte.
MasterScb = $08

;; The program's ID, for the memory that QuickDraw II takes.
QuickDrawOwner = $0A

;; The mode of the port's image: bit 7 is 1 for 640 pixels a line, 2 bits each.
PortScb = $0C

;; The address of the port's image.
PortImage = $0E

;; The bytes from one line of the image to the next.
PortRowBytes = $12

;; The top of the image, in the port's coordinates.
BoundsTop = $14

;; The left edge of the image, in the port's coordinates.
BoundsLeft = $16

;; The line below the image.
BoundsBottom = $18

;; The column right of the image.
BoundsRight = $1A

;; The top of the port's rectangle.
PortTop = $1C

;; The left edge of the port's rectangle.
PortLeft = $1E

;; The line below the port's rectangle.
PortBottom = $20

;; The column right of the port's rectangle.
PortRight = $22

;; The address of the current port.
Port = $24

;; The bytes of the widest image, which gives the size of the masks.
MaximumWidth = $28

;; An address, or two words, of the routine at work.
Work = $2A

;; Another address, or two words.
Work2 = $2E

;; What to do with a shape: <VERB_FRAME> to <VERB_FILL>. For text, what the characters come from.
Verb = $38

;; The kind of shape, <SHAPE_LINE> to <SHAPE_PIXELS>.
Shape = $3A

;; The handle of the memory for the masks and the scans of the regions.
MaskHandle = $3C

;; The line that is drawn.
LineNumber = $40

;; The shift of the pixels, or of a pattern.
PixelShift = $42

;; The handle of the text buffer.
TextBufferHandle = $44

;; The words of a line of the text buffer.
TextBufferWords = $48

;; The lines of the text buffer.
TextBufferLines = $4A

;; The address of the mask of one line of the image: bits that are 1 may change.
PixelMask = $4C

;; The handle of the first region: the port's clipping region, or a region that a call works on.
RegionA = $50

;; The address of the first region.
RegionAData = $54

;; The address of the first region's scan.
ScanA = $58

;; The address of the first region's mask, a bit for each pixel of a line.
MaskA = $5C

;; The handle of the second region: the port's visible region, or the other region of a call.
RegionB = $60

;; The address of the second region.
RegionBData = $64

;; The address of the second region's scan.
ScanB = $68

;; The address of the second region's mask.
MaskB = $6C

;; The handle of the third region: a shape, or the mask that a program gives for its pixels.
RegionC = $70

;; The address of the third region.
RegionCData = $74

;; The address of the third region's scan.
ScanC = $78

;; The address of the third region's mask.
MaskC = $7C

;; The address of the region of the scan at work.
ScanRegion = $80

;; The address of the scan at work.
Scan = $84

;; The address of the mask of the scan at work.
ScanMask = $88

;; The address of the next word of the region of the scan at work.
ScanPlace = $8C

;; The left edge of the part of the line that the scan looks at.
ScanLeft = $90

;; The column right of that part.
ScanRight = $92

;; The left edge of the image, for the scan.
ScanBoundsLeft = $94

;; The bits of the first word of a span.
ScanFirstBits = $96

;; The bits of the last word of a span.
ScanLastBits = $98

;; The offset of the first word of a span.
ScanFirst = $9A

;; The offset of the last word of a span.
ScanLast = $9C

;; How many of the regions have another mask than in the line before.
ScansChanged = $9E

;; The bits of the first word of a line that belong to the shape.
FirstBits = $A0

;; The bits of the last word of a line that belong to the shape.
LastBits = $A2

;; How many of the regions are not rectangles. For 0, the clip is a rectangle and there is no mask.
RegionsClip = $A4

;; The top of the shape, or a corner of it.
ShapeTop = $A6

;; The left edge of the shape.
ShapeLeft = $A8

;; The line below the shape.
ShapeBottom = $AA

;; The column right of the shape.
ShapeRight = $AC

;; The top of the frame, or the point where a line starts.
OuterTop = $AE

;; The left edge of the frame, or the column where a line starts.
OuterLeft = $B0

;; The line below the frame, or the point where a line ends.
OuterBottom = $B2

;; The column right of the frame, or the column where a line ends.
OuterRight = $B4

;; The mode of the pen.
DrawingMode = $B6

;; The lines of the pen.
PenHeight = $B8

;; The pixels of the pen across.
PenWidth = $BA

;; The address of the line in the image.
LinePlace = $BC

;; A word on its way to the image.
NewBits = $C0

;; What the image keeps of a word.
OldBits = $C2

;; The offset of the first word of a line that changes.
FirstByte = $C4

;; The offset of the last word of a line that changes.
LastByte = $C6

;; The bits of an offset that pick the pattern's word: 2 for 320 pixels a line, whose patterns have two words a line,
;; and 0 for 640.
PatternStep = $C8

;; The pattern's two words for the line.
LinePattern = $CA

;; The pen mask's two words for the line.
LineMask = $CE

; What text has of its own.

;; The address of the font's record, the part that the IIgs adds.
FontHead = $70

;; The address of the font's part that the Macintosh has too.
FontData = $74

;; The address of the font's image.
FontBits = $78

;; The address of the table of places in the font's image, less what the first character's offset adds.
FontPlaces = $7C

;; The address of the table of offsets and widths.
FontWidths = $80

;; The lines above the base line.
FontAscent = $84

;; The bytes of a line of the font's image.
FontRowBytes = $86

;; The first character of the font.
FirstCharacter = $88

;; The last character of the font.
LastCharacter = $8A

;; How far a character may reach to the left of its place, 0 or negative.
FontKern = $8C

;; The offset of the missing character in the font's tables.
MissingIndex = $8E

;; The place of the next character: a bit of the text buffer, or a column of the port.
TextPlace = $90

;; The place of the first character.
TextStart = $92

;; The fraction of a pixel that the characters' widths have added up to.
WidthFraction = $94

;; The place where the text leaves the clip.
TextLimit = $96

;; The place of a character's image.
CharacterPlace = $98

;; A word of a character's image.
CharacterBits = $9A

;; The offset of the first word of a character's image.
CharacterFirst = $9C

;; The most pixels that a character may reach.
CharacterReach = $9E

;; The column of the port at the text buffer's left edge, less the edge's place.
BufferLeft = $A0

;; The line of the port above the text buffer's first line.
BufferTop = $A2

;; The bits of the first word of a character's image.
CharacterFirstBits = $A4

;; The bits of the last word of a character's image.
CharacterLastBits = $A6

;; The left edge of the clip, with room for a character that reaches into it.
ClipLeft = $A8

;; The right edge of the clip, with room for a character that reaches into it.
ClipRight = $AA

;; The column of the pen.
PenLeft = $AC

;; The address of the text buffer.
BufferData = $AE

;; The address of a line of the text buffer.
BufferLine = $B2

;; The address of a line of a character's image.
CharacterLine = $B6

;; The offset of the text buffer's first word that is drawn.
BufferFirst = $BA

;; The offset of the image's word where it goes.
ImageFirst = $BC

;; The background's color, for a whole word.
BackColor = $BE

;; A word for the image.
TextBits = $C0

;; What the image keeps of a word.
TextKeptBits = $C2

;; The bytes of a line of the text buffer.
BufferRowBytes = $C4

;; The words of a line that are drawn, less one.
BufferWords = $C6

;; The lines that are left.
LinesLeft = $C8

;; The lines of the font.
FontHeight = $CA

;; The words of the line that are left.
WordsLeft = $CC

;; The leftmost place that a character's image has.
InkLeft = $CE

;; The rightmost place that a character's image has.
InkRight = $D0

;; The address of the caller's record, or the address of a line, or a size.
Result = $D2

;; The character.
Character = $D6

;; The characters that are left.
TextLength = $D8

;; The address of the text.
OutputText = $DA

;; The width of the text.
MeasuredWidth = $DE

;; The width of the widest character.
FontWidest = $E0

;; The lines below the base line.
FontDescent = $E2

;; The lines between two lines of text.
FontLeading = $E4

;; The styles that the text has and the font does not, a bit each.
Style = $E6

;; Not 0 to find the bounds of the styled text without a change of its image.
BoundsOnly = $E8

;; The bytes from the first word to the last word of a line.
RowSpan = $EA

;; The port's extra width of a space, a fixed-point number.
SpaceExtra = $EC

;; The port's extra width of a character, a fixed-point number.
CharacterExtra = $F0

;; 1 for bold text, whose characters are a pixel wider.
BoldExtra = $F4

;; The port's font flags.
FontFlags = $F6

;; The width of the character 0, for numbers with one width.
DigitWidth = $F8

;; The lines of a new text buffer.
NewBufferLines = $50

;; The width of a new text buffer, in pixels.
NewBufferWidth = $52

;; The words of a line of a new text buffer.
NewBufferWords = $54

;; Not 0 for a text buffer whose size a program sets with <ForceBufDims>, or the widest character that
;; `InflateTextBuffer` has room for.
NewBufferForced = $56

; An oval, as <StartOval> has it: the outer one at $200 and the inner one of a frame at <INNER_OVAL>.

;; The place of the top of the oval's rectangle.
OVAL_TOP = 0

;; The place of the left edge.
OVAL_LEFT = 2

;; The place of the line below.
OVAL_BOTTOM = 4

;; The place of the column right of the rectangle.
OVAL_RIGHT = 6

;; The place of the height of the round corners together, the rectangle's height for an oval.
OVAL_HEIGHT = 8

;; The place of the width of the round corners together.
OVAL_WIDTH = 10

;; The place of the column right of the oval on the line, a fixed-point number.
OVAL_LINE_RIGHT = 12

;; The place of the left end of the oval on the line, a fixed-point number.
OVAL_LINE_LEFT = 16

;; The place of what <OVAL_SQUARE> is compared with on the line.
OVAL_TARGET = 20

;; The place of the square of the width that the oval has, scaled, a number with 32 bits of fraction.
OVAL_SQUARE = 24

;; The place of what a step of the width by a pixel adds to the square.
OVAL_STEP = 32

;; The place of what each step adds to <OVAL_STEP>.
OVAL_STEP_CHANGE = 40

;; The place of twice the line's distance from the center, which starts negative.
OVAL_LINE = 48

; QuickDraw II's second and third page.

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

; The Toolbox's calls that this code makes.

;; The number of the Toolbox's call <TLBootInit>.
TOOL_TL_BOOT_INIT = $0101

;; The number of the Toolbox's call <SetWAP>.
TOOL_SET_WAP = $0D01

;; The number of the Toolbox's call MMBootInit.
TOOL_MM_BOOT_INIT = $0102

;; The number of the Toolbox's call MMReset.
TOOL_MM_RESET = $0502

;; The number of the Toolbox's call NewHandle.
TOOL_NEW_HANDLE = $0902

;; The number of the Toolbox's call DisposeHandle.
TOOL_DISPOSE_HANDLE = $1002

;; The number of the Toolbox's call GetHandleSize.
TOOL_GET_HANDLE_SIZE = $1802

;; The number of the Toolbox's call SetHandleSize.
TOOL_SET_HANDLE_SIZE = $1902

;; The number of the Toolbox's call FindHandle.
TOOL_FIND_HANDLE = $1A02

;; The number of the Toolbox's call HLock.
TOOL_H_LOCK = $2002

;; The number of the Toolbox's call HUnlock.
TOOL_H_UNLOCK = $2202

;; The number of the Toolbox's call BlockMove.
TOOL_BLOCK_MOVE = $2B02

;; The number of the Toolbox's call <ReadBParam>.
TOOL_READ_B_PARAM = $0C03

;; The number of the Toolbox's call <SetVector>.
TOOL_SET_VECTOR = $1003

;; The number of the Toolbox's call <GetVector>.
TOOL_GET_VECTOR = $1103

;; The number of the Toolbox's call <SetHeartBeat>.
TOOL_SET_HEART_BEAT = $1203

;; The number of the Toolbox's call <DelHeartBeat>.
TOOL_DEL_HEART_BEAT = $1303

;; The number of the Toolbox's call <SysFailMgr>.
TOOL_SYS_FAIL_MGR = $1503

;; The number of the Toolbox's call <ReadMouse>.
TOOL_READ_MOUSE = $1703

;; The number of the Toolbox's call <InitMouse>.
TOOL_INIT_MOUSE = $1803

;; The number of the Toolbox's call <SetMouse>.
TOOL_SET_MOUSE = $1903

;; The number of the Toolbox's call <HomeMouse>.
TOOL_HOME_MOUSE = $1A03

;; The number of the Toolbox's call <ClampMouse>.
TOOL_CLAMP_MOUSE = $1C03

;; The number of the Toolbox's call <GetMouseClamp>.
TOOL_GET_MOUSE_CLAMP = $1D03

;; The number of the Toolbox's call <PosMouse>.
TOOL_POS_MOUSE = $1E03

;; The number of the Toolbox's call <ServeMouse>.
TOOL_SERVE_MOUSE = $1F03

;; The number of the Toolbox's call <GetNewID>.
TOOL_GET_NEW_ID = $2003

;; The number of the Toolbox's call <IntSource>.
TOOL_INT_SOURCE = $2303

;; The number of the Toolbox's call <FWEntry>.
TOOL_FW_ENTRY = $2403

;; The number of the Toolbox's call <GetIRQEnable>.
TOOL_GET_IRQ_ENABLE = $2903

;; The number of the Toolbox's call <SetAbsClamp>.
TOOL_SET_ABS_CLAMP = $2A03

;; The number of the Toolbox's call <QDShutDown>.
TOOL_QD_SHUT_DOWN = $0304

;; The number of the Toolbox's call <GrafOn>.
TOOL_GRAF_ON = $0A04

;; The number of the Toolbox's call <InitColorTable>.
TOOL_INIT_COLOR_TABLE = $0D04

;; The number of the Toolbox's call <SetAllSCBs>.
TOOL_SET_ALL_SCBS = $1404

;; The number of the Toolbox's call <ClearScreen>.
TOOL_CLEAR_SCREEN = $1504

;; The number of the Toolbox's call <OpenPort>.
TOOL_OPEN_PORT = $1804

;; The number of the Toolbox's call <ClosePort>.
TOOL_CLOSE_PORT = $1A04

;; The number of the Toolbox's call <HidePen>.
TOOL_HIDE_PEN = $2704

;; The number of the Toolbox's call <ShowPen>.
TOOL_SHOW_PEN = $2804

;; The number of the Toolbox's call <MoveTo>.
TOOL_MOVE_TO = $3A04

;; The number of the Toolbox's call <LineTo>.
TOOL_LINE_TO = $3C04

;; The number of the Toolbox's call <NewRgn>.
TOOL_NEW_RGN = $6704

;; The number of the Toolbox's call <DisposeRgn>.
TOOL_DISPOSE_RGN = $6804

;; The number of the Toolbox's call <CopyRgn>.
TOOL_COPY_RGN = $6904

;; The number of the Toolbox's call <SetEmptyRgn>.
TOOL_SET_EMPTY_RGN = $6A04

;; The number of the Toolbox's call <RectRgn>.
TOOL_RECT_RGN = $6C04

;; The number of the Toolbox's call <OpenRgn>.
TOOL_OPEN_RGN = $6D04

;; The number of the Toolbox's call <CloseRgn>.
TOOL_CLOSE_RGN = $6E04

;; The number of the Toolbox's call <OffsetRgn>.
TOOL_OFFSET_RGN = $6F04

;; The number of the Toolbox's call <InsetRgn>.
TOOL_INSET_RGN = $7004

;; The number of the Toolbox's call <SectRgn>.
TOOL_SECT_RGN = $7104

;; The number of the Toolbox's call <DiffRgn>.
TOOL_DIFF_RGN = $7304

;; The number of the Toolbox's call <EqualRgn>.
TOOL_EQUAL_RGN = $7704

;; The number of the Toolbox's call <EraseRgn>.
TOOL_ERASE_RGN = $7B04

;; The number of the Toolbox's call <GlobalToLocal>.
TOOL_GLOBAL_TO_LOCAL = $8504

;; The number of the Toolbox's call <SetCursor>.
TOOL_SET_CURSOR = $8E04

;; The number of the Toolbox's call <HideCursor>.
TOOL_HIDE_CURSOR = $9004

;; The number of the Toolbox's call <ShowCursor>.
TOOL_SHOW_CURSOR = $9104

;; The number of the Toolbox's call <SetDAStrPtr>.
TOOL_SET_DA_STR_PTR = $1305

;; The number of the Toolbox's call <GetNextEvent>.
TOOL_GET_NEXT_EVENT = $0A06

;; The number of the Toolbox's call <PostEvent>.
TOOL_POST_EVENT = $1406

;; The number of the Toolbox's call <FlushEvents>.
TOOL_FLUSH_EVENTS = $1506

;; The number of the Toolbox's call <Apple2gsFunctions:SchAddTask>.
TOOL_SCH_ADD_TASK = $0907

;; The number of the Toolbox's call SendInfo.
TOOL_SEND_INFO = $0909

;; The number of the Toolbox's call <Multiply>.
TOOL_MULTIPLY = $090B

;; The number of the Toolbox's call <UDivide>.
TOOL_U_DIVIDE = $0B0B

;; The number of the Toolbox's call <LongMul>.
TOOL_LONG_MUL = $0C0B

;; The number of the Toolbox's call <LongDivide>.
TOOL_LONG_DIVIDE = $0D0B

;; The number of the Toolbox's call <FixRatio>.
TOOL_FIX_RATIO = $0E0B

;; The number of the Toolbox's call <FixMul>.
TOOL_FIX_MUL = $0F0B

;; The number of the Toolbox's call `FracMul`, which ROM 00 does not have.
TOOL_FRAC_MUL = $100B

;; The number of the Toolbox's call `FracDiv`, which ROM 00 does not have.
TOOL_FRAC_DIV = $120B

;; The number of the Toolbox's call <SetInGlobals>.
TOOL_SET_IN_GLOBALS = $090C

;; The number of the Toolbox's call <SetOutGlobals>.
TOOL_SET_OUT_GLOBALS = $0A0C

;; The number of the Toolbox's call <GetInGlobals>.
TOOL_GET_IN_GLOBALS = $0C0C

;; The number of the Toolbox's call <GetOutGlobals>.
TOOL_GET_OUT_GLOBALS = $0D0C

;; The number of the Toolbox's call <SetInputDevice>.
TOOL_SET_INPUT_DEVICE = $0F0C

;; The number of the Toolbox's call <SetOutputDevice>.
TOOL_SET_OUTPUT_DEVICE = $100C

;; The number of the Toolbox's call <GetInputDevice>.
TOOL_GET_INPUT_DEVICE = $120C

;; The number of the Toolbox's call <GetOutputDevice>.
TOOL_GET_OUTPUT_DEVICE = $130C

;; The number of the Toolbox's call <InitTextDev>.
TOOL_INIT_TEXT_DEV = $150C

;; The number of the Toolbox's call <WriteChar>.
TOOL_WRITE_CHAR = $180C

;; The number of the Toolbox's call <WriteLine>.
TOOL_WRITE_LINE = $1A0C

;; The number of the Toolbox's call <WriteCString>.
TOOL_WRITE_C_STRING = $200C

;; The number of the Toolbox's call <CheckUpdate>.
TOOL_CHECK_UPDATE = $0A0E

; What only ROM 03 has.

.if ROM_VERSION = 3
;; The number of the Toolbox's call InitialLoad.
TOOL_INITIAL_LOAD = $0911

;; The high word of the size of a memory of 256 KB.
MEMORY_BANKS_4 = 4

;; The error of the Tool Locator for a tool set with a lower version than the program asks for.
ERROR_OLD_TOOL_SET = $0110

;; The number of the Toolbox's call FFStopSound.
TOOL_FF_STOP_SOUND = $0F08

;; The number of the Toolbox's call Restart.
TOOL_RESTART = $0A11

;; The number of the Toolbox's call UserShutDown.
TOOL_USER_SHUT_DOWN = $1211

;; The Memory Manager's error for not enough memory.
ERROR_NO_MEMORY = $0201

;; The flag for the System Loader's shutdown that has it keep a program that can start again.
KEEP_RESTARTABLE = $4000

;; The operating system that runs: 1 for GS/OS, and 0 for ProDOS 8.
SystemKind = $E100BC

;; The number of the Toolbox's call <SetTSPtr>.
TOOL_SET_TS_PTR = $0A01

;; The bytes of the path of a tool set's file, with its length.
TOOL_PATH_SIZE = 23

;; The number of the Toolbox's call <Int2Dec>.
TOOL_INT2_DEC = $260B

;; The number of the Toolbox's call FreeMem.
TOOL_FREE_MEM = $1B02

;; The number of the Toolbox's call SoundToolStatus.
TOOL_SOUND_TOOL_STATUS = $0608

;; The flag for the System Loader that keeps a tool set out of the special memory.
LOAD_NO_SPECIAL = $8000

;; A vector in RAM for three routines of the Control and Window Managers, so that a patch can take them. X has which:
;; 0 for the Control Manager's <SendMessage>, and 2 and 4 for two of the Window Manager's. The ROM has it go to a
;; table in bank $FE with where each goes on.
ToolPatchVector = $E101BC

;; The word for <Apple2gsSound:StartGenerator> for the credits: the generator 0 in the high byte, and the mode for
;; free-form sound in the low byte.
CREDITS_GENERATOR = 1

;; The address of the tool pointer table that <TLShutDown> goes back to in ROM 03, which <SetDefaultTPT> makes. It is
;; 0 until the first one is made.
DefaultTools = $E10188

;; The high word of the free memory that a tool set may have special memory without.
MEMORY_BANKS_3 = 3

;; The number of the Toolbox's call TotalMem.
TOOL_TOTAL_MEM = $1D02

;; The version function of each tool set, in a function's number.
FUNCTION_VERSION = $0400

;; The number of the Toolbox's call FFStartSound.
TOOL_FF_START_SOUND = $0E08

;; The System Loader, a tool set that isn't loaded, and that the reset leaves alone.
LOADER_TOOLS = 17

;; The lowest volume for the credits' sound.
SOUND_VOLUME_8 = 8

;; The number of the Toolbox's call SoundStartUp.
TOOL_SOUND_START_UP = $0208

;; The type of the user ID of a tool set that is loaded, whose number is in the low byte.
TOOL_SET_USER_ID = $4000

;; The direct page of the Sound Tools for the credits.
SOUND_PAGE = $2000

;; The function pointer table of the Window Manager, tool set 14.
WindowFunctions = $FD0000

;; The function pointer table of the Menu Manager, tool set 15.
MenuFunctions = $FD554A

;; The function pointer table of the Control Manager, tool set 16.
ControlFunctions = $FD9020

;; The function pointer table of LineEdit, tool set 20.
LineEditFunctions = $FC4765

;; The function pointer table of the Dialog Manager, tool set 21.
DialogFunctions = $FC6656

;; The function pointer table of the Scrap Manager, tool set 22.
ScrapFunctions = $FC9382

;; The function pointer table of the Font Manager, tool set 27.
FontFunctions = $FC9E1E

;; The function pointer table of the List Manager, tool set 28.
ListFunctions = $FCE701

;; The function pointer table of QuickDraw II, tool set 4.
QuickDrawFunctions = $FCFAEB

;; The function pointer table of SANE, tool set 10, for the rest of the Toolbox: Apple2gsSane.asm has the table itself.
SaneFunctions = $FC1AE7

;; The bit of <SystemState> with which a program may replace the function pointer tables of the Tool Locator and of the
;; Desk Manager.
TOOL_PATCHES_ALLOWED = %0000000000000100

;; Inherit: <Apple2gsScheduler:SystemState>
SystemState = $E100BE

;; The Tool Locator, tool set 1.
LOCATOR_TOOLS = 1

;; The Memory Manager, tool set 2.
MEMORY_MANAGER_TOOLS = 2

;; The Desk Manager, tool set 5.
DESK_MANAGER_TOOLS = 5

;; The number of the Toolbox's call <TLShutDown>.
TOOL_TL_SHUT_DOWN = $0301

;; The number of the Toolbox's call <SetDefaultTPT>.
TOOL_SET_DEFAULT_TPT = $1601

;; The place of the fast font's handle in its message.
MESSAGE_FONT = 8

;; The number of the Toolbox's call <Apple2gsToolLocator:MessageCenter>.
TOOL_MESSAGE_CENTER = $1501

;; Reads from a file.
SYSTEM_READ = $0012

;; Closes a file.
SYSTEM_CLOSE = $0014

;; The number of the Toolbox's call SetPurge.
TOOL_SET_PURGE = $2402

;; The operating system's call for the size of a file.
SYSTEM_GET_EOF = $0019

;; The operating system's entry for calls whose parameters are on the stack: the pointer to the parameter block and
;; the call's number.
SystemStackEntry = $E100B0

;; The action of <MessageCenter> that gives a message.
MESSAGE_GET = 2

;; The number of the Toolbox's call <CheckHandle>.
TOOL_CHECK_HANDLE = $1E02

;; The place of a message's data in its block.
MESSAGE_DATA = 6

;; The bytes of the message about the fast font.
FAST_FONT_MESSAGE_SIZE = 12

;; The user ID of the memory for the fast font.
FAST_FONT_OWNER = $4404

;; The first word of the data in the message about the fast font.
FAST_FONT_SIGNATURE = $A5E7

;; The action of <MessageCenter> that keeps a message.
MESSAGE_ADD = 1

;; The place in the fast font of the address of <SystemFontPointer>, for the text that it can't draw.
FONT_IN_ROM = 10

;; The type of the message about the fast font.
MESSAGE_FAST_FONT = 35

;; Opens a file.
SYSTEM_OPEN = $0010

;; What QuickDraw II of ROM 03 knows of the current port, bit by bit, so that a call need not find it out again. Only
;; <PORT_FAST> stays when a call sets another port or changes this one as a whole.
PortKnown = $02EC

;; The handle of the fast font, or 0.
FastFontHandle = $02F0

;; The handle of the memory for the making of regions, which may be purged.
RegionWorkHandle = $02F4

;; The bit of <PortKnown> for a program that changes ports only through calls. The others count only with it, but
;; <FillPlainBox> looks at <PORT_PATTERN_PLAIN> alone.
PORT_FAST = %1000000000000000

;; The bit of <PortKnown> for the background's pattern in <PatternWork>.
PORT_BACK_READY = %0100000000000000

;; The bit of <PortKnown> for the pen's pattern in <PatternWork>.
PORT_PEN_READY = %0010000000000000

;; The bit of <PortKnown> for a pattern in <PatternWork> with the same words everywhere.
PORT_PATTERN_PLAIN = %0000100000000000

;; The bit of <PortKnown> for the pen's mask in <MaskWork>.
PORT_MASK_READY = %0000010000000000

;; The bit of <PortKnown> for the start of the port at <PortScb>.
PORT_HEAD_READY = %0000000000100000

;; The bit of <PortKnown> for a port without procedures of its own.
PORT_PLAIN_PROCEDURES = %0000000000010000

;; The bit of <PortKnown> for <ShapeHookVector>, which no tool set has replaced.
PORT_NO_SHAPE_HOOK = %0000000000000010

;; The bit of <PortKnown> for a pen that isn't hidden.
PORT_PEN_SHOWN = %0000000000000001

;; The bits of <PortKnown> for the patterns.
PORT_PATTERN_BITS = %0111100000000000

;; The bits of <PortKnown> for all but the patterns, the mask and <PORT_FAST>.
PORT_STATE_BITS = %0000000000111111

;; The bit of the mode for <QDStartUp> with which QuickDraw II draws in bank $01, and the hardware copies it to the
;; screen.
USE_SHADOWING = %1000000000000000

;; The bit of the mode for <QDStartUp> for <PORT_FAST>.
FAST_PORT_AWARE = %0100000000000000

;; The bank of the memory that the hardware copies to the screen's.
SHADOWED_BANK = $01

;; The bit of <ShadowRegister> that turns the copying to the super high-resolution screen off.
SHADOW_NO_SUPER_HI_RES = %00001000

;; The register for what the hardware copies from banks $00 and $01 to the slow memory.
ShadowRegister = $E0C035

;; The size of the memory for the making of regions.
REGION_WORK_SIZE = $2828

;; The attribute of a block that may be purged first.
ATTRIBUTE_PURGE_FIRST = %0000001100000000

;; The attribute of a block that can't be moved.
ATTRIBUTE_FIXED = %0100000000000000

;; The bytes of <QDStartUp>'s work area.
QUICKDRAW_WORK_SIZE = $0300

;; The bit of a port's <PORT_ARC_ROTATION> for patterns of 16 pixels a line in 640 mode.
WIDE_PATTERNS = %1000000000000000

;; The size of a port's start, up to its rectangle.
PORT_HEAD_SIZE = $18

;; The bit of <PortKnown> for <UseInversion>'s pattern in <PatternWork>.
PORT_INVERSION_READY = %0001000000000000

;; The words that <FlipWords> and <FillWords> can draw in one go: a line of the screen.
UNROLLED_WORDS = 80

;; The mode that draws only the black of a text's pixels: foreCopy.
MODE_FORE_COPY = 4

;; The most pixels of a fast font's character.
FAST_FONT_WIDEST = 12

;; The place in a fast font of the lines above the base line, a word.
FAST_FONT_ASCENT = 0

;; The place in a fast font of the lines below the base line, a word.
FAST_FONT_DESCENT = 2

;; The place in a fast font of the widest character's width, a word.
FAST_FONT_WIDEST_PLACE = 4

;; The place in a fast font of the bytes of an image's line, a word.
FAST_FONT_ROW_BYTES = 8

;; The place in a fast font of the size of one of the four images, a word.
FAST_FONT_IMAGE_SIZE = 14

;; The place in a fast font of the characters' widths, 256 bytes. After them come the 256 words with the characters'
;; places in an image.
FAST_FONT_WIDTHS = $12

;; The words with the places of the characters, from the widths.
FAST_FONT_PLACES = $0100

;; The place in a fast font of the first of the four images. They have the characters shifted by 0 to 3 pixels, one
;; after the other.
FAST_FONT_IMAGES = $0312

;; The text's mode.
FastMode = $30

;; The address of a fast font's widths, with bit 31 set.
FastWidths = $70

;; The addresses of a fast font's four images.
FastImages = $74

;; The first line of the text in the image.
FastLine = $90

;; The character's column in the image.
FastColumn = $92

;; The address of the character in the image of the port.
FastTarget = $94

;; The address of the character in the image of the font.
FastSource = $98

;; The mask of a character's first word.
FastFirstBits = $9C

;; The mask of a character's last word.
FastLastBits = $9E

;; The number of a line, which <MultiplyLine> multiplies. Then the address of the text's first line in the image.
LineProduct = $A0

;; The bytes of a line, for <MultiplyLine>.
LineFactor = $A2

;; The pixels before a character in its first word.
FastShift = $A4

;; Not 0 when <DrawCharactersFast> draws, which may have more characters.
MoreCharacters = $AA

;; The lines that are left of a character.
FastLinesLeft = $D6

;; The width of a character's image.
FastWidth = $DE

;; The first version of a font with <FONT_WIDTHS_HIGH>.
FONT_VERSION_LARGE = $0105

;; The place in a font of the high word of the offset to its widths, for fonts of more than 128 KB.
FONT_WIDTHS_HIGH = 12

;; Whether the font has <FONT_WIDTHS_HIGH>.
FontHasHighWord = $FA

;; The bit of <FontFlags>, as <ReadFont> gives them, for a fast font that draws the text. Bit 15 says too that the text
;; has no extra widths and no flags.
FONT_FAST = %0100000000000000

;; The bit of <FontFlags>, as <ReadFont> gives them, for a text without extra widths and flags.
FONT_NOTHING_EXTRA = %1000000000000000

;; The fraction of the widths with a fast font, which adds up from one character to the next.
FastFraction = $E8

;; The bits of <PortKnown> for a port without an open region.
PORT_NO_REGION = %0000000000001100

;; The number of the Toolbox's call RestoreHandle.
TOOL_RESTORE_HANDLE = $0B02

;; The number of the Toolbox's call <SysBeep>.
TOOL_SYS_BEEP = $2C03

;; <CloseRgn> without an open region.
ERROR_NO_OPEN_REGION = $0431

;; The place in a scan of the offset in the region of the line that a scan from the last line up looks at next.
SCAN_UP_PLACE = 26

;; The place in a scan of the direction: 0 for down, and $FFFF for up.
SCAN_DIRECTION = 30

;; Inherit: <Apple2gsFunctions:MoveInfoVector>
MoveInfoVector = $E10200

;; The command of MOVE_INFO for a block, from the first byte up.
MOVE_BLOCK_UP = $0805

;; The place of <RUN_ITEM_MARK>.
RUN_ITEM_SIGNATURE = 6

;; The column of the menu's frame in 80 columns. It is 0 in 40.
FRAME_COLUMN_80 = 20

;; The last row that an item, or Quit, can have.
LAST_ITEM_ROW = 17

;; The place of a word that isn't 0 while <SystemEvent> shows the menu of the classic accessories.
NDA_LIST_MENU_SHOWS = 4

;; The first of the banks whose accessories <DeskShutDown> leaves alone.
ROM_BANKS = $F0

;; The bytes that an entry takes over from the accessory: its four routines, its period and its mask.
NDA_CODES_SIZE = $14

;; The list's size, or an offset.
NdaWork = $05

;; The row of the menu's first item. The one above has "more" when there are items before it.
FIRST_ITEM_ROW = 4

;; The column of the items, for ROM 03.
ItemColumn = $E01D7E

;; The error for a window that isn't an accessory's.
ERROR_NOT_ACCESSORY_WINDOW = $0511

;; The count of free places from which <RemoveCDA> makes the list shorter.
CDA_LIST_SPARE = 20

;; The place of a character on the text page, from <FindPlace>. From $0400 on it is in bank $01.
ScreenPlace = $E01D76

;; The bit of the microcontroller's byte that is 1 with the jumper S1, which removes the text Control Panel from the
;; menu.
MICRO_PANEL_LOCKED = %0000000001000000

;; The number of the Toolbox's call <InstallCDA>.
TOOL_INSTALL_CDA = $0F05

;; The place in an item of the run queue of its code.
RUN_ITEM_CODE = $0C

;; The place of the address of the routine that closes a new desk accessory.
NDA_CLOSE_CODE = 6

;; The number of the Toolbox's call <SelectWindow>.
TOOL_SELECT_WINDOW = $110E

;; The place in a handle's record of the block's address.
HANDLE_ADDRESS = 0

;; The part of <ScreenPlace> for bank $01.
SCREEN_PLACE_AUXILIARY = $0400

;; What <SystemEdit> adds to its code, from 1 for Undo, to make the accessory's.
NDA_ACTION_EDIT = 4

;; The columns of an item.
ITEM_WIDTH = 36

;; The code for the front window's accessory, at each <SystemTask>, to set the cursor.
NDA_ACTION_CURSOR = 3

;; The list's handle, which is the Desk Manager's work area pointer.
NdaListHandle = $15

;; The place of the address of a classic accessory's shutdown, from the last character of its name on.
CDA_SHUTDOWN = 5

;; The items that fit from the first row on, with Quit after them, less one.
ITEMS_BEFORE_QUIT = 12

;; The place in the list of the first entry.
NDA_LIST_ENTRIES = $0E

;; The error for an accessory whose name has no item number, for <SysFailMgr>.
ERROR_BAD_ACCESSORY_NAME = $0512

;; The number of the Toolbox's call <ZoomWindow>.
TOOL_ZOOM_WINDOW = $270E

;; The address of the accessory itself.
NdaRecord = $11

;; The code for a run, after its period.
NDA_ACTION_RUN = 2

;; The place of <DESK_STARTED> from <DeskStartUp> to <DeskShutDown>.
NDA_LIST_STARTED = 2

;; The number of the Toolbox's call ResourceStatus.
TOOL_RESOURCE_STATUS = $061E

;; The number of the Toolbox's call <DragWindow>.
TOOL_DRAG_WINDOW = $1A0E

;; The address of an accessory's entry in the list.
NdaEntry = $09

;; The number of the Toolbox's call <InsertMItem>.
TOOL_INSERT_M_ITEM = $0F0F

;; The number of the Toolbox's call GetCurResourceApp.
TOOL_GET_CUR_RESOURCE_APP = $141E

;; Inherit: <Apple2gsScheduler:SYSTEM_OLD_GSOS>
SYSTEM_OLD_GSOS = %0000000000000010

;; Inherit: <Apple2gsScheduler:SYSTEM_IS_GSOS>
SYSTEM_IS_GSOS = %0000000000000001

;; The place in a new desk accessory of the text for its menu item.
NDA_RECORD_NAME = $14

;; The error for an accessory that isn't in the list.
ERROR_ACCESSORY_NOT_FOUND = $0510

;; The value of <NDA_LIST_STARTED> while the Desk Manager is started, of <NDA_LIST_MENU_SHOWS> while the menu shows,
;; and of the first word of an open accessory's record.
DESK_STARTED = $8000

;; The place of the ticks from one run of a new desk accessory to the next, or $FFFF for none.
NDA_PERIOD = $12

;; The number of the Toolbox's call <DeleteFromQueue>.
TOOL_DELETE_FROM_QUEUE = $2F03

;; The code for an accessory's action routine to take an event, whose address is in Y and X.
NDA_ACTION_EVENT = 1

;; The place of the address of the routine that opens a new desk accessory.
NDA_OPEN_CODE = 2

;; The place of the count of the accessories.
NDA_LIST_COUNT = 0

;; The place of the address of the count of the ticks.
NDA_LIST_TICKS = 6

;; The number of the Toolbox's call <TrackZoom>.
TOOL_TRACK_ZOOM = $260E

;; The place of the pointer to a new desk accessory's window, or 0.
NDA_WINDOW = $1A

;; The number of the Toolbox's call <SizeWindow>.
TOOL_SIZE_WINDOW = $1C0E

;; The place of the ID of the handle's owner, which <UseNdaResources> makes the current resource application.
NDA_OWNER = $22

;; The rows between the menu's title and its keys, and one more.
FRAME_SIDES = 20

;; The value of <RUN_ITEM_SIGNATURE>.
RUN_ITEM_MARK = $A55A

;; The place of the tick of its last run.
RUN_ITEM_LAST_RUN = 8

;; What <SlotArbiterVector> takes in A to put the slots back as X says.
SLOTS_BACK = $0300

;; The first of the parts of a window that <SystemClick> takes, from <Apple2gsWindowManager:FindWindow>: its content.
PART_CONTENT = 19

;; An accessory's handle, for <GetNdaRecord>.
NdaHandle = $0D

;; The number of the Toolbox's call <StillDown>.
TOOL_STILL_DOWN = $0E06

;; The place of the address of the routine for the Desk Manager's start and end.
NDA_INIT_CODE = $0E

;; The bit of an event's modifiers for the Apple key.
EVENT_COMMAND = $0100

;; The number of the Toolbox's call <TrackGoAway>.
TOOL_TRACK_GO_AWAY = $180E

;; The number of the Toolbox's call <GrowWindow>.
TOOL_GROW_WINDOW = $1B0E

;; The place of a new desk accessory's handle.
NDA_HANDLE = $1E

;; The items from the first row to the last, less one.
ITEMS_PER_PAGE = 13

;; The place of the ticks from one run to the next, or $FFFF for none.
RUN_ITEM_PERIOD = 4

;; The number of the Toolbox's call <CloseAllNDAs>.
TOOL_CLOSE_ALL_NDAS = $1D05

;; The number of the Toolbox's call <AddToQueue>.
TOOL_ADD_TO_QUEUE = $2E03

;; The number of the Toolbox's call <GetAddr>.
TOOL_GET_ADDR = $1603

;; The number of the Toolbox's call ReadKeyMicroMem.
TOOL_READ_KEY_MICRO_MEM = $0B09

;; The byte that <IsPanelLocked> reads from the ADB microcontroller.
MicroMemoryByte = $E101A5

;; The place of the mask of the events that a new desk accessory takes.
NDA_EVENT_MASK = $14

;; The item in the menu's first row, for ROM 03.
FirstShown = $E01D80

;; The place in an item of the address of the next one, or 0.
RUN_ITEM_NEXT = 0

;; The columns from the frame's left side to its right one.
FRAME_INNER_WIDTH = 39

;; The place of the block's attributes, with <ATTRIBUTE_LOCKED>.
HANDLE_ATTRIBUTES = 4

;; The address of the list, from <LockNdaList>.
NdaList = $01

;; The command of <Apple2gsAdb:ReadMicroMemory> for a byte of the microcontroller's memory.
READ_MICRO_MEMORY = 9

;; The place of the tick of a new desk accessory's last run.
NDA_LAST_RUN = $16

;; The vector of the slot arbiter, which selects a slot's own firmware or the built-in one.
SlotArbiterVector = $E10208

;; The place of the address of the first item of the run queue, or 0.
NDA_LIST_RUN_QUEUE = $0A

;; The number of the Toolbox's call <GetTick>.
TOOL_GET_TICK = $2503

;; The bytes of an entry.
NDA_ENTRY_SIZE = $24

;; The number of the Toolbox's call SetCurResourceApp.
TOOL_SET_CUR_RESOURCE_APP = $131E

;; The number of the Toolbox's call <FrontWindow>.
TOOL_FRONT_WINDOW = $150E

;; The place of the address of the routine for its actions.
NDA_ACTION_CODE = $0A

;; The place of the ID of the block's owner.
HANDLE_OWNER = 6

;; Inherit: <Apple2gsFunctions:LIMITS_AROUND_ZERO>
LIMITS_AROUND_ZERO = %01000000

;; Inherit: <Apple2gsFunctions:ToolMouseStatus>
ToolMouseStatus = $E10196

;; The mouse's movement and button, from the Apple Desktop Bus: the column first, and then the line.
MouseData = $C024

;; What <SetMouse> puts in A for a mode that it doesn't have.
MOUSE_MODE_ERROR = $1D01

;; Inherit: <Apple2gsFunctions:ToolMouseXHigh>
ToolMouseXHigh = $E10192

;; What the journal's driver gets for <ReadMouse>.
JOURNAL_READ_MOUSE = 6

;; Inherit: <Apple2gsFunctions:MOUSE_WAS_BUTTON_0>
MOUSE_WAS_BUTTON_0 = %01000000

;; The number of the Toolbox's call <ReadMouse2>.
TOOL_READ_MOUSE2 = $3303

;; Inherit: <Apple2gsFunctions:MOUSE_BUTTON_1>
MOUSE_BUTTON_1 = %00010000

;; Inherit: <Apple2gsFunctions:MOUSE_BUTTON_0>
MOUSE_BUTTON_0 = %10000000

;; Inherit: <Apple2gsFunctions:MOUSE_MOVED>
MOUSE_MOVED = %00100000

;; The number of the Toolbox's call <EMStatus>.
TOOL_EM_STATUS = $0606

;; The bits of the mode for interrupts from a movement and from the button.
MOUSE_MODE_INTERRUPTS = %00000110

;; Inherit: <Apple2gsFunctions:DEFAULT_MOUSE_LIMIT>
DEFAULT_MOUSE_LIMIT = 1023

;; The bit of <KeyboardMouseStatus> for Y's byte as the next one.
MOUSE_DATA_Y = %00000010

;; Inherit: <Apple2gsFunctions:ToolMouseX>
ToolMouseX = $E10190

;; Inherit: <Apple2gsFunctions:MOUSE_WAS_BUTTON_1>
MOUSE_WAS_BUTTON_1 = %00000001

;; The high byte that the position being limited had before it moved.
ToolMouseOldHigh = $E10195

;; The bit of the mode for an interrupt at each vertical blanking.
MOUSE_MODE_VERTICAL_BLANK = %00001000

;; The bit of <InterruptsSeen> and of <MegaInterruptEnable> for the vertical blanking.
VERTICAL_BLANK_SEEN = %00001000

;; Inherit: <Apple2gsFunctions:ToolMouseYHigh>
ToolMouseYHigh = $E10193

;; The slot of the built-in mouse.
INTERNAL_MOUSE_SLOT = 4

;; Inherit: <Apple2gsFunctions:ToolMouseY>
ToolMouseY = $E10191

;; Inherit: <Apple2gsFunctions:MOUSE_INTERRUPTS>
MOUSE_INTERRUPTS = %00001110

;; Inherit: <Apple2gsFunctions:ToolMouseMode>
ToolMouseMode = $E10197

;; Inherit: <Apple2gsFunctions:ToolMouseLimitsY>
ToolMouseLimitsY = $E10194

;; Inherit: <Apple2gsFunctions:LIMITS_NEGATIVE>
LIMITS_NEGATIVE = %10000000

;; The bit of <KeyboardMouseStatus> that turns the mouse's interrupt on.
MOUSE_INTERRUPT_ON = %01000000

;; What <SlotArbiterVector> takes in A when no slot matters: it only tells which are in use.
SLOTS_NO_DEPENDENCE = $8000

;; What <FWEntry> gives <SlotArbiterVector> for a routine in a slot's page. The technical note has bits 9 and 8 with
;; this value as reserved.
SLOTS_FOR_ROUTINE = $0200

;; The bit of a slot's number for its card, as <SlotArbiterVector> has it. Without it the number is the built-in port's.
SLOT_CARD = 8

;; The type of the IDs of the tool sets, as in <MISCELLANEOUS_OWNER>, which <GetNewID> doesn't give.
ID_TYPE_TOOL_SET = $4000

;; The type of the IDs of the System Loader, which <GetNewID> doesn't give.
ID_TYPE_SYSTEM_LOADER = $7000

;; The Tool Locator's own type.
ID_TYPE_TOOL_LOCATOR = $9000

;; The Control Panel's setting for the keystroke translation table: its number, or 0 for none.
SETTING_KEY_TABLE = $5A

;; The number of the Toolbox's call <Apple2gsToolLocator:ReleaseROMResource>.
TOOL_RELEASE_ROM_RESOURCE = $3603

;; The handle of the keystroke translation table, or 0 for none.
KeyTableHandle = $66

;; The number of the Toolbox's call <Apple2gsToolLocator:GetROMResource>.
TOOL_GET_ROM_RESOURCE = $3503

;; The resource type of a keystroke translation table.
KEY_TABLE_TYPE = $8021

;; The dead key that waits for the next one, or 0.
DeadKey = $6A

;; The resource application of the caller, for <SetKeyTranslation>.
KeptResourceOwner = $6C

;; The low word of the ID of a keystroke translation table's resource, with the table's number in the low byte.
KEY_TABLE_ID = $0600

;; The entries that may be in the queue for a repeated key to go into it, plus 1.
AutoKeyLimit = $64

;; The place of the dead keys in a keystroke translation table: a byte with the key and one with the place of its
;; replacements, in words from here. A 0 ends them.
DEAD_KEYS = $0100

;; The high word of the resource ID of a keystroke translation table.
KEY_TABLE_ID_HIGH = $0FFF

;; The number of the standard table, with the Macintosh's characters.
KEY_TABLE_STANDARD = $FF

;; The number of the Toolbox's call <WriteBParam>.
TOOL_WRITE_B_PARAM = $0B03

;; The number of the Toolbox's call <SetKeyTranslation>.
TOOL_SET_KEY_TRANSLATION = $1C06

;; The bit of an event's modifiers for the Option key.
EVENT_OPTION = $0800

;; The bit of <KeyModifiers> for the Apple key.
KEY_APPLE = %10000000

;; The bit of <SlotRomSelect> for a card in slot 3.
SLOT_3_CARD_SELECTED = %00001000

;; The number that <GetAddr> takes for the address of <TickCounter>.
TICK_COUNT_ADDRESS = 5

;; The bit of the shadow register that keeps text page one from bank $E0.
SHADOW_NO_TEXT_1 = %00000001

;; ROM 03's check of what GS/OS runs, for its driver (Apple2gsScheduler.asm).
CheckPatches = $FCE5A1

;; Inherit: <Apple2gsMemory:InstallMemoryPeeker>
InstallMemoryPeeker = $FC178A

;; Inherit: <Apple2gsAppleTalk:PrepareNetwork>
PrepareNetwork = $FDE3FD

;; Inherit: <Apple2gsAppleTalk:ResetNetwork>
ResetNetwork = $FDE400

;; Inherit: <Apple2gsAdb:SendMicroCommand>
SendMicroCommand = $FCD94E

;; Inherit: <Apple2gsScheduler:SetSystemStackEntry>
SetSystemStackEntry = $FCE6A6

;; The first part of the sound of the credits, in Apple2gsSamples.asm.
CreditsSound1 = $FF1000

;; The second part.
CreditsSound2 = $FF1D00

;; What the ROM font's handle points to: the font's address, and a handle's attributes, none.
SystemFontPointer = $FCDD1B

;; Inherit: <Apple2gsFunctions:MidiPollVector>
MidiPollVector = $E101B2

;; `SendMessage::Start` of the Control Manager.
SendMessageStart = $FD9C37

;; `Activate::Start` of the Window Manager.
ActivateStart = $FD1ECE

;; `Deactivate::Start` of the Window Manager.
DeactivateStart = $FD1EDF

;; Inherit: <Apple2gsToolLocator:TLMountVolume>
TLMountVolume = $FDCC4E

;; Inherit: <Apple2gsToolLocator:TLTextMountVolume>
TLTextMountVolume = $FDD0C1

;; Inherit: <Apple2gsToolLocator:SaveTextState>
SaveTextState = $FDC8D6

;; Inherit: <Apple2gsToolLocator:RestoreTextState>
RestoreTextState = $FDCA4C

;; Inherit: <Apple2gsToolLocator:MessageCenter>
MessageCenter = $FDC13E

;; Inherit: <Apple2gsToolLocator:MessageByName>
MessageByName = $FDBFB5

;; Inherit: <Apple2gsToolLocator:StartUpTools>
StartUpTools = $FDC2D7

;; Inherit: <Apple2gsToolLocator:ShutDownTools>
ShutDownTools = $FDC502

;; Inherit: <Apple2gsToolCalls:SetInterruptState>
SetInterruptState = $FCFF54

;; Inherit: <Apple2gsToolCalls:GetInterruptState>
GetInterruptState = $FCFF2F

;; Inherit: <Apple2gsToolCalls:GetIntStateRecSize>
GetIntStateRecSize = $FCFF79

;; Inherit: <Apple2gsToolCalls:GetCodeResConverter>
GetCodeResConverter = $FCFE53

;; Inherit: <Apple2gsToolLocator:GetROMResource>
GetROMResource = $FDD819

;; Inherit: <Apple2gsToolLocator:ReleaseROMResource>
ReleaseROMResource = $FDD8AD
.endif
