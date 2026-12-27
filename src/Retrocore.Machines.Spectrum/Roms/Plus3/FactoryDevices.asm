; retrocore: style=strict

;; The factory's tests of the picture, the sound, the joysticks, the RS232 port and the second screen.

;; Shows colored stripes with a tone, for the television to be tuned, and notes the answer.
.proc TestColors
    CALL SetUpForTests
    CALL ShowStripes
    LD BC,0
    LD HL,TitleText
    CALL PrintTestText
    CALL AskIfPassed
    CALL NoteResult
    LD C,<SoundRegisterPort
    LD D,>SoundRegisterPort
    LD E,>SoundDataPort
    LD H,$FF                            ; no tones
    LD B,D
    LD A,SoundRegister::MIXER
    OUT [C],A
    LD B,E
    OUT [C],H
    RET
.endproc

;; Puts stripes of the eight papers, and then of the bright ones, on the screen's first line, two columns each, and
;; plays the third tone of <ChordRegisters>.
;;
;; The other lines were to get them too, but the copy goes from the second line to itself, so they keep their colors.
.proc ShowStripes
    XOR A
    LD HL,Colors
    LD B,COLUMNS/2
    NextStripe:
    LD [HL],A
    INC HL
    LD [HL],A
    ADD A,8                             ; the next paper
    INC HL
    DJNZ NextStripe
    LD DE,Colors+COLUMNS
    LD BC,23*COLUMNS-1
    LDIR
    LD C,<SoundRegisterPort
    LD D,>SoundRegisterPort
    LD E,>SoundDataPort
    LD HL,ChordRegisters
    NextRegister:
    LD A,[HL]
    INC HL
    BIT 7,A
    JR NZ,Ready
    LD B,D
    OUT [C],A
    LD A,[HL]
    INC HL
    LD B,E
    OUT [C],A
    JR NextRegister
    Ready:
    LD C,<SoundRegisterPort
    LD D,>SoundRegisterPort
    LD E,>SoundDataPort
    LD H,$FB                            ; channel C's tone
    LD B,D
    LD A,SoundRegister::MIXER
    OUT [C],A
    LD B,E
    OUT [C],H
    RET
.endproc

;; Changes the border as fast as it goes, from the RAM at $6000 that the ULA slows down, and from that at $8000. It
;; always notes that the test was passed: the picture shows it.
.proc TestUla
    CALL ClearForTest
    LD HL,UlaText
    CALL PrintTestText
    LD DE,$6000
    CALL CopyFlashBorder
    CALL $6000
    LD A,$AA                            ; is there RAM?
    LD [$8000],A
    LD A,[$8000]
    CP $AA
    JR NZ,Done
    LD DE,$8000
    CALL CopyFlashBorder
    CALL $8000
    Done:
    LD A,YELLOW
    OUT [UlaPort],A
    SCF
    JP NoteResult
.endproc

;; Copies <FlashBorder>.
;; In: DE = where to
.proc CopyFlashBorder
    LD HL,FlashBorder
    LD BC,TestJoysticks-FlashBorder
    LDIR
    RET
.endproc

;; Changes the border between black and white, 16 times for each of 8,192 rounds. It can run anywhere.
.proc FlashBorder
    LD BC,$2000
    NextRound:
    LD A,0
    OUT [UlaPort],A
    CPL
    OUT [UlaPort],A
    CPL
    OUT [UlaPort],A
    CPL
    OUT [UlaPort],A
    CPL
    OUT [UlaPort],A
    CPL
    OUT [UlaPort],A
    CPL
    OUT [UlaPort],A
    CPL
    OUT [UlaPort],A
    CPL
    OUT [UlaPort],A
    CPL
    OUT [UlaPort],A
    CPL
    OUT [UlaPort],A
    CPL
    OUT [UlaPort],A
    CPL
    OUT [UlaPort],A
    CPL
    OUT [UlaPort],A
    CPL
    OUT [UlaPort],A
    CPL
    OUT [UlaPort],A
    CPL
    DEC BC
    LD A,B
    OR C
    JR NZ,NextRound
    RET
.endproc

;; Has both joysticks moved to every side and their buttons pressed. SPACE gives up.
.proc TestJoysticks
    CALL ClearForTest
    LD HL,JoystickText
    CALL PrintTestText
    LD DE,KEYS_IN_ROW<<8|KEYS_IN_ROW    ; what is left to do, for each joystick
    Next:
    PUSH DE
    LD BC,$EFFE                         ; the keys 6 to 0
    IN A,[C]
    CPL
    AND D
    XOR D
    LD D,A
    LD BC,$F7FE                         ; the keys 1 to 5
    IN A,[C]
    CPL
    AND E
    XOR E
    LD E,A
    POP BC
    LD A,D
    CP B
    JR NZ,Changed
    LD A,E
    CP C
    JR NZ,Changed
    CALL ReadSpace
    JR C,Next
    JR Z,Next                           ; never
    AND A                               ; carry = clear
    JR Note
    Passed:
    SCF
    Note:
    JP NoteResult

    ; Something new: all that is done disappears from the picture.
    Changed:
    PUSH DE
    LD HL,JoystickPlaces
    LD B,5
    NextOfFirst:
    RRC D
    CALL NC,HidePlace
    INC HL
    INC HL
    DJNZ NextOfFirst
    LD B,5
    NextOfSecond:
    RRC E
    CALL NC,HidePlace
    INC HL
    INC HL
    DJNZ NextOfSecond
    POP DE
    LD A,D
    OR E
    JR Z,Passed
    JP Next
.endproc

;; Prints two red spaces. HL stays as it is.
;; In: HL = the line and 3, and the column
;; Keeps: BC, DE
.proc HidePlace
    PUSH BC
    LD B,[HL]
    INC HL
    LD C,[HL]
    LD A,Control::AT
    RST $10
    LD A,B
    DEC A
    DEC A
    DEC A
    RST $10
    LD A,C
    RST $10
    LD A,Control::PAPER
    RST $10
    LD A,RED
    RST $10
    LD A,' '
    RST $10
    LD A,' '
    RST $10
    LD A,Control::PAPER
    RST $10
    LD A,WHITE
    RST $10
    DEC HL
    POP BC
    RET
.endproc

;; Shows the screen of page 7. What to press is different on the two screens: only on the second it is ENTER.
.proc TestSecondScreen
    CALL ClearForTest
    DI
    LD HL,Colors
    LD DE,Colors+1
    LD BC,24*COLUMNS-1
    LD [HL],0                           ; black on black
    LDIR
    LD HL,SecondScreenText
    CALL PrintTestText
    LD HL,SecondScreenPassedText
    CALL PrintTestText

    ; The dots go to page 7.
    LD A,[BankSwitch]
    PUSH AF
    OR BANK_PAGE
    LD [BankSwitch],A
    LD BC,BankPort
    OUT [C],A
    LD HL,Screen
    LD DE,PAGED_MEMORY
    LD BC,SCREEN_SIZE-24*COLUMNS
    LDIR

    ; The first screen gets the other text in the same place.
    LD HL,SecondScreenText
    CALL PrintTestText
    LD HL,SecondScreenFailedText
    CALL PrintTestText
    LD A,[BankSwitch]
    SET OTHER_SCREEN_BIT,A
    LD [BankSwitch],A
    LD BC,BankPort
    OUT [C],A
    LD HL,Colors
    LD DE,Colors+1
    LD BC,24*COLUMNS-1
    LD [HL],WHITE*8
    LDIR
    LD HL,PAGED_MEMORY+Colors-Screen
    LD DE,PAGED_MEMORY+Colors-Screen+1
    LD BC,24*COLUMNS-1
    LD [HL],WHITE*8
    LDIR
    CALL AskIfPassed
    CALL NoteResult
    CALL ClearForTest
    POP AF
    LD [BankSwitch],A
    LD BC,BankPort
    OUT [C],A
    CALL ClearForTest
    EI
    RET
.endproc

;; The text above the test of the second screen.
SecondScreenText:
    .byte Control::AT,8,3,Control::PAPER,0,Control::INK,0,"Screen switching test",TEXT_END

;; What is to be seen on the second screen.
SecondScreenPassedText:
    .byte Control::AT,12,3,Control::PAPER,0,Control::INK,0,"Passed - press [ENTER]",TEXT_END

;; What is to be seen on the first one.
SecondScreenFailedText:
    .byte Control::AT,12,3,Control::PAPER,0,Control::INK,0,"Failed - press [SPACE]",TEXT_END

;; Sends a tone to the tape, by a copy of <TestBeep> with <TAPE_OUTPUT>, and asks whether it is there.
.proc TestTapeOutput
    CALL ClearForTest
    LD A,RED
    OUT [UlaPort],A
    LD A,BLUE*8
    LD [BorderColor],A
    LD HL,TapeOutputText
    CALL PrintTestText
    LD HL,$0100
    LD DE,$0A00
    DI
    PUSH IX
    LD A,L
    SRL L
    SRL L
    CPL
    AND 3
    LD C,A
    LD B,0
    LD IX,Wave
    ADD IX,BC
    LD A,[BorderColor]
    AND PAPER_BITS
    RRCA
    RRCA
    RRCA
    OR SPEAKER
    Wave:
    NOP
    NOP
    NOP
    INC B
    INC C
    Count:
    DEC C
    JR NZ,Count
    LD C,$3F
    DEC B
    JP NZ,Count
    XOR TAPE_OUTPUT
    OUT [UlaPort],A
    LD B,H
    LD C,A
    BIT TAPE_OUTPUT_BIT,A
    JR NZ,SecondHalf
    LD A,D
    OR E
    JR Z,Done
    LD A,C
    LD C,L
    DEC DE
    JP [IX]
    SecondHalf:
    LD C,L
    INC C
    JP [IX]
    Done:
    POP IX
    LD BC,$1200                         ; not used
    LD HL,ToneText
    CALL PrintTestText
    CALL AskIfPassed
    CALL NoteResult
    RET
.endproc

;; Shows which tests have failed, and starts the machine again after SPACE. BREAK is held down for the tests to come
;; again.
;; In: IX = the results
.proc ShowResults
    CALL ClearForTest
    PUSH IX
    POP DE
    LD A,E
    AND D
    CP $FF
    JR NZ,SomeFailed
    LD A,GREEN
    OUT [UlaPort],A
    LD HL,AllPassedText
    CALL PrintTestText
    JR AskAgain
    SomeFailed:
    LD A,RED
    OUT [UlaPort],A
    LD HL,FailedText
    CALL PrintTestText
    LD BC,$0807                         ; not used
    PUSH IX
    POP DE
    PUSH DE

    ; The results in bits 0 to 7, the last test first, and then those in bits 8 to 15.
    LD HL,FailedTexts
    LD D,8
    NextLow:
    RR E
    JR C,LowDone
    PUSH HL
    PUSH DE
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    CALL PrintTestText
    POP DE
    POP HL
    LowDone:
    INC HL
    INC HL
    DEC D
    JR NZ,NextLow
    POP DE
    LD E,D
    LD D,8
    NextHigh:
    RR E
    JR C,HighDone
    PUSH HL
    PUSH DE
    PUSH BC
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    CALL PrintTestText
    POP BC
    POP DE
    POP HL
    INC B
    HighDone:
    INC HL
    INC HL
    DEC D
    JR NZ,NextHigh
    AskAgain:
    LD HL,RepeatText
    LD BC,$1000
    CALL PrintTestText
    Wait:
    CALL AskIfPassed
    JR C,Wait                           ; while it is ENTER: SPACE goes on
    DI
    JP Reset
.endproc

;; The last text.
RepeatText:
    .byte Control::ENTER
    .byte Control::ENTER
    .byte "Hold [BREAK] to repeat tests",TEXT_END

;; Tests the lines of the RS232 and keypad ports, by a plug that brings each output back to an input.
.proc TestSerialLines
    LD C,<SoundRegisterPort
    LD D,>SoundRegisterPort
    LD E,>SoundDataPort
    LD B,D
    LD A,SoundRegister::PORT
    OUT [C],A
    LD A,$FF
    LD B,E
    OUT [C],A
    LD B,D
    IN A,[C]
    CP $FF
    JR NZ,Failed
    LD A,$FE                            ; bit 0 to bit 7
    LD B,E
    OUT [C],A
    LD B,D
    IN A,[C]
    CP $7E
    JR NZ,Failed
    LD A,$FD                            ; bit 1 to bit 6
    LD B,E
    OUT [C],A
    LD B,D
    IN A,[C]
    CP $BD
    JR NZ,Failed
    LD A,$FB                            ; bit 2 to bit 5
    LD B,E
    OUT [C],A
    LD B,D
    IN A,[C]
    CP $DB
    JR NZ,Failed
    LD A,$F7                            ; bit 3 to bit 4
    LD B,E
    OUT [C],A
    LD B,D
    IN A,[C]
    CP $E7
    JR NZ,Failed
    SCF
    JP NoteResult
    Failed:
    OR A
    JP NoteResult
.endproc

;; Makes a tone with <SPEAKER>, and asks whether it was heard.
.proc TestSpeaker
    CALL ClearForTest
    LD A,RED
    OUT [UlaPort],A
    LD A,BLUE*8
    LD [BorderColor],A
    LD HL,SpeakerText
    CALL PrintTestText
    LD HL,$0100
    LD DE,$0A00
    CALL BeepForTest::WithLength
    LD BC,$1200                         ; not used
    LD HL,ToneText
    CALL PrintTestText
    CALL AskIfPassed
    CALL NoteResult
    RET
.endproc

;; Plays the three tones of <ChordRegisters> one after the other and then together, and asks whether they were heard.
.proc TestSoundChip
    CALL ClearForTest
    LD A,CYAN
    OUT [UlaPort],A
    LD HL,SoundChipText
    CALL PrintTestText
    LD C,<SoundRegisterPort
    LD D,>SoundRegisterPort
    LD E,>SoundDataPort
    LD HL,ChordRegisters
    NextRegister:
    LD A,[HL]
    INC HL
    BIT 7,A
    JR NZ,Play
    LD B,D
    OUT [C],A
    LD A,[HL]
    INC HL
    LD B,E
    OUT [C],A
    JR NextRegister
    Play:
    LD C,<SoundRegisterPort
    LD D,>SoundRegisterPort
    LD E,>SoundDataPort
    LD L,3
    LD H,$FE                            ; channel A's tone
    NextTone:
    LD B,D
    LD A,SoundRegister::MIXER
    OUT [C],A
    LD B,E
    OUT [C],H
    PUSH HL
    PUSH DE
    PUSH BC
    CALL WaitAlmostASecond
    POP BC
    POP DE
    POP HL
    SCF
    RL H
    DEC L
    JR NZ,NextTone
    LD H,$F8                            ; all three
    LD B,D
    LD A,SoundRegister::MIXER
    OUT [C],A
    LD B,E
    OUT [C],H
    PUSH HL
    PUSH DE
    PUSH BC
    CALL WaitAlmostASecond
    POP BC
    POP DE
    POP HL
    LD H,$FF                            ; none
    LD B,D
    LD A,SoundRegister::MIXER
    OUT [C],A
    LD B,E
    OUT [C],H
    LD BC,$0A00                         ; not used
    LD HL,FourSoundsText
    CALL PrintTestText
    CALL AskIfPassed
    JP NoteResult
.endproc

;; What the sound chip's registers get for three tones of 1732, 866 and 433 Hz, as a register and its value each, and
;; $80 at the end.
ChordRegisters:
    .byte SoundRegister::TONE_A,$40
    .byte SoundRegister::TONE_A+1,$00
    .byte SoundRegister::TONE_B,$80
    .byte SoundRegister::TONE_B+1,$00
    .byte SoundRegister::TONE_C,$00
    .byte SoundRegister::TONE_C+1,$01
    .byte SoundRegister::NOISE,$1F
    .byte SoundRegister::VOLUME_A,$0F
    .byte SoundRegister::VOLUME_B,$0F
    .byte SoundRegister::VOLUME_C,$0F
    .byte $80
