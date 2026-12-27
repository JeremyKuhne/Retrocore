; retrocore: style=strict

;; The recorder of the monitor, and the clock that it and the rhythm share.
;;
;; The clock is the computer's, from the sound chip's clock B, or MIDI's. A start waits for the next clock. The recorder
;; has two tracks of <TrackEvent> events and MIDI messages: the first has the notes, and the second the chords, only on
;; the solo screen and with chords from the keyboard.

;; Starts the clock from the beginning, for <MIDI_START>.
.proc StartByMidi
    CALL CheckMidiClock
    LD A,[HL]
    AND CLOCK_RUNS|CLOCK_STARTS
    RET NZ
    CALL RestartTracks
    CALL RestartRhythm
    JR StartClock::Start
.endproc

;; Starts the clock. With MIDI's clock it starts only when MIDI does.
.proc StartClock
    LD HL,RecorderClock
    LD C,MIDI_START
    CALL SendToMidi
    StartOwn:
    CALL SkipForMidiClock
    Start:
    LD HL,RecorderClock
    SET CLOCK_STARTS_BIT,[HL]
    RET
.endproc

;; Starts the clock from where it stopped, for <MIDI_CONTINUE>.
.proc ContinueByMidi
    CALL CheckMidiClock
    LD A,[HL]
    AND CLOCK_RUNS|CLOCK_STARTS
    RET NZ
    SET CLOCK_STARTS_BIT,[HL]
    RET
.endproc

;; Stops the clock, for <MIDI_STOP>.
.proc StopByMidi
    CALL CheckMidiClock
    LD A,[HL]
    AND CLOCK_RUNS|CLOCK_STARTS
    RET Z
    CALL RestartTracks::StopNotes
    CALL StopRhythmNotes
    JR SendStop::Stop
.endproc

;; Stops the clock, and sends MIDI a stop and one more clock.
.proc SendStop
    LD HL,RecorderClock
    LD C,MIDI_STOP
    CALL SendToMidi
    LD C,MIDI_CLOCK
    CALL SendToMidi
    ;; Stops the clock only.
    Stop:
    LD HL,RecorderClock
    RES CLOCK_RUNS_BIT,[HL]
    RES CLOCK_STARTS_BIT,[HL]
    RET
.endproc

;; Counts a clock of the computer: the routine for clock B's interrupts.
.proc ClockByComputer
    CALL CheckComputerClock
    JR Count
    ;; Counts a clock of MIDI, for <MIDI_CLOCK>.
    ClockByMidi:
    CALL CheckMidiClock
    Count:
    BIT CLOCK_STARTS_BIT,[HL]
    JR Z,CheckRuns
    RES CLOCK_STARTS_BIT,[HL]
    SET CLOCK_RUNS_BIT,[HL]
    CheckRuns:
    BIT CLOCK_RUNS_BIT,[HL]
    RET Z
    CALL ClockRecorder
    JP ClockRhythmIfOn
.endproc

;; Checks that the clock is the computer's and isn't held. If not, it returns to its caller's caller.
;; Out: HL = <RecorderClock>'s address
;; Keeps: BC, DE
.proc CheckComputerClock
    LD HL,RecorderClock
    BIT CLOCK_HELD_BIT,[HL]
    JR NZ,Skip
    BIT CLOCK_FROM_MIDI_BIT,[HL]
    RET Z
    Skip:
    POP AF                              ; drops the return address
    RET
.endproc

;; Checks that the clock is MIDI's and isn't held. If not, it returns to its caller's caller.
;; Out: HL = <RecorderClock>'s address
;; Keeps: BC, DE
.proc CheckMidiClock
    LD HL,RecorderClock
    BIT CLOCK_HELD_BIT,[HL]
    JR NZ,Skip
    BIT CLOCK_FROM_MIDI_BIT,[HL]
    RET NZ
    Skip:
    POP AF                              ; drops the return address
    RET
.endproc

;; Returns to its caller's caller if the clock is MIDI's.
;; Keeps: BC, DE
.proc SkipForMidiClock
    LD HL,RecorderClock
    BIT CLOCK_FROM_MIDI_BIT,[HL]
    RET Z
    POP AF                              ; drops the return address
    RET
.endproc

;; Sends MIDI a byte about the clock if it is the computer's.
;; In: C = the byte; HL = <RecorderClock>'s address
;; Keeps: HL
.proc SendToMidi
    BIT CLOCK_FROM_MIDI_BIT,[HL]
    RET NZ
    PUSH HL
    LD A,FifoCall::SEND_BYTE
    CALL FifoEntry
    POP HL
    RET
.endproc

;; Gets the recorder ready to record, for DEL. INS starts it.
.proc RecordKey
    CALL CheckRecorder
    RET NZ
    CALL HoldClock
    LD HL,RecorderState
    SET RECORDER_RECORDS_BIT,[HL]
    LD A,[Modes]
    AND <~(MODE_STOPPED|MODE_RECORD|MODE_PLAY)
    OR MODE_STOPPED|MODE_RECORD
    ;; Lets the clock count again, and sets the modes.
    ;; In: A = the new <Modes>
    SetModesOfRecorder:
    CALL ReleaseClock
    JP SetModes
.endproc

;; Plays or records, for INS.
.proc PlayKey
    CALL CheckRecorder
    RET NZ
    CALL HoldClock
    CALL SendStop::Stop
    CALL StartTracks
    LD HL,RecorderState
    SET RECORDER_ON_BIT,[HL]
    CALL StartClock
    LD A,[RhythmState]
    AND RHYTHM_ENABLED
    CALL NZ,EnableWithRecorder
    LD A,[Modes]
    AND <~(MODE_STOPPED|MODE_PLAY)
    OR MODE_PLAY
    JR RecordKey::SetModesOfRecorder
.endproc

;; Stops the recorder, for STOP and wherever the monitor needs it to stand.
.proc StopRecorder
    CALL CheckRecorder
    JR Z,Stopped
    CALL HoldClock
    CALL SendStop
    LD HL,RecorderState
    RES RECORDER_ON_BIT,[HL]
    CALL EndTracks
    CALL DisableRhythm
    Stopped:
    LD HL,RecorderState
    RES RECORDER_RECORDS_BIT,[HL]
    LD A,[Modes]
    AND <~(MODE_STOPPED|MODE_RECORD|MODE_PLAY)
    OR MODE_STOPPED
    JR RecordKey::SetModesOfRecorder
.endproc

;; Counts a clock for the recorder, if it is on and hasn't come to an end.
.proc ClockRecorder
    CALL CheckRecorder
    RET Z
    LD A,[Requests]
    RRCA                                ; bit 0 is <STOP_REQUEST_BIT>
    JP NC,ClockTracks
    RET
.endproc

;; Starts the tracks again from the beginning, if the recorder is on.
.proc RestartTracks
    CALL CheckRecorder
    RET Z
    LD A,[Requests]
    RRCA
    RET C
    LD HL,RecorderState
    RES RECORDER_ON_BIT,[HL]
    CALL EndTracks
    CALL StartTracks
    LD HL,RecorderState
    SET RECORDER_ON_BIT,[HL]
    StopNotes:
    JP EndNotes
.endproc

;; Checks if the recorder plays or records.
;; Out: zero = clear if it does
;; Keeps: BC, DE, HL
.proc CheckRecorder
    LD A,[RecorderState]
    AND RECORDER_ON
    RET
.endproc

;; Holds the clock while something changes. No clocks are sent to MIDI.
;; Keeps: AF, BC, DE
.proc HoldClock
    PUSH AF
    DI
    LD HL,RecorderClock
    SET CLOCK_HELD_BIT,[HL]
    XOR A
    JR ReleaseClock::SetMidiClock
.endproc

;; Lets the clock count again. If it is the computer's, it is sent to MIDI.
;; Keeps: AF, BC, DE
.proc ReleaseClock
    PUSH AF
    DI
    LD HL,RecorderClock
    RES CLOCK_HELD_BIT,[HL]
    XOR A
    BIT CLOCK_FROM_MIDI_BIT,[HL]
    JR NZ,SetMidiClock
    LD A,2                              ; clock B's interrupts
    SetMidiClock:
    PUSH IY
    LD IY,[MidbPointer]
    LD [IY+Midb::MIDI_CLOCK],A
    POP IY
    EI
    POP AF
    RET
.endproc

;; Sets the tracks to their beginnings, to play or to record.
.proc StartTracks
    LD HL,RecorderState
    RES RECORDER_SECOND_TRACK_BIT,[HL]
    LD A,[RecorderState]
    RLCA
    JR C,StartNewTracks
    LD HL,[FirstTrack]
    LD A,L
    OR H
    JR Z,Bad
    LD A,[HL]
    INC HL
    CP TrackEvent::START
    JR NZ,Bad
    INC HL
    LD [FirstTrack+Track::POSITION],HL
    LD HL,CLOCK_TIME
    LD [FirstTrack+Track::TIME],HL

    ; The second track is only for the solo screen.
    LD A,[Modes]
    RRCA
    RET NC
    LD HL,[SecondTrack]
    LD A,L
    OR H
    RET Z
    LD A,[HL]
    INC HL
    CP TrackEvent::START
    JR NZ,Bad
    LD [SecondTrack+Track::POSITION],HL
    LD HL,CLOCK_TIME
    LD [SecondTrack+Track::TIME],HL
    LD HL,RecorderState
    SET RECORDER_SECOND_TRACK_BIT,[HL]
    RET
    ;; There is no track to play.
    Bad:
    LD HL,0
    LD [FirstTrack+Track::TIME],HL
    LD HL,Requests
    SET STOP_REQUEST_BIT,[HL]
    RET
.endproc

;; Starts new tracks. The old ones are lost once something is recorded.
;; Keeps: IX
.proc StartNewTracks
    XOR A
    LD [RecorderFlags],A
    LD HL,[FirstTrack]
    LD [OldFirstTrack],HL
    LD HL,[SecondTrack]
    LD [OldSecondTrack],HL
    LD HL,0
    LD [SecondTrack],HL

    ; Leave room for the <TrackFile> before the tracks.
    PUSH IX
    LD IX,[RecordMemory]
    LD DE,.sizeof(TrackFile)
    ADD IX,DE
    LD HL,[RecordMemorySize]
    OR A
    SBC HL,DE
    PUSH HL

    ; The chords' track is only for the solo screen with chords from the keyboard. It comes first.
    LD A,[Modes]
    RRCA
    JR NC,FirstTrackOnly
    LD A,[Settings+Setting::CHORD_KEYS]
    AND A
    JR Z,FirstTrackOnly
    LD DE,CHORDS_SPACE
    PUSH IX
    POP HL
    ADD IX,DE
    EX [SP],HL
    OR A
    SBC HL,DE
    EX [SP],HL
    CALL StartSecondTrack
    LD HL,RecorderState
    SET RECORDER_SECOND_TRACK_BIT,[HL]
    FirstTrackOnly:
    PUSH IX
    POP HL
    POP DE
    CALL StartFirstTrack

    ; Keep what the tracks start with, for <EndTracks>. By now that is the new start.
    LD HL,[FirstTrack]
    LD E,[HL]
    INC HL
    LD D,[HL]
    LD [FirstTrackWord],DE
    LD HL,[SecondTrack]
    LD E,[HL]
    INC HL
    LD D,[HL]
    LD [SecondTrackWord],DE
    POP IX
    RET
.endproc

;; Starts the second track.
;; In: HL = its address; DE = the bytes for it
.proc StartSecondTrack
    LD [SecondTrack],HL
    LD [HL],TrackEvent::START
    INC HL
    LD [HL],0
    INC HL
    LD [SecondTrack+Track::POSITION],HL
    LD HL,-CLOCK_TIME&$FFFF
    LD [SecondTrack+Track::TIME],HL
    CALL FindTrackRoom
    LD [SecondTrack+Track::ROOM],HL
    RET
.endproc

;; Starts the first track.
;; In: HL = its address; DE = the bytes for it
.proc StartFirstTrack
    LD [FirstTrack],HL
    LD [HL],TrackEvent::START
    INC HL
    LD [HL],0
    INC HL
    LD [FirstTrack+Track::POSITION],HL
    LD HL,-CLOCK_TIME&$FFFF
    LD [FirstTrack+Track::TIME],HL
    CALL FindTrackRoom
    LD [FirstTrack+Track::ROOM],HL
    RET
.endproc

;; Finds the bytes of a track that can be used, with some left for its end.
;; In: DE = its bytes
;; Out: HL = the bytes; DE = lost
;; Keeps: A, BC
.proc FindTrackRoom
    EX DE,HL
    LD DE,-64&$FFFF
    ADD HL,DE
    RET
.endproc

;; Ends what the recorder did: ends the notes that sound, or the tracks that were recorded.
.proc EndTracks
    LD A,[RecorderState]
    RLCA
    JR C,Recorded
    JR EndNotes
    Recorded:
    LD A,[RecorderFlags]
    BIT RECORDER_WROTE_BIT,A
    JR NZ,WriteEnds

    ; Nothing was recorded, so go back to the old tracks. That works if each new track starts where an old one
    ; did: the word put back is the new start, so one that starts inside an old track has overwritten two of its bytes.
    LD HL,[SecondTrack]
    LD A,L
    OR H
    JR Z,FirstOld
    LD DE,[SecondTrackWord]
    LD [HL],E
    INC HL
    LD [HL],D
    FirstOld:
    LD HL,[FirstTrack]
    LD A,L
    OR H
    JR Z,GotStarts
    LD DE,[FirstTrackWord]
    LD [HL],E
    INC HL
    LD [HL],D
    GotStarts:
    LD HL,[OldSecondTrack]
    LD [SecondTrack],HL
    LD HL,[OldFirstTrack]
    LD [FirstTrack],HL
    RET
    WriteEnds:
    CALL PutHeader

    ; The first track ends with a stop of all notes.
    LD HL,[FirstTrack+Track::POSITION]
    LD C,TrackEvent::LONG_TIME
    LD DE,[FirstTrack+Track::TIME]
    CALL PutTrackEvent
    LD C,MIDI_CONTROL
    LD DE,MIDI_ALL_OFF<<8
    CALL PutTrackEvent
    LD C,TrackEvent::END
    CALL PutTrackEvent
    LD A,[RecorderState]
    RRCA
    RET NC

    ; The second ends with the end of the chord.
    LD HL,[SecondTrack+Track::POSITION]
    LD C,TrackEvent::LONG_TIME
    LD DE,[SecondTrack+Track::TIME]
    CALL PutTrackEvent
    LD C,MIDI_NOTE_ON
    LD DE,NO_CHORD_KEY<<8
    CALL PutTrackEvent
    LD C,TrackEvent::END
    CALL PutTrackEvent
    RET
.endproc

;; Ends the notes and the chord of the tracks that play, or puts their ends in those that record.
.proc EndNotes
    LD A,[RecorderState]
    RLCA
    JR C,Record
    LD A,EventSource::TRACK
    CALL StopSource
    LD A,ChordSource::KEYBOARD
    JP EndChord
    Record:
    LD C,MIDI_CONTROL
    LD DE,MIDI_ALL_OFF<<8
    CALL RecordMessage
    LD C,MIDI_NOTE_ON
    LD DE,NO_CHORD_KEY<<8
    JP RecordChord
.endproc

;; Counts a clock for the tracks: plays the events that are due, or adds to the time until the next recorded.
.proc ClockTracks
    LD A,[RecorderState]
    RLCA
    JP C,ClockNewTracks
    LD A,EventSource::TRACK
    LD [TrackSource],A
    LD HL,SendEvent
    LD [TrackPlayer],HL
    LD HL,[FirstTrack+Track::TIME]
    LD DE,[FirstTrack+Track::POSITION]
    CALL ClockTrack
    LD [FirstTrack+Track::TIME],HL
    LD [FirstTrack+Track::POSITION],DE
    LD A,[RecorderState]
    RRCA
    RET NC
    LD A,ChordSource::TRACK
    LD [TrackSource],A
    LD HL,SendChord
    LD [TrackPlayer],HL
    LD HL,[SecondTrack+Track::TIME]
    LD DE,[SecondTrack+Track::POSITION]
    CALL ClockTrack
    LD [SecondTrack+Track::TIME],HL
    LD [SecondTrack+Track::POSITION],DE
    RET
.endproc

;; Counts a clock for a track that plays.
;; In: HL = the time until its next event; DE = that event's address
;; Out: HL, DE = the same after the clock
.proc ClockTrack
    LD B,CLOCK_TIME
    NextTime:
    DEC HL
    LD A,L
    OR H
    JR NZ,NotYet
    EX DE,HL
    PUSH BC
    CALL PlayTrackEvents
    POP BC
    EX DE,HL
    NotYet:
    DJNZ NextTime
    RET
.endproc

;; Plays a track's events up to the next time.
;; In: HL = the address of the next event
;; Out: HL = the address after the time; DE = the time
.proc PlayTrackEvents
    LD C,[HL]
    INC HL

    ; Skip bytes that belong to no event.
    BIT 7,C
    JR Z,PlayTrackEvents
    LD A,C
    CP TrackEvent::END
    JR Z,End
    CP TrackEvent::SHORT_TIME
    JR Z,ShortTime
    CP TrackEvent::LONG_TIME
    JR Z,LongTime
    CP MIDI_CONTROL+1
    JR NC,PlayTrackEvents

    ; Read a MIDI message.
    LD D,[HL]
    INC HL
    BIT 7,D
    JR NZ,End
    LD E,[HL]
    INC HL
    BIT 7,E
    JR NZ,End
    LD A,C
    CP MIDI_NOTE_ON
    JR Z,Play
    CP MIDI_NOTE_OFF
    JR Z,NoteOff
    CP MIDI_CONTROL
    JR NZ,PlayTrackEvents
    LD A,D
    LD D,MIDI_ALL_OFF
    CP MIDI_ALL_OFF
    JR Z,Play
    CP MIDI_POLY_ON
    JR NZ,PlayTrackEvents
    JR Play
    NoteOff:
    LD E,0
    Play:
    PUSH HL
    LD A,[TrackSource]
    LD HL,[TrackPlayer]
    CALL JumpToRoutine
    POP HL
    JR PlayTrackEvents
    ShortTime:
    LD E,[HL]
    INC HL
    BIT 7,E
    JR NZ,End
    LD D,0
    RET
    LongTime:
    LD E,[HL]
    INC HL
    BIT 7,E
    JR NZ,End
    LD D,[HL]
    INC HL
    BIT 7,D
    JR NZ,End

    ; Put the lower byte's 7 bits below the higher's.
    RL E
    RR D
    RR E
    RET
    ;; The track is at its end, or isn't right.
    End:
    CALL EndNotes
    LD DE,0
    LD [FirstTrack+Track::TIME],DE
    LD [SecondTrack+Track::TIME],HL     ; HL isn't a time, but the recorder is about to stop
    LD HL,Requests
    SET STOP_REQUEST_BIT,[HL]
    LD HL,EndOfTrack
    RET
.endproc

;; The end of a track, for one that has come to its end.
EndOfTrack:
    .byte TrackEvent::END

;; Adds a clock to the time since the last events recorded. The time is recorded when it gets
;; large, but twice: <RecordMessage> and <RecordChord> put it before their event, which is the time too.
.proc ClockNewTracks
    LD HL,[FirstTrack+Track::TIME]
    LD DE,CLOCK_TIME
    ADD HL,DE
    LD [FirstTrack+Track::TIME],HL
    LD A,H
    CP $FF
    JR NZ,CountSecond
    LD C,TrackEvent::LONG_TIME
    EX DE,HL
    CALL RecordMessage
    CountSecond:
    LD A,[RecorderState]
    RRCA
    RET NC
    LD HL,[SecondTrack+Track::TIME]
    LD DE,CLOCK_TIME
    ADD HL,DE
    LD [SecondTrack+Track::TIME],HL
    LD A,H
    CP $FF
    RET NZ
    LD C,TrackEvent::LONG_TIME
    EX DE,HL
    CALL RecordChord
    RET
.endproc

;; Records an event in the first track, after the time since the last.
;; In: C, D, E = the event
.proc RecordMessage
    CALL CheckRecording
    RET C
    LD HL,[FirstTrack+Track::POSITION]
    PUSH BC
    PUSH DE
    LD C,TrackEvent::LONG_TIME
    LD DE,[FirstTrack+Track::TIME]
    CALL PutTrackEvent
    LD DE,[FirstTrack+Track::ROOM]
    NextByte:
    DEC DE
    DJNZ NextByte
    LD [FirstTrack+Track::ROOM],DE
    POP DE
    POP BC
    CALL PutTrackEvent
    LD [FirstTrack+Track::POSITION],HL
    LD HL,0
    LD [FirstTrack+Track::TIME],HL
    LD HL,[FirstTrack+Track::ROOM]
    NextByteOfEvent:
    DEC HL
    DJNZ NextByteOfEvent
    LD [FirstTrack+Track::ROOM],HL
    JR RecordChord::CheckRoom
.endproc

;; Records an event in the second track.
;; In: C, D, E = the event
.proc RecordChord
    CALL CheckRecording
    RET C
    LD A,[RecorderState]
    RRCA
    RET NC
    LD HL,[SecondTrack+Track::POSITION]
    PUSH BC
    PUSH DE
    LD C,TrackEvent::LONG_TIME
    LD DE,[SecondTrack+Track::TIME]
    CALL PutTrackEvent
    LD DE,[SecondTrack+Track::ROOM]
    NextByte:
    DEC DE
    DJNZ NextByte
    LD [SecondTrack+Track::ROOM],DE
    POP DE
    POP BC
    CALL PutTrackEvent
    LD [SecondTrack+Track::POSITION],HL
    LD HL,0
    LD [SecondTrack+Track::TIME],HL
    LD HL,[SecondTrack+Track::ROOM]
    NextByteOfEvent:
    DEC HL
    DJNZ NextByteOfEvent
    LD [SecondTrack+Track::ROOM],HL
    ;; Stops the recorder when a track has no room left.
    ;; In: HL = the bytes left
    CheckRoom:
    BIT 7,H
    RET Z
    LD HL,Requests
    SET STOP_REQUEST_BIT,[HL]
    RET
.endproc

;; Checks if the recorder records now.
;; Out: carry = set if it doesn't
;; Keeps: BC, DE
.proc CheckRecording
    LD A,[RecorderState]
    AND RECORDER_RECORDS|RECORDER_ON
    CP RECORDER_RECORDS|RECORDER_ON
    JR NZ,No
    LD A,[RecorderClock]
    BIT CLOCK_RUNS_BIT,A
    JR Z,No
    LD A,[Requests]
    RRCA                                ; bit 0 is <STOP_REQUEST_BIT>
    JR C,No
    OR A
    RET
    No:
    SCF
    RET
.endproc

;; Puts an event in a track.
;; In: HL = the address; C, D, E = the event: with <TrackEvent::LONG_TIME>, DE is the time
;; Out: HL = the address after it; B = its bytes
.proc PutTrackEvent
    DI
    LD B,0
    CALL WriteEvent
    LD A,[RecorderFlags]
    SET RECORDER_WROTE_BIT,A
    LD [RecorderFlags],A
    EI
    RET
.endproc

;; Writes an event as it is in a track.
;; In: HL = the address; C, D, E = the event; B = 0
;; Out: HL = the address after it; B = its bytes
.proc WriteEvent
    LD A,C
    CP TrackEvent::START
    JR Z,PutTwo
    CP TrackEvent::END
    JR Z,PutOne
    CP TrackEvent::LONG_TIME
    JR Z,Time
    CP MIDI_NOTE_ON
    JR Z,PutThree
    CP MIDI_CONTROL
    JR NZ,Filler
    LD A,D
    CP MIDI_ALL_OFF
    JR Z,AllOff
    Filler:
    LD C,TrackEvent::FILLER
    JR PutOne
    Time:
    LD A,E
    OR D
    JR Z,Filler
    LD A,D
    AND A
    JR NZ,LongTime
    BIT 7,E
    JR NZ,LongTime
    LD C,TrackEvent::SHORT_TIME
    LD D,E
    JR PutTwo
    LongTime:
    LD A,D
    AND %11000000
    JR NZ,TooLong

    ; Put 7 bits in each byte.
    RL E
    RL D
    RR E
    LD C,TrackEvent::LONG_TIME
    LD A,E
    LD E,D
    LD D,A
    JR PutThree

    ; Write the longest time and go on with the rest.
    TooLong:
    PUSH DE
    LD DE,$7F<<8|$7F
    LD C,TrackEvent::LONG_TIME
    CALL PutThree
    EX [SP],HL
    LD DE,$3FFF
    OR A
    SBC HL,DE
    EX DE,HL
    POP HL
    JR Time
    AllOff:
    LD E,0
    PutThree:
    CALL PutTwo
    RES 7,E
    LD [HL],E
    INC HL
    INC B
    RET
    PutTwo:
    CALL PutOne
    RES 7,D
    LD [HL],D
    INC HL
    INC B
    RET
    PutOne:
    LD [HL],C
    INC HL
    INC B
    RET
.endproc
