; retrocore: style=strict

;; Playing the accompaniment: chords on channels 3 and 4, the bass on channel 5, and percussion on 6 and 7.
;;
;; A chord takes two channels of two sounds each. The operators' multiples of the pitch make the intervals: 4, 5 and 6
;; times a pitch are a major chord. The second channel is 3 semitones higher, where 5 and 6 times give the fifth and
;; the seventh, and 4 times the minor third.

;; Takes an event of a queue, with interrupts held off.
;; In: B = the queue
;; Out: A = 0 and DE = the event, A = 1 for none, or <EVENT_STOP_ALL>
.proc TakeAccompanimentEvent
    CALL LockChannels
    PUSH AF
    CALL TakeEvent
    LD B,A
    POP AF
    CALL UnlockChannels
    LD A,B
    RET
.endproc

;; Plays the chords that wait in their queue.
.proc PlayChords
    LD B,CHORD_QUEUE
    CALL TakeAccompanimentEvent
    CP 1
    RET Z
    LD B,A
    LD A,D
    LD [PlayedChord],A
    LD A,CHORD_INSTRUMENT
    CALL FindInstrument
    JR C,PlayChords
    LD A,Work::PARTS
    LD HL,[WorkPointer]
    RST AddToPointer
    LD A,[HL]
    BIT 0,A
    JR Z,PlayChords
    LD A,B
    AND A
    JR NZ,StopAll
    CALL LockChannels
    PUSH AF
    CALL PlayChord
    JR Unlock
    StopAll:
    CALL LockChannels
    PUSH AF
    CALL StopChord
    Unlock:
    POP AF
    CALL UnlockChannels
    JR PlayChords
.endproc

;; Plays a chord, or stops it.
;; In: PlayedChord = the chord, IY = the chords' <Idb>
.proc PlayChord
    LD A,[PlayedChord]
    RLCA
    JP NC,StopChord

    ; Let the last one end at once if it was stopped. One that still sounds goes on with the new pitch.
    LD D,$0F
    CALL LoadChordRelease
    PUSH IX
    LD IX,[ChannelPointers+6]
    LD A,CHANNEL_CHORD
    LD [IX+Channel::KEY_DOWN],A
    LD IX,[ChannelPointers+8]
    LD [IX+Channel::KEY_DOWN],A
    POP IX

    ; The first channel has the chord's note, an octave up from the lowest keys, and the second is 3 semitones up.
    LD A,[PlayedChord]
    AND $0F
    CP 5                                ; F and higher stay
    JR NC,GotOctave
    LD H,$10
    CALL AddSemitones
    GotOctave:
    CALL KeyToSemitone
    LD H,$0C
    CALL AddSemitones
    LD H,[IY+Idb::VOICE_TRANSPOSITION]
    CALL AddSemitones
    LD H,A
    LD L,0
    PUSH IX
    LD IX,[ChannelPointers+6]
    LD [IX+Channel::PITCH],L
    LD [IX+Channel::PITCH+1],H
    POP IX
    LD A,H
    LD H,3
    CALL AddSemitones
    LD H,A
    PUSH IX
    LD IX,[ChannelPointers+8]
    LD [IX+Channel::PITCH],L
    LD [IX+Channel::PITCH+1],H
    POP IX

    ; Choose the multiples: D and E for the first channel, H and L for the second.
    LD A,[PlayedChord]
    LD DE,$4455
    LD HL,$5566
    BIT 4,A
    JR Z,LoadMultiples
    LD DE,$4466
    LD HL,$4466
    LoadMultiples:
    LD C,Sound::DETUNE+3
    LD A,[IY+Idb::VOICE+Voice::OPERATOR_1+Operator::DETUNE]
    AND $F0
    OR D
    CALL WriteSound
    LD C,Sound::DETUNE+3+16
    CALL WriteKey::Register
    LD C,Sound::DETUNE+3+8
    LD A,[IY+Idb::VOICE+Voice::OPERATOR_3+Operator::DETUNE]
    AND $F0
    OR E
    CALL WriteSound
    LD C,Sound::DETUNE+3+24
    CALL WriteKey::Register
    LD C,Sound::DETUNE+4
    LD A,[IY+Idb::VOICE+Voice::OPERATOR_1+Operator::DETUNE]
    AND $F0
    OR H
    CALL WriteSound
    LD C,Sound::DETUNE+4+16
    CALL WriteKey::Register
    LD C,Sound::DETUNE+4+8
    LD A,[IY+Idb::VOICE+Voice::OPERATOR_3+Operator::DETUNE]
    AND $F0
    OR L
    CALL WriteSound
    LD C,Sound::DETUNE+4+24
    CALL WriteKey::Register

    ; Start the first channel, then the second, whose operators 3 and 4 have the seventh: silent without one.
    LD IX,[ChannelPointers+6]
    LD A,SOUND_ALL_ON|3
    CALL LoadAndStart
    LD IX,[ChannelPointers+8]
    LD A,[IY+Idb::LEVELS+2]
    ADD A,8
    LD D,A
    JP P,GotThird
    LD D,$7F
    GotThird:
    LD A,[IY+Idb::LEVELS+3]
    ADD A,$10
    LD E,A
    JP P,GotFourth
    LD E,$7F
    GotFourth:
    LD A,[PlayedChord]
    BIT 5,A
    JR NZ,StartSecond
    LD DE,$7F7F
    StartSecond:
    LD [IX+Channel::LEVELS+2],D
    LD [IX+Channel::LEVELS+3],E
    LD A,SOUND_ALL_ON|4
    CALL LoadAndStart
    LD D,0
    CALL LoadChordRelease
    RET
.endproc

;; Stops the chord's two channels.
;; Out: A = 0, carry = clear
.proc StopChord
    LD IX,[ChannelPointers+6]
    CALL StopNote
    LD IX,[ChannelPointers+8]
    JP StopNote
.endproc

;; Loads the release rates of the chord's channels.
;; In: IY = the chords' <Idb>; D = bits to set in each
.proc LoadChordRelease
    PUSH DE
    LD IX,[ChannelPointers+6]
    CALL LoadChannelRelease
    POP DE
    LD IX,[ChannelPointers+8]
    JP LoadChannelRelease
.endproc

;; Loads a channel's pitch and levels and turns its operators on.
;; In: IX = the <Channel>; A = the channel and its operators, for <WriteKey>
.proc LoadAndStart
    PUSH AF
    CALL LoadPitch
    CALL LoadChannelLevels
    POP AF
    JP WriteKey
.endproc

;; Adds to a pitch in semitones, to stay within 0 to 127.
;;
;; After an addition the code checks the sign of H again where that of the sum was meant, so a sum over 127 stays.
;; In: A = the pitch; H = what to add, positive or negative
;; Out: A = the sum
;; Keeps: BC, DE, HL
.proc AddSemitones
    BIT 7,H
    JR NZ,Subtract
    ADD A,H
    JR C,DownOctave
    BIT 7,H
    RET Z
    DownOctave:
    SUB $0C
    JP M,DownOctave
    RET
    Subtract:
    ADD A,H
    RET C
    UpOctave:
    ADD A,$0C
    JP M,UpOctave
    RET
.endproc

;; Plays the bass notes that wait in their queue.
.proc PlayBass
    LD B,BASS_QUEUE
    CALL TakeAccompanimentEvent
    CP 1
    RET Z
    LD B,A
    PUSH DE
    LD IX,[ChannelPointers+10]
    LD A,BASS_INSTRUMENT
    CALL FindInstrument
    JR C,NoInstrument
    LD A,Work::PARTS
    LD HL,[WorkPointer]
    RST AddToPointer
    LD A,[HL]
    BIT 1,A
    JR Z,NoInstrument
    LD A,B
    POP DE
    AND A
    JR Z,PlayEvent
    CALL StopBass                       ; also for a stop of all notes
    JR PlayBass
    PlayEvent:
    CALL PlayBassNote
    JR PlayBass
    NoInstrument:
    POP DE
    JR PlayBass
.endproc

;; Plays a bass note, or stops it.
;; In: D = the chord's note, with bit 7 set for one that starts; E = the semitones above it; IX = the bass's <Channel>;
;;   IY = its <Idb>
.proc PlayBassNote
    LD A,D
    RL D
    JR NC,StopBass
    PUSH AF
    LD D,$0F
    CALL LoadBassRelease
    POP AF
    AND $0F
    CP 5
    JR NC,GotOctave
    LD H,$10
    CALL AddSemitones
    GotOctave:
    CALL KeyToSemitone
    LD H,E
    CALL AddSemitones
    LD H,$18
    CALL AddSemitones
    LD H,[IY+Idb::VOICE_TRANSPOSITION]
    CALL AddSemitones
    LD H,A
    LD L,0
    PUSH IX
    LD IX,[ChannelPointers+10]
    LD [IX+Channel::PITCH],L
    LD [IX+Channel::PITCH+1],H
    LD [IX+Channel::KEY_DOWN],CHANNEL_CHORD
    POP IX
    LD A,[IY+Idb::VOICE+Voice::OPERATORS]
    OR 5                                ; the channel
    CALL StartBass
    LD D,0
    JP LoadBassRelease
.endproc

;; Stops the bass.
;; In: IX = its <Channel>
.proc StopBass
    LD A,RealtimeCall::STOP_NOTE
    RST CallRealtime
    RET
.endproc

;; Loads the bass's release rates.
;; In: D = bits to set in each; IX = its <Channel>; IY = its <Idb>
.proc LoadBassRelease
    CALL LockChannels
    PUSH AF
    CALL LoadChannelRelease
    POP AF
    JP UnlockChannels
.endproc

;; Loads the bass's pitch and levels and turns its operators on.
;; In: A = the channel and its operators, for <WriteKey>; IX = the <Channel>
.proc StartBass
    LD H,A
    CALL LockChannels
    PUSH AF
    PUSH HL
    CALL LoadPitch
    CALL LoadChannelLevels
    POP AF
    CALL WriteKey
    POP AF
    JP UnlockChannels
.endproc

;; Plays the percussion that waits in its queue.
.proc PlayDrums
    LD B,DRUM_QUEUE
    CALL TakeAccompanimentEvent
    CP 1
    RET Z
    LD C,D
    AND A
    JR Z,Play
    LD C,0
    Play:
    LD A,Work::PARTS
    LD HL,[WorkPointer]
    RST AddToPointer
    LD A,[HL]
    BIT 2,A
    JR Z,PlayDrums
    LD A,DRUM_INSTRUMENT
    CALL FindInstrument
    JR C,PlayDrums
    LD A,DRUM_INSTRUMENT+1
    CALL FindInstrument
    JR C,PlayDrums
    CALL LockChannels
    PUSH AF
    CALL HitDrums
    POP AF
    CALL UnlockChannels
    JR PlayDrums
.endproc

;; Plays a step's percussion. Each channel's operators are in two pairs that sound apart.
;;
;; On channel 6 bit 2 of the event has the first pair hit and let go at once, and bit 7 has it sound on; bit 6 has the
;; second pair. On channel 7 bit 5 has the first pair, and bits 3 and 4 the second.
;; In: C = the event
.proc HitDrums
    LD IX,[ChannelPointers+12]
    LD A,DRUM_INSTRUMENT
    CALL LoadDrumRelease
    LD D,0
    LD A,6
    BIT 2,C
    JR NZ,FirstPair
    BIT 7,C
    JR Z,SecondPair
    LD D,SOUND_FIRST_PAIR
    FirstPair:
    OR SOUND_FIRST_PAIR
    SecondPair:
    BIT 6,C
    JR Z,Start
    OR SOUND_SECOND_PAIR
    SET 5,D
    SET 6,D
    Start:
    PUSH DE
    PUSH BC
    CALL WriteKey
    POP BC
    LD IX,[ChannelPointers+14]
    LD A,DRUM_INSTRUMENT+1
    CALL LoadDrumRelease
    LD A,7
    BIT 5,C
    JR Z,SecondPairOf7
    OR SOUND_FIRST_PAIR
    SecondPairOf7:
    BIT 3,C
    JR NZ,AddSecond
    BIT 4,C
    JR Z,Start7
    AddSecond:
    OR SOUND_SECOND_PAIR
    Start7:
    CALL WriteKey

    ; Let go what doesn't sound on.
    POP AF
    OR 6
    JP WriteKey
.endproc

;; Loads the release rates of a channel of the percussion.
;; In: A = the instrument; IX = the <Channel>
;; Keeps: BC
.proc LoadDrumRelease
    CALL FindInstrument
    PUSH BC
    LD D,0
    CALL LoadChannelRelease
    POP BC
    RET
.endproc
