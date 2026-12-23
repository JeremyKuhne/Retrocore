; retrocore: style=strict
;; Constants and names of the List Manager.

; The machine.

;; The bank that the code runs in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = $FC0000

;; The keys that are down with a character: bit 7 for Apple, bit 6 for Option, and bit 0 for Shift.
KeyModifiers = $C025

; The Toolbox. The *Toolbox Reference* has the calls and the tables, in volume 2's appendix A.

;; The vector that goes to a function of a system tool set. A program calls it with the function's number in X, whose
;; low byte is the tool set's.
ToolDispatcher = $E10000

; The ends of the calls, in ROM 03's bank $FE.

;; Ends a call: moves the two return addresses over the parameters, and returns with the error in A and the carry set
;; if there is one. X has the error or 0, and Y the bytes of the parameters.
EndCall = $FEFCB4

; The record of a control, from the *Toolbox Reference*'s chapter 4. An extended control, which NewControl2 makes,
; has all of it, and an old one ends after its color table.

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

;; The place of the long word that the kind of the control defines.
CONTROL_DATA = $1C

;; The place of the long word for the program.
CONTROL_REFERENCE = $20

;; The place of the pointer to the color table, or 0 for the standard colors.
CONTROL_COLORS = $24

;; The place in an extended control's record of the flags of its template: bits 0 and 1 are the kind of the reference
;; to its data.
CONTROL_MORE_FLAGS = $3C

; What a list's control has of its own.

;; The place in a list's control of the number of members that show at once.
LIST_CONTROL_VIEW = $1C

;; The place of the number of the list's members.
LIST_CONTROL_COUNT = $1E

;; The place of the pointer to the program's routine that draws a member, or 0.
LIST_CONTROL_DRAW = $28

;; The place of the height of a member in lines.
LIST_CONTROL_MEMBER_HEIGHT = $2C

;; The place of the bytes of a member's record.
LIST_CONTROL_MEMBER_SIZE = $2E

;; The place of the reference to the members: a pointer, a handle or a resource's number.
LIST_CONTROL_MEMBERS = $30

;; The place of the handle of the list's scroll bar.
LIST_CONTROL_SCROLL_BAR = $34

; The program's list record, from the *Toolbox Reference*'s chapter 11.

;; The place of the list's rectangle, without its scroll bar.
LIST_RECORD_RECTANGLE = 0

;; The place of the number of members.
LIST_RECORD_COUNT = 8

;; The place of the number of members that show at once.
LIST_RECORD_VIEW = $0A

;; The place of the list's type: bit 0 is 1 for strings that a zero ends, and bit 1 where one member at most can be
;; selected.
LIST_RECORD_TYPE = $0C

;; The place of the number of the first member that shows.
LIST_RECORD_START = $0E

;; The place of the handle of the list's control.
LIST_RECORD_CONTROL = $10

;; The place of the pointer to the program's routine that draws a member, or 0.
LIST_RECORD_DRAW = $14

;; The place of the height of a member in lines.
LIST_RECORD_MEMBER_HEIGHT = $18

;; The place of the bytes of a member's record.
LIST_RECORD_MEMBER_SIZE = $1A

;; The place of the pointer to the members.
LIST_RECORD_MEMBERS = $1C

;; The place of the long word for the program.
LIST_RECORD_REFERENCE = $20

;; The place of the pointer to the list's color table, or 0. The guide has it be the scroll bar's.
LIST_RECORD_COLORS = $24

; The template of a list's control for NewControl2, from the *Toolbox Reference*'s chapter 28.

;; The place of the number of parameters in the template.
LIST_TEMPLATE_PARAMETERS = 0

;; The place of the control's rectangle.
LIST_TEMPLATE_RECTANGLE = 6

;; The place of the number of members.
LIST_TEMPLATE_COUNT = $1A

;; The place of the number of members that show at once, or 0 for as many as fit.
LIST_TEMPLATE_VIEW = $1C

;; The place of the list's type, as in <LIST_RECORD_TYPE>.
LIST_TEMPLATE_TYPE = $1E

;; The place of the number of the first member that shows.
LIST_TEMPLATE_START = $20

;; The place of the pointer to the program's routine that draws a member, or 0.
LIST_TEMPLATE_DRAW = $22

;; The place of the height of a member in lines.
LIST_TEMPLATE_MEMBER_HEIGHT = $26

;; The place of the reference to the members.
LIST_TEMPLATE_MEMBERS = $2A

;; The place of the pointer to the color table, in a template with 15 parameters.
LIST_TEMPLATE_COLORS = $2E

; A member's record. A program can have more after the flags.

;; The place of the reference to the member's text.
MEMBER_TEXT = 0

;; The place of the member's flags.
MEMBER_FLAGS = 4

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

;; The members of a list.
RESOURCE_LIST_MEMBERS = $801C

;; A string that a zero ends.
RESOURCE_C_STRING = $801D

; The Control Manager's messages to a definition procedure, from the *Toolbox Reference*'s chapters 4 and 28.

;; A control is new.
MESSAGE_INITIALIZE = 3

;; Asks for the size of the control's record.
MESSAGE_RECORD_SIZE = 12

; The flags of a member.

;; The member is selected.
MEMBER_SELECTED = $80

;; The member shows dimmed, and isn't highlighted when it is selected.
MEMBER_DISABLED = $40

;; The calls that select members leave this one alone, and so does a click where the list's type has
;; <LIST_KEEPS_INACTIVE>. The documents have it show dimmed, but only <MEMBER_DISABLED> does that.
MEMBER_INACTIVE = $20

;; The pixels from the left side of the list to a member's text.
MEMBER_TEXT_OFFSET = 10

; The type of a list.

;; The members' strings end with a zero, where Pascal's start with their length.
LIST_C_STRINGS = 1

;; One member at most can be selected.
LIST_SINGLE = 2

;; The scroll bar takes its place from the list's rectangle. The List Manager then makes the rectangle smaller, and
;; clears the bit.
LIST_SCROLL_BAR_INSIDE = 4

; The List Manager's own messages to its definition procedure.

;; Finds the selected member after another, and has it be not selected.
MESSAGE_NEXT_MEMBER = $8000

;; Takes the program's list record again.
MESSAGE_NEW_LIST = $8001

;; Draws one member, or all of them.
MESSAGE_DRAW_MEMBER = $8002

;; The number of the Control Manager's messages that <ListMessages> has.
MESSAGES_KNOWN = 20

;; The bytes of a list's control that <NewControl> makes.
LIST_CONTROL_SIZE = $38

;; The bytes of a list's color table.
LIST_COLORS_SIZE = 10

;; The part of a control that a click in a list is in.
LIST_PART = $88

; QuickDraw II.

;; The text mode that draws a character's own pixels alone: modeForeCopy.
TEXT_FOREGROUND_COPY = 4

; The scroll bar.

;; The flags of a scroll bar with an up arrow and a down arrow.
SCROLL_BAR_VERTICAL = 3

; The Event Manager.

;; The kind of the event for the button's release.
EVENT_MOUSE_UP = 2

;; The mask of the events that end or go on with a selection: the button's release, and bit 10's desk accessory
;; events.
SELECTION_EVENTS = $0404

; More flags of a list's type.

;; A click doesn't select inactive members. The *Toolbox Reference* doesn't have this bit, but Apple's technical notes
;; do.
LIST_KEEPS_INACTIVE = $40

; The Control Manager's own definition procedures.

;; The procedure of the scroll bars.
SCROLL_BAR_PROCEDURE = $06000000

; The Toolbox's calls that this code makes.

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

;; The number of the Toolbox's call <Apple2gsToolbox:SetPenSize>.
TOOL_SET_PEN_SIZE = $2C04

;; The number of the Toolbox's call <Apple2gsToolbox:SetPenMask>.
TOOL_SET_PEN_MASK = $3204

;; The number of the Toolbox's call <Apple2gsToolbox:PenNormal>.
TOOL_PEN_NORMAL = $3604

;; The number of the Toolbox's call <Apple2gsToolbox:SetSolidPenPat>.
TOOL_SET_SOLID_PEN_PAT = $3704

;; The number of the Toolbox's call <Apple2gsToolbox:SetSolidBackPat>.
TOOL_SET_SOLID_BACK_PAT = $3804

;; The number of the Toolbox's call <Apple2gsToolbox:MoveTo>.
TOOL_MOVE_TO = $3A04

;; The number of the Toolbox's call <Apple2gsToolbox:InsetRect>.
TOOL_INSET_RECT = $4C04

;; The number of the Toolbox's call <Apple2gsToolbox:PtInRect>.
TOOL_PT_IN_RECT = $4F04

;; The number of the Toolbox's call <Apple2gsToolbox:FrameRect>.
TOOL_FRAME_RECT = $5304

;; The number of the Toolbox's call <Apple2gsToolbox:EraseRect>.
TOOL_ERASE_RECT = $5504

;; The number of the Toolbox's call <Apple2gsToolbox:NewRgn>.
TOOL_NEW_RGN = $6704

;; The number of the Toolbox's call <Apple2gsToolbox:DisposeRgn>.
TOOL_DISPOSE_RGN = $6804

;; The number of the Toolbox's call <Apple2gsToolbox:ScrollRect>.
TOOL_SCROLL_RECT = $7E04

;; The number of the Toolbox's call <Apple2gsToolbox:GlobalToLocal>.
TOOL_GLOBAL_TO_LOCAL = $8504

;; The number of the Toolbox's call <Apple2gsToolbox:SetFontFlags>.
TOOL_SET_FONT_FLAGS = $9804

;; The number of the Toolbox's call <Apple2gsToolbox:GetFontFlags>.
TOOL_GET_FONT_FLAGS = $9904

;; The number of the Toolbox's call <SetTextMode>.
TOOL_SET_TEXT_MODE = $9C04

;; The number of the Toolbox's call <Apple2gsToolbox:GetTextMode>.
TOOL_GET_TEXT_MODE = $9D04

;; The number of the Toolbox's call <Apple2gsToolbox:SetForeColor>.
TOOL_SET_FORE_COLOR = $A004

;; The number of the Toolbox's call <Apple2gsToolbox:DrawString>.
TOOL_DRAW_STRING = $A504

;; The number of the Toolbox's call <Apple2gsToolbox:DrawCString>.
TOOL_DRAW_C_STRING = $A604

;; The number of the Toolbox's call <GetNextEvent>.
TOOL_GET_NEXT_EVENT = $0A06

;; The number of the Toolbox's call <Multiply>.
TOOL_MULTIPLY = $090B

;; The number of the Toolbox's call <UDivide>.
TOOL_U_DIVIDE = $0B0B

;; The number of the Toolbox's call <InvalRect>.
TOOL_INVAL_RECT = $3A0E

;; The number of the Toolbox's call <NewControl>.
TOOL_NEW_CONTROL = $0910

;; The number of the Toolbox's call <HideControl>.
TOOL_HIDE_CONTROL = $0E10

;; The number of the Toolbox's call <ShowControl>.
TOOL_SHOW_CONTROL = $0F10

;; The number of the Toolbox's call <SetCtlValue>.
TOOL_SET_CTL_VALUE = $1910

;; The number of the Toolbox's call <GetCtlValue>.
TOOL_GET_CTL_VALUE = $1A10

;; The number of the Toolbox's call <SetCtlParams>.
TOOL_SET_CTL_PARAMS = $1B10

;; The number of the Toolbox's call <GrowSize>.
TOOL_GROW_SIZE = $1E10

;; The number of the Toolbox's call <SetCtlAction>.
TOOL_SET_CTL_ACTION = $2010

;; The number of the Toolbox's call <SetCtlRefCon>.
TOOL_SET_CTL_REF_CON = $2210

;; The number of the Toolbox's call <EraseControl>.
TOOL_ERASE_CONTROL = $2410

;; The number of the Toolbox's call <DrawOneCtl>.
TOOL_DRAW_ONE_CTL = $2510

;; The number of the Toolbox's call <DrawMember>.
TOOL_DRAW_MEMBER = $0C1C

;; The number of the Toolbox's call <SelectMember>.
TOOL_SELECT_MEMBER = $0D1C

;; The number of the Toolbox's call <ResetMember>.
TOOL_RESET_MEMBER = $0F1C

;; The number of the Toolbox's call <DrawMember2>.
TOOL_DRAW_MEMBER2 = $111C

;; The number of the Toolbox's call <ResetMember2>.
TOOL_RESET_MEMBER2 = $131C

;; The number of the Toolbox's call LoadResource.
TOOL_LOAD_RESOURCE = $0E1E
