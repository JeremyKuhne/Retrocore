; retrocore: style=strict

;; Playing the queues' notes: which channel takes a note, and what happens to the one it had.

;; Plays the notes that wait in the queues: the P-call.
;; In: E = a bit for each of the queues 0 to 7; D = bit 0 for the chords, 1 for the bass, 2 for the percussion
;; Out: A = 0, carry = clear
.proc Play
    PUSH DE
    LD B,0
    LD C,E
    NextQueue:
    RR C
    CALL C,PlayQueue
    INC B
    LD A,B
    CP 8
    JR NZ,NextQueue
    POP AF
    RRCA
    PUSH AF
    CALL C,PlayChords
    POP AF
    RRCA
    PUSH AF
    CALL C,PlayBass
    POP AF
    RRCA
    CALL C,PlayDrums
    RST ReturnOk
.endproc

;; Plays the notes that wait in a queue.
;; In: B = the queue
.proc PlayQueue
    LD A,B
    LD [PlayedQueue],A
    NextEvent:
    PUSH BC
    CALL LockChannels
    PUSH AF
    CALL TakeEvent
    LD B,A
    POP AF
    CALL UnlockChannels
    LD A,B
    CP EVENT_STOP_ALL
    JR Z,StopAll
    AND A
    JR Z,PlayEvent
    POP BC
    RET

    ; Record and play an event.
    PlayEvent:
    PUSH DE
    CALL RecordPlayed
    POP DE
    CALL PlayOnInstruments
    POP BC
    JR NextEvent

    ; Stop all notes of those of the first 8 instruments that play this queue.
    StopAll:
    CALL StopRecorded
    LD BC,$0800
    LD HL,[InstrumentsPointer]
    NextInstrument:
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD A,E
    OR D
    JR Z,Skip
    PUSH DE
    POP IY
    LD A,[PlayedQueue]
    OR $80
    CP [IY+Idb::QUEUE]
    JR NZ,Skip
    PUSH BC
    PUSH HL
    LD B,C
    CALL LockChannels
    PUSH AF
    CALL StopInstrument
    POP AF
    CALL UnlockChannels
    POP HL
    POP BC
    Skip:
    INC C
    DJNZ NextInstrument
    POP BC
    JR NextEvent
.endproc

;; Plays an event on those of the first 8 instruments that play a queue.
;; In: DE = the event; <PlayedQueue>
.proc PlayOnInstruments
    XOR A
    LD HL,[InstrumentsPointer]
    NextInstrument:
    PUSH AF
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC HL
    LD A,C
    OR B
    JR Z,Skip
    PUSH BC
    POP IY
    LD A,[PlayedQueue]
    OR $80
    CP [IY+Idb::QUEUE]
    JR NZ,Skip
    LD A,D
    AND $7F
    LD [PlayedKey],A
    LD A,E
    LD [PlayedVelocity],A
    PUSH DE
    PUSH HL
    BIT 7,D
    PUSH AF
    CALL NZ,PressKey
    POP AF
    CALL Z,ReleaseKey
    POP HL
    POP DE
    Skip:
    POP AF
    INC A
    CP 8
    JR NZ,NextInstrument
    RET
.endproc

;; Plays a note.
;; In: IY = the <Idb>; <PlayedKey>, <PlayedVelocity>
.proc PressKey
    CALL CheckRange
    RET C
    CALL SendKeyDown
    LD A,[IY+Idb::CHANNELS]
    AND A
    RET Z                               ; its notes may only go to MIDI
    BIT 1,[IY+Idb::GLIDE]
    JR Z,ManyChannels

    ; With one channel, the key that it had waits until this one comes up.
    CALL FindKey
    CALL C,SilenceChannel
    CALL ForgetKey
    CALL FindFreeChannel
    JR NC,StopOld
    CALL HoldKey
    BIT 1,[IY+Idb::MODE]
    JR NZ,FindPitch
    StopOld:
    CALL SilenceChannel
    FindPitch:
    RES 0,[IY+Idb::GLIDE]
    BIT 2,[IY+Idb::MODE]                ; full portamento
    JR NZ,WithPortamento
    BIT 7,[IY+Idb::KEY]                 ; or another key is held
    JR Z,WithoutPortamento
    WithPortamento:
    CALL SetNotePitch
    JR Start
    ManyChannels:
    CALL FindKey
    CALL C,SilenceChannel
    CALL FindFreeChannel
    CALL SilenceChannel
    WithoutPortamento:
    LD A,[PlayedKey]
    CALL KeyToSemitone
    LD H,A
    LD L,0
    LD D,[IY+Idb::VOICE_TRANSPOSITION]
    LD E,L
    CALL AddPitch
    LD [PlayedPitch],HL
    Start:
    JP StartChannel
.endproc

;; Ends a note.
;; In: IY = the <Idb>; <PlayedKey>
.proc ReleaseKey
    CALL SendKeyUp
    LD A,[IY+Idb::CHANNELS]
    AND A
    RET Z
    CALL ForgetKey
    CALL FindKey
    RET NC
    BIT 1,[IY+Idb::GLIDE]
    JR Z,StopChannel

    ; With one channel, a key that is still held sounds again.
    BIT 7,[IY+Idb::KEY]
    JR Z,StopChannel
    LD A,[IY+Idb::KEY]
    AND $7F
    LD [PlayedKey],A
    LD A,[IY+Idb::KEY_VELOCITY]
    LD [PlayedVelocity],A
    LD A,[IY+Idb::OLDER_KEY]
    LD [IY+Idb::KEY],A
    LD A,[IY+Idb::OLDER_VELOCITY]
    LD [IY+Idb::KEY_VELOCITY],A
    LD [IY+Idb::OLDER_KEY],0
    BIT 1,[IY+Idb::MODE]                ; one trigger for tied keys
    CALL Z,SilenceChannel
    CALL SetNotePitch
    JR PressKey::Start
.endproc

;; Stops a channel's note, with the instrument's release.
;; In: IX = the <Channel>
.proc StopChannel
    CALL LockChannels
    PUSH AF
    CALL StopNote
    POP AF
    JP UnlockChannels
.endproc

;; Finds the channel for an instrument's next note: the next that is silent, or if all sound, the next one.
;; In: IY = the <Idb>
;; Out: IX = the <Channel>; carry = set if it sounds
.proc FindFreeChannel
    LD C,[IY+Idb::CHANNELS]
    LD B,8
    NextChannel:
    RLC [IY+Idb::CHANNEL_TURN]
    LD A,[IY+Idb::CHANNEL_TURN]
    AND C
    JR Z,Busy
    CALL ChannelOfBit
    BIT 6,[IX+Channel::KEY_DOWN]
    JR Z,Free
    Busy:
    DJNZ NextChannel
    TakeNext:
    RLC [IY+Idb::CHANNEL_TURN]
    LD A,[IY+Idb::CHANNEL_TURN]
    AND C
    JR Z,TakeNext
    CALL ChannelOfBit
    SCF
    RET
    Free:
    OR A
    RET
.endproc

;; Finds a channel by its bit.
;; In: A = the bit
;; Out: IX = the <Channel>
;; Keeps: BC
.proc ChannelOfBit
    LD HL,SparePointer
    NextChannel:
    INC HL
    INC HL
    RRCA
    JR NC,NextChannel
    LD E,[HL]
    INC HL
    LD D,[HL]
    PUSH DE
    POP IX
    RET
.endproc

;; Notes the key that a channel sounds as one still held, and the one held before as the older.
;; In: IX = the <Channel>; IY = the <Idb>
.proc HoldKey
    LD A,[IY+Idb::KEY]
    LD [IY+Idb::OLDER_KEY],A
    LD A,[IY+Idb::KEY_VELOCITY]
    LD [IY+Idb::OLDER_VELOCITY],A
    LD A,[IX+Channel::KEY]
    OR $80
    LD [IY+Idb::KEY],A
    LD A,[IX+Channel::VELOCITY]
    LD [IY+Idb::KEY_VELOCITY],A
    RET
.endproc

;; Checks that an instrument plays a key.
;; In: PlayedKey = the key, IY = the <Idb>
;; Out: carry = set if not
;; Keeps: C, DE, HL
.proc CheckRange
    LD A,[PlayedKey]
    CP [IY+Idb::LOWEST_KEY]
    RET C
    LD B,A
    LD A,[IY+Idb::HIGHEST_KEY]
    CP B
    RET
.endproc

;; Finds the channel that sounds a key.
;; In: PlayedKey = the key, IY = the <Idb>
;; Out: carry = set if there is one, IX = the <Channel>
.proc FindKey
    LD A,[PlayedKey]
    LD B,8
    LD C,[IY+Idb::CHANNELS]
    LD HL,ChannelPointers
    NextChannel:
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    RRC C
    JR NC,NotThis
    PUSH DE
    POP IX
    BIT 6,[IX+Channel::KEY_DOWN]
    JR Z,NotThis
    CP [IX+Channel::KEY]
    JR Z,Found
    NotThis:
    DJNZ NextChannel
    OR A
    RET
    Found:
    SCF
    RET
.endproc

;; Takes a key out of those held.
;; In: PlayedKey = the key, IY = the <Idb>
;; Keeps: BC, DE, HL
.proc ForgetKey
    LD A,[PlayedKey]
    OR $80
    CP [IY+Idb::OLDER_KEY]
    JR NZ,NotOlder
    LD [IY+Idb::OLDER_KEY],0
    NotOlder:
    CP [IY+Idb::KEY]
    RET NZ
    LD A,[IY+Idb::OLDER_KEY]
    LD [IY+Idb::KEY],A
    LD A,[IY+Idb::OLDER_VELOCITY]
    LD [IY+Idb::KEY_VELOCITY],A
    LD [IY+Idb::OLDER_KEY],0
    RET
.endproc

;; Sends a key that comes up to the instrument's MIDI channel, as a note with velocity 0.
;; In: PlayedKey = the key, IY = the <Idb>
.proc SendKeyUp
    LD C,MIDI_NOTE_ON
    LD E,0
    JR SendKeyDown::Send
.endproc

;; Sends a key that goes down to the instrument's MIDI channel.
;; In: PlayedKey = the key, PlayedVelocity = its velocity, IY = the <Idb>
.proc SendKeyDown
    LD C,MIDI_NOTE_ON
    LD A,[PlayedVelocity]
    RRCA
    AND $7F
    JR NZ,GotVelocity
    LD A,1
    GotVelocity:
    LD E,A
    Send:
    LD A,[PlayedKey]
    AND $7F
    CALL KeyToSemitone
    LD D,A
    CALL LockChannels
    PUSH AF
    CALL SendInstrumentMidi
    POP AF
    JP UnlockChannels
.endproc

;; Stops a channel's note at once.
;; In: IX = the <Channel>; IY = the <Idb>
.proc SilenceChannel
    CALL LockChannels
    PUSH AF
    LD D,$0F                            ; the fastest release
    CALL LoadChannelRelease
    CALL StopNote
    JR StartChannel::Unlock
.endproc

;; Starts a note with the instrument's own release rates.
;; In: IX = the <Channel>; IY = the <Idb>; <PlayedKey>, <PlayedVelocity>, <PlayedPitch>
.proc StartChannel
    CALL LockChannels
    PUSH AF
    LD D,0
    CALL LoadChannelRelease
    CALL StartNote
    Unlock:
    POP AF
    JP UnlockChannels
.endproc

;; Loads a channel's four release rates.
;; In: IX = the <Channel>; IY = the <Idb>; D = bits to set in each
;; Keeps: DE, HL, IY
.proc LoadChannelRelease
    LD A,[IX+Channel::NUMBER]
    AND 7
    ADD A,Sound::RELEASE
    LD C,A
    LD B,4
    PUSH IY
    NextOperator:
    LD A,[IY+Idb::RELEASE]
    OR D
    CALL WriteKey::Register
    LD A,C
    ADD A,8
    LD C,A
    INC IY
    DJNZ NextOperator
    POP IY
    RET
.endproc

;; Sends a message to the instrument's MIDI channel, if it has one.
;; In: C = the status byte; D, E = the other two; IY = the <Idb>
;; Keeps: IX
.proc SendInstrumentMidi
    LD A,[IY+Idb::MIDI_CHANNEL]
    BIT 7,A
    RET Z
    PUSH IX
    LD IX,[WorkPointer]
    AND $0F
    OR C
    LD [IX+Work::MIDI_MESSAGE],A
    LD [IX+Work::MIDI_MESSAGE+1],D
    LD [IX+Work::MIDI_MESSAGE+2],E
    LD DE,Work::MIDI_MESSAGE
    PUSH IX
    POP HL
    ADD HL,DE
    EX DE,HL
    LD BC,3
    CALL SendMidi
    POP IX
    RET
.endproc

;; Stops all notes of an instrument, on its MIDI channel too: S-call $0B.
;; In: B = the instrument
;; Out: A = 0, carry = clear
.proc StopInstrument
    CALL FindInstrument::InB
    JR C,Done
    LD BC,$0800
    LD A,[IY+Idb::CHANNELS]
    NextChannel:
    RRCA
    CALL C,StopChannelNumber
    INC C
    DJNZ NextChannel
    BIT 7,[IY+Idb::MIDI_CHANNEL]
    JR Z,ForgetKeys

    ; End the sustain, then all notes.
    LD C,MIDI_CONTROL
    LD DE,MIDI_SUSTAIN<<8
    CALL SendInstrumentMidi
    LD C,MIDI_CONTROL
    LD DE,MIDI_ALL_OFF<<8
    CALL SendInstrumentMidi
    ForgetKeys:
    XOR A
    LD [IY+Idb::KEY],A
    LD [IY+Idb::OLDER_KEY],A
    CALL SetNotePitch::StopGlide
    Done:
    RST ReturnOk
.endproc

;; Stops a channel's note.
;; In: C = the channel
;; Keeps: A, BC
.proc StopChannelNumber
    PUSH AF
    PUSH BC
    LD A,C
    CALL FindChannel
    CALL StopChannel
    POP BC
    POP AF
    RET
.endproc
