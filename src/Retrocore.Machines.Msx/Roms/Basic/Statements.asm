; retrocore: style=strict

;; Runs the next statement: first any ON COM, ON KEY or ON TIME$ trap that is due and BREAK or pause, then the
;; statement after a colon, or the next line.
;;
;; In: HL = the text after the last statement
.proc NextStatement
    CALL HookNewStatement
    LD [SavedStack],SP
    CALL Bios::CheckBreak
    LD A,[EventsWaiting]                ; nonzero: a function key or the clock has an event
    OR A
    CALL NZ,RunWaitingTrap              ; serve them
    AfterEvents:
    EI
    LD [SavedText],HL                   ; where CONT and errors find the statement
    LD A,[HL]
    CP ':'                              ; a colon: another statement on this line
    JR Z,ExecuteStatement
    OR A
    JP NZ,SyntaxError                   ; anything but the end of the line is a syntax error
    INC HL                              ; HL = the next line's link

    ;; Also: GONE4 (GWBAS)
    NextLine:
    LD A,[HL]
    INC HL
    OR [HL]
    JP Z,EndProgramRun                  ; a zero link: the program has run out
    INC HL
    LD E,[HL]                           ; DE = the new line's number
    INC HL
    LD D,[HL]
    EX DE,HL
    LD [CurrentLine],HL                 ; the line being executed
    LD A,[TraceFlag]                    ; is TRON on?
    OR A
    JR Z,AfterTrace
    PUSH DE                             ; keep the text pointer
    LD A,'['                            ; the line number is shown in brackets
    RST $18                             ; PrintCharacter
    CALL PrintInteger
    LD A,']'
    RST $18                             ; PrintCharacter
    POP DE
.endproc

;; Restores the text pointer after the trace and executes the statement.
.proc AfterTrace
    EX DE,HL
.endproc

;; Gets the first character of a statement and executes it, returning to <NextStatement> afterwards.
;;
;; In: HL = the text, just before the statement
;; Also: GONE (GWBAS)
.proc ExecuteStatement
    RST $10                             ; A = the statement's first character
    LD DE,NextStatement                 ; every statement's return address
    PUSH DE
    RET Z                               ; an empty statement does nothing
.endproc

;; Dispatches the statement token in A through <StatementTable>; other characters start an implied LET.
;;
;; The handler is entered through <GetNextCharacter>'s RET, with the character after the token in A and its flags.
;; Tokens past the statements go to <MidStatement>, for a `MID$` assignment.
;;
;; In: A = the statement's first character, HL = the text at it
;; Also: GONE2 (GWBAS)
.proc DispatchStatement
    CALL HookExecute
    CP '_'
    JP Z,ShortCallStatement             ; CALL's short form
    SUB TOKEN_END                       ; the first statement token, END
    JP C,LetStatement                   ; not a keyword: an assignment without LET
    CP TOKEN_LOCATE-TOKEN_END+1         ; past the last statement token
    JP NC,MidStatement                  ; maybe a MID$ assignment
    RLCA                                ; two bytes per entry of StatementTable
    LD C,A
    LD B,0
    EX DE,HL
    LD HL,StatementTable
    ADD HL,BC
    LD C,[HL]
    INC HL
    LD B,[HL]
    PUSH BC                             ; the handler becomes the return address
    EX DE,HL                            ; HL = the text, then fetch the next character
.endproc

;; Fetches the next character of the program text, skipping blanks and reading embedded constants.
;;
;; An embedded constant comes back as its token, with HL at <ClassifyCharacter::ConstantStandIn>, a stand-in text
;; whose next fetch returns to the text after the constant (<ConstantText>); the constant itself is in <ConstantValue>,
;; and <LoadConstant> moves it into the <Accumulator>.
;;
;; In: HL = the text, just before the character
;; Out: HL = the text at the character, A = the character, carry = set for a digit,
;;   zero = set for the end of a statement (a colon or zero)
;; Entry: CurrentCharacter = fetches the character at HL
;; Also: CHRGTR (GWBAS)
.proc GetNextCharacter
    CALL HookNextCharacter
    INC HL

    ;; Also: CHRGT2 (GWBAS)
    CurrentCharacter:
    LD A,[HL]
    CP ':'
    RET NC                              ; not a digit or below: a colon gives zero
.endproc

;; Finishes <GetNextCharacter> for characters below the colon: skips blanks, reads constants, flags digits and the end.
;; Also: CHRCON (GWBAS)
.proc ReadBelowColon
    CP ' '
    JR Z,GetNextCharacter
    JR NC,ClassifyCharacter
    OR A
    RET Z                               ; the end of the line
    CP OCTAL_CONSTANT                   ; OCTAL_CONSTANT: below it, tabs and line feeds
    JR C,SkipLayout
    CP CONSTANT_REREAD                  ; CONSTANT_REREAD: rescanning a constant already read
    JR NZ,ReadConstant
    LD A,[ConstantToken]                ; the constant's token again
    OR A                                ; neither zero nor carry
    RET
.endproc

;; Reads the embedded constant whose token is in A, or passes over one (<CONSTANT_SCANNED>) already read.
;; Also: NTRSCC (GWBAS)
.proc ReadConstant
    CP CONSTANT_SCANNED                 ; CONSTANT_SCANNED: go past the constant
    JR Z,ResumeText
    PUSH AF                             ; keep the token to return
    INC HL                              ; HL = the constant's value
    LD [ConstantToken],A
    SUB INTEGER_CONSTANT                ; INTEGER_CONSTANT and above: integer, single and double constants
    JR NC,SaveEmbedded
    SUB (SMALL_INTEGER-INTEGER_CONSTANT) & $FF ; the digits 0 to 9, in the token
    JR NC,SmallInteger
    CP (SHORT_INTEGER-SMALL_INTEGER) & $FF ; a one-byte integer
    JR NZ,ReadTwoBytes
    LD A,[HL]
    INC HL
.endproc

;; Saves a small integer constant in A as the integer constant in <ConstantValue>.
;; Also: ONEI (GWBAS)
.proc SmallInteger
    LD [ConstantText],HL                ; the text after the constant
    LD H,0

    ;; Also: ONEI2 (GWBAS)
    StoreSmallInteger:
    LD L,A
    LD [ConstantValue],HL
    LD A,2                              ; an integer
    LD [ConstantType],A
    LD HL,ConstantStandIn               ; the stand-in text
    POP AF                              ; A = the token
    OR A                                ; neither zero nor carry
    RET
.endproc

;; Reads a two-byte integer, line number or line pointer constant.
;; Also: FRCINC (GWBAS)
.proc ReadTwoBytes
    LD A,[HL]                           ; the low byte
    INC HL
    INC HL
    LD [ConstantText],HL                ; past the constant
    DEC HL
    LD H,[HL]                           ; the high byte
    JR SmallInteger::StoreSmallInteger
.endproc

;; Moves the constant last read into the <Accumulator> and fetches the character after it.
;;
;; Out: HL = the text at the character after the constant, A = that character
;; Also: CONFAC (GWBAS)
.proc LoadSavedConstant
    CALL LoadConstant
.endproc

;; Continues the fetch at the text after an embedded constant.
;; Also: CONSCN (GWBAS)
.proc ResumeText
    LD HL,[ConstantText]
    JR GetNextCharacter::CurrentCharacter
.endproc

;; Copies an integer, single or double constant into <ConstantValue>, setting <ConstantType>.
;; Also: MAKTKN (GWBAS)
.proc SaveEmbedded
    INC A                               ; 0, 1 or 3 become the type: 2, 4 or 8
    RLCA
    LD [ConstantType],A
    PUSH DE
    PUSH BC
    LD DE,ConstantValue
    EX DE,HL
    LD B,A                              ; the value's length
    CALL CopyNumber::NextByte           ; copy it from the text
    EX DE,HL                            ; HL = the text after the constant
    POP BC
    POP DE
    LD [ConstantText],HL
    POP AF                              ; A = the token
    LD HL,ConstantStandIn               ; the stand-in text
    OR A                                ; neither zero nor carry
    RET
.endproc

;; Skips tabs and line feeds, and returns other control characters as they are.
;; Also: NOTCON (GWBAS)
.proc SkipLayout
    CP 9                                ; a tab or line feed is skipped
    JP NC,GetNextCharacter
.endproc

;; Sets carry for a digit and zero for a zero byte.
;; Also: NOTLFT (GWBAS)
.proc ClassifyCharacter
    CP '0'
    CCF                                 ; carry for a digit
    INC A
    DEC A                               ; zero for the zero byte
    RET
.endproc

;; The text pointer stays here while a constant that has been read is the current character: <GetNextCharacter> comes
;; back to the text after it.
ConstantStandIn:
    .byte CONSTANT_REREAD, CONSTANT_SCANNED

;; Moves the constant last read by <GetNextCharacter> into the <Accumulator>, a line number or pointer as a single-precision
;; line number.
;;
;; Out: ValueType = the constant's type, Accumulator = the value in the <Accumulator> (<AccumulatorDoubleLow> for a double)
;; Also: CONFC1 (GWBAS)
.proc LoadConstant
    LD A,[ConstantToken]
    CP LINE_NUMBER+1                    ; above LINE_NUMBER: a number
    JR NC,MoveConstant
    CP LINE_POINTER                     ; below LINE_POINTER: a number
    JR C,MoveConstant
    LD HL,[ConstantValue]
    JR NZ,FloatLine
    INC HL                              ; LINE_POINTER: get the number from the line
    INC HL
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL

    ;; Also: FLTLIN (GWBAS)
    FloatLine:
    JP UnsignedToSingle                 ; float the unsigned line number
.endproc

;; Moves a numeric constant from <ConstantValue> into the <Accumulator>.
;; Also: NTLINE (GWBAS)
.proc MoveConstant
    LD A,[ConstantType]
    LD [ValueType],A
    CP 2
    JR NZ,MoveDouble
    LD HL,[ConstantValue]
    LD [Accumulator+2],HL
.endproc

;; Moves a double-precision constant from <ConstantValue> into the <Accumulator>.
;; Also: CONFDB (GWBAS)
.proc MoveDouble
    LD HL,ConstantValue
    JP LoadNumber
.endproc

;; TODO DefstrStatement
.proc DefstrStatement
    LD E,3                              ; 3 = string
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; TODO DefintStatement
.proc DefintStatement
    LD E,2                              ; 2 = integer
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; TODO DefsngStatement
.proc DefsngStatement
    LD E,4                              ; 4 = single precision
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; TODO DefdblStatement
.proc DefdblStatement
    LD E,8                              ; 8 = double precision
.endproc

;; Sets the default type of each letter or letter range in the list to the type code in E.
;;
;; In: E = the type code (2 integer, 3 string, 4 single, 8 double), HL = the text, at the first letter
;; Errors: SN
;; Also: DEFCON (GWBAS)
.proc DefineRange
    CALL IsTextLetter                   ; carry when not a letter
    LD BC,SyntaxError                   ; the return for an error
    PUSH BC
    RET C                               ; a letter must start the range
    SUB 'A'                             ; C = the first letter as an index from A
    LD C,A
    LD B,A                              ; B = the last letter, the same for one letter
    RST $10                             ; GetNextCharacter
    CP TOKEN_MINUS                      ; the minus token makes a range
    JR NZ,StoreLetter
    RST $10                             ; GetNextCharacter
    CALL IsTextLetter                   ; a letter must end the range
    RET C
    SUB 'A'                             ; B = the last letter as an index
    LD B,A
    RST $10                             ; GetNextCharacter
.endproc

;; Stores the type code in E for the letters from C to B in <DefaultTypes>.
;; Also: NOTRNG (GWBAS)
.proc StoreLetter
    LD A,B
    SUB C
    RET C                               ; a backward range is a syntax error
    INC A                               ; A = how many letters to set
    EX [SP],HL                          ; drop the error return, keep the text pointer
    LD HL,DefaultTypes
    LD B,0                              ; BC = the first letter's index
    ADD HL,BC
.endproc

;; Stores E in A entries of <DefaultTypes>, then moves on to the next letter range after a comma.
;; Also: LPDCHG (GWBAS)
.proc FillLetters
    LD [HL],E
    INC HL
    DEC A
    JR NZ,FillLetters
    POP HL                              ; HL = the text
    LD A,[HL]
    CP ','                              ; a comma brings another range
    RET NZ
    RST $10                             ; GetNextCharacter
    JR DefineRange
.endproc

;; Gets the next character and evaluates a non-negative integer into DE, else an Illegal function call.
;;
;; In: HL = the text, just before the expression
;; Out: DE = the integer, HL = the text after it
;; Errors: FC, and the expression's errors
;; Also: INTIDX (GWBAS)
.proc ReadIndex
    RST $10                             ; GetNextCharacter
.endproc

;; Evaluates a non-negative integer expression into DE, else an Illegal function call.
;;
;; In: HL = the text, at the expression
;; Out: DE = the integer, HL = the text after it
;; Errors: FC, and the expression's errors
;; Also: INTID2 (GWBAS)
.proc EvaluateIndex
    CALL EvaluateInteger                ; DE = the integer, negative for a negative one
    RET P
.endproc

;; Reports an FC (Illegal function call) error.
;; Also: FCERR (GWBAS)
.proc IllegalFunctionCall
    LD E,ERROR_ILLEGAL_FUNCTION_CALL
    JP ReportError
.endproc

;; Reads a line number at HL into DE, accepting a period for the current line (<DotLine>).
;;
;; In: HL = the text, at the line number
;; Out: DE = the line number, HL = the text at the character after it, A = that character,
;;   zero = set for the end of the statement
;; Also: LINSPC (GWBAS)
.proc ReadLineOrDot
    LD A,[HL]
    CP '.'                              ; a period means the current line
    LD DE,[DotLine]
    JP Z,GetNextCharacter               ; skip the period
.endproc

;; Reads a line number into DE, taking an embedded line number or line pointer constant as it is.
;;
;; A number is read digit by digit up to 65529; a digit that would take it further is left as the terminator, for the
;; caller to give a syntax error. After a constant, <ConstantToken> holds its token. <LINE_NUMBER> leaves the line
;; number in DE; <LINE_POINTER> leaves the line's address less one. After digits <ConstantToken> is zero.
;;
;; In: HL = the text, at the line number
;; Out: DE = the line number, or the address less one for <LINE_POINTER>, HL = the text after it,
;;   A = that character, zero = set for the end of the statement
;; Entry: ReadEmbeddedLine = starts at the character after HL, TakeConstant = takes the embedded line number in
;;   <ConstantValue>
;; Also: LINGET (GWBAS)
.proc ReadLineNumber
    DEC HL

    ;; Also: LINGT2 (GWBAS)
    ReadEmbeddedLine:
    RST $10                             ; GetNextCharacter
    CP LINE_NUMBER                      ; LINE_NUMBER: an embedded line number
    JR Z,Embedded
    CP LINE_POINTER                     ; LINE_POINTER: a line already converted to a pointer
    Embedded:
    LD DE,[ConstantValue]
    JP Z,GetNextCharacter               ; a constant: fetch the character after it
    XOR A
    LD [ConstantToken],A                ; ConstantToken = 0: no constant, so GotoLine leaves the text alone
    ReadDigits:
    LD DE,0                             ; the number so far
    DEC HL
.endproc

;; Adds the next digit to the line number in DE.
.proc AddDigit
    RST $10                             ; GetNextCharacter
    RET NC                              ; not a digit: done
    PUSH HL
    PUSH AF                             ; keep the digit
    LD HL,6552                          ; another digit could pass 65529
    RST $20                             ; CompareHlDe
    JR C,FinishLineNumber
    LD H,D
    LD L,E
    ADD HL,DE                           ; HL = the number times 2
    ADD HL,HL                           ; times 4
    ADD HL,DE                           ; times 5
    ADD HL,HL                           ; times 10
    POP AF
    SUB '0'                             ; the digit's value
    LD E,A
    LD D,0
    ADD HL,DE
    EX DE,HL                            ; DE = the new number
    POP HL
    JR AddDigit
.endproc

;; Restores the digit's flags and the text pointer, ending the line number at the digit.
;; Also: POPHSR (GWBAS)
.proc FinishLineNumber
    POP AF
    POP HL
    RET
.endproc

;; Runs RUN: runs the program from its start or from a line, or loads and runs a file (<RunFile>).
;;
;; In: A = the character after RUN, zero = set for the end of the statement, HL = the text at it
.proc RunStatement
    JP Z,ResetProgramState              ; no argument, run from the start
    CP LINE_NUMBER                      ; LINE_NUMBER: a line number
    JR Z,ClearAndGoto
    CP LINE_POINTER
    JP NZ,RunFile                       ; a file name
.endproc

;; Clears the variables and the stack, then goes to the line number at HL, returning to <NextStatement>.
;; Also: CONRUN (GWBAS)
.proc ClearAndGoto
    CALL ClearVariables                 ; keeps only HL
    LD BC,NextStatement
    JR PushAndGoto
.endproc

;; Runs GOSUB: pushes a GOSUB entry with the text pointer and line number, then goes to the line.
;;
;; The entry is the GOSUB token, the line number of the GOSUB and the text pointer after its line number.
;;
;; In: HL = the text, at the line number
;; Errors: SN, UL, OM
.proc GosubStatement
    LD C,3                              ; room for 6 bytes
    CALL CheckStackRoom
    CALL ReadLineNumber                 ; DE = the line number
    POP BC                              ; BC = the return to NextStatement
    PUSH HL                             ; the text, to continue after RETURN
    PUSH HL
    LD HL,[CurrentLine]
    EX [SP],HL                          ; stack the line of the GOSUB
    LD BC,0                             ; not a trap's
    PUSH BC
    LD BC,NextStatement
    LD A,TOKEN_GOSUB                    ; the GOSUB token tags the entry
    PUSH AF
    INC SP                              ; only the token byte stays pushed
    PUSH BC
    JR GotoLine
.endproc

;; Makes the GOSUB of an ON COM (or MDM), ON KEY or ON TIME$ trap: stacks its entry with the trap's in place of
;; GOSUB's zero word, and runs the trap's line.
;;
;; RETURN turns the trap back on from the word (<TrapResume>).
;;
;; In: HL = the text after the statement it interrupts, DE = the trap's line, BC = the trap's entry
.proc GosubTrap
    PUSH HL
    PUSH HL
    LD HL,[CurrentLine]
    EX [SP],HL                          ; stack the line it interrupted
    PUSH BC                             ; the trap's entry
    LD A,TOKEN_GOSUB
    PUSH AF
    INC SP                              ; only the token's byte
    EX DE,HL
    DEC HL
    LD [SavedText],HL
    INC HL
    LD [SavedStack],SP
    JP NextStatement::NextLine
.endproc

;; Goes to a line with BC as the statement's return address, for RUN.
.proc PushAndGoto
    PUSH BC
.endproc

;; Runs GOTO: reads a line number and continues the program at that line.
;;
;; In: HL = the text, at the line number
;; Errors: SN, UL
.proc GotoStatement
    CALL ReadLineNumber
.endproc

;; Goes to the line DE, searching from the next line when it lies ahead, and makes the text's number a pointer.
;;
;; A line-pointer constant (<ConstantToken> = <LINE_POINTER>) is used at once. A line-number constant is looked up,
;; and the text then gets a pointer to the line in its place (<StoreConstant>), so the next GOTO there needs no search.
;;
;; In: DE = the line number, or the line's address less one for <LINE_POINTER>, ConstantToken = the constant's token,
;;   HL = the text after it
;; Out: HL = the line, just before its link, for <NextStatement>
;; Errors: SN, UL
;; Also: GOTO2 (GWBAS)
.proc GotoLine
    LD A,[ConstantToken]                ; what ReadLineNumber read
    CP LINE_POINTER                     ; LINE_POINTER: DE is the address less one
    EX DE,HL
    RET Z                               ; go straight on there
    CP LINE_NUMBER                      ; LINE_NUMBER: the only other choice
    JP NZ,SyntaxError
    EX DE,HL
    PUSH HL
    LD HL,[ConstantText]                ; just after the constant
    EX [SP],HL                          ; stack it, HL = the text
    CALL RemStatement                   ; HL = the end of the line, keeping DE
    INC HL                              ; HL = the next line
    PUSH HL
    LD HL,[CurrentLine]
    RST $20                             ; is the target after the current line?
    POP HL
    CALL C,FindLine::NextProgramLine    ; ahead, search from the next line
    CALL NC,FindLine                    ; behind, or not found, search from the start
    JR NC,UndefinedLine
    DEC BC                              ; BC = the zero ending the line before
    LD A,LINE_POINTER
    LD [LinesArePointers],A             ; the program now has line pointers
    POP HL                              ; HL = just after the constant
    CALL StoreConstant                  ; change the constant to a pointer
    LD H,B
    LD L,C
    RET
.endproc

;; Reports a UL (Undefined line number) error.
;; Also: USERR (GWBAS)
.proc UndefinedLine
    LD E,ERROR_UNDEFINED_LINE
    JP ReportError
.endproc

;; TODO ReturnStatement
.proc ReturnStatement
    CALL HookReturnStatement
    LD [Scratch],HL                     ; RETURN takes no argument
    LD D,$FF                            ; a variable no FOR entry matches
    CALL FindFor                        ; past all the FOR entries
    CP TOKEN_GOSUB
    JR Z,CheckEntry
    DEC HL
    CheckEntry:
    LD SP,HL                            ; drop them
    LD [SavedStack],HL
    LD E,ERROR_RETURN_WITHOUT_GOSUB
    JP NZ,ReportError                   ; no GOSUB is active
    POP HL                              ; HL = the line of the GOSUB
    LD A,H
    OR L
    JR Z,HaveReturn
    LD A,[HL]
    AND $01
    CALL NZ,TrapResume                  ; turn the trap back on
    HaveReturn:
    POP BC
    LD HL,NextStatement
    EX [SP],HL                          ; HL = the text after the GOSUB's line number
    EX DE,HL
    LD HL,[Scratch]
    DEC HL
    RST $10                             ; GetNextCharacter
    JP NZ,GotoStatement
    LD H,B
    LD L,C
    LD [CurrentLine],HL
    EX DE,HL
    .byte $3E                           ; LD A,n: skips the next byte
.endproc

;; Pops the text pointer into HL and skips to the end of the statement.
;; Also: DATAH (GWBAS)
.proc SkipFromStack
    POP HL
.endproc

;; TODO DataStatement
.proc DataStatement
    .byte $01, $3A
.endproc

;; TODO RemStatement
.proc RemStatement
    LD C,0
    LD B,0                              ; inside-quote terminator; SwapQuote moves it to C
.endproc

;; Trades the terminators in B and C, at a quote.
;; Also: EXCHQT (GWBAS)
.proc SwapQuote
    LD A,C
    LD C,B
    LD B,A

    ;; Also: REMER (GWBAS)
    StepBack:
    DEC HL                              ; undo GetNextCharacter's step

    ;; Also: REMER1 (GWBAS)
    NextRemarkByte:
    RST $10                             ; GetNextCharacter
    OR A
    RET Z                               ; the end of the line
    CP B
    RET Z                               ; the terminator, unless in quotes
    INC HL
    CP '"'                              ; a quote trades the terminators
    JR Z,SwapQuote
    INC A                               ; $FF: a function token, skip its number
    JR Z,NextRemarkByte
    SUB TOKEN_IF+1                      ; the IF token
    JR NZ,StepBack
    CP B                                ; carry for DATA outside quotes
    ADC A,D                             ; which counts the IFs in D
    LD D,A
    JR StepBack
.endproc

;; Assigns the <Accumulator> to the variable on the stack, with the variable's type minus 3 (from <TestValueType>) pushed above
;; it.
;;
;; Microsoft's entry for a caller that has the type from <TestValueType>. Disk1.asm's LINE INPUT # pushes this address
;; and returns into it.
;;
;; In: HL = the text
;; Also: LETCON (GWBAS)
.proc AssignFromStack
    POP AF
    ADD A,3                             ; A = the variable's type
    JR AssignValue
.endproc

;; Runs LET: evaluates the expression after the equals sign and assigns it to the variable.
;;
;; In: HL = the text, at the variable's name
;; Out: DE = the variable's address, HL = the text after the expression
;; Errors: SN, TM, and the expression's errors
;; Also: LET (GWBAS)
.proc LetStatement
    CALL FindVariable                   ; DE = the variable's address
    RST $08                             ; CheckNextCharacter
    .byte TOKEN_EQUAL
    LD [Scratch],DE
    PUSH DE                             ; keep the variable's address
    LD A,[ValueType]                    ; the variable's type
    PUSH AF
    CALL EvaluateExpression             ; the value to assign
    POP AF
.endproc

;; Assigns the <Accumulator> to the variable whose address is on the stack, converting it to the type in A.
;;
;; A string is copied into string space when its text is in a buffer or belongs to another variable; a literal
;; in the program or a temporary's string is used where it is.
;;
;; In: A = the variable's type, HL = the text
;; Out: DE = the variable's address, HL = the text
;; Entry: CompareTypes = with the variable's address in HL and the text on the stack, WithoutConversion = with no
;;   conversion
;; Also: LETCN2 (GWBAS)
.proc AssignValue
    EX [SP],HL                          ; HL = the variable, stack the text

    ;; Also: INPCOM (GWBAS)
    CompareTypes:
    LD B,A
    LD A,[ValueType]                    ; the value's type
    CP B
    LD A,B
    JR Z,ValueAddress
    CALL ConvertToType                  ; convert to the variable's type

    ;; Also: LETCN4 (GWBAS)
    WithoutConversion:
    LD A,[ValueType]

    ;; Also: LETCN5 (GWBAS)
    ValueAddress:
    LD DE,Accumulator
    CP 2
    JR NZ,AssignTyped
    LD DE,Accumulator+2                 ; where doubles are

    ;; Also: LETCN6 (GWBAS)
    AssignTyped:
    PUSH HL                             ; keep the variable's address
    CP 3
    JR NZ,CopyBytes
    LD HL,[Accumulator+2]               ; the string's descriptor
    PUSH HL
    INC HL
    LD E,[HL]                           ; DE = the string's text
    INC HL
    LD D,[HL]
    LD HL,CrunchBufferColon
    RST $20                             ; CompareHlDe
    JR C,PopAndCopy                     ; copy it
    LD HL,[ArraysEnd]
    RST $20                             ; in string space?
    POP DE                              ; DE = the descriptor
    JR NC,FinishString
    LD HL,TemporaryDescriptors+29
    RST $20                             ; NewDescriptor?
    JR C,Copy                           ; copy it
    LD HL,TemporaryPointer+1
    RST $20                             ; a temporary?
    JR C,FinishString                   ; its string is used where it is
    Copy:
    .byte $3E                           ; LD A,n: skips the next byte
    PopAndCopy:
    POP DE
    CALL FreeTemporary                  ; free the temporary
    EX DE,HL
    CALL CopyString                     ; copy the string
.endproc

;; Frees the temporary descriptor and stores the string's descriptor in the variable.
;; Also: DNTCPY (GWBAS)
.proc FinishString
    CALL FreeTemporary                  ; free the temporary, keeping its string
    EX [SP],HL                          ; HL = the variable
.endproc

;; Copies the value or descriptor at DE into the variable at HL, and gets back the text pointer.
;; Also: COPNUM (GWBAS)
.proc CopyBytes
    CALL CopyNumber                     ; ValueType bytes from DE to HL
    POP DE                              ; DE = the variable's address, for FOR
    POP HL                              ; HL = the text
    RET
.endproc

;; Runs ON: sets the error trap line for ON ERROR GOTO, or dispatches ON n GOTO and ON n GOSUB.
;;
;; In: A = the character after ON, HL = the text at it
;; Errors: SN, UL, FC
.proc OnStatement
    CP TOKEN_ERROR                      ; the ERROR token
    JR NZ,OnTrap
    RST $10                             ; GetNextCharacter
    RST $08                             ; GOTO must follow ON ERROR
    .byte TOKEN_GOTO                    ; the GOTO token
    CALL ReadLineNumber                 ; DE = the trap line
    LD A,D
    OR E
    JR Z,StoreLine
    CALL PushAndFindLine                ; BC = the line, carry when it exists
    LD D,B                              ; DE = the line's address
    LD E,C
    POP HL                              ; HL = the text
    JP NC,UndefinedLine                 ; no such line
    StoreLine:
    LD [OnErrorLine],DE
    RET C                               ; a trap set: done
    LD A,[InErrorHandler]               ; in a trap routine?
    OR A
    LD A,E
    RET Z                               ; no: just turned off
    LD A,[ErrorNumber]                  ; the error being trapped is reported now
    LD E,A
    JP ReportError::HandlerReturn
.endproc

;; Runs ON ... GOSUB for the events that can trap: KEY, STRIG, STOP, SPRITE and INTERVAL. Anything else is
;; <OnGoto>'s.
;;
;; In: HL = the text after ON
.proc OnTrap
    CALL ReadEventName
    JR C,OnGoto                         ; not a trap: ON n
    PUSH BC
    RST $10                             ; GetNextCharacter
    RST $08                             ; CheckNextCharacter
    .byte TOKEN_GOSUB
    XOR A                               ; A counts the lines
    NextLine:
    POP BC
    PUSH BC
    CP C
    JP NC,SyntaxError                   ; more lines than traps
    PUSH AF
    CALL ReadLineNumber                 ; DE = the line, 0 if none
    LD A,D
    OR E
    JR Z,StoreLine
    CALL PushAndFindLine                ; DE = the line's address
    LD D,B
    LD E,C
    POP HL
    JP NC,UndefinedLine
    StoreLine:
    POP AF
    POP BC
    PUSH AF
    ADD A,B                             ; A = the trap's number
    PUSH BC
    CALL SetTrapLine                    ; its line
    DEC HL
    RST $10                             ; GetNextCharacter
    POP BC
    POP DE
    RET Z                               ; the end of the list
    PUSH BC
    PUSH DE
    RST $08                             ; CheckNextCharacter
    .byte ','                           ; CheckCharacter
    POP AF
    INC A
    JR NextLine
.endproc

;; ON n GOTO and ON n GOSUB: goes to the nth line number, or on to the next statement if there is none.
.proc OnGoto
    CALL EvaluateByte                   ; E = n
    LD A,[HL]
    LD B,A                              ; B = the GOTO or GOSUB token
    CP TOKEN_GOSUB                      ; the GOSUB token
    JR Z,CountLine
    RST $08                             ; otherwise it must be GOTO
    .byte TOKEN_GOTO                    ; the GOTO token
    DEC HL

    ;; Also: ISGOSU (GWBAS)
    CountLine:
    LD C,E                              ; C counts down to the line number

    ;; Also: LOOPON (GWBAS)
    NextOnLine:
    DEC C
    LD A,B                              ; the nth one: run the GOTO or GOSUB from here
    JP Z,DispatchStatement
    CALL ReadLineNumber::ReadEmbeddedLine ; skip a line number
    CP ','
    RET NZ                              ; no more: carry on after ON
    JR NextOnLine
.endproc

;; RESUME: goes back to the error's statement (RESUME or RESUME 0), the statement after it (RESUME
;; <NextLoopStatement>) or a line (RESUME n), ending the error handler.
;;
;; Outside a handler, RESUME also clears the ON <ReportError> GOTO line before RESUME without error.
;;
;; In: HL = the text after RESUME
;; Errors: RESUME without error, Syntax error, Undefined line
.proc ResumeStatement
    LD A,[InErrorHandler]
    OR A
    JR NZ,HandlerRuns
    LD [OnErrorLine],A                  ; no ON ERROR GOTO
    LD [OnErrorLine+1],A
    JP ResumeWithoutError
    HandlerRuns:
    INC A                               ; $FF becomes 0
    LD [ErrorNumber],A                  ; so CTRL+STOP gives no error
    LD A,[HL]
    CP TOKEN_NEXT                       ; the NEXT token, for RESUME NEXT
    JR Z,ResumeNext
    CALL ReadLineNumber                 ; DE = the line, zero when none
    RET NZ                              ; anything more: syntax error
    LD A,D
    OR E
    JR Z,ResumeStatementAgain
.endproc

;; Goes on at a line, for RESUME with a line's number.
;; In: DE = the line, as <GotoLine>'s
.proc ResumeAtLine
    CALL GotoLine
    XOR A
    LD [InErrorHandler],A
    RET
.endproc

;; Goes on after the statement with the error, for RESUME NEXT.
.proc ResumeNext
    RST $10                             ; GetNextCharacter
    RET NZ                              ; anything more: syntax error
    JR RestoreErrorText                 ; zero: skip the failing statement
.endproc

;; Goes back to the statement with the error, for RESUME alone and RESUME 0.
.proc ResumeStatementAgain
    XOR A
    LD [InErrorHandler],A
    INC A                               ; nonzero: retry the failing statement
.endproc

;; Goes back to the line and statement of the error: retries it if nonzero, else skips it.
;;
;; In: zero = set to continue after the failing statement
;; Also: RESTXT (GWBAS)
.proc RestoreErrorText
    LD HL,[ErrorText]
    EX DE,HL                            ; DE = the text of the error
    LD HL,[ErrorLine]
    LD [CurrentLine],HL                 ; back in the line of the error
    EX DE,HL
    RET NZ                              ; retry: execute the statement again
    LD A,[HL]
    OR A                                ; at a line's start?
    JR NZ,SkipToNext
    INC HL                              ; skip the link and line number
    INC HL
    INC HL
    INC HL
.endproc

;; Steps to the failing statement's start, then skips it.
;; Also: NOTBGL (GWBAS)
.proc SkipToNext
    INC HL
    XOR A
    LD [InErrorHandler],A
    JP DataStatement
.endproc

;; Runs ERROR: makes the error with the given code happen.
;;
;; In: HL = the text, at the code
;; Errors: the given code, FC for 0, SN
.proc ErrorStatement
    CALL EvaluateByte                   ; A = E = the code
    RET NZ                              ; anything more: syntax error
    OR A
    JP Z,IllegalFunctionCall            ; code 0 is an FC error
    JP ReportError
.endproc

;; Runs AUTO: numbers new lines automatically from a start line by an increment, both 10 by default.
;;
;; A period is the current line; a comma with no increment after it keeps the last increment.
;;
;; In: HL = the text after AUTO, zero = set for the end of the statement
;; Errors: SN, FC for an increment of 0
.proc AutoStatement
    LD DE,10                            ; 10, the default start and increment
    PUSH DE                             ; the start line
    JR Z,SetAuto
    CALL ReadLineOrDot                  ; DE = the start line
    EX DE,HL
    EX [SP],HL                          ; stack the start, HL = 10
    JR Z,SetAutoIncrement
    EX DE,HL
    RST $08                             ; CheckNextCharacter
    .byte ','
    LD DE,[AutoStep]
    JR Z,SetAuto
    CALL ReadLineNumber                 ; DE = the increment
    JP NZ,SyntaxError                   ; anything more: syntax error
.endproc

;; Sets AUTO going with the increment in DE and the start line on the stack.
;; Also: SNGAUT (GWBAS)
.proc SetAuto
    EX DE,HL
.endproc

;; Sets AUTO going with the increment in HL and the start line on the stack.
;; Also: SNGAU1 (GWBAS)
.proc SetAutoIncrement
    LD A,H
    OR L
    JP Z,IllegalFunctionCall            ; an increment of 0 is an FC error
    LD [AutoStep],HL
    LD [AutoFlag],A                     ; nonzero: AUTO on
    POP HL
    LD [AutoLine],HL                    ; the first line number offered
    POP BC                              ; drop the return to NextStatement
    JP CommandLoop                      ; the command level now offers the numbers
.endproc

;; Runs IF: evaluates the condition and runs the THEN part if it is true, else the matching ELSE part.
;;
;; In: HL = the text, at the condition
;; Errors: SN, and the expression's errors
.proc IfStatement
    CALL EvaluateExpression             ; the condition
    LD A,[HL]
    CP ','                              ; a comma may come before THEN
    CALL Z,GetNextCharacter
    CP TOKEN_GOTO                       ; GOTO may stand for THEN
    JR Z,TestCondition
    RST $08                             ; the THEN token
    .byte TOKEN_THEN
    DEC HL
    TestCondition:
    PUSH HL
    CALL GetSign                        ; zero when false
    POP HL
    JR Z,SkipToElse
.endproc

;; Runs the THEN or ELSE part: goes to a line number, or executes the statement.
;; Also: DOCOND (GWBAS)
.proc RunBranch
    RST $10                             ; GetNextCharacter
    RET Z                               ; THEN or ELSE with nothing after them
    CP LINE_NUMBER                      ; LINE_NUMBER: a line number means GOTO
    JP Z,GotoStatement
    CP LINE_POINTER                     ; LINE_POINTER: a line pointer
    JP NZ,DispatchStatement             ; anything else is a statement
    LD HL,[ConstantValue]               ; HL = the byte before the line's link
    RET
.endproc

;; Skips a false IF's THEN part to its matching ELSE, counting nested IFs, or to the end of the line.
;; Also: FALSIF (GWBAS)
.proc SkipToElse
    LD D,1                              ; one ELSE to find

    ;; Also: SKPMRF (GWBAS)
    SkipStatement:
    CALL DataStatement                  ; skip a statement, counting IFs in D
    OR A
    RET Z                               ; the line ended with no ELSE
    RST $10                             ; GetNextCharacter
    CP TOKEN_ELSE                       ; the ELSE token
    JR NZ,SkipStatement
    DEC D                               ; a nested IF's ELSE: keep looking
    JR NZ,SkipStatement
    JR RunBranch
.endproc

;; MBASIC 5.21: `PRINT`, LINE INPUT, INPUT AND `READ`
;;
;; The statements that move values between the program and the outside: `PRINT` and LPRINT write a list of
;; expressions, and LINE INPUT, INPUT and `READ` assign values to a list of variables from the keyboard, a file or
;; the program's DATA statements. GW-BASIC's GWMAIN.ASM has this LINE INPUT, INPUT and `READ` code, and
;; GIO86.ASM has `PRINT`'s item code. Level II BASIC (Level2.asm) names the statement entries and the console's
;; width, last zone and TAB column. GW-BASIC's entry is `LINE`, a different spelling, so <LineInputStatement>
;; is not cited.
;;
;; - <PrintStatement> picks the output with <ReadFileNumber> for `PRINT` #, and <PrintStatement::PrintNextItem> and
;;   <PrintStatement::PrintItem> take the items in turn: USING goes to `PRINT` USING (<PrintUsing>), TAB( and SPC( to
;;   <TabOrSpaces>, a comma to <NextPrintZone>'s next 14-column zone, and an expression is evaluated by
;;   <EvaluateExpression> and printed by <PrintString>, after a new line if it would not fit. <FinishPrint> puts the
;;   output back to the console.
;; - <LineInputStatement> (LINE INPUT) reads a whole line into one string variable.
;; - <InputStatement> prints its prompt with <PrintPrompt>, reads a line, and checks the reply in a first pass
;;   (<NextVariable>) that assigns nothing, so that a reply of the wrong type or length asks again ("?Redo from
;;   start") instead of assigning half the variables. The second pass is `READ`'s.
;; - <ReadStatement> and the second pass of INPUT share <RequireComma::AssignNext>: each variable gets the next value,
;;   a string through <ScanString::UntilBOrD> or a number through <ParseNumber>, assigned by LET's code. <NextData>
;;   finds `READ`'s next DATA statement.
;;
;; Runs at $1694-$19F6. <FinishPrint>, <PrintPrompt> and the DATA scan are also entered from the disk statements.
;; Runs LPRINT: `PRINT` to the printer.
;;
;; In: HL = the text after LPRINT, A = its first character
;; Out: HL = the end of the statement
.proc LprintStatement
    LD A,1                              ; 1 = the printer
    LD [PrinterOutput],A
    JR PrintStatement::PrintNextItem
.endproc

;; Runs `PRINT`: picks the file for `PRINT` #, then prints each item of the list.
;;
;; Items are separated by commas, which move to the next print zone, or by semicolons, which print nothing.
;; Numbers are printed with a space after them, and an item that would not fit on the line starts a new one.
;; A list that does not end in a comma or semicolon ends with a new line.
;;
;; In: HL = the text after `PRINT`, A = its first character
;; Out: HL = the end of the statement
;; Entry: PrintNextItem = re-reads the character at HL and takes the item there,
;;   PrintItem = takes the item at HL, A and the flags from <GetNextCharacter>
.proc PrintStatement
    LD C,2                              ; the mode PRINT # needs: sequential output
    CALL ReadFileNumber                 ; PRINT #n, sets the file to print to

    ;; Also: NEWCHR (GWBAS)
    PrintNextItem:
    DEC HL                              ; fetch the character again
    RST $10                             ; GetNextCharacter
    CALL Z,PrintNewLine                 ; PRINT alone prints an empty line

    ;; Also: PRINTC (GWBAS)
    PrintItem:
    JP Z,EndPrint                       ; the statement ended
    CP TOKEN_USING                      ; the USING token
    JP Z,PrintUsing
    CP TOKEN_TAB                        ; the TAB( token
    JP Z,TabOrSpaces
    CP TOKEN_SPC                        ; the SPC( token
    JP Z,TabOrSpaces
    PUSH HL                             ; keep the text pointer
    CP ','                              ; a comma moves to the next print zone
    JR Z,NextPrintZone
    CP ';'                              ; a semicolon prints nothing
    JP Z,PrintSpaces::NextPrintCharacter
    POP BC                              ; drop the text pointer
    CALL EvaluateExpression             ; evaluate the item
    PUSH HL
    RST $28                             ; TestValueType
    JR Z,PrintStringValueAndFree
    CALL FormatNumber                   ; a number becomes its text,
    CALL ScanString                     ; a temporary string
    LD [HL],' '                         ; with a space after it:
    LD HL,[Accumulator+2]               ; HL = its descriptor
    INC [HL]                            ; one character longer
.endproc

;; Prints the string in the <Accumulator>, first starting a new line if it would not fit on this one.
;;
;; Continues with the next item at <PrintStatement::PrintNextItem>.
;;
;; A file, a printer or console width of 255, and a cursor in the first column never start a new line.
;;
;; In: Accumulator = the string's descriptor, the text pointer on the stack
;; Also: STRDON (GWBAS)
.proc PrintString
    CALL HookPrintStatement
    CALL Bios::IsFileOutput
    JR NZ,StartLineIfNeeded::PrintTheString
    LD HL,[Accumulator+2]               ; HL = the descriptor, its length first
    LD A,[PrinterOutput]
    OR A
    JR Z,PrintingToScreen
    LD A,[PrinterColumn]                ; B = the printer's width
    ADD A,[HL]
    CP $FF
    JR StartLineIfNeeded
.endproc

;; Starts a new console line if the item at HL would not fit on the current one, then prints it.
;;
;; In: HL = the string's descriptor, the text pointer on the stack
.proc PrintingToScreen
    LD A,[LineLength]                   ; B = the console's width
    LD B,A
    LD A,[ScreenColumn]                 ; the cursor's column
    ADD A,[HL]
    DEC A
    CP B
.endproc

.proc StartLineIfNeeded
    JR C,PrintTheString                 ; it fits
    CALL Z,ResetColumn                  ; just reaches the end
    CALL NZ,PrintNewLine                ; a new line
    PrintTheString:
    CALL PrintStringValue
    OR A
.endproc

.proc PrintStringValueAndFree
    CALL Z,PrintStringValue             ; a string
    POP HL                              ; HL = the text pointer
    JP PrintStatement::PrintNextItem
.endproc

;; Moves PRINT's output to the next 14-column print zone, for a comma.
;;
;; The console and the printer start a new line instead from their last zone's column (<LastCommaColumn>, and 238 for
;; the printer); a file never does.
;;
;; In: HL = the text at the comma, also on the stack
.proc NextPrintZone
    CALL HookPrintComma
    LD BC,8                             ; the column's offset in a file's block
    LD HL,[CurrentFile]
    ADD HL,BC                           ; HL = the file's column
    CALL Bios::IsFileOutput
    LD A,[HL]
    JR NZ,ZoneOrNewline::SpacesToZone   ; a file: from its own column
    LD A,[PrinterOutput]
    OR A
    JR Z,ZoneOnScreen                   ; zero: the console
    LD A,[PrinterColumn]
    CP $EE                              ; the printer's last zone
    JR ZoneOrNewline
.endproc

;; Moves to the console's next print zone, or starts a new line from the last zone's column.
.proc ZoneOnScreen
    LD A,[LastCommaColumn]              ; B = the console's last zone
    LD B,A
    LD A,[ScreenColumn]                 ; A = the cursor's column
    CP B                                ; at or past the last zone: a new line
.endproc

;; Starts a new line if carry is clear, else prints the spaces to the next 14-column zone.
;;
;; Continues with the next item at <PrintStatement::PrintItem>.
;;
;; In: carry = clear for a new line, A = the column, the text pointer on the stack
;; Entry: SpacesToZone = prints the spaces from the column in A
;; Also: CHKCOM (GWBAS)
.proc ZoneOrNewline
    CALL NC,PrintNewLine
    JP NC,PrintSpaces::NextPrintCharacter ; a new line is already a zone's start

    ;; Also: MORCOM (GWBAS)
    SpacesToZone:
    SUB $0E                             ; the column within its zone
    JR NC,SpacesToZone
    CPL                                 ; A = the spaces to the next zone, less one
    JR PrintSpaces
.endproc

;; Runs TAB( and SPC( in `PRINT`: prints spaces up to a column, or a number of spaces.
;;
;; Continues with the next item at <PrintStatement::PrintItem>.
;;
;; The count is taken modulo the line's width, unless the width is 255 or the output is a file. TAB( to a
;; column left of the cursor starts a new line first.
;;
;; In: HL = the text at the TAB( or SPC( token, A = the token
;; Also: TABER (GWBAS)
.proc TabOrSpaces
    PUSH AF                             ; keep the token
    CALL SkipAndEvaluateByte
    RST $08                             ; CheckNextCharacter
    .byte ')'
    DEC HL                              ; fetch the next character again later
    POP AF
    SUB TOKEN_SPC                       ; A = 0 for SPC(, the count from no column
    PUSH HL
    JR Z,SpacesUntilColumn
    LD BC,8                             ; TAB( counts from the column:
    LD HL,[CurrentFile]
    ADD HL,BC
    CALL Bios::IsFileOutput
    LD A,[HL]                           ; a file's,
    JR NZ,SpacesUntilColumn
    LD A,[PrinterOutput]
    OR A
    JP Z,ConsoleColumn
    LD A,[PrinterColumn]                ; the printer's
    JR SpacesUntilColumn
.endproc

;; Prints spaces from the cursor's column up to the column in E.
;;
;; Continues with the next item at <PrintStatement::PrintItem>.
;;
;; In: E = the column to tab to, the text pointer on the stack
.proc ConsoleColumn
    LD A,[ScreenColumn]                 ; or the console's
.endproc

;; Prints the spaces from the column in A to the column in E, starting a new line if E is left of A.
;;
;; Continues with the next item at <PrintStatement::PrintItem>.
;;
;; In: A = the current column, E = the column to tab to, the text pointer on the stack
;; Also: DOSIZT (GWBAS)
.proc SpacesUntilColumn
    CPL                                 ; A = E - A - 1, carry when E is to the right
    ADD A,E
    JR NC,PrintSpaces::NextPrintCharacter
.endproc

;; Prints A plus one spaces, then goes on to the next `PRINT` item.
;;
;; Continues with the next item at <PrintStatement::PrintItem>.
;;
;; In: A = the number of spaces, less one, the text pointer on the stack
;; Entry: NextPrintCharacter = prints nothing
;; Also: ASPA2 (GWBAS)
.proc PrintSpaces
    INC A
    LD B,A                              ; B counts the spaces
    LD A,' '
    PrintOneSpace:
    RST $18                             ; PrintCharacter
    DJNZ PrintOneSpace

    ;; Also: NOTABR (GWBAS)
    NextPrintCharacter:
    POP HL                              ; HL = the text pointer
    RST $10                             ; the next item or the end of the statement
    JP PrintStatement::PrintItem
.endproc

;; Ends PRINT, or INPUT from a file: the output goes to the screen again.
.proc EndPrint
    CALL HookPrintEnd
.endproc

;; Ends `PRINT`, INPUT or `READ`: sends output back to the console.
;;
;; In: HL = the text pointer
;; Out: PrinterOutput = 0, ActiveFile = 0, A = 0, HL kept
;; Also: FINPRT (GWBAS)
.proc FinishPrint
    XOR A
    LD [PrinterOutput],A                ; not the printer
    PUSH HL
    LD H,A
    LD L,A
    LD [CurrentFile],HL                 ; nor a file
    POP HL
    RET
.endproc

;; TODO LineStatement
.proc LineStatement
    CP TOKEN_INPUT
    JP NZ,DrawLineStatement             ; the graphics LINE
    RST $08                             ; CheckNextCharacter
    .byte TOKEN_INPUT                   ; the INPUT token
    CP '#'                              ; LINE INPUT # reads a file
    JP Z,LineInputFromFile
    CALL PrintPrompt                    ; print a quoted prompt
    CALL FindVariable                   ; DE = the variable
    CALL CheckString                    ; which must be a string
    PUSH DE
    PUSH HL
    CALL Bios::ReadLine                 ; read the line
    POP DE                              ; DE = the text pointer
    POP BC                              ; BC = the variable
    JP C,StopProgram::AtInput           ; CTRL+STOP
    PUSH BC
    PUSH DE
    LD B,0                              ; the line ends only at its zero
    CALL ScanString::UntilB             ; make it a temporary string
    POP HL
    LD A,3                              ; a string
    JP AssignValue                      ; assign it
.endproc

;; Printed when INPUT's answer has a number that isn't one.
RedoMessage:
    .byte "?Redo from start", CHAR_RETURN, CHAR_LINE_FEED, 0

;; Handles badly formed data: a syntax error at the DATA line for `READ`, or asks again for INPUT.
;;
;; Returns to <NextStatement> with HL = the INPUT statement, to run it again.
;;
;; In: ReadingData = nonzero for `READ`
;; Errors: SN, at the DATA line, for `READ`
;; Entry: AskAgain = asks again, dropping the variable list pointer
;; Also: TRMNOK (GWBAS)
.proc BadValue
    CALL HookInputError
    LD A,[InputFlag]                    ; READ or INPUT?
    OR A
    JP NZ,DataSyntaxError               ; READ: the DATA is wrong

    ;; Also: RDOIN2 (GWBAS)
    AskAgain:
    POP BC                              ; drop the variable list pointer
    LD HL,RedoMessage                   ; "?Redo from start"
    CALL PrintText
    LD HL,[SavedText]                   ; back to the start of the INPUT statement
    RET
.endproc

;; Runs INPUT #: reads the values from a file.
;;
;; Continues at <StartAssigning> with <LineBufferComma>'s comma as the data.
;;
;; In: HL = the text at the #
;; Also: FILSTI (GWBAS)
.proc InputFromFile
    CALL ReadInputFileNumber            ; the file, which must be open for input
    PUSH HL
    LD HL,LineBufferComma               ; the comma before the buffer
    JP StartAssigning
.endproc

;; Runs INPUT: prints the prompt, reads a reply and assigns its values to the variables listed.
;;
;; The reply is checked first (<NextVariable>) without assigning anything: each variable must get a value of its type,
;; and there must be as many values as variables. If not, "?Redo from start" asks again.
;;
;; In: HL = the text after INPUT, A = its first character
;; Out: HL = the end of the statement
.proc InputStatement
    CP '#'                              ; INPUT # reads a file
    JR Z,InputFromFile
    PUSH HL
    PUSH AF
    CALL Bios::TextScreen               ; the graphics screens have no place for it
    POP AF
    POP HL
    LD BC,ReadAndCheck                  ; read the reply after the prompt
    PUSH BC
.endproc

;; Prints the quoted prompt at HL and the semicolon or comma after it, or returns at once if there is none.
;;
;; Turns Ctrl+O's output suppression off. A comma after the prompt leaves out the "? ".
;;
;; In: HL = the text, A = the character there
;; Out: HL = the text after the prompt; the byte after <KeepText> is 0 when a comma followed it, else $FF
;; Errors: SN if neither a comma nor a semicolon follows the prompt
;; Also: QTINP (GWBAS)
.proc PrintPrompt
    CP '"'                              ; a prompt?
    LD A,0
    RET NZ                              ; no prompt
    CALL ScanString::AfterCharacter     ; make it a string
.endproc

;; Requires the semicolon after INPUT's prompt, then prints the prompt.
;;
;; In: HL = the text after the prompt, Accumulator = the prompt string
;; Out: HL = the text after the semicolon
;; Errors: Syntax error if it is not a semicolon
;; Entry: PrintThePrompt = prints the prompt
.proc RequireSemicolon
    RST $08                             ; CheckNextCharacter
    .byte ';'

    ;; Also: INPCMA (GWBAS)
    PrintThePrompt:
    PUSH HL
    CALL PrintStringValue               ; print the prompt
    POP HL
    RET
.endproc

;; Prints "? " unless the prompt ended in a comma, reads the reply, and checks it against the variables.
;;
;; Continues with the second pass at <StartAssigning>, or asks again at <DropPointersAndRedo> or <BadValue::AskAgain>.
;;
;; This is the first pass: it walks the variable list with <FindExistingVariable>, skipping subscripts without
;; evaluating them, and scans a value for each with <ReadValue::ScanValue>, which assigns nothing (<InputPass> zero).
;; The reply must have a value of the right type for each variable and nothing after the last.
;;
;; In: HL = the variable list
;; Errors: SN for a badly formed variable list
;; Also: NOTQTI (GWBAS)
.proc ReadAndCheck
    PUSH HL                             ; keep the variable list pointer
    CALL Bios::ReadLineAfterQuestion    ; "? " and the reply
    POP BC
    JP C,StopProgram::AtInput           ; CTRL+STOP
    INC HL
    LD A,[HL]
    OR A
    DEC HL
    PUSH BC
    JP Z,SkipFromStack                  ; an empty reply: the variables stay
.endproc

;; Puts the comma before INPUT's data and starts the assignment shared with READ.
;;
;; In: HL = the byte before the data, the variable list on the stack
.proc StartAssigning
    LD [HL],','
    JR ReadStatement::ForInput
.endproc

;; READ: assigns values from the DATA statements, from where the last READ stopped.
;;
;; In: HL = the text after READ, A = its first character
;; Out: HL = the end of the statement, DataText = where the data stopped
;; Errors: Out of DATA if the DATA runs out, Syntax error at the DATA line for a badly formed value
;; Entry: AssignInput = enters for INPUT, with HL at the data and the variable list on the stack
.proc ReadStatement
    PUSH HL                             ; keep the variable list pointer
    LD HL,[DataText]                    ; HL = where the last READ stopped
    .byte $F6                           ; OR n: skips the next byte

    ;; Also: INPCON (GWBAS)
    ForInput:
    XOR A
    LD [InputFlag],A                    ; zero for INPUT
    EX [SP],HL                          ; stack the data, HL = the variable list
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc

;; Requires the comma between variables, then assigns the next one.
;;
;; In: HL = the variable list, the data pointer on the stack
;; Errors: Syntax error without the comma
;; Entry: AssignNext = assigns the variable at HL
.proc RequireComma
    RST $08                             ; CheckNextCharacter
    .byte ','

    ;; Also: LOPDAT (GWBAS)
    AssignNext:
    CALL FindVariable                   ; DE = the variable to fill
    EX [SP],HL                          ; stack the list, HL = the data
    PUSH DE
    LD A,[HL]
    CP ','                              ; a comma: a value follows
    JR Z,ReadValue
    LD A,[InputFlag]                    ; else READ looks for the next DATA
    OR A
    JP NZ,NextData
    LD A,'?'                            ; and INPUT asks for more: "??"
    RST $18                             ; PrintCharacter
    CALL Bios::ReadLineAfterQuestion
    POP DE
    POP BC
    JP C,StopProgram::AtInput           ; CTRL+STOP
    INC HL
    LD A,[HL]
    DEC HL
    OR A
    PUSH BC
    JP Z,SkipFromStack                  ; an empty reply: the rest stay
    PUSH DE
.endproc

;; Reads the next value from the data at HL into the variable on the stack.
;;
;; A file's values are read by <InputFileItem>. A string may be quoted; an unquoted one ends at a comma, and for READ
;; at a colon too.
.proc ReadValue
    CALL Bios::IsFileOutput             ; a file has its own rules
    JP NZ,InputFileItem
    RST $28                             ; the variable's type
    PUSH AF
    JR NZ,ScanNumber
    RST $10                             ; GetNextCharacter
    LD D,A                              ; a quoted string ends at its quote
    LD B,A
    CP '"'
    JR Z,MakeString
    LD A,[InputFlag]
    OR A
    LD D,A                              ; INPUT: a colon is part of the string
    JR Z,UnquotedString
    LD D,':'                            ; READ: a colon ends it
.endproc

;; Sets the comma as an unquoted string's other terminator and makes the string.
;;
;; Continues at <AssignScannedValue>.
;;
;; In: HL = the text at the string's first character, D = the other terminator
;; Also: NCOLST (GWBAS)
.proc UnquotedString
    LD B,','
    DEC HL                              ; include the first character
.endproc

;; Makes a string from the data at HL, ending at the terminator in B or D, and assigns it.
;;
;; Continues at <AssignScannedValue>.
;;
;; In: HL = the text before the string, B, D = the terminators
;; Also: NOWGET (GWBAS)
.proc MakeString
    CALL ScanString::UntilBOrD          ; make the string
.endproc

;; Assigns the value in the <Accumulator> to the variable on the stack, through LET's code, then goes on at <AfterValue>.
;;
;; For INPUT's first pass (<InputPass> zero) it returns instead, to <ScanOneValue>.
;;
;; In: HL = the data after the value, <TestValueType>'s flags and the variable on the stack
;; Also: DOASIG (GWBAS)
.proc AssignScannedValue
    POP AF                              ; A = the type less 3
    ADD A,3
    EX DE,HL                            ; DE = the data
    LD HL,AfterValue                    ; return there,
    EX [SP],HL                          ; HL = the variable
    PUSH DE
    JP AssignValue::CompareTypes        ; assign it
.endproc

;; Converts the number in the data at HL into the <Accumulator>, then assigns it (<<AssignScannedValue>>).
.proc ScanNumber
    RST $10                             ; past the byte before it and any blanks
    LD BC,AssignScannedValue            ; then assign it
    PUSH BC
    JP ParseNumber                      ; double precision
.endproc

;; Checks that a value read ended at a comma or at the end of the data, then goes on to the next variable.
;;
;; Continues at <RequireComma> for another variable, or ends the statement.
;;
;; At the end of the list, `READ` keeps the data pointer in <DataText> and INPUT's statement ends.
;;
;; In: HL = the data after the value, the variable list on the stack
;; Entry: NextVariableOrEnd = goes on to the next variable
;; Also: STRDN2 (GWBAS)
.proc AfterValue
    DEC HL
    RST $10                             ; GetNextCharacter
    JR Z,NextVariableOrEnd
    CP ','                              ; or a comma follows
    JP NZ,BadValue

    ;; Also: TRMOK (GWBAS)
    NextVariableOrEnd:
    EX [SP],HL                          ; stack the data, HL = the list
    DEC HL
    RST $10                             ; GetNextCharacter
    JP NZ,RequireComma                  ; another variable follows
    POP DE                              ; DE = the data
    LD A,[InputFlag]
    OR A
    EX DE,HL                            ; HL = the data, DE = the text
    JP NZ,StartDataAtLine::SetPointer   ; READ: keep the data pointer
    PUSH DE                             ; INPUT: HL = the text pointer
    CALL Bios::IsFileOutput
    JR NZ,Finish                        ; a file's extra data is left
    LD A,[HL]
    OR A
    LD HL,ExtraIgnoredMessage
    CALL NZ,PrintText                   ; more data than variables
    Finish:
    POP HL
    JP EndPrint
.endproc

;; Printed when INPUT's answer has more values than there are variables.
ExtraIgnoredMessage:
    .byte "?Extra ignored", CHAR_RETURN, CHAR_LINE_FEED, 0

;; Skips to the next DATA statement for `READ`, keeping each line's number in <DataLine> for errors.
;;
;; Continues at <ReadValue> with HL at the DATA statement.
;;
;; In: HL = the text, the variable and the variable list on the stack
;; Errors: OD at the end of the program
;; Entry: CheckStatement = checks the statement at HL
;; Also: DATLOP (GWBAS)
.proc NextData
    CALL DataStatement                  ; skip the statement
    OR A                                ; zero: the line ended
    JR NZ,CheckStatement
    INC HL                              ; the link to the next line
    LD A,[HL]
    INC HL
    OR [HL]                             ; zero: the end of the program
    LD E,ERROR_OUT_OF_DATA              ; Out of DATA
    JP Z,ReportError
    INC HL
    LD E,[HL]                           ; DE = the line's number
    INC HL
    LD D,[HL]
    LD [DataLine],DE
    CheckStatement:
    RST $10                             ; the statement's token
    CP TOKEN_DATA                       ; DATA?
    JR NZ,NextData
    JP ReadValue
.endproc

;; Requires an equals sign, then evaluates the expression after it.
.proc EvaluateAfterEqual
    RST $08                             ; CheckNextCharacter
    .byte TOKEN_EQUAL
    .byte $01                           ; LD BC,nn: skips the next two bytes
.endproc
