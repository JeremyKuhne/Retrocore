; retrocore: style=strict
;; TOS 1.00 AND 1.02: CONSTANTS
;;
;; What only these versions use. Tos.Equates.asm has the constants that they share with the later ones. Tos.asm
;; describes the system as a whole.

;; The GEMDOS call `Cconws`.
GEMDOS_CCONWS = 9

;; The GEMDOS call `Tsetdate`.
GEMDOS_TSETDATE = $2B

;; The number of the MFP's status bits for an empty sender and a full receiver.
MFP_READY_BIT = 7

;; <BlitterControl>: the number of the bit <BLITTER_BUSY>.
BLITTER_GO_BIT = 7

;; How many <VisiblePiece> records there are for the parts of the windows, <GemMemory::PIECES>.
PIECE_COUNT = 80

;; The memory for what is under a menu, a quarter of the screen and some more.
MENU_SAVE_BYTES = $3400

;; The number of the text of the alert that <BadCallAlert> has in the other versions.
BAD_CALL_ALERT = 27


;; The VDI's function that chooses a font by its height, `vst_height`.
VDI_TEXT_HEIGHT = 12

;; The VDI's function that sets the width of lines, `vsl_width`.
VDI_LINE_WIDTH = 16

;; The VDI's function that copies pixels, `vro_cpyfm`.
VDI_COPY_OPAQUE = $6D

;; The VDI's function that fills a rectangle, `vr_recfl`.
VDI_FILL_RECTANGLE = $72

;; The VDI's function that copies a picture of one plane in two colors, `vrt_cpyfm`.
VDI_COPY_TRANSPARENT = $79

;; The VDI's function that has it draw only in a rectangle, `vs_clip`.
VDI_CLIP = $81

;; The bytes of a file that <ReadFileCharacter> reads at a time.
FILE_BUFFER_BYTES = 512

;; What <ReadFileCharacter> answers with at the end of a file.
END_OF_FILE = $FF

;; What <PrintFileCharacter> keeps when the user has given up.
GAVE_UP = 99

;; GEMDOS: sends a character to the serial port, `Cauxout`.
GEMDOS_CAUXOUT = 4

;; The XBIOS's call that tells and sets what printer there is, `Setprt`.
XBIOS_SETPRT = 33

;; <GemMemory::COMMAND>: in the place of the command line's length, for <RunBuiltInProgram>: the Desktop wants to show a
;; file.
SHOW_A_FILE = 254

;; <GemMemory::COMMAND>: in the same way, the Desktop wants to print a file.
PRINT_A_FILE = 253

;; <GemMemory::COMMAND>: in the same way, the program is in the cartridge. Only TOS 1.00 tests it.
COMMAND_FROM_CARTRIDGE = 255

;; The object of <DiskDialogs> that the dialog for copying starts with.
COPY_DIALOG = 11

;; The object of <DiskDialogs> that the box shown during the work starts with.
WORKING_DIALOG = 17

;; The place of <WorkingDialog::TARGET_FRAME> in the tree, in bytes.
TARGET_FRAME_PLACE = (WORKING_DIALOG + WorkingDialog::TARGET_FRAME) * ScreenObject::SIZE

;; The bytes of a track with nine sectors.
TRACK_BYTES = 9 * 512

;; What <FormatWholeDisk> takes for the contents of a track: bytes.
FORMAT_BUFFER = $2000

;; The XBIOS call `Floprd`: reads sectors of a floppy disk.
READ_DISK_CALL = 8

;; The XBIOS call `Flopwr`: writes them.
WRITE_DISK_CALL = 9

;; The place of the disk dialogs' resource among those of <ChooseResource>.
DISK_RESOURCE_PART = 5

;; The place of the descriptions of the Desktop's icons among the resources of <ChooseResource>.
ICON_DETAILS_PART = 2

;; The place of the icons' pictures among them.
ICON_PICTURES_PART = 4

;; The size of an entry of <ResourceParts>.
RESOURCE_PART_BYTES = 6

;; The place of the size in it, a word.
PART_SIZE = 4

;; The entry of <ICON_DETAILS_PART>, as a distance from <ResourceParts>.
ICON_DETAILS_ENTRY = ICON_DETAILS_PART * RESOURCE_PART_BYTES

;; That of <ICON_PICTURES_PART>.
ICON_PICTURES_ENTRY = ICON_PICTURES_PART * RESOURCE_PART_BYTES

;; The most that TOS 1.00 copies at a time, before it takes 512 bytes from it.
MOST_COPY_BYTES = $FFF0

;; <PreferencesDialog>: the first of the buttons that are still in the resource, but not in the dialog any more.
OLD_CHOICES = 12

;; How many of them there are.
OLD_CHOICE_COUNT = 5

;; <ProgramDialog>: the first of what was a choice of icons.
OLD_ICONS = 11

;; How many of these objects there were. Only one is left, and the next ones are those of the next dialogs.
OLD_ICON_COUNT = 17

;; <SetMouseShapeAndYield>: the shape of a bee, for work that takes a while.
BEE_SHAPE = 2

;; How many objects <DesktopData::ITEMS> has: the root, one for the desktop and each window, and the icons.
OBJECT_COUNT = 133

;; How many of them are for the desktop and the windows.
WINDOW_OBJECT_COUNT = 5

;; Where <OpenPath> makes a path, from the start of <DesktopBuffer>.
PATH_IN_BUFFER = 256

;; An answer of `Floprd` and `Rwabs`: the disk was changed.
DISK_CHANGED_ERROR = -14

;; An answer of `Floprd`: the head doesn't find the track.
SEEK_ERROR = -6

;; <ShowGemdosError>: there is no memory left.
GEM_NO_MEMORY = 8

;; The button of the trash can's dialog.
TRASH_OK = 7

;; How many dialogs <DesktopDialog> has.
DESKTOP_DIALOG_COUNT = 14

;; The object of the menu bar's tree that has the lines of `Options`.
OPTIONS_BOX = 36
