; retrocore: style=strict

;; The variables' words, the inner interpreter, and what takes the typed line apart.
;;
;; A word's header is its name, the address of the length of the name before it, and the length of its own name,
;; <RUNS_AT_ONCE> added for one that also runs while a word is compiled. The code field is next, the address of its
;; machine code, and then the parameter field. The words of the RAM also have a length field, before the link. A word
;; stands for the address of its code field: that is what is in the list of words that a word made by `:` runs.
;;
;; The machine code of a word goes on to the next with `JP [IY]`, which is <Next> after `FAST` and
;; <CheckStack::CheckedNext> after `SLOW`. BC, DE, HL, AF and the other set are free for it.

;; Puts a variable's address on the stack: the code of the words for the variables.
;; In: DE = where its low byte is
.proc PushVariable
    EX DE,HL
    LD E,[HL]
    LD D,0
    LD HL,SystemVariables
    ADD HL,DE
    EX DE,HL
    RST $10
    JP [IY]
.endproc

    Header "HERE", Abort

;; `HERE` ( -- address ). The first address after the dictionary.
.proc Here
    .word Code
    Code:
    LD DE,[DictionaryEnd]
    RST $10
    JP [IY]
.endproc

    Header "CONTEXT", Here

;; `CONTEXT` ( -- address ). The variable with the vocabulary in which words are looked for.
.proc Context
    .word PushVariable
    .byte <ContextVocabulary
.endproc

    Header "CURRENT", Context

;; `CURRENT` ( -- address ). The variable with the vocabulary that new words go to.
.proc Current
    .word PushVariable
    .byte <CurrentVocabulary
.endproc

    Header "BASE", Current

;; `BASE` ( -- address ). The variable with the number base, a byte.
.proc Base
    .word PushVariable
    .byte <NumberBase
.endproc

;; ( -- address ). <Flags>. Nothing uses it.
FlagsWord:
    .word PushVariable
    .byte <Flags

;; ( -- address ). <NewestWord>. It has no name, like the other words here without a header.
.proc Newest
    .word PushVariable
    .byte <NewestWord
.endproc

    Header "PAD", Base

;; `PAD` ( -- address ). The 254 bytes for a program's text.
.proc Pad
    .word ConstantCode
    .word PadStart
.endproc

    Header ";", Pad, RUNS_AT_ONCE

;; `;` ( 10 -- ). Ends a word that `:`, `DEFINER` or `COMPILER` began.
.proc Semicolon
    .word CompilingCode
    .word Exit
    Expect Structure::DEFINITION
    .word MachineCode
    LD HL,Flags
    LD A,[HL]
    AND ~((1<<INCOMPLETE)|(1<<COMPILING)) & $FF
    LD [HL],A
    JP [IY]
.endproc

    CompiledBy ";", Semicolon, 0

;; ( -- ). The end of a list of words: goes on with the word that has the list. `;` puts it there.
.proc Exit
    .word Code
    Code:
    POP HL                              ; the place in the list that ends
.endproc

;; Goes on with the next word of a list, whose address is on the Z80's stack. IY has this routine's address after
;; `FAST`.
.proc Next
    POP HL
    ;; Goes on with a list's next word.
    ;; In: HL = its place in the list
    AtAddress:
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    PUSH HL
    ;; Runs a word. The address on the Z80's stack is the list that goes on after it.
    ;; In: DE = the word
    Run:
    EX DE,HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    EX DE,HL
    JP [HL]                             ; with DE = the parameter field
.endproc

;; ( -- ). Does the checks of `SLOW`.
.proc CheckStack
    .word CheckedNext
    ;; Checks the stacks and BREAK, and goes on with <Next>. IY has this address after `SLOW`.
    CheckedNext:
    LD BC,STACK_GAP-1
    LD DE,[StackEnd]
    LD HL,[DictionaryEnd]
    ADD HL,BC                           ; the last address before the empty stack's end
    SBC HL,DE
    JR C,CheckMemory                    ; no more went off the stack than was on it
    Underflow:
    RST $20
    .byte ErrorCode::STACK_UNDERFLOW
    CheckMemory:
    LD BC,0
    CALL CheckRoom
    CALL CheckBreak
    JR Next
.endproc

;; Stops with an error if BREAK, SHIFT with SPACE, is down.
;; Keeps: BC, DE, HL
.proc CheckBreak
    LD A,SHIFT_ROW
    IN A,[<KeyboardPort]
    RRA
    RET C
    LD A,SPACE_ROW
    IN A,[<KeyboardPort]
    RRA
    RET C
    Stop:
    RST $20
    .byte ErrorCode::BREAK
.endproc

;; Takes lines from the keyboard and runs them, for good.
.proc MainLoop
    CALL Next
    NextLine:
    .word Query, Line, PrintOk
    Jump RepeatJump, NextLine
.endproc

    Header "LINE", Semicolon

;; `LINE` ( -- ). Runs the typed line's words, or compiles them.
.proc Line
    .word ListCode
    NextWord:
    .word CheckStack, FindWord, DupIfNotZero
    Jump IfJump, NotWord
    .word RunOrCompile
    Jump RepeatJump, NextWord
    NotWord:
    .word Number                        ; the word that compiles it, if it is a number
    .word DupIfNotZero
    Jump IfJump, NotNumber
    .word LeaveOrCompile
    Jump RepeatJump, NextWord
    NotNumber:
    .word TextLeft                      ; the length of what is left
    .word ZeroEquals
    Jump IfJump, Unknown
    .word Exit                          ; the line is empty
    Unknown:
    .word Retype
    Jump RepeatJump, NextWord
.endproc

;; ( -- ). Prints OK after a line, unless words are being compiled or after `INVIS`.
.proc PrintOk
    .word Code
    Code:
    LD A,[Flags]
    BIT COMPILING,A
    JR NZ,Done
    BIT INVISIBLE,A
    JR NZ,Done
    CALL PrintInline
    Text " OK "
    LD A,RETURN
    RST $08
    Done:
    JP [IY]
.endproc

;; ( word -- ). Runs a word, or puts it in the list that is compiled, unless it is one that runs then too.
.proc RunOrCompile
    .word Code
    Code:
    RST $18
    DEC DE
    LD A,[DE]                           ; the length of its name
    CPL                                 ; both bits are in the same place
    AND [IX+Flags-SystemVariables]
    AND RUNS_AT_ONCE
    INC DE                              ; DE = the word again
    JR Z,Run
    RST $10
    LD DE,Comma
    Run:
    JP Next::Run
.endproc

;; ( number word -- number ). Leaves the number, or has the word compile it, which takes it: ( number word -- ).
.proc LeaveOrCompile
    .word Code
    Code:
    RST $18
    BIT COMPILING,[IX+Flags-SystemVariables]
    JR NZ,RunOrCompile::Run
    JP [IY]
.endproc

    Header "RETYPE", Query

;; `RETYPE` ( -- ). Has the typed line corrected, with a `?` as its cursor.
.proc Retype
    .word Code
    Code:
    CALL ClearInput::ToFirstLine
    CALL PlaceCursor
    LD [HL],CURSOR_ERROR
    JR Query::WaitForLine
.endproc

    Header "QUERY", Line

;; `QUERY` ( -- ). Waits for a line.
.proc Query
    .word Code
    Code:
    CALL ClearInput
    CALL PlaceCursor
    WaitForLine:
    LD HL,InputState
    SET TAKES_KEYS,[HL]
    RES LINE_DONE,[HL]
    Wait:
    BIT LINE_DONE,[HL]
    JR Z,Wait
    CALL RemoveCursor
    JP [IY]
.endproc

    Header "WORD", Retype

;; `WORD` ( delimiter -- address ). Takes the text up to the delimiter from the typed line to the pad, with its length
;; before it.
.proc Word
    .word Code
    Code:
    RST $18
    LD HL,PadEnd-1
    LD B,PAD_SIZE-1
    ClearPad:
    LD [HL],' '
    DEC HL
    DJNZ ClearPad
    PUSH DE                             ; the delimiter
    EX DE,HL                            ; the pad's address
    RST $10
    POP DE
    CALL FindText
    INC B                               ; longer than 255
    DEC B
    JR Z,HaveLength
    LD BC,$00FF
    HaveLength:
    LD HL,PadStart
    LD [HL],C
    INC HL
    LD A,PAD_SIZE-2
    CP C
    JR NC,Copy
    LD C,A
    Copy:
    INC C                               ; with the delimiter
    PUSH DE
    PUSH BC
    EX DE,HL
    LDIR
    POP BC
    POP DE
    DEC C                               ; without the delimiter, which <RemoveText> counts itself
    CALL RemoveText
    JP [IY]
.endproc

;; Finds the next word of the typed line, up to a space.
;; Out: DE = the text; BC = its length; carry = set if there is none, as <FindText> has it
.proc FindWordText
    LD E,' '
.endproc

;; Finds the next text of the typed line, and drops the logical lines that are done.
;; In: E = the delimiter
;; Out: DE = the text; BC = its length; carry = set if there is none, which has the length 0, or it is longer than 255
.proc FindText
    LD HL,[InputBuffer]
    LD [InputLine],HL
    LD BC,0
    SkipDelimiter:
    INC HL
    LD A,[HL]
    CP E
    JR Z,SkipDelimiter
    AND A
    JR Z,NextLine                       ; the logical line is empty
    PUSH HL
    NextCharacter:
    INC BC
    INC HL
    LD A,[HL]
    AND A
    JR Z,End
    CP E
    JR NZ,NextCharacter
    End:
    POP DE
    XOR A
    CP B
    RET
    NextLine:
    PUSH DE
    CALL FindLineEnd
    JP PO,None                          ; the last logical line is empty too
    LD DE,[InputBuffer]
    CALL RemoveText::FillSpaces
    LD [InputBuffer],HL
    POP DE
    JR FindText
    None:
    EX DE,HL
    POP BC                              ; the delimiter
    LD BC,0
    SCF
    RET
.endproc

;; ( -- length ). The length of the typed line's next word, or 0 at its end.
.proc TextLeft
    .word Code
    Code:
    CALL FindWordText
    LD D,B
    LD E,C
    RST $10
    JP [IY]
.endproc

    Header "VLIST", Word

;; `VLIST` ( -- 0 ). Prints the names of all the words in the vocabulary. The 0 is what `FIND` leaves for a word that
;; isn't there, and the manual doesn't have it.
.proc VList
    .word Code
    Code:
    LD A,RETURN
    RST $08
    LD C,0                              ; 0 for all words
    JR FindWord::Search
.endproc

    Header "FIND", VList

;; `FIND` ( -- word ). Looks for the typed line's next word in the vocabulary. 0 if it isn't there, and then it stays in
;; the line.
.proc FindWord
    .word Code
    Code:
    CALL FindWordText
    JR C,PushZero                       ; there is no text, or it is too long
    Search:
    LD HL,[ContextVocabulary]
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    Check:
    LD A,[HL]
    AND NAME_LENGTH
    JR Z,Skip                           ; a vocabulary's place in the list, which has no name
    XOR C
    JR Z,CompareName
    LD A,C
    AND A
    JR NZ,Skip                          ; another length
    CompareName:
    PUSH DE
    PUSH HL                             ; the length's address
    CALL GetExtent::FindName            ; HL = the name
    OR C
    JR Z,PrintIt                        ; for `VLIST`
    LD B,C
    NextCharacter:
    LD A,[DE]
    CALL ToUpper
    INC DE
    XOR [HL]
    AND LAST_CHARACTER-1
    INC HL
    JR NZ,NextWord
    DJNZ NextCharacter
    POP DE
    INC DE                              ; after the length is the code field
    RST $10
    POP DE                              ; the text in the line
    CALL RemoveText
    JP [IY]
    PrintIt:
    CALL PrintWordName::PrintName
    HALT                                ; a frame's time
    CALL CheckBreak
    NextWord:
    POP HL
    POP DE
    Skip:
    DEC HL
    LD A,[HL]
    DEC HL
    LD L,[HL]
    LD H,A
    OR L
    JR NZ,Check                         ; there is a word before it
    JP PushZero
.endproc

;; `0` ( -- 0 ), without a header. Its code field is the address in the `JP` before <PushZero>.
Zero = * - 2

;; Puts a 0 on the stack.
.proc PushZero
    LD DE,0
    RST $10
    JP [IY]
.endproc

    Header "EXECUTE", FindWord

;; `EXECUTE` ( word -- ). Runs a word.
.proc Execute
    .word Code
    Code:
    RST $18
    JP Next::Run
.endproc

    Header "NUMBER", Execute

;; `NUMBER` ( -- number word ). Takes a number from the typed line, with the word that compiles it: <Literal> for an
;; integer, or <CompileFloat>. If there is none, only a 0 is left.
;;
;; A floating point number is two cells: the six digits of the mantissa, two to a byte and the lowest first, and then a
;; byte with the exponent, <FLOAT_BIAS> for 10 to the power of 0, and the sign in bit 7. The number is 0.dddddd by that
;; power.
.proc Number
    .word Code
    Code:
    CALL FindWordText
    JR C,PushZero                       ; there is no text, or it is too long
    PUSH BC
    PUSH DE
    CALL TakeInteger
    JR NZ,NotInteger
    LD DE,Literal
    JR Finish
    NotInteger:
    RST $18                             ; the integer

    ; Start with 0.0, and take the digits before the point.
    LD DE,0
    RST $10
    LD DE,(FLOAT_BIAS+FLOAT_DIGITS-1)<<8 ; the `.` adds the last 1
    POP BC
    PUSH BC
    LD A,[BC]
    CP '-'
    JR NZ,HaveSign
    LD D,(FLOAT_BIAS+FLOAT_DIGITS-1)|FLOAT_NEGATIVE
    INC BC
    HaveSign:
    RST $10
    LD D,B
    LD E,C
    DEC HL                              ; HL = the mantissa's high byte
    DEC HL
    NextDigit:
    CALL TakeDigit
    INC HL
    INC [HL]                            ; the exponent stays, or is 1 more for a digit without room
    DEC HL
    JR NC,NextDigit
    CP ('.'-'0')&$FF
    JR NZ,NoNumber
    NextFraction:
    CALL TakeDigit
    JR NC,NextFraction
    ADD A,'0'                           ; the character again
    CALL TakeInteger::IsEnd             ; the end of the text
    JR NZ,CheckExponent
    LD E,0                              ; no exponent
    JR HaveExponent
    CheckExponent:
    AND ~$20 & $FF                      ; capitals and small letters
    CP 'E'
    JR NZ,NoNumber
    PUSH HL
    CALL TakeInteger
    RST $18                             ; DE = the exponent
    POP HL
    JR NZ,NoNumber
    HaveExponent:
    CALL Normalize
    JR Z,IsFloat                        ; the number is 0
    INC HL
    LD A,[HL]
    AND ~FLOAT_NEGATIVE & $FF
    ADD A,E
    JP M,NoNumber                       ; above 127, or below 0
    JR Z,NoNumber                       ; only 0 itself has this exponent
    XOR [HL]                            ; the sign stays
    AND ~FLOAT_NEGATIVE & $FF
    XOR [HL]
    LD [HL],A
    IsFloat:
    LD DE,CompileFloat
    Finish:
    RST $10
    POP DE                              ; the text
    POP BC                              ; its length
    CALL RemoveText
    JP [IY]
    NoNumber:
    POP HL                              ; the text and its length
    POP HL
    RST $18                             ; the number
    RST $18
    JP PushZero
.endproc

;; Puts the next digit of the text behind a number's mantissa, unless that has six already.
;; In: DE = the text; HL = the mantissa's high byte
;; Out: DE = after the character; carry = set if it isn't a digit, and then A = its code less that of `0`; HL = the same
;; as before
.proc TakeDigit
    LD A,[DE]
    INC DE
    SUB '0'
    RET C
    CP 10
    CCF
    RET C
    ;; Puts a digit behind the mantissa, which moves up and has its exponent made 1 less.
    ;; In: A = the digit; HL = the mantissa's high byte
    ;; Out: zero = clear if there is no room for it; carry = clear; HL = the same as before
    ;; Keeps: DE
    AddDigit:
    LD C,A
    LD A,[HL]
    AND $F0
    RET NZ
    LD A,C
    ;; Moves the mantissa a digit up.
    ;; In: A = the digit that goes in; HL = the mantissa's high byte
    ;; Out: A = the digit that came out, in its low half; HL = the same as before; zero = set
    ;; Keeps: B, DE
    ShiftIn:
    DEC HL
    DEC HL
    LD C,3
    NextByte:
    RLD
    INC HL
    DEC C
    JR NZ,NextByte
    DEC [HL]                            ; the exponent
    DEC HL
    CP A                                ; zero = set, carry = clear
    RET
.endproc

;; Moves a number's mantissa up until its first digit isn't 0.
;; In: HL = the mantissa's high byte
;; Out: zero = set if the number is 0, and then HL = the exponent
.proc Normalize
    LD B,FLOAT_DIGITS
    NextDigit:
    XOR A
    CALL TakeDigit::AddDigit
    RET NZ                              ; the first digit isn't 0
    DJNZ NextDigit
    INC HL
    LD [HL],B
    RET
.endproc

;; Reads an integer, and puts it on the stack.
;; In: DE = the text
;; Out: zero = set if nothing follows it; DE = its end; A = the character there
.proc TakeInteger
    RST $10
    CALL Next
    .word Dup, FetchByte
    Byte '-'
    .word Equals
    .word Dup                           ; 1 for a sign, which is a character to go past
    .word Negate, ToReturn, Add
    .word SubtractOne                   ; `CONVERT` starts after the address that it gets
    .word Zero, Zero, Rotate, Convert, Rotate, FromReturn, ApplySign, Rotate, Drop
    .word Swap, MachineCode
    RST $18
    LD A,[DE]
    ;; Tells whether a number's text ends.
    ;; In: A = the character after it
    ;; Out: zero = set if it does
    IsEnd:
    CP ' '
    RET Z
    AND A
    RET
.endproc

    Header "CONVERT", Number

;; `CONVERT` ( double address -- double address ). Adds the digits after the address to a number, up to the first
;; character that isn't one.
.proc Convert
    .word ListCode
    NextDigit:
    .word AddOne, Dup, ToReturn, FetchByte, DigitValue
    Jump IfJump, Done
    .word Swap, Base, FetchByte, UnsignedMultiply, Drop, Rotate, Base, FetchByte
    .word UnsignedMultiply, DoubleAdd, FromReturn
    Jump RepeatJump, NextDigit
    Done:
    .word FromReturn                    ; the address, on the return stack
    .word Exit
.endproc

;; ( character -- value 1 | 0 ). A digit's value, if it is one in the number base.
.proc DigitValue
    .word Code
    Code:
    RST $18
    LD A,E
    CALL ToUpper
    ADD A,$100-'0'
    JR NC,Done
    CP 10
    JR C,CheckBase
    ADD A,$100-('A'-'0')
    JR NC,Done
    ADD A,10
    CheckBase:
    CP [IX+NumberBase-SystemVariables]
    JR NC,Done
    LD D,0
    LD E,A
    RST $10
    SCF
    Done:
    JP ZeroEquals::PushCarry            ; carry says whether it is a digit
.endproc

;; Takes a text and the delimiter after it out of the typed line, and prints them, unless `INVIS` was used.
;; In: DE = the text; BC = its length
.proc RemoveText
    LD H,D
    LD L,E
    INC BC
    ADD HL,BC
    PUSH HL
    BIT INVISIBLE,[IX+Flags-SystemVariables]
    CALL Z,Type::TypeText
    CALL FindLineEnd
    POP DE
    AND A
    SBC HL,DE
    LD B,H
    LD C,L
    LD HL,[InputLine]
    INC HL                              ; where the rest goes: to the start of the line
    EX DE,HL
    JR C,CountSpaces                    ; nothing is left, not even the delimiter
    JR Z,FillSpaces
    LDIR
    ;; Puts spaces from an address up to another.
    ;; In: DE = the start; HL = the end
    ;; Out: HL = the end
    FillSpaces:
    AND A
    CountSpaces:
    SBC HL,DE
    EX DE,HL
    NextSpace:
    LD A,D
    OR E
    RET Z
    LD [HL],' '
    INC HL
    DEC DE
    JR NextSpace
.endproc

;; Makes a small letter a capital one.
;; In: A = the character
;; Out: A = the capital letter, or the character without its bit 7
;; Keeps: BC, DE, HL
.proc ToUpper
    AND ~INVERSE & $FF
    CP 'a'
    RET C
    CP 'z'+1
    RET NC
    AND ~$20 & $7F
    RET
.endproc

    Header "VIS", Convert

;; `VIS` ( -- ). Words that are taken from the typed line are printed again, and so is OK.
.proc Visible
    .word Code
    Code:
    RES INVISIBLE,[IX+Flags-SystemVariables]
    JP [IY]
.endproc

    Header "INVIS", Visible

;; `INVIS` ( -- ). They aren't.
.proc Invisible
    .word Code
    Code:
    SET INVISIBLE,[IX+Flags-SystemVariables]
    JP [IY]
.endproc

    Header "FAST", Invisible

;; `FAST` ( -- ). Words run without checks.
.proc Fast
    .word Code
    Code:
    LD IY,Next
    JP [IY]
.endproc

    Header "SLOW", Fast

;; `SLOW` ( -- ). The stacks and BREAK are checked before each word.
.proc Slow
    .word Code
    Code:
    LD IY,CheckStack::CheckedNext
    JP [IY]
.endproc
