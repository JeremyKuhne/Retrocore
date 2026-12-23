; retrocore: style=strict
;; ROM 03's data mover, $B541-$B760: GS/OS's MOVE_INFO, for <MoveInfoVector> and <MoveMemory>.

;; What <MoveInfo> has on the stack, by its offset from D. Its caller pushes the command and all that is after it here,
;; and it takes them off.
.scope MoveFrame

;; An instruction and its operand's two banks, and an rtl after it: mvn, or mvp for a command down.
Instruction = $03

;; The banks: the destination's, then the source's.
Banks = $04

;; How many bytes less one the next mvn or mvp moves, a word. After the move it has the low word of what is left.
PartCount = $07

;; The return address, three bytes.
ReturnAddress = $09

;; The command, a word.
Command = $0C

;; How many bytes to move, a long. <MoveInfo> changes it: less one for mvn and mvp, and below 0 for the others.
Count = $0E

;; The high word of <Count>.
CountHigh = $10

;; The destination, a long.
Destination = $12

;; The destination's bank, a word.
DestinationBank = $14

;; The source, a long.
Source = $16

;; The source's bank, a word.
SourceBank = $18

;; The bytes that the caller pushed, and the return address goes over the last of.
SIZE = $1A - Command

.endscope

; The command of <MoveInfo>.

;; The bit that each command has set.
MOVE_COMMAND = $0800

;; The bits that a command has clear.
MOVE_COMMAND_CLEAR = $F7F0

;; Moves up: the source and the destination both go up by 1 for each byte.
MOVE_UP = MOVE_COMMAND | %0101

;; Moves down: both go down by 1.
MOVE_DOWN = MOVE_COMMAND | %1010

;; The routines for the commands, by their low four bits: the source goes up with bit 0 and down with bit 1, and the
;; destination up with bit 2 and down with bit 3. <MoveInfo> knows <MOVE_UP> and <MOVE_DOWN> before it comes here.
MoveRoutines:
    .word MoveFixed, MoveSourceUp, MoveSourceDown, MoveInfo::Bad
    .word MoveDestinationUp, MoveInfo::Bad, MoveSourceDownDestinationUp, MoveInfo::Bad
    .word MoveDestinationDown, MoveSourceUpDestinationDown, MoveInfo::Bad, MoveInfo::Bad
    .word MoveInfo::Bad, MoveInfo::Bad, MoveInfo::Bad, MoveInfo::Bad

;; Moves bytes in any banks, up or down, to one address or from one: GS/OS's MOVE_INFO. A move goes on in the next bank.
;;
;; Its instruction, mvn or mvp and an rtl, is on the stack, in bank $00. A command that is not up or down on both sides
;; takes the bytes one by one.
;;
;; The caller, with 16-bit registers, pushes the source, the destination and the count, a long each, and the command, a
;; word. The call takes them off.
;; Out: A = 0, or $FFFF for a command or an address that is not good, carry = set for that
;; Entry:
;;   Done = the end of a move
;;   Bad = the end for a wrong command
.proc MoveInfo
    .a16
    .i16
    pha
    pea RTL_OPCODE << 8
    pea MVN_OPCODE
    phd
    tsc
    tcd
    phb

    ; The banks and the count are of three bytes.
    lda MoveFrame::SourceBank
    ora MoveFrame::DestinationBank
    ora MoveFrame::CountHigh
    and #$FF00
    bne Bad
    lda MoveFrame::Count
    ora MoveFrame::CountHigh
    beq Done
    lda MoveFrame::Command
    cmp #MOVE_UP
    beq MoveUp
    cmp #MOVE_DOWN
    bne CheckCommand
    jmp MoveDown

    ;; One of the others.
    CheckCommand:
    bit #MOVE_COMMAND_CLEAR
    bne Bad
    bit #MOVE_COMMAND
    beq Bad
    and #%0000000000001111
    asl a
    tax

    ; Those count up to 0: Y has the low word, and memory both.
    lda MoveFrame::Count
    eor #$FFFF
    tay
    lda MoveFrame::CountHigh
    eor #$FFFF
    iny
    bne StoreCount
    inc a

    ;; Stores it.
    StoreCount:
    sty MoveFrame::Count
    sta MoveFrame::CountHigh
    jmp (MoveRoutines,x)

    ;; The end.
    Done:
    clc
    bcc Return

    ;; The end, with an error.
    Bad:
    sec

    ;; Moves the return address up over what the caller pushed.
    Return:
    rep #%00110000
    plb
    lda MoveFrame::ReturnAddress
    sta MoveFrame::ReturnAddress + MoveFrame::SIZE
    lda MoveFrame::ReturnAddress + 1
    sta MoveFrame::ReturnAddress + MoveFrame::SIZE + 1
    pld
    tsc
    php
    clc
    adc #MoveFrame::ReturnAddress - 3 + MoveFrame::SIZE
    plp
    tcs
    lda #0
    bcc Leave
    lda #$FFFF

    ;; Returns far.
    Leave:
    rtl
.endproc

;; Moves up with mvn: as many bytes at a time as there are up to the end of either bank.
.proc MoveUp
    jsr StartBlockMove
    bra SetPart

    ;; Goes on: a bank that X or Y has come to the end of goes up by 1.
    NextPart:
    sta MoveFrame::CountHigh
    lda MoveFrame::Banks
    cpx #1
    bcs CheckDestination
    adc #$0100

    ;; The destination's.
    CheckDestination:
    cpy #0
    bne StoreBanks
    inc a

    ;; Stores them.
    StoreBanks:
    sta MoveFrame::Banks

    ;; The part is the lowest of what is left, and of what is after X and after Y in their banks.
    SetPart:
    txa
    eor #$FFFF
    cmp MoveFrame::PartCount
    bcs CheckY
    sta MoveFrame::PartCount

    ;; After Y.
    CheckY:
    tya
    eor #$FFFF
    cmp MoveFrame::PartCount
    bcs Move
    sta MoveFrame::PartCount

    ;; Moves it.
    Move:
    jsr RunBlockMove
    bpl NextPart
    jmp MoveInfo::Done
.endproc

;; Moves bytes from one address to another, both the same all the time.
.proc MoveFixed
    ldx MoveFrame::CountHigh
    sep #%00100000
    .a8

    ;; Moves a byte.
    NextByte:
    lda [MoveFrame::Source]
    sta [MoveFrame::Destination]
    iny
    bne NextByte
    inx
    bne NextByte
    jmp MoveInfo::Done
.endproc

;; Moves bytes from the source up to one address.
.proc MoveSourceUp
    .a16
    tyx
    ldy #0
    sep #%00100000
    .a8

    ;; Moves a byte.
    NextByte:
    lda [MoveFrame::Source],y
    sta [MoveFrame::Destination]
    iny
    bne CountByte
    inc MoveFrame::SourceBank

    ;; Counts it.
    CountByte:
    inx
    bne NextByte
    inc MoveFrame::CountHigh
    bne NextByte
    inc MoveFrame::CountHigh + 1
    bne NextByte
    jmp MoveInfo::Done
.endproc

;; Moves bytes from the source down to one address.
.proc MoveSourceDown
    .a16
    tyx
    ldy MoveFrame::Source
    stz MoveFrame::Source
    sep #%00100000
    .a8

    ;; Moves a byte.
    NextByte:
    lda [MoveFrame::Source],y
    sta [MoveFrame::Destination]
    dey
    cpy #$FFFF
    bne CountByte
    dec MoveFrame::SourceBank

    ;; Counts it.
    CountByte:
    inx
    bne NextByte
    inc MoveFrame::CountHigh
    bne NextByte
    inc MoveFrame::CountHigh + 1
    bne NextByte
    jmp MoveInfo::Done
.endproc

;; Moves bytes from one address to the destination up: with a byte of memory, fills it.
.proc MoveDestinationUp
    .a16
    tyx
    ldy #0
    sep #%00100000
    .a8

    ;; Moves a byte.
    NextByte:
    lda [MoveFrame::Source]
    sta [MoveFrame::Destination],y
    iny
    bne CountByte
    inc MoveFrame::DestinationBank

    ;; Counts it.
    CountByte:
    inx
    bne NextByte
    inc MoveFrame::CountHigh
    bne NextByte
    inc MoveFrame::CountHigh + 1
    bne NextByte
    jmp MoveInfo::Done
.endproc

;; Moves bytes from the source down to the destination up: in the other order.
.proc MoveSourceDownDestinationUp
    .a16
    ldy MoveFrame::Source
    stz MoveFrame::Source
    ldx #0
    sep #%00100000
    .a8

    ;; Moves a byte.
    NextByte:
    lda [MoveFrame::Source],y
    phy
    txy
    sta [MoveFrame::Destination],y
    ply
    dey
    cpy #$FFFF
    bne NextDestination
    dec MoveFrame::SourceBank

    ;; The destination's next address.
    NextDestination:
    inx
    bne CountByte
    inc MoveFrame::DestinationBank

    ;; Counts the byte.
    CountByte:
    inc MoveFrame::Count
    bne NextByte
    inc MoveFrame::Count + 1
    bne NextByte
    inc MoveFrame::CountHigh
    bne NextByte
    inc MoveFrame::CountHigh + 1
    bne NextByte
    jmp MoveInfo::Done
.endproc

;; Moves bytes from one address to the destination down.
.proc MoveDestinationDown
    .a16
    tyx
    ldy MoveFrame::Destination
    stz MoveFrame::Destination
    sep #%00100000
    .a8

    ;; Moves a byte.
    NextByte:
    lda [MoveFrame::Source]
    sta [MoveFrame::Destination],y
    dey
    cpy #$FFFF
    bne CountByte
    dec MoveFrame::DestinationBank

    ;; Counts it.
    CountByte:
    inx
    bne NextByte
    inc MoveFrame::CountHigh
    bne NextByte
    inc MoveFrame::CountHigh + 1
    bne NextByte
    jmp MoveInfo::Done
.endproc

;; Moves bytes from the source up to the destination down: in the other order.
.proc MoveSourceUpDestinationDown
    .a16
    ldy #0
    ldx MoveFrame::Destination
    stz MoveFrame::Destination
    sep #%00100000
    .a8

    ;; Moves a byte.
    NextByte:
    lda [MoveFrame::Source],y
    phy
    txy
    sta [MoveFrame::Destination],y
    ply
    iny
    bne NextDestination
    inc MoveFrame::SourceBank

    ;; The destination's next address.
    NextDestination:
    dex
    cpx #$FFFF
    bne CountByte
    dec MoveFrame::DestinationBank

    ;; Counts the byte.
    CountByte:
    inc MoveFrame::Count
    bne NextByte
    inc MoveFrame::Count + 1
    bne NextByte
    inc MoveFrame::CountHigh
    bne NextByte
    inc MoveFrame::CountHigh + 1
    bne NextByte
    jmp MoveInfo::Done
.endproc

;; Moves down with mvp: as many bytes at a time as there are down to the start of either bank.
.proc MoveDown
    .a16
    lda #MVP_OPCODE
    sta MoveFrame::Instruction
    jsr StartBlockMove
    bra SetPart

    ;; Goes on: a bank that X or Y has come to the start of goes down by 1.
    NextPart:
    sta MoveFrame::CountHigh
    lda MoveFrame::Banks
    cpx #$FFFF
    bne CheckDestination
    sec
    sbc #$0100

    ;; The destination's.
    CheckDestination:
    cpy #$FFFF
    bne StoreBanks
    dec a

    ;; Stores them.
    StoreBanks:
    sta MoveFrame::Banks

    ;; The part is the lowest of what is left, X and Y.
    SetPart:
    txa
    cmp MoveFrame::PartCount
    bcs CheckY
    sta MoveFrame::PartCount

    ;; Y.
    CheckY:
    tya
    cmp MoveFrame::PartCount
    bcs Move
    sta MoveFrame::PartCount

    ;; Moves it.
    Move:
    jsr RunBlockMove
    bpl NextPart
    jmp MoveInfo::Done
.endproc

;; Gets ready for <RunBlockMove>: the instruction's banks, the addresses and the count less one.
;; Out: X = the source, Y = the destination
.proc StartBlockMove
    lda MoveFrame::SourceBank
    xba
    ora MoveFrame::DestinationBank
    sta MoveFrame::Banks
    lda MoveFrame::Count
    bne CountLow
    dec MoveFrame::CountHigh

    ;; Its low word.
    CountLow:
    dec MoveFrame::Count
    ldx MoveFrame::Source
    ldy MoveFrame::Destination
    lda MoveFrame::Count
    sta MoveFrame::PartCount
    rts
.endproc

;; Runs the instruction in <MoveFrame>, and takes its bytes from the count.
;; In: X = the source, Y = the destination
;; Out: X = the next source, Y = the next destination, A = the count's high word, negative = set when nothing is left
.proc RunBlockMove
    ; Where its rtl returns, then its own address less one, in bank $00: nine bytes above the stack pointer.
    phk
    pea Moved - 1
    pea 0
    plb
    tsc
    clc
    adc #STACKED_BELOW_CODE
    pha
    lda MoveFrame::PartCount
    rtl

    ;; The instruction is done. The part's count was one less, so it takes one more.
    Moved:
    lda MoveFrame::Count
    clc
    sbc MoveFrame::PartCount
    sta MoveFrame::Count
    sta MoveFrame::PartCount
    lda MoveFrame::CountHigh
    sbc #0
    rts
.endproc
.a8
.i8

;; The bytes on the stack below <MoveFrame::Instruction>, as <RunBlockMove> takes the stack pointer: a bank,
;; the return addresses of <RunBlockMove::Moved> and of its caller, the data bank and the caller's D.
STACKED_BELOW_CODE = 1 + 3 + 2 + 1 + 2
