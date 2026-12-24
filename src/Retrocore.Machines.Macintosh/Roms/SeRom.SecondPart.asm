; retrocore: style=strict
;; Macintosh SE FDHD ROM: the makers' initials and the tables of the driver's second part
;; ($43CBA8-$43D091)
;;
;; The part of the driver that is in the space at the ROM's end starts with where the rest of the ROM goes to it
;; (`SecondPart`), and its own jumps to the first part (`Far`). SeRom.DriverJumps.asm says why.

;; The end of the ROM's resources. After it the chips have the initials of three of the ROM's makers, over and over.
ResourcesEnd:
    .repeat 92
    .if CLASSIC_ROM
    .byte "SWC GMR GGD "
    .else
    .byte "SWC JSP GGD "
    .endif
    .endrepeat
    .if CLASSIC_ROM
    .byte "SWC GMR "
    .else
    .byte "SWC JSP "
    .endif

;; Where the rest of the ROM goes to routines of this part.
.scope SecondPart

;; Goes to <FindAddress>.
FindAddress:
    bra.w ::FindAddress

;; Goes to <ReadSectorData>.
ReadSectorData:
    bra.w ::ReadSectorData

;; Goes to <PreparePolling>.
PreparePolling:
    bra.w ::PreparePolling

;; Goes to <FormatDisk>.
FormatDisk:
    bra.w ::FormatDisk

;; Goes to <VerifyDisk>.
VerifyDisk:
    bra.w ::VerifyDisk

;; Goes to <ReadAddress>.
ReadAddress:
    bra.w ::ReadAddress

;; Goes to <ReadSector>.
ReadSector:
    bra.w ::ReadSector

;; Goes to <KeepResult>.
KeepResult:
    bra.w ::KeepResult

;; Goes to <StartPolling>.
StartPolling:
    bra.w ::StartPolling

;; Goes to <GetDriveIcon>.
GetDriveIcon:
    bra.w ::GetDriveIcon

;; Goes to <GetMediaIcon>.
GetMediaIcon:
    bra.w ::GetMediaIcon

;; Goes to <GetDriveInfo>.
GetDriveInfo:
    bra.w ::GetDriveInfo

;; Goes to <SetIcons>.
SetIcons:
    bra.w ::SetIcons

;; Goes to <WakeMemory>.
WakeMemory:
    bra.w ::WakeMemory

.endscope

; The jumps of this part.
.scope Far continued

;; Goes to <SetDriveLine> in the driver's first part.
SetDriveLine:
    jmp [FirstPart::SetDriveLine].l

;; Goes to <PointToDrive::Record> in the driver's first part.
FindRecord:
    jmp [FirstPart::FindRecord].l

;; Goes to <FindMfmAddress> in the driver's first part.
FindMfmAddress:
    jmp [FirstPart::FindMfmAddress].l

;; Goes to <WaitPulse::Resume> in the driver's first part.
Resume:
    jmp [FirstPart::Resume].l

;; Goes to <ReadMfmSector> in the driver's first part.
ReadMfmSector:
    jmp [FirstPart::ReadMfmSector].l

;; Goes to <ChooseDiskChip> in the driver's first part.
ChooseDiskChip:
    jmp [FirstPart::ChooseDiskChip].l

;; Goes to <SelectDrive> in the driver's first part.
SelectDrive:
    jmp [FirstPart::SelectDrive].l

;; Goes to <ReadDriveLine> in the driver's first part.
ReadDriveLine:
    jmp [FirstPart::ReadDriveLine].l

;; Goes to <FormatMfmTrack> in the driver's first part.
FormatMfmTrack:
    jmp [FirstPart::FormatMfmTrack].l

;; Goes to <TransferDisk::EndCall> in the driver's first part.
EndCall:
    jmp [FirstPart::EndCall].l

;; Goes to <VerifyMfmTrack> in the driver's first part.
VerifyMfmTrack:
    jmp [FirstPart::VerifyMfmTrack].l

;; Goes to <FinishPolling> in the driver's first part.
FinishPolling:
    jmp [FirstPart::FinishPolling].l

;; Goes to <GoToTrack> in the driver's first part.
GoToTrack:
    jmp [FirstPart::GoToTrack].l

;; Goes to <TurnMotorOn::AndWait> in the driver's first part.
TurnMotorOn:
    jmp [FirstPart::TurnMotorOn].l

;; Goes to <MeasureAt::MeanSpeed> in the driver's first part.
MeanSpeed:
    jmp [FirstPart::MeanSpeed].l

.endscope
