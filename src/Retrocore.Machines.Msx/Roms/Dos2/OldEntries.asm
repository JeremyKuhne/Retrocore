; retrocore: style=strict

;; The entries of MSX-DOS1 for file control blocks and disks.

;; Calls a function for one of MSX-DOS1's entries.
;; The results are the function's.
;; In: C = the function, with its parameters
.proc CallFromOldEntry
    XOR A
    LD [OldCall],A
    JP BdosEntry
.endproc

    .res $4FB8 - *, $C9

;; MSX-DOS1's place for the function <DOS_SFIRST>.
.proc OldFindFirst
    LD C,DOS_SFIRST
    JP CallFromOldEntry
.endproc

    .res $5006 - *, $C9

;; MSX-DOS1's place for the function <DOS_SNEXT>.
.proc OldFindNext
    LD C,DOS_SNEXT
    JP CallFromOldEntry
.endproc

    .res $501E - *, $C9

;; MSX-DOS1's place for the function <DOS_FSIZE>.
.proc OldGetFileSize
    LD C,DOS_FSIZE
    JP CallFromOldEntry
.endproc

    .res $504E - *, $C9

;; MSX-DOS1's place for the function <DOS_LOGIN>.
.proc OldGetDrives
    LD C,DOS_LOGIN
    JP CallFromOldEntry
.endproc

    .res $5058 - *, $C9

;; MSX-DOS1's place for the function <DOS_SETDTA>.
.proc OldSetTransfer
    LD C,DOS_SETDTA
    JP CallFromOldEntry
.endproc

;; MSX-DOS1's place for the function <DOS_ALLOC>.
.proc OldGetSizes
    LD C,DOS_ALLOC
    JP CallFromOldEntry
.endproc

    .res $509F - *, $C9

;; MSX-DOS1's place for the function <DOS_DSKRST>.
.proc OldResetDisks
    LD C,DOS_DSKRST
    JP CallFromOldEntry
.endproc

    .res $50A9 - *, $C9

;; MSX-DOS1's place for writing what the buffers have, of all drives, by the function <DOS_FLUSH>.
.proc OldFlushBuffers
    LD BC,$FF00 + DOS_FLUSH
    LD D,0
    JP CallFromOldEntry
.endproc

    .res $50C4 - *, $C9

;; MSX-DOS1's place for the function <DOS_CURDRV>.
.proc OldGetDrive
    LD C,DOS_CURDRV
    JR OldSetRandom::Call
.endproc

;; MSX-DOS1's place for the function <DOS_SETRND>.
.proc OldSetRandom
    LD C,DOS_SETRND
    Call:
    JP CallFromOldEntry
.endproc

    .res $50D5 - *, $C9

;; MSX-DOS1's place for the function <DOS_SELDSK>.
.proc OldSelectDrive
    LD C,DOS_SELDSK
    JP CallFromOldEntry
.endproc

    .res $50E0 - *, $C9

;; MSX-DOS1's place for the function <DOS_BUFIN>.
.proc OldReadLine
    LD C,DOS_BUFIN
    JP CallFromOldEntry
.endproc

    .res $5183 - *, $C9
