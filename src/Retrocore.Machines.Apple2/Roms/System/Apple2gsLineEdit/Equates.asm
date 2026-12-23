; retrocore: style=strict
;; Constants and names of LineEdit.

; The machine.

;; The bank that the code runs in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = $FC0000

;; The count of the ticks, 60 a second.
TickCounter = $E100DC

; The Toolbox. The *Toolbox Reference* has the calls and the tables, in volume 2's appendix A.

;; The vector that goes to a function of a system tool set. A program calls it with the function's number in X, whose
;; low byte is the tool set's.
ToolDispatcher = $E10000

;; The same for code that was called with a jsl itself, so that a second return address is on the stack.
ToolDispatcherFromGlue = $E10004

; The ends of the calls, in ROM 03's bank $FE.

;; Ends a call without an error, with the direct page to pull. Y has the bytes of the parameters.
EndCallWithoutError = $FEFCB0

;; Ends a call with the direct page to pull. X has the error or 0, and Y the bytes of the parameters.
EndCallWithPage = $FEFCB3

;; Ends a call: moves the two return addresses over the parameters, and returns with the error in A and the carry set
;; if there is one. X has the error or 0, and Y the bytes of the parameters.
EndCall = $FEFCB4

;; Ends a call without an error. Y has the bytes of the parameters.
EndPlainCall = $FEFCED

; The record of a control, from the *Toolbox Reference*'s chapter 4. An extended control, which NewControl2 makes,
; has all of it, and an old one ends after its color table.

;; The place of the pointer to the control's window.
CONTROL_OWNER = 4

;; The place of the control's rectangle, in the window's coordinates: its top, left, bottom and right.
CONTROL_RECTANGLE = 8

;; The place of the control's flags. Bit 7 is 1 for a control that isn't visible.
CONTROL_FLAGS = $10

;; The place in an extended control's record of the flags of its template: bits 0 and 1 are the kind of the reference
;; to its data.
CONTROL_MORE_FLAGS = $3C

; The Event Manager's record of an event, from the *Toolbox Reference*'s chapter 7.

;; The place of what the kind has to say: the character of a key, or the number of the mouse's button.
EVENT_MESSAGE = 2

;; The place of the ticks when it happened.
EVENT_TIME = 6

;; The place of the mouse's place on the screen.
EVENT_PLACE = $0A

;; The place of the state of the modifier keys.
EVENT_MODIFIERS = $0E

; A rectangle.

;; The place of its first column.
RECTANGLE_LEFT = 2

;; The place of the line after the last.
RECTANGLE_BOTTOM = 4

;; The place of the column after the last.
RECTANGLE_RIGHT = 6

; What GetFontInfo stores.

;; The place of the lines below it.
FONT_INFO_DESCENT = 2

;; The place of the lines between two lines of text.
FONT_INFO_LEADING = 6

; The edit record, from the *Toolbox Reference*'s chapters 10 and 34.

;; The place of the handle of the text.
EDIT_TEXT = 0

;; The place of the number of characters.
EDIT_LENGTH = 4

;; The place of the highest number of characters.
EDIT_LIMIT = 6

;; The place of the rectangle that the text is drawn in.
EDIT_RECTANGLE = 8

;; The place of the rectangle that the text is visible in, and in which the mouse selects.
EDIT_VIEW = $10

;; The place of the pointer to the port.
EDIT_PORT = $18

;; The place of the height of the caret and of a selection.
EDIT_LINE_HEIGHT = $1C

;; The place of the lines from the rectangle's top to the base line.
EDIT_BASE_LINE = $1E

;; The place of the start of the selection.
EDIT_START = $20

;; The place of its end.
EDIT_END = $22

;; The place of 1 for a record that shows its selection or its caret.
EDIT_ACTIVE = $24

;; The place of 1 while the caret blinks.
EDIT_CARET_BLINKS = $26

;; The place of 1 while the caret is on the screen.
EDIT_CARET_SHOWS = $28

;; The place of the ticks when the caret is to change.
EDIT_CARET_TIME = $2A

;; The place of the pointer to the program's routine for a selection, or 0.
EDIT_HIGHLIGHT_HOOK = $2E

;; The place of the pointer to the program's routine for the caret, or 0.
EDIT_CARET_HOOK = $32

;; The place of the justification.
EDIT_JUSTIFICATION = $36

;; The place of the character that shows in place of each of a password's, or 0.
EDIT_PASSWORD = $38

; A LineEdit control.

;; The place in a LineEdit control of the handle of its edit record.
EDIT_CONTROL_EDIT = $1C

; The template of a LineEdit control, from the *Toolbox Reference*'s chapter 28.

;; The place of the highest number of characters. Bit 15 is for a password.
EDIT_TEMPLATE_LIMIT = $1A

;; The place of the reference to the text.
EDIT_TEMPLATE_TEXT = $1C

; What <LETextBox2> keeps in a block.

;; The place of the family of the font for the next text.
BOX_FONT_FAMILY = 4

;; The place of its style, with the size in the high byte.
BOX_FONT_STYLE = 6

;; The place of the left margin.
BOX_LEFT_MARGIN = $0C

;; The place of the right margin.
BOX_RIGHT_MARGIN = $0E

;; The place of the lines to add between two lines of text.
BOX_EXTRA_LINES = $10

;; The place of 1 while the lines are measured and not drawn.
BOX_MEASURES = $12

;; The place of the text's color before the call.
BOX_OLD_TEXT_COLOR = $16

;; The place of the background's color before the call.
BOX_OLD_BACKGROUND = $18

;; The place of the family of the port's font.
BOX_OLD_FAMILY = $1A

;; The place of its style and size.
BOX_OLD_STYLE = $1C

; What GetFontGlobals stores.

;; The place of its style.
FONT_GLOBALS_STYLE = 2

;; The place of its size.
FONT_GLOBALS_SIZE = 4

; The kinds of references that an extended control or a list's member has, in the low bits of a flags word.

;; The bits with the kind: 0 for a pointer, 1 for a handle and 2 for a resource's number.
REFERENCE_KIND_MASK = 3

; The Memory Manager's handles, from the *Toolbox Reference*'s chapter 12.

;; The place of a handle's attributes in its record, after the block's address.
HANDLE_ATTRIBUTES = 4

;; The attribute of a block that can't be moved.
ATTRIBUTE_LOCKED = $8000

; The Resource Manager's types of resources, from the *Toolbox Reference*'s volume 3.

;; A string that starts with its length.
RESOURCE_PASCAL_STRING = $8006

; The Control Manager's messages to a definition procedure, from the *Toolbox Reference*'s chapters 4 and 28.

;; Asks for the size of the control's record.
MESSAGE_RECORD_SIZE = 12

; The Memory Manager's attributes, from the *Toolbox Reference*'s chapter 12.

;; A block that starts at the start of a page.
ATTRIBUTE_PAGE_ALIGNED = $0004

; The Event Manager's kinds of events and modifiers, from the *Toolbox Reference*'s chapter 7.

;; The kind of the event for a key.
EVENT_KEY = 3

;; The kind of the event for a key that repeats.
EVENT_KEY_AGAIN = 5

;; The Apple key is down.
MODIFIER_APPLE = $0100

;; A Shift key is down.
MODIFIER_SHIFT = $0200

;; The Option key is down.
MODIFIER_OPTION = $0800

; The keys.

;; The left arrow.
KEY_LEFT = $08

;; Tab.
KEY_TAB = $09

;; Return.
KEY_RETURN = $0D

;; The right arrow.
KEY_RIGHT = $15

;; Delete.
KEY_DELETE = $7F

; The bits of an extended control's more flags, from the *Toolbox Reference*'s chapter 28.

;; The control is the one that gets the keys.
CONTROL_TARGET = $8000

;; The control can be the one that gets the keys.
CONTROL_CAN_BE_TARGET = $4000

;; The control gets events.
CONTROL_WANTS_EVENTS = $2000

;; The message to a control that Tab has made the target: ctlHandleTab.
MESSAGE_HANDLE_TAB = 17

;; The bytes of an extended control's record.
CONTROL_RECORD_SIZE = $40

;; A part of a control that is all of it.
CONTROLS_PART = $80

; The bits of a control's flags, from the *Toolbox Reference*'s chapter 4.

;; The bit of a control's flags for one that isn't visible.
CONTROL_INVISIBLE = $80

; LineEdit's own values.

;; The tool set's number.
LINE_EDIT_TOOL_SET = 20

;; The bytes of an edit record.
EDIT_SIZE = $3A

;; The bytes of the scrap, and the highest number of characters.
LONGEST_TEXT = 256

;; The bit of a limit that makes the text a password.
PASSWORD_LIMIT = $8000

;; What a password shows.
PASSWORD_CHARACTER = '*'

;; The ticks between two changes of the caret where the Event Manager gives 0.
CARET_BLINK_TICKS = 60

;; An end of a selection after the last character.
SELECT_TO_END = $7FFF

;; The error for a tool set that has started already: leDupStrtUpErr.
ERROR_STARTED = $1401

;; The error of a reset while the tool set is active: leResetErr.
ERROR_RESET = $1402

;; The error for a tool set that hasn't started: leNotActiveErr.
ERROR_NOT_STARTED = $1403

;; The error for a scrap of more than <LONGEST_TEXT> bytes: leScrapErr.
ERROR_SCRAP_TOO_LARGE = $1404

;; Control-F, which deletes the character after the caret.
KEY_DELETE_NEXT = $06

;; Control-X, or the keypad's `Clear`, which deletes all the text.
KEY_DELETE_ALL = $18

;; Control-Y, which deletes from the caret on.
KEY_DELETE_TO_END = $19

;; The first character that is part of a word, after the space.
FIRST_IN_WORD = $21

; The changes in the text for <LETextBox2>.

;; The character that starts a change. The change's letter and its value follow.
TEXT_CHANGE = $01

;; The bytes of a change with a word.
CHANGE_SIZE = 4

;; The bytes of a change of the font.
CHANGE_FONT_SIZE = 6

;; The justification to both sides.
JUSTIFY_FILL = 2

;; The bytes of the block for <LETextBox2>.
BOX_SIZE = 44

;; The place in a port of its font, from the *Toolbox Reference*'s chapter 16. The text's fields and the colors
;; follow.
PORT_FONT = $74

;; The bytes of a port from <PORT_FONT> to the text's colors.
PORT_FONT_BYTES = 28

;; The place in a port of the background's color for text.
PORT_TEXT_BACK = $8E

;; A block that is locked and never moved.
ATTRIBUTES_LOCKED_FIXED = $C000

; The messages and events for LineEdit controls.

;; The number of messages that <EditMessages> has.
MESSAGES_KNOWN = 20

;; The kind of the event for the mouse's button.
EVENT_MOUSE_DOWN = 1

;; The modifiers that <TrackEdit> gives its event: the first button is down, and the second, which few mice have, is
;; not.
MODIFIER_TRACK = $0040

;; The bit of the master scan line control byte for a screen of 640 columns.
MASTER_SCB_640 = $80

; LineEdit's direct page.

;; A number for one routine.
Number = $00

;; Another.
OtherNumber = $02

;; A pointer for one routine.
Pointer = $04

;; Another.
OtherPointer = $08

;; The pointer to the program's port.
KeptPort = $0C

;; The handle of the region with the clip region of the record's port.
KeptClip = $10

;; The pointer to the text to insert, or to the scrap.
Source = $14

;; The number of its characters.
SourceLength = $18

;; The edit record's handle.
RecordHandle = $1A

;; The pointer to it.
Record = $1E

;; The handle of the text.
TextHandle = $22

;; The pointer to it.
TextPointer = $26

;; The handle of LineEdit's scrap.
ScrapHandle = $2A

;; The number of characters in it.
ScrapLength = $2E

;; The pointer to the first character of the selection.
Selected = $30

;; The place of the first character of a range of the text, and in <LETextBox> of the next character.
From = $34

;; The place of the character after its last.
To = $36

;; The place of the first character of a word.
WordStart = $38

;; The place after it and the spaces that follow it.
WordEnd = $3A

;; The mouse's line, and then the place of the character that the mouse is at.
MouseLine = $3C

;; The mouse's column.
MouseColumn = $3E

;; The top of the rectangle around a range of the text.
RangeTop = $40

;; Its left side.
RangeLeft = $42

;; Its bottom.
RangeBottom = $44

;; Its right side.
RangeRight = $46

;; The place of the character that the last click was at.
LastClickPlace = $48

;; The ticks when it was.
LastClickTime = $4A

;; The ticks that the two clicks of a double click are apart at most.
DoubleClickTicks = $4E

;; 1 after a double click, when the mouse selects words.
WordsSelected = $50

;; 1 while the mouse is before the word that was clicked.
BeforeAnchor = $52

;; The number of errors on the stack.
Errors = $54

;; The character of a key.
Key = $56

;; The modifier keys with it.
Modifiers = $58

;; The number of the mouse's button.
Button = $5A

;; The Memory Manager's identifier for the tool set's blocks.
Owner = $5C

;; The bytes of the call's parameters.
ParameterBytes = $5E

;; The number of characters of a password, whose stand-ins are on the stack.
PasswordLength = $60

; The direct page of <LETextBox2>.

;; The number of characters that are done.
BoxDone = $60

;; What it was before.
BoxDoneBefore = $62

;; The handle of the region with the port's clip region.
BoxKeptClip = $64

;; The lines between two lines of text of the font.
BoxLeading = $6A

;; The height of the highest line that was measured without being drawn.
BoxHighest = $6C

;; A handle whose pointer is read.
BoxHandle = $6E

;; The low word of the pointer to the text where the measuring started.
BoxKeptText = $72

;; The number of characters left there.
BoxKeptLength = $76

;; Not 0 for a line with changes in it.
BoxChanges = $78

;; Not 0 at the start of a line, where a change goes to the block at once.
BoxAtStart = $7A

;; What to set again before the line is drawn: bit 0 for the style, and bit 1 for the font.
BoxPending = $7C

;; The handle of the region of the rectangle.
BoxRegion = $7E

;; The handle of the region to draw in.
BoxClip = $82

;; The pointer to <BoxFontInfo>.
BoxFontInfoPointer = $86

;; What <Apple2gsToolbox:GetFontInfo> stores.
BoxFontInfo = $8A

;; The pointer to what <Apple2gsToolbox:GetFontGlobals> stores.
BoxFontGlobals = $92

;; The spaces before the word that is measured.
BoxNewSpaces = $96

;; The spaces in the line.
BoxSpaces = $98

;; The characters from <BoxLineLength> on that were read.
BoxAhead = $9A

;; The width of a line between the margins.
BoxWidth = $9C

;; The characters of the line so far.
BoxLineLength = $9E

;; Their width.
BoxTextWidth = $A0

;; A value for one routine, such as a change's.
BoxValue = $A2

;; The tabs that were read. Nothing uses them.
BoxTabs = $A4

;; Not 0 before the line's first word fits.
BoxFirstWord = $A6

;; The handle of the block with the state.
BoxStateHandle = $A8

;; The handle of the block for the font globals.
BoxFontGlobalsHandle = $B0

;; The pointer to the state.
BoxState = $B4

;; A character of the text.
BoxCharacter = $B8

;; The place of it.
BoxPlace = $BA

;; Not 0 at the end of the text.
BoxTextEnded = $BC

;; Not 0 at the end of the line.
BoxLineEnded = $BE

;; The height of the line.
BoxHeight = $C0

;; The base line.
BoxLine = $C2

;; Not 0 at the start of the text, and after a Return.
BoxReturn = $C4

;; The caller's direct page.
BoxKeptPage = $C6

;; The two return addresses.
BoxReturnAddresses = $C8

;; The justification.
BoxJustification = $CE

;; The pointer to the rectangle.
BoxRectangle = $D0

;; The number of characters that are left.
BoxLength = $D4

;; The pointer to them.
BoxText = $D6

;; Not 0 when a change of the font was done while this line was drawn.
BoxFontChanged = $DA

; The Toolbox's calls that this code makes.

;; The number of the Toolbox's call <GetWAP>.
TOOL_GET_WAP = $0C01

;; The number of the Toolbox's call <SetWAP>.
TOOL_SET_WAP = $0D01

;; The number of the Toolbox's call NewHandle.
TOOL_NEW_HANDLE = $0902

;; The number of the Toolbox's call DisposeHandle.
TOOL_DISPOSE_HANDLE = $1002

;; The number of the Toolbox's call <Apple2gsToolbox:ReadMouse>.
TOOL_READ_MOUSE = $1703

;; The number of the Toolbox's call <Apple2gsToolbox:GetMasterSCB>.
TOOL_GET_MASTER_SCB = $1704

;; The number of the Toolbox's call <Apple2gsToolbox:SetPort>.
TOOL_SET_PORT = $1B04

;; The number of the Toolbox's call <Apple2gsToolbox:GetPort>.
TOOL_GET_PORT = $1C04

;; The number of the Toolbox's call <Apple2gsToolbox:SetClip>.
TOOL_SET_CLIP = $2404

;; The number of the Toolbox's call <Apple2gsToolbox:GetClip>.
TOOL_GET_CLIP = $2504

;; The number of the Toolbox's call <Apple2gsToolbox:ClipRect>.
TOOL_CLIP_RECT = $2604

;; The number of the Toolbox's call <Apple2gsToolbox:HidePen>.
TOOL_HIDE_PEN = $2704

;; The number of the Toolbox's call <Apple2gsToolbox:ShowPen>.
TOOL_SHOW_PEN = $2804

;; The number of the Toolbox's call <Apple2gsToolbox:SetPenSize>.
TOOL_SET_PEN_SIZE = $2C04

;; The number of the Toolbox's call <Apple2gsToolbox:PenNormal>.
TOOL_PEN_NORMAL = $3604

;; The number of the Toolbox's call <Apple2gsToolbox:SetSolidPenPat>.
TOOL_SET_SOLID_PEN_PAT = $3704

;; The number of the Toolbox's call <Apple2gsToolbox:MoveTo>.
TOOL_MOVE_TO = $3A04

;; The number of the Toolbox's call <Apple2gsToolbox:Move>.
TOOL_MOVE = $3B04

;; The number of the Toolbox's call <Apple2gsToolbox:InsetRect>.
TOOL_INSET_RECT = $4C04

;; The number of the Toolbox's call <Apple2gsToolbox:PtInRect>.
TOOL_PT_IN_RECT = $4F04

;; The number of the Toolbox's call <Apple2gsToolbox:FrameRect>.
TOOL_FRAME_RECT = $5304

;; The number of the Toolbox's call <Apple2gsToolbox:EraseRect>.
TOOL_ERASE_RECT = $5504

;; The number of the Toolbox's call <Apple2gsToolbox:InvertRect>.
TOOL_INVERT_RECT = $5604

;; The number of the Toolbox's call <Apple2gsToolbox:NewRgn>.
TOOL_NEW_RGN = $6704

;; The number of the Toolbox's call <Apple2gsToolbox:DisposeRgn>.
TOOL_DISPOSE_RGN = $6804

;; The number of the Toolbox's call <Apple2gsToolbox:RectRgn>.
TOOL_RECT_RGN = $6C04

;; The number of the Toolbox's call <Apple2gsToolbox:SectRgn>.
TOOL_SECT_RGN = $7104

;; The number of the Toolbox's call <Apple2gsToolbox:GlobalToLocal>.
TOOL_GLOBAL_TO_LOCAL = $8504

;; The number of the Toolbox's call <Apple2gsToolbox:ObscureCursor>.
TOOL_OBSCURE_CURSOR = $9204

;; The number of the Toolbox's call <Apple2gsToolbox:GetFontInfo>.
TOOL_GET_FONT_INFO = $9604

;; The number of the Toolbox's call <Apple2gsToolbox:GetFontGlobals>.
TOOL_GET_FONT_GLOBALS = $9704

;; The number of the Toolbox's call <Apple2gsToolbox:SetTextFace>.
TOOL_SET_TEXT_FACE = $9A04

;; The number of the Toolbox's call <Apple2gsToolbox:SetSpaceExtra>.
TOOL_SET_SPACE_EXTRA = $9E04

;; The number of the Toolbox's call <Apple2gsToolbox:SetForeColor>.
TOOL_SET_FORE_COLOR = $A004

;; The number of the Toolbox's call <Apple2gsToolbox:GetForeColor>.
TOOL_GET_FORE_COLOR = $A104

;; The number of the Toolbox's call <Apple2gsToolbox:SetBackColor>.
TOOL_SET_BACK_COLOR = $A204

;; The number of the Toolbox's call <Apple2gsToolbox:GetBackColor>.
TOOL_GET_BACK_COLOR = $A304

;; The number of the Toolbox's call <Apple2gsToolbox:DrawText>.
TOOL_DRAW_TEXT = $A704

;; The number of the Toolbox's call <Apple2gsToolbox:CharWidth>.
TOOL_CHAR_WIDTH = $A804

;; The number of the Toolbox's call <Apple2gsToolbox:TextWidth>.
TOOL_TEXT_WIDTH = $AB04

;; The number of the Toolbox's call <Apple2gsToolbox:GetClipHandle>.
TOOL_GET_CLIP_HANDLE = $C704

;; The number of the Toolbox's call <Apple2gsToolbox:GetFGSize>.
TOOL_GET_FG_SIZE = $CF04

;; The number of the Toolbox's call <GetMouse>.
TOOL_GET_MOUSE = $0C06

;; The number of the Toolbox's call <WaitMouseUp>.
TOOL_WAIT_MOUSE_UP = $0F06

;; The number of the Toolbox's call <Apple2gsToolbox:TickCount>.
TOOL_TICK_COUNT = $1006

;; The number of the Toolbox's call <GetDblTime>.
TOOL_GET_DBL_TIME = $1106

;; The number of the Toolbox's call <GetCaretTime>.
TOOL_GET_CARET_TIME = $1206

;; The number of the Toolbox's call <FixRatio>.
TOOL_FIX_RATIO = $0E0B

;; The number of the Toolbox's call <InvalRect>.
TOOL_INVAL_RECT = $3A0E

;; The number of the Toolbox's call <MakeNextCtlTarget>.
TOOL_MAKE_NEXT_CTL_TARGET = $2710

;; The number of the Toolbox's call <MakeThisCtlTarget>.
TOOL_MAKE_THIS_CTL_TARGET = $2810

;; The number of the Toolbox's call <CallCtlDefProc>.
TOOL_CALL_CTL_DEF_PROC = $2C10

;; The number of the Toolbox's call <CMLoadResource>.
TOOL_CM_LOAD_RESOURCE = $3210

;; The number of the Toolbox's call <CMReleaseResource>.
TOOL_CM_RELEASE_RESOURCE = $3310

;; The number of the Toolbox's call SpecialRect.
TOOL_SPECIAL_RECT = $0C12

;; The number of the Toolbox's call <LENew>.
TOOL_LE_NEW = $0914

;; The number of the Toolbox's call <LEDispose>.
TOOL_LE_DISPOSE = $0A14

;; The number of the Toolbox's call <LESetText>.
TOOL_LE_SET_TEXT = $0B14

;; The number of the Toolbox's call <LEIdle>.
TOOL_LE_IDLE = $0C14

;; The number of the Toolbox's call <LEClick>.
TOOL_LE_CLICK = $0D14

;; The number of the Toolbox's call <LESetSelect>.
TOOL_LE_SET_SELECT = $0E14

;; The number of the Toolbox's call <LEActivate>.
TOOL_LE_ACTIVATE = $0F14

;; The number of the Toolbox's call <LEDeactivate>.
TOOL_LE_DEACTIVATE = $1014

;; The number of the Toolbox's call <LEKey>.
TOOL_LE_KEY = $1114

;; The number of the Toolbox's call <LEUpdate>.
TOOL_LE_UPDATE = $1714

;; The number of the Toolbox's call <ZeroScrap>.
TOOL_ZERO_SCRAP = $0B16

;; The number of the Toolbox's call <PutScrap>.
TOOL_PUT_SCRAP = $0C16

;; The number of the Toolbox's call <GetScrapHandle>.
TOOL_GET_SCRAP_HANDLE = $0E16

;; The number of the Toolbox's call <GetScrapSize>.
TOOL_GET_SCRAP_SIZE = $0F16

;; The number of the Toolbox's call <InstallFont>.
TOOL_INSTALL_FONT = $0E1B
