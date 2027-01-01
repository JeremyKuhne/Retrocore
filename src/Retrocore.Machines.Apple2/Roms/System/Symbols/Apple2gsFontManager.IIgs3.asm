; rom: $9E1E-$CB52 sha256=57e23f287e54c4370018c365a6d2e48107795b797e22ce84d9d4e240cd013402
; bank: $FC
; a16: $A094-$CB09
; i16: $A099-$CACB
; data: $9E1E-$A090
; data: $B7C2-$B7E1
; data: $C989-$C990
; data: $CB13-$CB52
;; The names of the Apple IIgs's FontManager, ROM 03, $9E1E-$CB52
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu W65C816

;; The font becomes the port's.
GET_CURRENT = 1

;; The bit of <InstallFont>'s scaleWord for a font that isn't scaled.
SCALE_NEVER = 1

;; The font was scaled, or a program added it as such.
STATUS_UNREAL = 2

;; The bytes of a member of the list of sizes: a pointer's place with the size, and the flags.
SIZE_MEMBER_BYTES = 5

;; The place of the most pixels that a character may reach, from version $0101 on: fbrExtent.
FONT_REACH = 10

;; The place of the high word of <FONT_WIDTHS>, from version $0105 on.
FONT_HIGH_WIDTHS = 12

;; Return.
KEY_RETURN = 13

;; The place of the offset of the characters' offsets and widths, in words from here.
FONT_WIDTHS = 16

;; The font's block is purgeable.
STATUS_PURGEABLE = 16

;; Only base families, for the calls that choose families.
CHOOSE_BASE = 32

;; The bytes from a handle in the direct page to the pointer to its block.
POINTERS = 40

;; The place of the bytes for the file's name and its length, in this word too.
AREA_NAME_ROOM = 48

;; The place in a port of its font's handle, from the *Toolbox Reference*'s chapter 16.
PORT_FONT = 116

;; Delete.
KEY_DELETE = 127

;; The number of the Toolbox's call NewHandle.
TOOL_NEW_HANDLE = 2306

;; The number of the Toolbox's call `SetWAP`.
TOOL_SET_WAP = 3329

;; The number of the Toolbox's call DisposeHandle.
TOOL_DISPOSE_HANDLE = 4098

;; The attribute of a block that can't be moved.
ATTRIBUTE_LOCKED = 32768

;; There is no such font or family.
STATUS_NOT_FOUND = 32768

;; A window's template: rWindParam1.
RESOURCE_WINDOW = 32782

;; The bank that the code runs in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = 16515072

;; The pointer to the port.
QuickDrawPort = $00

;; A handle or a pointer for a short time.
Work = $00

;; The handle of the names of the fonts' files, one after the other, each with its length.
FilesHandle = $04

;; The handle of the font to scale.
SourceHandle = $04

.scope FMStatus

;; Not 0 if the tool set is active.
Result = $07

.endscope

.scope FMVersion

;; The version.
Result = $07

.endscope


;; The handle of the list of fonts.
FontsHandle = $08

;; The pointer to it.
SourceFont = $08

.scope AddFamily

;; The pointer to the name.
Name = $09

.endscope

.scope AddFontVar

;; <STATUS_UNREAL> for a font that the Font Manager must not scale.
Specs = $09

.endscope

.scope ChooseFont

;; <CHOOSE_BASE> for base families only.
Choose = $09

.endscope

.scope CompareMembers

;; The pointer to a member.
Second = $09

.endscope

.scope CountFamilies

;; <CHOOSE_BASE> for base families only.
Choose = $09

.endscope

.scope FMGetCurFID

;; The ID.
Result = $09

.endscope

.scope FMGetSysFID

;; The ID.
Result = $09

.endscope

.scope FMSetSysFont

;; The font's family.
Family = $09

.endscope

.scope FMStartUp

;; The tool set's direct page. The tool set is not active yet.
Page = $09

.endscope

.scope FamNum2ItemID

;; The family's number.
Number = $09

.endscope

.scope FindFamily

;; The pointer to the room for the name, or 0.
Name = $09

.endscope

.scope FindFontStats

;; The pointer to the record: the ID and the status.
Record = $09

.endscope

.scope FixFontMenu

;; <CHOOSE_BASE> for base families only.
Choose = $09

.endscope

.scope GetFamInfo

;; The pointer to the room for the name, or 0.
Name = $09

.endscope

.scope GetFamNum

;; The pointer to the name.
Name = $09

.endscope

.scope InstallFont

;; <SCALE_NEVER> to take the font that fits best as it is.
ScaleWord = $09

.endscope

.scope InstallWithStats

;; The pointer to the record.
Record = $09

.endscope

.scope ItemID2FamNum

;; The item's number.
Item = $09

.endscope

.scope SetPurgeStat

;; <STATUS_PURGEABLE>, or 0.
Status = $09

.endscope

.scope AddFontVar continued

;; The font's handle.
Handle = $0B

.endscope

.scope ChooseFont continued

;; The family to start with, 0 for the system font's.
Family = $0B

.endscope

.scope CountFamilies continued

;; The number.
Result = $0B

.endscope

.scope FMSetSysFont continued

;; The font's style, and in the high byte its size.
Style = $0B

.endscope

.scope FMStartUp continued

;; The program's user ID.
ProgramUser = $0B

.endscope

.scope FamNum2ItemID continued

;; The item's number.
Result = $0B

.endscope

.scope FixFontMenu continued

;; The number of the first item to add.
FirstNumber = $0B

.endscope

.scope InstallFont continued

;; The font's family, 0 for the system font's.
Family = $0B

.endscope

.scope ItemID2FamNum continued

;; The family's number.
Result = $0B

.endscope

.scope MakeMembers

;; <CHOOSE_BASE> for base families only, in a call that has pushed its direct page.
Choose = $0B

.endscope

.scope SetPurgeStat continued

;; The font's family.
Family = $0B

.endscope


;; The handle of the list of families.
FamiliesHandle = $0C

;; The pointer to its Macintosh's part.
SourceData = $0C

.scope AddFamily continued

;; The family's number.
Number = $0D

.endscope

.scope ChooseFont continued

;; The style to start with, and in the high byte the size.
Style = $0D

.endscope

.scope CompareMembers continued

;; The pointer to the other member, which was pushed first.
First = $0D

.endscope

.scope FindFamily continued

;; The place, from 1 on.
Position = $0D

.endscope

.scope FindFontStats continued

;; The place, from 1 on.
Position = $0D

.endscope

.scope FixFontMenu continued

;; The menu's number.
MenuNumber = $0D

.endscope

.scope GetFamInfo continued

;; The family's number, 0 for the system font's.
Number = $0D

.endscope

.scope GetFamNum continued

;; The number, or $FFFF.
Result = $0D

.endscope

.scope InstallFont continued

;; The font's style, and in the high byte its size.
Style = $0D

.endscope

.scope InstallWithStats continued

;; <SCALE_NEVER> to take the font that fits best as it is.
ScaleWord = $0D

.endscope

.scope MakeMemberText

;; The pointer to the member.
MemberPointer = $0D

.endscope

.scope SetPurgeStat continued

;; The font's style, and in the high byte its size.
Style = $0D

.endscope

.scope ChooseFont continued

;; The ID of the font that was chosen.
Result = $0F

.endscope

.scope FindChosen

;; The result of <CountFonts>, once its four words are gone.
CountResult = $0F

.endscope

.scope FindFamily continued

;; <CHOOSE_BASE> for base families only.
Choose = $0F

.endscope

.scope GetFamInfo continued

;; The family's FamStatBits, or <STATUS_NOT_FOUND>.
Result = $0F

.endscope

.scope InstallWithStats continued

;; The font's family.
Family = $0F

.endscope


;; The handle of the families' names, each with its length.
NamesHandle = $10

;; The pointer to its image.
SourceImage = $10

.scope FindChosen continued

;; The FontSpecBits.
Choose = $11

.endscope

.scope FindFamily continued

;; The family's number, or $FFFF.
Result = $11

.endscope

.scope InstallWithStats continued

;; The font's style, and in the high byte its size.
Style = $11

.endscope

.scope FindChosen continued

;; The family, 0 for the system font's.
Family = $13

.endscope


;; The handle of a font.
FontHandle = $14

;; The pointer to its characters' offsets and widths.
SourceWidths = $14

.scope FindChosen continued

;; The style, and in the high byte the size. With a family of 0, 0 is for the system font's.
Style = $15

.endscope

.scope MakeMemberText continued

;; The pointer to the text.
Result = $15

.endscope


;; The handle of the buffer to read files.
BufferHandle = $18

;; The pointer to its characters' places in the image.
SourcePlaces = $18

;; The handle of the members of the list of families. <FixFontMenu> keeps the block for the families' numbers.
MembersHandle = $1C

;; The handle of the new font.
ScaledHandle = $1C

;; The handle of the families' numbers in the order of the menu, a word each.
MenuHandle = $20

;; The pointer to it.
ScaledFont = $20

;; The handle of the work area.
AreaHandle = $24

;; The pointer to its Macintosh's part.
ScaledData = $24

.scope StartScaling

;; The pointer to the port, in QuickDraw II's first direct page.
Port = $24

.endscope


;; The pointer to its image.
ScaledImage = $28

;; A pointer for a short time.
Source = $28

;; The pointer to the files' names, or to one of them.
Files = $2C

;; The pointer to its characters' offsets and widths.
ScaledWidths = $2C

;; The pointer to the list of fonts, or to an entry.
Fonts = $30

;; The pointer to its characters' places in the image.
ScaledPlaces = $30

;; The pointer to the list of families, or to an entry.
Families = $34

;; The handle of the table of scaled values.
TableHandle = $34

;; The pointer to the families' names, or to one of them.
NamesPointer = $38

;; The pointer to it: a word for each value from 0 on.
TablePointer = $38

;; The pointer to a font.
FontPointer = $3C

;; The handle of the block for <Apple2gsToolbox:GetFontLore>.
LoreHandle = $3C

;; The pointer to the buffer.
Buffer = $40

;; The pointer to what <Apple2gsToolbox:GetFontLore> stored.
FontLore = $40

;; The pointer to the members, or to one of them.
MembersPointer = $44

;; A value for a short time.
Value = $44

;; The font's first character.
FirstCharacter = $48

;; The pointer to the families' numbers in the menu's order.
MenuPointer = $48

;; The font's last character.
LastCharacter = $4A

;; The pointer to the work area.
Area = $4C

;; The lines of the font to scale.
SourceHeight = $4C

;; The bytes of a table with a word for each character, and two more.
CharacterBytes = $4E

;; The pointer to the start of the files' names.
FilesStart = $50

;; The bytes to the characters' offsets and widths, which <FONT_WIDTHS> has in words.
WidthsOffset = $50

;; The high word of this offset.
WidthsBank = $52

;; The pointer to the start of the list of fonts.
FontsStart = $54

;; The new font's lines above the base line.
ScaledAscent = $56

;; The pointer to the start of the list of families.
FamiliesStart = $58

;; Its lines below the base line.
ScaledDescent = $58

;; All of its lines.
ScaledHeight = $5A

;; The pointer to the start of the names.
NamesStart = $5C

;; The bytes of a line of the font to scale.
SourceRowBytes = $5C

;; The bytes of a line of the new font.
ScaledRowBytes = $5E

;; The bytes of the list of fonts.
FontsSize = $60

;; The bytes of the new font's image.
ImageBytes = $60

;; The bytes of the list of families.
FamiliesSize = $62

;; Twice the number of the character, from the first one on.
Character = $64

;; The bytes of the names.
NamesSize = $64

;; The place of the last word of a table.
LastPlace = $66

;; The bytes of the families' numbers in the menu's order.
MenuSize = $66

;; The number of fonts.
FontCount = $68

;; The new character's place in the line, in pixels.
ScaledPlace = $68

;; The number of families.
FamilyCount = $6A

;; The width of the character's image.
SourceWidth = $6A

;; The file's reference number, or the start of the pointer to the path to make a file.
FileNumber = $6C

;; The width of the new character's image.
ScaledWidth = $6C

;; The pointer to the path or to the data.
FilePointer = $6E

;; The new size divided by the old one.
WholePart = $6E

;; What the division leaves.
Remainder = $70

;; The bytes to read or write.
FileCount = $72

;; What is left so far for the next value.
Rest = $72

;; The scaled value so far.
ScaledValue = $74

;; The bytes that were read or written.
FileDone = $76

;; The largest value to scale.
LargestValue = $76

;; The place of the table's last value.
LastValue = $78

;; The last parameters to make a file.
FileMade = $7A

;; The size of the new font.
NewSize = $7A

;; The size of the font to scale.
OldSize = $7C

;; The program's user ID.
ScaleUser = $7E

;; Not 0 once <FixFontMenu> has made a menu.
HasMenu = $80

;; What decides when the next line of the new font comes.
RowRest = $80

;; The number of the menu's first item.
FirstItem = $82

;; What decides when the next pixel comes.
PixelRest = $82

;; The handle of the room for two lines of a character.
RowsHandle = $84

;; The program's user ID.
User = $84

;; The family of the system font.
SystemFamily = $86

;; The bytes of the character's line, or while they are counted the place of its first word.
SourceWordBytes = $88

;; The style of the system font, and in the high byte its size.
SystemStyle = $88

;; The most pixels that a character of the ROM's font may reach, or 0 when the lists came from their file.
RomReach = $8A

;; The same for the new character.
ScaledWordBytes = $8C

;; The status of the font before it was installed.
StatusBefore = $8C

;; A pointer for a short time.
Pointer = $8E

;; The number of a size's digits.
DigitCount = $92

;; 0 for lines of 320 pixels, and 8 for 640: the offset in <DialogWindows> and <AlertRectangles>.
WideMode = $96

;; The pointer to the dialog's window, or the handle of its resource before.
DialogWindow = $98

;; The handle of the control with the size to edit.
SizeEditor = $9C

;; The place of the next word of the character's line.
SourcePlace = $9C

;; The pointer to the room for the character's line.
SourceRow = $9E

.scope AddFamily continued

;; The bytes of the list of families with the new one.
NewFamiliesSize = $A0

.endscope

.scope AddFontVar continued

;; The bit for the status.
Unreal = $A0

.endscope

.scope CountFamilies continued

;; The families that count.
Count = $A0

.endscope


;; The `TaskMaster`'s record of an event: the kind, the message, the ticks, the place, the modifiers, the task's data
;; and the mask.
EventRecord = $A0

.scope FMGetCurFID continued

;; The family, the style and the size of the font.
FontLore = $A0

.endscope

.scope FMShutDown

;; The number of the font.
Index = $A0

.endscope

.scope FindBest

;; The pointer to the best entry so far, or 0.
Best = $A0

.endscope

.scope FindFamily continued

;; The base families so far.
Count = $A0

.endscope

.scope FindFontStats continued

;; Not 0 to load the font, for <LoadFont>.
Load = $A0

.endscope

.scope FixFontMenu continued

;; The menu's number.
MenuToFix = $A0

.endscope

.scope GetFamNum continued

;; Twice the family's place.
Twice = $A0

.endscope

.scope InstallWithStats continued

;; The family, the style and the size of the port's font.
FontLore = $A0

.endscope

.scope MakeMembers continued

;; The families to do.
FamiliesLeft = $A0

.endscope

.scope SetPurgeStat continued

;; The bit for the status.
Purgeable = $A0

.endscope

.scope AddFamily continued

;; The bytes of the names with the new one.
NewNamesSize = $A2

.endscope

.scope AddFontVar continued

;; The bytes of the list with the new font.
NewSize = $A2

.endscope

.scope FindChosen continued

;; The place, or $FFFF.
Place = $A2

.endscope

.scope FindFamily continued

;; Twice the place.
Twice = $A2

.endscope

.scope FixFontMenu continued

;; The families to do.
Left = $A2

.endscope

.scope GetFamNum continued

;; The name's length and first character.
Start = $A2

.endscope


;; The pointer to the room for the new character's line.
ScaledRow = $A2

.scope FindBest continued

;; Its style.
BestStyle = $A4

.endscope

.scope FindChosen continued

;; The fonts so far.
Count = $A4

.endscope

.scope MakeMembers continued

;; The same as <Choose>.
ChooseBits = $A4

.endscope

.scope FindBest continued

;; Its size, in the high byte.
BestSize = $A6

.endscope

.scope FindChosen continued

;; The style.
WantedStyle = $A6

.endscope


;; The number of files in the fonts' folder.
FolderCount = $A6

.scope InstallWithStats continued

;; The error of <InstallFont>, or 0.
Error = $A6

.endscope


;; The narrower width divided by the wider one, as a fraction of 65,536.
Ratio = $A6

;; The number of font files that were found.
FileFonts = $A8

.scope FindBest continued

;; The style of the entry.
ThisStyle = $A8

.endscope

.scope FindChosen continued

;; The size, in the high byte.
WantedSize = $A8

.endscope


;; The pointer to the character's line in the image.
SourceLine = $A8

.scope FindBest continued

;; The size of the entry, in the high byte.
ThisSize = $AA

.endscope


;; The number of the font to do, or those left to compare.
Index = $AA

;; Twice the number of fonts that the lists need room for.
CountTimes2 = $AC

.scope InstallFont continued

;; The style to look for.
WantedStyle = $AC

.endscope


;; The pointer to the new character's line in the image.
ScaledLine = $AC

;; Eight times that number.
CountTimes8 = $AE

.scope InstallFont continued

;; The size to look for, in the high byte.
WantedSize = $AE

.endscope


;; The pixels for the next word.
CarriedBits = $B0

;; Sixteen times that number.
CountTimes16 = $B0

.scope InstallFont continued

;; The family to look for.
WantedFamily = $B0

.endscope

.scope FindBest continued

;; How well the best entry fits.
BestFit = $B2

.endscope

.scope InstallFont continued

;; The offset of the family's name in the names.
FoundName = $B2

.endscope


;; The pixels for the word after it.
NextBits = $B2

;; What <Apple2gsToolbox:GetROMFont> stores: the family, the style, the size, the handle, the pointer to the name and
;; the most pixels that a character may reach.
RomFont = $B2

;; A word of the line.
Bits = $B4

.scope FindBest continued

;; How well the entry fits.
ThisFit = $B4

.endscope

.scope InstallFont continued

;; The font's status.
FoundStatus = $B4

.endscope

.scope FindBest continued

;; The number of the entry.
Index = $B6

.endscope


;; Twice the number of pixels to move by.
ShiftDistance = $B6

.scope FindBest continued

;; The number of the best entry's styles.
StyleCount = $B8

.endscope


;; The pixels of the first word that are the character's.
FirstMask = $B8

.scope OpenDialog

;; The style's bits that are left.
StyleLeft = $B8

.endscope


;; The handle of the control of a click.
ClickedControl = $BA

.scope InstallFont continued

;; The first error, or 0.
FirstError = $BA

.endscope


;; The pixels of the last word that are the character's.
LastMask = $BA

.scope AddScaledFont

;; The bytes of the list with the new font.
NewSize = $BC

.endscope


;; The place of the last word.
LastWord = $BC

.scope GetFont

;; The bytes of the font in its file.
FontSize = $BE

.endscope


;; The handle of the check box for no style.
PlainBox = $BE

;; The pixels of the new character's last word that are its own.
ScaledLastMask = $BE

.scope GetFont continued

;; The bytes of the family's name in the file.
NameSize = $C0

.endscope


;; The place of the new character's last word.
ScaledLastWord = $C0

;; The pointer to the name of the folder's entry, with its length.
EntryName = $C2

.scope GetFont continued

;; What to do.
How = $C2

.endscope


;; The words for the character's line.
SourceRowRoom = $C2

;; The handles of the check boxes for the styles, from bold on.
StyleBoxes = $C2

.scope GetFont continued

;; The bytes of the file.
FileSize = $C4

.endscope


;; The words that are counted for the new character's line. The room has at least twice as many.
ScaledRowRoom = $C4

;; The number of the new font's line.
Line = $C6

;; The pointer to a file's name in the lists of the file.
ListedName = $C6

;; The place of the next word of the new character's line.
StorePlace = $C8

;; The length of the entry's name.
EntryLength = $CA

;; The pixels until that word is full.
PixelsToStore = $CA

;; The length of the name in the list.
ListedLength = $CC

;; The number of set pixels that become one.
PixelsSet = $CC

;; An error, while blocks are disposed of.
Error = $CE

;; The next pixels of the character's line.
SourceBits = $CE

;; The reference number of the file with the lists.
ListsFile = $D0

;; The pixels that are left in them.
PixelsLeft = $D0

;; The reference number of the fonts' folder.
Folder = $D2

;; The new character's pixels so far.
ScaledBits = $D2

;; The bytes of the files' names.
FilesSize = $D4

;; The files that have the same dates as in the lists.
Matching = $D6

;; The bytes of the dates.
DatesSize = $D8

;; How the width changes, for <ScaleRows>.
Kind = $D8

;; The handle of the files' dates.
DatesHandle = $DA

.scope FillSizes

;; The fonts that were looked at, and then the sizes to look at.
Left = $DA

.endscope


;; The items to look at.
Left = $DA

;; The offset of a check box's handle.
BoxOffset = $DC

;; Not 0 once the user has cancelled the dialog.
Cancelled = $DE

;; The pointer to the dates of a file.
Dates = $DE

;; The number of the chosen family.
ChosenFamily = $E0

;; The chosen style.
ChosenStyle = $E2

;; The pointer to the first dates.
DatesStart = $E2

;; The chosen size.
ChosenSize = $E4

;; The pointer to the dates of the folder's entry.
EntryDates = $E6

;; The handle of the control with the families.
FamilyControl = $E6

;; The handle of the control with the sizes.
SizeControl = $EA

;; The vector that shifts the word in A right within a word. X has twice the number of pixels.
ShiftWordByVector = $E01E84

;; The vector that gives what such a shift of the word in A moves out to the next word. X has twice the number of
;; pixels.
ShiftCarryByVector = $E01E8C

;; The vector that goes to a function of a system tool set. A program calls it with the function's number in X, whose
;; low byte is the tool set's.
ToolDispatcher = $E10000

;; The operating system's entry for calls whose parameters are on the stack: the pointer to the parameter block and
;; the call's number.
SystemStackEntry = $E100B0

;; The functions of the tool set, for the Tool Locator: the count and the address before each.
FontFunctions = $FC9E1E

;; What the work area starts with: first the parameters to read an entry of the fonts' folder.
WorkAreaTemplate = $FC9E92

;; The room for a file's name: its bytes, the name's length and the name.
EntryNameRoom = $FC9EC2

;; The path of a font's file. The length and the file's name come later.
FontPath = $FC9ED6

;; The name of the file with the lists.
ListsFileName = $FC9EF5

;; The menu's item for a family. The bytes after the "\H" are the item's number, and the name comes later.
FamilyItem = $FC9F00

;; The alert for a size that isn't valid. The rectangle comes later.
SizeAlert = $FC9F10

;; The button of the alert.
AlertButton = $FC9F2A

;; The text of the alert.
AlertMessage = $FC9F42

;; The list record of the families: the rectangle, the count, the members to show, the type, the first member, the
;; control's handle, the routine to draw a member, the height of a member, its record's bytes, the pointer to the
;; members, and two values that aren't used: the first is the place of <FamilyClicked>.
FamilyList = $FC9F5A

;; The list record of the sizes, like <FamilyList>.
SizeList = $FC9F82

;; The numbers of the resources with the dialog's window, for lines of 320 and of 640 pixels. 8 bytes are between the
;; two.
DialogWindows = $FC9FAA

;; The room for the members with the sizes.
SizeMembers = $FC9FBA

;; The room for a size as text. The work area ends here.
SizeText = $FC9FF6

;; Two rectangles that nothing uses.
FormerRectangles = $FC9FFA

;; The rectangles of the alert, for lines of 320 and of 640 pixels.
AlertRectangles = $FCA00A

;; The pointers to the names of the check boxes. Nothing uses them: the resources have names.
StyleNames = $FCA01A

;; The name of the alert's button.
OkText = $FCA032

;; The name of the button that cancels. Nothing uses it.
CancelText = $FCA035

;; The name of the check box for no style.
PlainText = $FCA03C

;; The name of the check box for bold.
BoldText = $FCA042

;; The name of the check box for italic.
ItalicText = $FCA047

;; The name of the check box for underlined text.
UnderlineText = $FCA04E

;; The name of the check box for outlined text.
OutlineText = $FCA058

;; The name of the check box for text with a shadow.
ShadowText = $FCA060

;; The message for a size that isn't valid.
SizeMessage = $FCA067

;; FMBootInit: does nothing.
;; Out: A = 0, carry = clear
FMBootInit = $FCA091

;; FMStartUp: makes the lists of the fonts and of their families. It reads the file FONT.LISTS, and checks the names
;; and the dates of the files in the fonts' folder against it. If anything differs, it reads all the fonts' files, and
;; writes the lists.
;;
;; The routines that make a block return NewHandle's error in X, but this call takes it from A, where the handle's
;; high word is by then.
;; In: A = the tool set's work area, 0 if it hasn't started
;; Out: A = the error or 0, carry = set for an error in A
FMStartUp = $FCA094

;; Makes the lists, with the ROM's font as the first and then from the start of each font's file.
;; Out: carry = set for an error in A
BuildLists = $FCA1A7

;; Makes room in the lists for the ROM's font and as many fonts as there are files in the folder.
;; In: FolderCount = the number of files
;; Out: carry = set for an error in A
GrowLists = $FCA33C

;; Has each list's block take only the room that it needs, and stores the lists' sizes.
TrimLists = $FCA3BC

;; Stores the pointers to the starts of the lists.
KeepStarts = $FCA415

;; Opens the fonts' folder.
;; Out: carry = set for an error in A
OpenFolder = $FCA421

;; Finds the fonts' files in the folder, and stores their names and their dates. The ROM's font is the first, with a
;; name of one zero byte and dates of 0.
;; Out: carry = set for an error in A
ReadFolder = $FCA448

;; Makes the blocks for the lists, with 10 bytes each until their sizes are known.
;; Out: carry = set for an error
AllocateLists = $FCA527

;; Closes the fonts' folder.
CloseFolder = $FCA5A6

;; Locks the files' dates, and loads the pointer to them.
LockDates = $FCA5AE

;; Unlocks the files' dates.
UnlockDates = $FCA5C4

;; Goes on with the dates of the next file.
NextDates = $FCA5CF

;; Finds the name of the folder's entry in the list from the file.
;; In: ListedName = the pointer to the first name
;; Out: A = the place of the file, carry = set when it isn't in the list
FindFile = $FCA5DF

;; Reads the start of the file with the lists, the files' names and the dates, and compares them with the ROM's font
;; and the fonts' folder.
;; Out: carry = set when the file isn't right, which is then empty, or for an error in A, with the file as it was
CheckLists = $FCA620

;; Makes the work area.
;; Out: carry = set for an error in X
MakeWorkArea = $FCA7E3

;; Opens the file with the lists, or makes an empty one.
;; Out: carry = set for an error in A, or with 0 in A for a new file
OpenListsFile = $FCA841

;; Reads the lists from the file.
;; Out: carry = set for an error in A
ReadLists = $FCA8C1

;; Closes the file with the lists.
CloseListsFile = $FCA958

;; Writes the lists to the file.
;; Out: carry = set for an error in A
WriteLists = $FCA960

;; FMShutDown: makes the ROM's font the system font, disposes of the fonts that it loaded or scaled from those, has
;; the ones that a program added or that were scaled from such fonts be purgeable, and disposes of the lists.
;; In: A = the tool set's work area, 0 if it hasn't started
;; Out: A = the error or 0, carry = set for an error
FMShutDown = $FCAA24

;; FMVersion: puts the version in the caller's result: 3.0.
;; Out: A = 0, carry = clear
FMVersion = $FCAAE2

;; FMReset: does nothing while the tool set isn't active, and returns an error otherwise.
;; In: A = the tool set's work area, 0 if it hasn't started
;; Out: A = the error or 0, carry = set for an error
FMReset = $FCAAEA

;; FMStatus: puts the tool set's work area in the caller's result. It is 0 for a tool set that isn't active.
;; In: A = the tool set's work area
;; Out: A = 0, carry = clear
FMStatus = $FCAAFC

;; CountFamilies: puts the number of families, all or the base families, in the caller's result.
;; Out: A = 0, carry = clear
CountFamilies = $FCAB01

;; FindFamily: puts the number and the name of the family at a place in the list, or in a list of the base families,
;; in the caller's result.
;; Out: A = 0, carry = clear
FindFamily = $FCAB38

;; GetFamInfo: puts the name and the status of a family in the caller's results.
;; Out: A = the error or 0, carry = set for an error
GetFamInfo = $FCABC8

;; GetFamNum: puts the number of the family with a name in the caller's result.
;; Out: A = the error or 0, carry = set for an error
GetFamNum = $FCAC38

;; AddFamily: adds a family to the list, which isn't a base family.
;; Out: A = the error or 0, carry = set for an error
AddFamily = $FCACA6

;; InstallFont: finds the font that fits best, loads it if it isn't in memory, scales it if it has another size, and
;; makes it the port's font.
;;
;; Where no font fits, or an error comes up, it tries the system font's family with the size, then the system font's
;; style too, and at last the system font itself. It ends with the first error.
;; Out: A = the error or 0, carry = set for an error
InstallFont = $FCAD6F

;; Has <LoadSysFont> make the system font the port's, as a call with an address on the stack.
InstallSystemFont = $FCAE7B

;; Finds the font that fits best, and leaves <Fonts> at its entry.
;; The family is in <InstallFont::WantedFamily>, the styles that the font may have in <InstallFont::WantedStyle>, and
;; the size in <InstallFont::WantedSize>.
;; Out: carry = set when no font fits
FindBest = $FCAE81

;; Counts the styles.
;; In: A = the styles
;; Out: A = their number
CountStyles = $FCAFB0

;; SetPurgeStat: has a font in memory be purgeable or not.
;; Out: A = the error or 0, carry = set for an error
SetPurgeStat = $FCAFBF

;; CountFonts: puts the number of fonts that a FontSpecBits word and an ID choose in the caller's result.
;; Out: A = the error or 0, carry = set for an error
CountFonts = $FCB045

;; Finds the font at a place among those that a FontSpecBits word and an ID choose. For <CountFonts>, which it ends,
;; it counts them.
;; In: A = the place, or $FFFF to count
;; For a family or a size that isn't valid, it ends the caller's call with the error.
;; Out: carry = set when there are not so many
FindChosen = $FCB051

;; FindFontStats: puts the ID and the status of the font at a place among those that a FontSpecBits word and an ID
;; choose in the program's record.
;; Out: A = the error or 0, carry = set for an error
FindFontStats = $FCB165

;; LoadFont: does what <FindFontStats> does, and also loads the font and makes it the port's.
LoadFont = $FCB1C9

;; LoadSysFont: makes the system font the port's.
;; Out: A = 0, carry = clear
LoadSysFont = $FCB1D1

;; AddFontVar: adds a font of the program's to the list, and makes it the port's.
;; Out: A = the error or 0, carry = set for an error
AddFontVar = $FCB1F0

;; FMSetSysFont: makes a font the system font. It loads it, and it is not purgeable.
;; Out: A = the error or 0, carry = set for an error
FMSetSysFont = $FCB2CD

;; FMGetSysFID: puts the ID of the system font in the caller's result.
;; Out: A = 0, carry = clear
FMGetSysFID = $FCB32B

;; FMGetCurFID: puts the ID of the port's font in the caller's result.
;; Out: A = 0, carry = clear
FMGetCurFID = $FCB33C

;; Has a font be in memory, and maybe be the port's.
;; In: A = what to do, Fonts = the pointer to the font's entry
;; Out: carry = set for an error in X
GetFont = $FCB36F

;; Opens the file of a font, and goes to where the font starts in it, after the family's name.
;; Out: GetFont::FontSize = the bytes of the font, carry = set for an error in X
OpenFontFile = $FCB43C

;; InstallWithStats: does what <InstallFont> does, and puts the ID and the status of the font that it took in the
;; program's record. The status is the one from before the call.
;; Out: A = the error or 0, carry = set for an error
InstallWithStats = $FCB4D5

;; Has <InstallFont> install a font, as a call with an address on the stack.
InstallWithPage = $FCB53B

;; FixFontMenu: adds the names of the font families to a menu, in the order of the alphabet, and keeps the families'
;; numbers in that order.
;;
;; The error of NewHandle is lost, a bug of Apple's: <UnlockArea> stores another number in X.
;; Out: A = 0, or $24 for an error, carry = set for an error
FixFontMenu = $FCB541

;; ItemID2FamNum: puts the number of the family of an item in the font menu in the caller's result.
;; Out: A = the error or 0, carry = set for an error
ItemID2FamNum = $FCB5FD

;; FamNum2ItemID: puts the number of a family's item in the font menu in the caller's result.
;; Out: A = the error or 0, carry = set for an error
FamNum2ItemID = $FCB631

;; ChooseFont: shows a dialog to choose a font's family, style and size, and installs the font. The caller's result is
;; its ID, or 0 if the user cancels.
;; Out: A = the error or 0, carry = set for an error
ChooseFont = $FCB66C

;; Where <ChooseFont> goes on for the controls of its dialog, by the numbers in their reference values: none, the
;; families, the sizes, the size to edit, OK, Cancel, no style, a style, and nothing for the others.
ControlActions = $FCB7C2

;; The user has chosen the font: ends the dialog, or shows the alert if the size isn't valid.
ChooseDone = $FCB7E2

;; Has <InstallFont> install a font, as a call with an address on the stack.
InstallChosen = $FCB868

;; The user has cancelled: ends the dialog with 0.
ChooseCancel = $FCB86E

;; The user has clicked the check box for no style: checks it, and takes the checks of the others away.
PlainClicked = $FCB879

;; The user has clicked the check box of a style: changes it, and takes the check of the one for no style away. It
;; stays away when no style is left.
StyleClicked = $FCB8A5

;; The user has clicked a family: shows its sizes.
FamilyClicked = $FCB8D2

;; The user has clicked a size: shows it as the size to edit too.
SizeClicked = $FCB907

;; The user has clicked the size to edit, or a place without a control.
SizeTextClicked = $FCB955

;; The user has pressed a key: Return ends the dialog, and digits and the keys to edit go to the size.
KeyPressed = $FCB975

;; Makes the dialog's window from its resource, fills its lists, and checks the boxes for the style to start with.
OpenDialog = $FCB9CE

;; Fills the list of sizes with those of the real fonts of the chosen family, sorts it, and selects the chosen size.
FillSizes = $FCBB7B

;; Takes the chosen size from the text that the user has edited.
ReadSize = $FCBC4C

;; Has the size to edit be the one of <WriteSize>.
SetSizeText = $FCBC95

;; Selects all of the size to edit.
SelectSizeText = $FCBCC1

;; Selects the size to edit, and shows the alert for one that isn't valid.
ShowSizeAlert = $FCBCDC

;; Makes the members of the list of families, and sorts them. The names stay locked.
;; Out: carry = set for an error in X
MakeMembers = $FCBD17

;; Has <CountFamilies> count the families, as a call with an address on the stack.
CountForMembers = $FCBDA6

;; Draws the contents of the dialog's window, for the `TaskMaster`.
DrawDialog = $FCBDAC

;; Gives the text of a member of the list of sizes, for the List Manager.
SizeMemberText = $FCBE04

;; Writes the size of a member as text, and puts the pointer to it in the caller's result.
MakeMemberText = $FCBE09

;; Compares two members of the list of sizes, for the List Manager.
CompareSizes = $FCBE49

;; Compares the sizes of two members.
;; Out: carry = set if the second is as large as the first, or larger
CompareMembers = $FCBE4E

;; Writes a size as text to the work area.
;; In: A = the size
WriteSize = $FCBE65

;; Makes a file.
;; In: FileNumber = the first of the parameters
;; Out: carry = set for an error in A and X
MakeFile = $FCBEAD

;; Opens a file.
;; In: FileNumber = the first of the parameters
;; Out: carry = set for an error in A and X
OpenFile = $FCBEBF

;; Reads from a file.
;; In: FileNumber = the first of the parameters
;; Out: carry = set for an error in A and X
ReadFile = $FCBED1

;; Writes to a file.
;; In: FileNumber = the first of the parameters
;; Out: carry = set for an error in A and X
WriteFile = $FCBEE3

;; Closes a file.
;; In: FileNumber = the first of the parameters
;; Out: carry = set for an error in A and X
CloseFile = $FCBEF5

;; Sets the place in a file.
;; In: FileNumber = the first of the parameters
;; Out: carry = set for an error in A and X
SetFilePlace = $FCBF07

;; Reads the size of a file, into <FilePointer>.
;; In: FileNumber = the first of the parameters
;; Out: carry = set for an error in A and X
GetFileSize = $FCBF19

;; Sets the end of a file to <FilePointer>.
;; In: FileNumber = the first of the parameters
;; Out: carry = set for an error in A and X
SetFileEnd = $FCBF2B

;; Reads the entry of the fonts' folder that the work area's parameters ask for.
;; Out: carry = set for an error in A
ReadEntry = $FCBF3D

;; Makes a block that belongs to the program.
;; In: A = the bytes
;; Out: A = the low word of the handle, X = its high word or the error, carry = set for an error
MakeBlock = $FCBF49

;; Loads the handle of an entry's font.
;; Out: zero = set when it has none
GetFontHandle = $FCBF65

;; Checks whether the font's block is still in memory.
;; Out: zero = set when it was purged
CheckBlock = $FCBF75

;; Checks the ID of a font. A family of 0 becomes the system font's, and with a style and a size of 0 these do too.
;; In: Y = the family, A = the style, and in the high byte the size
;; Out: A = the style and the size, Y = the family, X = the error, carry = set for an error
CheckID = $FCBF7D

;; Compares an entry's ID with the system font's.
;; Out: zero = set for the system font
IsSystemFont = $FCBFA6

;; Copies a family's name, or as much of it as the list takes.
;; In: Source = the pointer to the name, NamesPointer = the place for it
CopyFamilyName = $FCBFB4

;; Makes the path of the file whose name <Files> points to.
MakeFontPath = $FCBFD9

;; Makes a font the port's: QuickDraw II gets the font, enough room to draw its characters, and its ID, style and
;; size.
;; In: FontHandle = the handle, FontPointer = the pointer to the font, Fonts = the pointer to its entry
SetPortFont = $FCC017

;; Goes on with the next file's name.
NextFile = $FCC07A

;; Goes on with the next entry of the list of fonts.
NextFont = $FCC08D

;; Goes on with the next entry of the list of families.
NextFamily = $FCC09D

;; Goes on with the next family's name.
NextName = $FCC0AD

;; Goes on with the next member of the list of families.
NextMember = $FCC0C0

;; Goes on with the next family's number in the menu's order.
NextMenuNumber = $FCC0D0

;; Locks the files' names, and loads the pointer.
LockFiles = $FCC0E0

;; Unlocks the files' names.
UnlockFiles = $FCC0E6

;; Locks the list of fonts, and loads the pointer.
LockFonts = $FCC0EC

;; Unlocks the list of fonts.
UnlockFonts = $FCC0F2

;; Locks the list of families, and loads the pointer.
LockFamilies = $FCC0F8

;; Unlocks the list of families.
UnlockFamilies = $FCC0FE

;; Locks the families' names, and loads the pointer.
LockNames = $FCC104

;; Unlocks the families' names, unless there is a menu, whose items point to them.
UnlockNames = $FCC10A

;; Locks the font, and loads the pointer.
LockFont = $FCC115

;; Unlocks the font.
UnlockFont = $FCC11B

;; Locks the buffer, and loads the pointer.
LockBuffer = $FCC121

;; Unlocks the buffer. Nothing calls it.
UnlockBuffer = $FCC127

;; Locks the members of the list of families, and loads the pointer.
LockMembers = $FCC12D

;; Unlocks the members of the list of families.
UnlockMembers = $FCC133

;; Locks the families' numbers in the menu's order, and loads the pointer.
LockMenu = $FCC139

;; Unlocks the families' numbers in the menu's order.
UnlockMenu = $FCC13F

;; Locks the work area, and loads the pointer.
LockArea = $FCC145

;; Unlocks the work area.
UnlockArea = $FCC14B

;; Locks a block, and stores the pointer to it <POINTERS> bytes after its handle.
;; In: X = the place of the handle in the direct page
LockBlock = $FCC151

;; Unlocks a block.
;; In: X = the place of the handle in the direct page
UnlockBlock = $FCC16F

;; Ends a call without parameters and without an error.
;; Out: A = 0, carry = clear
EndPlain = $FCC182

;; Ends a call with 4 bytes of parameters, without an error.
;; Out: A = 0, carry = clear
EndWithTwoWords = $FCC189

;; Ends a call with 4 bytes of parameters.
;; In: X = the error
;; Out: A = the error, carry = set for an error
FailWithTwoWords = $FCC190

;; Ends a call with 6 bytes of parameters, without an error.
;; Out: A = 0, carry = clear
EndWithThreeWords = $FCC197

;; Ends a call with 6 bytes of parameters.
;; In: X = the error
;; Out: A = the error, carry = set for an error
FailWithThreeWords = $FCC19E

;; Adds a font of <ScaleFont> to the list, and makes it the port's.
;; In: A = the low word of its handle, X = its high word
;; Out: carry = clear
;;
;; It doesn't come back when the list can't grow, a bug of Apple's: it takes 4 bytes more off the stack than it has
;; there, its return address among them.
AddScaledFont = $FCC1A5

;; Makes a font of another size from the port's font. Pixels that fall together become one that is set if any of them
;; was.
;; In: X = the size of the port's font, Y = the size of the new one, A = the program's user ID
;; Out: A = the low word of the new font's handle, X = its high word, or carry = set for an error in A
ScaleFont = $FCC24A

;; Loads the port's font: its handle and the pointer to it.
;;
;; With bit 15 of its high word, what the port has is the handle of a block with the font's own handle 10 bytes from
;; its start. The documents don't have this.
GetSourceFont = $FCC305

;; Locks the port's font, and loads the pointers to its Macintosh's part and its image, and the characters it has.
LockSource = $FCC344

;; Reads the font's lore, loads the pointers to its tables, and makes the block for the table of scaled values.
;; Out: carry = set for an error in A
MakeWorkBlocks = $FCC390

;; Measures the new font, and makes its block.
;; Out: carry = set for an error in A
MakeScaledFont = $FCC47F

;; Loads the pointers into the new font: to its Macintosh's part, its image, its characters' places, and their offsets
;; and widths.
;; Out: carry = set for an error in A
SetScaledPointers = $FCC557

;; Stores the records at the start of the new font.
;; Out: carry = clear
StoreHeads = $FCC5A3

;; Clears the new font's image.
ClearImage = $FCC680

;; Stores the new characters' places, offsets and widths, and draws their images.
MakeCharacters = $FCC6AC

;; Makes the table of the scaled values, each rounded up: the new size's part of the old size is added again and
;; again.
MakeTable = $FCC724

;; Scales a value.
;; In: A = the value, which is <LargestValue> at most
;; Out: A = the scaled value
Scale = $FCC76C

;; Has the direct page be the third of QuickDraw II's, and stores the pointer to the port, the sizes and the user ID
;; there.
;; In: X = the old size, Y = the new size, A = the user ID
StartScaling = $FCC771

;; Makes the room for a line of a character, before and after it is scaled. It doesn't check for an error of
;; <TOOL_NEW_HANDLE>.
;; Out: carry = set when the second line starts in the next bank, which <ScaleFont> takes for an error, a bug of
;;   Apple's
MakeRows = $FCC7A2

;; Draws a character of the new font.
;; In: Value = its place in the old image, SourceWidth = its width there, ScaledPlace = its new place, ScaledWidth =
;;   its new width
ScaleCharacter = $FCC7FC

;; Disposes of the room for the lines.
DisposeRows = $FCC8D2

;; Makes the masks of a character's first and last words, and finds how its width changes.
PrepareCharacter = $FCC8E0

;; Adds the pixels of the lines that fall together with this one.
AddLines = $FCC960

;; Makes the new character's line from the old one's.
ScaleRow = $FCC984

;; The routines for a character of the same width and place, of the same width, of a greater width and of a smaller
;; one.
ScaleRows = $FCC989

;; Copies a line.
CopyRow = $FCC991

;; Copies a line with its pixels moved in the words.
MoveRow = $FCC99E

;; Makes a line that is narrower: one pixel from one or more.
NarrowRow = $FCCA11

;; Makes a line that is wider: one or more pixels from one.
WidenRow = $FCCA98

;; The pixels from a place in a word on, for the places 0 to 15, with the word's first byte first.
FirstMasks = $FCCB13

;; The pixels up to a place in a word, in the same way.
LastMasks = $FCCB33

;; Ends a call without an error, with the direct page to pull. Y has the bytes of the parameters.
EndCallWithoutError = $FEFCB0

;; Ends a call with the direct page to pull. X has the error or 0, and Y the bytes of the parameters.
EndCallWithPage = $FEFCB3

;; Ends a call: moves the two return addresses over the parameters, and returns with the error in A and the carry set
;; if there is one. X has the error or 0, and Y the bytes of the parameters.
EndCall = $FEFCB4

;; Ends a call without an error. Y has the bytes of the parameters.
EndPlainCall = $FEFCED

