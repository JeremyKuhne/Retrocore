; retrocore: style=strict

;; `BEEP`, with one of four sounds and volumes that the clock's memory keeps.

;; Makes the sound that <SetBeep> chose.
;; Keeps: HL
.proc Beep
    PUSH HL
    CALL ReadBeepSettings
    PUSH AF
    DEC B
    JR Z,Chord
    DEC B
    JR Z,TwoTones
    DEC B
    JR Z,ThreeTones

    ; The first sound: one tone, for a time.
    LD E,$55
    CALL PlayFadingTone::SetPeriodA
    CALL SetMixer
    CALL GetVolume
    LD A,8
    CALL WriteSound
    .if MODEL < MODEL_FSA1ST
    LD BC,2000
    .else
    LD BC,41
    .endif
    CALL Delay
    Finish:
    CALL InitializeSound
    POP AF
    LD B,CLOCK_MODE                     ; the block that was selected
    WriteAndReturn:
    POP HL
    JP WriteNextClock

    ; The second: a tone on each channel, almost the same, that fades.
    Chord:
    LD HL,LongDelays
    LD E,%10111000                      ; all three tones
    CALL SetMixer::WriteMixer
    LD E,$A7
    LD A,2
    CALL PlayFadingTone::SetPeriod
    LD E,$A8
    LD A,4
    CALL PlayFadingTone::SetPeriod
    LD E,$A6
    LastTone:
    CALL PlayFadingTone
    JR Finish

    ; The third: a tone and a lower one.
    TwoTones:
    LD HL,LongDelays
    CALL SetMixer
    LD E,$2A
    CALL PlayFadingTone
    LD E,$35
    JR LastTone

    ; The fourth: three tones.
    ThreeTones:
    LD HL,ShortDelays
    CALL SetMixer
    LD E,$6B
    CALL PlayFadingTone
    LD E,$47
    CALL PlayFadingTone
    LD E,$55
    JR LastTone
.endproc

;; Reads <SetBeep>'s settings, and leaves block 2 of the clock selected.
;; Out: B = the sound, 0 to 3, C = the volume, 0 to 3, A = the clock's mode register before
;; Keeps: DE, HL
.proc ReadBeepSettings
    LD B,CLOCK_MODE
    CALL ReadNextClock
    PUSH AF
    CALL SelectSettingsBlock
    LD B,10
    CALL ReadNextClock
    LD C,A
    RRCA
    RRCA
    AND 3
    LD B,A
    LD A,C
    AND 3
    LD C,A
    POP AF
    RET
.endproc

;; Plays a tone that fades.
;; In: E = its period, HL = the delays of the four volumes, C = the volume, B = 0
;; Keeps: BC, HL
.proc PlayFadingTone
    CALL SetPeriodA
    PUSH BC
    PUSH HL
    CALL GetVolume
    POP HL
    PUSH HL

    ; Each volume has its own delay, as it has more or fewer steps to go.
    ADD HL,BC
    ADD HL,BC
    LD C,[HL]
    INC HL
    LD B,[HL]
    NextStep:
    LD A,8
    CALL WriteSound
    LD A,9
    CALL WriteSound
    LD A,$0A
    CALL WriteSound
    CALL Delay
    DEC E
    JR NZ,NextStep
    POP HL
    POP BC
    RET
    SetPeriodA:
    XOR A
    ;; Sets a channel's period.
    ;; In: A = the channel's first register, E = the period
    ;; Out: E = 0, A = the register after the first
    SetPeriod:
    CALL WriteSound
    LD E,0
    INC A
    JR WriteSound
.endproc

;; Turns on channel A's tone alone.
;; Out: E = what the mixer has now
;; Keeps: BC, HL
.proc SetMixer
    LD E,%10111110
    WriteMixer:
    LD A,7
.endproc

;; Writes a register of the sound chip.
;; In: A = the register, E = the value
;; Keeps: AF, BC, DE, HL
.proc WriteSound
    DI
    OUT [PsgSelect],A
    PUSH AF
    LD A,E
    EI
    OUT [PsgWrite],A
    POP AF
    RET
.endproc

;; Waits: in the FS-A1ST by milliseconds, and in the others by turns of 70 clock cycles, which are 19.6 microseconds.
;; In: BC = the turns; in the FS-A1ST, C = the milliseconds
;; Keeps: BC, DE, HL
.proc Delay
    .if MODEL < MODEL_FSA1ST
    PUSH BC
    NextTurn:
    DEC BC
    EX [SP],HL
    EX [SP],HL
    LD A,B
    OR C
    JR NZ,NextTurn
    POP BC
    RET
    .else
    JP WaitMilliseconds
    .endif
.endproc

;; Gets the sound chip's volume for a setting.
;; In: C = the setting, 0 to 3
;; Out: E = the volume, B = 0
;; Keeps: A, C, D
.proc GetVolume
    LD B,0
    LD HL,BeepVolumes
    ADD HL,BC
    LD E,[HL]
    RET
.endproc

;; The sound chip's volume for each of `SET BEEP`'s.
BeepVolumes:
    .byte 4,7,10,15

;; The delays of a fading tone's steps, for each volume.
LongDelays:
    .if MODEL < MODEL_FSA1ST
    .word $10D8, $09A0, $06BD, $047E
    .else
    .word $0058, $0033, $0023, $0018
    .endif

;; As <LongDelays>.
ShortDelays:
    .if MODEL < MODEL_FSA1ST
    .word $059D, $0335, $023F, $017F
    .else
    .word $001E, $0011, $000C, $0008
    .endif
