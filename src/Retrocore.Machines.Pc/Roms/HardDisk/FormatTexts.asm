; retrocore: style=strict

;; What the formatting program shows, up to a $.

ConfirmText:
    .byte $0D, $0A
    .byte "Press ", '"', 'y', '"', " to begin formatting drive $"

TitleText:
    .byte $0D, $0A
    .byte "IDE Superbios Rev. 2.0 (C) Copyright Western Digital Corp. 1989", $0D, $0A
    .byte $0A
    .byte "Current Drive is $"

DriveText:
    .byte ":, Select new Drive or RETURN for current.", $0D, $0A, '$'

InterleaveText:
    .byte $0D, $0A
    .byte "Current Interleave is $"

NewInterleaveText:
    .byte ", Select new Interleave or RETURN for current.", $0D, $0A, '$'

OwnParametersText:
    .byte $0D, $0A
    .byte "Are you dynamically configuring the drive - answer Y/N $"

ParametersText:
    .byte $0D, $0A
    .byte "Key in disk characteristics as follows:ccc h rrr ppp ee o", $0D, $0A
    .byte "where", $0D, $0A
    .byte "ccc = total number of cylinders (1-4 digits)", $0D, $0A
    .byte "h = number of heads (1-2 digits)", $0D, $0A
    .byte "rrr = starting reduced write cylinder (1-4 digits)", $0D, $0A
    .byte "ppp = write precomp cylinder (1-4 digits)", $0D, $0A
    .byte "ee = max correctable error burst length (1-2 digits)", $0D, $0A
    .byte "     range = 5 to 11 bits, default = 11 bits", $0D, $0A
    .byte " o = CCB option byte, step rate select (1 hex digit)", $0D, $0A
    .byte "     range = 0 to 7, default = 5", $0D, $0A
    .byte "     refer to controller and drive specification for step rates", $0D, $0A, '$'

SplitText:
    .byte $0D, $0A
    .byte "Are you virtually configuring the drive - answer Y/N $"

PartsText:
    .byte $0D, $0A
    .byte "Key in cylinder number for virtual drive split as vvvv ...", $0D, $0A
    .byte "where vvvv = number of cylinders for drive C: (1-4 digits)", $0D, $0A, '$'

FormattingText:
    .byte $0D, $0A
    .byte "Formatting . . .", $0D, $0A, '$'

;; Why a track is bad, for bits 0 to 3 of its first byte in the list. A text here has its length first. The user's
;; tracks are of kind 0, and this version gives no other.
Reasons:
    .word UserText-ROM_BASE, UncorrectableText-ROM_BASE, NoDataText-ROM_BASE
    .word BadSectorText-ROM_BASE, NoIdText-ROM_BASE, UnreadableText-ROM_BASE
    .word BadTrackText-ROM_BASE, ProgramText-ROM_BASE, CorrectableText-ROM_BASE
    .word BadTrackText-ROM_BASE

CorrectableText:
    .byte 21, "CORRECTABLE ECC ERROR"

BadSectorText:
    .byte 21, "FLAGGED AS BAD SECTOR"

BadTrackText:
    .byte 20, "FLAGGED AS BAD TRACK"

NoIdText:
    .byte 16, "MISSING ID FIELD"

NoDataText:
    .byte 22, "MISSING DATA ADDR MARK"

ProgramText:
    .byte 13, "PROGRAM ERROR"

UncorrectableText:
    .byte 23, "UNCORRECTABLE ECC ERROR"

UnreadableText:
    .byte 16, "UNREADABLE TRACK"

UserText:
    .byte 13, "USER-SUPPLIED"

NewLineText:
    .byte $0D, $0A, '$'

SplitProblem:
    .byte ": Aggregate virtual size exceeds disk cylinder size", $0D, $0A, '$'

DriveProblem:
    .byte ": Invalid drive", $0D, $0A, '$'

PartsProblem:
    .byte ": Too many virtual drives", $0D, $0A, '$'

InterleaveProblem16:
    .byte ": Interleave factor must be 1 - 16", $0D, $0A, '$'

InterleaveProblem25:
    .byte ": Interleave factor must be 1 - 25", $0D, $0A, '$'

StepRateProblem:
    .byte ": Invalid CCB option value", $0D, $0A, '$'

CharacterProblem:
    .byte ": Illegal character", $0D, $0A, '$'

ErrorLengthProblem:
    .byte ": Error burst length must be 5 or 11", $0D, $0A, '$'

SectorProblem:
    .byte ": Sector number must be 1-17", $0D, $0A, '$'

CylinderProblem:
    .byte ": Cylinder size exceeds maximum", $0D, $0A, '$'

HeadProblem:
    .byte ": Number of heads exceeds maximum", $0D, $0A, '$'

PoolProblem:
    .byte " : pool size exceeds maximum", $0D, $0A, '$'

BadTracksText:
    .byte $0D, $0A
    .byte "Do you want to format bad tracks - answer Y/N $"

TrackListText:
    .byte $0D, $0A
    .byte "Key in bad track list as follows: ccc h ...", $0D, $0A
    .byte "where ", $0D, $0A
    .byte "ccc = bad track cylinder no (1-4 digits)", $0D, $0A
    .byte "h = bad track head number (1-2 digits)", $0D, $0A, '$'

MapText:
    .byte $0D, $0A
    .byte "                               BAD TRACK MAP", $0D, $0A
    .byte "TRACK ADDR          PROBLEM          TRACK ADDR          PROBLEM          ", $0D, $0A, '$'

NoErrorsText:
    .byte $0D, $0A
    .byte "The surface analysis processor detected no disk errors", $0D, $0A, '$'

NoRoomText:
    .byte $0D, $0A
    .byte "Dynamic memory space exhausted - cannot complete surface analysis", $0D, $0A, '$'

;; Nothing uses this.
TooManyErrorsText:
    .byte $0D, $0A
    .byte "Too many disk errors - cannot complete alt track/sector assignments", $0D, $0A, '$'

ScreenFullText:
    .byte $0D, $0A
    .byte " Screen full - hit any key to continue", $0D, $0A, '$'

MoreText:
    .byte $0D, $0A
    .byte "More ? Y/N $"

WithInterleaveText:
    .byte " with interleave $"

SuccessText:
    .byte $0D, $0A
    .byte "Format Successful$"

RestartText:
    .byte $0D, $0A
    .byte $0A
    .byte "System will now restart", $0D, $0A
    .byte $0A
    .byte 7, "Insert DOS diskette in drive A:", $0D, $0A
    .byte "Press any key when ready.  $"

ErrorText:
    .byte $0D, $0A
    .byte "Error---completion code $"

NothingDoneText:
    .byte $0D, $0A
    .byte "Nothing Done Exit$"

    .res $C9FA3-*
    .res $C9FFF-*, $FF

;; Makes the sum of all bytes 0.
Checksum:
    .byte $07
