; retrocore: style=strict

;; What the monitor has the lower half of the ROM do when it starts: its memory, its settings and the driver's.

;; Takes the event buffer's room for the monitor.
;; Out: carry = set if it has less than 8K
;; Keeps: IX
.proc FindRecordMemory
    LD IY,[MidbPointer]
    LD L,[IY+Midb::EVENT_SIZE]
    LD H,[IY+Midb::EVENT_SIZE+1]
    LD DE,$2000
    OR A
    SBC HL,DE
    RET C
    LD HL,EventBuffer
    LD DE,EventBuffer+1
    LD BC,255
    LD [HL],0
    LDIR
    LD L,[IY+Midb::EVENT_BUFFER]
    LD H,[IY+Midb::EVENT_BUFFER+1]
    LD [EventBuffer],HL
    LD [RecordMemory],HL
    LD L,[IY+Midb::EVENT_SIZE]
    LD H,[IY+Midb::EVENT_SIZE+1]
    LD [EventBufferSize],HL
    LD [RecordMemorySize],HL
    LD L,[IY+Midb::USER_VOICES]
    LD H,[IY+Midb::USER_VOICES+1]
    LD [UserVoices],HL
    LD L,[IY+Midb::FACTORY_VOICES]
    LD H,[IY+Midb::FACTORY_VOICES+1]
    LD [FactoryVoicesPointer],HL
    OR A
    RET
.endproc

;; Gives the monitor's buffers their places in its memory, and the rest to the recorder.
.proc LayOutMonitor
    LD IX,MonitorSizes
    LD IY,SoloInstruments
    LD HL,[RecordMemorySize]
    PUSH HL
    LD HL,[RecordMemory]
    LD BC,2
    LD A,15
    NextBuffer:
    LD [IY],L
    LD [IY+1],H
    LD E,[IX]
    LD D,[IX+1]
    ADD HL,DE
    EX [SP],HL
    OR A
    SBC HL,DE
    EX [SP],HL
    ADD IX,BC
    ADD IY,BC
    DEC A
    JR NZ,NextBuffer

    ; Leave 256 bytes free.
    INC H
    LD [RecordMemory],HL
    POP HL
    DEC H
    LD [RecordMemorySize],HL
    RET
.endproc

;; The sizes of the buffers whose addresses start at <SoloInstruments>.
MonitorSizes:
    .word .sizeof(Idb), .sizeof(Idb)    ; the solo mode's instruments
    .word .sizeof(Idb), .sizeof(Idb)    ; the chords' and the bass's
    .word .sizeof(Idb), .sizeof(Idb)    ; the percussion's
    .word 512                           ; <MidiBuffers>
    .word 512                           ; <PatternBuffer>
    .word 32                            ; <TextBuffer>
    .word 32                            ; <ValueText>
    .word 16                            ; <KeyRing>
    .word 8                             ; <ShapeBuffer>
    .word 256                           ; <DirectoryNames>
    .word 128                           ; <DirectoryBlock>
    .word 128                           ; <RecordedKeys>

;; Gives the monitor's settings their first values.
.proc SetDefaults
    LD HL,FirstSettings
    LD DE,Settings
    LD BC,.sizeof(Setting)
    LDIR
    LD A,FIRST_SPLIT_KEY
    LD [SplitState],A
    LD A,0
    LD [FileChoices],A
    LD A,2
    LD [FileChoices+1],A
    LD A,1
    LD [Screen],A
    LD A,1
    LD [Options],A
    LD A,MODE_POLY|MODE_STOPPED
    LD [Modes],A
    RET
.endproc

;; The first <Settings>, a <Setting> structure.
FirstSettings:
    .byte 0
    .byte 6, 32, 6                      ; no transposition, no tuning, the tempo
    .byte 0                             ; the computer's clock
    .byte 0, 0, 0                       ; no oscillator
    .byte 12, 12, 9, 6, 5               ; the voices `EORGAN2` and their volume, balance and detune
    .byte 0, 0, 0, 0, 6                 ; the trigger, sustain and portamento
    .byte 1, 1                          ; the octaves
    .byte 0, 1, 1, 9                    ; the rhythm, the bass, the chord and their volume
    .byte 0, 0, 0                       ; no chord keys, no wait, the MIDI channel
    .byte 12, 12, 12, 12                ; the poly mode's voices
    .byte 9, 9, 9, 9                    ; their volumes
    .byte 0, 0, 5, 1, 1                 ; sustain, single, detune, octaves
    .byte 0, 16, 16, 16                 ; and MIDI channels: only the first voice has one

;; Starts the driver and gives it the accompaniment's instruments, with the percussion's voices and channels for solo
;; mode: 0 for the voice #1, 1 for #2, and from 3 on the accompaniment's. Channel 2 goes to instrument 2, which plays
;; nothing in this mode.
.proc SetUpAccompaniment
    CALL SetUpDriverEntry
    LD DE,[ChordInstrument]
    LD B,CHORD_INSTRUMENT
    LD A,SetupCall::DEFINE_INSTRUMENT
    RST CallSetup
    LD DE,[BassInstrument]
    LD B,BASS_INSTRUMENT
    LD A,SetupCall::DEFINE_INSTRUMENT
    RST CallSetup
    LD DE,[DrumInstruments]
    LD B,DRUM_INSTRUMENT
    LD A,SetupCall::DEFINE_INSTRUMENT
    RST CallSetup
    LD DE,[DrumInstruments+2]
    LD B,DRUM_INSTRUMENT+1
    LD A,SetupCall::DEFINE_INSTRUMENT
    RST CallSetup
    LD BC,DRUM_INSTRUMENT<<8|DRUM_VOICE
    LD A,SetupCall::GET_VOICE
    RST CallSetup
    LD BC,(DRUM_INSTRUMENT+1)<<8|DRUM_VOICE+1
    LD A,SetupCall::GET_VOICE
    RST CallSetup
    LD B,1
    LD DE,$8000                         ; the queue of the first
    LD A,SetupCall::LINK_INSTRUMENT
    RST CallSetup
    LD BC,$0128
    LD DE,$89AB
    LD A,SetupCall::ASSIGN_CHANNELS
    RST CallSetup
    RET
.endproc

;; Starts the driver in operating mode 2.0 and gives it four instruments, each with a queue of its own.
;;
;; The chords' and the bass's instruments serve as the poly mode's third and fourth.
.proc SetUpDriver
    LD DE,[MidbPointer]
    CALL Initialize20Entry
    LD C,1
    LD A,SetupCall::SET_PRIORITY
    RST CallSetup
    LD DE,[UserVoices]
    LD A,SetupCall::DEFINE_USER_VOICES
    RST CallSetup
    LD HL,[MidiBuffers]
    LD E,L
    LD D,H
    LD BC,256
    ADD HL,BC
    LD C,L
    LD B,H
    LD A,SetupCall::DEFINE_MIDI_BUFFERS
    RST CallSetup
    LD DE,[SoloInstruments]
    LD B,0
    LD A,SetupCall::DEFINE_INSTRUMENT
    RST CallSetup
    LD DE,[SoloInstruments+2]
    LD B,1
    LD A,SetupCall::DEFINE_INSTRUMENT
    RST CallSetup
    LD DE,[ChordInstrument]
    LD B,2
    LD A,SetupCall::DEFINE_INSTRUMENT
    RST CallSetup
    LD DE,[BassInstrument]
    LD B,3
    LD A,SetupCall::DEFINE_INSTRUMENT
    RST CallSetup
    LD B,0
    LD DE,$8000
    LD A,SetupCall::LINK_INSTRUMENT
    RST CallSetup
    LD B,1
    LD DE,$8100
    LD A,SetupCall::LINK_INSTRUMENT
    RST CallSetup
    LD B,2
    LD DE,$8200
    LD A,SetupCall::LINK_INSTRUMENT
    RST CallSetup
    LD B,3
    LD DE,$8300
    LD A,SetupCall::LINK_INSTRUMENT
    RST CallSetup
    LD B,0
    LD C,B
    LD D,B
    LD E,B
    LD A,SetupCall::ASSIGN_CHANNELS
    RST CallSetup
    RET
.endproc
