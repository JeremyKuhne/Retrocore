; retrocore: style=strict

;; Writing to the sound chip, a YM2151: its oscillator, clocks, pitches and levels.

;; Writes a register of the sound chip, without a wait before it.
;; In: C = the register; A = the value
;; Keeps: A, BC, DE, HL
.proc WriteSound
    DI
    PUSH AF
    LD A,C
    LD [SoundRegister],A
    POP AF
    LD [SoundData],A
    RET
.endproc

;; Turns a channel's operators on or off.
;; In: A = the channel in bits 0 to 2 and the operators in 3 to 6, for register 8
;; Keeps: A, B, DE, HL
.proc WriteKey
    LD C,Sound::KEY
    ;; Writes any register, then lets interrupts in as <EnableIn20> does.
    ;; In: C = the register; A = the value
    ;; Keeps: A, BC, DE, HL
    Register:
    DI
    PUSH BC
    LD B,A
    LD A,C
    LD [SoundRegister],A
    LD A,B
    LD [SoundData],A
    CALL EnableIn20
    LD A,B
    POP BC
    RET
.endproc

;; Loads the low frequency oscillator and the noise from the <Midb>: R-call $18.
;; Out: A = 0, carry = clear
.proc LoadLfo
    LD A,Midb::LFO_RATE
    LD HL,[MidbPointer]
    RST AddToPointer
    LD A,[HL]
    INC HL
    LD C,Sound::LFO_RATE
    CALL WriteSound
    LD A,[HL]
    INC HL
    AND $7F
    LD C,Sound::LFO_DEPTH               ; the tremolo's, with bit 7 clear
    CALL WriteSound
    LD A,[HL]
    INC HL
    OR $80                              ; the vibrato's, with bit 7 set
    CALL WriteSound
    LD A,[HL]
    INC HL
    AND $7F
    LD C,Sound::LFO_WAVE
    CALL WriteSound
    LD A,[HL]
    LD C,Sound::NOISE
    CALL WriteKey::Register
    RST ReturnOk
.endproc

;; Loads clock A of the sound chip from <Midb::CLOCK_A>.
.proc LoadClockA
    LD HL,[MidbPointer]
    LD E,Midb::CLOCK_A
    RST FetchField
    LD A,D
    LD C,Sound::CLOCK_A
    CALL WriteSound
    LD A,E
    RRCA                                ; the manual has the low two bits in bits 6 and 7, but these are 2 and 3
    RRCA
    AND 3
    INC C
    JR WriteKey::Register
.endproc

;; Loads clock B from the second byte of <Midb::CLOCK_B>.
.proc LoadClockB
    LD A,Midb::CLOCK_B+1
    LD HL,[MidbPointer]
    RST AddToPointer
    LD A,[HL]
    NOP
    NOP
    LD C,Sound::CLOCK_B
    JR WriteKey::Register
.endproc

;; Works the pitch of every channel with a key down out again, after a transposition, a bend or a step of portamento:
;; R-call $19.
;; Out: A = 0, carry = clear
.proc LoadPitches
    LD IX,[ChannelPointers]
    LD B,8
    NextChannel:
    BIT 6,[IX+Channel::KEY_DOWN]
    CALL NZ,LoadPitch
    LD DE,4                             ; the structures interleave
    ADD IX,DE
    DJNZ NextChannel
    RST ReturnOk
.endproc

;; Loads a channel's pitch: its own, its instrument's transposition and that of <Midb::TRANSPOSITION>.
;; In: IX = the <Channel>
;; Out: H = the sound chip's key code
.proc LoadPitch
    LD L,[IX+Channel::INSTRUMENT]
    LD H,[IX+Channel::INSTRUMENT+1]
    LD E,3
    RST FetchField
    LD L,[IX+Channel::PITCH]
    LD H,[IX+Channel::PITCH+1]
    CALL AddPitch
    PUSH HL
    LD HL,[MidbPointer]
    LD E,Midb::TRANSPOSITION
    RST FetchField
    POP HL
    CALL AddPitch
    EX DE,HL
    LD A,D
    CALL SemitoneToKey
    EX DE,HL
    LD H,A
    LD A,[IX+Channel::NUMBER]
    AND 7
    ADD A,Sound::KEY_CODE
    LD C,A
    ADD A,Sound::KEY_FRACTION-Sound::KEY_CODE
    LD E,A
    LD A,H
    CALL WriteSound
    LD A,L
    LD C,E
    CALL WriteKey::Register
    RET
.endproc

;; Loads the levels of every channel with a key down again, after a change of volume or brilliance, and those of the
;; percussion's two channels: R-call $1A.
;; Out: A = 0, carry = clear
.proc LoadLevels
    LD IX,[ChannelPointers]
    LD B,8
    LD DE,4
    NextChannel:
    BIT 6,[IX+Channel::KEY_DOWN]
    CALL NZ,ChangeLevels
    ADD IX,DE
    DJNZ NextChannel

    ; The percussion's channels change even while silent.
    LD HL,[WorkPointer]
    LD DE,Work::PARTS
    ADD HL,DE
    BIT 2,[HL]
    JR Z,Done
    LD IX,[ChannelPointers+12]
    CALL ChangeLevels
    LD IX,[ChannelPointers+14]
    CALL ChangeLevels
    Done:
    RST ReturnOk
.endproc

;; Loads a channel's levels with bit 7 of each set, of which a YM2151 takes no notice.
;; In: IX = the <Channel>
;; Out: IY = its <Idb>
.proc ChangeLevels
    LD HL,ChangeLevel
    JR LoadChannelLevels::SetRoutine
.endproc

;; Loads a channel's levels: each operator's own plus what the instrument's volume and brilliance add.
;;
;; <WriteLevel> is made a jump to the routine that writes one, <LoadLevel> here.
;; In: IX = the <Channel>
;; Out: IY = its <Idb>
.proc LoadChannelLevels
    LD HL,LoadLevel

    ; Make the jump, `JP` and the address.
    SetRoutine:
    LD A,$C3
    LD [WriteLevel],A
    LD [WriteLevel+1],HL

    ; The registers go in steps of 8 from one operator to the next.
    LD A,[IX+Channel::NUMBER]
    AND 7
    ADD A,Sound::LEVEL
    LD C,A
    LD L,[IX+Channel::INSTRUMENT]
    LD H,[IX+Channel::INSTRUMENT+1]
    PUSH HL
    POP IY
    LD A,[IX+Channel::LEVELS]
    ADD A,[IY+Idb::ATTENUATION]
    CALL WriteLevel
    LD A,[IX+Channel::LEVELS+2]
    ADD A,[IY+Idb::ATTENUATION+2]
    CALL WriteLevel
    LD A,[IX+Channel::LEVELS+1]
    ADD A,[IY+Idb::ATTENUATION+1]
    CALL WriteLevel
    LD A,[IX+Channel::LEVELS+3]
    ADD A,[IY+Idb::ATTENUATION+3]
    JP WriteLevel
.endproc

;; Writes an operator's level.
;; In: A = the level; C = the register; carry = set or negative = set for a level over 127, which is then 127
;; Out: C = the next operator's register
.proc LoadLevel
    JR C,TooSoft
    JP P,Load
    TooSoft:
    LD A,$7F
    Load:
    CALL WriteKey::Register
    LD A,C
    ADD A,8
    LD C,A
    RET
.endproc

;; Writes an operator's level with bit 7 set, as <LoadLevel> does without it.
;; In: A = the level; C = the register; carry = set or negative = set for a level over 127, which is then 127
;; Out: C = the next operator's register
.proc ChangeLevel
    JR C,TooSoft
    JP P,Load
    TooSoft:
    LD A,$7F
    Load:
    OR $80
    CALL WriteKey::Register
    LD A,C
    ADD A,8
    LD C,A
    RET
.endproc

;; Works out how much an operator's level changes along the keyboard: a value of <ScalingCurves> times the depth.
;; In: A = the pitch in semitones; C = the depth in bits 0 to 3; D and E are kept
;; Out: A = what to add to the attenuation, 0 to 29
;; Keeps: C, DE
.proc ScaleLevel
    LD B,C
    RRCA                                ; there is a value for every two semitones
    AND $3F
    RLC B                               ; bit 7 chooses the curve
    JR NC,GotCurve
    ADD A,$40
    GotCurve:
    LD HL,ScalingCurves
    RST AddToPointer

    ; Multiply the high half and the low half by the depth.
    LD A,[HL]
    PUSH AF
    LD H,C
    CALL Multiply
    LD B,A
    ;; Goes on with half of the work done: the value is on the stack, B is that half and C the factor. Nothing jumps
    ;; here.
    MultiplyBoth:
    POP AF
    LD H,C
    RLCA
    RLCA
    RLCA
    RLCA
    CALL Multiply
    RRCA
    RRCA
    RRCA
    RRCA
    AND $0F
    ADD A,B
    RRCA
    RRCA
    RRCA
    AND $1F
    RET
.endproc

;; The two curves of the level along the keyboard, 64 values each. The first attenuates the high notes, the second the
;; low ones.
ScalingCurves:
    .byte $00, $00, $00, $00, $00, $00, $00, $05, $0A, $0F, $14, $19, $1E, $22, $27, $2C
    .byte $31, $36, $3B, $40, $45, $4A, $4F, $54, $59, $5E, $62, $67, $6C, $71, $76, $7B
    .byte $80, $85, $8A, $8F, $94, $99, $9E, $A2, $A7, $AC, $B1, $B6, $BB, $C0, $C5, $CA
    .byte $CF, $D4, $D9, $DE, $E2, $E7, $EC, $F1, $F6, $FB, $FE, $FF, $FF, $FF, $FF, $FF
    .byte $FF, $E1, $FF, $FF, $FF, $FF, $FF, $FF, $FE, $FD, $FC, $FA, $F8, $F6, $F3, $F0
    .byte $EC, $E8, $E4, $DF, $DA, $D4, $CF, $C8, $C2, $BB, $B3, $AB, $A3, $9B, $92, $89
    .byte $7F, $75, $6C, $63, $5B, $53, $4B, $43, $3C, $36, $2F, $2A, $24, $1F, $1A, $16
    .byte $12, $0E, $0B, $08, $06, $04, $02, $01, $01, $01, $01, $00, $00, $00, $00, $00
