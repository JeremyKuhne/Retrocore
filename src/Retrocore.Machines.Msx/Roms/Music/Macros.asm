; retrocore: style=strict

;; READING A STRING OF COMMANDS ($65A6-$66F8)
;;
;; This is much as BASIC does it for `PLAY` and `DRAW`. A variable is copied up to its semicolon, but after a type
;; character only one more character is.

;; Runs the commands of a string for the command X, and then goes on with the string that has the X.
;; In:    Accumulator = the string's descriptor, the stack has the rest of the string that has the X
.proc RunMacro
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

    ; A string without text is over at once.
    PUSH BC
    PUSH DE
    EndText:
    POP AF
    LD [MacroLength],A

    ; Take what is on the stack: the string just put there, or, at the end of one, the string under it, if any.
    POP HL
    LD A,H
    OR L
    JP Z,PlayFmStatement::EndString
    LD [MacroText],HL
.endproc

;; Runs the next command, and all after it.
.proc NextMacroCommand
    CALL ReadMacroCharacter
    JR Z,RunMacro::EndText
    LD HL,[MacroCommands]

    ; The letters A to G all use the first entry of the table, for the notes or the drums.
    CP 'A'
    JR C,Other
    CP 'H'
    JR C,HaveCommand
    Other:
    ADD A,A
    LD C,A
    CheckLetter:
    LD A,[HL]
    ADD A,A
    CheckTable:
    CALL Z,InternalError::IllegalFunctionCall
    CP C
    JR Z,Found
    INC HL
    INC HL
    INC HL
    JR CheckLetter
    Found:
    LD A,[HL]
    HaveCommand:
    LD BC,NextMacroCommand
    PUSH BC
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
    CALL HasNumber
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
;; Out:   A = the character, in capitals
;; Errors: Illegal function call at the end
.proc ReadRequiredCharacter
    CALL ReadMacroCharacter
    JR Z,NextMacroCommand::CheckTable
    RET
.endproc

;; Reads a macro's next character that isn't a space.
;; Out:   A = the character, in capitals, zero = set at the end
;; Keeps: BC, DE, HL
.proc ReadMacroCharacter
    PUSH HL
    NextCharacter:
    LD HL,MacroLength
    LD A,[HL]
    OR A
    JR Z,UnreadMacroCharacter::Done
    DEC [HL]
    LD HL,[MacroText]
    LD A,[HL]
    INC HL
    LD [MacroText],HL
    CP ' '
    JR Z,NextCharacter
    POP HL
    CALL ToCapital
    SCF                                 ; zero is clear now, even for a character 0
    ADC A,A
    RRA
    RET
.endproc

;; Makes a letter a capital.
;; In:    A = the character
;; Out:   A = the character
;; Keeps: BC, DE, HL
.proc ToCapital
    CP 'a'
    RET C
    CP 'z' + 1
    RET NC
    SUB 'a' - 'A'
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
    Done:
    POP HL
    RET
.endproc

;; Reads a number, which may have a sign or be `=variable;`.
;; Out:   DE = the number, 0 if there are no digits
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
    CP '9' + 1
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

;; Asks whether a character is a letter.
;; In:    A = the character
;; Out:   carry = set if not
;; Keeps: A, BC, DE, HL
.proc IsLetter
    CP 'A'
    RET C
    CP 'Z' + 1
    CCF
    RET
.endproc

;; Asks whether a character says a variable's type.
;; In:    A = the character
;; Out:   carry = set if not
;; Keeps: A, BC, DE, HL
.proc IsTypeMark
    CP '%'
    RET Z
    CP '!'
    RET Z
    CP '#'
    RET Z
    CP '$'
    RET Z
    SCF
    RET
.endproc

;; Reads a variable's name, up to a semicolon, and gets the variable.
;; Out:   Accumulator/ValueType = its value
;; Errors: Illegal function call
.proc ReadMacroVariable
    CALL ReadRequiredCharacter
    LD DE,LineBuffer
    PUSH DE
    LD B,40
    CALL IsLetter
    JR C,Fail
    NextCharacter:
    LD [DE],A
    INC DE
    CALL IsTypeMark
    JR C,NotType

    ; After a type the name ends. The next character, which should be the semicolon, is copied
    ; unchecked, and a semicolon put after it.
    CALL ReadRequiredCharacter
    LD [DE],A
    INC DE
    LD A,';'
    LD [DE],A
    JR GetValue
    NotType:
    CP ';'
    JR Z,GetValue
    CALL ReadRequiredCharacter
    DJNZ NextCharacter
    Fail:
    CALL InternalError::IllegalFunctionCall
    GetValue:
    POP HL
    JP LoadVariable
.endproc

;; Reads a number from `=variable;`.
;; Out:   DE = the number
;; Errors: Illegal function call, Type mismatch, Overflow
.proc ReadMacroVariableNumber
    CALL ReadMacroVariable
    CALL CALL_CINT_PLACE
    EX DE,HL
    RET
.endproc

;; The command X: runs the commands in a string variable, and then goes on.
;; Errors: Illegal function call, Type mismatch, Out of memory
.proc RunMacroVariable
    CALL ReadMacroVariable
    LD A,[MacroLength]
    OR A
    JP NZ,InternalError::IllegalFunctionCall ; X has to be the last command
    LD HL,[MacroText]
    EX [SP],HL
    PUSH AF
    LD C,2
    CALL CheckStackRoom
    JP RunMacro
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
