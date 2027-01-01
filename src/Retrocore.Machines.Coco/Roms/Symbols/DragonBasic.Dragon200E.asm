; rom: $8000-$BFFF sha256=790f79fc4347b146e39bec48038b4eed082b1b04034536bd638f7fd222c14e82
; data: $8033-$82F6
; data: $8604-$8604
; data: $8615-$8615
; data: $861D-$861D
; data: $8705-$870B
; data: $8779-$8779
; data: $8819-$8828
; data: $8876-$8876
; data: $887F-$887F
; data: $888A-$888A
; data: $88FC-$88FE
; data: $89A6-$89A6
; data: $89A9-$89A9
; data: $8A03-$8A03
; data: $8A11-$8A11
; data: $8B1C-$8B20
; data: $8B8C-$8B8C
; data: $8F25-$8F25
; data: $90F7-$90F7
; data: $91A4-$91A4
; data: $920E-$923B
; data: $9328-$932C
; data: $9339-$9339
; data: $93DD-$93DD
; data: $9564-$9572
; data: $966E-$9696
; data: $96E5-$9712
; data: $97C7-$97CA
; data: $983F-$9876
; data: $98A6-$98E2
; data: $99E5-$99E5
; data: $9AD9-$9AD9
; data: $9C0E-$9C0E
; data: $9D83-$9D83
; data: $9E58-$9E58
; data: $9FCA-$9FCD
; data: $9FD9-$A00D
; data: $A62A-$A633
; data: $A66B-$A676
; data: $A776-$A776
; data: $A818-$A821
; data: $AAA1-$AAAA
; data: $ABD4-$ABEC
; data: $AFF6-$B050
; data: $B107-$B107
; data: $B214-$B237
; data: $B3D4-$B3D8
; data: $B487-$B488
; data: $B49B-$B4B3
; data: $B7C9-$B7C9
; data: $B84A-$B84A
; data: $B84D-$B84D
; data: $B850-$B850
; data: $B97B-$B97B
; data: $B9ED-$B9ED
; data: $BA76-$BA76
; data: $BA93-$BA93
; data: $BAC4-$BAC4
; data: $BB35-$BB3B
; data: $BB9F-$BBB4
; data: $BE44-$BE67
; data: $BEBE-$BEC4
; data: $BFEF-$BFFF
; runs: $B489-$B494 at $009F
;; The names of the Dragon's BASIC, $8000-$BFFF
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
;; <COLDST> sets it, at $0601 on 1.0 and $0401 later. <FINDLN>, <LINKLN>, <ERASEP>, <RESTORE>, <GOTO> and the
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
;; <COLDST> sets it 200 bytes below the top of RAM, and CLEAR (<CLEAR>) where the program asks. <RSTSTK> puts the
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
;; <COLDST> sets it to the top of RAM, and CLEAR (<CLEAR>) to one less than the address the program gives.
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
;; <COLDST> sets $55, and <CARTGO> clears it, so a ROM pack's RESET cold starts. <WARMCK> checks it.
;; See: <RSTVEC>, <WARMCK>
RSTFLG = $71

;; The warm start's address, whose first instruction must be NOP.
;;
;; <COLDST> points it at <BAWMST>; Extended and Disk BASIC point it at their own.
;; See: <RSTFLG>, <WARMCK>, <BAWMST>
RSTVEC = $72

;; The top of RAM.
;;
;; <COLDST> sets it after testing RAM a byte at a time, and CLEAR (<CLEAR>) cannot raise <MEMSIZ> past it.
;; See: <MEMSIZ>, <COLDST>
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

;; Holds $67 after an accent on the Spanish Dragon 200-E's keyboard, until `ACCENTED` stores what followed it.
;;
;; It is also <CURCHR>, which `CURSWAP` changes when the cursor moves.
;; See: <KEYIN>, `ACCENTED`
ACCKEY = $FA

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
;; <COLDST> copies the JMPs from here to the end of <COMVEC>'s first table from <PG1IMG>.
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
;; <COLDST> sets them all to ?FC ERROR, <DEFUSR> sets one, and <USRADR> points here.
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
;; <COLDST> fills <RVEC0> to <RVEC24> with RTS.
;; See: <OPEN>, <COLDST>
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
;; <COLDST> looks for EX here and, when it finds it, jumps to the ROM's start after it, $8002, so Extended BASIC
;; signs on instead.
;; See: <COLDST>
EXBAS = $8000

;; The routines that need the Dragon's hardware, each a JMP: a program calls one here, and the ROM itself does too,
;; so a machine with other hardware needs only other routines behind the same table. DragonDOS and Dragon 64
;; BASIC's 64K mode keep it.
;;
;; <HWINIT_ENTRY> sets up the PIAs and the SAM, then returns through Y. In the 64K mode's ROM it is the cold start
;; instead, and <SWINIT_ENTRY> the warm start.
;; See: <HWINIT>
HWINIT_ENTRY = $8000

ROMBASE = $8000

;; Sets up the RAM the hardware's routines use.
;;
;; See: <SWINIT>
SWINIT_ENTRY = $8003

;; Reads the keyboard. See: <KEYIN>
KEYIN_ENTRY = $8006

;; Blinks the cursor. See: <BLINK>
BLINK_ENTRY = $8009

;; Writes a character to the screen. See: <SCRCHR>
SCRCHR_ENTRY = $800C

;; Writes a character to the printer. See: <PRINTR>
PRINTR_ENTRY = $800F

;; Reads the joysticks. See: <GETJOY>
GETJOY_ENTRY = $8012

;; Starts the cassette motor. See: <MOTORGO>
MOTORON_ENTRY = $8015

;; Stops the cassette motor. See: <MOTORSTOP>
MOTOROFF_ENTRY = $8018

;; Writes a cassette leader. See: <WRLDR>
WRLDR_ENTRY = $801B

;; Writes a byte to the cassette. See: <SNDBYTE>
SNDBYTE_ENTRY = $801E

;; Starts the cassette and finds a leader. See: <CASON>
CASON_ENTRY = $8021

;; Reads a byte from the cassette. See: <RDBYTE>
RDBYTE_ENTRY = $8024

;; Reads a bit from the cassette. See: <RDBIT>
RDBIT_ENTRY = $8027

;; Reads a byte from the serial port. See: <SERIN>
SERIN_ENTRY = $802A

;; Writes a byte to the serial port. See: <SEROUT>
SEROUT_ENTRY = $802D

;; Sets the serial port's speed. See: <SERSET>
SERSET_ENTRY = $8030

;; The commands' and operators' reserved words, in token order from $80.
COMWRD = $8033

;; The rest of the commands' and operators' reserved words, in token order from <TK_DEL>.
XCOMWRD = $80C9

;; The commands' routines, in token order from $80.
COMDSP = $8154

;; The functions' reserved words, in token order from $FF $80.
FUNWRD = $81CA

;; The functions' routines, in token order from $FF $80.
FUNDSP = $8250

;; The operators: each one's precedence, then its routine, in token order from <TK_PLUS>.
OPTAB = $8294

;; The errors' two-letter names, in code order.
ERRTAB = $82A9

;; " ERROR", after an error's name.
MSGERR = $82DF

;; " IN ", before the line an error happened in.
MSGIN = $82E6

;; The prompt on a line of its own: OK. The 200-E's 64K mode prompts with `OKEY`.
MSGOK = $82EB

;; BREAK, on a line of its own.
MSGBRK = $82F0

;; Searches the stack for the FOR of a loop: the one whose variable is in <VARDES>, or with <VARDES> zero the
;; innermost, whose variable it then sets.
;;
;; Out:  X = the FOR's entry, zero = set when found
FNDFOR = $82F7

FNDFOR_NEXT = $82F9

FNDFOR_FIRST = $8314

FNDFOR_DONE = $8318

;; Checks for room, then moves a block of memory up, as <MOVEUP_UNCHECKED> does.
;;
;; In:   D = the block's new end
MOVEUP = $831C

;; Moves the bytes from <V47> up to <V43> so that they end at <V41>, starting from the top.
;;
;; Out:  V45 = the block's new start
MOVEUP_UNCHECKED = $831E

MOVEUP_LOOP = $8326

CHKMEM_DONE = $8330

;; Checks that B more words fit on the stack.
;;
;; In:   B = the words
;; Errors: ?OM ERROR when they don't
GETSTK = $8331

;; Checks that memory up to D, and 58 bytes more, stays below the stack.
;;
;; In:   D = the address
;; Errors: ?OM ERROR when it doesn't
CHKMEM = $8335

;; Raises ?OM ERROR: out of memory.
OMERR = $8342

;; The error handler: stops the cassette and the sound, resets the stack, shows ?, the error's name and ERROR,
;; and the line when a program was running, then prompts.
;;
;; In:   B = the error's code
;; Calls: RVEC16, RVEC17
ERROR = $8344

ERROR_SHOW = $835E

;; Shows a message, then the line number when a program was running, then prompts.
;;
;; In:   X = the message, less one
REPORT = $8366

;; Prompts with <MSGOK>, then runs the direct-mode loop, <MAINLP>.
OKPRMT = $8371

;; The direct-mode loop: reads a line, then adds it to the program when it starts with a line number, and runs it
;; otherwise. A line read from a cassette file must be numbered.
;;
;; Errors: ?DS ERROR for an unnumbered line in a file
MAINLP = $837A

MAINLP_RUN = $839B

;; Shows one character of an error's name.
;;
;; In:   X = the character
ERRCHR = $839E

;; Adds a numbered line to the program, replacing the line with its number, or deletes that line when nothing
;; follows the number. Variables are cleared and the lines relinked.
EDITLN = $83A3

EDITLN_NUMBER = $83A6

EDITLN_CLOSE = $83BE

EDITLN_INSERT = $83C6

EDITLN_COPY = $83DB

EDITLN_DONE = $83E7

;; Relinks the program: sets each line's link to the line after it.
LINKLN = $83ED

LINKLN_LINE = $83EF

LINKLN_END = $83F5

;; Finds the program line numbered <BINVAL>, or the first line after it.
;;
;; Out:  X, V47 = the line, or the one after it, carry = set when no line has the number
FINDLN = $83FF

FINDLN_NEXT = $8403

FINDLN_PAST = $8410

FINDLN_DONE = $8412

LINKLN_DONE = $8414

;; Runs NEW: erases the program and the variables.
NEW = $8415

;; Erases the program, then clears the variables as <CLRVAR> does.
ERASEP = $8417

;; Clears the variables, strings and arrays, restores DATA, points the program at its start and resets the
;; stack, as RUN does.
CLRVAR = $841F

CLRHOOK = $8424

;; Clears the strings, variables and arrays, restores DATA and resets the stack.
CLRSTR = $8427

;; Resets the stack below the strings, empties the string descriptor stack, and forgets where a program stopped,
;; so CONT cannot continue it.
RSTSTK = $8434

;; Runs FOR v=start TO end STEP s: sets the variable, then puts on the stack an 18-byte entry: the FOR token, the
;; variable's address, the step and its sign, the end, the line number and where the loop's body starts. An
;; entry already there for the variable is replaced.
FOR = $8448

FOR_NEW = $845A

;; Finishes FOR: pushes the step, 1 unless STEP gives one, its sign, the variable's address and the FOR token.
FORSTP = $8480

FORSTP_PUSH = $8491

;; The interpreter's loop: checks for BREAK, then runs the next statement, moving to the next line at a line's
;; end, and ends the program after its last line.
;;
;; Errors: ?SN ERROR when a statement is followed by anything but a colon or the line's end
;; Calls: RVEC20
NEWSTT = $849F

SNERR1 = $84B2

NEWSTT_LINE = $84B5

XVEC20_NUMBER = $84BD

GONE = $84D6

GONE_NEWSTT = $84DA

;; Runs the statement at the character in A.
;;
;; Calls: RVEC9
GONE2 = $84DC

GONE_DISPATCH = $84ED

GONE_OTHER = $84F5

GONE_FUNCTION = $8501

;; Runs RESTORE: READ starts again at the program's first DATA.
RESTORE = $8514

RESTORE_SET = $8518

RESTORE_DONE = $851A

;; Checks the keyboard while a program runs: BREAK stops it, SHIFT-@ (SHIFT-space on the 200-E) pauses it until
;; another key is pressed, and any other key is kept for INKEY$.
ISCNTC = $851B

ISCNTC_KEY = $8520

ISCNTC_DONE = $852A

ISCNTC_PAUSE = $852B

;; Runs END: closes the files and ends the program with <MSGOK>.
END = $8532

;; Runs STOP, as BREAK does: stops the program with <MSGBRK> and the line, where CONT can continue it.
STOP = $8539

STOP_CHECK = $853B

;; Stops the program, as END when the carry is clear and as STOP when it is set.
;;
;; In:   carry = set for STOP
STOPIT = $8541

;; Ends the program: keeps where it stopped, for CONT, then prompts with <MSGOK> after END or shows <MSGBRK> after
;; STOP.
ENDPRG = $8545

ENDPRG_MSG = $8552

;; Runs CONT: continues the program where STOP or BREAK stopped it.
;;
;; Errors: ?CN ERROR when it cannot be continued
CONT = $8560

CONT_DONE = $8570

;; Runs CLEAR size,top: sets aside size bytes of string space just below top, the first address BASIC then leaves
;; alone, and clears the variables.
;;
;; Errors: ?OM ERROR when there is not room
CLEAR = $8571

CLEAR_SIZE = $858A

CLEAR_DONE = $859F

CLEAR_OM = $85A2

;; Runs RUN: closes the files, clears the variables and runs the program from its start, or from the line given.
;;
;; Calls: RVEC18
RUN = $85A5

;; Runs GOTO and GOSUB, which start with the token GO: GOSUB pushes the line and the place after it, then both go
;; to the line.
;;
;; Errors: ?SN ERROR when TO or SUB does not follow
GO = $85B9

GO_NEXT = $85BB

RUN_LINE = $85D2

;; Goes to the line whose number follows, searching from the next line when the number is higher.
;;
;; Errors: ?UL ERROR when there is no such line
GOTO = $85D7

GOTO_START = $85E7

GOTO_FIND = $85E9

;; Points <CHARAD> just before X, where <GETNCH> reads next.
;;
;; In:   X = the next character
SETPTR = $85EE

SETPTR_DONE = $85F2

;; Runs RETURN: drops the loops inside the subroutine, then continues after its GOSUB.
;;
;; Errors: ?RG ERROR without a GOSUB
RETURN = $85F3

;; Raises ?UL ERROR: an undefined line.
ULERR = $8605

SNERR2 = $860A

RETURN_POP = $860D

;; Runs DATA, which READ reads and running skips: goes to the statement's end.
DATA = $8613

;; Runs REM and ': goes to the line's end.
REM = $8616

SKIP_DONE = $861A

;; Finds the end of the statement: a colon or the line's end, outside quotes.
;;
;; Out:  X = the end
SKPSTM = $861B

;; Finds the end of the line, counting the IFs on the way in <IFCTR>.
;;
;; Out:  X = the end
SKPLIN = $861E

SKIP_QUOTE = $8624

SKIP_CHAR = $862A

SKIP_IF = $863F

;; Runs IF condition THEN statements ELSE statements: a false condition skips to the ELSE that matches this IF,
;; or to the line's end. THEN or ELSE followed by a line number goes to that line; GOTO may take THEN's place.
;;
;; Errors: ?SN ERROR when THEN or GOTO does not follow the condition
IF = $8647

IF_TEST = $8655

IF_SKIP = $865B

IF_THEN = $866C

;; Runs ON n GOTO and ON n GOSUB: goes to the nth line number in the list, or on to the next statement when n is
;; 0 or past the list's end.
;;
;; Errors: ?SN ERROR when GOTO or GOSUB does not follow
ON = $8675

ON_CHECK = $8685

ON_COUNT = $8687

ON_SKIP = $8690

;; Reads a line number, 0-63999.
;;
;; In:   A = the first character, carry = set when it is a digit
;; Out:  BINVAL = the number, A = the character after it
;; Errors: ?SN ERROR past 63999
LINGET = $869A

LINGET_DIGIT = $869E

;; Runs LET, the assignment v=expression, which needs no LET.
;;
;; Errors: ?SN ERROR without =, ?TM ERROR when the types differ
LET = $86BC

LET_VALUE = $86CD

;; Assigns the string in FPA0 to the string variable at <VARDES>, first copying it into string space unless it
;; is a literal in the program or a string just made there.
LETSTR = $86D7

LETSTR_COPY = $86E7

LETSTR_STORE = $86F4

LINGET_DONE = $8704

;; ?REDO, asking for INPUT's line again.
MSGRDO = $8705

;; Handles an item INPUT or READ could not use: ?FD ERROR from a file, ?SN ERROR in the DATA's line for READ,
;; and for INPUT <MSGRDO> and the INPUT statement again.
BADINP = $870C

BADINP_ERROR = $8712

BADINP_READ = $8715

BADINP_REDO = $8720

;; Runs INPUT: reads values for the variables listed from the keyboard, after an optional prompt in quotes, or
;; with # from a file.
;;
;; Errors: ?ID ERROR in direct mode
INPUT = $872B

INPDEV = $8733

INPDEV_FILE = $873D

INPDEV_PROMPT = $8740

INPDEV_LINE = $874F

;; Shows ? and a space, then reads a line of input. BREAK stops the program.
;;
;; Errors: ?IE ERROR at a file's end
INPLIN = $8760

INPLIN_READ = $8766

INPLIN_END = $8770

;; Runs READ: takes values for the variables listed from the DATA statements, in order.
;;
;; Errors: ?OD ERROR past the last DATA
READ = $8777

;; Reads values for INPUT, from X, or for READ, into each variable listed. INPUT comes here, and READ past the CLRA,
;; with A not zero.
;;
;; In:   X = where the values start
INPRD = $877A

INPRD_VAR = $877F

INPRD_ITEM = $879A

INPRD_STRING = $87BC

INPRD_NUMBER = $87C9

INPRD_NEXT = $87CF

INPRD_STEP = $87D9

READ_DATA = $87EA

READ_FIND = $87FE

INPRD_END = $8806

INPRD_EXIT = $8818

;; ?EXTRA IGNORED, after an INPUT line with values left over.
MSGXTR = $8819

;; Runs NEXT, or NEXT v1,v2: steps the loop's variable and goes back to the loop's body, or ends the loop when the
;; variable has passed the end.
;;
;; Errors: ?NF ERROR without a matching FOR
NEXT = $8829

NEXT_VAR = $882F

NEXT_FIND = $8832

NEXT_ERROR = $883B

NEXT_STEP = $883D

NEXT_LOOP = $8862

NEXT_DONE = $8865

;; Evaluates an expression, which must be numeric.
;;
;; Out:  FPA0 = its value
;; Errors: ?TM ERROR for a string
FRMNUM = $8872

;; Checks that the value just evaluated is numeric.
;;
;; Errors: ?TM ERROR for a string
CKNUM = $8874

;; Checks that the value just evaluated is a string.
;;
;; Errors: ?TM ERROR for a number
CKSTR = $8877

;; Checks the value's type: a string when the carry is set, a number when it is clear.
;;
;; In:   carry = set for a string
;; Errors: ?TM ERROR when the type differs
CKTYPE = $8879

CKTYPE_STRING = $8880

;; Raises ?TM ERROR: a number where a string should be, or a string where a number should.
TMERR = $8882

;; Jumps to the error handler.
;;
;; In:   B = the error's code
ERRJMP = $8884

;; Evaluates an expression, numeric or string.
;;
;; Out:  FPA0 = a number's value, or its +2,+3 a string's descriptor; VALTYP = its type
FRMEVL = $8887

FRMEVL_START = $8889

;; Evaluates an expression as far as operators of higher precedence than A go, comparing first when B holds the
;; relational operators seen.
;;
;; Operators wait on the stack with their precedence, their routine and the value on their left, and are applied
;; when an operator of no higher precedence follows: $46 OR, $50 AND, $5A NOT, $64 the comparisons, $79 + and -,
;; $7B * and /, $7D unary minus and $7F ^.
;;
;; In:   A = the precedence, B = the relational operators
EVLPRC = $888B

FRMEVL_TERM = $8897

EVLPRC_OPERATOR = $8899

EVLPRC_RELATION = $889B

EVLPRC_ARITH = $88B2

EVLPRC_TABLE = $88D0

EVLPRC_PUSH = $88D8

EVLPRC_COMPARE = $88E9

;; Moves <CHARAD> back one character.
BACKUP = $88F7

;; The comparisons' entry, as in <OPTAB>: their precedence and their routine.
RELENT = $88FC

EVLPRC_PREVIOUS = $88FF

;; Pushes an operator's routine and the value on its left, then evaluates its right side as far as its
;; precedence goes.
;;
;; In:   X = the operator's entry
PUSHOP = $8905

SNERR3 = $8910

;; Pushes FPA0 with its sign under the return address, and loads the operator's precedence.
;;
;; In:   X = the operator's entry
;; Out:  A = its precedence
PUSHPR = $8913

;; Pushes FPA0, with the sign in B, under the return address.
;;
;; In:   B = the sign
PUSHFP = $8917

;; Pushes FPA0, unpacked: its exponent, then its mantissa; the return address comes from Y.
;;
;; In:   Y = where to return
PUSHF0 = $891B

EVLPRC_END = $8925

EVLPRC_CHECK = $892B

EVLPRC_SAVE = $8932

EVLPRC_APPLY = $8934

EVLPRC_EXP = $8951

EVLPRC_DONE = $8953

;; Evaluates a term: a number, a string in quotes, a variable, a function, an expression in parentheses, or one
;; after NOT, + or -.
;;
;; Out:  FPA0 = its value, VALTYP = its type
;; Calls: RVEC15
EVAL = $8954

EVAL_NUMBER = $895D

EVAL_OTHER = $8960

;; Evaluates the string in quotes at <CHARAD>, making a temporary descriptor for it.
STRLIT = $8975

;; Moves <CHARAD> to the end of the string just scanned, kept in <COEFPT>.
STRLIT_END = $897A

EVAL_NOT = $897F

EVAL_FN_USER = $8990

EVAL_FUNCTION = $899C

;; Evaluates an expression in parentheses.
;;
;; Errors: ?SN ERROR without the parentheses
PARENS = $899F

;; Checks that ) comes next and moves past it.
SYNRPR = $89A4

;; Checks that ( comes next and moves past it.
SYNLPR = $89A7

;; Checks that a comma comes next and moves past it.
SYNCOM = $89AA

;; Checks that the character in B comes next and moves past it.
;;
;; In:   B = the character
;; Out:  A = the character after it, as <GETNCH> leaves it
;; Errors: ?SN ERROR when another character comes
SYNCHR = $89AC

;; Raises ?SN ERROR: a syntax error.
SNERR = $89B4

EVAL_MINUS = $89B9

EVAL_VAR = $89C1

EVAL_FN = $89CD

EVAL_FN_COLOR = $89DC

EVAL_FN_PARENS = $8A04

EVAL_FN_CALL = $8A06

EVAL_FN_DISPATCH = $8A0B

;; The OR operator: the bitwise OR of two integers, -32768 to 32767.
OROP = $8A11

;; The AND operator: the bitwise AND of two integers, -32768 to 32767.
ANDOP = $8A12

ANDOP_OR = $8A2A

ANDOP_GIVE = $8A2E

;; The comparisons: compares the two numbers or strings, then gives -1 when the relation <RELFLG> asks for holds
;; and 0 when it doesn't. Strings compare by their characters, then their lengths.
RELOP = $8A31

RELOP_STRING = $8A46

RELOP_LENGTH = $8A65

RELOP_NEXT = $8A6A

RELOP_COMPARE = $8A71

RELOP_RESULT = $8A7C

RELOP_GIVE = $8A85

DIM_NEXT = $8A88

;; Runs DIM: makes each array listed, with the sizes given.
;;
;; Errors: ?DD ERROR for an array that already exists
DIM = $8A8B

;; Finds the variable whose name is next, making it when it does not exist: a simple variable, or with ( an array
;; element. A variable read before it is set is not made: its value is <ZERO>.
;;
;; Only the first two characters of a name count; $ makes it a string, and its second character then has bit 7
;; set. A simple variable takes seven bytes after the program: its name, then a number or a string's descriptor.
;;
;; Out:  X, VARPTR = the variable's value, VALTYP = its type; for one read before it is set, X = <ZERO> and VARPTR stays
;; Errors: ?SN ERROR when no letter starts the name
PTRGET = $8A94

;; Finds or makes a variable, as <PTRGET> does, or with B nonzero makes an array, as DIM does.
;;
;; In:   A = the name's first character, B = <DIMFLG>
PTRGT2 = $8A97

PTRGT2_NAME = $8A99

PTRGET_SECOND = $8AAE

PTRGET_SKIP = $8AB0

PTRGET_TYPE = $8AB8

PTRGET_NAME = $8AC2

PTRGET_SEARCH = $8AD2

;; Tests for a letter.
;;
;; In:   A = the character
;; Out:  carry = clear for 'A'-'Z', or on the 200-E 'A'-$7E
ISLETC = $8ADF

ISLETC_DONE = $8AE7

PTRGET_NEW = $8AE8

PTRGET_FOUND = $8B19

PTRGET_DONE = $8B1B

;; -32768 in packed floating point.
M32768 = $8B1C

;; Moves past the current character, then evaluates an integer from 0 to 32767, as <POSINT> does.
NXTINT = $8B21

;; Evaluates an integer from 0 to 32767.
;;
;; Out:  D = the integer
;; Errors: ?FC ERROR when negative or too big
POSINT = $8B23

;; Converts FPA0, which must not be negative, to an integer, as <INTCNV> does.
POSCHK = $8B26

;; Converts FPA0 to an integer from -32768 to 32767.
;;
;; Out:  D = the integer
;; Errors: ?TM ERROR for a string, ?FC ERROR out of range
INTCNV = $8B2D

INTCNV_OK = $8B3E

;; Finds an array element, or with <DIMFLG> set makes the array: each subscript is evaluated and pushed, then
;; the arrays after the variables are searched. An array used before DIM is made with 11 elements to a
;; dimension.
;;
;; An array is its name, its size, the number of dimensions, each dimension's size, then five bytes an element.
;;
;; Out:  X, VARPTR = the element
;; Errors: ?BS ERROR for a subscript out of range or a different number of them, ?DD ERROR when DIM finds the
;;         array made
ARRAY = $8B44

ARRAY_SUBSCRIPT = $8B4B

ARRAY_SEARCH = $8B6D

ARRAY_FOUND = $8B7E

;; Raises ?BS ERROR: a subscript out of range.
BSERR = $8B8A

;; Raises ?FC ERROR: an illegal function call, such as an argument out of range.
FCERR = $8B8D

ARRAY_ERROR = $8B8F

ARRAY_NEW = $8B92

ARRAY_DIM = $8BA4

ARRAY_SIZE = $8BB0

ARRAY_CLEAR = $8BCF

ARRAY_ELEMENT = $8BE3

ARRAY_INDEX = $8BE9

ARRAY_STEP = $8BFC

ARRAY_DONE = $8C10

;; Multiplies <COEFPT> by a dimension's size, for an array's size or an element's place.
;;
;; In:   X = the array's dimension, less 5
;; Out:  D = the product
;; Errors: ?BS ERROR past 65535
ARYMUL = $8C11

ARYMUL_BIT = $8C1B

ARYMUL_NEXT = $8C29

ARYMUL_BS = $8C2E

;; Runs the MEM function: the free memory between the arrays and the stack.
MEM = $8C31

;; Returns B, 0-255, as a function's result.
;;
;; In:   B = the result
GIVB = $8C36

;; Returns D, -32768 to 32767, as a function's result.
;;
;; In:   D = the result
GIVABF = $8C37

;; Runs the STR$ function: a number as the text PRINT shows.
STR = $8C40

;; Reserves room in string space for a string, keeping X in <V4D>, as <STRSPA> does.
;;
;; In:   B = the length, X = kept
STRINI = $8C50

;; Reserves room in string space for a string and puts it in the temporary descriptor <STRDES>.
;;
;; In:   B = the length
;; Out:  X = the room
STRSPA = $8C52

;; Sets the temporary descriptor <STRDES>.
;;
;; In:   B = the length, X = the text
STRSET = $8C54

;; Scans the string that starts at X, as <STRLT2> does.
STRLX = $8C59

;; Scans a string in quotes, its quote at X, and pushes its descriptor.
;;
;; In:   X = the opening quote
STRLT2 = $8C5B

STRLT2_ENDS = $8C5D

;; Scans a string from X+1 to a zero or either terminator, then pushes its descriptor, copying it into string space
;; first when it is in a buffer. A closing quote is skipped.
;;
;; In:   X = the character before it, CHARAC and ENDCHR = the terminators
;; Out:  COEFPT = where the scan stopped
STRLT3 = $8C61

STRLT3_CHAR = $8C69

STRLT3_END = $8C76

STRLT3_BACK = $8C7A

STRLT3_DONE = $8C7C

;; Pushes the temporary descriptor <STRDES> onto the string descriptor stack, making it the value in FPA0.
;;
;; Errors: ?ST ERROR when the stack is full
PUTNEW = $8C92

PUTNEW_ERROR = $8C9B

PUTNEW_STORE = $8C9E

;; Reserves room for a string at the bottom of the strings in use, collecting garbage once when there is not
;; enough.
;;
;; In:   B = the length
;; Out:  X, FRESPC = the room
;; Errors: ?OS ERROR when there is not enough even then
GETSPA = $8CB3

GETSPA_TRY = $8CB5

GETSPA_FULL = $8CCB

;; Collects garbage: moves the strings still in use to the top of string space, leaving the room the others took
;; free. Each pass finds the highest string not yet moved, among the temporary descriptors, the variables and the
;; arrays, and moves it up.
GARBAG = $8CD7

GARBAG_PASS = $8CD9

GARBAG_TEMPS = $8CE6

GARBAG_VARS = $8CEE

GARBAG_VAR = $8CF0

GARBAG_ARRAYS = $8CF8

GARBAG_ARRAY = $8CFA

GARBAG_NEXT = $8CFC

GARBAG_ELEMENT = $8D10

GARBAG_SIMPLE = $8D18

GARBAG_CHECK = $8D1E

GARBAG_SKIP = $8D32

GARBAG_DONE = $8D34

GARBAG_MOVE = $8D35

;; Joins two strings for +.
;;
;; Errors: ?LS ERROR when the result is longer than 255
CAT = $8D55

CAT_ROOM = $8D70

;; Copies a string into the room at <FRESPC>.
;;
;; In:   B = its length, X = its descriptor
MOVSTR = $8D89

;; Copies B bytes from X into the room at <FRESPC>, and moves <FRESPC> past them.
;;
;; In:   B = the count, X = the bytes
MOVINS = $8D8B

MOVINS_LOOP = $8D90

MOVINS_COUNT = $8D94

;; Checks that the value is a string, then frees it, as <FREFAC> does.
FRESTR = $8D9A

;; Frees the string in FPA0, as <FRETMP> does.
FREFAC = $8D9D

;; Frees a string: drops its descriptor from the stack when it was the last pushed, and gives back its room when
;; it was the last made.
;;
;; In:   X = its descriptor
;; Out:  B = its length, X = its text
FRETMP = $8D9F

FRETMP_DONE = $8DB5

FRETMP_KEEP = $8DB8

;; Drops a descriptor from the string descriptor stack when it is the last pushed.
;;
;; In:   X = the descriptor
;; Out:  zero = set when dropped
FRETMS = $8DBB

FRETMS_DONE = $8DC6

;; Runs the LEN function: a string's length.
LEN = $8DC7

LEN_GIVE = $8DC9

;; Frees the string in FPA0 and gives its length.
;;
;; Out:  B = the length, X = the text, zero = set when empty
LENSTR = $8DCC

;; Runs the CHR$ function: a one-character string.
CHR = $8DD2

;; Makes a one-character string of the character in <FPA0>+3, as the function's result.
CHRSTR = $8DD5

CHRSTR_DONE = $8DE1

;; Pushes the temporary descriptor, as a function's string result.
STRDONE = $8DE3

;; Runs the ASC function: a string's first character code.
ASC = $8DE6

;; Gives the first character of the string in FPA0.
;;
;; Out:  B = the character
;; Errors: ?FC ERROR for an empty string
FIRSTC = $8DEA

;; Runs the LEFT$(s,n) function: the string's first n characters.
LEFT = $8DF1

LEFT_START = $8DF3

LEFT_LIMIT = $8DF4

;; Makes a string of part of another as a function's result.
;;
;; In:   A = where the part starts, B = its length, V4D = the string's descriptor
SUBSTR = $8DFB

;; Runs the RIGHT$(s,n) function: the string's last n characters.
RIGHT = $8E0E

;; Runs the MID$(s,start,n) function: n characters from the start'th, or to the end without n.
;;
;; Errors: ?FC ERROR for a start of 0
MID = $8E15

MID_START = $8E24

;; Takes the arguments the function call left on the stack for LEFT$, RIGHT$ and MID$, after checking for ).
;;
;; Out:  A, B = the number, V4D, X = the string's descriptor, zero = set when the number is 0
STRARG = $8E3B

FCERR2 = $8E4C

;; Moves past the current character, then evaluates a number from 0 to 255, as <GETBYT> does.
NXTBYT = $8E4F

;; Evaluates a number from 0 to 255.
;;
;; Out:  B, FPA0+3 = the number, A = the current character, as <GETCCH> leaves it
;; Errors: ?FC ERROR out of range
GETBYT = $8E51

;; Converts FPA0 to a number from 0 to 255, as <GETBYT> does.
BYTCHK = $8E54

;; Runs the VAL function: the number a string starts with, or 0.
VAL = $8E5C

;; Evaluates an address, then a comma and a number from 0 to 255, as POKE takes.
;;
;; Out:  BINVAL = the address, B = the number
ADRBYT = $8E7A

;; Checks for a comma, then evaluates a number from 0 to 255.
;;
;; Out:  B = the number
COMBYT = $8E7E

;; Evaluates an address, 0-65535.
;;
;; Out:  X = the address
;; Errors: ?FC ERROR out of range
GETADR = $8E83

;; Converts FPA0 to an address, as <GETADR> does.
ADRCHK = $8E86

;; Runs the PEEK function: the byte at an address.
PEEK = $8E96

;; Runs POKE address,value: stores a byte.
POKE = $8E9D

;; Runs LLIST: lists the program on the printer, as LIST does.
LLIST = $8EA4

;; Runs LIST, LIST n, LIST n-, LIST -m or LIST n-m: shows the program's lines in that range, then prompts.
LIST = $8EAA

LIST_DONE = $8EC9

LIST_ALL = $8ECA

LIST_RANGE = $8ECF

LIST_LINE = $8ED3

LIST_END = $8EDD

LIST_SHOW = $8EE5

LIST_TEXT = $8EFF

;; Expands a program line's tokens back into their words in the line input buffer, from <LINBUF>+1. A colon
;; before ELSE or ', which CRUNCH put there, is left out, and a token no table knows shows as !.
;;
;; In:   X = the line
;; Calls: RVEC24
DETOK = $8F08

DETOK_CHAR = $8F11

DETOK_BANG = $8F26

DETOK_PUT = $8F28

DETOK_TOKEN = $8F2C

DETOK_FIND = $8F37

DETOK_TABLE = $8F39

DETOK_SKIP = $8F47

DETOK_WORD = $8F4A

DETOK_COPY = $8F50

DETOK_STORE = $8F5A

DETOK_DONE = $8F66

;; Crunches the line at <CHARAD> into <LINBUF>: each reserved word, in BASIC's table or a cartridge's,
;; becomes its token, or $FF and a token for a function. ? becomes PRINT, and ' and ELSE get a colon before
;; them. A quoted string, a variable's name and what follows REM, ' or DATA stay as they are.
;;
;; Out:  D = the crunched line's length, with the two zeros after it and its line number,
;;       CHARAD = the line, less one
;; Calls: RVEC23
CRUNCH = $8F67

CRUNCH_STATEMENT = $8F6F

CRUNCH_CHAR = $8F73

CRUNCH_NAME_END = $8F88

CRUNCH_TEXT = $8F8A

CRUNCH_STORE = $8F98

CRUNCH_NEXT = $8FA0

CRUNCH_END = $8FA2

CRUNCH_QUESTION = $8FB1

CRUNCH_APOSTROPHE = $8FB9

CRUNCH_REST = $8FC2

CRUNCH_RAW = $8FC4

CRUNCH_QUOTE = $8FCC

CRUNCH_DIGIT = $8FD0

CRUNCH_WORD = $8FD8

CRUNCH_PASS = $8FE1

CRUNCH_TABLE = $8FE3

CRUNCH_TRY = $8FEC

CRUNCH_MATCH = $8FEE

CRUNCH_TWO = $9008

CRUNCH_TOKEN = $900C

CRUNCH_REM = $9014

CRUNCH_LOOP = $9018

CRUNCH_FUNCTIONS = $901A

CRUNCH_MISS = $9030

CRUNCH_SKIP = $9037

;; Runs PRINT: shows each item listed, numbers and strings; a comma moves to the next print zone, a semicolon
;; joins items, and TAB( moves to a column. A list that does not end with a comma, a semicolon or TAB( ends
;; the line.
;; PRINT @ starts at a screen position, and PRINT # writes to a device.
PRINT = $903D

PRINT_AT = $9044

PRINT_DEV = $904D

PRINT_COMMA = $9057

;; Prints the list of items that follows.
PRINTL = $905E

PRINTL_END = $9064

PRINTL_ITEM = $9066

PRINTL_STRING = $9081

PRINTL_SPACE = $9092

PRINTL_NEXT = $909D

;; Ends the line: prints a carriage return.
PRNTCR = $90A1

;; Starts a new line unless the device is at the start of one.
NEWLIN = $90A5

NEWLIN_DONE = $90AE

PRINTL_FIELD = $90AF

PRINTL_ANY = $90BE

PRINTL_ZONE = $90C0

PRINTL_TAB = $90C7

PRINTL_PAD = $90D7

PRINTL_SPACES = $90DB

PRINTL_SKIP = $90E0

;; Prints a message: the text from X+1 to a zero or a quote.
;;
;; In:   X = the text, less one
STROUT1 = $90E5

;; Prints the string in FPA0, freeing it.
STRPRT = $90E8

STRPRT_COUNT = $90EB

STRPRT_CHAR = $90EC

;; Prints a space.
OUTSPC = $90F5

;; Prints a question mark.
OUTQST = $90F8

;; Prints a character, as <PUTCHR> does.
;;
;; In:   A = the character
OUTCH = $90FA

;; Adds 0.5 to FPA0, as <FADDX> does.
ADDHLF = $90FD

;; Subtracts FPA0 from the packed number at X.
;;
;; In:   X = the number
;; Out:  FPA0 = the difference
FSUBX = $9102

;; The - operator: subtracts FPA0 from FPA1.
;;
;; Out:  FPA0 = the difference
FPSUB = $9105

;; Adds the packed number at X to FPA0.
;;
;; In:   X = the number
;; Out:  FPA0 = the sum
FADDX = $910B

;; The + operator: adds FPA1 to FPA0. The smaller is shifted right to line up with the larger, and added in
;; two's complement when their signs differ, and the sum is normalized and rounded.
;;
;; In:   B = FPA0's exponent
;; Out:  FPA0 = the sum
;; Errors: ?OV ERROR when it is too big
FPADD = $910E

FPADD_ALIGN = $9116

FPADD_SHIFT = $912B

FPADD_SUM = $9135

FPADD_ADD = $9144

FPADD_SIGN = $9161

;; Normalizes FPA0: shifts its mantissa left until bit 7 is set, taking the shifts from its exponent, then rounds
;; on the fifth byte.
NORMAL = $9165

NORMAL_BYTE = $9166

;; Sets FPA0 to zero.
ZEROF0 = $9182

ZEROF0_EXP = $9183

FPADD_DONE = $9187

FPADD_BYTES = $9188

NORMAL_BIT = $918D

NORMAL_TEST = $9198

FPADD_CARRY = $91A5

ROUND_UP = $91AF

;; Rounds FPA0 up when the carry is set.
ROUND = $91BB

ROUND_DONE = $91C1

;; Negates FPA0: its sign, and its mantissa in two's complement.
NEGFAC = $91C2

;; Complements FPA0's mantissa, then adds one.
COMMAN = $91C4

;; Adds one to FPA0's mantissa.
;;
;; Out:  zero = set when it overflowed to zero
INCMAN = $91CC

INCMAN_DONE = $91DA

;; Raises ?OV ERROR: a number too big.
OVERR = $91DB

;; Shifts the multiply's product, FPA2, right a whole byte, as <SHIFTR> does.
SHFTF2 = $91E0

SHIFTR_BYTE = $91E3

;; Shifts the mantissa after X right by -B bits: whole bytes, then bits.
;;
;; In:   B = minus the bits, X = the number's exponent, FPCARY = what fills from the left
;; Out:  A = the bits shifted out
SHIFTR = $91F7

SHIFTR_BIT = $9201

SHIFTR_LOW = $9203

SHIFTR_DONE = $920D

;; 1 in packed floating point.
FPONE = $920E

;; The logarithm's series, for <ODDPOL>: its degree, then four coefficients, highest first.
LOGCOF = $9213

;; The square root of 1/2, sqrt(2) and -1/2 in packed floating point.
FSQHLF = $9228

FSQTWO = $922D

FMHALF = $9232

;; The natural logarithm of 2 in packed floating point.
FLN2 = $9237

;; Runs the LOG function: the natural logarithm. With the number as m times 2^e, m between 1/2 and 1, the logarithm
;; is (e - 1/2 + log2(m * sqrt(2))) * ln 2, and log2 of m * sqrt(2) comes from a series in
;; (m * sqrt(2) - 1) / (m * sqrt(2) + 1).
;;
;; Errors: ?FC ERROR for zero or a negative number
LOG = $923C

;; Multiplies FPA0 by the packed number at X.
;;
;; In:   X = the number
;; Out:  FPA0 = the product
FMULX = $9273

;; The * operator: multiplies FPA0 by FPA1, a byte of FPA0 at a time, low byte first, into FPA2. The low bytes of
;; the product are kept in <VAB>-<VAE>, which RND uses.
;;
;; In:   B = FPA0's exponent
;; Out:  FPA0 = the product
;; Errors: ?OV ERROR when it is too big
FPMUL = $9275

;; Multiplies FPA0's mantissa by FPA1's, then normalizes.
FMULT = $9279

;; Adds FPA1 times one byte of FPA0 to FPA2, shifting FPA2 right a bit for each of the byte's bits.
;;
;; In:   B = the byte
MULBYT = $92A9

MULBYT_NONZERO = $92AD

MULBYT_BIT = $92AE

MULBYT_SHIFT = $92CB

MULBYT_DONE = $92D9

;; Unpacks the number at X into FPA1, and sets the result's sign.
;;
;; In:   X = the packed number
;; Out:  FPA1 = it, RESSGN = the product of the signs, B = FPA0's exponent
CONUPK = $92DA

;; Works out the exponent of a product or quotient: adds FPA1's exponent to FPA0's and sets the result's sign.
;; A result too small is zero, and the caller's work is skipped.
;;
;; In:   A = FPA1's exponent
;; Errors: ?OV ERROR when too big
MULDIV = $92F3

;; Handles a result out of range: zero when FPA0 is negative, ?OV ERROR when it is positive.
MULDIV_SIGN = $9307

MULDIV_ZERO = $930C

MULDIV_RANGE = $930E

OVERR2 = $9312

;; Multiplies FPA0 by 10: times 4, plus itself, times 2.
;;
;; Errors: ?OV ERROR when too big
MUL10 = $9315

MUL10_DONE = $9327

;; 10 in packed floating point.
FTEN = $9328

;; Divides FPA0 by 10.
DIV10 = $932D

;; Divides FPA1 by the packed number at X, which it unpacks into FPA0, as <FPDIV> does.
;;
;; In:   B = the result's sign, X = the divisor
DIVIDE = $9334

;; Divides the packed number at X by FPA0.
;;
;; In:   X = the dividend
FDIVX = $933A

;; The / operator: divides FPA1 by FPA0, comparing and subtracting a bit at a time into FPA2.
;;
;; In:   B = FPA0's exponent
;; Out:  FPA0 = the quotient
;; Errors: ?/0 ERROR when FPA0 is zero, ?OV ERROR when the quotient is too big
FPDIV = $933C

FPDIV_COMPARE = $934F

FPDIV_BIT = $9368

FPDIV_TEST = $9377

FPDIV_SHIFT = $937B

FPDIV_SUBTRACT = $9389

FPDIV_ROUND = $93A3

FPDIV_DONE = $93A7

;; Raises ?/0 ERROR: division by zero.
DV0ERR = $93B1

;; Moves FPA2's mantissa into FPA0's.
MOVF2 = $93B6

;; Unpacks the number at X into FPA0.
;;
;; In:   X = the packed number
;; Keeps: A
MOVFM = $93BF

;; Packs FPA0 into <V45>.
MOVV45 = $93D5

;; Packs FPA0 into <V40>.
MOVV40 = $93DA

;; Packs FPA0 into the variable at <VARDES>.
MOVVAR = $93DE

;; Packs FPA0 into five bytes at X: the exponent, then the mantissa with the sign in its top bit.
;;
;; In:   X = where
MOVMF = $93E0

;; Copies FPA1 into FPA0.
;;
;; Out:  A = the sign
MOVFA = $93F5

MOVFA_SIGN = $93F7

;; Copies FPA0 into FPA1.
;;
;; Out:  A = the exponent, zero = set when FPA0 is zero
MOVAF = $940A

;; Gives FPA0's sign.
;;
;; Out:  B = 0 when zero, 1 when positive, -1 when negative
SIGN = $9418

SIGN_FPA0 = $941C

SIGN_B = $941E

SIGN_DONE = $9424

;; Runs the SGN function: -1, 0 or 1 as the number is negative, zero or positive.
SGN = $9425

;; Makes B, a signed number, the value in FPA0.
;;
;; In:   B = the number
BTOFP = $9427

;; Makes the signed number in <FPA0>, its binary point after B less $80 bits, the value in FPA0.
;;
;; In:   B = the exponent
FLTD = $942D

FLTD_EXP = $9431

;; Runs the ABS function: the number without its sign.
ABS = $943E

;; Compares FPA0 with the packed number at X.
;;
;; In:   X = the number
;; Out:  B = 0 when equal, 1 when FPA0 is larger, -1 when smaller, zero = set when equal
FCOMP = $9441

FCOMP_SAME = $944B

FCOMP_DIFFER = $946E

;; Rounds FPA0 down to a 32-bit integer in its mantissa, two's complement when negative.
;;
;; Out:  FPA0..FPA0+3 = the integer
QINT = $9473

QINT_SHIFT = $9482

QINT_BITS = $948F

;; Runs the INT function: the largest whole number not greater than the number.
INT = $9499

QINT_ZERO = $94B4

INT_DONE = $94BC

;; Reads a number from the program's text at <CHARAD>: digits with a point and an exponent, E then a sign and
;; digits, signed or not.
;;
;; In:   A = the first character, carry = set when it is a digit
;; Out:  FPA0 = the number
FIN = $94BD

FIN_PLUS = $94DB

FIN_NEXT = $94DF

FIN_CHAR = $94E3

FIN_EXP_MINUS = $9501

FIN_EXP_NEXT = $9503

FIN_EXP_END = $9507

FIN_POINT = $950F

FIN_SCALE = $9513

FIN_DIVIDE = $951D

FIN_MULTIPLY = $9526

FIN_SIGN = $952D

FIN_DIGIT = $9534

;; Adds B, a signed number, to FPA0.
;;
;; In:   B = the number
FADDB = $9547

FIN_EXP_DIGIT = $9553

;; 99999999.9 in packed floating point.
FMAX9 = $9564

;; 999999999 in packed floating point.
FMAX10 = $9569

;; 1E9 in packed floating point.
FBILN = $956E

;; Prints <MSGIN> and the line being run, after an error's or BREAK's message.
INPRT = $9573

;; Prints a number from 0 to 65535, such as a line number.
;;
;; In:   D = the number
LINPRT = $957A

LINPRT_OUT = $9584

;; Turns FPA0 into the text PRINT shows, at <STRBUF>+3, as <FOUTU> does.
FOUT = $9587

;; Turns FPA0 into text: a space or a minus sign, then up to nine digits with a point where it falls, or a digit,
;; the point, the rest and an exponent E+nn or E-nn when the number is very large or small. Trailing zeros after
;; the point are left off.
;;
;; In:   U = where the text goes
;; Out:  X = <STRBUF>+3, the text, ended by a zero
FOUTU = $958A

FOUT_SIGN = $9592

FOUT_SCALE = $95AD

FOUT_LARGE = $95AF

FOUT_SMALL = $95B7

FOUT_DIVIDE = $95C6

FOUT_DIGITS = $95CD

FOUT_FORMAT = $95E4

FOUT_TABLE = $95F9

FOUT_DIGIT = $95FE

FOUT_STORE = $9620

FOUT_NEXT = $9632

FOUT_TRIM = $963A

FOUT_EXPONENT = $9646

FOUT_E = $9651

FOUT_TENS = $9659

FOUT_ZERO = $9666

FOUT_END = $9668

FOUT_DONE = $966A

FOUT_EXIT = $966D

;; 0.5 in packed floating point.
FHALF = $966E

;; The powers of ten FOUT takes the digits out with, as 32-bit integers, their signs alternating: -10^8, 10^7,
;; -10^6, 10^5, -10^4, 10^3, -10^2, 10 and -1.
FPWRTB = $9673

;; Runs the SQR function: the square root, as the number raised to the power 1/2.
;;
;; Errors: ?FC ERROR for a negative number
SQR = $9697

;; Raises FPA1 to the power FPA0: the ^ operator.
XPOWER = $96A0

XPOWER_BASE = $96AE

XPOWER_LOG = $96C9

;; Negates FPA0, unless it is zero.
NEGATE = $96DE

;; 1/ln 2, which turns a power of e into a power of 2, in packed floating point.
FLOG2E = $96E5

;; The series for 2^x between 0 and 1, for <POLY>: its degree, then eight coefficients, highest first.
EXPCOF = $96EA

;; Runs the EXP function: e raised to a power, as 2 raised to the power over ln 2. The whole part of that becomes
;; the exponent, and a series gives 2 raised to the fraction.
;;
;; Errors: ?OV ERROR when the result is too big; too small is zero
EXP = $9713

EXP_RANGE = $9721

EXP_INT = $9724

NEGATE_DONE = $9742

;; Evaluates an odd polynomial at FPA0: x times a polynomial in x squared, with the coefficients at X.
;;
;; In:   X = the coefficients, as <POLY> takes them
ODDPOL = $9743

;; Multiplies FPA0 by the packed number at X, as <FMULX> does.
MULX = $974F

;; Evaluates a polynomial at FPA0, with the coefficients at X, as <POLY> does.
POLYX = $9752

;; Evaluates a polynomial at FPA0 by Horner's rule: the coefficients at <COEFPT> are its degree, then the
;; coefficients from the highest power down, packed.
;;
;; Out:  FPA0 = the value
POLY = $9754

POLY_TERM = $975F

;; Runs the RND function: RND(n) a whole number from 1 to n; RND(0) a fraction from 0 to 1; and RND(-n) a
;; fraction that starts the sequence again from -n.
;;
;; Each number comes from the last: the seed times a constant, plus a constant, its low 32 bits kept.
RND = $9772

RND_INT = $978B

;; Makes the next random fraction, from 0 to 1, from the seed in <RVSEED>.
RND01 = $978E

;; Makes a random fraction from the mantissa in FPA0, and keeps it as the seed.
RNDNEW = $9798

;; The random numbers' multiplier.
RNDMUL = $97C7

;; Runs the COS function: the cosine of an angle in radians, as the sine of the angle plus pi/2.
COS = $97CB

;; Runs the SIN function: the sine of an angle in radians. The angle is reduced to a fraction of a turn, folded
;; into a quarter turn, then a series of odd powers gives the sine.
SIN = $97D1

SIN_NEGATE = $97FF

SIN_QUARTER = $9802

SIN_SERIES = $9810

SIN_POLY = $9813

;; Runs the TAN function: the tangent of an angle in radians, its sine over its cosine. The cosine reuses the end of
;; <SIN>, with the quadrant the sine found.
;;
;; Errors: ?OV ERROR when the cosine is zero
TAN = $9816

TAN_DIVIDE = $9838

TAN_COS = $983B

;; Half of pi in packed floating point.
FPIHLF = $983F

;; 2 times pi in packed floating point.
FTWOPI = $9844

;; 0.25 in packed floating point.
FQTR = $9849

;; The sine's series in turns, for <ODDPOL>: its degree, then six coefficients, highest first.
SINCOF = $984E

;; Two numbers nothing uses.
UNUSED = $986D

;; Runs the ATN function: the arctangent, in radians. Beyond 1 it is pi/2 less the arctangent of the reciprocal, so
;; the series always works below 1.
ATN = $9877

ATN_RANGE = $987F

ATN_SERIES = $988C

ATN_SIGN = $989D

ATN_NEGATE = $98A2

ATN_DONE = $98A5

;; The arctangent's series, for <ODDPOL>: its degree, then twelve coefficients, highest first.
ATNCOF = $98A6

;; Sets PLAY's volume, tempo, octave and note length, and DRAW's angle, scale and starting point in the middle of the
;; screen, to their defaults, for RUN and the cold start.
XVEC18 = $98E3

XVEC18_DONE = $98FF

;; Runs CSAVEM, from <CSAVE>: CSAVEM "name",start,end,exec saves memory from start to end as a machine language file
;; that runs from exec.
;;
;; Errors: ?FC ERROR when end is below start
CSAVEM = $9900

XCSAVE_BLOCK = $992B

XCSAVE_SIZE = $993C

XCSAVE_WRITE = $9945

;; Reads a comma and an address, and leaves the address on the stack, under the return address.
COMADR = $994A

;; Runs the FIX function: the number without its fraction, toward zero, where INT goes down.
FIX = $9956

FIX_INT = $995B

FIX_NEGATIVE = $995E

;; Runs EDIT: edits a program line one subcommand at a time, as Microsoft's BASICs do. A count may come before a
;; subcommand: n space moves right n characters, and n backspace left; nD deletes; nC changes; I inserts, X
;; inserts at the end, and H deletes the rest and inserts, until ENTER or ESC (or SHIFT-up arrow); nSc moves to the
;; nth c, and nKc deletes up to it; L shows the line and starts again at its start; A starts again from the line in
;; the program; ENTER and E keep the edited line, and Q leaves it as it was.
;;
;; Errors: ?UL ERROR when the line does not exist
EDIT = $9965

EDIT_LINE = $996A

EDIT_START = $997F

EDIT_COMMAND = $998E

EDIT_COUNT = $998F

EDIT_KEY = $99A2

EDIT_L = $99AF

EDIT_LIST = $99B3

EDIT_ENTER_INSERT = $99BC

EDIT_ENTER = $99BE

EDIT_SAVE = $99C4

EDIT_E = $99CF

EDIT_OTHER = $99DD

;; Runs EDIT's space, D, I, X, H, C, backspace, K and S subcommands; any other key does nothing.
;;
;; In:   A = the subcommand, B = its count, X = the cursor
EDIT_SPACE = $99E1

;; Shows the rest of the line from the cursor, moving the cursor to its end.
EDIT_REST = $99E6

EDIT_SHOW = $99E8

EDIT_SHOW_DONE = $99F4

EDIT_D = $99F5

EDIT_DELETE = $99F9

;; Removes the character at the cursor, moving the rest of the line left.
;;
;; In:   X = the cursor
EDIT_REMOVE = $9A03

EDIT_REMOVE_NEXT = $9A07

EDIT_I = $9A10

EDIT_EXTEND = $9A25

EDIT_INSERT = $9A27

EDIT_C = $9A41

EDIT_CHANGE = $9A45

EDIT_CHANGE_STORE = $9A50

EDIT_DONE = $9A57

EDIT_INSERT_CHAR = $9A58

EDIT_INSERT_ROOM = $9A60

EDIT_INSERT_END = $9A62

EDIT_INSERT_MOVE = $9A66

EDIT_BS = $9A78

EDIT_BACK = $9A7C

;; Moves the cursor left one character, unless it is at the line's start.
EDIT_LEFT = $9A82

EDIT_OUT = $9A8B

EDIT_K = $9A8E

EDIT_FIND = $9A97

EDIT_FIND_NEXT = $9A9D

EDIT_FIND_KILL = $9AAB

EDIT_FIND_CHECK = $9AAE

EDIT_FIND_DONE = $9AB7

;; Waits for a key for EDIT, ignoring keys above $7E and, but on the 200-E with its accented vowels, control keys other
;; than ENTER, ESC and backspace. SHIFT-up arrow is ESC.
;;
;; Out:  A = the key, carry = set for a character to store
EDTKEY = $9AB9

EDTKEY_CHECK = $9AC6

EDTKEY_DONE = $9AD4

;; Runs TRON: shows each line's number in brackets, or parentheses on the 200-E, as it runs.
TRON = $9AD9

;; Runs TROFF: stops TRON.
TROFF = $9ADA

;; Runs the POS function: the column a device's output is at, 0 for the screen's left edge.
;;
;; In:   FPA0 = the device number
POS = $9ADE

;; Runs the VARPTR function: the address of a variable's value, or of an array's start. The variable must already
;; exist, since making it would move the arrays.
;;
;; Errors: ?FC ERROR when the variable does not exist yet
VARPT = $9AF4

;; Runs MID$(s$,start,length)=t$: replaces part of a string variable with another string's characters, in place.
;; The variable keeps its length: no more of t$ goes in than length, or than the variable has from start.
;;
;; A string whose text is still in the program, as a literal assigned to it, is copied into string space first,
;; so the program is not changed.
;;
;; Errors: ?FC ERROR when start is 0 or past the string's end
MIDSTR = $9B0C

MIDSTR_COPY = $9B21

MIDSTR_START = $9B33

MIDSTR_LENGTH = $9B44

MIDSTR_FC = $9B5A

MIDSTR_ROOM = $9B5D

MIDSTR_PLACE = $9B64

MIDSTR_MOVE = $9B75

MIDSTR_DONE = $9B7C

;; Evaluates a string expression and frees its temporary string, ready to use.
;;
;; Out:  B = its length, X = its text
FRMSTR = $9B7E

;; Runs the STRING$(n,c) function: n copies of a character, given as its code or as a string's first character.
STRING = $9B84

STRING_FIRST = $9B9E

STRING_MAKE = $9BA1

STRING_FILL = $9BAC

STRING_DONE = $9BB1

;; Runs the INSTR([start,]s$,t$) function: where t$ first appears in s$ at or after start (1 by default), or 0
;; when it does not. An empty t$ is found at start, unless start is past s$'s end.
;;
;; Errors: ?FC ERROR when start is 0
INSTR = $9BB4

INSTR_SEARCH = $9BD2

INSTR_TRY = $9BF4

INSTR_COMPARE = $9C03

INSTR_FOUND = $9C0C

INSTR_NONE = $9C0F

INSTR_NEXT = $9C15

HEXOCT = $9C1B

HEXOCT_OCTAL_DIGIT = $9C30

HEXOCT_OCTAL = $9C3A

HEXOCT_OCTAL_CHECK = $9C3C

;; Returns the 16-bit number at <FPA0>+2 as the result, from 0 to 65535.
GIVINT = $9C3E

HEXOCT_HEX = $9C4F

HEXOCT_HEX_DIGIT = $9C5E

;; Shifts the value left a digit's bits and adds the digit.
;;
;; In:   A = the digit's character, B = its bits, X = the value
;; Errors: ?OV ERROR past 16 bits
HEXOCT_SHIFT = $9C64

XVEC19_DONE = $9C75

;; Raises ?ID ERROR in direct mode.
NODIRECT = $9C76

NODIRECT_ERROR = $9C7E

;; Runs DEF FN: DEF FNname(variable)=expression keeps where the expression is, and the variable, in the function's
;; variable, then skips the rest of the statement. DEF USR goes to <DEFUSR>.
;;
;; Errors: ?ID ERROR in direct mode
DEF = $9C81

;; Reads FN and a function's name, and finds or makes its variable: the name with bit 7 set in its first character,
;; so it is apart from the variables.
;;
;; Out:  X, V4B = the function's variable
FNNAME = $9CB1

FNNAME_NUMBER = $9CC1

;; Calls a function DEF FN made: evaluates its argument, gives the value to the function's variable, evaluates its
;; expression, then gives the variable back the value it had.
;;
;; Errors: ?UF ERROR when the function is not defined
FNCALL = $9CC4

FNCALL_DONE = $9CFF

;; Runs DEF USRn=address: sets where USRn calls, for n from 0 to 9.
DEFUSR = $9D00

;; Reads the digit after USR, 0 if there is none, and finds its address in the USR table at <USRADR>.
;;
;; The Dragon 32 reads the next character first, which is right for DEF USR, but a call is already at its digit and
;; loses it, a mistake: USR1(x) calls USR0, and a program has to write USR01(x).
;;
;; Out:  X = the address's place
USRSLOT = $9D0D

USRSLOT_NUMBER = $9D18

;; Calls USRn(argument): evaluates the argument and calls the machine language routine DEF USRn set, by returning
;; into it.
;;
;; Out:  A = the argument's type, as <VALTYP>; X = FPA0's exponent for a number, or a string's descriptor
USRCALL = $9D1D

USRCALL_DONE = $9D34

;; Reads = and a 16-bit address.
;;
;; Out:  X = the address
EQADR = $9D35

;; The IRQ handler: on the field sync interrupt, 50 times a second or 60 on the Tano, counts TIMER
;; up, and PLAY's and SOUND's timers down.
XIRQSV = $9D3D

XIRQSV_TEST = $9D40

XIRQSV_FIELD = $9D43

XIRQSV_TIMER = $9D46

;; Runs TIMER=n: sets the timer, which counts the video's fields, fiftieths of a second or sixtieths on the Tano.
TIMEQ = $9D51

;; Runs the TIMER function: the video's fields counted since it was set, from 0 to 65535.
TIMER = $9D59

;; Runs DEL n, DEL n-m and DEL n-: deletes a line, or the lines from n to m, or from n to the end. With no line n,
;; the deleting starts at the next line after it.
;;
;; Errors: ?FC ERROR with no line number
DEL = $9D61

DEL_END = $9D7D

DEL_FIRST = $9D81

DEL_NEXT = $9D84

DEL_MOVE = $9D90

;; Reads a line number, which must end the statement.
;;
;; Out:  BINVAL = the number
LINNUM = $9D9F

MOVPRG_BYTE = $9DA5

;; Moves the program down: the bytes from U up to the variables' start go to X, and the variables start after them.
;;
;; In:   U = the first byte to keep, X = where it goes
MOVPRG = $9DA9

MOVPRG_DONE = $9DB0

;; Runs LINE INPUT [#device,]["prompt";]v$: reads a whole line, commas and quotes and all, into a string variable.
;;
;; Errors: ?ID ERROR in direct mode
LINEINPUT = $9DB1

LINEINPUT_PROMPT = $9DC3

LINEINPUT_READ = $9DD2

LINEINPUT_VARIABLE = $9DD9

;; Reads a line number for RENUM.
;;
;; Out:  X, BINVAL = the number
RENUM_NUMBER = $9DED

;; Finds the first line to renumber, or the line with the number in X.
;;
;; Out:  X = the line, or the next line after the number
RENUM_OLD = $9DF3

RENUM_FIND = $9DF5

;; Runs RENUM [new][,[old][,step]]: renumbers the lines from old (the first line, by default) to the end, as new
;; (10), new + step (10), and so on, and every GOTO, GOSUB, THEN and ELSE that names them. A line a reference names
;; that does not exist is reported as UL, and the reference keeps its number.
;;
;; The references are first packed in place as five bytes, 1 and then the number with its zero bytes flagged, so
;; they can be found and changed whatever their length; at the end they are turned back into text.
;;
;; Errors: ?FC ERROR when step is 0, when new is not past every line that is not renumbered, or when a number
;; would pass 63999
RENUM = $9DFA

RENUM_OLDARG = $9E11

RENUM_STEPARG = $9E1E

RENUM_END = $9E2B

RENUM_START = $9E2E

;; Gives the lines from the first to renumber their new numbers, or with RENUM_CHECK only checks that every new
;; number is below 64000.
;;
;; Errors: ?FC ERROR past 63999
RENUM_CHECK = $9E58

RENUM_LINES = $9E59

RENUM_LINES_NEXT = $9E62

RENUM_LINES_LINK = $9E68

RENUM_FC = $9E74

;; Returns from the caller when X is at the program's end, the zero link after its last line.
;;
;; In:   X = a line
PRGEND = $9E77

PRGEND_DONE = $9E81

;; Goes through every packed reference once: 1, a line number not looked up yet, becomes 2 and the address of the
;; line it names, or 3 when there is no such line; 2 becomes 1 and the named line's number, which is its new number
;; by now.
RENUM_REFS = $9E82

RENUM_REFS_LINE = $9E86

RENUM_REFS_SKIP = $9E8A

RENUM_REFS_NEXT = $9E8C

RENUM_REFS_MISSING = $9E9D

RENUM_REFS_FIND = $9EA3

RENUM_REFS_LOW = $9EAA

RENUM_REFS_SEARCH = $9EB1

RENUM_REFS_STORE = $9EB8

RENUM_REFS_NEW = $9EC4

;; Packs each line number after GOTO, GOSUB, THEN and ELSE, and those in ON ... GOTO and GOSUB lists, as 1, the
;; number's high byte, 1 or 2 when it is zero, the low byte, and 1 or 2, moving the program to fit.
RENUM_PACK = $9ECE

RENUM_PACK_LINE = $9ED2

RENUM_PACK_START = $9ED6

RENUM_PACK_SKIP = $9EDA

RENUM_PACK_AT = $9EDC

RENUM_PACK_NEXT = $9EDE

RENUM_PACK_CHECK = $9EE0

RENUM_PACK_NUMBER = $9F04

RENUM_PACK_ON = $9F08

RENUM_PACK_DIGITS = $9F0C

RENUM_PACK_BACK = $9F15

RENUM_PACK_ROOM = $9F32

RENUM_PACK_STORE = $9F46

RENUM_PACK_LOW = $9F58

RENUM_PACK_DONE = $9F62

;; Turns each packed reference back into its number's digits, moving the program to fit, and reports each
;; reference to a line that does not exist as UL number IN line.
RENUM_TEXT = $9F6C

RENUM_TEXT_LINE = $9F70

RENUM_TEXT_NEXT = $9F7B

RENUM_TEXT_CHECK = $9F7D

RENUM_TEXT_NUMBER = $9F9F

RENUM_TEXT_COPY = $9FAF

RENUM_TEXT_CLOSE = $9FBA

;; RENUM's message for a line that does not exist, ended by a zero.
RENUM_UL = $9FCA

;; The Dragon 64's MEM: the free memory as a number from 0 to 65535, where the Dragon 32's shows more than 32767 as
;; negative.
MEM64 = $9FCE

;; The Dragon 64's VARPTR, whose result comes here as D: a number from 0 to 65535.
GIVADR = $9FD0

;; The codes of the keys whose shifted codes follow no pattern, unshifted and then shifted.
CONTAB = $9FD9

;; The sign-on message, ended by a zero.
SIGNON = $9FF5

;; The ROM calls, at the Color Computer's addresses: each holds the address of a routine, so a program calls one
;; with `JSR [POLCAT]`, and its machine code can run on both computers. The 64K mode has them at $E000 instead.
;;
;; See: <KEYIN_ENTRY>, <PUTCHR>, <CASON_ENTRY>, <GETBLK>, <SNDBLK>, <GETJOY_ENTRY>, <WRLDR_ENTRY>
POLCAT = $A000

;; Inherit: <POLCAT>
CHROUT = $A002

;; Inherit: <POLCAT>
CSRDON = $A004

;; Inherit: <POLCAT>
BLKIN = $A006

;; Inherit: <POLCAT>
BLKOUT = $A008

;; Inherit: <POLCAT>
JOYIN = $A00A

;; Inherit: <POLCAT>
WRTLDR = $A00C

;; Runs the HEX$ function: a number from 0 to 65535 as hex digits, without leading zeros.
HEXDOL = $A00E

HEXDOL_DIGIT = $A016

HEXDOL_SHIFT = $A01B

HEXDOL_SHOW = $A030

HEXDOL_STORE = $A038

HEXDOL_NEXT = $A03C

;; Runs DLOAD and DLOADM: DLOAD["name"][,baud] loads a BASIC program in text from a host computer through the
;; serial port, as if its lines were typed; DLOADM["name"][,baud][,offset] loads a machine language file, as
;; CLOADM does. The baud is <SERSET>'s number for it, 0 to 6, and stays set. The Dragon 32 has no serial port, and
;; refuses any. On the others it always ends in ?IO ERROR: see <DLRECV>.
;;
;; The program arrives through console in, as device -3, a block at a time from <DLOPEN>.
;;
;; Errors: ?FC ERROR for a baud there is not, ?FM ERROR when the file is not of the kind asked for, ?NE ERROR when
;;         the host has no such file
DLOAD = $A049

DLOAD_KIND = $A04C

DLOAD_NAME = $A058

DLOAD_OPEN = $A070

DLOAD_FM = $A08B

;; Runs CLOADM, from <CLOAD>: a machine language file saved without gaps is read by <CLOADM_OFFSET>, and one saved
;; in blocks with gaps is read here, as <XCLOAD_TYPE> reads DLOADM's.
CLOADM = $A08E

;; Loads a machine language file through console in: records of a zero, a length and an address, then the bytes,
;; until one of $FF, an unused length and the address to run, which goes in <EXECJP>. Each address is offset by
;; the number after a comma, if there is one.
;;
;; In:   A = the file's type, B = its text flag
;; Errors: ?FM ERROR unless it is binary machine language; ?IO ERROR when a byte does not stay in RAM
XCLOAD_TYPE = $A0A9

XCLOAD_OFFSET = $A0BA

XCLOAD_RECORD = $A0BF

XCLOAD_BYTE = $A0D5

;; Reads a 16-bit word through console in, high byte first.
;;
;; Out:  D = the word
BINWORD = $A0E3

BINBYTE_SWAP = $A0E5

BINBYTE_DONE = $A0E9

;; Reads a byte through console in.
;;
;; Out:  A = the byte
;; Errors: ?IO ERROR at the file's end
BINBYTE = $A0EA

BINBYTE_IO = $A0F1

;; Asks the host for the file named in <CFNBUF> and reads its first block.
;;
;; Out:  A = the file's type, B = its text flag
;; Errors: ?NE ERROR when the host has no such file, but <DLFILE> ends in ?IO ERROR first
DLOPEN = $A0F4

DLOPEN_NE = $A101

;; Reads the next block of the file into the cassette buffer, for console in.
DLNEXT = $A106

;; Reads a block of the file into the cassette buffer, and sets the buffer's count and pointer for console in.
;;
;; In:   U = the block's number
DLBLOCK = $A108

;; Asks the host for a file: sends $8A, which the host echoes, then the name and a checksum, which the host
;; acknowledges with $C8, then reads the file's type and text flag and their checksum. Each step is tried again
;; when it fails, up to five times.
;;
;; Out:  A = the file's type, $FF when there is no such file; B = its text flag
;; Errors: ?IO ERROR after five failures
DLFILE = $A115

DLFILE_RETRY = $A11C

DLFILE_ASK = $A11E

DLFILE_NAME = $A127

;; Counts a failed try; after five, tells the host to stop with $BC.
;;
;; In:   Y = the transfer's frame
;; Errors: ?IO ERROR after five failures
DLRETRY = $A149

;; Sends a byte and waits for the host to echo it.
;;
;; In:   A = the byte
;; Out:  zero = set when the echo matches
DLSEND = $A159

DLSEND_DONE = $A161

;; Sends the checksum and waits for the host's $C8.
;;
;; Out:  zero = set when it came
DLSUM = $A163

DLSUM_DONE = $A16B

;; Reads the host's checksum and checks it against the bytes read.
;;
;; Out:  A = zero, and zero = set, when they agree
DLCHECK = $A16C

;; Reads a byte, adding it to the checksum.
;;
;; The code takes a clear zero flag as a timeout, but <SERIN> has none, and leaves the flags as they were on entry. So
;; <DLREAD>, which reads a block's bytes with the flag clear, always finds one.
;;
;; Out:  A = the byte, zero = as it was on entry
DLRECV = $A173

;; Reads a 128-byte block of the file: sends $97, which the host echoes, then the block's number as two 7-bit bytes
;; and a checksum, then reads the count of the block's bytes the file uses, the 128 bytes and their checksum. Each
;; step is tried again when it fails, up to five times.
;;
;; In:   U = the block's number, X = where it goes
;; Out:  A = the bytes of it the file uses
;; Errors: ?IO ERROR after five failures
DLREAD = $A17E

DLREAD_RETRY = $A18B

DLREAD_ASK = $A18D

DLREAD_BYTE = $A1A9

;; Sends a byte, starting a new checksum, then reads the answer.
;;
;; In:   A = the byte
DLXFER = $A1BA

;; Sends a byte to the serial port, and works it into the checksum at 1,Y.
RSOUTSUM = $A1C1

;; Sends a byte to the serial port.
;;
;; In:   A = the byte
RSOUT = $A1C9

;; PRINT USING's ! field: the string's first character.
USING_ONE = $A1CC

;; Prints a string item in a field of VD9 characters: its first characters, padded with spaces.
;;
;; In:   B = the format's characters left, before this field's last
USING_STRING = $A1D0

USING_PAD = $A1F4

;; PRINT USING's %spaces% field: as many characters as the field is wide, the two % signs included. A % without
;; its closing % is printed as itself.
USING_SPACES = $A1FE

USING_SPACES_NEXT = $A206

USING_SPACES_NONE = $A217

;; Prints a format character that is not part of a field.
USING_LITERAL = $A21D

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
USING = $A225

USING_AGAIN = $A236

USING_FORMAT = $A23C

USING_FC = $A242

USING_TEXT = $A245

USING_FIELD = $A247

USING_CHAR = $A249

USING_END = $A260

USING_LINE = $A266

USING_FREE = $A26B

USING_PLUSSIGN = $A270

USING_OTHER = $A27D

USING_PAIR = $A289

USING_DOLLAR = $A2A8

USING_SECOND = $A2AE

USING_NUMBER = $A2B2

USING_LEFT = $A2B4

USING_POINT = $A2CF

USING_RIGHT = $A2DD

USING_EXP = $A2E8

USING_SIGN = $A302

USING_TRAIL = $A31D

USING_ITEM = $A324

USING_NEXT = $A341

USING_SEMI = $A352

USING_RESUME = $A354

;; Prints a + that turned out not to start a number's field.
USING_PLUS = $A366

USING_PLUS_DONE = $A371

;; Formats FPA0 for a PRINT USING number field, as <VDA>, <VD9> and <VD8> describe it, in the string buffer from
;; <STRBUF>+4: the sign or a space, then the digits with the point, commas, dollar sign, fill and exponent the
;; field asks for. A number too wide for the field, or of a billion or more without an exponent, gets % before it.
;;
;; Out:  X = the text, from <STRBUF>+3 or after
PUFOUT = $A373

PUFOUT_SIGN = $A380

PUFOUT_STORE = $A388

PUFOUT_END = $A39F

PUFOUT_OVER = $A3A3

PUFOUT_FIXED = $A3B1

PUFOUT_SCALED = $A3BA

PUFOUT_RIGHT = $A3DE

PUFOUT_FINISH = $A3E2

PUFOUT_TRIM = $A3EE

PUFOUT_LEAD = $A3F3

PUFOUT_SIGNS = $A40A

PUFOUT_PUTBACK = $A424

PUFOUT_TOOWIDE = $A42C

PUFOUT_DONE = $A437

;; Checks for a decimal digit.
;;
;; In:   A = the character
;; Out:  carry = clear for a digit
DIGCHK = $A438

DIGCHK_DONE = $A440

PUFOUT_SMALL = $A441

PUFOUT_SMALL_ADD = $A446

PUFOUT_SMALL_SHIFT = $A44B

PUFOUT_SMALL_DIV = $A44D

PUFOUT_SMALL_DIGITS = $A459

ZEROS_ONE = $A470

;; Puts zeros in the buffer.
;;
;; In:   A = how many, U = where
ZEROS = $A478

PUFOUT_TINY = $A47C

PUFOUT_DIGITS = $A48D

PUFOUT_DIGITS_RIGHT = $A496

;; Formats an exponent field: the digits scaled to fill the places, then E, the exponent's sign and two digits.
PUFOUT_EXP = $A49B

PUFOUT_EXP_PLACES = $A4A4

PUFOUT_EXP_ADD = $A4A9

PUFOUT_EXP_SIGN = $A4B7

PUFOUT_EXP_DIV = $A4BE

PUFOUT_EXP_POINT = $A4CA

PUFOUT_EXP_LEFT = $A4CF

PUFOUT_EXP_VALUE = $A4E8

PUFOUT_EXP_SHOW = $A4F5

PUFOUT_EXP_DIGITS = $A4FD

PUFOUT_EXP_TENS = $A505

;; Fills the field's leading zeros with spaces, or with asterisks for **, and puts the dollar sign and a sign before
;; the digits.
;;
;; Out:  A = nonzero when the sign goes after the digits, B = the sign or the fill
PUFILL = $A513

PUFILL_START = $A52C

PUFILL_NEXT = $A52E

PUFILL_ZERO = $A544

PUFILL_DOLLAR = $A548

PUFILL_SIGN = $A552

PUFILL_DONE = $A55A

;; Scales FPA0 to nine digits before its point, between 99999999.9 and 999999999, counting the powers of ten in
;; <V47>.
PUSCALE = $A55B

PUSCALE_BIG = $A55E

PUSCALE_DIV = $A572

PUSCALE_HIGH = $A577

PUSCALE_LOW = $A57F

PUSCALE_DONE = $A58E

;; Rounds FPA0 to a whole number and puts its nine digits in the buffer, with the point and commas as <PUPOINT>
;; counts them, as <FOUT> does.
;;
;; In:   U = where
PUDIGS = $A590

PUDIGS_NEXT = $A59F

PUDIGS_ADD = $A5A1

PUDIGS_DIGIT = $A5C3

;; Counts a digit toward the point, putting the point there, and a comma every three digits when there are commas.
PUPOINT = $A5D7

;; Puts the point in the buffer, keeping where it is in <VARPTR>.
PUPOINT_HERE = $A5DB

PUPOINT_COMMA = $A5E4

PUPOINT_DONE = $A5F0

;; Starts the counts for <PUPOINT>: the digits before the point, and when there are commas, where the first comma
;; goes.
PUCOUNT = $A5F1

PUCOUNT_MOD = $A5F8

PUCOUNT_DONE = $A608

PUZEROS_ONE = $A609

;; Puts zeros in the buffer, counting them toward the point as <PUPOINT> does.
;;
;; In:   A = how many
PUZEROS = $A60F

PUZEROS_DONE = $A61C

;; Finds the routine that turns a point into its byte and pixel mask for the current PMODE.
;;
;; Out:  U = the routine
PIXRTN = $A61D

;; Finds the byte and pixel mask of the point <HORBEG>, <VERBEG> on the graphics page.
;;
;; Out:  X = the byte, A = the pixel's bits
PIXADR = $A626

;; The routines <PIXADR> uses, for each PMODE: the two-color modes 0, 2 and 4 have eight pixels a byte, the
;; four-color modes 1 and 3 four.
PIXTAB = $A62A

;; Finds a point's byte and mask in a two-color mode.
;;
;; Out:  X = the byte, A = the pixel's bit
PIXADR2 = $A634

;; Finds a point's byte and mask in a four-color mode.
;;
;; Out:  X = the byte, A = the pixel's two bits
PIXADR4 = $A650

;; The pixels' bits in a byte, left to right, in the two-color modes and in the four-color modes.
PIXMASK2 = $A66B

PIXMASK4 = $A673

;; Moves a pixel's byte down a row.
;;
;; In:   X = the byte
PIXDOWN = $A677

;; Moves a pixel right one, in a two-color mode.
;;
;; In:   X = the byte, A = the pixel's bit
PIXRIGHT2 = $A67B

PIXRIGHT2_BYTE = $A67F

PIXRIGHT2_DONE = $A681

;; Moves a pixel right one, in a four-color mode.
;;
;; In:   X = the byte, A = the pixel's bits
PIXRIGHT4 = $A682

;; Reads a point, x and then a comma and y, as screen coordinates, limited to 255 and 191.
;;
;; In:   Y = where it goes: <HORBEG>, or <HOREND> through <GETXY_LIMIT>
GETXY = $A68A

GETXY_LIMIT = $A691

GETXY_HORIZONTAL = $A697

GETXY_STORE = $A6A5

;; Reads a point, as <GETXY> does, then scales it for the PMODE.
GETXYS = $A6A8

;; Scales the point <HORBEG>, <VERBEG> from screen coordinates, 256 by 192, to the PMODE's pixels: half as many
;; rows in PMODEs 0 and 1, half as many columns in PMODEs 0 to 3.
GRSCALE = $A6AB

;; Scales the point at U, as <GRSCALE> does.
GRSCALE_AT = $A6AE

GRSCALE_HORIZONTAL = $A6BA

GRSCALE_DONE = $A6C6

;; Runs the PPOINT(x,y) function: the color of a point on the graphics page, 0 to 8.
PPOINT = $A6C7

PPOINT_FOUR = $A6D7

PPOINT_COLOR = $A6DF

PPOINT_DONE = $A6E4

PPOINT_TWO = $A6E9

;; Runs PSET(x,y[,c]): sets a point to the foreground color, or to c.
PSET = $A6EF

;; Runs PRESET(x,y): sets a point to the background color.
PRESET = $A6F3

PSET_FLAG = $A6F4

;; Sets a pixel to the working color <ALLCOL>, noting in <CHGFLG> when that changed it.
;;
;; In:   X = the byte, A = the pixel's bits
PIXSET = $A705

;; Reads LINE's points, (x1,y1)-(x2,y2), into <HORBEG> and <HOREND>; with -(x2,y2) the line starts at the last
;; one's end, <HORDEF>.
;;
;; In:   A = the character after LINE
LINEXY = $A71D

LINEXY_END = $A72C

;; Reads a point in parentheses into <HORBEG>.
PARXY = $A740

PARXY_DONE = $A746

;; Runs LINE (x1,y1)-(x2,y2),PSET|PRESET[,B|,BF]: draws a line, or with B a box, or with BF a filled box, in the
;; foreground color for PSET or the background for PRESET. LINE INPUT goes to <LINEINPUT>.
LINE = $A749

LINE_POINTS = $A75C

LINE_PRESET = $A777

;; Scales LINE's two points for the PMODE.
LINESCALE = $A7AE

LINE_FILL = $A7B7

LINE_FILL_UP = $A7BE

LINE_FILL_ROW = $A7C0

LINE_FILL_NEXT = $A7C2

LINE_FILL_DONE = $A7D1

;; Draws a horizontal line from <HORBEG> to <HOREND> at <VERBEG>.
HLINE = $A7D2

HLINE_START = $A7DF

;; Sets pixels in a line, moving with the routine in U after each.
;;
;; In:   X, A = the first pixel, Y = how many, U = the routine that moves along
PLOTLINE = $A7EC

VLINE_DROP = $A7FA

;; Draws a vertical line from <VERBEG> to <VEREND> at <HORBEG>.
VLINE = $A7FC

VLINE_START = $A809

;; The routines that move a pixel right one, for each PMODE.
RIGHTTAB = $A818

;; Finds the routine that moves a pixel right one in the current PMODE.
;;
;; Out:  U = the routine
RIGHTRTN = $A822

;; Finds the routine that moves a pixel down a row.
;;
;; Out:  U = the routine
DOWNRTN = $A82B

;; Draws a line from <HORBEG>, <VERBEG> to <HOREND>, <VEREND> by stepping along the longer axis, and along the
;; shorter one whenever the error built up passes the longer one's length.
DLINE = $A82F

DLINE_X = $A840

DLINE_MAJOR = $A84F

DLINE_START = $A85A

DLINE_ERROR = $A86B

DLINE_POINT = $A870

DLINE_DONE = $A890

;; Steps <HORBEG> right one.
INCX = $A894

;; Steps <VERBEG> down one.
INCY = $A89B

;; Steps <HORBEG> left one.
DECX = $A8A2

;; Steps <VERBEG> up one.
DECY = $A8A9

;; Sets <VD3>, <VD5> to the graphics page's last point, 255,191, scaled for the PMODE.
GRLIMIT = $A8B0

;; Runs PCLS[c]: clears the graphics page to a color, or to the background color.
PCLS = $A8C0

PCLS_FILL = $A8C4

PCLS_BYTE = $A8C9

PCLS_BACK = $A8D0

;; Runs COLOR [foreground][,background]: sets the colors graphics draw in.
COLOR = $A8D4

COLOR_BACK = $A8E0

COLOR_DONE = $A8E7

;; Reads a color, 0 to 8, as the bits a pixel holds for it in the current PMODE.
;;
;; Out:  B = the pixel's bits in its lowest two, A = 8 for colors 5 to 8, the second color set
;; Errors: ?FC ERROR above 8
GETCOLOR = $A8E8

;; Turns a color, 0 to 8, into the bits a pixel holds for it, as <GETCOLOR> does.
CHKCOLOR = $A8EB

CHKCOLOR_MODE = $A8FA

CHKCOLOR_ALL = $A904

CHKCOLOR_FOUR = $A906

CHKCOLOR_DONE = $A907

CHKCOLOR_TWO = $A909

;; Sets the working color for PSET and PRESET, and reads a color after the point when there is one.
PSETCOLOR = $A90F

PSETCOLOR_DONE = $A926

;; Sets the working color: the foreground for PSET, the background for PRESET, as <SETFLG> says.
SETWORK = $A928

;; Sets the working color.
;;
;; In:   B = the pixel's bits
SETWORK_COLOR = $A930

;; Shows the graphics page, or with zero set the text screen.
SETSCREEN = $A938

;; Shows the text screen: the SAM's text mode and the page at <VIDRAM>, and the VDG's text mode.
TEXTSCREEN = $A93A

;; Shows the graphics page: the VDG's mode for the PMODE and the color set, and the SAM's mode and page.
GRAPHSCREEN = $A95D

GRAPHSCREEN_MODE = $A985

;; Sets the SAM's video mode bits, V0 to V2.
;;
;; In:   A = the mode
SAMMODE = $A989

;; Sets a run of the SAM's bits from the low bits of A.
;;
;; In:   B = how many, X = the first's clear address
SAMBITS = $A98E

SAMBITS_CLEAR = $A995

SAMBITS_NEXT = $A997

;; Sets the SAM's display offset bits, F0 to F6.
;;
;; In:   A = the page's address over 512
SAMOFFSET = $A99D

;; Sets the VDG's color set from <CSSVAL>.
SETCSS = $A9A4

;; Runs PMODE [mode][,page]: sets the graphics mode, 0 to 4, and the page it starts at. A mode sets the colors to
;; their defaults and starts at the first page.
;;
;; Errors: ?FC ERROR for a mode above 4, page 0, or a page that runs into the program
PMOD = $A9AF

PMOD_SET = $A9BC

PMODE_PAGE = $A9DE

PMODE_DONE = $A9FA

PMODE_FC = $A9FB

;; Runs SCREEN [screen][,set]: shows the text screen for 0 or the graphics page otherwise, in the first color set
;; for 0 or the second otherwise.
SCREEN = $A9FE

SCREEN_CSS = $AA0D

SCREEN_SET = $AA15

;; Runs PCLEAR n: keeps n 1.5K graphics pages, 1 to 8, below the program, moving the program up or down to fit and
;; clearing the variables. A program goes on after PCLEAR from where it has moved to.
;;
;; Errors: ?FC ERROR for 0 or more than 8, fewer pages than PMODE uses, or not enough memory
PCLEAR = $AA19

PCLEAR_MOVE = $AA4F

PCLEAR_UP = $AA58

PCLEAR_DONE = $AA66

PCLEAR_DOWN = $AA6F

PCLEAR_DOWN_BYTE = $AA76

;; Sets up graphics at power on: four pages from $0600, the program after them at $1E01, PMODE 0 on the first page.
GRINIT = $AA81

GRINIT_PAGES = $AA87

;; Each PMODE's bytes a row, and its page's size in 256-byte pages.
PMODETAB = $AAA1

;; Finds how far <VEREND> is from <VERBEG>.
;;
;; Out:  D = the distance, carry = set when VEREND is above
DIFFY = $AAAB

DIFF_SIGN = $AAAF

;; Finds how far <HOREND> is from <HORBEG>.
;;
;; Out:  D = the distance, carry = set when HOREND is to the left
DIFFX = $AAB8

;; Runs PCOPY page TO page: copies one 1.5K graphics page onto another.
;;
;; Errors: as <PAGEADR>'s
PCOPY = $AABE

PCOPY_WORD = $AAD1

;; Reads a graphics page's number and finds its address.
;;
;; The Dragon 32 compares the page's number with the high byte of the program's address, a mistake for the page's
;; address, so it lets through pages that are in the program.
;;
;; Out:  D = the page's address
;; Errors: ?FC ERROR for page 0, or for a page that starts in the program
PAGEADR = $AADA

PAGEADR_DONE = $AAEC

PAGEADR_FC = $AAED

;; Runs GET (x1,y1)-(x2,y2),array[,G]: copies a rectangle of the graphics page into a numeric array, whose bytes
;; hold it. Without G, the rectangle is taken in whole bytes; with G, a pixel at a time.
GET = $AAF0

;; Runs PUT (x1,y1)-(x2,y2),array[,action]: copies a rectangle GET saved onto the graphics page. Without an action
;; it goes in whole bytes; with PSET, PRESET, AND, OR or NOT, a pixel at a time, as the action says.
;;
;; Errors: ?FC ERROR for an array too small or not numeric
PUT = $AAF3

GETPUT = $AAF5

GETPUT_HOOKED = $AAFA

GETPUT_POINTS = $AB00

GETPUT_ACTION = $AB35

GETPUT_ACTION_NEXT = $AB3A

GETPUT_ACTION_FOUND = $AB49

GETPUT_BYTES = $AB52

GETPUT_ALIGN = $AB5B

GETPUT_SIZE = $AB65

GETPUT_WIDTH = $AB6E

GETPUT_HEIGHT = $AB79

GETPUT_SCALE = $AB86

GETPUT_ROW = $ABA3

GETPUT_BYTE = $ABA7

GETPUT_BYTE_NEXT = $ABB1

GETPUT_DONE = $ABBD

;; Moves to the array's next byte.
;;
;; Out:  U = the byte
;; Errors: ?FC ERROR past the array's end
ARYNEXT = $ABBE

ARYNEXT_FC = $ABC9

GETPUT_GETBYTE = $ABCC

;; PUT's actions: the routines for a pixel off and on in the array, then the action's token.
PUTTAB = $ABD4

GETPUT_PIXELS = $ABED

GETPUT_CLEAR = $ABF8

GETPUT_FIRST = $ABFF

GETPUT_START = $AC09

GETPUT_PIXROW = $AC0E

GETPUT_PIXEL = $AC12

GETPUT_PIXEL_BIT = $AC1F

GETPUT_PIXEL_OFF = $AC2B

;; Clears the pixel, for PUT.
PUTOFF = $AC2F

;; Sets the pixel, for PUT.
PUTON = $AC36

;; Inverts the pixel, for PUT's NOT.
PUTNOT = $AC3C

GETPUT_GETPIXEL = $AC42

GETPUT_PIXEL_NEXT = $AC4C

;; Finds the array a name after GET or PUT names.
;;
;; Out:  X = the array's header, after its name
;; Errors: ?FC ERROR when there is no such array
ARYFIND = $AC67

ARYFIND_NEXT = $AC72

ARYFIND_FOUND = $AC83

PAINT_DONE = $AC86

;; Runs PAINT (x,y)[,color[,border]]: fills the area around a point, up to pixels of the border color (the paint
;; color by default), a row at a time. The rows still to fill above and below go on the stack, each as its
;; direction, row, start and length.
PAINT = $AC87

PAINT_POINT = $AC8D

PAINT_BORDER = $ACA5

PAINT_STACK = $ACCC

PAINT_NEXT = $ACCF

PAINT_POP = $ACD6

PAINT_UP = $ACEF

PAINT_ROW = $ACF3

PAINT_RIGHT = $AD04

PAINT_PUSH = $AD07

PAINT_REST = $AD09

PAINT_REST_NEXT = $AD0B

PAINT_REST_GAP = $AD1E

PAINT_REST_END = $AD27

PAINT_REST_DONE = $AD39

;; Pushes a row to fill in the other direction: from <HORBEG>, X long.
PNTBACK = $AD3C

PNTSAVE = $AD47

;; Pushes a row to fill in the same direction: from <HOREND>, X long.
PNTPUSH = $AD55

;; Marks where a row's fill starts.
PNTMARK = $AD61

;; Fills right after filling left, and counts the whole row.
;;
;; In:   D = the pixels filled left
;; Out:  X = the row's length, D = the pixels filled right, plus one
PNTWIDE = $AD66

;; Fills left from <HORBEG> up to the border or the page's edge.
;;
;; Out:  D, X = the pixels filled, zero = set when none
PNTLEFT = $AD7A

;; Fills right from the pixel after <HORBEG>, as <PNTLEFT> does.
PNTRIGHT = $AD83

PNTSCAN = $AD89

PNTSCAN_NEXT = $AD8D

PNTSCAN_BORDER = $ADA4

PNTSCAN_DONE = $ADA6

;; Checks whether the pixel at <HORBEG>, <VERBEG> is the border's color.
;;
;; Out:  X, A = the pixel, zero = set when it is the border
PNTBORDER = $ADAD

;; Runs PLAY string: plays the notes and rests a string of commands spells out, through the DAC. The commands are
;; O octave (1-5), V volume (0-31), L note length (1-255, a quarter note 4, with dots for half as long again),
;; T tempo (1-255), P pause, N note number (1-12) or the letters A to G with # or + for sharp and - for flat,
;; and Xstring$; to play another string. A value may be +, -, > (doubled), < (halved) or =variable; instead of a
;; number. Each note plays until the IRQ handler's PLAY timer runs out (<PLAYIRQ>).
;;
;; Errors: ?FC ERROR for a value out of range or a command it does not know
PLAY = $ADBD

PLAY_STRING = $ADCD

PLAY_POP = $ADD2

PLAY_START = $ADD4

PLAY_NEXT = $ADDE

;; Runs one PLAY command.
;;
;; In:   A = the command's letter
PLAYCMD = $ADF7

PLAYCMD_V = $AE08

PLAYCMD_L = $AE26

PLAYCMD_DOTS = $AE35

;; Counts a dot after a note or a length.
;;
;; Out:  carry = set when there was none
PLAYDOT = $AE3A

PLAYDOT_NONE = $AE48

PLAYDOT_ONE = $AE4A

PLAYCMD_T = $AE4D

PLAYCMD_VALUE = $AE5B

PLAYCMD_P = $AE5E

PLAYCMD_FC = $AE68

PLAYCMD_PAUSE = $AE6B

;; Plays a silent note.
;;
;; In:   B = its length
PLAYREST = $AE82

PLAYCMD_N = $AE86

PLAYCMD_NOTE = $AE8D

PLAYCMD_NUMBER = $AE95

PLAYCMD_LETTER = $AE9A

PLAYCMD_SHARP = $AEB0

PLAYCMD_FLAT = $AEB3

PLAYCMD_NATURAL = $AEBA

;; Plays a note in the octave <OCTAVE>, for <NOTELN> at <TEMPO>.
;;
;; In:   B = the note, 1 to 12 from C
;; Errors: ?FC ERROR for any other note
PLAYNOTE = $AEBD

;; Plays a tone until the PLAY timer runs out: the IRQ handler then returns from here to the caller.
;;
;; In:   B = the length, 0,S = the note, from 0
PLAYTONE = $AEC6

PLAYTONE_LOW = $AEE4

PLAYLOW_MID = $AEF2

PLAYLOW_LEVEL = $AEF5

PLAYLOW_WAIT = $AEFA

PLAYTONE_HIGH = $AEFF

PLAYTONE_HIGH_CYCLE = $AF0D

PLAYHIGH_MID = $AF1B

PLAYHIGH_LEVEL = $AF1E

PLAYHIGH_WAIT = $AF23

;; Finds the PLAY timer's start: 255, or half again for each dot.
;;
;; Out:  D = the time
PLAYTIME = $AF27

PLAYTIME_DONE = $AF32

;; Gets the next character of a PLAY or DRAW string, skipping spaces.
;;
;; Out:  A = the character
;; Errors: ?FC ERROR at the string's end
PLAYCHR = $AF33

PLAYCHR_NEXT = $AF35

;; Reads a command's value: + or - for one more or less, > for twice, < for half, =variable; or a number.
;;
;; In:   B = the value now
;; Out:  B = the new value
;; Errors: ?FC ERROR for a value past 255, or for - or < from 0
PLAYVAL = $AF47

;; Reads a number, 0 to 255, or =variable;.
;;
;; In:   A = its first character
;; Out:  B = the number
PLAYNUM = $AF59

PLAYNUM_DIGIT = $AF63

;; Puts the last character back, to be read again.
PLAYBACK = $AF7D

PLAYVAL_FC = $AF86

PLAYVAL_PLUS = $AF89

PLAYVAL_DONE = $AF8C

PLAYVAL_MINUS = $AF8D

PLAYVAL_HALF = $AF92

PLAYVAL_DOUBLE = $AF97

PLAYVAL_VAR = $AF9C

;; Runs PLAY's Xstring$;: plays another string, then comes back.
PLAYSUB = $AFA5

;; Evaluates the variable named in a PLAY or DRAW string, up to its semicolon.
;;
;; Errors: ?FC ERROR unless a letter starts it
PLAYVAR = $AFB6

PLAYVAR_NAME = $AFC2

;; PLAY's part of the IRQ handler: counts the note's timer down, and when it runs out stops the note by returning
;; from <PLAYTONE> to its caller. With no note playing, SOUND's timer is counted instead.
PLAYIRQ = $AFD9

PLAYIRQ_DONE = $AFF5

;; The notes A to G, as numbers from C.
NOTETAB = $AFF6

;; The delays of a cycle's quarters for octaves 1 and 2, twelve notes each from C.
PLAYLOW = $AFFD

;; The delays for octaves 3 to 5.
PLAYHIGH = $B02D

;; Runs DRAW string: draws lines a string of commands spells out, from the last point drawn.
DRAW = $B051

DRAW_STRING = $B061

;; Reads the character after a command and a number from it, as <PLAYNUM> does.
PLAYARG = $B066

DRAW_POP = $B06C

DRAW_START = $B06E

DRAW_NEXT = $B078

DRAW_B = $B08F

DRAW_OTHER = $B097

DRAW_COMMAND = $B0BC

DRAW_FC = $B0E7

DRAW_C = $B0EA

DRAW_DONE = $B0F2

DRAW_A = $B0F4

DRAW_S = $B0FC

DRAW_H = $B104

DRAW_F = $B108

DRAW_E = $B10D

DRAW_G = $B116

DRAW_R = $B11D

DRAW_ACROSS = $B11E

DRAW_L = $B122

DRAW_D = $B127

DRAW_U = $B12A

DRAW_UPRIGHT = $B12D

DRAW_X = $B133

;; Scales a distance by <SCALE> in quarters, 0 being unscaled.
;;
;; In:   X = the distance
;; Out:  D = it scaled
DRAWSCALE = $B144

DRAWSCALE_MULTIPLY = $B151

;; Negates D.
NEGD = $B15E

;; Negates B into D, with A clear, or finishes negating D.
NEGB16 = $B15F

NEGD_DONE = $B162

DRAWSCALE_NONE = $B163

;; Draws by a distance from the last point, scaled by <SCALE> and turned by <ANGLE>.
;;
;; In:   D = the distance across, X = down
DRAWBY = $B166

DRAWBY_TURN = $B177

DRAWBY_ADD = $B183

DRAWBY_Y = $B18D

;; Draws a line from the last point to U, X, kept on the screen, unless B came before; it becomes the last point,
;; unless N came before.
DRAWTO = $B197

DRAWTO_Y = $B1A0

DRAWTO_LINE = $B1A8

DRAWTO_DRAW = $B1BC

DRAWTO_DONE = $B1C6

;; DRAW's M x,y: a line to the point, or by the distances when x has a sign.
DRAW_M = $B1CD

DRAW_M_RELATIVE = $B1F1

;; Reads a number with an optional sign, for DRAW's M.
;;
;; Out:  D = the number
DRAWNUM = $B1F6

DRAWNUM_SIGN = $B1F9

DRAWNUM_PLUS = $B204

DRAWNUM_READ = $B205

DRAWNUM_DONE = $B213

;; The cosines and sines of each 64th of a turn through an eighth, as 16-bit fractions plus 1, so that 0 is 1.
CIRCTAB = $B214

;; Runs CIRCLE (x,y),r[,color[,ratio[,start[,end]]]]: draws a circle, an ellipse whose height is ratio times its
;; width, or an arc of either from start to end, as fractions of a turn clockwise from the right. It draws lines
;; between points a 64th of a turn apart.
;;
;; Errors: ?FC ERROR when the ratio makes it too tall
CIRCLE = $B238

CIRCLE_CENTER = $B23E

CIRCLE_RATIO = $B27A

CIRCLE_ARC = $B284

CIRCLE_POINT = $B298

CIRCLE_STEP = $B2AC

CIRCLE_OFFSETS = $B2CC

CIRCLE_RIGHT = $B2F6

CIRCLE_RIGHT_EDGE = $B301

CIRCLE_X = $B303

CIRCLE_DOWN = $B315

CIRCLE_DOWN_EDGE = $B320

CIRCLE_Y = $B322

CIRCLE_NEXT = $B32A

CIRCLE_ADVANCE = $B335

CIRCLE_AGAIN = $B33E

CIRCLE_DONE = $B341

;; Multiplies the radius by a cosine or sine from <CIRCTAB>.
;;
;; In:   U = the entry
;; Out:  X = the product
CIRCMUL = $B342

CIRCMUL_DONE = $B34F

;; Multiplies two 16-bit numbers.
;;
;; In:   D, X = the numbers
;; Out:  Y = the product's high 16 bits, U = its low
MUL16 = $B350

MUL16_HIGH = $B36F

CIRCLINE = $B37A

;; Reads CIRCLE's start or end, a fraction of a turn, as 64ths: 0 when there is none.
;;
;; Out:  A = the eighth, B = the 64th in it
CIRCARG = $B37D

CIRCARG_SPLIT = $B393

;; Restarts BASIC after RESET: warm starts through <RSTVEC> when <RSTFLG> holds $55 and the warm start's first
;; instruction is NOP, and otherwise cold starts.
;;
;; <RESVEC> sets up the hardware first, then comes here.
WARMCK = $B39B

;; The ROM's start: RESET and power on come here, set up the hardware, and go on at <WARMCK>.
RESVEC = $B3B4

;; Cold starts BASIC: clears RAM below the text screen, and the screen, finds the top of RAM,
;; copies the direct page's and page 1's starting values, points the RAM hooks at RTS, starts DragonDOS or another
;; cartridge that begins with DK when it is there, and signs on.
COLDST = $B3BA

XBINIT_USR = $B422

COLDST_RSTFLG = $B449

;; The warm start <RSTVEC> holds: BASIC keeps its program, sends its output to the screen, clears it and
;; prompts.
;;
;; It must start with NOP, which <WARMCK> checks for.
BAWMST = $B44F

BAWMST_OK = $B466

;; The FIRQ handler: starts the ROM pack when its CART line interrupted, and otherwise returns.
FIRQSV = $B469

;; Starts the ROM pack in the cartridge port: waits a moment, sets up the hardware (but for the 64K mode), then jumps to
;; $C000 with <RSTFLG> cleared, so RESET cold starts.
CARTST = $B46F

CARTGO = $B47B

;; Waits about half a second.
DELAY = $B480

;; The direct page's starting values from <EXECJP>, and the <GETNCH> routine after it: 14 bytes that the cold
;; start copies to $009D.
DPIMAG = $B487

;; Page 1's starting values, which the cold start copies: 30 bytes from <IRQVEC> to the end of <COMVEC>'s first table.
;; The 64K mode has 25, without the five from <FLAG64> to <RPTCNT>, which it leaves as they were.
PG1IMG = $B495

;; Gives <BLINK> what to show at the cursor next: the character there, or the cursor's block over it, in turn.
;;
;; When the cursor has moved, the character it moved to is kept in <CURCHR>.
;;
;; In:   X = the cursor's address
;; Out:  A = what to store there
CURSWAP = $B4B4

;; Finishes a key pressed after an accent: a vowel becomes the accented one, codes $16 to $1A, a second ' is a ',
;; and any other key is dropped. <KEYIN> comes here with X = <VOWELS>-1.
;;
;; Out:  A = the character, or zero
ACCENTED = $B4DB

;; Runs CLS with a number past 8: shows text in the machine's other character set.
SWAPSET = $B4F3

;; Sets the VDG's mode, the end of <TEXTSCREEN> and <SWAPSET>.
;;
;; In:   A = PIA 1's port B, A, B and X on the stack
SETVDG = $B500

;; Reads a character from the console, as <CONIN> does, without bit 7.
;;
;; Out:  A = the character
INCHR = $B505

;; Reads a character from the console: the keyboard, blinking the cursor until a key is pressed, or the next
;; character of the cassette file.
;;
;; Out:  A = the character, CINBFL = $FF at the cassette file's end
;; Calls: RVEC4
CONIN = $B50A

CONIN_TAPE = $B51A

CONIN_DONE = $B531

CONIN_DLOAD = $B533

;; Waits for a key, blinking the cursor, then blanks the cursor.
;;
;; Out:  A = the key
WAITKY = $B538

WAITKY_LOOP = $B53A

;; Writes a character to the device in <DEVNUM>: the screen, the printer, or the cassette file's buffer, which
;; is written as a block when it fills.
;;
;; In:   A = the character
;; Calls: RVEC3
PUTCHR = $B54A

PUTCHR_DEVICE = $B557

PUTCHR_TAPE = $B56E

PUTCHR_DONE = $B576

;; Writes the cassette buffer as a data block, then starts a new one.
;;
;; Uses: B, X
WDATBK = $B578

;; Writes the cassette buffer's <CINCTR> bytes as a block, then starts a new one.
;;
;; In:   B = the block's type: 0 the header, 1 data, $FF the end of the file
;; Uses: B, X
WRBLK = $B57A

PUTCHR_SCREEN = $B58F

;; Sets the print parameters, <DEVCFW> to <DEVWID>, for the device in <DEVNUM>: 16-column fields on the
;; 32-column screen, the printer's own settings, or no line length for the cassette.
;;
;; Calls: RVEC2
SETPRM = $B595

SETPRM_SCREEN = $B5A9

SETPRM_STORE = $B5B2

SETPRM_TAPE = $B5BA

;; Clears the screen, then reads a line as <LINEIN> does.
LINEIN_CLEAR = $B5C3

;; Reads a line of up to 249 characters, <LBUFMX>-1, from the console into <LINBUF>, echoing it.
;;
;; The left arrow erases a character, SHIFT-left arrow the whole line, and CLEAR the screen and the line. BREAK
;; ends the line with the carry set; ENTER, or the end of a cassette file, ends it with the carry clear. A zero
;; follows the line.
;;
;; Out:  X = <LINBUF>, carry = set when BREAK ended the line
;; Calls: RVEC12
LINEIN = $B5C6

LINEIN_KEY = $B5D0

LINEIN_READ = $B5D3

LINEIN_ERASE = $B5EA

LINEIN_ERASE_LOOP = $B5EE

LINEIN_BREAK = $B5F8

LINEIN_ENTER = $B5FE

LINEIN_END = $B602

LINEIN_DONE = $B603

LINEIN_CHAR = $B60F

LINEIN_ECHO = $B61E

;; Checks that the device in <DEVNUM> can be read: the screen, or the cassette when its file is open for
;; input. DragonDOS adds its files through the hook.
;;
;; Errors: ?NO ERROR when the cassette file is closed, ?FM ERROR when it is open for output
;; Calls: RVEC5
CHKIN = $B623

;; Raises ?NO ERROR: the file is not open.
NOTOPN = $B631

CHKIN_OPEN = $B636

CHKIN_MODE = $B639

;; Checks that the device in <DEVNUM> can be written: the screen, the printer, or the cassette when its file is
;; open for output.
;;
;; Errors: ?NO ERROR when the cassette file is closed, ?FM ERROR when it is open for input
;; Calls: RVEC6
CHKOUT = $B63C

CHKIN_DONE = $B64B

;; Runs CLOSE: with no devices closes every file, and otherwise each device listed.
CLOSE = $B64C

CLOSE_NEXT = $B651

;; Closes every file: here, the cassette's.
;;
;; Calls: RVEC7
CLSALL = $B65C

CLSALL_CASSETTE = $B65F

;; Closes the file on the device in <DEVNUM>, then sets <DEVNUM> to the screen. A cassette file open for output
;; writes what is left in its buffer, then the end of file block.
;;
;; Calls: RVEC8
CLSONE = $B663

CLSONE_EOF = $B67A

CLSONE_SHUT = $B67F

CLSONE_DONE = $B681

;; Runs CSAVE: writes the program to the cassette as a header and then blocks of 255 bytes, or with ,A as text,
;; as LIST would show it.
CSAVE = $B682

CSAVE_BINARY = $B6A5

CSAVE_BLOCK = $B6B4

CSAVE_SEND = $B6C8

CSAVE_END = $B6CD

;; Runs CLOAD and, with M, CLOADM: finds the named file on the cassette and loads a program, in binary or text,
;; in place of the one in memory.
CLOAD = $B6D4

;; Ends loading a program in text: closes the cassette file and prompts.
;;
;; Calls: RVEC13
LDEND = $B6FD

CLOAD_BINARY = $B706

CLOAD_MODE = $B70B

CLOAD_PROGRAM = $B70E

CLOAD_BLOCK = $B716

CLOAD_FAILED = $B736

CLOAD_IO = $B739

CLOADM_OFFSET = $B73C

CLOADM_HEADER = $B748

CLOADM_BLOCK = $B760

CLOAD_MOTOR = $B76D

;; Runs EXEC: jumps to the address given, or to <EXECJP>, the last CLOADM's start, and keeps the address given.
EXEC = $B770

EXEC_GO = $B777

;; Checks for BREAK, except when <DEVNUM> has the cassette.
;;
;; Calls: RVEC11
CHKBRK = $B77B

;; Moves the cursor for PRINT @ to the position the expression gives, 0-511.
;;
;; Errors: ?FC ERROR past 511
SETCUR = $B786

;; Runs the INKEY$ function: the key pressed since the last call, or the one the BREAK check saw, as a one-letter
;; string, or an empty string when none was.
INKEY = $B796

INKEY_KEY = $B79D

;; Reads a cassette file's name, if one follows, into <CFNBUF>: its length, then the name padded with spaces to
;; eight characters.
GETNAM = $B7AA

GETNAM_BLANK = $B7B1

;; Copies eight bytes from X to U.
MOVE8 = $B7CA

;; Copies B bytes from X to U.
;;
;; In:   B = the count, X = from, U = to
;; Out:  X, U = just past the bytes
MOVEXU = $B7CC

GETNAM_DONE = $B7D3

;; Reads a comma, then a device number, as <GETDEV> does.
COMDEV = $B7D4

;; Reads a device number, with or without #, and makes it the device in <DEVNUM>.
;;
;; In:   A = the current character
GETDEV = $B7D7

GETDEV_NUMBER = $B7DD

;; Makes the number in FPA0 the device in <DEVNUM>: -2 the printer, -1 the cassette, 0 the screen, or one
;; DragonDOS adds through the hook.
;;
;; Errors: ?DN ERROR for any other number
;; Calls: RVEC1
SETDEV = $B7E0

SETDEV_HOOKED = $B7EE

SETDEV_DONE = $B7F6

;; Reads a cassette file's name, which must end the statement.
NAMEND = $B7F7

NAMEND_CHECK = $B7F9

;; Raises ?SN ERROR unless the statement has ended.
;;
;; In:   zero = set at the statement's end, as <GETCCH> leaves it
ENDSTM = $B7FB

;; Runs the EOF function: -1 when the cassette file being read has no characters left, else 0.
;;
;; Calls: RVEC14
EOF = $B800

EOF_CHECK = $B80C

EOF_RESULT = $B816

;; Returns B, sign extended, as the function's result.
;;
;; In:   B = the result
SGNB = $B81A

;; Runs SKIPF: finds the named file, or the next, and reads past it.
SKIPF = $B81E

;; Runs OPEN "I" or OPEN "O": opens the cassette for reading or writing a file of data in text. The screen and,
;; for output, the printer open too, with nothing to do.
;;
;; Calls: RVEC0
OPEN = $B828

OPEN_NAME = $B835

;; Raises ?FM ERROR: a file used in the wrong mode.
FMERR = $B848

;; Raises ?IO ERROR: the cassette could not be read.
IOERR = $B84B

;; Raises ?AO ERROR: the file is already open.
AOERR = $B84E

;; Raises ?DN ERROR: a device number out of range.
DNERR = $B851

OPENIN = $B856

;; Reads the cassette file's next data block into the buffer, and sets the buffer's count and pointer.
;;
;; Errors: ?IO ERROR when the block cannot be read, or is a header
RDDATA = $B867

RDDATA_COUNT = $B876

;; Finds the named file's header on the cassette.
;;
;; Errors: ?AO ERROR when a file is already open, ?IO ERROR when the cassette cannot be read
FINDFL = $B87A

;; Empties the cassette buffer.
EMPTYB = $B882

EMPTYB_PTR = $B884

OPEN_DONE = $B889

OPENOUT = $B88A

;; Writes the header of a file in text with gaps, as <WRHDR> does.
;;
;; In:   A = the file's type
WRHDRT = $B88E

;; Writes a cassette file's header with the name in <CFNBUF>, opening the file for output.
;;
;; In:   A = the file's type: 0 a BASIC program, 1 data, 2 machine language
;;       X = the text flag in the high byte and the gap flag in the low
;; Errors: ?AO ERROR when a file is already open
WRHDR = $B891

;; Searches the cassette for the header of the file named in <CFNBUF>, or for any file when no name was given.
;;
;; In direct mode the screen shows S while searching and each file's name as it passes, then F when the file
;; is found.
;;
;; Out:  zero = set when found, else <CSRERR> holds the error, or on a Dragon 32 zero for a block that is not a header
SEARCH = $B8B3

SEARCH_NEXT = $B8B8

SEARCH_HEADER = $B8C8

SEARCH_COMPARE = $B8D8

SEARCH_SHOWN = $B8E6

SEARCH_FOUND = $B8FD

SEARCH_DONE = $B902

;; Reads past the rest of a cassette file, its blocks with or without gaps, to its end.
;;
;; Out:  zero = set at the end of the file, else <CSRERR> is nonzero
SKIPFL = $B903

SKIPFL_CONTINUOUS = $B90B

SKIPFL_GAPS = $B911

SKIPFL_CHECK = $B917

SKIPFL_END = $B91F

;; Inverts the character at the top left of the screen, the cassette's activity indicator, in direct mode.
FLPIND = $B925

;; Shows a character at the top left of the screen in direct mode.
;;
;; In:   A = the character, as the screen stores it
SHOWIND = $B92A

SHOWIND_DONE = $B932

;; Starts the motor, reads a block as <GETBLK> does, and stops the motor, for files with gaps between blocks.
;;
;; Out:  B = <CSRERR>, zero = set when the block was read
RDBLK = $B933

RDBLK_END = $B938

;; Reads a cassette block into the buffer at <CBUFAD>: waits for the $3C sync byte, then reads the block's type,
;; length, data and checksum. The motor must already be running and the leader found.
;;
;; Out:  BLKTYP, BLKLEN = the block's type and length, X = just past its data
;;       zero = set when read, else <CSRERR> = 1 for a bad checksum or 2 when RAM did not hold a byte
GETBLK = $B93E

GETBLK_SYNC = $B945

GETBLK_DATA = $B961

GETBLK_SUM = $B972

GETBLK_MEMORY = $B97C

GETBLK_DONE = $B97E

;; Runs MOTOR ON and MOTOR OFF.
MOTOR = $B981

;; Writes a leader and then a block, then stops the motor.
WRLDBK = $B991

;; Writes a block, then stops the motor.
WRBLKE = $B994

;; Stops the cassette motor and lets interrupts in again.
MOTOROFF = $B996

;; Writes a cassette block from the buffer at <CBUFAD>: $55, the $3C sync byte, the block's type and length, its
;; data, its checksum and $55 again.
;;
;; In:   BLKTYP, BLKLEN = the block's type and length
SNDBLK = $B999

SNDBLK_SUM = $B9A5

SNDBLK_HEADER = $B9AA

SNDBLK_DATA = $B9C1

SNDBLK_END = $B9C9

;; Writes a $55 byte to the cassette.
SND55 = $B9CD

SNDBYT = $B9CF

;; Runs SET(x,y,c): lights a graphics block on the text screen, in color c (1-8), or with c = 0 in the color the
;; character cell already has.
;;
;; Errors: ?FC ERROR for a color past 8 (?SN ERROR in the 200-E's 32K mode: see <GETB1>)
SET = $B9D2

SET_KEEP = $B9E7

SET_GREEN = $B9EE

SET_COLOR = $B9EF

SET_PIXELS = $B9F8

;; Stores a graphics character, with bit 7 set, in its screen cell.
;;
;; In:   A = the character, X = the cell
SETGR = $B9FE

;; Runs RESET(x,y): turns off a graphics block on the text screen, making the cell an empty graphics character
;; if it held text.
RESET = $BA03

;; Reads (x,y, as SET and RESET start, and finds the graphics block, as <GRCELL> does.
GRPAREN = $BA13

;; Reads x,y and finds the graphics block on the text screen: 64 by 32 blocks, four to a character cell.
;;
;; Out:  X = the cell, GRBLOK = the block's bit in it: 8 top left, 4 top right, 2 bottom left, 1 bottom right
;; Errors: ?FC ERROR for x past 63 or y past 31 (?SN ERROR on the 200-E: see <GETB1>)
GRCELL = $BA16

GRCELL_RANGE = $BA24

GRCELL_BIT = $BA3D

;; Runs the POINT(x,y) function: -1 when the cell holds text, 0 when the block is off, and its color (1-8) when on.
POINT = $BA44

POINT_LIT = $BA58

POINT_RESULT = $BA59

;; Checks for ), as <SYNRPR> does.
CKRPAR = $BA5C

;; Runs CLS: clears the screen to spaces, or to graphics blocks of color 0-8. A color past 8 shows a message, or on the
;; 200-E changes the character set.
;;
;; Calls: RVEC22
CLS = $BA5F

CLS_HOOKED = $BA62

CLS_FILL = $BA74

;; Clears the screen to spaces and puts the cursor at the top left.
;;
;; Out:  X = the end of the screen plus one
CLRSCN = $BA77

;; Fills the screen from X to its end, and puts the cursor at X.
;;
;; In:   B = the character, X = where to start
SCRFIL = $BA7C

SCRFIL_LOOP = $BA7E

CLS_MSFT = $BA86

;; Reads a comma, then a byte.
COMB1 = $BA94

FCERR1 = $BA97

;; Reads a byte.
;;
;; <GRCELL> still branches here for ?FC ERROR, which is gone, so a block off the screen reads another number instead,
;; and the comma or parenthesis there gives ?SN ERROR.
;;
;; Out:  B = the byte
GETB1 = $BA97

;; Runs SOUND tone,duration: plays a stepped wave through the DAC, its pitch rising with the tone, for the duration
;; in fours of the video's fields. A zero is allowed for either.
SOUND = $BA9A

SOUND_DURATION = $BAA0

SOUND_CYCLE = $BAB3

;; Turns the sound output off.
SNDOFF = $BAC3

;; Turns the sound output on: PIA 1's CB2 high.
SNDON = $BAC5

SNDON_DONE = $BAD3

;; Sends the DAC's middle value, then waits, as <SNDOUT> does.
SNDHI = $BAD4

;; Sends a value to the DAC, then waits a quarter of the tone's cycle.
;;
;; In:   A = the value
SNDOUT = $BAD6

SNDOUT_WAIT = $BADB

;; Runs AUDIO ON and AUDIO OFF: plays the cassette's input through the sound output, or stops it.
AUDIO = $BADF

AUDIO_SELECT = $BAED

;; Selects the analog multiplexer's input, which the joystick comparator and the sound output take: 0 the DAC,
;; 1 the cassette, 2 the cartridge, 3 none, or the joystick axis to read.
;;
;; In:   B = the input: bit 0 goes to PIA 0's CA2, bit 1 to its CB2
;; Uses: A, B, U
SELMUX = $BAF1

SELMUX_BIT = $BAF6

SELMUX_STORE = $BAFF

BIRQSV_SOUND = $BB02

BIRQSV_DONE = $BB0C

;; Runs the JOYSTK(n) function: a joystick axis, 0-63. JOYSTK(0) reads all four; the others give what that read
;; found: 0 and 1 the right joystick's horizontal and vertical, 2 and 3 the left's.
;;
;; Errors: ?FC ERROR past 3
JOYSTK = $BB0D

JOYSTK_READ = $BB1C

;; The end of <GETNCH> and <GETCCH>: sets the flags for the character, skipping spaces.
;;
;; In:   A = the character
;; Out:  carry = set for a digit, zero = set at the end of a statement: a zero or a colon
BROMHK = $BB26

BROMHK_DIGIT = $BB30

BROMHK_DONE = $BB34

;; The vowels an accent goes on.
VOWELS = $BB36

;; Sets up the PIAs and the SAM as at power on, and the Dragon 64's serial port, then goes on at Y.
;;
;; The Dragon 32 also gives the SAM the RAM's size: 64K chips when bit 2 of PIA 1's port B reads low, and otherwise
;; 16K chips, in one or two banks.
;;
;; In:   Y = where to go next
;; Out:  DP = 0
HWINIT = $BB3C

;; EXEC 48000: moves BASIC to the top 16K of RAM, on a Dragon 64.
;;
;; The number is a fixed address, so the code before this ends where it does.
;; See: <GO64K>
EXEC64K = $BB80

HWINIT_DP = $BB83

;; Copies the starting values of the RAM that the hardware's routines use: the direct page's from <BLKCNT> to
;; <LPTWID>, and page 1's from <LPTAUTO>.
SWINIT = $BB88

;; Copies B bytes from X to U.
MOVEXB = $BB97

;; What <SWINIT> copies: 13 bytes for the direct page, then 9 for page 1.
HWIMAG = $BB9F

;; Blinks the cursor: every fiftieth call inverts it, or in the 64K mode changes a block's color, or on the 200-E shows
;; a block and the character in turn. Then it waits a moment.
;;
;; Uses: A, X
BLINK = $BBB5

BLINK_WAIT = $BBC5

;; Waits while X counts down to zero.
;;
;; In:   X = the count
WAITX = $BBC8

;; Reads the keyboard's rows with the joystick comparator's bit set, and SHIFT's row set too when its column is
;; strobed, so SHIFT never counts as a key.
;;
;; Out:  B = the rows, a 0 bit for each key down
KEYRD = $BBCD

KEYRD_DONE = $BBD9

;; Tests the SHIFT key.
;;
;; Out:  B = zero when SHIFT is down, else $40
SHIFTQ = $BBDA

;; Scans the keyboard for a key newly pressed, debounces it and turns it into ASCII.
;;
;; Every column is strobed at once first, so a scan with nothing changed ends there. Then each column is strobed in
;; turn and its rows compared with what <KEYBUF> held, so only a key that has just gone down counts. The key's
;; number, eight for each row plus the column, gives a digit or a letter directly, and the other keys through
;; <CONTAB>. SHIFT-0, or SHIFT-ENTER on the 200-E, toggles <CASFLG> instead of returning a key. The key must still be
;; down after <KEYDLY>'s delay.
;;
;; Out:  A = the key, or zero, zero = set when none
KEYIN = $BBE5

KEYIN_SCAN = $BBEC

KEYIN_COLUMN = $BC11

KEYIN_FOUND = $BC2A

KEYIN_ROW = $BC3C

KEYIN_LETTER = $BC52

KEYIN_DIGIT = $BC5F

KEYIN_CASE = $BC68

KEYIN_NONE = $BC6F

KEYIN_EXIT = $BC70

KEYIN_DONE = $BC86

KEYIN_LAST = $BC88

KEYIN_PUNCTUATION = $BC8A

KEYIN_CONTROL = $BC8C

KEYIN_TABLE = $BC93

KEYIN_NUMBER = $BC9A

;; Blanks the screen from X to the start of the next line.
;;
;; In:   X = where to start
;; Out:  X = the next line's start
BLANKLN = $BCA0

;; Writes a character to the screen at the cursor and scrolls when the cursor passes the bottom.
;;
;; Backspace erases the character before the cursor, a carriage return blanks the rest of the line, and other
;; control characters are ignored, or on the 200-E shown, as its accented vowels. Text is
;; stored as the VDG shows it: $40-$5F upper case, $60-$7F punctuation and digits, and lower case as inverse upper case.
;; Graphics characters, with bit 7 set, are stored as they are.
;;
;; In:   A = the character
SCRCHR = $BCAB

SCRCHR_SAVED = $BCAD

SCRCHR_ENTER = $BCBE

SCRCHR_TEXT = $BCC6

SCRCHR_ACCENT = $BCD3

SCRCHR_FLIP = $BCD5

SCRCHR_STORE = $BCD9

SCRCHR_CURSOR = $BCDB

SCRCHR_SCROLL = $BCE5

SCRCHR_DONE = $BCF3

;; Sends a byte to the printer, once it is not busy: the parallel port, or on a Dragon 64 the serial port when
;; <LPTPORT> says so.
;;
;; The parallel port shares its data lines with the keyboard's columns. The printer's busy line is bit 0 of PIA 1's
;; port B, and a pulse of bit 1 of its port A strobes the byte in.
;;
;; In:   A = the byte
LPTSND = $BCF5

LPTSND_READY = $BCFD

;; Sends the printer's end of line, the <LPTEOLN> bytes, and on a Dragon 64 waits <LPTDLY>.
;;
;; Uses: A, B, X
LPTNL = $BD0A

LPTNL_BYTE = $BD0F

LPTNL_DONE = $BD19

;; Prints a character, counting its column: a carriage return or a full line (<LPTWID>) ends the line. After a full line
;; nothing is sent when the printer goes to a new line by itself (<LPTAUTO>).
;;
;; In:   A = the character
PRINTR = $BD1A

PRINTR_CONTROL = $BD26

PRINTR_CR = $BD33

PRINTR_NEWLINE = $BD3B

PRINTR_FULL = $BD3D

PRINTR_DONE = $BD3F

;; Selects the analog multiplexer's input, as <SELMUX> does.
;;
;; In:   B = the input: bit 0 goes to PIA 0's CA2, bit 1 to its CB2
;; Uses: A, B, U
HWMUX = $BD41

HWMUX_BIT = $BD46

HWMUX_STORE = $BD4F

;; Reads the four joystick axes into <POTVAL>: for each, a six-bit search with the DAC against the
;; comparator, repeated up to ten times until it gives what the last call did.
GETJOY = $BD52

GETJOY_STICK = $BD59

GETJOY_TRY = $BD5F

GETJOY_BIT = $BD62

GETJOY_HIGH = $BD70

GETJOY_HALVE = $BD72

GETJOY_SAVE = $BD81

;; Samples the cassette input, counting the sample in <CPERTM>.
;;
;; Out:  carry = the input
CASIN = $BD8A

;; Times one cycle of the cassette signal, starting on the transition <CBTPHA> chose when the leader was found.
;;
;; Out:  CPERTM = the cycle's length
RDCYC = $BD91

;; Waits for the cassette input to go low, then high, counting in <CPERTM>.
WAITLO = $BD97

;; Waits for the cassette input to go high, counting in <CPERTM>.
WAITHI = $BD99

;; Waits for the cassette input to go high, then low, counting in <CPERTM>.
WAITHI2 = $BD9E

;; Waits for the cassette input to go low, counting in <CPERTM>.
WAITLO2 = $BDA0

;; Reads a bit from the cassette: a cycle shorter than <CMPMID> is a 1 (2400 Hz), a longer one a 0 (1200 Hz).
;;
;; Out:  carry = the bit
RDBIT = $BDA5

;; Reads a byte from the cassette, low bit first.
;;
;; Out:  A = the byte
RDBYTE = $BDAD

RDBYTE_BIT = $BDB1

;; Times the cassette input until it goes low, then compares the time with the 1200 and 2400 Hz limits.
;;
;; The flags are left from comparing the time with <CMP1>: a branch on higher finds a time too long for 2400 Hz,
;; and one on lower a time short enough for it. A time too long even for 1200 Hz clears <CPULWD>,
;; which leaves the flags for neither.
;;
;; Out:  B = the time, carry = set when short enough for 2400 Hz
PERLO = $BDB9

;; Times the cassette input until it goes high, as <PERLO> does.
PERHI = $BDBF

PERCMP = $BDC3

PERCMP_DROPOUT = $BDCC

;; Starts the cassette motor and waits <MOTDLY> for it to come up to speed.
MOTORGO = $BDCF

;; Stops the cassette motor and lets interrupts in again.
MOTORSTOP = $BDDC

;; Starts the cassette motor and finds a leader: 96 pairs of cycles in a row, one of 1200 Hz and one of 2400, as a
;; leader's $55 bytes make. The transition they were timed from, high to low or low to high, goes in <CBTPHA>
;; for <RDCYC>.
CASON = $BDE7

CASON_RISE = $BDED

CASON_FALL = $BDEF

CASON_RISE_SHORT = $BDF3

CASON_FALL_LONG = $BDFF

CASON_FALL_SHORT = $BE03

CASON_COUNT = $BE0D

;; Writes a byte to the cassette, low bit first: a 0 as one cycle of 1200 Hz, a 1 as one of 2400 Hz, each cycle
;; played through the DAC from <SINTAB>.
;;
;; In:   A = the byte
SNDBYTE = $BE12

SNDBYTE_BIT = $BE16

SNDBYTE_LOW = $BE23

SNDBYTE_HIGH = $BE30

SNDBYTE_NEXT = $BE3D

;; One cycle of a sine wave in 36 steps, as PIA 1's port A writes it: the DAC's value in bits 2-7.
SINTAB = $BE44

;; Starts the cassette motor and writes a leader of <SYNCLN> $55 bytes.
WRLDR = $BE68

WRLDR_BYTE = $BE73

;; Reads a byte from the serial port, waiting for one, with DTR asserted while it waits.
;;
;; Out:  A = the byte
SERIN = $BE7B

SERIN_WAIT = $BE8B

;; Writes a byte to the serial port, waiting until the last one has gone.
;;
;; In:   A = the byte
SEROUT = $BE98

SEROUT_WAIT = $BE9C

;; Sets the serial port's speed.
;;
;; In:   B = 0 for 110 baud, 1 for 300, 2 for 600, 3 for 1200, 4 for 2400, 5 for 4800 and 6 for 9600
;; Out:  carry = set for any other number
;; Uses: B, X
SERSET = $BEA6

SERSET_BAD = $BEBC

SERSET_DONE = $BEBD

;; The ACIA's rate codes for <SERSET>'s speeds.
SERRATE = $BEBE

;; Sends a byte to the printer on the port <LPTPORT> names. <LPTSND> comes here with B saved.
;;
;; The parallel port also waits until no key is down, as the keyboard's columns take the printer's data.
;;
;; In:   A = the byte, zero = set for the parallel port
LPTSND64 = $BEC5

LPTSND_SERIAL = $BEDB

;; The end of <KEYIN>: sets how long the key found has to be down before it repeats.
;;
;; A key's first repeat takes eight times <RPTRATE>'s interrupts, and each after it <RPTRATE>. <IRQ64> makes a key
;; repeat by forgetting what <KEYBUF> holds.
;;
;; In:   A = the key, or zero
;; Out:  A = the key, or zero, zero = set when none
KEYRPT = $BEE0

KEYRPT_DOWN = $BEE9

KEYRPT_AGAIN = $BEF7

KEYRPT_DONE = $BEFD

;; The part of <SWINIT> for the printer: the parallel port, and no delay after a line.
;;
;; Out:  U = <LPTAUTO>
LPTINIT = $BEFF

;; The end of <LPTNL>'s loop: goes back for the next byte, and after the last waits <LPTDLY> times <BLINK_WAIT>.
LPTNL_NEXT = $BF0C

;; The IRQ handler: quietens the serial port when it interrupted, and otherwise makes the key held down repeat,
;; then goes on to <XIRQSV>.
IRQ64 = $BF20

IRQ64_DONE = $BF31

IRQ64_FIELD = $BF32

IRQ64_EXIT = $BF46

;; Starts the 64K mode, or goes back to it: EXEC 48000 comes here, and so does RESET once the mode has started.
;;
;; It runs from <CASBUF>, as the ROM it is in goes away while it looks at the RAM above.
GO64K = $BF49

;; What <GO64K> copies to <CASBUF> and runs there.
;;
;; When <FLAG64> says the mode has started and the RAM from $C000 still adds up to <SUM64>, it warm starts the
;; BASIC there. Otherwise it switches to the second ROM, with bit 2 of PIA 1's port B, copies it to $C000-$FEFF,
;; and starts it.
;;
;; Errors: ?FC ERROR when the second ROM is not there: it holds "64" at $BFF0
GO64K_COPY = $BF5A

GO64K_LOAD = $BF77

GO64K_WARM = $BFE6

GO64K_END = $BFE9

;; The start of <XIRQSV>, moved here for the JMP to <IRQ64> in its place.
XIRQSV_LOAD = $BFE9

;; The Dragon 64's mark, "64" on its ROMs, which the copy to the 64K mode looks for on the second.
ROMMARK = $BFF0

;; The CPU's interrupt vectors, which point into page 1, but for RESET's.
VECTRS = $BFF2

;; Where a ROM pack in the cartridge port starts.
;;
;; <CARTGO> jumps here when the cartridge's interrupt starts the pack (<FIRQSV>).
;; See: <CARTST>, <CARTGO>
ROMPAK = $C000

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
;; See: <SERACIA>, <HWINIT>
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

