; retrocore: style=strict
;; TOS: THE AES'S DIALOGS
;;
;; The short texts of the AES's alerts and dialogs, the keys that they know, and the addresses for them by numbers.
;; Tos.asm describes the system as a whole.

;; The time for a double click in milliseconds, for the speeds 0 to 4: words.
ClickTimes:
    .dbyt 450, 330, 275, 220, 165

;; The first three words of an object that belongs to no other.
NoLinks:
    .dbyt $FFFF, $FFFF, $FFFF

;; The numbers of the texts that <ShowErrorAlert> shows for the errors of devices.
ErrorTexts:
    .if TOS_VERSION >= $104
    .dbyt 14, 15, 16, 17, 18, 19, 27
    .else
    .dbyt 13, 14, 15, 16, 17, 18, 29
    .endif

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
    .if TOS_VERSION < $102
    Long ShowGemdosError::DriveNotReady ; 16
    .else
    Long ShowGemdosError::AnyOther ; 16
    .endif
    Long ShowGemdosError::AnyOther ; 17
    Long ShowGemdosError::NotFound ; 18

.if TOS_VERSION < $104
;; The objects that <ShowSelectorFolder> draws, and a 0.
SelectorParts:
    .byte FileSelector::PATTERN, FileSelector::LIST, FileSelector::BAR, 0

;; The parts of <RunFileSelector> for the objects from <FileSelector::CLOSE> on.
SelectorRoutines:
    Long RunFileSelector::GoToParent ; <FileSelector::CLOSE>
    Long RunFileSelector::ReadPath ; <FileSelector::PATTERN>
    Long RunFileSelector::Ignore ; <FileSelector::LIST>
    Long RunFileSelector::Ignore ; <FileSelector::BAR>
    Long RunFileSelector::GoOne ; <FileSelector::UP>
    Long RunFileSelector::GoOne ; <FileSelector::DOWN>
    Long RunFileSelector::GoPage ; <FileSelector::TRACK>
    Long RunFileSelector::MoveSlider ; <FileSelector::SLIDER>
    Long RunFileSelector::HandleLine ; <FileSelector::FIRST_LINE>
    Long RunFileSelector::HandleLine ; 13
    Long RunFileSelector::HandleLine ; 14
    Long RunFileSelector::HandleLine ; 15
    Long RunFileSelector::HandleLine ; 16
    Long RunFileSelector::HandleLine ; 17
    Long RunFileSelector::HandleLine ; 18
    Long RunFileSelector::HandleLine ; 19
    Long RunFileSelector::HandleLine ; <FileSelector::LAST_LINE>
    Long RunFileSelector::Leave ; <FileSelector::OK>
    Long RunFileSelector::Leave ; <FileSelector::CANCEL>

;; The path of all files of drive A, which `FindPattern` of TOS 1.00 and 1.02 takes for a path without a folder. The
;; later versions don't use it.
DefaultPath:
    .byte "A:\*.*", 0

;; A space, for <ShowSelectorFolder>.
EmptyLine:
    .byte " ", 0

;; The pattern `*.*` between spaces, for the title of the list.
ListTitle:
    .byte " *.* ", 0

;; The pattern `*.*`.
AllNamesPattern:
    .byte "*.*", 0, 0
.else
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

.if TOS_VERSION >= $206
;; Where `ChangeMouse` goes for the numbers from <HIDE_POINTER> on.
MouseRoutines:
    Long ChangeMouse::Hide ; <HIDE_POINTER>
    Long ChangeMouse::Show ; <SHOW_POINTER>
    Long ChangeMouse::Keep ; <KEEP_POINTER>
    Long ChangeMouse::TakeKept ; <KEPT_POINTER>
    Long ChangeMouse::TakeBefore ; <LAST_POINTER>
.endif

.if TOS_VERSION >= $200
;; An empty text, the command line of the program that starts with the system.
NoDesktopTail:
    .byte 0

;; The path of a drive's root, for <ReadStartSettings>.
SettingsRoot:
    .byte "\", 0

;; The name NEWDESK.INF, which TOS 2.05 and 2.06 look for before DESKTOP.INF.
NewDesktopName:
    .byte "NEWDESK.INF", 0

;; The path of drive C's root, for <ReadStartSettings>.
SettingsRootC:
    .byte "\", 0

;; The name NEWDESK.INF again, for drive C.
NewDesktopNameC:
    .byte "NEWDESK.INF", 0, 0
.endif
.endif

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
