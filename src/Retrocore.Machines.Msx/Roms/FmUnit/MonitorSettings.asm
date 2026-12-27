; retrocore: style=strict

;; Voices and the oscillator for the monitor.

;; Loads a voice for the monitor from the library it shows, the user's or the factory's.
;; In: B = the instrument; C = the voice, from 0 on
.proc LoadMonitorVoice
    LD A,[Options]
    BIT OPTION_USER_VOICES_BIT,A
    JR Z,LoadChosenVoice
    SET 6,C
.endproc

;; Loads a voice for the monitor, with a sustain rate slower than the voice's own by 6, but not 0.
;; In: B = the instrument; C = the voice, as <FindVoice> takes it
;; Keeps: IY
.proc LoadChosenVoice
    PUSH BC
    LD A,SetupCall::USE_VOICE
    RST CallSetup
    POP BC
    PUSH IY
    CALL FindInstrument::InB
    DI

    ; The rate is that of the last operator.
    LD A,[IY+Idb::VOICE+Voice::OPERATOR_4+Operator::RELEASE]
    AND $0F
    SUB 7
    JP P,GotRate
    XOR A
    GotRate:
    INC A
    LD [IY+Idb::SUSTAIN],A
    LD C,[IY+Idb::MODE]
    LD A,SetupCall::SET_MODE
    RST CallSetup
    EI
    POP IY
    RET
.endproc

;; Finds a voice in the library that the monitor shows.
;; In: A = the voice, from 0 on
;; Out: HL = its address
;; Keeps: BC, DE
.proc FindChosenVoice
    LD HL,Options
    BIT OPTION_USER_VOICES_BIT,[HL]
    JR Z,FindVoiceName
    SET 6,A
.endproc

;; Finds a voice's name, which it starts with.
;; In: A = the voice, as <FindVoice> takes it
;; Out: HL = its address
;; Keeps: BC, DE
.proc FindVoiceName
    PUSH BC
    PUSH DE
    LD C,A
    CALL FindVoiceEntry
    EX DE,HL
    POP DE
    POP BC
    RET
.endproc

;; Sets the oscillator's frequency.
;; In: A = the frequency's place in <LfoRates>; IY = the <Midb>
.proc SetLfoRate
    LD HL,LfoRates
    RST AddToPointer
    LD A,[HL]
    LD [IY+Midb::LFO_RATE],A
    Load:
    LD A,RealtimeCall::LOAD_LFO
    RST CallRealtime
    RET
.endproc

;; Sets how much the oscillator changes the level.
;; In: A = the place in <LfoDepths>; IY = the <Midb>
.proc SetTremolo
    LD HL,LfoDepths
    RST AddToPointer
    LD A,[HL]
    LD [IY+Midb::TREMOLO],A
    JR SetLfoRate::Load
.endproc

;; Sets how much the oscillator changes the pitch.
;; In: A = the place in <LfoDepths>; IY = the <Midb>
.proc SetVibrato
    LD HL,LfoDepths
    RST AddToPointer
    LD A,[HL]
    LD [IY+Midb::VIBRATO],A
    JR SetLfoRate::Load
.endproc

;; The oscillator's frequencies that the monitor can choose.
LfoRates:
    .byte $00, $93, $A3, $B3, $BD, $C3, $CC, $D0, $D4, $D8, $DC, $E1, $FF

;; The depths that it can choose.
LfoDepths:
    .byte $00, $0A, $14, $1E, $28, $31, $3A, $43, $4D, $57, $61, $6B, $75, $7F

;; Sets the monitor's settings of the oscillator to the first choices that aren't below what the voice loaded.
;; Keeps: IY
.proc ReadVoiceLfo
    PUSH IY
    LD IY,[MidbPointer]
    LD A,[IY+Midb::LFO_RATE]
    LD HL,LfoRates
    CALL FindAtLeastEntry
    LD [Settings+Setting::LFO_RATE],A
    LD A,[IY+Midb::TREMOLO]
    AND $7F
    LD HL,LfoDepths
    CALL FindAtLeastEntry
    LD [Settings+Setting::TREMOLO],A
    LD A,[IY+Midb::VIBRATO]
    AND $7F
    LD HL,LfoDepths
    CALL FindAtLeastEntry
    LD [Settings+Setting::VIBRATO],A
    POP IY
    RET
.endproc

;; Finds a value's place in a table of rising values.
;; In: A = the value; HL = the table
;; Out: A = the place of the first that isn't smaller
;; Keeps: BC, DE
.proc FindAtLeast
    PUSH BC
    LD C,0
    Next:
    CP [HL]
    JR C,Found
    JR Z,Found
    INC C
    INC HL
    JR Next
    Found:
    LD A,C
    POP BC
    RET
.endproc

;; Finds an instrument, as <FindInstrument>.
;; In: A = the instrument
;; Out: IY = its <Idb>
;; Keeps: A, BC, DE, HL
.proc FindSoloInstrument
    PUSH AF
    PUSH DE
    PUSH HL
    CALL FindInstrument
    POP HL
    POP DE
    POP AF
    RET
.endproc
