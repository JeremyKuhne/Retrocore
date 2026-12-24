; retrocore: style=strict
;; TOS: MACROS FOR THE RESOURCES
;;
;; The records of a resource, for the files with dialogs: Tos.AesDialogTrees.asm, Tos.DesktopDialogTrees.asm and
;; Tos.EarlyDialogTrees.asm. Tos.asm describes the system as a whole.

;; <ObjectFlag> of a button that ends the dialog.
EXIT_BUTTON = ObjectFlag::SELECTABLE | ObjectFlag::ENDS_DIALOG

;; <ObjectFlag> of the button that ends the dialog and that the key Return stands for.
DEFAULT_BUTTON = EXIT_BUTTON | ObjectFlag::IS_DEFAULT

;; <ObjectFlag> of a button of which only one in its box is selected.
CHOICE = ObjectFlag::SELECTABLE | ObjectFlag::ONE_OF_GROUP

;; <ObjectFlag> of a <CHOICE> that ends the dialog, for the program to do something and go on with it.
EXIT_CHOICE = CHOICE | ObjectFlag::ENDS_DIALOG

;; <ObjectFlag> of text that can be typed in.
TYPED_IN = ObjectFlag::EDITABLE

;; <ObjectFlag> of the last object of a dialog.
LAST_ONE = ObjectFlag::IS_LAST

;; <ObjectFlag> of what tells the program at once that the mouse's button is down on it.
PRESSED_BUTTON = ObjectFlag::ENDS_ON_PRESS

;; In <ScreenObject::DETAILS>, a border of one dot around the outside of a box.
OUTLINE = $FF0000

;; A <ScreenObject>. Places and sizes are characters, with more dots as `dots << 8`.
;; Parameters:
;;   next = the next object
;;   first = the first object in it, or -1
;;   last = the last object in it, or -1
;;   kind = a member of <ObjectKind>
;;   flags = <ScreenObject::FLAGS>
;;   state = <ScreenObject::STATE>
;;   details = <ScreenObject::DETAILS>: a character `<< 24`, a border `<< 16` and the colors, or a distance
;;   x = <ScreenObject::X>
;;   y = <ScreenObject::Y>
;;   width = <ScreenObject::WIDTH>
;;   height = <ScreenObject::HEIGHT>
.macro Object next, first, last, kind, flags, state, details, x, y, width, height
    .dbyt next & $FFFF, first & $FFFF, last & $FFFF
    .dbyt ObjectKind::kind, flags, state
    Long details
    .dbyt x, y, width, height
.endmacro

;; An <EditedText>, whose text, template and letters follow one another.
;; Parameters:
;;   text = the text's label
;;   template = the template's label
;;   letters = the label of the letters that are allowed
;;   font = <EditedText::FONT>
;;   unused = the word behind it, which TOS 1.04 doesn't use
;;   align = <EditedText::ALIGN>
;;   color = <EditedText::COLOR>
;;   border = <EditedText::BORDER>
.macro Edited text, template, letters, font, unused, align, color, border
    Long text - Start
    Long template - Start
    Long letters - Start
    .dbyt font, unused, align, color, 0, border
    .dbyt template - text, letters - template
.endmacro

;; A <PictureDetails>.
;; Parameters:
;;   data = the distance of its words from the resource's start
;;   bytes = the bytes of a line
;;   lines = its lines
;;   x = <PictureDetails::X>
;;   y = <PictureDetails::Y>
;;   color = <PictureDetails::COLOR>
.macro Picture data, bytes, lines, x, y, color
    Long data
    .dbyt bytes, lines, x, y, color
.endmacro

.if TOS_VERSION < $104
;; An <EditedText> whose words for the lengths aren't those of its texts.
;; Parameters:
;;   text = the text's label
;;   template = the template's label
;;   letters = the label of the letters that are allowed
;;   font = <EditedText::FONT>
;;   unused = the word behind it, which nothing uses
;;   align = <EditedText::ALIGN>
;;   color = <EditedText::COLOR>
;;   border = <EditedText::BORDER>
;;   textBytes = <EditedText::TEXT_BYTES>
;;   templateBytes = <EditedText::TEMPLATE_BYTES>
.macro EditedLengths text, template, letters, font, unused, align, color, border, textBytes, templateBytes
    Long text - Start
    Long template - Start
    Long letters - Start
    .dbyt font, unused, align, color, 0, border, textBytes, templateBytes
.endmacro
.endif
