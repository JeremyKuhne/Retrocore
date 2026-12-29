; retrocore: style=strict

;; Where the statements for the Microdrives go when they run: each does its work and ends the statement.

;; Runs ERASE.
.proc RunErase
    CALL EraseFile
    JR EndOfRun
.endproc

;; Runs MOVE.
.proc RunMove
    CALL Move
    JR EndOfRun
.endproc

;; Runs CAT.
.proc RunCat
    CALL PrintCatalog
    JR EndOfRun
.endproc

;; Runs FORMAT.
.proc RunFormat
    CALL FormatCartridge
    JR EndOfRun
.endproc

;; Runs OPEN #.
.proc RunOpen
    CALL OpenMicrodrive
    JR EndOfRun
.endproc

;; Runs SAVE *.
.proc RunSave
    CALL SaveFile
    JR EndOfRun
.endproc

;; Ends the statement.
.proc EndOfRun
    JP FinishStatement
.endproc
