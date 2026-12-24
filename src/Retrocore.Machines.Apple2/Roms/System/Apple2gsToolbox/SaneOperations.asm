; retrocore: style=strict
;; SANE's smaller operations: comparisons, conversions between formats, scales, classes, the environment and the
;; halts, and the end of every operation ($D4C9-$D84D).

;; Compares the source with the destination. Neither is a NaN.
;;
;; Each number has a rank by its sign and its kind first: 0, 1 for a number, and 2 for an infinity. Only equal ranks
;; of numbers need the significands.
;; Out: X = <RELATION_GREATER>, <RELATION_LESS> or <RELATION_EQUAL>, also in <PendingX>
.proc CompareNumbers
    ;; The destination's rank; then the last word of the longer number.
    Rank = $24

    pla
    lda a:FinishReturns + 2
    pha

    ;; <NextAfter> calls this.
    Compare:
    lda DestinationKind
    bmi DestinationSpecial
    lda #KIND_ZERO
    bra DestinationRank

    ;; The destination is a zero or an infinity.
    DestinationSpecial:
    tax
    inx
    bmi DestinationRank
    txa

    ;; Gives the destination's rank its sign.
    DestinationRank:
    ldx DestinationSign
    bne HaveDestination
    eor #$FFFF
    inc a

    ;; Finds the source's rank.
    HaveDestination:
    sta Rank
    lda SourceKind
    bmi SourceSpecial
    lda #KIND_ZERO
    bra SourceRank

    ;; The source is a zero or an infinity.
    SourceSpecial:
    tax
    inx
    bmi SourceRank
    txa

    ;; Gives the source's rank its sign.
    SourceRank:
    ldx SourceSign
    bne CompareRanks
    eor #$FFFF
    inc a

    ;; Compares the ranks.
    CompareRanks:
    cmp Rank
    bmi Less
    bne Greater
    lsr a
    bcc Equal
    sec
    lda SourceExponent
    sbc DestinationExponent
    tay
    lda SourceExponent + 2
    sbc DestinationExponent + 2
    bmi SourceSmaller
    bne SourceLarger
    tya
    bne SourceLarger
    ldx SourceLast
    cpx DestinationLast
    bpl CheckDestination
    ldx DestinationLast

    ;; Makes the source as long as the destination.
    ClearSource:
    stz SourceSignificand,x
    dex
    dex
    cpx SourceLast
    bne ClearSource
    ldx DestinationLast
    bpl CompareWords

    ;; Makes the destination as long as the source.
    ClearDestination:
    stz DestinationSignificand,x
    dex
    dex

    ;; Is it as long?
    CheckDestination:
    cpx DestinationLast
    bne ClearDestination
    ldx SourceLast

    ;; Compares the significands.
    CompareWords:
    stx Rank
    ldx #$FFFE

    ;; Compares the next word.
    NextWord:
    inx
    inx
    lda SourceSignificand,x
    cmp DestinationSignificand,x
    bcc SourceSmaller
    bne SourceLarger
    cpx Rank
    bmi NextWord

    ;; The numbers are equal.
    Equal:
    ldx #RELATION_EQUAL
    bra HaveRelation

    ;; The source is nearer to 0.
    SourceSmaller:
    lda SourceSign
    bne Greater

    ;; The source is less.
    Less:
    ldx #RELATION_LESS
    bra HaveRelation

    ;; The source is farther from 0.
    SourceLarger:
    lda SourceSign
    bne Less

    ;; The source is greater.
    Greater:
    ldx #RELATION_GREATER

    ;; Keeps the relation.
    HaveRelation:
    stx PendingX
    rts
.endproc

;; Converts a number of any format to an extended number.
.proc ToExtended
    pla
    sta DestinationAddress
    pla
    sta DestinationAddress + 2
    jsr UnpackNumber
    lda DestinationFormat
    sta Format
    bra FromExtended::KeepSource
.endproc

;; Converts an extended number to one of any format.
.proc FromExtended
    pla
    sta DestinationAddress
    pla
    sta DestinationAddress + 2
    lda Format
    sta KeptFormat
    lda DestinationFormat
    sta Format
    jsr UnpackNumber
    lda KeptFormat
    sta Format

    ;; Has the number as the result, which <FinishOperation> rounds.
    KeepSource:
    jsr ResultFromSource
    jmp FinishOperation
.endproc

;; Replaces an extended number by its square root.
.proc SquareRoot
    lda Format
    sta DestinationFormat
    jsr UnpackNumber
    lda SourceAddress
    sta DestinationAddress
    lda SourceAddress + 2
    sta DestinationAddress + 2
    jsr FindSquareRoot
    jmp FinishOperation
.endproc

;; Multiplies an extended number by 2 to the power of an integer, which is on the stack.
.proc ScaleNumber
    jsr UnpackNumber
    lda SourceAddress
    sta DecimalAddress
    lda SourceAddress + 2
    sta DecimalAddress + 2
    lda SourceAddress
    sta DestinationAddress
    lda SourceAddress + 2
    sta DestinationAddress + 2
    jsr DestinationFromSource
    clc
    pla
    tax
    adc SourceExponent
    sta SourceExponent
    txa
    bmi Negative
    lda Zero
    beq HaveHigh

    ;; The power is negative.
    Negative:
    lda #$FFFF

    ;; Adds the high word.
    HaveHigh:
    adc SourceExponent + 2
    sta SourceExponent + 2
    bra FromExtended::KeepSource
.endproc

;; Rounds an extended number to an integer in the rounding direction.
.proc RoundOperation
    jsr UnpackNumber
    lda SourceAddress
    sta DestinationAddress
    lda SourceAddress + 2
    sta DestinationAddress + 2
    jsr ResultFromSource
    lda ResultKind
    bmi Finish
    jsr RoundToInteger

    ;; Ends.
    Finish:
    jmp FinishOperation
.endproc

;; Rounds an extended number to an integer toward 0.
.proc TruncateOperation
    ;; The rounding direction.
    KeptDirection = $34

    jsr UnpackNumber
    lda SourceAddress
    sta DestinationAddress
    lda SourceAddress + 2
    sta DestinationAddress + 2
    jsr ResultFromSource
    lda ResultKind
    bmi Finish
    lda Environment
    sta KeptDirection
    ora #ROUNDING_TOWARD_ZERO
    sta Environment
    jsr RoundToInteger
    lda KeptDirection
    and #ROUNDING_DIRECTION
    sta KeptDirection
    lda Environment
    and #~ROUNDING_DIRECTION & $FFFF
    ora KeptDirection
    sta Environment

    ;; Ends.
    Finish:
    jmp FinishOperation
.endproc

;; Replaces an extended number by its exponent, as an extended number. Zero gives minus infinity and a division by
;; zero, and an infinity gives infinity.
.proc FindLogb
    lda Format
    sta DestinationFormat
    jsr UnpackNumber
    lda SourceAddress
    sta DestinationAddress
    lda SourceAddress + 2
    sta DestinationAddress + 2
    lda a:FinishReturns
    pha
    lda SourceKind
    bmi Special
    lda #2
    sta ResultLast
    sec
    lda SourceExponent
    sbc #EXTENDED_EXPONENT_BIAS
    sta ResultSignificand + 2
    lda SourceExponent + 2
    sbc Zero
    sta ResultSignificand
    bpl HavePositive
    sec
    lda Zero
    sbc ResultSignificand + 2
    sta ResultSignificand + 2
    lda Zero
    sbc ResultSignificand
    sta ResultSignificand
    inc ResultSign

    ;; Makes a number of the integer.
    HavePositive:
    stz ResultExponent + 2
    lda #EXTENDED_EXPONENT_BIAS + 31
    sta ResultExponent
    jsr AddNumbers::Normalize
    lda ResultKind
    bpl Done

    ; The rounding direction decides the sign of a zero.
    bit Environment
    bpl Done
    bvs Done

    ;; A zero is negative when the rounding is downward.
    MakeNegative:
    inc ResultSign

    ;; Returns to <FinishOperation>.
    Done:
    rts

    ;; The number is a zero, an infinity or a NaN.
    Special:
    inc a
    bne CheckInfinity
    lda #EXCEPTION_DIVIDE_BY_ZERO
    jsr MakeSpecial::AddException
    inc ResultSign

    ;; The result is an infinity.
    Infinity:
    jmp MakeSpecial::Infinity

    ;; Is it an infinity?
    CheckInfinity:
    inc a
    beq Infinity
    jmp ResultFromSource
.endproc

;; Finds the class and the sign of a number of any format.
.proc ClassifyNumber
    jsr UnpackNumber
    lda SourceKind
    and #$00FF
    asl a
    lsr SourceSign
    ror a
    sta PendingX
    jmp FinishOperation::Return
.endproc

;; Replaces the destination by the next number of its format in the direction of the source.
;;
;; It adds a number too small to count, with the rounding toward the source, and drops the exceptions that do not
;; belong.
.proc NextAfter
    ;; The rounding direction.
    KeptDirection = $34

    jsr CompareNumbers::Compare
    txa
    and #ROUNDING_DIRECTION
    bne Different
    jmp ResultFromDestination

    ;; The numbers differ: sets the rounding direction, which is the same bits as the relation.
    Different:
    stz SourceSign
    sta Scratch0
    bpl HaveSign
    inc SourceSign

    ;; Has the sign of the small number.
    HaveSign:
    eor DestinationSign
    sta ResultSign
    lda Environment
    pha
    and #~ROUNDING_DIRECTION & $FFFF
    ora Scratch0
    sta Environment

    ; The small number, far below any exponent.
    stz SourceKind
    stz SourceExponent
    lda #$F000
    sta SourceExponent + 2
    stz SourceLast
    lda #$8000
    sta SourceSignificand
    lda DestinationKind
    cmp #KIND_INFINITY
    bne AddSmall

    ; From infinity, a number far above any exponent takes its place, so that the result is the greatest one.
    stz DestinationKind
    stz DestinationExponent
    lda #$0FFF
    sta DestinationExponent + 2
    stz DestinationLast
    lda #$8000
    sta DestinationSignificand

    ;; Adds it, and rounds the result.
    AddSmall:
    jsr AddNumbers::Add
    jsr RoundResult
    pla
    and #ROUNDING_DIRECTION
    sta KeptDirection
    lda Environment
    and #~ROUNDING_DIRECTION & $FFFF
    ora KeptDirection
    sta Environment
    lda PendingExceptions
    and #EXCEPTION_UNDERFLOW | EXCEPTION_OVERFLOW
    beq NoExceptions
    and #EXCEPTION_UNDERFLOW
    bne CheckNormal
    lda ResultKind
    bmi Done
    bpl NoExceptions

    ;; Is the result smaller than the format's full significands?
    CheckNormal:
    lda ResultSignificand
    bpl Done

    ;; There are no exceptions.
    NoExceptions:
    stz PendingExceptions

    ;; Returns to <FinishOperation>.
    Done:
    rts
.endproc

;; Makes the result a zero.
;; Out: ResultKind = the kind
.proc MakeSpecial
    lda #KIND_ZERO
    bne HaveKind

    ;; Makes the result an infinity.
    Infinity:
    lda #KIND_INFINITY

    ;; Keeps the kind.
    HaveKind:
    sta ResultKind
    lda #$FFFE
    sta ResultLast
    rts

    ;; Makes the result a NaN with the highest word in A, and the operation invalid.
    Nan:
    stz ResultLast

    ;; Makes the result a NaN with the words below as they are.
    NanWithDigits:
    ora #QUIET_NAN
    sta ResultSignificand
    lda #KIND_NAN
    sta ResultKind

    ;; Makes the operation invalid.
    Invalid:
    lda #EXCEPTION_INVALID

    ;; Adds the exception in A.
    AddException:
    ora PendingExceptions
    sta PendingExceptions
    rts
.endproc

;; Sets the environment to the word on the stack.
.proc SetEnvironment
    pla
    sta Environment
    jmp FinishOperation::Return
.endproc

;; Returns the environment in X.
.proc GetEnvironment
    ldx Environment
    stx PendingX
    jmp FinishOperation::Return
.endproc

;; Sets the halt vector to the address on the stack.
.proc SetHaltVector
    pla
    sta HaltVector
    pla
    sta HaltVector + 2
    jmp FinishOperation::Return
.endproc

;; Returns the halt vector in X and Y.
.proc GetHaltVector
    ldx HaltVector
    stx PendingX
    ldy HaltVector + 2
    sty PendingY
    jmp FinishOperation::Return
.endproc

;; Changes the sign of a number of any format in its place.
.proc NegateNumber
    pla
    sta SourceAddress
    pla
    sta SourceAddress + 2
    ldy a:FormatTops,x
    cpx #FORMAT_LONG * 2
    bcs CheckInteger

    ;; The sign has a bit of its own.
    FlipSign:
    lda [SourceAddress],y
    eor #$8000
    sta [SourceAddress],y
    jmp FinishOperation::Return

    ;; Is it an integer?
    CheckInteger:
    cpx #(FORMAT_COMP + 1) * 2
    bcs FlipSign

    ;; Subtracts the integer from 0.
    NegateInteger:
    tyx
    ldy Zero
    sec

    ;; Subtracts the next word.
    NextWord:
    lda Zero
    sbc [SourceAddress],y
    sta [SourceAddress],y
    iny
    dex
    iny
    dex
    bpl NextWord
    jmp FinishOperation::Return
.endproc

;; Makes a number of any format positive in its place.
.proc AbsoluteValue
    pla
    sta SourceAddress
    pla
    sta SourceAddress + 2
    ldy a:FormatTops,x
    lda [SourceAddress],y
    cpx #FORMAT_LONG * 2
    bcs CheckInteger

    ;; Clears the bit of the sign.
    ClearSign:
    and #$7FFF
    sta [SourceAddress],y
    jmp FinishOperation::Return

    ;; Is it an integer?
    CheckInteger:
    cpx #(FORMAT_COMP + 1) * 2
    bcs ClearSign
    asl a
    bcs NegateNumber::NegateInteger
    jmp FinishOperation::Return
.endproc

;; Copies the source's sign to the destination, each of any format.
;;
;; The manual has an extended number alone as the destination. For an integer there this compares the source's sign
;; with a word of the source, and negates the source.
.proc CopySign
    pla
    sta DestinationAddress
    pla
    sta DestinationAddress + 2
    pla
    sta SourceAddress
    pla
    sta SourceAddress + 2
    ldy a:FormatTops,x
    lda [SourceAddress],y
    ldx DestinationFormat
    ldy a:FormatTops,x
    cpx #FORMAT_LONG * 2
    bcs CheckInteger

    ;; The sign has a bit of its own.
    CopyBit:
    asl a
    php
    lda [DestinationAddress],y
    asl a
    plp
    ror a
    sta [DestinationAddress],y
    jmp FinishOperation::Return

    ;; Is it an integer?
    CheckInteger:
    cpx #(FORMAT_COMP + 1) * 2
    bcs CopyBit
    eor [SourceAddress],y
    and #$8000
    bne NegateNumber::NegateInteger
    jmp FinishOperation::Return
.endproc

;; Makes the exceptions in the word on the stack happen.
;;
;; A bug of Apple's: they are not in <PendingExceptions>, so with a halt they are lost.
.proc SetExceptions
    pla
    bne FinishOperation::HaveExceptions
    jmp FinishOperation::Return
.endproc

;; Finds which of the exceptions in the word on the stack are set in the environment.
.proc TestExceptions
    pla
    xba
    and Environment
    sta PendingX
    jmp FinishOperation::Return
.endproc

;; Puts the environment at the address on the stack, and sets the default one.
.proc ProcedureEntry
    pla
    sta DecimalAddress
    pla
    sta DecimalAddress + 2
    ldy Zero
    lda Environment
    sta [DecimalAddress],y
    stz Environment
    jmp FinishOperation::Return
.endproc

;; Sets the environment to the word on the stack, and makes the exceptions so far happen again there.
.proc ProcedureExit
    lda Environment
    xba
    sta PendingExceptions
    pla
    sta Environment
    jmp FinishOperation::CheckHalts
.endproc

;; Ends an operation: rounds and packs the result, adds the exceptions to the environment, and calls the program's
;; halt handler if one of them has a halt.
;; Out: A = the word at <Zero> in the caller's direct page, or in ROM 00 its address, X = <PendingX>, Y = the word a
;;   byte above it, carry = clear
.proc FinishOperation
    jsr PackResult

    ;; Ends an operation without a result.
    CheckHalts:
    lda PendingExceptions

    ;; Has the exceptions in A.
    HaveExceptions:
    and #ALL_EXCEPTIONS
    bit Environment
    beq AddExceptions
    ldy HaltVector
    bne Halt
    ldy HaltVector + 2
    beq AddExceptions
.if ROM_VERSION != 0
    bra Halt

    ;; Goes to the halt handler, by way of its address less one on the stack.
    CallHandler:
    ldy HaltVector + 1
    lda HaltVector
    bne HaveBank
    dey

    ;; Pushes the address.
    HaveBank:
    dec a
    phy
    phb
    sta 1,s
    rtl
.endif

    ;; Calls the handler. The exceptions are those in <PendingExceptions> after it: what it returns in A, as the
    ;; manual says, does not count. In ROM 00 it does.
    Halt:
.if ROM_VERSION = 0

    ; A bug of Apple's: this calls the vector's place in the direct page as an address in bank 0, $000018, and not the
    ; handler.
    jsl HaltVector
.else
    jsl FIRMWARE_BANK + CallHandler
    lda PendingExceptions
    and #ALL_EXCEPTIONS
.endif

    ;; Adds them to the environment.
    AddExceptions:
    xba
    ora Environment
    sta Environment

    ;; Ends without exceptions: puts the return addresses and the registers back.
    Return:
    bit PendingX
    lda PendingX
    ldy PendingX + 1
    tax
    and #$FF00
    pei (SaneReturns + 4)
    pei (SaneReturns + 2)
    pei (SaneReturns)
    php
    lda CallerDataBank
    pha
    plb
    plb
    lda CallerDirectPage
    tcd
.if ROM_VERSION != 0
    lda Zero
.endif
    plp
    clc
    jsl DecrementBusyVector
    rtl
.endproc
