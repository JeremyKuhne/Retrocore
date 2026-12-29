; retrocore: style=strict

;; `LIST` and `EDIT`, which make a word's text from its list.
;;
;; <ListLayout> has what the lines need.

    Header "EDIT", Forget

;; `EDIT` ( -- ). Has a word's text changed, and runs it, which makes a new word.
.proc Edit
    .word Code
    Code:
    CALL FindInRam
    SET TO_INPUT,[IX+Flags-SystemVariables]
    JR List::Start
.endproc

    Header "LIST", Edit

;; `LIST` ( -- ). Prints a word's text, and waits for a key after each part.
.proc List
    .word Code
    Code:
    CALL FindInRam
    Start:
    LD A,RETURN
    RST $08
    BIT TO_INPUT,[IX+Flags-SystemVariables]
    PUSH DE
    CALL NZ,ClearInput
    POP BC                              ; BC = the word
    LD A,[BC]
    LD E,A
    INC BC
    LD A,[BC]
    LD D,A
    DEC BC
    CALL Dispatch::ByCode
    Case ListCode, ListWord
    Case CompilingCode, CompilingWord
    Case DefiningCode, WithAction
    .word 0
    RST $20
    .byte ErrorCode::NOT_LISTABLE
    ListWord:
    LD HL,2                             ; the list is after the code field
    JR PrintHeader
    CompilingWord:
    PUSH DE

    ; The number that `COMPILER` took is before the word that it compiles.
    LD HL,2
    ADD HL,BC
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    DEC HL
    DEC HL
    DEC HL
    LD L,[HL]
    LD A,L
    RLCA
    SBC A,A                             ; its sign
    LD H,A
    CALL PrintNumber
    POP DE
    WithAction:
    LD HL,4                             ; and after the first cell
    PrintHeader:
    ADD HL,BC
    PUSH HL
    PUSH BC
    CALL PrintWordName::InLine          ; `:`, `DEFINER` or `COMPILER`
    POP DE
    POP BC
    CALL PrintWordName::InLine          ; the word
    LD [IX+ListLayout+Layout::NEXT_INDENT-SystemVariables],1
    NextPart:
    LD [IX+ListLayout+Layout::LINES_LEFT-SystemVariables],LINES_BEFORE_KEY
    NextLine:
    CALL ListLine
    JR C,PartDone
    DEC [IX+ListLayout+Layout::LINES_LEFT-SystemVariables]
    JP P,NextLine
    PartDone:
    BIT TO_INPUT,[IX+Flags-SystemVariables]
    JR NZ,EditPart
    JR C,Done                           ; the word's end
    LD HL,LastKey
    LD [HL],0
    WaitForKey:
    LD A,[HL]
    AND A
    JR Z,WaitForKey
    CALL CheckBreak
    JR NextPart
    EditPart:
    PUSH AF
    RES TO_INPUT,[IX+Flags-SystemVariables] ; what runs prints on the screen
    PUSH BC
    CALL Next                           ; this runs the corrected text
    .word Retype, Line, MachineCode
    SET TO_INPUT,[IX+Flags-SystemVariables]
    CALL ClearInput
    POP BC
    POP AF
    JR NC,NextPart
    Done:
    RES TO_INPUT,[IX+Flags-SystemVariables]
    JP [IY]
.endproc

;; Prints a line of a word's text: up to five words, or up to a comment, a text or a word that changes how far lines are
;; indented.
;; In: BC = the place in the list
;; Out: BC = the place after the line; carry = set at the end of the list
.proc ListLine
    LD A,[ListLayout+Layout::NEXT_INDENT]
    LD [ListLayout+Layout::INDENT],A
    LD [IX+ListLayout+Layout::WORDS_LEFT-SystemVariables],WORDS_IN_LINE
    NextWord:
    LD A,[BC]
    LD E,A
    INC BC
    LD A,[BC]
    LD D,A
    INC BC
    CALL Dispatch::ByCode
    Case IfJump, Opens
    Case ElseJump, Middle
    Case ThenMark, Closes
    Case BeginMark, Opens
    Case UntilJump, Closes
    Case WhileJump, Middle
    Case RepeatJump, Closes
    Case DoStart, Opens
    Case LoopEnd, Closes
    Case AddLoopEnd, Closes
    Case EndDefining, Middle
    Case EndCompiling, Middle
    Case PushNumber, ListNumber
    Case PushFloat, ListFloat
    Case PushByte, ListAscii
    Case SkipComment, ListComment
    Case PrintText, ListText
    Case Exit, ListEnd
    .word 0
    PrintWord:
    CALL PrintWordName
    WordDone:
    DEC [IX+ListLayout+Layout::WORDS_LEFT-SystemVariables]
    JR NZ,NextWord
    AND A
    RET
    ;; A word after which lines are indented more: `IF`, `BEGIN` or `DO`.
    Opens:
    LD HL,[ListLayout+Layout::NEXT_INDENT]
    LD H,L
    INC L
    JR OnOwnLine
    ;; A word that is indented less than what it is between: `ELSE`, `WHILE`, `DOES>` or `RUNS>`.
    Middle:
    LD HL,[ListLayout+Layout::NEXT_INDENT]
    LD H,L
    DEC H
    JR OnOwnLine
    ;; A word after which lines are indented less, such as `THEN` or `LOOP`.
    Closes:
    LD HL,[ListLayout+Layout::NEXT_INDENT]
    DEC L
    LD H,L
    OnOwnLine:
    LD [ListLayout+Layout::NEXT_INDENT],HL
    LD [IX+ListLayout+Layout::WORDS_LEFT-SystemVariables],1
    DEC [IX+ListLayout+Layout::LINES_LEFT-SystemVariables]
    JR PrintWord
    ListNumber:
    CALL ReadCell
    RST $10
    LD DE,PrintInteger
    PrintNumber:
    CALL Indent
    CALL PrintNumber::RunWord
    JR WordDone
    ListFloat:
    CALL ReadCell
    RST $10
    CALL ReadCell
    RST $10
    LD DE,PrintFloat
    JR PrintNumber
    ListAscii:
    LD A,[BC]
    PUSH AF
    CALL PrintWordName
    POP AF
    RST $08                             ; the character
    LD A,' '
    RST $08
    JR WordDone
    ListEnd:
    CALL PrintInline
    .byte RETURN, ';', RETURN | LAST_CHARACTER
    SCF
    RET
    ListComment:
    LD A,')'
    JR PrintString
    ListText:
    LD A,'"'
    PrintString:
    PUSH AF
    PUSH BC
    CALL PrintWordName
    POP DE                              ; the text
    CALL Type::TypeCounted
    LD B,D                              ; the list goes on after it
    LD C,E
    POP AF
    RST $08                             ; the character that ends it
    AND A
    RET
.endproc

;; Starts a line, if it hasn't been started yet, and indents it.
;; Keeps: BC, DE
.proc Indent
    LD A,[ListLayout+Layout::INDENT]
    AND A
    RET M
    PUSH BC
    LD B,A
    LD A,RETURN
    RST $08
    INC B
    DEC B
    JR Z,Done
    NextSpace:
    LD A,' '
    RST $08
    DJNZ NextSpace
    Done:
    LD [IX+ListLayout+Layout::INDENT-SystemVariables],LINE_STARTED
    POP BC
    RET
.endproc

;; Reads a number from a list.
;; In: BC = the place in the list
;; Out: DE = the number; BC = after it
;; Keeps: HL
.proc ReadCell
    LD A,[BC]
    LD E,A
    INC BC
    LD A,[BC]
    LD D,A
    INC BC
    RET
.endproc

;; Prints a word's name, at the start of a line if there is none yet.
;; In: DE = the word; BC = the place in the list after it
;; Out: BC = the place after its operands, if a compiling word put it there
.proc PrintWordName
    CALL Indent
    ;; Prints a word's name, or that of the compiling or defining word that put the word or code there, and a space.
    ;; In: DE = the word, or a word's code; BC = the place in the list after it
    ;; Out: BC = the place after its operands, if a compiling word put it there
    InLine:
    EX DE,HL
    DEC HL
    LD A,[HL]
    BIT 7,A                             ; the high byte of the way to the name
    JR NZ,ByOther
    CALL GetExtent::FindName
    JR PrintName
    ByOther:
    EX DE,HL
    CALL SkipOperands::WithOperands
    INC DE
    LD A,[DE]
    LD L,A
    INC DE
    LD A,[DE]
    LD H,A
    ADD HL,DE                           ; the way starts at the high byte
    ;; Prints a name, up to the character with bit 7 set, and a space.
    ;; In: HL = the name
    ;; Out: HL = after it
    PrintName:
    LD A,[HL]
    AND LAST_CHARACTER-1
    RST $08
    BIT 7,[HL]
    INC HL
    JR Z,PrintName
    LD A,' '
    RST $08
    RET
.endproc

;; Prints the text after the `CALL`, up to the character with bit 7 set, and a space.
.proc PrintInline
    EX [SP],HL
    CALL PrintWordName::PrintName
    EX [SP],HL
    RET
.endproc

;; Prints a number and a space.
;; In: HL = the number
.proc PrintNumber
    LD DE,PrintInteger
    PUSH DE
    EX DE,HL
    RST $10
    POP DE
    ;; Runs a word from machine code.
    ;; In: DE = the word
    ;; Keeps: BC
    RunWord:
    PUSH BC
    CALL Next::Run
    .word BackToCode
.endproc

;; ( -- ). Returns to the caller of <PrintNumber::RunWord>.
.proc BackToCode
    .word Code
    Code:
    POP BC                              ; the place in the list
    POP BC
    RET
.endproc
