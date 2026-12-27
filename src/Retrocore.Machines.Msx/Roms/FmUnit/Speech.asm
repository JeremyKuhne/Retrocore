; retrocore: style=strict

;; Speech, which the manual calls CSM voicing (composite sinusoidal modeling): four tones that follow a voice's loudest
;; frequencies. Clock A starts all four again at the voice's pitch, by itself in the sound chip's speech mode, and clock
;; B ends a frame.
;;
;; The data are patterns, each a byte with bit 7 set in the last one, the time of its frames for clock B, and frames.
;; A frame has the pitch for clock A, whose first byte has bit 7 set in the pattern's last frame, then four levels and
;; four key codes.

;; Loads the next frame's tones when clock A runs out, or ends the speech when the last frame has been read, whose tones
;; aren't loaded.
;; In: IX = the <Midb>; IY = the <Speech>
.proc LoadFrame
    LD A,$9F
    LD C,Sound::TIMERS
    CALL WriteSound
    LD A,[IY+Speech::FLAGS]
    AND SPEECH_LAST_FRAME|SPEECH_LAST_PATTERN
    CP SPEECH_LAST_FRAME|SPEECH_LAST_PATTERN
    JP Z,Speak::End
    BIT 7,[IY+Speech::FRAME_READY]
    RET Z
    LD HL,[FileBlockPointer]
    LD BC,4<<8|Sound::LEVEL
    NextLevel:
    LD A,[HL]
    INC HL
    CALL WriteSound
    INC C
    DJNZ NextLevel
    LD BC,4<<8|Sound::KEY_CODE
    NextKey:
    LD A,[HL]
    INC HL
    CALL WriteSound
    INC C
    DJNZ NextKey
    LD [IY+Speech::FRAME_READY],0
    RET
.endproc

;; Goes on to the next frame when clock B runs out.
;; In: IX = the <Midb>; IY = the <Speech>
.proc AdvanceSpeech
    LD A,$AF
    LD C,Sound::TIMERS
    CALL WriteSound
    LD A,[IY+Speech::FLAGS]
    RLCA
    JR NC,Frame
    RLCA
    RET C
    CALL ReadPattern
    LD A,[SpeechFrameTime]
    NOP
    NOP
    LD C,Sound::CLOCK_B
    CALL WriteSound
    Frame:
    CALL ReadFrame
    LD [IY+Speech::FRAME_READY],$80
    LD HL,[SpeechPitch]
    LD A,H
    LD C,Sound::CLOCK_A
    CALL WriteSound
    LD A,L
    INC C
    JP WriteSound
.endproc

;; Takes every interrupt while the driver speaks, through <Midb::INTERRUPT_VECTOR>.
.proc SpeechInterrupt
    PUSH AF
    PUSH BC
    PUSH DE
    PUSH HL
    IN A,[VdpControl]                   ; ends the video chip's
    LD A,[SoundData]
    RRCA
    CALL C,LoadFrame
    LD A,[SoundData]
    AND 2
    CALL NZ,AdvanceSpeech
    POP HL
    POP DE
    POP BC
    POP AF
    EI
    RET
.endproc

;; Speaks: S-call $28. The channels must be <SPEECH_INSTRUMENT>'s.
;; In: DE = the address of the data
;; Out: A = 0, carry = clear
.proc Speak
    LD IX,[MidbPointer]
    LD IY,[FileBlockPointer]
    LD [SpeechPointer],DE
    SET SPEECH_MODE_BIT,[IX+Midb::LFO_WAVE]
    CALL LoadLfo

    ; Silence all operators and channels.
    LD A,$7F
    LD BC,32<<8|Sound::LEVEL
    NextLevel:
    CALL WriteSound
    INC C
    DJNZ NextLevel
    XOR A
    LD BC,8<<8|Sound::KEY
    NextChannel:
    CALL WriteSound
    INC A
    DJNZ NextChannel

    ; Take all interrupts, with the driver's own priority.
    CALL SuspendMidi
    LD [IY+Speech::FLAGS],$80
    LD L,[IX+Midb::INTERRUPT_VECTOR]
    LD H,[IX+Midb::INTERRUPT_VECTOR+1]
    PUSH HL
    LD HL,SpeechInterrupt
    LD [IX+Midb::INTERRUPT_VECTOR],L
    LD [IX+Midb::INTERRUPT_VECTOR+1],H
    LD A,[ClockPriority]
    PUSH AF
    LD C,0
    CALL SetPriority

    ; <LoadFrame> jumps to the end with this stack when the speech is over.
    LD [SavedStack],SP
    CALL AdvanceSpeech
    CALL LoadFrame
    LD A,$BF
    LD C,Sound::TIMERS
    CALL WriteSound
    EI
    Wait:
    JR Wait
    End:
    XOR A
    DI
    LD SP,[SavedStack]
    POP AF
    LD C,A
    CALL SetPriority
    POP HL
    LD [IX+Midb::INTERRUPT_VECTOR],L
    LD [IX+Midb::INTERRUPT_VECTOR+1],H
    PUSH AF
    CALL EndSpeechMode
    CALL ResumeMidi
    DI
    POP AF
    RET
.endproc

;; Puts the sound chip back into its normal mode.
;; In: IX = the <Midb>
.proc EndSpeechMode
    LD A,[IX+Midb::TIMER_CONTROL]
    OR $33
    LD C,Sound::TIMERS
    CALL WriteSound
    RES 6,[IX+Midb::LFO_WAVE]
    JP LoadLfo
.endproc

;; Reads the next frame.
;; In: IY = the <Speech>, at <FileBlockPointer> too
;; Keeps: IX, IY
.proc ReadFrame
    LD HL,[SpeechPointer]
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD C,E
    LD [SpeechPitch],DE
    LD DE,[FileBlockPointer]
    LD B,8                              ; the levels and the keys
    NextByte:
    LD A,[HL]
    INC HL
    AND $7F
    EX DE,HL
    LD [HL],A
    INC HL
    EX DE,HL
    DJNZ NextByte
    BIT 7,C
    JR Z,Done
    SET 7,[IY+Speech::FLAGS]
    Done:
    LD [SpeechPointer],HL
    RET
.endproc

;; Reads the start of a pattern.
;; In: IY = the <Speech>
;; Keeps: BC, DE, IX, IY
.proc ReadPattern
    LD [IY+Speech::FLAGS],0
    LD HL,[SpeechPointer]
    LD A,[HL]
    INC HL
    AND $80
    JR Z,ReadTime
    SET 6,[IY+Speech::FLAGS]
    ReadTime:
    LD A,[HL]
    INC HL
    LD [SpeechFrameTime],A
    LD [SpeechPointer],HL
    RET
.endproc
