; retrocore: style=strict
;; TOS: THE DESKTOP'S RESOURCE
;;
;; The Desktop's menu, dialogs, icons and texts, in the same form as the AES's in Tos.AesDialogTrees.asm; the text that
;; stands for a missing DESKTOP.INF; and the ROM's end.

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
    .byte "  Open", 0
MenuShowInfo:
    .byte "  Show Info...", 0
MenuLine2:
    .byte "----------------", 0
MenuNewFolder:
    .byte "  New Folder...", 0
MenuClose:
    .byte "  Close", 0
MenuCloseWindow:
    .byte "  Close Window", 0
MenuLine3:
    .byte "----------------", 0
MenuFormat:
    .byte "  Format...", 0
MenuIcons:
    .byte "  Show as Icons", 0
MenuText:
    .byte "  Show as Text", 0
MenuLine4:
    .byte "----------------", 0
MenuByName:
    .byte "  Sort by Name", 0
MenuByDate:
    .byte "  Sort by Date", 0
MenuBySize:
    .byte "  Sort by Size", 0
MenuByKind:
    .byte "  Sort by Type", 0
MenuInstallDrive:
    .byte "  Install Disk Drive...", 0
MenuInstallProgram:
    .byte "  Install Application...", 0
MenuLine5:
    .byte "-------------------------", 0
MenuPreferences:
    .byte "  Set Preferences...", 0
MenuSaveDesktop:
    .byte "  Save Desktop", 0
MenuPrintScreen:
    .byte "  Print Screen", 0
MenuLine6:
    .byte "-------------------------", 0
MenuBlitter:
    .byte "  Blitter ", 0
FileTitle:
    .byte "T", 0
FileTitleTemplate:
    .byte 0
FileTitleLetters:
    .byte 0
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
FileAttributeLabel:
    .byte "Attribute:", 0
FileOk:
    .byte "OK", 0
FileCancel:
    .byte "Cancel", 0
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
DiskInformationLabel:
    .byte "DISK INFORMATION", 0
AboutGemGraphicEnvironmentManagerLabel:
    .byte "GEM, Graphic Environment Manager", 0
AboutTosLabel:
    .byte "TOS", 0
AboutLine:
    .byte "-----------------------------", 0
AboutCopyright19858687Label:
    .byte "Copyright ", $BD, " 1985,86,87,88,89", 0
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
DriveLetter:
    .byte "@", 0
DriveLetterTemplate:
    .byte "Drive identifier: _:", 0
DriveLetterLetters:
    .byte "a", 0
DriveName:
    .byte "@23456789012", 0
DriveNameTemplate:
    .byte "Icon label: ____________", 0
DriveNameLetters:
    .byte "X", 0
DriveInstall:
    .byte "Install", 0
DriveRemove:
    .byte "Remove", 0
DriveCancel:
    .byte "Cancel", 0
DriveInstallDiskDriveLabel:
    .byte "INSTALL DISK DRIVE", 0
ProgramInstallApplicationLabel:
    .byte "INSTALL APPLICATION", 0
ProgramName:
    .byte "@2345678901", 0
ProgramNameTemplate:
    .byte "Application name: ________.___", 0
ProgramNameLetters:
    .byte "f", 0
ProgramDocuments:
    .byte "@23", 0
ProgramDocumentsTemplate:
    .byte "Document type: ___", 0
ProgramDocumentsLetters:
    .byte "F", 0
ProgramBootStatusLabel:
    .byte "Boot Status:", 0
ProgramAuto:
    .byte "Auto", 0
ProgramNormal:
    .byte "Normal", 0
ProgramApplicationTypeLabel:
    .byte "Application type:", 0
ProgramGem:
    .byte "GEM", 0
ProgramTos:
    .byte "TOS", 0
ProgramParameters:
    .byte "TOS-takes parameters", 0
ProgramInstall:
    .byte "Install", 0
ProgramRemove:
    .byte "Remove", 0
ProgramCancel:
    .byte "Cancel", 0
CopyFolders:
    .byte "@2345", 0
CopyFoldersTemplate:
    .byte "Number of Folders: _____", 0
CopyFoldersLetters:
    .byte "9", 0
CopyFiles:
    .byte "@2345", 0
CopyFilesTemplate:
    .byte "Number of Files: _____", 0
CopyFilesLetters:
    .byte "9", 0
CopyFolder:
    .byte "@2345678901", 0
CopyFolderTemplate:
    .byte "Folder Name: ________.___", 0
CopyFolderLetters:
    .byte "f", 0
CopyFile:
    .byte "@2345678901", 0
CopyFileTemplate:
    .byte "File Name: ________.___", 0
CopyFileLetters:
    .byte "f", 0
CopyOk:
    .byte "  OK  ", 0
CopyCancel:
    .byte "Cancel", 0
CopyTitle:
    .byte "T", 0
CopyTitleTemplate:
    .byte 0
CopyTitleLetters:
    .byte 0
ConflictName:
    .byte "@2345678901", 0
ConflictNameTemplate:
    .byte "Current name: ________.___", 0
ConflictNameLetters:
    .byte "f", 0
ConflictNewName:
    .byte "@2345678901", 0
ConflictNewNameTemplate:
    .byte "Copy's name: ________.___", 0
ConflictNewNameLetters:
    .byte "f", 0
ConflictCopy:
    .byte "Copy", 0
ConflictQuit:
    .byte "Quit", 0
ConflictSkip:
    .byte "Skip", 0
ConflictText:
    .byte "NAME CONFLICT!", 0
ConflictTextTemplate:
    .byte 0
ConflictTextLetters:
    .byte 0
NewFolderName:
    .byte "@2345678901", 0
NewFolderNameTemplate:
    .byte "Name: ________.___", 0
NewFolderNameLetters:
    .byte "f", 0
NewFolderOk:
    .byte "OK", 0
NewFolderCancel:
    .byte "Cancel", 0
NewFolderLabel:
    .byte "NEW FOLDER", 0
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
    .byte "Low", 0
PreferenceMedium:
    .byte "Medium", 0
PreferenceHigh:
    .byte "High", 0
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
FormatSidedLabel:
    .byte "sided", 0
FormatSingle:
    .byte "SINGLE", 0
FormatDouble:
    .byte "DOUBLE", 0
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
    .byte "floppy disk ", 0
IconFolderName:
    .byte "folder      ", 0
IconTrashName:
    .byte "trash       ", 0
IconProgramName:
    .byte "prg         ", 0
IconFileName:
    .byte "text        ", 0
PrintName:
    .byte "@2345678901", 0
PrintNameTemplate:
    .byte "Name: ________.___", 0
PrintNameLetters:
    .byte "f", 0
PrintFileLabel:
    .byte "PRINT FILE", 0
WindowInfo:
    .byte " %L bytes used in %W items.", 0
More:
    .byte "-More-", 0
EndOfFile:
    .byte "-End of file-", 0
Cartridge:
    .byte "Cartridge", 0
Copies:
    .byte "COPY FILE(S)", 0
Deletes:
    .byte "DELETE FILE(S)", 0
FileInfo:
    .byte "FILE INFORMATION", 0
FolderInfo:
    .byte "FOLDER INFORMATION", 0
Moves:
    .byte "MOVE FILE(S)", 0
ReadError:
    .byte "-File read error-", 0
CannotOpen:
    .byte "Can't open ", 0
NoMemory:
    .byte "Not enough memory", 0
Document:
    .byte "[1][You can only print or show|this document.][Show|Print|Cancel]", 0
NoWindow:
    .byte "[1][The GEM Desktop has no more|windows.  Please close a |window that you are not|using.]"
    .byte "[  OK  ]", 0
OpensTrash:
    .byte "[1][You cannot open the trash|can icon into a window.][  OK  ]", 0
ErasesDisk:
    .byte "[3][Formatting will ERASE all|the data on the disk in|drive %S:. Click on OK|"
    .byte "if you want to proceed.][OK|Cancel]", 0
OnIcon:
    .byte "[1][You cannot place this|icon over another icon.][  OK  ]", 0
DiskToTrash:
    .byte "[1][You cannot drag a disk to the|trash can. To erase a disk,|select its icon, and choose|"
    .byte $22, "Format...", $22, " from the File|menu.][  OK  ]", 0
CopiesDisk:
    .byte "[3][Copying disk %S: to disk %S:|will ERASE all the data|on disk %S:. Click on OK|"
    .byte "if you want to proceed.][  OK  |Cancel]", 0
FileToDesktop:
    .byte "[1][You cannot drag applications,|files or folders onto the |Desktop.][  OK  ]", 0
TrashToWindow:
    .byte "[1][You cannot drag the trash|can icon into a window.][  OK  ]", 0
BadFolderName:
    .byte "[2][You cannot create a folder|with that name. Please retry|and supply a new name, or|"
    .byte "cancel the New Folder request.][ Retry |Cancel]", 0
DiskFull:
    .byte "[1][This disk does not have|enough room for this|operation.][  OK  ]", 0
TooDeep:
    .byte "[3][You cannot create or|access a folder this far|down the directory path.][  OK  ]", 0
ToCartridge:
    .byte "[1][You cannot copy files or|folders to or from a|cartridge.][  OK  ]", 0
BadCopy:
    .byte "[1][Invalid copy operation.][  OK  ]", 0
TrashInfo:
    .byte "[1][The trash can is used to|permanently delete files|or folders.][  OK  ]", 0
OutOfMemory:
    .byte "[3][The system is out of memory!][  OK  ]", 0
DiskError:
    .byte "[3][An error has occurred during|format or copy. Target disk|may be write protected|"
    .byte "or unusable.][ Retry |Abort]", 0
DiskSpace:
    .byte "[1][This disk has %L bytes|available to user.][  OK  ]", 0
OtherDiskKind:
    .byte "[3][The destination disk is|not the same type as the|source disk. Please insert|another disk.]"
    .byte "[ Retry |Abort]", 0
SaveDesktop:
    .byte "[1][ |Save Desktop?][  OK  |Cancel]", 0
PrintScreen:
    .byte "[1][ |Print Screen Display?][  OK  |Cancel]", 0
FloppyOnly:
    .byte "[3][Only floppy disks are|allowed for this operation.][  OK  ]", 0
Abort:
    .byte "[1][Abort this operation?][ Yes |No]", 0
NoMoreIcons:
    .byte "[1][Sorry, the desktop cannot|install any more icons.][  OK  ]", 0
NoMorePrograms:
    .byte "[1][Sorry, the desktop cannot|install any more applications.][  OK  ]", 0
    .byte 0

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
    .byte %00011111, %11111111, %11111111, %10000000
    .byte %00011111, %11111111, %11111111, %10000000
    .byte %00011111, %11111111, %11111111, %11100000
    .byte %00011111, %11111111, %11111111, %11100000
    .byte %00011111, %11111111, %11111111, %11111000
    .byte %00011111, %11111111, %11111111, %11111000
    .byte %00011111, %11111111, %11111111, %11111000
    .byte %00011111, %11111111, %11111111, %11111000
    .byte %00011111, %11111111, %11111111, %11111000
    .byte %00011111, %11111111, %11111111, %11111000
    .byte %00011111, %11111111, %11111111, %11111000
    .byte %00011111, %11111111, %11111111, %11111000
    .byte %00011111, %11111111, %11111111, %11111000
    .byte %00011111, %11111111, %11111111, %11111000
    .byte %00011111, %11111111, %11111111, %11111000
    .byte %00011111, %11111111, %11111111, %11111000
    .byte %00011111, %11111111, %11111111, %11111000
    .byte %00011111, %11111111, %11111111, %11111000
    .byte %00011111, %11111111, %11111111, %11111000
    .byte %00011111, %11111111, %11111111, %11111000
    .byte %00011111, %11111111, %11111111, %11111000
    .byte %00011111, %11111111, %11111111, %11111000
    .byte %00011111, %11111111, %11111111, %11111000
    .byte %00011111, %11111111, %11111111, %11111000
    .byte %00011111, %11111111, %11111111, %11111000
    .byte %00011111, %11111111, %11111111, %11111000
    .byte %00011111, %11111111, %11111111, %11111000
    .byte %00000111, %11111111, %11111111, %11111000
    .byte %00000111, %11111111, %11111111, %11111000
    .byte %00000001, %11111111, %11111111, %11111000
    .byte %00000001, %11111111, %11111111, %11111000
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

; Where the free texts are.
TextPlaces:
    Long WindowInfo - Start
    Long More - Start
    Long EndOfFile - Start
    Long Cartridge - Start
    Long Copies - Start
    Long Deletes - Start
    Long FileInfo - Start
    Long FolderInfo - Start
    Long Moves - Start
    Long ReadError - Start
    Long CannotOpen - Start
    Long NoMemory - Start
    Long Document - Start
    Long NoWindow - Start
    Long OpensTrash - Start
    Long ErasesDisk - Start
    Long OnIcon - Start
    Long DiskToTrash - Start
    Long CopiesDisk - Start
    Long FileToDesktop - Start
    Long TrashToWindow - Start
    Long BadFolderName - Start
    Long DiskFull - Start
    Long TooDeep - Start
    Long ToCartridge - Start
    Long BadCopy - Start
    Long TrashInfo - Start
    Long OutOfMemory - Start
    Long DiskError - Start
    Long DiskSpace - Start
    Long OtherDiskKind - Start
    Long SaveDesktop - Start
    Long PrintScreen - Start
    Long FloppyOnly - Start
    Long Abort - Start
    Long NoMoreIcons - Start
    Long NoMorePrograms - Start

; What the pictures are.
Pictures:
Emblem:
    Picture EmblemPicture - Start, 4, 32, 0, 0, $2

; The icons.
Icons:
IconDrive:
    Long IconDriveMask - Start
    Long IconDrivePicture - Start
    Long IconDriveName - Start
    .dbyt $1000, 13, 13 ; the colors, and the place of a letter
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

; The texts with fonts and colors.
EditedTexts:
FileTitleField:
    Edited FileTitle, FileTitleTemplate, FileTitleLetters, 3, 6, 2, $1180, -1 & $FFFF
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
DriveLetterField:
    Edited DriveLetter, DriveLetterTemplate, DriveLetterLetters, 3, 6, 0, $1180, -1 & $FFFF
DriveNameField:
    Edited DriveName, DriveNameTemplate, DriveNameLetters, 3, 6, 0, $1180, -1 & $FFFF
ProgramNameField:
    Edited ProgramName, ProgramNameTemplate, ProgramNameLetters, 3, 6, 0, $1180, -1 & $FFFF
ProgramDocumentsField:
    Edited ProgramDocuments, ProgramDocumentsTemplate, ProgramDocumentsLetters, 3, 6, 0, $1180, -1 & $FFFF
CopyFoldersField:
    Edited CopyFolders, CopyFoldersTemplate, CopyFoldersLetters, 3, 6, 1, $1180, -1 & $FFFF
CopyFilesField:
    Edited CopyFiles, CopyFilesTemplate, CopyFilesLetters, 3, 6, 1, $1180, -1 & $FFFF
CopyFolderField:
    Edited CopyFolder, CopyFolderTemplate, CopyFolderLetters, 3, 6, 0, $1180, -1 & $FFFF
CopyFileField:
    Edited CopyFile, CopyFileTemplate, CopyFileLetters, 3, 6, 0, $1180, -1 & $FFFF
CopyTitleField:
    Edited CopyTitle, CopyTitleTemplate, CopyTitleLetters, 3, 6, 2, $1180, -1 & $FFFF
ConflictNameField:
    Edited ConflictName, ConflictNameTemplate, ConflictNameLetters, 3, 6, 0, $1180, -1 & $FFFF
ConflictNewNameField:
    Edited ConflictNewName, ConflictNewNameTemplate, ConflictNewNameLetters, 3, 6, 0, $1180, -1 & $FFFF
ConflictTextField:
    Edited ConflictText, ConflictTextTemplate, ConflictTextLetters, 3, 6, 0, $1180, -1 & $FFFF
NewFolderNameField:
    Edited NewFolderName, NewFolderNameTemplate, NewFolderNameLetters, 3, 6, 0, $1180, -1 & $FFFF
FormatLabelField:
    Edited FormatLabel, FormatLabelTemplate, FormatLabelLetters, 3, 6, 0, $1180, -1 & $FFFF
PrintNameField:
    Edited PrintName, PrintNameTemplate, PrintNameLetters, 3, 6, 0, $1180, -1 & $FFFF

; The dialogs.
Objects:
;; <DesktopDialog::MENU>.
MenuTree:
    Object -1, 1, 7, FRAME, 0, 0, 0, 0, 0, 80, 25 ; 0
    Object 7, 2, 2, BOX, 0, 0, $1100, 0, 0, 80, 2 << 8 | 1 ; 1
    Object 1, 3, 6, FRAME, 0, 0, 0, 2, 0, 27, 3 << 8 | 1 ; 2
    Object 4, -1, -1, TITLE, 0, 0, MenuDesk - Start, 0, 0, 6, 3 << 8 | 1 ; 3: <MenuItem::DESK>
    Object 5, -1, -1, TITLE, 0, 0, MenuFile - Start, 6, 0, 6, 3 << 8 | 1 ; 4: <MenuItem::FILE>
    Object 6, -1, -1, TITLE, 0, 0, MenuView - Start, 12, 0, 6, 3 << 8 | 1 ; 5: <MenuItem::VIEW>
    Object 2, -1, -1, TITLE, 0, 0, MenuOptions - Start, 18, 0, 9, 3 << 8 | 1 ; 6: <MenuItem::OPTIONS>
    Object 0, 8, 34, FRAME, 0, 0, 0, 0, 3 << 8 | 1, 80, 24 ; 7
    Object 17, 9, 16, BOX, 0, 0, OUTLINE | $1100, 2, 0, 20, 8 ; 8
    Object 10, -1, -1, LABEL, 0, 0, MenuDesktopInfo - Start, 0, 0, 20, 1 ; 9: <MenuItem::DESKTOP_INFO>
    Object 11, -1, -1, LABEL, 0, ObjectState::DISABLED, MenuLine - Start, 0, 1, 20, 1 ; 10
    Object 12, -1, -1, LABEL, 0, 0, MenuAccessory1 - Start, 0, 2, 20, 1 ; 11
    Object 13, -1, -1, LABEL, 0, 0, MenuAccessory2 - Start, 0, 3, 20, 1 ; 12
    Object 14, -1, -1, LABEL, 0, 0, MenuAccessory3 - Start, 0, 4, 20, 1 ; 13
    Object 15, -1, -1, LABEL, 0, 0, MenuAccessory4 - Start, 0, 5, 20, 1 ; 14
    Object 16, -1, -1, LABEL, 0, 0, MenuAccessory5 - Start, 0, 6, 20, 1 ; 15
    Object 8, -1, -1, LABEL, 0, 0, MenuAccessory6 - Start, 0, 7, 20, 1 ; 16
    Object 26, 18, 25, BOX, 0, 0, OUTLINE | $1100, 8, 0, 16, 8 ; 17
    Object 19, -1, -1, LABEL, 0, 0, MenuOpen - Start, 0, 0, 16, 1 ; 18: <MenuItem::OPEN>
    Object 20, -1, -1, LABEL, 0, 0, MenuShowInfo - Start, 0, 1, 16, 1 ; 19: <MenuItem::SHOW_INFO>
    Object 21, -1, -1, LABEL, 0, ObjectState::DISABLED, MenuLine2 - Start, 0, 2, 16, 1 ; 20
    Object 22, -1, -1, LABEL, 0, 0, MenuNewFolder - Start, 0, 3, 16, 1 ; 21: <MenuItem::NEW_FOLDER>
    Object 23, -1, -1, LABEL, 0, 0, MenuClose - Start, 0, 4, 16, 1 ; 22: <MenuItem::CLOSE>
    Object 24, -1, -1, LABEL, 0, 0, MenuCloseWindow - Start, 0, 5, 16, 1 ; 23: <MenuItem::CLOSE_WINDOW>
    Object 25, -1, -1, LABEL, 0, ObjectState::DISABLED, MenuLine3 - Start, 0, 6, 16, 1 ; 24
    Object 17, -1, -1, LABEL, 0, 0, MenuFormat - Start, 0, 7, 16, 1 ; 25: <MenuItem::FORMAT>
    Object 34, 27, 33, BOX, 0, 0, OUTLINE | $1100, 14, 0, 16, 7 ; 26
    Object 28, -1, -1, LABEL, 0, 0, MenuIcons - Start, 0, 0, 16, 1 ; 27: <MenuItem::ICONS>
    Object 29, -1, -1, LABEL, 0, 0, MenuText - Start, 0, 1, 16, 1 ; 28: <MenuItem::TEXT>
    Object 30, -1, -1, LABEL, 0, ObjectState::DISABLED, MenuLine4 - Start, 0, 2, 16, 1 ; 29
    Object 31, -1, -1, LABEL, 0, 0, MenuByName - Start, 0, 3, 16, 1 ; 30: <MenuItem::BY_NAME>
    Object 32, -1, -1, LABEL, 0, 0, MenuByDate - Start, 0, 4, 16, 1 ; 31: <MenuItem::BY_DATE>
    Object 33, -1, -1, LABEL, 0, 0, MenuBySize - Start, 0, 5, 16, 1 ; 32: <MenuItem::BY_SIZE>
    Object 26, -1, -1, LABEL, 0, 0, MenuByKind - Start, 0, 6, 16, 1 ; 33: <MenuItem::BY_KIND>
    Object 7, 35, 42, BOX, 0, 0, OUTLINE | $1100, 20, 0, 25, 8 ; 34: <MenuItem::OPTIONS_MENU>
    Object 36, -1, -1, LABEL, 0, 0, MenuInstallDrive - Start, 0, 0, 25, 1 ; 35: <MenuItem::INSTALL_DRIVE>
    Object 37, -1, -1, LABEL, 0, 0, MenuInstallProgram - Start, 0, 1, 25, 1 ; 36: <MenuItem::INSTALL_PROGRAM>
    Object 38, -1, -1, LABEL, 0, ObjectState::DISABLED, MenuLine5 - Start, 0, 2, 25, 1 ; 37
    Object 39, -1, -1, LABEL, 0, 0, MenuPreferences - Start, 0, 3, 25, 1 ; 38: <MenuItem::PREFERENCES>
    Object 40, -1, -1, LABEL, 0, 0, MenuSaveDesktop - Start, 0, 4, 25, 1 ; 39: <MenuItem::SAVE_DESKTOP>
    Object 41, -1, -1, LABEL, 0, 0, MenuPrintScreen - Start, 0, 5, 25, 1 ; 40: <MenuItem::PRINT_SCREEN>
    Object 42, -1, -1, LABEL, 0, ObjectState::DISABLED, MenuLine6 - Start, 0, 6, 25, 1 ; 41: <MenuItem::LINE>
    Object 34, -1, -1, LABEL, LAST_ONE, 0, MenuBlitter - Start, 0, 7, 25, 1 ; 42: <MenuItem::BLITTER>

;; <DesktopDialog::FILE>.
FileTree:
    Object -1, 1, 12, BOX, 0, ObjectState::OUTLINED, 1 << 16 | $1100, 12, 6 << 8 | 2, 36, 15 ; 0
    Object 2, -1, -1, TEXT, 0, 0, FileTitleField - Start, 0, 1, 36, 1 ; 1: <FileDialog::TITLE>
    Object 3, -1, -1, FORM_TEXT, TYPED_IN, 0, FileNameField - Start, 7, 3, 18, 1 ; 2: <FileDialog::NAME>
    Object 4, -1, -1, FORM_TEXT, 0, 0, FileBytesField - Start, 7, 4, 22, 1 ; 3: <FileDialog::BYTES>
    Object 5, -1, -1, FORM_TEXT, 0, 0, FileDateField - Start, 7, 5, 15, 1 ; 4: <FileDialog::DATE>
    Object 6, -1, -1, FORM_TEXT, 0, 0, FileTimeField - Start, 7, 6, 14, 1 ; 5: <FileDialog::TIME>
    Object 7, -1, -1, FORM_TEXT, 0, 0, FileFoldersField - Start, 5, 4 << 8 | 7, 24, 1 ; 6: <FileDialog::FOLDERS>
    Object 8, -1, -1, FORM_TEXT, 0, 0, FileFilesField - Start, 7, 4 << 8 | 8, 22, 1 ; 7: <FileDialog::FILES>
    Object 9, -1, -1, BUTTON, CHOICE, 0, FileReadOnly - Start, 12, 10, 10, 2 << 8 | 1 ; 8: <FileDialog::READ_ONLY>
    Object 10, -1, -1, BUTTON, CHOICE, 0, FileReadWrite - Start, 23, 10, 11, 2 << 8 | 1 ; 9: <FileDialog::READ_WRITE>
    Object 11, -1, -1, LABEL, 0, 0, FileAttributeLabel - Start, 1, 1 << 8 | 10, 10, 1 ; 10
    Object 12, -1, -1, BUTTON, DEFAULT_BUTTON, 0, FileOk - Start, 9, 13, 8, 1 ; 11: <FileDialog::OK>
    Object 0, -1, -1, BUTTON, EXIT_BUTTON | LAST_ONE, 0, FileCancel - Start, 20, 13, 8, 1 ; 12: <FileDialog::CANCEL>

;; <DesktopDialog::DISK>.
DiskTree:
    Object -1, 1, 8, BOX, 0, ObjectState::OUTLINED, 1 << 16 | $1100, 12, 6 << 8 | 2, 33, 13 ; 0
    Object 2, -1, -1, FORM_TEXT, 0, 0, DiskDriveField - Start, 10, 3, 12, 1 ; 1: <DiskDialog::DRIVE>
    Object 3, -1, -1, FORM_TEXT, 0, 0, DiskLabelField - Start, 8, 4, 24, 1 ; 2: <DiskDialog::LABEL>
    Object 4, -1, -1, FORM_TEXT, 0, 0, DiskFoldersField - Start, 1, 5, 29, 1 ; 3: <DiskDialog::FOLDERS>
    Object 5, -1, -1, FORM_TEXT, 0, 0, DiskFilesField - Start, 2, 6, 28, 1 ; 4: <DiskDialog::FILES>
    Object 6, -1, -1, FORM_TEXT, 0, 0, DiskUsedField - Start, 8, 7, 22, 1 ; 5: <DiskDialog::USED>
    Object 7, -1, -1, FORM_TEXT, 0, 0, DiskFreeField - Start, 3, 8, 27, 1 ; 6: <DiskDialog::FREE>
    Object 8, -1, -1, BUTTON, DEFAULT_BUTTON, 0, DiskOk - Start, 4 << 8 | 12, 11, 8, 1 ; 7: <DiskDialog::OK>
    Object 0, -1, -1, LABEL, LAST_ONE, 0, DiskInformationLabel - Start, 4 << 8 | 8, 1, 16, 1 ; 8

;; <DesktopDialog::ABOUT>.
AboutTree:
    Object -1, 1, 9, BOX, 0, ObjectState::OUTLINED, 3 << 16 | $1101, 12, 6 << 8 | 2, 36, 17 ; 0
    Object 2, -1, -1, LABEL, 0, 0, AboutGemGraphicEnvironmentManagerLabel - Start, 2, 1, 32, 1 ; 1
    Object 3, -1, -1, LABEL, 0, 0, AboutTosLabel - Start, 4 << 8 | 16, 3, 3, 1 ; 2
    Object 4, -1, -1, LABEL, 0, ObjectState::DISABLED, AboutLine - Start, 4 << 8 | 3, 4, 29, 1 ; 3
    Object 5, -1, -1, PICTURE, 0, 0, Emblem - Start, 16, 2 << 8 | 5, 4, 2 ; 4: <AboutDialog::EMBLEM>
    Object 6, -1, -1, LABEL, 0, 0, AboutCopyright19858687Label - Start, 4, 8 << 8 | 9, 28, 1 ; 5
    Object 7, -1, -1, LABEL, 0, 0, AboutAtariCorporationLabel - Start, 4 << 8 | 9, 8 << 8 | 10, 17, 1 ; 6
    Object 8, -1, -1, LABEL, 0, 0, AboutDigitalResearchIncLabel - Start, 7, 8 << 8 | 11, 22, 1 ; 7
    Object 9, -1, -1, LABEL, 0, 0, AboutAllRightsReservedLabel - Start, 4 << 8 | 8, 8 << 8 | 12, 19, 1 ; 8
    Object 0, -1, -1, BUTTON, DEFAULT_BUTTON | LAST_ONE, 0, AboutOk - Start, 14, 15, 8, 1 ; 9: <AboutDialog::OK>

;; <DesktopDialog::OPEN>.
OpenTree:
    Object -1, 1, 6, BOX, 0, ObjectState::OUTLINED, 1 << 16 | $1100, 0, 0, 40, 10 ; 0
    Object 2, -1, -1, FORM_TEXT, 0, 0, OpenNameField - Start, 7, 3, 18, 1 ; 1: <OpenDialog::NAME>
    Object 3, -1, -1, LABEL, 0, 0, OpenParametersLabel - Start, 1, 4, 11, 1 ; 2
    Object 4, -1, -1, FORM_TEXT, TYPED_IN, 0, OpenParametersField - Start, 1, 6, 38, 1 ; 3: <OpenDialog::PARAMETERS>
    Object 5, -1, -1, BUTTON, DEFAULT_BUTTON, 0, OpenOk - Start, 10, 8, 8, 1 ; 4: <OpenDialog::OK>
    Object 6, -1, -1, BUTTON, EXIT_BUTTON, 0, OpenCancel - Start, 22, 8, 8, 1 ; 5: <OpenDialog::CANCEL>
    Object 0, -1, -1, LABEL, LAST_ONE, 0, OpenApplicationLabel - Start, 12, 1, 16, 1 ; 6

;; <DesktopDialog::INSTALL_DRIVE>.
InstallDriveTree:
    Object -1, 1, 6, BOX, 0, ObjectState::OUTLINED, 1 << 16 | $1100, 0, 0, 36, 9 ; 0
    Object 2, -1, -1, FORM_TEXT, TYPED_IN, 0, DriveLetterField - Start, 2, 3, 20, 1 ; 1: <DriveDialog::LETTER>
    Object 3, -1, -1, FORM_TEXT, TYPED_IN, 0, DriveNameField - Start, 8, 4, 24, 1 ; 2: <DriveDialog::NAME>
    Object 4, -1, -1, BUTTON, DEFAULT_BUTTON, 0, DriveInstall - Start, 4, 7, 8, 1 ; 3: <DriveDialog::INSTALL>
    Object 5, -1, -1, BUTTON, EXIT_BUTTON, 0, DriveRemove - Start, 14, 7, 8, 1 ; 4: <DriveDialog::REMOVE>
    Object 6, -1, -1, BUTTON, EXIT_BUTTON, 0, DriveCancel - Start, 24, 7, 8, 1 ; 5: <DriveDialog::CANCEL>
    Object 0, -1, -1, LABEL, LAST_ONE, 0, DriveInstallDiskDriveLabel - Start, 9, 1, 18, 1 ; 6

;; <DesktopDialog::INSTALL_PROGRAM>.
InstallProgramTree:
    Object -1, 1, 14, BOX, 0, ObjectState::OUTLINED, 1 << 16 | $1100, 12, 6 << 8 | 2, 37, 14 ; 0
    Object 2, -1, -1, LABEL, 0, 0, ProgramInstallApplicationLabel - Start, 9, 1, 19, 1 ; 1
    Object 3, -1, -1, FORM_TEXT, 0, 0, ProgramNameField - Start, 3, 3, 30, 1 ; 2: <ProgramDialog::NAME>
    ; 3: <ProgramDialog::DOCUMENTS>
    Object 4, -1, -1, FORM_TEXT, TYPED_IN, 0, ProgramDocumentsField - Start, 6, 2 << 8 | 4, 18, 1
    Object 7, 5, 6, LABEL, 0, 0, ProgramBootStatusLabel - Start, 4 << 8 | 2, 6, 32, 2 << 8 | 1 ; 4
    Object 6, -1, -1, BUTTON, CHOICE, 0, ProgramAuto - Start, 14, 0, 8, 2 << 8 | 1 ; 5: <ProgramDialog::AUTO>
    Object 4, -1, -1, BUTTON, CHOICE, 0, ProgramNormal - Start, 24, 0, 8, 2 << 8 | 1 ; 6: <ProgramDialog::NORMAL>
    Object 8, -1, -1, LABEL, 0, 0, ProgramApplicationTypeLabel - Start, 10, 8, 17, 1 ; 7
    Object 12, 9, 11, BOX, 0, 0, $1100, 1, 9, 35, 10 << 8 | 1 ; 8
    Object 10, -1, -1, BUTTON, CHOICE, 0, ProgramGem - Start, 0, 4 << 8, 6, 2 << 8 | 1 ; 9: <ProgramDialog::USES_GEM>
    Object 11, -1, -1, BUTTON, CHOICE, 0, ProgramTos - Start, 7, 4 << 8, 6, 2 << 8 | 1 ; 10: <ProgramDialog::TOS>
    ; 11: <ProgramDialog::PARAMETERS>
    Object 8, -1, -1, BUTTON, CHOICE, 0, ProgramParameters - Start, 14, 4 << 8, 21, 2 << 8 | 1
    Object 13, -1, -1, BUTTON, DEFAULT_BUTTON, 0, ProgramInstall - Start, 3, 12, 9, 1 ; 12: <ProgramDialog::INSTALL>
    Object 14, -1, -1, BUTTON, EXIT_BUTTON, 0, ProgramRemove - Start, 14, 12, 9, 1 ; 13: <ProgramDialog::REMOVE>
    ; 14: <ProgramDialog::CANCEL>
    Object 0, -1, -1, BUTTON, EXIT_BUTTON | LAST_ONE, 0, ProgramCancel - Start, 25, 12, 9, 1

;; <DesktopDialog::COPY>.
CopyTree:
    Object -1, 1, 7, BOX, 0, ObjectState::OUTLINED, 1 << 16 | $1100, 0, 0, 32, 12 ; 0
    Object 2, -1, -1, FORM_TEXT, 0, 0, CopyFoldersField - Start, 4, 3, 24, 1 ; 1: <CopyDialog::FOLDERS>
    Object 3, -1, -1, FORM_TEXT, 0, 0, CopyFilesField - Start, 6, 4, 22, 1 ; 2: <CopyDialog::FILES>
    Object 4, -1, -1, FORM_TEXT, 0, 0, CopyFolderField - Start, 3, 6, 25, 1 ; 3: <CopyDialog::FOLDER>
    Object 5, -1, -1, FORM_TEXT, 0, 0, CopyFileField - Start, 5, 7, 23, 1 ; 4: <CopyDialog::FILE>
    Object 6, -1, -1, BUTTON, DEFAULT_BUTTON, 0, CopyOk - Start, 7, 10, 8, 1 ; 5: <CopyDialog::OK>
    Object 7, -1, -1, BUTTON, EXIT_BUTTON, 0, CopyCancel - Start, 18, 10, 8, 1 ; 6: <CopyDialog::CANCEL>
    Object 0, -1, -1, TEXT, LAST_ONE, 0, CopyTitleField - Start, 0, 1, 32, 1 ; 7: <CopyDialog::TITLE>

;; <DesktopDialog::CONFLICT>.
ConflictTree:
    Object -1, 1, 6, BOX, 0, ObjectState::OUTLINED, 1 << 16 | $1100, 0, 0, 30, 9 ; 0
    Object 2, -1, -1, FORM_TEXT, 0, 0, ConflictNameField - Start, 2, 3, 26, 1 ; 1: <ConflictDialog::NAME>
    Object 3, -1, -1, FORM_TEXT, TYPED_IN, 0, ConflictNewNameField - Start, 3, 4, 25, 1 ; 2: <ConflictDialog::NEW_NAME>
    Object 4, -1, -1, BUTTON, DEFAULT_BUTTON, 0, ConflictCopy - Start, 2, 7, 8, 1 ; 3: <ConflictDialog::COPY>
    Object 5, -1, -1, BUTTON, EXIT_BUTTON, 0, ConflictQuit - Start, 22, 7, 7, 1 ; 4: <ConflictDialog::QUIT>
    Object 6, -1, -1, BUTTON, EXIT_BUTTON, 0, ConflictSkip - Start, 12, 7, 8, 1 ; 5: <ConflictDialog::SKIP>
    Object 0, -1, -1, TEXT, LAST_ONE, 0, ConflictTextField - Start, 8, 1, 14, 1 ; 6

;; <DesktopDialog::NEW_FOLDER>.
NewFolderTree:
    Object -1, 1, 4, BOX, 0, ObjectState::OUTLINED, 1 << 16 | $1100, 0, 0, 27, 8 ; 0
    Object 2, -1, -1, FORM_TEXT, TYPED_IN, 0, NewFolderNameField - Start, 4, 3, 18, 1 ; 1: <FolderDialog::NAME>
    Object 3, -1, -1, BUTTON, DEFAULT_BUTTON, 0, NewFolderOk - Start, 4, 6, 8, 1 ; 2: <FolderDialog::OK>
    Object 4, -1, -1, BUTTON, EXIT_BUTTON, 0, NewFolderCancel - Start, 14, 6, 8, 1 ; 3: <FolderDialog::CANCEL>
    Object 0, -1, -1, LABEL, LAST_ONE, 0, NewFolderLabel - Start, 9, 1, 10, 1 ; 4

;; <DesktopDialog::PREFERENCES>.
PreferencesTree:
    Object -1, 1, 18, BOX, 0, ObjectState::OUTLINED, 1 << 16 | $1100, 12, 6 << 8 | 2, 36, 17 ; 0
    Object 2, -1, -1, LABEL, 0, 0, PreferenceSetPreferencesLabel - Start, 4 << 8 | 10, 1, 15, 1 ; 1
    Object 3, -1, -1, LABEL, 0, 0, PreferenceConfirmationRequiredForLabel - Start, 5, 3, 27, 1 ; 2
    Object 6, 4, 5, LABEL, 0, 0, PreferenceFileDeletesLabel - Start, 5, 5, 28, 2 << 8 | 1 ; 3
    ; 4: <PreferencesDialog::ASK_TO_DELETE>
    Object 5, -1, -1, BUTTON, CHOICE, 0, PreferenceAskToDelete - Start, 14, 0, 6, 2 << 8 | 1
    ; 5: <PreferencesDialog::DELETE_UNASKED>
    Object 3, -1, -1, BUTTON, CHOICE, 0, PreferenceDeleteUnasked - Start, 22, 0, 6, 2 << 8 | 1
    Object 9, 7, 8, LABEL, 0, 0, PreferenceFileCopiesLabel - Start, 6, 7, 27, 2 << 8 | 1 ; 6
    ; 7: <PreferencesDialog::ASK_TO_COPY>
    Object 8, -1, -1, BUTTON, CHOICE, 0, PreferenceAskToCopy - Start, 13, 0, 6, 2 << 8 | 1
    ; 8: <PreferencesDialog::COPY_UNASKED>
    Object 6, -1, -1, BUTTON, CHOICE, 0, PreferenceCopyUnasked - Start, 21, 0, 6, 2 << 8 | 1
    Object 12, 10, 11, LABEL, 0, 0, PreferenceFileOverwritesLabel - Start, 2, 9, 31, 2 << 8 | 1 ; 9
    ; 10: <PreferencesDialog::ASK_TO_OVERWRITE>
    Object 11, -1, -1, BUTTON, CHOICE, 0, PreferenceAskToOverwrite - Start, 1 << 8 | 17, 0, 6, 2 << 8 | 1
    ; 11: <PreferencesDialog::OVERWRITE_UNASKED>
    Object 9, -1, -1, BUTTON, CHOICE, 0, PreferenceOverwriteUnasked - Start, 7 << 8 | 24, 0, 1 << 8 | 6, 2 << 8 | 1
    Object 13, -1, -1, LABEL, 0, 0, PreferenceSetScreenResolutionLabel - Start, 7, 11, 22, 1 ; 12
    Object 17, 14, 16, BOX, 0, 0, $1100, 4, 12, 28, 10 << 8 | 1 ; 13
    ; 14: <PreferencesDialog::LOW>
    Object 15, -1, -1, BUTTON, CHOICE, 0, PreferenceLow - Start, 0, 4 << 8, 1 << 8 | 8, 2 << 8 | 1
    ; 15: <PreferencesDialog::MEDIUM>
    Object 16, -1, -1, BUTTON, CHOICE, 0, PreferenceMedium - Start, 10, 4 << 8, 8, 2 << 8 | 1
    ; 16: <PreferencesDialog::HIGH>
    Object 13, -1, -1, BUTTON, CHOICE, 0, PreferenceHigh - Start, 20, 4 << 8, 8, 2 << 8 | 1
    Object 18, -1, -1, BUTTON, DEFAULT_BUTTON, 0, PreferenceOk - Start, 8, 15, 8, 1 ; 17: <PreferencesDialog::OK>
    ; 18: <PreferencesDialog::CANCEL>
    Object 0, -1, -1, BUTTON, EXIT_BUTTON | LAST_ONE, 0, PreferenceCancel - Start, 19, 15, 8, 1

;; <DesktopDialog::FORMAT>.
FormatTree:
    Object -1, 1, 24, BOX, 0, ObjectState::OUTLINED, 1 << 16 | $1100, 12, 6 << 8 | 2, 38, 18 ; 0
    Object 19, 2, 18, BOX, 0, 0, OUTLINE | $1100, 1, 1, 36, 5 << 8 | 10 ; 1
    Object 7, 3, 6, BOX, 0, 0, $1100, 11, 0, 20, 8 << 8 | 2 ; 2: <FormatDialog::COPY_CHOICES>
    Object 6, 4, 5, LABEL, 0, 0, FormatFromToLabel - Start, 1, 8 << 8, 15, 2 << 8 | 1 ; 3
    ; 4: <FormatDialog::FROM_A>
    Object 5, -1, -1, BOXED_LETTER, EXIT_CHOICE, 0, 'A' << 24 | OUTLINE | $1100, 5, 0, 3, 2 << 8 | 1
    ; 5: <FormatDialog::FROM_B>
    Object 3, -1, -1, BOXED_LETTER, EXIT_CHOICE, 0, 'B' << 24 | OUTLINE | $1100, 1 << 8 | 9, 0, 7 << 8 | 2, 2 << 8 | 1
    Object 2, -1, -1, BOXED_LETTER, 0, 0, 'B' << 24 | $1100, 16, 8 << 8, 3, 2 << 8 | 1 ; 6: <FormatDialog::TARGET>
    ; 7: <FormatDialog::COPY>
    Object 8, -1, -1, BUTTON, EXIT_CHOICE, 0, FormatCopy - Start, 3 << 8 | 1, 9 << 8, 8, 2 << 8 | 1
    Object 9, -1, -1, BOX, 0, 0, OUTLINE | $1100, 0, 10 << 8 | 2, 36, 3 << 8 ; 8
    ; 9: <FormatDialog::FORMAT_CHOICES>
    Object 18, 10, 15, BOX, 0, 0, $1100, 1 << 8 | 10, 7 << 8 | 3, 5 << 8 | 22, 10 << 8 | 5
    Object 13, 11, 12, LABEL, 0, 0, FormatDriveLabel - Start, 1, 6 << 8, 7 << 8 | 12, 2 << 8 | 1 ; 10
    ; 11: <FormatDialog::FORMAT_A>
    Object 12, -1, -1, BOXED_LETTER, CHOICE, 0, 'A' << 24 | OUTLINE | $1100, 7 << 8 | 5, 0, 3, 2 << 8 | 1
    ; 12: <FormatDialog::FORMAT_B>
    Object 10, -1, -1, BOXED_LETTER, CHOICE, 0, 'B' << 24 | OUTLINE | $1100, 10, 0, 7 << 8 | 2, 2 << 8 | 1
    ; 13: <FormatDialog::LABEL>
    Object 14, -1, -1, FORM_TEXT, TYPED_IN, 0, FormatLabelField - Start, 1, 6 << 8 | 2, 19, 1
    Object 15, -1, -1, LABEL, 0, 0, FormatSidedLabel - Start, 1 << 8 | 17, 5 << 8 | 4, 3 << 8 | 5, 4 << 8 | 1 ; 14
    Object 9, 16, 17, BOX, 0, 0, $1100, 7 << 8, 6 << 8 | 4, 15, 2 << 8 | 1 ; 15
    ; 16: <FormatDialog::SINGLE>
    Object 17, -1, -1, BUTTON, CHOICE, 0, FormatSingle - Start, 0, 0, 1 << 8 | 7, 2 << 8 | 1
    ; 17: <FormatDialog::DOUBLE>
    Object 15, -1, -1, BUTTON, CHOICE, ObjectState::SELECTED, FormatDouble - Start, 8, 0, 7, 2 << 8 | 1
    ; 18: <FormatDialog::FORMAT>
    Object 1, -1, -1, BUTTON, EXIT_CHOICE, 0, FormatFormat - Start, 2 << 8 | 1, 11 << 8 | 3, 1 << 8 | 8, 2 << 8 | 1
    Object 20, -1, -1, LABEL, 0, 0, FormatDriveALabel - Start, 3, 4 << 8 | 12, 8, 1 ; 19
    Object 21, -1, -1, BOX, 0, 0, OUTLINE | $1101, 12, 4 << 8 | 12, 24, 1 ; 20: <FormatDialog::PROGRESS_A>
    Object 22, -1, -1, LABEL, 0, 0, FormatDriveBLabel - Start, 3, 14, 8, 1 ; 21
    Object 23, -1, -1, BOX, 0, 0, OUTLINE | $1101, 12, 14, 24, 1 ; 22: <FormatDialog::PROGRESS_B>
    Object 24, -1, -1, BUTTON, EXIT_BUTTON, 0, FormatOk - Start, 8, 16, 8, 1 ; 23: <FormatDialog::OK>
    ; 24: <FormatDialog::CANCEL>
    Object 0, -1, -1, BUTTON, DEFAULT_BUTTON | LAST_ONE, 0, FormatCancel - Start, 22, 16, 8, 1

;; <DesktopDialog::ICONS>. The number of an object is its <IconNumber> plus 1.
IconsTree:
    Object -1, 1, 5, BOX, 0, ObjectState::OUTLINED, 2 << 16 | $1100, 0, 0, 60, 6 ; 0
    Object 2, -1, -1, ICON, 0, 0, IconDrive - Start, 2, 1, 9, 8 << 8 | 2 ; 1: <IconNumber::DRIVE>
    Object 3, -1, -1, ICON, 0, 0, IconFolder - Start, 11, 1, 9, 8 << 8 | 2 ; 2: <IconNumber::FOLDER>
    Object 4, -1, -1, ICON, 0, 0, IconTrash - Start, 18, 1, 9, 8 << 8 | 2 ; 3: <IconNumber::TRASH>
    Object 5, -1, -1, ICON, 0, 0, IconProgram - Start, 25, 1, 9, 8 << 8 | 2 ; 4: <IconNumber::PROGRAM>
    Object 0, -1, -1, ICON, LAST_ONE, 0, IconFile - Start, 33, 1, 9, 8 << 8 | 2 ; 5: <IconNumber::FILE>

;; <DesktopDialog::PRINT>.
PrintTree:
    Object -1, 1, 2, BOX, 0, ObjectState::OUTLINED, 2 << 16 | $1100, 0, 0, 28, 5 ; 0
    Object 2, -1, -1, FORM_TEXT, TYPED_IN, 0, PrintNameField - Start, 5, 3, 18, 1 ; 1: <PrintDialog::NAME>
    Object 0, -1, -1, LABEL, LAST_ONE, 0, PrintFileLabel - Start, 9, 1, 10, 1 ; 2

; Where the dialogs are.
Trees:
    Long MenuTree - Start
    Long FileTree - Start
    Long DiskTree - Start
    Long AboutTree - Start
    Long OpenTree - Start
    Long InstallDriveTree - Start
    Long InstallProgramTree - Start
    Long CopyTree - Start
    Long ConflictTree - Start
    Long NewFolderTree - Start
    Long PreferencesTree - Start
    Long FormatTree - Start
    Long IconsTree - Start
    Long PrintTree - Start
End:
.endscope

    .dbyt $2B6A, 8 ; what was behind it in memory, which nothing uses

;; The settings that the Desktop starts with when there is no file DESKTOP.INF, in the same form. <ReadDesktopFile>
;; tells what the lines mean.
SettingsText:
    .byte "#a000000", RETURN, LINE_FEED
    .byte "#b000000", RETURN, LINE_FEED
    ; From TOS 1.06 on, the colors' digits go on after 9 with `:` to `?`, for the STE's 16 levels.
    .if VERSION_COUNTRY = COUNTRY_BRITAIN
    .byte "#c???000?000<00<?00;;400;0;;;4440??0;;?0?;0;;;0??03111103", RETURN, LINE_FEED
    .elseif TOS_VERSION >= $106
    .byte "#c???000?000<000?00;;400;0;;;4440??0;;?0?;0;;;0??03111103", RETURN, LINE_FEED
    .else
    .byte "#c7770007000600070055200505552220770557075055507703111103", RETURN, LINE_FEED
    .endif
    .byte "#d                                             ", RETURN, LINE_FEED
    .byte "#E 18 13 ", RETURN, LINE_FEED
    .byte "#W 00 00 00 07 4C 0C 00 @", RETURN, LINE_FEED
    .byte "#W 00 00 02 0B 4C 09 00 @", RETURN, LINE_FEED
    .byte "#W 00 00 0A 0F 34 09 00 @", RETURN, LINE_FEED
    .byte "#W 00 00 0E 01 34 09 00 @", RETURN, LINE_FEED
    .byte "#C 01 01 00 FF c CARTRIDGE@ @ ", RETURN, LINE_FEED
    .byte "#M 01 00 00 FF C HARD DISK@ @ ", RETURN, LINE_FEED
    .byte "#M 00 00 00 FF A FLOPPY DISK@ @ ", RETURN, LINE_FEED
    .byte "#M 00 01 00 FF B FLOPPY DISK@ @ ", RETURN, LINE_FEED
    .byte "#T 00 07 02 FF   TRASH@ @ ", RETURN, LINE_FEED
    .byte "#F FF 04   @ *.*@ ", RETURN, LINE_FEED
    .byte "#D FF 01   @ *.*@ ", RETURN, LINE_FEED
    .byte "#G 03 FF   *.APP@ @ ", RETURN, LINE_FEED
    .byte "#G 03 FF   *.PRG@ @ ", RETURN, LINE_FEED
    .byte "#P 03 FF   *.TTP@ @ ", RETURN, LINE_FEED
    .byte "#F 03 04   *.TOS@ @ ", RETURN, LINE_FEED
    .byte END_OF_TEXT, 0 ; <ReadDesktopFile> stops at the 0
    .byte $05, 0, $14, 0, 0 ; what was behind it in memory, which nothing uses

;; The rest of the ROM, which nothing uses.
ResourcesEnd:
    .res ROM_END - ResourcesEnd, $FF
