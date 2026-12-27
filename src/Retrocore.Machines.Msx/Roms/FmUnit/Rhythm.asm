; retrocore: style=strict

;; Finding instruments and channels, and the clock of the rhythm.
;;
;; A pattern has 36, 48 or 96 steps, whose bytes for the chords and the bass, and for the percussion, are in
;; <RhythmTables>. Every few clocks the next step's events go to the queues 8, 9 and 10.

;; Finds an instrument.
;; In: A = the instrument
;; Out: IY = its <Idb>, DE = the same; carry = set if it has none
;; Keeps: BC
.proc FindInstrument
    LD E,A
    .byte $16                           ; `LD D,n` with the next instruction as its byte
    ;; Takes the instrument in B.
    InB:
    LD E,B
    .byte $16                           ; and again
    ;; Takes it in C.
    InC:
    LD E,C
    RLC E
    LD HL,[InstrumentsPointer]
    RST FetchField
    PUSH DE
    POP IY
    LD A,D
    OR E
    RET NZ
    SCF
    RET
.endproc

;; Finds a channel.
;; In: A = the channel
;; Out: IX = the <Channel>
;; Keeps: BC
.proc FindChannel
    ADD A,A
    LD HL,ChannelPointers
    LD E,A
    RST FetchField
    PUSH DE
    POP IX
    RET
.endproc

;; Copies <RhythmTables> to the <Midb>, where programs can change them.
.proc CopyRhythmTables
    LD HL,[ChannelsPointer]
    LD DE,Midb::RHYTHM_TABLES-Midb::CHANNELS
    ADD HL,DE
    EX DE,HL
    LD HL,RhythmTables
    LD BC,.sizeof(PatternTables)
    LDIR
    RET
.endproc

;; Starts the rhythm of the accompaniment: R-call $10.
;; In: D = the tempo, the calls of <ClockRhythm> for a step; C = 1 to wait for the first key
;; Out: A = 0, carry = clear
.proc StartRhythm
    LD A,Midb::RHYTHM_TEMPO
    LD HL,[MidbPointer]
    RST AddToPointer
    LD [HL],D
    PUSH BC
    CALL StopRhythm
    LD IX,[MidbPointer]
    LD IY,[WorkPointer]
    LD [IY+Work::RHYTHM_STEP],0
    LD A,[IX+Midb::RHYTHM_TEMPO]
    LD [IY+Work::RHYTHM_CLOCKS],A
    POP BC
    LD A,RHYTHM_ON
    BIT 0,C
    JR Z,Store
    LD A,RHYTHM_ON_KEY

    ; With a keyboard that chooses chords, wait for a chord.
    BIT 0,[IX+Midb::KEYBOARD_MODE]
    JR Z,Store
    LD A,RHYTHM_ON_CHORD
    Store:
    LD [IX+Midb::RHYTHM_STATE],A
    RST ReturnOk
.endproc

;; Stops the rhythm: R-call $12.
;; Out: A = 0, carry = clear
.proc StopRhythm
    LD IX,[MidbPointer]
    LD IY,[WorkPointer]
    LD [IX+Midb::RHYTHM_STATE],0
    LD A,[IX+Midb::RHYTHM_PARTS]
    AND [IY+Work::PARTS]
    RRCA
    JR NC,Others
    LD B,CHORD_QUEUE
    CALL StopNotes
    Others:
    LD B,BASS_QUEUE
    CALL StopNotes
    LD B,DRUM_QUEUE
    CALL StopNotes
    RST ReturnOk
.endproc

;; Counts a clock of the rhythm, and puts the step's events in the queues when it is time: R-call $11.
;; Out: A = the step before the call, or $FF if the rhythm doesn't run
.proc ClockRhythm
    LD IX,[MidbPointer]
    LD IY,[WorkPointer]
    LD A,[IX+Midb::RHYTHM_STATE]
    AND RHYTHM_RUNS
    CP RHYTHM_RUNS
    JR NZ,NotRunning
    LD A,[IY+Work::RHYTHM_STEP]
    PUSH AF
    DEC [IY+Work::RHYTHM_CLOCKS]
    JR Z,PlayStep
    ReturnStep:
    POP AF
    Return:
    OR A
    RET
    NotRunning:
    LD A,$FF
    JR Return
    PlayStep:
    LD A,[IX+Midb::RHYTHM_TEMPO]
    LD [IY+Work::RHYTHM_CLOCKS],A
    LD A,[IX+Midb::RHYTHM_PATTERN]

    ; Read the step of the chords and the bass.
    LD HL,[ChannelsPointer]
    LD DE,Midb::RHYTHM_TABLES+PatternTables::CHORDS-Midb::CHANNELS
    ADD HL,DE
    RLCA
    AND $FE
    LD E,A
    RST FetchField
    EX DE,HL
    LD A,[IY+Work::RHYTHM_STEP]
    RST AddToPointer
    LD A,[HL]
    LD B,A
    PUSH BC
    LD A,[IX+Midb::RHYTHM_PARTS]
    AND PART_CHORDS|PART_CHORD_RHYTHM
    CP PART_CHORDS|PART_CHORD_RHYTHM
    CALL Z,PlayChordStep
    POP BC
    LD A,[IX+Midb::RHYTHM_PARTS]
    AND PART_BASS
    CALL NZ,PlayBassStep

    ; Read the step of the percussion.
    LD A,[IX+Midb::RHYTHM_PATTERN]
    LD HL,[ChannelsPointer]
    LD DE,Midb::RHYTHM_TABLES+PatternTables::DRUMS-Midb::CHANNELS
    ADD HL,DE
    RLCA
    AND $FE
    LD E,A
    RST FetchField
    EX DE,HL
    LD A,[IY+Work::RHYTHM_STEP]
    RST AddToPointer
    LD A,[HL]
    LD B,A
    LD A,[IX+Midb::RHYTHM_PARTS]
    AND PART_DRUMS
    CALL NZ,PlayDrumStep
    CALL CheckPatternEnd
    JR C,Again
    LD A,[IY+Work::RHYTHM_STEP]
    INC A
    LD [IY+Work::RHYTHM_STEP],A
    JR ReturnStep
    Again:
    LD [IY+Work::RHYTHM_STEP],0
    JR ReturnStep
.endproc

;; Puts a step's chord in the queue: first one that ends, then the chord if the pattern has it start.
;; In: B = the step; IX = the <Midb>; IY = the <Work>
.proc PlayChordStep
    LD A,B
    RLCA
    RET NC
    PUSH AF
    LD D,0
    CALL Put
    POP AF
    RLCA
    RET NC
    LD D,[IX+Midb::CHORD]
    SET 7,D
    Put:
    LD B,CHORD_QUEUE
    JP PutRhythmEvent
.endproc

;; Puts a step's bass note in the queue: first one that ends, then the note if the pattern has it start.
;; In: B = the step; IX = the <Midb>; IY = the <Work>
.proc PlayBassStep
    LD C,B
    RLC B
    RLC B
    RLC B
    RET NC
    PUSH BC
    LD D,0
    CALL Put
    POP BC
    RLC B
    RET NC
    LD A,[IX+Midb::CHORD]
    OR $80
    LD D,A

    ; The note's steps above the chord's note, in the second half of the table for a minor chord.
    LD A,C
    AND 7
    BIT 4,D
    JR Z,GotNote
    ADD A,8
    GotNote:
    PUSH DE
    LD HL,[ChannelsPointer]
    LD DE,Midb::RHYTHM_TABLES+PatternTables::BASS_NOTES-Midb::CHANNELS
    ADD HL,DE
    POP DE
    RST AddToPointer
    LD E,[HL]
    Put:
    LD B,BASS_QUEUE
    JP PutRhythmEvent
.endproc

;; Puts a step's percussion in the queue.
;; In: B = the step; IX = the <Midb>; IY = the <Work>
.proc PlayDrumStep
    LD D,B
    LD B,DRUM_QUEUE
    JP PutRhythmEvent
.endproc

;; Checks if a pattern ends with this step, by its <PatternTables::LENGTHS>.
;; In: IX = the <Midb>; IY = the <Work>
;; Out: carry = set if it does
;; Keeps: DE, HL
.proc CheckPatternEnd
    ; After a multiple of 12 steps, B is 8 for 12 steps, 7 for 24, and so on to 1 for 96.
    LD B,8
    LD A,[IY+Work::RHYTHM_STEP]
    Next12:
    SUB $0C
    CP $FF
    JR Z,CheckLength
    DJNZ Next12
    NotEnd:
    OR A
    RET
    CheckLength:
    LD A,[IX+Midb::RHYTHM_PATTERN]
    PUSH HL
    PUSH DE
    LD HL,[ChannelsPointer]
    LD DE,Midb::RHYTHM_TABLES-Midb::CHANNELS
    ADD HL,DE
    RST AddToPointer
    LD A,[HL]
    POP DE
    POP HL
    AND A
    JR Z,Try48
    CP 1
    JR Z,Try96
    LD A,6                              ; 36 steps
    CP B
    JR Z,End                            ; retrocore: ignore=never-taken -- B is what the loop above leaves
    LD A,2                              ; 84
    CP B
    JR Z,End                            ; retrocore: ignore=never-taken -- B is what the loop above leaves
    Try48:
    LD A,5                              ; 48
    CP B
    JR Z,End                            ; retrocore: ignore=never-taken -- B is what the loop above leaves
    Try96:
    LD A,1                              ; 96
    CP B
    JR Z,End                            ; retrocore: ignore=never-taken -- B is what the loop above leaves
    JR NotEnd
    End:
    SCF
    RET
.endproc

;; Puts an event in one of the accompaniment's queues. If it is full, all sound stops and the program is told.
;; In: B = the queue; DE = the event
;; Keeps: IX, IY
.proc PutRhythmEvent
    PUSH BC
    PUSH IX
    PUSH IY
    CALL PutEvent
    POP IY
    POP IX
    POP BC
    RET NC
    CALL DampAll
    LD A,B
    OR $10
    LD D,A
    JP CallErrorTrap
.endproc

;; Starts a rhythm that waits for a chord.
;; In: C = the chord, as in <Midb::CHORD>
.proc ChordStartsRhythm
    BIT 7,C
    RET Z
    LD A,Midb::RHYTHM_STATE
    LD HL,[MidbPointer]
    RST AddToPointer
    LD A,[HL]
    AND RHYTHM_STATE_MASK
    CP RHYTHM_ON_CHORD
    RET NZ
    LD [HL],RHYTHM_ON
    RET
.endproc

;; Starts a rhythm that waits for a key.
;; In: D = the key, with bit 7 set for one that goes down
.proc KeyStartsRhythm
    BIT 7,D
    RET Z
    LD A,Midb::RHYTHM_STATE
    LD HL,[MidbPointer]
    RST AddToPointer
    LD A,[HL]
    AND RHYTHM_STATE_MASK
    CP RHYTHM_ON_KEY
    RET NZ
    LD [HL],RHYTHM_ON
    RET
.endproc

;; Chooses the accompaniment's parts, and stops those that were not as <Work::PARTS> has them: R-call $13.
;; In: C = the parts, as in <Work::PARTS>, and bit 3 for chords in the pattern's rhythm
;; Out: A = 0, carry = clear
.proc SetParts
    LD A,Midb::RHYTHM_PARTS
    LD HL,[MidbPointer]
    RST AddToPointer
    LD [HL],C
    LD A,Work::PARTS
    LD HL,[WorkPointer]
    RST AddToPointer
    LD A,[HL]
    XOR C
    AND $0F
    LD C,A
    LD B,CHORD_QUEUE
    RRC C
    PUSH BC
    CALL C,StopNotes
    POP BC
    RRC C
    PUSH BC
    LD B,BASS_QUEUE
    CALL C,StopNotes
    POP BC
    RRC C
    PUSH BC
    LD B,DRUM_QUEUE
    CALL C,StopNotes
    POP BC
    LD B,CHORD_QUEUE
    RRC C
    CALL C,StopNotes
    RST ReturnOk
.endproc

;; Chooses the rhythm's pattern: R-call $14.
;; In: C = the pattern, 0 to 5
;; Out: A = 0, carry = clear
.proc SetPattern
    LD A,Midb::RHYTHM_PATTERN
    LD HL,[MidbPointer]
    RST AddToPointer
    LD [HL],C
    RST ReturnOk
.endproc
