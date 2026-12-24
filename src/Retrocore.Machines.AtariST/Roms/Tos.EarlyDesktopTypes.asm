; retrocore: style=strict
;; TOS 1.00 AND 1.02: WHAT THE DESKTOP WORKS WITH
;;
;; Later versions keep more files and icons, and lay this memory out in another way: Tos.Types.asm has theirs. Tos.asm
;; describes the system as a whole.

.if TOS_VERSION < $102

;; How much further from the start <DesktopData::FOLDERS> and what follows it are in TOS 1.00 than in TOS 1.02: 400
;; <ListedFile> records.
MORE_FILE_BYTES = 400 * 40

;; The same for <DesktopData::SEARCHES> and what follows it, as <DesktopData::COPY_BYTES> is a word less.
MORE_BYTES = MORE_FILE_BYTES - 2

.else

;; How much further from the start <DesktopData::FOLDERS> and what follows it are in TOS 1.00.
MORE_FILE_BYTES = 0

;; The same for <DesktopData::SEARCHES> and what follows it.
MORE_BYTES = 0

.endif

;; What the Desktop works with. <DesktopState> has its address.
.enum DesktopData
    .if TOS_VERSION < $102
    ;; The <ListedFile> records themselves, 400 of them.
    FILES = 0
    ;; The first of those that aren't used: a long.
    FREE_FILE = $3E80
    .else
    ;; The first of the records at <ListedFiles> that aren't used: a long.
    FREE_FILE = 0
    .endif
    ;; The records for directories.
    FOLDERS = 4 + MORE_FILE_BYTES
    ;; The first of those that aren't used: a long.
    FREE_FOLDER = $2C0 + MORE_FILE_BYTES
    ;; The first of those that are used: a long.
    USED_FOLDER = $2C4 + MORE_FILE_BYTES
    ;; Room for 122 bytes, whose address is kept, but which nothing uses.
    SPARE = $2C8 + MORE_FILE_BYTES
    ;; The address of <DesktopData::SPARE>: a long.
    SPARE_ADDRESS = $342 + MORE_FILE_BYTES
    ;; What `Fsfirst` has found for a window.
    FOUND = $346 + MORE_FILE_BYTES
    ;; The address of <DesktopData::FOUND>: a long.
    FOUND_ADDRESS = $3C6 + MORE_FILE_BYTES
    ;; How many windows are open: a word.
    WINDOW_COUNT = $3CA + MORE_FILE_BYTES
    ;; The icon of each of the <DesktopData::ITEMS>.
    ICONS = $3CC + MORE_FILE_BYTES
    ;; The number of each one's icon, <IconNumber>: 128 words.
    ICON_NUMBERS = $14CC + MORE_FILE_BYTES
    ;; In place of the icons, the files' lines of text, which <DrawFileText> draws.
    TEXT_LINES = $15CC + MORE_FILE_BYTES
    ;; How many points the outline of a file has in a window: a word.
    OUTLINE_POINTS = $19CC + MORE_FILE_BYTES
    ;; The address of these points: a long.
    OUTLINE = $19CE + MORE_FILE_BYTES
    ;; 0 when the windows show icons, and 1 when they show text: a word.
    SHOWS_TEXT = $19D2 + MORE_FILE_BYTES
    ;; The width of a file in a window: a word.
    FILE_WIDTH = $19D4 + MORE_FILE_BYTES
    ;; The height of a file in a window: a word.
    FILE_HEIGHT = $19D6 + MORE_FILE_BYTES
    ;; What is free to the left of it: a word.
    FILE_GAP_X = $19D8 + MORE_FILE_BYTES
    ;; What is free above it: a word.
    FILE_GAP_Y = $19DA + MORE_FILE_BYTES
    ;; The width of a column in a window: a word.
    COLUMN_WIDTH = $19DC + MORE_FILE_BYTES
    ;; The height of a row in a window: a word.
    ROW_HEIGHT = $19DE + MORE_FILE_BYTES
    ;; How many columns fit into the largest window: a word.
    COLUMNS_ACROSS = $19E0 + MORE_FILE_BYTES
    ;; How the files are sorted, <SortOrder>: a word.
    SORT_ORDER = $19E2 + MORE_FILE_BYTES
    ;; The path of the file that is copied, moved or deleted, 128 bytes.
    SOURCE_PATH = $19E4 + MORE_FILE_BYTES
    ;; The path that it goes to, 128 bytes.
    TARGET_PATH = $1A64 + MORE_FILE_BYTES
    ;; The memory that files are copied through: a long.
    COPY_BUFFER = $1AE4 + MORE_FILE_BYTES
    ;; The size of this memory: a long, or in TOS 1.00 a word.
    COPY_BYTES = $1AE8 + MORE_FILE_BYTES
    ;; What `Fsfirst` keeps for each depth of directories.
    SEARCHES = $1AEC + MORE_BYTES
    ;; How many files are counted, or left: a long.
    FILE_COUNT = $1C78 + MORE_BYTES
    ;; How many folders are counted, or left: a long.
    FOLDER_COUNT = $1C7C + MORE_BYTES
    ;; The bytes of the files that are counted: a long.
    BYTE_COUNT = $1C80 + MORE_BYTES
    ;; A path or a line of text, 128 bytes.
    TEXT = $1C84 + MORE_BYTES
    ;; The places of the dragged icons, two words for each, on the screen, and while the mouse moves them as distances
    ;; from the corner of the area around them: 60 of them.
    DRAGGED = $1D04 + MORE_BYTES
    ;; The message that has come.
    MESSAGE = $1DF4 + MORE_BYTES
    ;; The address of <DesktopData::MESSAGE>: a long.
    MESSAGE_ADDRESS = $1E04 + MORE_BYTES
    ;; The desktop: the screen without the menu bar.
    AREA = $1E08 + MORE_BYTES
    ;; The part of the largest window that shows files.
    FULL_AREA = $1E10 + MORE_BYTES
    ;; The program to start, 128 bytes.
    PROGRAM = $1E18 + MORE_BYTES
    ;; The address of <DesktopData::PROGRAM>: a long.
    PROGRAM_ADDRESS = $1E98 + MORE_BYTES
    ;; The command line for it: the number of its characters, and then these, 128 bytes.
    COMMAND = $1E9C + MORE_BYTES
    ;; The address of <DesktopData::COMMAND>: a long.
    COMMAND_ADDRESS = $1F1C + MORE_BYTES
    ;; Room for 36 bytes, whose address is kept, but which nothing uses.
    SPARE_TEXT = $1F20 + MORE_BYTES
    ;; The address of <DesktopData::SPARE_TEXT>: a long.
    SPARE_TEXT_ADDRESS = $1F44 + MORE_BYTES
    ;; Room for 36 more.
    OTHER_SPARE_TEXT = $1F48 + MORE_BYTES
    ;; The address of <DesktopData::OTHER_SPARE_TEXT>: a long.
    OTHER_SPARE_ADDRESS = $1F6C + MORE_BYTES
    ;; The address of a text of the resource, or of <DesktopBuffer> when it is filled in: a long.
    MESSAGE_TEXT = $1F70 + MORE_BYTES
    ;; The addresses of the dialogs, <DesktopDialog>: the menu, a long, and those that follow.
    MENU_TREE = $1F74 + MORE_BYTES
    ;; <DesktopDialog::FILE>.
    FILE_TREE = $1F78 + MORE_BYTES
    ;; <DesktopDialog::DISK>.
    DISK_TREE = $1F7C + MORE_BYTES
    ;; <DesktopDialog::FOLDER_INFO>.
    FOLDER_INFO_TREE = $1F80 + MORE_BYTES
    ;; <DesktopDialog::ABOUT>.
    ABOUT_TREE = $1F84 + MORE_BYTES
    ;; <DesktopDialog::TRASH>.
    TRASH_TREE = $1F88 + MORE_BYTES
    ;; <DesktopDialog::OPEN>.
    OPEN_TREE = $1F8C + MORE_BYTES
    ;; <DesktopDialog::INSTALL_DRIVE>.
    DRIVE_TREE = $1F90 + MORE_BYTES
    ;; <DesktopDialog::INSTALL_PROGRAM>.
    PROGRAM_TREE = $1F94 + MORE_BYTES
    ;; <DesktopDialog::COPY>.
    COPY_TREE = $1F98 + MORE_BYTES
    ;; <DesktopDialog::DELETE>.
    DELETE_TREE = $1F9C + MORE_BYTES
    ;; <DesktopDialog::CONFLICT>.
    CONFLICT_TREE = $1FA0 + MORE_BYTES
    ;; <DesktopDialog::NEW_FOLDER>.
    FOLDER_TREE = $1FA4 + MORE_BYTES
    ;; <DesktopDialog::PREFERENCES>.
    PREFERENCES_TREE = $1FA8 + MORE_BYTES
    ;; The object that contains the selected icons: 1 for the desktop, 2 to 5 for a window. A word.
    ROOT = $1FAC + MORE_BYTES
    ;; The AES's number of the window with the selected icons, or 0 for the desktop: a word.
    WINDOW = $1FAE + MORE_BYTES
    ;; The window that was clicked last or came to the top, or 0 for the desktop: a word.
    CLICKED_WINDOW = $1FB0 + MORE_BYTES
    ;; The menu's object with the check mark, <MenuItem::ICONS> or <MenuItem::TEXT>: a word.
    VIEW_CHOICE = $1FB2 + MORE_BYTES
    ;; The menu's object with the check mark, <MenuItem::BY_NAME> to <MenuItem::BY_KIND>: a word.
    SORT_CHOICE = $1FB4 + MORE_BYTES
    ;; Not 0 to ask before files are copied: a word.
    ASKS_TO_COPY = $1FB6 + MORE_BYTES
    ;; Not 0 to ask before files are deleted: a word.
    ASKS_TO_DELETE = $1FB8 + MORE_BYTES
    ;; From TOS 1.02 on, not 0 when the menu's `Blitter` is checked. In TOS 1.00 it is how fast a double click has to
    ;; be, 0 to 4: a word.
    BLITTER_OR_CLICKS = $1FBA + MORE_BYTES
    ;; The distance between the desktop's icons: a word.
    GRID_WIDTH = $1FBC + MORE_BYTES
    ;; The distance between their rows: a word.
    GRID_HEIGHT = $1FBE + MORE_BYTES
    ;; The number of points of <DesktopData::ICON_OUTLINE>, 9: a word.
    ICON_OUTLINE_POINTS = $1FC0 + MORE_BYTES
    ;; The number of points of <DesktopData::TEXT_OUTLINE>, 5: a word.
    TEXT_OUTLINE_POINTS = $1FC2 + MORE_BYTES
    ;; The outline of an icon that is dragged, 9 points of two words each.
    ICON_OUTLINE = $1FC4 + MORE_BYTES
    ;; The outline of a line of text that is dragged, 5 points.
    TEXT_OUTLINE = $1FE8 + MORE_BYTES
    ;; The width of an icon with its name: a word.
    ICON_WIDTH = $200C + MORE_BYTES
    ;; The height of an icon with its name: a word.
    ICON_HEIGHT = $200E + MORE_BYTES
    ;; The text of DESKTOP.INF, 2,048 bytes. When it is written, it starts with 128 bytes for other programs.
    SETTINGS = $2010 + MORE_BYTES
    ;; Its length: a word.
    SETTINGS_BYTES = $2810 + MORE_BYTES
    ;; The names and patterns of the <DesktopData::INSTALLED>, 2,048 bytes.
    NAMES = $2812 + MORE_BYTES
    ;; The first free byte of <DesktopData::NAMES>: a long.
    NAMES_ADDRESS = $3012 + MORE_BYTES
    ;; The records for icons and programs.
    INSTALLED = $3016 + MORE_BYTES
    ;; The first of those that aren't used: a long.
    FREE_INSTALLED = $3396 + MORE_BYTES
    ;; The first of those that are used: a long.
    FIRST_INSTALLED = $339A + MORE_BYTES
    ;; The icons, by <IconNumber>, with which a click is compared.
    PICTURES = $339E + MORE_BYTES
    ;; The icons, of which each item gets a copy.
    FILE_PICTURES = $346A + MORE_BYTES
    ;; For each picture of the resource, its place among the masks when it is one, or -1: 12 words.
    MASK_PLACES = $3536 + MORE_BYTES
    ;; The settings that go into DESKTOP.INF: the order, <SortOrder>, a word.
    SAVED_SORT = $354E + MORE_BYTES
    ;; <DesktopData::SHOWS_TEXT>: a word.
    SAVED_VIEW = $3550 + MORE_BYTES
    ;; <DesktopData::ASKS_TO_COPY>: a word.
    SAVED_ASKS_TO_COPY = $3552 + MORE_BYTES
    ;; <DesktopData::ASKS_TO_DELETE>: a word.
    SAVED_ASKS_TO_DELETE = $3554 + MORE_BYTES
    ;; <DesktopData::BLITTER_OR_CLICKS>: a word.
    SAVED_BLITTER_OR_CLICKS = $3556 + MORE_BYTES
    ;; <NextResolution> less 1: a word.
    SAVED_RESOLUTION = $3558 + MORE_BYTES
    ;; The windows, from the lowest to the top.
    SAVED_WINDOWS = $355A + MORE_BYTES
    ;; The address of the memory for the icons' pictures: a long.
    PICTURE_MEMORY = $377A + MORE_BYTES
    ;; The address of the memory for their masks: a long.
    MASK_MEMORY = $377E + MORE_BYTES
    ;; The address of <DesktopData::ITEMS>: a long.
    ITEMS_ADDRESS = $3782 + MORE_BYTES
    ;; The number of files as text: room for 3 digits and a 0.
    FILES_TEXT = $3786 + MORE_BYTES
    ;; The number of folders as text, 4 bytes.
    FOLDERS_TEXT = $378A + MORE_BYTES
    ;; The object with the number of files in the dialog that is shown: a word.
    FILES_FIELD = $378E + MORE_BYTES
    ;; The object with the number of folders: a word.
    FOLDERS_FIELD = $3790 + MORE_BYTES
    ;; The button to go on: a word.
    OK_BUTTON = $3792 + MORE_BYTES
    ;; The button to give up: a word.
    CANCEL_BUTTON = $3794 + MORE_BYTES
    ;; Not 0 when a dialog shows what is being done: a word.
    SHOWS_PROGRESS = $3796 + MORE_BYTES
    ;; Not 0 when the dialog with the numbers of the files or that about two files of the same name has been shown: a
    ;; word.
    SHOWED_CONFLICT = $3798 + MORE_BYTES
    ;; The name of the file that is copied, as a dialog shows it: 13 bytes.
    OLD_NAME = $379A + MORE_BYTES
    ;; The name that was typed in for a copy, 13 bytes.
    NEW_NAME = $37A7 + MORE_BYTES
    ;; A name with its point, 13 bytes.
    PLAIN_NAME = $37B4 + MORE_BYTES
    ;; What stands behind the last `\` of a path, 13 bytes.
    LAST_NAME = $37C1 + MORE_BYTES
    ;; The name that <GetProgramName> has copied, 16 bytes.
    PROGRAM_NAME = $37CE + MORE_BYTES
    ;; The addresses of the <ListedFile> records while they are sorted: 400 longs.
    SORTED = $37DE + MORE_BYTES
    ;; What is on the desktop and in the windows, as a tree: the root, the desktop, four windows, and 127 icons or lines
    ;; of text.
    ITEMS = $3E1E + MORE_BYTES
    ;; The size.
    SIZE = $4A96 + MORE_BYTES
.endenum

;; The texts of the Desktop's resource, by their numbers.
.enum DesktopText
    ;; A window's information line: the bytes and the number of files.
    WINDOW_INFO = 0
    ;; `TYPE`, the name of the routine that shows a document, which <KeepProgramToRun> gets.
    TYPE = 1
    ;; `PRINT`, the name of the one that prints it, which <KeepProgramToRun> gets.
    PRINT = 2
    ;; `FORMAT`, the name of the one that formats a disk, which <KeepProgramToRun> gets.
    FORMAT = 3
    ;; `DISKCOPY`, the name of the one that copies a disk, which <KeepProgramToRun> gets.
    DISKCOPY = 4
    ;; A space.
    SPACE = 5
    ;; An alert: the document can be shown or printed.
    DOCUMENT = 6
    ;; An alert: there is no window left.
    NO_WINDOW = 7
    ;; An alert: the trash can can't be opened.
    OPENS_TRASH = 8
    ;; An alert: formatting erases the disk.
    ERASES_DISK = 9
    ;; An alert: files go to a disk, a folder, or the free part of a window.
    NO_TARGET = $A
    ;; An alert: an icon can't be put on another.
    ON_ICON = $B
    ;; An alert: a disk can't go to the trash.
    DISK_TO_TRASH = $C
    ;; An alert: copying a disk erases the other.
    COPIES_DISK = $D
    ;; An alert: a file can't be put on the desktop.
    FILE_TO_DESKTOP = $E
    ;; An alert: the desktop's icons can't go into a window.
    TRASH_TO_WINDOW = $F
    ;; An alert: a folder can't have this name.
    BAD_FOLDER_NAME = $10
    ;; An alert: the disk has no room.
    DISK_FULL = $11
    ;; An alert: there is a file of this name.
    SAME_NAME = $12
    ;; An alert: the folders are too deep.
    TOO_DEEP = $13
    ;; An alert: files can't be copied to the cartridge or from it.
    TO_CARTRIDGE = $14
    ;; A space.
    OTHER_SPACE = $15
    ;; An alert: the copy makes no sense.
    BAD_COPY = $16
.endenum

;; The dialogs of the Desktop's resource, by their numbers.
.enum DesktopDialog
    ;; The menu bar, <MenuItem>.
    MENU = 0
    ;; What is known of a file, <FileDialog>.
    FILE = 1
    ;; What is known of a disk, <DiskDialog>.
    DISK = 2
    ;; What is known of a folder, <FolderInfoDialog>.
    FOLDER_INFO = 3
    ;; About the Desktop, <AboutDialog>.
    ABOUT = 4
    ;; About the trash can.
    TRASH = 5
    ;; The parameters for a program, <OpenDialog>.
    OPEN = 6
    ;; An icon for a drive, <DriveDialog>.
    INSTALL_DRIVE = 7
    ;; A program for documents, <ProgramDialog>.
    INSTALL_PROGRAM = 8
    ;; Copying files, <CopyDialog>.
    COPY = 9
    ;; Deleting files, <CopyDialog>.
    DELETE = $A
    ;; Two files of the same name, <ConflictDialog>.
    CONFLICT = $B
    ;; A folder's name, <FolderDialog>.
    NEW_FOLDER = $C
    ;; The settings, <PreferencesDialog>.
    PREFERENCES = $D
.endenum

;; The objects of the menu bar, <DesktopDialog::MENU>.
.enum MenuItem
    ;; `Desk`.
    DESK = 3
    ;; `File`.
    FILE = 4
    ;; `View`.
    VIEW = 5
    ;; `Options`.
    OPTIONS = 6
    ;; `Desktop Info...`.
    DESKTOP_INFO = 9
    ;; `Open`.
    OPEN = $12
    ;; `Show Info...`.
    SHOW_INFO = $13
    ;; `New Folder...`.
    NEW_FOLDER = $15
    ;; `Close`.
    CLOSE = $16
    ;; `Close Window`.
    CLOSE_WINDOW = $17
    ;; `Format...`.
    FORMAT = $19
    ;; A line that isn't in the menu.
    UNUSED = $1A
    ;; `Show as Icons`.
    ICONS = $1D
    ;; `Show as Text`.
    TEXT = $1E
    ;; `Sort by Name`.
    BY_NAME = $20
    ;; `Sort by Date`.
    BY_DATE = $21
    ;; `Sort by Size`.
    BY_SIZE = $22
    ;; `Sort by Type`.
    BY_KIND = $23
    ;; `Install Disk Drive...`.
    INSTALL_DRIVE = $25
    ;; `Install Application...`.
    INSTALL_PROGRAM = $26
    ;; `Set Preferences...`.
    PREFERENCES = $28
    ;; `Save Desktop`.
    SAVE_DESKTOP = $29
    ;; `Print Screen`.
    PRINT_SCREEN = $2A
    ;; From TOS 1.02 on, a line of `-`, above `Blitter`.
    LINE = $2B
    ;; From TOS 1.02 on, `Blitter`.
    BLITTER = $2C
.endenum

;; The objects of <DesktopDialog::FILE>.
.enum FileDialog
    ;; The name.
    NAME = 2
    ;; The size.
    BYTES = 3
    ;; The date.
    DATE = 4
    ;; The time.
    TIME = 5
    ;; `Read/Write`.
    READ_WRITE = 8
    ;; `Read-Only`.
    READ_ONLY = 9
    ;; `OK`.
    OK = $A
    ;; `Cancel`.
    CANCEL = $B
.endenum

;; The objects of <DesktopDialog::DISK>.
.enum DiskDialog
    ;; The drive's letter.
    DRIVE = 2
    ;; The disk's name.
    LABEL = 3
    ;; The number of folders.
    FOLDERS = 4
    ;; The number of files.
    FILES = 5
    ;; The bytes used.
    USED = 6
    ;; The bytes that are free.
    FREE = 7
    ;; `OK`.
    OK = 8
.endenum

;; The objects of <DesktopDialog::FOLDER_INFO>.
.enum FolderInfoDialog
    ;; The name.
    NAME = 2
    ;; The date.
    DATE = 3
    ;; The time.
    TIME = 4
    ;; The number of folders in it.
    FOLDERS = 5
    ;; The number of files in it.
    FILES = 6
    ;; The size of these.
    BYTES = 7
    ;; `OK`.
    OK = 8
.endenum

;; The objects of <DesktopDialog::ABOUT>.
.enum AboutDialog
    ;; Atari's emblem.
    EMBLEM = 1
    ;; `OK`.
    OK = $B
.endenum

;; The objects of <DesktopDialog::OPEN>.
.enum OpenDialog
    ;; The program's name.
    NAME = 2
    ;; The parameters.
    PARAMETERS = 3
    ;; `OK`.
    OK = 4
    ;; `Cancel`.
    CANCEL = 5
.endenum

;; The objects of <DesktopDialog::INSTALL_DRIVE>.
.enum DriveDialog
    ;; The drive's letter.
    LETTER = 2
    ;; The icon's label.
    NAME = 3
    ;; `Install`.
    INSTALL = 8
    ;; `Remove`.
    REMOVE = 9
    ;; `Cancel`.
    CANCEL = $A
.endenum

;; The objects of <DesktopDialog::INSTALL_PROGRAM>.
.enum ProgramDialog
    ;; The program's name.
    NAME = 2
    ;; The kind of its documents, what follows the point in their names.
    DOCUMENTS = 3
    ;; `GEM`.
    USES_GEM = 6
    ;; `TOS`.
    TOS = 7
    ;; `TOS-takes parameters`.
    PARAMETERS = 8
    ;; `OK`.
    OK = 9
    ;; `Cancel`.
    CANCEL = $A
.endenum

;; The objects of <DesktopDialog::COPY> and <DesktopDialog::DELETE>.
.enum CopyDialog
    ;; The number of folders left.
    FOLDERS = 2
    ;; The number of files left.
    FILES = 3
    ;; `OK`.
    OK = 4
    ;; `Cancel`.
    CANCEL = 5
.endenum

;; The objects of <DesktopDialog::CONFLICT>.
.enum ConflictDialog
    ;; The file's name.
    NAME = 2
    ;; The name for the copy.
    NEW_NAME = 3
    ;; `OK`.
    COPY = 4
    ;; `Cancel`.
    QUIT = 5
.endenum

;; The objects of <DesktopDialog::NEW_FOLDER>.
.enum FolderDialog
    ;; The name.
    NAME = 2
    ;; `OK`.
    OK = 3
    ;; `Cancel`.
    CANCEL = 4
.endenum

;; The objects of <DesktopDialog::PREFERENCES>.
.enum PreferencesDialog
    ;; `Yes`, to ask before files are deleted.
    ASK_TO_DELETE = 4
    ;; `No`.
    DELETE_UNASKED = 5
    ;; `Yes`, to ask before files are copied.
    ASK_TO_COPY = 8
    ;; `No`.
    COPY_UNASKED = 9
    ;; `OK`.
    OK = $11
    ;; `Cancel`.
    CANCEL = $12
    ;; `Low`.
    LOW = $15
    ;; `Medium`.
    MEDIUM = $16
    ;; `High`.
    HIGH = $17
.endenum

;; The objects of the dialog that formats or copies a disk.
.enum FormatDialog
    ;; The drive's letter.
    DRIVE = 2
    ;; The disk's name.
    LABEL = 3
    ;; The box with the next ones.
    CHOICES = 5
    ;; `Single Sided`.
    SINGLE = 7
    ;; `Double Sided`.
    DOUBLE = 8
    ;; `EXIT`.
    EXIT = 9
    ;; `FORMAT`.
    FORMAT = $A
.endenum

;; The objects of the dialog that copies a disk, which come after <COPY_DIALOG> in the same tree.
.enum DiskCopyDialog
    ;; The letter of the drive to copy from.
    SOURCE = 2
    ;; That of the drive to copy to.
    TARGET = 3
    ;; `EXIT`.
    EXIT = 4
    ;; `COPY`.
    COPY = 5
.endenum

;; The objects that are shown while a disk is formatted or copied, which come after <WORKING_DIALOG> in the same tree.
;; The labels and the frame of the source are part of the tree only while a disk is copied.
.enum WorkingDialog
    ;; The label at the top.
    TITLE = 1
    ;; The frame of the bar for the disk that is written.
    TARGET_FRAME = 3
    ;; The bar in it, a tree of its own.
    TARGET_BAR = 4
    ;; The frame of the bar for the disk that is read.
    SOURCE_FRAME = 5
    ;; `DESTINATION DRIVE`.
    TARGET_LABEL = 6
    ;; `SOURCE DRIVE`.
    SOURCE_LABEL = 7
    ;; The bar in the source's frame, a tree of its own.
    SOURCE_BAR = 8
.endenum

;; The texts of the dialogs for disks, <EditedText> records at <DiskTexts>.
.enum DiskText
    ;; The letter of the drive to format.
    DRIVE = 0
    ;; The disk's name.
    LABEL = 1
    ;; The letter of the drive to copy from.
    SOURCE = 2
    ;; That of the drive to copy to.
    TARGET = 3
.endenum
