; retrocore: style=strict
;; The trap words the Macintosh Plus's ROM itself uses, and those the 64K ROM does
;;
;; The names are those of *Inside Macintosh*, Volume III, appendix C (INSIDEMAC3) and Volume IV, appendix B
;; (INSIDEMAC4), whose macros have a line under before them: `_NewPtr` there is `Trap NewPtr` here. They don't list
;; <Traps::InitFileSystem>, <Traps::InitEventQueue> and <Traps::GetScreenBits>, whose names are this source's own.

;; Calls a routine of the Operating System or the Toolbox by its trap word.
;; Parameters:
;;   name = the routine, one of <Traps>' names
;;   flags = for a routine of the Operating System, what else to ask of it, such as <IN_SYSTEM>
.macro Trap name, flags
    .ifblank flags
        .dbyt Traps::name
    .else
        .dbyt Traps::name | (flags)
    .endif
.endmacro

;; For a memory call, uses the system heap instead of the current one. For most others it is a flag of their own.
IN_SYSTEM = $0400

;; For a memory call that makes a block, clears the block.
CLEAR = $0200

;; For a File Manager's or a driver's call, doesn't wait until it is done.
;; Also: ASYNC (INSIDEMAC2)
ASYNCHRONOUS = $0400

;; For <Traps::CmpString>, takes letters with marks, such as accents, as those without.
;; Also: MARKS (INSIDEMAC3)
IGNORE_MARKS = $0200

;; For <Traps::CmpString>, takes small letters as other ones than the capitals.
;; Also: CASE (INSIDEMAC3)
MATCH_CASE = $0400

;; The trap words. One from $A800 calls the Toolbox, which takes its parameters on the stack. One below calls the
;; Operating System, which takes them in registers; the dispatcher keeps A0 for the caller unless the word has $0100.
.scope Traps

;; Opens a file or a driver.
Open = $A000

;; Closes a file or a driver.
Close = $A001

;; Reads from a file or a driver.
Read = $A002

;; Writes to a file or a driver.
Write = $A003

;; Asks something of a driver, by a code.
Control = $A004

;; Gets something from a driver, by a code.
Status = $A005

;; Makes an empty file.
Create = $A008

;; Opens a file's resource fork.
OpenRF = $A00A

;; Gets a file's information.
GetFileInfo = $A00C

;; Changes what the catalog says about a file.
SetFileInfo = $A00D

;; Takes a volume away.
UnmountVol = $A00E

;; Mounts the volume in a drive.
MountVol = $A00F

;; Gets a file's length.
GetEOF = $A011

;; Sets the length of an open file.
SetEOF = $A012

;; Writes what is left in memory to a volume.
FlushVol = $A013

;; Gets the volume that is used when none is named.
GetVol = $A014

;; Sets the volume that is used when none is named.
SetVol = $A015

;; Ejects a volume's disk.
Eject = $A017

;; Makes a heap zone.
InitZone = $A019

;; Gets how many bytes of the heap are free.
FreeMem = $A01C

;; Gives a block back that isn't to move.
DisposPtr = $A01F

;; Changes the size of a block that isn't to move.
SetPtrSize = $A020

;; Gets the length of a block that doesn't move.
GetPtrSize = $A021

;; Frees a relocatable block, by its handle.
DisposHandle = $A023

;; Changes the size of a handle's block.
SetHandleSize = $A024

;; Gets the size of a relocatable block.
GetHandleSize = $A025

;; Gives a handle a new block, in place of one that was purged.
ReallocHandle = $A027

;; Keeps a handle's block from moving.
HLock = $A029

;; Lets a handle's block move again.
HUnlock = $A02A

;; Purges a relocatable block.
EmptyHandle = $A02B

;; Makes the application's heap zone afresh.
InitApplZone = $A02C

;; Sets how far the application's heap zone may grow.
SetApplLimit = $A02D

;; Copies bytes: D0 of them, from (A0) to (A1).
BlockMove = $A02E

;; Puts an event in the event queue.
PostEvent = $A02F

;; Gets the next event and leaves it in the queue.
OSEventAvail = $A030

;; Takes an event from the event queue.
GetOSEvent = $A031

;; Takes events of some kinds out of the queue.
FlushEvents = $A032

;; Adds a task to the vertical blanking's.
VInstall = $A033

;; Takes a task out of the vertical blanking's queue.
VRemove = $A034

;; Puts a volume offline: its files stay open, but the disk is no longer in a drive to the File Manager.
Offline = $A035

;; Writes the settings to the clock chip's memory.
WriteParam = $A038

;; Waits a number of ticks.
Delay = $A03B

;; Compares two strings.
CmpString = $A03C

;; Makes a driver's device control entry.
DrvrInstall = $A03D

;; Copies the clock chip's parameter memory and time to low memory.
InitUtil = $A03F

;; Makes room for a block as low as it can be in the heap.
ResrvMem = $A040

;; Changes the address of a trap's routine. Only the Macintosh Classic's ROM uses it.
SetTrapAddress = $A047

;; Lets a block be purged.
HPurge = $A049

;; Keeps a block from being purged.
HNoPurge = $A04A

;; Sets a heap zone's grow zone function.
SetGrowZone = $A04B

;; Moves a heap zone's blocks together.
CompactMem = $A04C

;; Discards blocks of the heap that may be read again.
PurgeMem = $A04D

;; Adds a drive to the drives' queue.
AddDrive = $A04E

;; Goes over the drivers in RAM again, after a heap has been made afresh.
RDrvrInstall = $A04F

;; Compares two strings for their order.
RelString = $A050

;; Reads some of the clock chip's 256 bytes.
ReadMoreSettings = $A051

;; Writes some of the clock chip's 256 bytes.
WriteMoreSettings = $A052

;; Changes a string's letters to capitals.
UprString = $A054

;; Takes the flags off an address.
StripAddress = $A055

;; Sets where the application's heap starts, after the system's.
SetAppBase = $A057

;; Adds a task to the <TimeManager>'s.
InsTime = $A058

;; Takes a task from the <TimeManager>'s.
RmvTime = $A059

;; Has a task of the <TimeManager>'s run after some milliseconds.
PrimeTime = $A05A

;; Calls the hierarchical file system's routines, by a number.
HFSDispatch = $A060

;; Finds how large a block would be free if all were moved together, without moving any.
MaxBlock = $A061

;; Moves a relocatable block to the end of its heap zone.
MoveHHi = $A064

;; Gets how many bytes the stack can still grow.
StackSpace = $A065

;; Notes that a block has a resource.
HSetRBit = $A067

;; Notes that a block has no resource.
HClrRBit = $A068

;; Gets a block's flags.
HGetState = $A069

;; Sets a block's flags.
HSetState = $A06A

;; Sets up the File Manager: <InitFileSystem>.
InitFileSystem = $A06C

;; Sets up the event queue: <InitEventQueue>.
InitEventQueue = $A06D

;; Calls the Slot Manager's routines, by a number, in a computer that has slots. Only the Macintosh Classic's ROM uses
;; it.
SlotManager = $A06E

;; Runs a test of the self-test. Only the Macintosh Classic's ROM uses it.
RunSelfTest = $A06B

;; Counts the devices on the Apple Desktop Bus.
CountADBs = $A077

;; Gets what is known of a device on the Apple Desktop Bus, by its place in the list.
GetIndADB = $A078

;; Gets what is known of a device on the Apple Desktop Bus, by its address.
GetADBInfo = $A079

;; Sends a command on the Apple Desktop Bus.
ADBOp = $A07C

;; Gets the disk to start from.
GetDefaultStartup = $A07D

;; Gets or sets how long the ROM waits for a hard disk.
InternalWait = $A07F

;; Says what the computer and its system are. Only the Macintosh Classic's ROM uses it, which puts a routine in its
;; place.
SysEnvirons = $A090

;; Makes a block that doesn't move, of D0 bytes, and gives its address in A0.
NewPtr = $A11E

;; Makes a block that may move, of D0 bytes, and gives its handle in A0.
NewHandle = $A122

;; Finds the heap zone of a relocatable block.
HandleZone = $A126

;; Finds a relocatable block's handle by its address.
RecoverHandle = $A128

;; Gets the address of a trap's routine.
GetTrapAddress = $A146

;; Makes a handle that has no block yet.
NewEmptyHandle = $A166

;; Gets a volume's information, with what the hierarchical file system adds.
HGetVInfo = $A207

;; Makes a directory a working directory: <HFSDispatch> with 1 in D0.
OpenWD = $A260

;; Sets up the menu bar with a definition procedure.
InitProcMenu = $A808

;; Scrolls an edited text, but not past its ends.
TEPinScroll = $A812

;; Says whether text scrolls when the mouse is dragged out of it.
TEAutoView = $A813

;; Calls the SCSI Manager's routines, by a number on the stack: a <ScsiCall>.
SCSIDispatch = $A815

;; Copies the points of an image where another image, the mask, is black. Only the Macintosh Classic's ROM uses it.
CopyMask = $A817

;; Gets the screen as a bit map.
GetScreenBits = $A833

;; Gets where QuickDraw's masks are.
GetMaskTable = $A836

;; Measures a text, by where each character ends.
MeasureText = $A837

;; Multiplies two fractions.
FracMul = $A84A

;; Sets the cursor's image.
SetCursor = $A851

;; Hides the cursor.
HideCursor = $A852

;; Shows the cursor again.
ShowCursor = $A853

;; Hides the cursor until the mouse moves.
ObscureCursor = $A856

;; Gets a random number.
Random = $A861

;; Multiplies two longs.
LongMul = $A867

;; Multiplies two fixed-point numbers.
FixMul = $A868

;; Divides two words to a fixed-point number.
FixRatio = $A869

;; Rounds a fixed-point number to a whole one.
FixRound = $A86C

;; Sets up a drawing port, whose regions the caller has made.
InitPort = $A86D

;; Sets up QuickDraw.
InitGraf = $A86E

;; Opens a drawing port for the whole screen.
OpenPort = $A86F

;; Changes a point from the screen's coordinates to the port's.
GlobalToLocal = $A871

;; Makes a drawing port the current one.
SetPort = $A873

;; Gets the drawing port in use.
GetPort = $A874

;; Changes the size of the port's rectangle.
PortSize = $A876

;; Moves the drawing port's rectangle to a point of its bits.
MovePortTo = $A877

;; Sets the port's clipping region from another region.
SetClip = $A879

;; Copies the port's clipping region.
GetClip = $A87A

;; Makes the port's clipping region a rectangle.
ClipRect = $A87B

;; Closes a drawing port.
ClosePort = $A87D

;; Adds a point to another.
AddPt = $A87E

;; Subtracts a point from another.
SubPt = $A87F

;; Draws a character.
DrawChar = $A883

;; Draws a string, whose first byte is its length.
DrawString = $A884

;; Draws characters.
DrawText = $A885

;; Finds the width of some text.
TextWidth = $A886

;; Sets the port's font.
TextFont = $A887

;; Sets the port's text style.
TextFace = $A888

;; Gets the measures of the port's font.
GetFontInfo = $A88B

;; Finds a string's width.
StringWidth = $A88C

;; Gets a character's width.
CharWidth = $A88D

;; Draws a line to a point.
LineTo = $A891

;; Moves the pen to a point.
MoveTo = $A893

;; Moves the pen by a distance.
Move = $A894

;; Hides the port's pen.
HidePen = $A896

;; Shows the port's pen.
ShowPen = $A897

;; Copies the port's pen.
GetPenState = $A898

;; Sets the port's pen from a copy.
SetPenState = $A899

;; Gets the pen's place.
GetPen = $A89A

;; Sets the pen's size.
PenSize = $A89B

;; Sets how the pen changes the image.
PenMode = $A89C

;; Sets the pen's pattern.
PenPat = $A89D

;; Sets the pen to one black pixel.
PenNormal = $A89E

;; Draws a rectangle's outline.
FrameRect = $A8A1

;; Fills a rectangle with the pen's pattern.
PaintRect = $A8A2

;; Fills a rectangle with the background.
EraseRect = $A8A3

;; Inverts a rectangle.
InverRect = $A8A4

;; Fills a rectangle with a pattern.
FillRect = $A8A5

;; Sets a rectangle's sides. Only the Macintosh Classic's ROM uses it.
SetRect = $A8A7

;; Moves a rectangle.
OffsetRect = $A8A8

;; Makes a rectangle smaller on every side, or larger.
InsetRect = $A8A9

;; Finds what two rectangles have in common.
SectRect = $A8AA

;; Tells whether a point is in a rectangle.
PtInRect = $A8AD

;; Finds whether a rectangle is empty.
EmptyRect = $A8AE

;; Draws the outline of a rectangle with round corners.
FrameRoundRect = $A8B0

;; Erases a rectangle with round corners.
EraseRoundRect = $A8B2

;; Inverts a rectangle with round corners.
InverRoundRect = $A8B3

;; Fills a rectangle with round corners.
FillRoundRect = $A8B4

;; Draws an oval's outline.
FrameOval = $A8B7

;; Fills an oval with the pen's pattern.
PaintOval = $A8B8

;; Gets the bytes back that <PackBits> packed.
UnpackBits = $A8D0

;; Draws a region's outline.
FrameRgn = $A8D2

;; Paints a region.
PaintRgn = $A8D3

;; Erases a region.
EraseRgn = $A8D4

;; Fills a region with a pattern.
FillRgn = $A8D6

;; Makes an empty region.
NewRgn = $A8D8

;; Frees a region.
DisposRgn = $A8D9

;; Starts collecting lines for a region.
OpenRgn = $A8DA

;; Makes a region from the lines that were collected.
CloseRgn = $A8DB

;; Copies a region into another.
CopyRgn = $A8DC

;; Makes a region empty.
SetEmptyRgn = $A8DD

;; Makes a region a rectangle, given by its edges.
SetRecRgn = $A8DE

;; Makes a region a rectangle.
RectRgn = $A8DF

;; Moves a region.
OfsetRgn = $A8E0

;; Shrinks or grows a region.
InsetRgn = $A8E1

;; Finds whether a region is empty.
EmptyRgn = $A8E2

;; Finds whether two regions are equal.
EqualRgn = $A8E3

;; Finds what two regions have in common.
SectRgn = $A8E4

;; Joins two regions.
UnionRgn = $A8E5

;; Takes a region out of another.
DiffRgn = $A8E6

;; Finds what is in just one of two regions.
XorRgn = $A8E7

;; Finds whether a point is in a region.
PtInRgn = $A8E8

;; Finds whether a rectangle touches a region.
RectInRgn = $A8E9

;; Copies an image.
CopyBits = $A8EC

;; Scrolls what is in a rectangle.
ScrollRect = $A8EF

;; Frees a picture.
KillPicture = $A8F5

;; Draws a picture.
DrawPicture = $A8F6

;; Prints: the long on the stack says which routine.
PrGlue = $A8FD

;; Sets up the Font Manager.
InitFonts = $A8FE

;; Gets the font for a text.
FMSwapFont = $A901

;; Drags a region's gray outline with the mouse.
DragGrayRgn = $A905

;; Makes a relocatable block with a copy of a string.
NewString = $A906

;; Puts another string in such a block.
SetString = $A907

;; Shows or hides a window without changing the order.
ShowHide = $A908

;; Finds the part of a window that can be seen.
CalcVis = $A909

;; Finds the visible parts of the windows from one on that a region touches.
CalcVBehind = $A90A

;; Clips the Window Manager's port to what no window in front covers.
ClipAbove = $A90B

;; Draws the part of a window that a region has uncovered.
PaintOne = $A90C

;; Draws the parts of windows from one on that a region has uncovered.
PaintBehind = $A90D

;; Keeps a window's regions before it changes.
SaveOld = $A90E

;; Draws what a window's change has covered and uncovered.
DrawNew = $A90F

;; Finds a window that has to be drawn again.
CheckUpdate = $A911

;; Makes a window.
NewWindow = $A913

;; Shows a window.
ShowWindow = $A915

;; Moves a window.
MoveWindow = $A91B

;; Draws a window as the active one or not.
HiliteWindow = $A91C

;; Follows the mouse in a window's close box.
TrackGoAway = $A91E

;; Makes a window the active one.
SelectWindow = $A91F

;; Starts drawing the part of a window that has to be drawn again.
BeginUpdate = $A922

;; Ends such drawing.
EndUpdate = $A923

;; Finds the first window that can be seen.
FrontWindow = $A924

;; Drags a window with the mouse.
DragWindow = $A925

;; Drags a region's outline with the mouse, in the pattern of <DragPattern>.
DragTheRgn = $A926

;; Has a region of the port's window drawn again.
InvalRgn = $A927

;; Has a rectangle of the port's window drawn again.
InvalRect = $A928

;; Says that a rectangle of the port's window needs no drawing.
ValidRect = $A92A

;; Finds which part of which window a point is in.
FindWindow = $A92C

;; Closes a window whose record isn't the heap's.
CloseWindow = $A92D

;; Sets up the Menu Manager.
InitMenus = $A930

;; Adds items to a menu's end.
AppendMenu = $A933

;; Takes all menus out of the menu bar.
ClearMenuBar = $A934

;; Puts a menu in the menu bar.
InsertMenu = $A935

;; Draws the menu bar.
DrawMenuBar = $A937

;; Inverts a menu's title.
HiliteMenu = $A938

;; Copies the list of menus.
GetMenuBar = $A93B

;; Sets the list of menus from a copy.
SetMenuBar = $A93C

;; Finds a menu's width and height.
CalcMenuSize = $A948

;; Draws an icon in a rectangle.
PlotIcon = $A94B

;; Inverts the menu bar, or a menu's title.
FlashMenuBar = $A94C

;; Finds the point in a rectangle that is nearest to another.
PinRect = $A94E

;; Counts a menu's items.
CountMItems = $A950

;; Draws a window's controls in a region.
UpdtControl = $A953

;; Makes a control.
NewControl = $A954

;; Takes a control away.
DisposControl = $A955

;; Takes all of a window's controls away.
KillControls = $A956

;; Shows a control.
ShowControl = $A957

;; Hides a control.
HideControl = $A958

;; Moves a control.
MoveControl = $A959

;; Draws a control's part as pressed, or the control as inactive.
HiliteControl = $A95D

;; Sets a control's title.
SetCTitle = $A95F

;; Sets a control's value.
SetCtlValue = $A963

;; Finds which part of a control a point is in.
TestControl = $A966

;; Follows the mouse in a control.
TrackControl = $A968

;; Draws a window's controls.
DrawControls = $A969

;; Finds which control of a window a point is in.
FindControl = $A96C

;; Takes an entry from a queue.
Dequeue = $A96E

;; Puts an entry at the end of a queue.
Enqueue = $A96F

;; Gets the next event.
GetNextEvent = $A970

;; Gets the next event without taking it.
EventAvail = $A971

;; Gets the mouse's position in the port.
GetMouse = $A972

;; Finds whether the mouse's button is still down since it was pressed.
StillDown = $A973

;; Finds whether the mouse's button is down.
Button = $A974

;; Gets the ticks since the system started.
TickCount = $A975

;; Gets which keys are down.
GetKeys = $A976

;; Does as <StillDown>, and takes the event of the button's release.
WaitMouseUp = $A977

;; Makes a dialog.
NewDialog = $A97D

;; Finds whether an event is for a dialog.
IsDialogEvent = $A97F

;; Handles a dialog's event.
DialogSelect = $A980

;; Draws a dialog.
DrawDialog = $A981

;; Closes a dialog whose record isn't the heap's.
CloseDialog = $A982

;; Closes a dialog and frees its record.
DisposDialog = $A983

;; Gets a dialog's item.
GetDItem = $A98D

;; Handles events until one of a dialog's items is chosen.
ModalDialog = $A991

;; Has the Resource Manager forget a resource, which stays in memory.
DetachResource = $A992

;; Opens the System file's resources.
InitResources = $A995

;; Closes all resource files but the system's.
RsrcZoneInit = $A996

;; Opens a resource file.
OpenResFile = $A997

;; Writes a resource file's changes.
UpdateResFile = $A999

;; Closes a resource file.
CloseResFile = $A99A

;; Says whether getting a resource loads it.
SetResLoad = $A99B

;; Counts the resources of a type.
CountResources = $A99C

;; Gets a resource of a type by its place.
GetIndResource = $A99D

;; Gets a resource, by its type and number.
GetResource = $A9A0

;; Gets a resource by its type and name.
GetNamedResource = $A9A1

;; Loads a resource whose block was purged.
LoadResource = $A9A2

;; Gives back a resource's memory.
ReleaseResource = $A9A3

;; Gets a resource's attributes.
GetResAttrs = $A9A6

;; Gets a resource's number, type and name.
GetResInfo = $A9A8

;; Writes a resource to its file.
WriteResource = $A9B0

;; Gives an event to a desk accessory if it is for one.
SystemEvent = $A9B2

;; Gives the desk accessories time.
SystemTask = $A9B4

;; Gives a choice from a desk accessory's menu to it.
SystemMenu = $A9B5

;; Closes a desk accessory.
CloseDeskAcc = $A9B7

;; Gets a pattern from a resource.
GetPattern = $A9B8

;; Gets a string from a resource.
GetString = $A9BA

;; Gets an icon from a resource.
GetIcon = $A9BB

;; Makes a control from a resource.
GetNewControl = $A9BE

;; Gets a menu from a resource.
GetRMenu = $A9BF

;; Finds the characters of a key, with a table of a 'KCHR' resource.
KeyTrans = $A9C3

;; Opens a resource file, with a permission.
OpenRFPerm = $A9C4

;; Finds a resource's entry in its map.
RsrcMapEntry = $A9C5

;; Beeps.
SysBeep = $A9C8

;; Shows a system error.
SysError = $A9C9

;; Frees an edit record and its text.
TEDispose = $A9CD

;; Draws text in a rectangle.
TextBox = $A9CE

;; Sets an edit record's text.
TESetText = $A9CF

;; Finds where a text's lines start.
TECalText = $A9D0

;; Selects a part of an edited text.
TESetSelect = $A9D1

;; Makes an edit record.
TENew = $A9D2

;; Draws a text's lines in a rectangle.
TEUpdate = $A9D3

;; Follows the mouse and selects text.
TEClick = $A9D4

;; Copies the selected text to the scrap.
TECopy = $A9D5

;; Removes the selected text.
TEDelete = $A9D7

;; Shows a text's selection.
TEActivate = $A9D8

;; Hides a text's selection.
TEDeactivate = $A9D9

;; Blinks the caret.
TEIdle = $A9DA

;; Types a character in a text.
TEKey = $A9DC

;; Scrolls a text.
TEScroll = $A9DD

;; Finds, replaces, inserts or removes bytes in a relocatable block.
Munger = $A9E0

;; Copies a relocatable block to a new one.
HandToHand = $A9E1

;; Copies bytes into a relocatable block, which takes their size.
PtrToXHand = $A9E2

;; Copies bytes to a new relocatable block.
PtrToHand = $A9E3

;; Finds all the packages, but doesn't load them.
InitAllPacks = $A9E6

;; Calls the floating-point package, PACK 4.
FP68K = $A9EB

;; Adds bytes to the end of a relocatable block.
PtrAndHand = $A9EF

;; Loads a segment and jumps to one of its routines.
LoadSeg = $A9F0

;; Starts a program.
Launch = $A9F2

;; Reads the desk scrap into memory.
LodeScrap = $A9FB

;; Empties the desk scrap.
ZeroScrap = $A9FC

;; Gets data of a type from the desk scrap.
GetScrap = $A9FD

;; Adds data to the desk scrap.
PutScrap = $A9FE

;; Enters the debugger.
Debugger = $A9FF

;; Frees a picture's description in colour. The SE has no such routine.
DisposPixMap = $AA04

.endscope
