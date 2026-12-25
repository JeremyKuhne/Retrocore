; retrocore: style=strict

;; Small services of the BIOS.

;; Starts or stops the cassette's motor.
;; In: A = 0 to stop it, 1 to start it, 255 for the other than now
.proc SetMotor
    AND A
    JP M,Flip
    FromZero:
    JR NZ,Start
    LD A,MOTOR_BIT*2+1
    .byte $C2                           ; JP NZ takes the next two bytes, and zero is set
    Start:
    LD A,MOTOR_BIT*2
    OUT [PpiControl],A
    RET
    Flip:
    IN A,[KeyboardRow]
    AND $10
    JR FromZero
.endproc

;; The non-maskable interrupt, which no MSX uses: calls its hook.
.proc NonMaskableInterrupt
    CALL HookNmi
    RETN
.endproc

;; Gives the function keys their first texts.
.proc InitializeFunctionKeys
    LD BC,160
    LD DE,FunctionKeys
    LD HL,FunctionKeyTexts
    LDIR
    RET
.endproc

;; The function keys' first texts, 16 bytes each.
FunctionKeyTexts:
    .byte "color "
    .res 10
    .byte "auto "
    .res 11
    .byte "goto "
    .res 11
    .byte "list "
    .res 11
    .byte "run", CHAR_RETURN
    .res 12
    .byte "color 15,4,4", CHAR_RETURN
    .res 3
    .byte "cload", '"'
    .res 10
    .byte "cont", CHAR_RETURN
    .res 11
    .byte "list.", CHAR_RETURN, CHAR_UP, CHAR_UP
    .res 8
    .byte CHAR_CLEAR_SCREEN, "run", CHAR_RETURN
    .res 11

;; Reads the video chip's status, which also ends its interrupt.
;; Out: A = the status
;; Keeps: BC, DE, HL
.proc ReadVdpStatus
    IN A,[VdpControl]
    RET
.endproc

;; Reads the primary slots' register.
;; Out: A = the slots of the four pages, page 0's in bits 0 and 1
;; Keeps: BC, DE, HL
.proc ReadPrimarySlots
    IN A,[SlotSelect]
    RET
.endproc

;; Writes the primary slots' register.
;; In: A = the slots of the four pages, page 0's in bits 0 and 1
;; Keeps: AF, BC, DE, HL
.proc WritePrimarySlots
    OUT [SlotSelect],A
    RET
.endproc

;; Reads a row of the keyboard.
;; Interrupts are on when it returns.
;; In: A = the row
;; Out: A = 0 for each key that is down
;; Keeps: B, DE, HL
.proc ReadKeyRow
    LD C,A
    DI
    IN A,[KeyboardRow]
    AND $F0
    ADD A,C
    OUT [KeyboardRow],A
    IN A,[KeyboardColumns]
    EI
    RET
.endproc

;; Asks whether output goes to a file.
;; Out: zero = clear if so
;; Keeps: BC, DE, HL
.proc IsFileOutput
    CALL HookIsFileOutput
    PUSH HL
    LD HL,[CurrentFile]
    LD A,L
    OR H
    POP HL
    RET
.endproc

;; Compares HL and DE.
;; Out: zero = set if they are equal; carry = set if HL is less than DE
;; Keeps: BC, DE, HL
.proc CompareWords
    LD A,H
    SUB D
    RET NZ
    LD A,L
    SUB E
    RET
.endproc

;; Finds a voice's control block, past its counter.
;; In: A = the voice, 0 to 2
;; Out: HL = the address of its <Voice::STRING_LENGTH>
;; Keeps: BC, DE
.proc VoiceBuffer
    LD L,Voice::STRING_LENGTH
    JR VoiceFieldOf
.endproc

;; Finds a place in the control block of the voice `PLAY` works on.
;; In: L = the place's offset
;; Out: HL = its address
;; Keeps: BC, DE
.proc VoiceField
    LD A,[PlayVoice]
.endproc

;; Finds a place in a voice's control block.
;; In: A = the voice, 0 to 2; L = the place's offset
;; Out: HL = its address
;; Keeps: BC, DE
.proc VoiceFieldOf
    PUSH DE
    LD DE,VoiceA
    LD H,0
    ADD HL,DE
    OR A
    JR Z,Found
    LD DE,VoiceB-VoiceA
    NextVoice:
    ADD HL,DE
    DEC A
    JR NZ,NextVoice
    Found:
    POP DE
    RET
.endproc

;; Reads or writes disk sectors: only a disk interface's ROM does, through the hook.
.proc DiskSectors
    CALL HookDiskSectors
    RET
.endproc

;; Formats a disk: only a disk interface's ROM does, through the hook.
.proc FormatDisk
    CALL HookFormatDisk
    RET
.endproc

;; Puts a byte in a queue.
;; In: A = the queue; E = the byte
;; Out: zero = set if the queue is full
;; Keeps: DE
.proc PutInQueue
    CALL GetQueue

    ; Full if the next place is the first still to be read.
    LD A,B
    INC A
    INC HL
    AND [HL]
    CP C
    RET Z

    ; Store the byte.
    PUSH HL
    DEC HL
    DEC HL
    DEC HL
    EX [SP],HL
    INC HL
    LD C,A
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    LD B,0
    ADD HL,BC
    LD [HL],E
    POP HL
    LD [HL],C
    RET
.endproc

;; Gets a byte from a queue.
;; In: A = the queue
;; Out: A = the byte; zero = set if the queue is empty
;; Also: GETQ (MSXTDB)
.proc GetFromQueue
    CALL GetQueue
    LD [HL],0                           ; a byte put back is taken only once
    JR NZ,PutBack
    LD A,C
    CP B
    RET Z
    INC HL
    INC A
    AND [HL]
    DEC HL
    DEC HL
    PUSH HL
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
    POP HL
    LD [HL],C
    OR A
    RET NZ                              ; a 0 is no end: clear zero
    INC A
    LD A,0
    RET

    ; The byte put back.
    PutBack:
    LD C,A
    LD B,0
    LD HL,QueueReturned-1
    ADD HL,BC
    LD A,[HL]
    RET
.endproc

;; Empties a queue and gives it its place.
;; In: A = the queue; B = its size minus 1, a power of 2 minus 1; DE = its place
;; Keeps: DE
;; Also: INITQ (MSXTDB)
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
;; In: A = the queue
;; Out: HL = the bytes that fit; A = the same
;; Keeps: DE
.proc QueueRoom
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
;; In: A = the queue
;; Out: B = where the next byte goes; C = where the last read was; A = not 0 if a byte was put back, zero = set if not;
;;   HL = the address of its <Queue::PUT_BACK>
;; Keeps: DE
.proc GetQueue
    CALL FindQueue
    LD B,[HL]
    INC HL
    LD C,[HL]
    INC HL
    LD A,[HL]
    OR A
    RET
.endproc

;; Finds a queue's <Queue>.
;; In: A = the queue
;; Out: HL = its address; B = 0
;; Keeps: DE
.proc FindQueue
    RLCA
    LD B,A
    RLCA
    ADD A,B
    LD C,A
    LD B,0
    LD HL,[QueueTables]
    ADD HL,BC
    RET
.endproc
