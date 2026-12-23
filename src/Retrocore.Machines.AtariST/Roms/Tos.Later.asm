; retrocore: style=strict
;; TOS 1.04: WHAT IS STILL TO COME
;;
;; Addresses in the part of the ROM that has no source here yet. Each goes as its part arrives.

;; Lets the other processes run, and goes on when it is this one's turn again.
GiveWay = $FDCE10

;; Keeps the interrupts out, until <UnlockInterrupts>.
LockInterrupts = $FDCE24

;; Lets the interrupts in again.
UnlockInterrupts = $FDCE30

;; Keeps the interrupts out until <EnableInterrupts>, without keeping the status as <LockInterrupts> does.
DisableInterrupts = $FDCE38

;; Lets all interrupts in.
EnableInterrupts = $FDCE3E

;; The bits of the drives that exist.
ReadDrives = $FDCF1C

;; GEMDOS's `Fsfirst`.
CallFsfirst = $FDCF82

;; GEMDOS's `Fsnext`.
CallFsnext = $FDCFAC

;; GEMDOS's `Fopen`.
CallFopen = $FDCFB8

;; GEMDOS's `Fread`.
CallFread = $FDCFDE

;; GEMDOS's `Fwrite`.
CallFwrite = $FDCFE2

;; GEMDOS's `Dcreate`.
CallDcreate = $FDD02A

;; GEMDOS's `Fdatime`, to set the time.
CallFdatime = $FDD04E

;; Finds a disk's label.
ReadDiskLabel = $FDD068

;; GEMDOS's `Frename`.
CallFrename = $FDD0D0

;; GEMDOS's `Malloc`.
CallMalloc = $FDD0EA

;; The size of the largest free memory.
MeasureFreeMemory = $FDD118

;; GEMDOS's `Dgetdrv`.
CallDgetdrv = $FDD132

;; GEMDOS's `Fsetdta`.
CallFsetdta = $FDD136

;; GEMDOS's `Fclose`.
CallFclose = $FDD13A

;; GEMDOS's `Dsetpath`.
CallDsetpath = $FDD13E

;; GEMDOS's `Dsetdrv`.
CallDsetdrv = $FDD142

;; GEMDOS's `Fattrib`.
CallFattrib = $FDD146

;; GEMDOS's `Fdelete`.
CallFdelete = $FDD14A

;; GEMDOS's `Ddelete`.
CallDdelete = $FDD14E

;; GEMDOS's `Fcreate`.
CallFcreate = $FDD152

;; GEMDOS's `Mfree`.
CallMfree = $FDD156

;; Makes a folder the current one of a drive, and the drive the current one.
GoToFolder = $FDD192

;; Gives the trap 2 back to the VDI alone.
GiveBackGemTrap = $FDD1B0

;; Has the trap 2 go to the AES.
TakeGemTrap = $FDD1BC

;; Gives GEMDOS its routine for critical errors back.
GiveBackErrorRoutine = $FDD1F2

;; Has the AES show the critical errors.
TakeErrorRoutine = $FDD1FA

;; A product of two longs.
MultiplyNumbers = $FDD318

;; A quotient of two longs.
DivideNumbers = $FDD36C

;; Draws a file's line of text.
DrawListedFile = $FDD49C

;; Loads and starts the accessories.
LoadAccessories = $FDDAA2

;; Gives the accessories' memory back.
FreeAccessories = $FDDB68

;; Starts the process of the screen manager.
StartScreenManager = $FDE112

;; The AES's `appl_read` and `appl_write`.
PassMessage = $FDF926

;; The AES's `evnt_button`.
WaitForButton = $FDFBFA

;; The AES's `evnt_multi`.
WaitForEvents = $FDFCEE

;; The AES's `evnt_dclick`.
SetClickSpeed = $FDFFB4

;; The AES's `form_alert`.
ShowAlert = $FE0338

;; The AES's `form_do`.
RunDialog = $FE0752

;; The AES's `form_dial`.
PrepareDialog = $FE0894

;; The AES's `form_error`.
ShowGemdosError = $FE099A

;; The AES's `graf_growbox`.
GrowBox = $FE167A

;; The AES's `graf_shrinkbox`.
ShrinkBox = $FE16B4

;; The AES's `graf_rubberbox`.
DragRubberBox = $FE1900

;; The AES's `graf_mkstate`.
ReadMouseState = $FE1AA2

;; Gives back the memory for what is under a menu.
FreeMenuSave = $FE1ACA

;; Calls the VDI with a number of points and words.
CallVdi = $FE1AEC

;; Calls the VDI with one word.
CallVdiWithWord = $FE1B0A

;; Opens the VDI's workstation for the screen, and works out the AES's measures.
OpenGemScreen = $FE1B22

;; Prints the screen.
PrintGemScreen = $FE1B7C

;; Changes between the screen for text and that for graphics.
SwitchScreen = $FE1B80

;; Closes the VDI's workstation.
CloseGemScreen = $FE1BF8

;; Gives the VDI a routine for the timer: `vex_timv`.
SetVdiRoutine = $FE1D32

;; Gives the mouse pointer a shape.
SetMouseShape = $FE1D52

;; Hides the mouse pointer.
HideMouse = $FE1D8C

;; Shows the mouse pointer again.
ShowMouse = $FE1DA8

;; The VDI's `v_pline`.
VdiPolyline = $FE1E14

;; The VDI's `vs_clip`.
VdiClip = $FE1E28

;; The VDI's `vst_height`.
VdiTextHeight = $FE1E3C

;; The VDI's `vr_recfl`.
VdiFill = $FE1E6A

;; The VDI's `vro_cpyfm`.
VdiCopyOpaque = $FE1E7A

;; The VDI's `vrt_cpyfm`.
VdiCopyTransparent = $FE1E8C

;; The VDI's `vr_trnfm`.
VdiConvertForm = $FE1EA2

;; The VDI's `vsl_width`.
VdiLineWidth = $FE1EAC

;; Sets or takes back a bit of an object's state, for a menu's items.
ChangeObjectState = $FE1F2E

;; The AES's `menu_bar`.
ShowMenuBar = $FE2316

;; Tells the accessories to close: the first step of the AES's `appl_exit`.
CloseAccessories = $FE24A0

;; The AES's `form_center`.
CenterDialog = $FE2552

;; The AES's `objc_draw`.
DrawObjects = $FE3334

;; The AES's `objc_find`.
FindObject = $FE33B4

;; The AES's `objc_add`.
AddObject = $FE34C6

;; The AES's `objc_order`.
ReorderObject = $FE35CA

;; The AES's `objc_change`.
ChangeObject = $FE369A

;; The AES's `objc_offset`.
FindObjectPlace = $FE3890

;; The AES's `rsrc_free`.
FreeResource = $FE3D4A

;; The AES's `rsrc_gaddr`.
FindResource = $FE3D78

;; The AES's `shel_write`.
SetProgramToRun = $FE3FC0

;; The AES's `shel_get`.
GetDesktopText = $FE4006

;; The AES's `shel_put`.
PutDesktopText = $FE4020

;; Prepares the screen for GEM.
SwitchToGraphics = $FE403A

;; Finds the name at the end of a path.
FindFileName = $FE40EC

;; Runs the Desktop and the programs by turns.
RunShell = $FE4312

;; Prepares the windows.
StartWindows = $FE546C

;; The AES's `wind_create`.
CreateWindow = $FE5680

;; The AES's `wind_open`.
OpenWindow = $FE5758

;; The AES's `wind_close`.
CloseWindow = $FE576E

;; The AES's `wind_delete`.
DeleteWindow = $FE5784

;; The AES's `wind_get`.
GetWindowField = $FE57A0

;; The AES's `wind_set`.
SetWindowField = $FE5888

;; The AES's `wind_find`.
FindWindowAt = $FE5A44

;; The AES's `wind_update`.
LockScreen = $FE5A60

;; The AES's `wind_calc`.
FindWindowSize = $FE5AA4

;; Calls the VDI with what is in its arrays.
RunVdiCall = $FE5B88

;; A product divided by a number, rounded.
ScaleRounded = $FE5B9C

;; Copies a text and counts its characters.
CopyText = $FE5C00

;; Makes a word of each character of a text.
TextToWords = $FE5C14

;; Copies words.
CopyWordsDown = $FE5C2C

;; Copies bytes.
CopyBytesDown = $FE5C42

;; Makes a rectangle of four words.
MakeRectangle = $FE5C82

;; Copies a rectangle.
CopyRectangle = $FE5C8E

;; Whether two rectangles are the same.
IsSameRectangle = $FE5CD0

;; Makes a rectangle of what two have in common.
IntersectRectangles = $FE5CE6

;; Makes the smallest rectangle that has two in it.
UniteRectangles = $FE5D50

;; Moves a rectangle so that it is in another.
KeepInRectangle = $FE5DA8

;; Copies bytes, with the count first.
CopyCountedBytes = $FE5DF2

;; The smaller of two numbers.
GetSmaller = $FE5E06

;; The larger of two numbers.
GetLarger = $FE5E12

;; Fills memory.
FillMemory = $FE5E22

;; Makes a capital of a small letter.
ToCapital = $FE5E38

;; The length of a text.
MeasureText = $FE5E50

;; Whether two texts are the same.
IsSameText = $FE5E60

;; Copies a text and tells where it ends.
CopyTextToEnd = $FE5E7C

;; Copies a text up to a character.
CopyTextUpTo = $FE5E88

;; Adds a text to the end of another.
AppendText = $FE5E9E

;; Finds a character in a text.
FindCharacter = $FE5EB2

;; Which of two texts comes first.
CompareTexts = $FE5EC6

;; Spreads a file's name to the eight and three places of a form.
SplitFileName = $FE5EE8

;; Makes a file's name of the eight and three places.
JoinFileName = $FE5F1C

;; Puts a text into a dialog's object.
SetDialogText = $FE5F7A

;; Takes a text from a dialog's object.
GetDialogText = $FE5F9E

;; Gives a dialog's object one of two states.
SetDialogState = $FE5FB6

;; Which of some objects in a row is selected.
FindSelected = $FE5FD8

;; Whether an object is selected, taking the selection back.
TakeSelection = $FE6002

;; Puts numbers and texts into a text.
FormatText = $FE6038

;; Whether a name fits a pattern.
FitsPattern = $FE60F6

;; What <ButtonRoutine> does first.
IgnoreButton = $FE642E

;; The AES's routine for the timer's interrupt.
CountTick = $FE6430

;; Whether the cartridge has programs.
FindCartridgePrograms = $FE64F8

;; As `Fsfirst`, for the cartridge.
FindFirstCartridge = $FE6590

;; As `Fsnext`, for the cartridge.
FindNextCartridge = $FE65A2

;; Shows a file as text on the screen, or prints it.
TypeFile = $FE6680

;; The dialog that formats and copies floppy disks.
RunDiskDialog = $FE6A28

;; Shows one of the Desktop's alerts, <DesktopText>, that needs no values, and tells the button.
ShowPlainAlert = $FE7474

;; Calls the BIOS.
AskBios = $FE7550

;; Calls the XBIOS.
AskXbios = $FE7560

;; Makes GEMDOS forget what it keeps of the disk in a drive.
RenewDisk = $FE75AE

;; Changes to the resource of the AES or that of the Desktop, or copies the ROM's DESKTOP.INF.
ChooseResource = $FE76AC

;; Gives the resources' memory back.
FreeResources = $FE776A

;; Copies the ROM's resources to memory and prepares them.
CopyResources = $FE7784

;; Tells how many words of the AES's memory to clear, less 1.
MeasureGemMemory = $FE7846

;; The routine for the instructions $F000 to $FFFF.
GemCallTrap = $FE7850

;; The addresses of the routines that these instructions call.
GemCalls = $FE788E

;; The AES's block, which `os_magic` leads to: where its memory ends and where it starts.
GemBlock = $FE81FE

;; The disks' parameters that `Protobt` puts into a boot sector, for four formats.
BootSectorPrototypes = $FE820A

;; The keys that <EditLine> has a routine for: eight longs, the last 0.
LineKeys = $FE8454

;; The addresses of the routines, the last for all other keys.
LineKeyRoutines = $FE8474

;; For each number of bits from 0 to 15, a word with so many low bits set.
BitMasks = $FE8494

;; The long -1, for <FindEntry>.
FromTheStart = $FE84B4

;; The start of a directory's entry for itself, up to the time: the name, and 0 for the rest.
DotEntry = $FE84B8

;; The start of its entry for the directory that it is in, in the same way.
DotDotEntry = $FE84CE

;; The pattern `*.*`.
AllNames = $FE84E4

;; What <HaltOutOfMemory> says.
OutOfMemoryText = $FE84E8

;; The address <GemdosStackEnd>, a long.
GemdosStack = $FE854C

;; The days of each month from January's word on, with one before it. February has 28.
MonthDays = $FE8550

;; GEMDOS's calls (<GemdosCall>), by their numbers.
GemdosCalls = $FE856A

;; What a program's six standard handles stand for at first.
StandardHandles = $FE877A

;; The parts of <RunGemdosCall> for the calls 1 to 19 when a standard handle stands for a file: longs.
HandleCalls = $FE8780

;; `CON:`.
ConsoleName = $FE87CC

;; `con:`.
LowerConsoleName = $FE87D1

;; `AUX:`.
SerialName = $FE87D6

;; `aux:`.
LowerSerialName = $FE87DB

;; `PRN:`.
PrinterName = $FE87E0

;; `prn:`.
LowerPrinterName = $FE87E5

;; The smallest of the VDI's three fonts, with characters of 6 by 6 dots: its header (<FontHeader>).
Font6x6 = $FE87EA

;; The header of the font for 200 lines, with characters of 8 by 8 dots.
Font8x8 = $FE8EC6

;; The header of the font for 400 lines, with characters of 8 by 16 dots.
Font8x16 = $FEA922

;; The most points in a call, a word: 512. It is copied to <DeviceMostPoints>.
MostPoints = $FEA97C

;; The lines' first word, solid, and with it the patterns of the six line styles. Words, the first dot in bit 15.
LineStyles = $FEA97E

;; What a workstation has as its own fill pattern until the program sets one: 16 words.
OwnPatternAtFirst = $FEA98C

;; The number of lines less 1 of each of the <LaterPatterns>, a word.
LaterPatternsMask = $FEA9AC

;; The fill patterns from 8 on, of 8 words each.
LaterPatterns = $FEA9AE

;; The number of lines less 1 of each of the <FirstPatterns>, a word.
FirstPatternsMask = $FEAAAE

;; The eight shades that come first among the fill patterns, of 4 words each.
FirstPatterns = $FEAAB0

;; The number of lines less 1 of each of the <FirstHatches>, a word.
FirstHatchesMask = $FEAAF0

;; The first six hatches, of 8 words each.
FirstHatches = $FEAAF2

;; The number of lines less 1 of each of the <LaterHatches>, a word.
LaterHatchesMask = $FEAB52

;; The other six hatches, of 16 words each.
LaterHatches = $FEAB54

;; The pattern of a hollow shape, a word of 0.
HollowPattern = $FEAC14

;; The pattern of a solid one, a word of ones.
SolidPattern = $FEAC16

;; For 1 to 4 planes, the bits of a color's number. Words.
PlaneMasks = $FEAC18

;; What <DeviceTable> starts out with: 45 words, for the low resolution.
DeviceTableAtFirst = $FEAC20

;; What <DeviceSizes> starts out with: 12 words.
DeviceSizesAtFirst = $FEAC7A

;; What <DeviceDetails> starts out with: 45 words.
DeviceDetailsAtFirst = $FEAC92

;; For each color of a program, its number on the screen, whose bits are the planes'. Words.
ColorNumbers = $FEAD74

;; The way back: for each number on the screen, the program's color. Words.
ProgramColors = $FEAD94

;; The routines of the VDI's functions from 1 on: longs.
LowVdiCalls = $FEADB4

;; The routines of the functions from 100 on: longs.
HighVdiCalls = $FEAE50

;; The sine of each degree from 0 to 90 and one more, 32,767 standing for 1: words.
SineTable = $FEAED0

;; The parts of <GetSine> for the quarters of the circle: longs.
AngleParts = $FEAF88

;; The parts of <SetInputMode> for the devices 0 to 4: longs.
InputModeParts = $FEAF9C

;; The parts of <GetInputMode> for them.
InputModeAnswers = $FEAFB0

;; For each kind of marker, the address of its lines: longs. A list starts with the number of lines, and each line with
;; the number of its points.
MarkerLists = $FEAFC4

;; The parts of <DrawShape> for the shapes 1 to 10: longs.
ShapeParts = $FEAFDC

;; The parts of <ChoosePattern> for each <FillKind>: longs.
PatternParts = $FEB004

;; The parts of <DrawTextCall> for the places of the line in the characters, 0 to 5: longs.
LineParts = $FEB018

;; An empty text.
NoText = $FEB030

;; The path of a drive's root.
RootFolder = $FEB031

;; The path of drive C's root.
DriveCRoot = $FEB033

;; The name DESKTOP.INF.
DesktopFileName = $FEB036

;; Where <ReadInstalledItem> goes for the letters from C to T.
ItemLetterRoutines = $FEB042

;; Where <ReadDesktopFile> goes for the letters from C to Z.
SettingsRoutines = $FEB08A

;; Where <WriteDesktopFile> goes for the kinds of an item, <ItemKind>.
ItemKindRoutines = $FEB0EA

;; The end of a folder's path, `\*.*`.
FolderPattern = $FEB0FE

;; The pattern `*.*`.
AllFilesPattern = $FEB104

;; An empty text.
NoText2 = $FEB108

;; An empty text.
NoText3 = $FEB109

;; An empty text.
NoText4 = $FEB10A

;; An empty text.
NoText5 = $FEB10B

;; `%W`, a word for <FormatText>.
NumberFormat = $FEB10C

;; The end of a time from noon on: `pm`.
AfternoonText = $FEB10F

;; The end of a time before noon: `am`.
MorningText = $FEB112

;; `%L`, a long for <FormatText>.
SizeFormat = $FEB115

;; `%L`.
LongFormat = $FEB118

;; Five spaces.
NoFileCount = $FEB11B

;; Five spaces.
NoFolderCount = $FEB121

;; The rest of a path behind the drive's letter for all in its root: `:\*.*`.
DiskPattern = $FEB127

;; The same.
DropPattern = $FEB12E

;; An empty text.
NoFolders4 = $FEB134

;; The pattern `*`.
EveryName = $FEB135

;; The pattern `*`.
EveryKind = $FEB137

;; The root of <DesktopData::ITEMS>.
RootObject = $FEB13A

;; The objects 1 to 5 of <DesktopData::ITEMS>, for the desktop and the windows.
WindowObject = $FEB152

;; Where <OpenSelected> goes for each <ItemKind>.
OpenRoutines = $FEB16A

;; An empty text.
NoParameters = $FEB17E

;; The start of a path behind the drive's letter: `:\`.
RootText = $FEB180

;; A `\`.
PathSeparator = $FEB183

;; An empty text.
NoFolders = $FEB185

;; An empty text.
NoFolders2 = $FEB186

;; The pattern `*`.
AnyName = $FEB187

;; The pattern `*`.
AnyKind = $FEB189

;; An empty text.
NoFolders3 = $FEB18B

;; The pattern `*`.
AnyName2 = $FEB18C

;; The pattern `*`.
AnyKind2 = $FEB18E

;; A `\`.
FolderSeparator = $FEB190

;; <MenuItem> numbers and a 0: what a drive from C on has no use for.
OffForHardDisk = $FEB192

;; The lines in the menus, which can't be chosen.
MenuLines = $FEB196

;; What a program has no use for.
OffForProgram = $FEB19C

;; What a file or a folder has no use for.
OffForFile = $FEB1A0

;; What the drives A and B have no use for.
OffForFloppy = $FEB1A4

;; What the trash can has no use for.
OffForTrash = $FEB1A6

;; What needs a selected icon.
OffForNothing = $FEB1AC

;; What needs a window.
WindowItems = $FEB1B2

;; What needs a window, and the menu `View`.
WindowAndViewItems = $FEB1B6

;; What needs a single icon.
OffForMany = $FEB1C0

;; What the cartridge has no use for.
OffForCartridge = $FEB1C6

;; <MenuItem::NEW_FOLDER>.
NewFolderItem = $FEB1CC

;; The first line of each menu, and a 0: words.
MenuFirstLines = $FEB1CE

;; Where <UpdateMenu> goes for each <ItemKind>.
MenuKindRoutines = $FEB1D8

;; Where <ChooseFromFile> goes, from <MenuItem::OPEN> on.
FileMenuRoutines = $FEB1EC

;; Where <ChooseFromView> goes, from <MenuItem::ICONS> on.
ViewMenuRoutines = $FEB20C

;; Where <ChooseFromOptions> goes, from <MenuItem::INSTALL_DRIVE> on.
OptionsMenuRoutines = $FEB228

;; Where <HandleMessage> goes first, from <GemMessageKind::REDRAW> on.
WindowMessageRoutines = $FEB248

;; Where <HandleMessage> goes, from <GemMessageKind::MENU_CHOSEN> on.
MessageRoutines = $FEB26C

;; Where <StepWindow> goes for each <ScrollStep>.
StepRoutines = $FEB2B8
