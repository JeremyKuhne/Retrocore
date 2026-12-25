; retrocore: style=strict

;; The cassette: bytes as tones. A byte is a 0, its bits from the lowest, and two 1s. A 0 is one long wave and a 1 two
;; short ones.

;; Stops the cassette after writing, once the last bytes are on the tape.
;; Interrupts are on when it returns.
;; Keeps: AF, BC, DE, HL
.proc StopTapeWrite
    PUSH BC
    PUSH AF
    LD BC,0
    Wait:
    DEC BC
    LD A,B
    OR C
    JR NZ,Wait
    POP AF
    POP BC
.endproc

;; Stops the cassette after reading.
;; Interrupts are on when it returns.
;; Keeps: AF, BC, DE, HL
.proc StopTapeRead
    PUSH AF
    LD A,MOTOR_BIT*2+1
    OUT [PpiControl],A
    POP AF
    EI
    RET
.endproc

;; Starts the cassette and writes a header, a long tone of 1s.
;; Interrupts are off when it returns.
;; In: A = 0 for a short header, before a file's next block
;; Out: carry = set if CTRL+STOP is down
.proc StartTapeWrite
    OR A
    PUSH AF
    LD A,MOTOR_BIT*2
    OUT [PpiControl],A
    LD HL,0
    WaitForMotor:
    DEC HL
    LD A,H
    OR L
    JR NZ,WaitForMotor
    POP AF
    LD A,[CassetteHeader]
    JR Z,Header
    ADD A,A
    ADD A,A
    Header:
    LD B,A                              ; 256 waves for each count
    LD C,0
    DI
    NextWave:
    CALL WriteShortWave
    CALL WriteZero::Return
    DEC BC
    LD A,B
    OR C
    JR NZ,NextWave
    JP BreakPressed
.endproc

;; Writes a byte to tape.
;; In: A = the byte
;; Out: carry = set if CTRL+STOP is down
.proc WriteTape
    ; The 0 before is a little shorter, as this took time.
    LD HL,[CassetteZero]
    PUSH AF
    LD A,L
    SUB $0E
    LD L,A
    CALL WriteWave
    POP AF
    LD B,8
    NextBit:
    RRCA
    CALL C,WriteOne
    CALL NC,WriteZero
    DJNZ NextBit
    CALL WriteOne
    CALL WriteOne
    JP BreakPressed
.endproc

;; Writes a 0: a long wave.
;; Keeps: AF, BC, DE
.proc WriteZero
    LD HL,[CassetteZero]
    CALL WriteWave
    Return:
    RET
.endproc

;; Writes a 1: two short waves.
;; Keeps: AF, BC, DE
.proc WriteOne
    CALL WriteShortWave
    EX [SP],HL                          ; as long as going to the next bit takes
    EX [SP],HL
    NOP
    NOP
    NOP
    NOP
    CALL WriteShortWave
    RET
.endproc

;; Writes a wave half as long as a 0's.
;; Keeps: AF, BC, DE
.proc WriteShortWave
    LD HL,[CassetteOne]
.endproc

;; Writes a wave: the output low, and then high.
;; In: L = the count while it is low; H = the count while it is high
;; Keeps: AF, BC, DE
.proc WriteWave
    PUSH AF
    Low:
    DEC L
    JP NZ,Low
    LD A,CASSETTE_BIT*2+1
    OUT [PpiControl],A
    High:
    DEC H
    JP NZ,High
    LD A,CASSETTE_BIT*2
    OUT [PpiControl],A
    POP AF
    RET
.endproc

;; Starts the cassette, finds a header, and measures the tape's speed by it.
;; Interrupts are off when it returns.
;; Out: carry = set if CTRL+STOP is down
.proc StartTapeRead
    LD A,MOTOR_BIT*2
    OUT [PpiControl],A
    DI
    LD A,PSG_PORT_A
    OUT [PsgSelect],A

    ; A header has 1111 waves in a row that are nearly alike.
    Again:
    LD HL,1111
    NextWave:
    LD D,C
    CALL MeasureWave
    RET C
    LD A,C
    CP $DE
    JR NC,Again
    CP 5
    JR C,Again
    SUB D
    JR NC,Difference
    CPL
    INC A
    Difference:
    CP 4
    JR NC,Again
    DEC HL
    LD A,H
    OR L
    JR NZ,NextWave

    ; Add up 256 waves: H is their average.
    LD HL,0
    LD B,L
    LD D,L
    NextMeasure:
    CALL MeasureWave
    RET C
    ADD HL,BC
    DEC D
    JP NZ,NextMeasure

    ; A 0's wave is known by its length: over about one and a half times the average, plus 4.
    LD BC,1710
    ADD HL,BC
    LD A,H
    RRA
    AND $7F
    LD D,A
    ADD HL,HL
    LD A,H
    SUB D
    LD D,A
    SUB 6
    LD [CassetteThreshold],A

    ; The time in which a bit's level changes are counted.
    LD A,D
    ADD A,A
    LD B,0
    Divide:
    SUB 3
    INC B
    JR NC,Divide
    LD A,B
    SUB 3
    LD [CassetteWindow],A
    OR A
    RET
.endproc

;; Reads a byte from tape.
;; Out: A = the byte; carry = set if CTRL+STOP is down or the tape can't be read
.proc ReadTape
    LD A,[CassetteThreshold]
    LD D,A

    ; Wait for the tape's signal to change both ways.
    WaitHigh:
    CALL BreakPressed
    RET C
    IN A,[PsgRead]
    RLCA
    JR NC,WaitHigh
    WaitLow:
    CALL BreakPressed
    RET C
    IN A,[PsgRead]
    RLCA
    JR C,WaitLow
    LD E,0
    CALL MeasureHalfOrBreak

    ; Find the 0 before the byte: a wave long enough.
    NextHalf:
    LD B,C
    CALL MeasureHalfOrBreak
    RET C
    LD A,B
    ADD A,C
    JP C,NextHalf
    CP D
    JR C,NextHalf
    LD L,8

    ; A 1 has two or three changes in the time, a 0 none or one, and more can't be right.
    NextBit:
    CALL CountChanges
    CP 4
    CCF
    RET C
    CP 2
    CCF
    RR D
    LD A,C
    RRCA                                ; one more half after an odd number of changes, two after an even one
    CALL NC,MeasureHalf
    CALL MeasureHalfOrBreak
    DEC L
    JP NZ,NextBit
    CALL BreakPressed
    LD A,D
    RET
.endproc

;; Counts the tape signal's changes in the time <CassetteWindow> gives.
;; In: E = the signal's level in bit 7
;; Out: A, C = the changes; E = the level now
;; Keeps: D, HL
.proc CountChanges
    LD A,[CassetteWindow]
    LD B,A
    LD C,0
    Next:
    IN A,[PsgRead]
    XOR E
    JP P,Same
    LD A,E
    CPL
    LD E,A
    INC C
    DJNZ Next
    LD A,C
    RET

    ;; As long as a change takes.
    Same:
    NOP
    NOP
    NOP
    NOP
    DJNZ Next
    LD A,C
    RET
.endproc

;; Measures the time to the tape signal's next change, unless CTRL+STOP is down.
;; In: E = the signal's level in bit 7
;; Out: C = the time; E = the level now; carry = set if CTRL+STOP is down
;; Keeps: B, D, HL
.proc MeasureHalfOrBreak
    CALL BreakPressed
    RET C
.endproc

;; Measures the time to the tape signal's next change.
;; In: E = the signal's level in bit 7
;; Out: C = the time, up to 255; E = the level now
;; Keeps: B, D, HL
.proc MeasureHalf
    LD C,0

    ;; Counts on from C.
    Count:
    INC C
    JR Z,TooLong
    IN A,[PsgRead]
    XOR E
    JP P,Count
    LD A,E
    CPL
    LD E,A
    RET
    TooLong:
    DEC C
    RET
.endproc

;; Measures a wave of the tape's signal, low and high.
;; Out: C = the time; carry = set if CTRL+STOP is down
;; Keeps: B, D, HL
.proc MeasureWave
    CALL BreakPressed
    RET C
    IN A,[PsgRead]
    RLCA
    JR C,MeasureWave
    LD E,0
    CALL MeasureHalf
    JP MeasureHalf::Count
.endproc
