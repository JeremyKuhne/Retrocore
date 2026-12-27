; retrocore: style=strict

;; The factory's own copy of 48 BASIC's tone, and its tests of the disk drive and the tape's input.

;; Makes a tone, as <Basic48::Beep> does.
;;
;; Interrupts are on when it returns.
;; In: HL = half a wave's length in T-states, divided by 4, less 30; DE = the waves, less 1
;; Out: DE = 0
.proc TestBeep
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
    OR TAPE_OUTPUT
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
    XOR SPEAKER
    OUT [UlaPort],A
    LD B,H
    LD C,A
    BIT SPEAKER_BIT,A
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
    EI
    POP IX
    RET
.endproc

;; Where each direction and button is in <JoystickText>, as the line and 3, and the column: five for the first joystick,
;; as the bits of its keys, and five for the second.
JoystickPlaces:
    .byte 17,6, 15,6, 19,6, 17,9, 17,3
    .byte 17,16, 17,22, 19,19, 15,19, 17,19

;; The names in the same order: fire, up, down, right and left, and then left, right, down, up and fire. Nothing
;; uses them.
JoystickNames:
    .byte "FIUPDNRILF"
    .byte "LFRIDNUPFI"

;; Runs the disk drive's test of ROM 2, `FactoryDiskTest`, through a copy of <RunDiskTestCode>, and notes the result.
.proc TestDisk
    LD HL,RunDiskTestCode
    LD DE,RunDiskTest
    LD BC,TestTapeInput-RunDiskTestCode
    LDIR
    JP RunDiskTest
.endproc

;; Copies the test from ROM 2 to the RAM and runs it, with ROM 1 in place. It is itself copied to <RunDiskTest>, as this
;; ROM goes away.
.proc RunDiskTestCode
    LD A,ROM_HIGH                       ; ROM 2
    LD BC,PlusPort
    OUT [C],A
    LD HL,DISK_TEST
    LD DE,DiskTestCopy
    LD BC,DISK_TEST_SIZE
    LDIR
    LD A,0
    LD BC,PlusPort
    OUT [C],A
    LD [PlusSwitch],A
    LD A,ROM_LOW                        ; ROM 1
    LD B,>BankPort
    OUT [C],A
    LD [BankSwitch],A
    EI
    PUSH IX
    CALL DiskTestCopy
    POP IX
    PUSH AF
    LD A,0                              ; this ROM
    LD BC,BankPort
    OUT [C],A
    LD [BankSwitch],A
    POP AF
    CALL NoteResult
    RET
.endproc

;; Shows how often the tape's signal changes, as a mark on a bar, for the head's azimuth screw, until ENTER or SPACE
;; says how it went.
.proc TestTapeInput
    CALL ClearForTest
    LD HL,TapeInputText
    CALL PrintTestText
    CALL WaitAndClearKey
    DI

    ; Black marks in every sixth column.
    LD HL,Colors+7*COLUMNS+1
    LD DE,6
    LD B,E
    LD A,D
    NextMark:
    LD [HL],A
    ADD HL,DE
    DJNZ NextMark

    ; Counts how often the signal changes in 4,095 readings. The first one always counts as a change.
    Measure:
    LD HL,0
    LD DE,$1000
    LD C,$FE
    LD B,SPACE_ROW
    IN A,[C]
    BIT 0,A
    JP Z,WaitAndClearKey::Failed
    LD BC,ENTER_ROW<<8|UlaPort
    IN A,[C]
    BIT 0,A
    JP Z,WaitAndClearKey::Passed
    NextReading:
    DEC DE
    LD A,D
    OR E
    JR Z,Counted
    IN A,[UlaPort]
    AND TAPE_INPUT
    CP C
    JR Z,NextReading
    INC HL
    LD C,A
    JR NextReading
    Counted:
    RL L                                ; HL = the count by 8, so that H has a 32nd of it
    RL H
    RL L
    RL H
    RL L
    RL H
    LD L,H
    LD A,COLUMNS
    CP H
    JR NC,InRange
    LD L,COLUMNS
    InRange:
    XOR A
    LD H,A
    LD DE,Colors+9*COLUMNS-1
    LD B,COLUMNS
    LD A,BRIGHT_BIT|BLUE*8
    EI
    HALT
    DI
    NextColumn:
    LD [DE],A
    DEC DE
    DJNZ NextColumn
    INC DE
    ADD HL,DE
    LD A,BRIGHT_BIT|CYAN*8
    LD [HL],A
    JR Measure
.endproc

;; Waits for half a second, and forgets the last key.
;; Out: carry = set
.proc WaitAndClearKey
    EI
    LD B,25
    Wait:
    HALT
    DJNZ Wait
    LD HL,Flags
    RES NEW_KEY,[HL]
    SCF
    RET
    Failed:
    AND A
    CALL NoteResult
    JR WaitAndClearKey
    Passed:
    SCF
    CALL NoteResult
    JR WaitAndClearKey
.endproc

;; What to do for <TestTapeInput>.
TapeInputText:
    .byte Control::AT,0,0,"Insert test tape, press PLAY,",Control::ENTER
    .byte "and adjust azimuth screw for",Control::ENTER
    .byte "maximum reading on screen.",Control::ENTER
    .byte "Press [ENTER] if successful,",Control::ENTER
    .byte "press [SPACE] if failed",Control::ENTER
    .byte TEXT_END
