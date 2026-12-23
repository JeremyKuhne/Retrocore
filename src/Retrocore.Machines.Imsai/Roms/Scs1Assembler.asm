; retrocore: style=strict
;; The Self-Contained System's assembler: its two passes and its pseudo-operations, for Scs1.asm.

;; The assembler of the current file, in two passes: the first gives the labels their values, and the second puts the
;; program in memory and lists it.
.scope Assembler

;; Assembles the current file, for the address in the first parameter. The second parameter is where in memory the bytes
;; go, and is the first's value if it isn't there. ASSME shows only the lines with errors.
;; Also: ASSM (SCS76)
.proc Assemble
    call Commands::NeedFirst
    lda SecondText
    ora a
    jnz HasSecond
    lhld FirstValue
    shld ObjectAddress

    ;; Sets the two passes up.
    ;; Also: ASM4 (SCS76)
    HasSecond:
    lda InputLine + NUMBER_LENGTH
    sui 'E'
    sta ShowsAllLines
    xra a
    sta LabelCount

    ;; Starts a pass.
    ;; In: A = 0 for the first and 1 for the second
    ;; Also: ASM3 (SCS76)
    StartPass:
    sta Pass
    call Console::NewLine
    lhld FirstValue
    shld Location
    lhld FileStart
    shld NextLine

    ;; Assembles the next line. An error may have left the stack anywhere.
    ;;
    ;; A line that is a number alone leaves the text of the line before in <InputLine>, and is assembled as that line
    ;; again.
    ;; Also: ASM1 (SCS76)
    NextOfFile:
    lhld NextLine
    lxi sp,STACK_TOP
    mov a,m
    cpi END_OF_FILE
    jz EndPass
    xchg
    inx d
    lxi h,ListedLine
    mvi a,<NumberedLine
    call Console::FillWithSpaces
    mvi c,RETURN
    call Editor::CopyUp
    mov m,c
    xchg
    shld NextLine
    lda Pass
    ora a
    jnz SecondPass
    call AssembleFirst
    jmp NextOfFile

    ;; Assembles and lists the line in the second pass.
    ;; Also: ASM2 (SCS76)
    SecondPass:
    call AssembleSecond
    lxi h,ListedLine
    call ShowLine
    jmp NextOfFile
.endproc

;; Shows <ListedLine>, unless only those with errors are wanted and it has none.
;; Also: AOUT (SCS76)
.proc ShowLine
    lda ShowsAllLines
    ora a
    jnz Always

    ;; Looks for an error's letter.
    ;; Also: AOU2 (SCS76)
    OnlyErrors:
    lda ListedLine
    cpi ' '
    rz

    ;; Shows the line, whatever it has.
    ;; Also: AOU1 (SCS76)
    Always:
    lxi h,ListedLine
    call Numbers::ShowText
    call Console::NewLine
    ret
.endproc

;; Does the first pass over the line in <InputLine>: puts its label in <Labels>, and moves <Location> on by the length
;; of what it assembles to.
;; Also: PAS1 (SCS76)
.proc AssembleFirst
    call Commands::ClearWord
    sta Pass
    lxi h,InputLine
    shld LinePointer
    mov a,m
    cpi ' '
    jz AssembleOperation
    cpi COMMENT
    rz

    ; A label. An error counts as three bytes, as in an instruction.
    call Operands::FindLabel
    jc Opcodes::Find::ThreeBytes
    jz Errors::DuplicateLabel
    call CheckAfterLabel
    jnz Opcodes::Find::ThreeBytes
    mvi c,LABEL_LENGTH
    lxi h,Word

    ;; Copies a character of the label to the end of the table, whose address <Operands::FindLabel> left in DE.
    ;; Also: MLAB (SCS76)
    NextOfLabel:
    mov a,m
    stax d
    inx d
    inx h
    dcr c
    jnz NextOfLabel
    xchg
    shld LabelValue
    lda Location + 1
    mov m,a
    inx h
    lda Location
    mov m,a
    lxi h,LabelCount
    inr m
    ; Falls into AssembleOperation.
.endproc

;; Assembles the operation at <LinePointer>, in either pass.
;; Also: OPC (SCS76)
.proc AssembleOperation
    call Commands::ClearWord
    call SkipSpaces
    jc Opcodes::UnknownOperation
    call Operands::ReadWord
    cpi ' '
    jc Opcodes::Find
    jnz Opcodes::UnknownOperation
    jmp Opcodes::Find
.endproc

;; Checks that a label ends with a space or a colon, and goes past the colon.
;; Out: zero = set if it does
;; Keeps: B, C, D, E
;; Also: LCHK (SCS76)
.proc CheckAfterLabel
    lhld LinePointer
    mov a,m
    cpi ' '
    rz
    cpi ':'
    rnz
    inx h
    shld LinePointer
    ret
.endproc

;; What a comment's line starts with.
COMMENT = '*'

;; Does a pseudo-operation in the first pass.
;; In: DE = the address of its code in <Opcodes::Table>, a <PseudoOperation>
;; Also: PSU1 (SCS76)
.proc FirstPseudoOperation
    call SkipSpaces
    ldax d
    ora a
    jz Origin
    jm Byte
    jpo Equate
    cpi PseudoOperation::DEFINE_WORD
    jc Storage
    jnz EndPass

    ;; Goes on past a DW's two bytes.
    ;; Also: ACO1 (SCS76)
    AfterWord:
    mvi c,2
    xra a
    jmp Opcodes::Advance::ByFlag

    ;; Moves on to an ORG's address, and gives it to its label.
    ;; Also: ORG1 (SCS76)
    Origin:
    call Operands::Evaluate
    lda ListedLine
    cpi ' '
    rnz
    shld Location
    lda InputLine
    cpi ' '
    rz
    jmp SetLabel

    ;; Gives an EQU's label its value.
    ;; Also: EQU1 (SCS76)
    Equate:
    call Operands::Evaluate
    lda InputLine
    cpi ' '
    jz Errors::MissingLabel

    ;; Changes the label's value.
    ;; In: HL = the value
    ;; Also: EQUS (SCS76)
    SetLabel:
    xchg
    lhld LabelValue
    mov m,d
    inx h
    mov m,e
    ret

    ;; Goes on past a DS's bytes.
    ;; Also: RES1 (SCS76)
    Storage:
    call Operands::Evaluate
    mov b,h
    mov c,l
    jmp SecondPseudoOperation::AfterStorage

    ;; Goes on past a DB's byte.
    ;; Also: DAT1 (SCS76)
    Byte:
    jmp SecondPseudoOperation::AfterByte
.endproc

;; The codes of the pseudo-operations, which the code tells apart by their sign, their parity and their order.
.enum PseudoOperation
    ;; ORG: goes on at an address.
    ORIGIN = 0
    ;; EQU: gives a label a value. It is the only code with an odd number of bits set.
    EQUATE = 1
    ;; DS: leaves room.
    DEFINE_STORAGE = 3
    ;; DW: assembles a word.
    DEFINE_WORD = 5
    ;; END: ends the pass.
    END = 6
    ;; DB: assembles a byte. It is the only negative code.
    DEFINE_BYTE = $FF
.endenum

;; Does the second pass over the line in <InputLine>: puts its bytes in memory and in <ListedLine>.
;; Also: PAS2 (SCS76)
.proc AssembleSecond
    lxi h,ListedAddress
    lda Location + 1
    call Numbers::StoreHex::At
    inx h
    lda Location
    call Numbers::StoreHex::At
    inx h
    shld ListedDigit
    call Commands::ClearWord
    lxi h,InputLine

    ;; Goes past the label.
    ;; Also: PABL (SCS76)
    SkipLabel:
    shld LinePointer
    mov a,m
    cpi ' '
    jz AssembleOperation
    cpi COMMENT
    rz
    call Operands::FindLabel
    jc Errors::WrongLabel
    call CheckAfterLabel
    jnz Errors::WrongLabel
    jmp AssembleOperation
.endproc

;; Does a pseudo-operation in the second pass.
;; In: DE = the address of its code in <Opcodes::Table>, a <PseudoOperation>
;; Also: PSU2 (SCS76)
.proc SecondPseudoOperation
    ldax d
    ora a
    jz Origin
    jm Byte
    jpo Equate
    cpi PseudoOperation::DEFINE_WORD
    jc Storage
    jnz EndPass

    ;; Assembles a DW's word.
    ;; Also: ACO2 (SCS76)
    Word:
    call Instructions::Address::Operand
    jmp FirstPseudoOperation::AfterWord

    ;; Leaves a DS's bytes as they are in memory.
    ;; Also: RES2 (SCS76)
    Storage:
    call Operands::EvaluateNext
    mov b,h
    mov c,l
    lhld ObjectAddress
    dad b
    shld ObjectAddress

    ;; Goes on past the bytes, in either pass.
    ;; In: BC = how many
    ;; Also: RES21 (SCS76)
    AfterStorage:
    xra a
    jmp Opcodes::Advance::ByCount

    ;; Assembles a DB's byte.
    ;; Also: DAT2 (SCS76)
    Byte:
    call Instructions::Immediate::Operand

    ;; Goes on past the byte, in either pass.
    ;; Also: DAT2A (SCS76)
    AfterByte:
    xra a
    mvi c,1
    jmp Opcodes::Advance::ByFlag

    ;; Lists an EQU's value where a line has its address.
    ;; Also: EQU2 (SCS76)
    Equate:
    call Operands::EvaluateNext
    ; Falls into ListAddress.
.endproc

;; Puts an address in <ListedLine>.
;; In: HL = the address
;; Out: DE = the address, HL = the address after it in the line
;; Keeps: C
;; Also: BINAD (SCS76)
.proc ListAddress
    xchg
    lxi h,ListedAddress
    mov a,d
    call Numbers::StoreHex::At
    inx h
    mov a,e
    call Numbers::StoreHex::At
    inx h
    ret
.endproc

;; Moves on to an ORG's address in the second pass, in memory too.
;; Also: ORG2 (SCS76)
.proc Origin
    call Operands::EvaluateNext
    lda ListedLine
    cpi ' '
    rnz
    call ListAddress
    lhld Location
    xchg
    shld Location
    mov a,l
    sub e
    mov e,a
    mov a,h
    sbb d
    mov d,a
    lhld ObjectAddress
    dad d
    shld ObjectAddress
    ret
.endproc

.endscope
