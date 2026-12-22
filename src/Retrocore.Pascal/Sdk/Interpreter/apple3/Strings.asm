; retrocore: style=strict
;; Strings and packed arrays of characters: the handlers for <LPA at Pcodes::LoadPackedArrayAddress>,
;; <LSA at Pcodes::LoadStringAddress>, <SAS at Pcodes::AssignString> and <IXS at Pcodes::IndexString>.
;;
;; A constant is in its segment's code, which can be in a bank the program's pointers do not reach. So the first time a
;; procedure pushes one, it is copied onto the program stack, and <StringList> links the copies: <StringCopy> heads
;; each.

;; What comes before a constant's copy on the program stack.
.struct StringCopy
    ;; The <InstructionPointer> of the p-code whose constant it is.
    SOURCE .word

    ;; The copy made before it in the same procedure, or 0 for none.
    NEXT .word
.endstruct

;; Looks for the copy of the constant of the p-code being run.
;; Out: FindString::Copy = its <StringCopy>, or 0 for none
.proc FindString

    ;; The copy being looked at.
    Copy = $A9

    ; From the last one made.
    lda StringList
    sta Copy
    lda StringList+1
    sta Copy+1
    lda XBytes+StringList+1
    sta XBytes+Copy+1

    ; Is there one, and is it for this p-code?
    CheckCopy:
    lda Copy+1
    bne Compare
    lda Copy
    bne Compare
    rts

    Compare:
    ldy #StringCopy::SOURCE
    lda (Copy),y
    cmp InstructionPointer
    bne StepCopy
    iny
    lda (Copy),y
    cmp InstructionPointer+1
    bne StepCopy
    rts

    ; On to the one before it.
    StepCopy:
    ldy #StringCopy::NEXT
    lda (Copy),y
    tax
    iny
    lda (Copy),y
    sta Copy+1
    stx Copy
    jmp CheckCopy
.endproc

; Pcodes: LoadPackedArrayAddress, LoadStringAddress, AssignString and IndexString.
.scope Pcodes continued

;; <LPA at Pcodes::LoadPackedArrayAddress>: pushes the address of the characters in its operand, a length byte and that
;; many characters, and steps <InstructionPointer> past them. The address is that of their copy on the program stack.
;; Also: LPA (A3PTRM)
.proc LoadPackedArrayAddress
    ; Look for a copy, and keep where this p-code is.
    jsr FindString
    lda InstructionPointer
    sta LoadStringAddress::PcodeAddress
    lda InstructionPointer+1
    sta LoadStringAddress::PcodeAddress+1

    ; Step past the opcode, and read the length.
    inc InstructionPointer
    bne ReadLength
    inc InstructionPointer+1
    ReadLength:
    ldy #0
    lda (InstructionPointer),y
    sta LoadStringAddress::Size

    ; Step past the length, and go on as LSA does.
    inc InstructionPointer
    bne CopyCharacters
    inc InstructionPointer+1
    CopyCharacters:
    jmp LoadStringAddress::PushCopy
.endproc

;; <LSA at Pcodes::LoadStringAddress>: pushes the address of its operand, a string constant (a length byte and that many
;; characters), and steps <InstructionPointer> past it. The address is that of its copy on the program stack.
;; Also: LCA (UCSD20), LSA (A3PTRM)
.proc LoadStringAddress

    ;; The address of the p-code.
    PcodeAddress = $AB

    ;; How many bytes to copy.
    Size = $AD

    ; Look for a copy, and keep where this p-code is.
    jsr FindString
    lda InstructionPointer
    sta PcodeAddress
    lda InstructionPointer+1
    sta PcodeAddress+1

    ; Step past the opcode, and read the length. The length byte is copied too.
    inc InstructionPointer
    bne ReadLength
    inc InstructionPointer+1
    ReadLength:
    ldy #0
    lda (InstructionPointer),y
    sta Size
    inc Size

    ;; Where <LPA at Pcodes::LoadPackedArrayAddress> comes in.
    PushCopy:
    lda FindString::Copy+1
    bne UseCopy
    lda FindString::Copy
    bne UseCopy

    ; There is none: make room on the program stack, at an even address, and push that.
    lda ProgramStackTop
    sec
    sbc Size
    sta ProgramStackTop
    bcs MakeEven
    dec ProgramStackTop+1
    MakeEven:
    lda ProgramStackTop
    and #$FE
    sta ProgramStackTop
    lda ProgramStackTop+1
    pha
    lda ProgramStackTop
    pha

    ; Copy the bytes, from the last. A Size of 129 or more copies none of them.
    ldy Size
    dey
    bmi LinkCopy
    CopyByte:
    lda (InstructionPointer),y
    sta (ProgramStackTop),y
    dey
    bpl CopyByte

    ; Put its StringCopy below it, and make it the first of StringList.
    LinkCopy:
    lda ProgramStackTop
    sec
    sbc #.sizeof(StringCopy)
    sta ProgramStackTop
    bcs FillCopy
    dec ProgramStackTop+1
    FillCopy:
    ldy #StringCopy::SOURCE
    lda PcodeAddress
    sta (ProgramStackTop),y
    iny
    lda PcodeAddress+1
    sta (ProgramStackTop),y
    iny
    lda StringList
    sta (ProgramStackTop),y
    iny
    lda StringList+1
    sta (ProgramStackTop),y
    lda ProgramStackTop
    sta StringList
    lda ProgramStackTop+1
    sta StringList+1

    ; Overflow when it goes below the heap's top.
    sec
    lda ProgramStackTop
    sbc HeapTop
    lda ProgramStackTop+1
    sbc HeapTop+1
    bcs StepPast
    jmp ExecutionError::StackOverflow

    ; Step past the constant.
    StepPast:
    lda InstructionPointer
    clc
    adc Size
    sta InstructionPointer
    bcc Next
    inc InstructionPointer+1
    Next:
    jmp Fetch::Next

    ; There is one: push its address, after its StringCopy.
    UseCopy:
    lda FindString::Copy
    clc
    adc #.sizeof(StringCopy)
    sta FindString::Copy
    bcc PushAddress
    inc FindString::Copy+1
    PushAddress:
    lda FindString::Copy+1
    pha
    lda FindString::Copy
    pha
    jmp StepPast
.endproc

;; <SAS at Pcodes::AssignString>: pops a string, or a character, and a string variable's address below it, and copies
;; the string into the variable, or makes the character a string of 1 there. Its operand is the variable's largest
;; length, and a longer string reports <ERROR_STRING_OVERFLOW>.
;;
;; A character is pushed as a word whose high byte is 0, which no string's address has.
;; Also: SAS (A3PTRM, UCSD20)
.proc AssignString
    lda XBytes+DataBase+1
    sta XBytes+Source+1
    sta XBytes+Target+1

    ; Pop the string and the variable, and read the largest length.
    pla
    sta Source
    pla
    sta Source+1
    pla
    sta Target
    pla
    sta Target+1
    ldy #1
    lda (InstructionPointer),y

    ; A character: the variable must hold at least 1. Store a length of 1 and the character.
    ldx Source+1
    bne String
    cmp #1
    bcc Overflow
    lda #1
    ldy #0
    sta (Target),y
    lda Source
    iny
    sta (Target),y
    jmp Fetch::Skip2

    ; A string: it must fit. Copy it, the length byte first, then its characters from the last.
    String:
    ldy #0
    cmp (Source),y
    bcc Overflow
    lda (Source),y
    sta (Target),y
    tay
    jmp CountDown
    CopyByte:
    lda (Source),y
    sta (Target),y
    dey
    CountDown:
    bne CopyByte
    jmp Fetch::Skip2

    ;; Reports a string overflow: the source is longer than the destination's size.
    Overflow:
    jmp ExecutionError::StringOverflow
.endproc

;; <IXS at Pcodes::IndexString>: checks the index on top of the stack against the string whose address is below it,
;; leaving both there, and reports <ERROR_VALUE_RANGE> unless the index is from 1 to the string's length.
;; Also: IXS (A3PTRM, UCSD20)
.proc IndexString

    ;; The string.
    StringAddress = Pointer

    lda XBytes+DataBase+1
    sta XBytes+StringAddress+1

    ; The index's high byte must be 0, and its low byte not 0.
    tsx
    lda Stack+2,x
    bne OutOfRange
    lda Stack+1,x
    beq OutOfRange

    ; It must be no more than the length.
    ldy Stack+3,x
    sty StringAddress
    ldy Stack+4,x
    sty StringAddress+1
    ldy #0
    cmp (StringAddress),y
    bcc InRange
    beq InRange

    OutOfRange:
    jmp ExecutionError::ValueRange

    InRange:
    jmp Fetch::Skip1
.endproc
.endscope
