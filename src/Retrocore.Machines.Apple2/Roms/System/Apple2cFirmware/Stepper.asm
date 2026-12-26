; retrocore: style=strict
;; The later IIc ROMs' step and trace, $CA43-$CB2F, which the Monitor's S and T commands start: the Apple II Monitor's,
;; with the 65C02's branches and jumps, and with the Apple keys to slow it down and to stop it.

; The opcodes that are simulated instead of run, and the branch that has none of the others' bits.

;; The opcode of jsr.
OPCODE_JSR = $20

;; The opcode of rts.
OPCODE_RTS = $60

;; The opcode of jmp.
OPCODE_JMP = $4C

;; The opcode of jmp through an address.
OPCODE_JMP_INDIRECT = $6C

;; The opcode of jmp through an address that X is added to.
OPCODE_JMP_INDEXED = $7C

;; The opcode of rti.
OPCODE_RTI = $40

;; The opcode of bra.
OPCODE_BRA = $80

;; The bits of an opcode that tell the other branches: the low five.
BRANCH_OPCODE_MASK = $1F

;; The low five bits of those branches' opcodes ($10, $30, ... $F0), and of no other opcode.
BRANCH_OPCODE_BITS = $10

;; The displacement a stepped branch runs with: from the byte after it in <Stepper::RunArea> to the jump to
;; <Stepper::TakenBranch> at the end of <Stepper::Trailer>.
TAKEN_DISPLACEMENT = 4

;; Running a program one instruction at a time, as the first Apple II's Monitor does.
.scope Stepper

;; The low byte of the command line's return address while the program's instruction runs, so that it sees the program's
;; stack. The same byte is <HorizontalLineEnd>.
;; Also: RTNL (A2RM78, A2RM79)
ReturnAddress = HorizontalLineEnd

;; The high byte of the address at <Stepper::ReturnAddress>. The same byte is <VerticalLineEnd>.
;; Also: RTNH (A2RM78, A2RM79)
ReturnAddressHigh = VerticalLineEnd

;; The nine bytes, from <Address1>, where one of the program's instructions runs: the instruction, padded with nops,
;; then <Stepper::Trailer>'s jumps to <Stepper::FellThrough> and <Stepper::TakenBranch>.
;; Also: XQT (A2RM78, A2RM79)
RunArea = Address1

;; The Monitor's entry, at which a stopped trace goes on.
MonitorEntry = $FF65

;; The column that the registers show from.
REGISTERS_COLUMN = 39

;; How many times Open Apple waits for <Delay>, each about 0.17 seconds.
SLOW_COUNT = 7

.endscope

;; Runs one instruction of the program at <ProgramCounter>/<ProgramCounterHigh> for the Monitor's S and T commands, and
;; shows it and then the registers.
;;
;; At $CA43. With Open Apple down it waits for about a second first, and with Closed Apple down it stops, and so does a
;; BRK: it shows the registers and goes to the Monitor.
;;
;; Most instructions are copied to <Stepper::RunArea> and run there with the program's registers, followed by
;; <Stepper::Trailer>: nops and a jump to <Stepper::FellThrough>, which saves the registers again and goes to the next
;; instruction. A branch is copied with a displacement of <TAKEN_DISPLACEMENT>, so that when it is taken it lands on the
;; trailer's jump to <Stepper::TakenBranch>, which applies the real one. Those that would leave the copy are simulated.
;; In: ProgramCounter/ProgramCounterHigh = the instruction, or X = 1 with it in <Address1>/<Address1High>, which
;;     Open Apple's wait forgets
;; Out: ProgramCounter/ProgramCounterHigh = the next instruction to run
;; Also: STEP (A2RM78, A2RM79)
.proc StepInstruction
    .assert * = $CA43, "StepInstruction must stay at $CA43."
    bit Button0
    bpl CheckStop
    ldx #Stepper::SLOW_COUNT

    ;; Open Apple: waits.
    Slow:
    jsr Delay
    dex
    bne Slow

    ;; Closed Apple stops.
    CheckStop:
    bit Button1
    bmi Stepper::Stop
    jsr SetPcFromA1::IfGiven
    clc
    jsr Stepper::Show

    ; The command line's return address, out of the program's way.
    pla
    sta Stepper::ReturnAddress
    pla
    sta Stepper::ReturnAddressHigh
    ldx #Stepper::TRAILER_SIZE

    ;; Copies <Stepper::Trailer> to <Stepper::RunArea> + 1 through + 8; the instruction goes over the start of it.
    ;; Also: XQINIT (A2RM78, A2RM79)
    FillTrailer:
    lda Stepper::Trailer - 1,x
    sta Stepper::RunArea,x
    dex
    bne FillTrailer

    ; The instructions that are simulated, by opcode; X = 0 here. All start with the carry set.
    lda (ProgramCounter,x)
    beq Stepper::Stop
    ldy OperandLength
    cmp #OPCODE_JSR
    beq Stepper::SimulateJsr
    cmp #OPCODE_RTS
    beq Stepper::SimulateRts
    cmp #OPCODE_JMP
    beq Stepper::SimulateJmp
    cmp #OPCODE_JMP_INDIRECT
    beq Stepper::SimulateJmp::Indirect
    cmp #OPCODE_JMP_INDEXED
    beq Stepper::SimulateIndexedJmp
    cmp #OPCODE_RTI
    beq Stepper::SimulateRti

    ; bra is taken as one of the other branches, the only opcodes this gives TAKEN_DISPLACEMENT for, and that is their
    ; displacement in the copy.
    cmp #OPCODE_BRA
    bne CheckBranch
    lda #BRANCH_OPCODE_BITS

    ;; Tells a branch.
    CheckBranch:
    and #BRANCH_OPCODE_MASK
    eor #BRANCH_OPCODE_BITS ^ TAKEN_DISPLACEMENT
    cmp #TAKEN_DISPLACEMENT
    beq StoreByte

    ;; Copies the instruction to <Stepper::RunArea>, from its last byte (Y = <OperandLength>) down to its opcode.
    ;; Also: XQ1 (A2RM78)
    CopyByte:
    lda (ProgramCounter),y

    ;; Stores a byte of the instruction; a branch comes here with its displacement in A.
    ;; Also: XQ2 (A2RM78, A2RM79)
    StoreByte:
    sta a:Stepper::RunArea,y
    dey
    bpl CopyByte

    ; Runs it with the program's registers. It returns through FellThrough or TakenBranch.
    jsr RestoreRegisters
    jmp a:Stepper::RunArea
.endproc

.scope Stepper continued

;; Stops: shows the registers, with the Monitor's entry as the address to return to.
.proc Stop
    lda #<(MonitorEntry - 1)
    ldx #>(MonitorEntry - 1)
    bra Finish::ReturnToXA
.endproc

;; Simulates rti: pulls the status, then the return address (<Stepper::SimulateRts>).
;;
;; The carry is cleared so the address is used as it is, where rts adds one.
;; Out: SavedStatus = the pulled status
;; Also: XRTI (A2RM78, A2RM79)
.proc SimulateRti
    clc
    pla
    sta SavedStatus
    ; Falls into SimulateRts.
.endproc

;; Simulates rts: pulls the return address into <ProgramCounter>/<ProgramCounterHigh> and adds one.
;; In: carry = set to add one to the pulled address, OperandLength = 0
;; Entry:
;;   SetPcHigh = sets <ProgramCounterHigh>, then moves the program counter past the instruction
;;   AddLength = adds <OperandLength> and the carry to the program counter
;; Also: XRTS (A2RM78, A2RM79)
.proc SimulateRts
    pla
    sta ProgramCounter
    pla

    ;; Sets <ProgramCounterHigh>, then moves the program counter past the instruction.
    ;; Also: PCINC2 (A2RM78, A2RM79)
    SetPcHigh:
    sta ProgramCounterHigh

    ;; Adds <OperandLength> and the carry to the program counter.
    ;; Also: PCINC3 (A2RM78, A2RM79)
    AddLength:
    lda OperandLength
    jsr NextInstruction::AddA
    sty ProgramCounterHigh
    clc
    bcc SimulateJmp::SetPcLow
.endproc

;; Simulates jsr: pushes the address of its last byte, as jsr does, then jumps to its target
;; (<Stepper::SimulateJmp>).
;; Also: XJSR (A2RM78, A2RM79)
.proc SimulateJsr
    clc
    jsr NextInstruction::AddLength
    phy
    pha

    ; The offset of the operand's high byte.
    ldy #2
    ; Falls into SimulateJmp.
.endproc

;; Simulates jmp: loads the program counter from the instruction's operand.
;;
;; jmp through an address starts at <Stepper::SimulateJmp::Indirect> with the carry set: the first pass loads that
;; address, and the second, from the start with Y = 1, the one it has.
;; In: Y = the offset of the operand's high byte
;; Entry:
;;   Indirect = loads the operand before Y into the program counter, and with the carry set loads again from there
;;   SetPcLow = sets <ProgramCounter>, then with the carry set loads again, or ends the step
;; Also: XJMP (A2RM78, A2RM79)
.proc SimulateJmp
    clc

    ;; Loads the operand before Y into the program counter, and with the carry set loads again from there.
    ;; Also: XJMPAT (A2RM78, A2RM79)
    Indirect:
    lda (ProgramCounter),y
    tax
    dey
    lda (ProgramCounter),y
    stx ProgramCounterHigh

    ;; Sets <ProgramCounter>, then with the carry set loads again, or ends the step.
    ;; Also: NEWPCL (A2RM78, A2RM79)
    SetPcLow:
    sta ProgramCounter
    bcs SimulateJmp
    ; Falls into Finish.
.endproc

;; Ends the step: pushes back the command line's return address, then shows the registers at
;; <Stepper::REGISTERS_COLUMN> and returns.
;; Entry:
;;   ReturnToXA = the same with the return address, less 1, in X and A
;; Also: RTNJMP (A2RM78)
.proc Finish
    ldx ReturnAddressHigh
    lda ReturnAddress

    ;; The same with the return address, less 1, in X and A.
    ReturnToXA:
    phx
    pha
    lda #REGISTERS_COLUMN
    sta CursorColumn
    sec
    jmp Show
.endproc

;; Simulates jmp through an address that X is added to.
;;
;; It adds X to the program counter, not to the operand, so it takes the operand from X bytes further on: the program
;; goes on at the wrong place, unless X is 0.
;; In: Y = 2, SavedX = the program's X
.proc SimulateIndexedJmp
    clc
    lda ProgramCounter
    adc SavedX
    sta ProgramCounter
    bcc Jump
    inc ProgramCounterHigh

    ;; Goes on as for jmp through an address.
    Jump:
    sec
    bra SimulateJmp::Indirect
.endproc

;; The end of a branch that was taken: moves the program counter to its target.
;;
;; The copied branch lands on the trailer's jump to here when it is taken. The target is the branch's address plus the
;; real displacement plus 2, the branch's length.
;; Also: BRANCH (A2RM78, A2RM79)
.proc TakenBranch
    clc
    ldy #1
    lda (ProgramCounter),y
    jsr NextInstruction::AddA
    sta ProgramCounter
    tya
    sec
    bcs SimulateRts::SetPcHigh
.endproc

;; The end of an instruction that did not branch: saves the registers and moves the program counter past it.
;; Also: NBRNCH (A2RM78, A2RM79)
.proc FellThrough
    jsr SaveAllRegisters
    sec
    bcs SimulateRts::AddLength
.endproc

;; What <StepInstruction> puts after the instruction it copies: two nops, then a jump to <Stepper::FellThrough> and one
;; to <Stepper::TakenBranch>. The instruction goes over as many of the nops as it has operand bytes.
;; Also: INITBL (A2RM78, A2RM79)
Trailer:
    nop
    nop
    jmp FellThrough
    jmp TakenBranch

;; The bytes of <Stepper::Trailer>.
TRAILER_SIZE = * - Trailer

;; Shows the instruction at the program counter, or the registers, on the screen, whatever the output hook is.
;; In: carry = set for the registers
.proc Show
    lda OutputHook
    pha
    lda OutputHookHigh
    pha
    lda #<ScreenOut
    sta OutputHook
    lda #>ScreenOut
    sta OutputHookHigh
    bcs Registers
    jsr Disassembler::PrintInstruction
    bra RestoreHook

    ;; Shows the registers.
    Registers:
    jsr ShowRegisters::NoReturn

    ;; Puts the output hook back.
    RestoreHook:
    pla
    sta OutputHookHigh
    pla
    sta OutputHook
    rts
.endproc

.endscope

    ; Unused.
    .res $CB30 - *
