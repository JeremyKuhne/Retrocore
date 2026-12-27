; retrocore: style=strict

;; The disk driver, down to the controller's ports: seeks, commands, and the motor.

;; Sets how often a sector is tried.
;; In: A = the number, from 1 on
;; Keeps: AF, BC, DE, HL, IX
.proc SetRetries
    LD [RetryCount],A
    RET
.endproc

;; Tries a command until it works, or for <RetryCount> times.
;; In: HL = the routine, C = the unit and the head, D = the drive's track, IX = the <DriveBlock>
;; Out: carry = set if it worked; or else A = the error
.proc TryCommand
    LD A,[RetryCount]
    LD B,A
    Try:
    PUSH BC
    CALL TryOnce
    POP BC
    RET Z
    CP DosError::NO_DATA
    JR NZ,Next

    ; The sector isn't there. Has the track other numbers?
    PUSH HL
    PUSH DE
    PUSH BC
    LD A,[IX+DriveBlock::COMMAND_BITS]
    CALL ReadId
    CALL TestResults
    POP BC
    POP DE
    POP HL
    JR NZ,Next
    RET NC
    LD A,[ResultSector]
    XOR [IX+DriveBlock::FIRST_SECTOR]
    AND SECTOR_KIND_MASK
    LD A,DosError::DISK_CHANGED
    RET NZ
    RRA                                 ; <DosError::NO_DATA> again
    Next:
    DJNZ Try
    OR A
    RET
.endproc

;; Goes to the track, and does a command once. Before every fourth try the head goes to track 0 and back, but before
;; every eighth to the last track and back.
;; In: B = how many tries are left, HL = the routine, C = the unit and the head, D = the drive's track, IX = the
;; <DriveBlock>
;; Out: zero = set to stop, with carry = set if it worked, or A = the error; zero = clear to try again, with A = the
;; error
;; Keeps: DE, HL, IX
.proc TryOnce
    LD A,B
    AND 7
    JR Z,ToLastTrack
    AND 3
    JR NZ,Seek
    PUSH HL
    CALL GetUnitState
    RES POSITION_KNOWN,[HL]
    POP HL
    JR Seek
    ToLastTrack:
    PUSH DE
    LD D,[IX+DriveBlock::TRACKS]
    DEC D
    CALL SeekTrack
    POP DE
    RET NC
    Seek:
    CALL SeekTrack
    RET NC
    PUSH HL
    PUSH DE
    PUSH BC
    CALL CallDriverRoutine
    POP BC
    POP DE
    CALL TestResults
    POP HL
    RET
.endproc

;; Tests whether there is a unit 1. A drive that isn't there is neither ready nor write protected.
;; Out: carry = set if there is one
;; Keeps: BC, DE, IX
.proc TestDriveB
    PUSH BC
    LD C,1
    CALL GetDriveStatus
    POP BC
    AND STATUS3_THERE
    RET Z
    SCF
    RET
.endproc

;; Gives a drive's status: the controller's third status byte.
;; In: C = the unit, and the head in bit 2
;; Out: A = the status
;; Keeps: BC, DE, IX
.proc GetDriveStatus
    CALL MotorOn
    CALL ReadDriveStatus
    JP StartMotorTimer
.endproc

;; Calls the routine at HL, as a CALL of this one.
;; In: HL = the routine
.proc CallDriverRoutine
    JP [HL]
.endproc

;; Works out a power of 2, less 1.
;; In: A = the power
;; Out: A = the result
;; Keeps: C, DE, HL, IX
.proc GetMask
    OR A
    RET Z
    LD B,A
    LD A,1
    Double:
    ADD A,A
    DJNZ Double
    DEC A
    RET
.endproc

;; Multiplies HL by a power of 2.
;; In: HL = the number, B = the power
;; Out: HL = the result
;; Keeps: C, DE, IX
.proc ShiftHlLeft
    LD A,B
    OR A
    RET Z
    Shift:
    ADD HL,HL
    DJNZ Shift
    RET
.endproc

;; Divides HL by a power of 2.
;; In: HL = the number, B = the power
;; Out: HL = the result
;; Keeps: C, DE, IX
.proc ShiftHlRight
    LD A,B
    OR A
    RET Z
    Shift:
    SRL H
    RR L
    DJNZ Shift
    RET
    .res 18                             ; not used
.endproc

;; The times of the +3's drive: those from <MotorOnTime> to <StepTime>, and two bytes for the controller: how long the
;; head stays loaded after a command, in units of 32 milliseconds, and how long it takes to load.
DriveTimes:
    .byte 10,50,175,30,12
    .byte 15,3

;; Tests whether there is a disk controller, as the +2A has none.
;; Out: carry = set if there is one
;; Keeps: BC, DE, HL, IX
.proc TestInterface
    PUSH BC
    LD BC,ControllerStatusPort
    IN A,[C]
    ADD A,1                             ; it isn't $FF
    CCF
    POP BC
    RET
.endproc

;; Sets the disk driver up.
.proc InitializeDriver
    LD HL,UnitStates
    LD B,16
    Clear:
    LD [HL],0
    INC HL
    DJNZ Clear
    LD A,15
    LD [RetryCount],A
    CALL MotorOff
    LD HL,DriveTimes
.endproc

;; Sets the drives' times.
;; In: HL = seven bytes, as <DriveTimes>
.proc SetTimes
    LD DE,MotorOnTime
    LD BC,5
    LDIR

    ; The controller takes 16 less half the milliseconds of a step.
    LD A,[StepTime]
    DEC A
    RLCA
    RLCA
    RLCA
    CPL
    AND $F0
    OR [HL]
    INC HL
    LD H,[HL]
    LD L,A
    LD A,ControllerCommand::SPECIFY
    CALL SendByte
    LD A,L
    CALL SendByte
    LD A,H
    JP SendByte
.endproc

;; Gives what is known of a unit.
;; In: C = the unit
;; Out: HL = its bytes at <UnitStates>
;; Keeps: BC, DE, IX
.proc GetUnitState
    LD A,C
    AND UNIT_MASK
    ADD A,A
    ADD A,<UnitStates
    LD L,A
    ADC A,>UnitStates
    SUB L
    LD H,A
    RET
.endproc

;; Moves a drive's head to a track, if it isn't there.
;;
;; If the head doesn't get to track 0, but does get to the last track, carry is set too, though the head isn't on the
;; track that was asked for.
;; In: C = the unit, D = the drive's track, IX = the <DriveBlock>
;; Out: carry = set if it worked; or else A = the error, zero = set
;; Keeps: C, DE, HL, IX
;; Errors: <DosError::SEEK_FAIL>, <DosError::NOT_READY>
.proc SeekTrack
    PUSH HL
    CALL GetUnitState
    CALL TrySeek
    POP HL
    RET
.endproc

;; Moves a drive's head to a track, with up to <RetryCount> tries.
;;
;; If the head doesn't get to track 0, but does get to the last track, carry is set too, though the head isn't on the
;; track that was asked for.
;; In: C = the unit, D = the drive's track, HL = the unit's bytes at <UnitStates>, IX = the <DriveBlock>
;; Out: carry = set if it worked; or else A = the error, zero = set
.proc TrySeek
    LD A,[RetryCount]
    LD B,A
    Try:
    BIT POSITION_KNOWN,[HL]
    JR NZ,IsKnown
    INC HL
    LD [HL],0
    DEC HL
    CALL GoToTrackZero
    JR NC,NotAtZero
    SET POSITION_KNOWN,[HL]
    IsKnown:
    LD A,D
    INC HL
    CP [HL]
    DEC HL
    SCF
    RET Z                               ; it is there already
    OR A
    JR NZ,Step
    CALL GoToTrackZero
    JR Moved
    Step:
    CALL StepToTrack
    Moved:
    JR NC,Failed
    INC HL
    LD [HL],D
    RET
    NotAtZero:
    PUSH DE
    CALL NZ,GoToLastTrack               ; the other way, but not if the drive isn't ready
    POP DE
    Failed:
    RES POSITION_KNOWN,[HL]
    RET Z
    CALL ClearInterrupts
    DJNZ Try
    CP A                                ; zero = set, carry = clear
    RET
.endproc

;; Moves a drive's head to track 0, with a second try, as the controller gives up after 77 steps.
;; In: C = the unit, HL = the unit's bytes at <UnitStates>, IX = the <DriveBlock>
;; Out: carry = set if it worked; or else A = the error, zero = set if the drive isn't ready
;; Keeps: BC, DE, HL, IX
.proc GoToTrackZero
    CALL Recalibrate
    RET Z
.endproc

;; Has the controller move a drive's head to track 0.
;; In: C = the unit, HL = the unit's bytes at <UnitStates>, IX = the <DriveBlock>
;; Out: carry = set if it worked; or else A = the error, zero = set if the drive isn't ready
;; Keeps: BC, DE, HL, IX
.proc Recalibrate
    PUSH BC
    LD B,[IX+DriveBlock::TRACKS]
    DEC B
    BIT DOUBLE_TRACK,[IX+DriveBlock::SIDES]
    JR NZ,HaveSteps
    BIT HAS_80_TRACKS,[HL]
    JR Z,HaveSteps
    LD A,B
    ADD A,A                             ; twice the steps for a disk of 40 tracks in a drive of 80
    LD B,A
    HaveSteps:
    LD A,ControllerCommand::RECALIBRATE
    CALL SendByte
    LD A,C
    AND UNIT_MASK
    JR StepToTrack::WaitForSteps
.endproc

;; Moves a drive's head to the disk's last track.
;; In: C = the unit, HL = the unit's bytes at <UnitStates>, IX = the <DriveBlock>
;; Out: D = the track, and as <StepToTrack>
.proc GoToLastTrack
    LD D,[IX+DriveBlock::TRACKS]
    DEC D
.endproc

;; Has the controller move a drive's head to a track.
;; In: C = the unit, D = the drive's track, HL = the unit's bytes at <UnitStates>, IX = the <DriveBlock>
;; Out: carry = set if it worked; or else A = the error, zero = set if the drive isn't ready
;; Keeps: BC, DE, HL, IX
.proc StepToTrack
    PUSH BC
    LD A,D
    INC HL
    SUB [HL]
    DEC HL
    JR NC,HaveSteps
    CPL
    INC A
    HaveSteps:
    LD B,A
    LD A,ControllerCommand::SEEK
    CALL SendByte
    LD A,C
    CALL SendByte
    LD A,D
    BIT DOUBLE_TRACK,[IX+DriveBlock::SIDES]
    JR NZ,WaitForSteps
    BIT HAS_80_TRACKS,[HL]
    JR Z,WaitForSteps
    LD A,B                              ; twice the steps for a disk of 40 tracks in a drive of 80
    ADD A,A
    LD B,A
    LD A,D
    ADD A,A
    WaitForSteps:
    PUSH HL
    CALL SendByte                       ; the unit, or the track
    NextStep:
    LD A,[StepTime]
    CALL WaitMilliseconds
    DJNZ NextStep
    LD A,[SettleTime]
    CALL WaitMilliseconds
    LD HL,ResultCount
    CALL GetInterruptStatus
    CALL TestSeek
    POP HL
    POP BC
    RET
.endproc

;; Waits.
;; In: A = how many milliseconds
;; Out: A = 0, L = 0
;; Keeps: BC, DE, H, IX
.proc WaitMilliseconds
    LD L,220
    Wait:
    DEC L
    JR NZ,Wait
    DEC A
    JR NZ,WaitMilliseconds
    RET
.endproc

;; Tests how a seek ended.
;; In: C = the unit, HL = <ResultCount>, with the results of <GetInterruptStatus> after it
;; Out: carry = set if it worked; or else A = the error, zero = set if the drive isn't ready
;; Errors: <DosError::SEEK_FAIL>, <DosError::NOT_READY>
.proc TestSeek
    LD A,C
    OR STATUS0_SEEK_END
    INC HL
    XOR [HL]
    AND ~STATUS0_HEAD & $FF
    SCF
    RET Z
    LD A,[HL]
    AND STATUS0_RESULT
    XOR STATUS0_INVALID
    JR Z,Failed
    LD A,[HL]
    XOR C
    AND UNIT_MASK
    JR Z,Ended
    CALL GetInterruptStatus             ; it is the other unit's
    JR TestSeek
    Ended:
    LD A,[HL]
    AND STATUS0_NOT_READY
    XOR STATUS0_NOT_READY
    RET Z                               ; A = 0, <DosError::NOT_READY>
    Failed:
    LD A,DosError::SEEK_FAIL
    OR A
    RET
.endproc

;; Makes an error of a command's results.
;; In: C = the unit and the head, HL = <ResultCount>, with the results after it
;; Out: zero = set to stop, with carry = set if it worked, or A = the error; zero = clear to try again, with A = the
;; error
;; Keeps: BC, DE, IX
.proc TestResults
    INC HL
    LD A,[HL]
    XOR C
    SCF
    RET Z
    AND STATUS0_NOT_READY
    XOR STATUS0_NOT_READY
    RET Z                               ; A = 0, <DosError::NOT_READY>
    INC HL
    LD A,[HL]
    CP STATUS1_END                      ; the command went on to the track's end, as nobody stops it
    SCF
    RET Z
    XOR STATUS1_WRITE_PROTECTED
    LD A,DosError::WRITE_PROTECTED
    RET Z
    LD A,DosError::CRC_ERROR
    BIT STATUS1_CRC_ERROR,[HL]
    RET NZ
    INC A                               ; <DosError::NO_DATA>
    BIT STATUS1_NO_DATA,[HL]
    RET NZ
    INC A                               ; <DosError::NO_ADDRESS_MARK>
    BIT STATUS1_NO_MARK,[HL]
    RET NZ
    INC A
    INC A                               ; <DosError::UNKNOWN_ERROR>
    RET
.endproc

;; Asks the controller for ended seeks until there are no more.
;; Keeps: AF, BC, DE, HL, IX
.proc ClearInterrupts
    PUSH HL
    PUSH AF
    LD HL,ResultCount
    Next:
    CALL GetInterruptStatus
    AND STATUS0_RESULT
    CP STATUS0_INVALID
    JR NZ,Next
    POP AF
    POP HL
    RET
.endproc

;; Asks the controller how a seek ended.
;; In: HL = <ResultCount>
;; Out: HL = <ResultCount>, A = the first result
;; Keeps: BC, DE, HL, IX
.proc GetInterruptStatus
    LD A,ControllerCommand::GET_INTERRUPT_STATUS
    CALL SendByte
    JR ReadResults::Read
.endproc

;; Asks the controller for a drive's status.
;; In: C = the unit, and the head in bit 2
;; Out: HL = <ResultCount>, A = the first result
;; Keeps: BC, DE, IX
.proc ReadDriveStatus
    LD A,ControllerCommand::GET_DRIVE_STATUS
    CALL SendByte
    LD A,C
    CALL SendByte
.endproc

;; Reads the results of a command.
;; Out: HL = <ResultCount>, A = the first result
;; Keeps: BC, DE, IX
.proc ReadResults
    LD HL,ResultCount
    Read:
    PUSH DE
    PUSH BC
    LD BC,ControllerStatusPort
    LD D,0
    INC HL
    PUSH HL
    Wait:
    IN A,[C]
    ADD A,A                             ; carry = the controller is ready, sign = the byte's way
    JR NC,Wait
    JP P,Done                           ; there are no more
    LD B,>ControllerDataPort
    IN A,[C]
    LD B,>ControllerStatusPort
    LD [HL],A
    INC HL
    INC D
    EX [SP],HL                          ; a wait
    EX [SP],HL
    EX [SP],HL
    EX [SP],HL
    JR Wait
    Done:
    POP HL
    LD A,[HL]
    DEC HL
    LD [HL],D
    POP BC
    POP DE
    RET
.endproc

;; Does a command that reads, but keeps only the first bytes.
;; In: HL = the command, a <ControllerBlock>
;; Out: HL = <ResultCount>, A = the first result
.proc ReadStartController
    CALL SendCommand
    CALL ReadStartData
    JP ReadResults
.endproc

;; Does a command that reads.
;; In: HL = the command, a <ControllerBlock>
;; Out: HL = <ResultCount>, A = the first result
.proc ReadController
    CALL SendCommand
    CALL ReadData
    JP ReadResults
.endproc

;; Does a command that writes, and waits until the head is off.
;; In: HL = the command, a <ControllerBlock>
;; Out: HL = <ResultCount>, A = the first result
.proc WriteController
    CALL SendCommand
    CALL WriteData
    LD A,[WriteOffTime]
    Wait:
    DEC A
    INC BC
    INC BC
    INC BC
    JR NZ,Wait
    JP ReadResults
.endproc

;; Sends a command to the controller, but not its last byte, as the data has to follow that fast. Interrupts are off
;; after it.
;; In: HL = the command, a <ControllerBlock>
;; Out: A = the last byte, HL = the data's address, D = what <BankPort> gets for the page, E = the low byte of the
;; data's length, BC = <BankPort>
.proc SendCommand
    CALL ClearInterrupts
    LD A,[BankSwitch]
    AND ~BANK_PAGE & $FF
    OR [HL]
    LD B,A
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD C,[HL]
    PUSH BC
    INC HL
    INC HL
    LD B,[HL]
    INC HL
    DEC B
    NextByte:
    LD A,[HL]
    INC HL
    CALL SendByte
    DJNZ NextByte
    LD A,[HL]
    EX DE,HL
    POP DE
    LD BC,BankPort
    DI
    RET
.endproc

;; Has the controller read a sector's identifier.
;; In: A = <DriveBlock::COMMAND_BITS>, C = the unit and the head
;; Out: HL = <ResultCount>, A = the first result
.proc ReadId
    CALL ClearInterrupts
    AND COMMAND_MFM
    OR ControllerCommand::READ_ID
    CALL SendByte
    LD A,C
    CALL SendByte
    JP ReadResults
.endproc

;; Sends a byte to the controller, if it takes one.
;; In: A = the byte
;; Keeps: BC, DE, HL, IX
.proc SendByte
    PUSH DE
    PUSH BC
    LD D,A
    LD BC,ControllerStatusPort
    Wait:
    IN A,[C]
    ADD A,A
    JR NC,Wait
    ADD A,A
    JR C,Done                           ; it has results for us
    LD B,>ControllerDataPort
    OUT [C],D
    EX [SP],HL                          ; a wait
    EX [SP],HL
    Done:
    POP BC
    POP DE
    RET
.endproc

;; Turns the drives' motors on, and waits until they run, if they were off.
;; Keeps: AF, BC, DE, HL, IX
.proc MotorOn
    PUSH BC
    PUSH AF
    XOR A
    LD [MotorTimer],A
    LD A,[PlusSwitch]
    BIT MOTOR_ON_BIT,A
    JR NZ,Done
    OR MOTOR_ON
    CALL SetPlusPort
    LD A,[MotorOnTime]
    NextTenth:
    PUSH AF
    LD BC,MOTOR_TENTH
    Wait:
    DEC BC
    LD A,B
    OR C
    JR NZ,Wait
    POP AF
    DEC A
    JR NZ,NextTenth
    Done:
    POP AF
    POP BC
    RET
.endproc

;; Has the interrupt turn the motors off after <MotorOffTime>.
;; Keeps: AF, BC, DE, HL, IX
.proc StartMotorTimer
    PUSH AF
    XOR A
    LD [MotorTimer],A
    LD A,[PlusSwitch]
    AND MOTOR_ON
    JR Z,Done
    LD A,[MotorOffTime]
    LD [MotorTimer],A
    Done:
    POP AF
    RET
.endproc

;; Turns the motors off.
;; Keeps: AF, BC, DE, HL, IX
.proc MotorOff
    PUSH AF
    XOR A
    LD [MotorTimer],A
    LD A,[PlusSwitch]
    AND ~MOTOR_ON & $FF
    CALL SetPlusPort
    POP AF
    RET
.endproc

;; Sets <PlusPort>, and notes it in <PlusSwitch>.
;; In: A = the value
;; Keeps: A, BC, DE, HL, IX
.proc SetPlusPort
    PUSH BC
    LD B,A
    LD A,R                              ; parity = set if interrupts are on
    LD A,B
    LD BC,PlusPort
    DI
    LD [PlusSwitch],A
    OUT [C],A
    POP BC
    RET PO
    EI
    RET
.endproc

;; Sends a command's last byte, and reads the first bytes of its data. The others are read and lost.
;; In: A, BC, DE, HL = what <SendCommand> gives
.proc ReadStartData
    CALL SendByte
    OUT [C],D                           ; the data's page
    LD BC,ControllerStatusPort
    LD D,CONTROLLER_EXECUTES
    JR Wait
    Read:
    LD B,>ControllerDataPort
    INI
    LD B,>ControllerStatusPort
    DEC E
    JP Z,WaitToLose
    Wait:
    IN A,[C]
    JP P,Wait
    AND D
    JP NZ,Read
    JR WriteData::Ended
    Lose:
    LD B,>ControllerDataPort
    IN A,[C]
    LD B,>ControllerStatusPort
    WaitToLose:
    IN A,[C]
    JP P,WaitToLose
    AND D
    JP NZ,Lose
    JR WriteData::Ended
.endproc

;; Sends a command's last byte, and reads its data.
;; In: A, BC, DE, HL = what <SendCommand> gives
.proc ReadData
    CALL SendByte
    OUT [C],D                           ; the data's page
    LD BC,ControllerStatusPort
    LD D,CONTROLLER_EXECUTES
    JR Wait
    Read:
    LD B,>ControllerDataPort
    INI
    LD B,>ControllerStatusPort
    Wait:
    IN A,[C]
    JP P,Wait
    AND D
    JP NZ,Read
    JR WriteData::Ended
.endproc

;; Sends a command's last byte, and writes its data.
;; In: A, BC, DE, HL = what <SendCommand> gives
.proc WriteData
    CALL SendByte
    OUT [C],D                           ; the data's page
    LD BC,ControllerStatusPort
    LD D,CONTROLLER_EXECUTES
    JR Wait
    Write:
    LD B,(>ControllerDataPort)+1        ; OUTI counts B down first
    OUTI
    LD B,>ControllerStatusPort
    Wait:
    IN A,[C]
    JP P,Wait
    AND D
    JP NZ,Write

    ; The usual page comes back, and interrupts are on again.
    Ended:
    LD A,[BankSwitch]
    LD BC,BankPort
    OUT [C],A
    EI
    RET
    .res 7                              ; not used
.endproc
