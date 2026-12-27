; retrocore: style=strict

;; Loading voices into instruments and the sound chip.

;; Copies a voice from a library into an instrument, but not to the sound chip: S-call $15.
;; In: B = the instrument; C = the voice, as <FindVoice> takes it
;; Out: A = 0, carry = clear
.proc GetVoice
    CALL FindVoiceAndInstrument

    ; Clear the voice and the 16 bytes after it. Carry isn't checked first, so without the instrument it clears
    ; 64 bytes from its place in the table of instruments on.
    PUSH AF
    PUSH BC
    PUSH DE
    PUSH HL
    LD [HL],0
    LD D,H
    LD E,L
    INC DE
    LD BC,USER_VOICE_SIZE-1
    LDIR
    POP HL
    POP DE
    POP BC
    POP AF
    EX DE,HL
    CALL NC,CopyVoice
    RST ReturnOk
.endproc

;; Copies an instrument's voice into the user's library: S-call $16.
;; In: B = the instrument; C = the voice, as <FindVoice> takes it, from 64 on
;; Out: A = 0, carry = clear
.proc PutVoice
    CALL FindVoiceAndInstrument
    JP C,ReturnOk::Clear
.endproc

;; Copies a voice.
;; In: BC, DE, HL = as `LDIR` takes them
;; Out: A = 0, carry = clear
.proc CopyVoice
    LDIR
    RST ReturnOk
.endproc

;; Finds a voice in its library and in an instrument.
;; In: B = the instrument; C = the voice, as <FindVoice> takes it
;; Out: carry = set if there is no such instrument or library; HL = the instrument's voice; DE = the library's; BC =
;;   its size; IY = the <Idb>
.proc FindVoiceAndInstrument
    CALL FindInstrument::InB
    JR C,FindVoice::None
.endproc

;; Finds a voice in its library.
;; In: C = the voice: from 0 on in <FactoryVoices>, and from 64 on in the user's; IY = an <Idb>
;; Out: carry = set if the user has no voices, and DE = <BlankVoice>; otherwise HL = the voice of the <Idb>; DE = the
;;   library's; BC = the voice's size
.proc FindVoice
    LD A,C
    LD D,0
    AND $3F
    LD E,A
    LD HL,FactoryVoices
    BIT 6,C
    JR Z,Times32

    ; The user's voices come after a header.
    PUSH DE
    LD HL,[MidbPointer]
    LD E,Midb::USER_VOICES
    RST FetchField
    EX DE,HL
    POP DE
    LD A,H
    OR L
    JR Z,None
    PUSH DE
    LD DE,USER_VOICES_HEADER
    ADD HL,DE
    POP DE

    ; A voice of the user's has 64 bytes, twice 32, and a factory voice 48, 32 and 16.
    Times32:
    LD B,5
    Double:
    OR A
    RL E
    RL D
    DJNZ Double
    ADD HL,DE
    BIT 6,C
    JR NZ,Add
    OR A
    RR D
    RR E
    Add:
    ADD HL,DE
    PUSH HL
    PUSH IY
    POP HL
    LD DE,Idb::VOICE
    ADD HL,DE
    POP DE
    LD A,C
    LD BC,USER_VOICE_SIZE
    BIT 6,A
    JR NZ,Found
    LD BC,.sizeof(Voice)
    Found:
    OR A
    RET
    None:
    SCF
    LD DE,BlankVoice
    RET
.endproc

;; Copies a voice into an instrument and loads it: S-call $19, <GetVoice> and <LoadVoice> in one.
;; In: B = the instrument; C = the voice, as <FindVoice> takes it
;; Out: A = 0, carry = clear
.proc UseVoice
    PUSH BC
    CALL GetVoice
    POP BC
.endproc

;; Loads an instrument's voice into the sound chip's channels: S-call $14.
;; In: B = the instrument
;; Out: A = 0, carry = clear
.proc LoadVoice
    CALL FindInstrument::InB
    JR C,Done

    ; Silence the channels first: with sustain on and a sustain rate of 15, the notes end at once.
    PUSH BC
    LD D,[IY+Idb::MODE]
    LD E,[IY+Idb::SUSTAIN]
    PUSH DE
    LD [IY+Idb::SUSTAIN],$0F
    SET 0,C
    CALL SetMode
    POP DE
    LD [IY+Idb::MODE],D
    LD [IY+Idb::SUSTAIN],E
    POP BC
    PUSH BC
    LD A,[IY+Idb::CHANNELS]
    AND $80
    JR Z,Load
    LD A,Midb::NOISE
    LD HL,[MidbPointer]
    RST AddToPointer
    LD A,[HL]
    AND $7F
    LD [HL],A

    ; Stop the notes, and take the oscillator's settings if the voice has them, and the noise's
    ; for channel 7.
    Load:
    CALL StopChannels
    BIT 7,[IY+Idb::VOICE+Voice::TREMOLO]
    JR Z,CheckNoise
    CALL TakeLfo
    CheckNoise:
    LD A,[IY+Idb::CHANNELS]
    CP %10000000                        ; channel 7 alone has the noise
    JR NZ,LoadChannels
    LD A,[IY+Idb::VOICE+Voice::NOISE]
    AND $9F
    LD B,A
    LD A,Midb::NOISE
    LD HL,[MidbPointer]
    RST AddToPointer
    LD [HL],B
    LoadChannels:
    CALL LoadChannelSettings
    CALL FindVoiceLevels
    CALL LoadOperators
    POP BC
    PUSH BC
    CALL PrepareChannels
    POP BC
    LD C,[IY+Idb::MODE]
    CALL SetMode
    CALL SetAttenuation
    CALL LoadLevels
    CALL LoadLfo
    Done:
    RST ReturnOk
.endproc

;; Stops the notes on all channels of an instrument.
;; In: IY = the <Idb>
.proc StopChannels
    LD C,[IY+Idb::CHANNELS]
    LD B,8
    XOR A
    NextChannel:
    RRC C
    JR NC,NotMine
    PUSH BC
    PUSH AF
    CALL FindChannel
    CALL StopNote
    POP AF
    POP BC
    NotMine:
    INC A
    DJNZ NextChannel
    RET
.endproc

;; Takes a voice's oscillator for all instruments.
;; In: IY = the <Idb>
;; Keeps: DE, HL, IX
.proc TakeLfo
    PUSH IX
    LD IX,[MidbPointer]
    LD A,[IY+Idb::VOICE+Voice::LFO_RATE]
    LD [IX+Midb::LFO_RATE],A
    LD A,[IY+Idb::VOICE+Voice::TREMOLO]
    LD [IX+Midb::TREMOLO],A
    LD A,[IY+Idb::VOICE+Voice::VIBRATO]
    LD [IX+Midb::VIBRATO],A
    LD A,[IY+Idb::VOICE+Voice::NOISE]
    RLCA
    RLCA
    RLCA
    AND 3
    LD B,A
    LD A,[IX+Midb::LFO_WAVE]            ; bit 6 is the chip's CT1, on for the speech
    AND $C0
    OR B
    LD [IX+Midb::LFO_WAVE],A
    POP IX
    RET
.endproc

;; Loads what a voice says for the whole channel: its outputs, operators' connection, pitch and sensitivity.
;; In: IY = the <Idb>
.proc LoadChannelSettings
    CALL FindConnection
    LD C,Sound::CONNECTION
    CALL LoadAll
    LD A,13                             ; the lowest key, C sharp
    ADD A,[IY+Idb::VOICE+Voice::TRANSPOSITION]
    CALL SemitoneToKey
    LD C,Sound::KEY_CODE
    CALL LoadAll
    LD A,0
    LD C,Sound::KEY_FRACTION
    CALL LoadAll
    LD A,[IY+Idb::VOICE+Voice::SENSITIVITY]
    LD C,Sound::SENSITIVITY
    ;; Writes A to register C, or the one after for each channel, for all channels of the instrument.
    LoadAll:
    LD D,[IY+Idb::CHANNELS]
    LD B,8
    NextChannel:
    RR D
    CALL C,WriteSound
    INC C
    DJNZ NextChannel
    RET
.endproc

;; Takes the levels, the scaling and the velocity's sensitivity of a voice's operators apart, for <FindLevel>.
;; In: IY = the <Idb>
.proc FindVoiceLevels
    LD A,[IY+Idb::VOICE+Voice::TRANSPOSITION]
    LD [IY+Idb::VOICE_TRANSPOSITION],A
    LD A,[IY+Idb::VOICE+Voice::VIBRATO]
    LD [IY+Idb::LFO_SYNC],A
    PUSH IY
    CALL PointToOperators
    NextLevel:
    LD A,[IX+Idb::VOICE+Voice::OPERATOR_1+Operator::SCALING]
    AND $0F
    ADD A,[IX+Idb::VOICE+Voice::OPERATOR_1+Operator::LEVEL]
    JP P,GotLevel
    LD A,$7F
    GotLevel:
    LD [IY+Idb::LEVELS],A
    ADD IX,DE
    INC IY
    DJNZ NextLevel
    POP IY
    PUSH IY
    CALL PointToOperators
    NextScaling:
    LD A,[IX+Idb::VOICE+Voice::OPERATOR_1+Operator::VELOCITY]
    AND $80
    LD C,A
    LD A,[IX+Idb::VOICE+Voice::OPERATOR_1+Operator::SCALING]
    RRCA
    RRCA
    RRCA
    RRCA
    AND $0F
    OR C
    LD [IY+Idb::SCALING],A
    ADD IX,DE
    INC IY
    DJNZ NextScaling
    POP IY
    PUSH IY
    CALL PointToOperators
    NextVelocity:
    LD A,[IX+Idb::VOICE+Voice::OPERATOR_1+Operator::VELOCITY]
    LD C,A
    RRCA
    RRCA
    RRCA
    RRCA
    AND 7
    LD [IY+Idb::VELOCITY],A
    LD A,C
    AND 1
    BIT 7,[IX+Idb::VOICE+Voice::OPERATOR_1+Operator::DECAY_1] ; an operator that is heard has the tremolo's bit
    JR Z,Store
    SET 7,A
    Store:
    LD [IY+Idb::CARRIER],A
    ADD IX,DE
    INC IY
    DJNZ NextVelocity
    POP IY
    RET
.endproc

;; Starts a loop over the four operators.
;; In: IY = the <Idb>
;; Out: IX = the <Idb>, to step along the operators; DE = an operator's size; B = 4
.proc PointToOperators
    PUSH IY
    POP IX
    LD DE,.sizeof(Operator)
    LD B,4
    RET
.endproc

;; Loads a voice's operators, all but the levels and the release rates, in the sound chip's order: 1, 3, 2, 4.
;; In: IY = the <Idb>
.proc LoadOperators
    LD C,Sound::DETUNE
    LD A,[IY+Idb::VOICE+Voice::OPERATOR_1+Operator::DETUNE]
    CALL LoadAll
    LD A,[IY+Idb::VOICE+Voice::OPERATOR_3+Operator::DETUNE]
    CALL LoadAll
    LD A,[IY+Idb::VOICE+Voice::OPERATOR_2+Operator::DETUNE]
    CALL LoadAll
    LD A,[IY+Idb::VOICE+Voice::OPERATOR_4+Operator::DETUNE]
    CALL LoadAll
    LD C,Sound::ATTACK
    LD A,[IY+Idb::VOICE+Voice::OPERATOR_1+Operator::ATTACK]
    CALL LoadAll
    LD A,[IY+Idb::VOICE+Voice::OPERATOR_3+Operator::ATTACK]
    CALL LoadAll
    LD A,[IY+Idb::VOICE+Voice::OPERATOR_2+Operator::ATTACK]
    CALL LoadAll
    LD A,[IY+Idb::VOICE+Voice::OPERATOR_4+Operator::ATTACK]
    CALL LoadAll
    LD C,Sound::DECAY_1
    LD A,[IY+Idb::VOICE+Voice::OPERATOR_1+Operator::DECAY_1]
    CALL LoadAll
    LD A,[IY+Idb::VOICE+Voice::OPERATOR_3+Operator::DECAY_1]
    CALL LoadAll
    LD A,[IY+Idb::VOICE+Voice::OPERATOR_2+Operator::DECAY_1]
    CALL LoadAll
    LD A,[IY+Idb::VOICE+Voice::OPERATOR_4+Operator::DECAY_1]
    CALL LoadAll
    LD C,Sound::DECAY_2
    LD A,[IY+Idb::VOICE+Voice::OPERATOR_1+Operator::DECAY_2]
    CALL LoadAll
    LD A,[IY+Idb::VOICE+Voice::OPERATOR_3+Operator::DECAY_2]
    CALL LoadAll
    LD A,[IY+Idb::VOICE+Voice::OPERATOR_2+Operator::DECAY_2]
    CALL LoadAll
    LD A,[IY+Idb::VOICE+Voice::OPERATOR_4+Operator::DECAY_2]
    ;; Writes A to a register of all channels of the instrument. C is the first channel's register, and goes 8 on.
    LoadAll:
    LD D,[IY+Idb::CHANNELS]
    LD B,8
    NextChannel:
    RR D
    CALL C,WriteKey::Register
    INC C
    DJNZ NextChannel
    RET
.endproc

;; Gives each of an instrument's channels its own number with the voice's operators, and levels to start with.
;; In: B = the instrument; IY = its <Idb>
.proc PrepareChannels
    PUSH BC
    LD D,[IY+Idb::CHANNELS]
    LD E,[IY+Idb::VOICE+Voice::OPERATORS]
    LD BC,$0800
    NextChannel:
    RR D
    JR NC,NotMine
    LD A,C
    PUSH DE
    CALL FindChannel
    LD A,C
    POP DE
    OR E
    LD [IX+Channel::NUMBER],A
    PUSH BC
    PUSH DE
    PUSH IY
    PUSH IY
    POP HL
    LD DE,Idb::VOICE+Voice::OPERATOR_1+Operator::DECAY_1
    ADD HL,DE
    LD DE,.sizeof(Operator)
    LD B,4
    NextOperator:
    LD A,[IY+Idb::LEVELS]
    ADD A,8
    BIT 7,[HL]
    JR Z,GotSum
    ADD A,8
    GotSum:
    BIT 7,A
    JR Z,GotLevel
    LD A,$7F
    GotLevel:
    LD [IX+Channel::LEVELS],A
    ADD HL,DE
    INC IX
    INC IY
    DJNZ NextOperator
    POP IY
    POP DE
    POP BC
    NotMine:
    INC C
    DJNZ NextChannel
    POP BC

    ; The percussion's channels have their operators 2 and 4 louder.
    LD A,B
    LD IX,[ChannelPointers+12]
    CP DRUM_INSTRUMENT
    JR Z,Louder
    LD IX,[ChannelPointers+14]
    CP DRUM_INSTRUMENT+1
    RET NZ
    Louder:
    LD A,[IX+Channel::LEVELS+1]
    SUB $10
    LD [IX+Channel::LEVELS+1],A
    LD A,[IX+Channel::LEVELS+3]
    SUB $10
    LD [IX+Channel::LEVELS+3],A
    RET
.endproc

;; Chooses the outputs of an instrument: S-call $17.
;; In: B = the instrument; C = bit 7 for the left output and bit 6 for the right
;; Out: A = 0, carry = clear
.proc SetOutputs
    CALL FindInstrument::InB
    LD A,C
    AND $C0
    LD C,A
    LD A,[IY+Idb::VOICE+Voice::CONNECTION]
    AND $3F
    OR C
    LD [IY+Idb::VOICE+Voice::CONNECTION],A
    CALL FindConnection
    LD C,Sound::CONNECTION
    ;; Writes A to register C, or the one after for each channel, for all channels of the instrument.
    LoadAll:
    LD B,8
    LD D,[IY+Idb::CHANNELS]
    NextChannel:
    RRC D
    CALL C,WriteKey::Register
    INC C
    DJNZ NextChannel
    RST ReturnOk
.endproc

;; Finds the sound chip's connection register for a voice, which has the two outputs' bits the other way round.
;; In: IY = the <Idb>
;; Out: A = the register
;; Keeps: DE, HL
.proc FindConnection
    LD A,[IY+Idb::VOICE+Voice::CONNECTION]
    LD B,A
    RRCA
    AND $40
    LD C,A
    LD A,B
    RLCA
    AND $80
    OR C
    LD C,A
    LD A,B
    AND $3F
    OR C
    RET
.endproc

;; Sets how much the oscillator changes an instrument: S-call $18.
;; In: B = the instrument; C = the sensitivity, as in <Voice::SENSITIVITY>
;; Out: A = 0, carry = clear
.proc SetSensitivity
    CALL FindInstrument::InB
    LD A,C
    AND $73
    LD [IY+Idb::VOICE+Voice::SENSITIVITY],A
    LD C,Sound::SENSITIVITY
    JR SetOutputs::LoadAll
.endproc
