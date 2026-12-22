; retrocore: style=strict
;; MBASIC 5.21: EDIT, `PRINT USING`, CONSOLE AND PRINTER I/O, AND MEMORY CHECKS
;;
;; The line editor, the formatter, and the character layer every other module prints and reads through. In order:
;;
;; - <EditErrorLine> has <ReadyForCommand> start EDIT on the line that had a syntax error.
;; - <EditStatement> is the EDIT statement: it expands a program line into <InputBuffer> and runs the editor's
;;   commands on it, each optionally preceded by a repeat count: space, backspace and rubout move the cursor; S and K
;;   search for a character; I, X and H insert; D deletes; C changes; L lists; E and Return keep the change
;;   (<EnterEditedLine>, which enters it through the line-entry code); Q and A abandon it. The same editor edits a
;;   typed line when <ReadLine> (LineInput.asm) hands it one after Control-A (<EditBuffer>, line number $FFFF), and the
;;   error handler starts it after a syntax error in a program (<EditStatement::AfterError>). GW-BASIC replaced this
;;   editor with its screen editor; Level2.asm keeps a close relative. MBASIC brackets deleted
;;   text with backslashes, not exclamation marks.
;; - <PrintUsing> is `PRINT USING`, matching BIPRTU.ASM routine for routine: it scans the format string for string
;;   fields (\ \, ! and &), numeric fields (# . + - , ** $$ **$ and ^^^^), and the literal escape _, printing each
;;   value through <FormatWithFlags> or <TakeSubstring> and reusing the format until the values run out.
;; - <PrintCharacter> prints a character on the current device: an open file when <ActiveFile> is set (<PrintToFile>),
;;   the printer when <PrinterOutput> is set (<SendToPrinter>, tracking <PrinterColumn> against the width in
;;   <PrinterWidth>), and otherwise the console (<PrintOnConsole>, tracking <CursorColumn> against the width in
;;   <TerminalWidth>, and printing nothing while Control-O has output suppressed). Tabs become spaces to the next
;;   multiple of 8, and a line at the width wraps. <PrintNewLine> prints a new line, <ResetColumn> resets the column
;;   and sends <NullCount> less one nulls, <StartNewLine> starts a new line only when needed, <FinishPrinter> ends
;;   LPRINT output, and <PrintWithNewLines> prints a line feed as a new line.
;; - <ReadLineCharacter> reads a character from the file being loaded, or from the console through <ReadKey>, which
;;   handles Control-O. <CheckForKey> polls the console between LIST's lines for Control-C, and pauses on Control-S
;;   (<NextStatement> does the same between statements); <InkeyFunction> is `INKEY$`.
;; - <MoveBlockUp> and <CopyBlockUp> move a block of memory up; <CheckStackRoom>, <CheckMemoryRoom> and
;;   <OutOfMemoryError> check for room and report Out of memory.
;;
;; MBASIC does not use the BDOS for the console and printer: its startup (Init.asm) reads the BIOS's jump table
;; through the warm-boot vector at $0001 and patches the addresses of CONST (BIOS+6), CONIN (BIOS+9), CONOUT (BIOS+12)
;; and LIST (BIOS+15) into the CALLs at <CheckForKey::ConstCall>, <InkeyFunction::ConstCall>, <ReadKey::ConinCall>,
;; <PrintOnConsole::ConoutCall> and <SendToPrinter::ListCall> (and <NextStatement>'s in Statements.asm), so no BDOS
;; function numbers appear here. CONOUT and LIST take their character in C, and CONIN and CONST answer in
;; A. All but
;; <InkeyFunction>'s and <NextStatement>'s, which save HL alone, save BC, DE and HL around the call.
;;
;; The GW-BASIC counterparts are BIPRTU.ASM (`PRINT USING`), BIMISC.ASM and MATH1.ASM (<CheckStackRoom>,
;; <CheckMemoryRoom>, <OutOfMemoryError>, <MoveBlockUp>), with GIO86.ASM (<PrintCharacter>,
;; <PrintNewLine>, <ResetColumn>, <FinishPrinter>), GIOKYB.ASM (the keys), GIOLPT.ASM (<SendToPrinter>) and SCNEDT.ASM
;; (<PrintWithNewLines>, EDIT's entries). GW-BASIC's go through its device drivers, where MBASIC calls the BIOS.
;; Level2.asm's <PrintCharacter>, <PrintNewLine> and <CheckForKey> are close relatives.
;;
;; Runs at $3CD5-$4309. The main entry points are <EditStatement>,
;; <PrintUsing>, <PrintCharacter>, <PrintNewLine>, <StartNewLine>, <PrintWithNewLines>, <ReadLineCharacter>,
;; <ReadKey>, <CheckForKey>, <InkeyFunction>, <MoveBlockUp>, <CopyBlockUp>, <CheckStackRoom>, <CheckMemoryRoom> and
;; <OutOfMemoryError>.

;; Starts EDIT on the line that had a syntax error, from <ReadyForCommand>, unless the error was in direct mode.
;;
;; Doesn't return when it edits: EDIT's entry drops this call's return address.
;;
;; In:    A = 0, ErrorLine = the line with the error
;; Out:   LastError = 0, zero = set in direct mode, DE = the line
;; Also: ERREDT (GWBAS)
.proc EditErrorLine
    LD [LastError],A                ; LastError = 0
    LD HL,[ErrorLine]
    OR H                            ; $FFFF is direct mode
    AND L
    INC A
    EX DE,HL                        ; DE = the line
    RET Z
    JP EditStatement::AfterError    ; EDIT it
.endproc

;; Executes EDIT, letting the user change a program line with the editor's commands; UL error if it is missing.
;;
;; The line is expanded into <InputBuffer>, its number printed, and the editor's command loop (<ReadEditCommand>) run
;; on it. B is the cursor's position in the line, C the line's length, D the command's repeat count and HL the cursor.
;; A command handler returns to <ReadEditCommand> for the next command, through the address <RunEditCommand>
;; pushes; the commands that leave the editor or start the line again drop it.
;;
;; In:    HL = the text after EDIT, at the line number or period
;; Errors: UL (8) when the line does not exist
;; Entry: AfterError = after a syntax error in a program line, from <EditErrorLine>, with DE = the
;;          line's number and a return address to drop, HaveNumber = DE = the line's number
;; Also: ST_EDIT (L2BAS)
.proc EditStatement
    CALL ReadLineOrDot              ; DE = the line number
    RET NZ                          ; anything after it is a syntax error
    ;; Also: EREDIT (GWBAS)
    AfterError:
    POP HL                          ; drop the return address to NextStatement
    ;; Also: EEDITS (L2BAS)
    HaveNumber:
    EX DE,HL
    LD [EditLine],HL                ; the edited line becomes the current line
    EX DE,HL
    CALL FindLine                   ; BC = the line, carry = found
    JP NC,UndefinedLine             ; no such line: UL error
    LD H,B                          ; HL = the line found
    LD L,C
    INC HL                          ; step past its link
    INC HL
    LD C,[HL]                       ; BC = the line number
    INC HL
    LD B,[HL]
    INC HL
    PUSH BC                         ; save it for printing
    CALL ExpandLine                 ; expand the line into InputBuffer
    ;; Also: LLED (L2BAS)
    RestartLine:
    POP HL                          ; HL = the line number
.endproc

;; Prints the line number, or ! for a typed line, then runs the editor's command loop on the line in <InputBuffer>.
;;
;; <ReadLine> (LineInput.asm) jumps here on Control-A, with HL = $FFFF, to edit the line being typed.
;;
;; In:    HL = the line's number, $FFFF for a typed line, InputBuffer = the line, ending in a zero
;; Also: INLED (L2BAS)
.proc EditBuffer
    PUSH HL                         ; keep the number for reprints and the end of the edit
    LD A,H
    AND L
    INC A                           ; zero when the number is $FFFF
    LD A,'!'
    CALL Z,PrintCharacter           ; a typed line shows ! for its number
    CALL NZ,PrintInteger
    LD A,' '
    CALL PrintCharacter
    LD HL,InputBuffer               ; HL = the text in InputBuffer
    PUSH HL                         ; save the text's start
    LD C,$FF                        ; C counts the line's length
    ;; Also: LENLP (L2BAS)
    NextCharacter:
    INC C
    LD A,[HL]
    INC HL
    OR A
    JP NZ,NextCharacter             ; until the zero that ends it
    POP HL                          ; back to the start of the text
    LD B,A                          ; B = the cursor's position, 0
.endproc

;; Reads one EDIT command, with its repeat count, and runs it; the handlers that go on editing return here.
;;
;; In:    HL = the cursor in <InputBuffer>, B = its position, C = the line's length
;; Also: DISPED (L2BAS)
.proc ReadEditCommand
    LD D,$00                        ; no repeat count yet
    ;; Also: DISPI (L2BAS)
    NextKey:
    CALL ReadKey
    OR A
    JP Z,NextKey                    ; Control-O returns zero: wait for a real key
    CALL ReadUppercase::Convert     ; raise a lowercase letter to a capital
    SUB '0'                         ; digit keys build a repeat count
    JP C,RunEditCommand
    CP 10
    JP NC,RunEditCommand
    LD E,A                          ; E = the digit's value
    LD A,D                          ; D = D times ten
    RLCA
    RLCA
    ADD A,D
    RLCA
    ADD A,E                         ; plus the new digit
    LD D,A
    JP NextKey
.endproc

;; Dispatches an EDIT command key, less '0', to its handler, which returns to <ReadEditCommand>; unknown keys beep.
;;
;; In:    A = the key less '0', D = the repeat count, 0 for none, HL = the cursor, B = its position, C = the length
;; Also: NOTDGI (L2BAS)
.proc RunEditCommand
    PUSH HL
    LD HL,ReadEditCommand           ; the handlers return to ReadEditCommand for the next key
    EX [SP],HL
    DEC D
    INC D
    JP NZ,HaveCount
    INC D                           ; no count given: do the command once
    ;; Also: NTZERD (L2BAS)
    HaveCount:
    CP $D8                          ; backspace ($08) less '0'
    JP Z,EditBackspace
    CP $4F                          ; rubout ($7F) less '0'
    JP Z,EditRubout
    CP $DD                          ; Return ($0D) less '0'
    JP Z,EditReturn
    CP $F0                          ; space less '0'
    JP Z,EditSpace
    CP 'a'-'0'
    JP C,HaveCapital
    SUB 'a'-'A'                     ; meant for lowercase, a capital by now: only { and up, and keys below 0
    ;; Also: NOTLW4 (L2BAS)
    HaveCapital:
    CP 'Q'-'0'                      ; Q quits without changes
    JP Z,EditQuit
    CP 'L'-'0'                      ; L lists the line
    JP Z,EditList
    CP 'S'-'0'                      ; S searches for a character
    JP Z,EditSearch
    CP 'I'-'0'                      ; I inserts
    JP Z,EditInsert
    CP 'D'-'0'                      ; D deletes
    JP Z,EditDelete
    CP 'C'-'0'                      ; C changes characters
    JP Z,EditChange
    CP 'E'-'0'                      ; E ends the edit, keeping the changes
    JP Z,EditEnd
    CP 'X'-'0'                      ; X extends the line at its end
    JP Z,EditExtend
    CP 'K'-'0'                      ; K kills up to a character
    JP Z,EditKill
    CP 'H'-'0'                      ; H hacks off the rest and inserts
    JP Z,EditHack
    CP 'A'-'0'                      ; A starts again with the unchanged line
    LD A,$07                        ; any other key rings the bell
    JP NZ,PrintCharacter
    POP BC                          ; drop the return address to ReadEditCommand
    POP DE                          ; DE = the line number
    CALL PrintNewLine
    JP EditStatement::HaveNumber
.endproc

;; Handles space in EDIT, printing and moving past up to D characters of the line.
;;
;; In:    HL = the cursor, B = its position, D = the count
;; Out:   HL, B = moved past the characters
;; Also: SPED (L2BAS)
.proc EditSpace
    LD A,[HL]
    OR A
    RET Z                           ; stop at the end of the line
    INC B                           ; advance the cursor's position
    CALL PrintWithNewLines
    INC HL
    DEC D
    JP NZ,EditSpace                 ; repeat count times
    RET
.endproc

;; Handles the EDIT K command, deleting characters up to the D-th occurrence of a typed character.
;;
;; The deleted characters are shown between backslashes; K returns through <PrintBackslash> to print the closing one.
;;
;; In:    HL = the cursor, B = its position, C = the line's length, D = the count
;; Also: KED (L2BAS)
.proc EditKill
    PUSH HL
    LD HL,PrintBackslash            ; return through PrintBackslash to close the backslashes
    EX [SP],HL
    SCF                             ; carry selects K's delete mode
.endproc

;; Handles the EDIT S command, moving the cursor to the D-th occurrence of a typed character.
;;
;; In:    HL = the cursor, B = its position, D = the count, carry = set for K (delete the characters passed)
;; Also: SED (L2BAS)
.proc EditSearch
    PUSH AF                         ; save the K or S mode
    CALL ReadKey                    ; E = the character to search for
    LD E,A
    POP AF
    PUSH AF
    CALL C,PrintBackslash           ; K opens its backslash
    ;; Also: SRCALP (L2BAS)
    NextCharacter:
    LD A,[HL]
    OR A
    JP Z,Done                       ; the line ended: stop searching
    CALL PrintWithNewLines
    POP AF
    PUSH AF
    CALL C,DeleteCharacter          ; K deletes the character instead of passing it
    JP C,CheckCharacterAt
    INC HL                          ; S moves past it
    INC B
    ;; Also: NOTSRC (L2BAS)
    CheckCharacterAt:
    LD A,[HL]
    CP E
    JP NZ,NextCharacter             ; not the character: keep going
    DEC D
    JP NZ,NextCharacter             ; stop at its D-th occurrence
    ;; Also: POPART (L2BAS)
    Done:
    POP AF                          ; drop the mode
    RET
.endproc

;; Handles the EDIT L command, printing the rest of the line and starting again at its beginning.
;; Also: LED (L2BAS)
.proc EditList
    CALL PrintExpandedLine          ; print the rest of the line
    CALL PrintNewLine
    POP BC                          ; drop the return address to ReadEditCommand
    JP EditStatement::RestartLine
.endproc

;; Handles the EDIT D command, deleting D characters and showing them between backslashes.
;;
;; In:    HL = the cursor, C = the line's length, D = the count
;; Also: DED (L2BAS)
.proc EditDelete
    LD A,[HL]
    OR A
    RET Z                           ; nothing to delete at the end of the line
    LD A,$5C                        ; open the backslashes
    CALL PrintWithNewLines
    ;; Also: DELLP (L2BAS)
    NextCharacter:
    LD A,[HL]
    OR A
    JP Z,PrintBackslash             ; the line ended: close the backslashes
    CALL PrintWithNewLines
    CALL DeleteCharacter            ; remove it from the line
    DEC D
    JP NZ,NextCharacter
.endproc

;; Prints the backslash that brackets the characters EDIT deletes.
;;
;; Out:   A = the backslash
;; Also: TYPSLH (L2BAS)
.proc PrintBackslash
    LD A,$5C
    CALL PrintCharacter
    RET
.endproc

;; Handles the EDIT C command, replacing D characters with typed ones.
;;
;; A replacement must be printable, or a line feed, bell or tab; any other key rings the bell and is ignored.
;;
;; In:    HL = the cursor, B = its position, D = the count
;; Also: CED (L2BAS)
.proc EditChange
    LD A,[HL]
    OR A
    RET Z                           ; nothing to change at the end of the line
    ReadReplacement:
    CALL ReadKey                    ; read the replacement
    CP ' '
    JP NC,Replace                   ; printable
    CP Ascii::LF                    ; line feed
    JP Z,Replace
    CP $07                          ; bell
    JP Z,Replace
    CP Ascii::HT                    ; tab
    JP Z,Replace
    LD A,$07                        ; any other control character: ring the bell
    CALL PrintCharacter
    JP ReadReplacement
    Replace:
    LD [HL],A                       ; overwrite the line's character
    CALL PrintWithNewLines
    INC HL
    INC B
    DEC D
    JP NZ,EditChange
    RET
.endproc

;; Handles the EDIT H command, removing the rest of the line and entering insert mode.
;; Also: HED (L2BAS)
.proc EditHack
    LD [HL],$00                     ; end the line at the cursor
    LD C,B                          ; C = the new length
.endproc

;; Handles the EDIT X command, moving to the end of the line and entering insert mode.
;; Also: XED (L2BAS)
.proc EditExtend
    LD D,$FF                        ; as many characters as remain
    CALL EditSpace                  ; move to the end of the line
.endproc

;; Handles the EDIT I command, inserting typed characters until Return or Escape.
;;
;; Rubout and underline delete the character before the cursor, echoing an underline; backspace deletes it,
;; backing up. Return ends the edit, Escape returns to the command loop, and other control characters except
;; line feed, bell and tab are ignored.
;;
;; In:    HL = the cursor, B = its position, C = the line's length
;; Also: IED (L2BAS)
.proc EditInsert
    CALL ReadKey
    CP $7F                          ; rubout
    JP Z,DeleteBefore
    CP Ascii::BS                    ; backspace
    JP Z,DeleteBefore::Echo
    CP Ascii::CR
    JP Z,EditReturn                 ; Return ends the edit
    CP $1B
    RET Z                           ; Escape leaves insert mode
    CP $08
    JP Z,DeleteBefore::Echo
    CP Ascii::LF                    ; line feed, bell and tab are inserted
    JP Z,InsertCharacter
    CP $07
    JP Z,InsertCharacter
    CP $09
    JP Z,InsertCharacter
    CP ' '
    JP C,EditInsert                 ; ignore other control characters
    CP '_'
    JP NZ,InsertCharacter           ; insert anything else; underline is a rubout
.endproc

;; Deletes the character before the cursor in EDIT's insert mode, echoing an underline (rubout) or A (backspace).
;;
;; In:    HL = the cursor, B = its position, C = the line's length
;; Entry: Echo = A = the character to echo
;; Also: TYPARW (L2BAS)
.proc DeleteBefore
    LD A,'_'
    ;; Also: TYPAR1 (L2BAS)
    Echo:
    DEC B
    INC B
    JP Z,InsertCharacter::Refuse    ; at the line's start: nothing to delete
    CALL PrintWithNewLines
    DEC HL                          ; move the cursor back
    DEC B
    LD DE,EditInsert                ; return to insert mode after deleting
    PUSH DE
.endproc

;; Deletes the character at HL in EDIT by moving the rest of the line, with its zero, down a byte.
;;
;; In:    HL = the character, C = the line's length
;; Out:   C = one less, carry = set
;; Keeps: HL, B, DE
;; Also: DELCHR (L2BAS)
.proc DeleteCharacter
    PUSH HL
    DEC C                           ; the line is one shorter
    ;; Also: CMPRSS (L2BAS)
    NextCharacter:
    LD A,[HL]
    OR A
    SCF
    JP Z,PopHlAndReturn             ; done at the zero, with carry set
    INC HL
    LD A,[HL]                       ; move the next character down
    DEC HL
    LD [HL],A
    INC HL
    JP NextCharacter
.endproc

;; Inserts the typed character in A at the cursor in EDIT if the line has room; otherwise rings the bell.
;;
;; In:    A = the character, HL = the cursor, B = its position, C = the line's length
;; Also: NTARRW (L2BAS)
.proc InsertCharacter
    PUSH AF
    LD A,C
    CP $FF                          ; room only while the length is under 255
    JP C,Insert
    POP AF                          ; the line is full: refuse the key
    ;; Also: DINGI (L2BAS)
    Refuse:
    LD A,$07                        ; ring the bell
    CALL PrintCharacter
    ReadNext:
    JP EditInsert
    ;; Also: OKINS (L2BAS)
    Insert:
    SUB B                           ; A = the characters after the cursor
    INC C                           ; the line is one longer
    INC B                           ; the cursor moves right
    PUSH BC
    EX DE,HL                        ; DE = the cursor
    LD L,A
    LD H,$00
    ADD HL,DE                       ; HL = the zero at the line's end
    LD B,H                          ; BC = the last byte to move
    LD C,L
    INC HL                          ; HL = its destination, a byte up
    CALL CopyBlockUp                ; open a gap at the cursor
    POP BC
    POP AF
    LD [HL],A                       ; put the typed character in the gap
    CALL PrintWithNewLines
    INC HL
    JP ReadNext
.endproc

;; Handles backspace in EDIT's command mode, moving the cursor back and echoing a backspace.
;;
;; With a repeat count, only the first step backspaces: the rest continue as rubouts (<EditRubout>).
;;
;; In:    HL = the cursor, B = its position, D = the count
;; Also: DELED (L2BAS)
.proc EditBackspace
    LD A,B
    OR A
    RET Z                           ; already at the line's start
    DEC HL                          ; move the cursor back
    LD A,$08                        ; and back up on the screen
    CALL PrintWithNewLines
    DEC B
    DEC D
    JP NZ,EditRubout
    RET
.endproc

;; Handles rubout in EDIT's command mode, moving the cursor back D characters and echoing each one.
;;
;; In:    HL = the cursor, B = its position, D = the count
.proc EditRubout
    LD A,B
    OR A
    RET Z                           ; already at the line's start
    DEC B
    DEC HL
    LD A,[HL]                       ; echo the character passed over
    CALL PrintWithNewLines
    DEC D
    JP NZ,EditRubout
    RET
.endproc

;; Handles Return in EDIT, printing the rest of the line and ending the edit as E does.
;; Also: CRED (L2BAS)
.proc EditReturn
    CALL PrintExpandedLine          ; print the rest of the line
.endproc

;; Handles the EDIT E command, ending the edit and entering the changed line.
;;
;; A typed line (number $FFFF) returns to <ReadLine>'s caller with HL at <InputComma>; a program line is entered through
;; the line-entry code (<EnterLine>), as if typed.
;; Also: EED (L2BAS)
.proc EditEnd
    CALL PrintNewLine
    POP BC                          ; drop the return address to ReadEditCommand
    POP DE                          ; DE = the line number
    LD A,D
    AND E
    INC A                           ; zero when DE is $FFFF, a typed line
.endproc

;; Returns a typed line from EDIT, or enters an edited program line in the program.
;;
;; Interpreter.asm jumps here with zero clear after AUTO, to enter the line it read.
;;
;; In:    DE = the line number, zero = set for a typed line, InputBuffer = the line
;; Out:   HL = <InputComma>, for a typed line
;; Also: EDITRT (L2BAS)
.proc EnterEditedLine
    LD HL,InputComma
    RET Z                           ; a typed line: back to ReadLine's caller
    SCF                             ; carry: the line has a number
    PUSH AF
    INC HL                          ; HL = InputBuffer
    JP EnterLine                    ; enter it in the program
.endproc

;; Handles the EDIT Q command, abandoning the changes: a program line is left as it was, a typed line ends at the
;; cursor.
;; Also: QED (L2BAS)
.proc EditQuit
    POP BC                          ; drop the return address to ReadEditCommand
    POP DE                          ; DE = the line number
    LD A,D
    AND E
    INC A                           ; zero when DE is $FFFF, a typed line
    JP Z,FinishTypedLine            ; end the typed line at the cursor and return it
    JP ReadyForCommand              ; leave the program line unchanged
.endproc

;; Executes the USING part of `PRINT`, printing the values that follow by the format string.
;;
;; The format is scanned for fields; text between them is printed as it is. Each field's description is built in
;; registers: D = the flags ($80 formatted, $40 commas, $20 asterisk fill, $10 dollar sign, $08 a + sign,
;; $04 a trailing sign, $01 exponential form), E = the digits before the point and C = the point and those after it,
;; B = the format characters left. The stack holds the format's descriptor, whether values remain, and the text pointer.
;; <ReadingData>, `READ`'s flag, records here whether a value was printed in the pass over the format.
;;
;; In:    HL = the text after USING
;; Errors: FC (5) when a pass over the format prints no value, or for a field over 24 digits; SN (2) for a bad
;;          separator; TM (13) for a format or string field that is not a string
;; Also: PRINUS (GWBAS)
.proc PrintUsing
    CALL EvaluateExpression::AfterCharacter ; evaluate the format string
    CALL CheckString                ; it must be a string
    CALL CheckCharacter             ; check for the semicolon
    .byte ';'
    EX DE,HL                        ; DE = the text pointer
    LD HL,[AccumulatorLow]          ; HL = the format's descriptor, from AccumulatorLow
    JP StartPass
    ;; Starts another pass over the format string for the values left, unless the last pass printed none.
    ;; Also: REUSST (GWBAS)
    NextPass:
    LD A,[ReadingData]              ; was a value printed in the last pass?
    OR A
    JP Z,CheckPrinted               ; a format with no fields cannot print values
    POP DE                          ; DE = the format's descriptor
    EX DE,HL                        ; HL = the descriptor, DE = the text pointer
    ;; Also: INIUS (GWBAS)
    StartPass:
    PUSH HL                         ; save the format's descriptor
    XOR A
    LD [ReadingData],A              ; no value printed in this pass yet
    INC A                           ; zero clear: values remain
    PUSH AF
    PUSH DE                         ; save the text pointer
    LD B,[HL]                       ; B = the format's length
    OR B
    ;; Also: FCERR3 (GWBAS)
    CheckPrinted:
    JP Z,IllegalFunctionCall        ; no value printed; not taken in the first pass
    INC HL                          ; HL = the format's text
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    JP ScanFormat
.endproc

;; Scans a \...\ string field after its opening backslash, its width the backslashes and the spaces between.
;;
;; In:    HL = the format after the backslash, B = the characters left
;; Also: BGSTRF (GWBAS)
.proc ScanStringField
    LD E,B                          ; E = the characters left, in case no field forms
    PUSH HL                         ; save the position after the backslash
    LD C,$02                        ; a \ \ field is at least two wide
    ;; Also: LPSTRF (GWBAS)
    NextCharacter:
    LD A,[HL]
    INC HL
    CP $5C
    JP Z,PrintStringField           ; a closing backslash completes the field
    CP ' '
    JP NZ,NoField                   ; only spaces may come between the backslashes
    INC C                           ; widen the field
    DEC B
    JP NZ,NextCharacter
    ;; Prints the backslash of an unfinished string field as text and resumes the scan.
    ;; Also: NOSTRF (GWBAS)
    NoField:
    POP HL                          ; back to just after the backslash
    LD B,E                          ; restore the count of characters left
    LD A,$5C                        ; print the backslash as text
.endproc

;; Prints the format character in A as text, after any pending +, then scans for the next field.
;; Also: NEWUCH (GWBAS)
.proc PrintFormatText
    CALL PrintPendingPlus
    CALL PrintCharacter
.endproc

;; Scans the format string at HL for the next field, printing the text before it.
;;
;; In:    HL = the format, B = the characters left
;; Also: PRCCHR (GWBAS)
.proc ScanFormat
    XOR A                           ; start a new field: no flags or digits yet
    LD E,A
    LD D,A
    ;; Also: PLSFIN (GWBAS)
    NextCharacter:
    CALL PrintPendingPlus
    LD D,A                          ; D = the field's flags
    LD A,[HL]                       ; A = the next format character
    INC HL
    CP '!'                          ; ! is a one-character string field
    JP Z,PrintFirstCharacter
    CP '#'                          ; # starts a numeric field
    JP Z,CountDigit
    CP '&'                          ; & prints the whole string
    JP Z,PrintWholeString
    DEC B
    JP Z,EndFormat                  ; the format's last character
    CP '+'                          ; + asks for a sign before the number
    LD A,$08                        ; the leading sign flag
    JP Z,NextCharacter
    DEC HL
    LD A,[HL]                       ; reread the character
    INC HL
    CP '.'                          ; a period may start a numeric field
    JP Z,ScanPoint
    CP '_'                          ; an underline prints the next character as text
    JP Z,PrintLiteral
    CP $5C                          ; a backslash may start a string field
    JP Z,ScanStringField
    CP [HL]                         ; the rest need a doubled character
    JP NZ,PrintFormatText
    CP '$'                          ; $$ is a floating dollar sign
    JP Z,DollarField
    CP '*'                          ; ** fills leading spaces with asterisks
    JP NZ,PrintFormatText
    LD A,B
    INC HL
    CP $02                          ; room for a $ after the **?
    JP C,AfterAsterisks
    LD A,[HL]                       ; **$ adds a dollar sign too
    CP '$'
    ;; Also: NOTSPC (GWBAS)
    AfterAsterisks:
    LD A,$20                        ; the asterisk fill flag
    JP NZ,SkipDoubled               ; a plain ** field
    DEC B                           ; count the $
    INC E                           ; which takes a digit position
    .byte $FE                       ; CP n: skips the XOR A
    ;; Also: DOLRNM (GWBAS)
    DollarField:
    XOR A
    ADD A,$10                       ; add the dollar sign flag
    INC HL                          ; skip the doubled character
    ;; Also: SPCNUM (GWBAS)
    SkipDoubled:
    INC E                           ; the doubled characters count as digits
    ADD A,D
    LD D,A                          ; merge into the field's flags
    ;; Also: NUMNUM (GWBAS)
    CountDigit:
    INC E                           ; one more digit before the point
    LD C,$00                        ; no digits after the point yet
    DEC B
    JP Z,PlaceSign                  ; the format ended within the field
    LD A,[HL]
    INC HL
    CP '.'                          ; a period starts the fraction's digits
    JP Z,ScanPoint::CountDigit
    CP '#'                          ; another digit
    JP Z,CountDigit
    CP ','                          ; a comma asks for thousands separators
    JP NZ,ScanExponent
    LD A,D
    OR $40                          ; the comma flag
    LD D,A
    JP CountDigit
.endproc

;; Starts a numeric field at a period in the format string if a number sign follows it.
;; Also: DOTNUM (GWBAS)
.proc ScanPoint
    LD A,[HL]
    CP '#'                          ; a digit must follow the period
    LD A,'.'
    JP NZ,PrintFormatText           ; otherwise print the period as text
    LD C,$01                        ; C counts the point
    INC HL
    ;; Also: AFTDOT (GWBAS)
    CountDigit:
    INC C                           ; count a digit after the point
    DEC B
    JP Z,PlaceSign                  ; the format ended within the field
    LD A,[HL]
    INC HL
    CP '#'
    JP Z,CountDigit                 ; more of the fraction's digits
.endproc

;; Checks a numeric field for the four carets that ask for exponential form.
;;
;; Without them, it returns to <ScanExponent::NoExponent>, which puts the format pointer and the field back.
;; Also: FINNUM (GWBAS)
.proc ScanExponent
    PUSH DE                         ; save the field's flags and digit count
    LD DE,NoExponent                ; return there to undo the lookahead if no carets
    PUSH DE
    LD D,H                          ; DE = the position to restore
    LD E,L
    CP '^'
    RET NZ
    CP [HL]                         ; four in a row are needed
    RET NZ
    INC HL
    CP [HL]
    RET NZ
    INC HL
    CP [HL]
    RET NZ
    INC HL
    LD A,B
    SUB $04
    RET C                           ; not enough format left for all four
    POP DE                          ; drop the ScanExponent::NoExponent return address
    POP DE                          ; restore the field's flags
    LD B,A                          ; B = the characters left after the carets
    INC D                           ; the exponential flag
    INC HL
    .byte $CA                       ; JP Z,nn, never taken after INC D: skips ScanExponent::NoExponent
    ;; Also: NOTSCI (GWBAS)
    NoExponent:
    EX DE,HL                        ; HL = the position after the field
    POP DE                          ; restore the field's flags and digits
.endproc

;; Finishes a numeric field: places its sign, a leading + or a trailing + or -, and prints the next value in it.
;; Also: ENDNUS (GWBAS)
.proc PlaceSign
    LD A,D                          ; A = the field's flags
    DEC HL                          ; back to the character after the field
    INC E                           ; count a position for the sign
    AND $08
    JP NZ,PrintNumberField          ; a leading + already gives the sign a place
    DEC E
    LD A,B
    OR A
    JP Z,PrintNumberField           ; the end of the format: no trailing sign
    LD A,[HL]
    SUB '-'
    JP Z,Trailing                   ; a trailing - prints a minus after negatives
    CP $FE                          ; '+' less '-': a trailing +
    JP NZ,PrintNumberField
    LD A,$08                        ; the trailing plus flag
    ;; Also: SGNTRL (GWBAS)
    Trailing:
    ADD A,$04                       ; the trailing sign flags: $04 minus, $0C plus
    ADD A,D
    LD D,A
    DEC B                           ; the sign character is used
.endproc

;; Evaluates the next value and prints it in the numeric field just scanned; FC error over 24 digits.
;; Also: ENDNUM (GWBAS)
.proc PrintNumberField
    POP HL                          ; HL = the text pointer
    POP AF                          ; zero when no values remain
    JP Z,FinishUsing                ; no value left: finish the statement
    PUSH BC                         ; save the digit counts and flags
    PUSH DE
    CALL EvaluateExpression         ; evaluate the value to print
    POP DE
    POP BC
    PUSH BC
    PUSH HL
    LD B,E                          ; B = the digits before the point
    LD A,B
    ADD A,C                         ; the digits in all
    CP 25
    JP NC,IllegalFunctionCall       ; more than 24 is an FC error
    LD A,D
    OR $80                          ; bit 7 asks FormatWithFlags for formatted output
    CALL FormatWithFlags            ; format the number into a string
    CALL PrintText                  ; and print it
.endproc

;; Reads the separator after a value, then recomputes the position in the format and continues the scan.
;; Also: FNSTRF (GWBAS)
.proc ReadUsingSeparator
    POP HL                          ; HL = the text pointer
    DEC HL                          ; reread the character after the value
    CALL GetNextCharacter
    SCF                             ; carry asks for a new line at the end
    JP Z,ResumeFormat               ; the statement ends after this value
    LD [ReadingData],A              ; a value was printed in this pass
    CP ';'                          ; a semicolon or comma may separate the values
    JP Z,SkipSeparator
    CP ','
    JP NZ,SyntaxError               ; anything else is a syntax error
    ;; Also: SEMUSN (GWBAS)
    SkipSeparator:
    CALL GetNextCharacter           ; skip the separator
    ;; Also: CRDNUS (GWBAS)
    ResumeFormat:
    POP BC                          ; B = the format characters left
    EX DE,HL                        ; DE = the text pointer
    POP HL                          ; HL = the format's descriptor
    PUSH HL                         ; keep it for the next value
    PUSH AF                         ; save whether the statement ended
    PUSH DE                         ; save the text pointer
    LD A,[HL]
    SUB B                           ; A = the format characters used
    INC HL                          ; HL = the format's text
    LD D,$00
    LD E,A
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    ADD HL,DE                       ; HL = the position after this field
    ;; Also: CHKUSI (GWBAS)
    CheckFormat:
    LD A,B
    OR A
    JP NZ,ScanFormat                ; format remains: keep scanning
    JP EndFormat::CheckValues       ; the format is used up
.endproc

;; Prints the format's last character as text and ends the pass, reusing the format if values remain.
;; Also: REUSIN (GWBAS)
.proc EndFormat
    CALL PrintPendingPlus
    CALL PrintCharacter
    ;; Also: FINUSI (GWBAS)
    CheckValues:
    POP HL                          ; HL = the text pointer
    POP AF                          ; zero clear when values remain
    JP NZ,PrintUsing::NextPass      ; values remain: start the format over
.endproc

;; Ends `PRINT USING`: a new line unless a separator ended the statement, then frees the format string.
;; Also: FLDFIN (GWBAS)
.proc FinishUsing
    CALL C,PrintNewLine             ; new line unless a separator ended the statement
    EX [SP],HL                      ; HL = the format's descriptor
    CALL FreeStringAtHl             ; free the format string
    POP HL                          ; HL = the text pointer
    JP FinishPrint                  ; finish the PRINT
.endproc

;; Prints the format character after an underline as text.
;; Also: LITCHR (GWBAS)
.proc PrintLiteral
    CALL PrintPendingPlus
    DEC B
    LD A,[HL]                       ; the character after the underline
    INC HL
    CALL PrintCharacter
    JP ReadUsingSeparator::CheckFormat
.endproc

;; Handles the & field, which prints a whole string.
;; Also: VARSTR (GWBAS)
.proc PrintWholeString
    LD C,$00                        ; width 0: the string's own length
    JP PrintStringField::HaveFormat
.endproc

;; Handles the ! field, which prints a string's first character.
;; Also: SMSTRF (GWBAS)
.proc PrintFirstCharacter
    LD C,$01                        ; a ! field is one wide
    .byte $3E                       ; LD A,n: skips the POP AF
.endproc

;; Prints the next value, a string, in a string field of width C, padding it with spaces.
;;
;; Entry: HaveFormat = for ! and &, which have no format pointer saved by <ScanStringField>
;; Also: ISSTRF (GWBAS)
.proc PrintStringField
    POP AF                          ; drop the position saved by ScanStringField
    ;; Also: ISSTR1 (GWBAS)
    HaveFormat:
    DEC B                           ; count the field's last character
    CALL PrintPendingPlus
    POP HL                          ; HL = the text pointer
    POP AF                          ; zero when no values remain
    JP Z,FinishUsing                ; nothing left to print
    PUSH BC                         ; save the counts
    CALL EvaluateExpression         ; evaluate the value to print
    CALL CheckString                ; it must be a string
    POP BC
    PUSH BC
    PUSH HL
    LD HL,[AccumulatorLow]          ; HL = its descriptor, from AccumulatorLow
    LD B,C                          ; B = the field's width
    LD C,$00                        ; taken from the first character
    LD A,B
    PUSH AF                         ; save the width
    LD A,B
    OR A
    CALL NZ,TakeSubstring           ; take up to the width, unless &
    CALL PrintStringValue           ; print it
    LD HL,[AccumulatorLow]
    POP AF
    OR A
    JP Z,ReadUsingSeparator         ; & pads nothing
    SUB [HL]                        ; B = the padding after the string
    LD B,A
    LD A,' '                        ; pad with spaces
    INC B                           ; offset the DEC B at PadStringField
.endproc

;; Pads a string field with B-1 spaces, then reads the separator after the value.
;; Also: UPRTSP (GWBAS)
.proc PadStringField
    DEC B
    JP Z,ReadUsingSeparator         ; padding done: on to the next value
    CALL PrintCharacter
    JP PadStringField
.endproc

;; Prints a plus sign when D is not zero, for a + before a `PRINT USING` field.
;;
;; In:    D = the field's flags, not zero when a + is pending
;; Keeps: AF
;; Also: PLSPRT (GWBAS)
.proc PrintPendingPlus
    PUSH AF
    LD A,D                          ; D not zero: a + is pending
    OR A
    LD A,'+'
    CALL NZ,PrintCharacter
    POP AF
    RET
.endproc

;; Prints the character in A on the current device: an open file, the printer, or the console.
;;
;; With <ActiveFile> set, the character goes to the file through <PrintToFile>. With <PrinterOutput> set, it goes to the
;; printer, here: backspace moves <PrinterColumn> back, tab prints spaces to the next multiple of 8, Return sets
;; <PrinterColumn> to 0, the control characters below it leave it alone, and any other character at the width in
;; <PrinterWidth> ($FF for none) ends the line first. Otherwise it goes to the console through <PrintOnConsole>.
;;
;; In:    A = the character
;; Also: OUTDO (GWBAS)
.proc PrintCharacter
    PUSH AF
    PUSH HL
    CALL IsOutputToFile             ; is a file open for output?
    JP NZ,PrintToFile               ; yes: write the character to it
    POP HL
    LD A,[PrinterOutput]            ; LPRINT or LLIST
    OR A
    JP Z,PrintOnConsole             ; no: the console
    POP AF
    PUSH AF
    CP $08
    JP NZ,NotBackspace
    LD A,[PrinterColumn]            ; backspace: one column back, not past 0
    SUB $01
    JP C,Send
    LD [PrinterColumn],A
    Send:
    POP AF
    JP SendToPrinter
    NotBackspace:
    CP $09
    JP NZ,NotTab
    NextSpace:
    LD A,' '                        ; tab: spaces to the next multiple of 8
    CALL PrintCharacter
    LD A,[PrinterColumn]
    AND $07
    JP NZ,NextSpace
    POP AF
    RET
    NotTab:
    POP AF
    PUSH AF
    SUB $0D
    JP Z,SetColumn                  ; Return: back to column 0
    JP C,Printed                    ; other control characters below it keep the column
    LD A,[PrinterWidth]             ; the printer's width
    INC A
    LD A,[PrinterColumn]
    JP Z,Advance                    ; width 255: no limit
    PUSH HL
    LD HL,PrinterWidth
    CP [HL]
    POP HL
    CALL Z,PrinterNewLine           ; at the width: end the line first, A = 0
    Advance:
    CP $FF
    JP Z,Printed                    ; the column stops at 255
    INC A
    SetColumn:
    LD [PrinterColumn],A
    Printed:
    POP AF
.endproc

;; Sends the character in A to the printer through the BIOS's LIST entry.
;;
;; In:    A = the character
;; Keeps: AF, BC, DE, HL
;; Also: LPROUT (GWBAS)
.proc SendToPrinter
    PUSH AF
    PUSH BC
    PUSH DE
    PUSH HL
    LD C,A
    ;; the BIOS's LIST address, patched in by Init.asm
    ListCall = * + 1
    CALL $0000                      ; the BIOS's LIST: print C
    POP HL
    POP DE
    POP BC
    POP AF
    RET
.endproc

;; Ends LPRINT or <LlistStatement> output: sends output back to the console and ends a pending printer line.
;;
;; Out:   A = 0, PrinterOutput = 0
;; Keeps: BC, DE, HL
;; Also: FINLPT (GWBAS)
.proc FinishPrinter
    XOR A
    LD [PrinterOutput],A            ; output back to the console
    LD A,[PrinterColumn]
    OR A
    RET Z                           ; the printer is at the start of a line
.endproc

;; Sends Return and line feed to the printer and sets its column, <PrinterColumn>, to 0.
;;
;; Out:   A = 0
;; Keeps: BC, DE, HL
.proc PrinterNewLine
    LD A,Ascii::CR
    CALL SendToPrinter
    LD A,$0A
    CALL SendToPrinter
    XOR A
    LD [PrinterColumn],A
    RET
.endproc

;; Prints the character on the stack on the console, tracking <CursorColumn>, unless Control-O suppresses output.
;;
;; Backspace moves <CursorColumn> back and is not printed at column 0; tab prints spaces to the next multiple of 8;
;; other control characters leave <CursorColumn> alone; a printable character at the width in <TerminalWidth> ($FF for
;; none) starts a new line first. List.asm pushes AF and jumps here to print on the console whatever the device.
;;
;; In:    SP = at the AF pushed with the character in A, over the return address
.proc PrintOnConsole
    LD A,[OutputSuppressed]         ; Control-O suppresses output
    OR A
    JP NZ,PopAfAndReturn            ; suppressed: drop the character
    POP AF
    PUSH BC
    PUSH AF
    CP $08
    JP NZ,NotBackspace
    LD A,[CursorColumn]             ; backspace: one column back
    OR A
    JP Z,Drop                       ; not past column 0, and not printed there
    DEC A
    LD [CursorColumn],A
    LD A,$08
    JP Send
    NotBackspace:
    CP $09
    JP NZ,NotTab
    NextSpace:
    LD A,' '                        ; tab: spaces to the next multiple of 8
    CALL PrintCharacter
    LD A,[CursorColumn]
    AND $07
    JP NZ,NextSpace
    Drop:
    POP AF
    POP BC
    RET
    NotTab:
    CP ' '
    JP C,Send                       ; control characters keep the column
    LD A,[TerminalWidth]            ; the console's width
    LD B,A
    LD A,[CursorColumn]
    INC B
    JP Z,Advance                    ; width 255: no limit
    DEC B
    CP B
    CALL Z,PrintNewLine             ; at the width: start a new line, A = 0
    Advance:
    CP $FF
    JP Z,Send                       ; the column stops at 255
    INC A
    LD [CursorColumn],A
    Send:
    POP AF
    POP BC
    PUSH AF                         ; a PUSH and POP that do nothing
    POP AF
    PUSH AF
    PUSH BC
    PUSH DE
    PUSH HL
    LD C,A
    ;; the BIOS's CONOUT address, patched in by Init.asm
    ConoutCall = * + 1
    CALL $0000                      ; the BIOS's CONOUT: print C
    POP HL
    POP DE
    POP BC
    POP AF
    RET
.endproc

;; Reads a character for <ReadLine>: from the file being loaded when <ActiveFile> is set, otherwise from the console.
;;
;; At the end of the file being loaded, it closes it (<CloseProgramFile>), then goes back to CHAIN (<FinishChain>) if
;; <Chaining> is set, runs the program through <NextStatement> if the load was a RUN (<RunAfterLoad>), or prints Ok
;; and returns zero.
;;
;; Out:   A = the character, zero at the end of a loaded file
;; Also: INCHR (GWBAS)
.proc ReadLineCharacter
    CALL IsOutputToFile             ; reading a file?
    JP Z,ReadKey                    ; no: the console
    CALL ReadFileCharacter          ; read a character from it, carry = the end
    RET NC
    PUSH BC
    PUSH DE
    PUSH HL
    CALL CloseProgramFile           ; close the file
    POP HL
    POP DE
    POP BC
    LD A,[Chaining]                 ; a CHAIN in progress?
    OR A
    JP NZ,FinishChain               ; yes: back to the chain code
    LD A,[RunAfterLoad]             ; RUN "file", or LOAD "file",R?
    OR A
    JP Z,Loaded
    LD HL,NextStatement             ; yes: clear the variables and run it
    PUSH HL
    JP ResetProgramState
    Loaded:
    PUSH HL
    PUSH BC
    PUSH DE
    LD HL,ReadyMessage              ; a LOAD: print Ok
    CALL PrintText
    POP DE
    POP BC
    XOR A
    POP HL
    RET
.endproc

;; Waits for a key at the console through the BIOS's CONIN, toggling output on Control-O.
;;
;; Control-O complements <OutputSuppressed>, printing ^O when it turns output off and again when it turns it back on,
;; and returns zero in place of the key.
;;
;; Out:   A = the key, without its top bit; zero after Control-O
;; Also: INCHRI (GWBAS)
.proc ReadKey
    PUSH BC
    PUSH DE
    PUSH HL
    ;; the BIOS's CONIN address, patched in by Init.asm
    ConinCall = * + 1
    CALL $0000                      ; the BIOS's CONIN: A = the key
    POP HL
    POP DE
    POP BC
    AND $7F
    CP $0F
    RET NZ                          ; anything but Control-O
    LD A,[OutputSuppressed]
    OR A
    CALL Z,EchoControlO             ; turning output off: print ^O first, A = 0
    CPL
    LD [OutputSuppressed],A
    OR A
    JP Z,EchoControlO               ; turning it back on: print ^O, A = 0
    XOR A
    RET
.endproc

;; Starts a new line on the console unless it is already at the start of one (<CursorColumn>, zero).
;;
;; Out:   A = 0
;; Also: CRDONZ (GWBAS)
.proc StartNewLine
    LD A,[CursorColumn]
    OR A
    RET Z                           ; already at the start of a line
    JP PrintNewLine
.endproc

;; Ends the line typed into the buffer at HL with a zero and prints a new line, returning HL at <InputComma>.
;;
;; In:    HL = the end of the line
;; Out:   HL = <InputComma>, A = 0
;; Also: FININL (GWBAS)
.proc FinishTypedLine
    LD [HL],$00
    LD HL,InputComma
.endproc

;; Prints Return and line feed on the current device, and resets its column.
;;
;; Out:   A = 0
;; Also: CRDO (GWBAS)
.proc PrintNewLine
    LD A,Ascii::CR
    CALL PrintCharacter
    LD A,$0A
    CALL PrintCharacter
.endproc

;; Resets the current device's column after a new line, sending the console <NullCount> less one nulls.
;;
;; Out:   A = 0, zero = set
;; Also: CRFIN (GWBAS)
.proc ResetColumn
    CALL IsOutputToFile             ; a file?
    JP Z,NotFile
    XOR A                           ; a file keeps no column here
    RET
    NotFile:
    LD A,[PrinterOutput]
    OR A
    JP Z,Console
    XOR A                           ; the printer: column 0
    LD [PrinterColumn],A
    RET
    Console:
    XOR A                           ; the console: column 0
    LD [CursorColumn],A
    LD A,[NullCount]                ; then the nulls a slow terminal needs
    NextNull:
    DEC A
    RET Z
    PUSH AF
    XOR A
    CALL PrintCharacter
    POP AF
    JP NextNull
.endproc

;; Checks the console between LIST's lines for Control-C, through the BIOS's CONST; Control-S pauses.
;;
;; Out:   A = 0 when no key was waiting
;; See:   <HandleWaitingKey>
;; Also: ISCNTC (L2BAS)
.proc CheckForKey
    PUSH BC
    PUSH DE
    PUSH HL
    ;; the BIOS's CONST address, patched in by Init.asm
    ConstCall = * + 1
    CALL $0000                      ; the BIOS's CONST: A not zero when a key waits
    POP HL
    POP DE
    POP BC
    OR A
    RET Z                           ; no key
.endproc

;; Reads the waiting key: Control-S pauses until another, Control-C stops the program, and any other is kept.
;;
;; The key, or the one that ends a pause, is kept in <HeldKey> for `INKEY$` and `INPUT$`. Control-C prints ^C and
;; stops the program through <StopStatement>, which returns at once for any other key. <NextStatement> calls here when
;; its own CONST call finds a key.
;; Also: CNTCCN (GWBAS)
.proc HandleWaitingKey
    CALL ReadKey
    CP $13                          ; Control-S: wait for another key
    CALL Z,ReadKey
    LD [HeldKey],A                  ; keep the key in HeldKey
    CP $03                          ; Control-C?
    CALL Z,EchoControlCharacter     ; print ^C, with zero set
    JP StopStatement                ; stops for Control-C, returns for any other key
.endproc

;; Returns `INKEY$`: the key kept in <HeldKey> or waiting at the console, or the null string.
;;
;; In:    HL = the text at `INKEY$`
;; Out:   HL = the text after it, AccumulatorLow = the string's descriptor, ValueType = 3
;; Also: INKEY (GWBAS)
.proc InkeyFunction
    CALL GetNextCharacter           ; step past the token
    PUSH HL
    CALL TakeKeptKey                ; a key kept from CheckForKey?
    JP NZ,HaveKey
    ;; the BIOS's CONST address, patched in by Init.asm
    ConstCall = * + 1
    CALL $0000                      ; the BIOS's CONST: A not zero when a key waits
    OR A
    JP Z,NoKey                      ; no key: the null string
    CALL ReadKey
    HaveKey:
    PUSH AF
    CALL ReserveOneCharacter        ; make a one-character string
    POP AF
    LD E,A
    CALL StoreOneCharacter          ; store the key in it and return it, not here
    NoKey:
    LD HL,ReadyMessage-1            ; the zero before Ok, a null string's descriptor
    LD [AccumulatorLow],HL          ; in AccumulatorLow
    LD A,$03                        ; a string
    LD [ValueType],A
    POP HL
    RET
.endproc

;; Takes the key <CheckForKey> kept in <HeldKey>, clearing it.
;;
;; Out:   A = the key, zero = set when there was none
;; Keeps: BC, DE, HL
.proc TakeKeptKey
    LD A,[HeldKey]
    OR A
    RET Z
    PUSH AF
    XOR A
    LD [HeldKey],A
    POP AF
    RET
.endproc

;; Prints the character in A through <PrintCharacter>; a line feed becomes a new line, ending with the column reset.
;;
;; In:    A = the character
;; Out:   A = the character
;; Also: OUTCH1 (GWBAS)
.proc PrintWithNewLines
    CALL PrintCharacter
    CP $0A
    RET NZ
    LD A,Ascii::CR                  ; follow a line feed with Return
    CALL PrintCharacter
    CALL ResetColumn                ; and reset the column
    LD A,$0A
    RET
.endproc

;; Checks that the destination leaves room below the strings (<CheckMemoryRoom>), then moves a block up in memory
;; (<CopyBlockUp>).
;;
;; In:    HL = the destination of the block's top byte, DE = the block's first byte, BC = its top byte
;; Out:   HL = DE, BC = the destination of the first byte
;; Errors: OM (7) when there is no room, even after a garbage collection
;; Also: BLTU (GWBAS)
.proc MoveBlockUp
    CALL CheckMemoryRoom
.endproc

;; Copies bytes downward from BC to HL until the source reaches DE, which moves a block up in memory.
;;
;; In:    BC = the block's top byte, HL = its destination, DE = the block's first byte
;; Out:   HL = DE, BC = the destination of the first byte
;; Also: BLTUC (GWBAS)
.proc CopyBlockUp
    PUSH BC
    EX [SP],HL                      ; swap HL and BC
    POP BC
    ;; Also: BLTLOP (L2BAS)
    NextByte:
    CALL CompareHlDe                ; zero once the source reaches DE (COMPAR)
    LD A,[HL]
    LD [BC],A
    RET Z
    DEC BC
    DEC HL
    JP NextByte
.endproc

;; Checks that 2*C bytes of stack can be used and still leave 29 levels free above <MemoryTop>; OM error if not.
;;
;; MBASIC's stack lives between <MemoryTop> and <StackTop>, so the room is measured from <MemoryTop>.
;;
;; In:    C = the number of two-byte entries needed
;; Out:   B = 0
;; Errors: OM (7), through <OutOfMemoryError>
;; Keeps: DE, HL
;; Also: GETSTK (GWBAS)
.proc CheckStackRoom
    PUSH HL
    LD HL,[MemoryTop]               ; the stack's lowest address
    LD B,$00
    ADD HL,BC
    ADD HL,BC                       ; HL = that plus two bytes per entry
    LD A,$C6                        ; HL = $FFC6 less HL: 256 - 2*29 levels kept free
    SUB L
    LD L,A
    LD A,$FF
    SBC A,H
    LD H,A
    JP C,OutOfMemoryError           ; an address that high can never fit
    ADD HL,SP                       ; carry when the stack is clear of it
    POP HL
    RET C
.endproc

;; Reports Out of memory after dropping every stack context, so that <StatementStack> restarts at <StackTop> less 2.
;;
;; Errors: OM (7)
;; Entry: Report = reports the error without touching <StatementStack>
;; Also: OMERR (GWBAS)
.proc OutOfMemoryError
    LD HL,[StackTop]
    DEC HL                          ; keep room for the FindForFrame stopper
    DEC HL
    LD [StatementStack],HL          ; where the stack restarts after the error
    ;; Also: OMERRR (GWBAS)
    Report:
    LD DE,ERROR_OUT_OF_MEMORY       ; Out of memory
    JP ReportError
.endproc

;; Checks that HL is below the strings (<StringsBottom>), collecting garbage once if not; OM error if it still is not.
;;
;; In:    HL = the highest address that will be used
;; Errors: OM (7), through <OutOfMemoryError::Report>
;; Keeps: BC, DE, HL
;; Also: REASON (GWBAS)
.proc CheckMemoryRoom
    CALL CompareWithStrings
    RET NC                          ; room enough
    PUSH BC
    PUSH DE
    PUSH HL
    CALL CollectGarbage             ; collect the garbage in string space
    POP HL
    POP DE
    POP BC
    CALL CompareWithStrings
    RET NC                          ; room now
    JP OutOfMemoryError::Report
.endproc

;; Compares HL with <StringsBottom>.
;;
;; In:    HL = the address
;; Out:   carry = set when HL is above <StringsBottom>
;; Keeps: BC, DE, HL
.proc CompareWithStrings
    PUSH DE
    EX DE,HL                        ; DE = the address
    LD HL,[StringsBottom]
    CALL CompareHlDe                ; StringsBottom less the address (COMPAR)
    EX DE,HL
    POP DE
    RET
.endproc
