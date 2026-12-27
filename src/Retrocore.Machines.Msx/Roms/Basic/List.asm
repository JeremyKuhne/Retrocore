; retrocore: style=strict

; Writing a line out for LIST, and DELETE, RENUM, PEEK, POKE and the errors of types.

;; Expands the crunched line at HL into <LineBuffer>, spelling out its reserved words and constants.
;;
;; At most 255 characters are stored; a longer line is cut short, and gets no ending zero here. <KeepText> says where
;; the line is: bit 0 = inside quotes, bit 1 = in DATA, bit 2 = in a remark, where tokens are characters.
;;
;; In: HL = the line's text, after its link and number
;; Out: LineBuffer = the line, ending in a zero unless it was cut short
;; Also: BUFLIN (GWBAS)
.proc ExpandLine
    LD BC,LineBuffer                    ; BC = where to store
    LD D,$FF                            ; D = room left
    XOR A
    LD [KeepText],A
    JR SameCharacter

    ;; Also: PLOOP (GWBAS)
    NextCharacter:
    INC BC                              ; next place in LineBuffer
    INC HL                              ; next byte of the line
    DEC D
    RET Z                               ; LineBuffer is full

    ;; Also: PLOOP2 (GWBAS)
    SameCharacter:
    LD A,[HL]
    OR A
    LD [BC],A                           ; store it as it is
    RET Z                               ; the zero ends the line
    CP OCTAL_CONSTANT                   ; below it: not a constant
    JR C,RestoreColon::NotConstant
    CP DOUBLE_CONSTANT+1                ; tokens $0B-$1F are embedded constants
    JP C,ExpandConstant
    CP '"'                              ; a quote
    JR NZ,CheckColon
    LD A,[KeepText]
    XOR $01                             ; inside quotes, or out
    LD [KeepText],A
    LD A,'"'
    CheckColon:
    CP ':'
    JR NZ,RestoreColon::NotConstant
    LD A,[KeepText]
    RRA
    JR C,RestoreColon                   ; inside quotes: nothing ends
    RLA
    AND $FD                             ; DATA ends
    LD [KeepText],A
.endproc

;; Goes on with a colon.
.proc RestoreColon
    LD A,':'

    ;; Copies a token as it is inside quotes, DATA or a remark, or expands it; drops the :REM before an apostrophe.
    ;;
    ;; In: A = the byte, HL = at it, BC = where it was stored, D = the room left
    NotConstant:
    OR A
    JP P,ExpandLine::NextCharacter      ; not a token
    LD A,[KeepText]
    RRA
    JR C,KeepToken::KeepByte            ; inside quotes
    RRA
    RRA
    JR NC,CheckListFlags                ; not inside a remark
    LD A,[HL]
    CP TOKEN_APOSTROPHE
    PUSH HL
    PUSH BC
    LD HL,KeepToken                     ; a token inside a remark stays as it is
    PUSH HL
    RET NZ                              ; to KeepToken
    DEC BC                              ; an apostrophe: look back for :REM
    LD A,[BC]
    CP 'M'
    RET NZ
    DEC BC
    LD A,[BC]
    CP 'E'
    RET NZ
    DEC BC
    LD A,[BC]
    CP 'R'
    RET NZ
    DEC BC
    LD A,[BC]
    CP ':'
    RET NZ
    POP AF                              ; :REM is there: drop KeepToken and BC's copy
    POP AF
    POP HL                              ; HL = the token
    INC D                               ; the four characters are room again
    INC D
    INC D
    INC D
    JR CheckListFlags::HaveByte
.endproc

;; Goes on after a token inside a remark, already stored as it is; <KeepToken::KeepByte> does after a byte in quotes or
;; DATA.
.proc KeepToken
    POP BC
    POP HL
    LD A,[HL]                           ; the byte again
    KeepByte:
    JP ExpandLine::NextCharacter
.endproc

;; Notes that a DATA statement has started.
;;
;; Out: A = 0
.proc SetDataFlag
    LD A,[KeepText]
    OR $02                              ; inside DATA
.endproc

;; Sets where <ExpandLine> is in the line.
;;
;; In: A = the bits for <KeepText>
;; Out: A = 0
.proc SetListFlag
    LD [KeepText],A
    XOR A                               ; A = 0
    RET
.endproc

;; Notes that a remark has started.
;;
;; Out: A = 0
.proc SetRemFlag
    LD A,[KeepText]
    OR $04                              ; inside a remark
    JR SetListFlag
.endproc

;; Copies a token inside DATA as it is; otherwise notes DATA and REM and expands it.
.proc CheckListFlags
    RLA
    JR C,KeepToken::KeepByte            ; inside DATA: copied as it is
    LD A,[HL]
    CP TOKEN_DATA
    CALL Z,SetDataFlag
    CP TOKEN_REM
    CALL Z,SetRemFlag
    HaveByte:
    LD A,[HL]

    ;; Also: PLOOPR (GWBAS)
    ReservedWord:
    INC A                               ; $FF prefixes a function's token
    LD A,[HL]
    JR NZ,HaveToken
    INC HL                              ; A = the function's token, without bit 7
    LD A,[HL]
    AND $7F

    ;; Also: NTFNTK (GWBAS)
    HaveToken:
    INC HL                              ; past the token
    CP TOKEN_ELSE
    JR NZ,FindWord
    DEC BC                              ; take back the colon stored before ELSE
    INC D

    ;; Also: BFNTWH (GWBAS)
    FindWord:
    PUSH HL
    PUSH BC
    PUSH DE
    CALL HookListWord
    LD HL,WordsA-1                      ; search the reserved word lists, A to Z, then OperatorCharacters
    LD B,A                              ; B = the token to find
    LD C,'A'-1                          ; C = the list's letter

    ;; Also: RESSR3 (GWBAS)
    NextLetter:
    INC C                               ; the next letter's list

    ;; Also: RESSR1 (GWBAS)
    NextWord:
    INC HL
    LD D,H                              ; DE = the start of this word
    LD E,L

    ;; Also: RESSR2 (GWBAS)
    SkipWord:
    LD A,[HL]
    OR A
    JR Z,NextLetter
    INC HL
    JP P,SkipWord                       ; up to the word's last character, with bit 7 set
    LD A,[HL]                           ; A = the word's token
    CP B
    JR NZ,NextWord
    EX DE,HL                            ; HL = the word, after its first letter

    ;; Also: NOISPA (GWBAS)
    HaveWord:
    LD A,C                              ; A = the word's letter
    POP DE
    POP BC

    ;; Also: NTFNEX (GWBAS)
    CheckOperator:
    CP 'Z'+1                            ; an operator, from OperatorCharacters?
    JR NZ,StoreLetter

    ;; Also: MORPUR (GWBAS)
    NextLetterOfWord:
    LD A,[HL]                           ; the word's next character
    INC HL
    StoreLetter:
    LD E,A

    ;; Also: MORLN1 (GWBAS)
    StoreWordLetter:
    AND $7F
    LD [BC],A
    INC BC
    DEC D
    JP Z,PopAfAndReturn                 ; LineBuffer is full
    OR E                                ; bit 7 marks the word's last character
    JP P,NextLetterOfWord

    ;; Also: NTSPCT (GWBAS)
    WordDone:
    POP HL                              ; back to the line
    JP ExpandLine::SameCharacter
.endproc

;; Expands an embedded constant into <LineBuffer> as text, during <ExpandLine>.
;;
;; <LoadConstant> loads the constant into the <Accumulator>, which <FormatNumber> prints as decimal, <FormatOctal> as
;; octal and <FormatHex> as hex, returning to <CopyConstant> with the text in <NumberBuffer>. A number's type marker (!
;; or #) is added when its text does not show it, and octal and hex constants get &O and &H.
;;
;; In: A = the constant's token, HL = the text at it, BC = the place in <LineBuffer>, D = the room left
;; Out: BC = the place in <LineBuffer> after the constant, D = the room left, HL = the line after it
;; Also: NUMLIN (GWBAS)
.proc ExpandConstant
    DEC HL                              ; GetNextCharacter starts with an INC
    RST $10                             ; scan the constant, setting ConstantText
    PUSH DE
    PUSH BC
    PUSH AF
    CALL LoadConstant                   ; the constant to Accumulator
    POP AF                              ; A = its token
    LD BC,CopyConstant                  ; the printing returns there
    PUSH BC
    CP OCTAL_CONSTANT
    JP Z,FormatOctal
    CP HEX_CONSTANT
    JP Z,FormatHex
    LD HL,[ConstantValue]               ; a line number constant's value
    JP FormatNumber
.endproc

;; Copies the constant's text that <FormatNumber> made into <LineBuffer>, then goes on with the line.
;;
;; In: HL = the number's text, ending in a zero, the stack = the place in <LineBuffer>, the room left
;; Out: BC = the place in <LineBuffer> after the constant, D = the room left, HL = the line after it
;; Also: CONLIN (GWBAS)
.proc CopyConstant
    POP BC                              ; BC = the place in LineBuffer
    POP DE                              ; D = room left
    LD A,[ConstantToken]                ; the constant's token
    LD E,'O'
    CP OCTAL_CONSTANT
    JR Z,StoreRadix
    CP HEX_CONSTANT
    LD E,'H'
    JR NZ,ChooseMarker

    ;; Also: SAVBAS (GWBAS)
    StoreRadix:
    LD A,'&'                            ; &O or &H first
    LD [BC],A
    INC BC
    DEC D
    RET Z
    LD A,E
    LD [BC],A
    INC BC
    DEC D
    RET Z

    ;; Also: NUMSLN (GWBAS)
    ChooseMarker:
    LD A,[ConstantType]                 ; below 4 is an integer, without a marker
    CP 4
    LD E,0
    JR C,HaveMarker
    LD E,'!'                            ; 4 is single precision
    JR Z,HaveMarker
    LD E,'#'                            ; 8 is double

    ;; Also: TYPSET (GWBAS)
    HaveMarker:
    LD A,[HL]
    CP ' '                              ; skip FormatNumber's leading space
    JR NZ,NextCharacter
    INC HL

    ;; Also: NUMSL2 (GWBAS)
    NextCharacter:
    LD A,[HL]
    INC HL
    OR A
    JR Z,AddMarker
    LD [BC],A
    INC BC
    DEC D
    RET Z
    LD A,[ConstantType]
    CP 4
    JR C,NextCharacter
    DEC BC                              ; A = the character just stored
    LD A,[BC]
    INC BC
    JR NZ,CheckExponent
    CP '.'                              ; a single with a point shows it is one
    JR Z,NoMarker

    ;; Also: DBLSCN (GWBAS)
    CheckExponent:
    CP 'D'                              ; an exponent shows the type
    JR Z,NoMarker
    CP 'E'
    JR NZ,NextCharacter

    ;; Also: ZERE (GWBAS)
    NoMarker:
    LD E,0                              ; no marker needed
    JR NextCharacter

    ;; Also: NUMDN (GWBAS)
    AddMarker:
    LD A,E                              ; add the marker, if any
    OR A
    JR Z,Done
    LD [BC],A
    INC BC
    DEC D
    RET Z

    ;; Also: NOD (GWBAS)
    Done:
    LD HL,[ConstantText]                ; the text after the constant
    JP ExpandLine::SameCharacter
.endproc

;; Runs DELETE, removing a range of lines from the program.
;;
;; Prints Ok before it deletes, then returns to <FinishProgramChange>, which fixes the links and clears the variables.
;;
;; In: HL = the text after DELETE
;; Errors: Illegal function call if the range's last line does not exist or comes before its first
;; Also: DELETE (GWBAS)
.proc DeleteStatement
    CALL ReadLineRange                  ; BC = the first line, the last line number stacked
    PUSH BC
    CALL PointersToNumbers              ; line pointers back to numbers
    POP BC
    POP DE                              ; DE = the last line number
    PUSH BC                             ; keep the first line's pointer for FinishProgramChange
    PUSH BC
    CALL FindLine                       ; find the last line
    JR NC,CheckRange
    LD D,H                              ; DE = the line after it
    LD E,L
    EX [SP],HL                          ; stack that, HL = the first line
    PUSH HL
    RST $20                             ; the first must come before it

    ;; Also: FCERRG (GWBAS)
    CheckRange:
    JP NC,IllegalFunctionCall
    LD HL,ReadyMessage                  ; Ok, before the lines go
    .if MODEL < MODEL_NMS8250
    CALL PrintText
    .else
    CALL ShowPrompt
    .endif
    POP BC                              ; BC = the first line
    LD HL,CommandLoop::LineStored       ; FinishProgramChange, when done
    EX [SP],HL                          ; HL = the line after the range
.endproc

;; Removes program text from BC up to HL, moving the rest of the program down.
;;
;; In: BC = the first byte to remove, HL = the first byte to keep
;; Out: HL, VariablesStart = the program's new end
;; Also: DEL (GWBAS)
.proc RemoveText
    EX DE,HL                            ; DE = the first byte to keep
    LD HL,[VariablesStart]              ; move up to the program's end

    ;; Also: MLOOP (GWBAS)
    NextByte:
    LD A,[DE]
    LD [BC],A
    INC BC
    INC DE
    RST $20                             ; at the end?
    JR NZ,NextByte
    LD H,B
    LD L,C
    LD [VariablesStart],HL
    LD [ArraysStart],HL
    LD [ArraysEnd],HL
    RET
.endproc

;; Returns PEEK: the byte at an address.
;;
;; In: Accumulator = the address, -32768 to 65535
;; Out: Accumulator = the byte
.proc PeekFunction
    CALL ConvertToAddress
    LD A,[HL]
    JP ReturnByte                       ; A to Accumulator
.endproc

;; Runs POKE, storing a byte at an address.
;;
;; In: HL = the text after POKE
;; Errors: Syntax error, Overflow, Illegal function call for a value past 255
;; Also: POKE (GWBAS)
.proc PokeStatement
    CALL EvaluateAddress                ; DE = the address
    PUSH DE
    RST $08                             ; CheckNextCharacter
    .byte ','
    CALL EvaluateByte                   ; A = the byte
    POP DE
    LD [DE],A
    RET
.endproc

;; Evaluates the expression at HL as an address from -32768 to 65535.
;;
;; In: HL = the text
;; Out: DE = the address, HL = the text after the expression
;; Also: FRMQNT (GWBAS)
.proc EvaluateAddress
    CALL EvaluateExpression
    PUSH HL
    CALL ConvertToAddress
    EX DE,HL                            ; DE = the address
    POP HL
    RET
.endproc

;; Converts the <Accumulator> to an integer address, taking 32768 to 65535 as the addresses -32768 to -1 stand for.
;;
;; A single or double from 32768 to 65535 has 65536 subtracted before <CintFunction> makes it an integer.
;;
;; In: Accumulator = the number
;; Out: HL = the integer
;; Errors: Overflow outside -32768 to 65535
;; Also: FRQINT (GWBAS)
.proc ConvertToAddress
    LD BC,CintFunction                  ; goes there when done
    PUSH BC
    RST $28                             ; TestValueType
    RET M                               ; an integer already
    CALL HookToInteger
    CALL GetFloatSign
    RET M                               ; negative: for CintFunction as it is
    CALL CsngFunction
    LD BC,$3245                         ; 32768
    LD DE,$8076
    CALL CompareSingle
    RET C                               ; below it: CintFunction as it is
    LD BC,$6545                         ; 65536
    LD DE,$6053
    CALL CompareSingle
    JP NC,OverflowError                 ; 65536 and above
    LD BC,$65C5                         ; -65536
    LD DE,$6053
    JP AddSingle
.endproc

;; Runs RENUM, renumbering the program's lines and the line numbers that refer to them.
;;
;; After RENUM come up to three numbers with commas between them: new, old and the increment. The lines from old (the
;; first line by default) on are numbered from new (10) in steps of the increment (10). First checks that the new
;; numbers fit, below 65530 and not overlapping the lines before old; then converts the references to pointers
;; (<PointersToNumbers::ToPointers>), renumbers, and converts them back to the new numbers
;; (<PointersToNumbers::RestoreNumbers>).
;;
;; In: HL = the text after RENUM, A = its first character, zero = set at the end of the statement
;; Errors: Illegal function call for a zero increment or numbers that don't fit, Syntax error for anything after the
;;   increment
;; Also: RESEQ (GWBAS)
.proc RenumStatement
    LD BC,10                            ; the increment, 10 unless given
    PUSH BC
    LD D,B                              ; DE = old, 0 for the first line
    LD E,B
    JR Z,HaveArguments
    CP ','                              ; no new number?
    JR Z,AfterNew
    PUSH DE
    CALL ReadLineOrDot                  ; DE = new
    LD B,D                              ; BC = new
    LD C,E
    POP DE
    JR Z,HaveArguments

    ;; Also: EATCOM (GWBAS)
    AfterNew:
    RST $08                             ; CheckNextCharacter
    .byte ','
    CALL ReadLineOrDot                  ; DE = old
    JR Z,HaveArguments
    POP AF                              ; drop the default increment
    RST $08                             ; CheckNextCharacter
    .byte ','
    PUSH DE
    CALL ReadLineNumber                 ; DE = the increment
    JP NZ,SyntaxError                   ; it must end the statement
    LD A,D
    OR E
    JP Z,IllegalFunctionCall            ; a zero increment
    EX DE,HL                            ; stack the increment, DE = old
    EX [SP],HL
    EX DE,HL

    ;; Also: RESNN (GWBAS)
    HaveArguments:
    PUSH BC                             ; keep new
    CALL FindLine                       ; BC = the line old
    POP DE                              ; DE = new
    PUSH DE
    PUSH BC
    CALL FindLine                       ; BC = the line numbered new, or the one after
    LD H,B
    LD L,C
    POP DE                              ; DE = the line old
    RST $20                             ; the renumbered lines must not overtake earlier ones
    EX DE,HL
    JP C,IllegalFunctionCall
    POP DE                              ; DE = new
    POP BC                              ; BC = the increment
    POP AF                              ; drop the return to NextStatement
    PUSH HL                             ; keep the first line to renumber
    PUSH DE                             ; and new
    JR CheckLine

    ;; Also: NXTRSC (GWBAS)
    NextNumber:
    ADD HL,BC                           ; the next line's new number
    JP C,IllegalFunctionCall            ; past 65535
    EX DE,HL                            ; DE = the number, HL = the line
    PUSH HL
    LD HL,65529                         ; the largest line number
    RST $20                             ; CompareHlDe
    POP HL
    JP C,IllegalFunctionCall

    ;; Also: NXTRSL (GWBAS)
    CheckLine:
    PUSH DE                             ; keep the number
    LD E,[HL]                           ; DE = the line's link
    INC HL
    LD D,[HL]
    LD A,D
    OR E
    EX DE,HL                            ; HL = the next line
    POP DE                              ; DE = the number
    JR Z,Renumber
    LD A,[HL]                           ; is the next line the last, with a zero link?
    INC HL
    OR [HL]
    DEC HL
    EX DE,HL                            ; HL = the number, DE = the next line
    JR NZ,NextNumber

    ;; Also: RESSD1 (GWBAS)
    Renumber:
    PUSH BC
    CALL PointersToNumbers::ToPointers  ; line numbers in the text to pointers
    POP BC                              ; BC = the increment
    POP DE                              ; DE = new
    POP HL                              ; HL = the first line to renumber

    ;; Also: RESNX1 (GWBAS)
    NextLine:
    PUSH DE                             ; keep the number
    LD E,[HL]                           ; DE = the link
    INC HL
    LD D,[HL]
    LD A,D
    OR E
    JR Z,PointersToNumbers::RestoreNumbers
    EX DE,HL                            ; stack the link, DE = the number
    EX [SP],HL
    EX DE,HL
    INC HL                              ; store the line's new number
    LD [HL],E
    INC HL
    LD [HL],D
    EX DE,HL                            ; the next number
    ADD HL,BC
    EX DE,HL
    POP HL                              ; HL = the next line
    JR NextLine
.endproc

;; Turns the program's line pointers back into line numbers, if it has any.
;;
;; A line number that no line has prints "Undefined line" and stays a number.
;;
;; Entry: ToPointers = turns line numbers into pointers, RestoreNumbers = turns them back, then goes to <ShowReady>
.proc PointersToNumbers
    LD A,[LinesArePointers]
    OR A
    RET Z
    JR ToNumbers

    ;; Also: SCCALL (GWBAS)
    RestoreNumbers:
    LD BC,ShowReady                     ; when done, which drops the number left on the stack
    PUSH BC
    .byte $FE                           ; CP n: skips the next byte
    ToPointers:
    .byte $F6                           ; OR n: with the next byte, A isn't 0

    ;; Also: SCCPTR (GWBAS)
    ToNumbers:
    XOR A
    LD [LinesArePointers],A             ; nonzero while the text has pointers
    LD HL,[ProgramStart]
    DEC HL

    ;; Also: SCNPLN (GWBAS)
    NextLine:
    INC HL                              ; HL = the next line
    LD A,[HL]
    INC HL
    OR [HL]
    RET Z                               ; a zero link ends the program
    INC HL
    LD E,[HL]                           ; DE = the line's number, for the message
    INC HL
    LD D,[HL]

    ;; Also: SCNEXT (GWBAS)
    NextCharacter:
    RST $10                             ; GetNextCharacter

    ;; Also: SCNEX2 (GWBAS)
    CheckToken:
    OR A
    JR Z,NextLine
    LD C,A
    LD A,[LinesArePointers]             ; which way?
    OR A
    LD A,C
    JR Z,PointerToNumber
    CALL HookLinesToPointers
    CP TOKEN_ERROR
    JR NZ,CheckNumber
    RST $10                             ; GetNextCharacter
    CP TOKEN_GOTO                       ; ERROR GOTO
    JR NZ,CheckToken
    RST $10                             ; GetNextCharacter
    CP LINE_NUMBER
    JR NZ,CheckToken
    PUSH DE
    CALL ReadLineNumber::Embedded       ; DE = the line number
    LD A,D
    OR E
    JR NZ,FindTarget
    JR PopLine

    ;; Also: NTERRG (GWBAS)
    CheckNumber:
    CP LINE_NUMBER                      ; a line number
    JR NZ,NextCharacter
    PUSH DE
    CALL ReadLineNumber::Embedded       ; DE = the line number

    ;; Also: CHGPTR (GWBAS)
    FindTarget:
    PUSH HL
    CALL FindLine                       ; find the line
    DEC BC                              ; BC = the zero ending the line before
    LD A,LINE_POINTER
    JR C,ReplaceConstant
    CALL StartNewLine
    LD HL,UndefinedLineMessage
    PUSH DE
    CALL PrintText
    POP HL
    CALL PrintInteger                   ; the missing number
    POP BC
    POP HL                              ; HL = the number of the line it is in
    PUSH HL
    PUSH BC
    CALL PrintInLineNumber              ; " in m"

    ;; Also: SCNPOP (GWBAS)
    PopText:
    POP HL                              ; HL = the text pointer

    ;; Also: SCNEX3 (GWBAS)
    PopLine:
    POP DE                              ; DE = the line's number
    DEC HL

    ;; Also: JSCNXT (GWBAS)
    ToNext:
    JR NextCharacter

    ;; Printed by RENUM for a line number that no line has.
    UndefinedLineMessage:
    .byte "Undefined line ", 0
.endproc

;; Turns the pointer at a scanned token back into its line's number, for <PointersToNumbers::ToNumbers>.
;;
;; In: A = the token, HL = the text at it, DE = the number of the line it is in
;; Also: SCNPT2 (GWBAS)
.proc PointerToNumber
    CP LINE_POINTER                     ; a pointer
    JR NZ,PointersToNumbers::ToNext
    PUSH DE
    CALL ReadLineNumber::Embedded       ; DE = the pointer
    PUSH HL
    EX DE,HL
    INC HL                              ; past the zero and the link
    INC HL
    INC HL
    LD C,[HL]                           ; BC = the line's number
    INC HL
    LD B,[HL]
    LD A,LINE_NUMBER
.endproc

;; Replaces the constant just scanned by the token in A and the value in BC, then goes on scanning at
;; <PointersToNumbers::PopText>.
;;
;; In: A = the token, BC = the value, ConstantText = the text after the constant, the stack = that text, then the
;;   number of the line it is in
;; Also: MAKPTR (GWBAS)
.proc ReplaceConstant
    LD HL,PointersToNumbers::PopText    ; go on scanning after the change
    PUSH HL
    LD HL,[ConstantText]                ; the text after the constant
.endproc

;; Rewrites the three-byte constant before HL as the token in A with the value in BC.
;;
;; In: HL = the text after the constant, A = the token, BC = the value
;; Out: HL = unchanged
;; Keeps: A, BC, DE, HL
;; Also: CONCH2 (GWBAS)
.proc StoreConstant
    PUSH HL
    DEC HL
    LD [HL],B
    DEC HL
    LD [HL],C
    DEC HL
    LD [HL],A
    POP HL
    RET
.endproc

;; Checks that the character at HL is the one after the call, and gets the one after it.
;;
;; In: HL = the text, and the byte after the RST = the character
;; Out: A, carry, zero = as <GetNextCharacter>'s
;; Errors: Syntax error
.proc CheckNextCharacter
    LD A,[HL]
    EX [SP],HL
    CP [HL]
    INC HL
    EX [SP],HL
    JP NZ,SyntaxError
    JP GetNextCharacter
.endproc

;; Sets the flags for the <Accumulator>'s type.
;;
;; Out: A = the type less 3, carry = clear for a double, zero = set for a string,
;;   negative = set for an integer
;; Keeps: BC, DE, HL
.proc TestValueType
    LD A,[ValueType]
    CP 8
    JR NC,TestDouble
    SUB 3                               ; -1 0 1
    OR A
    SCF                                 ; carry: not a double
    RET
.endproc

;; Sets the flags for a double: carry, zero and negative clear.
.proc TestDouble
    SUB 3
    OR A
    RET
.endproc
