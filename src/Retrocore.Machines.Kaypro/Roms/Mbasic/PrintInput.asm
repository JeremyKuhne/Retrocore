; retrocore: style=strict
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
;; In:    HL = the text after LPRINT, A = its first character
;; Out:   HL = the end of the statement
;; Also: ST_LPRINT (L2BAS)
.proc LprintStatement
    LD A,$01                        ; 1 = the printer
    LD [PrinterOutput],A
    JP PrintStatement::PrintNextItem
.endproc

;; Runs `PRINT`: picks the file for `PRINT` #, then prints each item of the list.
;;
;; Items are separated by commas, which move to the next print zone, or by semicolons, which print nothing.
;; Numbers are printed with a space after them, and an item that would not fit on the line starts a new one.
;; A list that does not end in a comma or semicolon ends with a new line.
;;
;; In:    HL = the text after `PRINT`, A = its first character
;; Out:   HL = the end of the statement
;; Entry: PrintNextItem = re-reads the character at HL and takes the item there,
;;   PrintItem = takes the item at HL, A and the flags from <GetNextCharacter>
;; Also: ST_PRINT (L2BAS)
.proc PrintStatement
    LD C,$02                        ; the mode PRINT # needs: sequential output
    CALL ReadFileNumber             ; PRINT #n, sets the file to print to
    ;; Also: NEWCHR (GWBAS)
    PrintNextItem:
    DEC HL                          ; fetch the character again
    CALL GetNextCharacter
    CALL Z,PrintNewLine             ; PRINT alone prints an empty line
    ;; Also: PRINTC (GWBAS)
    PrintItem:
    JP Z,FinishPrint                ; the statement ended
    CP TOKEN_USING                  ; the USING token
    JP Z,PrintUsing
    CP TOKEN_TAB                    ; the TAB( token
    JP Z,TabOrSpaces
    CP TOKEN_SPC                    ; the SPC( token
    JP Z,TabOrSpaces
    PUSH HL                         ; keep the text pointer
    CP ','                          ; a comma moves to the next print zone
    JP Z,NextPrintZone
    CP ';'                          ; a semicolon prints nothing
    JP Z,PrintSpaces::NextPrintCharacter
    POP BC                          ; drop the text pointer
    CALL EvaluateExpression         ; evaluate the item
    PUSH HL
    CALL TestValueType
    JP Z,PrintString                ; a string is printed as it is
    CALL FormatNumber               ; a number becomes its text,
    CALL ScanString                 ; a temporary string
    LD [HL],' '                     ; with a space after it:
    LD HL,[AccumulatorLow]          ; HL = its descriptor
    INC [HL]                        ; one character longer
.endproc

;; Prints the string in the FAC, first starting a new line if it would not fit on this one.
;;
;; Continues with the next item at <PrintStatement::PrintNextItem>.
;;
;; A file, a printer or console width of 255, and a cursor in the first column never start a new line.
;;
;; In:    AccumulatorLow = the string's descriptor, the text pointer on the stack
;; Also: STRDON (GWBAS)
.proc PrintString
    CALL IsOutputToFile             ; a file has no line length to check
    JP NZ,StartLineIfNeeded::PrintTheString
    LD HL,[AccumulatorLow]          ; HL = the descriptor, its length first
    LD A,[PrinterOutput]
    OR A
    JP Z,ConsoleWidth               ; zero: the console
    LD A,[PrinterWidth]             ; B = the printer's width
    LD B,A
    INC A                           ; 255 is an endless line
    JP Z,StartLineIfNeeded::PrintTheString
    LD A,[PrinterColumn]            ; the printer's column
    OR A                            ; at the start of a line, it is printed there
    JP Z,StartLineIfNeeded::PrintTheString
    ADD A,[HL]                      ; plus the item's length
    CCF                             ; past 255: carry clear for a new line
    JP NC,StartLineIfNeeded
    DEC A                           ; the last column it takes
    CP B                            ; carry clear when it is past the width
    JP StartLineIfNeeded
.endproc

;; Starts a new console line if the item at HL would not fit on the current one, then prints it.
;;
;; Continues with the next item at <PrintStatement::PrintNextItem>.
;;
;; In:    HL = the string's descriptor, the text pointer on the stack
;; Also: ISTTY (L2BAS)
.proc ConsoleWidth
    LD A,[TerminalWidth]            ; B = the console's width
    LD B,A
    INC A                           ; 255 is an endless line
    JP Z,StartLineIfNeeded::PrintTheString
    LD A,[CursorColumn]             ; the cursor's column
    OR A                            ; at the start of a line, it is printed there
    JP Z,StartLineIfNeeded::PrintTheString
    ADD A,[HL]                      ; plus the item's length
    CCF                             ; past 255: carry clear for a new line
    JP NC,StartLineIfNeeded
    DEC A                           ; the last column it takes
    CP B                            ; carry clear when it is past the width
.endproc

;; Starts a new line if carry is clear, then prints the string in the FAC and goes on to the next item.
;;
;; Continues with the next item at <PrintStatement::PrintNextItem>.
;;
;; In:    carry = clear for a new line first, AccumulatorLow = the string's descriptor, the text pointer on the stack
;; Entry: PrintTheString = prints the string without a new line
;; Also: LINCHK (GWBAS)
.proc StartLineIfNeeded
    CALL NC,PrintNewLine
    ;; Also: LINCH2 (GWBAS)
    PrintTheString:
    CALL PrintStringValue           ; print the string
    POP HL                          ; HL = the text pointer
    JP PrintStatement::PrintNextItem
.endproc

;; Moves `PRINT`'s output to the next 14-column print zone, for a comma.
;;
;; Continues with the next item at <PrintStatement::PrintItem>.
;;
;; The console and the printer start a new line from the last zone's column (<TerminalZone> and <PrinterZone>, which
;; WIDTH sets: 238 when the width is 255). A file never does. The printer skips that new line only when its zone byte
;; is 255, and the console only when the cursor's column is 255.
;;
;; In:    HL = the text at the comma, also on the stack
;; Also: COMPRT (GWBAS)
.proc NextPrintZone
    LD BC,$0028                     ; the column's offset in a file's block
    LD HL,[ActiveFile]
    ADD HL,BC                       ; HL = the file's column
    CALL IsOutputToFile
    LD A,[HL]
    JP NZ,ZoneOrNewline::SpacesToZone ; a file: from its own column
    LD A,[PrinterOutput]
    OR A
    JP Z,ConsoleZone                ; zero: the console
    LD A,[PrinterZone]              ; B = the printer's last zone
    LD B,A
    INC A                           ; 255: no last zone
    LD A,[PrinterColumn]            ; A = the printer's column
    JP Z,ZoneOrNewline::SpacesToZone
    CP B
    JP ZoneOrNewline
.endproc

;; Moves to the console's next print zone, or starts a new line from the last zone's column.
;;
;; Continues with the next item at <PrintStatement::PrintItem>.
;;
;; The text pointer is on the stack.
;; Also: ISCTTY (L2BAS)
.proc ConsoleZone
    LD A,[TerminalZone]             ; B = the console's last zone
    LD B,A
    LD A,[CursorColumn]             ; A = the cursor's column
    CP $FF
    JP Z,ZoneOrNewline::SpacesToZone
    CP B                            ; at or past the last zone: a new line
.endproc

;; Starts a new line if carry is clear, else prints the spaces to the next 14-column zone.
;;
;; Continues with the next item at <PrintStatement::PrintItem>.
;;
;; In:    carry = clear for a new line, A = the column, the text pointer on the stack
;; Entry: SpacesToZone = prints the spaces from the column in A
;; Also: CHKCOM (GWBAS)
.proc ZoneOrNewline
    CALL NC,PrintNewLine
    JP NC,PrintSpaces::NextPrintCharacter ; a new line is already a zone's start
    ;; Also: MORCOM (GWBAS)
    SpacesToZone:
    SUB 14                          ; the column within its zone
    JP NC,SpacesToZone
    CPL                             ; A = the spaces to the next zone, less one
    JP PrintSpaces
.endproc

;; Runs TAB( and SPC( in `PRINT`: prints spaces up to a column, or a number of spaces.
;;
;; Continues with the next item at <PrintStatement::PrintItem>.
;;
;; The count is taken modulo the line's width, unless the width is 255 or the output is a file. TAB( to a
;; column left of the cursor starts a new line first.
;;
;; In:    HL = the text at the TAB( or SPC( token, A = the token
;; Also: TABER (GWBAS)
.proc TabOrSpaces
    PUSH AF                         ; keep the token
    CALL GetNextCharacter
    CALL EvaluateInteger            ; DE = the column or count
    POP AF
    PUSH AF
    CP TOKEN_SPC                    ; SPC( counts spaces;
    JP Z,ClampTab
    DEC DE                          ; TAB( columns start from 1
    ClampTab:
    LD A,D
    OR A
    JP P,NonnegativeTab
    LD DE,$0000                     ; a negative value is 0
    NonnegativeTab:
    PUSH HL
    CALL IsOutputToFile             ; a file: no width
    JP NZ,ModuloWidth
    LD A,[PrinterOutput]
    OR A
    LD A,[PrinterWidth]             ; the printer's width
    JP NZ,WidthForTab
    LD A,[TerminalWidth]            ; or the console's
    WidthForTab:
    LD L,A
    INC A                           ; 255: no width
    JP Z,ModuloWidth
    LD H,$00
    CALL ModuloIntegers             ; HL = DE MOD the width
    EX DE,HL                        ; into DE
    ModuloWidth:
    POP HL
    CALL CheckCharacter             ; the closing parenthesis
    .byte ')'
    DEC HL                          ; fetch the next character again later
    POP AF
    SUB TOKEN_SPC                   ; A = 0 for SPC(, the count from no column
    PUSH HL
    JP Z,SpacesUntilColumn
    LD BC,$0028                     ; TAB( counts from the column:
    LD HL,[ActiveFile]
    ADD HL,BC
    CALL IsOutputToFile
    LD A,[HL]                       ; a file's,
    JP NZ,SpacesUntilColumn
    LD A,[PrinterOutput]
    OR A
    JP Z,ConsoleColumn
    LD A,[PrinterColumn]            ; the printer's
    JP SpacesUntilColumn
.endproc

;; Prints spaces from the cursor's column up to the column in E.
;;
;; Continues with the next item at <PrintStatement::PrintItem>.
;;
;; In:    E = the column to tab to, the text pointer on the stack
;; Also: TTYIST (L2BAS)
.proc ConsoleColumn
    LD A,[CursorColumn]             ; or the console's
.endproc

;; Prints the spaces from the column in A to the column in E, starting a new line if E is left of A.
;;
;; Continues with the next item at <PrintStatement::PrintItem>.
;;
;; In:    A = the current column, E = the column to tab to, the text pointer on the stack
;; Also: DOSIZT (GWBAS)
.proc SpacesUntilColumn
    CPL                             ; A = E - A - 1, carry when E is to the right
    ADD A,E
    JP C,PrintSpaces
    INC A                           ; already there
    JP Z,PrintSpaces::NextPrintCharacter
    CALL PrintNewLine               ; to the left: a new line,
    LD A,E                          ; then E spaces
    DEC A
    JP M,PrintSpaces::NextPrintCharacter
.endproc

;; Prints A plus one spaces, then goes on to the next `PRINT` item.
;;
;; Continues with the next item at <PrintStatement::PrintItem>.
;;
;; In:    A = the number of spaces, less one, the text pointer on the stack
;; Entry: NextPrintCharacter = prints nothing
;; Also: ASPA2 (GWBAS)
.proc PrintSpaces
    INC A
    LD B,A                          ; B counts the spaces
    LD A,' '
    ;; Also: REPOUT (GWBAS)
    PrintOneSpace:
    CALL PrintCharacter
    DEC B
    JP NZ,PrintOneSpace
    ;; Also: NOTABR (GWBAS)
    NextPrintCharacter:
    POP HL                          ; HL = the text pointer
    CALL GetNextCharacter           ; the next item or the end of the statement
    JP PrintStatement::PrintItem
.endproc

;; Ends `PRINT`, INPUT or `READ`: sends output back to the console.
;;
;; In:    HL = the text pointer
;; Out:   PrinterOutput = 0, ActiveFile = 0, A = 0, HL kept
;; Also: FINPRT (GWBAS)
.proc FinishPrint
    XOR A
    LD [PrinterOutput],A            ; not the printer
    PUSH HL
    LD H,A
    LD L,A
    LD [ActiveFile],HL              ; nor a file
    POP HL
    RET
.endproc

;; Runs LINE INPUT: reads a whole line, prompt and all, into a string variable.
;;
;; LINE INPUT # goes to the disk code (<LineInputFromFile>). Commas and quotes are part of the line.
;;
;; In:    HL = the text after LINE, A = its first character
;; Out:   HL = the end of the statement
;; Errors: SN if INPUT does not follow, TM if the variable is not a string
.proc LineInputStatement
    CALL CheckCharacter             ; INPUT must follow LINE
    .byte TOKEN_INPUT               ; the INPUT token
    CP '#'                          ; LINE INPUT # reads a file
    JP Z,LineInputFromFile
    CALL CheckSemicolon             ; a semicolon: no new line after the reply
    CALL PrintPrompt                ; print a quoted prompt
    CALL FindVariable               ; DE = the variable
    CALL CheckString                ; which must be a string
    PUSH DE
    PUSH HL
    CALL ReadLine::KeepFlag         ; read the line
    POP DE                          ; DE = the text pointer
    POP BC                          ; BC = the variable
    JP C,StopWithBreak              ; Ctrl+C stops the program
    PUSH BC
    PUSH DE
    LD B,$00                        ; the line ends only at its zero
    CALL ScanString::UntilB         ; make it a temporary string
    POP HL
    LD A,$03                        ; a string
    JP AssignValue                  ; assign it

    ;; The message INPUT prints when the reply does not fit the variables.
    ;; Also: TRYAGN (GWBAS)
    RedoMessage:
    .byte "?Redo from start", Ascii::CR, Ascii::LF, 0
.endproc

;; Skips a quoted string in a subscript of INPUT's variable list, for the first pass.
;;
;; Continues the subscript scan at <SkipSubscript::NextSubscriptCharacter>.
;;
;; In:    HL = the text at the opening quote, B = the parenthesis depth
;; Errors: SN if the line ends inside the string
;; Also: SCNSTR (GWBAS)
.proc SkipQuotedSubscript
    INC HL
    LD A,[HL]
    OR A                            ; the line may not end in the string
    JP Z,SyntaxError
    CP '"'
    JP NZ,SkipQuotedSubscript
    JP SkipSubscript::NextSubscriptCharacter ; the quote ends it
.endproc

;; Drops INPUT's two data pointers and asks for the whole reply again.
;;
;; Returns to <NextStatement> with HL = the INPUT statement, to run it again.
;;
;; Pass one's and pass two's data pointers are on the stack, above the variable list pointer and the return.
;; Also: INPBAK (GWBAS)
.proc DropPointersAndRedo
    POP HL                          ; pass one's data pointer
    POP HL                          ; pass two's
    JP BadValue::AskAgain
.endproc

;; Handles badly formed data: a syntax error at the DATA line for `READ`, or asks again for INPUT.
;;
;; Returns to <NextStatement> with HL = the INPUT statement, to run it again.
;;
;; In:    ReadingData = nonzero for `READ`
;; Errors: SN, at the DATA line, for `READ`
;; Entry: AskAgain = asks again, dropping the variable list pointer
;; Also: TRMNOK (GWBAS)
.proc BadValue
    LD A,[ReadingData]              ; READ or INPUT?
    OR A
    JP NZ,DataSyntaxError           ; READ: the DATA is wrong
    ;; Also: RDOIN2 (GWBAS)
    AskAgain:
    POP BC                          ; drop the variable list pointer
    LD HL,LineInputStatement::RedoMessage ; "?Redo from start"
    CALL PrintText
    LD HL,[StatementText]           ; back to the start of the INPUT statement
    RET
.endproc

;; Runs INPUT #: reads the values from a file.
;;
;; Continues at <StartAssigning> with <InputComma>'s comma as the data.
;;
;; In:    HL = the text at the #
;; Also: FILSTI (GWBAS)
.proc InputFromFile
    CALL ReadInputFileNumber        ; the file, which must be open for input
    PUSH HL
    LD HL,InputComma                ; the comma before the buffer
    JP StartAssigning
.endproc

;; Runs INPUT: prints the prompt, reads a reply and assigns its values to the variables listed.
;;
;; The reply is checked first (<NextVariable>) without assigning anything: each variable must get a value of its type,
;; and there must be as many values as variables. If not, "?Redo from start" asks again.
;;
;; In:    HL = the text after INPUT, A = its first character
;; Out:   HL = the end of the statement
;; Also: ST_INPUT (L2BAS)
.proc InputStatement
    CP '#'                          ; INPUT # reads a file
    JP Z,InputFromFile
    CALL CheckSemicolon             ; a semicolon: no new line after the reply
    LD BC,ReadAndCheck              ; read the reply after the prompt
    PUSH BC
.endproc

;; Prints the quoted prompt at HL and the semicolon or comma after it, or returns at once if there is none.
;;
;; Turns Ctrl+O's output suppression off. A comma after the prompt leaves out the "? ".
;;
;; In:    HL = the text, A = the character there
;; Out:   HL = the text after the prompt; the byte after <WorkA> is 0 when a comma followed it, else $FF
;; Errors: SN if neither a comma nor a semicolon follows the prompt
;; Also: QTINP (GWBAS)
.proc PrintPrompt
    CP '"'                          ; a prompt?
    LD A,$00
    LD [OutputSuppressed],A         ; output on again
    LD A,$FF                        ; print "? " after it
    LD [WorkA+1],A
    RET NZ                          ; no prompt
    CALL ScanString::AfterCharacter ; make it a string
    LD A,[HL]
    CP ','                          ; a comma: no "? "
    JP NZ,RequireSemicolon
    XOR A
    LD [WorkA+1],A
    CALL GetNextCharacter           ; skip the comma
    JP RequireSemicolon::PrintThePrompt
.endproc

;; Requires the semicolon after INPUT's prompt, then prints the prompt.
;;
;; In:    HL = the text after the prompt, AccumulatorLow = the prompt string
;; Out:   HL = the text after the semicolon; at <RequireSemicolon::PrintThePrompt>, HL is unchanged
;; Errors: SN if the main entry's character is not a semicolon
;; Entry: PrintThePrompt = prints the prompt and leaves HL where it was
;; Also: NTICMA (GWBAS)
.proc RequireSemicolon
    CALL CheckCharacter
    .byte ';'
    ;; Also: INPCMA (GWBAS)
    PrintThePrompt:
    PUSH HL
    CALL PrintStringValue           ; print the prompt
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
;; In:    HL = the variable list
;; Errors: SN for a badly formed variable list
;; Also: NOTQTI (GWBAS)
.proc ReadAndCheck
    PUSH HL                         ; keep the variable list pointer
    LD A,[WorkA+1]                  ; "? "?
    OR A
    JP Z,ReadWithoutQuestion
    LD A,'?'
    CALL PrintCharacter
    LD A,' '
    CALL PrintCharacter
.endproc

;; Reads INPUT's reply and checks it, without the "? ".
;;
;; Continues with the second pass at <StartAssigning>.
;;
;; The variable list pointer is on the stack.
;; Also: SUPPRS (GWBAS)
.proc ReadWithoutQuestion
    CALL ReadLine::KeepFlag         ; read the reply into the buffer
    POP BC
    JP C,StopWithBreak              ; Ctrl+C stops the program
    PUSH BC
    XOR A                           ; INPUT, so ReadValue::ScanValue stops strings at commas only
    LD [ReadingData],A
    LD [HL],','                     ; a comma in front of the reply
    EX DE,HL                        ; DE = the data pointer
    POP HL                          ; HL = the variable list
    PUSH HL                         ; kept for pass two
    PUSH DE                         ; the data pointer for pass two
    PUSH DE                         ; and for pass one
    DEC HL
.endproc

;; Skips the next variable of INPUT's list, subscripts and all, and scans a value for it from the reply.
;;
;; Continues at <StartAssigning> when the list and the reply end together, else asks again.
;;
;; In:    HL = the variable list, at the comma or before the first variable,
;;   pass one's data pointer, pass two's and the variable list on the stack
;; Errors: SN for a badly formed list
;; Also: VARLOP (GWBAS)
.proc NextVariable
    LD A,$80                        ; no subscripts: stop at the "("
    LD [SubscriptMode],A
    CALL GetNextCharacter
    CALL FindExistingVariable       ; scan the name, DE = the variable
    LD A,[HL]
    DEC HL                          ; fetch the terminator again
    CP '['                          ; a bracket opens a subscript too
    JP Z,SkipSubscript
    CP '('                          ; an array?
    JP NZ,AfterVariable
.endproc

;; Skips a subscript in INPUT's variable list. A nested parenthesis counts as another level; a nested
;; bracket does not. A ")" or a "]" ends one level.
;;
;; Continues at <AfterVariable> after the closing parenthesis or bracket.
;;
;; In:    HL = the text before the opening parenthesis or bracket
;; Errors: SN if the statement ends inside the subscript
;; Entry: CountLevel = counts one more level, NextSubscriptCharacter = takes the next character
;; Also: SCNBKT (GWBAS)
.proc SkipSubscript
    INC HL
    LD B,$00                        ; B = the depth
    ;; Also: SCNOPN (GWBAS)
    CountLevel:
    INC B
    ;; Also: SCNCON (GWBAS)
    NextSubscriptCharacter:
    CALL GetNextCharacter
    JP Z,SyntaxError                ; no end to the subscript
    CP '"'                          ; a string may hold parentheses
    JP Z,SkipQuotedSubscript
    CP '('
    JP Z,CountLevel
    CP '['
    JP Z,NextSubscriptCharacter
    CP ']'
    JP Z,CloseSubscript
    CP ')'
    JP NZ,NextSubscriptCharacter
.endproc

;; Closes one level of a subscript in INPUT's variable list; at the outermost, the variable is done.
;;
;; Continues at <SkipSubscript::NextSubscriptCharacter> or <AfterVariable>.
;;
;; In:    B = the depth
;; Also: LEFPRN (GWBAS)
.proc CloseSubscript
    DEC B
    JP NZ,SkipSubscript::NextSubscriptCharacter
.endproc

;; Checks what follows a variable of INPUT's list, then scans the reply's value for it.
;;
;; Continues at <NextVariable> for the next variable, at <StartAssigning> when all is well, or asks again.
;;
;; In:    HL = the text before the terminator, DE = the variable
;; Errors: SN unless a comma or the end of the statement follows
;; Also: ENDSCN (GWBAS)
.proc AfterVariable
    CALL GetNextCharacter
    JP Z,ScanOneValue               ; the last variable
    CP ','                          ; else a comma must follow
    JP NZ,SyntaxError
.endproc

;; Scans one value of INPUT's reply for the variable at DE, checking its type and that it ended well.
;;
;; Continues at <NextVariable>, <StartAssigning>, <DropPointersAndRedo> or <BadValue::AskAgain>.
;;
;; In:    HL = the variable list, at the terminator, the data pointer on the stack
;; Also: OKVLST (GWBAS)
.proc ScanOneValue
    EX [SP],HL                      ; keep the list, HL = the data
    LD A,[HL]
    CP ','                          ; each value follows a comma
    JP NZ,DropPointersAndRedo
    LD A,$01                        ; OverflowSaved counts overflows from 1
    LD [OverflowSaved],A
    CALL ReadValue::ScanValue       ; scan the value, assigning nothing
    LD A,[OverflowSaved]            ; a number too big asks again
    DEC A
    JP NZ,DropPointersAndRedo
    PUSH HL
    CALL TestValueType              ; free a string scanned
    CALL Z,FreeAccumulatorString
    POP HL
    DEC HL                          ; skip spaces after the value
    CALL GetNextCharacter
    EX [SP],HL                      ; keep the data, HL = the list
    LD A,[HL]
    CP ','                          ; another variable?
    JP Z,NextVariable
    POP HL                          ; HL = the data after the last value
    DEC HL
    CALL GetNextCharacter
    OR A                            ; it must end there
    POP HL                          ; HL = the data, for pass two
    JP NZ,BadValue::AskAgain
.endproc

;; Puts the comma before INPUT's data and starts the assignment pass shared with `READ`.
;;
;; Continues at <ReadStatement::AssignInput>.
;;
;; In:    HL = the byte before the data, the variable list on the stack
;; Also: INPCN3 (GWBAS)
.proc StartAssigning
    LD [HL],','
    JP ReadStatement::AssignInput
.endproc

;; Runs `READ`: assigns values from the DATA statements, from where the last `READ` stopped.
;;
;; In:    HL = the text after `READ`, A = its first character
;; Out:   HL = the end of the statement, DataPointer = where the data stopped
;; Errors: OD if the DATA runs out, SN at the DATA line for a badly formed value
;; Entry: AssignInput = enters for INPUT's second pass, with HL at the data and the variable list on the stack
;; Also: ST_READ (L2BAS)
.proc ReadStatement
    PUSH HL                         ; keep the variable list pointer
    LD HL,[DataPointer]             ; HL = where the last READ stopped
    .byte $F6                       ; OR $AF: skip the XOR A, A nonzero for READ
    ;; Also: INPCON (GWBAS)
    AssignInput:
    XOR A                           ; zero for INPUT
    LD [ReadingData],A
    EX [SP],HL                      ; stack the data, HL = the variable list
    JP RequireComma::AssignNext
.endproc

;; Requires the comma between variables, then assigns the next one.
;;
;; In:    HL = the variable list, the data pointer on the stack
;; Errors: SN without the comma
;; Entry: AssignNext = assigns the variable at HL
;; Also: LOPDT2 (GWBAS)
.proc RequireComma
    CALL CheckCharacter
    .byte ','
    ;; Also: LOPDAT (GWBAS)
    AssignNext:
    CALL FindVariable               ; DE = the variable to fill
    EX [SP],HL                      ; stack the list, HL = the data
    PUSH DE
    LD A,[HL]
    CP ','                          ; a comma: a value follows
    JP Z,ReadValue
    LD A,[ReadingData]              ; else READ looks for the next DATA
    OR A
    JP NZ,NextData
.endproc

;; Reads one value from the data at HL into the variable on the stack, a string or a number by its type.
;;
;; Continues at <AfterValue> once the value is assigned.
;;
;; A quoted string ends at its quote. An unquoted one ends at a comma, or for `READ` a colon too. Files go to
;; <InputFileItem>.
;;
;; In:    HL = the comma before a value, or a DATA token just found; the variable and the variable list are
;;   on the stack
;; Entry: ScanValue = scans the value without assigning it, for INPUT's first pass, and returns
;; Also: DATBK (GWBAS)
.proc ReadValue
    .byte $F6                       ; OR $AF: skip the XOR A, A nonzero to assign
    ;; Also: SCNVAL (GWBAS)
    ScanValue:
    XOR A                           ; zero: scan only
    LD [InputPass],A
    CALL IsOutputToFile             ; a file has its own rules
    JP NZ,InputFileItem
    CALL TestValueType              ; the variable's type
    PUSH AF
    JP NZ,ScanNumber                ; a number
    CALL GetNextCharacter
    LD D,A                          ; a quoted string ends at its quote
    LD B,A
    CP '"'
    JP Z,MakeString
    LD A,[ReadingData]
    OR A
    LD D,A                          ; INPUT: a colon is part of the string
    JP Z,UnquotedString
    LD D,':'                        ; READ: a colon ends it
.endproc

;; Sets the comma as an unquoted string's other terminator and makes the string.
;;
;; Continues at <AssignScannedValue>.
;;
;; In:    HL = the text at the string's first character, D = the other terminator
;; Also: NCOLST (GWBAS)
.proc UnquotedString
    LD B,','
    DEC HL                          ; include the first character
.endproc

;; Makes a string from the data at HL, ending at the terminator in B or D, and assigns it.
;;
;; Continues at <AssignScannedValue>.
;;
;; In:    HL = the text before the string, B, D = the terminators
;; Also: NOWGET (GWBAS)
.proc MakeString
    CALL ScanString::UntilBOrD      ; make the string
.endproc

;; Assigns the value in the FAC to the variable on the stack, through LET's code, then goes on at <AfterValue>.
;;
;; For INPUT's first pass (<InputPass> zero) it returns instead, to <ScanOneValue>.
;;
;; In:    HL = the data after the value, <TestValueType>'s flags and the variable on the stack
;; Also: DOASIG (GWBAS)
.proc AssignScannedValue
    POP AF                          ; A = the type less 3
    ADD A,$03
    LD C,A                          ; C = the type
    LD A,[InputPass]                ; scanning only?
    OR A
    RET Z
    LD A,C
    EX DE,HL                        ; DE = the data
    LD HL,AfterValue                ; return there,
    EX [SP],HL                      ; HL = the variable
    PUSH DE
    JP AssignValue::CompareTypes    ; assign it
.endproc

;; Converts the number in the data at HL into the FAC, in double precision for a double variable.
;;
;; Continues at <AssignScannedValue>.
;;
;; In:    HL = the data, <TestValueType>'s flags on the stack
;; Also: NUMINS (GWBAS)
.proc ScanNumber
    CALL GetNextCharacter           ; skip spaces before it
    POP AF
    PUSH AF
    LD BC,AssignScannedValue        ; then assign it
    PUSH BC
    JP C,ParseNumber                ; carry: not double precision
    JP ParseDouble                  ; double precision
.endproc

;; Checks that a value read ended at a comma or at the end of the data, then goes on to the next variable.
;;
;; Continues at <RequireComma> for another variable, or ends the statement.
;;
;; At the end of the list, `READ` keeps the data pointer in <DataPointer> and INPUT's statement ends.
;;
;; In:    HL = the data after the value, the variable list on the stack
;; Entry: NextVariableOrEnd = goes on to the next variable
;; Also: STRDN2 (GWBAS)
.proc AfterValue
    DEC HL
    CALL GetNextCharacter
    JP Z,NextVariableOrEnd          ; the data ended
    CP ','                          ; or a comma follows
    JP NZ,BadValue
    ;; Also: TRMOK (GWBAS)
    NextVariableOrEnd:
    EX [SP],HL                      ; stack the data, HL = the list
    DEC HL
    CALL GetNextCharacter
    JP NZ,RequireComma              ; another variable follows
    POP DE                          ; DE = the data
    LD A,[ReadingData]
    OR A
    EX DE,HL                        ; HL = the data, DE = the text
    JP NZ,StartDataAtLine::SetPointer ; READ: keep the data pointer
    PUSH DE                         ; INPUT: HL = the text pointer
    POP HL
    JP FinishPrint
.endproc

;; Skips to the next DATA statement for `READ`, keeping each line's number in <DataLine> for errors.
;;
;; Continues at <ReadValue> with HL at the DATA statement.
;;
;; In:    HL = the text, the variable and the variable list on the stack
;; Errors: OD at the end of the program
;; Entry: CheckStatement = checks the statement at HL
;; Also: DATLOP (GWBAS)
.proc NextData
    CALL DataStatement              ; skip the statement
    OR A                            ; zero: the line ended
    JP NZ,CheckStatement
    INC HL                          ; the link to the next line
    LD A,[HL]
    INC HL
    OR [HL]                         ; zero: the end of the program
    LD E,ERROR_OUT_OF_DATA          ; Out of DATA
    JP Z,ReportError
    INC HL
    LD E,[HL]                       ; DE = the line's number
    INC HL
    LD D,[HL]
    EX DE,HL
    LD [DataLine],HL
    EX DE,HL
    ;; Also: NOWLIN (GWBAS)
    CheckStatement:
    CALL GetNextCharacter           ; the statement's token
    CP TOKEN_DATA                   ; DATA?
    JP NZ,NextData
    JP ReadValue
.endproc
