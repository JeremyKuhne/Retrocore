; rom: $F000-$FEFF sha256=4583e45cf774c45f5152489cd03121143b9aab3468ec422da63108551d56a71a
; data: $F002-$F003
; data: $F0C3-$F104
; data: $F31C-$F31C
; data: $F336-$F336
; data: $F56C-$F893
; data: $F8B4-$F8F5
; data: $F9F0-$FEB4
; data: $FED1-$FEFF
;; The names of the Micro-SEP 1600's Spanish BASIC, $F000-$FEFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu M6809

;; EVAL's code, the first function after Disk BASIC's
FN_EVAL = 40

;; UF: undefined function
ERR_UF = 50

;; ATN
TK_ATN = 148

;; SKIPF
TK_SKIPF = 163

;; +
TK_PLUS = 171

;; DEL
TK_DEL = 181

;; RENUM
TK_RENUM = 203

;; MIENTRAS (WHILE), the first command after Disk BASIC's
TK_MIENTRAS = 226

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

;; While <TXCHAR> draws: a line of text's rows, in bytes.
TXROWS = $00

;; A character that ends a scan, such as a string's closing quote; a scratch byte elsewhere.
;;
;; `STRLT3` stops at it or at <ENDCHR>; `INPRD` sets them for INPUT's items and READ's. <SKPLIN> keeps the
;; terminator outside quotes here, <LINGET> a digit, and `ANDOP` the right side's high byte, with <ENDCHR> its
;; low byte.
;; See: <ENDCHR>, `STRLT3`, <SKPLIN>
CHARAC = $01

;; A second character that ends a scan, as <CHARAC> does.
;;
;; <STRLT2> sets both to a quote; `INPRD` sets a comma here and a colon in <CHARAC>. `ANDOP` keeps the right
;; side's low byte here.
;; See: <CHARAC>, `STRLT3`
ENDCHR = $02

;; A scratch byte.
;;
;; `EDITLN` keeps the crunched line's length here, `ANDOP` zero for AND and nonzero for OR, `ARRAY` the number of
;; subscripts, and <FPDIV> the quotient's bytes still to find.
TMPLOC = $03

;; The IFs still open on the line, which an ELSE counts down.
;;
;; `IF` clears it before skipping a false condition's statements, and <SKPLIN> counts each IF it passes; an ELSE
;; belongs to this IF only when the count is back to zero.
;; See: `IF`, <SKPLIN>
IFCTR = $04

;; Nonzero while DIM makes an array.
;;
;; `DIM` passes 1 to `PTRGT2`, which stores it here; `ARRAY` then makes the array, and raises ?DD ERROR when it
;; exists. `ARRAY` keeps it, with <VALTYP> after it, across the subscripts' evaluation.
;; See: `DIM`, `ARRAY`, <VALTYP>
DIMFLG = $05

;; The type of the value just evaluated: 0 a number, in FPA0, or $FF a string, its descriptor at <FPA0>+2.
;;
;; `EVAL` clears it, <PTRGET> sets it for the variable named, and <PUTNEW> sets it for a string just made.
;; <CKTYPE> and <CKNUM> check it, and `EVLPRC` folds it into the comparison's flags so `RELOP` compares strings.
;; See: <CKTYPE>, <PTRGET>, `EVAL`, <PUTNEW>
VALTYP = $06

;; Set once string space has been collected, so that a second shortage is out of string space.
;;
;; <GETSPA> clears it, and calls `GARBAG` the first time there is not room.
;; See: <GETSPA>, `GARBAG`
GARBFL = $07

;; Nonzero to keep a variable search from finding an array, so that FOR's variable is simple.
;;
;; `FOR` sets it to $80, and <PTRGET> ORs it into the character after the name, so a ( never matches; it then
;; clears it. <RSTSTK> clears it too, and so does SOUND, for no reason the code shows.
;; See: <PTRGET>, `FOR`
ARYDIS = $08

;; Zero while READ takes values, nonzero for INPUT.
;;
;; `INPRD` sets it from A: READ enters with A nonzero. `BADINP` and `INPRD` test it to tell the two apart.
;; See: `INPRD`, `READ`, `BADINP`
INPFLG = $09

;; The relational operators a comparison asks for: bit 0 >, bit 1 =, bit 2 <.
;;
;; `EVLPRC` sets it from <TRELFL> as it applies the comparison, and `RELOP` ANDs the result's bit with it.
;; <SIN> uses it for scratch.
;; See: <TRELFL>, `RELOP`, `EVLPRC`
RELFLG = $0A

;; The next free entry in the string descriptor stack, <STRSTK>.
;;
;; <PUTNEW> pushes a descriptor there, `FRETMS` pops the last, and <RSTSTK> empties the stack. `GARBAG` collects
;; the strings of every entry below it.
;; See: <STRSTK>, <LASTPT>, <PUTNEW>, `FRETMS`
TEMPPT = $0B

;; The last entry pushed on the string descriptor stack.
;;
;; <PUTNEW> sets it, and `FRETMS` pops an entry only when it is this one.
;; See: <TEMPPT>, <PUTNEW>, `FRETMS`
LASTPT = $0D

;; A scratch pointer.
;;
;; `FNDFOR` keeps the stack entry it is looking at here, which `FOR` uses to drop an old loop; `ARRAY` keeps the
;; first element of an array it makes.
;; See: `FNDFOR`
TEMPTR = $0F

;; A second scratch pointer.
;;
;; `FNDFOR` keeps the variable of the FOR entry it is looking at here.
;; See: `FNDFOR`
TMPTR1 = $11

;; Floating point accumulator 2's mantissa, four bytes, where multiply and divide build their results.
;;
;; `FMULT` adds into it through `MULBYT`, and <FPDIV> stores the quotient's bytes; `MOVF2` then moves it into
;; FPA0. `RNDNEW` takes a byte of the product from it.
;; See: `FMULT`, <FPDIV>, `MOVF2`
FPA2 = $13

;; The page's columns in bytes, less one in a four-color mode.
TXCOLS = $13

;; From a line of text to the next, less a row, in bytes.
TXDOWN = $15

;; The stack's bottom when it was last checked for room.
;;
;; <CHKMEM> stores S here to compare with; `ARYMUL` uses it for a dimension's size.
;; See: <CHKMEM>
BOTSTK = $17

;; The start of the program, just after the zero byte before it.
;;
;; `COLDST` sets it, at $0601 on 1.0 and $0401 later. <FINDLN>, <LINKLN>, <ERASEP>, `RESTORE`, `GOTO` and the
;; cassette's <CSAVE> and <CLOAD> start from it.
;; See: <VARTAB>, <ERASEP>, <FINDLN>
TXTTAB = $19

;; The start of the simple variables, just past the program.
;;
;; <ERASEP>, `EDITLN` and a CLOAD set it as the program changes size; <CLRSTR> starts the arrays there, and
;; <PTRGET> searches the variables from it to <ARYTAB>.
;; See: <TXTTAB>, <ARYTAB>, <PTRGET>
VARTAB = $1B

;; The start of the arrays, just past the simple variables.
;;
;; <CLRSTR> sets it to <VARTAB>; <PTRGET> moves it up seven bytes for each variable it makes, and `ARRAY` searches
;; the arrays from it to <ARYEND>.
;; See: <VARTAB>, <ARYEND>, `ARRAY`
ARYTAB = $1D

;; The end of the arrays plus one: the start of free memory.
;;
;; <CLRSTR> sets it; <PTRGET> and `ARRAY` move it up as they make variables and arrays. <GETSTK> and `MEM` measure
;; the room from it to the stack.
;; See: <ARYTAB>, <GETSTK>, `MEM`
ARYEND = $1F

;; The start of string space, with the stack just below it.
;;
;; `COLDST` sets it 200 bytes below the top of RAM, and CLEAR (`CLEAR`) where the program asks. <RSTSTK> puts the
;; stack under it, and <GETSPA> raises ?OS ERROR rather than go below it.
;; See: <MEMSIZ>, <STRTAB>, `CLEAR`, <GETSPA>
FRETOP = $21

;; The start of the strings in use, which grow down from <MEMSIZ>.
;;
;; <GETSPA> moves it down to make room, `GARBAG` rebuilds it from the strings still in use, and <FRETMP> moves it up
;; when the last string made is freed. <CLRSTR> sets it to <MEMSIZ>.
;; See: <FRETOP>, <MEMSIZ>, <GETSPA>, `GARBAG`
STRTAB = $23

;; The last string made: where `MOVINS` copies a string's text.
;;
;; <GETSPA> sets it to the room it reserved, and `MOVINS` moves it past what it copies.
;; See: <GETSPA>, `MOVINS`
FRESPC = $25

;; The top of string space: the highest address BASIC uses.
;;
;; `COLDST` sets it to the top of RAM, and CLEAR (`CLEAR`) to one less than the address the program gives.
;; Strings grow down from it.
;; See: <FRETOP>, <STRTAB>, <TOPRAM>
MEMSIZ = $27

;; The line STOP or BREAK left, for CONT.
;;
;; <ENDPRG> sets it when a program stops, and `CONT` takes it back.
;; See: <OLDPTR>, <ENDPRG>, `CONT`
OLDTXT = $29

;; The binary value of a line number, or another 16-bit number being read.
;;
;; <LINGET> builds a line number here, which <FINDLN>, `GOTO`, `EDITLN` and <LIST> use. `INPRD` keeps the
;; statement's place here while it reads an item, and <ADRBYT> keeps POKE's address.
;; See: <LINGET>, <FINDLN>
BINVAL = $2B

;; Where in the program STOP or BREAK left, for CONT: zero when the program cannot be continued.
;;
;; <ENDPRG> sets it from <TINPTR>, <RSTSTK> clears it, and `CONT` raises ?CN ERROR when it is zero.
;; See: <OLDTXT>, <TINPTR>, `CONT`
OLDPTR = $2D

;; Where the statement being run starts.
;;
;; <NEWSTT> sets it before each statement, and <STOP> when BREAK stops one; <ENDPRG> keeps it for CONT, and
;; `BADINP` goes back to it to run INPUT again after ?REDO.
;; See: <NEWSTT>, <OLDPTR>, `BADINP`
TINPTR = $2F

;; The line number of the DATA statement READ is in.
;;
;; `INPRD` sets it as READ moves from line to line, and `BADINP` reports a syntax error in that line.
;; See: <DATPTR>, `INPRD`
DATTXT = $31

;; Where READ takes its next item: just before the program at first.
;;
;; `RESTORE` sets it, and `INPRD` moves it on after READ (`RESTORE_SET`).
;; See: <DATTXT>, `RESTORE`, `READ`
DATPTR = $33

;; Where INPUT or READ is reading its values.
;;
;; `INPRD` sets it to the line typed or to <DATPTR>, and moves it on after each item.
;; See: `INPRD`
DATTMP = $35

;; The name of the variable being looked up: its first character, then its second, with bit 7 set for a string.
;;
;; `PTRGT2` builds it, and <PTRGET> and `ARRAY` search for it and store it in what they make.
;; See: <PTRGET>, `ARRAY`
VARNAM = $37

;; The value of the variable or array element just found.
;;
;; <PTRGET> and `ARRAY` set it.
;; See: <PTRGET>, `ARRAY`
VARPTR = $39

;; A variable's value, kept while an expression is evaluated for it.
;;
;; <LET>, `INPRD` and `NEXT` set it for the variable to store into, and <MOVVAR> and <LETSTR> store there. `FNDFOR`
;; looks for the FOR of the variable here, or with zero sets it to the innermost's.
;; See: <LET>, <MOVVAR>, `FNDFOR`
VARDES = $3B

;; The routine of the operator waiting on the stack.
;;
;; `EVLPRC` keeps the operator's entry here while it decides whether to apply it.
;; See: `EVLPRC`
RELPTR = $3D

;; The relational operators of the comparison being read: bit 0 >, bit 1 =, bit 2 <.
;;
;; `EVLPRC` builds it from >, = and <, and raises ?SN ERROR when one comes twice; it becomes <RELFLG> when the
;; comparison is applied. `RELOP` clears bit 0 when it compares strings.
;; See: <RELFLG>, `EVLPRC`
TRELFL = $3F

;; Scratch: a number packed in five bytes, <V40>-<V44>.
;;
;; <MOVV40> packs FPA0 here: <FADDB> keeps the number it adds a digit to, <ODDPOL> the x its polynomial multiplies
;; by, and `RND` its n. The same bytes are <V41>-<V44> to other routines.
;; See: <MOVV40>, <V41>
V40 = $40

;; RAM code that moves a byte to or from the RAM under this ROM, at Y: <HISCODE>'s copy, whose second instruction
;; <HISUP> and <HISDOWN> change.
HISMOV = $41

;; Scratch, two bytes: the end a block moves up to.
;;
;; <MOVEUP> moves <V47>..<V43> up to end at it, as `EDITLN`, <PTRGET> and `GARBAG` set them. `ARRAY` keeps the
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
;; <MOVEUP> leaves the block's new start here. `MOVV45` packs FPA0 here for `POLY`'s x. `FIN` counts the digits
;; after the point here, <FOUT> the power of ten and then the digits before the point, and `ARYMUL` its bits.
;; See: <MOVEUP>, `MOVV45`, `POLY`
V45 = $45

;; Scratch.
;;
;; `FIN` sets it once a number's point is read.
;; See: `FIN`
V46 = $46

;; Scratch, two bytes: the start of a block to move up.
;;
;; <MOVEUP> moves the block from it; <FINDLN> leaves the line it found here. `FIN` keeps the exponent here and
;; <FOUT> the exponent it shows. `GARBAG` keeps the highest string found.
;; See: <MOVEUP>, <FINDLN>, <V48>
V47 = $47

;; Scratch, two bytes.
;;
;; `FIN` sets it for a negative exponent.
;; See: `FIN`, <V47>
V48 = $48

;; Scratch: nothing in Color BASIC uses it.
V4A = $4A

;; Scratch, two bytes: the descriptor of the string `GARBAG` moves next.
;;
;; See: `GARBAG`
V4B = $4B

;; Scratch, two bytes: a string's descriptor, kept while room is made for a copy.
;;
;; `STRINI` keeps X here, and <LETSTR>, `CAT`, `STRARG` and `SUBSTR` keep the string they are working from.
;; See: `STRINI`, <LETSTR>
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

;; Where the last line's characters start at the latest.
TXLAST = $51

;; Where the last line starts, less a row.
TXFULL = $53

;; Floating point accumulator 0's sign: bit 7 set when negative.
;;
;; <MOVFM> takes it from the packed number's top mantissa bit, and <MOVMF> puts it back. <NEGATE> flips it.
;; See: <FP0EXP>, <FPA0>, <NEGATE>
FP0SGN = $54

;; The coefficients left in a polynomial; the number's sign while `FIN` reads it.
;;
;; `POLY` counts it down. `FIN` sets it for a leading minus sign.
;; See: `POLY`, `FIN`
COEFCT = $55

;; A temporary string descriptor, five bytes: the length, a spare byte, then the text's address.
;;
;; <STRSET> fills it, and <PUTNEW> pushes it onto <STRSTK>. `RELOP` keeps the right string's length and address
;; here while it compares.
;; See: <STRSET>, <PUTNEW>, <STRSTK>
STRDES = $56

;; What fills from the left when a mantissa shifts right: zero, or $FF for a negative integer.
;;
;; <QINT> sets it while it shifts a negative number, and `SHIFTR` fills from it.
;; See: `SHIFTR`, <QINT>
FPCARY = $5B

;; Floating point accumulator 1's exponent: the second operand of arithmetic.
;;
;; `CONUPK` unpacks a number into FPA1, <MOVAF> copies FPA0 into it, and `EVLPRC` pops the left operand into it
;; before an operator's routine runs.
;; See: <FPA1>, <FP1SGN>, <FP0EXP>, `CONUPK`
FP1EXP = $5C

;; Floating point accumulator 1's mantissa, four bytes.
;;
;; <FPDIV> subtracts and shifts it as it divides; `RELOP` holds the left string's descriptor at <FPA1>+2.
;; See: <FP1EXP>, <FP1SGN>
FPA1 = $5D

;; What shows around a character's row: one byte, or two in a four-color mode.
TXBACK = $60

;; Floating point accumulator 1's sign: bit 7 set when negative.
;;
;; See: <FP1EXP>, <FPA1>
FP1SGN = $61

;; The sign of a result: FPA0's sign EOR FPA1's.
;;
;; `CONUPK` and `EVLPRC` set it; <FPADD> adds in two's complement when it is negative, and <MULDIV> gives it to
;; the product or quotient.
;; See: `CONUPK`, <FPADD>, <MULDIV>
RESSGN = $62

;; A row of the character being drawn.
TXBITS = $62

;; The fifth mantissa byte, the bits below FPA0's, kept for rounding.
;;
;; <FPADD>, `FMULT` and <FPDIV> leave their extra bits here, <NORMAL> shifts them in, and `ROUND` rounds on its top
;; bit.
;; See: <NORMAL>, `ROUND`
FPSBYT = $63

;; The next coefficient of a polynomial; a scratch pointer elsewhere.
;;
;; `POLY` steps it through the coefficients. `STRLT3` leaves where a scan stopped here, `ARRAY` an element's size
;; and the index so far, and <FOUT> where the digits start.
;; See: `POLY`, `STRLT3`
COEFPT = $64

;; The line LIST shows next.
;;
;; <LIST> sets it to the range's first line and moves it through the program.
;; See: <LIST>
LSTTXT = $66

;; The line being run, or $FFFF in direct mode.
;;
;; <MAINLP> sets $FFFF, <NEWSTT> each line's number as it reaches it, and `RETURN` and `CONT` the line they go back
;; to. <REPORT> shows it after an error, and INPUT (`INPUT`) is refused in direct mode.
;; See: <NEWSTT>, <MAINLP>, <REPORT>
CURLIN = $68

;; The output device's print zone width.
;;
;; <SETPRM> sets <DEVCFW> to <DEVWID> for the device in <DEVNUM>, and `PRINTL` moves to the next zone with it.
;; See: <SETPRM>, <DEVLCF>, `PRINTL`
DEVCFW = $6A

;; The column of the output device's last print zone: a comma past it starts a new line.
;;
;; See: <SETPRM>, <DEVCFW>, `PRINTL`
DEVLCF = $6B

;; The output device's column.
;;
;; <SETPRM> sets it from the cursor or the printer's carriage; <NEWLIN>, `PRINTL` and TAB( use it.
;; See: <SETPRM>, <NEWLIN>
DEVPOS = $6C

;; The output device's line width; zero for the cassette, which has none.
;;
;; See: <SETPRM>
DEVWID = $6D

;; Nonzero when the output device is the cassette.
;;
;; <SETPRM> sets it. `PRINTL` then ends each item with a carriage return and pads no zones, and `INPRD` reads a
;; whole line as a string.
;; See: <SETPRM>, `PRINTL`
PRTDEV = $6E

;; The device for input and output: 0 the screen, -1 the cassette, -2 the printer; Disk BASIC adds its files.
;;
;; <SETDEV> sets it from a device number, LLIST (`LLIST`) to the printer, and most statements back to the screen
;; when they end. <PUTCHR> and <CONIN> go where it says.
;; See: <SETDEV>, <PUTCHR>, <CONIN>, <SETPRM>
DEVNUM = $6F

;; Nonzero once a cassette file being read has ended.
;;
;; <CONIN> sets it when no characters are left, and <LINEIN> and <MAINLP> then end the line and the load.
;; See: <CONIN>, <LINEIN>, `LDEND`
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
;; `COLDST` sets it after testing RAM a byte at a time, and CLEAR (`CLEAR`) cannot raise <MEMSIZ> past it.
;; See: <MEMSIZ>, `COLDST`
TOPRAM = $74

;; The cassette file's state: 0 closed, 1 open for input, 2 open for output.
;;
;; `OPENIN` and <WRHDR> open it, <CLSONE> closes it, and <CHKIN>, <CHKOUT> and <PUTCHR> check it.
;; See: <CLSONE>, <CHKIN>, <CHKOUT>
FILSTA = $78

;; The characters in the cassette buffer: left to read, or written so far.
;;
;; <RDDATA> sets it from a data block's length, <CONIN> counts it down and <PUTCHR> up; `WDATBK` writes the block
;; when it fills.
;; See: <CINPTR>, <CONIN>, <PUTCHR>
CINCTR = $79

;; Where the next character comes from, or goes to, in the cassette buffer <CASBUF>.
;;
;; See: <CINCTR>, `EMPTYB`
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
;; `WRBLK` and `SEARCH` set it to <CASBUF>, and CLOAD and CSAVE to the program.
;; See: <GETBLK>, <SNDBLK>
CBUFAD = $7E

;; The cassette block's checksum: the sum of its type, length and data.
;;
;; See: <GETBLK>, <SNDBLK>
CCKSUM = $80

;; A cassette block's error: 0 none, 1 a bad checksum, 2 a byte that did not stay in RAM.
;;
;; <GETBLK> sets it, using it first to count the data bytes, and `RDBLK` returns it.
;; See: <GETBLK>, `RDBLK`
CSRERR = $81

;; The width of the cassette pulse just timed; a counter for `RDBYTE` and <CASON>.
;;
;; `RDBYTE` counts the bits of a byte here, and <CASON> the pattern of a leader found so far.
;; See: `RDBYTE`, <CASON>
CPULWD = $82

;; The time of a cassette cycle, counted in samples.
;;
;; `CASIN` counts each sample here, and `RDBIT` and `PERCMP` compare it with the limits.
;; See: `CASIN`, `RDBIT`, <CMPMID>
CPERTM = $83

;; The transition the cassette's cycles are timed from: 0 low to high; $A0, or a Dragon's $60, high to low.
;;
;; <CASON> sets it when it finds the leader, and `RDCYC` follows it.
;; See: <CASON>, `RDCYC`
CBTPHA = $84

;; The last `SINTAB` value written to the DAC, where the next cycle starts.
;;
;; See: `SNDBYT`, `SINTAB`
CLSTSN = $85

;; The graphics block SET, RESET and POINT work on: its bit in the character cell.
;;
;; `GRCELL` sets it.
;; See: `GRCELL`, `SET`, `RESET`, `POINT`
GRBLOK = $86

;; A key the BREAK check read, kept for INKEY$; zero when there is none.
;;
;; <ISCNTC> keeps any key but BREAK and SHIFT-@ here, and `INKEY` returns it first.
;; See: <ISCNTC>, `INKEY`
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
;; See: `SOUND`, `SNDOUT`
SNDTON = $8C

;; SOUND's duration in the video's fields, 60 a second or on most Dragons 50, which their interrupt counts down.
;;
;; See: `SOUND`, `BIRQSV`
SNDDUR = $8D

;; The cassette cycle length between 1200 and 2400 Hz: shorter is a 1.
;;
;; `COLDST` copies 18 here from `DPIMAG`.
;; See: `RDBIT`, <CMP0>, <CMP1>
CMPMID = $8F

;; The longest cassette half cycle that reads as 1200 Hz: longer is a dropout.
;;
;; See: `PERCMP`, <CMP1>
CMP0 = $90

;; The longest cassette half cycle that reads as 2400 Hz.
;;
;; See: `PERCMP`, <CMP0>
CMP1 = $91

;; The $55 bytes a cassette leader has.
;;
;; See: <WRLDR>
SYNCLN = $92

;; The cursor's blink delay: its color changes every eleventh wait.
;;
;; See: <BLINK>
BLKCNT = $94

;; The printer's baud rate constant: half a bit time in <WAITX>'s loops.
;;
;; 88 is 600 baud; 1.0 and 1.1 start it at 87.
;; See: `BAUDLY`, `PRINTR`
LPTBTD = $95

;; The printer's delay after a carriage return.
;;
;; See: `CRDLY`, `PRINTR`
LPTLND = $97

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
;; See: `PRINTR`, <SETPRM>
LPTWID = $9B

;; The printer's carriage position.
;;
;; See: `PRINTR`, <SETPRM>
LPTPOS = $9C

;; The address EXEC runs without an argument: CLOADM's start, or at first ?FC ERROR or, on a Dragon 64 or 200, the 64K
;; mode.
;;
;; See: `EXEC`, `CLOADM`
EXECJP = $9D

;; Gets the program's next character: a routine copied into RAM at power on, from `DPIMAG`.
;;
;; It advances <CHARAD>, then reads the character as <GETCCH> does.
;;
;; Out:  A = the character, carry = set for a digit, zero = set at a statement's end
;; See: <GETCCH>, <CHARAD>, `BROMHK`
GETNCH = $9F

;; Gets the current character again, skipping spaces, as <GETNCH> does without advancing.
;;
;; Out:  A = the character, carry = set for a digit, zero = set at a statement's end
;; See: <GETNCH>, <CHARAD>, `BROMHK`
GETCCH = $A5

;; Where in the program BASIC is reading: the operand of <GETCCH>'s LDA, so the routine reads through it.
;;
;; <GETNCH> advances it; <SETPTR> and <ColorBasic:BACKUP> move it, and <NEWSTT> and the GOTO family set it.
;; See: <GETNCH>, <SETPTR>
CHARAD = $A6

;; The highest byte of a product's low bytes, below FPA2, kept for RND.
;;
;; `FMULT` stores the product's low bytes in <VAB>-<VAE>, and `RNDNEW` adds them into the next random number.
;; See: `FMULT`, `RNDNEW`
VAB = $AB

;; Inherit: <VAB>
VAC = $AC

;; Inherit: <VAB>
VAD = $AD

;; Inherit: <VAB>
VAE = $AE

;; Nonzero while TRON shows each line's number.
;;
;; `TRON` sets it and `TROFF` clears it; `XVEC20` shows the number in brackets before each line it runs.
;; See: `TRON`, `XVEC20`
TRCFLG = $AF

;; The USR table's address: ten addresses, for USR0 to USR9.
;;
;; `XBINIT` points it at <USR0> and fills the table with ?FC ERROR; `DEFUSR` sets an address, and `USRCALL` calls
;; one, through `USRSLOT`.
;; See: `USRSLOT`, `DEFUSR`, `USRCALL`
USRADR = $B0

;; The foreground color, as a pixel's bits.
;;
;; <COLOR> and DRAW's C set it, and `PMOD` and `GRINIT` set 3. `SETWORK` draws in it for PSET and LINE ...,PSET.
;; See: <BAKCOL>, <COLOR>, `SETWORK`
FORCOL = $B2

;; The background color, as a pixel's bits.
;;
;; <COLOR> sets it and `PMOD` clears it; PCLS fills with it, and PRESET draws in it.
;; See: <FORCOL>, <COLOR>, `PCLS`
BAKCOL = $B3

;; The working color: the pixel's bits graphics are drawing in now.
;;
;; `SETWORK` sets it from <FORCOL> or <BAKCOL>, or `SETWORK_COLOR` from a color given; `PAINT` keeps the paint
;; color here, and <ALLCOL> after it.
;; See: <ALLCOL>, `SETWORK`
WCOLOR = $B4

;; The working color in every pixel of a byte, which `PIXSET` masks a pixel out of.
;;
;; See: <WCOLOR>, `PIXSET`, `SETWORK_COLOR`
ALLCOL = $B5

;; The graphics mode, 0 to 4: 0, 2 and 4 two-color, 1 and 3 four-color, with 128 or 256 pixels across and 96 or 192
;; down.
;;
;; `PMOD` and `GRINIT` set it. `PIXRTN` and `RIGHTRTN` choose their routines by it, `GRSCALE` scales points for
;; it, `CHKCOLOR` turns colors into its pixels' bits, and `GRAPHSCREEN` sets the VDG and SAM for it.
;; See: `PMOD`, `PMODETAB`, <HORBYT>
PMODE = $B6

;; The end of the graphics page, its high byte the page's.
;;
;; `PMOD` sets it from the page's start and the mode's page size; PCLS clears up to it, and `PCLEAR` keeps the
;; program above it.
;; See: <BEGGRP>, `PMOD`, `PCLEAR`
ENDGRP = $B7

;; The graphics page's bytes a row: 16 or 32.
;;
;; `PMOD` sets it from `PMODETAB`; `PIXADR2`, `PIXADR4` and `PIXDOWN` step rows by it.
;; See: <PMODE>, `PIXADR2`
HORBYT = $B9

;; The start of the graphics page, its high byte the page's.
;;
;; `PMOD` sets it to the page asked for; `PIXADR2` and `PIXADR4` count from it, and `GRAPHSCREEN` points the SAM at
;; it.
;; See: <ENDGRP>, <GRPRAM>, `PMOD`
BEGGRP = $BA

;; The start of the graphics pages' memory, as its high byte: $06, for $0600.
;;
;; `GRINIT` sets it; `PMOD`, `PCLEAR` and `PAGEADR` count pages from it, 1.5K each.
;; See: <BEGGRP>, `PAGEADR`
GRPRAM = $BC

;; A point's horizontal coordinate: where a line starts, or the pixel being drawn.
;;
;; `GETXY` reads it, `GRSCALE` scales it, and `PIXADR` finds its pixel; `INCX` and `DECX` step it.
;; See: <VERBEG>, <HOREND>, `PIXADR`
HORBEG = $BD

;; A point's vertical coordinate, as <HORBEG> is the horizontal.
;;
;; See: <HORBEG>, <VEREND>, `INCY`
VERBEG = $BF

;; The color set: 0 for the first, 8 for the second, the VDG's CSS bit in PIA 1's port B.
;;
;; `SCREEN` sets it, and `SETCSS` and `GRAPHSCREEN` give it to the VDG; `PPOINT` adds it to a color's number.
;; See: `SCREEN`, `SETCSS`
CSSVAL = $C1

;; Nonzero for PSET, zero for PRESET: which color `SETWORK` chooses.
;;
;; See: `PSET`, `SETWORK`
SETFLG = $C2

;; Where a line ends horizontally; GET and PUT's width, and CIRCLE's last point.
;;
;; `LINEXY` reads it, `DIFFX` measures from <HORBEG> to it, and `DRAWTO` and `CIRCLE` set it.
;; See: <HORBEG>, <VEREND>, `DIFFX`
HOREND = $C3

;; Where a line ends vertically, as <HOREND> is horizontally.
;;
;; See: <VERBEG>, <HOREND>, `DIFFY`
VEREND = $C5

;; The last point drawn's horizontal coordinate: where LINE -(x,y) and DRAW start.
;;
;; <XVEC18> sets it to the screen's middle, 128; `LINE` sets it to each line's end, and `DRAWTO` to each move's.
;; See: <VERDEF>, `LINE`, `DRAWTO`
HORDEF = $C7

;; The last point drawn's vertical coordinate, 96 to start with, as <HORDEF> is the horizontal.
;;
;; See: <HORDEF>
VERDEF = $C9

;; Scratch, two bytes.
;;
;; `CIRCLE` keeps the center's horizontal coordinate here, and `PNTBACK` and `PNTPUSH` keep D.
;; See: `CIRCLE`, `PNTPUSH`
VCB = $CB

;; Scratch, two bytes.
;;
;; `CIRCLE` keeps the center's vertical coordinate here, and `PNTWIDE` a row's length.
;; See: `CIRCLE`, `PNTWIDE`
VCD = $CD

;; Scratch, two bytes.
;;
;; `RENUM` keeps the step here, `GETPUT` its place in the array, and `CIRCLE` the radius.
;; See: `RENUM`, `ARYNEXT`, `CIRCMUL`
VCF = $CF

;; Scratch, two bytes.
;;
;; `RENUM` keeps the first line to renumber here, `GETPUT` the array's end, `PAINT` a row's length, and `CIRCLE`
;; the height's ratio.
;; See: `RENUM`, `ARYNEXT`, `CIRCLE`
VD1 = $D1

;; Scratch, two bytes.
;;
;; `DEL` and `RENUM` keep a line here, `XCLOAD_TYPE` the offset, `USING` the format's characters left, and
;; `GRLIMIT` the page's last point, for `PAINT` and `CIRCLE`.
;; See: `GRLIMIT`, `DEL`, `USING`
VD3 = $D3

;; Scratch: GET and PUT's flag for a pixel at a time.
;;
;; See: `GETPUT`
VD4 = $D4

;; Scratch, two bytes; DRAW's N flag, with its B flag in <VD6>.
;;
;; `RENUM` keeps the new start here, `USING` the format, `GETPUT` PUT's routine for a pixel that is on, `PLAYTONE`
;; how much the timer counts down each sixtieth, and `GRLIMIT` the page's last row.
;; See: `DRAW`, `PLAYTONE`, `USING`
VD5 = $D5

;; Scratch: DRAW's B flag, nonzero to move without drawing; the page's last row's low byte, for `PAINT`.
;;
;; See: `DRAW`, <VD5>
VD6 = $D6

;; Scratch.
;;
;; `EDIT` keeps the line's length here, `PUPOINT` the digits to the next comma, `PAINT` its direction, and
;; `PLAYNUM` a digit.
;; See: `EDIT`, `PUPOINT`, `PAINT`
VD7 = $D7

;; Scratch.
;;
;; `EDIT` keeps whether to show the line here, `USING` the point and the digits after it, `GETPUT` whether it is PUT,
;; `PAINT` the border's color, `CIRCLE` the first point's flag, and PLAY and DRAW the string's characters left.
;; See: `PLAYCHR`, `USING`, `GETPUT`
VD8 = $D8

;; Scratch, two bytes.
;;
;; `USING` keeps the places before the point here, `GETPUT` PUT's routine for a pixel that is off, `PAINT` its
;; pixel routine, PLAY and DRAW the string's next character, and `CIRCLE` the arc's end.
;; See: `PLAYCHR`, `USING`, `PNTBORDER`
VD9 = $D9

;; PRINT USING's field flags: bit 6 commas, bit 5 asterisks, bit 4 a dollar sign, bit 3 a + for a positive
;; number, bit 2 the sign after the digits, bit 0 an exponent.
;;
;; See: `USING`, `PUFOUT`, `PUFILL`
VDA = $DA

;; Set when PIXSET changes a pixel, so PAINT knows whether a row did anything.
;;
;; See: `PIXSET`, `PAINT`
CHGFLG = $DB

;; The stack's place while PAINT works, to go back to when a row painted nothing.
;;
;; See: `PAINT`
TMPSTK = $DC

;; PLAY's octave, 0 to 4 for O1 to O5.
;;
;; See: `PLAYCMD`, `PLAYTONE`
OCTAVE = $DE

;; PLAY's wave's high DAC level: $7E plus four times the volume. A Dragon but the 32 starts it at $B8.
;;
;; <XVEC18> sets the middle volume, and PLAY's V command a new one, with <VOLLOW> after it.
;; See: <VOLLOW>, `PLAYCMD`
VOLHI = $DF

;; PLAY's wave's low DAC level: $7E, or $7C on a Dragon but the 32, less four times the volume. Such a Dragon starts it
;; at $44.
;;
;; See: <VOLHI>
VOLLOW = $E0

;; PLAY's note length: 4 for a quarter note.
;;
;; See: `PLAYCMD`, `PLAYNOTE`
NOTELN = $E1

;; PLAY's tempo, 1 to 255: higher is faster.
;;
;; See: `PLAYCMD`, `PLAYTONE`
TEMPO = $E2

;; PLAY's timer: the note plays until the IRQ handler counts it down to zero.
;;
;; `PLAYTONE` sets it, `PLAYIRQ` counts it down and ends the note, and <ExtendedBasic:XBWMST> clears it.
;; See: `PLAYTONE`, `PLAYIRQ`
PLYTMR = $E3

;; PLAY's dots after the length or note: each makes it half as long again.
;;
;; See: `PLAYDOT`, `PLAYTIME`
DOTVAL = $E5

;; DLOAD's baud rate, as `RSHALF`'s delay: $B0 for 300 baud, $2C for 1200.
;;
;; See: `DLOAD`, `RSHALF`
DLBAUD = $E6

;; Nonzero to draw characters on the background color, zero to draw them over the page. Extended
;; BASIC's start leaves it nonzero, as its <DLBAUD>.
TXOPAQ = $E6

;; DLOAD's timeout: `RSIN` waits this many times 65536 samples for a byte.
;;
;; See: `RSIN`
TIMOUT = $E7

;; The character under the text screen's cursor.
UNDCUR = $E7

;; DRAW's angle, 0 to 3, in quarter turns clockwise.
;;
;; See: `DRAW`, `DRAWBY`
ANGLE = $E8

;; DRAW's scale, 0 to 62, in quarters; 0 is unscaled.
;;
;; See: `DRAW`, `DRAWSCALE`
SCALE = $E9

;; The text's column on the page, in bytes.
TXCOL = $F3

;; 1 in a two-color mode, whose characters are a byte across, 0 in a four-color one.
TXTWOC = $F4

;; The rows between lines of text, 0 to 15.
TXGAP = $F5

;; Nonzero while [, \, ], { and | draw the Spanish characters.
TXALT = $F6

;; Where the next character goes on the page.
TXPOS = $F7

;; The characters' shapes: <TXGLYPHS>, or a program's own.
TXFONT = $F9

;; Nonzero once an ESC has been printed to the page, until a CR: characters are drawn on it.
TXPAGE = $FB

;; A character's bytes across: 1, or 2 in a four-color mode.
TXWIDE = $FC

;; Nonzero to keep the lines that scroll off the text screen.
HISTON = $FD

;; Where the next line that scrolls off goes, in <HISRAM>.
HISPOS = $FE

;; SWI3's JMP, which `VECTRS` sends SWI3 to.
;;
;; Color BASIC leaves it; Disk BASIC uses it.
;; See: `VECTRS`
SW3VEC = $0100

;; SWI2's JMP, which `VECTRS` sends SWI2 to.
;;
;; See: `VECTRS`
SW2VEC = $0103

;; SWI's JMP, which `VECTRS` sends SWI to.
;;
;; See: `VECTRS`
SWIVEC = $0106

;; NMI's JMP, which `VECTRS` sends NMI to; Disk BASIC's controller interrupts through it.
;;
;; See: `VECTRS`
NMIVEC = $0109

;; IRQ's JMP, which `VECTRS` sends IRQ to: `BIRQSV`, the 60 Hz interrupt, until a later ROM changes it.
;;
;; `COLDST` copies the JMPs from here to the end of <COMVEC>'s first table from `PG1IMG`.
;; See: `BIRQSV`, `PG1IMG`, `VECTRS`
IRQVEC = $010C

;; FIRQ's JMP, which `VECTRS` sends FIRQ to: `FIRQSV`, which starts a ROM pack.
;;
;; See: `FIRQSV`, `PG1IMG`
FRQVEC = $010F

;; TIMER's count of the video's fields, 60 a second or on most Dragons 50, where Color BASIC keeps <USRJMP>.
;;
;; `XIRQSV` counts it up, `TIMEQ` sets it and `TIMER` reads it.
;; See: `XIRQSV`, `TIMER`
TIMVAL = $0112

;; USR's JMP: ?FC ERROR in Color BASIC. Extended BASIC keeps TIMER here instead.
;;
;; See: `PG1IMG`
USRJMP = $0112

;; The random number seed, five bytes: RND's last number.
;;
;; See: `RND01`, `RNDNEW`
RVSEED = $0115

;; The keyboard's case: $FF upper, 0 lower; SHIFT-0 toggles it.
;;
;; See: <KEYIN>
CASFLG = $011A

;; The keyboard's debounce delay, in <WAITX>'s loops.
;;
;; See: <KEYIN>, <DEBDEL>
DEBVAL = $011B

;; The JMP that raises a number to a power: ?SN ERROR until Extended BASIC.
;;
;; `OPTAB`'s ^ entry goes here.
;; See: `OPTAB`, `PG1IMG`
EXPJMP = $011D

;; The command tables: ten bytes each for Color, Extended and Disk BASIC.
;;
;; Each table is the number of commands, their reserved words and their routines, then the number of functions,
;; their words and their routines. <GONE2>, `EVAL_FN`, <CRUNCH> and <DETOK> walk them, so a later ROM adds its
;; words by filling its own table.
;; See: `COMWRD`, `COMDSP`, `FUNWRD`, `FUNDSP`, <GONE2>, <CRUNCH>
COMVEC = $0120

;; Extended BASIC's USR0-USR9 addresses: ?FC ERROR, or ?SN ERROR on 1.0, until set.
;;
;; See: `COLDST`
USR0 = $013E

;; The keyboard's columns as the last scan saw them, eight bytes.
;;
;; <KEYIN> compares each column with its byte here to find a key newly pressed.
;; See: <KEYIN>
KEYBUF = $0152

;; The joysticks' positions, 0-63: right horizontal, right vertical, left horizontal, left vertical.
;;
;; `GETJOY` reads all four; `JOYSTK` returns one.
;; See: `GETJOY`, `JOYSTK`
POTVAL = $015A

;; A RAM hook: three bytes Color BASIC fills with RTS, which Extended and Disk BASIC replace with a JMP. Called by
;; OPEN.
;;
;; `COLDST` fills <RVEC0> to <RVEC24> with RTS.
;; See: `OPEN`, `COLDST`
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
;; Called by `PRINTL`, for PRINT, or in a Dragon's BASIC by <GONE2>, before each statement.
RVEC9 = $0179

;; Inherit: <RVEC0>
;; Called by `INPRD`, for INPUT.
RVEC10 = $017C

;; Inherit: <RVEC0>
;; Called by <CHKBRK>, for the BREAK check.
RVEC11 = $017F

;; Inherit: <RVEC0>
;; Called by <LINEIN>, as it reads a line.
RVEC12 = $0182

;; Inherit: <RVEC0>
;; Called by `LDEND`, as loading a program in text ends.
RVEC13 = $0185

;; Inherit: <RVEC0>
;; Called by `EOF`.
RVEC14 = $0188

;; Inherit: <RVEC0>
;; Called by `EVAL`, as it evaluates a term.
RVEC15 = $018B

;; Inherit: <RVEC0>
;; Called by <ERROR>, reserved for ON ERROR GOTO.
RVEC16 = $018E

;; Inherit: <RVEC0>
;; Called by <ERROR>, the error handler.
RVEC17 = $0191

;; Inherit: <RVEC0>
;; Called by `RUN`.
RVEC18 = $0194

;; Inherit: <RVEC0>
;; Called by `FIN`, as it reads a number, or in a Dragon's BASIC by <CLRVAR> and `STRLT3`.
RVEC19 = $0197

;; Inherit: <RVEC0>
;; Called by <NEWSTT>, before each statement.
RVEC20 = $019A

;; Inherit: <RVEC0>
;; Called by `GRCELL`, for SET, RESET and POINT, or in a Dragon's BASIC by `LETSTR`.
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
;; <GETNAM> reads it; <WRHDR> writes it into a header, and `SEARCH` looks for it.
;; See: <GETNAM>, `SEARCH`, <CASBUF>
CFNBUF = $01D1

;; The cassette buffer, 256 bytes: a data block, or a header.
;;
;; A header holds the file's name in its first eight bytes, then its type (0 a BASIC program, 1 data, 2 machine
;; language), the text flag, the gap flag, and for machine language its start and load addresses.
;; See: <CFNBUF>, <WRHDR>, `SEARCH`, <RDDATA>
CASBUF = $01DA

;; The two bytes before the line input buffer, where `EDITLN` puts a new line's number.
;;
;; `EDITLN` copies the line into the program from <LINHDR>-2, with its link and number before the text.
;; See: <LINBUF>, `EDITLN`
LINHDR = $02DA

;; The line input buffer: <LINEIN> reads a line here, and <CRUNCH> crunches it in place.
;;
;; <DETOK> also expands a program line here for LIST.
;; See: <LINEIN>, <CRUNCH>, <DETOK>, <LBUFMX>
LINBUF = $02DC

;; Where a number is turned into text, for PRINT and STR$.
;;
;; <FOUT> writes the text from <STRBUF>+3.
;; See: <FOUT>, `STR`
STRBUF = $03D7

;; The text screen, 32 by 16 characters, $0400-$05FF.
;;
;; The screen stores text as the VDG shows it: $40-$7F normal and $00-$3F inverse, and graphics characters with
;; bit 7 set. <SCRCHR> writes it, <CLRSCN> clears it and `GRCELL` finds a graphics block in it.
;; See: <SCRCHR>, <CLRSCN>, <CURPOS>
VIDRAM = $0400

;; Inherit: <ColorBasic:DEBDEL>
DEBDEL = $045E

;; Where Extended Color BASIC's ROM starts, when one is fitted: it begins with EX.
;;
;; `COLDST` looks for EX here and, when it finds it, jumps to the ROM's start after it, $8002, so Extended BASIC
;; signs on instead.
;; See: `COLDST`
EXBAS = $8000

;; XBINIT where it shows the sign-on
XBINIT_SIGNON = $80B2

;; XBINIT where it shows the sign-on at X
XBINIT_SHOW = $80B5

;; XBINIT past its sign-on: sets the warm start and ends the cold start
XBINIT_RSTVEC = $80B8

;; Inherit: <ExtendedBasic:XBWMST>
XBWMST = $80C0

;; Inherit: <ExtendedBasic:XSIGNON>
XSIGNON = $80E8

;; XSIGNON's last byte before its zero, which Coco3.asm patches to end it sooner
XSIGNON_LAST = $813A

;; Inherit: <ExtendedBasic:XCOMMAND>
XCOMMAND = $813C

;; XCOMMAND's jump to Disk BASIC's commands
XCOMMAND_DISK = $8150

;; Inherit: <ExtendedBasic:XFUNCTION>
XFUNCTION = $8168

;; XFUNCTION's jump to Disk BASIC's functions
XFUNCTION_DISK = $816C

;; Inherit: <ExtendedBasic:XVEC3>
XVEC3 = $8273

;; XVEC3 for a device but the screen
XVEC3_DEVICE = $8279

;; Inherit: <ExtendedBasic:XVEC8>
XVEC8 = $8286

;; Inherit: <ExtendedBasic:XVEC18>
XVEC18 = $829C

;; the statement loop's CLOAD: CLOADM when an M follows, else CLOAD
XVEC20_CLOAD = $8311

;; the statement loop's CSAVE: CSAVEM when an M follows, else CSAVE
XVEC20_CSAVE = $8316

;; Inherit: <ExtendedBasic:COMADR>
COMADR = $836C

;; Inherit: <ExtendedBasic:FRMSTR>
FRMSTR = $8748

;; XVEC19's & check
XVEC19_AMPERSAND = $87E7

;; XVEC19 past its & check: reads the number after &
HEXOCT = $87EB

;; HEXOCT's octal digit: ?SN ERROR for 9, else shifts it in
HEXOCT_OCTAL_DIGIT = $8800

;; HEXOCT's octal loop, where a character that is not a digit ends the number
HEXOCT_OCTAL_CHECK = $880C

;; Inherit: <ExtendedBasic:GIVINT>
GIVINT = $880E

;; GIVINT with FPA0's top bytes left as they are
GIVINT_TYPE = $8812

;; HEXOCT's hex loop, where a character that is not a letter ends the number
HEXOCT_HEX_END = $8826

;; Inherit: <ExtendedBasic:HEXOCT_SHIFT>
HEXOCT_SHIFT = $8834

;; Inherit: <ExtendedBasic:XVEC15>
XVEC15 = $8846

;; NODIRECT's check for a running program
NODIRECT_RUNNING = $886A

;; NODIRECT where it raises ?ID ERROR
NODIRECT_ID = $886C

;; Inherit: <ExtendedBasic:XVEC17>
XVEC17 = $88F0

;; the IRQ handler once the field sync is acknowledged: counts TIMER, then PLAY's and SOUND's timers
XIRQSV_TIMER = $8955

;; DLOAD once files are closed: reads M for DLOADM, then the name and baud
DLOAD_KIND = $8C1B

;; the CoCo 3's RESET, in place of DLOAD: maps the ROM in and starts the CoCo 3
INTRESET = $8C1B

;; Inherit: <ExtendedBasic:PRINTR_BACK>
PRINTR_BACK = $8C1E

;; the CoCo 3's ROM pack start from its FIRQ
CARTFIRQ = $8C28

;; the CoCo 3's ROM pack mapping: the cartridge's ROM at $C000, the ROM switched in
CARTROM = $8C2E

;; the CoCo 3's screen output, which start-up patches into SCRCHR
PUTCHR3 = $8C37

;; the CoCo 3's CLS, which start-up patches in after CLS's hook
CLS3 = $8C46

;; Inherit: <ExtendedBasic:MSERROR>
MSERROR = $8CD0

;; Inherit: <ExtendedBasic:XVEC4>
XVEC4 = $8CF1

;; Inherit: <ExtendedBasic:REPEAT>
REPEAT = $8CF2

;; Inherit: <ExtendedBasic:UNTIL>
UNTIL = $8CFE

;; Inherit: <ExtendedBasic:RELAY>
RELAY = $8D20

;; Inherit: <ExtendedBasic:BUTTONFN>
BUTTONFN = $8D92

;; Inherit: <ExtendedBasic:CMERGE>
CMERGE = $8DC2

;; Inherit: <ExtendedBasic:XVEC9>
XVEC9 = $8E90

;; PCLS with no color: clears to the background color
PCLS_BACK = $9542

;; Inherit: <ExtendedBasic:COLOR>
COLOR = $9546

;; Inherit: <ExtendedBasic:TEXTSCREEN>
TEXTSCREEN = $95AC

;; PMODE with mode B on the page starting at A
PMOD_SET = $962E

;; PMODE's page: reads it and moves the graphics there
PMODE_PAGE = $9650

;; the end of PCLEAR: relinks the program, clears its variables and goes on
PCLEAR_DONE = $96CB

;; GRINIT with the program moved: graphics pages from the page in A
GRINIT_PAGES = $96EC

;; GRINIT's end: erases the program
GRINIT_END = $9703

;; where GET and PUT return to from their hook, which Disk BASIC uses for its own GET and PUT
GETPUT_HOOKED = $975F

;; Inherit: <ExtendedBasic:MUL16>
MUL16 = $9FB5

;; Inherit: <ColorBasic:RESVEC>
RESVEC = $A027

;; the CoCo 3's ROM pack start by hand, for EXEC &HE010
EXECCART = $A05E

;; the CoCo 3's wait for a key, on the hi-res text screen when one is in use
WAITKY3 = $A0CE

;; the cold start's end: makes RESET a warm start, then enters BASIC
COLDST_RSTFLG = $A0E2

;; Inherit: <ColorBasic:BAWMST>
BAWMST = $A0E8

;; Inherit: <ColorBasic:INCHR>
INCHR = $A171

;; Inherit: <ColorBasic:CONIN>
CONIN = $A176

;; CONIN past its hook, for a device but the screen
CONIN_DEVICE = $A17F

;; Inherit: <ColorBasic:BLINK>
BLINK = $A199

;; BLINK where it only waits
BLINK_WAIT = $A1AB

;; Inherit: <ColorBasic:WAITKY>
WAITKY = $A1B1

;; Inherit: <ColorBasic:KEYIN>
KEYIN = $A1CB

;; Inherit: <ColorBasic:PUTCHR>
PUTCHR = $A282

;; PRINTR where it compares the column with the width
PRINTR_COLUMN = $A2E9

;; Inherit: <ColorBasic:SCRCHR>
SCRCHR = $A30A

;; SCRCHR with its registers saved: prints A on the 32-column screen
SCRCHR_SAVED = $A30E

;; Inherit: <ColorBasic:SETPRM>
SETPRM = $A35F

;; SETPRM's end: sets the comma fields, position and width from X, B and A
SETPRM_STORE = $A37C

;; Inherit: <ColorBasic:LINEIN_CLEAR>
LINEIN_CLEAR = $A38D

;; Inherit: <ColorBasic:LINEIN>
LINEIN = $A390

;; LINEIN's check for BREAK
LINEIN_BREAK = $A3C2

;; LINEIN's BREAK check once the carry is set: BREAK ends the line
LINEIN_BRKDONE = $A3C6

;; Inherit: <ColorBasic:CHKIN>
CHKIN = $A3ED

;; Inherit: <ColorBasic:NOTOPN>
NOTOPN = $A3FB

;; Inherit: <ColorBasic:CHKOUT>
CHKOUT = $A406

;; Inherit: <ColorBasic:CLSALL>
CLSALL = $A426

;; CLSALL past its hook: closes the cassette's file
CLSALL_CASSETTE = $A429

;; Inherit: <ColorBasic:CLSONE>
CLSONE = $A42D

;; closing a cassette file for output: writes the end of file block
CLSONE_EOF = $A444

;; Inherit: <ColorBasic:CSAVE>
CSAVE = $A44C

;; the end of CSAVE: writes the end of file block
CSAVE_END = $A491

;; Inherit: <ColorBasic:CLOAD>
CLOAD = $A498

;; CLOADM once its file is found: reads the offset and loads the file
CLOADM_OFFSET = $A505

;; the end of CLOAD and CLOADM: stops the cassette motor
CLOAD_MOTOR = $A53B

;; Inherit: <ColorBasic:CHKBRK>
CHKBRK = $A549

;; Inherit: <ColorBasic:SETCUR>
SETCUR = $A554

;; Inherit: <ColorBasic:GETNAM>
GETNAM = $A578

;; Inherit: <ColorBasic:MOVEXU>
MOVEXU = $A59A

;; Inherit: <ColorBasic:COMDEV>
COMDEV = $A5A2

;; Inherit: <ColorBasic:GETDEV>
GETDEV = $A5A5

;; Inherit: <ColorBasic:SETDEV>
SETDEV = $A5AE

;; Inherit: <ColorBasic:NAMEND>
NAMEND = $A5C5

;; NAMEND after the name: ?SN ERROR unless the statement has ended
NAMEND_CHECK = $A5C7

;; EOF past its hook, with the device saved and set: the cassette's or the screen's answer
EOF_CHECK = $A5DA

;; the end of EOF: gives the device back from the stack and returns B as the result
EOF_RESULT = $A5E4

;; OPEN once its mode and device are read: reads the file's name and opens it
OPEN_NAME = $A603

;; Inherit: <ColorBasic:FMERR>
FMERR = $A616

;; Inherit: <ColorBasic:IOERR>
IOERR = $A619

;; Inherit: <ColorBasic:AOERR>
AOERR = $A61C

;; Inherit: <ColorBasic:DNERR>
DNERR = $A61F

;; Inherit: <ColorBasic:RDDATA>
RDDATA = $A635

;; the end of RDDATA: the buffer's count from A, its pointer at its start
RDDATA_COUNT = $A644

;; Inherit: <ColorBasic:FINDFL>
FINDFL = $A648

;; Inherit: <ColorBasic:WRHDR>
WRHDR = $A65F

;; Inherit: <ColorBasic:GETBLK>
GETBLK = $A70B

;; Inherit: <ColorBasic:CASON>
CASON = $A77C

;; Inherit: <ColorBasic:DELAY>
DELAY = $A7D1

;; Inherit: <ColorBasic:WAITX>
WAITX = $A7D3

;; Inherit: <ColorBasic:WRLDR>
WRLDR = $A7D8

;; Inherit: <ColorBasic:MOTOROFF>
MOTOROFF = $A7E9

;; Inherit: <ColorBasic:SNDBLK>
SNDBLK = $A7F4

;; Inherit: <ColorBasic:CLS>
CLS = $A910

;; CLS past its hook: clears the screen, to the color given when there is one
CLS_HOOKED = $A913

;; Inherit: <ColorBasic:CLRSCN>
CLRSCN = $A928

;; SOUND with its tone set and its duration in B: plays it
SOUND_DURATION = $A951

;; Inherit: <ColorBasic:SNDOFF>
SNDOFF = $A974

;; Inherit: <ColorBasic:SNDON>
SNDON = $A976

;; Inherit: <ColorBasic:SELMUX>
SELMUX = $A9A2

;; the IRQ handler past its field sync check: SOUND's timer
BIRQSV_SOUND = $A9BB

;; Inherit: <ColorBasic:MSGOK>
MSGOK = $ABED

;; Inherit: <ColorBasic:MOVEUP>
MOVEUP = $AC1E

;; Inherit: <ColorBasic:GETSTK>
GETSTK = $AC33

;; Inherit: <ColorBasic:CHKMEM>
CHKMEM = $AC37

;; Inherit: <ColorBasic:OMERR>
OMERR = $AC44

;; Inherit: <ColorBasic:ERROR>
ERROR = $AC46

;; ERROR past its first hook
ERROR_HOOKED = $AC49

;; the error handler's message: the two letters at X+B, then ERROR and the line
ERROR_SHOW = $AC60

;; ERROR after its code's two letters: shows ERROR and the line, then prompts
ERROR_MESSAGE = $AC65

;; Inherit: <ColorBasic:REPORT>
REPORT = $AC68

;; Inherit: <ColorBasic:OKPRMT>
OKPRMT = $AC73

;; OKPRMT after its new line: shows OK and goes on to the main loop
OKPRMT_OK = $AC76

;; Inherit: <ColorBasic:MAINLP>
MAINLP = $AC7C

;; where the main loop runs a crunched direct line
MAINLP_RUN = $AC9D

;; Inherit: <ColorBasic:ERRCHR>
ERRCHR = $ACA0

;; EDITLN with the line number read: crunches the line and puts it in the program
EDITLN_NUMBER = $ACA8

;; Inherit: <ColorBasic:LINKLN>
LINKLN = $ACEF

;; LINKLN from the line at X
LINKLN_LINE = $ACF1

;; Inherit: <ColorBasic:FINDLN>
FINDLN = $AD01

;; FINDLN's search from the line at X
FINDLN_NEXT = $AD05

;; Inherit: <ColorBasic:ERASEP>
ERASEP = $AD19

;; Inherit: <ColorBasic:CLRVAR>
CLRVAR = $AD21

;; Inherit: <ColorBasic:CLRSTR>
CLRSTR = $AD26

;; Inherit: <ColorBasic:RSTSTK>
RSTSTK = $AD33

;; RSTSTK with the stack reset: clears OLDPTR so CONT cannot continue
RSTSTK_OLDPTR = $AD3F

;; RSTSTK's end: allows arrays again and returns
RSTSTK_ARYDIS = $AD43

;; Inherit: <ColorBasic:NEWSTT>
NEWSTT = $AD9E

;; GONE after the statement: back to NEWSTT, the interpreter's loop
GONE_LOOP = $ADC4

;; Inherit: <ColorBasic:GONE2>
GONE2 = $ADC6

;; runs the command whose place is in A from the table at X
GONE_DISPATCH = $ADD4

;; Inherit: <ColorBasic:ISCNTC>
ISCNTC = $ADEB

;; ISCNTC once a key is read: BREAK stops, SHIFT-@ pauses
ISCNTC_KEY = $ADF0

;; ISCNTC's key that is not BREAK: pauses for SHIFT-@, or keeps the key
ISCNTC_NOTBRK = $ADF4

;; Inherit: <ColorBasic:STOP>
STOP = $AE09

;; Inherit: <ColorBasic:STOPIT>
STOPIT = $AE11

;; Inherit: <ColorBasic:ENDPRG>
ENDPRG = $AE15

;; Inherit: <ColorBasic:SETPTR>
SETPTR = $AEBB

;; Inherit: <ColorBasic:ULERR>
ULERR = $AED2

;; Inherit: <ColorBasic:DATA>
DATA = $AEE0

;; Inherit: <ColorBasic:REM>
REM = $AEE3

;; Inherit: <ColorBasic:SKPLIN>
SKPLIN = $AEEB

;; Inherit: <ColorBasic:ON>
ON = $AF42

;; ON once n is read: reads GOTO or GOSUB and its lines
ON_GO = $AF45

;; Inherit: <ColorBasic:LINGET>
LINGET = $AF67

;; Inherit: <ColorBasic:LET>
LET = $AF89

;; where LET's expression returns to, with the variable's type on the stack
LET_VALUE = $AF9A

;; Inherit: <ColorBasic:LETSTR>
LETSTR = $AFA4

;; LETSTR once it knows the string must be copied into string space
LETSTR_COPY = $AFB1

;; where INPUT # returns to once CHKIN has opened the file for input
INPDEV_FILE = $B00C

;; INPUT once its prompt is shown: reads the first line from the device
INPDEV_LINE = $B01E

;; INPLIN without its prompt: reads a line into the line input buffer
INPLIN_READ = $B035

;; INPUT's line read, ended by BREAK: stops as STOP does
INPLIN_BREAK = $B03C

;; where INPUT reads its next item, from the text at X
INPRD_ITEM = $B069

;; Inherit: <ColorBasic:FRMNUM>
FRMNUM = $B141

;; Inherit: <ColorBasic:CKNUM>
CKNUM = $B143

;; Inherit: <ColorBasic:CKSTR>
CKSTR = $B146

;; Inherit: <ColorBasic:CKTYPE>
CKTYPE = $B148

;; CKTYPE's ?TM ERROR: raises a type mismatch
TMERR = $B151

;; Inherit: <ColorBasic:FRMEVL>
FRMEVL = $B156

;; FRMEVL without backing up first
FRMEVL_START = $B158

;; where FRMEVL's first term returns to
FRMEVL_TERM = $B166

;; Inherit: <ColorBasic:STRLIT>
STRLIT = $B244

;; Inherit: <ColorBasic:PARENS>
PARENS = $B262

;; Inherit: <ColorBasic:SYNRPR>
SYNRPR = $B267

;; Inherit: <ColorBasic:SYNLPR>
SYNLPR = $B26A

;; Inherit: <ColorBasic:SYNCOM>
SYNCOM = $B26D

;; Inherit: <ColorBasic:SYNCHR>
SYNCHR = $B26F

;; Inherit: <ColorBasic:SNERR>
SNERR = $B277

;; evaluates the variable at the program's place as a term
EVAL_VAR = $B284

;; calls the function at B's place in the table at X, then checks for a number
EVAL_FN_DISPATCH = $B2CE

;; Inherit: <ColorBasic:PTRGET>
PTRGET = $B357

;; PTRGT2 with DIMFLG already set
PTRGT2_NAME = $B35C

;; Inherit: <ColorBasic:ISLETC>
ISLETC = $B3A2

;; Inherit: <ColorBasic:POSINT>
POSINT = $B3E6

;; Inherit: <ColorBasic:POSCHK>
POSCHK = $B3E9

;; Inherit: <ColorBasic:INTCNV>
INTCNV = $B3ED

;; Inherit: <ColorBasic:FCERR>
FCERR = $B44A

;; Inherit: <ColorBasic:GIVB>
GIVB = $B4F3

;; Inherit: <ColorBasic:GIVABF>
GIVABF = $B4F4

;; Inherit: <ColorBasic:STRSPA>
STRSPA = $B50F

;; Inherit: <ColorBasic:STRSET>
STRSET = $B511

;; Inherit: <ColorBasic:STRLX>
STRLX = $B516

;; Inherit: <ColorBasic:STRLT2>
STRLT2 = $B518

;; STRLT2 with the terminator in A
STRLT2_ENDS = $B51A

;; Inherit: <ColorBasic:PUTNEW>
PUTNEW = $B54C

;; Inherit: <ColorBasic:GETSPA>
GETSPA = $B56D

;; Inherit: <ColorBasic:MOVSTR>
MOVSTR = $B643

;; Inherit: <ColorBasic:FRESTR>
FRESTR = $B654

;; Inherit: <ColorBasic:FREFAC>
FREFAC = $B657

;; Inherit: <ColorBasic:FRETMP>
FRETMP = $B659

;; returns the string just made as a function's result
CHRSTR_DONE = $B69B

;; Inherit: <ColorBasic:FIRSTC>
FIRSTC = $B6A4

;; LEFT$ once its arguments are read: the string's first B characters
LEFT_START = $B6AD

;; Inherit: <ColorBasic:GETBYT>
GETBYT = $B70B

;; Inherit: <ColorBasic:BYTCHK>
BYTCHK = $B70E

;; Inherit: <ColorBasic:ADRBYT>
ADRBYT = $B734

;; Inherit: <ColorBasic:COMBYT>
COMBYT = $B738

;; Inherit: <ColorBasic:GETADR>
GETADR = $B73D

;; Inherit: <ColorBasic:ADRCHK>
ADRCHK = $B740

;; Inherit: <ColorBasic:LIST>
LIST = $B764

;; Inherit: <ColorBasic:DETOK>
DETOK = $B7C2

;; detokenizing a line: the next ROM's table
DETOK_TABLE = $B7F3

;; detokenizing a line, in a ROM's table: the token's place in it
DETOK_FIND = $B7F9

;; Inherit: <ColorBasic:CRUNCH>
CRUNCH = $B821

;; CRUNCH's search of a ROM's words, with U at the table before it
CRUNCH_TABLE = $B89D

;; CRUNCH once the commands are searched: the functions' tables next
CRUNCH_FUNCTIONS = $B8D4

;; CRUNCH's step to the next ROM's table, or to the functions after the last
CRUNCH_SEARCH = $B8D7

;; PRINT @ once its position is read: moves the cursor there
PRINT_AT_CURSOR = $B902

;; PRINT @ with the cursor moved: the comma, then the rest of PRINT
PRINT_AT_COMMA = $B905

;; Inherit: <ColorBasic:PRNTCR>
PRNTCR = $B958

;; Inherit: <ColorBasic:NEWLIN>
NEWLIN = $B95C

;; NEWLIN after SETPRM: a new line unless the device is at the start of one
NEWLIN_CHECK = $B95F

;; Inherit: <ColorBasic:STROUT1>
STROUT1 = $B99C

;; Inherit: <ColorBasic:STRPRT>
STRPRT = $B99F

;; prints B characters from X
STRPRT_COUNT = $B9A2

;; Inherit: <ColorBasic:OUTSPC>
OUTSPC = $B9AC

;; Inherit: <ColorBasic:OUTQST>
OUTQST = $B9AF

;; Inherit: <ColorBasic:ADDHLF>
ADDHLF = $B9B4

;; Inherit: <ColorBasic:FSUBX>
FSUBX = $B9B9

;; Inherit: <ColorBasic:FADDX>
FADDX = $B9C2

;; Inherit: <ColorBasic:FPADD>
FPADD = $B9C5

;; Inherit: <ColorBasic:NORMAL>
NORMAL = $BA1C

;; sets FPA0's exponent and sign to A, so zero with A clear
ZEROF0_EXP = $BA3A

;; Inherit: <ColorBasic:OVERR>
OVERR = $BA92

;; Inherit: <ColorBasic:FPONE>
FPONE = $BAC5

;; Inherit: <ColorBasic:FMULX>
FMULX = $BACA

;; Inherit: <ColorBasic:MULDIV>
MULDIV = $BB48

;; Inherit: <ColorBasic:MULDIV_SIGN>
MULDIV_SIGN = $BB5C

;; Inherit: <ColorBasic:MUL10>
MUL10 = $BB6A

;; Inherit: <ColorBasic:DIV10>
DIV10 = $BB82

;; Inherit: <ColorBasic:FDIVX>
FDIVX = $BB8F

;; Inherit: <ColorBasic:FPDIV>
FPDIV = $BB91

;; Inherit: <ColorBasic:MOVFM>
MOVFM = $BC14

;; Inherit: <ColorBasic:MOVV40>
MOVV40 = $BC2F

;; Inherit: <ColorBasic:MOVVAR>
MOVVAR = $BC33

;; Inherit: <ColorBasic:MOVMF>
MOVMF = $BC35

;; MOVFA with FPA1's sign in A
MOVFA_SIGN = $BC4C

;; Inherit: <ColorBasic:MOVAF>
MOVAF = $BC5F

;; Inherit: <ColorBasic:SIGN>
SIGN = $BC6D

;; compares FPA0 with the number at X, as FCOMP does, when their signs agree
FCOMP_SAME = $BCA0

;; Inherit: <ColorBasic:QINT>
QINT = $BCC8

;; Inherit: <ColorBasic:INT>
INT = $BCEE

;; Inherit: <ColorBasic:FADDB>
FADDB = $BD99

;; Inherit: <ColorBasic:FMAX9>
FMAX9 = $BDB6

;; Inherit: <ColorBasic:FMAX10>
FMAX10 = $BDBB

;; Inherit: <ColorBasic:FBILN>
FBILN = $BDC0

;; Inherit: <ColorBasic:INPRT>
INPRT = $BDC5

;; Inherit: <ColorBasic:LINPRT>
LINPRT = $BDCC

;; Inherit: <ColorBasic:FOUT>
FOUT = $BDD9

;; Inherit: <ColorBasic:FHALF>
FHALF = $BEC0

;; Inherit: <ColorBasic:FPWRTB>
FPWRTB = $BEC5

;; Inherit: <ColorBasic:NEGATE>
NEGATE = $BEE9

;; Inherit: <ColorBasic:ODDPOL>
ODDPOL = $BEF0

;; Inherit: <ColorBasic:POLYX>
POLYX = $BEFF

;; Inherit: <ColorBasic:SIN>
SIN = $BF78

;; the end of SIN: negates FPA0, then finishes the sine
SIN_NEGATE = $BFA6

;; Where a ROM pack in the cartridge port starts.
;;
;; `CARTGO` jumps here when the cartridge's interrupt starts the pack (`FIRQSV`).
;; See: `CARTST`, `CARTGO`
ROMPAK = $C000

;; Disk BASIC's start
DKCOLD = $C002

;; Disk BASIC 1.1's start-up where it shows the sign-on at X
DKINIT_SIGNON = $C0DC

;; Disk BASIC 1.1's console in hook, for a disk file
DVEC4_FILE = $C5C2

;; Disk BASIC 1.1's console out hook, for a disk file
DVEC3_FILE = $CC22

;; Where <TXCHAR> is, for programs that draw text on the graphics page.
SPTEXT = $F002

;; Puts BASIC into Spanish by hand with a disk controller fitted, where the start-up leaves Disk BASIC's English:
;; nothing in the ROMs comes here, so it is for EXEC &HF000. Without one, clears the screen and does nothing.
SPANISH = $F004

;; Starts the Spanish BASIC: Extended BASIC's cold start jumps here in place of its sign-on (<XBINIT_SIGNON>). With a
;; disk controller fitted, Disk BASIC starts instead, in English.
SPSTART = $F00D

;; Puts the Spanish words, commands, functions, errors and screen in place of BASIC's, sets the text on graphics pages
;; to its start, then signs on and goes on with the cold start: Disk BASIC's with a controller fitted, else Extended
;; BASIC's.
SPINIT = $F029

;; The sign-on.
SPSIGNON = $F0C3

;; The console in hook: keys typed at the screen come through the screen editor here. The down arrow starts moving the
;; cursor about the screen (<EDITMOVE>), and the right arrow types the character under the cursor again.
;;
;; Out:  A = the character
EDITIN = $F105

EDITIN_MINE = $F111

EDITIN_SCREEN = $F11C

EDITIN_KEY = $F11E

EDITIN_RIGHT = $F134

EDITIN_DONE = $F13C

;; Moves the cursor about the screen: I, J, K and M go up, left, right and down, round the edges. N and U
;; scroll back and forward through the lines that have left the screen (<HISDOWN>, <HISUP>). The down arrow ends it.
EDITMOVE = $F144

EDITMOVE_END = $F176

EDITMOVE_UP = $F17B

EDITMOVE_LEFT = $F182

EDITMOVE_TOP = $F186

EDITMOVE_RIGHT = $F191

EDITMOVE_DOWN = $F195

EDITMOVE_BOTTOM = $F19A

EDITMOVE_TO = $F1A3

EDITMOVE_OLDER = $F1AB

EDITMOVE_NEWER = $F1B0

;; Turns a character as the screen holds it into ASCII.
;;
;; In:   A = the screen's code
;; Out:  A = the ASCII code
SCRASC = $F1B5

SCRASC_UPPER = $F1BD

SCRASC_DONE = $F1C3

;; Blinks the cursor while it moves: every eleventh call changes its color, then waits a moment, as <BLINK> does.
EDITBLINK = $F1C4

EDITBLINK_WAIT = $F1DA

;; Scrolls the screen up a line, taking the line that comes in at the bottom from the RAM at <HISRAM>, where the top
;; line goes.
;;
;; Keeps: A, B, X, Y
HISUP = $F1DD

HISUP_TOP = $F1F0

HISUP_MOVE = $F202

HISUP_ROW = $F205

HISUP_BOTTOM = $F219

;; Scrolls the screen down a line, taking the line that comes in at the top from the RAM at <HISRAM>, where the bottom
;; line goes.
;;
;; Keeps: A, B, X, Y
HISDOWN = $F229

HISDOWN_BOTTOM = $F244

HISDOWN_ROW = $F256

HISDOWN_TOP = $F26A

;; The console out hook: draws characters on the graphics page while it shows, once an ESC has been printed (<TXCHAR>).
;; Otherwise the screen goes back to text, and a line about to scroll off the top goes to the RAM at <HISRAM>.
;;
;; In:   A = the character
SPOUT = $F27D

SPOUT_SCREEN = $F288

SPOUT_PAGE = $F293

SPOUT_TEXT = $F297

SPOUT_KEEP = $F2AC

SPOUT_COPY = $F2BA

SPOUT_KEPT = $F2CC

SPOUT_DONE = $F2D3

;; Copies <HISCODE> into RAM at <HISMOV>, set to store at Y.
HISINIT = $F2D5

HISINIT_COPY = $F2DC

;; Moves a byte to the RAM under this ROM: <HISINIT> copies it to <HISMOV>, as the ROMs are out while it runs.
HISCODE = $F2E6

;; Tests for a disk controller's ROM, which starts with "DK".
;;
;; Out:  zero = set when there is one
;; Keeps: A, B
HASDISK = $F2EF

HISCODE_END = $F2EF

;; Moves a byte to or from the RAM under this ROM, as <HISMOV> is set, with interrupts off while the ROMs are out.
HISRUN = $F2FA

;; Draws a character on the graphics page, or carries out a control character. <SPTEXT> points here.
;;
;; In:   A = the character
;; Keeps: A, B, X, Y, U
TXCHAR = $F301

;; Does <TXCHAR>'s work. ESC starts text at <HORBEG>, <VERBEG>, where the last graphics
;; statement left them; other codes go through <TXPUT_CODE>.
TXPUT = $F307

TXPUT_AT = $F31D

;; Works out the columns and lines of text in the graphics mode.
TXSETUP = $F32E

TXSETUP_FOUR = $F337

;; Draws a character, or carries out a control character, at <TXPOS>, moving up the page first when the line is past
;; its end.
TXPUT_CHAR = $F33C

TXPUT_LOW = $F354

TXPUT_EDGE = $F366

;; SO switches [, \, ], { and | between themselves and the Spanish characters. Codes from the space up are drawn.
TXPUT_CODE = $F377

;; CR ends the line, and the text until the next ESC.
TXPUT_CR = $F383

TXPUT_CR_END = $F390

;; Moves the page up a line, and clears the last line in the background color.
TXSCROLL = $F39C

TXSCROLL_COPY = $F3A5

TXSCROLL_CLEAR = $F3BF

TXPUT_KEEP = $F3C8

;; FF clears the page and goes to its top left corner.
TXPUT_FF = $F3CB

;; VT goes to the top left corner without clearing the page.
TXPUT_HOME = $F3D9

;; LF goes down a line in the same column.
TXPUT_LF = $F3E3

TXLINE = $F3E7

TXLINE_AT = $F406

;; TAB goes on to the next column that is a multiple of eight.
TXPUT_TAB = $F40B

TXPUT_TAB_NEXT = $F40F

;; BS goes back a column, or to the end of the line above.
TXPUT_BS = $F419

TXPUT_BS_BACK = $F427

TXPUT_BS_DONE = $F43E

TXPUT_BS_UP = $F43F

;; BEL sounds a tone.
TXPUT_BEL = $F44D

;; EOT draws characters over what is on the page.
TXPUT_OVER = $F459

;; STX draws them on the background color.
TXPUT_OPAQUE = $F45F

TXPUT_RTS = $F465

;; Draws a character, then moves on a column.
TXDRAW = $F466

TXDRAW_BRACE = $F47A

TXDRAW_FONT = $F486

TXDRAW_ROW = $F490

;; Draws a row of a character in a four-color mode, each pixel two bits wide.
TXDRAW_FOUR = $F4AF

;; Moves on a column, to the next line at the end of one, scrolling past the last.
TXNEXT = $F4DE

TXNEXT_LINE = $F4F0

TXNEXT_KEEP = $F4F5

;; Keeps in <TXBACK> what shows around a row's pixels: the page's own, or the background color after an STX.
;;
;; In:   A = the row's pixels, X = the byte
TXMASK = $F508

TXMASK_OPAQUE = $F511

TXMASK_KEEP = $F513

;; Draws a row's pixels in the foreground color with <TXBACK> around them.
;;
;; In:   A = the row's pixels, X = the byte
TXSTORE = $F516

;; As <TXMASK>, for the two bytes of a four-color row.
;;
;; In:   D = the row's pixels, X = the first byte
TXMASK2 = $F51D

TXMASK2_OPAQUE = $F529

TXMASK2_KEEP = $F52D

;; As <TXSTORE>, for the two bytes of a four-color row, unless they are past the page.
;;
;; In:   D = the row's pixels, X = the first byte
TXSTORE2 = $F530

TXSTORE2_DONE = $F53E

;; Works out the page's sizes: from a line to the next less a row, a line's rows, and where the last lines start.
TXSIZES = $F53F

;; The characters, eight rows each from the top, from the space to code $7F, then the Spanish ones.
TXGLYPHS = $F56C

;; Runs a command of the fourth table: the seven this BASIC adds, <SPCOM>'s, or a user's own after them.
;;
;; In:   A = the token
SPCMD = $F894

SPCMD_USER = $F8A0

;; Runs a function of the fourth table: EVAL and BOTON, or a user's own after them.
;;
;; In:   B = the token's code times two
SPFUN = $F8A4

SPFUN_OWN = $F8AC

;; The words of the commands this BASIC adds, from <TK_MIENTRAS>.
SPCOM = $F8B4

;; The functions' words, from <FN_EVAL>.
SPFNS = $F8DB

;; The commands' routines, as <SPCOM>'s words.
SPCOMDSP = $F8E4

;; The functions' routines, as <SPFNS>'s words.
SPFUNDSP = $F8F2

;; Runs MIENTRAS (WHILE): MIENTRAS condition HACER goes on while the condition is true, and otherwise goes on after
;; the MFIN that matches it. The stack keeps the token, the line and where the condition is, for MFIN.
WHILE = $F8F6

WHILE_SKIP = $F910

WHILE_NEXT = $F914

WHILE_LINE = $F917

WHILE_WORD = $F91E

WHILE_MFIN = $F937

WHILE_FALSE = $F93F

WHILE_TRUE = $F946

;; Goes on after the statement that starts a loop.
LOOPBODY = $F94C

;; Skips to the statement's end, the line's end, or a THEN, past strings.
;;
;; In:   A = the character that ends the search, a colon or a quote
;; Out:  A = the character it stopped at, 0 at the line's end
SKIPTO = $F951

SKIPTO_CHAR = $F953

SKIPTO_TOKEN = $F969

SKIPTO_THEN = $F971

SKIPTO_DONE = $F975

;; Goes on to the next line of the program, unless there is none.
;;
;; Out:  A = 0 at the program's end
NEXTLINE = $F977

NEXTLINE_DONE = $F985

;; Runs MFIN (WEND): goes back to the MIENTRAS that the stack keeps.
;;
;; Errors: ?SN ERROR without one, shown in Spanish as every error is
WEND = $F986

WEND_AGAIN = $F991

;; Runs the EVAL function: the value of an expression in a string.
;;
;; Errors: ?ID ERROR outside a program; ?TM ERROR when the value is a string or the argument is empty
EVALFN = $F99B

EVALFN_RUN = $F9A3

EVALFN_TEXT = $F9B3

EVALFN_DONE = $F9D5

;; Shows an error in Spanish, then prompts. <MSERROR> comes here.
;;
;; In:   B = the error's code
SPERROR = $F9D7

;; The errors' messages, as <SPERRTAB> has them.
SPERR_NF = $F9F0

SPERR_SN = $F9FF

SPERR_RG = $FA11

SPERR_OD = $FA23

SPERR_FC = $FA30

SPERR_OV = $FA46

SPERR_OM = $FA59

SPERR_UL = $FA67

SPERR_BS = $FA79

SPERR_DD = $FA87

SPERR_DV0 = $FA9A

SPERR_ID = $FAAE

SPERR_TM = $FAC2

SPERR_OS = $FAD2

SPERR_LS = $FAE9

SPERR_ST = $FAF9

SPERR_CN = $FB19

SPERR_FD = $FB2F

SPERR_AO = $FB48

SPERR_DN = $FB58

SPERR_IO = $FB6D

SPERR_FM = $FB85

SPERR_NO = $FB99

SPERR_IE = $FBAB

SPERR_DS = $FBC7

SPERR_UF = $FBDB

SPERR_NE = $FBEE

;; ?REESCRIBE, asking for INPUT's line again, which Color BASIC's <ColorBasic:MSGRDO> gives way to.
SPREDO = $FBF8

;; The RAM under this ROM that keeps the last sixteen lines to leave the text screen.
HISRAM = $FC00

;; Where each error's message is, less one, in the order of the errors' codes.
SPERRTAB = $FC04

;; Color BASIC's commands and operators.
SPCOLOR = $FC3A

;; Color BASIC's functions.
SPCOLORFNS = $FD0E

;; Extended BASIC's commands.
SPEXT = $FD5C

;; Extended BASIC's functions.
SPEXTFNS = $FDE6

;; Disk BASIC's commands.
SPDCOM = $FE24

;; Disk BASIC's functions.
SPDFNS = $FE9F

;; Runs a command of Disk BASIC's table when this ROM's words are in it, with no disk to run them: ?SN ERROR, or a
;; command of the table after it, through <SPCMD>.
;;
;; In:   A = the token
SPDCMD = $FEB5

SPDCMD_USER = $FEBC

;; Runs a function of Disk BASIC's table with no disk: ?FC ERROR, or a function of the
;; table after it, through <SPFUN>.
;;
;; In:   B = the token's code times two
SPDFUN = $FEC6

SPDFUN_FC = $FECE

;; Unused: the English words for this BASIC's own commands and functions.
SPENGLISH = $FED1

;; PIA 0: the keyboard, the joystick comparator and the video's sync interrupts.
;;
;; Port A, at <PIA0>, reads the keyboard's rows in bits 0-6 and the joystick comparator in bit 7; port B, at <PIA0>+2,
;; strobes the keyboard's columns. CA1 takes the VDG's HS and CB1 its FS, the field sync that `BIRQSV` counts, 60 Hz or
;; on most Dragons 50; both interrupt outputs drive IRQ. CA2 and CB2 select the analog multiplexer's input (<SELMUX>).
;; `INITHW` sets it up; <KEYIN> and `KEYRD` scan the keyboard and `GETJOY` reads the joysticks. A Dragon's port B also
;; has the printer's data.
;; See: <PIA1>, <KEYIN>, `GETJOY`, <SELMUX>, `BIRQSV`
PIA0 = $FF00

;; The 6-bit DAC, PIA 1's port A bits 2-7, which plays sound and the cassette's output and finds the joysticks'
;; positions.
;;
;; `SNDBYT` writes `SINTAB`'s steps to it for the cassette, `SNDOUT` the steps of SOUND's wave, and `GETJOY` searches
;; with it against the comparator.
;; See: <PIA1>, `SINTAB`, `GETJOY`
DA = $FF20

;; PIA 1: the DAC, the cassette, single-bit sound, the VDG's mode and the cartridge's interrupt.
;;
;; Port A, at <PIA1>, drives the 6-bit DAC in bits 2-7 and serial output in bit 1, and reads the cassette in bit
;; 0. Port B, at <PIA1>+2, reads serial input and the printer's busy line in bit 0 and the RAM size jumper in bit
;; 2, drives single-bit sound in bit 1, and sets the VDG's mode in bits 3-7. CA2 runs the cassette motor
;; (`MOTORON`), CB2 enables sound (<SNDON>), and CB1 takes the cartridge's CART line, whose FIRQ starts a ROM pack
;; (`FIRQSV`). On a Dragon port A's bit 1 strobes the printer, port B's bit 0 is only its busy line, and port B's bit 2
;; chooses the ROM on all but the 32.
;; See: <DA>, <PIA0>, `SNDBYT`, `PRINTR`, `CASIN`, `FIRQSV`
PIA1 = $FF20

;; The SAM's control bits, $FFC0-$FFDF: a write to an even address clears a bit and to the odd one after it sets
;; it.
;;
;; The bits are the VDG's mode (V0-V2), the display offset (F0-F6), the page (P1), the CPU rate (R0-R1), the
;; memory size (M0-M1) and the map type (TY). `INITHW` clears them all, then sets the display offset for the
;; text screen at <VIDRAM> and the memory size for the RAM chips the jumper names.
;; See: `INITHW`, <VIDRAM>
SAMREG = $FFC0

