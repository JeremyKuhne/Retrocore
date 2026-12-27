; retrocore: style=strict

;; MIDI messages that come in and go out.

;; Starts MIDI again, without notes and without errors.
.proc RestartMidi
    LD A,SetupCall::START_MIDI
    RST CallSetup
    CALL StopMidiNotes
    LD A,FifoCall::CLEAR_RECEIVED
    CALL FifoEntry
    XOR A
    LD [MidiExpected],A
    RET
.endproc

;; Stops the notes of all MIDI channels that the program plays.
.proc StopMidiNotes
    LD B,5
    LD C,0
    NextSource:
    PUSH BC
    LD A,C
    CALL StopSource
    POP BC
    INC C
    DJNZ NextSource
    XOR A
    LD [MidiExpected],A
    RET
.endproc

;; Leaves out the messages from $FD on, which the program doesn't use: the routine for each MIDI byte as it comes.
;; In: C = the byte
;; Out: carry = set to leave it out
;; Keeps: BC, DE, HL
.proc FilterMidiByte
    LD A,MIDI_STOP
    CP C
    RET
.endproc

;; Takes the MIDI bytes that have come: the routine for received MIDI.
.proc TakeMidiBytes
    CALL ReceiveEntry
    LD A,E
    AND MIDI_ERRORS
    JR NZ,Error
    BIT MIDI_RECEIVED_BIT,E
    RET Z
    CALL TakeMidiByte
    JR TakeMidiBytes
    Error:
    CALL RestartMidi
    LD HL,Requests
    SET MIDI_ERROR_BIT,[HL]
    RET
.endproc

;; Takes a byte of a MIDI message and does the message when it is complete.
;; In: D = the byte
.proc TakeMidiByte
    LD A,D
    AND %11111000
    CP %11111000
    JR NZ,Message
    LD A,D
    CP MIDI_CLOCK
    JP Z,ClockByComputer::ClockByMidi
    CP MIDI_START
    JP Z,StartByMidi
    CP MIDI_CONTINUE
    JP Z,ContinueByMidi
    CP MIDI_STOP
    JP Z,StopByMidi
    RET
    Message:
    BIT 7,D
    JR NZ,Status

    ; It is a data byte.
    LD HL,MidiExpected
    LD A,[HL]
    AND A
    RET Z
    CP 3
    JR Z,FirstData
    CP 2
    JR Z,SecondData
    LD A,[MidiStatus]
    LD C,A
    JR SendToVoices
    SecondData:
    LD [HL],3
    LD E,D
    LD A,[MidiFirstData]
    LD D,A
    LD A,[MidiStatus]
    LD C,A
    CP MIDI_POLY_PRESSURE
    JR C,Note
    AND %11110000
    CP MIDI_PROGRAM
    JR Z,SendToVoices
    CP MIDI_CONTROL
    RET NZ
    LD A,D
    CP MIDI_POLY_ON
    JR NZ,SendToVoices
    LD D,MIDI_ALL_OFF
    JR SendToVoices
    FirstData:
    DEC [HL]
    LD A,D
    LD [MidiFirstData],A
    RET
    Note:
    CALL CheckNoteEntry

    ; Play it for each voice with the message's channel.
    SendToVoices:
    LD A,C
    AND MIDI_CHANNEL_BITS
    LD B,$FF
    LD HL,Modes
    BIT MODE_SOLO_BIT,[HL]
    JR Z,Poly
    LD HL,Settings+Setting::MIDI_CHANNEL-1
    JR NextVoice
    Poly:
    INC B
    LD HL,Settings+Setting::POLY_MIDI-1
    CALL NextVoice
    CALL NextVoice
    CALL NextVoice
    NextVoice:
    INC B
    INC HL
    CP [HL]
    RET NZ
    PUSH AF
    PUSH BC
    PUSH DE
    PUSH HL
    LD A,C
    AND %11110000
    LD C,A
    LD A,B
    CALL SendEvent
    POP HL
    POP DE
    POP BC
    POP AF
    RET

    ; Find what comes next, as in <MidiExpected>: 0 leaves the message out.
    Status:
    LD A,D
    AND %11110000
    LD C,3
    CP MIDI_NOTE_OFF
    JR Z,GotCount
    CP MIDI_NOTE_ON
    JR Z,GotCount
    CP MIDI_CONTROL
    JR Z,GotCount
    LD C,1
    CP MIDI_PROGRAM
    JR Z,GotCount
    DEC C
    GotCount:
    LD A,D
    LD [MidiStatus],A
    LD A,C
    LD [MidiExpected],A
    RET
.endproc

;; Sends a message to MIDI: notes and the stop of all notes, on channel 1.
;; In: C, D, E = the message
.proc SendMessage
    LD A,C
    CP MIDI_NOTE_ON
    JR Z,Note
    CP MIDI_CONTROL
    RET NZ
    LD A,D
    CP MIDI_ALL_OFF
    JR Z,AllOff
    RET
    Note:
    DI
    LD HL,MidiMessage
    LD [HL],C
    INC HL
    LD [HL],D
    INC HL
    LD [HL],E
    LD DE,MidiMessage
    LD BC,3
    Send:
    LD A,RealtimeCall::SEND_MIDI
    RST CallRealtime
    RET
    AllOff:
    LD DE,AllOffMessages
    LD BC,2*3
    JR Send
.endproc

;; The sustain pedal up and a stop of all notes.
AllOffMessages:
    .byte MIDI_CONTROL, MIDI_SUSTAIN, 0
    .byte MIDI_CONTROL, MIDI_ALL_OFF, 0
