; retrocore: style=strict

;; The rest of what <ShowMemory> shows.

;; Draws the end of the video RAM's line, and the line of the RAM.
;; In: HL = "Kbytes"
.proc ShowMainMemory
    PUSH HL
    CALL DrawText
    LD A,190
    LD HL,104
    CALL SetPosition
    LD HL,UserRamText
    CALL DrawText

    ; The segments of the memory disk, and the two that BASIC has.
    LD A,[MemorySegments]
    INC A
    INC A
    LD L,A
    LD H,0
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    LD [Accumulator + 2],HL
    LD A,2
    LD [ValueType],A
    LD IX,Basic::FormatWithFlags
    LD A,$80
    LD BC,3 << 8                        ; three digits
    CALL Extension::CallSlot
    CALL DrawText
    POP HL
    JP DrawText
.endproc

;; Before the size of the video RAM.
VideoRamText:
    .byte "VIDEO RAM:", 0

;; Before the size of the RAM.
UserRamText:
    .byte "USER  RAM:", 0
