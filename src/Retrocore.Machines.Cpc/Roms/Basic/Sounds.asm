; retrocore: style=strict

;; The statements and functions for the sound.

.scope Sounds continued

;; SOUND: puts a sound into the queues of its channels. If one is full, the statement starts again until there is room,
;; and events can come meanwhile.
.proc SoundStatement
    CALL Arguments::GetByte
    LD [Channels],A
.if MODEL = 464
    CALL Statements::Expect
    .byte ','
.else
    CALL Statements::ExpectComma
.endif
    CALL GetPeriod
    LD [Period],DE
    CALL Statements::SkipComma
    LD DE,20                            ; 0.2 seconds
    CALL C,Arguments::GetInteger
    LD [Duration],DE
    LD BC,VOLUMES<<8|DEFAULT_VOLUME
    CALL GetOption
    LD [Volume],A
    LD C,0                              ; no envelopes and no noise
    CALL GetOption
    LD [VolumeEnvelope],A
    CALL GetOption
    LD [ToneEnvelope],A
    LD B,32
    CALL GetOption
    LD [Noise],A
    CALL Statements::ExpectEnd
    PUSH HL
    LD HL,Channels
    CALL Sound::QueueSound
    POP HL
    RET C                               ; sent
    POP AF                              ; the caller's address
    JP Statements::Repeat
.endproc

;; Reads an argument that can be missing.
;; In: HL = the text; B = the argument's limit; C = its value if it is missing
;; Out: A = the argument; HL = the text after it
;; Keeps: BC
.proc GetOption
    CALL Statements::SkipComma
    LD A,C
    RET NC
    LD A,[HL]
    CP ','
    LD A,C
    RET Z
    ; Falls into GetByteBelow.
.endproc

;; Reads an argument that has to be below a limit.
;; In: HL = the text; B = the limit
;; Out: A = the argument; HL = the text after it
;; Keeps: BC
.proc GetByteBelow
    CALL Arguments::GetByte
    CP B
    RET C
.if MODEL = 464
    JR GetSigned::IsWrong
.else
    JR ImproperArgument
.endif
.endproc

;; RELEASE: starts channels that were on hold.
.proc Release
    LD B,8
    CALL GetByteBelow
    PUSH HL
    CALL Sound::ReleaseChannels
    POP HL
    RET
.endproc

;; SQ: gives the state of a channel's queue.
;; Keeps: BC, IY
.proc Sq
    CALL Values::GetInteger
    LD A,L
    OR A
    RRA
    JR C,IsChannel
    RRA
    JR C,IsChannel
    RRA
.if MODEL = 464
    JR NC,GetSigned::IsWrong
    IsChannel:
    OR H                                ; only one bit is set
    JR NZ,GetSigned::IsWrong
.else
    JR NC,ImproperArgument
    IsChannel:
    OR H                                ; only one bit is set
    JR NZ,ImproperArgument
.endif
    LD A,L
    CALL Sound::GetStatus
    JP Values::SetByte
.endproc

;; Reads a number of -128 to 127.
;; In: HL = the text
;; Out: DE = the number; HL = the text after it
;; Keeps: BC
.proc GetSigned
    CALL Arguments::GetInteger
    LD A,E
    ADD A,A
    SBC A,A
    CP D
    RET Z
.if MODEL = 464
    IsWrong:
    LD E,Error::IMPROPER_ARGUMENT
.endif
    ; Falls into ImproperArgument.
.endproc

.proc ImproperArgument
.if MODEL = 464
    JP Errors::Raise
.else
    JP Errors::RaiseImproperArgument
.endif
.endproc

;; ENV: sets a volume envelope.
.proc Env
    CALL Arguments::GetByteAboveZero
    CP ENVELOPES
.if MODEL = 464
    JR NC,GetSigned::IsWrong
.else
    JR NC,ImproperArgument
.endif
    PUSH AF
    LD DE,GetVolumeSection
    CALL GetSections
    POP AF
    PUSH HL
    LD HL,Envelope
    LD [HL],C
    CALL Sound::SetVolumeEnvelope
    POP HL
    RET
.endproc

;; Reads a section of ENV: steps, size and pause, or `=`, the sound chip's envelope and its period.
;; In: HL = the text
;; Out: C, E, D = the section's bytes; HL = the text after it
.proc GetVolumeSection
    LD A,[HL]
    CP Token::EQUAL
    JR NZ,HasSteps
    CALL Statements::GetNext
    LD B,16
    CALL GetByteBelow
    OR $80
    LD C,A
.if MODEL = 464
    CALL Statements::Expect
    .byte ','
.else
    CALL Statements::ExpectComma
.endif
    JP Arguments::GetAddress
    HasSteps:
    LD B,128
    CALL GetByteBelow
    JR GetToneSection::GetSizeAndPause
.endproc

;; ENT: sets a tone envelope. A negative number makes it repeat.
.proc Ent
    CALL GetSigned
    LD A,D
    OR A
    LD A,E
    JR Z,HasNumber
    CPL
    INC A
    HasNumber:
    LD E,A
    OR A
.if MODEL = 464
    JR Z,GetSigned::IsWrong
    CP ENVELOPES
    JR NC,GetSigned::IsWrong
.else
    JR Z,ImproperArgument
    CP ENVELOPES
    JR NC,ImproperArgument
.endif
    PUSH DE
    LD DE,GetToneSection
    CALL GetSections
    POP DE
    PUSH HL
    LD HL,Envelope
    LD A,D
    AND $80                             ; it repeats
    OR C
    LD [HL],A
    LD A,E
    CALL Sound::SetToneEnvelope
    POP HL
    RET
.endproc

;; Reads a section of ENT: steps, size and pause, or `=`, a period and a pause.
;; In: HL = the text
;; Out: C, E, D = the section's bytes; HL = the text after it
.proc GetToneSection
    LD A,[HL]
    CP Token::EQUAL
    JR NZ,HasSteps
    CALL Statements::GetNext
    CALL GetPeriod
    LD A,D
    ADD A,$F0
    LD C,A
    LD B,E
    JR GetPause
    HasSteps:
    LD B,240
    CALL GetByteBelow
    GetSizeAndPause:
    LD C,A
.if MODEL = 464
    CALL Statements::Expect
    .byte ','
.else
    CALL Statements::ExpectComma
.endif
    CALL GetSigned
    LD B,E
    GetPause:
.if MODEL = 464
    CALL Statements::Expect
    .byte ','
.else
    CALL Statements::ExpectComma
.endif
    CALL Arguments::GetByte
    LD D,A
    LD E,B
    RET
.endproc

;; Reads the sections of an envelope into <Envelope>.
;; In: HL = the text; DE = the routine that reads one
;; Out: C = how many there are
;; Keeps: DE, IX, IY
.proc GetSections
    LD BC,SECTIONS<<8
    Next:
    CALL Statements::SkipComma
    JR NC,IsDone
    PUSH DE
    PUSH BC
    CALL Helpers::JumpToDe
    LD A,C
    POP BC
    PUSH BC
    PUSH HL
    LD HL,Envelope+1
    LD B,0
    ADD HL,BC
    ADD HL,BC
    ADD HL,BC
    LD [HL],A
    INC HL
    LD [HL],E
    INC HL
    LD [HL],D
    POP HL
    POP BC
    INC C
    POP DE
    DJNZ Next
    IsDone:
    JP Statements::ExpectEnd
.endproc

;; Reads a period of 0 to 4095.
;; In: HL = the text
;; Out: DE = the period; HL = the text after it
;; Keeps: BC
.proc GetPeriod
    CALL Arguments::GetInteger
    LD A,D
    AND $F0
.if MODEL = 464
    JP NZ,GetSigned::IsWrong
.else
    JP NZ,ImproperArgument
.endif
    RET
.endproc

.endscope
