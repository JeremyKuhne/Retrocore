; retrocore: style=strict
;; MBASIC 5.21: LIST, DELETE, PEEK AND POKE, RENUM AND OPTION BASE
;;
;; The program-listing half of Microsoft's BINTRP, GW-BASIC's GWLIST.ASM with the PEEK, POKE, RENUM (RESEQ)
;; and OPTION BASE code that GW-BASIC keeps at the end of GWMAIN.ASM. In order:
;;
;; - <LlistStatement> and <ListStatement> parse a line range (<ReadLineRange>) and print each line of it in
;;   <ListLines>: the line number, then the line expanded by <ExpandLine> into <InputBuffer> and printed by
;;   <PrintExpandedLine>.
;; - <ExpandLine> is the detokenizer. It copies the crunched line into <InputBuffer>, spells out each reserved word by
;;   searching the reserved word lists (<WordsA> on, in Tables.asm) for its token, and turns each embedded constant
;;   back into text through <FormatNumber>, <FormatOctal> or <FormatHex> (<ExpandConstant>). <WorkA> remembers what
;;   was stored last, so a space goes between a word and a name or number, but not between operators. EDIT
;;   (Console.asm) uses it too.
;; - <DeleteStatement> removes a range of lines, printing Ok first, through <RemoveText>, which closes the gap in the
;;   text.
;; - <PeekFunction> and <PokeStatement>, with <EvaluateAddress> and <ConvertToAddress>, which read an address from
;;   -32768 to 65535.
;; - <RenumStatement> renumbers lines (RESEQ), checking the new numbers, then fixes every line number in the program
;;   with <ConvertLinesToPointers>. <ConvertLinesToPointers> and <ConvertLinesToPointers::ToNumbers> convert the
;;   program's line number constants (<LINE_NUMBER>) to pointers (<LINE_POINTER>) and back, and print "Undefined line"
;;   for a reference to a missing line; <RestoreLineNumbers> converts back if pointers exist.
;; - <OptionStatement> sets OPTION BASE 0 or 1, before any array exists.
;; - <PrintToConsole> and <PrintCharacterToConsole> print a message straight to the console, for the math package's
;;   overflow message.
;;
;; Runs at $2084-$2486. The main entry points are <ListStatement>, <LlistStatement>, <DeleteStatement>,
;; <RenumStatement>, <OptionStatement>, <PeekFunction> and <PokeStatement> from the dispatch tables, and <ExpandLine>,
;; <PrintExpandedLine>, <RemoveText>, <ConvertLinesToPointers::ToNumbers>, <RestoreLineNumbers> and <ConvertToAddress>
;; for other modules.

;; Runs LLIST, listing the program to the printer.
;;
;; Sets <PrinterOutput> to send the output to the printer, then lists as LIST does.
;;
;; In:    HL = the text after LLIST, zero = set at the end of the statement
;; Also: ST_LLIST (L2BAS), LLIST (GWBAS)
.proc LlistStatement
    LD A,$01                        ; output goes to the printer
    LD [PrinterOutput],A
.endproc

;; Runs LIST, printing the program or a range of its lines.
;;
;; Throws away <NextStatement>'s return address: LIST ends at <ReadyForCommand>, or at <ShowReady> after the range.
;;
;; In:    HL = the text after LIST, zero = set at the end of the statement
;; Errors: FC error (<CheckProtection>) if the program is protected
;; Also: ST_LIST (L2BAS), LIST (GWBAS)
.proc ListStatement
    POP BC                          ; drop the return to NextStatement
    CALL ReadLineRange              ; BC = the first line, the last line number stacked
    PUSH BC
    CALL CheckProtection            ; not even a listing of a protected program
.endproc

;; Prints the line at the top of the stack, and the lines after it up to the number under it.
;;
;; The stack holds the line to list, then the last line number of the range. Stops at the end of the
;; program (<ReadyForCommand>) or past the range (<ShowReady>), or on Control-C.
;; Also: LIST4 (GWBAS)
.proc ListLines
    LD HL,$FFFF                     ; Control-C must not set up CONT
    LD [CurrentLine],HL
    POP HL                          ; HL = the line
    POP DE                          ; DE = the last line number
    LD C,[HL]                       ; BC = the link to the next line
    INC HL
    LD B,[HL]
    INC HL
    LD A,B                          ; a zero link ends the program
    OR C
    JP Z,ReadyForCommand
    CALL IsOutputToFile             ; unless listing to a file,
    CALL Z,CheckForKey              ; stop at a Control-C
    PUSH BC                         ; keep the link
    LD C,[HL]                       ; BC = the line's number
    INC HL
    LD B,[HL]
    INC HL
    PUSH BC
    EX [SP],HL                      ; HL = the line number, the text pointer stacked
    EX DE,HL                        ; HL = the last line number, DE = this one
    CALL CompareHlDe                ; past the range?
    POP BC                          ; BC = the text pointer
    JP C,ShowReady                  ; past it: done
    EX [SP],HL                      ; stack the last line number, HL = the link
    PUSH HL
    PUSH BC
    EX DE,HL                        ; HL = the line number
    LD [EditLine],HL                ; the current line for EDIT and LIST .
    CALL PrintInteger
    POP HL                          ; HL = the line's text
    LD A,[HL]
    CP $09                          ; a tab after the number needs no space
    JP Z,PrintLine
    LD A,' '
    CALL PrintCharacter
    ;; Also: NOSPAL (GWBAS)
    PrintLine:
    CALL ExpandLine                 ; expand the line into InputBuffer
    LD HL,InputBuffer
    CALL PrintExpandedLine
    CALL PrintNewLine               ; end the line
    JP ListLines
.endproc

;; Prints the zero-terminated text at HL, as a line from <ExpandLine>.
;;
;; A line feed is followed by a carriage return (<PrintWithNewLines>).
;;
;; In:    HL = the text
;; Out:   HL = the zero at its end
;; Also: LISPRT (GWBAS)
.proc PrintExpandedLine
    LD A,[HL]
    OR A
    RET Z
    CALL PrintWithNewLines          ; print it
    INC HL
    JP PrintExpandedLine
.endproc

;; Expands the crunched line at HL into <InputBuffer>, spelling out its reserved words and constants.
;;
;; At most 255 characters are stored; a longer line is cut short. <WorkA> says what was stored last:
;; 0 a special character, 1 part of a name or number, $FF a reserved word. A space is put between a reserved
;; word and a name next to it. A line cut short gets no ending zero here.
;;
;; In:    HL = the line's text, after its link and number
;; Out:   InputBuffer = the line, ending in a zero unless it was cut short
;; Errors: FC error (<CheckProtection>) if the program is protected
;; Also: BUFLIN (GWBAS)
.proc ExpandLine
    LD BC,InputBuffer               ; BC = where to store, InputBuffer
    LD D,$FF                        ; D = room left
    XOR A
    LD [WorkA],A                    ; WorkA = special, no space first
    CALL CheckProtection
    JP SameCharacter
    ;; Also: PLOOP (GWBAS)
    NextCharacter:
    INC BC                          ; next place in InputBuffer
    INC HL                          ; next byte of the line
    DEC D
    RET Z                           ; InputBuffer is full
    ;; Also: PLOOP2 (GWBAS)
    SameCharacter:
    LD A,[HL]
    OR A
    LD [BC],A                       ; store it as it is
    RET Z                           ; the zero ends the line
    CP OCTAL_CONSTANT               ; below OCTAL_CONSTANT: not a constant
    JP C,NotConstant
    CP DOUBLE_CONSTANT+1            ; tokens $0B-$1F are embedded constants
    LD E,A
    JP C,InName
    ;; Also: NTEMBL (GWBAS)
    NotConstant:
    OR A
    JP M,ReservedWord               ; a reserved word's token
    LD E,A                          ; E = the character
    CP '.'                          ; a dot is part of a name
    JP Z,InName
    CALL IsLetterOrDigit            ; a letter or digit?
    JP NC,InName
    XOR A                           ; no: a special character
    JP SetLast
    ;; Also: PRTVAR (GWBAS)
    InName:
    LD A,[WorkA]                    ; what came before?
    OR A
    JP Z,MarkName                   ; a special character: no space
    INC A
    JP NZ,MarkName                  ; a name: no space
    LD A,' '                        ; a reserved word: a space after it
    LD [BC],A
    INC BC
    DEC D
    RET Z
    ;; Also: PLOOPG (GWBAS)
    MarkName:
    LD A,$01                        ; now in a name or number
    ;; Also: PLOOPH (GWBAS)
    SetLast:
    LD [WorkA],A
    LD A,E                          ; A = the character again
    CP $0B
    JP C,Store
    CP $20
    JP C,ExpandConstant             ; an embedded constant: expand it
    ;; Also: PLOOPZ (GWBAS)
    Store:
    LD [BC],A                       ; store it, after any space
    JP NextCharacter
    ;; Also: PLOOPR (GWBAS)
    ReservedWord:
    INC A                           ; $FF prefixes a function's token
    LD A,[HL]
    JP NZ,HaveToken
    INC HL                          ; A = the function's token, without bit 7
    LD A,[HL]
    AND $7F
    ;; Also: NTFNTK (GWBAS)
    HaveToken:
    INC HL                          ; past the token
    CP TOKEN_APOSTROPHE             ; ' is stored as :REM'
    JP NZ,NotApostrophe
    DEC BC                          ; take back the :REM already stored
    DEC BC
    DEC BC
    DEC BC
    INC D
    INC D
    INC D
    INC D
    ;; Also: NTQTTK (GWBAS)
    NotApostrophe:
    CP TOKEN_ELSE                   ; ELSE is stored as :ELSE
    CALL Z,DecrementMantissa::DecrementBc ; take back the colon
    CP TOKEN_WHILE                  ; WHILE may be followed by a + token
    JP NZ,FindWord
    LD A,[HL]
    INC HL
    CP TOKEN_PLUS                   ; the + token: skip it
    LD A,TOKEN_WHILE
    JP Z,FindWord
    DEC HL
    ;; Also: BFNTWH (GWBAS)
    FindWord:
    PUSH HL
    PUSH BC
    PUSH DE
    LD HL,WordsA-1                  ; search the reserved word lists, A to Z, then OperatorCharacters
    LD B,A                          ; B = the token to find
    LD C,'A'-1                      ; C = the list's letter
    ;; Also: RESSR3 (GWBAS)
    NextLetter:
    INC C                           ; the next letter's list
    ;; Also: RESSR1 (GWBAS)
    NextWord:
    INC HL
    LD D,H                          ; DE = the start of this word
    LD E,L
    ;; Also: RESSR2 (GWBAS)
    SkipWord:
    LD A,[HL]
    OR A
    JP Z,NextLetter                 ; the end of this letter's list
    INC HL
    JP P,SkipWord                   ; up to the word's last character, with bit 7 set
    LD A,[HL]                       ; A = the word's token
    CP B
    JP NZ,NextWord
    EX DE,HL                        ; HL = the word, after its first letter
    CP TOKEN_USR                    ; USR and FN take no space after them
    JP Z,HaveWord
    CP TOKEN_FN
    ;; Also: NOISPA (GWBAS)
    HaveWord:
    LD A,C                          ; A = the word's letter
    POP DE
    POP BC
    LD E,A                          ; E = the word's letter
    JP NZ,NotFunction
    LD A,[WorkA]                    ; USR or FN: a space unless an operator came before
    OR A
    LD A,$00                        ; and none after it
    LD [WorkA],A
    JP SpaceBefore
    ;; Also: NTFNEX (GWBAS)
    NotFunction:
    CP 'Z'+1                        ; an operator, from OperatorCharacters?
    JP NZ,NotOperator
    XOR A                           ; no spaces around an operator
    LD [WorkA],A
    JP NextLetterOfWord             ; and it has no letter to store
    ;; Also: NTSPCH (GWBAS)
    NotOperator:
    LD A,[WorkA]                    ; a space unless an operator came before
    OR A
    LD A,$FF                        ; now in a reserved word
    LD [WorkA],A
    ;; Also: MORLNZ (GWBAS)
    SpaceBefore:
    JP Z,FirstLetter
    LD A,' '
    LD [BC],A
    INC BC
    DEC D
    JP Z,PopAfAndReturn             ; InputBuffer is full
    ;; Also: MORLN0 (GWBAS)
    FirstLetter:
    LD A,E                          ; store the word's letter first
    JP StoreWordLetter
    ;; Also: MORPUR (GWBAS)
    NextLetterOfWord:
    LD A,[HL]                       ; the word's next character
    INC HL
    LD E,A
    ;; Also: MORLN1 (GWBAS)
    StoreWordLetter:
    AND $7F
    LD [BC],A
    INC BC
    DEC D
    JP Z,PopAfAndReturn             ; InputBuffer is full
    OR E                            ; bit 7 marks the word's last character
    JP P,NextLetterOfWord
    CP '(' | $80                    ; SPC( and TAB( need no space after them
    JP NZ,WordDone
    XOR A
    LD [WorkA],A
    ;; Also: NTSPCT (GWBAS)
    WordDone:
    POP HL                          ; back to the line
    JP SameCharacter
.endproc

;; Tests whether the character in A is a letter or a digit.
;;
;; In:    A = the character
;; Out:   carry = clear for a letter or digit
;; Also: TSTANM (GWBAS)
.proc IsLetterOrDigit
    CALL IsLetter                   ; a letter?
    RET NC
    CP '0'
    RET C
    CP '9'+1
    CCF                             ; carry clear for a digit
    RET
.endproc

;; Expands an embedded constant into <InputBuffer> as text, during <ExpandLine>.
;;
;; <LoadConstant> loads the constant into FAC, which <FormatNumber> prints as decimal, <FormatOctal> as octal and
;; <FormatHex> as hex, returning to <CopyConstant> with the text in <NumberBuffer>. A number's type marker (! or #) is
;; added when its text does not show it, and octal and hex constants get &O and &H.
;;
;; In:    A = the constant's token, E = A, HL = the token, BC = the place in <InputBuffer>, D = room left
;; Out:   BC = the place in <InputBuffer> after the constant, D = the room left, HL = the line after it
;; Also: NUMLIN (GWBAS)
.proc ExpandConstant
    DEC HL                          ; GetNextCharacter starts with an INC
    CALL GetNextCharacter           ; scan the constant, setting ConstantText
    PUSH DE
    PUSH BC
    PUSH AF
    CALL LoadConstant               ; the constant to FAC
    POP AF                          ; A = its token
    LD BC,CopyConstant              ; the printing returns there
    PUSH BC
    CP OCTAL_CONSTANT
    JP Z,FormatOctal
    CP HEX_CONSTANT
    JP Z,FormatHex
    LD HL,[ConstantLow]             ; a line number constant's value
    JP FormatNumber
.endproc

;; Copies the constant's text that <FormatNumber> made into <InputBuffer>, then goes on with the line.
;;
;; In:    HL = the number's text, ending in a zero, the stack = the place in <InputBuffer>, the room left
;; Out:   BC = the place in <InputBuffer> after the constant, D = the room left, HL = the line after it
;; Also: CONLIN (GWBAS)
.proc CopyConstant
    POP BC                          ; BC = the place in InputBuffer
    POP DE                          ; D = room left
    LD A,[ConstantToken]            ; the constant's token
    LD E,'O'
    CP $0B                          ; octal?
    JP Z,StoreRadix
    CP $0C                          ; hex?
    LD E,'H'
    JP NZ,ChooseMarker
    ;; Also: SAVBAS (GWBAS)
    StoreRadix:
    LD A,'&'                        ; &O or &H first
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
    LD A,[ConstantType]             ; below 4 is an integer, without a marker
    CP $04
    LD E,$00
    JP C,HaveMarker
    LD E,'!'                        ; 4 is single precision
    JP Z,HaveMarker
    LD E,'#'                        ; 8 is double
    ;; Also: TYPSET (GWBAS)
    HaveMarker:
    LD A,[HL]
    CP ' '                          ; skip FormatNumber's leading space
    CALL Z,LoadBcde::IncrementHl
    ;; Also: NUMSL2 (GWBAS)
    NextCharacter:
    LD A,[HL]
    INC HL
    OR A
    JP Z,AddMarker                  ; the end of the number
    LD [BC],A
    INC BC
    DEC D
    RET Z
    LD A,[ConstantType]
    CP $04
    JP C,NextCharacter              ; an integer needs no check
    DEC BC                          ; A = the character just stored
    LD A,[BC]
    INC BC
    JP NZ,CheckExponent             ; a double: only an exponent shows it
    CP '.'                          ; a single with a point shows it is one
    JP Z,NoMarker
    ;; Also: DBLSCN (GWBAS)
    CheckExponent:
    CP 'D'                          ; an exponent shows the type
    JP Z,NoMarker
    CP 'E'
    JP NZ,NextCharacter
    ;; Also: ZERE (GWBAS)
    NoMarker:
    LD E,$00                        ; no marker needed
    JP NextCharacter
    ;; Also: NUMDN (GWBAS)
    AddMarker:
    LD A,E                          ; add the marker, if any
    OR A
    JP Z,Done
    LD [BC],A
    INC BC
    DEC D
    RET Z
    ;; Also: NOD (GWBAS)
    Done:
    LD HL,[ConstantText]            ; the text after the constant
    JP ExpandLine::SameCharacter
.endproc

;; Runs DELETE, removing a range of lines from the program.
;;
;; Prints Ok before it deletes, then returns to <FinishProgramChange>, which fixes the links and clears the variables.
;;
;; In:    HL = the text after DELETE
;; Errors: FC error if the range's last line does not exist or comes before its first
;; Also: ST_DELETE (L2BAS), DELETE (GWBAS)
.proc DeleteStatement
    CALL ReadLineRange              ; BC = the first line, the last line number stacked
    PUSH BC
    CALL RestoreLineNumbers         ; line pointers back to numbers
    POP BC
    POP DE                          ; DE = the last line number
    PUSH BC                         ; keep the first line's pointer for FinishProgramChange
    PUSH BC
    CALL FindLine                   ; find the last line
    JP NC,CheckRange                ; it must exist
    LD D,H                          ; DE = the line after it
    LD E,L
    EX [SP],HL                      ; stack that, HL = the first line
    PUSH HL
    CALL CompareHlDe                ; the first must come before it
    ;; Also: FCERRG (GWBAS)
    CheckRange:
    JP NC,IllegalFunctionCall
    LD HL,ReadyMessage              ; Ok, before the lines go
    CALL PrintText
    POP BC                          ; BC = the first line
    LD HL,FinishProgramChange       ; FinishProgramChange, when done
    EX [SP],HL                      ; HL = the line after the range
.endproc

;; Removes program text from BC up to HL, moving the rest of the program down.
;;
;; In:    BC = the first byte to remove, HL = the first byte to keep
;; Out:   HL, VariablesStart = the program's new end
;; Uses:  A, BC, DE
;; Also: DEL (GWBAS)
.proc RemoveText
    EX DE,HL                        ; DE = the first byte to keep
    LD HL,[VariablesStart]          ; move up to the program's end
    ;; Also: MLOOP (GWBAS)
    NextByte:
    LD A,[DE]
    LD [BC],A
    INC BC
    INC DE
    CALL CompareHlDe                ; at the end?
    JP NZ,NextByte
    LD H,B
    LD L,C
    LD [VariablesStart],HL
    RET
.endproc

;; Runs the PEEK function, giving the byte at an address.
;;
;; In:    FAC = the address, -32768 to 65535
;; Out:   FAC = the byte, as an integer
;; Errors: FC error (<CheckDirectProtection>) in direct mode with a protected program
;; Also: FN_PEEK (L2BAS), PEEK (GWBAS)
.proc PeekFunction
    CALL ConvertToAddress           ; HL = the address
    CALL CheckDirectProtection
    LD A,[HL]
    JP ReturnByte                   ; A to FAC
.endproc

;; Runs POKE, storing a byte at an address.
;;
;; In:    HL = the text after POKE
;; Errors: FC error (<CheckDirectProtection>) in direct mode with a protected program
;; Also: ST_POKE (L2BAS), POKE (GWBAS)
.proc PokeStatement
    CALL EvaluateAddress            ; DE = the address
    PUSH DE
    CALL CheckDirectProtection
    CALL CheckCharacter
    .byte ','
    CALL EvaluateByte               ; A = the byte
    POP DE
    LD [DE],A
    RET
.endproc

;; Evaluates the expression at HL as an address from -32768 to 65535.
;;
;; In:    HL = the text
;; Out:   DE = the address, HL = the text after the expression
;; Also: FRMQNT (GWBAS)
.proc EvaluateAddress
    CALL EvaluateExpression
    PUSH HL
    CALL ConvertToAddress
    EX DE,HL                        ; DE = the address
    POP HL
    RET
.endproc

;; Converts FAC to an integer address, taking 32768 to 65535 as the addresses -32768 to -1 stand for.
;;
;; A single or double from 32768 to 65535 has 65536 subtracted before <CintFunction> makes it an integer.
;;
;; In:    FAC = the number
;; Out:   HL = the integer
;; Errors: OV error outside -32768 to 65535
;; Also: FRQINT (GWBAS)
.proc ConvertToAddress
    LD BC,CintFunction              ; CintFunction when done
    PUSH BC
    CALL TestValueType
    RET M                           ; an integer already
    LD A,[Fac]                      ; FAC's exponent
    CP $90                          ; 32768 to 65535?
    RET NZ
    CALL GetSingleSign
    RET M                           ; negative: CintFunction gives the error, or -32768
    CALL CsngFunction
    LD BC,$9180                     ; -65536
    LD DE,$0000
    JP AddSingle
.endproc

;; Runs RENUM, renumbering the program's lines and the line numbers that refer to them.
;;
;; RENUM [new][,[old][,increment]]: the lines from old (the first line by default) on are numbered from new (10) in
;; steps of increment (10). First checks that the new numbers fit, below 65530 and not overlapping the lines before
;; old; then converts the references to pointers (<ConvertLinesToPointers>), renumbers, and converts them back to the
;; new numbers (<ConvertLinesToPointers::ToNumbers>, through <ShowReady>).
;;
;; In:    HL = the text after RENUM, A = its first character, zero = set at the end of the statement
;; Errors: FC error for a zero increment or numbers that don't fit, SN error for anything after the increment
;; Also: RESEQ (GWBAS)
.proc RenumStatement
    LD BC,$000A                     ; the increment, 10 unless given
    PUSH BC
    LD D,B                          ; DE = old, 0 for the first line
    LD E,B
    JP Z,HaveArguments              ; just RENUM
    CP ','                          ; no new number?
    JP Z,AfterNew
    PUSH DE
    CALL ReadLineOrDot              ; DE = new
    LD B,D                          ; BC = new
    LD C,E
    POP DE
    JP Z,HaveArguments
    ;; Also: EATCOM (GWBAS)
    AfterNew:
    CALL CheckCharacter
    .byte ','
    CALL ReadLineOrDot              ; DE = old
    JP Z,HaveArguments
    POP AF                          ; drop the default increment
    CALL CheckCharacter
    .byte ','
    PUSH DE
    CALL ReadLineNumber             ; DE = the increment
    JP NZ,SyntaxError               ; it must end the statement
    LD A,D
    OR E
    JP Z,IllegalFunctionCall        ; a zero increment
    EX DE,HL                        ; stack the increment, DE = old
    EX [SP],HL
    EX DE,HL
    ;; Also: RESNN (GWBAS)
    HaveArguments:
    PUSH BC                         ; keep new
    CALL FindLine                   ; BC = the line old
    POP DE                          ; DE = new
    PUSH DE
    PUSH BC
    CALL FindLine                   ; BC = the line numbered new, or the one after
    LD H,B
    LD L,C
    POP DE                          ; DE = the line old
    CALL CompareHlDe                ; the renumbered lines must not overtake earlier ones
    EX DE,HL
    JP C,IllegalFunctionCall
    POP DE                          ; DE = new
    POP BC                          ; BC = the increment
    POP AF                          ; drop the return to NextStatement
    PUSH HL                         ; keep the first line to renumber
    PUSH DE                         ; and new
    JP CheckLine
    ;; Also: NXTRSC (GWBAS)
    NextNumber:
    ADD HL,BC                       ; the next line's new number
    JP C,IllegalFunctionCall        ; past 65535
    EX DE,HL                        ; DE = the number, HL = the line
    PUSH HL
    LD HL,$FFF9                     ; 65529, the largest line number
    CALL CompareHlDe
    POP HL
    JP C,IllegalFunctionCall
    ;; Also: NXTRSL (GWBAS)
    CheckLine:
    PUSH DE                         ; keep the number
    LD E,[HL]                       ; DE = the line's link
    INC HL
    LD D,[HL]
    LD A,D
    OR E
    EX DE,HL                        ; HL = the next line
    POP DE                          ; DE = the number
    JP Z,Renumber                   ; the end of the program
    LD A,[HL]                       ; is the next line the last, with a zero link?
    INC HL
    OR [HL]
    DEC HL
    EX DE,HL                        ; HL = the number, DE = the next line
    JP NZ,NextNumber
    ;; Also: RESSD1 (GWBAS)
    Renumber:
    PUSH BC
    CALL ConvertLinesToPointers     ; line numbers in the text to pointers
    POP BC                          ; BC = the increment
    POP DE                          ; DE = new
    POP HL                          ; HL = the first line to renumber
    ;; Also: RESNX1 (GWBAS)
    NextLine:
    PUSH DE                         ; keep the number
    LD E,[HL]                       ; DE = the link
    INC HL
    LD D,[HL]
    LD A,D
    OR E
    JP Z,RestoreNumbers             ; the end of the program
    EX DE,HL                        ; stack the link, DE = the number
    EX [SP],HL
    EX DE,HL
    INC HL                          ; store the line's new number
    LD [HL],E
    INC HL
    LD [HL],D
    EX DE,HL                        ; the next number
    ADD HL,BC
    EX DE,HL
    POP HL                          ; HL = the next line
    JP NextLine
    ;; Also: SCCALL (GWBAS)
    RestoreNumbers:
    LD BC,ShowReady                 ; when done, which drops the number left on the stack
    PUSH BC
    .byte $FE                       ; CP n: skips the OR, to give A = 0: back to numbers
.endproc

;; Converts the line numbers in the program text to pointers to their lines.
;;
;; Prints "Undefined line n in m" for a number with no line, leaving it a number.
;;
;; Out:   LinePointers = nonzero
;; Entry: ToNumbers = converts the pointers back to line numbers, setting <LinePointers> to zero
;; Also: SCCLIN (GWBAS)
.proc ConvertLinesToPointers
    .byte $F6                       ; OR n: A = nonzero, skipping the XOR
    ;; Also: SCCPTR (GWBAS)
    ToNumbers:
    XOR A
    LD [LinePointers],A             ; nonzero while the text has pointers
    LD HL,[ProgramStart]
    DEC HL
    ;; Also: SCNPLN (GWBAS)
    NextLine:
    INC HL                          ; HL = the next line
    LD A,[HL]
    INC HL
    OR [HL]
    RET Z                           ; a zero link ends the program
    INC HL
    LD E,[HL]                       ; DE = the line's number, for the message
    INC HL
    LD D,[HL]
    ;; Also: SCNEXT (GWBAS)
    NextCharacter:
    CALL GetNextCharacter
    ;; Also: SCNEX2 (GWBAS)
    CheckToken:
    OR A
    JP Z,NextLine                   ; the end of the line
    LD C,A
    LD A,[LinePointers]             ; which way?
    OR A
    LD A,C
    JP Z,PointerToNumber            ; pointers to numbers
    CP TOKEN_ERROR                  ; ERROR
    JP NZ,CheckNumber
    CALL GetNextCharacter
    CP TOKEN_GOTO                   ; ERROR GOTO
    JP NZ,CheckToken
    CALL GetNextCharacter
    CP LINE_NUMBER
    JP NZ,CheckToken
    PUSH DE
    CALL ReadLineNumber::TakeConstant ; DE = the line number
    LD A,D
    OR E
    JP NZ,FindTarget
    JP PopLine                      ; ON ERROR GOTO 0 stays a number
    ;; Also: NTERRG (GWBAS)
    CheckNumber:
    CP LINE_NUMBER                  ; LINE_NUMBER: a line number
    JP NZ,NextCharacter
    PUSH DE
    CALL ReadLineNumber::TakeConstant ; DE = the line number
    ;; Also: CHGPTR (GWBAS)
    FindTarget:
    PUSH HL
    CALL FindLine                   ; find the line
    DEC BC                          ; BC = the zero ending the line before
    LD A,LINE_POINTER
    JP C,ReplaceConstant            ; found: make it a pointer
    CALL StartNewLine
    LD HL,UndefinedLineText
    PUSH DE
    CALL PrintText
    POP HL
    CALL PrintInteger               ; the missing number
    POP BC
    POP HL                          ; HL = the number of the line it is in
    PUSH HL
    PUSH BC
    CALL PrintInLineNumber          ; " in m"
    ;; Also: SCNPOP (GWBAS)
    PopText:
    POP HL                          ; HL = the text pointer
    ;; Also: SCNEX3 (GWBAS)
    PopLine:
    POP DE                          ; DE = the line's number
    DEC HL
    ;; Also: JSCNXT (GWBAS)
    ToNext:
    JP NextCharacter
.endproc

;; The message for a line number with no line.
;; Also: LINM (GWBAS)
UndefinedLineText:
    .byte "Undefined line ", 0

;; Turns the pointer at a scanned token back into its line's number, for <ConvertLinesToPointers::ToNumbers>.
;;
;; In:    A = the token, HL = the text at it, DE = the number of the line it is in
;; Also: SCNPT2 (GWBAS)
.proc PointerToNumber
    CP LINE_POINTER                 ; LINE_POINTER: a pointer
    JP NZ,ConvertLinesToPointers::ToNext
    PUSH DE
    CALL ReadLineNumber::TakeConstant ; DE = the pointer
    PUSH HL
    EX DE,HL
    INC HL                          ; past the zero and the link
    INC HL
    INC HL
    LD C,[HL]                       ; BC = the line's number
    INC HL
    LD B,[HL]
    LD A,LINE_NUMBER
.endproc

;; Replaces the constant just scanned by the token in A and the value in BC, then goes on scanning at
;; <ConvertLinesToPointers::PopText>.
;;
;; In:    A = the token, BC = the value, ConstantText = the text after the constant, the stack = that text, then the
;;   number of the line it is in
;; Also: MAKPTR (GWBAS)
.proc ReplaceConstant
    LD HL,ConvertLinesToPointers::PopText ; go on scanning after the change
    PUSH HL
    LD HL,[ConstantText]            ; the text after the constant
.endproc

;; Rewrites the three-byte constant before HL as the token in A with the value in BC.
;;
;; In:    HL = the text after the constant, A = the token, BC = the value
;; Out:   HL = unchanged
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

;; Converts the program's line pointers back to line numbers, if it has any.
;;
;; Out:   LinePointers = zero
;; Also: DEPTR (GWBAS)
.proc RestoreLineNumbers
    LD A,[LinePointers]
    OR A
    RET Z
    JP ConvertLinesToPointers::ToNumbers
.endproc

;; Runs OPTION BASE, making 0 or 1 the arrays' lowest subscript.
;;
;; It can be set only once, and only before any array exists.
;;
;; In:    HL = the text after OPTION
;; Errors: SN error for anything but BASE 0 or BASE 1, DD error if it is set already or an array exists
;; Also: OPTION (GWBAS)
.proc OptionStatement
    CALL CheckCharacter
    .byte 'B'
    CALL CheckCharacter
    .byte 'A'
    CALL CheckCharacter
    .byte 'S'
    CALL CheckCharacter
    .byte 'E'
    LD A,[OptionBaseSet]            ; set once already?
    OR A
    JP NZ,DuplicateDefinitionError
    PUSH HL
    LD HL,[ArraysStart]             ; any arrays?
    EX DE,HL
    LD HL,[ArraysEnd]
    CALL CompareHlDe
    JP NZ,DuplicateDefinitionError
    POP HL
    LD A,[HL]                       ; the base
    SUB '0'
    JP C,SyntaxError
    CP $02
    JP NC,SyntaxError
    LD [OptionBase],A
    INC A
    LD [OptionBaseSet],A            ; OptionBaseSet = nonzero
    CALL GetNextCharacter
    RET
.endproc

;; Prints the zero-terminated message at HL to the console, whatever the output is going to.
;;
;; In:    HL = the message
;; Out:   HL = the zero at its end
;; Also: STRPRN (GWBAS)
.proc PrintToConsole
    LD A,[HL]
    OR A
    RET Z
    CALL PrintCharacterToConsole
    INC HL
    JP PrintToConsole
.endproc

;; Prints the character in A to the console, whatever the output is going to.
;;
;; In:    A = the character
;; Also: CALTTY (GWBAS)
.proc PrintCharacterToConsole
    PUSH AF                         ; the console output routine pops it
    JP PrintOnConsole
.endproc
