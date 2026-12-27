; retrocore: style=strict

;; Recording a queue's events and playing them back. After the event buffer's 32 bytes come the events, four bytes each:
;; the clocks since the last one and the event. The last has the event 0, and $FFFF is after it.

;; Starts to record a queue, unless there is no buffer or the driver records or plays back: R-call $08.
;; In: B = the queue
;; Out: A = 0, carry = clear
.proc StartRecording
    PUSH IX
    LD IX,[MidbPointer]
    PUSH IY
    LD IY,[WorkPointer]
    BIT 0,[IX+Midb::EVENT_STATUS]
    JR NZ,Done
    LD A,B
    OR $80
    LD [IX+Midb::RECORDED_QUEUE],A
    LD L,[IX+Midb::EVENT_BUFFER]
    LD H,[IX+Midb::EVENT_BUFFER+1]
    LD A,H
    OR L
    JR Z,Done
    LD DE,EVENT_HEADER_SIZE
    ADD HL,DE
    LD [IY+Work::EVENT_POSITION],L
    LD [IY+Work::EVENT_POSITION+1],H

    ; Keep 48 bytes, the header's 32 and some for the end.
    LD L,[IX+Midb::EVENT_SIZE]
    LD H,[IX+Midb::EVENT_SIZE+1]
    LD DE,EVENT_HEADER_SIZE+16
    OR A
    SBC HL,DE
    LD [IY+Work::EVENT_ROOM],L
    LD [IY+Work::EVENT_ROOM+1],H
    LD [IX+Midb::EVENT_STATUS],EVENTS_BUSY|EVENTS_RECORDING
    XOR A
    LD [IY+Work::RECORD_TIME],A
    LD [IY+Work::RECORD_TIME+1],A
    Done:
    POP IY
    POP IX
    RST ReturnOk
.endproc

;; Records an event: R-call $0E, which the manual doesn't have.
;; In: DE = the event
;; Out: A = 0, carry = clear
.proc RecordEvent
    PUSH IX
    LD IX,[MidbPointer]
    PUSH IY
    LD IY,[WorkPointer]
    LD A,[IX+Midb::EVENT_STATUS]
    AND EVENTS_BUSY|EVENTS_RECORDING
    CP EVENTS_BUSY|EVENTS_RECORDING
    JR NZ,Restart

    ; Store the clocks since the last event, then the event.
    PUSH DE
    LD L,[IY+Work::RECORD_TIME]
    LD H,[IY+Work::RECORD_TIME+1]
    EX DE,HL
    LD L,[IY+Work::EVENT_POSITION]
    LD H,[IY+Work::EVENT_POSITION+1]
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    POP DE
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    LD [IY+Work::EVENT_POSITION],L
    LD [IY+Work::EVENT_POSITION+1],H
    LD HL,0
    LD [IY+Work::RECORD_TIME],L
    LD [IY+Work::RECORD_TIME+1],H

    ; Take 4 from the room, and stop when it ends: too early by up to 256 bytes, as the high byte is counted down when
    ; the low one gets to 0, and not at all for a room under 256.
    LD L,[IY+Work::EVENT_ROOM]
    LD H,[IY+Work::EVENT_ROOM+1]
    LD B,4
    NextByte:
    DEC L
    JR NZ,GotRoom
    DEC H
    JR Z,NoRoom
    GotRoom:
    DJNZ NextByte
    LD [IY+Work::EVENT_ROOM],L
    LD [IY+Work::EVENT_ROOM+1],H
    Restart:
    XOR A
    LD [IY+Work::RECORD_TIME],A
    LD [IY+Work::RECORD_TIME+1],A
    POP IY
    POP IX
    RST ReturnOk
    NoRoom:
    CALL StopRecording
    LD D,ERROR_RECORDING_END
    CALL CallErrorTrap
    JR Restart
.endproc

;; Ends the recording: R-call $0A.
;; Out: A = 0, carry = clear
.proc StopRecording
    PUSH IX
    LD IX,[MidbPointer]
    PUSH IY
    LD IY,[WorkPointer]
    LD A,[IX+Midb::EVENT_STATUS]
    AND EVENTS_BUSY|EVENTS_RECORDING
    CP EVENTS_BUSY|EVENTS_RECORDING
    JR NZ,Done
    LD L,[IY+Work::EVENT_POSITION]
    LD H,[IY+Work::EVENT_POSITION+1]
    EX DE,HL
    LD L,[IY+Work::RECORD_TIME]
    LD H,[IY+Work::RECORD_TIME+1]
    EX DE,HL
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    LD DE,0
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    LD DE,EVENTS_END
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    LD [IX+Midb::EVENT_STATUS],0
    LD A,[IX+Midb::RECORDED_QUEUE]
    AND 7
    LD B,A
    CALL StopNotes
    Done:
    POP IY
    POP IX
    JP ReturnOk::Clear
.endproc

;; Counts a clock of the recording: R-call $09.
;; Out: A = 0, carry = clear
.proc ClockRecording
    LD HL,[WorkPointer]
    LD E,Work::RECORD_TIME
    RST FetchField
    INC DE
    LD A,Work::RECORD_TIME
    LD HL,[WorkPointer]
    CALL StoreField
    JP ReturnOk::Clear
.endproc

;; Records an event of the queue played, if it is the one recorded.
;; In: DE = the event; <PlayedQueue>
.proc RecordPlayed
    CALL IsRecorded
    RET NZ
    LD A,RealtimeCall::RECORD_EVENT
    RST CallRealtime
    RET
.endproc

;; Ends the recording when the queue played is the one recorded and has its notes stopped.
;; In: PlayedQueue = the queue
.proc StopRecorded
    CALL IsRecorded
    RET NZ
    LD A,Midb::EVENT_STATUS
    LD HL,[MidbPointer]
    RST AddToPointer
    LD A,[HL]
    AND EVENTS_BUSY|EVENTS_RECORDING
    CP EVENTS_BUSY|EVENTS_RECORDING
    RET NZ
    LD A,RealtimeCall::STOP_RECORDING
    RST CallRealtime
    LD D,ERROR_RECORDING_END
    JP CallErrorTrap
.endproc

;; Checks if the queue played is the one recorded.
;; In: PlayedQueue = the queue
;; Out: zero = set if it is
;; Keeps: BC, DE
.proc IsRecorded
    PUSH DE
    LD HL,[MidbPointer]
    LD DE,Midb::RECORDED_QUEUE
    ADD HL,DE
    POP DE
    LD A,[PlayedQueue]
    OR $80
    CP [HL]
    RET
.endproc

;; Starts to play the recorded events back into a queue: R-call $0B.
;; In: B = the queue
;; Out: A = 0, carry = clear
.proc StartPlayback
    PUSH IX
    LD IX,[MidbPointer]
    PUSH IY
    LD IY,[WorkPointer]
    BIT 0,[IX+Midb::EVENT_STATUS]
    JR NZ,Done
    LD [IX+Midb::EVENT_STATUS],EVENTS_BUSY
    LD [IX+Midb::PLAYED_QUEUE],B
    LD L,[IX+Midb::EVENT_BUFFER]
    LD H,[IX+Midb::EVENT_BUFFER+1]
    LD A,H
    OR L
    JR Z,Done
    LD DE,EVENT_HEADER_SIZE
    ADD HL,DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD [IY+Work::EVENT_POSITION],L
    LD [IY+Work::EVENT_POSITION+1],H
    LD A,D
    AND E
    CP >EVENTS_END
    JR Z,NoEvents
    EX DE,HL
    INC HL                              ; a clock more, so that a time of 0 works
    LD [IY+Work::PLAY_TIME],L
    LD [IY+Work::PLAY_TIME+1],H
    Done:
    POP IY
    POP IX
    JP ReturnOk::Clear
    NoEvents:
    CALL StopPlayback
    JR Done
.endproc

;; Counts a clock of the playback, and puts the events whose time has come in the queue: R-call $0C.
;; Out: A = 0, carry = clear
.proc ClockPlayback
    PUSH IX
    LD IX,[MidbPointer]
    PUSH IY
    LD IY,[WorkPointer]
    LD A,[IX+Midb::EVENT_STATUS]
    AND EVENTS_BUSY|EVENTS_RECORDING
    CP EVENTS_BUSY
    JR NZ,Done
    LD L,[IY+Work::PLAY_TIME]
    LD H,[IY+Work::PLAY_TIME+1]
    DEC HL
    StoreTime:
    LD [IY+Work::PLAY_TIME],L
    LD [IY+Work::PLAY_TIME+1],H
    LD A,L
    OR H
    JR Z,PlayEvent
    Done:
    POP IY
    POP IX
    JP ReturnOk::Clear
    PlayEvent:
    LD L,[IY+Work::EVENT_POSITION]
    LD H,[IY+Work::EVENT_POSITION+1]
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    PUSH HL
    LD A,[IX+Midb::PLAYED_QUEUE]
    AND 7
    LD B,A
    PUSH BC
    PUSH IX
    PUSH IY
    CALL PutEvent
    POP IY
    POP IX
    POP BC
    CALL C,PlaybackFull
    POP HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD A,D
    AND E
    CP >EVENTS_END
    JR Z,End
    LD [IY+Work::EVENT_POSITION],L
    LD [IY+Work::EVENT_POSITION+1],H
    EX DE,HL
    JR StoreTime

    ; The events end.
    End:
    CALL StopPlayback
    LD D,ERROR_PLAYBACK_END
    CALL CallErrorTrap
    JR Done
.endproc

;; Stops all sound and tells the program that a queue is full.
;; In: B = the queue
.proc PlaybackFull
    CALL DampAll
    LD A,B
    OR $10
    LD D,A
    JP CallErrorTrap
.endproc

;; Ends the playback: R-call $0D.
;; Out: A = 0, carry = clear
.proc StopPlayback
    PUSH IX
    LD IX,[MidbPointer]
    LD A,[IX+Midb::EVENT_STATUS]
    AND EVENTS_BUSY|EVENTS_RECORDING
    CP EVENTS_BUSY
    JR NZ,Done
    LD [IX+Midb::EVENT_STATUS],0
    LD A,[IX+Midb::PLAYED_QUEUE]
    AND 7
    LD B,A
    CALL StopNotes
    Done:
    POP IX
    JP ReturnOk::Clear
.endproc
