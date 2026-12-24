; retrocore: style=strict
;; Macintosh Plus and SE ROMs: the File Manager's queue ($402852-$402C4F and $404294-$404697)
;;
;; The File Manager works on one call at a time. A trap's routine starts with <StartFileCall>, which puts the caller's
;; parameter block in the queue, <FSQHdr>, with the rest of the routine as what to run, and runs it once it is the
;; first; the routine ends with <FinishFileCall>, which gives the caller the result and runs the next. Between the two
;; it has a stack of its own at A6, <FileStack>. An external file system, such as a file server's, gets the calls for
;; volumes that aren't the ROM's by <ToExtFS>.
;;
;; When a call needs a disk that was ejected, <AskForDisk> asks for it and then makes the call again.
;;
;; *Inside Macintosh*, Volume IV (INSIDEMAC4), has the calls and the parameter blocks.

;; Of <FSQHdr>'s first byte, set while a call runs.
FILE_CALL_RUNS_BIT = 0

;; What <IoParam::TYPE> has in the File Manager's queue.
;; Also: fsQType (INSIDEMAC3)
FILE_REQUEST = 5

;; How many calls the HFSDispatch trap has.
HFS_ROUTINES = 18

;; Of a trap word, set for the hierarchical file system's own parameters.
HIERARCHICAL_BIT = 9

;; In <FileFlags>, set by <SetSearchPath> to have a call look only where it says.
NO_SEARCH_BIT = 6

;; In <FileFlags>, set for the call that runs not to look elsewhere for its file.
NO_SEARCH_NOW_BIT = 5

;; The bytes of a directory in <SearchPath>.
SEARCH_ENTRY_BYTES = 6

;; The result when a file isn't there.
;; Also: fnfErr (INSIDEMAC3)
ERROR_NO_FILE = -43

;; The result for parameters that make no sense.
;; Also: paramErr (INSIDEMAC3)
ERROR_PARAMETERS = -50

;; The result for a volume whose disk isn't in a drive.
;; Also: volOffLinErr (INSIDEMAC3)
ERROR_VOLUME_OFFLINE = -53

;; The result for a volume that isn't the ROM's own.
;; Also: extFSErr (INSIDEMAC3)
ERROR_EXTERNAL = -58

;; The result when there is no memory for something.
;; Also: memFullErr (INSIDEMAC3)
ERROR_NO_MEMORY = -108

;; The result when the File Manager finds an error of its own.
;; Also: fsDSIntErr (INSIDEMAC4)
ERROR_INTERNAL = -127

;; The 68000's instruction to return from a routine, a word.
RTS_OPCODE = $4E75

;; Where <AskForDisk>'s alert is, as two longs that are points: its top left, 80 and 120, and its bottom right, 152 and
;; 405. The first's top bit is clear, by which <StartFileCall> and <DrawAlertBox> know that the disk is being asked for.
ASK_TOP_LEFT = 80 << 16 | 120

;; The bottom right of <AskForDisk>'s alert.
ASK_BOTTOM_RIGHT = 152 << 16 | 405

;; The lines of <AskForDisk>'s alert.
ASK_HEIGHT = 72

;; The columns of <AskForDisk>'s alert.
ASK_WIDTH = 285

;; The bytes in a line of what <AskForDisk> keeps of the screen.
ASK_ROW_BYTES = 36

;; The stack that <AskForDisk> needs to keep what is on the screen under the alert, of which it leaves <ASK_STACK_LEFT>.
ASK_STACK_BYTES = $12BE

;; Of <ASK_STACK_BYTES>, what is left for the routines that <AskForDisk> calls.
ASK_STACK_LEFT = 2048

;; For <Traps::GetOSEvent>, keys that go down and disks that are put in.
KEY_AND_DISK_EVENTS = 1 << KEY_DOWN | 1 << DISK_INSERTED

;; The event for a disk that is put in.
;; Also: diskEvt (INSIDEMAC3)
DISK_INSERTED = 7

;; Of an event's modifiers, a word, the Command key.
COMMAND_KEY_BIT = 8

;; Of the high byte of an event's modifiers, the Command, Shift and Option keys.
MODIFIER_KEYS = $0B

;; Of <MODIFIER_KEYS>, Command and Shift without Option.
COMMAND_SHIFT = $03

;; For <EjectDrive>, why: the user pressed the keys for it.
EJECT_BY_KEYS = 1

;; For <EjectDrive>, why: the disk isn't the one that is wanted.
EJECT_WRONG_DISK = 2

;; How long the beep is for a drive that can't eject, in ticks.
EJECT_BEEP_TICKS = 8

;; Before <Drive>, the byte for the disk: 0 for none, <DISK_IN_DRIVE> or <DISK_USED> for one that can be ejected.
DRIVE_DISK = -3

;; In <DRIVE_DISK>, a disk that is in the drive.
DISK_IN_DRIVE = 1

;; In <DRIVE_DISK>, a disk in the drive that has been read or written.
DISK_USED = 2

;; Entries in <HfsRoutines>.
;; Parameters:
;;   name = the routine
.macro HfsRoutine name
    .dbyt name - HfsRoutines
.endmacro

;; The hierarchical file system's calls: the HFSDispatch trap.
;; In: d0 = the call's number, a word, a0 = the parameter block, d1 = the trap word
;; Out: d0 = 0, or an error, which <IoParam::RESULT> has too
.proc HfsDispatch
    tst.w d0
    blt NoSuchCall
    cmpi.w #HFS_ROUTINES - 1,d0
    bls Known
    NoSuchCall:
    bsr StartFileCall
    moveq #ERROR_PARAMETERS,d0
    bra.w FinishFileCall
    Known:
    move.w d0,d2
    lea [HfsRoutines,pc],a2
    add.w d2,d2
    adda.w [0,a2,d2.w],a2
    jmp [a2]
.endproc

;; The routines of <HfsDispatch>, by the calls' numbers.
HfsRoutines:
    HfsRoutine GetFileSystemVersion
    HfsRoutine OpenWD
    HfsRoutine CloseWD
    HfsRoutine ChangeDirectory
    HfsRoutine GetDefaultDirectory
    HfsRoutine CatMove
    HfsRoutine DirCreate
    HfsRoutine GetWDInfo
    HfsRoutine GetFCBInfo
    HfsRoutine GetCatInfo
    HfsRoutine SetCatInfo
    HfsRoutine SetVolInfo
    HfsRoutine SetSearchPath
    HfsRoutine OpenDirectoryAtOnce
    HfsRoutine SetDirectoryAtOnce
    HfsRoutine GetDirectoryAtOnce
    HfsRoutine LockRange
    HfsRoutine LockRange

;; Call 0 of <HfsDispatch>, which *Inside Macintosh* doesn't list: gives four characters, `1.2A`, in <IoParam::BUFFER>.
;; In: a0 = the parameter block
.proc GetFileSystemVersion
    bsr StartFileCall
    move.l #'1' << 24 | '.' << 16 | '2' << 8 | 'A',[IoParam::BUFFER,a0]
    moveq #0,d0
    bra.w FinishFileCall
.endproc

;; As <StartFileCall>, for a call that always waits for its end. Goes on into it.
.proc StartWaitingFileCall
    bclr #ASYNCHRONOUS_BIT,d1
.endproc

;; Puts a call of the File Manager in the queue, with what follows the call of this as what to run. Doesn't return
;; there: it returns to the trap's caller, once the call is done, or at once for an asynchronous one.
;; In: a0 = the parameter block, d0 = for <HfsDispatch> the call's number, d1 = the trap word, (a7) = what to run
;; Out: d0 = the result, or 0 for an asynchronous call that another is ahead of
.proc StartFileCall
    move.l [FileCallHook].w,d2
    ble HookDone
    movea.l d2,a1
    jsr [a1]
    HookDone:
    move.w #1,[IoParam::RESULT,a0]

    ; For <HfsDispatch>, keeps the trap word without its high four bits, and the call's number for its low byte.
    move.w d1,[IoParam::TRAP,a0]
    cmpi.b #Traps::HFSDispatch & $FF,d1
    bne TrapKept
    andi.b #$0F,[IoParam::TRAP,a0]
    move.b d0,[IoParam::TRAP + 1,a0]
    TrapKept:
    move.l [a7]+,[IoParam::ROUTINE,a0]
    move.w #FILE_REQUEST,[IoParam::TYPE,a0]
    btst #ASYNCHRONOUS_BIT,d1
    beq Waits
    tst.b [FileCallsWait].w
    beq QueueFileCall
    bra QueueAndWait
    Waits:
    clr.l [IoParam::COMPLETION,a0]
    QueueAndWait:
    move.l a0,-[a7]
    bsr QueueFileCall
    movea.l [a7]+,a0
    Wait:
    move.w [IoParam::RESULT,a0],d0
    bgt Wait
    ext.l d0

    ; The volume's disk isn't in a drive: goes to <DiskSwitchHook>, or with none there to <AskForDisk>, unless that is
    ; asking already.
    cmpi.w #ERROR_VOLUME_OFFLINE,d0
    bne Done
    move.l [DiskSwitchHook].w,-[a7]
    bgt Done
    addq.w #4,a7
    btst #7,[DSAlertRect].w
    bne.w AskForDisk
    Done:
    rts
.endproc

;; Puts a call in the File Manager's queue, and runs it when no other does.
;; In: a0 = the parameter block
;; Out: d0 = 0 when another runs
.proc QueueFileCall
    lea [FSQHdr].w,a1
    move sr,-[a7]
    ori #INTERRUPTS_HELD,sr
    jsr [Enqueue,pc]

    ; With the status register to go back to on the stack.
    RunNext:
    bset #FILE_CALL_RUNS_BIT,[FSQHdr].w
    beq Run
    moveq #0,d0
    move [a7]+,sr
    rts
    Run:
    move [a7]+,sr
    movea.l [FSQHdr + Queue::HEAD].w,a0
    movea.l [IoParam::ROUTINE,a0],a1
    movem.l d3-d7/a2-a6,-[a7]

    ; Starts the search of <SearchPath> at its start. The 68000 takes a bit's number modulo 8 for a byte in memory, so
    ; that the trap word's bits from 8 on are found in its first byte.
    movea.l [SearchPath].w,a6
    clr.w [-2,a6]
    btst #ASYNCHRONOUS_BIT,[IoParam::TRAP,a0]
    sne [FileCallAsynchronous].w
    movea.l [FileStack].w,a6
    jsr [a1]
    movem.l [a7]+,d3-d7/a2-a6
    rts
.endproc

;; Shows a system error: the queue's first entry isn't a call. Goes on into <FinishFileCall>.
.proc StopFileSystem
    moveq #SystemError::FILE_SYSTEM,d0
    Trap SysError
.endproc

;; The end of a call's routine: gives the caller the result and runs the next call. When the call's file isn't there, it
;; first runs the call again for each directory in <SearchPath>.
;; In: d0 = the result, a word
.proc FinishFileCall
    clr.b [CacheChecksOff].w
    ext.l d0
    ble ResultReady

    ; Errors above 0 are the File Manager's own.
    move.w d0,[InternalFileError].w
    moveq #ERROR_INTERNAL,d0
    ResultReady:
    movea.l [FSQHdr + Queue::HEAD].w,a0
    cmpi.w #FILE_REQUEST,[IoParam::TYPE,a0]
    bne StopFileSystem

    ; Isn't a file there? Looks on, unless the call says in which directory it is.
    cmpi.w #ERROR_NO_FILE,d0
    bne SearchDone
    btst #HIERARCHICAL_BIT,[IoParam::TRAP,a0]
    beq MayLookOn
    tst.l [IoParam::DIRECTORY,a0]
    bne SearchDone
    MayLookOn:
    btst #NO_SEARCH_BIT,[FileFlags].w
    bne SearchDone
    btst #NO_SEARCH_NOW_BIT,[FileFlags].w
    bne SearchDone
    movea.l [SearchPath].w,a1
    movem.l d1/a2,-[a7]
    move.w [-2,a1],d1
    NextDirectory:
    addq.w #SEARCH_ENTRY_BYTES,d1
    cmp.w [a1],d1
    bge DirectoryFound
    move.w [0,a1,d1.w],d0
    beq DirectoryFound

    ; Passes over the volumes that aren't in a drive.
    bsr.w FindVolume
    bne DirectoryFound
    move.w [MountedVolume::DRIVE,a2],d0
    ble NextDirectory
    DirectoryFound:
    move.w d1,[-2,a1]
    move.w d1,d0
    movem.l [a7]+,d1/a2
    cmp.w [a1],d0
    bge NoFile
    tst.w [0,a1,d0.w]
    beq NoFile
    moveq #0,d0
    move.b [IoParam::TRAP + 1,a0],d0
    movea.l [IoParam::ROUTINE,a0],a1
    jmp [a1]
    NoFile:
    moveq #ERROR_NO_FILE,d0
    SearchDone:
    bclr #NO_SEARCH_NOW_BIT,[FileFlags].w
    move.l [FileDoneHook].w,d2
    ble HookDone
    movea.l d2,a1
    jsr [a1]

    ; Another file system's volume: gives it the call, with the trap word as it was and a call's number in D0.
    HookDone:
    cmpi.w #ERROR_EXTERNAL,d0
    bne Remove
    move.l [ToExtFS].w,d2
    ble Remove
    movea.l d2,a1
    movea.l [FSQHdr + Queue::HEAD].w,a0
    cmpi.w #FILE_REQUEST,[IoParam::TYPE,a0]
    bne.w StopFileSystem
    tst.w [IoParam::TRAP,a0]
    blt CallExternal
    moveq #0,d0
    move.b [IoParam::TRAP + 1,a0],d0
    clr.b [IoParam::TRAP + 1,a0]
    ori.w #Traps::HFSDispatch,[IoParam::TRAP,a0]
    CallExternal:
    jsr [a1]

    ; Takes the call out of the queue, gives it its result, and calls its completion routine.
    Remove:
    move sr,-[a7]
    ori #INTERRUPTS_HELD,sr
    clr.w [FSQHdr].w
    movea.l [FSQHdr + Queue::HEAD].w,a0
    cmpi.w #FILE_REQUEST,[IoParam::TYPE,a0]
    bne.w StopFileSystem
    move.l [a0],[FSQHdr + Queue::HEAD].w
    bne Removed
    clr.l [FSQHdr + Queue::TAIL].w
    Removed:
    move [a7]+,sr
    move.w d0,[IoParam::RESULT,a0]
    move.l [IoParam::COMPLETION,a0],d1
    beq CompletionDone
    movea.l d1,a1
    tst.w d0
    jsr [a1]
    CompletionDone:
    move sr,-[a7]
    ori #INTERRUPTS_HELD,sr
    tst.l [FSQHdr + Queue::HEAD].w
    bne.w QueueFileCall::RunNext
    move [a7]+,sr
    rts
.endproc

;; Takes all calls but the one that runs out of the File Manager's queue: the InitQueue trap.
;; Out: d0 = 0
;; Keeps: d1-d7, a1-a7
.proc InitQueue
    move sr,-[a7]
    ori #INTERRUPTS_HELD,sr
    move.l [FSQHdr + Queue::HEAD].w,d0
    beq Emptied
    movea.l d0,a0
    clr.l [a0]
    move.l a0,[FSQHdr + Queue::TAIL].w
    Emptied:
    moveq #0,d0
    move [a7]+,sr
    rts
.endproc

;; Asks for the disk of the volume that a call needs, <CallVolume>, and then makes the call again. An alert says which,
;; and waits for a disk; any but the right one can come, as the call then asks again. With a period, with the Command
;; key held, the user gives up, and Command, Shift and 1 or 2 eject a drive's disk. In the Macintosh SE they don't, by a
;; mistake: it takes the character for the digit's value, while its keyboard map gives the digit.
;; In: a0 = the call's parameter block, a5 = where the address of QuickDraw's variable for the current port is
;; Out: d0 = the call's result, or <ERROR_VOLUME_OFFLINE> when the user gave up or a disk didn't fit in memory
.proc AskForDisk
    movem.l d0-d7/a0-a3/a6,-[a7]

    ; Keeps the call's trap word, as code: the trap and a return.
    lea [RepeatedTrap].w,a1
    move.w [IoParam::TRAP,a0],[a1]+
    move.w #RTS_OPCODE,[a1]
    bsr.w MakeParameterBlock
    move.l a0,d7 ; a parameter block

    ; A volume whose disk was ejected has its drive's number in place of the driver's; one that is only offline has it
    ; negated, and its disk may be there.
    movea.l [CallVolume].w,a2
    move.w [MountedVolume::DRIVER,a2],d3
    bpl Ask
    neg.w d3
    move.w d3,[IoParam::VOLUME,a0]
    Trap MountVol
    bne Ask
    moveq #0,d3
    bra.w Finish
    Ask:
    move.l #ASK_TOP_LEFT,[DSAlertRect].w
    move.l #ASK_BOTTOM_RIGHT,[DSAlertRect + 4].w

    ; D4 is the current port, and D5 the stack before the screen's copy; both are 0 without.
    moveq #0,d4
    moveq #0,d5
    tst.b [NoQuickDraw].w
    bne ShowAlert
    movea.l [a5],a0
    move.l [a0],d4
    move.l a7,d0
    subi.l #ASK_STACK_BYTES,d0
    movea.l [ApplZone].w,a0
    cmp.l [a0],d0
    ble ShowAlert

    ; Makes a bit map at D6, with its bits after it, and a port, and copies what is under the alert.
    move.l a7,d5
    addi.l #ASK_STACK_LEFT,d0
    movea.l d0,a7
    move.l d0,d6
    movea.l a7,a0
    pea [BIT_MAP_BYTES,a0]
    move.l [a7]+,[a0]+
    move.w #ASK_ROW_BYTES,[a0]+
    clr.l [a0]+
    move.l #ASK_HEIGHT << 16 | ASK_WIDTH,[a0]+
    suba.w #PORT_BYTES + 8,a7
    movea.l a7,a6
    jsr [MakeAlertRegions,pc]
    move.l a7,-[a7]
    Trap InitPort
    movea.l [a5],a0
    move.l a6,[a0]
    pea [QuickDrawGlobals::SCREEN,a0]
    move.l d6,-[a7]
    pea [DSAlertRect].w
    movea.l d6,a0
    pea [BitMap::BOUNDS,a0]
    clr.w -[a7]
    clr.l -[a7]
    Trap CopyBits
    ShowAlert:
    moveq #SystemError::INSERT_DISK,d0
    Trap SysError

    ; Ejects the disk that is in the volume's drive, if there is one that can be.
    move.l [DrvQHdr + Queue::HEAD].w,d0
    NextDrive:
    beq WaitForEvent
    movea.l d0,a1
    cmp.w [Drive::NUMBER,a1],d3
    beq DriveFound
    move.l [a1],d0
    bra NextDrive
    DriveFound:
    move.b [DRIVE_DISK,a1],d0
    cmpi.b #DISK_IN_DRIVE,d0
    beq EjectIt
    cmpi.b #DISK_USED,d0
    bne WaitForEvent
    EjectIt:
    move.w d3,d1
    EjectWrongDisk:
    moveq #EJECT_WRONG_DISK,d2
    bsr.w EjectDrive
    WaitForEvent:
    suba.w #EVENT_RECORD_BYTES,a7
    NextEvent:
    move.w #KEY_AND_DISK_EVENTS,d0
    movea.l a7,a0
    Trap GetOSEvent
    bne NextEvent
    move.l [EventRecord::MESSAGE,a7],d0
    move.w [a7],d3
    move.w [EventRecord::MODIFIERS,a7],d1
    adda.w #EVENT_RECORD_BYTES,a7
    subq.w #DISK_INSERTED,d3 ; also 0 for having the disk
    beq DiskCame

    ; A key.
    cmpi.b #'.',d0
    beq Period
    .if SE_ROM = 0
    cmpi.b #2,d0
    bhi WaitForEvent
    tst.b d0
    beq WaitForEvent
    .endif
    moveq #MODIFIER_KEYS,d2
    lsr.w #8,d1
    and.b d1,d2
    subq.b #COMMAND_SHIFT,d2
    bne WaitForEvent
    .if SE_ROM
    cmpi.b #2,d0
    bgt WaitForEvent
    tst.b d0
    bmi WaitForEvent
    bne HasDrive
    moveq #3,d0
    HasDrive:
    .else
    moveq #EJECT_BY_KEYS,d2
    .endif
    move.b d0,d1
    .if SE_ROM
    moveq #1,d2
    movea.l [EjectDriveVector].w,a0
    jsr [a0]
    .else
    bsr.w EjectDrive
    .endif
    bra WaitForEvent
    Period:
    btst #COMMAND_KEY_BIT,d1
    beq WaitForEvent
    bra TakeDown

    ; A disk: the message has its drive.
    DiskCame:
    movea.l d7,a0
    move.w d0,[IoParam::VOLUME,a0]
    move.w d0,d1
    Trap MountVol
    beq TakeDown
    cmpi.w #ERROR_NO_MEMORY,d0
    bne EjectWrongDisk
    moveq #-1,d3

    ; Takes the alert down: puts back what was under it, or has the windows drawn again.
    TakeDown:
    tst.l d5
    beq NoCopy
    move.l d6,-[a7]
    movea.l [a5],a0
    move.l a6,[a0]
    pea [QuickDrawGlobals::SCREEN,a0]
    movea.l d6,a0
    pea [BitMap::BOUNDS,a0]
    pea [DSAlertRect].w
    clr.w -[a7]
    clr.l -[a7]
    Trap CopyBits
    movea.l d5,a7
    bra RestorePort
    NoCopy:
    clr.b [AlertUncovered].w
    tst.l d4
    beq Finish
    RestorePort:
    move.l d4,-[a7]
    Trap SetPort
    Finish:
    bset #7,[DSAlertRect].w
    adda.w #PARAMETER_BLOCK_BYTES,a7
    tst.w d3
    movem.l [a7]+,d0-d7/a0-a3/a6
    beq CallAgain
    moveq #ERROR_VOLUME_OFFLINE,d0
    rts

    ; Makes the call again. A trap word that <StartFileCall> changed gets its high four bits and <HfsDispatch>'s low
    ; byte again, and D0 the call's number.
    CallAgain:
    move.w [IoParam::TRAP,a0],d0
    bgt CallHfs
    jmp [RepeatedTrap].w
    CallHfs:
    ori.b #Traps::HFSDispatch >> 8 & $F0,[RepeatedTrap].w
    move.b #Traps::HFSDispatch & $FF,[RepeatedTrap + 1].w
    andi.w #$00FF,d0
    jmp [RepeatedTrap].w
.endproc

;; Ejects a drive's disk, with a beep if the drive can't. <EjectHook> is asked first, and can keep it from that.
;; In: d1 = the drive's number, a word, d2 = why, a word: <EJECT_BY_KEYS> or <EJECT_WRONG_DISK>
;; Keeps: d2-d7, a2-a7
.proc EjectDrive
    bsr.w MakeParameterBlock
    move.w d1,[IoParam::VOLUME,a0]

    ; A Pascal function of the drive and the reason. It returns whether to eject the disk here.
    move.l [EjectHook].w,d0
    ble EjectHere
    movem.l d2/a0-a2,-[a7]
    clr.w -[a7]
    move.w d1,-[a7]
    move.w d2,-[a7]
    movea.l d0,a0
    jsr [a0]
    tst.b [a7]+
    movem.l [a7]+,d2/a0-a2
    beq Done
    EjectHere:
    Trap Eject
    beq Done
    move.w #EJECT_BEEP_TICKS,-[a7]
    Trap SysBeep
    Done:
    adda.w #PARAMETER_BLOCK_BYTES,a7
    rts
.endproc
