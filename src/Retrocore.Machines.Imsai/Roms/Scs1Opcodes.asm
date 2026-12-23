; retrocore: style=strict
;; The Self-Contained System's table of instructions and the search of it, for Scs1.asm.

;; The assembler's operations.
.scope Opcodes

;; Looks for the condition after the first letter of the operation, for the jumps, calls and returns that have one.
;; In: DE = <Conditions>
;; Out: zero = set if it is one, A = its bits
;; Also: COND (SCS76)
.proc FindCondition
    lxi h,Word + 1
    shld SoughtText
    mvi b,2
    call Search
    ret
.endproc

;; An entry of <Opcodes::Table>: a name with zeros after it, and the instruction.
;; Parameters:
;;   length = the bytes for the name
;;   name = the name
;;   instruction = the instruction, before a register is put in it
.macro Operation length, name, instruction
    .byte name
    .res length - .strlen(name)
    .byte instruction
.endmacro

;; The operations, in groups that <Find> searches in turn. A 0 ends each search.
;; Also: OTAB (SCS76)
Table:
    ; The pseudo-operations.
    Operation 4, "ORG", Assembler::PseudoOperation::ORIGIN
    Operation 4, "EQU", Assembler::PseudoOperation::EQUATE
    Operation 4, "DB", Assembler::PseudoOperation::DEFINE_BYTE
    Operation 4, "DS", Assembler::PseudoOperation::DEFINE_STORAGE
    Operation 4, "DW", Assembler::PseudoOperation::DEFINE_WORD
    Operation 4, "END", Assembler::PseudoOperation::END
    .byte 0

    ; Without an operand.
    Operation 3, "HLT", $76
    Operation 3, "RLC", $07
    Operation 3, "RRC", $0F
    Operation 3, "RAL", $17
    Operation 3, "RAR", $1F
    Operation 3, "RET", $C9
    Operation 3, "CMA", $2F
    Operation 3, "STC", $37
    Operation 3, "DAA", $27
    Operation 3, "CMC", $3F
    Operation 3, "EI", $FB
    Operation 3, "DI", $F3
    Operation 3, "NOP", $00
    .byte 0
    Operation 4, "XCHG", $EB
    Operation 4, "XTHL", $E3
    Operation 4, "SPHL", $F9
    Operation 4, "PCHL", $E9
    .byte 0

    ; For Instructions::ByPointer.
    Operation 4, "STAX", $02
    Operation 4, "LDAX", $0A
    .byte 0

    ; For Instructions::Pair.
    Operation 4, "PUSH", $C5
    Operation 4, "POP", $C1
    Operation 4, "INX", $03
    Operation 4, "DCX", $0B
    Operation 4, "DAD", $09
    .byte 0

    ; For Instructions::Register.
    Operation 3, "INR", $04
    Operation 3, "DCR", $05
    Operation 3, "MOV", $40
    Operation 3, "ADD", $80
    Operation 3, "ADC", $88
    Operation 3, "SUB", $90
    Operation 3, "SBB", $98
    Operation 3, "ANA", $A0
    Operation 3, "XRA", $A8
    Operation 3, "ORA", $B0
    Operation 3, "CMP", $B8
    Operation 3, "RST", $C7
    .byte 0

    ; For Instructions::Immediate.
    Operation 3, "ADI", $C6
    Operation 3, "ACI", $CE
    Operation 3, "SUI", $D6
    Operation 3, "SBI", $DE
    Operation 3, "ANI", $E6
    Operation 3, "XRI", $EE
    Operation 3, "ORI", $F6
    Operation 3, "CPI", $FE
    Operation 3, "IN", $DB
    Operation 3, "OUT", $D3
    Operation 3, "MVI", $06
    .byte 0

    ; For Instructions::Address.
    Operation 4, "JMP", $C3
    Operation 4, "CALL", $CD
    Operation 4, "LXI", $01
    Operation 4, "LDA", $3A
    Operation 4, "STA", $32
    Operation 4, "SHLD", $22
    Operation 4, "LHLD", $2A
    .byte 0

;; The conditions, with the bits that go in the instruction.
Conditions:
    Operation 2, "NZ", 0
    Operation 2, "Z", 1 << 3
    Operation 2, "NC", 2 << 3
    Operation 2, "C", 3 << 3
    Operation 2, "PO", 4 << 3
    Operation 2, "PE", 5 << 3
    Operation 2, "P", 6 << 3
    Operation 2, "M", 7 << 3
    .byte 0

;; Looks for the text at <SoughtText> in a group.
;; In: DE = the group, B = the length of its names
;; Out: zero = set if it is there, with A = its byte and DE = the byte's address; otherwise DE = the address after
;;   the group
;; Keeps: B
;; Also: COPC (SCS76)
.proc Search
    lhld SoughtText
    ldax d
    ora a
    jz NotThere
    mov c,b
    call Commands::Compare
    ldax d
    rz
    inx d
    jmp Search

    ;; Goes past the group's 0.
    ;; Also: COP1 (SCS76)
    NotThere:
    inr a
    inx d
    ret
.endproc

;; Finds the operation in <Word>, moves <Location> past what it assembles to and, in the second pass, goes on to the
;; routine that assembles it.
;; Also: OPCD (SCS76)
.proc Find
    lxi h,Word
    shld SoughtText
    lxi d,Table
    mvi b,4
    call Search
    jz PseudoOperation
    dcr b
    call Search
    jz WithoutOperand
    inr b
    call Search

    ;; Takes an instruction without an operand.
    ;; In: A = the instruction, zero = set if it is one
    ;; Also: OP1 (SCS76)
    WithoutOperand:
    lxi h,Instructions::Plain

    ;; Takes an instruction of one byte.
    ;; In: A = the instruction, HL = the routine, zero = set if it is one
    ;; Also: OP2 (SCS76)
    OneByte:
    mvi c,1
    jz CheckLength

    ;; Looks in the next group.
    ;; Also: OPC2 (SCS76)
    WithOperand:
    call Search
    lxi h,Instructions::ByPointer
    jz OneByte
    call Search
    lxi h,Instructions::Pair
    jz OneByte
    dcr b
    call Search
    lxi h,Instructions::Register
    jz OneByte

    ;; Looks for one of two bytes.
    ;; Also: OPC3 (SCS76)
    TwoBytes:
    call Search
    lxi h,Instructions::Immediate
    mvi c,2
    jz CheckLength

    ; Then one of three.
    inr b
    call Search
    jz WithAddress

    ; Then a jump, a call or a return with a condition.
    call FindCondition
    jnz UnknownOperation
    adi RETURN_NOT_ZERO
    mov d,a
    mvi b,3
    lda Word
    mov c,a
    cpi 'R'
    mov a,d
    jz WithoutOperand
    mov a,c
    inr d
    inr d
    cpi 'J'
    jz Conditional
    cpi 'C'
    jnz UnknownOperation
    inr d
    inr d

    ;; Takes the jump or call.
    ;; In: D = the instruction
    ;; Also: OPAD (SCS76)
    Conditional:
    mov a,d

    ;; Takes an instruction with an address.
    ;; In: A = the instruction
    ;; Also: OP4 (SCS76)
    WithAddress:
    lxi h,Instructions::Address

    ;; Takes an instruction of three bytes. A wrong label in the first pass comes here too, for its three bytes.
    ;; In: A = the instruction, HL = the routine
    ;; Also: OP5 (SCS76)
    ThreeBytes:
    mvi c,3

    ;; Checks that the name ends where the table's does.
    ;; In: A = the instruction, HL = the routine, B = the name's length, C = the bytes it assembles to
    ;; Also: OCNT (SCS76)
    CheckLength:
    sta Opcode
    mvi a,<Word
    add b
    mov e,a
    mvi a,>Word
    aci 0
    mov d,a
    ldax d
    ora a
    jnz UnknownOperation
    ; Falls into Advance.
.endproc

;; RNZ, the first of the instructions with a condition. JNZ is 2 above it, and CNZ 4.
RETURN_NOT_ZERO = $C0

;; Moves <Location> on, and in the second pass goes to a routine.
.proc Advance
    ;; Goes to the routine in the second pass.
    ;; In: C = the bytes, HL = the routine
    ByPass:
    lda Pass

    ;; Goes to it only if A isn't 0.
    ;; In: C = the bytes, HL = the routine, A = 0 to return instead
    ;; Also: OCN1 (SCS76)
    ByFlag:
    mvi b,0
    xchg

    ;; Moves on by a word.
    ;; In: BC = the bytes, DE = the routine, A = 0 to return instead
    ;; Also: OCN2 (SCS76)
    ByCount:
    lhld Location
    dad b
    shld Location
    ora a
    rz
    lda Opcode
    xchg
    pchl
.endproc

;; Takes an operation that isn't one as three bytes, room to correct it in.
;; Also: OERR (SCS76)
.proc UnknownOperation
    lxi h,Errors::WrongOperation
    mvi c,3
    jmp Advance
.endproc

;; Takes a pseudo-operation.
;; Also: PSEU (SCS76)
.proc PseudoOperation
    lxi h,Word + 4
    mov a,m
    ora a
    jnz UnknownOperation
    lda Pass
    ora a
    jz Assembler::FirstPseudoOperation
    jmp Assembler::SecondPseudoOperation
.endproc

.endscope
