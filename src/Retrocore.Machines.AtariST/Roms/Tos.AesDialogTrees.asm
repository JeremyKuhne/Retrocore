; retrocore: style=strict
;; TOS: THE AES'S RESOURCE
;;
;; What <CopyResources> copies to memory: how far it is to the Desktop's resource, to the text for DESKTOP.INF and to
;; the end, and then the AES's resource. A resource is what Atari's resource editors write: a header with the distances
;; of the parts, then texts, pictures and the records that belong together, <ResourceHeader>. All addresses are
;; distances from the resource's start, <AesParts::Start>, until <FixPlace> has made addresses of them, and an object's
;; place and size are characters until <FixObject> has made dots of them. The records are written with the macros of
;; Tos.ResourceMacros.asm.

;; The ROM's <RomResources>.
RomResourceData:
    .dbyt DesktopResourceData - RomResourceData, SettingsText - RomResourceData, ResourcesEnd - RomResourceData
    .dbyt 0, 0

;; The AES's own resource: the file selector, the alerts' box, and its texts.
AesResourceData:
.scope AesParts
Start:
    .dbyt 0 ; <ResourceHeader::VERSION>
    .dbyt Objects - Start
    .dbyt EditedTexts - Start
    .dbyt Icons - Start
    .dbyt Pictures - Start
    .dbyt TextPlaces - Start
    .dbyt Characters - Start
    .dbyt PictureData - Start
    .dbyt PicturePlaces - Start
    .dbyt Trees - Start
    .dbyt (Trees - Objects) / ScreenObject::SIZE
    .dbyt (End - Trees) / 4
    .dbyt (Objects - EditedTexts) / EditedText::SIZE
    .dbyt (EditedTexts - Icons) / IconDetails::SIZE
    .dbyt (PicturePlaces - Pictures) / PictureDetails::SIZE
    .dbyt (Pictures - TextPlaces) / 4
    .dbyt (Icons - PicturePlaces) / 4
    .dbyt End - Start

; The texts of the dialogs, and behind them those that are free, in the order of <AesParts::TextPlaces>.
Characters:
SelectorTitle:
    .byte "123456789012345678901234567890", 0
SelectorTitleTemplate:
    .byte 0
SelectorTitleLetters:
    .byte 0
SelectorDirectoryLabel:
    .byte "Directory:", 0
SelectorPath:
    .byte "@____________________________________", 0
SelectorPathTemplate:
    .byte "_____________________________________", 0
SelectorPathLetters:
    .byte "P", 0
SelectorSelectionLabel:
    .byte "Selection:", 0
SelectorName:
    .byte "@S234567890", 0
SelectorNameTemplate:
    .byte "________.___", 0
SelectorNameLetters:
    .byte "F", 0
SelectorDriveLabel:
    .byte " DRIVE:", 0
.if TOS_VERSION >= $206
; The pattern isn't a field in TOS 2.06.
SelectorPattern:
    .byte "1234567890123", 0
SelectorPatternTemplate:
    .byte 0
SelectorPatternLetters:
    .byte 0
.else
SelectorPattern:
    .byte "@Skkk567890", 0
SelectorPatternTemplate:
    .byte "________.___", 0
SelectorPatternLetters:
    .byte "F", 0
.endif
SelectorLine1:
    .byte "@12345678901", 0
SelectorLine1Template:
    .byte "_ ________.___ ", 0
SelectorLine1Letters:
    .byte "xF", 0
SelectorLine2:
    .byte "@22345678901", 0
SelectorLine2Template:
    .byte "_ ________.___ ", 0
SelectorLine2Letters:
    .byte "xF", 0
SelectorLine3:
    .byte "@32345678901", 0
SelectorLine3Template:
    .byte "_ ________.___ ", 0
SelectorLine3Letters:
    .byte "xF", 0
SelectorLine4:
    .byte "@42345678901", 0
SelectorLine4Template:
    .byte "_ ________.___ ", 0
SelectorLine4Letters:
    .byte "xF", 0
SelectorLine5:
    .byte "@52345678901", 0
SelectorLine5Template:
    .byte "_ ________.___ ", 0
SelectorLine5Letters:
    .byte "xF", 0
SelectorLine6:
    .byte "@62345678901", 0
SelectorLine6Template:
    .byte "_ ________.___ ", 0
SelectorLine6Letters:
    .byte "xF", 0
SelectorLine7:
    .byte "@72345678901", 0
SelectorLine7Template:
    .byte "_ ________.___ ", 0
SelectorLine7Letters:
    .byte "xF", 0
SelectorLine8:
    .byte "@82345678901", 0
SelectorLine8Template:
    .byte "_ ________.___ ", 0
SelectorLine8Letters:
    .byte "xF", 0
SelectorLine9:
    .byte "@92345678901", 0
SelectorLine9Template:
    .byte "_ ________.___ ", 0
SelectorLine9Letters:
    .byte "xF", 0
SelectorOk:
    .byte "OK", 0
SelectorCancel:
    .byte "Cancel", 0
AlertText:
    .byte "STRING", 0
AlertText2:
    .byte "1                              ", 0
AlertText3:
    .byte "1                              ", 0
AlertText4:
    .byte "1                              ", 0
AlertText5:
    .byte "1                              ", 0
AlertText6:
    .byte "1                              ", 0
AlertButton:
    .byte "1234567890", 0
AlertButton2:
    .byte "1234567890", 0
AlertButton3:
    .byte "1234567890", 0
TitleLineText:
    .byte "TEXT", 0
TitleLineTextTemplate:
    .byte 0
TitleLineTextLetters:
    .byte 0
PathVariable:
    .byte "PATH=", 0
Digits:
    .byte "0..9", 0
Capitals:
    .byte "A..Z ", $80, $8E, $8F, $90, $92, $99, $9A, $A5, $B5, $B6, $B7, $B8, $9E, $C2, "..", $DC, 0
CapitalsAndDigits:
    .byte "0..9A..Z ", $80, $8E, $8F, $90, $92, $99, $9A, $A5, $B5, $B6, $B7, $B8, $9E, $C2, "..", $DC
    .byte 0
PathCharacters:
    .byte "0..9a..zA..Z", $80, "..", $FF, "\?*:._", 0
FolderCharacters:
    .byte "0..9a..zA..Z", $80, "..", $FF, "\:_", 0
PatternCharacters:
    .byte "a..z0..9A..Z", $80, "..", $FF, ":?*_", 0
NameCharacters:
    .byte "a..z0..9A..Z", $80, "..", $FF, "_", 0
Letters:
    .byte "a..zA..Z ", $80, "..", $FF, 0
LettersAndDigits:
    .byte "0..9a..zA..Z ", $80, "..", $FF, 0
Nothing:
    .byte 0
Nothing2:
    .byte 0
Nothing3:
    .byte 0
SelectorHeading:
    .byte "FILE SELECTOR", 0
WriteProtected:
    .byte "[1][The disk in drive %S: is|physically write-protected.][Cancel| Retry ]", 0
NotResponding:
    .byte "[2][Drive %S: is not responding.|Please check the disk drive,|or insert a disk.][Cancel|Retry]"
    .byte 0
DamagedDisk:
    .byte "[1][Data on the disk in drive|%S: may be damaged.][Cancel|Retry]", 0
UnreadableDisk:
    .byte "[2][This application cannot read|data on the disk in drive %S:.][Cancel|Retry]", 0
DeafDevice:
    .byte "[1][Your output device is not|receiving data.][Cancel|Retry]", 0
GemError:
    .byte "[3][GEM error.][Cancel]", 0
NotFound:
    .byte "[2][This application cannot|find the folder or file|you just tried to access.][  OK  ]", 0
NoRoom:
    .byte "[1][This application does not|have room to open another|document. To make room,|"
    .byte "close any document that|you do not need.][  OK  ]", 0
NameExists:
    .byte "[1][An item with this name|already exists in the|directory, or this item|"
    .byte "is set to Read Only status.][  OK  ]", 0
NoSuchDrive:
    .byte "[1][The drive you specified|does not exist.][Cancel]", 0
NoProgramMemory:
    .byte "[1][There is not enough memory|in your computer for the|application you just tried|to run.]"
    .byte "[  OK  ]", 0
TosError:
    .byte "[3][TOS error #%W.][Cancel]", 0
IllegalCall:
    .byte "[3][Illegal AES function call.][Cancel]", 0
InsertDisk:
    .byte "[3][Please insert disk %S|into drive A:.][  OK  ]", 0
NoFolderMemory:
    .byte "[1][The system does not have |enough memory for this|directory.][  OK  ]", 0
    .if TOS_VERSION < $206
    .byte 0
    .endif

; The pictures.
PictureData:
NotePicture:
    .byte %00000000, %00000011, %11000000, %00000000
    .byte %00000000, %00000110, %01100000, %00000000
    .byte %00000000, %00001101, %10110000, %00000000
    .byte %00000000, %00011011, %11011000, %00000000
    .byte %00000000, %00110111, %11101100, %00000000
    .byte %00000000, %01101111, %11110110, %00000000
    .byte %00000000, %11011100, %00111011, %00000000
    .byte %00000001, %10111100, %00111101, %10000000
    .byte %00000011, %01111100, %00111110, %11000000
    .byte %00000110, %11111100, %00111111, %01100000
    .byte %00001101, %11111100, %00111111, %10110000
    .byte %00011011, %11111100, %00111111, %11011000
    .byte %00110111, %11111100, %00111111, %11101100
    .byte %01101111, %11111100, %00111111, %11110110
    .byte %11011111, %11111100, %00111111, %11111011
    .byte %10111111, %11111100, %00111111, %11111101
    .byte %10111111, %11111100, %00111111, %11111101
    .byte %11011111, %11111100, %00111111, %11111011
    .byte %01101111, %11111100, %00111111, %11110110
    .byte %00110111, %11111100, %00111111, %11101100
    .byte %00011011, %11111111, %11111111, %11011000
    .byte %00001101, %11111111, %11111111, %10110000
    .byte %00000110, %11111100, %00111111, %01100000
    .byte %00000011, %01111100, %00111110, %11000000
    .byte %00000001, %10111100, %00111101, %10000000
    .byte %00000000, %11011100, %00111011, %00000000
    .byte %00000000, %01101111, %11110110, %00000000
    .byte %00000000, %00110111, %11101100, %00000000
    .byte %00000000, %00011011, %11011000, %00000000
    .byte %00000000, %00001101, %10110000, %00000000
    .byte %00000000, %00000110, %01100000, %00000000
    .byte %00000000, %00000011, %11000000, %00000000
QuestionPicture:
    .byte %00111111, %11111111, %11111111, %11111100
    .byte %11000000, %00000000, %00000000, %00000011
    .byte %10011111, %11111111, %11111111, %11111001
    .byte %10111111, %11111111, %11111111, %11111101
    .byte %11011111, %11111000, %00111111, %11111011
    .byte %01011111, %11100000, %00001111, %11111010
    .byte %01101111, %11000000, %00000111, %11110110
    .byte %00101111, %10000011, %10000011, %11110100
    .byte %00110111, %10000111, %11000011, %11101100
    .byte %00010111, %10000111, %11000011, %11101000
    .byte %00011011, %11111111, %10000011, %11011000
    .byte %00001011, %11111111, %00000111, %11010000
    .byte %00001101, %11111110, %00001111, %10110000
    .byte %00000101, %11111100, %00011111, %10100000
    .byte %00000110, %11111100, %00111111, %01100000
    .byte %00000010, %11111100, %00111111, %01000000
    .byte %00000011, %01111100, %00111110, %11000000
    .byte %00000001, %01111100, %00111110, %10000000
    .byte %00000001, %10111111, %11111101, %10000000
    .byte %00000000, %10111111, %11111101, %00000000
    .byte %00000000, %11011100, %00111011, %00000000
    .byte %00000000, %01011100, %00111010, %00000000
    .byte %00000000, %01101100, %00110110, %00000000
    .byte %00000000, %00101111, %11110100, %00000000
    .byte %00000000, %00110111, %11101100, %00000000
    .byte %00000000, %00010111, %11101000, %00000000
    .byte %00000000, %00011011, %11011000, %00000000
    .byte %00000000, %00001011, %11010000, %00000000
    .byte %00000000, %00001101, %10110000, %00000000
    .byte %00000000, %00000101, %10100000, %00000000
    .byte %00000000, %00000110, %01100000, %00000000
    .byte %00000000, %00000011, %11000000, %00000000
StopPicture:
    .byte %00000000, %01111111, %11111110, %00000000
    .byte %00000000, %11000000, %00000011, %00000000
    .byte %00000001, %10111111, %11111101, %10000000
    .byte %00000011, %01111111, %11111110, %11000000
    .byte %00000110, %11111111, %11111111, %01100000
    .byte %00001101, %11111111, %11111111, %10110000
    .byte %00011011, %11111111, %11111111, %11011000
    .byte %00110111, %11111111, %11111111, %11101100
    .byte %01101111, %11111111, %11111111, %11110110
    .byte %11011111, %11111111, %11111111, %11111011
    .byte %10110001, %10000001, %10000110, %00001101
    .byte %10100000, %10000001, %00000010, %00000101
    .byte %10100100, %11100111, %00110010, %01100101
    .byte %10100111, %11100111, %00110010, %01100101
    .byte %10100011, %11100111, %00110010, %01100101
    .byte %10110001, %11100111, %00110010, %00000101
    .byte %10111000, %11100111, %00110010, %00001101
    .byte %10111100, %11100111, %00110010, %01111101
    .byte %10100100, %11100111, %00110010, %01111101
    .byte %10100000, %11100111, %00000010, %01111101
    .byte %10110001, %11100111, %10000110, %01111101
    .byte %10111111, %11111111, %11111111, %11111101
    .byte %11011111, %11111111, %11111111, %11111011
    .byte %01101111, %11111111, %11111111, %11110110
    .byte %00110111, %11111111, %11111111, %11101100
    .byte %00011011, %11111111, %11111111, %11011000
    .byte %00001101, %11111111, %11111111, %10110000
    .byte %00000110, %11111111, %11111111, %01100000
    .byte %00000011, %01111111, %11111110, %11000000
    .byte %00000001, %10111111, %11111101, %10000000
    .byte %00000000, %11000000, %00000011, %00000000
    .byte %00000000, %01111111, %11111110, %00000000
Arrow:
    .dbyt 0, 0, 1, 0, 1 ; the point that counts, the planes, and the colors of the mask and the shape
    .dbyt %1100000000000000
    .dbyt %1110000000000000
    .dbyt %1111000000000000
    .dbyt %1111100000000000
    .dbyt %1111110000000000
    .dbyt %1111111000000000
    .dbyt %1111111100000000
    .dbyt %1111111110000000
    .dbyt %1111111111000000
    .dbyt %1111111111100000
    .dbyt %1111111000000000
    .dbyt %1110111100000000
    .dbyt %1100111100000000
    .dbyt %1000011110000000
    .dbyt %0000011110000000
    .dbyt %0000001110000000

    .dbyt %0000000000000000
    .dbyt %0100000000000000
    .dbyt %0110000000000000
    .dbyt %0111000000000000
    .dbyt %0111100000000000
    .dbyt %0111110000000000
    .dbyt %0111111000000000
    .dbyt %0111111100000000
    .dbyt %0111111110000000
    .dbyt %0111110000000000
    .dbyt %0110110000000000
    .dbyt %0100011000000000
    .dbyt %0000011000000000
    .dbyt %0000001100000000
    .dbyt %0000001100000000
    .dbyt %0000000000000000
TextCursor:
    .dbyt 7, 7, 1, 0, 1 ; the point that counts, the planes, and the colors of the mask and the shape
    .dbyt %0111111001111110
    .dbyt %0111111111111110
    .dbyt %0000011111100000
    .dbyt %0000001111000000
    .dbyt %0000001111000000
    .dbyt %0000001111000000
    .dbyt %0000001111000000
    .dbyt %0000001111000000
    .dbyt %0000001111000000
    .dbyt %0000001111000000
    .dbyt %0000001111000000
    .dbyt %0000001111000000
    .dbyt %0000001111000000
    .dbyt %0000011111100000
    .dbyt %0111111111111110
    .dbyt %0111111001111110

    .dbyt %0011110000111100
    .dbyt %0000011001100000
    .dbyt %0000001111000000
    .dbyt %0000000110000000
    .dbyt %0000000110000000
    .dbyt %0000000110000000
    .dbyt %0000000110000000
    .dbyt %0000000110000000
    .dbyt %0000000110000000
    .dbyt %0000000110000000
    .dbyt %0000000110000000
    .dbyt %0000000110000000
    .dbyt %0000000110000000
    .dbyt %0000001111000000
    .dbyt %0000011001100000
    .dbyt %0011110000111100
Bee:
    .dbyt 8, 8, 1, 0, 1 ; the point that counts, the planes, and the colors of the mask and the shape
    .dbyt %0001110001111110
    .dbyt %0001110011111111
    .dbyt %0001110011111111
    .dbyt %1110111111111111
    .dbyt %1111111111111111
    .dbyt %1111111111111111
    .dbyt %0011111111111110
    .dbyt %0011111111111100
    .dbyt %0111111111111110
    .dbyt %1111111111111110
    .dbyt %1111111111111111
    .dbyt %1111111111111111
    .dbyt %1111111111111111
    .dbyt %1111111111111111
    .dbyt %1111111011111111
    .dbyt %0111110000111110

    .dbyt %0000100000000000
    .dbyt %0000100000111100
    .dbyt %0000000001100010
    .dbyt %0000011011000010
    .dbyt %1100011010000100
    .dbyt %0001100110001010
    .dbyt %0001101101010100
    .dbyt %0000011011100000
    .dbyt %0001110101011000
    .dbyt %0011001111111100
    .dbyt %0110000101100000
    .dbyt %0100001011011110
    .dbyt %0100010011011000
    .dbyt %0100101001010110
    .dbyt %0011010000010100
    .dbyt %0000000000000000
PointingHand:
    .dbyt 0, 0, 1, 0, 1 ; the point that counts, the planes, and the colors of the mask and the shape
    .dbyt %0011000000000000
    .dbyt %0111110000000000
    .dbyt %0111111000000000
    .dbyt %0001111110000000
    .dbyt %0000111111000000
    .dbyt %0011111111111000
    .dbyt %0011111111111100
    .dbyt %0111111111111100
    .dbyt %1111111111111110
    .dbyt %1111111111111110
    .dbyt %0111111111111111
    .dbyt %0011111111111111
    .dbyt %0001111111111111
    .dbyt %0000111111111111
    .dbyt %0000001111111111
    .dbyt %0000000011111111

    .dbyt %0011000000000000
    .dbyt %0100110000000000
    .dbyt %0110001000000000
    .dbyt %0001100110000000
    .dbyt %0000110001000000
    .dbyt %0011001011111000
    .dbyt %0010100100000100
    .dbyt %0110011000100100
    .dbyt %1001001111000010
    .dbyt %1100111101000010
    .dbyt %0111110001000011
    .dbyt %0010000000100001
    .dbyt %0001000000000001
    .dbyt %0000110001000001
    .dbyt %0000001110000000
    .dbyt %0000000011000000
FlatHand:
    .dbyt 8, 8, 1, 0, 1 ; the point that counts, the planes, and the colors of the mask and the shape
    .dbyt %0000001100000000
    .dbyt %0001111110110000
    .dbyt %0011111111111000
    .dbyt %0011111111111100
    .dbyt %0111111111111110
    .dbyt %1111111111111110
    .dbyt %1111111111111110
    .dbyt %0111111111111111
    .dbyt %0111111111111111
    .dbyt %1111111111111111
    .dbyt %1111111111111111
    .dbyt %0111111111111111
    .dbyt %0011111111111111
    .dbyt %0000111111111111
    .dbyt %0000000111111111
    .dbyt %0000000000111111

    .dbyt %0000001100000000
    .dbyt %0001110010110000
    .dbyt %0010010001001000
    .dbyt %0010001000100100
    .dbyt %0111000100010010
    .dbyt %1001100010000010
    .dbyt %1000010000000010
    .dbyt %0100001000000001
    .dbyt %0111000000000001
    .dbyt %1001100000000001
    .dbyt %1000010000000001
    .dbyt %0100000000000000
    .dbyt %0011000000000000
    .dbyt %0000111000000000
    .dbyt %0000000111000000
    .dbyt %0000000000110000
ThinCross:
    .dbyt 7, 7, 1, 0, 1 ; the point that counts, the planes, and the colors of the mask and the shape
    .dbyt %0000001110000000
    .dbyt %0000001110000000
    .dbyt %0000001110000000
    .dbyt %0000001110000000
    .dbyt %0000001010000000
    .dbyt %0000001010000000
    .dbyt %1111111011111110
    .dbyt %1111000000011110
    .dbyt %1111111011111110
    .dbyt %0000001010000000
    .dbyt %0000001010000000
    .dbyt %0000001110000000
    .dbyt %0000001110000000
    .dbyt %0000001110000000
    .dbyt %0000001110000000
    .dbyt %0000000000000000

    .dbyt %0000000000000000
    .dbyt %0000000100000000
    .dbyt %0000000100000000
    .dbyt %0000000100000000
    .dbyt %0000000100000000
    .dbyt %0000000100000000
    .dbyt %0000000100000000
    .dbyt %0111111111111100
    .dbyt %0000000100000000
    .dbyt %0000000100000000
    .dbyt %0000000100000000
    .dbyt %0000000100000000
    .dbyt %0000000100000000
    .dbyt %0000000100000000
    .dbyt %0000000000000000
    .dbyt %0000000000000000
ThickCross:
    .dbyt 7, 7, 1, 0, 1 ; the point that counts, the planes, and the colors of the mask and the shape
    .dbyt %0000011111000000
    .dbyt %0000011111000000
    .dbyt %0000011111000000
    .dbyt %0000011111000000
    .dbyt %0000011111000000
    .dbyt %1111111111111110
    .dbyt %1111111111111110
    .dbyt %1111111111111110
    .dbyt %1111111111111110
    .dbyt %1111111111111110
    .dbyt %0000011111000000
    .dbyt %0000011111000000
    .dbyt %0000011111000000
    .dbyt %0000011111000000
    .dbyt %0000011111000000
    .dbyt %0000000000000000

    .dbyt %0000000000000000
    .dbyt %0000001110000000
    .dbyt %0000001110000000
    .dbyt %0000001110000000
    .dbyt %0000001110000000
    .dbyt %0000001110000000
    .dbyt %0111111111111100
    .dbyt %0111111111111100
    .dbyt %0111111111111100
    .dbyt %0000001110000000
    .dbyt %0000001110000000
    .dbyt %0000001110000000
    .dbyt %0000001110000000
    .dbyt %0000001110000000
    .dbyt %0000000000000000
    .dbyt %0000000000000000
OutlinedCross:
    .dbyt 7, 7, 1, 0, 1 ; the point that counts, the planes, and the colors of the mask and the shape
    .dbyt %0000011111000000
    .dbyt %0000011111000000
    .dbyt %0000011011000000
    .dbyt %0000011011000000
    .dbyt %0000011011000000
    .dbyt %1111111011111110
    .dbyt %1111111011111110
    .dbyt %1100000000000110
    .dbyt %1111111011111110
    .dbyt %1111111011111110
    .dbyt %0000011011000000
    .dbyt %0000011011000000
    .dbyt %0000011011000000
    .dbyt %0000011111000000
    .dbyt %0000011111000000
    .dbyt %0000000000000000

    .dbyt %0000000000000000
    .dbyt %0000001110000000
    .dbyt %0000001010000000
    .dbyt %0000001010000000
    .dbyt %0000001010000000
    .dbyt %0000001010000000
    .dbyt %0111111011111100
    .dbyt %0100000000000100
    .dbyt %0111111011111100
    .dbyt %0000001010000000
    .dbyt %0000001010000000
    .dbyt %0000001010000000
    .dbyt %0000001010000000
    .dbyt %0000001110000000
    .dbyt %0000000000000000
    .dbyt %0000000000000000

; Where the free texts are.
TextPlaces:
    Long PathVariable - Start
    Long Digits - Start
    Long Capitals - Start
    Long CapitalsAndDigits - Start
    Long PathCharacters - Start
    Long FolderCharacters - Start
    Long PatternCharacters - Start
    Long NameCharacters - Start
    Long Letters - Start
    Long LettersAndDigits - Start
    Long Nothing - Start
    Long Nothing2 - Start
    Long Nothing3 - Start
    Long SelectorHeading - Start
    Long WriteProtected - Start
    Long NotResponding - Start
    Long DamagedDisk - Start
    Long UnreadableDisk - Start
    Long DeafDevice - Start
    Long GemError - Start
    Long NotFound - Start
    Long NoRoom - Start
    Long NameExists - Start
    Long NoSuchDrive - Start
    Long NoProgramMemory - Start
    Long TosError - Start
    Long IllegalCall - Start
    Long InsertDisk - Start
    Long NoFolderMemory - Start

; What the pictures are.
Pictures:
    Picture NotePicture - Start, 4, 32, 0, 0, $1
    Picture QuestionPicture - Start, 4, 32, 0, 0, $1
    Picture StopPicture - Start, 4, 32, 0, 0, $1
    Picture Arrow - Start, 2, 37, 0, 0, $1
    Picture TextCursor - Start, 2, 37, 0, 0, $1
    Picture Bee - Start, 2, 37, 0, 0, $1
    Picture PointingHand - Start, 2, 37, 0, 0, $1
    Picture FlatHand - Start, 2, 37, 0, 0, $1
    Picture ThinCross - Start, 2, 37, 0, 0, $1
    Picture ThickCross - Start, 2, 37, 0, 0, $1
    Picture OutlinedCross - Start, 2, 37, 0, 0, $1

; Where the free pictures are.
PicturePlaces:
    Long Pictures - Start
    Long Pictures - Start + 1 * PictureDetails::SIZE
    Long Pictures - Start + 2 * PictureDetails::SIZE
    Long Pictures - Start + 3 * PictureDetails::SIZE
    Long Pictures - Start + 4 * PictureDetails::SIZE
    Long Pictures - Start + 5 * PictureDetails::SIZE
    Long Pictures - Start + 6 * PictureDetails::SIZE
    Long Pictures - Start + 7 * PictureDetails::SIZE
    Long Pictures - Start + 8 * PictureDetails::SIZE
    Long Pictures - Start + 9 * PictureDetails::SIZE
    Long Pictures - Start + 10 * PictureDetails::SIZE

; The icons.
Icons:

; The texts with fonts and colors.
EditedTexts:
SelectorTitleField:
    Edited SelectorTitle, SelectorTitleTemplate, SelectorTitleLetters, 3, 6, 2, $1180, -1 & $FFFF
SelectorPathField:
    Edited SelectorPath, SelectorPathTemplate, SelectorPathLetters, 3, 1, 0, $1100, 0
SelectorNameField:
    Edited SelectorName, SelectorNameTemplate, SelectorNameLetters, 3, 1, 0, $1100, 0
SelectorPatternField:
    Edited SelectorPattern, SelectorPatternTemplate, SelectorPatternLetters, 3, 1, 2, $11A1, -1 & $FFFF
SelectorLine1Field:
    Edited SelectorLine1, SelectorLine1Template, SelectorLine1Letters, 3, 1, 0, $1100, 0
SelectorLine2Field:
    Edited SelectorLine2, SelectorLine2Template, SelectorLine2Letters, 3, 1, 0, $1100, 0
SelectorLine3Field:
    Edited SelectorLine3, SelectorLine3Template, SelectorLine3Letters, 3, 1, 0, $1100, 0
SelectorLine4Field:
    Edited SelectorLine4, SelectorLine4Template, SelectorLine4Letters, 3, 1, 0, $1100, 0
SelectorLine5Field:
    Edited SelectorLine5, SelectorLine5Template, SelectorLine5Letters, 3, 1, 0, $1100, 0
SelectorLine6Field:
    Edited SelectorLine6, SelectorLine6Template, SelectorLine6Letters, 3, 1, 0, $1100, 0
SelectorLine7Field:
    Edited SelectorLine7, SelectorLine7Template, SelectorLine7Letters, 3, 1, 0, $1100, 0
SelectorLine8Field:
    Edited SelectorLine8, SelectorLine8Template, SelectorLine8Letters, 3, 1, 0, $1100, 0
SelectorLine9Field:
    Edited SelectorLine9, SelectorLine9Template, SelectorLine9Letters, 3, 1, 0, $1100, 0
TitleLineTextField:
    Edited TitleLineText, TitleLineTextTemplate, TitleLineTextLetters, 3, 6, 2, $1180, -1 & $FFFF

; The dialogs.
Objects:
;; The file selector.
FileSelectorTree:
    Object -1, 1, 42, BOX, 0, ObjectState::OUTLINED, 2 << 16 | $1100, 0, 0, 40, 19 ; 0
    Object 2, -1, -1, TEXT, 0, 0, SelectorTitleField - Start, 2 << 8 | 5, 6 << 8, 30, 1 ; 1: <FileSelector::TITLE>
    Object 3, -1, -1, LABEL, 0, 0, SelectorDirectoryLabel - Start, 1, 6 << 8 | 1, 10, 1 ; 2
    ; 3: <FileSelector::PATH>
    Object 4, -1, -1, BOXED_FORM_TEXT, TYPED_IN, 0, SelectorPathField - Start, 1 << 8 | 1, 9 << 8 | 2, 37, 1
    Object 5, -1, -1, LABEL, 0, 0, SelectorSelectionLabel - Start, 1, 4 << 8 | 4, 10, 1 ; 4
    ; 5: <FileSelector::NAME>
    Object 6, -1, -1, BOXED_FORM_TEXT, TYPED_IN, 0, SelectorNameField - Start, 12, 5 << 8 | 4, 12, 1
    Object 7, -1, -1, LABEL, 0, 0, SelectorDriveLabel - Start, 28, 5, 7, 1 ; 6
    ; 7: <FileSelector::CLOSE>
    Object 8, -1, -1, BOXED_LETTER, PRESSED_BUTTON, 0, 5 << 24 | OUTLINE | $1101, 1 << 8 | 3, 6, 2, 1
    ; 8: <FileSelector::PATTERN>
    Object 9, -1, -1, BOXED_TEXT, PRESSED_BUTTON, 0, SelectorPatternField - Start, 3 << 8 | 5, 6, 4 << 8 | 19, 1
    Object 26, 10, 25, BOX, 0, 0, $1100, 27, 6, 10, 8 ; 9
    ; 10: <FileSelector::FIRST_DRIVE>
    Object 11, -1, -1, BOXED_LETTER, EXIT_CHOICE, 0, 'A' << 24 | OUTLINE | $1100, 0, 0, 4, 1
    Object 12, -1, -1, BOXED_LETTER, EXIT_CHOICE, 0, 'B' << 24 | OUTLINE | $1100, 5, 0, 4, 1 ; 11
    Object 13, -1, -1, BOXED_LETTER, EXIT_CHOICE, 0, 'C' << 24 | OUTLINE | $1100, 0, 1, 4, 1 ; 12
    Object 14, -1, -1, BOXED_LETTER, EXIT_CHOICE, 0, 'D' << 24 | OUTLINE | $1100, 5, 1, 4, 1 ; 13
    Object 15, -1, -1, BOXED_LETTER, EXIT_CHOICE, 0, 'E' << 24 | OUTLINE | $1100, 0, 2, 4, 1 ; 14
    Object 16, -1, -1, BOXED_LETTER, EXIT_CHOICE, 0, 'F' << 24 | OUTLINE | $1100, 5, 2, 4, 1 ; 15
    Object 17, -1, -1, BOXED_LETTER, EXIT_CHOICE, 0, 'G' << 24 | OUTLINE | $1100, 0, 3, 4, 1 ; 16
    Object 18, -1, -1, BOXED_LETTER, EXIT_CHOICE, 0, 'H' << 24 | OUTLINE | $1100, 5, 3, 4, 1 ; 17
    Object 19, -1, -1, BOXED_LETTER, EXIT_CHOICE, 0, 'I' << 24 | OUTLINE | $1100, 0, 4, 4, 1 ; 18
    Object 20, -1, -1, BOXED_LETTER, EXIT_CHOICE, 0, 'J' << 24 | OUTLINE | $1100, 5, 4, 4, 1 ; 19
    Object 21, -1, -1, BOXED_LETTER, EXIT_CHOICE, 0, 'K' << 24 | OUTLINE | $1100, 0, 5, 4, 1 ; 20
    Object 22, -1, -1, BOXED_LETTER, EXIT_CHOICE, 0, 'L' << 24 | OUTLINE | $1100, 5, 5, 4, 1 ; 21
    Object 23, -1, -1, BOXED_LETTER, EXIT_CHOICE, 0, 'M' << 24 | OUTLINE | $1100, 0, 6, 4, 1 ; 22
    Object 24, -1, -1, BOXED_LETTER, EXIT_CHOICE, 0, 'N' << 24 | OUTLINE | $1100, 5, 6, 4, 1 ; 23
    Object 25, -1, -1, BOXED_LETTER, EXIT_CHOICE, 0, 'O' << 24 | OUTLINE | $1100, 0, 7, 4, 1 ; 24
    ; 25: <FileSelector::LAST_DRIVE>
    Object 9, -1, -1, BOXED_LETTER, EXIT_CHOICE, 0, 'P' << 24 | OUTLINE | $1100, 5, 7, 4, 1
    Object 36, 27, 35, BOX, PRESSED_BUTTON, 0, 1 << 16 | $1100, 3, 7, 19, 11 ; 26: <FileSelector::LIST>
    ; 27: <FileSelector::FIRST_LINE>
    Object 28, -1, -1, BOXED_FORM_TEXT, PRESSED_BUTTON, 0, SelectorLine1Field - Start, 2, 1, 15, 1
    Object 29, -1, -1, BOXED_FORM_TEXT, PRESSED_BUTTON, 0, SelectorLine2Field - Start, 2, 2, 15, 1 ; 28
    Object 30, -1, -1, BOXED_FORM_TEXT, PRESSED_BUTTON, 0, SelectorLine3Field - Start, 2, 3, 15, 1 ; 29
    Object 31, -1, -1, BOXED_FORM_TEXT, PRESSED_BUTTON, 0, SelectorLine4Field - Start, 2, 4, 15, 1 ; 30
    Object 32, -1, -1, BOXED_FORM_TEXT, PRESSED_BUTTON, 0, SelectorLine5Field - Start, 2, 5, 15, 1 ; 31
    Object 33, -1, -1, BOXED_FORM_TEXT, PRESSED_BUTTON, 0, SelectorLine6Field - Start, 2, 6, 15, 1 ; 32
    Object 34, -1, -1, BOXED_FORM_TEXT, PRESSED_BUTTON, 0, SelectorLine7Field - Start, 2, 7, 15, 1 ; 33
    Object 35, -1, -1, BOXED_FORM_TEXT, PRESSED_BUTTON, 0, SelectorLine8Field - Start, 2, 8, 15, 1 ; 34
    ; 35: <FileSelector::LAST_LINE>
    Object 26, -1, -1, BOXED_FORM_TEXT, PRESSED_BUTTON, 0, SelectorLine9Field - Start, 2, 9, 15, 1
    Object 41, 37, 40, BOX, PRESSED_BUTTON, 0, 1 << 16 | $1100, 22, 7, 3, 11 ; 36
    Object 38, -1, -1, BOXED_LETTER, PRESSED_BUTTON, 0, 2 << 24 | 1 << 16 | $1100, 0, 9, 3, 2 ; 37: <FileSelector::DOWN>
    Object 40, 39, 39, BOX, PRESSED_BUTTON, 0, 1 << 16 | $1111, 0, 2, 3, 7 ; 38: <FileSelector::TRACK>
    Object 38, -1, -1, BOX, PRESSED_BUTTON, 0, 1 << 16 | $1101, 0, 0, 3, 7 ; 39: <FileSelector::SLIDER>
    Object 36, -1, -1, BOXED_LETTER, PRESSED_BUTTON, 0, 1 << 24 | 1 << 16 | $1100, 0, 0, 3, 2 ; 40: <FileSelector::UP>
    Object 42, -1, -1, BUTTON, DEFAULT_BUTTON, 0, SelectorOk - Start, 27, 15, 9, 1 ; 41: <FileSelector::OK>
    ; 42: <FileSelector::CANCEL>
    Object 0, -1, -1, BUTTON, EXIT_BUTTON | LAST_ONE, 0, SelectorCancel - Start, 27, 17, 9, 1

;; An alert: the box, the picture, five lines of text and three buttons. <ParseAlert> fills in the texts, and
;; <LayOutAlert> gives the objects their places.
AlertTree:
    Object -1, 1, 9, BOX, 0, ObjectState::OUTLINED, 1 << 16 | $1100, 12, 6 << 8 | 2, 57, 15 ; 0
    Object 2, -1, -1, LABEL, 0, 0, AlertText - Start, 4 << 8 | 3, 8 << 8 | 1, 6, 1 ; 1
    Object 3, -1, -1, LABEL, 0, 0, AlertText2 - Start, 3, 3, 31, 1 ; 2
    Object 4, -1, -1, LABEL, 0, 0, AlertText3 - Start, 3, 2 << 8 | 4, 31, 1 ; 3
    Object 5, -1, -1, LABEL, 0, 0, AlertText4 - Start, 7 << 8 | 2, 4 << 8 | 5, 31, 1 ; 4
    Object 6, -1, -1, LABEL, 0, 0, AlertText5 - Start, 5 << 8 | 2, 7 << 8 | 6, 31, 1 ; 5
    Object 7, -1, -1, LABEL, 0, 0, AlertText6 - Start, 1 << 8 | 3, 8 << 8 | 7, 31, 1 ; 6
    Object 8, -1, -1, BUTTON, DEFAULT_BUTTON, 0, AlertButton - Start, 3, 9, 10, 1 ; 7
    Object 9, -1, -1, BUTTON, DEFAULT_BUTTON, 0, AlertButton2 - Start, 3, 11, 10, 1 ; 8
    Object 0, -1, -1, BUTTON, DEFAULT_BUTTON | LAST_ONE, 0, AlertButton3 - Start, 3, 13, 10, 1 ; 9

;; The line at the top with a program's name: what is behind the windows, the line's box, and the name, which
;; <DrawTitleObject> puts in place of the text here.
TitleLineTree:
    Object -1, 1, 2, BOX, 0, 0, $1143, 0, 0, 84, 23 ; 0
    Object 2, -1, -1, BOX, 0, 0, OUTLINE | $1100, 0, 0, 5, 1 ; 1
    Object 0, -1, -1, TEXT, LAST_ONE, 0, TitleLineTextField - Start, 0, 0, 5, 1 ; 2

; Where the dialogs are.
Trees:
    Long FileSelectorTree - Start
    Long AlertTree - Start
    Long TitleLineTree - Start
End:
.endscope

; What was behind it in memory, which nothing uses.
.if TOS_VERSION >= $206
    .dbyt 0, $0E60
.else
    .dbyt 9, 15
.endif
