; retrocore: style=strict

;; The loudspeaker, and BASIC's `BEEP`.

;; Makes a tone.
;;
;; Half a wave takes 4 T-states for each of HL, and about 120 more. The two lowest bits of HL are made of NOPs, by where
;; the wave's loop starts, and the rest by counting.
;;
;; Interrupts are on when it returns.
;; In: HL = half a wave's length in T-states, divided by 4, less 30; DE = the waves, less 1
;; Out: DE = 0
;; Also: BEEPER (SPECROM)
.proc Beep
    DI
    LD A,L
    SRL L
    SRL L
    CPL
    AND 3
    LD C,A
    LD B,0
    LD IX,WaveWithThree
    ADD IX,BC
    LD A,[BorderColor]
    AND $38
    RRCA                                ; the border's color, where the port has it
    RRCA
    RRCA
    OR TAPE_OUTPUT
    ;; Also: BE_IX_3 (SPECROM)
    WaveWithThree:
    NOP
    ;; Also: BE_IX_2 (SPECROM)
    WaveWithTwo:
    NOP
    ;; Also: BE_IX_1 (SPECROM)
    WaveWithOne:
    NOP
    ;; Also: BE_IX_0 (SPECROM)
    WaveWithoutNops:
    INC B
    INC C
    ;; Also: BE_H_L_LP (SPECROM)
    Count:
    DEC C
    JR NZ,Count
    LD C,$3F
    DEC B
    JP NZ,Count
    XOR SPEAKER
    OUT [UlaPort],A
    LD B,H                              ; the next half wave's length again
    LD C,A
    BIT 4,A
    JR NZ,SecondHalf                    ; half a wave more
    LD A,D
    OR E
    JR Z,Done
    LD A,C
    LD C,L
    DEC DE
    JP [IX]                             ; the next wave
    ;; Also: BE_AGAIN (SPECROM)
    SecondHalf:
    LD C,L
    INC C                               ; the first half took a little longer
    JP [IX]
    ;; Also: BE_END (SPECROM)
    Done:
    EI
    RET
.endproc

;; The BEEP statement: plays a note.
;;
;; The pitch is a count of semitones from middle C. Its whole part finds the frequency in <NoteFrequencies>, and what is
;; left raises that in proportion, by about a semitone for 1.
;;
;; In: CalculatorStack = the time, in seconds, and the pitch
;; Errors: Integer out of range
;; Also: BEEP (SPECROM)
.proc BeepStatement
    RST $28                             ; time, pitch
    .byte CalcOp::DUPLICATE             ; time, pitch, pitch
    .byte CalcOp::INT                   ; time, pitch, i
    .byte CalcOp::STORE+0
    .byte CalcOp::SUBTRACT              ; time, the part p of a semitone
    .byte CalcOp::NUMBER,$EC,$6C,$98,$1F,$F5 ; 0.05776226505 is ln(2)/12, the slope of 2^(p/12) at 0
    .byte CalcOp::MULTIPLY
    .byte CalcOp::ONE
    .byte CalcOp::ADD                   ; time, 1+0.0577p
    .byte CalcOp::END

    ; i has to be a small integer, from -128 to 127.
    LD HL,CalculatorCells
    LD A,[HL]                           ; 0 for an integer in its short form
    AND A
    JR NZ,IntegerOutOfRange
    INC HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    LD A,B
    RLA
    SBC A,A                             ; $FF for a negative one
    CP C
    JR NZ,IntegerOutOfRange
    INC HL
    CP [HL]
    JR NZ,IntegerOutOfRange

    ; From -60 semitones, from middle C. Above 69, half a wave's length comes out below 0, which <GetWord> refuses.
    LD A,B
    ADD A,60
    JP P,InRange
    JP PO,IntegerOutOfRange
    ;; Also: BE_i_OK (SPECROM)
    InRange:
    LD B,<-6                            ; the octave, to multiply by a power of 2
    ;; Also: BE_OCTAVE (SPECROM)
    NextOctave:
    INC B
    SUB 12
    JR NC,NextOctave
    ADD A,12
    PUSH BC
    LD HL,NoteFrequencies
    CALL GetCell
    CALL PushNumber                     ; time, 1+0.0577p, the note's frequency in the middle octave
    RST $28
    .byte CalcOp::MULTIPLY              ; time, the frequency
    .byte CalcOp::END
    POP AF
    ADD A,[HL]                          ; the exponent
    LD [HL],A
    RST $28                             ; time, f
    .byte CalcOp::STORE+0
    .byte CalcOp::DELETE
    .byte CalcOp::DUPLICATE
    .byte CalcOp::END
    CALL GetByte                        ; the time, in whole seconds, rounded
    CP 11
    JR NC,IntegerOutOfRange

    ; The waves, and half a wave's length.
    RST $28
    .byte CalcOp::RECALL+0
    .byte CalcOp::MULTIPLY              ; f times the time: the waves
    .byte CalcOp::RECALL+0
    .byte CalcOp::NUMBER,$80,$43,$55,$9F,$80 ; 437500 is a 3.5 MHz clock's T-states, divided by 8
    .byte CalcOp::EXCHANGE
    .byte CalcOp::DIVIDE
    .byte CalcOp::NUMBER,$35,$71        ; 30.125 is a wave's 241 T-states of work, divided by 8
    .byte CalcOp::SUBTRACT              ; waves, length
    .byte CalcOp::END
    CALL GetWord
    PUSH BC
    CALL GetWord
    POP HL
    LD D,B
    LD E,C
    LD A,D
    OR E
    RET Z                               ; none
    DEC DE
    JP Beep
.endproc

;; Reports the error `Integer out of range`.
;; Also: REPORT_B (SPECROM)
.proc IntegerOutOfRange
    RST $08
    .byte ErrorCode::INTEGER_OUT_OF_RANGE
.endproc

;; The frequencies of the twelve notes from middle C, in Hz.
NoteFrequencies:
    .byte $89,$02,$D0,$12,$86           ; 261.626, C
    .byte $89,$0A,$97,$60,$75           ; 277.183, C#
    .byte $89,$12,$D5,$17,$1F           ; 293.665, D
    .byte $89,$1B,$90,$41,$02           ; 311.127, D#
    .byte $89,$24,$D0,$53,$CA           ; 329.628, E
    .byte $89,$2E,$9D,$36,$B1           ; 349.228, F
    .byte $89,$38,$FF,$49,$3E           ; 369.994, F#
    .byte $89,$43,$FF,$6A,$73           ; 391.995, G
    .byte $89,$4F,$A7,$00,$54           ; 415.305, G#
    .byte $89,$5C,$00,$00,$00           ; 440.000, A
    .byte $89,$69,$14,$F6,$24           ; 466.164, A#
    .byte $89,$76,$F1,$10,$05           ; 493.883, B

;; Gets a program's name from an expression, with its last character marked. Nothing calls it: it is what is left of the
;; ZX81's ROM.
.proc GetProgramName
    CALL Evaluate
    LD A,[Flags]
    ADD A,A
    JP M,GetNumber::Nonsense            ; a number
    POP HL
    RET NC                              ; the syntax is being checked
    PUSH HL
    CALL PopFive
    LD H,D
    LD L,E
    DEC C
    RET M                               ; no characters
    ADD HL,BC
    SET 7,[HL]
    RET
.endproc
