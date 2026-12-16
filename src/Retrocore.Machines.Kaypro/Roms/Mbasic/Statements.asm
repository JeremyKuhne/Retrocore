; retrocore: style=strict
;; MBASIC 5.21: STATEMENTS: FOR, NEWSTT, CHRGTR AND THE CONTROL STATEMENTS
;;
;; The heart of the interpreter's statement loop and the statements that steer it, in the order of GW-BASIC's
;; GWMAIN.ASM from FOR to IF (MBASIC's BINTRP). In order:
;;
;; - ST_FOR builds a FOR entry on the stack, then scans ahead to the matching NEXT (<NXTSCN>) and runs it at once
;;   (<NEXTS>), so a loop whose start is already past its limit never runs its body. NXTCON is where NEXT comes back
;;   to put the FOR token on again and fall into NEWSTT.
;; - NEWSTT runs the program a statement at a time: it calls the console status routine
;;   (<NextStatement::StatusCall>, patched by Init.asm) to check for Control-C and Control-S,
;;   saves SAVTXT and SAVSTK, and moves to the next line at a line's end
;;   (tracing its number in brackets under TRON), and falls into GONE, which pushes NEWSTT as every statement's
;;   return address and dispatches the statement's token through STMDSP (Tables.asm). Other characters start an
;;   implied LET; tokens past the statements go to MID$ assignment (Evaluator.asm).
;; - CHRGTR fetches the next character of the program text, skipping blanks and expanding the constants CRUNCH
;;   embeds in a line: CONSAV, CONTYP, CONLO and CONTXT hold the last one, and
;;   CONFC1 moves it into the floating accumulator.
;; - DEFSTR, DEFINT, DEFSNG and DEFDBL fill DEFTBL through DEFCON. INTIDX and INTID2 read a non-negative integer,
;;   and FCERR is the Illegal function call error.
;; - LINSPC, LINGET and LINGT2 read a line number, taking the embedded line-number and line-pointer constants.
;; - RUN, GOSUB, GOTO (GOTO2 finds the line and changes its number in the text into a pointer), RETURN, DATA and
;;   REM (which skip to the end of the statement or line), LET (with LETCN2 and INPCOM, which INPUT and `READ` share),
;;   ON ERROR GOTO and ON ... GOTO/GOSUB, RESUME, ERROR, AUTO, and IF with its ELSE search (FALSIF).
;;
;; Runs at $11BF-$1693. The main entry points are NEWSTT, GONE, CHRGTR, LINGET and the ST_ handlers in STMDSP.

;; Runs FOR: assigns the start value, drops a loop left by this same FOR, pushes a FOR entry and runs its NEXT.
;;
;; The start value is converted to the loop variable's type and kept in FVALSV. An entry already on the
;; stack for the same variable is dropped, with everything above it, only when it was made by this same FOR
;; statement (its end-of-statement pointer equals ENDFOR). The new entry holds, from the top: the FOR token, the
;; loop variable's address, the text pointer at the NEXT, the loop type (B, negative for integer) and step sign
;; (C), the step, the limit, the FOR's line number and the text pointer after the FOR statement. Integer loops
;; keep two-byte step and limit values; strings and double precision give a TM error. FOR then scans ahead to
;; the matching NEXT (an FN error if there is none) and jumps to <NEXTS>, which tests the loop before its first
;; pass.
;;
;; In:    HL = the text, at the loop variable
;; Errors: SN, TM, FN, OM
;; Also: ST_FOR (L2BAS)
.proc ForStatement
    LD A,$64                        ; 100: subscripted variables are not allowed
    LD [SubscriptMode],A
    CALL PTRGET                     ; DE = the loop variable's address
    CALL SYNCHR                     ; an equals sign must follow
    .byte TOKEN_EQUAL                  ; the = token
    PUSH DE                         ; keep the variable's address
    EX DE,HL
    LD [Work],HL                    ; and in TEMP, for later
    EX DE,HL
    LD A,[ValueType]                   ; the loop variable's type
    PUSH AF
    CALL FRMEVL                     ; the start value
    POP AF                          ; A = the loop variable's type
    PUSH HL
    CALL DOCNVF                     ; convert the start value to the loop's type
    LD HL,ForStart                    ; FVALSV, where NEXT finds the start value
    CALL MOVMF                      ; store the FAC there
    POP HL                          ; HL = the text pointer
    POP DE                          ; DE = the loop variable's address
    POP BC                          ; drop the return to NEWSTT
    PUSH HL
    CALL DataStatement                    ; HL = the end of the FOR statement
    LD [ForText],HL                  ; to recognize an entry from this same FOR
    LD HL,$0002                     ; HL = the stack above the text pointer
    ADD HL,SP
.endproc

;; Looks for a FOR entry on the loop variable DE made by this same FOR, and drops it with everything above it.
;; Also: LPFORM (GWBAS)
.proc FindSameFor
    CALL FindForFrame::NextFrame                     ; the next FOR entry on the variable in DE
    JP NZ,PushFor                     ; none: nothing to drop
    ADD HL,BC                       ; HL = past the matching entry
    PUSH DE                         ; keep the variable's address
    DEC HL
    LD D,[HL]                       ; DE = the entry's end-of-FOR text pointer, its last word
    DEC HL
    LD E,[HL]
    INC HL
    INC HL
    PUSH HL
    LD HL,[ForText]
    CALL DCOMPR                     ; COMPAR: made by this FOR statement?
    POP HL
    POP DE
    JP NZ,FindSameFor                    ; another FOR on the variable: keep looking
    POP DE                          ; DE = the text pointer
    LD SP,HL                        ; drop the old entry and everything above it
    LD [StatementStack],HL
    .byte $0E                       ; LD C,n: skips the POP DE
.endproc

;; Builds the new FOR entry on the stack, from the line number down to the step, and runs the loop's NEXT.
;; Also: NOTOL (GWBAS)
.proc PushFor
    POP DE                          ; DE = the text pointer
    EX DE,HL
    LD C,$08                        ; room for 16 bytes
    CALL GETSTK
    PUSH HL
    LD HL,[ForText]
    EX [SP],HL                      ; stack the end of the FOR statement
    PUSH HL
    LD HL,[CurrentLine]
    EX [SP],HL                      ; stack the FOR's line number
    CALL SYNCHR                     ; TO must follow
    .byte TOKEN_TO                     ; the TO token
    CALL GETYPR                     ; the loop variable's type
    JP Z,TypeMismatchError                      ; strings cannot be loop variables
    JP NC,TypeMismatchError                     ; nor can double precision
    PUSH AF                         ; keep the integer (negative) or single flag
    CALL FRMEVL                     ; the limit
    POP AF
    PUSH HL
    JP P,PushSingleLimit                     ; positive: a single-precision loop
    CALL FN_CINT                    ; FRCINT: HL = the integer limit
    EX [SP],HL                      ; stack the limit, HL = the text
    LD DE,$0001                     ; the default STEP of 1
    LD A,[HL]
    CP TOKEN_STEP                      ; the STEP token
    CALL Z,GETINT                   ; DE = the step
    PUSH DE                         ; stack the step
    PUSH HL
    EX DE,HL
    CALL ISIGN                      ; A = the sign of the step
    JP FinishFor
.endproc

;; Stacks the single-precision limit and step of a FOR, and the step's sign.
;; Also: SNGFOR (GWBAS)
.proc PushSingleLimit
    CALL FN_CSNG                    ; FRCSNG
    CALL MOVRF                      ; BCDE = the limit
    POP HL                          ; HL = the text
    PUSH BC                         ; stack the limit
    PUSH DE
    LD BC,$8100                     ; BCDE = 1.0, the default step
    LD D,C
    LD E,D
    LD A,[HL]
    CP TOKEN_STEP                      ; the STEP token
    LD A,$01                        ; the sign of the default step
    JP NZ,FinishFor::PushStep
    CALL FRMCHK                     ; the step
    PUSH HL
    CALL FN_CSNG                    ; FRCSNG
    CALL MOVRF                      ; BCDE = the step
    CALL SIGN                       ; A = the sign of the step
.endproc

;; Finishes the FOR entry: the step, the type and sign word, the NEXT's text pointer, the variable and the token.
;; Also: STPSGN (GWBAS)
.proc FinishFor
    POP HL                          ; HL = the text
    ;; Also: ONEON (GWBAS)
    PushStep:
    PUSH BC                         ; with DE, the single-precision step; filler for an integer
    PUSH DE
    LD C,A                          ; C = the sign of the step
    CALL GETYPR                     ; negative for an integer loop
    LD B,A
    PUSH BC                         ; stack the type and sign
    DEC HL
    CALL GetNextCharacter
    JP NZ,SyntaxError                     ; the FOR statement must end here
    CALL NXTSCN                     ; find the matching NEXT, else an FN error
    CALL GetNextCharacter                     ; the first character after NEXT
    PUSH HL                         ; stack the NEXT's text pointer
    PUSH HL
    LD HL,[NextScanLine]                  ; the NEXT's line becomes the current one
    LD [CurrentLine],HL
    LD HL,[Work]
    EX [SP],HL                      ; stack the loop variable's address
    LD B,TOKEN_FOR                     ; the FOR token tags the entry
    PUSH BC
    INC SP                          ; only the token byte stays pushed
    PUSH AF                         ; the character after NEXT
    PUSH AF                         ; stands in for the return to NEWSTT
    JP NEXTS                        ; test the loop before its first pass
.endproc

;; Pushes the FOR token back onto the entry NEXT keeps, and goes on to the next statement.
;; Also: NXTCON (GWBAS)
.proc ContinueFor
    LD B,TOKEN_FOR                     ; the FOR token
    PUSH BC
    INC SP                          ; only the token byte stays pushed
.endproc

;; Runs the next statement: checks the console, moves to the next line at a line's end and traces it under TRON.
;;
;; Every statement returns here. The console status routine, which Init.asm puts in
;; <NextStatement::StatusCall>, says whether a key is waiting; if one is, the console routine
;; at <CNTCCN> reads it, pausing on Control-S and stopping on Control-C.
;; At the end of the program (a zero link) it ends through PRGEND.
;;
;; In:    HL = the text, at the colon or zero that ended the last statement
;; Errors: SN
;; Entry: NextLine = starts the line whose link HL points to, for an ON ERROR GOTO handler (ERRMOR)
;; Also: NEWSTT (GWBAS)
.proc NextStatement
    PUSH HL
    CALL $0000                      ; the console status, patched by Init: A = nonzero for a key
    ;; The console status routine NEWSTT calls, set by Init.asm
    StatusCall = * - 2
    POP HL
    OR A
    CALL NZ,CNTCCN                  ; a key: Control-S pauses, Control-C stops
    LD [StatementText],HL                  ; where CONT and errors find the statement
    EX DE,HL
    LD HL,$0000
    ADD HL,SP
    LD [StatementStack],HL                  ; the stack to recover after an error
    EX DE,HL
    LD A,[HL]
    CP $3A                          ; a colon: another statement on this line
    JP Z,ExecuteStatement
    OR A
    JP NZ,SyntaxError                     ; anything but the end of the line is a syntax error
    INC HL                          ; HL = the next line's link
    ;; Also: GONE4 (GWBAS)
    NextLine:
    LD A,[HL]
    INC HL
    OR [HL]
    JP Z,EndOfProgram                     ; a zero link: the program has run out
    INC HL
    LD E,[HL]                       ; DE = the new line's number
    INC HL
    LD D,[HL]
    EX DE,HL
    LD [CurrentLine],HL                  ; the line being executed
    LD A,[TraceMode]                   ; is TRON on?
    OR A
    JP Z,AfterTrace
    PUSH DE                         ; keep the text pointer
    LD A,$5B                        ; the line number is shown in brackets
    CALL OUTDO
    CALL LINPRT
    LD A,$5D
    CALL OUTDO
    POP DE
.endproc

;; Restores the text pointer after the trace and executes the statement.
;; Also: NOTTRC (L2BAS)
.proc AfterTrace
    EX DE,HL
.endproc

;; Gets the first character of a statement and executes it, returning to NEWSTT afterwards.
;;
;; In:    HL = the text, just before the statement
;; Also: GONE (GWBAS)
.proc ExecuteStatement
    CALL GetNextCharacter                     ; A = the statement's first character
    LD DE,NextStatement                    ; NEWSTT is every statement's return address
    PUSH DE
    RET Z                           ; an empty statement does nothing
.endproc

;; Dispatches the statement token in A through STMDSP; other characters start an implied LET.
;;
;; The handler is entered through CHRGTR's RET, with the character after the token in A and its flags. Tokens
;; past the statements go to <ISMID>, for a MID$ assignment.
;;
;; In:    A = the statement's first character, HL = the text at it
;; Also: GONE2 (GWBAS)
.proc DispatchStatement
    SUB TOKEN_END                      ; the first statement token, END
    JP C,LetStatement                        ; not a keyword: an assignment without LET
    CP TOKEN_RESET-TOKEN_END+1            ; past the last statement token
    JP NC,ISMID                     ; maybe a MID$ assignment
    RLCA                            ; two bytes per entry of STMDSP
    LD C,A
    LD B,$00
    EX DE,HL
    LD HL,StatementTable
    ADD HL,BC
    LD C,[HL]
    INC HL
    LD B,[HL]
    PUSH BC                         ; the handler becomes the return address
    EX DE,HL                        ; HL = the text, then fetch the next character
.endproc

;; Fetches the next character of the program text, skipping blanks and reading embedded constants.
;;
;; An embedded constant comes back as its token, with HL at NUMCON, a stand-in text whose next fetch returns to
;; the text after the constant (CONTXT); the constant itself is in CONLO, and CONFC1 moves it into the FAC.
;;
;; In:    HL = the text, just before the character
;; Out:   HL = the text at the character, A = the character, carry = set for a digit,
;;        zero = set for the end of a statement (a colon or zero)
;; Entry: CurrentCharacter = fetches the character at HL
;; Also: CHRGTR (GWBAS)
.proc GetNextCharacter
    INC HL
    ;; Also: CHRGT2 (GWBAS)
    CurrentCharacter:
    LD A,[HL]
    CP $3A
    RET NC                          ; not a digit or below: a colon gives zero
.endproc

;; Finishes CHRGTR for characters below the colon: skips blanks, reads constants, flags digits and the end.
;; Also: CHRCON (GWBAS)
.proc ReadBelowColon
    CP $20
    JP Z,GetNextCharacter                     ; spaces are skipped
    JP NC,ClassifyCharacter                    ; a printable character: is it a digit?
    OR A
    RET Z                           ; the end of the line
    CP OCTAL_CONSTANT                       ; OCTAL_CONSTANT: below it, tabs and line feeds
    JP C,SkipLayout
    CP CONSTANT_REREAD                       ; CONSTANT_REREAD: rescanning a constant already read
    JP NZ,ReadConstant
    LD A,[ConstantToken]                   ; the constant's token again
    OR A                            ; neither zero nor carry
    RET
.endproc

;; Reads the embedded constant whose token is in A, or passes over one (<CONSTANT_SCANNED>) already read.
;; Also: NTRSCC (GWBAS)
.proc ReadConstant
    CP CONSTANT_SCANNED                       ; CONSTANT_SCANNED: go past the constant
    JP Z,ResumeText
    PUSH AF                         ; keep the token to return
    INC HL                          ; HL = the constant's value
    LD [ConstantToken],A
    SUB INTEGER_CONSTANT                      ; INTEGER_CONSTANT and above: integer, single and double constants
    JP NC,SaveEmbedded
    SUB (SMALL_INTEGER-INTEGER_CONSTANT) & $FF       ; the digits 0 to 9, in the token
    JP NC,SmallInteger
    CP (SHORT_INTEGER-SMALL_INTEGER) & $FF        ; a one-byte integer
    JP NZ,ReadTwoBytes                    ; else a line number or pointer, two bytes
    LD A,[HL]
    INC HL
.endproc

;; Saves a small integer constant in A as the integer constant in CONLO.
;; Also: ONEI (GWBAS)
.proc SmallInteger
    LD [ConstantText],HL                  ; the text after the constant
    LD H,$00
    ;; Also: ONEI2 (GWBAS)
    StoreSmallInteger:
    LD L,A
    LD [ConstantLow],HL
    LD A,$02                        ; an integer
    LD [ConstantType],A
    LD HL,ClassifyCharacter::ConstantStandIn                    ; the stand-in text
    POP AF                          ; A = the token
    OR A                            ; neither zero nor carry
    RET
.endproc

;; Reads a two-byte integer, line number or line pointer constant.
;; Also: FRCINC (GWBAS)
.proc ReadTwoBytes
    LD A,[HL]                       ; the low byte
    INC HL
    INC HL
    LD [ConstantText],HL                  ; past the constant
    DEC HL
    LD H,[HL]                       ; the high byte
    JP SmallInteger::StoreSmallInteger
.endproc

;; Moves the constant last read into the FAC and fetches the character after it.
;;
;; Out:   HL = the text at the character after the constant, A = that character
;; Also: CONFAC (GWBAS)
.proc LoadSavedConstant
    CALL LoadConstant
.endproc

;; Continues the fetch at the text after an embedded constant.
;; Also: CONSCN (GWBAS)
.proc ResumeText
    LD HL,[ConstantText]
    JP GetNextCharacter::CurrentCharacter
.endproc

;; Copies an integer, single or double constant into CONLO, setting CONTYP.
;; Also: MAKTKN (GWBAS)
.proc SaveEmbedded
    INC A                           ; 0, 1 or 3 become the type: 2, 4 or 8
    RLCA
    LD [ConstantType],A
    PUSH DE
    PUSH BC
    LD DE,ConstantLow
    EX DE,HL
    LD B,A                          ; the value's length
    CALL MOVE1                      ; copy it from the text
    EX DE,HL                        ; HL = the text after the constant
    POP BC
    POP DE
    LD [ConstantText],HL
    POP AF                          ; A = the token
    LD HL,ClassifyCharacter::ConstantStandIn                    ; the stand-in text
    OR A                            ; neither zero nor carry
    RET
.endproc

;; Skips tabs and line feeds, and returns other control characters as they are.
;; Also: NOTCON (GWBAS)
.proc SkipLayout
    CP $09                          ; a tab or line feed is skipped
    JP NC,GetNextCharacter
.endproc

;; Sets carry for a digit and zero for a zero byte.
;; Also: NOTLFT (GWBAS)
.proc ClassifyCharacter
    CP $30
    CCF                             ; carry for a digit
    INC A
    DEC A                           ; zero for the zero byte
    RET

    ;; The stand-in text CHRGTR leaves HL at after an embedded constant: <CONSTANT_REREAD> to see the constant again,
    ;;   then
    ;; <CONSTANT_SCANNED> to go past it.
    ;; Also: NUMCON (GWBAS)
    ConstantStandIn:
    .byte $1E, $10
.endproc

;; Moves the constant last read by CHRGTR into the FAC, a line number or pointer as a single-precision line number.
;;
;; Out:   VALTYP = the constant's type, FACLO = the value in the FAC (DFACLO for a double)
;; Also: CONFC1 (GWBAS)
.proc LoadConstant
    LD A,[ConstantToken]
    CP LINE_NUMBER+1                     ; above LINE_NUMBER: a number
    JP NC,MoveConstant
    CP LINE_POINTER                       ; below LINE_POINTER: a number
    JP C,MoveConstant
    LD HL,[ConstantLow]
    JP NZ,FloatLine                    ; LINE_NUMBER: HL is the line number
    INC HL                          ; LINE_POINTER: get the number from the line
    INC HL
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    ;; Also: FLTLIN (GWBAS)
    FloatLine:
    JP INEG2                        ; float the unsigned line number
.endproc

;; Moves a numeric constant from CONLO into the FAC.
;; Also: NTLINE (GWBAS)
.proc MoveConstant
    LD A,[ConstantType]
    LD [ValueType],A
    CP $08
    JP Z,MoveDouble                     ; double precision
    LD HL,[ConstantLow]
    LD [AccumulatorLow],HL
    LD HL,[ConstantLow+2]
    LD [AccumulatorHigh],HL
    RET
.endproc

;; Moves a double-precision constant from CONLO into the FAC.
;; Also: CONFDB (GWBAS)
.proc MoveDouble
    LD HL,ConstantLow
    JP VMOVFM
.endproc

;; Runs DEFSTR: makes variables starting with the given letters strings by default.
;; Also: ST_DEFSTR (L2BAS)
.proc DefString
    LD E,$03                        ; 3 = string
    .byte $01                       ; LD BC,nn: skips the next instruction
.endproc

;; Runs DEFINT: makes variables starting with the given letters integers by default.
;; Also: ST_DEFINT (L2BAS)
.proc DefInteger
    LD E,$02                        ; 2 = integer
    .byte $01                       ; LD BC,nn: skips the next instruction
.endproc

;; Runs DEFSNG: makes variables starting with the given letters single precision by default.
;; Also: ST_DEFSNG (L2BAS)
.proc DefSingle
    LD E,$04                        ; 4 = single precision
    .byte $01                       ; LD BC,nn: skips the next instruction
.endproc

;; Runs DEFDBL: makes variables starting with the given letters double precision by default.
;; Also: ST_DEFDBL (L2BAS)
.proc DefDouble
    LD E,$08                        ; 8 = double precision
.endproc

;; Sets the default type of each letter or letter range in the list to the type code in E.
;;
;; In:    E = the type code (2 integer, 3 string, 4 single, 8 double), HL = the text, at the first letter
;; Errors: SN
;; Also: DEFCON (GWBAS)
.proc DefineRange
    CALL ISLET                      ; carry when not a letter
    LD BC,SyntaxError                     ; the return for an error
    PUSH BC
    RET C                           ; a letter must start the range
    SUB $41                         ; C = the first letter as an index from A
    LD C,A
    LD B,A                          ; B = the last letter, the same for one letter
    CALL GetNextCharacter
    CP TOKEN_MINUS                     ; the minus token makes a range
    JP NZ,StoreLetter
    CALL GetNextCharacter
    CALL ISLET                      ; a letter must end the range
    RET C
    SUB $41                         ; B = the last letter as an index
    LD B,A
    CALL GetNextCharacter
.endproc

;; Stores the type code in E for the letters from C to B in DEFTBL.
;; Also: NOTRNG (GWBAS)
.proc StoreLetter
    LD A,B
    SUB C
    RET C                           ; a backward range is a syntax error
    INC A                           ; A = how many letters to set
    EX [SP],HL                      ; drop the error return, keep the text pointer
    LD HL,DefaultTypes
    LD B,$00                        ; BC = the first letter's index
    ADD HL,BC
.endproc

;; Stores E in A entries of DEFTBL, then moves on to the next letter range after a comma.
;; Also: LPDCHG (GWBAS)
.proc FillLetters
    LD [HL],E
    INC HL
    DEC A
    JP NZ,FillLetters
    POP HL                          ; HL = the text
    LD A,[HL]
    CP $2C                          ; a comma brings another range
    RET NZ
    CALL GetNextCharacter
    JP DefineRange
.endproc

;; Gets the next character and evaluates a non-negative integer into DE, else an FC error.
;;
;; In:    HL = the text, just before the expression
;; Out:   DE = the integer, HL = the text after it
;; Errors: FC, and the expression's errors
;; Also: INTIDX (GWBAS)
.proc ReadIndex
    CALL GetNextCharacter
.endproc

;; Evaluates a non-negative integer expression into DE, else an FC error.
;;
;; In:    HL = the text, at the expression
;; Out:   DE = the integer, HL = the text after it
;; Errors: FC, and the expression's errors
;; Also: INTID2 (GWBAS)
.proc EvaluateIndex
    CALL GETIN2                     ; DE = the integer, negative for a negative one
    RET P
.endproc

;; Reports an FC (Illegal function call) error.
;; Also: FCERR (GWBAS)
.proc IllegalFunctionCall
    LD E,ERROR_ILLEGAL_FUNCTION_CALL                     ; ERRFC
    JP ReportError
.endproc

;; Reads a line number at HL into DE, accepting a period for the current line (DOT).
;;
;; In:    HL = the text, at the line number
;; Out:   DE = the line number, HL = the text at the character after it, A = that character,
;;        zero = set for the end of the statement
;; Also: LINSPC (GWBAS)
.proc ReadLineOrDot
    LD A,[HL]
    CP $2E                          ; a period means the current line
    EX DE,HL
    LD HL,[EditLine]                     ; DE = the line last entered, listed or in error
    EX DE,HL
    JP Z,GetNextCharacter                     ; skip the period
.endproc

;; Reads a line number into DE, taking an embedded line number or line pointer constant as it is.
;;
;; A number is read digit by digit up to 65529; a digit that would take it further is left as the terminator,
;; for the caller to give a syntax error. After a constant, CONSAV holds its token. <LINE_NUMBER> leaves the line
;; number in DE; <LINE_POINTER> leaves the line's address less one. After digits CONSAV is zero.
;;
;; In:    HL = the text, at the line number
;; Out:   DE = the line number, or the address less one for <LINE_POINTER>, HL = the text after it,
;;        A = that character, zero = set for the end of the statement
;; Entry: ReadEmbeddedLine = starts at the character after HL, TakeConstant = takes the embedded line number in CONLO
;; Also: LINGET (GWBAS)
.proc ReadLineNumber
    DEC HL
    ;; Also: LINGT2 (GWBAS)
    ReadEmbeddedLine:
    CALL GetNextCharacter
    CP LINE_NUMBER                       ; LINE_NUMBER: an embedded line number
    JP Z,TakeConstant
    CP LINE_POINTER                       ; LINE_POINTER: a line already converted to a pointer
    ;; Also: LINGT3 (GWBAS)
    TakeConstant:
    EX DE,HL
    LD HL,[ConstantLow]                   ; the constant's value
    EX DE,HL
    JP Z,GetNextCharacter                     ; a constant: fetch the character after it
    XOR A
    LD [ConstantToken],A                   ; CONSAV = 0: no constant, so GOTO2 leaves the text alone
    DEC HL
    LD DE,$0000                     ; the number so far
.endproc

;; Adds the next digit to the line number in DE.
;; Also: MORLIN (GWBAS)
.proc AddDigit
    CALL GetNextCharacter
    RET NC                          ; not a digit: done
    PUSH HL
    PUSH AF                         ; keep the digit
    LD HL,$1998                     ; 6552: another digit could pass 65529
    CALL DCOMPR                     ; COMPAR
    JP C,FinishLineNumber                     ; too big: leave the digit for a syntax error
    LD H,D
    LD L,E
    ADD HL,DE                       ; HL = the number times 2
    ADD HL,HL                       ; times 4
    ADD HL,DE                       ; times 5
    ADD HL,HL                       ; times 10
    POP AF
    SUB $30                         ; the digit's value
    LD E,A
    LD D,$00
    ADD HL,DE
    EX DE,HL                        ; DE = the new number
    POP HL
    JP AddDigit
.endproc

;; Restores the digit's flags and the text pointer, ending the line number at the digit.
;; Also: POPHSR (GWBAS)
.proc FinishLineNumber
    POP AF
    POP HL
    RET
.endproc

;; Runs RUN: runs the program from its start or from a line, or loads and runs a file (<LRUN>).
;;
;; In:    A = the character after RUN, zero = set for the end of the statement, HL = the text at it
;; Also: ST_RUN (L2BAS)
.proc RunStatement
    JP Z,RUNC                       ; no argument, run from the start
    CP LINE_NUMBER                       ; LINE_NUMBER: a line number
    JP Z,ClearAndGoto
    CP LINE_POINTER
    JP NZ,LRUN                      ; a file name
.endproc

;; Clears the variables and the stack, then goes to the line number at HL, returning to NEWSTT.
;; Also: CONRUN (GWBAS)
.proc ClearAndGoto
    CALL CLEARC                     ; keeps only HL
    LD BC,NextStatement
    JP PushAndGoto
.endproc

;; Runs GOSUB: pushes a GOSUB entry with the text pointer and line number, then goes to the line.
;;
;; The entry is the GOSUB token, the line number of the GOSUB and the text pointer after its line number.
;;
;; In:    HL = the text, at the line number
;; Errors: SN, UL, OM
;; Also: ST_GOSUB (L2BAS)
.proc GosubStatement
    LD C,$03                        ; room for 6 bytes
    CALL GETSTK
    CALL ReadLineNumber                     ; DE = the line number
    POP BC                          ; BC = the return to NEWSTT
    PUSH HL                         ; the text, to continue after RETURN
    PUSH HL
    LD HL,[CurrentLine]
    EX [SP],HL                      ; stack the line of the GOSUB
    LD A,TOKEN_GOSUB                   ; the GOSUB token tags the entry
    PUSH AF
    INC SP                          ; only the token byte stays pushed
    PUSH BC
    JP GotoLine
.endproc

;; Pushes the return address in BC and goes to the line number in the text.
;; Also: RUNC2 (GWBAS)
.proc PushAndGoto
    PUSH BC
.endproc

;; Runs GOTO: reads a line number and continues the program at that line.
;;
;; In:    HL = the text, at the line number
;; Errors: SN, UL
;; Also: ST_GOTO (L2BAS)
.proc GotoStatement
    CALL ReadLineNumber
.endproc

;; Goes to the line DE, searching from the next line when it lies ahead, and makes the text's number a pointer.
;;
;; A line-pointer constant (CONSAV = <LINE_POINTER>) is used at once. A line-number constant is looked up, and the text
;; then gets a pointer to the line in its place (<CONCH2>), so the next GOTO there needs no search.
;;
;; In:    DE = the line number, or the line's address less one for <LINE_POINTER>, CONSAV = the constant's token,
;;        HL = the text after it
;; Out:   HL = the line, just before its link, for NEWSTT
;; Errors: SN, UL
;; Also: GOTO2 (GWBAS)
.proc GotoLine
    LD A,[ConstantToken]                   ; what LINGET read
    CP LINE_POINTER                       ; LINE_POINTER: DE is the address less one
    EX DE,HL
    RET Z                           ; go straight on there
    CP LINE_NUMBER                       ; LINE_NUMBER: the only other choice
    JP NZ,SyntaxError
    EX DE,HL
    PUSH HL
    LD HL,[ConstantText]                  ; just after the constant
    EX [SP],HL                      ; stack it, HL = the text
    CALL RemStatement                     ; HL = the end of the line, keeping DE
    INC HL                          ; HL = the next line
    PUSH HL
    LD HL,[CurrentLine]
    CALL DCOMPR                     ; COMPAR: is the target after the current line?
    POP HL
    CALL C,FindLine::NextProgramLine                     ; ahead, search from the next line
    CALL NC,FindLine                  ; behind, or not found, search from the start
    JP NC,UndefinedLine                     ; no such line
    DEC BC                          ; BC = the zero ending the line before
    LD A,LINE_POINTER
    LD [LinePointers],A                   ; the program now has line pointers
    POP HL                          ; HL = just after the constant
    CALL CONCH2                     ; change the constant to a pointer
    LD H,B
    LD L,C
    RET
.endproc

;; Reports a UL (Undefined line number) error.
;; Also: USERR (GWBAS)
.proc UndefinedLine
    LD E,ERROR_UNDEFINED_LINE                     ; ERRUS
    JP ReportError
.endproc

;; Runs RETURN: pops the stack to the latest GOSUB entry and continues after that GOSUB, or gives an RG error.
;;
;; In:    zero = set for the end of the statement
;; Errors: RG
;; Also: ST_RETURN (L2BAS)
.proc ReturnStatement
    RET NZ                          ; RETURN takes no argument
    LD D,$FF                        ; a variable no FOR entry matches
    CALL FindForFrame                     ; past all the FOR entries
    LD SP,HL                        ; drop them
    LD [StatementStack],HL
    CP TOKEN_GOSUB                     ; the GOSUB token?
    LD E,ERROR_RETURN_WITHOUT_GOSUB                     ; ERRRG
    JP NZ,ReportError                     ; no GOSUB is active
    POP HL                          ; HL = the line of the GOSUB
    LD [CurrentLine],HL
    LD HL,NextStatement
    EX [SP],HL                      ; HL = the text after the GOSUB's line number
    .byte $3E                       ; LD A,n: skips the POP HL
.endproc

;; Pops the text pointer into HL and skips to the end of the statement.
;; Also: DATAH (GWBAS)
.proc SkipFromStack
    POP HL
.endproc

;; Runs DATA: skips to the end of the statement, passing over quoted strings.
;;
;; Inside quotes a colon does not end the statement; only the end of the line does. The closing quote returns
;; the scan to looking for a colon. IF tokens outside quotes are counted in D, so a false IF can find its ELSE
;; (FALSIF).
;;
;; In:    HL = the text
;; Out:   HL = the text at the colon or zero, A = it, zero = set, D = D plus the IFs passed
;; Uses:  BC
;; Also: ST_DATA (L2BAS)
.proc DataStatement
    .byte $01                       ; LD BC,nn: C = the colon, B = $0E
    .byte $3A
.endproc

;; Runs REM: skips to the end of the line, passing over quoted strings.
;;
;; In:    HL = the text
;; Out:   HL = the text at the zero ending the line, A = 0, zero = set
;; Uses:  BC
;; Keeps: DE
;; Also: ST_REM (L2BAS)
.proc RemStatement
    .byte $0E                       ; LD C,n: C = 0 for REM, which ends only at the line's end
    NOP
    LD B,$00                        ; inside-quote terminator; SwapQuote moves it to C
.endproc

;; Trades the terminators in B and C, at a quote.
;; Also: EXCHQT (GWBAS)
.proc SwapQuote
    LD A,C
    LD C,B
    LD B,A
    ;; Also: REMER (GWBAS)
    StepBack:
    DEC HL                          ; undo CHRGTR's step
    ;; Also: REMER1 (GWBAS)
    NextRemarkByte:
    CALL GetNextCharacter
    OR A
    RET Z                           ; the end of the line
    CP B
    RET Z                           ; the terminator, unless in quotes
    INC HL
    CP '"'                          ; a quote trades the terminators
    JP Z,SwapQuote
    INC A                           ; $FF: a function token, skip its number
    JP Z,NextRemarkByte
    SUB TOKEN_IF+1                     ; the IF token
    JP NZ,StepBack
    CP B                            ; carry for DATA outside quotes
    ADC A,D                         ; which counts the IFs in D
    LD D,A
    JP StepBack
.endproc

;; Assigns the FAC to the variable on the stack, with the variable's type minus 3 (from <GETYPR>) pushed above it.
;;
;; Microsoft's entry for a caller that has the type from <GETYPR>. Disk1.asm's LINE INPUT # pushes this address
;; and returns into it.
;;
;; In:    HL = the text
;; Also: LETCON (GWBAS)
.proc AssignFromStack
    POP AF
    ADD A,$03                       ; A = the variable's type
    JP AssignValue
.endproc

;; Runs LET: evaluates the expression after the equals sign and assigns it to the variable.
;;
;; In:    HL = the text, at the variable's name
;; Out:   DE = the variable's address, HL = the text after the expression
;; Errors: SN, TM, and the expression's errors
;; Also: LET (GWBAS)
.proc LetStatement
    CALL PTRGET                     ; DE = the variable's address
    CALL SYNCHR                     ; an equals sign must follow
    .byte TOKEN_EQUAL                  ; the = token
    EX DE,HL
    LD [Work],HL                    ; for FOR, and user functions
    EX DE,HL
    PUSH DE                         ; keep the variable's address
    LD A,[ValueType]                   ; the variable's type
    PUSH AF
    CALL FRMEVL                     ; the value to assign
    POP AF
.endproc

;; Assigns the FAC to the variable whose address is on the stack, converting it to the type in A.
;;
;; A string is copied into string space when its text is in a buffer or belongs to another variable; a literal
;; in the program or a temporary's string is used where it is.
;;
;; In:    A = the variable's type, HL = the text
;; Out:   DE = the variable's address, HL = the text
;; Entry: CompareTypes = with the variable's address in HL and the text on the stack, WithoutConversion = with no
;;   conversion
;; Also: LETCN2 (GWBAS)
.proc AssignValue
    EX [SP],HL                      ; HL = the variable, stack the text
    ;; Also: INPCOM (GWBAS)
    CompareTypes:
    LD B,A
    LD A,[ValueType]                   ; the value's type
    CP B
    LD A,B
    JP Z,ValueAddress                     ; the same: no conversion
    CALL DOCNVF                     ; convert to the variable's type
    ;; Also: LETCN4 (GWBAS)
    WithoutConversion:
    LD A,[ValueType]
    ;; Also: LETCN5 (GWBAS)
    ValueAddress:
    LD DE,AccumulatorLow                     ; where integers and singles are
    CP $05
    JP C,AssignTyped
    LD DE,AccumulatorDoubleLow                    ; where doubles are
    ;; Also: LETCN6 (GWBAS)
    AssignTyped:
    PUSH HL                         ; keep the variable's address
    CP $03
    JP NZ,CopyBytes                    ; numbers are copied straight in
    LD HL,[AccumulatorLow]                   ; the string's descriptor
    PUSH HL
    INC HL
    LD E,[HL]                       ; DE = the string's text
    INC HL
    LD D,[HL]
    LD HL,[ProgramStart]
    CALL DCOMPR                     ; COMPAR: below the program, in a buffer?
    JP NC,CopyBufferString                    ; buffer text must be copied
    LD HL,[ArraysEnd]
    CALL DCOMPR                     ; COMPAR: below the string space, a literal in the program?
    POP DE                          ; DE = the descriptor
    JP NC,FinishString                    ; literals are pointed at, not copied
    LD HL,NewDescriptor
    CALL DCOMPR                     ; COMPAR: a temporary descriptor?
    JP NC,FinishString                    ; a temporary's string can be used as it is
    .byte $3E                       ; LD A,n: skips the POP DE
.endproc

;; Copies a string to string space, for a string in a buffer or another variable's string.
;; Also: INBUFC (GWBAS)
.proc CopyBufferString
    POP DE                          ; DE = the descriptor
    CALL FRETMS                     ; free the temporary
    EX DE,HL
    CALL STRCPY                     ; copy the string
.endproc

;; Frees the temporary descriptor and stores the string's descriptor in the variable.
;; Also: DNTCPY (GWBAS)
.proc FinishString
    CALL FRETMS                     ; free the temporary, keeping its string
    EX [SP],HL                      ; HL = the variable
.endproc

;; Copies the value or descriptor at DE into the variable at HL, and gets back the text pointer.
;; Also: COPNUM (GWBAS)
.proc CopyBytes
    CALL VMOVE                      ; VALTYP bytes from DE to HL
    POP DE                          ; DE = the variable's address, for FOR
    POP HL                          ; HL = the text
    RET
.endproc

;; Runs ON: sets the error trap line for ON ERROR GOTO, or dispatches ON n GOTO and ON n GOSUB.
;;
;; In:    A = the character after ON, HL = the text at it
;; Errors: SN, UL, FC
;; Also: ST_ON (L2BAS)
.proc OnStatement
    CP TOKEN_ERROR                     ; the ERROR token
    JP NZ,OnGoto
    CALL GetNextCharacter
    CALL SYNCHR                     ; GOTO must follow ON ERROR
    .byte TOKEN_GOTO                   ; the GOTO token
    CALL ReadLineNumber                     ; DE = the trap line
    LD A,D
    OR E
    JP Z,SetTrap                     ; line 0 turns the trap off
    CALL PushAndFindLine                     ; BC = the line, carry when it exists
    LD D,B                          ; DE = the line's address
    LD E,C
    POP HL                          ; HL = the text
    JP NC,UndefinedLine                     ; no such line
.endproc

;; Stores the error trap line; turning the trap off inside a trap routine reports the pending error.
;; Also: RESTRP (GWBAS)
.proc SetTrap
    EX DE,HL
    LD [ErrorTrap],HL                  ; the trap line's address, zero for none
    EX DE,HL
    RET C                           ; a trap set: done
    LD A,[InErrorHandler]                   ; in a trap routine?
    OR A
    LD A,E
    RET Z                           ; no: just turned off
    LD A,[LastError]                   ; the error being trapped is reported now
    LD E,A
    JP ReportError::HandlerReturn
.endproc

;; Runs ON n GOTO or ON n GOSUB: dispatches the nth line number, or goes on if there is none.
;; Also: NTOERR (GWBAS)
.proc OnGoto
    CALL GETBYT                     ; E = n
    LD A,[HL]
    LD B,A                          ; B = the GOTO or GOSUB token
    CP TOKEN_GOSUB                     ; the GOSUB token
    JP Z,CountLine
    CALL SYNCHR                     ; otherwise it must be GOTO
    .byte TOKEN_GOTO                   ; the GOTO token
    DEC HL
    ;; Also: ISGOSU (GWBAS)
    CountLine:
    LD C,E                          ; C counts down to the line number
    ;; Also: LOOPON (GWBAS)
    NextOnLine:
    DEC C
    LD A,B                          ; the nth one: run the GOTO or GOSUB from here
    JP Z,DispatchStatement
    CALL ReadLineNumber::ReadEmbeddedLine                     ; skip a line number
    CP $2C
    RET NZ                          ; no more: carry on after ON
    JP NextOnLine
.endproc

;; Runs RESUME: leaves an error trap, continuing at the failing statement, the next one or a line.
;;
;; In:    HL = the text after RESUME, zero = set for the end of the statement
;; Errors: RESUME without error (REERR) outside a trap, SN, UL
;; Also: ST_RESUME (L2BAS)
.proc ResumeStatement
    LD DE,InErrorHandler
    LD A,[DE]
    OR A
    JP Z,ResumeWithoutError                      ; not in a trap routine
    INC A                           ; A = 0: the trap routine ends
    LD [LastError],A                   ; ERRFLG, so Control-C gives no error
    LD [DE],A
    LD A,[HL]
    CP TOKEN_NEXT                      ; the NEXT token, for RESUME NEXT
    JP Z,ResumeNext
    CALL ReadLineNumber                     ; DE = the line, zero when none
    RET NZ                          ; anything more: syntax error
    LD A,D
    OR E
    JP NZ,GotoLine                     ; RESUME n continues at line n
    INC A                           ; nonzero: retry the failing statement
    JP RestoreErrorText
.endproc

;; Runs RESUME NEXT: continues after the statement that caused the error.
;; Also: RESNXT (GWBAS)
.proc ResumeNext
    CALL GetNextCharacter
    RET NZ                          ; anything more: syntax error
.endproc

;; Goes back to the line and statement of the error: retries it if nonzero, else skips it.
;;
;; In:    zero = set to continue after the failing statement
;; Also: RESTXT (GWBAS)
.proc RestoreErrorText
    LD HL,[ErrorText]
    EX DE,HL                        ; DE = the text of the error
    LD HL,[ErrorLine]
    LD [CurrentLine],HL                  ; back in the line of the error
    EX DE,HL
    RET NZ                          ; retry: execute the statement again
    LD A,[HL]
    OR A                            ; at a line's start?
    JP NZ,SkipToNext
    INC HL                          ; skip the link and line number
    INC HL
    INC HL
    INC HL
.endproc

;; Steps to the failing statement's start, then skips it.
;; Also: NOTBGL (GWBAS)
.proc SkipToNext
    INC HL
    JP DataStatement
.endproc

;; Runs ERROR: makes the error with the given code happen.
;;
;; In:    HL = the text, at the code
;; Errors: the given code, FC for 0, SN
;; Also: ST_ERROR (L2BAS)
.proc ErrorStatement
    CALL GETBYT                     ; A = E = the code
    RET NZ                          ; anything more: syntax error
    OR A
    JP Z,IllegalFunctionCall                      ; code 0 is an FC error
    JP ReportError
.endproc

;; Runs AUTO: numbers new lines automatically from a start line by an increment, both 10 by default.
;;
;; A period is the current line; a comma with no increment after it keeps the last increment.
;;
;; In:    HL = the text after AUTO, zero = set for the end of the statement
;; Errors: SN, FC for an increment of 0
;; Also: ST_AUTO (L2BAS)
.proc AutoStatement
    LD DE,$000A                     ; 10, the default start and increment
    PUSH DE                         ; the start line
    JP Z,SetAuto                     ; AUTO alone: 10, 10
    CALL ReadLineOrDot                     ; DE = the start line
    EX DE,HL
    EX [SP],HL                      ; stack the start, HL = 10
    JP Z,SetAutoIncrement                     ; no increment: 10
    EX DE,HL
    CALL SYNCHR                     ; a comma must follow
    .byte ','
    EX DE,HL
    LD HL,[AutoIncrement]                  ; the last increment
    EX DE,HL
    JP Z,SetAuto                     ; a trailing comma keeps it
    CALL ReadLineNumber                     ; DE = the increment
    JP NZ,SyntaxError                     ; anything more: syntax error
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
    JP Z,IllegalFunctionCall                      ; an increment of 0 is an FC error
    LD [AutoIncrement],HL
    LD [AutoNumbering],A                   ; nonzero: AUTO on
    POP HL
    LD [AutoLine],HL                  ; the first line number offered
    POP BC                          ; drop the return to NEWSTT
    JP CommandLoop                         ; the command level now offers the numbers
.endproc

;; Runs IF: evaluates the condition and runs the THEN part if it is true, else the matching ELSE part.
;;
;; In:    HL = the text, at the condition
;; Errors: SN, and the expression's errors
;; Also: ST_IF (L2BAS)
.proc IfStatement
    CALL FRMEVL                     ; the condition
    LD A,[HL]
    CP $2C                          ; a comma may come before THEN
    CALL Z,GetNextCharacter
    CP TOKEN_GOTO                      ; GOTO may stand for THEN
    JP Z,BranchOnCondition
    CALL SYNCHR                     ; otherwise THEN must follow
    .byte TOKEN_THEN                   ; the THEN token
    DEC HL
.endproc

;; Tests the condition in the FAC, running the THEN part if it is true and looking for an ELSE if not.
;; Also: OKGOTO (GWBAS)
.proc BranchOnCondition
    PUSH HL
    CALL VSIGN                      ; zero when false
    POP HL
    JP Z,SkipToElse
.endproc

;; Runs the THEN or ELSE part: goes to a line number, or executes the statement.
;; Also: DOCOND (GWBAS)
.proc RunBranch
    CALL GetNextCharacter
    RET Z                           ; THEN or ELSE with nothing after them
    CP LINE_NUMBER                       ; LINE_NUMBER: a line number means GOTO
    JP Z,GotoStatement
    CP LINE_POINTER                       ; LINE_POINTER: a line pointer
    JP NZ,DispatchStatement                     ; anything else is a statement
    LD HL,[ConstantLow]                   ; HL = the byte before the line's link
    RET
.endproc

;; Skips a false IF's THEN part to its matching ELSE, counting nested IFs, or to the end of the line.
;; Also: FALSIF (GWBAS)
.proc SkipToElse
    LD D,$01                        ; one ELSE to find
    ;; Also: SKPMRF (GWBAS)
    SkipStatement:
    CALL DataStatement                    ; skip a statement, counting IFs in D
    OR A
    RET Z                           ; the line ended with no ELSE
    CALL GetNextCharacter
    CP TOKEN_ELSE                      ; the ELSE token
    JP NZ,SkipStatement
    DEC D                           ; a nested IF's ELSE: keep looking
    JP NZ,SkipStatement
    JP RunBranch                       ; the matching ELSE: run what follows it
.endproc
