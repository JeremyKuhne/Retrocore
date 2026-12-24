; retrocore: style=strict
;; Macintosh Plus and SE ROMs: the Operating System's Event Manager ($4026EC-$402851 and $403EE6-$40404B)
;;
;; The event queue: what the user and the system do, such as a key going down, until a program takes it out. Its entries
;; are in <EventBuffer>, made by <InitEventQueue>. When all are in use, a new event takes the place of the oldest.
;;
;; *Inside Macintosh* (INSIDEMAC3) has the layouts of an event and of the queue's entries.

;; An event as a program gets it, as offsets. The queue's entries have it from <EventEntry::KIND> on.
.enum EventRecord
    ;; What happened: a word, such as <KEY_DOWN>.
    ;; Also: evtNum (INSIDEMAC3)
    KIND = 0
    ;; More about it: a long, whose meaning is by the kind.
    ;; Also: evtMessage (INSIDEMAC3)
    MESSAGE = 2
    ;; The tick it happened at.
    ;; Also: evtTicks (INSIDEMAC3)
    TICKS = 6
    ;; Where the mouse was, a point.
    ;; Also: evtMouse (INSIDEMAC3)
    MOUSE = 10
    ;; Which of the Command, Shift, Caps Lock and Option keys were held, from bit 0 up: a byte.
    ;; Also: evtMeta (INSIDEMAC3)
    MODIFIERS = 14
    ;; <MouseButton> then: a byte.
    ;; Also: evtMBut (INSIDEMAC3)
    BUTTON = 15
.endenum

;; An entry of the event queue, as offsets.
.enum EventEntry
    ;; The next entry, or 0, as <Task::NEXT>.
    NEXT = 0
    ;; What kind of queue it is for, a word, as <Task::TYPE>: <EVENT_QUEUE>.
    TYPE = 4
    ;; The event, an <EventRecord>, which starts with what happened: a word, or <FREE_ENTRY>.
    ;; Also: evtQWhat (INSIDEMAC3)
    KIND = 6
.endenum

;; What <EventEntry::TYPE> has.
;; Also: evType (INSIDEMAC3)
EVENT_QUEUE = 4

;; What <EventEntry::KIND> has while the entry isn't used.
FREE_ENTRY = -1

;; What <PostEvent> returns for a kind of event that <SysEvtMask> leaves out.
;; Also: evtNotEnb (INSIDEMAC3)
EVENT_NOT_WANTED = 1

;; The event for a key that repeats.
;; Also: autoKey (INSIDEMAC3)
KEY_REPEATED = 5

;; Puts an event in the event queue: the PostEvent trap.
;; In: a0 = what happened, a word, d0 = the event's message
;; Out: d0 = 0, or <EVENT_NOT_WANTED>, a0 = the queue's entry, unless it wasn't wanted
;; Keeps: d3-d7, a2-a7
.proc PostEvent
    move.w [SysEvtMask].w,d2
    move.w a0,d1
    btst d1,d2
    bne Wanted
    moveq #EVENT_NOT_WANTED,d0
    rts
    Wanted:
    move sr,-[a7]
    move.l d0,-[a7]
    move.w a0,-[a7]

    ; Looks for a free entry. A0 is at the entries' event, and first at that of the one before the buffer.
    movea.l [EventBuffer].w,a0
    addq.l #EventEntry::KIND,a0
    moveq #EVENT_BYTES,d0
    moveq #FREE_ENTRY,d1
    suba.w d0,a0
    move.w [EventLimit].w,d2
    .if SE_ROM
    ori #INTERRUPTS_HELD,sr
    .else
    ori #LEVEL_1_HELD,sr
    .endif
    NextEntry:
    adda.w d0,a0
    cmp.w [a0],d1
    dbeq d2,NextEntry
    lea [EventQueue].w,a1
    beq EntryFound

    ; None is free: the queue's first gives way.
    movea.l [Queue::HEAD,a1],a0
    move.l [a0],[Queue::HEAD,a1]
    addq.l #EventEntry::KIND,a0
    EntryFound:
    move.w [a7]+,[a0]
    move.l [a7]+,[EventRecord::MESSAGE,a0]
    bsr FillEvent
    subq.l #EventEntry::KIND,a0
    move.w #EVENT_QUEUE,[EventEntry::TYPE,a0]
    jsr [Enqueue,pc]
    move [a7]+,sr
    moveq #0,d0
    rts
.endproc

;; Fills in an event with the time, the mouse and the keys that are held.
;; In: a0 = the event (<EventRecord>)
;; Keeps: d0, d2-d7, a0-a7
.proc FillEvent
    move.l [Ticks].w,[EventRecord::TICKS,a0]
    move.l [MousePosition].w,[EventRecord::MOUSE,a0]
    move.w [KeysHeld + 6].w,d1
    rol.w #1,d1
    move.b d1,[EventRecord::MODIFIERS,a0]
    move.b [MouseButton].w,[EventRecord::BUTTON,a0]
    rts
.endproc

;; Gets the oldest event of the kinds asked for, and leaves it in the queue: the OSEventAvail trap. When there is none
;; and a key has been held long enough, posts <KEY_REPEATED> first.
;; In: d0 = the kinds, a word with a bit for each, a0 = where to put the event (<EventRecord>)
;; Out: d0 = 0, or -1 when there is none and the event has only the time, the mouse and the keys, zero = set for an
;; event, a1 = its entry in the queue
;; Keeps: d3-d7, a0, a2-a7
.proc OSEventAvail
    lea [EventQueue].w,a1
    move sr,-[a7]
    .if SE_ROM
    ori #INTERRUPTS_HELD,sr
    .else
    ori #LEVEL_1_HELD,sr
    .endif
    move.l [Queue::HEAD,a1],d1
    beq NoneThere
    NextEntry:
    movea.l d1,a1
    move.w [EventEntry::KIND,a1],d1
    btst d1,d0
    bne Found
    move.l [a1],d1
    bne NextEntry

    ; Does a key repeat?
    NoneThere:
    and.w [SysEvtMask].w,d0
    .if SE_ROM
    tst.l [HeldKeyMessage].w
    .else
    tst.w [RepeatingKey].w
    .endif
    beq None
    btst #KEY_REPEATED,d0
    beq None
    move.l [Ticks].w,d1
    move.l d1,d2
    sub.l [KeyDownTicks].w,d1
    cmp.w [KeyThresh].w,d1
    blt None
    sub.l [KeyRepeatTicks].w,d2
    cmp.w [KeyRepThresh].w,d2
    blt None
    move.l [Ticks].w,[KeyRepeatTicks].w
    move.l a0,-[a7]
    movea.w #KEY_REPEATED,a0
    moveq #0,d0
    .if SE_ROM
    move.l [HeldKeyMessage].w,d0
    .else
    move.w [RepeatingKey].w,d0
    .endif
    bsr.w PostEvent
    movea.l a0,a1
    movea.l [a7]+,a0
    Found:
    move [a7]+,sr
    moveq #EVENT_RECORD_BYTES / 4,d0
    movem.l a0-a1,-[a7]
    addq.l #EventEntry::KIND,a1
    NextLong:
    move.l [a1]+,[a0]+
    subq.w #1,d0
    bne NextLong
    movem.l [a7]+,a0-a1
    rts
    None:
    bsr.w FillEvent
    move [a7]+,sr
    clr.w [a0]
    clr.l [EventRecord::MESSAGE,a0]
    moveq #-1,d0
    rts
.endproc

;; Takes the oldest event of the kinds asked for out of the queue: the GetOSEvent trap.
;; In: d0 = the kinds, a word with a bit for each, a0 = where to put the event (<EventRecord>)
;; Out: d0 = 0, or -1 when there is none, zero = set for an event
;; Keeps: d3-d7, a2-a7
.proc GetOSEvent
    bsr.w OSEventAvail
    bne Done
    movea.l a1,a0
    lea [EventQueue].w,a1
    bsr RemoveEvent
    moveq #0,d0
    Done:
    rts
.endproc

;; Takes an entry out of the event queue, and marks it as free.
;; In: a0 = the entry, a1 = <EventQueue>
;; Keeps: d1-d7, a0-a7
.proc RemoveEvent
    jsr [Dequeue,pc]
    move.w #FREE_ENTRY,[EventEntry::KIND,a0]
    rts
.endproc

;; Takes events out of the queue without looking at them, up to one that stops it: the FlushEvents trap. Of the kinds
;; asked for, those that <RemovableEvents> leaves out stay. Also has the fonts' widths looked up again.
;; In: d0 = the kinds to take out, a word with a bit for each, and in the high word the kinds that stop it
;; Out: d0 = the kind that stopped it, or 0
;; Keeps: d3-d7, a2-a7
.proc FlushEvents
    move sr,-[a7]
    movem.l d3-d4,-[a7]
    moveq #-1,d1
    move.l d1,[LastExtraSpace].w
    move.l d0,d1
    swap d1
    move.w d0,d4
    and.w [RemovableEvents].w,d4
    lea [EventQueue].w,a1
    .if SE_ROM
    ori #INTERRUPTS_HELD,sr
    .else
    ori #LEVEL_1_HELD,sr
    .endif
    move.l [Queue::HEAD,a1],d3
    beq End
    NextEntry:
    movea.l d3,a0
    move.l [a0],d3
    move.w [EventEntry::KIND,a0],d2
    btst d2,d1
    bne Stopped
    btst d2,d4
    beq Kept
    bsr RemoveEvent
    Kept:
    tst.l d3
    bne NextEntry
    End:
    moveq #0,d2
    Stopped:
    movem.l [a7]+,d3-d4
    move.w d2,d0
    ext.l d0
    move [a7]+,sr
    rts
.endproc
