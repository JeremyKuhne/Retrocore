; retrocore: style=strict
;; Constants and names of the Menu Manager.

; The machine.

;; The bank that the code runs in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = $FD0000

; The Toolbox. The *Toolbox Reference* has the calls and the tables, in volume 2's appendix A.

;; The vector that goes to a function of a system tool set. A program calls it with the function's number in X, whose
;; low byte is the tool set's.
ToolDispatcher = $E10000

;; The vector that makes the system busy, so that the Scheduler puts its tasks off.
IncrementBusyVector = $E10064

;; The vector that ends what <IncrementBusyVector> began.
DecrementBusyVector = $E10068

; The Event Manager's record of an event, from the *Toolbox Reference*'s chapter 7.

;; The place of the event's kind.
EVENT_KIND = 0

;; The place of what the kind has to say: the character of a key, or the number of the mouse's button.
EVENT_MESSAGE = 2

;; The place of the mouse's place on the screen.
EVENT_PLACE = $0A

;; The place of the state of the modifier keys.
EVENT_MODIFIERS = $0E

; What a handle points to, from the *Toolbox Reference*'s chapter 12.

;; The place of the block's address.
HANDLE_BLOCK = 0

;; The place of a handle's attributes in its record, after the block's address.
HANDLE_ATTRIBUTES = 4

; The Menu Manager's own block. <FirstMenuGlobals> has what its first part starts with.

;; The place of the string with the mark of an item: its length, 1.
GLOBALS_MARK_TEXT = 0

;; The place of the mark's character.
GLOBALS_MARK = 1

;; The place of the string with the key of an item: its length, 2, and the character for the Apple key.
GLOBALS_KEY_TEXT = 3

;; The place of the key's character.
GLOBALS_KEY = 5

;; The place of the record for the screen's pixels, whose first word is its mode.
GLOBALS_SCREEN = 7

;; The place of the screen's width in it.
GLOBALS_SCREEN_RIGHT = $15

;; The place of a record for saved pixels. Only its mode is set, and nothing uses it.
GLOBALS_SAVED = $17

;; The place of the logo's rectangle.
GLOBALS_LOGO_BOX = $2B

;; The place of the record for the logo's pixels, whose first word is its mode.
GLOBALS_LOGO = $33

;; The place of the pointer to them.
GLOBALS_LOGO_POINTER = $35

;; The place of the bytes of a line of it.
GLOBALS_LOGO_BYTES = $39

;; The place of the record that a new menu bar starts with.
GLOBALS_BAR = $43

;; The place of the menu bar's rectangle in it.
GLOBALS_BAR_BOX = $4B

;; The place of that rectangle's bottom.
GLOBALS_BAR_BOTTOM = $4F

;; The place of that rectangle's right side.
GLOBALS_BAR_RIGHT = $51

;; The place of the color table of the system menu bar.
GLOBALS_COLORS = $6F

;; The place of the Menu Manager's port.
GLOBALS_PORT = $75

;; The place of the pointer to the screen's pixels in that port.
GLOBALS_PORT_PIXELS = $77

;; The place of a color table, for <InitPalette> to change.
GLOBALS_LINE_COLORS = $17B

;; The place of the logo's pixels, which <MakeLogo> makes.
GLOBALS_LOGO_PIXELS = $19B

; The record of a menu bar, from the *Toolbox Reference*'s chapter 13: that of a control, with the list of the menus
; at the end.

;; The place of the pointer to the menu bar's port. Bit 31 is 1 for a menu bar in a window.
MENU_BAR_PORT = 4

;; The place of the menu bar's rectangle: its top.
MENU_BAR_TOP = 8

;; The place of its left side.
MENU_BAR_LEFT = $0A

;; The place of its bottom.
MENU_BAR_BOTTOM = $0C

;; The place of its right side.
MENU_BAR_RIGHT = $0E

;; The place of the flags. Bit 7 is 1 for a menu bar that isn't visible.
MENU_BAR_FLAGS = $10

;; The place of the columns before the first title.
MENU_BAR_TITLE_START = $11

;; The place of the control's value. In the menu bar of the screen it is the number of lines at the top in which the
;; mouse opens a menu without its button.
MENU_BAR_VALUE = $12

;; The place of the pointer to the control's definition procedure. Bit 31 is 1 in an extended control.
MENU_BAR_PROCEDURE = $14

;; The place of the reference to the color table, or 0.
MENU_BAR_COLORS = $24

;; The place of the handles of the menus, which a 0 ends.
MENU_BAR_MENUS = $28

;; The place in an extended control's record of the flags of its template.
MENU_BAR_MORE_FLAGS = $3C

; The record of a menu, from the *Toolbox Reference*'s chapters 13 and 37.

;; The place of the menu's ID.
MENU_ID = 0

;; The place of the menu's width.
MENU_WIDTH = 2

;; The place of its height.
MENU_HEIGHT = 4

;; The place of the pointer to the program's definition procedure, or a number below 256 for the standard one.
MENU_PROCEDURE = 6

;; The place of the menu's flags.
MENU_FLAGS = $0A

;; The place of the number of its items.
MENU_ITEM_COUNT = $0C

;; The place of the width of its title.
MENU_TITLE_WIDTH = $0E

;; The place of the reference to its title.
MENU_TITLE = $10

;; The place of the handle of its cache, or 0.
MENU_CACHE = $14

;; The place of its items, which an ID of 0 ends.
MENU_ITEMS = $18

; The record of an item in a menu.

;; The place of the item's ID.
ITEM_ID = 0

;; The place of the character of its key and of the other one.
ITEM_KEYS = 2

;; The place of the character of its mark, or 0.
ITEM_MARK = 4

;; The place of the item's flags.
ITEM_FLAGS = 6

;; The place of the reference to its title.
ITEM_TITLE = 8

; The template of a menu, from the *Toolbox Reference*'s chapter 37.

;; The place of the menu's ID in its template.
MENU_TEMPLATE_ID = 2

;; The place of the flags. Bits 12 and 13 have the kind of the references to the items, and bits 14 and 15 that of the
;; title's.
MENU_TEMPLATE_FLAGS = 4

;; The place of the reference to the title.
MENU_TEMPLATE_TITLE = 6

;; The place of the references to the items, which a 0 ends.
MENU_TEMPLATE_ITEMS = $0A

; The template of an item.

;; The place of the item's ID in its template. The two characters of its key, its mark and its flags follow.
ITEM_TEMPLATE_ID = 2

;; The place of the flags. Bits 14 and 15 have the kind of the reference to the title.
ITEM_TEMPLATE_FLAGS = 8

;; The place of the reference to the title.
ITEM_TEMPLATE_TITLE = $0A

; The template of a menu bar.

;; The place of the flags of a menu bar's template. Bits 14 and 15 have the kind of the references to the menus.
BAR_TEMPLATE_FLAGS = 2

;; The place of the references to the menus, which a 0 ends.
BAR_TEMPLATE_MENUS = 4

; The block with the pixels of the screen that a menu covers, or with the menu's.

;; The place of the address of the first of them on the screen.
SAVED_ADDRESS = 2

;; The place of the bytes of a line less 2.
SAVED_BYTES = 4

;; The place of the number of lines.
SAVED_LINES = 6

;; The place of the pixels.
SAVED_PIXELS = 8

; The record of a control that is a pop-up menu, from the *Toolbox Reference*'s chapter 28. It is a menu bar with one
; menu.

;; The place of the rectangle of the title and the box.
POP_UP_RECTANGLE = 8

;; The place of the flags, and of the part that is highlighted.
POP_UP_FLAGS = $10

;; The place of the ID of the item that is chosen.
POP_UP_VALUE = $12

;; The place of the reference to the color table, or 0.
POP_UP_COLORS = $24

;; The place of the menu's handle.
POP_UP_MENU = $28

;; The place of the 0 after it, which ends the list of menus.
POP_UP_NO_MENU = $2C

;; The place of the rectangle of the box with the chosen item.
POP_UP_BOX = $30

;; The place of the flags of the template.
POP_UP_MORE_FLAGS = $3C

; The template of a pop-up menu.

;; The place of the number of its parameters.
POP_UP_TEMPLATE_COUNT = 0

;; The place of the control's flags.
POP_UP_TEMPLATE_FLAGS = $12

;; The place of the other flags. Bits 0 and 1 have the kind of the reference to the menu, and bit 2 is 1 for a pointer
;; to a text.
POP_UP_TEMPLATE_MORE_FLAGS = $14

;; The place of the width of the title, or 0.
POP_UP_TEMPLATE_TITLE_WIDTH = $1A

;; The place of the reference to the menu.
POP_UP_TEMPLATE_MENU = $1C

;; The place of the ID of the first item to be chosen.
POP_UP_TEMPLATE_VALUE = $20

;; The place of the reference to the color table.
POP_UP_TEMPLATE_COLORS = $22

; The kinds of references that an extended control or a list's member has, in the low bits of a flags word.

;; The bits with the kind: 0 for a pointer, 1 for a handle and 2 for a resource's number.
REFERENCE_KIND_MASK = 3

; The Memory Manager's handles, from the *Toolbox Reference*'s chapter 12.

;; The attribute of a block that can't be moved.
ATTRIBUTE_LOCKED = $8000

; The Resource Manager's types of resources, from the *Toolbox Reference*'s volume 3.

;; A string that starts with its length.
RESOURCE_PASCAL_STRING = $8006

; The Control Manager's messages to a definition procedure, from the *Toolbox Reference*'s chapters 4 and 28.

;; Asks for the size of the control's record.
MESSAGE_RECORD_SIZE = 12

; The Memory Manager's attributes, from the *Toolbox Reference*'s chapter 12.

;; A block that is never moved.
ATTRIBUTE_FIXED = $4000

;; A block that lies in one bank.
ATTRIBUTE_NO_CROSS = $0010

; The keys.

;; Return.
KEY_RETURN = $0D

; The Menu Manager's own values.

;; The tool set's number.
MENU_TOOL_SET = 15

;; The tool set's version, 3.0.
MENU_VERSION = $0300

;; What <MenuStatus> gives for a tool set that is active.
MENU_ACTIVE = $07

;; The error for a tool set that is active already: menuStarted.
ERROR_MENU_STARTED = $0F01

;; The error for an item that isn't there: menuItemNotFound.
ERROR_ITEM_NOT_FOUND = $0F02

;; The bytes of the tool set's block.
GLOBALS_SIZE = $1DB

;; The bytes of a menu bar's record without menus.
MENU_BAR_RECORD_SIZE = $2C

;; The bytes of a menu's record without items.
MENU_RECORD_SIZE = $1A

;; The bytes of an item's record.
ITEM_RECORD_SIZE = 12

;; How many times a chosen item blinks if the program doesn't say it.
STANDARD_BLINKS = 3

;; The turns of the loop that waits between the two states of a blink.
BLINK_WAIT = $3000

;; Says for a word of <MenuPointerValues> or <MenuPointerPlaces> that it is a place in the direct page, not in the
;; tool set's block.
POINTER_IN_PAGE = $8000

;; The purge level of the cache of a menu that isn't shown, so that the Memory Manager may take it.
CACHE_PURGE_LEVEL = 3

;; The bit in the high word of <SavedScreen> for a block that isn't a menu's cache.
NOT_THE_CACHE = $8000

; A menu's flags, from the *Toolbox Reference*'s chapters 13 and 37.

;; The menu is a pop-up menu.
MENU_FLAG_POP_UP = $0001

;; Not all of the menu's items are in sight.
MENU_FLAG_SCROLLS = $0002

;; The menu isn't visible.
MENU_FLAG_INVISIBLE = $0004

;; The menu has a cache.
MENU_FLAG_CACHED = $0008

;; The menu is drawn by the program's definition procedure.
MENU_FLAG_CUSTOM = $0010

;; The title is highlighted by exchanging its colors.
MENU_FLAG_XOR = $0020

;; The menu is disabled.
MENU_FLAG_DISABLED = $0080

;; The program's procedure gets <MENU_MESSAGE_CHOOSE> also when the mouse isn't in the menu.
MENU_FLAG_ALWAYS_CHOOSE = $0100

; An item's flags, from the *Toolbox Reference*'s chapters 13 and 37.

;; The item's text is bold.
ITEM_FLAG_BOLD = $0001

;; It is italic.
ITEM_FLAG_ITALIC = $0002

;; It is underlined.
ITEM_FLAG_UNDERLINE = $0004

;; The item has no height. The *Toolbox Reference* doesn't have this bit.
ITEM_FLAG_HIDDEN = $0008

;; The item is highlighted by exchanging its colors.
ITEM_FLAG_XOR = $0020

;; A line is drawn under the item.
ITEM_FLAG_DIVIDER = $0040

;; The item is disabled.
ITEM_FLAG_DISABLED = $0080

;; Its text is outlined.
ITEM_FLAG_OUTLINE = $0800

;; Its text has a shadow.
ITEM_FLAG_SHADOW = $1000

;; The bits of the styles that are the same in QuickDraw II.
ITEM_FLAG_STYLE = $0007

;; The bits of the other two styles, 8 bits above QuickDraw II's.
ITEM_FLAG_MORE_STYLE = $1800

; The references of menus and items.

;; The bits of the flags with the kind of the reference to a title or a menu: 0 for a pointer.
TITLE_KIND_MASK = $C000

;; The kind of a handle.
TITLE_KIND_HANDLE = $4000

;; The kind of a resource's number.
TITLE_KIND_RESOURCE = $8000

;; The bits of a menu template's flags with the kind of the references to the items.
ITEM_KIND_MASK = $3000

;; The template of a menu bar.
RESOURCE_MENU_BAR = $8008

;; The template of a menu.
RESOURCE_MENU = $8009

;; The template of an item.
RESOURCE_MENU_ITEM = $800A

;; The color table of a control.
RESOURCE_CONTROL_COLORS = $800D

;; The bits of a pop-up menu's flags with the kind of the reference to its color table.
COLORS_KIND_MASK = $18

;; The kind of a handle.
COLORS_HANDLE = $08

; The titles that aren't drawn as a text.

;; The first word of the title "@", which stands for the colored apple: the length and the character.
TITLE_LOGO = $4001

;; The same after <NewMenu> has taken it from the program's text.
TITLE_LOGO_READY = $FF01

;; The first word of the title "-", for a line across the menu.
TITLE_LINE = $2D01

;; The width of the title with the apple.
LOGO_TITLE_WIDTH = $18

; The messages to a menu's definition procedure, from the *Toolbox Reference*'s chapter 13.

;; Draws the menu's items.
MENU_MESSAGE_DRAW = 0

;; Asks which item the mouse is on.
MENU_MESSAGE_CHOOSE = 1

;; Asks for the menu's size.
MENU_MESSAGE_SIZE = 2

;; Draws the menu's title.
MENU_MESSAGE_DRAW_TITLE = 3

;; Draws an item, highlighted or not.
MENU_MESSAGE_DRAW_ITEM = 4

;; Asks for the ID of an item.
MENU_MESSAGE_GET_ID = 5

;; The bit of an item in a message that has it be highlighted, and of a title that has its colors be exchanged.
HIGHLIGHTED = $8000

;; The bit of an item for one that is disabled.
ITEM_IS_DISABLED = $4000

;; The bits of an item without the two.
ITEM_NUMBER_MASK = $3FFF

; The bits that <ScrollMenu> adds to the number of the item to draw.

;; The first item is in sight now, and takes the place of the arrow at the top.
SCROLL_DROPS_TOP = $8000

;; The last item is in sight now, and takes the place of the arrow at the bottom.
SCROLL_DROPS_BOTTOM = $4000

;; The first item isn't in sight any more, and an arrow comes at the top.
SCROLL_ADDS_TOP = $2000

;; The last item isn't in sight any more, and an arrow comes at the bottom.
SCROLL_ADDS_BOTTOM = $1000

;; The bits of the item's number.
SCROLL_ITEM_MASK = $07FF

;; The mouse is at the near part of the arrow, and the menu scrolls slowly.
SCROLL_WAITS = $0800

;; The lines from the menu's edge in which an arrow scrolls fast.
FAST_ARROW_LINES = 7

;; The ticks that a slow step takes.
SLOW_SCROLL_TICKS = 20

; The events and the screen.

;; The kind of the event for the mouse's button going down.
EVENT_BUTTON_DOWN = 1

;; The kind of the event for the button going up.
EVENT_BUTTON_UP = 2

;; The event mask for the two.
BUTTON_EVENTS = $0006

;; The bit of an event's modifiers for the Apple key.
MODIFIER_APPLE_KEY = $0100

;; The lines of the screen.
SCREEN_LINES = 200

;; The mode of a line of 640 columns.
MODE_640 = $80

;; <DesktopCommand>'s number for taking a region away from the desktop.
DESKTOP_REMOVE = 0

;; The one for giving it back.
DESKTOP_ADD = 1

;; The place of the result in a task record: wmTaskData, the item's ID and the menu's.
TASK_RECORD_DATA = $10

;; The type of a message for <NewMenuBar>, which the *Toolbox Reference* doesn't have.
MESSAGE_HOT_LINES = 4

;; <TOOL_MESSAGE_CENTER>'s number for getting a message.
GET_MESSAGE = 2

;; The bit of a menu bar's flags for one that isn't visible.
MENU_BAR_INVISIBLE = $80

;; The bits of the byte with the columns before the first title.
TITLE_START_MASK = $7F

;; The pen's color with all bits 1.
ALL_OF_PEN = 15

;; The bit of <GlobalFlags> that has disabled items be highlighted.
FLAG_HIGHLIGHTS_DISABLED = 1

;; The bytes of a line of the screen.
SCREEN_LINE_BYTES = $A0

;; The character of the check mark.
STANDARD_CHECK_MARK = $12

;; The text mode that draws only the text's own pixels: modeForeCopy.
MODE_TEXT_ON_COLOR = 4

;; The pen mode that exchanges colors: modeXOR.
MODE_XOR = 2

;; The first of the port's bytes that <KeepPortPart> keeps.
PORT_KEPT_FIRST = $20

;; Their number.
PORT_KEPT_BYTES = $70

; Pop-up menus, from the *Toolbox Reference*'s chapter 28.

;; The bit of the flags for a control that isn't visible.
POP_UP_INVISIBLE = $80

;; The menu has white space for scrolling.
POP_UP_TYPE_2 = $40

;; The title isn't highlighted while the menu is shown.
POP_UP_KEEPS_TITLE = $20

;; The title isn't drawn.
POP_UP_NO_TITLE = $10

;; The chosen item isn't drawn in the box.
POP_UP_NO_RESULT = $08

;; The menu stays in the window.
POP_UP_IN_WINDOW = $04

;; The title is drawn at the right of its space.
POP_UP_TITLE_AT_RIGHT = $02

;; The chosen item is drawn at the right of the box.
POP_UP_RESULT_AT_RIGHT = $01

;; The part of the control that the mouse can be in.
POP_UP_PART = $A0

;; The bytes of the control's record.
POP_UP_RECORD_SIZE = $42

;; The bit of the template's flags for a menu from <NewMenu>'s text.
POP_UP_IS_TEXT = $04

;; The number of parameters of a template that ends with the menu.
COUNT_TO_MENU = 8

;; The number for one that ends with the first value.
COUNT_TO_VALUE = 9

;; The Control Manager's message that <PopUpDefinition> takes for one that it doesn't know.
MESSAGE_THUMB = 6

;; The number of messages that <PopUpMessages> has.
MESSAGES_KNOWN = 20

; The tool set's direct page.

;; The pointer to the tool set's own block.
MenuBlock = $00

;; What <MenuGlobal> sets: bit 0 has a disabled item be highlighted.
GlobalFlags = $04

;; The program's user ID.
MenuUser = $06

;; The handle of the system menu bar.
SystemBar = $08

;; The rectangle of an item: its top.
ItemTop = $0C

;; Its left side.
ItemLeft = $0E

;; Its bottom.
ItemBottom = $10

;; Its right side.
ItemRight = $12

;; The pointer to the current menu bar's record, while it is locked.
BarPointer = $14

;; The handle of the current menu bar.
BarHandle = $18

;; The pointer to a menu's record.
MenuPointer = $1C

;; The menu's handle.
MenuHandle = $20

;; The pointer to the record of an item in the menu.
ItemPointer = $24

;; A pointer for one routine, most often to a title.
StringPointer = $28

;; A pointer to what is copied: an item's template, or the bytes behind a gap.
SourcePointer = $2C

;; The colors of what isn't selected: the text's in the low 4 bits, and the background's in the next 4.
NormalColors = $30

;; The colors of what is selected.
SelectedColors = $32

;; The outline's color, in bits 4 to 7.
OutlineColors = $34

;; The place in the menu bar's record after the handle of the menu that <NextMenu> had last.
ListPlace = $36

;; How many times an item blinks when it is chosen.
BlinkCount = $38

;; The mouse's line, or the result of <MenuSelect>: the item's ID.
PointLine = $3A

;; The mouse's column, or the menu's ID.
PointColumn = $3C

;; The program's routine that draws the screen where a menu was, or 0.
RefreshRoutine = $3E

;; The handle of the block with the pixels that the menu covers, or 0. Bit 31 is 1 for one that isn't the menu's
;; cache.
SavedScreen = $42

;; Not 0 for a screen of 640 columns.
Is640Columns = $46

;; The rectangle of the menu that is shown: its top.
MenuTop = $48

;; Its left side.
MenuLeft = $4A

;; Its bottom.
MenuBottom = $4C

;; Its right side.
MenuRight = $4E

;; An item for one routine: its ID, or its number.
WorkItem = $50

;; The ID of the menu that is shown.
ShownMenu = $52

;; The number of the item that is highlighted, with <HIGHLIGHTED>, or 0. Bit 14 is 1 for one that is disabled.
ShownItem = $54

;; The argument of a message to a definition procedure.
MessageItem = $56

;; A flag for one routine.
WorkFlag = $58

;; The width of an upright line: 1, or 2 on a screen of 640 columns.
LineWidth = $5A

;; The left side of the title of the menu that is shown.
TitleLeft = $5C

;; Its right side.
TitleRight = $5E

;; How the mouse is followed: 0 while its button is down, or another number for menus that are open without it. Those
;; close when the mouse goes well outside.
TrackKind = $60

;; The width of the letter W.
LetterWidth = $62

;; The pointer to a text: that of <NewMenu>, or a title.
TextPointer = $64

;; The pointer to the port that was the port before a call, or 0.
KeptMenuPort = $68

;; How many routines have kept it.
KeptPortCount = $6C

;; The number of the disabled item that the mouse is on, with bits 14 and 15, or 0.
DisabledItem = $6E

;; The parameters for painting a menu's pixels on the screen and back, which nothing uses.
UnusedPaint = $70

;; The record of the port's pixels, as <Apple2gsToolbox:GetPortLoc> stores it.
ScreenRecord = $9C

;; The columns of the screen, from that record.
ScreenWidth = $AA

;; The event record of <GetMenuEvent>, which starts with the event's kind.
EventRecord = $AC

;; The mouse's line in it.
EventLine = $B6

;; The mouse's column in it.
EventColumn = $B8

;; The pointer to QuickDraw II's table of the addresses of the screen's lines.
LineAddresses = $CC

;; The number of the menu's first item that is in sight, from 1.
FirstShown = $D0

;; The number of the last one.
LastShown = $D2

;; The number of the item that a pop-up menu has at its place.
ChosenNumber = $D4

;; Not 0 for a menu with an arrow at the top, as there are more items above.
HasTopArrow = $D6

;; Not 0 for one with an arrow at the bottom.
HasBottomArrow = $D8

;; Not 0 as the mouse is on the arrow at the top.
ScrollsDown = $DA

;; Not 0 as the mouse is on the arrow at the bottom.
ScrollsUp = $DC

;; Not 0 while an item is drawn anew after scrolling, or a menu's frame without its items.
JustDraws = $DE

;; The tick at which a wait started.
StartTick = $E0

;; The highest place that the menu's top can go to by scrolling, or a flag for a pop-up menu with white space.
SpaceTop = $E2

;; The same for its bottom.
SpaceBottom = $E4

;; What <Apple2gsToolbox:GetFontInfo> stores, whose first word becomes the height of an item.
ItemHeight = $E6

;; The lines of an item below the base line of its text.
TextDescent = $E8

;; A pointer or a value for one routine.
WorkPointer = $EA

;; The rectangle that a menu may be drawn in: its top.
LimitTop = $EE

;; Its left side.
LimitLeft = $F0

;; Its bottom.
LimitBottom = $F2

;; Its right side.
LimitRight = $F4

; The Toolbox's calls that this code makes.

;; The number of the Toolbox's call <SetWAP>.
TOOL_SET_WAP = $0D01

;; The number of the Toolbox's call MessageCenter.
TOOL_MESSAGE_CENTER = $1501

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

;; The number of the Toolbox's call SetPurge.
TOOL_SET_PURGE = $2402

;; The number of the Toolbox's call PtrToHand.
TOOL_PTR_TO_HAND = $2802

;; The number of the Toolbox's call <GetTick>.
TOOL_GET_TICK = $2503

;; The number of the Toolbox's call <Apple2gsToolbox:GetAddress>.
TOOL_GET_ADDRESS = $0904

;; The number of the Toolbox's call <Apple2gsToolbox:SetColorTable>.
TOOL_SET_COLOR_TABLE = $0E04

;; The number of the Toolbox's call <Apple2gsToolbox:GetColorTable>.
TOOL_GET_COLOR_TABLE = $0F04

;; The number of the Toolbox's call <Apple2gsToolbox:SetSCB>.
TOOL_SET_SCB = $1204

;; The number of the Toolbox's call <Apple2gsToolbox:SetAllSCBs>.
TOOL_SET_ALL_SCBS = $1404

;; The number of the Toolbox's call <Apple2gsToolbox:GetMasterSCB>.
TOOL_GET_MASTER_SCB = $1704

;; The number of the Toolbox's call <Apple2gsToolbox:OpenPort>.
TOOL_OPEN_PORT = $1804

;; The number of the Toolbox's call <Apple2gsToolbox:ClosePort>.
TOOL_CLOSE_PORT = $1A04

;; The number of the Toolbox's call <Apple2gsToolbox:SetPort>.
TOOL_SET_PORT = $1B04

;; The number of the Toolbox's call <Apple2gsToolbox:GetPort>.
TOOL_GET_PORT = $1C04

;; The number of the Toolbox's call <Apple2gsToolbox:GetPortLoc>.
TOOL_GET_PORT_LOC = $1E04

;; The number of the Toolbox's call <Apple2gsToolbox:GetPortRect>.
TOOL_GET_PORT_RECT = $2004

;; The number of the Toolbox's call <Apple2gsToolbox:SetOrigin>.
TOOL_SET_ORIGIN = $2304

;; The number of the Toolbox's call <Apple2gsToolbox:ClipRect>.
TOOL_CLIP_RECT = $2604

;; The number of the Toolbox's call <Apple2gsToolbox:SetPenSize>.
TOOL_SET_PEN_SIZE = $2C04

;; The number of the Toolbox's call <Apple2gsToolbox:SetPenMode>.
TOOL_SET_PEN_MODE = $2E04

;; The number of the Toolbox's call <Apple2gsToolbox:SetPenPat>.
TOOL_SET_PEN_PAT = $3004

;; The number of the Toolbox's call <Apple2gsToolbox:SetPenMask>.
TOOL_SET_PEN_MASK = $3204

;; The number of the Toolbox's call <Apple2gsToolbox:SetBackPat>.
TOOL_SET_BACK_PAT = $3404

;; The number of the Toolbox's call <Apple2gsToolbox:PenNormal>.
TOOL_PEN_NORMAL = $3604

;; The number of the Toolbox's call <Apple2gsToolbox:SetSolidPenPat>.
TOOL_SET_SOLID_PEN_PAT = $3704

;; The number of the Toolbox's call <Apple2gsToolbox:MoveTo>.
TOOL_MOVE_TO = $3A04

;; The number of the Toolbox's call <Apple2gsToolbox:LineTo>.
TOOL_LINE_TO = $3C04

;; The number of the Toolbox's call <Apple2gsToolbox:OffsetRect>.
TOOL_OFFSET_RECT = $4B04

;; The number of the Toolbox's call <Apple2gsToolbox:InsetRect>.
TOOL_INSET_RECT = $4C04

;; The number of the Toolbox's call <Apple2gsToolbox:SectRect>.
TOOL_SECT_RECT = $4D04

;; The number of the Toolbox's call <Apple2gsToolbox:PtInRect>.
TOOL_PT_IN_RECT = $4F04

;; The number of the Toolbox's call <Apple2gsToolbox:FrameRect>.
TOOL_FRAME_RECT = $5304

;; The number of the Toolbox's call <Apple2gsToolbox:InvertRect>.
TOOL_INVERT_RECT = $5604

;; The number of the Toolbox's call <Apple2gsToolbox:FillRect>.
TOOL_FILL_RECT = $5704

;; The number of the Toolbox's call <Apple2gsToolbox:NewRgn>.
TOOL_NEW_RGN = $6704

;; The number of the Toolbox's call <Apple2gsToolbox:DisposeRgn>.
TOOL_DISPOSE_RGN = $6804

;; The number of the Toolbox's call <Apple2gsToolbox:RectRgn>.
TOOL_RECT_RGN = $6C04

;; The number of the Toolbox's call <Apple2gsToolbox:ScrollRect>.
TOOL_SCROLL_RECT = $7E04

;; The number of the Toolbox's call <Apple2gsToolbox:LocalToGlobal>.
TOOL_LOCAL_TO_GLOBAL = $8404

;; The number of the Toolbox's call <Apple2gsToolbox:GlobalToLocal>.
TOOL_GLOBAL_TO_LOCAL = $8504

;; The number of the Toolbox's call <Apple2gsToolbox:HideCursor>.
TOOL_HIDE_CURSOR = $9004

;; The number of the Toolbox's call <Apple2gsToolbox:ShowCursor>.
TOOL_SHOW_CURSOR = $9104

;; The number of the Toolbox's call <Apple2gsToolbox:GetFontInfo>.
TOOL_GET_FONT_INFO = $9604

;; The number of the Toolbox's call <Apple2gsToolbox:SetTextFace>.
TOOL_SET_TEXT_FACE = $9A04

;; The number of the Toolbox's call <Apple2gsToolbox:GetTextFace>.
TOOL_GET_TEXT_FACE = $9B04

;; The number of the Toolbox's call <Apple2gsToolbox:SetTextMode>.
TOOL_SET_TEXT_MODE = $9C04

;; The number of the Toolbox's call <Apple2gsToolbox:GetTextMode>.
TOOL_GET_TEXT_MODE = $9D04

;; The number of the Toolbox's call <Apple2gsToolbox:SetForeColor>.
TOOL_SET_FORE_COLOR = $A004

;; The number of the Toolbox's call <Apple2gsToolbox:GetForeColor>.
TOOL_GET_FORE_COLOR = $A104

;; The number of the Toolbox's call <Apple2gsToolbox:DrawString>.
TOOL_DRAW_STRING = $A504

;; The number of the Toolbox's call <Apple2gsToolbox:CharWidth>.
TOOL_CHAR_WIDTH = $A804

;; The number of the Toolbox's call <Apple2gsToolbox:StringWidth>.
TOOL_STRING_WIDTH = $A904

;; The number of the Toolbox's call <Apple2gsToolbox:SetClipHandle>.
TOOL_SET_CLIP_HANDLE = $C604

;; The number of the Toolbox's call <Apple2gsToolbox:GetClipHandle>.
TOOL_GET_CLIP_HANDLE = $C704

;; The number of the Toolbox's call <Apple2gsToolbox:GetVisHandle>.
TOOL_GET_VIS_HANDLE = $C904

;; The number of the Toolbox's call <Apple2gsToolbox:PPToPort>.
TOOL_PP_TO_PORT = $D604

;; The number of the Toolbox's call <GetNextEvent>.
TOOL_GET_NEXT_EVENT = $0A06

;; The number of the Toolbox's call <GetMouse>.
TOOL_GET_MOUSE = $0C06

;; The number of the Toolbox's call <WaitMouseUp>.
TOOL_WAIT_MOUSE_UP = $0F06

;; The number of the Toolbox's call <Multiply>.
TOOL_MULTIPLY = $090B

;; The number of the Toolbox's call <Dec2Int>.
TOOL_DEC2_INT = $280B

;; The number of the Toolbox's call Desktop.
TOOL_DESKTOP = $0C0E

;; The number of the Toolbox's call <RefreshDesktop>.
TOOL_REFRESH_DESKTOP = $390E

;; The number of the Toolbox's call <InvalRect>.
TOOL_INVAL_RECT = $3A0E

;; The number of the Toolbox's call <StartDrawing>.
TOOL_START_DRAWING = $4D0E

;; The number of the Toolbox's call <MenuKey>.
TOOL_MENU_KEY = $090F

;; The number of the Toolbox's call <GetMenuBar>.
TOOL_GET_MENU_BAR = $0A0F

;; The number of the Toolbox's call <NewMenuBar>.
TOOL_NEW_MENU_BAR = $150F

;; The number of the Toolbox's call <GetMenuMgrPort>.
TOOL_GET_MENU_MGR_PORT = $1B0F

;; The number of the Toolbox's call <CalcMenuSize>.
TOOL_CALC_MENU_SIZE = $1C0F

;; The number of the Toolbox's call <GetMItem>.
TOOL_GET_M_ITEM = $250F

;; The number of the Toolbox's call <SetMItemFlag>.
TOOL_SET_M_ITEM_FLAG = $260F

;; The number of the Toolbox's call <GetMItemFlag>.
TOOL_GET_M_ITEM_FLAG = $270F

;; The number of the Toolbox's call <DrawMenuBar>.
TOOL_DRAW_MENU_BAR = $2A0F

;; The number of the Toolbox's call <HiliteMenu>.
TOOL_HILITE_MENU = $2C0F

;; The number of the Toolbox's call <NewMenu>.
TOOL_NEW_MENU = $2D0F

;; The number of the Toolbox's call <InitPalette>.
TOOL_INIT_PALETTE = $2F0F

;; The number of the Toolbox's call <GetMItemStyle>.
TOOL_GET_M_ITEM_STYLE = $360F

;; The number of the Toolbox's call <SetMenuBar>.
TOOL_SET_MENU_BAR = $390F

;; The number of the Toolbox's call <PopUpMenuSelect>.
TOOL_POP_UP_MENU_SELECT = $3C0F

;; The number of the Toolbox's call <NewMenu2>.
TOOL_NEW_MENU2 = $3E0F

;; The number of the Toolbox's call <GetTitleOfMenu>.
TOOL_GET_TITLE_OF_MENU = $440F

;; The number of the Toolbox's call <SetCtlValue>.
TOOL_SET_CTL_VALUE = $1910

;; The number of the Toolbox's call <CMLoadResource>.
TOOL_CM_LOAD_RESOURCE = $3210

;; The number of the Toolbox's call <CMReleaseResource>.
TOOL_CM_RELEASE_RESOURCE = $3310

;; The number of the Toolbox's call SpecialRect.
TOOL_SPECIAL_RECT = $0C12
