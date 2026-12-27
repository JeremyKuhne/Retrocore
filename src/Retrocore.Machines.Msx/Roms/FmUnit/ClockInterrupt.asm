; retrocore: style=strict

;; The interrupts of the clocks, and the others', in operating mode 2.0.

;; Takes all interrupts but the MIDI chip's in operating mode 2.0.
;;
;; It counts what interrupted and enables interrupts at once. The counts are then served, unless that would disturb
;; work that was interrupted.
.proc TakeInterrupt
    PUSH AF
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH IX
    PUSH IY
    LD IX,[MidbPointer]

    ; Clear the sound chip's flags.
    LD A,[SoundData]
    AND 3
    JP Z,CheckVideo
    LD B,A
    LD A,Sound::TIMERS
    LD [SoundRegister],A
    LD A,[IX+Midb::TIMER_CONTROL]
    OR TIMERS_START|TIMERS_CLEAR
    LD [SoundData],A
    RRC B
    CALL C,CountClockA
    RRC B
    CALL C,CountClockB
    CheckVideo:
    IN A,[VdpControl]                   ; bit 7 is the video chip's interrupt, which reading it ends
    RLCA
    CALL C,CountOther
    EI
    JP ServeInterrupts
.endproc

;; Counts an interrupt of clock A and loads the clock again.
;; In: IX = the <Midb>
;; Keeps: B
.proc CountClockA
    LD HL,ClockACount
    INC [HL]
    LD A,Sound::CLOCK_A
    LD [SoundRegister],A
    LD A,[IX+Midb::CLOCK_A+1]           ; the second byte, whose value also goes for the low two bits
    LD [SoundData],A
    LD A,Sound::CLOCK_A_LOW
    LD [SoundRegister],A
    LD A,[IX+Midb::CLOCK_A+1]
    RRCA
    RRCA
    AND 3
    LD [SoundData],A
    LD C,MIDI_CLOCK
    BIT 0,[IX+Midb::MIDI_CLOCK]
    CALL NZ,PutMidiByte
    RET
.endproc

;; Counts an interrupt of clock B and loads the clock again.
;; In: IX = the <Midb>
;; Keeps: B
.proc CountClockB
    LD HL,ClockBCount
    INC [HL]
    LD A,Sound::CLOCK_B
    LD [SoundRegister],A
    LD A,[IX+Midb::CLOCK_B+1]
    NOP
    NOP
    LD [SoundData],A
    LD C,MIDI_CLOCK
    BIT 1,[IX+Midb::MIDI_CLOCK]
    CALL NZ,PutMidiByte
    RET
.endproc

;; Counts an interrupt of the video chip.
;; Keeps: A, BC, DE
.proc CountOther
    LD HL,OtherCount
    INC [HL]
    RET
.endproc

;; Calls the program's routines for the interrupts counted, and ends the interrupt.
.proc ServeInterrupts
    DI
    LD HL,BusyFlags
    LD A,[HL]
    AND BUSY_FOR_INTERRUPT
    JP NZ,Return
    SET INTERRUPT_BUSY_BIT,[HL]
    LD A,[ClockPriority]
    RRCA
    JP C,ClockBFirst
    ClockA:
    LD A,[ClockACount]
    AND A
    JP Z,ClockB
    CALL ServeClockA
    JP ClockA
    ClockB:
    LD A,[ClockBCount]
    AND A
    JP Z,Other
    CALL ServeClockB
    JP ClockA
    Other:
    LD A,[OtherCount]
    AND A
    JP Z,CheckAgain
    CALL ServeOther
    JP ClockA
    CheckAgain:
    LD A,[ClockACount]
    AND A
    JP NZ,ClockA
    LD A,[ClockBCount]
    AND A
    JP NZ,ClockB
    LD A,[OtherCount]
    AND A
    JP NZ,Other
    Finished:
    LD HL,BusyFlags
    RES INTERRUPT_BUSY_BIT,[HL]
    Return:
    POP IY
    POP IX
    POP BC
    POP DE
    POP HL
    POP AF
    EI
    RET

    ; The same with clock B first.
    ClockBFirst:
    LD A,[ClockBCount]
    AND A
    JP Z,ClockASecond
    CALL ServeClockB
    JP ClockBFirst
    ClockASecond:
    LD A,[ClockACount]
    AND A
    JP Z,OtherLast
    CALL ServeClockA
    JP ClockBFirst
    OtherLast:
    LD A,[OtherCount]
    AND A
    JP Z,CheckAgainB
    CALL ServeOther
    JP ClockBFirst
    CheckAgainB:
    LD A,[ClockBCount]
    AND A
    JP NZ,ClockBFirst
    LD A,[ClockACount]
    AND A
    JP NZ,ClockASecond
    LD A,[OtherCount]
    AND A
    JP NZ,OtherLast
    JR Finished
.endproc

;; Serves an interrupt of clock A: moves the portamento on and calls <Midb::CLOCK_A_VECTOR>, with <ServeMidi> before,
;; between and after.
.proc ServeClockA
    CALL ServeMidi
    EI
    CALL Glide
    DI
    CALL ServeMidi
    LD HL,ClockACount
    DEC [HL]
    LD IX,[MidbPointer]
    LD L,[IX+Midb::CLOCK_A_VECTOR]
    LD H,[IX+Midb::CLOCK_A_VECTOR+1]
    CALL CallVector
    JR ServeMidi
.endproc

;; Serves an interrupt of clock B: calls <Midb::CLOCK_B_VECTOR>.
.proc ServeClockB
    CALL ServeMidi
    LD HL,ClockBCount
    DEC [HL]
    LD IX,[MidbPointer]
    LD L,[IX+Midb::CLOCK_B_VECTOR]
    LD H,[IX+Midb::CLOCK_B_VECTOR+1]
    CALL CallVector
    JR ServeMidi
.endproc

;; Serves another interrupt: calls <Midb::OTHER_VECTOR>.
.proc ServeOther
    CALL ServeMidi
    LD HL,OtherCount
    DEC [HL]
    LD IX,[MidbPointer]
    LD L,[IX+Midb::OTHER_VECTOR]
    LD H,[IX+Midb::OTHER_VECTOR+1]
    CALL CallVector
.endproc

;; Calls <Midb::MIDI_VECTOR> if there are received bytes or errors.
.proc ServeMidi
    LD A,[ReceiveStatus]
    AND MIDI_BUFFER_FULL|MIDI_ERRORS
    JR NZ,Call
    LD A,[ReceivedRead]
    LD H,A
    LD A,[ReceivedWritten]
    SUB H
    JP NZ,Call
    RET
    Call:
    LD IX,[MidbPointer]
    LD L,[IX+Midb::MIDI_VECTOR]
    LD H,[IX+Midb::MIDI_VECTOR+1]
.endproc

;; Calls a program's routine with interrupts enabled, which are disabled again after it.
;; In: HL = the routine, or 0 for none
.proc CallVector
    EI
    PUSH AF
    LD A,L
    OR H
    JR Z,None
    POP AF
    JP RunCall::KeepIndexes
    None:
    POP AF
    DI
    RET
.endproc
