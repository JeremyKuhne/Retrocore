; rom: $BFB5-$D8EF sha256=0531637716a3db9a38a04bf662ec70bd5aa2ea8241be644edfe9983dc9c9da8f
; bank: $FD
; a16: $BFB8-$C0CA
; a16: $C0E2-$C8C0
; a16: $C9F3-$C9F5
; a16: $CC51-$D12E
; a16: $D1A1-$D21A
; a16: $D2CA-$D8EE
; i16: $BFEE-$C910
; i16: $C931-$CA5D
; i16: $CAEC-$D8DA
; data: $C16A-$C16F
; data: $C3E6-$C428
; data: $C482-$C4A4
; data: $C4E6-$C4ED
; data: $C59A-$C5E2
; data: $C5F2-$C5F7
; data: $CE70-$CE85
; data: $D0A9-$D0C0
; data: $D287-$D2BB
; data: $D301-$D818
;; The names of the Apple IIgs's ToolLocator, ROM 03, $BFB5-$D8EF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu W65C816

;; The bit of `ToolsSeen` for the Sound Tool Set.
START_HAS_SOUND = 1

;; The system's tool set whose work area is the handle of the first message, for <Apple2gsToolbox:SetWAP> and
;; <Apple2gsToolbox:GetWAP>: the Memory Manager.
MESSAGE_TOOL_SET = 2

;; Inherit: <Apple2gsMemory:ATTRIBUTE_NO_SPECIAL>
ATTRIBUTE_NO_SPECIAL = 8

;; Return.
KEY_RETURN = 13

;; The bytes of a text page.
TEXT_PAGE_SIZE = 1024

;; The number of the Toolbox's call NewHandle.
TOOL_NEW_HANDLE = 2306

;; The number of the Toolbox's call <Apple2gsToolbox:SetWAP>.
TOOL_SET_WAP = 3329

;; The number of the Toolbox's call DisposeHandle.
TOOL_DISPOSE_HANDLE = 4098

;; The number of the Toolbox's call <MessageCenter>.
TOOL_MESSAGE_CENTER = 5377

;; The number of the Toolbox's call GetHandleSize.
TOOL_GET_HANDLE_SIZE = 6146

;; GS/OS's call GetName, for the running program's file name.
GET_NAME = 8231

;; The attribute of a block that can't be moved.
ATTRIBUTE_FIXED = 16384

;; Inherit: <Apple2gsMemory:ATTRIBUTE_LOCKED>
ATTRIBUTE_LOCKED = 32768

;; The bank that the code runs in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = 16580608

.scope MessageCenter

;; The address of a message.
Link = $00

.endscope


;; The event's record of <TLTextMountVolume>, in the zero page that <SaveTextState> keeps.
ScratchKind = $00

.scope GetROMResource

;; The caller's direct page.
KeptPage = $01

.endscope

.scope MessageByName

;; The messages with a name.
NamedCount = $01

.endscope

.scope ReleaseROMResource

;; The caller's direct page.
KeptPage = $01

.endscope

.scope SaveTextState

;; The caller's direct page.
KeptPage = $01

.endscope

.scope StartUpTools

;; Not 0 for <NoteTool> to load each tool.
MustLoad = $01

.endscope

.scope TLMountVolume

;; The handle of the block for the image under the dialog.
ImageHandle = $01

.endscope


;; The low word of its message: a key's character.
ScratchMessage = $02

.scope GetROMResource continued

;; The two return addresses.
ReturnAddresses = $03

.endscope

.scope MessageByName continued

;; The handle of a message.
MessageHandle = $03

.endscope

.scope ReleaseROMResource continued

;; The two return addresses.
ReturnAddresses = $03

.endscope

.scope RestoreTextState

;; The address of the block.
State = $03

.endscope

.scope SaveTextState continued

;; The address of the block.
State = $03

.endscope

.scope StartUpTools continued

;; A bit for each tool in the record, from bit 7 of the first byte down.
ToolBits = $03

.endscope

.scope MessageCenter continued

;; The handle of a message.
Handle = $04

.endscope

.scope TLMountVolume continued

;; The event's record: its kind.
EventKind = $05

.endscope

.scope MessageByName continued

;; The highest number of a message with a name, or 0.
HighestId = $07

.endscope

.scope TLMountVolume continued

;; Its message, and the time.
EventMessage = $07

.endscope

.scope MessageCenter continued

;; The handle of the message before it, or 0. <GetMessage::CopyMessage> has a size here.
Before = $08

.endscope

.scope GetROMResource continued

;; The resource's ID.
Id = $09

.endscope

.scope MessageByName continued

;; A message's address.
Message = $09

.endscope

.scope ReleaseROMResource continued

;; The resource's ID.
Id = $09

.endscope

.scope StartUpTools continued

;; The handle of the tools' direct pages. Without such pages it isn't set.
PagesHandle = $09

.endscope

.scope TLTextMountVolume

;; The text of the button for Escape, with its length.
EscapeText = $09

.endscope

.scope MessageCenter continued

;; The caller's direct page, under the two return addresses.
KeptPage = $0C

.endscope

.scope GetROMResource continued

;; The resource's type.
Type = $0D

.endscope

.scope MessageByName continued

;; The address of the name in the caller's record.
Name = $0D

.endscope

.scope ReleaseROMResource continued

;; The resource's type.
Type = $0D

.endscope

.scope RestoreTextState continued

;; The block's handle, from the caller.
StateHandle = $0D

.endscope

.scope SaveTextState continued

;; The block's handle, for the caller.
StateHandle = $0D

.endscope

.scope StartUpTools continued

;; The bytes of the direct pages, or the place of the next one.
Pages = $0D

.endscope

.scope TLTextMountVolume continued

;; The text of the button for Return.
ReturnText = $0D

.endscope

.scope MessageCenter continued

;; The two return addresses.
ReturnAddresses = $0E

.endscope

.scope GetROMResource continued

;; The handle, or the place of the ROM's address, for the caller.
Result = $0F

.endscope

.scope StartUpTools continued

;; The parameters of <GET_NAME>: their count and <NamePlace>.
NameCount = $0F

.endscope

.scope TLMountVolume continued

;; Where the mouse is.
EventPlace = $0F

.endscope

.scope StartUpTools continued

;; The address of the buffer for the program's name.
NamePlace = $11

.endscope

.scope TLTextMountVolume continued

;; The dialog's second line.
SecondLine = $11

.endscope

.scope TLMountVolume continued

;; Its modifiers.
EventModifiers = $13

.endscope

.scope MessageCenter continued

;; The caller's handle.
CallerHandle = $14

.endscope

.scope StartUpTools continued

;; The handle of the record, or its address when the caller gave that.
RecordHandle = $15

.endscope

.scope TLTextMountVolume continued

;; The dialog's first line.
FirstLine = $15

.endscope

.scope MessageCenter continued

;; The message's number.
Id = $18

.endscope

.scope MessageByName continued

;; The caller's record: its length, the name and the data.
Record = $19

.endscope

.scope TLMountVolume continued

;; The bytes of the image.
ImageSize = $19

.endscope

.scope TLTextMountVolume continued

;; The number of the button, for the caller.
Result = $19

.endscope

.scope MessageCenter continued

;; What to do, from 1 up.
Action = $1A

.endscope

.scope MessageByName continued

;; The caller's flag: not 0 to add a message, or to replace one with this name.
CreateIt = $1D

.endscope

.scope StartUpTools continued

;; The tools in the record that share direct pages: <START_HAS_SOUND> and the bits after it.
ToolsSeen = $1D

.endscope

.scope TLMountVolume continued

;; The handle of the block for the dialog's port.
PortHandle = $1D

.endscope

.scope MessageByName continued

;; The message's number, for the caller.
ResultId = $1F

;; $FFFF when the message has been made, and 0 when there was one, for the caller.
WasCreated = $21

.endscope

.scope TLMountVolume continued

;; The port's address.
Port = $21

.endscope


;; The Monitor's cursor column, in page zero.
CursorColumn = $24

;; The Monitor's cursor row, in page zero.
CursorRow = $25

.scope TLMountVolume continued

;; The location of the kept image, for <Apple2gsToolbox:PaintPixels>: the port's kind of pixels.
KeptImage = $25

;; The address of its pixels.
KeptPixels = $27

.endscope

.scope StartUpTools continued

;; The start-stop record.
Record = $2A

.endscope

.scope TLMountVolume continued

;; The bytes of a line.
KeptRowSize = $2B

;; Its rectangle, <MountBounds>.
KeptBounds = $2D

.endscope

.scope StartUpTools continued

;; What the caller gave: 0 for the record's address, 1 for its handle and 2 for a resource ID.
RecordKind = $2E

;; The program's user ID.
UserId = $30

.endscope


;; The Monitor's mask for text: $FF for normal text, and $3F for inverse.
InverseMask = $32

.scope StartUpTools continued

;; The record for the caller, as its address or its handle.
Result = $32

.endscope

.scope TLMountVolume continued

;; The dialog's rectangle on the screen: top, left, bottom and right.
Frame = $35

.endscope


;; The Monitor's vector for a character out, in the zero page.
CharacterOutVector = $36

;; The Monitor's vector for a key, in the zero page.
KeyInVector = $38

.scope TLMountVolume continued

;; The second line around it.
InnerFrame = $3D

;; The rectangle of the button that is being drawn or tracked.
Button = $45

;; Not 0 while the button is drawn as pressed.
IsPressed = $4D

;; 1 for the button of Return, and 2 for the one of Escape.
ButtonNumber = $4F

;; The text of the button for Escape.
EscapeText = $59

;; The text of the button for Return.
ReturnText = $5D

;; The dialog's second line.
SecondLine = $61

;; The dialog's first line.
FirstLine = $65

;; Where the dialog is.
Top = $69

;; The same from the left.
Left = $6B

;; The number of the button, for the caller.
Result = $6D

.endscope


;; The column of the 80-column firmware's cursor.
CursorColumn80 = $057B

;; The keyboard: bit 7 set for a new key, and its code in the others.
Keyboard = $C000

;; Turns 80STORE off.
Store80Off = $C000

;; Turns 80STORE on.
Store80On = $C001

;; Selects slot 3's built-in firmware.
SlotC3RomOff = $C00A

;; Selects slot 3's card.
SlotC3RomOn = $C00B

;; Shows 40 columns.
Columns80Off = $C00C

;; Shows 80 columns.
Columns80On = $C00D

;; Shows the normal characters.
AlternateCharactersOff = $C00E

;; Shows the alternate characters.
AlternateCharactersOn = $C00F

;; Clears bit 7 of <Keyboard>.
KeyboardStrobe = $C010

;; Bit 7: whether slot 3 has its card's firmware.
Slot3RomState = $C017

;; Bit 7: whether 80STORE is on.
Store80State = $C018

;; Bit 7: whether the display shows text. The mixed mode's state is next.
TextState = $C01A

;; Bit 7: whether page two is on. The state of hi-res is next.
Page2State = $C01C

;; Bit 7: whether the alternate characters are on. The state of 80 columns is next.
AlternateCharactersState = $C01E

;; Inherit: <Apple2gsMonitor:VideoMode>
VideoMode = $C029

;; Shows graphics.
TextOff = $C050

;; Shows text.
TextOn = $C051

;; Turns the mixed mode off.
MixedOff = $C052

;; Turns the mixed mode on.
MixedOn = $C053

;; Selects page one.
Page2Off = $C054

;; Selects page two.
Page2On = $C055

;; Turns hi-res off.
HiResOff = $C056

;; Turns hi-res on.
HiResOn = $C057

;; Inherit: <Apple2gsMonitor:StateRegister>
StateRegister = $C068

;; The vector that goes to a function of a system tool set. A program calls it with the function's number in X, whose
;; low byte is the tool set's.
ToolDispatcher = $E10000

;; The same for code that was called with a jsl itself, so that a second return address is on the stack.
ToolDispatcherFromGlue = $E10004

;; Inherit: <Apple2gsFunctions:IncrementBusyVector>
IncrementBusyVector = $E10064

;; Inherit: <Apple2gsFunctions:DecrementBusyVector>
DecrementBusyVector = $E10068

;; The operating system's entry for calls whose parameters are on the stack: the pointer to the parameter block and
;; the call's number.
SystemStackEntry = $E100B0

;; The cursor's character, and after it a byte of the text firmware's state.
CursorCharacter = $E10135

;; Where a function of a tool set ends that made the system busy: it has the system be not busy again, and goes on as
;; <ToStrip>.
;; In: X = the error or 0, Y = the bytes of the parameters
ToBusyStrip = $E10180

;; Where a function of a tool set ends: it moves the two return addresses over the parameters.
;; In: X = the error or 0, Y = the bytes of the parameters
ToStrip = $E10184

;; MessageByName: finds the message with the caller's name, or adds one.
;; Out: A = 0 or the error, carry = set for an error
MessageByName = $FDBFB5

;; Looks through all messages for the name, and does what the caller wants.
;; Out: A = 0 or the error
FindOrAdd = $FDBFF5

;; Finds the first message.
;; Out: MessageByName::MessageHandle = its handle, or 0, zero = set when there is none
FirstMessage = $FDC0FD

;; Gets a message's address and its number.
;; In: MessageByName::MessageHandle = its handle
;; Out: MessageByName::Message = its address, A = its number, negative = set for one with a name
ReadMessage = $FDC115

;; Adds A to <MessageByName::Message>.
AddToMessage = $FDC126

;; Gets the handle of the message after <MessageByName::Message>.
;; Out: MessageByName::MessageHandle = the handle, or 0, zero = set when there is none
NextMessage = $FDC130

;; MessageCenter: adds a message, gets one, or deletes one.
;; Out: A = 0 or the error, carry = set for an error
MessageCenter = $FDC13E

;; The routine for each action.
MessageActions = $FDC16A

;; Adds a copy of the caller's message at the start of the list. A message with the same number goes.
;; Out: A = 0 or the error, carry = set for an error
AddMessage = $FDC170

;; Copies a message to the caller's handle.
;; Out: A = 0 or the error, carry = set for an error
GetMessage = $FDC215

.scope GetMessage

;; Copies the block of <MessageCenter::Handle> to the block of <MessageCenter::CallerHandle>, and gives that its
;; size.
CopyMessage = $FDC21A

.endscope


;; Takes a message out of the list, and disposes of it.
;; Out: A = 0 or the error, carry = set for an error
DeleteMessage = $FDC252

;; Finds the first message, for <MessageCenter>.
;; Out: MessageCenter::Handle = its handle, or 0, MessageCenter::Link = its address,
;;   MessageCenter::Before = 0, A = 0 when there is none
;; Entry:
;;   Follow = takes the handle in A and X
FirstLink = $FDC289

.scope FirstLink

;; Takes the handle in A and X. For the handle 0 it reads the address 0.
Follow = $FDC29E

.endscope


;; Finds the message with the number <MessageCenter::Id>.
;; Out: MessageCenter::Handle = its handle, MessageCenter::Link = its address, MessageCenter::Before = the handle of the
;;   one before it, or 0, carry = set with the error in A when there is none
FindMessage = $FDC2B2

;; StartUpTools: loads the tools of a start-stop record and starts them in their order, with direct pages, the
;; program's resource file and the watch as the cursor.
;; Out: A = 0 or the error, carry = set for an error
StartUpTools = $FDC2D7

;; The tools that <StartUpTools> starts, in this order: the number, and the routine that does it. A 0 ends them.
StartOrder = $FDC3E6

;; Adds a tool's direct pages to <StartUpTools::Pages>, but not those of the Sound Tool Set and the Note Synthesizer
;; after the Note Sequencer, which starts them itself.
;; In: A = the tool
;; Out: carry = clear
CountPages = $FDC429

;; The direct pages of each tool, by its number, with bit 7 set. A 0 is for the numbers that no tool has.
ToolPages = $FDC482

;; Sets a tool's bit in <StartUpTools::ToolBits>, and loads it if <StartUpTools::MustLoad> says so.
;; In: A = the tool, Y = its place in the record
;; Out: Y = the error, carry = set for an error
NoteTool = $FDC4A5

;; The bit in its byte for each of eight tools.
ToolBitMasks = $FDC4E6

;; Tests a tool's bit.
;; In: A = the tool
;; Out: zero = clear when it is in the record
IsToolInRecord = $FDC4EE

;; ShutDownTools: shuts down the tools of a start-stop record in their order, closes the program's resources, and
;; disposes of the direct pages and of the record, unless the caller gave its address.
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   Finish = ends <StartUpTools> or <ShutDownTools>, Y has the error or 0, X has the bytes of the parameters
ShutDownTools = $FDC502

.scope ShutDownTools

;; Takes the variables off the stack, and moves the return addresses over the parameters.
Finish = $FDC575

.endscope


;; The tools that <ShutDownTools> shuts down, in this order: the number, and a routine or 0 for the tool set's own
;; shutdown. A 0 ends them.
StopOrder = $FDC59A

;; Gets the caller's start-stop record.
;; Out: RecordHandle = its handle or address, Record = its address, Y = the error, carry = set for an error
GetRecord = $FDC5E3

;; The routine of <GetRecord> for each kind.
RecordRoutines = $FDC5F2

;; Gets the record from its handle.
RecordFromHandle = $FDC5F8

;; Loads the record, a resource, and takes it over from the Resource Manager.
RecordFromResource = $FDC603

;; Takes the caller's address.
RecordFromAddress = $FDC62D

;; Begins <StartUpTools> and <ShutDownTools>: the system is busy, and the direct page has the variables, on the stack.
;; Out: B = this bank
StartToolsCall = $FDC637

;; Locks the record's handle and gets its address.
;; Out: Record = the address, carry = clear
LockRecord = $FDC649

;; Starts the Resource Manager for the program and opens its resource file.
;; Out: A = the file's number, or 0
OpenResources = $FDC664

;; Calls a routine for each tool in the record. An error ends it.
;; In: A = the routine
;; Out: Y = the error, carry = set for an error
ForEachTool = $FDC6EE

;; Puts a tool's direct pages on the stack, below the return address, as a parameter.
;; In: A = the tool
;; Out: S = the address, two bytes
TakePages = $FDC714

;; Starts the Miscellaneous Tools.
;; Out: A = the error, carry = set for an error
StartMiscellaneous = $FDC72A

;; Starts QuickDraw II.
;; Out: A = the error, carry = set for an error
StartQuickDraw = $FDC732

;; Starts the auxiliary part of QuickDraw II.
;; Out: A = the error, carry = set for an error
StartQuickDrawAuxiliary = $FDC754

;; Starts the Event Manager.
;; Out: A = the error, carry = set for an error
StartEvents = $FDC763

;; Starts the Window Manager.
;; Out: A = the error, carry = set for an error
StartWindows = $FDC790

;; Starts the Control Manager.
;; Out: A = the error, carry = set for an error
StartControls = $FDC7A9

;; Starts the Menu Manager.
;; Out: A = the error, carry = set for an error
StartMenus = $FDC7B9

;; Starts the Dialog Manager.
;; Out: A = the error, carry = set for an error
StartDialogs = $FDC7C9

;; Starts the LineEdit Tool Set.
;; Out: A = the error, carry = set for an error
StartLineEdit = $FDC7D3

;; Starts the Standard File Tool Set.
;; Out: A = the error, carry = set for an error
StartStandardFile = $FDC7E3

;; Starts the Desk Manager.
;; Out: A = the error, carry = set for an error
StartDesk = $FDC7F3

;; Starts the Scrap Manager.
;; Out: A = the error, carry = set for an error
StartScrap = $FDC7FB

;; Starts the Sound Tool Set.
;; Out: A = the error, carry = set for an error
StartSound = $FDC803

;; Starts the Note Synthesizer.
;; Out: A = the error, carry = set for an error
StartNoteSynthesizer = $FDC818

;; Leaves the Memory Manager as it is: the program itself shuts it down.
;; Keeps: A, X, Y
KeepMemory = $FDC82D

;; Shuts down the Note Synthesizer. An error is lost.
;; Out: carry = clear
StopNoteSynthesizer = $FDC82E

;; Shuts down the Sound Tool Set. An error is lost.
;; Out: carry = clear
StopSound = $FDC837

;; Starts the MIDI Tool Set.
;; Out: A = the error, carry = set for an error
StartMidi = $FDC840

;; Starts the Note Sequencer.
;; Out: A = the error, carry = set for an error
StartNoteSequencer = $FDC850

;; Starts the ACE Tool Set.
;; Out: A = the error, carry = set for an error
StartCompression = $FDC878

;; Starts SANE.
;; Out: A = the error, carry = set for an error
StartNumerics = $FDC886

;; Starts the video overlay tools.
;; Out: A = the error, carry = set for an error
StartVideoOverlay = $FDC894

;; Starts the Print Manager.
;; Out: A = the error, carry = set for an error
StartPrinting = $FDC89C

;; Starts the Font Manager.
;; Out: A = the error, carry = set for an error
StartFonts = $FDC8AC

;; Starts the TextEdit Tool Set.
;; Out: A = the error, carry = set for an error
StartTextEdit = $FDC8BC

;; Disposes of a handle.
;; In: A = its low word, X = its high word
DisposeOfHandle = $FDC8CC

;; SaveTextState: keeps the text screen, its soft switches, the zero page and the Text Tool Set's devices in a new
;; block, and shows the text screen.
;; Out: A = 0 or the error, carry = set for an error
SaveTextState = $FDC8D6

;; Keeps the four text pages, those of the banks $00, $01, $E0 and $E1.
;; In: SaveTextState::State = the block
SaveTextPages = $FDC9F7

;; RestoreTextState: sets the text screen and the rest as <SaveTextState> found them, and disposes of the block.
;; Out: A = 0 or the error, carry = set for an error
RestoreTextState = $FDCA4C

;; Copies the four text pages back.
;; In: RestoreTextState::State = the block
RestoreTextPages = $FDCB82

;; Puts the screen holes of the slots on the stack, but slot 3's, whose bytes the 80-column firmware has.
;; Out: S = 8 bytes for each slot, from slot 1 up
PushScreenHoles = $FDCBD7

;; Gets back what <PushScreenHoles> has put on the stack.
;; In: S = 8 bytes for each slot, from slot 7 down
PullScreenHoles = $FDCC14

;; TLMountVolume: shows the dialog on the Super Hi-Res screen until a button or a key ends it. Without the memory for
;; that it shows <TLTextMountVolume>'s.
;; Out: A = 0, carry = clear
TLMountVolume = $FDCC4E

.scope TLMountVolume continued

;; Gives the program its port, which the call has kept on the stack, and ends the call.
Finish = $FDCDD8

.endscope


;; Closes the dialog's port.
CloseMountPort = $FDCE1A

;; Disposes of the port's block.
DisposeMountPort = $FDCE26

;; Calls <Apple2gsToolbox:PaintPixels> with a record of parameters that is on the stack, and takes it off.
;; In: S = the record, 22 bytes
PaintFromStack = $FDCE32

;; Puts the address of a variable of <TLMountVolume> on the stack.
;; In: A = its place in the direct page
;; Out: S = the address, four bytes
PushAddress = $FDCE4B

;; Tests the port's kind of pixels.
;; Out: zero = clear for 640 pixels a line
IsPort640 = $FDCE58

;; Waits until a button or a key ends the dialog.
;; Out: A = the number of the button
WaitForButton = $FDCE5E

;; The routine for each kind of event. It gives a set carry and the button's number to end the dialog.
MountEventRoutines = $FDCE70

;; Gets an event.
;; In: A = the kinds of events, as a mask
;; Out: zero = set when there is none
GetMountEvent = $FDCE86

;; Gives a desk accessories' event to `SystemEvent`.
;; Out: carry = clear
PassMountEvent = $FDCE97

;; Follows the mouse from a click on a button until its own button goes up.
;; Out: A = the number of the button, carry = set when it goes up in the button
;; Entry:
;;   IgnoreMountEvent = ends nothing, for the other events
TrackMountButtons = $FDCEAF

.scope TrackMountButtons

;; Goes on.
IgnoreMountEvent = $FDCECC

.endscope


;; Tests if the mouse is in a rectangle of the direct page.
;; In: A = the rectangle's place
;; Out: zero = clear when it is
;; Entry:
;;   Test = the parameters are on the stack, and the caller's A below them
IsMouseInButton = $FDCF32

.scope IsMouseInButton

;; Tests it.
Test = $FDCF3E

.endscope


;; Tests if the mouse is in a rectangle of this bank.
;; In: A = the rectangle's address
;; Out: zero = clear when it is
IsMouseInRomButton = $FDCF47

;; Draws a button as pressed: white on black.
;; In: TLMountVolume::ButtonNumber = the button, TLMountVolume::Button = its rectangle
DrawPressedButton = $FDCF56

;; Draws a button: black on white, with a line around it.
;; In: TLMountVolume::ButtonNumber = the button, TLMountVolume::Button = its rectangle
DrawButton = $FDCF7A

;; Puts the parameters for a round rectangle on the stack: the button's address, and the size of its corners.
;; Out: S = the parameters, eight bytes
PushButton = $FDCFA8

;; Draws a button's text in the middle of it.
;; In: A = the button's number
DrawButtonText = $FDCFB7

;; Takes a key: Return and Escape press a button.
;; Out: A = the number of the button, carry = set for one of them
ReadMountKey = $FDD01A

;; Draws the two lines and the two buttons.
DrawMountTexts = $FDD04A

;; Draws a button.
;; In: A = its number, Y = the address of its rectangle
DrawMountButton = $FDD089

;; Copies a rectangle of this bank to the direct page.
;; In: Y = its address, X = the place in the direct page
CopyRectangle = $FDD094

;; The dialog's rectangle from its corner: top, left, bottom and right.
MountBounds = $FDD0A9

;; The rectangle of the button for Escape.
EscapeButtonBounds = $FDD0B1

;; The rectangle of the button for Return.
ReturnButtonBounds = $FDD0B9

;; TLTextMountVolume: shows the dialog on the text screen, and puts the screen back after it.
;; Out: A = 0, carry = clear
TLTextMountVolume = $FDD0C1

.scope TLTextMountVolume continued

;; Puts the screen back.
Finish = $FDD21B

.endscope


;; Has the Monitor's text be normal.
;; Entry:
;;   SetMask = takes the mask in A, 8 bits wide
SetNormalText = $FDD244

.scope SetNormalText

;; Sets the mask.
SetMask = $FDD248

.endscope


;; Has the Monitor's text be inverse.
SetInverseText = $FDD24F

;; Writes a line of inverse spaces, the dialog's top or bottom.
DrawMountEdge = $FDD255

;; Writes a text that ends with a 0, through `WriteCString`.
;; In: S = the return address, three bytes, then the text's address, four bytes
;; Out: S = without the text's address
WriteCText = $FDD266

;; Writes a text with its length and ends the line, through `WriteLine`.
;; In: S = the return address, three bytes, then the text's address, four bytes
;; Out: S = without the text's address
WriteTextLine = $FDD26E

;; Gets an event into <ScratchKind>.
;; In: A = the kinds of events, as a mask
;; Out: zero = set when there is none, carry = set for an error
GetTextEvent = $FDD276

;; The dialog's top and its bottom.
MountEdge = $FDD287

;; Its right side, and the left side of the next line.
MountSide = $FDD2B0

;; A text that nothing in the ROM uses.
MountMark = $FDD2B3

;; A control character for 40 columns, and the empty lines above the dialog.
MountTop = $FDD2B6

;; Puts the Monitor's cursor at a place.
;; In: X = the column, Y = the row
SetTextPlace = $FDD2BC

;; Allocates a block for the dialog.
;; Out: A = the handle's low word, X = its high word, carry = set for an error
;; Entry:
;;   WithAttributes = X has the attributes
;; In: A = the size
NewBlock = $FDD2E3

.scope NewBlock

;; Takes the attributes in X.
WithAttributes = $FDD2E6

.endscope


;; The resources in the ROM: the type and the ID of each, and the address of its data. The place of that address
;; stands for a handle. A 0 for both ends them.
RomResources = $FDD301

SelfAddress = $FDD307

;; The window of the Font Manager's dialog with 320 pixels a line, as a template for `NewWindow2`.
FontWindow320 = $FDD333

;; The controls of <FontWindow320>.
FontWindow320Controls = $FDD383

;; The window of the Font Manager's dialog with 640 pixels a line, as a template for `NewWindow2`.
FontWindow640 = $FDD3BF

;; The controls of <FontWindow640>.
FontWindow640Controls = $FDD40F

;; The list of the fonts. Each control's template has its count of fields, its ID, its rectangle, its kind, its flags,
;; more flags and a reference.
FontList = $FDD44B

;; The list of the sizes.
SizeList = $FDD47D

;; The line for a size.
SizeLine = $FDD4AF

;; The button for OK, with 640 pixels a line.
OkButton640 = $FDD4CF

;; The button for Cancel, with 640 pixels a line.
CancelButton640 = $FDD4ED

;; The button for OK, with 320 pixels a line.
OkButton320 = $FDD50B

;; The button for Cancel, with 320 pixels a line.
CancelButton320 = $FDD529

;; The box for the style plain.
PlainBox = $FDD547

;; The box for the style bold.
BoldBox = $FDD567

;; The box for the style italic.
ItalicBox = $FDD587

;; The box for the style underline.
UnderlineBox = $FDD5A7

;; The box for the style outline.
OutlineBox = $FDD5C7

;; The box for the style shadow.
ShadowBox = $FDD5E7

;; The title of the fonts.
FontTitle = $FDD607

;; The title of the sizes.
SizeTitle = $FDD627

;; The title of the styles.
StyleTitle = $FDD647

;; A text of the dialog.
FontText = $FDD667

;; A text of the dialog.
StyleText = $FDD66D

;; A text of the dialog.
SizeText = $FDD674

;; A text that no template here has.
OtherText = $FDD67A

;; Another one.
OtherSizeText = $FDD680

;; A text of the dialog.
OkText = $FDD686

;; A text of the dialog.
CancelText = $FDD689

;; A text of the dialog.
PlainText = $FDD690

;; A text of the dialog.
BoldText = $FDD696

;; A text of the dialog.
ItalicText = $FDD69B

;; A text of the dialog.
UnderlineText = $FDD6A2

;; A text of the dialog.
OutlineText = $FDD6AC

;; A text of the dialog.
ShadowText = $FDD6B4

;; The standard keystroke translation table: the character of each key, without Option and with it. The characters are
;; the Macintosh's.
StandardKeyTable = $FDD6BB

;; The dead keys of <StandardKeyTable>, and the place of each one's replacements in words from here.
StandardDeadKeys = $FDD7BB

;; The characters after the grave accent: the next key, and the character of both.
GraveCharacters = $FDD7C7

;; The characters after the circumflex: the next key, and the character of both.
CircumflexCharacters = $FDD7D7

;; The characters after the acute accent: the next key, and the character of both.
AcuteCharacters = $FDD7E5

;; The characters after the tilde: the next key, and the character of both.
TildeCharacters = $FDD7F5

;; The characters after the diaeresis: the next key, and the character of both.
DiaeresisCharacters = $FDD803

;; GetROMResource: loads a resource, or finds it in the ROM.
;; Out: A = 0 or the error, carry = set for an error
GetROMResource = $FDD819

;; ReleaseROMResource: gives a resource back to the Resource Manager. One of the ROM's needs nothing.
;; Out: A = 0, carry = clear
ReleaseROMResource = $FDD8AD

