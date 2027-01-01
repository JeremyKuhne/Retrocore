; rom: $6656-$9381 sha256=4abf9d1371aa0fe0711ee3f40e415af7f18b494264a2013305dc49e15645a2f5
; bank: $FC
; a16: $6742-$9365
; i16: $6754-$937C
; data: $6656-$6741
; data: $6A60-$6A67
; data: $6BB4-$709F
; data: $722D-$7260
; data: $7461-$7462
; data: $7E32-$7E51
; data: $8517-$8536
; data: $8A7F-$8A98
; data: $8CDB-$8CF4
; data: $8E25-$8E3E
; data: $91D4-$91ED
; data: $928F-$92A8
;; The names of the Apple IIgs's DialogManager, ROM 03, $6656-$9381
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu W65C816

;; The place of the bits for the window's frame.
WINDOW_FRAME = 2

;; The kind of the event for a window that must be drawn.
EVENT_UPDATE = 6

;; The kind of the event for a window that comes to the front or leaves it.
EVENT_ACTIVATE = 8

;; A button.
ITEM_BUTTON = 10

;; Asks for the size of the control's record.
MESSAGE_RECORD_SIZE = 12

;; Return.
KEY_RETURN = 13

;; A control of the program's: the description is its definition procedure.
ITEM_USER_CONTROL = 14

;; The number of the Toolbox's call NewHandle.
TOOL_NEW_HANDLE = 2306

;; The number of the Toolbox's call `SetWAP`.
TOOL_SET_WAP = 3329

;; The number of the Toolbox's call DisposeHandle.
TOOL_DISPOSE_HANDLE = 4098

;; The number of the Toolbox's call GetHandleSize.
TOOL_GET_HANDLE_SIZE = 6146

;; What <PageInUse> has while the tool set is active.
DIALOG_ACTIVE = 9032

;; The attribute of a block that can't be moved.
ATTRIBUTE_LOCKED = 32768

;; The bit of a filter's high word that has the default one run after it.
FILTER_AND_DEFAULT = 32768

;; The bank that the code runs in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = 16515072

.scope AdoptControl

;; The pointer to its record.
ControlPointer = $00

.endscope

.scope Alert

;; The pointer to the dialog.
Dialog = $00

.endscope

.scope BlinkCaret

;; The handle of the item's control.
ControlHandle = $00

.endscope

.scope DialogSelect

;; The pointer to the dialog.
Dialog = $00

.endscope

.scope DlgDelete

;; The handle of the item's control.
ControlHandle = $00

.endscope

.scope EditLineDefinition

;; The pointer to its record.
ControlPointer = $00

.endscope

.scope EnableDItem

;; The handle of the item's control.
ControlHandle = $00

.endscope

.scope FilterEvent

;; The handle of the item's control.
ControlHandle = $00

.endscope

.scope FindDItem

;; The handle of the item's control.
ControlHandle = $00

.endscope

.scope FindNextLine

;; The pointer to its record.
ControlPointer = $00

.endscope

.scope GetControlDItem

;; The handle of the item's control.
ControlHandle = $00

.endscope

.scope GetDItemBox

;; The handle of the item's control.
ControlHandle = $00

.endscope

.scope GetFirstDItem

;; The handle of the item's control.
ControlHandle = $00

.endscope

.scope GetIText

;; The handle of the item's control.
ControlHandle = $00

.endscope

.scope GetItemWord

;; The handle of the item's control.
ControlHandle = $00

.endscope

.scope GetNextDItem

;; The handle of the item's control.
ControlHandle = $00

.endscope

.scope GetPageWord

;; The pointer to the direct page.
Page = $00

.endscope

.scope IconDefinition

;; The pointer to its record.
ControlPointer = $00

.endscope

.scope InsertParameters

;; The pointer to the tool set's direct page.
Page = $00

.endscope

.scope IsDialogEvent

;; The pointer to the window of a click.
ClickedWindow = $00

.endscope

.scope LongTextDefinition

;; The pointer to its record.
ControlPointer = $00

.endscope

.scope MakeDialog

;; The handle of the dialog's record.
RecordHandle = $00

.endscope

.scope MakeFromTemplate

;; The pointer to the dialog.
NewDialog = $00

.endscope

.scope ModalDialog2

;; The pointer to the tool set's direct page.
Page = $00

.endscope

.scope ModalDialog

;; The record of an event.
EventRecord = $00

.endscope

.scope NewDItem

;; The handle of the item's control.
ControlHandle = $00

.endscope

.scope ParamText

;; The pointer to the tool set's direct page.
Page = $00

.endscope

.scope RemoveDItem

;; The pointer to the program's port.
KeptPort = $00

.endscope

.scope ScrollItem

;; The pointer to its record.
ControlPointer = $00

.endscope

.scope SelectIText

;; The handle of the control that had the caret.
FormerHandle = $00

.endscope

.scope SetDItemBox

;; The handle of the item's control.
ControlHandle = $00

.endscope

.scope SetDItemValue

;; The handle of the item's control.
ControlHandle = $00

.endscope

.scope SetDefButton

;; The handle of the former button's control, or 0.
FormerHandle = $00

.endscope

.scope SetIText

;; The handle of the item's control.
ControlHandle = $00

.endscope

.scope SetItemWord

;; The handle of the item's control.
ControlHandle = $00

.endscope

.scope SetPageLong

;; The pointer to the direct page.
Page = $00

.endscope

.scope TextDefinition

;; The pointer to its record.
ControlPointer = $00

.endscope

.scope UpdateDialog

;; The pointer to the program's port.
KeptPort = $00

.endscope

.scope UserItemDefinition

;; The pointer to its record.
ControlPointer = $00

.endscope

.scope Alert continued

;; The item's template on the stack: its number.
IconNumber = $01

;; Its rectangle.
IconRectangle = $03

.endscope

.scope Beep

;; The number of times.
Count = $03

.endscope

.scope BlinkCaret continued

;; The pointer to its record.
ControlPointer = $04

.endscope

.scope DialogSelect continued

;; 1 if the window in front is a modeless dialog.
IsDialog = $04

.endscope

.scope DlgDelete continued

;; The pointer to its record.
ControlPointer = $04

.endscope

.scope EditLineDefinition continued

;; The control's rectangle.
Rectangle = $04

.endscope

.scope EnableDItem continued

;; The pointer to its record.
ControlPointer = $04

.endscope

.scope FilterEvent continued

;; The pointer to its record.
ControlPointer = $04

.endscope

.scope FindDItem continued

;; The pointer to its record.
ControlPointer = $04

.endscope

.scope GetControlDItem continued

;; The pointer to its record.
ControlPointer = $04

.endscope

.scope GetDItemBox continued

;; The pointer to its record.
ControlPointer = $04

.endscope

.scope GetFirstDItem continued

;; The pointer to its record.
ControlPointer = $04

.endscope

.scope GetIText continued

;; The pointer to its record.
ControlPointer = $04

.endscope

.scope GetItemWord continued

;; The pointer to its record.
ControlPointer = $04

.endscope

.scope GetNextDItem continued

;; The pointer to its record.
ControlPointer = $04

.endscope

.scope IconDefinition continued

;; The control's rectangle.
Rectangle = $04

.endscope

.scope InsertParameters continued

;; The handle of the copy.
CopyHandle = $04

.endscope

.scope IsDialogEvent continued

;; The pointer to the window in front.
FrontPointer = $04

.endscope

.scope LongTextDefinition continued

;; The control's rectangle.
Rectangle = $04

.endscope

.scope MakeDialog continued

;; The pointer to it.
Record = $04

.endscope

.scope MakeFromTemplate continued

;; The pointer to the pointer to the next item's template. A pointer of 0 ends the list.
Items = $04

.endscope

.scope NewDItem continued

;; The pointer to its record.
ControlPointer = $04

.endscope

.scope RemoveDItem continued

;; The handle of the item's control.
ControlHandle = $04

.endscope

.scope ScrollItem continued

;; The program's action procedure, or 0.
ScrollAction = $04

.endscope

.scope SelectIText continued

;; The handle of the item's control.
ControlHandle = $04

.endscope

.scope SetDItemBox continued

;; The pointer to its record.
ControlPointer = $04

.endscope

.scope SetDefButton continued

;; The handle of the item's control.
ControlHandle = $04

.endscope

.scope SetIText continued

;; The pointer to its record.
ControlPointer = $04

.endscope

.scope SetItemWord continued

;; The pointer to its record.
ControlPointer = $04

.endscope

.scope TextDefinition continued

;; The control's rectangle.
Rectangle = $04

.endscope

.scope UpdateDialog continued

;; The handle of a region with the port's clip region.
KeptClip = $04

.endscope

.scope ShowDItem

;; Not 0 to show the item.
Show = $05

.endscope

.scope CloseDialog

;; The pointer to the dialog.
Dialog = $06

.endscope

.scope DefaultFilter

;; The pointer to the place for the item's number.
ItemPointer = $06

.endscope

.scope DialogSelect continued

;; The handle of the item's control.
ControlHandle = $06

.endscope

.scope DialogStartUp

;; The program's user ID, in the direct page on the stack.
ProgramUser = $06

.endscope

.scope DrawDialog

;; The pointer to the dialog.
Dialog = $06

.endscope

.scope GetDItemValue

;; The item's number.
Number = $06

.endscope

.scope GetDefButton

;; The pointer to the dialog.
Dialog = $06

.endscope

.scope GetNewDItem

;; The pointer to the template.
Template = $06

.endscope

.scope GetNewModalDialog

;; The pointer to the template.
Template = $06

.endscope

.scope NewModalDialog

;; The long word for the program.
Reference = $06

.endscope

.scope NewModelessDialog

;; The pointer to the rectangle of the window when it is zoomed.
Zoom = $06

.endscope

.scope ShowDItem continued

;; The item's number.
Number = $06

.endscope

.scope CheckKind

;; The kind.
Kind = $07

.endscope

.scope DialogStatus

;; Not 0 if the tool set is active.
Result = $07

.endscope

.scope DialogVersion

;; The version.
Result = $07

.endscope

.scope FindNextLine continued

;; The handle of the item's control.
ControlHandle = $07

.endscope

.scope GetDItemValue continued

;; The pointer to the dialog.
Dialog = $08

.endscope

.scope GetIText continued

;; The pointer to a text that the user can't edit.
TextPointer = $08

.endscope

.scope InsertParameters continued

;; The place of the next character.
Place = $08

.endscope

.scope MakeDialog continued

;; The pointer to the dialog.
Dialog = $08

.endscope

.scope NewDItem continued

;; The item's type without bit 15.
PlainType = $08

.endscope

.scope SelectIText continued

;; The pointer to its record.
ControlPointer = $08

.endscope

.scope SetDefButton continued

;; The pointer to its record.
ControlPointer = $08

.endscope

.scope SetIText continued

;; The handle of the edit record.
EditHandle = $08

.endscope

.scope ShowDItem continued

;; The pointer to the dialog.
Dialog = $08

.endscope

.scope CheckKind continued

;; The pointer to the dialog.
Dialog = $09

.endscope

.scope AdoptControl continued

;; The item's number.
Number = $0A

.endscope

.scope DefaultFilter continued

;; The pointer to the event's record.
EventPointer = $0A

.endscope

.scope DialogSelect continued

;; The pointer to its record.
ControlPointer = $0A

.endscope

.scope GetDefButton continued

;; The caller's result.
Result = $0A

.endscope

.scope GetNewDItem continued

;; The pointer to the dialog.
Dialog = $0A

.endscope

.scope GetNewModalDialog continued

;; The pointer to the dialog.
Result = $0A

.endscope

.scope GetPageWord continued

;; The caller's result.
Result = $0A

.endscope

.scope ModalDialog2 continued

;; The pointer to the program's routine for events, or 0.
Filter = $0A

.endscope

.scope NewDItem continued

;; The control's definition procedure.
Procedure = $0A

.endscope

.scope NewModalDialog continued

;; Not 0 for a dialog that is visible at once.
Visible = $0A

.endscope

.scope NewModelessDialog continued

;; The long word for the program.
Reference = $0A

.endscope

.scope ParamText continued

;; The pointers, the last one first.
Strings = $0A

.endscope

.scope SetPageLong continued

;; The long word.
Value = $0A

.endscope

.scope Alert continued

;; Its type.
IconType = $0B

.endscope

.scope BlinkCaret continued

;; The pointer to the dialog.
Dialog = $0B

.endscope

.scope FilterEvent continued

;; The pointer to the place for the item's number.
ItemPointer = $0B

.endscope

.scope FindNextLine continued

;; The pointer to the dialog.
Dialog = $0B

.endscope

.scope MakeFromTemplate continued

;; The offset in the template of the first pointer.
FirstItem = $0B

.endscope

.scope ScrollItem continued

;; The handle of the item's control.
ControlHandle = $0B

.endscope

.scope AdoptControl continued

;; The handle of the item's control.
ControlHandle = $0C

.endscope

.scope Alert continued

;; The pointer to the tool set's direct page.
Page = $0C

.endscope

.scope EditLineDefinition continued

;; The pointer to the dialog.
Dialog = $0C

.endscope

.scope GetDItemValue continued

;; The caller's result.
Result = $0C

.endscope

.scope GetIText continued

;; The handle of the edit record.
EditHandle = $0C

.endscope

.scope IconDefinition continued

;; The pointer to the dialog.
Dialog = $0C

.endscope

.scope InsertParameters continued

;; The pointer to a text of <ParamText>.
Inserted = $0C

.endscope

.scope LongTextDefinition continued

;; The pointer to the text.
TextPointer = $0C

.endscope

.scope MakeDialog continued

;; The pointer to the tool set's direct page.
Page = $0C

.endscope

.scope NewModalDialog continued

;; The pointer to the window's rectangle.
Position = $0C

.endscope

.scope SelectIText continued

;; The handle of the edit record.
EditHandle = $0C

.endscope

.scope SetIText continued

;; The pointer to the text after its length.
Characters = $0C

.endscope

.scope TextDefinition continued

;; The pointer to the text.
TextPointer = $0C

.endscope

.scope UserItemDefinition continued

;; The pointer to the dialog.
Dialog = $0C

.endscope

.scope Alert continued

;; Its handle.
IconDescription = $0D

.endscope

.scope MakeFromTemplate continued

;; The long word for the program.
Reference = $0D

.endscope

.scope DefaultFilter continued

;; The pointer to the dialog.
Dialog = $0E

.endscope

.scope DialogSelect continued

;; The part of the control.
Part = $0E

.endscope

.scope DlgDelete continued

;; The pointer to the dialog.
Dialog = $0E

.endscope

.scope EnableDItem continued

;; The item's number.
Number = $0E

.endscope

.scope FindDItem continued

;; The point.
Place = $0E

.endscope

.scope GetDItemBox continued

;; The pointer to the program's rectangle.
Box = $0E

.endscope

.scope GetFirstDItem continued

;; The pointer to the dialog.
Dialog = $0E

.endscope

.scope GetItemWord continued

;; The item's number.
Number = $0E

.endscope

.scope GetNextDItem continued

;; The item's number.
Number = $0E

.endscope

.scope IsDialogEvent continued

;; The pointer to the event's record.
EventRecord = $0E

.endscope

.scope ModalDialog2 continued

;; The number of the item.
Result = $0E

.endscope

.scope NewDItem continued

;; The pointer to the program's port.
KeptPort = $0E

.endscope

.scope NewModelessDialog continued

;; The bits for the window's frame.
Frame = $0E

.endscope

.scope RemoveDItem continued

;; The item's number.
Number = $0E

.endscope

.scope SetDItemBox continued

;; The pointer to the new rectangle.
Box = $0E

.endscope

.scope SetDItemValue continued

;; The item's number.
Number = $0E

.endscope

.scope SetItemWord continued

;; The item's number.
Number = $0E

.endscope

.scope UpdateDialog continued

;; The handle of the region.
Region = $0E

.endscope

.scope FilterEvent continued

;; The pointer to the event's record.
EventRecord = $0F

.endscope

.scope FindNextLine continued

;; The number of the item.
Result = $0F

.endscope

.scope IconDraw

;; The record of the icon's place in memory: the line's control byte.
IconMode = $0F

.endscope

.scope ScrollItem continued

;; The part of the scroll bar.
Part = $0F

.endscope

.scope Alert continued

;; The stage's byte.
Stage = $10

.endscope

.scope DialogSelect continued

;; The pointer to the program's port.
KeptPort = $10

.endscope

.scope EditLineDefinition continued

;; The handle of the edit record.
EditHandle = $10

.endscope

.scope EnableDItem continued

;; The pointer to the dialog.
Dialog = $10

.endscope

.scope GetControlDItem continued

;; The item's number.
Number = $10

.endscope

.scope GetIText continued

;; The pointer to it.
Edit = $10

.endscope

.scope GetItemWord continued

;; The pointer to the dialog.
Dialog = $10

.endscope

.scope GetNextDItem continued

;; The pointer to the dialog.
Dialog = $10

.endscope

.scope IconDefinition continued

;; The handle of the icon.
IconHandle = $10

.endscope

.scope InsertParameters continued

;; Its length.
InsertedLength = $10

.endscope

.scope LongTextDefinition continued

;; Its length.
Length = $10

.endscope

.scope MakeDialog continued

;; The handle of the block with the window's parameters.
BlockHandle = $10

.endscope

.scope ModalDialog2 continued

;; The part of its control.
ResultPart = $10

.endscope

.scope ModalDialog continued

;; The pointer to the window of a click.
ClickedWindow = $10

.endscope

.scope NewModalDialog continued

;; The pointer to the dialog.
Result = $10

.endscope

.scope NewModelessDialog continued

;; The pointer to the window in front of it.
Behind = $10

.endscope

.scope RemoveDItem continued

;; The pointer to the dialog.
Dialog = $10

.endscope

.scope SetDItemValue continued

;; The pointer to the dialog.
Dialog = $10

.endscope

.scope SetItemWord continued

;; The pointer to the dialog.
Dialog = $10

.endscope

.scope TextDefinition continued

;; Its length.
Length = $10

.endscope

.scope UserItemDefinition continued

;; The pointer to the program's routine that draws it, or 0.
DrawProcedure = $10

.endscope

.scope Alert continued

;; Its value.
IconValue = $11

.endscope

.scope IconDraw continued

;; The pointer to the image.
IconImage = $11

.endscope

.scope MakeFromTemplate continued

;; Not 0 for a dialog that is visible at once.
Visible = $11

.endscope

.scope Alert continued

;; The number of the icon, or 0.
Icon = $12

.endscope

.scope DefaultFilter continued

;; Not 0 if the filter has given an item.
Result = $12

.endscope

.scope FindDItem continued

;; The pointer to the dialog.
Dialog = $12

.endscope

.scope GetControlDItem continued

;; The pointer to the dialog.
Dialog = $12

.endscope

.scope GetDItemBox continued

;; The item's number.
Number = $12

.endscope

.scope GetFirstDItem continued

;; The number, or 0.
Result = $12

.endscope

.scope InsertParameters continued

;; The bytes that the block has grown by.
Room = $12

.endscope

.scope IsDialogEvent continued

;; 1 for such an event, or 0.
Result = $12

.endscope

.scope NewDItem continued

;; The program's action procedure for a scroll bar, or 0.
ScrollAction = $12

.endscope

.scope SetDItemBox continued

;; The item's number.
Number = $12

.endscope

.scope SetDefButton continued

;; The pointer to the dialog.
Dialog = $12

.endscope

.scope UpdateDialog continued

;; The pointer to the dialog.
Dialog = $12

.endscope

.scope Alert continued

;; Its flags.
IconFlags = $13

.endscope

.scope FilterEvent continued

;; The pointer to the dialog.
Dialog = $13

.endscope

.scope MakeFromTemplate continued

;; The pointer to the template, which starts with the rectangle.
Template = $13

.endscope

.scope Alert continued

;; The pointer to what the icon's item has as a handle.
IconPlace = $14

.endscope

.scope EditLineDefinition continued

;; The pointer to the text to start with.
TextPointer = $14

.endscope

.scope GetDItemBox continued

;; The pointer to the dialog.
Dialog = $14

.endscope

.scope GetIText continued

;; The handle of its text.
TextHandle = $14

.endscope

.scope GetItemWord continued

;; The caller's result.
Result = $14

.endscope

.scope GetNextDItem continued

;; The number, or 0 after the last item.
Result = $14

.endscope

.scope IconDefinition continued

;; The pointer to it.
Icon = $14

.endscope

.scope MakeDialog continued

;; The pointer to them.
Block = $14

.endscope

.scope ModalDialog continued

;; The pointer to the dialog.
Dialog = $14

.endscope

.scope NewModelessDialog continued

;; The pointer to the title.
Title = $14

.endscope

.scope SetDItemBox continued

;; The pointer to the dialog.
Dialog = $14

.endscope

.scope SetDItemValue continued

;; The new value.
Value = $14

.endscope

.scope SetItemWord continued

;; The word.
Value = $14

.endscope

.scope Alert continued

;; Its color table.
IconColors = $15

.endscope

.scope IconDraw continued

;; The bytes of a line.
IconRowBytes = $15

.endscope

.scope LongTextDefinition continued

;; The control's handle.
DefinedHandle = $15

.endscope

.scope TextDefinition continued

;; The control's handle.
DefinedHandle = $15

.endscope

.scope FindDItem continued

;; The number, or 0.
Result = $16

.endscope

.scope GetControlDItem continued

;; The handle, or 0.
Result = $16

.endscope

.scope NewDItem continued

;; The control's second parameter.
Parameter2 = $16

.endscope

.scope SelectIText continued

;; The end of the selection.
SelectionEnd = $16

.endscope

.scope SetDefButton continued

;; The number of the button.
Number = $16

.endscope

.scope SetIText continued

;; The pointer to the program's string.
String = $16

.endscope

.scope FilterEvent continued

;; Not 0 if the filter has given an item.
Result = $17

.endscope

.scope IconDraw continued

;; The rectangle.
IconBounds = $17

.endscope

.scope InsertParameters continued

;; The length of the text.
Length = $17

.endscope

.scope MakeFromTemplate continued

;; The pointer to the place for the pointer to the dialog.
ResultPointer = $17

.endscope

.scope UserItemDefinition continued

;; The control's handle.
DefinedHandle = $17

.endscope

.scope EditLineDefinition continued

;; The most characters, and later the text's length.
Length = $18

.endscope

.scope GetIText continued

;; The pointer to it.
EditedText = $18

.endscope

.scope ModalDialog continued

;; `FindWindow`'s code for the place of a click.
WindowPart = $18

.endscope

.scope NewDItem continued

;; The control's first parameter.
Parameter1 = $18

.endscope

.scope NewModelessDialog continued

;; The pointer to the window's rectangle.
Position = $18

.endscope

.scope SelectIText continued

;; Its start.
SelectionStart = $18

.endscope

.scope InsertParameters continued

;; The pointer to the text.
TextPointer = $19

.endscope

.scope LongTextDefinition continued

;; The message's parameter.
Parameter = $19

.endscope

.scope TextDefinition continued

;; The message's parameter.
Parameter = $19

.endscope

.scope DialogSelect continued

;; The pointer to the place for the item's number.
ItemPointer = $1A

.endscope

.scope EditLineDefinition continued

;; The handle of the line that had the caret.
FormerHandle = $1A

.endscope

.scope ModalDialog continued

;; The handle of the item's control.
ControlHandle = $1A

.endscope

.scope NewDItem continued

;; The pointer to the title of a control of the program's.
UserTitle = $1A

.endscope

.scope SelectIText continued

;; The item's number.
Number = $1A

.endscope

.scope SetIText continued

;; The item's number.
Number = $1A

.endscope

.scope IconDefinition continued

;; The control's handle.
DefinedHandle = $1B

.endscope

.scope MakeDialog continued

;; The pointer to the rectangle of the window when it is zoomed.
Zoom = $1B

.endscope

.scope UserItemDefinition continued

;; The message's parameter.
Parameter = $1B

.endscope

.scope NewModelessDialog continued

;; The pointer to the dialog.
Result = $1C

.endscope

.scope SelectIText continued

;; The pointer to the dialog.
Dialog = $1C

.endscope

.scope SetIText continued

;; The pointer to the dialog.
Dialog = $1C

.endscope

.scope InsertParameters continued

;; The length of the copy.
CopyLength = $1D

.endscope

.scope LongTextDefinition continued

;; The Control Manager's message.
Message = $1D

.endscope

.scope TextDefinition continued

;; The Control Manager's message.
Message = $1D

.endscope

.scope Alert continued

;; The pointer to the program's routine for events, or 0.
Filter = $1E

.endscope

.scope DialogSelect continued

;; The pointer to the place for the pointer to the dialog.
DialogPointer = $1E

.endscope

.scope EditLineDefinition continued

;; What <Apple2gsToolbox:GetFontInfo> stores: the lines above and below the base line, the width and the leading.
FontInfo = $1E

.endscope

.scope ModalDialog continued

;; The pointer to its record.
ControlPointer = $1E

.endscope

.scope IconDefinition continued

;; The message's parameter.
Parameter = $1F

.endscope

.scope InsertParameters continued

;; The pointer to the copy.
Copy = $1F

.endscope

.scope LongTextDefinition continued

;; The result for the Control Manager.
DefinitionResult = $1F

.endscope

.scope MakeDialog continued

;; The long word for the program.
Reference = $1F

.endscope

.scope TextDefinition continued

;; The result for the Control Manager.
DefinitionResult = $1F

.endscope

.scope UserItemDefinition continued

;; The Control Manager's message.
Message = $1F

;; The result for the Control Manager.
DefinitionResult = $21

.endscope

.scope Alert continued

;; The pointer to the template.
Template = $22

.endscope

.scope DialogSelect continued

;; The pointer to the event's record.
EventRecord = $22

.endscope

.scope GetIText continued

;; The pointer to the program's string.
String = $22

.endscope

.scope ModalDialog continued

;; The part of the control.
Part = $22

.endscope

.scope IconDefinition continued

;; The Control Manager's message.
Message = $23

.endscope

.scope MakeDialog continued

;; The bits for the window's frame.
Frame = $23

.endscope

.scope ModalDialog continued

;; The pointer to the tool set's direct page.
Page = $24

.endscope

.scope NewDItem continued

;; The pointer to the color table, or 0.
Colors = $24

.endscope

.scope IconDefinition continued

;; The result for the Control Manager.
DefinitionResult = $25

.endscope

.scope MakeDialog continued

;; The pointer to the window that is in front of it.
Behind = $25

.endscope

.scope Alert continued

;; The number of the item that ended the alert.
Result = $26

.endscope

.scope DialogSelect continued

;; Not 0 for an item that isn't disabled.
Result = $26

.endscope

.scope EditLineDefinition continued

;; The height of a line of text.
LineHeight = $26

.endscope

.scope GetIText continued

;; The item's number.
Number = $26

.endscope

.scope EditLineDefinition continued

;; The rectangle of the text.
TextRectangle = $28

.endscope

.scope GetIText continued

;; The pointer to the dialog.
Dialog = $28

.endscope

.scope ModalDialog continued

;; The pointer to the program's port.
KeptPort = $28

.endscope

.scope NewDItem continued

;; The item's flags.
Flags = $28

.endscope

.scope MakeDialog continued

;; The pointer to the window's definition procedure, or 0.
FrameProcedure = $29

.endscope

.scope NewDItem continued

;; The item's value.
Value = $2A

;; The item's text, or whatever its type needs.
Description = $2C

.endscope

.scope MakeDialog continued

;; The pointer to the title.
Title = $2D

.endscope

.scope NewDItem continued

;; The item's type.
Type = $30

.endscope

.scope MakeDialog continued

;; The pointer to the window's rectangle.
Position = $31

.endscope

.scope ModalDialog continued

;; The pointer to the program's routine for events, or 0. With <FILTER_AND_DEFAULT>, the default filter follows.
Filter = $32

.endscope

.scope NewDItem continued

;; The pointer to the item's rectangle.
Rectangle = $32

.endscope

.scope EditLineDefinition continued

;; The control's handle.
DefinedHandle = $33

.endscope

.scope MakeDialog continued

;; The pointer to the place for the pointer to the dialog.
ResultPointer = $35

.endscope

.scope ModalDialog continued

;; The number of the item.
Result = $36

.endscope

.scope NewDItem continued

;; The item's number.
Number = $36

.endscope

.scope EditLineDefinition continued

;; The message's parameter.
Parameter = $37

.endscope

.scope NewDItem continued

;; The pointer to the dialog.
Dialog = $38

.endscope

.scope EditLineDefinition continued

;; The Control Manager's message.
Message = $3B

;; The result for the Control Manager.
DefinitionResult = $3D

.endscope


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

;; The handle of the block with the parameters for `NewWindow`, and an icon's handle.
PageBlockHandle = $A2

;; The pointer to that block.
PageBlock = $A6

;; The pointer to what an alert uses as an icon's handle.
PageIconPlace = $AA

;; The vector that goes to a function of a system tool set. A program calls it with the function's number in X, whose
;; low byte is the tool set's.
ToolDispatcher = $E10000

;; The functions of the tool set, for the Tool Locator: the count and the address before each.
DialogFunctions = $FC6656

;; DialogBootInit: does nothing.
;; Out: A = 0, carry = clear
DialogBootInit = $FC6742

;; DialogStartUp: takes the Control Manager's direct page, and makes the block for windows' parameters.
;; In: A = the tool set's work area, 0 if it hasn't started
;; Out: A = the error or 0, carry = set for an error
DialogStartUp = $FC6747

;; ErrorSound: stores the pointer to the program's routine that beeps for alerts, or 0 for the usual beep.
;; In: A = the direct page
;; Out: A = 0, carry = clear
ErrorSound = $FC67CF

;; SetDAFont: stores the handle of the font for dialogs, or 0.
;; In: A = the direct page
;; Out: A = 0, carry = clear
SetDAFont = $FC67D5

;; DialogVersion: puts the version in the caller's result: 3.0.
;; Out: A = 0, carry = clear
DialogVersion = $FC67DB

;; DialogShutDown: disposes of the block for windows' parameters.
;; In: A = the tool set's work area, 0 if it hasn't started
;; Out: A = the error or 0, carry = set for an error
DialogShutDown = $FC67E5

;; DialogReset: shuts the tool set down if it is active.
;; In: A = the tool set's work area, 0 if it hasn't started
;; Out: A = 0, carry = clear
DialogReset = $FC6817

;; DialogStatus: puts $FFFF for true in the caller's result if the tool set is active, and 0 otherwise.
;; In: A = the tool set's work area, 0 if it hasn't started
;; Out: A = 0, carry = clear
DialogStatus = $FC6828

;; Makes a dialog's window, and has the dialog use the font of <SetDAFont>. The parameters are on the stack.
;; Out: A = the error or 0, carry = set for an error
MakeDialog = $FC6839

;; NewModalDialog: makes a modal dialog, whose window has an alert's frame and is in front.
;; Out: A = the error or 0, carry = set for an error
NewModalDialog = $FC69FC

;; A rectangle of zeros, for a window that can't be zoomed.
NoRectangle = $FC6A60

;; NewModelessDialog: makes a modeless dialog.
;; Out: A = the error or 0, carry = set for an error
NewModelessDialog = $FC6A68

;; CloseDialog: closes a dialog's window. The Window Manager disposes of its record and its controls.
;; Out: A = 0, carry = clear
CloseDialog = $FC6ACB

;; GetNewModalDialog: makes a modal dialog and its items from a template.
;; Out: A = the error or 0, carry = set for an error
GetNewModalDialog = $FC6AE7

;; Makes a modal dialog, and its items from a list of pointers to templates. The parameters are on the stack.
;; Out: A = the error or 0, carry = set for an error
MakeFromTemplate = $FC6B1F

;; The icons for a window with 320 pixels in a line: to stop, for a note, and to be careful.
Icons320 = $FC6BB4

;; The icons for 640 pixels.
Icons640 = $FC6BC0

;; A person who speaks: its rectangle and its image, with 4 bits for a pixel.
NoteIcon320 = $FC6BCC

;; A warning triangle.
CautionIcon320 = $FC6CAC

;; A hand.
StopIcon320 = $FC6D8C

;; A person who speaks, with 2 bits for a pixel.
NoteIcon640 = $FC6E6C

;; A warning triangle.
CautionIcon640 = $FC6F28

;; A hand.
StopIcon640 = $FC6FE4

;; StopAlert: shows an alert with a hand as its icon.
StopAlert = $FC70A0

;; NoteAlert: shows an alert with a person who speaks as its icon.
NoteAlert = $FC70A5

;; CautionAlert: shows an alert with a warning triangle as its icon.
CautionAlert = $FC70AA

;; Alert: shows an alert from a template, and has the user answer. An alert has four stages, for the first time it is
;; asked for in a row to the fourth, and each has a number of beeps, whether the alert shows at all, and which button
;; Return is for.
;; In: A = the direct page
;; Out: A = the error or 0, carry = set for an error
Alert = $FC70AF

;; GetAlertStage: puts the stage of the next alert, if it is the same, in the caller's result.
;; In: A = the direct page
;; Out: A = 0, carry = clear
GetAlertStage = $FC721D

;; ResetAlertStage: has the next alert start with its first stage.
;; In: A = the direct page
;; Out: A = 0, carry = clear
ResetAlertStage = $FC7223

;; The definition procedures of the items' controls, by the type from <ITEM_BUTTON> on. Those of the Control Manager
;; have a number in the high byte.
ItemProcedures = $FC722D

;; NewDItem: adds an item to a dialog, which is a control with the item's number and type as its reference value.
;; Out: A = the error or 0, carry = set for an error
NewDItem = $FC7261

;; The title of a control without one: a space.
EmptyTitle = $FC7461

;; Makes a control of the program's an item of its dialog, by storing a number and <ITEM_USER_CONTROL> in its
;; reference value. The documents don't have this call.
;; Out: A = 0, carry = clear
AdoptControl = $FC7463

;; RemoveDItem: takes an item away. If it is the text to edit, the next one gets the caret.
;; Out: A = the error or 0, carry = set for an error
RemoveDItem = $FC748F

;; GetNewDItem: adds an item to a dialog from a template.
;; Out: A = the error or 0, carry = set for an error
GetNewDItem = $FC7548

;; GetControlDItem: puts the handle of an item's control in the caller's result.
;; Out: A = the error or 0, carry = set for an error
GetControlDItem = $FC75A1

;; Puts a word of an item's control in the caller's result, and ends the call.
;; In: Y = the place of the word
;; Out: A = the error or 0, carry = set for an error
GetItemWord = $FC75FB

;; Stores the caller's word in an item's control, and ends the call.
;; In: Y = the place of the word
;; Out: A = the error or 0, carry = set for an error
SetItemWord = $FC763D

;; GetDItemType: puts the type of an item in the caller's result.
;; Out: A = the error or 0, carry = set for an error
GetDItemType = $FC767F

;; SetDItemType: changes the type of an item, but not its control.
;; Out: A = the error or 0, carry = set for an error
SetDItemType = $FC7685

;; GetDItemBox: puts an item's rectangle in the program's.
;; Out: A = the error or 0, carry = set for an error
GetDItemBox = $FC768B

;; SetDItemBox: changes an item's rectangle, and draws the item there.
;; Out: A = the error or 0, carry = set for an error
SetDItemBox = $FC76EB

;; GetFirstDItem: puts the number of a dialog's first item in the caller's result.
;; Out: A = the error or 0, carry = set for an error
GetFirstDItem = $FC7765

;; GetNextDItem: puts the number of the item after another in the caller's result.
;; Out: A = the error or 0, carry = set for an error
GetNextDItem = $FC77A6

;; GetDItemValue: puts the value of an item in the caller's result.
;; Out: A = the error or 0, carry = set for an error
GetDItemValue = $FC7808

;; SetDItemValue: changes the value of an item.
;; Out: A = the error or 0, carry = set for an error
SetDItemValue = $FC783E

;; GetDefButton: puts the number of the button that Return is for in the caller's result.
;; Out: A = 0, carry = clear
GetDefButton = $FC7878

;; SetDefButton: has Return be for another button, and changes the frames of both.
;; Out: A = the error or 0, carry = set for an error
SetDefButton = $FC7891

;; HideDItem: hides an item.
;; Out: A = the error or 0, carry = set for an error
HideDItem = $FC794E

;; ShowDItem: shows an item.
;; Out: A = the error or 0, carry = set for an error
ShowDItem = $FC7953

;; FindDItem: puts the number of the item at a point in the caller's result.
;; Out: A = 0, carry = clear
FindDItem = $FC7994

;; DisableDItem: has a click in an item not end the dialog.
;; Out: A = the error or 0, carry = set for an error
DisableDItem = $FC79DA

;; EnableDItem: has a click in an item end the dialog.
;; Out: A = the error or 0, carry = set for an error
EnableDItem = $FC79DF

;; GetIText: copies the text of an item, with its length before it, to the program's string.
;; Out: A = the error or 0, carry = set for an error
GetIText = $FC7A31

;; SetIText: changes the text of an item, and draws it. A text that the user can't edit stays the program's, and must
;; not go away.
;; Out: A = the error or 0, carry = set for an error
SetIText = $FC7AFD

;; SelectIText: has a line to edit get the caret or a selection.
;; Out: A = the error or 0, carry = set for an error
SelectIText = $FC7BB1

;; ParamText: stores the pointers to four strings that go into the texts of dialogs, in place of ^0 to ^3. A pointer
;; of 0 leaves the former one.
;; In: A = the direct page
;; Out: A = 0, carry = clear
ParamText = $FC7CC5

;; ModalDialog2: does what <ModalDialog> does, and gives the part of the control too.
;; In: A = the direct page
;; Out: A = the error or 0, carry = set for an error
ModalDialog2 = $FC7D15

;; ModalDialog: takes the events for the dialog in front until the user has clicked an item that isn't disabled or
;; typed in one, or a filter has given one.
;; In: A = the direct page
;; Out: A = the error or 0, carry = set for an error
ModalDialog = $FC7D55

;; Where <ModalDialog> goes for the kinds of events, from 0 to 15: a click, a key, a key that repeats, an update and
;; an activation have something to do.
ModalEvents = $FC7E32

;; Goes on with the next event, or ends <ModalDialog> with an item.
ModalGoOn = $FC7E52

;; Finds the item of a click and, but for texts, icons and what the program draws, follows the mouse's button in it.
ModalClick = $FC7E76

;; Gives a key to the line to edit with the caret. Tab moves the caret to the next line.
ModalKey = $FC7FAE

;; Draws the dialog.
ModalUpdate = $FC8058

;; Has the line to edit show or hide its caret, as the dialog comes to the front or leaves it.
ModalActivate = $FC8086

;; Ends the dialog with an item, unless it is disabled.
ModalItem = $FC80DF

;; Checks whether a window is a dialog of a kind. A dialog is known by the size of its record's block. The parameters
;; are on the stack.
;; Out: A = 0 for such a dialog and 1 otherwise, carry = set for another window
CheckKind = $FC8104

;; Has the caret of a dialog blink. The parameter is on the stack.
;; Out: A = the error or 0, carry = set for an error
BlinkCaret = $FC8160

;; The default filter: Return clicks the button that it is for, and Apple with X, C and V cuts, copies and pastes. The
;; parameters are on the stack, with room for the result.
;; A and the carry have no meaning.
FilterEvent = $FC81C0

;; Beeps. The number of times is on the stack.
;; Out: A = 0, carry = clear
Beep = $FC82EB

;; Finds the next line to edit after an item's, or the first one after the last. The parameters are on the stack, with
;; room for the result.
;; Out: A = 0, carry = clear
FindNextLine = $FC8319

;; DefaultFilter: runs the default filter for an event.
;; Out: A = 0, carry = clear
DefaultFilter = $FC838A

;; IsDialogEvent: puts 1 in the caller's result if an event is for a modeless dialog, or an update or an activation of
;; any dialog.
;; Out: A = 0, carry = clear
IsDialogEvent = $FC83C8

;; DialogSelect: does what an event for a modeless dialog needs, and gives the item that the user has clicked or typed
;; in.
;; Out: A = 0, carry = clear
DialogSelect = $FC8482

;; Where <DialogSelect> goes for the kinds of events, from 0 to 15: a click, a key, a key that repeats, an update and
;; an activation have something to do.
SelectEvents = $FC8517

;; Ends <DialogSelect>, with the program's port.
SelectEnd = $FC8537

;; Finds the item of a click, as <ModalClick> does.
SelectClick = $FC8560

;; Gives a key to the line to edit with the caret, as <ModalKey> does. With Apple down it reads the word at the start
;; of the record, so that the arrows don't get there.
SelectKey = $FC8688

;; Draws the dialog of the event.
SelectUpdate = $FC8743

;; Has the line to edit show or hide its caret, as the dialog comes to the front or leaves it.
SelectActivate = $FC877B

;; Puts the pointer to the event's window in the caller's place for the dialog.
StoreWindow = $FC87E4

;; Gives an item, unless it is disabled.
SelectItem = $FC87F7

;; DrawDialog: draws the items of a dialog.
;; Out: A = 0, carry = clear
DrawDialog = $FC881B

;; UpdateDialog: draws the items of a dialog within a region.
;; Out: A = the error or 0, carry = set for an error
UpdateDialog = $FC8837

;; DlgCut: cuts the selection of the line to edit.
;; Out: A = the error or 0, carry = set for an error
DlgCut = $FC88C9

;; DlgCopy: copies the selection of the line to edit.
;; Out: A = the error or 0, carry = set for an error
DlgCopy = $FC88CE

;; DlgPaste: pastes over the selection of the line to edit.
;; Out: A = the error or 0, carry = set for an error
DlgPaste = $FC88D3

;; DlgDelete: deletes the selection of the line to edit.
;; Out: A = the error or 0, carry = set for an error
DlgDelete = $FC88D8

;; Finds the handle of a window's record. The record starts 4 bytes before the window's pointer.
;; In: A = the low word of the pointer, Y = its high word
;; Out: A = the low word of the handle or 0, Y = its high word
FindRecord = $FC8939

;; Goes to a routine whose address is in A and X: it puts the address less one on the stack for the rtl.
;; In: A = the low word of the address, X = its two high bytes
CallPointer = $FC8952

;; Ends a call without parameters to take away.
;; In: A = the error, X = the bytes of the variables
;; Out: A = the error, carry = set for an error
EndWithoutWords = $FC8958

;; Ends a call with a parameter of a word.
;; In: A = the error, X = the bytes of the variables
;; Out: A = the error, carry = set for an error
EndWithWord = $FC8960

;; Ends a call with two words of parameters.
;; In: A = the error, X = the bytes of the variables
;; Out: A = the error, carry = set for an error
EndWithTwoWords = $FC8975

;; Ends a call with three words of parameters.
;; In: A = the error, X = the bytes of the variables
;; Out: A = the error, carry = set for an error
EndWithThreeWords = $FC898B

;; Ends a call with four words of parameters.
;; In: A = the error, X = the bytes of the variables
;; Out: A = the error, carry = set for an error
EndWithFourWords = $FC89A2

;; Ends a call with five words of parameters.
;; In: A = the error, X = the bytes of the variables
;; Out: A = the error, carry = set for an error
EndWithFiveWords = $FC89BA

;; Ends a definition procedure, with five words of parameters and one return address.
;; In: X = the bytes of the variables
EndDefinition = $FC89D3

;; Takes the variables away, with the kept direct page after them.
;; In: A = the error, X = the bytes of the variables
;; Out: Y = the error
DropVariables = $FC89E8

;; Stores the caller's long word in the tool set's direct page, and ends the call.
;; In: A = the direct page, Y = the place
;; Out: A = 0, carry = clear
SetPageLong = $FC89F9

;; Puts a word of the tool set's direct page in the caller's result, and ends the call.
;; In: A = the direct page, Y = the place
;; Out: A = 0, carry = clear
GetPageWord = $FC8A1C

;; The definition procedure of a text. The messages have the Control Manager's numbers. A message without a routine
;; gets the result 0. The parameters are on the stack.
TextDefinition = $FC8A39

;; Where <TextDefinition> goes for the messages from 0 on: to draw, to test for a click, for a new value and for the
;; record's size.
TextMessages = $FC8A7F

;; Ends <TextDefinition>.
TextDone = $FC8A99

;; Draws the text, with the texts of <ParamText> in it.
TextDraw = $FC8A9F

;; Gives the part of a click.
TextTest = $FC8B16

;; Gives the size of the control's record.
TextSize = $FC8B23

;; Makes a copy of a text, in a locked block, with the texts of <ParamText> in place of ^0 to ^3. If there is no room,
;; it gives the text itself. The parameters are on the stack, with room for the results.
;; A and the carry have no meaning, except for the error where there is no room.
InsertParameters = $FC8B30

;; The definition procedure of a long text, whose length is the item's value. The messages have the Control Manager's
;; numbers. A message without a routine gets the result 0. The parameters are on the stack.
LongTextDefinition = $FC8C95

;; Where <LongTextDefinition> goes for the messages from 0 on.
LongTextMessages = $FC8CDB

;; Ends <LongTextDefinition>.
LongTextDone = $FC8CF5

;; Draws the text, with the texts of <ParamText> in it.
LongTextDraw = $FC8CFB

;; Gives the part of a click.
LongTextTest = $FC8D7C

;; Gives the size of the control's record.
LongTextSize = $FC8DA0

;; The definition procedure of a line of text to edit. The messages have the Control Manager's numbers. A message
;; without a routine gets the result 0. The parameters are on the stack.
EditLineDefinition = $FC8DAD

;; Where <EditLineDefinition> goes for the messages from 0 on: to draw, to test for a click, for a new control and to
;; dispose of it, for a new value and for the record's size.
EditLineMessages = $FC8E25

;; Ends <EditLineDefinition>.
EditLineDone = $FC8E3F

;; Draws the frame, and has LineEdit draw the text.
EditLineDraw = $FC8E45

;; Gives the part of a click, and has the caret go to this line.
EditLineTest = $FC8EC3

;; Makes the edit record for a new control, with the text to start with.
EditLineMake = $FC8F6B

;; Disposes of the edit record, and has the dialog have no line with the caret if it was this one.
EditLineDispose = $FC9091

;; Gives the size of the control's record.
EditLineSize = $FC90CB

;; The action procedure of a dialog's scroll bar: while the button is down in a part of it, the program's action
;; procedure scrolls, and gives the new value. The parameters are on the stack.
ScrollItem = $FC90D8

;; The definition procedure of an item that the program draws. The messages have the Control Manager's numbers. A
;; message without a routine gets the result 0. The parameters are on the stack.
UserItemDefinition = $FC9178

;; Where <UserItemDefinition> goes for the messages from 0 on.
UserItemMessages = $FC91D4

;; Ends <UserItemDefinition>.
UserItemDone = $FC91EE

;; Has the program draw the item, with the dialog's pointer and the item's number on the stack.
UserItemDraw = $FC91F4

;; Gives the part of a click.
UserItemTest = $FC9221

;; Gives the size of the control's record.
UserItemSize = $FC922E

;; The definition procedure of an icon. The messages have the Control Manager's numbers. A message without a routine
;; gets the result 0. The parameters are on the stack.
IconDefinition = $FC923B

;; Where <IconDefinition> goes for the messages from 0 on.
IconMessages = $FC928F

;; Ends <IconDefinition>.
IconDone = $FC92A9

;; Draws the icon at the item's top left corner.
IconDraw = $FC92AF

;; Gives the part of a click.
IconTest = $FC9351

;; Gives the size of the control's record.
IconSize = $FC935E

;; Does nothing. The calls $2D15, $3015 and $3115 have it.
DialogReserved = $FC936B

;; The definition procedure of a picture does nothing.
PictureDefinition = $FC936C

;; Has text be black on white.
SetTextColors = $FC936D

