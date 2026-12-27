; retrocore: style=strict

;; The drives, for the BIOS and for AMSDOS: records of 128 bytes through a buffer of one sector, the formats, and the
;; work of the disk controller and the motor.
;;
;; The routines of the extended jump block that use the disk begin with <Disk::Start> and end in <Disk::End>, which
;; keep all registers but A and, after an error, HL.

.scope Disk continued

;; Selects a drive. A drive that wasn't selected before gets the format of the disk in it.
;; In: C = the drive, 0 or 1; E = bit 0 is set if the drive was selected before
;; Out: HL = its <DriveHeader>, or 0 if there is no such drive or its disk can't be read
;; Keeps: B
.proc SelectDrive
    LD A,C
    CP 2
    LD HL,0
    RET NC
    LD A,E
    RRA
    JR C,Select                         ; it was selected before
    LD E,C
    LD A,Parameters::IS_FIXED
    CALL GetParameter
    OR A
    JR NZ,Select                        ; its format is not to be changed
    PUSH HL
    CALL DetectFormat
    POP HL                              ; HL = 0
    RET NC
    Select:
    LD A,C
    LD [Drive],A
    LD HL,Area::HEADER_A
    OR A
    JR Z,Done
    LD HL,Area::HEADER_B
    Done:
    JP Messages::AddHlToArea
.endproc

;; Sets where records come from or go.
;; In: BC = the address
;; Keeps: A, F, BC, DE, HL
.proc SetAddress
    LD [Address],BC
    RET
.endproc

;; Moves to track 0, and writes the sector in the buffer if it was changed.
;; Out: C = 0
.proc GoHome
    CALL WriteBuffer
    LD C,0
    ; Falls into SetTrack.
.endproc

;; Sets the track.
;; In: C = the track
;; Out: A = the track
.proc SetTrack
    LD A,C
    LD [Track],A
    RET
.endproc

;; Sets the record.
;; In: C = its number in the track
;; Out: A = the number
.proc SetRecord
    LD A,C
    LD [Record],A
    RET
.endproc

;; Writes a record: puts it in the sector in the buffer, which goes to the disk later, or at once for the directory.
;; In: C = the <RecordKind>, or 0; <Drive>, <Track>, <Record> and <Address>
;; Out: A = 0 if it was written, or the error with <DiskStatus::ERROR>
.proc WriteRecord
    PUSH BC
    LD A,C
    CP RecordKind::NEW_BLOCK
    CALL Z,StartBlock
    CALL IsInNewBlock                   ; carry = the sector needn't be read first
    CALL C,AdvanceNewBlock
    CALL LoadSector
    POP BC
    RET NC
    CALL PutRecord
    DEC C                               ; <RecordKind::DIRECTORY>
    SCF
    CALL Z,WriteBuffer
    RET NC
    LD A,0                              ; the flags stay
    RET
.endproc

;; Reads a record.
;; In: Drive, Track, Record, Address = what is read, and where it goes
;; Out: A = 0 if it was read, or the error with <DiskStatus::ERROR>
.proc ReadRecord
    XOR A                               ; the sector has to be read; the writing of a new block has ended
    LD [NewRecords],A
    CALL LoadSector
    CALL GetRecord
    RET NC
    LD A,0                              ; the flags stay
    RET
.endproc

;; Gives the place of a record in its track. The places are the same as the numbers.
;; In: BC = the record
;; Out: HL = the record
.proc TranslateRecord
    LD H,B
    LD L,C
    RET
.endproc

;; Reads the header of the next sector that passes the head, for <TryOften>.
;; In: E = the drive
;; Out: A, F = as <GetResults>
.proc ReadId
    LD BC,Port::DISK_CONTROLLER
    LD A,DiskCommand::READ_ID
    CALL SendByte
    LD A,E
    CALL SendByte
    JP GetResults
.endproc

;; Gives a drive the format of the disk in it, by the number of any sector.
;; In: E = the drive
;; Out: carry = set if the disk could be read
.proc DetectFormat
    CALL Start
    LD A,Parameters::TRACK
    CALL GetParameter
    LD D,A                              ; the track where the head is
    LD C,Message::READ_FAILED
    LD HL,ReadId
    CALL TryOften
    RET NC
    LD A,[Results+5]                    ; the sector's number
    ; Falls into SelectFormat.
.endproc

;; Sets a drive's parameters for a format.
;; In: A = the number of a sector of the format; E = the drive
;; Out: carry = set
.proc SelectFormat
    PUSH AF
    XOR A
    CALL GetParameterAddress
    PUSH HL
    EX DE,HL                            ; DE = the drive's parameters
    LD HL,SystemFormat
    LD BC,Parameters::TRACK             ; not the head's track, and not whether the format is fixed
    LDIR
    POP HL
    POP AF
    AND FORMAT_MASK
    CP SYSTEM_SECTOR&FORMAT_MASK
    SCF
    RET Z
    LD DE,DataFormat
    CP DATA_SECTOR&FORMAT_MASK
    JR Z,Copy
    LD DE,IbmFormat
    Copy:
    LD A,[DE]                           ; the records in a track
    INC DE
    LD [HL],A
    INC HL
    LD A,[DE]
    INC DE
    LD [HL],A
    LD BC,Parameters::LAST_BLOCK-1
    ADD HL,BC
    LD A,[DE]
    INC DE
    LD [HL],A
    INC HL
    LD A,[DE]
    INC DE
    LD [HL],A
    LD BC,Parameters::RESERVED_TRACKS-Parameters::LAST_BLOCK-1
    ADD HL,BC
    EX DE,HL
    LD BC,Parameters::FILLER-Parameters::RESERVED_TRACKS
    LDIR
    SCF
    RET
.endproc

;; What the format with sectors 1 to 8 has different from <SystemFormat>.
IbmFormat:
    .word 32                            ; the records in a track
    .word 155                           ; the highest block
    .word 1                             ; the reserved tracks
    .byte 1, 8, 42, 80                  ; the first sector, the sectors in a track, and the two gaps

;; What the format with sectors $C1 to $C9 has different from <SystemFormat>.
DataFormat:
    .word 36
    .word 179
    .word 0
    .byte DATA_SECTOR, 9, 42, 82

;; The drives' times at the start, for <SetupDisk>.
DefaultTimes:
    .word 50                            ; the motor gets a second to start,
    .word 250                           ; and runs on for 5 seconds
    .byte 175                           ; the write current's end: 1.75 milliseconds
    .byte 15                            ; the head settles in 15 milliseconds
    .byte 12                            ; a step takes 12 milliseconds
    .byte 1                             ; the time to unload the head
    .byte 3                             ; the time to load the head; bit 0: no DMA

;; Sets up the drives' variables, the controller and the motor's timer.
;; In: IY = the <Area>, or <CPM_AREA>
.proc Initialize
    LD DE,Headers
    LD BC,MessagesOff+5-Headers
    CALL Messages::Clear
    CALL MakeHeaders
    CALL TurnMotorOff
    LD HL,DefaultTimes
    CALL SetupDisk
    CALL Kernel::GetCurrentRom
    LD C,A                              ; C = this ROM
    LD B,$80                            ; an event that interrupts give, in a ROM
    LD HL,MotorTicker+6
    LD DE,MotorEvent
    CALL Kernel::InitializeEvent
    LD A,16
    ; Falls into SetRetryCount.
.endproc

;; Sets how often an operation on the disk is tried before it fails.
;; In: A = the count
;; Out: A = the count before
;; Keeps: BC, DE, HL
.proc SetRetryCount
    PUSH HL
    LD HL,[RetryCount]
    LD [RetryCount],A
    LD A,L
    POP HL
    RET
.endproc

;; Sets the drives' times, and gives the controller those that it needs.
;; In: HL = the times, as in <DefaultTimes>
;; Changes: A, F, BC, DE, HL
.proc SetupDisk
    LD DE,MotorOnTime
    LD BC,7
    LDIR
    LD BC,Port::DISK_CONTROLLER
    LD A,DiskCommand::SPECIFY
    CALL SendByte

    ; The high bits are 16 less the time in units of 2 milliseconds.
    LD A,[StepTime]
    DEC A
    RLCA
    RLCA
    RLCA
    CPL
    AND $F0
    OR [HL]
    CALL SendByte
    INC HL
    LD A,[HL]                           ; its bit 0 is always to be set
    JP SendByte
.endproc

;; Gets a drive's state.
;; In: A = the drive
;; Out: carry = set and A = the controller's status register 3: bit 5 = ready, bit 4 = track 0. If bit 6,
;;   write protected, or bit 7, a fault, is set: carry = clear; HL = <ResultCount>; the register is in <Results>
;; Keeps: BC, DE
.proc GetDriveState
    CALL SenseDrive
    RET NC
    LD A,[Results]
    RET
.endproc

;; Asks the controller for a drive's state, and leaves it in <Results>.
;; In: A = the drive
;; Out: A, F, HL = as <End>
.proc SenseDrive
    CALL Start
    PUSH AF
    CALL ClearInterrupts
    LD BC,Port::DISK_CONTROLLER
    LD A,DiskCommand::SENSE_DRIVE
    CALL SendByte
    POP AF
    CALL SendByte
    JP ReadResults
.endproc

;; Writes a sector.
;; In: HL = the 512 bytes; C = the sector's number; D = the track; E = the drive
;; Out: A, F, HL = as <End>
.proc WriteSector
    LD A,DiskCommand::WRITE
    JR FormatTrack::Write
.endproc

;; Formats a track.
;; In: HL = four bytes for each sector: its track, side, number and size; D = the track; E = the drive
;; Out: A, F, HL = as <End>
.proc FormatTrack
    LD A,DiskCommand::FORMAT
    Write:
    CALL Start
    LD B,Message::WRITE_FAILED
    CALL Transfer

    ; The write current has to end before the head moves or the motor stops.
    LD A,[WriteOffTime]
    Wait:
    DEC A
    INC BC                              ; for the time only
    INC BC
    INC BC
    JR NZ,Wait
    RET
.endproc

;; Reads a sector.
;; In: HL = where its 512 bytes go; C = the sector's number; D = the track; E = the drive
;; Out: A, F, HL = as <End>
.proc ReadSector
    CALL Start
    LD A,DiskCommand::READ
    LD B,Message::READ_FAILED
    ; Falls into Transfer.
.endproc

;; Reads or writes a sector, or formats a track, and tries again after errors.
;; In: A = the <DiskCommand>; HL = the data; C = the sector's number; D = the track; E = the drive; B = the <Message>
;;   for an error
;; Out: carry = set if it worked
.proc Transfer
    LD [SectorAddress],HL
    LD H,A
    LD L,C
    LD [SectorNumber],HL
    LD C,B
    LD HL,TryTransfer
    JP TryOften
.endproc

;; Reads or writes a sector, or formats a track, once, for <TryOften>.
;; In: SectorNumber, Command, SectorAddress = the operation; D = the track; E = the drive
;; Out: A, F = as <GetResults>, but carry = clear and zero = set for an error that can go away
;; Changes: A, F, BC, HL
.proc TryTransfer
    LD HL,[SectorNumber]                ; H = the command; L = the sector
    LD BC,Port::DISK_CONTROLLER
    LD A,H
    CALL SendByte
    LD A,E
    CALL SendByte
    LD A,H
    CP DiskCommand::FORMAT
    JR NZ,ReadOrWrite
    LD A,Parameters::SECTOR_SIZE
    CALL SendParameter
    LD A,Parameters::SECTORS_PER_TRACK
    CALL SendParameter
    LD A,Parameters::FORMAT_GAP
    CALL SendParameter
    LD A,Parameters::FILLER
    CALL GetParameter
    JR Last
    ReadOrWrite:
    LD A,D
    CALL SendByte
    XOR A                               ; side 0
    CALL SendByte
    LD A,L
    CALL SendByte
    LD A,Parameters::SECTOR_SIZE
    CALL SendParameter
    LD A,L                              ; it is the last sector too
    CALL SendByte
    LD A,Parameters::GAP
    CALL SendParameter
    LD A,$FF                            ; the length, which the size has said
    Last:
    CALL MoveData
    EI
    CALL GetTransferResults
    RET C
    RET NZ

    ; The command fails at the end of the track, because nothing told the controller to stop. That is its good end.
    LD A,[Results+1]
    ADD A,A
    RET C
    XOR A
    RET
.endproc

;; Gives the last byte of a command, and moves the data of a sector between the controller and memory. It
;; leaves interrupts off.
;; In: A = the byte; H = the command; SectorAddress = the data; BC = the controller's status register
;; Changes: A, F, HL
.proc MoveData
    DI
    CALL SendByte
    LD A,H
    LD HL,[SectorAddress]
    CP DiskCommand::READ
    JR NZ,WaitWrite
    JR WaitRead
    ReadByte:
    INC C                               ; the data register
    IN A,[C]
    LD [HL],A
    DEC C
    INC HL
    WaitRead:
    IN A,[C]
    JP P,WaitRead                       ; no byte yet
    AND DiskStatus::EXECUTING
    JR NZ,ReadByte
    RET
    WriteByte:
    INC C
    LD A,[HL]
    OUT [C],A
    DEC C
    INC HL
    WaitWrite:
    IN A,[C]
    JP P,WaitWrite
    AND DiskStatus::EXECUTING
    JR NZ,WriteByte
    RET
.endproc

;; Does an operation on a track until it works. After <RetryCount> times it asks what to do.
;; In: HL = the operation's routine, which gives carry = set if it worked, and zero = set if the try counts; D = the
;;   track;
;;   E = the drive; C = the <Message> for an error
;; Out: carry = set if it worked or the error is to be ignored
.proc TryOften
    LD A,[RetryCount]
    LD B,A
    Again:
    CALL TryNear
    RET C                               ; it worked
    JR Z,Failed                         ; all tries are used up

    ; Moves the head away before it goes on: now over all tracks, now to track 0.
    LD A,B
    AND %100
    JR Z,Align
    PUSH DE
    LD D,TRACK_COUNT-1
    CALL Seek
    POP DE
    JR Again
    Align:
    PUSH HL
    LD A,Parameters::IS_ALIGNED
    CALL GetParameterAddress
    LD [HL],0
    POP HL
    JR Again
    Failed:
    LD A,C
    PUSH BC
    CALL AskAboutError
    POP BC
    JR NZ,TryOften                      ; R was typed
    RET
.endproc

;; Tries an operation up to four times, with movements of the head to the next tracks and back between them.
;; In: HL = the operation's routine; D = the track; E = the drive; B = the tries that are left
;; Out: carry = set if it worked; zero = set if no tries are left; B = the tries that are left
.proc TryNear
    CALL Try
    RET C
    RET Z
    CALL ClearInterrupts
    CALL Try
    RET C
    RET Z
    LD A,D
    CP TRACK_COUNT-1
    DEC B                               ; a missing neighbor counts as a try
    JR NC,Out
    INC B
    INC D
    CALL Seek                           ; the track further in
    DEC D
    CALL Try
    RET C
    Out:
    RET Z
    LD A,D
    OR A
    JR NZ,Move
    DEC B
    RET
    Move:
    DEC D                               ; the track further out
    CALL Seek
    INC D
    ; Falls into Try.
.endproc

;; Moves the head to a track, and does an operation there. Errors that a message was shown for don't count.
;; In: HL = the operation's routine; D = the track; E = the drive; B = the tries that are left
;; Out: carry = set if it worked; zero = set if no tries are left; B = the tries that are left
.proc Try
    CALL Seek
    PUSH HL
    PUSH BC
    CALL JUMP_TO_HL
    POP BC
    POP HL
    RET C
    JR NZ,Try
    DEC B
    RET
.endproc

;; Moves the head to a track.
;; In: D = the track; E = the drive
;; Out: A, F, HL = as <End>
.proc MoveTrack
    CALL Start
    ; Falls into Seek.
.endproc

;; Moves the head to a track, unless it is there.
;; In: D = the track; E = the drive
;; Out: carry = set. After too many errors it goes to <End> itself.
;; Keeps: BC, DE, HL
.proc Seek
    PUSH HL
    PUSH DE
    PUSH BC
    LD A,[RetryCount]
    LD B,A
    LD A,Parameters::IS_ALIGNED
    CALL GetParameterAddress
    LD A,[HL]
    OR A
    JR NZ,Move
    Align:
    PUSH BC
    LD BC,Port::DISK_CONTROLLER
    LD A,DiskCommand::RECALIBRATE
    CALL SendByte
    LD A,E
    CALL SendByte
    LD A,TRACK_COUNT
    CALL WaitSeek
    JR NC,Test
    LD A,Parameters::TRACK
    CALL GetParameterAddress
    LD [HL],0
    INC HL
    LD [HL],$FF
    POP BC
    Move:
    DEC HL                              ; HL = the track where the head is
    LD A,[HL]
    SUB D
    JR Z,Done
    PUSH BC
    LD BC,Port::DISK_CONTROLLER
    LD A,DiskCommand::SEEK
    CALL SendByte
    LD A,E
    CALL SendByte
    LD A,D
    CALL SendByte
    SUB [HL]
    JR NC,Wait
    LD A,[HL]
    SUB D                               ; A = the distance
    Wait:
    LD [HL],D
    CALL WaitSeek
    Test:
    POP BC
    JR C,Done
    JR NZ,Align
    DEC B
    JP Z,End                            ; no message here
    CALL ClearInterrupts
    JR Align
    Done:
    POP BC
    POP DE
    POP HL
    SCF
    RET
.endproc

;; Waits until the head has moved.
;; In: A = the number of tracks; BC = the controller's status register
;; Out: A, F = as <GetResults>
;; Changes: A, F, and C after a message
.proc WaitSeek
    PUSH AF
    LD A,[StepTime]
    CALL WaitMilliseconds
    POP AF
    DEC A
    JR NZ,WaitSeek
    LD A,[SettleTime]
    CALL WaitMilliseconds
    LD A,DiskCommand::SENSE_INTERRUPT
    CALL SendByte
    JP GetResults
.endproc

;; Waits.
;; In: A = the time in milliseconds
;; Out: A = 0
.proc WaitMilliseconds
    PUSH AF
    LD A,$F6                            ; about a millisecond
    Wait:
    DEC A
    JR NZ,Wait
    POP AF
    DEC A
    JR NZ,WaitMilliseconds
    RET
.endproc

;; Notes that the records from the chosen one on are a new block, whose sectors needn't be read before a write.
;; In: Drive, Track, Record = the chosen record
;; Changes: A, F, BC, DE, HL
.proc StartBlock
    LD HL,Drive
    LD E,[HL]
    LD A,Parameters::BLOCK_MASK
    CALL GetParameter
    INC A
    LD DE,NewRecords
    LD [DE],A
    INC DE
    LD BC,3
    LDIR
    RET
.endproc

;; Tells if the chosen record is the next one of the new block. If it isn't, the new block has ended.
;; Out: carry = set if it is
;; Changes: A, F, B, DE, HL
.proc IsInNewBlock
    LD DE,NewRecords
    LD A,[DE]
    OR A
    RET Z
    INC DE
    LD HL,Drive
    LD B,Record-Drive+1
    Next:
    LD A,[DE]
    XOR [HL]
    JR NZ,End
    INC DE
    INC HL
    DJNZ Next
    SCF
    RET
    End:
    XOR A
    LD [NewRecords],A
    RET
.endproc

;; Goes to the next record of the new block.
;; Changes: DE, HL
;; Keeps: A, F, BC
.proc AdvanceNewBlock
    PUSH AF
    LD HL,NewRecords
    DEC [HL]
    INC HL
    LD E,[HL]
    INC HL
    INC HL
    INC [HL]
    XOR A                               ; <Parameters::RECORDS_PER_TRACK>
    CALL GetParameter
    CP [HL]
    JR NZ,Done
    LD [HL],0
    DEC HL                              ; the next track
    INC [HL]
    Done:
    POP AF
    RET
.endproc

;; Gets the sector of the chosen record into the buffer.
;; In: carry = set if all of the sector will be written, so that it needn't be read
;; Out: carry = set if it is there; A = the error if it isn't
.proc LoadSector
    PUSH AF
    CALL IsInBuffer
    JR C,Present
    CALL WriteBuffer
    POP BC                              ; A and F of the start
    RET NC
    PUSH BC
    CALL SetBufferSector
    POP AF
    JR C,Done                           ; it needn't be read
    CALL GetBufferSector
    CALL ReadSector
    Done:
    PUSH AF
    SBC A,A
    LD [IsLoaded],A
    POP AF
    RET
    Present:
    POP AF
    SCF
    RET
.endproc

;; Tells if the sector of the chosen record is in the buffer.
;; Out: carry = set if it is
.proc IsInBuffer
    LD A,[IsLoaded]
    OR A
    RET Z
    LD BC,Drive
    LD HL,BufferDrive
    LD E,[HL]
    LD A,[BC]
    XOR [HL]
    RET NZ
    INC BC
    INC HL
    LD A,[BC]
    XOR [HL]
    RET NZ
    CALL GetSector
    XOR [HL]
    RET NZ
    SCF
    RET
.endproc

;; Writes the sector in the buffer if it was changed. The buffer is empty after it.
;; Out: A, F, HL = as <End>, or carry = set if there was nothing to write
.proc WriteBuffer
    LD HL,IsLoaded
    LD [HL],0
    DEC HL
    LD A,[HL]
    OR A
    SCF
    RET Z
    INC [HL]                            ; not changed any more
    CALL GetBufferSector
    JP WriteSector
.endproc

;; Notes that the buffer has the sector of the chosen record.
;; Changes: A, F, BC, DE, HL
.proc SetBufferSector
    LD HL,BufferDrive
    LD BC,Drive
    LD A,[BC]
    LD [HL],A
    LD E,A
    INC HL
    INC BC
    LD A,[BC]
    LD [HL],A
    CALL GetSector
    LD [HL],A
    RET
.endproc

;; Gives the sector that a record is in, counted from 0.
;; In: BC = the address before <Record>; E = the drive
;; Out: A = the sector; BC = the address of <Record>; HL = the byte after the one at the start
;; Changes: F, D
.proc GetSector
    INC BC
    INC HL
    LD A,Parameters::RECORDS_PER_SECTOR
    CALL GetParameter
    LD D,A
    LD A,[BC]
    Next:
    SRL D
    RET C
    SRL A
    JR Next
.endproc

;; Gives the place of the sector in the buffer, for <ReadSector> and <WriteSector>.
;; Out: C = the sector's number; D = the track; E = the drive; HL = the buffer
;; Changes: A, F
.proc GetBufferSector
    LD DE,[BufferDrive]
    LD A,Parameters::FIRST_SECTOR
    CALL GetParameter
    LD HL,BufferSector
    ADD A,[HL]
    LD C,A
    ; Falls into GetBuffer.
.endproc

;; Gives the address of the sector's buffer.
;; Out: HL = <Area::SECTOR>
.proc GetBuffer
    LD HL,Area::SECTOR
    JP Messages::AddHlToArea
.endproc

;; Copies the chosen record from the program into the buffer.
;; Keeps: A, F, BC, DE, HL
.proc PutRecord
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH AF
    LD A,$FF
    LD [IsChanged],A
    CALL GetRecordPlace
    CALL Kernel::CopyUp
    JR GetRecord::Done
.endproc

;; Copies the chosen record from the buffer to the program.
;; Keeps: A, F, BC, DE, HL
.proc GetRecord
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH AF
    CALL GetRecordPlace
    EX DE,HL
    LDIR
    Done:
    POP AF
    POP BC
    POP DE
    POP HL
    RET
.endproc

;; Gives the places of the chosen record, for a copy.
;; Out: DE = the place in the buffer; HL = the program's; BC = <RECORD_SIZE>
.proc GetRecordPlace
    LD HL,Drive
    LD E,[HL]
    LD A,Parameters::RECORDS_PER_SECTOR
    CALL GetParameter
    DEC A
    INC HL
    INC HL
    AND [HL]                            ; the record's number in the sector
    LD DE,RECORD_SIZE
    LD HL,Area::SECTOR-RECORD_SIZE
    INC A
    Next:
    ADD HL,DE
    DEC A
    JR NZ,Next
    EX DE,HL
    CALL Messages::AddDeToArea
    LD HL,[Address]
    LD BC,RECORD_SIZE
    RET
.endproc

;; Gets the results of a command, and shows a message if the drive has no disk.
;; In: BC = the controller's status register; E = the drive
;; Out: carry = set if the command worked or the error is to be ignored; zero = clear, with no carry, if it has to be
;;   done
;;   again. If the user cancels it goes to <End>.
.proc GetResults
    CALL ReadResults
    RET C
    LD A,[Results]
    AND DiskStatus::NOT_READY
    RET Z                               ; another error: a try that counts
    LD A,Message::DISK_MISSING
    JR GetTransferResults::Ask
.endproc

;; Gets the results of reading or writing, and shows a message also if the disk is write protected.
;; In: BC = the controller's status register; E = the drive
;; Out: A, F = as <GetResults>, and zero = set for another error
.proc GetTransferResults
    CALL GetResults
    RET C
    RET NZ
    LD A,[Results+1]
    AND DiskStatus::NOT_WRITABLE
    RET Z
    LD A,Message::WRITE_PROTECTED
    Ask:
    CALL AskAboutError
    RET C
    JP Z,End                            ; C was typed, or there are no messages
    RET
.endproc

; retrocore: ignore=keeps:BC -- the DEC C undoes the INC C
;; Reads the results of a command.
;; In: BC = the controller's status register
;; Out: ResultCount, Results = what it gave; carry = set and zero = set if the command ended well; A = the bits of
;;   <DiskStatus::FAILED>
;; Keeps: BC, DE, HL
.proc ReadResults
    PUSH HL
    PUSH DE
    LD D,0
    LD HL,Results
    PUSH HL
    Wait:
    IN A,[C]
    CP DiskStatus::CAN_READ
    JR C,Wait
    INC C                               ; the data register
    IN A,[C]
    DEC C
    LD [HL],A
    INC HL
    INC D
    LD A,5
    Delay:
    DEC A
    JR NZ,Delay
    IN A,[C]
    AND DiskStatus::BUSY
    JR NZ,Wait
    POP HL
    LD A,[HL]
    AND DiskStatus::FAILED
    DEC HL
    LD [HL],D                           ; the count
    POP DE
    POP HL
    RET NZ
    SCF
    RET
.endproc

;; Asks the controller about movements of the head until there is nothing to tell.
;; Changes: A, F
;; Keeps: BC, DE, HL
.proc ClearInterrupts
    PUSH BC
    LD BC,Port::DISK_CONTROLLER
    Next:
    LD A,DiskCommand::SENSE_INTERRUPT
    CALL SendByte
    CALL ReadResults
    CP DiskStatus::INVALID
    JR NZ,Next
    POP BC
    RET
.endproc

;; Gives the controller one of a drive's parameters.
;; In: A = the place in <Parameters>; E = the drive; BC = the controller's status register
;; Out: A = the parameter
.proc SendParameter
    CALL GetParameter
    ; Falls into SendByte.
.endproc

; retrocore: ignore=keeps:BC -- each INC C has its DEC C
;; Gives the controller a byte of a command. If it wants to give results instead, nothing is written.
;; In: A = the byte; BC = its status register
;; Keeps: A, F, BC, DE, HL
.proc SendByte
    PUSH AF
    PUSH AF
    Wait:
    IN A,[C]
    ADD A,A                             ; carry = it is ready
    JR NC,Wait
    ADD A,A                             ; carry = it has a byte to give
    JR NC,Send
    POP AF
    POP AF
    RET
    Send:
    POP AF
    INC C
    OUT [C],A
    DEC C
    LD A,5
    Delay:
    DEC A                               ; the status needs 12 microseconds
    NOP
    JR NZ,Delay
    POP AF
    RET
.endproc

;; Begins an operation: starts the motor and waits until it is fast enough. The rest of the caller runs after it, and
;; its RET goes to <End>.
;; In: A, F, BC, DE, HL = for the operation
;; Out: A, F, BC, DE, HL = for the operation
.proc Start
    LD [CallHl],HL
    EX [SP],HL                          ; HL = the rest of the caller; HL is on the stack
    PUSH DE
    PUSH BC
    LD [Stack],SP                       ; for <End>
    PUSH HL
    LD HL,End
    EX [SP],HL
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH AF
    CALL StopTimer                      ; it stays on for now
    LD A,[MotorOn]
    OR A
    JR NZ,Go
    LD BC,Port::DISK_MOTOR
    LD A,1
    OUT [C],A

    ; The timer sets <MotorOn>.
    LD DE,[MotorOnTime]
    CALL StartTimer
    Wait:
    LD A,[MotorOn]
    OR A
    JR Z,Wait
    Go:
    POP AF
    POP BC
    POP DE
    LD HL,[CallHl]
    RET
.endproc

;; Ends an operation: starts the timer that stops the motor, and gives its registers back to the caller of the
;; operation.
;; In: carry = set if it worked
;; Out: carry = set if it worked; then A = 0, and HL is as at the start. If not: carry = clear; zero = clear; A = the
;;   error: bits of
;;   the controller's status registers 0 and 1, and <DiskStatus::ERROR>; HL = <ResultCount>
;; Keeps: BC, DE
.proc End
    LD SP,[Stack]
    PUSH AF
    LD DE,[MotorOffTime]
    CALL StartTimer
    POP AF
    POP BC
    POP DE
    POP HL
    LD A,0                              ; the flags stay
    RET C
    LD HL,Results
    LD A,[HL]
    AND DiskStatus::NOT_READY
    INC HL
    OR [HL]
    OR DiskStatus::ERROR
    DEC HL
    DEC HL                              ; HL = <ResultCount>
    RET
.endproc

;; Starts the motor's timer.
;; In: DE = the time in fiftieths of a second
.proc StartTimer
    LD HL,MotorTicker
    LD BC,0                             ; only once
    JP Kernel::AddTicker
.endproc

;; The routine of the motor's timer: the motor has come up to speed, or has run on long enough.
.proc MotorEvent
    LD HL,MotorOn
    LD A,[HL]
    CPL
    LD [HL],A
    OR A
    JR Z,StopMotor                      ; it is to stop
    ; Falls into StopTimer.
.endproc

;; Stops the motor's timer.
.proc StopTimer
    LD HL,MotorTicker
    JP Kernel::DeleteTicker
.endproc

;; Stops the motor and its timer.
.proc StopMotor
    CALL StopTimer
    ; Falls into TurnMotorOff.
.endproc

;; Turns the motor off.
;; Out: A = 0
;; Changes: BC
.proc TurnMotorOff
    LD A,0
    LD BC,Port::DISK_MOTOR
    OUT [C],A
    XOR A
    LD [MotorOn],A
    RET
.endproc

;; Makes the headers of the two drives, and their parameters for a system disk.
.proc MakeHeaders
    LD HL,Area::HEADER_B
    LD DE,Area::PARAMETERS_B
    CALL MakeHeader
    LD HL,Area::HEADER_A
    LD DE,Area::PARAMETERS_A
    ; Falls into MakeHeader.
.endproc

;; Makes the header of a drive.
;; In: HL = its place in the <Area>; DE = the place of the drive's parameters
;; Out: Headers, Parameters = the addresses of both
.proc MakeHeader
    CALL Messages::AddDeToArea
    LD [Parameters],DE
    PUSH DE
    CALL Messages::AddHlToArea
    LD [Headers],HL
    PUSH HL
    LD HL,SystemFormat
    LD BC,PARAMETERS_SIZE
    LDIR
    LD C,E                              ; BC = the checksums
    LD B,D
    POP HL
    LD [HL],0                           ; no table of sector numbers
    INC HL
    LD [HL],0
    LD DE,DriveHeader::DIRECTORY-1
    ADD HL,DE
    LD DE,Area::DIRECTORY
    CALL Messages::AddDeToArea
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    POP DE                              ; the parameters
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    LD [HL],C                           ; the checksums
    INC HL
    LD [HL],B
    INC HL
    EX DE,HL
    LD HL,Parameters::ALLOCATION-Parameters::CHECKSUMS
    ADD HL,BC
    EX DE,HL                            ; DE = the bits of the blocks
    LD [HL],E
    INC HL
    LD [HL],D
    RET
.endproc

;; The parameters of a disk with CP/M's system tracks, up to <Parameters::CHECKSUMS>.
SystemFormat:
    .word 36                            ; the records in a track
    .byte 3, 7, 0                       ; blocks of 1K, and one extent in a directory entry
    .word 170, 63                       ; the highest block and directory entry
    .byte $C0, 0                        ; the directory's two blocks
    .word 16, 2                         ; the checksums and the reserved tracks
    .byte SYSTEM_SECTOR, 9              ; the first sector, and the sectors in a track
    .byte 42, 82, FREE_ENTRY            ; the two gaps, and what a formatted disk is filled with
    .byte 2, 4                          ; sectors of 512 bytes, 4 records
    .byte 0, 0, 0                       ; the head isn't aligned; the format isn't fixed

;; Gets one of a drive's parameters.
;; In: A = its place in <Parameters>; E = the drive
;; Out: A = the byte
;; Keeps: BC, DE, HL
.proc GetParameter
    PUSH HL
    CALL GetParameterAddress
    LD A,[HL]
    POP HL
    RET
.endproc

;; Gives the address of one of a drive's parameters.
;; In: A = its place in <Parameters>; E = the drive
;; Out: HL = the address
;; Keeps: BC, DE
.proc GetParameterAddress
    PUSH DE
    LD HL,[Parameters]
    DEC E
    LD DE,Area::PARAMETERS_B-Area::PARAMETERS_A
    JR NZ,Add
    ADD HL,DE
    Add:
    LD E,A                              ; D = 0
    ADD HL,DE
    POP DE
    RET
.endproc

;; Switches the messages of errors on or off. Without them no question is asked, and the error comes back to the caller.
;; In: A = 0 for on, $FF for off
;; Out: A = the value before
;; Keeps: BC, DE
.proc SetMessages
    LD HL,[MessagesOff]
    LD [MessagesOff],A
    LD A,L
    RET
.endproc

;; Shows a message about a drive and asks what to do, unless messages are off.
;; In: A = the <Message>; E = the drive
;; Out: zero = clear: do it again; zero and carry = set: go on; zero = set, carry = clear: give up
;; Changes: A, F, C
.proc AskAboutError
    PUSH AF
    LD A,[MessagesOff]
    OR A
    JR NZ,Cancel
    POP AF
    LD C,E
    JP Messages::AskRetry
    Cancel:
    POP AF
    XOR A
    RET
.endproc

    .res 7, $FF                         ; not used

.endscope
