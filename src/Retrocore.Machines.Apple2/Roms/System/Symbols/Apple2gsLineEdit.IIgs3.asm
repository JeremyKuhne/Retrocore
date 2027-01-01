; rom: $4765-$6655 sha256=5e83373c85fb0b9bf3c6eacde68c99506a8bb0ca886920cb8bd55860772bef61
; bank: $FC
; a16: $47FC-$6653
; i16: $4801-$6641
; data: $4765-$47F8
; data: $6175-$619C
;; The names of the Apple IIgs's LineEdit, ROM 03, $4765-$6655
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu W65C816

;; Asks for the size of the control's record.
MESSAGE_RECORD_SIZE = 12

;; Return.
KEY_RETURN = 13

;; The place in a port of its font, from the *Toolbox Reference*'s chapter 16. The text's fields and the colors
;; follow.
PORT_FONT = 116

;; Delete.
KEY_DELETE = 127

;; The bytes of the scrap, and the highest number of characters.
LONGEST_TEXT = 256

;; The number of the Toolbox's call NewHandle.
TOOL_NEW_HANDLE = 2306

;; The number of the Toolbox's call SpecialRect.
TOOL_SPECIAL_RECT = 3090

;; The number of the Toolbox's call `SetWAP`.
TOOL_SET_WAP = 3329

;; The number of the Toolbox's call DisposeHandle.
TOOL_DISPOSE_HANDLE = 4098

;; The attribute of a block that can't be moved.
ATTRIBUTE_LOCKED = 32768

;; The bank that the code runs in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = 16515072

.scope EditDefinition

;; The pointer to the control's record.
ControlPointer = $00

.endscope

.scope FindCharacter

;; The left side of the text.
TextLeft = $00

.endscope

.scope InsertText

;; The characters that there is no room for.
TooMany = $00

.endscope

.scope LETextBox

;; The left side of the rectangle.
TextLeft = $00

.endscope


;; A number for one routine.
Number = $00

.scope ReplaceSelection

;; The number of characters that are selected.
SelectedLength = $00

.endscope

.scope FindCharacter continued

;; How far to go for the next guess, a power of 2.
Step = $02

.endscope

.scope InsertText continued

;; The highest number of characters.
Limit = $02

.endscope

.scope LETextBox continued

;; The base line.
BaseLine = $02

.endscope


;; Another.
OtherNumber = $02

.scope ReplaceSelection continued

;; How many more characters there are to insert than that. It isn't positive if there are fewer.
Difference = $02

.endscope

.scope EditDefinition continued

;; The reference to the text of a new control, then its handle, then the pointer to it.
Text = $04

;; The top of the control's rectangle.
Top = $04

.endscope

.scope LEClick

;; The pointer to the event's record.
EventRecord = $04

.endscope

.scope LENew

;; What <Apple2gsToolbox:GetFontInfo> stores: the lines above and below the base line, the width and the leading.
FontLines = $04

;; The pointer to a rectangle.
Pointer = $04

.endscope


;; A pointer for one routine.
Pointer = $04

.scope EditDefinition continued

;; Its left side.
Left = $06

;; Its bottom.
Bottom = $08

.endscope

.scope LEClick continued

;; The start of the word that was double-clicked.
FirstWordStart = $08

.endscope

.scope LETextBox continued

;; The rectangle's width.
BoxWidth = $08

.endscope


;; Another.
OtherPointer = $08

.scope SetAnchor

;; The start of the word that was double-clicked.
FirstWordStart = $08

.endscope

.scope EditDefinition continued

;; Its right side.
Right = $0A

.endscope

.scope LEClick continued

;; Its end.
FirstWordEnd = $0A

.endscope

.scope LETextBox continued

;; The number of characters in the line.
LineLength = $0A

.endscope

.scope SetAnchor continued

;; Its end.
FirstWordEnd = $0A

.endscope

.scope EditDefinition continued

;; What <Apple2gsToolbox:GetFontInfo> stores: the lines above the base line.
Ascent = $0C

;; The edit record's handle, then the pointer to it.
Edit = $0C

.endscope


;; The pointer to the program's port.
KeptPort = $0C

.scope EditDefinition continued

;; The lines below it.
Descent = $0E

;; The greatest width of a character.
Widest = $10

.endscope


;; The handle of the region with the clip region of the record's port.
KeptClip = $10

.scope EditDefinition continued

;; The leading.
Leading = $12

;; The height of a line of text.
TextHeight = $14

.endscope

.scope LETextBox continued

;; The pointer to the text.
Characters = $14

.endscope


;; The pointer to the text to insert, or to the scrap.
Source = $14

.scope EditDefinition continued

;; The rectangle for the text.
Inside = $16

.endscope

.scope FindCharacter continued

;; The number of the text's characters, then the place that is guessed.
Guessed = $18

.endscope

.scope LETextBox continued

;; The number of characters.
Length = $18

.endscope


;; The number of its characters.
SourceLength = $18

;; The edit record's handle.
RecordHandle = $1A

;; The pointer to it.
Record = $1E

.scope EditDefinition continued

;; The control's handle.
ControlHandle = $21

.endscope


;; The handle of the text.
TextHandle = $22

.scope EditDefinition continued

;; The message's parameter.
Parameter = $25

.endscope

.scope HandleEvent

;; The pointer to the event's record, the message's parameter.
EventRecord = $25

.endscope

.scope InitializeEdit

;; The pointer to the template, the message's parameter.
Template = $25

.endscope


;; The pointer to it.
TextPointer = $26

.scope EditDefinition continued

;; The message.
Message = $29

.endscope


;; The handle of LineEdit's scrap.
ScrapHandle = $2A

.scope EditDefinition continued

;; The result.
Result = $2B

.endscope


;; The number of characters in it.
ScrapLength = $2E

.scope LETextBox continued

;; The pointer to the rectangle, then to the line's text.
Line = $30

.endscope


;; The pointer to the first character of the selection.
Selected = $30

;; The place of the first character of a range of the text, and in <LETextBox> of the next character.
From = $34

.scope LETextBox continued

;; The place of the next character.
Next = $34

.endscope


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

;; The number of characters that are done.
BoxDone = $60

.scope MeasureCharacters

;; The width of the stand-ins, once they are measured.
Width = $60

.endscope


;; The number of characters of a password, whose stand-ins are on the stack.
PasswordLength = $60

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

;; The vector that goes to a function of a system tool set. A program calls it with the function's number in X, whose
;; low byte is the tool set's.
ToolDispatcher = $E10000

;; The same for code that was called with a jsl itself, so that a second return address is on the stack.
ToolDispatcherFromGlue = $E10004

;; The count of the ticks, 60 a second.
TickCounter = $E100DC

;; The functions of the tool set, for the Tool Locator: the count and the address before each.
LineEditFunctions = $FC4765

;; LEBootInit: does nothing.
LEBootInit = $FC47F9

;; LEStartUp: clears the direct page, makes the scrap's block, and has the direct page be the tool set's work area.
LEStartUp = $FC47FC

;; LEShutDown: frees the scrap, and has the tool set have no work area.
LEShutDown = $FC485E

;; LEVersion: puts the version in the caller's result: 3.0.
LEVersion = $FC488F

;; LEReset: does nothing, but gives an error if the tool set is active.
LEReset = $FC4897

;; LEStatus: puts the direct page, which isn't 0 for an active tool set, in the caller's result.
LEStatus = $FC48A9

;; LENew: makes an edit record for the port, with a rectangle for the text and one for the view, and puts its handle
;; in the caller's result.
LENew = $FC48AE

;; Copies a rectangle of 8 bytes into the edit record.
;; In: A = the place in the record
CopyRectangle = $FC499B

;; LEDispose: frees an edit record and its text.
LEDispose = $FC49B3

;; LESetText: copies characters into an edit record, at most as many as it has room for, and puts the caret after
;; them.
LESetText = $FC49EF

;; LEIdle: changes the caret when it is time for that.
LEIdle = $FC4A2E

;; LEClick: selects text while the mouse's button is down. A click with Shift has the selection end there, a double
;; click selects words, and a third click selects all the text.
LEClick = $FC4A97

;; Has the selection start at the other end of the word that was double-clicked, and draws the word again.
;; In: A = the new start
SetAnchor = $FC4BF8

;; LESetSelect: selects the characters between two places.
LESetSelect = $FC4C09

;; LEActivate: shows the selection or the caret.
LEActivate = $FC4C34

;; LEDeactivate: hides the selection or the caret.
LEDeactivate = $FC4C54

;; LEKey: does what a key does: the arrows move the caret or the end of the selection, some keys delete, and any other
;; character goes in place of the selection.
;;
;; Control-F, Control-X and Control-Y also delete the selection alone when there is one.
LEKey = $FC4C77

.scope LEKey

;; Has the caret be at A.
StoreCaret = $FC4D84

;; Draws the characters that are selected now and weren't before, or the other way around.
DrawChange = $FC4D8E

.endscope


;; Has the range be from the selection's end to its start, to draw what changes.
KeepSelection = $FC4E33

;; Puts the key's character in place of the selection, for <LEKey>.
TypeCharacter = $FC4E42

;; LECut: copies the selection to LineEdit's scrap, and deletes it.
LECut = $FC4E68

;; Calls <LECopy> with the direct page in A.
CallCopy = $FC4E89

;; Calls <LEDelete> with the direct page in A.
CallDelete = $FC4E8F

;; LECopy: copies the selection to LineEdit's scrap. With only a caret the scrap's length is 0 after the call, and its
;; old text stays in the block.
LECopy = $FC4E95

;; LEPaste: puts LineEdit's scrap in place of the selection.
LEPaste = $FC4EC9

;; LEDelete: deletes the selection.
LEDelete = $FC4EF6

;; LEInsert: inserts text before the selection, which stays selected.
LEInsert = $FC4F16

;; LEUpdate: draws an edit record's text and its selection.
LEUpdate = $FC4F51

;; LETextBox: draws text in a rectangle, which it erases first. Each Return starts another line. The call makes an
;; edit record for it, and frees it at the end.
;;
;; Without characters it does nothing, a bug of Apple's, and takes as many bytes of parameters away as the last call
;; that used <LockEdit> had.
LETextBox = $FC4F6D

;; Calls <LENew> with the direct page in A.
CallNew = $FC5078

;; Calls <LEDispose> with the direct page in A.
CallDispose = $FC507E

;; LEFromScrap: copies the text of the Scrap Manager's scrap to LineEdit's.
LEFromScrap = $FC5084

;; LEToScrap: has LineEdit's scrap be the Scrap Manager's, as text.
LEToScrap = $FC50E6

;; LEScrapHandle: puts the handle of LineEdit's scrap in the caller's result.
LEScrapHandle = $FC5114

;; LEGetScrapLen: puts the number of characters in LineEdit's scrap in the caller's result.
LEGetScrapLen = $FC5121

;; LESetScrapLen: sets the number of characters in LineEdit's scrap.
LESetScrapLen = $FC512A

;; LESetHilite: sets the program's routine for a selection.
LESetHilite = $FC513F

;; LESetCaret: sets the program's routine for the caret.
LESetCaret = $FC5147

;; LESetJust: sets the justification of an edit record.
LESetJust = $FC516C

;; LEGetTextHand: puts the handle of an edit record's text in the caller's result.
LEGetTextHand = $FC518A

;; LEGetTextLen: puts the number of an edit record's characters in the caller's result.
LEGetTextLen = $FC51AC

;; Deletes the selected characters, and leaves the caret there. It moves the text after them two bytes at a time.
DeleteSelection = $FC51CA

;; Puts <SourceLength> characters from <Source> on in place of the selection, and leaves the caret after them. As many
;; as there are selected are stored over them, and the others are deleted or inserted.
ReplaceSelection = $FC5213

;; Inserts <SourceLength> characters from <Source> on before the selection, which stays selected. What the record has
;; no room for is left out, first from the end of the old text.
InsertText = $FC527A

;; Adds the number of inserted characters to a word of the edit record.
;; In: Y = the place of the word
AddSourceLength = $FC532E

;; Finds the character that the mouse is at, in the view of the edit record, and stores its place over the mouse's
;; line.
;; Out: carry = set when the mouse isn't in the view
FindCharacter = $FC5336

;; Finds the word at a place in the text. Spaces after a word go with it.
;; In: A = the place
;; Out: WordStart = the place of its first character, WordEnd = the place after it and the spaces
FindWord = $FC5432

;; Shows the caret of an active record that has no characters selected, and lets it blink.
ShowCaret = $FC547E

;; Takes the caret of an active record off the screen.
HideCaret = $FC54A2

;; Draws the caret, or takes it away: inverts one column at the selection's start.
ToggleCaret = $FC54C1

;; Inverts the selection of an active record.
ToggleSelection = $FC54D6

;; Inverts the rectangle around the range, or has the program's routine do that.
;; In: Y = the place of the high word of the pointer to the program's routine
InvertRange = $FC54F6

;; Goes to the program's routine whose pointer is in the edit record.
;; In: Y = the place of the pointer's low word
JumpToHook = $FC5514

;; Draws the text from the range's start on. A text that isn't at the left side is drawn whole.
DrawEditText = $FC5529

;; Moves the sides of the text's rectangle in the edit record, so that the text is in the middle or at the right side.
;;
;; The sides that the program gave are lost, and the rectangle is as wide as the text.
;; In: A = the justification: 1 for the middle, or negative for the right side
JustifyText = $FC558B

;; Draws characters, or as many of the password's character. The caller pushes their pointer and their number as for
;; <Apple2gsToolbox:DrawText>.
DrawCharacters = $FC5606

;; Pushes the password's character.
;; In: A = the number of times, X = the character
PushPassword = $FC563D

;; Takes away what <PushPassword> pushed.
;; In: A = the number of characters
PullPassword = $FC5650

;; Measures characters, or as many of the password's character. The caller pushes a word for the width, their pointer
;; and their number as for <Apple2gsToolbox:TextWidth>.
MeasureCharacters = $FC5663

;; Finds the rectangle around the range of the text, which it puts in order.
;; Out: A = the right side
MeasureRange = $FC56A2

;; Has the range start with the selection.
RangeFromStart = $FC56FC

;; Loads the pointer to the first selected character.
;; Out: Y = the place of the selection's start in the record
PointToSelection = $FC5704

;; Counts the selected characters.
;; Out: A = their number
CountSelected = $FC5716

;; Compares the selection's end with its start.
;; Out: A = the end, Y = the place of the start in the record, zero = set for only a caret, carry = clear for an end
;;   before the start
CompareSelection = $FC5722

;; Has the selection's start be before its end.
OrderSelection = $FC572D

;; Has the selection's end be at the text's end at most, and its start at the selection's end at most.
LimitSelection = $FC5740

;; Ends a call that used <LockEdit>, without an error.
EndEdit = $FC575A

;; Ends a call that used <LockEdit>, with an error.
;; In: X = the error
EndEditWithError = $FC5760

;; Ends a call that has no parameters and hasn't pushed the direct page. The functions that the tool set doesn't have
;; come here too.
EndShort = $FC5766

;; Ends a call without parameters.
EndNoParameters = $FC576D

;; Ends a call without parameters, with an error.
;; In: X = the error
EndNoParametersWithError = $FC5774

;; Ends a call with 4 bytes of parameters.
EndLong = $FC577B

;; Ends a call with 4 bytes of parameters, with an error.
;; In: X = the error
EndLongWithError = $FC5782

;; Loads the handle of the edit record, the last parameter of the call, and goes on with <LockEdit>.
;; In: X = the bytes of the parameters
BeginEdit = $FC5789

;; Locks an edit record and its text, has its port be the port, and has the drawing be clipped to the record's view.
;;
;; An error ends the call.
;; In: X = the bytes of the parameters
LockEdit = $FC5791

;; Puts the port and its clip region back, and unlocks the edit record and its text. If there was an error, this ends
;; the call with it.
FinishEdit = $FC582C

;; Locks an edit record's block, and loads the pointer to it.
LockRecord = $FC586C

;; Unlocks an edit record's block.
UnlockRecord = $FC5882

;; Loads the handle of an edit record's text, and goes on with <LockText>.
LoadText = $FC588D

;; Locks the block of a text, and loads the pointer to it.
LockText = $FC5898

;; Unlocks the block of a text.
UnlockText = $FC58AE

;; Locks LineEdit's scrap, and loads the pointer to it at <Source>.
LockScrap = $FC58B9

;; Unlocks LineEdit's scrap.
UnlockScrap = $FC58CF

;; LETextBox2: draws text in a rectangle, with a new line where a word doesn't fit and after each Return.
;;
;; The parameters go to the direct page, and the caller's direct page and the return addresses too. All resources are
;; freed at the end, from the last to the first.
;;
;; Two bugs of Apple's: for an empty rectangle, what is in X from the port's pointer goes back as an error, and after
;; an error of <TOOL_NEW_HANDLE> the room for the handle stays on the stack, so the port gets wrong fields.
;; Out: A = the error or 0, carry = set for an error in A
LETextBox2 = $FC58DA

;; Out: A = the place of the character that is read next
CurrentPlace = $FC5BD4

;; Takes a handle from the stack, under the return address, and pushes the pointer to its block.
DerefHandle = $FC5BDA

;; Clears what is known of the line.
StartLine = $FC5BF0

;; Has the width of a line be the rectangle's, without the margins.
SetWidth = $FC5C0C

;; Goes on in the text.
;; In: A = the number of characters
TakeCharacters = $FC5C26

;; Finds how many characters go in the next line, and how wide they are.
;;
;; The spaces before the line's first word go away, but not where a paragraph starts and the text is at the left side
;; or at both sides.
MeasureLine = $FC5C47

;; Draws the line, after the space that its justification has before the text. The space for both sides goes to the
;; spaces in the line, but not in the last line of a paragraph.
DrawLine = $FC5CA8

;; Draws the characters of the line, and does the changes between them.
DrawParts = $FC5D12

;; Does a change while a line is drawn. The changes of the justification, the margins and the lines have been done
;; when the line was measured.
DoChange = $FC5D63

;; Goes on in the text and in the line.
;; In: A = the number of characters
SkipCharacters = $FC5DF6

;; Sets the font or the style of the state again, which a change further on in the line has changed while it was
;; measured.
DoPendingChanges = $FC5E05

;; Draws <BoxAhead> characters, unless the lines are only measured.
DrawPart = $FC5E35

;; Moves the pen to the start of the next line. After lines that were only measured, it goes down by the highest of
;; them.
GoToLine = $FC5E4D

;; Reads the spaces and the tabs before a word.
SkipSpaces = $FC5E81

;; Reads a word, up to a space, a tab, a Return or the end of the line. The changes in it are done.
ReadWord = $FC5EA1

;; Reads the next character, and does the changes before it, as far as they matter while a line is measured. At the
;; start of a line they go to the state too.
ReadPastChanges = $FC5EC7

;; Does the change Q: a value that isn't 0 starts measuring lines without drawing them, or ends it if it had started.
;; The value 0 ends it and goes back to where it started, as the end of the text.
SwitchMeasuring = $FC5FD0

;; Goes over the value of a change while a line is measured.
SkipChangeValue = $FC600E

;; Reads the next character, or finds the end of the text.
;; Out: A = the character
ReadNext = $FC601A

;; Reads a character.
;; In: A = its place
;; Out: A = the character
ReadCharacter = $FC602B

;; Returns.
DoNothing = $FC6034

;; Has the line be as high as the port's font needs, if it is higher than the line.
UpdateHeight = $FC6035

;; Finds the height of a line in the port's font.
;; Out: A = the lines above and below the base line, and the leading
FontHeight = $FC604E

;; Puts the style and the colors back, and the port's font if a change was done while the last line was drawn. A
;; change that goes away with the spaces at a line's start doesn't count.
RestoreText = $FC6073

;; Has a font be the port's, with the Font Manager.
;; In: A = the style and size
;; Out: carry = set for an error
InstallBoxFont = $FC60B1

;; Reads a word of the text.
;; In: A = its place
;; Out: A = the word
ReadValue = $FC60C7

;; Adds the characters that were read to the line, if they fit.
AddWord = $FC60CB

;; Finds how much of a word goes in a line that is too narrow for all of it, from its end on.
ShortenWord = $FC610C

;; Handles a message of the Control Manager to a LineEdit control. The caller pushes a long result, the message, its
;; parameter and the control's handle, and the procedure takes the last three away.
;; Out: A = what the message's routine left, carry = set if that isn't 0. It is no error.
EditDefinition = $FC6124

;; The routines of the messages, from 0 on.
EditMessages = $FC6175

;; A message that the control doesn't handle.
IgnoreMessage = $FC619D

;; The message to draw the control: a frame, and the text in it.
DrawEdit = $FC619E

;; The message to test for a click: the control has one part.
TestEdit = $FC6248

;; The message for a control that Tab has made the target: selects all the text.
SelectAll = $FC624E

;; The message to drag the control: has it be the target, and selects text while the button is down.
TrackEdit = $FC6265

;; The message for a new control: makes its edit record, with the template's text, and has it be the target if it is
;; visible.
InitializeEdit = $FC62F9

;; The message for a control that has another place: has the edit record's rectangles be in the control's.
MoveEdit = $FC6475

;; The message for a control that goes away: frees its edit record.
DisposeEdit = $FC6533

;; The message for a control that is the target now, or isn't any more: shows or hides its selection.
ChangeTarget = $FC653E

;; Shows the control's selection or caret.
ActivateEdit = $FC6557

;; Hides the control's selection or caret.
DeactivateEdit = $FC6562

;; The message for an event: blinks the caret, and takes the keys but for Return, and for those with Apple that aren't
;; an arrow. Tab has the next control be the target.
HandleEvent = $FC656D

;; The message for the size of the control's record.
RecordSize = $FC660D

;; The message for a change of the window's state: has the control be drawn at the next update.
InvalidateEdit = $FC6613

;; Reads whether the control is visible.
;; Out: zero = set for a visible control
ReadVisible = $FC6624

;; Pushes the handle of the control's edit record, under the return address.
PushEdit = $FC662D

;; Loads the pointer to the control's record, which may have moved.
LoadControl = $FC663B

;; GetLEDefProc: puts the address of <EditDefinition> in the caller's result.
;; Out: A = 0, carry = clear
GetLEDefProc = $FC6647

;; Ends a call without an error, with the direct page to pull. Y has the bytes of the parameters.
EndCallWithoutError = $FEFCB0

;; Ends a call with the direct page to pull. X has the error or 0, and Y the bytes of the parameters.
EndCallWithPage = $FEFCB3

;; Ends a call: moves the two return addresses over the parameters, and returns with the error in A and the carry set
;; if there is one. X has the error or 0, and Y the bytes of the parameters.
EndCall = $FEFCB4

;; Ends a call without an error. Y has the bytes of the parameters.
EndPlainCall = $FEFCED

