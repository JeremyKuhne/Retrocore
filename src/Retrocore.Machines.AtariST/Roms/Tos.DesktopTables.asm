; retrocore: style=strict
;; TOS 1.04: THE DESKTOP'S DATA
;;
;; The short texts of the Desktop, the lists of its menu's lines, and the addresses for its choices by numbers. The
;; dialogs and most texts are in its resource, <DesktopResourceData>.

;; An empty text.
NoText:
    .byte 0

;; The path of a drive's root.
RootFolder:
    .byte "\", 0

;; The path of drive C's root.
DriveCRoot:
    .byte "\", 0, 0

;; The name DESKTOP.INF.
DesktopFileName:
    .byte "DESKTOP.INF", 0

;; Where <ReadInstalledItem> goes for the letters from C to T.
ItemLetterRoutines:
    Long ReadInstalledItem::ReadCartridge ; C
    Long ReadInstalledItem::ReadFolder ; D
    Long ReadInstalledItem::ReadNumbers ; E
    Long ReadInstalledItem::ReadFile ; F
    Long ReadInstalledItem::ReadGemProgram ; G
    Long ReadInstalledItem::ReadNumbers ; H
    Long ReadInstalledItem::ReadNumbers ; I
    Long ReadInstalledItem::ReadNumbers ; J
    Long ReadInstalledItem::ReadNumbers ; K
    Long ReadInstalledItem::ReadNumbers ; L
    Long ReadInstalledItem::ReadDrive ; M
    Long ReadInstalledItem::ReadNumbers ; N
    Long ReadInstalledItem::ReadNumbers ; O
    Long ReadInstalledItem::ReadWithParameters ; P
    Long ReadInstalledItem::ReadNumbers ; Q
    Long ReadInstalledItem::ReadNumbers ; R
    Long ReadInstalledItem::ReadNumbers ; S
    Long ReadInstalledItem::ReadTrash ; T

;; Where <ReadDesktopFile> goes for the letters from C to Z.
SettingsRoutines:
    Long ReadDesktopFile::ReadCartridgeLine ; C
    Long ReadDesktopFile::ReadItemLine ; D
    Long ReadDesktopFile::ReadChoices ; E
    Long ReadDesktopFile::ReadItemLine ; F
    Long ReadDesktopFile::ReadItemLine ; G
    Long ReadDesktopFile::TestEnd ; H
    Long ReadDesktopFile::TestEnd ; I
    Long ReadDesktopFile::TestEnd ; J
    Long ReadDesktopFile::TestEnd ; K
    Long ReadDesktopFile::TestEnd ; L
    Long ReadDesktopFile::ReadDriveLine ; M
    Long ReadDesktopFile::TestEnd ; N
    Long ReadDesktopFile::TestEnd ; O
    Long ReadDesktopFile::ReadItemLine ; P
    Long ReadDesktopFile::TestEnd ; Q
    Long ReadDesktopFile::TestEnd ; R
    Long ReadDesktopFile::TestEnd ; S
    Long ReadDesktopFile::ReadDriveLine ; T
    Long ReadDesktopFile::TestEnd ; U
    Long ReadDesktopFile::TestEnd ; V
    Long ReadDesktopFile::ReadWindowLine ; W
    Long ReadDesktopFile::TestEnd ; X
    Long ReadDesktopFile::TestEnd ; Y
    Long ReadDesktopFile::ReadAutoStart ; Z

;; Where <WriteDesktopFile> goes for the kinds of an item, <ItemKind>.
ItemKindRoutines:
    Long WriteDesktopFile::WriteProgram ; <ItemKind::PROGRAM>
    Long WriteDesktopFile::WriteFolder ; <ItemKind::FOLDER>
    Long WriteDesktopFile::WriteDrive ; <ItemKind::DRIVE>
    Long WriteDesktopFile::WriteTrash ; <ItemKind::TRASH>
    Long WriteDesktopFile::WriteCartridge ; <ItemKind::CARTRIDGE>

;; The end of a folder's path, `\*.*`.
FolderPattern:
    .byte "\*.*", 0, 0

;; The pattern `*.*`.
AllFilesPattern:
    .byte "*.*", 0

;; An empty text.
NoText2:
    .byte 0

;; An empty text.
NoText3:
    .byte 0

;; An empty text.
NoText4:
    .byte 0

;; An empty text.
NoText5:
    .byte 0

;; `%W`, a word for <FormatText>.
NumberFormat:
    .byte "%W", 0

;; The end of a time from noon on: `pm`.
AfternoonText:
    .byte "pm", 0

;; The end of a time before noon: `am`.
MorningText:
    .byte "am", 0

;; `%L`, a long for <FormatText>.
SizeFormat:
    .byte "%L", 0

;; `%L`.
LongFormat:
    .byte "%L", 0

;; Five spaces.
NoFileCount:
    .byte "     ", 0

;; Five spaces.
NoFolderCount:
    .byte "     ", 0

;; The rest of a path behind the drive's letter for all in its root: `:\*.*`.
DiskPattern:
    .byte ":\*.*", 0, 0

;; The same.
DropPattern:
    .byte ":\*.*", 0

;; An empty text.
NoFolders4:
    .byte 0

;; The pattern `*`.
EveryName:
    .byte "*", 0

;; The pattern `*`.
EveryKind:
    .byte "*", 0, 0

;; The root of <DesktopData::ITEMS>.
RootObject:
    .dbyt $FFFF, $FFFF, $FFFF ; no other objects
    .dbyt ObjectKind::FRAME, 0, 0
    Long $0
    .dbyt 0, 0, 0, 0

;; The objects 1 to 5 of <DesktopData::ITEMS>, for the desktop and the windows.
WindowObject:
    .dbyt $FFFF, $FFFF, $FFFF ; no other objects
    .dbyt ObjectKind::BOX, 0, 0
    Long $1100
    .dbyt 0, 0, 0, 0

;; Where <OpenSelected> goes for each <ItemKind>.
OpenRoutines:
    Long OpenSelected::OpenIt ; <ItemKind::PROGRAM>
    Long OpenSelected::OpenAFolder ; <ItemKind::FOLDER>
    Long OpenSelected::OpenADrive ; <ItemKind::DRIVE>
    Long OpenSelected::TellOfTrash ; <ItemKind::TRASH>
    Long OpenSelected::OpenADrive ; <ItemKind::CARTRIDGE>

;; An empty text.
NoParameters:
    .byte 0, 0

;; The start of a path behind the drive's letter: `:\`.
RootText:
    .byte ":\", 0

;; A `\`.
PathSeparator:
    .byte "\", 0

;; An empty text.
NoFolders:
    .byte 0

;; An empty text.
NoFolders2:
    .byte 0

;; The pattern `*`.
AnyName:
    .byte "*", 0

;; The pattern `*`.
AnyKind:
    .byte "*", 0

;; An empty text.
NoFolders3:
    .byte 0

;; The pattern `*`.
AnyName2:
    .byte "*", 0

;; The pattern `*`.
AnyKind2:
    .byte "*", 0

;; A `\`.
FolderSeparator:
    .byte "\", 0

;; <MenuItem> numbers and a 0: what a drive from C on has no use for.
OffForHardDisk:
    .byte MenuItem::FORMAT, MenuItem::INSTALL_PROGRAM, 0, 0

;; The lines between <MenuItem::OPEN> and <MenuItem::PREFERENCES>, which <UpdateMenu> makes ones that can't be chosen
;; again.
MenuLines:
    .byte 20, 24, 29, 37, 0, 0

;; What a program has no use for.
OffForProgram:
    .byte MenuItem::FORMAT, MenuItem::INSTALL_DRIVE, 0, 0

;; What a file or a folder has no use for.
OffForFile:
    .byte MenuItem::FORMAT, MenuItem::INSTALL_DRIVE, MenuItem::INSTALL_PROGRAM, 0

;; What the drives A and B have no use for.
OffForFloppy:
    .byte MenuItem::INSTALL_PROGRAM, 0

;; What the trash can has no use for.
OffForTrash:
    .byte MenuItem::OPEN, MenuItem::FORMAT, MenuItem::INSTALL_DRIVE, MenuItem::INSTALL_PROGRAM
    .byte MenuItem::INSTALL_DRIVE, 0

;; What needs a selected icon.
OffForNothing:
    .byte MenuItem::OPEN, MenuItem::SHOW_INFO, MenuItem::FORMAT, MenuItem::INSTALL_DRIVE
    .byte MenuItem::INSTALL_PROGRAM, 0

;; What needs a window.
WindowItems:
    .byte MenuItem::NEW_FOLDER, MenuItem::CLOSE, MenuItem::CLOSE_WINDOW, 0

;; What needs a window, and the menu `View`.
WindowAndViewItems:
    .byte MenuItem::NEW_FOLDER, MenuItem::CLOSE, MenuItem::CLOSE_WINDOW, MenuItem::ICONS, MenuItem::TEXT
    .byte MenuItem::BY_NAME, MenuItem::BY_DATE, MenuItem::BY_SIZE, MenuItem::BY_KIND, 0

;; What needs a single icon.
OffForMany:
    .byte MenuItem::OPEN, MenuItem::INSTALL_DRIVE, MenuItem::FORMAT, MenuItem::SHOW_INFO, 0, 0

;; What the cartridge has no use for.
OffForCartridge:
    .byte MenuItem::SHOW_INFO, MenuItem::NEW_FOLDER, MenuItem::FORMAT, MenuItem::INSTALL_PROGRAM, 0, 0

;; <MenuItem::NEW_FOLDER>.
NewFolderItem:
    .byte MenuItem::NEW_FOLDER, 0

;; The first line of each menu, and a 0: words.
MenuFirstLines:
    .dbyt 9, 18, 27, 35, 0

;; Where <UpdateMenu> goes for each <ItemKind>.
MenuKindRoutines:
    Long UpdateMenu::ForFile ; <ItemKind::PROGRAM>
    Long UpdateMenu::ForFolder ; <ItemKind::FOLDER>
    Long UpdateMenu::ForDrive ; <ItemKind::DRIVE>
    Long UpdateMenu::ForTrash ; <ItemKind::TRASH>
    Long UpdateMenu::ForCartridge ; <ItemKind::CARTRIDGE>

;; Where <ChooseFromFile> goes, from <MenuItem::OPEN> on.
FileMenuRoutines:
    Long ChooseFromFile::OpenChosen ; <MenuItem::OPEN>
    Long ChooseFromFile::ShowChosenInfo ; <MenuItem::SHOW_INFO>
    Long ChooseFromFile::Answer ; 20
    Long ChooseFromFile::MakeFolder ; <MenuItem::NEW_FOLDER>
    Long ChooseFromFile::GoUp ; <MenuItem::CLOSE>
    Long ChooseFromFile::CloseTop ; <MenuItem::CLOSE_WINDOW>
    Long ChooseFromFile::Answer ; 24
    Long ChooseFromFile::Format ; <MenuItem::FORMAT>

;; Where <ChooseFromView> goes, from <MenuItem::ICONS> on.
ViewMenuRoutines:
    Long ChooseFromView::ToIcons ; <MenuItem::ICONS>
    Long ChooseFromView::ToText ; <MenuItem::TEXT>
    Long ChooseFromView::TestShowsText ; 29
    Long ChooseFromView::SortByName ; <MenuItem::BY_NAME>
    Long ChooseFromView::SortByDate ; <MenuItem::BY_DATE>
    Long ChooseFromView::SortBySize ; <MenuItem::BY_SIZE>
    Long ChooseFromView::SortByKind ; <MenuItem::BY_KIND>

;; Where <ChooseFromOptions> goes, from <MenuItem::INSTALL_DRIVE> on.
OptionsMenuRoutines:
    Long ChooseFromOptions::InstallADrive ; <MenuItem::INSTALL_DRIVE>
    Long ChooseFromOptions::InstallAProgram ; <MenuItem::INSTALL_PROGRAM>
    Long ChooseFromOptions::Answer ; 37
    Long ChooseFromOptions::Choose ; <MenuItem::PREFERENCES>
    Long ChooseFromOptions::Save ; <MenuItem::SAVE_DESKTOP>
    Long ChooseFromOptions::Print ; <MenuItem::PRINT_SCREEN>
    Long ChooseFromOptions::Answer ; <MenuItem::LINE>
    Long ChooseFromOptions::SwitchBlitter ; <MenuItem::BLITTER>

;; Where <HandleMessage> goes first, from <GemMessageKind::REDRAW> on.
WindowMessageRoutines:
    Long HandleMessage::ClearFirst ; <GemMessageKind::REDRAW>
    Long HandleMessage::ClearFirst ; <GemMessageKind::TO_TOP>
    Long HandleMessage::ClearFirst ; <GemMessageKind::CLOSE>
    Long HandleMessage::ClearFirst ; <GemMessageKind::FULL_SIZE>
    Long HandleMessage::ClearFirst ; <GemMessageKind::STEP>
    Long HandleMessage::ClearFirst ; <GemMessageKind::SLIDE_ACROSS>
    Long HandleMessage::ClearFirst ; <GemMessageKind::SLIDE_DOWN>
    Long HandleMessage::ClearFirst ; <GemMessageKind::SIZE>
    Long HandleMessage::ClearFirst ; <GemMessageKind::MOVE>

;; Where <HandleMessage> goes, from <GemMessageKind::MENU_CHOSEN> on.
MessageRoutines:
    Long HandleMessage::ChosenFromMenu ; <GemMessageKind::MENU_CHOSEN>
    Long HandleMessage::TestNewArea ; 11
    Long HandleMessage::TestNewArea ; 12
    Long HandleMessage::TestNewArea ; 13
    Long HandleMessage::TestNewArea ; 14
    Long HandleMessage::TestNewArea ; 15
    Long HandleMessage::TestNewArea ; 16
    Long HandleMessage::TestNewArea ; 17
    Long HandleMessage::TestNewArea ; 18
    Long HandleMessage::TestNewArea ; 19
    Long HandleMessage::Redraw ; <GemMessageKind::REDRAW>
    Long HandleMessage::BringToTop ; <GemMessageKind::TO_TOP>
    Long HandleMessage::CloseIt ; <GemMessageKind::CLOSE>
    Long HandleMessage::FullSize ; <GemMessageKind::FULL_SIZE>
    Long HandleMessage::Step ; <GemMessageKind::STEP>
    Long HandleMessage::SlideAcross ; <GemMessageKind::SLIDE_ACROSS>
    Long HandleMessage::SlideDown ; <GemMessageKind::SLIDE_DOWN>
    Long HandleMessage::MoveOrSize ; <GemMessageKind::SIZE>
    Long HandleMessage::MoveOrSize ; <GemMessageKind::MOVE>

;; Where <StepWindow> goes for each <ScrollStep>.
StepRoutines:
    Long StepWindow::PageUp ; <ScrollStep::PAGE_UP>
    Long StepWindow::PageDown ; <ScrollStep::PAGE_DOWN>
    Long StepWindow::RowUp ; <ScrollStep::ROW_UP>
    Long StepWindow::RowDown ; <ScrollStep::ROW_DOWN>
    Long StepWindow::PageLeft ; <ScrollStep::PAGE_LEFT>
    Long StepWindow::PageRight ; <ScrollStep::PAGE_RIGHT>
    Long StepWindow::ColumnLeft ; <ScrollStep::COLUMN_LEFT>
    Long StepWindow::ColumnRight ; <ScrollStep::COLUMN_RIGHT>
