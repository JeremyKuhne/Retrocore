; retrocore: style=strict
;; The labels, words and operands that the Self-Contained System's assembler reads, for Scs1.asm.

;; The assembler's operands.
.scope Operands

;; Reads a label and looks it up. A label of one letter that names a register has the register's number, even if
;; the file has a label of that letter.
;; In: A = the label's first character, HL = its address, DE = <Word>, which is clear
;; Out: carry = set if it doesn't start with a letter; otherwise zero = set if it is known, with HL = its value, and if
;;   not, DE = the address after the last label
;; Also: SLAB (SCS76)
.proc FindLabel
    cpi 'A'
    rc
    cpi 'Z' + 1
    cmc
    rc
    call ReadWord
    lxi h,Word
    shld SoughtText
    dcr b
    jnz InTable

    ; One letter may be a register.
    inr b
    lxi d,RegisterNames
    call Opcodes::Search
    jnz InTable
    mov l,a
    mvi h,0
    jmp Known

    ;; Looks in <Labels>.
    ;; Also: SLA1 (SCS76)
    InTable:
    lda LabelCount
    mov b,a
    lxi d,Labels
    ora a
    jz NoLabels
    mvi a,LABEL_LENGTH
    sta TextLength
    call Commands::FindInTable

    ; Its value has the high byte first.
    mov c,h
    mov h,l
    mov l,c

    ;; Clears the carry, and leaves the zero flag.
    ;; Also: SLA2 (SCS76)
    Known:
    stc
    cmc
    ret

    ;; Clears both.
    ;; In: A = 0
    ;; Also: SLA3 (SCS76)
    NoLabels:
    inr a
    ora a
    ret
.endproc

;; One entry of <Operands::RegisterNames>.
;; Parameters:
;;   name = the register's letter
;;   number = its number in an instruction
.macro RegisterName name, number
    .byte name, number
.endmacro

;; The registers. A pair goes by its first letter, and PUSH's PSW and the stack pointer by P and S.
;; Also: RTAB (SCS76)
RegisterNames:
    RegisterName 'A', 7
    RegisterName 'B', 0
    RegisterName 'C', 1
    RegisterName 'D', 2
    RegisterName 'E', 3
    RegisterName 'H', 4
    RegisterName 'L', 5
    RegisterName 'M', 6
    RegisterName 'P', 6
    RegisterName 'S', 6
    .byte 0

;; Copies a word of letters and digits, <LONGEST_WORD> at most. Its first character is copied whatever it is.
;; In: A = the first character, HL = its address, DE = where the word goes
;; Out: B = the characters, A = the character after the last, HL = its address, also in <LinePointer>, DE = the address
;;   after the copy; for the longest word, A = its length, and HL and DE stay at the last character
;; Keeps: C
;; Also: ALPS (SCS76)
.proc ReadWord
    mvi b,0

    ;; Copies a character.
    ;; Also: ALP1 (SCS76)
    NextCharacter:
    stax d
    inr b
    mov a,b
    cpi LONGEST_WORD
    rnc
    inx d
    inx h
    shld LinePointer
    mov a,m
    cpi '0'
    rc
    cpi '9' + 1
    jc NextCharacter
    cpi 'A'
    rc
    cpi 'Z' + 1
    jc NextCharacter
    ret
.endproc

;; Reads the operand after any spaces.
;; Out: HL = its value, A = its high byte, zero = set if that is 0, DE = <Opcode>'s address
;; Also: ASBL (SCS76)
.proc EvaluateNext
    call Assembler::SkipSpaces
    ; Falls into Evaluate.
.endproc

;; Reads the operand at <LinePointer>: terms with + and - between them, up to a space, a comma or the line's end. A term
;; is a number, a label, $ for <Location>, or one or two characters in quotes.
;; Out: HL = its value, A = its high byte, zero = set if that is 0, DE = <Opcode>'s address
;; Also: ASCN (SCS76)
.proc Evaluate
    lxi h,0
    shld OperandValue

    ; This leaves the value's high byte 0 and puts OPERAND_STARTS after it.
    .assert OPERAND_STARTS = 1 .and OperandState = OperandValue + 2, "INR H makes the state that starts an operand."
    inr h
    shld OperandState - 1

    ;; Goes on after a term.
    ;; Also: NXT1 (SCS76)
    AfterTerm:
    lhld LinePointer
    dcx h
    call Commands::ClearWord
    sta Subtracts

    ;; Looks at the next character.
    ;; Also: NXT2 (SCS76)
    NextCharacter:
    inx h
    mov a,m
    cpi ' ' + 1
    jc End
    cpi ','
    jz End
    cpi '+'
    jz Sign
    cpi '-'
    jnz NotSign
    sta Subtracts

    ;; Takes a sign, which may not follow another.
    ;; Also: ASC1 (SCS76)
    Sign:
    lda OperandState
    cpi AFTER_SIGN
    jz Errors::Syntax
    mvi a,AFTER_SIGN
    sta OperandState
    jmp NextCharacter

    ;; Takes a term, which may not follow another.
    ;; Also: ASC2 (SCS76)
    NotSign:
    mov c,a
    lda OperandState
    ora a
    jz Errors::Syntax
    mov a,c
    cpi '$'
    jnz NotLocation
    inx h
    shld LinePointer
    lhld Location
    jmp AddTerm

    ;; Takes characters in quotes, where two quotes together are one character.
    ;; Also: ASC3 (SCS76)
    NotLocation:
    cpi QUOTE
    jnz NotQuote
    lxi d,0
    mvi c,2 + 1

    ;; Takes the next character.
    ;; Also: ASC4 (SCS76)
    NextQuoted:
    inx h
    shld LinePointer
    mov a,m
    cpi RETURN
    jz Errors::Argument
    cpi QUOTE
    jnz Quoted
    inx h
    shld LinePointer
    mov a,m
    cpi QUOTE
    jnz AddTerm::Exchanged

    ;; Puts the character in DE, after the one before.
    ;; Also: SSTR (SCS76)
    Quoted:
    dcr c
    jz Errors::Argument
    mov d,e
    mov e,a
    jmp NextQuoted

    ;; Takes a number.
    ;; Also: ASC5 (SCS76)
    NotQuote:
    cpi '0'
    jc Errors::Argument
    cpi '9' + 1
    jnc AddLabel
    call ReadNumber
    jc Errors::Argument
    ; Falls into AddTerm.
.endproc

;; The character around characters.
QUOTE = $27

;; Adds a term to <OperandValue>, or subtracts it.
;; In: HL = the term
;; Also: AVAL (SCS76)
.proc AddTerm
    xchg

    ;; Adds the term in DE.
    Exchanged:
    lhld OperandValue
    xra a
    sta OperandState
    lda Subtracts
    ora a
    jnz Subtract
    dad d

    ;; Stores the sum, and goes on with the operand.
    ;; Also: ASC7 (SCS76)
    Store:
    shld OperandValue
    jmp Evaluate::AfterTerm

    ;; Subtracts it.
    ;; Also: ASUB (SCS76)
    Subtract:
    mov a,l
    sub e
    mov l,a
    mov a,h
    sbb d
    mov h,a
    jmp Store
.endproc

;; Adds a label's value.
;; In: A = the label's first character, HL = its address, DE = <Word>, which is clear
;; Also: ALAB (SCS76)
.proc AddLabel
    call FindLabel
    jz AddTerm
    jc Errors::Argument
    jmp Errors::UndefinedLabel
.endproc

;; Ends the operand, which must have ended with a term.
;; Also: SEND (SCS76)
.proc End
    lda OperandState
    ora a
    jnz Errors::Syntax
    lhld OperandValue

    ;; Returns a value as the operand's.
    ;; In: HL = the value
    ;; Also: SEN1 (SCS76)
    Return:
    mov a,h
    lxi d,Opcode
    ora a
    ret
.endproc

;; Reads a number: hexadecimal with an H after it, and otherwise decimal, with or without a D.
;; In: A = its first character, HL = its address, DE = <Word>, which is clear
;; Out: HL = the number, carry = set if a digit is wrong
;; Also: NUMS (SCS76)
.proc ReadNumber
    call ReadWord
    dcx d
    ldax d
    lxi b,Word
    cpi 'H'
    jz Hexadecimal
    cpi 'D'
    jnz Decimal
    xra a
    stax d

    ;; Reads the decimal digits.
    ;; Also: NUM1 (SCS76)
    Decimal:
    call Numbers::ReadDecimal
    ret

    ;; Takes the H off, and reads the digits.
    ;; Also: NUM2 (SCS76)
    Hexadecimal:
    xra a
    stax d
    call Numbers::ReadHex
    ret
.endproc

.endscope
