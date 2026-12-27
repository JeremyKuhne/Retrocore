; retrocore: style=strict

;; The rhythm's start and stop in the solo mode, and its beat on the screen.

;; Turns the accompaniment on or off on the solo screen, for F5.
.proc SwitchRhythm
    LD A,[RhythmState]
    AND RHYTHM_ENABLED
    JR NZ,DisableRhythm
    LD A,[Modes]
    AND MODE_SOLO
    RET Z
    LD A,[RecorderState]
    BIT RECORDER_ON_BIT,A
    JR NZ,EnableWithRecorder
    CALL HoldClock
    CALL SendStop::Stop
    CALL EnableRhythm
    CALL StartClock::StartOwn
    CALL ReleaseClock
    JP ShowBeat
.endproc

;; Turns the accompaniment on while the recorder is on or starts.
.proc EnableWithRecorder
    CALL EnableRhythm
    JP ShowBeat
.endproc

;; Turns the accompaniment on. It starts with the clock, or with the first key or chord.
.proc EnableRhythm
    LD A,RHYTHM_ENABLED
    CALL ChooseParts
    CALL StartPattern
    LD A,RHYTHM_ENABLED
    LD [RhythmState],A
    LD A,[Settings+Setting::SYNC_START]
    LD C,RHYTHM_STARTED|BEAT_SHOWN|BEAT_CHANGED
    CP 1
    JR NZ,GotFlags

    ; Wait for a chord if the lower keys choose chords, and otherwise for a key.
    RES RHYTHM_STARTED_BIT,C
    LD A,[Settings+Setting::CHORD_KEYS]
    CP 1
    JR NZ,GotFlags
    SET RHYTHM_FOR_CHORD_BIT,C
    GotFlags:
    LD A,C
    LD [RhythmFlags],A
    RET
.endproc

;; Turns the accompaniment off, and stops the clock unless the recorder needs it.
.proc DisableRhythm
    LD A,[RhythmState]
    RLCA
    JR NC,StopNotes
    LD A,[RecorderState]
    BIT RECORDER_ON_BIT,A
    JR NZ,KeepClock
    CALL HoldClock
    CALL SendStop::Stop
    XOR A
    LD [RhythmState],A
    LD A,BEAT_CHANGED
    LD [RhythmFlags],A
    CALL ReleaseClock
    StopNotes:
    XOR A
    CALL ChooseParts
    CALL StopAccompaniment
    JP ShowBeat
    KeepClock:
    XOR A
    LD [RhythmState],A
    LD A,BEAT_CHANGED
    LD [RhythmFlags],A
    JR StopNotes
.endproc

;; Counts a clock for the rhythm, if it is on and has started.
.proc ClockRhythmIfOn
    CALL CheckRhythm
    LD A,[RhythmFlags]
    BIT RHYTHM_STARTED_BIT,A
    RET Z
    JP ClockBeat
.endproc

;; Starts the rhythm's pattern again, if it is on.
.proc RestartRhythm
    CALL CheckRhythm
    JP StartPattern
.endproc

;; Checks that the accompaniment is on, on the solo screen, and that the recorder isn't at its end. If not, it returns
;; to its caller's caller.
;; Keeps: BC, DE, HL
.proc CheckRhythm
    LD A,[Modes]
    RRCA
    JR NC,Skip
    LD A,[RhythmState]
    RLCA
    JR NC,Skip
    LD A,[Requests]
    RRCA                                ; bit 0 is <STOP_REQUEST_BIT>
    RET NC
    Skip:
    POP AF                              ; drops the return address
    RET
.endproc

;; Stops the accompaniment's notes when MIDI stops the clock.
.proc StopRhythmNotes
    JP StopAccompaniment
.endproc

;; Starts a rhythm that waits for a note of the keyboard or of MIDI. While the recorder plays, only its notes count.
.proc StartByNote
    CALL CheckPlaying
    RET Z
    JR StartWaiting
.endproc

;; Starts one that waits for a note of the recorder's track.
.proc StartByTrackNote
    CALL CheckPlaying
    RET NZ
    JR StartWaiting
.endproc

;; Starts one that waits for a chord of the keyboard.
.proc StartByChord
    CALL CheckPlaying
    RET Z
    JR StartWaiting::ForChord
.endproc

;; Starts one that waits for a chord of the track.
.proc StartByTrackChord
    CALL CheckPlaying
    RET NZ
    JR StartWaiting::ForChord
.endproc

;; Checks if the recorder plays.
;; Out: zero = set if it does
;; Keeps: BC, DE, HL
.proc CheckPlaying
    LD A,[RecorderState]
    AND RECORDER_RECORDS|RECORDER_ON
    CP RECORDER_ON
    RET
.endproc

;; Starts the rhythm if it waits for a note.
;; Keeps: BC, DE, HL
.proc StartWaiting
    DI
    LD A,[RhythmState]
    AND RHYTHM_ENABLED
    JR Z,Return
    LD A,[RhythmFlags]
    BIT RHYTHM_STARTED_BIT,A
    JR NZ,Return
    BIT RHYTHM_FOR_CHORD_BIT,A
    JR Z,Start
    Return:
    EI
    RET
    ;; Starts it if it waits for a chord.
    ForChord:
    DI
    LD A,[RhythmState]
    AND RHYTHM_ENABLED
    JR Z,Return2
    LD A,[RhythmFlags]
    BIT RHYTHM_STARTED_BIT,A
    JR NZ,Return2
    BIT RHYTHM_FOR_CHORD_BIT,A
    JR Z,Return2
    Start:
    LD A,[RhythmFlags]
    AND <~(RHYTHM_STARTED|RHYTHM_FOR_CHORD)
    OR RHYTHM_STARTED
    LD [RhythmFlags],A
    Return2:
    EI
    RET
.endproc

;; Counts a clock for the rhythm, which takes every other one, and shows its beats: the mark is on in the first quarter
;; of the pattern's measures.
.proc ClockBeat
    LD HL,RhythmClocks
    INC [HL]
    BIT 0,[HL]
    RET Z
    LD A,RealtimeCall::CLOCK_RHYTHM
    RST CallRealtime
    LD HL,RhythmFlags
    AND A
    JR Z,Show
    CP $30
    JR Z,Show
    CP 12
    JR Z,Hide
    CP $3C
    JR Z,Hide
    RET
    Show:
    SET BEAT_SHOWN_BIT,[HL]
    JR Changed
    Hide:
    RES BEAT_SHOWN_BIT,[HL]
    Changed:
    SET BEAT_CHANGED_BIT,[HL]
    RET
.endproc

;; Starts the rhythm's pattern from its first step.
.proc StartPattern
    LD C,0
    LD D,1
    LD A,RealtimeCall::START_RHYTHM
    RST CallRealtime
    XOR A
    LD [RhythmClocks],A
    RET
.endproc

;; Stops the notes of the chords, the bass and the percussion.
.proc StopAccompaniment
    LD C,CHORD_INSTRUMENT
    LD B,DRUM_INSTRUMENT-CHORD_INSTRUMENT+1
    NextInstrument:
    PUSH BC
    LD B,C
    LD A,RealtimeCall::STOP_NOTES
    RST CallRealtime
    POP BC
    INC C
    DJNZ NextInstrument
    RET
.endproc

;; Shows the beat's mark, or takes it away, if that changed.
.proc ShowBeat
    DI
    LD A,[RhythmFlags]
    LD C,A
    AND <~$1F
    LD [RhythmFlags],A
    EI
    BIT BEAT_CHANGED_BIT,C
    RET Z
    LD A,SPRITE_BEAT
    BIT BEAT_SHOWN_BIT,C
    CALL Z,HideSprite
    CALL NZ,ShowSprite
    JR ShowBeat
    RET
.endproc
