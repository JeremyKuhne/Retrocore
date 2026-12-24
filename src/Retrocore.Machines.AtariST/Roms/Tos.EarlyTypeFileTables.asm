; retrocore: style=strict
;; TOS 1.00 AND 1.02: THE DATA OF THE TEXT VIEWER AND OF FORMATTING
;;
;; What Tos.EarlyTypeFile.asm and Tos.EarlyFormatDisk.asm use. The longer texts are in Tos.EarlyDesktopTables.asm.

.if TOS_VERSION < $102

;; The VT52 code that has a line that is too long go on in the next.
WrapLines:
    .byte ESCAPE, "v", 0

;; What <AskForMore> shows below a screen of a file.
MoreText:
    .byte "--MORE--", 0

;; What <ShowLine> shows behind a file.
EndOfFileText:
    .byte "---END OF FILE---", 0

;; The alert for a disk that could not be formatted or copied.
CopyErrorAlert:
    .byte "[3][An error has occurred during|format or copy. Target disk|may be "
    .byte "unusable.][ OK ]", 0, 0

;; The alert for two disks of different kinds.
OtherKindAlert:
    .byte "[3][The source disk is not|the same type as the|destination disk.][ OK ]", 0, 0

;; The alert after a disk has been formatted, with its free bytes.
FormattedAlert:
    .byte "[1][This disk has %L bytes|available to user.][ OK ]", 0
    .res 15, 0 ; unused

.else

;; The VT52 code that clears the line.
ClearLine:
    .byte ESCAPE, "l", 0

;; The VT52 code that has a line that is too long go on in the next.
WrapLines:
    .byte ESCAPE, "v", 0

;; What the order of the first side's sectors is made from: nine words. Each side has the order before it moved on by
;; two places, or by three on a disk with one side.
SectorOrder:
    .dbyt 3, 4, 5, 6, 7, 8, 9, 1, 2

    ; Nothing uses the rest of the ROM up to its last twelve bytes.
    .res $24C, 0

.endif

;; The AES's block, which `os_magic` leads to: where its memory ends and where it starts.
GemBlock:
    Long GEM_MAGIC
    Long GemMemoryEnd
    Long StartGem
