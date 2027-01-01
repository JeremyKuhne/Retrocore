; rom: $E701-$FAEA sha256=577049a0ae5fc99f3461f02310e82f3ef5ed307516e446ebb9346db35aeac23b
; bank: $FC
; a16: $E75D-$F4F0
; a16: $F546-$FAD7
; i16: $E793-$E8EB
; i16: $E9E1-$F076
; i16: $F0C5-$FAC4
; data: $E701-$E75C
; data: $F196-$F1C3
; data: $F2BA-$F2C9
; data: $F323-$F32C
; data: $F7E6-$F7F5
; data: $F92D-$F934
;; The names of the Apple IIgs's ListManager, ROM 03, $E701-$FAEA
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu W65C816

;; The place of the list's type: bit 0 is 1 for strings that a zero ends, and bit 1 where one member at most can be
;; selected.
LIST_RECORD_TYPE = 12

;; Asks for the size of the control's record.
MESSAGE_RECORD_SIZE = 12

;; A click doesn't select inactive members. The *Toolbox Reference* doesn't have this bit, but Apple's technical notes
;; do.
LIST_KEEPS_INACTIVE = 64

;; The member shows dimmed, and isn't highlighted when it is selected.
MEMBER_DISABLED = 64

;; The attribute of a block that can't be moved.
ATTRIBUTE_LOCKED = 32768

;; Finds the selected member after another, and has it be not selected.
MESSAGE_NEXT_MEMBER = 32768

;; Takes the program's list record again.
MESSAGE_NEW_LIST = 32769

;; Draws one member, or all of them.
MESSAGE_DRAW_MEMBER = 32770

;; The bank that the code runs in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = 16515072

.scope ListDefinition

;; The kind of the last event.
EventKind = $01

.endscope

.scope NewList2

;; The handle of the list's scroll bar, then the pointer to its record.
ScrollBar = $01

.endscope

.scope ReadInvisible

;; The handle, then the pointer to the control's record.
Record = $01

.endscope

.scope ScrollAction

;; The pointer to the scroll bar's record.
Bar = $01

.endscope

.scope SelectMember2

;; The pointer to the member, then to the control's record.
Pointer = $01

.endscope

.scope SelectMember

;; The pointer to a member, to count them.
Pointer = $01

.endscope

.scope SortList2

;; The bytes of a member's record.
MemberSize = $01

.endscope

.scope SortList

;; The bytes of a member's record.
MemberSize = $01

.endscope

.scope ToggleControl

;; The handle, then the pointer to the control's record.
Record = $01

.endscope

.scope ToggleListControl

;; The control's handle, then the pointer to its record.
Record = $01

.endscope

.scope ToggleListRecord

;; The pointer to the list record, then to the control's record.
Record = $01

.endscope

.scope ToggleVisible

;; The handle, then the pointer to the control's record.
Record = $01

.endscope

.scope ListDefinition continued

;; The port's font flags, to put them back.
FontFlags = $03

.endscope

.scope MemberNumber

;; The pointer to the members.
MembersPointer = $03

.endscope

.scope SortList2 continued

;; 1 for strings that a zero ends.
StringsEnd = $03

.endscope

.scope SortList continued

;; 1 for strings that a zero ends.
StringsEnd = $03

.endscope

.scope ListDefinition continued

;; 1 for strings that a zero ends.
StringsEnd = $05

.endscope

.scope LockMembers

;; The kind of the reference.
Kind = $05

.endscope

.scope MemberAddress

;; The handle, then the pointer to the control's record.
ControlPointer = $05

.endscope

.scope NewList2 continued

;; The pointer to the control's record.
ControlPointer = $05

.endscope

.scope SortList2 continued

;; The members to place.
Left = $05

.endscope

.scope SortList continued

;; The members to place.
Left = $05

.endscope

.scope UnlockMembers

;; The kind of the reference.
Kind = $05

.endscope

.scope ListDefinition continued

;; The pointer to the members.
MembersPointer = $07

.endscope

.scope LockMembers continued

;; The reference: a pointer, a handle or a resource's number.
Reference = $07

.endscope

.scope UnlockMembers continued

;; The reference: a pointer, a handle or a resource's number.
Reference = $07

.endscope

.scope CallForControl

;; The control's handle.
ControlHandle = $09

.endscope

.scope CallForRecord

;; The pointer to the list record.
ListPointer = $09

.endscope

.scope CreateList

;; The pointer to the list record.
ListPointer = $09

.endscope

.scope DrawMember2

;; The control's handle.
ControlHandle = $09

.endscope

.scope DrawMember

;; The pointer to the list record.
ListPointer = $09

.endscope

.scope MemberAddress continued

;; The member's number, from 1.
Number = $09

.endscope

.scope MemberNumber continued

;; The handle, then the pointer to the control's record.
ControlPointer = $09

.endscope

.scope NewList

;; The pointer to the list record.
ListPointer = $09

.endscope

.scope NextMember2

;; The control's handle.
ControlHandle = $09

.endscope

.scope NextMember

;; The pointer to the list record.
ListPointer = $09

.endscope

.scope ResetMember2

;; The control's handle.
ControlHandle = $09

.endscope

.scope ResetMember

;; The pointer to the list record.
ListPointer = $09

.endscope

.scope ScrollAction continued

;; The scroll bar's handle.
BarHandle = $0A

.endscope

.scope ListDefinition continued

;; The port's text mode, to put it back.
TextMode = $0B

.endscope

.scope LockMembers continued

;; The pointer to the members.
Result = $0B

.endscope

.scope MemberAddress continued

;; The pointer to the member.
Result = $0B

.endscope

.scope SortList2 continued

;; The pointer to the byte a member's size before the members, to move them up.
MembersBefore = $0B

.endscope

.scope SortList continued

;; The pointer to the byte a member's size before the members, to move them up.
MembersBefore = $0B

.endscope

.scope CreateList continued

;; The pointer to the window.
WindowPointer = $0D

.endscope

.scope DrawMember2 continued

;; The member's number.
Number = $0D

.endscope

.scope DrawMember continued

;; The pointer to the member.
MemberPointer = $0D

.endscope

.scope ListDefinition continued

;; The number of the first member that shows.
First = $0D

.endscope

.scope MemberNumber continued

;; The pointer to the member, of which the low word is enough.
MemberPointer = $0D

.endscope

.scope NewList continued

;; The pointer to the member to select.
MemberPointer = $0D

.endscope

.scope NextMember2 continued

;; The pointer to the member that was found, over the number and the result.
Found = $0D

;; The number of the member to start after.
Number = $0D

.endscope

.scope NextMember continued

;; The pointer to the member to start after.
MemberPointer = $0D

.endscope

.scope ResetMember2 continued

;; The member's number.
Result = $0D

.endscope

.scope ResetMember continued

;; The pointer to the member.
Result = $0D

.endscope

.scope SelectMember2 continued

;; The control's handle.
ControlHandle = $0D

.endscope

.scope SelectMember continued

;; The pointer to the list record.
ListPointer = $0D

.endscope

.scope ScrollAction continued

;; The part of the scroll bar.
Part = $0E

.endscope

.scope ListDefinition continued

;; The number of members that show at once.
View = $0F

.endscope

.scope NextMember2 continued

;; The number of the member that was found.
Result = $0F

.endscope

.scope SortList2 continued

;; The pointer to the string of the member to place.
MovedText = $0F

.endscope

.scope SortList continued

;; The pointer to the string of the member to place.
MovedText = $0F

.endscope

.scope CreateList continued

;; The control's handle.
Result = $11

.endscope

.scope ListDefinition continued

;; The number of members.
Count = $11

.endscope

.scope MemberNumber continued

;; The size of a member's record, then the member's number.
Result = $11

.endscope

.scope NewList2 continued

;; The control's handle.
ControlHandle = $11

.endscope

.scope NextMember continued

;; The pointer to the member that was found.
Result = $11

.endscope

.scope SelectMember2 continued

;; The number of the member to select.
Number = $11

.endscope

.scope SelectMember continued

;; The pointer to the member to select.
MemberPointer = $11

.endscope

.scope ListDefinition continued

;; The height of a member in lines.
MemberHeight = $13

.endscope

.scope SortList2 continued

;; The pointer to the string of a member before it.
OtherText = $13

.endscope

.scope SortList continued

;; The pointer to the string of a member before it.
OtherText = $13

.endscope

.scope ListDefinition continued

;; The top of a rectangle: the list's, or a member's.
Top = $15

.endscope

.scope NewList2 continued

;; The number of members.
Count = $15

.endscope

.scope ListDefinition continued

;; Its left side.
Left = $17

.endscope

.scope NewList2 continued

;; The kind of the reference to the members.
Kind = $17

.endscope

.scope SortList2 continued

;; The pointer to the members.
MembersPointer = $17

.endscope

.scope SortList continued

;; The pointer to the members.
MembersPointer = $17

.endscope

.scope ListDefinition continued

;; Its bottom.
Bottom = $19

.endscope

.scope NewList2 continued

;; The reference to the members.
MembersPointer = $19

.endscope

.scope ListDefinition continued

;; Its right side.
Right = $1B

.endscope

.scope SortList2 continued

;; The place of the member to place.
Moved = $1B

.endscope

.scope SortList continued

;; The place of the member to place.
Moved = $1B

.endscope

.scope ListDefinition continued

;; The pointer to the control's record.
ControlPointer = $1D

.endscope

.scope NewList2 continued

;; The number of the first member that shows.
Start = $1D

.endscope

.scope SortList2 continued

;; The place of the member that it is compared with.
Other = $1D

.endscope

.scope SortList continued

;; The place of the member that it is compared with.
Other = $1D

.endscope

.scope NewList2 continued

;; The pointer to the program's routine that draws a member, or 0.
DrawRoutine = $1F

.endscope

.scope ListDefinition continued

;; The pointer to a member.
MemberPointer = $21

.endscope

.scope NotifyParts

;; The scroll bar's handle.
BarHandle = $21

.endscope

.scope SortList2 continued

;; The pointer to the control's record.
ControlPointer = $21

.endscope

.scope TakeListRecord

;; The scroll bar's handle.
BarHandle = $21

.endscope

.scope ListDefinition continued

;; The pointer to a member's string. Other routines have other pointers here.
TextPointer = $25

.endscope

.scope NotifyParts continued

;; The pointer to the scroll bar's record.
Bar = $25

.endscope

.scope SortList continued

;; The pointer to the list record.
ListPointer = $27

.endscope

.scope ListDefinition continued

;; The color of the frame.
FrameColor = $29

;; The color of the text of a member that isn't highlighted.
NormalText = $2B

.endscope

.scope SortList continued

;; The program's routine that compares two members, or 0.
Compare = $2B

.endscope

.scope ListDefinition continued

;; The color of the text of a member that is.
HighlightedText = $2D

.endscope

.scope SortList2 continued

;; The control's handle.
ControlHandle = $2E

.endscope

.scope ListDefinition continued

;; The color behind a member that isn't highlighted.
NormalBackground = $2F

;; The color behind a member that is.
HighlightedBackground = $31

.endscope

.scope SortList2 continued

;; The program's routine that compares two members, or 0.
Compare = $32

.endscope

.scope ListDefinition continued

;; The text's color in the port.
TextColor = $33

;; The background's color in the port.
BackgroundColor = $35

;; The byte before the routine for the way of selecting, for an rts.
SelectRoutine = $37

;; The number of the member under the mouse.
Clicked = $39

.endscope

.scope FindEnd

;; The member's number, in <ListDefinition::RangeStart>.
Number = $3B

.endscope

.scope ListDefinition continued

;; The first member to select, or $FFFF where the others stay as they are.
RangeStart = $3B

;; The last member to select, then the one after it.
RangeEnd = $3D

.endscope

.scope FindEnd continued

;; What to add for the next member, in <ListDefinition::Anchor>.
Step = $3F

.endscope

.scope ListDefinition continued

;; The end of the range that stays while the mouse moves.
Anchor = $3F

;; The handle of the region that has the port's clip region.
SavedClip = $41

;; The control's handle.
ControlHandle = $4A

.endscope

.scope InitializeList

;; The pointer to the template or the list record, the message's parameter.
Source = $4E

.endscope

.scope ListDefinition continued

;; The message's parameter: a value, a pointer, or the mouse's place.
Parameter = $4E

.endscope

.scope SetListValue

;; The number of the first member to show, the message's parameter.
NewValue = $4E

.endscope

.scope TakeListRecord continued

;; The pointer to the list record, the message's parameter.
ListPointer = $4E

.endscope

.scope FindMember

;; The number after the last member's.
NumberLimit = $50

.endscope

.scope SetListValue continued

;; The number of the one that shows now.
OldValue = $50

.endscope

.scope ListDefinition continued

;; The message.
Message = $52

;; The result.
Result = $54

.endscope


;; The keys that are down with a character: bit 7 for Apple, bit 6 for Option, and bit 0 for Shift.
KeyModifiers = $C025

;; The vector that goes to a function of a system tool set. A program calls it with the function's number in X, whose
;; low byte is the tool set's.
ToolDispatcher = $E10000

;; The functions of the tool set, for the Tool Locator: the count and the address before each.
ListFunctions = $FCE701

;; ListVersion: puts the version in the caller's result: 3.0.
;; Out: A = 0, carry = clear
ListVersion = $FCE75D

;; ListStatus: puts 2 for true in the caller's result, as the tool set is always active.
;; Out: A = 0, carry = clear
ListStatus = $FCE762

;; GetListDefProc: puts the address of <ListDefinition> in the caller's result.
;; Out: A = 0, carry = clear
GetListDefProc = $FCE76A

;; NewList: has a list's control take the program's list record again, selects a member and draws the list.
;; Out: A = 0, carry = clear
NewList = $FCE777

;; Changes whether a list's control and its scroll bar count as visible, without drawing anything.
;; In: A = the low word of the pointer to the list record, X = its high word
ToggleListRecord = $FCE7B5

;; Changes whether a control counts as visible, and leaves the pointer to its record in place of the direct page's
;; first four bytes.
;; In: A = the low word of the control's handle, X = its high word
ToggleControl = $FCE7DC

;; CreateList: makes a list's control from the program's list record, and puts its handle in the record and in the
;; caller's result.
;;
;; A record with 0 members to show at once gets as many as fit, and its rectangle then ends after the last of them.
;; Out: A = 0, carry = clear
CreateList = $FCE7F7

;; Ends a call, whose direct page is still pushed, and takes its parameters away under the two return addresses.
;; In: X = the bytes of the parameters
;; Out: A = 0, carry = clear
RemoveParameters = $FCE8AF

;; Ends a call without an error. The calls that start, end and reset the tool set do nothing else.
;; Out: A = 0, carry = clear
ReturnWithoutError = $FCE8C6

;; SortList: sorts the members of a list record, by their strings or with the program's routine. It is an insertion
;; sort: each member, from the second one on, moves back to its place among those before it.
;; Out: A = 0, carry = clear
SortList = $FCE8CB

;; Compares the member at <SortList::Moved> with the one at <SortList::Other>.
;;
;; The program's routine gets the pointers to the other member and to the moved one. A string comes before another
;; that starts with it.
;; Out: carry = set when the moved member stays after the other one
CompareMembers = $FCE972

;; Pushes the pointer to a member of <SortList>, under the return address.
;; In: A = the member's place
PushMember = $FCE9D4

;; Loads the pointer to the members of <SortList>.
;; Out: A = the low word, X = the high word
LoadMembers = $FCE9E1

;; ResetMember: finds the first selected member of a list record, has it be not selected, and puts its pointer or 0 in
;; the caller's result.
;; Out: A = 0, carry = clear
ResetMember = $FCE9F0

;; NextMember: finds the selected member after another, or the first one for 0, and puts its pointer or 0 in the
;; caller's result. The member stays selected.
;; Out: A = 0, carry = clear
NextMember = $FCEA07

;; DrawMember: draws a member of a list record, or all of them for 0.
;; Out: A = 0, carry = clear
DrawMember = $FCEA29

;; SelectMember: selects a member of a list record alone, and has the list show it.
;;
;; The call tests the middle two bytes of the pointer to see if there is a member.
;; Out: A = 0, carry = clear
SelectMember = $FCEA39

;; Has the reference to a list's members be a pointer, and locks the members' block.
;;
;; The caller pushes a long result, the reference and its kind, and the routine takes the last two away.
LockMembers = $FCEAFA

;; Unlocks the block of a list's members, unless the reference is a pointer.
;;
;; The caller pushes the reference and its kind, and the routine takes them away.
UnlockMembers = $FCEB45

;; Finds a member by its number.
;;
;; The caller pushes a long result, the number and the control's handle, and the routine takes the last two away. The
;; result is 0 for the number 0. The members' block stays locked until a message to the definition procedure ends.
MemberAddress = $FCEB87

;; Finds the number of a member.
;;
;; The caller pushes a word for the result, the pointer to the member and the control's handle, and the routine takes
;; the last two away.
MemberNumber = $FCEBF6

;; DrawMember2: draws a member of a list's control, or all of them for the number 0.
;; Out: A = 0, carry = clear
DrawMember2 = $FCEC5B

;; NextMember2: finds the selected member after another, or the first one for the number 0, and puts its number or 0
;; in the caller's result. The member stays selected, but for an inactive one.
;; Out: A = 0, carry = clear
NextMember2 = $FCEC7A

;; ResetMember2: finds the first selected member of a list's control, has it be not selected, and puts its number or 0
;; in the caller's result.
;; Out: A = 0, carry = clear
ResetMember2 = $FCECC1

;; SelectMember2: selects a member of a list's control alone, and has the list show it.
;; Out: A = 0, carry = clear
SelectMember2 = $FCECF1

;; NewList2: gives a list's control other members, another number of them, another first member to show and another
;; routine to draw them, and has the window's update draw the list. A word with all bits 1 leaves what the control
;; has, and so does a reference whose high word has them.
;; Out: A = 0, carry = clear
NewList2 = $FCED9A

;; Changes whether a list's control and its scroll bar count as visible, without drawing anything.
;; In: A = the low word of the control's handle, X = its high word
ToggleListControl = $FCEEA5

;; The same as <ToggleControl>, for <ToggleListControl>.
;; In: A = the low word of the control's handle, X = its high word
ToggleVisible = $FCEEC6

;; Reads whether a control counts as not visible.
;; In: A = the low word of the control's handle, X = its high word
;; Out: A = 0 for a visible control, or $80
ReadInvisible = $FCEEE1

;; SortList2: sorts the members of a list's control, by their strings or with the program's routine, as <SortList>
;; does.
;; Out: A = 0, carry = clear
SortList2 = $FCEEFE

;; Compares two members of <SortList2>, as <CompareMembers> does. The strings can be handles and resources too.
;; Out: carry = set when the moved member stays after the other one
CompareMembers2 = $FCEFDD

;; Pushes the pointer to a member of <SortList2>, under the return address.
;; In: A = the member's place
PushMember2 = $FCF0B3

;; Sends a message to the definition procedure of the list whose record's pointer is the caller's last parameter.
;; In: A = the message, X = the low word of the message's parameter, Y = its high word
;; Out: A = the low word of the result, X = its high word
CallForRecord = $FCF0C0

;; Sends a message to the definition procedure of the list whose control's handle is the caller's last parameter.
;; In: A = the message, X = the low word of the message's parameter, Y = its high word
;; Out: A = the low word of the result, X = its high word
CallForControl = $FCF0D7

;; Handles a message to a list's control, from the Control Manager or from the List Manager's own calls. The caller
;; pushes a long result, the message, its parameter and the control's handle, and the procedure takes the last three
;; away.
;;
;; Every message but <MESSAGE_RECORD_SIZE> locks the control's record, and unlocks it at the end. The routines of the
;; messages use this direct page.
ListDefinition = $FCF0E9

;; The routines of the Control Manager's messages, from 0 on. The entry of <MESSAGE_RECORD_SIZE> is never used.
ListMessages = $FCF196

;; The routines of the messages from <MESSAGE_NEXT_MEMBER> on.
OwnMessages = $FCF1BE

;; Draws the members that show, or one of them where the message's parameter has a pointer.
;;
;; The program's routine, if the control has one, gets a long result of 0, and the pointers to the member's rectangle
;; and to the member, and the control's handle. A result that isn't 0 is the pointer to a string to draw.
DrawMembers = $FCF1C4

;; Has the pen draw through a mask.
;; In: A = the mask's address in this bank
UsePenMask = $FCF2AE

;; The mask that leaves every other pixel.
DimMask = $FCF2BA

;; The mask that draws every pixel.
WholeMask = $FCF2C2

;; Erases the rectangle at <ListDefinition::Top>, with the background's color.
EraseRectangle = $FCF2CA

;; Loads the list's colors, and keeps the port's text mode and font flags.
StartListDrawing = $FCF2D5

;; Sets the port's text mode.
;; In: A = the text mode
SetTextMode = $FCF31A

;; The colors of a list without a color table: the frame, the text of a normal and of a highlighted member, and the
;; background of each.
DefaultColors = $FCF323

;; Keeps the port's clip region in a new region, and has the drawing be clipped to the list.
KeepClip = $FCF32D

;; Has the drawing be clipped to the inside of the list's frame.
ClipToList = $FCF345

;; Sets the background's color and the text's, if they aren't the port's already. The text's color is the same in each
;; four bits of a word, for both widths of the screen.
;; In: A = the background's color, Y = the text's color
SetColors = $FCF353

;; The message for a click at the mouse's place: the list has one part.
;; Out: A = the low word of the result, X = its high word
TestList = $FCF37D

;; The message to drag a control: selects members while the button is down.
;;
;; A click selects one member. With Shift it selects a range, whose other end is the first selected member, or the
;; last one for a click at the first or before it. With Apple it changes one member after another, and the others stay
;; as they are.
;; Out: A = 1, X = 1
TrackList = $FCF384

;; Puts the port's clip region, text mode and font flags back, and has it draw black text on white.
;; Out: A = 1, X = 1
FinishDrawing = $FCF425

;; Takes the next event, and stores its kind and the mouse's place in the window.
;;
;; The event's record is on the stack.
ReadEvent = $FCF44F

;; Looks for the first member from one end of the list that is selected, or is the one under the mouse.
;; In: A = 1 to start with the first member, or $FFFF with the last
;; Out: A = the member's number, carry = set when there is none
FindEnd = $FCF47F

;; Has the members be selected as <ListDefinition::RangeStart> and <ListDefinition::RangeEnd> say, and draws those
;; that change.
ChangeSelection = $FCF4B3

;; Selects a member or not, and draws it if it changes.
;; In: A = the member's number
;; Out: carry = clear, to go on with the next member
ChangeMember = $FCF4BB

;; Finds the member under the mouse, and scrolls the list by one member if the mouse is above or below it.
;; Out: A = the member's number or 0, zero = set for 0
FindMember = $FCF529

;; Puts the port's clip region back.
UseSavedClip = $FCF59A

;; Sets the port's clip region.
;; In: A = the low word of the region's handle, X = its high word
SetClipRegion = $FCF59E

;; The message for a new control: takes the program's list record, or the template of an extended control, and makes
;; the scroll bar.
InitializeList = $FCF5A8

;; Pushes a long field of the control's record, under the return address.
;; In: Y = the place of its high word
PushField = $FCF710

;; The message for a new value: scrolls the list so that it starts with the member of that number, and draws the
;; members that come into view.
SetListValue = $FCF71B

;; Scrolls the list's rectangle.
;; In: X = the lines to scroll down, negative for up
;; Out: A = the low word of the handle of the region that was uncovered, X = its high word
ScrollList = $FCF7A3

;; The action procedure of a list's scroll bar: the Control Manager calls it while the button is down on a part. It
;; changes the scroll bar's value, and gives the list the value and one more.
ScrollAction = $FCF7C7

;; The routines of the parts, from 1 on: the thumb, whose number is 129, and the arrows and the page regions, 5 to 8.
ScrollParts = $FCF7E6

;; The routines of <ScrollParts>, which end <ScrollAction>.
ChangeValue = $FCF7F6

;; The message <MESSAGE_NEW_LIST>: takes the number of members, the first to show and the members from a list record.
TakeListRecord = $FCF86C

;; The message to draw a control, and <MESSAGE_DRAW_MEMBER>, which has the pointer to a member as its parameter. The
;; number of a part to draw is not 0 either, and then no member is drawn.
DrawList = $FCF8BF

;; The message ctlNotifyMultiPart: has the scroll bar be hidden, erased, shown or drawn with the list.
NotifyParts = $FCF908

;; The routines of <NotifyParts>, for the parameters 0 to 3.
NotifyRoutines = $FCF92D

;; Hides the scroll bar, or erases it for the parameter 1.
HideBar = $FCF935

;; Shows the scroll bar.
ShowBar = $FCF94F

;; Draws the scroll bar, if it is visible.
DrawBar = $FCF95D

;; Sets the value of the list, and the scroll bar's to one less.
;; In: A = the number of the first member to show
SetValues = $FCF975

;; Locks the control's record, and loads the pointers to it and, for a control that isn't new, to the members.
PrepareMessage = $FCF993

;; The message <MESSAGE_NEXT_MEMBER>: finds the first selected member, or the first one after the member at the
;; parameter, and has it be not selected.
;; Out: A = the low word of the pointer to the member or 0, X = its high word
FindSelected = $FCF9DA

;; Has a member be not selected, if it is and the member to start after has gone by.
;; Out: carry = set for the member that was selected, to stop
ClearSelected = $FCF9EB

;; Calls a routine for each member, until it returns with the carry set. The routine gets the member's number in A,
;; and <ListDefinition::MemberPointer>.
;; In: A = the routine's address
;; Out: carry = set when the routine ended it
ForEachMember = $FCFA10

;; Goes to the routine whose address less one is on the stack, under two other words.
;; In: A = the member's number
CallMemberRoutine = $FCFA31

;; Has the rectangle at <ListDefinition::Top> be the inside of a frame, which is 2 pixels wide and 1 line high.
ShrinkRectangle = $FCFA37

;; Loads the pointers to a member and to its string.
;; In: A = the member's number
LocateMember = $FCFA48

;; Loads the pointer to the string of the member at <ListDefinition::MemberPointer>, which can be a handle or a
;; resource in an extended control.
LoadMemberText = $FCFA64

;; Loads the control's rectangle at <ListDefinition::Top>.
LoadRectangle = $FCFABF

;; Pushes the pointer to <ListDefinition::Parameter>, the mouse's place, under the return address.
PushMouse = $FCFAD0

;; Pushes the pointer to the rectangle at <ListDefinition::Top>, under the return address.
PushRectangle = $FCFAD5

;; Goes to a routine of the program, as a jsl to it.
;; In: A = the low two bytes of the routine's address, X = the high two bytes
JumpToRoutine = $FCFAE5

;; Ends a call: moves the two return addresses over the parameters, and returns with the error in A and the carry set
;; if there is one. X has the error or 0, and Y the bytes of the parameters.
EndCall = $FEFCB4

