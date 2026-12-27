; retrocore: style=strict

;; The interrupts of operating modes 1.0 and 1.1, in the Z80's interrupt mode 1.

;; Takes an interrupt at $0038, or lets the program's <Midb::INTERRUPT_VECTOR> have it with all registers as they were.
.proc Interrupt
    PUSH HL
    PUSH AF
    PUSH DE
    LD HL,[MidbPointer]
    LD E,Midb::INTERRUPT_VECTOR
    RST FetchField
    EX DE,HL
    POP DE
    LD A,L
    OR H
    JR Z,NoVector
    POP AF
    EX [SP],HL
    RET
    NoVector:
    POP AF
    POP HL
.endproc

;; Serves an interrupt: the sound chip's clocks, or another's, for which the program has a routine.
;;
;; Clock A also moves the portamento on. The program's routine returns to what was interrupted, and enables interrupts.
;; Keeps: A, BC, DE, HL, IX, IY
.proc HandleInterrupt
    PUSH HL
    PUSH AF
    PUSH BC
    PUSH DE
    PUSH IX
    PUSH IY
    LD A,[SoundData]
    RRCA
    JR C,ClockA
    LD A,[SoundData]
    BIT 1,A
    JR NZ,ClockB
    LD HL,[MidbPointer]
    LD E,Midb::OTHER_VECTOR
    RST FetchField
    EX DE,HL
    JR CallVector
    ClockB:
    CALL LoadClockB
    LD A,Midb::TIMER_CONTROL
    LD HL,[MidbPointer]
    RST AddToPointer
    LD A,[HL]
    OR TIMERS_START|$20                 ; clear clock B's flag
    LD C,Sound::TIMERS
    CALL WriteKey::Register
    LD HL,[MidbPointer]
    LD E,Midb::CLOCK_B_VECTOR
    RST FetchField
    EX DE,HL
    JR CallVector
    ClockA:
    CALL LoadClockA
    LD A,Midb::TIMER_CONTROL
    LD HL,[MidbPointer]
    RST AddToPointer
    LD A,[HL]
    OR TIMERS_START|$10                 ; clear clock A's flag
    LD C,Sound::TIMERS
    CALL WriteKey::Register
    CALL Glide
    LD HL,[MidbPointer]
    LD E,Midb::CLOCK_A_VECTOR
    RST FetchField
    EX DE,HL
    CallVector:
    LD A,L
    OR H
    JR Z,NoVector
    POP IY
    POP IX
    POP DE
    POP BC
    POP AF
    EX [SP],HL
    RET
    NoVector:
    POP IY
    POP IX
    POP DE
    POP BC
    POP AF
    POP HL
    EI
    RET
.endproc
