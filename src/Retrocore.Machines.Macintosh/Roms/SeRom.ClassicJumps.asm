; retrocore: style=strict
;; Macintosh Classic ROM: the jumps between its new part and the rest ($43E000-$43E03B)
;;
;; The Macintosh Classic's ROM is the Macintosh SE FDHD's with changes in place, and with a new part from here on, after
;; the disk driver's second part. The changes go to it by <ClassicCalls>, and it goes back by <ClassicBack>.

;; Where the rest of the ROM goes to routines of the new part.
.scope ClassicCalls

;; Goes to <::TestForHours>.
TestForHours:
    bra.w ::TestForHours

;; Goes to <::FindModel>.
FindModel:
    bra.w ::FindModel

;; Goes to <::FindOwnSpeed>.
FindOwnSpeed:
    bra.w ::FindOwnSpeed

;; Goes to <::StoreSpeed>.
StoreSpeed:
    bra.w ::StoreSpeed

;; Goes to <::ChooseInternal>.
ChooseInternal:
    bra.w ::ChooseInternal

;; Goes to <::OpenLastDrivers>.
OpenLastDrivers:
    bra.w ::OpenLastDrivers

.endscope

;; Where the new part goes to the disk driver's first part, by the table there.
.scope ClassicBack

;; Goes to <PointToDrive::Record>.
FindRecord:
    jmp [FirstPart::FindRecord].l

;; Goes to <::ChooseDiskChip>.
ChooseDiskChip:
    jmp [FirstPart::ChooseDiskChip].l

;; Goes to <::ReadDriveLine>.
ReadDriveLine:
    jmp [FirstPart::ReadDriveLine].l

;; Goes to <::GoToTrack>.
GoToTrack:
    jmp [FirstPart::GoToTrack].l

;; Goes to <TurnMotorOn::AndWait>.
TurnMotorOn:
    jmp [FirstPart::TurnMotorOn].l

;; Goes to <ForgetCachedTrack>.
ForgetTrack:
    jmp [FirstPart::ForgetTrack].l

.endscope
