; retrocore: style=strict
;; TOS 1.04: THE AES'S CHANGE OF PROCESSES, AND ITS CALLS OF GEMDOS
;;
;; What the AES has in assembly: the change from a process to another, the calls of GEMDOS, the trap 2 by which programs
;; call the AES, the routine for critical errors, and arithmetic with longs.
;;
;; The processes change only where one of them calls <GiveWay>. The registers are kept in the process's <ProcessContext>,
;; and <SwitchProcess> chooses the next one. Tos.asm describes the system as a whole.

.if TOS_VERSION < $106
;; Lets the other processes run, and goes on when it is this one's turn again. It does nothing while <KeepsProcess> is
;; set.
;;
;; `CallGem` changes the low words of D1 and D2 before <SaveContext> keeps them.
;; Keeps: d0, d3-d7, a0-a6
;; Uses: d1-d2
.proc GiveWay
    tst.b [KeepsProcess]
    beq LeaveNow
    rts

    ; What stays on the stack looks like an exception's: <SaveContext> takes A0 from it, and the status and the return
    ; address are for the `rte` at the end.
    LeaveNow:
    move sr,-[a7]
    move.l a0,-[a7]
    jmp [SwitchProcess]
.endproc
.endif

;; Keeps the interrupts out until <UnlockInterrupts>.
;; Out: GemStatus = the status from before
;; Keeps: d0-d7, a0-a6
.proc LockInterrupts
    move sr,[GemStatus]
    ori #$700,sr
    rts
.endproc

;; Lets the interrupts in as they were before <LockInterrupts>.
;; Keeps: d0-d7, a0-a6
.proc UnlockInterrupts
    move [GemStatus],sr
    rts
.endproc

;; Keeps the interrupts out until <EnableInterrupts>, without keeping the status as <LockInterrupts> does.
;; Keeps: d0-d7, a0-a6
.proc DisableInterrupts
    ori #$700,sr
    rts
.endproc

;; Lets all interrupts in.
;; Keeps: d0-d7, a0-a6
.proc EnableInterrupts
    andi #$F8FF,sr
    rts
.endproc

.if TOS_VERSION >= $106
;; Lets the other processes run, and goes on when it is this one's turn again. It does nothing while <KeepsProcess> is
;; set.
;; Keeps: d0-d7, a0-a6
.proc GiveWay
    tas [KeepsProcess]
    beq LeaveNow
    rts

    ; What stays on the stack becomes an exception's: the return address, and the status below it. A long frame has a
    ; word of 0 above.
    LeaveNow:
    tst.w [longframe]
    beq HasFrame
    subq.w #2,a7
    move.l [2,a7],[a7]
    clr.w [4,a7]
    HasFrame:
    move sr,-[a7]
    move sr,[SwitchStatus]
    ori #$700,sr

    ; All registers go into the process's <ProcessContext>, the stack's among them, with A0 last.
    move.l a0,[SwitchA0]
    movea.l [CurrentProcess],a0
    movea.l [ProcessRecord::CONTEXT,a0],a0
    lea [ProcessContext::USER_STACK,a0],a0
    movem.l d0-d7/a0-a7,-[a0]
    move usp,a1
    move.l a1,[ProcessContext::USER_STACK - ProcessContext::REGISTERS,a0]
    move.l [SwitchA0],[ProcessContext::KEPT_A0 - ProcessContext::REGISTERS,a0]
    lea [DispatcherStack],a7
    move [SwitchStatus],sr
    jsr [SwitchProcess]

    ; The process whose turn it is gets its registers back.
    move sr,[SwitchStatus]
    ori #$700,sr
    movea.l [CurrentProcess],a7
    movea.l [ProcessRecord::CONTEXT,a7],a7
    lea [ProcessContext::REGISTERS,a7],a7
    movea.l [ProcessContext::USER_STACK - ProcessContext::REGISTERS,a7],a0
    move a0,usp
    movem.l [a7]+,d0-d7/a0-a6
    movea.l [a7],a7
    clr.b [KeepsProcess]
    rte
.endproc
.endif

;; Where an accessory's process starts: goes to the start of its program, in user mode. With the interrupts off nothing
;; changes the process on the way.
.proc StartAccessory
    move sr,[GemStatus]
    ori #$700,sr
    movea.l [CurrentProcess],a0
    movea.l [ProcessRecord::START,a0],a0
    .if TOS_VERSION >= $106
    tst.w [longframe]
    beq HasFrame
    clr.w -[a7]
    HasFrame:
    .endif
    move.l [BasePage::CODE,a0],-[a7]
    move.w [GemStatus],-[a7]
    eori.w #SUPERVISOR_STATUS,[a7]
    rte
.endproc

.if TOS_VERSION < $106
;; Keeps the registers of the process that <GiveWay> has left, and changes to the stack of the dispatcher. When
;; <KeepsProcess> is set, it goes back to the process at once.
;; In: a6 = the frame of <SwitchProcess>, above which are A0, the status and the return address of the process; a7 = the
;;   stack, with the return address and the address of the <ProcessContext>
;; Keeps: d0-d7, a1-a4, a6
.proc SaveContext
    move sr,[SwitchStatus]
    ori #$700,sr
    tst.b [KeepsProcess]
    beq SaveThem
    unlk a6
    movea.l [a7]+,a0
    rte
    SaveThem:
    link a6,#0
    addq.b #1,[KeepsProcess]
    movea.l [8,a6],a6
    lea [ProcessContext::KEPT_A6,a6],a6
    movem.l d0-d7/a0-a5,-[a6]

    ; At the frame are A6 and, where a return address would be, A0. What is above them is the process's stack.
    movea.l [a7],a5
    move.l [a5],[ProcessContext::KEPT_A6 - ProcessContext::REGISTERS,a6]
    move.l [4,a5],[ProcessContext::KEPT_A0 - ProcessContext::REGISTERS,a6]
    lea [8,a5],a5
    move.l a5,[ProcessContext::STACK - ProcessContext::REGISTERS,a6]
    move usp,a5
    move.l a5,[ProcessContext::USER_STACK - ProcessContext::REGISTERS,a6]
    movea.l a7,a6
    unlk a6
    movea.l [a7],a0
    lea [DispatcherStack],a7
    move [SwitchStatus],sr
    jmp [a0]
.endproc

;; Goes back to a process: takes its registers and stacks, and returns to where it has called <GiveWay>, or starts it.
;; It doesn't return to its caller.
;; In: a7 = the stack, with the return address and the address of the <ProcessContext>
.proc RestoreContext
    move sr,[SwitchStatus]
    ori #$700,sr

    ; The registers are taken as from a stack, up to A5. After them come A6, the stack, and the user stack.
    addq.l #4,a7
    movea.l [a7],a7
    addq.l #ProcessContext::REGISTERS,a7
    movem.l [a7]+,d0-d7/a0-a5
    movea.l [ProcessContext::USER_STACK - ProcessContext::KEPT_A6,a7],a6
    move a6,usp
    movea.l [a7]+,a6
    movea.l [a7],a7
    clr.b [KeepsProcess]

    ; The status is the dispatcher's, which it has from the process that gave way last. It replaces the one on this
    ; process's stack.
    move.w [SwitchStatus],[a7]
    rte
.endproc
.endif

;; Prepares the start of a process: puts an exception's return onto its stack, to a routine in supervisor mode.
;; In: a7 = the stack, with the return address, the <ProcessRecord>, and the routine's address
;; Uses: d0, a0-a2
.proc PushStart
    .enum Frame
        PROCESS = 4
        START = 8
    .endenum
    move sr,[SwitchStatus2]
    ori #$700,sr
    movea.l [Frame::PROCESS,a7],a0
    move.l [Frame::START,a7],d0
    movea.l [ProcessRecord::CONTEXT,a0],a1
    movea.l [ProcessContext::STACK,a1],a2
    .if TOS_VERSION >= $106
    tst.w [longframe]
    beq HasFrame
    clr.w -[a2]
    HasFrame:
    .endif
    move.l d0,-[a2]
    move.w #SUPERVISOR_STATUS,-[a2]
    move.l a2,[ProcessContext::STACK,a1]
    move [SwitchStatus2],sr
    rts
.endproc

;; Tells the drives that exist, by setting the current drive to what it is.
;; Out: d0 = the drives as bits, bit 0 for A
.proc ReadDrives
    bsr.w CallDgetdrv
    move.w d0,-[a7]
    bsr.w CallDsetdrv
    addq.w #2,a7
    rts
.endproc

;; An empty text.
NoCommand:
    .byte 0, 0

;; Calls GEMDOS and keeps its answer in <GemdosAnswer> and <GemdosFailed>.
;; In: a7 = the stack, with the return address, the call's number and its arguments
;; Out: d0 = GEMDOS's answer; d1 = <GemdosFailed>; zero = true when it is right
.proc PassToGemdos
    jmp [TrapGemdos]
.endproc

;; Loads a program without starting it, and gives back the memory that it doesn't need.
;; In: a7 = the stack, with the return address, a word that isn't used (the file's handle), the address of its path, and
;;   the address for that of its <BasePage>
;; Out: d0 = 1, or -1 when it can't be loaded or its memory can't be made smaller
.proc LoadProgramFile
    .enum Frame
        HANDLE = 4
        PATH = 6
        PLACE = $A
    .endenum
    clr.l -[a7]
    pea [NoCommand,pc]
    move.l [$E,a7],-[a7]
    move.l #GEMDOS_PEXEC << 16 | 3,-[a7]
    bsr PassToGemdos
    adda.w #16,a7
    bne AnswerMinus1
    movea.l [Frame::PLACE,a7],a0
    move.l d0,[a0]
    movea.l d0,a0
    move.l #BasePage::SIZE,d0
    add.l [BasePage::CODE_BYTES,a0],d0
    add.l [BasePage::DATA_BYTES,a0],d0
    add.l [BasePage::CLEARED_BYTES,a0],d0
    move.l d0,-[a7]
    move.l a0,-[a7]
    move.l #GEMDOS_MSHRINK << 16,-[a7]
    bsr PassToGemdos
    adda.w #12,a7
    beq Answer1
    AnswerMinus1:
    moveq #-1,d0
    rts
    Answer0:
    moveq #0,d0
    rts
    Answer1:
    moveq #1,d0
    rts
.endproc

;; Finds the first file that matches a pattern: GEMDOS's `Fsfirst`.
;; In: a7 = the stack, with the return address, the path's address, and the attributes, a word
;; Out: d0 = 1 when there is one, else 0. When it is only that there is none, <GemdosAnswer> is <NO_MORE_FILES_ERROR>.
.proc CallFsfirst
    move.w [8,a7],-[a7]
    move.l [6,a7],-[a7]
    move.w #GEMDOS_FSFIRST,-[a7]
    bsr PassToGemdos
    addq.w #8,a7
    TellIfFound:
    tst.w d0
    beq LoadProgramFile::Answer1
    cmp.w #ERROR_NO_MORE_FILES,d0
    beq SetGemdosAnswer
    cmp.w #ERROR_NO_FILE,d0
    bne NotFound
    SetGemdosAnswer:
    move.w #NO_MORE_FILES_ERROR,[GemdosAnswer]
    NotFound:
    bra LoadProgramFile::Answer0
.endproc

;; Finds the next file that matches the pattern: GEMDOS's `Fsnext`.
;; Out: d0 = 1 when there is one, else 0, as <CallFsfirst> tells it
.proc CallFsnext
    move.w #GEMDOS_FSNEXT,-[a7]
    bsr.w PassToGemdos
    addq.w #2,a7
    bra CallFsfirst::TellIfFound
.endproc

;; Opens a file: GEMDOS's `Fopen`.
;; In: a7 = the stack, with the return address, the path's address, and how to open it, a word
;; Out: d0 = the handle, or 0 with <GemdosFailed> set. <GemdosAnswer> is <GEM_NO_FILE> when there is no such file.
.proc CallFopen
    move.w [8,a7],-[a7]
    move.l [6,a7],-[a7]
    move.w #GEMDOS_FOPEN,-[a7]
    bsr.w PassToGemdos
    addq.w #8,a7
    cmp.w #ERROR_NO_FILE,d0
    bne TestFailed
    move.w #GEM_NO_FILE,[GemdosAnswer]
    TestFailed:
    tst.w d1
    bne LoadProgramFile::Answer0
    rts
.endproc

;; Reads from a file: GEMDOS's `Fread`.
;; In: a7 = the stack, with the return address, the handle, the count of the bytes, which are words, and the address for
;;   them
;; Out: d0 = how many it has read, or GEMDOS's error
.proc CallFread
    moveq #GEMDOS_FREAD,d1
    bra CallFwrite::MoveBytes
.endproc

;; Writes to a file: GEMDOS's `Fwrite`.
;; In: a7 = the stack, with the return address, the handle, the count of the bytes, which are words, and their address
;; Out: d0 = how many it has written, or GEMDOS's error
.proc CallFwrite
    moveq #GEMDOS_FWRITE,d1
    MoveBytes:
    move.l [8,a7],-[a7]
    moveq #0,d0
    move.w [$A,a7],d0
    move.l d0,-[a7]
    move.w [$C,a7],-[a7]
    move.w d1,-[a7]
    bsr.w PassToGemdos
    adda.w #12,a7
    rts
.endproc

;; Changes the place in a file: GEMDOS's `Fseek`.
;; In: a7 = the stack, with the return address, the handle, from where it is counted, two words, and the distance, a
;;   long
;; Out: d0 = the new place, or GEMDOS's error
.proc CallFseek
    move.l [4,a7],-[a7]
    move.l [$C,a7],-[a7]
    move.w #GEMDOS_FSEEK,-[a7]
    bsr.w PassToGemdos
    adda.w #10,a7
    rts
.endproc

;; Tells a drive's current folder: GEMDOS's `Dgetpath`.
;; In: a7 = the stack, with the return address, the drive, a word, 1 for A, and the address for the path
;; Out: d0 = GEMDOS's answer
.proc CallDgetpath
    move.w [4,a7],-[a7]
    move.l [8,a7],-[a7]
    move.w #GEMDOS_DGETPATH,-[a7]
    bsr.w PassToGemdos
    addq.w #8,a7
    rts
.endproc

;; Makes a folder: GEMDOS's `Dcreate`.
;; In: a7 = the stack, with the return address and the path's address
;; Out: d0 = 1 when it was made, else 0. When it can't be made, <GemdosAnswer> is <GEM_NO_ACCESS>.
.proc CallDcreate
    move.l [4,a7],-[a7]
    move.w #GEMDOS_DCREATE,-[a7]
    bsr.w PassToGemdos
    addq.w #6,a7
    cmp.w #NO_ACCESS_ERROR,d0
    bne TellIfMade
    move.w #GEM_NO_ACCESS,[GemdosAnswer]
    TellIfMade:
    move.w d1,d0
    eori.w #1,d0
    rts
.endproc

;; Sets a file's time and date: GEMDOS's `Fdatime`.
;; In: a7 = the stack, with the return address, the handle, the time and the date, three words
;; Out: d0 = GEMDOS's answer
.proc CallFdatime
    move.w #1,-[a7]
    move.w [6,a7],-[a7]
    pea [$A,a7]
    move.w #GEMDOS_FDATIME,-[a7]
    bsr.w PassToGemdos
    adda.w #10,a7
    rts
.endproc

;; Finds a disk's label.
;; In: a7 = the stack, with the return address, the drive, a word, 1 for A, and the address for the label
;; Out: d0 = 1 when it has one, else 0
.proc ReadDiskLabel
    .enum Frame
        LOCALS = -$34
        PATTERN = -$34
        FOUND = -$2C
        DRIVE = 8
        LABEL = $A
    .endenum
    link a6,#Frame::LOCALS
    pea [Frame::FOUND,a6]
    move.w #GEMDOS_FSETDTA,-[a7]
    trap #1
    addq.w #6,a7
    lea [Frame::PATTERN,a6],a0
    move.b [Frame::DRIVE + 1,a6],d0
    add.b #'A' - 1,d0
    move.b d0,[a0]+
    lea [AllFiles,pc],a1
    CopyPattern:
    move.b [a1]+,[a0]+
    bne CopyPattern
    move.w #DISK_NAME_ATTRIBUTE,-[a7]
    pea [Frame::PATTERN,a6]
    move.w #GEMDOS_FSFIRST,-[a7]
    bsr.w PassToGemdos
    addq.w #8,a7
    tst.w d0
    bne NoLabel
    lea [Frame::FOUND + FileMatch::NAME,a6],a1
    movea.l [Frame::LABEL,a6],a0
    CopyLabel:
    move.b [a1]+,[a0]+
    bne CopyLabel
    unlk a6
    bra.w LoadProgramFile::Answer1
    NoLabel:
    moveq #1,d0
    move.w d0,[GemdosFailed]
    move.w d0,[GemdosAnswer]
    unlk a6
    bra.w LoadProgramFile::Answer0
.endproc

;; What follows the drive's letter.
AllFiles:
    .byte ":\*.*", 0

;; Gives a file another name: GEMDOS's `Frename`.
;; In: a7 = the stack, with the return address and the addresses of the old name and the new one
;; Out: d0 = GEMDOS's answer
.proc CallFrename
    move.l [a7]+,[CallReturn]
    move.l #GEMDOS_FRENAME << 16,-[a7]
    bsr.w PassToGemdos
    addq.w #4,a7
    movea.l [CallReturn],a0
    jmp [a0]
.endproc

;; Takes memory: GEMDOS's `Malloc`, with the size made even.
;; In: a7 = the stack, with the return address and the size, a long
;; Out: d0 = its address, or 0 with <GemdosFailed> set. When there is memory, <GemdosFailed> stays as it was.
.proc CallMalloc
    move.l [4,a7],d0
    btst #0,d0
    beq AskForIt
    addq.l #1,d0
    AskForIt:
    move.l d0,-[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    trap #1
    addq.w #6,a7
    tst.l d0
    bne MakeEven
    move.w #1,[GemdosFailed]
    rts
    MakeEven:
    btst #0,d0
    beq Return
    addq.l #1,d0
    Return:
    rts
.endproc

;; Tells the size of the largest free piece of memory.
;; Out: d0 = its bytes
.proc MeasureFreeMemory
    moveq #-1,d0
    move.l d0,-[a7]
    move.w #GEMDOS_MALLOC,-[a7]
    trap #1
    addq.w #6,a7
    rts
.endproc

;; Shows a character: GEMDOS's `Cconout`.
;; In: a7 = the stack, with the return address and the character, a word
;; Out: d0 = GEMDOS's answer
.proc CallCconout
    moveq #GEMDOS_CCONOUT,d1
    bra CallMfree::CallWithNumber
.endproc

;; Reads a key without waiting, or shows a character: GEMDOS's `Crawio`.
;; In: a7 = the stack, with the return address and $FF to read, or the character, a word
;; Out: d0 = the key, or 0
.proc CallCrawio
    moveq #GEMDOS_CRAWIO,d1
    bra CallMfree::CallWithNumber
.endproc

;; Prints a character: GEMDOS's `Cprnout`.
;; In: a7 = the stack, with the return address and the character, a word
;; Out: d0 = 0 when the printer doesn't answer, and otherwise -1
.proc CallCprnout
    moveq #GEMDOS_CPRNOUT,d1
    bra CallMfree::CallWithNumber
.endproc

;; Tells the current drive: GEMDOS's `Dgetdrv`.
;; Out: d0 = the drive, 0 for A
.proc CallDgetdrv
    moveq #GEMDOS_DGETDRV,d1
    bra CallMfree::CallWithNumber
.endproc

;; Sets where <CallFsfirst> puts what it finds: GEMDOS's `Fsetdta`.
;; In: a7 = the stack, with the return address and the address of a <FileMatch>
.proc CallFsetdta
    moveq #GEMDOS_FSETDTA,d1
    bra CallMfree::CallWithNumber
.endproc

;; Closes a file: GEMDOS's `Fclose`.
;; In: a7 = the stack, with the return address and the handle, a word
;; Out: d0 = GEMDOS's answer
.proc CallFclose
    moveq #GEMDOS_FCLOSE,d1
    bra CallMfree::CallWithNumber
.endproc

;; Changes the current folder: GEMDOS's `Dsetpath`.
;; In: a7 = the stack, with the return address and the path's address
;; Out: d0 = GEMDOS's answer
.proc CallDsetpath
    moveq #GEMDOS_DSETPATH,d1
    bra CallMfree::CallWithNumber
.endproc

;; Changes the current drive: GEMDOS's `Dsetdrv`.
;; In: a7 = the stack, with the return address and the drive, a word, 0 for A
;; Out: d0 = the drives that exist as bits, bit 0 for A
.proc CallDsetdrv
    moveq #GEMDOS_DSETDRV,d1
    bra CallMfree::CallWithNumber
.endproc

;; Tells or changes a file's attributes: GEMDOS's `Fattrib`.
;; In: a7 = the stack, with the return address, the path's address, 1 to change them, and the attributes, which are
;;   words
;; Out: d0 = GEMDOS's answer
.proc CallFattrib
    moveq #GEMDOS_FATTRIB,d1
    bra CallMfree::CallWithNumber
.endproc

;; Deletes a file: GEMDOS's `Fdelete`.
;; In: a7 = the stack, with the return address and the path's address
;; Out: d0 = GEMDOS's answer
.proc CallFdelete
    moveq #GEMDOS_FDELETE,d1
    bra CallMfree::CallWithNumber
.endproc

;; Deletes a folder: GEMDOS's `Ddelete`.
;; In: a7 = the stack, with the return address and the path's address
;; Out: d0 = GEMDOS's answer
.proc CallDdelete
    moveq #GEMDOS_DDELETE,d1
    bra CallMfree::CallWithNumber
.endproc

;; Makes a file: GEMDOS's `Fcreate`.
;; In: a7 = the stack, with the return address, the path's address, and the attributes, a word
;; Out: d0 = the handle, or GEMDOS's error
.proc CallFcreate
    moveq #GEMDOS_FCREATE,d1
    bra CallMfree::CallWithNumber
.endproc

;; Gives memory back: GEMDOS's `Mfree`.
;; In: a7 = the stack, with the return address and the memory's address
;; Out: d0 = GEMDOS's answer
.proc CallMfree
    moveq #GEMDOS_MFREE,d1

    ; The number in D1 takes the return address's place on the stack, before the caller's arguments.
    CallWithNumber:
    move.l [a7]+,[CallReturn]
    move.w d1,-[a7]
    bsr.w PassToGemdos
    addq.w #2,a7
    movea.l [CallReturn],a0
    jmp [a0]
.endproc

;; Calls GEMDOS, without a return address of its own in the way of the arguments.
;; In: a7 = the stack, with the return address, the call's number and its arguments
;; Out: d0 = GEMDOS's answer; d1 = <GemdosFailed>; zero = true when it is right
.proc TrapGemdos
    move.l [a7]+,[GemdosReturn2]
    trap #1
    moveq #0,d1
    move.w d0,[GemdosAnswer]
    tst.l d0
    bge KeepFailed
    moveq #1,d1
    KeepFailed:
    move.w d1,[GemdosFailed]
    movea.l [GemdosReturn2],a0
    jmp [a0]
.endproc

;; Makes a folder the current one of a drive, and the drive the current one.
;; In: a7 = the stack, with the return address, the drive, a word, 0 for A, and the path's address
;; Out: d0 = the answer of `Dsetpath`
.proc GoToFolder
    move.w [4,a7],-[a7]
    move.w #GEMDOS_DSETDRV,-[a7]
    bsr.w PassToGemdos
    move.l [$A,a7],-[a7]
    move.w #GEMDOS_DSETPATH,-[a7]
    bsr.w PassToGemdos
    adda.w #10,a7
    rts
.endproc

;; Gives the trap 2 back to the VDI alone.
.proc GiveBackGemTrap
    move.l [OldGemTrap],[GemVector]
    rts
.endproc

;; Has the trap 2 go to the AES first.
.proc TakeGemTrap
    move.l [GemVector],[OldGemTrap]
    move.l #AesTrap,[GemVector]
    rts
.endproc

;; Has the trap 2 and the critical errors go to the AES again, after a program may have changed that.
;; Out: d0 = the routine for critical errors from before
.proc TakeTrapAndErrors
    move.l #AesTrap,[GemVector]
    move.l #ShowCriticalError,d0
    ; It goes on in <SetErrorRoutine>.
.endproc

;; Sets GEMDOS's routine for critical errors.
;; In: d0 = its address, or <KEEP_VECTOR>
;; Out: d0 = the one from before
.proc SetErrorRoutine
    move.l d0,-[a7]
    move.w #ERROR_VECTOR,-[a7]
    move.w #SETEXC_CALL,-[a7]
    trap #13
    addq.w #8,a7
    rts
.endproc

;; Gives GEMDOS its routine for critical errors back.
;; Out: d0 = the AES's routine
.proc GiveBackErrorRoutine
    move.l [OldErrorRoutine],d0
    bra SetErrorRoutine
.endproc

;; Has the AES show the critical errors, with <ShowCriticalError>.
;; Out: d0 = the routine from before, as <OldErrorRoutine>
.proc TakeErrorRoutine
    moveq #KEEP_VECTOR,d0
    bsr SetErrorRoutine
    move.l d0,[OldErrorRoutine]
    move.l #ShowCriticalError,d0
    bra SetErrorRoutine
.endproc

;; GEMDOS's routine for critical errors while GEM runs: shows an alert about the drive.
;;
;; The alert can let the other processes run. So the process gets another stack for that time, and what its
;; <ProcessContext> has as its stack is kept.
;; In: a7 = the stack, with the return address, the error, and the drive, which are words
;; Out: d0 = <TRY_AGAIN>, or the error to give up
;; Uses: d1-d2, a0-a2
.proc ShowCriticalError
    movea.l [CurrentProcess],a0
    movea.l [ProcessRecord::CONTEXT,a0],a0
    move.l [ProcessContext::STACK,a0],[StackBeforeError]
    move.w [4,a7],d0
    move.w [6,a7],d1
    jsr [LockInterrupts]
    move.l a7,[StackBeforeAlert]
    movea.l #ErrorStack,a7
    jsr [UnlockInterrupts]
    movem.l d3-d7/a3-a6,-[a7]

    ; The alert for the error. From -1 on down they have one each, and those below the last, and 0, get that of the
    ; error -1. A number above 0 isn't meant to come: with it the alert's number is read from what is in front of the
    ; table.
    movea.l #ErrorAlerts,a1
    move.w d0,-[a7]
    bne TestNumber
    suba.w a0,a0
    bra ShowIt
    TestNumber:
    not.w d0
    movea.w d0,a0
    cmp.w #LAST_ERROR_ALERT,d0
    ble ShowIt
    suba.w a0,a0

    ; The error stays on the stack during the call.
    ShowIt:
    move.b [0,a0,a1.l],d0
    move.w d1,-[a7]
    move.w d0,-[a7]
    jsr [ShowErrorAlert]
    addq.l #4,a7
    move.w [a7]+,d1
    ext.l d1
    tst.w d0
    beq Return
    move.l #TRY_AGAIN,d1
    Return:
    move.l d1,d0
    movem.l [a7]+,d3-d7/a3-a6
    movea.l [StackBeforeAlert],a7
    movea.l [CurrentProcess],a0
    movea.l [ProcessRecord::CONTEXT,a0],a0
    move.l [StackBeforeError],[ProcessContext::STACK,a0]
    rts
.endproc

;; Starts a program and waits until it ends. Meanwhile the program's calls of the AES, which <AesTrap> takes, get the
;; process's stack from <PROCESS_ROOM> bytes further down on.
;; In: a7 = the stack, with the return address, the program's path, the way for `Pexec`, a word, and the command line's
;;   address
;; Out: d0 = the program's answer, or GEMDOS's error; also in <GemdosAnswer> when it isn't 0
.proc RunProgramNow
    jsr [LockInterrupts]
    movea.l [CurrentProcess],a0
    movea.l [ProcessRecord::CONTEXT,a0],a0
    move.l [ProcessContext::STACK,a0],[StackBeforeProgram]
    movea.l a7,a1
    suba.l #PROCESS_ROOM,a1
    move.l a1,[ProcessContext::STACK,a0]
    jsr [UnlockInterrupts]
    movea.l a7,a1
    clr.l -[a7]
    move.l [$A,a1],-[a7]
    move.l [4,a1],-[a7]
    move.w [8,a1],-[a7]
    move.w #GEMDOS_PEXEC,-[a7]
    trap #1
    adda.l #$10,a7
    jsr [LockInterrupts]
    movea.l [CurrentProcess],a0
    movea.l [ProcessRecord::CONTEXT,a0],a0
    move.l [StackBeforeProgram],[ProcessContext::STACK,a0]
    jsr [UnlockInterrupts]
    clr.w [GemdosFailed]
    tst.w d0
    beq Return
    move.w #1,[GemdosFailed]
    move.w d0,[GemdosAnswer]
    Return:
    rts
.endproc

;; Multiplies two longs, with their signs.
;; Out: d0 = the product's low 32 bits
;; Uses: d1-d2
.proc MultiplyNumbers
    .enum Frame
        LOCALS = -4
        PRODUCT = -4
        FIRST = 8
        SECOND = $C
    .endenum
    link a6,#Frame::LOCALS
    clr.w d2
    tst.l [Frame::FIRST,a6]
    bge TestSecond
    neg.l [Frame::FIRST,a6]
    addq.w #1,d2
    TestSecond:
    tst.l [Frame::SECOND,a6]
    bge MultiplyParts
    neg.l [Frame::SECOND,a6]
    addq.w #1,d2

    ; The product of the low halves, and those of a low and a high one, which only matter for the high word.
    MultiplyParts:
    move.w [Frame::FIRST + 2,a6],d0
    mulu [Frame::SECOND + 2,a6],d0
    move.l d0,[Frame::PRODUCT,a6]
    move.w [Frame::FIRST,a6],d0
    mulu [Frame::SECOND + 2,a6],d0
    move.w [Frame::SECOND,a6],d1
    mulu [Frame::FIRST + 2,a6],d1
    add.w d1,d0
    add.w [Frame::PRODUCT,a6],d0
    move.w d0,[Frame::PRODUCT,a6]
    move.l [Frame::PRODUCT,a6],d0
    btst #0,d2
    beq Return
    neg.l d0
    Return:
    unlk a6
    rts
.endproc

;; Divides two longs, with their signs. A division by 0 goes to the vector of the 68000 for that.
;;
;; What is left gets the quotient's sign, not the dividend's.
;; Out: d0 = the quotient; DivisionRemainder = what is left
;; Keeps: d1-d7
.proc DivideNumbers
    .enum Frame
        LOCALS = -2
        UNUSED = -2
        DIVIDEND = 8
        DIVISOR = $C
    .endenum
    ; D7: the dividend, and then what is left. D6: the divisor. D5: the quotient. D4: the bit of the quotient. D3: how
    ; many of the two numbers were below 0.
    link a6,#Frame::LOCALS
    movem.l d2-d7,-[a7]
    clr.w d3
    clr.l d5
    move.l [Frame::DIVIDEND,a6],d7
    move.l [Frame::DIVISOR,a6],d6
    bne TestDivisor
    move.l #$80000000,[DivisionRemainder]
    move.l #$80000000,d0
    divs #0,d0
    bra.w Return
    TestDivisor:
    bge TestDividend
    neg.l d6
    addq.w #1,d3
    TestDividend:
    tst.l d7
    bge CompareThem
    neg.l d7
    addq.w #1,d3
    CompareThem:
    cmp.l d7,d6
    bgt TestSigns
    bne TestSmall
    moveq #1,d5
    clr.l d7
    bra TestSigns

    ; A dividend of 16 bits needs a single instruction.
    TestSmall:
    cmp.l #$10000,d7
    bge DivideBits
    divu d6,d7
    move.w d7,d5
    swap d7
    ext.l d7
    bra TestSigns

    ; The divisor and the quotient's bit are moved up until the divisor is larger than the dividend, and down again,
    ; taking the divisor off wherever it fits.
    DivideBits:
    moveq #1,d4
    MoveUp:
    cmp.l d6,d7
    bcs NextBit
    asl.l #1,d6
    asl.l #1,d4
    bra MoveUp
    NextBit:
    tst.l d4
    beq TestSigns
    cmp.l d6,d7
    bcs MoveDown
    or.l d4,d5
    sub.l d6,d7
    MoveDown:
    lsr.l #1,d4
    lsr.l #1,d6
    bra NextBit
    TestSigns:
    cmp.w #1,d3
    bne KeepRemainder
    neg.l d7
    move.l d7,[DivisionRemainder]
    move.l d5,d0
    neg.l d0
    bra Return
    KeepRemainder:
    move.l d7,[DivisionRemainder]
    move.l d5,d0
    Return:
    tst.l [a7]+
    movem.l [a7]+,d3-d7
    unlk a6
    rts
.endproc

;; The routine of the trap 2. The VDI's calls go on to its own routine.
;;
;; For the AES's, the registers but D0 go onto the program's own stack, and the process gets the stack in
;; <ProcessContext::STACK>, which its start or <RunProgramNow> has set and each call leaves as it was. So the supervisor
;; stack is free. At the end A0 is the program's stack pointer from before the registers.
;; In: d0 = <AES_CALL>, <GIVE_WAY_CALL>, 0 to end the program, or a number for the VDI; d1 = the address of the call's
;;   <GemArguments>
;; Out: d0 = 0 after a call of the AES, a word
;; Keeps: d1-d7, a1-a6
.proc AesTrap
    tst.w d0
    beq EndProgram
    cmpi.w #AES_CALL,d0
    beq CallAes
    cmpi.w #GIVE_WAY_CALL,d0
    beq CallAes

    ; To the VDI.
    move.l [OldGemTrap],-[a7]
    rts
    EndProgram:
    clr.w -[a7]
    move.w #GEMDOS_PTERM,-[a7]
    trap #1
    CallAes:
    jsr [LockInterrupts]
    move usp,a0
    movem.l d1-d7/a0-a6,-[a0]
    move a0,usp
    movea.l [CurrentProcess],a6
    movea.l [ProcessRecord::CONTEXT,a6],a6
    move.w #1,[a6]
    move.l a0,[ProcessContext::USER_STACK,a6]
    move.l a7,[ProcessContext::CALL_STACK,a6]
    movea.l [ProcessContext::STACK,a6],a7
    jsr [UnlockInterrupts]
    cmp.w #AES_CALL,d0
    bne LetOthersGo
    move.l d1,-[a7]
    jsr [HandleGemCall]
    addq.l #4,a7
    LetOthersGo:
    jsr [GiveWay]
    clr.w d0
    jsr [LockInterrupts]
    movea.l [CurrentProcess],a0
    movea.l [ProcessRecord::CONTEXT,a0],a0
    clr.w [a0]
    move.l a7,[ProcessContext::STACK,a0]
    movea.l [ProcessContext::CALL_STACK,a0],a7
    movea.l [ProcessContext::USER_STACK,a0],a0
    movem.l [a0]+,d1-d7/a0-a6
    move a0,usp
    jsr [UnlockInterrupts]
    rte
.endproc

;; Draws a file's line of text, for the VDI's stack is too small for that: calls <DrawFileText> with the stack at
;; <CallStack>.
;; In: a7 = the stack, with the return address and the address of the <DrawingRequest>
;; Out: d0 = what <DrawFileText> says
.proc DrawListedFile
    .enum Frame
        REQUEST = 4
    .endenum
    move.l [Frame::REQUEST,a7],d0
    move.l a7,[StackBeforeDrawing]
    movea.l [CallStack],a7
    move.l d0,-[a7]
    jsr [DrawFileText]
    movea.l [StackBeforeDrawing],a7
    rts
.endproc
