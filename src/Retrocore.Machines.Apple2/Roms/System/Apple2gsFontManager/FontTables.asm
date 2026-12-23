; retrocore: style=strict
;; The Font Manager's table of functions, what its work area starts with, and the resources and strings of its dialog.

;; The functions of the tool set, for the Tool Locator: the count and the address before each.
FontFunctions:
    .dword (WorkAreaTemplate - FontFunctions) / 4
    .dword FIRMWARE_BANK + FMBootInit - 1
    .dword FIRMWARE_BANK + FMStartUp - 1
    .dword FIRMWARE_BANK + FMShutDown - 1
    .dword FIRMWARE_BANK + FMVersion - 1
    .dword FIRMWARE_BANK + FMReset - 1
    .dword FIRMWARE_BANK + FMStatus - 1
    .dword FIRMWARE_BANK + EndPlain - 1
    .dword FIRMWARE_BANK + EndPlain - 1
    .dword FIRMWARE_BANK + CountFamilies - 1
    .dword FIRMWARE_BANK + FindFamily - 1
    .dword FIRMWARE_BANK + GetFamInfo - 1
    .dword FIRMWARE_BANK + GetFamNum - 1
    .dword FIRMWARE_BANK + AddFamily - 1
    .dword FIRMWARE_BANK + InstallFont - 1
    .dword FIRMWARE_BANK + SetPurgeStat - 1
    .dword FIRMWARE_BANK + CountFonts - 1
    .dword FIRMWARE_BANK + FindFontStats - 1
    .dword FIRMWARE_BANK + LoadFont - 1
    .dword FIRMWARE_BANK + LoadSysFont - 1
    .dword FIRMWARE_BANK + AddFontVar - 1
    .dword FIRMWARE_BANK + FixFontMenu - 1
    .dword FIRMWARE_BANK + ChooseFont - 1
    .dword FIRMWARE_BANK + ItemID2FamNum - 1
    .dword FIRMWARE_BANK + FMSetSysFont - 1
    .dword FIRMWARE_BANK + FMGetSysFID - 1
    .dword FIRMWARE_BANK + FMGetCurFID - 1
    .dword FIRMWARE_BANK + FamNum2ItemID - 1
    .dword FIRMWARE_BANK + InstallWithStats - 1

;; What the work area starts with: first the parameters to read an entry of the fonts' folder.
WorkAreaTemplate:
    .word 0, 0, 1, 1
    .dword FIRMWARE_BANK + EntryNameRoom
    .res 36

;; The room for a file's name: its bytes, the name's length and the name.
EntryNameRoom:
    .word 20
    .res 18

;; The path of a font's file. The length and the file's name come later.
FontPath:
    .byte 0, "*/System/Fonts/"
    .byte "               "

;; The name of the file with the lists.
ListsFileName:
    .byte 10, "font.lists"

;; The menu's item for a family. The bytes after the "\H" are the item's number, and the name comes later.
FamilyItem:
    .byte "   \H"
    .res 11

;; The alert for a size that isn't valid. The rectangle comes later.
SizeAlert:
    .word 0, 0, 0, 0, 1
    .byte $81, $81, $81, $81
    .dword FIRMWARE_BANK + AlertButton, FIRMWARE_BANK + AlertMessage, 0

;; The button of the alert.
AlertButton:
    .word 1, 30, 175, 43, 240, 10
    .dword FIRMWARE_BANK + OkText
    .word 0, 0
    .dword 0

;; The text of the alert.
AlertMessage:
    .word 2, 5, 70, 25, 220, $800F
    .dword FIRMWARE_BANK + SizeMessage
    .word 0, 0
    .dword 0

;; The list record of the families: the rectangle, the count, the members to show, the type, the first member, the
;; control's handle, the routine to draw a member, the height of a member, its record's bytes, the pointer to the
;; members, and two values that aren't used: the first is the place of <FamilyClicked>.
FamilyList:
    .word 0, 0, 0, 0, 0, 6, 2, 1
    .dword 0, 0
    .word 10, MEMBER_BYTES
    .dword 0, FIRMWARE_BANK + FamilyClicked, 0

;; The list record of the sizes, like <FamilyList>.
SizeList:
    .word 0, 0, 0, 0, 0, 6, 2, 1
    .dword 0, FIRMWARE_BANK + SizeMemberText
    .word 10, SIZE_MEMBER_BYTES
    .dword FIRMWARE_BANK + SizeMembers, FIRMWARE_BANK + SizeClicked, 0

;; The numbers of the resources with the dialog's window, for lines of 320 and of 640 pixels. 8 bytes are between the
;; two.
DialogWindows:
    .dword $0FFF1B01, 0, $0FFF1B02, 0

;; The room for the members with the sizes.
SizeMembers:
    .res MOST_SIZES * SIZE_MEMBER_BYTES

;; The room for a size as text. The work area ends here.
SizeText:
    .res 4

;; Two rectangles that nothing uses.
FormerRectangles:
    .word 99, 205, 112, 241
    .word 99, 205, 112, 241

;; The rectangles of the alert, for lines of 320 and of 640 pixels.
AlertRectangles:
    .word 35, 35, 85, 285
    .word 35, 195, 85, 445

;; The pointers to the names of the check boxes. Nothing uses them: the resources have names.
StyleNames:
    .dword FIRMWARE_BANK + PlainText, FIRMWARE_BANK + BoldText, FIRMWARE_BANK + ItalicText
    .dword FIRMWARE_BANK + UnderlineText, FIRMWARE_BANK + OutlineText, FIRMWARE_BANK + ShadowText

;; The name of the alert's button.
OkText:
    .byte 2, "OK"

;; The name of the button that cancels. Nothing uses it.
CancelText:
    .byte 6, "Cancel"

;; The name of the check box for no style.
PlainText:
    .byte 5, "Plain"

;; The name of the check box for bold.
BoldText:
    .byte 4, "Bold"

;; The name of the check box for italic.
ItalicText:
    .byte 6, "Italic"

;; The name of the check box for underlined text.
UnderlineText:
    .byte 9, "Underline"

;; The name of the check box for outlined text.
OutlineText:
    .byte 7, "Outline"

;; The name of the check box for text with a shadow.
ShadowText:
    .byte 6, "Shadow"

;; The message for a size that isn't valid.
SizeMessage:
    .byte 41, "Font size must be a", 13, "number from 1 to 255."
