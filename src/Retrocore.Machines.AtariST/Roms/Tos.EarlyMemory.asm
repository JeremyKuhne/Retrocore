; retrocore: style=strict
;; TOS 1.00 AND 1.02: THEIR MEMORY
;;
;; The variables that only TOS 1.00 and 1.02 have. Tos.Memory.asm has those that they share with the later versions, and
;; Tos.Addresses.asm where they all are.

; GEMDOS.

;; The next word of <OwnMemory> that was never used, counted from its start: a word.
OwnMemoryNext = At::OwnMemoryNext

;; How many words of <OwnMemory> were never used: a word.
OwnMemoryLeft = At::OwnMemoryLeft

; The AES.

;; Not 0 while <DrawTitleObject> is to leave the line at the top alone: a word.
ProgramNameHidden = At::ProgramNameHidden

;; The part of the screen where the process <AreaOwner> gets the mouse, besides its windows: a <Rectangle>.
MouseArea = At::MouseArea

;; Set to 1 by <AddPendingCall>, and not used: a byte.
CallWasAdded = At::CallWasAdded

;; Not 0 when the next program gets the screen in graphics whatever <WantsGraphics> says: a word.
StartsGraphics = At::StartsGraphics

;; 1 when <StartsGraphics> was not 0 for the program that runs, and otherwise 0; not used: a word.
StartedGraphics = At::StartedGraphics

;; The address of the <EditedText> of the text in the line at the top: a long.
TitleDetails = At::TitleDetails

; The file selector.

;; What the file selector works on: a character for the kind, and a name as a form shows it.
SelectorLine = At::SelectorLine

;; A second text of this kind.
SelectorText = At::SelectorText

;; The address of the places of the names in <SelectorNames>, a long for each: a long.
SelectorPlaces = At::SelectorPlaces

; The resources, and the program that formats and copies disks.

;; 1 while the resource of the dialogs for disks still has to be prepared: a word.
IsDiskResourceNew = At::IsDiskResourceNew

;; The offset of a tree's address, for <GetResourceAddress>: a word.
TreeOffset = At::TreeOffset

;; The parts of the ROM's resources, six bytes for each: its address, a long, and its size, a word.
ResourceParts = At::ResourceParts

;; What <DesktopGlobals> is when the Desktop's resource is prepared: 15 words.
KeptDesktopArray = At::KeptDesktopArray

;; What it is when the resource of the dialogs for disks is prepared: 15 words.
KeptDiskArray = At::KeptDiskArray

;; What the AES's <GlobalArray> is when its resource is prepared: 15 words.
KeptAesArray = At::KeptAesArray

;; The address of the dialogs for formatting and copying: a long.
DiskDialogs = At::DiskDialogs

;; The address of the first <EditedText> of these dialogs: a long.
DiskTexts = At::DiskTexts

;; The address of the text that the line at the top shows meanwhile: a long.
DiskTitle = At::DiskTitle

;; Where the bars stand in their box: a word.
BarsX = At::BarsX

;; Where they stand in it: a word.
BarsY = At::BarsY

; Showing and printing a file.

;; Where the next character is in the memory that the file is read into, or -1 at the end: a word.
CharacterPlace = At::CharacterPlace

;; 1 when the last part of the file is in the memory: a word.
IsLastPart = At::IsLastPart

;; How many bytes of the file are in the memory: a word.
CharacterEnd = At::CharacterEnd

; The Desktop.

;; The resolution that was chosen last in the dialog of the settings, or that DESKTOP.INF has, as in <NextResolution>: a
;; word.
ChosenResolution = At::ChosenResolution

;; <StartGem> clears it, and nothing uses it: a long.
UnusedAtStart = At::UnusedAtStart

;; The path of the current directory while <GoToStartFolder> has changed it.
KeptPath = At::KeptPath

;; The current drive then: a word.
KeptDrive = At::KeptDrive

;; The title of the cartridge's window.
CartridgeTitle = At::CartridgeTitle

;; The most that <FolderDepth> was while the files were counted: a word.
DeepestFolder = At::DeepestFolder

;; The address of the memory for 400 <ListedFile> records: a long. In TOS 1.00 it is the same place as <DesktopWindows>,
;; and has the windows' records; the files are in <DesktopData::FILES>.
ListedFiles = At::ListedFiles

.if TOS_VERSION < $102

;; The key that <AskForMore> was given: a word.
PageKey = At::PageKey

;; How many backspaces <AskForMore> still has to show, less 1: a word.
BackspacesLeft = At::BackspacesLeft

;; How many lines <ShowScreenful> still has to show, less 1: a word.
LinesLeft = At::LinesLeft

;; The return address of <AskXbiosBusily>: a long.
BusyXbiosReturn = At::BusyXbiosReturn

;; The return address of <AskBiosBusily>: a long.
BusyBiosReturn = At::BusyBiosReturn

;; The end of the memory for the sectors to read or write: a long.
FloppyBufferEnd = At::FloppyBufferEnd

;; The columns that <LayOutAlert> leaves beside an alert's parts, or dots in the high byte: a word. <ShowAlert> sets it.
AlertMarginWidth = At::AlertMarginWidth

;; The rows that <LayOutAlert> leaves above and below an alert's parts, or dots in the high byte: a word.
AlertMarginHeight = At::AlertMarginHeight

;; Half a character's height, as dots in the high byte: a word. <ShowAlert> sets it for <LayOutAlert>.
AlertHalfRow = At::AlertHalfRow

;; The columns at the right of an alert's lines: a word, 0 in the low resolution. <ShowAlert> sets it for <LayOutAlert>.
AlertGap = At::AlertGap

.endif
