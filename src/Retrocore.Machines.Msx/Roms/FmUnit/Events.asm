; retrocore: style=strict

;; What happens with notes, chords and controllers: which instruments play them, and if they are recorded and sent.

;; Stops all notes of a source.
;; In: A = the <EventSource>
.proc StopSource
    LD C,MIDI_CONTROL
    LD DE,MIDI_ALL_OFF<<8
    JR SendEvent
.endproc

;; Ends the chord of a source.
;; In: A = the <ChordSource>
.proc EndChord
    LD C,MIDI_NOTE_ON
    LD DE,NO_CHORD_KEY<<8
    JR SendChord
.endproc

;; Plays a chord on the solo screen, and records one of the keyboard. It starts a rhythm that waits.
;; In: A = the <ChordSource>; C, D, E = the chord as a MIDI message
.proc SendChord
    LD B,A
    LD A,[Modes]
    RRCA
    RET NC
    CALL StartRhythmByChord
    LD A,B
    LD HL,ChordTargets
    RST AddToPointer
    LD A,[HL]
    LD HL,ChordRoutines
    JR SendEvent::RunRoutines
.endproc

;; The <ChordRoutines> for each <ChordSource>, a bit for each.
ChordTargets:
    .byte $03, $01, $00, $00, $00, $00, $00, $00

;; The routines for the bits from 0 on.
ChordRoutines:
    .word PlayAccompanimentChord, RecordChord, ShowSettings::DoNothing, ShowSettings::DoNothing
    .word ShowSettings::DoNothing, ShowSettings::DoNothing, ShowSettings::DoNothing, ShowSettings::DoNothing

;; Plays, records and sends a MIDI message, whatever its source needs.
;; In: A = the <EventSource>; C = the status byte without its channel; D, E = the data bytes
.proc SendEvent
    CALL CheckEvent
    RET C
    PUSH AF
    CALL StartRhythmByNote
    POP AF
    CALL FindEventRoutines
    ;; Runs routines of a table.
    ;; In: A = a bit for each to run; HL = the table; C, D, E = what they take
    RunRoutines:
    LD B,8
    NextRoutine:
    RRCA
    JR NC,Skip
    PUSH DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    EX [SP],HL
    EX DE,HL
    PUSH DE
    PUSH BC
    PUSH AF
    CALL JumpToRoutine
    POP AF
    POP BC
    POP DE
    POP HL
    DJNZ NextRoutine
    RET
    Skip:
    INC HL
    INC HL
    DJNZ NextRoutine
    RET
.endproc

;; Checks that a message is one that <SendEvent> knows.
;; In: C, D = the message
;; Out: carry = set if not
;; Keeps: A, C, DE, HL
.proc CheckEvent
    LD B,A
    LD A,C
    CP MIDI_NOTE_ON
    JR Z,Known
    CP MIDI_PROGRAM
    JR Z,Known
    CP MIDI_CONTROL
    JR NZ,Unknown
    LD A,D
    CP MIDI_ALL_OFF
    JR Z,Known
    CP MIDI_PORTAMENTO_TIME
    JR Z,Known
    CP MIDI_VOLUME
    JR Z,Known
    CP MIDI_SUSTAIN
    JR Z,Known
    CP MIDI_PORTAMENTO
    JR NZ,Unknown
    Known:
    OR A
    Return:
    LD A,B
    RET
    Unknown:
    SCF
    JR Return
.endproc

;; Finds what a source's messages need on this screen.
;; In: A = the <EventSource>
;; Out: A = a bit for each of the <EventRoutines>; HL = their address
;; Keeps: C, DE
.proc FindEventRoutines
    LD HL,EventTargets
    RST AddToPointer
    LD A,[HL]
    PUSH AF
    LD B,%01100001
    LD A,[Modes]
    BIT MODE_SOLO_BIT,A
    JR NZ,GotMask
    LD B,%01111110
    LD A,[Settings+Setting::PLAY_MODE]
    AND A
    JR Z,GotMask

    ; In split and dual mode, the second voice plays with the first.
    POP AF
    AND <~4
    BIT 1,A
    JR Z,GotTargets
    OR 4
    GotTargets:
    PUSH AF
    GotMask:
    POP AF
    AND B
    LD HL,EventRoutines
    RET
.endproc

;; Starts a rhythm that waits, for a chord that starts.
;; In: B = the <ChordSource>; E = 0 for a chord that ends
;; Keeps: BC, DE
.proc StartRhythmByChord
    LD A,E
    AND A
    RET Z
    LD A,B
    AND A
    JP Z,StartByChord
    CP ChordSource::TRACK
    JP Z,StartByTrackChord
    RET
.endproc

;; Starts a rhythm that waits, for a note that starts or another message with a value.
;; In: B = the <EventSource>; E = 0 for a note that ends
;; Keeps: BC, DE
.proc StartRhythmByNote
    LD A,E
    AND A
    RET Z
    LD A,B
    AND A
    JP Z,StartByNote
    CP EventSource::KEYBOARD
    JP Z,StartByNote
    CP EventSource::TRACK
    JP Z,StartByTrackNote
    RET
.endproc

;; Records a message, and keeps its key for the choice of the split.
;; In: C, D, E = the message
.proc RecordNote
    LD A,C
    CP MIDI_NOTE_ON
    JR NZ,Record
    LD A,E
    AND A
    JR Z,Record
    LD A,D
    LD [SplitKey],A
    Record:
    JP RecordMessage
.endproc

;; The <EventRoutines> for each <EventSource>, a bit for each: 0 plays it in the solo mode, 1 to 4 with a voice of the
;; poly mode, 5 records it and 6 sends it.
EventTargets:
    .byte $21, $22, $04, $08, $10, $63, $43, $00

;; The routines for the bits from 0 on.
EventRoutines:
    .word PlaySolo, PlayPoly1, PlayPoly1::PlayPoly2, PlayPoly1::PlayPoly3
    .word PlayPoly1::PlayPoly4, RecordNote, SendMessage, ShowSettings::DoNothing

;; The routine for the driver's errors. It was meant to stop the notes of a queue that is full, and with queue 0 to
;; clear the marks on the keyboard's picture, but its test is the wrong way round: a full queue does nothing, and the
;; other errors stop the queue whose number they have in bits 0 to 3.
;; In: A = <TRAP_ERROR>; D = the error, with the queue in bits 0 to 3
.proc TakeError
    CP TRAP_ERROR
    RET NZ
    LD A,D
    AND %11110000
    AND ERROR_QUEUE_FULL
    RET NZ                              ; a full queue
    LD A,D
    AND %00001111
    JR NZ,Stop
    CALL ClearKeyRing
    LD A,0
    Stop:
    LD B,A
    LD A,RealtimeCall::STOP_NOTES
    RST CallRealtime
    RET
.endproc

;; Links the music keyboard again, with chords from its lower keys if the solo screen wants them, and ends its notes.
.proc LinkMusicKeyboard
    LD B,0
    LD D,$80
    LD C,0
    LD A,[Modes]
    RRCA
    JR NC,Link
    LD A,[Settings+Setting::CHORD_KEYS]
    CP 1
    JR NZ,Link
    INC C
    Link:
    LD A,KeyboardCall::LINK
    CALL KeyboardEntry
    CALL ClearKeyRing
    LD A,EventSource::KEYBOARD
    CALL StopSource
    LD A,ChordSource::KEYBOARD
    JP EndChord
.endproc

;; Plays a key of the music keyboard or a chord: the routine for the keyboard.
;; In: A = <TRAP_KEY> or <TRAP_CHORD>; D, E = the key as in a queue; C = the chord
.proc TakeKeyboardTrap
    CP TRAP_CHORD
    JR Z,Chord
    CP TRAP_KEY
    RET NZ
    PUSH DE
    CALL PutKey
    POP DE
    LD C,0
    CALL EventToMidiEntry
    LD A,EventSource::KEYBOARD
    JP SendEvent
    Chord:
    LD D,C
    LD C,0
    LD E,$80
    CALL EventToMidiEntry
    LD A,ChordSource::KEYBOARD
    JP SendChord
.endproc

;; Forgets the keys in <KeyRing>, so that all marks of the keyboard's picture go. Interrupts are on after it.
.proc ClearKeyRing
    DI
    XOR A
    LD [RingWritten],A
    LD [RingRead],A
    LD A,2
    LD [RingFlags],A
    EI
    RET
.endproc

;; Puts a key in <KeyRing> for the keyboard's picture. All are forgotten if it is full.
;; In: D = the key, with bit 7 set for one that goes down
.proc PutKey
    DI
    LD A,[RingFlags]
    RRCA
    JP C,ClearKeyRing
    LD A,[RingWritten]
    LD C,A
    LD B,0
    LD HL,[KeyRing]
    ADD HL,BC
    LD [HL],D
    INC A
    AND 15
    LD [RingWritten],A
    LD HL,RingRead
    CP [HL]
    JR NZ,Return
    LD HL,RingFlags
    SET 0,[HL]
    Return:
    EI
    RET
.endproc

;; Takes a key from <KeyRing>.
;; Out: carry = clear if there is none, or if the ring is full, until <PutKey> clears it; otherwise A = 0 and D = the
;;   key, or A = $FF if all marks are to go
.proc TakeKeyFromRing
    DI
    LD A,[RingFlags]
    BIT 1,A
    JR NZ,Cleared
    LD A,[RingRead]
    LD E,A
    LD A,[RingWritten]
    CP E
    JR NZ,GotEntry
    OR A
    JR Return
    GotEntry:
    LD HL,RingFlags
    RES 0,[HL]
    LD D,0
    LD HL,[KeyRing]
    ADD HL,DE
    LD D,[HL]
    LD A,E
    INC A
    AND 15
    LD [RingRead],A
    LD HL,RingFlags
    RES 0,[HL]
    XOR A
    JR Taken
    Cleared:
    LD HL,RingFlags
    RES 1,[HL]
    LD A,$FF
    Taken:
    SCF
    Return:
    EI
    RET
.endproc

;; Shows the keys that went down or came up on the keyboard's picture.
.proc ShowKeys
    CALL TakeKeyFromRing
    RET NC
    CP $FF
    JR Z,HideAll
    LD A,[Options]
    RRCA                                ; bit 0 is <OPTION_SHOW_KEYS>
    CALL C,MarkKey
    JR ShowKeys
    HideAll:
    CALL HideKeyMarks
    JR ShowKeys
.endproc

;; Plays a chord with the accompaniment.
;; In: C, D, E = the chord as a MIDI message
.proc PlayAccompanimentChord
    CALL MidiToEventEntry
    LD C,D
    LD A,RealtimeCall::SET_CHORD
    RST CallRealtime
    RET NC
    LD B,CHORD_INSTRUMENT
    LD A,RealtimeCall::STOP_NOTES
    RST CallRealtime
    RET
.endproc

;; Does a message in the solo mode.
;; In: C, D, E = the message
.proc PlaySolo
    LD B,0
    LD A,C
    CP MIDI_NOTE_ON
    JP Z,PlayNote
    CP MIDI_PROGRAM
    JR Z,Program
    LD A,D
    CP MIDI_PORTAMENTO_TIME
    JR Z,PortamentoSpeed
    CP MIDI_VOLUME
    JR Z,Volume
    CP MIDI_SUSTAIN
    JR Z,Sustain
    CP MIDI_PORTAMENTO
    JR Z,Portamento
    CP MIDI_ALL_OFF
    JR Z,AllOff
    RET
    Program:
    LD C,D
    LD HL,Settings+Setting::VOICES
    PUSH BC
    CALL SetVoiceByMidi
    POP BC
    LD B,1
    LD HL,Settings+Setting::VOICES+1
    CALL SetVoiceByMidi
    LD HL,SoloChanges
    SET 0,[HL]
    SET 1,[HL]
    RET
    PortamentoSpeed:
    LD A,E
    ADD A,A
    LD [PortamentoTime],A
    PUSH AF
    CALL SetPortamentoRate::SetPortamento
    POP AF
    LD HL,PortamentoTimes
    CALL FindAtLeastEntry
    LD [Settings+Setting::PORTAMENTO_RATE],A
    LD HL,SoloChanges
    SET 4,[HL]
    RET
    Volume:
    LD A,E
    ADD A,A
    PUSH AF
    DI
    CALL SetSoloVolume::GotVolume
    POP AF
    LD HL,VolumeLevels
    CALL FindAtLeastEntry
    LD [Settings+Setting::VOLUME],A
    LD HL,SoloChanges
    SET 2,[HL]
    RET
    Sustain:
    CALL ReadSwitch
    LD A,C
    LD [Settings+Setting::SUSTAIN],A
    CALL SetSustain
    LD HL,SoloChanges
    SET 3,[HL]
    RET
    Portamento:
    CALL ReadSwitch
    LD A,C
    LD [Settings+Setting::PORTAMENTO],A
    CALL SetPortamentoRate::SetPortamento
    LD HL,SoloChanges
    SET 5,[HL]
    RET
    AllOff:
    LD B,0
    LD A,RealtimeCall::STOP_NOTES
    RST CallRealtime
    LD B,1
    LD A,RealtimeCall::STOP_NOTES
    RST CallRealtime
    RET
.endproc

;; Does a message with the poly mode's first voice.
;; In: C, D, E = the message
.proc PlayPoly1
    LD B,0
    ; Each LD HL,nn skips the next two bytes.
    .byte $21
    PlayPoly2:
    LD B,1
    .byte $21
    PlayPoly3:
    LD B,2
    .byte $21
    PlayPoly4:
    LD B,3
    LD A,C
    CP MIDI_NOTE_ON
    JP Z,PlayNote
    CP MIDI_PROGRAM
    JR Z,Program
    LD A,D
    CP MIDI_VOLUME
    JR Z,SetPolyVolume
    CP MIDI_SUSTAIN
    JR Z,SetPolySustainByMidi
    CP MIDI_ALL_OFF
    JR Z,StopPolyNotes
    RET
    Program:
    LD C,D
    LD E,B
    LD D,0
    LD HL,VoiceChanges
    ADD HL,DE
    DI
    LD A,[PolyChanges]
    OR [HL]
    LD [PolyChanges],A
    EI
    LD HL,Settings+Setting::POLY_VOICES
    ADD HL,DE
    JP SetVoiceByMidi
.endproc

;; The bits of <PolyChanges> for the four voices.
VoiceChanges:
    .byte $01, $02, $04, $08

;; Sets a poly voice's volume by MIDI.
;; In: B = the instrument; E = the volume, 0 to 127
.proc SetPolyVolume
    LD C,E
    RLC C
    PUSH BC
    DI
    CALL SetLevel::Set
    POP BC
    PUSH BC
    LD A,C
    LD HL,VolumeLevels
    CALL FindAtLeastEntry
    POP BC
    LD E,B
    LD D,0
    LD HL,Settings+Setting::POLY_VOLUMES
    ADD HL,DE
    LD [HL],A
    LD HL,VolumeChanges
    ADD HL,DE
    DI
    LD A,[PolyChanges]
    OR [HL]
    LD [PolyChanges],A
    EI
    RET
.endproc

;; The bits of <PolyChanges> for the four volumes.
VolumeChanges:
    .byte $10, $20, $40, $80

;; Sets a poly voice's sustain by MIDI. The screen shows the first voice's.
;; In: B = the instrument; E = 0 or 127
.proc SetPolySustainByMidi
    CALL ReadSwitch
    LD A,B
    AND A
    JR NZ,Set
    LD A,C
    LD [Settings+Setting::POLY_SUSTAIN],A
    LD HL,MorePolyChanges
    SET 0,[HL]
    Set:
    DI
    JP SetInstrumentSustain::GotValue
.endproc

;; Stops a poly voice's notes.
;; In: B = the instrument
.proc StopPolyNotes
    LD A,RealtimeCall::STOP_NOTES
    RST CallRealtime
    RET
.endproc

;; Puts a note in an instrument's queue.
;; In: B = the queue; C, D, E = the note as a MIDI message
.proc PlayNote
    CALL MidiToEventEntry
    PUSH BC
    LD A,RealtimeCall::PUT_EVENT
    RST CallRealtime
    POP BC
    RET NC

    ; The queue is full: stop its notes.
    PUSH BC
    LD A,RealtimeCall::STOP_NOTES
    RST CallRealtime
    POP BC
    LD A,B
    AND A
    RET NZ
    JP ClearKeyRing
.endproc

;; Loads a voice by MIDI, if there is one with the number.
;; In: B = the instrument; C = the voice; HL = the address of its setting
.proc SetVoiceByMidi
    LD A,C
    CP 48
    RET NC
    LD [HL],C
    JP LoadMonitorVoiceEntry
.endproc

;; Reads a switch's value from MIDI. For one that is neither on nor off, it returns to its caller's caller.
;; In: E = the value
;; Out: C = 1 for 127, 0 for 0
;; Keeps: B, DE, HL
.proc ReadSwitch
    LD A,E
    LD C,0
    AND A
    RET Z
    INC C
    CP $7F
    RET Z
    POP AF                              ; drops the return address
    RET
.endproc
