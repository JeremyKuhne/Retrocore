; retrocore: style=strict

;; PLAY'S COMMANDS FOR THE PSG ($59E2-$5C6F)
;;
;; The strings for the sound chip can have BASIC's own commands and some of the FM strings': `>`, `<` and `@W` work, and
;; the others do nothing here.

;; The commands of the PSG's strings, for <RunMacro>: each letter, with bit 7 set if a number follows it, and its
;; routine.
PsgCommands:
    .byte 'A'
    .word PlayNote
    .byte 'M' | $80
    .word PlayEnvelopePeriod
    .byte 'V' | $80
    .word PlayVolume
    .byte 'S' | $80
    .word PlayEnvelopeShape
    .byte 'N' | $80
    .word PlayNumberedNote
    .byte 'O' | $80
    .word PlayOctave
    .byte 'R' | $80
    .word PlayRest
    .byte 'T' | $80
    .word PlayTempo
    .byte 'L' | $80
    .word PlayLength
    .byte 'X'
    .word RunMacroVariable
    .byte '>'
    .word PlayOctaveUp
    .byte '<'
    .word PlayOctaveDown
    .byte 'Y' | $80
    .word IgnoreRegister
    .byte 'Q' | $80
    .word IgnoreGate
    .byte '@'
    .word IgnoreVoice
    .byte '&'
    .word MultiplyByA::IgnoreTie
    .byte 'Z' | $80
    .word IgnoreMidiByte
    .byte 0

;; Where each note is in <NotePeriods>, from A flat. The index is twice the letter's number for a sharp, one less for
;; the note itself, and two less for a flat, or three for C flat and F flat.
NoteOffsets:
    .byte 16, 18, 20                    ; A flat, A, A sharp
    .byte 22, 0                         ; B, B sharp
    .byte 0, 2                          ; C, C sharp
    .byte 4, 6                          ; D, D sharp
    .byte 8, 10                         ; E, E sharp
    .byte 10, 12                        ; F, F sharp
    .byte 14, 16                        ; G, G sharp

;; The periods of the tones of octave 1, from C.
NotePeriods:
    .word 3421, 3228, 3047, 2876, 2715, 2562, 2419, 2283, 2155, 2034, 1920, 1812

;; The command V: sets the volume, 8 if none is given.
;; In:    DE = the number, carry = set if one is given
;; Errors: Illegal function call for more than 15
.proc PlayVolume
    JR C,HaveVolume
    LD E,8
    HaveVolume:
    LD A,$0F
    CP E
    JR C,FailCommand

    ; Keep bit 6, set when the envelope's period changes.
    SetVolume:
    CALL CheckByte
    LD L,VOICE_VOLUME
    CALL FindPlayField
    LD A,$40
    AND [HL]
    OR E
    LD [HL],A
    RET
.endproc

;; The command M: sets the envelope's period, 255 if none is given.
;; In:    DE = the number, carry = set if one is given
;; Errors: Illegal function call for 0
.proc PlayEnvelopePeriod
    LD A,E
    JR C,CheckPeriod
    CPL                                 ; 1 becomes 255
    INC A
    LD E,A
    CheckPeriod:
    OR D
    JR Z,FailCommand
    LD L,VOICE_ENVELOPE
    CALL FindPlayField
    PUSH HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    CALL CompareWords
    POP HL
    RET Z
    LD [HL],E
    INC HL
    LD [HL],D
    DEC HL
    DEC HL
    LD A,$40                            ; the period goes with the next note
    OR [HL]
    LD [HL],A
    RET
.endproc

;; The command S: has the volume follow an envelope.
;; In:    DE = its shape, 1 if none is given
;; Errors: Illegal function call for more than 15
.proc PlayEnvelopeShape
    LD A,E
    CP 16
    JR NC,FailCommand
    OR 16
    LD E,A
    JR PlayVolume::SetVolume
.endproc

;; The command L: sets the length of the notes, 4 (a quarter) if none is given.
;; In:    DE = the number, carry = set if one is given
;; Entry: SetByte = sets the string's byte at L to DE
;; Errors: Illegal function call for 0 or more than 64
.proc PlayLength
    JR C,HaveLength
    LD E,4
    HaveLength:
    LD A,E
    CP 65
    JR NC,FailCommand
    LD L,VOICE_LENGTH
    SetByte:
    CALL FindPlayField
    CALL CheckByte
    OR E
    JR Z,FailCommand
    LD [HL],A
    RET
.endproc

;; Reports Illegal function call for a command.
.proc FailCommand
    JP InternalError::IllegalFunctionCall
.endproc

;; The command T: sets the tempo, in quarters a minute, 120 if none is given.
;; In:    DE = the number, carry = set if one is given
;; Errors: Illegal function call for less than 32 or more than 255
.proc PlayTempo
    JR C,HaveTempo
    LD E,120
    HaveTempo:
    LD A,E
    CP 32
    JR C,FailCommand
    LD L,VOICE_TEMPO
    JR PlayLength::SetByte
.endproc

;; The command O: sets the octave, 4 if none is given.
;; In:    DE = the number, carry = set if one is given
;; Errors: Illegal function call for 0 or more than 8
.proc PlayOctave
    JR C,HaveOctave
    LD E,4
    HaveOctave:
    LD A,E
    CP 9
    JR NC,FailCommand
    LD L,VOICE_OCTAVE
    JR PlayLength::SetByte
.endproc

;; Waits for a quarter: <PlayRest> with the length that it takes if none is given.
.proc PlayQuarterRest
    XOR A
    LD D,A
.endproc

;; The command R: a rest, a quarter if no length is given.
;; In:    DE = the length, carry = set if one is given
;; Errors: Illegal function call for 0 or more than 64
.proc PlayRest
    JR C,HaveLength
    LD E,4
    HaveLength:
    XOR A
    OR D
    JR NZ,FailCommand
    OR E
    JR Z,FailCommand
    CP 65
    JR NC,FailCommand

    ; A rest is a note with a tone period of 0 and no volume.
    Rest:
    LD HL,0
    PUSH HL
    LD L,VOICE_LENGTH
    CALL FindPlayField
    PUSH HL
    INC HL
    INC HL
    LD A,[HL]
    LD [PlaySavedVolume],A
    LD [HL],$80
    DEC HL
    DEC HL
    JR PlayNote::WithLength
.endproc

;; The command N: plays a note by its number, 1 to 96 from the lowest C sharp, or rests for 0.
;; In:    DE = the number, carry = set if one is given
;; Errors: Illegal function call
.proc PlayNumberedNote
    JR NC,FailCommand
    CALL CheckByte
    OR E
    JR Z,PlayRest::Rest
    CP 97
    JR NC,FailCommand
    LD A,E
    LD B,0
    LD E,B
    NextOctave:
    SUB 12
    INC E
    JR NC,NextOctave
    ADD A,12
    ADD A,A                             ; C = the note's place in <NotePeriods>
    LD C,A
    JP PlayNote::WithPitch
.endproc

;; Reads the sharp or flat after a note's letter.
;; In:    C = the letter
;; Out:   C = the note's place in <NoteOffsets>
;; Keeps: DE, HL
.proc ReadNoteName
    LD B,C
    LD A,C
    SUB '@'
    ADD A,A
    LD C,A                              ; twice the letter's number
    CALL ReadMacroCharacter
    JR Z,Natural
    CP '#'
    RET Z
    CP '+'
    RET Z
    CP '-'
    JR Z,Flat
    CALL UnreadMacroCharacter
    JR Natural

    ; A flat takes off one more, and C and F another, since no black key is below them.
    Flat:
    DEC C
    LD A,B
    CP 'C'
    JR Z,WhiteBelow
    CP 'F'
    JR NZ,Natural
    WhiteBelow:
    DEC C
    Natural:
    DEC C
    RET
.endproc

;; The commands A to G: play a note, with an optional sharp or flat, length and dots.
;; In:    C = the letter
;; Entry: WithPitch = with the octave in E and BC = the place in <NotePeriods>; WithLength = for <PlayRest>, with the
;;   length in DE and the stack as here
;; Errors: Illegal function call for a length over 64
.proc PlayNote
    CALL ReadNoteName
    LD L,VOICE_OCTAVE
    CALL FindPlayField
    LD E,[HL]
    LD B,0
    LD HL,NoteOffsets
    ADD HL,BC
    LD C,[HL]
    WithPitch:
    LD HL,NotePeriods
    ADD HL,BC
    LD A,E
    LD E,[HL]
    INC HL
    LD D,[HL]

    ; Halve the period for each octave, and round it.
    NextOctave:
    DEC A
    JR Z,HavePeriod
    SRL D
    RR E
    JR NextOctave
    Fail:
    CALL InternalError::IllegalFunctionCall
    HavePeriod:
    ADC A,E
    LD E,A
    ADC A,D
    SUB E
    LD D,A
    PUSH DE
    LD L,VOICE_LENGTH
    CALL FindPlayField
    LD C,[HL]                           ; the string's length, if none is given
    PUSH HL
    CALL ReadMacroCharacter
    JR Z,HaveLength
    PUSH BC
    CALL ReadMacroNumber::FromCharacter
    POP BC
    WithLength:
    LD A,64
    CP E
    JR C,Fail
    CALL CheckByte
    OR E
    JR Z,HaveLength
    LD C,E

    ; HL = the ticks.
    HaveLength:
    POP HL
    INC HL
    PUSH HL
    CALL ReadTicks::FromTempo

    ; The packet: HL = its first byte, C = its length.
    EX DE,HL
    LD BC,(VOICE_PACKET + 1 - VOICE_TEMPO) & $FFFF
    POP HL
    PUSH HL
    ADD HL,BC
    LD [HL],D
    INC HL
    LD [HL],E
    INC HL
    LD C,2
    EX [SP],HL
    INC HL
    LD E,[HL]
    LD A,E
    AND ~$40 & $FF
    LD [HL],A
    EX [SP],HL
    LD A,$80
    OR E
    LD [HL],A
    INC HL
    INC C
    EX [SP],HL
    LD A,E
    AND $40
    JR Z,NoEnvelope
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    POP HL
    LD [HL],D
    INC HL
    LD [HL],E
    INC HL
    INC C
    INC C
    .byte $FE                           ; `CP n`: skips the next byte
    NoEnvelope:
    POP HL
    POP DE                              ; the tone's period
    LD A,D
    OR E
    JR Z,StorePacket
    LD [HL],D
    INC HL
    LD [HL],E
    INC C
    INC C
    StorePacket:
    LD L,VOICE_PACKET
    CALL FindPlayField
    LD [HL],C

    ; The bytes after the time go into its three top bits.
    LD A,C
    SUB 2
    RRCA
    RRCA
    RRCA
    INC HL
    OR [HL]
    LD [HL],A
    DEC HL

    ; A rest set the volume aside.
    LD A,D
    OR E
    JR NZ,SendPacket
    PUSH HL
    LD A,[PlaySavedVolume]
    OR $80
    LD BC,VOICE_VOLUME - VOICE_PACKET
    ADD HL,BC
    LD [HL],A
    POP HL
    SendPacket:
    POP DE                              ; drop the return address
    LD B,[HL]
    INC HL
    NextByte:
    LD E,[HL]
    INC HL
    CALL PutInVoiceQueue
    DJNZ NextByte
    CALL HasVoiceRoom
    JP C,PlayFmStatement::LeaveVoice
    JP NextMacroCommand
.endproc

;; Divides.
;; In:    DE = the number, HL = what to divide it by
;; Out:   DE = the quotient, HL = the remainder
.proc DivideTicks
    ; HL = 0, DE = the negative of the divisor. The number moves from A and C into HL bit by bit, and the quotient
    ; after it.
    LD B,H
    LD C,L
    XOR A
    LD H,A
    LD L,A
    PUSH HL
    SBC HL,BC
    EX DE,HL
    ADD HL,HL
    LD A,H
    LD C,L
    POP HL
    LD B,$10
    NextBit:
    ADC HL,HL
    ADD HL,DE
    JR C,PutBit
    SBC HL,DE
    PutBit:
    RL C
    RLA
    DJNZ NextBit
    LD D,A
    LD E,C
    RET
.endproc

;; Multiplies.
;; In:    A/BC = the numbers
;; Out:   HL = the product, A = what is above it
;; Keeps: BC, D
;; Entry: IgnoreTie = the PSG strings' command &, which does nothing
.proc MultiplyByA
    LD E,8
    LD HL,0
    NextBit:
    ADD HL,HL
    RLA
    JR NC,NoCarry
    ADD HL,BC
    ADC A,0
    NoCarry:
    DEC E
    JP NZ,NextBit
    IgnoreTie:
    RET
.endproc

;; The command Y in a PSG string: checks its register and value, and does nothing.
;; In:    DE = the register, carry = set if one is given
;; Errors: Illegal function call
.proc IgnoreRegister
    JR NC,CheckByte::Fail
    LD A,E
    CP 201
    JR NC,CheckByte::Fail
    CALL CheckByte
    CALL ReadMacroCharacter
    CP ','
    JR NZ,CheckByte::Fail
    CALL ReadMacroNumber
    JR CheckByte
.endproc

;; The command Q in a PSG string: checks its number and does nothing.
;; In:    DE = the number, carry = set if one is given
;; Errors: Illegal function call for more than 8
.proc IgnoreGate
    JR C,HaveGate
    LD E,8
    HaveGate:
    LD A,E
    CP 9
    JR NC,CheckByte::Fail
    JR CheckByte
.endproc

;; The command Z in a PSG string, which is for the MSX-AUDIO: checks its number and does nothing.
;; In:    DE = the number, carry = set if one is given
;; Errors: Illegal function call
.proc IgnoreMidiByte
    JR NC,CheckByte::Fail
    JR CheckByte
.endproc

;; The command @ in a PSG string: checks its number and does nothing, except that `@W` waits as R does.
;; Errors: Illegal function call
.proc IgnoreVoice
    CALL ReadRequiredCharacter
    CP 'V'
    JR Z,IgnoreFineVolume
    CP 'W'
    JR Z,PsgWait
    CALL IsNumberStart
    JR C,CheckByte::Fail
    CALL ReadMacroNumber::FromCharacter
    LD A,E
    CP FM_VOICE_COUNT
    JR NC,CheckByte::Fail
.endproc

;; Checks that a number is not over 255.
;; In:    DE = the number
;; Out:   A = 0
;; Keeps: BC, DE, HL
;; Errors: Illegal function call
.proc CheckByte
    LD A,D
    OR A
    RET Z
    Fail:
    JP InternalError::IllegalFunctionCall
.endproc

;; The command @V in a PSG string: checks its number and does nothing.
;; Errors: Illegal function call for more than 127
.proc IgnoreFineVolume
    CALL ReadMacroCharacter
    RET Z
    CALL IsNumberStart
    JR C,CheckByte::Fail
    CALL ReadMacroNumber::FromCharacter
    LD A,E
    CP 128
    JR NC,CheckByte::Fail
    JR CheckByte
.endproc

;; The command @W in a PSG string: a rest, a quarter if no length is given.
;;
;; Without a length it is always a quarter, while the FM strings' `@W` takes the length of L, or of the tuplet, at the
;; end of a string.
;; Errors: Illegal function call
.proc PsgWait
    CALL ReadMacroCharacter
    JR Z,Quarter
    CALL IsNumberStart
    JR C,NoLength
    CALL ReadMacroNumber::FromCharacter
    JP PlayRest::HaveLength
    NoLength:
    CALL UnreadMacroCharacter
    Quarter:
    JP PlayQuarterRest
.endproc
