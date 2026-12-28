; retrocore: style=strict

;; The Microdrives' motors, and reading and writing their tapes.
;;
;; The drives are a chain, through which a bit goes a drive further at each pulse of the clock line; the motor of the
;; drive that has it runs. The Z80 waits at <TapePort> for each byte.

;; Starts a drive's motor and stops all others, and waits until a cartridge with sectors goes by. With 0 it only stops
;; them. Interrupts are off after this, but on again if A was 0.
;; In: A = the drive, 0 for none
;; Errors: Microdrive not present, BREAK into program
.proc SetMotor
    PUSH HL
    CP 0
    JR NZ,Start
    CALL ShiftMotors
    EI
    POP HL
    RET
    Start:
    DI
    CALL ShiftMotors
    LD HL,5000
    WaitForSpeed:
    DEC HL
    LD A,H
    OR L
    JR NZ,WaitForSpeed

    ; There are blocks on the tape if the gap signal goes away for a while.
    LD HL,5000
    NextTry:
    LD B,6
    NextLook:
    CALL TestBreak
    IN A,[ControlPort]
    AND GAP
    JR NZ,InGap
    DJNZ NextLook
    POP HL
    RET
    InGap:
    DEC HL
    LD A,H
    OR L
    JR NZ,NextTry
    CALL SetMotor                       ; with A = 0, this stops the motor
    RST $20
    .byte Interface1Error::NO_MICRODRIVE
.endproc

;; Sends the bits for the 8 drives along the chain, the last drive's first.
;; In: A = the drive whose motor starts, 0 for none
;; Keeps: DE, HL
.proc ShiftMotors
    PUSH DE
    LD DE,$0100                         ; what <LinePort> gets to be at rest: D at the drive's step, E at the others
    NEG
    ADD A,9                             ; C = the step with the bit
    LD C,A
    LD B,8
    Next:
    DEC C
    JR NZ,NotThisOne

    ; The drive's step: <COMMS_DATA> is 0.
    LD A,D
    OUT [LinePort],A
    LD A,CONTROL_IDLE
    OUT [ControlPort],A
    CALL WaitForMotors
    LD A,CONTROL_IDLE & ~COMMS_CLOCK
    OUT [ControlPort],A
    CALL WaitForMotors
    JR Shifted
    NotThisOne:
    LD A,CONTROL_IDLE | COMMS_DATA
    OUT [ControlPort],A
    LD A,E
    OUT [LinePort],A
    CALL WaitForMotors
    LD A,(CONTROL_IDLE | COMMS_DATA) & ~COMMS_CLOCK
    OUT [ControlPort],A
    CALL WaitForMotors
    Shifted:
    DJNZ Next
    LD A,D
    OUT [LinePort],A
    LD A,CONTROL_IDLE
    OUT [ControlPort],A
    POP DE
    RET
.endproc

;; Waits for about a millisecond.
;; Keeps: AF, BC, DE, HL
.proc WaitForMotors
    PUSH BC
    PUSH AF
    LD BC,135
    CALL Wait
    POP AF
    POP BC
    RET
.endproc

;; Writes a header.
;; In: HL = the block, with its preamble
;; Keeps: HL
;; Errors: Drive 'write' protected
.proc WriteHeader
    PUSH HL
    LD DE,HEADER_BLOCK_SIZE
    JR WriteBlock::Write
.endproc

;; Writes a record.
;; In: HL = the block, with its preamble
;; Keeps: HL
;; Errors: Drive 'write' protected
.proc WriteBlock
    PUSH HL
    LD DE,RECORD_BLOCK_SIZE
    Write:
    IN A,[ControlPort]
    AND WRITE_ENABLED
    JR NZ,Enabled
    RST $20
    .byte Interface1Error::WRITE_PROTECTED
    Enabled:
    LD A,[TransferBorder]
    OUT [UlaPort],A
    LD A,CONTROL_WRITE
    OUT [ControlPort],A
    INC D
    LD A,D
    LD B,E                              ; the first round has the count's low byte, and the others are 256
    LD C,TapePort
    NOP
    NOP
    NOP
    Next:
    OTIR
    DEC A
    JR NZ,Next
    LD A,CONTROL_ERASE                  ; the gap that follows is erased
    OUT [ControlPort],A
    CALL RestoreBorder
    POP HL
    RET
.endproc

.if VERSION = VERSION_2

;; Ends the reading of a block that doesn't come. As the byte at its start is changed, its checksum is wrong.
.proc GiveUp
    POP BC
    POP HL
    INC [HL]
    RET
.endproc
.endif

;; Reads a header, or a record's first bytes.
;; In: HL = where to put it
;; Keeps: HL
;; Errors: BREAK into program
.proc ReadShortBlock
    PUSH HL
    LD DE,DESCRIPTOR_SIZE+1
    .if VERSION = VERSION_2
    LD HL,0                             ; the longest time to look for it
    .endif
    JR ReadRecordBlock::Read
.endproc

;; Reads a record.
;; In: HL = where to put it
;; Keeps: HL
;; Errors: BREAK into program
.proc ReadRecordBlock
    PUSH HL
    LD DE,DESCRIPTOR_SIZE+1+RECORD_SIZE+1
    .if VERSION = VERSION_2
    LD HL,500                           ; the time to look for it
    .endif
    Read:
    LD B,E
    LD C,D
    INC C                               ; the first round has the count's low byte, and the others are 256
    PUSH BC

    ; A block starts after a gap: <GAP> has to be 1 eight times, and then 0 six times.
    WaitForGap:
    LD B,8
    .if VERSION = VERSION_2
    DEC HL
    LD A,H
    OR L
    JR Z,GiveUp
    .endif
    InGap:
    CALL TestBreak
    IN A,[ControlPort]
    AND GAP
    JR Z,WaitForGap
    DJNZ InGap
    WaitForBlock:
    LD B,6
    .if VERSION = VERSION_2
    DEC HL
    LD A,H
    OR L
    JR Z,GiveUp
    .endif
    InBlock:
    CALL TestBreak
    IN A,[ControlPort]
    AND GAP
    JR NZ,WaitForBlock
    DJNZ InBlock
    .if VERSION = VERSION_1
    POP BC
    LD A,CONTROL_IDLE
    OUT [ControlPort],A
    POP HL
    PUSH HL
    WaitForSync:
    IN A,[ControlPort]                  ; for ever, if the preamble's end doesn't come
    AND SYNC
    JR NZ,WaitForSync
    .else
    LD A,CONTROL_IDLE
    OUT [ControlPort],A
    LD B,60
    WaitForSync:
    IN A,[ControlPort]
    AND SYNC
    JR Z,Synchronized
    DJNZ WaitForSync
    JR WaitForGap                       ; the preamble's end didn't come
    Synchronized:
    POP BC
    POP HL
    PUSH HL
    .endif
    CALL TestBreak
    LD A,C
    LD C,TapePort
    Next:
    INIR
    DEC A
    JR NZ,Next
    LD A,CONTROL_IDLE
    OUT [ControlPort],A
    POP HL
    RET
.endproc

;; Stops the program if BREAK is down.
;; Keeps: BC, DE, HL
;; Errors: BREAK into program
.proc TestBreak
    LD A,SPACE_ROW
    IN A,[UlaPort]
    RRA
    RET C                               ; SPACE is up
    LD A,CAPS_SHIFT_ROW
    IN A,[UlaPort]
    RRA
    RET C                               ; CAPS SHIFT is up
    .if VERSION = VERSION_2
    CALL RestoreBorder
    .endif
    LD [IY],ErrorCode::BREAK_INTO_PROGRAM
    RST $28
.endproc

;; Waits.
;; In: BC = the count of steps of 26 clocks
;; Keeps: AF, DE, HL
.proc Wait
    PUSH AF
    Next:
    DEC BC
    LD A,B
    OR C
    JR NZ,Next
    POP AF
    RET
.endproc

.if VERSION = VERSION_2

;; Reads a record that FORMAT has written, and compares its data and what follows.
;; In: HL = where to put the record's first bytes
;; Out: zero = it's right
;; Keeps: HL
;; Errors: BREAK into program
.proc TestFormattedRecord
    PUSH HL
    PUSH BC
    WaitForGap:
    LD B,8
    InGap:
    CALL TestBreak
    IN A,[ControlPort]
    AND GAP
    JR Z,WaitForGap
    DJNZ InGap
    WaitForBlock:
    LD B,6
    InBlock:
    CALL TestBreak
    IN A,[ControlPort]
    AND GAP
    JR NZ,WaitForBlock
    DJNZ InBlock
    LD A,CONTROL_IDLE
    OUT [ControlPort],A
    LD B,60
    WaitForSync:
    IN A,[ControlPort]
    AND SYNC
    JR Z,Synchronized
    DJNZ WaitForSync
    JR WaitForGap
    Synchronized:
    POP BC
    POP HL
    PUSH HL
    CALL TestBreak
    LD C,TapePort
    LD E,FORMAT_BYTE
    LD B,DESCRIPTOR_SIZE+1
    LD D,FORMAT_TAIL_SIZE-2
    INIR

    ; The data: 256 bytes, 256 more, and 100.
    TestFirst:
    IN A,[C]
    CP E
    JR NZ,Done
    DJNZ TestFirst
    TestSecond:
    IN A,[C]
    CP E
    JR NZ,Done
    DJNZ TestSecond
    LD B,D
    TestRest:
    IN A,[C]
    CP E
    JR NZ,Done
    DJNZ TestRest
    XOR A
    Done:
    POP HL
    RET
.endproc

;; Writes a record for FORMAT, whose data are all <FORMAT_BYTE>, with <FORMAT_TAIL_SIZE> more after them. A part of the
;; tape that is bad shows up better so.
;; In: HL = the record, with its preamble
;; Keeps: HL
.proc WriteFormattedRecord
    PUSH HL
    LD A,[TransferBorder]
    OUT [UlaPort],A
    LD A,CONTROL_WRITE
    OUT [ControlPort],A
    LD E,FORMAT_TAIL_SIZE
    LD C,TapePort
    LD B,PREAMBLE_SIZE+DESCRIPTOR_SIZE+1
    LD A,FORMAT_BYTE
    NOP
    OTIR
    WriteFirst:
    OUT [C],A
    DJNZ WriteFirst
    WriteSecond:
    OUT [C],A
    DJNZ WriteSecond
    LD B,E
    WriteRest:
    OUT [C],A
    DJNZ WriteRest
    LD A,CONTROL_ERASE
    OUT [ControlPort],A
    CALL RestoreBorder
    POP HL
    RET
.endproc
.endif
