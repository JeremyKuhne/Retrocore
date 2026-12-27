; retrocore: style=strict

;; SOUND and PLAY.
;;
;; PLAY's music is played by the BIOS from a queue for each of the three voices. A note goes there as a packet: 2 bytes
;; with its length in the lower 13 bits and the number of bytes that follow in the upper 3; then the volume with bit 7
;; set, the envelope's period if it has bit 6, and the tone's period if it is a note.

;; The SOUND statement: writes to a register of the sound chip.
;;
;; In: HL = the text after SOUND
;; Errors: Illegal function call
.proc SoundStatement
    CALL EvaluateByte
    CP 14
    JP NC,IllegalFunctionCall
    PUSH AF
    RST $08                             ; CheckNextCharacter
    .byte ','
    CALL EvaluateByte
    POP AF
    CP 7
    JR NZ,WriteRegister
    RES 6,E                             ; the mixer: its two top bits set the directions of the ports
    SET 7,E
    WriteRegister:
    JP Bios::WritePsg
.endproc

;; The string that takes the place of an empty one, which would be skipped without being counted as ended, so that
;; `PLAY` would never end.
BlankMusic:
    .byte " "

;; The PLAY statement: turns up to three strings of commands into notes for the voices.
;;
;; The voices take turns. A voice's string runs until its queue has no room for another packet; the stack with its place
;; in the strings is then kept in the voice's control block, and the next voice goes on from its own.
;;
;; In: HL = the text after PLAY
;; Entry: LeaveVoice = from the note commands when the queue is full, EndString = from <RunMacro> at the end of the
;;   strings
;; Errors: Syntax error, Type mismatch, Illegal function call
.proc PlayStatement
    CALL HookPlayStatement
    PUSH HL
    LD HL,PlayCommands
    LD [MacroCommands],HL
    LD A,0
    LD [PlayStringCount],A
    LD HL,-10 & $FFFF
    ADD HL,SP
    LD [PlaySavedStack],HL
    POP HL
    PUSH AF

    ; Evaluate the strings, and put each one's length and address in its voice's block.
    NextString:
    CALL EvaluateExpression
    EX [SP],HL
    PUSH HL
    CALL FreeStringOperand
    CALL LoadBcde
    LD A,E
    OR A
    JR NZ,HaveString

    ; An empty string: BC and DE as for BlankMusic.
    LD E,1
    LD BC,BlankMusic
    LD D,C
    LD C,B
    HaveString:
    POP AF
    PUSH AF
    CALL Bios::VoiceBuffer
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    LD [HL],C
    INC HL

    ; The stack kept for it is 4 bytes: the zero that ends the strings, and a length.
    LD D,H
    LD E,L
    LD BC,VOICE_STACK_END-VOICE_STRING-6
    ADD HL,BC
    EX DE,HL
    LD [HL],E
    INC HL
    LD [HL],D
    POP BC
    POP HL
    INC B
    LD A,B
    CP 3
    JR NC,HaveStrings
    DEC HL
    RST $10                             ; GetNextCharacter
    JR Z,EndMissing
    PUSH BC
    RST $08                             ; CheckNextCharacter
    .byte ','
    JR NextString

    ; The voices without a string end at once.
    EndMissing:
    LD A,B
    LD [PlayVoice],A
    CALL EndVoice
    INC B
    LD A,B
    CP 3
    JR C,EndMissing
    HaveStrings:
    DEC HL
    RST $10                             ; GetNextCharacter
    JP NZ,SyntaxError
    PUSH HL
    NextTurn:
    XOR A
    NextVoice:
    PUSH AF
    LD [PlayVoice],A
    LD B,A
    CALL HasVoiceRoom                   ; a packet takes up to 7 bytes
    JP C,VoiceDone                      ; no room: the next voice
    LD A,B
    CALL Bios::VoiceBuffer
    LD A,[HL]
    OR A
    JP Z,VoiceDone                      ; its string has ended

    ; Put the voice's string and stack back.
    LD [MacroLength],A
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD [MacroText],DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    PUSH HL
    LD L,VOICE_STACK_END
    CALL Bios::VoiceField
    PUSH HL
    LD HL,[PlaySavedStack]
    DEC HL
    POP BC
    DI
    CALL MoveBlockUp
    POP DE
    LD H,B
    LD L,C
    LD SP,HL
    EI
    LD A,$FF
    LD [MacroIsPlay],A
    JP NextMacroCommand
    LeaveVoice:
    LD A,[MacroLength]
    OR A
    JR NZ,SaveVoice
    EndString:
    CALL EndVoice

    ; Keep the voice's place in the string, and what is on the stack since <PlaySavedStack>.
    SaveVoice:
    LD A,[PlayVoice]
    CALL Bios::VoiceBuffer
    LD A,[MacroLength]
    LD [HL],A
    INC HL
    LD DE,[MacroText]
    LD [HL],E
    INC HL
    LD [HL],D
    LD HL,0
    ADD HL,SP
    EX DE,HL
    LD HL,[PlaySavedStack]
    DI
    LD SP,HL
    POP BC
    POP BC
    POP BC
    PUSH HL
    OR A
    SBC HL,DE
    JR Z,NothingKept
    LD A,$F0
    AND L
    OR H
    JP NZ,IllegalFunctionCall           ; more than 15 bytes: strings too deep in each other
    LD L,VOICE_STACK_END
    CALL Bios::VoiceField
    POP BC
    DEC BC
    CALL MoveBlockUp
    POP HL
    DEC HL
    LD [HL],B
    DEC HL
    LD [HL],C
    JR VoiceDone
    NothingKept:
    POP BC
    POP BC
    VoiceDone:
    EI
    POP AF
    INC A
    CP 3
    JP C,NextVoice
    DI
    LD A,[BreakFlag]
    CP 3
    JR Z,Stop                           ; CTRL+STOP

    ; After the first turn, the music can start.
    LD A,[PlayStringCount]
    RLCA
    JR C,CheckEnded
    LD HL,PlaysWaiting
    INC [HL]
    CALL Bios::StartMusic
    CheckEnded:
    EI
    LD HL,PlayStringCount
    LD A,[HL]
    OR $80
    LD [HL],A
    CP $83                              ; all three voices have ended?
    JP NZ,NextTurn
    Finish:
    POP HL
    RET
    Stop:
    CALL Bios::InitializeSound
    JR Finish
.endproc

;; Ends the music of the voice in <PlayVoice>, and counts it in <PlayStringCount>.
;; Keeps: BC, HL
.proc EndVoice
    LD A,[PlayStringCount]
    INC A
    LD [PlayStringCount],A
    LD E,$FF                            ; the byte that ends a voice
.endproc

;; Puts a byte in the queue of the voice in <PlayVoice>, waiting for room.
;;
;; In: E = the byte
;; Keeps: BC, DE, HL
.proc PutInVoiceQueue
    PUSH HL
    PUSH BC
    TryAgain:
    PUSH DE
    LD A,[PlayVoice]
    DI
    CALL Bios::PutInQueue
    EI
    POP DE
    JR Z,TryAgain
    POP BC
    POP HL
    RET
.endproc

;; Tells whether the queue of the voice in <PlayVoice> has room for a packet.
;;
;; Out: carry = set if not
;; Keeps: BC
.proc HasVoiceRoom
    LD A,[PlayVoice]
    PUSH BC
    DI
    CALL Bios::QueueRoom
    EI
    POP BC
    CP 8
    RET
.endproc

;; PLAY's commands, for <RunMacro>.
PlayCommands:
    .byte 'A'
    .word PlayNote
    .byte 'B'
    .word PlayNote
    .byte 'C'
    .word PlayNote
    .byte 'D'
    .word PlayNote
    .byte 'E'
    .word PlayNote
    .byte 'F'
    .word PlayNote
    .byte 'G'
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
    .byte 0

;; Where each note is in <NotePeriods>, from A flat, by twice the letter's number, less one, and one less again for a
;; flat.
NoteOffsets:
    .byte 16, 18, 20 ; A flat, A, A sharp
    .byte 22, 0 ; B, B sharp
    .byte 0, 2 ; C, C sharp
    .byte 4, 6 ; D, D sharp
    .byte 8, 10 ; E, E sharp
    .byte 10, 12 ; F, F sharp
    .byte 14, 16 ; G, G sharp

;; The periods of the tones of octave 1, from C.
NotePeriods:
    .word 3421, 3228, 3047, 2876, 2715, 2562, 2419, 2283, 2155, 2034, 1920, 1812

;; The command V: sets the volume, 8 if none is given.
;;
;; In: DE = the number, carry = set if one is given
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
    XOR A
    OR D
    JR NZ,FailCommand
    LD L,VOICE_VOLUME
    CALL Bios::VoiceField
    LD A,$40
    AND [HL]
    OR E
    LD [HL],A
    RET
.endproc

;; The command M: sets the envelope's period, 255 if none is given.
;;
;; In: DE = the number, carry = set if one is given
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
    CALL Bios::VoiceField
    PUSH HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    RST $20                             ; CompareHlDe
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
;;
;; In: DE = its shape, 1 if none is given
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
;;
;; In: DE = the number, carry = set if one is given
;; Entry: SetByte = sets the voice's byte at L to DE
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
    CALL Bios::VoiceField
    XOR A
    OR D
    JR NZ,FailCommand
    OR E
    JR Z,FailCommand
    LD [HL],A
    RET
.endproc

;; Reports Illegal function call for a command.
.proc FailCommand
    CALL IllegalFunctionCall
.endproc

;; The command T: sets the tempo, in quarters a minute, 120 if none is given.
;;
;; In: DE = the number, carry = set if one is given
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
;;
;; In: DE = the number, carry = set if one is given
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

;; The command R: a rest, a quarter if no length is given.
;;
;; In: DE = the length, carry = set if one is given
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
    CALL Bios::VoiceField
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
;;
;; In: DE = the number, carry = set if one is given
;; Errors: Illegal function call
.proc PlayNumberedNote
    JR NC,FailCommand
    XOR A
    OR D
    JR NZ,FailCommand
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
    ADD A,A                             ; C = the note's place in NotePeriods
    LD C,A
    JP PlayNote::WithPitch
.endproc

;; The commands A to G: play a note, with an optional sharp or flat, length and dots.
;;
;; In: C = the letter
;; Entry: WithPitch = with the octave in E and BC = the place in <NotePeriods>, WithLength = for <PlayRest>, with the
;;   length in DE and the stack as here
;; Errors: Illegal function call for a length over 64
.proc PlayNote
    LD B,C
    LD A,C
    SUB '@'
    ADD A,A
    LD C,A                              ; C = twice the letter's number
    CALL ReadMacroCharacter
    JR Z,Natural
    CP '#'
    JR Z,HaveNote
    CP '+'
    JR Z,HaveNote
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
    HaveNote:
    LD L,VOICE_OCTAVE
    CALL Bios::VoiceField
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
    CALL IllegalFunctionCall
    HavePeriod:
    ADC A,E
    LD E,A
    ADC A,D
    SUB E
    LD D,A
    PUSH DE
    LD L,VOICE_LENGTH
    CALL Bios::VoiceField
    LD C,[HL]                           ; the voice's length, if none is given
    PUSH HL
    CALL ReadMacroCharacter
    JR Z,HaveLength
    CALL ReadMacroNumber::Digits
    WithLength:
    LD A,$40
    CP E
    JR C,Fail
    XOR A
    OR D
    JR NZ,Fail
    OR E
    JR Z,HaveLength
    LD C,E

    ; The time is <TimeUnits> / (length * tempo), in interrupts.
    HaveLength:
    POP HL
    LD D,0
    LD B,D
    INC HL
    LD E,[HL]                           ; E = the tempo
    PUSH HL
    CALL MultiplyUnsigned
    EX DE,HL
    CALL IntegerToSingle::IntegerInHlToSingle
    CALL StoreInArgument
    LD HL,TimeUnits
    CALL LoadSingle
    CALL DivideDouble
    CALL CintFunction
    LD D,H
    LD E,L
    NextDot:
    CALL ReadMacroCharacter
    JR Z,HaveTime
    CP '.'
    JR NZ,NoMoreDots

    ; Each dot adds half of what came before.
    SRL D
    RR E
    ADC HL,DE
    LD A,$E0
    AND H
    JR Z,NextDot                        ; it takes 13 bits
    XOR H
    LD H,A
    JR HaveTime
    NoMoreDots:
    CALL UnreadMacroCharacter
    HaveTime:
    LD DE,5                             ; at least 5
    RST $20                             ; CompareHlDe
    JR C,StoreTime
    EX DE,HL

    ; The packet: HL = its first byte, C = its length.
    StoreTime:
    LD BC,(VOICE_PACKET+1-VOICE_TEMPO) & $FFFF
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
    .byte $FE                           ; CP n: skips the next byte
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
    CALL Bios::VoiceField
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
    LD BC,VOICE_VOLUME-VOICE_PACKET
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
    JP C,PlayStatement::LeaveVoice
    JP NextMacroCommand
.endproc

;; The interrupts in a whole note at a tempo of 1: 14400, or 12000 where there are 50 a second.
TimeUnits:
    .if MODEL = MODEL_CX5M || MODEL = MODEL_NMS8250
    .byte $00, $00, $45, $12
    .else
    .byte $40, $00, $45, $14
    .endif
