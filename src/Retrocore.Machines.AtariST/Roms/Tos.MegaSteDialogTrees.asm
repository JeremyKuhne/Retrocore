; retrocore: style=strict
;; TOS 2.05 AND 2.06: THE DESKTOP'S RESOURCE
;;
;; The menu, dialogs, icons and texts of the Desktop of TOS 2.05 and 2.06, in the same form as the AES's in
;; Tos.AesDialogTrees.asm; the text that stands for a missing file with settings; and the ROM's end.

;; The Desktop's resource: its menu, its dialogs, its icons and its texts.
DesktopResourceData:
.scope DesktopParts
Start:
    .dbyt 0 ; <ResourceHeader::VERSION>
    .dbyt Objects - Start
    .dbyt EditedTexts - Start
    .dbyt Icons - Start
    .dbyt Pictures - Start
    .dbyt TextPlaces - Start
    .dbyt Characters - Start
    .dbyt PictureData - Start
    .dbyt 0 ; no <ResourceHeader::PICTURE_PLACES>
    .dbyt Trees - Start
    .dbyt (Trees - Objects) / ScreenObject::SIZE
    .dbyt (End - Trees) / 4
    .dbyt (Objects - EditedTexts) / EditedText::SIZE
    .dbyt (EditedTexts - Icons) / IconDetails::SIZE
    .dbyt (Icons - Pictures) / PictureDetails::SIZE
    .dbyt (Pictures - TextPlaces) / 4
    .dbyt 0 ; no <ResourceHeader::PICTURE_PLACE_COUNT>
    .dbyt End - Start

; The texts of the dialogs, and behind them those that are free, in the order of <DesktopParts::TextPlaces>.
Characters:
MenuDesk:
    .byte " Desk ", 0
MenuFile:
    .byte " File ", 0
MenuView:
    .byte " View ", 0
MenuOptions:
    .byte " Options ", 0
MenuDesktopInfo:
    .byte "  Desktop Info...   ", 0
MenuLine:
    .byte "--------------------", 0
MenuAccessory1:
    .byte "1", 0
MenuAccessory2:
    .byte "2", 0
MenuAccessory3:
    .byte "3", 0
MenuAccessory4:
    .byte "4", 0
MenuAccessory5:
    .byte "5", 0
MenuAccessory6:
    .byte "6", 0
MenuOpen:
    .byte "  Open...              [ ]", 0
MenuShowInfo:
    .byte "  Show Information...  [ ]", 0
MenuSearch:
    .byte "  Search...            [ ]", 0
MenuLine2:
    .byte "--------------------------", 0
MenuDelete:
    .byte "  Delete Item...       [ ]", 0
MenuLine3:
    .byte "--------------------------", 0
MenuNewFolder:
    .byte "  Create Folder...     [ ]", 0
MenuClose:
    .byte "  Close Directory      [ ]", 0
MenuCloseWindow:
    .byte "  Close Top Window     [ ]", 0
MenuBottomToTop:
    .byte "  Bottom to Top        [ ]", 0
MenuSelectAll:
    .byte "  Select All Items     [ ]", 0
MenuFileMask:
    .byte "  Set File Mask...     [ ]", 0
MenuLine4:
    .byte "--------------------------", 0
MenuFormat:
    .byte "  Format Floppy Disk...[ ]", 0
MenuIcons:
    .byte "  Show as Icons       [ ]", 0
MenuText:
    .byte "  Show as Text        [ ]", 0
MenuLine5:
    .byte "-------------------------", 0
MenuByName:
    .byte "  Sort by Name        [ ]", 0
MenuByDate:
    .byte "  Sort by Date        [ ]", 0
MenuBySize:
    .byte "  Sort by Size        [ ]", 0
MenuByKind:
    .byte "  Sort by Type        [ ]", 0
MenuUnsorted:
    .byte "  No sort             [ ]", 0
MenuLine6:
    .byte "-------------------------", 0
MenuSizeToFit:
    .byte "  Size to Fit         [ ]", 0
MenuColors:
    .byte "  Set Color & Style...[ ]", 0
MenuLine7:
    .byte "-------------------------", 0
MenuInstallIcon:
    .byte "  Install Icon...         [ ]", 0
MenuInstallProgram:
    .byte "  Install Application...  [ ]", 0
MenuInstallDevices:
    .byte "  Install Devices         [ ]", 0
MenuRemoveIcon:
    .byte "  Remove Desktop Icon     [ ]", 0
MenuLine8:
    .byte "-----------------------------", 0
MenuPreferences:
    .byte "  Set Preferences...      [ ]", 0
MenuReadSettings:
    .byte "  Read .INF File...       [ ]", 0
MenuConfiguration:
    .byte "  Desktop Configuration...[ ]", 0
MenuLine9:
    .byte "-----------------------------", 0
MenuSaveDesktop:
    .byte "  Save Desktop            [ ]", 0
MenuPrintScreen:
    .byte "  Print Screen            [ ]", 0
MenuLine10:
    .byte "-----------------------------", 0
MenuBlitter:
    .byte 0
MenuCache:
    .byte "  Cache                   [ ]", 0
FileTitle:
    .byte "T", 0
FileTitleTemplate:
    .byte 0
FileTitleLetters:
    .byte 0
FilePath:
    .byte "A:\12345678.123\12345678", 0
FilePathTemplate:
    .byte "________________________", 0
FilePathLetters:
    .byte "X", 0
FileName:
    .byte "@2345678901", 0
FileNameTemplate:
    .byte "Name: ________.___", 0
FileNameLetters:
    .byte "f", 0
FileBytes:
    .byte "@234567890", 0
FileBytesTemplate:
    .byte "Size: __________ bytes", 0
FileBytesLetters:
    .byte "9", 0
FileDate:
    .byte "@23467", 0
FileDateTemplate:
    .byte "Date: __/__/__", 0
FileDateLetters:
    .byte "9", 0
FileTime:
    .byte "@23456", 0
FileTimeTemplate:
    .byte "Time: __:__ __", 0
FileTimeLetters:
    .byte "9", 0
FileFolders:
    .byte "@2345", 0
FileFoldersTemplate:
    .byte "Number of Folders: _____", 0
FileFoldersLetters:
    .byte "9", 0
FileFiles:
    .byte "@2345", 0
FileFilesTemplate:
    .byte "Number of Files: _____", 0
FileFilesLetters:
    .byte "9", 0
FileReadOnly:
    .byte "Read Only", 0
FileReadWrite:
    .byte "Read/Write", 0
FileAttribute:
    .byte "Attribute:", 0
FileOk:
    .byte "OK", 0
FileSkip:
    .byte "Skip", 0
FileCancel:
    .byte "Cancel", 0
DiskInformationLabel:
    .byte "DISK INFORMATION", 0
DiskDrive:
    .byte "@", 0
DiskDriveTemplate:
    .byte "Drive ID: _", 0
DiskDriveLetters:
    .byte "A", 0
DiskLabel:
    .byte "@2345678901", 0
DiskLabelTemplate:
    .byte "Disk Label: ________.___", 0
DiskLabelLetters:
    .byte "f", 0
DiskFolders:
    .byte "@2345", 0
DiskFoldersTemplate:
    .byte "Number of Folders:      _____", 0
DiskFoldersLetters:
    .byte "9", 0
DiskFiles:
    .byte "@2345", 0
DiskFilesTemplate:
    .byte "Numbers of Files:      _____", 0
DiskFilesLetters:
    .byte "9", 0
DiskUsed:
    .byte "@234567890", 0
DiskUsedTemplate:
    .byte "Bytes used: __________", 0
DiskUsedLetters:
    .byte "9", 0
DiskFree:
    .byte "@234567890", 0
DiskFreeTemplate:
    .byte "Bytes available: __________", 0
DiskFreeLetters:
    .byte "9", 0
DiskOk:
    .byte "OK", 0
DiskCancel:
    .byte "Cancel", 0
AboutGemGraphicEnvironmentManagerLabel:
    .byte "GEM, Graphic Environment Manager", 0
AboutTosLabel:
    .byte "TOS", 0
AboutLine:
    .byte "-----------------------------", 0
AboutCopyright19858687Label:
    .if TOS_VERSION >= $206
    .byte "Copyright ", $BD, " 1985,86,87,88,89,90,91", 0
    .else
    .byte "Copyright ", $BD, " 1985,86,87,88,89,90", 0
    .endif
AboutAtariCorporationLabel:
    .byte "Atari Corporation", 0
AboutDigitalResearchIncLabel:
    .byte "Digital Research, Inc.", 0
AboutAllRightsReservedLabel:
    .byte "All Rights Reserved", 0
AboutOk:
    .byte "OK", 0
OpenName:
    .byte "@2345678901", 0
OpenNameTemplate:
    .byte "Name: ________.___", 0
OpenNameLetters:
    .byte "f", 0
OpenParametersLabel:
    .byte "Parameters:", 0
OpenParameters:
    .byte "23444444444444444444444444444444444444", 0
OpenParametersTemplate:
    .byte "______________________________________", 0
OpenParametersLetters:
    .byte "X", 0
OpenOk:
    .byte "OK", 0
OpenCancel:
    .byte "Cancel", 0
OpenApplicationLabel:
    .byte "OPEN APPLICATION", 0
DesktopIconInstallDesktopIconLabel:
    .byte "INSTALL DESKTOP ICON", 0
DesktopIconLetter:
    .byte "@", 0
DesktopIconLetterTemplate:
    .byte "Icon Identifier: _:", 0
DesktopIconLetterLetters:
    .byte "a", 0
DesktopIconName:
    .byte "@23456789012", 0
DesktopIconNameTemplate:
    .byte "Icon Label: ____________", 0
DesktopIconNameLetters:
    .byte "X", 0
DesktopIconIconTypeLabel:
    .byte "Icon Type:", 0
DesktopIconDrive:
    .byte "Drive", 0
DesktopIconTrash:
    .byte "Trash can", 0
DesktopIconPrinter:
    .byte "Printer", 0
IconShapeName:
    .byte 0
DesktopIconIconShapeLabel:
    .byte "Icon Shape:", 0
DesktopIconInstall:
    .byte "OK", 0
DesktopIconSkip:
    .byte "Skip", 0
DesktopIconCancel:
    .byte "Cancel", 0
ProgramInstallApplicationLabel:
    .byte "INSTALL APPLICATION", 0
ProgramName:
    .byte "@2345678901", 0
ProgramNameTemplate:
    .byte "Application name: ________.___", 0
ProgramNameLetters:
    .byte "f", 0
ProgramParameters:
    .byte "@2345678901", 0
ProgramParametersTemplate:
    .byte "Arguments: ___________", 0
ProgramParametersLetters:
    .byte "X", 0
ProgramDocuments:
    .byte "@23", 0
ProgramDocumentsTemplate:
    .byte "Document type: ___", 0
ProgramDocumentsLetters:
    .byte "F", 0
ProgramKey:
    .byte "@1", 0
ProgramKeyTemplate:
    .byte "Install as: F__", 0
ProgramKeyLetters:
    .byte "9", 0
ProgramBootStatusLabel:
    .byte "Boot Status:", 0
ProgramAuto:
    .byte "Auto", 0
ProgramNormal:
    .byte "Normal", 0
ProgramApplicationTypeLabel:
    .byte "Application type:", 0
ProgramTos:
    .byte "TOS", 0
ProgramTosParameters:
    .byte "TOS-takes parameters", 0
ProgramGem:
    .byte "GEM", 0
ProgramGemParameters:
    .byte "GEM-takes parameters", 0
ProgramOwnFolder:
    .byte "Application", 0
ProgramWindowFolder:
    .byte "Top Window", 0
ProgramDefaultDirLabel:
    .byte "Default dir:", 0
ProgramFullPath:
    .byte "Full Path", 0
ProgramFileName:
    .byte "File Name", 0
ProgramParameterLabel:
    .byte "Parameter:", 0
ProgramInstall:
    .byte "Install", 0
ProgramRemove:
    .byte "Remove", 0
ProgramSkip:
    .byte "Skip", 0
ProgramCancel:
    .byte "Cancel", 0
NewFolderName:
    .byte "@2345678901", 0
NewFolderNameTemplate:
    .byte "Name: ________.___", 0
NewFolderNameLetters:
    .byte "f", 0
NewFolderOk:
    .byte "OK", 0
NewFolderLabel:
    .byte "NEW FOLDER", 0
NewFolderCancel:
    .byte "Cancel", 0
PreferenceSetPreferencesLabel:
    .byte "SET PREFERENCES", 0
PreferenceConfirmationRequiredForLabel:
    .byte "Confirmation required for:", 0
PreferenceFileDeletesLabel:
    .byte "File Deletes:", 0
PreferenceAskToDelete:
    .byte "Yes", 0
PreferenceDeleteUnasked:
    .byte "No", 0
PreferenceFileCopiesLabel:
    .byte "File Copies:", 0
PreferenceAskToCopy:
    .byte "Yes", 0
PreferenceCopyUnasked:
    .byte "No", 0
PreferenceFileOverwritesLabel:
    .byte "File Overwrites:", 0
PreferenceAskToOverwrite:
    .byte "Yes", 0
PreferenceOverwriteUnasked:
    .byte "No", 0
PreferenceSetScreenResolutionLabel:
    .byte "Set screen resolution:", 0
PreferenceLow:
    .byte "ST Low", 0
PreferenceStMedium:
    .byte "ST Medium", 0
PreferenceStHigh:
    .byte "ST High", 0
PreferenceTtMedium:
    .byte "TT Medium", 0
PreferenceTtHigh:
    .byte "TT High", 0
PreferenceTtLow:
    .byte "TT Low", 0
PreferenceOk:
    .byte "OK", 0
PreferenceCancel:
    .byte "Cancel", 0
FormatFromToLabel:
    .byte "From         to", 0
FormatCopy:
    .byte "COPY", 0
FormatDriveLabel:
    .byte "Drive         ", 0
FormatLabel:
    .byte "@2345678901", 0
FormatLabelTemplate:
    .byte "Label: ________.___", 0
FormatLabelLetters:
    .byte "f", 0
FormatDouble:
    .byte "DOUBLE SIDED", 0
FormatSingle:
    .byte "SINGLE SIDED", 0
FormatHighDensity:
    .byte "HIGH DENSITY", 0
FormatFormat:
    .byte "FORMAT", 0
FormatDriveALabel:
    .byte "Drive A:", 0
FormatDriveBLabel:
    .byte "Drive B:", 0
FormatOk:
    .byte " OK ", 0
FormatCancel:
    .byte "Cancel", 0
IconDriveName:
    .byte "floppy diskx", 0
IconFolderName:
    .byte "folderxxxxxx", 0
IconTrashName:
    .byte "trashxxxxxxx", 0
IconProgramName:
    .byte "prgxxxxxxxxx", 0
IconFileName:
    .byte "textxxxxxxxx", 0
IconPrinterName:
    .byte "  printer   ", 0
IconLzprinterName:
    .byte " lzprinter  ", 0
IconCdRomName:
    .byte "   cd rom   ", 0
IconCartridgeName:
    .byte "cartridge   ", 0
IconFloppyDiskName:
    .byte "floppy disk ", 0
IconNewProgramName:
    .byte "NEW  PROGRAM", 0
IconHardDiskName:
    .byte "HARD    DISK", 0
PrintName:
    .byte "@2345678901", 0
PrintNameTemplate:
    .byte "Name: ________.___", 0
PrintNameLetters:
    .byte "f", 0
PrintFileLabel:
    .byte "PRINT FILE", 0
ColorsText:
    .byte "SET COLOR AND STYLE", 0
ColorsTextTemplate:
    .byte 0
ColorsTextLetters:
    .byte 0
ColorsSetLabel:
    .byte "Set:", 0
ColorsDesktop:
    .byte "Desktop", 0
ColorsWindows:
    .byte "Window", 0
ColorsStyleLabel:
    .byte "Style:", 0
ColorsColorLabel:
    .byte "Color:", 0
ColorsOk:
    .byte "OK", 0
ColorsCancel:
    .byte "Cancel", 0
FileMaskSetFileMaskLabel:
    .byte "SET FILE MASK", 0
FileMaskPattern:
    .byte "@2345678901", 0
FileMaskPatternTemplate:
    .byte "Name: ________.___", 0
FileMaskPatternLetters:
    .byte "F", 0
FileMaskOk:
    .byte "OK", 0
FileMaskCancel:
    .byte "Cancel", 0
CommandOpenApplicationLabel:
    .byte "OPEN APPLICATION:", 0
CommandCommand:
    .byte "1234567890123456789012345678901234567", 0
CommandCommandTemplate:
    .byte "_____________________________________", 0
CommandCommandLetters:
    .byte "X", 0
CommandTos:
    .byte "TOS", 0
CommandGem:
    .byte "GEM", 0
CommandTypeLabel:
    .byte "Type:", 0
CommandOk:
    .byte "  OK  ", 0
CommandCancel:
    .byte "Cancel", 0
TextLineLine:
    .byte 7, " FILENAME EXT  1234567890  03/22/89  12:00pm   ", 0
TextLineLineTemplate:
    .byte 0
TextLineLineLetters:
    .byte 0
ConflictTitle:
    .byte "R", 0
ConflictTitleTemplate:
    .byte 0
ConflictTitleLetters:
    .byte 0
ConflictName:
    .byte "@1525255ddf", 0
ConflictNameTemplate:
    .byte "Current name: ________.___", 0
ConflictNameLetters:
    .byte "f", 0
ConflictNewName:
    .byte "@1233232ddf", 0
ConflictNewNameTemplate:
    .byte "Copy's name : ________.___", 0
ConflictNewNameLetters:
    .byte "f", 0
ConflictOk:
    .byte "Copy", 0
ConflictSkip:
    .byte "Skip", 0
ConflictQuit:
    .byte "Cancel", 0
CopyTitle:
    .byte "T", 0
CopyTitleTemplate:
    .byte 0
CopyTitleLetters:
    .byte 0
CopyFolders:
    .byte "@2345", 0
CopyFoldersTemplate:
    .byte "Number of Folder(s): _____", 0
CopyFoldersLetters:
    .byte "X", 0
CopyFiles:
    .byte "@2345", 0
CopyFilesTemplate:
    .byte "Number of File(s): _____", 0
CopyFilesLetters:
    .byte "X", 0
CopySource:
    .byte "@", 0
CopySourceTemplate:
    .byte "Source Drive: _", 0
CopySourceLetters:
    .byte "X", 0
CopyTarget:
    .byte "@", 0
CopyTargetTemplate:
    .byte "Destination Drive: _", 0
CopyTargetLetters:
    .byte "X", 0
CopyFile:
    .byte "@1231231dff", 0
CopyFileTemplate:
    .byte "File name: ________.___", 0
CopyFileLetters:
    .byte "f", 0
CopyFolder:
    .byte "@1232324dff", 0
CopyFolderTemplate:
    .byte "Folder name: ________.___", 0
CopyFolderLetters:
    .byte "f", 0
CopyPreserveTimeDateLabel:
    .byte "Preserve Time/Date:", 0
CopyKeepDates:
    .byte "Yes", 0
CopyRenewDates:
    .byte "No", 0
CopyOk:
    .byte "OK", 0
CopyCancel:
    .byte "Cancel", 0
WindowIconInstallWindowIconsLabel:
    .byte "INSTALL WINDOW ICONS", 0
WindowIconName:
    .byte "@2345678901", 0
WindowIconNameTemplate:
    .byte "Name: ________.___", 0
WindowIconNameLetters:
    .byte "F", 0
WindowIconIconShapeLabel:
    .byte "Icon Shape:", 0
IconShapeName2:
    .byte 0
WindowIconFolder:
    .byte "FOLDER", 0
WindowIconFile:
    .byte "FILE", 0
WindowIconSkip:
    .byte "Skip", 0
WindowIconRemove:
    .byte "Remove", 0
WindowIconInstall:
    .byte "Install", 0
WindowIconFileTypeLabel:
    .byte "File Type:", 0
WindowIconCancel:
    .byte "Cancel", 0
HelpMenuLabel:
    .byte "HELP MENU", 0
HelpText:
    .byte "[ALT]+Open Folder - Open folder into", 0
HelpTextTemplate:
    .byte 0
HelpTextLetters:
    .byte 0
HelpANewWindowLabel:
    .byte "a new window.", 0
HelpText2:
    .byte "[CTRL][?] - Replace top window with", 0
HelpTextTemplate2:
    .byte 0
HelpTextLetters2:
    .byte 0
HelpDriveLabel:
    .byte "drive ?", 0
HelpText3:
    .byte "[ALT][?]  - Open drive ? into a new", 0
HelpTextTemplate3:
    .byte 0
HelpTextLetters3:
    .byte 0
HelpWindowLabel:
    .byte "window", 0
HelpText4:
    .byte "[", 1, 2, 3, 4, "]    - Scroll window contents", 0
HelpTextTemplate4:
    .byte 0
HelpTextLetters4:
    .byte 0
HelpText5:
    .byte "[ESC]     - Update top window", 0
HelpTextTemplate5:
    .byte 0
HelpTextLetters5:
    .byte 0
HelpText6:
    .byte "[HELP]    - Show help menu", 0
HelpTextTemplate6:
    .byte 0
HelpTextLetters6:
    .byte 0
HelpText7:
    .byte "[UNDO]    - Stop any file operations", 0
HelpTextTemplate7:
    .byte 0
HelpTextLetters7:
    .byte 0
HelpText8:
    .byte "[CTRL][ALT][RSHIFT][DEL] - Cold boot", 0
HelpTextTemplate8:
    .byte 0
HelpTextLetters8:
    .byte 0
HelpText9:
    .byte "[CTRL][ALT][DEL]         - Warm boot", 0
HelpTextTemplate9:
    .byte 0
HelpTextLetters9:
    .byte 0
HelpOk:
    .byte "More", 0
HelpCancel:
    .byte "Cancel", 0
MoreHelpHelpMenuLabel:
    .byte "HELP MENU", 0
MoreHelpText:
    .byte "[CTRL]+Drag Files      - Move files", 0
MoreHelpTextTemplate:
    .byte 0
MoreHelpTextLetters:
    .byte 0
MoreHelpText2:
    .byte "[CTRL][ALT]+Drag Files - Move and", 0
MoreHelpTextTemplate2:
    .byte 0
MoreHelpTextLetters2:
    .byte 0
MoreHelpRenameFilesLabel:
    .byte "rename files", 0
MoreHelpText3:
    .byte "[ALT]+Drag Files - Copy and rename", 0
MoreHelpTextTemplate3:
    .byte 0
MoreHelpTextLetters3:
    .byte 0
MoreHelpFilesLabel:
    .byte "files", 0
MoreHelpText4:
    .byte "[ALT][HELP] - Screen dump to printer", 0
MoreHelpTextTemplate4:
    .byte 0
MoreHelpTextLetters4:
    .byte 0
MoreHelpText5:
    .byte "[ALT][1..6] - Change resolution", 0
MoreHelpTextTemplate5:
    .byte 0
MoreHelpTextLetters5:
    .byte 0
MoreHelpText6:
    .byte "[CR] - Deselect all items", 0
MoreHelpTextTemplate6:
    .byte 0
MoreHelpTextLetters6:
    .byte 0
MoreHelpText7:
    .byte "[>]  - Print top window's contents", 0
MoreHelpTextTemplate7:
    .byte 0
MoreHelpTextLetters7:
    .byte 0
MoreHelpOk:
    .byte "OK", 0
SearchFileLabel:
    .byte "SEARCH FILE", 0
SearchName:
    .byte "@2345678901", 0
SearchNameTemplate:
    .byte "Name: ________.___", 0
SearchNameLetters:
    .byte "F", 0
SearchOk:
    .byte "OK", 0
SearchCancel:
    .byte "Cancel", 0
ConfigurationDesktopLabel:
    .byte "DESKTOP CONFIGURATION", 0
ConfigurationSetDefaultDirectoryAsLabel:
    .byte "Set default directory as:", 0
ConfigurationOwnFolder:
    .byte "Application", 0
ConfigurationWindowFolder:
    .byte "Top Window", 0
ConfigurationSetInputParameterLabel:
    .byte "Set input parameter:", 0
ConfigurationFullPath:
    .byte "Full Path", 0
ConfigurationFileName:
    .byte "File Name Only", 0
ConfigurationFunctionKeyAssignmentsLabel:
    .byte "Function-key Assignments:", 0
ConfigurationPath:
    .byte "12345678901211111", 0
ConfigurationPathTemplate:
    .byte "_________________", 0
ConfigurationPathLetters:
    .byte "X", 0
ConfigurationKey:
    .byte "@1", 0
ConfigurationKeyTemplate:
    .byte "F__", 0
ConfigurationKeyLetters:
    .byte "X", 0
ConfigurationDefineSingleKeystrokeLabel:
    .byte "Define Single Keystroke:", 0
ConfigurationMenuItemLabel:
    .byte "Menu Item:", 0
ConfigurationItem:
    .byte "123456789012345678901234567890", 0
ConfigurationItemTemplate:
    .byte 0
ConfigurationItemLetters:
    .byte 0
ConfigurationLetter:
    .byte "@", 0
ConfigurationLetterTemplate:
    .byte "Key: _", 0
ConfigurationLetterLetters:
    .byte "X", 0
ConfigurationClear:
    .byte " Clear All ", 0
ConfigurationMemory:
    .byte "@234567890", 0
ConfigurationMemoryTemplate:
    .byte "System Free Memory: __________ bytes", 0
ConfigurationMemoryLetters:
    .byte "X", 0
ConfigurationOk:
    .byte "OK", 0
ConfigurationCancel:
    .byte "Cancel", 0
ShowOrPrint:
    .byte "[1][You can only show or print|this document.][Show|Print| Cancel ]", 0
NoMoreWindows:
    .byte "[1][The GEM Desktop has no more|windows.  Please close a |window that you are not|using.]"
    .byte "[  OK  ]", 0
BadFolderName:
    .byte "[2][You cannot create a folder|with that name. Please retry|and supply a new name, or|"
    .byte "cancel the New Folder request.][ Retry |Cancel]", 0
DiskFull:
    .byte "[1][ Drive %S: does not have | enough room for this | operation.][  OK  ]", 0
TooDeep:
    .byte "[1][This system can not create|or access a folder this far|down the directory tree.][  OK  ]", 0
Illegal:
    .byte "[1][ Illegal operation! ][  OK  ]", 0
TrashAlert:
    .byte "[1][%S is used to|permanently delete files|or folders.][  OK  ]", 0
NoMemory:
    .byte "[3][The system is out of memory!][  OK  ]", 0
FormatFailed:
    .byte "[3][An error has occurred during|format or copy. Target disk|may be write protected|"
    .byte "or unusable.][ Retry |Abort]", 0
FormattedAlert:
    .byte "[1][This disk has %L bytes|available to user.][ Continue | Quit ]", 0
OtherDisk:
    .byte "[3][The destination disk is|not the same type as the|source disk. Please insert|another disk.]"
    .byte "[ Retry |Abort]", 0
SaveDesktop:
    .byte "[1][ Save Desktop?][  OK  | Cancel ]", 0
PrintScreen:
    .byte "[1][Print Screen Display? ][  OK  | Cancel ]", 0
AbortAlert:
    .byte "[1][Abort this operation?][ Yes |No]", 0
NoMoreIcons:
    .byte "[1][Sorry, the desktop cannot|install any more icons.][  OK  ]", 0
NoMorePrograms:
    .byte "[1][Sorry, the desktop cannot|install any more applications.][  OK  ]", 0
NoDrive:
    .byte "[1][Drive %S: does not exist.][ Cancel ]", 0
PrinterSilent:
    .byte "[1][Your output device is not|receiving data!][ Retry | Cancel ]", 0
OpenFailed:
    .byte "[1][Cannot open file|%S][ Skip | Retry |Abort]", 0
FolderFailed:
    .byte "[1][Cannot create directory|%S][ Skip | Retry |Abort]", 0
CopyFailed:
    .byte "[1][An error occurred while |coping a file.][ Skip |Abort]", 0
ReadFailed:
    .byte "[1][An error occurred while |reading the source file.][ Skip |Abort]", 0
CreateFailed:
    .byte "[1][Cannot create file|%S][ Skip | Retry |Abort]", 0
DeleteFailed:
    .byte "[1][Cannot delete file|%S][ Skip | Retry |Abort]", 0
FolderDeleteFailed:
    .byte "[1][Cannot delete directory|%S][ Skip | Retry |Abort]", 0
IsPrinter:
    .byte "[1][%S|is a printing device.][  OK  ]", 0
RenameFailed:
    .byte "[1][ Rename error! ][ Retry |Cancel]", 0
PathTooLong:
    .byte "[1][Path name too long.][  OK  ]", 0
DeleteAll:
    .byte "[2][Do you want to delete all|the files on drive %S?][Yes| No ]", 0
NotAProgram:
    .byte "[1][%S|is not an application.][  OK  ]", 0
DirectoryFailed:
    .byte "[1][Failed to set default |directory.][  OK  ]", 0
AutoFailed:
    .byte "[1][Failed to save AUTO file.][  OK  ]", 0
NoWindowMemory:
    .byte "[1][Failed to allocate window |memory.][  OK  ]", 0
BadKind:
    .byte "[1][Illegal file type.][  OK  ]", 0
WhichIcon:
    .byte "[1][Please select icon type.][Desktop|Window|Cancel]", 0
IntoItself:
    .byte "[1][Illegal directory operation.][ Skip | Abort ]", 0
NothingToInstall:
    .byte "[1][No installable item.][ OK ]", 0
NoMoreFiles:
    .byte "[1][No more files.][  OK  ]", 0
NoLetter:
    .byte "[1][No drive ID.][ Retry ]", 0
BadSettings:
    .byte "[1][Illegal .INF file format.][ OK ]", 0
NoCartridge:
    .byte "[1][No cartridge.][ OK ]", 0
NoSuchIcon:
    .byte "[1][No matching file type.][ OK ]", 0
RemoveOrDelete:
    .byte "[1][Do you want to remove icons|or delete files?][Remove|Delete| Cancel ]", 0
CollectingFailed:
    .byte "[1][Memory cleanup failed.][ OK ]", 0
NotFound:
    .byte "[1][%S not found.][ OK ]", 0
SearchOn:
    .byte "[1][Continue to search? ][OK| Cancel ]", 0
HelpTooWide:
    .byte "[1][Help menu cannot be shown in|this resolution.][ OK ]", 0
NoCartridgeSearch:
    .byte "[1][Cannot search on cartridge.][ OK ]", 0
KeyInUse:
    .byte "[1][Last key is already defined |Do you want to overwrite it? ][OK| Cancel ]", 0
NoCartridgeInfo:
    .byte "[1][Cannot show information|for a cartridge.][ OK ]", 0
BadKey:
    .byte "[1][Illegal function key value.][ OK ]", 0
LocateAlert:
    .byte "[1][%S not found.|Do you want to remove the|icon or locate the item?][Remove| Locate |Cancel]", 0
    .if TOS_VERSION >= $206
    .byte 0 ; to an even address
    .endif

; The pictures.
PictureData:
EmblemPicture:
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00011011, %10110000, %00000000
    .byte %00000000, %00011011, %10110000, %00000000
    .byte %00000000, %00011011, %10110000, %00000000
    .byte %00000000, %00011011, %10110000, %00000000
    .byte %00000000, %00011011, %10110000, %00000000
    .byte %00000000, %00011011, %10110000, %00000000
    .byte %00000000, %00111011, %10111000, %00000000
    .byte %00000000, %00111011, %10111000, %00000000
    .byte %00000000, %00111011, %10111000, %00000000
    .byte %00000000, %00111011, %10111000, %00000000
    .byte %00000000, %01111011, %10111100, %00000000
    .byte %00000000, %01111011, %10111100, %00000000
    .byte %00000000, %11111011, %10111110, %00000000
    .byte %00000001, %11110011, %10011111, %00000000
    .byte %00000011, %11110011, %10011111, %10000000
    .byte %00001111, %11100011, %10001111, %11100000
    .byte %01111111, %11000011, %10000111, %11111100
    .byte %01111111, %10000011, %10000011, %11111100
    .byte %01111110, %00000011, %10000000, %11111100
    .byte %01111000, %00000011, %10000000, %00111100
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00001001, %11111001, %00001111, %10001100
    .byte %00011101, %11111011, %10001111, %11001100
    .byte %00011100, %01100011, %10001100, %11101100
    .byte %00110110, %01100110, %11001100, %11101100
    .byte %00110110, %01100110, %11001101, %11001100
    .byte %01111111, %01101111, %11101101, %10001100
    .byte %01111111, %01101111, %11101101, %11001100
    .byte %01100011, %01101100, %01101100, %11101100
    .byte %01100011, %01101100, %01101100, %01101100
    .byte %00000000, %00000000, %00000000, %00000000
IconShapeMask:
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00111111, %01111111, %11111110, %11111000
    .byte %00111111, %01111111, %00000110, %11111100
    .byte %00111111, %01111111, %01110110, %11111100
    .byte %00111111, %01111111, %01110110, %11111100
    .byte %00111111, %01111111, %01110110, %11111100
    .byte %00111111, %01111111, %01110110, %11111100
    .byte %00111111, %01111111, %01110110, %11111100
    .byte %00111111, %01111111, %00000110, %11111100
    .byte %00111111, %01111111, %11111110, %11111100
    .byte %00111111, %10000000, %00000001, %11111100
    .byte %00111111, %11111111, %11111111, %11111100
    .byte %00111111, %11111111, %11111111, %11111100
    .byte %00111110, %00000000, %00000000, %00111100
    .byte %00111110, %11111111, %11111111, %10111100
    .byte %00111110, %11111111, %11111111, %10111100
    .byte %00111110, %11111111, %11111111, %10111100
    .byte %00111110, %11111111, %11111111, %10111100
    .byte %00111110, %11111111, %11111111, %10111100
    .byte %00111110, %11111111, %11111111, %10111100
    .byte %00111110, %11111111, %11111111, %10111100
    .byte %00111110, %11111111, %11111111, %10111100
    .byte %00111110, %11111111, %11111111, %10111100
    .byte %00100010, %11111111, %11111111, %10111100
    .byte %00101010, %11111111, %11111111, %10111100
    .byte %00100010, %11111111, %11111111, %10111100
    .byte %00111110, %11111111, %11111111, %10111100
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
IconShapePicture:
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %01111111, %11111111, %11111111, %11111000
    .byte %01000000, %10000000, %00000001, %00000100
    .byte %01000000, %10000000, %11111001, %00000010
    .byte %01000000, %10000000, %10001001, %00000011
    .byte %01000000, %10000000, %10001001, %00000011
    .byte %01000000, %10000000, %10001001, %00000011
    .byte %01000000, %10000000, %10001001, %00000011
    .byte %01000000, %10000000, %10001001, %00000011
    .byte %01000000, %10000000, %11111001, %00000011
    .byte %01000000, %10000000, %00000001, %00000011
    .byte %01000000, %01111111, %11111110, %00000011
    .byte %01000000, %00000000, %00000000, %00000011
    .byte %01000000, %00000000, %00000000, %00000011
    .byte %01000001, %11111111, %11111111, %11000011
    .byte %01000001, %00000000, %00000000, %01000011
    .byte %01000001, %00000000, %00000000, %01000011
    .byte %01000001, %00000000, %00000000, %01000011
    .byte %01000001, %00000000, %00000000, %01000011
    .byte %01000001, %00000000, %00000000, %01000011
    .byte %01000001, %00000000, %00000000, %01000011
    .byte %01000001, %00000000, %00000000, %01000011
    .byte %01000001, %00000000, %00000000, %01000011
    .byte %01000001, %00000000, %00000000, %01000011
    .byte %01011101, %00000000, %00000000, %01000011
    .byte %01010101, %00000000, %00000000, %01000011
    .byte %01011101, %00000000, %00000000, %01000011
    .byte %01000001, %00000000, %00000000, %01000011
    .byte %01111111, %11111111, %11111111, %11111111
    .byte %00111111, %11111111, %11111111, %11111111
    .byte %00000000, %00000000, %00000000, %00000000
IconDriveMask:
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00001111, %11100000
    .byte %00000000, %00000000, %00011111, %11110000
    .byte %00000000, %01111111, %01111111, %11111100
    .byte %00000000, %11111111, %11111111, %11111100
    .byte %00000011, %11111111, %11111111, %11111111
    .byte %00000011, %11111111, %11111111, %11111111
    .byte %00001111, %11111111, %11111111, %11111111
    .byte %00001111, %11111111, %11111111, %11111111
    .byte %00111111, %11111111, %11111111, %11111111
    .byte %00111111, %11111111, %11111111, %11111111
    .byte %11111111, %11111111, %11111111, %11111111
    .byte %11111111, %11111111, %11111111, %11111111
    .byte %11111111, %11111111, %11111111, %11111111
    .byte %11111111, %11111111, %11111111, %11111111
    .byte %11111111, %11111111, %11111111, %11111111
    .byte %11111111, %11111111, %11111111, %11111111
    .byte %11111111, %11111111, %11111111, %11111111
    .byte %11111111, %11111111, %11111111, %11111111
    .byte %11111111, %11111111, %11111111, %11111111
    .byte %11111111, %11111111, %11111111, %11111111
    .byte %11111111, %11111111, %11111111, %11111110
    .byte %11111111, %11111111, %11111111, %11111100
    .byte %11111111, %11111111, %11111111, %11111000
    .byte %11111111, %11111111, %11111111, %11110000
    .byte %11111111, %11111111, %11111111, %11100000
    .byte %11111111, %11111111, %11111111, %11000000
    .byte %11111111, %11111111, %11111111, %10000000
    .byte %11111111, %11111111, %11111111, %00000000
    .byte %11111111, %11111111, %11111110, %00000000
    .byte %11111111, %11111111, %11111110, %00000000
IconDrivePicture:
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00001111, %11100000
    .byte %00000000, %00000000, %00011000, %00110000
    .byte %00000000, %01111111, %01110000, %00011100
    .byte %00000000, %11000001, %10000000, %00000100
    .byte %00000011, %10000000, %11111111, %11110111
    .byte %00000010, %00000000, %00000000, %00010101
    .byte %00001111, %11111011, %11111011, %11010011
    .byte %00001000, %00000110, %00001100, %01010111
    .byte %00111111, %11111100, %00000111, %01001101
    .byte %00100000, %00000000, %00000001, %01011001
    .byte %11111111, %11111111, %11111110, %00110001
    .byte %10000000, %00000000, %00000010, %01100011
    .byte %10000000, %00000000, %00000010, %11000101
    .byte %10000000, %00000000, %00000011, %10001001
    .byte %10000000, %00000000, %00000011, %00010011
    .byte %10000000, %00000000, %00000010, %00100101
    .byte %10000000, %00000000, %00000010, %01001001
    .byte %10000000, %00000000, %00000010, %10010001
    .byte %10000001, %11111110, %00000011, %00100011
    .byte %10000001, %00000010, %00000010, %01000110
    .byte %10000001, %00000010, %00000010, %10001100
    .byte %10000001, %11111110, %00000011, %00011000
    .byte %10000000, %00000000, %00000010, %00110000
    .byte %10000000, %00000000, %00000010, %01100000
    .byte %10000011, %00000110, %00000010, %11000000
    .byte %10000111, %11111100, %00000011, %10000000
    .byte %10000000, %00000000, %00000011, %00000000
    .byte %10000000, %00000000, %00000010, %00000000
    .byte %10000000, %00000000, %00000010, %00000000
    .byte %11111111, %11111111, %11111110, %00000000
IconFolderMask:
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00001111, %11111100
    .byte %00000000, %00000000, %00011111, %11111110
    .byte %00011111, %11111111, %11111111, %11111110
    .byte %00111111, %11111111, %11111111, %11111110
    .byte %00111111, %11111111, %11111111, %11111110
    .byte %00111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %00111111, %11111111, %11111111, %11111100
    .byte %00000000, %00000000, %00000000, %00000000
IconFolderPicture:
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00001111, %11111100
    .byte %00000000, %00000000, %00011000, %00000110
    .byte %00011111, %11111111, %11110000, %00000010
    .byte %00100000, %00000000, %00000000, %00000010
    .byte %00111111, %11111111, %11111111, %11110010
    .byte %00100000, %00000000, %00000000, %00001010
    .byte %01000000, %00000000, %00000000, %00000110
    .byte %01000000, %00000000, %00000000, %00000110
    .byte %01000000, %00000000, %00000000, %00000110
    .byte %01000000, %00000000, %00000000, %00000110
    .byte %01000000, %00000000, %00000000, %00000110
    .byte %01000000, %00000000, %00000000, %00000110
    .byte %01000000, %00000000, %00000000, %00000110
    .byte %01000000, %00000000, %00000000, %00000110
    .byte %01000000, %00000000, %00000000, %00000110
    .byte %01000000, %00000000, %00000000, %00000110
    .byte %01000000, %00000000, %00000000, %00000110
    .byte %01000000, %00000000, %00000000, %00000110
    .byte %01000000, %00000000, %00000000, %00000110
    .byte %01000000, %00000000, %00000000, %00000110
    .byte %01000000, %00000000, %00000000, %00000110
    .byte %01000000, %00000000, %00000000, %00000110
    .byte %01000000, %00000000, %00000000, %00000110
    .byte %01000000, %00000000, %00000000, %00000110
    .byte %01100000, %00000000, %00000000, %00000110
    .byte %00111111, %11111111, %11111111, %11111100
    .byte %00000000, %00000000, %00000000, %00000000
IconTrashMask:
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000011, %11100000, %00000000
    .byte %00000000, %01111110, %00111111, %00000000
    .byte %00000001, %11111111, %11111111, %11000000
    .byte %00000011, %11111111, %11111111, %11100000
    .byte %00000011, %11111111, %11111111, %11100000
    .byte %00000001, %11111111, %11111111, %11000000
    .byte %00000001, %11111111, %11111111, %11000000
    .byte %00000001, %11111111, %11111111, %11000000
    .byte %00000001, %11111111, %11111111, %11000000
    .byte %00000001, %11111111, %11111111, %11000000
    .byte %00000001, %11111111, %11111111, %11000000
    .byte %00000001, %11111111, %11111111, %11000000
    .byte %00000001, %11111111, %11111111, %11000000
    .byte %00000001, %11111111, %11111111, %11000000
    .byte %00000001, %11111111, %11111111, %11000000
    .byte %00000001, %11111111, %11111111, %11000000
    .byte %00000001, %11111111, %11111111, %11000000
    .byte %00000001, %11111111, %11111111, %11000000
    .byte %00000001, %11111111, %11111111, %11000000
    .byte %00000001, %11111111, %11111111, %11000000
    .byte %00000001, %11111111, %11111111, %11000000
    .byte %00000001, %11111111, %11111111, %11000000
    .byte %00000001, %11111111, %11111111, %11000000
    .byte %00000001, %11111111, %11111111, %11000000
    .byte %00000001, %11111111, %11111111, %11000000
    .byte %00000001, %11111111, %11111111, %11000000
    .byte %00000001, %11111111, %11111111, %11000000
    .byte %00000000, %11111111, %11111111, %10000000
    .byte %00000000, %00111111, %11111110, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
IconTrashPicture:
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000011, %11100000, %00000000
    .byte %00000000, %01111110, %00111111, %00000000
    .byte %00000001, %11000110, %00110001, %11000000
    .byte %00000010, %00000000, %00000000, %00100000
    .byte %00000011, %11000000, %00000001, %11100000
    .byte %00000001, %01111111, %11111111, %01000000
    .byte %00000001, %00000000, %00000000, %01000000
    .byte %00000001, %01000100, %00100010, %01000000
    .byte %00000001, %01000100, %00100010, %01000000
    .byte %00000001, %01000100, %00100010, %01000000
    .byte %00000001, %01000100, %00100010, %01000000
    .byte %00000001, %01000100, %00100010, %01000000
    .byte %00000001, %01000100, %10001010, %01000000
    .byte %00000001, %01000100, %11011010, %01000000
    .byte %00000001, %01000100, %01110010, %01000000
    .byte %00000001, %01000100, %00100010, %01000000
    .byte %00000001, %01000100, %00100010, %01000000
    .byte %00000001, %01000100, %00100010, %01000000
    .byte %00000001, %01000100, %00100010, %01000000
    .byte %00000001, %01000100, %00100010, %01000000
    .byte %00000001, %01000100, %00100010, %01000000
    .byte %00000001, %01000100, %00100010, %01000000
    .byte %00000001, %01000100, %00100010, %01000000
    .byte %00000001, %01000100, %00100010, %01000000
    .byte %00000001, %01000100, %00100010, %01000000
    .byte %00000001, %01100100, %00100110, %01000000
    .byte %00000001, %10000110, %01100000, %11000000
    .byte %00000000, %11100000, %00000011, %10000000
    .byte %00000000, %00111111, %11111110, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
IconProgramMask:
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %01111111, %11111111, %11111111, %11111100
    .byte %01111111, %11111111, %11111111, %11111100
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %00011111, %11111111, %11111111, %11111110
    .byte %00000000, %00000000, %00000000, %00000000
IconProgramPicture:
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %01111111, %11111111, %11111111, %11111100
    .byte %01000000, %00000000, %00000000, %00000100
    .byte %01010101, %01010101, %01010101, %01010110
    .byte %01000000, %00000000, %00000000, %00000110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01000000, %00000000, %00000000, %00000110
    .byte %01000000, %00000000, %00000000, %00000110
    .byte %01000000, %00000000, %00000000, %00000110
    .byte %01000000, %00000000, %00000000, %00000110
    .byte %01000000, %00000000, %00000000, %00000110
    .byte %01000000, %00000000, %00000000, %00000110
    .byte %01000000, %00000000, %00000000, %00000110
    .byte %01000000, %00000000, %00000000, %00000110
    .byte %01000000, %00000000, %00000000, %00000110
    .byte %01000000, %00000000, %00000000, %00000110
    .byte %01000000, %00000000, %00000000, %00000110
    .byte %01000000, %00000000, %00000000, %00000110
    .byte %01000000, %00000000, %00000000, %00000110
    .byte %01000000, %00000000, %00000000, %00000110
    .byte %01000000, %00000000, %00000000, %00000110
    .byte %01000000, %00000000, %00000000, %00000110
    .byte %01000000, %00000000, %00000000, %00000110
    .byte %01000000, %00000000, %00000000, %00000110
    .byte %01000000, %00000000, %00000000, %00000110
    .byte %01000000, %00000000, %00000000, %00000110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %00011111, %11111111, %11111111, %11111110
    .byte %00000000, %00000000, %00000000, %00000000
IconFileMask:
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00001111, %11111111, %11111111, %00000000
    .byte %00001111, %11111111, %11111111, %00000000
    .byte %00001111, %11111111, %11111111, %01000000
    .byte %00001111, %11111111, %11111111, %01000000
    .byte %00001111, %11111111, %11111111, %01010000
    .byte %00001111, %11111111, %11111111, %01010000
    .byte %00001111, %11111111, %11111111, %01010000
    .byte %00001111, %11111111, %11111111, %01010000
    .byte %00001111, %11111111, %11111111, %01010000
    .byte %00001111, %11111111, %11111111, %01010000
    .byte %00001111, %11111111, %11111111, %01010000
    .byte %00001111, %11111111, %11111111, %01010000
    .byte %00001111, %11111111, %11111111, %01010000
    .byte %00001111, %11111111, %11111111, %01010000
    .byte %00001111, %11111111, %11111111, %01010000
    .byte %00001111, %11111111, %11111111, %01010000
    .byte %00001111, %11111111, %11111111, %01010000
    .byte %00001111, %11111111, %11111111, %01010000
    .byte %00001111, %11111111, %11111111, %01010000
    .byte %00001111, %11111111, %11000000, %01010000
    .byte %00001111, %11111111, %11011110, %01010000
    .byte %00001111, %11111111, %11011100, %11010000
    .byte %00001111, %11111111, %11011001, %11010000
    .byte %00001111, %11111111, %11010011, %11010000
    .byte %00001111, %11111111, %11000111, %11010000
    .byte %00000000, %00000000, %00001111, %11010000
    .byte %00000011, %11111111, %11111111, %11010000
    .byte %00000000, %00000000, %00000000, %00010000
    .byte %00000000, %11111111, %11111111, %11110000
    .byte %00000000, %00000000, %00000000, %00000000
IconFilePicture:
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00011111, %11111111, %11111111, %10000000
    .byte %00010000, %00000000, %00000000, %10000000
    .byte %00010000, %00000000, %00000000, %11100000
    .byte %00010000, %00000000, %00000000, %10100000
    .byte %00010000, %00000000, %00000000, %10111000
    .byte %00010000, %00000000, %00000000, %10101000
    .byte %00010000, %00000000, %00000000, %10101000
    .byte %00010000, %00000000, %00000000, %10101000
    .byte %00010000, %00000000, %00000000, %10101000
    .byte %00010000, %00000000, %00000000, %10101000
    .byte %00010000, %00000000, %00000000, %10101000
    .byte %00010000, %00000000, %00000000, %10101000
    .byte %00010000, %00000000, %00000000, %10101000
    .byte %00010000, %00000000, %00000000, %10101000
    .byte %00010000, %00000000, %00000000, %10101000
    .byte %00010000, %00000000, %00000000, %10101000
    .byte %00010000, %00000000, %00000000, %10101000
    .byte %00010000, %00000000, %00000000, %10101000
    .byte %00010000, %00000000, %00000000, %10101000
    .byte %00010000, %00000000, %00000000, %10101000
    .byte %00010000, %00000000, %00111111, %10101000
    .byte %00010000, %00000000, %00100001, %10101000
    .byte %00010000, %00000000, %00100011, %00101000
    .byte %00010000, %00000000, %00100110, %00101000
    .byte %00010000, %00000000, %00101100, %00101000
    .byte %00010000, %00000000, %00111000, %00101000
    .byte %00011111, %11111111, %11110000, %00101000
    .byte %00000100, %00000000, %00000000, %00101000
    .byte %00000111, %11111111, %11111111, %11101000
    .byte %00000001, %00000000, %00000000, %00001000
    .byte %00000001, %11111111, %11111111, %11111000
IconPrinterMask:
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000011, %01010101, %01010011, %10000000
    .byte %00000110, %10101010, %10101001, %11010000
    .byte %00000110, %01010101, %01010101, %11011000
    .byte %00001100, %00000000, %00000000, %10001000
    .byte %00001100, %00000000, %00000000, %10001000
    .byte %00011000, %00000000, %00000000, %01000010
    .byte %00011000, %00000000, %00000000, %01000000
    .byte %00110000, %00000000, %00000000, %00100000
    .byte %00110000, %00000000, %00000000, %00100000
    .byte %01111111, %11111111, %11111111, %11111100
    .byte %01000000, %00000000, %11111101, %01011100
    .byte %01111111, %11111111, %11111111, %11111100
    .byte %01111111, %11111111, %11111111, %11111100
    .byte %01111111, %11111111, %11111111, %11111100
    .byte %01111111, %11111111, %11111111, %11111100
    .byte %01111111, %11111111, %11111111, %11111100
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
IconPrinterPicture:
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %01111111, %11111000, %00000000
    .byte %00000000, %11111111, %11111100, %00000000
    .byte %00000111, %11111111, %11111111, %11000000
    .byte %00000100, %10101010, %10101100, %01000000
    .byte %00001001, %01010101, %01010110, %00100000
    .byte %00001001, %10101010, %10101010, %00100000
    .byte %00010011, %11111111, %11111111, %01110000
    .byte %00010011, %11111111, %11111111, %01110111
    .byte %00100111, %11111111, %11111111, %10111101
    .byte %00100111, %11111111, %11111111, %10111111
    .byte %01001111, %11111111, %11111111, %11011111
    .byte %01001111, %11111111, %11111111, %11011111
    .byte %10000000, %00000000, %00000000, %00000011
    .byte %10111111, %11111111, %00000010, %10100010
    .byte %10000000, %00000000, %00000000, %00000010
    .byte %10000000, %00000000, %00000000, %00000010
    .byte %10000000, %00000000, %00000000, %00000010
    .byte %10000000, %00000000, %00000000, %00000010
    .byte %10000000, %00000000, %00000000, %00000010
    .byte %11111111, %11111111, %11111111, %11111110
    .byte %11111111, %11111111, %11111111, %11111110
    .byte %00000000, %00000000, %00000000, %00000000
IconLzprinterMask:
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %11111111, %11111111, %00000000
    .byte %00000000, %11100000, %00000001, %00000000
    .byte %00000000, %11100000, %00000001, %00000000
    .byte %00000011, %11101111, %11111110, %11000000
    .byte %00000111, %11110000, %00000000, %01100000
    .byte %00001111, %11111111, %11111111, %11110000
    .byte %00011111, %11111111, %11111111, %11111000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00111111, %11101010, %10101010, %10111100
    .byte %00111111, %11010101, %01010101, %01011100
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %00000000, %00001110
    .byte %01111111, %11111111, %01010101, %01001110
    .byte %01111111, %11111111, %00101010, %10101110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111100, %00000000, %00000010
    .byte %01111111, %11111111, %00000000, %00001110
    .byte %01111111, %11111111, %00000000, %00001110
    .byte %00000000, %00000000, %00101010, %10100000
    .byte %01010101, %01010101, %01010101, %01010100
    .byte %00101010, %10101010, %10101010, %10101000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
IconLzprinterPicture:
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000001, %11111111, %11111111, %10000000
    .byte %00000001, %00000000, %00000000, %10000000
    .byte %00000001, %00011111, %11111110, %10000000
    .byte %00000011, %00011111, %11111110, %11000000
    .byte %00000100, %00010000, %00000001, %00100000
    .byte %00001000, %00001111, %11111111, %10010000
    .byte %00010000, %00000000, %00000000, %00001000
    .byte %00100000, %00000000, %00000000, %00000100
    .byte %00111111, %11111111, %11111111, %11111100
    .byte %01000000, %00010101, %01010101, %01000010
    .byte %01000000, %00101010, %10101010, %10100010
    .byte %11111111, %11111111, %11111111, %11111111
    .byte %10000000, %00000000, %00000000, %00000001
    .byte %10000000, %00000000, %00000000, %00000001
    .byte %10000000, %00000000, %11111111, %11110001
    .byte %10000000, %00000000, %10101010, %10110001
    .byte %10000000, %00000000, %11010101, %01010001
    .byte %10000000, %00000000, %00000000, %00000001
    .byte %10000000, %00000011, %11111111, %11111101
    .byte %10000000, %00000000, %11111111, %11110001
    .byte %10000000, %00000000, %11111111, %11110001
    .byte %11111111, %11111111, %11010101, %01011111
    .byte %10101010, %10101010, %10101010, %10101011
    .byte %11010101, %01010101, %01010101, %01010111
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %00111111, %11111111, %11111111, %11111100
    .byte %00000000, %00000000, %00000000, %00000000
IconCdRomMask:
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00011111, %11110000, %00000000
    .byte %00000000, %01111111, %11111100, %00000000
    .byte %00000001, %11111111, %11110111, %00000000
    .byte %00000011, %11111111, %11111001, %10000000
    .byte %00000111, %11111111, %11110110, %11000000
    .byte %00001111, %11111111, %11111001, %01100000
    .byte %00001111, %11111111, %11110110, %10100000
    .byte %00011111, %11111111, %11111010, %10110000
    .byte %00011111, %11111111, %11111101, %01010000
    .byte %00001111, %11111000, %00110101, %01010000
    .byte %00111011, %11110000, %00010101, %01011000
    .byte %00101110, %11100111, %11001111, %11111000
    .byte %00101011, %10100111, %11001111, %11111000
    .byte %00101010, %11101111, %11101111, %11111000
    .byte %00101010, %10101111, %11101111, %11111000
    .byte %00101010, %11101111, %11101111, %11111000
    .byte %00101011, %11110111, %11011111, %11111000
    .byte %00001111, %11111000, %00111111, %11110000
    .byte %00011111, %11111111, %11111111, %11110000
    .byte %00011111, %11111101, %01111111, %11110000
    .byte %00001111, %11111111, %11111111, %11100000
    .byte %00001111, %11111010, %00111111, %11100000
    .byte %00000111, %11111111, %11111111, %11000000
    .byte %00000011, %11110100, %00011111, %10000000
    .byte %00000001, %11111111, %11111111, %00000000
    .byte %00000000, %01101000, %00001100, %00000000
    .byte %00000000, %00011111, %11110000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
IconCdRomPicture:
    .byte %00000000, %00011111, %11110000, %00000000
    .byte %00000000, %01100000, %00001100, %00000000
    .byte %00000001, %10000000, %00000011, %00000000
    .byte %00000010, %00000000, %00001000, %10000000
    .byte %00000100, %00000000, %00000110, %01000000
    .byte %00001000, %00000000, %00001001, %00100000
    .byte %00010000, %00000000, %00000110, %10010000
    .byte %00010000, %00000000, %00001001, %01010000
    .byte %00100000, %00000000, %00000101, %01001000
    .byte %00100000, %00000000, %00000010, %10101000
    .byte %00110000, %00000111, %11001010, %10101000
    .byte %01000100, %00001111, %11101010, %10100100
    .byte %01010001, %00011000, %00110000, %00000100
    .byte %01010100, %01011000, %00110000, %00000100
    .byte %01010101, %00010000, %00010000, %00000100
    .byte %01010101, %01010000, %00010000, %00000100
    .byte %01010101, %00010000, %00010000, %00000100
    .byte %01010100, %00001000, %00100000, %00000100
    .byte %01110000, %00000111, %11000000, %00001100
    .byte %00100000, %00000000, %00000000, %00001000
    .byte %00100000, %00000010, %10000000, %00001000
    .byte %00110000, %00000000, %00000000, %00011000
    .byte %00010000, %00000101, %11000000, %00010000
    .byte %00011000, %00000000, %00000000, %00110000
    .byte %00001100, %00001011, %11100000, %01100000
    .byte %00000110, %00000000, %00000000, %11000000
    .byte %00000011, %10010111, %11110011, %10000000
    .byte %00000001, %11100000, %00001111, %00000000
    .byte %00000000, %01111111, %11111100, %00000000
    .byte %00000000, %00011111, %11110000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
IconCartridgeMask:
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00011111, %11111111, %11111111, %11100000
    .byte %00011111, %11111111, %11111111, %11100000
    .byte %00011111, %00000000, %00000011, %11101000
    .byte %00011110, %11111111, %11111101, %11100000
    .byte %00011110, %11111111, %11111101, %11101000
    .byte %00011110, %11111111, %11111101, %11100000
    .byte %00011110, %11111111, %11111101, %11101000
    .byte %00011110, %11111111, %11111101, %11100000
    .byte %00011110, %11111111, %11111101, %11101000
    .byte %00011110, %11111111, %11111101, %11100000
    .byte %00011110, %11111111, %11111101, %11101000
    .byte %00011110, %11111111, %11111101, %11100000
    .byte %00011110, %11111111, %11111101, %11101000
    .byte %00011110, %11111111, %11111101, %11100000
    .byte %00011110, %11111111, %11111101, %11101000
    .byte %00011110, %11111111, %11111101, %11100000
    .byte %00011110, %11111111, %11111101, %11101000
    .byte %00011111, %00000000, %00000011, %11100000
    .byte %00011111, %11111111, %11111111, %11101000
    .byte %00011111, %11111111, %11111111, %11101000
    .byte %00011111, %11111111, %11111111, %11101000
    .byte %00010000, %00000000, %00000000, %00101000
    .byte %00010000, %00000000, %00000000, %00101000
    .byte %00010011, %01111111, %11111101, %10101000
    .byte %00010011, %01010101, %01010101, %10101000
    .byte %00010000, %01010101, %01010100, %00101000
    .byte %00010011, %00000000, %00000001, %10101000
    .byte %00000011, %11111111, %11111111, %10000000
    .byte %00000000, %00000000, %00000000, %00000000
IconCartridgePicture:
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00111111, %11111111, %11111111, %11110000
    .byte %00100000, %00000000, %00000000, %00011000
    .byte %00100000, %00000000, %00000000, %00011100
    .byte %00100000, %11111111, %11111100, %00010100
    .byte %00100001, %00000000, %00000010, %00011100
    .byte %00100001, %00000000, %00000010, %00010100
    .byte %00100001, %00000000, %00000010, %00011100
    .byte %00100001, %00000000, %00000010, %00010100
    .byte %00100001, %00000000, %00000010, %00011100
    .byte %00100001, %00000000, %00000010, %00010100
    .byte %00100001, %00000000, %00000010, %00011100
    .byte %00100001, %00000000, %00000010, %00010100
    .byte %00100001, %00000000, %00000010, %00011100
    .byte %00100001, %00000000, %00000010, %00010100
    .byte %00100001, %00000000, %00000010, %00011100
    .byte %00100001, %00000000, %00000010, %00010100
    .byte %00100001, %00000000, %00000010, %00011100
    .byte %00100001, %00000000, %00000010, %00010100
    .byte %00100000, %11111111, %11111100, %00011100
    .byte %00100000, %00000000, %00000000, %00010100
    .byte %00100000, %00000000, %00000000, %00010100
    .byte %00100000, %00000000, %00000000, %00010100
    .byte %00101111, %11111111, %11111111, %11010100
    .byte %00101111, %11111111, %11111111, %11010100
    .byte %00101100, %10000000, %00000010, %01010100
    .byte %00101100, %10101010, %10101010, %01010100
    .byte %00101111, %10101010, %10101011, %11010100
    .byte %00101100, %11111111, %11111110, %01010100
    .byte %00111100, %00000000, %00000000, %01111000
    .byte %00000000, %00000000, %00000000, %00000000
IconFloppyDiskMask:
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00111111, %01111111, %11111110, %11111000
    .byte %00111111, %01111111, %00000110, %11111100
    .byte %00111111, %01111111, %01110110, %11111100
    .byte %00111111, %01111111, %01110110, %11111100
    .byte %00111111, %01111111, %01110110, %11111100
    .byte %00111111, %01111111, %01110110, %11111100
    .byte %00111111, %01111111, %01110110, %11111100
    .byte %00111111, %01111111, %00000110, %11111100
    .byte %00111111, %01111111, %11111110, %11111100
    .byte %00111111, %10000000, %00000001, %11111100
    .byte %00111111, %11111111, %11111111, %11111100
    .byte %00111111, %11111111, %11111111, %11111100
    .byte %00111110, %00000000, %00000000, %00111100
    .byte %00111110, %11111111, %11111111, %10111100
    .byte %00111110, %11111111, %11111111, %10111100
    .byte %00111110, %11111111, %11111111, %10111100
    .byte %00111110, %11111111, %11111111, %10111100
    .byte %00111110, %11111111, %11111111, %10111100
    .byte %00111110, %11111111, %11111111, %10111100
    .byte %00111110, %11111111, %11111111, %10111100
    .byte %00111110, %11111111, %11111111, %10111100
    .byte %00111110, %11111111, %11111111, %10111100
    .byte %00100010, %11111111, %11111111, %10111100
    .byte %00101010, %11111111, %11111111, %10111100
    .byte %00100010, %11111111, %11111111, %10111100
    .byte %00111110, %11111111, %11111111, %10111100
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
IconFloppyDiskPicture:
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %01111111, %11111111, %11111111, %11111000
    .byte %01000000, %10000000, %00000001, %00000100
    .byte %01000000, %10000000, %11111001, %00000010
    .byte %01000000, %10000000, %10001001, %00000011
    .byte %01000000, %10000000, %10001001, %00000011
    .byte %01000000, %10000000, %10001001, %00000011
    .byte %01000000, %10000000, %10001001, %00000011
    .byte %01000000, %10000000, %10001001, %00000011
    .byte %01000000, %10000000, %11111001, %00000011
    .byte %01000000, %10000000, %00000001, %00000011
    .byte %01000000, %01111111, %11111110, %00000011
    .byte %01000000, %00000000, %00000000, %00000011
    .byte %01000000, %00000000, %00000000, %00000011
    .byte %01000001, %11111111, %11111111, %11000011
    .byte %01000001, %00000000, %00000000, %01000011
    .byte %01000001, %00000000, %00000000, %01000011
    .byte %01000001, %00000000, %00000000, %01000011
    .byte %01000001, %00000000, %00000000, %01000011
    .byte %01000001, %00000000, %00000000, %01000011
    .byte %01000001, %00000000, %00000000, %01000011
    .byte %01000001, %00000000, %00000000, %01000011
    .byte %01000001, %00000000, %00000000, %01000011
    .byte %01000001, %00000000, %00000000, %01000011
    .byte %01011101, %00000000, %00000000, %01000011
    .byte %01010101, %00000000, %00000000, %01000011
    .byte %01011101, %00000000, %00000000, %01000011
    .byte %01000001, %00000000, %00000000, %01000011
    .byte %01111111, %11111111, %11111111, %11111111
    .byte %00111111, %11111111, %11111111, %11111111
    .byte %00000000, %00000000, %00000000, %00000000
IconNewProgramMask:
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00011111, %11111111, %11111111, %11000000
    .byte %00011111, %11111111, %11111111, %11010000
    .byte %00011111, %11111111, %11111111, %11010000
    .byte %00000111, %11111111, %11111111, %11010000
    .byte %00011011, %11111111, %11111111, %11010000
    .byte %00011111, %11111111, %11111111, %11010000
    .byte %00011111, %11111111, %11111111, %11010000
    .byte %00011111, %11111111, %11111111, %11010000
    .byte %00011111, %11111111, %11111111, %11010000
    .byte %00011111, %11111111, %11111111, %11010000
    .byte %00011111, %11111111, %11111111, %11010000
    .byte %00000111, %11111111, %11111111, %11010000
    .byte %00011011, %11111111, %11111111, %11010000
    .byte %00011111, %11111111, %11111111, %11010000
    .byte %00011111, %11111111, %11111111, %11010000
    .byte %00011111, %11111111, %11111111, %11010000
    .byte %00011111, %11111111, %11111111, %11010000
    .byte %00011111, %11111111, %11111111, %11010000
    .byte %00011111, %11111111, %11111111, %11010000
    .byte %00000111, %11111111, %11111111, %11010000
    .byte %00011011, %11111111, %11111111, %11010000
    .byte %00011111, %11111111, %11111111, %11010000
    .byte %00011111, %11111111, %11111111, %11010000
    .byte %00011111, %11111111, %11111111, %11010000
    .byte %00000000, %00000000, %00000000, %00010000
    .byte %00010101, %01010101, %01010101, %01010000
    .byte %00001010, %10101010, %10101010, %10100000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
IconNewProgramPicture:
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00011111, %11111111, %11111111, %11100000
    .byte %00100000, %00000000, %00000000, %00110000
    .byte %00100000, %00000000, %00000000, %00101000
    .byte %00100000, %00000000, %00000000, %00101000
    .byte %00111000, %00000000, %00000000, %00101000
    .byte %01100100, %00000000, %00000000, %00101000
    .byte %01100000, %00000000, %00000000, %00101000
    .byte %01100000, %00000000, %00000000, %00101000
    .byte %00100000, %00000000, %00000000, %00101000
    .byte %00100000, %00000000, %00000000, %00101000
    .byte %00100000, %00000000, %00000000, %00101000
    .byte %00100000, %00000000, %00000000, %00101000
    .byte %00111000, %00000000, %00000000, %00101000
    .byte %01100100, %00000000, %00000000, %00101000
    .byte %01100000, %00000000, %00000000, %00101000
    .byte %01100000, %00000000, %00000000, %00101000
    .byte %00100000, %00000000, %00000000, %00101000
    .byte %00100000, %00000000, %00000000, %00101000
    .byte %00100000, %00000000, %00000000, %00101000
    .byte %00100000, %00000000, %00000000, %00101000
    .byte %00111000, %00000000, %00000000, %00101000
    .byte %01100100, %00000000, %00000000, %00101000
    .byte %01100000, %00000000, %00000000, %00101000
    .byte %01100000, %00000000, %00000000, %00101000
    .byte %00100000, %00000000, %00000000, %00101000
    .byte %00111111, %11111111, %11111111, %11101000
    .byte %00101010, %10101010, %10101010, %10101000
    .byte %00010101, %01010101, %01010101, %01011000
    .byte %00001111, %11111111, %11111111, %11111000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
IconHardDiskMask:
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %11111111, %11111111, %00000000
    .byte %00000001, %11111111, %11111111, %10000000
    .byte %00000011, %00011111, %11111000, %11000000
    .byte %00000110, %00111111, %11111100, %01100000
    .byte %00001100, %01111111, %11111110, %00110000
    .byte %00011111, %11111111, %11111111, %11111000
    .byte %00111111, %11111111, %11111111, %11111100
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11010110
    .byte %01000001, %11111111, %11111111, %11111110
    .byte %01111111, %11111111, %11111111, %11111110
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00111111, %11111111, %11111111, %11111100
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
IconHardDiskPicture:
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %11111111, %11111111, %00000000
    .byte %00000001, %00000000, %00000000, %10000000
    .byte %00000010, %00000000, %00000000, %01000000
    .byte %00000100, %11100000, %00000111, %00100000
    .byte %00001001, %11000000, %00000011, %10010000
    .byte %00010011, %10000000, %00000001, %11001000
    .byte %00100000, %00000000, %00000000, %00000100
    .byte %01000000, %00000000, %00000000, %00000010
    .byte %10000000, %00000000, %00000000, %00000001
    .byte %11111111, %11111111, %11111111, %11111111
    .byte %10000000, %00000000, %00000000, %00000001
    .byte %10000000, %00000000, %00000000, %00000001
    .byte %10000000, %00000000, %00000000, %00000001
    .byte %10000000, %00000000, %00000000, %00000001
    .byte %10000000, %00000000, %00000000, %00000001
    .byte %10000000, %00000000, %00000000, %00101001
    .byte %10111110, %00000000, %00000000, %00000001
    .byte %10000000, %00000000, %00000000, %00000001
    .byte %11111111, %11111111, %11111111, %11111111
    .byte %01000000, %00000000, %00000000, %00000010
    .byte %00111111, %11111111, %11111111, %11111100
    .byte %00011111, %11111111, %11111111, %11111000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
IconShapeMask2:
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00011111, %11110000, %00000000
    .byte %00000000, %01111111, %11111100, %00000000
    .byte %00000001, %11111111, %11110111, %00000000
    .byte %00000011, %11111111, %11111001, %10000000
    .byte %00000111, %11111111, %11110110, %11000000
    .byte %00001111, %11111111, %11111001, %01100000
    .byte %00001111, %11111111, %11110110, %10100000
    .byte %00011111, %11111111, %11111010, %10110000
    .byte %00011111, %11111111, %11111101, %01010000
    .byte %00001111, %11111000, %00110101, %01010000
    .byte %00111011, %11110000, %00010101, %01011000
    .byte %00101110, %11100111, %11001111, %11111000
    .byte %00101011, %10100111, %11001111, %11111000
    .byte %00101010, %11101111, %11101111, %11111000
    .byte %00101010, %10101111, %11101111, %11111000
    .byte %00101010, %11101111, %11101111, %11111000
    .byte %00101011, %11110111, %11011111, %11111000
    .byte %00001111, %11111000, %00111111, %11110000
    .byte %00011111, %11111111, %11111111, %11110000
    .byte %00011111, %11111101, %01111111, %11110000
    .byte %00001111, %11111111, %11111111, %11100000
    .byte %00001111, %11111010, %00111111, %11100000
    .byte %00000111, %11111111, %11111111, %11000000
    .byte %00000011, %11110100, %00011111, %10000000
    .byte %00000001, %11111111, %11111111, %00000000
    .byte %00000000, %01101000, %00001100, %00000000
    .byte %00000000, %00011111, %11110000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
IconShapePicture2:
    .byte %00000000, %00011111, %11110000, %00000000
    .byte %00000000, %01100000, %00001100, %00000000
    .byte %00000001, %10000000, %00000011, %00000000
    .byte %00000010, %00000000, %00001000, %10000000
    .byte %00000100, %00000000, %00000110, %01000000
    .byte %00001000, %00000000, %00001001, %00100000
    .byte %00010000, %00000000, %00000110, %10010000
    .byte %00010000, %00000000, %00001001, %01010000
    .byte %00100000, %00000000, %00000101, %01001000
    .byte %00100000, %00000000, %00000010, %10101000
    .byte %00110000, %00000111, %11001010, %10101000
    .byte %01000100, %00001111, %11101010, %10100100
    .byte %01010001, %00011000, %00110000, %00000100
    .byte %01010100, %01011000, %00110000, %00000100
    .byte %01010101, %00010000, %00010000, %00000100
    .byte %01010101, %01010000, %00010000, %00000100
    .byte %01010101, %00010000, %00010000, %00000100
    .byte %01010100, %00001000, %00100000, %00000100
    .byte %01110000, %00000111, %11000000, %00001100
    .byte %00100000, %00000000, %00000000, %00001000
    .byte %00100000, %00000010, %10000000, %00001000
    .byte %00110000, %00000000, %00000000, %00011000
    .byte %00010000, %00000101, %11000000, %00010000
    .byte %00011000, %00000000, %00000000, %00110000
    .byte %00001100, %00001011, %11100000, %01100000
    .byte %00000110, %00000000, %00000000, %11000000
    .byte %00000011, %10010111, %11110011, %10000000
    .byte %00000001, %11100000, %00001111, %00000000
    .byte %00000000, %01111111, %11111100, %00000000
    .byte %00000000, %00011111, %11110000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000
    .byte %00000000, %00000000, %00000000, %00000000

; Where the free texts are.
TextPlaces:
    Long ShowOrPrint - Start
    Long NoMoreWindows - Start
    Long BadFolderName - Start
    Long DiskFull - Start
    Long TooDeep - Start
    Long Illegal - Start
    Long TrashAlert - Start
    Long NoMemory - Start
    Long FormatFailed - Start
    Long FormattedAlert - Start
    Long OtherDisk - Start
    Long SaveDesktop - Start
    Long PrintScreen - Start
    Long AbortAlert - Start
    Long NoMoreIcons - Start
    Long NoMorePrograms - Start
    Long NoDrive - Start
    Long PrinterSilent - Start
    Long OpenFailed - Start
    Long FolderFailed - Start
    Long CopyFailed - Start
    Long ReadFailed - Start
    Long CreateFailed - Start
    Long DeleteFailed - Start
    Long FolderDeleteFailed - Start
    Long IsPrinter - Start
    Long RenameFailed - Start
    Long PathTooLong - Start
    Long DeleteAll - Start
    Long NotAProgram - Start
    Long DirectoryFailed - Start
    Long AutoFailed - Start
    Long NoWindowMemory - Start
    Long BadKind - Start
    Long WhichIcon - Start
    Long IntoItself - Start
    Long NothingToInstall - Start
    Long NoMoreFiles - Start
    Long NoLetter - Start
    Long BadSettings - Start
    Long NoCartridge - Start
    Long NoSuchIcon - Start
    Long RemoveOrDelete - Start
    Long CollectingFailed - Start
    Long NotFound - Start
    Long SearchOn - Start
    Long HelpTooWide - Start
    Long NoCartridgeSearch - Start
    Long KeyInUse - Start
    Long NoCartridgeInfo - Start
    Long BadKey - Start
    Long LocateAlert - Start

; What the pictures are.
Pictures:
Emblem:
    Picture EmblemPicture - Start, 4, 32, 0, 0, $1

; The icons.
Icons:
IconShape:
    Long IconShapeMask - Start
    Long IconShapePicture - Start
    Long IconShapeName - Start
    .dbyt $1000, 0, 0 ; the colors, and the place of a letter
    .dbyt 0, 0, 32, 32 ; <IconDetails::AREA>
    .dbyt 16, 24, 0, 8 ; <IconDetails::LABEL_AREA>
IconDrive:
    Long IconDriveMask - Start
    Long IconDrivePicture - Start
    Long IconDriveName - Start
    .dbyt $1042, 5, 14 ; the colors, and the place of a letter
    .dbyt 20, 0, 32, 32 ; <IconDetails::AREA>
    .dbyt 0, 32, 72, 8 ; <IconDetails::LABEL_AREA>
IconFolder:
    Long IconFolderMask - Start
    Long IconFolderPicture - Start
    Long IconFolderName - Start
    .dbyt $1000, 0, 0 ; the colors, and the place of a letter
    .dbyt 20, 0, 32, 32 ; <IconDetails::AREA>
    .dbyt 0, 32, 72, 8 ; <IconDetails::LABEL_AREA>
IconTrash:
    Long IconTrashMask - Start
    Long IconTrashPicture - Start
    Long IconTrashName - Start
    .dbyt $1000, 0, 0 ; the colors, and the place of a letter
    .dbyt 20, 0, 32, 32 ; <IconDetails::AREA>
    .dbyt 0, 32, 72, 8 ; <IconDetails::LABEL_AREA>
IconProgram:
    Long IconProgramMask - Start
    Long IconProgramPicture - Start
    Long IconProgramName - Start
    .dbyt $1000, 0, 0 ; the colors, and the place of a letter
    .dbyt 20, 0, 32, 32 ; <IconDetails::AREA>
    .dbyt 0, 32, 72, 8 ; <IconDetails::LABEL_AREA>
IconFile:
    Long IconFileMask - Start
    Long IconFilePicture - Start
    Long IconFileName - Start
    .dbyt $1000, 0, 0 ; the colors, and the place of a letter
    .dbyt 20, 0, 32, 32 ; <IconDetails::AREA>
    .dbyt 0, 32, 72, 8 ; <IconDetails::LABEL_AREA>
IconPrinter:
    Long IconPrinterMask - Start
    Long IconPrinterPicture - Start
    Long IconPrinterName - Start
    .dbyt $1000, 0, 0 ; the colors, and the place of a letter
    .dbyt 20, 0, 32, 32 ; <IconDetails::AREA>
    .dbyt 0, 32, 72, 8 ; <IconDetails::LABEL_AREA>
IconLzprinter:
    Long IconLzprinterMask - Start
    Long IconLzprinterPicture - Start
    Long IconLzprinterName - Start
    .dbyt $1000, 0, 0 ; the colors, and the place of a letter
    .dbyt 20, 0, 32, 32 ; <IconDetails::AREA>
    .dbyt 0, 32, 72, 8 ; <IconDetails::LABEL_AREA>
IconCdRom:
    Long IconCdRomMask - Start
    Long IconCdRomPicture - Start
    Long IconCdRomName - Start
    .dbyt $1063, 13, 2 ; the colors, and the place of a letter
    .dbyt 20, 0, 32, 32 ; <IconDetails::AREA>
    .dbyt 0, 32, 72, 8 ; <IconDetails::LABEL_AREA>
IconCartridge:
    Long IconCartridgeMask - Start
    Long IconCartridgePicture - Start
    Long IconCartridgeName - Start
    .dbyt $1063, 13, 11 ; the colors, and the place of a letter
    .dbyt 20, 0, 32, 32 ; <IconDetails::AREA>
    .dbyt 0, 32, 72, 8 ; <IconDetails::LABEL_AREA>
IconFloppyDisk:
    Long IconFloppyDiskMask - Start
    Long IconFloppyDiskPicture - Start
    Long IconFloppyDiskName - Start
    .dbyt $1041, 14, 18 ; the colors, and the place of a letter
    .dbyt 20, 0, 32, 32 ; <IconDetails::AREA>
    .dbyt 0, 32, 72, 8 ; <IconDetails::LABEL_AREA>
IconNewProgram:
    Long IconNewProgramMask - Start
    Long IconNewProgramPicture - Start
    Long IconNewProgramName - Start
    .dbyt $1000, 0, 0 ; the colors, and the place of a letter
    .dbyt 20, 0, 32, 32 ; <IconDetails::AREA>
    .dbyt 0, 32, 72, 8 ; <IconDetails::LABEL_AREA>
IconHardDisk:
    Long IconHardDiskMask - Start
    Long IconHardDiskPicture - Start
    Long IconHardDiskName - Start
    .dbyt $1041, 13, 18 ; the colors, and the place of a letter
    .dbyt 20, 0, 32, 32 ; <IconDetails::AREA>
    .dbyt 0, 32, 72, 8 ; <IconDetails::LABEL_AREA>
IconShape2:
    Long IconShapeMask2 - Start
    Long IconShapePicture2 - Start
    Long IconShapeName2 - Start
    .dbyt $1000, 0, 0 ; the colors, and the place of a letter
    .dbyt 0, 0, 32, 32 ; <IconDetails::AREA>
    .dbyt 16, 24, 0, 8 ; <IconDetails::LABEL_AREA>

; The texts with fonts and colors.
EditedTexts:
FileTitleField:
    Edited FileTitle, FileTitleTemplate, FileTitleLetters, 3, 6, 2, $1180, -1 & $FFFF
FilePathField:
    Edited FilePath, FilePathTemplate, FilePathLetters, 3, 6, 0, $1180, -1 & $FFFF
FileNameField:
    Edited FileName, FileNameTemplate, FileNameLetters, 3, 6, 0, $1180, -1 & $FFFF
FileBytesField:
    Edited FileBytes, FileBytesTemplate, FileBytesLetters, 3, 6, 1, $1180, -1 & $FFFF
FileDateField:
    Edited FileDate, FileDateTemplate, FileDateLetters, 3, 6, 0, $1180, -1 & $FFFF
FileTimeField:
    Edited FileTime, FileTimeTemplate, FileTimeLetters, 3, 6, 0, $1180, -1 & $FFFF
FileFoldersField:
    Edited FileFolders, FileFoldersTemplate, FileFoldersLetters, 3, 6, 1, $1180, -1 & $FFFF
FileFilesField:
    Edited FileFiles, FileFilesTemplate, FileFilesLetters, 3, 6, 1, $1180, -1 & $FFFF
DiskDriveField:
    Edited DiskDrive, DiskDriveTemplate, DiskDriveLetters, 3, 6, 0, $1180, -1 & $FFFF
DiskLabelField:
    Edited DiskLabel, DiskLabelTemplate, DiskLabelLetters, 3, 6, 0, $1180, -1 & $FFFF
DiskFoldersField:
    Edited DiskFolders, DiskFoldersTemplate, DiskFoldersLetters, 3, 6, 1, $1180, -1 & $FFFF
DiskFilesField:
    Edited DiskFiles, DiskFilesTemplate, DiskFilesLetters, 3, 6, 1, $1180, -1 & $FFFF
DiskUsedField:
    Edited DiskUsed, DiskUsedTemplate, DiskUsedLetters, 3, 6, 1, $1180, -1 & $FFFF
DiskFreeField:
    Edited DiskFree, DiskFreeTemplate, DiskFreeLetters, 3, 6, 1, $1180, -1 & $FFFF
OpenNameField:
    Edited OpenName, OpenNameTemplate, OpenNameLetters, 3, 6, 0, $1180, -1 & $FFFF
OpenParametersField:
    Edited OpenParameters, OpenParametersTemplate, OpenParametersLetters, 3, 6, 0, $1180, -1 & $FFFF
DesktopIconLetterField:
    Edited DesktopIconLetter, DesktopIconLetterTemplate, DesktopIconLetterLetters, 3, 6, 0, $1180, -1 & $FFFF
DesktopIconNameField:
    Edited DesktopIconName, DesktopIconNameTemplate, DesktopIconNameLetters, 3, 6, 0, $1180, -1 & $FFFF
ProgramNameField:
    Edited ProgramName, ProgramNameTemplate, ProgramNameLetters, 3, 6, 0, $1180, -1 & $FFFF
ProgramParametersField:
    Edited ProgramParameters, ProgramParametersTemplate, ProgramParametersLetters, 3, 6, 0, $1180, -1 & $FFFF
ProgramDocumentsField:
    Edited ProgramDocuments, ProgramDocumentsTemplate, ProgramDocumentsLetters, 3, 6, 0, $1180, -1 & $FFFF
ProgramKeyField:
    Edited ProgramKey, ProgramKeyTemplate, ProgramKeyLetters, 3, 6, 0, $1180, -1 & $FFFF
NewFolderNameField:
    Edited NewFolderName, NewFolderNameTemplate, NewFolderNameLetters, 3, 6, 0, $1180, -1 & $FFFF
FormatLabelField:
    Edited FormatLabel, FormatLabelTemplate, FormatLabelLetters, 3, 6, 0, $1180, -1 & $FFFF
PrintNameField:
    Edited PrintName, PrintNameTemplate, PrintNameLetters, 3, 6, 0, $1180, -1 & $FFFF
ColorsTextField:
    Edited ColorsText, ColorsTextTemplate, ColorsTextLetters, 3, 6, 2, $1180, -1 & $FFFF
FileMaskPatternField:
    Edited FileMaskPattern, FileMaskPatternTemplate, FileMaskPatternLetters, 3, 6, 0, $1180, -1 & $FFFF
CommandCommandField:
    Edited CommandCommand, CommandCommandTemplate, CommandCommandLetters, 3, 6, 0, $1180, -1 & $FFFF
TextLineLineField:
    Edited TextLineLine, TextLineLineTemplate, TextLineLineLetters, 3, 6, 0, $1100, -1 & $FFFF
ConflictTitleField:
    Edited ConflictTitle, ConflictTitleTemplate, ConflictTitleLetters, 3, 6, 2, $1180, -1 & $FFFF
ConflictNameField:
    Edited ConflictName, ConflictNameTemplate, ConflictNameLetters, 3, 6, 0, $1180, -1 & $FFFF
ConflictNewNameField:
    Edited ConflictNewName, ConflictNewNameTemplate, ConflictNewNameLetters, 3, 6, 0, $1180, -1 & $FFFF
CopyTitleField:
    Edited CopyTitle, CopyTitleTemplate, CopyTitleLetters, 3, 6, 2, $1180, -1 & $FFFF
CopyFoldersField:
    Edited CopyFolders, CopyFoldersTemplate, CopyFoldersLetters, 3, 6, 0, $1180, -1 & $FFFF
CopyFilesField:
    Edited CopyFiles, CopyFilesTemplate, CopyFilesLetters, 3, 6, 0, $1180, -1 & $FFFF
CopySourceField:
    Edited CopySource, CopySourceTemplate, CopySourceLetters, 3, 6, 0, $1180, -1 & $FFFF
CopyTargetField:
    Edited CopyTarget, CopyTargetTemplate, CopyTargetLetters, 3, 6, 0, $1180, -1 & $FFFF
CopyFileField:
    Edited CopyFile, CopyFileTemplate, CopyFileLetters, 3, 6, 0, $1180, -1 & $FFFF
CopyFolderField:
    Edited CopyFolder, CopyFolderTemplate, CopyFolderLetters, 3, 6, 0, $1180, -1 & $FFFF
WindowIconNameField:
    Edited WindowIconName, WindowIconNameTemplate, WindowIconNameLetters, 3, 6, 0, $1180, -1 & $FFFF
HelpTextField:
    Edited HelpText, HelpTextTemplate, HelpTextLetters, 3, 6, 0, $1180, -1 & $FFFF
HelpTextField2:
    Edited HelpText2, HelpTextTemplate2, HelpTextLetters2, 3, 6, 0, $1180, -1 & $FFFF
HelpTextField3:
    Edited HelpText3, HelpTextTemplate3, HelpTextLetters3, 3, 6, 0, $1180, -1 & $FFFF
HelpTextField4:
    Edited HelpText4, HelpTextTemplate4, HelpTextLetters4, 3, 6, 0, $1180, -1 & $FFFF
HelpTextField5:
    Edited HelpText5, HelpTextTemplate5, HelpTextLetters5, 3, 6, 0, $1180, -1 & $FFFF
HelpTextField6:
    Edited HelpText6, HelpTextTemplate6, HelpTextLetters6, 3, 6, 0, $1180, -1 & $FFFF
HelpTextField7:
    Edited HelpText7, HelpTextTemplate7, HelpTextLetters7, 3, 6, 0, $1180, -1 & $FFFF
HelpTextField8:
    Edited HelpText8, HelpTextTemplate8, HelpTextLetters8, 3, 6, 0, $1180, -1 & $FFFF
HelpTextField9:
    Edited HelpText9, HelpTextTemplate9, HelpTextLetters9, 3, 6, 0, $1180, -1 & $FFFF
MoreHelpTextField:
    Edited MoreHelpText, MoreHelpTextTemplate, MoreHelpTextLetters, 3, 6, 0, $1180, -1 & $FFFF
MoreHelpTextField2:
    Edited MoreHelpText2, MoreHelpTextTemplate2, MoreHelpTextLetters2, 3, 6, 0, $1180, -1 & $FFFF
MoreHelpTextField3:
    Edited MoreHelpText3, MoreHelpTextTemplate3, MoreHelpTextLetters3, 3, 6, 0, $1180, -1 & $FFFF
MoreHelpTextField4:
    Edited MoreHelpText4, MoreHelpTextTemplate4, MoreHelpTextLetters4, 3, 6, 0, $1180, -1 & $FFFF
MoreHelpTextField5:
    Edited MoreHelpText5, MoreHelpTextTemplate5, MoreHelpTextLetters5, 3, 6, 0, $1180, -1 & $FFFF
MoreHelpTextField6:
    Edited MoreHelpText6, MoreHelpTextTemplate6, MoreHelpTextLetters6, 3, 6, 0, $1180, -1 & $FFFF
MoreHelpTextField7:
    Edited MoreHelpText7, MoreHelpTextTemplate7, MoreHelpTextLetters7, 3, 6, 0, $1180, -1 & $FFFF
SearchNameField:
    Edited SearchName, SearchNameTemplate, SearchNameLetters, 3, 6, 0, $1180, -1 & $FFFF
ConfigurationPathField:
    Edited ConfigurationPath, ConfigurationPathTemplate, ConfigurationPathLetters, 3, 6, 0, $1180, -1 & $FFFF
ConfigurationKeyField:
    Edited ConfigurationKey, ConfigurationKeyTemplate, ConfigurationKeyLetters, 3, 6, 0, $1180, -1 & $FFFF
ConfigurationItemField:
    Edited ConfigurationItem, ConfigurationItemTemplate, ConfigurationItemLetters, 3, 6, 0, $1180, -1 & $FFFF
ConfigurationLetterField:
    Edited ConfigurationLetter, ConfigurationLetterTemplate, ConfigurationLetterLetters, 3, 6, 0, $1180, -1 & $FFFF
ConfigurationMemoryField:
    Edited ConfigurationMemory, ConfigurationMemoryTemplate, ConfigurationMemoryLetters, 3, 6, 0, $1180, -1 & $FFFF

; The dialogs.
Objects:
;; <DesktopTree::MENU>.
MenuTree:
    Object -1, 1, 7, FRAME, 0, 0, 0, 0, 0, 80, 25 ; 0
    Object 7, 2, 2, BOX, 0, 0, $1100, 0, 0, 80, 2 << 8 | 1 ; 1
    Object 1, 3, 6, FRAME, 0, 0, 0, 2, 0, 27, 3 << 8 | 1 ; 2
    Object 4, -1, -1, TITLE, 0, 0, MenuDesk - Start, 0, 0, 6, 3 << 8 | 1 ; 3: <MenuItem::DESK>
    Object 5, -1, -1, TITLE, 0, 0, MenuFile - Start, 6, 0, 6, 3 << 8 | 1 ; 4: <MenuItem::FILE>
    Object 6, -1, -1, TITLE, 0, 0, MenuView - Start, 12, 0, 6, 3 << 8 | 1 ; 5: <MenuItem::VIEW>
    Object 2, -1, -1, TITLE, 0, 0, MenuOptions - Start, 18, 0, 9, 3 << 8 | 1 ; 6: <MenuItem::OPTIONS>
    Object 0, 8, 45, FRAME, 0, 0, 0, 0, 3 << 8 | 1, 80, 24 ; 7
    Object 17, 9, 16, BOX, 0, 0, OUTLINE | $1100, 2, 0, 20, 8 ; 8
    Object 10, -1, -1, LABEL, 0, 0, MenuDesktopInfo - Start, 0, 0, 20, 1 ; 9: <MenuItem::DESKTOP_INFO>
    Object 11, -1, -1, LABEL, 0, ObjectState::DISABLED, MenuLine - Start, 0, 1, 20, 1 ; 10
    Object 12, -1, -1, LABEL, 0, 0, MenuAccessory1 - Start, 0, 2, 20, 1 ; 11
    Object 13, -1, -1, LABEL, 0, 0, MenuAccessory2 - Start, 0, 3, 20, 1 ; 12
    Object 14, -1, -1, LABEL, 0, 0, MenuAccessory3 - Start, 0, 4, 20, 1 ; 13
    Object 15, -1, -1, LABEL, 0, 0, MenuAccessory4 - Start, 0, 5, 20, 1 ; 14
    Object 16, -1, -1, LABEL, 0, 0, MenuAccessory5 - Start, 0, 6, 20, 1 ; 15
    Object 8, -1, -1, LABEL, 0, 0, MenuAccessory6 - Start, 0, 7, 20, 1 ; 16
    Object 32, 18, 31, BOX, 0, 0, OUTLINE | $1100, 8, 0, 26, 14 ; 17
    Object 19, -1, -1, LABEL, 0, 0, MenuOpen - Start, 0, 0, 26, 1 ; 18: <MenuItem::OPEN>
    Object 20, -1, -1, LABEL, 0, 0, MenuShowInfo - Start, 0, 1, 26, 1 ; 19: <MenuItem::SHOW_INFO>
    Object 21, -1, -1, LABEL, 0, 0, MenuSearch - Start, 0, 2, 26, 1 ; 20: <MenuItem::SEARCH>
    Object 22, -1, -1, LABEL, 0, ObjectState::DISABLED, MenuLine2 - Start, 0, 3, 26, 1 ; 21
    Object 23, -1, -1, LABEL, 0, 0, MenuDelete - Start, 0, 4, 26, 1 ; 22: <MenuItem::DELETE>
    Object 24, -1, -1, LABEL, 0, ObjectState::DISABLED, MenuLine3 - Start, 0, 5, 26, 1 ; 23
    Object 25, -1, -1, LABEL, 0, 0, MenuNewFolder - Start, 0, 6, 26, 1 ; 24: <MenuItem::NEW_FOLDER>
    Object 26, -1, -1, LABEL, 0, 0, MenuClose - Start, 0, 7, 26, 1 ; 25: <MenuItem::CLOSE>
    Object 27, -1, -1, LABEL, 0, 0, MenuCloseWindow - Start, 0, 8, 26, 1 ; 26: <MenuItem::CLOSE_WINDOW>
    Object 28, -1, -1, LABEL, 0, 0, MenuBottomToTop - Start, 0, 9, 26, 1 ; 27: <MenuItem::BOTTOM_TO_TOP>
    Object 29, -1, -1, LABEL, 0, 0, MenuSelectAll - Start, 0, 10, 26, 1 ; 28: <MenuItem::SELECT_ALL>
    Object 30, -1, -1, LABEL, 0, 0, MenuFileMask - Start, 0, 11, 26, 1 ; 29: <MenuItem::FILE_MASK>
    Object 31, -1, -1, LABEL, 0, ObjectState::DISABLED, MenuLine4 - Start, 0, 12, 26, 1 ; 30
    Object 17, -1, -1, LABEL, 0, 0, MenuFormat - Start, 0, 13, 26, 1 ; 31: <MenuItem::FORMAT>
    Object 45, 33, 44, BOX, 0, 0, OUTLINE | $1100, 14, 0, 25, 12 ; 32
    Object 34, -1, -1, LABEL, 0, 0, MenuIcons - Start, 0, 0, 25, 1 ; 33: <MenuItem::ICONS>
    Object 35, -1, -1, LABEL, 0, 0, MenuText - Start, 0, 1, 25, 1 ; 34: <MenuItem::TEXT>
    Object 36, -1, -1, LABEL, 0, ObjectState::DISABLED, MenuLine5 - Start, 0, 2, 25, 1 ; 35
    Object 37, -1, -1, LABEL, 0, 0, MenuByName - Start, 0, 3, 25, 1 ; 36: <MenuItem::BY_NAME>
    Object 38, -1, -1, LABEL, 0, 0, MenuByDate - Start, 0, 4, 25, 1 ; 37: <MenuItem::BY_DATE>
    Object 39, -1, -1, LABEL, 0, 0, MenuBySize - Start, 0, 5, 25, 1 ; 38: <MenuItem::BY_SIZE>
    Object 40, -1, -1, LABEL, 0, 0, MenuByKind - Start, 0, 6, 25, 1 ; 39: <MenuItem::BY_KIND>
    Object 41, -1, -1, LABEL, 0, 0, MenuUnsorted - Start, 0, 7, 25, 1 ; 40: <MenuItem::UNSORTED>
    Object 42, -1, -1, LABEL, 0, ObjectState::DISABLED, MenuLine6 - Start, 0, 8, 25, 1 ; 41
    Object 43, -1, -1, LABEL, 0, 0, MenuSizeToFit - Start, 0, 9, 25, 1 ; 42: <MenuItem::SIZE_TO_FIT>
    Object 44, -1, -1, LABEL, 0, 0, MenuColors - Start, 0, 11, 25, 1 ; 43: <MenuItem::COLORS>
    Object 32, -1, -1, LABEL, 0, ObjectState::DISABLED, MenuLine7 - Start, 0, 10, 25, 1 ; 44
    Object 7, 46, 59, BOX, 0, 0, OUTLINE | $1100, 20, 0, 29, 13 ; 45
    Object 47, -1, -1, LABEL, 0, 0, MenuInstallIcon - Start, 0, 0, 29, 1 ; 46: <MenuItem::INSTALL_ICON>
    Object 48, -1, -1, LABEL, 0, 0, MenuInstallProgram - Start, 0, 1, 29, 1 ; 47: <MenuItem::INSTALL_PROGRAM>
    Object 49, -1, -1, LABEL, 0, 0, MenuInstallDevices - Start, 0, 2, 29, 1 ; 48: <MenuItem::INSTALL_DEVICES>
    Object 50, -1, -1, LABEL, 0, 0, MenuRemoveIcon - Start, 0, 3, 29, 1 ; 49: <MenuItem::REMOVE_ICON>
    Object 51, -1, -1, LABEL, 0, ObjectState::DISABLED, MenuLine8 - Start, 0, 4, 29, 1 ; 50
    Object 52, -1, -1, LABEL, 0, 0, MenuPreferences - Start, 0, 5, 29, 1 ; 51: <MenuItem::PREFERENCES>
    Object 53, -1, -1, LABEL, 0, 0, MenuReadSettings - Start, 0, 6, 29, 1 ; 52: <MenuItem::READ_SETTINGS>
    Object 54, -1, -1, LABEL, 0, 0, MenuConfiguration - Start, 0, 7, 29, 1 ; 53: <MenuItem::CONFIGURATION>
    Object 55, -1, -1, LABEL, 0, ObjectState::DISABLED, MenuLine9 - Start, 0, 8, 29, 1 ; 54
    Object 56, -1, -1, LABEL, 0, 0, MenuSaveDesktop - Start, 0, 9, 29, 1 ; 55: <MenuItem::SAVE_DESKTOP>
    Object 57, -1, -1, LABEL, 0, 0, MenuPrintScreen - Start, 0, 10, 29, 1 ; 56: <MenuItem::PRINT_SCREEN>
    Object 58, -1, -1, LABEL, 0, ObjectState::DISABLED, MenuLine10 - Start, 0, 11, 29, 1 ; 57: <MenuItem::LINE>
    Object 59, -1, -1, LABEL, 0, 0, MenuBlitter - Start, 0, 12, 29, 1 ; 58: <MenuItem::BLITTER>
    Object 45, -1, -1, LABEL, LAST_ONE, 0, MenuCache - Start, 0, 12, 29, 1 ; 59: <MenuItem::CACHE>

;; <DesktopTree::FILE>.
FileTree:
    Object -1, 1, 16, BOX, 0, ObjectState::OUTLINED, 1 << 16 | $1100, 12, 6 << 8 | 2, 38, 15 ; 0
    Object 2, -1, -1, TEXT, 0, 0, FileTitleField - Start, 1, 1, 36, 1 ; 1: <FileDialog::TITLE>
    Object 3, -1, -1, FORM_TEXT, 0, 0, FilePathField - Start, 7, 3, 24, 1 ; 2: <FileDialog::PATH>
    Object 4, -1, -1, BOXED_LETTER, PRESSED_BUTTON, 0, 4 << 24 | OUTLINE | $1100, 3, 3, 3, 1 ; 3: <FileDialog::LEFT>
    Object 5, -1, -1, BOXED_LETTER, PRESSED_BUTTON, 0, 3 << 24 | OUTLINE | $1100, 32, 3, 3, 1 ; 4: <FileDialog::RIGHT>
    Object 6, -1, -1, FORM_TEXT, TYPED_IN, 0, FileNameField - Start, 7, 4, 18, 1 ; 5: <FileDialog::NAME>
    Object 7, -1, -1, FORM_TEXT, 0, 0, FileBytesField - Start, 7, 5, 22, 1 ; 6: <FileDialog::BYTES>
    Object 8, -1, -1, FORM_TEXT, 0, 0, FileDateField - Start, 7, 6, 15, 1 ; 7: <FileDialog::DATE>
    Object 9, -1, -1, FORM_TEXT, 0, 0, FileTimeField - Start, 7, 7, 14, 1 ; 8: <FileDialog::TIME>
    Object 10, -1, -1, FORM_TEXT, 0, 0, FileFoldersField - Start, 5, 8, 24, 1 ; 9: <FileDialog::FOLDERS>
    Object 11, -1, -1, FORM_TEXT, 0, 0, FileFilesField - Start, 7, 9, 22, 1 ; 10: <FileDialog::FILES>
    Object 12, -1, -1, BUTTON, CHOICE, 0, FileReadOnly - Start, 12, 11, 10, 2 << 8 | 1 ; 11: <FileDialog::READ_ONLY>
    Object 13, -1, -1, BUTTON, CHOICE, 0, FileReadWrite - Start, 24, 11, 11, 2 << 8 | 1 ; 12: <FileDialog::READ_WRITE>
    Object 14, -1, -1, LABEL, 0, 0, FileAttribute - Start, 1, 11, 10, 1 ; 13: <FileDialog::ATTRIBUTE>
    Object 15, -1, -1, BUTTON, DEFAULT_BUTTON, 0, FileOk - Start, 5, 13, 8, 1 ; 14: <FileDialog::OK>
    Object 16, -1, -1, BUTTON, EXIT_BUTTON, 0, FileSkip - Start, 15, 13, 8, 1 ; 15: <FileDialog::SKIP>
    Object 0, -1, -1, BUTTON, EXIT_BUTTON | LAST_ONE, 0, FileCancel - Start, 25, 13, 8, 1 ; 16: <FileDialog::CANCEL>

;; <DesktopTree::DISK>.
DiskTree:
    Object -1, 1, 9, BOX, 0, ObjectState::OUTLINED, 1 << 16 | $1100, 12, 6 << 8 | 2, 33, 13 ; 0
    Object 2, -1, -1, LABEL, 0, 0, DiskInformationLabel - Start, 9, 1, 16, 1 ; 1
    Object 3, -1, -1, FORM_TEXT, 0, 0, DiskDriveField - Start, 10, 3, 12, 1 ; 2: <DiskDialog::DRIVE>
    Object 4, -1, -1, FORM_TEXT, 0, 0, DiskLabelField - Start, 8, 4, 24, 1 ; 3: <DiskDialog::LABEL>
    Object 5, -1, -1, FORM_TEXT, 0, 0, DiskFoldersField - Start, 1, 5, 29, 1 ; 4: <DiskDialog::FOLDERS>
    Object 6, -1, -1, FORM_TEXT, 0, 0, DiskFilesField - Start, 2, 6, 28, 1 ; 5: <DiskDialog::FILES>
    Object 7, -1, -1, FORM_TEXT, 0, 0, DiskUsedField - Start, 8, 7, 22, 1 ; 6: <DiskDialog::USED>
    Object 8, -1, -1, FORM_TEXT, 0, 0, DiskFreeField - Start, 3, 8, 27, 1 ; 7: <DiskDialog::FREE>
    Object 9, -1, -1, BUTTON, DEFAULT_BUTTON, 0, DiskOk - Start, 7, 11, 8, 1 ; 8: <DiskDialog::OK>
    Object 0, -1, -1, BUTTON, EXIT_BUTTON | LAST_ONE, 0, DiskCancel - Start, 18, 11, 8, 1 ; 9: <DiskDialog::CANCEL>

;; <DesktopTree::ABOUT>.
AboutTree:
    Object -1, 1, 9, BOX, 0, ObjectState::OUTLINED, 3 << 16 | $1101, 12, 6 << 8 | 2, 36, 17 ; 0
    Object 2, -1, -1, LABEL, 0, 0, AboutGemGraphicEnvironmentManagerLabel - Start, 2, 1, 32, 1 ; 1
    Object 3, -1, -1, LABEL, 0, 0, AboutTosLabel - Start, 2 << 8 | 16, 3, 4 << 8 | 3, 1 << 8 | 1 ; 2
    Object 4, -1, -1, LABEL, 0, ObjectState::DISABLED, AboutLine - Start, 4 << 8 | 3, 4, 29, 1 ; 3
    Object 5, -1, -1, PICTURE, 0, 0, Emblem - Start, 16, 2 << 8 | 5, 4, 2 ; 4: <AboutDialog::EMBLEM>
    .if TOS_VERSION >= $206
    Object 6, -1, -1, LABEL, 0, 0, AboutCopyright19858687Label - Start, 1, 10, 34, 1 ; 5
    .else
    Object 6, -1, -1, LABEL, 0, 0, AboutCopyright19858687Label - Start, 4 << 8 | 2, 10, 31, 1 ; 5
    .endif
    Object 7, -1, -1, LABEL, 0, 0, AboutAtariCorporationLabel - Start, 4 << 8 | 9, 11, 17, 1 ; 6
    Object 8, -1, -1, LABEL, 0, 0, AboutDigitalResearchIncLabel - Start, 7, 12, 22, 1 ; 7
    Object 9, -1, -1, LABEL, 0, 0, AboutAllRightsReservedLabel - Start, 4 << 8 | 8, 13, 19, 1 ; 8
    Object 0, -1, -1, BUTTON, DEFAULT_BUTTON | LAST_ONE, 0, AboutOk - Start, 14, 15, 8, 1 ; 9: <AboutDialog::OK>

;; <DesktopTree::OPEN>.
OpenTree:
    Object -1, 1, 6, BOX, 0, ObjectState::OUTLINED, 1 << 16 | $1100, 0, 0, 40, 10 ; 0
    Object 2, -1, -1, FORM_TEXT, 0, 0, OpenNameField - Start, 7, 3, 18, 1 ; 1: <OpenDialog::NAME>
    Object 3, -1, -1, LABEL, 0, 0, OpenParametersLabel - Start, 1, 4, 11, 1 ; 2
    Object 4, -1, -1, FORM_TEXT, TYPED_IN, 0, OpenParametersField - Start, 1, 6, 38, 1 ; 3: <OpenDialog::PARAMETERS>
    Object 5, -1, -1, BUTTON, DEFAULT_BUTTON, 0, OpenOk - Start, 10, 8, 8, 1 ; 4: <OpenDialog::OK>
    Object 6, -1, -1, BUTTON, EXIT_BUTTON, 0, OpenCancel - Start, 22, 8, 8, 1 ; 5: <OpenDialog::CANCEL>
    Object 0, -1, -1, LABEL, LAST_ONE, 0, OpenApplicationLabel - Start, 12, 1, 16, 1 ; 6

;; <DesktopTree::ICON>.
IconTree:
    Object -1, 1, 16, BOX, 0, ObjectState::OUTLINED, 1 << 16 | $1100, 0, 0, 36, 17 ; 0
    Object 2, -1, -1, LABEL, 0, 0, DesktopIconInstallDesktopIconLabel - Start, 8, 1, 20, 1 ; 1
    Object 3, -1, -1, FORM_TEXT, TYPED_IN, 0, DesktopIconLetterField - Start, 2, 3, 20, 1 ; 2: <IconDialog::LETTER>
    Object 4, -1, -1, FORM_TEXT, TYPED_IN, 0, DesktopIconNameField - Start, 7, 4, 24, 1 ; 3: <IconDialog::NAME>
    Object 5, -1, -1, LABEL, 0, 0, DesktopIconIconTypeLabel - Start, 2, 6 << 8 | 5, 10, 1 ; 4
    Object 9, 6, 8, BOX, 0, 0, $1100, 4 << 8 | 2, 7, 31, 1 ; 5: <IconDialog::KINDS>
    Object 7, -1, -1, BUTTON, CHOICE, 0, DesktopIconDrive - Start, 0, 0, 10, 1 ; 6: <IconDialog::DRIVE>
    Object 8, -1, -1, BUTTON, CHOICE, 0, DesktopIconTrash - Start, 11, 0, 10, 1 ; 7: <IconDialog::TRASH>
    Object 5, -1, -1, BUTTON, CHOICE, 0, DesktopIconPrinter - Start, 22, 0, 9, 1 ; 8: <IconDialog::PRINTER>
    Object 11, 10, 10, BOX, 0, 0, $1100, 15, 9, 6, 4 ; 9: <IconDialog::SHAPE_BOX>
    Object 9, -1, -1, ICON, 0, 0, IconShape - Start, 1, 0, 4, 2 ; 10: <IconDialog::SHAPE>
    ; 11: <IconDialog::EARLIER>
    Object 12, -1, -1, BOXED_LETTER, PRESSED_BUTTON, 0, 1 << 24 | OUTLINE | $1100, 23, 9, 3, 1
    Object 13, -1, -1, LABEL, 0, 0, DesktopIconIconShapeLabel - Start, 2, 9, 11, 1 ; 12
    ; 13: <IconDialog::LATER>
    Object 14, -1, -1, BOXED_LETTER, PRESSED_BUTTON, 0, 2 << 24 | OUTLINE | $1100, 23, 10, 3, 1
    Object 15, -1, -1, BUTTON, DEFAULT_BUTTON, 0, DesktopIconInstall - Start, 4, 15, 8, 1 ; 14: <IconDialog::INSTALL>
    Object 16, -1, -1, BUTTON, EXIT_BUTTON, 0, DesktopIconSkip - Start, 14, 15, 8, 1 ; 15: <IconDialog::SKIP>
    ; 16: <IconDialog::CANCEL>
    Object 0, -1, -1, BUTTON, EXIT_BUTTON | LAST_ONE, 0, DesktopIconCancel - Start, 24, 15, 8, 1

;; <DesktopTree::PROGRAM>.
ProgramTree:
    Object -1, 1, 26, BOX, 0, ObjectState::OUTLINED, 1 << 16 | $1100, 12, 6 << 8 | 2, 38, 20 ; 0
    Object 2, -1, -1, LABEL, 0, 0, ProgramInstallApplicationLabel - Start, 4 << 8 | 9, 1, 19, 1 ; 1
    Object 3, -1, -1, FORM_TEXT, 0, 0, ProgramNameField - Start, 4, 3, 30, 1 ; 2: <ProgramDialog::NAME>
    ; 3: <ProgramDialog::PARAMETERS>
    Object 4, -1, -1, FORM_TEXT, TYPED_IN, 0, ProgramParametersField - Start, 11, 4, 22, 1
    Object 5, -1, -1, FORM_TEXT, TYPED_IN, 0, ProgramDocumentsField - Start, 7, 5, 18, 1 ; 4: <ProgramDialog::DOCUMENTS>
    Object 6, -1, -1, FORM_TEXT, TYPED_IN, 0, ProgramKeyField - Start, 7 << 8 | 9, 6, 15, 1 ; 5: <ProgramDialog::KEY>
    Object 9, 7, 8, LABEL, 0, 0, ProgramBootStatusLabel - Start, 3, 4 << 8 | 7, 32, 2 << 8 | 1 ; 6
    Object 8, -1, -1, BUTTON, CHOICE, 0, ProgramAuto - Start, 14, 0, 8, 2 << 8 | 1 ; 7: <ProgramDialog::AUTO>
    Object 6, -1, -1, BUTTON, CHOICE, 0, ProgramNormal - Start, 24, 0, 8, 2 << 8 | 1 ; 8: <ProgramDialog::NORMAL>
    Object 10, -1, -1, LABEL, 0, 0, ProgramApplicationTypeLabel - Start, 11, 9, 17, 1 ; 9
    Object 15, 11, 14, BOX, 0, 0, $1100, 4, 10, 30, 4 ; 10
    Object 12, -1, -1, BUTTON, CHOICE, 0, ProgramTos - Start, 4 << 8, 3 << 8, 6, 2 << 8 | 1 ; 11: <ProgramDialog::TOS>
    ; 12: <ProgramDialog::TOS_PARAMETERS>
    Object 13, -1, -1, BUTTON, CHOICE, 0, ProgramTosParameters - Start, 2 << 8 | 8, 3 << 8, 21, 2 << 8 | 1
    ; 13: <ProgramDialog::USES_GEM>
    Object 14, -1, -1, BUTTON, CHOICE, 0, ProgramGem - Start, 4 << 8, 2 << 8 | 2, 6, 2 << 8 | 1
    ; 14: <ProgramDialog::GEM_PARAMETERS>
    Object 10, -1, -1, BUTTON, CHOICE, 0, ProgramGemParameters - Start, 2 << 8 | 8, 2 << 8 | 2, 21, 2 << 8 | 1
    Object 18, 16, 17, BOX, 0, 0, $1100, 13, 14, 7 << 8 | 24, 4 << 8 | 1 ; 15
    ; 16: <ProgramDialog::OWN_FOLDER>
    Object 17, -1, -1, BUTTON, CHOICE, 0, ProgramOwnFolder - Start, 3 << 8, 1 << 8, 6 << 8 | 11, 1
    ; 17: <ProgramDialog::WINDOW_FOLDER>
    Object 15, -1, -1, BUTTON, CHOICE, 0, ProgramWindowFolder - Start, 3 << 8 | 13, 1 << 8, 5 << 8 | 10, 1
    Object 19, -1, -1, LABEL, 0, 0, ProgramDefaultDirLabel - Start, 1, 14, 12, 1 ; 18
    Object 22, 20, 21, BOX, 0, 0, $1100, 13, 16, 5 << 8 | 21, 6 << 8 | 1 ; 19
    ; 20: <ProgramDialog::FULL_PATH>
    Object 21, -1, -1, BUTTON, CHOICE, 0, ProgramFullPath - Start, 3 << 8, 1 << 8, 5 << 8 | 9, 1
    ; 21: <ProgramDialog::FILE_NAME>
    Object 19, -1, -1, BUTTON, CHOICE, 0, ProgramFileName - Start, 1 << 8 | 11, 1 << 8, 5 << 8 | 9, 1
    Object 23, -1, -1, LABEL, 0, 0, ProgramParameterLabel - Start, 3, 16, 10, 1 ; 22
    Object 24, -1, -1, BUTTON, DEFAULT_BUTTON, 0, ProgramInstall - Start, 2, 18, 8, 1 ; 23: <ProgramDialog::INSTALL>
    Object 25, -1, -1, BUTTON, EXIT_BUTTON, 0, ProgramRemove - Start, 12, 18, 7, 1 ; 24: <ProgramDialog::REMOVE>
    Object 26, -1, -1, BUTTON, EXIT_BUTTON, 0, ProgramSkip - Start, 21, 18, 7, 1 ; 25: <ProgramDialog::SKIP>
    ; 26: <ProgramDialog::CANCEL>
    Object 0, -1, -1, BUTTON, EXIT_BUTTON | LAST_ONE, 0, ProgramCancel - Start, 30, 18, 7, 1

;; <DesktopTree::NEW_FOLDER>.
NewFolderTree:
    Object -1, 1, 4, BOX, 0, ObjectState::OUTLINED, 1 << 16 | $1100, 0, 0, 27, 8 ; 0
    Object 2, -1, -1, FORM_TEXT, TYPED_IN, 0, NewFolderNameField - Start, 4, 3, 18, 1 ; 1: <FolderDialog::NAME>
    Object 3, -1, -1, BUTTON, DEFAULT_BUTTON, 0, NewFolderOk - Start, 4, 6, 8, 1 ; 2: <FolderDialog::OK>
    Object 4, -1, -1, LABEL, 0, 0, NewFolderLabel - Start, 9, 1, 10, 1 ; 3
    ; 4: <FolderDialog::CANCEL>
    Object 0, -1, -1, BUTTON, EXIT_BUTTON | LAST_ONE, 0, NewFolderCancel - Start, 15, 6, 8, 1

;; <DesktopTree::PREFERENCES>.
PreferencesTree:
    Object -1, 1, 22, BOX, 0, ObjectState::OUTLINED, 1 << 16 | $1100, 12, 6 << 8 | 2, 36, 19 ; 0
    Object 2, -1, -1, LABEL, 0, 0, PreferenceSetPreferencesLabel - Start, 11, 1, 15, 1 ; 1
    Object 3, -1, -1, LABEL, 0, 0, PreferenceConfirmationRequiredForLabel - Start, 5, 3, 27, 1 ; 2
    Object 6, 4, 5, LABEL, 0, 0, PreferenceFileDeletesLabel - Start, 5, 5, 28, 2 << 8 | 1 ; 3
    ; 4: <PreferencesDialog::ASK_TO_DELETE>
    Object 5, -1, -1, BUTTON, CHOICE, 0, PreferenceAskToDelete - Start, 7 << 8 | 13, 0, 6, 2 << 8 | 1
    ; 5: <PreferencesDialog::DELETE_UNASKED>
    Object 3, -1, -1, BUTTON, CHOICE, 0, PreferenceDeleteUnasked - Start, 7 << 8 | 21, 0, 6, 2 << 8 | 1
    Object 9, 7, 8, LABEL, 0, 0, PreferenceFileCopiesLabel - Start, 6, 7, 27, 2 << 8 | 1 ; 6
    ; 7: <PreferencesDialog::ASK_TO_COPY>
    Object 8, -1, -1, BUTTON, CHOICE, 0, PreferenceAskToCopy - Start, 7 << 8 | 12, 0, 6, 2 << 8 | 1
    ; 8: <PreferencesDialog::COPY_UNASKED>
    Object 6, -1, -1, BUTTON, CHOICE, 0, PreferenceCopyUnasked - Start, 7 << 8 | 20, 0, 6, 2 << 8 | 1
    Object 12, 10, 11, LABEL, 0, 0, PreferenceFileOverwritesLabel - Start, 2, 9, 31, 2 << 8 | 1 ; 9
    ; 10: <PreferencesDialog::ASK_TO_OVERWRITE>
    Object 11, -1, -1, BUTTON, CHOICE, 0, PreferenceAskToOverwrite - Start, 7 << 8 | 16, 0, 6, 2 << 8 | 1
    ; 11: <PreferencesDialog::OVERWRITE_UNASKED>
    Object 9, -1, -1, BUTTON, CHOICE, 0, PreferenceOverwriteUnasked - Start, 7 << 8 | 24, 0, 6, 2 << 8 | 1
    Object 13, -1, -1, LABEL, 0, 0, PreferenceSetScreenResolutionLabel - Start, 5 << 8 | 7, 11, 22, 1 ; 12
    ; 13: <PreferencesDialog::RESOLUTIONS>
    Object 20, 14, 19, BOX, 0, 0, $1100, 1 << 8 | 1, 1 << 8 | 12, 4 << 8 | 33, 2 << 8 | 4
    ; 14: <PreferencesDialog::LOW>
    Object 15, -1, -1, BUTTON, CHOICE, 0, PreferenceLow - Start, 1 << 8, 3 << 8, 6 << 8 | 9, 2 << 8 | 1
    Object 16, -1, -1, BUTTON, CHOICE, 0, PreferenceStMedium - Start, 7 << 8 | 10, 3 << 8, 5 << 8 | 10, 2 << 8 | 1 ; 15
    Object 17, -1, -1, BUTTON, CHOICE, 0, PreferenceStHigh - Start, 4 << 8 | 22, 3 << 8, 5 << 8 | 10, 2 << 8 | 1 ; 16
    ; 17
    Object 18, -1, -1, BUTTON, CHOICE, 0, PreferenceTtMedium - Start, 7 << 8 | 10, 3 << 8 | 2, 5 << 8 | 10, 2 << 8 | 1
    ; 18
    Object 19, -1, -1, BUTTON, CHOICE, 0, PreferenceTtHigh - Start, 4 << 8 | 22, 3 << 8 | 2, 5 << 8 | 10, 2 << 8 | 1
    Object 13, -1, -1, BUTTON, CHOICE, 0, PreferenceTtLow - Start, 1 << 8, 3 << 8 | 2, 6 << 8 | 9, 2 << 8 | 1 ; 19
    ; 20: <PreferencesDialog::TT_BOX>
    Object 21, -1, -1, BOX, 0, 0, $1100, 7 << 8 | 22, 7 << 8 | 16, 5 << 8 | 11, 1 << 8 | 1
    Object 22, -1, -1, BUTTON, DEFAULT_BUTTON, 0, PreferenceOk - Start, 8, 17, 8, 1 ; 21: <PreferencesDialog::OK>
    ; 22: <PreferencesDialog::CANCEL>
    Object 0, -1, -1, BUTTON, EXIT_BUTTON | LAST_ONE, 0, PreferenceCancel - Start, 19, 17, 8, 1

;; <DesktopTree::FORMAT>.
FormatTree:
    Object -1, 1, 24, BOX, 0, ObjectState::OUTLINED, 1 << 16 | $1100, 12, 6 << 8 | 2, 1 << 8 | 38, 3 << 8 | 21 ; 0
    Object 19, 2, 18, BOX, 0, 0, OUTLINE | $1100, 1, 3 << 8 | 1, 36, 4 << 8 | 13 ; 1
    Object 7, 3, 6, BOX, 0, 0, $1100, 11, 0, 20, 3 ; 2: <FormatDialog::COPY_CHOICES>
    Object 6, 4, 5, LABEL, 0, 0, FormatFromToLabel - Start, 3 << 8, 1, 15, 2 << 8 | 1 ; 3
    ; 4: <FormatDialog::FROM_A>
    Object 5, -1, -1, BOXED_LETTER, EXIT_CHOICE, 0, 'A' << 24 | OUTLINE | $1100, 5, 0, 3, 2 << 8 | 1
    ; 5: <FormatDialog::FROM_B>
    Object 3, -1, -1, BOXED_LETTER, EXIT_CHOICE, 0, 'B' << 24 | OUTLINE | $1100, 1 << 8 | 9, 0, 7 << 8 | 2, 2 << 8 | 1
    Object 2, -1, -1, BOXED_LETTER, 0, 0, 'B' << 24 | $1100, 4 << 8 | 15, 1, 3, 2 << 8 | 1 ; 6: <FormatDialog::TARGET>
    ; 7: <FormatDialog::COPY>
    Object 8, -1, -1, BUTTON, EXIT_CHOICE, 0, FormatCopy - Start, 3 << 8 | 1, 1 << 8 | 1, 8, 2 << 8 | 1
    Object 9, -1, -1, BOX, 0, 0, OUTLINE | $1100, 0, 2 << 8 | 3, 36, 3 << 8 ; 8
    ; 9: <FormatDialog::FORMAT_CHOICES>
    Object 18, 10, 17, BOX, 0, 0, $1100, 3 << 8 | 10, 7 << 8 | 3, 4 << 8 | 20, 5 << 8 | 9
    Object 13, 11, 12, LABEL, 0, 0, FormatDriveLabel - Start, 1, 6 << 8, 7 << 8 | 12, 2 << 8 | 1 ; 10
    ; 11: <FormatDialog::FORMAT_A>
    Object 12, -1, -1, BOXED_LETTER, CHOICE, 0, 'A' << 24 | OUTLINE | $1100, 7 << 8 | 5, 0, 3, 2 << 8 | 1
    ; 12: <FormatDialog::FORMAT_B>
    Object 10, -1, -1, BOXED_LETTER, CHOICE, 0, 'B' << 24 | OUTLINE | $1100, 10, 0, 7 << 8 | 2, 2 << 8 | 1
    ; 13: <FormatDialog::LABEL>
    Object 14, -1, -1, FORM_TEXT, TYPED_IN, 0, FormatLabelField - Start, 1, 6 << 8 | 2, 19, 1
    Object 15, -1, -1, BOX, 0, 0, $1100, 1, 6 << 8 | 4, 4 << 8 | 10, 5 << 8 | 3 ; 14
    ; 15: <FormatDialog::DOUBLE>
    Object 16, -1, -1, BUTTON, CHOICE, ObjectState::SELECTED, FormatDouble - Start, $0201, $0106, $070E, $0201
    ; 16: <FormatDialog::SINGLE>
    Object 17, -1, -1, BUTTON, CHOICE, 0, FormatSingle - Start, 2 << 8 | 1, 1 << 8 | 4, 7 << 8 | 14, 2 << 8 | 1
    ; 17: <FormatDialog::HIGH_DENSITY>
    Object 9, -1, -1, BUTTON, CHOICE, 0, FormatHighDensity - Start, 2 << 8 | 1, 1 << 8 | 8, 7 << 8 | 14, 2 << 8 | 1
    ; 18: <FormatDialog::FORMAT>
    Object 1, -1, -1, BUTTON, EXIT_CHOICE, 0, FormatFormat - Start, 3 << 8 | 1, 3 << 8 | 4, 1 << 8 | 8, 2 << 8 | 1
    Object 20, -1, -1, LABEL, 0, 0, FormatDriveALabel - Start, 6 << 8 | 2, 6 << 8 | 15, 8, 1 ; 19
    Object 21, -1, -1, BOX, 0, 0, OUTLINE | $1101, 5 << 8 | 11, 6 << 8 | 15, 24, 1 ; 20: <FormatDialog::PROGRESS_A>
    Object 22, -1, -1, LABEL, 0, 0, FormatDriveBLabel - Start, 6 << 8 | 2, 3 << 8 | 17, 8, 1 ; 21
    Object 23, -1, -1, BOX, 0, 0, OUTLINE | $1101, 5 << 8 | 11, 3 << 8 | 17, 24, 1 ; 22: <FormatDialog::PROGRESS_B>
    Object 24, -1, -1, BUTTON, EXIT_BUTTON, 0, FormatOk - Start, 7 << 8 | 8, 3 << 8 | 19, 8, 1 ; 23: <FormatDialog::OK>
    ; 24: <FormatDialog::CANCEL>
    Object 0, -1, -1, BUTTON, DEFAULT_BUTTON | LAST_ONE, 0, FormatCancel - Start, 6 << 8 | 20, 3 << 8 | 19, 8, 1

;; <DesktopTree::ICONS>.
IconsTree:
    Object -1, 1, 12, BOX, 0, ObjectState::OUTLINED, 2 << 16 | $1100, 12, 6 << 8 | 2, 65, 13 ; 0
    Object 2, -1, -1, ICON, 0, 0, IconDrive - Start, 2, 1, 9, 3 ; 1: <IconNumber::DRIVE>
    Object 3, -1, -1, ICON, 0, 0, IconFolder - Start, 13, 1, 9, 5 ; 2: <IconNumber::FOLDER>
    Object 4, -1, -1, ICON, 0, 0, IconTrash - Start, 24, 1, 9, 5 ; 3: <IconNumber::TRASH>
    Object 5, -1, -1, ICON, 0, 0, IconProgram - Start, 36, 1, 9, 5 ; 4: <IconNumber::PROGRAM>
    Object 6, -1, -1, ICON, 0, 0, IconFile - Start, 48, 1, 9, 5 ; 5: <IconNumber::FILE>
    Object 7, -1, -1, ICON, 0, 0, IconPrinter - Start, 3, 5, 9, 3 ; 6
    Object 8, -1, -1, ICON, 0, 0, IconLzprinter - Start, 14, 5, 9, 3 ; 7
    Object 9, -1, -1, ICON, 0, 0, IconCdRom - Start, 24, 5, 9, 3 ; 8
    Object 10, -1, -1, ICON, 0, 0, IconCartridge - Start, 34, 5, 9, 3 ; 9
    Object 11, -1, -1, ICON, 0, 0, IconFloppyDisk - Start, 45, 5, 9, 3 ; 10
    Object 12, -1, -1, ICON, 0, 0, IconNewProgram - Start, 3, 9, 9, 3 ; 11
    Object 0, -1, -1, ICON, LAST_ONE, 0, IconHardDisk - Start, 15, 9, 9, 3 ; 12

;; <DesktopTree::PRINT>.
PrintTree:
    Object -1, 1, 2, BOX, 0, ObjectState::OUTLINED, 2 << 16 | $1100, 0, 0, 28, 5 ; 0
    Object 2, -1, -1, FORM_TEXT, TYPED_IN, 0, PrintNameField - Start, 5, 3, 18, 1 ; 1: <PrintDialog::NAME>
    Object 0, -1, -1, LABEL, LAST_ONE, 0, PrintFileLabel - Start, 9, 1, 10, 1 ; 2

;; <DesktopTree::DESKTOP>.
DesktopTree:
    Object -1, 1, 48, BOX, 0, 0, $0141, 0, 0, 65, 21 ; 0
    Object 2, -1, -1, BOX, 0, 0, OUTLINE | $1100, 3, 1, 6, 1 ; 1
    Object 3, -1, -1, BOX, 0, 0, OUTLINE | $1100, 3, 3, 6, 1 ; 2
    Object 4, -1, -1, BOX, 0, 0, OUTLINE | $1100, 3, 5, 6, 1 ; 3
    Object 5, -1, -1, BOX, 0, 0, OUTLINE | $1100, 3, 7, 6, 1 ; 4
    Object 6, -1, -1, BOX, 0, 0, OUTLINE | $1100, 3, 9, 6, 1 ; 5
    Object 7, -1, -1, BOX, 0, 0, OUTLINE | $1100, 3, 11, 6, 1 ; 6
    Object 8, -1, -1, BOX, 0, 0, OUTLINE | $1100, 11, 1, 6, 1 ; 7
    Object 9, -1, -1, BOX, 0, 0, OUTLINE | $1100, 11, 3, 6, 1 ; 8
    Object 10, -1, -1, BOX, 0, 0, OUTLINE | $1100, 11, 5, 6, 1 ; 9
    Object 11, -1, -1, BOX, 0, 0, OUTLINE | $1100, 11, 7, 6, 1 ; 10
    Object 12, -1, -1, BOX, 0, 0, OUTLINE | $1100, 11, 9, 6, 1 ; 11
    Object 13, -1, -1, BOX, 0, 0, OUTLINE | $1100, 11, 11, 6, 1 ; 12
    Object 14, -1, -1, BOX, 0, 0, OUTLINE | $1100, 19, 1, 6, 1 ; 13
    Object 15, -1, -1, BOX, 0, 0, OUTLINE | $1100, 19, 3, 6, 1 ; 14
    Object 16, -1, -1, BOX, 0, 0, OUTLINE | $1100, 19, 5, 6, 1 ; 15
    Object 17, -1, -1, BOX, 0, 0, OUTLINE | $1100, 19, 7, 6, 1 ; 16
    Object 18, -1, -1, BOX, 0, 0, OUTLINE | $1100, 19, 9, 6, 1 ; 17
    Object 19, -1, -1, BOX, 0, 0, OUTLINE | $1100, 19, 11, 6, 1 ; 18
    Object 20, -1, -1, BOX, 0, 0, OUTLINE | $1100, 27, 1, 6, 1 ; 19
    Object 21, -1, -1, BOX, 0, 0, OUTLINE | $1100, 27, 3, 6, 1 ; 20
    Object 22, -1, -1, BOX, 0, 0, OUTLINE | $1100, 27, 5, 6, 1 ; 21
    Object 23, -1, -1, BOX, 0, 0, OUTLINE | $1100, 27, 7, 6, 1 ; 22
    Object 24, -1, -1, BOX, 0, 0, OUTLINE | $1100, 27, 9, 6, 1 ; 23
    Object 25, -1, -1, BOX, 0, 0, OUTLINE | $1100, 27, 11, 6, 1 ; 24
    Object 26, -1, -1, BOX, 0, 0, OUTLINE | $1100, 35, 1, 6, 1 ; 25
    Object 27, -1, -1, BOX, 0, 0, OUTLINE | $1100, 35, 3, 6, 1 ; 26
    Object 28, -1, -1, BOX, 0, 0, OUTLINE | $1100, 35, 5, 6, 1 ; 27
    Object 29, -1, -1, BOX, 0, 0, OUTLINE | $1100, 35, 7, 6, 1 ; 28
    Object 30, -1, -1, BOX, 0, 0, OUTLINE | $1100, 35, 9, 6, 1 ; 29
    Object 31, -1, -1, BOX, 0, 0, OUTLINE | $1100, 35, 11, 6, 1 ; 30
    Object 32, -1, -1, BOX, 0, 0, OUTLINE | $1100, 43, 1, 6, 1 ; 31
    Object 33, -1, -1, BOX, 0, 0, OUTLINE | $1100, 43, 3, 6, 1 ; 32
    Object 34, -1, -1, BOX, 0, 0, OUTLINE | $1100, 43, 5, 6, 1 ; 33
    Object 35, -1, -1, BOX, 0, 0, OUTLINE | $1100, 43, 7, 6, 1 ; 34
    Object 36, -1, -1, BOX, 0, 0, OUTLINE | $1100, 43, 9, 6, 1 ; 35
    Object 37, -1, -1, BOX, 0, 0, OUTLINE | $1100, 43, 11, 6, 1 ; 36
    Object 38, -1, -1, BOX, 0, 0, OUTLINE | $1100, 51, 1, 6, 1 ; 37
    Object 39, -1, -1, BOX, 0, 0, OUTLINE | $1100, 51, 3, 6, 1 ; 38
    Object 40, -1, -1, BOX, 0, 0, OUTLINE | $1100, 51, 5, 6, 1 ; 39
    Object 41, -1, -1, BOX, 0, 0, OUTLINE | $1100, 51, 7, 6, 1 ; 40
    Object 42, -1, -1, BOX, 0, 0, OUTLINE | $1100, 51, 9, 6, 1 ; 41
    Object 43, -1, -1, BOX, 0, 0, OUTLINE | $1100, 51, 11, 6, 1 ; 42
    Object 44, -1, -1, BOX, 0, 0, OUTLINE | $1100, 59, 1, 6, 1 ; 43
    Object 45, -1, -1, BOX, 0, 0, OUTLINE | $1100, 59, 3, 6, 1 ; 44
    Object 46, -1, -1, BOX, 0, 0, OUTLINE | $1100, 59, 5, 6, 1 ; 45
    Object 47, -1, -1, BOX, 0, 0, OUTLINE | $1100, 59, 7, 6, 1 ; 46
    Object 48, -1, -1, BOX, 0, 0, OUTLINE | $1100, 59, 9, 6, 1 ; 47
    Object 0, -1, -1, BOX, LAST_ONE, 0, OUTLINE | $1100, 59, 11, 6, 1 ; 48

;; <DesktopTree::COLORS>.
ColorsTree:
    Object -1, 1, 37, BOX, 0, ObjectState::OUTLINED, 2 << 16 | $1100, 0, 0, 36, 13 ; 0
    Object 2, -1, -1, TEXT, 0, 0, ColorsTextField - Start, 8, 1, 20, 1 ; 1
    Object 3, -1, -1, LABEL, 0, 0, ColorsSetLabel - Start, 2, 3, 4, 1 ; 2
    Object 6, 4, 5, BOX, 0, 0, $1100, 7, 3, 18, 1 ; 3
    ; 4: <ColorsDialog::DESKTOP>
    Object 5, -1, -1, BUTTON, EXIT_CHOICE, ObjectState::SELECTED, ColorsDesktop - Start, 0, 0, 8, 1
    Object 3, -1, -1, BUTTON, EXIT_CHOICE, 0, ColorsWindows - Start, 10, 0, 8, 1 ; 5: <ColorsDialog::WINDOWS>
    Object 7, -1, -1, LABEL, 0, 0, ColorsStyleLabel - Start, 5, 5, 8, 1 ; 6
    Object 8, -1, -1, LABEL, 0, 0, ColorsColorLabel - Start, 25, 5, 6, 1 ; 7
    Object 17, 9, 16, BOX, 0, 0, $1100, 2, 6, 13, 3 ; 8
    Object 10, -1, -1, BOX, PRESSED_BUTTON, 0, OUTLINE | $1100, 0, 0, 3, 1 ; 9: <ColorsDialog::PATTERNS>
    Object 11, -1, -1, BOX, PRESSED_BUTTON, 0, OUTLINE | $1111, 3, 0, 3, 1 ; 10
    Object 12, -1, -1, BOX, PRESSED_BUTTON, 0, OUTLINE | $1121, 6, 0, 3, 1 ; 11
    Object 13, -1, -1, BOX, PRESSED_BUTTON, 0, OUTLINE | $1131, 9, 0, 3, 1 ; 12
    Object 14, -1, -1, BOX, PRESSED_BUTTON, 0, OUTLINE | $1141, 0, 1, 3, 1 ; 13
    Object 15, -1, -1, BOX, PRESSED_BUTTON, 0, OUTLINE | $1151, 3, 1, 3, 1 ; 14
    Object 16, -1, -1, BOX, PRESSED_BUTTON, 0, OUTLINE | $1161, 6, 1, 3, 1 ; 15
    Object 8, -1, -1, BOX, PRESSED_BUTTON, 0, OUTLINE | $1171, 9, 1, 3, 1 ; 16: <ColorsDialog::LAST_PATTERN>
    Object 19, 18, 18, BOX, PRESSED_BUTTON, 0, OUTLINE | $1101, 16, 6, 4, 2 ; 17: <ColorsDialog::PREVIEW>
    Object 17, -1, -1, BOX, 0, 0, $1101, 0, 0, 4, 2 ; 18: <ColorsDialog::SAMPLE>
    Object 36, 20, 35, BOX, 0, 0, $1100, 22, 6, 13, 5 ; 19
    Object 21, -1, -1, BOX, PRESSED_BUTTON, 0, OUTLINE | $1170, 0, 0, 3, 1 ; 20: <ColorsDialog::COLORS>
    Object 22, -1, -1, BOX, PRESSED_BUTTON, 0, OUTLINE | $1171, 3, 0, 3, 1 ; 21
    Object 23, -1, -1, BOX, PRESSED_BUTTON, 0, OUTLINE | $1172, 6, 0, 3, 1 ; 22
    Object 24, -1, -1, BOX, PRESSED_BUTTON, 0, OUTLINE | $1173, 9, 0, 3, 1 ; 23
    Object 25, -1, -1, BOX, PRESSED_BUTTON, 0, OUTLINE | $1174, 0, 1, 3, 1 ; 24
    Object 26, -1, -1, BOX, PRESSED_BUTTON, 0, OUTLINE | $1175, 3, 1, 3, 1 ; 25
    Object 27, -1, -1, BOX, PRESSED_BUTTON, 0, OUTLINE | $1176, 6, 1, 6 << 8 | 2, 1 ; 26
    Object 28, -1, -1, BOX, PRESSED_BUTTON, 0, OUTLINE | $1177, 9, 1, 3, 1 ; 27
    Object 29, -1, -1, BOX, PRESSED_BUTTON, 0, OUTLINE | $1178, 0, 2, 3, 1 ; 28
    Object 30, -1, -1, BOX, PRESSED_BUTTON, 0, OUTLINE | $1179, 3, 2, 3, 1 ; 29
    Object 31, -1, -1, BOX, PRESSED_BUTTON, 0, OUTLINE | $117A, 6, 2, 3, 1 ; 30
    Object 32, -1, -1, BOX, PRESSED_BUTTON, 0, OUTLINE | $117B, 9, 2, 3, 1 ; 31
    Object 33, -1, -1, BOX, PRESSED_BUTTON, 0, OUTLINE | $117C, 0, 3, 3, 1 ; 32
    Object 34, -1, -1, BOX, PRESSED_BUTTON, 0, OUTLINE | $117D, 3, 3, 3, 1 ; 33
    Object 35, -1, -1, BOX, PRESSED_BUTTON, 0, OUTLINE | $117E, 6, 3, 3, 1 ; 34
    Object 19, -1, -1, BOX, PRESSED_BUTTON, 0, OUTLINE | $117F, 9, 3, 3, 1 ; 35: <ColorsDialog::LAST_COLOR>
    Object 37, -1, -1, BUTTON, DEFAULT_BUTTON, 0, ColorsOk - Start, 8, 11, 8, 1 ; 36: <ColorsDialog::OK>
    Object 0, -1, -1, BUTTON, EXIT_BUTTON | LAST_ONE, 0, ColorsCancel - Start, 20, 11, 8, 1 ; 37: <ColorsDialog::CANCEL>

;; <DesktopTree::FILE_MASK>.
FileMaskTree:
    Object -1, 1, 4, BOX, 0, ObjectState::OUTLINED, 2 << 16 | $1100, 0, 0, 29, 8 ; 0
    Object 2, -1, -1, LABEL, 0, 0, FileMaskSetFileMaskLabel - Start, 8, 1, 13, 1 ; 1
    Object 3, -1, -1, FORM_TEXT, TYPED_IN, 0, FileMaskPatternField - Start, 6, 3, 18, 1 ; 2: <MaskDialog::PATTERN>
    Object 4, -1, -1, BUTTON, DEFAULT_BUTTON, 0, FileMaskOk - Start, 5, 6, 8, 1 ; 3: <MaskDialog::OK>
    Object 0, -1, -1, BUTTON, EXIT_BUTTON | LAST_ONE, 0, FileMaskCancel - Start, 16, 6, 8, 1 ; 4: <MaskDialog::CANCEL>

;; <DesktopTree::COMMAND>.
CommandTree:
    Object -1, 1, 8, BOX, 0, ObjectState::OUTLINED, 2 << 16 | $1100, 0, 0, 39, 9 ; 0
    Object 2, -1, -1, LABEL, 0, 0, CommandOpenApplicationLabel - Start, 11, 1, 17, 1 ; 1
    Object 3, -1, -1, FORM_TEXT, TYPED_IN, 0, CommandCommandField - Start, 1, 3, 37, 1 ; 2: <CommandDialog::COMMAND>
    Object 6, 4, 5, BOX, 0, 0, $1100, 12, 5, 19, 1 ; 3
    Object 5, -1, -1, BUTTON, CHOICE, 0, CommandTos - Start, 10, 0, 8, 1 ; 4: <CommandDialog::TOS>
    Object 3, -1, -1, BUTTON, CHOICE, ObjectState::SELECTED, CommandGem - Start, 0, 0, 8, 1 ; <CommandDialog::USES_GEM>
    Object 7, -1, -1, LABEL, 0, 0, CommandTypeLabel - Start, 6, 5, 5, 1 ; 6
    Object 8, -1, -1, BUTTON, DEFAULT_BUTTON, 0, CommandOk - Start, 9, 7, 8, 1 ; 7: <CommandDialog::OK>
    Object 0, -1, -1, BUTTON, EXIT_BUTTON | LAST_ONE, 0, CommandCancel - Start, 20, 7, 8, 1 ; 8: <CommandDialog::CANCEL>

;; <DesktopTree::TEXT_LINE>.
TextLineTree:
    Object -1, 1, 1, BOX, 0, ObjectState::OUTLINED, 2 << 16 | $1100, 0, 0, 54, 4 ; 0
    Object 0, -1, -1, TEXT, LAST_ONE, 0, TextLineLineField - Start, 2, 1, 48, 1 ; 1: <TextLineDialog::LINE>

;; <DesktopTree::CONFLICT>.
ConflictTree:
    Object -1, 1, 6, BOX, 0, ObjectState::OUTLINED, 2 << 16 | $1100, 0, 0, 32, 9 ; 0
    Object 2, -1, -1, TEXT, 0, 0, ConflictTitleField - Start, 4, 1, 24, 1 ; 1: <ConflictDialog::TITLE>
    Object 3, -1, -1, FORM_TEXT, 0, 0, ConflictNameField - Start, 3, 3, 26, 1 ; 2: <ConflictDialog::NAME>
    Object 4, -1, -1, FORM_TEXT, TYPED_IN, 0, ConflictNewNameField - Start, 3, 4, 26, 1 ; 3: <ConflictDialog::NEW_NAME>
    Object 5, -1, -1, BUTTON, DEFAULT_BUTTON, 0, ConflictOk - Start, 2, 7, 8, 1 ; 4: <ConflictDialog::OK>
    Object 6, -1, -1, BUTTON, EXIT_BUTTON, 0, ConflictSkip - Start, 12, 7, 8, 1 ; 5: <ConflictDialog::SKIP>
    Object 0, -1, -1, BUTTON, EXIT_BUTTON | LAST_ONE, 0, ConflictQuit - Start, 22, 7, 8, 1 ; 6: <ConflictDialog::QUIT>

;; <DesktopTree::COPY>.
CopyTree:
    Object -1, 1, 13, BOX, 0, ObjectState::OUTLINED, 2 << 16 | $1100, 12, 6 << 8 | 2, 35, 15 ; 0
    Object 2, -1, -1, TEXT, 0, 0, CopyTitleField - Start, 1, 1, 33, 1 ; 1: <CopyDialog::TITLE>
    Object 3, -1, -1, FORM_TEXT, 0, 0, CopyFoldersField - Start, 5, 3, 26, 1 ; 2: <CopyDialog::FOLDERS>
    Object 4, -1, -1, FORM_TEXT, 0, 0, CopyFilesField - Start, 7, 4, 24, 1 ; 3: <CopyDialog::FILES>
    Object 5, -1, -1, FORM_TEXT, 0, 0, CopySourceField - Start, 10, 6, 15, 1 ; 4: <CopyDialog::SOURCE>
    Object 6, -1, -1, FORM_TEXT, 0, 0, CopyTargetField - Start, 5, 7, 20, 1 ; 5: <CopyDialog::TARGET>
    Object 9, 7, 8, BOX, 0, 0, $1100, 4, 8, 28, 2 ; 6: <CopyDialog::NAMES>
    Object 8, -1, -1, FORM_TEXT, 0, 0, CopyFileField - Start, 3, 1, 23, 1 ; 7: <CopyDialog::FILE>
    Object 6, -1, -1, FORM_TEXT, 0, 0, CopyFolderField - Start, 1, 0, 25, 1 ; 8: <CopyDialog::FOLDER>
    Object 13, 10, 12, BOX, 0, 0, $1100, 2, 11, 32, 1 ; 9: <CopyDialog::DATES>
    Object 11, -1, -1, LABEL, 0, 0, CopyPreserveTimeDateLabel - Start, 0, 0, 19, 1 ; 10
    ; 11: <CopyDialog::KEEP_DATES>
    Object 12, -1, -1, BUTTON, CHOICE, ObjectState::SELECTED, CopyKeepDates - Start, 20, 0, 5, 1
    Object 9, -1, -1, BUTTON, CHOICE, 0, CopyRenewDates - Start, 27, 0, 4, 1 ; 12: <CopyDialog::RENEW_DATES>
    Object 0, 14, 15, BOX, 0, 0, $1100, 7, 13, 21, 1 ; 13: <CopyDialog::BUTTONS>
    Object 15, -1, -1, BUTTON, DEFAULT_BUTTON, 0, CopyOk - Start, 1, 0, 8, 1 ; 14: <CopyDialog::OK>
    Object 13, -1, -1, BUTTON, EXIT_BUTTON | LAST_ONE, 0, CopyCancel - Start, 12, 0, 8, 1 ; 15: <CopyDialog::CANCEL>

;; <DesktopTree::WINDOW_ICON>.
WindowIconTree:
    Object -1, 1, 2, BOX, 0, ObjectState::OUTLINED, 2 << 16 | $1100, 0, 0, 5 << 8 | 37, 1 << 8 | 17 ; 0
    Object 2, -1, -1, LABEL, 0, 0, WindowIconInstallWindowIconsLabel - Start, 6 << 8 | 8, 1, 20, 1 ; 1
    Object 0, 3, 16, BOX, 0, 0, $1100, 1, 2, 7 << 8 | 35, 6 << 8 | 14 ; 2
    ; 3: <WindowIconDialog::NAME>
    Object 4, -1, -1, FORM_TEXT, TYPED_IN, 0, WindowIconNameField - Start, 6 << 8 | 1, 1 << 8 | 1, 18, 1
    Object 5, -1, -1, LABEL, 0, 0, WindowIconIconShapeLabel - Start, 5 << 8 | 1, 5 << 8 | 3, 11, 1 ; 4
    Object 7, 6, 6, BOX, 0, 0, $1100, 14, 4 << 8 | 3, 6 << 8 | 5, 3 << 8 | 4 ; 5: <WindowIconDialog::SHAPE_BOX>
    Object 5, -1, -1, ICON, 0, 0, IconShape2 - Start, 0, 0, 4 << 8 | 4, 1 << 8 | 4 ; 6: <WindowIconDialog::SHAPE>
    ; 7: <WindowIconDialog::EARLIER>
    Object 8, -1, -1, BOXED_LETTER, PRESSED_BUTTON, 0, 1 << 24 | OUTLINE | $1100, 22, 4 << 8 | 3, 3, 1
    ; 8: <WindowIconDialog::LATER>
    Object 9, -1, -1, BOXED_LETTER, PRESSED_BUTTON, 0, 2 << 24 | OUTLINE | $1100, 22, 5 << 8 | 4, 3, 1
    Object 12, 10, 11, BOX, 0, 0, $1100, 12, 9, 3 << 8 | 16, 4 << 8 | 2 ; 9
    ; 10: <WindowIconDialog::FOLDER>
    Object 11, -1, -1, BUTTON, CHOICE, 0, WindowIconFolder - Start, 4 << 8 | 1, 6 << 8, 7, 2 << 8 | 1
    ; 11: <WindowIconDialog::FILE>
    Object 9, -1, -1, BUTTON, CHOICE, 0, WindowIconFile - Start, 7 << 8 | 9, 6 << 8, 1 << 8 | 6, 2 << 8 | 1
    ; 12: <WindowIconDialog::SKIP>
    Object 13, -1, -1, BUTTON, EXIT_BUTTON, 0, WindowIconSkip - Start, 3 << 8 | 19, 13, 8, 1
    ; 13: <WindowIconDialog::REMOVE>
    Object 14, -1, -1, BUTTON, EXIT_BUTTON, 0, WindowIconRemove - Start, 1 << 8 | 10, 13, 8, 1
    ; 14: <WindowIconDialog::INSTALL>
    Object 15, -1, -1, BUTTON, DEFAULT_BUTTON, 0, WindowIconInstall - Start, 5 << 8, 13, 8, 1
    Object 16, -1, -1, LABEL, 0, 0, WindowIconFileTypeLabel - Start, 2, 7 << 8 | 9, 10, 1 ; 15
    ; 16: <WindowIconDialog::CANCEL>
    Object 2, -1, -1, BUTTON, EXIT_BUTTON | LAST_ONE, 0, WindowIconCancel - Start, 5 << 8 | 28, 13, 7, 1

;; <DesktopTree::HELP>.
HelpTree:
    Object -1, 1, 15, BOX, 0, ObjectState::OUTLINED, 2 << 16 | $1100, 0, 0, 39, 18 ; 0
    Object 2, -1, -1, LABEL, 0, 0, HelpMenuLabel - Start, 15, 1, 9, 1 ; 1
    Object 3, -1, -1, TEXT, 0, 0, HelpTextField - Start, 1, 3, 37, 1 ; 2
    Object 4, -1, -1, LABEL, 0, 0, HelpANewWindowLabel - Start, 21, 4, 13, 1 ; 3
    Object 5, -1, -1, TEXT, 0, 0, HelpTextField2 - Start, 1, 5, 35, 1 ; 4
    Object 6, -1, -1, LABEL, 0, 0, HelpDriveLabel - Start, 13, 6, 7, 1 ; 5
    Object 7, -1, -1, TEXT, 0, 0, HelpTextField3 - Start, 1, 7, 35, 1 ; 6
    Object 8, -1, -1, LABEL, 0, 0, HelpWindowLabel - Start, 13, 8, 6, 1 ; 7
    Object 9, -1, -1, TEXT, 0, 0, HelpTextField4 - Start, 1, 9, 34, 1 ; 8
    Object 10, -1, -1, TEXT, 0, 0, HelpTextField5 - Start, 1, 10, 29, 1 ; 9
    Object 11, -1, -1, TEXT, 0, 0, HelpTextField6 - Start, 1, 11, 27, 1 ; 10
    Object 12, -1, -1, TEXT, 0, 0, HelpTextField7 - Start, 1, 12, 36, 1 ; 11
    Object 13, -1, -1, TEXT, 0, 0, HelpTextField8 - Start, 1, 13, 36, 1 ; 12
    Object 14, -1, -1, TEXT, 0, 0, HelpTextField9 - Start, 1, 14, 36, 1 ; 13
    Object 15, -1, -1, BUTTON, DEFAULT_BUTTON, 0, HelpOk - Start, 10, 16, 8, 1 ; 14: <HelpDialog::OK>
    Object 0, -1, -1, BUTTON, EXIT_BUTTON | LAST_ONE, 0, HelpCancel - Start, 21, 16, 8, 1 ; 15: <HelpDialog::CANCEL>

;; <DesktopTree::MORE_HELP>.
MoreHelpTree:
    Object -1, 1, 11, BOX, 0, ObjectState::OUTLINED, 2 << 16 | $1100, 0, 0, 39, 15 ; 0
    Object 2, -1, -1, LABEL, 0, 0, MoreHelpHelpMenuLabel - Start, 15, 1, 9, 1 ; 1
    Object 3, -1, -1, TEXT, 0, 0, MoreHelpTextField - Start, 1, 3, 35, 1 ; 2
    Object 4, -1, -1, TEXT, 0, 0, MoreHelpTextField2 - Start, 1, 4, 33, 1 ; 3
    Object 5, -1, -1, LABEL, 0, 0, MoreHelpRenameFilesLabel - Start, 26, 5, 12, 1 ; 4
    Object 6, -1, -1, TEXT, 0, 0, MoreHelpTextField3 - Start, 1, 6, 35, 1 ; 5
    Object 7, -1, -1, LABEL, 0, 0, MoreHelpFilesLabel - Start, 20, 7, 6, 1 ; 6
    Object 8, -1, -1, TEXT, 0, 0, MoreHelpTextField4 - Start, 1, 8, 36, 1 ; 7
    Object 9, -1, -1, TEXT, 0, 0, MoreHelpTextField5 - Start, 1, 9, 31, 1 ; 8
    Object 10, -1, -1, TEXT, 0, 0, MoreHelpTextField6 - Start, 1, 10, 25, 1 ; 9
    Object 11, -1, -1, TEXT, 0, 0, MoreHelpTextField7 - Start, 1, 11, 34, 1 ; 10
    Object 0, -1, -1, BUTTON, DEFAULT_BUTTON | LAST_ONE, 0, MoreHelpOk - Start, 16, 13, 8, 1 ; 11

;; <DesktopTree::SEARCH>.
SearchTree:
    Object -1, 1, 4, BOX, 0, ObjectState::OUTLINED, 2 << 16 | $1100, 0, 0, 29, 7 ; 0
    Object 2, -1, -1, LABEL, 0, 0, SearchFileLabel - Start, 9, 1, 11, 1 ; 1
    Object 3, -1, -1, FORM_TEXT, TYPED_IN, 0, SearchNameField - Start, 6, 3, 18, 1 ; 2: <SearchDialog::NAME>
    Object 4, -1, -1, BUTTON, DEFAULT_BUTTON, 0, SearchOk - Start, 5, 5, 8, 1 ; 3: <SearchDialog::OK>
    Object 0, -1, -1, BUTTON, EXIT_BUTTON | LAST_ONE, 0, SearchCancel - Start, 16, 5, 8, 1 ; 4: <SearchDialog::CANCEL>

;; <DesktopTree::CONFIGURATION>.
ConfigurationTree:
    Object -1, 1, 28, BOX, 0, ObjectState::OUTLINED, 2 << 16 | $1100, 0, 0, 39, 6 << 8 | 21 ; 0
    ; 1
    Object 2, -1, -1, LABEL, 0, 0, ConfigurationDesktopLabel - Start, 7 << 8 | 8, 7 << 8, 1 << 8 | 21, 1 << 8 | 1
    Object 3, -1, -1, LABEL, 0, 0, ConfigurationSetDefaultDirectoryAsLabel - Start, 1, 2, 25, 1 ; 2
    Object 6, 4, 5, BOX, 0, 0, $1100, 9, 2 << 8 | 3, 25, 1 ; 3
    ; 4: <ConfigurationDialog::OWN_FOLDER>
    Object 5, -1, -1, BUTTON, CHOICE, 0, ConfigurationOwnFolder - Start, 0, 0, 12, 1
    ; 5: <ConfigurationDialog::WINDOW_FOLDER>
    Object 3, -1, -1, BUTTON, CHOICE, 0, ConfigurationWindowFolder - Start, 13, 0, 11, 1
    Object 7, -1, -1, LABEL, 0, 0, ConfigurationSetInputParameterLabel - Start, 7 << 8, 5 << 8 | 4, 20, 1 ; 6
    Object 10, 8, 9, BOX, 0, 0, $1100, 9, 7 << 8 | 5, 26, 1 ; 7
    ; 8: <ConfigurationDialog::FULL_PATH>
    Object 9, -1, -1, BUTTON, CHOICE, 0, ConfigurationFullPath - Start, 0, 0, 10, 1
    ; 9: <ConfigurationDialog::FILE_NAME>
    Object 7, -1, -1, BUTTON, CHOICE, 0, ConfigurationFileName - Start, 11, 0, 15, 1
    Object 11, -1, -1, LABEL, 0, 0, ConfigurationFunctionKeyAssignmentsLabel - Start, 1, 2 << 8 | 7, 25, 1 ; 10
    Object 16, 12, 15, BOX, 0, 0, OUTLINE | $1100, 1 << 8 | 1, 5 << 8 | 8, 6 << 8 | 32, 1 << 8 | 2 ; 11
    ; 12: <ConfigurationDialog::LEFT>
    Object 13, -1, -1, BOXED_LETTER, PRESSED_BUTTON, 0, 4 << 24 | OUTLINE | $1100, 3 << 8 | 5, 6 << 8, 4, 1
    ; 13: <ConfigurationDialog::PATH>
    Object 14, -1, -1, FORM_TEXT, 0, 0, ConfigurationPathField - Start, 7 << 8 | 9, 7 << 8, 17, 1
    ; 14: <ConfigurationDialog::RIGHT>
    Object 15, -1, -1, BOXED_LETTER, PRESSED_BUTTON, 0, 3 << 24 | OUTLINE | $1100, 4 << 8 | 27, 6 << 8, 4, 1
    Object 11, -1, -1, FORM_TEXT, 0, 0, ConfigurationKeyField - Start, 1, 7 << 8, 4, 1 ; 15: <ConfigurationDialog::KEY>
    ; 16: <ConfigurationDialog::EARLIER_KEY>
    Object 17, -1, -1, BOXED_LETTER, PRESSED_BUTTON, 0, 1 << 24 | OUTLINE | $1100, 7 << 8 | 33, 5 << 8 | 8, 4, 1
    ; 17: <ConfigurationDialog::LATER_KEY>
    Object 18, -1, -1, BOXED_LETTER, PRESSED_BUTTON, 0, 2 << 24 | OUTLINE | $1100, 7 << 8 | 33, 6 << 8 | 9, 4, 1
    Object 19, -1, -1, LABEL, 0, 0, ConfigurationDefineSingleKeystrokeLabel - Start, 1, 2 << 8 | 11, 24, 1 ; 18
    Object 26, 20, 25, BOX, 0, 0, OUTLINE | $1100, 1 << 8 | 1, 5 << 8 | 12, 6 << 8 | 36, 5 ; 19
    Object 21, -1, -1, LABEL, 0, 0, ConfigurationMenuItemLabel - Start, 7 << 8, 1 << 8, 10, 1 ; 20
    ; 21: <ConfigurationDialog::ITEM>
    Object 22, -1, -1, BOXED_TEXT, 0, 0, ConfigurationItemField - Start, 7 << 8, 4 << 8 | 1, 30, 1
    ; 22: <ConfigurationDialog::EARLIER_ITEM>
    Object 23, -1, -1, BOXED_LETTER, PRESSED_BUTTON, 0, 1 << 24 | OUTLINE | $1100, 32, 1, 4, 1
    ; 23: <ConfigurationDialog::LATER_ITEM>
    Object 24, -1, -1, BOXED_LETTER, PRESSED_BUTTON, 0, 2 << 24 | OUTLINE | $1100, 32, 2, 4, 1
    ; 24: <ConfigurationDialog::LETTER>
    Object 25, -1, -1, FORM_TEXT, TYPED_IN, 0, ConfigurationLetterField - Start, 1, 3, 7, 1
    ; 25: <ConfigurationDialog::CLEAR>
    Object 19, -1, -1, BUTTON, PRESSED_BUTTON, 0, ConfigurationClear - Start, 7 << 8 | 14, 3 << 8 | 3, 11, 1
    ; 26: <ConfigurationDialog::FREE_MEMORY>
    Object 27, -1, -1, FORM_TEXT, 0, 0, ConfigurationMemoryField - Start, 1, 18, 36, 1
    ; 27: <ConfigurationDialog::OK>
    Object 28, -1, -1, BUTTON, DEFAULT_BUTTON, 0, ConfigurationOk - Start, 7 << 8 | 10, 7 << 8 | 19, 8, 1
    ; 28: <ConfigurationDialog::CANCEL>
    Object 0, -1, -1, BUTTON, EXIT_BUTTON | LAST_ONE, 0, ConfigurationCancel - Start, 6 << 8 | 21, 7 << 8 | 19, 8, 1

; Where the dialogs are.
Trees:
    Long MenuTree - Start
    Long FileTree - Start
    Long DiskTree - Start
    Long AboutTree - Start
    Long OpenTree - Start
    Long IconTree - Start
    Long ProgramTree - Start
    Long NewFolderTree - Start
    Long PreferencesTree - Start
    Long FormatTree - Start
    Long IconsTree - Start
    Long PrintTree - Start
    Long DesktopTree - Start
    Long ColorsTree - Start
    Long FileMaskTree - Start
    Long CommandTree - Start
    Long TextLineTree - Start
    Long ConflictTree - Start
    Long CopyTree - Start
    Long WindowIconTree - Start
    Long HelpTree - Start
    Long MoreHelpTree - Start
    Long SearchTree - Start
    Long ConfigurationTree - Start
End:
.endscope

    ; What was behind it in memory, which nothing uses.
    .if TOS_VERSION >= $206
    .dbyt $1B, $40
    .else
    .dbyt $0000, $5B20
    .endif

;; The settings that the Desktop starts with when there is no file with them, in the same form. <ReadSettingLines> and
;; <WriteSettings> tell what the lines mean.
SettingsText:
    .byte "#a000000", RETURN, LINE_FEED
    .byte "#b000000", RETURN, LINE_FEED
    .byte "#c7770007000600070055200505552220770557075055507703111103", RETURN, LINE_FEED
    .byte "#d                                             ", RETURN, LINE_FEED
    .byte "#E 18 03 00 06 43", RETURN, LINE_FEED
    .byte "#W 00 00 00 07 4C 0C 00 @", RETURN, LINE_FEED
    .byte "#W 00 00 02 0B 4C 09 00 @", RETURN, LINE_FEED
    .byte "#W 00 00 0A 0F 34 09 00 @", RETURN, LINE_FEED
    .byte "#W 00 00 0E 01 34 09 00 @", RETURN, LINE_FEED
    .byte "#W 00 00 04 07 4C 0C 00 @", RETURN, LINE_FEED
    .byte "#W 00 00 0C 0B 4C 09 00 @", RETURN, LINE_FEED
    .byte "#W 00 00 08 0F 34 09 00 @", RETURN, LINE_FEED
    .byte "#W 00 00 06 01 34 09 00 @", RETURN, LINE_FEED
    .byte "#C 01 01 00 FF c CARTRIDGE@ @ ", RETURN, LINE_FEED
    .byte "#M 00 01 00 FF C HARD DISK@ @ ", RETURN, LINE_FEED
    .byte "#M 00 00 00 FF A FLOPPY DISK@ @ ", RETURN, LINE_FEED
    .byte "#M 01 00 00 FF B FLOPPY DISK@ @ ", RETURN, LINE_FEED
    .byte "#T 00 07 02 FF   TRASH@ @ ", RETURN, LINE_FEED
    .byte "#F FF 04   @ *.*@ ", RETURN, LINE_FEED
    .byte "#D FF 01   @ *.*@ ", RETURN, LINE_FEED
    .byte "#G 03 FF   *.APP@ @ ", RETURN, LINE_FEED
    .byte "#G 03 FF   *.PRG@ @ ", RETURN, LINE_FEED
    .byte "#Y 03 FF   *.GTP@ @ ", RETURN, LINE_FEED
    .byte "#P 03 FF   *.TTP@ @ ", RETURN, LINE_FEED
    .byte "#F 03 04   *.TOS@ @ ", RETURN, LINE_FEED

    ; <ReadSettingLines> stops at the 0. Nothing uses what was behind it in memory.
    .if TOS_VERSION >= $206
    .byte 1, 0
    .byte 9
    .res 4, $FF
    .else
    .byte 3, 0
    .byte 3, 0, 1, 0, 9
    .endif

;; The rest of the ROM, which nothing uses.
ResourcesEnd:
    .res ROM_END - 4 - ResourcesEnd, $FF

;; The checksums of the ROM's two chips up to here: a high byte of the one with the even addresses and one of the other,
;; and then a low byte of each. <Checksum> works them out from every second byte.
ChipChecksums:
    .if TOS_VERSION >= $206
    .byte $E0, $DD, $30, $7C
    .else
    .byte $E8, $42, $A8, $31
    .endif
