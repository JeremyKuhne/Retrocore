; retrocore: style=strict
;; TOS 1.00 AND 1.02: THE RESOURCES
;;
;; What <CopyResources> copies to memory: how far it is from its start to the parts behind the first and to the end, and
;; then the parts. The AES, the Desktop, and the program that formats and copies disks each have a resource,
;; <ResourceHeader>, with menus, dialogs and texts. All addresses in one are distances from its start,
;; <AesParts::Start>, until <FixPlace> has made addresses of them, and an object's place and size are characters until
;; <FixObject> has made dots of them. The records are written with the macros of Tos.ResourceMacros.asm.
;; <ChooseResource> knows the parts by numbers.

;; The words that <CopyResources> reads, and the parts.
RomResourceData:
    .dbyt DesktopResourceData - RomResourceData, IconPictures - RomResourceData, SettingsText - RomResourceData
    .dbyt DiskResourceData - RomResourceData, ResourcesEnd - RomResourceData

;; The AES's resource: the file selector, the alerts' box, and its texts.
AesResourceData:
.scope AesParts
Start:
    .dbyt 0 ; <ResourceHeader::VERSION>
    .dbyt Objects - Start
    .dbyt EditedTexts - Start
    .dbyt Icons - Start
    .dbyt Pictures - Start
    .dbyt TextPlaces - Start
    .if TOS_VERSION < $102
    .dbyt KeptPlaces - Start
    .else
    .dbyt 0 ; no <ResourceHeader::LETTERS>
    .endif
    .dbyt PictureData - Start
    .dbyt PicturePlaces - Start
    .dbyt Trees - Start
    .dbyt 38 ; <ResourceHeader::OBJECT_COUNT>
    .dbyt 3 ; <ResourceHeader::TREE_COUNT>
    .dbyt 13 ; <ResourceHeader::TEXT_COUNT>
    .dbyt 0 ; <ResourceHeader::ICON_COUNT>
    .dbyt 11 ; <ResourceHeader::PICTURE_COUNT>
    .dbyt 30 ; <ResourceHeader::TEXT_PLACE_COUNT>
    .dbyt 11 ; <ResourceHeader::PICTURE_PLACE_COUNT>
    .dbyt End - Start

; Where the dialogs are.
Trees:
    Long FileSelectorTree - Start
    Long AlertTree - Start
    Long TitleLineTree - Start

; The dialogs.
Objects:
;; The file selector.
FileSelectorTree:
    Object -1, 1, 24, BOX, 0, ObjectState::OUTLINED, 2 << 16 | $1100, 0, 0, 40, 19 ; 0
    Object 2, -1, -1, LABEL, 0, 0, SelectorItemSelectorLabel - Start, 3, 1, 17, 1 ; 1
    Object 3, -1, -1, BOXED_FORM_TEXT, TYPED_IN, 0, SelectorPathField - Start, 1, 4, 38, 1 ; 2: <FileSelector::PATH>
    Object 4, -1, -1, BOXED_FORM_TEXT, TYPED_IN, 0, SelectorNameField - Start, 26, 7, 13, 1 ; 3: <FileSelector::NAME>
    ; 4: <FileSelector::CLOSE>
    Object 5, -1, -1, BOXED_LETTER, PRESSED_BUTTON, 0, 5 << 24 | OUTLINE | $1101, $103, $FE06, $601, $201
    ; 5: <FileSelector::PATTERN>
    Object 6, -1, -1, BOXED_TEXT, PRESSED_BUTTON, 0, SelectorPatternField - Start, $804, $FE06, $F715, $201
    Object 7, 12, 20, BOX, PRESSED_BUTTON, 0, 1 << 16 | $1100, 3, 7, 19, 11 ; 6: <FileSelector::LIST>
    Object 21, 8, 10, BOX, PRESSED_BUTTON, 0, 1 << 16 | $1100, 22, 7, 3, 11 ; 7: <FileSelector::BAR>
    Object 9, -1, -1, BOXED_LETTER, PRESSED_BUTTON, 0, 1 << 24 | 1 << 16 | $1100, 0, 0, 3, 2 ; 8: <FileSelector::UP>
    Object 10, -1, -1, BOXED_LETTER, PRESSED_BUTTON, 0, 2 << 24 | 1 << 16 | $1100, 0, 9, 3, 2 ; 9: <FileSelector::DOWN>
    Object 7, 11, 11, BOX, PRESSED_BUTTON, 0, 1 << 16 | $1111, 0, 2, 3, 7 ; 10: <FileSelector::TRACK>
    ; 11: <FileSelector::SLIDER>
    Object 10, -1, -1, BOX, PRESSED_BUTTON, 0, 1 << 16 | $1101, 1 << 8, 0, (-1 & $FF) << 8 | 3, 1
    ; 12: <FileSelector::FIRST_LINE>
    Object 13, -1, -1, BOXED_FORM_TEXT, PRESSED_BUTTON, 0, SelectorLine1Field - Start, 2, 1, 15, 1
    Object 14, -1, -1, BOXED_FORM_TEXT, PRESSED_BUTTON, 0, SelectorLine2Field - Start, 2, 2, 15, 1 ; 13
    Object 15, -1, -1, BOXED_FORM_TEXT, PRESSED_BUTTON, 0, SelectorLine3Field - Start, 2, 3, 15, 1 ; 14
    Object 16, -1, -1, BOXED_FORM_TEXT, PRESSED_BUTTON, 0, SelectorLine4Field - Start, 2, 4, 15, 1 ; 15
    Object 17, -1, -1, BOXED_FORM_TEXT, PRESSED_BUTTON, 0, SelectorLine5Field - Start, 2, 5, 15, 1 ; 16
    Object 18, -1, -1, BOXED_FORM_TEXT, PRESSED_BUTTON, 0, SelectorLine6Field - Start, 2, 6, 15, 1 ; 17
    Object 19, -1, -1, BOXED_FORM_TEXT, PRESSED_BUTTON, 0, SelectorLine7Field - Start, 2, 7, 15, 1 ; 18
    Object 20, -1, -1, BOXED_FORM_TEXT, PRESSED_BUTTON, 0, SelectorLine8Field - Start, 2, 8, 15, 1 ; 19
    ; 20: <FileSelector::LAST_LINE>
    Object 6, -1, -1, BOXED_FORM_TEXT, PRESSED_BUTTON, 0, SelectorLine9Field - Start, 2, 9, 15, 1
    Object 22, -1, -1, BUTTON, DEFAULT_BUTTON, 0, SelectorOk - Start, 27, 13, 8, 1 ; 21: <FileSelector::OK>
    Object 23, -1, -1, BUTTON, EXIT_BUTTON, 0, SelectorCancel - Start, 27, 15, 8, 1 ; 22: <FileSelector::CANCEL>
    Object 24, -1, -1, LABEL, 0, 0, SelectorDirectoryLabel - Start, 1, 3, 20, 1 ; 23
    Object 0, -1, -1, LABEL, LAST_ONE, 0, SelectorSelectionLabel - Start, 26, 6, 20, 1 ; 24

;; An alert: the box, the picture, five lines of text and three buttons. <ParseAlert> fills in the texts, and
;; <LayOutAlert> gives the objects their places.
AlertTree:
    Object -1, 1, 9, BOX, 0, ObjectState::OUTLINED, 1 << 16 | $1100, 0, 0, 0, 8 ; 0
    Object 2, -1, -1, PICTURE, 0, 0, Emblem - Start, 0, 0, 0, 0 ; 1
    Object 3, -1, -1, LABEL, 0, 0, AlertText - Start, 0, 0, 0, 1 ; 2
    Object 4, -1, -1, LABEL, 0, 0, AlertText2 - Start, 0, 0, 0, 1 ; 3
    Object 5, -1, -1, LABEL, 0, 0, AlertText3 - Start, 0, 0, 0, 1 ; 4
    Object 6, -1, -1, LABEL, 0, 0, AlertText4 - Start, 0, 0, 0, 1 ; 5
    Object 7, -1, -1, LABEL, 0, 0, AlertText5 - Start, 0, 0, 0, 1 ; 6
    Object 8, -1, -1, BUTTON, DEFAULT_BUTTON, 0, AlertButton - Start, 0, 0, 0, 1 ; 7
    Object 9, -1, -1, BUTTON, DEFAULT_BUTTON, 0, AlertButton2 - Start, 0, 0, 0, 1 ; 8
    Object 0, -1, -1, BUTTON, DEFAULT_BUTTON | LAST_ONE, 0, AlertButton3 - Start, 0, 0, 0, 1 ; 9

;; The line at the top with a program's name: what is behind the windows, the line's box, and the name.
TitleLineTree:
    Object -1, 1, 2, BOX, 0, 0, $1143, 0, 0, 80, 25 ; 0
    Object 2, -1, -1, BOX, 0, 0, OUTLINE | $1100, 0, 0, 80, 2 << 8 | 1 ; 1
    Object 0, -1, -1, TEXT, 0, 0, TitleLineTextField - Start, 0, 0, 80, 3 << 8 | 1 ; 2

; The texts with fonts and colors.
EditedTexts:
SelectorPathField:
    Edited SelectorPath, SelectorPathTemplate, SelectorPathLetters, 3, 1, 0, $1100, 0
SelectorNameField:
    Edited SelectorName, SelectorNameTemplate, SelectorNameLetters, 3, 1, 0, $1100, 0
SelectorPatternField:
    EditedLengths SelectorPattern, SelectorPatternTemplate, SelectorPatternLetters, 3, 1, 2, $11A1, -1 & $FFFF, 12, 15
SelectorLine1Field:
    EditedLengths SelectorLine1, SelectorLine1Template, SelectorLine1Letters, 3, 1, 0, $1100, 0, 12, 15
SelectorLine2Field:
    EditedLengths SelectorLine2, SelectorLine2Template, SelectorLine2Letters, 3, 1, 0, $1100, 0, 12, 15
SelectorLine3Field:
    EditedLengths SelectorLine3, SelectorLine3Template, SelectorLine3Letters, 3, 1, 0, $1100, 0, 12, 15
SelectorLine4Field:
    EditedLengths SelectorLine4, SelectorLine4Template, SelectorLine4Letters, 3, 1, 0, $1100, 0, 12, 15
SelectorLine5Field:
    EditedLengths SelectorLine5, SelectorLine5Template, SelectorLine5Letters, 3, 1, 0, $1100, 0, 12, 15
SelectorLine6Field:
    EditedLengths SelectorLine6, SelectorLine6Template, SelectorLine6Letters, 3, 1, 0, $1100, 0, 12, 15
SelectorLine7Field:
    EditedLengths SelectorLine7, SelectorLine7Template, SelectorLine7Letters, 3, 1, 0, $1100, 0, 12, 15
SelectorLine8Field:
    EditedLengths SelectorLine8, SelectorLine8Template, SelectorLine8Letters, 3, 1, 0, $1100, 0, 12, 15
SelectorLine9Field:
    EditedLengths SelectorLine9, SelectorLine9Template, SelectorLine9Letters, 3, 1, 0, $1100, 0, 12, 15
TitleLineTextField:
    Long $FFFFFFFF ; <EditedText::TEXT>, which the program sets
    Long $FFFFFFFF ; <EditedText::TEMPLATE>, which the program sets
    Long $FFFFFFFF ; <EditedText::ALLOWED>, which the program sets
    .dbyt 3, 1, 2, $1100, 0, 1, 80, 80

; There are none.
Icons:

    ; Zeros that nothing uses.
    .res 34, 0

; What the pictures are.
Pictures:
Emblem:
    Picture NotePicture - Start, 4, 32, 0, 0, $1
    Picture QuestionPicture - Start, 4, 32, 0, 0, $1
    Picture StopPicture - Start, 4, 32, 0, 0, $1
    Picture Arrow - Start, 2, 37, 0, 0, $3
    Picture TextCursor - Start, 2, 37, 0, 0, $3
    Picture Bee - Start, 2, 37, 0, 0, $3
    Picture PointingHand - Start, 2, 37, 0, 0, $3
    Picture FlatHand - Start, 2, 37, 0, 0, $3
    Picture ThinCross - Start, 2, 37, 0, 0, $3
    Picture ThickCross - Start, 2, 37, 0, 0, $3
    Picture OutlinedCross - Start, 2, 37, 0, 0, $3

; Where the free texts are.
TextPlaces:
    Long PathVariable - Start
    Long DesktopProgram - Start
    Long ProgramEnding - Start
    Long FirstAccessory - Start
    Long Digits - Start
    Long Capitals - Start
    Long CapitalsAndDigits - Start
    Long PathCharacters - Start
    Long FolderCharacters - Start
    Long PatternCharacters - Start
    Long NameCharacters - Start
    Long Letters - Start
    Long LettersAndDigits - Start
    Long WriteProtected - Start
    Long NotResponding - Start
    Long DamagedDisk - Start
    Long UnreadableDisk - Start
    Long DeafDevice - Start
    Long GemError - Start
    Long NotFound - Start
    Long Nothing - Start
    Long NoRoom - Start
    Long NameExists - Start
    Long NoSuchDrive - Start
    Long WorkingFolder - Start
    Long NoProgramMemory - Start
    Long TosError - Start
    Long IllegalCall - Start
    Long Nothing3 - Start
    Long InsertDisk - Start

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

    ; What nothing uses.
    .dbyt 0
    .if TOS_VERSION < $102
    Long $0004CFC0
    .else
    Long $068F5E
    .endif
    .dbyt 0
    .if TOS_VERSION < $102
    Long $0004D040
    .else
    Long $068FDE
    .endif
    .dbyt 0
    .if TOS_VERSION < $102
    Long $0004D0C0
    .else
    Long $06905E
    .endif
    .dbyt 0
    .if TOS_VERSION < $102
    Long $0004D140
    .else
    Long $0690DE
    .endif
    .dbyt 0
    .if TOS_VERSION < $102
    Long $0004D18A
    .else
    Long $069128
    .endif
    .dbyt 0
    .if TOS_VERSION < $102
    Long $0004D1D4
    .else
    Long $069172
    .endif
    .dbyt 0
    .if TOS_VERSION < $102
    Long $0004D21E
    .else
    Long $0691BC
    .endif
    .dbyt 0
    .if TOS_VERSION < $102
    Long $0004D268
    .else
    Long $069206
    .endif
    .dbyt 0
    .if TOS_VERSION < $102
    Long $0004D2B2
    .else
    Long $069250
    .endif
    .dbyt 0
    .if TOS_VERSION < $102
    Long $0004D2FC
    .else
    Long $06929A
    .endif
    .dbyt 0
.if TOS_VERSION < $102
    Long $0004D346

; The texts of the dialogs, and those that are free, in the order of <AesParts::TextPlaces>.
Characters:
SelectorItemSelectorLabel:
    .byte "ITEM SELECTOR", 0
SelectorPath:
    .byte "@_____________________________________", 0
SelectorPathTemplate:
    .byte "______________________________________", 0
SelectorPathLetters:
    .byte "P", 0
SelectorName:
    .byte "@S234567890", 0
SelectorNameTemplate:
    .byte "________.___", 0
SelectorNameLetters:
    .byte "F", 0
SelectorPattern:
    .byte "@Skkk567890", 0
SelectorPatternTemplate:
    .byte "________.___", 0
SelectorPatternLetters:
    .byte "F", 0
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
SelectorDirectoryLabel:
    .byte "Directory:", 0
SelectorSelectionLabel:
    .byte "Selection:", 0
AlertText:
    .byte "MSG112345678901234567890123456", 0
AlertText2:
    .byte "MSG212345678901234567890123456", 0
AlertText3:
    .byte "MSG312345678901234567890123456", 0
AlertText4:
    .byte "MSG412345678901234567890123456", 0
AlertText5:
    .byte "MSG512345678901234567890123456", 0
AlertButton:
    .byte "BUT1123456", 0
AlertButton2:
    .byte "BUT2123456", 0
AlertButton3:
    .byte "BUT3123456", 0
PathVariable:
    .byte "PATH=", 0
DesktopProgram:
    .byte "DESKTOP.APP", 0
ProgramEnding:
    .byte ".APP", 0
FirstAccessory:
    .byte "DESK1.ACC", 0
Digits:
    .byte "0..9", 0
Capitals:
    .byte "A..Z ", $80, $8E, $8F, $90, $92, $99, $9A, $A5, $B5, $B6, $B7, $B8, $9E, $C2, "..", $DC, 0
CapitalsAndDigits:
    .byte "0..9A..Z ", $80, $8E, $8F, $90, $92, $99, $9A, $A5, $B5, $B6, $B7, $B8, $9E, $C2, "..", $DC, 0
PathCharacters:
    .byte "0..9a..zA..Z", $80, "..", $FF, "\?*:.", 0
FolderCharacters:
    .byte "0..9a..zA..Z", $80, "..", $FF, "\:", 0
PatternCharacters:
    .byte "a..z0..9A..Z", $80, "..", $FF, ":?*_", 0
NameCharacters:
    .byte "a..z0..9A..Z", $80, "..", $FF, "_", 0
Letters:
    .byte "a..zA..Z ", $80, "..", $FF, 0
LettersAndDigits:
    .byte "0..9a..zA..Z ", $80, "..", $FF, 0
WriteProtected:
    .byte "[2][You cannot modify the disk|in drive %S: because it is|physically write-protected.|"
    .byte "Before you retry, remove|write protection.][Cancel|Retry]", 0
NotResponding:
    .byte "[2][Drive %S: is not responding.|Please check the disk drive,|and insert a disk. If it is|"
    .byte "a hard disk, check its|connections.][Cancel|Retry]", 0
DamagedDisk:
    .byte "[2][Data on the disk in drive %S:|may be damaged. You must use|the right kind of floppy disk;|"
    .byte "you must connect your hard|disk properly.][Cancel|Retry]", 0
UnreadableDisk:
    .byte "[2][This application cannot read|data on the disk in drive %S:.|The disk must be formatted.|"
    .byte "The drive must have power and|be connected to your computer.][Cancel|Retry]", 0
DeafDevice:
    .byte "[2][Your output device is not|receiving data.  Before you|retry, make sure it has power,|"
    .byte "is on line, and is loaded with|paper or film.][Cancel|Retry]", 0
GemError:
    .byte "[3][GEM error.][Cancel]", 0
NotFound:
    .byte "[2][This application can't find|the folder or file you|just tried to access.][  OK  ]", 0
Nothing:
    .byte 0
NoRoom:
    .byte "[1][This application doesn't|have room to open another|document. To make room,|"
    .byte "close any document that|you don't need.][  OK  ]", 0
NameExists:
    .byte "[1][An item with this name|already exists in the|directory, or this item|"
    .byte "is set to Read-only status.][  OK  ]", 0
NoSuchDrive:
    .byte "[1][The drive you specified does|not exist. Check the drive's|identifier or change the|"
    .byte "drive identifier in the|DISK INFORMATION dialog.][Cancel]", 0
WorkingFolder:
    .byte "[1][You cannot delete the|folder in which you are|working.][  OK  ]", 0
NoProgramMemory:
    .byte "[1][There isn't enough memory in|your computer for the|application you just tried|to run.]"
    .byte "[  OK  ]", 0
TosError:
    .byte "[3][TOS error #%W.][Cancel]", 0
IllegalCall:
    .byte "[3][Bad Function #][Cancel]", 0
Nothing3:
    .byte 0
InsertDisk:
    .byte "[3][Please insert disk %S|into drive A:.][  OK  ]", 0

; What nothing uses.
KeptPlaces:
    Long $0004C532
    Long $0004C540
    Long $0004C567
    Long $0004C58E
    Long $0004C590
    Long $0004C59C
    Long $0004C5A9
    Long $0004C5AB
    Long $0004C5B7
    Long $0004C5C4
    Long $0004C5C6
    Long $0004C5D3
    Long $0004C5E3
    Long $0004C5E6
    Long $0004C5F3
    Long $0004C603
    Long $0004C606
    Long $0004C613
    Long $0004C623
    Long $0004C626
    Long $0004C633
    Long $0004C643
    Long $0004C646
    Long $0004C653
    Long $0004C663
    Long $0004C666
    Long $0004C673
    Long $0004C683
    Long $0004C686
    Long $0004C693
    Long $0004C6A3
    Long $0004C6A6
    Long $0004C6B3
    Long $0004C6C3
    Long $0004C6C6
    Long $0004C6D3
    Long $0004C6E3
    Long $0004C6E6
    Long $0004C6E9
    Long $0004C6F0
    Long $0004C6FB
    Long $0004C706
    Long $0004C725
    Long $0004C744
    Long $0004C763
    Long $0004C782
    Long $0004C7A1
    Long $0004C7AC
    Long $0004C7B7
    Long $0004C7C2
    Long $0004C7C8
    Long $0004C7D4
    Long $0004C7D9
    Long $0004C7E3
    Long $0004C7E8
    Long $0004C7FF
    Long $0004C81A
    Long $0004C830
    Long $0004C843
    Long $0004C858
    Long $0004C86A
    Long $0004C878
    Long $0004C88A
    Long $0004C91A
    Long $0004C9A7
    Long $0004CA3E
    Long $0004CAE6
    Long $0004CB7C
    Long $0004CB94
    Long $0004CBEA
    Long $0004CBEB
    Long $0004CC6B
    Long $0004CCD9
    Long $0004CD6A
    Long $0004CDAE
    Long $0004CE11
    Long $0004CE2D
    Long $0004CE49
    Long $0004CE4A
    .dbyt $4745
    .dbyt $4D2E
    .dbyt $5253
    .dbyt $4300
.else
    Long $0692E4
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

.if TOS_VERSION < $102
; Zeros that nothing uses.
.else
; The texts of the dialogs, and those that are free, in the order of <AesParts::TextPlaces>.
Characters:
SelectorItemSelectorLabel:
    .byte "ITEM SELECTOR", 0
SelectorPath:
    .byte "@_____________________________________", 0
SelectorPathTemplate:
    .byte "______________________________________", 0
SelectorPathLetters:
    .byte "P", 0
SelectorName:
    .byte "@S234567890", 0
SelectorNameTemplate:
    .byte "________.___", 0
SelectorNameLetters:
    .byte "F", 0
SelectorPattern:
    .byte "@Skkk567890", 0
SelectorPatternTemplate:
    .byte "________.___", 0
SelectorPatternLetters:
    .byte "F", 0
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
SelectorDirectoryLabel:
    .byte "Directory:", 0
SelectorSelectionLabel:
    .byte "Selection:", 0
AlertText:
    .byte "1234567890123456789012345678901", 0
AlertText2:
    .byte "1234567890123456789012345678901", 0
AlertText3:
    .byte "1234567890123456789012345678901", 0
AlertText4:
    .byte "1234567890123456789012345678901", 0
AlertText5:
    .byte "1234567890123456789012345678901", 0
AlertButton:
    .byte "BUT1123456", 0
AlertButton2:
    .byte "BUT2123456", 0
AlertButton3:
    .byte "BUT3123456", 0
PathVariable:
    .byte "PATH=", 0
DesktopProgram:
    .byte "DESKTOP.APP", 0
ProgramEnding:
    .byte ".APP", 0
FirstAccessory:
    .byte "DESK1.ACC", 0
Digits:
    .byte "0..9", 0
Capitals:
    .byte "A..Z ", $80, $8E, $8F, $90, $92, $99, $9A, $A5, $B5, $B6, $B7, $B8, $9E, $C2, "..", $DC, 0
CapitalsAndDigits:
    .byte "0..9A..Z ", $80, $8E, $8F, $90, $92, $99, $9A, $A5, $B5, $B6, $B7, $B8, $9E, $C2, "..", $DC, 0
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
WriteProtected:
    .byte "[2][You cannot modify the disk|in drive %S: because it is|physically write-protected.|"
    .byte "Before you retry, remove|write protection.][Cancel|Retry]", 0
NotResponding:
    .byte "[2][Drive %S: is not responding.|Please check the disk drive,|and insert a disk. If it is|"
    .byte "a hard disk, check its|connections.][Cancel|Retry]", 0
DamagedDisk:
    .byte "[2][Data on the disk in drive %S:|may be damaged. You must use|the right kind of floppy disk;|"
    .byte "you must connect your hard|disk properly.][Cancel|Retry]", 0
UnreadableDisk:
    .byte "[2][This application cannot read|data on the disk in drive %S:.|The disk must be formatted.|"
    .byte "The drive must have power and|be connected to your computer.][Cancel|Retry]", 0
DeafDevice:
    .byte "[2][Your output device is not|receiving data.  Before you|retry, make sure it has power,|"
    .byte "is on line, and is loaded with|paper or film.][Cancel|Retry]", 0
GemError:
    .byte "[3][GEM error.][Cancel]", 0
NotFound:
    .byte "[2][This application can't find|the folder or file you|just tried to access.][  OK  ]", 0
Nothing:
    .byte 0
NoRoom:
    .byte "[1][This application doesn't|have room to open another|document. To make room,|"
    .byte "close any document that|you don't need.][  OK  ]", 0
NameExists:
    .byte "[1][An item with this name|already exists in the|directory, or this item|"
    .byte "is set to Read-only status.][  OK  ]", 0
NoSuchDrive:
    .byte "[1][The drive you specified does|not exist. Check the drive's|identifier or change the|"
    .byte "drive identifier in the|DISK INFORMATION dialog.][Cancel]", 0
WorkingFolder:
    .byte 0
NoProgramMemory:
    .byte "[1][There isn't enough memory in|your computer for the|application you just tried|to run.]"
    .byte "[  OK  ]", 0
TosError:
    .byte "[3][TOS error #%W.][Cancel]", 0
IllegalCall:
    .byte "[3][Bad Function #][Cancel]", 0
Nothing3:
    .byte 0
InsertDisk:
    .byte "[3][Please insert disk %S|into drive A:.][  OK  ]", 0

    ; What nothing uses.
    .byte "GEMUSA.RSC", 0
.endif
    .dbyt 0
    .if TOS_VERSION < $102
    .dbyt 0
    .else
    .dbyt $069C
    .byte $48
    .endif
End:
.endscope

    .if TOS_VERSION < $102
    .res 2, 0 ; what was behind it in memory, which nothing uses
    .else
    .res 4, 0 ; what was behind it in memory, which nothing uses
    .endif

;; The Desktop's resource: its menu, its dialogs and its texts.
DesktopResourceData:
.scope DesktopParts
Start:
    .dbyt 0 ; <ResourceHeader::VERSION>
    .dbyt Objects - Start
    .dbyt EditedTexts - Start
    .dbyt Icons - Start
    .dbyt Pictures - Start
    .dbyt TextPlaces - Start
    .if TOS_VERSION < $102
    .dbyt KeptPlaces - Start
    .else
    .dbyt 0 ; no <ResourceHeader::LETTERS>
    .endif
    .dbyt PictureData - Start
    .dbyt PicturePlaces - Start
    .dbyt Trees - Start
    .if TOS_VERSION < $102
    .dbyt 170 ; <ResourceHeader::OBJECT_COUNT>
    .else
    .dbyt 172 ; <ResourceHeader::OBJECT_COUNT>
    .endif
    .dbyt 14 ; <ResourceHeader::TREE_COUNT>
    .dbyt 26 ; <ResourceHeader::TEXT_COUNT>
    .dbyt 0 ; <ResourceHeader::ICON_COUNT>
    .dbyt 1 ; <ResourceHeader::PICTURE_COUNT>
    .if TOS_VERSION < $102
    .dbyt 29 ; <ResourceHeader::TEXT_PLACE_COUNT>
    .else
    .dbyt 23 ; <ResourceHeader::TEXT_PLACE_COUNT>
    .endif
    .dbyt 0 ; <ResourceHeader::PICTURE_PLACE_COUNT>
    .dbyt End - Start

; Where the dialogs are.
Trees:
    Long MenuTree - Start
    Long FileTree - Start
    Long DiskTree - Start
    Long FolderInfoTree - Start
    Long AboutTree - Start
    Long TrashTree - Start
    Long OpenTree - Start
    Long InstallDriveTree - Start
    Long InstallProgramTree - Start
    Long CopyTree - Start
    Long DeleteTree - Start
    Long ConflictTree - Start
    Long NewFolderTree - Start
    Long PreferencesTree - Start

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
    Object 0, 8, 36, FRAME, 0, 0, 0, 0, 3 << 8 | 1, 80, 24 ; 7
    Object 17, 9, 16, BOX, 0, 0, OUTLINE | $1100, 2, 0, 20, 8 ; 8
    Object 10, -1, -1, LABEL, 0, 0, MenuDesktopInfo - Start, 0, 0, 20, 1 ; 9: <MenuItem::DESKTOP_INFO>
    Object 11, -1, -1, LABEL, 0, ObjectState::DISABLED, MenuLine - Start, 0, 1, 20, 1 ; 10
    Object 12, -1, -1, LABEL, 0, 0, MenuAccessory1 - Start, 0, 2, 20, 1 ; 11
    Object 13, -1, -1, LABEL, 0, 0, MenuAccessory2 - Start, 0, 3, 20, 1 ; 12
    Object 14, -1, -1, LABEL, 0, 0, MenuAccessory3 - Start, 0, 4, 20, 1 ; 13
    Object 15, -1, -1, LABEL, 0, 0, MenuAccessory4 - Start, 0, 5, 20, 1 ; 14
    Object 16, -1, -1, LABEL, 0, 0, MenuAccessory5 - Start, 0, 6, 20, 1 ; 15
    Object 8, -1, -1, LABEL, 0, 0, MenuAccessory6 - Start, 0, 7, 20, 1 ; 16
    Object 28, 18, 25, BOX, 0, 0, OUTLINE | $1100, 8, 0, 16, 8 ; 17
    Object 19, -1, -1, LABEL, 0, 0, MenuOpen - Start, 0, 0, 16, 1 ; 18: <MenuItem::OPEN>
    Object 20, -1, -1, LABEL, 0, 0, MenuShowInfo - Start, 0, 1, 16, 1 ; 19: <MenuItem::SHOW_INFO>
    Object 21, -1, -1, LABEL, 0, ObjectState::DISABLED, MenuLine2 - Start, 0, 2, 16, 1 ; 20
    Object 22, -1, -1, LABEL, 0, 0, MenuNewFolder - Start, 0, 3, 16, 1 ; 21: <MenuItem::NEW_FOLDER>
    Object 23, -1, -1, LABEL, 0, 0, MenuClose - Start, 0, 4, 16, 1 ; 22: <MenuItem::CLOSE>
    Object 24, -1, -1, LABEL, 0, 0, MenuCloseWindow - Start, 0, 5, 16, 1 ; 23: <MenuItem::CLOSE_WINDOW>
    Object 25, -1, -1, LABEL, 0, ObjectState::DISABLED, MenuLine3 - Start, 0, 6, 16, 1 ; 24
    Object 17, -1, -1, LABEL, 0, 0, MenuFormat - Start, 0, 7, 16, 1 ; 25: <MenuItem::FORMAT>
    Object -1, -1, -1, LABEL, 0, 0, MenuUnused - Start, 0, 8, 16, 1 ; 26: <MenuItem::UNUSED>
    .if TOS_VERSION < $102
    Object -1, -1, -1, LABEL, 0, 0, MenuLine4 - Start, 0, 9, 16, 1 ; 27
    .else
    Object -1, -1, -1, LABEL, 0, 0, MenuAccessory - Start, 0, 9, 16, 1 ; 27
    .endif
    Object 36, 29, 35, BOX, 0, 0, OUTLINE | $1100, 14, 0, 16, 7 ; 28
    Object 30, -1, -1, LABEL, 0, 0, MenuIcons - Start, 0, 0, 16, 1 ; 29: <MenuItem::ICONS>
    Object 31, -1, -1, LABEL, 0, 0, MenuText - Start, 0, 1, 16, 1 ; 30: <MenuItem::TEXT>
    .if TOS_VERSION < $102
    Object 32, -1, -1, LABEL, 0, ObjectState::DISABLED, MenuLine5 - Start, 0, 2, 16, 1 ; 31
    .else
    Object 32, -1, -1, LABEL, 0, ObjectState::DISABLED, MenuLine4 - Start, 0, 2, 16, 1 ; 31
    .endif
    Object 33, -1, -1, LABEL, 0, 0, MenuByName - Start, 0, 3, 16, 1 ; 32: <MenuItem::BY_NAME>
    Object 34, -1, -1, LABEL, 0, 0, MenuByDate - Start, 0, 4, 16, 1 ; 33: <MenuItem::BY_DATE>
    Object 35, -1, -1, LABEL, 0, 0, MenuBySize - Start, 0, 5, 16, 1 ; 34: <MenuItem::BY_SIZE>
    Object 28, -1, -1, LABEL, 0, 0, MenuByKind - Start, 0, 6, 16, 1 ; 35: <MenuItem::BY_KIND>
    .if TOS_VERSION < $102
    Object 7, 37, 42, BOX, 0, 0, OUTLINE | $1100, 14, 0, 25, 6 ; 36
    .else
    Object 7, 37, 44, BOX, 0, 0, OUTLINE | $1100, 14, 0, 25, 8 ; 36
    .endif
    Object 38, -1, -1, LABEL, 0, 0, MenuInstallDrive - Start, 0, 0, 25, 1 ; 37: <MenuItem::INSTALL_DRIVE>
    Object 39, -1, -1, LABEL, 0, 0, MenuInstallProgram - Start, 0, 1, 25, 1 ; 38: <MenuItem::INSTALL_PROGRAM>
    .if TOS_VERSION < $102
    Object 40, -1, -1, LABEL, 0, ObjectState::DISABLED, MenuLine6 - Start, 0, 2, 25, 1 ; 39
    .else
    Object 40, -1, -1, LABEL, 0, ObjectState::DISABLED, MenuLine5 - Start, 0, 2, 25, 1 ; 39
    .endif
    Object 41, -1, -1, LABEL, 0, 0, MenuPreferences - Start, 0, 3, 25, 1 ; 40: <MenuItem::PREFERENCES>
    Object 42, -1, -1, LABEL, 0, 0, MenuSaveDesktop - Start, 0, 4, 25, 1 ; 41: <MenuItem::SAVE_DESKTOP>
    .if TOS_VERSION < $102
    Object 36, -1, -1, LABEL, 0, 0, MenuPrintScreen - Start, 0, 5, 25, 1 ; 42: <MenuItem::PRINT_SCREEN>
    .else
    Object 43, -1, -1, LABEL, 0, 0, MenuPrintScreen - Start, 0, 5, 25, 1 ; 42: <MenuItem::PRINT_SCREEN>
    Object 44, -1, -1, LABEL, 0, ObjectState::DISABLED, MenuLine6 - Start, 0, 6, 25, 1 ; 43: <MenuItem::LINE>
    Object 36, -1, -1, LABEL, 0, 0, MenuBlitter - Start, 0, 7, 25, 1 ; 44: <MenuItem::BLITTER>
    .endif

;; <DesktopDialog::FILE>.
FileTree:
    Object -1, 1, 11, BOX, 0, ObjectState::OUTLINED, 2 << 16 | $1100, 0, 0, 38, 13 ; 0
    Object 2, -1, -1, LABEL, 0, 0, FileItemInformationLabel - Start, 1, 1, 16, 1 ; 1
    Object 3, -1, -1, BOXED_FORM_TEXT, TYPED_IN, 0, FileNameField - Start, 10, 3, 19, 1 ; 2: <FileDialog::NAME>
    Object 4, -1, -1, BOXED_FORM_TEXT, 0, 0, FileBytesField - Start, 1, 4, 24, 1 ; 3: <FileDialog::BYTES>
    Object 5, -1, -1, BOXED_FORM_TEXT, 0, 0, FileDateField - Start, 1, 5, 24, 1 ; 4: <FileDialog::DATE>
    Object 6, -1, -1, BOXED_FORM_TEXT, 0, 0, FileTimeField - Start, 27, 5, 8, 1 ; 5: <FileDialog::TIME>
    Object 7, -1, -1, LABEL, 0, 0, FileAttributesLabel - Start, 4, 7, 11, 1 ; 6
    Object 10, 8, 9, FRAME, 0, 0, 0, 19, 7, 23, 3 ; 7
    Object 9, -1, -1, BUTTON, CHOICE, 0, FileReadWrite - Start, 0, 0, 11, 1 ; 8: <FileDialog::READ_WRITE>
    Object 7, -1, -1, BUTTON, CHOICE, 0, FileReadOnly - Start, 0, 2, 10, 1 ; 9: <FileDialog::READ_ONLY>
    Object 11, -1, -1, BUTTON, DEFAULT_BUTTON, 0, FileOk - Start, 9, 11, 8, 1 ; 10: <FileDialog::OK>
    Object 0, -1, -1, BUTTON, EXIT_BUTTON | LAST_ONE, 0, FileCancel - Start, 25, 11, 8, 1 ; 11: <FileDialog::CANCEL>

;; <DesktopDialog::DISK>.
DiskTree:
    Object -1, 1, 8, BOX, 0, ObjectState::OUTLINED, 2 << 16 | $1100, 0, 0, 38, 12 ; 0
    Object 2, -1, -1, LABEL, 0, 0, DiskInformationLabel - Start, 3, 1, 16, 1 ; 1
    Object 3, -1, -1, BOXED_FORM_TEXT, 0, 0, DiskDriveField - Start, 4, 3, 21, 1 ; 2: <DiskDialog::DRIVE>
    Object 4, -1, -1, BOXED_FORM_TEXT, 0, 0, DiskLabelField - Start, 10, 4, 24, 1 ; 3: <DiskDialog::LABEL>
    Object 5, -1, -1, BOXED_FORM_TEXT, 0, 0, DiskFoldersField - Start, 3, 5, 28, 1 ; 4: <DiskDialog::FOLDERS>
    Object 6, -1, -1, BOXED_FORM_TEXT, 0, 0, DiskFilesField - Start, 5, 6, 26, 1 ; 5: <DiskDialog::FILES>
    Object 7, -1, -1, BOXED_FORM_TEXT, 0, 0, DiskUsedField - Start, 10, 7, 21, 1 ; 6: <DiskDialog::USED>
    Object 8, -1, -1, BOXED_FORM_TEXT, 0, 0, DiskFreeField - Start, 5, 8, 26, 1 ; 7: <DiskDialog::FREE>
    .if TOS_VERSION < $102
    Object 0, -1, -1, BUTTON, DEFAULT_BUTTON | LAST_ONE, 0, FileOk - Start, 26, 10, 8, 1 ; 8: <DiskDialog::OK>
    .else
    Object 0, -1, -1, BUTTON, DEFAULT_BUTTON | LAST_ONE, 0, DiskOk - Start, 26, 10, 8, 1 ; 8: <DiskDialog::OK>
    .endif

;; <DesktopDialog::FOLDER_INFO>.
FolderInfoTree:
    Object -1, 1, 8, BOX, 0, ObjectState::OUTLINED, 2 << 16 | $1100, 0, 0, 38, 11 ; 0
    Object 2, -1, -1, LABEL, 0, 0, FolderInformationLabel - Start, 1, 1, 18, 1 ; 1
    Object 3, -1, -1, BOXED_FORM_TEXT, 0, 0, FolderInfoNameField - Start, 7, 3, 26, 1 ; 2: <FolderInfoDialog::NAME>
    Object 4, -1, -1, BOXED_FORM_TEXT, 0, 0, FolderInfoDateField - Start, 11, 4, 20, 1 ; 3: <FolderInfoDialog::DATE>
    Object 5, -1, -1, BOXED_FORM_TEXT, 0, 0, FolderInfoTimeField - Start, 29, 4, 8, 1 ; 4: <FolderInfoDialog::TIME>
    Object 6, -1, -1, BOXED_FORM_TEXT, 0, 0, DiskFoldersField - Start, 1, 5, 28, 1 ; 5: <FolderInfoDialog::FOLDERS>
    Object 7, -1, -1, BOXED_FORM_TEXT, 0, 0, DiskFilesField - Start, 3, 6, 26, 1 ; 6: <FolderInfoDialog::FILES>
    Object 8, -1, -1, BOXED_FORM_TEXT, 0, 0, DiskUsedField - Start, 8, 7, 21, 1 ; 7: <FolderInfoDialog::BYTES>
    .if TOS_VERSION < $102
    Object 0, -1, -1, BUTTON, DEFAULT_BUTTON | LAST_ONE, 0, FileOk - Start, 26, 9, 8, 1 ; 8: <FolderInfoDialog::OK>
    .else
    ; 8: <FolderInfoDialog::OK>
    Object 0, -1, -1, BUTTON, DEFAULT_BUTTON | LAST_ONE, 0, FolderInfoOk - Start, 26, 9, 8, 1
    .endif

;; <DesktopDialog::ABOUT>.
AboutTree:
    Object -1, 1, 11, BOX, 0, ObjectState::OUTLINED, 2 << 16 | $1100, 0, 0, 38, 16 ; 0
    Object 2, -1, -1, PICTURE, 0, 0, Emblem - Start, 4 << 8 | 16, 5, 4, 4 ; 1: <AboutDialog::EMBLEM>
    Object 3, -1, -1, LABEL, 0, 0, AboutGemGraphicsEnvironmentManagerLabel - Start, 3, 1, 32, 1 ; 2
    Object 4, -1, -1, LABEL, 0, 0, AboutLine - Start, 11, 4, 7, 1 ; 3
    .if TOS_VERSION < $102
    Object 5, -1, -1, LABEL, 0, 0, AboutTosLabel - Start, 9, 3, 16, 1 ; 4
    Object 6, -1, -1, LABEL, 0, 0, AboutLine2 - Start, 15, 5, 16, 1 ; 5
    Object 7, -1, -1, LABEL, 0, 0, AboutLine3 - Start, 9, 6, 29, 1 ; 6
    Object 8, -1, -1, LABEL, 0, 0, AboutAllRightsReservedLabel - Start, 11, 12, 22, 1 ; 7
    Object 9, -1, -1, LABEL, 0, 0, AboutCopyrightC1985Label - Start, 11, 9, 10, 1 ; 8
    Object 10, -1, -1, LABEL, 0, 0, AboutDigitalResearchIncLabel - Start, 10, 11, 0, 1 ; 9
    Object 11, -1, -1, LABEL, 0, 0, AboutAtariCorpLabel - Start, 15, 10, 42, 1 ; 10
    Object 0, -1, -1, BUTTON, DEFAULT_BUTTON | LAST_ONE, 0, FileOk - Start, 15, 14, 8, 1 ; 11: <AboutDialog::OK>
    .else
    Object 5, -1, -1, LABEL, 0, 0, AboutTosLabel - Start, 17, 3, 16, 1 ; 4
    Object 6, -1, -1, LABEL, 0, 0, AboutTextLabel - Start, 15, 5, 16, 1 ; 5
    Object 7, -1, -1, LABEL, 0, 0, AboutTextLabel2 - Start, 9, 6, 29, 1 ; 6
    Object 8, -1, -1, LABEL, 0, 0, AboutAllRightsReservedLabel - Start, 9, 12, 22, 1 ; 7
    Object 9, -1, -1, LABEL, 0, 0, AboutCopyrightC19861987Label - Start, 7, 9, 10, 1 ; 8
    Object 10, -1, -1, LABEL, 0, 0, AboutDigitalResearchIncLabel - Start, 8, 11, 0, 1 ; 9
    Object 11, -1, -1, LABEL, 0, 0, AboutAtariCorporationLabel - Start, 11, 10, 42, 1 ; 10
    Object 0, -1, -1, BUTTON, DEFAULT_BUTTON | LAST_ONE, 0, AboutOk - Start, 15, 14, 8, 1 ; 11: <AboutDialog::OK>
    .endif

;; <DesktopDialog::TRASH>.
TrashTree:
    Object -1, 1, 7, BOX, 0, ObjectState::OUTLINED, 2 << 16 | $1100, 0, 0, 38, 11 ; 0
    Object 2, -1, -1, LABEL, 0, 0, TrashInformationLabel - Start, 3, 1, 23, 1 ; 1
    Object 3, -1, -1, LABEL, 0, 0, TrashTheTrashCanIsLabel - Start, 3, 3, 23, 1 ; 2
    Object 4, -1, -1, LABEL, 0, 0, TrashDestinationToWhichYouLabel - Start, 3, 4, 23, 1 ; 3
    Object 5, -1, -1, LABEL, 0, 0, TrashTheDisksFoldersDocumentsLabel - Start, 3, 5, 23, 1 ; 4
    Object 6, -1, -1, LABEL, 0, 0, TrashOrApplicationsThatYouLabel - Start, 3, 6, 23, 1 ; 5
    Object 7, -1, -1, LABEL, 0, 0, TrashToDeletePermanentlyLabel - Start, 3, 7, 23, 1 ; 6
    .if TOS_VERSION < $102
    Object 0, -1, -1, BUTTON, DEFAULT_BUTTON | LAST_ONE, 0, FileOk - Start, 26, 9, 8, 1 ; 7
    .else
    Object 0, -1, -1, BUTTON, DEFAULT_BUTTON | LAST_ONE, 0, TrashOk - Start, 26, 9, 8, 1 ; 7
    .endif

;; <DesktopDialog::OPEN>.
OpenTree:
    Object -1, 1, 6, BOX, 0, ObjectState::OUTLINED, 2 << 16 | $1100, 0, 0, 40, 9 ; 0
    Object 2, -1, -1, LABEL, 0, 0, OpenApplicationLabel - Start, 3, 1, 16, 1 ; 1
    Object 3, -1, -1, BOXED_FORM_TEXT, TYPED_IN, 0, OpenNameField - Start, 7, 3, 19, 1 ; 2: <OpenDialog::NAME>
    ; 3: <OpenDialog::PARAMETERS>
    Object 4, -1, -1, BOXED_FORM_TEXT, TYPED_IN, 0, OpenParametersField - Start, 1, 5, 38, 1
    .if TOS_VERSION < $102
    Object 5, -1, -1, BUTTON, DEFAULT_BUTTON, 0, FileOk - Start, 9, 7, 8, 1 ; 4: <OpenDialog::OK>
    Object 6, -1, -1, BUTTON, EXIT_BUTTON, 0, FileCancel - Start, 25, 7, 8, 1 ; 5: <OpenDialog::CANCEL>
    .else
    Object 5, -1, -1, BUTTON, DEFAULT_BUTTON, 0, OpenOk - Start, 9, 7, 8, 1 ; 4: <OpenDialog::OK>
    Object 6, -1, -1, BUTTON, EXIT_BUTTON, 0, OpenCancel - Start, 25, 7, 8, 1 ; 5: <OpenDialog::CANCEL>
    .endif
    Object 0, -1, -1, LABEL, LAST_ONE, 0, OpenParametersLabel - Start, 1, 4, 12, 1 ; 6

;; <DesktopDialog::INSTALL_DRIVE>.
InstallDriveTree:
    Object -1, 1, 10, BOX, 0, ObjectState::OUTLINED, 2 << 16 | $1100, 0, 0, 38, 8 ; 0
    Object 2, -1, -1, LABEL, 0, 0, DriveInstallDiskDriveLabel - Start, 3, 1, 18, 1 ; 1
    Object 3, -1, -1, BOXED_FORM_TEXT, TYPED_IN, 0, DriveLetterField - Start, 1, 3, 20, 1 ; 2: <DriveDialog::LETTER>
    Object 8, -1, -1, BOXED_FORM_TEXT, TYPED_IN, 0, DriveNameField - Start, 7, 4, 25, 1 ; 3: <DriveDialog::NAME>
    .if TOS_VERSION < $102
    Object -1, -1, -1, LABEL, 0, 0, DriveIconTypeLabel - Start, 8, 6, 10, 1 ; 4
    .else
    Object -1, -1, -1, LABEL, 0, 0, DriveTextLabel - Start, 8, 6, 10, 1 ; 4
    .endif
    Object -1, -1, -1, FRAME, 0, 0, 0, 18, 6, 24, 1 ; 5
    .if TOS_VERSION < $102
    Object -1, -1, -1, BUTTON, CHOICE, 0, DriveFloppy - Start, 1, 0, 8, 1 ; 6
    Object -1, -1, -1, BUTTON, CHOICE, 0, DriveHard - Start, 10, 0, 8, 1 ; 7
    .else
    Object -1, -1, -1, BUTTON, CHOICE, 0, DriveText - Start, 1, 0, 8, 1 ; 6
    Object -1, -1, -1, BUTTON, CHOICE, 0, DriveText2 - Start, 10, 0, 8, 1 ; 7
    .endif
    Object 9, -1, -1, BUTTON, EXIT_BUTTON, 0, DriveInstall - Start, 6, 6, 8, 1 ; 8: <DriveDialog::INSTALL>
    Object 10, -1, -1, BUTTON, EXIT_BUTTON, 0, DriveRemove - Start, 16, 6, 8, 1 ; 9: <DriveDialog::REMOVE>
    .if TOS_VERSION < $102
    Object 0, -1, -1, BUTTON, DEFAULT_BUTTON | LAST_ONE, 0, FileCancel - Start, 26, 6, 8, 1 ; 10: <DriveDialog::CANCEL>
    .else
    Object 0, -1, -1, BUTTON, DEFAULT_BUTTON | LAST_ONE, 0, DriveCancel - Start, 26, 6, 8, 1 ; 10: <DriveDialog::CANCEL>
    .endif

;; <DesktopDialog::INSTALL_PROGRAM>.
InstallProgramTree:
    Object -1, 1, 10, BOX, 0, ObjectState::OUTLINED, 2 << 16 | $1100, 0, 0, 38, 13 ; 0
    Object 2, -1, -1, LABEL, 0, 0, ProgramInstallApplicationLabel - Start, 3, 1, 19, 1 ; 1
    Object 3, -1, -1, BOXED_FORM_TEXT, 0, 0, ProgramNameField - Start, 3, 3, 31, 1 ; 2: <ProgramDialog::NAME>
    ; 3: <ProgramDialog::DOCUMENTS>
    Object 4, -1, -1, BOXED_FORM_TEXT, TYPED_IN, 0, ProgramDocumentsField - Start, 6, 4, 19, 1
    Object 5, -1, -1, LABEL, 0, 0, ProgramApplicationTypeLabel - Start, 11, 5, 17, 1 ; 4
    Object 9, 6, 8, FRAME, 0, 0, 0, 1, 7, 40, 4 ; 5
    Object 7, -1, -1, BUTTON, CHOICE, 0, ProgramUsesGem - Start, 0, 0, 5, 1 ; 6: <ProgramDialog::USES_GEM>
    Object 8, -1, -1, BUTTON, CHOICE, 0, ProgramTos - Start, 7, 0, 5, 1 ; 7: <ProgramDialog::TOS>
    Object 5, -1, -1, BUTTON, CHOICE, 0, ProgramParameters - Start, 14, 0, 22, 1 ; 8: <ProgramDialog::PARAMETERS>
    .if TOS_VERSION < $102
    Object 10, -1, -1, BUTTON, EXIT_BUTTON, 0, FileOk - Start, 18, 11, 8, 1 ; 9: <ProgramDialog::OK>
    Object 0, -1, -1, BUTTON, DEFAULT_BUTTON, 0, FileCancel - Start, 28, 11, 8, 1 ; 10: <ProgramDialog::CANCEL>
    Object -1, -1, -1, BUTTON, CHOICE | LAST_ONE, 0, ProgramLine - Start, 13, 2, 22, 1 ; 11
    .else
    Object 10, -1, -1, BUTTON, EXIT_BUTTON, 0, ProgramOk - Start, 18, 11, 8, 1 ; 9: <ProgramDialog::OK>
    Object 0, -1, -1, BUTTON, DEFAULT_BUTTON, 0, ProgramCancel - Start, 28, 11, 8, 1 ; 10: <ProgramDialog::CANCEL>
    Object -1, -1, -1, BUTTON, CHOICE | LAST_ONE, 0, ProgramText - Start, 13, 2, 22, 1 ; 11
    .endif

;; <DesktopDialog::COPY>.
CopyTree:
    Object -1, 1, 5, BOX, 0, ObjectState::OUTLINED, 2 << 16 | $1100, 0, 0, 34, 8 ; 0
    Object 2, -1, -1, LABEL, 0, 0, CopyFoldersItemsLabel - Start, 3, 1, 20, 1 ; 1
    Object 3, -1, -1, BOXED_FORM_TEXT, 0, 0, CopyFoldersField - Start, 3, 3, 22, 1 ; 2: <CopyDialog::FOLDERS>
    Object 4, -1, -1, BOXED_FORM_TEXT, 0, 0, CopyFilesField - Start, 5, 4, 20, 1 ; 3: <CopyDialog::FILES>
    .if TOS_VERSION < $102
    Object 5, -1, -1, BUTTON, DEFAULT_BUTTON, 0, FileOk - Start, 13, 6, 8, 1 ; 4: <CopyDialog::OK>
    Object 0, -1, -1, BUTTON, EXIT_BUTTON | LAST_ONE, 0, FileCancel - Start, 23, 6, 8, 1 ; 5: <CopyDialog::CANCEL>
    .else
    Object 5, -1, -1, BUTTON, DEFAULT_BUTTON, 0, CopyOk - Start, 13, 6, 8, 1 ; 4: <CopyDialog::OK>
    Object 0, -1, -1, BUTTON, EXIT_BUTTON | LAST_ONE, 0, CopyCancel - Start, 23, 6, 8, 1 ; 5: <CopyDialog::CANCEL>
    .endif

;; <DesktopDialog::DELETE>.
DeleteTree:
    Object -1, 1, 5, BOX, 0, ObjectState::OUTLINED, 2 << 16 | $1100, 0, 0, 30, 8 ; 0
    Object 2, -1, -1, LABEL, 0, 0, DeleteFoldersItemsLabel - Start, 3, 1, 23, 1 ; 1
    Object 3, -1, -1, BOXED_FORM_TEXT, 0, 0, DeleteFoldersToDeleteField - Start, 3, 3, 24, 1 ; 2
    Object 4, -1, -1, BOXED_FORM_TEXT, 0, 0, DeleteItemsToDeleteField - Start, 5, 4, 22, 1 ; 3
    .if TOS_VERSION < $102
    Object 5, -1, -1, BUTTON, EXIT_BUTTON, 0, FileOk - Start, 9, 6, 8, 1 ; 4
    Object 0, -1, -1, BUTTON, DEFAULT_BUTTON | LAST_ONE, 0, FileCancel - Start, 19, 6, 8, 1 ; 5
    .else
    Object 5, -1, -1, BUTTON, EXIT_BUTTON, 0, DeleteOk - Start, 9, 6, 8, 1 ; 4
    Object 0, -1, -1, BUTTON, DEFAULT_BUTTON | LAST_ONE, 0, DeleteCancel - Start, 19, 6, 8, 1 ; 5
    .endif

;; <DesktopDialog::CONFLICT>.
ConflictTree:
    Object -1, 1, 5, BOX, 0, ObjectState::OUTLINED, 2 << 16 | $1100, 0, 0, 34, 8 ; 0
    Object 2, -1, -1, LABEL, 0, 0, ConflictNameConflictDuringCopyLabel - Start, 3, 1, 25, 1 ; 1
    Object 3, -1, -1, BOXED_FORM_TEXT, 0, 0, ConflictNameField - Start, 3, 3, 27, 1 ; 2: <ConflictDialog::NAME>
    ; 3: <ConflictDialog::NEW_NAME>
    Object 4, -1, -1, BOXED_FORM_TEXT, TYPED_IN, 0, ConflictNewNameField - Start, 4, 4, 26, 1
    .if TOS_VERSION < $102
    Object 5, -1, -1, BUTTON, DEFAULT_BUTTON, 0, FileOk - Start, 13, 6, 8, 1 ; 4: <ConflictDialog::COPY>
    Object 0, -1, -1, BUTTON, EXIT_BUTTON | LAST_ONE, 0, FileCancel - Start, 23, 6, 8, 1 ; 5: <ConflictDialog::QUIT>
    .else
    Object 5, -1, -1, BUTTON, DEFAULT_BUTTON, 0, ConflictCopy - Start, 13, 6, 8, 1 ; 4: <ConflictDialog::COPY>
    Object 0, -1, -1, BUTTON, EXIT_BUTTON | LAST_ONE, 0, ConflictQuit - Start, 23, 6, 8, 1 ; 5: <ConflictDialog::QUIT>
    .endif

;; <DesktopDialog::NEW_FOLDER>.
NewFolderTree:
    Object -1, 1, 4, BOX, 0, ObjectState::OUTLINED, 2 << 16 | $1100, 0, 0, 27, 7 ; 0
    Object 2, -1, -1, LABEL, 0, 0, NewFolderLabel - Start, 3, 1, 10, 1 ; 1
    Object 3, -1, -1, BOXED_FORM_TEXT, TYPED_IN, 0, NewFolderNameField - Start, 3, 3, 19, 1 ; 2: <FolderDialog::NAME>
    .if TOS_VERSION < $102
    Object 4, -1, -1, BUTTON, DEFAULT_BUTTON, 0, FileOk - Start, 6, 5, 8, 1 ; 3: <FolderDialog::OK>
    Object 0, -1, -1, BUTTON, EXIT_BUTTON | LAST_ONE, 0, FileCancel - Start, 16, 5, 8, 1 ; 4: <FolderDialog::CANCEL>
    .else
    Object 4, -1, -1, BUTTON, DEFAULT_BUTTON, 0, NewFolderOk - Start, 6, 5, 8, 1 ; 3: <FolderDialog::OK>
    ; 4: <FolderDialog::CANCEL>
    Object 0, -1, -1, BUTTON, EXIT_BUTTON | LAST_ONE, 0, NewFolderCancel - Start, 16, 5, 8, 1
    .endif

;; <DesktopDialog::PREFERENCES>.
PreferencesTree:
    Object -1, 1, 20, BOX, 0, ObjectState::OUTLINED, 2 << 16 | $1100, 0, 0, 38, 13 ; 0
    Object 2, -1, -1, LABEL, 0, 0, PreferenceSetPreferencesLabel - Start, 3, 1, 16, 1 ; 1
    Object 3, -1, -1, LABEL, 0, 0, PreferenceConfirmDeletesLabel - Start, 4, 3, 16, 1 ; 2
    Object 6, 4, 5, FRAME, 0, 0, 0, 22, 3, 12, 1 ; 3
    ; 4: <PreferencesDialog::ASK_TO_DELETE>
    Object 5, -1, -1, BUTTON, CHOICE, 0, PreferenceAskToDelete - Start, 0, 0, 5, 1
    ; 5: <PreferencesDialog::DELETE_UNASKED>
    Object 3, -1, -1, BUTTON, CHOICE, 0, PreferenceDeleteUnasked - Start, 7, 0, 5, 1
    Object 7, -1, -1, LABEL, 0, 0, PreferenceConfirmCopiesLabel - Start, 5, 5, 15, 1 ; 6
    Object 17, 8, 9, FRAME, 0, 0, 0, 22, 5, 12, 1 ; 7
    Object 9, -1, -1, BUTTON, CHOICE, 0, PreferenceAskToCopy - Start, 0, 0, 5, 1 ; 8: <PreferencesDialog::ASK_TO_COPY>
    ; 9: <PreferencesDialog::COPY_UNASKED>
    Object 7, -1, -1, BUTTON, CHOICE, 0, PreferenceCopyUnasked - Start, 7, 0, 5, 1
    .if TOS_VERSION < $102
    Object 11, -1, -1, LABEL, 0, 0, PreferenceLine - Start, 9, 7, 19, 1 ; 10
    .else
    Object 11, -1, -1, LABEL, 0, 0, PreferenceTextLabel - Start, 9, 7, 19, 1 ; 10
    .endif
    Object 17, 12, 16, FRAME, 0, 0, 0, 3, 9, 31, 2 ; 11
    .if TOS_VERSION < $102
    Object 13, -1, -1, BUTTON, CHOICE, 0, PreferenceLine2 - Start, 0, 0, 7, 1 ; 12
    Object 14, -1, -1, BUTTON, CHOICE, 0, PreferenceLine3 - Start, 9, 0, 3, 1 ; 13
    Object 15, -1, -1, BUTTON, CHOICE, 0, PreferenceLine4 - Start, 14, 0, 3, 1 ; 14
    Object 16, -1, -1, BUTTON, CHOICE, 0, PreferenceLine5 - Start, 19, 0, 3, 1 ; 15
    Object 11, -1, -1, BUTTON, CHOICE, 0, PreferenceLine6 - Start, 24, 0, 7, 1 ; 16
    Object 18, -1, -1, BUTTON, DEFAULT_BUTTON, 0, FileOk - Start, 17, 11, 8, 1 ; 17: <PreferencesDialog::OK>
    Object 19, -1, -1, BUTTON, EXIT_BUTTON, 0, FileCancel - Start, 27, 11, 8, 1 ; 18: <PreferencesDialog::CANCEL>
    .else
    Object 13, -1, -1, BUTTON, CHOICE, 0, PreferenceText - Start, 0, 0, 7, 1 ; 12
    Object 14, -1, -1, BUTTON, CHOICE, 0, PreferenceText2 - Start, 9, 0, 3, 1 ; 13
    Object 15, -1, -1, BUTTON, CHOICE, 0, PreferenceText3 - Start, 14, 0, 3, 1 ; 14
    Object 16, -1, -1, BUTTON, CHOICE, 0, PreferenceText4 - Start, 19, 0, 3, 1 ; 15
    Object 11, -1, -1, BUTTON, CHOICE, 0, PreferenceText5 - Start, 24, 0, 7, 1 ; 16
    Object 18, -1, -1, BUTTON, DEFAULT_BUTTON, 0, PreferenceOk - Start, 17, 11, 8, 1 ; 17: <PreferencesDialog::OK>
    Object 19, -1, -1, BUTTON, EXIT_BUTTON, 0, PreferenceCancel - Start, 27, 11, 8, 1 ; 18: <PreferencesDialog::CANCEL>
    .endif
    Object 20, -1, -1, LABEL, 0, 0, PreferenceSetScreenResolutionLabel - Start, 7, 7, 31, 2 ; 19
    Object 0, 21, 23, FRAME, 0, 0, 0, 3, 9, 31, 2 ; 20
    Object 22, -1, -1, BUTTON, CHOICE, 0, PreferenceLow - Start, 4, 0, 5, 1 ; 21: <PreferencesDialog::LOW>
    Object 23, -1, -1, BUTTON, CHOICE, 0, PreferenceMedium - Start, 12, 0, 7, 1 ; 22: <PreferencesDialog::MEDIUM>
    Object 20, -1, -1, BUTTON, CHOICE | LAST_ONE, 0, PreferenceHigh - Start, 22, 0, 5, 1 ; 23: <PreferencesDialog::HIGH>

; The texts with fonts and colors.
EditedTexts:
FileNameField:
    EditedLengths FileName, FileNameTemplate, FileNameLetters, 3, 0, 0, $1100, 0, 2, 22
FileBytesField:
    EditedLengths FileBytes, FileBytesTemplate, FileBytesLetters, 3, 0, 1, $1100, 0, 12, 26
FileDateField:
    EditedLengths FileDate, FileDateTemplate, FileDateLetters, 3, 0, 1, $1100, 0, 6, 29
FileTimeField:
    EditedLengths FileTime, FileTimeTemplate, FileTimeLetters, 3, 0, 1, $1100, 0, 6, 27
DiskDriveField:
    Edited DiskDrive, DiskDriveTemplate, DiskDriveLetters, 3, 0, 0, $1100, 0
DiskLabelField:
    EditedLengths DiskLabel, DiskLabelTemplate, DiskLabelLetters, 3, 0, 0, $1100, 0, 12, 26
DiskFoldersField:
    Edited DiskFolders, DiskFoldersTemplate, DiskFoldersLetters, 3, 0, 1, $1100, 0
DiskFilesField:
    Edited DiskFiles, DiskFilesTemplate, DiskFilesLetters, 3, 0, 1, $1100, 0
DiskUsedField:
    Edited DiskUsed, DiskUsedTemplate, DiskUsedLetters, 3, 0, 1, $1100, 0
DiskFreeField:
    Edited DiskFree, DiskFreeTemplate, DiskFreeLetters, 3, 0, 1, $1100, 0
FolderInfoNameField:
    Edited FolderInfoName, FolderInfoNameTemplate, FolderInfoNameLetters, 3, 0, 0, $1100, 0
FolderInfoDateField:
    Edited FolderInfoDate, FolderInfoDateTemplate, FolderInfoDateLetters, 3, 0, 0, $1100, 0
FolderInfoTimeField:
    Edited FolderInfoTime, FolderInfoTimeTemplate, FolderInfoTimeLetters, 3, 0, 0, $1100, 0
OpenNameField:
    Edited OpenName, OpenNameTemplate, OpenNameLetters, 3, 0, 0, $1100, 0
OpenParametersField:
    Edited OpenParameters, OpenParametersTemplate, OpenParametersLetters, 3, 0, 0, $1100, 0
DriveLetterField:
    EditedLengths DriveLetter, DriveLetterTemplate, DriveLetterLetters, 3, 0, 0, $1100, 0, 2, 19
DriveNameField:
    Edited DriveName, DriveNameTemplate, DriveNameLetters, 3, 0, 0, $1100, 0
ProgramNameField:
    Edited ProgramName, ProgramNameTemplate, ProgramNameLetters, 3, 0, 0, $1100, 0
ProgramDocumentsField:
    EditedLengths ProgramDocuments, ProgramDocumentsTemplate, ProgramDocumentsLetters, 3, 0, 0, $1100, 0, 12, 32
CopyFoldersField:
    Edited CopyFolders, CopyFoldersTemplate, CopyFoldersLetters, 3, 0, 1, $1100, 0
CopyFilesField:
    Edited CopyFiles, CopyFilesTemplate, CopyFilesLetters, 3, 0, 1, $1100, 0
DeleteFoldersToDeleteField:
    Edited DeleteFoldersToDelete, DeleteFoldersToDeleteTemplate, DeleteFoldersToDeleteLetters, 3, 0, 1, $1100, 0
DeleteItemsToDeleteField:
    Edited DeleteItemsToDelete, DeleteItemsToDeleteTemplate, DeleteItemsToDeleteLetters, 3, 0, 1, $1100, 0
ConflictNameField:
    EditedLengths ConflictName, ConflictNameTemplate, ConflictNameLetters, 3, 0, 0, $1100, 0, 0, 0
ConflictNewNameField:
    EditedLengths ConflictNewName, ConflictNewNameTemplate, ConflictNewNameLetters, 3, 0, 0, $1100, 0, 0, 0
NewFolderNameField:
    EditedLengths NewFolderName, NewFolderNameTemplate, NewFolderNameLetters, 3, 0, 0, $1100, 0, 0, 0

.if TOS_VERSION < $102
; What nothing uses.
KeptPlaces:
    Long $0005472A
    Long $00054731
    Long $00054738
    Long $0005473F
    Long $00054749
    Long $0005475B
    Long $00054770
    Long $00054772
    Long $00054774
    Long $00054776
    Long $00054778
    Long $0005477A
    Long $0005477C
    Long $00054783
    Long $00054792
    Long $000547A3
    Long $000547B3
    Long $000547BB
    Long $000547CA
    Long $000547DB
    Long $000547E7
    Long $000547E8
    Long $000547E9
    Long $000547F9
    Long $00054808
    Long $00054819
    Long $00054828
    Long $00054837
    Long $00054846
    Long $00054855
    Long $0005486D
    Long $00054886
    Long $000548A0
    Long $000548B5
    Long $000548C4
    Long $000548D3
    Long $000548E4
    Long $000548F0
    Long $00054904
    Long $00054906
    Long $0005490F
    Long $00054928
    Long $0005492A
    Long $00054931
    Long $0005494A
    Long $0005494C
    Long $00054953
    Long $0005495C
    Long $00054963
    Long $0005496F
    Long $0005497A
    Long $00054984
    Long $00054987
    Long $0005498E
    Long $0005499F
    Long $000549A1
    Long $000549B7
    Long $000549B9
    Long $000549C5
    Long $000549DE
    Long $000549E0
    Long $000549E6
    Long $00054A03
    Long $00054A05
    Long $00054A0B
    Long $00054A26
    Long $00054A28
    Long $00054A31
    Long $00054A47
    Long $00054A49
    Long $00054A52
    Long $00054A6D
    Long $00054A6F
    Long $00054A70
    Long $00054A83
    Long $00054A8F
    Long $00054AA9
    Long $00054AAB
    Long $00054AB2
    Long $00054AC6
    Long $00054AC8
    Long $00054ACF
    Long $00054AD8
    Long $00054ADF
    Long $00054AE0
    Long $00054AE1
    Long $00054AE2
    Long $00054AE3
    Long $00054AE4
    Long $00054AE5
    Long $00054AE6
    Long $00054AE7
    Long $00054AE8
    Long $00054AE9
    Long $00054B0B
    Long $00054B1B
    Long $00054B27
    Long $00054B28
    Long $00054B29
    Long $00054B3E
    Long $00054B51
    Long $00054B68
    Long $00054B74
    Long $00054B75
    Long $00054B87
    Long $00054B9D
    Long $00054BBB
    Long $00054BDA
    Long $00054BF8
    Long $00054C0F
    Long $00054C10
    Long $00054C21
    Long $00054C2D
    Long $00054C41
    Long $00054C43
    Long $00054C6A
    Long $00054C91
    Long $00054C93
    Long $00054C9F
    Long $00054CA0
    Long $00054CA1
    Long $00054CB4
    Long $00054CB6
    Long $00054CCA
    Long $00054CCC
    Long $00054CD9
    Long $00054CF2
    Long $00054CF4
    Long $00054CFF
    Long $00054D06
    Long $00054D0B
    Long $00054D13
    Long $00054D1A
    Long $00054D1B
    Long $00054D2F
    Long $00054D3B
    Long $00054D5B
    Long $00054D5D
    Long $00054D61
    Long $00054D75
    Long $00054D77
    Long $00054D89
    Long $00054D8D
    Long $00054D91
    Long $00054DA6
    Long $00054DA7
    Long $00054DA8
    Long $00054DA9
    Long $00054DAA
    Long $00054DAB
    Long $00054DAC
    Long $00054DAD
    Long $00054DAE
    Long $00054DAF
    Long $00054DB0
    Long $00054DB1
    Long $00054DB2
    Long $00054DB3
    Long $00054DB4
    Long $00054DB5
    Long $00054DB6
    Long $00054DB7
    Long $00054DB8
    Long $00054DCD
    Long $00054DD2
    Long $00054DE9
    Long $00054DEB
    Long $00054DF0
    Long $00054E05
    Long $00054E07
    Long $00054E08
    Long $00054E09
    Long $00054E20
    Long $00054E25
    Long $00054E3E
    Long $00054E40
    Long $00054E45
    Long $00054E5C
    Long $00054E5E
    Long $00054E5F
    Long $00054E60
    Long $00054E7A
    Long $00054E86
    Long $00054EA2
    Long $00054EA4
    Long $00054EB0
    Long $00054ECB
    Long $00054ECD
    Long $00054ECE
    Long $00054ECF
    Long $00054EDA
    Long $00054EE6
    Long $00054EFA
    Long $00054EFC
    Long $00054EFD
    Long $00054EFE
    Long $00054F0E
    Long $00054F1F
    Long $00054F23
    Long $00054F26
    Long $00054F36
    Long $00054F3A
    Long $00054F3D
    Long $00054F3E
    Long $00054F3F
    Long $00054F40
    Long $00054F41
    Long $00054F42
    Long $00054F43
    Long $00054F44
    Long $00054F45
    Long $00054F5C
    Long $00054F60
    Long $00054F67
    Long $00054F6C
    Long $00054F88
    Long $00054F8D
    Long $00054F93
    Long $00054F9A
    Long $00054FA3
    Long $00054FA5
    Long $00055017
    Long $00055087
    Long $0005510E
    Long $000551A2
    Long $000551F7
    Long $00055232
    Long $000552B3
    Long $0005534C
    Long $000553D4
    Long $0005540E
    Long $0005549B
    Long $000554E0
    Long $00055511
    Long $00055565
    Long $000555AD
    Long $000555AF

.endif
; There are none.
Icons:

    ; Zeros that nothing uses.
    .res 34, 0

; There are none.
PicturePlaces:

    ; Zeros that nothing uses.
    .dbyt 0
    .dbyt 0

; Where the free texts are.
TextPlaces:
    Long WindowInfo - Start
    Long TypeText - Start
    Long PrintText - Start
    Long FormatText - Start
    Long Diskcopy - Start
    Long SpaceText - Start
    Long Document - Start
    Long NoWindow - Start
    Long OpensTrash - Start
    Long ErasesDisk - Start
    Long NoTarget - Start
    Long OnIcon - Start
    Long DiskToTrash - Start
    Long CopiesDisk - Start
    Long FileToDesktop - Start
    Long TrashToWindow - Start
    Long BadFolderName - Start
    Long DiskFull - Start
    Long SameName - Start
    Long TooDeep - Start
    Long ToCartridge - Start
    Long OtherSpace - Start
    Long BadCopy - Start
.if TOS_VERSION < $102
    Long MenuDesk - Start
    Long MenuDesk - Start
    Long MenuDesk - Start
    Long MenuDesk - Start
    Long MenuDesk - Start
    Long MenuDesk - Start
.else

    ; What nothing uses.
    Long $06AC06
.endif

; What the pictures are.
Pictures:
Emblem:
    Picture EmblemPicture - Start, 4, 32, 0, 0, $1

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

    ; What nothing uses.
    .dbyt 0
    .if TOS_VERSION < $102
    Long $00054666
    .dbyt $4445
    .dbyt $534B
    .dbyt $544F
    .dbyt $502E
    .dbyt $5253
    .dbyt $4300
    Long $00010005
    .dbyt $2B64
    Long $00052B64
    Long $00052BCA
    Long $00052BFC
    Long $00052BFC
    Long $00052B46
    Long $00052BFC
    Long $00052B46
    Long $00052B64
    Long $00052B64
    Long $00052B98
    Long $00052B46
    .else
    Long $069C48
    .byte "DESKUSA.RSC", 0
    .dbyt $0001
    Long $0683B6
    Long $0683B6
    Long $06841C
    Long $06844E
    Long $06844E
    Long $068398
    Long $06844E
    Long $068398
    Long $0683B6
    Long $0683B6
    Long $0683EA
    Long $068398
    .endif

; The texts of the dialogs, and those that are free, in the order of <DesktopParts::TextPlaces>.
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
    .byte "  Desktop Info...", 0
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
MenuUnused:
.if TOS_VERSION < $102
    .byte 0
MenuLine4:
    .byte 0
.else
    .byte " ", 0
MenuAccessory:
    .byte " ", 0
.endif
MenuIcons:
    .byte "  Show as Icons", 0
MenuText:
    .byte "  Show as Text", 0
.if TOS_VERSION < $102
MenuLine5:
.else
MenuLine4:
.endif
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
.if TOS_VERSION < $102
MenuLine6:
.else
MenuLine5:
.endif
    .byte "-------------------------", 0
MenuPreferences:
    .byte "  Set Preferences...", 0
MenuSaveDesktop:
    .byte "  Save Desktop", 0
MenuPrintScreen:
    .byte "  Print Screen", 0
.if TOS_VERSION >= $102
MenuLine6:
    .byte "-------------------------", 0
MenuBlitter:
    .byte "  Blitter ", 0
.endif
FileItemInformationLabel:
    .byte "ITEM INFORMATION", 0
.if TOS_VERSION >= $102
FileAttributesLabel:
    .byte "Attributes:", 0
FileReadWrite:
    .byte "Read/Write", 0
FileReadOnly:
    .byte "Read-Only", 0
FileOk:
    .byte "OK", 0
FileCancel:
    .byte "Cancel", 0
DiskInformationLabel:
    .byte "DISK INFORMATION", 0
DiskOk:
    .byte "OK", 0
FolderInformationLabel:
    .byte "FOLDER INFORMATION", 0
FolderInfoOk:
    .byte "OK", 0
AboutGemGraphicsEnvironmentManagerLabel:
    .byte "GEM, Graphics Environment Manager", 0
AboutLine:
    .byte "---------------", 0
AboutTosLabel:
    .byte "TOS", 0
AboutTextLabel:
    .byte " ", 0
AboutTextLabel2:
    .byte " ", 0
AboutAllRightsReservedLabel:
    .byte "All Rights Reserved.", 0
AboutCopyrightC19861987Label:
    .byte "Copyright (c) 1986, 1987", 0
AboutDigitalResearchIncLabel:
    .byte "Digital Research, Inc.", 0
AboutAtariCorporationLabel:
    .byte "Atari Corporation", 0
AboutOk:
    .byte "OK", 0
TrashInformationLabel:
    .byte "TRASH INFORMATION", 0
TrashTheTrashCanIsLabel:
    .byte "The trash can is the ", 0
TrashDestinationToWhichYouLabel:
    .byte "destination to which you drag", 0
TrashTheDisksFoldersDocumentsLabel:
    .byte "the disks, folders, documents", 0
TrashOrApplicationsThatYouLabel:
    .byte "or applications that you want", 0
TrashToDeletePermanentlyLabel:
    .byte "to delete PERMANENTLY.", 0
TrashOk:
    .byte "OK", 0
OpenApplicationLabel:
    .byte "OPEN APPLICATION", 0
OpenOk:
    .byte "OK", 0
OpenCancel:
    .byte "Cancel", 0
OpenParametersLabel:
    .byte "Parameters:", 0
DriveInstallDiskDriveLabel:
    .byte "INSTALL DISK DRIVE", 0
DriveTextLabel:
    .byte " ", 0
DriveText:
    .byte " ", 0
DriveText2:
    .byte " ", 0
DriveInstall:
    .byte "Install", 0
DriveRemove:
    .byte "Remove", 0
DriveCancel:
    .byte "Cancel", 0
ProgramInstallApplicationLabel:
    .byte "INSTALL APPLICATION", 0
ProgramApplicationTypeLabel:
    .byte "Application Type:", 0
ProgramUsesGem:
    .byte "GEM", 0
ProgramTos:
    .byte "TOS", 0
ProgramParameters:
    .byte "TOS-takes parameters", 0
ProgramOk:
    .byte "OK", 0
ProgramCancel:
    .byte "Cancel", 0
ProgramText:
    .byte " ", 0
CopyFoldersItemsLabel:
    .byte "COPY FOLDERS / ITEMS", 0
CopyOk:
    .byte "OK", 0
CopyCancel:
    .byte "Cancel", 0
DeleteFoldersItemsLabel:
    .byte "DELETE FOLDERS / ITEMS", 0
DeleteOk:
    .byte "OK", 0
DeleteCancel:
    .byte "Cancel", 0
ConflictNameConflictDuringCopyLabel:
    .byte "NAME CONFLICT DURING COPY", 0
ConflictCopy:
    .byte "OK", 0
ConflictQuit:
    .byte "Cancel", 0
NewFolderLabel:
    .byte "NEW FOLDER", 0
NewFolderOk:
    .byte "OK", 0
NewFolderCancel:
    .byte "Cancel", 0
PreferenceSetPreferencesLabel:
    .byte "SET PREFERENCES", 0
PreferenceConfirmDeletesLabel:
    .byte "Confirm Deletes:", 0
PreferenceAskToDelete:
    .byte "Yes", 0
PreferenceDeleteUnasked:
    .byte "No", 0
PreferenceConfirmCopiesLabel:
    .byte "Confirm Copies:", 0
PreferenceAskToCopy:
    .byte "Yes", 0
PreferenceCopyUnasked:
    .byte "No", 0
PreferenceTextLabel:
    .byte " ", 0
PreferenceText:
    .byte " ", 0
PreferenceText2:
    .byte " ", 0
PreferenceText3:
    .byte " ", 0
PreferenceText4:
    .byte " ", 0
PreferenceText5:
    .byte " ", 0
PreferenceOk:
    .byte "OK", 0
PreferenceCancel:
    .byte "Cancel", 0
PreferenceSetScreenResolutionLabel:
    .byte "Set Screen Resolution:", 0
PreferenceLow:
    .byte "Low", 0
PreferenceMedium:
    .byte "Medium", 0
PreferenceHigh:
    .byte "High", 0
.endif
FileName:
    .byte "@2345678901", 0
FileNameTemplate:
    .byte "Name:  ________.___", 0
FileNameLetters:
    .byte "F", 0
FileBytes:
    .byte "@2345678", 0
FileBytesTemplate:
    .byte "Size in bytes:  ________", 0
FileBytesLetters:
    .byte "9", 0
FileDate:
    .byte "@54321", 0
FileDateTemplate:
    .byte "Last modified:  __/__/__", 0
FileDateLetters:
    .byte "9", 0
FileTime:
    .byte "@12345", 0
FileTimeTemplate:
    .byte "__:__ __", 0
FileTimeLetters:
    .byte "9999aa", 0
.if TOS_VERSION < $102
FileAttributesLabel:
    .byte "Attributes:", 0
FileReadWrite:
    .byte "Read/Write", 0
FileReadOnly:
    .byte "Read-Only", 0
FileOk:
    .byte "OK", 0
FileCancel:
    .byte "Cancel", 0
DiskInformationLabel:
    .byte "DISK INFORMATION", 0
.endif
DiskDrive:
    .byte "@", 0
DiskDriveTemplate:
    .byte "Drive Identifier:  _:", 0
DiskDriveLetters:
    .byte "A", 0
DiskLabel:
    .byte "@2345678901", 0
DiskLabelTemplate:
    .byte "Disk Label: ________.___", 0
DiskLabelLetters:
    .byte "F", 0
DiskFolders:
    .byte "@1234", 0
DiskFoldersTemplate:
    .byte "Number of Folders:     _____", 0
DiskFoldersLetters:
    .byte "9", 0
DiskFiles:
    .byte "@2345", 0
DiskFilesTemplate:
    .byte "Number of Items:     _____", 0
DiskFilesLetters:
    .byte "9", 0
DiskUsed:
    .byte "@7654321", 0
DiskUsedTemplate:
    .byte "Bytes Used:  ________", 0
DiskUsedLetters:
    .byte "9", 0
DiskFree:
    .byte "@1010101", 0
DiskFreeTemplate:
    .byte "Bytes Available:  ________", 0
DiskFreeLetters:
    .byte "9", 0
.if TOS_VERSION < $102

    ; Zeros that nothing uses.
    .byte $00
FolderInformationLabel:
    .byte "FOLDER INFORMATION", 0
.endif
FolderInfoName:
    .byte "@2345678999", 0
FolderInfoNameTemplate:
    .byte "Folder Name: ________.___", 0
FolderInfoNameLetters:
    .byte "F", 0
FolderInfoDate:
    .byte "@ddddd", 0
FolderInfoDateTemplate:
    .byte "Created: __-__-__  ", 0
FolderInfoDateLetters:
    .byte "9", 0
FolderInfoTime:
    .byte "@hhhhh", 0
FolderInfoTimeTemplate:
    .byte "__:__ __", 0
FolderInfoTimeLetters:
    .byte "9999aa", 0
.if TOS_VERSION < $102

    ; Zeros that nothing uses.
    .res 10, 0
AboutGemGraphicsEnvironmentManagerLabel:
    .byte "GEM, Graphics Environment Manager", 0
AboutLine:
    .byte "---------------", 0
AboutTosLabel:
    .byte "        TOS", 0
AboutLine2:
    .byte 0
AboutLine3:
    .byte 0
AboutAllRightsReservedLabel:
    .byte "All Rights Reserved.", 0
AboutCopyrightC1985Label:
    .byte "Copyright (c) 1985", 0
AboutDigitalResearchIncLabel:
    .byte "Digital Research, Inc.", 0
AboutAtariCorpLabel:
    .byte "ATARI CORP.", 0

    ; Zeros that nothing uses.
    .byte $00
TrashInformationLabel:
    .byte "TRASH INFORMATION", 0
TrashTheTrashCanIsLabel:
    .byte "The trash can is the ", 0
TrashDestinationToWhichYouLabel:
    .byte "destination to which you drag", 0
TrashTheDisksFoldersDocumentsLabel:
    .byte "the disks, folders, documents,", 0
TrashOrApplicationsThatYouLabel:
    .byte "or applications that you want", 0
TrashToDeletePermanentlyLabel:
    .byte "to delete PERMANENTLY.", 0

    ; Zeros that nothing uses.
    .byte $00
OpenApplicationLabel:
    .byte "OPEN APPLICATION", 0
.endif
OpenName:
    .byte "@2345678901", 0
OpenNameTemplate:
    .byte "Name:  ________.___", 0
OpenNameLetters:
    .byte "F", 0
OpenParameters:
    .byte "@1234567890123456789012345678901234567", 0
OpenParametersTemplate:
    .byte "______________________________________", 0
OpenParametersLetters:
    .byte "X", 0
.if TOS_VERSION < $102
OpenParametersLabel:
    .byte "Parameters:", 0

    ; Zeros that nothing uses.
    .dbyt 0
DriveInstallDiskDriveLabel:
    .byte "INSTALL DISK DRIVE", 0
.endif
DriveLetter:
    .byte "@", 0
DriveLetterTemplate:
    .byte "Drive Identifier: _", 0
DriveLetterLetters:
    .byte "a", 0
DriveName:
    .byte "@23456789012", 0
DriveNameTemplate:
    .byte "Icon Label: ____________", 0
DriveNameLetters:
    .byte "X", 0
.if TOS_VERSION < $102
DriveIconTypeLabel:
    .byte "Icon Type:", 0
DriveFloppy:
    .byte "Floppy", 0
DriveHard:
    .byte "Hard", 0
DriveInstall:
    .byte "Install", 0
DriveRemove:
    .byte "Remove", 0

    ; Zeros that nothing uses.
    .byte $00
ProgramInstallApplicationLabel:
    .byte "INSTALL APPLICATION", 0
.endif
ProgramName:
    .byte "@2345679012", 0
ProgramNameTemplate:
    .byte "Application Name:  ________.___", 0
ProgramNameLetters:
    .byte "F", 0
ProgramDocuments:
    .byte "@12", 0
ProgramDocumentsTemplate:
    .byte "Document Type:  ___", 0
ProgramDocumentsLetters:
    .byte "F", 0
.if TOS_VERSION < $102
ProgramApplicationTypeLabel:
    .byte "Application Type:", 0
ProgramUsesGem:
    .byte "GEM", 0
ProgramTos:
    .byte "TOS", 0
ProgramParameters:
    .byte "TOS-takes parameters", 0
ProgramLine:
    .byte 0

    ; Zeros that nothing uses.
    .res 17, 0
CopyFoldersItemsLabel:
    .byte "COPY FOLDERS / ITEMS", 0
.endif
CopyFolders:
    .byte "@234", 0
CopyFoldersTemplate:
    .byte "Folders to Copy:  ____", 0
CopyFoldersLetters:
    .byte "9", 0
CopyFiles:
    .byte "@432", 0
CopyFilesTemplate:
    .byte "Items to Copy:  ____", 0
CopyFilesLetters:
    .byte "9", 0
.if TOS_VERSION < $102

    ; Zeros that nothing uses.
    .dbyt 0
DeleteFoldersItemsLabel:
    .byte "DELETE FOLDERS / ITEMS", 0
.endif
DeleteFoldersToDelete:
    .byte "@980", 0
DeleteFoldersToDeleteTemplate:
    .byte "Folders to Delete:  ____", 0
DeleteFoldersToDeleteLetters:
    .byte "9", 0
DeleteItemsToDelete:
    .byte "@678", 0
DeleteItemsToDeleteTemplate:
    .byte "Items to Delete:  ____", 0
DeleteItemsToDeleteLetters:
    .byte "9", 0
.if TOS_VERSION < $102

    ; Zeros that nothing uses.
    .dbyt 0
ConflictNameConflictDuringCopyLabel:
    .byte "NAME CONFLICT DURING COPY", 0
.endif
ConflictName:
    .byte "@3456354890", 0
ConflictNameTemplate:
    .byte "Current Name:  ________.___", 0
ConflictNameLetters:
    .byte "F", 0
ConflictNewName:
    .byte "@5436354890", 0
ConflictNewNameTemplate:
    .byte "Copy's Name:  ________.___", 0
ConflictNewNameLetters:
    .byte "F", 0
.if TOS_VERSION < $102

    ; Zeros that nothing uses.
    .dbyt 0
NewFolderLabel:
    .byte "NEW FOLDER", 0
.endif
NewFolderName:
    .byte "@1726354890", 0
NewFolderNameTemplate:
    .byte "Name:  ________.___", 0
NewFolderNameLetters:
    .byte "F", 0
.if TOS_VERSION < $102

    ; Zeros that nothing uses.
    .dbyt 0
PreferenceSetPreferencesLabel:
    .byte "SET PREFERENCES", 0
PreferenceConfirmDeletesLabel:
    .byte "Confirm Deletes:", 0
PreferenceAskToDelete:
    .byte "Yes", 0
PreferenceDeleteUnasked:
    .byte "No", 0
PreferenceConfirmCopiesLabel:
    .byte "Confirm Copies:", 0
PreferenceAskToCopy:
    .byte "Yes", 0
PreferenceCopyUnasked:
    .byte "No", 0
PreferenceLine:
    .byte 0
PreferenceLine2:
    .byte 0
PreferenceLine3:
    .byte 0
PreferenceLine4:
    .byte 0
PreferenceLine5:
    .byte 0
PreferenceLine6:
    .byte 0

    ; Zeros that nothing uses.
    .dbyt 0
PreferenceSetScreenResolutionLabel:
    .byte "Set Screen Resolution:", 0
PreferenceLow:
    .byte "Low", 0
PreferenceMedium:
    .byte "Medium", 0
PreferenceHigh:
    .byte "High", 0
.endif
WindowInfo:
    .byte " %L bytes used in %W items.", 0
TypeText:
    .byte "TYPE", 0
PrintText:
    .byte "PRINT", 0
FormatText:
    .byte "FORMAT", 0
Diskcopy:
    .byte "DISKCOPY", 0
SpaceText:
    .byte " ", 0
Document:
    .byte "[1][You can only print or display|this document. Please click|on appropriate button to|do so.]"
    .byte "[Show|Print|Cancel]", 0
NoWindow:
    .byte "[1][The GEM Desktop has no more|windows. Before you open a|disk, close a window that|"
    .byte "you're not using.][  OK  ]", 0
OpensTrash:
    .byte "[1][You cannot open the trash|can icon into a window. To|delete a folder, document,|"
    .byte "or application, drag it to|the trash can.][  OK  ]", 0
ErasesDisk:
    .byte "[3][Formatting will ERASE all|the information on the disk|in drive %S:. Click on OK|"
    .byte "only if you don't mind|losing this information.][  OK  |Cancel]", 0
NoTarget:
    .byte "[1][You can only copy to a|disk or folder, or to an|open space in a window.][  OK  ]", 0
OnIcon:
    .byte "[1][You cannot place this|icon over another icon.][  OK  ]", 0
DiskToTrash:
    .byte "[1][You cannot drag a disk to the|trash can. To erase a disk,|select the icon, and choose|"
    .byte "Format... from the File Menu.][  OK  ]", 0
CopiesDisk:
    .byte "[3][Copying disk %S: to disk %S:|will ERASE all the|information on disk %S:. Click|"
    .byte "on OK only if you don't mind|losing this information.][  OK  |Cancel]", 0
FileToDesktop:
    .byte "[1][You cannot drag folders,|files or applications onto|the Desktop. But you can|"
    .byte "copy them to disks or drag|them to the trash.][  OK  ]", 0
TrashToWindow:
    .byte "[1][You cannot drag Desktop|icons into a window.][  OK  ]", 0
BadFolderName:
    .byte "[2][You can not create a folder|with that name. Please retry|and supply a new name, or|"
    .byte "you can cancel the New Folder|request.][Cancel|Retry]", 0
DiskFull:
    .byte "[1][This disk does not have|enough room for this|operation.][  OK  ]", 0
SameName:
    .byte "[2][A file with that name|already exists.][ OK ]", 0
TooDeep:
    .byte "[3][You cannot create or|access a folder this far|down the directory path.][Cancel]", 0
ToCartridge:
    .byte "[1][You cannot copy files or|folders to or from the|cartridge.][  OK  ]", 0
OtherSpace:
    .byte " ", 0
BadCopy:
    .byte "[1][Invalid copy operation.][  OK  ]", 0
End:
.endscope

    .if TOS_VERSION < $102
    .res 2, 0 ; what was behind it in memory, which nothing uses
    .else
    .res 4, 0 ; what was behind it in memory, which nothing uses
    .endif

;; The five icons by their <IconNumber>, and an entry with -1 behind them: <IconDetails> with the numbers of the
;; pictures from <IconPictureData> on in place of their addresses. <LoadIconPictures> reads them.
IconPictures:
    Long 0 ; the mask: <IconNumber::DRIVE>
    Long 1 ; the picture
    Long $FFFFFFFF ; no text
    .dbyt $1000, 5, 14 ; the colors, and the place of a letter
    .dbyt 23, 0, 32, 32 ; <IconDetails::AREA>
    .dbyt 0, 32, 72, 10 ; <IconDetails::LABEL_AREA>
    Long 2 ; the mask: <IconNumber::FOLDER>
    Long 3 ; the picture
    Long $FFFFFFFF ; no text
    .dbyt $1000, 0, 0 ; the colors, and the place of a letter
    .dbyt 23, 0, 32, 32 ; <IconDetails::AREA>
    .dbyt 0, 32, 72, 10 ; <IconDetails::LABEL_AREA>
    Long 4 ; the mask: <IconNumber::TRASH>
    Long 5 ; the picture
    Long $FFFFFFFF ; no text
    .dbyt $1000, 0, 0 ; the colors, and the place of a letter
    .dbyt 23, 0, 32, 32 ; <IconDetails::AREA>
    .dbyt 0, 32, 72, 10 ; <IconDetails::LABEL_AREA>
    Long 6 ; the mask: <IconNumber::PROGRAM>
    Long 7 ; the picture
    Long $FFFFFFFF ; no text
    .dbyt $1000, 0, 0 ; the colors, and the place of a letter
    .dbyt 23, 0, 32, 32 ; <IconDetails::AREA>
    .dbyt 0, 32, 72, 10 ; <IconDetails::LABEL_AREA>
    Long 8 ; the mask: <IconNumber::FILE>
    Long 9 ; the picture
    Long $FFFFFFFF ; no text
    .dbyt $1000, 0, 0 ; the colors, and the place of a letter
    .dbyt 23, 0, 32, 32 ; <IconDetails::AREA>
    .dbyt 0, 32, 72, 10 ; <IconDetails::LABEL_AREA>
    Long $FFFFFFFF ; the mask
    Long $FFFFFFFF ; the picture
    Long $FFFFFFFF ; no text
    .dbyt $1000, 0, 0 ; the colors, and the place of a letter
    .dbyt 0, 0, 0, 0 ; <IconDetails::AREA>
    .dbyt 0, 0, 0, 0 ; <IconDetails::LABEL_AREA>

;; Their masks and pictures, of 32 lines with 32 dots.
IconPictureData:
    ; 0: the mask of <IconNumber::DRIVE>.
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
    ; 1: the picture of <IconNumber::DRIVE>.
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
    ; 2: the mask of <IconNumber::FOLDER>.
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
    ; 3: the picture of <IconNumber::FOLDER>.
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
    ; 4: the mask of <IconNumber::TRASH>.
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
    ; 5: the picture of <IconNumber::TRASH>.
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
    ; 6: the mask of <IconNumber::PROGRAM>.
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
    ; 7: the picture of <IconNumber::PROGRAM>.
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
    ; 8: the mask of <IconNumber::FILE>.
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
    ; 9: the picture of <IconNumber::FILE>.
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

    .if TOS_VERSION < $102
    .res 54, 0 ; what was behind it in memory, which nothing uses
    .else
    .res 4, 0 ; what was behind it in memory, which nothing uses
    .endif

;; The settings that the Desktop starts with when there is no file DESKTOP.INF, in the same form. <ReadDesktopFile>
;; tells what the lines mean.
SettingsText:
    .byte "#a000000", RETURN, LINE_FEED
    .byte "#b000000", RETURN, LINE_FEED
    .byte "#c7770007000600070055200505552220770557075055507703111103", RETURN, LINE_FEED
    .byte "#d                                             ", RETURN, LINE_FEED
    .if TOS_VERSION < $102
    .byte "#E 1B 00 ", RETURN, LINE_FEED
    .else
    .byte "#E 1B 10 ", RETURN, LINE_FEED
    .endif
    .byte "#W 00 00 04 03 43 10 09 @", RETURN, LINE_FEED
    .byte "#W 00 00 0D 08 2A 0B 00 @", RETURN, LINE_FEED
    .byte "#W 00 00 0E 09 2A 0B 00 @", RETURN, LINE_FEED
    .byte "#W 00 00 0F 0A 2A 0B 00 @", RETURN, LINE_FEED
    .byte "#M 00 00 00 FF A FLOPPY DISK@ @ ", RETURN, LINE_FEED
    .byte "#M 00 01 00 FF B FLOPPY DISK@ @ ", RETURN, LINE_FEED
    .byte "#M 00 02 00 FF C HARD DISK@ @ ", RETURN, LINE_FEED
    .byte "#C 01 06 00 FF c CARTRIDGE@ @ ", RETURN, LINE_FEED
    .byte "#T 00 06 02 FF   TRASH@ @ ", RETURN, LINE_FEED
    .byte "#F FF 04   @ *.*@", RETURN, LINE_FEED
    .byte "#D FF 01   @ *.*@", RETURN, LINE_FEED
    .byte "#G 03 FF   *.APP@ @", RETURN, LINE_FEED
    .byte "#G 03 FF   *.PRG@ @", RETURN, LINE_FEED
    .byte "#F 03 04   *.TOS@ @", RETURN, LINE_FEED
    .if TOS_VERSION < $102
    .byte "#P 03 04   *.TTP@ @", $1A, 0, 0 ; <ReadDesktopFile> stops at the first 0
    .else
    .byte "#P 03 04   *.TTP@ @", RETURN, LINE_FEED
    .res 5, 0 ; <ReadDesktopFile> stops at the first
    .endif

;; The resource of the program that formats and copies disks.
DiskResourceData:
.scope DiskParts
Start:
    .dbyt 0 ; <ResourceHeader::VERSION>
    .dbyt Objects - Start
    .dbyt EditedTexts - Start
    .dbyt 0 ; no <ResourceHeader::ICONS>
    .dbyt 0 ; no <ResourceHeader::PICTURES>
    .dbyt 0 ; no <ResourceHeader::TEXT_PLACES>
    .dbyt Characters - Start
    .dbyt 0 ; no <ResourceHeader::PICTURE_DATA>
    .dbyt 0 ; no <ResourceHeader::PICTURE_PLACES>
    .dbyt Trees - Start
    .dbyt 26 ; <ResourceHeader::OBJECT_COUNT>
    .dbyt 1 ; <ResourceHeader::TREE_COUNT>
    .dbyt 4 ; <ResourceHeader::TEXT_COUNT>
    .dbyt 0 ; <ResourceHeader::ICON_COUNT>
    .dbyt 0 ; <ResourceHeader::PICTURE_COUNT>
    .dbyt 0 ; <ResourceHeader::TEXT_PLACE_COUNT>
    .dbyt 0 ; <ResourceHeader::PICTURE_PLACE_COUNT>
    .dbyt End - Start

; Where the dialogs are.
Trees:
    Long FormatTree - Start

; The dialogs.
Objects:
;; The dialog that formats a disk.
FormatTree:
    .if TOS_VERSION < $102
    Object -1, 1, 10, BOX, 0, ObjectState::OUTLINED, 2 << 16 | $1100, 0, 0, 40, 12 ; 0
    .else
    Object -1, 1, 10, BOX, 0, ObjectState::OUTLINED, 2 << 16 | $1100, 0, 0, 38, 12 ; 0
    .endif
    Object 2, -1, -1, LABEL, 0, 0, FormatTitle - Start, 3, 1, 11, 1 ; 1
    .if TOS_VERSION < $102
    Object 3, -1, -1, BOXED_FORM_TEXT, 0, 0, FormatDriveField - Start, 7, 4, 12, 1 ; 2: <FormatDialog::DRIVE>
    Object 4, -1, -1, BOXED_FORM_TEXT, TYPED_IN, 0, FormatLabelField - Start, 7, 6, 25, 1 ; 3: <FormatDialog::LABEL>
    Object 5, -1, -1, LABEL, 0, 0, FormatSidesLabel - Start, 7, 8, 12, 1 ; 4
    Object 9, 7, 8, FRAME, 0, 0, 0, 6, 10, 33, 1 ; 5: <FormatDialog::CHOICES>
    .else
    Object 3, -1, -1, BOXED_FORM_TEXT, 0, 0, FormatDriveField - Start, 3, 4, 12, 1 ; 2: <FormatDialog::DRIVE>
    Object 4, -1, -1, BOXED_FORM_TEXT, TYPED_IN, 0, FormatLabelField - Start, 3, 6, 25, 1 ; 3: <FormatDialog::LABEL>
    Object 5, -1, -1, LABEL, 0, 0, FormatSidesLabel - Start, 3, 8, 12, 1 ; 4
    Object 9, 7, 8, FRAME, 0, 0, 0, 3, 10, 33, 1 ; 5: <FormatDialog::CHOICES>
    .endif
    Object 7, -1, -1, BUTTON, CHOICE, 0, FormatSingleSided - Start, 3, 0, 8, 1 ; 6
    ; 7: <FormatDialog::SINGLE>
    Object 8, -1, -1, BUTTON, CHOICE, ObjectState::SELECTED, FormatSingleSided - Start, 3, 0, 13, 1
    Object 5, -1, -1, BUTTON, CHOICE, 0, FormatDouble - Start, 18, 0, 13, 1 ; 8: <FormatDialog::DOUBLE>
    .if TOS_VERSION < $102
    Object 10, -1, -1, BUTTON, EXIT_BUTTON, 0, FormatExit - Start, 30, 2, 8, 1 ; 9: <FormatDialog::EXIT>
    Object 0, -1, -1, BUTTON, EXIT_BUTTON | LAST_ONE, 0, FormatFormat - Start, 30, 4, 8, 1 ; 10: <FormatDialog::FORMAT>
    .else
    Object 10, -1, -1, BUTTON, EXIT_BUTTON, 0, FormatExit - Start, 28, 2, 8, 1 ; 9: <FormatDialog::EXIT>
    Object 0, -1, -1, BUTTON, EXIT_BUTTON | LAST_ONE, 0, FormatFormat - Start, 28, 4, 8, 1 ; 10: <FormatDialog::FORMAT>
    .endif

;; The dialog that copies a disk.
CopyTree:
    .if TOS_VERSION < $102
    Object -1, 1, 5, BOX, 0, ObjectState::OUTLINED, 2 << 16 | $1100, 0, 0, 40, 12 ; 0
    Object 2, -1, -1, LABEL, 0, 0, CopyDiskcopyLabel - Start, 3, 1, 9, 1 ; 1
    Object 3, -1, -1, BOXED_FORM_TEXT, 0, 0, CopySourceDriveField - Start, 6, 5, 16, 1 ; 2
    Object 4, -1, -1, BOXED_FORM_TEXT, 0, 0, CopyDestinationDriveField - Start, 6, 7, 21, 1 ; 3
    Object 5, -1, -1, BUTTON, DEFAULT_BUTTON, 0, FormatExit - Start, 30, 2, 8, 1 ; 4
    Object 0, -1, -1, BUTTON, EXIT_BUTTON | LAST_ONE, 0, CopyCopy - Start, 30, 4, 8, 1 ; 5
    .else
    Object -1, 1, 5, BOX, 0, ObjectState::OUTLINED, 2 << 16 | $1100, 0, 0, 38, 12 ; 0
    Object 2, -1, -1, LABEL, 0, 0, CopyDiskcopyLabel - Start, 2, 1, 9, 1 ; 1
    Object 3, -1, -1, BOXED_FORM_TEXT, 0, 0, CopySourceDriveField - Start, 2, 6, 16, 1 ; 2
    Object 4, -1, -1, BOXED_FORM_TEXT, 0, 0, CopyDestinationDriveField - Start, 2, 8, 21, 1 ; 3
    Object 5, -1, -1, BUTTON, DEFAULT_BUTTON, 0, FormatExit - Start, 28, 2, 8, 1 ; 4
    Object 0, -1, -1, BUTTON, EXIT_BUTTON | LAST_ONE, 0, CopyCopy - Start, 28, 4, 8, 1 ; 5
    .endif

;; What is shown while it works.
WorkingTree:
    .if TOS_VERSION < $102
    Object -1, 1, 3, BOX, 0, ObjectState::OUTLINED, 2 << 16 | $1100, 0, 0, 40, 12 ; 0
    .else
    Object -1, 1, 3, BOX, 0, ObjectState::OUTLINED, 2 << 16 | $1100, 0, 0, 38, 12 ; 0
    .endif
    Object 2, -1, -1, LABEL, 0, 0, WorkingLabel - Start, 3, 1, 9, 1 ; 1
    Object 3, -1, -1, LABEL, 0, 0, WorkingLabel - Start, 3, 4, 9, 1 ; 2
    Object 0, -1, -1, BOX, 0, 0, 1 << 16 | $1100, 2, 10, 36, 1 ; 3
    Object -1, -1, -1, BOX, 0, 0, 1 << 16 | $11A1, 2, 10, 0, 1 ; 4
    Object 6, -1, -1, BOX, 0, 0, 1 << 16 | $1100, 2, 7, 36, 1 ; 5
    Object 7, -1, -1, LABEL, 0, 0, WorkingDestinationDriveLabel - Start, 3, 9, 9, 1 ; 6
    Object 0, -1, -1, LABEL, 0, 0, WorkingSourceDriveLabel - Start, 3, 6, 9, 1 ; 7
    Object -1, -1, -1, BOX, 0, 0, 1 << 16 | $11A1, 2, 10, 0, 1 ; 8

; The texts with fonts and colors.
EditedTexts:
FormatDriveField:
    Edited FormatDrive, FormatDriveTemplate, FormatDriveLetters, 3, 0, 0, $1100, 0
FormatLabelField:
    Edited FormatDiskName, FormatLabelTemplate, FormatLabelLetters, 3, 0, 0, $1100, 0
CopySourceDriveField:
    Edited CopySourceDrive, CopySourceDriveTemplate, CopySourceDriveLetters, 3, 0, 0, $1100, 0
CopyDestinationDriveField:
    Edited CopyDestinationDrive, CopyDestinationDriveTemplate, CopyDestinationDriveLetters, 3, 0, 0, $1100, 0

; The texts of the dialog.
Characters:
FormatTitle:
    .byte "FORMAT", 0
FormatExit:
    .byte " EXIT ", 0
FormatFormat:
    .byte "FORMAT", 0
FormatDrive:
    .byte "@1", 0
FormatDriveTemplate:
    .byte "DRIVE ID: __", 0
FormatDriveLetters:
    .byte "A", 0
FormatDiskName:
    .byte 0
    .res 11, 0 ; the rest of its room
FormatLabelTemplate:
    .byte "DISK LABEL: ________.___", 0
FormatLabelLetters:
    .byte "F", 0
FormatSidesLabel:
    .byte "FORMAT:", 0
FormatSingleSided:
    .byte "Single Sided", 0
FormatDouble:
    .byte "Double Sided", 0
CopyDiskcopyLabel:
    .byte "DISKCOPY", 0
CopySourceDrive:
    .byte "@1", 0
CopySourceDriveTemplate:
    .byte "SOURCE DRIVE: __", 0
CopySourceDriveLetters:
    .byte "A", 0
CopyDestinationDrive:
    .byte "@1", 0
CopyDestinationDriveTemplate:
    .byte "DESTINATION DRIVE: __", 0
CopyDestinationDriveLetters:
    .byte "A", 0
WorkingLabel:
    .byte "WORKING ...", 0
WorkingDestinationDriveLabel:
    .byte "DESTINATION DRIVE", 0
WorkingSourceDriveLabel:
    .byte "SOURCE DRIVE", 0
CopyCopy:
    .byte "COPY", 0
End:
.endscope

    .if TOS_VERSION < $102
    ; What was behind it in memory, which nothing uses.
    .dbyt 0, $5359, $535F, $4647, 0, $C000, $0001, $1100, 0, 0, $0005, $0017, 0, $1F94, 0, $1FA0, 0
    .else
    .res 6, 0 ; what was behind it in memory, which nothing uses
    .endif

;; The end of the resources.
ResourcesEnd:

.if TOS_VERSION < $102

    ; What was behind it in memory, which nothing uses.
    .dbyt $1FBC, 3, 0, 0, $1100, 0

.endif
