; retrocore: style=strict
;; The kinds of instruction that the Self-Contained System's assembler puts together, for Scs1.asm.

;; Routines for the second pass, one for each kind of instruction by its operand. An error in a register puts its letter
;; in the listing, and the instruction is assembled with whatever that leaves.
.scope Instructions

;; Assembles an instruction without an operand.
;; In: A = the instruction
;; Keeps: C, D, E
;; Also: TYP1 (SCS76)
.proc Plain
    call StoreByte
    ret
.endproc

;; Assembles STAX and LDAX, with B or D.
;; Also: TYP2 (SCS76)
.proc ByPointer
    call Operands::EvaluateNext
    cnz Errors::WrongRegister
    mov a,l
    ora a
    jz Pair::InMiddle
    cpi 2
    cnz Errors::WrongRegister
    jmp Pair::InMiddle
.endproc

;; Assembles PUSH, POP, INX, DCX and DAD, with a register pair, which has an even number.
;; Also: TYP3 (SCS76)
.proc Pair
    call Operands::EvaluateNext
    cnz Errors::WrongRegister
    mov a,l
    rrc
    cc Errors::WrongRegister
    ral
    cpi REGISTERS
    cnc Errors::WrongRegister

    ;; Puts a register in bits 3 to 5.
    ;; In: A = the register, DE = the instruction's address
    ;; Also: TY31 (SCS76)
    InMiddle:
    rlc
    ral
    ral

    ;; Puts a register in bits 0 to 2, or what <InMiddle> made of it in its place. MOV M,M would be HLT.
    ;; In: A = the register, DE = the instruction's address
    ;; Also: TY32 (SCS76)
    InLowBits:
    mov b,a
    ldax d
    add b
    cpi HALT
    cz Errors::WrongRegister
    jmp Plain
.endproc

;; Assembles the instructions with a register, and MOV with two, and RST.
;; Also: TYP4 (SCS76)
.proc Register
    call Operands::EvaluateNext
    cnz Errors::WrongRegister
    mov a,l
    cpi REGISTERS
    cnc Errors::WrongRegister
    ldax d
    cpi MOVE
    jz Move

    ; RST has its number in the middle, as INR and DCR have their register. ADD to CMP, which are $80 to $B8, have
    ; theirs in the low bits: less RST's, they are the negative ones.
    cpi RESTART
    mov a,l
    jz Pair::InMiddle
    jm Pair::InLowBits
    jmp Pair::InMiddle

    ;; Puts MOV's first register in, and reads the second.
    ;; Also: TY41 (SCS76)
    Move:
    dad h
    dad h
    dad h
    add l
    stax d
    call Immediate::SkipComma
    call Operands::Evaluate
    cnz Errors::WrongRegister
    mov a,l
    cpi REGISTERS
    cnc Errors::WrongRegister
    jmp Pair::InLowBits
.endproc

;; How many values a register's three bits have.
REGISTERS = 8

;; HLT.
HALT = $76

;; MOV, before its registers are put in.
MOVE = $40

;; RST, before its number is put in.
RESTART = $C7

;; Assembles an instruction with a byte after it.
;; In: A = the instruction
;; Also: TYP5 (SCS76)
.proc Immediate
    cpi MOVE_IMMEDIATE
    cz FirstRegister
    call StoreByte

    ;; Assembles the byte, from -256 to 255.
    ;; Also: TY55 (SCS76)
    Operand:
    call Operands::EvaluateNext

    ; The high byte must be $FF or 0.
    inr a
    cpi 2
    cnc Errors::WrongValue
    mov a,l
    jmp Plain

    ;; Puts the first register of MVI and LXI in, and goes past the comma.
    ;; Out: A = the instruction, E = the same; without a comma A = 0, DE = <Opcode>'s address
    ;; Also: TY56 (SCS76)
    FirstRegister:
    call Operands::EvaluateNext
    cnz Errors::WrongRegister
    mov a,l
    cpi REGISTERS
    cnc Errors::WrongRegister
    dad h
    dad h
    dad h
    ldax d
    add l
    mov e,a

    ;; Goes past the comma.
    ;; Out: A = E, or 0 if there is no comma
    ;; Also: MPNT (SCS76)
    SkipComma:
    lhld LinePointer
    mov a,m
    cpi ','
    inx h
    shld LinePointer
    jnz Errors::Syntax
    mov a,e
    ret
.endproc

;; MVI, before its register is put in.
MOVE_IMMEDIATE = $06

;; Assembles an instruction with a word after it.
;; In: A = the instruction
;; Also: TYP6 (SCS76)
.proc Address
    cpi LOAD_PAIR
    jnz NotPair
    call Immediate::FirstRegister

    ; An odd register is not a pair.
    ani ODD_REGISTER
    cnz Errors::WrongRegister
    mov a,e
    ani <~ODD_REGISTER

    ;; Stores the instruction.
    ;; Also: TY6 (SCS76)
    NotPair:
    call StoreByte

    ;; Assembles the word, the low byte first.
    ;; Also: TYS6 (SCS76)
    Operand:
    call Operands::EvaluateNext
    mov a,l
    mov d,h
    call StoreByte
    mov a,d
    jmp Plain

    ; Nothing comes here.
    ret
.endproc

;; LXI, before its register is put in.
LOAD_PAIR = $01

;; The low bit of the register in bits 3 to 5.
ODD_REGISTER = $08

;; Puts a byte in memory and in the listing.
;; In: A = the byte
;; Keeps: C, D, E
;; Also: ASTO (SCS76)
.proc StoreByte
    lhld ObjectAddress
    mov m,a
    inx h
    shld ObjectAddress
    lhld ListedDigit
    inx h
    call Numbers::StoreHex::At
    shld ListedDigit
    ret
.endproc

.endscope

; The second part of the assembler.
.scope Assembler continued

;; Ends a pass, at END or at the end of the file.
;; Also: EASS (SCS76)
.proc EndPass
    lda Pass
    ora a
    jnz Monitor
    mvi a,1
    jmp Assemble::StartPass
.endproc

;; Moves <LinePointer> to the next character that isn't a space.
;; Out: A = the character, HL = its address, carry = set at the line's end
;; Keeps: B, C, D, E
;; Also: SBLK (SCS76)
.proc SkipSpaces
    lhld LinePointer

    ;; Looks at a character.
    ;; Also: SBL1 (SCS76)
    Look:
    mov a,m
    cpi ' '
    rnz

    ;; Goes past one.
    ;; Also: SBL2 (SCS76)
    Next:
    inx h
    shld LinePointer
    jmp Look
.endproc

.endscope
