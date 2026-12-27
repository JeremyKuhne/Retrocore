; retrocore: style=strict

;; A test of the disk drive from the factory: "Integral disk test V1.5". The factory's test in ROM 0 copies it to $6000
;; and runs it there, with ROM 1 in place for its printing.
;;
;; The user needs a disk that the test may write on its first side. The second side has to be write protected, and to
;; have been made for the test: each byte of a track's first sector is 17 times the track's number, counted from 1.

;; The texts of <DiskTestTexts>.
.enum DiskTestText
    CLEAR_LINE              ;; ENTER; not used
    TITLE                   ;; the test's name
    DRIVES                  ;; which drives there are
    NO_INTERFACE            ;; the test can't run
    TESTING                 ;; which drive is tested
    INSERT_1                ;; asks for the disk's first side
    REMOVE                  ;; asks for the disk to be taken out
    INSERT_2                ;; asks for the second side
    NOT_PROTECTED           ;; the second side can be written
    NO_SPIN_TEST            ;; not used
    CHECKING                ;; the second side is read
    SPEED                   ;; the speed is measured
    DATA_WRONG              ;; a sector has something else
    KEYS                    ;; what the user can do
    FORMATTING              ;; tracks are written
    SPEED_IS                ;; the speed's difference
    SPEED_WRONG             ;; it is too much
.endenum

;; In A with carry clear: the test has failed, and the user has been told.
TEST_FAILED = $FF
;; What <CountLoops> gives at the right speed.
SPEED_LOOPS = 19501
;; <TestReady>'s wait, in loops.
READY_LOOPS = $4000

;; The test, with its questions.
;; Out: carry = set if the drive works
.proc FactoryDiskTest
    CALL UseSyntaxRom
    CallBasic Basic48::ClearScreen
    LD A,SCREEN_STREAM
    CallBasic Basic48::OpenChannel
    CALL TestDrives
    PUSH AF
    LD HL,PassedText
    JR C,Print
    CP TEST_FAILED
    CALL NZ,PrintDosError
    LD HL,FailedText
    Print:
    CALL PrintTestLine
    LD A,DiskTestText::KEYS
    CALL PrintTestText
    POP HL
    AskKey:
    PUSH HL
    CALL WaitForTestKey
    POP HL
    AND $DF                             ; as a capital
    CP 'R'
    JP Z,FactoryDiskTest
    CP 'Q'
    JR NZ,AskKey
    PUSH HL                             ; the result
    POP AF
    RET
.endproc

;; Tests drive A, and drive B if there is one.
;; Out: carry = set if they work; or else A = the error, or <TEST_FAILED> if it is on the screen already
.proc TestDrives
    LD A,DiskTestText::TITLE
    CALL PrintTestText
    CALL UseDosRom
    CALL Dos::InitializeDos
    CALL UseSyntaxRom
    RET NC
    CALL UseDosRom
    CALL Dos::TestInterface
    CALL UseSyntaxRom
    JR C,HasInterface
    LD A,DiskTestText::NO_INTERFACE
    CALL PrintTestText
    XOR A                               ; carry = clear
    LD A,TEST_FAILED
    RET
    HasInterface:
    XOR A
    LD [TestedUnit],A
    LD A,DiskTestText::DRIVES
    CALL PrintTestText
    CALL UseDosRom
    CALL Dos::TestDriveB
    CALL UseSyntaxRom
    LD A,'A'
    JR NC,HaveLast
    LD A,'&'
    RST $10
    LD A,'B'
    RST $10
    LD A,'B'
    HaveLast:
    LD [LastTestDrive],A
    LD A,Control::ENTER
    RST $10
    LD IX,TestDriveBlock
    LD A,0                              ; the +3's format
    CALL UseDosRom
    CALL Dos::SelectFormat
    CALL UseSyntaxRom
    RET NC
    CALL TestDrive
    RET NC
    LD A,1
    LD [TestedUnit],A
    LD A,[LastTestDrive]
    CP 'B'
    CALL Z,TestDrive
    RET
.endproc

;; Tests a drive: writes six tracks and reads them, twice, measures the speed, and reads the disk's second side.
;; In: TestedUnit = the unit
;; Out: carry = set if it works; or else A = the error, or <TEST_FAILED> if it is on the screen already
.proc TestDrive
    LD A,DiskTestText::TESTING
    CALL PrintTestText
    LD A,[TestedUnit]
    ADD A,'A'
    RST $10
    LD A,Control::ENTER
    RST $10
    CALL TestReady
    JR Z,NoDisk
    LD A,DiskTestText::REMOVE
    CALL PrintTestText
    WaitForNone:
    CALL TestReady
    JR NZ,WaitForNone
    NoDisk:
    LD A,DiskTestText::INSERT_1
    CALL PrintTestText
    WaitForDisk:
    CALL TestReady
    JR Z,WaitForDisk
    CALL UseDosRom
    CALL Dos::InitializeDriver
    CALL UseSyntaxRom

    ; The speed.
    LD D,0
    CALL FormatTestTrack
    RET NC
    CALL TestSpeed
    RET NC
    CALL UseDosRom
    CALL Dos::InitializeDriver
    CALL UseSyntaxRom

    ; Tracks 0, 19 and 39 get one byte everywhere, and 18, 1 and 38 another one.
    LD A,DiskTestText::FORMATTING
    CALL PrintTestText
    LD A,$E5
    LD [TestByte],A
    LD D,19
    CALL FormatTestTrack
    RET NC
    LD D,0
    CALL FormatTestTrack
    RET NC
    LD D,39
    CALL FormatTestTrack
    RET NC
    LD A,$AA
    LD [TestByte],A
    LD D,18
    CALL FormatTestTrack
    RET NC
    LD D,1
    CALL FormatTestTrack
    RET NC
    LD D,38
    CALL FormatTestTrack
    RET NC
    LD A,$E5
    LD [TestByte],A
    LD D,0
    CALL CheckTrack
    RET NC
    LD D,19
    CALL CheckTrack
    RET NC
    LD D,39
    CALL CheckTrack
    RET NC
    LD A,$AA
    LD [TestByte],A
    LD D,1
    CALL CheckTrack
    RET NC
    LD D,18
    CALL CheckTrack
    RET NC
    LD D,38
    CALL CheckTrack
    RET NC

    ; The same tracks once more, with 0.
    XOR A
    LD [TestByte],A
    LD D,0
    CALL FormatTestTrack
    RET NC
    LD D,1
    CALL FormatTestTrack
    RET NC
    LD D,18
    CALL FormatTestTrack
    RET NC
    LD D,19
    CALL FormatTestTrack
    RET NC
    LD D,38
    CALL FormatTestTrack
    RET NC
    LD D,39
    CALL FormatTestTrack
    RET NC
    LD D,0
    CALL CheckTrack
    RET NC
    LD D,1
    CALL CheckTrack
    RET NC
    LD D,18
    CALL CheckTrack
    RET NC
    LD D,19
    CALL CheckTrack
    RET NC
    LD D,38
    CALL CheckTrack
    RET NC
    LD D,39
    CALL CheckTrack
    RET NC

    ; The second side.
    LD A,DiskTestText::REMOVE
    CALL PrintTestText
    WaitForNoneAgain:
    CALL TestReady
    JR NZ,WaitForNoneAgain
    CallBasic Basic48::ClearAll
    LD A,DiskTestText::INSERT_2
    CALL PrintTestText
    WaitForSecond:
    CALL TestReady
    JR Z,WaitForSecond
    CALL UseDosRom
    CALL Dos::InitializeDriver
    CALL UseSyntaxRom
    LD A,[TestedUnit]
    LD C,A
    CALL UseDosRom
    CALL Dos::GetDriveStatus
    CALL UseSyntaxRom
    AND 1<<STATUS3_WRITE_PROTECTED
    JR NZ,IsProtected
    LD A,DiskTestText::NOT_PROTECTED
    CALL PrintTestText
    XOR A                               ; carry = clear
    LD A,TEST_FAILED
    RET
    IsProtected:
    LD A,DiskTestText::CHECKING
    CALL PrintTestText
    LD B,40
    NextTrack:
    PUSH BC
    LD A,B
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,B                             ; 17 times the track, from 1 on
    LD [TestByte],A
    DEC B
    LD D,B
    CALL CheckTrack
    POP BC
    RET NC
    DJNZ NextTrack
    LD A,DiskTestText::REMOVE
    CALL PrintTestText
    WaitForNoneLast:
    CALL TestReady
    JR NZ,WaitForNoneLast
    CallBasic Basic48::ClearAll
    XOR A
    SCF
    RET
.endproc

;; Measures how fast the disk turns, and shows the difference from the right speed.
;; Out: carry = set if it is less than 3%; or else A = <TEST_FAILED>
.proc TestSpeed
    LD A,DiskTestText::SPEED
    CALL PrintTestText
    CALL Measure                        ; once to start with, as that isn't used
    CALL Measure
    PUSH HL
    LD HL,'0'<<8|'0'
    LD [SpeedNumber+1],HL
    POP HL
    PUSH DE
    LD [MeasuredLoops],HL
    LD DE,SPEED_LOOPS
    OR A
    SBC HL,DE
    LD A,'-'                            ; more loops: it is slower
    JR NC,HaveSign
    LD A,'+'
    HaveSign:
    LD [SpeedNumber],A
    POP DE
    LD A,D
    PUSH AF
    OR E
    JR Z,GetDifference                  ; DE is 0 for less than 65536 loops
    POP AF
    LD A,99
    JP HavePercent
    GetDifference:
    POP AF
    LD HL,[MeasuredLoops]
    LD DE,SPEED_LOOPS
    JR NC,Subtract
    EX DE,HL
    Subtract:
    XOR A
    SBC HL,DE
    LD DE,SPEED_LOOPS/100
    NextPercent:
    OR A
    SBC HL,DE
    JR C,HavePercent
    INC A
    JR NextPercent
    HavePercent:
    PUSH AF
    OR A
    JR Z,Show
    LD B,A
    Count:
    LD HL,SpeedNumber+2
    CALL AddOne
    DJNZ Count
    Show:
    LD A,DiskTestText::SPEED_IS
    CALL PrintTestText
    POP AF
    CP 3
    LD A,DiskTestText::SPEED_WRONG
    PUSH AF
    CALL NC,PrintTestText
    POP AF
    LD A,TEST_FAILED
    RET
.endproc

;; Adds 1 to a number in a text.
;; In: HL = its last digit
;; Keeps: BC, DE
.proc AddOne
    LD A,[HL]
    INC A
    LD [HL],A
    CP '9'+1
    RET NZ
    LD [HL],'0'
    DEC HL
    JR AddOne
.endproc

;; Tests that a track's first sector has the byte <TestByte> everywhere.
;; In: D = the track, TestedUnit = the unit
;; Out: carry = set if so; or else A = the error, or <TEST_FAILED>
.proc CheckTrack
    LD B,9                              ; meant for all sectors, but nothing comes back for them
    PUSH BC
    DEC B
    LD A,[TestedUnit]
    LD E,B
    LD C,A
    LD B,0
    LD E,0                              ; always the first sector
    LD HL,TestSector
    LD IX,TestDriveBlock
    CALL UseDosRom
    CALL Dos::ReadSector
    CALL UseSyntaxRom
    POP BC
    RET NC
    PUSH BC
    LD HL,TestSector
    LD BC,SECTOR_SIZE
    NextByte:
    LD A,[TestByte]
    CP [HL]
    JR NZ,IsWrong
    INC HL
    DEC BC
    LD A,B
    OR C
    JR NZ,NextByte
    POP BC
    SCF
    RET
    IsWrong:
    POP BC
    LD A,DiskTestText::DATA_WRONG
    CALL PrintTestText
    XOR A                               ; carry = clear
    LD A,TEST_FAILED
    RET
.endproc

;; Formats a track with the byte <TestByte>.
;; In: D = the track, TestedUnit = the unit
;; Out: carry = set if it worked; or else A = the error
.proc FormatTestTrack
    LD A,[TestByte]
    LD E,A
    LD B,0                              ; page 0
    LD A,[TestedUnit]
    LD C,A
    LD HL,TestIdentifiers
    CALL MakeIdentifiers
    LD IX,TestDriveBlock
    CALL UseDosRom
    CALL Dos::FormatTrack
    CALL UseSyntaxRom
    RET
.endproc

;; Makes the identifiers of a track's nine sectors.
;; In: D = the track, HL = the place for them
;; Keeps: AF, BC, DE, HL
.proc MakeIdentifiers
    PUSH AF
    PUSH BC
    PUSH HL
    LD B,9
    NextSector:
    LD [HL],D                           ; the track
    INC HL
    LD [HL],0                           ; the head
    INC HL
    LD A,10
    SUB B
    LD [HL],A                           ; the number, from 1 on
    INC HL
    LD [HL],2                           ; 512 bytes
    INC HL
    DJNZ NextSector
    POP HL
    POP BC
    POP AF
    RET
.endproc

;; Measures how long the controller looks for a sector that isn't there.
;; Out: HL, DE = the count, as <CountLoops> has it
.proc Measure
    CALL TestReady
    JR Z,Measure
    CALL UseDosRom
    CALL Dos::MotorOn
    CALL UseSyntaxRom
    DI
    CALL CountLoops
    EI
    RET
.endproc

;; Has the controller look for sector 254 on track 0, which it does until the disk has turned twice, and counts the
;; loops.
;; Out: HL = the loops, DE = the higher part of the number
.proc CountLoops
    LD BC,ControllerStatusPort
    IN A,[C]
    BIT CONTROLLER_BUSY,A
    JR NZ,CountLoops
    LD A,COMMAND_USUAL_BITS|ControllerCommand::READ
    CALL SendTestByte
    LD A,[TestedUnit]
    CALL SendTestByte
    XOR A                               ; the track
    CALL SendTestByte
    XOR A                               ; the head
    CALL SendTestByte
    LD A,254                            ; the sector
    CALL SendTestByte
    LD A,3                              ; 1024 bytes
    CALL SendTestByte
    LD A,254                            ; the last sector
    CALL SendTestByte
    LD A,42                             ; the gap
    CALL SendTestByte
    LD A,$FF
    CALL SendTestByte
    LD HL,0
    LD DE,0
    NextWait:
    LD BC,ControllerStatusPort
    Count:
    IN A,[C]
    BIT 7,A
    JR NZ,IsReady
    INC HL
    LD A,H
    OR L
    JR NZ,Count
    INC DE
    JR Count
    IsReady:
    BIT 5,A                             ; is there data?
    JR Z,WaitForResults
    LD BC,ControllerDataPort
    IN A,[C]
    JR NextWait
    WaitForResults:
    LD BC,ControllerStatusPort
    IN A,[C]
    BIT 7,A
    JR Z,WaitForResults
    RET
.endproc

;; Sends a byte to the controller.
;; In: A = the byte
;; Out: D = the byte
;; Keeps: E, HL
.proc SendTestByte
    LD D,A
    LD BC,ControllerStatusPort
    Wait:
    IN A,[C]
    AND $E0
    CP $80                              ; ready for a byte, and no data is on its way
    JR NZ,Wait
    LD BC,ControllerDataPort
    LD A,D
    OUT [C],A
    EX [SP],HL                          ; a wait
    EX [SP],HL
    EX [SP],HL
    EX [SP],HL
    RET
.endproc

;; Tests whether there is a disk in the drive.
;; Out: zero = clear if there is one
.proc TestReady
    LD A,[TestedUnit]
    LD C,A
    CALL UseDosRom
    CALL Dos::GetDriveStatus
    CALL UseSyntaxRom
    LD BC,READY_LOOPS                   ; asks twice, with a wait
    Wait:
    PUSH BC
    POP BC
    DEC BC
    LD A,B
    OR C
    JR NZ,Wait
    LD A,[TestedUnit]
    LD C,A
    CALL UseDosRom
    CALL Dos::GetDriveStatus
    CALL UseSyntaxRom
    AND STATUS3_READY
    RET
.endproc

;; Prints one of the test's texts.
;; In: A = its number, one of <DiskTestText>
.proc PrintTestText
    PUSH AF
    LD A,$FF                            ; no question while it scrolls
    LD [ScrollCount],A
    POP AF
    LD HL,DiskTestTexts
    JP PrintNumberedText
.endproc

;; The texts, each up to a 0, as <DiskTestText> has them. The one with the speed gets its number there.
DiskTestTexts:
    .byte Control::ENTER,0
    .byte "Integral disk test  V1.5",Control::ENTER,0
    .byte Control::ENTER,"Found Drive(s) :A",0
    .byte "NO DISK INTERFACE !",Control::ENTER,Control::ENTER,"Test Aborted.",0
    .byte Control::ENTER,"Testing Drive ",0
    .byte Control::ENTER,"Insert side 1 of test disk.",Control::ENTER,0
    .byte Control::ENTER,"Remove disk from drive",Control::ENTER,0
    .byte Control::ENTER,"Insert side 2 of test disk.",0
    .byte Control::ENTER,"Disk is not write-protected.",Control::ENTER,0
    .byte Control::ENTER,"Spin test not implemented.",Control::ENTER,0
    .byte Control::ENTER,"Checking Data.",Control::ENTER,0
    .byte Control::ENTER,"Starting spin-speed test.",Control::ENTER,0
    .byte Control::ENTER,"Data not read correctly.",Control::ENTER,0
    .byte Control::ENTER,"Press R to repeat, Q to quit",Control::ENTER,0
    .byte "Formatting tracks.",Control::ENTER,0
    .byte "Spin speed difference "

;; The number in that text: a sign and two digits.
SpeedNumber:
    .byte "*00 %",Control::ENTER,0
    .byte Control::ENTER,"Spin speed is INCORRECT !",Control::ENTER,0

;; What the test ends with if the drive works.
PassedText:
    .byte Control::ENTER,"The disk drive test passed.",0

;; What it ends with if not.
FailedText:
    .byte Control::ENTER,"The disk drive test failed.",0

;; Goes to the screen's upper left corner. Nothing calls it.
;; Keeps: AF
.proc GoToCornerStale
    PUSH AF
    LD A,Control::AT
    RST $10
    XOR A
    RST $10
    XOR A
    RST $10
    POP AF
    RET
.endproc

;; Prints what an error of +3DOS is.
;; In: A = the error, a <DosError>
.proc PrintDosError
    LD HL,DosErrorTexts
    CP DosError::UNSUITABLE_MEDIA+1
    JR C,HaveNumber
    SUB DosError::BAD_NAME-DosError::UNSUITABLE_MEDIA-1
    HaveNumber:
    CALL PrintNumberedText
    LD A,Control::ENTER
    RST $10
    RET
.endproc

;; Prints a text of a list.
;; In: HL = the list, A = the text's number, from 0 on
.proc PrintNumberedText
    LD B,A
    INC B
    XOR A
    NextText:
    PUSH HL
    POP DE
    NextCharacter:
    CP [HL]
    INC HL
    JR NZ,NextCharacter
    DJNZ NextText
    EX DE,HL
.endproc

;; Prints a text up to a 0 or $FF.
;; In: HL = the text
;; Out: HL = the place after it
.proc PrintTestLine
    LD A,[HL]
    INC HL
    OR A
    RET Z
    CP TEXT_END
    RET Z
    CallBasic Basic48::Restart10
    JR PrintTestLine
.endproc

;; What the errors of +3DOS are, each up to a 0: 0 to 9, and then from 20 on.
DosErrorTexts:
    .byte "Drive not ready.",0
    .byte "Disc is write protected.",0
    .byte "Disc seek fail.",0
    .byte "Disc CRC data error.",0
    .byte "No data on disc.",0
    .byte "Address mark missing.",0
    .byte "Unrecognized disc format.",0
    .byte "Unknown disc error. - Well done !",0
    .byte "Disc changed while in use.",0
    .byte "Wrong type of disc in drive.",0
    .byte "Bad filename.",0
    .byte "Bad parameter.",0
    .byte "Drive not found.",0
    .byte "File not found.",0
    .byte "File already exists.",0
    .byte "End of file.",0
    .byte "Disc full.",0
    .byte "Directory full.",0
    .byte "Read-only file.",0
    .byte "File not open, or wrong access.",0
    .byte "Access denied, file in use.",0
    .byte "Cannot rename between drives",0
    .byte "Extent is missing.",0
    .byte "Uncached. (software error)",0
    .byte "File too big.",0
    .byte "Disc not bootable",0
    .byte "Drive was in use.",0
    .byte "You should never see this.",0

;; Waits for a new key.
;; Out: A = the key
.proc WaitForTestKey
    LD HL,Flags
    RES NEW_KEY,[HL]
    Wait:
    BIT NEW_KEY,[HL]
    JR Z,Wait
    LD A,[LastKey]
    RES NEW_KEY,[HL]
    RET
.endproc

;; Starts the machine again. Nothing calls it.
.proc ResetFromTest
    DI
    LD BC,PlusPort
    XOR A
    OUT [C],A
    LD BC,BankPort
    OUT [C],A
    JP $0000                            ; ROM 0
.endproc

;; Puts ROM 2 and page 7 in place, for +3DOS.
;; Keeps: AF, BC, DE, HL, IX
.proc UseDosRom
    DI
    PUSH AF
    PUSH BC
    PUSH HL
    LD BC,BankPort
    LD HL,BankSwitch
    LD A,[HL]
    OR BANK_PAGE
    AND ~ROM_LOW & $FF
    LD [HL],A
    OUT [C],A
    LD HL,PlusSwitch
    LD A,[HL]
    OR ROM_HIGH
    LD [HL],A
    LD BC,PlusPort
    OUT [C],A
    POP HL
    POP BC
    POP AF
    EI
    RET
.endproc

;; Puts ROM 1 and page 0 in place, for BASIC.
;; Keeps: AF, BC, DE, HL, IX
.proc UseSyntaxRom
    DI
    PUSH AF
    PUSH BC
    PUSH HL
    LD BC,BankPort
    LD HL,BankSwitch
    LD A,[HL]
    OR ROM_LOW
    AND ~BANK_PAGE & $FF
    LD [HL],A
    OUT [C],A
    LD A,[PlusSwitch]
    AND ~ROM_HIGH & $FF
    LD [PlusSwitch],A
    LD BC,PlusPort
    OUT [C],A
    POP HL
    POP BC
    POP AF
    EI
    RET
.endproc

;; What <TestSpeed> has measured.
MeasuredLoops:
    .word 0

;; The byte for the sectors.
TestByte:
    .byte $E5

;; The sector that is read.
TestSector:
    .res SECTOR_SIZE

;; The drive's <DriveBlock>, up to <DriveBlock::COMMAND_BITS>. The identifiers go over its last byte's place.
TestDriveBlock:
    .res 26

;; The identifiers for a track's sectors.
TestIdentifiers:
    .res 40

;; The last drive's letter.
LastTestDrive:
    .byte 0

;; The unit that is tested.
TestedUnit:
    .byte 0
