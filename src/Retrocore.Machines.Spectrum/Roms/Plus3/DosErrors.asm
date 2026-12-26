; retrocore: style=strict

;; +3DOS's errors, in A with carry clear. Those below 10 can go away when the user does something about them.
.enum DosError
    NOT_READY = 0           ;; the drive isn't ready
    WRITE_PROTECTED         ;; the disk is write protected
    SEEK_FAIL               ;; the drive didn't find the track
    CRC_ERROR               ;; the data has an error
    NO_DATA                 ;; there is no such sector
    NO_ADDRESS_MARK         ;; there are no sectors: the track has no format
    UNKNOWN_FORMAT          ;; the disk has a format that +3DOS doesn't know
    UNKNOWN_ERROR           ;; another error of the disk controller
    DISK_CHANGED            ;; the disk was changed while a file was open
    UNSUITABLE_MEDIA        ;; the drive can't have this format
    BAD_NAME = 20           ;; the name isn't right
    BAD_PARAMETER           ;; a number isn't right
    NO_DRIVE                ;; there is no such drive
    NO_FILE                 ;; there is no such file
    FILE_EXISTS             ;; there is such a file already
    END_OF_FILE             ;; the file is at its end
    DISK_FULL               ;; the disk has no free block
    DIRECTORY_FULL          ;; the directory has no free entry
    READ_ONLY_FILE          ;; the file has the attribute `P`
    NOT_OPEN                ;; the file isn't open, or not for this
    FILE_IN_USE             ;; the file is open already
    OTHER_DRIVE             ;; a new name can't have another drive
    MISSING_EXTENT          ;; a part of the file isn't in the directory
    UNCACHED                ;; there is no buffer: an error of the program
    FILE_TOO_BIG            ;; the file has more than 8M
    NOT_BOOTABLE            ;; the disk's first sector isn't a program
    DRIVE_IN_USE            ;; a file on the drive is open
.endenum
