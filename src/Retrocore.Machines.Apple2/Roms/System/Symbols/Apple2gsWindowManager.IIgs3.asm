; rom: $0000-$5549 sha256=53be4f52a5d35f7f2078099405340db7d4e534ff96139e4ac2eddbfd12d0445c
; bank: $FD
; a16: $01B1-$5540
; i16: $0199-$553B
; data: $0000-$018B
; data: $03F9-$0400
; data: $0770-$0773
; data: $07D3-$07D6
; data: $0941-$0952
; data: $227C-$235B
; data: $24A0-$24AB
; data: $28AD-$28BE
; data: $32C0-$385D
; data: $3A9F-$3ADB
; data: $3B02-$3B1B
; data: $3E16-$3E2F
; data: $40C2-$40C5
; data: $40F6-$42F5
; data: $436D-$4382
; data: $438A-$4391
; data: $445A-$4463
; data: $4890-$48D3
; data: $4C31-$4C3A
; data: $4D41-$4D48
; data: $4EF1-$4F02
; data: $512E-$513D
; data: $522C-$5241
;; The names of the Apple IIgs's WindowManager, ROM 03, $0000-$5549
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu W65C816

;; Sets the bits that the origin's column can have.
FRAME_CALL_SET_ORIGIN_MASK = 0

;; The title bar.
FRAME_KIND_TITLE = 0

;; The character of the close box in the font of icons.
ICON_CLOSE = 0

;; Draws the frame, or a part of it.
WINDOW_MESSAGE_DRAW = 0

;; Sets the greatest size of the content.
FRAME_CALL_SET_GROW_LIMITS = 1

;; A flag for <ReorderWindow> to have the first visible window be the active one.
ORDER_ACTIVATE = 1

;; Sets how far an arrow scrolls.
FRAME_CALL_SET_SCROLL = 2

;; The one of the zoom box.
ICON_ZOOM = 2

;; A part that the standard definition procedure doesn't draw.
DRAW_OTHER = 3

;; Sets how far a page scrolls.
FRAME_CALL_SET_PAGE = 3

;; Sets the long word for the information bar's routine.
FRAME_CALL_SET_INFO_REFERENCE = 4

;; Sets that routine.
FRAME_CALL_SET_INFO_DRAW = 5

;; The kind of the event for a window to be drawn.
EVENT_UPDATE = 6

;; Sets the content's origin.
FRAME_CALL_SET_ORIGIN = 6

;; Sets the size of the data.
FRAME_CALL_SET_DATA_SIZE = 7

;; The kind of the event for a window that has become active, or no longer is.
EVENT_ACTIVATE = 8

;; Sets the rectangle for the zoom box.
FRAME_CALL_SET_ZOOM = 8

;; The controls are active also while the window isn't: fCtlTie.
FRAME_CONTROLS_INDEPENDENT = 8

;; Sets the title.
FRAME_CALL_SET_TITLE = 9

;; Sets the color table.
FRAME_CALL_SET_COLORS = 10

;; A call for the window's values. The argument is the pointer to its parameters.
WINDOW_MESSAGE_CALL = 10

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

;; The place of what <TaskMaster> found: a window, or a menu and its item.
TASK_DATA = 16

;; The menu bar.
FOUND_MENU_BAR = 17

;; Gives that routine.
FRAME_CALL_GET_INFO_DRAW = 17

;; Gives the content's origin.
FRAME_CALL_GET_ORIGIN = 18

;; A window's content.
FOUND_CONTENT = 19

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

;; It is visible.
FRAME_VISIBLE = 32

;; A control took the event.
FOUND_CONTROL = 33

;; Does what <TaskMaster> does for a click in the window.
FRAME_CALL_TASK = 33

;; The limits are for the mouse, not for the rectangle. The *Toolbox Reference* doesn't have this one.
DRAG_LIMITS_FROM_START = 64

;; A click that makes the window active goes on to its content.
FRAME_QUICK_CONTENT = 64

;; The place in a template of <NewWindow2> of the kinds of its references.
PARAMETERS_REFERENCE_KINDS = 78

;; The kind in the high byte for the pointer to a pattern.
DESKTOP_KIND_PATTERN = 128

;; The program's routine is called also while the mouse doesn't move, with one word more. It doesn't have this one
;; either.
DRAG_CALL_ALWAYS = 128

;; The place of the bits of the window's frame.
WINDOW_FRAME = 210

;; The size of the data is no limit for the window's size.
FRAME_FLEXIBLE = 512

;; The number of the Toolbox's call NewHandle.
TOOL_NEW_HANDLE = 2306

;; The number of the Toolbox's call SpecialRect.
TOOL_SPECIAL_RECT = 3090

;; The number of the Toolbox's call `SetWAP`.
TOOL_SET_WAP = 3329

;; The number of the Toolbox's call DisposeHandle.
TOOL_DISPOSE_HANDLE = 4098

;; The number of the Toolbox's call MessageCenter.
TOOL_MESSAGE_CENTER = 5377

;; It draws a window's controls anew when the window gets active or no longer is: tmCRedraw.
TASK_REDRAW = 8192

;; The number of the Toolbox's call `NewControl2`.
TOOL_NEW_CONTROL2 = 12560

;; The desktop is drawn in the color in the low word of <DesktopPattern>: the kind $40.
DESKTOP_COLOR = 16384

;; The attribute of a block that can't be moved.
ATTRIBUTE_LOCKED = 32768

;; It leaves clicks in the information bar of an inactive window to the program: tmInfo.
TASK_INFO = 32768

;; The bit in a window's record, and in what <FindWindow> gives, for a window that isn't the program's: a desk
;; accessory's.
WINDOW_SYSTEM = 32768

;; That of a window's template: rWindParam1.
RESOURCE_WINDOW = 32782

;; The bank that the code runs in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = 16580608

.scope AlertWindow

;; The reference to the alert's string, as the caller has it: its low word.
ReferenceLow = $01

.endscope

.scope CompileText

;; The place of the next character in the text.
ReadPlace = $01

.endscope

.scope CopyPart

;; The most characters that there is room for.
MostCharacters = $01

.endscope

.scope DragRect

;; The columns that the rectangle can move by.
Grid = $01

.endscope

.scope DrawFilledBox

;; The filling's color.
Filling = $01

.endscope

.scope FindChange

;; The change in columns, on the grid.
Rounded = $01

.endscope

.scope FindVisibleRegions

;; The low word of the pointer to the window to end at.
EndLow = $01

.endscope

.scope LoadPattern

;; The dots of one line.
EvenLine = $01

;; The pointer to the tool set's own block.
Globals = $01

.endscope

.scope MovePort

;; The change in lines.
Lines = $01

.endscope

.scope NewWindow2

;; A reference: its low word.
ReferenceLow = $01

.endscope

.scope OrderNumbers

;; The other number.
Other = $01

.endscope

.scope PeekMouse

;; An event record: the kind.
EventKind = $01

.endscope

.scope PushColor

;; The dots that are ready.
Dots = $01

.endscope

.scope ReorderWindow

;; The pointer to the record of the next window until now: its low word.
NextLow = $01

.endscope

.scope RepeatColor

;; The dots that are ready.
Dots = $01

.endscope

.scope RepeatTitleColor

;; The dots that are ready.
Dots = $01

.endscope

.scope ScrollBarTo

;; The bar's new value.
NewValue = $01

.endscope

.scope SetContentOrigin2

;; The caller's direct page.
ProgramPage = $01

.endscope

.scope TaskMaster

;; The tool set's direct page.
ToolPage = $01

.endscope

.scope TaskMasterKey

;; <TaskMaster>'s variables.
CallerPage = $01

.endscope

.scope TitleBarDefinition

;; The pointer to the window's record.
WindowOfBar = $01

.endscope

.scope WaitForMouse

;; An event record: the kind.
EventKind = $01

.endscope

.scope WindowDefinition

;; The pointer to the window's color table.
Colors = $01

.endscope

.scope AlertWindow continued

;; Its high word.
ReferenceHigh = $03

.endscope

.scope AnswerSize

;; The pointer to the record.
RecordOnStack = $03

.endscope

.scope ChangeCheck

;; The control's handle.
ControlHandle = $03

.endscope

.scope CompileText continued

;; That in the copy.
WritePlace = $03

.endscope

.scope CountClick

;; The pointer to the task record.
Task = $03

.endscope

.scope DragRect continued

;; Half of them.
HalfGrid = $03

.endscope

.scope DrawFilledBox continued

;; The color of the frame.
FrameColor = $03

.endscope

.scope ErrorWindow

;; The four digits of the error's number, with a 0 after them.
ErrorDigits = $03

.endscope

.scope FindVisibleRegions continued

;; Its high word.
EndHigh = $03

.endscope

.scope LoadPattern continued

;; Those of the other.
OddLine = $03

.endscope

.scope MovePort continued

;; That in columns.
Columns = $03

.endscope

.scope NewWindow2 continued

;; Its high word.
ReferenceHigh = $03

.endscope

.scope ReorderWindow continued

;; Its high word.
NextHigh = $03

.endscope

.scope ShortenTitle

;; The place of the next character.
CharacterPlace = $03

.endscope

.scope StorePatternWord

;; Those of the other.
EvenLineBelow = $03

.endscope

.scope TaskMaster continued

;; What was found, as <FOUND_CONTENT>, for when the result is 0.
FoundPart = $03

.endscope

.scope TaskMasterKey continued

;; The return addresses, which move over the parameters.
ReturnLow = $03

.endscope

.scope DrawGrowOutline

;; The change in lines.
LineOnStack = $04

.endscope

.scope ScrollAction

;; The control's handle: its low word.
HandleLow = $04

.endscope

.scope CompileText continued

;; The size of the copy's block.
CopySize = $05

.endscope

.scope DragRect continued

;; The bits of a change that is on the grid.
GridMask = $05

.endscope

.scope DrawAlert

;; The handle of the text.
CompiledText = $05

.endscope

.scope DrawFilledBox continued

;; The filling's color, below the pointer to the rectangle.
FillingBelow = $05

.endscope

.scope NewWindow2 continued

;; A handle.
Block = $05

.endscope

.scope ReorderWindow continued

;; The window to put it behind: the low word.
BehindLow = $05

.endscope

.scope ShortenTitle continued

;; A width, and before that the two characters at the end.
CharacterWidth = $05

.endscope

.scope StorePatternWord continued

;; The dots of the one line, below the return address.
OddLineBelow = $05

.endscope

.scope TaskMaster continued

;; The task mask: its low word.
MaskLow = $05

.endscope

.scope TaskMasterKey continued

;; The next word of them.
ReturnMiddle = $05

.endscope

.scope TitleBarDefinition continued

;; The pointer to the tool set's own block.
Globals = $05

.endscope

.scope WindowDefinition continued

;; A rectangle: its top.
WholeTop = $05

.endscope

.scope DrawGrowOutline continued

;; That in columns.
ColumnOnStack = $06

;; The change in lines, below the direct page.
LineChange = $06

.endscope

.scope ScrollAction continued

;; Its high word.
HandleHigh = $06

.endscope

.scope ChangeCheck continued

;; The pointer to its record.
ControlPointer = $07

.endscope

.scope CompileText continued

;; The pointer to it.
CopyPointer = $07

.endscope

.scope DragRect continued

;; The least change in lines.
LeastLines = $07

.endscope

.scope DragWindow

;; Each half of the pointer to the window, as it is pushed.
WindowPart = $07

.endscope

.scope DrawFilledBox continued

;; The frame's color below that, and later the filling's below two parameters.
FrameBelow = $07

.endscope

.scope ErrorWindow continued

;; The 0.
ErrorEnd = $07

.endscope

.scope GDRPrivate

;; The low word of the address.
ResultLow = $07

.endscope

.scope ReorderWindow continued

;; The high word.
BehindHigh = $07

.endscope

.scope ShortenTitle continued

;; The pointer to the new title.
ShortTitle = $07

.endscope

.scope TaskMaster continued

;; Its high word.
MaskHigh = $07

.endscope

.scope TaskMasterContent

;; Their first word.
ReturnLow = $07

.endscope

.scope TaskMasterKey continued

;; Their last word.
ReturnHigh = $07

.endscope

.scope WindStatus

;; The caller's result.
Result = $07

.endscope

.scope WindVersion

;; The caller's result.
Result = $07

.endscope

.scope WindowDefinition continued

;; Its left side.
WholeLeft = $07

.endscope

.scope DrawGrowOutline continued

;; That in columns.
ColumnChange = $08

.endscope

.scope LoadActionBar

;; The control's handle, below a value and the return address: its low word.
HandleLowBelow = $08

.endscope

.scope ScrollAction continued

;; The part. Bit 7 is set for the thumb.
Part = $08

.endscope

.scope ScrollBarTo continued

;; Each half of the control's handle, as it is pushed.
HandlePart = $08

.endscope

.scope AlertWindow continued

;; The rectangle of the alert, and later that of a button: its top.
AlertTop = $09

.endscope

.scope CheckUpdate

;; The pointer to the event record.
EventPointer = $09

.endscope

.scope DesktopCommand

;; The parameter: its low word.
ParameterLow = $09

.endscope

.scope DragRect continued

;; The least one in columns.
LeastColumns = $09

.endscope

.scope ErrorWindow continued

;; The handle of the string.
ErrorBlock = $09

.endscope

.scope FindWindow

;; The place: its line.
Line = $09

.endscope

.scope GDRPrivate continued

;; Its high word.
ResultHigh = $09

.endscope

.scope GetFirstWindow

;; The caller's result.
Result = $09

.endscope

.scope GetWindowMgrGlobals

;; The caller's result.
Result = $09

.endscope

.scope HideWindow

;; The pointer to the window: its low word.
WindowLow = $09

.endscope

.scope NewWindow

;; The pointer to the parameters.
ParametersPointer = $09

.endscope

.scope PinRect

;; The pointer to the rectangle.
BoxPointer = $09

.endscope

.scope RefreshDesktop

;; The pointer to the rectangle, or 0.
BoxPointer = $09

.endscope

.scope ReorderWindow continued

;; The flags.
Flags = $09

.endscope

.scope ScrollBarTo continued

;; The part, in the high byte.
PartBelow = $09

.endscope

.scope SelectWindow

;; The pointer to the window: its low word.
WindowLow = $09

.endscope

.scope SetFrameColor

;; The low word of the pointer to the window.
WindowLow = $09

.endscope

.scope SetWindowIcons

;; The font's handle.
NewIcons = $09

.endscope

.scope StartFrameDrawing

;; The pointer to the window's record.
Record = $09

.endscope

.scope TaskMaster continued

;; The pointer to the record of the window.
TaskWindow = $09

.endscope

.scope TaskMasterContent continued

;; The return addresses, which move over the parameter.
ReturnMiddle = $09

.endscope

.scope TaskMasterKey continued

;; The pointer to the first window.
FrontWindow = $09

.endscope

.scope TitleBarDefinition continued

;; The pointer to the window's color table.
Colors = $09

.endscope

.scope WindStartUp

;; The program's user ID.
ProgramUser = $09

.endscope

.scope WindowDefinition continued

;; Its bottom.
WholeBottom = $09

.endscope

.scope WindowGlobal

;; The bits to set, or with bit 15 those to keep.
Bits = $09

.endscope

.scope LoadActionBar continued

;; Its high word.
HandleHighBelow = $0A

.endscope

.scope SetFrameColor continued

;; The word a byte after it.
WindowMiddle = $0A

.endscope

.scope AlertWindow continued

;; Its left side.
AlertLeft = $0B

.endscope

.scope BeginWindowCall

;; The pointer to the window: its low word.
WindowLow = $0B

.endscope

.scope ChangeUpdateBox

;; The pointer to the rectangle.
BoxPointer = $0B

.endscope

.scope CompileText continued

;; The pointer to the string that is put in.
Substitution = $0B

.endscope

.scope DesktopCommand continued

;; Its high word.
ParameterHigh = $0B

.endscope

.scope DragRect continued

;; The greatest change in lines.
MostLines = $0B

.endscope

.scope FindWindow continued

;; Its column.
Column = $0B

.endscope

.scope HideWindow continued

;; Its high word.
WindowHigh = $0B

.endscope

.scope PeekMouse continued

;; The mouse's line.
EventLine = $0B

.endscope

.scope SelectWindow continued

;; Its high word.
WindowHigh = $0B

.endscope

.scope ShortenTitle continued

;; The pointer to the title.
LongTitle = $0B

.endscope

.scope TaskMasterContent continued

;; Their last word.
ReturnHigh = $0B

.endscope

.scope WaitForMouse continued

;; The mouse's line.
EventLine = $0B

.endscope

.scope WindowDefinition continued

;; Its right side.
WholeRight = $0B

.endscope

.scope WindowGlobal continued

;; The caller's result.
Result = $0B

.endscope

.scope AlertWindow continued

;; Its bottom.
AlertBottom = $0D

.endscope

.scope BeginWindowCall continued

;; Its high word.
WindowHigh = $0D

.endscope

.scope ChangeUpdateRegion

;; Each half of the region's handle, as it is pushed.
RegionPart = $0D

.endscope

.scope CheckUpdate continued

;; Not 0 for an event.
Result = $0D

.endscope

.scope DesktopCommand continued

;; What to do, as <DesktopCommands> has it.
Command = $0D

.endscope

.scope DragRect continued

;; The greatest one in columns.
MostColumns = $0D

.endscope

.scope DragWindow continued

;; The pointer to the rectangle that the mouse is kept in, or 0 for the desktop's.
LimitPointer = $0D

.endscope

.scope DrawInfoBarControl

;; A region of only the rectangle: its size.
RegionSize = $0D

.endscope

.scope ErrorWindow continued

;; The return addresses, which move over the parameters.
ReturnLow = $0D

.endscope

.scope FindWindow continued

;; The pointer to the room for the pointer to the window: its low word.
PointerLow = $0D

.endscope

.scope GetFrameColor

;; The pointer to the room for it: its low word.
PointerLow = $0D

.endscope

.scope GetMaxGrow

;; The caller's result.
Result = $0D

.endscope

.scope GetNextWindow

;; The caller's result.
Result = $0D

.endscope

.scope GetSysWFlag

;; The caller's result.
Result = $0D

.endscope

.scope GetWFrame

;; The caller's result.
Result = $0D

.endscope

.scope GetWRefCon

;; The caller's result.
Result = $0D

.endscope

.scope GrowWindow

;; The place where the button went down: its line.
StartLine = $0D

.endscope

.scope NewWindow2 continued

;; The pointer to the copy of the template, or its handle.
Template = $0D

.endscope

.scope NewWindow continued

;; The pointer to the window.
Result = $0D

.endscope

.scope PeekMouse continued

;; Its column.
EventColumn = $0D

.endscope

.scope PinRect continued

;; The place: its line.
Line = $0D

.endscope

.scope ResizeWindow

;; The pointer to the rectangle: its low word.
PointerLow = $0D

.endscope

.scope SetContentDraw

;; The value.
NewValue = $0D

.endscope

.scope SetFrameColor continued

;; The low word of the pointer to the color table.
ColorsLow = $0D

.endscope

.scope SetWindowIcons continued

;; The handle of the font before.
Result = $0D

.endscope

.scope ShowHide

;; Not 0 to make it visible.
Show = $0D

.endscope

.scope SizeWindow

;; The height.
NewHeight = $0D

.endscope

.scope TaskMaster continued

;; The pointer to the tool set's own block.
Globals = $0D

.endscope

.scope TaskMasterContent continued

;; The pointer to the task record.
Task = $0D

.endscope

.scope TaskMasterKey continued

;; The pointer to the task record.
Task = $0D

.endscope

.scope TrackGoAway

;; The place where the button went down: its line.
Line = $0D

.endscope

.scope WaitForMouse continued

;; Its column.
EventColumn = $0D

.endscope

.scope WindowDefinition continued

;; Another rectangle: its top.
PartTop = $0D

.endscope

.scope MoveWindow

;; The place for its content: the line.
NewLine = $0E

.endscope

.scope AlertWindow continued

;; Its right side.
AlertRight = $0F

.endscope

.scope BeginWindowCall continued

;; The parameter before it: its low word.
BeforeLow = $0F

.endscope

.scope DesktopCommand continued

;; The caller's result.
Result = $0F

.endscope

.scope DragRect continued

;; The rectangle as it is drawn: its top.
DrawnTop = $0F

.endscope

.scope ErrorWindow continued

;; The next word of them.
ReturnMiddle = $0F

.endscope

.scope FindWindow continued

;; Its high word.
PointerHigh = $0F

.endscope

.scope GetFrameColor continued

;; Its high word.
PointerHigh = $0F

.endscope

.scope GetMaxGrow continued

;; Its high word.
ResultHigh = $0F

.endscope

.scope GrowWindow continued

;; Its column.
StartColumn = $0F

.endscope

.scope PeekMouse continued

;; The modifiers.
EventModifiers = $0F

.endscope

.scope PinRect continued

;; Its column.
Column = $0F

.endscope

.scope ResizeWindow continued

;; Its high word.
PointerHigh = $0F

.endscope

.scope SetContentDraw continued

;; Its high word.
NewHigh = $0F

.endscope

.scope SetFrameColor continued

;; Its high word.
ColorsHigh = $0F

.endscope

.scope ShortenTitle continued

;; The room that is left.
WidthLeft = $0F

.endscope

.scope SizeWindow continued

;; The width.
NewWidth = $0F

.endscope

.scope TaskMasterContent continued

;; The high word of the pointer.
AboveTask = $0F

.endscope

.scope TitleBarDefinition continued

;; A rectangle: its top.
PartTop = $0F

.endscope

.scope TrackGoAway continued

;; Its column.
Column = $0F

.endscope

.scope WaitForMouse continued

;; The modifiers.
EventModifiers = $0F

.endscope

.scope WindowDefinition continued

;; Its left side.
PartLeft = $0F

.endscope

.scope MoveWindow continued

;; The column.
NewColumn = $10

.endscope

.scope AlertWindow continued

;; The scan-line control byte of the screen. A record for the icon's pixels starts here.
ScreenBits = $11

.endscope

.scope BeginWindowCall continued

;; Its high word.
BeforeHigh = $11

.endscope

.scope ChangeUpdateBox continued

;; Each half of it, as it is pushed.
BoxPart = $11

.endscope

.scope ChangeUpdateRegion continued

;; The same with four more bytes on the stack.
LaterPart = $11

.endscope

.scope DragRect continued

;; Its left side.
DrawnLeft = $11

.endscope

.scope DragWindow continued

;; How far the mouse may leave it.
Grace = $11

.endscope

.scope ErrorWindow continued

;; Their last word.
ReturnHigh = $11

.endscope

.scope FindWindow continued

;; The part.
Result = $11

.endscope

.scope GrowWindow continued

;; The least height of the content.
LeastHeight = $11

.endscope

.scope HideWindow continued

;; Each half of it, as it is pushed.
WindowPart = $11

.endscope

.scope NewWindow2 continued

;; The program's user ID.
User = $11

.endscope

.scope PinRect continued

;; The caller's result: the line.
ResultLine = $11

.endscope

.scope ResizeWindow continued

;; Not 0 to have what stays visible of the content not be drawn again.
KeepContent = $11

.endscope

.scope SendFrameCall

;; The parameter before the pointer to the window: its low word. The call's own number is on the stack, with a
;; return address.
FirstWord = $11

.endscope

.scope SetContentOrigin

;; Each word of the parameters, as it is pushed.
ParameterPart = $11

.endscope

.scope TaskMaster continued

;; $FFFF for <TaskMasterDA>, whose caller has the event already.
EventGiven = $11

.endscope

.scope TaskMasterContent continued

;; The first word of the caller's result: what was found, if the second one is 0.
FoundPart = $11

.endscope

.scope TaskMasterKey continued

;; The first word of the caller's result: what was found, if the second one is 0.
FoundPart = $11

.endscope

.scope TitleBarDefinition continued

;; Its left side.
PartLeft = $11

.endscope

.scope TrackGoAway continued

;; The caller's result.
Result = $11

.endscope

.scope WaitForMouse continued

;; The column, for the end.
Result = $11

.endscope

.scope WindowDefinition continued

;; Its bottom.
PartBottom = $11

.endscope

.scope CompileText continued

;; The return addresses, which move over the parameters.
ReturnLow = $12

.endscope

.scope DragRect continued

;; Its bottom.
DrawnBottom = $13

.endscope

.scope DragWindow continued

;; The high word of the pointer to the rectangle, with one more on the stack.
LimitHighLater = $13

;; The place where the button went down: its line.
StartLine = $13

.endscope

.scope DrawAlert continued

;; The record for the icon's pixels: the low word of the pointer to them.
IconLow = $13

.endscope

.scope ErrorWindow continued

;; The error.
ErrorNumber = $13

.endscope

.scope GrowWindow continued

;; Its least width.
LeastWidth = $13

.endscope

.scope PinRect continued

;; The column.
ResultColumn = $13

.endscope

.scope SendFrameCall continued

;; Its high word.
SecondWord = $13

.endscope

.scope ShowHit

;; The state of the box: $FFFF for highlighted, and 0 for not.
State = $13

.endscope

.scope TaskMaster continued

;; The program's data bank.
DataBank = $13

.endscope

.scope TaskMasterContent continued

;; The second word: <FOUND_CONTROL>, <FOUND_CONTENT> or 0.
Result = $13

.endscope

.scope TaskMasterKey continued

;; The second word: the event, <FOUND_CONTROL>, what was found for a menu item, or 0.
Result = $13

.endscope

.scope TitleBarDefinition continued

;; Its bottom.
PartBottom = $13

.endscope

.scope WindowDefinition continued

;; Its right side.
PartRight = $13

.endscope

.scope CompileText continued

;; The next word of them.
ReturnMiddle = $14

.endscope

.scope TaskMaster continued

;; The program's direct page.
ProgramPage = $14

.endscope

.scope DoTask

;; The pointer to the task record.
Task = $15

.endscope

.scope DragRect continued

;; Its right side.
DrawnRight = $15

.endscope

.scope DragWindow continued

;; The grace distance, with a pointer on the stack.
GraceLater = $15

;; Its column.
StartColumn = $15

.endscope

.scope DrawAlert continued

;; Its high word.
IconBank = $15

.endscope

.scope ErrorWindow continued

;; The pointer to the substitution string: its low word.
SubstitutionLow = $15

.endscope

.scope GiveInfoBox

;; The pointer to the place.
BoxPlace = $15

.endscope

.scope GrowWindow continued

;; The caller's result: the height.
ResultHeight = $15

.endscope

.scope LoadDesktopRoom

;; The region's handle, and then the pointer to its rectangle.
RegionPointer = $15

.endscope

.scope PushWindowTitle

;; Its handle.
TitleHandle = $15

.endscope

.scope ScrollAction continued

;; The control's handle, and then the pointer to its record.
Bar = $15

.endscope

.scope SendFrameCall continued

;; The word before that.
ThirdWord = $15

.endscope

.scope StoreZoom

;; The pointer to the rectangle.
NewZoom = $15

.endscope

.scope TitleBarDefinition continued

;; Its right side.
PartRight = $15

.endscope

.scope UnlockFrameColors

;; The table's handle.
Table = $15

.endscope

.scope UnlockWindowTitle

;; Its handle.
TitleHandle = $15

.endscope

.scope WindowDefinition continued

;; A long word, or two words: the first one.
FirstLow = $15

.endscope

.scope WindowResizes

;; The pointer to the two words.
SizePlace = $15

.endscope

.scope CompileText continued

;; Their last word.
ReturnHigh = $16

.endscope

.scope DragRect continued

;; The rectangle as it was.
StartBox = $17

.endscope

.scope DragWindow continued

;; The columns that the window can move by, or 0 for the usual ones. Bit 15 has the window be the first one after
;; that.
Grid = $17

.endscope

.scope DrawAlert continued

;; The bytes of a line.
IconBytes = $17

.endscope

.scope DrawAlertFrame

;; Not 0 for the active window. Nothing uses it.
IsActive = $17

.endscope

.scope ErrorWindow continued

;; Its high word.
SubstitutionHigh = $17

.endscope

.scope GrowWindow continued

;; The width.
ResultWidth = $17

.endscope

.scope TitleBarDefinition continued

;; The pointer to the control's record.
Bar = $17

.endscope

.scope WindowDefinition continued

;; The second one.
FirstHigh = $17

.endscope

.scope CompileText continued

;; The length of the text.
TextLength = $18

.endscope

.scope PeekMouse continued

;; The buttons that are down, in bits 14 and 15 of the modifiers' place, with the bytes exchanged.
ResultButtons = $18

.endscope

.scope ChangeDesktop

;; The command, with 12 more bytes on the stack.
CommandLater = $19

.endscope

.scope ClickFrame

;; The handle of the control at the mouse's place.
FoundControl = $19

.endscope

.scope DragWindow continued

;; How far the window goes, with the parameters for <MoveWindow> on the stack.
ChangeLater = $19

.endscope

.scope DrawAlert continued

;; The icon's rectangle: its top.
IconTop = $19

.endscope

.scope ErrorWindow continued

;; The kind of that string: 0 for one that a 0 ends, and 1 for one with a length byte.
StringKind = $19

.endscope

.scope FindFrameControl

;; The control's handle: its low word.
HandleLow = $19

.endscope

.scope GiveInfoBox continued

;; The control's handle.
InfoHandle = $19

.endscope

.scope LoadFrameControl

;; The control's handle.
ControlHandle = $19

.endscope

.scope ScrollAction continued

;; How far an arrow scrolls.
ArrowStep = $19

.endscope

.scope ScrollContent

;; The handle of the region that comes in: its low word.
RegionLow = $19

.endscope

.scope SetDataSizes

;; The control's handle: its low word.
HandleLow = $19

.endscope

.scope StartInfo

;; The pointer to the record of a window in front of this one.
Before = $19

.endscope

.scope StoreZoom continued

;; The pointer to the place for it.
ZoomPlace = $19

.endscope

.scope WindowDefinition continued

;; The bits of the frame.
FrameBits = $19

.endscope

.scope WindowResizes continued

;; The result.
SameOrigin = $19

.endscope

.scope CompileText continued

;; The pointer to it.
TextPointer = $1A

.endscope

.scope PeekMouse continued

;; The line.
ResultLine = $1A

.endscope

.scope ClickFrame continued

;; Its high word.
FoundHigh = $1B

.endscope

.scope DragWindow continued

;; The columns that it can move by, with a pointer on the stack.
GridLater = $1B

.endscope

.scope DrawAlert continued

;; Its left side.
IconLeft = $1B

.endscope

.scope DrawInfoBarControl continued

;; The pointer to the port that the bar is in.
WindowsPort = $1B

.endscope

.scope DrawTitleBar

;; The control's flags.
BoxFlags = $1B

.endscope

.scope ErrorWindow continued

;; The caller's result.
ErrorResult = $1B

.endscope

.scope FindFrameControl continued

;; Its high word.
HandleHigh = $1B

.endscope

.scope FindWindowRegions

;; The pointer to the port: its low word.
PortLow = $1B

.endscope

.scope PlaceTitle

;; The least column.
LeastLeft = $1B

.endscope

.scope PushTitle

;; Its handle.
TitleHandle = $1B

.endscope

.scope ScrollAction continued

;; How far a page scrolls.
PageStep = $1B

.endscope

.scope ScrollContent continued

;; Its high word.
RegionHigh = $1B

.endscope

.scope SetDataSizes continued

;; Its high word.
HandleHigh = $1B

.endscope

.scope StartInfo continued

;; Its high word.
BeforeHigh = $1B

.endscope

.scope UnlockBarColors

;; The handle of the color table.
Table = $1B

.endscope

.scope UnlockTitle

;; Its handle.
TitleHandle = $1B

.endscope

.scope NewWindow2 continued

;; The template's resource type.
ResourceType = $1C

.endscope

.scope PeekMouse continued

;; The column.
ResultColumn = $1C

.endscope

.scope TaskMaster continued

;; The pointer to the task record: its low word.
TaskLow = $1C

.endscope

.scope DrawAlert continued

;; Its bottom.
IconBottom = $1D

.endscope

.scope FindFrameControl continued

;; The pointer to its record.
Bar = $1D

.endscope

.scope FindWindowRegions continued

;; Its high word.
PortHigh = $1D

.endscope

.scope GiveInfoBox continued

;; The pointer to its rectangle.
InfoBox = $1D

.endscope

.scope LoadFrameControl continued

;; The pointer to its record: its low word.
PointerLow = $1D

.endscope

.scope ScrollBarTo continued

;; How many columns the content moves.
ColumnChange = $1D

.endscope

.scope ScrollContent continued

;; How many lines the content moves.
LineChange = $1D

.endscope

.scope ScrollTo

;; The pointer to the record of a control.
Bar = $1D

.endscope

.scope SetDataSizes continued

;; The pointer to its record.
Bar = $1D

.endscope

.scope CompileText continued

;; The pointer to the pointers to the program's strings.
StringPointers = $1E

.endscope

.scope NewWindow2 continued

;; The reference to the template: its low word.
TemplateLow = $1E

.endscope

.scope TaskMaster continued

;; Its high word.
TaskHigh = $1E

.endscope

.scope DragRect continued

;; The mouse's line.
Line = $1F

.endscope

.scope DrawAlert continued

;; Its right side.
IconRight = $1F

.endscope

.scope DrawInfoBarControl continued

;; The pointer to the region. The address of this is the region's handle.
RegionPointer = $1F

.endscope

.scope DrawTitleBar continued

;; Not 0 for the active window.
IsActive = $1F

.endscope

.scope KeepBarValue

;; The control's handle, and then the pointer to its record.
Bar = $1F

.endscope

.scope LoadFrameControl continued

;; Its high word.
PointerHigh = $1F

.endscope

.scope MakeGlobal

;; The place.
UnusedPlace = $1F

.endscope

.scope ScrollBarTo continued

;; How many lines.
LineChange = $1F

.endscope

.scope ScrollContent continued

;; How many columns.
ColumnChange = $1F

.endscope

.scope NewWindow2 continued

;; Its high word.
TemplateHigh = $20

.endscope

.scope TaskMaster continued

;; The mask of the events that the caller wants.
EventMask = $20

.endscope

.scope DragRect continued

;; Its column.
Column = $21

.endscope

.scope DrawAlert continued

;; The character that ends the titles of the buttons.
LastCharacter = $21

.endscope

.scope DrawBox

;; The character to draw.
BoxCharacter = $21

.endscope

.scope FindFrameControl continued

;; The kind.
WantedKind = $21

.endscope

.scope CompileText continued

;; The kind of these: 0 for ones that a 0 ends, and 1 for ones with a length byte.
StringKind = $22

.endscope

.scope NewWindow2 continued

;; Its kind.
TemplateKind = $22

.endscope

.scope TaskMaster continued

;; The caller's result.
Result = $22

.endscope

.scope DragRect continued

;; What the program's routine is called for: 1 to draw or erase, and 0 only because the mouse is still down.
Reason = $23

.endscope

.scope DrawAlert continued

;; The one between the text and them.
Separator = $23

.endscope

.scope FindWindowRegions continued

;; The height of the content.
ContentHeight = $23

.endscope

.scope CompileText continued

;; The caller's result: the low word of the copy's handle.
CopyLow = $24

.endscope

.scope NewWindow2 continued

;; The pointer to the definition procedure.
DefinitionParameter = $24

.endscope

.scope AlertWindow continued

;; The handles of the titles of up to three buttons.
ButtonTitles = $25

.endscope

.scope FindWindowRegions continued

;; Its width.
ContentWidth = $25

.endscope

.scope CompileText continued

;; Its high word.
CopyHigh = $26

.endscope

.scope TitleBarDefinition continued

;; The caller's direct page.
CallerPage = $26

.endscope

.scope NewWindow2 continued

;; The pointer to the routine that draws the content.
DrawParameter = $28

.endscope

.scope TitleBarDefinition continued

;; The return address.
ReturnTo = $28

;; The control's handle.
BarHandle = $2B

.endscope

.scope NewWindow2 continued

;; The long word for the program.
LongParameter = $2C

.endscope

.scope DragRect continued

;; The flags. The high byte is the grid.
Flags = $2D

;; The pointer to the rectangle that the mouse may leave the limits into.
SlopPointer = $2F

.endscope

.scope DrawTitleBar continued

;; The part to draw, or 0 for all.
PartToDraw = $2F

.endscope

.scope TitleBarDefinition continued

;; The long word.
Argument = $2F

.endscope

.scope LoadWindowTemplate

;; The pointer to the title.
Title = $30

.endscope

.scope NewWindow2 continued

;; The pointer to the title, or 0 for the one in the template.
TitleParameter = $30

.endscope

.scope AlertWindow continued

;; A handle.
AlertBlock = $31

.endscope

.scope DrawTitleBar continued

;; The highlighted part, or 0.
PressedPart = $31

.endscope

.scope DragRect continued

;; The pointer to the limits.
LimitPointer = $33

.endscope

.scope TitleBarDefinition continued

;; The message.
MessageNumber = $33

.endscope

.scope NewWindow2 continued

;; The caller's result: the low word of the pointer.
ResultLow = $34

.endscope

.scope AlertWindow continued

;; The pointer to its block.
AlertPointer = $35

.endscope

.scope TitleBarDefinition continued

;; The result.
Answer = $35

.endscope

.scope NewWindow2 continued

;; Its high word.
ResultHigh = $36

.endscope

.scope DragRect continued

;; The pointer to the rectangle.
BoxPointer = $37

.endscope

.scope DrawAlert continued

;; The handle of the control of the button that the Return key presses: its low word.
DefaultLow = $39

.endscope

.scope DragRect continued

;; The place where the button went down: its line.
StartLine = $3B

.endscope

.scope DrawAlert continued

;; Its high word.
DefaultHigh = $3B

.endscope

.scope WindowDefinition continued

;; The caller's direct page.
CallerPage = $3B

.endscope

.scope DragRect continued

;; Its column.
StartColumn = $3D

.endscope

.scope WaitForButton

;; A task record.
EventRecord = $3D

.endscope

.scope WindowDefinition continued

;; The return address: its low word.
ReturnLow = $3D

;; Its two high bytes.
ReturnHigh = $3E

.endscope

.scope DragRect continued

;; The pointer to the pattern of the outline.
PatternPointer = $3F

.endscope

.scope AnswerBehind

;; The pointer to the parameters.
Parameters = $40

.endscope

.scope AnswerSize continued

;; The pointer to the parameters.
Parameters = $40

.endscope

.scope DoTask continued

;; The pointer to the call's parameters.
Parameters = $40

.endscope

.scope HandleCall

;; The pointer to the call's parameters.
Parameters = $40

.endscope

.scope InitializeAlert

;; The pointer to the parameters.
Parameters = $40

.endscope

.scope InitializeWindow

;; The pointer to the parameters.
Parameters = $40

.endscope

.scope SetFrameOrigin

;; The pointer to the call's parameters.
Parameters = $40

.endscope

.scope WindowDefinition continued

;; The long word.
Argument = $40

.endscope

.scope AnswerPosition

;; The high word of the pointer to them.
ParametersHigh = $42

.endscope

.scope DrawCloseBox

;; The high word: $FFFF to have the box be highlighted, and 0 for not.
HasMouse = $42

;; The part to highlight, or 0, in the same place.
ShownPart = $42

.endscope

.scope HitWindowFrame

;; The place's column.
HitColumn = $42

.endscope

.scope DragRect continued

;; The program's routine, or 0.
Routine = $43

.endscope

.scope GiveZoom

;; The pointer to the window's record: its low word.
RecordLow = $44

.endscope

.scope StartContent

;; The pointer to the window's record: its low word.
RecordLow = $44

.endscope

.scope StartFrame

;; The pointer to the window's record: its low word.
RecordLow = $44

.endscope

.scope WindowDefinition continued

;; The pointer to the window's record.
ItsWindow = $44

.endscope

.scope ZoomFrame

;; The pointer to the window's record: its low word.
RecordLow = $44

.endscope

.scope GiveZoom continued

;; Its high word.
RecordHigh = $46

.endscope

.scope StartContent continued

;; Its high word.
RecordHigh = $46

.endscope

.scope StartFrame continued

;; Its high word.
RecordHigh = $46

.endscope

.scope ZoomFrame continued

;; Its high word.
RecordHigh = $46

.endscope

.scope DragRect continued

;; The change in lines.
LineResult = $47

.endscope

.scope WindowDefinition continued

;; The message.
MessageNumber = $48

.endscope

.scope DragRect continued

;; That in columns.
ColumnResult = $49

.endscope

.scope WindowDefinition continued

;; The pointer to the tool set's own block.
Globals = $4A

;; The result: its low word.
AnswerLow = $4E

;; Its high word.
AnswerHigh = $50

.endscope

.scope DrawAlert continued

;; The rectangle of the text: its top. Later it is the length of a text, a count, or the space between buttons.
TextTop = $6B

;; Its left side. Later it is the number of the last button.
TextLeft = $6D

;; Its bottom. Later it is the width of a button.
TextBottom = $6F

;; Its right side. Later it is the number of a button.
TextRight = $71

.endscope

.scope AlertWindow continued

;; The pointer to the window: its low word.
PortLow = $73

;; Its high word.
PortHigh = $75

;; The return addresses, which move over the parameters.
ReturnLow = $7A

;; The next word of them.
ReturnMiddle = $7C

;; Their last word.
ReturnHigh = $7E

.endscope


;; The number of windows that have become active since an event for that. Not 0 has `GetNextEvent` give one.
ActivateCount = $80

.scope AlertWindow continued

;; The reference to the alert's string, and then the pointer to its next character.
AlertString = $80

.endscope


;; The same for windows that no longer are.
DeactivateCount = $82

;; The pointer to the window that became active.
ActivatedWindow = $84

.scope AlertWindow continued

;; The pointer to the pointers to the substitution strings.
Substitutions = $84

;; The flags.
AlertFlags = $88

.endscope


;; The pointer to the one that no longer is.
DeactivatedWindow = $88

.scope AlertWindow continued

;; The caller's result.
AlertResult = $8A

.endscope


;; The pointer to the record of the first window, or 0.
FirstWindow = $8E

;; The desktop: the pointer to its pattern, a number, or the kind in the high byte.
DesktopPattern = $92

.scope DrawFromHandle

;; The pointer to the handle's record.
BlockHandle = $92

.endscope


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

.scope NewWindow continued

;; The pointer to the window's rectangle.
PlacePointer = $AE

;; The definition procedure.
Procedure = $AE

.endscope

.scope ShowHide continued

;; <FRAME_VISIBLE> for a visible window, or 0.
NewState = $AE

.endscope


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

.scope NewWindow continued

;; The pointer to the parameters.
Parameters = $C4

.endscope

.scope TrackGoAway continued

;; The mouse's line, for the definition procedure.
HitLine = $C4

;; Its column.
HitColumn = $C6

.endscope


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

.scope DrawFromHandle continued

;; The pointer to the block.
BlockPointer = $DE

.endscope

.scope DrawGrowOutline continued

;; The rectangle of the content: its top.
ContentTop = $DE

.endscope

.scope GetFrameColor continued

;; The pointer to the color table.
ColorPointer = $DE

.endscope

.scope LoadDesktop

;; The handle of the message.
MessageHandle = $DE

.endscope

.scope LoadRegionBox

;; The region's handle, and then the pointer to its rectangle.
RegionPointer = $DE

.endscope

.scope MoveWindow continued

;; How far it moves: the lines.
LineChange = $DE

.endscope

.scope NewWindow continued

;; The size of the record.
RecordSize = $DE

.endscope

.scope RemoveWindow

;; The pointer to the record of a window before it.
Other = $DE

.endscope

.scope RemoveWindows

;; The pointer to the record of a window before it.
Other = $DE

.endscope

.scope ReorderWindow continued

;; Not 0 once the first visible window has been found.
HasActive = $DE

.endscope

.scope ResizeWindow continued

;; The pointer to the rectangle.
NewBox = $DE

.endscope

.scope SelectWindow continued

;; The handle of the region of the window.
Region = $DE

.endscope

.scope TakeResolution

;; What <Apple2gsToolbox:GetFontInfo> stores: the lines above the base line.
FontAscent = $DE

.endscope


;; A long word for one routine.
Work = $DE

.scope DrawGrowOutline continued

;; Its left side.
ContentLeft = $E0

.endscope

.scope GrowWindow continued

;; The routine that draws the outline.
Routine = $E0

.endscope

.scope MoveWindow continued

;; The columns.
ColumnChange = $E0

.endscope

.scope TakeResolution continued

;; The lines below it.
FontDescent = $E0

.endscope

.scope DrawGrowOutline continued

;; Its bottom.
ContentBottom = $E2

.endscope

.scope GetFrameColor continued

;; The pointer to the room for the copy.
RoomPointer = $E2

.endscope


;; Another.
MoreWork = $E2

.scope DrawGrowOutline continued

;; Its right side.
ContentRight = $E4

.endscope


;; The height of the content before the change, and 1.
HeightBefore = $E6

;; Its width, and 1.
WidthBefore = $E8

;; The vector that goes to a function of a system tool set. A program calls it with the function's number in X, whose
;; low byte is the tool set's.
ToolDispatcher = $E10000

;; The vector that makes the system busy, so that the Scheduler puts its tasks off.
IncrementBusyVector = $E10064

;; The vector that ends what <IncrementBusyVector> began.
DecrementBusyVector = $E10068

;; A vector in RAM for three routines of the Control and Window Managers, so that a patch can take them. X has which:
;; 0 for the Control Manager's `SendMessage`, and 2 and 4 for two of the Window Manager's. The ROM has it go to a
;; table in bank $FE with where each goes on.
ToolPatchVector = $E101BC

;; The functions of the tool set, for the Tool Locator: the count and the address before each.
WindowFunctions = $FD0000

;; WindStartUp: takes half of the Event Manager's direct page, and makes the tool set's block. The desktop is drawn
;; later.
;;
;; Nothing looks at an error of <TOOL_NEW_HANDLE>.
;; In: A = the tool set's work area, 0 if it hasn't started
;; Out: A = 0, carry = clear
WindStartUp = $FD018C

;; Stores the long word that the caller has pushed in the tool set's block.
;; In: Y = its place
StoreGlobalPointer = $FD0222

;; WindNewRes: has the tool set use the screen's new resolution, and finds the regions of all windows again. It draws
;; nothing.
;; Out: A = 0, carry = clear
WindNewRes = $FD022D

;; Takes the screen's record, the width of a line, the font of icons and the heights for the resolution, and has the
;; desktop's region be the standard one, and its pattern that or the Message Center's.
TakeResolution = $FD0285

;; WindStatus: puts a number that isn't 0 in the caller's result for an active tool set.
;; In: A = the tool set's work area, 0 if it hasn't started
;; Out: A = 0, carry = clear
WindStatus = $FD037A

;; WindReset: takes the tool set's work area away.
;; Out: A = 0, carry = clear
WindReset = $FD0385

;; WindShutDown: closes all windows, draws the desktop, and frees the tool set's blocks.
;;
;; The windows aren't visible any more before they are closed, so that no other is drawn again.
;; In: A = the tool set's work area, 0 if it hasn't started
;; Out: A = 0, carry = clear
WindShutDown = $FD038C

;; The rectangle of a screen of 640 columns.
ScreenRectangle = $FD03F9

;; Has a direct page be the tool set's work area.
;; In: A = the page, or 0
SetWindowPage = $FD0401

;; CheckUpdate: finds a visible window with something to be drawn, and makes an update event for it. The caller's
;; result is 0 if there is none.
;; Out: A = 0, carry = clear
CheckUpdate = $FD0412

;; RefreshDesktop: draws the desktop and all windows again, in a rectangle or everywhere.
;; In: A = the tool set's work area, 0 if it hasn't started
;; Out: A = 0, or 2 with carry set for a tool set that hasn't started
RefreshDesktop = $FD0469

;; WindVersion: puts the tool set's version in the caller's result.
;; Out: A = 0, carry = clear
WindVersion = $FD04C8

;; GetWMgrPort: puts the pointer to the Window Manager's port in the caller's result.
;; Out: A = 0, carry = clear
GetWMgrPort = $FD04D0

;; FrontWindow: puts the pointer to the first visible window in the caller's result, or 0.
;; Out: A = 0, carry = clear
FrontWindow = $FD04DD

;; GetFirstWindow: puts the pointer to the first window in the caller's result, or 0, even if it isn't visible.
;; Out: A = 0, carry = clear
GetFirstWindow = $FD04EB

;; SetWindowIcons: has a font be the one with the icons, unless its handle is negative. The caller's result is the one
;; before.
;; Out: A = 0, carry = clear
SetWindowIcons = $FD050A

;; GetWindowMgrGlobals: puts the pointer to the tool set's block in the caller's result.
;; Out: A = 0, carry = clear
GetWindowMgrGlobals = $FD052D

;; StartFrameDrawing: has drawing go to a window's frame, in the Window Manager's port.
;; Out: A = 0, carry = clear
StartFrameDrawing = $FD053F

;; EndFrameDrawing: ends what <StartFrameDrawing> began.
;; Out: A = 0, carry = clear
EndFrameDrawing = $FD056A

;; ValidRgn: has a region of a window be one that needs no drawing.
;; Out: A = 0, carry = clear
ValidRgn = $FD057A

;; InvalRgn: has a region of a window be drawn again.
;; Out: A = 0, carry = clear
InvalRgn = $FD057F

;; ValidRect: has a rectangle of a window be one that needs no drawing.
;; Out: A = 0, carry = clear
ValidRect = $FD058F

;; InvalRect: has a rectangle of a window be drawn again.
;; Out: A = 0, carry = clear
InvalRect = $FD0594

;; Makes a region from the rectangle, puts its handle in the place of the pointer to it, and goes on in
;; <ChangeUpdateRegion>.
;; In: A = the direct page, X = 0 to add it and 1 to take it away
ChangeUpdateBox = $FD05A5

;; Changes the region to be drawn of the window whose port is the port. The region goes to the screen's coordinates,
;; and stays there.
;; In: X = 0 to add the region and 1 to take it away
ChangeUpdateRegion = $FD05C8

;; StartDrawing: has a window's port be the port, with the content's origin.
;; Out: A = 0, carry = clear
StartDrawing = $FD0613

;; BeginUpdate: has the visible region of a window be only what is to be drawn, and its port be the port.
;; Out: A = 0, carry = clear
BeginUpdate = $FD0620

;; Has the window's visible region change places with the part of it that is to be drawn.
LimitToUpdate = $FD0636

;; EndUpdate: has the window's visible region be what it was, and nothing be left to draw.
;; Out: A = 0, carry = clear
EndUpdate = $FD0669

;; Does so for the window in <WindowPointer>.
FinishUpdate = $FD0673

;; Has the window's visible region and the one to be drawn change places.
SwapVisible = $FD0686

;; Goes to the next window, and on in <DrawUncovered>.
DrawBehind = $FD06A9

;; Draws what a region uncovers: the frames of the window and of those behind it, and the desktop. The contents are
;; left for update events.
DrawUncovered = $FD06B5

;; Draws the part of a window's frame in the region, and has the part of the content be drawn later. The region loses
;; both. After the last window, draws the desktop.
DrawFrameIn = $FD06BF

;; Draws the desktop in the Window Manager's port, as the highest byte of <DesktopPattern> has it.
;;
;; 0 is for a program's routine, whose address the other bytes have. <DESKTOP_KIND_PATTERN> is for the pointer to a
;; pattern, and the kind of <DESKTOP_COLOR> for a color. 1 is for the pointer to the record of a handle, whose block
;; has a pattern or a picture.
DrawDesktop = $FD075B

;; Where <DrawDesktop> goes for the kinds 0 and 1.
DesktopKinds = $FD0770

;; Fills the desktop with a pattern.
FillWithPattern = $FD0774

;; Fills it with a color.
FillWithColor = $FD0783

;; Has the program's routine draw it.
CallDesktopRoutine = $FD0799

;; Draws a pattern or a picture from a block, which is locked for that. The block has eight bytes before it, with the
;; kind in the last two.
DrawFromHandle = $FD07A2

;; The routines for the two kinds of blocks.
DesktopBlocks = $FD07D3

;; Fills the desktop with the pattern in the block.
FillFromBlock = $FD07D7

;; Draws the picture in the block, which has the pixels of a whole screen.
DrawDesktopPicture = $FD07E7

;; Out: A = the low word of the pointer to what comes after the block's first eight bytes, X = its high word
LoadBlockData = $FD080B

;; Finds the visible region of each window's port, and the program's region of the desktop.
;;
;; The search ends at the window in the long word on the stack, which is always 0 here: at the end of the list.
FindVisibleRegions = $FD0817

;; Has the clipping region be the desktop without the windows before this one. Nothing calls this.
ClipToFront = $FD08AB

;; Takes the windows before this one from the clipping region.
;; Out: A = 0 if something is left, zero = set if something is left
RemoveFrontWindows = $FD08B1

;; Has the clipping region be the desktop.
ClipToDesktop = $FD08C4

;; Takes all visible windows before the one in <WindowPointer> from the clipping region.
;; Out: A = 0 if something is left, zero = set if something is left
RemoveWindows = $FD08D2

;; Tests <WorkRegion> as <IsClipEmpty> does the clipping region. Nothing calls this.
IsWorkEmpty = $FD0911

;; Is the clipping region empty?
;; Out: A = not 0 if it is, zero = clear if it is
IsClipEmpty = $FD0917

;; The call Desktop: does one of nine things with the desktop's region or pattern. The Window Manager itself uses 2 to
;; find the region for a window's size.
;; In: A = the tool set's work area, 0 if it hasn't started
;; Out: A = 0, or 2 with carry set for a tool set that hasn't started
DesktopCommand = $FD0924

;; Where <DesktopCommand> goes on: subtract a region, add one, give the desktop's region, set it, give the pattern,
;; set it, give the region without the windows, set the program's region, and find the pattern to start with.
DesktopCommands = $FD0941

;; Command 8: takes the desktop's pattern or picture from the Message Center, if there is one.
LoadDesktop = $FD0953

;; Command 7: stores the handle of the program's region.
SetBackgroundRegion = $FD098F

;; Commands 0 and 1: takes a region from the desktop, or adds it.
ChangeDesktop = $FD0995

;; Command 3: stores the handle of the desktop's region.
SetDesktopRegion = $FD09B2

;; Command 2: gives the handle of the desktop's region.
GetDesktopRegion = $FD09B9

;; Command 5: stores the desktop's pattern, and draws the desktop with it.
SetDesktopPattern = $FD09BF

;; Command 6: has a region be the desktop without the visible windows.
GetVisibleDesktop = $FD09C5

;; Command 4: gives the desktop's pattern.
GetDesktopPattern = $FD09F7

;; Gives the mouse's place and its button without taking an event, for a caller in any bank. Nothing calls this. The
;; caller pushes room for the three words that it gives: the state of the button and of a second one, the line and the
;; column.
PeekMouse = $FD0A04

;; DragWindow: has the user drag a window, and moves it there.
;; Out: A = 0, carry = clear
DragWindow = $FD0A38

;; Gives the mouse's place in the port, and whether its button is still down.
;; Out: A = the column, Y = the line, zero = clear once the button is up
WaitForMouse = $FD0B40

;; Is a number up to 4 over another, or up to 5 under it? Nothing calls this.
;; In: A = a number, X = the other, carry = set
;; Out: carry = clear if it is
IsNear = $FD0B81

;; Has the user drag an outline. The flags are in <Work>, and the pointer to the routine that draws it is in the
;; long word after that.
;; Out: A = the change in lines, X = that in columns
DragOutline = $FD0B8E

;; MoveWindow: moves a window. The part of it that was visible is copied on the screen, and only the rest is drawn.
;; Out: A = 0, carry = clear
MoveWindow = $FD0BB3

;; Moves a region of the window as far as the window.
;; In: Y = the place of its handle's high word
MoveRegion = $FD0CCA

;; Copies the rectangle in <BoxTop> to the tool set's block.
;; In: Y = the place for its last word
KeepBox = $FD0CD9

;; GDRPrivate: puts the address of <DragRect> less one in the caller's result, for the Control Manager's table of
;; functions.
;; Out: A = 0, carry = clear
GDRPrivate = $FD0CE7

;; <DragRect> and WindDragRect: has the user drag the outline of a rectangle. The caller's result is how far it was
;; dragged: the lines in the low word, and the columns in the high one.
;;
;; Its own flags, besides those of the *Toolbox Reference*, are <DRAG_LIMITS_FROM_START> and <DRAG_CALL_ALWAYS>.
;; Out: A = 0, carry = clear
DragRect = $FD0CF6

;; Finds the change for the mouse's place, and erases the outline if it is another.
;; Out: carry = clear if it is
FollowMouse = $FD0DF4

;; Finds the change for the mouse's place, on the grid and in the limits.
;; Out: A = the change in lines, X = that in columns
FindChange = $FD0E38

;; Has a change be in the limits. Limits that don't have 0 between them are moved for that.
;; In: A = the change, X = 0 for lines and 2 for columns
;; Out: Y = the change
LimitChange = $FD0E70

;; Orders two numbers with signs.
;; In: A = a number, Y = another
;; Out: A = the greater one, Y = the other
OrderNumbers = $FD0E95

;; Draws the outline at the change, or erases it, or has the program's routine do so.
DrawDragged = $FD0EAB

;; Stores the mouse's place in <MouseLine>. Nothing calls this.
ReadMousePlace = $FD0F79

;; WindowGlobal: sets bits of the tool set's flags, or keeps only some. The caller's result is the flags after that.
;; Out: A = 0, carry = clear
WindowGlobal = $FD0F87

;; SetSysWindow: has a window be a desk accessory's.
;; Out: A = 0, carry = clear
SetSysWindow = $FD0FA2

;; SetContentDraw: stores the pointer to the routine that draws a window's content.
;; Out: A = 0, carry = clear
SetContentDraw = $FD0FB3

;; SetWRefCon: stores a window's long word for the program.
;; Out: A = 0, carry = clear
SetWRefCon = $FD0FC7

;; SetDefProc: stores the pointer to a window's definition procedure.
;; Out: A = 0, carry = clear
SetDefProc = $FD0FCF

;; GetDefProc: puts the pointer to a window's definition procedure in the caller's result.
;; Out: A = 0, carry = clear
GetDefProc = $FD0FD7

;; GetWControls: puts the handle of a window's first control in the caller's result.
;; Out: A = 0, carry = clear
GetWControls = $FD0FDF

;; GetWRefCon: puts a window's long word for the program in the caller's result.
;; Out: A = 0, carry = clear
GetWRefCon = $FD0FE7

;; GetContentDraw: puts the pointer to the routine that draws a window's content in the caller's result.
;; Out: A = 0, carry = clear
GetContentDraw = $FD0FFB

;; GetWFrame: puts the bits of a window's frame in the caller's result.
;; Out: A = 0, carry = clear
GetWFrame = $FD1003

;; GetStructRgn: puts the handle of the region of all of a window in the caller's result.
;; Out: A = 0, carry = clear
GetStructRgn = $FD1011

;; GetContentRgn: puts the handle of the region of a window's content in the caller's result.
;; Out: A = 0, carry = clear
GetContentRgn = $FD1019

;; GetUpdateRgn: puts the handle of a window's region to be drawn in the caller's result.
;; Out: A = 0, carry = clear
GetUpdateRgn = $FD1021

;; GetNextWindow: puts the pointer to the window behind a window in the caller's result, or 0.
;; Out: A = 0, carry = clear
GetNextWindow = $FD1029

;; GetSysWFlag: puts a word that isn't 0 in the caller's result for a desk accessory's window.
;; Out: A = 0, carry = clear
GetSysWFlag = $FD1042

;; SetOriginMask: stores the bits that a content's origin can have in columns.
;; Out: A = 0, carry = clear
SetOriginMask = $FD1053

;; SetMaxGrow: stores the greatest size that the user can give a window.
;; Out: A = 0, carry = clear
SetMaxGrow = $FD1060

;; SetScroll: stores how far an arrow scrolls a window.
;; Out: A = 0, carry = clear
SetScroll = $FD1068

;; SetPage: stores how far a page scrolls a window.
;; Out: A = 0, carry = clear
SetPage = $FD1070

;; SetInfoRefCon: stores the long word for the routine that draws a window's information bar.
;; Out: A = 0, carry = clear
SetInfoRefCon = $FD1078

;; SetInfoDraw: stores the pointer to the routine that draws a window's information bar.
;; Out: A = 0, carry = clear
SetInfoDraw = $FD1080

;; SetContentOrigin2: scrolls a window's content to an origin, or only stores it.
;; Out: A = 0, carry = clear
SetContentOrigin2 = $FD1088

;; SetContentOrigin: calls <SetContentOrigin2>, which scrolls.
;; Out: A = 0, carry = clear
SetContentOrigin = $FD10A4

;; SetDataSize: stores the size of a window's data, for the directions that have a scroll bar.
;; Out: A = 0, carry = clear
SetDataSize = $FD10C3

;; SetZoomRect: stores the rectangle that a window gets by its zoom box.
;; Out: A = 0, carry = clear
SetZoomRect = $FD10CB

;; SetWTitle: stores the pointer to a window's title, and draws the title.
;; Out: A = 0, carry = clear
SetWTitle = $FD10D8

;; SetFrameColor: stores the pointer to a window's color table. Without a window, it is the one for windows without
;; their own, and 0 then the ROM's.
;; Out: A = 0, carry = clear
SetFrameColor = $FD10E0

;; SetWFrame: stores the bits of a window's frame.
;; Out: A = 0, carry = clear
SetWFrame = $FD1113

;; GetMaxGrow: puts the greatest size that the user can give a window in the caller's result.
;; Out: A = 0, carry = clear
GetMaxGrow = $FD1120

;; GetScroll: puts how far an arrow scrolls a window in the caller's result.
;; Out: A = 0, carry = clear
GetScroll = $FD1132

;; GetPage: puts how far a page scrolls it there.
;; Out: A = 0, carry = clear
GetPage = $FD113A

;; GetInfoRefCon: puts the long word for the routine that draws the information bar there.
;; Out: A = 0, carry = clear
GetInfoRefCon = $FD1142

;; GetInfoDraw: puts the pointer to that routine there.
;; Out: A = 0, carry = clear
GetInfoDraw = $FD114A

;; GetContentOrigin: puts the content's origin there.
;; Out: A = 0, carry = clear
GetContentOrigin = $FD1152

;; GetDataSize: puts the size of the window's data there.
;; Out: A = 0, carry = clear
GetDataSize = $FD115A

;; GetZoomRect: puts the pointer to the rectangle for the zoom box there.
;; Out: A = 0, carry = clear
GetZoomRect = $FD1162

;; GetWTitle: puts the pointer to the window's title there, or its handle with bit 31.
;; Out: A = 0, carry = clear
GetWTitle = $FD116A

;; GetFrameColor: copies a window's color table.
;;
;; For a table with a handle, it copies the first 10 bytes of the handle's record instead, a bug of Apple's.
;; Out: A = 0, carry = clear
GetFrameColor = $FD1172

;; GetRectInfo: stores the rectangle of a window's information bar.
;; Out: A = 0, carry = clear
GetRectInfo = $FD1196

;; DrawInfoBar: draws a window's information bar.
;; Out: A = 0, carry = clear
DrawInfoBar = $FD11A3

;; StartInfoDrawing: has a program's drawing go to a window's information bar, and stores the bar's rectangle.
;; Out: A = 0, carry = clear
StartInfoDrawing = $FD11B0

;; EndInfoDrawing: has drawing go to the program's port again.
;; Out: A = 0, carry = clear
EndInfoDrawing = $FD11B9

;; Has the window's definition procedure do a call, with the parameters of the program.
;; In: A = the call
;; Out: A = the low word of the result, X = its high word
SendFrameCall = $FD11C9

;; Has the window's definition procedure do a call with up to three words, by a <WINDOW_MESSAGE_CALL>.
;; In: A = the call, X = the first word, Y = the second, Work = the third
;; Out: A = the low word of the result, X = its high word, carry = set for an error
SendCall = $FD11D5

;; NewWindow: makes a window, and puts it in its place in the list. The caller's result is the pointer to it, or 0.
;;
;; The definition procedure gives the size of the window's record and its place. Parameters of the size 0
;; have the pointer to the program's own.
;; Out: A = the error or 0, carry = set for an error
NewWindow = $FD1201

;; Takes the frame's controls, which <LoadFrame> has put in the record of the Window Manager's port, back to the
;; window, and ends what it began.
TakeFrameControls = $FD13E8

;; CloseWindow: closes a window and frees its record, its regions and its controls.
;; Out: A = 0, carry = clear
CloseWindow = $FD13FF

;; Takes a window out of the list, has the first one that is visible be the active one, and draws what the window
;; leaves.
RemoveWindow = $FD1493

;; Frees the window's regions, after its visible region has been made empty.
FreeRegions = $FD1623

;; SizeWindow: gives a window's content another size. A height or width of 0 becomes 1, but nothing happens
;; if both are 0.
;;
;; The call is to do nothing for the size that the window has. A bug of Apple's has it compare with 1 line and 1 column
;; more: that size is the one that nothing happens for.
;; Out: A = 0, carry = clear
SizeWindow = $FD164A

;; ResizeWindow: gives a window's content another place and another size.
;; Out: A = 0, carry = clear
ResizeWindow = $FD169A

;; Changes the window's rectangle to the one in <OtherTop>, draws its frame, and has what has changed be drawn.
ChangeSize = $FD16BC

;; Has the window's port have the rectangle in <OtherTop>.
SetPortBox = $FD179C

;; Moves the bounds of the window's port, for its content to be at another place.
;; In: X = the line, A = the column
;; Out: X = how many lines it moves, A = how many columns
MovePort = $FD17C8

;; GrowWindow: has the user drag a window's size. The caller's result is the size, or 0 if it stays.
;; Out: A = 0, carry = clear
GrowWindow = $FD1800

;; Draws the outline while the user drags the size: <DragRect> calls this with the change.
;;
;; The definition procedure can draw it instead. The pointer that it gets has its two words exchanged, a bug of
;; Apple's.
DrawGrowOutline = $FD18A9

;; PinRect: puts the place in a rectangle that is nearest to a place in the caller's result.
;; Out: A = 0, carry = clear
PinRect = $FD1903

;; ZoomWindow: gives a window its other size, the one of the zoom box or the one before that.
;; Out: A = 0, carry = clear
ZoomWindow = $FD1949

;; FindWindow: finds the window and its part at a place on the screen. The caller's result is the part, as
;; <FOUND_CONTENT>, with bit 15 for a desk accessory's window.
;; Out: A = 0, carry = clear
FindWindow = $FD1956

;; Finds the part of a window at a place.
;; In: A = the line, X = the column
;; Out: A = the part, 0 for none
HitWindow = $FD19CC

;; Is the place in <MouseLine> in a region of the window?
;; In: Y = the place of its handle's high word
;; Out: zero = clear if it is
IsInRegion = $FD1A08

;; Is a place in the rectangle in <OtherTop>? Nothing calls this.
;; In: A = the line, X = the column
;; Out: A = 1 if it is and 0 if it isn't
IsInBox = $FD1A18

;; TrackZoom: follows the mouse while its button is down in a window's zoom box. The caller's result isn't 0 if it was
;; released there.
;; Out: A = 0, carry = clear
TrackZoom = $FD1A3E

;; TrackGoAway: follows the mouse while its button is down in a window's close box. The caller's result isn't 0 if it
;; was released there.
;; Out: A = 0, carry = clear
TrackGoAway = $FD1A46

;; Has the box be highlighted if the mouse is in it, unless it already is as it should be.
ShowHit = $FD1A90

;; Draws the box in one of its states.
;; In: A = the state
DrawPart = $FD1AA7

;; BringToFront: puts a window before all others, without making it the active one.
;; Out: A = 0, carry = clear
BringToFront = $FD1AD0

;; SelectWindow: makes a window the first and the active one.
;;
;; Where the window is visible and another one was active, the call doesn't draw more than it has to. Other cases use
;; <ReorderWindow>.
;; Out: A = 0, carry = clear
SelectWindow = $FD1AD8

;; Has a region be in the coordinates of the window's port.
;; In: A = the low word of its handle, X = its high word
RegionToPort = $FD1C41

;; Has a region of the window's port be in the coordinates of the screen.
;; In: A = the low word of its handle, X = its high word
RegionToScreen = $FD1C4B

;; Draws all of the window's frame.
DrawFrame = $FD1C68

;; SendBehind: puts a window behind another, or with -2 behind all others. With -1 it is the first one.
;; Out: A = 0, carry = clear
SendBehind = $FD1C78

;; Changes the pointer to a window in <Subject> to one to its record, unless it is negative.
;; Out: A = its low word, X = its high word
LoadBehind = $FD1C89

;; Puts the window behind another, and draws what changes.
;; In: A = <ORDER_ACTIVATE> to have the first visible window be the active one, with bit 15 if the window wasn't
;;   visible before, Y = the low word of the pointer to the record of the window to put it behind, or of one of the two
;;   special places, X = its high word
ReorderWindow = $FD1C9B

;; Draws the frame of the window in its new state, and takes it from the region that is to be drawn.
DrawChangedFrame = $FD1D8F

;; ShowWindow: makes a window visible. If no other one before it is, it becomes the active one.
;; Out: A = 0, carry = clear
ShowWindow = $FD1DBB

;; HideWindow: makes a window invisible. If it was the first one, the next visible one becomes the active one.
;; Out: A = 0, carry = clear
HideWindow = $FD1E14

;; ShowHide: makes a window visible or invisible, and leaves the order as it is. No window gets an
;; event for being active, but one that is hidden isn't highlighted any more.
;; Out: A = 0, carry = clear
ShowHide = $FD1E54

;; Has an event come for the window being the active one, through <ToolPatchVector>.
Activate = $FD1EC7

;; Has an event come for the window not being the active one any more, through <ToolPatchVector>.
Deactivate = $FD1ED8

;; Has the window's frame be that of an active one.
SetHighlighted = $FD1EE9

;; Has the window's frame be that of one that isn't active.
ClearHighlighted = $FD1EF3

;; Takes the window out of the list.
;; Out: negative = set if it isn't there
RemoveFromList = $FD1EFE

;; Puts the window in the list behind the one in <Subject>, or with one of the two special places before or behind all
;; others.
InsertInList = $FD1F13

;; HiliteWindow: draws a window's frame as that of an active one, or as one that isn't. The low word of <Subject> has
;; the caller's word.
;; Out: A = 0, carry = clear
HiliteWindow = $FD1F53

;; Draws the window's frame, for a frame whose state has changed.
DrawChanged = $FD1F82

;; Copies the rectangle in <BoxTop> to <OtherTop>.
CopyBox = $FD1F9C

;; Has the Window Manager's port be right for the window's frame: the origin is at the window's top left corner, and
;; the port's record has the first control of the frame and its bits.
LoadFrame = $FD1FA8

;; Ends what <LoadFrame> began: puts the origin and the clipping region back.
EndFrame = $FD1FF8

;; Sends a message to the window's definition procedure.
;; In: X = the message, MessageArgument = the long word for it
;; Out: A = the low word of the result, X = its high word, carry = set for an error
SendWindowMessage = $FD2019

;; Sends a message to a definition procedure.
;; In: A = the two low bytes of the address, Y = the two high ones, X = the message
;; Out: A = the low word of the result, X = its high word, carry = set for an error
CallDefinition = $FD2023

;; Has the Window Manager's port be the port, and keeps the one that is.
UseWindowPort = $FD203A

;; Keeps the port, unless a caller has done so already.
KeepPort = $FD2048

;; Has the kept port be the port again, once as many have ended as have begun.
RestorePort = $FD2060

;; Has <Subject> be the pointer to the window behind it. Nothing calls this.
LoadNextSubject = $FD207B

;; Has the window be the one whose port is the port.
LoadPortWindow = $FD2088

;; Finds the first visible window.
;; Out: A = the low word of the pointer to its record, X = its high word, zero = set without one
LoadFirstVisible = $FD2096

;; Finds the place in the list with the pointer to the window: the start of the list, or the record of the window
;; before it.
;; Out: Subject = the pointer to the place, Y = 1 for the start and 0 for a record, negative = set if the window isn't
;;   in the list
FindBefore = $FD20BD

;; Opens the Window Manager's port.
OpenWindowPort = $FD2109

;; Closes it.
CloseWindowPort = $FD210E

;; Pushes the pointer to the Window Manager's port, under the return address.
PushWindowPort = $FD2119

;; Pushes a pointer that nothing needs, under the return address. Nothing calls this.
PushUnusedPlace = $FD211E

;; Pushes the pointer to the parameters for <Apple2gsToolbox:PaintPixels>, under the return address.
PushPaintParameters = $FD2123

;; Pushes the pointer to the rectangle that a window moves to, under the return address.
PushMovedTo = $FD2128

;; Pushes the pointer to the one that it moves from, under the return address.
PushMovedFrom = $FD212D

;; Pushes the pointer to the limits for dragging, under the return address.
PushLimit = $FD2132

;; Pushes a pointer that nothing needs, under the return address. Nothing calls this.
PushUnusedBox = $FD2137

;; Pushes the pointer to the rectangle that the mouse may leave the limits into, under the return address.
PushSlop = $FD213C

;; Pushes the pointer to the place $9E in the tool set's block, under the return address: the bounds of the Window
;; Manager's port. As they start at the screen's first place, they have the screen's size.
PushClipBox = $FD2141

;; Pushes the pointer to the screen's rectangle, under the return address.
PushScreenBox = $FD2146

;; Pushes the handle of the ROM's font of icons, under the return address: the place of the pointer to it.
PushIconFont = $FD214B

;; Pushes the pointer to the parameters for <WINDOW_MESSAGE_CALL>, under the return address.
PushCall = $FD2150

;; Pushes the pointer to the record for the screen's pixels, under the return address.
PushScreen = $FD2155

;; Pushes the pointer to the one for the desktop's picture, under the return address.
PushPicture = $FD215A

;; Pushes the pointer to <MouseLine>, under the return address.
PushMousePlace = $FD2166

;; Pushes the pointer to <Work>, under the return address.
PushWork = $FD216B

;; Pushes the pointer to <BoxTop>, under the return address.
PushBox = $FD2170

;; Pushes the pointer to <MessageArgument>, under the return address.
PushMessageArgument = $FD2175

;; Pushes the pointer to <OtherTop>, under the return address.
PushOtherBox = $FD217A

;; Pushes the handle in <WorkRegion>, under the return address.
PushWorkRegion = $FD2180

;; Pushes the handle in <DesktopRegion>, under the return address.
PushDesktopRegion = $FD2187

;; Pushes the handle in <OtherRegion>, under the return address.
PushOtherRegion = $FD218E

;; Pushes a long word of the direct page, under the return address.
;; In: X = its place
PushPageLong = $FD2191

;; Pushes the handle of the clipping region of the Window Manager's port, under the return address.
PushClip = $FD219A

;; Pushes the handle of the visible region of that port, under the return address. Nothing calls this.
PushVisible = $FD219F

;; Makes a new region, whose handle is in <WorkRegion>. The one before goes to <OtherRegion>.
NewWorkRegion = $FD21AD

;; Makes a fixed block for the program.
;; In: A = the size
;; Out: A = the low word of the handle, X = its high word, carry = set for an error
NewWindowBlock = $FD21C5

;; Begins a call whose last parameter is the pointer to a window: makes the system busy, keeps the direct page on the
;; stack and loads the pointer to the window's record. <Subject> gets the long word before it, which not all of the
;; calls have.
;; In: A = the tool set's direct page
BeginWindowCall = $FD21CA

;; WindBootInit: does nothing. Some functions that the tool set doesn't have come here too.
;; Out: A = 0, carry = clear
WindBootInit = $FD21F4

;; Pushes a long word of the window's record, under the return address.
;; In: Y = the place of its high word
PushWindowLong = $FD21F9

;; Out: A = the low word of a program's pointer to the window, X = its high word
LoadWindowPointer = $FD2204

;; Changes a pointer to a window's record to the one that programs have.
;; In: A = its low word, X = its high word
;; Out: A = the low word of the pointer, X = its high word, or 0 for 0
ToWindowPointer = $FD2208

;; Loads the rectangle around the desktop's region to <BoxTop>.
LoadDesktopBox = $FD2215

;; Loads the rectangle around all of the window to <BoxTop>.
LoadWindowBox = $FD221B

;; Loads the rectangle around a region of the window to <BoxTop>.
;; In: Y = the place of its handle
LoadRegionBox = $FD221E

;; Is the window visible?
;; Out: zero = clear if it is, Y = <WINDOW_FRAME>
IsWindowVisible = $FD2248

;; Loads the rectangle around the window's content to <BoxTop>, with the content's height plus 1 in place of the
;; bottom, and the width plus 1 in place of the right side.
LoadContentSize = $FD2251

;; Goes to a routine in any bank.
;; In: A = the two low bytes of the address, X = the two high ones
CallRoutine = $FD2267

;; Has the port's origin be its first place.
ResetOrigin = $FD226E

;; The colors for windows without a color table: a black frame, a title in black on white, or white on black in the
;; active window, a white size box, and an information bar that is white and black.
StandardColors = $FD227C

;; A rectangle.
UnusedRectangle = $FD2286

;; The font of icons for a screen of 640 columns: the close box, a box while the mouse is in it, and the zoom box. As
;; QuickDraw II has its fonts, it is a header, the image of nine lines, and the tables of the places and of the
;; offsets and widths.
WideWindowIcons = $FD228E

;; The font of icons for a screen of 320 columns: the close box, a box while the mouse is in it, and the zoom box. As
;; QuickDraw II has its fonts, it is a header, the image of nine lines, and the tables of the places and of the
;; offsets and widths.
NarrowWindowIcons = $FD22FE

;; NewWindow2: makes a window from a template, and its controls. The caller's result is the pointer to the window.
;;
;; The title, the color table and the controls can be pointers, handles or resources. The call copies a title
;; or a color table from a pointer or a handle, or detaches the resource, and the window frees it. The reference to the
;; controls goes to <TOOL_NEW_CONTROL2>.
;; Out: A = 0, or an error, carry = set for an error
NewWindow2 = $FD235C

;; The places in the template of three parameters of the call, and then where they are in the direct page.
ParameterPlaces = $FD24A0

;; Frees a part of the template if it is a handle.
;; In: Y = the place of its high word
FreePart = $FD24AC

;; Has the title and the color table be handles of their own, and puts the call's parameters in the template. The two
;; variables of the reference get the one to the controls' templates.
;; Out: carry = set for an error, Y = the error
LoadWindowTemplate = $FD24C1

;; Has the template be one with only a definition procedure: the call's.
StoreDefinition = $FD2665

;; Frees the region in <WorkRegion>.
DisposeWorkRegion = $FD2678

;; TaskMaster: gets the next event and does what the task record's mask has it do. The caller's result is the event
;; or what <FindWindow> found, or 0 if nothing is left to do.
;; In: A = the tool set's direct page
;; Out: A = 0, or an error, carry = set for an error
TaskMaster = $FD2684

.scope TaskMaster continued

;; Ends the call.
EndUpdate = $FD2790

.endscope


;; The bit of the task mask for each part from <FOUND_CONTENT> on, or 0 for none.
TaskMasks = $FD28AD

;; TaskMasterContent: follows the mouse in the controls of a window's content. Only <TaskMaster> calls it.
;; Out: A = 0, carry = clear
TaskMasterContent = $FD28BF

;; Pushes the long word <TASK_DATA> of the task record, under the return address: the pointer to the window.
PushTaskData = $FD29D9

;; Pushes the handle of the control in the task record, under the return address.
PushTaskControl = $FD29DF

;; TaskMasterKey: looks for a menu item with the key, and gives the key to a control if there is none. Only
;; <TaskMaster> calls it, and its direct page is the caller's.
;; Out: A = 0, carry = clear
TaskMasterKey = $FD29ED

;; TaskMasterDA: does what the task record's mask has it do for an event that a desk accessory has got, as
;; <TaskMaster>.
;; In: A = the tool set's direct page
;; Out: A = 0, or an error, carry = set for an error
TaskMasterDA = $FD2AC9

;; Loads the task record's data, the pointer to a window, to the variable for the window.
LoadTaskData = $FD2AD2

;; Has the program's routine draw a window's content, between <BeginUpdate> and <EndUpdate>. The routine gets the
;; program's direct page and data bank.
;; Out: A = 0, or <EVENT_UPDATE> if the window has no routine
DrawContent = $FD2AE0

;; Pushes the pointer to the window in the task record's data, under the return address.
PushTaskWindow = $FD2B2B

;; Has the user take a menu item, and does what is to be done for it.
;; Out: X = 0 for an item that is done, or what was found, as <FOUND_MENU_BAR>
TaskMenu = $FD2B39

;; Pushes the pointer to the first window, under the return address.
PushFrontWindow = $FD2C33

;; Draws a window's controls anew, if the task mask has <TASK_REDRAW>, and its frame doesn't have
;; <FRAME_CONTROLS_INDEPENDENT>.
RedrawControls = $FD2C48

;; Loads the pointer to the record of the window in the task record's data, or 0.
LoadTaskWindow = $FD2C74

;; Changes the value of a check box that the user has clicked, and has a radio button be the one that is on.
;; In: A = the low word of the control's handle, X = its high word
ChangeCheck = $FD2C90

;; Counts a click: 1 more than before, if it comes soon enough after the last one and near its place, and otherwise 1.
;; In: A = the low word of the pointer to the task record, X = its high word
CountClick = $FD2CE3

;; Copies a long word of the task record.
;; In: Y = its place, X = the place for it, plus 2
CopyTaskLong = $FD2D70

;; AlertWindow: shows an alert and waits for one of its buttons. The caller's result is the button's number, from 0
;; on.
;;
;; The alert's string starts with a digit for the size, or 0 and the rectangle, and one for the icon. The character
;; after that is between the text and the titles of the buttons, and between these.
;; Out: A = 0, or an error, carry = set for an error
AlertWindow = $FD2D80

;; Gives the number of the next character of the alert's string as a digit.
;; Out: A = the digit's number
NextDigit = $FD2F69

;; Gives the next character of the alert's string, and goes on to the one after it.
;; Out: A = the character
NextCharacter = $FD2F71

;; Calls <WindowGlobal> with the bits in A.
CallWindowGlobal = $FD2F7D

;; Draws what is in an alert: the icon, the text and the buttons.
DrawAlert = $FD2F88

;; Copies a part of the compiled text to a block of its own, with its length in front. <DrawAlert::TextTop> gets the
;; length too.
;; In: A = the size of the block
;; Out: carry = clear for the character that separates parts, and set for the last part
CopyPart = $FD31E5

;; Loads the pointer to the block in <AlertWindow::AlertBlock>.
LoadAlertPointer = $FD323E

;; Waits for the user to press one of the alert's buttons, or the Return key if there is a default button.
;; Out: A = the button's number
WaitForButton = $FD324A

;; The routine that draws an alert's content for the Window Manager: it does nothing.
DrawNothing = $FD32A5

;; Pushes the pointer to <AlertWindow::AlertBlock>, under the return address. Nothing calls this.
PushAlertBlock = $FD32A6

;; Pushes the pointer to the rectangle of the text, under the return address.
PushTextBox = $FD32AB

;; Pushes the pointer to the task record, under the return address.
PushEventRecord = $FD32B0

;; The heights of an alert for the digits 1 to 9, on a screen of 320 columns.
AlertHeights320 = $FD32C0

;; The ones on a screen of 640 columns.
AlertHeights640 = $FD32D2

;; The widths on a screen of 320 columns.
AlertWidths320 = $FD32E4

;; The ones on a screen of 640 columns.
AlertWidths640 = $FD32F6

;; The icons for the digits 2 to 6.
AlertIcons = $FD3308

;; Their heights.
IconHeights = $FD3312

;; The bytes of a line of each.
IconWidths = $FD331C

;; The icon that has the user stop: 18 lines of 12 bytes, with 2 dots in each for 320 columns, or 4 for 640.
StopIcon = $FD3326

;; The icon of a note: 18 lines of 12 bytes.
NoteIcon = $FD33FE

;; The icon that warns the user: 18 lines of 12 bytes.
CautionIcon = $FD34D6

;; That icon for a screen of 640 columns: 18 lines of 10 bytes.
WideCautionIcon = $FD35AE

;; The icon of a disk: 19 lines of 12 bytes.
DiskIcon = $FD3662

;; The icon of two disks: 20 lines of 14 bytes.
SwapDisksIcon = $FD3746

;; ErrorWindow: shows an alert for an error, with its string from the system's resource file, or with the string for
;; others, which gets the error's number. The caller's result is the button's number.
;;
;; For an error without a string of its own, the call then releases a resource that isn't loaded, and not the other
;; string. The carry is set also without an error. These are bugs of Apple's.
;; Out: A = 0, or an error, carry = set
ErrorWindow = $FD385E

;; CompileText: copies a text, with a standard string for # and a digit, and one of the program's for * and a digit.
;; The caller's result is the handle of the copy, or 0.
;; Out: A = 0, or an error, carry = set for an error
CompileText = $FD3942

;; Gives the next character of the text.
;; Out: A = the character, carry = set at the end
NextTextCharacter = $FD39EF

;; Gives the number of the digit that is next in the text.
;; Out: A = the number, or a character that isn't a digit, or 0 at the end, carry = clear for a digit
NextTextDigit = $FD39FE

;; Puts a character at the end of the copy, whose block gets larger when it is full.
;; In: A = the character
;; Out: carry = set for an error, A = the error
AppendCharacter = $FD3A18

;; Puts one of the program's strings at the end of the copy.
;; In: A = the string's number
;; Out: carry = set for an error, A = the error
AppendCustom = $FD3A4F

;; Puts a string that a 0 ends at the end of the copy.
;; Out: carry = set for an error, A = the error
AppendString = $FD3A7E

;; Loads the pointer to the copy.
LoadCopyPointer = $FD3A93

;; The standard strings for the digits 0 to 9.
StandardStrings = $FD3A9F

;; The string for the digit 0.
StringOk = $FD3AB3

;; The one for 1.
StringCancel = $FD3AB6

;; The one for 2.
StringYes = $FD3ABD

;; The one for 3.
StringNo = $FD3AC1

;; The one for 4.
StringTryAgain = $FD3AC4

;; The one for 5.
StringQuit = $FD3ACE

;; The one for 6. The last three digits have only its 0.
StringContinue = $FD3AD3

;; The end of that string, and the one for 7, 8 and 9.
StringNone = $FD3ADB

;; Handles a message to a title bar, as the definition procedure of a control: the caller pushes room for a long
;; result, the message, a long word and the control's handle, and the routine takes the last three away.
;; Out: carry = clear
TitleBarDefinition = $FD3ADC

;; The routines of a title bar's messages, from `MESSAGE_DRAW` on.
TitleBarMessages = $FD3B02

;; The message that draws the title bar, or one of its boxes.
DrawTitleBar = $FD3B1C

;; Makes a title that isn't wider than there is room for, in the tool set's block. It ends with the character for
;; three dots and a space, unless not one character has room.
;; In: A = the room
ShortenTitle = $FD3C91

;; Draws the close box or the zoom box.
;; In: A = <ICON_CLOSE> or <ICON_ZOOM>
DrawBox = $FD3D12

;; The message for a new title bar or another title: finds the column of the title, in the middle, but not over the
;; close box.
PlaceTitle = $FD3D66

;; The message that asks for the part at a place: the close box, the zoom box or the rest. Only the active window has
;; the two boxes.
HitTitleBar = $FD3D9F

;; The message for the size of the record.
BarRecordSize = $FD3DFA

;; Handles a message to an information bar, as <TitleBarDefinition> does.
;; Out: carry = clear
InfoBarDefinition = $FD3E00

;; The routines of an information bar's messages, from `MESSAGE_DRAW` on.
InfoBarMessages = $FD3E16

;; The message that draws the information bar: fills it, and has the program's routine draw in it, with the bar as the
;; port's visible region.
DrawInfoBarControl = $FD3E30

;; The message that asks for the part at a place: the information bar has only one.
HitInfoBar = $FD3ECB

;; Makes room for the variables of <TitleBarDefinition>, and loads the pointer to the tool set's block.
BeginBar = $FD3ED1

;; Loads the pointer to the control's record.
LoadBar = $FD3EEB

;; Loads the control's rectangle.
LoadBarBox = $FD3EF7

;; Loads the pointer to the window's color table, or to the one for windows without. A table with a handle gets
;; locked.
LoadBarColors = $FD3F08

;; Is to unlock the color table again, if it has a handle.
;;
;; The two words of the handle are exchanged, a bug of Apple's: the table stays locked, and bit 15 of a word at another
;; address is cleared.
UnlockBarColors = $FD3F41

;; Draws the rectangle of the bar with a frame in one color, and filled with another or a pattern.
;; In: A = the color of the frame, Y = that of the filling, with its kind in the high byte
DrawFilledBox = $FD3F77

;; Pushes a word with a color in all of its dots, under the return address.
;; In: A = the color, in bits 4 to 7
PushColor = $FD3FC7

;; Gives the pointer to the pattern for a filling.
;; In: Y = the color, with its kind in the high byte
;; Out: Y = the low word of the pointer, X = its high word
LoadPattern = $FD3FDB

;; Stores a word of the pattern's odd lines.
;; In: Y = its place
;; Out: Y = the place before it, carry = clear if that is before the pattern
StorePatternWord = $FD4062

;; Gives a word with a color in all of its dots.
;; In: A = the color, in bits 0 to 3
;; Out: A = the word
RepeatColor = $FD4070

;; Pushes the pointer to the rectangle of <TitleBarDefinition>, under the return address.
PushPartBox = $FD4081

;; Pushes a long word of the control's record, under the return address. Nothing calls this.
;; In: Y = the place of its high word
PushBarLong = $FD4087

;; Loads the rectangle of the zoom box.
LoadZoomPlace = $FD4092

;; Loads the rectangle of the close box.
LoadClosePlace = $FD40A7

;; The routines that load the rectangles of the boxes, for <ICON_CLOSE> and <ICON_ZOOM>.
BoxPlaces = $FD40C2

;; Gives a word with a color in all of its dots, as <RepeatColor>.
;; In: A = the color, in bits 0 to 3
;; Out: A = the word
RepeatTitleColor = $FD40C6

;; Pushes the width and the height of a line, under the return address.
PushLineSize = $FD40D7

;; Loads the size of a line.
;; Out: A = the width of an upright one, X = the height of the others
LoadLineSize = $FD40DF

;; Loads the pointer to the window's record from the control's.
LoadBarWindow = $FD40E8

;; The patterns of the colors 0 to 14, as QuickDraw II has them for 320 columns: 32 bytes each.
WindowPatterns = $FD40F6

;; The one of the color 15, which is white.
WhiteWindowPattern = $FD42D6

;; Pushes the pointer to the window's title, under the return address. A title with a handle gets locked.
PushTitle = $FD42F6

;; Unlocks the title again, if it has a handle.
UnlockTitle = $FD432E

;; Handles a message to a window, as the definition procedure that comes with the tool set. The caller pushes room for
;; a long result, the pointer to the tool set's block, the message, the pointer to the window's record and a long
;; word, and the routine takes the last four away.
;; Out: A = 0, or an error, or any number for a message that it doesn't know, carry = set if A isn't 0
WindowDefinition = $FD4352

;; The routines of the messages, from <WINDOW_MESSAGE_DRAW> on.
WindowMessages = $FD436D

;; The message that draws the frame, or a part of it.
DrawWindowFrame = $FD4383

;; The routines for the parts: all of the frame, the title bar with the close box or the zoom box highlighted or not,
;; and <DRAW_OTHER>.
FrameParts = $FD438A

;; Draws the frame and the controls that it has.
DrawWholeFrame = $FD4392

;; Has the close box be highlighted if the high word of the message's long word is negative, or not be any more.
DrawCloseBox = $FD43C1

;; Does the same for the zoom box.
DrawZoomBox = $FD43E2

;; Draws nothing: the frame has no other part.
DrawOtherPart = $FD43E7

;; The message that asks for the part at a place in the frame. The place is in the port's own coordinates.
HitWindowFrame = $FD43E9

;; The parts for the controls of the frame, by their kind.
FrameKindParts = $FD445A

;; The message for a new window: copies the parameters of <NewWindow> to its record.
InitializeWindow = $FD4464

;; The message that finds the window's regions, and makes the controls of its frame.
FindWindowRegions = $FD44A9

;; Stores the value of a new scroll bar also as the one that the content was scrolled to.
;; In: A = the low word of the control's handle, X = its high word
KeepBarValue = $FD477A

;; Copies a long word of the parameters to the window's record.
;; In: Y = its place, X = the place for its high word
CopyParameter = $FD4795

;; Stores the width of the window's title.
MeasureTitle = $FD47A5

;; The message for a window that goes away: frees the title and the color table if they have handles.
DisposeWindow = $FD47B9

;; Frees a handle in the window's record.
;; In: A = its high word with bit 31, Y = the place of that
DisposeLong = $FD47CF

;; The message that asks for the routine that draws the outline while the window is dragged: the usual one does.
;; Out: A = 0, X = 0
AnswerDrag = $FD47E0

;; The message to draw the outline while the window's size is dragged: the usual one does.
;; Out: A = 0, X = 0
AnswerGrow = $FD47E6

;; The message for the size of the record: gives the pointer to it with bit 31 if the parameters have one, after
;; clearing it. The size is what this definition procedure adds to the Window Manager's own part.
;; Out: A = the size, or the low word of the pointer, X = 0, or its high word, carry = set for an error, Y = the error
AnswerSize = $FD47EC

;; The message for the pointer to the window's rectangle: it is in the parameters.
;; Out: A = its low word, X = its high word
AnswerPosition = $FD482A

;; The message for the window to put it behind: it is in the parameters.
;; Out: A = the low word of the pointer, X = its high word
AnswerBehind = $FD4837

;; Loads the rectangle of the zoom box for a rectangle of the window. Nothing calls this.
LoadZoomBox = $FD4843

;; Loads the rectangle of the close box. Nothing calls this either.
LoadCloseBox = $FD4855

;; The message for a call: goes to its routine, with the call's long word in A and X. Calls of another kind, or with a
;; number that isn't known, do nothing.
;; Out: A = the low word of the result, X = its high word, carry = set for a number that isn't known, Y = 2 for that
HandleCall = $FD4870

;; The addresses of the routines less 1, for the calls from <FRAME_CALL_SET_ORIGIN_MASK> on.
FrameCallTable = $FD4890

;; <FRAME_CALL_SET_ORIGIN_MASK>.
;; In: A = the bits
StoreOriginMask = $FD48D4

;; <FRAME_CALL_SET_GROW_LIMITS>: a limit of 0 is for the greatest size that the desktop has room for.
;; In: A = the height, X = the width
StoreGrowLimits = $FD48DB

;; <FRAME_CALL_SET_SCROLL>.
;; In: A = the lines, X = the columns
StoreScroll = $FD48E4

;; <FRAME_CALL_SET_PAGE>.
;; In: A = the lines, X = the columns
StorePage = $FD48F0

;; <FRAME_CALL_SET_INFO_REFERENCE>.
;; In: A = the low word, X = the high word
StoreInfoReference = $FD48F5

;; <FRAME_CALL_SET_INFO_DRAW>.
;; In: A = the low word of the routine's address, X = its high word
StoreInfoDraw = $FD48FA

;; <FRAME_CALL_SET_ORIGIN>: scrolls the content to the origin, or only stores it if the word after the call's long word
;; is 0.
;; In: A = the line, X = the column
SetFrameOrigin = $FD4906

;; Scrolls the content to the origin in FirstLow and FirstHigh, and has the scroll bars show it.
ScrollTo = $FD4923

;; Finds a control of the frame.
;; In: A = its kind
;; Out: A = the low word of its handle, X = its high word, carry = set if the frame has none
FindFrameControl = $FD496A

;; Loads the pointer to the record of the control.
LoadFrameControl = $FD499C

;; <FRAME_CALL_SET_DATA_SIZE>: stores the size of the data, and has the scroll bars show it. It is at least what is
;; before the content's end now. Without a scroll bar for it, the height or the width isn't stored.
;; In: A = the height, X = the width
SetDataSizes = $FD49A8

;; Moves the content to another origin, and has the program's routine draw what comes in, with that as the port's
;; visible region. Without such a routine, it is drawn at the next update.
;;
;; The region isn't freed after the program's routine has drawn it, a bug of Apple's.
;; In: A = the line, X = the column
ScrollContent = $FD4A21

;; <FRAME_CALL_GET_ORIGIN_MASK>.
;; Out: A = the bits, X = 0
GiveOriginMask = $FD4B21

;; <FRAME_CALL_GET_GROW_LIMITS>.
;; Out: A = the height, X = the width
GiveGrowLimits = $FD4B2B

;; <FRAME_CALL_GET_SCROLL>.
;; Out: A = the lines, X = the columns
GiveScroll = $FD4B30

;; <FRAME_CALL_GET_PAGE>.
;; Out: A = the lines, X = the columns
GivePage = $FD4B35

;; <FRAME_CALL_GET_INFO_REFERENCE>.
;; Out: A = the low word, X = the high word
GiveInfoReference = $FD4B3A

;; <FRAME_CALL_GET_INFO_DRAW>.
;; Out: A = the low word of the routine's address, X = its high word
GiveInfoDraw = $FD4B3F

;; <FRAME_CALL_GET_ORIGIN>.
;; Out: A = the line, X = the column
GiveOrigin = $FD4B44

;; <FRAME_CALL_GET_TITLE>.
;; Out: A = the low word of the pointer or the handle, X = its high word
GiveTitle = $FD4B49

;; <FRAME_CALL_GET_COLORS>: gives the table for windows without one, if the window has none.
;; Out: A = the low word of the pointer or the handle, X = its high word
GiveColors = $FD4B4E

;; <FRAME_CALL_GET_DATA_SIZE>.
;; Out: A = the height, X = the width
GiveDataSize = $FD4B69

;; <FRAME_CALL_SET_ZOOM>: copies the rectangle. The window isn't zoomed any more.
;; In: A = the low word of the pointer to the rectangle, X = its high word
StoreZoom = $FD4B75

;; <FRAME_CALL_SET_TITLE>: frees the title before if it has a handle, stores the new one, and draws the title bar and
;; the information bar.
;; In: A = the low word of the pointer or the handle, X = its high word
StoreTitle = $FD4B97

;; <FRAME_CALL_SET_COLORS>: frees the table before if it has a handle, and stores the new one. 0 is for the usual
;; colors.
;; In: A = the low word of the pointer or the handle, X = its high word
StoreColors = $FD4BFF

;; The usual colors, as <StandardColors> has them.
UsualColors = $FD4C31

;; <FRAME_CALL_SET_FRAME>.
;; In: A = the bits
StoreFrame = $FD4C3B

;; <FRAME_CALL_GET_ZOOM>.
;; Out: A = the low word of the pointer to the rectangle, X = its high word
GiveZoom = $FD4C41

;; <FRAME_CALL_GET_FRAME>.
;; Out: A = the bits
GiveFrame = $FD4C4D

;; <FRAME_CALL_GET_INFO_BOX>: stores the rectangle of the information bar without its frame, or an empty one.
;; In: A = the low word of the pointer to the place for it, X = its high word
;; Out: carry = set without an information bar
GiveInfoBox = $FD4C53

;; <FRAME_CALL_START_INFO>: has drawing go to the information bar, and stores its rectangle, which is empty if the
;; window isn't visible.
;; In: A = the low word of the pointer to the place for the rectangle, X = its high word
StartInfo = $FD4C9F

;; <FRAME_CALL_DRAW_INFO>: draws the information bar of a window that is visible.
DrawInfo = $FD4D12

;; The rectangle of a screen of 640 columns.
WholeScreen = $FD4D41

;; <FRAME_CALL_ZOOM>: gives the window its other size, and the origin that it had with that.
ZoomFrame = $FD4D49

;; Keeps the content's origin for when the window is not zoomed any more.
KeepZoomOrigin = $FD4D8D

;; Loads the rectangle for the zoom box to PartTop, and stores the one of the content now in its place.
ExchangeZoom = $FD4DA2

;; <FRAME_CALL_START_DRAWING>: has the window's port be the port, with the content's origin.
StartContent = $FD4DBD

;; <FRAME_CALL_MOVING>: a window that moves isn't zoomed any more. Gives its long word back.
WindowMoves = $FD4DE0

;; <FRAME_CALL_GROWING>: a window whose size the user drags isn't zoomed any more, and the zoom box gives it the size
;; from before.
ForgetZoom = $FD4DE8

;; Exchanges the content's origin and the one that was kept for the zoom box.
ExchangeOrigin = $FD4E00

;; <FRAME_CALL_RESIZING>: limits the new size, and has the origin or the size of the data fit it.
;; In: A = the low word of the pointer to the new height and width, X = its high word
;; Out: A = 1 if the origin is right for the size, and 0 if it was stored again
WindowResizes = $FD4E1F

;; <FRAME_CALL_TASK>: does what the user's click in a part of the window is for. The word after the call's long word is
;; the part, as <FindWindow> gives it.
;; In: A = the low word of the pointer to the task record, X = its high word
;; Out: A = the part for the program to handle, or 0, X = for 0 what was done
DoTask = $FD4ED5

;; The routines for the parts from <FOUND_CONTENT> on.
PartTasks = $FD4EF1

;; A click in the information bar: the program handles it. In a window that isn't active, it makes that active, unless
;; the task mask has <TASK_INFO>.
ClickInfo = $FD4F03

;; A click in the title bar: has the user drag the window.
DragByUser = $FD4F29

;; A click in the content: makes the window active, if it isn't. If it was, or the frame has <FRAME_QUICK_CONTENT>,
;; the program gets the click too.
ClickContent = $FD4F75

;; A click in the close box: follows the mouse. The program closes the window, if the button was released there.
ClickClose = $FD4F95

;; A click in the zoom box: follows the mouse, and zooms the window.
ClickZoom = $FD4FB7

;; A click in the size box: has the user drag the window's size, if the window was active.
ClickSizeBox = $FD4FDF

;; A click in another part of the frame: has the scroll bars scroll, if the window was active.
ClickFrame = $FD5012

;; Has the window of the click be the active one, if it isn't the first.
;; Out: carry = clear if it was the first
MakeActive = $FD507D

;; Pushes the pointer to the window of the click, under the return address.
PushClickedWindow = $FD50A4

;; Pushes the mouse's place, under the return address.
PushMouse = $FD50A9

;; Makes a place in two words that nothing uses one of the screen.
MakeGlobal = $FD50B7

;; Has drawing go to the window's frame.
StartFrame = $FD50C5

;; Has it not go there any more.
EndFrameCall = $FD50D1

;; The action procedure of the scroll bars: `TrackControl` calls it again and again while the button is down in an
;; arrow or a page, and once after the thumb was dragged. The direct page is that of the definition procedure's
;; variables.
ScrollAction = $FD50D9

;; The routines for the parts from 1 on: the thumb, three that do nothing, and the arrows and the pages.
ScrollParts = $FD512E

;; Scrolls for a part of the bar: the thumb, whose place the control's value has, comes in at the start, and the
;; others further down.
ScrollBarTo = $FD513E

;; Loads the pointer to the control's record.
LoadActionBar = $FD51FB

;; Handles a message to an alert, as <WindowDefinition> does for other windows.
;; Out: A = 0, or an error, carry = set for an error
AlertDefinition = $FD5211

;; The routines of the messages, from <WINDOW_MESSAGE_DRAW> on.
AlertMessages = $FD522C

;; The message that draws the frame: three frames, one in the other. The outer one is the thinnest.
DrawAlertFrame = $FD5242

;; The message that asks for the part at a place: the content, or a place to drag the alert at if that can be.
;; Out: A = the part
HitAlert = $FD52B4

;; The message for a new alert: copies the parameters of <NewWindow> to the window's record.
;; Out: carry = set for parameters of a wrong size, Y = the error
InitializeAlert = $FD52E4

;; The message that finds the window's regions.
FindAlertRegions = $FD531A

;; The message to draw the outline while the alert or its size is dragged: the usual one does.
;; Out: A = 0, X = 0
AnswerNothing = $FD535A

;; Loads the rectangle around a region of the window.
;; In: Y = the place of the region's handle
LoadHandleBox = $FD5360

;; Loads the rectangle around the desktop's region.
LoadDesktopRoom = $FD5369

;; Pushes the pointer to the rectangle in WholeTop, under the return address.
PushWhole = $FD53A7

;; Pushes the pointer to the message's long word, under the return address.
PushArgument = $FD53AC

;; Pushes the pointer to the rectangle in PartTop, under the return address.
PushPart = $FD53B1

;; Pushes a long word of the window's record, under the return address.
;; In: Y = the place of its high word
PushRecordLong = $FD53B7

;; Copies the rectangle in WholeTop to PartTop.
CopyWhole = $FD53C2

;; Loads the pointer to the window's color table, or to the one for windows without. A table with a handle gets
;; locked.
LoadFrameColors = $FD53CE

;; Is to unlock the color table again, if it has a handle.
;;
;; The two words of the handle are exchanged, a bug of Apple's: the table stays locked, and bit 15 of a word at another
;; address is cleared.
UnlockFrameColors = $FD5407

;; Has the pen draw in a color of the color table.
;; In: Y = the color's place: bits 4 to 7 of the byte there
SetFramePen = $FD543D

;; Draws the frame of the rectangle in PartTop.
DrawPartFrame = $FD5453

;; Pushes the pointer to the port, under the return address.
PushPort = $FD545E

;; Pushes the width and the height of a line, under the return address.
PushPenSize = $FD546E

;; Loads the size of a line.
;; Out: A = the width of an upright one, X = the height of the others
LoadPenSize = $FD5476

;; Loads the rectangle around all of the window to both rectangles.
LoadWholeWindow = $FD547F

;; Has the rectangle in PartTop start at the place 0, 0, as the frame's own port does, and copies it.
PutAtOrigin = $FD5488

;; Loads the rectangle of the content on the screen.
LoadContentPlace = $FD549D

;; Makes room for the variables of <WindowDefinition>.
BeginDefinition = $FD54D2

;; Moves the return address over the parameters, and returns with the error in Y.
EndDefinition = $FD54DD

;; Pushes the pointer to the window's title, under the return address. A title with a handle gets locked.
PushWindowTitle = $FD54F4

;; Unlocks the title again, if it has a handle.
UnlockWindowTitle = $FD5526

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

