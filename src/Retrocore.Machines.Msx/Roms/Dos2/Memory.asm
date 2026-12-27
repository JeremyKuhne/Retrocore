; retrocore: style=strict

;; Takes memory from BASIC at the top of RAM.

;; Takes memory below <HighMemory>: it moves the stack, and BASIC's file table and buffers with it.
;; In: HL = the number of bytes
;; Out: HL = its address, F = carry if there is too little
.proc TakeMemory
    LD A,L
    OR H
    RET Z
    EX DE,HL                            ; is there enough, and 512 bytes more?
    LD HL,0
    SBC HL,DE
    LD C,L                              ; BC is the number, negative
    LD B,H
    ADD HL,SP
    CCF
    RET C
    LD A,H
    CP START_STACK / 256
    RET C
    LD DE,[RamStart]
    SBC HL,DE
    RET C
    LD A,H
    CP 2
    RET C

    ; Move the stack down, from here up to its top.
    PUSH BC
    LD HL,0
    ADD HL,SP
    LD E,L
    LD D,H
    ADD HL,BC
    PUSH HL
    LD HL,[StackTop]
    OR A
    SBC HL,DE
    LD C,L
    LD B,H
    INC BC
    POP HL
    LD SP,HL
    EX DE,HL
    LDIR

    ; Move the pointers.
    POP BC
    LD HL,[HighMemory]
    ADD HL,BC
    LD [HighMemory],HL
    LD DE,$10000 - 2 * FILE_SPACE
    ADD HL,DE
    LD [FileTable],HL
    EX DE,HL
    LD HL,[MemoryTop]
    ADD HL,BC
    LD [MemoryTop],HL
    LD HL,[File0Buffer]
    ADD HL,BC
    LD [File0Buffer],HL
    LD HL,[StackTop]
    ADD HL,BC
    JR MakeFiles
.endproc

;; Sets up BASIC's memory below <HighMemory>: one file, and 200 bytes for strings.
.proc SetBasicMemory
    LD A,1
    LD [LastFile],A
    LD HL,[HighMemory]
    LD DE,$10000 - 2 * FILE_SPACE
    ADD HL,DE
    LD [FileTable],HL
    LD E,L
    LD D,H
    DEC HL
    DEC HL
    LD [MemoryTop],HL
    LD BC,200                           ; for strings
    OR A
    SBC HL,BC
    PUSH HL
    LD HL,2 * 2 + FILE_BUFFER
    ADD HL,DE
    LD [File0Buffer],HL
    POP HL
.endproc

;; Makes two files' blocks at the file table, with no device and nothing in them: the end of the two routines before it.
;; In: DE = the file table, HL = the stack's top
.proc MakeFiles
    LD [StackTop],HL
    DEC HL
    DEC HL
    LD [SavedStack],HL
    LD L,E
    LD H,D
    INC HL
    INC HL
    INC HL
    INC HL
    LD A,2
    NextFile:
    EX DE,HL
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    EX DE,HL
    LD BC,FILE_FLAGS
    LD [HL],B
    ADD HL,BC
    LD [HL],B
    LD BC,FILE_SPACE - 2 - FILE_FLAGS
    ADD HL,BC
    DEC A
    JR NZ,NextFile
    RET
.endproc
