; retrocore: style=strict
; DISKSTUF1: the console's line input and one-character output, reading an `EXEC` file's lines, and the values
; the file routines share. RecordFiles.asm has the rest of Apple's file.
;
; Each definition keeps the name Apple's Business BASIC 1.3 listing gives it in its `Also:` (BB13).

; ---------------------------------------------------------------------------------------------------------------------
; Character I/O
; ---------------------------------------------------------------------------------------------------------------------

;; The most characters a line read asks SOS for; a line this long is cancelled.
;; Also: INALLWD (BB13)
READ_LINE_LIMIT = 255

.if VERSION < 123

;; Ends the statement with SOS's error, for <ReadLine>, <WriteConsoleCharacter> and, in 1.0 and 1.1,
;; <Console::Initialize>.
.proc ReadLineFailed
    jmp ReportSosError
.endproc
.endif

;; Prints a prompt, then reads a line into <InputBuffer> from the console or, while `EXEC` runs, from the `EXEC` file.
;;
;; Control-C is turned off for the read (<Console::AttentionOff>) and on again after it. A line that fills all
;; <READ_LINE_LIMIT> characters is cancelled: BASIC prints a backslash, moves to a new line and asks again. Otherwise it
;; clears the rest of the screen line and moves the cursor to the next one. When the `EXEC` file runs out, it is closed
;; and the line comes from the console instead.
;; In: X = the prompt character, 0 for none
;; Out: X = the index of the line's last character, its carriage return, in <InputBuffer>
;; Uses: A, Y, Temporary, TerminalPosition
;; Entry:
;;   FromConsole = reads the line, with the prompt already printed; <Files::ReadExecLine> comes back here
;;   CheckLength = takes the line SOS has read; <Files::ReadExecLine> comes back here with the `EXEC` file's line
;; See: <InputLine>, <WriteConsoleCharacter>, <Files::CloseExecFile>
;; Also: INPUTLIN (BB13)
.proc ReadLine
    ;; The character that marks a cancelled line.
    BACKSLASH = $5C
    ;; The console's control code that clears from the cursor to the end of the line.
    CLEAR_TO_LINE_END = 31
    txa
    sta Temporary                           ; the prompt, for a second try
    beq FromConsole
    jsr WriteConsoleCharacter

    ;; Reads the line from the console, or from the `EXEC` file while one is open.
    ;; Also: ILM (BB13)
    FromConsole:
    ldx ExecFile
    bne Files::ReadExecLine                 ; `EXEC` is running
    jsr Console::AttentionOff
    brk                                     ; SOS's READ, from the console
    .byte SOS_READ
    .word Console::LineParameters
.if VERSION < 123
    bne ReadLineFailed
.else
    bne Files::CloseExecFile::ToReportSosError
.endif
    .if VERSION >= 110
    sta TerminalPosition                    ; A = 0: the cursor is back at the left
    .endif
    jsr Console::AttentionOn

    ;; Cancels a line that filled the whole read, or finishes it.
    ;; Also: IL4 (BB13)
    CheckLength:
    ldx Console::LineLength
    lda #BACKSLASH                          ; should the line be cancelled
    cpx #READ_LINE_LIMIT
    dex                                     ; the index of the last character
    bcc ClearRestOfLine
    jsr WriteConsoleCharacter
    ldx Temporary
    jsr PrintNewline
    jmp ReadLine

    ;; Clears the rest of the screen line and starts the next: the control code, a carriage return and a line feed.
    ;; Also: CLR2EOL (BB13)
    ClearRestOfLine:
    lda #CLEAR_TO_LINE_END
    jsr WriteConsoleCharacter
    .if VERSION = 100
    jmp PrintNewline
    .else
    lda #CHARACTER_RETURN
    jsr WriteConsoleCharacter
    lda #CHARACTER_LINE_FEED
    ; Falls into WriteConsoleCharacter.
    .endif
.endproc

;; Writes one character to the console with SOS's `WRITE`, ending the statement if the write fails.
;; In: A = the character
;; Out: A = the character
;; See: <Console::CharacterParameters>, <Console::Character>
;; Also: PRNACHAR (BB13)
.proc WriteConsoleCharacter
    ;; The count of `WRITE`'s parameters.
    WRITE_PARAMETERS = 3

    sta Console::Character
    lda #WRITE_PARAMETERS
    sta Console::CharacterParameters
    brk                                     ; SOS's WRITE
    .byte SOS_WRITE
    .word Console::CharacterParameters
.if VERSION < 123
    bne ReadLineFailed
.else
    bne Files::CloseExecFile::ToReportSosError
.endif
    lda Console::Character
    rts
.endproc

;; The shared file machinery: finding a file's control block from its number, opening, the record buffer and its
;; items, reading and writing records, and loading and saving programs.
;;
;; BASIC keeps a control block of <FILE_CONTROL_BLOCK_SIZE> bytes in <FileControlBlocks> for each of its files, 1 to 10.
;; A data file is read and written a record at a time, through a buffer SOS gives it; a text file is read and written a
;; line at a time, through SOS's new-line mode.
.scope Files

;; <OutputFileNumber>'s value while output goes to the console: no file.
FILE_CONSOLE = $FF

;; The bits of a control block's <FileControlBlock::TYPE_AND_ACCESS> that hold the file's type.
TYPE_MASK = $0F

;; The bits of a control block's <FileControlBlock::TYPE_AND_ACCESS> that hold the access `OPEN` asked for; none (in
;; 1.0, both reading and writing) means any access.
ACCESS_MASK = $F0

;; <FileControlBlock::TYPE_AND_ACCESS>'s bit for a file opened `AS INPUT`, to read only.
ACCESS_READ = $10

;; <FileControlBlock::TYPE_AND_ACCESS>'s bit for a file opened `AS OUTPUT` or `AS EXTENSION`, to write only.
ACCESS_WRITE = $20

;; <FileControlBlock::TYPE_AND_ACCESS>'s bit for a file opened `AS EXTENSION`, at its end.
ACCESS_END = $40

;; <FileControlBlock::FLAGS>'s bit for a record buffer changed and not yet written.
FLAG_CHANGED = $80

;; <FileControlBlock::FLAGS>'s bit for an open not yet complete: the first read or write decides whether the file holds
;; text or data.
FLAG_OPENING = $40

;; The segment number <FileControlBlock::SEGMENT> holds for a text file, which has no buffer; a catalog's is 0.
TEXT_SEGMENT = $FF

;; The size of a file position (a mark or an end of file) in bytes.
POSITION_SIZE = 4

;; SOS's `OPEN` access, in <SosCalls::OpenAccess>: whatever the file allows.
OPEN_ANY = 0

;; SOS's `OPEN` access: to read only.
OPEN_READ = 1

;; SOS's `OPEN` access: to write only.
OPEN_WRITE = 2

;; SOS's `OPEN` access: to read and write.
OPEN_READ_WRITE = 3

;; The storage type SOS's `CREATE` takes for an ordinary file.
STORAGE_FILE = 0

;; The storage type of a subdirectory.
STORAGE_SUBDIRECTORY = $0D

;; The storage type of a volume's directory.
STORAGE_VOLUME = $0F

;; The file type of a directory, which `CREATE`'s `CATALOG` makes.
FILE_TYPE_DIRECTORY = 15

;; The record length of a file that doesn't give one.
DEFAULT_RECORD_LENGTH = 512

;; The shortest record length `CREATE` and `OPEN` accept.
MINIMUM_RECORD_LENGTH = 3

;; A file's SOS access when it is locked: read only.
FILE_ACCESS_LOCKED = $01

;; A file's SOS access when it is unlocked: read, write, rename and destroy.
FILE_ACCESS_UNLOCKED = $C3

;; SOS's error for a memory segment it can't give.
SOS_ERROR_SEGMENT_DENIED = $E1

;; Reads a line from the `EXEC` file through <Console::LineParameters>, putting the console's reference number back
;; afterwards.
;;
;; When the read fails, the file is closed (<CloseExecFile>). At the end of the file the line is then read from the
;; console; any other error ends the statement.
;; In: X = the `EXEC` file's reference number, from <ExecFile>
;; Also: DSEXEC (BB13)
.proc ReadExecLine
    ldy Console::LineParameters+1           ; the console's reference number
    stx Console::LineParameters+1
    brk                                     ; SOS's READ, from the `EXEC` file
    .byte SOS_READ
    .word Console::LineParameters
    sty Console::LineParameters+1
    beq ReadLine::CheckLength
    .if VERSION >= 110
    jsr CloseExecFile
    beq ReadLine::FromConsole               ; always: CloseExecFile returns only at the end of the file
    .endif
    ; In 1.0, falls into CloseExecFile, which goes on to the console.
.endproc

;; Closes the `EXEC` file and stops `EXEC`, then ends the statement with the error that stopped it unless it was the
;; end of the file.
;;
;; In 1.0 it goes back to <ReadLine::FromConsole> after the end of the file.
;; In: X = the `EXEC` file's reference number, A = the SOS error code
;; Out: zero = set (the error was the end of the file)
;; Entry:
;;   ToReportSosError = ends the statement with the SOS error in A; the console's read and write branch here, except
;;   before 1.23, where <Console::Initialize> does
;; See: <ExecFile>, <CloseSosFile>
;; Also: EXCCLS (BB13)
.proc CloseExecFile
    stx SosCalls::Reference
    pha
    lda #0
    sta ExecFile
    jsr CloseSosFile
    pla
    cmp #SOS_ERROR_END_OF_FILE
    .if VERSION = 100
    beq ReadLine::FromConsole
    .else
    beq Return
    .endif

    ;; Ends the statement with the SOS error in A.
    ;; Also: FUK1 (BB13)
    ToReportSosError:
    jmp ReportSosError
    .if VERSION >= 110
    Return:
    rts
    .endif
.endproc

.endscope
