; retrocore: style=strict

;; The interrupt, 60 times a second, or 50: the time, the music, the events BASIC traps, and the keyboard.

; retrocore: ignore=keeps:AF',keeps:BC',keeps:DE',keeps:HL' -- on the stack between the two EXX
;; Every interrupt comes here; those of others than the video chip only call <HookInterrupt>, and in an MSX2 and MSX2+
;; note the light pen, or in a turbo R wait while the PAUSE key has it paused.
;;
;; Every <KEY_SCAN_PERIOD> times the keyboard and the buttons are read. A key held down comes again after
;; <KEY_REPEAT_START> of those readings, and then every <KEY_REPEAT>, as long as the program has read the last.
;; Keeps: AF, BC, DE, HL, IX, IY, AF', BC', DE', HL'
.proc Interrupt
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH AF
    EXX
    EX AF,AF'
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH AF
    PUSH IY
    PUSH IX
    CALL HookInterrupt
    .if MODEL < MODEL_NMS8250
    IN A,[VdpControl]
    AND A
    JP P,Restore
    .else
    .if MODEL < MODEL_FSA1ST
    CALL ReadInterruptStatus
    .else
    JP ReadInterruptStatus
    StatusRead:
    .endif
    JP P,Restore
    .endif
    CALL HookTimer

    ; Sprites touched?
    EI
    LD [VdpStatus],A
    AND $20                             ; bit 5: two sprites have a pixel at the same place
    LD HL,SpriteTrap
    CALL NZ,RaiseEvent

    ; Count the interval down.
    LD HL,[IntervalCount]
    DEC HL
    LD A,H
    OR L
    JR NZ,KeepInterval
    LD HL,IntervalTrap
    CALL RaiseEvent
    LD HL,[IntervalLength]
    KeepInterval:
    LD [IntervalCount],HL

    ; Count the time.
    LD HL,[TickCount]
    INC HL
    LD [TickCount],HL

    ; Go on with the music of each voice.
    LD A,[MusicPlaying]
    LD C,A
    XOR A
    NextVoice:
    RR C
    PUSH AF
    PUSH BC
    CALL C,PlayVoiceTick
    POP BC
    POP AF
    INC A
    CP 3
    JR C,NextVoice

    ; The rest is for one interrupt in <KEY_SCAN_PERIOD>.
    LD HL,KeyScanCount
    DEC [HL]
    JR NZ,Restore
    LD [HL],KEY_SCAN_PERIOD

    ; Read the buttons: bits 7 to 4 of C are the joysticks' four, and bit 0 the space bar; 0 is pressed.
    XOR A
    CALL ReadJoystick
    AND $30
    PUSH AF
    LD A,1
    CALL ReadJoystick
    AND $30
    RLCA
    RLCA
    POP BC
    OR B
    PUSH AF
    CALL ReadSpaceRow
    AND $01
    POP BC
    OR B
    LD C,A

    ; Those newly pressed raise their events.
    LD HL,TriggerState
    XOR [HL]
    AND [HL]
    LD [HL],C
    LD C,A
    RRCA
    LD HL,TriggerTraps
    CALL C,RaiseEvent
    RL C
    LD HL,TriggerTraps+4*3
    CALL C,RaiseEvent
    RL C
    LD HL,TriggerTraps+2*3
    CALL C,RaiseEvent
    RL C
    LD HL,TriggerTraps+3*3
    CALL C,RaiseEvent
    RL C
    LD HL,TriggerTraps+1*3
    CALL C,RaiseEvent

    ; Read the keyboard.
    XOR A
    LD [KeyClicked],A
    CALL ScanKeyboard
    JR NZ,Restore

    ; No key waits to be read: count to the repeat, and then forget the keys held so that they count as new.
    LD HL,KeyRepeatCount
    DEC [HL]
    JR NZ,Restore
    LD [HL],KEY_REPEAT
    LD HL,OldKeys
    LD DE,OldKeys+1
    LD BC,10
    LD [HL],$FF
    LDIR
    CALL AddNewKeys
    Restore:
    POP IX
    POP IY
    POP AF
    POP BC
    POP DE
    POP HL
    EX AF,AF'
    EXX
    POP AF
    POP BC
    POP DE
    POP HL
    EI
    RET
.endproc
