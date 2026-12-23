; retrocore: style=strict
;; Macintosh 64K ROM: the File Manager's queue ($4038D4-$4039B7)
;;
;; The File Manager works on one call at a time. A trap's routine starts with <StartFileCall>, which puts the caller's
;; parameter block in the queue, <FSQHdr>, with the rest of the routine as what to run, and runs it once it is the
;; first; the routine ends with <FinishFileCall>, which gives the caller the result and runs the next.
;;
;; A routine that has to wait for the disk returns to what called it, which can be the program. It goes on when the
;; disk's driver calls a completion routine. So only one return address may be on the stack where a block is read or
;; written, and what is above it takes its own off first and keeps it in an address register: see <KeepCallRegisters>.
;;
;; *Inside Macintosh*, Volume II (INSIDEMAC2), has the calls and the parameter blocks.

;; Of <FSQHdr>'s first byte, set while a call runs.
FILE_CALL_RUNS_BIT = 0

;; What <IoParam::TYPE> has in the File Manager's queue.
;; Also: fsQType (INSIDEMAC3)
FILE_REQUEST = 5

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

;; The event for a disk that is put in.
;; Also: diskEvt (INSIDEMAC3)
DISK_INSERTED = 7

;; Before <Drive>, the byte for the disk: 0 for none, <DISK_IN_DRIVE> or <DISK_USED> for one that can be ejected.
DRIVE_DISK = -3

;; In <DRIVE_DISK>, a disk that is in the drive.
DISK_IN_DRIVE = 1

;; In <DRIVE_DISK>, a disk in the drive that has been read or written.
DISK_USED = 2

;; As <StartFileCall>, for a call that always waits for its end. Goes on into it.
.proc StartWaitingFileCall
    bclr #ASYNCHRONOUS_BIT,d1
.endproc

;; Puts a call of the File Manager in the queue, with what follows the call of this as what to run. Doesn't return
;; there: it returns to the trap's caller, once the call is done, or at once for an asynchronous one.
;; In: a0 = the parameter block, d1 = the trap word, (a7) = what to run
;; Out: d0 = the result, or 0 for an asynchronous call that another is ahead of
.proc StartFileCall
    move.l [FileCallHook].w,d2
    ble HookDone
    movea.l d2,a1
    jsr [a1]
    HookDone:
    move.w #1,[IoParam::RESULT,a0]
    move.w d1,[IoParam::TRAP,a0]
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

    ; The volume's disk isn't in a drive: goes to the routine at <DiskSwitchHook>, if there is one. This ROM has none.
    cmpi.w #ERROR_VOLUME_OFFLINE,d0
    bne Done
    move.l [DiskSwitchHook].w,-[a7]
    bgt Done
    addq.w #4,a7
    Done:
    rts
.endproc

;; Puts a call in the File Manager's queue, and runs it when no other does.
;; In: a0 = the parameter block
;; Out: d0 = 0 when another runs
.proc QueueFileCall
    lea [FSQHdr].w,a1
    jsr [Enqueue,pc]
    move sr,-[a7]
    ori #INTERRUPTS_HELD,sr

    ; With the status register to go back to on the stack.
    RunNext:
    bset #FILE_CALL_RUNS_BIT,[FSQHdr].w
    beq Run
    moveq #0,d0
    rte
    Run:
    move [a7]+,sr
    movea.l [FSQHdr + Queue::HEAD].w,a0
    movea.l [IoParam::ROUTINE,a0],a1
    movem.l d3-d7/a2-a6,-[a7]
    jsr [a1]
    movem.l [a7]+,d3-d7/a2-a6
    rts
.endproc

;; Ends the File Manager's call: takes it out of the queue, gives it its result, calls its completion routine, and runs
;; the next one.
;; In: d0 = the result, a word
.proc FinishFileCall
    move.l [FileDoneHook].w,d2
    ble Remove
    movea.l d2,a1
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
    bne QueueFileCall::RunNext
    rte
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
    rte
.endproc
