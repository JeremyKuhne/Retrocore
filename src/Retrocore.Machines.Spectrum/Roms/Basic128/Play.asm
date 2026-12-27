; retrocore: style=strict

;; PLAY: up to eight strings of notes and commands, for the sound chip's three channels and for MIDI devices on the
;; RS232 port.
;;
;; While it works, interrupts are off, IY points to a <PlayArea> in the workspace, and IX to the <PlayChannel> of one
;; string. Time goes by in 96ths of a whole note, a 24th of a crotchet, each <PlayArea::TEMPO> times 26 T-states long.

;; Plays the strings, once they have been read.
;; In: B = how many there are; the calculator's stack has them
;; Errors: BREAK into program, Invalid note name, Note out of range, Number too big, Out of memory, Out of range,
;; Too many brackets, Too many tied notes
.proc PlayStrings
    DI
    PUSH BC
    LD DE,.sizeof(PlayChannel)
    LD HL,.sizeof(PlayArea)
    AddChannel:
    ADD HL,DE
    DJNZ AddChannel
    LD C,L
    LD B,H
    CallBasic Basic48::Restart30
    DI
    PUSH DE
    POP IY                              ; IY = the room's first byte
    PUSH HL
    POP IX                              ; IX = its last
    LD [IY+PlayArea::SILENT],$FF        ; no channel plays yet
    ;; Sets up a channel, from the last one to the first.
    NextChannel:
    LD BC,-.sizeof(PlayChannel) & $FFFF
    ADD IX,BC
    LD [IX+PlayChannel::OCTAVE],5*12    ; middle C's
    LD [IX+PlayChannel::MIDI_CHANNEL],NO_MIDI
    LD [IX+PlayChannel::VOLUME],15
    LD [IX+PlayChannel::LENGTH_VALUE],5 ; a crotchet
    LD [IX+PlayChannel::TIED],0
    LD [IX+PlayChannel::REPEATS],0
    LD [IX+PlayChannel::OPEN_DEPTH],0
    LD [IX+PlayChannel::CLOSE_DEPTH],$FF ; none
    LD [IX+PlayChannel::CLOSES],0
    LD [IX+PlayChannel::CLOSES+1],0
    CallBasic Basic48::PopFive          ; DE = the string, BC = its length
    DI
    LD [IX+PlayChannel::TEXT],E
    LD [IX+PlayChannel::TEXT+1],D
    LD [IX+PlayChannel::OPENS],E        ; the string's start is as an open bracket
    LD [IX+PlayChannel::OPENS+1],D
    EX DE,HL
    ADD HL,BC
    LD [IX+PlayChannel::TEXT_END],L
    LD [IX+PlayChannel::TEXT_END+1],H

    ; The area has the channel's address.
    POP BC
    PUSH BC
    DEC B
    LD C,B
    LD B,0
    SLA C
    PUSH IY
    POP HL
    ADD HL,BC
    PUSH IX
    POP BC
    LD [HL],C
    INC HL
    LD [HL],B
    OR A
    RL [IY+PlayArea::SILENT]            ; a 0: the channel plays
    POP BC
    DEC B
    PUSH BC
    LD [IX+PlayChannel::NUMBER],B
    JR NZ,NextChannel
    POP BC
.endproc

;; Plays what the channels have in them.
;; In: IY = the <PlayArea>
.proc PlayChannels
    LD [IY+PlayArea::TEMPO],<START_TEMPO ; 120 crotchets a minute
    LD [IY+PlayArea::TEMPO+1],>START_TEMPO
    PUSH IY
    POP HL
    LD BC,PlayArea::TEMPO_PROGRAM
    ADD HL,BC
    EX DE,HL
    LD HL,TempoProgram
    LD BC,IsBreakDown - TempoProgram
    LDIR
    LD D,SoundRegister::MIXER
    LD E,%11111000                      ; tones on, noise off
    CALL WriteSoundRegister
    LD D,SoundRegister::ENVELOPE_PERIOD
    LD E,$FF
    CALL WriteSoundRegister
    INC D
    CALL WriteSoundRegister
    JR PlayAll
.endproc

;; Calculates <PlayArea::TEMPO> from four times the crotchets in a minute. It runs in the workspace, as its operations
;; are the other ROM's.
TempoProgram:
    RST $28
    .byte CalcOp::TEN
    .byte CalcOp::EXCHANGE
    .byte CalcOp::DIVIDE                ; 10/x: the seconds in a 24th of a crotchet
    .byte CalcOp::NUMBER,$DF,$75,$F4,$38,$75 ; 0.00000733 seconds: 26 T-states
    .byte CalcOp::DIVIDE
    .byte CalcOp::END
    RET

;; Tests for BREAK: SPACE with CAPS SHIFT.
;; Out: carry = clear if it is down
.proc IsBreakDown
    LD A,SPACE_ROW
    IN A,[UlaPort]
    RRA
    RET C
    LD A,CAPS_SHIFT_ROW
    IN A,[UlaPort]
    RRA
    RET
.endproc

;; Starts to go through <PlayArea::LENGTHS>, as <StartAtChannels> does through the channels.
;; Out: HL = the first address in it
.proc StartAtLengths
    LD BC,PlayArea::LENGTHS
    JR StartAtChannels::SetPointer
.endproc

;; Starts to go through <PlayArea::CHANNELS>.
;;
;; The channels' bits come out of <PlayArea::BITS_LEFT>, a 1 for one that is silent, while a 1 goes left in
;; <PlayArea::CHANNEL_BIT> up to the end.
;; Out: HL = the first address in it
.proc StartAtChannels
    LD BC,PlayArea::CHANNELS
    SetPointer:
    PUSH IY
    POP HL
    ADD HL,BC
    LD [IY+PlayArea::POINTER],L
    LD [IY+PlayArea::POINTER+1],H
    LD A,[IY+PlayArea::SILENT]
    LD [IY+PlayArea::BITS_LEFT],A
    LD [IY+PlayArea::CHANNEL_BIT],1
    RET
.endproc

;; Gets a channel's address.
;; In: HL = where it is, in <PlayArea::CHANNELS>
;; Out: IX = the <PlayChannel>
.proc GetChannel
    LD E,[HL]
    INC HL
    LD D,[HL]
    PUSH DE
    POP IX
    RET
.endproc

;; Goes on to the next channel's address, or its length's.
;; Out: HL = where it is
.proc GoToNextChannel
    LD L,[IY+PlayArea::POINTER]
    LD H,[IY+PlayArea::POINTER+1]
    INC HL
    INC HL
    LD [IY+PlayArea::POINTER],L
    LD [IY+PlayArea::POINTER+1],H
    RET
.endproc

;; Plays all the strings, up to their ends.
.proc PlayAll
    CALL StartAtChannels
    NextText:
    RR [IY+PlayArea::BITS_LEFT]
    JR C,TextDone
    CALL GetChannel
    CALL DoCommands                     ; up to the first note
    TextDone:
    SLA [IY+PlayArea::CHANNEL_BIT]
    JR C,StartNotes
    CALL GoToNextChannel
    JR NextText
    StartNotes:
    CALL FindShortestLength
    PUSH DE
    CALL StartAllNotes
    POP DE
    Next:
    LD A,[IY+PlayArea::SILENT]
    CP $FF
    JR NZ,GoOn
    CALL EndSound                       ; every channel is at its end
    EI
    RET
    GoOn:
    DEC DE                              ; <GoOnWithNotes> has waited for this one, or does it later
    CALL WaitForTime
    CALL GoOnWithNotes
    CALL FindShortestLength
    JR Next
.endproc

;; The letters of the commands, in the opposite order of <CommandRoutines>.
CommandLetters:
    .byte "HZYXWUVMT)(NO!"

;; Gets the next character of the string.
;; Out: A = the character; carry = set at the end
.proc NextPlayCharacter
    CALL GetPlayCharacter
    RET C
    INC [IX+PlayChannel::TEXT]
    RET NZ
    INC [IX+PlayChannel::TEXT+1]
    RET
.endproc

;; Gets a note, or a rest. At the end of the string, the channel gets silent.
;;
;; `#` and `$` before the letter are a semitone up and down, and a capital is an octave up.
;; Out: A = the semitones from the octave's C, or <REST>; at the string's end neither, and the channel's bit in
;; <PlayArea::SILENT> is set
;; Errors: Invalid note name
.proc GetNote
    PUSH HL
    LD C,0
    Next:
    CALL NextPlayCharacter
    JR C,AtEnd
    CP '&'
    JR NZ,NotRest
    LD A,REST
    Done:
    POP HL
    RET
    AtEnd:
    LD A,[IY+PlayArea::CHANNEL_BIT]
    OR [IY+PlayArea::SILENT]
    LD [IY+PlayArea::SILENT],A
    JR Done
    NotRest:
    CP '#'
    JR NZ,NotSharp
    INC C
    JR Next
    NotSharp:
    CP '$'
    JR NZ,Letter
    DEC C
    JR Next
    Letter:
    BIT CASE_BIT,A
    JR NZ,Small
    PUSH AF
    LD A,12
    ADD A,C
    LD C,A
    POP AF
    Small:
    AND ~$20 & $FF
    SUB 'A'
    JP C,InvalidNote
    CP 7
    JP NC,InvalidNote
    PUSH BC
    LD B,0
    LD C,A
    LD HL,NoteSemitones
    ADD HL,BC
    LD A,[HL]
    POP BC
    ADD A,C
    POP HL
    RET
.endproc

;; Reads a number from the string.
;; Out: BC = the number, 0 if there are no digits
;; Errors: Number too big
.proc GetPlayNumber
    PUSH HL
    PUSH DE
    LD L,[IX+PlayChannel::TEXT]
    LD H,[IX+PlayChannel::TEXT+1]
    LD DE,0
    Next:
    LD A,[HL]
    CP '0'
    JR C,Done
    CP '9'+1
    JR NC,Done
    INC HL
    PUSH HL
    CALL MultiplyBy10
    SUB '0'
    LD H,0
    LD L,A
    ADD HL,DE
    JR C,TooBig
    EX DE,HL
    POP HL
    JR Next
    TooBig:
    JP PlayNumberTooBig
    Done:
    LD [IX+PlayChannel::TEXT],L
    LD [IX+PlayChannel::TEXT+1],H
    PUSH DE
    POP BC
    POP DE
    POP HL
    RET
.endproc

;; Multiplies by 10.
;; In: DE = the number
;; Out: DE = 10 times it; HL = the number
;; Errors: Number too big
.proc MultiplyBy10
    LD HL,0
    LD B,10
    Next:
    ADD HL,DE
    JR C,GetPlayNumber::TooBig
    DJNZ Next
    EX DE,HL
    RET
.endproc

;; Does the string's commands, up to a note or the end.
;;
;; A command's routine returns to go on with the next one, or two bytes later for the notes that are to be played now.
;; Errors: BREAK into program, and those of the commands
.proc DoCommands
    CALL IsBreakDown
    JR C,GoOn
    CALL EndSound
    EI
    CALL RaiseError
    .byte ErrorCode::BREAK_INTO_PROGRAM
    GoOn:
    CALL NextPlayCharacter
    JP C,SilenceChannel
    CALL FindCommand
    LD B,0
    SLA C
    LD HL,CommandRoutines
    ADD HL,BC
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    CALL CallRoutine
    JR DoCommands
    RET                                 ; a note's routine comes back here
    CallRoutine:
    JP [HL]
.endproc

;; The command `!`: skips what is before the next `!`.
.proc SkipComment
    CALL NextPlayCharacter
    JP C,EndOfComment
    CP '!'
    RET Z
    JR SkipComment
.endproc

;; The command `O`: sets the octave, from 0 to 8.
;; Errors: Number too big, Out of range
.proc SetOctave
    CALL GetPlayNumber
    LD A,C
    CP 9
    JP NC,PlayOutOfRange
    SLA A                               ; 12 times it
    SLA A
    LD B,A
    SLA A
    ADD A,B
    LD [IX+PlayChannel::OCTAVE],A
    RET
.endproc

;; The command `N`: goes between two numbers.
.proc DoNothing
    RET
.endproc

;; The command `(`: starts what is repeated.
;; Errors: Too many brackets
.proc OpenBracket
    LD A,[IX+PlayChannel::OPEN_DEPTH]
    INC A
    CP MAX_BRACKETS+1
    JP Z,TooManyBrackets
    LD [IX+PlayChannel::OPEN_DEPTH],A
    LD DE,PlayChannel::OPENS
    CALL GetBracketPlace
    LD A,[IX+PlayChannel::TEXT]
    LD [HL],A
    INC HL
    LD A,[IX+PlayChannel::TEXT+1]
    LD [HL],A
    RET
.endproc

;; The command `)`: plays what is after its `(` once more, and then goes on. One without a `(` repeats all from the
;; start, for ever.
;; Errors: Too many brackets
.proc CloseBracket
    LD A,[IX+PlayChannel::CLOSE_DEPTH]
    LD DE,PlayChannel::CLOSES
    OR A
    JP M,FirstTime
    CALL GetBracketPlace
    LD A,[IX+PlayChannel::TEXT]
    CP [HL]
    JR NZ,FirstTime                     ; it isn't the last one that was met
    INC HL
    LD A,[IX+PlayChannel::TEXT+1]
    CP [HL]
    JR NZ,FirstTime
    DEC [IX+PlayChannel::CLOSE_DEPTH]   ; the second time: it is done with
    LD A,[IX+PlayChannel::CLOSE_DEPTH]
    OR A
    RET P

    ; It was the last. Those that are repeated for ever start again.
    BIT ALWAYS,[IX+PlayChannel::REPEATS]
    RET Z
    LD [IX+PlayChannel::CLOSE_DEPTH],0
    XOR A                               ; the string's start
    JR Repeat
    FirstTime:
    LD A,[IX+PlayChannel::CLOSE_DEPTH]
    INC A
    CP MAX_BRACKETS+1
    JP Z,TooManyBrackets
    LD [IX+PlayChannel::CLOSE_DEPTH],A
    CALL GetBracketPlace
    LD A,[IX+PlayChannel::TEXT]
    LD [HL],A
    INC HL
    LD A,[IX+PlayChannel::TEXT+1]
    LD [HL],A
    LD A,[IX+PlayChannel::OPEN_DEPTH]
    Repeat:
    LD DE,PlayChannel::OPENS
    CALL GetBracketPlace
    LD A,[HL]
    LD [IX+PlayChannel::TEXT],A
    INC HL
    LD A,[HL]
    LD [IX+PlayChannel::TEXT+1],A
    DEC [IX+PlayChannel::OPEN_DEPTH]
    RET P
    LD [IX+PlayChannel::OPEN_DEPTH],0   ; there was no `(`: the string starts again, for ever
    SET ALWAYS,[IX+PlayChannel::REPEATS]
    RET
.endproc

;; Finds a bracket's place in <PlayChannel::OPENS> or <PlayChannel::CLOSES>.
;; In: A = its number; DE = the table's offset; IX = the channel
;; Out: HL = where its address is
.proc GetBracketPlace
    PUSH IX
    POP HL
    ADD HL,DE
    LD B,0
    LD C,A
    SLA C
    ADD HL,BC
    RET
.endproc

;; The command `T`: sets the tempo, from 60 to 240 crotchets a minute. It counts in the first string only.
;; Errors: Number too big, Out of range
.proc SetTempo
    CALL GetPlayNumber
    LD A,B
    OR A
    JP NZ,PlayOutOfRange
    LD A,C
    CP 60
    JP C,PlayOutOfRange
    CP 241
    JP NC,PlayOutOfRange
    LD A,[IX+PlayChannel::NUMBER]
    OR A
    RET NZ
    LD B,0
    PUSH BC
    POP HL
    ADD HL,HL                           ; 4 times it
    ADD HL,HL
    PUSH HL
    POP BC
    PUSH IY
    CallBasic Basic48::PushDigitPushBc
    DI
    POP IY
    PUSH IY
    PUSH IY
    POP HL
    LD BC,PlayArea::TEMPO_PROGRAM
    ADD HL,BC

    ; <TempoProgram> is called in the workspace, with the other ROM in place.
    LD IY,ErrorNumber
    PUSH HL
    LD HL,Calculated
    LD [ReturnAddress],HL
    .if MODEL = MODEL_PLUS3
    LD HL,ReturnToSyntaxRom
    EX [SP],HL
    PUSH HL
    PUSH AF                             ; and BC, which can be anything
    PUSH HL
    JP SwapSyntaxRom
    .else
    LD HL,ReturnFromBasicRom
    EX [SP],HL
    PUSH HL
    JP SwapRom
    .endif
    Calculated:
    DI
    CallBasic Basic48::PopWord
    DI
    POP IY
    LD [IY+PlayArea::TEMPO],C
    LD [IY+PlayArea::TEMPO+1],B
    RET
.endproc

;; The command `M`: sets which channels have tones and noise: 1, 2 and 4 are the tones', 8, 16 and 32 the noise's.
;; Errors: Number too big, Out of range
.proc SetMixer
    CALL GetPlayNumber
    LD A,C
    CP 64
    JP NC,PlayOutOfRange
    CPL                                 ; the chip has a 0 for on
    LD E,A
    LD D,SoundRegister::MIXER
    CALL WriteSoundRegister
    RET
.endproc

;; The command `V`: sets the volume, from 0 to 15, without the envelope.
;;
;; It doesn't look whether the string has a channel of the sound chip: from the fourth string on, it sets the envelope's
;; registers, and those of the port.
;; Errors: Number too big, Out of range
.proc SetVolume
    CALL GetPlayNumber
    LD A,C
    CP 16
    JP NC,PlayOutOfRange
    LD [IX+PlayChannel::VOLUME],A
    LD E,[IX+PlayChannel::NUMBER]
    LD A,SoundRegister::VOLUME_A
    ADD A,E
    LD D,A
    LD E,C
    CALL WriteSoundRegister
    RET
.endproc

;; The command `U`: gives the volume to the envelope.
.proc UseEnvelope
    LD E,[IX+PlayChannel::NUMBER]
    LD A,SoundRegister::VOLUME_A
    ADD A,E
    LD D,A
    LD E,1<<USES_ENVELOPE|15            ; it is set when the next note starts
    LD [IX+PlayChannel::VOLUME],E
    RET
.endproc

;; The command `W`: sets the envelope's shape, from 0 to 7.
;; Errors: Number too big, Out of range
.proc SetEnvelope
    CALL GetPlayNumber
    LD A,C
    CP 8
    JP NC,PlayOutOfRange
    LD B,0
    LD HL,EnvelopeShapes
    ADD HL,BC
    LD A,[HL]
    LD [IY+PlayArea::ENVELOPE],A
    RET
.endproc

;; The command `X`: sets the envelope's period.
;; Errors: Number too big
.proc SetEnvelopePeriod
    CALL GetPlayNumber
    LD D,SoundRegister::ENVELOPE_PERIOD
    LD E,C
    CALL WriteSoundRegister
    INC D
    LD E,B
    CALL WriteSoundRegister
    RET
.endproc

;; The command `Y`: sets the MIDI channel, from 1 to 16.
;; Errors: Number too big, Out of range
.proc SetMidiChannel
    CALL GetPlayNumber
    LD A,C
    DEC A
    JP M,PlayOutOfRange
    CP 16
    JP NC,PlayOutOfRange
    LD [IX+PlayChannel::MIDI_CHANNEL],A
    RET
.endproc

;; The command `Z`: sends a number to the MIDI device.
;; Errors: Number too big
.proc SendMidiCode
    CALL GetPlayNumber
    LD A,C
    CALL SendMidiByte
    RET
.endproc

;; The command `H`: ends the PLAY statement.
.proc StopPlaying
    LD [IY+PlayArea::SILENT],$FF
    RET
.endproc

;; What isn't a command's letter: a length for the notes from here on, or a note.
;;
;; <PlayChannel::LENGTHS> gets the lengths of the notes that follow at once: one, or three for a triplet. `_` between
;; two numbers adds the second one to the last of them.
;; Errors: Number too big, Out of range, Too many tied notes
.proc ReadLength
    CALL IsDigit
    JP C,ReadNote
    CALL GetFirstLength
    CALL SetLengthPlace
    XOR A
    LD [IX+PlayChannel::TIED],A
    CALL GoBackOneCharacter
    CALL GetPlayNumber
    LD A,C
    OR A
    JP Z,PlayOutOfRange
    CP 13
    JP NC,PlayOutOfRange
    CP 10
    JR C,OneNote

    ; A triplet: three notes of the length, and the length before stays for the notes after them.
    CALL GetLength
    CALL CountLength
    LD [HL],E
    INC HL
    LD [HL],D
    SecondOfTriplet:
    CALL CountLength
    INC HL
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    JR LastOne
    OneNote:
    LD [IX+PlayChannel::LENGTH_VALUE],C
    CALL GetLength
    LastOne:
    CALL CountLength
    TestTie:
    CALL GetPlayCharacter
    CP '_'
    JR NZ,NotTied
    CALL NextPlayCharacter
    CALL GetPlayNumber
    LD A,C
    CP 10
    JR C,TieToNote

    ; It is tied to the first note of a triplet.
    PUSH HL
    PUSH DE
    CALL GetLength
    POP HL
    ADD HL,DE
    LD C,E
    LD B,D
    EX DE,HL
    POP HL
    LD [HL],E
    INC HL
    LD [HL],D
    LD E,C
    LD D,B
    JR SecondOfTriplet
    TieToNote:
    LD [IX+PlayChannel::LENGTH_VALUE],C
    PUSH HL
    PUSH DE
    CALL GetLength
    POP HL
    ADD HL,DE
    EX DE,HL
    POP HL
    JP TestTie
    NotTied:
    LD [HL],E
    INC HL
    LD [HL],D
    JP EndCommands
.endproc

;; Counts another length.
;; Out: A = how many there are
;; Errors: Too many tied notes
.proc CountLength
    LD A,[IX+PlayChannel::TIED]
    INC A
    CP MAX_LENGTHS+1
    JP Z,TooManyTiedNotes
    LD [IX+PlayChannel::TIED],A
    RET
.endproc

;; A note's letter, or a sign before it: gives it the length that was set last.
.proc ReadNote
    CALL GoBackOneCharacter             ; it is read when it starts
    LD [IX+PlayChannel::TIED],1
    CALL GetFirstLength
    CALL SetLengthPlace
    LD C,[IX+PlayChannel::LENGTH_VALUE]
    PUSH HL
    CALL GetLength
    POP HL
    LD [HL],E
    INC HL
    LD [HL],D
    JP EndCommands
.endproc

;; Ends <DoCommands>, as there is a note.
.proc EndCommands
    POP HL
    INC HL                              ; past the `JR` there
    INC HL
    PUSH HL
    RET
.endproc

;; Makes the channel silent in the middle of a comment.
.proc EndOfComment
    POP HL                              ; the return into <DoCommands>
.endproc

;; Makes the channel silent, as its string is at the end.
.proc SilenceChannel
    LD A,[IY+PlayArea::CHANNEL_BIT]
    OR [IY+PlayArea::SILENT]
    LD [IY+PlayArea::SILENT],A
    RET
.endproc

;; Finds <PlayChannel::LENGTHS>.
;; In: IX = the channel
;; Out: HL = its address
.proc GetFirstLength
    PUSH IX
    POP HL
    LD BC,PlayChannel::LENGTHS
    ADD HL,BC
    RET
.endproc

;; Sets which length the channel's next note has.
;; In: HL = where the length is; IX = the channel
;; Out: HL = the same
.proc SetLengthPlace
    PUSH HL
    PUSH IY
    POP HL
    LD BC,PlayArea::LENGTHS
    ADD HL,BC
    LD B,0
    LD C,[IX+PlayChannel::NUMBER]
    SLA C
    ADD HL,BC
    POP DE
    LD [HL],E
    INC HL
    LD [HL],D
    EX DE,HL
    RET
.endproc

;; The commands' routines. The first is for what isn't a command.
CommandRoutines:
    .word ReadLength, SkipComment, SetOctave, DoNothing, OpenBracket, CloseBracket, SetTempo, SetMixer, SetVolume
    .word UseEnvelope, SetEnvelope, SetEnvelopePeriod, SetMidiChannel, SendMidiCode, StopPlaying

;; The shapes of `W`, as <SoundRegister::ENVELOPE> has them.
EnvelopeShapes:
    .byte 0                             ; down, and off
    .byte 4                             ; up, and off
    .byte 11                            ; down, and up at once
    .byte 13                            ; up, and on
    .byte 8                             ; down, again and again
    .byte 12                            ; up, again and again
    .byte 14                            ; up and down, again and again
    .byte 10                            ; down and up, again and again

;; Finds a command.
;; In: A = the character
;; Out: C = its number in <CommandRoutines>, or 0 for none
.proc FindCommand
    LD BC,NextPlayCharacter - CommandLetters + 1 ; the last comparison is with a byte of code
    LD HL,CommandLetters
    CPIR
    RET
.endproc

;; The semitones of the notes A to G from the C below.
NoteSemitones:
    .byte 9, 11, 0, 2, 4, 5, 7

;; Gets a note's length.
;;
;; After a `_` the number isn't tested: 0 has an entry, and one above 12 reads what is after the table.
;; In: C = its number, from 1 to 12, but after a `_` any
;; Out: DE = the length, in 96ths of a whole note
.proc GetLength
    PUSH HL
    LD B,0
    LD HL,NoteLengths
    ADD HL,BC
    LD D,0
    LD E,[HL]
    POP HL
    RET
.endproc

;; The lengths, in 96ths of a whole note. Those from 10 on are a triplet's.
NoteLengths:
    .byte 128                           ; for a `_` without a number, or with 0, which isn't tested for
    .byte 6, 9, 12, 18, 24, 36, 48, 72, 96 ; from a semiquaver to a semibreve; every other one has a dot
    .byte 4, 8, 16

;; Tests for a digit.
;; In: A = the character
;; Out: carry = clear for a digit
.proc IsDigit
    CP '0'
    RET C
    CP '9'+1
    CCF
    RET
.endproc

;; Sets the sound chip to a note, without its volume, and puts it in <PlayChannel::NOTE>. The first channel's note sets
;; the noise too.
;; In: A = the semitones from the octave's C; IX = the channel
;; Errors: Note out of range
.proc SetPitch
    LD C,A
    LD A,[IX+PlayChannel::OCTAVE]
    ADD A,C
    CP 128
    JP NC,NoteOutOfRange
    LD C,A
    LD A,[IX+PlayChannel::NUMBER]
    OR A
    JR NZ,Tone

    ; The noise: the higher the note, the shorter its period.
    LD A,C
    CPL
    AND %1111111
    SRL A
    SRL A
    LD D,SoundRegister::NOISE
    LD E,A
    CALL WriteSoundRegister
    Tone:
    LD [IX+PlayChannel::NOTE],C
    LD A,[IX+PlayChannel::NUMBER]
    CP SOUND_CHANNELS
    RET NC
    LD HL,TonePeriods
    LD B,0
    LD A,C
    SUB FIRST_NOTE
    JR NC,InTable
    LD DE,4031                          ; the lowest
    JR HavePeriod
    InTable:
    LD C,A
    SLA C
    ADD HL,BC
    LD E,[HL]
    INC HL
    LD D,[HL]
    HavePeriod:
    EX DE,HL
    LD D,[IX+PlayChannel::NUMBER]
    SLA D                               ; SoundRegister::TONE_A is 0
    LD E,L
    CALL WriteSoundRegister
    INC D
    LD E,H
    CALL WriteSoundRegister
    BIT USES_ENVELOPE,[IX+PlayChannel::VOLUME]
    RET Z

    ; Writing the shape starts the envelope.
    LD D,SoundRegister::ENVELOPE
    LD A,[IY+PlayArea::ENVELOPE]
    LD E,A
    CALL WriteSoundRegister
    RET
.endproc

;; Writes a register of the sound chip.
;; In: D = the <SoundRegister>; E = the value
.proc WriteSoundRegister
    PUSH BC
    LD BC,SoundRegisterPort
    OUT [C],D
    LD BC,SoundDataPort
    OUT [C],E
    POP BC
    RET
.endproc

;; Reads a register of the sound chip. It isn't used.
;; In: A = the <SoundRegister>
;; Out: A = its value
.proc ReadSoundRegister
    PUSH BC
    LD BC,SoundRegisterPort
    OUT [C],A
    IN A,[C]
    POP BC
    RET
.endproc

;; Turns off the sound chip and the notes of the MIDI devices, and makes IY as BASIC has it.
.proc EndSound
    LD D,SoundRegister::MIXER
    LD E,$FF
    CALL WriteSoundRegister
    LD D,SoundRegister::VOLUME_A
    LD E,0
    CALL WriteSoundRegister
    INC D
    CALL WriteSoundRegister
    INC D
    CALL WriteSoundRegister
    CALL StartAtChannels
    Next:
    RR [IY+PlayArea::BITS_LEFT]
    JR C,ChannelDone
    CALL GetChannel
    CALL SendNoteOff
    ChannelDone:
    SLA [IY+PlayArea::CHANNEL_BIT]
    JR C,Done
    CALL GoToNextChannel
    JR Next
    Done:
    LD IY,ErrorNumber
    RET
.endproc

;; Goes back to the character before, past spaces and ENTER.
.proc GoBackOneCharacter
    PUSH HL
    PUSH DE
    LD L,[IX+PlayChannel::TEXT]
    LD H,[IX+PlayChannel::TEXT+1]
    Again:
    DEC HL
    LD A,[HL]
    CP ' '
    JR Z,Again
    CP Control::ENTER
    JR Z,Again
    LD [IX+PlayChannel::TEXT],L
    LD [IX+PlayChannel::TEXT+1],H
    POP DE
    POP HL
    RET
.endproc

;; Gets the string's character, past spaces and ENTER, and stays there.
;; Out: A = the character; carry = set at the end
.proc GetPlayCharacter
    PUSH HL
    PUSH DE
    PUSH BC
    LD L,[IX+PlayChannel::TEXT]
    LD H,[IX+PlayChannel::TEXT+1]
    Test:
    LD A,H
    CP [IX+PlayChannel::TEXT_END+1]
    JR NZ,HaveCharacter
    LD A,L
    CP [IX+PlayChannel::TEXT_END]
    JR NZ,HaveCharacter
    SCF                                 ; the end
    JR Done
    HaveCharacter:
    LD A,[HL]
    CP ' '
    JR Z,Skip
    CP Control::ENTER
    JR Z,Skip
    OR A                                ; carry = clear
    Done:
    POP BC
    POP DE
    POP HL
    RET
    Skip:
    INC HL
    LD [IX+PlayChannel::TEXT],L
    LD [IX+PlayChannel::TEXT+1],H
    JR Test
.endproc

;; Reports the error Out of range.
.proc PlayOutOfRange
    CALL EndSound
    EI
    CALL RaiseError
    .byte EditorError::OUT_OF_RANGE
.endproc

;; Reports the error Number too big.
.proc PlayNumberTooBig
    CALL EndSound
    EI
    CALL RaiseError
    .byte EditorError::NUMBER_TOO_BIG
.endproc

;; Reports the error Invalid note name.
.proc InvalidNote
    CALL EndSound
    EI
    CALL RaiseError
    .byte EditorError::INVALID_NOTE
.endproc

;; Reports the error Too many brackets.
.proc TooManyBrackets
    CALL EndSound
    EI
    CALL RaiseError
    .byte EditorError::TOO_MANY_BRACKETS
.endproc

;; Reports the error Note out of range.
.proc NoteOutOfRange
    CALL EndSound
    EI
    CALL RaiseError
    .byte EditorError::NOTE_OUT_OF_RANGE
.endproc

;; Reports the error Too many tied notes.
.proc TooManyTiedNotes
    CALL EndSound
    EI
    CALL RaiseError
    .byte EditorError::TOO_MANY_TIED_NOTES
.endproc

;; Starts the first note of every channel.
.proc StartAllNotes
    CALL StartAtChannels
    Next:
    RR [IY+PlayArea::BITS_LEFT]
    JR C,ChannelDone
    CALL GetChannel
    CALL GetNote
    CP REST
    JR Z,ChannelDone
    CALL SetPitch
    LD A,[IX+PlayChannel::NUMBER]
    CP SOUND_CHANNELS
    JR NC,Midi
    LD D,SoundRegister::VOLUME_A
    ADD A,D
    LD D,A
    LD E,[IX+PlayChannel::VOLUME]
    CALL WriteSoundRegister
    Midi:
    CALL SendNoteOn
    ChannelDone:
    SLA [IY+PlayArea::CHANNEL_BIT]
    RET C
    CALL GoToNextChannel
    JR Next
.endproc

;; Waits.
;; In: DE = how long, in 96ths of a whole note; IY = the <PlayArea>
;; Out: DE = 0
.proc WaitForTime
    PUSH HL
    LD L,[IY+PlayArea::TEMPO]
    LD H,[IY+PlayArea::TEMPO+1]
    LD BC,100                           ; what the rest of the loop and the other routines take
    OR A
    SBC HL,BC
    PUSH HL
    POP BC
    POP HL
    Delay:
    DEC BC
    LD A,B
    OR C
    JR NZ,Delay
    DEC DE
    LD A,D
    OR E
    JR NZ,WaitForTime
    RET
.endproc

;; Finds how long it is to the end of the first note that ends.
;; Out: DE = the time, which is in <PlayArea::SHORTEST> too
.proc FindShortestLength
    LD DE,$FFFF
    CALL StartAtLengths
    Next:
    RR [IY+PlayArea::BITS_LEFT]
    JR C,ChannelDone
    PUSH DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL                            ; the length's place
    LD E,[HL]
    INC HL
    LD D,[HL]
    PUSH DE
    POP HL
    POP BC
    OR A
    SBC HL,BC
    JR C,ChannelDone
    PUSH BC
    POP DE
    ChannelDone:
    SLA [IY+PlayArea::CHANNEL_BIT]
    JR C,Done
    CALL GoToNextChannel
    JR Next
    Done:
    LD [IY+PlayArea::SHORTEST],E
    LD [IY+PlayArea::SHORTEST+1],D
    RET
.endproc

;; Takes the time that has gone by off every channel's note, and where it is at an end starts the next.
.proc GoOnWithNotes
    XOR A
    LD [IY+PlayArea::STARTED],A
    CALL StartAtChannels
    Next:
    RR [IY+PlayArea::BITS_LEFT]
    JP C,ChannelDone
    CALL GetChannel
    PUSH IY
    POP HL
    LD BC,PlayArea::LENGTHS
    ADD HL,BC
    LD B,0
    LD C,[IX+PlayChannel::NUMBER]
    SLA C
    ADD HL,BC
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    PUSH HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL                            ; HL = what the note has left
    LD E,[IY+PlayArea::SHORTEST]
    LD D,[IY+PlayArea::SHORTEST+1]
    OR A
    SBC HL,DE
    EX DE,HL
    POP HL
    JR Z,NoteDone

    ; It goes on.
    LD [HL],E
    INC HL
    LD [HL],D
    JR ChannelDone
    NoteDone:
    LD A,[IX+PlayChannel::NUMBER]
    CP SOUND_CHANNELS
    JR NC,MidiOff
    LD D,SoundRegister::VOLUME_A
    ADD A,D
    LD D,A
    LD E,0
    CALL WriteSoundRegister
    MidiOff:
    CALL SendNoteOff
    PUSH IX
    POP HL
    LD BC,PlayChannel::TIED
    ADD HL,BC
    DEC [HL]
    JR NZ,NextOfTriplet
    CALL DoCommands
    LD A,[IY+PlayArea::CHANNEL_BIT]
    AND [IY+PlayArea::SILENT]
    JR NZ,ChannelDone
    JR NextNote
    NextOfTriplet:
    PUSH IY
    POP HL
    LD BC,PlayArea::LENGTHS
    ADD HL,BC
    LD B,0
    LD C,[IX+PlayChannel::NUMBER]
    SLA C
    ADD HL,BC
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC DE
    INC DE
    LD [HL],D
    DEC HL
    LD [HL],E
    NextNote:
    CALL GetNote
    LD C,A
    LD A,[IY+PlayArea::CHANNEL_BIT]
    AND [IY+PlayArea::SILENT]
    JR NZ,ChannelDone
    LD A,C
    CP REST
    JR Z,ChannelDone
    CALL SetPitch
    LD A,[IY+PlayArea::CHANNEL_BIT]
    OR [IY+PlayArea::STARTED]
    LD [IY+PlayArea::STARTED],A
    ChannelDone:
    SLA [IY+PlayArea::CHANNEL_BIT]
    JR C,StartThem
    CALL GoToNextChannel
    JP Next

    ; The new notes start a little later, so that they are heard apart. <PlayAll> waits less for it.
    StartThem:
    LD DE,1
    CALL WaitForTime
    CALL StartAtChannels
    NextStart:
    RR [IY+PlayArea::STARTED]
    JR NC,StartDone                     ; it goes on, or rests
    CALL GetChannel
    LD A,[IX+PlayChannel::NUMBER]
    CP SOUND_CHANNELS
    JR NC,MidiOn
    LD D,SoundRegister::VOLUME_A
    ADD A,D
    LD D,A
    LD E,[IX+PlayChannel::VOLUME]
    CALL WriteSoundRegister
    MidiOn:
    CALL SendNoteOn
    StartDone:
    SLA [IY+PlayArea::CHANNEL_BIT]
    RET C
    CALL GoToNextChannel
    JR NextStart
.endproc

;; The sound chip's periods for the notes, from <FIRST_NOTE> on.
TonePeriods:
    .word 4031, 3804, 3591 ; A to B of octave 1
    .word 3389, 3199, 3020, 2850, 2690, 2539, 2397, 2262, 2135, 2015, 1902, 1795 ; C to B of octave 2
    .word 1695, 1600, 1510, 1425, 1345, 1270, 1198, 1131, 1068, 1008, 951, 898 ; C to B of octave 3
    .word 847, 800, 755, 712, 673, 635, 599, 566, 534, 504, 476, 449 ; C to B of octave 4
    .word 424, 400, 377, 356, 336, 317, 300, 283, 267, 252, 238, 224 ; C to B of octave 5
    .word 212, 200, 189, 178, 168, 159, 150, 141, 133, 126, 119, 112 ; C to B of octave 6
    .word 106, 100, 94, 89, 84, 79, 75, 71, 67, 63, 59, 56 ; C to B of octave 7
    .word 53, 50, 47, 45, 42, 40, 37, 35, 33, 31, 30, 28 ; C to B of octave 8
    .word 26, 25, 24, 22, 21, 20, 19, 18, 17, 16, 15, 14 ; C to B of octave 9
    .word 13, 12, 12, 11, 11, 10, 9, 9, 8 ; C to G# of octave 10

;; Tells the MIDI device to start the channel's note.
;; In: IX = the channel
.proc SendNoteOn
    LD A,[IX+PlayChannel::MIDI_CHANNEL]
    OR A
    RET M
    OR MIDI_NOTE_ON
    CALL SendMidiByte
    LD A,[IX+PlayChannel::NOTE]
    CALL SendMidiByte

    ; Its velocity is the volume, from 0 to 15, times 8.
    LD A,[IX+PlayChannel::VOLUME]
    RES USES_ENVELOPE,A
    SLA A
    SLA A
    SLA A
    CALL SendMidiByte
    RET
.endproc

;; Tells the MIDI device to end the channel's note.
;; In: IX = the channel
.proc SendNoteOff
    LD A,[IX+PlayChannel::MIDI_CHANNEL]
    OR A
    RET M
    OR MIDI_NOTE_OFF
    CALL SendMidiByte
    LD A,[IX+PlayChannel::NOTE]
    CALL SendMidiByte
    LD A,64                             ; the velocity
    CALL SendMidiByte
    RET
.endproc

;; Sends a byte to the MIDI device, at 31250 baud: a start bit, eight bits, and a stop bit. A bit takes about 113
;; T-states.
;; In: A = the byte
.proc SendMidiByte
    LD L,A
    LD BC,SoundRegisterPort
    LD A,SoundRegister::PORT
    OUT [C],A
    LD BC,SoundDataPort
    LD A,~MIDI_LINES & $FF              ; the start bit
    OUT [C],A
    LD E,3
    StartDelay:
    DEC E
    JR NZ,StartDelay
    NOP
    NOP
    NOP
    NOP
    LD A,L
    LD D,8
    NextBit:
    RRA
    LD L,A
    JP NC,Zero
    LD A,~KEYPAD_OUT & $FF              ; a 1
    OUT [C],A
    JR Wait
    Zero:
    LD A,~MIDI_LINES & $FF
    OUT [C],A
    JR Wait
    Wait:
    LD E,2
    BitDelay:
    DEC E
    JR NZ,BitDelay
    NOP
    ADD A,0
    LD A,L
    DEC D
    JR NZ,NextBit
    NOP
    NOP
    ADD A,0
    NOP
    NOP
    LD A,~KEYPAD_OUT & $FF              ; the stop bit
    OUT [C],A
    LD E,6
    StopDelay:
    DEC E
    JR NZ,StopDelay
    RET
.endproc
