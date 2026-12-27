; retrocore: style=strict

;; The queues of notes. The first 8 are the user's; 8 has the accompaniment's chords, 9 its bass and 10 its percussion.

;; Stops all sound at once and all queues' notes: R-call $00.
;; Out: A = 0, carry = clear
.proc Damp
    LD BC,32<<8|Sound::RELEASE
    LD A,$0F                            ; the fastest release
    NextOperator:
    CALL WriteKey::Register
    INC C
    DJNZ NextOperator
    LD BC,8<<8|Sound::KEY
    XOR A
    NextChannel:
    CALL WriteKey::Register
    INC A
    DJNZ NextChannel
    LD BC,QUEUES<<8
    NextQueue:
    PUSH BC
    LD B,C
    CALL StopNotes
    POP BC
    INC C
    DJNZ NextQueue
    LD C,0
    CALL SetChord
    RST ReturnOk
.endproc

;; Empties a queue and has all notes stopped of the instruments that play it: R-call $01.
;; In: B = the queue
;; Out: A = 0, carry = clear
.proc StopNotes
    LD A,B
    CP DRUM_QUEUE
    JR NZ,Empty
    LD A,Work::LAST_DRUMS
    LD HL,[WorkPointer]
    RST AddToPointer
    LD [HL],0
    Empty:
    LD A,B
    ADD A,A
    LD HL,[QueuesPointer]
    LD E,A
    RST FetchField
    EX DE,HL
    LD [HL],QUEUE_EMPTY|QUEUE_STOP
    INC HL
    XOR A
    LD [HL],A
    INC HL
    LD [HL],A
    RST ReturnOk
.endproc

;; Puts an event in a queue: R-call $02.
;;
;; The percussion's queue doesn't take an event with the same drums as the last.
;; In: B = the queue; DE = the event, as in <EventQueue::EVENTS>
;; Out: carry = set if the queue is full
.proc PutEvent
    LD A,B
    CP DRUM_QUEUE
    JR NZ,Put
    LD A,Work::LAST_DRUMS
    LD HL,[WorkPointer]
    RST AddToPointer
    LD A,[HL]
    CP D
    JR Z,Done
    LD [HL],D
    Put:
    LD HL,[QueuesPointer]
    LD A,B
    ADD A,A
    ADD A,L
    LD L,A
    JR NC,GotEntry
    INC H
    GotEntry:
    LD C,[HL]
    INC HL
    LD B,[HL]
    PUSH BC
    POP IX
    BIT 7,[IX+EventQueue::STATUS]
    JR NZ,Full
    LD A,[IX+EventQueue::WRITE_INDEX]
    ADD A,EventQueue::EVENTS
    LD L,A
    LD H,0
    ADD HL,BC
    LD [HL],E
    INC HL
    LD [HL],D
    LD A,[IX+EventQueue::WRITE_INDEX]
    ADD A,2
    CP .sizeof(EventQueue)-EventQueue::EVENTS
    JR NZ,GotNext
    XOR A
    GotNext:
    LD [IX+EventQueue::WRITE_INDEX],A
    CP [IX+EventQueue::READ_INDEX]
    JR NZ,NotFull
    SET 7,[IX+EventQueue::STATUS]
    NotFull:
    RES 0,[IX+EventQueue::STATUS]
    Done:
    RST ReturnOk
    Full:
    XOR A
    SCF
    RET
.endproc

;; Takes an event out of a queue: R-call $03, which the manual doesn't have.
;; In: B = the queue
;; Out: A = 0 and DE = the event; or A = 1 for none; or A = <EVENT_STOP_ALL> to stop all notes
.proc TakeEvent
    LD HL,[QueuesPointer]
    LD A,B
    ADD A,A
    ADD A,L
    LD L,A
    JR NC,GotEntry
    INC H
    GotEntry:
    LD C,[HL]
    INC HL
    LD B,[HL]
    PUSH BC
    POP IX
    LD A,[BC]
    BIT 1,A
    JR NZ,StopAll
    BIT 0,A
    JR NZ,Empty
    LD A,[IX+EventQueue::READ_INDEX]
    ADD A,EventQueue::EVENTS
    LD L,A
    LD H,0
    ADD HL,BC
    LD E,[HL]
    INC HL
    LD D,[HL]
    LD A,[IX+EventQueue::READ_INDEX]
    ADD A,2
    CP .sizeof(EventQueue)-EventQueue::EVENTS
    JR NZ,GotNext
    XOR A
    GotNext:
    LD [IX+EventQueue::READ_INDEX],A
    CP [IX+EventQueue::WRITE_INDEX]
    JR NZ,NotEmpty
    SET 0,[IX+EventQueue::STATUS]
    NotEmpty:
    RES 7,[IX+EventQueue::STATUS]
    RST ReturnOk
    Empty:
    LD A,1
    OR A
    RET
    StopAll:
    RES 1,[IX+EventQueue::STATUS]
    LD A,EVENT_STOP_ALL
    OR A
    RET
.endproc
