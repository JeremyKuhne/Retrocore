; retrocore: style=strict

;; The words that make other words, and what the words that they make do.
;;
;; `:`, `DEFINER`, `COMPILER`, `VARIABLE` and the like are defining words: their code field is <DefiningCode>, and the
;; first cell of their parameter field is the machine code for the words that they make. Before that code, but for
;; that of `VOCABULARY`, are two bytes that lead to the defining word's name, for `LIST` and `EDIT`.
;;
;; A compiling word, such as `IF`, has <CompilingCode>. The first cell of its parameter field is a word without a
;; header, which it puts in the list. Before that word are the number of bytes that it has as operands in the list,
;; and then the way to the compiling word's name.

    Header ":", Decimal

;; `:` ( -- 10 ). Begins a word that is a list of others.
.proc Colon
    .word DefiningCode
    .word ListCode
    Byte Structure::DEFINITION
    StartCompiling:
    .word MachineCode
    LD HL,Flags
    LD A,[HL]
    OR (1<<INCOMPLETE)|(1<<COMPILING)
    LD [HL],A
    JP [IY]
.endproc

    MadeBy ":", Colon

;; Runs a list of words, for the words that `:` made.
;; In: DE = the list
.proc ListCode
    EX DE,HL
    JP Next::AtAddress
.endproc

    Header "CREATE", Colon

;; `CREATE` ( -- ). Makes a word with the name that follows, and nothing in its parameter field.
.proc Create
    .word ListCode
    Byte ' '
    .word Word
    .word CompileName                   ; the name
    .word Zero                          ; the length of the word, which isn't known yet
    .word Comma
    .word Current                       ; the link
    .word Fetch, Dup, Fetch, Comma
    .word Here                          ; it is the vocabulary's newest word now
    .word Swap, Store
    .word Pad                           ; the length of the name
    .word FetchByte, CommaByte
    Number CreatedCode                  ; the code field
    .word Comma, Exit
.endproc

;; ( address -- ). Begins a word: puts a name in the dictionary, in capitals.
.proc CompileName
    .word Code
    Code:
    CALL FinishWord
    RST $18
    LD A,[DE]
    DEC A
    CP NAME_LENGTH
    JR C,LengthIsGood
    RST $20                             ; none, or too long
    .byte ErrorCode::BAD_NAME
    LengthIsGood:
    ADD A,8                             ; the name, of which A has 1 less, and the 7 other bytes of the header
    LD C,A
    LD B,0
    CALL CheckRoom
    LD A,[DE]                           ; only the name for now
    LD C,A
    LD HL,[DictionaryEnd]
    PUSH DE
    CALL MakeRoom
    POP DE
    LD A,[DE]
    LD B,A
    NextCharacter:
    INC DE
    LD A,[DE]
    CALL ToUpper
    LD [HL],A
    INC HL
    DJNZ NextCharacter
    LD [NewestWord],HL                  ; the length field comes next
    DEC HL
    SET 7,[HL]
    JP [IY]
.endproc

;; Writes the length of the newest word into it, if it isn't there.
.proc FinishWord
    BIT INCOMPLETE,[IX+Flags-SystemVariables]
    JR Z,SetLength
    RST $20
    .byte ErrorCode::INCOMPLETE
    SetLength:
    LD HL,[DictionaryEnd]
    LD DE,[NewestWord]
    XOR A
    SBC HL,DE
    EX DE,HL                            ; if <NewestWord> is 0, this writes to address 0, which is ROM
    LD [HL],E
    INC HL
    LD [HL],D
    LD H,A
    LD L,A
    LD [NewestWord],HL
    RET
.endproc

    Header ",", Create

;; `,` ( n -- ). Puts a number into the dictionary.
.proc Comma
    .word ListCode
    .word AllotCell, Here, SubtractTwo, Store, Exit
.endproc

    Header "C,", Comma

;; `C,` ( n -- ). Puts a number's low byte into the dictionary.
.proc CommaByte
    .word ListCode
    Byte 1
    .word Allot, Here, SubtractOne, StoreByte, Exit
.endproc

    Header "ALLOT", CommaByte

;; `ALLOT` ( n -- ). Makes room for n bytes in the dictionary.
.proc Allot
    .word Code
    Code:
    CALL PopToBC
    LD HL,[DictionaryEnd]
    CALL MakeRoom
    JP [IY]
.endproc

;; ( -- ). Makes room for a number in the dictionary.
.proc AllotCell
    .word ListCode
    Byte 2
    .word Allot, Exit
.endproc

;; Stops with an error if the stacks don't leave enough memory.
;; In: BC = the bytes that are wanted
;; Out: HL = <StackEnd> + BC + 30 less SP
;; Keeps: A, BC, DE
.proc CheckRoom
    LD HL,30
    ;; The same with another margin.
    ;; In: BC = the bytes that are wanted; HL = how many have to be free besides
    ;; Out: HL = how far that is from SP, negative
    ;; Keeps: A, BC, DE
    WithMargin:
    PUSH BC
    ADD HL,BC
    LD BC,[StackEnd]
    ADD HL,BC
    POP BC
    JR C,Full
    SBC HL,SP
    RET C
    Full:
    RST $20
    .byte ErrorCode::OUT_OF_MEMORY
.endproc

;; Makes room in the dictionary, or at its end. What comes after it, the data stack too, moves up.
;; In: HL = the address; BC = how many bytes
;; Out: HL = the address
.proc MakeRoom
    EX DE,HL
    LD HL,40
    CALL CheckRoom::WithMargin
    LD HL,[DictionaryEnd]
    ADD HL,BC
    LD [DictionaryEnd],HL
    LD HL,[StackEnd]
    PUSH HL                             ; the stack's end, which was
    ADD HL,BC
    LD [StackEnd],HL
    EX [SP],HL
    PUSH HL
    AND A
    SBC HL,DE
    LD B,H
    LD C,L
    POP HL
    POP DE
    RET Z                               ; nothing is there to move
    DEC HL
    DEC DE
    LDDR
    INC HL
    RET
.endproc

    Header "VARIABLE", Allot

;; `VARIABLE` ( n -- ). Makes a word that gives the address of a number, which is n at first.
.proc Variable
    .word DefiningCode
    .word PushParameterField
    .word Comma, Exit
.endproc

    Header "CONSTANT", Variable

;; `CONSTANT` ( n -- ). Makes a word that gives n.
.proc Constant
    .word DefiningCode
    .word ConstantCode
    .word Comma, Exit
.endproc

    MadeBy "CREATE", Create

;; Puts the parameter field's address on the stack, for the words that `CREATE` made.
;; In: DE = the address
.proc CreatedCode
    JR PushParameterField
.endproc

    MadeBy "VARIABLE", Variable

;; Puts the parameter field's address on the stack, for the words that `VARIABLE` made. After a `CALL` to it, a list of
;; words follows, which goes on with the address: that is what `DOES>` puts there.
;; In: DE = the address
.proc PushParameterField
    RST $10
    JP [IY]
.endproc

    MadeBy "CONSTANT", Constant

;; Puts the parameter field's number on the stack, for the words that `CONSTANT` made.
;; In: DE = the parameter field
.proc ConstantCode
    EX DE,HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    RST $10
    JP [IY]
.endproc

    Header "LITERAL", Constant, RUNS_AT_ONCE

;; `LITERAL` ( n -- ). Compiles a number, so that the word puts it on the stack.
.proc Literal
    .word CompilingCode
    .word PushNumber
    .word Comma, Exit
.endproc

    .byte 2
    .word NO_WORD

;; ( -- n ). Puts the number that follows in the list on the stack.
.proc PushNumber
    .word Code
    Code:
    LD B,1                              ; a cell
    NextCell:
    POP HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    Push:
    INC HL
    PUSH HL
    RST $10
    DJNZ NextCell
    Done:
    JP [IY]
.endproc

    Header "ASCII", Literal, RUNS_AT_ONCE

;; `ASCII` ( -- code ). The code of the first character of the text that follows. Compiled, the word puts it on the
;; stack.
.proc Ascii
    .word ListCode
    Byte ' '
    .word Word, AddOne, FetchByte, MachineCode
    BIT COMPILING,[IX+Flags-SystemVariables]
    JR Z,PushNumber::Done
    CALL Next
    Number PushByte
    .word Comma, CommaByte, Exit
.endproc

    CompiledBy "ASCII", Ascii, 1

;; ( -- n ). Puts the byte that follows in the list on the stack.
.proc PushByte
    .word Code
    Code:
    POP HL
    LD E,[HL]
    LD D,0
    LD B,1
    JR PushNumber::Push                 ; the high byte is 0
.endproc

;; ( float -- ). Compiles a floating point number.
.proc CompileFloat
    .word CompilingCode
    .word PushFloat
    .word Swap, Comma, Comma, Exit
.endproc

    .byte 4
    .word NO_WORD

;; ( -- float ). Puts the floating point number that follows in the list on the stack.
.proc PushFloat
    .word Code
    Code:
    LD B,2                              ; two cells
    JR PushNumber::NextCell
.endproc

    Header "DEFINER", Ascii

;; `DEFINER` ( -- address 12 ). Begins a defining word. What comes before `DOES>` is what the new word does when it
;; makes a word.
.proc Definer
    .word DefiningCode
    .word DefiningCode
    .word Here                          ; the cell for the code, which `DOES>` fills
    Byte Structure::DEFINER
    .word AllotCell
    Jump RepeatJump, Colon::StartCompiling
.endproc

    MadeBy "DEFINER", Definer

;; Makes a word, for the words that `DEFINER` made: with the code whose address is in the first cell, and then as the
;; list after it says.
;; In: DE = the parameter field
.proc DefiningCode
    CALL PushParameterField
    .word Create                        ; the parameter field's address is on the stack
    .word Dup, Fetch, Here
    .word SubtractTwo                   ; the new word's code field
    .word Store
    RunRest:
    .word AddTwo, RunList, Exit
.endproc

;; ( list -- ). Runs a list of words.
.proc RunList
    .word Code
    Code:
    RST $18
    JP ListCode
.endproc

    Header "CALL", Definer

;; `CALL` ( address -- ). Runs machine code, which ends with `JP [IY]`.
.proc CallMachineCode
    .word Code
    Code:
    RST $18
    EX DE,HL
    JP [HL]
.endproc

    Header "DOES>", Compiler, RUNS_AT_ONCE

;; `DOES>` ( address 12 -- 10 ). What follows is what the made words do, with their parameter field's address on the
;; stack.
.proc Does
    .word CompilingCode
    .word EndDefining
    Expect Structure::DEFINER
    .word StartAction

    ; The code for the made words is a `CALL` to <PushParameterField>, with the list after it.
    Byte CALL_CODE
    .word CommaByte
    Number PushParameterField
    .word Comma
    Byte Structure::DEFINITION
    .word Exit
.endproc

;; ( address -- ). Compiles the way back to the name of the word that is made, and puts the address after it in the
;; word's first cell.
.proc StartAction
    .word ListCode
    .word Dup, SubtractTwo, NameStart, Here, Subtract, SubtractOne, Comma
    .word Here                          ; the code's address
    .word Swap, Store, Exit
.endproc

    CompiledBy "DOES>", Does, 5

;; ( -- ). Ends the first part of a defining word, as <Exit> does. Its operands are the five bytes that `DOES>` compiles
;; after it.
.proc EndDefining
    .word Exit::Code
.endproc

    Header "COMPILER", CallMachineCode

;; `COMPILER` ( n -- n address 11 ). Begins a compiling word, with n bytes of operands. What comes before `RUNS>` is
;; what it does when it is compiled, after it has put its word in the list.
.proc Compiler
    .word DefiningCode
    .word CompilingCode
    .word Immediate, Here
    Byte Structure::COMPILER
    .word AllotCell
    Jump RepeatJump, Colon::StartCompiling
.endproc

    MadeBy "COMPILER", Compiler

;; Compiles a word, for the compiling words: the one whose address is in the first cell, and then as the list after it
;; says.
;; In: DE = the parameter field
.proc CompilingCode
    BIT COMPILING,[IX+Flags-SystemVariables]
    JR NZ,Compile
    RST $20
    .byte ErrorCode::NOT_COMPILING
    Compile:
    CALL PushParameterField
    .word Dup                           ; the parameter field's address is on the stack
    .word Fetch, Comma
    Jump RepeatJump, DefiningCode::RunRest
.endproc

    Header "RUNS>", Does, RUNS_AT_ONCE

;; `RUNS>` ( n address 11 -- 10 ). What follows is what the word in the list does, with its operands' address on the
;; stack.
.proc Runs
    .word CompilingCode
    .word EndCompiling
    Expect Structure::COMPILER
    .word Swap
    .word CommaByte                     ; how many bytes of operands
    .word StartAction
    Number OperandCode
    .word Comma
    Byte Structure::DEFINITION
    .word Exit
.endproc

    CompiledBy "RUNS>", Runs, 5

;; ( -- ). Ends the first part of a compiling word, as <Exit> does. Its operands are the five bytes that `RUNS>`
;; compiles after it.
.proc EndCompiling
    .word Exit::Code
.endproc

;; Runs a list with the operands' address on the stack, for the words in a list that a word made by `COMPILER` put
;; there.
;; In: DE = the parameter field
.proc OperandCode
    POP HL                              ; the operands' address
    PUSH DE
    EX DE,HL
    RST $10
    LD B,D
    LD C,E
    POP DE
    PUSH DE
    DEC DE                              ; the code field
    DEC DE
    CALL SkipOperands
    POP DE                              ; the list to run
    PUSH BC                             ; the calling list goes on after the operands
    JP ListCode
.endproc

    Header "IMMEDIATE", Runs

;; `IMMEDIATE` ( -- ). Makes the newest word one that runs while others are compiled.
.proc Immediate
    .word ListCode
    .word Current                       ; the length of its name
    .word Fetch, Fetch, MachineCode
    RST $18
    EX DE,HL
    SET RUNS_AT_ONCE_BIT,[HL]
    JP [IY]
.endproc

    Header "VOCABULARY", Immediate

;; `VOCABULARY` ( -- ). Makes a word that chooses a vocabulary, which is empty but for the words of the current one.
.proc Vocabulary
    .word DefiningCode
    .word SetContext
    .word Current

    ; The newest word is the current vocabulary's own word with no name, whose link is its newest.
    .word Fetch, AddTwo, Comma
    .word Zero                          ; a word with no name, for the vocabularies in this one
    .word CommaByte
    .word Here                          ; the way to the vocabulary that was made before
    Number VocabularyLink
    .word Dup, Fetch, Comma, Store, Exit
.endproc

    Header "DEFINITIONS", Vocabulary

;; `DEFINITIONS` ( -- ). New words go to the vocabulary in which words are looked for.
.proc Definitions
    .word Code
    Code:
    LD HL,[ContextVocabulary]
    LD [CurrentVocabulary],HL
    JP [IY]
.endproc

;; Has words looked for in a vocabulary, for the words that `VOCABULARY` made.
;; In: DE = the vocabulary
.proc SetContext
    LD [ContextVocabulary],DE
    JP [IY]
.endproc
