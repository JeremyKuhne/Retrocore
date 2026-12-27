; retrocore: style=strict

;; The monitor's routines for the driver's interrupts, and their start and stop around a change of the screen.

;; Takes the monitor's interrupt routines away and stops all that sounds, before a screen changes or a file is used.
.proc PauseMonitor
    DI
    PUSH IY
    LD IY,[MidbPointer]
    LD B,16
    LD A,0
    NextByte:
    LD [IY+Midb::INTERRUPT_VECTOR],A
    INC IY
    DJNZ NextByte
    POP IY
    EI

    ; Stop the recorder, the rhythm, and then the notes that still sound.
    CALL StopRecorder
    CALL DisableRhythm
    CALL HidePointer
    CALL ClearComputerKeysEntry
    CALL LinkMusicKeyboard
    LD A,RealtimeCall::DAMP
    RST CallRealtime
    XOR A
    LD DE,7<<8|$0F                      ; the queues 0 to 3 and the accompaniment's
    CALL PlayEntry
    CALL ShowKeys
    JP RestartMidi
.endproc

;; Stops everything, and gives the driver the monitor's interrupt routines.
.proc ResumeMonitor
    CALL PauseMonitor
    DI
    PUSH IY
    LD IY,[MidbPointer]
    LD A,$80
    LD [IY+Midb::CLOCK_A+1],A
    LD HL,MonitorVectors
    LD B,16
    LD A,0
    NextByte:
    LD A,[HL]
    LD [IY+Midb::INTERRUPT_VECTOR],A
    INC HL
    INC IY
    DJNZ NextByte
    POP IY
    EI
    JP ShowPointer
.endproc

;; The routines for the driver's vectors, from <Midb::INTERRUPT_VECTOR>, which gets none, to <Midb::ERROR_TRAP>.
MonitorVectors:
    .word 0, TakeClockA, ClockByComputer, FilterMidiByte
    .word TakeVideoInterrupt, TakeMidiBytes, TakeKeyboardTrap, TakeError

;; Counts the time, scans the music keyboard and plays the queues: the routine for clock A's interrupts.
;; In: A = the interrupts that came meanwhile and still wait: with some, it only counts the time
.proc TakeClockA
    DI
    PUSH AF
    LD HL,[Ticks]
    INC HL
    LD [Ticks],HL
    LD HL,BlinkClock
    INC [HL]
    LD A,[HL]
    AND $1F
    JR NZ,Counted
    SET 7,[HL]
    Counted:
    EI
    POP AF
    AND A
    RET NZ
    LD A,KeyboardCall::SCAN
    CALL KeyboardEntry
    XOR A
    LD DE,7<<8|$0F                      ; the queues 0 to 3 and the accompaniment's
    CALL PlayEntry
    LD A,RealtimeCall::LOAD_PITCHES
    RST CallRealtime
    RET
.endproc

;; Counts <KeyWait> down and scans the computer's keyboard: the routine for the video chip's interrupts.
;; In: A = the interrupts that came meanwhile and still wait: with some, it doesn't scan
.proc TakeVideoInterrupt
    PUSH AF
    LD HL,KeyWait
    LD A,[HL]
    AND A
    JR Z,Counted
    DEC [HL]
    Counted:
    POP AF
    AND A
    CALL Z,ScanComputerKeysEntry
    RET
.endproc

;; Shows the pointer or hides it when it is time.
.proc BlinkPointer
    LD A,[Modes]
    RLCA
    RET NC
    DI
    LD A,[BlinkClock]
    PUSH AF
    AND %00111111
    LD [BlinkClock],A
    POP AF
    EI
    RLCA
    RET NC
    RLCA                                ; bit 5 of <BlinkClock> says if it shows
    RLCA
    LD A,[PointerSprite]
    CALL C,HideSprite
    CALL NC,ShowSprite
    RET
.endproc
