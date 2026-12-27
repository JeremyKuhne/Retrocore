; retrocore: style=strict

;; THE FM CHANNELS ($68DA-$6E0B)
;;
;; Setting voices, notes, volumes and drums in the chip. Each channel has 16 bytes at <FmChannels>, and a copy of the
;; chip's registers is at <FmRegisters>, since they can't be read.
;;
;; A pitch is a semitone in its high byte, 60 for the middle C, and 256ths of a semitone in the low byte. `PLAY`'s C of
;; octave 4 is 48, an octave below the one of the sound chip.

;; Sets a channel's voice to one in memory.
;; In:    BC = its 32 bytes, as in <Voices>, IX = the channel's block
.proc SetArrayVoice
    LD L,C
    LD H,B
    CALL LoadVoiceData
    JR SetVoice::HaveInstrument
.endproc

;; Sets a channel's voice.
;;
;; 15 of the voices are the chip's own instruments. Any other one goes to its registers 0 to 7 as instrument 0, so that
;; all channels with such a voice have the last one.
;; In:    C = the voice, IX = the channel's block
.proc SetVoice
    LD A,C
    CP FM_VOICE_COUNT
    RET NC
    CALL FindInstrument
    LD [IX + CHANNEL_VOICE_TRANSPOSE],0
    LD [IX + CHANNEL_VOICE_TRANSPOSE + 1],0
    CALL NZ,LoadVoice

    ; The instrument goes in the high half of the register with the volume.
    HaveInstrument:
    PUSH BC
    LD A,[IX + CHANNEL_REGISTER]
    ADD A,FM_VOLUME - FM_FREQUENCY
    LD C,A
    CALL ReadFmRegister
    AND $0F
    LD B,A
    POP DE
    LD A,E
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A
    OR B
    LD B,A
    CALL WriteFmRegister
    CALL WritePitch
    RET
.endproc

;; Finds the instrument of the chip that is a voice.
;; In:    C = the voice
;; Out:   zero = set if there is one, C = its number; or zero = not set, C = the voice
;; Keeps: B, DE, HL
.proc FindInstrument
    PUSH BC
    PUSH HL
    LD HL,InstrumentVoices
    LD A,C
    LD BC,INSTRUMENT_COUNT
    CPIR
    JR Z,Found
    POP HL
    POP BC
    RET
    Found:
    LD A,INSTRUMENT_COUNT
    SUB C
    DEC A
    POP HL
    POP BC
    LD C,A
    XOR A
    RET
.endproc

;; The voice that each instrument of the chip is, from 0 on, which is any other voice.
InstrumentVoices:
    .byte $FF, 2, 10, 0, 3, 4, 5, 6, 9, 48, 24, 14, 16, 23, 33, 12

;; Loads one of <Voices> or <UserVoice> into the chip as instrument 0. It gives what <LoadVoiceData> does.
;; In:    C = the voice, IX = the channel's block
;; Keeps: HL
.proc LoadVoice
    PUSH HL
    LD L,C
    CALL FindVoice
    CALL LoadVoiceData
    POP HL
    RET
.endproc

;; Loads a voice into the chip as instrument 0.
;;
;; The voice's transposition also goes to all channels that have instrument 0 already. The byte of the voice that says
;; how the two operators are connected is not used beyond its feedback, and neither are the velocities.
;; In:    HL = the voice's 32 bytes, IX = the channel's block
;; Out:   C = 0, the instrument
.proc LoadVoiceData
    LD DE,FM_VOICE_TRANSPOSE
    ADD HL,DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD [IX + CHANNEL_VOICE_TRANSPOSE],E
    LD [IX + CHANNEL_VOICE_TRANSPOSE + 1],D
    PUSH IX
    LD IX,FmChannels
    LD B,FM_CHANNELS
    NextChannel:
    PUSH BC
    LD A,[IX + CHANNEL_REGISTER]
    ADD A,FM_VOLUME - FM_FREQUENCY
    LD C,A
    CALL ReadFmRegister
    RRCA
    RRCA
    RRCA
    RRCA
    AND $0F
    JR NZ,Other
    LD [IX + CHANNEL_VOICE_TRANSPOSE],E
    LD [IX + CHANNEL_VOICE_TRANSPOSE + 1],D
    Other:
    LD BC,CHANNEL_SIZE
    ADD IX,BC
    POP BC
    DJNZ NextChannel
    POP IX
    LD A,[HL]                           ; the feedback in bits 1 to 3
    LD DE,FM_VOICE_OPERATOR_0 - FM_VOICE_FEEDBACK
    ADD HL,DE
    AND $0E
    RRCA
    LD D,A

    ; The first operator: registers 0, 2, 4 and 6.
    LD B,[HL]
    LD C,0
    CALL WriteFmRegister
    INC HL
    LD B,[HL]
    LD C,2
    CALL WriteFmRegister
    INC HL
    LD B,[HL]
    LD C,4
    CALL WriteFmRegister
    INC HL
    LD B,[HL]
    LD C,6
    CALL WriteFmRegister
    INC HL
    INC HL
    INC HL
    INC HL
    INC HL

    ; The second one: registers 1, 3, 5 and 7. Register 3 also has the feedback, from the voice, and the
    ; wave shapes, which stay.
    LD B,[HL]
    LD C,1
    CALL WriteFmRegister
    INC HL
    LD A,[HL]
    AND $C0                             ; its key scale level
    OR D
    LD D,A
    LD C,3
    CALL ReadFmRegister
    AND $18
    OR D
    LD B,A
    CALL WriteFmRegister
    INC HL
    LD B,[HL]
    LD C,5
    CALL WriteFmRegister
    INC HL
    LD B,[HL]
    LD C,7
    CALL WriteFmRegister
    LD C,0
    RET
.endproc

;; Sets the volume that is added to those of a channel's notes. The notes that play keep theirs.
;;
;; It ends by writing the drums' volumes, as the one for channel 7 is the rhythm's. A bug: this is done without the
;; rhythm, too, and then `@V` of any FM string changes the volumes of channels 7 to 9 and the instruments of 8 and 9.
;; In:    E = the volume, 0 to 63, IX = the channel's block
;; Keeps: HL
.proc SetFineVolume
    LD A,E
    RRCA
    RRCA
    RRCA
    AND 7
    LD [IX + CHANNEL_FINE_VOLUME],A
    PUSH HL
    CALL WriteDrumVolumes
    POP HL
    RET
.endproc

;; Sets the volume of drums.
;; In:    C = the drums, in the low 5 bits, E = the volume, 0 to 63
;; Keeps: BC, HL
.proc SetDrumsVolume
    LD A,C
    AND $1F
    RET Z
    PUSH HL
    PUSH BC
    LD HL,DrumVolumes
    LD D,A
    LD A,E
    RRCA
    RRCA
    RRCA
    AND 7
    LD E,A
    LD B,5
    NextDrum:
    RR D
    JR NC,NotThis
    LD [HL],E
    NotThis:
    INC HL
    DJNZ NextDrum
    CALL WriteDrumVolumes
    POP BC
    POP HL
    RET
.endproc

;; Writes the volumes of all drums to the chip, each with that of <SetFineVolume> added.
.proc WriteDrumVolumes
    LD HL,DrumVolumes
    LD A,[FmChannels + 6 * CHANNEL_SIZE + CHANNEL_FINE_VOLUME] ; the block of channel 7
    LD D,A

    ; The hi-hat, the cymbal, the tom-tom, the snare drum and the bass drum.
    ADD A,[HL]
    INC HL
    RLCA
    RLCA
    RLCA
    RLCA
    LD B,A
    LD C,$37
    CALL WriteHighHalf
    LD A,D
    ADD A,[HL]
    INC HL
    LD B,A
    LD C,$38
    CALL WriteLowHalf
    LD A,D
    ADD A,[HL]
    INC HL
    RLCA
    RLCA
    RLCA
    RLCA
    LD B,A
    CALL WriteHighHalf
    LD A,D
    ADD A,[HL]
    INC HL
    LD B,A
    LD C,$37
    CALL WriteLowHalf
    LD A,D
    ADD A,[HL]
    INC HL
    LD B,A
    LD C,$36
    CALL WriteLowHalf
    RET
.endproc

;; Writes the high half of a register of the FM chip.
;; In:    C = the register, B = the high half
.proc WriteHighHalf
    CALL ReadFmRegister
    AND $0F
    Write:
    OR B
    LD B,A
    JP WriteFmRegister
.endproc

;; Writes the low half of a register of the FM chip.
;; In:    C = the register, B = the low half
.proc WriteLowHalf
    CALL ReadFmRegister
    AND $F0
    JR WriteHighHalf::Write
.endproc

;; Turns a channel's key off before it gets another voice.
;; In:    IX = the channel's block
.proc ReleaseBeforeVoice
    JP ReleaseKey
.endproc

;; Plays a note on a channel.
;; In:    DE = the pitch, C = the volume, 0 to 15, IX = the channel's block
.proc StartNote
    PUSH BC
    PUSH DE
    CALL ReleaseKey
    POP DE
    POP BC

    ; A step of the volume is 1.5 dB, and the chip has steps of 3 dB.
    LD A,$0F
    SUB C
    RRCA
    AND 7
    LD [IX + CHANNEL_VOLUME],A
    RES 7,D
    LD [IX + CHANNEL_PITCH],E
    LD [IX + CHANNEL_PITCH + 1],D
    CALL WritePitch
    CALL WriteVolume
    LD A,[IX + CHANNEL_REGISTER]
    ADD A,$10
    LD C,A
    CALL ReadFmRegister
    OR $10
    LD B,A
    CALL WriteFmRegister
    RET
.endproc

;; Writes a channel's pitch to the chip, with all transpositions.
;; In:    IX = the channel's block
.proc WritePitch
    ; Add the pitch, the pitch and transposition of the statements, and that of the voice.
    LD L,[IX + CHANNEL_TRANSPOSE]
    LD H,[IX + CHANNEL_TRANSPOSE + 1]
    LD E,[IX + CHANNEL_PITCH]
    LD D,[IX + CHANNEL_PITCH + 1]
    ADD HL,DE
    LD E,[IX + CHANNEL_VOICE_TRANSPOSE]
    LD D,[IX + CHANNEL_VOICE_TRANSPOSE + 1]
    ADD HL,DE
    LD DE,5 * 256 + 41                  ; so that an octave starts at the first of <SemitoneFrequencies>
    ADD HL,DE

    ; Bring a semitone below 0 or above 127 back by octaves.
    LD A,H
    AND A
    JP P,InRange
    CP -60 & $FF
    JR NC,NextOctaveUp
    NextOctaveDown:
    SUB 12
    JP M,NextOctaveDown
    JR InRange
    NextOctaveUp:
    ADD A,12
    JP M,NextOctaveUp

    ; L = the octave * 4, and H = the semitone in it.
    InRange:
    LD H,A
    LD C,L
    LD L,0
    LD DE,(-12 & $FF) * 256 + 4
    SUB 60
    JR C,NextOctave
    LD H,A
    LD L,5 * 4
    NextOctave:
    ADD HL,DE
    JP C,NextOctave
    SBC HL,DE
    LD B,L

    ; The frequency: what the table has for the semitone, and its slope times the 256ths.
    LD A,H
    ADD A,H
    ADD A,H
    LD HL,SemitoneFrequencies
    CALL AddAToHl
    LD A,B
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD H,[HL]
    LD L,0
    LD B,L
    ADD HL,HL
    JR NC,Bit6
    ADD HL,BC
    Bit6:
    ADD HL,HL
    JR NC,Bit5
    ADD HL,BC
    Bit5:
    ADD HL,HL
    JR NC,Bit4
    ADD HL,BC
    Bit4:
    ADD HL,HL
    JR NC,Bit3
    ADD HL,BC
    Bit3:
    ADD HL,HL
    JR NC,Bit2
    ADD HL,BC
    Bit2:
    ADD HL,HL
    JR NC,Bit1
    ADD HL,BC
    Bit1:
    ADD HL,HL
    JR NC,Bit0
    ADD HL,BC
    Bit0:
    ADD HL,HL
    JR NC,Multiplied
    ADD HL,BC
    Multiplied:
    LD L,H
    LD H,B
    ADD HL,DE

    ; Three bits more than the chip has: round two of them. The third goes below, with the octave.
    SRL H
    RR L
    SRL H
    RR L
    JR NC,Rounded
    INC HL
    BIT 2,H
    JR Z,Rounded
    DEC HL

    ; A = the chip's octave * 4, which is two less. For the lowest two the frequency is halved instead.
    Rounded:
    SUB 8
    JR NC,HaveOctave
    NextHalf:
    SRL H
    RR L
    ADD A,4
    JR NZ,NextHalf
    HaveOctave:
    CP 8 * 4
    JR C,HaveBlock
    LD A,7 * 4

    ; The octave comes above the frequency's highest bit, and the low 8 bits have a register of their own.
    HaveBlock:
    OR H
    RRA
    LD H,A
    RR L
    LD C,[IX + CHANNEL_REGISTER]
    LD B,L
    CALL WriteFmRegister
    LD A,C
    ADD A,FM_KEY - FM_FREQUENCY
    LD C,A
    CALL ReadFmRegister
    AND $30                             ; keep the sustain and the key
    OR H
    LD B,A
    CALL WriteFmRegister
    RET
.endproc

;; For each semitone of an octave: 8 times the frequency for the chip, and the distance to the next one's. The first
;; gives 256, which is 194.2 Hz in the chip's octave 3, 41/256 of a semitone below G.
SemitoneFrequencies:
    .word 2048
    .byte 121
    .word 2169
    .byte 129
    .word 2298
    .byte 137
    .word 2435
    .byte 145
    .word 2580
    .byte 153
    .word 2733
    .byte 163
    .word 2896
    .byte 172
    .word 3068
    .byte 182
    .word 3250
    .byte 194
    .word 3444
    .byte 205
    .word 3649
    .byte 217
    .word 3866
    .byte 230

;; Tunes the FM voices, and all that play now.
;; In:    BC = the frequency of A in Hz
;; Out:   carry = set if it isn't 410 to 459
.proc SetPitch
    LD D,B
    LD E,C
    CALL FindPitch
    RET C
    LD [MusicPitch],DE
    LD HL,[MusicTranspose]
    ADD HL,DE
    EX DE,HL
    JP TransposeChannels
.endproc

;; Finds a tuning.
;; In:    DE = the frequency of A in Hz
;; Out:   DE = its distance from 440 Hz, in 256ths of a semitone, carry = set if it isn't 410 to 459
.proc FindPitch
    LD HL,-460 & $FFFF
    ADD HL,DE
    RET C
    LD HL,-410 & $FFFF
    ADD HL,DE
    CCF
    RET C
    ADD HL,HL
    LD DE,PitchDistances
    ADD HL,DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    RET
.endproc

;; The distance of each frequency from 410 to 459 Hz from 440 Hz, in 256ths of a semitone.
PitchDistances:
    .word -313 & $FFFF, -302 & $FFFF, -291 & $FFFF, -281 & $FFFF, -270 & $FFFF, -259 & $FFFF, -249 & $FFFF, -238 & $FFFF
    .word -227 & $FFFF, -217 & $FFFF, -206 & $FFFF, -196 & $FFFF, -185 & $FFFF, -175 & $FFFF, -164 & $FFFF, -154 & $FFFF
    .word -143 & $FFFF, -133 & $FFFF, -123 & $FFFF, -112 & $FFFF, -102 & $FFFF, -92 & $FFFF, -81 & $FFFF, -71 & $FFFF
    .word -61 & $FFFF, -51 & $FFFF, -40 & $FFFF, -30 & $FFFF, -20 & $FFFF, -10 & $FFFF, 0, 10
    .word 20, 30, 40, 50, 60, 70, 80, 90
    .word 100, 109, 119, 129, 139, 149, 158, 168
    .word 178, 187

;; Transposes the FM voices, and all that play now.
;; In:    BC = the distance in hundredths of a semitone
;; Out:   carry = set if it is 12800 or more either way, except for -32768, which gives 0
.proc SetTransposition
    LD D,B
    LD E,C
    CALL ConvertCents
    RET C
    LD [MusicTranspose],DE
    LD HL,[MusicPitch]
    ADD HL,DE
    EX DE,HL
.endproc

;; Gives all channels that play notes a new transposition.
;; In:    DE = the transposition, in 256ths of a semitone
.proc TransposeChannels
    LD IX,FmChannels
    LD B,FM_CHANNELS
    LD C,FM_RHYTHM
    CALL ReadFmRegister
    AND FM_RHYTHM_ON
    JR Z,NextChannel
    LD B,FM_RHYTHM_CHANNELS
    NextChannel:
    PUSH BC
    PUSH DE
    LD [IX + CHANNEL_TRANSPOSE],E
    LD [IX + CHANNEL_TRANSPOSE + 1],D
    CALL WritePitch
    LD BC,CHANNEL_SIZE
    ADD IX,BC
    POP DE
    POP BC
    DJNZ NextChannel
    RET
.endproc

;; Converts hundredths of a semitone to 256ths.
;; In:    DE = the number, which can be negative
;; Out:   DE = the result, carry = set if it is 12800 or more either way, except for -32768, which gives 0
.proc ConvertCents
    LD A,D
    AND A
    PUSH AF
    CALL M,NegateDe
    LD A,D
    LD H,E
    LD L,0
    LD DE,100 * 256 + 15

    ; Divide 256 times the number by 100.
    ADD HL,HL
    RLA
    CP D
    JR C,NextBit
    POP AF
    SCF
    RET
    NextBit:
    ADD HL,HL
    RLA
    CP D
    JR C,TooLow
    SUB D
    INC L
    TooLow:
    DEC E
    JP NZ,NextBit
    EX DE,HL
    POP AF
    RET P
.endproc

;; Negates a number.
;; In:    DE = the number
;; Out:   DE = its negative, carry = not set
;; Keeps: BC
.proc NegateDe
    XOR A
    LD H,A
    LD L,A
    SBC HL,DE
    EX DE,HL
    AND A
    RET
.endproc

;; Writes a channel's volume to the chip: that of the note and <SetFineVolume>'s together.
;; In:    IX = the channel's block
.proc WriteVolume
    LD A,[IX + CHANNEL_FINE_VOLUME]
    ADD A,[IX + CHANNEL_VOLUME]
    CP 16
    JR C,HaveVolume
    LD A,15
    HaveVolume:
    LD B,A
    LD A,[IX + CHANNEL_REGISTER]
    ADD A,FM_VOLUME - FM_FREQUENCY
    LD C,A
    CALL ReadFmRegister
    AND $F0
    OR B
    LD B,A
    CALL WriteFmRegister
    RET
.endproc

;; Turns a channel's key off.
;; In:    IX = the channel's block
.proc ReleaseKey
    LD A,[IX + CHANNEL_REGISTER]
    ADD A,FM_KEY - FM_FREQUENCY
    LD C,A
    CALL ReadFmRegister
    AND $2F                             ; keep the sustain, the octave and the frequency
    LD B,A
    CALL WriteFmRegister
    RET
.endproc

;; Plays drums: turns their keys off and on again.
;; In:    C = the drums, in the low 5 bits
;; Keeps: HL
.proc StartDrums
    PUSH HL
    LD A,C
    AND $1F
    LD D,A
    CPL
    LD E,A
    LD C,FM_RHYTHM
    CALL ReadFmRegister
    LD L,A
    AND E
    LD B,A
    CALL WriteFmRegister
    LD A,L
    OR D
    LD B,A
    CALL WriteFmRegister
    POP HL
    RET
.endproc

;; Finds the pitch of a note in the temperament that <TemperStatement> chose.
;; In:    D = the note, 60 for the middle C
;; Out:   DE = the pitch
;; Keeps: HL
.proc ApplyTemperament
    PUSH HL
    LD A,D
    SUB 60
    LD H,12
    JR C,Higher
    Lower:
    SUB H
    JP NC,Lower
    Higher:
    ADD A,H
    JP NC,Higher
    LD HL,[TemperamentPlace]
    CALL AddAToHl
    LD E,[HL]
    POP HL
    BIT 7,E                             ; the distance is below the note, so the high byte is one less
    RET Z
    DEC D
    RET
.endproc

;; Chooses a temperament.
;; In:    C = its number, 0 to 21
;; Out:   carry = set if the number is too high
;; Keeps: HL
.proc SetTemperament
    LD A,C
    CP TEMPERAMENT_COUNT
    CCF
    RET C
    PUSH HL
    CP 10
    JR C,OwnTable

    ; The 12 from 10 on are the just ones for each key, which all have the same distances, starting at another.
    ADD A,JustTemperament - Temperaments - 10
    JR HaveOffset

    ; 12 bytes for each.
    OwnTable:
    ADD A,A
    ADD A,A
    LD H,A
    ADD A,A
    ADD A,H
    HaveOffset:
    LD HL,Temperaments
    CALL AddAToHl

    ; Less that of A, so that A has the frequency of <PitchStatement> in all of them.
    LD DE,9
    ADD HL,DE
    LD C,[HL]
    SBC HL,DE
    LD DE,Temperament
    LD [TemperamentPlace],DE
    LD B,12
    Next:
    LD A,[HL]
    SUB C
    LD [DE],A
    INC HL
    INC DE
    DJNZ Next
    POP HL
    AND A
    RET
.endproc

;; The temperaments 0 to 9: the distance of each note from C on from that of equal temperament, in 256ths of a semitone.
Temperaments:
    .byte -15 & $FF, 20, -5 & $FF, -30 & $FF, 5, -20 & $FF, 15, -10 & $FF, 25, 0, -25 & $FF, 10 ; 0, Pythagorean
    .byte 26, -35 & $FF, 9, 53, -9 & $FF, 35, -26 & $FF, 18, -44 & $FF, 0, 44, -18 & $FF ; 1, meantone
    .byte 30, 5, 10, 15, 5, 25, 0, 20, 10, 0, 20, 10 ; 2, Werckmeister's
    .byte 30, 5, 10, 15, 5, 25, 0, 20, 10, 0, 20, -5 & $FF ; 3, Werckmeister's, modified
    .byte 0, -10 & $FF, 10, 0, -10 & $FF, 10, 0, 5, -20 & $FF, 0, 5, -5 & $FF ; 4, Werckmeister's, another one
    .byte 26, 1, 9, 11, -9 & $FF, 21, 1, 18, 6, 0, 16, -4 & $FF ; 5, Kirnberger's
    .byte 26, 1, 9, 11, 5, 21, 1, 18, 6, 0, 16, 10 ; 6, Kirnberger's, modified
    .byte 15, 0, 5, 10, -5 & $FF, 20, -5 & $FF, 10, 5, 0, 15, -10 & $FF ; 7, Vallotti and Young's
    .byte 26, -8 & $FF, 9, 39, -9 & $FF, 35, -13 & $FF, 18, -3 & $FF, 0, 44, -18 & $FF ; 8, Rameau's
    .byte 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 ; 9, equal

;; The just temperaments 10 to 21: 12 notes from any of the first 12. The first is for the key of C, the second for that
;; of B, and so on down to C sharp. The MSX-Datapack has them the other way round, from C up to B.
JustTemperament:
    .byte 41, -36 & $FF, 51, 82, 5, 36, -41 & $FF, 46, -31 & $FF, 0, 86, 10
    .byte 41, -36 & $FF, 51, 82, 5, 36, -41 & $FF, 46, -31 & $FF, 0, 86

;; Sets all registers of the chip to 0, the test register at $0F, too. Interrupts are on afterwards.
.proc SilenceFm
    XOR A
    LD C,0
    LD B,8
    CALL ClearRegisters
    LD C,FM_RHYTHM
    LD B,FM_FREQUENCY + FM_CHANNELS - FM_RHYTHM
    CALL ClearRegisters
    LD C,FM_KEY
    LD B,FM_CHANNELS
    CALL ClearRegisters
    LD C,FM_VOLUME
    LD B,FM_CHANNELS
.endproc

;; Sets registers of the chip that follow each other.
;; In:    C = the first, B = how many, A = the value
;; Out:   C = the register after them; interrupts are on
;; Keeps: DE, HL
.proc ClearRegisters
    PUSH BC
    LD B,A
    CALL WriteFmRegister
    EI
    POP BC
    INC C
    DJNZ ClearRegisters
    RET
.endproc

;; Turns the chip's rhythm on.
.proc SetUpRhythm
    LD C,FM_RHYTHM
    CALL ReadFmRegister
    OR FM_RHYTHM_ON
    LD B,A
    CALL WriteFmRegister
    LD HL,RhythmRegisters
    LD B,9
    Next:
    PUSH BC
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC HL
    CALL WriteFmRegister
    EI
    POP BC
    DJNZ Next
    RET
.endproc

;; Pairs of a register and its value for the rhythm: the frequencies of the drums, the numbers that Yamaha gives, and
;; the volumes.
RhythmRegisters:
    .byte $16, $20, $17, $50, $18, $C0
    .byte $26, $05, $27, $05, $28, $01
    .byte $36, $00, $37, $00, $38, $00

;; Writes to a register of the FM chip and to its copy, and waits as long as the chip needs: the FS-A1ST by its timer.
;; In:    C = the register, B = the value
;; Out:   carry = set if there is no such register; or interrupts are off
;; Keeps: A, BC, DE, HL
.proc WriteFmRegister
    PUSH AF
    LD A,C
    CALL IsFmRegister
    JR C,NoSuchRegister
    PUSH HL
    LD HL,FmRegisters
    ADD A,L
    LD L,A
    LD A,0
    ADC A,H
    LD H,A
    DI
    LD [HL],B
    LD A,C
    OUT [FmRegister],A
    .if MODEL = MODEL_FSA1WX
    EX [SP],HL
    EX [SP],HL
    .else
    LD L,3                              ; 11.7 us
    CALL WaitForTimerTicks
    .endif
    LD A,B
    OUT [FmData],A
    .if MODEL = MODEL_FSA1WX
    EX [SP],HL
    EX [SP],HL
    EX [SP],HL
    EX [SP],HL
    EX [SP],HL
    EX [SP],HL
    EX [SP],HL
    EX [SP],HL
    .else
    LD L,13                             ; 50.8 us
    CALL WaitForTimerTicks
    .endif
    POP HL
    POP AF
    SCF
    CCF
    RET
    NoSuchRegister:
    POP AF
    SCF
    RET
.endproc

;; Reads the copy of a register of the FM chip.
;; In:    C = the register
;; Out:   A = the value; or carry = set if there is no such register
;; Keeps: BC, DE, HL
.proc ReadFmRegister
    LD A,C
    CALL IsFmRegister
    RET C
    PUSH HL
    LD HL,FmRegisters
    LD A,C
    ADD A,L
    LD L,A
    LD A,0
    ADC A,H
    LD H,A
    LD A,[HL]
    POP HL
    RET
.endproc

;; Asks whether the FM chip has a register.
;; In:    A = its number
;; Out:   carry = set if not
;; Keeps: A, BC, DE, HL
.proc IsFmRegister
    CP 8
    CCF
    RET NC
    CP FM_RHYTHM
    RET C
    CP FM_FREQUENCY + FM_CHANNELS
    CCF
    RET NC
    CP FM_KEY
    RET C
    CP FM_KEY + FM_CHANNELS
    CCF
    RET NC
    CP FM_VOLUME
    RET C
    CP FM_VOLUME + FM_CHANNELS
    CCF
    RET
.endproc

.if MODEL = MODEL_FSA1ST
;; Waits a time that is the same for both CPUs, as <WaitForTimer> does.
;; In:    L = the time in ticks of 3.911 us; up to one less is waited
;; Keeps: BC, DE, L
.proc WaitForTimerTicks
    IN A,[SystemTimer]
    LD H,A
    Wait:
    IN A,[SystemTimer]
    SUB H
    CP L
    JP C,Wait
    RET
.endproc

;; Starts the timer from 0 and waits.
;; In:    C = the time in units of 256 ticks, 1.0013 ms each
;; Out:   A = the time that went by
;; Keeps: BC, DE, HL
.proc WaitForSlowTimer
    OUT [SystemTimer],A
    Wait:
    IN A,[SystemTimerHigh]
    CP C
    JP C,Wait
    RET
.endproc
.endif
