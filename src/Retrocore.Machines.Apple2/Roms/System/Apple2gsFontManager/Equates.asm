; retrocore: style=strict
;; Constants and names of the Font Manager.

; The machine.

;; The bank that the code runs in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = $FC0000

;; The operating system's entry for calls whose parameters are on the stack: the pointer to the parameter block and
;; the call's number.
SystemStackEntry = $E100B0

; The Toolbox. The *Toolbox Reference* has the calls and the tables, in volume 2's appendix A.

;; The vector that goes to a function of a system tool set. A program calls it with the function's number in X, whose
;; low byte is the tool set's.
ToolDispatcher = $E10000

; The ends of the calls, in ROM 03's bank $FE.

;; Ends a call without an error, with the direct page to pull. Y has the bytes of the parameters.
EndCallWithoutError = $FEFCB0

;; Ends a call with the direct page to pull. X has the error or 0, and Y the bytes of the parameters.
EndCallWithPage = $FEFCB3

;; Ends a call: moves the two return addresses over the parameters, and returns with the error in A and the carry set
;; if there is one. X has the error or 0, and Y the bytes of the parameters.
EndCall = $FEFCB4

;; Ends a call without an error. Y has the bytes of the parameters.
EndPlainCall = $FEFCED

; QuickDraw II's vectors. Apple2gsToolbox.asm has the code for ROM 01.

;; The vector that shifts the word in A right within a word. X has twice the number of pixels.
ShiftWordByVector = $E01E84

;; The vector that gives what such a shift of the word in A moves out to the next word. X has twice the number of
;; pixels.
ShiftCarryByVector = $E01E8C

; An entry of the list of fonts.

;; The place of the style. With the size it is the second word of a font's ID.
FONT_ENTRY_STYLE = 2

;; The place of the offset of the family's name in the list of names.
FONT_ENTRY_NAME = 4

;; The place of the offset of the file's name in the list of file names.
FONT_ENTRY_FILE = 6

;; The place of the font's FontStatBits.
FONT_ENTRY_STATUS = 8

;; The place of the handle of the font, or 0 if it was never loaded.
FONT_ENTRY_HANDLE = $0A

; An entry of the list of families.

;; The place of the offset of its name in the list of names.
FAMILY_NAME = 2

;; The place of the family's FamStatBits.
FAMILY_STATUS = 4

; A font, from the *Toolbox Reference*'s chapters 16 and 43.

;; The place of the family's number.
FONT_FAMILY = 2

;; The place of the style.
FONT_STYLE = 4

;; The place of the size.
FONT_SIZE = 6

;; The place of the version of the record.
FONT_VERSION = 8

;; The place of the most pixels that a character may reach, from version $0101 on: fbrExtent.
FONT_REACH = $0A

;; The place of the high word of <FONT_WIDTHS>, from version $0105 on.
FONT_HIGH_WIDTHS = $0C

; The Macintosh's part of a font.

;; The place of the font's type.
FONT_TYPE = 0

;; The place of the first character.
FONT_FIRST = 2

;; The place of the last character.
FONT_LAST = 4

;; The place of the width of the widest character.
FONT_WIDEST = 6

;; The place of the reach to the left, which is not positive.
FONT_KERN = 8

;; The place of the lines below the base line, as a negative number.
FONT_NEGATIVE_DESCENT = $0A

;; The place of the width of the font's rectangle.
FONT_BOX_WIDTH = $0C

;; The place of the height of the font's rectangle.
FONT_BOX_HEIGHT = $0E

;; The place of the offset of the characters' offsets and widths, in words from here.
FONT_WIDTHS = $10

;; The place of the lines above the base line.
FONT_ASCENT = $12

;; The place of the lines below the base line.
FONT_DESCENT = $14

;; The place of the lines between two lines of text.
FONT_LEADING = $16

;; The place of the words of a line of the font's image.
FONT_ROW_WORDS = $18

;; The place of the font's image.
FONT_IMAGE = $1A

; The work area. <WorkAreaTemplate> has what it starts with.

;; The place of the parameters to read an entry of the fonts' folder. The first is the folder's reference number.
AREA_FOLDER = 0

;; The place of the way to count entries: 1 for forward, or 0 for an entry's number.
AREA_BASE = 4

;; The place of the pointer to <AREA_NAME_ROOM>.
AREA_NAME_POINTER = 8

;; The place of the entry's number.
AREA_ENTRY = $0C

;; The place of the file's type.
AREA_FILE_TYPE = $0E

;; The place of when the file was made and changed last.
AREA_DATES = $18

;; The place of the file's auxiliary type.
AREA_AUXILIARY_TYPE = $2A

;; The place of the bytes for the file's name and its length, in this word too.
AREA_NAME_ROOM = $30

;; The place of the length of the file's name. The name follows.
AREA_NAME_LENGTH = $32

;; The place of the path of a file, which starts with its length.
AREA_PATH = $44

;; The place in the path of the slash before the file's name.
AREA_PATH_FILE = $53

;; The place of the name of the file with the lists.
AREA_LISTS_FILE = $63

;; The place of a menu item, for the Menu Manager.
AREA_MENU_ITEM = $6E

;; The place of the item's number in it.
AREA_ITEM_NUMBER = $73

;; The place of the alert for a size that isn't valid. It starts with its rectangle.
AREA_ALERT = $7E

;; The place of the list record for the families.
AREA_FAMILY_LIST = $C8

;; The place in it of the number of families.
AREA_FAMILY_COUNT = $D0

;; The place in it of the pointer to the members.
AREA_FAMILY_MEMBERS = $E4

;; The place of the number of sizes, in the second list record.
AREA_SIZE_COUNT = $F8

;; The place of the members for the sizes, <SIZE_MEMBER_BYTES> bytes each.
AREA_SIZES = $128

;; The place of a size as text, which starts with its length.
AREA_SIZE_TEXT = $164

;; The place of the text's digits.
AREA_SIZE_DIGITS = $165

; A member of the list of families.

;; The place of the pointer to the family's name.
MEMBER_TEXT = 0

;; The place of the family's number.
MEMBER_FAMILY = 6

; The start of the file with the lists.

;; The place of a word that is 0.
LISTS_RESERVED = 2

;; The place of the family of the ROM's font.
LISTS_ROM_FAMILY = 4

;; The place of its style.
LISTS_ROM_STYLE = 6

;; The place of its size.
LISTS_ROM_SIZE = 8

;; The place of the number of fonts.
LISTS_FONTS = $0A

;; The place of the number of families.
LISTS_FAMILIES = $0C

;; The place of the bytes of the list of fonts.
LISTS_FONT_BYTES = $0E

;; The place of the bytes of the list of families.
LISTS_FAMILY_BYTES = $10

;; The place of the bytes of the list of names.
LISTS_NAME_BYTES = $12

;; The place of the bytes of the list of file names.
LISTS_FILE_BYTES = $14

;; The place of the bytes of the list of the files' dates.
LISTS_DATE_BYTES = $16

; What GetFontLore stores, from the *Toolbox Reference*'s chapter 16.

;; The place of the family's number.
LORE_FAMILY = 0

;; The place of the style.
LORE_STYLE = 2

;; The place of the most pixels that a character may reach.
LORE_REACH = $0A

;; The place of the high word of <FONT_WIDTHS>.
LORE_HIGH_WIDTHS = $0C

; A port.

;; The place in a port of its font's handle, from the *Toolbox Reference*'s chapter 16.
PORT_FONT = $74

; The Memory Manager's handles, from the *Toolbox Reference*'s chapter 12.

;; The place of a handle's attributes in its record, after the block's address.
HANDLE_ATTRIBUTES = 4

;; The attribute of a block that can't be moved.
ATTRIBUTE_LOCKED = $8000

; The operating system's calls of class 0, those of ProDOS 16, from the *GS/OS Reference*.

;; Creates a file.
SYSTEM_CREATE = $0001

;; Opens a file.
SYSTEM_OPEN = $0010

;; Reads from a file.
SYSTEM_READ = $0012

;; Writes to a file.
SYSTEM_WRITE = $0013

;; Closes a file.
SYSTEM_CLOSE = $0014

;; The operating system's error for a file that isn't there.
SYSTEM_ERROR_NOT_FOUND = $46

; The keys.

;; The left arrow.
KEY_LEFT = $08

;; Return.
KEY_RETURN = $0D

;; The right arrow.
KEY_RIGHT = $15

;; Delete.
KEY_DELETE = $7F

; The Font Manager's own values.

;; The tool set's number.
FONT_TOOL_SET = 27

;; The bytes from a handle in the direct page to the pointer to its block.
POINTERS = $28

;; The bytes of an entry of the list of fonts.
FONT_ENTRY_BYTES = 14

;; The bytes of an entry of the list of families.
FAMILY_BYTES = 6

;; The bytes of the dates of a file.
DATE_BYTES = 16

;; The bytes of a member of the list of families.
MEMBER_BYTES = 8

;; The bytes of a member of the list of sizes: a pointer's place with the size, and the flags.
SIZE_MEMBER_BYTES = 5

;; The most sizes that the dialog shows.
MOST_SIZES = 12

;; The bytes at the start of the file with the lists.
LISTS_BYTES = 24

;; The version of the file with the lists.
LISTS_FILE_VERSION = 1

;; The bytes of the work area.
WORK_AREA_BYTES = 360

;; The bytes that are read of each font's file for its lists' entries.
BUFFER_BYTES = 512

;; The most characters of a family's name.
LONGEST_NAME = 25

;; The length of the path of the fonts' folder.
FOLDER_PATH_LENGTH = 14

;; The type of a font's file.
FILE_TYPE_FONT = $C8

;; The error for a tool set that has started already: fmDupStartUpErr.
ERROR_STARTED = $1B01

;; The error of a reset while the tool set is active: fmResetErr.
ERROR_RESET = $1B02

;; The error for a tool set that hasn't started: fmNotActiveErr.
ERROR_NOT_STARTED = $1B03

;; The error for a family that isn't known: fmFamNotFndErr.
ERROR_FAMILY_NOT_FOUND = $1B04

;; The error for a font that isn't known: fmFontNtFndErr.
ERROR_FONT_NOT_FOUND = $1B05

;; The error for a font that isn't in memory: fmFontMemErr.
ERROR_FONT_NOT_LOADED = $1B06

;; The error for the system font, which can't be purgeable: fmSysFontErr.
ERROR_SYSTEM_FONT = $1B07

;; The error for a family's number that isn't valid: fmBadFamNumErr.
ERROR_BAD_FAMILY = $1B08

;; The error for a size that isn't valid: fmBadSizeErr.
ERROR_BAD_SIZE = $1B09

;; The error for a name without characters: fmBadNameErr.
ERROR_BAD_NAME = $1B0A

;; The error for a call that needs <FixFontMenu> before it: fmMenuErr.
ERROR_NO_MENU = $1B0B

;; The error for a scaled font that is too large: fmScaleSizeErr.
ERROR_TOO_LARGE = $1B0C

; The bits of FontStatBits, a font's status, and FamStatBits, a family's, from the *Toolbox Reference*'s chapter 8.

;; The font is in memory.
STATUS_LOADED = $0001

;; The font was scaled, or a program added it as such.
STATUS_UNREAL = $0002

;; A program added the family.
STATUS_PROGRAM_FAMILY = $0004

;; A program added the font, or it was scaled from such a font.
STATUS_PROGRAM_FONT = $0008

;; The font's block is purgeable.
STATUS_PURGEABLE = $0010

;; The font isn't in the folder and isn't the ROM's. For a family: it isn't a base family, one with a plain font.
STATUS_NOT_ON_DISK = $0020

;; There is no such font or family.
STATUS_NOT_FOUND = $8000

; The bits of FontSpecBits, which choose fonts, from the *Toolbox Reference*'s chapter 8.

;; Only fonts in memory.
CHOOSE_LOADED = $0001

;; Only real fonts.
CHOOSE_REAL = $0002

;; Fonts of all families.
CHOOSE_ANY_FAMILY = $0004

;; Fonts whose styles are among those that are asked for.
CHOOSE_ANY_STYLE = $0008

;; Fonts of all sizes.
CHOOSE_ANY_SIZE = $0010

;; Only base families, for the calls that choose families.
CHOOSE_BASE = $0020

;; The bit of <InstallFont>'s scaleWord for a font that isn't scaled.
SCALE_NEVER = $0001

; How <GetFont> gets a font.

;; The font becomes the port's.
GET_CURRENT = $0001

;; A font that is read from the disk isn't purgeable.
GET_UNPURGEABLE = $0002

;; A font that is in memory isn't purgeable from now on.
GET_LOADED_UNPURGEABLE = $0004

;; All of this but <GET_CURRENT>.
GET_FOR_SYSTEM = $FFFE

;; All of this.
GET_ALL = $FFFF

; How well a font fits. The highest number wins.

;; The font has the size.
FIT_SAME_SIZE = 5

;; The font has twice the size.
FIT_DOUBLE_SIZE = 4

;; The font has half the size.
FIT_HALF_SIZE = 3

;; The font is larger.
FIT_LARGER = 2

;; The font is smaller.
FIT_SMALLER = 1

; The kinds of characters that <ScaleCharacter> makes, for <ScaleRows>.

;; The characters have the same width and place in a word.
SCALE_SAME = 0

;; The characters have the same width.
SCALE_MOVED = 2

;; The new character is wider.
SCALE_WIDER = 4

;; The new character is narrower.
SCALE_NARROWER = 6

; The operating system's calls and errors, from the *GS/OS Reference*.

;; Sets the place in a file.
SYSTEM_SET_MARK = $0016

;; Sets the end of a file.
SYSTEM_SET_END = $0018

;; Reads the size of a file.
SYSTEM_GET_END = $0019

;; Reads an entry of a folder.
SYSTEM_GET_ENTRY = $001C

;; The error for a call that the operating system doesn't have.
SYSTEM_ERROR_BAD_CALL = $01

;; The error at the end of a folder.
SYSTEM_ERROR_NO_ENTRY = $61

;; The type of a binary file.
FILE_TYPE_BINARY = $06

;; The rights to delete, rename, write and read a file.
FILE_ACCESS = $C3

; The dialog.

;; A window's template: rWindParam1.
RESOURCE_WINDOW = $800E

;; The <TaskMaster> finds clicks in windows, with bit 2, and a click in an information bar doesn't activate a window,
;; with bit 15.
TASK_MASK = $8004

;; The <TaskMaster>'s code for a click in a window's contents: wInContent.
WINDOW_CONTENT = $13

;; The first of its codes for places on the screen.
FIRST_WINDOW_CODE = $10

;; Its code for a key.
TASK_KEY = 3

;; The bit of a line's control byte for 640 pixels.
MODE_640 = $80

;; The part of a control for a click in a list's member.
LIST_PART = $88

;; The first part of a scroll bar: its up arrow.
SCROLL_BAR_PARTS = 5

;; The first number that <ChooseFont> doesn't look up in <ControlActions>, but takes for the address of an action.
PARTS_KNOWN = 10

;; The control with the list of families.
CONTROL_FAMILIES = 1

;; The control with the list of sizes.
CONTROL_SIZES = 2

;; The control with the size to edit.
CONTROL_SIZE_TEXT = 3

;; The check box for no style. Those of the styles follow, from bold on.
CONTROL_PLAIN = 6

;; The check box for the shadow style.
CONTROL_LAST = 11

;; Control-F, which deletes the character after the caret.
KEY_FORWARD = $06

;; Control-X, which deletes all the text.
KEY_CLEAR = $18

;; Control-Y, which deletes from the caret on.
KEY_TO_END = $19

; The scaled font.

;; The version of a font's record with <FONT_HIGH_WIDTHS>.
SCALED_VERSION = $0105

;; The bytes of a font's record before the Macintosh's part.
SCALED_HEAD_BYTES = 14

;; The offset and width of a character that the font doesn't have.
NO_CHARACTER = $FFFF

; The direct page of <ScaleFont>, the third of QuickDraw II's.

;; The pointer to the port.
QuickDrawPort = $00

;; The handle of the font to scale.
SourceHandle = $04

;; The pointer to it.
SourceFont = $08

;; The pointer to its Macintosh's part.
SourceData = $0C

;; The pointer to its image.
SourceImage = $10

;; The pointer to its characters' offsets and widths.
SourceWidths = $14

;; The pointer to its characters' places in the image.
SourcePlaces = $18

;; The handle of the new font.
ScaledHandle = $1C

;; The pointer to it.
ScaledFont = $20

;; The pointer to its Macintosh's part.
ScaledData = $24

;; The pointer to its image.
ScaledImage = $28

;; The pointer to its characters' offsets and widths.
ScaledWidths = $2C

;; The pointer to its characters' places in the image.
ScaledPlaces = $30

;; The handle of the table of scaled values.
TableHandle = $34

;; The pointer to it: a word for each value from 0 on.
TablePointer = $38

;; The handle of the block for <Apple2gsToolbox:GetFontLore>.
LoreHandle = $3C

;; The pointer to what <Apple2gsToolbox:GetFontLore> stored.
FontLore = $40

;; A value for a short time.
Value = $44

;; The font's first character.
FirstCharacter = $48

;; The font's last character.
LastCharacter = $4A

;; The lines of the font to scale.
SourceHeight = $4C

;; The bytes of a table with a word for each character, and two more.
CharacterBytes = $4E

;; The bytes to the characters' offsets and widths, which <FONT_WIDTHS> has in words.
WidthsOffset = $50

;; The high word of this offset.
WidthsBank = $52

;; The new font's lines above the base line.
ScaledAscent = $56

;; Its lines below the base line.
ScaledDescent = $58

;; All of its lines.
ScaledHeight = $5A

;; The bytes of a line of the font to scale.
SourceRowBytes = $5C

;; The bytes of a line of the new font.
ScaledRowBytes = $5E

;; The bytes of the new font's image.
ImageBytes = $60

;; Twice the number of the character, from the first one on.
Character = $64

;; The place of the last word of a table.
LastPlace = $66

;; The new character's place in the line, in pixels.
ScaledPlace = $68

;; The width of the character's image.
SourceWidth = $6A

;; The width of the new character's image.
ScaledWidth = $6C

;; The new size divided by the old one.
WholePart = $6E

;; What the division leaves.
Remainder = $70

;; What is left so far for the next value.
Rest = $72

;; The scaled value so far.
ScaledValue = $74

;; The largest value to scale.
LargestValue = $76

;; The place of the table's last value.
LastValue = $78

;; The size of the new font.
NewSize = $7A

;; The size of the font to scale.
OldSize = $7C

;; The program's user ID.
ScaleUser = $7E

;; What decides when the next line of the new font comes.
RowRest = $80

;; What decides when the next pixel comes.
PixelRest = $82

;; The handle of the room for two lines of a character.
RowsHandle = $84

;; The bytes of the character's line, or while they are counted the place of its first word.
SourceWordBytes = $88

;; The same for the new character.
ScaledWordBytes = $8C

;; The place of the next word of the character's line.
SourcePlace = $9C

;; The pointer to the room for the character's line.
SourceRow = $9E

;; The pointer to the room for the new character's line.
ScaledRow = $A2

;; The narrower width divided by the wider one, as a fraction of 65,536.
Ratio = $A6

;; The pointer to the character's line in the image.
SourceLine = $A8

;; The pointer to the new character's line in the image.
ScaledLine = $AC

;; The pixels for the next word.
CarriedBits = $B0

;; The pixels for the word after it.
NextBits = $B2

;; A word of the line.
Bits = $B4

;; Twice the number of pixels to move by.
ShiftDistance = $B6

;; The pixels of the first word that are the character's.
FirstMask = $B8

;; The pixels of the last word that are the character's.
LastMask = $BA

;; The place of the last word.
LastWord = $BC

;; The pixels of the new character's last word that are its own.
ScaledLastMask = $BE

;; The place of the new character's last word.
ScaledLastWord = $C0

;; The words for the character's line.
SourceRowRoom = $C2

;; The words that are counted for the new character's line. The room has at least twice as many.
ScaledRowRoom = $C4

;; The number of the new font's line.
Line = $C6

;; The place of the next word of the new character's line.
StorePlace = $C8

;; The pixels until that word is full.
PixelsToStore = $CA

;; The number of set pixels that become one.
PixelsSet = $CC

;; The next pixels of the character's line.
SourceBits = $CE

;; The pixels that are left in them.
PixelsLeft = $D0

;; The new character's pixels so far.
ScaledBits = $D2

;; How the width changes, for <ScaleRows>.
Kind = $D8

; The direct page: values of <FMStartUp>.

;; The number of files in the fonts' folder.
FolderCount = $A6

;; The number of font files that were found.
FileFonts = $A8

;; The number of the font to do, or those left to compare.
Index = $AA

;; Twice the number of fonts that the lists need room for.
CountTimes2 = $AC

;; Eight times that number.
CountTimes8 = $AE

;; Sixteen times that number.
CountTimes16 = $B0

;; What <Apple2gsToolbox:GetROMFont> stores: the family, the style, the size, the handle, the pointer to the name and
;; the most pixels that a character may reach.
RomFont = $B2

;; The pointer to the name of the folder's entry, with its length.
EntryName = $C2

;; The pointer to a file's name in the lists of the file.
ListedName = $C6

;; The length of the entry's name.
EntryLength = $CA

;; The length of the name in the list.
ListedLength = $CC

;; An error, while blocks are disposed of.
Error = $CE

;; The reference number of the file with the lists.
ListsFile = $D0

;; The reference number of the fonts' folder.
Folder = $D2

;; The bytes of the files' names.
FilesSize = $D4

;; The files that have the same dates as in the lists.
Matching = $D6

;; The bytes of the dates.
DatesSize = $D8

;; The handle of the files' dates.
DatesHandle = $DA

;; The pointer to the dates of a file.
Dates = $DE

;; The pointer to the first dates.
DatesStart = $E2

;; The pointer to the dates of the folder's entry.
EntryDates = $E6

; The direct page: values of <ChooseFont>.

;; The number of a size's digits.
DigitCount = $92

;; 0 for lines of 320 pixels, and 8 for 640: the offset in <DialogWindows> and <AlertRectangles>.
WideMode = $96

;; The pointer to the dialog's window, or the handle of its resource before.
DialogWindow = $98

;; The handle of the control with the size to edit.
SizeEditor = $9C

;; The <TaskMaster>'s record of an event: the kind, the message, the ticks, the place, the modifiers, the task's data
;; and the mask.
EventRecord = $A0

;; The handle of the control of a click.
ClickedControl = $BA

;; The handle of the check box for no style.
PlainBox = $BE

;; The handles of the check boxes for the styles, from bold on.
StyleBoxes = $C2

;; The items to look at.
Left = $DA

;; The offset of a check box's handle.
BoxOffset = $DC

;; Not 0 once the user has cancelled the dialog.
Cancelled = $DE

;; The number of the chosen family.
ChosenFamily = $E0

;; The chosen style.
ChosenStyle = $E2

;; The chosen size.
ChosenSize = $E4

;; The handle of the control with the families.
FamilyControl = $E6

;; The handle of the control with the sizes.
SizeControl = $EA

; The direct page: the handles. Each has the pointer to its block <POINTERS> bytes on, while the block is locked.

;; A handle or a pointer for a short time.
Work = $00

;; The handle of the names of the fonts' files, one after the other, each with its length.
FilesHandle = $04

;; The handle of the list of fonts.
FontsHandle = $08

;; The handle of the list of families.
FamiliesHandle = $0C

;; The handle of the families' names, each with its length.
NamesHandle = $10

;; The handle of a font.
FontHandle = $14

;; The handle of the buffer to read files.
BufferHandle = $18

;; The handle of the members of the list of families. <FixFontMenu> keeps the block for the families' numbers.
MembersHandle = $1C

;; The handle of the families' numbers in the order of the menu, a word each.
MenuHandle = $20

;; The handle of the work area.
AreaHandle = $24

; The direct page: the pointers.

;; A pointer for a short time.
Source = $28

;; The pointer to the files' names, or to one of them.
Files = $2C

;; The pointer to the list of fonts, or to an entry.
Fonts = $30

;; The pointer to the list of families, or to an entry.
Families = $34

;; The pointer to the families' names, or to one of them.
NamesPointer = $38

;; The pointer to a font.
FontPointer = $3C

;; The pointer to the buffer.
Buffer = $40

;; The pointer to the members, or to one of them.
MembersPointer = $44

;; The pointer to the families' numbers in the menu's order.
MenuPointer = $48

;; The pointer to the work area.
Area = $4C

;; The pointer to the start of the files' names.
FilesStart = $50

;; The pointer to the start of the list of fonts.
FontsStart = $54

;; The pointer to the start of the list of families.
FamiliesStart = $58

;; The pointer to the start of the names.
NamesStart = $5C

; The direct page: the lists.

;; The bytes of the list of fonts.
FontsSize = $60

;; The bytes of the list of families.
FamiliesSize = $62

;; The bytes of the names.
NamesSize = $64

;; The bytes of the families' numbers in the menu's order.
MenuSize = $66

;; The number of fonts.
FontCount = $68

;; The number of families.
FamilyCount = $6A

; The direct page: the parameters of a call to the operating system.

;; The file's reference number, or the start of the pointer to the path to make a file.
FileNumber = $6C

;; The pointer to the path or to the data.
FilePointer = $6E

;; The bytes to read or write.
FileCount = $72

;; The bytes that were read or written.
FileDone = $76

;; The last parameters to make a file.
FileMade = $7A

; The direct page: values.

;; Not 0 once <FixFontMenu> has made a menu.
HasMenu = $80

;; The number of the menu's first item.
FirstItem = $82

;; The program's user ID.
User = $84

;; The family of the system font.
SystemFamily = $86

;; The style of the system font, and in the high byte its size.
SystemStyle = $88

;; The most pixels that a character of the ROM's font may reach, or 0 when the lists came from their file.
RomReach = $8A

;; The status of the font before it was installed.
StatusBefore = $8C

;; A pointer for a short time.
Pointer = $8E

; The Toolbox's calls that this code makes.

;; The number of the Toolbox's call <GetWAP>.
TOOL_GET_WAP = $0C01

;; The number of the Toolbox's call <SetWAP>.
TOOL_SET_WAP = $0D01

;; The number of the Toolbox's call NewHandle.
TOOL_NEW_HANDLE = $0902

;; The number of the Toolbox's call RestoreHandle.
TOOL_RESTORE_HANDLE = $0B02

;; The number of the Toolbox's call DisposeHandle.
TOOL_DISPOSE_HANDLE = $1002

;; The number of the Toolbox's call SetHandleSize.
TOOL_SET_HANDLE_SIZE = $1902

;; The number of the Toolbox's call SetPurge.
TOOL_SET_PURGE = $2402

;; The number of the Toolbox's call <SysBeep>.
TOOL_SYS_BEEP = $2C03

;; The number of the Toolbox's call GetROMResource.
TOOL_GET_ROM_RESOURCE = $3503

;; The number of the Toolbox's call ReleaseROMResource.
TOOL_RELEASE_ROM_RESOURCE = $3603

;; The number of the Toolbox's call <Apple2gsToolbox:GetMasterSCB>.
TOOL_GET_MASTER_SCB = $1704

;; The number of the Toolbox's call <Apple2gsToolbox:SetPort>.
TOOL_SET_PORT = $1B04

;; The number of the Toolbox's call <Apple2gsToolbox:GetPort>.
TOOL_GET_PORT = $1C04

;; The number of the Toolbox's call <Apple2gsToolbox:EmptyRgn>.
TOOL_EMPTY_RGN = $7804

;; The number of the Toolbox's call <Apple2gsToolbox:SetFont>.
TOOL_SET_FONT = $9404

;; The number of the Toolbox's call <Apple2gsToolbox:SetTextFace>.
TOOL_SET_TEXT_FACE = $9A04

;; The number of the Toolbox's call <Apple2gsToolbox:SetSysFont>.
TOOL_SET_SYS_FONT = $B204

;; The number of the Toolbox's call <Apple2gsToolbox:SetFontID>.
TOOL_SET_FONT_ID = $D004

;; The number of the Toolbox's call <Apple2gsToolbox:SetTextSize>.
TOOL_SET_TEXT_SIZE = $D204

;; The number of the Toolbox's call <Apple2gsToolbox:InflateTextBuffer>.
TOOL_INFLATE_TEXT_BUFFER = $D704

;; The number of the Toolbox's call <Apple2gsToolbox:GetROMFont>.
TOOL_GET_ROM_FONT = $D804

;; The number of the Toolbox's call <Apple2gsToolbox:GetFontLore>.
TOOL_GET_FONT_LORE = $D904

;; The number of the Toolbox's call <Multiply>.
TOOL_MULTIPLY = $090B

;; The number of the Toolbox's call <UDivide>.
TOOL_U_DIVIDE = $0B0B

;; The number of the Toolbox's call <LongDivide>.
TOOL_LONG_DIVIDE = $0D0B

;; The number of the Toolbox's call <FixRatio>.
TOOL_FIX_RATIO = $0E0B

;; The number of the Toolbox's call <Int2Dec>.
TOOL_INT2_DEC = $260B

;; The number of the Toolbox's call <Dec2Int>.
TOOL_DEC2_INT = $280B

;; The number of the Toolbox's call <CloseWindow>.
TOOL_CLOSE_WINDOW = $0B0E

;; The number of the Toolbox's call <ShowWindow>.
TOOL_SHOW_WINDOW = $130E

;; The number of the Toolbox's call <TaskMaster>.
TOOL_TASK_MASTER = $1D0E

;; The number of the Toolbox's call <BeginUpdate>.
TOOL_BEGIN_UPDATE = $1E0E

;; The number of the Toolbox's call <EndUpdate>.
TOOL_END_UPDATE = $1F0E

;; The number of the Toolbox's call <GetUpdateRgn>.
TOOL_GET_UPDATE_RGN = $300E

;; The number of the Toolbox's call <NewWindow2>.
TOOL_NEW_WINDOW2 = $610E

;; The number of the Toolbox's call <InsertMItem>.
TOOL_INSERT_M_ITEM = $0F0F

;; The number of the Toolbox's call <SetMItemName>.
TOOL_SET_M_ITEM_NAME = $3A0F

;; The number of the Toolbox's call <GetCtlTitle>.
TOOL_GET_CTL_TITLE = $0D10

;; The number of the Toolbox's call <DrawControls>.
TOOL_DRAW_CONTROLS = $1010

;; The number of the Toolbox's call <FindControl>.
TOOL_FIND_CONTROL = $1310

;; The number of the Toolbox's call <TrackControl>.
TOOL_TRACK_CONTROL = $1510

;; The number of the Toolbox's call <SetCtlValue>.
TOOL_SET_CTL_VALUE = $1910

;; The number of the Toolbox's call <GetCtlValue>.
TOOL_GET_CTL_VALUE = $1A10

;; The number of the Toolbox's call <GetCtlRefCon>.
TOOL_GET_CTL_REF_CON = $2310

;; The number of the Toolbox's call <GetCtlHandleFromID>.
TOOL_GET_CTL_HANDLE_FROM_ID = $3010

;; The number of the Toolbox's call <LESetText>.
TOOL_LE_SET_TEXT = $0B14

;; The number of the Toolbox's call <LEIdle>.
TOOL_LE_IDLE = $0C14

;; The number of the Toolbox's call <LEClick>.
TOOL_LE_CLICK = $0D14

;; The number of the Toolbox's call <LESetSelect>.
TOOL_LE_SET_SELECT = $0E14

;; The number of the Toolbox's call <LEActivate>.
TOOL_LE_ACTIVATE = $0F14

;; The number of the Toolbox's call <LEKey>.
TOOL_LE_KEY = $1114

;; The number of the Toolbox's call <LEUpdate>.
TOOL_LE_UPDATE = $1714

;; The number of the Toolbox's call <LEGetTextHand>.
TOOL_LE_GET_TEXT_HAND = $2214

;; The number of the Toolbox's call <LEGetTextLen>.
TOOL_LE_GET_TEXT_LEN = $2314

;; The number of the Toolbox's call <StopAlert>.
TOOL_STOP_ALERT = $1815

;; The number of the Toolbox's call <SortList>.
TOOL_SORT_LIST = $0A1C

;; The number of the Toolbox's call <NextMember2>.
TOOL_NEXT_MEMBER2 = $121C

;; The number of the Toolbox's call <SelectMember2>.
TOOL_SELECT_MEMBER2 = $141C

;; The number of the Toolbox's call <SortList2>.
TOOL_SORT_LIST2 = $151C

;; The number of the Toolbox's call <NewList2>.
TOOL_NEW_LIST2 = $161C
