; retrocore: style=strict

;; Starting and stopping a note on a channel, and the arithmetic for its pitch and levels.

;; Starts a note on a channel: R-call $1B.
;; In: IX = the <Channel>; IY = its <Idb>; <PlayedKey>, <PlayedVelocity>, <PlayedPitch>
;; Out: A = 0, carry = clear
.proc StartNote
    LD [IX+Channel::KEY_DOWN],$40
    LD A,[PlayedKey]
    LD [IX+Channel::KEY],A
    LD A,[PlayedVelocity]
    LD [IX+Channel::VELOCITY],A
    LD HL,[PlayedPitch]
    LD [IX+Channel::PITCH],L
    LD [IX+Channel::PITCH+1],H
    CALL LoadPitch

    ; Leave the key code that sounds, with all transpositions, in <PlayedKey>.
    LD A,H
    LD [PlayedKey],A
    LD A,[PlayedVelocity]
    LD [LevelVelocity],A

    ; Find the four levels.
    LD C,[IY+Idb::SCALING]
    LD D,[IY+Idb::CARRIER]
    LD H,[IY+Idb::LEVELS]
    LD L,[IY+Idb::VELOCITY]
    CALL FindLevel
    LD [IX+Channel::LEVELS],A
    LD C,[IY+Idb::SCALING+1]
    LD D,[IY+Idb::CARRIER+1]
    LD H,[IY+Idb::LEVELS+1]
    LD L,[IY+Idb::VELOCITY+1]
    CALL FindLevel
    LD [IX+Channel::LEVELS+1],A
    LD C,[IY+Idb::SCALING+2]
    LD D,[IY+Idb::CARRIER+2]
    LD H,[IY+Idb::LEVELS+2]
    LD L,[IY+Idb::VELOCITY+2]
    CALL FindLevel
    LD [IX+Channel::LEVELS+2],A
    LD C,[IY+Idb::SCALING+3]
    LD D,[IY+Idb::CARRIER+3]
    LD H,[IY+Idb::LEVELS+3]
    LD L,[IY+Idb::VELOCITY+3]
    CALL FindLevel
    LD [IX+Channel::LEVELS+3],A
    ;; Only loads the levels, starts the oscillator again if the voice wants it, and turns the operators on.
    LoadAndTurnOn:
    CALL LoadChannelLevels
    BIT 7,[IY+Idb::LFO_SYNC]
    ;; Only starts the oscillator again if zero is clear, and turns the operators on.
    TurnOn:
    CALL NZ,RestartLfo
    LD A,[IX+Channel::NUMBER]
    CALL WriteKey
    RST ReturnOk
.endproc

;; Works out an operator's attenuation, but for the volume's and the brilliance's.
;;
;; An operator that is heard gets 16 more, and another 8, so that the velocity can make both louder: 128 changes
;; nothing, 255 takes up to 13 or 6 away, and 1 adds as much.
;; In: H = its level; C = its scaling; D = its <Idb::CARRIER>; L = its <Idb::VELOCITY>; <PlayedPitch>;
;;   <LevelVelocity>
;; Out: A = the attenuation, 0 to 127
.proc FindLevel
    LD E,$10
    BIT 7,D
    JR NZ,GotMiddle
    LD E,8
    GotMiddle:
    PUSH DE
    PUSH HL
    LD A,[PlayedPitch+1]
    CALL ScaleLevel
    POP HL
    ADD A,H
    JR C,TooSoft
    JP P,GotScaled
    TooSoft:
    LD A,$7F
    GotScaled:
    LD H,A
    POP DE
    PUSH HL

    ; Multiply how far the velocity is from its middle by the sensitivity.
    LD A,L
    RLCA
    AND $0F
    LD H,A
    LD A,[LevelVelocity]
    LD B,A
    BIT 7,A
    JR NZ,GotDistance
    CPL
    GotDistance:
    RLCA
    AND $FF
    CALL Multiply
    POP HL
    RRCA
    RRCA
    RRCA
    RRCA
    AND $0F
    BIT 7,D
    JR NZ,GotChange
    RRCA
    AND 7
    GotChange:
    BIT 7,B
    JR Z,Add
    CPL
    INC A
    Add:
    ADD A,E
    ADD A,H
    JR C,Softest
    JP P,Done
    Softest:
    LD A,$7F
    Done:
    RET
.endproc

;; Starts the low frequency oscillator's wave again.
.proc RestartLfo
    LD C,Sound::TEST
    LD A,SOUND_LFO_RESET
    CALL WriteSound
    LD A,0
    CALL WriteKey::Register
    RET
.endproc

;; Turns a channel's operators off: R-call $1D.
;; In: IX = the <Channel>
;; Out: A = 0, carry = clear
.proc StopNote
    LD [IX+Channel::KEY_DOWN],0
    LD A,[IX+Channel::NUMBER]
    AND 7
    CALL WriteKey
    RST ReturnOk
.endproc

;; Adds to a pitch, and moves it by octaves to stay within 0 to 127 semitones.
;; In: HL = the pitch, in 256ths of a semitone; DE = what to add, positive or negative
;; Out: HL = the sum
;; Keeps: BC, DE
.proc AddPitch
    BIT 7,D
    JR NZ,Subtract
    OR A
    ADC HL,DE
    RET P
    TooHigh:
    LD A,H
    DownOctave:
    SUB $0C
    JP M,DownOctave
    LD H,A
    RET
    Subtract:
    ADD HL,DE
    RET C
    LD A,H
    UpOctave:
    ADD A,$0C
    JP M,UpOctave
    LD H,A
    RET
.endproc

;; Multiplies two numbers from 0 to 15.
;; In: A = the first in bits 4 to 7; H = the second in bits 0 to 3
;; Out: A = the product
;; Keeps: BC, DE
.proc Multiply
    AND $F0
    LD L,A
    LD A,H
    AND $0F
    JR MultiplySwapped::Look
.endproc

;; The same with the first in bits 0 to 3 and the second in bits 4 to 7. Nothing calls it.
;; In: A = the first; H = the second
;; Out: A = the product
;; Keeps: BC, DE
.proc MultiplySwapped
    AND $0F
    LD L,A
    LD A,H
    AND $F0
    Look:
    OR L
    LD HL,Products
    RST AddToPointer
    LD A,[HL]
    RET
.endproc

;; The products of two numbers from 0 to 15, the first number's in rows.
Products:
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $00, $01, $02, $03, $04, $05, $06, $07, $08, $09, $0A, $0B, $0C, $0D, $0E, $0F
    .byte $00, $02, $04, $06, $08, $0A, $0C, $0E, $10, $12, $14, $16, $18, $1A, $1C, $1E
    .byte $00, $03, $06, $09, $0C, $0F, $12, $15, $18, $1B, $1E, $21, $24, $27, $2A, $2D
    .byte $00, $04, $08, $0C, $10, $14, $18, $1C, $20, $24, $28, $2C, $30, $34, $38, $3C
    .byte $00, $05, $0A, $0F, $14, $19, $1E, $23, $28, $2D, $32, $37, $3C, $41, $46, $4B
    .byte $00, $06, $0C, $12, $18, $1E, $24, $2A, $30, $36, $3C, $42, $48, $4E, $54, $5A
    .byte $00, $07, $0E, $15, $1C, $23, $2A, $31, $38, $3F, $46, $4D, $54, $5B, $62, $69
    .byte $00, $08, $10, $18, $20, $28, $30, $38, $40, $48, $50, $58, $60, $68, $70, $78
    .byte $00, $09, $12, $1B, $24, $2D, $36, $3F, $48, $51, $5A, $63, $6C, $75, $7E, $87
    .byte $00, $0A, $14, $1E, $28, $32, $3C, $46, $50, $5A, $64, $6E, $78, $82, $8C, $96
    .byte $00, $0B, $16, $21, $2C, $37, $42, $4D, $58, $63, $6E, $79, $84, $8F, $9A, $A5
    .byte $00, $0C, $18, $24, $30, $3C, $48, $54, $60, $6C, $78, $84, $90, $9C, $A8, $B4
    .byte $00, $0D, $1A, $27, $34, $41, $4E, $5B, $68, $75, $82, $8F, $9C, $A9, $B6, $C3
    .byte $00, $0E, $1C, $2A, $38, $46, $54, $62, $70, $7E, $8C, $9A, $A8, $B6, $C4, $D2
    .byte $00, $0F, $1E, $2D, $3C, $4B, $5A, $69, $78, $87, $96, $A5, $B4, $C3, $D2, $E1
