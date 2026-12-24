; retrocore: style=strict
;; TOS 2.05 AND 2.06: THEIR MEMORY
;;
;; The variables that only TOS 2.05 and 2.06 have. Tos.Memory.asm has those that they share with the earlier versions,
;; and Tos.Addresses.asm where they all are.

; The start and the hard disks.

;; Which system the program in a hard disk's first sector is to start, which it gets in D5: a word. The start always
;; clears it.
BootPreference = At::BootPreference

;; Not zero on a machine with the STE's sound from the memory: a byte.
HasSoundDma = At::HasSoundDma

;; Not zero on an ST, whose screen address has no low byte, and which so has none of the STE's hardware: a byte.
IsPlainSt = At::IsPlainSt

;; The routine that <ReplaceStatusMove> makes and runs: 8 bytes.
StatusMove = At::StatusMove

;; When the next command may go to the hard disks' port, on <_hz_200>'s clock: a long.
NextCommandTime = At::NextCommandTime

;; The command for a device on the DMA port: six bytes.
DiskCommand = At::DiskCommand

;; Not zero when <WriteHardDisk> has been called and not <ReadHardDisk>: a byte.
DiskWrites = At::DiskWrites

;; What the IDE disk says about itself: 512 bytes.
DiskIdentity = At::DiskIdentity

; The memory test at the start.

;; The routine that does the next step of the memory test, or 0 before the first: a long.
MemoryTestStep = At::MemoryTestStep

;; The block that is tested next: a long.
MemoryTestPlace = At::MemoryTestPlace

;; The first block that isn't in use, and so is tested: a long.
MemoryTestStart = At::MemoryTestStart

;; The end of the blocks that aren't in use: a long.
MemoryTestLimit = At::MemoryTestLimit

;; The end of the memory: a long.
MemoryTestEnd = At::MemoryTestEnd

;; The memory that each column of the bar stands for: a long.
MemoryPerColumn = At::MemoryPerColumn

;; What is left to test for the bar's next column: a long.
MemoryInColumn = At::MemoryInColumn

;; Not zero when a test has failed since the bar's last column: a word.
MemoryIsBad = At::MemoryIsBad

; The floppy drives, and copies for memory that the DMA chip can't reach.

;; When the drives are deselected even if the motor still seems to run, on <_hz_200>'s clock: a long.
DeselectTime = At::DeselectTime

;; The tries left to find the track with one density or the other: a word.
SeekTries = At::SeekTries

;; The buffer that the cookie <COOKIE_LOW_BUFFER> gives, in memory that the DMA chip reaches, or 0 while nothing has
;; asked for it: a long.
LowBuffer = At::LowBuffer

;; Where the call wants the sectors that <LowBuffer> gets: a long.
CopyPlace = At::CopyPlace

;; The sectors to copy from <LowBuffer> to <CopyPlace> at the call's end, or 0: a word.
CopyCount = At::CopyCount

;; The sums of each drive's first <SUMMED_SECTORS> sectors, words, by which <CheckDisk> knows the disk. By an original
;; fault, those of drive B are written over those of drive A.
SectorSums = At::SectorSums

; The clock's alarm, and the serial ports.

;; The date and the time that `SetWakeTime` keeps for the alarm of the clock chip, or 0: a long.
WakeTime = At::WakeTime

;; The address of <SerialDevices>. `Bconmap` tells where this is, so that a program can give a longer table, and change
;; the count behind it: a long.
SerialDeviceTable = At::SerialDeviceTable

;; The number of entries in <SerialDeviceTable>: a word.
SerialDeviceCount = At::SerialDeviceCount

;; The device, from <FIRST_SERIAL_DEVICE> on, that the BIOS's device 1 and `Rsconf` stand for: a word.
CurrentSerialDevice = At::CurrentSerialDevice

;; That device's routine for `Rsconf`: a long.
SetPortRoutine = At::SetPortRoutine

;; That device's queue, which `Iorec` gives in TOS 2.06: a long.
PortQueue = At::PortQueue

;; The serial devices from <FIRST_SERIAL_DEVICE> on, a <BiosDevice> record for each: 72 bytes.
SerialDevices = At::SerialDevices

;; The serial controller's port A, as <SerialPort> describes it.
ControllerPortA = At::ControllerPortA

;; The serial controller's port B, as <SerialPort> describes it.
ControllerPortB = At::ControllerPortB

;; The bytes that port A of the serial controller has received: 256 bytes.
ControllerInputA = At::ControllerInputA

;; The bytes that port A of the serial controller is to send: 256 bytes.
ControllerOutputA = At::ControllerOutputA

;; The bytes that port B of the serial controller has received: 256 bytes.
ControllerInputB = At::ControllerInputB

;; The bytes that port B of the serial controller is to send: 256 bytes.
ControllerOutputB = At::ControllerOutputB

; The keyboard.

;; The routine that <TakeLineByte> gives each byte of a key to, with <KeyQueue>'s address in A0: a long. It is
;; <TakeAnyKey>.
KeyRoutine = At::KeyRoutine

;; The character's number that is being typed with Alt and the keypad's digits, or <NO_NUMBER>: a word.
TypedNumber = At::TypedNumber

; The AES.

;; The empty command line, a 0, that <StartGem> gives `Pexec`: a word.
EmptyTail = At::EmptyTail

;; `Pexec`'s mode with which <StartGem> makes the AES's base page: a word.
GemExecMode = At::GemExecMode

;; The program flags that `Pexec` gets with it: a long.
GemProgramFlags = At::GemProgramFlags

;; The colors of the 19 objects of a border that a new window gets for when it is on top, a word for each.
TopWindowColors = At::TopWindowColors

;; The colors that a new window gets for when it isn't on top.
LowWindowColors = At::LowWindowColors

;; The routine for critical errors from before <HoldBackErrors>: a long.
ErrorRoutineBefore = At::ErrorRoutineBefore

;; How many accessories run, those from a cartridge included: a word.
AccessoriesLoaded = At::AccessoriesLoaded

;; The shape that the mouse pointer has: 37 words.
MouseShapeNow = At::MouseShapeNow

;; The shape that the mouse pointer had before that one: 37 words.
MouseShapeBefore = At::MouseShapeBefore

;; Not 0 from the start of <ShowCriticalError> until <SwitchProcess> has chosen its process once, or until its end: a
;; word.
ErrorAlertShows = At::ErrorAlertShows

;; Not 0 when Control was held at the AES's start, so that neither the accessories nor the settings file nor
;; DESKICON.RSC are read: a word.
SkipsAccessories = At::SkipsAccessories

;; 1 from <AwaitEvents> until <SwitchProcess> has put the process into <WaitingList>: a word.
GoesToWait = At::GoesToWait

;; The process that ran when <SwitchProcess> was called during a critical error's alert: a long.
AlertProcess = At::AlertProcess

;; The accessories that have got a <GemMessageKind::CLOSE_ACCESSORY> and then given way without waiting for an event, a
;; list like <WaitingList>: a long. <EndPauses> lets them go on when the program ends.
PausedList = At::PausedList

; The Desktop: the desktop and its icons.

;; The tree of the desktop: a root and an object for each icon: a long.
DesktopTreeAddress = At::DesktopTreeAddress

;; The tree of the Desktop's menu bar: a long.
DesktopMenu = At::DesktopMenu

;; The objects of the icons, one for each shape, from DESKICON.RSC or from <DesktopTree::ICONS>: a long.
IconTreeObjects = At::IconTreeObjects

;; The number of shapes there: a word.
IconShapeCount = At::IconShapeCount

;; The number of objects for icons on the desktop: a word.
DesktopObjectCount = At::DesktopObjectCount

;; A <DesktopIcon> for each object of the desktop, the root's too: a long.
DesktopIcons = At::DesktopIcons

;; The address of the memory with DESKICON.RSC, or 0: a long.
OwnIconResource = At::OwnIconResource

;; Room for a rectangle whose last two words are <IconCellWidth> and <IconCellHeight>.
IconCellSize = At::IconCellSize

;; The distance between two icons side by side on the desktop: a word.
IconCellWidth = At::IconCellWidth

;; The distance between two icons below each other: a word.
IconCellHeight = At::IconCellHeight

;; Room for a path: 128 bytes.
PathRoom = At::PathRoom

;; Room for a rectangle whose last two words are <IconWidth> and <IconHeight>, and the others 0.
IconSize = At::IconSize

;; The width of an icon with its text: a word.
IconWidth = At::IconWidth

;; The height of an icon with its text: a word.
IconHeight = At::IconHeight

;; The nine points of the line around an icon and its text, a column and a line each.
IconOutline = At::IconOutline

;; The point at the right of the text, whose words are an icon's width and the top of its text.
IconOutlineEnd = At::IconOutlineEnd

;; The line of the text's bottom, an icon's height: a word.
IconOutlineBottom = At::IconOutlineBottom

;; The five points of the line around a line of text, a column and a line each.
TextOutline = At::TextOutline

;; Its right column, the line's width: a word.
TextOutlineRight = At::TextOutlineRight

;; Its bottom line, the line's height: a word.
TextOutlineBottom = At::TextOutlineBottom

;; The <OwnDrawing> of <MenuItem::BLITTER>, the empty object in the place of the menu's last item.
RedrawButton = At::RedrawButton

; The Desktop: its windows.

;; The address of the memory for the windows' paths, or 0: a long.
DesktopWindowMemory = At::DesktopWindowMemory

;; How many levels of folders there is room for in the windows' paths: a word.
FolderLevels = At::FolderLevels

;; The address of room for the path of an item of the desktop: a long.
DesktopPath = At::DesktopPath

;; The Desktop's windows, a <DesktopWindow> for each.
WindowList = At::WindowList

;; The top one of the windows, with the others behind it: a long.
FirstDesktopWindow = At::FirstDesktopWindow

;; The window that <GetNextWindow> goes on from: a long.
WindowIterator = At::WindowIterator

;; The screen without the menu bar.
DesktopSpace = At::DesktopSpace

;; The distance between two items side by side in a window: a word.
WindowCellWidth = At::WindowCellWidth

;; The distance between two items below each other: a word.
WindowCellHeight = At::WindowCellHeight

; The Desktop: what is selected.

;; The window in which something is selected, or 0: a long.
SelectedWindow = At::SelectedWindow

;; 1 when it is in a window: a word.
SelectionIsInWindow = At::SelectionIsInWindow

;; 1 when something is selected: a word.
HasSelection = At::HasSelection

;; The number of the selected object that <FindSelectedPlace> has found: a word.
SelectedObject = At::SelectedObject

;; 1 when that object is in a window: a word.
ObjectIsInWindow = At::ObjectIsInWindow

;; Its window, or 0: a long.
WindowOfSelection = At::WindowOfSelection

;; 1 when there is such an object: a word.
HasSelectedObject = At::HasSelectedObject

;; The item that <GetNextSelected> looks at next: a word.
NextSelected = At::NextSelected

;; The item that it has found last: a word.
LastSelected = At::LastSelected

;; How many folders it has found: a word.
FoldersSelected = At::FoldersSelected

;; The address of what <PrepareOutlines> has made: the number of objects and their points: a long.
OutlinePoints = At::OutlinePoints

; The Desktop: files.

;; What the Desktop's searches in folders find.
DesktopSearch = At::DesktopSearch

;; The part of <DesktopSearch> from the attributes on, as a window keeps it.
FoundItem = At::FoundItem

;; The address of the path of what is copied, moved or deleted: a long.
SourcePath = At::SourcePath

;; Its length as copying counts it: at first 5 more than it is, and 12 less after each name that is done. By an original
;; fault, <GrowPath> doesn't add those 12 before: a word.
SourceLength = At::SourceLength

;; The size of its memory: a word.
SourceRoom = At::SourceRoom

;; The address of the path of its copy: a long.
TargetPath = At::TargetPath

;; Its length, counted like <SourceLength>, but at first 17 more than it is: a word.
TargetLength = At::TargetLength

;; The size of its memory: a word.
TargetRoom = At::TargetRoom

;; What <HandleFiles> does, one of <FileOperation>: a word.
OperationNow = At::OperationNow

;; The number of folders to copy or delete, or that have been counted: a long.
FoldersLeft = At::FoldersLeft

;; The number of files: a long.
FilesLeft = At::FilesLeft

;; The number of bytes: a long.
BytesLeft = At::BytesLeft

;; The name of the item in hand.
ItemNameNow = At::ItemNameNow

;; How many folders <HandleFolder> or <CountFolder> has gone into: a word.
FoldersDeep = At::FoldersDeep

;; 1 when the user has ended the operation: a word.
IsAborted = At::IsAborted

;; 1 when a file has been moved by giving it another path: a word.
WasRenamed = At::WasRenamed

;; 1 when the dialog about copying is on the screen: a word.
ShowsProgress = At::ShowsProgress

;; Its tree: a long.
CopyDialogTree = At::CopyDialogTree

;; 1 to give copies the time and date of the files, or 0 for the present ones: a word.
KeepsDates = At::KeepsDates

;; Not 0 when Alternate was held, so that the user can change each name: a word.
AsksForNames = At::AsksForNames

;; A byte for each of 32 drives: not 0 when its windows have to be read again, or for <InstallDevices> when it has an
;; icon.
ChangedDrives = At::ChangedDrives

;; 1 when a file with an icon or an installed program has got another path or is gone, so that <CollectPaths> has to
;; run: a word.
IconPathsChanged = At::IconPathsChanged

; The Desktop: its settings.

;; 1 when the windows show lines of text, or 0 for icons: a word.
ShowsText = At::ShowsText

;; In what order they show the items, one of <SortOrder>: a word.
SortsBy = At::SortsBy

;; 1 when there are as many columns as fit into a window, or 0 for as many as fit on the screen: a word.
FitsToWindow = At::FitsToWindow

;; 1 when the user is asked before files are deleted: a word.
AsksToDelete = At::AsksToDelete

;; 1 when the user is asked before files are copied: a word.
AsksToCopy = At::AsksToCopy

;; 1 when a copy may take the place of a file with the same name without a question: a word.
OverwritesUnasked = At::OverwritesUnasked

;; 1 when programs are started in their own folder, or 0 for the top window's: a word.
UsesOwnFolder = At::UsesOwnFolder

;; 1 when a program gets the whole path of its document, or 0 for the name only: a word.
PassesFullPath = At::PassesFullPath

;; 1 when the blitter is on: a word.
BlitterIsOn = At::BlitterIsOn

;; 1 when the 68030's caches are on: a word.
UsesCaches = At::UsesCaches

;; The resolution for the settings: a word.
ResolutionSetting = At::ResolutionSetting

;; A number of the settings that is only kept: a word.
KeptSetting = At::KeptSetting

;; The low word of the color for the inside of windows, as in <ScreenObject::DETAILS> of a box: a word.
WindowBackground = At::WindowBackground

;; That word for the desktop with 2, 4 and 16 colors: three words.
DesktopBackgrounds = At::DesktopBackgrounds

;; That word for the windows with 2, 4 and 16 colors: three words.
WindowBackgrounds = At::WindowBackgrounds

;; The number of colors on the screen: a word.
ScreenColorCount = At::ScreenColorCount

;; The key of each menu item in <MenuKeyItems>, or 0: 30 bytes.
MenuKeys = At::MenuKeys

;; What the line `#Z` of the settings says: `01 ` for GEM or `00 `, and the path of the program that starts with the
;; system.
AutoProgram = At::AutoProgram

;; The text of the settings: 4,192 bytes.
SettingLines = At::SettingLines

;; The path of the settings file.
SettingsPath = At::SettingsPath

;; The address of a copy of <SettingLines> as it was read or saved: a long.
SettingsCopy = At::SettingsCopy

;; Set to 0 when the settings are saved: a word.
SettingsChanged = At::SettingsChanged

;; The windows from the top on, while the settings are written: 8 longs.
WindowsInOrder = At::WindowsInOrder

; The Desktop: installed programs.

;; The first <InstalledProgram> of the list: a long.
ProgramList = At::ProgramList

;; The first one that isn't used: a long.
FreePrograms = At::FreePrograms

;; The number of all of them: a word.
ProgramCount = At::ProgramCount

;; Their memory: a long.
ProgramMemory = At::ProgramMemory

;; The memory for the paths of the programs and icons, 4,096 bytes: a long.
KeptPaths = At::KeptPaths

;; Where the next path goes: a long.
NextKeptPath = At::NextKeptPath

;; Where that memory ends: a long.
KeptPathsEnd = At::KeptPathsEnd

; The Desktop: other things.

;; Why <RunDesktop> is to return, one of <EndReason>: a word.
EndReasonNow = At::EndReasonNow

;; The Desktop's number for the AES: a word.
DesktopNumber = At::DesktopNumber

;; The command that the user types, or the path of a file with settings.
CommandText = At::CommandText

;; The command line for a program, with its length in front.
CommandTail = At::CommandTail

;; An alert's text with its values.
AlertTextWithValues = At::AlertTextWithValues

;; The low word of the cookie `_CPU`, $1E for a 68030: a word.
ProcessorNumber = At::ProcessorNumber

;; 0 with a TT's video hardware, whose cookie `_VDO` is 2.0, or 1: a word.
IsWithoutTtVideo = At::IsWithoutTtVideo

;; A byte for each resolution, from the ST's low one on: 1 when the user can choose it.
ResolutionsAllowed = At::ResolutionsAllowed

;; How many lines of text the screen has for a file, one less than the screen: a word.
ViewerRows = At::ViewerRows

;; The settings that <RenamePaths> writes, which then take the place of <SettingsCopy>: a long.
NewSettings = At::NewSettings

;; Set to 1 when the menu bar is on the screen: a word.
MenuIsShown = At::MenuIsShown

;; Where the Desktop's calls of the BIOS, the XBIOS and GEMDOS keep the return address: a long.
DesktopReturn = At::DesktopReturn
