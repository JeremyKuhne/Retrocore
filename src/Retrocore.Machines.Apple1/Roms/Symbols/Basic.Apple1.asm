; rom: $E000-$EFFF sha256=bf80009454610a1066489da635a8afb51ad42442d307251896a53bedbeaadd46
; data: $E16C-$E16C
; data: $E27F-$E27F
; data: $E368-$E36A
; data: $E563-$E56C
; data: $E61C-$E622
; data: $E98D-$EB99
; data: $EBFD-$EC00
; data: $EC1E-$EC3F
; data: $EC53-$EDFF
; data: $EE33-$EE33
; data: $EE9A-$EE9F
; data: $EEC9-$EECA
; data: $EF0D-$EF0F
; data: $EFAF-$EFB5
;; The names of the Apple-1's BASIC, $E000-$EFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

;; Rule 2: a statement in a numbered line: the statements only a program can use, then those of <SIMMED>, whose
;; bytes it shares.
;; > END ($51)
;; > INPUT ($52) SSTRDEST { SINVARS }
;; > INPUT ($53) SSTRING { SINVARS }
;; > INPUT ($54) SNUMVAR { SINVARS }
;; > FOR ($55) SNAME = ($56) SEXPR TO ($57) SEXPR [STEP ($58) SEXPR]
;; > NEXT ($59) SNAME { , ($5A) SNAME }
;; > RETURN ($5B)
;; > GOSUB ($5C) SEXPR
;; > and the alternatives of SIMMED
SSTMT = 2

;; the end of the match: the tokenizer returns
ENDLINE = 3

;; Rule 8: a string: a constant, or a variable with an optional substring.
;; > " ($28) SSTRCHR " ($29)
;; > SSTRVAR [( ($2A) SSUBSTR SRPAREN]
SSTRING = 8

;; Rule 10: a string variable to store into, with an optional position.
;; > SSTRVAR [( ($42) SEXPR SRPAREN]
SSTRDEST = 10

;; Rule 22: an operand without a sign; HIMEM= takes one.
;; > SNUMBER
;; > ( ($38) SEXPR SRPAREN
;; > SSTRING = ($39) SSTRING
;; > SSTRING # ($3A) SSTRING
;; > LEN( ($3B) SSTRING SRPAREN
;; > COLOR ($3C) | HIMEM ($3D) | LOMEM ($3E)
;; > SFUNC ( ($3F) SEXPR SRPAREN
;; > SNUMVAR
SUNSIGNED = 22

;; Rule 23: a numeric variable, or an element of an array.
;; > SNAME [( ($2D) SEXPR SRPAREN]
SNUMVAR = 23

;; Rule 25: a numeric variable's name: a letter and an optional digit.
;; > LETTER DIGIT
;; > LETTER
SNAME = 25

;; Rule 26: a statement allowed in a line without a number, and the rest of the statements of <SSTMT>.
;; > REM ($5D) { REMCHAR }
;; > SASSIGN
;; > LET ($5E) SASSIGN
;; > GOTO ($5F) SEXPR
;; > IF ($60) SEXPR STHEN
;; > PRINT ($61) SSTRING { SPRLIST }
;; > PRINT ($62) SEXPR { SPRLIST }
;; > PRINT ($63)
;; > POKE ($64) SEXPR , ($65) SEXPR
;; > COLOR= ($66) SEXPR
;; > PLOT ($67) SEXPR , ($68) SEXPR
;; > HLIN ($69) SEXPR , ($6A) SEXPR AT ($6B) SEXPR
;; > SSTMT2
SIMMED = 26

;; bit 6 of an item: the last item of its alternative
LAST = 64

;; The column the next character goes to, counted from 1 after a return.
;;
;; The terminal keeps its own cursor and cannot move it back, so <COUT> counts the columns here instead: TAB and
;; PRINT's commas print blanks until it passes their column, and the lister starts a new line when it gets past
;; column 32.
;; See: <COUT>, <NEXTTAB>, <TAB>, <LISTBYTECOL>
CH = $24

;; Where HIMEM= is moving the program to (2 bytes): it starts at the new HIMEM and steps down with each byte moved,
;; ending at the program's new start.
;; See: <VHIMEM>, <MOVEPROG>
NEWPP = $48

;; The lowest address of the variables, LOMEM (2 bytes): they grow upward from here to <PV>.
;;
;; The cold start (<COLD>) sets it to $0800, and LOMEM= (<VLOMEM>) changes it. <CLR> discards the variables by
;; setting <PV> back to it.
;; See: <HIMEM>, <PV>, <CLR>, <VLOMEM>
LOMEM = $4A

;; The address just above the program, HIMEM (2 bytes): the program grows downward from here to <PP>.
;;
;; The cold start (<COLD>) sets it to $1000, the top of a 4K machine, and HIMEM= (<VHIMEM>) moves it up, taking the
;; program with it. <NEW> discards the program by setting <PP> to it.
;; See: <LOMEM>, <PP>, <NEW>, <VHIMEM>
HIMEM = $4C

;; RND's random state (2 bytes, low byte first).
;;
;; Only RND changes it, so a program's first random numbers depend on what memory held when BASIC started.
;; See: <RND>
RNDL = $4E

;; The high byte of <RNDL>.
RNDH = $4F

;; The noun stack's low bytes: one per entry, indexed by X, which starts at $20 and counts down as entries are
;; pushed.
;;
;; While a statement runs, each operand (a "noun") takes one entry in three arrays: <NOUNSTKL>, <NOUNSTKH> and
;; <NOUNSTKC>. A number is its low byte here and its high byte in <NOUNSTKC>, with 0 in <NOUNSTKH>. A variable is its
;; address, low byte here and high byte in <NOUNSTKH>, which is never 0, so <GET16BIT> can tell the two apart. A
;; string takes two entries: its address, and above it the range of characters, the first index here and the end
;; index in <NOUNSTKH>. A push below X = 0 (<PUSHNOUNLO>) is an error, whose message is PPED AT (<PUSHNOUN_1>).
;;
;; These bytes overlap the tokenizer's <SYNSTKH>.
;; See: <NOUNSTKH>, <NOUNSTKC>, <GET16BIT>, <PUSHNOUN>, <SYNSTKH>
NOUNSTKL = $50

;; The tokenizer's syntax stack: the high byte of the syntax table address to return to, one per rule being
;; matched.
;;
;; The tokenizer pushes a frame when one syntax rule calls another (<CALLRULE>): the place in the caller here and in
;; <SYNSTKL>, and where the input and output stood in <TXTNDXSTK> and <TOKNDXSTK>, so a rule that fails can restore
;; them and let the caller try its next alternative. X indexes the frames, from $20 down. These bytes are the noun
;; stack's (<NOUNSTKL>) while a statement runs.
;; See: <SYNSTKL>, <TXTNDXSTK>, <TOKNDXSTK>, <SYNSTKDX>, <SYNTABL>
SYNSTKH = $58

;; The noun stack's high bytes of addresses: the high byte of a variable's address, or 0 for a number.
;;
;; For a string's second entry it is the index just past the string's last character.
;; See: <NOUNSTKL>, <NOUNSTKC>
NOUNSTKH = $78

;; The tokenizer's syntax stack: the low byte of the syntax table address to return to.
;; See: <SYNSTKH>
SYNSTKL = $80

;; The noun stack's high bytes of numbers.
;; See: <NOUNSTKL>, <NOUNSTKH>
NOUNSTKC = $A0

;; The tokenizer's syntax stack: <TXTNDX> as it was when each rule began, to back up to if the rule fails.
;; See: <SYNSTKH>, <TXTNDX>
TXTNDXSTK = $A8

;; The tokenizer's index of the last character it has matched in <IN>.
;;
;; It starts at $FF, before the line. When a rule fails, the tokenizer sets it back from <TXTNDXSTK>. INPUT reuses
;; it once the line is tokenized, to keep its place in the typed line's tokens.
;; See: <TOKNDX>, <TXTNDXSTK>, <COMMA_INPUT>
TXTNDX = $C8

;; A count of digits: <PRDEC> counts down the places of a number it prints and keeps the first digit that is not
;; 0 here; the tokenizer keeps the place in <IN> where a constant's digits start (<RULEMATCHED>).
;; See: <PRDEC>, <LEADZR>
LEADBL = $C9

;; The start of the program, PP (2 bytes): its lowest address. The program's lines lie from here up to <HIMEM>.
;;
;; Each line is a length byte (counting itself), the line number (low byte first), the line's tokens and $01, the
;; end-of-line token. Lines are kept in increasing order of their numbers. Entering a line moves the lines below it
;; down to make room, so <PP> moves down; <NEW> sets it to <HIMEM>.
;; See: <HIMEM>, <PV>, <FINDLINE>, <WARM>
PP = $CA

;; The end of the variables, PV (2 bytes): the address just past the last one. They lie from <LOMEM> up to here.
;;
;; Each variable is its two name bytes (<LOOKUPVAR>), the address of the next variable (2 bytes, which is <PV> for
;; the last), and its value: 2 bytes for a number, 2 for each element of an array, and the room its DIM gave for a
;; string, whose characters end in a byte with bit 7 clear. A memory full error comes when <PV> would reach <PP>.
;; See: <LOMEM>, <PP>, <CLR>, <NEWVAR>
PV = $CC

;; The main 16-bit accumulator (2 bytes, low byte first).
;;
;; <GET16BIT> leaves a noun's value here, and the arithmetic and the statements work on it. <DOTOKEN_2> also jumps
;; through it to run each token's routine, and <LOOKUPVAR> keeps the name it looks for here.
;; See: <GET16BIT>, <AUX>
ACC = $CE

;; A pointer that walks the variables (2 bytes) when <LOOKUPVAR> looks a name up.
;; See: <LOOKUPVAR>, <NEWVAR>
SRCH = $D0

;; The tokenizer's syntax stack: <TOKNDX> as it was when each rule began, to back up to if the rule fails.
;;
;; Its first byte is also the high byte of <SRCH>.
;; See: <SYNSTKH>, <TOKNDX>
TOKNDXSTK = $D1

;; A second 16-bit work location (2 bytes): the end of a variable <NEWVAR> adds.
;; See: <NEWVAR>
SRCH2 = $D2

;; The IF flag: bit 7 is set while the statement after a false IF's THEN is being skipped.
;;
;; <IF> sets it when the condition is 0. The interpreter (<EXECLINE_10>) then passes over tokens until the next colon or
;; the end of the line, and clears it there, so the statements after a colon run whatever the condition was.
;; See: <IF>, <EXECLINE>, <EXECLINE_10>
IFFLAG = $D4

;; The carriage return flag: bit 7 is set when PRINT has printed something and still owes the line a return.
;;
;; Printing a number or a string sets it (<PRINTNUM_1>, <SETCRFLAG>); a semicolon or comma at the end of PRINT clears
;; it, and <COLON> prints the return at the end of the statement while it is set.
;; See: <COLON>, <PRINTNUM>, <PRINTSTR>
CRFLAG = $D5

;; The token the interpreter is about to run (<DOTOKEN>), the operator whose priority decides what runs first.
;;
;; IF stores the THEN token in it so a false condition skips the rest of the statement.
;; See: <DOTOKEN>, <IF>
VERBNOW = $D6

;; The priority of the token waiting to run, which <DOTOKEN> compares with the operators on the stack.
;;
;; A left parenthesis sets it to $FF (<LEFT_PAREN>), above any operator's, so nothing waiting before the
;; parenthesis runs until the right parenthesis comes.
;; See: <DOTOKEN>, <LEFT_PAREN>, <TABLE1>
PRFLAG = $D7

;; A place to keep X while the lister uses it.
;; See: <UNPACK>
XSAVE = $D8

;; The run flag: bit 7 is set while a program runs, clear for an immediate statement.
;;
;; <GETNEXT> sets it for each statement; errors (<ERRMESS>) and END check it.
;; See: <GETNEXT>, <ERRMESS>
RUNFLAG = $D9

;; A second 16-bit accumulator (2 bytes), the other operand of the arithmetic and a pointer for string work.
;; See: <ACC>, <MULT>, <DIVMOD>
AUX = $DA

;; The address of the line running (2 bytes): its length byte, from which the run loop steps to the next line.
;;
;; GOSUB and FOR save it, and errors read the line number through it.
;; See: <GOLINE>, <PX>, <GOSUB>, <FOR>
PR = $DC

;; The address of the token being run (2 bytes).
;;
;; <GETVERB> steps it through the line. GOSUB and FOR save it to come back to.
;; See: <GETVERB>, <PR>, <GETNEXT>
PX = $E0

;; A work pointer (2 bytes): the next byte to list (<NextByte>), and the place to delete from when a line is
;; replaced.
;; See: <NextByte>, <DELLINE>
P1 = $E2

;; A work pointer (2 bytes): the line found by <FINDLINE>, the new start of the program while lines move, and the
;; listed token's flags.
;; See: <FINDLINE>, <CLOSEGAP>
P2 = $E4

;; A work pointer (2 bytes): where <FINDLINE> searches from, the end of a range to list or delete, and a remainder in
;; division.
;; See: <FINDLINE>, <COMMA_LIST>, <DIVMOD>
P3 = $E6

;; The tokenizer's index of the last token it has written in <IN>.
;;
;; The tokens go into <IN> after the line's text: the command loop sets it to the length of the line, and <PUTTOKEN>
;; adds each token after it. A line that fills the buffer is TOO LONG.
;; See: <TXTNDX>, <PUTTOKEN>, <TOKNDXSTK>
TOKNDX = $F1

;; A 16-bit number (2 bytes) being built from a constant's digits by the tokenizer (<RULEMATCHED>), or printed in
;; decimal by <PRDEC>.
;; See: <PRDEC>, <RULEMATCHED>
PCON = $F2

;; The step between line numbers in AUTO mode (2 bytes), 10 unless AUTO gives one.
;; See: <AUTO>, <COMMA_AUTO>, <AUTOLN>
AUTOINC = $F4

;; The next line number AUTO offers (2 bytes).
;; See: <AUTO>, <AUTOINC>, <WARM>
AUTOLN = $F6

;; The AUTO flag: bit 7 is set in AUTO mode, when the prompt offers the next line number.
;;
;; <AUTO> sets it; Control-D (<GETLINE>) and <NEW> clear it.
;; See: <AUTO>, <GETLINE>
AUTOFLAG = $F8

;; A character, or a count: the digit <PRDEC> is about to print, or the loop count of the tokenizer's multiply by 10.
;; See: <PRDEC>, <RULEMATCHED>
CHAR = $F9

;; What <PRDEC> prints for a leading zero: 0 prints nothing, $A0 a blank.
;;
;; The lister sets it to a blank so that line numbers line up; the prompt sets it to 0.
;; See: <PRDEC>, <UNPACK>
LEADZR = $FA

;; The number of FOR loops active, 0 to 8: an index into the FOR stack in page 1.
;; See: <FOR>, <NEXT>, <STK_20>
FORNDX = $FB

;; The number of GOSUBs active, 0 to 8: an index into the GOSUB stack in page 1.
;; See: <GOSUB>, <RETURN>, <STK_00>
GOSUBNDX = $FC

;; The tokenizer's syntax stack index: the frame of the rule being matched, from $20 down.
;; See: <SYNSTKH>, <MATCHITEM>
SYNSTKDX = $FD

;; A pointer into the syntax table (2 bytes): its low byte is always 0 (<CLR> clears it), and its high byte selects
;; the page, $EC or $ED. Y is the place in that page.
;; See: <SYNTABL>, <STARTRULE>
SYNPAG = $FE

;; The GOSUB stack's return token addresses, low bytes: <PX> at each GOSUB.
;;
;; <STK_08> holds the high bytes, and <STK_10> and <STK_18> the line (<PR>) to return to.
;; See: <GOSUB>, <RETURN>, <GOSUBNDX>
STK_00 = $0100

;; the GOSUB stack: return token addresses, high bytes
STK_08 = $0108

;; the GOSUB stack: return line addresses, low bytes
STK_10 = $0110

;; the GOSUB stack: return line addresses, high bytes
STK_18 = $0118

;; The FOR stack's loop variable addresses, low bytes.
;;
;; Each FOR keeps one entry across the columns from here: its variable's address (<STK_20>, <STK_28>), its step
;; (<STK_30>, <STK_38>), the line and token after the FOR to loop back to (<STK_40> to <STK_58>) and its limit
;; (<STK_60>, <STK_68>).
;; See: <FOR>, <TO>, <STEP>, <NEXT>, <FORNDX>
STK_20 = $0120

;; the FOR stack: loop variable addresses, high bytes
STK_28 = $0128

;; the FOR stack: steps, low bytes
STK_30 = $0130

;; the FOR stack: steps, high bytes
STK_38 = $0138

;; the FOR stack: the FOR's line addresses, low bytes
STK_40 = $0140

;; the FOR stack: the FOR's line addresses, high bytes
STK_48 = $0148

;; the FOR stack: the token addresses after the FOR, low bytes
STK_50 = $0150

;; the FOR stack: the token addresses after the FOR, high bytes
STK_58 = $0158

;; the FOR stack: limits, low bytes
STK_60 = $0160

;; the FOR stack: limits, high bytes
STK_68 = $0168

;; The input buffer, $0200-$02FF, where <GETLINE> puts a typed line, as the Monitor does.
;;
;; BASIC also writes a line's tokens here, after the line's text, and runs an immediate statement from here.
;; See: <WozMonitor:IN>, <GETLINE>, <TXTNDX>, <TOKNDX>
IN = $0200

;; The PIA's port A: the last key typed, with bit 7 set. Reading it clears bit 7 of <KBDCR>.
;; See: <WozMonitor:KBD>, <RDKEY>
KBD = $D010

;; The PIA's port A control register: bit 7 is set when a key has been typed and not yet read from <KBD>.
;;
;; The run loop looks at it before each line, and a key typed stops the program (<GOLINE>).
;; See: <WozMonitor:KBDCR>, <RDKEY>, <GOLINE>
KBDCR = $D011

;; The PIA's port B, the display: bit 7 reads 1 while the terminal is still taking the last character.
;;
;; BASIC writes it at $D0F2, one of the places the PIA repeats through $D000-$DFFF, where the Monitor uses $D012.
;; See: <WozMonitor:DSP>, <COUT>
DSP = $D0F2

;; Starts BASIC from scratch: the cold start, which E000R in the Monitor runs once BASIC is loaded.
;;
;; The warm start, which keeps the program, is E2B3R (<WARM>).
;; See: <COLD>, <WARM>
BASIC = $E000

;; Waits for a key and returns it.
;;
;; A key sets bit 7 of <KBDCR> (the PIA's CA1 flag); reading <KBD> takes the key and clears the flag.
;; Out: A = the key, with bit 7 set
;; Keeps: X, Y
;; See: <KBD>, <KBDCR>
RDKEY = $E003

;; Prints a blank if the keyword character in X is a letter, to separate a keyword from what follows.
;;
;; In the syntax table a character is stored as its code less $A0 in the low 6 bits, so bit 5 of the byte is set
;; for the letters ($C0-$DF) and clear for punctuation and digits ($A0-$BF).
;; In: X = the syntax table byte of the character just printed
;; Out: P2 = $A0 if a blank was printed
;; Uses: A
;; Keeps: X, Y
;; Entry: LISTBLANK = prints the blank whatever X holds
BLANKIFLET = $E00C

LISTBLANK = $E011

;; Fetches the next byte to list, first starting a new, indented line if the cursor is past column 32.
;;
;; The new line is a return and six blanks, so a long line continues under the start of its text.
;; Out: A = the byte at <P1>, Y = 0
;; Uses: P1 (advanced)
;; Keeps: X
;; Entry: LISTBYTECOL = takes the last column allowed in A instead of 32
LISTBYTE = $E018

LISTBYTECOL = $E01A

;; Fetches the next byte to list from <P1> and steps <P1> past it.
;; Out: A = the byte, Y = 0
;; Keeps: X
NextByte = $E02A

NextByte_1 = $E034

;; The comma of LIST with two numbers (token $05): lists from where <LISTNUM> stopped up to the second line number.
;;
;; <FINDFROMP3> finds the first line numbered at or above the number, starting where <LISTNUM>'s search ended, and leaves
;; the address after it in <P3> when the number exists, so that line is listed too.
;; In: X = the noun stack, its top entry the last line number to list
;; See: <LISTNUM>, <LIST>
COMMA_LIST = $E035

;; Lists the lines from <P1> up to, but not including, <P3>.
;; Uses: A, Y, P1, P2, LEADZR, ACC
LISTRANGE = $E03B

;; LIST alone (token $06): lists the whole program, from <PP> up to <HIMEM>.
;; See: <LISTNUM>, <UNPACK>
LIST = $E04B

;; LIST with a number (token $04): lists that line, if it exists, and leaves <P1> ready for <COMMA_LIST>.
;;
;; When the line is missing, <P1> is left at the next line above the number, so LIST 5,30 lists from there.
;; In: X = the noun stack, its top entry the line number
;; See: <COMMA_LIST>, <FINDLINE>
LISTNUM = $E05D

;; Lists one line: prints its number, then its tokens as text, and a return.
;;
;; <P2> remembers what was printed last: 0 at the start of the line, a token, or a value with bit 7 set after a
;; constant, a name or a blank. Only a name at the start of the line, where <P2> is 0, gets a blank before it, to
;; separate it from the line number; a keyword that starts with a letter gets one unless a blank or a name came last
;; (<KEYBLANK>).
;; In: P1 = the line's length byte
;; Out: P1 = the next line
;; Uses: A, Y, P2, LEADZR, ACC
;; Keeps: X
UNPACK = $E06D

;; Prints a constant: its value follows the digit that marks it.
;;
;; A holds the marker shifted left, which is not 0, so <P2> no longer asks for a blank before a name.
UNPACK_1 = $E077

;; The loop over the line's bytes: fetches the next one and decides what it starts.
UNPACK_2 = $E083

;; Prints a name or text: the character in A, then every following byte with bit 7 set.
;;
;; Text breaks onto a new line at column 37, later than tokens do.
;; Entry: LISTTEXTNXT = starts by fetching the next byte, after REM or an opening quote
LISTTEXT = $E096

LISTTEXTNXT = $E099

;; Lists a token: ends the line at $01; otherwise finds the token's text in the syntax table and prints it.
;;
;; Tokens below $51 are counted in the page at <SYNTABL2> ($ED00), the rest in the page at <SYNTABL> ($EC00), whose
;; count starts at $50. Each keyword is stored with its last character lowest, and the count goes down from the top
;; of the page: a keyword's first character is a character byte whose neighbor above is either not a character or
;; the last character of another keyword (bit 6 set). The X-th such character from the top starts token X's text.
LISTTOKEN = $E0A3

;; Counts keywords down the page until A reaches 0.
LISTTOKEN_1 = $E0BB

;; Found the start of the token's keyword: Y indexes its first character, X holds it.
LISTTOKEN_2 = $E0CC

;; After the keyword: a blank if it ends with a letter, then the text that follows REM or an opening quote.
LISTTOKEN_3 = $E0ED

;; The opening parenthesis of a substring in an expression (token $2A): A$(n) starts the string at character n.
;;
;; The range's end stays where it was, and the start must stay before it: A$(0), or a start past the end, is a
;; STRING error.
;; In: X = the noun stack: the index, above the string's range and address
;; See: <COMMA_SUBSTR>, <GETSTRNDX>
PAREN_SUBSTR = $E0FB

;; Checks a substring range: carry clear passes, carry set is a STRING error.
;; Entry: PrintErr05 = the STRING error, STRERRMESS = an error with the message offset in Y
CHKSTRRNG = $E102

PrintErr05 = $E104

STRERRMESS = $E106

;; The comma of a substring (token $23): A$(m,n) ends the string after character n.
;;
;; The end must not come before the start, nor past the string's present end.
;; In: X = the noun stack: the second index, above the string's range
;; See: <PAREN_SUBSTR>, <CHKSTREND>
COMMA_SUBSTR = $E109

;; Ends a substring token the way a left parenthesis ends, so the operators before it wait (<LEFT_PAREN>).
SUBSTRDONE = $E115

;; Takes a 1-based character position from the noun stack and returns it counted from 0.
;; Out: A = the position less 1
;; Errors: STRING for 0
;; Uses: ACC, X (popped)
GETSTRNDX = $E118

;; The opening parenthesis of a string being assigned to (token $42): A$(n)="..." stores from character n on.
;;
;; The position can be anywhere in the string or just after its end, so the string cannot get a gap.
;; In: X = the noun stack: the position, above the variable's range and address
;; See: <LET_STR>
PAREN_STRDEST = $E121

;; The MEM FULL error.
PrintErr03 = $E12C

;; DIM of a string (token $4E, and $43 after a comma): reserves room for a string of n characters.
;;
;; A new variable gets 2 bytes for its value (<NEWVAR>), so DIM can only size the variable created last, the one
;; whose next-variable address is still <PV>; DIM of any other is a DIM error. It moves <PV>, and that address, past
;; n + 1 bytes: the characters and the byte that ends them.
;; In: X = the noun stack: the length, above the variable's address
;; See: <DIMNUM>, <SETVARSIZE>
DIMSTR = $E130

;; Makes the newest variable's value ACC + 1 bytes long (carry set) or ACC bytes (carry clear).
;;
;; The address after the value goes in both the variable's next-variable field and <PV>, if it stays below <PP>.
;; In: X = the noun stack: the variable's address, ACC = the size, carry = 1 to add a byte
;; Errors: MEM FULL, DIM for a variable that is not the newest
;; Uses: A, Y, AUX
;; Entry: DimErr = the DIM error
SETVARSIZE = $E134

DimErr = $E16D

SETVARSIZE_1 = $E16F

;; INPUT of a string: prints ?, reads a line, then assigns it to the variable as <LET_STR> does.
;;
;; It pushes the typed line as a string: address $0200 (<IN>) and the range 0 to the line's length.
;; In: X = the noun stack: the variable's range and address
;; See: <INPUT_STRVAR>, <GETLINE>, <LET_STR>
INPUTSTR = $E171

;; String assignment (token $70): copies the source string's range into the variable, from the variable's start
;; position, and ends it there.
;;
;; A character past the room DIM gave is a STR OVFL error.
;; In: X = the noun stack: the source's range and address above the variable's range and address
;; Errors: STR OVFL
;; See: <GETSTRROOM>, <PAREN_STRDEST>
LET_STR = $E18C

;; The copy loop, until the source's range is empty.
LET_STR_1 = $E199

LET_STR_2 = $E1AE

;; Ends the string with X, which is below $80, then pops the variable.
LET_STR_3 = $E1B4

;; Points AUX at the destination string and works out how many characters it can hold.
;;
;; The two bytes before a value are the next variable's address, so the low byte of that address, less the value's
;; address, less 1 for the ending byte, is the room DIM gave.
;; In: X = the noun stack, with the variable's address at X+1
;; Out: AUX = the variable's address, P2 = the number of characters it can hold
;; Uses: A, Y
;; Keeps: X
GETSTRROOM = $E1BC

;; String comparison with = (token $39): replaces two strings with 1 if they are the same, 0 if not.
;;
;; The strings are compared a character at a time over their ranges; they are equal only if both ranges run out
;; together.
;; In: X = the noun stack: two strings, each a range above an address
;; Out: X = the noun stack, its top entry the result
;; See: <NE_STR>
EQ_STR = $E1D7

;; Compares the next pair of characters.
EQ_STR_1 = $E1F3

;; The strings differ: the result becomes 0.
EQ_STR_2 = $E203

EQ_STR_3 = $E205

EQ_STR_4 = $E206

;; String comparison with # (token $3A, not equal): the opposite of <EQ_STR>.
NE_STR = $E21C

;; Multiplication (token $14): replaces the top two numbers with their product.
;;
;; <MDARGS> makes both numbers positive and keeps the product's sign. The product is built a bit of the multiplier at
;; a time, from the top: the partial product doubles each step and gains the multiplicand when the bit is 1.
;; In: X = the noun stack: two numbers
;; Out: X = the noun stack, its top entry the product
;; Errors: >32767 if the product does not fit in 15 bits
;; Uses: A, Y, ACC, AUX, P2, P3
;; See: <MDARGS>, <MultEnd>
MULT = $E222

MULT_1 = $E225

MULT_2 = $E238

;; Pushes <P3> as the result, negated when the sign kept in <P2>+1 says so.
;;
;; MOD and division end here too.
;; In: P3 = the magnitude, P2+1 = bit 7 set for a negative result
MultEnd = $E244

;; Takes two numbers off the noun stack as positive values for multiplication or division.
;;
;; <P2>+1 starts as $55 (%01010101) and is shifted left for each negative operand, so its top bit, set after one
;; shift and clear after none or two, ends up as the sign of the result.
;; Out: AUX = the top number's magnitude, ACC = the one below's magnitude, P3 = 0, Y = 16 (the bits to work)
;; Uses: A, X (both popped), P2+1
MDARGS = $E254

;; Moves ACC to AUX and takes the next number off the noun stack into ACC, made positive.
POPABS = $E25B

POPABS_1 = $E277

POPABS_2 = $E279

;; MOD (token $1F): replaces two numbers with the remainder of dividing the lower by the top.
;;
;; <DIVMOD> divides, leaving the remainder in P3 and Y = 0, so the branch always goes to <MultEnd>.
;; In: X = the noun stack: two numbers
;; Out: X = the noun stack, its top entry the remainder
;; See: <DIVMOD>, <DIVIDE>
MOD = $E27A

;; Reads a line from the keyboard into <IN>, echoing each key, for a command or INPUT.
;;
;; The keys are the Monitor's: the back arrow (_) takes back the last character, though the screen keeps it, and
;; ESC cancels the line, printing a backslash and starting again on a new line, as do too many characters (128) and
;; a back arrow at the start of the line. Control-D ends AUTO. The return that ends the line is replaced by a back
;; arrow, which the tokenizer takes as the end of the line.
;; Out: Y = the length of the line
;; Uses: A
;; Keeps: X
;; Entry: GETLINE_NEXT = reads on from Y = the number of characters already in <IN>, as the command loop does with
;;     Y = 0
;; See: <IN>, <RDKEY>, <COUT>
GETLINE_KEY = $E280

GETLINE_BACKARROW = $E286

GETLINE_CANCEL = $E294

GETLINE = $E299

GETLINE_BACK = $E29B

GETLINE_NEXT = $E29E

;; The cold start: sets up memory for a 4K machine and erases any program, then falls into the warm start.
;; See: <SETMEM4K>, <BASIC>
COLD = $E2B0

;; The warm start: prints a return, then reads and handles lines typed at the > prompt, forever.
;;
;; In AUTO mode the prompt is followed by the next line number, which the line typed starts with as if it had been
;; typed: <PRDEC> also puts the digits in <IN>.
;; See: <CMDLINE>, <COLD>
;; Entry: CMDPROMPT = without the return; the end of each line, and errors, come back here
WARM = $E2B3

CMDPROMPT = $E2B6

;; Reads a line and tokenizes it, then runs it or stores it.
;;
;; The tokenizer starts at the top of the syntax table, $EDFF, with <TXTNDX> before the line's first character and
;; <TOKNDX> at the end of its text, where the tokens will go. When it returns, <PX> is set to the first token.
CMDLINE = $E2D1

;; Stores a numbered line in the program, replacing any line with the same number, or deletes the line if nothing
;; follows its number.
;; Errors: MEM FULL if the line would reach the variables
STORELINE = $E2F9

STORELINE_1 = $E2FB

;; Moves each line below the insertion point down by the new line's length, from <PP> up to <P1>.
STORELINE_2 = $E326

STORELINE_3 = $E33C

;; Sets <PP> to the new start of the program, then copies the new line into the gap at <P3>.
STORELINE_4 = $E346

STORELINE_5 = $E350

;; Goes back to the prompt for the next line; the branch reaches CMDPROMPT through <LEAVELINE>.
STORELINE_6 = $E365

;; The MEM FULL error.
MEMFULL = $E36B

;; The comma of DEL (token $0A): DEL m,n deletes the lines from where <DEL> left off through line n.
;;
;; <DEL> has removed line m, if it existed, and left the address of the line after it in <P1>.
;; In: X = the noun stack, its top entry the last line number
;; See: <DEL>, <FINDP3POP>
COMMA_DEL = $E36F

;; DEL (token $09): deletes the line with the number on the noun stack, if there is one.
;; In: X = the noun stack, its top entry the line number
;; See: <COMMA_DEL>
DEL = $E387

;; Deletes the line numbered ACC if it exists, leaving <P1> at the line after it: where a line numbered ACC goes.
;;
;; <FINDLINE> leaves <P3> after the line when it exists, and equal to <P2> when it does not, so then nothing moves.
;; In: ACC = the line number
;; Out: P1 = the line after it
;; Uses: A, X (one more, from FINDLINE), Y, P2, P3, PP
DELLINE = $E38A

;; Moves the bytes from <PP> up to <P2> to end at <P3>, from the top down, removing what lay between <P2> and <P3>.
;; In: P2 = the end of what is kept, P3 = where it ends up
;; Out: PP = the new start of the program, Y = 0
;; Uses: A, P2, P3
CLOSEGAP = $E395

CLOSEGAP_1 = $E397

CLOSEGAP_2 = $E3A7

CLOSEGAP_3 = $E3AF

;; Sets <PP> to <P3>, the new start of the program.
CLOSEGAP_4 = $E3B7

;; Prints the characters of a message until its last one.
;;
;; The messages (<ErrMsg00>) have bit 7 set on every character but the last.
ERRORMESS_1 = $E3C0

;; Prints the message at offset Y in the message table.
;; In: Y = the message's offset from <ErrMsg00>
;; Out: Y = the offset of its last character
;; Keeps: X
;; See: <ErrMsg00>, <PRINTERR>
ERRORMESS = $E3C4

;; Prints the character in A on the terminal, counting the columns in <CH>.
;;
;; A return sets <CH> back to the start of the line. The terminal takes a character only as its beam passes the
;; cursor, so COUT waits while <DSP> reads busy; output runs at about 60 characters a second. The terminal ignores
;; bit 7.
;; In: A = the character
;; Keeps: A, X, Y
;; Entry: CROUT = prints a return; keeps X, Y
;; See: <DSP>, <CH>
COUT = $E3C9

CROUT = $E3CD

COUT_1 = $E3D3

COUT_WAIT = $E3D5

;; The TOO LONG error.
ErrTooLong = $E3DE

;; Reports an error: prints *** and the message at offset Y, then ERR, and leaves the statement.
;;
;; Typed lines go back to the prompt. In a running program <RUNERROR> decides: the error stops the program with the
;; line's number, unless INPUT is reading numbers, which asks for the line again.
;; In: Y = the message's offset from <ErrMsg00>
;; See: <PRINTERR>, <RUNERROR>
ERRMESS = $E3E0

;; Leaves for the prompt, or for <RUNERROR> while a program runs (N set).
LEAVELINE = $E3E5

LEAVELINE_1 = $E3EA

;; Matches a character item: compares the table's character with the line's next one.
;;
;; A holds the item's low 6 bits shifted right, and the carry their lowest bit; ROL puts them back together.
;; In: X = the index in IN of the line's next character, after blanks, Y = the item
;; Errors: fails the item (<ITEMFAILED>) if the characters differ
MATCHCHAR = $E3ED

;; A keyword matched: works out its token and writes it.
;;
;; The token is the number of keywords from this one to the top of the page, plus the page's first byte: $50 for
;; the page at $EC00, 0 for the page at $ED00. A walks up the page with the next byte's bits: after LSR and EOR,
;; bit 6 is set when the byte below has bit 7 clear, so ORA gives $C0 or more for a keyword's last character: one
;; with bit 6 set, or with a byte below it that is not a character. The lister (<LISTTOKEN>) counts first characters,
;; down from the top.
;; In: X = the index of the keyword's last character in IN, Y = the item
GOTKEYWORD = $E400

GOTKEYWORD_1 = $E409

GOTKEYWORD_2 = $E413

;; Writes A as the next token in <IN>, after the line's text.
;; In: A = the token
;; Out: X = the token's index in <IN>
;; Errors: TOO LONG if the tokens would run past the end of the buffer
;; Keeps: A, Y
PUTTOKEN = $E41C

PUTTOKEN_1 = $E425

;; Matches a character item ($80-$FF) against the next character in the line, skipping blanks.
;;
;; Every character at or below $A0 (a blank or a control character) is skipped.
;; In: Y = the item
;; Entry: NEXTKEYCHAR = continues a keyword, with X already at the last character matched
CHARITEM = $E426

NEXTKEYCHAR = $E428

CHARITEM_1 = $E42A

;; Tests for a digit: for $x1 the carry is set and A holds the character, so adding $4F leaves 0-9 for $B0-$B9.
;;
;; After a failed letter test, A holds the character plus $3F, and the sum is never below 10.
CHARITEM_2 = $E442

;; The item at Y failed: lets the rule match without the rest if the item before it was optional, or tries the
;; rule's next alternative, or fails the rule and passes the failure to its caller.
;; In: Y = the item that failed
ITEMFAILED = $E448

;; An item $03-$7F: $03 ends the line, $7E and $7F repeat an item, and the rest call a rule.
;;
;; The flags are those of comparing the item with 3.
RULEITEM = $E470

;; Calls rule n: pushes a frame with the place to come back to and where the line and the tokens stand, then starts
;; the rule.
;; In: A = the item, X = the new frame
CALLRULE = $E47D

;; Starts matching at a byte of the syntax table: A, doubled, is the place, and its top bit the page.
;;
;; The page's high byte is $EC or $ED: half of $EC, shifted back left with the bit from A, so a rule can start at an
;; odd address only, the one after 2 x A. The command loop starts with A = $FF (the line's top rule, at $EDFF) and
;; INPUT of numbers with A = $30 (at $EC61).
;; In: A = the rule's place halved, with the page in bit 7, X = the syntax stack index ($20 for a new line)
;; See: <SYNTABLNDX>, <WARM>, <COMMA_INPUT>
STARTRULE = $E491

;; Moves Y up to repeat an item: $7F goes up one, to the item before, $7E up two.
REPEATITEM = $E498

REPEATITEM_1 = $E49B

;; Matches the item at Y.
;; In: X = the frame of the rule being matched, Y = the item
MATCHITEM = $E49C

TOKERROR = $E4A6

;; An item from $01 to $7F: $01 and $02 copy text; the rest go to <RULEITEM>.
MATCHITEM_1 = $E4A9

;; Copies the character at X into the tokens, unless it ends the text: a quote ends a string, the underline ends
;; the line.
;;
;; Letters and digits matched by a class item come here too, with the carry clear.
COPYCHAR = $E4B1

COPYCHAR_1 = $E4BA

;; Writes A as a token, then goes on after the item at Y.
PUTTOKNEXT = $E4C0

;; Goes on after the item at Y without writing anything: to the next item, or back to the caller if this was the
;; alternative's last item (bit 6 set).
;; Entry: NEXTITEMX = with X already the frame
NEXTITEM = $E4C4

NEXTITEMX = $E4C7

;; The rule has matched: returns to the item that called it, then goes on after that item.
;;
;; When the item called rule 0, a numeric constant, the digits it copied into the tokens are turned into a value:
;; the first digit stays, as the constant's marker, and the value's low and high bytes replace the rest.
;; Errors: >32767 if the value does not fit in 15 bits
RULEMATCHED = $E4CD

;; The >32767 error.
RULEMATCHED_1 = $E517

;; Prints a 16-bit number in decimal, as five places with the leading zeros printed as <LEADZR>.
;;
;; Each place is found by subtracting its power of ten (<NUMLOW>, <NUMHI>) as many times as it goes. While AUTO
;; mode is on, each character printed is also stored in <IN> at Y, so the line number the AUTO prompt shows becomes
;; the start of the line typed.
;; In: A = the high byte, X = the low byte, LEADZR = 0 to drop leading zeros, $A0 to print them as blanks
;; Out: X = $FF
;; Uses: A, PCON, CHAR, LEADBL, Y (in AUTO mode)
;; See: <LEADZR>, <WARM>
PRDEC = $E51B

PRDEC_1 = $E523

;; One place is done: prints its digit, or a leading zero as <LEADZR> says.
PRDEC_2 = $E540

PRDEC_3 = $E54C

;; Prints the character in A, and copies it into <IN> in AUTO mode.
PRDEC5 = $E554

;; The next place.
PRDEC6 = $E55F

;; The low bytes of the powers of ten <PRDEC> subtracts: 1, 10, 100, 1000 and 10000.
;; See: <NUMHI>
NUMLOW = $E563

;; The high bytes of the powers of ten, as <NUMLOW>.
NUMHI = $E568

;; Finds the first line whose number is at least ACC, searching from the start of the program.
;;
;; The two comparisons of a line's number use the carry from the one before, so each is off by one in the way
;; that matters: the first returns with carry set for a number above ACC, the second with carry clear for ACC
;; itself.
;; In: ACC = the line number
;; Out: P2 = the line found, or <HIMEM> if there is none, carry = clear if its number is ACC, set if not, P3 = the
;;   line after P2 when the number is ACC, otherwise P2
;; Uses: A, X (one more: FINDP3POP's INX), Y
;; Entry: FINDP3POP = searches from P3 and takes an entry off the noun stack (INX), FINDFROMP3 = searches from P3
FINDLINE = $E56D

FINDP3POP = $E575

FINDFROMP3 = $E576

FINDLINE_1 = $E5A0

FINDLINE_2 = $E5AC

;; SCR (token $0B): leaves AUTO mode and discards the program, then falls into CLR.
;; See: <CLR>
NEW = $E5AD

;; CLR (token $0C): discards the variables, and the FOR and GOSUB stacks.
;;
;; It also clears <SYNPAG>, whose low byte must be 0, and $1D.
;; Uses: A
;; Keeps: X, Y
;; See: <NEW>, <RUN>
CLR = $E5B7

;; Adds a variable at <PV>, the end of the variables, then searches again, which finds it.
;;
;; A variable is six bytes: its two name bytes (<ACC>), the address of the next variable, and its value, 0 to
;; start. A string's characters follow its entry when it is assigned (<LET_STR>).
;; In: SRCH = PV, carry set
;; Errors: MEM FULL if the entry would reach the program
NEWVAR = $E5CC

NEWVAR_1 = $E5E5

;; Looks up the variable whose name starts at <PX>, and pushes its address.
;;
;; A name is a letter and an optional second character: a digit, or $40, the $ of a string. The two name bytes
;; are the letter shifted left and the second character, or 0; the search compares them with each variable's,
;; from <LOMEM> up to <PV>, and a name that is not found is added (<NEWVAR>). A numeric variable pushes the address
;; of its 2-byte value. A string pushes its address and above it a range from 0 to its length, found by counting
;; the characters that have bit 7 set. <PX> ends on the token after the name.
;; In: A = the name's letter shifted left, Y = 0, PX = the letter
;; See: <NEWVAR>, <PV>
LOOKUPVAR = $E60C

LOOKUPVAR_2ND = $E623

LOOKUPVAR_SEARCH = $E628

;; Tries the variable at A (low) and <SRCH>+1 (high), unless that is the end of the variables.
LOOKUPVAR_TRY = $E62E

;; Not this one: moves to the next variable through the address after the name.
LOOKUPVAR_SKIP = $E645

LOOKUPVAR_NEXT = $E64F

;; Found: pushes the address of the value, and for a string the range of its characters.
LOOKUPVAR_FOUND = $E653

;; Counts the string's characters into the range's end.
LOOKUPVAR_COUNT = $E670

;; Runs the tokens of a line, starting at <PX>, by operator priority, until the end-of-line token finishes it.
;;
;; The 6502's stack holds the tokens waiting to run, starting with token 0, and X the noun stack. When the line's
;; end arrives, every waiting token runs, and token 0's routine, <BEGIN_LINE>, returns from here.
;; In: PX = the first token, Y = 0
;; Uses: all
;; See: <DOTOKEN>, <TABLE1>, <VERBADRL>, <BEGIN_LINE>
EXECLINE = $E679

EXECLINE_1 = $E681

EXECLINE_2 = $E682

;; Takes the item at <PX>: a constant, a name or a token.
EXECLINE_3 = $E684

EXECLINE_4 = $E686

;; After an operand: while a false IF is skipped, it is dropped again.
EXECLINE_5 = $E696

;; Steps to the next item; the branch is always taken (carry is set).
EXECLINE_6 = $E69B

;; A token: pushes a string constant, or runs or holds the token.
;;
;; After an opening quote ($28) the string's address is <PX>, the quote itself, and its range runs from 1 to the
;; index of the closing quote.
EXECLINE_7 = $E6A0

EXECLINE_8 = $E6BA

EXECLINE_9 = $E6BC

;; While a false IF is skipped, passes over every token but $01 and $03, the end of the line and a colon, which
;; end the skipping.
EXECLINE_10 = $E6C3

;; Lets the waiting tokens that come first run, then makes the token wait.
;;
;; Each <TABLE1> byte holds two priorities with their bits interleaved: the even bits ($55) are the priority on
;; arrival, the odd bits ($AA) the priority while waiting. Shifting the arriving priority left puts it in the odd
;; bits, so the two compare as plain bytes.
;; In: A = the token
DOTOKEN = $E6CD

;; Takes the next waiting token and runs it if its waiting priority is at least the arriving one; otherwise puts it
;; back, makes the arriving token wait and steps <PX> on.
DOTOKEN_1 = $E6D8

;; The arriving token is to wait: steps <PX> past it to the next item, then makes it wait.
;;
;; When the token is a colon ($03), every token of the statement before it has run, so the next statement starts at
;; the item after it; the debugger's BASIC thread takes each statement after the first in a line from here.
;; See: <RUNLOOP>, <COLON>
WAITTOKEN = $E6E5

;; Runs a waiting token through the verb tables, then looks at the next one.
DOTOKEN_2 = $E6EC

;; Jumps to the address in <ACC>: JSR here calls the token's routine.
JMPVERB = $E6FC

;; Steps <PX> to the next byte of the line and reads it.
;; In: Y = 0
;; Out: A = the byte, N and Z set by it
;; Keeps: X, Y, carry
GETVERB = $E6FF

;; Pushes a noun: A as its low byte and Y as its address high byte (0 for a number).
;;
;; The caller stores the high byte of a number in <NOUNSTKC>,X afterwards.
;; In: A = the low byte, Y = the high byte of an address, or 0, X = the noun stack
;; Out: X = the noun stack, one entry lower
;; Errors: PPED AT (the STOPPED AT message from its fourth character) when the stack is full
;; Keeps: A, Y
;; Entry: PUSHNOUNLO = leaves the address high byte as it was
PUSHNOUN = $E708

PUSHNOUNLO = $E70A

;; The error for a full noun stack: its message starts three characters into STOPPED AT.
PUSHNOUN_1 = $E710

GOERRMESS = $E712

;; Pops a noun and returns its 16-bit value in ACC.
;;
;; An entry whose address high byte is not 0 is a variable, and the value is read from its address; otherwise the
;; entry holds the value.
;; In: X = the noun stack
;; Out: ACC = the value, X = the noun stack, one entry higher, Y = 0
;; Uses: A
;; See: <PUSHNOUN>, <GETBYTE>
GET16BIT = $E715

GET16BIT_1 = $E731

;; Numeric = (token $16): replaces two numbers with 1 if they are equal, 0 if not.
;;
;; <NOTEQUAL_NUM> gives 1 if they differ, and <NOT> turns that around.
;; See: <NOTEQUAL_NUM>, <NOT>
EQUAL_NUM = $E733

;; NOT (token $37): replaces a number with 1 if it is 0, 0 otherwise.
;; In: X = the noun stack
;; Out: X = the noun stack, its top entry the result
;; Uses: A, Y, ACC
NOT = $E736

;; Numeric # and <> (tokens $17 and $1B): replaces two numbers with 1 if they differ, 0 if they are equal.
;;
;; The difference's sign (<SGN>) is -1, 0 or 1, and its absolute value (<ABS>, into which this falls) is the answer.
;; See: <SUBTRACT>, <SGN>, <ABS>
NOTEQUAL_NUM = $E74A

;; ABS (token $31): replaces a number with its absolute value.
;;
;; A number that is not negative stays as it is: the entry is pushed back (<REPUSHNOUN>) unchanged.
;; In: X = the noun stack
;; Out: X = the noun stack, its top entry the result
;; Errors: >32767 for -32768
;; Uses: A, Y, ACC
ABS = $E750

;; Pushes the entry <GET16BIT> just popped back on the noun stack, as it was.
REPUSHNOUN = $E757

REPUSHNOUN_1 = $E758

;; SGN (token $30): replaces a number with its sign: -1, 0 or 1.
;;
;; It pushes -1 and returns for a negative number, and negates it to 1 (falling into <NEGATE>) for a positive one.
;; In: X = the noun stack
;; Out: X = the noun stack, its top entry the result
;; Uses: A, Y, ACC
SGN = $E759

;; Pushes -1, then negates it unless the number was negative.
SGN_1 = $E764

;; Unary - (token $36): replaces a number with its negative.
;; In: X = the noun stack
;; Out: X = the noun stack, its top entry the result
;; Errors: >32767 for -32768, which has no positive counterpart
;; Uses: A, Y, ACC
;; Entry: NEGATEACC = negates the value already in ACC, pushing the result
NEGATE = $E76F

NEGATEACC = $E772

;; The >32767 error.
Err32767 = $E77E

;; Subtraction (token $13): negates the top number, then adds (<PLUS>).
;; In: X = the noun stack: two numbers
;; Out: X = the noun stack, its top entry the difference
;; Errors: >32767
SUBTRACT = $E782

;; Addition (token $12): replaces two numbers with their sum.
;; In: X = the noun stack: two numbers
;; Out: X = the noun stack, its top entry the sum
;; Errors: >32767 if the sum overflows
;; Uses: A, Y, ACC, AUX
;; Entry: ADDAUX = adds AUX to ACC and pushes the sum
PLUS = $E785

ADDAUX = $E793

;; Stores the result's high byte; the end of addition and negation.
SETNOUNHI = $E7A1

;; Unary + (token $35): nothing to do.
POSITIVE = $E7A3

;; TAB (token $50): prints blanks up to column n, counting the first column as 1.
;;
;; The terminal cannot move its cursor back, so TAB to a column already passed does nothing, and so do TAB 0 and a
;; column above 255.
;; In: X = the noun stack, its top entry the column
;; See: <TOCOLUMN>
TAB = $E7A4

TAB_1 = $E7B0

;; PRINT's comma: prints blanks up to the next tab stop, a multiple of 8 columns.
;; Uses: A, Y
;; Keeps: X
;; Entry: TOCOLUMN = prints blanks until <CH> passes Y
NEXTTAB = $E7B1

NEXTTAB_1 = $E7B7

TOCOLUMN = $E7BC

;; PRINT's comma before a number (token $49): moves to the next tab stop, then prints the number.
;; See: <NEXTTAB>, <PRINTNUM>
COMMA_PRNUM = $E7C1

;; PRINT of a number (token $62), and the semicolon before one (token $46): prints the number in decimal.
;;
;; A negative number gets a minus sign and is printed as its negative. The line now owes a return (<CRFLAG>).
;; In: X = the noun stack, its top entry the number
;; Out: X = the noun stack without the number; PRINTACC keeps X
;; Errors: >32767 for -32768, after the minus sign
;; Uses: A, Y, ACC
;; Entry: PRINTACC = prints the number in ACC
PRINTNUM = $E7C4

PRINTACC = $E7C7

;; Prints a number that is not negative, and sets <CRFLAG>.
PRINTNUM_1 = $E7D5

;; AUTO (token $0D): starts AUTO mode at the line number given, counting by 10.
;; In: X = the noun stack, its top entry the first line number
;; See: <COMMA_AUTO>, <WARM>, <AUTOFLAG>
AUTO = $E7E2

;; Sets the step between line numbers to A (low) and Y (high).
SETAUTOINC = $E7F3

;; The comma of AUTO (token $0E): AUTO n,m counts by m.
;; In: X = the noun stack, its top entry the step
COMMA_AUTO = $E7F8

;; Numeric assignment (token $71, and $56, the = of FOR): stores the number on top in the variable below it.
;; In: X = the noun stack: the value above the variable's address
;; Out: X = the noun stack, both popped
ASSIGN_NUM = $E801

;; LET (token $5E), and THEN before a statement (token $25): nothing to do.
LET = $E816

;; Token 0, at the bottom of the waiting tokens: ends the line.
;;
;; It runs when the end-of-line token arrives, after all the others. Dropping the return to the interpreter's loop
;; makes its RTS return from <EXECLINE>; first it falls into <COLON>, to print a return PRINT owes.
BEGIN_LINE = $E817

;; The colon between statements (token $03): prints the return that a PRINT without a final ; or , owes.
;; See: <CRFLAG>
COLON = $E819

;; PRINT alone (token $63): prints a return.
PRINT_CR = $E81D

;; PRINT's semicolon at the end of the statement (token $47): the line owes no return.
SEMI_END = $E820

COLON_1 = $E822

;; The left parenthesis tokens ($22, $34, $38, $3F and others): set <PRFLAG> to $FF, so nothing waiting before the
;; parenthesis runs.
;;
;; A left parenthesis runs when the right parenthesis arrives, after the operators inside it. Raising the arriving
;; priority to $FF then stops the waiting tokens outside the parentheses from running yet.
;; See: <RIGHT_PAREN>, <DOTOKEN>
LEFT_PAREN = $E823

;; The right parenthesis (token $72): nothing to do; its arrival made the parentheses' contents run.
RIGHT_PAREN = $E827

;; IF (token $60): when the condition is 0, sets <IFFLAG> so the rest of the statement is skipped.
;;
;; IF runs when THEN arrives. A false condition also changes the arriving token to $25, the THEN that comes before a
;; statement, so that IF X THEN 100 does not jump; the skipping then passes over the line number.
;; In: X = the noun stack, its top entry the condition
;; See: <IFFLAG>, <EXECLINE_10>, <GOTO>
IF = $E828

;; Pops the condition.
IF_1 = $E834

;; Runs the program from its first line, keeping the variables.
;;
;; RUN comes here after CLR.
;; See: <RUN>
RUNWARM = $E836

;; GOSUB (token $5C): saves where the program is on the GOSUB stack, then goes to the line (<GOTO>).
;;
;; The saved <PX> is the token after the line number, where <RETURN> picks up.
;; In: X = the noun stack, its top entry the line number
;; Errors: >8 GOSUBS if 8 are already active
;; See: <RETURN>
GOSUB = $E83C

;; GOTO (token $5F), and THEN before a line number (token $24): goes to the line.
;; In: X = the noun stack, its top entry the line number
;; Errors: BAD BRANCH if there is no such line
;; See: <FINDLINE>, <GOLINE>
GOTO = $E85B

;; Runs the program from the line found, at <P2>.
GOTO_1 = $E867

;; Runs the program from the line at A (low) and Y (high): the run loop.
;;
;; A line's tokens start 3 bytes in, after its length and number. Running a line ends when <EXECLINE> returns; then the
;; loop steps to the next line by its length, until it reaches <HIMEM>. Before each line it looks at the keyboard:
;; any key typed stops the program, STOPPED AT the line, and is left for the prompt to read.
;; In: A/Y = the line's address
;; Errors: END if the program runs past its last line
GOLINE = $E86B

;; Runs from the token at A (low) and Y (high) in the line at <PR>, with a fresh 6502 stack.
;; See: <RETURN>, <NEXT>
GETNEXT = $E87A

;; Runs the line from the token at <PX>, then the lines after it, until a statement stops the program.
;;
;; A typed line without a number runs from here too, with <RUNFLAG> clear. When <PX> is at a statement's first
;; token, that statement starts here; after RETURN or NEXT it is at the colon or the end of the line instead, and
;; the statement after it starts at <WAITTOKEN>.
;; See: <GETNEXT>, <EXECLINE>
RUNLOOP = $E883

;; Runs the line at A/Y unless it is <HIMEM>, the end of the program.
TRYLINE = $E896

TRYLINE_END = $E8A0

JmpERRMESS1 = $E8A2

;; RETURN (token $5B): goes back to the token after the last GOSUB.
;; Errors: BAD RETURN if no GOSUB is active
;; See: <GOSUB>
RETURN = $E8A5

;; Runs from the token at X (low) and A (high), in the line at <PR>.
GETNEXTXA = $E8BE

;; Stops the program: prints STOPPED AT and the number of the line at <PR>, then ends.
;;
;; A key typed while a program runs (<GOLINE>), and errors in a running program, come here.
;; See: <GOLINE>, <RUNERROR>
STOPPED_AT = $E8C3

;; END (token $51): stops the program and returns to the prompt.
END = $E8D3

;; Drops the innermost FOR loop, whose variable is not NEXT's.
NEXT_1 = $E8D6

;; NEXT (token $59, and $5A after a comma): adds the step to the loop's variable and loops back, unless it has passed
;; the limit.
;;
;; The FOR stack is searched from the innermost loop for the variable; loops inside it are dropped. The loop goes on
;; while the variable equals the limit or the sign of variable - limit is not the step's sign.
;; In: X = the noun stack, its top entry the variable
;; Errors: BAD NEXT if no FOR loop has the variable
;; See: <FOR>, <STK_20>
NEXT = $E8D8

;; An error, when Z is set: no loops left (BAD NEXT), or 8 FOR loops already (>8 FORS).
JmpERRMESS2 = $E8DC

;; Loops back: runs from the token after the FOR statement.
NEXT_2 = $E925

;; The loop is done: drops it.
NEXT_3 = $E937

;; FOR (token $55): starts a FOR loop for the variable, which = then assigns.
;;
;; The variable stays on the noun stack for the = (<ASSIGN_NUM>). TO and STEP fill in the rest of the entry. A FOR loop
;; already active for the same variable stays, and a NEXT for it finds the newer one first.
;; In: X = the noun stack, its top entry the variable
;; Errors: >8 FORS if 8 loops are active
;; See: <TO>, <STEP>, <NEXT>
FOR = $E93A

;; TO (token $57): sets the loop's limit and a step of 1, and the place to loop back to.
;;
;; The place is the line at <PR> and the token at <PX>, which is the token after the statement, or STEP: STEP runs
;; later, and sets it again.
;; In: X = the noun stack, its top entry the limit
;; See: <FOR>, <STEP>
;; Entry: SETFORPLACE = stores the step's high byte from A, then the place
TO = $E950

SETFORPLACE = $E966

;; STEP (token $58): sets the step of the FOR loop being set up, and the place to loop back to again, after STEP.
;; In: X = the noun stack, its top entry the step
;; See: <TO>, <FOR>
STEP = $E97E

;; The priority of each token: two 4-bit priorities with their bits interleaved.
;;
;; Bits 0, 2, 4 and 6 hold the priority on arrival, bits 1, 3, 5 and 7 the priority while waiting (<DOTOKEN>); the
;; two numbers after each token's text are these, decoded. A waiting token runs when a token arrives whose arriving
;; priority is no higher than its own waiting priority. So * (8) waits on + (7), operators run left to right among
;; equals, a left parenthesis (15 arriving, 0 waiting) holds everything until the right parenthesis comes, and a
;; statement's keyword (1 and 1) runs at the end of its statement. The end of the line and REM, at 0, make
;; everything run.
;; See: <DOTOKEN>, <VERBADRL>
TABLE1 = $E998

;; The low bytes of the routine for each token, which the interpreter jumps to through <ACC> (<DOTOKEN_2>).
;; See: <VERBADRH>, <TABLE1>
VERBADRL = $EA10

;; The high bytes of the routine for each token.
;; See: <VERBADRL>
VERBADRH = $EA88

;; The error messages: each is its characters with bit 7 set on all but the last.
;;
;; The routines that report an error load Y with the low byte of a message's address, its offset in this page. An
;; error prints *** (<ErrMsg13>), the message and ERR (<ErrMsg14>): *** >32767 ERR for the first.
;; See: <ERRMESS>, <ERRORMESS>, <PRINTERR>
ErrMsg00 = $EB00

;; TOO LONG: a line with too many tokens, or a syntax nested too deeply.
ErrMsg01 = $EB06

;; SYNTAX: a line that matches no rule of the syntax table.
ErrMsg02 = $EB0E

;; MEM FULL: the program and the variables would overlap.
ErrMsg03 = $EB14

;; TOO MANY PARENS, which no routine reports.
ErrMsg04 = $EB1C

;; STRING: a substring position out of range.
ErrMsg05 = $EB2B

;; NO END: the program ran past its last line.
ErrMsg06 = $EB31

;; BAD BRANCH: GOTO or GOSUB to a line that does not exist.
ErrMsg07 = $EB37

;; >8 GOSUBS: a GOSUB with the GOSUB stack full.
ErrMsg08 = $EB41

;; BAD RETURN: RETURN with no GOSUB active.
ErrMsg09 = $EB4A

;; >8 FORS: a FOR with the FOR stack full.
ErrMsg10 = $EB54

;; BAD NEXT: NEXT for a variable no FOR loop has.
ErrMsg11 = $EB5B

;; STOPPED AT, which <STOPPED_AT> prints before the line number.
ErrMsg12 = $EB63

;; The *** that starts every error.
ErrMsg13 = $EB6E

;; ERR and a return, which end every error; the return, bit 7 clear, ends the message.
ErrMsg14 = $EB72

;; >255: a value that must fit in a byte.
ErrMsg15 = $EB77

;; RANGE: a value outside what a statement allows, such as a screen position.
ErrMsg16 = $EB7B

;; DIM: DIM of a variable that is not the newest.
ErrMsg17 = $EB80

;; STR OVFL: a string longer than its DIM.
ErrMsg18 = $EB83

;; A backslash and a return, which <GETLINE> prints when a typed line is cancelled.
ErrMsg19 = $EB8B

;; RETYPE LINE and a return, then ?, for a line INPUT could not read.
;;
;; The return has bit 7 set, so the message runs on into <ErrMsg21>.
ErrMsg20 = $EB8D

;; ?: INPUT's prompt for numbers.
ErrMsg21 = $EB99

;; An error in a running program: stops it at the line, or, while INPUT tokenizes a typed line, asks for the line
;; again.
;;
;; <RUNFLAG> is $FF while a program runs and $FE while INPUT tokenizes, so bit 0 tells the two apart.
;; See: <ERRMESS>, <INPUTNUM>
RUNERROR = $EB9A

;; Puts back the noun stack and the 6502's stack INPUT had, prints RETYPE LINE and ?, and reads the line again.
RUNERROR_1 = $EBA1

;; INPUT of numbers without a prompt (token $54): prints ? and reads a line, then tokenizes it as a list of numbers.
;;
;; It comes back here, for a new line, when the variables outnumber the numbers typed.
;; In: X = the noun stack, its top entry the first variable
;; See: <COMMA_INPUT>, <GETLINE>
;; Entry: READNUMLINE = prints the message at offset Y instead of ?
INPUTNUM = $EBAA

READNUMLINE = $EBAC

;; Assigns the next number of the typed line to the variable (token $27, the comma between INPUT's variables, and
;; after <INPUTNUM>).
;;
;; <TXTNDX> keeps the place in the line's tokens. The INPUT rule writes $74 at the end of the line, $75 for a comma,
;; $76 and $77 for + and -, and each number as its marker digit and value; a - before the number negates it.
;; In: X = the noun stack, its top entry the variable
;; See: <ASSIGN_NUM>
COMMA_INPUT = $EBCB

;; Steps over the tokens before the next number, keeping the last one in ACC, exclusive-ORed with $B0.
COMMA_INPUT_1 = $EBCE

;; Stores the number in the variable.
COMMA_INPUT_2 = $EBFA

;; The syntax table's first page: its first byte, then the comparisons, the rule index, AND and OR, then the rules
;; for INPUT's numbers, assignment and the statements, and the reserved words.
;;
;; Its first byte, $50, is the number its tokens count from, so its keywords have the tokens $51 (END, at the top)
;; to $77. <SYNINPUT> is where the tokenizer starts on a line INPUT reads, and RULEnn where each rule starts.
;; See: <SYNTABL2>, <SYNTABLNDX>, <STARTRULE>
SYNTABL = $EC00

;; < (token $1C): replaces two numbers with 1 if the lower is less than the top one, 0 if not: NOT >=.
;;
;; <NOT> always ends with Z clear, so the branch is always taken.
;; See: <GREATEQ>, <NOT>
LESS = $EC01

;; > (token $19): 1 if the lower number is greater than the top one: NOT <=.
GREATER = $EC06

;; <= (token $1A): 1 if the lower number is at most the top one: the difference, negated, is not negative.
LESSEQ = $EC0B

;; >= (token $18): 1 if the lower number is at least the top one: the difference is not negative.
;;
;; The difference's sign (<SGN>) halved is 0 for 0 and 1, and $FF7F for -1; <NOT> turns that into 1, 1 and 0.
;; Errors: >32767 if the difference overflows
GREATEQ = $EC13

GREATEQ_1 = $EC16

;; Replaces the top number with NOT of it.
JmpNOT = $EC1B

;; Where each of the 32 syntax rules starts, as the tokenizer's <STARTRULE> takes it: the address less $EC01, halved.
;;
;; A rule therefore starts at an odd offset in its page; bit 7 selects the page at $ED00.
;; See: <SYNTABL>, <CALLRULE>
SYNTABLNDX = $EC20

;; AND (token $1D): 1 if both numbers are not 0, else 0.
;;
;; It works as NOT (NOT a OR NOT b) on the 0 and 1 that <NOTBOTH> leaves.
;; See: <NOTBOTH>, <VOR>
VAND = $EC40

;; OR (token $1E): 1 if either number is not 0, else 0: NOT (NOT a AND NOT b).
;; See: <NOTBOTH>, <VAND>
VOR = $EC47

VOR_1 = $EC4C

;; where rule `SSIGNED` starts
RULE13 = $EC57

;; where rule `SINNUMS` starts
RULE12 = $EC5B

;; where it starts on a line INPUT reads
SYNINPUT = $EC61

;; where rule `SRPAREN` starts
RULE11 = $EC65

;; where rule `SASSIGN` starts
RULE18 = $EC6B

;; where rule <SIMMED> starts
RULE1A = $ECC3

;; where rule <SSTMT> starts
RULE02 = $ECFF

;; The syntax table's second page: rules for expressions, strings, PRINT, DIM and the commands, and the operators.
;;
;; Its first byte, 0, is the number its tokens count from, so its keywords have the tokens $01 to $50. The top of the
;; page is where the tokenizer starts on a typed line (<SYNLINE>): the rule for a line, then the underline that ends
;; it (token $01), then <ENDLINE>; a line with nothing on it matches the underline at $EDFB instead (token $02).
;; See: <SYNTABL>, <SYNLINE>
SYNTABL2 = $ED00

;; where rule `SSTMT2` starts
RULE0B = $ED17

;; where rule <SNAME> starts
RULE19 = $ED1D

;; where rule `SPRLIST` starts
RULE0E = $ED27

;; where rule `SDIMLIST` starts
RULE0D = $ED2B

;; where rule `SSTRCHR` starts
RULE0C = $ED2D

;; where rule <SSTRDEST> starts
RULE0A = $ED31

;; where rule `SSTRVAR` starts
RULE09 = $ED35

;; where rule <SUNSIGNED> starts
RULE16 = $ED59

;; where rule `SOPERAND` starts
RULE15 = $ED61

;; where rule `SDIMNUM` starts
RULE10 = $ED65

;; where rule `SFUNC` starts
RULE14 = $ED79

;; where rule <SNUMVAR> starts
RULE17 = $ED7D

;; where rule `SDIGIT` starts
RULE0F = $ED7F

;; where rule `SNUMBER` starts
RULE00 = $ED83

;; where rule <SSTRING> starts
RULE08 = $ED8B

;; where rule `SINVARS` starts
RULE05 = $ED8F

;; where rule `STHEN` starts
RULE04 = $ED99

;; where rule `SEXPR` starts
RULE07 = $ED9D

;; where rule `SSUBSTR` starts
RULE06 = $ED9F

;; where rule `SDIMSTR` starts
RULE03 = $EDA3

;; where rule `SOPER` starts
RULE1E = $EDBB

;; where rule `SLINE` starts
RULE1F = $EDF7

;; where the unused rules point
RULE01 = $EDFF

RULE1B = $EDFF

RULE1C = $EDFF

RULE1D = $EDFF

;; where the tokenizer starts on a typed line
SYNLINE = $EDFF

;; PRINT's comma before a string (token $48): moves to the next tab stop, then prints the string.
;; See: <NEXTTAB>, <PRINTSTR>
COMMA_PRSTR = $EE00

;; PRINT of a string (token $61), and the semicolon before one (token $45): prints the string's range.
;;
;; The line then owes a return (<CRFLAG>).
;; In: X = the noun stack, its top entries the string's range and address
;; Out: X = the noun stack, both popped
;; Uses: A, Y, AUX
PRINTSTR = $EE03

;; Sets <CRFLAG>: the line owes a return.
SETCRFLAG = $EE1D

;; LEN( (token $3B): replaces a string with its length, the size of its range.
;; In: X = the noun stack, its top entries the string's range and address
;; Out: X = the noun stack, its top entry the length
LEN = $EE22

;; Takes a number from the noun stack that must fit in a byte.
;; In: X = the noun stack
;; Out: A = the number, ACC = the number, X = one entry higher, Y = 0
;; Errors: >255 if the number is above 255 or negative
;; See: <GET16BIT>
GETBYTE = $EE34

;; PLOT's comma (token $68): checks a row and a column, the start of a graphics statement BASIC never finished.
;;
;; It draws nothing. The column it checks is <TXTNDX>, which holds whatever the tokenizer left there.
;; In: X = the noun stack, its top entry the row
;; Errors: RANGE if the row is 48 or more, or the column 40 or more
COMMA_PLOT = $EE3E

;; COLOR= (token $66): takes a color, and does nothing with it.
;; In: X = the noun stack, its top entry the color
;; Errors: >255
COLOR_EQ = $EE4E

;; The end of HIMEM=: sets <HIMEM> to the new value in <ACC>, and <PP> to where the program now starts, in <NEWPP>.
;; Keeps: X
;; See: <VHIMEM>, <MOVEPROG>
SETHIMEMPP = $EE53

SETHIMEMPP_1 = $EE56

;; The >255 error.
;; Entry: JmpERRMESS3 = an error with the message offset in Y
HI255ERR = $EE63

JmpERRMESS3 = $EE65

;; The RANGE error.
RANGERR = $EE68

;; Divides two numbers from the noun stack: the lower by the top one.
;;
;; <MDARGS> takes both as positive values and keeps the sign. Each of the 16 steps shifts the next bit of the dividend
;; into the remainder and subtracts the divisor where it fits, setting the quotient's bit.
;; In: X = the noun stack: the dividend, then the divisor on top
;; Out: ACC = the quotient's magnitude, P3 = the remainder's magnitude, P2+1 = the sign, Y = 0, X = both popped
;; Errors: >32767 for a division by 0
;; See: <DIVIDE>, <MOD>, <MultEnd>
DIVMOD = $EE6C

;; One step: the dividend and the remainder shift left together.
DIVMOD_1 = $EE7A

DIVMOD_2 = $EE96

;; CALL (token $4D): calls the machine-language routine at the address.
;;
;; The routine returns to the interpreter with RTS. Negative numbers reach the top half of memory: CALL -225 enters
;; the Monitor at $FF1F (<WozMonitor:GETLINE>).
;; In: X = the noun stack, its top entry the address
CALL = $EEA0

;; Moves the program up for HIMEM=, a byte at a time from its top, until <HIMEM> passes <PP>.
;;
;; <HIMEM> and <NEWPP> step down together from the old and the new HIMEM; when the loop ends, <NEWPP> is where the
;; program now starts. HIMEM= enters at MOVEPROG_COPY, which first copies the byte at the old HIMEM itself.
;; In: HIMEM = the old HIMEM, NEWPP = the new HIMEM
;; Out: NEWPP = the program's new start
;; Uses: A, Y
;; See: <VHIMEM>, <SETHIMEMPP>
MOVEPROG = $EEA6

MOVEPROG_1 = $EEAC

MOVEPROG_2 = $EEAE

MOVEPROG_3 = $EEB4

MOVEPROG_COPY = $EEB6

MOVEPROG_4 = $EEBA

MOVEPROG_5 = $EEBC

MOVEPROG_6 = $EEC2

;; A RANGE error if the carry is set; otherwise returns <TXTNDX> in A, with the number in A kept in Y.
;;
;; TAB, the array routines, HIMEM= and LOMEM= use it.
BcsRANGERR = $EECB

;; Prints an error: ***, the message at offset Y, then ERR and a return.
;; In: Y = the message's offset from <ErrMsg00>
;; See: <ERRMESS>, <ERRORMESS>
PRINTERR = $EED3

;; Takes an array index from the noun stack and turns it into a size in bytes: index x 2.
;;
;; The doubling runs once more if bit 15 becomes set, so the carry catches a size of $8000 or more. So DIM A(10)
;; makes room for 10 elements, and an element's index runs from 1 to the size DIM gave.
;; In: X = the noun stack, its top entry the index
;; Out: ACC = the size, carry clear
;; Errors: RANGE for a size of $8000 or more, or of 0 (an index of 0)
;; Entry: DBLACC = doubles ACC
;; See: <DIMNUM>, <PAREN_ARRAY>
NDXSIZE = $EEE4

DBLACC = $EEE7

NDXSIZE_1 = $EEF5

;; PEEK (token $2E): replaces an address with the byte there.
;; In: X = the noun stack, its top entry the address
;; Out: X = the noun stack, its top entry the byte
PEEK = $EEF6

;; POKE (token $64): stores the value at the address, both on the noun stack.
;;
;; The tokens of PLOT and HLIN (tokens $67 and $69) point here too, and VLIN's ($6C), which no line produces.
;; In: X = the noun stack: the address, then the value on top
;; Errors: >255 if the value does not fit in a byte
;; See: <COMMA_POKE>
POKE = $EF00

;; POKE's comma (token $65): nothing to do, as <POKE> takes both numbers.
COMMA_POKE = $EF0C

;; Division (token $15): replaces two numbers with the quotient, rounded toward 0.
;; In: X = the noun stack: the dividend, then the divisor on top
;; Out: X = the noun stack, its top entry the quotient
;; Errors: >32767 for a division by 0
;; See: <DIVMOD>, <MOD>
DIVIDE = $EF10

;; DIM of a numeric array (token $4F, and $44 after a comma): makes the newest variable's value 2 x (n + 1) bytes:
;; elements 0 to n.
;; In: X = the noun stack: the size n above the variable's address
;; See: <SETVARSIZE>, <DIMSTR>
DIMNUM = $EF1E

;; An array element (token $2D): replaces an array's address and an index with the element's address.
;;
;; The element must lie below the address of the next variable, the end of the array: indexes run from 0 to the
;; size DIM gave. An array that was never DIMed has room for element 0 only.
;; In: X = the noun stack: the index above the array's address
;; Errors: RANGE for an index past the end, or below 0
;; See: <NDXSIZE>
PAREN_ARRAY = $EF24

;; Adds the size to the array's address less 2 and checks it against the array's end.
PAREN_ARRAY_1 = $EF30

;; RND (token $2F): replaces n with a random number from 0 to n - 1 (from 0 to -(n - 1) for a negative n).
;;
;; The random state is <RNDL>/<RNDH>, which the keyboard routine has been counting up while it waited for keys. RND
;; returns the state, cleared of bit 15 and never 0, modulo n, then advances it 17 times as a shift register whose
;; new low bit is bits 14 and 13 exclusive-ORed.
;; In: X = the noun stack, its top entry n
;; Out: X = the noun stack, its top entry the random number
;; See: <MOD>
RND = $EF4E

RND_1 = $EF5E

RND_2 = $EF66

;; HIMEM= (token $10): sets HIMEM, moving the program up with it.
;;
;; A new HIMEM below the old one is ignored, as the move only goes up: lower it after SCR, which erases the
;; program. The variables are kept.
;; In: X = the noun stack, its top entry the new HIMEM
;; See: <MOVEPROG>, <SETHIMEMPP>
VHIMEM = $EF80

;; LOMEM= (token $11): sets LOMEM, which must be below the program, and erases the variables.
;; In: X = the noun stack, its top entry the new LOMEM
;; Errors: RANGE if it is not below <PP>
;; See: <CLR>
VLOMEM = $EF96

;; A RANGE error if the carry is set; otherwise nothing.
JmpBcsRANGEERR = $EFAC

;; INPUT of a string (token $52, and $26 after a comma): reads a line into the string variable.
;; In: X = the noun stack, its top entries the variable's range and address
;; See: <INPUTSTR>
INPUT_STRVAR = $EFB6

;; INPUT with a prompt (token $53): prints the prompt string; the variables follow.
;;
;; It marks the input line as used up, so the first numeric variable asks for a line (<COMMA_INPUT>).
;; In: X = the noun stack, its top entries the prompt's range and address
INPUT_PROMPT = $EFBC

;; Marks the input line as used up: <TXTNDX> before the buffer, and $80, the INPUT rule's end token, at its start.
INLINEDONE = $EFBF

;; Replaces the top two numbers with NOT of each, for AND and OR, leaving the lower one's in A.
;;
;; By De Morgan's laws, AND is NOT of (NOT a OR NOT b), and OR is NOT of (NOT a AND NOT b) (<VAND>, <VOR>).
;; Out: A = NOT of the lower number, 0 or 1, X = the noun stack at the lower one
;; Entry: NOTTOP = NOT of the top number only (IF), without moving X
NOTBOTH = $EFC9

NOTTOP = $EFCD

;; Sets up memory for a 4K machine: LOMEM at $0800 and HIMEM at $1000, then erases the program.
;; See: <COLD>
SETMEM4K = $EFD3

;; The end of a substring's checks: carry clear if A is at most the string's end.
;; See: <COMMA_SUBSTR>, <CHKSTRRNG>
CHKSTREND = $EFE4

CHKSTREND_1 = $EFE9

;; RUN alone (token $08): clears the variables and runs the program from its first line.
;; See: <CLR>, <RUNWARM>
RUN = $EFEC

;; RUN with a line number (token $07): clears the variables and runs the program from that line.
;; See: <CLR>, <GOTO>
RUNNUM = $EFF2

;; For the lister: before a keyword, skips the blank its text starts with, if any, then prints a blank if the keyword
;; starts with a letter.
;; In: X = the keyword's first table byte
;; See: <BLANKIFLET>, <LISTTOKEN>
KEYBLANK = $EFF8

KEYBLANK_1 = $EFFD

