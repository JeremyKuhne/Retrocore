; retrocore: style=strict
;; TOS: THE DATA OF THE TEXT VIEWER AND OF FORMATTING
;;
;; What Tos.TypeFile.asm and Tos.FormatDisk.asm use. Tos.asm describes the system as a whole.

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
