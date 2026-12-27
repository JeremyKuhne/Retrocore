; retrocore: style=strict

;; The sound pack: the queues of the three channels, and the envelopes that change a sound's volume and tone.
;;
;; A program puts sounds into a channel's queue, of four, with <Sound::QueueSound>. A sound block has these bytes:
;;
;; - The channels in bits 0 to 2, the channels to wait for in bits 3 to 5, bit 6 to hold the sound until
;;   <Sound::ReleaseChannels>, and bit 7 to stop all that is in the channels' queues first.
;; - The volume envelope's number, and the tone envelope's.
;; - The tone's period, two bytes, or 0 without a tone envelope for no tone.
;; - The noise's period, or 0 for no noise.
;; - The volume at the start.
;; - The length in hundredths of a second, two bytes; or 0 to go through the volume envelope once, or minus the
;;   number of times to go through it.
;;
;; A volume envelope is a number of sections and three bytes for each: the number of steps, 0 to 127, the size of a
;; step, and the pause after each in hundredths of a second. With 0 steps the size is the new volume. With bit 7 of the
;; number of steps set, its other bits are a shape for the sound chip's own envelope, and the two bytes its period.
;;
;; A tone envelope has sections of three bytes too, and bit 7 of their number is set to repeat it. 0 steps are the same
;; as 1. From $F0 on the number of steps, less $F0, is the high part of a new period, with the size as its low part.
;;
;; <Sound::CountPauses> counts the pauses in the interrupt. When one is up it kicks <Sound::SoundEvent>, whose
;; <Sound::ContinueSounds> does the next step. A channel has a <Channel> of variables.

.scope Sound continued

;; Sets the sound up: no channel sounds and all queues are empty.
;; Keeps: IX, IY
;; Also: SOUND_RESET (SOFT968)
.proc Initialize
.if MODEL = 464
    XOR A
    DI
    LD [ActiveChannels],A
    LD [HeldChannels],A
    LD HL,SoundEvent
.else
    LD HL,HeldChannels
    LD B,4                              ; with the variables after it, up to <EventIsBusy>
    NextByte:
    LD [HL],0
    INC HL
    DJNZ NextByte
.endif
    LD DE,ContinueSounds
    LD B,CLASS_ASYNCHRONOUS|CLASS_NEAR
    CALL Kernel::InitializeEvent
    LD A,MIXER_OFF
    LD [MixerBits],A
    LD HL,Channels
    LD BC,CHANNEL_SIZE-Channel::NOISE
    LD DE,1<<8|8                        ; the first channel's bit, and its noise's in the mixer
    XOR A
    NextChannel:
    LD [HL],A
    INC HL
    LD [HL],D
    INC HL
    LD [HL],E
    ADD HL,BC
    INC A
    EX DE,HL
    ADD HL,HL
    EX DE,HL
    CP CHANNELS
    JR NZ,NextChannel
    LD C,ALL_CHANNELS
    ; Falls into StopChannels.
.endproc

;; Stops channels and empties their queues.
;; In: C = the channels
;; Keeps: C, HL, IX, IY
.proc StopChannels
    PUSH IX
    PUSH HL
.if MODEL = 464
    LD HL,Channels-CHANNEL_SIZE
    LD B,C
    SkipChannel:
    LD DE,CHANNEL_SIZE
    ADD HL,DE
    NextToStop:
    SRL B
    JR NC,SkipChannel
    PUSH BC
    PUSH HL
    POP IX
    EX DE,HL
    CALL StopAndSilenceChannel
.else
    LD HL,EventIsBusy
    INC [HL]
    PUSH HL
    LD IX,Channels-CHANNEL_SIZE
    LD A,C
    NextToStop:
    CALL NextChannel
    PUSH AF
    PUSH BC
    CALL StopChannel
    CALL SilenceChannel
    PUSH IX
    POP DE
.endif
    INC DE
    INC DE
    INC DE
    LD L,E                              ; the channel's variables from <Channel::STATUS> on are 0
    LD H,D
    INC DE
    LD BC,CHANNEL_SIZE-Channel::STATUS-1
    LD [HL],0
    LDIR
    LD [IX+Channel::FREE],QUEUE_SIZE
    POP BC
.if MODEL = 464
    EX DE,HL
    INC B
    DJNZ NextToStop
.else
    POP AF
    JR NZ,NextToStop
    POP HL
    DEC [HL]
.endif
    POP HL
    POP IX
    RET
.endproc

;; Stops all sounds where they are.
;; Out: carry = set if there were some
;; Keeps: DE, IX, IY
;; Also: SOUND_HOLD (SOFT968)
.proc Hold
    LD HL,ActiveChannels
    DI
    LD A,[HL]
    LD [HL],0
    EI
    OR A
    RET Z
    DEC HL                              ; HL = <HeldChannels>
    LD [HL],A
    LD L,CHANNELS
    LD C,0
    NextVolume:
    LD A,PSG_AMPLITUDE_A-1
    ADD A,L
    CALL Machine::SetSoundRegister
    DEC L
    JR NZ,NextVolume
    SCF
    RET
.endproc

;; Lets the sounds that <Hold> has stopped go on.
;; Keeps: HL, IY
;; Also: SOUND_CONTINUE (SOFT968)
.proc Continue
.if MODEL = 464
    LD A,[HeldChannels]
    OR A
    RET Z
    LD IX,Channels-CHANNEL_SIZE
    LD DE,CHANNEL_SIZE
    NextVolume:
    ADD IX,DE
    SRL A
.else
    LD DE,HeldChannels
    LD A,[DE]
    OR A
    RET Z
    PUSH DE
    LD IX,Channels-CHANNEL_SIZE
    NextVolume:
    CALL NextChannel
.endif
    PUSH AF
    LD A,[IX+Channel::AMPLITUDE]
    CALL C,WriteVolume                  ; carry is still as it was
    POP AF
    JR NZ,NextVolume
.if MODEL = 464
    JP StartHeld
.else
    EX [SP],HL
    LD A,[HL]
    LD [HL],0
    INC HL
    LD [HL],A
    POP HL
    RET
.endif
.endproc

;; The sound's event: does the next step of all envelopes whose pause is up, and starts the next sound of a channel when
;; its sound is over.
;; Keeps: IX, IY
.proc ContinueSounds
    PUSH IX
.if MODEL = 464
    LD HL,EndedChannels
    PUSH HL
    XOR A
    LD [HL],A
    INC HL
    LD B,[HL]                           ; B = the channels that were held, for the time after
    PUSH BC
    INC HL
    OR [HL]
    JR Z,Update
.else
    LD A,[ActiveChannels]
    OR A
    JR Z,Done
    PUSH AF
.endif
    LD IX,Channels-CHANNEL_SIZE
    NextActive:
    LD BC,CHANNEL_SIZE
    SkipChannel:
    ADD IX,BC
    SRL A
    JR NC,SkipChannel
    PUSH AF
    LD A,[IX+Channel::TONE_STATE]
    RRA                                 ; bit 0 = is the pause up?
    CALL C,ContinueTone
    LD A,[IX+Channel::AMPLITUDE_STATE]
    RRA
    CALL C,ContinueVolume
    CALL C,StartNextSound               ; the sound is over
    POP AF
    JR NZ,NextActive
.if MODEL = 464
    Update:
    POP BC
    POP HL
    LD A,[HL]
    OR A
    JR Z,Done

    ; The channels that have started a sound are in <HeldChannels> now. They become active, and the ones that have
    ; ended and not started are silenced.
    LD C,A
    INC HL
    LD A,[HL]
    LD [HL],B
    XOR B
    LD B,A
    INC HL
    OR [HL]
    LD [HL],A
    LD A,B
    CPL
    AND C
.else
    ; The channels that have stopped are silenced.
    POP BC
    LD A,[ActiveChannels]
    CPL
    AND B
.endif

    JR Z,Done
    LD IX,Channels-CHANNEL_SIZE
    LD DE,CHANNEL_SIZE
    NextStopped:
    ADD IX,DE
    SRL A
    PUSH AF
.if MODEL = 464
    CALL C,StopAndSilenceChannel
.else
    CALL C,SilenceChannel
.endif
    POP AF
    JR NZ,NextStopped
    Done:
    XOR A
    LD [EventIsBusy],A
    POP IX
    RET
.endproc

;; Counts the pauses of the envelopes, for the interrupt: at every third one, 100 times a second. If one is up it kicks
;; <SoundEvent>.
;; Keeps: IX, IY
.proc CountPauses
    LD HL,ActiveChannels
    LD A,[HL]
    OR A
    RET Z
    INC HL
    DEC [HL]
    RET NZ
.if MODEL != 464
    LD B,A
.endif
    INC [HL]
    INC HL
    LD A,[HL]
    OR A
    RET NZ                              ; the event isn't done yet: once more at the next interrupt
    DEC HL
    LD [HL],TICK_INTERRUPTS
.if MODEL = 464
    DEC HL
    LD B,[HL]
.endif
    LD HL,Channels-CHANNEL_SIZE+Channel::TONE_PAUSE
    LD DE,CHANNEL_SIZE
    XOR A
    SkipChannel:
    ADD HL,DE
    SRL B
    JR NC,SkipChannel
    DEC [HL]
    JR NZ,CountAmplitude
    DEC HL
    RLC [HL]                            ; <PAUSED> becomes 1, and carry is set; 0 stays 0
    ADC A,D
    INC HL
    CountAmplitude:
    INC HL
    DEC [HL]
    JR NZ,Counted
    INC HL
    RLC [HL]
    ADC A,D
    DEC HL
    Counted:
    DEC HL
    INC B
    DJNZ SkipChannel
    OR A
    RET Z
    LD HL,EventIsBusy
    LD [HL],A
    INC HL                              ; HL = <SoundEvent>
    JP Kernel::KickEvent
.endproc

;; Puts a sound into the queues of its channels, if all of them have space, and starts it in the channels that do
;; nothing.
;; In: HL = the sound block
;; Out: carry = set if it is in the queues, or if it has no channels
;; Keeps: IY
;; Also: SOUND_QUEUE (SOFT968)
.proc QueueSound
    CALL Continue                       ; a held sound goes on
    LD A,[HL]
    AND ALL_CHANNELS
    SCF
    RET Z
    LD C,A
    OR [HL]
    CALL M,StopChannels                 ; it empties the queues first
    LD B,C
    LD IX,Channels-CHANNEL_SIZE
    LD DE,CHANNEL_SIZE
    XOR A
    NextToTest:
    ADD IX,DE
    SRL B
    JR NC,NextToTest
    LD [IX+Channel::EVENT+1],D          ; no event when the queue has space
    CP [IX+Channel::FREE]               ; A gets $FF if a queue is full
    CCF
    SBC A,A
    INC B
    DJNZ NextToTest
    OR A
    RET NZ

    ; The status byte for the queue: the channels to wait for, which are all the sound's own too, and the hold bit.
    LD B,C
    LD A,[HL]
    RRA
    RRA
    RRA
    OR B
    AND $0F
    LD C,A
.if MODEL != 464
    PUSH HL
    LD HL,EventIsBusy
    INC [HL]
    EX [SP],HL
.endif
    INC HL
    LD IX,Channels-CHANNEL_SIZE
    NextToFill:
    LD DE,CHANNEL_SIZE
    SkipChannel:
    ADD IX,DE
    SRL B
    JR NC,SkipChannel
    PUSH HL
    PUSH BC
    LD A,[IX+Channel::NEXT_FREE]
    INC [IX+Channel::NEXT_FREE]
    DEC [IX+Channel::FREE]
    EX DE,HL
    CALL GetQueueEntry
    PUSH HL
    EX DE,HL
    LD A,[IX+Channel::BIT]              ; without the channel itself
    CPL
    AND C
    LD [DE],A
    INC DE
    LD A,[HL]
    INC HL
    ADD A,A                             ; the volume envelope is the high half, and the tone envelope the low one
    ADD A,A
    ADD A,A
    ADD A,A
    LD B,A
    LD A,[HL]
    INC HL
    AND $0F
    OR B
    LD [DE],A
    INC DE
    LD BC,6
    LDIR
    POP HL
.if MODEL = 464
    DI
.endif
    LD A,[IX+Channel::SOUNDS]           ; is it the first one, in a channel that does nothing?
    INC [IX+Channel::SOUNDS]
    OR [IX+Channel::STATUS]
.if MODEL = 464
    EI
.endif
    CALL Z,StartSound
    POP BC
    POP HL
    INC B
    DJNZ NextToFill
.if MODEL = 464
    ; Falls into StartHeld.
.else
    EX [SP],HL
    DEC [HL]
    POP HL
    SCF
    RET
.endif
.endproc

.if MODEL = 464

;; Makes the channels of <HeldChannels> active.
;; Out: carry = set
;; Keeps: C, DE, HL, IX, IY
.proc StartHeld
    PUSH HL
    LD HL,HeldChannels
    LD A,[HL]
    OR A
    JR Z,Done
    LD [HL],0
    DI
    INC HL
    LD B,[HL]
    OR B
    LD [HL],A
    LD A,B
    OR A
    JR NZ,Enable
    INC HL
    LD [HL],TICK_INTERRUPTS
    INC HL
    LD [HL],A                           ; A = 0: the event isn't busy
    Enable:
    EI
    Done:
    POP HL
    SCF
    RET
.endproc

.endif

;; Gets the address of a sound in a channel's queue.
;; In: A = its number, of which bits 0 and 1 count; IX = the <Channel>
;; Out: HL = the address
;; Keeps: BC, DE, IX, IY
.proc GetQueueEntry
    AND QUEUE_SIZE-1
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,Channel::QUEUE
    PUSH IX
    POP HL
    ADD A,L
    LD L,A
    ADC A,H
    SUB L
    LD H,A
    RET
.endproc

;; Lets the sounds that wait with the hold bit go on.
;; In: A = the channels
;; Keeps: IY
;; Also: SOUND_RELEASE (SOFT968)
.proc ReleaseChannels
    LD L,A
    CALL Continue
    LD A,L
    AND ALL_CHANNELS
    RET Z
.if MODEL = 464
    LD IX,Channels-CHANNEL_SIZE
    NextChannel:
    LD DE,CHANNEL_SIZE
    SkipChannel:
    ADD IX,DE
    SRL A
    JR NC,SkipChannel
.else
    LD HL,EventIsBusy
    INC [HL]
    PUSH HL
    LD IX,Channels-CHANNEL_SIZE
    NextChannel:
    CALL Sound::NextChannel
.endif
    PUSH AF
    BIT HELD_BIT,[IX+Channel::STATUS]
    CALL NZ,StartQueuedSound
    POP AF
    JR NZ,NextChannel
.if MODEL = 464
    JR StartHeld
.else
    POP HL
    DEC [HL]
    RET
.endif
.endproc

;; Gets the state of a channel, and turns its event off.
;; In: A = the channel's bit
;; Out: A = the free places in the queue in bits 0 to 2; the channels that it waits for in bits 3 to 5; bit 6 = 1 if it
;;   is held, and bit 7 = 1 if it sounds
;; Keeps: BC, IX, IY
;; Also: SOUND_CHECK (SOFT968)
.proc GetStatus
    AND ALL_CHANNELS
    RET Z
    LD HL,Channels-CHANNEL_SIZE+Channel::STATUS
    LD DE,CHANNEL_SIZE
    SkipChannel:
    ADD HL,DE
    RRA
    JR NC,SkipChannel
    DI
    LD A,[HL]
    ADD A,A
    ADD A,A
    ADD A,A
    LD DE,Channel::FREE-Channel::STATUS
    ADD HL,DE
    OR [HL]
    INC HL
    INC HL
    LD [HL],0
    EI
    RET
.endproc

;; Sets the event that is kicked when a channel's queue has space, or kicks it now if it has.
;; In: A = the channel's bit; HL = the event block
;; Keeps: IX, IY
;; Also: SOUND_ARM_EVENT (SOFT968)
.proc ArmEvent
    AND ALL_CHANNELS
    RET Z
    EX DE,HL
    LD HL,Channels-CHANNEL_SIZE+Channel::FREE
    LD BC,CHANNEL_SIZE
    SkipChannel:
    ADD HL,BC
    RRA
    JR NC,SkipChannel
    XOR A
    DI
    CP [HL]
.if MODEL != 464
    JR NZ,Store                         ; there is space: no event later
    LD A,D
    Store:
.endif
    INC HL
    LD [HL],E
    INC HL
.if MODEL = 464
    JR NZ,KickNow
    LD [HL],D
    EI
    RET
    KickNow:
    LD [HL],A
    EI
.else
    LD [HL],A
    EI
    RET Z
.endif
    EX DE,HL
    JP Kernel::KickEvent
.endproc

.if MODEL != 464

;; Goes to the next one of some channels.
;; In: IX = the <Channel> of the last one, or the address <CHANNEL_SIZE> before the first; A = the channels that are
;;   left, with the one after IX's in bit 0
;; Out: IX = the next one's <Channel>; A = the channels after it; carry = set; zero = set if there are none after it
;; Keeps: BC, HL, IY
.proc NextChannel
    LD DE,CHANNEL_SIZE
    Skip:
    ADD IX,DE
    SRL A
    RET C
    JR Skip
.endproc

.endif

;; Starts the next sound in a channel's queue, or stops the channel if there is none.
;; In: IX = the <Channel>
;; Keeps: IX, IY
.proc StartNextSound
    LD A,[IX+Channel::SOUNDS]
    OR A
.if MODEL = 464
    JP Z,StopAndSilenceChannel
    LD A,[IX+Channel::BIT]
    LD HL,EndedChannels
    OR [HL]
    LD [HL],A
.else
    JR Z,StopChannel
.endif
    ; Falls into StartQueuedSound.
.endproc

;; Starts the next sound in a channel's queue, unless it has to wait.
;; In: IX = the <Channel>
;; Keeps: IX, IY
.proc StartQueuedSound
    LD A,[IX+Channel::NEXT_SOUND]
    CALL GetQueueEntry
    ; Falls into StartSound.
.endproc

;; Starts a sound, unless it has to wait.
;; In: IX = the <Channel>; HL = the sound in its queue
;; Keeps: IX, IY
.proc StartSound
    LD A,[HL]
    OR A
    JR Z,Start
    BIT HELD_BIT,A
    JR NZ,Hold
    PUSH HL
    LD [HL],0
    CALL MeetChannels
    POP HL
.if MODEL = 464
    RET NC
.else
    JR NC,StopChannel                   ; the other channels aren't there yet
.endif
    Start:
    LD [IX+Channel::STATUS],SOUNDING
    INC HL
    LD A,[HL]
    AND $F0
    PUSH AF
    XOR [HL]
    LD E,A
    INC HL
    LD C,[HL]
    INC HL
    LD D,[HL]
    INC HL
    OR D
    OR C                                ; A = the tone envelope or a part of the period: 0 for no tone
    JR Z,ToneDone
    PUSH HL
    CALL StartTone
    LD D,[IX+Channel::BIT]              ; the tone's bit in the mixer
    POP HL
    ToneDone:
    LD C,[HL]                           ; C = the noise's period; E = the volume
    INC HL
    LD E,[HL]
    INC HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    POP AF
    CALL StartVolume                    ; A = 16 times the volume envelope's number
.if MODEL = 464
    LD HL,HeldChannels
    LD A,[IX+Channel::BIT]
    OR [HL]
    LD [HL],A
.else
    LD HL,ActiveChannels
    LD B,[IX+Channel::BIT]
    LD A,[HL]
    OR B
    LD [HL],A
    XOR B
    JR NZ,Started                       ; other channels sound
    INC HL
    LD [HL],TICK_INTERRUPTS
.endif

    ; The sound leaves the queue. If somebody waits for that, their event is kicked.
.if MODEL != 464
    Started:
.endif
    INC [IX+Channel::NEXT_SOUND]
    DEC [IX+Channel::SOUNDS]
    INC [IX+Channel::FREE]
.if MODEL = 464
    DI
    LD A,[IX+Channel::EVENT+1]
    LD [IX+Channel::EVENT+1],0
    EI
.else
    LD A,[IX+Channel::EVENT+1]
    LD [IX+Channel::EVENT+1],0
.endif
    OR A
    RET Z
    LD H,A
    LD L,[IX+Channel::EVENT]
    JP Kernel::KickEvent
    Hold:
    RES HELD_BIT,[HL]
    LD [IX+Channel::STATUS],1<<HELD_BIT
.if MODEL = 464
    RET
.endif
    ; Falls into StopChannel on a 664 and a 6128.
.endproc

.if MODEL != 464

;; Takes a channel out of the active ones.
;; In: IX = the <Channel>
;; Keeps: BC, DE, IX, IY
.proc StopChannel
    LD HL,ActiveChannels
    LD A,[IX+Channel::BIT]
    CPL
    AND [HL]
    LD [HL],A
    RET
.endproc

.endif

;; Sees if the channels that a sound waits for are there, and starts their sounds if so. Otherwise the channel waits.
;; In: A = the channels to wait for, one or both of the others; IX = the <Channel>
;; Out: carry = set if they were all there
;; Keeps: IX, IY
.proc MeetChannels
    PUSH IX
    LD B,A
    LD C,[IX+Channel::BIT]
    LD IX,Channels                      ; the first one of them
    BIT 0,A
    JR NZ,TestFirst
    LD IX,Channels+CHANNEL_SIZE
    BIT 1,A
    JR NZ,TestFirst
    LD IX,Channels+2*CHANNEL_SIZE
    TestFirst:
.if MODEL = 464
    DI
.endif
    LD A,[IX+Channel::STATUS]
    AND C
    JR Z,Wait                           ; it doesn't wait for this one
    LD A,B
    CP [IX+Channel::BIT]                ; the only one?
    JR Z,StartFirst
    PUSH IX
    LD IX,Channels+2*CHANNEL_SIZE       ; the second one
    BIT 2,A
    JR NZ,TestSecond
    LD IX,Channels+CHANNEL_SIZE
    TestSecond:
    LD A,[IX+Channel::STATUS]
    AND C
    JR Z,WaitForSecond
.if MODEL = 464
    EI
.endif
    CALL StartQueuedSound
    POP IX
    StartFirst:
.if MODEL = 464
    LD [IX+Channel::STATUS],0           ; it doesn't wait any more
    EI
.endif
    CALL StartQueuedSound
    POP IX
    SCF
    RET
    WaitForSecond:
    POP HL
    Wait:
    POP IX
    LD [IX+Channel::STATUS],B
.if MODEL = 464
    EI
.endif
    OR A
    RET
.endproc

;; Starts a sound's volume, noise and length.
;; In: IX = the <Channel>; A = 16 times the volume envelope's number; C = the noise's period, or 0; D = the channel's
;;   bit for a tone, or 0; E = the volume; HL = the length
;; Keeps: IX, IY
.proc StartVolume
    SET VOLUME_IS_NEW_BIT,E
    LD [IX+Channel::AMPLITUDE],E
    LD E,A
    LD A,L
    OR H
    JR NZ,StoreDuration
    DEC HL                              ; once through the envelope
    StoreDuration:
    LD [IX+Channel::DURATION],L
    LD [IX+Channel::DURATION+1],H
    LD A,C
    OR A
    JR Z,SetMixer
    LD A,PSG_NOISE
    CALL Machine::SetSoundRegister
    LD A,[IX+Channel::NOISE]
    SetMixer:
    OR D
    CALL Sound::SetMixer
    LD A,E
    OR A
    JR Z,NoEnvelope
    LD HL,VolumeEnvelopes-ENVELOPE_SIZE
    LD D,0
    ADD HL,DE
    LD A,[HL]
    OR A
    JR NZ,StoreEnvelope                 ; an envelope without sections is as none
    NoEnvelope:
    LD HL,FlatEnvelope
    StoreEnvelope:
    LD [IX+Channel::ENVELOPE],L
    LD [IX+Channel::ENVELOPE+1],H
    CALL StartVolumeSections
    JR ContinueVolume::Next
.endproc

;; The volume envelope of a sound that has none, and of one whose envelope is over: the volume stays, and goes on
;; staying. But at a sound's start the 464 doubles it.
FlatEnvelope:
    .byte 1, 1, 0, 200

;; Does the next step of a channel's volume envelope.
;; In: IX = the <Channel>
;; Out: carry = set if the sound is over
;; Keeps: IX, IY
.proc ContinueVolume
    LD L,[IX+Channel::POSITION]
    LD H,[IX+Channel::POSITION+1]
    LD E,[IX+Channel::STEPS]
    Next:
    LD A,E
    CP SOUND_IS_OVER
    JR Z,Over
    ADD A,A
    LD A,[HL]                           ; A = the step's size
    INC HL
    JR C,HardwareEnvelope               ; the sound chip's own envelope
    JR Z,Set                            ; no steps: the size is the new volume
    DEC E
.if MODEL = 464
    OR A
    JR NZ,Add

    ; The first time the volume is set even when the size is 0. As A has it then, it is doubled.
    OR [IX+Channel::AMPLITUDE]
    JP P,CountDuration
    Add:
    ADD A,[IX+Channel::AMPLITUDE]
.else
    LD C,[IX+Channel::AMPLITUDE]
    OR A
    JR NZ,Add
    BIT 7,C
    JR Z,CountDuration
    Add:
    ADD A,C
.endif
    Set:
    AND $0F
    CALL SetVolume

    ; The pause is taken from the sound's length, unless that counts the times to go through the envelope.
    CountDuration:
    LD C,[HL]
    LD A,[IX+Channel::DURATION+1]
    LD B,A
    ADD A,A
    JR C,StoreSteps
    XOR A
    SUB C
    ADD A,[IX+Channel::DURATION]
    JR C,StoreLow
    DEC B                               ; C is the whole pause, or 256 for 0
    JP P,StoreHigh
    LD C,[IX+Channel::DURATION]         ; the sound is over before the pause: only what is left
    XOR A
    LD B,A
    StoreHigh:
    LD [IX+Channel::DURATION+1],B
    StoreLow:
    LD [IX+Channel::DURATION],A
    OR B
    JR NZ,StoreSteps
    LD E,SOUND_IS_OVER
    StoreSteps:
    LD A,E
    OR A
    CALL Z,NextVolumeSection
    LD [IX+Channel::STEPS],E
    DI
    LD [IX+Channel::AMPLITUDE_PAUSE],C
    LD [IX+Channel::AMPLITUDE_STATE],PAUSED
    EI
    OR A
    RET

    ; The sound chip's own envelope starts, and the next section with it.
    HardwareEnvelope:
    LD D,A
    LD C,E
    LD A,PSG_SHAPE
    CALL Machine::SetSoundRegister
    LD C,D
    LD A,PSG_ENVELOPE
    CALL Machine::SetSoundRegister
    LD C,[HL]
    LD A,PSG_ENVELOPE+1
    CALL Machine::SetSoundRegister
    LD A,PSG_USE_ENVELOPE
    CALL SetVolume
    CALL NextVolumeSection
    LD A,E
    INC A
    JR NZ,Next
    LD HL,FlatEnvelope
    CALL StartVolumeSections
    JR Next
    Over:
    XOR A
    LD [IX+Channel::STATUS],A
    LD [IX+Channel::AMPLITUDE_STATE],A
    LD [IX+Channel::TONE_STATE],A
    SCF
    RET
.endproc

;; Goes on in a volume envelope, to the next section when the steps of one are done.
;; In: IX = the <Channel>; HL = the last byte of the section
;; Out: E = the section's number of steps, or <SOUND_IS_OVER>
;; Keeps: BC, D, IX, IY
.proc NextVolumeSection
    DEC [IX+Channel::SECTIONS]
    JR NZ,StartVolumeSections::Store
    LD A,[IX+Channel::DURATION+1]
    ADD A,A
    LD HL,FlatEnvelope
    JR NC,StartVolumeSections           ; the length isn't over: the volume stays

    ; Once more through the envelope, or that was the last time.
    INC [IX+Channel::DURATION]
    JR NZ,Repeat
    INC [IX+Channel::DURATION+1]
    LD E,SOUND_IS_OVER
    RET Z
    Repeat:
    LD L,[IX+Channel::ENVELOPE]
    LD H,[IX+Channel::ENVELOPE+1]
    ; Falls into StartVolumeSections.
.endproc

;; Starts a volume envelope.
;; In: IX = the <Channel>; HL = the envelope
;; Out: E = the first section's number of steps
;; Keeps: BC, D, IX, IY
.proc StartVolumeSections
    LD A,[HL]
    LD [IX+Channel::SECTIONS],A
    Store:
    INC HL
    LD E,[HL]
    INC HL
    LD [IX+Channel::POSITION],L
    LD [IX+Channel::POSITION+1],H
    RET
.endproc

;; Sets a channel's volume.
;; In: IX = the <Channel>; A = the volume
;; Keeps: DE, HL, IX, IY
.proc SetVolume
    LD [IX+Channel::AMPLITUDE],A
    ; Falls into WriteVolume.
.endproc

;; Gives a volume to the sound chip.
;; In: IX = the <Channel>; A = the volume
;; Keeps: DE, HL, IX, IY
.proc WriteVolume
    LD C,A
    LD A,[IX]
    ADD A,PSG_AMPLITUDE_A
    JP Machine::SetSoundRegister
.endproc

.if MODEL = 464

;; Takes a channel out of the active ones, and turns its tone and noise off.
;; In: IX = the <Channel>
;; Keeps: DE, IX, IY
.proc StopAndSilenceChannel
    LD A,[IX+Channel::BIT]
    CPL
    LD HL,ActiveChannels
    DI
    AND [HL]
    LD [HL],A
    EI
    XOR A
    ; Falls into SetMixer.
.endproc

.endif

.if MODEL != 464

;; Turns a channel's tone and noise off.
;; In: IX = the <Channel>
;; Keeps: DE, IX, IY
.proc SilenceChannel
    XOR A
    ; Falls into SetMixer.
.endproc

.endif

;; Sets if a channel has its tone and its noise.
;; In: IX = the <Channel>; A = <Channel::BIT> for the tone and <Channel::NOISE> for the noise, or both, or 0
;; Keeps: DE, IX, IY
.proc SetMixer
    LD B,A
    LD A,[IX+Channel::BIT]
    OR [IX+Channel::NOISE]
    LD HL,MixerBits
    DI
    OR [HL]
    XOR B                               ; a 0 turns something on
    CP [HL]
    LD [HL],A
    EI
    JR NZ,Write
    LD A,B
    OR A
    RET NZ
    Write:
    XOR A                               ; no volume while it changes
    CALL WriteVolume
    DI
    LD C,[HL]
    LD A,PSG_MIXER
    JP Machine::SetSoundRegister
.endproc

;; Starts a sound's tone.
;; In: IX = the <Channel>; DE = the period's high byte and the tone envelope's number; C = the period's low byte
;; Keeps: IX, IY
.proc StartTone
    CALL SetPeriod
    LD A,E
    CALL GetToneEnvelope
    RET NC
    LD A,[HL]
    AND <~REPEATS                       ; the number of sections
    RET Z
    LD [IX+Channel::TONE_ENVELOPE],L
    LD [IX+Channel::TONE_ENVELOPE+1],H
    CALL NextToneSection
    JR ContinueTone::Next
.endproc

;; Does the next step of a channel's tone envelope.
;; In: IX = the <Channel>
;; Keeps: IX, IY
.proc ContinueTone
    LD L,[IX+Channel::TONE_POSITION]
    LD H,[IX+Channel::TONE_POSITION+1]
    LD E,[IX+Channel::TONE_STEPS]
    Next:
    LD C,[HL]
    INC HL
    LD A,E
    SUB SETS_PERIOD
    JR C,Change
    LD E,0                              ; the only step
    JR Set
    Change:
    DEC E
    LD A,C                              ; DC = the step's size, with its sign
    ADD A,A
    SBC A,A
    LD D,A
    LD A,[IX+Channel::PERIOD]
    ADD A,C
    LD C,A
    LD A,[IX+Channel::PERIOD+1]
    ADC A,D
    Set:
    LD D,A                              ; the period's high byte
    CALL SetPeriod
    LD C,[HL]
    LD A,E
    OR A
    JR NZ,StoreSteps
    LD A,[IX+Channel::TONE_SECTIONS]
    DEC A
    JR NZ,NextSection
    LD L,[IX+Channel::TONE_ENVELOPE]
    LD H,[IX+Channel::TONE_ENVELOPE+1]
    LD A,[HL]
    ADD A,REPEATS
    JR C,NextSection
    LD [IX+Channel::TONE_STATE],0
    RET
    NextSection:
    CALL NextToneSection
    StoreSteps:
    LD [IX+Channel::TONE_STEPS],E
    DI
    LD [IX+Channel::TONE_PAUSE],C
    LD [IX+Channel::TONE_STATE],PAUSED
    EI
    RET
.endproc

;; Goes to a tone envelope's next section.
;; In: IX = the <Channel>; A = the sections that are left; HL = the byte before the section
;; Out: E = its number of steps, at least 1; HL = the address of the size
;; Keeps: BC, D, IX, IY
.proc NextToneSection
    LD [IX+Channel::TONE_SECTIONS],A
    INC HL
    LD E,[HL]
    INC HL
    LD [IX+Channel::TONE_POSITION],L
    LD [IX+Channel::TONE_POSITION+1],H
    LD A,E
    OR A
    RET NZ
    INC E
    RET
.endproc

;; Sets the period of a channel's tone.
;; In: IX = the <Channel>; D = the high byte; C = the low byte
;; Keeps: DE, HL, IX, IY
.proc SetPeriod
    LD A,[IX]
    ADD A,A
    PUSH AF
    LD [IX+Channel::PERIOD],C
    CALL Machine::SetSoundRegister
    POP AF
    INC A
    LD C,D
    LD [IX+Channel::PERIOD+1],C
    JP Machine::SetSoundRegister
.endproc

;; Sets a volume envelope.
;; In: A = its number, 1 to 15; HL = its 16 bytes
;; Out: carry = set if there is such an envelope
;; Keeps: IX, IY
;; Also: SOUND_AMPL_ENVELOPE (SOFT968)
.proc SetVolumeEnvelope
    LD DE,VolumeEnvelopes-ENVELOPE_SIZE
    JR CopyEnvelope
.endproc

;; Sets a tone envelope.
;; In: A = its number, 1 to 15; HL = its 16 bytes
;; Out: carry = set if there is such an envelope
;; Keeps: IX, IY
;; Also: SOUND_TONE_ENVELOPE (SOFT968)
.proc SetToneEnvelope
    LD DE,ToneEnvelopes-ENVELOPE_SIZE
    ; Falls into CopyEnvelope.
.endproc

;; Sets an envelope.
;; In: A = its number; HL = its 16 bytes; DE = the table, less one envelope
;; Out: carry = set if there is such an envelope
;; Keeps: IX, IY
.proc CopyEnvelope
    EX DE,HL
    CALL GetEnvelope
    EX DE,HL
    RET NC
    LDIR
    RET
.endproc

;; Gets the address of a volume envelope.
;; In: A = its number, 1 to 15
;; Out: carry = set if there is such an envelope, and HL = its address; BC = its size
;; Keeps: DE, IX, IY
;; Also: SOUND_A_ADDRESS (SOFT968)
.proc GetVolumeEnvelope
    LD HL,VolumeEnvelopes-ENVELOPE_SIZE
    JR GetEnvelope
.endproc

;; Gets the address of a tone envelope.
;; In: A = its number, 1 to 15
;; Out: carry = set if there is such an envelope, and HL = its address; BC = its size
;; Keeps: DE, IX, IY
;; Also: SOUND_T_ADDRESS (SOFT968)
.proc GetToneEnvelope
    LD HL,ToneEnvelopes-ENVELOPE_SIZE
    ; Falls into GetEnvelope.
.endproc

;; Gets the address of an envelope.
;; In: A = its number; HL = the table, less one envelope
;; Out: carry = set if there is such an envelope, and HL = its address; BC = its size
;; Keeps: DE, IX, IY
.proc GetEnvelope
    OR A
    RET Z
    CP ENVELOPES+1
    RET NC
    LD BC,ENVELOPE_SIZE
.if MODEL = 464
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,L
    LD L,A
    ADC A,H
    SUB L
    LD H,A
.else
    Next:
    ADD HL,BC
    DEC A
    JR NZ,Next
.endif
    SCF
    RET
.endproc

.if MODEL = 464

    .res 12, $C7                        ; not used

.endif

.endscope
