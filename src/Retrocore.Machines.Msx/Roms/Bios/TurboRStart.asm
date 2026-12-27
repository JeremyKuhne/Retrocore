; retrocore: style=strict

; The start of a turbo R, whose RAM is always in slot 3-0, and the change between its two processors.

;; Starts the extension ROM, copies this ROM to RAM for the R800's faster mode, and goes on to look for cartridges.
.proc StartExtensions
    DI
    LD BC,EXTENSION_SLOT                ; B = 0
    LD HL,2                             ; past its "CD"
    CALL ReadSlotWord
    PUSH HL
    PUSH BC
    PUSH DE
    POP IX
    LD IY,EXTENSION_SLOT << 8
    CALL NZ,ReadSlot::ToCallSlot
    POP BC
    POP HL
    CALL ReadSlotWord                   ; its statements
    ADD A,$FF
    RR B
    CALL ReadSlotWord                   ; its devices
    ADD A,$FF
    RR B
    SRL B
    LD HL,SlotAttributes+3*16+1*4       ; page 0 of slot 3-1
    LD [HL],B

    ; The mapper's segments $FC and $FD, the first two of its last four, take the BIOS and BASIC.
    LD A,$FC
    OUT [MapperPage2],A
    LD HL,$0000
    LD DE,$8000
    LD BC,$4000
    LDIR
    LD A,$FD
    OUT [MapperPage2],A
    LD HL,$4000
    LD DE,$8000
    LD BC,$4000
    LDIR
    LD A,1
    OUT [MapperPage2],A
    JP StartCartridgesAfterExtensions
.endproc

;; Unused.
Unused3FD:
    .res 25, $00

;; Starts the computer: finds which slots are expanded, and puts the RAM of slot 3-0 in pages 2 and 3.
;;
;; There is no RAM to use yet, so the slots are kept in the stack pointer. It goes on to <InitializeWorkArea> and to
;; BASIC's start, which sets the stack up.
;; Out: C = a bit for each expanded slot, slot 0's bit 3; SP = the slots for pages 2 and 3
.proc Start
    ; The memory mapper's first four segments, in the order of 3 for page 0 to 0 for page 3.
    XOR A
    OUT [MapperPage3],A
    INC A
    OUT [MapperPage2],A
    INC A
    OUT [MapperPage1],A
    INC A
    OUT [MapperPage0],A
    LD A,$08
    OUT [LightPenControl],A
    LD A,PPI_SETUP                      ; the 8255's ports A and C out, B in
    OUT [PpiControl],A
    XOR A
    OUT [SlotSelect],A
    LD A,$50                            ; the motor and the CAPS LOCK light off, key row 0
    OUT [KeyboardRow],A
    XOR A
    LD C,A

    ; An expanded slot's register reads back inverted.
    IN A,[SlotSelect]
    AND $3F
    LD HL,SecondarySlotRegister
    NextSlot:
    SLA C
    LD B,A
    OUT [SlotSelect],A
    LD [HL],$F0
    LD A,[HL]
    SUB $0F
    JR NZ,NotExpanded
    LD [HL],A
    LD A,[HL]
    INC A
    JR NZ,NotExpanded
    SET 0,C
    NotExpanded:
    LD A,B
    ADD A,$40
    JR NC,NextSlot

    ; Slot 3-0 in pages 2 and 3.
    LD A,$F0
    OUT [SlotSelect],A
    LD A,0
    LD [SecondarySlotRegister],A
    IN A,[SlotSelect]
    AND $0F
    OR $F0
    LD H,A
    LD L,0
    LD SP,HL
    JP InitializeWorkArea
.endproc

.proc ProcessorUnchanged
    POP AF
    RET
.endproc

;; Changes the processor, and goes on with the other one where this left off.
;;
;; Each processor has registers of its own, so they go on the stack here, and the other processor, which goes on after
;; the change it made itself, takes them from there. The R800 made its first change at the start: <StartProcessors>.
;; Interrupts are on when it returns. With another number in A it returns at once, and they stay as they are.
;; In: A = 0 for the Z80, 1 for the R800 with the ROMs, 2 for the R800 with their copies in RAM; bit 7 set to have the
;;   light show it
;; Keeps: AF, BC, DE, HL, IX, IY, AF', BC', DE', HL'
.proc ChangeProcessor
    PUSH AF
    AND $7F
    CP 3
    JR NC,ProcessorUnchanged
    POP AF
    DI
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH AF
    PUSH IX
    PUSH IY
    EXX
    EX AF,AF'
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH AF
    LD A,I
    PUSH AF
    LD [SavedProcessorStack],SP
    EX AF,AF'

    ;; Changes to the processor in A, whose registers are on the stack already.
    Switch:
    AND $83
    LD C,A
    LD B,0

    ; Bit 1 of the PAUSE key's port lets the key stop the Z80, and only that; bit 7 is the light.
    LD HL,PauseSettings
    LD A,[HL]
    SLA C                               ; carry = set to change the light, and zero = set for the Z80
    RES 1,A
    JR NZ,Light
    SET 1,A
    Light:
    JR NC,SetPause
    RES 7,A
    JR Z,SetPause
    SET 7,A
    SetPause:
    LD [HL],A
    OUT [PauseControl],A

    ; Write the system chip's register 6. The first byte is the change. The Z80 has a second one to write when it runs
    ; again, which chooses the ROMs.
    LD HL,ProcessorModes
    ADD HL,BC
    LD A,6
    OUT [SystemSelect],A
    IN A,[SystemData]
    INC B
    BIT 5,A                             ; set while the Z80 runs
    JR Z,Write
    INC B
    Write:
    LD C,SystemData
    OTIR

    ; The processor changed to goes on here.
    DI
    NOP
    LD SP,[SavedProcessorStack]
    POP AF
    LD I,A
    POP AF
    POP BC
    POP DE
    POP HL
    EXX
    EX AF,AF'
    POP IY
    POP IX
    POP AF
    POP BC
    POP DE
    POP HL
    EI
    RET
.endproc

;; Asks which processor runs.
;; Out: A = 0 for the Z80, 1 for the R800 with the ROMs, 2 for the R800 with their copies in RAM
;; Keeps: BC, DE, HL
.proc GetProcessor
    LD A,6
    OUT [SystemSelect],A
    IN A,[SystemData]
    AND $60
    ADD A,A
    ADD A,A                             ; carry = set for the ROMs, and zero = clear for the Z80
    LD A,0
    RET NZ
    INC A
    RET C
    INC A
    RET
.endproc

;; The system chip's register 6 for each mode: bit 5 is set for the Z80, and bit 6 for the ROMs. Each has the byte of
;; the change itself, and then what the Z80 writes when it runs again.
ProcessorModes:
    .byte $60, $60
    .byte $40, $60
    .byte $00, $60

;; Unused.
Unused4E9:
    .res 7, $00
