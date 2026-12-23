; retrocore: style=strict
;; ROM 03's <Step> and <Trace>, $9D60-$A2D5: the S and T commands run a program an instruction at a time and show the
;; registers after each.
;;
;; Most instructions run in <StepCode>, from a copy there, with the program's registers, stack and screen memory. The
;; jumps, calls and returns are worked out instead, and so are BRK, CLI, PHK and PER, whose copy would do something
;; else. A branch's copy goes to a jump of its own when it is taken.
;;
;; The address of the instruction is in <ProgramCounter>, with its bank after it in <StepBank>. Two bytes are on the
;; stack all the time: the flags, with the carry set for <Trace> and the overflow for <Trace> up to a return, and the
;; wait between instructions.
;;
;; While it runs, these keys work, in capitals or not:
;;
;; - Space does the next instruction, or stops <Trace>. Return starts <Trace>.
;; - The left arrow makes <Trace> slow, and the right one faster than at first.
;; - The down arrow passes the instruction without doing it.
;; - R traces up to the next rts, rtl or rti.
;; - X does the call that comes next in one go.
;; - O turns the registers off or on.
;; - J runs the rest of the program at once, as the R command does.
;; - T, L, M, H and S show the text screen, lo-res graphics, those with four lines of text, hi-res graphics and the
;;   Super Hi-Res screen. They write <Annunciator3Off>, which makes graphics double width where a program allows it. D
;;   turns that, the text and the Super Hi-Res screen off.
;; - Escape ends it.

;; The bank of the instruction, after its address in <ProgramCounter>.
StepBank = Address1

;; An address for <PullByte> and <PushByte>, or of the instruction after a call that runs in one go: three bytes, with
;; the bank in <StepAddressBank>.
StepAddress = Address1High

;; The bank of <StepAddress>.
StepAddressBank = Address2High

;; The wait of <Trace> between instructions at first, for <Delay>.
STEP_WAIT = $7F

;; The wait after the left arrow.
STEP_WAIT_SLOW = $FF

;; The wait after the right arrow.
STEP_WAIT_FAST = $3F

;; The bit of <StepFlags> for the X key: the next call runs in one go.
STEP_WHOLE_CALL = %10000000

;; The bit of <StepFlags> for the O key: no registers.
STEP_NO_REGISTERS = %01000000

;; The opcode of brk.
BRK_OPCODE = $00

;; The opcode of rts.
RTS_OPCODE = $60

;; The opcode of rti.
RTI_OPCODE = $40

;; The opcode of cli.
CLI_OPCODE = $58

;; The opcode of phk.
PHK_OPCODE = $4B

;; The opcode of nop.
NOP_OPCODE = $EA

;; The opcode of bra.
BRA_OPCODE = $80

;; The opcode of jsr to a 16-bit address in a table, by X.
JSR_INDEXED_OPCODE = $FC

;; The opcode of jmp to the address at an address in bank 0.
JMP_INDIRECT_OPCODE = $6C

;; The opcode of jmp to the address in a table, by X.
JMP_INDEXED_OPCODE = $7C

;; The opcode of jml to the address at an address in bank 0.
JML_INDIRECT_OPCODE = $DC

;; The lowest bank of the ROM.
FIRST_ROM_BANK = $F8

;; The high byte of ProDOS 8's entry, $BF00, where a call is followed by three bytes.
PRODOS_8_PAGE = $BF

;; Runs the Monitor's T command (function $86): goes through <TraceVector>, and unless a routine there takes it, prints
;; "Trace" and runs the program an instruction after the other.
.proc Trace
    jsl TraceVector
    lda #MESSAGE_TRACE
    bcs Start
    rts

    ;; Starts <Trace>.
    Start:
    jsr PrintMessage
    sec
    bra StepProgram
.endproc

;; Runs the Monitor's S command (function $87): goes through <StepVector>, and unless a routine there takes it, prints
;; "Step" and does one instruction for each key. Falls into <StepProgram>.
.proc Step
    jsl StepVector
    lda #MESSAGE_STEP
    bcs Start
    rts

    ;; Starts <Step>.
    Start:
    jsr PrintMessage
    clc
.endproc

;; Runs the program from the address before the command, or from PC, an instruction at a time.
;;
;; A stack pointer in the $80 bytes at the top of page one goes down to $017F, away from the firmware's own stack
;; there. One below $0110 rings the bell instead.
;; In: carry = set for <Trace>
;; Entry:
;;   NextInstruction = shows the next instruction and takes the keys
.proc StepProgram
    phb
    lda StateRegister
    pha
    jsr PrepareRun
    .a16
    .i16
    ldx ShadowRegister
    phx
    tsc
    sta a:FirmwareStack
    php
    lda a:SavedStack
    cmp #$0200
    bcs Start
    cmp #$0180
    bcc CheckLowest
    lda #$017F
    sta a:SavedStack
    bra Start

    ;; There must be room below it.
    CheckLowest:
    cmp #$0110
    bcs Start
    phx
    jmp EndInstruction::StackFull

    ;; Starts, with nothing asked for yet.
    Start:
    plp
    cli
    sep #%00110000
    .a8
    .i8
    stz a:StepFlags
    lda #STEP_WAIT
    pha
    clv
    php

    pea 0
    plb
    plb

    ;; Shows the next instruction and takes the keys. <EndInstruction> comes back here.
    ;; In: DBR = $00
    NextInstruction:
    jsr PrintInstruction
    lda TypedBank
    sta StepBank

    ;; Looks at the keyboard.
    CheckKey:
    jsr TakeKeyboardKey
    bpl NoKey
    jmp TakeStepKey

    ;; Without a key, <Step> waits, and <Trace> goes on.
    NoKey:
    plp
    php
    bcc CheckWholeCall
    bvc CheckWholeCall

    ; Up to a return, it becomes <Step> again when the instruction is one.
    ldy #0
    jsr ReadAtPc
    cmp #RTS_OPCODE
    beq StopAtReturn
    cmp #RTI_OPCODE
    beq StopAtReturn
    cmp #RTL_OPCODE
    bne CheckWholeCall

    ;; Stops before the return.
    StopAtReturn:
    plp
    pla
    lda #STEP_WAIT
    pha
    clv
    clc
    php
    bra CheckKey

    ;; Does a call in one go after the X key.
    CheckWholeCall:
    lda StepFlags
    .assert STEP_WHOLE_CALL = %10000000, "The sign is the bit for a whole call."
    bpl CheckTrace
    ldy #0
    jsr ReadAtPc
    cmp #JSR_OPCODE
    beq WholeCall
    cmp #JSL_OPCODE
    bne CheckTrace

    ;; Does it.
    WholeCall:
    jmp RunWholeCall

    ;; <Trace> waits, then does the instruction.
    CheckTrace:
    plp
    php
    bcc CheckKey
    lda 2,s
    jsr Delay
    jmp DoInstruction
.endproc

; What the keys do.

;; Turns the registers off or on.
.proc StepRegistersKey
    lda StepFlags
    eor #STEP_NO_REGISTERS
    sta StepFlags
    bra StepProgram::CheckKey
.endproc

;; Runs the rest of the program at once.
.proc StepRunKey
    plp
    pla
    ldx #0
    jmp Resume
.endproc

;; Goes on up to a return. <Trace> must be on for it: with <Step>, it only stays for when Return starts <Trace>.
.proc StepReturnKey
    plp
    sep #%01000000
    php
    bra StepBadKey::Next
.endproc

;; Has the next call done in one go.
.proc StepWholeCallKey
    lda StepFlags
    ora #STEP_WHOLE_CALL
    sta StepFlags
    bra StepBadKey::Next
.endproc

;; Shows the text screen.
.proc StepTextKey
    lda #SCREEN_STATE_TEXT
    bra StepScreenKey
.endproc

;; Shows graphics at their normal width: turns the Super Hi-Res screen and the text off, and the annunciator on.
.proc StepNormalWidthKey
    lda #VIDEO_SUPER_HI_RES
    trb VideoMode
    lda TextOff
    lda Annunciator3On
    bra StepBadKey::Next
.endproc

;; Shows graphics with four lines of text.
.proc StepMixedKey
    lda #SCREEN_STATE_MIXED
    bra StepScreenKey
.endproc

;; Shows hi-res graphics.
.proc StepHiResKey
    lda #SCREEN_STATE_HI_RES
    bra StepScreenKey
.endproc

;; Shows lo-res graphics.
.proc StepLowResKey
    lda #0
    bra StepScreenKey
.endproc

;; Shows the Super Hi-Res screen. Falls into <StepScreenKey>.
.proc StepSuperHiResKey
    lda #SCREEN_STATE_SUPER_HI_RES
.endproc

;; Keeps the screen for the program and shows it.
;; In: A = the screen, as <ProgramScreen> has it
.proc StepScreenKey
    sta ProgramScreen
    lda #VIDEO_SUPER_HI_RES
    trb VideoMode
    sta Annunciator3Off
    jsr ShowProgramScreen
    bra StepBadKey::Next
.endproc

;; Finds the key among the letters, or rings the bell.
;; In: A = the key, with bit 7 set
.proc StepLetterKey
    and #UPPERCASE_MASK
    cmp #'O'
    beq StepRegistersKey
    cmp #'J'
    beq StepRunKey
    cmp #'R'
    beq StepReturnKey
    cmp #'X'
    beq StepWholeCallKey
    cmp #'T'
    beq StepTextKey
    cmp #'D'
    beq StepNormalWidthKey
    cmp #'M'
    beq StepMixedKey
    cmp #'H'
    beq StepHiResKey
    cmp #'L'
    beq StepLowResKey
    cmp #'S'
    beq StepSuperHiResKey
.endproc

;; Rings the bell for another key.
;; Entry:
;;   Next = looks at the keyboard again
.proc StepBadKey
    jsr RingBell

    ;; Looks at the keyboard again.
    Next:
    jmp StepProgram::CheckKey
.endproc

;; Does what a key asks for.
;; In: A = the key, with bit 7 set
;; Entry:
;;   Quit = ends it, for a stack without room
.proc TakeStepKey
    cmp #'A'
    bcs StepLetterKey
    cmp #KEY_ESCAPE
    beq Quit
    cmp #' '
    beq OneInstruction
    cmp #KEY_RETURN
    beq StartTrace
    cmp #KEY_LEFT_ARROW
    beq Slower
    cmp #KEY_RIGHT_ARROW
    beq Faster
    cmp #KEY_DOWN_ARROW
    beq Skip
    jmp StepBadKey

    ;; Ends it.
    Quit:
    cli
    jmp ProgramReturn

    ;; Does one instruction. <Trace> becomes <Step>.
    OneInstruction:
    plp
    bcc Do
    clc
    bra Do

    ;; Starts <Trace>. With <Trace> on, it does the instruction without the wait.
    StartTrace:
    plp
    bcs Do
    sec
    pla
    lda #STEP_WAIT
    pha

    ;; Does the instruction.
    Do:
    php
    jmp DoInstruction

    ;; Makes the wait long.
    Slower:
    plp
    pla
    lda #STEP_WAIT_SLOW
    bra SetWait

    ;; Makes the wait short.
    Faster:
    plp
    pla
    lda #STEP_WAIT_FAST

    ;; Sets the wait.
    SetWait:
    pha
    php
    jmp StepProgram::CheckKey

    ;; Goes past the instruction.
    Skip:
    rep #%00100000
    .a16
    phk
    pea StepProgram::NextInstruction - 1
    tsc
    sta StepStack
    jmp EndInstruction::Next
    .a8
.endproc

;; Does a call in one go: what it calls runs at full speed and comes back here.
;;
;; A jsr or a GS/OS call in RAM runs where it is, with an rtl in place of the instruction after it. Behind a ProDOS 8 or
;; GS/OS call that is after the call's inline values. Any other jsl does not run itself: what it calls gets a return
;; address of this routine. For a jsr in the ROM, an rtl that the bank already has takes the place of the
;; instruction after it; the call goes the way of any other when there is none.
;;
;; The flags of <StepProgram> are on the stack.
;; Entry:
;;   FromInstruction = goes on for <DoInstruction>: on the stack, a carry that is set to go into the call instead
.proc RunWholeCall
    lda StepFlags
    and #<~STEP_WHOLE_CALL
    sta StepFlags
    rep #%00110000
    .a16
    .i16
    phk
    pea StepProgram::NextInstruction - 1
    tsc
    sta StepStack
    clc
    sep #%00110000
    .a8
    .i8
    php

    ;; Goes on for <DoInstruction>. ProDOS 8's entry is always done in one go.
    FromInstruction:
    ldy OperandLength
    cpy #3
    bne CheckProDos
    jmp LongCall

    ;; Looks for a jsr to ProDOS 8, which takes a call's number and an address after it.
    CheckProDos:
    jsr ReadAtPc
    cmp #PRODOS_8_PAGE
    bne CheckInto
    dey
    jsr ReadAtPc
    ora TypedBank
    bne CheckInto
    lda #5
    sta OperandLength
    pla
    bra InPlace

    ;; Goes into the call when the carry is set.
    CheckInto:
    plp
    bcs GoInto

    ;; Runs the call with an rtl after it.
    InPlace:
    lda ProgramCounter
    sta StepAddress
    lda ProgramCounterHigh
    sta StepAddress + 1
    lda SavedProgramBank
    sta StepAddressBank
    jsr KeepEmulationStack
    rep #%00110000
    .a16
    .i16
    lda SavedStack
    tcs
    sep #%00100000
    .a8
    lda StepAddressBank
    cmp #FIRST_ROM_BANK
    bcc PatchNext

    ; In the ROM: looks for an rtl from the end of the bank down.
    stz StepAddress
    stz StepAddress + 1
    ldy #$FFFF

    ;; Looks at the next byte down. The bank's first byte is not looked at.
    FindReturn:
    lda [StepAddress],y
    cmp #RTL_OPCODE
    beq HaveReturn
    dey
    bne FindReturn
    lda [ProgramCounter],y
    cmp #JSL_OPCODE
    beq IntoLong

    ;; Goes into the call.
    GoInto:
    jmp DoInstruction::PushReturn

    ;; The call returns to the rtl, and that to <Returned>.
    HaveReturn:
    phk
    pea Returned - 1
    dey
    phy
    sep #%00110000
    .i8
    ldy #0
    lda [ProgramCounter],y
    cmp #JSL_OPCODE
    bne PushBank
    jmp PushLongTarget

    ;; Calls the address after the jsr, in its bank.
    PushBank:
    lda StepAddressBank
    pha
    ldy #2
    jmp PushTarget

    ;; In RAM: keeps the byte after the call, and puts an rtl there.
    PatchNext:
    sep #%00110000
    ldy OperandLength
    jsr AdvancePc
    ldy #0
    jsr ReadAtPc
    pha
    lda #RTL_OPCODE
    sta [ProgramCounter],y

    ; The rtl returns to <PutBack>, and an rti does the call where it is.
    phk
    pea PutBack - 1
    lda SavedEmulation
    bne PushAddress
    lda StepAddressBank
    pha

    ;; Pushes the call's address.
    PushAddress:
    lda StepAddress + 1
    pha
    lda StepAddress
    pha

    ;; Pushes the flags, puts the registers back and goes to the address on the stack.
    Leave:
    lda SavedProcessor
    pha
    lda SavedEmulation
    bne LeaveInEmulation
    jsr LoadProgramState
    rti

    ;; An rti in emulation mode, in bank 0.
    LeaveInEmulation:
    jsr LoadProgramState
    jml InterruptReturn

    ;; A jsl: one to <OperatingSystemVector> has a call's number and a long address after it, and runs where it is.
    LongCall:
    jsr ReadAtPc
    cmp #.bankbyte(OperatingSystemVector)
    bne CheckIntoLong
    dey
    jsr ReadAtPc
    cmp #>OperatingSystemVector
    bne CheckIntoLong
    dey
    jsr ReadAtPc
    cmp #<OperatingSystemVector
    bne CheckIntoLong
    lda #9
    sta OperandLength
    pla
    jmp InPlace

    ;; Goes into another jsl when the carry is set.
    CheckIntoLong:
    plp
    bcc LongFromHere

    ;; Pushes the program's bank and goes into the call.
    IntoLong:
    sep #%00110000
    lda SavedProgramBank
    jsr PushByte
    jmp DoInstruction::PushReturn

    ;; Any other jsl returns to <Returned> itself.
    LongFromHere:
    jsr KeepEmulationStack
    rep #%00110000
    .a16
    .i16
    lda SavedStack
    tcs
    phk
    pea Returned - 1

    ;; Pushes the address after the jsl, with its bank in native mode.
    PushLongTarget:
    sep #%00110000
    .a8
    .i8
    ldy #3
    lda SavedEmulation
    bne NextTargetByte
    jsr ReadAtPc
    pha

    ;; Goes to the address's high byte.
    NextTargetByte:
    dey

    ;; Pushes the address whose high byte is Y bytes after the instruction's first.
    PushTarget:
    jsr ReadAtPc
    pha
    dey
    jsr ReadAtPc
    xba
    pla
    xba
    rep #%00110000
    .a16
    .i16
    pha
    sep #%00110000
    .a8
    .i8
    jmp Leave

    ;; The call is back: puts back the byte that the rtl replaced.
    PutBack:
    jsr KeepProgramState
    sep #%00110000
    pla
    ldy #0
    sta [ProgramCounter],y
    jmp EndInstruction::AtAddress

    ;; The call is back, with nothing to put back.
    Returned:
    jsr KeepProgramState
    sep #%00110000
    jmp EndInstruction::KeepStack
.endproc

;; Does the instruction at PC, on its copy or by hand.
;; Entry:
;;   Jump = does a jump: X = its opcode
;;   PushReturn = pushes the return address of a call, and does its jump. A jsl's bank is on the program's stack
.proc DoInstruction
    rep #%00110000
    .a16
    .i16
    phk
    pea StepProgram::NextInstruction - 1
    tsc
    sta StepStack
    sep #%00110000
    .a8
    .i8
    sei
    ldy #0
    jsr ReadAtPc
    pha

    ; What comes after the copy: nops, and the jumps for the end and for a branch that is taken.
    ldx #StepTail::Size - 1

    ;; The next byte.
    CopyTail:
    lda FIRMWARE_BANK + StepTail,x
    sta StepCode,x
    dex
    bpl CopyTail
    lda TypedBank
    sta StepBank
    sta SavedProgramBank
    plx
    .assert BRK_OPCODE = 0, "A brk is opcode 0."
    bne CheckReturns

    ; A brk rings the bell and shows the registers.
    jsr RingBell
    lda StepFlags
    and #<~STEP_NO_REGISTERS
    sta StepFlags
    jmp EndInstruction::AtAddress

    ;; The returns take the address from the program's stack.
    CheckReturns:
    cpx #RTS_OPCODE
    beq PullAddress
    cpx #RTL_OPCODE
    beq PullAddress
    cpx #RTI_OPCODE
    bne CopyInstruction
    jsr PullByte
    sta SavedProcessor

    ;; The address: an rti's is the next instruction's, and the others' the one before.
    PullAddress:
    jsr PullByte
    sta ProgramCounter
    jsr PullByte
    sta ProgramCounterHigh
    cpx #RTI_OPCODE
    bne IncrementAddress
    lda SavedEmulation
    beq PullBank
    bra EndReturn

    ;; Adds 1.
    IncrementAddress:
    rep #%00110000
    .a16
    inc ProgramCounter
    sep #%00110000
    .a8
    cpx #RTL_OPCODE
    bne EndReturn

    ;; An rtl, and an rti in native mode, pull the bank too.
    PullBank:
    jsr PullByte
    sta SavedProgramBank
    sta TypedBank
    sta StepBank

    ;; The end of a return.
    EndReturn:
    jmp EndInstruction::AtAddress

    ;; Copies the instruction to <StepCode>.
    CopyInstruction:
    phx
    ldy OperandLength

    ;; The next byte, from the last.
    CopyByte:
    jsr ReadAtPc
    tyx
    sta StepCode,x
    dey
    bpl CopyByte
    plx

    ; A cli would let interrupts in with the firmware's memory in use: it does nothing.
    cpx #CLI_OPCODE
    bne CheckJumps
    jmp EndInstruction::Next

    ;; The jumps. The opcodes below jmp's are none of them.
    CheckJumps:
    cpx #JMP_OPCODE
    bcs CheckJump
    jmp CheckCalls

    ;; Compares it with each.
    CheckJump:
    beq Jump
    cpx #JML_INDIRECT_OPCODE
    beq Jump
    bcc CheckLowJumps

    ;; No jump.
    NoJump:
    jmp CheckCalls

    ;; The ones below that.
    CheckLowJumps:
    cpx #JML_OPCODE
    beq Jump
    cpx #JMP_INDIRECT_OPCODE
    beq Jump
    cpx #JMP_INDEXED_OPCODE
    bne NoJump

    ; With 8-bit X, its high byte is 0.
    lda SavedEmulation
    bne ShortIndex
    lda SavedProcessor
    and #PROCESSOR_SHORT_INDEX
    beq Jump

    ;; Clears it while the jump is worked out.
    ShortIndex:
    lda SavedIndexXHigh
    pha
    lda #0
    sta SavedIndexXHigh
    bra HaveIndex

    ;; Does a jump. X is the opcode.
    Jump:
    lda SavedIndexXHigh
    pha

    ;; Takes the address after the opcode.
    HaveIndex:
    lda StepCode + 1
    sta ProgramCounter
    lda StepCode + 2
    sta ProgramCounterHigh
    cpx #JML_OPCODE
    bne CheckDirect
    lda StepCode + 3
    sta TypedBank
    sta SavedProgramBank

    ;; That is all for the two direct jumps.
    CheckDirect:
    cpx #JMP_OPCODE
    beq EndJump
    cpx #JML_OPCODE
    beq EndJump
    cpx #JMP_INDEXED_OPCODE
    bne ReadBank
    rep #%00110000
    .a16
    lda StepCode + 1
    clc
    adc SavedIndexX
    sta ProgramCounter

    ;; The long one's bank, from bank 0.
    ReadBank:
    sep #%00110000
    .a8
    cpx #JML_INDIRECT_OPCODE
    bne CheckTable
    ldy #2
    lda (ProgramCounter),y
    sta TypedBank
    sta SavedProgramBank

    ;; A table is in the program's bank, and the others' address in bank 0.
    CheckTable:
    cpx #JSR_INDEXED_OPCODE
    beq ReadTable
    cpx #JMP_INDEXED_OPCODE
    bne ReadPointer

    ;; Reads the address from the table.
    ReadTable:
    phb
    lda SavedProgramBank
    pha
    plb
    rep #%00110000
    .a16
    .i16
    ldy #0
    lda (ProgramCounter),y
    sta ProgramCounter
    plb
    bra HaveAddress

    ;; Reads the address from bank 0.
    ReadPointer:
    rep #%00110000
    ldy #0
    lda (ProgramCounter),y
    sta ProgramCounter

    ;; Goes on with 8-bit registers.
    HaveAddress:
    sep #%00110000
    .a8
    .i8

    ;; Puts X back.
    EndJump:
    pla
    sta SavedIndexXHigh
    jmp EndInstruction::AtAddress

    ;; The calls.
    CheckCalls:
    sec
    php
    cpx #JSR_OPCODE
    beq Call
    cpx #JSL_OPCODE
    bne CheckTableCall

    ;; Goes into it, or does one of an operating system in one go.
    Call:
    jmp RunWholeCall::FromInstruction

    ;; A jsr through a table.
    CheckTableCall:
    plp
    cpx #JSR_INDEXED_OPCODE
    bne CheckLongBranch

    ;; Pushes the address of the call's last byte, then does the jump.
    PushReturn:
    phx
    dec OperandLength
    jsr GetNextAddress
    sta ProgramCounter
    sty ProgramCounterHigh
    pha
    tya
    jsr PushByte
    pla
    jsr PushByte
    ldx #JMP_OPCODE
    pla
    cmp #JSR_OPCODE
    beq DoJump
    ldx #JML_OPCODE
    cmp #JSL_OPCODE
    beq DoJump
    ldx #JMP_INDEXED_OPCODE

    ;; X is the jump for the call.
    DoJump:
    jmp Jump

    ;; A branch in the copy goes to the second jump of <StepTail>. A brl has two bytes for it.
    CheckLongBranch:
    cpx #BRL_OPCODE
    bne CheckBranch
    lda #0
    sta StepCode + 2
    lda #StepTail::Taken - StepTail::LongBranchEnd
    bra SetBranch

    ;; The others have one. The branches but bra have the same low five bits.
    CheckBranch:
    cpx #BRA_OPCODE
    beq IsBranch
    txa
    and #BRANCH_OPCODE_MASK
    cmp #BRANCH_OPCODE
    bne CheckProgramAddress

    ;; It is one.
    IsBranch:
    lda #StepTail::Taken - StepTail::BranchEnd

    ;; Sets where it goes.
    SetBranch:
    sta StepCode + 1

    ;; What per and phk push depends on where they are.
    CheckProgramAddress:
    cpx #PER_OPCODE
    beq PushRelative
    cpx #PHK_OPCODE
    bne RunCopy
    lda SavedProgramBank
    jsr PushByte
    bra EndInstruction::Next

    ;; Pushes what a per does at PC.
    PushRelative:
    jsr KeepEmulationStack
    rep #%00110000
    .a16
    .i16
    lda SavedStack
    tcs
    lda ProgramCounter
    inc a
    inc a
    sec
    adc StepCode + 1
    pha
    bra EndInstruction::KeepStack

    ; Nothing comes here.
    pha
    .a8
    .i8

    ;; Runs the copy with the program's registers and stack.
    RunCopy:
    jsr KeepEmulationStack
    rep #%00110000
    .a16
    .i16
    lda SavedStack
    tcs
    sep #%00110000
    .a8
    .i8
    jsr LoadProgramState
    jml StepCode
.endproc

;; Ends an instruction: takes back the firmware's stack, shows the registers and goes to the next one.
;;
;; <StepStack> is the firmware's stack pointer, with <StepProgram::NextInstruction> to return to.
;; Entry:
;;   CopyDone = where a copy in <StepCode> goes at its end, with the program's registers
;;   KeepStack = keeps the program's stack pointer, for an instruction that used the program's stack
;;   AtAddress = ends one that set PC itself
;;   StackFull = rings the bell and ends the command: the program's stack pointer is too low
.proc EndInstruction
    ;; The copy comes here.
    CopyDone:
    jsr KeepProgramState

    ;; Keeps the program's stack pointer.
    KeepStack:
    rep #%00110000
    .a16
    tsc
    sta SavedStack

    ;; Goes to the next instruction.
    Next:
    sep #%00110000
    .a8
    jsr AdvancePc

    ;; Takes back the firmware's stack. The program's must still have room.
    AtAddress:
    lda KeptEmulationStack
    sta EmulationStack
    rep #%00110000
    .a16
    .i16
    lda StepStack
    tcs
    lda SavedStack
    cmp #$0200
    bcs Show
    cmp #$010F
    bcs Show

    ;; Rings the bell and ends the command.
    StackFull:
    sep #%00110000
    .a8
    .i8
    jsr RingBell
    jmp TakeStepKey::Quit

    ;; Shows the registers, unless they are off.
    Show:
    sep #%00110000
    lda StepFlags
    and #STEP_NO_REGISTERS
    bne Done
    jsr ShowRegisters

    ;; Goes to the next instruction.
    Done:
    cli
    rtl
.endproc

;; What comes after the copy of an instruction: nops for the bytes that it does not have, then the end's jump at the
;; fifth byte.
.proc StepTail
    .byte NOP_OPCODE

    .byte NOP_OPCODE

    ;; Where a branch of two bytes counts from.
    BranchEnd:
    .byte NOP_OPCODE

    ;; Where a brl counts from.
    LongBranchEnd:
    .byte NOP_OPCODE
    jml FIRMWARE_BANK + EndInstruction::CopyDone

    ;; Where a branch that is taken goes.
    Taken:
    jml FIRMWARE_BANK + StepBranchTaken

    ;; How many bytes <DoInstruction> copies.
    Size = * - StepTail

    ; It is not copied, and nothing goes to it.
    jml FIRMWARE_BANK + RunWholeCall::Returned
.endproc

;; Goes where a branch goes: adds what is after its opcode to PC.
.proc StepBranchTaken
    pea 0
    plb
    plb
    pea 0
    pld
    clc
    xce
    sep #%00110000
    ldy OperandLength
    jsr ReadAtPc
    dey
    beq Short
    pha

    ; A brl: PC, its three bytes and the number.
    jsr ReadAtPc
    sec
    adc ProgramCounter
    tax
    pla
    adc ProgramCounterHigh
    tay
    txa
    clc
    adc #2
    tax
    bcc SetAddress
    bra NextPage

    ;; Another: PC, its two bytes and the signed byte.
    Short:
    sec
    jsr AddToPc
    tax
    inx
    bne SetAddress

    ;; Adds the carry.
    NextPage:
    iny

    ;; Sets PC.
    SetAddress:
    stx ProgramCounter
    sty ProgramCounterHigh
    jmp EndInstruction::AtAddress
.endproc

;; Takes a byte from the program's stack.
;;
;; Its pointer goes up by 1 in its low byte alone. When that comes to 0, the high byte stays as it is in native mode,
;; and in emulation mode the low one goes up once more.
;; Out: A = the byte
;; Keeps: X, Y
.proc PullByte
    phb
    jsr SetFirmwareDataBank
    inc a:SavedStack
    bne Read
    lda a:SavedEmulation
    beq Read
    inc a:SavedStack

    ;; Reads it.
    Read:
    lda a:SavedStack
    sta StepAddress
    lda a:SavedStack + 1
    sta StepAddress + 1
    stz StepAddressBank
    lda [StepAddress]
    plb
    rts
.endproc

;; Puts a byte on the program's stack. In emulation mode the pointer stays in page one.
;; In: A = the byte
;; Keeps: X, Y
.proc PushByte
    phb
    pha
    jsr SetFirmwareDataBank
    lda a:SavedStack
    sta StepAddress
    lda a:SavedStack + 1
    sta StepAddress + 1
    pla
    stz StepAddressBank
    sta [StepAddress]
    dec a:SavedStack
    lda a:SavedStack
    cmp #$FF
    bne Done
    lda a:SavedEmulation
    bne Done
    dec a:SavedStack + 1

    ;; Returns.
    Done:
    plb
    rts
.endproc
