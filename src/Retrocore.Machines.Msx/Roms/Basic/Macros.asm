; retrocore: style=strict

;; The macro languages of PLAY and DRAW: reading their strings of commands.

;; Runs DRAW's string of commands.
;;
;; PLAY evaluates its strings itself and enters at <NextMacroCommand>.
;;
;; In: HL = the text of the string expression, DE = the table of the commands: for each its letter, with bit 7 set if a
;;   number follows it, and the address of its routine; then 0
;; Out: HL = the text after the expression
;; Errors: Illegal function call for a letter that isn't in the table
.proc RunMacro
    LD [MacroCommands],DE
    CALL EvaluateExpression
    PUSH HL
    LD DE,0
    PUSH DE
    PUSH AF

    ;; X's string starts here, with the rest of the string that has the X on the stack.
    NextText:
    CALL FreeStringOperand
    CALL LoadBcde
    LD B,C
    LD C,D
    LD D,E
    LD A,B
    OR C
    JR Z,EndText
    LD A,D
    OR A
    JR Z,EndText
    PUSH BC
    PUSH DE
    EndText:
    POP AF
    LD [MacroLength],A

    ; The string under this one, if any, goes on.
    POP HL
    LD A,H
    OR L
    JR NZ,GoOn
    LD A,[MacroIsPlay]
    OR A
    JP Z,ReadMacroCharacter::Finish
    JP PlayStatement::EndString
    GoOn:
    LD [MacroText],HL
.endproc

;; Runs the next command, and all after it.
.proc NextMacroCommand
    CALL ReadMacroCharacter
    JR Z,RunMacro::EndText
    ADD A,A
    LD C,A
    LD HL,[MacroCommands]
    CheckLetter:
    LD A,[HL]
    ADD A,A
    CheckTable:
    CALL Z,IllegalFunctionCall
    CP C
    JR Z,Found
    INC HL
    INC HL
    INC HL
    JR CheckLetter
    Found:
    LD BC,NextMacroCommand
    PUSH BC
    LD A,[HL]
    LD C,A
    ADD A,A
    JR NC,Run
    OR A
    RRA
    LD C,A

    ; Read the number.
    PUSH BC
    PUSH HL
    CALL ReadMacroCharacter
    LD DE,1
    JP Z,DefaultNumber
    CALL IsLetter
    JP NC,NoNumber
    CALL ReadMacroNumber::FromCharacter
    SCF
    JR HaveNumber
    NoNumber:
    CALL UnreadMacroCharacter
    DefaultNumber:
    OR A
    HaveNumber:
    POP HL
    POP BC

    ; The routine gets the letter in C, and DE = the number, or 1 with carry clear if none is given.
    Run:
    INC HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    JP [HL]
.endproc

;; Reads a macro's next character, where there must be one.
;; Out: A = the character, in capitals
;; Errors: Illegal function call at the end
.proc ReadRequiredCharacter
    CALL ReadMacroCharacter
    JR Z,NextMacroCommand::CheckTable
    RET
.endproc

;; Reads a macro's next character that isn't a space.
;; Out: A = the character, in capitals, zero = set at the end
;; Keeps: BC, DE, HL
.proc ReadMacroCharacter
    PUSH HL
    NextCharacter:
    LD HL,MacroLength
    LD A,[HL]
    OR A
    JR Z,Finish
    DEC [HL]
    LD HL,[MacroText]
    LD A,[HL]
    INC HL
    LD [MacroText],HL
    CP ' '
    JR Z,NextCharacter
    CP 'a'-1
    JR C,Finish
    SUB 'a'-'A'
    Finish:
    POP HL
    RET
.endproc

;; Goes back a character in the macro.
;; Keeps: A, BC, DE, HL
.proc UnreadMacroCharacter
    PUSH HL
    LD HL,MacroLength
    INC [HL]
    LD HL,[MacroText]
    DEC HL
    LD [MacroText],HL
    POP HL
    RET
.endproc

;; Reads a number, which may have a sign or be `=variable;`.
;; Out: DE = the number, 0 if there are no digits
;; Entry: FromCharacter = has the first character in A
;; Errors: Illegal function call if it is too large, or the macro ends first
.proc ReadMacroNumber
    CALL ReadRequiredCharacter
    FromCharacter:
    CP '='
    JP Z,ReadMacroVariableNumber
    CP '+'
    JR Z,ReadMacroNumber
    CP '-'
    JR NZ,Digits
    LD DE,NegateMacroNumber
    PUSH DE
    JR ReadMacroNumber
    Digits:
    LD DE,0
    NextDigit:
    CP ','
    JR Z,UnreadMacroCharacter
    CP ';'
    RET Z
    CP ':'
    JR NC,UnreadMacroCharacter
    CP '0'
    JR C,UnreadMacroCharacter
    LD HL,0
    LD B,$0A
    AddTimesTen:
    ADD HL,DE
    JR C,ReadMacroVariable::Fail
    DJNZ AddTimesTen
    SUB '0'
    LD E,A
    LD D,0
    ADD HL,DE
    JR C,ReadMacroVariable::Fail
    EX DE,HL
    CALL ReadMacroCharacter
    JR NZ,NextDigit
    RET
.endproc

;; Reads a variable's name, up to a semicolon, and gets the variable.
;; Out: Accumulator, ValueType = its value
;; Errors: Illegal function call
.proc ReadMacroVariable
    CALL ReadRequiredCharacter
    LD DE,LineBuffer
    PUSH DE
    LD B,$28
    CALL IsLetter
    JR C,Fail
    NextCharacter:
    LD [DE],A
    INC DE
    CP ';'
    JR Z,GetValue
    CALL ReadRequiredCharacter
    DJNZ NextCharacter
    Fail:
    CALL IllegalFunctionCall
    GetValue:
    POP HL
    JP LoadVariable
.endproc

;; Reads a number from `=variable;`.
;; Out: DE = the number
;; Errors: Illegal function call, Type mismatch, Overflow
.proc ReadMacroVariableNumber
    CALL ReadMacroVariable
    CALL CintFunction
    EX DE,HL
    RET
.endproc

;; The command X: runs the commands in a string variable, and then goes on.
;; Errors: Illegal function call, Type mismatch, Out of memory
.proc RunMacroVariable
    CALL ReadMacroVariable
    LD A,[MacroLength]
    LD HL,[MacroText]
    EX [SP],HL
    PUSH AF
    LD C,2
    CALL CheckStackRoom
    JP RunMacro::NextText
.endproc

;; Negates DE, as the end of <ReadMacroNumber>.
;; Keeps: BC, HL
.proc NegateMacroNumber
    XOR A
    SUB E
    LD E,A
    SBC A,D
    SUB E
    LD D,A
    RET
.endproc
