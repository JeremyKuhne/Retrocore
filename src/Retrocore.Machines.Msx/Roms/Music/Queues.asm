; retrocore: style=strict

;; THE QUEUES ($66F9-$6763)
;;
;; These are like the BIOS's queues, but for up to 13 strings, and no byte can be put back.

;; Puts a byte in a queue.
;; In:    A = the queue, E = the byte
;; Out:   zero = set if the queue is full
;; Keeps: DE
.proc PutInQueue
    CALL GetQueue
    LD A,B
    INC A
    INC HL
    AND [HL]
    CP C
    RET Z
    DEC HL
    DEC HL
    DEC HL
    LD [HL],A
    INC HL
    INC HL
    INC HL
    INC HL
    LD C,A
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    LD B,0
    ADD HL,BC
    LD [HL],E
    RET
.endproc

;; Gets a byte from a queue.
;; In:    A = the queue
;; Out:   A = the byte, zero = set if the queue is empty
.proc GetFromQueue
    CALL GetQueue
    LD A,C
    CP B
    RET Z
    INC HL
    INC A
    AND [HL]
    DEC HL
    DEC HL
    LD [HL],A
    INC HL
    INC HL
    INC HL
    LD C,A
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    LD B,0
    ADD HL,BC
    LD A,[HL]
    SCF                                 ; zero is clear now, even for a byte of 0
    ADC A,A
    RRA
    RET
.endproc

;; Empties a queue and gives it its place.
;; In:    A = the queue, B = its size minus 1, a power of 2 minus 1, DE = its place
;; Keeps: DE
.proc InitializeQueue
    PUSH BC
    CALL FindQueue
    LD [HL],B
    INC HL
    LD [HL],B
    INC HL
    LD [HL],B
    INC HL
    POP AF
    LD [HL],A
    INC HL
    LD [HL],E
    INC HL
    LD [HL],D
    RET
.endproc

;; Gets the room in a queue.
;; In:    A = the queue
;; Out:   HL = the bytes that fit, A = the same
;; Keeps: DE
.proc GetQueueRoom
    CALL GetQueue
    LD A,B
    INC A
    INC HL
    AND [HL]
    LD B,A
    LD A,C
    SUB B
    AND [HL]
    LD L,A
    LD H,0
    RET
.endproc

;; Gets a queue's state.
;; In:    A = the queue
;; Out:   B = where the last byte put is, C = where the last read was, HL = the address of the unused byte after them
;; Keeps: DE
.proc GetQueue
    CALL FindQueue
    LD B,[HL]
    INC HL
    LD C,[HL]
    INC HL
    RET
.endproc

;; Finds the 6 bytes that describe a queue.
;; In:    A = the queue
;; Out:   HL = their address, B = 0
;; Keeps: DE
.proc FindQueue
    LD HL,[MusicQueues]
    ADD A,A
    LD B,A
    ADD A,A
    ADD A,B
    LD C,A
    LD B,0
    ADD HL,BC
    RET
.endproc
