; retrocore: style=strict

;; The reports that 48 BASIC doesn't have, and the message at the start.

;; Where the texts of the <EditorError> reports are.
ReportTexts:
    .word MergeErrorText, WrongFileTypeText, CodeErrorText, TooManyBracketsText, FileExistsText, InvalidNameText
    .word NoFileText, NoFileText, InvalidDeviceText, InvalidBaudRateText, InvalidNoteText, NumberTooBigText
    .word NoteOutOfRangeText, OutOfRangeText, TooManyTiedNotesText
    .word CopyrightText                 ; for the error that PLAY makes with more than eight strings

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

;; The message at the start.
CopyrightText:
    .if MODEL = MODEL_PLUS2
    .byte $7F, "1986, "                 ; the copyright sign
    .byte $7F, "1982 Amstrad Consumer", Control::ENTER
    Word "              Electronics plc"
    .else
    .byte $7F                           ; the copyright sign
    Word " 1986 Sinclair Research Ltd"
    .endif
