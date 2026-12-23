; retrocore: style=strict
;; Macintosh Plus and SE ROMs: queues and interrupts ($4019CA-$401C89 and $402AB6-$402CB5)
;;
;; The Operating System's queues, whose routines every manager uses, and the handlers of the three interrupts: the
;; VIA's, the SCC's, and both at once. A handler finds its chip's reason, and calls the routine for it from <Lvl1DT>,
;; <Lvl2DT> or <ExtStsDT>. The vertical blanking's, 60 times a second, does the system's regular work: the ticks, the
;; cursor, in the Macintosh Plus the mouse's button and the keyboard, and the tasks that programs add with <VInstall>.
;;
;; *Inside Macintosh* (INSIDEMAC3) has the queues' and the tasks' layouts.

;; A queue's header, as offsets.
.enum Queue
    ;; Flags, a word, for the queue's owner.
    ;; Also: qFlags (INSIDEMAC3)
    FLAGS = 0
    ;; The first entry, or 0.
    ;; Also: qHead (INSIDEMAC3)
    HEAD = 2
    ;; The last entry, or 0.
    ;; Also: qTail (INSIDEMAC3)
    TAIL = 6
.endenum

;; An entry of a queue, as offsets, and what a task of the vertical blanking's has.
.enum Task
    ;; The next entry, or 0.
    ;; Also: qLink (INSIDEMAC3)
    NEXT = 0
    ;; What kind of queue it is for: a word.
    ;; Also: qType (INSIDEMAC3)
    TYPE = 4
    ;; The task's routine.
    ;; Also: vblAddr (INSIDEMAC3)
    ROUTINE = 6
    ;; The ticks until the routine is called, which it sets again to be called again: a word.
    ;; Also: vblCount (INSIDEMAC3)
    COUNT = 10
    ;; How far the task's calls are to be from those of others with the same count: a word.
    ;; Also: vblPhase (INSIDEMAC3)
    PHASE = 12
.endenum

;; What <Task::TYPE> has in the vertical blanking's queue.
;; Also: vType (INSIDEMAC3)
VERTICAL_BLANKING_TASK = 1

;; The result when an entry isn't in the queue.
;; Also: qErr (INSIDEMAC3)
ERROR_NOT_IN_QUEUE = -1

;; The result for a task whose <Task::TYPE> is another queue's.
;; Also: vTypErr (INSIDEMAC3)
ERROR_WRONG_TYPE = -2

;; Of <VBLQueue>'s first byte, set while the vertical blanking's work is done.
;; Also: inVBL (INSIDEMAC3)
IN_VERTICAL_BLANKING_BIT = 6

;; The status register's bits that hold off the interrupts of levels 1 to 3.
INTERRUPTS_HELD = $0300

;; The status register's bits that hold off the level 1 interrupt.
LEVEL_1_HELD = $0100

;; The bit of the VIA's interrupt flags that the clock chip sets each second.
SECOND_BIT = 0

;; Of <AlarmState>, set once <FlashAlarm> has looked since the last second.
ALARM_SEEN_BIT = 5

;; Of <AlarmState>, clear when the alarm has gone off.
ALARM_WAITING_BIT = 1

;; What the SCC has in its interrupt vector for the interrupt's channel and reason.
SCC_REASON_MASK = $0E

;; The first of those reasons that is channel A's. Those below are channel B's.
SCC_FIRST_REASON_A = 8

;; The SCC's register for the interrupt's vector, which channel B gives with the reason in it.
SCC_VECTOR = 2

;; The SCC's register that turns on the interrupts for each of a channel's external and status lines.
SCC_STATUS_INTERRUPTS = 15

;; The SCC's command that lets a channel's lines interrupt again.
SCC_RESET_STATUS = $10

;; Of a channel's status, the DCD line, which has the mouse's movement in the Macintosh Plus.
SCC_CARRIER_DETECT = $08

;; The ticks that the mouse's button must stay as it is before another change counts.
BUTTON_TICKS = 3

;; The event for the mouse's button going down.
;; Also: mouseDown (INSIDEMAC3)
MOUSE_DOWN = 1

;; The event for the mouse's button going up.
;; Also: mouseUp (INSIDEMAC3)
MOUSE_UP = 2

;; The SCSI chip, where it is read (<ScsiRead>). In the Macintosh Plus's ROM, <ViaInterrupt> has code for its interrupt,
;; which only the first revision runs.
.if SE_ROM
ScsiBase = $5FF000
.else
ScsiBase = $580000
.endif

;; Of the SCSI chip's status, that it asks for an interrupt.
SCSI_INTERRUPT_BIT = 4

;; Puts an entry at the end of a queue: the Enqueue trap.
;; In: a0 = the entry, a1 = the queue's header
;; Keeps: d0-d7, a0-a7
.proc Enqueue
    move sr,-[a7]
    addq.w #Queue::HEAD,a1
    ori #INTERRUPTS_HELD,sr
    clr.l [a0]
    tst.l [a1]+
    bne NotEmpty

    ; The first entry is the last too.
    move.l a0,[a1]
    move.l a0,-[a1]
    bra Done
    NotEmpty:
    move.l a2,-[a7]
    movea.l [a1],a2
    move.l a0,[a2]
    move.l a0,[a1]
    movea.l [a7]+,a2
    subq.w #Queue::TAIL - Queue::HEAD,a1
    Done:
    subq.w #Queue::HEAD,a1
    move [a7]+,sr
    rts
.endproc

;; Takes an entry out of a queue: the Dequeue trap.
;; In: a0 = the entry, a1 = the queue's header
;; Out: d0 = 0, or <ERROR_NOT_IN_QUEUE>
;; Keeps: d1-d7, a0-a7
.proc Dequeue
    move sr,-[a7]
    movem.l a2-a3,-[a7]
    ori #INTERRUPTS_HELD,sr

    ; A3 goes along the entries, and A2 is the one before. The first has itself.
    movea.l [Queue::HEAD,a1],a2
    movea.l a2,a3
    Next:
    cmpa.l a3,a0
    beq Found
    movea.l a3,a2
    movea.l [a2],a3
    cmpa.l [Queue::TAIL,a1],a2
    bne Next
    moveq #ERROR_NOT_IN_QUEUE,d0
    bra Done
    Found:
    cmpa.l a2,a3
    bne NotFirst
    move.l [a2],[Queue::HEAD,a1]
    bne Removed
    clr.l [Queue::TAIL,a1]
    Removed:
    moveq #0,d0
    Done:
    movem.l [a7]+,a2-a3
    move [a7]+,sr
    rts
    NotFirst:
    move.l [a3],[a2]
    cmpa.l [Queue::TAIL,a1],a3
    bne Removed
    move.l a2,[Queue::TAIL,a1]
    bra Removed
.endproc

;; Empties a queue.
;; In: a1 = the queue's header
;; Keeps: d0-d7, a0-a7
.proc ClearQueue
    clr.w [a1]+
    clr.l [a1]+
    clr.l [a1]
    subq.w #Queue::TAIL,a1
    rts
.endproc

;; The level 1 interrupt's handler: the VIA's. Calls the routine in <Lvl1DT> for the lowest of the VIA's flags that is
;; set and enabled, or the last one, bit 7's, for none. In the Macintosh Plus's first revision it returns at once when
;; the SCSI chip asks for an interrupt.
.proc ViaInterrupt
    movem.l d0-d3/a0-a3,-[a7]
    .if SE_ROM = 0

    ; The first revision looks at the SCSI chip's interrupt here. In the others a branch that is always taken goes over
    ; it.
    tst.b [HardwareFlags].w
    .if REVISION = 1
    beq NoScsi
    .else
    bra NoScsi
    .endif
    movea.l #ScsiBase,a0
    btst #SCSI_INTERRUPT_BIT,[ScsiRead::STATE,a0]
    beq NoScsi
    tst.b [ScsiRead::RESET_INTERRUPT,a0]
    bra Done
    .endif
    NoScsi:
    lea [Lvl1DT - 4].w,a0
    movea.l [ViaAddress].w,a1
    move.b [Via::INTERRUPT_FLAGS,a1],d0
    and.b [Via::INTERRUPT_ENABLE,a1],d0
    bset #7,d0
    NextFlag:
    addq.l #4,a0
    lsr.b #1,d0
    bcc NextFlag
    movea.l [a0],a0
    jsr [a0]
    Done:
    movem.l [a7]+,d0-d3/a0-a3
    rte
.endproc

;; The level 2 interrupt's handler: the SCC's. Calls the routine in <Lvl2DT> for the channel and the reason, with the
;; channel's control registers in A0, for reads, and A1, for writes. Goes on into <ReturnFromInterrupt>.
.proc SccInterrupt
    movem.l d0-d3/a0-a3,-[a7]
    movea.l [SCCRd].w,a0

    ; A read has the next write go to register 0.
    move.b [a0],d0
    movea.l [SCCWr].w,a1
    move.b #SCC_VECTOR,[a1]
    lea [Lvl2DT].w,a2
    moveq #SCC_REASON_MASK,d0
    and.b [a0],d0
    cmpi.b #SCC_FIRST_REASON_A,d0
    blt ChannelFound
    addq.w #SCC_CHANNEL_A,a0
    addq.w #SCC_CHANNEL_A,a1
    ChannelFound:
    add.w d0,d0
    movea.l [0,a2,d0.w],a2
    jsr [a2]
    movem.l [a7]+,d0-d3/a0-a3
.endproc

;; The level 3 interrupt's handler, which only returns.
.proc ReturnFromInterrupt
    rte
.endproc

;; The handler of channel B's external and status interrupts: for the DCD line, the mouse's movement down and up in the
;; Macintosh Plus, or else the serial driver's.
;; In: a0 = the channel's control register for reads, a1 = the same for writes
.proc SccStatusB
    move.b [a0],d0 ; the lines as they were at the interrupt
    lea [SccLinesB].w,a3
    lea [ExtStsDT].w,a2
    bra SccStatusA::ChannelFound
.endproc

;; The handler of channel A's external and status interrupts: for the DCD line, the mouse's movement across in the
;; Macintosh Plus, or else the serial driver's.
;; In: a0 = the channel's control register for reads, a1 = the same for writes
.proc SccStatusA
    move.b [a0],d0 ; the lines as they were at the interrupt
    lea [SccLinesA].w,a3
    lea [ExtStsDT + 8].w,a2

    ; Which lines have changed since the last time, of those that interrupt. When it is only DCD, its routine is the
    ; second of the channel's two in <ExtStsDT>.
    ChannelFound:
    move.b #SCC_STATUS_INTERRUPTS,[a1]
    move.b [a3],d1
    move.b d0,[a3]
    eor.b d0,d1
    and.b [a0],d1
    cmpi.b #SCC_CARRIER_DETECT,d1
    bne HandlerFound
    addq.w #4,a2
    HandlerFound:
    move.b #SCC_RESET_STATUS,[a1]
    movea.l [a2],a2
    jmp [a2]
.endproc

;; The VIA's handler for the clock chip's second: counts <Time>, and has the alarm go off when its time is past. The
;; alarm is on while the top bit of <SPVolCtl> is set.
;; In: a1 = <ViaBase>
.proc SecondInterrupt
    addq.l #1,[Time].w
    move.b #1 << SECOND_BIT,[Via::INTERRUPT_FLAGS,a1]
    bclr #ALARM_SEEN_BIT,[AlarmState].w
    tst.b [SPVolCtl].w
    bpl NoHandler
    move.l [SPAlarm].w,d0
    beq NoHandler
    cmp.l [Time].w,d0
    bhi NoHandler
    bclr #ALARM_WAITING_BIT,[AlarmState].w
.endproc

;; An interrupt's handler that does nothing.
.proc NoHandler
    rts
.endproc

;; The VIA's handler for the screen's vertical blanking. It lets other interrupts through while it works; when it takes
;; longer than a frame, the next one only counts a tick.
;; In: a1 = <ViaBase>
.proc VerticalBlanking
    addq.l #1,[Ticks].w
    move.b #1 << VERTICAL_BLANKING_BIT,[Via::INTERRUPT_FLAGS,a1]
    move #INTERRUPTS_ON,sr
    bset #IN_VERTICAL_BLANKING_BIT,[VBLQueue].w
    bne NoHandler

    ; Notes the stack's lowest place, and stops a program whose stack is in its heap: a zone starts with its end.
    move.l [StackLow].w,d0
    beq StackChecked
    cmpa.l d0,a7
    .if SE_ROM
    bcc StackNoted
    .else
    bcc.w StackNoted
    .endif
    move.l a7,[StackLow].w
    StackNoted:
    movea.l [ApplZone].w,a1
    cmpa.l [a1],a7
    .if SE_ROM
    bcc StackChecked
    .else
    bcc.w StackChecked
    .endif
    moveq #SystemError::STACK_IN_HEAP,d0
    Trap SysError
    StackChecked:
    .if SE_ROM
    move.l [CursorTask].w,d0
    .else
    movea.l [CursorTask].w,a0
    jsr [a0]

    ; Every second tick, the mouse's button.
    btst #0,[Ticks + 3].w
    bne RunTasks
    moveq #MOUSE_DOWN,d0
    move.b [ViaBase + Via::BUFFER_B],d2
    asl.b #7 - PortB::MOUSE_BUTTON_BIT,d2
    bpl ButtonRead
    moveq #MOUSE_UP,d0
    ButtonRead:
    move.b [MouseButton].w,d1
    eor.b d2,d1
    bpl ButtonDone
    move.l [Ticks].w,d1
    sub.l [MouseButtonTicks].w,d1
    cmpi.l #BUTTON_TICKS,d1
    blt ButtonDone
    add.l d1,[RndSeed].w
    move.l [Ticks].w,[MouseButtonTicks].w
    andi.b #$80,d2
    move.b d2,[MouseButton].w
    movea.l d0,a0
    moveq #0,d0
    Trap PostEvent

    ; Every 32nd tick, the keyboard.
    ButtonDone:
    move.b [Ticks + 3].w,d0
    andi.b #32 - 1,d0
    bne RunTasks
    move.l [KeyboardTask].w,d0
    .endif
    beq RunTasks
    movea.l d0,a0
    jsr [a0]

    ; Counts each task down, and calls those that get to 0. One that doesn't set its count again is taken out of the
    ; queue.
    RunTasks:
    move.l [VBLQueue + Queue::HEAD].w,d0
    beq Done
    NextTask:
    movea.l d0,a0
    subq.w #1,[Task::COUNT,a0]
    bne TaskDone
    move.l a0,-[a7]
    movea.l [Task::ROUTINE,a0],a1
    jsr [a1]
    movea.l [a7]+,a0
    tst.w [Task::COUNT,a0]
    bne TaskDone
    lea [VBLQueue].w,a1
    jsr [Dequeue,pc]
    TaskDone:
    move.l [a0],d0
    bne NextTask
    Done:
    bclr #IN_VERTICAL_BLANKING_BIT,[VBLQueue].w
    rts
.endproc

.if SE_ROM = 0

;; The SCC's status handler for the mouse's movement across, on channel A: a line of the mouse's changed, and whether
;; its other line, on the VIA, is the same tells the direction.
;; In: d0 = the channel's status, whose bit 3 is the line
.proc MouseMovedAcross
    move.b [ViaBase + Via::BUFFER_B],d1

    ; Puts the line where the other is.
    add.w d0,d0
    eor.w d0,d1
    btst #PortB::MOUSE_X2_BIT,d1
    beq Left
    addq.w #1,[MouseMoved + 2].w
    move.b [CursorFollows].w,[CursorMoved].w
    rts
    Left:
    subq.w #1,[MouseMoved + 2].w
    move.b [CursorFollows].w,[CursorMoved].w
    rts
.endproc

;; The SCC's status handler for the mouse's movement down and up, on channel B, as <MouseMovedAcross> is for the other
;; direction.
;; In: d0 = the channel's status, whose bit 3 is the line
.proc MouseMovedDown
    move.b [ViaBase + Via::BUFFER_B],d1
    add.w d0,d0
    add.w d0,d0
    eor.w d0,d1
    btst #PortB::MOUSE_Y2_BIT,d1
    beq Down
    subq.w #1,[MouseMoved].w
    move.b [CursorFollows].w,[CursorMoved].w
    rts
    Down:
    addq.w #1,[MouseMoved].w
    move.b [CursorFollows].w,[CursorMoved].w
    rts
.endproc
.endif

;; Adds a task to those that the vertical blanking's handler calls: the VInstall trap. A task is called in the ticks
;; whose remainder, when they are divided by its count, is its phase, so that tasks with the same count can be spread
;; over different ticks. In the Macintosh SE one with the phase 0 just counts from now on.
;; In: a0 = the task (<Task>)
;; Out: d0 = 0, or <ERROR_WRONG_TYPE>
.proc VInstall
    cmpi.w #VERTICAL_BLANKING_TASK,[Task::TYPE,a0]
    beq RightType
    WrongType:
    moveq #ERROR_WRONG_TYPE,d0
    rts
    RightType:
    move.w [Task::COUNT,a0],d1
    .if SE_ROM
    beq Add
    tst.w [Task::PHASE,a0]
    .endif
    beq Add
    move sr,-[a7]
    ori #LEVEL_1_HELD,sr

    ; What is left when the ticks are divided by the count, the high word first, as the 68000 divides only to a word.
    move.l [Ticks].w,d0
    swap d0
    moveq #0,d2
    move.w d0,d2
    divu d1,d2
    swap d2
    move.w d2,d0
    swap d0
    divu d1,d0
    swap d0

    ; Adds to the count how far it is from there to the phase.
    sub.w [Task::PHASE,a0],d0
    neg.w d0
    bpl HasOffset
    add.w d1,d0
    HasOffset:
    add.w d0,[Task::COUNT,a0]
    move [a7]+,sr
    Add:
    lea [VBLQueue].w,a1
    jsr [Enqueue,pc]
    moveq #0,d0
    rts
.endproc

;; Takes a task out of those that the vertical blanking's handler calls: the VRemove trap.
;; In: a0 = the task (<Task>)
;; Out: d0 = 0, <ERROR_NOT_IN_QUEUE> or <ERROR_WRONG_TYPE>
;; Keeps: d1-d7, a0-a7
.proc VRemove
    cmpi.w #VERTICAL_BLANKING_TASK,[Task::TYPE,a0]
    bne VInstall::WrongType
    move.l a1,-[a7]
    lea [VBLQueue].w,a1
    jsr [Dequeue,pc]
    movea.l [a7]+,a1
    rts
.endproc
