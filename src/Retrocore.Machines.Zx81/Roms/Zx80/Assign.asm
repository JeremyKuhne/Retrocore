; retrocore: style=strict

;; Assigning to variables, DIM, and the workspace.
;;
;; A new variable is made in the workspace, behind the byte that ends the variables. When all in front of it is taken
;; out, that byte becomes its first, and there is a new end after it.

;; Assigns a value to the variable at <AssignedVariable>, which it makes if it isn't there.
;; In: BC = the value; Flags = <IS_NUMBER> has its type
;; Out: HL = the address of a number's low byte
;; Errors: Out of memory, Subscript wrong, Variable not found (for an array that isn't there)
.proc Assign
    BIT NO_ERROR,[IY]
    RET Z
    PUSH BC
    LD HL,[AssignedVariable]
    CALL FindVariable                   ; the error No variable is no error here
    LD HL,ErrorNumber
    LD A,[HL]
    CP ErrorCode::BAD_SUBSCRIPT
    JR Z,StrFunction::Drop
    RLA                                 ; carry = set if it is there
    BIT IS_NUMBER,[IY+Flags-ErrorNumber]
    JR C,Exists
    LD [HL],ErrorCode::OK
    JR Z,NewString
    LD HL,[AssignedVariable]            ; the name in the text
    LD BC,2

    ; BC = the letters, 2 bytes for the value, and one for the end, less the one that is there.
    CountLetters:
    INC BC
    INC HL
    LD A,[HL]
    CALL IsLetterOrDigit
    JR C,CountLetters
    CP Token::OPEN_BRACKET              ; there is no such array
    JR Z,FinishVariable::NoVariable
    RST $30
    JR NC,StrFunction::Drop
    PUSH DE
    LD HL,[AssignedVariable]
    DEC BC
    DEC BC
    DEC BC
    DEC DE                              ; the first letter's place; it goes with all in front of the room
    LD A,B
    OR C
    LD A,VARIABLE_NUMBER^LETTER_BITS
    JR Z,StoreNew                       ; a name of one letter
    LDIR
    LD A,[HL]
    OR LAST_CHARACTER
    LD [DE],A
    LD A,VARIABLE_LONG^LETTER_BITS
    StoreNew:
    POP HL
    CALL FinishVariable
    EX DE,HL
    DEC DE
    StoreValue:
    POP HL                              ; the value
    EX DE,HL
    LD [HL],D
    DEC HL
    LD [HL],E
    RET
    Exists:
    JR NZ,StoreValue
    POP HL                              ; the new text
    CALL NewString::CopyString          ; first the new one, as its text can be in the old one
    LD HL,[Value]                       ; the old one's text
    DEC HL
    CALL FindNext
    JP Reclaim
.endproc

;; Makes a string of the value on the stack.
.proc NewString
    POP HL
    ;; Makes a string.
    ;; In: HL = the text
    ;; Errors: Out of memory
    CopyString:
    LD A,END_OF_STRING
    LD BC,1
    Count:
    CP [HL]
    INC HL
    INC BC
    JR NZ,Count
    PUSH HL                             ; after the end
    RST $30
    EX DE,HL
    POP HL
    RET NC
    LDDR                                ; and a byte more, for the variables' end
    EX DE,HL
    INC HL
    LD A,VARIABLE_STRING^LETTER_BITS
.endproc

;; Makes a new variable, behind the variables' end, one of them.
;; In: HL = the byte after the one that ends the variables, or the first of the room in the workspace; A = the kind,
;; exclusive-or the bits 7 to 5 of a letter
;; Out: HL = the new end
.proc FinishVariable
    EX DE,HL
    LD HL,[AssignedVariable]
    XOR [HL]                            ; the kind and the letter
    EX DE,HL
    PUSH AF
    CALL ReclaimEditLine                ; all from the edited line up to it goes
    POP AF
    DEC HL
    LD [HL],A
    LD HL,[DisplayFile]
    LD [EditLine],HL
    DEC HL
    LD [HL],VARIABLES_END
    RET
    NoVariable:
    POP HL
    RST $08
    .byte ErrorCode::NO_VARIABLE
.endproc

;; The statement DIM: makes an array, with all its elements 0. One with the same name before it stays, and is found
;; first.
;; In: BC = the highest subscript; A = B OR C
;; Errors: Subscript wrong, Out of memory
.proc DimStatement
    AND B
    JP NZ,FindVariable::BadSubscript    ; it is above 255
    PUSH BC
    LD H,B
    LD L,C
    INC HL
    INC HL
    ADD HL,HL                           ; (BC+2)*2 bytes: the elements from 0 on, the subscript and the new end
    LD B,H
    LD C,L
    RST $30
    JP NC,StrFunction::Drop
    DEC HL
    LD D,H
    LD E,L
    DEC DE
    DEC BC
    DEC BC
    LD [HL],0
    LDDR
    POP BC
    LD [HL],C                           ; the highest subscript
    LD A,VARIABLE_ARRAY^LETTER_BITS
    JR FinishVariable
.endproc

;; Goes on with <Restart30>, when there is room: makes it before the last byte of the edited line's area.
;; In: BC = the count of bytes, which is on the stack too
;; Out: carry = set; DE = the first of them; HL = the last; BC = the count
.proc MakeWorkspace
    LD HL,[EditLine]
    PUSH HL
    LD HL,[DisplayFile]
    DEC HL
    CALL MakeRoom
    INC HL
    INC HL
    POP BC
    LD [EditLine],BC                    ; it moved too if the workspace was empty
    POP BC
    EX DE,HL
    INC HL
    SCF
    RET
.endproc

;; Empties the workspace, after each statement.
;; Also: X_TEMP (ZX80MAN)
.proc ClearWorkspace
    LD HL,[DisplayFile]
.endproc

;; Takes the bytes from <EditLine> up to HL out.
;; In: HL = the first byte that stays
;; Out: HL = the place where they were
.proc ReclaimEditLine
    LD DE,[EditLine]
    JP ReclaimUpTo
.endproc

;; Tests a character.
;; In: A = the character
;; Out: carry = set for a letter
;; Keeps: A, BC, DE, HL
.proc IsLetter
    CP 'A'
    JR IsLetterOrDigit::TestEnd
.endproc

;; Tests a character.
;; In: A = the character
;; Out: carry = set for a letter or digit
;; Keeps: A, BC, DE, HL
.proc IsLetterOrDigit
    CP '0'
    TestEnd:
    CCF
    RET NC
    CP 'Z'+1
    RET
.endproc
