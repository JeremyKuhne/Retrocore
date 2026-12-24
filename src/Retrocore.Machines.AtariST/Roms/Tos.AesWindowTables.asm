; retrocore: style=strict
;; TOS: THE DATA OF THE RESOURCES AND WINDOWS
;;
;; The addresses for the parts of a resource and for the fields of a window, and what a window's borders are made of.
;; Tos.asm describes the system as a whole.

;; The parts of <GetResourceAddress> for the kinds of resources.
ResourceRoutines:
    Long GetResourceAddress::Tree ; 0
    Long GetResourceAddress::Object ; 1
    Long GetResourceAddress::Text ; 2
    Long GetResourceAddress::Icon ; 3
    Long GetResourceAddress::Picture ; 4
    Long GetResourceAddress::FreeText ; 5
    Long GetResourceAddress::FreePicture ; 6
    Long GetResourceAddress::ObjectDetails ; 7
    Long GetResourceAddress::Text ; 8
    Long GetResourceAddress::TemplateOrAllowed ; 9
    Long GetResourceAddress::TemplateOrAllowed ; 10
    Long GetResourceAddress::Icon ; 11
    Long GetResourceAddress::PictureOrLabel ; 12
    Long GetResourceAddress::PictureOrLabel ; 13
    Long GetResourceAddress::Picture ; 14
    Long GetResourceAddress::TextPlace ; 15
    Long GetResourceAddress::PicturePlace ; 16

.if TOS_VERSION < $102

;; What `RunBuiltInProgram` shows before the name of a file that it prints.
PrintingText:
    .byte "PRINTING  ", 0, 0

.endif

.if TOS_VERSION >= $104
;; The name of the variable with the folders to search.
PathVariable:
    .byte "PATH=", 0

;; An empty text.
NoProgram:
    .byte 0

;; An empty text.
NoCommandLine:
    .byte 0

;; The name of the process while no program runs.
NoProcessName:
    .byte ".", 0
.endif

;; The kinds of the objects in <BorderObjects>: words.
BorderKinds:
    .dbyt ObjectKind::FRAME, ObjectKind::BOX, ObjectKind::BOXED_LETTER, ObjectKind::BOXED_TEXT
    .dbyt ObjectKind::BOXED_LETTER, ObjectKind::BOXED_TEXT, ObjectKind::FRAME, ObjectKind::FRAME
    .dbyt ObjectKind::BOXED_LETTER, ObjectKind::BOX, ObjectKind::BOXED_LETTER, ObjectKind::BOXED_LETTER
    .dbyt ObjectKind::BOX, ObjectKind::BOX, ObjectKind::BOX, ObjectKind::BOXED_LETTER
    .dbyt ObjectKind::BOXED_LETTER, ObjectKind::BOX, ObjectKind::BOX

;; Their details: longs.
BorderDetails:
    Long 1 << 16 | $1101 ; <WindowObject::WHOLE>
    Long 1 << 16 | $1101 ; <WindowObject::TITLE_LINE>
    Long 5 << 24 | 1 << 16 | $1101 ; <WindowObject::CLOSE_BOX>
    Long 0 ; <WindowObject::TITLE>
    Long 7 << 24 | 1 << 16 | $1101 ; <WindowObject::FULL_BOX>
    Long 0 ; <WindowObject::INFO>
    Long $1101 ; <WindowObject::INSIDE>
    Long $1101 ; <WindowObject::WORK_AREA>
    Long 6 << 24 | 1 << 16 | $1101 ; <WindowObject::SIZE_BOX>
    Long 1 << 16 | $1101 ; <WindowObject::BAR_Y>
    Long 1 << 24 | 1 << 16 | $1101 ; <WindowObject::UP_ARROW>
    Long 2 << 24 | 1 << 16 | $1101 ; <WindowObject::DOWN_ARROW>
    Long 1 << 16 | $1111 ; <WindowObject::TRACK_Y>
    Long 1 << 16 | $1101 ; <WindowObject::SLIDER_Y>
    Long 1 << 16 | $1101 ; <WindowObject::BAR_X>
    Long 4 << 24 | 1 << 16 | $1101 ; <WindowObject::LEFT_ARROW>
    Long 3 << 24 | 1 << 16 | $1101 ; <WindowObject::RIGHT_ARROW>
    Long 1 << 16 | $1111 ; <WindowObject::TRACK_X>
    Long 1 << 16 | $1101 ; <WindowObject::SLIDER_X>

.if TOS_VERSION >= $200
;; Two rows of twelve words that nothing uses, and whose meaning isn't known.
UnusedNumbers:
    .dbyt $2304, $3405, $4506, $56A7, $6708, $7809, $890A, $9A0B, $AB0C, $BC0D, $CD0E, $DE0F
    .dbyt $2314, $3405, $4506, $5607, $6708, $7819, $890A, $9A0B, $AB0C, $BC0D, $CD0E, $DE0F
.endif

;; The start of <TitleText> and <InfoText>.
BorderText:
    Long 0 ; <EditedText::TEXT>
    Long 0 ; <EditedText::TEMPLATE>
    Long 0 ; <EditedText::ALLOWED>
    .dbyt 3, 1 ; <EditedText::FONT>
    .dbyt 0 ; <EditedText::ALIGN>
    .dbyt $1100, 0 ; <EditedText::COLOR>
    .dbyt 1 ; <EditedText::BORDER>
    .dbyt 80 ; <EditedText::TEXT_BYTES>
    .dbyt 80 ; <EditedText::TEMPLATE_BYTES>

;; The parts of <FindWindowPlace>.
PlaceRoutines:
    Long FindWindowPlace::Full ; <WindowPlace::FULL>
    Long FindWindowPlace::Now ; <WindowPlace::NOW>
    Long FindWindowPlace::Before ; <WindowPlace::BEFORE>
    Long FindWindowPlace::Work ; <WindowPlace::WORK>
    Long FindWindowPlace::Now ; <WindowPlace::WITH_SHADOW>

;; The parts of <GetWindowField> for the fields from <WindowField::WORK_AREA> on.
GetFieldRoutines:
    Long GetWindowField::WorkArea ; <WindowField::WORK_AREA>
    Long GetWindowField::WholeArea ; <WindowField::AREA>
    Long GetWindowField::AreaBefore ; <WindowField::AREA_BEFORE>
    Long GetWindowField::FullArea ; <WindowField::FULL_AREA>
    Long GetWindowField::SliderX ; <WindowField::SLIDER_X>
    Long GetWindowField::SliderY ; <WindowField::SLIDER_Y>
    Long GetWindowField::Top ; <WindowField::TOP>
    Long GetWindowField::Visible ; <WindowField::FIRST_VISIBLE>
    Long GetWindowField::Visible ; <WindowField::NEXT_VISIBLE>
    Long GetWindowField::TestIfPlace ; <WindowField::STOP>
    .if TOS_VERSION >= $206
    Long GetWindowField::OwnDesktop ; <WindowField::DESKTOP>
    .else
    Long GetWindowField::TestIfPlace ; <WindowField::DESKTOP>
    .endif
    Long GetWindowField::SliderWidth ; <WindowField::SLIDER_WIDTH>
    Long GetWindowField::SliderHeight ; <WindowField::SLIDER_HEIGHT>
    Long GetWindowField::MenuMemory ; <WindowField::MENU_MEMORY>

;; The parts of <SetWindowField> for the fields from <WindowField::NAME> on.
SetFieldRoutines:
    Long SetWindowField::Name ; <WindowField::NAME>
    Long SetWindowField::Info ; <WindowField::INFO>
    Long SetWindowField::TestIfText ; <WindowField::WORK_AREA>
    Long SetWindowField::WholeArea ; <WindowField::AREA>
    Long SetWindowField::TestIfText ; <WindowField::AREA_BEFORE>
    Long SetWindowField::TestIfText ; <WindowField::FULL_AREA>
    Long SetWindowField::Slider ; <WindowField::SLIDER_X>
    Long SetWindowField::Slider ; <WindowField::SLIDER_Y>
    Long SetWindowField::Top ; <WindowField::TOP>
    Long SetWindowField::TestIfText ; <WindowField::FIRST_VISIBLE>
    Long SetWindowField::TestIfText ; <WindowField::NEXT_VISIBLE>
    Long SetWindowField::Stop ; <WindowField::STOP>
    Long SetWindowField::Desktop ; <WindowField::DESKTOP>
    Long SetWindowField::Slider ; <WindowField::SLIDER_WIDTH>
    Long SetWindowField::Slider ; <WindowField::SLIDER_HEIGHT>
    .if TOS_VERSION >= $200
    Long SetWindowField::TestIfText ; <WindowField::MENU_MEMORY>
    Long SetWindowField::OwnColors ; <WindowField::COLORS>
    Long SetWindowField::NewColors ; <WindowField::NEW_COLORS>
    .endif
