; retrocore: style=strict
;; Macintosh SE ROM: the disk drives' icons ($43561C-$435ABF, or $43D87E-$43DD35 in the SE FDHD's)

;; What <DriveDescriptions> has of a drive, as offsets.
.enum DriveDescription
    ;; Where its disks' icon is, from the table on: a word.
    MEDIA = 0
    ;; Where its own icon is, in the same way.
    ICON = 2
    ;; What <DiskControl::DRIVE_INFO> gives.
    INFO = 4
.endenum

.if CLASSIC_ROM
;; The Macintosh Classic's drives, as <DriveDescriptions> has them: both inside, of which it has only the first, have
;; the same icon. The 1 in a place says that it is from <DriveDescriptions> on.
ClassicDriveDescriptions:
    .dbyt FloppyIcon - DriveDescriptions + 1, ClassicDriveIcon - DriveDescriptions + 1, $0003
    .dbyt FloppyIcon - DriveDescriptions + 1, ClassicDriveIcon - DriveDescriptions + 1, $0803
    .dbyt FloppyIcon - DriveDescriptions + 1, OuterDriveIcon - DriveDescriptions + 1, $0103
    .dbyt FloppyIcon - DriveDescriptions + 1, FloppyIcon - DriveDescriptions + 1, $0507
    .dbyt FloppyIcon - DriveDescriptions + 1, FloppyIcon - DriveDescriptions + 1, $0D07
.endif

;; The five drives in the order of <DiskVariable::DRIVES>, each a <DriveDescription>.
DriveDescriptions:
    .dbyt FloppyIcon - DriveDescriptions, LowerDriveIcon - DriveDescriptions, $0003
    .dbyt FloppyIcon - DriveDescriptions, UpperDriveIcon - DriveDescriptions, $0803
    .dbyt FloppyIcon - DriveDescriptions, OuterDriveIcon - DriveDescriptions, $0103
    .dbyt FloppyIcon - DriveDescriptions, FloppyIcon - DriveDescriptions, $0507
    .dbyt FloppyIcon - DriveDescriptions, FloppyIcon - DriveDescriptions, $0D07

;; The low byte of <DiskControl::DRIVE_INFO> for a drive with one head and 400 KB.
DRIVE_OF_400_KB = 2

.if FDHD_ROM
;; The low byte of <DiskControl::DRIVE_INFO> for a SuperDrive on a SWIM.
DRIVE_OF_1440_KB = 4
.endif

.if FDHD_ROM = 0
;; The control call <DiskControl::MEDIA_ICON> of a disk drive.
;; In: a0 = the request, an <IoParam>
.proc GetMediaIcon
    bsr FindDescription
    bne DriveInfoGiven
    move.w [a3],d0
    lea [DriveDescriptions,pc],a3
    add.l a3,d0
    bra GiveDriveInfo
.endproc

;; The control call <DiskControl::ICON> of a disk drive.
;; In: a0 = the request, an <IoParam>
.proc GetDriveIcon
    bsr FindDescription
    bne DriveInfoGiven
    move.w [DriveDescription::ICON,a3],d0
    lea [DriveDescriptions,pc],a3
    add.l a3,d0
    bra GiveDriveInfo
.endproc

;; The control call <DiskControl::DRIVE_INFO>.
;; In: a0 = the request, an <IoParam>
.proc GetDriveInfo
    bsr FindDescription
    bne DriveInfoGiven
    move.w [DriveDescription::INFO,a3],d0
    cmpi.w #FIRST_HARD_DISK,[DiskVariable::DRIVE,a1]
    bge GiveDriveInfo
    tst.b [DriveRecord::OWN_SPEED,a1,d1.w]
    bmi GiveDriveInfo
    move.b #DRIVE_OF_400_KB,d0
    nop
.endproc

;; Ends one of the three calls with its result.
;; In: d0 = the result, a long, a0 = the request, an <IoParam>
GiveDriveInfo:
    move.l d0,[IoParam::CONTROL_PARAMETERS,a0]
    moveq #0,d0

;; Ends one of the three calls.
;; In: d0 = 0, or the error, a word
DriveInfoGiven:
    bra.w EndDiskCall::End

;; Finds a drive's description.
;; Out: a3 = its entry in <DriveDescriptions>, d0 = 0, or <ERROR_STATUS> if there is no such drive, zero = set for 0,
;;   a1 = <DiskVariables>, d1 = the drive's record in them, a word
;; Keeps: d2-d7, a0, a2, a4-a7
.proc FindDescription
    bsr.w PointToDrive::Record
    move.w [DiskVariable::DRIVE,a1],d0
    beq.w NoDrive
    cmpi.w #LAST_DRIVE_NUMBER,d0
    bgt NoDrive
    tst.b [DriveRecord::INSTALLED,a1,d1.w]
    bmi NoDrive
    lsl.w #1,d0
    lea [DiskVariable::DRIVES,a1],a3
    move.w [0,a3,d0.w],d0
    subq.w #1,d0

    ; By six bytes.
    lsl.w #1,d0
    movea.w d0,a3
    lsl.w #1,d0
    add.w a3,d0
    lea [DriveDescriptions,pc],a3
    adda.w d0,a3
    moveq #0,d0
    rts
    NoDrive:
    moveq #ERROR_STATUS,d0
    rts
.endproc
.endif

;; A disk's icon, 32 lines of 32 points, its mask, and an empty string.
FloppyIcon:
    ; The icon.
    .dbyt $7FFF, $FFF8, $8100, $0104, $8100, $7102, $8100, $8901
    .dbyt $8100, $8901, $8100, $8901, $8100, $8901, $8100, $8901
    .dbyt $8100, $7101, $8100, $0101, $80FF, $FE01, $8000, $0001
    .dbyt $8000, $0001, $8000, $0001, $8000, $0001, $8000, $0001
    .dbyt $8000, $0001, $8000, $0001, $87FF, $FFE1, $8800, $0011
    .dbyt $8800, $0011, $8800, $0011, $8800, $0011, $8800, $0011
    .dbyt $8800, $0011, $8800, $0011, $8800, $0011, $8800, $0011
    .dbyt $8800, $0011, $8800, $0011, $8800, $0011, $7FFF, $FFFE
    ; The mask.
    .dbyt $7FFF, $FFF8, $FFFF, $FFFC, $FFFF, $FFFE, $FFFF, $FFFF
    .dbyt $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF
    .dbyt $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF
    .dbyt $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF
    .dbyt $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF
    .dbyt $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF
    .dbyt $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF
    .dbyt $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $7FFF, $FFFE
    .dbyt 0 ; an empty string

;; The icon of the drive at the connector, in the same way: a Macintosh with an arrow at the drive beside it.
OuterDriveIcon:
    ; The icon.
    .dbyt $0000, $0000, $0000, $0000, $0000, $0000, $0000, $0000
    .dbyt $0000, $0000, $0000, $0000, $7FFF, $8000, $8000, $4000
    .dbyt $9FFE, $4000, $A001, $4000, $A001, $4000, $A001, $4000
    .dbyt $A001, $4000, $A001, $4000, $A001, $4040, $A001, $4040
    .dbyt $A001, $4040, $9FFE, $4040, $8000, $41F0, $8000, $40E0
    .dbyt $8000, $4040, $80FE, $4000, $8000, $5FFF, $8000, $5001
    .dbyt $8000, $5001, $8000, $53F9, $7FFF, $9001, $4000, $9001
    .dbyt $7FFF, $9FFF, $0000, $0000, $0000, $0000, $0000, $0000
    ; The mask.
    .dbyt $0000, $0000, $0000, $0000, $0000, $0000, $0000, $0000
    .dbyt $0000, $0000, $0000, $0000, $7FFF, $8000, $FFFF, $C000
    .dbyt $FFFF, $C000, $FFFF, $C000, $FFFF, $C000, $FFFF, $C000
    .dbyt $FFFF, $C000, $FFFF, $C000, $FFFF, $C000, $FFFF, $C000
    .dbyt $FFFF, $C000, $FFFF, $C000, $FFFF, $C000, $FFFF, $C000
    .dbyt $FFFF, $C000, $FFFF, $C000, $FFFF, $DFFF, $FFFF, $DFFF
    .dbyt $FFFF, $DFFF, $FFFF, $DFFF, $7FFF, $9FFF, $7FFF, $9FFF
    .dbyt $7FFF, $9FFF, $0000, $0000, $0000, $0000, $0000, $0000
    .dbyt 0 ; an empty string

;; The icon of the lower drive inside: a Macintosh with an arrow at the lower slot.
LowerDriveIcon:
    ; The icon.
    .dbyt $0000, $0000, $07FF, $FFE0, $0800, $0010, $0800, $0010
    .dbyt $08FF, $FF10, $0900, $0090, $0955, $5090, $0900, $0090
    .dbyt $0955, $0090, $0900, $0090, $0950, $0090, $0900, $0090
    .dbyt $0950, $0090, $0900, $0090, $0954, $0090, $0900, $0090
    .dbyt $0900, $0090, $08FF, $FF10, $0800, $0010, $0800, $0010
    .dbyt $0800, $FF10, $0810, $0010, $0818, $0010, $08FC, $FF10
    .dbyt $0818, $0010, $0810, $0010, $0800, $0010, $07FF, $FFE0
    .dbyt $0400, $0020, $0400, $0020, $0400, $0020, $03FF, $FFC0
    ; The mask.
    .dbyt $0000, $0000, $07FF, $FFE0, $0FFF, $FFF0, $0FFF, $FFF0
    .dbyt $0FFF, $FFF0, $0FFF, $FFF0, $0FFF, $FFF0, $0FFF, $FFF0
    .dbyt $0FFF, $FFF0, $0FFF, $FFF0, $0FFF, $FFF0, $0FFF, $FFF0
    .dbyt $0FFF, $FFF0, $0FFF, $FFF0, $0FFF, $FFF0, $0FFF, $FFF0
    .dbyt $0FFF, $FFF0, $0FFF, $FFF0, $0FFF, $FFF0, $0FFF, $FFF0
    .dbyt $0FFF, $FFF0, $0FFF, $FFF0, $0FFF, $FFF0, $0FFF, $FFF0
    .dbyt $0FFF, $FFF0, $0FFF, $FFF0, $0FFF, $FFF0, $07FF, $FFE0
    .dbyt $07FF, $FFE0, $07FF, $FFE0, $07FF, $FFE0, $03FF, $FFC0
    .dbyt 0 ; an empty string

;; The icon of the upper drive inside: a Macintosh with an arrow at the upper slot.
UpperDriveIcon:
    ; The icon.
    .dbyt $0000, $0000, $07FF, $FFE0, $0800, $0010, $0800, $0010
    .dbyt $08FF, $FF10, $0900, $0090, $0955, $5090, $0900, $0090
    .dbyt $0955, $0090, $0900, $0090, $0950, $0090, $0900, $0090
    .dbyt $0950, $0090, $0900, $0090, $0954, $0090, $0900, $0090
    .dbyt $0900, $0090, $08FF, $FF10, $0800, $0010, $0810, $0010
    .dbyt $0818, $0010, $08FC, $FF10, $0818, $0010, $0810, $0010
    .dbyt $0800, $FF10, $0800, $0010, $0800, $0010, $07FF, $FFE0
    .dbyt $0400, $0020, $0400, $0020, $0400, $0020, $03FF, $FFC0
    ; The mask.
    .dbyt $0000, $0000, $07FF, $FFE0, $0FFF, $FFF0, $0FFF, $FFF0
    .dbyt $0FFF, $FFF0, $0FFF, $FFF0, $0FFF, $FFF0, $0FFF, $FFF0
    .dbyt $0FFF, $FFF0, $0FFF, $FFF0, $0FFF, $FFF0, $0FFF, $FFF0
    .dbyt $0FFF, $FFF0, $0FFF, $FFF0, $0FFF, $FFF0, $0FFF, $FFF0
    .dbyt $0FFF, $FFF0, $0FFF, $FFF0, $0FFF, $FFF0, $0FFF, $FFF0
    .dbyt $0FFF, $FFF0, $0FFF, $FFF0, $0FFF, $FFF0, $0FFF, $FFF0
    .dbyt $0FFF, $FFF0, $0FFF, $FFF0, $0FFF, $FFF0, $07FF, $FFE0
    .dbyt $07FF, $FFE0, $07FF, $FFE0, $07FF, $FFE0, $03FF, $FFC0
    .dbyt 0 ; an empty string

.if CLASSIC_ROM
;; The icon of the Macintosh Classic's drive: a Macintosh with an arrow at the slot, lower than <UpperDriveIcon>'s.
ClassicDriveIcon:
    ; The icon.
    .dbyt $0000, $0000, $07FF, $FFE0, $0800, $0010, $0800, $0010
    .dbyt $08FF, $FF10, $0900, $0090, $0955, $5090, $0900, $0090
    .dbyt $0955, $0090, $0900, $0090, $0950, $0090, $0900, $0090
    .dbyt $0950, $0090, $0900, $0090, $0954, $0090, $0900, $0090
    .dbyt $0900, $0090, $08FF, $FF10, $0800, $0010, $0800, $0010
    .dbyt $0810, $0010, $0818, $0010, $08FC, $FF10, $0818, $0010
    .dbyt $0810, $0010, $0800, $0010, $0800, $0010, $07FF, $FFE0
    .dbyt $0400, $0020, $0400, $0020, $0400, $0020, $03FF, $FFC0
    ; The mask.
    .dbyt $0000, $0000, $07FF, $FFE0, $0FFF, $FFF0, $0FFF, $FFF0
    .dbyt $0FFF, $FFF0, $0FFF, $FFF0, $0FFF, $FFF0, $0FFF, $FFF0
    .dbyt $0FFF, $FFF0, $0FFF, $FFF0, $0FFF, $FFF0, $0FFF, $FFF0
    .dbyt $0FFF, $FFF0, $0FFF, $FFF0, $0FFF, $FFF0, $0FFF, $FFF0
    .dbyt $0FFF, $FFF0, $0FFF, $FFF0, $0FFF, $FFF0, $0FFF, $FFF0
    .dbyt $0FFF, $FFF0, $0FFF, $FFF0, $0FFF, $FFF0, $0FFF, $FFF0
    .dbyt $0FFF, $FFF0, $0FFF, $FFF0, $0FFF, $FFF0, $07FF, $FFE0
    .dbyt $07FF, $FFE0, $07FF, $FFE0, $07FF, $FFE0, $03FF, $FFC0
    .dbyt 0 ; an empty string
.endif

.if FDHD_ROM
;; The control call <DiskControl::MEDIA_ICON> of a disk drive.
;; In: a0 = the request, an <IoParam>, a1 = <DiskVariables>, d1 = the drive's record in them, a word, d0 = 0, or an
;;   error to end with, a word, and zero = set for 0
.proc GetMediaIcon
    bne DriveInfoGiven
    bsr FindDescription
    move.w [a3],d0
    movea.l [DiskVariable::ICONS,a1],a3
    bclr #0,d0
    beq PlaceKnown
    lea [DriveDescriptions,pc],a3
    PlaceKnown:
    add.l a3,d0
    bra GiveDriveInfo
.endproc

;; The control call <DiskControl::ICON> of a disk drive, as <GetMediaIcon> does it.
.proc GetDriveIcon
    bne DriveInfoGiven
    bsr FindDescription
    move.w [DriveDescription::ICON,a3],d0
    movea.l [DiskVariable::ICONS,a1],a3
    bclr #0,d0
    beq PlaceKnown
    lea [DriveDescriptions,pc],a3
    PlaceKnown:
    add.l a3,d0
    bra GiveDriveInfo
.endproc

;; The control call <DiskControl::DRIVE_INFO>.
;; In: a0 = the request, an <IoParam>, a1 = <DiskVariables>, d1 = the drive's record in them, a word, d0 = 0, or an
;;   error to end with, a word, and zero = set for 0
.proc GetDriveInfo
    bne DriveInfoGiven
    bsr FindDescription
    move.w [DriveDescription::INFO,a3],d0
    cmpi.w #FIRST_HARD_DISK,[DiskVariable::DRIVE,a1]
    bge GiveDriveInfo
    tst.b [DriveRecord::OWN_SPEED,a1,d1.w]
    bmi NotOld
    move.b #DRIVE_OF_400_KB,d0
    bra GiveDriveInfo
    NotOld:
    tst.b [DriveRecord::SUPER_DRIVE,a1,d1.w]
    bpl GiveDriveInfo
    move.b #DRIVE_OF_1440_KB,d0
.endproc

;; Ends one of the three calls with its result.
;; In: d0 = the result, a long, a0 = the request, an <IoParam>
GiveDriveInfo:
    move.l d0,[IoParam::CONTROL_PARAMETERS,a0]
    moveq #0,d0

;; Ends one of the three calls.
;; In: d0 = 0, or the error, a word
DriveInfoGiven:
    bra.w EndIconCall

;; Finds a drive's description.
;; In: a1 = <DiskVariables>
;; Out: a3 = its entry in the table at <DiskVariable::ICONS>, d0 = its place there, a word
;; Keeps: d1-d7, a0-a2, a4-a7
.proc FindDescription
    move.w [DiskVariable::DRIVE,a1],d0
    add.w d0,d0
    lea [DiskVariable::DRIVES,a1],a3
    move.w [0,a3,d0.w],d0
    subq.w #1,d0

    ; By six bytes.
    add.w d0,d0
    movea.w d0,a3
    add.w d0,d0
    add.w a3,d0
    movea.l [DiskVariable::ICONS,a1],a3
    adda.w d0,a3
    rts
.endproc

;; Sets <DiskVariable::ICONS> to the ROM's icons.
;; In: a0 = <DiskVariables>
;; Out: a2 = changed
;; Keeps: d0-d7, a0-a1, a3-a7
.proc SetIcons
    lea [DriveDescriptions,pc],a2
    .if CLASSIC_ROM
    cmpi.b #CLASSIC_BOX,[BoxFlag].w
    bne DescriptionsKnown
    lea [ClassicDriveDescriptions,pc],a2
    DescriptionsKnown:
    .endif
    move.l a2,[DiskVariable::ICONS,a0]
    rts
.endproc

;; Ends a call as <EndDiskCall::End> does, in the driver's first part.
EndIconCall:
    jmp [FirstPart::EndDiskCall].l
.endif
