; rom: $9020-$BFB4 sha256=179feed2101dfcb02c32bb00a2fc88590182610bf1f254c990fdb8360b2a125b
; bank: $FD
; a16: $910C-$9216
; a16: $92DC-$BF89
; i16: $9116-$BF81
; data: $9020-$90FF
; data: $9C77-$9C80
; data: $9CCD-$9CE8
; data: $9E3E-$9E82
; data: $A048-$A070
; data: $A43D-$A804
; data: $A815-$A83C
; data: $A8BA-$A8BF
; data: $AB90-$ABB7
; data: $AD35-$AD5C
; data: $AE0A-$AE31
; data: $AF39-$AF60
; data: $B141-$B152
; data: $B780-$B7A7
; data: $BC5C-$BC83
; data: $BEAE-$BED5
;; The names of the Apple IIgs's ControlManager, ROM 03, $9020-$BFB4
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu W65C816

;; An empty check box. Two characters on is the one with a cross.
ICON_CHECK_BOX = 0

;; Draws the control, or one part.
MESSAGE_DRAW = 0

;; The argument of <MESSAGE_PARTS> to hide the control.
PARTS_HIDE = 0

;; The one to erase it.
PARTS_ERASE = 1

;; A static text has marks for other texts in it.
TEXT_SUBSTITUTE = 2

;; Asks for the limits for dragging the thumb.
MESSAGE_THUMB = 6

;; The controls are active also while the window isn't: fCtlTie.
FRAME_CONTROLS_INDEPENDENT = 8

;; The up arrow.
ICON_UP = 8

;; The mouse's button is down in the control.
MESSAGE_TRACK = 8

;; The control has another value.
MESSAGE_NEW_VALUE = 9

;; Asks for the size of the control's record.
MESSAGE_RECORD_SIZE = 12

;; The control gets the keys now, or doesn't any more.
MESSAGE_CHANGE_TARGET = 14

;; The size box.
ICON_SIZE_BOX = 16

;; Hides, erases or shows a control that is made of several.
MESSAGE_PARTS = 18

;; The window's state has changed.
MESSAGE_WINDOW_STATE = 19

;; The window is visible.
FRAME_VISIBLE = 32

;; The highlighted part of a control that isn't active.
PART_INACTIVE = 255

;; The number of the Toolbox's call NewHandle.
TOOL_NEW_HANDLE = 2306

;; The number of the Toolbox's call SpecialRect.
TOOL_SPECIAL_RECT = 3090

;; The number of the Toolbox's call `SetWAP`.
TOOL_SET_WAP = 3329

;; The number of the Toolbox's call DisposeHandle.
TOOL_DISPOSE_HANDLE = 4098

;; The number of the Toolbox's call GetHandleSize.
TOOL_GET_HANDLE_SIZE = 6146

;; The attribute of a block that can't be moved.
ATTRIBUTE_LOCKED = 32768

;; A parameter of a scroll bar that stays as it is.
SAME_VALUE = 65535

;; The bank that the code runs in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = 16580608

.scope CallAddress

;; The address less one, for the rtl.
AddressLow = $01

.endscope

.scope CallNumber

;; The low word of the number.
NumberLow = $01

.endscope


;; The control's handle.
ControlHandle = $01

.scope DrawButton

;; The width of the title.
TitleWidth = $01

.endscope

.scope DrawTitle

;; The width of the outline.
PenWidth = $01

.endscope

.scope DrawWholeScrollBar

;; The flags with the arrows that the scroll bar has.
Arrows = $01

.endscope

.scope EraseControl

;; <PARTS_HIDE> or <PARTS_ERASE>.
KeptParts = $01

.endscope

.scope FinishCall

;; The bytes of the parameters.
Bytes = $01

.endscope

.scope MakePattern

;; The word that is made.
Mixed = $01

.endscope

.scope MakePictureHandle

;; The low word of the reference, once the return address is off the stack.
HandleLow = $01

.endscope

.scope NewControl2

;; The low word of the handle of a resource with a template.
HandleLow = $01

.endscope

.scope PushPagePlace

;; The place's address.
PageAddress = $01

.endscope

.scope PushWordOfColor

;; The color, in more and more of the word.
Spread = $01

.endscope

.scope RepeatColor

;; The color, in more and more of the word.
Spread = $01

.endscope

.scope SetTextColors

;; The color, in more and more of the word.
Spread = $01

.endscope

.scope SpreadColor

;; The color, in more and more of the word.
Spread = $01

.endscope

.scope StaticTextDefinition

;; The caller's direct page.
PageBefore = $01

.endscope

.scope CallNumber continued

;; The bytes in its middle.
NumberMiddle = $02

.endscope

.scope CallPointer

;; Bits 8 to 23 of the address, for <CallAddress>.
HighBytes = $02

.endscope

.scope CallResource

;; The two high bytes of the pointer to the code.
ProcedureHigh = $02

.endscope

.scope ChangeTarget

;; The low word of the handle of the one before.
OldLow = $03

.endscope

.scope DrawColoredBox

;; The color of the frame.
FrameColor = $03

.endscope

.scope DrawStaticText

;; The handle to unlock, with the direct page on the stack.
LockedHandle = $03

;; The low word of the pointer to the text.
PointerLow = $03

.endscope

.scope FinishCall continued

;; Their start.
ReturnLow = $03

.endscope

.scope LoadDraggedBox

;; The high word of the pointer to the rectangle.
PointerHigh = $03

.endscope

.scope MakePattern continued

;; The word for the one kind of line.
EvenWord = $03

.endscope

.scope MakePictureHandle continued

;; The low word of the reference, or its high word without the return address.
ReferenceLow = $03

.endscope

.scope MakeTextPointer

;; The reference, and then the handle.
Reference = $03

;; The low word of the reference.
ReferenceLow = $03

.endscope

.scope NewControl2 continued

;; Its high word.
HandleHigh = $03

.endscope

.scope PushTitle

;; The low word of the reference.
TitleLow = $03

.endscope

.scope ScaleValue

;; The remainder.
Remainder = $03

.endscope

.scope SetThumbLimits

;; The columns to make the rectangle smaller by: less than 0.
Columns = $03

.endscope

.scope StaticTextDefinition continued

;; The caller's data bank.
BankBefore = $03

.endscope

.scope ThumbDragged

;; The thumb's length, and then what the thumb leaves of the part between the arrows.
ThumbRoom = $03

.endscope

.scope CallNumber continued

;; The kind, in the low byte.
NumberKind = $04

.endscope

.scope StaticTextDefinition continued

;; The pointer to the control's record.
DataPointer = $04

.endscope

.scope ChangeTarget continued

;; Its high word.
OldHigh = $05

.endscope


;; The pointer to its record.
ControlPointer = $05

.scope DrawColoredBox continued

;; The color of the inside.
InsideColor = $05

.endscope

.scope DrawDownBox

;; The pointer to the control's record.
ControlPointer = $05

.endscope

.scope DrawLeftBox

;; The pointer to the control's record.
ControlPointer = $05

.endscope

.scope DrawMiddle

;; The pointer to the control's record.
ControlPointer = $05

.endscope

.scope DrawRightBox

;; The pointer to the control's record.
ControlPointer = $05

.endscope

.scope DrawStaticText continued

;; Its high word.
PointerHigh = $05

.endscope

.scope DrawUpBox

;; The pointer to the control's record.
ControlPointer = $05

.endscope

.scope FinishCall continued

;; Their middle.
ReturnMiddle = $05

.endscope

.scope InitializeScrollBar

;; The pointer to the control's record.
ControlPointer = $05

.endscope

.scope LoadResourceHandle

;; The resource's number.
ResourceNumber = $05

.endscope

.scope LoadResourcePointer

;; The resource's number.
ResourceNumber = $05

.endscope

.scope MakePattern continued

;; The word for the other.
OddWord = $05

.endscope

.scope MakePictureHandle continued

;; Its high word, or the result's low word.
ReferenceHigh = $05

.endscope

.scope MakeTextPointer continued

;; Its high word.
ReferenceHigh = $05

.endscope

.scope NeedsThumb

;; The pointer to the control's record.
ControlPointer = $05

.endscope

.scope NewScrollBarSizes

;; The pointer to the control's record.
ControlPointer = $05

.endscope

.scope NewScrollBarValue

;; The pointer to the control's record.
ControlPointer = $05

.endscope

.scope PlaceThumb

;; The pointer to the control's record.
ControlPointer = $05

.endscope

.scope PushTitle continued

;; Its high word.
TitleHigh = $05

;; The handle, then the pointer.
TitlePointer = $05

.endscope

.scope SetThumbLimits continued

;; The pointer to the control's record.
ControlPointer = $05

.endscope

.scope TestScrollBar

;; The pointer to the control's record.
ControlPointer = $05

.endscope

.scope ThumbDragged continued

;; The pointer to the control's record.
ControlPointer = $05

.endscope

.scope CallResource continued

;; The low word of the result.
ResultLow = $07

.endscope

.scope CtlStatus

;; The caller's result.
Result = $07

.endscope

.scope CtlVersion

;; The caller's result.
Result = $07

.endscope

.scope DrawColoredBox continued

;; One of them, with a pointer on the stack too.
PushedColor = $07

.endscope

.scope FinishCall continued

;; The end of the two return addresses.
ReturnHigh = $07

.endscope

.scope MakePictureHandle continued

;; The low word of the result, or its high word.
ResultLow = $07

.endscope

.scope MakeTextPointer continued

;; Its kind.
Kind = $07

;; Its kind.
ReferenceKind = $07

.endscope

.scope ScaleValue continued

;; The number to divide by.
Divisor = $07

.endscope

.scope StaticTextDefinition continued

;; The return address.
ReturnTo = $08

.endscope

.scope CMLoadResource

;; The resource's number.
ResourceNumber = $09

.endscope

.scope CMReleaseResource

;; The resource's number.
ResourceNumber = $09

.endscope

.scope CallResource continued

;; Its high word.
ResultHigh = $09

.endscope

.scope CtlStartUp

;; The program's user ID, before <BeginCall>.
UserOnStack = $09

.endscope

.scope LoadResourceHandle continued

;; Its type.
ResourceType = $09

.endscope

.scope LoadResourcePointer continued

;; Its type.
ResourceType = $09

.endscope

.scope MakeTextPointer continued

;; The low word of the pointer.
ResultLow = $09

;; The pointer to the text.
TextPointer = $09

.endscope


;; The pointer to the window's record.
WindowRecord = $09

.scope LoadResourceHandle continued

;; Its handle.
Result = $0B

.endscope

.scope LoadResourcePointer continued

;; Its handle, then the pointer.
Result = $0B

.endscope

.scope MakeTextPointer continued

;; Its high word.
ResultHigh = $0B

.endscope

.scope ResourceFailed

;; The error.
Error = $0B

.endscope

.scope ScaleValue continued

;; The same, with the product and a word more on the stack.
DivisorBefore = $0B

.endscope

.scope StaticTextDefinition continued

;; The control's handle.
ControlToUse = $0B

.endscope

.scope CMLoadResource continued

;; Its type.
ResourceType = $0D

.endscope

.scope CMReleaseResource continued

;; Its type.
ResourceType = $0D

.endscope

.scope CMLoadResource continued

;; Its handle.
Result = $0F

.endscope

.scope DrawStaticText continued

;; The handle of the text with the marks replaced, in place of the message's long word.
TextHandle = $0F

.endscope

.scope InitializePicture

;; The picture's handle, and then the pointer to it.
PicturePointer = $0F

;; The pointer to the template.
Template = $0F

.endscope

.scope InitializeStaticText

;; The pointer to the template.
Template = $0F

.endscope

.scope StaticTextDefinition continued

;; The long word.
ParameterLong = $0F

.endscope

.scope UseIconFont

;; The address of the routine.
Routine = $0F

.endscope


;; The pointer to the control's color table.
ColorPointer = $11

.scope StaticTextDefinition continued

;; The message.
MessageNumber = $13

.endscope


;; The top of a rectangle, most often the control's.
BoxTop = $15

.scope StaticTextDefinition continued

;; The result.
AnswerLong = $15

.endscope


;; Its left side.
BoxLeft = $17

;; Its bottom.
BoxBottom = $19

;; Its right side.
BoxRight = $1B

.scope MakeFromTemplate

;; The pointer to the template.
TemplatePointer = $25

.endscope


;; The mouse's line.
MouseLine = $25

.scope NewControl2 continued

;; The reference to the next template, and then the pointer to it.
TemplatePointer = $25

.endscope


;; The mouse's column.
MouseColumn = $27

;; The long word that goes with a message to a definition procedure, and its result.
Argument = $29

.scope HiliteControl

;; The part to draw: the one that was highlighted, or 0 for the whole control if it was inactive.
ChangedPart = $29

.endscope

.scope InitializeButton

;; The pointer to the template, for an extended control.
Template = $29

.endscope

.scope InitializeScrollBar continued

;; The part of the data that shows.
NewView = $29

;; The pointer to the template, for an extended control.
Template = $29

.endscope

.scope InitializeSizeBox

;; The pointer to the template, for an extended control.
Template = $29

.endscope

.scope LoadTemplateColors

;; The pointer to the template.
Template = $29

.endscope

.scope NewScrollBarSizes continued

;; The part of the data that shows, or <SAME_VALUE>.
NewView = $29

.endscope

.scope NewScrollBarValue continued

;; The value.
NewValue = $29

.endscope

.scope PressByKey

;; The pointer to the event record.
EventPointer = $29

.endscope

.scope TestScrollBar continued

;; The mouse's line.
Line = $29

.endscope

.scope ThumbDragged continued

;; How far it was dragged: the lines.
LineChange = $29

.endscope

.scope InitializeScrollBar continued

;; The size of the data.
NewTotal = $2B

.endscope

.scope NewScrollBarSizes continued

;; The size of the data, or <SAME_VALUE>.
NewTotal = $2B

.endscope

.scope TestScrollBar continued

;; The mouse's column.
Column = $2B

.endscope

.scope ThumbDragged continued

;; The columns.
ColumnChange = $2B

.endscope

.scope DragControl

;; How far it was dragged.
LineChange = $2D

.endscope

.scope DrawButton continued

;; Not 0 for a bold outline or a shadow.
IsBold = $2D

.endscope

.scope LoadControlBefore

;; The handle of the control that is after it.
NextHandle = $2D

.endscope

.scope LoadVisibleBox

;; The handle of the region, then the pointer to its rectangle.
Region = $2D

.endscope

.scope MakeNextCtlTarget

;; Not 0 once the search has started again at the first control.
HasWrapped = $2D

.endscope

.scope MakePattern continued

;; The pointer to the pattern.
PatternPointer = $2D

.endscope

.scope NewRadioValue

;; The number of the family.
Family = $2D

.endscope

.scope NewScrollBarValue continued

;; 2 for a horizontal scroll bar and 0 for a vertical one: the place of the coordinate in a rectangle.
Direction = $2D

.endscope

.scope PlaceThumb continued

;; 2 for a horizontal scroll bar and 0 for a vertical one: the place of the coordinate in a rectangle.
Direction = $2D

.endscope

.scope PrepareCopy

;; The pointer to the part of the port.
PortPart = $2D

.endscope

.scope RemoveControl

;; The pointer to the record of the control.
OldPointer = $2D

.endscope

.scope SetCtlValue

;; The one from before.
OldValue = $2D

.endscope

.scope TrackControl

;; The part where the button went down.
StartPart = $2D

.endscope


;; A value for one routine.
Work = $2D

.scope DragControl continued

;; The columns.
ColumnChange = $2F

.endscope

.scope DrawButton continued

;; Not 0 for square corners.
IsSquare = $2F

.endscope

.scope NewRadioValue continued

;; The handle of the button that is on now.
NewHandle = $2F

.endscope

.scope PlaceThumb continued

;; The length of the part between the arrows, and then what the thumb leaves of it.
Room = $2F

.endscope

.scope DrawButton continued

;; The call that draws the frame.
FrameTool = $31

.endscope

.scope PlaceThumb continued

;; Its start.
Start = $31

.endscope

.scope PrepareCopy continued

;; The pointer to its copy on the stack.
StackPart = $31

.endscope

.scope DrawButton continued

;; The call that fills the inside.
FillTool = $33

.endscope

.scope PlaceThumb continued

;; The thumb's length.
ThumbLength = $33

.endscope

.scope NewScrollBarValue continued

;; The start of the thumb's old place.
OldStart = $35

.endscope

.scope PlaceThumb continued

;; The thumb's rectangle until now.
OldThumb = $35

.endscope

.scope NewScrollBarValue continued

;; Its end.
OldEnd = $39

.endscope


;; The pointer to the program's port.
KeptPort = $3D

;; The pointer to the tool set's own block.
GlobalPointer = $41

;; The caller's direct page.
KeptPage = $46

.scope CallCtlDefProc

;; The long word for it.
MessageArgument = $4E

.endscope

.scope CtlStartUp continued

;; The direct page for the tool set.
Page = $4E

.endscope

.scope FindControl

;; The pointer to the window.
WindowToSearch = $4E

.endscope

.scope FindTargetCtl

;; The control's handle.
Result = $4E

.endscope

.scope GetCtlDPage

;; The direct page.
Result = $4E

.endscope

.scope GetCtlHandleFromID

;; The number.
Number = $4E

.endscope

.scope GetCtlParamPtr

;; The pointer.
Result = $4E

.endscope

.scope GrowSize

;; The height.
HeightResult = $4E

.endscope

.scope MakeNextCtlTarget continued

;; The control's handle.
Result = $4E

.endscope

.scope NewControl2 continued

;; The reference to the template or the list, and then the pointer to it.
Templates = $4E

.endscope

.scope NewControl

;; The pointer to its color table, or 0.
ColorTable = $4E

.endscope

.scope NotifyCtls

;; The pointer to the window, or 0 for the first one.
Window = $4E

.endscope

.scope SendEventToCtl

;; The pointer to the task record.
Event = $4E

.endscope

.scope SetCtlParamPtr

;; The pointer.
NewPointer = $4E

.endscope


;; The call's last parameter: a control's handle or the pointer to a window, as each call has it.
Subject = $4E

.scope TrackControl continued

;; The control's handle.
TrackedControl = $4E

.endscope

.scope CtlStartUp continued

;; The program's user ID.
ProgramUser = $50

.endscope

.scope GrowSize continued

;; The width.
WidthResult = $50

.endscope

.scope CallCtlDefProc continued

;; The message.
Message = $52

.endscope

.scope DragControl continued

;; The direction that it can be dragged in, or 0 for both.
Axis = $52

.endscope

.scope FindControl continued

;; The line on the screen, then in the window.
Line = $52

.endscope

.scope GetCtlHandleFromID continued

;; The pointer to the window, or 0 for the first one.
Window = $52

.endscope

.scope GetCtlMoreFlags

;; The flags.
Result = $52

.endscope

.scope GetCtlParams

;; The high word.
Result2 = $52

.endscope

.scope GetCtlRefCon

;; The long word.
Result = $52

.endscope

.scope GetCtlTitle

;; The reference.
Result = $52

.endscope

.scope GetCtlValue

;; The value.
Result = $52

.endscope

.scope HiliteControl continued

;; The part.
Part = $52

.endscope

.scope MoveControl

;; The new top, then how far it moves.
LineChange = $52

.endscope

.scope NewControl2 continued

;; The kind of the reference.
Kind = $52

.endscope

.scope NewControl continued

;; The long word for the program.
Reference = $52

.endscope

.scope NotifyCtls continued

;; The long word for the message.
MessageArgument = $52

.endscope

.scope SendEventToCtl continued

;; The pointer to the window, or 0 for the first one.
Window = $52

.endscope

.scope SetCtlIcons

;; The font from before.
Result = $52

.endscope

.scope SetCtlMoreFlags

;; The flags.
NewFlags = $52

.endscope

.scope SetCtlParams

;; The low word for the procedure.
Parameter1 = $52

.endscope

.scope SetCtlRefCon

;; The long word to store.
NewLong = $52

.endscope

.scope SetCtlTitle

;; The reference to the title.
Title = $52

.endscope

.scope SetCtlValue continued

;; The value.
NewValue = $52

.endscope

.scope TellWindowState

;; The word for the definition procedures.
WindowState = $52

.endscope

.scope TestControl

;; The line.
Line = $52

.endscope

.scope TrackControl continued

;; The program's action procedure, 0 for none. With bit 31 set, the control's own is used.
ActionProcedure = $52

.endscope

.scope CallCtlDefProc continued

;; The control's handle.
MessageControl = $54

.endscope

.scope DragControl continued

;; The pointer to the rectangle that the mouse may leave the limits into.
SlopPointer = $54

.endscope

.scope FindControl continued

;; The column.
Column = $54

.endscope

.scope GetCtlParams continued

;; The low word.
Result1 = $54

.endscope

.scope MakeFromTemplate continued

;; The pointer to the window.
Owner = $54

.endscope

.scope MoveControl continued

;; The new left side, then how far it moves.
ColumnChange = $54

.endscope

.scope NewControl2 continued

;; The pointer to the window.
Owner = $54

.endscope

.scope SetCtlParams continued

;; The high word.
Parameter2 = $54

.endscope

.scope TestControl continued

;; The column.
Column = $54

.endscope

.scope FindControl continued

;; The pointer to where the control's handle goes.
HandlePointer = $56

.endscope

.scope GetCtlHandleFromID continued

;; The control's handle.
Result = $56

.endscope

.scope NewControl continued

;; Its definition procedure: an address, or one of the ROM's in the high byte.
Procedure = $56

.endscope

.scope NotifyCtls continued

;; The message.
Message = $56

.endscope

.scope SendEventToCtl continued

;; Not 0 for only the control that gets the keys.
TargetOnly = $56

.endscope

.scope TestControl continued

;; The part.
Result = $56

.endscope

.scope TrackControl continued

;; The line where the button went down, on the screen.
StartLine = $56

.endscope

.scope CallCtlDefProc continued

;; What it gives.
Result = $58

.endscope

.scope DragControl continued

;; The pointer to the rectangle with the limits.
LimitPointer = $58

.endscope

.scope NewControl2 continued

;; The control's handle.
Result = $58

.endscope

.scope NotifyCtls continued

;; The flags, as <GetCtlMoreFlags> gives them.
FlagMask = $58

.endscope

.scope SendEventToCtl continued

;; What the definition procedure gives.
Result = $58

.endscope

.scope TrackControl continued

;; Its column.
StartColumn = $58

.endscope

.scope FindControl continued

;; The part.
Result = $5A

.endscope

.scope NewControl continued

;; Its second parameter.
Parameter2 = $5A

.endscope

.scope TrackControl continued

;; The part.
Result = $5A

.endscope

.scope DragControl continued

;; The place where the button went down.
StartPlace = $5C

.endscope

.scope NewControl continued

;; Its first parameter.
Parameter1 = $5C

;; Its value.
NewValue = $5E

;; Its flags. The high byte is the highlighted part.
NewFlags = $60

;; The pointer to its title, or a scroll bar's two sizes.
Title = $62

;; The pointer to its rectangle.
NewRectangle = $66

;; The pointer to its window.
Owner = $6A

;; The control's handle.
Result = $6E

.endscope


;; The vector that goes to a function of a system tool set. A program calls it with the function's number in X, whose
;; low byte is the tool set's.
ToolDispatcher = $E10000

;; Where a function of a tool set ends: it moves the two return addresses over the parameters. X has the error or 0,
;; and Y the bytes of the parameters.
ToStrip = $E10184

;; A vector in RAM for three routines of the Control and Window Managers, so that a patch can take them. X has which:
;; 0 for the Control Manager's <SendMessage>, and 2 and 4 for two of the Window Manager's. The ROM has it go to a
;; table in bank $FE with where each goes on.
ToolPatchVector = $E101BC

;; The Window Manager's function that has the mouse drag a rectangle. The Control Manager has its number too.
DragRect = $FD0CF6

;; The functions of the tool set, for the Tool Locator: the count and the address before each.
ControlFunctions = $FD9020

;; CtlStartUp: makes the tool set's block, clears its direct page, and has the icons for the screen be used.
;;
;; For a tool set that is active already, the call doesn't come back, a bug of Apple's: it ends as a call that used
;; <BeginCall>, which it hasn't called there.
;; In: A = the low word of the pointer to the tool set's block, Y = its high word. Both are 0 if it hasn't started.
;; Out: A = the error or 0, carry = set for an error
CtlStartUp = $FD9100

;; CtlStatus: puts a number that isn't 0 in the caller's result for an active tool set. It goes on in <CtlBootInit>.
;; In: A = the low word of the pointer to the tool set's block, Y = its high word
CtlStatus = $FD9190

;; CtlBootInit: does nothing. The functions that the tool set doesn't have come here too.
;; Out: A = 0, carry = clear
CtlBootInit = $FD919B

;; CtlShutDown: does nothing. `WindShutDown` makes the call <CtlReset>, which frees the block.
;; Out: A = 0, carry = clear
CtlShutDown = $FD91A0

;; CtlReset: frees the tool set's block.
;; In: A = the low word of the pointer to the tool set's block, Y = its high word
;; Out: A = 0, carry = clear
CtlReset = $FD91A5

;; CtlVersion: puts the tool set's version in the caller's result.
;; Out: A = 0, carry = clear
CtlVersion = $FD91CC

;; CtlNewRes: takes the icons for the screen's new resolution.
;; Out: A = 0, carry = clear
CtlNewRes = $FD91D6

;; NewControl: makes a control, puts it first in its window's list, and has its definition procedure initialize it.
;; The caller's result is its handle, or 0.
;; Out: A = the error or 0, carry = set for an error
NewControl = $FD91E2

;; DisposeControl: takes a control out of its window's list and frees it.
;; Out: A = the error or 0, carry = set for an error
DisposeControl = $FD92CE

;; KillControls: frees all the controls of a window.
;;
;; For a tool set that isn't active, the error is 1.
;; In: A = the low word of the pointer to the tool set's block, Y = its high word
;; Out: A = the error or 0, carry = set for an error
KillControls = $FD92DC

;; Takes a control out of its window's list and frees it, unless its definition procedure doesn't allow it.
;; Out: Y = the error or 0, carry = set for an error
RemoveControl = $FD9307

;; SetCtlIcons: has another font be the one with the icons, and puts the handle of the one before in the caller's
;; result.
;; Out: A = 0, carry = clear
SetCtlIcons = $FD9366

;; SetCtlTitle: gives a control another title, or a scroll bar two other sizes, and draws it.
;; Out: A = 0, carry = clear
SetCtlTitle = $FD9381

;; GetCtlTitle: puts the reference to a control's title in the caller's result.
;; Out: A = 0, carry = clear
GetCtlTitle = $FD93A8

;; SetCtlValue: gives a control another value, and sends <MESSAGE_NEW_VALUE> to its definition procedure if the value
;; changes.
;; Out: A = 0, carry = clear
SetCtlValue = $FD93C3

;; GetCtlValue: puts a control's value in the caller's result.
;; Out: A = 0, carry = clear
GetCtlValue = $FD93F6

;; SetCtlParams: sends other parameters to a control's definition procedure. For a scroll bar they are the size of the
;; data and of the part that shows.
;; Out: A = 0, carry = clear
SetCtlParams = $FD940B

;; GetCtlParams: puts the two words of a control's data in the caller's result, the high one first.
;; Out: A = 0, carry = clear
GetCtlParams = $FD942F

;; GetCtlDPage: puts the tool set's direct page, which other tool sets use too, in the caller's result.
;; Out: A = 0, carry = clear
GetCtlDPage = $FD944A

;; SetCtlAction: gives a control another action procedure.
;; Out: A = 0, carry = clear
SetCtlAction = $FD945A

;; GetCtlAction: puts the address of a control's action procedure in the caller's result.
;; Out: A = 0, carry = clear
GetCtlAction = $FD9467

;; SetCtlRefCon: gives a control another long word for the program.
;; Out: A = 0, carry = clear
SetCtlRefCon = $FD9474

.scope SetCtlRefCon continued

;; Stores a long word at the place Y in the control's record. Other calls go on here.
StoreLong = $FD947F

.endscope


;; GetCtlRefCon: puts a control's long word for the program in the caller's result.
;; Out: A = 0, carry = clear
GetCtlRefCon = $FD948F

;; HiliteControl: highlights a part of a control, or no part for 0, or has the control be inactive for
;; <PART_INACTIVE>.
;; Out: A = 0, carry = clear
HiliteControl = $FD94AA

;; HideControl: erases a control and has it be not visible. The window's update draws what is behind it.
;; Out: A = 0, carry = clear
HideControl = $FD94E2

;; EraseControl: erases a control and has it be not visible. The window's update leaves its place alone.
;; Out: A = 0, carry = clear
EraseControl = $FD94EA

;; DrawOneCtl: draws a control.
;; Out: A = 0, carry = clear
DrawOneCtl = $FD955F

;; ShowControl: has a control be visible, and draws it.
;; Out: A = 0, carry = clear
ShowControl = $FD956C

;; DrawControls: draws all the controls of a window that is visible.
;; Out: A = 0, carry = clear
DrawControls = $FD95B5

;; InvalCtls: has the window's update draw the places of all controls of a visible window.
;; Out: A = 0, carry = clear
InvalCtls = $FD95E1

;; Function $36, which the guide doesn't have: sends <MESSAGE_WINDOW_STATE> to all extended controls of a visible
;; window. The window's update draws the places of the others.
;; Out: A = 0, carry = clear
TellWindowState = $FD9656

;; Stores the rectangle around the visible region of the control's port in the tool set's block, for <DrawControl>.
LoadVisibleBox = $FD96DF

;; Draws the control, if it is visible and its rectangle isn't outside the port's visible region.
DrawControl = $FD9722

;; Draws a part of the control, or all of it for 0.
;; In: Argument = the part
DrawPart = $FD9724

;; Stores in the tool set's block whether the control is inactive or highlighted, for its definition procedure, and
;; has the pen be as usual.
;; Out: Argument = the highlighted part in its low word, which stays as it was without one; the high word is $FFFF for
;;   an inactive control, whose low word is 0, and 0 for others
PrepareDrawing = $FD9795

;; Has the pen be 1 line high, and as wide as the screen needs.
SetPenWidth = $FD97E8

;; Draws a line to the place in Y and X. Nothing calls this.
DrawLineTo = $FD97F6

;; Moves the sides of the rectangle in by the number in A. Nothing calls this.
;; In: A = the lines and columns
ShrinkBox = $FD9800

;; GrowSize: puts the height and the width of a size box in the caller's result.
;; In: A = the low word of the pointer to the tool set's block, Y = its high word
;; Out: A = the error or 0, carry = set for an error
GrowSize = $FD981D

;; TrackControl: follows the mouse in a control until the button is up, highlights the part that it is in, and calls
;; the action procedure. A thumb is dragged. The caller's result is the part where the button went up, or 0.
;; Out: A = 0, carry = clear
TrackControl = $FD9851

;; Highlights the part where the button went down while the mouse is in it, and no part while it isn't.
HighlightTracked = $FD991B

;; Pushes the pointer to a place in the control's record, under the return address.
;; In: A = the place
PushRecordPlace = $FD9935

;; Calls the action procedure: the program's, the control's own, or the definition procedure with <MESSAGE_TRACK>.
CallAction = $FD9942

;; Asks which part of the control a place in the window is in.
;; In: A = the line, X = the column
;; Out: A = the part or 0, zero = set for 0
FindPart = $FD9994

;; Makes the call <HiliteControl> for the control.
;; In: A = the part
Highlight = $FD99C4

;; Looks whether the mouse's button is up.
;; Out: carry = clear once it is up, A = the line of the mouse in the window then, X = its column
CheckButtonUp = $FD99D3

;; Stores the mouse's place in the window in <MouseLine>.
LoadMousePlace = $FD9A06

;; Goes to an address, as a jsl to it does.
;; In: A = the low word of the address, X = its bits 8 to 23
CallAddress = $FD9A14

;; MoveControl: moves a control to another place in its window. A visible control is erased first, and drawn there.
;; Out: A = 0, carry = clear
MoveControl = $FD9A1A

;; FindControl: finds the control at a place on the screen, and puts the part in the caller's result. The control's
;; handle goes to the program's pointer.
;;
;; It looks from the last control of the window's list to the first. For a place in none of them, the first one's handle
;; goes to the pointer. For a window without controls, nothing does.
;; Out: A = 0, carry = clear
FindControl = $FD9A8C

;; Loads the control that is before this one in the window's list, or the last one for the handle 0.
;; Out: carry = set when there is none
LoadControlBefore = $FD9AD0

;; Turns a place on the screen to one in the port.
;; In: A = the line, X = the column
;; Out: A = the line, X = the column
LoadLocalPlace = $FD9AFE

;; TestControl: puts the part of a control that a place in the window is in, or 0, in the caller's result.
;; Out: A = 0, carry = clear
TestControl = $FD9B11

;; DragControl: has the user drag a control to another place, and moves it there.
;; Out: A = 0, carry = clear
DragControl = $FD9B28

;; Has the rectangle to drag be the one of the control, or of its thumb, unless the definition procedure stores one
;; itself.
;; In: Argument = 0 for the control, or another number for its thumb
LoadDraggedBox = $FD9B98

;; CallCtlDefProc: sends a message to a control's definition procedure, and puts what it gives in the caller's result.
;;
;; The handle comes from the stack in the direct page, which has the same place.
;; Out: A = 0, carry = clear
CallCtlDefProc = $FD9BD2

;; SetCtlParamPtr: keeps a pointer to the texts that go in static texts.
;; Out: A = 0, carry = clear
SetCtlParamPtr = $FD9BFF

;; GetCtlParamPtr: puts the pointer of <SetCtlParamPtr> in the caller's result.
;; Out: A = 0, carry = clear
GetCtlParamPtr = $FD9C15

;; Sends a message with a long word.
;; In: X = the message, A = the low word, Y = the high word
SendArgument = $FD9C2B

;; Sends a message to the control's definition procedure, through <ToolPatchVector>. The long word for it is in
;; <Argument>.
;; In: X = the message
;; Out: A = the low word of the result, X = its high word
SendMessage = $FD9C2F

;; Goes to one of the five old definition procedures of the ROM.
;; In: X = the message, A = the high word of the number: 2 for each kind, in the high byte
GoToRomDefinition = $FD9C6D

;; The old definition procedures, which <SendMessage> goes to with the message in A.
RomDefinitions = $FD9C77

;; Calls the definition procedure at the address in the control's record.
;; In: X = the message
CallProcedure = $FD9C81

;; Calls a definition procedure with the message, <Argument> and the control's handle, and loads the handle again
;; after that.
;; In: A = the two low bytes of the address, X = the two high ones, Y = the message
;; Out: A = the low word of the result, X = its high word
CallDefinition = $FD9C8C

;; Calls a definition procedure by its address.
;; In: A = the low word of the address, Y = its high word, X = the message
CallPointer = $FD9CA8

;; Calls a definition procedure by its number: one of the ROM's, or a resource.
;; In: A = the low word of the number, Y = its high word, X = the message
CallNumber = $FD9CB3

;; Where <CallNumber> goes on, by the kind: the old ones have an even number, and those for extended controls only an
;; odd one. The kinds 10 to 12 aren't the ROM's.
RomKinds = $FD9CCD

;; Calls a definition procedure that is a resource, and releases it after that.
CallResource = $FD9CE9

;; Goes to one of the old definition procedures.
CallOldKind = $FD9D15

;; Calls <StaticTextDefinition>.
CallStaticText = $FD9D1B

;; Calls <PictureControlDefinition>.
CallPicture = $FD9D23

;; Calls the List Manager's definition procedure.
CallList = $FD9D2F

;; Calls the Menu Manager's definition procedure.
CallPopUp = $FD9D3A

;; Calls TextEdit's definition procedure.
CallTextEdit = $FD9D45

;; Calls LineEdit's definition procedure.
CallLineEdit = $FD9D50

;; CMLoadResource: loads a resource, and puts its handle in the caller's result. If that fails, the system stops with
;; a message.
;; Out: A = 0, carry = clear
CMLoadResource = $FD9D66

;; CMReleaseResource: has the block of a resource be purged when there is no room. If that fails, the system stops
;; with a message.
;; Out: A = 0, carry = clear
CMReleaseResource = $FD9D85

;; Loads a resource.
;;
;; The caller pushes a long result, the type and the number, and the routine takes the last two away.
LoadResourceHandle = $FD9D9C

;; Loads a resource as <LoadResourceHandle> does, but gives the pointer to its block.
LoadResourcePointer = $FD9DBD

;; Stops the system with a message that has the type and the number of the resource, and the error.
;; In: A = the error
ResourceFailed = $FD9DE5

;; The message for a resource that can't be loaded, with its length before it.
FailureMessage = $FD9E3E

;; Makes the four hexadecimal digits of a word.
;; In: A = the word
;; Out: A = the first two digits, X = the last two
MakeDigits = $FD9E83

;; Releases a resource.
;;
;; The caller pushes the type and the number, and the routine takes them away.
ReleaseResource = $FD9E90

;; Copies the part of the port that drawing changes to the stack.
KeepDrawingState = $FD9EAF

;; Copies it back.
RestoreDrawingState = $FD9EC9

;; Loads the two pointers for the copy, and keeps the words that were there on the stack.
PrepareCopy = $FD9EE3

;; Loads the words again that <PrepareCopy> kept.
EndCopy = $FD9F0D

;; Has text be drawn in a color of the control's color table, with its background.
;; In: A = the place of the color in the table for a part that isn't highlighted
SetTextColors = $FD9F1C

;; Has all four digits of a word be the color in the lowest.
;; In: A = the color
;; Out: A = the word
SpreadColor = $FD9F58

;; Has a font be the one with the icons, and stores the sizes of its arrows.
;; In: A = the low word of its handle, X = its high word
SetIconFont = $FD9F69

;; Has the icons and the widths be those for the screen's resolution.
TakeScreen = $FD9F9C

;; Has the pointer to the tool set's block be its work area pointer.
;; In: A = the low word, Y = the high word
StoreBlockPointer = $FD9FE6

;; Makes a fixed block for the program's user ID. Nothing calls this.
;; In: A = the size
NewUserBlock = $FD9FF6

;; Makes a fixed block, in one bank.
;; In: A = the size, Y = the user ID
;; Out: A = the low word of the handle, X = its high word, carry = set for an error
NewFixedBlock = $FD9FFE

;; Begins a call: keeps the direct page and the port, makes room for the variables, and has the direct page be there.
;; For a tool set that isn't active, the system stops with a message.
;; In: A = the low word of the pointer to the tool set's block, Y = its high word
BeginCall = $FDA015

;; The message for a tool set that isn't active, with its length before it.
NotStartedMessage = $FDA048

;; Returns to a call that <BeginCall> has begun.
ReturnFromBegin = $FDA071

;; Ends a call without parameters.
;; In: Y = the error or 0
;; Out: A = the error or 0, carry = set for an error
EndPlainly = $FDA072

;; Ends a call with 4 bytes of parameters.
;; In: Y = the error or 0
;; Out: A = the error or 0, carry = set for an error
EndWithLong = $FDA077

;; Ends a call with 6 bytes of parameters.
;; In: Y = the error or 0
;; Out: A = the error or 0, carry = set for an error
EndWithThreeWords = $FDA07C

;; Ends a call with 8 bytes of parameters.
;; In: Y = the error or 0
;; Out: A = the error or 0, carry = set for an error
EndWithTwoLongs = $FDA081

;; Ends a call with 10 bytes of parameters.
;; In: Y = the error or 0
;; Out: A = the error or 0, carry = set for an error
EndWithFiveWords = $FDA086

;; Ends a call with 12 bytes of parameters.
;; In: Y = the error or 0
;; Out: A = the error or 0, carry = set for an error
EndWithThreeLongs = $FDA08B

;; Ends a call with 18 bytes of parameters.
;; In: Y = the error or 0
;; Out: A = the error or 0, carry = set for an error
EndWithNineWords = $FDA090

;; Ends a call with 26 bytes of parameters. Nothing uses this.
;; In: Y = the error or 0
;; Out: A = the error or 0, carry = set for an error
EndWithThirteenWords = $FDA095

;; Ends a call with 32 bytes of parameters.
;; In: Y = the error or 0
;; Out: A = the error or 0, carry = set for an error
EndWithEightLongs = $FDA09A

;; Ends a call that used <BeginCall>: puts the port and the direct page back, takes the variables and the parameters
;; away, and returns.
;; In: X = the bytes of the parameters, Y = the error or 0
;; Out: A = the error or 0, carry = set for an error
FinishCall = $FDA09F

;; Multiplies two numbers, and divides by a third.
;; In: X = a number, Y = the number to multiply it by, A = the one to divide by
;; Out: X = the result, rounded
ScaleValue = $FDA0CF

;; Has the pen's pattern be a color of the control's color table. Nothing calls this.
;; In: Y = the place of the color
SetPenColor = $FDA0FA

;; Pushes the pointer to the pattern of a color of the control's color table, under the return address.
;; In: Y = the place of the color
PushColorPattern = $FDA105

;; Pushes the pointer to the pattern of the outline that is dragged, under the return address.
PushDragPattern = $FDA113

;; Pushes the handle of the font of icons, under the return address.
PushIconFont = $FDA118

;; Pushes a long word of the tool set's block, under the return address.
;; In: Y = the place of its high word
PushGlobalLong = $FDA11B

;; Pushes the pointer to the rectangle around an icon, under the return address.
PushIconBox = $FDA126

;; Pushes a handle of the ROM's font of icons, under the return address.
PushRomIcons = $FDA12B

;; Pushes the pointer to the room for what <Apple2gsToolbox:GetFontInfo> stores, under the return address.
PushFontInfo = $FDA130

;; Pushes the pointer to the event record, under the return address.
PushEvent = $FDA135

;; Pushes the pointer to the mouse's place in it, under the return address.
PushEventPlace = $FDA13A

;; Pushes the pointer to the rectangle that is dragged, under the return address.
PushDraggedBox = $FDA13F

;; Pushes the pointer to the rectangle that a thumb can be dragged in, under the return address.
PushLimitBox = $FDA144

;; Pushes the pointer to the one that the mouse may leave it into, under the return address.
PushSlopBox = $FDA149

;; Pushes the pointer that a definition procedure gets for <MESSAGE_THUMB>, under the return address.
PushLimitBlock = $FDA14E

;; Pushes the pointer to a place in the tool set's block, under the return address.
;; In: A = the place
PushGlobalPlace = $FDA151

;; Pushes the direction to drag a thumb in, under the return address.
PushAxis = $FDA15F

;; Pushes the width of an upright line, under the return address.
PushPenWidth = $FDA164

;; Pushes a word of the tool set's block, under the return address.
;; In: Y = the place
PushGlobalWord = $FDA167

;; Pushes the pointer to <MouseLine>, under the return address.
PushMousePlace = $FDA16D

;; Pushes the pointer to <BoxTop>, under the return address.
PushBox = $FDA172

;; Pushes the pointer to a place in the direct page, under the return address.
;; In: A = the place
PushPagePlace = $FDA175

;; Loads the pointer to the record of the window that the call is for, and its first control.
;; Out: carry = set without a window or a control, Y = 0
LoadWindow = $FDA182

;; Loads the first control of the window.
;; Out: carry = set without one, Y = 0
LoadFirstControl = $FDA193

;; Loads the control that the call is for.
;; Out: carry = set without one, Y = 0
LoadSubject = $FDA19F

;; Loads the pointer to the record of the control's window.
;; Out: A = its low word, X = its high word
LoadOwner = $FDA1B4

;; Loads the pointer to the record of a window.
;; In: A = the low word of the pointer to the window's port, X = its high word
;; Out: A = the low word of the pointer to the record, X = its high word
SetWindowRecord = $FDA1C1

;; Has the port of the control's window be the port, and loads the pointer to the control's record.
SetOwnerPort = $FDA1CD

;; Loads the pointer to the control's record, which may have moved.
;; Out: A = its low word, X = its high word
LoadControl = $FDA1E2

;; Pushes the pointer to the control's title, under the return address. A title of an extended control can be a handle
;; or a resource.
PushTitle = $FDA1EF

;; Out: A = the flags that only extended controls have
LoadMoreFlags = $FDA232

;; Loads the reference to the color table from the template of a button, a check box or a radio button.
;; Out: A = its low word, X = its high word
LoadTemplateColors = $FDA238

;; Loads the long word of the control that its kind defines, such as the reference to its title.
;; Out: A = its low word, X = its high word
LoadData = $FDA252

;; Finds the pattern for a color, or makes it. The patterns for the colors 0 and 15 are ready.
;; In: Y = the color in bits 4 to 7. With a high byte that isn't 0, the pattern has dots of that color and of the one
;;   in bits 0 to 3.
;; Out: Y = the low word of the pointer to the pattern, X = its high word
MakePattern = $FDA25D

;; Stores a word of the pattern, and goes on with the one before it.
StoreOddWord = $FDA2FA

;; Does the same with the other word.
StoreEvenWord = $FDA2FE

;; Does the same as <SpreadColor>.
;; In: A = the color
;; Out: A = the word
RepeatColor = $FDA305

;; Draws the rectangle in <BoxTop> with a frame.
;; In: A = the color of the frame in bits 4 to 7, Y = that of the inside
DrawColoredBox = $FDA316

;; Pushes a word with a color in all four digits, under the return address.
;; In: A = the color in bits 4 to 7
PushWordOfColor = $FDA36B

;; Loads the window's next control.
;; Out: zero = set when there is none
LoadNextControl = $FDA37C

;; Stores the height and the width of an icon in the tool set's block.
;; In: X = its character
MeasureIcon = $FDA393

;; Does so for the character in <Work>.
MeasureWorkIcon = $FDA395

;; Calls a routine with the font of icons as the port's, and puts the font, its flags and the style back.
;; In: A = the address of the routine
UseIconFont = $FDA398

;; Stores the rectangle around the character in <Work>, with its height and its width in place of the bottom and the
;; right side.
StoreIconSize = $FDA3FF

;; Loads the control's rectangle.
LoadBox = $FDA42C

;; Loads a rectangle of the control's record.
;; In: Y = the place of its last word
LoadBoxFrom = $FDA42F

;; The places in the tool set's block of the sizes of the arrows, by the arrow's character from <ICON_UP> on.
ArrowPlaces = $FDA43D

;; The mask of the pen that leaves out every other pixel, for an inactive control.
DimMask = $FDA445

;; The mask of the pen that draws all pixels.
WholeMask = $FDA44D

;; The pattern for the color 0.
BlackPattern = $FDA455

;; The pattern for the color 15.
WhitePattern = $FDA475

;; The colors of a button: the outline, the inside of one that isn't highlighted and of one that is, and the text of
;; both.
ButtonColors = $FDA495

;; The colors of a check box or a radio button: a word that isn't used, the icon that isn't highlighted and the one
;; that is, and the title.
BoxColors = $FDA49F

;; The colors of a scroll bar: the outlines, the arrows that aren't highlighted and the one that is, the boxes around
;; them, the thumb, a word that isn't used, the part between the arrows, which has dots, and an inactive scroll bar.
ScrollBarColors = $FDA4A7

;; The colors of a size box: the outline, and the box that isn't highlighted and the one that is.
SizeBoxColors = $FDA4B7

;; The font of icons for a screen of 320 columns, from the character <ICON_CHECK_BOX> to <ICON_SIZE_BOX>, as QuickDraw
;; II has its fonts: a header, the image of nine lines, and the tables of the places and of the offsets and widths.
NarrowIcons = $FDA4BD

;; The font of icons for a screen of 640 columns, from the character <ICON_CHECK_BOX> to <ICON_SIZE_BOX>, as QuickDraw
;; II has its fonts: a header, the image of nine lines, and the tables of the places and of the offsets and widths.
WideIcons = $FDA607

;; Handles a message to a button.
;;
;; The routines of the messages get a number for the kind in X: $FFFF for a button, and the character of the empty
;; icon for the other two.
;; In: A = the message
;; Out: A = the low word of the result, X = its high word
ButtonDefinition = $FDA805

;; The routines of a button's messages, as places to return to.
ButtonMessages = $FDA815

;; Gives 0 for a message that a control doesn't handle.
IgnoreMessage = $FDA83D

;; The message for an event: a key of an extended button flashes it, and the control takes the event.
;; Out: A = $FFFF for an event that it takes and 0 for others, X = the same
PressByKey = $FDA842

;; The parts of a button, a check box and a radio button.
ButtonParts = $FDA8BA

;; The message for a control that goes away: releases its title and its color table if they are resources.
DisposeButton = $FDA8C0

;; The message for the size of the control's record. A control that isn't extended has no template.
ButtonRecordSize = $FDA8FF

;; The message for a new button, check box or radio button: takes what is in its template, finds the size of a
;; rectangle whose bottom is 0, and has the standard colors if there are none.
;; In: X = the number of the kind
InitializeButton = $FDA913

;; Out: A = the part of a button
TestButton = $FDAA31

;; The message to draw a button: a rectangle with round or square corners, with a bold outline or a shadow, and its
;; title.
DrawButton = $FDAA35

;; Makes the control's rectangle larger by a button's bold outline.
WidenBox = $FDAB4F

;; The message for a change of the window's state: has the window's update draw the control.
InvalidateControl = $FDAB66

;; Handles a message to a check box.
;; In: A = the message
;; Out: A = the low word of the result, X = its high word
CheckBoxDefinition = $FDAB7D

;; The routines of a check box's messages, as places to return to.
CheckBoxMessages = $FDAB90

;; Out: A = the part of a check box
TestCheckBox = $FDABB8

;; The message to draw a check box.
DrawCheckBox = $FDABBC

;; Draws a check box or a radio button: the icon, and the title for a message to draw all of it.
;; In: X = the character of the empty icon
DrawIconAndTitle = $FDABBF

;; Draws the control's title, in the middle of the rectangle's height. An inactive control is dimmed.
;; In: X = the title's column
DrawTitle = $FDABE9

;; Draws an icon, or the next character for a highlighted part.
;; In: X = the character
DrawStateIcon = $FDACBB

;; Draws an icon at the left side of the rectangle, in the middle of its height.
;; In: A = its character
DrawIcon = $FDACC8

;; Draws the icon in <Work>, once <UseIconFont> has the font be the port's.
DrawWorkIcon = $FDAD0E

;; Moves the pen.
;; In: X = the column, Y = the line
MovePenTo = $FDAD18

;; Handles a message to a radio button.
;; In: A = the message
;; Out: A = the low word of the result, X = its high word
RadioDefinition = $FDAD22

;; The routines of a radio button's messages, as places to return to.
RadioMessages = $FDAD35

;; Out: A = the part of a radio button
TestRadio = $FDAD5D

;; The message to draw a radio button.
DrawRadio = $FDAD61

;; The message for a new value: draws the radio button. One that is on now has the other one of its family that is on
;; be off.
NewRadioValue = $FDAD67

;; Finds a radio button of the family that is on, from this control on.
;; Out: zero = set when there is none
FindRadio = $FDADCE

;; Handles a message to a size box.
;; In: A = the message
;; Out: A = the low word of the result, X = its high word
SizeBoxDefinition = $FDADFD

;; The routines of a size box's messages.
SizeBoxMessages = $FDAE0A

;; The message to draw a size box: a frame, and the icon unless the control is inactive.
DrawSizeBox = $FDAE32

;; Out: A = the part of a size box, which can be dragged if it changes the window's size itself
TestSizeBox = $FDAE69

;; The message to drag: has the user choose the window's size, and sets it. The program's origin of the port is kept.
DragSizeBox = $FDAE7B

;; Pushes the pointer to the control's window, under the return address.
PushOwner = $FDAEE1

;; The message for a new size box: takes the color table from its template, or has the standard colors.
InitializeSizeBox = $FDAEEF

;; Handles a message to a scroll bar.
;; In: A = the message
;; Out: A = the low word of the result, X = its high word
ScrollBarDefinition = $FDAF2C

;; The routines of a scroll bar's messages.
ScrollBarMessages = $FDAF39

;; The message for the size of the control's record. A control that isn't extended has no template.
ScrollBarRecordSize = $FDAF61

;; The message for a new scroll bar: takes what is in its template, and finds the rectangles of its parts.
;;
;; Where the bottom or the right side of the control's rectangle is 0, the scroll bar gets the height or the width of
;; its arrows.
InitializeScrollBar = $FDAF73

;; Stores the rectangle in <BoxTop> in the control's record.
;; In: Y = the place for its last word
StoreBox = $FDB0A5

;; Finds the part that the mouse is in. A scroll bar whose data all shows has none.
;; Out: A = the part or 0
TestScrollBar = $FDB0B1

;; Is the mouse in a rectangle of the control's record?
;; In: Y = the rectangle's place
;; Out: A = not 0 if it is
TestPlace = $FDB11A

;; The message to draw a scroll bar, or the part in <Argument>.
DrawScrollBar = $FDB131

;; The routines that draw the parts of a scroll bar: all of it, the thumb, and from the fifth on the arrows and the
;; parts beside the thumb. Between those are three that aren't used.
ScrollBarParts = $FDB141

;; Draws all of a scroll bar. An inactive one is only a rectangle.
DrawWholeScrollBar = $FDB153

;; Draws the part between the arrows, with the thumb. Without a thumb it has the thumb's color, and the control counts
;; as inactive.
DrawMiddle = $FDB19D

;; Draws the up arrow, or the left one of a horizontal scroll bar.
DrawFirstArrow = $FDB1C2

;; Draws the up arrow.
DrawUpArrow = $FDB1CF

;; Draws the down arrow, or the right one of a horizontal scroll bar.
DrawSecondArrow = $FDB1D8

;; Draws the down arrow.
DrawDownArrow = $FDB1E5

;; Draws the left arrow.
DrawLeftArrow = $FDB1EE

;; Draws the right arrow.
DrawRightArrow = $FDB1F7

;; Draws the part between the arrows: a frame, and the inside.
;; In: Y = the place in the color table of the color for the inside
DrawPage = $FDB200

;; Draws the thumb.
DrawThumb = $FDB248

;; Draws the box around the up arrow.
DrawUpBox = $FDB262

;; Draws the box around the down arrow.
DrawDownBox = $FDB272

;; Draws the box around the left arrow.
DrawLeftBox = $FDB282

;; Draws the box around the right arrow.
DrawRightBox = $FDB292

;; Draws an arrow in the middle of the box in <BoxTop>, if there is room for it.
;; In: X = its character
DrawArrow = $FDB2BB

;; Moves the left side of the box in <BoxTop>, for the icon to be in its middle.
;; Out: carry = set if there is room for it
CenterIcon = $FDB2E0

;; The message for new parameters: stores the two sizes, and draws the scroll bar if one of them is another. It isn't
;; drawn if it had no thumb and still has none.
NewScrollBarSizes = $FDB2F5

;; The message for a new value: moves the thumb, and fills the part of its old place that it leaves.
NewScrollBarValue = $FDB360

;; Finds the thumb's rectangle from the sizes and the value. The rectangle that it had is in
;; <NewScrollBarValue::OldStart> after that.
PlaceThumb = $FDB3E1

;; The message for a control that has moved: moves the rectangles of the thumb and of the part between the arrows with
;; it.
MoveScrollBar = $FDB48D

;; Stores the limits for dragging the thumb of a scroll bar, for a definition procedure that doesn't do so itself.
;;
;; The mouse may leave a vertical scroll bar by 25 columns to the sides and by 50 lines above and below, and a
;; horizontal one by 80 columns and 16 lines. On a screen of 640 columns, it is twice as many columns.
SetThumbLimits = $FDB4A5

;; Has the value be the one for the place that the user has dragged the thumb to.
ThumbDragged = $FDB544

;; Is the scroll bar one with a thumb? It isn't if all of the data shows, or if the control is invisible or inactive.
;; Out: carry = clear if it is
NeedsThumb = $FDB5B6

;; Returns to the caller's caller for an invisible control.
;; Out: A = 0 for an invisible control, X = 0 for one
ReturnIfInvisible = $FDB5D8

;; Loads the pointer to the control's color table, from a pointer, a handle or a resource.
LoadColors = $FDB5E8

;; NewControl2: makes controls from one template, or from a list of them. The caller's result is the handle of the
;; control for a single template, and otherwise 0.
;;
;; The kinds of references are, from 0 on: a pointer, a handle or a resource with one template, a pointer to a list of
;; pointers, of handles or of resources, a handle of a list of each of those, and a resource with a list of resources.
;; Out: A = the error or 0, carry = set for an error
NewControl2 = $FDB62B

;; Where <NewControl2> goes on, by the kind of the reference.
TemplateKinds = $FDB780

;; Where it goes once the pointer is there.
TemplateLists = $FDB794

;; Takes the next reference of the list. A 0 ends it.
;; In: Y = its place in the list
;; Out: carry = set at the end of the list, Y = the place of the one after it
NextTemplate = $FDB7A8

;; Locks the block of a template, and loads the pointer to it.
LockTemplate = $FDB7BC

;; Makes a control from its template, puts it first in its window's list, and has its definition procedure initialize
;; it. The error goes to the tool set's block.
MakeFromTemplate = $FDB7D2

;; FindTargetCtl: puts the handle of the control of the first window that gets the keys in the caller's result, or 0.
;; Out: A = the error or 0, carry = set for an error
FindTargetCtl = $FDB8F4

;; MakeNextCtlTarget: has the next control that can get the keys do so. The caller's result is its handle, or 0.
;; Out: A = the error or 0, carry = set for an error
MakeNextCtlTarget = $FDB90B

;; Tells a control that it gets the keys now, and the one before that it doesn't any more.
;;
;; The caller pushes the handle of the one before, or 0, and takes it away itself. The handle of the new one is in
;; <ControlHandle>.
ChangeTarget = $FDB977

;; Sends a control <MESSAGE_CHANGE_TARGET>, with <ControlHandle> as it was after that.
;; In: A = the low word of its handle, X = its high word
TellTarget = $FDB99A

;; MakeThisCtlTarget: has a control get the keys.
;; Out: A = the error or 0, carry = set for an error
MakeThisCtlTarget = $FDB9B3

;; SendEventToCtl: offers an event to the control that gets the keys, or to all controls of the window that want
;; events. The one that takes it goes in the task record, and what its definition procedure gives in the caller's
;; result.
;; Out: A = the error or 0, carry = set for an error
SendEventToCtl = $FDBA2C

;; Offers the event to a control.
;; Out: A = not 0 if it takes it
OfferEvent = $FDBA9A

;; GetCtlHandleFromID: finds the control with a number.
;; Out: A = the error or 0, carry = set for an error
GetCtlHandleFromID = $FDBAA7

;; SetCtlID: stores a control's number.
;;
;; <SetCtlRefCon::StoreLong> stores it.
;; Out: A = the error or 0, carry = set for an error
SetCtlID = $FDBAE5

;; GetCtlID: puts a control's number in the caller's result.
;; Out: A = the error or 0, carry = set for an error
GetCtlID = $FDBB01

;; GetCtlMoreFlags: puts the flags that only extended controls have in the caller's result.
;; Out: A = the error or 0, carry = set for an error
GetCtlMoreFlags = $FDBB17

;; SetCtlMoreFlags: stores the flags that only extended controls have.
;; Out: A = the error or 0, carry = set for an error
SetCtlMoreFlags = $FDBB34

;; NotifyCtls: sends a message to all extended controls of a window that have one of some flags. An error isn't given.
;; Out: A = 0, carry = clear
NotifyCtls = $FDBB51

;; Is the control an extended one?
;; Out: carry = clear if it is, Y = 0 or the error
TestExtended = $FDBB89

;; Loads the window's first extended control.
;; Out: carry = set without one, Y = 0 or the error
LoadFirstExtended = $FDBB9C

;; Loads the next one.
;; Out: carry = set without one, Y = 0 or the error
LoadNextExtended = $FDBBA6

;; Loads the pointer to the record of a window, or of the first one.
;; In: A = the low word of the pointer to the window or 0, X = its high word
;; Out: carry = set if there is no window, Y = the error then
LoadGivenWindow = $FDBBBE

;; Loads the pointer to the record of the first window.
;; Out: carry = set if there is no window, Y = the error then
LoadFrontWindow = $FDBBC4

;; Loads the control of the first window that gets the keys.
;; Out: carry = set without one, Y = 0 or the error
FindFrontTarget = $FDBBDE

;; Loads the control of the window that gets the keys.
;; Out: carry = set without one, Y = 0 or the error
FindTarget = $FDBBE3

;; Handles a message to a static text. The caller pushes room for a long result, the message, a long word and the
;; control's handle, and the routine takes the last three away.
;;
;; The control's block is locked during the call, but not for the size of the record, for which there is no control.
;; Out: carry = clear
StaticTextDefinition = $FDBC03

;; The routines of a static text's messages.
StaticTextMessages = $FDBC5C

;; The message for the size of the control's record.
;; Out: A = the size, X = 0
StaticTextRecordSize = $FDBC84

;; Gives 0 for a message that the control doesn't handle.
;; Out: A = 0, X = 0
IgnoreTextMessage = $FDBC8B

;; The message for a control that goes away: releases its text if it is a resource.
DisposeStaticText = $FDBC90

;; The message for a new static text: takes the reference to the text from the template.
;;
;; The length of a text whose reference is a pointer goes where other controls have their value. The justification
;; isn't taken, a bug of Apple's: the routine compares 0 with 9, not the template's number of parameters. So it stays
;; 0, and the text is drawn from the left.
InitializeStaticText = $FDBCA8

;; The message to test a place: all of an active control is one part.
;; Out: A = 1, or 0 for an inactive control, X = 0
TestStaticText = $FDBCEC

;; The message to draw a static text, unless it is for one part only. With <TEXT_SUBSTITUTE>, the texts of
;; <SetCtlParamPtr> take the place of the marks in it first.
DrawStaticText = $FDBD07

;; Makes a pointer from the reference to a text. The block of a handle or a resource is locked, and its size stored as
;; the text's length.
;;
;; The caller pushes a long result, the kind and the reference, and the routine takes the last two away. While the
;; direct page is on the stack, the variables have the same places there.
MakeTextPointer = $FDBDF9

;; Loads the resource with a text.
;; In: A = the low word of its number, X = its high word
;; Out: A = the low word of the handle, X = its high word
LoadText = $FDBE4F

;; Out: A = the low word of the control's reference to its text, X = its high word
LoadTextReference = $FDBE5C

;; Out: A = the kind of that reference
LoadReferenceKind = $FDBE67

;; Handles a message to a picture. The caller pushes room for a long result, the message, a long word and the
;; control's handle, and the routine takes the last three away.
;; Out: carry = clear
PictureControlDefinition = $FDBE70

;; The routines of a picture's messages.
PictureMessages = $FDBEAE

;; The message for the size of the control's record.
;; Out: A = the size, X = 0
PictureRecordSize = $FDBED6

;; Gives 0 for a message that the control doesn't handle.
;; Out: A = 0, X = 0
IgnorePictureMessage = $FDBEDD

;; The message for a new picture: takes its reference from the template. If the bottom of the control's rectangle is
;; 0, the control gets the size of the picture.
InitializePicture = $FDBEE2

;; The message to test a place: a picture has no parts.
;; Out: A = 0, X = 0
TestPicture = $FDBF48

;; The message to draw a picture.
DrawPictureControl = $FDBF4F

;; Pushes the reference to the picture, under the return address.
PushPictureReference = $FDBF71

;; Makes a handle from the reference to a picture. One that isn't a handle counts as a resource.
;;
;; The caller pushes a long result and the reference, and the routine takes the reference away.
MakePictureHandle = $FDBF7F

