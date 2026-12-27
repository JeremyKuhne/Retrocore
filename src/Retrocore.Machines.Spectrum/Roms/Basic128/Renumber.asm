; retrocore: style=strict

;; The menu's `Renumber`: gives the program's lines new numbers, <FirstNewNumber> and on by <NewNumberStep>.

;; Renumbers the program: first the numbers in its statements, then the lines' own.
;; Out: carry = clear if the number after the last one would be more than 9999, or there is no program, or no room
.proc Renumber
    CALL UseBasicStack
    CALL CountLines                     ; DE = how many lines there are
    LD A,D
    OR E
    JP Z,RenumberOperand::Failed
    LD HL,[NewNumberStep]
    CallBasic Basic48::MultiplyWords
    EX DE,HL
    LD HL,[FirstNewNumber]
    ADD HL,DE
    LD DE,10000
    OR A
    SBC HL,DE
    JP NC,RenumberOperand::Failed

    ; Goes through the program, for the statements with a line's number after them.
    LD HL,[ProgramStart]
    NextLine:
    CallBasic Basic48::FindNext
    INC HL
    INC HL
    LD [RenumberedLine],HL              ; where its length is
    INC HL
    INC HL
    LD [RenumberNext],DE
    NextCharacter:
    LD A,[HL]
    CallBasic Basic48::SkipNumber
    CP Control::ENTER
    JR Z,LineDone
    CALL RenumberOperand
    JR NextCharacter
    LineDone:
    LD DE,[RenumberNext]
    LD HL,[VariablesStart]
    AND A
    SBC HL,DE
    EX DE,HL
    JR NZ,NextLine

    ; Then changes the lines' numbers.
    CALL CountLines
    LD B,D
    LD C,E
    LD DE,0
    LD HL,[ProgramStart]
    NextNumber:
    PUSH BC
    PUSH DE
    PUSH HL
    LD HL,[NewNumberStep]
    CallBasic Basic48::MultiplyWords
    LD DE,[FirstNewNumber]
    ADD HL,DE
    EX DE,HL
    POP HL
    LD [HL],D
    INC HL
    LD [HL],E
    INC HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC HL
    ADD HL,BC
    POP DE
    INC DE
    POP BC
    DEC BC
    LD A,B
    OR C
    JR NZ,NextNumber
    CALL UseEditorStack
    LD [RenumberedLine],BC
    SCF
    RET
.endproc

;; The statements that <RenumberOperand> looks after.
LineNumberTokens:
    .byte Token::LINE, Token::LIST, Token::LLIST, Token::GO_TO, Token::GO_SUB, Token::RESTORE, Token::RUN

;; Changes the number after a statement, if it is one of <LineNumberTokens> and only a number follows, not an
;; expression.
;;
;; Without room this ends <Renumber>: it returns on the editor's stack, to who called that, with carry = clear.
;; In: A = the character; HL = its address
;; Out: HL = the next one's
.proc RenumberOperand
    INC HL
    LD [RenumberPlace],HL
    EX DE,HL
    LD BC,7
    LD HL,LineNumberTokens
    CPIR
    EX DE,HL
    RET NZ
    LD C,0                              ; how many characters there are before the number itself
    NextCharacter:
    LD A,[HL]
    CP ' '
    JR Z,Digit
    CallBasic Basic48::IsNotDigit
    JR NC,Digit
    CP '.'
    JR Z,Digit
    CP Control::NUMBER
    JR Z,HaveNumber
    OR $20                              ; in lower case
    CP 'e'
    JR NZ,NotNumber
    LD A,B
    OR C
    JR NZ,Digit
    NotNumber:
    LD HL,[RenumberPlace]
    RET
    Digit:
    INC BC
    INC HL
    JR NextCharacter
    HaveNumber:
    LD [RenumberGrowth],BC
    PUSH HL
    CallBasic Basic48::SkipNumber
    CALL SkipSpaces::FromThis
    LD A,[HL]
    POP HL
    CP ':'
    JR Z,Only
    CP Control::ENTER
    RET NZ
    Only:
    INC HL
    CallBasic Basic48::PushNumber
    CallBasic Basic48::PopWord
    LD H,B
    LD L,C
    CallBasic Basic48::FindLine
    JR Z,HaveTarget
    LD A,[HL]
    CP $80                              ; the end of the program
    JR NZ,HaveTarget
    LD HL,9999
    JR WithNumber
    HaveTarget:
    LD [RenumberTarget],HL
    CALL CountLines::CountBefore        ; DE = how many lines there are before it
    LD HL,[NewNumberStep]
    CallBasic Basic48::MultiplyWords
    LD DE,[FirstNewNumber]
    ADD HL,DE

    ; Makes the digits, and room for them in place of the old ones.
    WithNumber:
    LD DE,RenumberDigits
    PUSH HL
    CALL PutNumber
    LD E,B                              ; DE = how many digits there are
    INC E
    LD D,0
    PUSH DE
    PUSH HL
    LD L,E
    LD H,0
    LD BC,[RenumberGrowth]
    OR A
    SBC HL,BC
    LD [RenumberGrowth],HL
    JR Z,Copy
    JR C,Shorter
    LD B,H
    LD C,L
    LD HL,[RenumberPlace]
    PUSH HL
    PUSH DE
    LD HL,[CalculatorTop]
    ADD HL,BC
    JR C,NoRoom
    EX DE,HL
    LD HL,ROOM_LEFT
    ADD HL,DE
    JR C,NoRoom
    SBC HL,SP
    CCF
    JR C,NoRoom
    POP DE
    POP HL
    CallBasic Basic48::MakeRoom         ; this is <MakeRoom>
    JR Copy
    NoRoom:
    POP DE
    POP HL
    Failed:
    CALL UseEditorStack
    AND A
    RET
    Shorter:
    DEC BC
    DEC E
    JR NZ,Shorter
    LD HL,[RenumberPlace]
    CallBasic Basic48::Reclaim
    Copy:
    LD DE,[RenumberPlace]
    POP HL
    POP BC
    LDIR
    EX DE,HL
    LD [HL],Control::NUMBER
    POP BC
    INC HL
    PUSH HL
    CallBasic Basic48::PushDigitPushBc
    POP DE
    LD BC,5
    LDIR
    EX DE,HL
    PUSH HL
    LD HL,[RenumberedLine]
    PUSH HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    LD HL,[RenumberGrowth]              ; the line's length changes
    ADD HL,DE
    EX DE,HL
    POP HL
    LD [HL],E
    INC HL
    LD [HL],D
    LD HL,[RenumberNext]
    LD DE,[RenumberGrowth]
    ADD HL,DE
    LD [RenumberNext],HL
    POP HL
    RET
.endproc

;; Counts the program's lines.
;; Out: DE = how many there are
.proc CountLines
    LD HL,[VariablesStart]
    LD [RenumberTarget],HL
    ;; Counts the lines before the one at <RenumberTarget>.
    CountBefore:
    LD HL,[ProgramStart]
    LD DE,[RenumberTarget]
    OR A
    SBC HL,DE
    JR Z,None
    LD HL,[ProgramStart]
    LD BC,0
    Next:
    PUSH BC
    CallBasic Basic48::FindNext
    LD HL,[RenumberTarget]
    AND A
    SBC HL,DE
    JR Z,Done
    EX DE,HL
    POP BC
    INC BC
    JR Next
    Done:
    POP DE
    INC DE
    RET
    None:
    LD DE,0
    RET
.endproc

;; Skips spaces, from the next character on.
;; In: HL = the text
;; Out: HL = the first character that isn't a space; A = the character
.proc SkipSpaces
    INC HL
    ;; Skips spaces, from this character on.
    FromThis:
    LD A,[HL]
    CP ' '
    JR Z,SkipSpaces
    RET
.endproc

;; Makes four digits of a number, with spaces for the zeros at its start.
;; In: HL = the number; DE = the buffer
;; Out: HL = the first digit's place; B = how many digits there are, less 1
.proc PutNumber
    PUSH DE
    LD BC,-1000 & $FFFF
    CALL PutNumberDigit
    LD BC,-100 & $FFFF
    CALL PutNumberDigit
    LD C,-10 & $FF
    CALL PutNumberDigit
    LD A,L
    ADD A,'0'
    LD [DE],A
    INC DE
    LD B,3
    POP HL
    NextZero:
    LD A,[HL]
    CP '0'
    RET NZ
    LD [HL],' '
    INC HL
    DJNZ NextZero
    RET
.endproc

;; Puts one digit.
;; In: HL = the number; BC = the digit's value, less than 0; DE = its place
;; Out: HL = the rest; DE = the next place
.proc PutNumberDigit
    XOR A
    Subtract:
    ADD HL,BC
    INC A
    JR C,Subtract
    SBC HL,BC
    DEC A
    ADD A,'0'
    LD [DE],A
    INC DE
    RET
.endproc
