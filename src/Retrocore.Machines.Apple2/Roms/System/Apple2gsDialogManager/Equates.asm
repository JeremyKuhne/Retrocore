; retrocore: style=strict
;; Constants and names of the Dialog Manager.

; The machine.

;; The bank that the code runs in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = $FC0000

; The Toolbox. The *Toolbox Reference* has the calls and the tables, in volume 2's appendix A.

;; The vector that goes to a function of a system tool set. A program calls it with the function's number in X, whose
;; low byte is the tool set's.
ToolDispatcher = $E10000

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

;; The place of the control's value.
CONTROL_VALUE = $12

;; The place of the pointer to the control's definition procedure. Bit 31 is 1 in an extended control, whose procedure
;; may be one of the ROM's.
CONTROL_PROCEDURE = $14

; The Event Manager's record of an event, from the *Toolbox Reference*'s chapter 7.

;; The place of the event's kind.
EVENT_KIND = 0

;; The place of what the kind has to say: the character of a key, or the number of the mouse's button.
EVENT_MESSAGE = 2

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

; What an item's control has.

;; The place in an item's control of the item's number.
ITEM_NUMBER = $20

;; The place in an item's control of its text, or whatever its type needs.
ITEM_DESCRIPTION = $1C

;; The place in an item's control of its type. Bit 15 is 1 for an item that a click doesn't end the dialog for.
ITEM_TYPE = $22

;; The place in a scroll bar's control of the pointer to the program's action procedure.
ITEM_SCROLL_ACTION = $38

; A window's record, and what a dialog has after it. The window's pointer, which these places start at, is 4 bytes
; after the record's start.

;; The place, from the window's pointer, of the handle of its first control.
DIALOG_CONTROLS = $C6

;; The place of the dialog's kind: 1 for a modal one, and 2 for a modeless one.
DIALOG_KIND = $112

;; The place of the number of the text to edit that has the caret, or 0.
DIALOG_EDITED = $114

;; The place of the number of the button that Return is for.
DIALOG_DEFAULT_BUTTON = $116

; The Dialog Manager's part of the direct page, for other routines.

;; The place of <PageUser>.
PAGE_USER = $82

;; The place of <PageFont>.
PAGE_FONT = $84

;; The place of <PageSound>, from its second byte on.
PAGE_SOUND = $89

;; The place of <PageStage>.
PAGE_STAGE = $8C

;; The place of <PageAlert>.
PAGE_ALERT = $8E

;; The place of <PageTexts>.
PAGE_TEXTS = $90

;; The place of the high word of <ModalDialog2>'s result.
PAGE_LAST_HIGH = $A0

;; The place of <PageBlockHandle>.
PAGE_BLOCK = $A2

;; The place of <PageIconPlace>.
PAGE_ICON_PLACE = $AA

; The parameters for NewWindow, from the *Toolbox Reference*'s chapter 25.

;; The place of the bits for the window's frame.
WINDOW_FRAME = 2

;; The place of the pointer to the title.
WINDOW_TITLE = 4

;; The place of the long word for the program.
WINDOW_REFERENCE = 8

;; The place of the rectangle of the window when it is zoomed.
WINDOW_ZOOM = $0C

;; The place of the pointer to the window's definition procedure, or 0.
WINDOW_FRAME_PROCEDURE = $32

;; The place of the window's rectangle.
WINDOW_POSITION = $3E

;; The place of the pointer to the window in front of it. All bits are 1 for no window.
WINDOW_BEHIND = $46

;; The place of the pointer to the window's record.
WINDOW_STORAGE = $4A

; The template of a dialog. The pointers to its items come from offset 14 on.

;; The place of a word that isn't 0 for a dialog that is visible at once.
DIALOG_TEMPLATE_VISIBLE = 8

;; The place of the long word for the program.
DIALOG_TEMPLATE_REFERENCE = $0A

; The template of an alert. The pointers to its items come from offset 14 on.

;; The place of its number.
ALERT_TEMPLATE_NUMBER = 8

;; The place of a byte for each of the four stages.
ALERT_TEMPLATE_STAGES = $0A

; The template of an item.

;; The place of the item's number.
ITEM_TEMPLATE_NUMBER = 0

;; The place of its rectangle.
ITEM_TEMPLATE_RECTANGLE = 2

;; The place of its type.
ITEM_TEMPLATE_TYPE = $0A

;; The place of its text, or whatever its type needs.
ITEM_TEMPLATE_DESCRIPTION = $0C

;; The place of its value.
ITEM_TEMPLATE_VALUE = $10

;; The place of the pointer to its color table.
ITEM_TEMPLATE_COLORS = $14

; What the description of a <ITEM_USER_CONTROL_2> points to.

;; The place of the pointer to the definition procedure.
USER_CONTROL_PROCEDURE = 0

;; The place of the pointer to the title.
USER_CONTROL_TITLE = 4

;; The place of the word that goes to <NewControl> as its second parameter.
USER_CONTROL_PARAMETER_2 = 8

;; The place of the word that goes to <NewControl> as its first parameter.
USER_CONTROL_PARAMETER_1 = $0A

; The edit record, from the *Toolbox Reference*'s chapter 10.

;; The place of the handle of the text.
EDIT_TEXT = 0

;; The place of the number of characters.
EDIT_LENGTH = 4

; The picture of an icon.

;; The place of its image.
ICON_IMAGE = 8

; The Memory Manager's handles, from the *Toolbox Reference*'s chapter 12.

;; The place of a handle's attributes in its record, after the block's address.
HANDLE_ATTRIBUTES = 4

;; The attribute of a block that can't be moved.
ATTRIBUTE_LOCKED = $8000

; The Control Manager's messages to a definition procedure, from the *Toolbox Reference*'s chapters 4 and 28.

;; Asks for the size of the control's record.
MESSAGE_RECORD_SIZE = 12

; The Event Manager's kinds of events and modifiers, from the *Toolbox Reference*'s chapter 7.

;; The kind of the event for a key.
EVENT_KEY = 3

;; The kind of the event for a key that repeats.
EVENT_KEY_AGAIN = 5

;; The Apple key is down.
MODIFIER_APPLE = $0100

; The keys.

;; The left arrow.
KEY_LEFT = $08

;; Tab.
KEY_TAB = $09

;; Return.
KEY_RETURN = $0D

;; The right arrow.
KEY_RIGHT = $15

; The bits of a control's flags, from the *Toolbox Reference*'s chapter 4.

;; The bit of a control's flags for one that isn't visible.
CONTROL_INVISIBLE = $80

; The Dialog Manager's own values.

;; The tool set's number.
DIALOG_TOOL_SET = 21

;; What <PageInUse> has while the tool set is active.
DIALOG_ACTIVE = $2348

;; The place of the last word to clear, from <PageFont> on.
PAGE_WORDS_END = $29

;; The bytes of the block with the parameters for <NewWindow> and an icon's handle.
BLOCK_BYTES = 98

;; The bytes of the parameters for <NewWindow>.
WINDOW_PARAMETERS_BYTES = 78

;; The bytes of a dialog's record.
DIALOG_RECORD_BYTES = $11C

;; The bytes of the control of a scroll bar.
SCROLL_CONTROL_BYTES = $3C

;; The place of the pointers to the items in a template.
TEMPLATE_ITEMS = 14

;; The error for a tool set that has started already.
ERROR_STARTED = $1501

;; The error for a tool set that hasn't started.
ERROR_NOT_STARTED = $1502

;; The error for an item of the wrong type: badItemType.
ERROR_ITEM_TYPE = $150A

;; The error for an item that couldn't be made: newItemFailed.
ERROR_NEW_ITEM = $150B

;; The error for an item that isn't there: itemNotFound.
ERROR_NO_ITEM = $150C

;; The error when the front window isn't a modal dialog: notModalDialog.
ERROR_NOT_MODAL = $150D

;; A modal dialog.
KIND_MODAL = 1

;; A modeless dialog.
KIND_MODELESS = 2

;; The number of <LECut> with its bytes exchanged. <LECopy>, <LEPaste> and <LEDelete> follow.
FIRST_CALL_FUNCTION = $1412

;; An end of a selection after the last character.
TEXT_END = $7FFF

; The types of items, from the *Toolbox Reference*'s chapter 6.

;; A button.
ITEM_BUTTON = 10

;; A scroll bar: the description is the program's action procedure.
ITEM_SCROLL_BAR = 13

;; A control of the program's: the description is its definition procedure.
ITEM_USER_CONTROL = 14

;; A text that the user can't edit.
ITEM_STATIC_TEXT = 15

;; A line of text to edit.
ITEM_EDIT_LINE = 17

;; An icon.
ITEM_ICON = 18

;; A control of the program's, with a title and parameters.
ITEM_USER_CONTROL_2 = 21

;; A long text with changes in it, for <LETextBox2>.
ITEM_LONG_TEXT_2 = 22

;; The number after the last type.
ITEM_TYPES_END = 23

;; The bit of a type for an item that a click doesn't end the dialog for.
ITEM_DISABLED = $8000

; What a scroll bar's action procedure is asked for.

;; The size of what shows.
SCROLL_GET_VIEW = 1

;; The size of the data.
SCROLL_GET_DATA = 2

;; The value to start with.
SCROLL_GET_VALUE = 3

;; To scroll up by a line. The new value comes back.
SCROLL_LINE_UP = 4

;; To scroll down by a line.
SCROLL_LINE_DOWN = 5

;; To scroll up by a page.
SCROLL_PAGE_UP = 6

;; To scroll down by a page.
SCROLL_PAGE_DOWN = 7

;; To scroll to the thumb's place.
SCROLL_THUMB = 8

;; The size of what shows, without an action procedure.
DEFAULT_VIEW_SIZE = 10

;; The size of the data, without an action procedure.
DEFAULT_DATA_SIZE = 300

; The parts of a control.

;; The up arrow of a scroll bar.
PART_UP = 5

;; The down arrow.
PART_DOWN = 6

;; The part above the thumb.
PART_PAGE_UP = 7

;; The part below the thumb.
PART_PAGE_DOWN = 8

;; The thumb.
PART_THUMB = $81

;; A text.
PART_STATIC_TEXT = 9

;; A line of text to edit.
PART_EDIT_LINE = 11

;; An item that the program draws.
PART_USER_ITEM = 12

;; A long text.
PART_LONG_TEXT = 13

;; An icon.
PART_ICON = 14

;; A long text with changes in it.
PART_LONG_TEXT_2 = 15

;; The part to highlight for a button.
PART_HIGHLIGHT_BUTTON = 2

;; The highlighted part of a control that isn't active.
HIGHLIGHT_INACTIVE = $FF

; Alerts.

;; The number of the item with an alert's icon.
ICON_ITEM = $8000

;; The bits of a stage with the number of beeps.
STAGE_SOUND_MASK = 3

;; The bit of a stage where Return is for the second button.
STAGE_DEFAULT_CANCEL = $40

;; The bit of a stage in which the alert shows.
STAGE_SHOWS = $80

;; The number of the last stage.
LAST_STAGE = 3

;; The frame of a modal dialog.
WINDOW_FRAME_ALERT = $2008

;; The bit of a frame for a window that is visible.
WINDOW_VISIBLE = $20

;; The bit of a frame for a window whose record is a block that <CloseWindow> frees: fAllocated.
WINDOW_RECORD_ALLOCATED = $4

;; The bit of a line's control byte for 640 pixels.
MODE_640 = $80

; Texts.

;; The character before the number of a text of <ParamText>.
PARAMETER_MARK = '^'

;; The bytes of the block for a text, to start with.
TEXT_ROOM = 520

;; The bytes that it grows by.
TEXT_GROW = 256

; Windows and the Event Manager.

;; <FindWindow>'s code for a window's contents: wInContent.
WINDOW_CONTENT = $13

;; The bits of its code without the one for a system window.
WINDOW_CODE_MASK = $7FFF

;; The kind of the event for the mouse's button.
EVENT_MOUSE_DOWN = 1

;; The kind of the event for a window that must be drawn.
EVENT_UPDATE = 6

;; The kind of the event for a window that comes to the front or leaves it.
EVENT_ACTIVATE = 8

;; The number of the kinds from 0 to the last that a dialog takes.
EVENTS_KNOWN = 9

;; The mask of all events.
EVENT_ALL = $FFFF

;; The bit of the modifiers for a window that comes to the front.
MODIFIER_ACTIVE = $0001

;; The bit of a filter's high word that has the default one run after it.
FILTER_AND_DEFAULT = $8000

; What a definition procedure gives as the size of its control.

;; The bytes of a text's control.
SIZE_TEXT_CONTROL = $2E

;; The bytes of another item's control.
SIZE_ITEM_CONTROL = $28

; The direct page, which the Control Manager shares.

;; <DIALOG_ACTIVE> while the tool set is active.
PageInUse = $80

;; The program's user ID.
PageUser = $82

;; The handle of the font for new dialogs, or 0.
PageFont = $84

;; The pointer to the program's routine that beeps for an alert, or 0.
PageSound = $88

;; The number of times in a row, up to 3, that the same alert was asked for.
PageStage = $8C

;; The number of the last alert.
PageAlert = $8E

;; The pointers to the texts of <ParamText>.
PageTexts = $90

;; The handle of the block with the parameters for <NewWindow>, and an icon's handle.
PageBlockHandle = $A2

;; The pointer to that block.
PageBlock = $A6

;; The pointer to what an alert uses as an icon's handle.
PageIconPlace = $AA

; The Toolbox's calls that this code makes.

;; The number of the Toolbox's call <SetWAP>.
TOOL_SET_WAP = $0D01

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

;; The number of the Toolbox's call <SysBeep>.
TOOL_SYS_BEEP = $2C03

;; The number of the Toolbox's call <Apple2gsToolbox:GetMasterSCB>.
TOOL_GET_MASTER_SCB = $1704

;; The number of the Toolbox's call <Apple2gsToolbox:SetPort>.
TOOL_SET_PORT = $1B04

;; The number of the Toolbox's call <Apple2gsToolbox:GetPort>.
TOOL_GET_PORT = $1C04

;; The number of the Toolbox's call <Apple2gsToolbox:SetOrigin>.
TOOL_SET_ORIGIN = $2304

;; The number of the Toolbox's call <Apple2gsToolbox:SetClip>.
TOOL_SET_CLIP = $2404

;; The number of the Toolbox's call <Apple2gsToolbox:GetClip>.
TOOL_GET_CLIP = $2504

;; The number of the Toolbox's call <Apple2gsToolbox:SetPenSize>.
TOOL_SET_PEN_SIZE = $2C04

;; The number of the Toolbox's call <Apple2gsToolbox:SetSolidPenPat>.
TOOL_SET_SOLID_PEN_PAT = $3704

;; The number of the Toolbox's call <Apple2gsToolbox:InsetRect>.
TOOL_INSET_RECT = $4C04

;; The number of the Toolbox's call <Apple2gsToolbox:FrameRect>.
TOOL_FRAME_RECT = $5304

;; The number of the Toolbox's call <Apple2gsToolbox:EraseRect>.
TOOL_ERASE_RECT = $5504

;; The number of the Toolbox's call <Apple2gsToolbox:NewRgn>.
TOOL_NEW_RGN = $6704

;; The number of the Toolbox's call <Apple2gsToolbox:DisposeRgn>.
TOOL_DISPOSE_RGN = $6804

;; The number of the Toolbox's call <Apple2gsToolbox:SetFont>.
TOOL_SET_FONT = $9404

;; The number of the Toolbox's call <Apple2gsToolbox:GetFontInfo>.
TOOL_GET_FONT_INFO = $9604

;; The number of the Toolbox's call <Apple2gsToolbox:SetForeColor>.
TOOL_SET_FORE_COLOR = $A004

;; The number of the Toolbox's call <Apple2gsToolbox:SetBackColor>.
TOOL_SET_BACK_COLOR = $A204

;; The number of the Toolbox's call <Apple2gsToolbox:PPToPort>.
TOOL_PP_TO_PORT = $D604

;; The number of the Toolbox's call SystemTask.
TOOL_SYSTEM_TASK = $1905

;; The number of the Toolbox's call <GetNextEvent>.
TOOL_GET_NEXT_EVENT = $0A06

;; The number of the Toolbox's call <NewWindow>.
TOOL_NEW_WINDOW = $090E

;; The number of the Toolbox's call <CloseWindow>.
TOOL_CLOSE_WINDOW = $0B0E

;; The number of the Toolbox's call <FrontWindow>.
TOOL_FRONT_WINDOW = $150E

;; The number of the Toolbox's call <FindWindow>.
TOOL_FIND_WINDOW = $170E

;; The number of the Toolbox's call <BeginUpdate>.
TOOL_BEGIN_UPDATE = $1E0E

;; The number of the Toolbox's call <EndUpdate>.
TOOL_END_UPDATE = $1F0E

;; The number of the Toolbox's call <NewControl>.
TOOL_NEW_CONTROL = $0910

;; The number of the Toolbox's call <DisposeControl>.
TOOL_DISPOSE_CONTROL = $0A10

;; The number of the Toolbox's call <SetCtlTitle>.
TOOL_SET_CTL_TITLE = $0C10

;; The number of the Toolbox's call <GetCtlTitle>.
TOOL_GET_CTL_TITLE = $0D10

;; The number of the Toolbox's call <HideControl>.
TOOL_HIDE_CONTROL = $0E10

;; The number of the Toolbox's call <ShowControl>.
TOOL_SHOW_CONTROL = $0F10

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

;; The number of the Toolbox's call <GetCtlDPage>.
TOOL_GET_CTL_D_PAGE = $1F10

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

;; The number of the Toolbox's call <LETextBox>.
TOOL_LE_TEXT_BOX = $1814

;; The number of the Toolbox's call <LETextBox2>.
TOOL_LE_TEXT_BOX2 = $2014

;; The number of the Toolbox's call <DialogShutDown>.
TOOL_DIALOG_SHUT_DOWN = $0315

;; The number of the Toolbox's call <NewModalDialog>.
TOOL_NEW_MODAL_DIALOG = $0A15

;; The number of the Toolbox's call <CloseDialog>.
TOOL_CLOSE_DIALOG = $0C15

;; The number of the Toolbox's call <NewDItem>.
TOOL_NEW_D_ITEM = $0D15

;; The number of the Toolbox's call <ModalDialog>.
TOOL_MODAL_DIALOG = $0F15

;; The number of the Toolbox's call <DlgCut>.
TOOL_DLG_CUT = $1215

;; The number of the Toolbox's call <DlgCopy>.
TOOL_DLG_COPY = $1315

;; The number of the Toolbox's call <DlgPaste>.
TOOL_DLG_PASTE = $1415

;; The number of the Toolbox's call <DrawDialog>.
TOOL_DRAW_DIALOG = $1615

;; The number of the Toolbox's call <GetControlDItem>.
TOOL_GET_CONTROL_D_ITEM = $1E15

;; The number of the Toolbox's call <SelectIText>.
TOOL_SELECT_I_TEXT = $2115

;; The number of the Toolbox's call <GetNewDItem>.
TOOL_GET_NEW_D_ITEM = $3315

;; The number of the Toolbox's call <SetDefButton>.
TOOL_SET_DEF_BUTTON = $3815
