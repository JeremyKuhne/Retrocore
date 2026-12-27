; retrocore: style=strict

;; The levels of an instrument: its volume, brilliance and pitch bend.

;; Works out what the volume and <Midb::BRILLIANCE> add to an instrument's levels.
;;
;; The volume attenuates the operators that are heard, and the brilliance the others that the voice says, by up to 63
;; steps of 0.75 dB.
;; In: IY = the <Idb>
.proc SetAttenuation
    LD A,Midb::BRILLIANCE
    LD HL,[MidbPointer]
    RST AddToPointer
    LD A,[HL]
    CPL
    RRCA
    RRCA
    AND $3F
    LD B,A

    ; The volume goes to C, the brilliance to B.
    LD A,[IY+Idb::VOLUME]
    CPL
    RRCA
    RRCA
    AND $3F
    LD C,A
    LD A,[IY+Idb::CARRIER]
    CALL ChooseAttenuation
    LD [IY+Idb::ATTENUATION],A
    LD A,[IY+Idb::CARRIER+1]
    CALL ChooseAttenuation
    LD [IY+Idb::ATTENUATION+1],A
    LD A,[IY+Idb::CARRIER+2]
    CALL ChooseAttenuation
    LD [IY+Idb::ATTENUATION+2],A
    LD A,[IY+Idb::CARRIER+3]
    CALL ChooseAttenuation
    LD [IY+Idb::ATTENUATION+3],A
    RET
.endproc

;; Chooses what an operator's level has added.
;; In: A = its byte of <Idb::CARRIER>; B = the brilliance's; C = the volume's
;; Out: A = the attenuation
;; Keeps: BC
.proc ChooseAttenuation
    BIT 7,A
    JR NZ,Volume
    BIT 0,A
    JR Z,Nothing
    LD A,B
    RET
    Volume:
    LD A,C
    RET
    Nothing:
    XOR A
    RET
.endproc

;; Sets an instrument's volume: S-call $13.
;; In: B = the instrument; C = the volume, 0 to 255
;; Out: A = 0, carry = clear
.proc SetVolume
    CALL FindInstrument::InB
    JR C,Done
    LD [IY+Idb::VOLUME],C
    CALL SetAttenuation
    Load:
    CALL LoadLevels
    Done:
    RST ReturnOk
.endproc

;; Sets the brilliance of all instruments: S-call $10.
;; In: C = the brilliance, 0 to 255
;; Out: A = 0, carry = clear
.proc SetBrilliance
    LD A,Midb::BRILLIANCE
    LD HL,[MidbPointer]
    RST AddToPointer
    LD [HL],C

    ; The first 12 instruments, without the speech's.
    LD BC,$0C00
    NextInstrument:
    PUSH BC
    CALL FindInstrument::InC
    CALL NC,SetAttenuation
    POP BC
    INC C
    DJNZ NextInstrument
    JR SetVolume::Load
.endproc

;; Sets the pitch bend of the 8 instruments that programs use: S-call $11. <LoadPitches> loads it.
;;
;; The manual says that the bend is signed, but the code takes 128 for none, and then adds the address of
;; <Midb::PITCH_BEND> to every pitch by mistake.
;; In: C = the bend, from 0, which goes the whole range down, to 255, almost the whole range up
;; Out: A = 0, carry = clear
.proc BendPitch
    LD A,Midb::PITCH_BEND
    LD HL,[MidbPointer]
    RST AddToPointer
    LD [HL],C
    LD BC,$0800
    NextInstrument:
    PUSH BC
    CALL FindInstrument::InC
    JR C,Skip
    BIT 7,[IY+Idb::MODE]                ; bit 7 leaves the bend out
    JR NZ,Skip

    ; Multiply the range by the bend. The loop shifts the range before it adds it, so the product is twice as large.
    ; It should start from 0, but reading the bend leaves <Midb::PITCH_BEND>'s address in HL, which is added too.
    LD D,0
    LD A,[IY+Idb::BEND_RANGE]
    LD E,A
    LD B,8
    LD HL,0
    LD A,Midb::PITCH_BEND
    LD HL,[MidbPointer]
    RST AddToPointer
    LD A,[HL]
    NextBit:
    OR A
    RL E
    RL D
    RRCA
    JR NC,NoAdd
    ADD HL,DE
    NoAdd:
    DJNZ NextBit

    ; Take 256 times the range away, which should leave 0 for a bend of 128, but leaves that address.
    LD D,[IY+Idb::BEND_RANGE]
    LD E,0
    OR A
    SBC HL,DE
    LD [IY+Idb::TRANSPOSITION],L
    LD [IY+Idb::TRANSPOSITION+1],H
    Skip:
    POP BC
    INC C
    DJNZ NextInstrument
    RST ReturnOk
.endproc

;; Moves the pitch of each of the first 8 instruments with portamento a step on: R-call $1E.
;; Out: A = 0, carry = clear
.proc Glide
    LD B,8
    LD HL,[InstrumentsPointer]
    NextInstrument:
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD A,E
    OR D
    JR Z,Skip
    PUSH DE
    POP IY
    BIT 0,[IY+Idb::GLIDE]
    CALL NZ,GlideInstrument
    Skip:
    DJNZ NextInstrument
    RST ReturnOk
.endproc

;; Moves an instrument's pitch a step towards <Idb::GLIDE_TARGET>, and no further than that.
;; In: IY = the <Idb> of an instrument with one channel
;; Keeps: HL
.proc GlideInstrument
    PUSH HL
    LD L,[IY+Idb::ONE_CHANNEL]
    LD H,[IY+Idb::ONE_CHANNEL+1]
    PUSH HL
    POP IX
    LD L,[IX+Channel::PITCH]
    LD H,[IX+Channel::PITCH+1]
    LD E,[IY+Idb::GLIDE_STEP]
    LD D,[IY+Idb::GLIDE_STEP+1]
    LD C,D                              ; bit 7 is the direction
    CALL AddPitch
    LD [IX+Channel::PITCH],L
    LD [IX+Channel::PITCH+1],H
    LD E,[IY+Idb::GLIDE_TARGET]
    LD D,[IY+Idb::GLIDE_TARGET+1]
    OR A
    SBC HL,DE

    ; Stop at the target if the pitch has reached it or gone past.
    BIT 7,C
    JR NZ,Down
    CALL NC,StopAtTarget
    POP HL
    RET
    Down:
    CALL C,StopAtTarget
    POP HL
    RET
.endproc

;; Gives the channel the pitch the portamento goes to.
;; In: IX = the <Channel>; DE = the pitch
.proc StopAtTarget
    LD [IX+Channel::PITCH],E
    LD [IX+Channel::PITCH+1],D
    RET
.endproc

;; Works out the pitch of the note played, and starts its portamento if the instrument has one.
;; In: PlayedKey = the key, IX = the <Channel>; IY = the <Idb>
;; Out: PlayedPitch = the pitch
.proc SetNotePitch
    LD A,[PlayedKey]
    CALL KeyToSemitone
    LD H,A
    LD L,0
    LD D,[IY+Idb::VOICE_TRANSPOSITION]
    LD E,L
    CALL AddPitch

    ; Only an instrument with one channel glides.
    BIT 1,[IY+Idb::GLIDE]
    JR Z,NoGlide
    LD A,[IY+Idb::PORTAMENTO]
    AND A
    JR Z,NoGlide
    LD [IY+Idb::GLIDE_TARGET],L
    LD [IY+Idb::GLIDE_TARGET+1],H
    EX DE,HL
    LD L,[IX+Channel::PITCH]
    LD H,[IX+Channel::PITCH+1]
    LD [PlayedPitch],HL

    ; The step is what is left divided by 2 to 256, by the portamento's bits 5 to 7, away from 0.
    EX DE,HL
    OR A
    SBC HL,DE
    LD A,[IY+Idb::PORTAMENTO]
    RLCA
    RLCA
    RLCA
    AND 7
    INC A
    LD B,A
    BIT 7,H
    JR NZ,HalveDown
    HalveUp:
    OR A
    RR H
    RR L
    DJNZ HalveUp
    INC HL
    JR StoreStep
    HalveDown:
    SCF
    RR H
    RR L
    DJNZ HalveDown
    StoreStep:
    LD [IY+Idb::GLIDE_STEP],L
    LD [IY+Idb::GLIDE_STEP+1],H
    SET 0,[IY+Idb::GLIDE]
    RET
    NoGlide:
    LD [PlayedPitch],HL
    StopGlide:
    RES 0,[IY+Idb::GLIDE]
    RET
.endproc
