; retrocore: style=strict

;; PLAY'S COMMANDS FOR THE FM CHIP ($5C70-$605A)
;;
;; The strings for the FM channels have their own notes and rests, which can be shorter than their length (Q), tied (&)
;; and put in tuplets ({ and }), and commands for the voice, the volume and the chip's registers. M and S of the PSG do
;; nothing.
;;
;; Most routines drop their return address, <NextMacroCommand>, and go on at <SendLastByte>, which looks if there is
;; room in the queue for another packet before the next command.

;; The commands of the FM strings, for <RunMacro>: each letter, with bit 7 set if a number follows it, and its routine.
FmCommands:
    .byte 'A'
    .word PlayFmNote
    .byte '&'
    .word PlayTie
    .byte '{'
    .word StartTuplet
    .byte '}' | $80
    .word EndTuplet
    .byte 'Y' | $80
    .word PlayRegister
    .byte 'L' | $80
    .word PlayLength
    .byte 'Q' | $80
    .word PlayGate
    .byte 'V' | $80
    .word PlayFmVolume
    .byte 'O' | $80
    .word PlayOctave
    .byte '>'
    .word PlayOctaveUp
    .byte '<'
    .word PlayOctaveDown
    .byte 'Z' | $80
    .word PlayRegister::Fail
    .byte 'X'
    .word RunMacroVariable
    .byte 'R' | $80
    .word PlayFmRest
    .byte 'N' | $80
    .word PlayFmNumberedNote
    .byte 'T' | $80
    .word PlayTempo
    .byte '@'
    .word PlayVoiceCommand
    .byte 'M' | $80
    .word IgnoreEnvelopePeriod
    .byte 'S' | $80
    .word IgnoreEnvelopeShape
    .byte 0

;; The command @: sets the voice, 0 to 63. `@V` is <PlayFineVolume> and `@W` is <PlayWait>.
;; Errors: Illegal function call
.proc PlayVoiceCommand
    CALL ReadRequiredCharacter
    CP 'V'
    JR Z,PlayFineVolume
    CP 'W'
    JR Z,PlayWait
    CALL IsNumberStart
    JR C,PlayWait::Fail
    CALL ReadMacroNumber::FromCharacter
    CALL CheckByte
    LD A,E
    CP FM_VOICE_COUNT
    JR NC,PlayWait::Fail
    LD C,A

    ; The rhythm would only take 0 to 15, but has a command of its own.
    LD A,[PlayVoice]
    CALL IsRhythm
    JR NC,Send
    LD A,C
    CP 16
    JR NC,PlayWait::Fail
    Send:
    LD E,QUEUE_VOICE
    CALL PutInFmQueue
    LD E,C
    POP BC                              ; drop the return address
    JP SendLastByte
.endproc

;; The commands @V of an FM string and of the rhythm: sets a volume from 0 to 127, of which each 16 are 3 dB. For the
;; rhythm it is added to the drums' volumes, see <TickFineVolume>.
;; Errors: Illegal function call
.proc PlayFineVolume
    CALL ReadRequiredCharacter
    CALL IsNumberStart
    JR C,PlayWait::Fail
    CALL ReadMacroNumber::FromCharacter
    LD A,127
    SUB E
    JP M,PlayWait::Fail
    RRA
    LD C,A                              ; 0 is now the loudest
    CALL CheckByte
    LD E,QUEUE_FINE_VOLUME
    CALL PutInFmQueue
    LD E,C
    POP BC                              ; drop the return address
    JP SendLastByte
.endproc

;; The command @W: waits without a change, so that a note goes on.
;; Errors: Illegal function call
.proc PlayWait
    POP DE                              ; drop the return address
    CALL ReadWait
    LD E,QUEUE_WAIT
    JP SendCommand
    Fail:
    JP InternalError::IllegalFunctionCall
.endproc

;; Reads the length of `@W`, or takes that of a note if the string ends there. If anything but a length follows, it is
;; an error.
;; Out:   HL = its ticks
;; Errors: Illegal function call
.proc ReadWait
    CALL GetLength
    PUSH HL
    CALL ReadMacroCharacter
    JR Z,HaveLength
    PUSH BC
    CALL ReadMacroNumber::FromCharacter
    POP BC
    LD A,64
    CP E
    JR C,PlayWait::Fail
    CALL CheckByte
    OR E
    JR Z,PlayWait::Fail
    LD C,E
    HaveLength:
    POP HL
    JP ReadTicks::FromLength
.endproc

;; Tells whether a character can start a number.
;; In:    A = the character
;; Out:   carry = set if not
;; Keeps: A, BC, DE, HL
.proc IsNumberStart
    CP '+'
    RET Z
    CP '-'
    RET Z
    CP '='
    RET Z
    CP '0'
    RET C
    CP '9' + 1
    CCF
    RET
.endproc

;; The command Y: writes to a register of the FM chip, when the music gets there.
;; In:    DE = the register, carry = set if one is given
;; Entry: Fail = the command Z, which is for the MSX-AUDIO
;; Errors: Illegal function call
.proc PlayRegister
    JR NC,Fail
    LD A,E
    CALL IsFmRegister
    JR C,Fail
    CALL CheckByte
    PUSH DE
    CALL ReadRequiredCharacter
    CP ','
    JR NZ,Fail
    CALL ReadMacroNumber
    CALL CheckByte
    PUSH DE
    LD E,QUEUE_REGISTER
    CALL PutInFmQueue

    ; The register was under the value.
    POP HL
    EX [SP],HL
    LD E,L
    CALL PutInFmQueue
    POP DE
    POP BC                              ; drop the return address
    JP SendLastByte
    Fail:
    JP InternalError::IllegalFunctionCall
.endproc

;; The command V: sets the volume, 8 if none is given.
;; In:    DE = the number, carry = set if one is given
;; Errors: Illegal function call for more than 15
.proc PlayFmVolume
    JR C,HaveVolume
    LD E,8
    HaveVolume:
    CALL CheckByte
    LD A,E
    CP 16
    JR NC,IgnoreEnvelopePeriod::Fail
    Send:
    LD C,A
    LD E,QUEUE_VOLUME
    CALL PutInFmQueue
    LD E,C
    POP BC                              ; drop the return address
    JP SendLastByte
.endproc

;; The command V in the rhythm's string: sets the volume of drums without an accent, 8 if none is given.
;; In:    DE = the number, carry = set if one is given
;; Errors: Illegal function call for more than 15
.proc PlayDrumVolume
    JR C,HaveVolume
    LD E,8
    HaveVolume:
    CALL CheckByte
    LD A,E
    CP 16
    JR NC,IgnoreEnvelopePeriod::Fail
    LD A,$0F
    SUB E
    ADD A,A
    LD E,A
    JR PlayFmVolume::Send
.endproc

;; The command M in an FM string: checks its number and does nothing.
;; In:    DE = the number, carry = set if one is given
;; Errors: Illegal function call for 0
.proc IgnoreEnvelopePeriod
    RET NC
    LD A,E
    OR D
    RET NZ
    Fail:
    JP InternalError::IllegalFunctionCall
.endproc

;; The command S in an FM string: checks its number and does nothing.
;; In:    DE = the number, 1 if none is given
;; Errors: Illegal function call for more than 15
.proc IgnoreEnvelopeShape
    LD A,E
    CP 16
    JR NC,IgnoreEnvelopePeriod::Fail
    JP CheckByte
.endproc

;; The command Q: sets how much of a note is heard, in eighths, 8 if none is given.
;; In:    DE = the number, carry = set if one is given
;; Errors: Illegal function call for 0 or more than 8
.proc PlayGate
    JR C,HaveGate
    LD E,8
    HaveGate:
    LD A,E
    CP 9
    JR NC,IgnoreEnvelopePeriod::Fail
    LD L,STRING_GATE
    JP PlayLength::SetByte
.endproc

;; The command >: goes up an octave.
;; Errors: Illegal function call after the highest
.proc PlayOctaveUp
    LD L,VOICE_OCTAVE
    CALL FindPlayField
    LD A,[HL]
    INC A
    CP 9
    JR NC,IgnoreEnvelopePeriod::Fail
    LD [HL],A
    RET
.endproc

;; The command <: goes down an octave.
;; Errors: Illegal function call after the lowest
.proc PlayOctaveDown
    LD L,VOICE_OCTAVE
    CALL FindPlayField
    LD A,[HL]
    DEC A
    JR Z,IgnoreEnvelopePeriod::Fail
    LD [HL],A
    RET
.endproc

;; The command R of the FM strings and the rhythm's: a rest, a quarter if no length is given.
;; In:    DE = the length, carry = set if one is given
;; Errors: Illegal function call for 0 or more than 64
.proc PlayFmRest
    JR C,HaveLength
    LD E,4
    HaveLength:
    CALL CheckByte
    OR E
    JR Z,IgnoreEnvelopePeriod::Fail
    CP 65
    JR NC,IgnoreEnvelopePeriod::Fail

    ; Go on as a note of pitch 0.
    XOR A
    PUSH AF
    LD HL,PlayFmNote::HaveTicks
    PUSH HL
    LD L,VOICE_LENGTH
    CALL FindPlayField
    PUSH HL
    JP ReadTicks::CheckLength
.endproc

;; The command N: plays a note by its number, 1 to 96 from the lowest C sharp. 0 is one more note, below that.
;; In:    DE = the number, carry = set if one is given
;; Errors: Illegal function call
.proc PlayFmNumberedNote
    JR NC,IgnoreEnvelopePeriod::Fail
    CALL CheckByte
    LD A,E
    CP 97
    JR C,PlayFmNote::HaveNumber
    JP InternalError::IllegalFunctionCall
.endproc

;; The commands A to G: play a note, with an optional sharp or flat, length and dots.
;;
;; The queue gets a pitch, a second byte with 256ths of a semitone if it is not 0, and the ticks. If <PlayGate> cuts the
;; note short a rest follows.
;; In:    C = the letter
;; Entry: HaveNumber = with the note's number in A; HaveTicks = with the ticks in HL and the pitch on the stack
;; Errors: Illegal function call
.proc PlayFmNote
    CALL ReadNoteName
    LD L,VOICE_OCTAVE
    CALL FindPlayField
    LD D,12
    LD B,[HL]
    LD A,-12 & $FF
    NextOctave:
    ADD A,D
    DJNZ NextOctave
    LD D,A
    LD B,0
    LD HL,NoteOffsets
    ADD HL,BC
    LD A,[HL]
    RRCA                                ; it is for words
    ADD A,D
    HaveNumber:
    ADD A,12                            ; 48 is the C of octave 4 now
    LD D,A
    CALL ApplyTemperament               ; DE = the pitch in 256ths of a semitone
    PUSH DE
    CALL ReadTicks
    HaveTicks:
    PUSH HL

    ; If a tie follows, the note sounds up to the next. The tie is read again as a command.
    CALL ReadMacroCharacter
    JR Z,NoTie
    CP '&'
    PUSH AF
    CALL UnreadMacroCharacter
    POP AF
    JR Z,WholeTime
    NoTie:
    LD L,STRING_GATE
    CALL FindPlayField
    LD A,[HL]
    CP 8
    JR Z,WholeTime

    ; HL = the ticks times the gate / 8.
    POP DE
    PUSH DE
    LD B,A
    LD HL,0
    NextEighth:
    ADD HL,DE
    DJNZ NextEighth
    SRL H
    RR L
    SRL H
    RR L
    SRL H
    RR L
    POP DE                              ; the ticks of all

    ; HL = those with the key on, DE = the rest.
    EX DE,HL
    OR A
    SBC HL,DE
    EX DE,HL
    JR Z,SendWhole
    POP BC                              ; the pitch
    POP AF                              ; drop the return address
    PUSH DE
    LD E,B
    CALL PutInFmQueue
    LD A,B
    OR A
    LD E,C
    CALL NZ,PutInFmQueue
    LD E,L
    CALL PutInFmQueue
    LD E,H
    CALL PutInFmQueue
    POP HL
    LD E,QUEUE_REST
    JR SendCommand
    WholeTime:
    POP HL
    SendWhole:
    POP BC
    POP DE                              ; drop the return address
    LD E,B
    CALL PutInFmQueue
    LD A,B
    OR A
    JR Z,SendCommand::SendTicks
    LD E,C
.endproc

;; Puts a command and its ticks in the queue, and goes on with the string.
;; In:    E = the command, HL = the ticks
.proc SendCommand
    CALL PutInFmQueue
    SendTicks:
    LD E,L
    CALL PutInFmQueue
    LD E,H
.endproc

;; Puts the last byte of a packet in the queue, and goes on with the string if there is room for another packet, or else
;; with the next string.
;; In:    E = the byte
.proc SendLastByte
    CALL PutInFmQueue
    CALL HasVoiceRoom
    EI
    JP C,PlayFmStatement::LeaveVoice
    JP NextMacroCommand
.endproc

;; Gets the length of a note without one: that of its tuplet, or else the string's.
;; Out:   C = the length, HL = the address of the string's <VOICE_LENGTH>
.proc GetLength
    LD L,STRING_TUPLET
    CALL FindPlayField
    LD C,[HL]
    LD A,C
    OR A
    PUSH AF
    LD L,VOICE_LENGTH
    CALL FindPlayField
    POP AF
    RET NZ
    LD C,[HL]
    RET
.endproc

;; Reads the length of a note and its dots.
;; Out:   HL = the ticks
;; Entry: CheckLength = for <PlayFmRest> and <PlayDrums>, with the length in DE and the address of <VOICE_LENGTH> on the
;;   stack; FromLength = with the length in C and HL = that address; FromTempo = with HL = the address of <VOICE_TEMPO>
;; Errors: Illegal function call
.proc ReadTicks
    CALL GetLength
    PUSH HL
    CALL ReadMacroCharacter
    JR Z,HaveLength
    PUSH BC
    CALL ReadMacroNumber::FromCharacter
    POP BC
    CheckLength:
    LD A,64
    CP E
    JR C,PlayTie::Fail
    CALL CheckByte
    OR E
    JR Z,HaveLength
    LD C,E
    HaveLength:
    POP HL
    FromLength:
    INC HL
    FromTempo:
    LD A,[HL]
    LD B,0
    CALL MultiplyByA
    PUSH HL

    ; The ticks are TempoTicks / (tempo * length).
    LD DE,[TempoTicks]
    CALL DivideTicks

    ; What remains is a part of a tick. Work it out in 32nds, and add it to those of the notes before. When they
    ; make a tick this note gets it, so that all strings stay in time.
    EX DE,HL
    EX [SP],HL
    LD B,5
    NextHalf:
    SRL H
    RR L
    DJNZ NextHalf
    CALL DivideTicks
    CALL FindTickFraction
    LD L,[IX]
    LD H,0
    ADD HL,DE
    LD [IX],L
    LD DE,-32 & $FFFF
    ADD HL,DE
    JR NC,NoCarry
    LD [IX],L
    POP HL
    INC HL
    PUSH HL
    NoCarry:
    POP DE
    LD H,D
    LD L,E
    NextDot:
    CALL ReadMacroCharacter
    JR Z,Done
    CP '.'
    JR NZ,NoMoreDots

    ; Each dot adds half of what came before.
    SRL D
    RR E
    ADC HL,DE
    LD A,$E0                            ; it takes 13 bits
    AND H
    JR Z,NextDot
    XOR H
    LD H,A
    JR Done
    NoMoreDots:
    CALL UnreadMacroCharacter
    Done:
    RET
.endproc

;; Finds a string's byte of <TickFractions>.
;; Out:   IX = the address of the one of the string in <PlayVoice>
;; Keeps: BC, DE, HL
.proc FindTickFraction
    PUSH BC
    LD A,[PlayVoice]
    LD C,A
    LD B,0
    LD IX,TickFractions
    ADD IX,BC
    POP BC
    RET
.endproc

;; The command &: joins the next note to the last.
.proc PlayTie
    LD E,QUEUE_TIE
    POP BC                              ; drop the return address
    JP SendLastByte
    Fail:
    JP InternalError::IllegalFunctionCall
.endproc

;; The command {: gives the notes up to the } equal parts of one length, the string's or the number after the }.
;;
;; It counts them and works out one length for each, which has to be 64 or less.
;; Errors: Illegal function call
.proc StartTuplet
    LD L,STRING_TUPLET
    CALL FindPlayField
    LD A,[HL]

    ; This was to refuse one in another, but `LD` doesn't change the flags. The count below refuses it.
    JR NZ,PlayTie::Fail
    LD C,0
    LD HL,[MacroText]
    PUSH HL
    LD A,[MacroLength]
    PUSH AF
    Next:
    CALL ReadRequiredCharacter
    Check:
    CP 'N'
    JR Z,Count
    CP 'R'
    JR Z,Count
    CP 'A'
    JR C,NotNote
    CP 'G' + 1
    JR NC,NotNote
    Count:
    INC C
    JR Next
    NotNote:
    CP $7D                              ; {'}'}
    JR Z,End
    CP '{'
    JR Z,PlayTie::Fail
    CP '='                              ; skip a variable's name
    JR NZ,Next
    PUSH BC
    CALL ReadMacroVariable
    POP BC
    JR Check                            ; A is not the next character now, but what BASIC left there
    End:
    LD L,VOICE_LENGTH
    CALL FindPlayField
    LD E,[HL]
    LD D,0
    CALL ReadMacroCharacter
    JR Z,HaveLength
    CALL UnreadMacroCharacter
    CALL IsNumberStart
    JR C,HaveLength
    PUSH BC
    CALL ReadMacroNumber
    POP BC
    HaveLength:
    LD A,64
    CP E
    JR C,PlayTie::Fail
    CALL CheckByte
    LD A,C
    LD B,D
    LD C,E
    CALL MultiplyByA
    OR H
    JR NZ,PlayTie::Fail
    LD A,L
    CP 65
    JR NC,PlayTie::Fail
    PUSH AF
    LD L,STRING_TUPLET
    CALL FindPlayField
    POP AF
    LD [HL],A

    ; Go back to the first note.
    POP AF
    LD [MacroLength],A
    POP HL
    LD [MacroText],HL
    RET
.endproc

;; The command }: ends a tuplet. The number after it was used by <StartTuplet>.
;; Errors: Illegal function call if there is none
.proc EndTuplet
    LD L,STRING_TUPLET
    CALL FindPlayField
    LD A,[HL]
    OR A
    JR Z,FailDrums
    LD [HL],0
    RET
.endproc

;; The commands of the rhythm's string, for <RunMacro>: each letter, with bit 7 set if a number follows it, and its
;; routine.
RhythmCommands:
    .byte 'B'
    .word PlayDrums
    .byte 'S'
    .word PlayDrums
    .byte 'M'
    .word PlayDrums
    .byte 'C'
    .word PlayDrums
    .byte 'H'
    .word PlayDrums
    .byte 'R' | $80
    .word PlayFmRest
    .byte '@'
    .word PlayAccentVolume
    .byte 'T' | $80
    .word PlayTempo
    .byte 'Y' | $80
    .word PlayRegister
    .byte 'V' | $80
    .word PlayDrumVolume
    .byte 'X'
    .word RunMacroVariable
    .byte 0

;; The letters of the drums, and their bits.
DrumLetters:
    .byte "BSMCH"
    .byte $10, $08, $04, $02, $01

;; Reports Illegal function call.
.proc FailDrums
    JP InternalError::IllegalFunctionCall
.endproc

;; The commands B, S, M, C and H: play the bass drum, the snare drum, the tom-tom, the cymbal and the hi-hat together,
;; as far as they follow each other. A ! after one gives it an accent. A length has to follow.
;; Errors: Illegal function call
.proc PlayDrums
    ; C = the drums, B = those with an accent.
    LD BC,0
    CALL UnreadMacroCharacter
    NextLetter:
    CALL ReadRequiredCharacter
    CALL IsNumberStart
    JR NC,HaveDrums
    PUSH BC
    LD HL,DrumLetters
    LD BC,5
    CPIR
    JR NZ,FailDrums
    LD C,4                              ; from after the letter to its bit
    ADD HL,BC
    LD D,[HL]
    POP BC
    CALL ReadRequiredCharacter
    CP '!'
    PUSH AF
    CALL NZ,UnreadMacroCharacter
    POP AF
    JR NZ,NoAccent
    LD A,D
    OR B
    LD B,A
    NoAccent:
    LD A,D
    OR C
    LD C,A
    JR NextLetter
    HaveDrums:
    INC C
    DEC C
    JR Z,FailDrums
    LD A,QUEUE_DRUMS
    OR C
    PUSH AF
    PUSH BC

    ; Read the length as that of a note. That comes back to the next lines.
    LD HL,PlayDrums::HaveTicks
    PUSH HL
    LD L,VOICE_LENGTH
    CALL FindPlayField
    PUSH HL
    CALL UnreadMacroCharacter
    CALL ReadMacroNumber
    JP ReadTicks::CheckLength
    HaveTicks:
    POP BC
    POP AF
    POP DE                              ; drop the return address
    LD E,A
    CALL PutInFmQueue
    LD E,B
    JP SendCommand
.endproc

;; The command @ in the rhythm's string: `@A` sets the volume of drums with an accent, 0 to 15, and `@V` is
;; <PlayFineVolume>.
;; Errors: Illegal function call
.proc PlayAccentVolume
    CALL ReadRequiredCharacter
    CP 'V'
    JP Z,PlayFineVolume
    CP 'A'
    JR NZ,FailDrums
    CALL ReadRequiredCharacter
    CALL IsNumberStart
    JR C,Fail
    CALL ReadMacroNumber::FromCharacter
    CALL CheckByte
    LD A,E
    CP 16
    JR NC,Fail
    LD A,$0F
    SUB E
    ADD A,A
    LD C,A
    LD E,QUEUE_ACCENT_VOLUME
    CALL PutInFmQueue
    LD E,C
    POP BC                              ; drop the return address
    JP SendLastByte
    Fail:
    JP InternalError::IllegalFunctionCall
.endproc
