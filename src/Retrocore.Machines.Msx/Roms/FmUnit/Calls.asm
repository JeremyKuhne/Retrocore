; retrocore: style=strict

;; The driver's calls, how it starts, and what keeps interrupts from disturbing them.
;;
;; A call with a number finds its routine in a table. In operating mode 2.0 interrupts stay on, and <BusyFlags> keep a
;; call out while another that would clash is at work: the R-call then does nothing, and the others return an error, but
;; the F-call and the M-call are never kept out. In the other modes interrupts are off during a call, but for the K-call
;; and the P-call.

;; The routines of the <RealtimeCall> values.
RealtimeCalls:
    .word Damp, StopNotes, PutEvent, TakeEvent
    .word SetChord, ChangeChord, UnusedCall, UnusedCall
    .word StartRecording, ClockRecording, StopRecording, StartPlayback
    .word ClockPlayback, StopPlayback, RecordEvent, UnusedCall
    .word StartRhythm, ClockRhythm, StopRhythm, SetParts
    .word SetPattern, UnusedCall, UnusedCall, UnusedCall
    .word LoadLfo, LoadPitches, LoadLevels, StartNote
    .word UnusedCall, StopNote, Glide, UnusedCall
    .word SendMidi, SendMidiByte, UnusedCall, UnusedCall
    .word UnusedCall, UnusedCall, UnusedCall, UnusedCall

;; The routines of the <KeyboardCall> values.
KeyboardCalls:
    .word LinkKeyboard, ScanKeyboard, ReadKeys, UnusedCall
    .word UnusedCall, UnusedCall, UnusedCall, UnusedCall

;; The routines of the <SetupCall> values.
SetupCalls:
    .word DefineInstrument, UnusedCall, DefineEventBuffer, DefineUserVoices
    .word ClearEventBuffer, DefineMidiBuffers, UnusedCall, UnusedCall
    .word Reset, AssignChannels, LinkInstrument, StopInstrument
    .word StartMidi, SetClocks, SetPriority, UnusedCall
    .word SetBrilliance, BendPitch, SetMode, SetVolume
    .word LoadVoice, GetVoice, PutVoice, SetOutputs
    .word SetSensitivity, UseVoice, UnusedCall, UnusedCall
    .word UnusedCall, UnusedCall, UnusedCall, UnusedCall
    .word UseFile, ReadVoices, WriteVoices, ReadEvents
    .word WriteEvents, UnusedCall, UnusedCall, UnusedCall
    .word Speak, UnusedCall, UnusedCall, UnusedCall
    .word UnusedCall, UnusedCall, UnusedCall, UnusedCall

;; The routines of the <FifoCall> values.
FifoCalls:
    .word ClearReceived, ClearSent, ClearErrors, SendMidiByte
    .word UnusedCall, UnusedCall, UnusedCall, UnusedCall

;; Does nothing, for the numbers without a call.
;; Out: A = 0, carry = clear
.proc UnusedCall
    RST ReturnOk
.endproc

;; Runs a call's routine, with interrupts on in operating mode 2.0. The registers and the flags are as the routine
;; leaves them, but interrupts are off.
;; In: HL = the routine
;; Keeps: IX, IY
.proc RunCall
    CALL EnableIn20
    ;; The same without a change of the interrupts before it.
    KeepIndexes:
    PUSH IX
    PUSH IY
    CALL JumpToHl
    POP IY
    POP IX
    DI
    RET
.endproc

;; Ends the driver's work: clears its storage, and stops the clocks and MIDI's interrupts.
.proc StopDriver
    DI
    LD DE,[MidbPointer]
    CALL StartDriver
    LD C,0
    CALL LoadClocks
    DI
    IM 1
    RET
.endproc

;; Starts the driver in operating mode 2.0.
;; In: DE = the address of the driver's storage, a <Storage>
;; Out: A = 0, carry = clear
.proc StartDriver20
    DI
    CALL StartDriver
    IM 2
    LD A,1
    LD [DriverMode],A
    RST ReturnOk
.endproc

;; Starts the driver in operating mode 1.0, with its storage where the SFG-01's is.
;; Out: A = 0, carry = clear
.proc StartDriver10
    LD DE,$EC00
.endproc

;; Starts the driver: clears its storage, stops all sound and sets everything to what it is at first.
;; In: DE = the address of the driver's storage, a <Storage>
;; Out: A = 0, carry = clear
.proc StartDriver
    DI
    CALL LayOutStorage

    ; No MIDI buffers.
    LD BC,0
    LD DE,0
    CALL DefineMidiBuffers
    CALL StartMidi

    ; A loop that does nothing.
    LD BC,$0800
    LD A,$10
    NextNothing:
    NOP
    NOP
    NOP
    INC C
    DJNZ NextNothing
    LD C,$FF
    LD A,Midb::BRILLIANCE
    LD HL,[MidbPointer]
    RST AddToPointer
    LD [HL],C

    ; Number the channels.
    LD HL,[ChannelPointers]
    LD DE,Channel::NUMBER
    ADD HL,DE
    LD DE,4
    LD B,8
    XOR A
    NextChannel:
    LD [HL],A
    INC A
    ADD HL,DE
    DJNZ NextChannel
    LD C,0
    CALL Reset

    ; IX still points to the last queue, so the test uses some of the channels' storage, which is free yet.
    CALL TestCartridge
    LD DE,FactoryVoices
    LD A,Midb::FACTORY_VOICES
    LD HL,[MidbPointer]
    CALL StoreField
    CALL CopyRhythmTables
    RST ReturnOk
.endproc

;; Fills in the addresses of the driver's storage and clears it.
;; In: DE = its address
.proc LayOutStorage
    PUSH DE
    LD HL,InterruptVectors
    LD DE,InterruptVectors+1
    LD BC,127
    LD [HL],0
    LDIR
    LD HL,OPCODE_RET<<8|OPCODE_POP_HL   ; BASIC's `PLAY` returns to its caller's caller
    LD [HookPlayStatement],HL
    LD A,0
    LD [MusicPlaying],A
    POP DE
    LD [MidbPointer],DE
    LD HL,Midb::INSTRUMENTS
    ADD HL,DE
    LD [InstrumentsPointer],HL
    LD HL,Midb::CHANNELS
    ADD HL,DE
    LD [ChannelsPointer],HL
    LD HL,Storage::SPARE
    ADD HL,DE
    LD [SparePointer],HL
    LD HL,Storage::WORK
    ADD HL,DE
    LD [WorkPointer],HL

    ; The rest is after the <Work>.
    EX DE,HL
    LD HL,Storage::QUEUE_TABLE-Storage::WORK
    ADD HL,DE
    LD [QueuesPointer],HL
    LD HL,Storage::FILE_BLOCK-Storage::WORK
    ADD HL,DE
    LD [FileBlockPointer],HL
    LD DE,Storage::SLOT_WORK-Storage::FILE_BLOCK
    ADD HL,DE
    LD [SlotWorkPointer],HL
    LD HL,[MidbPointer]
    LD E,L
    LD D,H
    INC DE
    LD BC,.sizeof(Storage)-1
    LD [HL],0
    LDIR

    ; Make the table of the queues, and that of the channels.
    LD IX,[QueuesPointer]
    LD HL,[WorkPointer]
    LD DE,Storage::QUEUES-Storage::WORK
    ADD HL,DE
    LD DE,.sizeof(EventQueue)
    LD B,QUEUES
    NextQueue:
    LD [IX],L
    LD [IX+1],H
    ADD HL,DE
    INC IX
    INC IX
    DJNZ NextQueue
    LD IX,ChannelPointers
    LD HL,[WorkPointer]
    LD DE,Storage::CHANNELS-Storage::WORK
    ADD HL,DE
    LD DE,4                             ; the structures interleave
    LD B,8
    NextChannel:
    LD [IX],L
    LD [IX+1],H
    ADD HL,DE
    INC IX
    INC IX
    DJNZ NextChannel
    RET
.endproc

;; Stops everything and sets the clocks: S-call $08, which the manual doesn't have.
;; In: C = 1 to get ready to speak, with all channels for <SPEECH_INSTRUMENT>; 2 for clock B alone; else both clocks
;; Out: A = 0, carry = clear
.proc Reset
    PUSH BC
    CALL StopPlayback
    CALL StopRecording
    CALL StopRhythm
    LD B,0
    LD C,B
    LD D,$80
    CALL LinkKeyboard
    LD DE,$8000                         ; the middle of both clocks' range
    LD A,Midb::CLOCK_A
    LD HL,[MidbPointer]
    CALL StoreField
    LD A,Midb::CLOCK_B
    LD HL,[MidbPointer]
    CALL StoreField
    CALL LoadClockA
    CALL LoadClockB
    CALL Damp
    LD DE,ALL_QUEUES
    CALL Play
    CALL LoadLfo
    POP BC
    LD A,Midb::START_MODE
    LD HL,[MidbPointer]
    RST AddToPointer
    LD [HL],C
    LD A,C
    CP 1
    JR Z,ForSpeech
    CP 2
    JR Z,StartClocks
    LD A,CLOCKS_ON
    StartClocks:
    LD C,A
    CALL LoadClocks
    RST ReturnOk
    ForSpeech:
    LD A,CLOCKS_ON
    CALL LoadClocks
    LD B,A
    LD A,SPEECH_INSTRUMENT
    CALL FindInstrument
    JR C,Done
    LD B,SPEECH_INSTRUMENT<<4|SPEECH_INSTRUMENT ; two channels in each byte
    LD C,B
    LD D,B
    LD E,B
    CALL AssignChannels
    LD B,SPEECH_INSTRUMENT
    LD C,SPEECH_VOICE
    CALL GetVoice
    LD B,SPEECH_INSTRUMENT
    CALL LoadVoice
    Done:
    RST ReturnOk
.endproc

;; Chooses the clocks that interrupt: S-call $0D.
;; In: C = bit 0 for clock A, 1 for clock B
;; Out: A = 0, carry = clear
.proc SetClocks
    DI
    CALL LoadClocks
    CALL EnableIn20
    RST ReturnOk
.endproc

;; Writes the sound chip's register for the clocks, which starts both.
;; In: C = the clocks that interrupt, as <SetClocks> takes them
.proc LoadClocks
    LD A,C
    RLCA
    RLCA
    AND %1100
    LD HL,[MidbPointer]
    LD DE,Midb::TIMER_CONTROL
    ADD HL,DE
    LD [HL],A
    OR TIMERS_START|TIMERS_CLEAR
    LD C,Sound::TIMERS
    JP WriteSound
.endproc

;; Chooses which clock's interrupt is served first in operating mode 2.0: S-call $0E.
;; In: C = 0 for clock A, 1 for clock B
;; Out: A = 0, carry = clear
.proc SetPriority
    LD A,C
    LD [ClockPriority],A
    RST ReturnOk
.endproc

;; Does one of the <RealtimeCall> routines: the R-call.
;;
;; A call that comes while the channels are locked or during another returns with no error, but does nothing.
;; In: A = the call; the rest as the routine takes it
;; Out: BC = lost
;; Keeps: IX, IY
.proc Realtime
    CP RealtimeCall::COUNT
    JP NC,ReturnOk::Clear
    LD H,A
    CALL HoldInterrupts
    PUSH AF
    LD A,[BusyFlags]
    AND CHANNELS_BUSY|REALTIME_BUSY
    JR NZ,Busy
    LD A,H
    LD HL,BusyFlags
    SET REALTIME_BUSY_BIT,[HL]
    PUSH DE
    ADD A,A
    LD HL,RealtimeCalls
    LD E,A
    RST FetchField
    EX DE,HL
    POP DE
    CALL RunCall
    LD HL,BusyFlags
    RES REALTIME_BUSY_BIT,[HL]
    Return:
    PUSH AF
    POP BC
    POP AF
    JP ReturnFromCall
    Busy:
    XOR A
    JR Return
.endproc

;; Does one of the <KeyboardCall> routines: the K-call.
;; In: A = the call; the rest as the routine takes it
;; Out: A = 0, or carry = set if another call is at work
;; Keeps: IX, IY
.proc Keyboard
    CP KeyboardCall::COUNT
    JP NC,ReturnOk::Clear
    LD H,A
    CALL HoldInterrupts
    PUSH AF
    LD A,[BusyFlags]
    AND CHANNELS_BUSY|REALTIME_BUSY|KEYBOARD_BUSY|SETUP_BUSY
    JR NZ,Busy
    LD A,H
    LD HL,BusyFlags
    SET KEYBOARD_BUSY_BIT,[HL]
    PUSH DE
    ADD A,A
    LD HL,KeyboardCalls
    LD E,A
    RST FetchField
    EX DE,HL
    POP DE
    POP AF
    CALL RunWithInterrupts
    LD HL,BusyFlags
    RES KEYBOARD_BUSY_BIT,[HL]
    RST ReturnOk
    Busy:
    POP AF
    CALL RestoreInterrupts
    XOR A
    SCF
    RET
.endproc

;; Runs a call's routine with interrupts as they were before the call.
;; In: HL = the routine; A = what <HoldInterrupts> gave
.proc RunWithInterrupts
    PUSH AF
    CALL RestoreInterrupts
    CALL RunCall::KeepIndexes
    POP AF
    JP RestoreInterrupts
.endproc

;; Plays the queues' notes with <Play>: the P-call.
;; In: DE = the queues, as <Play> takes them
;; Out: A = 0, or carry = set if another call is at work
;; Keeps: IX, IY
.proc PlayCall
    CALL HoldInterrupts
    PUSH AF
    LD A,[BusyFlags]
    AND CHANNELS_BUSY|REALTIME_BUSY|PLAY_BUSY|SETUP_BUSY
    JR NZ,Keyboard::Busy
    LD HL,BusyFlags
    SET PLAY_BUSY_BIT,[HL]
    POP AF
    LD HL,Play
    CALL RunWithInterrupts
    LD HL,BusyFlags
    RES PLAY_BUSY_BIT,[HL]
    RST ReturnOk
.endproc

;; Does one of the <SetupCall> routines: the S-call.
;; In: A = the call; the rest as the routine takes it
;; Out: A = 0, or carry = set for an error: A = 0 if another call is at work, else the routine's; C = as the routine
;;   leaves it; B = lost
;; Keeps: IX, IY
.proc Setup
    CP SetupCall::COUNT
    JP NC,ReturnOk::Clear
    LD H,A
    CALL HoldInterrupts
    PUSH AF
    LD A,[BusyFlags]
    AND BUSY_FOR_SETUP
    JR NZ,Busy
    LD A,H
    LD HL,BusyFlags
    SET SETUP_BUSY_BIT,[HL]
    PUSH DE
    ADD A,A
    LD HL,SetupCalls
    LD E,A
    RST FetchField
    EX DE,HL
    POP DE
    CALL RunCall
    LD HL,BusyFlags
    RES SETUP_BUSY_BIT,[HL]
    AND A
    JR Z,Return
    SCF
    Return:
    LD D,C
    PUSH AF
    POP BC
    POP AF
    CALL ReturnFromCall
    LD C,D
    RET
    Busy:
    XOR A
    SCF
    JR Return
.endproc

;; Does one of the <FifoCall> routines, in operating mode 2.0 only: the F-call.
;; In: A = the call; C = what the routine takes
.proc Fifo
    CP FifoCall::COUNT
    JP NC,ReturnOk::Clear
    LD H,A
    LD A,[DriverMode]
    RRCA
    JP NC,ReturnOk::Clear
    LD A,H
    PUSH DE
    ADD A,A
    LD HL,FifoCalls
    LD E,A
    RST FetchField
    EX DE,HL
    POP DE
    DI
    CALL JumpToHl
    EI
    RET
.endproc

;; Tells the program of an error through <Midb::ERROR_TRAP>.
;; In: D = the error
.proc CallErrorTrap
    PUSH DE
    LD HL,[MidbPointer]
    LD E,Midb::ERROR_TRAP
    RST FetchField
    EX DE,HL
    POP DE
    LD A,TRAP_ERROR
.endproc

;; Calls a program's trap, if it has one and isn't in one.
;; In: HL = the trap's address, or 0; A = what happened; C, DE = more about it
.proc CallTrap
    PUSH AF
    LD A,L
    OR H
    JR Z,Return
    CALL HoldInterrupts
    PUSH AF
    LD A,[BusyFlags]
    AND TRAP_BUSY
    JR NZ,InTrap
    LD A,[BusyFlags]
    SET TRAP_BUSY_BIT,A
    LD [BusyFlags],A
    POP AF
    LD B,A
    CALL EnableIn20
    POP AF
    PUSH BC
    CALL RunCall::KeepIndexes
    LD HL,BusyFlags
    RES TRAP_BUSY_BIT,[HL]
    POP AF
    JP RestoreInterrupts
    InTrap:
    POP AF
    CALL RestoreInterrupts
    Return:
    POP AF
    RET
.endproc

;; Stops all sound at once, as <Damp> does.
;; Keeps: BC, IX, IY
.proc DampAll
    PUSH BC
    PUSH IX
    PUSH IY
    CALL Damp
    POP IY
    POP IX
    POP BC
    RET
.endproc

;; Enables interrupts in operating mode 2.0.
;; Keeps: BC, DE, HL
.proc EnableIn20
    LD A,[DriverMode]
    RRCA
    RET NC
    EI
    RET
.endproc

;; Keeps the interrupts' work away from the channels: in operating mode 2.0 by <BusyFlags>, else by disabling
;; interrupts.
;; Out: A = what <UnlockChannels> takes
;; Keeps: BC, DE, HL
.proc LockChannels
    LD A,I
    DI
    PUSH AF
    LD A,[DriverMode]
    RRCA
    JR NC,InMode1
    POP AF
    LD A,[BusyFlags]
    SET CHANNELS_BUSY_BIT,A
    LD [BusyFlags],A
    EI
    RET
    InMode1:
    POP AF
    LD A,$FF
    RET PE
    XOR A
    RET
.endproc

;; Ends <LockChannels>.
;; In: A = what it gave
;; Keeps: BC, DE, HL
.proc UnlockChannels
    DI
    PUSH AF
    LD A,[DriverMode]
    RRCA
    JR NC,InMode1
    POP AF
    LD A,[BusyFlags]
    RES CHANNELS_BUSY_BIT,A
    LD [BusyFlags],A
    EI
    RET
    InMode1:
    POP AF
    RRCA
    RET NC
    EI
    RET
.endproc

;; Disables interrupts.
;; Out: A = $FF if they were enabled, or 0
;; Keeps: BC, DE, HL
.proc HoldInterrupts
    LD A,I
    DI
    LD A,$FF
    RET PE
    XOR A
    RET
.endproc

;; Enables interrupts if they were, and always in operating mode 2.0.
;; In: A = what <HoldInterrupts> gave
;; Keeps: BC, DE, HL
.proc RestoreInterrupts
    DI
    PUSH AF
    LD A,[DriverMode]
    RRCA
    JR NC,InMode1
    POP AF
    EI
    RET
    InMode1:
    POP AF
    RRCA
    RET NC
    EI
    RET
.endproc

;; Ends a call: gives its results back and restores interrupts as <RestoreInterrupts> does.
;; In: A = what <HoldInterrupts> gave; BC = the A and the flags to return
;; Out: A = the call's, carry = the call's
;; Keeps: DE, HL
.proc ReturnFromCall
    DI
    PUSH AF
    LD A,[DriverMode]
    RRCA
    JR NC,InMode1
    POP AF
    PUSH BC
    POP AF
    EI
    RET
    InMode1:
    POP AF
    PUSH BC
    RRCA
    JR NC,Disabled
    EI
    Disabled:
    POP AF
    RET
.endproc

;; Lets the MIDI bytes that wait go out and stops MIDI's interrupts, for a time with other interrupts.
;; Keeps: DE, HL
.proc SuspendMidi
    DI
    PUSH AF
    PUSH BC
    LD A,[DriverMode]
    BIT 0,A
    JR Z,LastByte

    ; No more bytes come in while the last ones go out.
    LD A,[MidiCommand]
    PUSH AF
    AND %1100111
    LD [MidiCommand],A
    LD [MidiControl],A
    WaitSent:
    EI
    NOP
    DI
    LD A,[SentRead]
    LD C,A
    LD A,[SentWritten]
    CP C
    JR NZ,WaitSent
    POP AF
    AND $FF^MIDI_SEND_INTERRUPT
    LD [MidiCommand],A
    LastByte:
    LD B,$5A
    WaitLast:
    DJNZ WaitLast
    LD A,MIDI_SEND_ON|MIDI_RECEIVE_ON
    LD [MidiControl],A
    IM 1
    POP BC
    POP AF
    RET
.endproc

;; Starts MIDI's interrupts again after <SuspendMidi>.
;; Keeps: DE, HL
.proc ResumeMidi
    DI
    PUSH AF
    CALL ClearReceived
    LD A,[MidiData]
    LD A,[MidiCommand]
    OR MIDI_CLEAR_ERRORS
    LD [MidiControl],A
    LD A,[DriverMode]
    RRCA
    JR NC,Done
    IM 2
    EI
    Done:
    POP AF
    RET
.endproc
