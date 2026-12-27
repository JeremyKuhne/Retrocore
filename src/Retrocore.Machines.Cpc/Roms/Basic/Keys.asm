; retrocore: style=strict

;; The statements and functions for the keyboard, and SPEED.

.scope Keys

;; INKEY: gives -1 if a key isn't down, and otherwise 0, with 32 for SHIFT and 128 for CTRL added.
;; Keeps: B, IY
.proc Inkey
    CALL Values::GetInteger
    LD DE,KEYS
    CALL Helpers::CompareDe
    JR NC,Joy::IsWrong
    LD A,L
    CALL Keyboard::TestKey
    LD HL,-1 & $FFFF
    JR Z,SetResult
    LD L,C
    LD H,0
    SetResult:
    JP Values::SetInteger
.endproc

;; JOY: gives the state of a joystick.
;; Keeps: BC, IY
.proc Joy
    CALL Keyboard::GetJoysticks
    EX DE,HL
    CALL Values::GetInteger
    LD A,H
    OR L
    JR Z,HasState
    LD D,E
    DEC HL
    HasState:
    LD A,H
    OR L
    LD A,D
    JP Z,Values::SetByte
    IsWrong:
.if MODEL = 464
    JP Sounds::GetSigned::IsWrong
.else
    JP Errors::RaiseImproperArgument
.endif
.endproc

;; KEY: gives an expansion string to a key's code; KEY DEF sets what a key gives.
.proc Key
    CP Token::DEF
    JR Z,KeyDef
.if MODEL = 464
    LD A,32
    CALL Sounds::GetByteBelow           ; which takes its limit in B, not in A: 32 has no effect
    PUSH AF
    CALL Statements::Expect
    .byte ','
.else
    CALL Arguments::GetByte
    PUSH AF
    CALL Statements::ExpectComma
.endif
    CALL Arguments::GetString
    LD C,B
    POP AF
    LD B,A
    PUSH HL
    EX DE,HL
    CALL Keyboard::SetExpansion
    POP HL
    JR NC,Joy::IsWrong
    RET
.endproc

.proc KeyDef
    CALL Statements::GetNext
.if MODEL = 464
    CALL Arguments::GetByte
    LD C,A
    CP KEYS
    JR NC,Joy::IsWrong
    CALL Statements::Expect
    .byte ','
.else
    LD B,KEYS
    CALL Sounds::GetByteBelow
    LD C,A
    CALL Statements::ExpectComma
.endif
    LD B,2
    CALL Sounds::GetByteBelow
    RRA
    SBC A,A                             ; $FF if the key repeats
    LD B,A
    PUSH BC
    PUSH HL
    LD A,C
    CALL Keyboard::SetRepeat
    POP HL
    POP BC
    LD DE,Keyboard::SetNormalKey
    CALL SetKey
    LD DE,Keyboard::SetShiftedKey
    CALL SetKey
    LD DE,Keyboard::SetControlKey
    ; Falls into SetKey.
.endproc

;; Sets one of a key's codes if the statement has it.
;; In: HL = the text; C = the key; DE = the firmware's routine
;; Out: HL = the text after it
.proc SetKey
    CALL Statements::SkipComma
    RET NC
    PUSH DE
    CALL Arguments::GetByte
    LD B,A
    EX [SP],HL
    LD A,C
    CALL Helpers::JumpToHl
    POP HL
    RET
.endproc

;; SPEED INK, SPEED KEY and SPEED WRITE: set the times of flashing inks and repeating keys, and the tape's speed.
.proc Speed
.if MODEL != 464
    CP Token::WRITE
    JR Z,SpeedWrite
.endif
    CP Token::KEY
    LD BC,Keyboard::SetDelay
    JR Z,SetTwo
    CP Token::INK
    LD BC,Screen::SetFlashing
.if MODEL = 464
    JR Z,SetTwo
    CP Token::WRITE
    JR Z,SpeedWrite
    LD E,Error::SYNTAX
    JP Errors::Raise
.else
    JP NZ,Errors::RaiseSyntaxError
.endif
    SetTwo:
    PUSH BC
    CALL Statements::GetNext
    CALL Arguments::GetByteAboveZero
    LD C,A
.if MODEL = 464
    CALL Statements::Expect
    .byte ','
.else
    CALL Statements::ExpectComma
.endif
    CALL Arguments::GetByteAboveZero
    LD E,A
    LD D,C
    POP BC
    EX DE,HL                            ; H = the first number and L = the second
    CALL Helpers::JumpToBc
    EX DE,HL
    RET
.endproc

.proc SpeedWrite
    CALL Statements::GetNext
    LD B,2
    CALL Sounds::GetByteBelow
    PUSH HL
    LD HL,TAPE_FAST                     ; microseconds for half a zero bit
    DEC A
    LD A,50
    JR Z,Set
    ADD HL,HL
    RRCA
    Set:
    CALL Cassette::SetSpeed
    POP HL
    RET
.endproc

.endscope
