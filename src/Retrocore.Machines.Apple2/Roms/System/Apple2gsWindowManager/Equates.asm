; retrocore: style=strict
;; Constants and names of the Window Manager.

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

; The tool sets' own vector, in ROM 03.

;; A vector in RAM for three routines of the Control and Window Managers, so that a patch can take them. X has which:
;; 0 for the Control Manager's <SendMessage>, and 2 and 4 for two of the Window Manager's. The ROM has it go to a
;; table in bank $FE with where each goes on.
ToolPatchVector = $E101BC

; What the Window and Menu Managers share, in the Menu Manager's part of the bank.

;; Pushes the pointer to a place in the direct page, whose offset is in A, under the return address.
PushVariable = $FD8F64

;; Makes a block of A bytes for the user ID in Y. A and X have its handle.
NewPlainBlock = $FD8F7A

;; Makes a fixed block of A bytes for the user ID in Y. A and X have its handle.
NewFixedBlock = $FD8F7F

;; Makes a block of A bytes with the attributes X for the user ID in Y. A and X have its handle.
NewBlock = $FD8F82

;; Ends a call without parameters and without an error.
EndWithNone = $FD8FA3

;; Ends a call with 2 bytes of parameters, without an error.
EndWithWord = $FD8FAB

;; Ends a call with 4 bytes of parameters, without an error.
EndWithLong = $FD8FB3

;; Ends a call with 4 bytes of parameters, and the error or 0 in Y.
EndWithLongAndError = $FD8FB6

;; Ends a call with 6 bytes of parameters, without an error.
EndWithThreeWords = $FD8FBB

;; Ends a call with 6 bytes of parameters, and the error or 0 in Y.
EndWithThreeAndError = $FD8FBE

;; Ends a call with 8 bytes of parameters, without an error.
EndWithTwoLongs = $FD8FC3

;; Ends a call with 10 bytes of parameters, without an error.
EndWithFiveWords = $FD8FCB

;; Ends a call with 12 bytes of parameters, without an error.
EndWithThreeLongs = $FD8FD3

;; Ends a call with 16 bytes of parameters, without an error.
EndWithFourLongs = $FD8FE3

;; Ends a call with 26 bytes of parameters, without an error.
EndWithThirteenWords = $FD8FF3

;; Ends a call with X bytes of parameters, and the error or 0 in Y.
EndWithBytes = $FD9001

; The record of a control, from the *Toolbox Reference*'s chapter 4. An extended control, which NewControl2 makes,
; has all of it, and an old one ends after its color table.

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

; The Window Manager's own block, which <GetWindowMgrGlobals> gives.

;; The place of the width of an upright line: 1, or 2 on a screen of 640 columns.
GLOBALS_LINE_WIDTH = 0

;; The place of the height of a title bar.
GLOBALS_TITLE_HEIGHT = 2

;; The place of the base line of the title in it.
GLOBALS_TITLE_BASE = 4

;; The place of the height of an icon.
GLOBALS_ICON_HEIGHT = 6

;; The place of its width.
GLOBALS_ICON_WIDTH = 8

;; The place of the pointer to the color table for windows without one.
GLOBALS_COLORS = $0A

;; The place of the handle of the font of icons.
GLOBALS_ICONS = $0E

;; The place of a word that isn't 0 on a screen of 640 columns.
GLOBALS_SCREEN_640 = $12

;; The place of a pattern that <LoadPattern> makes.
GLOBALS_PATTERN = $14

;; The place of the program's direct page.
GLOBALS_PROGRAM_PAGE = $34

;; The place of the program's data bank, in the high byte.
GLOBALS_PROGRAM_BANK = $36

;; The place of the parameters for <Apple2gsToolbox:PaintPixels>: the pointer to the source's record.
GLOBALS_PAINT_SOURCE = $38

;; The place of the pointer to the target's record.
GLOBALS_PAINT_TARGET = $3C

;; The place of the pointer to the source's rectangle.
GLOBALS_PAINT_FROM = $40

;; The place of the pointer to the target's place.
GLOBALS_PAINT_TO = $44

;; The place of the handle of the region to draw in.
GLOBALS_PAINT_CLIP = $4A

;; The place of a word that isn't 0 to have the part <DRAW_OTHER> of a frame be drawn. The ROM only clears it.
GLOBALS_HAS_DRAW_PART = $50

;; The place of a rectangle that nothing uses.
GLOBALS_UNUSED_BOX = $52

;; The place of 6 bytes that nothing uses.
GLOBALS_UNUSED_PLACE = $5C

;; The place of the record for the screen's pixels, as <Apple2gsToolbox:GetPortLoc> stores it.
GLOBALS_SCREEN = $62

;; The place of the screen's rectangle in it.
GLOBALS_SCREEN_BOX = $6A

;; The place of the pointer to the picture's pixels.
GLOBALS_PICTURE_PIXELS = $74

;; The place of its rectangle.
GLOBALS_PICTURE_BOX = $7A

;; The place of the rectangle that the mouse can drag another in.
GLOBALS_LIMIT = $82

;; The place of the rectangle that the mouse may leave it into.
GLOBALS_SLOP = $8A

;; The place of the Window Manager's port. A window's record would start at 4 bytes before it, so that a definition
;; procedure can get the record as its window.
GLOBALS_PORT = $96

;; The place of the bounds of that port: the screen.
GLOBALS_PORT_BOUNDS = $9E

;; The place of the handle of that port's clipping region.
GLOBALS_CLIP = $AE

;; The place of the handle of its visible region.
GLOBALS_VISIBLE = $B2

;; The place of the pointer to that window's definition procedure.
GLOBALS_DEFINITION = $140

;; The place of the handle of its first control: the first of the frame that is worked on.
GLOBALS_CONTROLS = $15C

;; The place of the bits of its frame.
GLOBALS_FRAME = $164

;; The place of the pointer to the font of icons in the ROM.
GLOBALS_ICON_FONT = $1A4

;; The place of the flags of <WindowGlobal>.
GLOBALS_FLAGS = $1AA

;; The place of the rectangle of a window before it moves.
GLOBALS_MOVED_FROM = $1B0

;; The place of the one after it.
GLOBALS_MOVED_TO = $1B8

;; The place of the part that <TaskMaster> found.
GLOBALS_FOUND = $1C0

;; The place of the parameters for <WINDOW_MESSAGE_CALL>: which call it is.
GLOBALS_CALL_CODE = $1C2

;; The place of a title that has been made shorter.
GLOBALS_TITLE = $1D2

; A window's record, from the *Toolbox Reference*'s chapters 25 and 52. What comes after the title is the standard
; definition procedure's own.

;; The place of the pointer to the record of the window behind it, or 0.
WINDOW_NEXT = 0

;; The place of the window's port. Programs use the pointer to this.
WINDOW_PORT = 4

;; The place of the port's bounds: the top.
WINDOW_BOUNDS_TOP = $0C

;; The place of their left side.
WINDOW_BOUNDS_LEFT = $0E

;; The place of their right side.
WINDOW_BOUNDS_RIGHT = $12

;; The place of the port's rectangle: its top.
WINDOW_BOX_TOP = $14

;; The place of its left side.
WINDOW_BOX_LEFT = $16

;; The place of its bottom.
WINDOW_BOX_BOTTOM = $18

;; The place of its right side.
WINDOW_BOX_RIGHT = $1A

;; The place of the handle of the port's visible region.
WINDOW_VISIBLE = $20

;; The place of the port's background pattern.
WINDOW_BACKGROUND = $24

;; The place of the pointer to the window's definition procedure.
WINDOW_DEFINITION = $AE

;; The place of the long word for the program.
WINDOW_REFERENCE = $B2

;; The place of the pointer to the program's routine that draws the content, or 0.
WINDOW_CONTENT_DRAW = $B6

;; The place of the handle of the region of all of the window.
WINDOW_STRUCTURE = $BE

;; The place of the handle of the region of its content.
WINDOW_CONTENT = $C2

;; The place of the handle of the region that is to be drawn.
WINDOW_UPDATE = $C6

;; The place of the handle of the window's first control.
WINDOW_CONTROLS = $CA

;; The place of the handle of the frame's first control.
WINDOW_FRAME_CONTROLS = $CE

;; The place of the bits of the window's frame.
WINDOW_FRAME = $D2

;; The place of the pointer to the title, or its handle with bit 31.
WINDOW_TITLE = $D4

;; The place of the title's width.
WINDOW_TITLE_WIDTH = $D8

;; The place of the bits that the origin's column can have.
WINDOW_ORIGIN_MASK = $DA

;; The place of the rectangle that the window gets when it is zoomed, or had before.
WINDOW_ZOOM = $DC

;; The place of the pointer to the color table, its handle with bit 31, or 0.
WINDOW_COLORS = $E4

;; The place of the content's origin: the line.
WINDOW_ORIGIN_LINE = $E8

;; The place of its column.
WINDOW_ORIGIN_COLUMN = $EA

;; The place of the height of the data.
WINDOW_DATA_HEIGHT = $EC

;; The place of its width.
WINDOW_DATA_WIDTH = $EE

;; The place of the greatest height of the content.
WINDOW_GROW_HEIGHT = $F0

;; The place of its greatest width.
WINDOW_GROW_WIDTH = $F2

;; The place of how many lines an arrow scrolls.
WINDOW_SCROLL_LINES = $F4

;; The place of how many columns it does.
WINDOW_SCROLL_COLUMNS = $F6

;; The place of how many lines a page scrolls, or 0.
WINDOW_PAGE_LINES = $F8

;; The place of how many columns it does, or 0.
WINDOW_PAGE_COLUMNS = $FA

;; The place of the long word for the routine that draws the information bar.
WINDOW_INFO_REFERENCE = $FC

;; The place of the information bar's height.
WINDOW_INFO_HEIGHT = $100

;; The place of the origin for the other state of the zoom box.
WINDOW_ZOOMED_ORIGIN = $102

;; The place of the pointer to the program's routine that draws the information bar.
WINDOW_INFO_DRAW = $106

; The parameters for <NewWindow>, from the *Toolbox Reference*'s chapter 25.

;; The place of the bits for the window's frame.
PARAMETERS_FRAME = 2

;; The place of the pointer to the title.
PARAMETERS_TITLE = 4

;; The place of the long word for the program.
PARAMETERS_REFERENCE = 8

;; The place of the pointer to the color table.
PARAMETERS_COLORS = $14

;; The place of the pointer to the definition procedure, or 0.
PARAMETERS_DEFINITION = $32

;; The place of the pointer to the routine that draws the content.
PARAMETERS_CONTENT_DRAW = $3A

;; The place of the window's rectangle.
PARAMETERS_POSITION = $3E

;; The place of the pointer to the window in front of it. All bits are 1 for no window.
PARAMETERS_BEHIND = $46

;; The place of the pointer to the window's record, or 0. In a template of <NewWindow2>, it is the reference to the
;; templates of the controls.
PARAMETERS_STORAGE = $4A

;; The place in a template of <NewWindow2> of the kinds of its references.
PARAMETERS_REFERENCE_KINDS = $4E

; A window's color table, from the *Toolbox Reference*'s chapter 25.

;; The place of the color of the frame.
WINDOW_COLORS_FRAME = 0

;; The place of the colors of the title and of an inactive title bar.
WINDOW_COLORS_TITLE = 2

;; The place of the color and the kind of the title bar.
WINDOW_COLORS_TITLE_BAR = 4

;; The place of the color of the size box. An alert's frame has its middle outline there.
WINDOW_COLORS_SIZE_BOX = 6

;; The place of the color of the information bar. An alert's frame has its inner outline there.
WINDOW_COLORS_INFO_BAR = 8

; A task record: an event record and more, from the *Toolbox Reference*'s chapters 25 and 52.

;; The place of what the kind has to say.
TASK_MESSAGE = 2

;; The place of the ticks when it happened.
TASK_TIME = 6

;; The place of the mouse's place: its line.
TASK_LINE = $0A

;; The place of its column.
TASK_COLUMN = $0C

;; The place of the state of the modifier keys.
TASK_MODIFIERS = $0E

;; The place of what <TaskMaster> found: a window, or a menu and its item.
TASK_DATA = $10

;; The place of the bits with what <TaskMaster> is to do.
TASK_MASK = $14

;; The place of the ticks at the last click.
TASK_CLICK_TIME = $18

;; The place of the number of clicks.
TASK_CLICK_COUNT = $1C

;; The place of the handle of the control.
TASK_CONTROL = $1E

;; The place of its part.
TASK_PART = $22

;; The place of its number.
TASK_CONTROL_ID = $26

;; The place of the last click: its line.
TASK_CLICK_LINE = $2A

;; The place of its column.
TASK_CLICK_COLUMN = $2C

; What the records of a window's scroll bars, title bar and information bar have.

;; The place of the pointer to the window, in those of the two other bars.
FRAME_CONTROL_WINDOW = $1C

;; The place of the part of the data that shows, in a scroll bar's.
FRAME_CONTROL_VIEW = $1C

;; The place of the size of the data.
FRAME_CONTROL_TOTAL = $1E

;; The place of the value that the content was last scrolled to, for a scroll bar.
FRAME_CONTROL_KNOWN_VALUE = $20

;; The place of the control's kind, in its long word for the program: a value such as <FRAME_KIND_TITLE>.
FRAME_CONTROL_KIND = $22

; The parameters of <WINDOW_MESSAGE_CALL>, which are in the tool set's block from <GLOBALS_CALL_CODE> on.

;; The place of a word that is 0 for the Window Manager's own calls.
CALL_PARAMETERS_KIND = 2

;; The place of the call's long word.
CALL_PARAMETERS_LONG = 4

;; The place of one word more.
CALL_PARAMETERS_MORE = 8

; The Memory Manager's handles, from the *Toolbox Reference*'s chapter 12.

;; The place of a handle's attributes in its record, after the block's address.
HANDLE_ATTRIBUTES = 4

;; The attribute of a block that can't be moved.
ATTRIBUTE_LOCKED = $8000

; The Event Manager's kinds of events and modifiers, from the *Toolbox Reference*'s chapter 7.

;; The kind of the event for a key.
EVENT_KEY = 3

;; The bit of the mouse button in the modifiers: the button is up.
MODIFIER_BUTTON_UP = $0080

; The Window Manager's own values.

;; The tool set's number.
WINDOW_TOOL_SET = 14

;; The bytes of the tool set's block.
GLOBALS_SIZE = $1F2

;; What <WindStatus> gives for a tool set that is active.
WINDOW_ACTIVE = $12

;; The tool set's version, 3.0.
WINDOW_VERSION = $0300

;; The first of the bytes in the Event Manager's direct page that the tool set has.
PAGE_FIRST = $80

;; What a window's record has before the definition procedure's own part.
WINDOW_RECORD_MORE = $D4

;; The place of the last word of a window's record of the standard definition procedure.
WINDOW_RECORD_LAST = $108

;; The bytes that the standard definition procedure adds for parameters without the pointer to a record.
STANDARD_RECORD_MORE = $36

;; The size of <NewWindow>'s parameters.
PARAMETERS_BYTES = $4E

;; The size of <NewWindow2>'s template.
TEMPLATE_BYTES = $50

;; Each half of the pointer that is for the place before the first window.
NO_WINDOW = $FFFF

;; The low word of the one for the place after the last window.
LAST_PLACE = $FFFE

;; What a program's pointer to a window is after its record: the port.
WINDOW_POINTER_PORT = 4

; The errors, from the *Toolbox Reference*'s chapter 25.

;; The error for parameters of a wrong size: paramLenErr.
ERROR_PARAMETERS = $0E01

;; The error for no room for a record: allocateErr.
ERROR_NO_MEMORY = $0E02

;; The error for reserved bits in a task mask: taskMaskErr.
ERROR_TASK_MASK = $0E03

;; The error for a text that gets too long: compileTooLarge.
ERROR_TEXT_TOO_LONG = $0E04

; A window's frame.

;; The window is the active one.
FRAME_HIGHLIGHTED = $0001

;; It has its other size: it is zoomed.
FRAME_ZOOMED = $0002

;; <NewWindow> has made the block for its record.
FRAME_ALLOCATED = $0004

;; The controls are active also while the window isn't: fCtlTie.
FRAME_CONTROLS_INDEPENDENT = $0008

;; It has an information bar.
FRAME_INFO_BAR = $0010

;; It is visible.
FRAME_VISIBLE = $0020

;; A click that makes the window active goes on to its content.
FRAME_QUICK_CONTENT = $0040

;; The user can drag it.
FRAME_CAN_MOVE = $0080

;; The size of the data is no limit for the window's size.
FRAME_FLEXIBLE = $0200

;; It has a size box.
FRAME_SIZE_BOX = $0400

;; It has a scroll bar at the bottom.
FRAME_BOTTOM_BAR = $0800

;; It has a scroll bar at the right.
FRAME_RIGHT_BAR = $1000

;; It is an alert's.
FRAME_ALERT = $2000

;; It has a title bar.
FRAME_TITLE_BAR = $8000

;; The bit in a window's record, and in what <FindWindow> gives, for a window that isn't the program's: a desk
;; accessory's.
WINDOW_SYSTEM = $8000

; The messages to a window's definition procedure, from the *Toolbox Reference*'s chapter 25. From 5 on, they are the
; ROM's.

;; Draws the frame, or a part of it.
WINDOW_MESSAGE_DRAW = 0

;; Asks what part of the window a place is in.
WINDOW_MESSAGE_HIT = 1

;; Finds the window's regions.
WINDOW_MESSAGE_REGIONS = 2

;; The window is new.
WINDOW_MESSAGE_NEW = 3

;; The window goes away.
WINDOW_MESSAGE_DISPOSE = 4

;; Asks for the routine that draws the outline while the window is dragged, or 0 for the standard one.
WINDOW_MESSAGE_DRAG = 5

;; Draws the outline while the window's size is dragged. The result is 0 to have the standard one be drawn.
WINDOW_MESSAGE_GROW = 6

;; Asks for the pointer to the window's rectangle.
WINDOW_MESSAGE_POSITION = 8

;; Asks for the window to put it behind.
WINDOW_MESSAGE_BEHIND = 9

;; A call for the window's values. The argument is the pointer to its parameters.
WINDOW_MESSAGE_CALL = 10

;; A part that the standard definition procedure doesn't draw.
DRAW_OTHER = 3

; The calls for <WINDOW_MESSAGE_CALL>.

;; Sets the bits that the origin's column can have.
FRAME_CALL_SET_ORIGIN_MASK = 0

;; Sets the greatest size of the content.
FRAME_CALL_SET_GROW_LIMITS = 1

;; Sets how far an arrow scrolls.
FRAME_CALL_SET_SCROLL = 2

;; Sets how far a page scrolls.
FRAME_CALL_SET_PAGE = 3

;; Sets the long word for the information bar's routine.
FRAME_CALL_SET_INFO_REFERENCE = 4

;; Sets that routine.
FRAME_CALL_SET_INFO_DRAW = 5

;; Sets the content's origin.
FRAME_CALL_SET_ORIGIN = 6

;; Sets the size of the data.
FRAME_CALL_SET_DATA_SIZE = 7

;; Sets the rectangle for the zoom box.
FRAME_CALL_SET_ZOOM = 8

;; Sets the title.
FRAME_CALL_SET_TITLE = 9

;; Sets the color table.
FRAME_CALL_SET_COLORS = 10

;; Sets the frame's bits.
FRAME_CALL_SET_FRAME = 11

;; Gives the bits that the origin's column can have. Nothing makes this call.
FRAME_CALL_GET_ORIGIN_MASK = 12

;; Gives the greatest size of the content.
FRAME_CALL_GET_GROW_LIMITS = 13

;; Gives how far an arrow scrolls.
FRAME_CALL_GET_SCROLL = 14

;; Gives how far a page scrolls.
FRAME_CALL_GET_PAGE = 15

;; Gives the long word for the information bar's routine.
FRAME_CALL_GET_INFO_REFERENCE = 16

;; Gives that routine.
FRAME_CALL_GET_INFO_DRAW = 17

;; Gives the content's origin.
FRAME_CALL_GET_ORIGIN = 18

;; Gives the size of the data.
FRAME_CALL_GET_DATA_SIZE = 19

;; Gives the rectangle for the zoom box.
FRAME_CALL_GET_ZOOM = 20

;; Gives the title.
FRAME_CALL_GET_TITLE = 21

;; Gives the color table.
FRAME_CALL_GET_COLORS = 22

;; Gives the frame's bits. Nothing makes this call.
FRAME_CALL_GET_FRAME = 23

;; Gives the rectangle of the information bar.
FRAME_CALL_GET_INFO_BOX = 24

;; Draws the information bar.
FRAME_CALL_DRAW_INFO = 25

;; Has drawing go to the information bar.
FRAME_CALL_START_INFO = 26

;; Has it not go there any more.
FRAME_CALL_END_INFO = 27

;; Zooms the window.
FRAME_CALL_ZOOM = 28

;; Has drawing go to the content.
FRAME_CALL_START_DRAWING = 29

;; The window moves.
FRAME_CALL_MOVING = 30

;; The user is about to drag the window's size.
FRAME_CALL_GROWING = 31

;; The window gets another size.
FRAME_CALL_RESIZING = 32

;; Does what <TaskMaster> does for a click in the window.
FRAME_CALL_TASK = 33

; What <FindWindow> and <TaskMaster> give, from the *Toolbox Reference*'s chapter 25.

;; The desktop.
FOUND_DESKTOP = 16

;; The menu bar.
FOUND_MENU_BAR = 17

;; A desk accessory's window took the click.
FOUND_SYSTEM_CLICK = 18

;; A window's content.
FOUND_CONTENT = 19

;; The part to drag a window at.
FOUND_DRAG = 20

;; The size box.
FOUND_GROW = 21

;; The close box.
FOUND_CLOSE = 22

;; The zoom box.
FOUND_ZOOM = 23

;; The information bar.
FOUND_INFO = 24

;; A menu item with a number from 250 to 255.
FOUND_SPECIAL = 25

;; A menu item with a number up to 249.
FOUND_DESK_ACCESSORY = 26

;; Another part of the frame.
FOUND_FRAME = 27

;; A menu item that isn't active.
FOUND_INACTIVE_ITEM = 28

;; A desk accessory has been closed.
FOUND_CLOSED = 29

;; A desk accessory has taken an item of the Edit menu.
FOUND_EDITED = 30

;; The mouse's button was down in the zoom box, but released elsewhere.
FOUND_TRACKED_ZOOM = 31

;; A part of the frame in a window that isn't active, or one that isn't a scroll bar.
FOUND_FRAME_CONTROL = 32

;; A control took the event.
FOUND_CONTROL = 33

;; A control took a menu item.
FOUND_CONTROL_MENU = 34

; The desktop.

;; The desktop is drawn in the color in the low word of <DesktopPattern>: the kind $40.
DESKTOP_COLOR = $4000

;; The kind in the high byte for the pointer to a pattern.
DESKTOP_KIND_PATTERN = $80

;; A command of <DesktopCommand> that finds what the desktop is. The Message Center has it for the first time.
DESKTOP_START = 8

; The Event Manager.

;; The kind of the event for a window to be drawn.
EVENT_UPDATE = 6

;; The kind of the event for the mouse's button.
EVENT_MOUSE_DOWN = 1

;; The kind of the event for a window that has become active, or no longer is.
EVENT_ACTIVATE = 8

; The Message Center, from the *Toolbox Reference*'s volume 3.

;; Its action that gives a message.
MESSAGE_GET = 2

;; The kind of the message with the desktop's pattern or picture.
MESSAGE_DESKTOP = 2

; The flags of <DragRect>, from the *Toolbox Reference*'s chapter 4. The high byte is the grid.

;; The bits with the direction: 0 for both, 1 for columns only, and 2 for lines only.
DRAG_AXIS_MASK = $03

;; The rectangle's top left corner stays where it is.
DRAG_RUBBER_BAND = $04

;; The program's routine draws the outline.
DRAG_OWN_ROUTINE = $08

;; The limits are the least and the greatest changes, not a rectangle.
DRAG_LIMITS_ARE_CHANGES = $10

;; The rectangle that the pointer is for changes with the outline.
DRAG_STORE_BOX = $20

;; The limits are for the mouse, not for the rectangle. The *Toolbox Reference* doesn't have this one.
DRAG_LIMITS_FROM_START = $40

;; The program's routine is called also while the mouse doesn't move, with one word more. It doesn't have this one
;; either.
DRAG_CALL_ALWAYS = $80

;; The pen mode that draws with exclusive or.
PEN_MODE_XOR = 2

;; The mask for the event of the button's release.
MOUSE_UP_EVENTS = 4

; A window's port.

;; The place in a window's record of the word with <WINDOW_SYSTEM>: the high bytes of the pointer to the port's
;; pixels.
WINDOW_SYSTEM_FLAG = 8

; The order of the windows.

;; A flag for <ReorderWindow> to have the first visible window be the active one.
ORDER_ACTIVATE = 1

; More of the Control Manager.

;; The flag of an extended control that is to be told of the window's size: fCtlTellAboutSize.
CONTROL_WANTS_WINDOW_SIZE = $0800

;; The message for that.
MESSAGE_WINDOW_SIZE = 16

; The bits of a task mask, from the *Toolbox Reference*'s chapters 25 and 52. Each has <TaskMaster> do something. The
; last five are in the high word.

;; It looks for a menu item with the key: tmMenuKey.
TASK_MENU_KEY = $0001

;; It draws windows: tmUpdate.
TASK_UPDATE = $0002

;; It finds where the mouse is: tmFindW.
TASK_FIND_WINDOW = $0004

;; It has the user take a menu item: tmMenuSel.
TASK_MENU_SELECT = $0008

;; It opens the desk accessory that a menu item is for: tmOpenNDA.
TASK_OPEN_ACCESSORY = $0010

;; It gives a desk accessory the clicks in its window: tmSysClick.
TASK_SYSTEM_CLICK = $0020

;; It has the user drag a window: tmDragW.
TASK_DRAG = $0040

;; A click in a window that isn't active makes it active: tmContent.
TASK_CONTENT = $0080

;; It follows the mouse in the close box: tmClose.
TASK_CLOSE = $0100

;; It zooms: tmZoom.
TASK_ZOOM = $0200

;; It has the user drag the window's size: tmGrow.
TASK_GROW = $0400

;; It scrolls: tmScroll.
TASK_SCROLL = $0800

;; It does the special menu items, 250 to 255, for desk accessories: tmSpecial.
TASK_SPECIAL = $1000

;; It draws a window's controls anew when the window gets active or no longer is: tmCRedraw.
TASK_REDRAW = $2000

;; It tells about menu items that aren't active: tmInactive.
TASK_INACTIVE = $4000

;; It leaves clicks in the information bar of an inactive window to the program: tmInfo.
TASK_INFO = $8000

;; It follows the mouse in controls: tmContentControls.
TASK_CONTROLS = $0001

;; It gives keys to controls: tmControlKey.
TASK_CONTROL_KEY = $0002

;; It gives menu items to controls: tmControlMenu.
TASK_CONTROL_MENU = $0004

;; It counts clicks: tmMultiClick.
TASK_MULTIPLE_CLICKS = $0008

;; It has controls get events also while nothing happens: tmIdleEvents.
TASK_IDLE = $0010

;; The bits of the high word that must be 0.
TASK_RESERVED = $FFE0

; Events.

;; The kind for a key that repeats.
EVENT_AUTO_KEY = 5

; Numbers of menu items.

;; The first of the special ones, which undo, cut, copy, paste and clear.
ITEM_UNDO = 250

;; Close.
ITEM_CLOSE = 255

;; The first of the program's own.
ITEM_PROGRAM = $0100

; The templates of <NewWindow2>, from the *Toolbox Reference*'s chapter 52.

;; The kind that is a resource's number.
REFERENCE_RESOURCE = 2

;; The bits of <PARAMETERS_REFERENCE_KINDS> with the kind of the controls' templates.
REFERENCE_CONTROLS_MASK = $00FF

;; The title is a handle.
REFERENCE_TITLE_HANDLE = $0100

;; It is a resource.
REFERENCE_TITLE_RESOURCE = $0200

;; The color table is a handle.
REFERENCE_COLORS_HANDLE = $0400

;; It is a resource.
REFERENCE_COLORS_RESOURCE = $0800

;; The resource type of a title: rPString.
RESOURCE_STRING = $8006

;; That of a window's template: rWindParam1.
RESOURCE_WINDOW = $800E

;; That of a color table: rWindColor.
RESOURCE_COLORS = $8010

;; The size of a color table.
WINDOW_COLORS_BYTES = 10

;; The attribute of a memory block that doesn't move.
MEMORY_LOCKED = $8000

;; In a high word, bit 31: the pointer is a handle.
HANDLE_FLAG = $8000

;; The high word of the pointer to the definition procedure of a check box: a number of the ROM's.
CONTROL_CHECK_BOX_KIND = $0200

;; That of a radio button.
CONTROL_RADIO_KIND = $0400

;; The first part of a scroll bar that repeats while the button is down.
PART_ARROW = 5

;; The first number after these parts.
PART_REPEAT_END = 9

; Alerts, from the *Toolbox Reference*'s chapter 52.

;; The flag of <WindowGlobal> for a window that opens in front of the active one, whose frame stays as it is.
WINDOW_FLAG_KEEP_HIGHLIGHT = 1

;; The user ID for the blocks of the Window Manager itself.
SYSTEM_USER = $1001

;; Attributes for a memory block that doesn't move and is in one bank.
BLOCK_LOCKED_FIXED = $C010

;; The bits of the flags with the kind of the alert's reference: 0 for a pointer, 2 for a handle and 4 for a resource.
ALERT_REFERENCE_KIND = $0006

;; The kind of a handle.
ALERT_REFERENCE_HANDLE = $0002

;; The substitution strings have a length byte in front.
ALERT_PASCAL_STRINGS = $0001

;; The resource type of an alert's string: rAlertString.
RESOURCE_ALERT = $8015

;; That of an error's: rErrorString.
RESOURCE_ERROR = $8020

;; The high word of the numbers of the system's own resources.
ERROR_RESOURCE_HIGH = $07FF

;; The low word of the one for errors without a string.
ERROR_RESOURCE_OTHER = $0072

;; The bit of a scan-line control byte for 640 columns.
SCREEN_640_BIT = $80

;; The size of the block for an alert's text.
ALERT_TEXT_BYTES = 1001

;; That for a button's title.
ALERT_BUTTON_BYTES = 81

;; The events that an alert takes.
ALERT_EVENTS = $0E2E

;; The character ^, which is before the title of the button that the Return key presses.
CHARACTER_DEFAULT = $5E

;; Return.
CHARACTER_RETURN = $0D

;; The part of a button that is highlighted.
PART_BUTTON = 2

; The text that <CompileText> takes.

;; The character # before the number of a standard string.
COMPILE_STANDARD = $23

;; The character * before the number of a string of the program's.
COMPILE_CUSTOM = $2A

; The controls of a window's frame, and their parts.

;; The title bar.
FRAME_KIND_TITLE = 0

;; The information bar.
FRAME_KIND_INFO = 2

;; The scroll bar at the right.
FRAME_KIND_RIGHT_BAR = 4

;; The one at the bottom.
FRAME_KIND_BOTTOM_BAR = 6

;; The size box.
FRAME_KIND_SIZE_BOX = 8

;; The title bar without its two boxes.
FRAME_PART_TITLE = $10

;; The close box.
FRAME_PART_CLOSE = $11

;; The zoom box.
FRAME_PART_ZOOM = $12

;; The information bar.
FRAME_PART_INFO = $13

;; The flag of a title bar's control for the zoom box.
TITLE_ZOOM_BOX = $01

;; The one for the close box.
TITLE_CLOSE_BOX = $40

;; The bit of the frame for the zoom box.
FRAME_ZOOM_BOX = $0100

;; The one for the close box.
FRAME_CLOSE_BOX = $4000

;; The bits for what is a control of the frame.
FRAME_WITH_CONTROLS = $9C10

;; The bytes of the record of such a control.
FRAME_CONTROL_SIZE = $28

;; The number of messages that the definition procedures of the two bars know.
FRAME_MESSAGES = 13

;; The number of messages that a window's definition procedure knows.
WINDOW_MESSAGES = 11

;; The number of calls that it knows.
FRAME_CALLS = 34

;; The character of the close box in the font of icons.
ICON_CLOSE = 0

;; The one of a box while the mouse is in it with the button down.
ICON_PRESSED = 1

;; The one of the zoom box.
ICON_ZOOM = 2

;; The high word of the pointer to the definition procedure of a scroll bar: a number of the ROM's.
SCROLL_ROM = $0600

;; That of a size box.
SIZE_BOX_ROM = $0800

;; The flags of a scroll bar with an arrow up and one down.
SCROLL_VERTICAL_FLAGS = $03

;; Those of one that lies, with an arrow left and one right.
SCROLL_HORIZONTAL_FLAGS = $1C

;; The flag of a scroll bar that lies.
SCROLL_HORIZONTAL = $10

;; The bits that the size of the data can have.
DATA_SIZE_MASK = $3FFF

;; The command of <DesktopCommand> that gives the handle of its region.
DESKTOP_GET_REGION = 2

;; What a shortened title ends with, in the order of the memory: the character ... and a space.
SHORT_TITLE_END = $20C9

;; The font flags while a title is drawn.
FONT_FLAG_TITLE = 4

;; The bits of a color word with the kind of the filling: 0 for one color, 1 for a mix and 2 for lines.
FILL_KIND = $FF00

;; The kind for lines.
FILL_LINES = $0200

;; The bit of the modifiers for the Apple key.
EVENT_APPLE_KEY = $0100

;; The place in a port of the handle of its visible region.
PORT_VISIBLE = $1C

;; The place in a region of the rectangle around it.
REGION_BOX = 2

; The tool set's direct page.

;; The number of windows that have become active since an event for that. Not 0 has <GetNextEvent> give one.
ActivateCount = $80

;; The same for windows that no longer are.
DeactivateCount = $82

;; The pointer to the window that became active.
ActivatedWindow = $84

;; The pointer to the one that no longer is.
DeactivatedWindow = $88

;; The pointer to the record of the first window, or 0.
FirstWindow = $8E

;; The desktop: the pointer to its pattern, a number, or the kind in the high byte.
DesktopPattern = $92

;; A rectangle: its top.
OtherTop = $96

;; Its left side.
OtherLeft = $98

;; Its bottom.
OtherBottom = $9A

;; Its right side.
OtherRight = $9C

;; Another rectangle: its top.
BoxTop = $9E

;; Its left side.
BoxLeft = $A0

;; Its bottom.
BoxBottom = $A2

;; Its right side.
BoxRight = $A4

;; The pointer to the record of the window that a call is for.
WindowPointer = $A6

;; A pointer for one call: a parameter, or another window's record.
Subject = $AE

;; Not 0 while a window's size changes and its content isn't to be drawn again.
KeepsContent = $B2

;; A place: its line.
MouseLine = $B4

;; Its column.
MouseColumn = $B6

;; The handle of the region that is worked on.
WorkRegion = $B8

;; The handle of the one before it.
OtherRegion = $BC

;; The handle of the region of the whole desktop.
DesktopRegion = $C0

;; The long word that goes with a message to a definition procedure.
MessageArgument = $C4

;; The pointer to a window's record while <LoadFirstVisible> looks for one.
SearchPointer = $C8

;; The part of the frame that is tracked.
TrackedPart = $CC

;; The pointer to the port that was the port before a call.
KeptPort = $CE

;; How many routines have kept it.
PortCount = $D2

;; The handle of a region of the program that is kept as the desktop without the windows, or 0.
BackgroundRegion = $D4

;; The pointer to the tool set's own block.
GlobalPointer = $D8

;; The program's user ID.
ToolUser = $DC

;; A long word for one routine.
Work = $DE

;; Another.
MoreWork = $E2

;; The height of the content before the change, and 1.
HeightBefore = $E6

;; Its width, and 1.
WidthBefore = $E8

; The Toolbox's calls that this code makes.

;; The number of the Toolbox's call <GetWAP>.
TOOL_GET_WAP = $0C01

;; The number of the Toolbox's call <SetWAP>.
TOOL_SET_WAP = $0D01

;; The number of the Toolbox's call MessageCenter.
TOOL_MESSAGE_CENTER = $1501

;; The number of the Toolbox's call NewHandle.
TOOL_NEW_HANDLE = $0902

;; The number of the Toolbox's call DisposeHandle.
TOOL_DISPOSE_HANDLE = $1002

;; The number of the Toolbox's call SetHandleSize.
TOOL_SET_HANDLE_SIZE = $1902

;; The number of the Toolbox's call FindHandle.
TOOL_FIND_HANDLE = $1A02

;; The number of the Toolbox's call PtrToHand.
TOOL_PTR_TO_HAND = $2802

;; The number of the Toolbox's call HandToPtr.
TOOL_HAND_TO_PTR = $2902

;; The number of the Toolbox's call HandToHand.
TOOL_HAND_TO_HAND = $2A02

;; The number of the Toolbox's call BlockMove.
TOOL_BLOCK_MOVE = $2B02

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

;; The number of the Toolbox's call <Apple2gsToolbox:SetPortSize>.
TOOL_SET_PORT_SIZE = $2104

;; The number of the Toolbox's call <Apple2gsToolbox:MovePortTo>.
TOOL_MOVE_PORT_TO = $2204

;; The number of the Toolbox's call <Apple2gsToolbox:SetOrigin>.
TOOL_SET_ORIGIN = $2304

;; The number of the Toolbox's call <Apple2gsToolbox:SetClip>.
TOOL_SET_CLIP = $2404

;; The number of the Toolbox's call <Apple2gsToolbox:ClipRect>.
TOOL_CLIP_RECT = $2604

;; The number of the Toolbox's call <Apple2gsToolbox:SetPenSize>.
TOOL_SET_PEN_SIZE = $2C04

;; The number of the Toolbox's call <Apple2gsToolbox:SetPenMode>.
TOOL_SET_PEN_MODE = $2E04

;; The number of the Toolbox's call <Apple2gsToolbox:SetPenPat>.
TOOL_SET_PEN_PAT = $3004

;; The number of the Toolbox's call <Apple2gsToolbox:PenNormal>.
TOOL_PEN_NORMAL = $3604

;; The number of the Toolbox's call <Apple2gsToolbox:MoveTo>.
TOOL_MOVE_TO = $3A04

;; The number of the Toolbox's call <Apple2gsToolbox:Move>.
TOOL_MOVE = $3B04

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

;; The number of the Toolbox's call <Apple2gsToolbox:FillRect>.
TOOL_FILL_RECT = $5704

;; The number of the Toolbox's call <Apple2gsToolbox:NewRgn>.
TOOL_NEW_RGN = $6704

;; The number of the Toolbox's call <Apple2gsToolbox:DisposeRgn>.
TOOL_DISPOSE_RGN = $6804

;; The number of the Toolbox's call <Apple2gsToolbox:CopyRgn>.
TOOL_COPY_RGN = $6904

;; The number of the Toolbox's call <Apple2gsToolbox:SetEmptyRgn>.
TOOL_SET_EMPTY_RGN = $6A04

;; The number of the Toolbox's call <Apple2gsToolbox:RectRgn>.
TOOL_RECT_RGN = $6C04

;; The number of the Toolbox's call <Apple2gsToolbox:OffsetRgn>.
TOOL_OFFSET_RGN = $6F04

;; The number of the Toolbox's call <Apple2gsToolbox:SectRgn>.
TOOL_SECT_RGN = $7104

;; The number of the Toolbox's call <Apple2gsToolbox:UnionRgn>.
TOOL_UNION_RGN = $7204

;; The number of the Toolbox's call <Apple2gsToolbox:DiffRgn>.
TOOL_DIFF_RGN = $7304

;; The number of the Toolbox's call <Apple2gsToolbox:XorRgn>.
TOOL_XOR_RGN = $7404

;; The number of the Toolbox's call <Apple2gsToolbox:PtInRgn>.
TOOL_PT_IN_RGN = $7504

;; The number of the Toolbox's call <Apple2gsToolbox:EmptyRgn>.
TOOL_EMPTY_RGN = $7804

;; The number of the Toolbox's call <Apple2gsToolbox:FillRgn>.
TOOL_FILL_RGN = $7D04

;; The number of the Toolbox's call <Apple2gsToolbox:ScrollRect>.
TOOL_SCROLL_RECT = $7E04

;; The number of the Toolbox's call <Apple2gsToolbox:PaintPixels>.
TOOL_PAINT_PIXELS = $7F04

;; The number of the Toolbox's call <Apple2gsToolbox:LocalToGlobal>.
TOOL_LOCAL_TO_GLOBAL = $8404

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

;; The number of the Toolbox's call <Apple2gsToolbox:SetTextMode>.
TOOL_SET_TEXT_MODE = $9C04

;; The number of the Toolbox's call <Apple2gsToolbox:SetForeColor>.
TOOL_SET_FORE_COLOR = $A004

;; The number of the Toolbox's call <Apple2gsToolbox:SetBackColor>.
TOOL_SET_BACK_COLOR = $A204

;; The number of the Toolbox's call <Apple2gsToolbox:DrawChar>.
TOOL_DRAW_CHAR = $A404

;; The number of the Toolbox's call <Apple2gsToolbox:DrawString>.
TOOL_DRAW_STRING = $A504

;; The number of the Toolbox's call <Apple2gsToolbox:CharWidth>.
TOOL_CHAR_WIDTH = $A804

;; The number of the Toolbox's call <Apple2gsToolbox:StringWidth>.
TOOL_STRING_WIDTH = $A904

;; The number of the Toolbox's call <Apple2gsToolbox:TextWidth>.
TOOL_TEXT_WIDTH = $AB04

;; The number of the Toolbox's call <Apple2gsToolbox:CharBounds>.
TOOL_CHAR_BOUNDS = $AC04

;; The number of the Toolbox's call <Apple2gsToolbox:SetFontID>.
TOOL_SET_FONT_ID = $D004

;; The number of the Toolbox's call <Apple2gsToolbox:GetFontID>.
TOOL_GET_FONT_ID = $D104

;; The number of the Toolbox's call <Apple2gsToolbox:PPToPort>.
TOOL_PP_TO_PORT = $D604

;; The number of the Toolbox's call OpenNDA.
TOOL_OPEN_NDA = $1505

;; The number of the Toolbox's call SystemClick.
TOOL_SYSTEM_CLICK = $1705

;; The number of the Toolbox's call SystemEdit.
TOOL_SYSTEM_EDIT = $1805

;; The number of the Toolbox's call SystemTask.
TOOL_SYSTEM_TASK = $1905

;; The number of the Toolbox's call CloseNDAByWinPtr.
TOOL_CLOSE_NDA_BY_WIN_PTR = $1C05

;; The number of the Toolbox's call <DoWindows>.
TOOL_DO_WINDOWS = $0906

;; The number of the Toolbox's call <GetNextEvent>.
TOOL_GET_NEXT_EVENT = $0A06

;; The number of the Toolbox's call <EventAvail>.
TOOL_EVENT_AVAIL = $0B06

;; The number of the Toolbox's call <GetMouse>.
TOOL_GET_MOUSE = $0C06

;; The number of the Toolbox's call <GetDblTime>.
TOOL_GET_DBL_TIME = $1106

;; The number of the Toolbox's call <UDivide>.
TOOL_U_DIVIDE = $0B0B

;; The number of the Toolbox's call <HexIt>.
TOOL_HEX_IT = $2A0B

;; The number of the Toolbox's call <NewWindow>.
TOOL_NEW_WINDOW = $090E

;; The number of the Toolbox's call <CloseWindow>.
TOOL_CLOSE_WINDOW = $0B0E

;; The number of the Toolbox's call Desktop.
TOOL_DESKTOP = $0C0E

;; The number of the Toolbox's call <SelectWindow>.
TOOL_SELECT_WINDOW = $110E

;; The number of the Toolbox's call <FrontWindow>.
TOOL_FRONT_WINDOW = $150E

;; The number of the Toolbox's call <FindWindow>.
TOOL_FIND_WINDOW = $170E

;; The number of the Toolbox's call <TrackGoAway>.
TOOL_TRACK_GO_AWAY = $180E

;; The number of the Toolbox's call <MoveWindow>.
TOOL_MOVE_WINDOW = $190E

;; The number of the Toolbox's call <DragWindow>.
TOOL_DRAG_WINDOW = $1A0E

;; The number of the Toolbox's call <GrowWindow>.
TOOL_GROW_WINDOW = $1B0E

;; The number of the Toolbox's call <SizeWindow>.
TOOL_SIZE_WINDOW = $1C0E

;; The number of the Toolbox's call <TaskMaster>.
TOOL_TASK_MASTER = $1D0E

;; The number of the Toolbox's call <BeginUpdate>.
TOOL_BEGIN_UPDATE = $1E0E

;; The number of the Toolbox's call <EndUpdate>.
TOOL_END_UPDATE = $1F0E

;; The number of the Toolbox's call <GetWMgrPort>.
TOOL_GET_W_MGR_PORT = $200E

;; The number of the Toolbox's call <ShowHide>.
TOOL_SHOW_HIDE = $230E

;; The number of the Toolbox's call <TrackZoom>.
TOOL_TRACK_ZOOM = $260E

;; The number of the Toolbox's call <ZoomWindow>.
TOOL_ZOOM_WINDOW = $270E

;; The number of the Toolbox's call <RefreshDesktop>.
TOOL_REFRESH_DESKTOP = $390E

;; The number of the Toolbox's call <GetSysWFlag>.
TOOL_GET_SYS_W_FLAG = $4C0E

;; The number of the Toolbox's call <StartDrawing>.
TOOL_START_DRAWING = $4D0E

;; The number of the Toolbox's call WindDragRect.
TOOL_WIND_DRAG_RECT = $530E

;; The number of the Toolbox's call <WindowGlobal>.
TOOL_WINDOW_GLOBAL = $560E

;; The number of the Toolbox's call <SetContentOrigin2>.
TOOL_SET_CONTENT_ORIGIN2 = $570E

;; The number of the Toolbox's call <GetWindowMgrGlobals>.
TOOL_GET_WINDOW_MGR_GLOBALS = $580E

;; The number of the Toolbox's call <AlertWindow>.
TOOL_ALERT_WINDOW = $590E

;; The number of the Toolbox's call <StartFrameDrawing>.
TOOL_START_FRAME_DRAWING = $5A0E

;; The number of the Toolbox's call <EndFrameDrawing>.
TOOL_END_FRAME_DRAWING = $5B0E

;; The number of the Toolbox's call <ResizeWindow>.
TOOL_RESIZE_WINDOW = $5C0E

;; The number of the Toolbox's call <TaskMasterContent>.
TOOL_TASK_MASTER_CONTENT = $5D0E

;; The number of the Toolbox's call <TaskMasterKey>.
TOOL_TASK_MASTER_KEY = $5E0E

;; The number of the Toolbox's call <CompileText>.
TOOL_COMPILE_TEXT = $600E

;; The number of the Toolbox's call <MenuKey>.
TOOL_MENU_KEY = $090F

;; The number of the Toolbox's call <MenuSelect>.
TOOL_MENU_SELECT = $2B0F

;; The number of the Toolbox's call <HiliteMenu>.
TOOL_HILITE_MENU = $2C0F

;; The number of the Toolbox's call <CtlReset>.
TOOL_CTL_RESET = $0510

;; The number of the Toolbox's call <NewControl>.
TOOL_NEW_CONTROL = $0910

;; The number of the Toolbox's call <KillControls>.
TOOL_KILL_CONTROLS = $0B10

;; The number of the Toolbox's call <DrawControls>.
TOOL_DRAW_CONTROLS = $1010

;; The number of the Toolbox's call <HiliteControl>.
TOOL_HILITE_CONTROL = $1110

;; The number of the Toolbox's call <FindControl>.
TOOL_FIND_CONTROL = $1310

;; The number of the Toolbox's call <TrackControl>.
TOOL_TRACK_CONTROL = $1510

;; The number of the Toolbox's call <SetCtlValue>.
TOOL_SET_CTL_VALUE = $1910

;; The number of the Toolbox's call <GetCtlValue>.
TOOL_GET_CTL_VALUE = $1A10

;; The number of the Toolbox's call <SetCtlParams>.
TOOL_SET_CTL_PARAMS = $1B10

;; The number of the Toolbox's call <GrowSize>.
TOOL_GROW_SIZE = $1E10

;; The number of the Toolbox's call <GetCtlRefCon>.
TOOL_GET_CTL_REF_CON = $2310

;; The number of the Toolbox's call <DrawOneCtl>.
TOOL_DRAW_ONE_CTL = $2510

;; The number of the Toolbox's call <SendEventToCtl>.
TOOL_SEND_EVENT_TO_CTL = $2910

;; The number of the Toolbox's call <GetCtlID>.
TOOL_GET_CTL_ID = $2A10

;; The number of the Toolbox's call <NotifyCtls>.
TOOL_NOTIFY_CTLS = $2D10

;; The number of the Toolbox's call <NewControl2>.
TOOL_NEW_CONTROL2 = $3110

;; The number of the Toolbox's call <TellWindowState>.
TOOL_TELL_WINDOW_STATE = $3610

;; The number of the Toolbox's call SpecialRect.
TOOL_SPECIAL_RECT = $0C12

;; The number of the Toolbox's call <LETextBox2>.
TOOL_LE_TEXT_BOX2 = $2014

;; The number of the Toolbox's call LoadResource.
TOOL_LOAD_RESOURCE = $0E1E

;; The number of the Toolbox's call <ReleaseResource>.
TOOL_RELEASE_RESOURCE = $171E

;; The number of the Toolbox's call DetachResource.
TOOL_DETACH_RESOURCE = $181E
