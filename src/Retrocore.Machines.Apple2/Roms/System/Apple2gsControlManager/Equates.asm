; retrocore: style=strict
;; Constants and names of the Control Manager.

; The machine.

;; The bank that the code runs in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = $FD0000

; The Toolbox. The *Toolbox Reference* has the calls and the tables, in volume 2's appendix A.

;; The vector that goes to a function of a system tool set. A program calls it with the function's number in X, whose
;; low byte is the tool set's.
ToolDispatcher = $E10000

;; Where a function of a tool set ends: it moves the two return addresses over the parameters. X has the error or 0,
;; and Y the bytes of the parameters.
ToStrip = $E10184

; The tool sets' own vector, in ROM 03.

;; A vector in RAM for three routines of the Control and Window Managers, so that a patch can take them. X has which:
;; 0 for the Control Manager's <SendMessage>, and 2 and 4 for two of the Window Manager's. The ROM has it go to a
;; table in bank $FE with where each goes on.
ToolPatchVector = $E101BC

; Other code in ROM 03.

;; The Window Manager's function that has the mouse drag a rectangle. The Control Manager has its number too.
DragRect = $FD0CF6

; The record of a control, from the *Toolbox Reference*'s chapter 4. An extended control, which NewControl2 makes,
; has all of it, and an old one ends after its color table.

;; The place in a control's record of the handle of its window's next control, or 0.
CONTROL_NEXT = 0

;; The place of the pointer to the control's window.
CONTROL_OWNER = 4

;; The place of the control's rectangle, in the window's coordinates: its top, left, bottom and right.
CONTROL_RECTANGLE = 8

;; The place of the control's flags. Bit 7 is 1 for a control that isn't visible.
CONTROL_FLAGS = $10

;; The place of the part that is highlighted, or 255 for a control that isn't active.
CONTROL_HIGHLIGHT = $11

;; The place of the control's value.
CONTROL_VALUE = $12

;; The place of the pointer to the control's definition procedure. Bit 31 is 1 in an extended control, whose procedure
;; may be one of the ROM's.
CONTROL_PROCEDURE = $14

;; The place of the pointer to the program's action procedure, or 0.
CONTROL_ACTION = $18

;; The place of the long word that the kind of the control defines.
CONTROL_DATA = $1C

;; The place of the long word for the program.
CONTROL_REFERENCE = $20

;; The place of the pointer to the color table, or 0 for the standard colors.
CONTROL_COLORS = $24

;; The place in an extended control's record of the program's number for it.
CONTROL_ID = $38

;; The place in an extended control's record of the flags of its template: bits 0 and 1 are the kind of the reference
;; to its data.
CONTROL_MORE_FLAGS = $3C

; The Event Manager's record of an event, from the *Toolbox Reference*'s chapter 7.

;; The place of the event's kind.
EVENT_KIND = 0

;; The place of what the kind has to say: the character of a key, or the number of the mouse's button.
EVENT_MESSAGE = 2

;; The place of the state of the modifier keys.
EVENT_MODIFIERS = $0E

; The Control Manager's own block, which GetWAP gives.

;; The place of a pattern of 32 bytes. The icon's rectangle overlaps its end.
GLOBALS_PATTERN = 0

;; The place of the rectangle that <Apple2gsToolbox:CharBounds> stores for an icon: its top, its left side, and then its
;; height and its width.
GLOBALS_ICON_TOP = $1D

;; The place of its left side.
GLOBALS_ICON_LEFT = $1F

;; The place of the icon's height.
GLOBALS_ICON_HEIGHT = $21

;; The place of the icon's width.
GLOBALS_ICON_WIDTH = $23

;; The place of an event record, over the icon's rectangle.
GLOBALS_EVENT = $20

;; The place of the mouse's place in it.
GLOBALS_EVENT_PLACE = $2A

;; The place of the modifiers in it.
GLOBALS_EVENT_MODIFIERS = $2E

;; The place of the pointer to the ROM's font of icons. The address of this place is the font's handle.
GLOBALS_ROM_ICONS = $30

;; The place of the program's user ID.
GLOBALS_USER = $36

;; The place of the program's direct page for the tool set.
GLOBALS_PAGE = $38

;; The place of the rectangle around the port's visible region: its top.
GLOBALS_VISIBLE_TOP = $3A

;; The place of its left side.
GLOBALS_VISIBLE_LEFT = $3C

;; The place of its bottom.
GLOBALS_VISIBLE_BOTTOM = $3E

;; The place of its right side.
GLOBALS_VISIBLE_RIGHT = $40

;; The place of the handle of the font of icons.
GLOBALS_ICONS = $44

;; The place of the width of an upright line: 1, or 2 on a screen of 640 columns.
GLOBALS_PEN_WIDTH = $48

;; The place of a word that is $80 on a screen of 640 columns, and 0 on one of 320.
GLOBALS_SCREEN_640 = $4A

;; The place of the least width of a horizontal scroll bar's thumb.
GLOBALS_LEAST_THUMB_WIDTH = $4C

;; The place of a word that is $FFFF while an inactive control is drawn, and 0 for others.
GLOBALS_INACTIVE = $4E

;; The place of a word that is 2 while a highlighted control is drawn, and 0 for others.
GLOBALS_HIGHLIGHT = $50

;; The place of the height and the width of the up arrow.
GLOBALS_UP_SIZE = $52

;; The place of those of the down arrow.
GLOBALS_DOWN_SIZE = $56

;; The place of those of the left arrow.
GLOBALS_LEFT_SIZE = $5A

;; The place of those of the right arrow.
GLOBALS_RIGHT_SIZE = $5E

;; The place that a definition procedure gets for <MESSAGE_THUMB>, 4 bytes before the block.
GLOBALS_LIMIT_BLOCK = $62

;; The place of the rectangle that the mouse can drag a thumb in.
GLOBALS_LIMIT = $66

;; The place of the rectangle that the mouse may leave it into.
GLOBALS_SLOP = $6E

;; The place of the direction to drag in: 1 for horizontal, and 2 for vertical.
GLOBALS_AXIS = $76

;; The place of the pointer to the pattern of the outline that is dragged.
GLOBALS_DRAG_PATTERN = $78

;; The place of the rectangle that is dragged.
GLOBALS_DRAGGED = $7C

;; The place of what <Apple2gsToolbox:GetFontInfo> stores: the lines above the base line.
GLOBALS_FONT_ASCENT = $84

;; The place of the number of the resource with the templates, or 0.
GLOBALS_TEMPLATES = $8C

;; The place of the handle of the block with the templates, or 0.
GLOBALS_TEMPLATES_HANDLE = $90

;; The place of the error of <NewControl2>.
GLOBALS_ERROR = $94

;; The place of the program's pointer for <SetCtlParamPtr>.
GLOBALS_PARAMETERS = $96

; What the Control Manager uses of a window's record, from the *Toolbox Reference*'s chapter 25. The record starts 4
; bytes before the window's port.

;; The place of the handle of the window's first control.
WINDOW_RECORD_CONTROLS = $CA

;; The place of the bits of the window's frame.
WINDOW_RECORD_FRAME = $D2

; What a scroll bar's record has.

;; The place of the part of the data that shows.
SCROLL_BAR_VIEW = $1C

;; The place of the size of the data.
SCROLL_BAR_TOTAL = $1E

;; The place of the thumb's rectangle: its top.
SCROLL_BAR_THUMB_TOP = $28

;; The place of its left side.
SCROLL_BAR_THUMB_LEFT = $2A

;; The place of its right side.
SCROLL_BAR_THUMB_RIGHT = $2E

;; The place of the rectangle between the arrows: its top.
SCROLL_BAR_PAGE_TOP = $30

;; The place of its left side.
SCROLL_BAR_PAGE_LEFT = $32

;; The place of its bottom.
SCROLL_BAR_PAGE_BOTTOM = $34

;; The place of its right side.
SCROLL_BAR_PAGE_RIGHT = $36

; The template of an extended control, from the *Toolbox Reference*'s chapter 28.

;; The place of the number of parameters after this one.
TEMPLATE_COUNT = 0

;; The place of the program's number for the control.
TEMPLATE_ID = 2

;; The place of the control's rectangle.
TEMPLATE_RECTANGLE = 6

;; The place of the definition procedure: its address, or the number of a resource.
TEMPLATE_PROCEDURE = $0E

;; The place of the flags. The high byte is the highlighted part.
TEMPLATE_FLAGS = $12

;; The place of the flags that only extended controls have.
TEMPLATE_MORE_FLAGS = $14

;; The place of the long word for the program.
TEMPLATE_REFERENCE = $16

; The template of a button, a check box or a radio button.

;; The place of the reference to the title.
BUTTON_TEMPLATE_TITLE = $1A

;; The place of a button's reference to its color table, or of the value of a check box or a radio button.
BUTTON_TEMPLATE_COLORS_OR_VALUE = $1E

;; The place of the reference to the color table of a check box or a radio button.
BUTTON_TEMPLATE_BOX_COLORS = $20

;; The place of a button's keys: two characters, the modifiers, and which of those count.
BUTTON_TEMPLATE_BUTTON_KEYS = $22

;; The place of the keys of a check box or a radio button.
BUTTON_TEMPLATE_BOX_KEYS = $24

; What the record of an extended button, check box or radio button has.

;; The place of the two characters that press it.
BUTTON_RECORD_KEYS = $28

;; The place of the modifiers that must be down with them.
BUTTON_RECORD_KEY_MODIFIERS = $2A

;; The place of the bits of the modifiers that count.
BUTTON_RECORD_KEY_MASK = $2C

; The template of a scroll bar or a size box.

;; The place of the size of the data, or of the reference to a size box's color table.
BAR_TEMPLATE_TOTAL = $1A

; The template of a static text or a picture.

;; The place of the reference to the text or the picture.
TEXT_TEMPLATE_REFERENCE_TO = $1A

;; The place of the length of a text whose reference is a pointer.
TEXT_TEMPLATE_LENGTH = $1E

;; The place of the text's justification.
TEXT_TEMPLATE_JUSTIFICATION = $20

; What a static text's record has.

;; The place of the text's justification.
TEXT_RECORD_JUSTIFICATION = $28

; What <SendEventToCtl> stores in a task record, from the *Toolbox Reference*'s chapter 52.

;; The place of the handle of the control that took the event.
TASK_CONTROL = $1E

;; The place of what its definition procedure gave.
TASK_RESULT = $22

;; The place of the control's number.
TASK_CONTROL_ID = $26

; The kinds of references that an extended control or a list's member has, in the low bits of a flags word.

;; The bits with the kind: 0 for a pointer, 1 for a handle and 2 for a resource's number.
REFERENCE_KIND_MASK = 3

; A picture, from the Apple IIgs technical note 46: its rectangle is behind the word with the scan line control byte.

;; The place of the rectangle's top.
PICTURE_TOP = 2

;; That of its left side.
PICTURE_LEFT = 4

;; That of its bottom.
PICTURE_BOTTOM = 6

;; That of its right side.
PICTURE_RIGHT = 8

; The Memory Manager's handles, from the *Toolbox Reference*'s chapter 12.

;; The place of the block's address in a handle's record.
HANDLE_BLOCK = 0

;; The place of its attributes.
HANDLE_ATTRIBUTES = 4

;; The attribute of a block that can't be moved.
ATTRIBUTE_LOCKED = $8000

; The Resource Manager's types of resources, from the *Toolbox Reference*'s volume 3.

;; A string that starts with its length.
RESOURCE_PASCAL_STRING = $8006

;; A picture.
RESOURCE_PICTURE = $8002

;; A list of the numbers of templates.
RESOURCE_CONTROL_LIST = $8003

;; A template of a control.
RESOURCE_CONTROL_TEMPLATE = $8004

;; A text.
RESOURCE_TEXT = $800B

;; The code of a definition procedure.
RESOURCE_CONTROL_PROCEDURE = $800C

;; The color table of a control.
RESOURCE_CONTROL_COLORS = $800D

;; ResourceConverter's flags to have a routine convert the resources of a type.
CONVERTER_LOG_IN = 3

; The Control Manager's messages to a definition procedure, from the *Toolbox Reference*'s chapters 4 and 28.

;; A control is new.
MESSAGE_INITIALIZE = 3

;; Asks for the size of the control's record.
MESSAGE_RECORD_SIZE = 12

; The Event Manager's kinds of events and modifiers, from the *Toolbox Reference*'s chapter 7.

;; The kind of the event for a key.
EVENT_KEY = 3

;; The kind of the event for a key that repeats.
EVENT_KEY_AGAIN = 5

;; The bit of the mouse button in the modifiers: the button is up.
MODIFIER_BUTTON_UP = $0080

; An extended control's record, from the *Toolbox Reference*'s chapter 28.

;; The bytes of an extended control's record.
CONTROL_RECORD_SIZE = $40

; The bits of a control's flags, from the *Toolbox Reference*'s chapter 4.

;; The bit of a control's flags for one that isn't visible.
CONTROL_INVISIBLE = $80

; The Control Manager's own values.

;; The tool set's number.
CONTROL_TOOL_SET = 16

;; The bytes of the tool set's block.
GLOBALS_SIZE = $9A

;; The tool set's version, 3.0.
TOOL_SET_VERSION = $0300

;; What <CtlStatus> gives for a tool set that is active.
CONTROL_ACTIVE = 6

;; A block that is never moved, in one bank.
BLOCK_ATTRIBUTES = $4010

; The errors, from the *Toolbox Reference*'s chapter 28.

;; The error for a tool set that hasn't started: cmNotInitialized.
ERROR_NOT_STARTED = $1002

;; The error for a control that its window doesn't have: noCtlInList.
ERROR_NOT_IN_LIST = $1003

;; The error for a window without controls, or no control: noCtlError.
ERROR_NO_CONTROL = $1004

;; The error for a window without extended controls: noSuperCtlError.
ERROR_NO_EXTENDED = $1005

;; The error where no control gets the keys: noCtlTargetError.
ERROR_NO_TARGET = $1006

;; The error for a call that is for extended controls only: notSuperCtlError.
ERROR_NOT_EXTENDED = $1007

;; The error for a control that can't get the keys: canNotBeTargetError.
ERROR_CANNOT_BE_TARGET = $1008

;; The error for a number that no control has: noSuchIDError.
ERROR_NO_SUCH_ID = $1009

;; The error for a template that is too short: tooFewParmsError.
ERROR_TOO_FEW_PARAMETERS = $100A

;; The error where no control can get the keys: noCtlToBeTargetError.
ERROR_NO_NEXT_TARGET = $100B

;; The error where there is no window, and for a tool set that needs the Window Manager: noWind_Err.
ERROR_NO_FRONT_WINDOW = $100C

; More messages to a definition procedure.

;; Draws the control, or one part.
MESSAGE_DRAW = 0

;; Asks for the rectangle to drag.
MESSAGE_DRAGGED_RECTANGLE = 1

;; Asks which part of the control a place is in.
MESSAGE_TEST = 2

;; The control goes away.
MESSAGE_DISPOSE = 4

;; The user has dragged the thumb.
MESSAGE_POSITION = 5

;; Asks for the limits for dragging the thumb.
MESSAGE_THUMB = 6

;; Asks the procedure to drag the control or its thumb itself.
MESSAGE_DRAG = 7

;; The mouse's button is down in the control.
MESSAGE_TRACK = 8

;; The control has another value.
MESSAGE_NEW_VALUE = 9

;; The control gets other parameters.
MESSAGE_NEW_PARAMETERS = 10

;; The control has moved.
MESSAGE_MOVE = 11

;; Offers the control an event.
MESSAGE_HANDLE_EVENT = 13

;; The control gets the keys now, or doesn't any more.
MESSAGE_CHANGE_TARGET = 14

;; Hides, erases or shows a control that is made of several.
MESSAGE_PARTS = 18

;; The window's state has changed.
MESSAGE_WINDOW_STATE = 19

;; The number of messages that the tables of the definition procedures have.
MESSAGES_KNOWN = 20

;; The argument of <MESSAGE_PARTS> to hide the control.
PARTS_HIDE = 0

;; The one to erase it.
PARTS_ERASE = 1

;; The one to show it.
PARTS_SHOW = 2

;; The one to draw it.
PARTS_DRAW = 3

; The parts of the controls.

;; The highlighted part of a control that isn't active.
PART_INACTIVE = $FF

;; A button.
PART_BUTTON = 2

;; A check box.
PART_CHECK_BOX = 3

;; A radio button.
PART_RADIO = 4

;; The up arrow of a scroll bar, or its left arrow.
PART_UP = 5

;; The part of a scroll bar before the thumb.
PART_PAGE_UP = 7

;; A size box.
PART_SIZE_BOX = 10

;; The thumb of a scroll bar. A part from $80 on can be dragged.
PART_THUMB = $81

;; The bit of a part that can be dragged.
PART_DRAGGED = $80

; The flags of a control.

;; A round button has a bold outline: it is the one that Return is for. A square one has a shadow.
BUTTON_BOLD = $01

;; A button has square corners.
BUTTON_SQUARE = $02

;; The bits with the family of a radio button.
FAMILY_MASK = $7F

;; A size box changes the window's size itself.
SIZE_BOX_WINDOW = $01

;; A static text has marks for other texts in it.
TEXT_SUBSTITUTE = $02

;; Those texts start with their length, where C's end with a zero.
TEXT_PASCAL_STRINGS = $01

; More flags of an extended control.

;; The definition procedure is a resource or one of the ROM's: fCtlProcNotPtr.
CONTROL_PROCEDURE_NUMBER = $1000

;; The control is made of several: fCtlIsMultiPart.
CONTROL_HAS_PARTS = $0400

;; The bits with the kind of the reference to the color table.
COLORS_KIND_MASK = $0C

;; The kind of a resource's number.
COLORS_RESOURCE = $08

;; The bit in the high word of the definition procedure's address for an extended control.
CONTROL_EXTENDED = $8000

;; The bits of the number of one of the ROM's definition procedures.
ROM_KINDS = $7F

;; The limit for those numbers. <RomKinds> has one less.
ROM_KINDS_END = 15

;; The bytes of the record of a button that isn't extended.
BUTTON_RECORD_SIZE = $28

;; The bytes of the record of a scroll bar that isn't extended.
SCROLL_RECORD_SIZE = $38

; Templates.

;; The least number of parameters in a template.
TEMPLATE_LEAST = 6

;; The number of parameters of a button's template that has its color table's reference.
COUNT_WITH_COLORS = 8

;; That of the template of a check box or a radio button with one.
COUNT_WITH_BOX_COLORS = 9

;; That of a scroll bar's template without one.
SCROLL_COUNT_WITHOUT_COLORS = 9

;; That of the template of a static text with a justification.
COUNT_WITH_JUSTIFICATION = 9

;; That of a size box's template with one.
SIZE_COUNT_WITH_COLORS = 7

;; The kind of reference for a resource with a list of the numbers of templates in resources.
TEMPLATE_RESOURCE_LIST = 9

; The frame of a window.

;; The window is the active one.
FRAME_HIGHLIGHTED = $01

;; The controls are active also while the window isn't: fCtlTie.
FRAME_CONTROLS_INDEPENDENT = $08

;; The window is visible.
FRAME_VISIBLE = $20

; QuickDraw II.

;; The bit of the master scan line control byte for a screen of 640 columns.
MASTER_SCB_640 = $80

;; The place in a region of the rectangle around it.
VISIBLE_REGION_BOX = 2

;; The font flags while text and icons are drawn.
FONT_FLAGS_ICONS = 4

;; The text mode that draws the characters and their background.
TEXT_MODE_COPY = 0

;; The place of a pattern's last word.
PATTERN_LAST = 30

;; The bit of a color for a pattern of two colors.
COLOR_DOTTED = $0100

;; The color that <WhitePattern> has.
PATTERN_WHITE = $F0

;; The bytes of a rectangle.
RECTANGLE_BYTES = 8

;; The least height of a scroll bar's thumb.
THUMB_LEAST = 8

; The icons, by their characters in the fonts. The next character is the icon while it is highlighted.

;; An empty check box. Two characters on is the one with a cross.
ICON_CHECK_BOX = 0

;; An empty radio button. Two characters on is the one that is on.
ICON_RADIO = 4

;; The up arrow.
ICON_UP = 8

;; The down arrow.
ICON_DOWN = 10

;; The left arrow.
ICON_LEFT = 12

;; The right arrow.
ICON_RIGHT = 14

;; The size box.
ICON_SIZE_BOX = 16

; The operating system.

;; Where the message for a resource that can't be loaded is made, in bank $00.
FAILURE_TEXT = $02A0

;; A parameter of a scroll bar that stays as it is.
SAME_VALUE = $FFFF

;; The mask for the event of the button's release.
RELEASE_EVENTS = 4

; The port of a window.

;; The place of the port in a window's record.
WINDOW_PORT = 4

;; The place in a port of the first byte that <KeepDrawingState> copies.
PORT_KEPT = $20

;; The number of bytes that it copies.
PORT_KEPT_BYTES = $70

; Blocks and targets.

;; The control gets the keys: fCtlTarget.
CONTROL_IS_TARGET = $8000

;; The kind of a reference that is a handle.
REFERENCE_HANDLE = 1

;; The kind of one that is a resource's number.
REFERENCE_RESOURCE = 2

;; The least size of an extended control's record.
RECORD_LEAST = $40

; The places in a scroll bar's color table.

;; The place of the color for the boxes of the arrows. The next one is for a highlighted arrow.
SCROLL_COLOR_ARROW = 2

;; The place of the thumb's color.
SCROLL_COLOR_THUMB = 8

;; The place of the color between the arrows.
SCROLL_COLOR_PAGE = 12

; The variables of a call, which <BeginCall> has the direct page start at.

;; The control's handle.
ControlHandle = $01

;; The pointer to its record.
ControlPointer = $05

;; The pointer to the window's record.
WindowRecord = $09

;; The pointer to the control's color table.
ColorPointer = $11

;; The top of a rectangle, most often the control's.
BoxTop = $15

;; Its left side.
BoxLeft = $17

;; Its bottom.
BoxBottom = $19

;; Its right side.
BoxRight = $1B

;; The mouse's line.
MouseLine = $25

;; The mouse's column.
MouseColumn = $27

;; The long word that goes with a message to a definition procedure, and its result.
Argument = $29

;; A value for one routine.
Work = $2D

;; The pointer to the program's port.
KeptPort = $3D

;; The pointer to the tool set's own block.
GlobalPointer = $41

;; The caller's direct page.
KeptPage = $46

;; The call's last parameter: a control's handle or the pointer to a window, as each call has it.
Subject = $4E

; The Toolbox's calls that this code makes.

;; The number of the Toolbox's call <SetWAP>.
TOOL_SET_WAP = $0D01

;; The number of the Toolbox's call NewHandle.
TOOL_NEW_HANDLE = $0902

;; The number of the Toolbox's call DisposeHandle.
TOOL_DISPOSE_HANDLE = $1002

;; The number of the Toolbox's call GetHandleSize.
TOOL_GET_HANDLE_SIZE = $1802

;; The number of the Toolbox's call FindHandle.
TOOL_FIND_HANDLE = $1A02

;; The number of the Toolbox's call HUnlock.
TOOL_H_UNLOCK = $2202

;; The number of the Toolbox's call BlockMove.
TOOL_BLOCK_MOVE = $2B02

;; The number of the Toolbox's call <SysFailMgr>.
TOOL_SYS_FAIL_MGR = $1503

;; The number of the Toolbox's call <Apple2gsToolbox:ReadMouse>.
TOOL_READ_MOUSE = $1703

;; The number of the Toolbox's call GetCodeResConverter.
TOOL_GET_CODE_RES_CONVERTER = $3403

;; The number of the Toolbox's call <Apple2gsToolbox:GetMasterSCB>.
TOOL_GET_MASTER_SCB = $1704

;; The number of the Toolbox's call <Apple2gsToolbox:SetPort>.
TOOL_SET_PORT = $1B04

;; The number of the Toolbox's call <Apple2gsToolbox:GetPort>.
TOOL_GET_PORT = $1C04

;; The number of the Toolbox's call <Apple2gsToolbox:GetPortRect>.
TOOL_GET_PORT_RECT = $2004

;; The number of the Toolbox's call <Apple2gsToolbox:SetOrigin>.
TOOL_SET_ORIGIN = $2304

;; The number of the Toolbox's call <Apple2gsToolbox:SetPenSize>.
TOOL_SET_PEN_SIZE = $2C04

;; The number of the Toolbox's call <Apple2gsToolbox:SetPenPat>.
TOOL_SET_PEN_PAT = $3004

;; The number of the Toolbox's call <Apple2gsToolbox:SetPenMask>.
TOOL_SET_PEN_MASK = $3204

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

;; The number of the Toolbox's call <Apple2gsToolbox:PtInRect>.
TOOL_PT_IN_RECT = $4F04

;; The number of the Toolbox's call <Apple2gsToolbox:FrameRect>.
TOOL_FRAME_RECT = $5304

;; The number of the Toolbox's call <Apple2gsToolbox:EraseRect>.
TOOL_ERASE_RECT = $5504

;; The number of the Toolbox's call <Apple2gsToolbox:FillRect>.
TOOL_FILL_RECT = $5704

;; The number of the Toolbox's call <Apple2gsToolbox:FrameRRect>.
TOOL_FRAME_R_RECT = $5D04

;; The number of the Toolbox's call <Apple2gsToolbox:FillRRect>.
TOOL_FILL_R_RECT = $6104

;; The number of the Toolbox's call <Apple2gsToolbox:GlobalToLocal>.
TOOL_GLOBAL_TO_LOCAL = $8504

;; The number of the Toolbox's call <Apple2gsToolbox:SetFont>.
TOOL_SET_FONT = $9404

;; The number of the Toolbox's call <Apple2gsToolbox:GetFont>.
TOOL_GET_FONT = $9504

;; The number of the Toolbox's call <Apple2gsToolbox:GetFontInfo>.
TOOL_GET_FONT_INFO = $9604

;; The number of the Toolbox's call <Apple2gsToolbox:SetFontFlags>.
TOOL_SET_FONT_FLAGS = $9804

;; The number of the Toolbox's call <Apple2gsToolbox:GetFontFlags>.
TOOL_GET_FONT_FLAGS = $9904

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

;; The number of the Toolbox's call <Apple2gsToolbox:SetBackColor>.
TOOL_SET_BACK_COLOR = $A204

;; The number of the Toolbox's call <Apple2gsToolbox:DrawChar>.
TOOL_DRAW_CHAR = $A404

;; The number of the Toolbox's call <Apple2gsToolbox:DrawString>.
TOOL_DRAW_STRING = $A504

;; The number of the Toolbox's call <Apple2gsToolbox:StringWidth>.
TOOL_STRING_WIDTH = $A904

;; The number of the Toolbox's call <Apple2gsToolbox:CharBounds>.
TOOL_CHAR_BOUNDS = $AC04

;; The number of the Toolbox's call <DrawPicture>.
TOOL_DRAW_PICTURE = $BA04

;; The number of the Toolbox's call <Apple2gsToolbox:GetVisHandle>.
TOOL_GET_VIS_HANDLE = $C904

;; The number of the Toolbox's call <Apple2gsToolbox:SetFontID>.
TOOL_SET_FONT_ID = $D004

;; The number of the Toolbox's call <Apple2gsToolbox:GetFontID>.
TOOL_GET_FONT_ID = $D104

;; The number of the Toolbox's call <GetNextEvent>.
TOOL_GET_NEXT_EVENT = $0A06

;; The number of the Toolbox's call <GetMouse>.
TOOL_GET_MOUSE = $0C06

;; The number of the Toolbox's call <Multiply>.
TOOL_MULTIPLY = $090B

;; The number of the Toolbox's call <LongDivide>.
TOOL_LONG_DIVIDE = $0D0B

;; The number of the Toolbox's call <HexIt>.
TOOL_HEX_IT = $2A0B

;; The number of the Toolbox's call <FrontWindow>.
TOOL_FRONT_WINDOW = $150E

;; The number of the Toolbox's call <GrowWindow>.
TOOL_GROW_WINDOW = $1B0E

;; The number of the Toolbox's call <SizeWindow>.
TOOL_SIZE_WINDOW = $1C0E

;; The number of the Toolbox's call <InvalRect>.
TOOL_INVAL_RECT = $3A0E

;; The number of the Toolbox's call <StartDrawing>.
TOOL_START_DRAWING = $4D0E

;; The number of the Toolbox's call <GDRPrivate>.
TOOL_GDR_PRIVATE = $540E

;; The number of the Toolbox's call <CompileText>.
TOOL_COMPILE_TEXT = $600E

;; The number of the Toolbox's call <GetPopUpDefProc>.
TOOL_GET_POP_UP_DEF_PROC = $3B0F

;; The number of the Toolbox's call <HideControl>.
TOOL_HIDE_CONTROL = $0E10

;; The number of the Toolbox's call <ShowControl>.
TOOL_SHOW_CONTROL = $0F10

;; The number of the Toolbox's call <HiliteControl>.
TOOL_HILITE_CONTROL = $1110

;; The number of the Toolbox's call <MoveControl>.
TOOL_MOVE_CONTROL = $1610

;; The number of the Toolbox's call <SetCtlValue>.
TOOL_SET_CTL_VALUE = $1910

;; The number of the Toolbox's call <DragRect>.
TOOL_DRAG_RECT = $1D10

;; The number of the Toolbox's call <SetCtlParamPtr>.
TOOL_SET_CTL_PARAM_PTR = $3410

;; The number of the Toolbox's call <GetCtlParamPtr>.
TOOL_GET_CTL_PARAM_PTR = $3510

;; The number of the Toolbox's call SpecialRect.
TOOL_SPECIAL_RECT = $0C12

;; The number of the Toolbox's call <LETextBox2>.
TOOL_LE_TEXT_BOX2 = $2014

;; The number of the Toolbox's call <GetLEDefProc>.
TOOL_GET_LE_DEF_PROC = $2414

;; The number of the Toolbox's call <GetListDefProc>.
TOOL_GET_LIST_DEF_PROC = $0E1C

;; The number of the Toolbox's call LoadResource.
TOOL_LOAD_RESOURCE = $0E1E

;; The number of the Toolbox's call <ReleaseResource>.
TOOL_RELEASE_RESOURCE = $171E

;; The number of the Toolbox's call ResourceConverter.
TOOL_RESOURCE_CONVERTER = $281E

;; The number of the Toolbox's call TEGetDefProc.
TOOL_TE_GET_DEF_PROC = $2222
