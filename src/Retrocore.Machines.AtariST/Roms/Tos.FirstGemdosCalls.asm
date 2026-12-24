; retrocore: style=strict
;; TOS 1.00: GEMDOS'S CALLS FOR GEM
;;
;; How the AES and the Desktop of TOS 1.00 call GEMDOS, each function through a routine of its own. <AskGemdos> keeps
;; the answer in <GemdosAnswer>, and whether it is an error in <GemdosFailed>. Tos.AesSystem.asm has the routines of the
;; later versions.

;; Tells the drives that exist, by setting the current drive to what it is.
;; Out: d0 = the drives as bits, bit 0 for A
.proc ReadDrives
    link a6,#-4
    CallGem CallDgetdrv
    move.w d0,[a7]
    CallGem CallDsetdrv
    ReturnGem 0
.endproc

;; Loads a program without starting it, and gives back the memory that it doesn't need.
;; In: a7 = the stack, with the return address, a word that isn't used (the file's handle), the address of its path, and
;;   the address for that of its <BasePage>
;; Out: d0 = 1, or -1 when it can't be loaded or its memory can't be made smaller
.proc LoadProgramFile
    .enum Frame
        LOCALS = -$C
        BASE_PAGE = -8
        BYTES = -4
        UNUSED = 8
        PATH = $A
        ANSWER = $E
    .endenum
    link a6,#Frame::LOCALS
    clr.l [a7]
    move.l #NoArguments,-[a7]
    move.l [Frame::PATH,a6],-[a7]
    move.w #3,-[a7]
    move.w #GEMDOS_PEXEC,-[a7]
    CallGem AskGemdos
    adda.l #12,a7
    move.l d0,-[a7]
    movea.l [Frame::ANSWER,a6],a0
    move.l [a7]+,[a0]
    tst.w [GemdosFailed]
    bne CantLoad
    movea.l [Frame::ANSWER,a6],a0
    move.l [a0],[Frame::BASE_PAGE,a6]

    ; The program keeps what its parts take, and its base page.
    movea.l [Frame::BASE_PAGE,a6],a0
    move.l [BasePage::CODE_BYTES,a0],d0
    movea.l [Frame::BASE_PAGE,a6],a1
    move.l [BasePage::DATA_BYTES,a1],d1
    add.l d1,d0
    movea.l [Frame::BASE_PAGE,a6],a1
    move.l [BasePage::CLEARED_BYTES,a1],d1
    add.l d1,d0
    add.l #BasePage::SIZE,d0
    move.l d0,[Frame::BYTES,a6]
    move.l [Frame::BYTES,a6],[a7]
    movea.l [Frame::ANSWER,a6],a0
    move.l [a0],-[a7]
    clr.w -[a7]
    move.w #GEMDOS_MSHRINK,-[a7]
    CallGem AskGemdos
    addq.l #8,a7
    tst.w [GemdosFailed]
    bne CantShrink
    moveq #1,d0
    bra Return
    bra ShrinkDone
    CantShrink:
    moveq #-1,d0
    bra Return
    ShrinkDone:
    bra Return
    CantLoad:
    moveq #-1,d0
    Return:
    ReturnGem 0
.endproc

;; Shows a character on the console: GEMDOS's `Cconout`.
;; In: a7 = the stack, with the return address and the character, a word
;; Uses: d0-d2, a0-a2
.proc CallCconout
    .enum Frame
        CHARACTER = 8
    .endenum
    link a6,#-4
    move.w [Frame::CHARACTER,a6],[a7]
    move.w #GEMDOS_CCONOUT,-[a7]
    CallGem AskGemdos
    addq.l #2,a7
    ReturnGem 0
.endproc

;; Sounds the bell.
;; Uses: d0-d2, a0-a2
.proc SoundBell
    link a6,#-4
    move.w #BELL,[a7]
    move.w #CONSOLE_DEVICE,-[a7]
    move.w #BIOS_OUTPUT,-[a7]
    CallGem AskBios
    addq.l #4,a7
    ReturnGem 0
.endproc

;; Reads a key without waiting, or shows a character: GEMDOS's `Crawio`.
;; In: a7 = the stack, with the return address and $FF to read, or the character, a word
;; Out: d0 = the key, or 0
.proc CallCrawio
    .enum Frame
        CHARACTER = 8
    .endenum
    link a6,#-4
    move.w [Frame::CHARACTER,a6],[a7]
    move.w #GEMDOS_CRAWIO,-[a7]
    CallGem AskGemdos
    addq.l #2,a7
    ext.w d0
    ReturnGem 0
.endproc

;; Prints a character: GEMDOS's `Cprnout`.
;; In: a7 = the stack, with the return address and the character, a word
;; Out: d0 = 0 when the printer doesn't answer, and otherwise -1
.proc CallCprnout
    .enum Frame
        CHARACTER = 8
    .endenum
    link a6,#-4
    move.w [Frame::CHARACTER,a6],[a7]
    move.w #GEMDOS_CPRNOUT,-[a7]
    CallGem AskGemdos
    addq.l #2,a7
    ReturnGem 0
.endproc

;; Tells the current drive: GEMDOS's `Dgetdrv`.
;; Out: d0 = the drive, 0 for A
.proc CallDgetdrv
    link a6,#-4
    move.w #GEMDOS_DGETDRV,[a7]
    CallGem AskGemdos
    ReturnGem 0
.endproc

;; Sets where <CallFsfirst> puts what it finds: GEMDOS's `Fsetdta`.
;; In: a7 = the stack, with the return address and the address of a <FileMatch>
.proc CallFsetdta
    .enum Frame
        ADDRESS = 8
    .endenum
    link a6,#-4
    move.l [Frame::ADDRESS,a6],[a7]
    move.w #GEMDOS_FSETDTA,-[a7]
    CallGem AskGemdos
    addq.l #2,a7
    ReturnGem 0
.endproc

;; Finds the first file that matches a pattern: GEMDOS's `Fsfirst`.
;; In: a7 = the stack, with the return address, the path's address, and the attributes, a word
;; Out: d0 = 1 when there is one, else 0. When it is only that there is none, <GemdosAnswer> is <NO_MORE_FILES_ERROR>.
.proc CallFsfirst
    .enum Frame
        PATH = 8
        ATTRIBUTES = $C
    .endenum
    ; D7: the answer.
    link a6,#0
    movem.l d6-d7,-[a7]
    move.w [Frame::ATTRIBUTES,a6],[a7]
    move.l [Frame::PATH,a6],-[a7]
    move.w #GEMDOS_FSFIRST,-[a7]
    CallGem AskGemdos
    addq.l #6,a7
    move.l d0,d7
    tst.l d7
    bne TestNoFile
    moveq #1,d0
    bra Return
    TestNoFile:
    cmp.l #ERROR_NO_MORE_FILES,d7
    beq NoMore
    cmp.l #ERROR_NO_FILE,d7
    bne OtherError
    NoMore:
    move.w #NO_MORE_FILES_ERROR,[GemdosAnswer]
    clr.w d0
    NoMoreDone:
    bra Return
    bra Return
    OtherError:
    clr.w d0
    Return:
    ReturnGem SAVED_D7
.endproc

;; Finds the next file that matches the pattern: GEMDOS's `Fsnext`.
;; Out: d0 = 1 when there is one, else 0, as <CallFsfirst> tells it
.proc CallFsnext
    ; D7: the answer.
    link a6,#0
    movem.l d6-d7,-[a7]
    move.w #GEMDOS_FSNEXT,[a7]
    CallGem AskGemdos
    move.l d0,d7
    tst.l d7
    bne TestNoFile
    moveq #1,d0
    bra Return
    TestNoFile:
    cmp.l #ERROR_NO_MORE_FILES,d7
    beq NoMore
    cmp.l #ERROR_NO_FILE,d7
    bne OtherError
    NoMore:
    move.w #NO_MORE_FILES_ERROR,[GemdosAnswer]
    clr.w d0
    bra Return
    bra Return
    OtherError:
    clr.w d0
    Return:
    ReturnGem SAVED_D7
.endproc

;; Opens a file: GEMDOS's `Fopen`.
;; In: a7 = the stack, with the return address, the path's address, and how to open it, a word
;; Out: d0 = the handle, or 0 with <GemdosFailed> set. <GemdosAnswer> is <GEM_NO_FILE> when there is no such file.
.proc CallFopen
    .enum Frame
        LOCALS = -8
        HANDLE = -4
        PATH = 8
        ACCESS = $C
    .endenum
    link a6,#Frame::LOCALS
    move.w [Frame::ACCESS,a6],[a7]
    move.l [Frame::PATH,a6],-[a7]
    move.w #GEMDOS_FOPEN,-[a7]
    CallGem AskGemdos
    addq.l #6,a7
    move.l d0,[Frame::HANDLE,a6]
    cmpi.l #-33,[Frame::HANDLE,a6]
    bne TestFailed
    move.w #2,[GemdosAnswer]
    TestFailed:
    tst.w [GemdosFailed]
    beq TakeHandle
    clr.w d0
    bra Return
    bra Return
    TakeHandle:
    move.l [Frame::HANDLE,a6],d0
    Return:
    ReturnGem 0
.endproc

;; Closes a file: GEMDOS's `Fclose`.
;; In: a7 = the stack, with the return address and the handle, a word
;; Out: d0 = GEMDOS's answer
.proc CallFclose
    .enum Frame
        HANDLE = 8
    .endenum
    link a6,#-4
    move.w [Frame::HANDLE,a6],[a7]
    move.w #GEMDOS_FCLOSE,-[a7]
    CallGem AskGemdos
    addq.l #2,a7
    ReturnGem 0
.endproc

;; Reads from a file: GEMDOS's `Fread`.
;; In: a7 = the stack, with the return address, the handle, the count of the bytes, which are words, and the address for
;;   them
;; Out: d0 = how many it has read, or GEMDOS's error
.proc CallFread
    .enum Frame
        LOCALS = -8
        ANSWER = -4
        HANDLE = 8
        COUNT = $A
        ADDRESS = $C
    .endenum
    link a6,#Frame::LOCALS
    move.l [Frame::ADDRESS,a6],[a7]
    clr.l d0
    move.w [Frame::COUNT,a6],d0
    move.l d0,-[a7]
    move.w [Frame::HANDLE,a6],-[a7]
    move.w #GEMDOS_FREAD,-[a7]
    CallGem AskGemdos
    addq.l #8,a7
    move.l d0,[Frame::ANSWER,a6]
    move.l [Frame::ANSWER,a6],d0
    ReturnGem 0
.endproc

;; Writes to a file: GEMDOS's `Fwrite`.
;; In: a7 = the stack, with the return address, the handle, the count of the bytes, which are words, and their address
;; Out: d0 = how many it has written, or GEMDOS's error
.proc CallFwrite
    .enum Frame
        LOCALS = -8
        ANSWER = -4
        HANDLE = 8
        COUNT = $A
        ADDRESS = $C
    .endenum
    link a6,#Frame::LOCALS
    move.l [Frame::ADDRESS,a6],[a7]
    clr.l d0
    move.w [Frame::COUNT,a6],d0
    move.l d0,-[a7]
    move.w [Frame::HANDLE,a6],-[a7]
    move.w #GEMDOS_FWRITE,-[a7]
    CallGem AskGemdos
    addq.l #8,a7
    move.l d0,[Frame::ANSWER,a6]
    move.l [Frame::ANSWER,a6],d0
    ReturnGem 0
.endproc

;; Changes the place in a file: GEMDOS's `Fseek`.
;; In: a7 = the stack, with the return address, the handle, from where it is counted, two words, and the distance, a
;;   long
;; Out: d0 = the new place, or GEMDOS's error
.proc CallFseek
    .enum Frame
        HANDLE = 8
        FROM = $A
        DISTANCE = $C
    .endenum
    link a6,#-4
    move.w [Frame::FROM,a6],[a7]
    move.w [Frame::HANDLE,a6],-[a7]
    move.l [Frame::DISTANCE,a6],-[a7]
    move.w #GEMDOS_FSEEK,-[a7]
    CallGem AskGemdos
    addq.l #8,a7
    ReturnGem 0
.endproc

;; Changes the current folder: GEMDOS's `Dsetpath`.
;; In: a7 = the stack, with the return address and the path's address
;; Out: d0 = GEMDOS's answer
.proc CallDsetpath
    .enum Frame
        LOCALS = -8
        ANSWER = -4
        PATH = 8
    .endenum
    link a6,#Frame::LOCALS
    move.l [Frame::PATH,a6],[a7]
    move.w #GEMDOS_DSETPATH,-[a7]
    CallGem AskGemdos
    addq.l #2,a7
    move.l d0,[Frame::ANSWER,a6]
    move.l [Frame::ANSWER,a6],d0
    ReturnGem 0
.endproc

;; Tells a drive's current folder: GEMDOS's `Dgetpath`.
;; In: a7 = the stack, with the return address, the drive, a word, 1 for A, and the address for the path
;; Out: d0 = GEMDOS's answer
.proc CallDgetpath
    .enum Frame
        DRIVE = 8
        PATH = $A
    .endenum
    link a6,#-4
    move.w [Frame::DRIVE,a6],[a7]
    move.l [Frame::PATH,a6],-[a7]
    move.w #GEMDOS_DGETPATH,-[a7]
    CallGem AskGemdos
    addq.l #6,a7
    ReturnGem 0
.endproc

;; Changes the current drive: GEMDOS's `Dsetdrv`.
;; In: a7 = the stack, with the return address and the drive, a word, 0 for A
;; Out: d0 = the drives that exist as bits, bit 0 for A
.proc CallDsetdrv
    .enum Frame
        DRIVE = 8
    .endenum
    link a6,#-4
    move.w [Frame::DRIVE,a6],[a7]
    move.w #GEMDOS_DSETDRV,-[a7]
    CallGem AskGemdos
    addq.l #2,a7
    ReturnGem 0
.endproc

;; Makes a file: GEMDOS's `Fcreate`.
;; In: a7 = the stack, with the return address, the path's address, and the attributes, a word
;; Out: d0 = the handle, or GEMDOS's error
.proc CallFcreate
    .enum Frame
        LOCALS = -8
        ANSWER = -4
        PATH = 8
        ATTRIBUTES = $C
    .endenum
    link a6,#Frame::LOCALS
    move.w [Frame::ATTRIBUTES,a6],[a7]
    move.l [Frame::PATH,a6],-[a7]
    move.w #GEMDOS_FCREATE,-[a7]
    CallGem AskGemdos
    addq.l #6,a7
    move.l d0,[Frame::ANSWER,a6]
    move.l [Frame::ANSWER,a6],d0
    ReturnGem 0
.endproc

;; Makes a folder: GEMDOS's `Dcreate`.
;; In: a7 = the stack, with the return address and the path's address
;; Out: d0 = 1 when it was made, else 0. When GEMDOS refuses it with the error -36, <GemdosAnswer> is <GEM_NO_ACCESS>.
.proc CallDcreate
    .enum Frame
        LOCALS = -8
        ANSWER = -4
        PATH = 8
    .endenum
    link a6,#Frame::LOCALS
    move.l [Frame::PATH,a6],[a7]
    move.w #GEMDOS_DCREATE,-[a7]
    CallGem AskGemdos
    addq.l #2,a7
    move.l d0,[Frame::ANSWER,a6]
    cmpi.l #-36,[Frame::ANSWER,a6]
    bne TellIfMade
    move.w #5,[GemdosAnswer]
    TellIfMade:
    tst.w [GemdosFailed]
    beq AnswerYes
    clr.w d0
    bra Return
    AnswerYes:
    moveq #1,d0
    Return:
    ReturnGem 0
.endproc

;; Tells or changes a file's attributes: GEMDOS's `Fattrib`.
;; In: a7 = the stack, with the return address, the path's address, 1 to change them, and the attributes, which are
;;   words
;; Out: d0 = GEMDOS's answer
.proc CallFattrib
    .enum Frame
        PATH = 8
        SETS = $C
        ATTRIBUTES = $E
    .endenum
    link a6,#-4
    move.w [Frame::ATTRIBUTES,a6],[a7]
    move.w [Frame::SETS,a6],-[a7]
    move.l [Frame::PATH,a6],-[a7]
    move.w #GEMDOS_FATTRIB,-[a7]
    CallGem AskGemdos
    addq.l #8,a7
    ReturnGem 0
.endproc

;; Sets a file's time and date: GEMDOS's `Fdatime`.
;; In: a7 = the stack, with the return address, the handle, the time and the date, three words
;; Out: d0 = GEMDOS's answer
.proc CallFdatime
    .enum Frame
        LOCALS = -8
        TIME = -4
        DATE = -2
        HANDLE = 8
        NEW_TIME = $A
        NEW_DATE = $C
    .endenum
    link a6,#Frame::LOCALS
    move.w [Frame::NEW_TIME,a6],[Frame::TIME,a6]
    move.w [Frame::NEW_DATE,a6],[Frame::DATE,a6]
    move.w #1,[a7]
    move.w [Frame::HANDLE,a6],-[a7]
    move.l a6,-[a7]
    subq.l #-Frame::TIME,[a7]
    move.w #GEMDOS_FDATIME,-[a7]
    CallGem AskGemdos
    addq.l #8,a7
    ReturnGem 0
.endproc

;; Finds a disk's label.
;; In: a7 = the stack, with the return address, the drive, a word, 1 for A, and the address for the label
;; Out: d0 = 1 when it has one, else 0, and then <GemdosAnswer> and <GemdosFailed> are 1
.proc ReadDiskLabel
    .enum Frame
        LOCALS = -$40
        ANSWER = -$3C
        PATTERN = -$3A
        PATTERN_END = -$34
        MATCH = -$32
        DRIVE = 8
        LABEL = $A
    .endenum
    link a6,#Frame::LOCALS
    move.l a6,[a7]
    addi.l #Frame::MATCH,[a7]
    clr.w -[a7]
    move.w #50,-[a7]
    CallGem FillMemory
    addq.l #4,a7
    move.l a6,[a7]
    addi.l #Frame::MATCH,[a7]
    move.w #GEMDOS_FSETDTA,-[a7]
    CallGem AskGemdos
    addq.l #2,a7
    move.b [Frame::DRIVE + 1,a6],d0
    ext.w d0
    add.w #'@',d0
    move.b d0,[Frame::PATTERN,a6]
    move.b #':',[Frame::PATTERN + 1,a6]
    move.b #'\',[Frame::PATTERN + 2,a6]
    move.b #'*',[Frame::PATTERN + 3,a6]
    move.b #'.',[Frame::PATTERN + 4,a6]
    move.b #'*',[Frame::PATTERN + 5,a6]
    clr.b [Frame::PATTERN_END,a6]
    move.w #8,[a7]
    move.l a6,-[a7]
    addi.l #Frame::PATTERN,[a7]
    move.w #GEMDOS_FSFIRST,-[a7]
    CallGem AskGemdos
    addq.l #6,a7
    move.w d0,[Frame::ANSWER,a6]
    tst.w [Frame::ANSWER,a6]
    bne NoLabel
    move.l [Frame::LABEL,a6],[a7]
    move.l a6,-[a7]
    addi.l #Frame::MATCH + FileMatch::NAME,[a7]
    CallGem CopyTextToEnd
    addq.l #4,a7
    moveq #1,d0
    bra Return
    bra Return
    NoLabel:
    moveq #1,d0
    move.w d0,[GemdosAnswer]
    move.w d0,[GemdosFailed]
    clr.w d0
    Return:
    ReturnGem 0
.endproc

;; Deletes a file: GEMDOS's `Fdelete`.
;; In: a7 = the stack, with the return address and the path's address
;; Out: d0 = GEMDOS's answer
.proc CallFdelete
    .enum Frame
        PATH = 8
    .endenum
    link a6,#-4
    move.l [Frame::PATH,a6],[a7]
    move.w #GEMDOS_FDELETE,-[a7]
    CallGem AskGemdos
    addq.l #2,a7
    ReturnGem 0
.endproc

;; Gets the bytes on a disk, all and the free ones.
;; In: a7 = the stack, with the return address, the drive's number or 0 for the current one, and the addresses for the
;;   two answers
;; Out: d0 = 1; and the longs at the two addresses
;; Uses: d1, d2, a0-a2
.proc MeasureDisk
    .enum Frame
        LOCALS = -$18
        CLUSTER_BYTES = -$14
        SPACE = -$10
        DRIVE = 8
        BYTES = $A
        FREE_BYTES = $E
    .endenum
    link a6,#Frame::LOCALS
    move.w [Frame::DRIVE,a6],[a7]
    move.l a6,-[a7]
    addi.l #Frame::SPACE,[a7]
    move.w #GEMDOS_DFREE,-[a7]
    CallGem AskGemdos
    addq.l #6,a7
    move.l [Frame::SPACE + FreeSpace::SECTOR_BYTES,a6],-[a7]
    move.l [Frame::SPACE + FreeSpace::CLUSTER_SECTORS,a6],-[a7]
    jsr [MultiplyNumbers]
    addq.l #8,a7
    move.l d0,[Frame::CLUSTER_BYTES,a6]
    move.l [Frame::CLUSTER_BYTES,a6],-[a7]
    move.l [Frame::SPACE + FreeSpace::CLUSTERS,a6],-[a7]
    jsr [MultiplyNumbers]
    addq.l #8,a7
    move.l d0,-[a7]
    movea.l [Frame::BYTES,a6],a0
    move.l [a7]+,[a0]
    move.l [Frame::CLUSTER_BYTES,a6],-[a7]
    move.l [Frame::SPACE,a6],-[a7]
    jsr [MultiplyNumbers]
    addq.l #8,a7
    move.l d0,-[a7]
    movea.l [Frame::FREE_BYTES,a6],a0
    move.l [a7]+,[a0]
    moveq #1,d0
    ReturnGem 0
.endproc

;; Gives a file another name: GEMDOS's `Frename`.
;; In: a7 = the stack, with the return address and the addresses of the old name and the new one
;; Out: d0 = GEMDOS's answer
.proc CallFrename
    .enum Frame
        OLD_NAME = 8
        NEW_NAME = $C
    .endenum
    link a6,#-4
    move.l [Frame::NEW_NAME,a6],[a7]
    move.l [Frame::OLD_NAME,a6],-[a7]
    clr.w -[a7]
    move.w #GEMDOS_FRENAME,-[a7]
    CallGem AskGemdos
    addq.l #8,a7
    ReturnGem 0
.endproc

;; Deletes a folder: GEMDOS's `Ddelete`.
;; In: a7 = the stack, with the return address and the path's address
;; Out: d0 = GEMDOS's answer
.proc CallDdelete
    .enum Frame
        PATH = 8
    .endenum
    link a6,#-8
    move.l [Frame::PATH,a6],[a7]
    move.w #GEMDOS_DDELETE,-[a7]
    CallGem AskGemdos
    addq.l #2,a7
    ReturnGem 0
.endproc

;; Takes memory: GEMDOS's `Malloc`, with the size made even.
;; In: a7 = the stack, with the return address and the size, a long
;; Out: d0 = its address, or 0 with <GemdosFailed> set. When there is memory, <GemdosFailed> is 0.
.proc CallMalloc
    .enum Frame
        LOCALS = -8
        ADDRESS = -4
        BYTES = 8
    .endenum
    link a6,#Frame::LOCALS
    btst #0,[Frame::BYTES + 3,a6]
    beq AskForIt
    addq.l #1,[Frame::BYTES,a6]
    AskForIt:
    move.l [Frame::BYTES,a6],[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    CallGem AskGemdos
    addq.l #2,a7
    move.l d0,[Frame::ADDRESS,a6]
    tst.l [Frame::ADDRESS,a6]
    bne MakeEven
    move.w #1,[GemdosFailed]
    clr.l d0
    bra Return
    MakeEven:
    btst #0,[Frame::ADDRESS + 3,a6]
    beq TakeAddress
    addq.l #1,[Frame::ADDRESS,a6]
    TakeAddress:
    move.l [Frame::ADDRESS,a6],d0
    Return:
    ReturnGem 0
.endproc

;; Tells the size of the largest free piece of memory.
;; Out: d0 = its bytes
.proc MeasureFreeMemory
    link a6,#-4
    move.l #-1,[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    CallGem AskGemdos
    addq.l #2,a7
    ReturnGem 0
.endproc

;; Gives memory back: GEMDOS's `Mfree`.
;; In: a7 = the stack, with the return address and the memory's address
;; Out: d0 = GEMDOS's answer
.proc CallMfree
    .enum Frame
        ADDRESS = 8
    .endenum
    link a6,#-4
    move.l [Frame::ADDRESS,a6],[a7]
    move.w #GEMDOS_MFREE,-[a7]
    CallGem AskGemdos
    addq.l #2,a7
    ReturnGem 0
.endproc
