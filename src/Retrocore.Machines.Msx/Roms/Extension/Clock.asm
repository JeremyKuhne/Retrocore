; retrocore: style=strict

;; The clock chip, which has four blocks of registers of four bits: the time, the alarm, and two of memory.

;; Reads register 0 of the clock.
;; Out: A = the value, zero = set for 0, B = 1
;; Keeps: C, DE, HL
.proc ReadFirstClock
    LD B,0
.endproc

;; Reads a register of the clock.
;; In: B = the register
;; Out: A = the value, zero = set for 0, B = the next register
;; Keeps: C, DE, HL
.proc ReadNextClock
    LD A,B
    OUT [ClockSelect],A
    INC B
    IN A,[ClockData]
    AND $0F
    RET
.endproc

;; Reads a byte from two registers of the clock, its low half first.
;; In: B = the first register
;; Out: A = the byte, zero = set for 0, B = the register after them
;; Keeps: C, DE, HL
.proc ReadNextClockByte
    PUSH DE
    CALL ReadNextClock
    LD D,A
    CALL ReadNextClock
    RLCA
    RLCA
    RLCA
    RLCA
    OR D
    POP DE
    RET
.endproc

;; Reads a word from four registers of the clock.
;; In: B = the first register
;; Out: HL = the word, B = the register after them
;; Keeps: C, DE
.proc ReadClockWord
    CALL ReadNextClockByte
    LD L,A
    CALL ReadNextClockByte
    LD H,A
    RET
.endproc

;; Selects the clock's block 3, a text for the start or the prompt.
;; Keeps: BC, DE, HL
.proc SelectTextBlock
    LD A,3
    JR SelectSettingsBlock::SelectBlock
.endproc

;; Selects the clock's block 2, the settings for the start.
;; Keeps: BC, DE, HL
.proc SelectSettingsBlock
    LD A,2
    ;; Selects one of the clock's blocks.
    ;; In: A = the block
    ;; Keeps: BC, DE, HL
    SelectBlock:
    PUSH BC
    PUSH AF
    LD B,CLOCK_MODE
    CALL ReadNextClock
    AND CLOCK_RUNS|CLOCK_ALARM
    POP BC
    OR B
    OUT [ClockData],A
    POP BC
    RET
.endproc

;; Reads a register of the clock.
;; In: C = the block in bits 4 and 5, and the register in bits 0 to 3
;; Out: A = the value
;; Keeps: BC, DE, HL
.proc ReadClock
    CALL SelectClockRegister
    IN A,[ClockData]
    AND $0F
    RET
.endproc

;; Writes a register of the clock.
;; In: C = the block in bits 4 and 5, and the register in bits 0 to 3, A = the value
;; Keeps: BC, DE, HL
.proc WriteClock
    PUSH AF
    CALL SelectClockRegister
    POP AF
    AND $0F
    OUT [ClockData],A
    RET
.endproc

;; Selects a block and register of the clock.
;; In: C = the block in bits 4 and 5, and the register in bits 0 to 3
;; Keeps: BC, DE, HL
.proc SelectClockRegister
    LD A,C
    PUSH AF
    AND $30
    RRCA
    RRCA
    RRCA
    RRCA
    CALL SelectSettingsBlock::SelectBlock
    POP AF
    AND $0F
    OUT [ClockSelect],A
    RET
.endproc

.if MODEL < MODEL_FSA1WX
;; Sets the place where <DrawWideCharacter> draws.
;; In: HL = X, A = Y
;; Keeps: AF, BC, DE, HL
.proc SetPosition
    LD [PixelAddress],HL
    LD [PixelMask],A
    RET
.endproc
.endif
