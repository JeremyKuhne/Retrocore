; retrocore: style=strict

;; The disk driver, from the sectors of a drive to the commands of the controller, which are made in <CommandBlock>.
;;
;; C is a unit here, 0 or 1, D a track and E a sector, both counted from 0. On a disk with two sides, a track is one of
;; either.

;; Makes the command that formats a track.
;; In: B = the page, HL = the sectors' identifiers, D = the track, E = the byte for the sectors, C = the unit, IX = the
;; <DriveBlock>
.proc MakeFormatCommand
    LD A,[IX+DriveBlock::COMMAND_BITS]
    AND COMMAND_MFM
    OR ControllerCommand::FORMAT
    CALL StartCommand
    LD L,[IX+DriveBlock::SECTOR_SHIFT]
    LD H,[IX+DriveBlock::SECTORS]
    LD [CommandBlock+ControllerBlock::TRACK],HL ; the size and the sectors of a track
    LD H,E
    LD L,[IX+DriveBlock::FORMAT_GAP]
    LD [CommandBlock+ControllerBlock::SECTOR],HL ; the gap's length and the byte
    LD A,6
    LD [CommandBlock+ControllerBlock::COUNT],A
    RET
.endproc

;; Makes the command that compares a sector.
;; In: B = the page, HL = the address, D = the track, E = the sector, C = the unit, IX = the <DriveBlock>
.proc MakeCompareCommand
    LD A,[IX+DriveBlock::COMMAND_BITS]
    OR ControllerCommand::COMPARE
    CALL MakeWriteCommand::MakeCommand
    LD [HL],1                           ; every sector
    RET
.endproc

;; Makes the command that reads a sector.
;; In: B = the page, HL = the address, D = the track, E = the sector, C = the unit, IX = the <DriveBlock>
.proc MakeReadCommand
    LD A,[IX+DriveBlock::COMMAND_BITS]
    OR ControllerCommand::READ
    JR MakeWriteCommand::MakeCommand
.endproc

;; Makes the command that writes a sector.
;; In: B = the page, HL = the address, D = the track, E = the sector, C = the unit, IX = the <DriveBlock>
.proc MakeWriteCommand
    LD A,[IX+DriveBlock::COMMAND_BITS]
    AND COMMAND_WRITE_BITS
    OR ControllerCommand::WRITE
    MakeCommand:
    CALL StartCommand
    LD A,E
    ADD A,[IX+DriveBlock::FIRST_SECTOR]
    LD E,A
    PUSH DE
    LD HL,[EncodeRoutine]
    LD A,H
    OR L
    CALL NZ,CallDriverRoutine           ; it can change the sector's identifier in B, D and E
    LD A,E
    LD [CommandBlock+ControllerBlock::SECTOR],A
    LD L,[IX+DriveBlock::SECTOR_SHIFT]
    LD H,E
    LD [CommandBlock+ControllerBlock::SIZE],HL ; the size, and the last sector
    LD A,[IX+DriveBlock::GAP]
    LD [CommandBlock+ControllerBlock::GAP],A
    LD H,B
    LD L,D
    LD [CommandBlock+ControllerBlock::TRACK],HL ; the track and the head
    LD A,9
    LD [CommandBlock+ControllerBlock::COUNT],A
    LD HL,CommandBlock+ControllerBlock::DATA_SIZE
    LD [HL],$FF
    POP DE
    RET
.endproc

;; Makes the part that all commands have.
;; In: A = the command, B = the page, HL = the address, C = the unit, D = the track, IX = the <DriveBlock>
;; Out: B = the head, C = the unit and the head in bit 2, D = the drive's track
;; Keeps: E, IX
.proc StartCommand
    LD [CommandBlock+ControllerBlock::ADDRESS],HL
    LD L,A
    LD A,B
    LD [CommandBlock],A
    CALL GetDriveTrack
    LD H,C
    LD [CommandBlock+ControllerBlock::COMMAND],HL ; and the command
    LD L,[IX+DriveBlock::SECTOR_SIZE]
    LD H,[IX+DriveBlock::SECTOR_SIZE+1]
    LD [CommandBlock+ControllerBlock::LENGTH],HL
    RET
.endproc

;; Works out which track and head of the drive a track is.
;; In: C = the unit, D = the track, IX = the <DriveBlock>
;; Out: B = the head, C = the unit and the head in bit 2, D = the drive's track
;; Keeps: E, HL, IX
.proc GetDriveTrack
    LD A,[IX+DriveBlock::SIDES]
    AND ~(1<<DOUBLE_TRACK) & $FF
    LD B,0
    RET Z                               ; the disk has one side
    DEC A
    JR NZ,OneAfterOther

    ; The sides take turns.
    LD A,D
    RRA
    LD D,A
    LD A,B
    RLA
    LD B,A
    JR HaveHead

    ; First one side, and then the other from the last track to the first.
    OneAfterOther:
    LD A,D
    SUB [IX+DriveBlock::TRACKS]
    JR C,HaveHead
    SUB [IX+DriveBlock::TRACKS]
    CPL
    LD D,A
    INC B
    HaveHead:
    LD A,B
    ADD A,A
    ADD A,A
    OR C
    LD C,A
    RET
.endproc

;; Sets a routine that changes the sectors' identifiers, for a disk that has others.
;;
;; It gets the track in D, the head in B and the sector's number in E, and returns them.
;; In: A = 0 for none, HL = the routine
;; Out: HL = the routine before, or 0
.proc SetEncoder
    OR A
    JR NZ,HaveRoutine
    LD HL,0
    HaveRoutine:
    LD DE,[EncodeRoutine]
    LD [EncodeRoutine],HL
    EX DE,HL
    RET
.endproc

;; Reads the first bytes of a sector.
;; In: A = how many, B = the page, HL = the address, D = the track, E = the sector, C = the unit, IX = the <DriveBlock>
;; Out: carry = set if it worked; or else A = the error
.proc ReadSectorStart
    PUSH AF
    CALL MakeReadCommand
    POP AF
    LD L,A
    LD H,0
    LD [CommandBlock+ControllerBlock::LENGTH],HL
    LD HL,ReadStartOnce
    JR DoCommand
.endproc

;; Has the controller read the first bytes of a sector.
;; Out: HL = <ResultCount>, A = the first result
.proc ReadStartOnce
    LD HL,CommandBlock
    JP ReadStartController
.endproc

;; Reads a sector.
;; In: B = the page, HL = the address, D = the track, E = the sector, C = the unit, IX = the <DriveBlock>
;; Out: carry = set if it worked; or else A = the error
.proc ReadSector
    CALL MakeReadCommand
    LD HL,ReadOnce
    JR DoCommand
.endproc

;; Has the controller read.
;; Out: HL = <ResultCount>, A = the first result
.proc ReadOnce
    LD HL,CommandBlock
    JP ReadController
.endproc

;; Writes a sector.
;; In: B = the page, HL = the address, D = the track, E = the sector, C = the unit, IX = the <DriveBlock>
;; Out: carry = set if it worked; or else A = the error
.proc WriteSector
    CALL TestUnsuitable
    RET NC
    CALL MakeWriteCommand
    JR FormatTrack::Write
.endproc

;; Compares a sector with the memory.
;; In: B = the page, HL = the address, D = the track, E = the sector, C = the unit, IX = the <DriveBlock>
;; Out: carry = set if it worked, with zero = set if they are the same; or else A = the error
.proc CheckSector
    CALL MakeCompareCommand
    CALL FormatTrack::Write
    RET NC
    LD A,[ResultStatus2]
    CP STATUS2_SAME
    SCF
    RET
.endproc

;; Formats a track.
;; In: B = the page, HL = four bytes for each sector: its track, head, number and size, D = the track, E = the byte for
;; the sectors, C = the unit, IX = the <DriveBlock>
;; Out: carry = set if it worked; or else A = the error
.proc FormatTrack
    CALL TestUnsuitable
    RET NC
    CALL MakeFormatCommand
    Write:
    LD HL,WriteOnce
    JR DoCommand
.endproc

;; Has the controller write.
;; Out: HL = <ResultCount>, A = the first result
.proc WriteOnce
    LD HL,CommandBlock
    JP WriteController
.endproc

;; Reads the identifier of the next sector on a track.
;; In: D = the track, C = the unit, IX = the <DriveBlock>
;; Out: carry = set if it worked, with A = the sector's number; or else A = the error; HL = <ResultCount>
.proc ReadSectorId
    CALL ReadAnyId
    LD HL,ResultCount
    RET NC
    LD A,[ResultSector]
    RET
.endproc

;; Has the controller read an identifier.
;; In: D = the track, C = the unit, IX = the <DriveBlock>
;; Out: carry = set if it worked; or else A = the error
.proc ReadAnyId
    CALL GetDriveTrack
    LD HL,ReadIdOnce
    JR DoCommand
.endproc

;; Has the controller read an identifier, once.
;; Out: HL = <ResultCount>, A = the first result
.proc ReadIdOnce
    LD A,[IX+DriveBlock::COMMAND_BITS]
    JP ReadId
.endproc

;; Has the controller do something, with the motor on.
;; In: HL = the routine, C = the unit and the head in bit 2, D = the drive's track, IX = the <DriveBlock>
;; Out: carry = set if it worked; or else A = the error
.proc DoCommand
    CALL MotorOn
    CALL TryCommand
    JP StartMotorTimer
.endproc
