; retrocore: style=strict
;; TOS 2.05 AND 2.06: THE DESKTOP'S TYPES
;;
;; The records of the Desktop of TOS 2.05 and 2.06, what is in its resource, and the numbers that it uses.

;; The trees of the Desktop's resource.
.enum DesktopTree
    ;; The menu bar with its menus.
    MENU = 0
    ;; What is known of a file or a folder.
    FILE = 1
    ;; What is known of a disk.
    DISK = 2
    ;; About the Desktop.
    ABOUT = 3
    ;; The parameters for a program.
    OPEN = 4
    ;; An icon on the desktop.
    ICON = 5
    ;; How a program is started, and its documents.
    PROGRAM = 6
    ;; The name for a new folder.
    NEW_FOLDER = 7
    ;; The Desktop's choices.
    PREFERENCES = 8
    ;; Formatting and copying floppy disks.
    FORMAT = 9
    ;; The icons that the Desktop uses when there is no DESKICON.RSC, not a dialog.
    ICONS = $A
    ;; The file that is printed.
    PRINT = $B
    ;; The desktop, with an object for each icon.
    DESKTOP = $C
    ;; The background of the desktop and of the windows.
    COLORS = $D
    ;; The pattern that a window's files have to fit.
    FILE_MASK = $E
    ;; A program and its command line.
    COMMAND = $F
    ;; A line of text for a file, whose record the windows' lines get.
    TEXT_LINE = $10
    ;; An item of the same name is there already.
    CONFLICT = $11
    ;; What is copied, moved or deleted.
    COPY = $12
    ;; An icon for some files or folders.
    WINDOW_ICON = $13
    ;; The first page of the help.
    HELP = $14
    ;; The second page.
    MORE_HELP = $15
    ;; The file to look for.
    SEARCH = $16
    ;; The keys and what programs are started with.
    CONFIGURATION = $17
.endenum

;; The objects of <DesktopTree::MENU>. The first four are the titles, and the others the lines of the menus.
.enum MenuItem
    ;; `Desk`.
    DESK = 3
    ;; `File`.
    FILE = 4
    ;; `View`.
    VIEW = 5
    ;; `Options`.
    OPTIONS = 6
    ;; `Desktop Info`.
    DESKTOP_INFO = 9
    ;; `Open`.
    OPEN = $12
    ;; `Show Information`.
    SHOW_INFO = $13
    ;; `Search`.
    SEARCH = $14
    ;; `Delete Item`.
    DELETE = $16
    ;; `Create Folder`.
    NEW_FOLDER = $18
    ;; `Close Directory`.
    CLOSE = $19
    ;; `Close Top Window`.
    CLOSE_WINDOW = $1A
    ;; `Bottom to Top`.
    BOTTOM_TO_TOP = $1B
    ;; `Select All Items`.
    SELECT_ALL = $1C
    ;; `Set File Mask`.
    FILE_MASK = $1D
    ;; `Format Floppy Disk`.
    FORMAT = $1F
    ;; `Show as Icons`.
    ICONS = $21
    ;; `Show as Text`.
    TEXT = $22
    ;; `Sort by Name`.
    BY_NAME = $24
    ;; `Sort by Date`.
    BY_DATE = $25
    ;; `Sort by Size`.
    BY_SIZE = $26
    ;; `Sort by Type`.
    BY_KIND = $27
    ;; `No sort`.
    UNSORTED = $28
    ;; `Size to Fit`.
    SIZE_TO_FIT = $2A
    ;; `Set Color & Style`.
    COLORS = $2B
    ;; `Install Icon`.
    INSTALL_ICON = $2E
    ;; `Install Application`.
    INSTALL_PROGRAM = $2F
    ;; `Install Devices`.
    INSTALL_DEVICES = $30
    ;; `Remove Desktop Icon`.
    REMOVE_ICON = $31
    ;; `Set Preferences`.
    PREFERENCES = $33
    ;; `Read .INF File`.
    READ_SETTINGS = $34
    ;; `Desktop Configuration`.
    CONFIGURATION = $35
    ;; `Save Desktop`.
    SAVE_DESKTOP = $37
    ;; `Print Screen`.
    PRINT_SCREEN = $38
    ;; The line above `Cache`.
    LINE = $39
    ;; An empty object in the place of <CACHE>, which a routine draws.
    BLITTER = $3A
    ;; `Cache` on a 68030, and otherwise `Blitter`.
    CACHE = $3B
.endenum

;; The objects of <DesktopTree::FILE>.
.enum FileDialog
    ;; What it is about.
    TITLE = 1
    ;; The path, of which a part is shown.
    PATH = 2
    ;; The arrow to the path's beginning.
    LEFT = 3
    ;; The arrow to its end.
    RIGHT = 4
    ;; The name.
    NAME = 5
    ;; The size.
    BYTES = 6
    ;; The date of the last change.
    DATE = 7
    ;; The time of the last change.
    TIME = 8
    ;; The number of the folders in a folder.
    FOLDERS = 9
    ;; The number of the files in a folder.
    FILES = $A
    ;; The button for a protected file.
    READ_ONLY = $B
    ;; The button for one that can be written.
    READ_WRITE = $C
    ;; The text before those two.
    ATTRIBUTE = $D
    ;; The button to go on.
    OK = $E
    ;; The button to go on with the next item.
    SKIP = $F
    ;; The button to change nothing.
    CANCEL = $10
.endenum

;; The objects of <DesktopTree::DISK>.
.enum DiskDialog
    ;; The drive's letter.
    DRIVE = 2
    ;; The disk's name.
    LABEL = 3
    ;; The number of the folders.
    FOLDERS = 4
    ;; The number of the files.
    FILES = 5
    ;; The bytes that are used.
    USED = 6
    ;; The bytes that are free.
    FREE = 7
    ;; The button to go on.
    OK = 8
    ;; The button to leave the others out.
    CANCEL = 9
.endenum

;; The objects of <DesktopTree::ABOUT>.
.enum AboutDialog
    ;; Atari's emblem.
    EMBLEM = 4
    ;; The button to go on.
    OK = 9
.endenum

;; The objects of <DesktopTree::OPEN>.
.enum OpenDialog
    ;; The program's name.
    NAME = 1
    ;; The command line.
    PARAMETERS = 3
    ;; The button to start the program.
    OK = 4
    ;; The button not to.
    CANCEL = 5
.endenum

;; The objects of <DesktopTree::ICON>.
.enum IconDialog
    ;; The drive's letter.
    LETTER = 2
    ;; The icon's text.
    NAME = 3
    ;; The box with the buttons for the kind.
    KINDS = 5
    ;; The button for a drive.
    DRIVE = 6
    ;; The button for a trash can.
    TRASH = 7
    ;; The button for a printer.
    PRINTER = 8
    ;; The box around the icon.
    SHAPE_BOX = 9
    ;; The icon.
    SHAPE = $A
    ;; The arrow for the icon's shape before.
    EARLIER = $B
    ;; The arrow for the next one.
    LATER = $D
    ;; The button to keep the choices.
    INSTALL = $E
    ;; The button to go on with the next icon.
    SKIP = $F
    ;; The button to leave the dialog.
    CANCEL = $10
.endenum

;; The objects of <DesktopTree::PROGRAM>.
.enum ProgramDialog
    ;; The program's name.
    NAME = 2
    ;; What it always gets as its command line.
    PARAMETERS = 3
    ;; What follows the point in its documents' names.
    DOCUMENTS = 4
    ;; The number of the function key that starts it.
    KEY = 5
    ;; The button to start it with the system.
    AUTO = 7
    ;; The button not to do so.
    NORMAL = 8
    ;; The button for a program that doesn't use GEM.
    TOS = $B
    ;; The button for one that has parameters too.
    TOS_PARAMETERS = $C
    ;; The button for one that uses GEM.
    USES_GEM = $D
    ;; The button for one that has parameters too.
    GEM_PARAMETERS = $E
    ;; The button to start it in its own folder.
    OWN_FOLDER = $10
    ;; The button to start it in the top window's.
    WINDOW_FOLDER = $11
    ;; The button to give it a document's whole path.
    FULL_PATH = $14
    ;; The button to give it the name only.
    FILE_NAME = $15
    ;; The button to keep the choices.
    INSTALL = $17
    ;; The button to forget the program.
    REMOVE = $18
    ;; The button to go on with the next one.
    SKIP = $19
    ;; The button to leave the dialog.
    CANCEL = $1A
.endenum

;; The objects of <DesktopTree::NEW_FOLDER>.
.enum FolderDialog
    ;; The name.
    NAME = 1
    ;; The button to make the folder.
    OK = 2
    ;; The button not to.
    CANCEL = 4
.endenum

;; The objects of <DesktopTree::PREFERENCES>.
.enum PreferencesDialog
    ;; `Yes` for a question before files are deleted.
    ASK_TO_DELETE = 4
    ;; `No`.
    DELETE_UNASKED = 5
    ;; `Yes` for a question before files are copied.
    ASK_TO_COPY = 7
    ;; `No`.
    COPY_UNASKED = 8
    ;; `Yes` for a question before a file is written over.
    ASK_TO_OVERWRITE = $A
    ;; `No`.
    OVERWRITE_UNASKED = $B
    ;; The box with the resolutions.
    RESOLUTIONS = $D
    ;; The first resolution, the ST's low one. The others follow.
    LOW = $E
    ;; An empty box below the last resolution. Nothing uses it.
    TT_BOX = $14
    ;; The button to keep the choices.
    OK = $15
    ;; The button to change nothing.
    CANCEL = $16
.endenum

;; The objects of <DesktopTree::FORMAT>.
.enum FormatDialog
    ;; The box with the drives for a copy.
    COPY_CHOICES = 2
    ;; The button to copy from drive A.
    FROM_A = 4
    ;; The button to copy from drive B.
    FROM_B = 5
    ;; The letter of the drive to copy to.
    TARGET = 6
    ;; The button to choose copying.
    COPY = 7
    ;; The box with the drives, the name and the sides for formatting.
    FORMAT_CHOICES = 9
    ;; The button for drive A.
    FORMAT_A = $B
    ;; The button for drive B.
    FORMAT_B = $C
    ;; The disk's new name.
    LABEL = $D
    ;; The button for two sides.
    DOUBLE = $F
    ;; The button for one side.
    SINGLE = $10
    ;; The button for 18 sectors on a track.
    HIGH_DENSITY = $11
    ;; The button to choose formatting.
    FORMAT = $12
    ;; The bar for what is done on drive A.
    PROGRESS_A = $14
    ;; The bar for drive B.
    PROGRESS_B = $16
    ;; The button to start.
    OK = $17
    ;; The button to leave the dialog.
    CANCEL = $18
.endenum

;; The first objects of <DesktopTree::ICONS>. The settings, <DesktopIcon::SHAPE> and <InstalledProgram::SHAPE> have one
;; less.
.enum IconNumber
    ;; A drive.
    DRIVE = 1
    ;; A folder.
    FOLDER = 2
    ;; The trash can.
    TRASH = 3
    ;; A program.
    PROGRAM = 4
    ;; Another file.
    FILE = 5
.endenum

;; The objects of <DesktopTree::PRINT>.
.enum PrintDialog
    ;; The file's name.
    NAME = 1
.endenum

;; The objects of <DesktopTree::COLORS>.
.enum ColorsDialog
    ;; The button for the desktop.
    DESKTOP = 4
    ;; The button for the windows.
    WINDOWS = 5
    ;; The first of the eight patterns.
    PATTERNS = 9
    ;; The last pattern.
    LAST_PATTERN = $10
    ;; The box behind the choices, which shows how they look together.
    PREVIEW = $11
    ;; The box that shows the choice.
    SAMPLE = $12
    ;; The first of the 16 colors.
    COLORS = $14
    ;; The last color.
    LAST_COLOR = $23
    ;; The button to keep the choices.
    OK = $24
    ;; The button to change nothing.
    CANCEL = $25
.endenum

;; The objects of <DesktopTree::FILE_MASK>.
.enum MaskDialog
    ;; The pattern.
    PATTERN = 2
    ;; The button to keep it.
    OK = 3
    ;; The button to change nothing.
    CANCEL = 4
.endenum

;; The objects of <DesktopTree::COMMAND>.
.enum CommandDialog
    ;; The program's path and its command line.
    COMMAND = 2
    ;; The button for a program that doesn't use GEM.
    TOS = 4
    ;; The button for one that uses GEM.
    USES_GEM = 5
    ;; The button to start it.
    OK = 7
    ;; The button not to.
    CANCEL = 8
.endenum

;; The object of <DesktopTree::TEXT_LINE>.
.enum TextLineDialog
    ;; The line.
    LINE = 1
.endenum

;; What the routines that copy, move and delete answer.
.enum CopyResult
    ;; An error or the user has ended everything.
    ENDED = 0
    ;; It is done.
    DONE = 1
    ;; It is a folder.
    FOLDER = 3
    ;; This item was left out.
    SKIPPED = 5
    ;; The user wants to stop.
    STOPPED = 6
.endenum

;; The objects of <DesktopTree::CONFLICT>.
.enum ConflictDialog
    ;; What it is about.
    TITLE = 1
    ;; The name that is there already.
    NAME = 2
    ;; The name for the copy.
    NEW_NAME = 3
    ;; The button to go on with this name.
    OK = 4
    ;; The button to leave this item out.
    SKIP = 5
    ;; The button to stop.
    QUIT = 6
.endenum

;; <SettleName>'s answer when the name has been changed and has to be tried again.
RETRIES_NAME = -9

;; The objects of <DesktopTree::COPY>.
.enum CopyDialog
    ;; What is done.
    TITLE = 1
    ;; The number of folders that are left.
    FOLDERS = 2
    ;; The number of files that are left.
    FILES = 3
    ;; The letter of the drive that the items come from.
    SOURCE = 4
    ;; That of the drive that they go to.
    TARGET = 5
    ;; The box with the two names.
    NAMES = 6
    ;; The file in hand.
    FILE = 7
    ;; The folder in hand.
    FOLDER = 8
    ;; The box with the question about the files' time and date.
    DATES = 9
    ;; The button to keep them.
    KEEP_DATES = $B
    ;; The button not to.
    RENEW_DATES = $C
    ;; The box with the last two buttons.
    BUTTONS = $D
    ;; The button to start.
    OK = $E
    ;; The button not to.
    CANCEL = $F
.endenum

;; The objects of <DesktopTree::WINDOW_ICON>.
.enum WindowIconDialog
    ;; The name or pattern.
    NAME = 3
    ;; The box around the icon.
    SHAPE_BOX = 5
    ;; The icon.
    SHAPE = 6
    ;; The arrow for the icon's shape before.
    EARLIER = 7
    ;; The arrow for the next one.
    LATER = 8
    ;; The button for folders.
    FOLDER = $A
    ;; The button for files.
    FILE = $B
    ;; The button to go on with the next item.
    SKIP = $C
    ;; The button to forget the icon for this name.
    REMOVE = $D
    ;; The button to keep it.
    INSTALL = $E
    ;; The button to leave the dialog.
    CANCEL = $10
.endenum

;; The objects of <DesktopTree::HELP>.
.enum HelpDialog
    ;; The button for the second page.
    OK = $E
    ;; The button to leave it.
    CANCEL = $F
.endenum

;; The objects of <DesktopTree::SEARCH>.
.enum SearchDialog
    ;; The file's name.
    NAME = 2
    ;; The button to start.
    OK = 3
    ;; The button not to.
    CANCEL = 4
.endenum

;; The objects of <DesktopTree::CONFIGURATION>.
.enum ConfigurationDialog
    ;; The button to start programs in their own folders.
    OWN_FOLDER = 4
    ;; The button to start them in the top window's.
    WINDOW_FOLDER = 5
    ;; The button to give them a document's whole path.
    FULL_PATH = 8
    ;; The button to give them the name only.
    FILE_NAME = 9
    ;; The arrow to the path's beginning.
    LEFT = $C
    ;; The path of the program that the function key starts, of which a part is shown.
    PATH = $D
    ;; The arrow to its end.
    RIGHT = $E
    ;; The function key's number.
    KEY = $F
    ;; The arrow for the key before.
    EARLIER_KEY = $10
    ;; The arrow for the next one.
    LATER_KEY = $11
    ;; The menu item.
    ITEM = $15
    ;; The arrow for the menu item before.
    EARLIER_ITEM = $16
    ;; The arrow for the next one.
    LATER_ITEM = $17
    ;; The item's key.
    LETTER = $18
    ;; The button to forget the keys of all items.
    CLEAR = $19
    ;; The number of free bytes.
    FREE_MEMORY = $1A
    ;; The button to keep the choices.
    OK = $1B
    ;; The button to change nothing.
    CANCEL = $1C
.endenum

;; What the Desktop keeps of a window.
.enum DesktopWindow
    ;; The one below it: a long.
    NEXT = 0
    ;; The window's number for the AES, or -1 when it isn't open: a word.
    HANDLE = 4
    ;; Not 0 when the record isn't used: a word.
    IS_FREE = 6
    ;; The address of the path that it shows, with the pattern for the files: a long.
    PATH = 8
    ;; The address of room for the path of an item: a long.
    ITEM_PATH = $C
    ;; How many levels of folders there is room for: a word.
    LEVELS = $10
    ;; Its information line.
    INFO = $12
    ;; Where it is on the screen.
    AREA = $50
    ;; Where its inside is.
    INSIDE = $58
    ;; The tree of the objects that show the items: a long.
    TREE = $60
    ;; The item that the first object shows: a word.
    FIRST_ITEM = $64
    ;; The object of the desktop that it was opened from: a word.
    ICON = $66
    ;; The number of its last object: a word.
    LAST_OBJECT = $68
    ;; The address of the items: a long.
    ITEMS = $6A
    ;; The number of the items: a word.
    ITEM_COUNT = $6E
    ;; The number of objects that there is room for: a word.
    OBJECT_COUNT = $70
    ;; How many objects are side by side: a word.
    COLUMNS = $72
    ;; How many of them are below each other: a word.
    ROWS = $74
    ;; The records for the lines of text: a long.
    FIELDS = $76
    ;; The records for the icons: a long.
    ICONS = $7A
    ;; The lines of text: a long.
    TEXTS = $7E
    ;; The first column that is shown: a word.
    COLUMN = $82
    ;; What that can be at most: a word.
    LAST_COLUMN = $84
    ;; The first row that is shown: a word.
    ROW = $86
    ;; What that can be at most: a word.
    LAST_ROW = $88
    ;; How many columns are shown: a word.
    COLUMNS_SHOWN = $8A
    ;; How many rows are shown: a word.
    ROWS_SHOWN = $8C
    ;; The size.
    SIZE = $8E
.endenum

;; A file or a folder in a window. Up to the name it is what `Fsfirst` finds.
.enum FolderItem
    ;; The attributes: a word, with the byte in its lower half.
    ATTRIBUTES = 0
    ;; The time of the last change: a word.
    TIME = 2
    ;; The date of the last change: a word.
    DATE = 4
    ;; The file's size: a long.
    BYTES = 6
    ;; Its name, up to 12 characters and a 0.
    NAME = $A
    ;; Whether it is selected, <ObjectState>: a word.
    STATE = $18
    ;; Its number in the folder: a word.
    PLACE = $1A
    ;; The size.
    SIZE = $1C
.endenum

;; An object of the desktop's tree.
.enum DesktopIcon
    ;; What it stands for, <DesktopKind>: a word.
    KIND = 0
    ;; Which of the icons it has: a word.
    SHAPE = 2
    ;; The icon.
    ICON = 4
    ;; The address of the path of a file or folder, or 0: a long.
    PATH = $26
    ;; Its text, up to 13 characters and a 0.
    LABEL = $2A
    ;; The size.
    SIZE = $38
.endenum

;; What an item is, on the desktop and in a window.
.enum DesktopKind
    ;; A file in a window, the value of <SelectionIsInWindow>.
    WINDOW_FILE = 1
    ;; A drive.
    DRIVE = 5
    ;; The trash can.
    TRASH = 6
    ;; A file.
    FILE = 8
    ;; The printer.
    PRINTER = $B
    ;; A folder on the desktop.
    FOLDER = $C
    ;; A folder in a window.
    WINDOW_FOLDER = $10
.endenum

;; A program that the settings name, or an icon for some files.
.enum InstalledProgram
    ;; What it is, <ProgramKind>: a word.
    KIND = 0
    ;; The icon of the program: a word.
    SHAPE = 2
    ;; The icon of its documents, or of the files or folders: a word.
    DOCUMENT_SHAPE = 4
    ;; The address of the program's path, or of a pattern: a long.
    PATH = 6
    ;; The pattern that its documents' names have, or the name for the icon.
    DOCUMENT = $A
    ;; Bit 0 to start it in its own folder and not the top window's, and bit 1 to give it a document's whole path: a
    ;; word.
    FLAGS = $18
    ;; The function key that starts it, 1 to 20, or 0: a word.
    KEY = $1A
    ;; What it always gets as its command line.
    PARAMETERS = $1C
    ;; The next: a long.
    NEXT = $28
    ;; The size.
    SIZE = $2C
.endenum

;; What an <InstalledProgram> is.
.enum ProgramKind
    ;; An icon for folders.
    FOLDER_ICON = 0
    ;; A program for GEM.
    USES_GEM = 1
    ;; Files without a program.
    DOCUMENT = 2
    ;; A program that doesn't use GEM, and for whose command line the Desktop asks.
    TOS_PARAMETERS = 3
    ;; A program that doesn't use GEM.
    TOS = 4
    ;; A program for GEM, and for whose command line the Desktop asks.
    GEM_PARAMETERS = $A
    ;; An icon for files.
    FILE_ICON = $D
.endenum

;; What <SortsBy> says.
.enum SortOrder
    ;; By name.
    NAME = 0
    ;; By date and time, the latest first.
    DATE = 1
    ;; By size, the largest first.
    BYTES = 2
    ;; By what follows the point, then by name.
    KIND = 3
    ;; As in the folder.
    NONE = 4
.endenum

;; What <HandleFiles> does.
.enum FileOperation
    ;; It deletes.
    DELETE = 0
    ;; It copies.
    COPY = 1
    ;; It copies and then deletes, or gives the files other paths.
    MOVE = 2
    ;; It only counts.
    COUNT = 3
.endenum

;; Why <RunDesktop> returns.
.enum EndReason
    ;; It doesn't.
    NONE = 0
    ;; To start a program.
    PROGRAM = 1
    ;; For another resolution.
    RESOLUTION = 2
    ;; For other settings.
    SETTINGS = 3
.endenum

;; The texts of the Desktop's resource. They are alerts.
.enum DesktopText
    ;; Whether to show or print a file.
    SHOW_OR_PRINT = 0
    ;; All windows are open.
    NO_MORE_WINDOWS = 1
    ;; A folder can't be created.
    BAD_FOLDER_NAME = 2
    ;; A drive has no room.
    DISK_FULL = 3
    ;; There are too many levels of folders.
    TOO_DEEP = 4
    ;; Something can't be done.
    ILLEGAL = 5
    ;; What the trash can is for.
    TRASH = 6
    ;; There is not enough memory.
    NO_MEMORY = 7
    ;; An error during formatting or copying disks.
    FORMAT_FAILED = 8
    ;; How much room a new disk has.
    FORMATTED = 9
    ;; The disks are not of the same kind.
    OTHER_DISK = $A
    ;; Whether to save the settings.
    SAVE_DESKTOP = $B
    ;; Whether to print the screen.
    PRINT_SCREEN = $C
    ;; Whether to stop.
    ABORT = $D
    ;; There is no room for an icon.
    NO_MORE_ICONS = $E
    ;; There is no room for a program.
    NO_MORE_PROGRAMS = $F
    ;; A drive doesn't exist.
    NO_DRIVE = $10
    ;; The printer doesn't take anything.
    PRINTER_SILENT = $11
    ;; A file can't be opened.
    OPEN_FAILED = $12
    ;; A folder can't be created.
    FOLDER_FAILED = $13
    ;; An error during copying.
    COPY_FAILED = $14
    ;; An error during reading.
    READ_FAILED = $15
    ;; A file can't be created.
    CREATE_FAILED = $16
    ;; A file can't be deleted.
    DELETE_FAILED = $17
    ;; A folder can't be deleted.
    FOLDER_DELETE_FAILED = $18
    ;; An icon is a printer.
    IS_PRINTER = $19
    ;; An item can't be renamed.
    RENAME_FAILED = $1A
    ;; A path is too long.
    PATH_TOO_LONG = $1B
    ;; Whether to delete all files of a drive.
    DELETE_ALL = $1C
    ;; A file isn't a program.
    NOT_A_PROGRAM = $1D
    ;; The current folder can't be set.
    DIRECTORY_FAILED = $1E
    ;; The program to start with the system can't be kept.
    AUTO_FAILED = $1F
    ;; There is not enough memory for the windows.
    NO_WINDOW_MEMORY = $20
    ;; A file is of the wrong type.
    BAD_KIND = $21
    ;; Whether an icon is for the desktop or for windows.
    WHICH_ICON = $22
    ;; A folder can't be copied into itself.
    INTO_ITSELF = $23
    ;; No program is selected.
    NOTHING_TO_INSTALL = $24
    ;; The search has ended.
    NO_MORE_FILES = $25
    ;; An icon for a drive has no letter.
    NO_LETTER = $26
    ;; A file isn't one with settings.
    BAD_SETTINGS = $27
    ;; There is no cartridge.
    NO_CARTRIDGE = $28
    ;; No icon is for this name.
    NO_SUCH_ICON = $29
    ;; Whether to take an icon away or delete the file.
    REMOVE_OR_DELETE = $2A
    ;; There is no memory to collect the paths.
    COLLECTING_FAILED = $2B
    ;; A file wasn't found.
    NOT_FOUND = $2C
    ;; Whether to look for the next file.
    SEARCH_ON = $2D
    ;; The screen is too narrow for the help.
    HELP_TOO_WIDE = $2E
    ;; The cartridge can't be searched.
    NO_CARTRIDGE_SEARCH = $2F
    ;; Whether to take a key from another item.
    KEY_IN_USE = $30
    ;; There is no information about the cartridge.
    NO_CARTRIDGE_INFO = $31
    ;; A function key has a wrong number.
    BAD_KEY = $32
    ;; Whether to take away or look for an icon's file.
    LOCATE = $33
.endenum
