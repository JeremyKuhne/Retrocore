; retrocore: style=strict

;; What the settings do.
;;
;; A setting's routine runs when its value changes, when its screen starts, and when another setting makes it necessary.

;; Runs the routine of a line of the settings.
;; In: RowPointer = the line's <Row>
;; Keeps: IX, IY
.proc ApplySetting
    PUSH IX
    PUSH IY
    LD IX,[RowPointer]
    LD IY,[MidbPointer]
    LD A,[IX+Row::SETTING]
    CP ValueKind::NONE
    JR Z,Return
    ADD A,A
    LD HL,SettingRoutines
    LD E,A
    RST FetchField
    PUSH DE
    LD HL,Settings
    LD E,[IX+Row::SETTING]
    LD D,0
    ADD HL,DE
    LD A,[HL]
    LD C,A
    POP DE
    EX DE,HL
    CALL JumpToRoutine
    Return:
    POP IY
    POP IX
    RET
.endproc

;; The routine of each setting in <Setting>. Each has the value in A and C, its address in DE, its own address in HL,
;; and the <Midb> in IY.
SettingRoutines:
    .word ShowSettings::DoNothing, SetPitch, SetPitch, SetTempo
    .word SetClock, SetLfoRateEntry, SetTremoloEntry, SetVibratoEntry
    .word SetFirstVoice, SetSecondVoice, SetSoloVolume, SetBalance
    .word SetDetune, SetTrigger, SetSustain, SetPortamentoRate::SetPortamento
    .word SetPortamentoMode, SetPortamentoRate, SetFirstOctave, SetSecondOctave
    .word SetRhythm, SetBassVoice, SetChordVoice, SetRhythmVolume
    .word SetChordKeys, DisableRhythm, SetChannel, SetPolyVoice1
    .word SetPolyVoice1::Voice2, SetPolyVoice1::Voice3, SetPolyVoice1::Voice4, SetPolyVolume2::Volume1
    .word SetPolyVolume2, SetPolyVolume2::Volume3, SetPolyVolume2::Volume4, SetPolySustain
    .word SetPlayMode, SetPolyDetune, SetFirstOctave, SetSecondOctave
    .word SetChannel1, SetChannel1::Channel2, SetChannel1::Channel3, SetChannel1::Channel4

;; Sets the chords' voice.
;; In: A, C = the value
.proc SetChordVoice
    LD B,CHORD_INSTRUMENT
    LD D,CHORD_VOICES-1
    JR SetBassVoice::Load
.endproc

;; Sets the bass's voice.
;; In: A, C = the value
.proc SetBassVoice
    LD B,BASS_INSTRUMENT
    LD D,BASS_VOICES-1
    Load:
    AND A
    LD A,NO_VOICE
    JR Z,GotVoice
    LD A,C
    ADD A,D
    GotVoice:
    LD C,A
    JP LoadChosenVoiceEntry
.endproc

;; Sets the solo mode's first voice.
.proc SetFirstVoice
    LD B,0
    LD HL,Settings+Setting::VOICES
    JR SetSecondVoice::Load
.endproc

;; Sets its second voice.
.proc SetSecondVoice
    LD B,1
    LD HL,Settings+Setting::VOICES+1
    Load:
    DI
    LD C,[HL]
    CALL LoadMonitorVoiceEntry
.endproc

;; Shows the settings of the low frequency oscillator, which a voice may have changed, on the solo screen.
.proc TakeSoloOscillator
    CALL ReadVoiceLfoEntry
    LD HL,SoloOscillatorRows
    JP ShowAndApply
.endproc

;; The lines of the oscillator's settings, for <ShowAndApply>.
SoloOscillatorRows:
    .byte $0E, $0F, $10, $FF, $FF

;; Sets the poly mode's first voice.
.proc SetPolyVoice1
    LD B,0
    ; Each LD HL,nn skips the next two bytes.
    .byte $21
    Voice3:
    LD B,2
    .byte $21
    Voice4:
    LD B,3
    .byte $21
    Voice2:
    LD B,1
    LD E,B
    LD D,0
    LD HL,Settings+Setting::POLY_VOICES
    ADD HL,DE
    DI
    LD C,[HL]
    CALL LoadMonitorVoiceEntry
.endproc

;; Shows the settings of the low frequency oscillator on the poly screen.
.proc TakePolyOscillator
    CALL ReadVoiceLfoEntry
    LD HL,PolyOscillatorRows
    JP ShowAndApply
.endproc

;; The lines of the oscillator's settings, for <ShowAndApply>.
PolyOscillatorRows:
    .byte $0F, $10, $11, $FF, $FF

;; Sets the volume of the accompaniment's four instruments.
.proc SetRhythmVolume
    LD B,4
    LD C,CHORD_INSTRUMENT
    NextInstrument:
    PUSH BC
    LD B,C
    LD HL,Settings+Setting::RHYTHM_VOLUME
    CALL SetLevel
    POP BC
    INC C
    DJNZ NextInstrument
    RET
.endproc

;; Sets the volume of the poly mode's second voice.
.proc SetPolyVolume2
    LD B,1
    ; Each LD HL,nn skips the next two bytes.
    .byte $21
    Volume3:
    LD B,2
    .byte $21
    Volume4:
    LD B,3
    .byte $21
    Volume1:
    LD B,0
    LD E,B
    LD HL,Settings+Setting::POLY_VOLUMES
    LD D,0
    ADD HL,DE
.endproc

;; Sets the volume of an instrument.
;; In: HL = the address of the value; B = the instrument
.proc SetLevel
    DI
    LD A,[HL]
    LD HL,VolumeLevels
    RST AddToPointer
    LD C,[HL]
    ;; In: C = the volume as the driver takes it
    Set:
    LD A,SetupCall::SET_VOLUME
    RST CallSetup
    RET
.endproc

;; Sets the volume of the solo mode.
.proc SetSoloVolume
    DI
    LD A,[Settings+Setting::VOLUME]
    LD HL,VolumeLevels
    RST AddToPointer
    LD A,[HL]
    ;; In: A = the volume as the driver takes it
    GotVolume:
    LD [SoloVolume],A
.endproc

;; Sets the volumes of the solo mode's two voices, by the balance.
.proc SetBalance
    LD B,0
    LD HL,FirstVoiceCuts
    CALL SetBalancedVolume
    LD B,1
    LD HL,SecondVoiceCuts
.endproc

;; Sets the volume of one of them.
;; In: B = its instrument; HL = how much each place of the balance takes from its volume
.proc SetBalancedVolume
    DI
    LD A,[Settings+Setting::BALANCE]
    RST AddToPointer
    LD C,[HL]
    LD A,[SoloVolume]
    SUB C
    JR NC,GotVolume
    XOR A
    GotVolume:
    LD C,A
    LD A,SetupCall::SET_VOLUME
    RST CallSetup
    RET
.endproc

;; The volumes for the driver.
VolumeLevels:
    .byte $00, $80, $90, $A0, $B0, $C0, $C8, $D0, $D8, $E0, $E8, $F0, $F8, $FF

;; What the balance takes from the first voice's volume.
FirstVoiceCuts:
    .byte $00, $00, $00, $00, $00, $00, $00, $10, $20, $30, $40, $50, $FF

;; And from the second's.
SecondVoiceCuts:
    .byte $FF, $50, $40, $30, $20, $10, $00, $00, $00, $00, $00, $00, $00

;; Sets the rhythm's pattern.
;; In: C = the value
.proc SetRhythm
    LD A,RealtimeCall::SET_PATTERN
    RST CallRealtime
    RET
.endproc

;; Sets the tempo, the time between the interrupts of clock B.
;; In: A = the value; IY = the <Midb>
.proc SetTempo
    ADD A,A
    ADD A,A
    ADD A,$A0
    LD [IY+Midb::CLOCK_B+1],A
    RET
.endproc

;; Sets if the music keyboard's lower keys choose chords.
;; In: C = the value
.proc SetChordKeys
    PUSH BC
    LD A,[RhythmState]
    CALL ChooseParts
    POP BC
    DI
    LD HL,RhythmFlags
    BIT RHYTHM_STARTED_BIT,[HL]
    JR NZ,Link
    RES RHYTHM_FOR_CHORD_BIT,[HL]
    BIT 0,C
    JR Z,Link
    SET RHYTHM_FOR_CHORD_BIT,[HL]
    Link:
    EI
    CALL LinkMusicKeyboard
    JP DrawKeyboard
.endproc

;; Chooses the parts of the accompaniment: only the percussion, unless it is on and there are chords from the keyboard
;; or the recorder.
;; In: A = <RHYTHM_ENABLED> if it is on, or 0
.proc ChooseParts
    DI
    LD C,PART_DRUMS
    RLCA
    JR NC,Choose
    LD A,[Settings+Setting::CHORD_KEYS]
    AND A
    JR NZ,AllParts
    LD A,[RecorderState]
    AND RECORDER_RECORDS|RECORDER_ON|RECORDER_SECOND_TRACK
    CP RECORDER_ON|RECORDER_SECOND_TRACK
    JR NZ,Choose
    AllParts:
    LD C,PART_CHORDS|PART_BASS|PART_DRUMS|PART_CHORD_RHYTHM
    Choose:
    LD A,RealtimeCall::SET_PARTS
    RST CallRealtime
    RET
.endproc

;; Sets the play mode: gives the voices their channels and applies the settings that depend on it.
.proc SetPlayMode
    CALL AssignPolyChannels
    LD C,0
    CALL SetInstrumentSustain
    LD HL,PlayModeRows
    CALL ShowAndApply
    JP ApplySplit
.endproc

;; The lines to show, and those to apply: for <ShowAndApply>.
PlayModeRows:
    .byte $01, $02, $03, $05, $06, $07, $0B, $0D
    .byte $FF
    .byte $00, $0A, $0B, $FF

;; Gives the poly mode's instruments the sound chip's channels: all to the first voice, but two to each other voice that
;; has a MIDI channel, and in split and dual mode the first and the second
;; voice share the rest equally.
;; In: A = the play mode
.proc AssignPolyChannels
    PUSH AF
    LD A,2
    CALL StopSource
    POP AF
    AND A
    JR NZ,Two
    LD BC,0
    LD DE,0
    LD A,[Settings+Setting::POLY_MIDI+1]
    CP NO_CHANNEL
    JR Z,Try3
    LD C,1<<4|1
    Try3:
    LD A,[Settings+Setting::POLY_MIDI+2]
    CP NO_CHANNEL
    JR Z,Try4
    LD D,2<<4|2
    Try4:
    LD A,[Settings+Setting::POLY_MIDI+3]
    CP NO_CHANNEL
    JR Z,Assign
    LD E,3<<4|3
    Assign:
    LD A,SetupCall::ASSIGN_CHANNELS
    RST CallSetup

    ; The second voice plays only its MIDI channel, from queue 1.
    LD B,1
    LD DE,$81<<8|0
    LD A,SetupCall::LINK_INSTRUMENT
    RST CallSetup
    RET
    Two:
    LD BC,1<<8|1
    LD DE,1<<8|1
    LD A,[Settings+Setting::POLY_MIDI+2]
    CP NO_CHANNEL
    JR Z,Try4OfTwo
    LD D,2<<4|2
    Try4OfTwo:
    LD A,[Settings+Setting::POLY_MIDI+3]
    CP NO_CHANNEL
    JR Z,AssignTwo
    LD E,3<<4|3
    AssignTwo:
    LD A,SetupCall::ASSIGN_CHANNELS
    RST CallSetup

    ; The second voice plays the first's queue, 0.
    LD B,1
    LD DE,$80<<8|0
    LD A,SetupCall::LINK_INSTRUMENT
    RST CallSetup
    RET
.endproc

;; Sets the sustain of the poly mode's first voice, and of the second if the play mode isn't single.
.proc SetPolySustain
    LD B,0
    CALL SetOne
    LD A,[Settings+Setting::PLAY_MODE]
    AND A
    RET Z
    LD B,1
    SetOne:
    LD HL,Settings+Setting::POLY_SUSTAIN
    JR SetInstrumentSustain
.endproc

;; Sets the sustain of the solo mode's two voices.
.proc SetSustain
    LD B,0
    CALL SetOne
    LD B,1
    SetOne:
    LD HL,Settings+Setting::SUSTAIN
.endproc

;; Sets an instrument's sustain.
;; In: HL = the address of the value; B = the instrument, 0 or 1
.proc SetInstrumentSustain
    DI
    LD C,[HL]
    ;; In: C = the value
    GotValue:
    PUSH IY
    LD A,B
    CALL FindSoloInstrumentEntry
    LD A,[IY+Idb::MODE]
    AND <~1
    BIT 0,C
    JR Z,GotMode
    OR 1
    GotMode:
    LD C,A
    POP IY
    ;; Sets the <Idb::MODE>.
    ;; In: C = the mode; B = the instrument
    Set:
    LD A,SetupCall::SET_MODE
    RST CallSetup
    RET
.endproc

;; Sets the speed of the solo mode's portamento.
.proc SetPortamentoRate
    DI
    LD A,[Settings+Setting::PORTAMENTO_RATE]
    LD HL,PortamentoTimes
    RST AddToPointer
    LD A,[HL]
    LD [PortamentoTime],A
    ;; Turns the portamento on or off.
    SetPortamento:
    PUSH IY
    DI
    LD C,0
    LD A,[Settings+Setting::PORTAMENTO]
    AND A
    JR Z,GotTime
    LD A,[PortamentoTime]
    GotTime:
    LD IY,[SoloInstruments]
    LD [IY+Idb::PORTAMENTO],A
    LD IY,[SoloInstruments+2]
    LD [IY+Idb::PORTAMENTO],A
    EI
    POP IY
    RET
.endproc

;; The times of the portamento for the driver.
PortamentoTimes:
    .byte $00, $20, $40, $50, $60, $70, $80, $90, $A0, $B0, $C0, $D0, $FF

;; Sets if the solo mode's portamento is full or only for tied keys.
;; In: C = the value
.proc SetPortamentoMode
    PUSH BC
    LD B,0
    LD IY,[SoloInstruments]
    CALL SetInstrumentPortamento
    POP BC
    LD B,1
    LD IY,[SoloInstruments+2]
.endproc

;; Sets it for one instrument.
;; In: B = the instrument; C = the value; IY = the <Idb>
.proc SetInstrumentPortamento
    DI
    LD A,[IY+Idb::MODE]
    AND <~4
    BIT 0,C
    JR Z,GotMode
    OR 4
    GotMode:
    LD C,A
    JP SetInstrumentSustain::Set
.endproc

;; Sets if the solo mode's tied keys share one trigger.
;; In: C = the value
.proc SetTrigger
    PUSH BC
    LD B,0
    LD IY,[SoloInstruments]
    CALL SetInstrumentTrigger
    POP BC
    LD B,1
    LD IY,[SoloInstruments+2]
.endproc

;; Sets it for one instrument.
;; In: B = the instrument; C = the value; IY = the <Idb>
.proc SetInstrumentTrigger
    DI
    LD A,[IY+Idb::MODE]
    AND <~2
    BIT 0,C
    JR Z,GotMode
    OR 2
    GotMode:
    LD C,A
    JP SetInstrumentSustain::Set
.endproc

;; Sets the detune of the poly mode's second voice, which only the dual mode has.
;; In: C = the value
.proc SetPolyDetune
    LD A,[Settings+Setting::PLAY_MODE]
    CP 2
    JR Z,SetDetune
    LD A,0
    JR SetDetune::GotDetune
.endproc

;; Sets the detune of the second voice.
;; In: C = the value, in 32nds of a semitone
.proc SetDetune
    LD A,C
    ADD A,A
    ADD A,A
    ADD A,A
    GotDetune:
    LD IY,[SoloInstruments+2]
    LD [IY+Idb::TRANSPOSITION],A
    RET
.endproc

;; Sets the octave of the first voice.
;; In: A = the value
.proc SetFirstOctave
    LD IY,[SoloInstruments]
    Set:
    LD C,0
    CP 1
    JR Z,GotSemitones
    LD C,<-12
    AND A
    JR Z,GotSemitones
    LD C,12
    GotSemitones:
    LD A,C
    LD [IY+Idb::TRANSPOSITION+1],A
    RET
.endproc

;; Sets the octave of the second voice.
;; In: A = the value
.proc SetSecondOctave
    LD IY,[SoloInstruments+2]
    JR SetFirstOctave::Set
.endproc

;; Sets the transposition and the tuning of all instruments.
;; In: IY = the <Midb>
.proc SetPitch
    LD A,[Settings+Setting::TUNING]
    LD L,A

    ; The tuning is in 64ths of a semitone, with 32 for none.
    LD H,0
    ADD HL,HL
    ADD HL,HL
    LD DE,-32*4&$FFFF
    ADD HL,DE
    LD A,[Settings+Setting::TRANSPOSE]
    SUB 6
    LD D,A
    LD E,0
    ADD HL,DE
    LD [IY+Midb::TRANSPOSITION],L
    LD [IY+Midb::TRANSPOSITION+1],H
    RET
.endproc

;; Sets if the recorder and the rhythm have the computer's clock or MIDI's.
;; In: C = the value
.proc SetClock
    PUSH BC
    CALL StopRecorder
    CALL DisableRhythm
    LD HL,Modes
    LD A,$13                            ; the line of the tempo on the poly screen
    BIT MODE_SOLO_BIT,[HL]
    JR Z,GotRow
    LD A,$19                            ; and on the solo screen
    GotRow:
    CALL ShowRow                        ; the tempo is dimmed with MIDI's clock
    POP BC
    DI

    ; Put the value in bit 7 of <RecorderClock>.
    LD A,[RecorderClock]
    RLA
    RR C
    RRA
    LD [RecorderClock],A
    CALL ReleaseClock
    RET
.endproc

;; Sets the solo mode's MIDI channel.
;; In: C = the value
.proc SetChannel
    LD A,0
    JP StopSource
.endproc

;; Sets the MIDI channel of the poly mode's first voice.
;; In: C = the value
.proc SetChannel1
    LD A,1
    ; Each LD HL,nn skips the next two bytes.
    .byte $21
    Channel2:
    LD A,2
    .byte $21
    Channel3:
    LD A,3
    .byte $21
    Channel4:
    LD A,4
    CALL StopSource
    LD A,[Settings+Setting::PLAY_MODE]
    CALL AssignPolyChannels
    LD HL,ChannelRows
    JP ShowAndApply
.endproc

;; The lines to show, and those to apply: for <ShowAndApply>.
ChannelRows:
    .byte $16, $17, $18, $19, $FF, $FF
