; retrocore: style=strict

;; The reports that 48 BASIC doesn't have, in the +2A's and +3's ROM 1.

;; Where the texts of the <EditorError> and <DiskError> reports are.
ReportTexts:
    .word MergeErrorText, WrongFileTypeText, CodeErrorText, TooManyBracketsText, FileExistsText, InvalidNameText
    .word NoFileText, NoFileText, InvalidDeviceText, InvalidBaudRateText, InvalidNoteText, NumberTooBigText
    .word NoteOutOfRangeText, OutOfRangeText, TooManyTiedNotesText
    .word BadNameText, BadNameText, BadParametersText, NoDriveText, DiskNoFileText, DiskFileExistsText
    .word EndOfFileText, DiskFullText, DirectoryFullText, ReadOnlyFileText, NotOpenText, FileInUseText
    .word OtherDriveText, MissingExtentText, UncachedText, FileTooBigText, NotBootableText, DriveInUseText
    .word NotReadyText, WriteProtectedText, SeekFailText, CrcErrorText, NoDataText, NoAddressMarkText
    .word UnknownFormatText, UnknownErrorText, DiskChangedText, UnsuitableMediaText, BadAttributeText
    .word TapeCopyText, WildDestinationText, NeedsDriveText, NoDriveBText, NoFormatText, NeedsAOrBText
    .word BadDriveText, CodeLengthText

;; The report a.
MergeErrorText:
    Word "MERGE error"

;; The report b.
WrongFileTypeText:
    Word "Wrong file type"

;; The report c.
CodeErrorText:
    Word "CODE error"

;; The report d.
TooManyBracketsText:
    Word "Too many brackets"

;; The report e.
FileExistsText:
    Word "File already exists"

;; The report f.
InvalidNameText:
    Word "Invalid name"

;; The reports g and h.
NoFileText:
    Word "File does not exist"

;; The report i.
InvalidDeviceText:
    Word "Invalid device"

;; The report j.
InvalidBaudRateText:
    Word "Invalid baud rate"

;; The report k.
InvalidNoteText:
    Word "Invalid note name"

;; The report l.
NumberTooBigText:
    Word "Number too big"

;; The report m.
NoteOutOfRangeText:
    Word "Note out of range"

;; The report n.
OutOfRangeText:
    Word "Out of range"

;; The report o.
TooManyTiedNotesText:
    Word "Too many tied notes"

;; The text for <DiskError::BAD_NAME>.
BadNameText:
    Word "Bad filename"

;; The text for <DiskError::BAD_PARAMETERS>.
BadParametersText:
    Word "Bad parameters"

;; The text for <DiskError::NO_DRIVE>.
NoDriveText:
    Word "Drive not found"

;; The text for <DiskError::NO_FILE>.
DiskNoFileText:
    Word "File not found"

;; The text for <DiskError::FILE_EXISTS>.
DiskFileExistsText:
    Word "File already exists"

;; The text for <DiskError::END_OF_FILE>.
EndOfFileText:
    Word "End of file found"

;; The text for <DiskError::DISK_FULL>.
DiskFullText:
    Word "Disk full"

;; The text for <DiskError::DIRECTORY_FULL>.
DirectoryFullText:
    Word "Directory full"

;; The text for <DiskError::READ_ONLY_FILE>.
ReadOnlyFileText:
    Word "File is read only"

;; The text for <DiskError::NOT_OPEN>.
NotOpenText:
    Word "File not open"

;; The text for <DiskError::FILE_IN_USE>.
FileInUseText:
    Word "File already in use"

;; The text for <DiskError::OTHER_DRIVE>.
OtherDriveText:
    Word "No rename between drives"

;; The text for <DiskError::MISSING_EXTENT>.
MissingExtentText:
    Word "Missing extent"

;; The text for <DiskError::UNCACHED>.
UncachedText:
    Word "Uncached"

;; The text for <DiskError::FILE_TOO_BIG>.
FileTooBigText:
    Word "File too big"

;; The text for <DiskError::NOT_BOOTABLE>.
NotBootableText:
    Word "Disk is not bootable"

;; The text for <DiskError::DRIVE_IN_USE>.
DriveInUseText:
    Word "Drive in use"

;; The text for <DiskError::NOT_READY>.
NotReadyText:
    Word "Drive not ready"

;; The text for <DiskError::WRITE_PROTECTED>.
WriteProtectedText:
    Word "Disk is write protected"

;; The text for <DiskError::SEEK_FAIL>.
SeekFailText:
    Word "Seek fail"

;; The text for <DiskError::CRC_ERROR>.
CrcErrorText:
    Word "CRC data error"

;; The text for <DiskError::NO_DATA>.
NoDataText:
    Word "No data"

;; The text for <DiskError::NO_ADDRESS_MARK>.
NoAddressMarkText:
    Word "Missing address mark"

;; The text for <DiskError::UNKNOWN_FORMAT>.
UnknownFormatText:
    Word "Unrecognised disk format"

;; The text for <DiskError::UNKNOWN_ERROR>.
UnknownErrorText:
    Word "Unknown disk error"

;; The text for <DiskError::DISK_CHANGED>.
DiskChangedText:
    Word "Disk has been changed"

;; The text for <DiskError::UNSUITABLE_MEDIA>.
UnsuitableMediaText:
    Word "Unsuitable media"

;; The text for <DiskError::BAD_ATTRIBUTE>.
BadAttributeText:
    Word "Invalid attribute"

;; The text for <DiskError::TAPE_COPY>.
TapeCopyText:
    Word "Cannot copy to/from tape"

;; The text for <DiskError::WILD_DESTINATION>.
WildDestinationText:
    Word "Destination cannot be wild"

;; The text for <DiskError::NEEDS_DRIVE>.
NeedsDriveText:
    Word "Destination must be drive"

;; The text for <DiskError::NO_DRIVE_B>.
NoDriveBText:
    Word "Drive B: is not present"

;; The text for <DiskError::NO_FORMAT>.
NoFormatText:
    Word "+2A does not support format"

;; The text for <DiskError::NEEDS_A_OR_B>.
NeedsAOrBText:
    Word "Drive must be A: or B:"

;; The text for <DiskError::BAD_DRIVE>.
BadDriveText:
    Word "Invalid drive"

;; The text for <DiskError::CODE_LENGTH>.
CodeLengthText:
    Word "Code length error"

;; A text that nothing uses.
NeverSeenText:
    Word "You should never see this"

;; Another one.
HelloText:
    .byte "Hello there !"
