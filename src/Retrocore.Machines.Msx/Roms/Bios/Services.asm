; retrocore: style=strict

;; Small services of the BIOS.

;; Starts or stops the cassette's motor. A turbo R has none, and does nothing.
;; In: A = 0 to stop it, 1 to start it, 255 for the other than now
.proc SetMotor
    .if MODEL < MODEL_FSA1ST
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
    .else
    RET                                 ; there is no cassette
    .res 19, $00
    .endif
.endproc

;; The non-maskable interrupt, which no MSX uses: calls its hook.
.proc NonMaskableInterrupt
    CALL HookNmi
    RETN
.endproc

;; Gives the function keys their first texts.
.proc InitializeFunctionKeys
    .if MODEL < MODEL_NMS8250
    LD BC,10*16
    LD DE,FunctionKeys
    LD HL,FunctionKeyTexts
    LDIR
    .else
    LD HL,FunctionKeys
    LD B,10*16-1
    PUSH HL
    XOR A
    Clear:
    LD [HL],A
    INC HL
    DJNZ Clear
    POP HL
    LD B,10
    LD DE,FunctionKeyTexts
    NextKey:
    LD C,16
    NextCharacter:
    LD A,[DE]
    INC DE
    LD [HL],A
    INC HL
    DEC C
    OR A
    JR NZ,NextCharacter
    PUSH BC
    LD B,0
    ADD HL,BC
    POP BC
    DJNZ NextKey
    .endif
    RET
.endproc

.if MODEL < MODEL_NMS8250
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
.else
;; The function keys' first texts, each up to a 0.
FunctionKeyTexts:
    .byte "color ", 0
    .byte "auto ", 0
    .byte "goto ", 0
    .byte "list ", 0
    .byte "run", CHAR_RETURN, 0
    .if MODEL < MODEL_FSA1WX
    .byte "color 15,4,4", CHAR_RETURN, 0
    .byte "cload", '"', 0
    .else
    .byte "color 15,4,7", CHAR_RETURN, 0
    .byte "load", '"', 0
    .endif
    .byte "cont", CHAR_RETURN, 0
    .byte "list.", CHAR_RETURN, CHAR_UP, CHAR_UP, 0
    .byte CHAR_CLEAR_SCREEN, "run", CHAR_RETURN, 0
    .if MODEL >= MODEL_FSA1WX
    .byte 0                             ; unused
    .endif
.endif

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

.if MODEL < MODEL_NMS8250
.include "Helpers.asm"
.endif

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

.if MODEL = MODEL_NMS8250
;; Unused.
Unused141C:
    .res 93, $00
.elseif MODEL > MODEL_NMS8250
.include "Msx2PlusServices.asm"
.endif

.if MODEL = MODEL_FSA1ST
;; Unused.
Unused1479:
    .res 23, $00
.elseif MODEL >= MODEL_NMS8250
;; Reads the video chip's status for the interrupt, and notes when the light pen asked for it.
;; Out: A = the status; negative = set if the video chip asked
.proc ReadInterruptStatus
    IN A,[LightPenStatus]
    AND $10
    JR NZ,NoPen
    LD HL,LightPenX+1
    SET 7,[HL]
    LD A,$20
    OUT [LightPenControl],A
    OR $08
    OUT [LightPenControl],A
    NoPen:
    IN A,[VdpControl]
    AND A
    RET
.endproc
.endif

;; Puts a byte in a queue.
;; In: A = the queue; E = the byte
;; Out: zero = set if the queue is full
;; Keeps: DE
.proc PutInQueue
    CALL GetQueue

    ; Full if the next place is that of the last byte read.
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
;; Out: B = where the last byte put is; C = where the last read was; A = not 0 if a byte was put back, zero = set if
;;   not; HL = the address of its <Queue::PUT_BACK>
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
