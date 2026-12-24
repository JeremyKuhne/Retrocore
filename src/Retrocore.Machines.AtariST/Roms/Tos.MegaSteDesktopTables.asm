; retrocore: style=strict
;; TOS 2.05 AND 2.06: THE DESKTOP'S DATA
;;
;; The short texts of the Desktop of TOS 2.05 and 2.06, the lists of its menu's items and of the keys, and the addresses
;; for its choices by numbers. The dialogs, the icons and the alerts are in its resource.

;; Where <CanDropHere> goes for each <ProgramKind>, from <ProgramKind::USES_GEM> on.
DropRoutines:
    Long CanDropHere::TakesArguments ; <ProgramKind::USES_GEM>
    Long CanDropHere::No ; <ProgramKind::DOCUMENT>
    Long CanDropHere::TakesArguments ; <ProgramKind::TOS_PARAMETERS>
    Long CanDropHere::TakesArguments ; <ProgramKind::TOS>
    Long CanDropHere::No ; 5
    Long CanDropHere::No ; 6
    Long CanDropHere::TakesArguments ; 7
    Long CanDropHere::No ; 8
    Long CanDropHere::No ; 9
    Long CanDropHere::TakesArguments ; <ProgramKind::GEM_PARAMETERS>

;; Where <GiveToIcon> goes for each <DesktopKind>, from <DesktopKind::DRIVE> on.
IconTargetRoutines:
    Long GiveToIcon::OnDrive ; <DesktopKind::DRIVE>
    Long GiveToIcon::OnTrash ; <DesktopKind::TRASH>
    Long GiveToIcon::Illegal ; 7
    Long GiveToIcon::OnFile ; <DesktopKind::FILE>
    Long GiveToIcon::Illegal ; 9
    Long GiveToIcon::Illegal ; 10
    Long GiveToIcon::OnPrinter ; <DesktopKind::PRINTER>
    Long GiveToIcon::OnFolder ; <DesktopKind::FOLDER>

;; The keys for <InstalledProgram::KEY>: none, the function keys, and those with Shift: words.
FunctionKeys:
    .dbyt 0, $3B00, $3C00, $3D00, $3E00, $3F00, $4000, $4100
    .dbyt $4200, $4300, $4400, $5400, $5500, $5600, $5700, $5800
    .dbyt $5900, $5A00, $5B00, $5C00, $5D00

;; Where <HandleFolder> goes for the answers of <SettleName>, from <RETRIES_NAME> to 6.
FolderAnswers:
    Long HandleFolder::AnswerMinus9 ; <RETRIES_NAME>
    Long HandleFolder::ShowFoldersLeft ; -8
    Long HandleFolder::ShowFoldersLeft ; -7
    Long HandleFolder::ShowFoldersLeft ; -6
    Long HandleFolder::ShowFoldersLeft ; -5
    Long HandleFolder::ShowFoldersLeft ; -4
    Long HandleFolder::ShowFoldersLeft ; -3
    Long HandleFolder::ShowFoldersLeft ; -2
    Long HandleFolder::ShowFoldersLeft ; -1
    Long HandleFolder::Answer0 ; 0
    Long HandleFolder::Answer1 ; 1
    Long HandleFolder::ShowFoldersLeft ; 2
    Long HandleFolder::ShowFoldersLeft ; 3
    Long HandleFolder::ShowFoldersLeft ; 4
    Long HandleFolder::Answer5 ; 5
    Long HandleFolder::Answer6 ; 6

;; Where <MakeTargetFolder> goes for the answers of <SettleName>, from <RETRIES_NAME> to 6.
TargetAnswers:
    Long MakeTargetFolder::AnswerMinus9 ; <RETRIES_NAME>
    Long MakeTargetFolder::ShowFoldersLeft ; -8
    Long MakeTargetFolder::ShowFoldersLeft ; -7
    Long MakeTargetFolder::ShowFoldersLeft ; -6
    Long MakeTargetFolder::ShowFoldersLeft ; -5
    Long MakeTargetFolder::ShowFoldersLeft ; -4
    Long MakeTargetFolder::ShowFoldersLeft ; -3
    Long MakeTargetFolder::ShowFoldersLeft ; -2
    Long MakeTargetFolder::ShowFoldersLeft ; -1
    Long MakeTargetFolder::Answer0 ; 0
    Long MakeTargetFolder::Answer1 ; 1
    Long MakeTargetFolder::ShowFoldersLeft ; 2
    Long MakeTargetFolder::ShowFoldersLeft ; 3
    Long MakeTargetFolder::ShowFoldersLeft ; 4
    Long MakeTargetFolder::Answer5 ; 5
    Long MakeTargetFolder::Answer6 ; 6

;; What <ShowFolderName> shows for a file: the text of an empty field.
EmptyNameField:
    .byte "_", 0

;; The buttons of <DesktopTree::FORMAT> to make normal: seven words.
FormatButtons:
    .dbyt FormatDialog::CANCEL, FormatDialog::COPY, FormatDialog::FORMAT, FormatDialog::FROM_A, FormatDialog::FROM_B
    .dbyt FormatDialog::FORMAT_A, FormatDialog::FORMAT_B

;; The order of the sectors on a track with 18 of them, twice: words.
HighDensityOrder:
    .dbyt 1, 2, 3, 4, 5, 6, 7, 8, 9
    .dbyt 10, 11, 12, 13, 14, 15, 16, 17, 18
    .dbyt 1, 2, 3, 4, 5, 6, 7, 8, 9
    .dbyt 10, 11, 12, 13, 14, 15, 16, 17, 18

;; The order of the sectors on a track with 9 of them, twice: words.
SectorOrder:
    .dbyt 1, 2, 3, 4, 5, 6, 7, 8, 9
    .dbyt 1, 2, 3, 4, 5, 6, 7, 8, 9

;; The objects that <RunDiskDialog> handles, longs, and behind them the addresses of the parts for them.
FormatKeys:
    Long FormatDialog::FROM_A
    Long FormatDialog::FROM_B
    Long FormatDialog::COPY
    Long FormatDialog::FORMAT
    Long FormatDialog::OK
    Long FormatDialog::CANCEL
    Long 0

    Long RunDiskDialog::NewSource
    Long RunDiskDialog::NewSource
    Long RunDiskDialog::ToCopy
    Long RunDiskDialog::ToFormat
    Long RunDiskDialog::OnOk
    Long RunDiskDialog::OnCancel
    Long RunDiskDialog::RunIt

;; `A`.
DriveLetterA:
    .byte "A", 0

;; `B`.
DriveLetterB:
    .byte "B", 0

;; Where <SortItems> goes for each <SortOrder>.
OrderRoutines:
    Long SortItems::OnName ; <SortOrder::NAME>
    Long SortItems::OnDate ; <SortOrder::DATE>
    Long SortItems::OnBytes ; <SortOrder::BYTES>
    Long SortItems::OnKind ; <SortOrder::KIND>
    Long SortItems::OnNone ; <SortOrder::NONE>

;; What the printer gets behind a window's path: two new lines.
PrintedLineEnd:
    .byte LINE_FEED, LINE_FEED, RETURN, 0

;; What the printer gets at the end: a new page.
PrintedPageEnd:
    .byte FORM_FEED, 0

;; The keys of the menu items without settings: `O` to open, `S` for information, `L` to search, `F` for a new folder,
;; `B` to close a folder, `C` to close a window, `W` for the next window, `E` to select all, `X` for the file mask, `R`
;; to remove an icon, `M` for the configuration, `V` to save the desktop, `P` to print the screen, and none for the
;; others: 30 bytes.
FirstMenuKeys:
    .byte "OSL", 0, "FBCWEX", 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, "R", 0, 0, "MVP"
    .res 1

;; The letters of the settings' lines about icons, longs, and behind them where <ReadIconSetting> goes for each.
IconLetters:
    Long 'C'
    Long 'M'
    Long 'O'
    Long 'T'
    Long 'V'
    Long 'X'
    Long 0

    Long ReadIconSetting::LetterC
    Long ReadIconSetting::LetterM
    Long ReadIconSetting::LetterO
    Long ReadIconSetting::LetterT
    Long ReadIconSetting::LetterV
    Long ReadIconSetting::LetterX
    Long ReadIconSetting::Other

;; Where <ReadProgramSetting> goes for the letters from D to Y.
ProgramLetterRoutines:
    Long ReadProgramSetting::LetterD ; D
    Long ReadProgramSetting::OtherLetter ; E
    Long ReadProgramSetting::LetterF ; F
    Long ReadProgramSetting::LetterG ; G
    Long ReadProgramSetting::OtherLetter ; H
    Long ReadProgramSetting::LetterI ; I
    Long ReadProgramSetting::OtherLetter ; J
    Long ReadProgramSetting::OtherLetter ; K
    Long ReadProgramSetting::OtherLetter ; L
    Long ReadProgramSetting::OtherLetter ; M
    Long ReadProgramSetting::LetterN ; N
    Long ReadProgramSetting::OtherLetter ; O
    Long ReadProgramSetting::LetterP ; P
    Long ReadProgramSetting::OtherLetter ; Q
    Long ReadProgramSetting::OtherLetter ; R
    Long ReadProgramSetting::OtherLetter ; S
    Long ReadProgramSetting::OtherLetter ; T
    Long ReadProgramSetting::OtherLetter ; U
    Long ReadProgramSetting::OtherLetter ; V
    Long ReadProgramSetting::OtherLetter ; W
    Long ReadProgramSetting::OtherLetter ; X
    Long ReadProgramSetting::LetterY ; Y

;; Where <ReadSettingLines> goes for the letters from C to Z.
SettingsRoutines:
    Long ReadSettingLines::IconLine ; C
    Long ReadSettingLines::ProgramLine ; D
    Long ReadSettingLines::LetterE ; E
    Long ReadSettingLines::ProgramLine ; F
    Long ReadSettingLines::ProgramLine ; G
    Long ReadSettingLines::ProgramLine ; H
    Long ReadSettingLines::ProgramLine ; I
    Long ReadSettingLines::ProgramLine ; J
    Long ReadSettingLines::LetterK ; K
    Long ReadSettingLines::ProgramLine ; L
    Long ReadSettingLines::IconLine ; M
    Long ReadSettingLines::ProgramLine ; N
    Long ReadSettingLines::IconLine ; O
    Long ReadSettingLines::ProgramLine ; P
    Long ReadSettingLines::LetterQ ; Q
    Long ReadSettingLines::ProgramLine ; R
    Long ReadSettingLines::ProgramLine ; S
    Long ReadSettingLines::IconLine ; T
    Long ReadSettingLines::ProgramLine ; U
    Long ReadSettingLines::IconLine ; V
    Long ReadSettingLines::LetterW ; W
    Long ReadSettingLines::IconLine ; X
    Long ReadSettingLines::ProgramLine ; Y
    Long ReadSettingLines::LetterZ ; Z

;; Where <WriteSettings> goes for each <ProgramKind>.
ProgramKindRoutines:
    Long WriteSettings::OnFolderIcon ; <ProgramKind::FOLDER_ICON>
    Long WriteSettings::OnGem ; <ProgramKind::USES_GEM>
    Long WriteSettings::OnDocument ; <ProgramKind::DOCUMENT>
    Long WriteSettings::OnTosParameters ; <ProgramKind::TOS_PARAMETERS>
    Long WriteSettings::OnTos ; <ProgramKind::TOS>
    Long WriteSettings::WriteNumbers ; 5
    Long WriteSettings::WriteNumbers ; 6
    Long WriteSettings::WriteNumbers ; 7
    Long WriteSettings::WriteNumbers ; 8
    Long WriteSettings::WriteNumbers ; 9
    Long WriteSettings::OnGemParameters ; <ProgramKind::GEM_PARAMETERS>
    Long WriteSettings::WriteNumbers ; 11
    Long WriteSettings::WriteNumbers ; 12
    Long WriteSettings::OnFileIcon ; <ProgramKind::FILE_ICON>

;; Where <WriteSettings> goes for each <DesktopKind>, from <DesktopKind::DRIVE> on.
IconKindRoutines:
    Long WriteSettings::OnDrive ; <DesktopKind::DRIVE>
    Long WriteSettings::OnTrash ; <DesktopKind::TRASH>
    Long WriteSettings::WritePlace ; 7
    Long WriteSettings::OnFile ; <DesktopKind::FILE>
    Long WriteSettings::WritePlace ; 9
    Long WriteSettings::WritePlace ; 10
    Long WriteSettings::OnPrinter ; <DesktopKind::PRINTER>
    Long WriteSettings::OnFolder ; <DesktopKind::FOLDER>

;; The pattern of the programs for GEM with a command line, `*.GTP`.
ParameterPattern:
    .byte "*.GTP", 0

;; The pattern `*.GTP` again.
ParameterPattern2:
    .byte "*.GTP", 0

;; Where <InstallApplication> goes for each <ProgramKind>, from <ProgramKind::USES_GEM> on.
ProgramButtonRoutines:
    Long InstallApplication::OnGem ; <ProgramKind::USES_GEM>
    Long InstallApplication::OnDocument ; <ProgramKind::DOCUMENT>
    Long InstallApplication::OnTosParameters ; <ProgramKind::TOS_PARAMETERS>
    Long InstallApplication::OnTos ; <ProgramKind::TOS>
    Long InstallApplication::OnDocument ; 5
    Long InstallApplication::OnDocument ; 6
    Long InstallApplication::OnGem ; 7
    Long InstallApplication::OnDocument ; 8
    Long InstallApplication::OnDocument ; 9
    Long InstallApplication::OnGemParameters ; <ProgramKind::GEM_PARAMETERS>

;; The start of the pattern for a program's documents, `*.`.
DocumentPattern:
    .byte "*.", 0, 0

;; The keys with Alternate for the drives from A on, and a 0: words.
DriveKeys:
    .dbyt $1E00, $3000, $2E00, $2000, $1200, $2100, $2200, $2300
    .dbyt $1700, $2400, $2500, $2600, $3200, $3100, $1800, $1900
    .dbyt $1000, $1300, $1F00, $1400, $1600, $2F00, $1100, $2D00
    .dbyt $1500, $2C00, 0

;; The keys with Control for the drives from A on, and a 0: words.
WindowDriveKeys:
    .dbyt $1E01, $3002, $2E03, $2004, $1205, $2106, $2207, $2308
    .dbyt $1709, $240A, $250B, $260C, $320D, $310E, $180F, $1910
    .dbyt $1011, $1312, $1F13, $1414, $1615, $2F16, $1117, $2D18
    .dbyt $1519, $2C1A, 0

;; The arrow keys that move a window's content, with and without Shift, and a 0: words.
ScrollKeys:
    .dbyt $4D36, $5032, $4838, $4B34, $4800, $5000, $4D00, $4B00
    .dbyt 0

;; The <ScrollStep> for each of them: words.
ScrollKeySteps:
    .dbyt ScrollStep::PAGE_RIGHT, ScrollStep::PAGE_DOWN, ScrollStep::PAGE_UP, ScrollStep::PAGE_LEFT, ScrollStep::ROW_UP
    .dbyt ScrollStep::ROW_DOWN, ScrollStep::COLUMN_RIGHT, ScrollStep::COLUMN_LEFT

;; The menu items that need a window, and a 0: words.
WindowMenuItems:
    .dbyt MenuItem::NEW_FOLDER, MenuItem::CLOSE, MenuItem::CLOSE_WINDOW, MenuItem::BOTTOM_TO_TOP, MenuItem::FILE_MASK
    .dbyt MenuItem::SELECT_ALL, 0

;; The menu items that need a selection, and a 0: words. With a selection in a window, the first one is passed over, and
;; stays as it was.
SelectionMenuItems:
    .dbyt MenuItem::REMOVE_ICON, MenuItem::SEARCH, MenuItem::SHOW_INFO, 0

;; The menu items of the menu `View` with a check mark, words: two groups, each with a 0 behind it.
ViewMenuItems:
    .dbyt MenuItem::ICONS, MenuItem::TEXT, 0, MenuItem::BY_NAME, MenuItem::BY_DATE, MenuItem::BY_SIZE, MenuItem::BY_KIND
    .dbyt MenuItem::UNSORTED, 0

;; The menu items that can have a key: 30 words.
MenuKeyItems:
    .dbyt MenuItem::OPEN, MenuItem::SHOW_INFO, MenuItem::SEARCH, MenuItem::DELETE, MenuItem::NEW_FOLDER, MenuItem::CLOSE
    .dbyt MenuItem::CLOSE_WINDOW, MenuItem::BOTTOM_TO_TOP, MenuItem::SELECT_ALL, MenuItem::FILE_MASK, MenuItem::FORMAT
    .dbyt MenuItem::ICONS, MenuItem::TEXT, MenuItem::BY_NAME, MenuItem::BY_DATE, MenuItem::BY_SIZE, MenuItem::BY_KIND
    .dbyt MenuItem::UNSORTED, MenuItem::SIZE_TO_FIT, MenuItem::COLORS, MenuItem::INSTALL_ICON, MenuItem::INSTALL_PROGRAM
    .dbyt MenuItem::INSTALL_DEVICES, MenuItem::REMOVE_ICON, MenuItem::PREFERENCES, MenuItem::READ_SETTINGS
    .dbyt MenuItem::CONFIGURATION, MenuItem::SAVE_DESKTOP, MenuItem::PRINT_SCREEN, MenuItem::CACHE

;; The keys with Alternate for the resolutions from the ST's low one on, and a 0: words.
ResolutionKeys:
    .dbyt $7800, $7900, $7A00, $7C00, $7D00, $7B00, 0

;; Where <HandleKey> goes for the items in <MenuKeyItems>.
MenuKeyRoutines:
    Long HandleKey::InFileMenu ; <MenuItem::OPEN>
    Long HandleKey::InFileMenu ; <MenuItem::SHOW_INFO>
    Long HandleKey::InFileMenu ; <MenuItem::SEARCH>
    Long HandleKey::InFileMenu ; <MenuItem::DELETE>
    Long HandleKey::InFileMenu ; <MenuItem::NEW_FOLDER>
    Long HandleKey::InFileMenu ; <MenuItem::CLOSE>
    Long HandleKey::InFileMenu ; <MenuItem::CLOSE_WINDOW>
    Long HandleKey::InFileMenu ; <MenuItem::BOTTOM_TO_TOP>
    Long HandleKey::InFileMenu ; <MenuItem::SELECT_ALL>
    Long HandleKey::InFileMenu ; <MenuItem::FILE_MASK>
    Long HandleKey::InFileMenu ; <MenuItem::FORMAT>
    Long HandleKey::InViewMenu ; <MenuItem::ICONS>
    Long HandleKey::InViewMenu ; <MenuItem::TEXT>
    Long HandleKey::InViewMenu ; <MenuItem::BY_NAME>
    Long HandleKey::InViewMenu ; <MenuItem::BY_DATE>
    Long HandleKey::InViewMenu ; <MenuItem::BY_SIZE>
    Long HandleKey::InViewMenu ; <MenuItem::BY_KIND>
    Long HandleKey::InViewMenu ; <MenuItem::UNSORTED>
    Long HandleKey::InViewMenu ; <MenuItem::SIZE_TO_FIT>
    Long HandleKey::InViewMenu ; <MenuItem::COLORS>
    Long HandleKey::InOptionsMenu ; <MenuItem::INSTALL_ICON>
    Long HandleKey::InOptionsMenu ; <MenuItem::INSTALL_PROGRAM>
    Long HandleKey::InOptionsMenu ; <MenuItem::INSTALL_DEVICES>
    Long HandleKey::InOptionsMenu ; <MenuItem::REMOVE_ICON>
    Long HandleKey::InOptionsMenu ; <MenuItem::PREFERENCES>
    Long HandleKey::InOptionsMenu ; <MenuItem::READ_SETTINGS>
    Long HandleKey::InOptionsMenu ; <MenuItem::CONFIGURATION>
    Long HandleKey::InOptionsMenu ; <MenuItem::SAVE_DESKTOP>
    Long HandleKey::InOptionsMenu ; <MenuItem::PRINT_SCREEN>
    Long HandleKey::InOptionsMenu ; <MenuItem::CACHE>

;; Where <StepWindow> goes for each <ScrollStep>.
StepRoutines:
    Long StepWindow::PageUpOrDown ; <ScrollStep::PAGE_UP>
    Long StepWindow::PageUpOrDown ; <ScrollStep::PAGE_DOWN>
    Long StepWindow::OnRow ; <ScrollStep::ROW_UP>
    Long StepWindow::OnRow ; <ScrollStep::ROW_DOWN>
    Long StepWindow::PageLeftOrRight ; <ScrollStep::PAGE_LEFT>
    Long StepWindow::PageLeftOrRight ; <ScrollStep::PAGE_RIGHT>
    Long StepWindow::OnColumn ; <ScrollStep::COLUMN_LEFT>
    Long StepWindow::OnColumn ; <ScrollStep::COLUMN_RIGHT>

;; Where <ChooseOption> goes, from <MenuItem::INSTALL_ICON> on.
OptionsMenuRoutines:
    Long ChooseOption::OnInstallIcon ; <MenuItem::INSTALL_ICON>
    Long ChooseOption::OnInstallProgram ; <MenuItem::INSTALL_PROGRAM>
    Long ChooseOption::OnInstallDevices ; <MenuItem::INSTALL_DEVICES>
    Long ChooseOption::OnRemoveIcon ; <MenuItem::REMOVE_ICON>
    Long ChooseOption::OnLine ; 50
    Long ChooseOption::OnPreferences ; <MenuItem::PREFERENCES>
    Long ChooseOption::OnReadSettings ; <MenuItem::READ_SETTINGS>
    Long ChooseOption::OnConfiguration ; <MenuItem::CONFIGURATION>
    Long ChooseOption::OnLine ; 54
    Long ChooseOption::OnSaveDesktop ; <MenuItem::SAVE_DESKTOP>
    Long ChooseOption::OnPrintScreen ; <MenuItem::PRINT_SCREEN>
    Long ChooseOption::OnLine ; <MenuItem::LINE>
    Long ChooseOption::OnLine ; <MenuItem::BLITTER>
    Long ChooseOption::OnCache ; <MenuItem::CACHE>

;; Where <ChooseView> goes, from <MenuItem::ICONS> on.
ViewMenuRoutines:
    Long ChooseView::OnIcons ; <MenuItem::ICONS>
    Long ChooseView::OnText ; <MenuItem::TEXT>
    Long ChooseView::MarkChoice ; 35
    Long ChooseView::OnByName ; <MenuItem::BY_NAME>
    Long ChooseView::OnByDate ; <MenuItem::BY_DATE>
    Long ChooseView::OnBySize ; <MenuItem::BY_SIZE>
    Long ChooseView::OnByKind ; <MenuItem::BY_KIND>
    Long ChooseView::OnUnsorted ; <MenuItem::UNSORTED>
    Long ChooseView::MarkChoice ; 41
    Long ChooseView::OnSizeToFit ; <MenuItem::SIZE_TO_FIT>
    Long ChooseView::OnColors ; <MenuItem::COLORS>

;; Where <ChooseFileItem> goes, from <MenuItem::OPEN> on.
FileMenuRoutines:
    Long ChooseFileItem::OnOpen ; <MenuItem::OPEN>
    Long ChooseFileItem::OnShowInfo ; <MenuItem::SHOW_INFO>
    Long ChooseFileItem::OnSearch ; <MenuItem::SEARCH>
    Long ChooseFileItem::Return ; 21
    Long ChooseFileItem::OnDelete ; <MenuItem::DELETE>
    Long ChooseFileItem::Return ; 23
    Long ChooseFileItem::OnNewFolder ; <MenuItem::NEW_FOLDER>
    Long ChooseFileItem::OnClose ; <MenuItem::CLOSE>
    Long ChooseFileItem::OnCloseWindow ; <MenuItem::CLOSE_WINDOW>
    Long ChooseFileItem::OnBottomToTop ; <MenuItem::BOTTOM_TO_TOP>
    Long ChooseFileItem::OnSelectAll ; <MenuItem::SELECT_ALL>
    Long ChooseFileItem::OnFileMask ; <MenuItem::FILE_MASK>
    Long ChooseFileItem::Return ; 30
    Long ChooseFileItem::OnFormat ; <MenuItem::FORMAT>

;; Where <HandleMessage> goes, from <GemMessageKind::CLOSE> on.
MessageRoutines:
    Long HandleMessage::OnClose ; <GemMessageKind::CLOSE>
    Long HandleMessage::OnFullSize ; <GemMessageKind::FULL_SIZE>
    Long HandleMessage::OnStep ; <GemMessageKind::STEP>
    Long HandleMessage::OnSlideAcross ; <GemMessageKind::SLIDE_ACROSS>
    Long HandleMessage::OnSlideDown ; <GemMessageKind::SLIDE_DOWN>
    Long HandleMessage::OnSize ; <GemMessageKind::SIZE>
    Long HandleMessage::OnMove ; <GemMessageKind::MOVE>

;; Where <ConfigureDesktop> goes for the objects from <ConfigurationDialog::LEFT> on.
ConfigurationRoutines:
    Long ConfigureDesktop::MovePath ; <ConfigurationDialog::LEFT>
    Long ConfigureDesktop::WaitABit ; <ConfigurationDialog::PATH>
    Long ConfigureDesktop::MovePath ; <ConfigurationDialog::RIGHT>
    Long ConfigureDesktop::WaitABit ; <ConfigurationDialog::KEY>
    Long ConfigureDesktop::OnEarlierKey ; <ConfigurationDialog::EARLIER_KEY>
    Long ConfigureDesktop::OnLaterKey ; <ConfigurationDialog::LATER_KEY>
    Long ConfigureDesktop::WaitABit ; 18
    Long ConfigureDesktop::WaitABit ; 19
    Long ConfigureDesktop::WaitABit ; 20
    Long ConfigureDesktop::WaitABit ; <ConfigurationDialog::ITEM>
    Long ConfigureDesktop::OnEarlierItem ; <ConfigurationDialog::EARLIER_ITEM>
    Long ConfigureDesktop::OnLaterItem ; <ConfigurationDialog::LATER_ITEM>
    Long ConfigureDesktop::WaitABit ; <ConfigurationDialog::LETTER>
    Long ConfigureDesktop::OnClear ; <ConfigurationDialog::CLEAR>
    Long ConfigureDesktop::WaitABit ; <ConfigurationDialog::FREE_MEMORY>
    Long ConfigureDesktop::OnOk ; <ConfigurationDialog::OK>
    Long ConfigureDesktop::OnCancel ; <ConfigurationDialog::CANCEL>

;; What the end of a menu item with a key looks like.
MenuKeyFrame:
    .byte "[ ]", 0

;; The end of one without a key.
NoMenuKey:
    .byte "   ", 0

;; The path for the choice of a settings file, `C:\*.INF`.
SettingsPattern:
    .byte "C:\*.INF", 0

;; `A`, the drive that the dialog for formatting has when none is selected.
FirstDrive:
    .byte "A", 0, 0

;; `%W`, a word for <FormatText>.
NumberFormat:
    .byte "%W", 0

;; The end of a time from noon on: `pm`.
AfternoonText:
    .byte "pm", 0

;; The end of a time before noon: `am`.
MorningText:
    .byte "am", 0, 0

;; Where <OpenItem> goes for each <DesktopKind>, from <DesktopKind::DRIVE> on.
OpenRoutines:
    Long OpenItem::OnDrive ; <DesktopKind::DRIVE>
    Long OpenItem::NothingToOpen ; <DesktopKind::TRASH>
    Long OpenItem::NothingDone ; 7
    Long OpenItem::OnFile ; <DesktopKind::FILE>
    Long OpenItem::NothingDone ; 9
    Long OpenItem::NothingDone ; 10
    Long OpenItem::NothingToOpen ; <DesktopKind::PRINTER>
    Long OpenItem::OnFolder ; <DesktopKind::FOLDER>

;; The path for the search for an icon's file, `C:\*.*`.
LocatePattern:
    .byte "C:\*.*", 0, 0

;; Where <SetPreferences> goes for the resolutions from the ST's low one on.
ResolutionRoutines:
    Long SetPreferences::Resolution1 ; 1
    Long SetPreferences::Resolution2 ; 2
    Long SetPreferences::Resolution3 ; 3
    Long SetPreferences::Resolution4 ; 4
    Long SetPreferences::Resolution5 ; 5
    Long SetPreferences::Resolution6 ; 6

;; The name of the folder above another one, `..`.
ParentFolder:
    .byte "..", 0, 0

;; Where <StartFile> goes for each <ProgramKind>, from <ProgramKind::USES_GEM> on.
StartRoutines:
    Long StartFile::OnGem ; <ProgramKind::USES_GEM>
    Long StartFile::OnDocument ; <ProgramKind::DOCUMENT>
    Long StartFile::OnTosParameters ; <ProgramKind::TOS_PARAMETERS>
    Long StartFile::OnTos ; <ProgramKind::TOS>
    Long StartFile::WrongKind ; 5
    Long StartFile::WrongKind ; 6
    Long StartFile::OnGem ; 7
    Long StartFile::WrongKind ; 8
    Long StartFile::WrongKind ; 9
    Long StartFile::OnGemParameters ; <ProgramKind::GEM_PARAMETERS>

;; The keys that <AskForMore> knows, longs, and behind them the addresses of the parts for them.
ViewerKeys:
    Long 3
    Long 4
    Long $D
    Long $11
    Long $13
    Long $20
    Long $44
    Long $51
    Long $64
    Long $71
    Long 0

    Long AskForMore::Stop
    Long AskForMore::HalfPage
    Long AskForMore::OneLine
    Long AskForMore::Resume
    Long AskForMore::Pause
    Long AskForMore::WholePage
    Long AskForMore::HalfPage
    Long AskForMore::Stop
    Long AskForMore::HalfPage
    Long AskForMore::Stop
    Long AskForMore::TestUndo

;; The start of a line.
LineStart:
    .byte RETURN, 0

;; What clears the line.
ClearLine:
    .byte RETURN, ESCAPE, "K", RETURN, 0, 0

;; `-More-`, after a page of text.
MoreText:
    .byte "-More-", 0, 0

;; `-End of file-`.
EndOfFileText:
    .byte "-End of file-", 0

;; `Cartridge`. Nothing uses it.
CartridgeText:
    .byte "Cartridge", 0

;; The title of <DesktopTree::COPY> while files are copied.
CopiesText:
    .byte "COPY FILE(S)", 0, 0

;; The title while files are deleted.
DeletesText:
    .byte "DELETE FILE(S)", 0, 0

;; The title of <DesktopTree::FILE> for a file.
FileInfoText:
    .byte "FILE INFORMATION", 0, 0

;; The title for a folder.
FolderInfoText:
    .byte "FOLDER INFORMATION", 0, 0

;; The title of <DesktopTree::COPY> while files are moved.
MovesText:
    .byte "MOVE FILE(S)", 0, 0

;; A file that is shown can't be read.
ReadErrorText:
    .byte "-File read error-", 0

;; `Can't open `. Nothing uses it.
CannotOpenText:
    .byte "Can't open ", 0

;; `Not enough memory`. Nothing uses it.
NotEnoughMemoryText:
    .byte "Not enough memory", 0

;; The menu item for the 68030's caches.
CacheText:
    .byte "  Cache                   [ ]", 0

;; The menu item for the blitter.
BlitterText:
    .byte "  Blitter                 [ ]", 0

;; The title of <DesktopTree::CONFLICT> for a name that exists.
ConflictText:
    .byte "NAME CONFLICT!", 0, 0

;; The title when Alternate was held.
NewNameText:
    .byte "RENAME DESTINATION ITEM", 0

;; The title of <DesktopTree::COPY> while files are copied with Alternate held.
CopiesAndRenamesText:
    .byte "COPY AND RENAME ITEM(S)", 0

;; The title while files are moved with Alternate held.
MovesAndRenamesText:
    .byte "MOVE AND RENAME ITEM(S)", 0

;; The information line of a window with one item.
OneItemText:
    .byte " %L bytes used in %W item.", 0, 0

;; The information line with some selected items.
SelectedItemsText:
    .byte " %L bytes used in %W selected items.", 0, 0

;; The information line with one selected item.
SelectedItemText:
    .byte " %L bytes used in %W selected item.", 0

;; The information line of a window with another number of items.
ItemsText:
    .byte " %L bytes used in %W items.", 0

;; The text of a new icon for a drive.
DriveText:
    .byte "DEVICE", 0, 0

;; The title for the choice of a settings file.
SettingsTitle:
    .byte "Select an INF File", 0, 0

;; The title for the search for an icon's file.
LocateTitle:
    .byte "Locate item", 0

;; The pattern `*.*`.
AllFilesPattern:
    .byte "*.*", 0

;; The end of a folder's path, and the path of a drive's root: `\` alone.
FolderEnd:
    .byte "\", 0

;; All files of the current folder: `.\*.*`.
CurrentFiles:
    .byte ".\*.*", 0

;; The folder above the current one: `.\..`.
CurrentParent:
    .byte ".\..", 0, 0

;; All files of a drive's root: `A:\*.*`.
DrivePattern:
    .byte "A:\*.*", 0, 0

;; All files of a folder, behind its path: `\*.*`.
FolderFiles:
    .byte "\*.*", 0, 0

;; The document pattern of a program without documents: `*.`.
KindPattern:
    .byte "*.", 0, 0

;; An empty text.
NoLabel:
    .byte 0, 0

;; The name DESKTOP.INF.
DesktopFileName:
    .byte "DESKTOP.INF", 0

;; The path of the settings file. <SettingsFile> + 3 is its name alone.
SettingsFile:
    .byte "C:\NEWDESK.INF", 0, 0

;; The path of the file with other icons.
IconFile:
    .byte "C:\DESKICON.RSC", 0

;; The end of a line.
LineEnd3:
    .byte LINE_FEED, RETURN, 0, 0

;; Where <RunNewDesktop> goes for each <SortOrder>.
MenuKindRoutines:
    Long RunNewDesktop::OnName ; <SortOrder::NAME>
    Long RunNewDesktop::OnDate ; <SortOrder::DATE>
    Long RunNewDesktop::OnBytes ; <SortOrder::BYTES>
    Long RunNewDesktop::OnKind ; <SortOrder::KIND>
    Long RunNewDesktop::OnNone ; <SortOrder::NONE>

;; The letters of the settings' lines with paths, longs, and behind them where <RenamePaths> goes for each.
PathLetters:
    Long 'F'
    Long 'G'
    Long 'P'
    Long 'V'
    Long 'X'
    Long 'Y'
    Long 0

    Long RenamePaths::Program
    Long RenamePaths::Program
    Long RenamePaths::Program
    Long RenamePaths::IconWithPath
    Long RenamePaths::IconWithPath
    Long RenamePaths::Program
    Long RenamePaths::OtherLine

;; The place and the size that every window has at first, a <Rectangle>.
FirstWindowArea:
    .dbyt $96, $96, $96, $96

;; The object that all items of a window are in.
WindowRoot:
    .dbyt $FFFF, $FFFF, $FFFF ; no other objects
    .dbyt ObjectKind::BOX, 0, 0
    Long $F0
    .dbyt 0, 0, 0, 0
