; retrocore: style=strict
;; Macintosh SE FDHD ROM: the disk's driver, the jumps between its two parts ($436BC6-$436C87)
;;
;; The driver has grown out of the place that it has in the Macintosh SE's ROM, whose other parts stay where they are.
;; So its second part, reading and formatting disks of 400 and 800 KB and the icons, is in the space at the ROM's end
;; (SeRom.SecondPart.asm). From much of one part a relative call doesn't reach the other. So a call from one part goes
;; to a jump in the same part (`Far`), that one to a table at a fixed place in the other part (`SecondPart` or
;; `FirstPart`), and it to the routine.

;; The jumps to the driver's other part. These are in the first part, and go to the second.
.scope Far

;; Goes to <FindAddress> in the driver's second part.
FindAddress:
    jmp [SecondPart::FindAddress].l

;; Goes to <ReadSectorData> in the driver's second part.
ReadSectorData:
    jmp [SecondPart::ReadSectorData].l

;; Goes to <PreparePolling> in the driver's second part.
PreparePolling:
    jmp [SecondPart::PreparePolling].l

;; Goes to <GetDriveIcon> in the driver's second part.
GetDriveIcon:
    jmp [SecondPart::GetDriveIcon].l

;; Goes to <GetMediaIcon> in the driver's second part.
GetMediaIcon:
    jmp [SecondPart::GetMediaIcon].l

;; Goes to <GetDriveInfo> in the driver's second part.
GetDriveInfo:
    jmp [SecondPart::GetDriveInfo].l

;; Goes to <FormatDisk> in the driver's second part.
FormatDisk:
    jmp [SecondPart::FormatDisk].l

;; Goes to <VerifyDisk> in the driver's second part.
VerifyDisk:
    jmp [SecondPart::VerifyDisk].l

;; Goes to <ReadAddress> in the driver's second part.
ReadAddress:
    jmp [SecondPart::ReadAddress].l

;; Goes to <ReadSector> in the driver's second part.
ReadSector:
    jmp [SecondPart::ReadSector].l

;; Goes to <KeepResult> in the driver's second part.
KeepResult:
    jmp [SecondPart::KeepResult].l

;; Goes to <StartPolling> in the driver's second part.
StartPolling:
    jmp [SecondPart::StartPolling].l

;; Goes to <SetIcons> in the driver's second part.
SetIcons:
    jmp [SecondPart::SetIcons].l

.endscope

.if CLASSIC_ROM
;; The jumps of the first part to what the Macintosh Classic's driver does otherwise, after the driver's second part.
.scope ClassicFar

;; Goes to <::FindOwnSpeed>.
FindOwnSpeed:
    jmp [ClassicCalls::FindOwnSpeed].l

;; Goes to <::StoreSpeed>.
StoreSpeed:
    jmp [ClassicCalls::StoreSpeed].l

;; Goes to <::ChooseInternal>.
ChooseInternal:
    jmp [ClassicCalls::ChooseInternal].l

.endscope

    ; What the jumps have left of the initials of the ROM's makers.
    .byte "SWC GGD LAK JSP "
    .res 2
.else
;; The initials of the ROM's makers.
DriverInitials:
    .byte "SWC GGD LAK JSP "
    .res 20
.endif

;; Where the driver's second part goes to routines of this one.
.scope FirstPart

;; Goes to <SetDriveLine>.
SetDriveLine:
    bra.w ::SetDriveLine

;; Goes to <PointToDrive::Record>.
FindRecord:
    bra.w PointToDrive::Record

;; Goes to <FindMfmAddress>.
FindMfmAddress:
    bra.w ::FindMfmAddress

;; Goes to <WaitPulse::Resume>.
Resume:
    bra.w WaitPulse::Resume

;; Goes to <ReadMfmSector>.
ReadMfmSector:
    bra.w ::ReadMfmSector

;; Goes to <ChooseDiskChip>.
ChooseDiskChip:
    bra.w ::ChooseDiskChip

;; Goes to <SelectDrive>.
SelectDrive:
    bra.w ::SelectDrive

;; Goes to <ReadDriveLine>.
ReadDriveLine:
    bra.w ::ReadDriveLine

;; Goes to <FormatMfmTrack>.
FormatMfmTrack:
    bra.w ::FormatMfmTrack

;; Goes to <TransferDisk::EndCall>.
EndCall:
    bra.w TransferDisk::EndCall

;; Goes to <VerifyMfmTrack>.
VerifyMfmTrack:
    bra.w ::VerifyMfmTrack

;; Goes to <FinishPolling>.
FinishPolling:
    bra.w ::FinishPolling

;; Goes to <GoToTrack>.
GoToTrack:
    bra.w ::GoToTrack

;; Goes to <TurnMotorOn::AndWait>.
TurnMotorOn:
    bra.w ::TurnMotorOn::AndWait

;; Goes to <EndDiskCall::End>.
EndDiskCall:
    bra.w ::EndDiskCall::End

;; Goes to <MeasureAt::MeanSpeed>.
MeanSpeed:
    bra.w MeasureAt::MeanSpeed

.if CLASSIC_ROM
;; Goes to <ForgetCachedTrack>, for the Macintosh Classic's calibration.
ForgetTrack:
    bra.w ForgetCachedTrack
.endif

.endscope

.if CLASSIC_ROM
    ; Nothing here goes to these.
    .res 12
.else
    ; Nothing here goes to these.
    .res 16
.endif
