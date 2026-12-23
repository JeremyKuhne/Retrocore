; retrocore: style=strict
;; TOS 1.04: WHAT IS STILL TO COME
;;
;; Addresses in the part of the ROM that has no source here yet. Each goes as its part arrives.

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

;; For GEMDOS's answers from -1 on down, the numbers of the alerts: bytes.
ErrorAlerts = $FEB2D8

;; Where <StartEvent> goes for each <EventKind>.
EventRoutines = $FEB2EA

;; The pattern of the accessories' files, `\*.ACC`.
AccessoryPattern = $FEB306

;; The path of a drive's root, for drive C.
DriveCFolder = $FEB30E

;; The path of a drive's root, for the drive from before.
AccessoryFolder = $FEB310

;; The <ScrollStep> for the objects of a window's bars, from <WindowObject::UP_ARROW> on: words.
BarSteps = $FEB312

;; Where <HandleWindowClick> goes for the objects of a window's borders, from <WindowObject::CLOSE_BOX> on.
BorderRoutines = $FEB324

;; The name of the screen manager's process, `SCRENMGR`, and an ending.
ScreenManagerName = $FEB368

;; The parts of <RunGemCall> for the AES's functions from 10 on.
GemRoutines = $FEB376

;; The time for a double click in milliseconds, for the speeds 0 to 4: words.
ClickTimes = $FEB54A

;; The first three words of an object that belongs to no other.
NoLinks = $FEB554

;; The texts of <ShowErrorAlert> for GEMDOS's errors.
ErrorTexts = $FEB55A

;; The default button of each, and whether the text takes the drive's letter.
ErrorButtons = $FEB568

;; The keys that <HandleDialogKey> has a routine for.
DialogKeys = $FEB576

;; The parts of <ShowGemdosError> for the errors from 2 to 18.
DosErrorRoutines = $FEB5AE

;; The pattern `*.*`.
AllNamesPattern = $FEB5F2

;; The pattern `\*.*`.
RootPattern = $FEB5F6

;; The parts of <RunFileSelector> for the objects from <FileSelector::PATH> on.
SelectorRoutines = $FEB5FC

;; An empty text.
NoPath = $FEB694

;; An empty text.
NoPattern = $FEB695

;; An empty text.
NoFileName = $FEB696

;; A space.
EmptyLine = $FEB697

;; A space, for a line without a name.
EmptyName = $FEB699

;; A space.
EmptyLine2 = $FEB69B

;; The letters that <IsAllowed> knows.
FieldLetters = $FEB69E

;; The keys that <EditField> has a routine for.
FieldKeys = $FEB6FE

;; The parts of <DrawObject> for the boxes of the objects' kinds, from <ObjectKind::BOX> on.
ShapeRoutines = $FEB72E

;; The parts of <DrawObject> for what is in the kinds' boxes, from <ObjectKind::TEXT> on.
ContentRoutines = $FEB75A

;; The parts of <GetResourceAddress> for the kinds of resources.
ResourceRoutines = $FEB786

;; The name of the variable with the folders to search.
PathVariable = $FEB7CA

;; An empty text.
NoProgram = $FEB7D0

;; An empty text.
NoCommandLine = $FEB7D1

;; The name of the process while no program runs.
NoProcessName = $FEB7D2

;; The kinds of the objects in <BorderObjects>: words.
BorderKinds = $FEB7D4

;; Their details: longs.
BorderDetails = $FEB7FA

;; The start of <TitleText> and <InfoText>.
BorderText = $FEB846

;; The parts of <FindWindowPlace>.
PlaceRoutines = $FEB862

;; The parts of <GetWindowField> for the fields from <WindowField::WORK_AREA> on.
GetFieldRoutines = $FEB876

;; The parts of <SetWindowField> for the fields from <WindowField::NAME> on.
SetFieldRoutines = $FEB8AE

;; The parts of <TakeObjectDetails> for the kinds of objects from <ObjectKind::BOX> on.
ObjectBorderRoutines = $FEB8EA

;; `*.ACC`.
AccessoryPattern2 = $FEB91E

;; An empty text.
NoProgram2 = $FEB924

;; An empty text.
NoCommandLine2 = $FEB925

;; An empty text.
NoProgram3 = $FEB926

;; An empty text.
NoProgram4 = $FEB927

;; The keys of <AskForMore>, longs, and behind them the addresses of the parts for them.
ViewerKeys = $FEB928

;; The end of a line.
LineEnd = $FEB980

;; The end of a line.
LineEnd2 = $FEB983

;; The start of a line, for <DesktopText::MORE>.
LineStart = $FEB986

;; The VT52 codes to clear a line, and its start.
ClearLine = $FEB988

;; The end of a line.
LineEnd3 = $FEB98D

;; The end of a line.
LineEnd4 = $FEB990

;; The buttons of <DesktopDialog::FORMAT> to make normal: seven words.
FormatButtons = $FEB994

;; The order of a track's sectors: nine words.
SectorOrder = $FEB9A2

;; The objects of <RunDiskDialog>, longs, and behind them the addresses of the parts for them.
FormatKeys = $FEB9B4

;; An empty text.
NoLabel = $FEB9EC

;; `A`.
DriveLetterA = $FEB9ED

;; `B`.
DriveLetterB = $FEB9EF

;; The text without memory for the resources.
NoResourceMemory = $FEB9F2

;; The ROM's <RomResources>.
RomResourceData = $FEBA10
