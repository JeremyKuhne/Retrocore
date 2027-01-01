; rom: $554A-$901F sha256=9700f7439d5f090ff215ca63ee6c5c5007bf7dd4a2323e1d8db49c1fc69c8056
; bank: $FD
; a16: $5667-$569E
; a16: $56D3-$901E
; i16: $5670-$9000
; data: $554A-$5665
; data: $574B-$576E
; data: $59BD-$59C2
; data: $5B0B-$5B10
; data: $5E51-$5E56
; data: $6FD4-$6FDF
; data: $792C-$7931
; data: $7A3D-$7A42
; data: $7B1D-$7B22
; data: $7FA6-$7FC5
; data: $816E-$8546
; data: $85AC-$85D3
; data: $8D4E-$8F63
;; The names of the Apple IIgs's MenuManager, ROM 03, $554A-$901F
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu W65C816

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

;; The type of a message for <NewMenuBar>, which the *Toolbox Reference* doesn't have.
MESSAGE_HOT_LINES = 4

;; Asks for the ID of an item.
MENU_MESSAGE_GET_ID = 5

;; The Control Manager's message that <PopUpDefinition> takes for one that it doesn't know.
MESSAGE_THUMB = 6

;; The item has no height. The *Toolbox Reference* doesn't have this bit.
ITEM_FLAG_HIDDEN = 8

;; Asks for the size of the control's record.
MESSAGE_RECORD_SIZE = 12

;; Return.
KEY_RETURN = 13

;; The place of the control's value. In the menu bar of the screen it is the number of lines at the top in which the
;; mouse opens a menu without its button.
MENU_BAR_VALUE = 18

;; The title is highlighted by exchanging its colors.
MENU_FLAG_XOR = 32

;; The menu has white space for scrolling.
POP_UP_TYPE_2 = 64

;; The part of the control that the mouse can be in.
POP_UP_PART = 160

;; The mouse is at the near part of the arrow, and the menu scrolls slowly.
SCROLL_WAITS = 2048

;; The number of the Toolbox's call NewHandle.
TOOL_NEW_HANDLE = 2306

;; The number of the Toolbox's call SpecialRect.
TOOL_SPECIAL_RECT = 3090

;; The number of the Toolbox's call `SetWAP`.
TOOL_SET_WAP = 3329

;; The error for a tool set that is active already: menuStarted.
ERROR_MENU_STARTED = 3841

;; The error for an item that isn't there: menuItemNotFound.
ERROR_ITEM_NOT_FOUND = 3842

;; The number of the Toolbox's call DisposeHandle.
TOOL_DISPOSE_HANDLE = 4098

;; The number of the Toolbox's call MessageCenter.
TOOL_MESSAGE_CENTER = 5377

;; The number of the Toolbox's call GetHandleSize.
TOOL_GET_HANDLE_SIZE = 6146

;; A block that is never moved.
ATTRIBUTE_FIXED = 16384

;; The bit of an item for one that is disabled.
ITEM_IS_DISABLED = 16384

;; The attribute of a block that can't be moved.
ATTRIBUTE_LOCKED = 32768

;; The bit of an item in a message that has it be highlighted, and of a title that has its colors be exchanged.
HIGHLIGHTED = 32768

;; Says for a word of <MenuPointerValues> or <MenuPointerPlaces> that it is a place in the direct page, not in the
;; tool set's block.
POINTER_IN_PAGE = 32768

;; The first item is in sight now, and takes the place of the arrow at the top.
SCROLL_DROPS_TOP = 32768

;; The bank that the code runs in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = 16580608

;; The pointer to the tool set's own block.
MenuBlock = $00

.scope PushLongAt

;; The place that X counts from.
LongWord = $00

.endscope

.scope CreateBar

;; The pointer to the menu bar's record.
Bar = $01

.endscope

.scope DrawMenuTitle

;; The colors.
TitleColors = $01

.endscope

.scope EndWithBytes

;; The bytes of the parameters.
Bytes = $01

.endscope

.scope ExchangeScreen

;; The screen's pixels at the left end of the last line.
BottomLeft = $01

.endscope

.scope FindTitleEdges

;; The left side of the next title.
Edge = $01

.endscope

.scope FixMenuBar

;; The title's width.
Width = $01

.endscope

.scope KeepPortPart

;; The pointer to the port.
PortPointer = $01

.endscope

.scope LimitMenuLeft

;; The limit.
Limit = $01

.endscope

.scope LookForMenu

;; X at the entry.
Kind = $01

.endscope

.scope ParseLine

;; X at the entry.
Stores = $01

.endscope

.scope PopUpDefinition

;; The pointer to the menu's record.
PopUpPointer = $01

.endscope

.scope PushVariable

;; The place.
Place = $01

.endscope

.scope SetItemStyle

;; The style.
TextStyle = $01

.endscope

.scope SetMItemStyle

;; The style as flags.
Flags = $01

.endscope

.scope SpreadHighColor

;; The color.
Color = $01

.endscope

.scope DrawLineAcross

;; The line, with the right side on the stack.
LineRow = $03

.endscope

.scope DrawMenuTitle continued

;; The same with a word on the stack.
TitleColorsKept = $03

.endscope

.scope EndWithBytes continued

;; Their start.
ReturnLow = $03

.endscope

.scope ExchangeScreen continued

;; Those at the right end of the fourth line.
CornerRow3 = $03

.endscope

.scope FindTitleEdges continued

;; The menu's ID.
MenuNumber = $03

.endscope

.scope LookForMenu continued

;; The menu's ID.
MenuNumber = $03

.endscope


;; What <MenuGlobal> sets: bit 0 has a disabled item be highlighted.
GlobalFlags = $04

.scope CreateBar continued

;; The handle of the template, or 0.
TemplateHandle = $05

.endscope

.scope DrawLineAcross continued

;; The right side.
LineEnd = $05

.endscope

.scope DrawMenuItem

;; Not 0 for a highlighted item, below a pointer.
IsHighlighted = $05

.endscope

.scope DrawMenuTitle continued

;; The same with a pointer on the stack.
TitleColorsBelow = $05

.endscope

.scope EndWithBytes continued

;; Their middle.
ReturnMiddle = $05

.endscope

.scope ExchangeScreen continued

;; The third line.
CornerRow2 = $05

.endscope

.scope KeepPortPart continued

;; The port's words.
KeptPart = $05

.endscope

.scope PopUpDefinition continued

;; The pointer to the control's record.
ControlPointer = $05

.endscope

.scope RestorePortPart

;; The pointer to the port.
PortPointer = $05

.endscope


;; The program's user ID.
MenuUser = $06

.scope EndWithBytes continued

;; The end of the two return addresses.
ReturnHigh = $07

.endscope

.scope ExchangeScreen continued

;; The second line.
CornerRow1 = $07

.endscope

.scope GetPopUpDefProc

;; The caller's result.
Procedure = $07

.endscope

.scope MenuStartUp

;; The direct page for the tool set.
ProgramPage = $07

.endscope

.scope MenuStatus

;; The caller's result.
Result = $07

.endscope

.scope MenuVersion

;; The caller's result.
Result = $07

.endscope


;; The handle of the system menu bar.
SystemBar = $08

.scope CreateBar continued

;; The number of its resource, or 0.
ResourceNumber = $09

.endscope

.scope ExchangeScreen continued

;; The first line.
CornerRow0 = $09

.endscope

.scope MenuRefresh

;; A byte of the return address, and three of the parameter.
Misplaced = $09

.endscope

.scope PopUpDefinition continued

;; A rectangle: its top.
BoxTop = $09

.endscope

.scope RestorePortPart continued

;; The port's words.
KeptPart = $09

.endscope

.scope CalcMenuSize

;; The menu's ID.
MenuNumber = $0A

.endscope

.scope CountMItems

;; The menu's ID.
MenuNumber = $0A

.endscope

.scope CreateMenu

;; The reference to the template.
Reference = $0A

.endscope

.scope DeleteMItem

;; The item's ID.
ItemNumber = $0A

.endscope

.scope DeleteMenu

;; The menu's ID.
MenuNumber = $0A

.endscope

.scope FixMenuBar continued

;; The bar's height, for the caller.
Result = $0A

.endscope

.scope GetBarColors

;; The colors, those of what is selected in the high byte.
ResultColors = $0A

.endscope

.scope GetMHandle

;; The menu's ID.
MenuNumber = $0A

.endscope

.scope GetMItem

;; The item's ID.
ItemNumber = $0A

.endscope

.scope GetMItemFlag

;; The item's ID.
ItemNumber = $0A

.endscope

.scope GetMItemMark

;; The item's ID.
ItemNumber = $0A

.endscope

.scope GetMItemStyle

;; The item's ID.
ItemNumber = $0A

.endscope

.scope GetMTitleStart

;; The columns.
Result = $0A

.endscope

.scope GetMTitleWidth

;; The menu's ID.
MenuNumber = $0A

.endscope

.scope GetMenuBar

;; The handle.
Result = $0A

.endscope

.scope GetMenuFlag

;; The menu's ID.
MenuNumber = $0A

.endscope

.scope GetMenuTitle

;; The menu's ID.
MenuNumber = $0A

.endscope

.scope GetSysBar

;; The handle.
Result = $0A

.endscope

.scope GetTitleOfMenu

;; The menu's handle.
Subject = $0A

.endscope

.scope HiliteMenu

;; The menu's ID.
MenuNumber = $0A

.endscope

.scope InsertMenu

;; The ID of the menu before the place, or 0.
InsertAfter = $0A

.endscope

.scope MenuGlobal

;; The bits to set, or with bit 15 the bits to keep. The result has all flags.
Flags = $0A

.endscope

.scope NewMenuBar

;; The pointer to the window, or 0.
Owner = $0A

.endscope

.scope PopUpMenuSelect

;; The menu's handle.
Subject = $0A

.endscope

.scope SetBarColors

;; The outline's color.
NewOutline = $0A

.endscope

.scope SetMItem2

;; The item's ID.
ItemNumber = $0A

.endscope

.scope SetMItem

;; The item's ID.
ItemNumber = $0A

.endscope

.scope SetMItemBlink

;; The number.
Times = $0A

.endscope

.scope SetMItemFlag

;; The item's ID.
ItemNumber = $0A

.endscope

.scope SetMItemID

;; The item's ID.
ItemNumber = $0A

.endscope

.scope SetMItemMark

;; The item's ID.
ItemNumber = $0A

.endscope

.scope SetMItemName2

;; The item's ID.
ItemNumber = $0A

.endscope

.scope SetMItemName

;; The item's ID.
ItemNumber = $0A

.endscope

.scope SetMTitleStart

;; The columns, up to 127.
Columns = $0A

.endscope

.scope SetMTitleWidth

;; The menu's ID.
MenuNumber = $0A

.endscope

.scope SetMenuFlag

;; The menu's ID.
MenuNumber = $0A

.endscope

.scope SetMenuID

;; The menu's ID.
MenuNumber = $0A

.endscope

.scope SetMenuTitle2

;; The menu's ID.
MenuNumber = $0A

.endscope

.scope SetMenuTitle

;; The menu's ID.
MenuNumber = $0A

.endscope

.scope SetSysBar

;; The menu bar's handle.
BarReference = $0A

.endscope

.scope PopUpDefinition continued

;; Its left side.
BoxLeft = $0B

.endscope

.scope CalcMenuSize continued

;; The height.
NewHeight = $0C

.endscope

.scope CheckMItem

;; Not 0 for a check mark.
IsChecked = $0C

.endscope

.scope CountMItems continued

;; The number.
Result = $0C

.endscope

.scope DisposeMenu

;; The menu's handle: its high word, and after a push its low word.
Subject = $0C

.endscope

.scope EnableMItem

;; The item's ID, with a word on the stack.
ItemNumber = $0C

.endscope

.scope GetBarColors continued

;; The outline's color.
ResultOutline = $0C

.endscope

.scope GetMHandle continued

;; The handle.
Result = $0C

.endscope

.scope GetMItem continued

;; The reference.
Result = $0C

.endscope

.scope GetMItemFlag continued

;; The flags.
Result = $0C

.endscope

.scope GetMItemMark continued

;; The character.
Result = $0C

.endscope

.scope GetMItemStyle continued

;; The style.
Result = $0C

.endscope

.scope GetMTitleWidth continued

;; The width.
Result = $0C

.endscope

.scope GetMenuFlag continued

;; The flags.
Result = $0C

.endscope

.scope GetMenuTitle continued

;; The reference.
Result = $0C

.endscope

.scope HiliteMenu continued

;; 0 for the title as usual, or another number to highlight it. With <HIGHLIGHTED>, only the colors of a title
;; with <MENU_FLAG_XOR> are exchanged, and <HIGHLIGHTED> alone is 0 for the others.
Highlight = $0C

.endscope

.scope InsertMenu continued

;; The menu's handle.
NewMenuHandle = $0C

.endscope


;; The rectangle of an item: its top.
ItemTop = $0C

.scope MenuGlobal continued

;; The caller's result.
Result = $0C

.endscope

.scope MenuStartUp continued

;; The program's user ID.
ProgramUser = $0C

.endscope

.scope OpenItemGap

;; The menu's ID, 0 for the first.
MenuNumber = $0C

.endscope

.scope ParseMenu

;; The pointer to the text, as the call <NewMenu> has it.
Text = $0C

.endscope

.scope SetBarColors continued

;; The colors of what is selected.
NewSelected = $0C

.endscope

.scope SetMItem2 continued

;; The reference to the template.
Template = $0C

.endscope

.scope SetMItem continued

;; The pointer to the text.
ItemText = $0C

.endscope

.scope SetMItemFlag continued

;; The bits to set, or with bit 15 the bits to keep.
NewFlags = $0C

.endscope

.scope SetMItemID continued

;; The new one.
NewNumber = $0C

.endscope

.scope SetMItemMark continued

;; The character.
NewMark = $0C

.endscope

.scope SetMItemName2 continued

;; The reference to the title.
TitleReference = $0C

.endscope

.scope SetMItemName continued

;; The pointer to the title.
TitleReference = $0C

.endscope

.scope SetMItemStyle continued

;; The style, and with a word on the stack the item's ID.
NewStyle = $0C

.endscope

.scope SetMTitleWidth continued

;; The width.
NewWidth = $0C

.endscope

.scope SetMenuFlag continued

;; The bits to set, or with bit 15 the bits to keep.
NewFlags = $0C

.endscope

.scope SetMenuID continued

;; The new one.
NewNumber = $0C

.endscope

.scope SetMenuTitle2 continued

;; The reference to the title.
TitleReference = $0C

.endscope

.scope SetMenuTitle continued

;; The pointer to the title.
TitleReference = $0C

.endscope

.scope TakeBarParameter

;; The call's parameter, behind this routine's return address.
BarReference = $0C

.endscope

.scope TakeNewItem

;; The reference to the template.
Template = $0C

.endscope

.scope CreateBar continued

;; The place in the template of the next menu's reference.
TemplatePlace = $0D

.endscope

.scope PopUpDefinition continued

;; Its bottom.
BoxBottom = $0D

.endscope

.scope CalcMenuSize continued

;; The width.
NewWidth = $0E

.endscope

.scope GetTitleOfMenu continued

;; The pointer to the title.
Result = $0E

.endscope

.scope InsertMItem2

;; The reference to the template.
Template = $0E

.endscope

.scope InsertMItem

;; The pointer to the text.
ItemText = $0E

.endscope


;; Its left side.
ItemLeft = $0E

.scope NewMenu2

;; The kind of the reference to the template: 0 for a pointer, 1 for a handle, 2 for a resource.
Kind = $0E

.endscope

.scope NewMenu

;; The menu's handle.
Result = $0E

.endscope

.scope NewMenuBar continued

;; The menu bar's handle.
Result = $0E

.endscope

.scope OpenItemGap continued

;; The ID of the item before the place, 0 for the start, $FFFF for the end.
InsertAfter = $0E

.endscope

.scope SetBarColors continued

;; Those of what isn't.
NewNormal = $0E

.endscope

.scope CreateBar continued

;; The place in the record for the next menu's handle.
BarPlace = $0F

.endscope

.scope PopUpDefinition continued

;; Its right side.
BoxRight = $0F

.endscope

.scope CreateMenu continued

;; The menu's handle, for the caller.
Result = $10

.endscope


;; Its bottom.
ItemBottom = $10

.scope LoadTaskRecord

;; The call's parameter, behind this routine's return address.
RecordReference = $10

.endscope

.scope OpenItemGap continued

;; The same with a word on the stack.
InsertAfterBelow = $10

.endscope

.scope PopUpMenuSelect continued

;; <POP_UP_TYPE_2>, with a word on the stack.
Flags = $10

.endscope

.scope SetMItem2 continued

;; Its kind.
Kind = $10

.endscope

.scope SetMItemName2 continued

;; Its kind.
Kind = $10

.endscope

.scope SetMenuTitle2 continued

;; Its kind.
Kind = $10

.endscope

.scope CreateBar continued

;; The bytes for the handles.
MenuBytes = $11

.endscope

.scope PopUpDefinition continued

;; The pointer to the color table.
ColorPointer = $11

;; What <Apple2gsToolbox:GetFontInfo> stores: the lines above the base line.
FontAscent = $11

.endscope

.scope UsePopUpMenu

;; The return address.
KeptReturn = $11

.endscope

.scope InsertMItem2 continued

;; The kind of the reference.
Kind = $12

.endscope


;; Its right side.
ItemRight = $12

.scope PopUpMenuSelect continued

;; The top of the current item, on the screen.
CurrentTop = $12

.endscope

.scope PopUpDefinition continued

;; The lines below it.
FontDescent = $13

.endscope


;; The pointer to the current menu bar's record, while it is locked.
BarPointer = $14

.scope PopUpMenuSelect continued

;; The left side of the menu, on the screen.
CurrentLeft = $14

.endscope

.scope PopUpDefinition continued

;; The handle of the block with the item's title while it is locked, or 0.
TitleHandle = $15

.endscope

.scope PopUpMenuSelect continued

;; The ID of the current item, or 0.
Selection = $16

.endscope


;; The handle of the current menu bar.
BarHandle = $18

.scope PopUpMenuSelect continued

;; The ID of the item that was chosen, or 0.
Result = $18

.endscope

.scope PopUpDefinition continued

;; The pointer to the title of the item.
ItemString = $19

.endscope

.scope CreateBar continued

;; The pointer to the window, or 0.
Owner = $1C

.endscope


;; The pointer to a menu's record.
MenuPointer = $1C

.scope PopUpDefinition continued

;; Not 0 for a screen of 640 columns, or the ID of the item that was chosen.
ModeOrItem = $1D

.endscope

.scope CreateBar continued

;; The reference to the template, and then the pointer to it.
Reference = $20

.endscope


;; The menu's handle.
MenuHandle = $20

.scope PopUpDefinition continued

;; The caller's return address.
ReturnAddress = $22

.endscope

.scope CreateBar continued

;; The kind of the reference, and then of those to the menus.
Kind = $24

.endscope


;; The pointer to the record of an item in the menu.
ItemPointer = $24

.scope PopUpDefinition continued

;; The control's handle.
ControlHandle = $25

.endscope

.scope CreateBar continued

;; The menu bar's handle.
Result = $26

.endscope

.scope ExchangeScreen continued

;; The rectangle's top, or 0 for one above the screen.
FirstRow = $28

.endscope


;; A pointer for one routine, most often to a title.
StringPointer = $28

.scope PopUpDefinition continued

;; The long word that goes with the message, such as the pointer to the template.
Argument = $29

.endscope

.scope ExchangeScreen continued

;; The rectangle's left side, or 0.
FirstColumn = $2A

.endscope

.scope PopUpDefinition continued

;; Where the return address goes: over the parameters.
ReturnPlace = $2C

.endscope


;; A pointer to what is copied: an item's template, or the bytes behind a gap.
SourcePointer = $2C

.scope PopUpDefinition continued

;; The message.
Message = $2D

;; The result.
Result = $2F

.endscope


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

.scope ScrollMenu

;; The number of the item to draw, with the bits from <SCROLL_DROPS_TOP> to <SCROLL_WAITS>.
NewItem = $50

.endscope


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

.scope ChangeDesktopRegion

;; The handle of the region of the menu bar.
BarRegion = $EA

.endscope

.scope CountMItems continued

;; The number so far.
ItemCount = $EA

.endscope

.scope ExchangeAndDraw

;; The pointer to the color table.
ColorPointer = $EA

.endscope

.scope ExchangeScreen continued

;; Pixels from the block, or an address on the screen.
Pixels = $EA

.endscope

.scope FindItem

;; The ID.
ItemNumber = $EA

.endscope

.scope FindItemByKey

;; The place of the character in an item's record.
KeyPlace = $EA

.endscope

.scope FixMenuBar continued

;; The pointer to the title.
TitlePointer = $EA

.endscope

.scope ForgetMenuImage

;; The handle of the cache, and the pointer to it.
CachePointer = $EA

.endscope

.scope GrowIntoSpace

;; The number of items that aren't in sight at the top.
HiddenAbove = $EA

.endscope

.scope LoadTaskRecord continued

;; The pointer to the task record.
EventPointer = $EA

.endscope

.scope MakeLogo

;; The pointer to the pixels.
LogoPointer = $EA

.endscope

.scope MenuStartUp continued

;; The place in the table.
KeptIndex = $EA

.endscope

.scope NewMenu continued

;; The bytes of the menu's record.
RecordSize = $EA

.endscope

.scope NewMenuBar continued

;; A handle, and the pointer to its block.
Message = $EA

.endscope

.scope NewSavedBlock

;; The bytes of a line.
LineBytes = $EA

.endscope

.scope OpenItemGap continued

;; The number of bytes, and then the size of the record.
AddedBytes = $EA

.endscope

.scope OpenMenuScreen

;; The handle of the region of the menu bar.
BarRegion = $EA

.endscope

.scope ParseMenu continued

;; The bytes of the menu's record.
RecordSize = $EA

.endscope

.scope PutScreenBack

;; Pixels from the block.
Pixels = $EA

.endscope

.scope SetBarColors continued

;; The pointer to the color table.
ColorPointer = $EA

.endscope

.scope SetMItem2 continued

;; The pointer to the template.
TemplatePointer = $EA

.endscope

.scope TakeBarColors

;; The pointer to the color table.
ColorPointer = $EA

.endscope


;; A pointer or a value for one routine.
WorkPointer = $EA

.scope ExchangeScreen continued

;; Pixels from the screen, or a column.
ScreenPixels = $EC

.endscope

.scope GrowIntoSpace continued

;; The number at the bottom.
HiddenBelow = $EC

.endscope

.scope NewSavedBlock continued

;; The number of lines.
SavedLines = $EC

.endscope

.scope OpenGap

;; The bytes of the gap.
GapBytes = $EC

.endscope

.scope ParseMenu continued

;; The pointer to the text again, which nothing uses.
TextStart = $EC

.endscope

.scope PutScreenBack continued

;; Pixels from the screen.
ScreenPixels = $EC

.endscope

.scope CreateMenu continued

;; The handle of the template, or 0.
TemplateHandle = $EE

.endscope

.scope DrawItems

;; How many items are left.
ItemsLeft = $EE

.endscope

.scope ExchangeScreen continued

;; The pixels of the first word that are in the rectangle.
LeftMask = $EE

.endscope

.scope FindItemByKey continued

;; The key's character.
PressedKey = $EE

.endscope


;; The rectangle that a menu may be drawn in: its top.
LimitTop = $EE

.scope MakeLogo continued

;; Two bytes of the color.
Background = $EE

.endscope

.scope NewMenu2 continued

;; The handle of the template, or 0.
TemplateHandle = $EE

.endscope

.scope PutScreenBack continued

;; The address of the line on the screen.
LinePlace = $EE

.endscope

.scope TakeNewItem continued

;; The kind of the reference to the title.
TitleKind = $EE

.endscope

.scope ExchangeScreen continued

;; The pixels of the last word that are in it, and later those of a corner.
RightMask = $F0

.endscope

.scope KeepMenuColors

;; The first pair.
KeptNormal = $F0

.endscope


;; Its left side.
LimitLeft = $F0

.scope MakeLogo continued

;; The address of the pixels that keep the background.
MaskPlace = $F0

.endscope

.scope ParseMenu continued

;; The first character of the title's line, which nothing uses.
TitleSign = $F0

.endscope

.scope CreateMenu continued

;; The pointer to it.
TemplatePointer = $F2

.endscope

.scope ExchangeScreen continued

;; The pixels of the first word that aren't.
LeftOutside = $F2

.endscope

.scope KeepMenuColors continued

;; The second pair.
KeptSelected = $F2

.endscope


;; Its bottom.
LimitBottom = $F2

.scope MakeLogo continued

;; The address of the pixels with the apple's color.
ColorPlace = $F2

.endscope

.scope ParseMenu continued

;; The first character of the first item's line. A line that starts with another ends the menu.
ItemSign = $F2

.endscope

.scope PutScreenBack continued

;; How many lines are left.
LinesLeft = $F2

.endscope

.scope ExchangeScreen continued

;; The pixels of the last word that aren't.
RightOutside = $F4

.endscope

.scope KeepMenuColors continued

;; The outline's color.
KeptOutline = $F4

.endscope


;; Its right side.
LimitRight = $F4

.scope ParseLine continued

;; The character of the mark.
Mark = $F4

.endscope

.scope PutScreenBack continued

;; The bytes of a line less 2.
LineBytes = $F4

.endscope

.scope CreateMenu continued

;; The number of its resource, or 0.
ResourceNumber = $F6

.endscope

.scope ExchangeScreen continued

;; The address of the line on the screen.
LinePlace = $F6

.endscope

.scope NewMenu2 continued

;; The number of its resource, or 0.
ResourceNumber = $F6

.endscope

.scope ParseLine continued

;; The key's two characters.
Keys = $F6

.endscope

.scope PutScreenBack continued

;; The pointer to the block.
SavedPointer = $F6

.endscope

.scope ExchangeScreen continued

;; The bytes of a line less 2.
LineBytes = $F8

.endscope

.scope ParseLine continued

;; The flags.
Flags = $F8

.endscope

.scope ParseMenu continued

;; The flags of the line.
Flags = $F8

.endscope

.scope CreateMenu continued

;; The number of items, and later the place in the menu for the next one.
ItemCount = $FA

.endscope

.scope ExchangeScreen continued

;; How many lines are left.
LinesLeft = $FA

.endscope

.scope ParseLine continued

;; The length of the title.
TitleLength = $FA

.endscope

.scope CreateMenu continued

;; The place in the template of the next item's reference.
TemplatePlace = $FC

.endscope

.scope ExchangeScreen continued

;; The pointer to the block.
SavedPointer = $FC

.endscope

.scope ParseLine continued

;; The bytes of the line.
LineLength = $FC

.endscope

.scope ParseMenu continued

;; The bytes of the line.
LineLength = $FC

.endscope

.scope CreateMenu continued

;; The bytes of the menu's record.
RecordSize = $FE

.endscope


;; The vector that goes to a function of a system tool set. A program calls it with the function's number in X, whose
;; low byte is the tool set's.
ToolDispatcher = $E10000

;; The vector that makes the system busy, so that the Scheduler puts its tasks off.
IncrementBusyVector = $E10064

;; The vector that ends what <IncrementBusyVector> began.
DecrementBusyVector = $E10068

;; The functions of the tool set, for the Tool Locator: the count and the address before each.
MenuFunctions = $FD554A

;; The call $3D0F, which the *Toolbox Reference* doesn't have: does nothing.
UnusedMenuCall = $FD5666

;; MenuStartUp: takes a direct page, makes the tool set's block and the system menu bar, and draws the bar.
;;
;; Nothing looks at an error of <TOOL_NEW_HANDLE>. An active tool set gives <ERROR_MENU_STARTED>.
;; In: A = the tool set's work area, 0 if it hasn't started
;; Out: A = 0 or the error, carry = set with one
MenuStartUp = $FD5667

;; The pointers that <MenuStartUp> stores: a place in the tool set's block, or one in the direct page with
;; <POINTER_IN_PAGE>.
MenuPointerValues = $FD574B

;; Where they go. Only the last one is used: the others are the parameters for painting pixels in <UnusedPaint>.
MenuPointerPlaces = $FD575D

;; MenuStatus: puts a number that isn't 0 in the caller's result for an active tool set, and goes on in
;; <MenuBootInit>.
;; In: A = the tool set's work area, 0 if it hasn't started
;; Out: A = 0, carry = clear
MenuStatus = $FD576F

;; <MenuBootInit>, and the end of calls that don't use the direct page.
;; Out: A = 0, carry = clear
MenuBootInit = $FD5777

;; MenuReset: takes the tool set's work area away.
;; Out: A = 0, carry = clear
MenuReset = $FD577C

;; MenuShutDown: frees the menus of the system menu bar, the bar and the tool set's block.
;;
;; The caches of the menus aren't freed.
;; In: A = the tool set's work area, 0 if it hasn't started
;; Out: A = 0, carry = clear
MenuShutDown = $FD5782

;; MenuNewRes: has the tool set use the screen's new resolution, and draws the system menu bar again.
;;
;; For a bar that isn't visible, the desktop and the colors of the lines stay as they are, and nothing is drawn.
;; Out: A = 0, carry = clear
MenuNewRes = $FD57EB

;; MenuGlobal: sets or clears bits of the tool set's flags, and gives the flags.
;; Out: A = 0, carry = clear
MenuGlobal = $FD582F

;; Opens the tool set's port and takes the screen's width, the colors' mode and the size of the text for the
;; resolution. If <WorkFlag> is 0, the colors of the lines are set and the desktop loses the menu bar's place.
OpenMenuScreen = $FD5843

;; InitPalette: has lines 2 to 9 of the screen have the color tables 1 to 6, whose color 1 makes the stripes of
;; the apple in the menu bar.
;; Out: A = 0, carry = clear
InitPalette = $FD592E

;; MenuVersion: gives the tool set's version.
;; Out: A = 0, carry = clear
MenuVersion = $FD5994

;; GetMenuMgrPort: gives the pointer to the tool set's port.
;; Out: A = 0, carry = clear
GetMenuMgrPort = $FD599C

;; NewMenu2: makes a menu from a template.
NewMenu2 = $FD59AB

;; Where <CreateMenu> starts for each kind of reference.
MenuTemplateKinds = $FD59BD

;; Makes the menu for <NewMenu2>, and ends the call.
;; Out: A = 0, carry = clear
CreateMenu = $FD59C3

;; Copies the template of an item to a menu's record.
;; In: A = the kind of the reference in <SourcePointer>, Y = the item's place in the record
CopyItem = $FD5B04

;; Where <TakeItemTemplate> starts for each kind of reference.
ItemTemplateKinds = $FD5B0B

;; Copies the 12 bytes of the item from the template at <SourcePointer> to the menu's record at the place <WorkItem>.
TakeItemTemplate = $FD5B11

;; The call $440F, which the *Toolbox Reference* doesn't have: gives the pointer to the title of the menu whose handle
;; the caller gives.
;; Out: A = 0, carry = clear
GetTitleOfMenu = $FD5B45

;; Gives the pointer to the item's title.
;; Out: A = the low word of the pointer, X = its high word
LoadItemTitle = $FD5B64

;; Gives the pointer to the menu's title.
;; Out: A = the low word of the pointer, X = its high word
LoadMenuTitle = $FD5B89

;; Loads a resource, and releases it at once, so that its block stays only as long as the Memory Manager doesn't need
;; the place.
;; In: A = the low word of its number, X = the high word, Y = its type
;; Out: A = the low word of its handle, X = the high word
LoadAndRelease = $FD5BC4

;; NewMenu: makes a menu from a text, whose lines are the title and the items.
;;
;; <ParseMenu> reads the text twice: for the size of the record, and to fill it.
;; Out: A = 0, carry = clear
NewMenu = $FD5BE5

;; Reads the text of <NewMenu>, whose lines end with a carriage return or a 0. The first byte of a line tells an item
;; from the line that ends the menu.
;; In: X = 0 for the size of the record, and 1 to fill it
ParseMenu = $FD5C20

;; Reads a line of the text of <NewMenu>: the title of a menu or an item, and what follows a backslash.
;;
;; The characters behind the backslash are * with the key's two characters, C with the mark, N with a decimal ID, H
;; with an ID of two bytes, D for disabled, X for the exchange of colors (which is on already, and goes off), V for
;; the line below, and B, I, U, O and S for the styles.
;; In: X = 0 to only read the line, and else to store the title's length in place of the line's second character
;; Out: TextPointer = the title's length and characters
ParseLine = $FD5CB4

;; Reads the line of an item with <ParseLine>, and if it is to be stored adds the item at the end of the menu.
;; In: X = 0 to only read the line
AddParsedItem = $FD5DD6

;; DisposeMenu: frees a menu's block, but not its cache.
;; Out: A = 0 or the Memory Manager's error, carry = set with one
DisposeMenu = $FD5E0C

;; NewMenuBar2: makes a menu bar and its menus from a template.
;;
;; The call has its variables on the stack, which is the direct page.
NewMenuBar2 = $FD5E20

;; Where <CreateBar> starts for each kind of reference.
BarTemplateKinds = $FD5E51

;; Makes the menu bar for <NewMenuBar2>, and ends the call.
;;
;; Both halves of the resource's number are stored in the low half of its variable, so that the resource isn't
;; released, or another one is.
;; Out: A = 0, carry = clear
CreateBar = $FD5E57

;; Takes the reference to a menu from the template of a menu bar.
;; In: Y = its place in the template
;; Out: A = its high word, X = its low word, carry = set for the 0 that ends the list
LoadMenuReference = $FD5F69

;; NewMenuBar: makes a menu bar without menus, for the whole width of the screen or for a window.
;;
;; Most of the record comes from the tool set's block. The bar at the top of the screen also takes a number of lines
;; from the message <MESSAGE_HOT_LINES>, if there is one: a menu opens without the mouse's button when the mouse is in
;; them. The high word of the pointer to the message comes from a wrong place, a bug of Apple's: the code takes the
;; variable at $02 of the direct page, where the number 2 is meant.
;; Out: A = 0, carry = clear
NewMenuBar = $FD5F78

;; Makes a block of A bytes for the program. A and X have its handle.
NewMenuBlock = $FD6027

;; DrawMenuBar: draws the menu bar and the titles.
;; Out: A = 0, carry = clear
DrawMenuBar = $FD602F

;; HideMenuBar: has the system menu bar not be visible, and gives its place to the desktop.
;; Out: A = 0, carry = clear
HideMenuBar = $FD608B

;; ShowMenuBar: has the system menu bar be visible again.
;; Out: A = 0, carry = clear
ShowMenuBar = $FD60DA

;; Gives the menu bar's place to the desktop, or takes it away.
;; In: WorkFlag = `DesktopCommand`'s number
ChangeDesktopRegion = $FD6114

;; HiliteMenu: draws a menu's title, highlighted or not.
;; Out: A = 0, carry = clear
HiliteMenu = $FD6158

;; FlashMenuBar: draws the menu bar with its two pairs of colors exchanged, and then as before.
;; Out: A = 0, carry = clear
FlashMenuBar = $FD61D7

;; Exchanges the colors in the menu bar's color table, and draws the bar.
ExchangeAndDraw = $FD61E6

;; Finds the left and the right side of a menu's title.
;; In: A = the menu's ID
;; Out: X = the left side, Y = the right side, zero = set if the menu isn't in the bar
FindTitleEdges = $FD6201

;; Finds the first menu of the menu bar, in <FindMenu>.
FindFirstMenu = $FD6235

;; Finds a menu of the menu bar, and loads the pointer to its record.
;; In: A = its ID, 0 for the first
;; Out: MenuHandle = its handle, MenuPointer = the pointer to its record, zero = set if there is none
FindMenu = $FD6238

;; Looks for a menu in the menu bar's list.
;; In: A = its ID, X = 0 for the first menu
LookForMenu = $FD6244

;; Has the call's menu bar be the current one, or the system menu bar for 0.
TakeBarParameter = $FD6276

;; Has the system menu bar be the current one.
UseSystemBar = $FD6282

;; Locks the menu bar's record and its menus, and has <BarPointer> point to the record.
;; Out: zero = set if there is no menu bar
LockBar = $FD628B

;; Unlocks the menu bar's record and its menus.
UnlockBar = $FD62C4

;; Locks a menu's record. One that has another attribute stays as it is.
LockMenu = $FD62F1

;; Unlocks a menu's record, unless it has other attributes.
UnlockMenu = $FD6303

;; Loads the pointer to the menu's record from its handle.
;; Out: MenuPointer = the pointer, zero = set for the handle 0, with A's low byte in MenuPointer
LoadMenuPointer = $FD6315

;; Has the menu bar's port be the port. For a menu bar in a window the port stays.
UseBarPort = $FD6327

;; Keeps the pointer to the port, for <RestoreMenuPort>. Only the first of several calls does.
KeepMenuPort = $FD6344

;; Has the port from before the first <KeepMenuPort> be the port again, at the end of the last.
RestoreMenuPort = $FD635C

;; Takes the menu bar's colors to <NormalColors>, <SelectedColors> and <OutlineColors>. An extended control can have
;; them in a resource or behind a handle.
TakeBarColors = $FD6376

;; Follows the mouse in a pop-up menu until its button is up, and lets the chosen item blink.
;; Out: ShownItem = the item's number, or 0
TrackPopUpMenu = $FD63DA

;; Follows the mouse for <MenuSelect>, and opens the menus whose titles it is on.
;; In: X = 0 as the mouse's button is down, 2 for menus that open without it
;; Out: PointLine = the item's ID or 0, PointColumn = the menu's ID, or 0 for no item, or the ID of a disabled item
TrackMenus = $FD647A

;; Is the mouse on one of the menu's arrows, or outside its lines? <ScrollsDown> and <ScrollsUp> have the arrow.
;; Out: carry = clear if the mouse is on the items
CheckArrows = $FD660C

;; Scrolls the menu by one item if the mouse is on an arrow. A pop-up menu with white space first grows into it.
ScrollMenu = $FD6647

;; Has the scrolling be slow if the mouse is at the low part of the arrow at the top.
CheckSlowTop = $FD67A0

;; Has the scrolling be slow if the mouse is at the high part of the arrow at the bottom.
CheckSlowBottom = $FD67B0

;; Draws the arrow at the top of the menu.
DrawTopArrow = $FD67C2

;; Draws the arrow at the bottom of the menu.
DrawBottomArrow = $FD681C

;; Gives the IDs of the menu and of the item that was highlighted, in <PointColumn> and <PointLine>.
TakeItemResult = $FD6878

;; Goes to the next menu of the menu bar's list, and loads the pointer to its record.
;; Out: zero = set after the last
NextMenu = $FD6887

;; Gets the next event of the mouse's button, and the mouse's place in the port.
GetMenuEvent = $FD689A

;; PopUpMenuSelect: shows a pop-up menu with the current item at its place, and follows the mouse in it.
;; Out: A = 0, carry = clear
PopUpMenuSelect = $FD68BF

;; Has a pop-up menu that doesn't show all items at one end have white space at the other end. <SpaceTop> gets the
;; lines, and <SpaceBottom> a number that isn't 0 for space at the bottom.
GrowIntoSpace = $FD69D9

;; Has the menu grow at the top by the items that aren't in sight at the bottom.
GrowAtTop = $FD6A02

;; Has the menu grow at the bottom by the items that aren't in sight at the top.
GrowAtBottom = $FD6A24

;; Keeps the three colors in the place that <TakeDrawingLimits> uses for the limits after that, so that
;; <RestoreMenuColors> gives other numbers. Every routine takes the bar's colors again before it draws.
KeepMenuColors = $FD6A46

;; Ends what <KeepMenuColors> began.
RestoreMenuColors = $FD6A54

;; Finds the rectangle that a menu may be in: what the port, its visible region and its clipping region have in
;; common, on the screen. All items count as in sight.
TakeDrawingLimits = $FD6A61

;; Has the limits be in the rectangle around a region.
;;
;; When the place of the rectangle crosses into the next bank, the low word is stored in place of the high one.
;; In: A = the low word of the region's handle, X = its high word
ClipLimits = $FD6AD9

;; Has the menu start in the limits: leaves items at the top out, and has an arrow there.
LimitMenuTop = $FD6B12

;; Has the menu end in the limits: leaves items at the bottom out, and has an arrow there. In a menu
;; without white space, at least 3 lines stay.
LimitMenuBottom = $FD6B5F

;; Moves the menu's rectangle up, so that an item is at the place of the first.
;; In: A = the item's number
MoveMenuUp = $FD6BAA

;; MenuSelect: follows the mouse in the menus, and puts the chosen item in the task record.
;;
;; An event other than the button going down opens a menu only in the first lines of a bar with <MENU_BAR_VALUE>.
;; Out: A = 0, carry = clear
MenuSelect = $FD6BBF

;; Takes the pointer to the task record from the call's parameters.
LoadTaskRecord = $FD6C2F

;; MenuKey: puts the item in the task record that the key of the event belongs to. The Apple key has to be down.
;;
;; The first character of all items is looked at first, and then the other one.
;; Out: A = 0, carry = clear
MenuKey = $FD6C38

;; Looks in the menus that are visible and not disabled for the item with a key.
;; Out: ItemPointer = the item, carry = set if there is one
FindItemByKey = $FD6C87

;; Is the mouse in the menu bar?
;; Out: A = not 0 if it is
IsMouseInBar = $FD6CB2

;; Is the mouse in a rectangle?
;; In: A = the low word of the pointer to it, X = the high word
;; Out: A = not 0 if it is
IsMouseIn = $FD6CBD

;; MenuRefresh: takes the program's routine for drawing the screen where a menu was, for a program without the Window
;; Manager.
;;
;; The parameter starts one byte later, so that <CloseMenu> goes to an address that is made of a byte of the return
;; address and the first two bytes of the routine's.
;; Out: A = 0, carry = clear
MenuRefresh = $FD6CD3

;; Has the pen have a color.
;; In: A = the color, in bits 4 to 7
SetPenColor = $FD6CE1

;; Shows the menu <ShownMenu> below its highlighted title, and goes on in <ShowMenuImage>.
OpenMenu = $FD6CEC

;; Keeps the screen's pixels, and shows the menu's pixels if its cache has them. Else goes on in <DrawMenuFrame>.
;;
;; The block is the menu's cache, or a new one for a menu without a cache. Without room for one, the desktop is drawn
;; again after the menu.
ShowMenuImage = $FD6D7B

;; Draws the menu's frame, background and shadow, and goes on in <DrawMenuItems> if <JustDraws> is 0.
;;
;; QuickDraw II's auxiliary tool set draws the rectangle at once, if it is there.
DrawMenuFrame = $FD6E28

;; Has the definition procedure draw the menu inside its frame.
DrawMenuItems = $FD6ECE

;; Has each digit of a word be a color, and pushes the word under the return address.
;; In: A = the color, in bits 0 to 3
;; Out: A = the color in each digit
SpreadLowColor = $FD6EE3

;; The same for a color in bits 4 to 7.
;; In: A = the color
;; Out: A = the color in each digit
SpreadHighColor = $FD6EE7

;; Moves the menu to the left if its right side is outside the limits.
;; In: A = the limit
LimitMenuRight = $FD6EFB

;; Moves the menu to the right if its left side is outside the limits.
;; In: X = the limit
;; Keeps: A, X
LimitMenuLeft = $FD6F0D

;; Takes the menu away: puts the screen's pixels back, or has the desktop be drawn again. The title stays highlighted
;; if an item was chosen.
CloseMenu = $FD6F26

;; Has a menu that has been scrolled have no cache any more, as it starts with its first item the next time.
DropScrolledImage = $FD6FB0

;; Sends a message to the definition procedure of the menu: the program's own, or the routines of
;; <StandardMenuMessages>.
;; In: A = the message's argument, X = the message
;; Out: A = the result
SendMenuMessage = $FD6FC5

;; The routines of the standard definition procedure, by their message.
StandardMenuMessages = $FD6FD4

;; Calls the program's definition procedure. The pointers are loaded again after it, as the program may have moved the
;; menu.
;;
;; A disabled menu has no items to choose, unless <GlobalFlags> says so. If the procedure gives 0 for the title, it is
;; drawn here.
;; In: X = the message
;; Out: A = the result
SendCustomMessage = $FD6FE0

;; Goes to a routine of the program, as a jsl to it does.
;; In: A = the low 2 bytes of the address, X = the high 2 bytes of its 3
CallProgram = $FD7037

;; <MENU_MESSAGE_DRAW>: draws the items in sight and the arrows.
DrawItems = $FD703E

;; <MENU_MESSAGE_CHOOSE>: finds the item that the mouse is on.
;; Out: A = its number with <HIGHLIGHTED>, and <ITEM_IS_DISABLED> for a disabled one, or 0
ChooseItem = $FD7083

;; <MENU_MESSAGE_SIZE>: finds the menu's width and height, where they are 0.
;;
;; The widest title counts, with 3 times the width of a W, or 5 and a half times for an item with a key.
SizeMenu = $FD70C9

;; <MENU_MESSAGE_DRAW_TITLE>: draws the menu's title in the rectangle of the menu, or only exchanges its colors.
;; In: MessageItem = 0 for a title that isn't highlighted, and with <HIGHLIGHTED> to exchange the colors
DrawMenuTitle = $FD7137

;; <MENU_MESSAGE_DRAW_ITEM>: draws an item. A disabled one that the mouse is on gets a dim outline.
;; In: MessageItem = the item's number, with <HIGHLIGHTED>
DrawMenuItem = $FD723E

;; Draws every second pixel of a disabled item in the background's color.
DimItem = $FD72B6

;; Draws an item's title, mark and key, or the line that the title "-" stands for, and the line below the item.
;; In: A = 0 for an item that isn't highlighted
DrawItemText = $FD72F7

;; <MENU_MESSAGE_GET_ID>: gives the ID of the item in <ItemPointer>. The message's argument isn't used.
GiveItemNumber = $FD73AA

;; Finds an item and its rectangle.
;; In: A = the item's number
;; Out: ItemPointer = the item, ItemTop = the top of its rectangle, which goes on after it, zero = set if there is
;;   none; in a menu without items, ItemPointer = the end of the list, zero = clear
PlaceItem = $FD73AD

;; Finds the first item in sight, and its top.
PlaceFirstItem = $FD73EF

;; Gives an item's height: 0 for one with <ITEM_FLAG_HIDDEN>.
;; Out: A = the height
GetItemHeight = $FD740D

;; Has <TextPointer> point to the item's title.
;; Out: A = the low word of the pointer, X = its high word
TakeItemTitle = $FD741D

;; Has <ItemPointer> point to the menu's first item.
;; Out: A = its ID, zero = set if the menu has none
FirstItem = $FD7425

;; Has <ItemPointer> point to the next item.
;; Out: A = its ID, zero = set after the last
NextItem = $FD7437

;; Draws a line in the outline's color.
;; In: A = the left side, X = the right side, Y = the line
DrawLineAcross = $FD7446

;; FixMenuBar: finds the sizes of all menus and titles that have none, and the height of the bar.
;; Out: A = 0, carry = clear
FixMenuBar = $FD7468

;; CalcMenuSize: sets a menu's width and height, or finds them for 0. $FFFF leaves what the menu has, and finds it if
;; that is 0.
;; Out: A = 0, carry = clear
CalcMenuSize = $FD74E6

;; Pushes the pointer to the mouse's place, under the return address.
PushMouse = $FD7525

;; Pushes the pointer to the rectangle of the menu that is shown.
PushMenuRectangle = $FD752A

;; Pushes the pointer to the record of the port's pixels.
PushScreenRecord = $FD752F

;; Pushes the pointer to the item's rectangle.
PushItemRectangle = $FD7534

;; InsertMItem2: inserts an item from a template into a menu.
;; Out: A = 0, carry = clear
InsertMItem2 = $FD753A

;; InsertMItem: inserts an item from a text, which <ParseLine> reads, into a menu.
;;
;; The text starts with two characters that aren't part of the title, as in the text of <NewMenu>.
;; Out: A = 0, carry = clear
InsertMItem = $FD7564

;; Makes room for an item in a menu for <InsertMItem> and <InsertMItem2>, whose parameters it uses.
;; Out: ItemPointer = the place, StringPointer = the place in the record, carry = set if there is no such menu or
;;   item, or no room
OpenItemGap = $FD7585

;; InsertMenu: inserts a menu into the menu bar. A menu in a window has no cache.
;; Out: A = 0, carry = clear
InsertMenu = $FD75E2

;; DeleteMItem: takes an item out of its menu. A pop-up menu that has the item in its box is drawn without it.
;; Out: A = 0, carry = clear
DeleteMItem = $FD764F

;; DeleteMenu: takes a menu out of the menu bar. The menu itself stays.
;; Out: A = 0, carry = clear
DeleteMenu = $FD76D7

;; Changes the size of a menu's or a menu bar's record, which isn't locked for that. The variable with the bytes to add
;; has the new size then.
;; In: A = the low word of its handle, X = its high word, Y = the bytes to add
;; Out: carry = set if there is no room
ChangeRecordSize = $FD7714

;; Moves the end of a record up, and has the gap be 0.
;; In: A = the low word of the pointer to the place, X = its high word, Y = the bytes, StringPointer = the place in
;;   the record
OpenGap = $FD7743

;; GetSysBar: gives the handle of the system menu bar.
;; Out: A = 0, carry = clear
GetSysBar = $FD7767

;; SetSysBar: has another menu bar be the system menu bar.
;;
;; The current menu bar stays as it is. Volume 1 of the *Toolbox Reference* says that it changes too, and volume 3
;; corrects that.
;; Out: A = 0, carry = clear
SetSysBar = $FD7775

;; SetMenuBar: has a menu bar be the current one, or the system menu bar for 0.
;; Out: A = 0, carry = clear
SetMenuBar = $FD7783

;; GetMenuBar: gives the handle of the current menu bar.
;; Out: A = 0, carry = clear
GetMenuBar = $FD778C

;; CountMItems: gives the number of items in a menu. The result for no such menu isn't what the call stored first.
;; Out: A = 0, carry = clear
CountMItems = $FD779A

;; SetBarColors: changes the menu bar's color table. A value with bit 15 leaves its word. A bar without a table keeps
;; the standard colors.
;; Out: A = 0, carry = clear
SetBarColors = $FD77C6

;; GetBarColors: gives the menu bar's colors.
;; Out: A = 0, carry = clear
GetBarColors = $FD77FE

;; SetMTitleStart: sets the columns before the first title.
;; Out: A = 0, carry = clear
SetMTitleStart = $FD781A

;; GetMTitleStart: gives the columns before the first title.
;; Out: A = 0, carry = clear
GetMTitleStart = $FD7837

;; GetMHandle: gives a menu's handle, or 0.
;; Out: A = 0, carry = clear
GetMHandle = $FD784F

;; SetMenuID: gives a menu another ID.
;; Out: A = 0, carry = clear
SetMenuID = $FD786A

;; SetMTitleWidth: sets the width of a menu's title.
;; Out: A = 0, carry = clear
SetMTitleWidth = $FD7883

;; GetMTitleWidth: gives the width of a menu's title.
;; Out: A = 0, carry = clear
GetMTitleWidth = $FD78A2

;; SetMenuFlag: sets or clears bits of a menu's flags.
;; Out: A = 0, carry = clear
SetMenuFlag = $FD78BE

;; GetMenuFlag: gives a menu's flags.
;; Out: A = 0, carry = clear
GetMenuFlag = $FD78E5

;; SetMenuTitle2: gives a menu another title, by a pointer, a handle or a resource's number.
;; Out: A = 0, carry = clear
SetMenuTitle2 = $FD7901

;; Where <StoreTitleKind> starts for each kind of reference.
TitleKindPlaces = $FD792C

;; Stores the menu's flags with the kind of the title, finds the title's width, and ends the call.
StoreTitleKind = $FD7932

;; SetMenuTitle: gives a menu another title, by its pointer.
;; Out: A = 0, carry = clear
SetMenuTitle = $FD795D

;; GetMenuTitle: gives the reference to a menu's title.
;; Out: A = 0, carry = clear
GetMenuTitle = $FD799D

;; Finds an item in the menus of the menu bar.
;; In: A = its ID
;; Out: ItemPointer = the item, zero = set if there is none
FindItem = $FD79BF

;; Finds an item in one menu, in <LookForItem>.
;; In: A = its ID, 0 for the first, $FFFF for the last
FindItemInMenu = $FD79D1

;; Looks for the item in the menu.
;; Out: ItemPointer = the item, zero = set if there is none
LookForItem = $FD79D3

;; SetMItemID: gives an item another ID.
;; Out: A = 0, carry = clear
SetMItemID = $FD79F9

;; SetMItem2: gives an item the title of a template. The other parts of the template aren't used.
;; Out: A = 0, carry = clear
SetMItem2 = $FD7A12

;; Where <TakeNewItem> starts for each kind of reference.
TemplateKindPlaces = $FD7A3D

;; Takes the title from the template, and ends the call.
TakeNewItem = $FD7A43

;; SetMItem: gives an item the title of a text, which <ParseLine> reads. What follows a backslash isn't used.
;; Out: A = 0, carry = clear
SetMItem = $FD7A8B

;; GetMItem: gives the reference to an item's title.
;; Out: A = 0 or <ERROR_ITEM_NOT_FOUND>, carry = set with the error
GetMItem = $FD7AC4

;; SetMItemName2: gives an item another title, by a pointer, a handle or a resource's number.
;; Out: A = 0, carry = clear
SetMItemName2 = $FD7AEF

;; Where <StoreNameKind> starts for each kind of reference.
NameKindPlaces = $FD7B1D

;; Stores the item's flags with the kind of the title, and ends the call.
StoreNameKind = $FD7B23

;; SetMItemName: gives an item another title, by its pointer.
;; Out: A = 0, carry = clear
SetMItemName = $FD7B33

;; EnableMItem: has the user be able to choose an item.
;; Out: A = 0, carry = clear
EnableMItem = $FD7B62

;; DisableMItem: has the user not be able to choose an item.
;; Out: A = 0, carry = clear
DisableMItem = $FD7B76

;; SetMItemStyle: sets the style of an item's text.
;; Out: A = 0, carry = clear
SetMItemStyle = $FD7B7E

;; GetMItemStyle: gives the style of an item's text.
;; Out: A = 0, carry = clear
GetMItemStyle = $FD7BAB

;; SetMItemFlag: sets or clears bits of an item's flags.
;; Out: A = 0, carry = clear
SetMItemFlag = $FD7BD4

;; CheckMItem: gives an item a check mark, or takes its mark away. <SetMItemMark> does the rest.
;; Out: A = 0, carry = clear
CheckMItem = $FD7BFB

;; SetMItemMark: sets the character before an item, or 0 for none.
;; Out: A = 0, carry = clear
SetMItemMark = $FD7C0E

;; GetMItemMark: gives the character before an item, or 0.
;; Out: A = 0, carry = clear
GetMItemMark = $FD7C32

;; GetMItemFlag: gives an item's flags.
;; Out: A = 0, carry = clear
GetMItemFlag = $FD7C51

;; SetMItemBlink: sets how many times an item blinks when it is chosen.
;; Out: A = 0, carry = clear
SetMItemBlink = $FD7C6D

;; Pushes the pointer to the rectangle that a new menu bar has, under the return address.
PushBarRectangle = $FD7C77

;; Pushes the pointer to the string with the mark.
PushMarkText = $FD7C7C

;; Pushes the pointer to the string with the key.
PushKeyText = $FD7C81

;; Pushes the pointer to the logo's pixels.
PushLogoPixels = $FD7C86

;; Pushes the pointer to the color table of the stripes.
PushLineColors = $FD7C8B

;; Pushes the pointer to the record that a new menu bar starts with.
PushBarRecord = $FD7C90

;; Pushes the pointer to the tool set's port.
PushMenuPort = $FD7C95

;; Pushes the pointer to a place in the tool set's block, under the return address.
;; In: A = the place
PushBlockPointer = $FD7C98

;; Closes the tool set's port.
CloseMenuPort = $FD7CA5

;; Pushes the pointer to the pattern of the background.
;; In: A = 0 for one that isn't highlighted
PushStatePattern = $FD7CB0

;; Pushes the pointer to the pattern of a color, under the return address.
;; In: A = the color, in bits 4 to 7
PushColorPattern = $FD7CB8

;; Makes the pixels of the apple for the screen's resolution, on a background of a color.
;; In: A = the color, in bits 4 to 7
MakeLogo = $FD7CC6

;; Fills a rectangle and draws its outline.
;; In: A = the low word of the pointer to it, X = the high word, Y = the color
FillAndFrame = $FD7D07

;; Draws the text at <TextPointer>.
;; In: X = the column, Y = the base line
DrawTextAt = $FD7D1E

;; Exchanges the pixels in the menu's rectangle with those in the block <SavedScreen>. If the block doesn't have the
;; menu's, it only gets the screen's.
;;
;; A line's words are in the block from right to left. The menu's shadow starts 4 lines below its top and doesn't
;; reach the left end of the last line: the pixels of the screen there are put back at the end.
;; Out: A = 0 if the menu has to be drawn
ExchangeScreen = $FD7D33

;; The pixels of a word from a column on, for each of the 8 columns of 2 bits.
LeftMasks = $FD7FA6

;; The pixels of a word up to a column, with it.
RightMasks = $FD7FB6

;; Puts the screen's pixels back from the block <SavedScreen>, which gets the menu's in their place.
PutScreenBack = $FD7FC6

;; Makes a cache for a menu. The Memory Manager may take it until <ShowMenuImage> says otherwise.
NewMenuCache = $FD802F

;; Makes a block for the pixels that the menu covers.
;; Out: A = the low word of its handle, X = the high word, carry = set if there is no room
NewSavedBlock = $FD8052

;; Has the menu be drawn anew the next time: the pixels in its cache aren't used any more.
ForgetMenuImage = $FD8092

;; Does that for all menus in the bar.
ForgetAllImages = $FD80C1

;; Has the menu have no cache any more.
;;
;; A bug of Apple's has the block stay: bits 8 to 15 of the handle are 0 already as its low word is read, so that
;; <TOOL_DISPOSE_HANDLE> gets a wrong handle.
DisposeMenuCache = $FD80CF

;; Has all menus in the bar have no cache any more.
DisposeAllCaches = $FD80F6

;; Has the text have the style of an item.
SetItemStyle = $FD8104

;; Has the text have no style.
SetPlainStyle = $FD811F

;; Keeps the pen, the text's font, style and mode, the colors and what is next to them in the port, on the stack under
;; the return address.
KeepPortPart = $FD8124

;; Stores what <KeepPortPart> has kept in its port, and takes it from the stack.
RestorePortPart = $FD8151

;; The pixels around the apple, on a screen of 320 columns: 8 lines of 16 pixels.
LogoMask320 = $FD816E

;; The apple's pixels, in color 1.
LogoPixels320 = $FD81AE

;; The pixels around the apple, on a screen of 640 columns: 8 lines of 16 pixels.
LogoMask640 = $FD81EE

;; The apple's pixels, in color 1.
LogoPixels640 = $FD820E

;; The record for the arrow at the bottom of a menu, on a screen of 640 columns: the mode, the pointer to the pixels,
;; the bytes of a line and the rectangle.
DownArrow640 = $FD822E

;; The same on a screen of 320 columns.
DownArrow320 = $FD823E

;; Its pixels.
DownArrowPixels = $FD824E

;; The record for the arrow at the top of a menu, on a screen of 640 columns.
UpArrow640 = $FD826E

;; The same on a screen of 320 columns.
UpArrow320 = $FD827E

;; Its pixels.
UpArrowPixels = $FD828E

;; Color 1 of the color tables 1 to 6: green, yellow, orange, red, purple and blue.
LogoColors = $FD82AE

;; The color tables of lines 2 to 9 of the screen.
LogoLineTables = $FD82BA

LogoLineTablesEnd = $FD82C2

;; The patterns of the 16 colors, 32 bytes for each.
MenuPatterns = $FD82C2

;; The mask of a pen that draws every second pixel.
DimMask = $FD84C2

;; The mask of a pen that draws all.
FullMask = $FD84CA

;; What the first bytes of the tool set's block start with.
FirstMenuGlobals = $FD84D2

;; The standard colors of a menu bar: what isn't selected, what is, and the outline.
StandardBarColors = $FD8541

FirstMenuGlobalsEnd = $FD8547

;; Handles a message to a pop-up menu. The routines of the messages use its variables, which are on the stack.
;;
;; <MESSAGE_RECORD_SIZE> comes before the control has a record.
;; Out: A = 0, carry = clear
PopUpDefinition = $FD8547

;; The routines of the messages.
PopUpMessages = $FD85AC

;; <MESSAGE_RECORD_SIZE>.
;; Out: A = the size, X = 0
PopUpRecordSize = $FD85D4

;; Gives 0 for a message that does nothing.
;; Out: A = 0, X = 0
IgnorePopUpMessage = $FD85DB

;; The message for a new control: makes the menu from the template, finds the sizes that are 0, and takes the box out
;; of the control's rectangle.
;;
;; A template that ends with the menu has no value, and one that ends with the value no colors. But one that ends with
;; the menu gets what is behind it for the colors.
;; Out: A = 0, X = 0
InitializePopUp = $FD85E0

;; The message for a place: is it in the control?
;; Out: A = <POP_UP_PART> or 0, X = 0
TestPopUp = $FD877C

;; The message for drawing: draws the title, the box and the chosen item. In an inactive control, every
;; second pixel gets the background's color then.
;; Out: A = 0, X = 0
DrawPopUp = $FD87A7

;; The message for a new value: draws the box again.
ShowNewValue = $FD8836

;; The message for the mouse's button in the control: shows the menu, and takes the item that is chosen. An
;; argument of 0 is for dragging the whole control, which is left to the Control Manager.
;; Out: A = $FFFF if the message was handled, or 0, X = the part that was chosen or 0
DragPopUp = $FD8854

;; The message for a control that has moved: moves the box by the same distance.
;; Out: A = 0, X = 0
MovePopUp = $FD893B

;; The message for an event: takes the item whose key was pressed.
;; Out: A = $FFFF for an event that was taken and 0 for others, X = the same
PressPopUpKey = $FD8953

;; The message for a window that has become active or no longer is: has the control be drawn again.
;; Out: A = 0, X = 0
UpdatePopUp = $FD89C3

;; GetPopUpDefProc: gives the address of <PopUpDefinition>.
;; Out: A = 0, carry = clear
GetPopUpDefProc = $FD89D2

;; Loads the pointer to the menu's record.
LoadPopUpMenu = $FD89E1

;; Loads the pointer to the control's color table, or to <PopUpColors>.
LoadPopUpColors = $FD89FB

;; Draws the chosen item in the box.
;; In: X = $FFFF to erase the box first
DrawPopUpValue = $FD8A52

;; Has no item be chosen.
ClearPopUpValue = $FD8C0E

;; Draws the box, with its frame and its shadow.
DrawPopUpFrame = $FD8C17

;; Finds the box without its shadow, and fills the inside with the background's color. ModeOrItem of <PopUpDefinition>
;; says if the screen has 640 columns.
ErasePopUpBox = $FD8C8E

;; Has the control be the current menu bar. The one from before stays on the stack, under the return address.
UsePopUpMenu = $FD8CF4

;; Copies a rectangle of the control's record to BoxTop.
;; In: Y = its place in the record
LoadRectangle = $FD8D11

;; Copies BoxTop to a rectangle of the control's record.
;; In: Y = its place in the record
StoreRectangle = $FD8D22

;; Pushes the pointer to the rectangle at BoxTop, under the return address.
PushBox = $FD8D33

;; Pushes the pointer to a rectangle of the control's record, under the return address.
;; In: Y = its place in the record
PushRecordRectangle = $FD8D3F

;; The patterns of the 16 colors, as in <MenuPatterns>.
PopUpPatterns = $FD8D4E

;; The mask of a pen that draws every second pixel.
PopUpDimMask = $FD8F4E

;; The mask of a pen that draws all.
PopUpFullMask = $FD8F56

;; The standard colors of a pop-up menu: what isn't selected, what is, and the outline.
PopUpColors = $FD8F5E

;; Pushes the pointer to a place in the direct page, under the return address.
;; In: A = the place
PushVariable = $FD8F64

;; Pushes the long word at the place X of the direct page, under the return address. Nothing uses it.
PushLongAt = $FD8F71

;; Makes a block that can be moved.
;; In: A = its size, Y = the user ID
;; Out: A = the low word of its handle, X = the high word, carry = set if there is no room
NewPlainBlock = $FD8F7A

;; Makes a fixed block that lies in one bank.
;; In: A = its size, Y = the user ID
;; Out: A = the low word of its handle, X = the high word, carry = set if there is no room
NewFixedBlock = $FD8F7F

;; Makes a block.
;; In: A = its size, X = its attributes, Y = the user ID
;; Out: A = the low word of its handle, X = the high word, carry = set if there is no room
NewBlock = $FD8F82

;; Starts a call: makes the system busy, and has the direct page and the data bank be the tool set's. The parameters
;; are 10 bytes above the stack pointer after that.
;; In: A = the tool set's work area
BeginMenuCall = $FD8F97

;; Ends a call without parameters and without an error.
EndWithNone = $FD8FA3

;; Ends a call with 2 bytes of parameters, without an error.
EndWithWord = $FD8FAB

;; Ends a call with 2 bytes of parameters.
;; In: Y = the error or 0
EndWithWordAndError = $FD8FAE

;; Ends a call with 4 bytes of parameters, without an error.
EndWithLong = $FD8FB3

;; Ends a call with 4 bytes of parameters.
;; In: Y = the error or 0
EndWithLongAndError = $FD8FB6

;; Ends a call with 6 bytes of parameters, without an error.
EndWithThreeWords = $FD8FBB

;; Ends a call with 6 bytes of parameters.
;; In: Y = the error or 0
EndWithThreeAndError = $FD8FBE

;; Ends a call with 8 bytes of parameters, without an error.
EndWithTwoLongs = $FD8FC3

;; Ends a call with 10 bytes of parameters, without an error.
EndWithFiveWords = $FD8FCB

;; Ends a call with 12 bytes of parameters, without an error.
EndWithThreeLongs = $FD8FD3

;; Ends a call with 14 bytes of parameters, without an error. Nothing uses it.
EndWithSevenWords = $FD8FDB

;; Ends a call with 16 bytes of parameters, without an error.
EndWithFourLongs = $FD8FE3

;; Ends a call with 18 bytes of parameters, without an error. Nothing uses it.
EndWithNineWords = $FD8FEB

;; Ends a call with 26 bytes of parameters, without an error.
EndWithThirteenWords = $FD8FF3

;; Ends a call with 32 bytes of parameters, without an error. Nothing uses it.
EndWithSixteenWords = $FD8FFB

;; Ends a call that <BeginMenuCall> began: moves the two return addresses over the parameters, and gives the busy
;; flag, the data bank, the direct page and the stack back.
;; In: X = the bytes of the parameters, Y = the error or 0
;; Out: A = the error or 0, carry = set with an error
EndWithBytes = $FD9001

