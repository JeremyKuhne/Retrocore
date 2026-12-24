; retrocore: style=strict
;; TOS 1.04: THE AES'S DATA
;;
;; The short texts of the AES and the addresses for its choices by numbers. Behind them come those of the parts that
;; follow the AES's code: Tos.TypeFile.asm, Tos.FormatDisk.asm and Tos.GemSystem.asm.

;; For a device's errors from -1 down to -18, the places of their alerts in <ErrorTexts>: bytes.
ErrorAlerts:
    .byte 4, 1, 1, 2, 1, 1, 2, 2, 4, 2, 2, 2, 0, 3, 4, 2, 6, 0

;; Where <StartEvent> goes for each <EventKind>.
EventRoutines:
    Long StartEvent::StartReading ; <EventKind::READ>
    Long StartEvent::StartWriting ; <EventKind::WRITE>
    Long StartEvent::StartTime ; <EventKind::TIME>
    Long StartEvent::StartLock ; <EventKind::LOCK>
    Long StartEvent::StartKey ; <EventKind::KEY>
    Long StartEvent::StartPlace ; <EventKind::PLACE>
    Long StartEvent::StartButton ; <EventKind::BUTTON>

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

;; The parts of <RunGemCall> for the AES's functions from 10 on.
GemRoutines:
    Long RunGemCall::StartProgram ; 10
    Long RunGemCall::Read ; 11
    Long RunGemCall::Write ; 12
    Long RunGemCall::FindProgram ; 13
    Long RunGemCall::Play ; 14
    Long RunGemCall::Record ; 15
    Long RunGemCall::Refuse ; 16
    Long RunGemCall::Refuse ; 17
    Long RunGemCall::Refuse ; 18
    Long RunGemCall::EndProgram ; 19
    Long RunGemCall::AwaitKey ; 20
    Long RunGemCall::AwaitButton ; 21
    Long RunGemCall::AwaitPlace ; 22
    Long RunGemCall::AwaitMessage ; 23
    Long RunGemCall::AwaitTime ; 24
    Long RunGemCall::AwaitMany ; 25
    Long RunGemCall::SetClicks ; 26
    Long RunGemCall::Refuse ; 27
    Long RunGemCall::Refuse ; 28
    Long RunGemCall::Refuse ; 29
    Long RunGemCall::ShowMenu ; 30
    Long RunGemCall::CheckLine ; 31
    Long RunGemCall::EnableLine ; 32
    Long RunGemCall::InvertTitle ; 33
    Long RunGemCall::SetLine ; 34
    Long RunGemCall::RegisterName ; 35
    Long RunGemCall::Refuse ; 36
    Long RunGemCall::Refuse ; 37
    Long RunGemCall::Refuse ; 38
    Long RunGemCall::Refuse ; 39
    Long RunGemCall::AddChild ; 40
    Long RunGemCall::Remove ; 41
    Long RunGemCall::Draw ; 42
    Long RunGemCall::Find ; 43
    Long RunGemCall::Place ; 44
    Long RunGemCall::Reorder ; 45
    Long RunGemCall::Edit ; 46
    Long RunGemCall::Change ; 47
    Long RunGemCall::Refuse ; 48
    Long RunGemCall::Refuse ; 49
    Long RunGemCall::DoDialog ; 50
    Long RunGemCall::StartDialog ; 51
    Long RunGemCall::Alert ; 52
    Long RunGemCall::TellError ; 53
    Long RunGemCall::Center ; 54
    Long RunGemCall::DialogKey ; 55
    Long RunGemCall::DialogButton ; 56
    Long RunGemCall::Refuse ; 57
    Long RunGemCall::Refuse ; 58
    Long RunGemCall::Refuse ; 59
    Long RunGemCall::Refuse ; 60
    Long RunGemCall::Refuse ; 61
    Long RunGemCall::Refuse ; 62
    Long RunGemCall::Refuse ; 63
    Long RunGemCall::Refuse ; 64
    Long RunGemCall::Refuse ; 65
    Long RunGemCall::Refuse ; 66
    Long RunGemCall::Refuse ; 67
    Long RunGemCall::Refuse ; 68
    Long RunGemCall::Refuse ; 69
    Long RunGemCall::RubberBox ; 70
    Long RunGemCall::Drag ; 71
    Long RunGemCall::Move ; 72
    Long RunGemCall::Grow ; 73
    Long RunGemCall::Shrink ; 74
    Long RunGemCall::Watch ; 75
    Long RunGemCall::Slide ; 76
    Long RunGemCall::TellHandle ; 77
    Long RunGemCall::ChangePointer ; 78
    Long RunGemCall::MouseState ; 79
    Long RunGemCall::ReadScrap ; 80
    Long RunGemCall::WriteScrap ; 81
    Long RunGemCall::Refuse ; 82
    Long RunGemCall::Refuse ; 83
    Long RunGemCall::Refuse ; 84
    Long RunGemCall::Refuse ; 85
    Long RunGemCall::Refuse ; 86
    Long RunGemCall::Refuse ; 87
    Long RunGemCall::Refuse ; 88
    Long RunGemCall::Refuse ; 89
    Long RunGemCall::ChooseFile ; 90
    Long RunGemCall::ChooseTitled ; 91
    Long RunGemCall::Refuse ; 92
    Long RunGemCall::Refuse ; 93
    Long RunGemCall::Refuse ; 94
    Long RunGemCall::Refuse ; 95
    Long RunGemCall::Refuse ; 96
    Long RunGemCall::Refuse ; 97
    Long RunGemCall::Refuse ; 98
    Long RunGemCall::Refuse ; 99
    Long RunGemCall::NewWindow ; 100
    Long RunGemCall::Open ; 101
    Long RunGemCall::Close ; 102
    Long RunGemCall::Delete ; 103
    Long RunGemCall::GetField ; 104
    Long RunGemCall::SetField ; 105
    Long RunGemCall::FindWindow ; 106
    Long RunGemCall::Update ; 107
    Long RunGemCall::Calculate ; 108
    Long RunGemCall::Renew ; 109
    Long RunGemCall::LoadIt ; 110
    Long RunGemCall::FreeIt ; 111
    Long RunGemCall::FindPart ; 112
    Long RunGemCall::SetPart ; 113
    Long RunGemCall::ConvertPlace ; 114
    Long RunGemCall::Refuse ; 115
    Long RunGemCall::Refuse ; 116
    Long RunGemCall::Refuse ; 117
    Long RunGemCall::Refuse ; 118
    Long RunGemCall::Refuse ; 119
    Long RunGemCall::ReadShell ; 120
    Long RunGemCall::WriteShell ; 121
    Long RunGemCall::GetText ; 122
    Long RunGemCall::PutText ; 123
    Long RunGemCall::FindFile ; 124
    Long RunGemCall::FindIt ; 125
    Long RunGemCall::Refuse ; 126

;; The time for a double click in milliseconds, for the speeds 0 to 4: words.
ClickTimes:
    .dbyt 450, 330, 275, 220, 165

;; The first three words of an object that belongs to no other.
NoLinks:
    .dbyt $FFFF, $FFFF, $FFFF

;; The numbers of the texts that <ShowErrorAlert> shows for the errors of devices.
ErrorTexts:
    .dbyt 14, 15, 16, 17, 18, 19, 27

;; For each, whether the text takes the drive's letter, and the default button: two bytes.
ErrorButtons:
    .byte 1, 2
    .byte 1, 2
    .byte 1, 2
    .byte 1, 1
    .byte 0, 2
    .byte 0, 1
    .byte 1, 1

;; The keys that <HandleDialogKey> has a routine for.
DialogKeys:
    Long $0F00 ; Shift with Tab on a PC. The ST's gives $0F09, so there it goes forward too
    Long $0F09 ; Tab
    Long $1C0D ; Return
    Long $4800 ; the arrow up
    Long $5000 ; the arrow down
    Long $720D ; Enter
    Long 0

;; The parts of <HandleDialogKey> for them.
DialogKeyRoutines:
    Long HandleDialogKey::WantBefore
    Long HandleDialogKey::WantNext
    Long HandleDialogKey::WantDefault
    Long HandleDialogKey::WantBefore
    Long HandleDialogKey::WantNext
    Long HandleDialogKey::WantDefault
    Long HandleDialogKey::FindIt

;; The parts of <ShowGemdosError> for the errors from 2 to 18.
DosErrorRoutines:
    Long ShowGemdosError::NotFound ; 2
    Long ShowGemdosError::NotFound ; 3
    Long ShowGemdosError::NoRoomForDocument ; 4
    Long ShowGemdosError::AlreadyThere ; 5
    Long ShowGemdosError::AnyOther ; 6
    Long ShowGemdosError::AnyOther ; 7
    Long ShowGemdosError::NoMemory ; 8
    Long ShowGemdosError::AnyOther ; 9
    Long ShowGemdosError::NoMemory ; 10
    Long ShowGemdosError::NoMemory ; 11
    Long ShowGemdosError::AnyOther ; 12
    Long ShowGemdosError::AnyOther ; 13
    Long ShowGemdosError::AnyOther ; 14
    Long ShowGemdosError::NoSuchDrive ; 15
    Long ShowGemdosError::AnyOther ; 16
    Long ShowGemdosError::AnyOther ; 17
    Long ShowGemdosError::NotFound ; 18

;; The pattern `*.*`.
AllNamesPattern:
    .byte "*.*", 0

;; The pattern `\*.*`.
RootPattern:
    .byte "\*.*", 0, 0

;; The parts of <RunFileSelector> for the objects from <FileSelector::PATH> on.
SelectorRoutines:
    Long RunFileSelector::ReadPath ; <FileSelector::PATH>
    Long RunFileSelector::Ignore ; 4
    Long RunFileSelector::Ignore ; <FileSelector::NAME>
    Long RunFileSelector::Ignore ; 6
    Long RunFileSelector::GoToParent ; <FileSelector::CLOSE>
    Long RunFileSelector::Ignore ; <FileSelector::PATTERN>
    Long RunFileSelector::Ignore ; 9
    Long RunFileSelector::GoToDrive ; <FileSelector::FIRST_DRIVE>
    Long RunFileSelector::GoToDrive ; 11
    Long RunFileSelector::GoToDrive ; 12
    Long RunFileSelector::GoToDrive ; 13
    Long RunFileSelector::GoToDrive ; 14
    Long RunFileSelector::GoToDrive ; 15
    Long RunFileSelector::GoToDrive ; 16
    Long RunFileSelector::GoToDrive ; 17
    Long RunFileSelector::GoToDrive ; 18
    Long RunFileSelector::GoToDrive ; 19
    Long RunFileSelector::GoToDrive ; 20
    Long RunFileSelector::GoToDrive ; 21
    Long RunFileSelector::GoToDrive ; 22
    Long RunFileSelector::GoToDrive ; 23
    Long RunFileSelector::GoToDrive ; 24
    Long RunFileSelector::GoToDrive ; <FileSelector::LAST_DRIVE>
    Long RunFileSelector::Ignore ; <FileSelector::LIST>
    Long RunFileSelector::HandleLine ; <FileSelector::FIRST_LINE>
    Long RunFileSelector::HandleLine ; 28
    Long RunFileSelector::HandleLine ; 29
    Long RunFileSelector::HandleLine ; 30
    Long RunFileSelector::HandleLine ; 31
    Long RunFileSelector::HandleLine ; 32
    Long RunFileSelector::HandleLine ; 33
    Long RunFileSelector::HandleLine ; 34
    Long RunFileSelector::HandleLine ; <FileSelector::LAST_LINE>
    Long RunFileSelector::Ignore ; 36
    Long RunFileSelector::GoDown ; <FileSelector::DOWN>
    Long RunFileSelector::GoPage ; <FileSelector::TRACK>
    Long RunFileSelector::MoveSlider ; <FileSelector::SLIDER>
    Long RunFileSelector::GoUp ; <FileSelector::UP>

;; An empty text.
NoPath:
    .byte 0

;; An empty text.
NoPattern:
    .byte 0

;; An empty text.
NoFileName:
    .byte 0

;; A space.
EmptyLine:
    .byte " ", 0

;; A space, for a line without a name.
EmptyName:
    .byte " ", 0

;; A space.
EmptyLine2:
    .byte " ", 0, 0

;; The letters that <IsAllowed> knows.
FieldLetters:
    Long '9'
    Long 'A'
    Long 'F'
    Long 'N'
    Long 'P'
    Long 'X'
    Long 'a'
    Long 'f'
    Long 'n'
    Long 'p'
    Long 'x'
    Long 0

;; The parts of <IsAllowed> for them.
FieldRoutines:
    Long IsAllowed::Digits
    Long IsAllowed::Capitals
    Long IsAllowed::NameWithWildcards
    Long IsAllowed::DigitsAndCapitals
    Long IsAllowed::PathWithWildcards
    Long IsAllowed::TakeIt
    Long IsAllowed::Letters
    Long IsAllowed::NameOnly
    Long IsAllowed::DigitsAndLetters
    Long IsAllowed::PathOnly
    Long IsAllowed::MakeCapital
    Long IsAllowed::TestRanges

;; The keys that <EditField> has a routine for.
FieldKeys:
    Long KEY_ESCAPE
    Long $0E08 ; Backspace
    Long $4B00 ; the arrow to the left
    Long $4D00 ; the arrow to the right
    Long $537F ; Delete
    Long 0

;; The parts of <EditField> for them.
FieldKeyRoutines:
    Long EditField::Escape
    Long EditField::Backspace
    Long EditField::GoLeft
    Long EditField::GoRight
    Long EditField::Delete
    Long EditField::TypeCharacter

;; The parts of <DrawObject> for the boxes of the objects' kinds, from <ObjectKind::BOX> on.
ShapeRoutines:
    Long DrawObject::PlainBox ; <ObjectKind::BOX>
    Long DrawObject::DrawContent ; <ObjectKind::TEXT>
    Long DrawObject::DrawBox ; <ObjectKind::BOXED_TEXT>
    Long DrawObject::DrawContent ; <ObjectKind::PICTURE>
    Long DrawObject::DrawContent ; <ObjectKind::OWN_DRAWING>
    Long DrawObject::PlainBox ; <ObjectKind::FRAME>
    Long DrawObject::TestButton ; <ObjectKind::BUTTON>
    Long DrawObject::PlainBox ; <ObjectKind::BOXED_LETTER>
    Long DrawObject::DrawContent ; <ObjectKind::LABEL>
    Long DrawObject::DrawContent ; <ObjectKind::FORM_TEXT>
    Long DrawObject::DrawBox ; <ObjectKind::BOXED_FORM_TEXT>

;; The parts of <DrawObject> for what is in the kinds' boxes, from <ObjectKind::TEXT> on.
ContentRoutines:
    Long DrawObject::PlainText ; <ObjectKind::TEXT>
    Long DrawObject::PlainText ; <ObjectKind::BOXED_TEXT>
    Long DrawObject::DrawPicture ; <ObjectKind::PICTURE>
    Long DrawObject::OwnDrawingObject ; <ObjectKind::OWN_DRAWING>
    Long DrawObject::TestIfLabel ; <ObjectKind::FRAME>
    Long DrawObject::TestIfLabel ; <ObjectKind::BUTTON>
    Long DrawObject::BoxedLetter ; <ObjectKind::BOXED_LETTER>
    Long DrawObject::TestIfLabel ; <ObjectKind::LABEL>
    Long DrawObject::FormText ; <ObjectKind::FORM_TEXT>
    Long DrawObject::FormText ; <ObjectKind::BOXED_FORM_TEXT>
    Long DrawObject::DrawIconObject ; <ObjectKind::ICON>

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
    Long GetWindowField::TestIfPlace ; <WindowField::DESKTOP>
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

;; The parts of <TakeObjectDetails> for the kinds of objects from <ObjectKind::BOX> on.
ObjectBorderRoutines:
    Long TakeObjectDetails::FromDetails ; <ObjectKind::BOX>
    Long TakeObjectDetails::FromText ; <ObjectKind::TEXT>
    Long TakeObjectDetails::FromText ; <ObjectKind::BOXED_TEXT>
    Long TakeObjectDetails::TestIfInside ; <ObjectKind::PICTURE>
    Long TakeObjectDetails::TestIfInside ; <ObjectKind::OWN_DRAWING>
    Long TakeObjectDetails::FromDetails ; <ObjectKind::FRAME>
    Long TakeObjectDetails::Button ; <ObjectKind::BUTTON>
    Long TakeObjectDetails::FromDetails ; <ObjectKind::BOXED_LETTER>
    Long TakeObjectDetails::TestIfInside ; <ObjectKind::LABEL>
    Long TakeObjectDetails::FromText ; <ObjectKind::FORM_TEXT>
    Long TakeObjectDetails::FromText ; <ObjectKind::BOXED_FORM_TEXT>
    Long TakeObjectDetails::TestIfInside ; <ObjectKind::ICON>
    Long TakeObjectDetails::Title ; <ObjectKind::TITLE>

;; `*.ACC`.
AccessoryPattern2:
    .byte "*.ACC", 0

;; An empty text.
NoProgram2:
    .byte 0

;; An empty text.
NoCommandLine2:
    .byte 0

;; An empty text.
NoProgram3:
    .byte 0

;; An empty text.
NoProgram4:
    .byte 0

;; The keys of <AskForMore>, longs, and behind them the addresses of the parts for them.
ViewerKeys:
    Long 3 ; Control with C
    Long 4 ; Control with D
    Long RETURN
    Long 17 ; Control with Q
    Long 19 ; Control with S
    Long ' '
    Long 'D'
    Long 'Q'
    Long 'd'
    Long 'q'
    Long 0

    Long AskForMore::Stop
    Long AskForMore::HalfPage
    Long AskForMore::OneLine
    Long AskForMore::Resume
    Long AskForMore::Pause
    Long AskForMore::WholePage
    Long AskForMore::HalfPage
    Long AskForMore::Stop
    Long AskForMore::HalfPage
    Long AskForMore::Stop
    Long AskForMore::TestUndo

.if TOS_VERSION < $106
;; The end of a line.
LineEnd:
    .byte RETURN, LINE_FEED, 0

;; The end of a line.
LineEnd2:
    .byte RETURN, LINE_FEED, 0
.endif

;; The start of a line, for <DesktopText::MORE>.
LineStart:
    .byte RETURN, 0

;; The VT52 codes to clear a line, and its start.
ClearLine:
    .byte RETURN, ESCAPE, "K", RETURN, 0

;; The end of a line.
LineEnd3:
    .byte RETURN, LINE_FEED, 0

;; The end of a line.
LineEnd4:
    .byte RETURN, LINE_FEED, 0, 0

;; The buttons of <DesktopDialog::FORMAT> to make normal: seven words.
FormatButtons:
    .dbyt FormatDialog::CANCEL, FormatDialog::COPY, FormatDialog::FORMAT, FormatDialog::FROM_A
    .dbyt FormatDialog::FROM_B, FormatDialog::FORMAT_A, FormatDialog::FORMAT_B

;; What the order of the first side's sectors is made from: nine words. Each side has the order before it moved on by
;; two places, or by three on a disk with one side.
SectorOrder:
    .dbyt 3, 4, 5, 6, 7, 8, 9, 1, 2

;; The objects of <RunDiskDialog>, longs, and behind them the addresses of the parts for them.
FormatKeys:
    Long FormatDialog::FROM_A
    Long FormatDialog::FROM_B
    Long FormatDialog::COPY
    Long FormatDialog::FORMAT
    Long FormatDialog::OK
    Long FormatDialog::CANCEL
    Long 0

    Long RunDiskDialog::NewSource
    Long RunDiskDialog::NewSource
    Long RunDiskDialog::ToCopy
    Long RunDiskDialog::ToFormat
    Long RunDiskDialog::Start
    Long RunDiskDialog::Leave
    Long RunDiskDialog::RunIt

;; An empty text.
NoLabel:
    .byte 0

;; `A`.
DriveLetterA:
    .byte "A", 0

;; `B`.
DriveLetterB:
    .byte "B", 0, 0

;; The text without memory for the resources.
NoResourceMemory:
    .byte "Unable to install resource !", 0, 0
