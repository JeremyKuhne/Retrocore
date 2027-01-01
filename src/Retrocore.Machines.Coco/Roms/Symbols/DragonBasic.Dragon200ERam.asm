; rom: $C000-$FFFF sha256=6596444b7e50cdb50a67887d9fb35f64f8bcf56336098d592b827dce700f014a
; data: $C033-$C2F6
; data: $C604-$C604
; data: $C615-$C615
; data: $C61D-$C61D
; data: $C705-$C70B
; data: $C779-$C779
; data: $C819-$C828
; data: $C876-$C876
; data: $C87F-$C87F
; data: $C88A-$C88A
; data: $C8FC-$C8FE
; data: $C9A6-$C9A6
; data: $C9A9-$C9A9
; data: $CA03-$CA03
; data: $CA11-$CA11
; data: $CB1C-$CB20
; data: $CB8C-$CB8C
; data: $CF25-$CF25
; data: $D0F7-$D0F7
; data: $D1A4-$D1A4
; data: $D20E-$D23B
; data: $D328-$D32C
; data: $D339-$D339
; data: $D3DD-$D3DD
; data: $D564-$D572
; data: $D66E-$D696
; data: $D6E5-$D712
; data: $D7C7-$D7CA
; data: $D83F-$D876
; data: $D8A6-$D8E2
; data: $D9E5-$D9E5
; data: $DAD5-$DAD9
; data: $DC0E-$DC0E
; data: $DD83-$DD83
; data: $DE58-$DE58
; data: $DFCA-$DFCD
; data: $DFD9-$E00D
; data: $E62A-$E633
; data: $E66B-$E676
; data: $E776-$E776
; data: $E818-$E821
; data: $EAA1-$EAAA
; data: $EBD4-$EBEC
; data: $EFF6-$F050
; data: $F107-$F107
; data: $F214-$F237
; data: $F40C-$F40D
; data: $F420-$F433
; data: $F749-$F749
; data: $F7CA-$F7CA
; data: $F7CD-$F7CD
; data: $F7D0-$F7D0
; data: $F8FB-$F8FB
; data: $F956-$F957
; data: $F96D-$F96D
; data: $F9F6-$F9F6
; data: $FA13-$FA13
; data: $FA44-$FA44
; data: $FD49-$FD6C
; data: $FDC3-$FDC9
; data: $FE41-$FE45
; data: $FE4F-$FFFF
; runs: $F40E-$F419 at $009F
; equate: OKEY
;; The names of the Dragon's BASIC for the 64K mode, $C000-$FFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu M6809

;; UF: undefined function
ERR_UF = 34

;; ATN
TK_ATN = 139

;; SKIPF
TK_SKIPF = 165

;; DEL
TK_DEL = 166

;; RENUM
TK_RENUM = 186

;; +
TK_PLUS = 195

;; The line input buffer's length, 250.
;;
;; See: <LINBUF>, <LINEIN>
LBUFMX = 250

;; How the program stopped: negative for STOP or BREAK, positive for END.
;;
;; <NEWSTT> stores the next line's link's high byte here, zero after the last line, and <STOPIT> rotates the carry
;; into bit 7: set for STOP. <ENDPRG> then shows BREAK and the line when it is negative, and prompts with OK
;; otherwise.
;; See: <STOPIT>, <ENDPRG>, <NEWSTT>
ENDFLG = $00

;; A character that ends a scan, such as a string's closing quote; a scratch byte elsewhere.
;;
;; <STRLT3> stops at it or at <ENDCHR>; <INPRD> sets them for INPUT's items and READ's. <SKPLIN> keeps the
;; terminator outside quotes here, <LINGET> a digit, and <ANDOP> the right side's high byte, with <ENDCHR> its
;; low byte.
;; See: <ENDCHR>, <STRLT3>, <SKPLIN>
CHARAC = $01

;; A second character that ends a scan, as <CHARAC> does.
;;
;; <STRLT2> sets both to a quote; <INPRD> sets a comma here and a colon in <CHARAC>. <ANDOP> keeps the right
;; side's low byte here.
;; See: <CHARAC>, <STRLT3>
ENDCHR = $02

;; A scratch byte.
;;
;; <EDITLN> keeps the crunched line's length here, <ANDOP> zero for AND and nonzero for OR, <ARRAY> the number of
;; subscripts, and <FPDIV> the quotient's bytes still to find.
TMPLOC = $03

;; The IFs still open on the line, which an ELSE counts down.
;;
;; <IF> clears it before skipping a false condition's statements, and <SKPLIN> counts each IF it passes; an ELSE
;; belongs to this IF only when the count is back to zero.
;; See: <IF>, <SKPLIN>
IFCTR = $04

;; Nonzero while DIM makes an array.
;;
;; <DIM> passes 1 to <PTRGT2>, which stores it here; <ARRAY> then makes the array, and raises ?DD ERROR when it
;; exists. <ARRAY> keeps it, with <VALTYP> after it, across the subscripts' evaluation.
;; See: <DIM>, <ARRAY>, <VALTYP>
DIMFLG = $05

;; The type of the value just evaluated: 0 a number, in FPA0, or $FF a string, its descriptor at <FPA0>+2.
;;
;; <EVAL> clears it, <PTRGET> sets it for the variable named, and <PUTNEW> sets it for a string just made.
;; <CKTYPE> and <CKNUM> check it, and <EVLPRC> folds it into the comparison's flags so <RELOP> compares strings.
;; See: <CKTYPE>, <PTRGET>, <EVAL>, <PUTNEW>
VALTYP = $06

;; Set once string space has been collected, so that a second shortage is out of string space.
;;
;; <GETSPA> clears it, and calls <GARBAG> the first time there is not room.
;; See: <GETSPA>, <GARBAG>
GARBFL = $07

;; Nonzero to keep a variable search from finding an array, so that FOR's variable is simple.
;;
;; <FOR> sets it to $80, and <PTRGET> ORs it into the character after the name, so a ( never matches; it then
;; clears it. <RSTSTK> clears it too, and so does SOUND, for no reason the code shows.
;; See: <PTRGET>, <FOR>
ARYDIS = $08

;; Zero while READ takes values, nonzero for INPUT.
;;
;; <INPRD> sets it from A: READ enters with A nonzero. <BADINP> and <INPRD> test it to tell the two apart.
;; See: <INPRD>, <READ>, <BADINP>
INPFLG = $09

;; The relational operators a comparison asks for: bit 0 >, bit 1 =, bit 2 <.
;;
;; <EVLPRC> sets it from <TRELFL> as it applies the comparison, and <RELOP> ANDs the result's bit with it.
;; <SIN> uses it for scratch.
;; See: <TRELFL>, <RELOP>, <EVLPRC>
RELFLG = $0A

;; The next free entry in the string descriptor stack, <STRSTK>.
;;
;; <PUTNEW> pushes a descriptor there, <FRETMS> pops the last, and <RSTSTK> empties the stack. <GARBAG> collects
;; the strings of every entry below it.
;; See: <STRSTK>, <LASTPT>, <PUTNEW>, <FRETMS>
TEMPPT = $0B

;; The last entry pushed on the string descriptor stack.
;;
;; <PUTNEW> sets it, and <FRETMS> pops an entry only when it is this one.
;; See: <TEMPPT>, <PUTNEW>, <FRETMS>
LASTPT = $0D

;; A scratch pointer.
;;
;; <FNDFOR> keeps the stack entry it is looking at here, which <FOR> uses to drop an old loop; <ARRAY> keeps the
;; first element of an array it makes.
;; See: <FNDFOR>
TEMPTR = $0F

;; A second scratch pointer.
;;
;; <FNDFOR> keeps the variable of the FOR entry it is looking at here.
;; See: <FNDFOR>
TMPTR1 = $11

;; Floating point accumulator 2's mantissa, four bytes, where multiply and divide build their results.
;;
;; <FMULT> adds into it through <MULBYT>, and <FPDIV> stores the quotient's bytes; <MOVF2> then moves it into
;; FPA0. <RNDNEW> takes a byte of the product from it.
;; See: <FMULT>, <FPDIV>, <MOVF2>
FPA2 = $13

;; The stack's bottom when it was last checked for room.
;;
;; <CHKMEM> stores S here to compare with; <ARYMUL> uses it for a dimension's size.
;; See: <CHKMEM>
BOTSTK = $17

;; The start of the program, just after the zero byte before it.
;;
;; `COLDST` sets it, at $0601 on 1.0 and $0401 later. <FINDLN>, <LINKLN>, <ERASEP>, <RESTORE>, <GOTO> and the
;; cassette's <CSAVE> and <CLOAD> start from it.
;; See: <VARTAB>, <ERASEP>, <FINDLN>
TXTTAB = $19

;; The start of the simple variables, just past the program.
;;
;; <ERASEP>, <EDITLN> and a CLOAD set it as the program changes size; <CLRSTR> starts the arrays there, and
;; <PTRGET> searches the variables from it to <ARYTAB>.
;; See: <TXTTAB>, <ARYTAB>, <PTRGET>
VARTAB = $1B

;; The start of the arrays, just past the simple variables.
;;
;; <CLRSTR> sets it to <VARTAB>; <PTRGET> moves it up seven bytes for each variable it makes, and <ARRAY> searches
;; the arrays from it to <ARYEND>.
;; See: <VARTAB>, <ARYEND>, <ARRAY>
ARYTAB = $1D

;; The end of the arrays plus one: the start of free memory.
;;
;; <CLRSTR> sets it; <PTRGET> and <ARRAY> move it up as they make variables and arrays. <GETSTK> and <MEM> measure
;; the room from it to the stack.
;; See: <ARYTAB>, <GETSTK>, <MEM>
ARYEND = $1F

;; The start of string space, with the stack just below it.
;;
;; `COLDST` sets it 200 bytes below the top of RAM, and CLEAR (<CLEAR>) where the program asks. <RSTSTK> puts the
;; stack under it, and <GETSPA> raises ?OS ERROR rather than go below it.
;; See: <MEMSIZ>, <STRTAB>, <CLEAR>, <GETSPA>
FRETOP = $21

;; The start of the strings in use, which grow down from <MEMSIZ>.
;;
;; <GETSPA> moves it down to make room, <GARBAG> rebuilds it from the strings still in use, and <FRETMP> moves it up
;; when the last string made is freed. <CLRSTR> sets it to <MEMSIZ>.
;; See: <FRETOP>, <MEMSIZ>, <GETSPA>, <GARBAG>
STRTAB = $23

;; The last string made: where <MOVINS> copies a string's text.
;;
;; <GETSPA> sets it to the room it reserved, and <MOVINS> moves it past what it copies.
;; See: <GETSPA>, <MOVINS>
FRESPC = $25

;; The top of string space: the highest address BASIC uses.
;;
;; `COLDST` sets it to the top of RAM, and CLEAR (<CLEAR>) to one less than the address the program gives.
;; Strings grow down from it.
;; See: <FRETOP>, <STRTAB>, <TOPRAM>
MEMSIZ = $27

;; The line STOP or BREAK left, for CONT.
;;
;; <ENDPRG> sets it when a program stops, and <CONT> takes it back.
;; See: <OLDPTR>, <ENDPRG>, <CONT>
OLDTXT = $29

;; The binary value of a line number, or another 16-bit number being read.
;;
;; <LINGET> builds a line number here, which <FINDLN>, <GOTO>, <EDITLN> and <LIST> use. <INPRD> keeps the
;; statement's place here while it reads an item, and <ADRBYT> keeps POKE's address.
;; See: <LINGET>, <FINDLN>
BINVAL = $2B

;; Where in the program STOP or BREAK left, for CONT: zero when the program cannot be continued.
;;
;; <ENDPRG> sets it from <TINPTR>, <RSTSTK> clears it, and <CONT> raises ?CN ERROR when it is zero.
;; See: <OLDTXT>, <TINPTR>, <CONT>
OLDPTR = $2D

;; Where the statement being run starts.
;;
;; <NEWSTT> sets it before each statement, and <STOP> when BREAK stops one; <ENDPRG> keeps it for CONT, and
;; <BADINP> goes back to it to run INPUT again after ?REDO.
;; See: <NEWSTT>, <OLDPTR>, <BADINP>
TINPTR = $2F

;; The line number of the DATA statement READ is in.
;;
;; <INPRD> sets it as READ moves from line to line, and <BADINP> reports a syntax error in that line.
;; See: <DATPTR>, <INPRD>
DATTXT = $31

;; Where READ takes its next item: just before the program at first.
;;
;; <RESTORE> sets it, and <INPRD> moves it on after READ (<RESTORE_SET>).
;; See: <DATTXT>, <RESTORE>, <READ>
DATPTR = $33

;; Where INPUT or READ is reading its values.
;;
;; <INPRD> sets it to the line typed or to <DATPTR>, and moves it on after each item.
;; See: <INPRD>
DATTMP = $35

;; The name of the variable being looked up: its first character, then its second, with bit 7 set for a string.
;;
;; <PTRGT2> builds it, and <PTRGET> and <ARRAY> search for it and store it in what they make.
;; See: <PTRGET>, <ARRAY>
VARNAM = $37

;; The value of the variable or array element just found.
;;
;; <PTRGET> and <ARRAY> set it.
;; See: <PTRGET>, <ARRAY>
VARPTR = $39

;; A variable's value, kept while an expression is evaluated for it.
;;
;; <LET>, <INPRD> and <NEXT> set it for the variable to store into, and <MOVVAR> and <LETSTR> store there. <FNDFOR>
;; looks for the FOR of the variable here, or with zero sets it to the innermost's.
;; See: <LET>, <MOVVAR>, <FNDFOR>
VARDES = $3B

;; The routine of the operator waiting on the stack.
;;
;; <EVLPRC> keeps the operator's entry here while it decides whether to apply it.
;; See: <EVLPRC>
RELPTR = $3D

;; The relational operators of the comparison being read: bit 0 >, bit 1 =, bit 2 <.
;;
;; <EVLPRC> builds it from >, = and <, and raises ?SN ERROR when one comes twice; it becomes <RELFLG> when the
;; comparison is applied. <RELOP> clears bit 0 when it compares strings.
;; See: <RELFLG>, <EVLPRC>
TRELFL = $3F

;; Scratch: a number packed in five bytes, <V40>-<V44>.
;;
;; <MOVV40> packs FPA0 here: <FADDB> keeps the number it adds a digit to, <ODDPOL> the x its polynomial multiplies
;; by, and <RND> its n. The same bytes are <V41>-<V44> to other routines.
;; See: <MOVV40>, <V41>
V40 = $40

;; Scratch, two bytes: the end a block moves up to.
;;
;; <MOVEUP> moves <V47>..<V43> up to end at it, as <EDITLN>, <PTRGET> and <GARBAG> set them. <ARRAY> keeps the
;; array it makes here, and <CRUNCH> whether it is looking for commands (0) or functions ($FF).
;; See: <MOVEUP>, <V43>, <V47>
V41 = $41

;; Scratch.
;;
;; <CRUNCH> counts the token it is trying here, and keeps the character that ends a quoted string or REM.
;; See: <CRUNCH>
V42 = $42

;; Scratch, two bytes: the end of a block to move up.
;;
;; <MOVEUP> moves the block from <V47> to it. <CRUNCH> uses <V43> as the flag that it is inside a name.
;; See: <MOVEUP>, <V41>, <V47>
V43 = $43

;; Scratch.
;;
;; <CRUNCH> sets it inside DATA, which keeps the rest of the statement as it is.
;; See: <CRUNCH>
V44 = $44

;; Scratch, two bytes: where a moved block starts now; a packed number over $45-$49.
;;
;; <MOVEUP> leaves the block's new start here. <MOVV45> packs FPA0 here for <POLY>'s x. <FIN> counts the digits
;; after the point here, <FOUT> the power of ten and then the digits before the point, and <ARYMUL> its bits.
;; See: <MOVEUP>, <MOVV45>, <POLY>
V45 = $45

;; Scratch.
;;
;; <FIN> sets it once a number's point is read.
;; See: <FIN>
V46 = $46

;; Scratch, two bytes: the start of a block to move up.
;;
;; <MOVEUP> moves the block from it; <FINDLN> leaves the line it found here. <FIN> keeps the exponent here and
;; <FOUT> the exponent it shows. <GARBAG> keeps the highest string found.
;; See: <MOVEUP>, <FINDLN>, <V48>
V47 = $47

;; Scratch, two bytes.
;;
;; <FIN> sets it for a negative exponent.
;; See: <FIN>, <V47>
V48 = $48

;; Scratch: nothing in Color BASIC uses it.
V4A = $4A

;; Scratch, two bytes: the descriptor of the string <GARBAG> moves next.
;;
;; See: <GARBAG>
V4B = $4B

;; Scratch, two bytes: a string's descriptor, kept while room is made for a copy.
;;
;; <STRINI> keeps X here, and <LETSTR>, <CAT>, <STRARG> and <SUBSTR> keep the string they are working from.
;; See: <STRINI>, <LETSTR>
V4D = $4D

;; Floating point accumulator 0's exponent: zero for the number zero, and otherwise $80 plus the power of 2.
;;
;; FPA0 is the value most routines work on: an exponent here, a four-byte mantissa at <FPA0> with its top bit set,
;; and a sign at <FP0SGN>. <MOVFM> unpacks a number into it and <MOVMF> packs it; <NORMAL> normalizes it after
;; arithmetic.
;; See: <FPA0>, <FP0SGN>, <FP1EXP>, <MOVFM>, <MOVMF>
FP0EXP = $4F

;; Floating point accumulator 0's mantissa, four bytes, normalized with bit 7 set.
;;
;; <QINT> turns it into a 32-bit integer in place, and <INTCNV> takes its low two bytes as D. A string's value is
;; its descriptor's address, at <FPA0>+2.
;; See: <FP0EXP>, <FP0SGN>, <QINT>
FPA0 = $50

;; Floating point accumulator 0's sign: bit 7 set when negative.
;;
;; <MOVFM> takes it from the packed number's top mantissa bit, and <MOVMF> puts it back. <NEGATE> flips it.
;; See: <FP0EXP>, <FPA0>, <NEGATE>
FP0SGN = $54

;; The coefficients left in a polynomial; the number's sign while <FIN> reads it.
;;
;; <POLY> counts it down. <FIN> sets it for a leading minus sign.
;; See: <POLY>, <FIN>
COEFCT = $55

;; A temporary string descriptor, five bytes: the length, a spare byte, then the text's address.
;;
;; <STRSET> fills it, and <PUTNEW> pushes it onto <STRSTK>. <RELOP> keeps the right string's length and address
;; here while it compares.
;; See: <STRSET>, <PUTNEW>, <STRSTK>
STRDES = $56

;; What fills from the left when a mantissa shifts right: zero, or $FF for a negative integer.
;;
;; <QINT> sets it while it shifts a negative number, and <SHIFTR> fills from it.
;; See: <SHIFTR>, <QINT>
FPCARY = $5B

;; Floating point accumulator 1's exponent: the second operand of arithmetic.
;;
;; <CONUPK> unpacks a number into FPA1, <MOVAF> copies FPA0 into it, and <EVLPRC> pops the left operand into it
;; before an operator's routine runs.
;; See: <FPA1>, <FP1SGN>, <FP0EXP>, <CONUPK>
FP1EXP = $5C

;; Floating point accumulator 1's mantissa, four bytes.
;;
;; <FPDIV> subtracts and shifts it as it divides; <RELOP> holds the left string's descriptor at <FPA1>+2.
;; See: <FP1EXP>, <FP1SGN>
FPA1 = $5D

;; Floating point accumulator 1's sign: bit 7 set when negative.
;;
;; See: <FP1EXP>, <FPA1>
FP1SGN = $61

;; The sign of a result: FPA0's sign EOR FPA1's.
;;
;; <CONUPK> and <EVLPRC> set it; <FPADD> adds in two's complement when it is negative, and <MULDIV> gives it to
;; the product or quotient.
;; See: <CONUPK>, <FPADD>, <MULDIV>
RESSGN = $62

;; The fifth mantissa byte, the bits below FPA0's, kept for rounding.
;;
;; <FPADD>, <FMULT> and <FPDIV> leave their extra bits here, <NORMAL> shifts them in, and <ROUND> rounds on its top
;; bit.
;; See: <NORMAL>, <ROUND>
FPSBYT = $63

;; The next coefficient of a polynomial; a scratch pointer elsewhere.
;;
;; <POLY> steps it through the coefficients. <STRLT3> leaves where a scan stopped here, <ARRAY> an element's size
;; and the index so far, and <FOUT> where the digits start.
;; See: <POLY>, <STRLT3>
COEFPT = $64

;; The line LIST shows next.
;;
;; <LIST> sets it to the range's first line and moves it through the program.
;; See: <LIST>
LSTTXT = $66

;; The line being run, or $FFFF in direct mode.
;;
;; <MAINLP> sets $FFFF, <NEWSTT> each line's number as it reaches it, and <RETURN> and <CONT> the line they go back
;; to. <REPORT> shows it after an error, and INPUT (<INPUT>) is refused in direct mode.
;; See: <NEWSTT>, <MAINLP>, <REPORT>
CURLIN = $68

;; The output device's print zone width.
;;
;; <SETPRM> sets <DEVCFW> to <DEVWID> for the device in <DEVNUM>, and <PRINTL> moves to the next zone with it.
;; See: <SETPRM>, <DEVLCF>, <PRINTL>
DEVCFW = $6A

;; The column of the output device's last print zone: a comma past it starts a new line.
;;
;; See: <SETPRM>, <DEVCFW>, <PRINTL>
DEVLCF = $6B

;; The output device's column.
;;
;; <SETPRM> sets it from the cursor or the printer's carriage; <NEWLIN>, <PRINTL> and TAB( use it.
;; See: <SETPRM>, <NEWLIN>
DEVPOS = $6C

;; The output device's line width; zero for the cassette, which has none.
;;
;; See: <SETPRM>
DEVWID = $6D

;; Nonzero when the output device is the cassette.
;;
;; <SETPRM> sets it. <PRINTL> then ends each item with a carriage return and pads no zones, and <INPRD> reads a
;; whole line as a string.
;; See: <SETPRM>, <PRINTL>
PRTDEV = $6E

;; The device for input and output: 0 the screen, -1 the cassette, -2 the printer; Disk BASIC adds its files.
;;
;; <SETDEV> sets it from a device number, LLIST (<LLIST>) to the printer, and most statements back to the screen
;; when they end. <PUTCHR> and <CONIN> go where it says.
;; See: <SETDEV>, <PUTCHR>, <CONIN>, <SETPRM>
DEVNUM = $6F

;; Nonzero once a cassette file being read has ended.
;;
;; <CONIN> sets it when no characters are left, and <LINEIN> and <MAINLP> then end the line and the load.
;; See: <CONIN>, <LINEIN>, <LDEND>
CINBFL = $70

;; $55 when <RSTVEC> holds a warm start; anything else cold starts on RESET.
;;
;; `COLDST` sets $55, and `CARTGO` clears it, so a ROM pack's RESET cold starts. `WARMCK` checks it.
;; See: <RSTVEC>, `WARMCK`
RSTFLG = $71

;; The warm start's address, whose first instruction must be NOP.
;;
;; `COLDST` points it at <BAWMST>; Extended and Disk BASIC point it at their own.
;; See: <RSTFLG>, `WARMCK`, <BAWMST>
RSTVEC = $72

;; The top of RAM.
;;
;; `COLDST` sets it after testing RAM a byte at a time, and CLEAR (<CLEAR>) cannot raise <MEMSIZ> past it.
;; See: <MEMSIZ>, `COLDST`
TOPRAM = $74

;; The character set the Spanish Dragon 200-E shows text in: 0 its own, or $10 the VDG's.
;;
;; It is bit 4 of PIA 1's port B, the VDG's mode; CLS with a number past 8 changes it.
;; See: `SWAPSET`, <TEXTSCREEN>
CHRSET = $77

;; The cassette file's state: 0 closed, 1 open for input, 2 open for output.
;;
;; <OPENIN> and <WRHDR> open it, <CLSONE> closes it, and <CHKIN>, <CHKOUT> and <PUTCHR> check it.
;; See: <CLSONE>, <CHKIN>, <CHKOUT>
FILSTA = $78

;; The characters in the cassette buffer: left to read, or written so far.
;;
;; <RDDATA> sets it from a data block's length, <CONIN> counts it down and <PUTCHR> up; <WDATBK> writes the block
;; when it fills.
;; See: <CINPTR>, <CONIN>, <PUTCHR>
CINCTR = $79

;; Where the next character comes from, or goes to, in the cassette buffer <CASBUF>.
;;
;; See: <CINCTR>, <EMPTYB>
CINPTR = $7A

;; The cassette block's type: 0 the header, 1 data, $FF the end of the file.
;;
;; <GETBLK> reads it and <SNDBLK> writes it.
;; See: <BLKLEN>, <GETBLK>, <SNDBLK>
BLKTYP = $7C

;; The cassette block's length, 0-255.
;;
;; See: <BLKTYP>, <GETBLK>, <SNDBLK>
BLKLEN = $7D

;; The cassette block's buffer: where <GETBLK> reads and <SNDBLK> writes.
;;
;; <WRBLK> and <SEARCH> set it to <CASBUF>, and CLOAD and CSAVE to the program.
;; See: <GETBLK>, <SNDBLK>
CBUFAD = $7E

;; The cassette block's checksum: the sum of its type, length and data.
;;
;; See: <GETBLK>, <SNDBLK>
CCKSUM = $80

;; A cassette block's error: 0 none, 1 a bad checksum, 2 a byte that did not stay in RAM.
;;
;; <GETBLK> sets it, using it first to count the data bytes, and <RDBLK> returns it.
;; See: <GETBLK>, <RDBLK>
CSRERR = $81

;; The time of a cassette cycle, counted in samples.
;;
;; <CASIN> counts each sample here, and <RDBIT> and <PERCMP> compare it with the limits.
;; See: <CASIN>, <RDBIT>, <CMPMID>
CPERTM = $82

;; A counter for <RDBYTE> and <CASON>.
;;
;; <RDBYTE> counts the bits of a byte here, and <CASON> the pattern of a leader found so far.
;; See: <RDBYTE>, <CASON>
CPULWD = $83

;; The transition the cassette's cycles are timed from: 0 low to high; $A0, or a Dragon's $60, high to low.
;;
;; <CASON> sets it when it finds the leader, and <RDCYC> follows it.
;; See: <CASON>, <RDCYC>
CBTPHA = $84

;; The last <SINTAB> value written to the DAC, where the next cycle starts.
;;
;; See: <SNDBYT>, <SINTAB>
CLSTSN = $85

;; The graphics block SET, RESET and POINT work on: its bit in the character cell.
;;
;; <GRCELL> sets it.
;; See: <GRCELL>, <SET>, <RESET>, <POINT>
GRBLOK = $86

;; A key the BREAK check read, kept for INKEY$; zero when there is none.
;;
;; <ISCNTC> keeps any key but BREAK and SHIFT-@ here, and <INKEY> returns it first.
;; See: <ISCNTC>, <INKEY>
IKEYIM = $87

;; The cursor's screen address.
;;
;; <SCRCHR> writes there and moves it, <SETCUR> sets it for PRINT @, and <BLINK> blinks the character there.
;; See: <SCRCHR>, <SETCUR>, <BLINK>, <VIDRAM>
CURPOS = $88

;; Always zero: a word to load a zero from, and the value of a variable read before it is set.
;;
;; See: <PTRGET>
ZERO = $8A

;; SOUND's tone, 1-255: the delay of each quarter of its cycle counts up from it.
;;
;; See: <SOUND>, <SNDOUT>
SNDTON = $8C

;; SOUND's duration in the video's fields, 60 a second or on most Dragons 50, which their interrupt counts down.
;;
;; See: <SOUND>, `BIRQSV`
SNDDUR = $8D

;; The cursor's blink countdown.
;;
;; <BLINK> counts it down from 50 and inverts the cursor when it reaches zero.
;; See: <BLINK>
BLKCNT = $8F

;; The length of a cassette leader in $55 bytes: 128 on a Dragon 32, and 256 on the others.
;;
;; See: <WRLDR>
SYNCLN = $90

;; The cassette time between a 1 and a 0: a shorter cycle is a 1.
;;
;; See: <RDBIT>
CMPMID = $92

;; The longest half cycle that is 2400 Hz while <CASON> looks for a leader.
;;
;; See: <PERCMP>, <CMP0>
CMP1 = $93

;; The longest half cycle that is 1200 Hz while <CASON> looks for a leader: a longer one starts the count again.
;;
;; See: <PERCMP>, <CMP1>
CMP0 = $94

;; How long the cassette motor takes to come up to speed, in <WAITX>'s loops, two bytes.
;;
;; See: <MOTORGO>
MOTDLY = $95

;; How long a key must stay down to count, in <WAITX>'s loops, two bytes.
;;
;; See: <KEYIN>
KEYDLY = $97

;; The printer's print zone width.
;;
;; See: <SETPRM>, <LPTLCF>
LPTCFW = $99

;; The column of the printer's last print zone.
;;
;; See: <SETPRM>, <LPTCFW>
LPTLCF = $9A

;; The printer's line width: a line that reaches it ends.
;;
;; See: <PRINTR>, <SETPRM>
LPTWID = $9B

;; The printer's carriage position.
;;
;; See: <PRINTR>, <SETPRM>
LPTPOS = $9C

;; The address EXEC runs without an argument: CLOADM's start, or at first ?FC ERROR or, on a Dragon 64 or 200, the 64K
;; mode.
;;
;; See: <EXEC>, <CLOADM>
EXECJP = $9D

;; Gets the program's next character: a routine copied into RAM at power on, from <DPIMAG>.
;;
;; It advances <CHARAD>, then reads the character as <GETCCH> does.
;;
;; Out:  A = the character, carry = set for a digit, zero = set at a statement's end
;; See: <GETCCH>, <CHARAD>, <BROMHK>
GETNCH = $9F

;; Gets the current character again, skipping spaces, as <GETNCH> does without advancing.
;;
;; Out:  A = the character, carry = set for a digit, zero = set at a statement's end
;; See: <GETNCH>, <CHARAD>, <BROMHK>
GETCCH = $A5

;; Where in the program BASIC is reading: the operand of <GETCCH>'s LDA, so the routine reads through it.
;;
;; <GETNCH> advances it; <SETPTR> and <ColorBasic:BACKUP> move it, and <NEWSTT> and the GOTO family set it.
;; See: <GETNCH>, <SETPTR>
CHARAD = $A6

;; The highest byte of a product's low bytes, below FPA2, kept for RND.
;;
;; <FMULT> stores the product's low bytes in <VAB>-<VAE>, and <RNDNEW> adds them into the next random number.
;; See: <FMULT>, <RNDNEW>
VAB = $AB

;; Inherit: <VAB>
VAC = $AC

;; Inherit: <VAB>
VAD = $AD

;; Inherit: <VAB>
VAE = $AE

;; Nonzero while TRON shows each line's number.
;;
;; <TRON> sets it and <TROFF> clears it; `XVEC20` shows the number in brackets before each line it runs.
;; See: <TRON>, `XVEC20`
TRCFLG = $AF

;; The USR table's address: ten addresses, for USR0 to USR9.
;;
;; `XBINIT` points it at <USR0> and fills the table with ?FC ERROR; <DEFUSR> sets an address, and <USRCALL> calls
;; one, through <USRSLOT>.
;; See: <USRSLOT>, <DEFUSR>, <USRCALL>
USRADR = $B0

;; The foreground color, as a pixel's bits.
;;
;; <COLOR> and DRAW's C set it, and <PMOD> and <GRINIT> set 3. <SETWORK> draws in it for PSET and LINE ...,PSET.
;; See: <BAKCOL>, <COLOR>, <SETWORK>
FORCOL = $B2

;; The background color, as a pixel's bits.
;;
;; <COLOR> sets it and <PMOD> clears it; PCLS fills with it, and PRESET draws in it.
;; See: <FORCOL>, <COLOR>, <PCLS>
BAKCOL = $B3

;; The working color: the pixel's bits graphics are drawing in now.
;;
;; <SETWORK> sets it from <FORCOL> or <BAKCOL>, or <SETWORK_COLOR> from a color given; <PAINT> keeps the paint
;; color here, and <ALLCOL> after it.
;; See: <ALLCOL>, <SETWORK>
WCOLOR = $B4

;; The working color in every pixel of a byte, which <PIXSET> masks a pixel out of.
;;
;; See: <WCOLOR>, <PIXSET>, <SETWORK_COLOR>
ALLCOL = $B5

;; The graphics mode, 0 to 4: 0, 2 and 4 two-color, 1 and 3 four-color, with 128 or 256 pixels across and 96 or 192
;; down.
;;
;; <PMOD> and <GRINIT> set it. <PIXRTN> and <RIGHTRTN> choose their routines by it, <GRSCALE> scales points for
;; it, <CHKCOLOR> turns colors into its pixels' bits, and <GRAPHSCREEN> sets the VDG and SAM for it.
;; See: <PMOD>, <PMODETAB>, <HORBYT>
PMODE = $B6

;; The end of the graphics page, its high byte the page's.
;;
;; <PMOD> sets it from the page's start and the mode's page size; PCLS clears up to it, and <PCLEAR> keeps the
;; program above it.
;; See: <BEGGRP>, <PMOD>, <PCLEAR>
ENDGRP = $B7

;; The graphics page's bytes a row: 16 or 32.
;;
;; <PMOD> sets it from <PMODETAB>; <PIXADR2>, <PIXADR4> and <PIXDOWN> step rows by it.
;; See: <PMODE>, <PIXADR2>
HORBYT = $B9

;; The start of the graphics page, its high byte the page's.
;;
;; <PMOD> sets it to the page asked for; <PIXADR2> and <PIXADR4> count from it, and <GRAPHSCREEN> points the SAM at
;; it.
;; See: <ENDGRP>, <GRPRAM>, <PMOD>
BEGGRP = $BA

;; The start of the graphics pages' memory, as its high byte: $06, for $0600.
;;
;; <GRINIT> sets it; <PMOD>, <PCLEAR> and <PAGEADR> count pages from it, 1.5K each.
;; See: <BEGGRP>, <PAGEADR>
GRPRAM = $BC

;; A point's horizontal coordinate: where a line starts, or the pixel being drawn.
;;
;; <GETXY> reads it, <GRSCALE> scales it, and <PIXADR> finds its pixel; <INCX> and <DECX> step it.
;; See: <VERBEG>, <HOREND>, <PIXADR>
HORBEG = $BD

;; A point's vertical coordinate, as <HORBEG> is the horizontal.
;;
;; See: <HORBEG>, <VEREND>, <INCY>
VERBEG = $BF

;; The color set: 0 for the first, 8 for the second, the VDG's CSS bit in PIA 1's port B.
;;
;; <SCREEN> sets it, and <SETCSS> and <GRAPHSCREEN> give it to the VDG; <PPOINT> adds it to a color's number.
;; See: <SCREEN>, <SETCSS>
CSSVAL = $C1

;; Nonzero for PSET, zero for PRESET: which color <SETWORK> chooses.
;;
;; See: <PSET>, <SETWORK>
SETFLG = $C2

;; Where a line ends horizontally; GET and PUT's width, and CIRCLE's last point.
;;
;; <LINEXY> reads it, <DIFFX> measures from <HORBEG> to it, and <DRAWTO> and <CIRCLE> set it.
;; See: <HORBEG>, <VEREND>, <DIFFX>
HOREND = $C3

;; Where a line ends vertically, as <HOREND> is horizontally.
;;
;; See: <VERBEG>, <HOREND>, <DIFFY>
VEREND = $C5

;; The last point drawn's horizontal coordinate: where LINE -(x,y) and DRAW start.
;;
;; <XVEC18> sets it to the screen's middle, 128; <LINE> sets it to each line's end, and <DRAWTO> to each move's.
;; See: <VERDEF>, <LINE>, <DRAWTO>
HORDEF = $C7

;; The last point drawn's vertical coordinate, 96 to start with, as <HORDEF> is the horizontal.
;;
;; See: <HORDEF>
VERDEF = $C9

;; Scratch, two bytes.
;;
;; <CIRCLE> keeps the center's horizontal coordinate here, and <PNTBACK> and <PNTPUSH> keep D.
;; See: <CIRCLE>, <PNTPUSH>
VCB = $CB

;; Scratch, two bytes.
;;
;; <CIRCLE> keeps the center's vertical coordinate here, and <PNTWIDE> a row's length.
;; See: <CIRCLE>, <PNTWIDE>
VCD = $CD

;; Scratch, two bytes.
;;
;; <RENUM> keeps the step here, <GETPUT> its place in the array, and <CIRCLE> the radius.
;; See: <RENUM>, <ARYNEXT>, <CIRCMUL>
VCF = $CF

;; Scratch, two bytes.
;;
;; <RENUM> keeps the first line to renumber here, <GETPUT> the array's end, <PAINT> a row's length, and <CIRCLE>
;; the height's ratio.
;; See: <RENUM>, <ARYNEXT>, <CIRCLE>
VD1 = $D1

;; Scratch, two bytes.
;;
;; <DEL> and <RENUM> keep a line here, <XCLOAD_TYPE> the offset, <USING> the format's characters left, and
;; <GRLIMIT> the page's last point, for <PAINT> and <CIRCLE>.
;; See: <GRLIMIT>, <DEL>, <USING>
VD3 = $D3

;; Scratch: GET and PUT's flag for a pixel at a time.
;;
;; See: <GETPUT>
VD4 = $D4

;; Scratch, two bytes; DRAW's N flag, with its B flag in <VD6>.
;;
;; <RENUM> keeps the new start here, <USING> the format, <GETPUT> PUT's routine for a pixel that is on, <PLAYTONE>
;; how much the timer counts down each sixtieth, and <GRLIMIT> the page's last row.
;; See: <DRAW>, <PLAYTONE>, <USING>
VD5 = $D5

;; Scratch: DRAW's B flag, nonzero to move without drawing; the page's last row's low byte, for <PAINT>.
;;
;; See: <DRAW>, <VD5>
VD6 = $D6

;; Scratch.
;;
;; <EDIT> keeps the line's length here, <PUPOINT> the digits to the next comma, <PAINT> its direction, and
;; <PLAYNUM> a digit.
;; See: <EDIT>, <PUPOINT>, <PAINT>
VD7 = $D7

;; Scratch.
;;
;; <EDIT> keeps whether to show the line here, <USING> the point and the digits after it, <GETPUT> whether it is PUT,
;; <PAINT> the border's color, <CIRCLE> the first point's flag, and PLAY and DRAW the string's characters left.
;; See: <PLAYCHR>, <USING>, <GETPUT>
VD8 = $D8

;; Scratch, two bytes.
;;
;; <USING> keeps the places before the point here, <GETPUT> PUT's routine for a pixel that is off, <PAINT> its
;; pixel routine, PLAY and DRAW the string's next character, and <CIRCLE> the arc's end.
;; See: <PLAYCHR>, <USING>, <PNTBORDER>
VD9 = $D9

;; PRINT USING's field flags: bit 6 commas, bit 5 asterisks, bit 4 a dollar sign, bit 3 a + for a positive
;; number, bit 2 the sign after the digits, bit 0 an exponent.
;;
;; See: <USING>, <PUFOUT>, <PUFILL>
VDA = $DA

;; Set when PIXSET changes a pixel, so PAINT knows whether a row did anything.
;;
;; See: <PIXSET>, <PAINT>
CHGFLG = $DB

;; The stack's place while PAINT works, to go back to when a row painted nothing.
;;
;; See: <PAINT>
TMPSTK = $DC

;; PLAY's octave, 0 to 4 for O1 to O5.
;;
;; See: <PLAYCMD>, <PLAYTONE>
OCTAVE = $DE

;; PLAY's wave's high DAC level: $7E plus four times the volume. A Dragon but the 32 starts it at $B8.
;;
;; <XVEC18> sets the middle volume, and PLAY's V command a new one, with <VOLLOW> after it.
;; See: <VOLLOW>, <PLAYCMD>
VOLHI = $DF

;; PLAY's wave's low DAC level: $7E, or $7C on a Dragon but the 32, less four times the volume. Such a Dragon starts it
;; at $44.
;;
;; See: <VOLHI>
VOLLOW = $E0

;; PLAY's note length: 4 for a quarter note.
;;
;; See: <PLAYCMD>, <PLAYNOTE>
NOTELN = $E1

;; PLAY's tempo, 1 to 255: higher is faster.
;;
;; See: <PLAYCMD>, <PLAYTONE>
TEMPO = $E2

;; PLAY's timer: the note plays until the IRQ handler counts it down to zero.
;;
;; <PLAYTONE> sets it, <PLAYIRQ> counts it down and ends the note, and <ExtendedBasic:XBWMST> clears it.
;; See: <PLAYTONE>, <PLAYIRQ>
PLYTMR = $E3

;; PLAY's dots after the length or note: each makes it half as long again.
;;
;; See: <PLAYDOT>, <PLAYTIME>
DOTVAL = $E5

;; DLOAD's baud rate, as `RSHALF`'s delay: $B0 for 300 baud, $2C for 1200.
;;
;; See: <DLOAD>, `RSHALF`
DLBAUD = $E6

;; DLOAD's timeout: `RSIN` waits this many times 65536 samples for a byte.
;;
;; See: `RSIN`
TIMOUT = $E7

;; DRAW's angle, 0 to 3, in quarter turns clockwise.
;;
;; See: <DRAW>, <DRAWBY>
ANGLE = $E8

;; DRAW's scale, 0 to 62, in quarters; 0 is unscaled.
;;
;; See: <DRAW>, <DRAWSCALE>
SCALE = $E9

;; Holds $67 once an accent is typed on the Spanish Dragon 200-E's keyboard.
;;
;; `ACCENTED` stores what follows in <CURCHR> instead, a mistake, so this stays set in the 64K mode.
;; See: <KEYIN>, `ACCENTED`
ACCKEY = $F8

;; The character under the cursor, on the Spanish Dragon 200-E.
;;
;; See: `CURSWAP`
CURCHR = $FA

;; The cursor's address when `CURSWAP` last kept a character, on the Spanish Dragon 200-E, two bytes.
;;
;; See: `CURSWAP`, <CURCHR>
CURLOC = $FB

;; What the Spanish Dragon 200-E's cursor shows over the character: $20 or $2C, one more for lower case.
;;
;; See: `CURSWAP`, <CLS>
CURBLK = $FD

;; SWI3's JMP, which <VECTRS> sends SWI3 to.
;;
;; Color BASIC leaves it; Disk BASIC uses it.
;; See: <VECTRS>
SW3VEC = $0100

;; SWI2's JMP, which <VECTRS> sends SWI2 to.
;;
;; See: <VECTRS>
SW2VEC = $0103

;; SWI's JMP, which <VECTRS> sends SWI to.
;;
;; See: <VECTRS>
SWIVEC = $0106

;; NMI's JMP, which <VECTRS> sends NMI to; Disk BASIC's controller interrupts through it.
;;
;; See: <VECTRS>
NMIVEC = $0109

;; IRQ's JMP, which <VECTRS> sends IRQ to: `BIRQSV`, the 60 Hz interrupt, until a later ROM changes it.
;;
;; `COLDST` copies the JMPs from here to the end of <COMVEC>'s first table from <PG1IMG>.
;; See: `BIRQSV`, <PG1IMG>, <VECTRS>
IRQVEC = $010C

;; FIRQ's JMP, which <VECTRS> sends FIRQ to: <FIRQSV>, which starts a ROM pack.
;;
;; See: <FIRQSV>, <PG1IMG>
FRQVEC = $010F

;; TIMER's count of the video's fields, 60 a second or on most Dragons 50, where Color BASIC keeps <USRJMP>.
;;
;; <XIRQSV> counts it up, <TIMEQ> sets it and <TIMER> reads it.
;; See: <XIRQSV>, <TIMER>
TIMVAL = $0112

;; USR's JMP: ?FC ERROR in Color BASIC. Extended BASIC keeps TIMER here instead.
;;
;; See: <PG1IMG>
USRJMP = $0112

;; The random number seed, five bytes: RND's last number.
;;
;; See: <RND01>, <RNDNEW>
RVSEED = $0115

;; Holds $55 once the Dragon 64's 64K mode has started.
;;
;; `COLDST64` sets it, and `GO64K_COPY` looks for it before it goes back to the BASIC in RAM.
;; See: `GO64K`, <SUM64>
FLAG64 = $011A

;; The sum of the Dragon 64's RAM from $C000 to $FEFF in words, two bytes, as `GO64K_COPY` found it when it copied
;; BASIC there.
;;
;; See: `GO64K`, <FLAG64>
SUM64 = $011B

;; The last key <KEYIN> found, on a Dragon 64; zero once no key is down.
;;
;; `KEYRPT` tells a key's first press from its repeats with it.
;; See: `KEYRPT`
LSTKEY = $011D

;; The interrupts left until the key held down repeats, on a Dragon 64.
;;
;; See: `KEYRPT`, `IRQ64`
RPTCNT = $011E

;; The interrupts between a held key's repeats, on a Dragon 64: 5.
;;
;; See: `KEYRPT`
RPTRATE = $011F

;; The command tables: ten bytes each for Color, Extended and Disk BASIC.
;;
;; Each table is the number of commands, their reserved words and their routines, then the number of functions,
;; their words and their routines. <GONE2>, <EVAL_FN>, <CRUNCH> and <DETOK> walk them, so a later ROM adds its
;; words by filling its own table.
;; See: <COMWRD>, <COMDSP>, <FUNWRD>, <FUNDSP>, <GONE2>, <CRUNCH>
COMVEC = $0120

;; The addresses USR0 to USR9 call, ten of two bytes.
;;
;; `COLDST` sets them all to ?FC ERROR, <DEFUSR> sets one, and <USRADR> points here.
;; See: <USRADR>, <DEFUSR>
USR0 = $0134

;; Nonzero when the printer goes to a new line by itself after <LPTWID> characters, so <PRINTR> sends no end of
;; line then.
;;
;; See: <PRINTR>
LPTAUTO = $0148

;; The keyboard's case: nonzero for upper case, zero for lower case without SHIFT.
;;
;; <KEYIN> complements it for SHIFT-0, or SHIFT-ENTER on the 200-E.
;; See: <KEYIN>
CASFLG = $0149

;; The bytes that end a line on the printer: how many in the first, then up to six, to $0150.
;;
;; <LPTNL> sends them. One is sent, a carriage return, until a program changes the count.
;; See: <LPTNL>
LPTEOLN = $014A

;; The keyboard's rows with every column strobed, as the last scan with a change read them.
;;
;; <KEYIN> stops at once when they have not changed.
;; See: <KEYIN>, <KEYBUF>
KEYROW = $0151

;; The keyboard's columns as the last scan saw them, eight bytes.
;;
;; <KEYIN> compares each column with its byte here to find a key newly pressed.
;; See: <KEYIN>
KEYBUF = $0152

;; The joysticks' positions, 0-63: right horizontal, right vertical, left horizontal, left vertical.
;;
;; <GETJOY> reads all four; <JOYSTK> returns one.
;; See: <GETJOY>, <JOYSTK>
POTVAL = $015A

;; A RAM hook: three bytes Color BASIC fills with RTS, which Extended and Disk BASIC replace with a JMP. Called by
;; OPEN.
;;
;; `COLDST` fills <RVEC0> to <RVEC24> with RTS.
;; See: <OPEN>, `COLDST`
RVEC0 = $015E

;; Inherit: <RVEC0>
;; Called by <SETDEV>, to check a device number.
RVEC1 = $0161

;; Inherit: <RVEC0>
;; Called by <SETPRM>, to set the print parameters.
RVEC2 = $0164

;; Inherit: <RVEC0>
;; Called by <PUTCHR>, for console out.
RVEC3 = $0167

;; Inherit: <RVEC0>
;; Called by <CONIN>, for console in.
RVEC4 = $016A

;; Inherit: <RVEC0>
;; Called by <CHKIN>, to check an input device.
RVEC5 = $016D

;; Inherit: <RVEC0>
;; Called by <CHKOUT>, to check an output device.
RVEC6 = $0170

;; Inherit: <RVEC0>
;; Called by <CLSALL>, to close every file.
RVEC7 = $0173

;; Inherit: <RVEC0>
;; Called by <CLSONE>, to close one file.
RVEC8 = $0176

;; Inherit: <RVEC0>
;; Called by <PRINTL>, for PRINT, or in a Dragon's BASIC by <GONE2>, before each statement.
RVEC9 = $0179

;; Inherit: <RVEC0>
;; Called by <INPRD>, for INPUT.
RVEC10 = $017C

;; Inherit: <RVEC0>
;; Called by <CHKBRK>, for the BREAK check.
RVEC11 = $017F

;; Inherit: <RVEC0>
;; Called by <LINEIN>, as it reads a line.
RVEC12 = $0182

;; Inherit: <RVEC0>
;; Called by <LDEND>, as loading a program in text ends.
RVEC13 = $0185

;; Inherit: <RVEC0>
;; Called by <EOF>.
RVEC14 = $0188

;; Inherit: <RVEC0>
;; Called by <EVAL>, as it evaluates a term.
RVEC15 = $018B

;; Inherit: <RVEC0>
;; Called by <ERROR>, reserved for ON ERROR GOTO.
RVEC16 = $018E

;; Inherit: <RVEC0>
;; Called by <ERROR>, the error handler.
RVEC17 = $0191

;; Inherit: <RVEC0>
;; Called by <RUN>.
RVEC18 = $0194

;; Inherit: <RVEC0>
;; Called by <FIN>, as it reads a number, or in a Dragon's BASIC by <CLRVAR> and `STRLT3`.
RVEC19 = $0197

;; Inherit: <RVEC0>
;; Called by <NEWSTT>, before each statement.
RVEC20 = $019A

;; Inherit: <RVEC0>
;; Called by <GRCELL>, for SET, RESET and POINT, or in a Dragon's BASIC by `LETSTR`.
RVEC21 = $019D

;; Inherit: <RVEC0>
;; Called by <CLS>.
RVEC22 = $01A0

;; Inherit: <RVEC0>
;; Called by <CRUNCH>; Extended BASIC checks for RENUM's tokens.
RVEC23 = $01A3

;; Inherit: <RVEC0>
;; Called by <DETOK>; Extended BASIC uses it for GET and PUT.
RVEC24 = $01A6

;; The string descriptor stack: eight entries of five bytes, for the strings an expression makes.
;;
;; <PUTNEW> pushes onto it at <TEMPPT>, raising ?ST ERROR when it is full, and <RSTSTK> empties it.
;; See: <TEMPPT>, <LASTPT>, <PUTNEW>, <STRDES>
STRSTK = $01A9

;; The cassette file name: its length, then the name padded with spaces to eight characters.
;;
;; <GETNAM> reads it; <WRHDR> writes it into a header, and <SEARCH> looks for it.
;; See: <GETNAM>, <SEARCH>, <CASBUF>
CFNBUF = $01D1

;; The cassette buffer, 256 bytes: a data block, or a header.
;;
;; A header holds the file's name in its first eight bytes, then its type (0 a BASIC program, 1 data, 2 machine
;; language), the text flag, the gap flag, and for machine language its start and load addresses.
;; See: <CFNBUF>, <WRHDR>, <SEARCH>, <RDDATA>
CASBUF = $01DA

;; The two bytes before the line input buffer, where <EDITLN> puts a new line's number.
;;
;; <EDITLN> copies the line into the program from <LINHDR>-2, with its link and number before the text.
;; See: <LINBUF>, <EDITLN>
LINHDR = $02DA

;; The line input buffer: <LINEIN> reads a line here, and <CRUNCH> crunches it in place.
;;
;; <DETOK> also expands a program line here for LIST.
;; See: <LINEIN>, <CRUNCH>, <DETOK>, <LBUFMX>
LINBUF = $02DC

;; Where a number is turned into text, for PRINT and STR$.
;;
;; <FOUT> writes the text from <STRBUF>+3.
;; See: <FOUT>, <STR>
STRBUF = $03D7

;; How long the Dragon 64 waits after a line on the printer, two bytes: zero, or a number of <BLINK_WAIT>'s waits.
;;
;; See: `LPTNL_NEXT`
LPTDLY = $03FD

;; The Dragon 64's printer port: zero for the parallel port, and anything else for the serial port.
;;
;; See: <LPTSND>
LPTPORT = $03FF

;; The text screen, 32 by 16 characters, $0400-$05FF.
;;
;; The screen stores text as the VDG shows it: $40-$7F normal and $00-$3F inverse, and graphics characters with
;; bit 7 set. <SCRCHR> writes it, <CLRSCN> clears it and <GRCELL> finds a graphics block in it.
;; See: <SCRCHR>, <CLRSCN>, <CURPOS>
VIDRAM = $0400

;; Where Extended Color BASIC's ROM starts, when one is fitted: it begins with EX.
;;
;; `COLDST` looks for EX here and, when it finds it, jumps to the ROM's start after it, $8002, so Extended BASIC
;; signs on instead.
;; See: `COLDST`
EXBAS = $8000

;; The routines that need the Dragon's hardware, each a JMP: a program calls one here, and the ROM itself does too,
;; so a machine with other hardware needs only other routines behind the same table. DragonDOS and Dragon 64
;; BASIC's 64K mode keep it.
;;
;; <HWINIT_ENTRY> sets up the PIAs and the SAM, then returns through Y. In the 64K mode's ROM it is the cold start
;; instead, and <SWINIT_ENTRY> the warm start.
;; See: `HWINIT`
HWINIT_ENTRY = $C000

ROMBASE = $C000

;; Where a ROM pack in the cartridge port starts.
;;
;; `CARTGO` jumps here when the cartridge's interrupt starts the pack (<FIRQSV>).
;; See: <CARTST>, `CARTGO`
ROMPAK = $C000

;; Sets up the RAM the hardware's routines use.
;;
;; See: `SWINIT`
SWINIT_ENTRY = $C003

;; Reads the keyboard. See: <KEYIN>
KEYIN_ENTRY = $C006

;; Blinks the cursor. See: <BLINK>
BLINK_ENTRY = $C009

;; Writes a character to the screen. See: <SCRCHR>
SCRCHR_ENTRY = $C00C

;; Writes a character to the printer. See: <PRINTR>
PRINTR_ENTRY = $C00F

;; Reads the joysticks. See: <GETJOY>
GETJOY_ENTRY = $C012

;; Starts the cassette motor. See: <MOTORGO>
MOTORON_ENTRY = $C015

;; Stops the cassette motor. See: <MOTORSTOP>
MOTOROFF_ENTRY = $C018

;; Writes a cassette leader. See: <WRLDR>
WRLDR_ENTRY = $C01B

;; Writes a byte to the cassette. See: <SNDBYTE>
SNDBYTE_ENTRY = $C01E

;; Starts the cassette and finds a leader. See: <CASON>
CASON_ENTRY = $C021

;; Reads a byte from the cassette. See: <RDBYTE>
RDBYTE_ENTRY = $C024

;; Reads a bit from the cassette. See: <RDBIT>
RDBIT_ENTRY = $C027

;; Reads a byte from the serial port. See: <SERIN>
SERIN_ENTRY = $C02A

;; Writes a byte to the serial port. See: <SEROUT>
SEROUT_ENTRY = $C02D

;; Sets the serial port's speed. See: <SERSET>
SERSET_ENTRY = $C030

;; The commands' and operators' reserved words, in token order from $80.
COMWRD = $C033

;; The rest of the commands' and operators' reserved words, in token order from <TK_DEL>.
XCOMWRD = $C0C9

;; The commands' routines, in token order from $80.
COMDSP = $C154

;; The functions' reserved words, in token order from $FF $80.
FUNWRD = $C1CA

;; The functions' routines, in token order from $FF $80.
FUNDSP = $C250

;; The operators: each one's precedence, then its routine, in token order from <TK_PLUS>.
OPTAB = $C294

;; The errors' two-letter names, in code order.
ERRTAB = $C2A9

;; " ERROR", after an error's name.
MSGERR = $C2DF

;; " IN ", before the line an error happened in.
MSGIN = $C2E6

;; The prompt on a line of its own: OK. The 200-E's 64K mode prompts with `OKEY`.
MSGOK = $C2EB

;; BREAK, on a line of its own.
MSGBRK = $C2F0

;; Searches the stack for the FOR of a loop: the one whose variable is in <VARDES>, or with <VARDES> zero the
;; innermost, whose variable it then sets.
;;
;; Out:  X = the FOR's entry, zero = set when found
FNDFOR = $C2F7

FNDFOR_NEXT = $C2F9

FNDFOR_FIRST = $C314

FNDFOR_DONE = $C318

;; Checks for room, then moves a block of memory up, as <MOVEUP_UNCHECKED> does.
;;
;; In:   D = the block's new end
MOVEUP = $C31C

;; Moves the bytes from <V47> up to <V43> so that they end at <V41>, starting from the top.
;;
;; Out:  V45 = the block's new start
MOVEUP_UNCHECKED = $C31E

MOVEUP_LOOP = $C326

CHKMEM_DONE = $C330

;; Checks that B more words fit on the stack.
;;
;; In:   B = the words
;; Errors: ?OM ERROR when they don't
GETSTK = $C331

;; Checks that memory up to D, and 58 bytes more, stays below the stack.
;;
;; In:   D = the address
;; Errors: ?OM ERROR when it doesn't
CHKMEM = $C335

;; Raises ?OM ERROR: out of memory.
OMERR = $C342

;; The error handler: stops the cassette and the sound, resets the stack, shows ?, the error's name and ERROR,
;; and the line when a program was running, then prompts.
;;
;; In:   B = the error's code
;; Calls: RVEC16, RVEC17
ERROR = $C344

ERROR_SHOW = $C35E

;; Shows a message, then the line number when a program was running, then prompts.
;;
;; In:   X = the message, less one
REPORT = $C366

;; Prompts with <MSGOK>, then runs the direct-mode loop, <MAINLP>.
OKPRMT = $C371

;; The direct-mode loop: reads a line, then adds it to the program when it starts with a line number, and runs it
;; otherwise. A line read from a cassette file must be numbered.
;;
;; Errors: ?DS ERROR for an unnumbered line in a file
MAINLP = $C37A

MAINLP_RUN = $C39B

;; Shows one character of an error's name.
;;
;; In:   X = the character
ERRCHR = $C39E

;; Adds a numbered line to the program, replacing the line with its number, or deletes that line when nothing
;; follows the number. Variables are cleared and the lines relinked.
EDITLN = $C3A3

EDITLN_NUMBER = $C3A6

EDITLN_CLOSE = $C3BE

EDITLN_INSERT = $C3C6

EDITLN_COPY = $C3DB

EDITLN_DONE = $C3E7

;; Relinks the program: sets each line's link to the line after it.
LINKLN = $C3ED

LINKLN_LINE = $C3EF

LINKLN_END = $C3F5

;; Finds the program line numbered <BINVAL>, or the first line after it.
;;
;; Out:  X, V47 = the line, or the one after it, carry = set when no line has the number
FINDLN = $C3FF

FINDLN_NEXT = $C403

FINDLN_PAST = $C410

FINDLN_DONE = $C412

LINKLN_DONE = $C414

;; Runs NEW: erases the program and the variables.
NEW = $C415

;; Erases the program, then clears the variables as <CLRVAR> does.
ERASEP = $C417

;; Clears the variables, strings and arrays, restores DATA, points the program at its start and resets the
;; stack, as RUN does.
CLRVAR = $C41F

CLRHOOK = $C424

;; Clears the strings, variables and arrays, restores DATA and resets the stack.
CLRSTR = $C427

;; Resets the stack below the strings, empties the string descriptor stack, and forgets where a program stopped,
;; so CONT cannot continue it.
RSTSTK = $C434

;; Runs FOR v=start TO end STEP s: sets the variable, then puts on the stack an 18-byte entry: the FOR token, the
;; variable's address, the step and its sign, the end, the line number and where the loop's body starts. An
;; entry already there for the variable is replaced.
FOR = $C448

FOR_NEW = $C45A

;; Finishes FOR: pushes the step, 1 unless STEP gives one, its sign, the variable's address and the FOR token.
FORSTP = $C480

FORSTP_PUSH = $C491

;; The interpreter's loop: checks for BREAK, then runs the next statement, moving to the next line at a line's
;; end, and ends the program after its last line.
;;
;; Errors: ?SN ERROR when a statement is followed by anything but a colon or the line's end
;; Calls: RVEC20
NEWSTT = $C49F

SNERR1 = $C4B2

NEWSTT_LINE = $C4B5

XVEC20_NUMBER = $C4BD

GONE = $C4D6

GONE_NEWSTT = $C4DA

;; Runs the statement at the character in A.
;;
;; Calls: RVEC9
GONE2 = $C4DC

GONE_DISPATCH = $C4ED

GONE_OTHER = $C4F5

GONE_FUNCTION = $C501

;; Runs RESTORE: READ starts again at the program's first DATA.
RESTORE = $C514

RESTORE_SET = $C518

RESTORE_DONE = $C51A

;; Checks the keyboard while a program runs: BREAK stops it, SHIFT-@ (SHIFT-space on the 200-E) pauses it until
;; another key is pressed, and any other key is kept for INKEY$.
ISCNTC = $C51B

ISCNTC_KEY = $C520

ISCNTC_DONE = $C52A

ISCNTC_PAUSE = $C52B

;; Runs END: closes the files and ends the program with <MSGOK>.
END = $C532

;; Runs STOP, as BREAK does: stops the program with <MSGBRK> and the line, where CONT can continue it.
STOP = $C539

STOP_CHECK = $C53B

;; Stops the program, as END when the carry is clear and as STOP when it is set.
;;
;; In:   carry = set for STOP
STOPIT = $C541

;; Ends the program: keeps where it stopped, for CONT, then prompts with <MSGOK> after END or shows <MSGBRK> after
;; STOP.
ENDPRG = $C545

ENDPRG_MSG = $C552

;; Runs CONT: continues the program where STOP or BREAK stopped it.
;;
;; Errors: ?CN ERROR when it cannot be continued
CONT = $C560

CONT_DONE = $C570

;; Runs CLEAR size,top: sets aside size bytes of string space just below top, the first address BASIC then leaves
;; alone, and clears the variables.
;;
;; Errors: ?OM ERROR when there is not room
CLEAR = $C571

CLEAR_SIZE = $C58A

CLEAR_DONE = $C59F

CLEAR_OM = $C5A2

;; Runs RUN: closes the files, clears the variables and runs the program from its start, or from the line given.
;;
;; Calls: RVEC18
RUN = $C5A5

;; Runs GOTO and GOSUB, which start with the token GO: GOSUB pushes the line and the place after it, then both go
;; to the line.
;;
;; Errors: ?SN ERROR when TO or SUB does not follow
GO = $C5B9

GO_NEXT = $C5BB

RUN_LINE = $C5D2

;; Goes to the line whose number follows, searching from the next line when the number is higher.
;;
;; Errors: ?UL ERROR when there is no such line
GOTO = $C5D7

GOTO_START = $C5E7

GOTO_FIND = $C5E9

;; Points <CHARAD> just before X, where <GETNCH> reads next.
;;
;; In:   X = the next character
SETPTR = $C5EE

SETPTR_DONE = $C5F2

;; Runs RETURN: drops the loops inside the subroutine, then continues after its GOSUB.
;;
;; Errors: ?RG ERROR without a GOSUB
RETURN = $C5F3

;; Raises ?UL ERROR: an undefined line.
ULERR = $C605

SNERR2 = $C60A

RETURN_POP = $C60D

;; Runs DATA, which READ reads and running skips: goes to the statement's end.
DATA = $C613

;; Runs REM and ': goes to the line's end.
REM = $C616

SKIP_DONE = $C61A

;; Finds the end of the statement: a colon or the line's end, outside quotes.
;;
;; Out:  X = the end
SKPSTM = $C61B

;; Finds the end of the line, counting the IFs on the way in <IFCTR>.
;;
;; Out:  X = the end
SKPLIN = $C61E

SKIP_QUOTE = $C624

SKIP_CHAR = $C62A

SKIP_IF = $C63F

;; Runs IF condition THEN statements ELSE statements: a false condition skips to the ELSE that matches this IF,
;; or to the line's end. THEN or ELSE followed by a line number goes to that line; GOTO may take THEN's place.
;;
;; Errors: ?SN ERROR when THEN or GOTO does not follow the condition
IF = $C647

IF_TEST = $C655

IF_SKIP = $C65B

IF_THEN = $C66C

;; Runs ON n GOTO and ON n GOSUB: goes to the nth line number in the list, or on to the next statement when n is
;; 0 or past the list's end.
;;
;; Errors: ?SN ERROR when GOTO or GOSUB does not follow
ON = $C675

ON_CHECK = $C685

ON_COUNT = $C687

ON_SKIP = $C690

;; Reads a line number, 0-63999.
;;
;; In:   A = the first character, carry = set when it is a digit
;; Out:  BINVAL = the number, A = the character after it
;; Errors: ?SN ERROR past 63999
LINGET = $C69A

LINGET_DIGIT = $C69E

;; Runs LET, the assignment v=expression, which needs no LET.
;;
;; Errors: ?SN ERROR without =, ?TM ERROR when the types differ
LET = $C6BC

LET_VALUE = $C6CD

;; Assigns the string in FPA0 to the string variable at <VARDES>, first copying it into string space unless it
;; is a literal in the program or a string just made there.
LETSTR = $C6D7

LETSTR_COPY = $C6E7

LETSTR_STORE = $C6F4

LINGET_DONE = $C704

;; ?REDO, asking for INPUT's line again.
MSGRDO = $C705

;; Handles an item INPUT or READ could not use: ?FD ERROR from a file, ?SN ERROR in the DATA's line for READ,
;; and for INPUT <MSGRDO> and the INPUT statement again.
BADINP = $C70C

BADINP_ERROR = $C712

BADINP_READ = $C715

BADINP_REDO = $C720

;; Runs INPUT: reads values for the variables listed from the keyboard, after an optional prompt in quotes, or
;; with # from a file.
;;
;; Errors: ?ID ERROR in direct mode
INPUT = $C72B

INPDEV = $C733

INPDEV_FILE = $C73D

INPDEV_PROMPT = $C740

INPDEV_LINE = $C74F

;; Shows ? and a space, then reads a line of input. BREAK stops the program.
;;
;; Errors: ?IE ERROR at a file's end
INPLIN = $C760

INPLIN_READ = $C766

INPLIN_END = $C770

;; Runs READ: takes values for the variables listed from the DATA statements, in order.
;;
;; Errors: ?OD ERROR past the last DATA
READ = $C777

;; Reads values for INPUT, from X, or for READ, into each variable listed. INPUT comes here, and READ past the CLRA,
;; with A not zero.
;;
;; In:   X = where the values start
INPRD = $C77A

INPRD_VAR = $C77F

INPRD_ITEM = $C79A

INPRD_STRING = $C7BC

INPRD_NUMBER = $C7C9

INPRD_NEXT = $C7CF

INPRD_STEP = $C7D9

READ_DATA = $C7EA

READ_FIND = $C7FE

INPRD_END = $C806

INPRD_EXIT = $C818

;; ?EXTRA IGNORED, after an INPUT line with values left over.
MSGXTR = $C819

;; Runs NEXT, or NEXT v1,v2: steps the loop's variable and goes back to the loop's body, or ends the loop when the
;; variable has passed the end.
;;
;; Errors: ?NF ERROR without a matching FOR
NEXT = $C829

NEXT_VAR = $C82F

NEXT_FIND = $C832

NEXT_ERROR = $C83B

NEXT_STEP = $C83D

NEXT_LOOP = $C862

NEXT_DONE = $C865

;; Evaluates an expression, which must be numeric.
;;
;; Out:  FPA0 = its value
;; Errors: ?TM ERROR for a string
FRMNUM = $C872

;; Checks that the value just evaluated is numeric.
;;
;; Errors: ?TM ERROR for a string
CKNUM = $C874

;; Checks that the value just evaluated is a string.
;;
;; Errors: ?TM ERROR for a number
CKSTR = $C877

;; Checks the value's type: a string when the carry is set, a number when it is clear.
;;
;; In:   carry = set for a string
;; Errors: ?TM ERROR when the type differs
CKTYPE = $C879

CKTYPE_STRING = $C880

;; Raises ?TM ERROR: a number where a string should be, or a string where a number should.
TMERR = $C882

;; Jumps to the error handler.
;;
;; In:   B = the error's code
ERRJMP = $C884

;; Evaluates an expression, numeric or string.
;;
;; Out:  FPA0 = a number's value, or its +2,+3 a string's descriptor; VALTYP = its type
FRMEVL = $C887

FRMEVL_START = $C889

;; Evaluates an expression as far as operators of higher precedence than A go, comparing first when B holds the
;; relational operators seen.
;;
;; Operators wait on the stack with their precedence, their routine and the value on their left, and are applied
;; when an operator of no higher precedence follows: $46 OR, $50 AND, $5A NOT, $64 the comparisons, $79 + and -,
;; $7B * and /, $7D unary minus and $7F ^.
;;
;; In:   A = the precedence, B = the relational operators
EVLPRC = $C88B

FRMEVL_TERM = $C897

EVLPRC_OPERATOR = $C899

EVLPRC_RELATION = $C89B

EVLPRC_ARITH = $C8B2

EVLPRC_TABLE = $C8D0

EVLPRC_PUSH = $C8D8

EVLPRC_COMPARE = $C8E9

;; Moves <CHARAD> back one character.
BACKUP = $C8F7

;; The comparisons' entry, as in <OPTAB>: their precedence and their routine.
RELENT = $C8FC

EVLPRC_PREVIOUS = $C8FF

;; Pushes an operator's routine and the value on its left, then evaluates its right side as far as its
;; precedence goes.
;;
;; In:   X = the operator's entry
PUSHOP = $C905

SNERR3 = $C910

;; Pushes FPA0 with its sign under the return address, and loads the operator's precedence.
;;
;; In:   X = the operator's entry
;; Out:  A = its precedence
PUSHPR = $C913

;; Pushes FPA0, with the sign in B, under the return address.
;;
;; In:   B = the sign
PUSHFP = $C917

;; Pushes FPA0, unpacked: its exponent, then its mantissa; the return address comes from Y.
;;
;; In:   Y = where to return
PUSHF0 = $C91B

EVLPRC_END = $C925

EVLPRC_CHECK = $C92B

EVLPRC_SAVE = $C932

EVLPRC_APPLY = $C934

EVLPRC_EXP = $C951

EVLPRC_DONE = $C953

;; Evaluates a term: a number, a string in quotes, a variable, a function, an expression in parentheses, or one
;; after NOT, + or -.
;;
;; Out:  FPA0 = its value, VALTYP = its type
;; Calls: RVEC15
EVAL = $C954

EVAL_NUMBER = $C95D

EVAL_OTHER = $C960

;; Evaluates the string in quotes at <CHARAD>, making a temporary descriptor for it.
STRLIT = $C975

;; Moves <CHARAD> to the end of the string just scanned, kept in <COEFPT>.
STRLIT_END = $C97A

EVAL_NOT = $C97F

EVAL_FN_USER = $C990

EVAL_FUNCTION = $C99C

;; Evaluates an expression in parentheses.
;;
;; Errors: ?SN ERROR without the parentheses
PARENS = $C99F

;; Checks that ) comes next and moves past it.
SYNRPR = $C9A4

;; Checks that ( comes next and moves past it.
SYNLPR = $C9A7

;; Checks that a comma comes next and moves past it.
SYNCOM = $C9AA

;; Checks that the character in B comes next and moves past it.
;;
;; In:   B = the character
;; Out:  A = the character after it, as <GETNCH> leaves it
;; Errors: ?SN ERROR when another character comes
SYNCHR = $C9AC

;; Raises ?SN ERROR: a syntax error.
SNERR = $C9B4

EVAL_MINUS = $C9B9

EVAL_VAR = $C9C1

EVAL_FN = $C9CD

EVAL_FN_COLOR = $C9DC

EVAL_FN_PARENS = $CA04

EVAL_FN_CALL = $CA06

EVAL_FN_DISPATCH = $CA0B

;; The OR operator: the bitwise OR of two integers, -32768 to 32767.
OROP = $CA11

;; The AND operator: the bitwise AND of two integers, -32768 to 32767.
ANDOP = $CA12

ANDOP_OR = $CA2A

ANDOP_GIVE = $CA2E

;; The comparisons: compares the two numbers or strings, then gives -1 when the relation <RELFLG> asks for holds
;; and 0 when it doesn't. Strings compare by their characters, then their lengths.
RELOP = $CA31

RELOP_STRING = $CA46

RELOP_LENGTH = $CA65

RELOP_NEXT = $CA6A

RELOP_COMPARE = $CA71

RELOP_RESULT = $CA7C

RELOP_GIVE = $CA85

DIM_NEXT = $CA88

;; Runs DIM: makes each array listed, with the sizes given.
;;
;; Errors: ?DD ERROR for an array that already exists
DIM = $CA8B

;; Finds the variable whose name is next, making it when it does not exist: a simple variable, or with ( an array
;; element. A variable read before it is set is not made: its value is <ZERO>.
;;
;; Only the first two characters of a name count; $ makes it a string, and its second character then has bit 7
;; set. A simple variable takes seven bytes after the program: its name, then a number or a string's descriptor.
;;
;; Out:  X, VARPTR = the variable's value, VALTYP = its type; for one read before it is set, X = <ZERO> and VARPTR stays
;; Errors: ?SN ERROR when no letter starts the name
PTRGET = $CA94

;; Finds or makes a variable, as <PTRGET> does, or with B nonzero makes an array, as DIM does.
;;
;; In:   A = the name's first character, B = <DIMFLG>
PTRGT2 = $CA97

PTRGT2_NAME = $CA99

PTRGET_SECOND = $CAAE

PTRGET_SKIP = $CAB0

PTRGET_TYPE = $CAB8

PTRGET_NAME = $CAC2

PTRGET_SEARCH = $CAD2

;; Tests for a letter.
;;
;; In:   A = the character
;; Out:  carry = clear for 'A'-'Z', or on the 200-E 'A'-$7E
ISLETC = $CADF

ISLETC_DONE = $CAE7

PTRGET_NEW = $CAE8

PTRGET_FOUND = $CB19

PTRGET_DONE = $CB1B

;; -32768 in packed floating point.
M32768 = $CB1C

;; Moves past the current character, then evaluates an integer from 0 to 32767, as <POSINT> does.
NXTINT = $CB21

;; Evaluates an integer from 0 to 32767.
;;
;; Out:  D = the integer
;; Errors: ?FC ERROR when negative or too big
POSINT = $CB23

;; Converts FPA0, which must not be negative, to an integer, as <INTCNV> does.
POSCHK = $CB26

;; Converts FPA0 to an integer from -32768 to 32767.
;;
;; Out:  D = the integer
;; Errors: ?TM ERROR for a string, ?FC ERROR out of range
INTCNV = $CB2D

INTCNV_OK = $CB3E

;; Finds an array element, or with <DIMFLG> set makes the array: each subscript is evaluated and pushed, then
;; the arrays after the variables are searched. An array used before DIM is made with 11 elements to a
;; dimension.
;;
;; An array is its name, its size, the number of dimensions, each dimension's size, then five bytes an element.
;;
;; Out:  X, VARPTR = the element
;; Errors: ?BS ERROR for a subscript out of range or a different number of them, ?DD ERROR when DIM finds the
;;         array made
ARRAY = $CB44

ARRAY_SUBSCRIPT = $CB4B

ARRAY_SEARCH = $CB6D

ARRAY_FOUND = $CB7E

;; Raises ?BS ERROR: a subscript out of range.
BSERR = $CB8A

;; Raises ?FC ERROR: an illegal function call, such as an argument out of range.
FCERR = $CB8D

ARRAY_ERROR = $CB8F

ARRAY_NEW = $CB92

ARRAY_DIM = $CBA4

ARRAY_SIZE = $CBB0

ARRAY_CLEAR = $CBCF

ARRAY_ELEMENT = $CBE3

ARRAY_INDEX = $CBE9

ARRAY_STEP = $CBFC

ARRAY_DONE = $CC10

;; Multiplies <COEFPT> by a dimension's size, for an array's size or an element's place.
;;
;; In:   X = the array's dimension, less 5
;; Out:  D = the product
;; Errors: ?BS ERROR past 65535
ARYMUL = $CC11

ARYMUL_BIT = $CC1B

ARYMUL_NEXT = $CC29

ARYMUL_BS = $CC2E

;; Runs the MEM function: the free memory between the arrays and the stack.
MEM = $CC31

;; Returns B, 0-255, as a function's result.
;;
;; In:   B = the result
GIVB = $CC36

;; Returns D, -32768 to 32767, as a function's result.
;;
;; In:   D = the result
GIVABF = $CC37

;; Runs the STR$ function: a number as the text PRINT shows.
STR = $CC40

;; Reserves room in string space for a string, keeping X in <V4D>, as <STRSPA> does.
;;
;; In:   B = the length, X = kept
STRINI = $CC50

;; Reserves room in string space for a string and puts it in the temporary descriptor <STRDES>.
;;
;; In:   B = the length
;; Out:  X = the room
STRSPA = $CC52

;; Sets the temporary descriptor <STRDES>.
;;
;; In:   B = the length, X = the text
STRSET = $CC54

;; Scans the string that starts at X, as <STRLT2> does.
STRLX = $CC59

;; Scans a string in quotes, its quote at X, and pushes its descriptor.
;;
;; In:   X = the opening quote
STRLT2 = $CC5B

STRLT2_ENDS = $CC5D

;; Scans a string from X+1 to a zero or either terminator, then pushes its descriptor, copying it into string space
;; first when it is in a buffer. A closing quote is skipped.
;;
;; In:   X = the character before it, CHARAC and ENDCHR = the terminators
;; Out:  COEFPT = where the scan stopped
STRLT3 = $CC61

STRLT3_CHAR = $CC69

STRLT3_END = $CC76

STRLT3_BACK = $CC7A

STRLT3_DONE = $CC7C

;; Pushes the temporary descriptor <STRDES> onto the string descriptor stack, making it the value in FPA0.
;;
;; Errors: ?ST ERROR when the stack is full
PUTNEW = $CC92

PUTNEW_ERROR = $CC9B

PUTNEW_STORE = $CC9E

;; Reserves room for a string at the bottom of the strings in use, collecting garbage once when there is not
;; enough.
;;
;; In:   B = the length
;; Out:  X, FRESPC = the room
;; Errors: ?OS ERROR when there is not enough even then
GETSPA = $CCB3

GETSPA_TRY = $CCB5

GETSPA_FULL = $CCCB

;; Collects garbage: moves the strings still in use to the top of string space, leaving the room the others took
;; free. Each pass finds the highest string not yet moved, among the temporary descriptors, the variables and the
;; arrays, and moves it up.
GARBAG = $CCD7

GARBAG_PASS = $CCD9

GARBAG_TEMPS = $CCE6

GARBAG_VARS = $CCEE

GARBAG_VAR = $CCF0

GARBAG_ARRAYS = $CCF8

GARBAG_ARRAY = $CCFA

GARBAG_NEXT = $CCFC

GARBAG_ELEMENT = $CD10

GARBAG_SIMPLE = $CD18

GARBAG_CHECK = $CD1E

GARBAG_SKIP = $CD32

GARBAG_DONE = $CD34

GARBAG_MOVE = $CD35

;; Joins two strings for +.
;;
;; Errors: ?LS ERROR when the result is longer than 255
CAT = $CD55

CAT_ROOM = $CD70

;; Copies a string into the room at <FRESPC>.
;;
;; In:   B = its length, X = its descriptor
MOVSTR = $CD89

;; Copies B bytes from X into the room at <FRESPC>, and moves <FRESPC> past them.
;;
;; In:   B = the count, X = the bytes
MOVINS = $CD8B

MOVINS_LOOP = $CD90

MOVINS_COUNT = $CD94

;; Checks that the value is a string, then frees it, as <FREFAC> does.
FRESTR = $CD9A

;; Frees the string in FPA0, as <FRETMP> does.
FREFAC = $CD9D

;; Frees a string: drops its descriptor from the stack when it was the last pushed, and gives back its room when
;; it was the last made.
;;
;; In:   X = its descriptor
;; Out:  B = its length, X = its text
FRETMP = $CD9F

FRETMP_DONE = $CDB5

FRETMP_KEEP = $CDB8

;; Drops a descriptor from the string descriptor stack when it is the last pushed.
;;
;; In:   X = the descriptor
;; Out:  zero = set when dropped
FRETMS = $CDBB

FRETMS_DONE = $CDC6

;; Runs the LEN function: a string's length.
LEN = $CDC7

LEN_GIVE = $CDC9

;; Frees the string in FPA0 and gives its length.
;;
;; Out:  B = the length, X = the text, zero = set when empty
LENSTR = $CDCC

;; Runs the CHR$ function: a one-character string.
CHR = $CDD2

;; Makes a one-character string of the character in <FPA0>+3, as the function's result.
CHRSTR = $CDD5

CHRSTR_DONE = $CDE1

;; Pushes the temporary descriptor, as a function's string result.
STRDONE = $CDE3

;; Runs the ASC function: a string's first character code.
ASC = $CDE6

;; Gives the first character of the string in FPA0.
;;
;; Out:  B = the character
;; Errors: ?FC ERROR for an empty string
FIRSTC = $CDEA

;; Runs the LEFT$(s,n) function: the string's first n characters.
LEFT = $CDF1

LEFT_START = $CDF3

LEFT_LIMIT = $CDF4

;; Makes a string of part of another as a function's result.
;;
;; In:   A = where the part starts, B = its length, V4D = the string's descriptor
SUBSTR = $CDFB

;; Runs the RIGHT$(s,n) function: the string's last n characters.
RIGHT = $CE0E

;; Runs the MID$(s,start,n) function: n characters from the start'th, or to the end without n.
;;
;; Errors: ?FC ERROR for a start of 0
MID = $CE15

MID_START = $CE24

;; Takes the arguments the function call left on the stack for LEFT$, RIGHT$ and MID$, after checking for ).
;;
;; Out:  A, B = the number, V4D, X = the string's descriptor, zero = set when the number is 0
STRARG = $CE3B

FCERR2 = $CE4C

;; Moves past the current character, then evaluates a number from 0 to 255, as <GETBYT> does.
NXTBYT = $CE4F

;; Evaluates a number from 0 to 255.
;;
;; Out:  B, FPA0+3 = the number, A = the current character, as <GETCCH> leaves it
;; Errors: ?FC ERROR out of range
GETBYT = $CE51

;; Converts FPA0 to a number from 0 to 255, as <GETBYT> does.
BYTCHK = $CE54

;; Runs the VAL function: the number a string starts with, or 0.
VAL = $CE5C

;; Evaluates an address, then a comma and a number from 0 to 255, as POKE takes.
;;
;; Out:  BINVAL = the address, B = the number
ADRBYT = $CE7A

;; Checks for a comma, then evaluates a number from 0 to 255.
;;
;; Out:  B = the number
COMBYT = $CE7E

;; Evaluates an address, 0-65535.
;;
;; Out:  X = the address
;; Errors: ?FC ERROR out of range
GETADR = $CE83

;; Converts FPA0 to an address, as <GETADR> does.
ADRCHK = $CE86

;; Runs the PEEK function: the byte at an address.
PEEK = $CE96

;; Runs POKE address,value: stores a byte.
POKE = $CE9D

;; Runs LLIST: lists the program on the printer, as LIST does.
LLIST = $CEA4

;; Runs LIST, LIST n, LIST n-, LIST -m or LIST n-m: shows the program's lines in that range, then prompts.
LIST = $CEAA

LIST_DONE = $CEC9

LIST_ALL = $CECA

LIST_RANGE = $CECF

LIST_LINE = $CED3

LIST_END = $CEDD

LIST_SHOW = $CEE5

LIST_TEXT = $CEFF

;; Expands a program line's tokens back into their words in the line input buffer, from <LINBUF>+1. A colon
;; before ELSE or ', which CRUNCH put there, is left out, and a token no table knows shows as !.
;;
;; In:   X = the line
;; Calls: RVEC24
DETOK = $CF08

DETOK_CHAR = $CF11

DETOK_BANG = $CF26

DETOK_PUT = $CF28

DETOK_TOKEN = $CF2C

DETOK_FIND = $CF37

DETOK_TABLE = $CF39

DETOK_SKIP = $CF47

DETOK_WORD = $CF4A

DETOK_COPY = $CF50

DETOK_STORE = $CF5A

DETOK_DONE = $CF66

;; Crunches the line at <CHARAD> into <LINBUF>: each reserved word, in BASIC's table or a cartridge's,
;; becomes its token, or $FF and a token for a function. ? becomes PRINT, and ' and ELSE get a colon before
;; them. A quoted string, a variable's name and what follows REM, ' or DATA stay as they are.
;;
;; Out:  D = the crunched line's length, with the two zeros after it and its line number,
;;       CHARAD = the line, less one
;; Calls: RVEC23
CRUNCH = $CF67

CRUNCH_STATEMENT = $CF6F

CRUNCH_CHAR = $CF73

CRUNCH_NAME_END = $CF88

CRUNCH_TEXT = $CF8A

CRUNCH_STORE = $CF98

CRUNCH_NEXT = $CFA0

CRUNCH_END = $CFA2

CRUNCH_QUESTION = $CFB1

CRUNCH_APOSTROPHE = $CFB9

CRUNCH_REST = $CFC2

CRUNCH_RAW = $CFC4

CRUNCH_QUOTE = $CFCC

CRUNCH_DIGIT = $CFD0

CRUNCH_WORD = $CFD8

CRUNCH_PASS = $CFE1

CRUNCH_TABLE = $CFE3

CRUNCH_TRY = $CFEC

CRUNCH_MATCH = $CFEE

CRUNCH_TWO = $D008

CRUNCH_TOKEN = $D00C

CRUNCH_REM = $D014

CRUNCH_LOOP = $D018

CRUNCH_FUNCTIONS = $D01A

CRUNCH_MISS = $D030

CRUNCH_SKIP = $D037

;; Runs PRINT: shows each item listed, numbers and strings; a comma moves to the next print zone, a semicolon
;; joins items, and TAB( moves to a column. A list that does not end with a comma, a semicolon or TAB( ends
;; the line.
;; PRINT @ starts at a screen position, and PRINT # writes to a device.
PRINT = $D03D

PRINT_AT = $D044

PRINT_DEV = $D04D

PRINT_COMMA = $D057

;; Prints the list of items that follows.
PRINTL = $D05E

PRINTL_END = $D064

PRINTL_ITEM = $D066

PRINTL_STRING = $D081

PRINTL_SPACE = $D092

PRINTL_NEXT = $D09D

;; Ends the line: prints a carriage return.
PRNTCR = $D0A1

;; Starts a new line unless the device is at the start of one.
NEWLIN = $D0A5

NEWLIN_DONE = $D0AE

PRINTL_FIELD = $D0AF

PRINTL_ANY = $D0BE

PRINTL_ZONE = $D0C0

PRINTL_TAB = $D0C7

PRINTL_PAD = $D0D7

PRINTL_SPACES = $D0DB

PRINTL_SKIP = $D0E0

;; Prints a message: the text from X+1 to a zero or a quote.
;;
;; In:   X = the text, less one
STROUT1 = $D0E5

;; Prints the string in FPA0, freeing it.
STRPRT = $D0E8

STRPRT_COUNT = $D0EB

STRPRT_CHAR = $D0EC

;; Prints a space.
OUTSPC = $D0F5

;; Prints a question mark.
OUTQST = $D0F8

;; Prints a character, as <PUTCHR> does.
;;
;; In:   A = the character
OUTCH = $D0FA

;; Adds 0.5 to FPA0, as <FADDX> does.
ADDHLF = $D0FD

;; Subtracts FPA0 from the packed number at X.
;;
;; In:   X = the number
;; Out:  FPA0 = the difference
FSUBX = $D102

;; The - operator: subtracts FPA0 from FPA1.
;;
;; Out:  FPA0 = the difference
FPSUB = $D105

;; Adds the packed number at X to FPA0.
;;
;; In:   X = the number
;; Out:  FPA0 = the sum
FADDX = $D10B

;; The + operator: adds FPA1 to FPA0. The smaller is shifted right to line up with the larger, and added in
;; two's complement when their signs differ, and the sum is normalized and rounded.
;;
;; In:   B = FPA0's exponent
;; Out:  FPA0 = the sum
;; Errors: ?OV ERROR when it is too big
FPADD = $D10E

FPADD_ALIGN = $D116

FPADD_SHIFT = $D12B

FPADD_SUM = $D135

FPADD_ADD = $D144

FPADD_SIGN = $D161

;; Normalizes FPA0: shifts its mantissa left until bit 7 is set, taking the shifts from its exponent, then rounds
;; on the fifth byte.
NORMAL = $D165

NORMAL_BYTE = $D166

;; Sets FPA0 to zero.
ZEROF0 = $D182

ZEROF0_EXP = $D183

FPADD_DONE = $D187

FPADD_BYTES = $D188

NORMAL_BIT = $D18D

NORMAL_TEST = $D198

FPADD_CARRY = $D1A5

ROUND_UP = $D1AF

;; Rounds FPA0 up when the carry is set.
ROUND = $D1BB

ROUND_DONE = $D1C1

;; Negates FPA0: its sign, and its mantissa in two's complement.
NEGFAC = $D1C2

;; Complements FPA0's mantissa, then adds one.
COMMAN = $D1C4

;; Adds one to FPA0's mantissa.
;;
;; Out:  zero = set when it overflowed to zero
INCMAN = $D1CC

INCMAN_DONE = $D1DA

;; Raises ?OV ERROR: a number too big.
OVERR = $D1DB

;; Shifts the multiply's product, FPA2, right a whole byte, as <SHIFTR> does.
SHFTF2 = $D1E0

SHIFTR_BYTE = $D1E3

;; Shifts the mantissa after X right by -B bits: whole bytes, then bits.
;;
;; In:   B = minus the bits, X = the number's exponent, FPCARY = what fills from the left
;; Out:  A = the bits shifted out
SHIFTR = $D1F7

SHIFTR_BIT = $D201

SHIFTR_LOW = $D203

SHIFTR_DONE = $D20D

;; 1 in packed floating point.
FPONE = $D20E

;; The logarithm's series, for <ODDPOL>: its degree, then four coefficients, highest first.
LOGCOF = $D213

;; The square root of 1/2, sqrt(2) and -1/2 in packed floating point.
FSQHLF = $D228

FSQTWO = $D22D

FMHALF = $D232

;; The natural logarithm of 2 in packed floating point.
FLN2 = $D237

;; Runs the LOG function: the natural logarithm. With the number as m times 2^e, m between 1/2 and 1, the logarithm
;; is (e - 1/2 + log2(m * sqrt(2))) * ln 2, and log2 of m * sqrt(2) comes from a series in
;; (m * sqrt(2) - 1) / (m * sqrt(2) + 1).
;;
;; Errors: ?FC ERROR for zero or a negative number
LOG = $D23C

;; Multiplies FPA0 by the packed number at X.
;;
;; In:   X = the number
;; Out:  FPA0 = the product
FMULX = $D273

;; The * operator: multiplies FPA0 by FPA1, a byte of FPA0 at a time, low byte first, into FPA2. The low bytes of
;; the product are kept in <VAB>-<VAE>, which RND uses.
;;
;; In:   B = FPA0's exponent
;; Out:  FPA0 = the product
;; Errors: ?OV ERROR when it is too big
FPMUL = $D275

;; Multiplies FPA0's mantissa by FPA1's, then normalizes.
FMULT = $D279

;; Adds FPA1 times one byte of FPA0 to FPA2, shifting FPA2 right a bit for each of the byte's bits.
;;
;; In:   B = the byte
MULBYT = $D2A9

MULBYT_NONZERO = $D2AD

MULBYT_BIT = $D2AE

MULBYT_SHIFT = $D2CB

MULBYT_DONE = $D2D9

;; Unpacks the number at X into FPA1, and sets the result's sign.
;;
;; In:   X = the packed number
;; Out:  FPA1 = it, RESSGN = the product of the signs, B = FPA0's exponent
CONUPK = $D2DA

;; Works out the exponent of a product or quotient: adds FPA1's exponent to FPA0's and sets the result's sign.
;; A result too small is zero, and the caller's work is skipped.
;;
;; In:   A = FPA1's exponent
;; Errors: ?OV ERROR when too big
MULDIV = $D2F3

;; Handles a result out of range: zero when FPA0 is negative, ?OV ERROR when it is positive.
MULDIV_SIGN = $D307

MULDIV_ZERO = $D30C

MULDIV_RANGE = $D30E

OVERR2 = $D312

;; Multiplies FPA0 by 10: times 4, plus itself, times 2.
;;
;; Errors: ?OV ERROR when too big
MUL10 = $D315

MUL10_DONE = $D327

;; 10 in packed floating point.
FTEN = $D328

;; Divides FPA0 by 10.
DIV10 = $D32D

;; Divides FPA1 by the packed number at X, which it unpacks into FPA0, as <FPDIV> does.
;;
;; In:   B = the result's sign, X = the divisor
DIVIDE = $D334

;; Divides the packed number at X by FPA0.
;;
;; In:   X = the dividend
FDIVX = $D33A

;; The / operator: divides FPA1 by FPA0, comparing and subtracting a bit at a time into FPA2.
;;
;; In:   B = FPA0's exponent
;; Out:  FPA0 = the quotient
;; Errors: ?/0 ERROR when FPA0 is zero, ?OV ERROR when the quotient is too big
FPDIV = $D33C

FPDIV_COMPARE = $D34F

FPDIV_BIT = $D368

FPDIV_TEST = $D377

FPDIV_SHIFT = $D37B

FPDIV_SUBTRACT = $D389

FPDIV_ROUND = $D3A3

FPDIV_DONE = $D3A7

;; Raises ?/0 ERROR: division by zero.
DV0ERR = $D3B1

;; Moves FPA2's mantissa into FPA0's.
MOVF2 = $D3B6

;; Unpacks the number at X into FPA0.
;;
;; In:   X = the packed number
;; Keeps: A
MOVFM = $D3BF

;; Packs FPA0 into <V45>.
MOVV45 = $D3D5

;; Packs FPA0 into <V40>.
MOVV40 = $D3DA

;; Packs FPA0 into the variable at <VARDES>.
MOVVAR = $D3DE

;; Packs FPA0 into five bytes at X: the exponent, then the mantissa with the sign in its top bit.
;;
;; In:   X = where
MOVMF = $D3E0

;; Copies FPA1 into FPA0.
;;
;; Out:  A = the sign
MOVFA = $D3F5

MOVFA_SIGN = $D3F7

;; Copies FPA0 into FPA1.
;;
;; Out:  A = the exponent, zero = set when FPA0 is zero
MOVAF = $D40A

;; Gives FPA0's sign.
;;
;; Out:  B = 0 when zero, 1 when positive, -1 when negative
SIGN = $D418

SIGN_FPA0 = $D41C

SIGN_B = $D41E

SIGN_DONE = $D424

;; Runs the SGN function: -1, 0 or 1 as the number is negative, zero or positive.
SGN = $D425

;; Makes B, a signed number, the value in FPA0.
;;
;; In:   B = the number
BTOFP = $D427

;; Makes the signed number in <FPA0>, its binary point after B less $80 bits, the value in FPA0.
;;
;; In:   B = the exponent
FLTD = $D42D

FLTD_EXP = $D431

;; Runs the ABS function: the number without its sign.
ABS = $D43E

;; Compares FPA0 with the packed number at X.
;;
;; In:   X = the number
;; Out:  B = 0 when equal, 1 when FPA0 is larger, -1 when smaller, zero = set when equal
FCOMP = $D441

FCOMP_SAME = $D44B

FCOMP_DIFFER = $D46E

;; Rounds FPA0 down to a 32-bit integer in its mantissa, two's complement when negative.
;;
;; Out:  FPA0..FPA0+3 = the integer
QINT = $D473

QINT_SHIFT = $D482

QINT_BITS = $D48F

;; Runs the INT function: the largest whole number not greater than the number.
INT = $D499

QINT_ZERO = $D4B4

INT_DONE = $D4BC

;; Reads a number from the program's text at <CHARAD>: digits with a point and an exponent, E then a sign and
;; digits, signed or not.
;;
;; In:   A = the first character, carry = set when it is a digit
;; Out:  FPA0 = the number
FIN = $D4BD

FIN_PLUS = $D4DB

FIN_NEXT = $D4DF

FIN_CHAR = $D4E3

FIN_EXP_MINUS = $D501

FIN_EXP_NEXT = $D503

FIN_EXP_END = $D507

FIN_POINT = $D50F

FIN_SCALE = $D513

FIN_DIVIDE = $D51D

FIN_MULTIPLY = $D526

FIN_SIGN = $D52D

FIN_DIGIT = $D534

;; Adds B, a signed number, to FPA0.
;;
;; In:   B = the number
FADDB = $D547

FIN_EXP_DIGIT = $D553

;; 99999999.9 in packed floating point.
FMAX9 = $D564

;; 999999999 in packed floating point.
FMAX10 = $D569

;; 1E9 in packed floating point.
FBILN = $D56E

;; Prints <MSGIN> and the line being run, after an error's or BREAK's message.
INPRT = $D573

;; Prints a number from 0 to 65535, such as a line number.
;;
;; In:   D = the number
LINPRT = $D57A

LINPRT_OUT = $D584

;; Turns FPA0 into the text PRINT shows, at <STRBUF>+3, as <FOUTU> does.
FOUT = $D587

;; Turns FPA0 into text: a space or a minus sign, then up to nine digits with a point where it falls, or a digit,
;; the point, the rest and an exponent E+nn or E-nn when the number is very large or small. Trailing zeros after
;; the point are left off.
;;
;; In:   U = where the text goes
;; Out:  X = <STRBUF>+3, the text, ended by a zero
FOUTU = $D58A

FOUT_SIGN = $D592

FOUT_SCALE = $D5AD

FOUT_LARGE = $D5AF

FOUT_SMALL = $D5B7

FOUT_DIVIDE = $D5C6

FOUT_DIGITS = $D5CD

FOUT_FORMAT = $D5E4

FOUT_TABLE = $D5F9

FOUT_DIGIT = $D5FE

FOUT_STORE = $D620

FOUT_NEXT = $D632

FOUT_TRIM = $D63A

FOUT_EXPONENT = $D646

FOUT_E = $D651

FOUT_TENS = $D659

FOUT_ZERO = $D666

FOUT_END = $D668

FOUT_DONE = $D66A

FOUT_EXIT = $D66D

;; 0.5 in packed floating point.
FHALF = $D66E

;; The powers of ten FOUT takes the digits out with, as 32-bit integers, their signs alternating: -10^8, 10^7,
;; -10^6, 10^5, -10^4, 10^3, -10^2, 10 and -1.
FPWRTB = $D673

;; Runs the SQR function: the square root, as the number raised to the power 1/2.
;;
;; Errors: ?FC ERROR for a negative number
SQR = $D697

;; Raises FPA1 to the power FPA0: the ^ operator.
XPOWER = $D6A0

XPOWER_BASE = $D6AE

XPOWER_LOG = $D6C9

;; Negates FPA0, unless it is zero.
NEGATE = $D6DE

;; 1/ln 2, which turns a power of e into a power of 2, in packed floating point.
FLOG2E = $D6E5

;; The series for 2^x between 0 and 1, for <POLY>: its degree, then eight coefficients, highest first.
EXPCOF = $D6EA

;; Runs the EXP function: e raised to a power, as 2 raised to the power over ln 2. The whole part of that becomes
;; the exponent, and a series gives 2 raised to the fraction.
;;
;; Errors: ?OV ERROR when the result is too big; too small is zero
EXP = $D713

EXP_RANGE = $D721

EXP_INT = $D724

NEGATE_DONE = $D742

;; Evaluates an odd polynomial at FPA0: x times a polynomial in x squared, with the coefficients at X.
;;
;; In:   X = the coefficients, as <POLY> takes them
ODDPOL = $D743

;; Multiplies FPA0 by the packed number at X, as <FMULX> does.
MULX = $D74F

;; Evaluates a polynomial at FPA0, with the coefficients at X, as <POLY> does.
POLYX = $D752

;; Evaluates a polynomial at FPA0 by Horner's rule: the coefficients at <COEFPT> are its degree, then the
;; coefficients from the highest power down, packed.
;;
;; Out:  FPA0 = the value
POLY = $D754

POLY_TERM = $D75F

;; Runs the RND function: RND(n) a whole number from 1 to n; RND(0) a fraction from 0 to 1; and RND(-n) a
;; fraction that starts the sequence again from -n.
;;
;; Each number comes from the last: the seed times a constant, plus a constant, its low 32 bits kept.
RND = $D772

RND_INT = $D78B

;; Makes the next random fraction, from 0 to 1, from the seed in <RVSEED>.
RND01 = $D78E

;; Makes a random fraction from the mantissa in FPA0, and keeps it as the seed.
RNDNEW = $D798

;; The random numbers' multiplier.
RNDMUL = $D7C7

;; Runs the COS function: the cosine of an angle in radians, as the sine of the angle plus pi/2.
COS = $D7CB

;; Runs the SIN function: the sine of an angle in radians. The angle is reduced to a fraction of a turn, folded
;; into a quarter turn, then a series of odd powers gives the sine.
SIN = $D7D1

SIN_NEGATE = $D7FF

SIN_QUARTER = $D802

SIN_SERIES = $D810

SIN_POLY = $D813

;; Runs the TAN function: the tangent of an angle in radians, its sine over its cosine. The cosine reuses the end of
;; <SIN>, with the quadrant the sine found.
;;
;; Errors: ?OV ERROR when the cosine is zero
TAN = $D816

TAN_DIVIDE = $D838

TAN_COS = $D83B

;; Half of pi in packed floating point.
FPIHLF = $D83F

;; 2 times pi in packed floating point.
FTWOPI = $D844

;; 0.25 in packed floating point.
FQTR = $D849

;; The sine's series in turns, for <ODDPOL>: its degree, then six coefficients, highest first.
SINCOF = $D84E

;; Two numbers nothing uses.
UNUSED = $D86D

;; Runs the ATN function: the arctangent, in radians. Beyond 1 it is pi/2 less the arctangent of the reciprocal, so
;; the series always works below 1.
ATN = $D877

ATN_RANGE = $D87F

ATN_SERIES = $D88C

ATN_SIGN = $D89D

ATN_NEGATE = $D8A2

ATN_DONE = $D8A5

;; The arctangent's series, for <ODDPOL>: its degree, then twelve coefficients, highest first.
ATNCOF = $D8A6

;; Sets PLAY's volume, tempo, octave and note length, and DRAW's angle, scale and starting point in the middle of the
;; screen, to their defaults, for RUN and the cold start.
XVEC18 = $D8E3

XVEC18_DONE = $D8FF

;; Runs CSAVEM, from <CSAVE>: CSAVEM "name",start,end,exec saves memory from start to end as a machine language file
;; that runs from exec.
;;
;; Errors: ?FC ERROR when end is below start
CSAVEM = $D900

XCSAVE_BLOCK = $D92B

XCSAVE_SIZE = $D93C

XCSAVE_WRITE = $D945

;; Reads a comma and an address, and leaves the address on the stack, under the return address.
COMADR = $D94A

;; Runs the FIX function: the number without its fraction, toward zero, where INT goes down.
FIX = $D956

FIX_INT = $D95B

FIX_NEGATIVE = $D95E

;; Runs EDIT: edits a program line one subcommand at a time, as Microsoft's BASICs do. A count may come before a
;; subcommand: n space moves right n characters, and n backspace left; nD deletes; nC changes; I inserts, X
;; inserts at the end, and H deletes the rest and inserts, until ENTER or ESC (or SHIFT-up arrow); nSc moves to the
;; nth c, and nKc deletes up to it; L shows the line and starts again at its start; A starts again from the line in
;; the program; ENTER and E keep the edited line, and Q leaves it as it was.
;;
;; Errors: ?UL ERROR when the line does not exist
EDIT = $D965

EDIT_LINE = $D96A

EDIT_START = $D97F

EDIT_COMMAND = $D98E

EDIT_COUNT = $D98F

EDIT_KEY = $D9A2

EDIT_L = $D9AF

EDIT_LIST = $D9B3

EDIT_ENTER_INSERT = $D9BC

EDIT_ENTER = $D9BE

EDIT_SAVE = $D9C4

EDIT_E = $D9CF

EDIT_OTHER = $D9DD

;; Runs EDIT's space, D, I, X, H, C, backspace, K and S subcommands; any other key does nothing.
;;
;; In:   A = the subcommand, B = its count, X = the cursor
EDIT_SPACE = $D9E1

;; Shows the rest of the line from the cursor, moving the cursor to its end.
EDIT_REST = $D9E6

EDIT_SHOW = $D9E8

EDIT_SHOW_DONE = $D9F4

EDIT_D = $D9F5

EDIT_DELETE = $D9F9

;; Removes the character at the cursor, moving the rest of the line left.
;;
;; In:   X = the cursor
EDIT_REMOVE = $DA03

EDIT_REMOVE_NEXT = $DA07

EDIT_I = $DA10

EDIT_EXTEND = $DA25

EDIT_INSERT = $DA27

EDIT_C = $DA41

EDIT_CHANGE = $DA45

EDIT_CHANGE_STORE = $DA50

EDIT_DONE = $DA57

EDIT_INSERT_CHAR = $DA58

EDIT_INSERT_ROOM = $DA60

EDIT_INSERT_END = $DA62

EDIT_INSERT_MOVE = $DA66

EDIT_BS = $DA78

EDIT_BACK = $DA7C

;; Moves the cursor left one character, unless it is at the line's start.
EDIT_LEFT = $DA82

EDIT_OUT = $DA8B

EDIT_K = $DA8E

EDIT_FIND = $DA97

EDIT_FIND_NEXT = $DA9D

EDIT_FIND_KILL = $DAAB

EDIT_FIND_CHECK = $DAAE

EDIT_FIND_DONE = $DAB7

;; Waits for a key for EDIT, ignoring keys above $7E and, but on the 200-E with its accented vowels, control keys other
;; than ENTER, ESC and backspace. SHIFT-up arrow is ESC.
;;
;; Out:  A = the key, carry = set for a character to store
EDTKEY = $DAB9

EDTKEY_CHECK = $DAC6

EDTKEY_DONE = $DAD4

;; Runs TRON: shows each line's number in brackets, or parentheses on the 200-E, as it runs.
TRON = $DAD9

;; Runs TROFF: stops TRON.
TROFF = $DADA

;; Runs the POS function: the column a device's output is at, 0 for the screen's left edge.
;;
;; In:   FPA0 = the device number
POS = $DADE

;; Runs the VARPTR function: the address of a variable's value, or of an array's start. The variable must already
;; exist, since making it would move the arrays.
;;
;; Errors: ?FC ERROR when the variable does not exist yet
VARPT = $DAF4

;; Runs MID$(s$,start,length)=t$: replaces part of a string variable with another string's characters, in place.
;; The variable keeps its length: no more of t$ goes in than length, or than the variable has from start.
;;
;; A string whose text is still in the program, as a literal assigned to it, is copied into string space first,
;; so the program is not changed.
;;
;; Errors: ?FC ERROR when start is 0 or past the string's end
MIDSTR = $DB0C

MIDSTR_COPY = $DB21

MIDSTR_START = $DB33

MIDSTR_LENGTH = $DB44

MIDSTR_FC = $DB5A

MIDSTR_ROOM = $DB5D

MIDSTR_PLACE = $DB64

MIDSTR_MOVE = $DB75

MIDSTR_DONE = $DB7C

;; Evaluates a string expression and frees its temporary string, ready to use.
;;
;; Out:  B = its length, X = its text
FRMSTR = $DB7E

;; Runs the STRING$(n,c) function: n copies of a character, given as its code or as a string's first character.
STRING = $DB84

STRING_FIRST = $DB9E

STRING_MAKE = $DBA1

STRING_FILL = $DBAC

STRING_DONE = $DBB1

;; Runs the INSTR([start,]s$,t$) function: where t$ first appears in s$ at or after start (1 by default), or 0
;; when it does not. An empty t$ is found at start, unless start is past s$'s end.
;;
;; Errors: ?FC ERROR when start is 0
INSTR = $DBB4

INSTR_SEARCH = $DBD2

INSTR_TRY = $DBF4

INSTR_COMPARE = $DC03

INSTR_FOUND = $DC0C

INSTR_NONE = $DC0F

INSTR_NEXT = $DC15

HEXOCT = $DC1B

HEXOCT_OCTAL_DIGIT = $DC30

HEXOCT_OCTAL = $DC3A

HEXOCT_OCTAL_CHECK = $DC3C

;; Returns the 16-bit number at <FPA0>+2 as the result, from 0 to 65535.
GIVINT = $DC3E

HEXOCT_HEX = $DC4F

HEXOCT_HEX_DIGIT = $DC5E

;; Shifts the value left a digit's bits and adds the digit.
;;
;; In:   A = the digit's character, B = its bits, X = the value
;; Errors: ?OV ERROR past 16 bits
HEXOCT_SHIFT = $DC64

XVEC19_DONE = $DC75

;; Raises ?ID ERROR in direct mode.
NODIRECT = $DC76

NODIRECT_ERROR = $DC7E

;; Runs DEF FN: DEF FNname(variable)=expression keeps where the expression is, and the variable, in the function's
;; variable, then skips the rest of the statement. DEF USR goes to <DEFUSR>.
;;
;; Errors: ?ID ERROR in direct mode
DEF = $DC81

;; Reads FN and a function's name, and finds or makes its variable: the name with bit 7 set in its first character,
;; so it is apart from the variables.
;;
;; Out:  X, V4B = the function's variable
FNNAME = $DCB1

FNNAME_NUMBER = $DCC1

;; Calls a function DEF FN made: evaluates its argument, gives the value to the function's variable, evaluates its
;; expression, then gives the variable back the value it had.
;;
;; Errors: ?UF ERROR when the function is not defined
FNCALL = $DCC4

FNCALL_DONE = $DCFF

;; Runs DEF USRn=address: sets where USRn calls, for n from 0 to 9.
DEFUSR = $DD00

;; Reads the digit after USR, 0 if there is none, and finds its address in the USR table at <USRADR>.
;;
;; The Dragon 32 reads the next character first, which is right for DEF USR, but a call is already at its digit and
;; loses it, a mistake: USR1(x) calls USR0, and a program has to write USR01(x).
;;
;; Out:  X = the address's place
USRSLOT = $DD0D

USRSLOT_NUMBER = $DD18

;; Calls USRn(argument): evaluates the argument and calls the machine language routine DEF USRn set, by returning
;; into it.
;;
;; Out:  A = the argument's type, as <VALTYP>; X = FPA0's exponent for a number, or a string's descriptor
USRCALL = $DD1D

USRCALL_DONE = $DD34

;; Reads = and a 16-bit address.
;;
;; Out:  X = the address
EQADR = $DD35

;; The IRQ handler: on the field sync interrupt, 50 times a second or 60 on the Tano, counts TIMER
;; up, and PLAY's and SOUND's timers down.
XIRQSV = $DD3D

XIRQSV_TEST = $DD40

XIRQSV_FIELD = $DD43

XIRQSV_TIMER = $DD46

;; Runs TIMER=n: sets the timer, which counts the video's fields, fiftieths of a second or sixtieths on the Tano.
TIMEQ = $DD51

;; Runs the TIMER function: the video's fields counted since it was set, from 0 to 65535.
TIMER = $DD59

;; Runs DEL n, DEL n-m and DEL n-: deletes a line, or the lines from n to m, or from n to the end. With no line n,
;; the deleting starts at the next line after it.
;;
;; Errors: ?FC ERROR with no line number
DEL = $DD61

DEL_END = $DD7D

DEL_FIRST = $DD81

DEL_NEXT = $DD84

DEL_MOVE = $DD90

;; Reads a line number, which must end the statement.
;;
;; Out:  BINVAL = the number
LINNUM = $DD9F

MOVPRG_BYTE = $DDA5

;; Moves the program down: the bytes from U up to the variables' start go to X, and the variables start after them.
;;
;; In:   U = the first byte to keep, X = where it goes
MOVPRG = $DDA9

MOVPRG_DONE = $DDB0

;; Runs LINE INPUT [#device,]["prompt";]v$: reads a whole line, commas and quotes and all, into a string variable.
;;
;; Errors: ?ID ERROR in direct mode
LINEINPUT = $DDB1

LINEINPUT_PROMPT = $DDC3

LINEINPUT_READ = $DDD2

LINEINPUT_VARIABLE = $DDD9

;; Reads a line number for RENUM.
;;
;; Out:  X, BINVAL = the number
RENUM_NUMBER = $DDED

;; Finds the first line to renumber, or the line with the number in X.
;;
;; Out:  X = the line, or the next line after the number
RENUM_OLD = $DDF3

RENUM_FIND = $DDF5

;; Runs RENUM [new][,[old][,step]]: renumbers the lines from old (the first line, by default) to the end, as new
;; (10), new + step (10), and so on, and every GOTO, GOSUB, THEN and ELSE that names them. A line a reference names
;; that does not exist is reported as UL, and the reference keeps its number.
;;
;; The references are first packed in place as five bytes, 1 and then the number with its zero bytes flagged, so
;; they can be found and changed whatever their length; at the end they are turned back into text.
;;
;; Errors: ?FC ERROR when step is 0, when new is not past every line that is not renumbered, or when a number
;; would pass 63999
RENUM = $DDFA

RENUM_OLDARG = $DE11

RENUM_STEPARG = $DE1E

RENUM_END = $DE2B

RENUM_START = $DE2E

;; Gives the lines from the first to renumber their new numbers, or with RENUM_CHECK only checks that every new
;; number is below 64000.
;;
;; Errors: ?FC ERROR past 63999
RENUM_CHECK = $DE58

RENUM_LINES = $DE59

RENUM_LINES_NEXT = $DE62

RENUM_LINES_LINK = $DE68

RENUM_FC = $DE74

;; Returns from the caller when X is at the program's end, the zero link after its last line.
;;
;; In:   X = a line
PRGEND = $DE77

PRGEND_DONE = $DE81

;; Goes through every packed reference once: 1, a line number not looked up yet, becomes 2 and the address of the
;; line it names, or 3 when there is no such line; 2 becomes 1 and the named line's number, which is its new number
;; by now.
RENUM_REFS = $DE82

RENUM_REFS_LINE = $DE86

RENUM_REFS_SKIP = $DE8A

RENUM_REFS_NEXT = $DE8C

RENUM_REFS_MISSING = $DE9D

RENUM_REFS_FIND = $DEA3

RENUM_REFS_LOW = $DEAA

RENUM_REFS_SEARCH = $DEB1

RENUM_REFS_STORE = $DEB8

RENUM_REFS_NEW = $DEC4

;; Packs each line number after GOTO, GOSUB, THEN and ELSE, and those in ON ... GOTO and GOSUB lists, as 1, the
;; number's high byte, 1 or 2 when it is zero, the low byte, and 1 or 2, moving the program to fit.
RENUM_PACK = $DECE

RENUM_PACK_LINE = $DED2

RENUM_PACK_START = $DED6

RENUM_PACK_SKIP = $DEDA

RENUM_PACK_AT = $DEDC

RENUM_PACK_NEXT = $DEDE

RENUM_PACK_CHECK = $DEE0

RENUM_PACK_NUMBER = $DF04

RENUM_PACK_ON = $DF08

RENUM_PACK_DIGITS = $DF0C

RENUM_PACK_BACK = $DF15

RENUM_PACK_ROOM = $DF32

RENUM_PACK_STORE = $DF46

RENUM_PACK_LOW = $DF58

RENUM_PACK_DONE = $DF62

;; Turns each packed reference back into its number's digits, moving the program to fit, and reports each
;; reference to a line that does not exist as UL number IN line.
RENUM_TEXT = $DF6C

RENUM_TEXT_LINE = $DF70

RENUM_TEXT_NEXT = $DF7B

RENUM_TEXT_CHECK = $DF7D

RENUM_TEXT_NUMBER = $DF9F

RENUM_TEXT_COPY = $DFAF

RENUM_TEXT_CLOSE = $DFBA

;; RENUM's message for a line that does not exist, ended by a zero.
RENUM_UL = $DFCA

;; The Dragon 64's MEM: the free memory as a number from 0 to 65535, where the Dragon 32's shows more than 32767 as
;; negative.
MEM64 = $DFCE

;; The Dragon 64's VARPTR, whose result comes here as D: a number from 0 to 65535.
GIVADR = $DFD0

;; The codes of the keys whose shifted codes follow no pattern, unshifted and then shifted.
CONTAB = $DFD9

;; The sign-on message, ended by a zero.
SIGNON = $DFF5

;; The ROM calls, at the Color Computer's addresses: each holds the address of a routine, so a program calls one
;; with `JSR [POLCAT]`, and its machine code can run on both computers. The 64K mode has them at $E000 instead.
;;
;; See: <KEYIN_ENTRY>, <PUTCHR>, <CASON_ENTRY>, <GETBLK>, <SNDBLK>, <GETJOY_ENTRY>, <WRLDR_ENTRY>
POLCAT = $E000

;; Inherit: <POLCAT>
CHROUT = $E002

;; Inherit: <POLCAT>
CSRDON = $E004

;; Inherit: <POLCAT>
BLKIN = $E006

;; Inherit: <POLCAT>
BLKOUT = $E008

;; Inherit: <POLCAT>
JOYIN = $E00A

;; Inherit: <POLCAT>
WRTLDR = $E00C

;; Runs the HEX$ function: a number from 0 to 65535 as hex digits, without leading zeros.
HEXDOL = $E00E

HEXDOL_DIGIT = $E016

HEXDOL_SHIFT = $E01B

HEXDOL_SHOW = $E030

HEXDOL_STORE = $E038

HEXDOL_NEXT = $E03C

;; Runs DLOAD and DLOADM: DLOAD["name"][,baud] loads a BASIC program in text from a host computer through the
;; serial port, as if its lines were typed; DLOADM["name"][,baud][,offset] loads a machine language file, as
;; CLOADM does. The baud is <SERSET>'s number for it, 0 to 6, and stays set. The Dragon 32 has no serial port, and
;; refuses any. On the others it always ends in ?IO ERROR: see <DLRECV>.
;;
;; The program arrives through console in, as device -3, a block at a time from <DLOPEN>.
;;
;; Errors: ?FC ERROR for a baud there is not, ?FM ERROR when the file is not of the kind asked for, ?NE ERROR when
;;         the host has no such file
DLOAD = $E049

DLOAD_KIND = $E04C

DLOAD_NAME = $E058

DLOAD_OPEN = $E070

DLOAD_FM = $E08B

;; Runs CLOADM, from <CLOAD>: a machine language file saved without gaps is read by <CLOADM_OFFSET>, and one saved
;; in blocks with gaps is read here, as <XCLOAD_TYPE> reads DLOADM's.
CLOADM = $E08E

;; Loads a machine language file through console in: records of a zero, a length and an address, then the bytes,
;; until one of $FF, an unused length and the address to run, which goes in <EXECJP>. Each address is offset by
;; the number after a comma, if there is one.
;;
;; In:   A = the file's type, B = its text flag
;; Errors: ?FM ERROR unless it is binary machine language; ?IO ERROR when a byte does not stay in RAM
XCLOAD_TYPE = $E0A9

XCLOAD_OFFSET = $E0BA

XCLOAD_RECORD = $E0BF

XCLOAD_BYTE = $E0D5

;; Reads a 16-bit word through console in, high byte first.
;;
;; Out:  D = the word
BINWORD = $E0E3

BINBYTE_SWAP = $E0E5

BINBYTE_DONE = $E0E9

;; Reads a byte through console in.
;;
;; Out:  A = the byte
;; Errors: ?IO ERROR at the file's end
BINBYTE = $E0EA

BINBYTE_IO = $E0F1

;; Asks the host for the file named in <CFNBUF> and reads its first block.
;;
;; Out:  A = the file's type, B = its text flag
;; Errors: ?NE ERROR when the host has no such file, but <DLFILE> ends in ?IO ERROR first
DLOPEN = $E0F4

DLOPEN_NE = $E101

;; Reads the next block of the file into the cassette buffer, for console in.
DLNEXT = $E106

;; Reads a block of the file into the cassette buffer, and sets the buffer's count and pointer for console in.
;;
;; In:   U = the block's number
DLBLOCK = $E108

;; Asks the host for a file: sends $8A, which the host echoes, then the name and a checksum, which the host
;; acknowledges with $C8, then reads the file's type and text flag and their checksum. Each step is tried again
;; when it fails, up to five times.
;;
;; Out:  A = the file's type, $FF when there is no such file; B = its text flag
;; Errors: ?IO ERROR after five failures
DLFILE = $E115

DLFILE_RETRY = $E11C

DLFILE_ASK = $E11E

DLFILE_NAME = $E127

;; Counts a failed try; after five, tells the host to stop with $BC.
;;
;; In:   Y = the transfer's frame
;; Errors: ?IO ERROR after five failures
DLRETRY = $E149

;; Sends a byte and waits for the host to echo it.
;;
;; In:   A = the byte
;; Out:  zero = set when the echo matches
DLSEND = $E159

DLSEND_DONE = $E161

;; Sends the checksum and waits for the host's $C8.
;;
;; Out:  zero = set when it came
DLSUM = $E163

DLSUM_DONE = $E16B

;; Reads the host's checksum and checks it against the bytes read.
;;
;; Out:  A = zero, and zero = set, when they agree
DLCHECK = $E16C

;; Reads a byte, adding it to the checksum.
;;
;; The code takes a clear zero flag as a timeout, but <SERIN> has none, and leaves the flags as they were on entry. So
;; <DLREAD>, which reads a block's bytes with the flag clear, always finds one.
;;
;; Out:  A = the byte, zero = as it was on entry
DLRECV = $E173

;; Reads a 128-byte block of the file: sends $97, which the host echoes, then the block's number as two 7-bit bytes
;; and a checksum, then reads the count of the block's bytes the file uses, the 128 bytes and their checksum. Each
;; step is tried again when it fails, up to five times.
;;
;; In:   U = the block's number, X = where it goes
;; Out:  A = the bytes of it the file uses
;; Errors: ?IO ERROR after five failures
DLREAD = $E17E

DLREAD_RETRY = $E18B

DLREAD_ASK = $E18D

DLREAD_BYTE = $E1A9

;; Sends a byte, starting a new checksum, then reads the answer.
;;
;; In:   A = the byte
DLXFER = $E1BA

;; Sends a byte to the serial port, and works it into the checksum at 1,Y.
RSOUTSUM = $E1C1

;; Sends a byte to the serial port.
;;
;; In:   A = the byte
RSOUT = $E1C9

;; PRINT USING's ! field: the string's first character.
USING_ONE = $E1CC

;; Prints a string item in a field of VD9 characters: its first characters, padded with spaces.
;;
;; In:   B = the format's characters left, before this field's last
USING_STRING = $E1D0

USING_PAD = $E1F4

;; PRINT USING's %spaces% field: as many characters as the field is wide, the two % signs included. A % without
;; its closing % is printed as itself.
USING_SPACES = $E1FE

USING_SPACES_NEXT = $E206

USING_SPACES_NONE = $E217

;; Prints a format character that is not part of a field.
USING_LITERAL = $E21D

;; Runs PRINT USING format$;items: prints each item in the next field of the format, and the format's other
;; characters as they are, starting the format again when it runs out and items are left. The fields are:
;;
;; - ! the first character of a string, and %spaces% as many characters as it is wide;
;; - # for each digit, with . for the point and , anywhere left of it for commas every three digits;
;; - ** before the digits to fill with asterisks, $$ for a dollar sign just left of the digits, and **$ for both;
;; - + before or after the digits for the number's sign, - after them for a sign only when negative;
;; - ^^^^ after the digits for an exponent.
;;
;; A number too wide for its field is printed with % before it. <VDA> holds the field's flags: bit 6 commas, bit 5
;; asterisks, bit 4 a dollar sign, bit 3 a + for a positive number, bit 2 the sign after the digits, bit 0 an
;; exponent. <VD9> counts the places before the point, and <VD8> the point and those after it.
;;
;; Errors: ?FC ERROR for an empty format, one with no field and items left, or a field of more than 16 places, the
;; point included
USING = $E225

USING_AGAIN = $E236

USING_FORMAT = $E23C

USING_FC = $E242

USING_TEXT = $E245

USING_FIELD = $E247

USING_CHAR = $E249

USING_END = $E260

USING_LINE = $E266

USING_FREE = $E26B

USING_PLUSSIGN = $E270

USING_OTHER = $E27D

USING_PAIR = $E289

USING_DOLLAR = $E2A8

USING_SECOND = $E2AE

USING_NUMBER = $E2B2

USING_LEFT = $E2B4

USING_POINT = $E2CF

USING_RIGHT = $E2DD

USING_EXP = $E2E8

USING_SIGN = $E302

USING_TRAIL = $E31D

USING_ITEM = $E324

USING_NEXT = $E341

USING_SEMI = $E352

USING_RESUME = $E354

;; Prints a + that turned out not to start a number's field.
USING_PLUS = $E366

USING_PLUS_DONE = $E371

;; Formats FPA0 for a PRINT USING number field, as <VDA>, <VD9> and <VD8> describe it, in the string buffer from
;; <STRBUF>+4: the sign or a space, then the digits with the point, commas, dollar sign, fill and exponent the
;; field asks for. A number too wide for the field, or of a billion or more without an exponent, gets % before it.
;;
;; Out:  X = the text, from <STRBUF>+3 or after
PUFOUT = $E373

PUFOUT_SIGN = $E380

PUFOUT_STORE = $E388

PUFOUT_END = $E39F

PUFOUT_OVER = $E3A3

PUFOUT_FIXED = $E3B1

PUFOUT_SCALED = $E3BA

PUFOUT_RIGHT = $E3DE

PUFOUT_FINISH = $E3E2

PUFOUT_TRIM = $E3EE

PUFOUT_LEAD = $E3F3

PUFOUT_SIGNS = $E40A

PUFOUT_PUTBACK = $E424

PUFOUT_TOOWIDE = $E42C

PUFOUT_DONE = $E437

;; Checks for a decimal digit.
;;
;; In:   A = the character
;; Out:  carry = clear for a digit
DIGCHK = $E438

DIGCHK_DONE = $E440

PUFOUT_SMALL = $E441

PUFOUT_SMALL_ADD = $E446

PUFOUT_SMALL_SHIFT = $E44B

PUFOUT_SMALL_DIV = $E44D

PUFOUT_SMALL_DIGITS = $E459

ZEROS_ONE = $E470

;; Puts zeros in the buffer.
;;
;; In:   A = how many, U = where
ZEROS = $E478

PUFOUT_TINY = $E47C

PUFOUT_DIGITS = $E48D

PUFOUT_DIGITS_RIGHT = $E496

;; Formats an exponent field: the digits scaled to fill the places, then E, the exponent's sign and two digits.
PUFOUT_EXP = $E49B

PUFOUT_EXP_PLACES = $E4A4

PUFOUT_EXP_ADD = $E4A9

PUFOUT_EXP_SIGN = $E4B7

PUFOUT_EXP_DIV = $E4BE

PUFOUT_EXP_POINT = $E4CA

PUFOUT_EXP_LEFT = $E4CF

PUFOUT_EXP_VALUE = $E4E8

PUFOUT_EXP_SHOW = $E4F5

PUFOUT_EXP_DIGITS = $E4FD

PUFOUT_EXP_TENS = $E505

;; Fills the field's leading zeros with spaces, or with asterisks for **, and puts the dollar sign and a sign before
;; the digits.
;;
;; Out:  A = nonzero when the sign goes after the digits, B = the sign or the fill
PUFILL = $E513

PUFILL_START = $E52C

PUFILL_NEXT = $E52E

PUFILL_ZERO = $E544

PUFILL_DOLLAR = $E548

PUFILL_SIGN = $E552

PUFILL_DONE = $E55A

;; Scales FPA0 to nine digits before its point, between 99999999.9 and 999999999, counting the powers of ten in
;; <V47>.
PUSCALE = $E55B

PUSCALE_BIG = $E55E

PUSCALE_DIV = $E572

PUSCALE_HIGH = $E577

PUSCALE_LOW = $E57F

PUSCALE_DONE = $E58E

;; Rounds FPA0 to a whole number and puts its nine digits in the buffer, with the point and commas as <PUPOINT>
;; counts them, as <FOUT> does.
;;
;; In:   U = where
PUDIGS = $E590

PUDIGS_NEXT = $E59F

PUDIGS_ADD = $E5A1

PUDIGS_DIGIT = $E5C3

;; Counts a digit toward the point, putting the point there, and a comma every three digits when there are commas.
PUPOINT = $E5D7

;; Puts the point in the buffer, keeping where it is in <VARPTR>.
PUPOINT_HERE = $E5DB

PUPOINT_COMMA = $E5E4

PUPOINT_DONE = $E5F0

;; Starts the counts for <PUPOINT>: the digits before the point, and when there are commas, where the first comma
;; goes.
PUCOUNT = $E5F1

PUCOUNT_MOD = $E5F8

PUCOUNT_DONE = $E608

PUZEROS_ONE = $E609

;; Puts zeros in the buffer, counting them toward the point as <PUPOINT> does.
;;
;; In:   A = how many
PUZEROS = $E60F

PUZEROS_DONE = $E61C

;; Finds the routine that turns a point into its byte and pixel mask for the current PMODE.
;;
;; Out:  U = the routine
PIXRTN = $E61D

;; Finds the byte and pixel mask of the point <HORBEG>, <VERBEG> on the graphics page.
;;
;; Out:  X = the byte, A = the pixel's bits
PIXADR = $E626

;; The routines <PIXADR> uses, for each PMODE: the two-color modes 0, 2 and 4 have eight pixels a byte, the
;; four-color modes 1 and 3 four.
PIXTAB = $E62A

;; Finds a point's byte and mask in a two-color mode.
;;
;; Out:  X = the byte, A = the pixel's bit
PIXADR2 = $E634

;; Finds a point's byte and mask in a four-color mode.
;;
;; Out:  X = the byte, A = the pixel's two bits
PIXADR4 = $E650

;; The pixels' bits in a byte, left to right, in the two-color modes and in the four-color modes.
PIXMASK2 = $E66B

PIXMASK4 = $E673

;; Moves a pixel's byte down a row.
;;
;; In:   X = the byte
PIXDOWN = $E677

;; Moves a pixel right one, in a two-color mode.
;;
;; In:   X = the byte, A = the pixel's bit
PIXRIGHT2 = $E67B

PIXRIGHT2_BYTE = $E67F

PIXRIGHT2_DONE = $E681

;; Moves a pixel right one, in a four-color mode.
;;
;; In:   X = the byte, A = the pixel's bits
PIXRIGHT4 = $E682

;; Reads a point, x and then a comma and y, as screen coordinates, limited to 255 and 191.
;;
;; In:   Y = where it goes: <HORBEG>, or <HOREND> through <GETXY_LIMIT>
GETXY = $E68A

GETXY_LIMIT = $E691

GETXY_HORIZONTAL = $E697

GETXY_STORE = $E6A5

;; Reads a point, as <GETXY> does, then scales it for the PMODE.
GETXYS = $E6A8

;; Scales the point <HORBEG>, <VERBEG> from screen coordinates, 256 by 192, to the PMODE's pixels: half as many
;; rows in PMODEs 0 and 1, half as many columns in PMODEs 0 to 3.
GRSCALE = $E6AB

;; Scales the point at U, as <GRSCALE> does.
GRSCALE_AT = $E6AE

GRSCALE_HORIZONTAL = $E6BA

GRSCALE_DONE = $E6C6

;; Runs the PPOINT(x,y) function: the color of a point on the graphics page, 0 to 8.
PPOINT = $E6C7

PPOINT_FOUR = $E6D7

PPOINT_COLOR = $E6DF

PPOINT_DONE = $E6E4

PPOINT_TWO = $E6E9

;; Runs PSET(x,y[,c]): sets a point to the foreground color, or to c.
PSET = $E6EF

;; Runs PRESET(x,y): sets a point to the background color.
PRESET = $E6F3

PSET_FLAG = $E6F4

;; Sets a pixel to the working color <ALLCOL>, noting in <CHGFLG> when that changed it.
;;
;; In:   X = the byte, A = the pixel's bits
PIXSET = $E705

;; Reads LINE's points, (x1,y1)-(x2,y2), into <HORBEG> and <HOREND>; with -(x2,y2) the line starts at the last
;; one's end, <HORDEF>.
;;
;; In:   A = the character after LINE
LINEXY = $E71D

LINEXY_END = $E72C

;; Reads a point in parentheses into <HORBEG>.
PARXY = $E740

PARXY_DONE = $E746

;; Runs LINE (x1,y1)-(x2,y2),PSET|PRESET[,B|,BF]: draws a line, or with B a box, or with BF a filled box, in the
;; foreground color for PSET or the background for PRESET. LINE INPUT goes to <LINEINPUT>.
LINE = $E749

LINE_POINTS = $E75C

LINE_PRESET = $E777

;; Scales LINE's two points for the PMODE.
LINESCALE = $E7AE

LINE_FILL = $E7B7

LINE_FILL_UP = $E7BE

LINE_FILL_ROW = $E7C0

LINE_FILL_NEXT = $E7C2

LINE_FILL_DONE = $E7D1

;; Draws a horizontal line from <HORBEG> to <HOREND> at <VERBEG>.
HLINE = $E7D2

HLINE_START = $E7DF

;; Sets pixels in a line, moving with the routine in U after each.
;;
;; In:   X, A = the first pixel, Y = how many, U = the routine that moves along
PLOTLINE = $E7EC

VLINE_DROP = $E7FA

;; Draws a vertical line from <VERBEG> to <VEREND> at <HORBEG>.
VLINE = $E7FC

VLINE_START = $E809

;; The routines that move a pixel right one, for each PMODE.
RIGHTTAB = $E818

;; Finds the routine that moves a pixel right one in the current PMODE.
;;
;; Out:  U = the routine
RIGHTRTN = $E822

;; Finds the routine that moves a pixel down a row.
;;
;; Out:  U = the routine
DOWNRTN = $E82B

;; Draws a line from <HORBEG>, <VERBEG> to <HOREND>, <VEREND> by stepping along the longer axis, and along the
;; shorter one whenever the error built up passes the longer one's length.
DLINE = $E82F

DLINE_X = $E840

DLINE_MAJOR = $E84F

DLINE_START = $E85A

DLINE_ERROR = $E86B

DLINE_POINT = $E870

DLINE_DONE = $E890

;; Steps <HORBEG> right one.
INCX = $E894

;; Steps <VERBEG> down one.
INCY = $E89B

;; Steps <HORBEG> left one.
DECX = $E8A2

;; Steps <VERBEG> up one.
DECY = $E8A9

;; Sets <VD3>, <VD5> to the graphics page's last point, 255,191, scaled for the PMODE.
GRLIMIT = $E8B0

;; Runs PCLS[c]: clears the graphics page to a color, or to the background color.
PCLS = $E8C0

PCLS_FILL = $E8C4

PCLS_BYTE = $E8C9

PCLS_BACK = $E8D0

;; Runs COLOR [foreground][,background]: sets the colors graphics draw in.
COLOR = $E8D4

COLOR_BACK = $E8E0

COLOR_DONE = $E8E7

;; Reads a color, 0 to 8, as the bits a pixel holds for it in the current PMODE.
;;
;; Out:  B = the pixel's bits in its lowest two, A = 8 for colors 5 to 8, the second color set
;; Errors: ?FC ERROR above 8
GETCOLOR = $E8E8

;; Turns a color, 0 to 8, into the bits a pixel holds for it, as <GETCOLOR> does.
CHKCOLOR = $E8EB

CHKCOLOR_MODE = $E8FA

CHKCOLOR_ALL = $E904

CHKCOLOR_FOUR = $E906

CHKCOLOR_DONE = $E907

CHKCOLOR_TWO = $E909

;; Sets the working color for PSET and PRESET, and reads a color after the point when there is one.
PSETCOLOR = $E90F

PSETCOLOR_DONE = $E926

;; Sets the working color: the foreground for PSET, the background for PRESET, as <SETFLG> says.
SETWORK = $E928

;; Sets the working color.
;;
;; In:   B = the pixel's bits
SETWORK_COLOR = $E930

;; Shows the graphics page, or with zero set the text screen.
SETSCREEN = $E938

;; Shows the text screen: the SAM's text mode and the page at <VIDRAM>, and the VDG's text mode.
TEXTSCREEN = $E93A

;; Shows the graphics page: the VDG's mode for the PMODE and the color set, and the SAM's mode and page.
GRAPHSCREEN = $E95D

GRAPHSCREEN_MODE = $E985

;; Sets the SAM's video mode bits, V0 to V2.
;;
;; In:   A = the mode
SAMMODE = $E989

;; Sets a run of the SAM's bits from the low bits of A.
;;
;; In:   B = how many, X = the first's clear address
SAMBITS = $E98E

SAMBITS_CLEAR = $E995

SAMBITS_NEXT = $E997

;; Sets the SAM's display offset bits, F0 to F6.
;;
;; In:   A = the page's address over 512
SAMOFFSET = $E99D

;; Sets the VDG's color set from <CSSVAL>.
SETCSS = $E9A4

;; Runs PMODE [mode][,page]: sets the graphics mode, 0 to 4, and the page it starts at. A mode sets the colors to
;; their defaults and starts at the first page.
;;
;; Errors: ?FC ERROR for a mode above 4, page 0, or a page that runs into the program
PMOD = $E9AF

PMOD_SET = $E9BC

PMODE_PAGE = $E9DE

PMODE_DONE = $E9FA

PMODE_FC = $E9FB

;; Runs SCREEN [screen][,set]: shows the text screen for 0 or the graphics page otherwise, in the first color set
;; for 0 or the second otherwise.
SCREEN = $E9FE

SCREEN_CSS = $EA0D

SCREEN_SET = $EA15

;; Runs PCLEAR n: keeps n 1.5K graphics pages, 1 to 8, below the program, moving the program up or down to fit and
;; clearing the variables. A program goes on after PCLEAR from where it has moved to.
;;
;; Errors: ?FC ERROR for 0 or more than 8, fewer pages than PMODE uses, or not enough memory
PCLEAR = $EA19

PCLEAR_MOVE = $EA4F

PCLEAR_UP = $EA58

PCLEAR_DONE = $EA66

PCLEAR_DOWN = $EA6F

PCLEAR_DOWN_BYTE = $EA76

;; Sets up graphics at power on: four pages from $0600, the program after them at $1E01, PMODE 0 on the first page.
GRINIT = $EA81

GRINIT_PAGES = $EA87

;; Each PMODE's bytes a row, and its page's size in 256-byte pages.
PMODETAB = $EAA1

;; Finds how far <VEREND> is from <VERBEG>.
;;
;; Out:  D = the distance, carry = set when VEREND is above
DIFFY = $EAAB

DIFF_SIGN = $EAAF

;; Finds how far <HOREND> is from <HORBEG>.
;;
;; Out:  D = the distance, carry = set when HOREND is to the left
DIFFX = $EAB8

;; Runs PCOPY page TO page: copies one 1.5K graphics page onto another.
;;
;; Errors: as <PAGEADR>'s
PCOPY = $EABE

PCOPY_WORD = $EAD1

;; Reads a graphics page's number and finds its address.
;;
;; The Dragon 32 compares the page's number with the high byte of the program's address, a mistake for the page's
;; address, so it lets through pages that are in the program.
;;
;; Out:  D = the page's address
;; Errors: ?FC ERROR for page 0, or for a page that starts in the program
PAGEADR = $EADA

PAGEADR_DONE = $EAEC

PAGEADR_FC = $EAED

;; Runs GET (x1,y1)-(x2,y2),array[,G]: copies a rectangle of the graphics page into a numeric array, whose bytes
;; hold it. Without G, the rectangle is taken in whole bytes; with G, a pixel at a time.
GET = $EAF0

;; Runs PUT (x1,y1)-(x2,y2),array[,action]: copies a rectangle GET saved onto the graphics page. Without an action
;; it goes in whole bytes; with PSET, PRESET, AND, OR or NOT, a pixel at a time, as the action says.
;;
;; Errors: ?FC ERROR for an array too small or not numeric
PUT = $EAF3

GETPUT = $EAF5

GETPUT_HOOKED = $EAFA

GETPUT_POINTS = $EB00

GETPUT_ACTION = $EB35

GETPUT_ACTION_NEXT = $EB3A

GETPUT_ACTION_FOUND = $EB49

GETPUT_BYTES = $EB52

GETPUT_ALIGN = $EB5B

GETPUT_SIZE = $EB65

GETPUT_WIDTH = $EB6E

GETPUT_HEIGHT = $EB79

GETPUT_SCALE = $EB86

GETPUT_ROW = $EBA3

GETPUT_BYTE = $EBA7

GETPUT_BYTE_NEXT = $EBB1

GETPUT_DONE = $EBBD

;; Moves to the array's next byte.
;;
;; Out:  U = the byte
;; Errors: ?FC ERROR past the array's end
ARYNEXT = $EBBE

ARYNEXT_FC = $EBC9

GETPUT_GETBYTE = $EBCC

;; PUT's actions: the routines for a pixel off and on in the array, then the action's token.
PUTTAB = $EBD4

GETPUT_PIXELS = $EBED

GETPUT_CLEAR = $EBF8

GETPUT_FIRST = $EBFF

GETPUT_START = $EC09

GETPUT_PIXROW = $EC0E

GETPUT_PIXEL = $EC12

GETPUT_PIXEL_BIT = $EC1F

GETPUT_PIXEL_OFF = $EC2B

;; Clears the pixel, for PUT.
PUTOFF = $EC2F

;; Sets the pixel, for PUT.
PUTON = $EC36

;; Inverts the pixel, for PUT's NOT.
PUTNOT = $EC3C

GETPUT_GETPIXEL = $EC42

GETPUT_PIXEL_NEXT = $EC4C

;; Finds the array a name after GET or PUT names.
;;
;; Out:  X = the array's header, after its name
;; Errors: ?FC ERROR when there is no such array
ARYFIND = $EC67

ARYFIND_NEXT = $EC72

ARYFIND_FOUND = $EC83

PAINT_DONE = $EC86

;; Runs PAINT (x,y)[,color[,border]]: fills the area around a point, up to pixels of the border color (the paint
;; color by default), a row at a time. The rows still to fill above and below go on the stack, each as its
;; direction, row, start and length.
PAINT = $EC87

PAINT_POINT = $EC8D

PAINT_BORDER = $ECA5

PAINT_STACK = $ECCC

PAINT_NEXT = $ECCF

PAINT_POP = $ECD6

PAINT_UP = $ECEF

PAINT_ROW = $ECF3

PAINT_RIGHT = $ED04

PAINT_PUSH = $ED07

PAINT_REST = $ED09

PAINT_REST_NEXT = $ED0B

PAINT_REST_GAP = $ED1E

PAINT_REST_END = $ED27

PAINT_REST_DONE = $ED39

;; Pushes a row to fill in the other direction: from <HORBEG>, X long.
PNTBACK = $ED3C

PNTSAVE = $ED47

;; Pushes a row to fill in the same direction: from <HOREND>, X long.
PNTPUSH = $ED55

;; Marks where a row's fill starts.
PNTMARK = $ED61

;; Fills right after filling left, and counts the whole row.
;;
;; In:   D = the pixels filled left
;; Out:  X = the row's length, D = the pixels filled right, plus one
PNTWIDE = $ED66

;; Fills left from <HORBEG> up to the border or the page's edge.
;;
;; Out:  D, X = the pixels filled, zero = set when none
PNTLEFT = $ED7A

;; Fills right from the pixel after <HORBEG>, as <PNTLEFT> does.
PNTRIGHT = $ED83

PNTSCAN = $ED89

PNTSCAN_NEXT = $ED8D

PNTSCAN_BORDER = $EDA4

PNTSCAN_DONE = $EDA6

;; Checks whether the pixel at <HORBEG>, <VERBEG> is the border's color.
;;
;; Out:  X, A = the pixel, zero = set when it is the border
PNTBORDER = $EDAD

;; Runs PLAY string: plays the notes and rests a string of commands spells out, through the DAC. The commands are
;; O octave (1-5), V volume (0-31), L note length (1-255, a quarter note 4, with dots for half as long again),
;; T tempo (1-255), P pause, N note number (1-12) or the letters A to G with # or + for sharp and - for flat,
;; and Xstring$; to play another string. A value may be +, -, > (doubled), < (halved) or =variable; instead of a
;; number. Each note plays until the IRQ handler's PLAY timer runs out (<PLAYIRQ>).
;;
;; Errors: ?FC ERROR for a value out of range or a command it does not know
PLAY = $EDBD

PLAY_STRING = $EDCD

PLAY_POP = $EDD2

PLAY_START = $EDD4

PLAY_NEXT = $EDDE

;; Runs one PLAY command.
;;
;; In:   A = the command's letter
PLAYCMD = $EDF7

PLAYCMD_V = $EE08

PLAYCMD_L = $EE26

PLAYCMD_DOTS = $EE35

;; Counts a dot after a note or a length.
;;
;; Out:  carry = set when there was none
PLAYDOT = $EE3A

PLAYDOT_NONE = $EE48

PLAYDOT_ONE = $EE4A

PLAYCMD_T = $EE4D

PLAYCMD_VALUE = $EE5B

PLAYCMD_P = $EE5E

PLAYCMD_FC = $EE68

PLAYCMD_PAUSE = $EE6B

;; Plays a silent note.
;;
;; In:   B = its length
PLAYREST = $EE82

PLAYCMD_N = $EE86

PLAYCMD_NOTE = $EE8D

PLAYCMD_NUMBER = $EE95

PLAYCMD_LETTER = $EE9A

PLAYCMD_SHARP = $EEB0

PLAYCMD_FLAT = $EEB3

PLAYCMD_NATURAL = $EEBA

;; Plays a note in the octave <OCTAVE>, for <NOTELN> at <TEMPO>.
;;
;; In:   B = the note, 1 to 12 from C
;; Errors: ?FC ERROR for any other note
PLAYNOTE = $EEBD

;; Plays a tone until the PLAY timer runs out: the IRQ handler then returns from here to the caller.
;;
;; In:   B = the length, 0,S = the note, from 0
PLAYTONE = $EEC6

PLAYTONE_LOW = $EEE4

PLAYLOW_MID = $EEF2

PLAYLOW_LEVEL = $EEF5

PLAYLOW_WAIT = $EEFA

PLAYTONE_HIGH = $EEFF

PLAYTONE_HIGH_CYCLE = $EF0D

PLAYHIGH_MID = $EF1B

PLAYHIGH_LEVEL = $EF1E

PLAYHIGH_WAIT = $EF23

;; Finds the PLAY timer's start: 255, or half again for each dot.
;;
;; Out:  D = the time
PLAYTIME = $EF27

PLAYTIME_DONE = $EF32

;; Gets the next character of a PLAY or DRAW string, skipping spaces.
;;
;; Out:  A = the character
;; Errors: ?FC ERROR at the string's end
PLAYCHR = $EF33

PLAYCHR_NEXT = $EF35

;; Reads a command's value: + or - for one more or less, > for twice, < for half, =variable; or a number.
;;
;; In:   B = the value now
;; Out:  B = the new value
;; Errors: ?FC ERROR for a value past 255, or for - or < from 0
PLAYVAL = $EF47

;; Reads a number, 0 to 255, or =variable;.
;;
;; In:   A = its first character
;; Out:  B = the number
PLAYNUM = $EF59

PLAYNUM_DIGIT = $EF63

;; Puts the last character back, to be read again.
PLAYBACK = $EF7D

PLAYVAL_FC = $EF86

PLAYVAL_PLUS = $EF89

PLAYVAL_DONE = $EF8C

PLAYVAL_MINUS = $EF8D

PLAYVAL_HALF = $EF92

PLAYVAL_DOUBLE = $EF97

PLAYVAL_VAR = $EF9C

;; Runs PLAY's Xstring$;: plays another string, then comes back.
PLAYSUB = $EFA5

;; Evaluates the variable named in a PLAY or DRAW string, up to its semicolon.
;;
;; Errors: ?FC ERROR unless a letter starts it
PLAYVAR = $EFB6

PLAYVAR_NAME = $EFC2

;; PLAY's part of the IRQ handler: counts the note's timer down, and when it runs out stops the note by returning
;; from <PLAYTONE> to its caller. With no note playing, SOUND's timer is counted instead.
PLAYIRQ = $EFD9

PLAYIRQ_DONE = $EFF5

;; The notes A to G, as numbers from C.
NOTETAB = $EFF6

;; The delays of a cycle's quarters for octaves 1 and 2, twelve notes each from C.
PLAYLOW = $EFFD

;; The delays for octaves 3 to 5.
PLAYHIGH = $F02D

;; Runs DRAW string: draws lines a string of commands spells out, from the last point drawn.
DRAW = $F051

DRAW_STRING = $F061

;; Reads the character after a command and a number from it, as <PLAYNUM> does.
PLAYARG = $F066

DRAW_POP = $F06C

DRAW_START = $F06E

DRAW_NEXT = $F078

DRAW_B = $F08F

DRAW_OTHER = $F097

DRAW_COMMAND = $F0BC

DRAW_FC = $F0E7

DRAW_C = $F0EA

DRAW_DONE = $F0F2

DRAW_A = $F0F4

DRAW_S = $F0FC

DRAW_H = $F104

DRAW_F = $F108

DRAW_E = $F10D

DRAW_G = $F116

DRAW_R = $F11D

DRAW_ACROSS = $F11E

DRAW_L = $F122

DRAW_D = $F127

DRAW_U = $F12A

DRAW_UPRIGHT = $F12D

DRAW_X = $F133

;; Scales a distance by <SCALE> in quarters, 0 being unscaled.
;;
;; In:   X = the distance
;; Out:  D = it scaled
DRAWSCALE = $F144

DRAWSCALE_MULTIPLY = $F151

;; Negates D.
NEGD = $F15E

;; Negates B into D, with A clear, or finishes negating D.
NEGB16 = $F15F

NEGD_DONE = $F162

DRAWSCALE_NONE = $F163

;; Draws by a distance from the last point, scaled by <SCALE> and turned by <ANGLE>.
;;
;; In:   D = the distance across, X = down
DRAWBY = $F166

DRAWBY_TURN = $F177

DRAWBY_ADD = $F183

DRAWBY_Y = $F18D

;; Draws a line from the last point to U, X, kept on the screen, unless B came before; it becomes the last point,
;; unless N came before.
DRAWTO = $F197

DRAWTO_Y = $F1A0

DRAWTO_LINE = $F1A8

DRAWTO_DRAW = $F1BC

DRAWTO_DONE = $F1C6

;; DRAW's M x,y: a line to the point, or by the distances when x has a sign.
DRAW_M = $F1CD

DRAW_M_RELATIVE = $F1F1

;; Reads a number with an optional sign, for DRAW's M.
;;
;; Out:  D = the number
DRAWNUM = $F1F6

DRAWNUM_SIGN = $F1F9

DRAWNUM_PLUS = $F204

DRAWNUM_READ = $F205

DRAWNUM_DONE = $F213

;; The cosines and sines of each 64th of a turn through an eighth, as 16-bit fractions plus 1, so that 0 is 1.
CIRCTAB = $F214

;; Runs CIRCLE (x,y),r[,color[,ratio[,start[,end]]]]: draws a circle, an ellipse whose height is ratio times its
;; width, or an arc of either from start to end, as fractions of a turn clockwise from the right. It draws lines
;; between points a 64th of a turn apart.
;;
;; Errors: ?FC ERROR when the ratio makes it too tall
CIRCLE = $F238

CIRCLE_CENTER = $F23E

CIRCLE_RATIO = $F27A

CIRCLE_ARC = $F284

CIRCLE_POINT = $F298

CIRCLE_STEP = $F2AC

CIRCLE_OFFSETS = $F2CC

CIRCLE_RIGHT = $F2F6

CIRCLE_RIGHT_EDGE = $F301

CIRCLE_X = $F303

CIRCLE_DOWN = $F315

CIRCLE_DOWN_EDGE = $F320

CIRCLE_Y = $F322

CIRCLE_NEXT = $F32A

CIRCLE_ADVANCE = $F335

CIRCLE_AGAIN = $F33E

CIRCLE_DONE = $F341

;; Multiplies the radius by a cosine or sine from <CIRCTAB>.
;;
;; In:   U = the entry
;; Out:  X = the product
CIRCMUL = $F342

CIRCMUL_DONE = $F34F

;; Multiplies two 16-bit numbers.
;;
;; In:   D, X = the numbers
;; Out:  Y = the product's high 16 bits, U = its low
MUL16 = $F350

MUL16_HIGH = $F36F

CIRCLINE = $F37A

;; Reads CIRCLE's start or end, a fraction of a turn, as 64ths: 0 when there is none.
;;
;; Out:  A = the eighth, B = the 64th in it
CIRCARG = $F37D

CIRCARG_SPLIT = $F393

;; Starts the 64K mode's BASIC, in RAM, where `GO64K_COPY` put it: copies the direct page's and page 1's starting
;; values, points the RAM hooks at RTS, clears the variables and signs on.
;;
;; The hardware is already set up, and the program stays: only its variables go.
COLDST64 = $F39B

;; The 64K mode's warm start, which `GO64K_COPY` goes to after RESET: BASIC keeps its program, sends its output to the
;; screen, clears it and prompts.
BAWMST = $F3DE

BAWMST_START = $F3E1

;; The FIRQ handler: starts the ROM pack when its CART line interrupted, and otherwise returns.
FIRQSV = $F3F7

;; Starts the ROM pack in the cartridge port: waits a moment, sets up the hardware (but for the 64K mode), then jumps to
;; $C000 with <RSTFLG> cleared, so RESET cold starts.
CARTST = $F3FD

;; Waits about half a second.
DELAY = $F405

;; The direct page's starting values from <EXECJP>, and the <GETNCH> routine after it: 14 bytes that the cold
;; start copies to $009D.
DPIMAG = $F40C

;; Page 1's starting values, which the cold start copies: 30 bytes from <IRQVEC> to the end of <COMVEC>'s first table.
;; The 64K mode has 25, without the five from <FLAG64> to <RPTCNT>, which it leaves as they were.
PG1IMG = $F41A

;; Gives <BLINK> what to show at the cursor next: the character there, or the cursor's block over it, in turn.
;;
;; When the cursor has moved, the character it moved to is kept in <CURCHR>.
;;
;; In:   X = the cursor's address
;; Out:  A = what to store there
CURSWAP = $F434

;; Finishes a key pressed after an accent: a vowel becomes the accented one, codes $16 to $1A, a second ' is a ',
;; and any other key is dropped. <KEYIN> comes here with X = <VOWELS>-1.
;;
;; Out:  A = the character, or zero
ACCENTED = $F45B

;; Runs CLS with a number past 8: shows text in the machine's other character set.
SWAPSET = $F473

;; Sets the VDG's mode, the end of <TEXTSCREEN> and <SWAPSET>.
;;
;; In:   A = PIA 1's port B, A, B and X on the stack
SETVDG = $F480

;; Reads a character from the console, as <CONIN> does, without bit 7.
;;
;; Out:  A = the character
INCHR = $F485

;; Reads a character from the console: the keyboard, blinking the cursor until a key is pressed, or the next
;; character of the cassette file.
;;
;; Out:  A = the character, CINBFL = $FF at the cassette file's end
;; Calls: RVEC4
CONIN = $F48A

CONIN_TAPE = $F49A

CONIN_DONE = $F4B1

CONIN_DLOAD = $F4B3

;; Waits for a key, blinking the cursor, then blanks the cursor.
;;
;; Out:  A = the key
WAITKY = $F4B8

WAITKY_LOOP = $F4BA

;; Writes a character to the device in <DEVNUM>: the screen, the printer, or the cassette file's buffer, which
;; is written as a block when it fills.
;;
;; In:   A = the character
;; Calls: RVEC3
PUTCHR = $F4CA

PUTCHR_DEVICE = $F4D7

PUTCHR_TAPE = $F4EE

PUTCHR_DONE = $F4F6

;; Writes the cassette buffer as a data block, then starts a new one.
;;
;; Uses: B, X
WDATBK = $F4F8

;; Writes the cassette buffer's <CINCTR> bytes as a block, then starts a new one.
;;
;; In:   B = the block's type: 0 the header, 1 data, $FF the end of the file
;; Uses: B, X
WRBLK = $F4FA

PUTCHR_SCREEN = $F50F

;; Sets the print parameters, <DEVCFW> to <DEVWID>, for the device in <DEVNUM>: 16-column fields on the
;; 32-column screen, the printer's own settings, or no line length for the cassette.
;;
;; Calls: RVEC2
SETPRM = $F515

SETPRM_SCREEN = $F529

SETPRM_STORE = $F532

SETPRM_TAPE = $F53A

;; Clears the screen, then reads a line as <LINEIN> does.
LINEIN_CLEAR = $F543

;; Reads a line of up to 249 characters, <LBUFMX>-1, from the console into <LINBUF>, echoing it.
;;
;; The left arrow erases a character, SHIFT-left arrow the whole line, and CLEAR the screen and the line. BREAK
;; ends the line with the carry set; ENTER, or the end of a cassette file, ends it with the carry clear. A zero
;; follows the line.
;;
;; Out:  X = <LINBUF>, carry = set when BREAK ended the line
;; Calls: RVEC12
LINEIN = $F546

LINEIN_KEY = $F550

LINEIN_READ = $F553

LINEIN_ERASE = $F56A

LINEIN_ERASE_LOOP = $F56E

LINEIN_BREAK = $F578

LINEIN_ENTER = $F57E

LINEIN_END = $F582

LINEIN_DONE = $F583

LINEIN_CHAR = $F58F

LINEIN_ECHO = $F59E

;; Checks that the device in <DEVNUM> can be read: the screen, or the cassette when its file is open for
;; input. DragonDOS adds its files through the hook.
;;
;; Errors: ?NO ERROR when the cassette file is closed, ?FM ERROR when it is open for output
;; Calls: RVEC5
CHKIN = $F5A3

;; Raises ?NO ERROR: the file is not open.
NOTOPN = $F5B1

CHKIN_OPEN = $F5B6

CHKIN_MODE = $F5B9

;; Checks that the device in <DEVNUM> can be written: the screen, the printer, or the cassette when its file is
;; open for output.
;;
;; Errors: ?NO ERROR when the cassette file is closed, ?FM ERROR when it is open for input
;; Calls: RVEC6
CHKOUT = $F5BC

CHKIN_DONE = $F5CB

;; Runs CLOSE: with no devices closes every file, and otherwise each device listed.
CLOSE = $F5CC

CLOSE_NEXT = $F5D1

;; Closes every file: here, the cassette's.
;;
;; Calls: RVEC7
CLSALL = $F5DC

CLSALL_CASSETTE = $F5DF

;; Closes the file on the device in <DEVNUM>, then sets <DEVNUM> to the screen. A cassette file open for output
;; writes what is left in its buffer, then the end of file block.
;;
;; Calls: RVEC8
CLSONE = $F5E3

CLSONE_EOF = $F5FA

CLSONE_SHUT = $F5FF

CLSONE_DONE = $F601

;; Runs CSAVE: writes the program to the cassette as a header and then blocks of 255 bytes, or with ,A as text,
;; as LIST would show it.
CSAVE = $F602

CSAVE_BINARY = $F625

CSAVE_BLOCK = $F634

CSAVE_SEND = $F648

CSAVE_END = $F64D

;; Runs CLOAD and, with M, CLOADM: finds the named file on the cassette and loads a program, in binary or text,
;; in place of the one in memory.
CLOAD = $F654

;; Ends loading a program in text: closes the cassette file and prompts.
;;
;; Calls: RVEC13
LDEND = $F67D

CLOAD_BINARY = $F686

CLOAD_MODE = $F68B

CLOAD_PROGRAM = $F68E

CLOAD_BLOCK = $F696

CLOAD_FAILED = $F6B6

CLOAD_IO = $F6B9

CLOADM_OFFSET = $F6BC

CLOADM_HEADER = $F6C8

CLOADM_BLOCK = $F6E0

CLOAD_MOTOR = $F6ED

;; Runs EXEC: jumps to the address given, or to <EXECJP>, the last CLOADM's start, and keeps the address given.
EXEC = $F6F0

EXEC_GO = $F6F7

;; Checks for BREAK, except when <DEVNUM> has the cassette.
;;
;; Calls: RVEC11
CHKBRK = $F6FB

;; Moves the cursor for PRINT @ to the position the expression gives, 0-511.
;;
;; Errors: ?FC ERROR past 511
SETCUR = $F706

;; Runs the INKEY$ function: the key pressed since the last call, or the one the BREAK check saw, as a one-letter
;; string, or an empty string when none was.
INKEY = $F716

INKEY_KEY = $F71D

;; Reads a cassette file's name, if one follows, into <CFNBUF>: its length, then the name padded with spaces to
;; eight characters.
GETNAM = $F72A

GETNAM_BLANK = $F731

;; Copies eight bytes from X to U.
MOVE8 = $F74A

;; Copies B bytes from X to U.
;;
;; In:   B = the count, X = from, U = to
;; Out:  X, U = just past the bytes
MOVEXU = $F74C

GETNAM_DONE = $F753

;; Reads a comma, then a device number, as <GETDEV> does.
COMDEV = $F754

;; Reads a device number, with or without #, and makes it the device in <DEVNUM>.
;;
;; In:   A = the current character
GETDEV = $F757

GETDEV_NUMBER = $F75D

;; Makes the number in FPA0 the device in <DEVNUM>: -2 the printer, -1 the cassette, 0 the screen, or one
;; DragonDOS adds through the hook.
;;
;; Errors: ?DN ERROR for any other number
;; Calls: RVEC1
SETDEV = $F760

SETDEV_HOOKED = $F76E

SETDEV_DONE = $F776

;; Reads a cassette file's name, which must end the statement.
NAMEND = $F777

NAMEND_CHECK = $F779

;; Raises ?SN ERROR unless the statement has ended.
;;
;; In:   zero = set at the statement's end, as <GETCCH> leaves it
ENDSTM = $F77B

;; Runs the EOF function: -1 when the cassette file being read has no characters left, else 0.
;;
;; Calls: RVEC14
EOF = $F780

EOF_CHECK = $F78C

EOF_RESULT = $F796

;; Returns B, sign extended, as the function's result.
;;
;; In:   B = the result
SGNB = $F79A

;; Runs SKIPF: finds the named file, or the next, and reads past it.
SKIPF = $F79E

;; Runs OPEN "I" or OPEN "O": opens the cassette for reading or writing a file of data in text. The screen and,
;; for output, the printer open too, with nothing to do.
;;
;; Calls: RVEC0
OPEN = $F7A8

OPEN_NAME = $F7B5

;; Raises ?FM ERROR: a file used in the wrong mode.
FMERR = $F7C8

;; Raises ?IO ERROR: the cassette could not be read.
IOERR = $F7CB

;; Raises ?AO ERROR: the file is already open.
AOERR = $F7CE

;; Raises ?DN ERROR: a device number out of range.
DNERR = $F7D1

OPENIN = $F7D6

;; Reads the cassette file's next data block into the buffer, and sets the buffer's count and pointer.
;;
;; Errors: ?IO ERROR when the block cannot be read, or is a header
RDDATA = $F7E7

RDDATA_COUNT = $F7F6

;; Finds the named file's header on the cassette.
;;
;; Errors: ?AO ERROR when a file is already open, ?IO ERROR when the cassette cannot be read
FINDFL = $F7FA

;; Empties the cassette buffer.
EMPTYB = $F802

EMPTYB_PTR = $F804

OPEN_DONE = $F809

OPENOUT = $F80A

;; Writes the header of a file in text with gaps, as <WRHDR> does.
;;
;; In:   A = the file's type
WRHDRT = $F80E

;; Writes a cassette file's header with the name in <CFNBUF>, opening the file for output.
;;
;; In:   A = the file's type: 0 a BASIC program, 1 data, 2 machine language
;;       X = the text flag in the high byte and the gap flag in the low
;; Errors: ?AO ERROR when a file is already open
WRHDR = $F811

;; Searches the cassette for the header of the file named in <CFNBUF>, or for any file when no name was given.
;;
;; In direct mode the screen shows S while searching and each file's name as it passes, then F when the file
;; is found.
;;
;; Out:  zero = set when found, else <CSRERR> holds the error, or on a Dragon 32 zero for a block that is not a header
SEARCH = $F833

SEARCH_NEXT = $F838

SEARCH_HEADER = $F848

SEARCH_COMPARE = $F858

SEARCH_SHOWN = $F866

SEARCH_FOUND = $F87D

SEARCH_DONE = $F882

;; Reads past the rest of a cassette file, its blocks with or without gaps, to its end.
;;
;; Out:  zero = set at the end of the file, else <CSRERR> is nonzero
SKIPFL = $F883

SKIPFL_CONTINUOUS = $F88B

SKIPFL_GAPS = $F891

SKIPFL_CHECK = $F897

SKIPFL_END = $F89F

;; Inverts the character at the top left of the screen, the cassette's activity indicator, in direct mode.
FLPIND = $F8A5

;; Shows a character at the top left of the screen in direct mode.
;;
;; In:   A = the character, as the screen stores it
SHOWIND = $F8AA

SHOWIND_DONE = $F8B2

;; Starts the motor, reads a block as <GETBLK> does, and stops the motor, for files with gaps between blocks.
;;
;; Out:  B = <CSRERR>, zero = set when the block was read
RDBLK = $F8B3

RDBLK_END = $F8B8

;; Reads a cassette block into the buffer at <CBUFAD>: waits for the $3C sync byte, then reads the block's type,
;; length, data and checksum. The motor must already be running and the leader found.
;;
;; Out:  BLKTYP, BLKLEN = the block's type and length, X = just past its data
;;       zero = set when read, else <CSRERR> = 1 for a bad checksum or 2 when RAM did not hold a byte
GETBLK = $F8BE

GETBLK_SYNC = $F8C5

GETBLK_DATA = $F8E1

GETBLK_SUM = $F8F2

GETBLK_MEMORY = $F8FC

GETBLK_DONE = $F8FE

;; Runs MOTOR ON and MOTOR OFF.
MOTOR = $F901

;; Writes a leader and then a block, then stops the motor.
WRLDBK = $F911

;; Writes a block, then stops the motor.
WRBLKE = $F914

;; Stops the cassette motor and lets interrupts in again.
MOTOROFF = $F916

;; Writes a cassette block from the buffer at <CBUFAD>: $55, the $3C sync byte, the block's type and length, its
;; data, its checksum and $55 again.
;;
;; In:   BLKTYP, BLKLEN = the block's type and length
SNDBLK = $F919

SNDBLK_SUM = $F925

SNDBLK_HEADER = $F92A

SNDBLK_DATA = $F941

SNDBLK_END = $F949

;; Writes a $55 byte to the cassette.
SND55 = $F94D

SNDBYT = $F94F

;; Runs SET(x,y,c): lights a graphics block on the text screen, in color c (1-8), or with c = 0 in the color the
;; character cell already has.
;;
;; Errors: ?FC ERROR for a color past 8 (?SN ERROR in the 200-E's 32K mode: see <GETB1>)
SET = $F952

SET_KEEP = $F967

SET_GREEN = $F96E

SET_COLOR = $F96F

SET_PIXELS = $F978

;; Stores a graphics character, with bit 7 set, in its screen cell.
;;
;; In:   A = the character, X = the cell
SETGR = $F97E

;; Runs RESET(x,y): turns off a graphics block on the text screen, making the cell an empty graphics character
;; if it held text.
RESET = $F983

;; Reads (x,y, as SET and RESET start, and finds the graphics block, as <GRCELL> does.
GRPAREN = $F993

;; Reads x,y and finds the graphics block on the text screen: 64 by 32 blocks, four to a character cell.
;;
;; Out:  X = the cell, GRBLOK = the block's bit in it: 8 top left, 4 top right, 2 bottom left, 1 bottom right
;; Errors: ?FC ERROR for x past 63 or y past 31 (?SN ERROR on the 200-E: see <GETB1>)
GRCELL = $F996

GRCELL_RANGE = $F9A4

GRCELL_BIT = $F9BD

;; Runs the POINT(x,y) function: -1 when the cell holds text, 0 when the block is off, and its color (1-8) when on.
POINT = $F9C4

POINT_LIT = $F9D8

POINT_RESULT = $F9D9

;; Checks for ), as <SYNRPR> does.
CKRPAR = $F9DC

;; Runs CLS: clears the screen to spaces, or to graphics blocks of color 0-8. A color past 8 shows a message, or on the
;; 200-E changes the character set.
;;
;; Calls: RVEC22
CLS = $F9DF

CLS_HOOKED = $F9E2

CLS_FILL = $F9F4

;; Clears the screen to spaces and puts the cursor at the top left.
;;
;; Out:  X = the end of the screen plus one
CLRSCN = $F9F7

;; Fills the screen from X to its end, and puts the cursor at X.
;;
;; In:   B = the character, X = where to start
SCRFIL = $F9FC

SCRFIL_LOOP = $F9FE

CLS_MSFT = $FA06

;; Reads a comma, then a byte.
COMB1 = $FA14

FCERR1 = $FA17

;; Reads a byte.
;;
;; <GRCELL> still branches here for ?FC ERROR, which is gone, so a block off the screen reads another number instead,
;; and the comma or parenthesis there gives ?SN ERROR.
;;
;; Out:  B = the byte
GETB1 = $FA17

;; Runs SOUND tone,duration: plays a stepped wave through the DAC, its pitch rising with the tone, for the duration
;; in fours of the video's fields. A zero is allowed for either.
SOUND = $FA1A

SOUND_DURATION = $FA20

SOUND_CYCLE = $FA33

;; Turns the sound output off.
SNDOFF = $FA43

;; Turns the sound output on: PIA 1's CB2 high.
SNDON = $FA45

SNDON_DONE = $FA53

;; Sends the DAC's middle value, then waits, as <SNDOUT> does.
SNDHI = $FA54

;; Sends a value to the DAC, then waits a quarter of the tone's cycle.
;;
;; In:   A = the value
SNDOUT = $FA56

SNDOUT_WAIT = $FA5B

;; Runs AUDIO ON and AUDIO OFF: plays the cassette's input through the sound output, or stops it.
AUDIO = $FA5F

AUDIO_SELECT = $FA6D

;; Selects the analog multiplexer's input, which the joystick comparator and the sound output take: 0 the DAC,
;; 1 the cassette, 2 the cartridge, 3 none, or the joystick axis to read.
;;
;; In:   B = the input: bit 0 goes to PIA 0's CA2, bit 1 to its CB2
;; Uses: A, B, U
SELMUX = $FA71

SELMUX_BIT = $FA76

SELMUX_STORE = $FA7F

BIRQSV_SOUND = $FA82

BIRQSV_DONE = $FA8C

;; Runs the JOYSTK(n) function: a joystick axis, 0-63. JOYSTK(0) reads all four; the others give what that read
;; found: 0 and 1 the right joystick's horizontal and vertical, 2 and 3 the left's.
;;
;; Errors: ?FC ERROR past 3
JOYSTK = $FA8D

JOYSTK_READ = $FA9C

;; The end of <GETNCH> and <GETCCH>: sets the flags for the character, skipping spaces.
;;
;; In:   A = the character
;; Out:  carry = set for a digit, zero = set at the end of a statement: a zero or a colon
BROMHK = $FAA6

BROMHK_DIGIT = $FAB0

BROMHK_DONE = $FAB4

;; Blinks the cursor: every fiftieth call inverts it, or in the 64K mode changes a block's color, or on the 200-E shows
;; a block and the character in turn. Then it waits a moment.
;;
;; Uses: A, X
BLINK = $FAB5

BLINK_WAIT = $FACB

;; Waits while X counts down to zero.
;;
;; In:   X = the count
WAITX = $FACE

;; Reads the keyboard's rows with the joystick comparator's bit set, and SHIFT's row set too when its column is
;; strobed, so SHIFT never counts as a key.
;;
;; Out:  B = the rows, a 0 bit for each key down
KEYRD = $FAD3

KEYRD_DONE = $FADF

;; Tests the SHIFT key.
;;
;; Out:  B = zero when SHIFT is down, else $40
SHIFTQ = $FAE0

;; Scans the keyboard for a key newly pressed, debounces it and turns it into ASCII.
;;
;; Every column is strobed at once first, so a scan with nothing changed ends there. Then each column is strobed in
;; turn and its rows compared with what <KEYBUF> held, so only a key that has just gone down counts. The key's
;; number, eight for each row plus the column, gives a digit or a letter directly, and the other keys through
;; <CONTAB>. SHIFT-0, or SHIFT-ENTER on the 200-E, toggles <CASFLG> instead of returning a key. The key must still be
;; down after <KEYDLY>'s delay.
;;
;; Out:  A = the key, or zero, zero = set when none
KEYIN = $FAEB

KEYIN_SCAN = $FAF2

KEYIN_COLUMN = $FB17

KEYIN_FOUND = $FB30

KEYIN_ROW = $FB42

KEYIN_LETTER = $FB58

KEYIN_DIGIT = $FB65

KEYIN_CASE = $FB6E

KEYIN_NONE = $FB75

KEYIN_EXIT = $FB76

KEYIN_DONE = $FB8C

KEYIN_LAST = $FB8E

KEYIN_PUNCTUATION = $FB90

KEYIN_CONTROL = $FB92

KEYIN_TABLE = $FB99

KEYIN_NUMBER = $FBA0

;; Blanks the screen from X to the start of the next line.
;;
;; In:   X = where to start
;; Out:  X = the next line's start
BLANKLN = $FBA6

;; Writes a character to the screen at the cursor and scrolls when the cursor passes the bottom.
;;
;; Backspace erases the character before the cursor, a carriage return blanks the rest of the line, and other
;; control characters are ignored, or on the 200-E shown, as its accented vowels. Text is
;; stored as the VDG shows it: $40-$5F upper case, $60-$7F punctuation and digits, and lower case as inverse upper case.
;; Graphics characters, with bit 7 set, are stored as they are.
;;
;; In:   A = the character
SCRCHR = $FBB1

SCRCHR_SAVED = $FBB3

SCRCHR_ENTER = $FBC4

SCRCHR_TEXT = $FBCC

SCRCHR_ACCENT = $FBD9

SCRCHR_FLIP = $FBDB

SCRCHR_STORE = $FBDF

SCRCHR_CURSOR = $FBE1

SCRCHR_SCROLL = $FBEB

SCRCHR_DONE = $FBF9

;; Sends a byte to the printer, once it is not busy: the parallel port, or on a Dragon 64 the serial port when
;; <LPTPORT> says so.
;;
;; The parallel port shares its data lines with the keyboard's columns. The printer's busy line is bit 0 of PIA 1's
;; port B, and a pulse of bit 1 of its port A strobes the byte in.
;;
;; In:   A = the byte
LPTSND = $FBFB

LPTSND_READY = $FC03

;; Sends the printer's end of line, the <LPTEOLN> bytes, and on a Dragon 64 waits <LPTDLY>.
;;
;; Uses: A, B, X
LPTNL = $FC10

LPTNL_BYTE = $FC15

LPTNL_DONE = $FC1E

;; Prints a character, counting its column: a carriage return or a full line (<LPTWID>) ends the line. After a full line
;; nothing is sent when the printer goes to a new line by itself (<LPTAUTO>).
;;
;; In:   A = the character
PRINTR = $FC1F

PRINTR_CONTROL = $FC2B

PRINTR_CR = $FC38

PRINTR_NEWLINE = $FC40

PRINTR_FULL = $FC42

PRINTR_DONE = $FC44

;; Selects the analog multiplexer's input, as <SELMUX> does.
;;
;; In:   B = the input: bit 0 goes to PIA 0's CA2, bit 1 to its CB2
;; Uses: A, B, U
HWMUX = $FC46

HWMUX_BIT = $FC4B

HWMUX_STORE = $FC54

;; Reads the four joystick axes into <POTVAL>: for each, a six-bit search with the DAC against the
;; comparator, repeated up to ten times until it gives what the last call did.
GETJOY = $FC57

GETJOY_STICK = $FC5E

GETJOY_TRY = $FC64

GETJOY_BIT = $FC67

GETJOY_HIGH = $FC75

GETJOY_HALVE = $FC77

GETJOY_SAVE = $FC86

;; Samples the cassette input, counting the sample in <CPERTM>.
;;
;; Out:  carry = the input
CASIN = $FC8F

;; Times one cycle of the cassette signal, starting on the transition <CBTPHA> chose when the leader was found.
;;
;; Out:  CPERTM = the cycle's length
RDCYC = $FC96

;; Waits for the cassette input to go low, then high, counting in <CPERTM>.
WAITLO = $FC9C

;; Waits for the cassette input to go high, counting in <CPERTM>.
WAITHI = $FC9E

;; Waits for the cassette input to go high, then low, counting in <CPERTM>.
WAITHI2 = $FCA3

;; Waits for the cassette input to go low, counting in <CPERTM>.
WAITLO2 = $FCA5

;; Reads a bit from the cassette: a cycle shorter than <CMPMID> is a 1 (2400 Hz), a longer one a 0 (1200 Hz).
;;
;; Out:  carry = the bit
RDBIT = $FCAA

;; Reads a byte from the cassette, low bit first.
;;
;; Out:  A = the byte
RDBYTE = $FCB2

RDBYTE_BIT = $FCB6

;; Times the cassette input until it goes low, then compares the time with the 1200 and 2400 Hz limits.
;;
;; The flags are left from comparing the time with <CMP1>: a branch on higher finds a time too long for 2400 Hz,
;; and one on lower a time short enough for it. A time too long even for 1200 Hz clears <CPULWD>,
;; which leaves the flags for neither.
;;
;; Out:  B = the time, carry = set when short enough for 2400 Hz
PERLO = $FCBE

;; Times the cassette input until it goes high, as <PERLO> does.
PERHI = $FCC4

PERCMP = $FCC8

PERCMP_DROPOUT = $FCD1

;; Starts the cassette motor and waits <MOTDLY> for it to come up to speed.
MOTORGO = $FCD4

;; Stops the cassette motor and lets interrupts in again.
MOTORSTOP = $FCE1

;; Starts the cassette motor and finds a leader: 96 pairs of cycles in a row, one of 1200 Hz and one of 2400, as a
;; leader's $55 bytes make. The transition they were timed from, high to low or low to high, goes in <CBTPHA>
;; for <RDCYC>.
CASON = $FCEC

CASON_RISE = $FCF2

CASON_FALL = $FCF4

CASON_RISE_SHORT = $FCF8

CASON_FALL_LONG = $FD04

CASON_FALL_SHORT = $FD08

CASON_COUNT = $FD12

;; Writes a byte to the cassette, low bit first: a 0 as one cycle of 1200 Hz, a 1 as one of 2400 Hz, each cycle
;; played through the DAC from <SINTAB>.
;;
;; In:   A = the byte
SNDBYTE = $FD17

SNDBYTE_BIT = $FD1B

SNDBYTE_LOW = $FD28

SNDBYTE_HIGH = $FD35

SNDBYTE_NEXT = $FD42

;; One cycle of a sine wave in 36 steps, as PIA 1's port A writes it: the DAC's value in bits 2-7.
SINTAB = $FD49

;; Starts the cassette motor and writes a leader of <SYNCLN> $55 bytes.
WRLDR = $FD6D

WRLDR_BYTE = $FD78

;; Reads a byte from the serial port, waiting for one, with DTR asserted while it waits.
;;
;; Out:  A = the byte
SERIN = $FD80

SERIN_WAIT = $FD90

;; Writes a byte to the serial port, waiting until the last one has gone.
;;
;; In:   A = the byte
SEROUT = $FD9D

SEROUT_WAIT = $FDA1

;; Sets the serial port's speed.
;;
;; In:   B = 0 for 110 baud, 1 for 300, 2 for 600, 3 for 1200, 4 for 2400, 5 for 4800 and 6 for 9600
;; Out:  carry = set for any other number
;; Uses: B, X
SERSET = $FDAB

SERSET_BAD = $FDC1

SERSET_DONE = $FDC2

;; The ACIA's rate codes for <SERSET>'s speeds.
SERRATE = $FDC3

;; Sends a byte to the printer on the port <LPTPORT> names. <LPTSND> comes here with B saved.
;;
;; The parallel port also waits until no key is down, as the keyboard's columns take the printer's data.
;;
;; In:   A = the byte, zero = set for the parallel port
LPTSND64 = $FDCA

LPTSND_SERIAL = $FDE0

;; The end of <KEYIN>: sets how long the key found has to be down before it repeats.
;;
;; A key's first repeat takes eight times <RPTRATE>'s interrupts, and each after it <RPTRATE>. <IRQ64> makes a key
;; repeat by forgetting what <KEYBUF> holds.
;;
;; In:   A = the key, or zero
;; Out:  A = the key, or zero, zero = set when none
KEYRPT = $FDE5

KEYRPT_DOWN = $FDEE

KEYRPT_AGAIN = $FDFC

KEYRPT_DONE = $FE02

;; The end of <LPTNL>'s loop: goes back for the next byte, and after the last waits <LPTDLY> times <BLINK_WAIT>.
LPTNL_NEXT = $FE04

;; The IRQ handler: quietens the serial port when it interrupted, and otherwise makes the key held down repeat,
;; then goes on to <XIRQSV>.
IRQ64 = $FE18

IRQ64_DONE = $FE29

IRQ64_FIELD = $FE2A

IRQ64_EXIT = $FE3E

;; The vowels an accent goes on.
VOWELS = $FE41

;; The 64K mode's start: forgets the cartridge's words, which had room in <COMVEC>, first.
COLDSTE = $FE46

;; What the 64K mode prompts with.
OKEY = $FE4E

;; PIA 0: the keyboard, the joystick comparator and the video's sync interrupts.
;;
;; Port A, at <PIA0>, reads the keyboard's rows in bits 0-6 and the joystick comparator in bit 7; port B, at <PIA0>+2,
;; strobes the keyboard's columns. CA1 takes the VDG's HS and CB1 its FS, the field sync that `BIRQSV` counts, 60 Hz or
;; on most Dragons 50; both interrupt outputs drive IRQ. CA2 and CB2 select the analog multiplexer's input (<SELMUX>).
;; `INITHW` sets it up; <KEYIN> and <KEYRD> scan the keyboard and <GETJOY> reads the joysticks. A Dragon's port B also
;; has the printer's data.
;; See: <PIA1>, <KEYIN>, <GETJOY>, <SELMUX>, `BIRQSV`
PIA0 = $FF00

;; The Dragon 64's serial port, a 6551 ACIA: its data register.
;;
;; <SERIN> reads it and <SEROUT> writes it.
;; See: <ACIASTAT>, <ACIACMD>, <ACIACTL>
SERACIA = $FF04

;; The ACIA's status: bit 3 a byte received, bit 4 the transmitter empty, bit 7 an interrupt.
;;
;; See: <SERACIA>, `IRQ64`
ACIASTAT = $FF05

;; The ACIA's command register: bit 0 sets DTR and lets the receiver work.
;;
;; <SERIN> sets bit 0 while it waits for a byte.
;; See: <SERACIA>, `HWINIT`
ACIACMD = $FF06

;; The ACIA's control register: the speed in bits 0-3, and the length of a byte and its stop bits.
;;
;; See: <SERACIA>, <SERSET>
ACIACTL = $FF07

;; The 6-bit DAC, PIA 1's port A bits 2-7, which plays sound and the cassette's output and finds the joysticks'
;; positions.
;;
;; <SNDBYT> writes <SINTAB>'s steps to it for the cassette, <SNDOUT> the steps of SOUND's wave, and <GETJOY> searches
;; with it against the comparator.
;; See: <PIA1>, <SINTAB>, <GETJOY>
DA = $FF20

;; PIA 1: the DAC, the cassette, single-bit sound, the VDG's mode and the cartridge's interrupt.
;;
;; Port A, at <PIA1>, drives the 6-bit DAC in bits 2-7 and serial output in bit 1, and reads the cassette in bit
;; 0. Port B, at <PIA1>+2, reads serial input and the printer's busy line in bit 0 and the RAM size jumper in bit
;; 2, drives single-bit sound in bit 1, and sets the VDG's mode in bits 3-7. CA2 runs the cassette motor
;; (`MOTORON`), CB2 enables sound (<SNDON>), and CB1 takes the cartridge's CART line, whose FIRQ starts a ROM pack
;; (<FIRQSV>). On a Dragon port A's bit 1 strobes the printer, port B's bit 0 is only its busy line, and port B's bit 2
;; chooses the ROM on all but the 32.
;; See: <DA>, <PIA0>, <SNDBYT>, <PRINTR>, <CASIN>, <FIRQSV>
PIA1 = $FF20

;; The SAM's control bits, $FFC0-$FFDF: a write to an even address clears a bit and to the odd one after it sets
;; it.
;;
;; The bits are the VDG's mode (V0-V2), the display offset (F0-F6), the page (P1), the CPU rate (R0-R1), the
;; memory size (M0-M1) and the map type (TY). `INITHW` clears them all, then sets the display offset for the
;; text screen at <VIDRAM> and the memory size for the RAM chips the jumper names.
;; See: `INITHW`, <VIDRAM>
SAMREG = $FFC0

;; The Dragon 64's mark, "64" on its ROMs, which the copy to the 64K mode looks for on the second.
ROMMARK = $FFF0

;; The CPU's interrupt vectors, which point into page 1, but for RESET's.
VECTRS = $FFF2

