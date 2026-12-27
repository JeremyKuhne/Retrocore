; retrocore: style=strict

;; Changing the value of a setting and showing it.

;; Changes the value of a line of the settings, and draws it in <PatternBuffer>.
;; In: RowPointer = the line's <Row>; B = how much to add, negative to go down, or 0 only to show it
.proc ChangeValue
    PUSH IX
    PUSH IY
    LD IX,[RowPointer]
    LD IY,[MidbPointer]
    LD A,[IX+Row::VALUE_KIND]
    CP ValueKind::NONE
    JR Z,Return
    LD HL,Settings
    LD E,[IX+Row::SETTING]
    LD D,0
    ADD HL,DE
    LD A,[HL]
    BIT 7,B
    CALL Z,RaiseValue                   ; the flags come back as they were, so only one of the two is called
    CALL NZ,LowerValue
    LD [HL],C
    CALL ShowValue
    Return:
    POP IY
    POP IX
    RET
.endproc

;; Raises a value up to the largest.
;; In: A = the value; B = how much; IX = the <Row>
;; Out: C = the new value
;; Keeps: AF, B, DE, HL
.proc RaiseValue
    PUSH AF
    ADD A,B
    JR C,PastLargest
    CP [IX+Row::LARGEST]
    JR Z,GotValue
    JR C,GotValue
    PastLargest:
    LD A,0
    BIT ROW_WRAPS_BIT,[IX+Row::FLAGS]
    JR NZ,GotValue
    LD A,[IX+Row::LARGEST]
    GotValue:
    LD C,A
    POP AF
    RET
.endproc

;; Lowers a value down to 0.
;; In: A = the value; B = how much, as a negative number; IX = the <Row>
;; Out: C = the new value
;; Keeps: B, DE, HL
.proc LowerValue
    LD C,A
    ADD A,B
    CP C
    JR C,GotValue
    XOR A
    BIT ROW_WRAPS_BIT,[IX+Row::FLAGS]
    JR Z,GotValue
    LD A,[IX+Row::LARGEST]
    GotValue:
    LD C,A
    RET
.endproc

;; Draws a value by its <ValueKind>.
;; In: C = the value; HL = its address in <Settings>; IX = the <Row>
.proc ShowValue
    PUSH HL
    LD A,[IX+Row::VALUE_KIND]
    ADD A,A
    LD HL,ValueRoutines
    LD E,A
    RST FetchField
    EX DE,HL
    POP DE                              ; the address of the value
    LD A,C
    JP JumpToRoutine
.endproc

;; The routines of the <ValueKind> numbers. Each has the value in A and C and the address of its <Row> in IX.
ValueRoutines:
    .word ShowSettings::DoNothing, ShowChoice, ShowChoice, ShowLevel
    .word ShowSlider, ShowVoice, ShowBassVoice, ShowChordVoice
    .word ShowPattern, ShowTuning, ShowChannel, ShowChannel1
    .word ShowChannel1::Channel2, ShowChannel1::Channel3, ShowChannel1::Channel4

;; Draws the name of the chords' voice: none, or one of the ROM's.
;; In: A, C = the value
.proc ShowChordVoice
    LD B,CHORD_VOICES
    JR ShowBassVoice::Show
.endproc

;; Draws the name of the bass's voice.
;; In: A, C = the value
.proc ShowBassVoice
    LD B,BASS_VOICES
    Show:
    AND A
    LD A,NO_VOICE
    JR Z,GotVoice
    LD A,C
    DEC A
    ADD A,B
    GotVoice:
    CALL FindVoiceNameEntry
    PUSH HL
    CALL ClearValueText
    INC HL                              ; without the number, the name starts one character earlier
    POP DE
    JR ShowVoice::CopyName
.endproc

;; Draws a voice's number and name, of the ROM's voices or the user's by <Options>.
;; In: A = the value
.proc ShowVoice
    PUSH AF
    CALL FindChosenVoiceEntry
    POP AF
    PUSH HL
    PUSH AF
    CALL ClearValueText
    POP AF
    INC A
    CALL ToDecimal
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    POP DE
    ;; Copies a name to the value's text.
    ;; In: DE = the name; HL = 6 characters before where it goes
    CopyName:
    LD BC,6
    ADD HL,BC
    EX DE,HL
    LD BC,.sizeof(Voice::NAME)
    LDIR
    ;; Draws the value's text.
    DrawText:
    LD A,$F0
    LD B,15
    LD C,6
    LD D,$63
    LD HL,[ValueText]
    JP DrawRowText
.endproc

;; Clears the value's text, and its points in <PatternBuffer>.
;; Out: HL = <ValueText>'s address
.proc ClearValueText
    LD C,$63
    LD B,98
    LD HL,[ValueText]
    PUSH HL
    PUSH BC
    PUSH HL
    LD A,' '
    LD B,15
    NextCharacter:
    LD [HL],A
    INC HL
    DJNZ NextCharacter
    POP HL
    POP BC
    LD D,0
    CALL FindBufferByte
    XOR A
    NextByte:
    LD [HL],A
    INC HL
    DJNZ NextByte
    POP HL
    RET
.endproc

;; Draws the name of a rhythm.
;; In: A = the value
.proc ShowPattern
    LD H,6
    CALL MultiplyByte
    LD DE,PatternNames
    ADD HL,DE
    PUSH HL
    CALL ClearValueText
    LD DE,7
    ADD HL,DE
    POP DE
    EX DE,HL
    LD BC,6
    LDIR
    JP ShowVoice::DrawText
.endproc

;; The names of the rhythms, 6 characters each.
PatternNames:
    .byte "16beat"
    .byte "s.rock"
    .byte " waltz"
    .byte "j.rock"
    .byte " disco"
    .byte " swing"

;; Draws the MIDI channel of the poly mode's first voice, and how many notes the FM unit plays for it.
;; In: A = the value
.proc ShowChannel1
    LD B,0
    ; Each LD HL,nn skips the next two bytes.
    .byte $21
    Channel2:
    LD B,1
    .byte $21
    Channel3:
    LD B,2
    .byte $21
    Channel4:
    LD B,3
    PUSH BC
    CALL PutChannel

    ; Count the channels that <Midb::CHANNELS> gives the voice's instrument.
    POP AF
    INC HL
    INC HL
    PUSH HL
    LD B,8
    LD C,0
    LD HL,[ChannelsPointer]
    NextChannel:
    CP [HL]
    JR NZ,Other
    INC C
    Other:
    INC HL
    DJNZ NextChannel
    LD A,C
    POP HL
    AND A
    JR Z,ShowChannel::Draw
    PUSH HL
    CALL ToDecimal
    POP HL
    LD [HL],D
    INC HL
    EX DE,HL
    LD HL,NotesText
    LD BC,6
    LDIR
    JR ShowChannel::Draw
.endproc

;; What follows the count.
NotesText:
    .byte " notes"

;; Draws the MIDI channel of the solo mode.
;; In: A = the value
.proc ShowChannel
    CALL PutChannel
    LD BC,10
    LD DE,SoloNotesText
    EX DE,HL
    LDIR
    Draw:
    JP ShowVoice::DrawText
.endproc

;; What follows the channel: the solo mode plays one note with two voices.
SoloNotesText:
    .byte "(1+1) note"

;; Puts the number of a MIDI channel in the value's text.
;; In: A = the value: the channel less 1, or <NO_CHANNEL>
;; Out: HL = the address of the sixth character
.proc PutChannel
    PUSH AF
    CALL ClearValueText
    POP AF
    LD DE,5
    CP NO_CHANNEL
    JR Z,Return
    INC A
    CALL ToDecimal
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    LD DE,3
    Return:
    ADD HL,DE
    RET
.endproc

;; Draws the tuning, with a place of the slider for five steps.
;; In: A = the value
.proc ShowTuning
    LD L,A
    LD A,5
    CALL Divide
    LD A,L
    JR ShowSlider
.endproc

;; Draws the choices of a setting with the chosen one lit.
;; In: C = the value; IX = the <Row>
.proc ShowChoice
    PUSH BC
    LD HL,TwoChoiceBoxes
    LD BC,12
    LD A,[IX+Row::LARGEST]
    CP 2
    JR NZ,GotBoxes
    LD HL,ThreeChoiceBoxes
    LD BC,18
    GotBoxes:
    LD DE,[TextBuffer]
    LDIR
    XOR A
    LD [DE],A                           ; the end of the program
    POP BC

    ; Color the boxes: each is an operation of 6 bytes with the color in its second.
    LD IY,[TextBuffer]
    LD A,$F4                            ; white on blue
    LD [IY+1],A
    LD [IY+7],A
    LD [IY+13],A
    LD B,$1A                            ; black on yellow
    LD A,C
    OR C
    JR NZ,Try1
    LD [IY+1],B
    JR Draw
    Try1:
    CP 1
    JR NZ,Third
    LD [IY+7],B
    JR Draw
    Third:
    LD [IY+13],B
    Draw:
    LD DE,[TextBuffer]
    JP DrawRow
.endproc

;; Draws a slider's mark.
;; In: A = the value; bit 7 makes the mark two places wide, but no value has it
.proc ShowSlider
    LD B,A
    AND $7F
    PUSH BC
    INC A
    CALL ClearBar
    POP BC
    RET Z
    BIT 7,B
    JR Z,GotLeft
    SUB 8
    GotLeft:
    SUB 7
    LD [IY+2],A
    JR ShowLevel::Draw
.endproc

;; Draws a level as a bar.
;; In: A = the value
.proc ShowLevel
    CALL ClearBar
    RET Z
    Draw:
    LD DE,[TextBuffer]
    JP RunRowStep
.endproc

;; Draws <LevelBar> with no value, and gets it ready for the value.
;; In: A = the value
;; Out: zero = set for 0; otherwise A = the bar's right side, IY = the program in <TextBuffer> with it
.proc ClearBar
    PUSH AF
    LD DE,[TextBuffer]
    PUSH DE
    LD BC,7
    LD HL,LevelBar
    LDIR
    POP DE
    CALL RunRowStep
    POP AF
    OR A
    RET Z
    LD IY,[TextBuffer]
    LD [IY+1],$A5

    ; Each step of the value has 8 points.
    RLCA
    RLCA
    RLCA
    LD B,[IY+2]
    ADD A,B
    LD [IY+4],A
    RET
.endproc
