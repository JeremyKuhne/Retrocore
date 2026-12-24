; retrocore: style=strict
;; TOS: THE DATA OF THE AES'S START
;;
;; What the start of the AES and its screen manager use. Tos.asm describes the system as a whole.

.if TOS_VERSION >= $104
;; The pattern of the accessories' files, `\*.ACC`.
AccessoryPattern:
    .byte "\*.ACC", 0, 0

;; The path of a drive's root, for the first search for accessories: on drive C, or on the current drive if there is no
;; drive C.
DriveCFolder:
    .byte "\", 0

;; The path of a drive's root, for the search that loads the accessories: on drive C if it has some, else on the drive
;; from before.
AccessoryFolder:
    .byte "\", 0
.else
;; The path of a drive's root, for the first search for accessories: on drive C, or on the current drive if there is no
;; drive C.
DriveCFolder:
    .byte "\", 0

;; The pattern of the accessories' files, `\*.ACC`, for the first search.
AccessoryPattern:
    .byte "\*.ACC", 0

;; The path of a drive's root, for the search that loads the accessories: on drive C if it has some, else on the drive
;; from before.
AccessoryFolder:
    .byte "\", 0

;; The pattern of the accessories' files, for the search that loads them.
AccessoryPatternAgain:
    .byte "\*.ACC", 0
.endif

;; The <ScrollStep> for the objects of a window's bars, from <WindowObject::UP_ARROW> on: words.
BarSteps:
    .dbyt ScrollStep::ROW_UP, ScrollStep::ROW_DOWN, ScrollStep::PAGE_UP, ScrollStep::PAGE_DOWN
    .dbyt ScrollStep::PAGE_UP, ScrollStep::COLUMN_LEFT, ScrollStep::COLUMN_RIGHT, ScrollStep::PAGE_LEFT
    .dbyt ScrollStep::PAGE_RIGHT

;; Where <HandleWindowClick> goes for the objects of a window's borders, from <WindowObject::CLOSE_BOX> on.
BorderRoutines:
    Long HandleWindowClick::ClickBox ; <WindowObject::CLOSE_BOX>
    Long HandleWindowClick::DragTitle ; <WindowObject::TITLE>
    Long HandleWindowClick::ClickBox ; <WindowObject::FULL_BOX>
    Long HandleWindowClick::SendStep ; <WindowObject::INFO>
    Long HandleWindowClick::SendStep ; <WindowObject::INSIDE>
    Long HandleWindowClick::SendStep ; <WindowObject::WORK_AREA>
    Long HandleWindowClick::DragSize ; <WindowObject::SIZE_BOX>
    Long HandleWindowClick::SendStep ; <WindowObject::BAR_Y>
    Long HandleWindowClick::ClickArrow ; <WindowObject::UP_ARROW>
    Long HandleWindowClick::ClickArrow ; <WindowObject::DOWN_ARROW>
    Long HandleWindowClick::ClickTrack ; <WindowObject::TRACK_Y>
    Long HandleWindowClick::DragSlider ; <WindowObject::SLIDER_Y>
    Long HandleWindowClick::SendStep ; <WindowObject::BAR_X>
    Long HandleWindowClick::ClickArrow ; <WindowObject::LEFT_ARROW>
    Long HandleWindowClick::ClickArrow ; <WindowObject::RIGHT_ARROW>
    Long HandleWindowClick::ClickTrack ; <WindowObject::TRACK_X>
    Long HandleWindowClick::DragSlider ; <WindowObject::SLIDER_X>

;; The name of the screen manager's process, `SCRENMGR`, and an ending.
ScreenManagerName:
    .byte "SCRENMGR.LOC", 0, 0
