; rom: $A000-$BFFF sha256=fcf5943eab778b90321ed580942fbf5d2a2edd20fb833e82668b5ca17a62db93
; rom: $A000-$BFFF sha256=8b2bdaa5d5de42cb90dccc618c893aa0f5c39fb26e35c724daf8e9c5648a3ee5
; data: $A000-$A00D
; data: $A0E1-$A0E1
; data: $A10D-$A11C
; data: $A132-$A139
; data: $A13D-$A170
; data: $A26E-$A281
; data: $A304-$A304
; data: $A597-$A597
; data: $A618-$A618
; data: $A61B-$A61B
; data: $A61E-$A61E
; data: $A743-$A743
; data: $A85C-$A87F
; data: $A89B-$A89B
; data: $A927-$A927
; data: $A975-$A975
; data: $A9FE-$A9FE
; data: $AA29-$ABF8
; data: $AED1-$AED1
; data: $AEE2-$AEE2
; data: $AEEA-$AEEA
; data: $AFCF-$AFD5
; data: $B048-$B048
; data: $B0E8-$B0F7
; data: $B145-$B145
; data: $B14E-$B14E
; data: $B159-$B159
; data: $B1CB-$B1CD
; data: $B269-$B269
; data: $B26C-$B26C
; data: $B2C6-$B2C6
; data: $B2D4-$B2D4
; data: $B3DF-$B3E3
; data: $B449-$B449
; data: $B4F2-$B4F2
; data: $B7DF-$B7DF
; data: $B9AE-$B9AE
; data: $BA5B-$BA5B
; data: $BAC5-$BAC9
; data: $BB7D-$BB81
; data: $BB8E-$BB8E
; data: $BC32-$BC32
; data: $BDB6-$BDC4
; data: $BEC0-$BEE8
; data: $BF74-$BF77
; data: $BFBD-$BFFF
; runs: $A11D-$A128 at $009F
;; The names of the Color BASIC, $A000-$BFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu M6809

;; Prológica's CP 400, from Brazil: Color BASIC 1.1 and Extended BASIC 1.1, and its CP 450 controller's Disk BASIC,
;; from 1.1, with Cp450.asm.
CLONE_CP400 = 1

;; The GIME's interrupt bit for the cartridge.
EI0 = 1

;; INIT0's low bit of the ROM map.
MC0 = 1

;; The GIME's interrupt bit for the keyboard.
EI1 = 2

;; INIT0's high bit of the ROM map.
MC1 = 2

;; Codimex's CD-6809, from Brazil, as its ROMs of 1984 are: Color BASIC 1.1 and Extended BASIC 1.0. Its
;; controller's Disk BASIC, of 1986, is from 1.0, with Ados.asm.
CLONE_CD6809 = 4

;; The GIME's interrupt bit for serial data.
EI2 = 4

;; INIT0's bit for the standard cartridge select, SCS, at $FF40.
MC2 = 4

;; INIT0's bit that keeps $FE00-$FEFF in the last block of RAM whatever the MMU maps there: the constant page.
MC3 = 8

;; The GIME's interrupt bit for the vertical border.
VBORD = 8

;; INIT0's bit that lets the GIME's interrupts reach FIRQ.
FEN = 16

;; The GIME's interrupt bit for the horizontal border.
HBORD = 16

;; INIT0's bit that lets the GIME's interrupts reach IRQ.
IEN = 32

;; The GIME's interrupt bit for its timer.
TMR = 32

;; The hi-res graphics screen's first block: blocks $30-$33, 32K, which task 1 maps at <HRESSCRN>.
BLOCK6_0 = 48

;; HGET and HPUT's buffers, at <HRESBUFF>; start-up's RAM.
BLOCK6_4 = 52

;; The block task 1 keeps its stack in, at <TMPSTACK>.
BLOCK6_5 = 53

;; The block the hi-res text screen is in, which `SELTEXT` maps at <HRESSCRN>.
BLOCK6_6 = 54

;; The 64K block BASIC runs in: blocks $38 to $3F, mapped in order to $0000-$FFFF.
BLOCK7_0 = 56

;; INIT0's bit that turns the MMU on, which maps each 8K of the 64K address space to a block of RAM or ROM.
;;
;; See: <MMUREG>
MMUEN = 64

;; INIT0's bit for the CoCo compatible mode: the video and the SAM's display bits work as the VDG's did.
COCO = 128

;; SKIPF
TK_SKIPF = 163

;; +
TK_PLUS = 171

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

;; The width of the cassette pulse just timed; a counter for <RDBYTE> and <CASON>.
;;
;; <RDBYTE> counts the bits of a byte here, and <CASON> the pattern of a leader found so far.
;; See: <RDBYTE>, <CASON>
CPULWD = $82

;; The time of a cassette cycle, counted in samples.
;;
;; <CASIN> counts each sample here, and <RDBIT> and <PERCMP> compare it with the limits.
;; See: <CASIN>, <RDBIT>, <CMPMID>
CPERTM = $83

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
;; See: <SOUND>, <BIRQSV>
SNDDUR = $8D

;; The cassette cycle length between 1200 and 2400 Hz: shorter is a 1.
;;
;; <COLDST> copies 18 here from <DPIMAG>.
;; See: <RDBIT>, <CMP0>, <CMP1>
CMPMID = $8F

;; The longest cassette half cycle that reads as 1200 Hz: longer is a dropout.
;;
;; See: <PERCMP>, <CMP1>
CMP0 = $90

;; The longest cassette half cycle that reads as 2400 Hz.
;;
;; See: <PERCMP>, <CMP0>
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
;; See: <BAUDLY>, <PRINTR>
LPTBTD = $95

;; The printer's delay after a carriage return.
;;
;; See: <CRDLY>, <PRINTR>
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

;; The hi-res graphics mode HSCREEN set, 0 when none is on; DLOAD's baud rate, `DLBAUD`, on a CoCo 2.
HRMODE = $E6

;; The hi-res text screen's width, 40 or 80, or 0 for the 32-column screen; DLOAD's timeout, `TIMOUT`, on a CoCo 2.
HRWIDTH = $E7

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

;; IRQ's JMP, which <VECTRS> sends IRQ to: <BIRQSV>, the 60 Hz interrupt, until a later ROM changes it.
;;
;; <COLDST> copies the JMPs from here to the end of <COMVEC>'s first table from <PG1IMG>.
;; See: <BIRQSV>, <PG1IMG>, <VECTRS>
IRQVEC = $010C

;; FIRQ's JMP, which <VECTRS> sends FIRQ to: <FIRQSV>, which starts a ROM pack.
;;
;; See: <FIRQSV>, <PG1IMG>
FRQVEC = $010F

;; USR's JMP: ?FC ERROR in Color BASIC. Extended BASIC keeps TIMER here instead.
;;
;; See: <PG1IMG>
USRJMP = $0112

;; The random number seed, five bytes: RND's last number.
;;
;; See: <RND01>, <RNDNEW>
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
;; <OPTAB>'s ^ entry goes here.
;; See: <OPTAB>, <PG1IMG>
EXPJMP = $011D

;; The command tables: ten bytes each for Color, Extended and Disk BASIC.
;;
;; Each table is the number of commands, their reserved words and their routines, then the number of functions,
;; their words and their routines. <GONE2>, <EVAL_FN>, <CRUNCH> and <DETOK> walk them, so a later ROM adds its
;; words by filling its own table.
;; See: <COMWRD>, <COMDSP>, <FUNWRD>, <FUNDSP>, <GONE2>, <CRUNCH>
COMVEC = $0120

;; Extended BASIC's USR0-USR9 addresses: ?FC ERROR, or ?SN ERROR on 1.0, until set.
;;
;; See: <COLDST>
USR0 = $013E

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

;; The text screen, 32 by 16 characters, $0400-$05FF.
;;
;; The screen stores text as the VDG shows it: $40-$7F normal and $00-$3F inverse, and graphics characters with
;; bit 7 set. <SCRCHR> writes it, <CLRSCN> clears it and <GRCELL> finds a graphics block in it.
;; See: <SCRCHR>, <CLRSCN>, <CURPOS>
VIDRAM = $0400

;; The delay between the cursor's color changes, and the keyboard's debounce delay, in <DELAYX>'s loops.
;;
;; <BLINK> waits this long after each call, so the cursor changes color about every eleventh; <COLDST> copies it
;; into <DEBVAL> from <PG1IMG>, and <KEYIN> waits <DEBVAL>'s loops before it takes a key.
;; See: <BLINK>, <DEBVAL>, <KEYIN>
DEBDEL = $045E

;; Where task 1 and `SELTEXT` map the hi-res screens: graphics from here to $9FFF, text to $3FFF.
HRESSCRN = $2000

;; The stack pointer, kept while `ROMTORAM` borrows S.
COPYSTK = $5F00

;; The end of the range `ROMTORAM` copies.
COPYEND = $5F02

;; Where Extended Color BASIC's ROM starts, when one is fitted: it begins with EX.
;;
;; <COLDST> looks for EX here and, when it finds it, jumps to the ROM's start after it, $8002, so Extended BASIC
;; signs on instead.
;; See: <COLDST>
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

;; The ROM calls Radio Shack documents: each holds the address of a routine, so a program calls one with
;; `JSR [POLCAT]`, and later ROMs can move a routine without moving its entry.
;;
;; See: <KEYIN>, <PUTCHR>, <CASON>, <GETBLK>, <SNDBLK>, <GETJOY>, <WRLDR>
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

;; Restarts BASIC after RESET: warm starts through <RSTVEC> when <RSTFLG> holds $55 and the warm start's first
;; instruction is NOP, and otherwise cold starts.
;;
;; <RESVEC> sets up the hardware first, then comes here.
WARMCK = $A00E

;; The RESET vector: sets up the PIAs and the SAM, then checks for a warm start.
RESVEC = $A027

;; Sets up the PIAs, the SAM and the direct page as at power on, then jumps to Y.
;;
;; PIA 0's ports read the keyboard's rows and drive its columns; PIA 1's drive the DAC, the VDG and serial
;; output and read the cassette, serial input and the RAM size jumper. The SAM's control bits are all cleared,
;; for a text screen at $0400, then set for the RAM the jumper says: 4K, 16K or 64K chips.
;;
;; In:   Y = where to go next
;; Out:  DP = 0
INITHW = $A02A

;; Starts a ROM pack by hand, for EXEC &HE010 (`EXECCARTVEC`): maps the cartridge's ROM in and jumps to it.
EXECCART = $A05E

INITHW_64K = $A070

INITHW_DONE = $A072

;; Cold starts BASIC: clears the bottom 1K of RAM and the screen, finds the top of RAM, copies the direct page's
;; and page 1's starting values, points the RAM hooks at RTS, starts Extended BASIC when it is there, and signs
;; on.
COLDST = $A074

COLDST_CLEAR = $A077

COLDST_TOP = $A093

COLDST_HOOKS = $A0C0

;; Waits for a key, blinking the cursor, then blanks it, on the hi-res text screen when one is in use; the
;; start-up patches <WAITKY> to come here.
;;
;; Out:  A = the key
WAITKY3 = $A0CE

WAITKY3_LOOP = $A0D6

COLDST_RSTFLG = $A0E2

;; The warm start <RSTVEC> holds: BASIC keeps its program, sends its output to the screen, clears it and
;; prompts.
;;
;; It must start with NOP, which <WARMCK> checks for.
BAWMST = $A0E8

BAWMST_OK = $A0F3

;; The FIRQ handler: starts the ROM pack when its CART line interrupted, and otherwise returns.
FIRQSV = $A0F6

;; Starts the ROM pack in the cartridge port: waits a moment, then sets up the hardware and jumps to $C000 with
;; <RSTFLG> cleared, so RESET cold starts.
CARTST = $A0FC

CARTGO = $A108

;; The direct page's starting values from <CMPMID> to <EXECJP>, and the <GETNCH> routine after them: 28 bytes
;; that <COLDST> copies to $008F.
DPIMAG = $A10D

;; Page 1's starting values from <IRQVEC> to the end of Color BASIC's <COMVEC> table: 30 bytes that <COLDST>
;; copies to $010C.
PG1IMG = $A129

;; The sign-on message, ended by a zero.
SIGNON = $A147

;; Microsoft's name, or a clone's maker's or blanks in its place, ended by a zero.
MSFT = $A166

;; Reads a character from the console, as <CONIN> does, without bit 7.
;;
;; Out:  A = the character
INCHR = $A171

;; Reads a character from the console: the keyboard, blinking the cursor until a key is pressed, or the next
;; character of the cassette file.
;;
;; Out:  A = the character, CINBFL = $FF at the cassette file's end
;; Calls: RVEC4
CONIN = $A176

CONIN_TAPE = $A186

CONIN_DONE = $A197

;; Blinks the cursor: every eleventh call changes its color, then waits a moment.
;;
;; Uses: A, B, X
BLINK = $A199

BLINK_WAIT = $A1AB

;; Waits while X counts down, as <WAITX> does.
DELAYX = $A1AE

;; Waits for a key, blinking the cursor, then blanks the cursor.
;;
;; Out:  A = the key
WAITKY = $A1B1

WAITKY_LOOP = $A1B3

WAITKY_BLANK = $A1B9

WAITKY_DONE = $A1BF

;; Checks quickly whether any key or joystick button is down, and reads the key when one is.
;;
;; Out:  A = the key, or zero, zero = set when none
KEYCHK = $A1C1

;; Scans the keyboard for a key newly pressed, debounces it and turns it into ASCII.
;;
;; Each column is strobed in turn and its rows compared with what <KEYBUF> held, so only a key that has just gone
;; down counts. The key's number, eight for each row plus the column, gives a letter directly, and the other keys
;; through <CONTAB>. SHIFT-0 toggles <CASFLG> instead of returning a key. The key must still be down after
;; <DEBVAL>'s delay, and no joystick button down, or it is ignored.
;;
;; Out:  A = the key, or zero, zero = set when none
KEYIN = $A1CB

KEYIN_COLUMN = $A1D9

KEYIN_ROW = $A1F4

KEYIN_DEBOUNCE = $A20C

KEYIN_DONE = $A220

KEYIN_NONE = $A22B

KEYIN_EXIT = $A22C

;; Tests the SHIFT key.
;;
;; In:   U = <PIA0>
;; Out:  A = $40 when SHIFT is down, else zero
SHIFTQ = $A22E

;; Strobes a column and reads the keyboard's rows.
;;
;; In:   B = the strobe, U = <PIA0>
;; Out:  A = the rows, a 0 bit for each key down
KEYSTB = $A238

;; Reads the keyboard's rows with the joystick comparator's bit set, and SHIFT's row set too when its column is
;; strobed, so SHIFT never counts as a key.
;;
;; In:   U = <PIA0>
;; Out:  A = the rows
KEYRD = $A23A

KEYRD_DONE = $A244

KEYIN_AT = $A245

KEYIN_OTHER = $A247

KEYIN_SHIFTED = $A25D

KEYIN_CONTROL = $A264

KEYIN_TABLE = $A26A

;; The codes of the keys that are not letters, digits or punctuation, unshifted and then shifted.
CONTAB = $A26E

;; Writes a character to the device in <DEVNUM>: the screen, the printer, or the cassette file's buffer, which
;; is written as a block when it fills.
;;
;; In:   A = the character
;; Calls: RVEC3
PUTCHR = $A282

PUTCHR_TAPE = $A29E

PUTCHR_DONE = $A2A6

;; Writes the cassette buffer as a data block, then starts a new one.
;;
;; Uses: B, X
WDATBK = $A2A8

;; Writes the cassette buffer's <CINCTR> bytes as a block, then starts a new one.
;;
;; In:   B = the block's type: 0 the header, 1 data, $FF the end of the file
;; Uses: B, X
WRBLK = $A2AA

;; Sends a character to the serial printer at <LPTBTD>'s rate, waiting while the printer is busy, and counts
;; its column so a full line or a carriage return ends with the line delay.
;;
;; In:   A = the character
PRINTR = $A2BF

PRINTR_BUSY = $A2C3

PRINTR_BIT = $A2D0

PRINTR_COLUMN = $A2E9

PRINTR_CR = $A2ED

PRINTR_READY = $A2F3

;; Sends a marking bit, a 1, to the serial port.
SERMRK = $A2FB

;; Sends a bit to the serial port and holds it for a bit time.
;;
;; In:   B = the bit, in bit 1
SERBIT = $A2FD

;; Waits half a bit time at the printer's baud rate.
BAUDLY = $A302

;; Waits the printer's carriage return delay.
CRDLY = $A305

;; Writes a character to the screen at the cursor and scrolls when the cursor passes the bottom.
;;
;; Backspace erases the character before the cursor, a carriage return blanks the rest of the line, and other
;; control characters are ignored. Text is stored as the VDG shows it: $40-$5F upper case, $60-$7F punctuation
;; and digits, and lower case as inverse upper case. Graphics characters, with bit 7 set, are stored as they are.
;;
;; In:   A = the character
SCRCHR = $A30A

SCRCHR_SAVED = $A30C

SCRCHR_ENTER = $A31D

SCRCHR_BLANK = $A323

SCRCHR_TEXT = $A32F

SCRCHR_FLIP = $A340

SCRCHR_STORE = $A342

SCRCHR_CURSOR = $A344

SCRCHR_SCROLL = $A34E

SCRCHR_DONE = $A35D

;; Sets the print parameters, <DEVCFW> to <DEVWID>, for the device in <DEVNUM>: 16-column fields on the
;; 32-column screen, the printer's own settings, or no line length for the cassette.
;;
;; Calls: RVEC2
SETPRM = $A35F

SETPRM_SCREEN = $A373

SETPRM_STORE = $A37C

SETPRM_TAPE = $A384

;; Clears the screen, then reads a line as <LINEIN> does.
LINEIN_CLEAR = $A38D

;; Reads a line of up to 249 characters, <LBUFMX>-1, from the console into <LINBUF>, echoing it.
;;
;; The left arrow erases a character, SHIFT-left arrow the whole line, and CLEAR the screen and the line. BREAK
;; ends the line with the carry set; ENTER, or the end of a cassette file, ends it with the carry clear. A zero
;; follows the line.
;;
;; Out:  X = <LINBUF>, carry = set when BREAK ended the line
;; Calls: RVEC12
LINEIN = $A390

LINEIN_KEY = $A39A

LINEIN_ERASE = $A3B4

LINEIN_ERASE_LOOP = $A3B8

LINEIN_BREAK = $A3C2

LINEIN_ENTER = $A3C8

LINEIN_END = $A3CC

LINEIN_DONE = $A3CD

LINEIN_CHAR = $A3D9

LINEIN_ECHO = $A3E8

;; Checks that the device in <DEVNUM> can be read: the screen, or the cassette when its file is open for
;; input. Disk BASIC adds its files through the hook.
;;
;; Errors: ?NO ERROR when the cassette file is closed, ?FM ERROR when it is open for output
;; Calls: RVEC5
CHKIN = $A3ED

;; Raises ?NO ERROR: the file is not open.
NOTOPN = $A3FB

CHKIN_OPEN = $A400

CHKIN_MODE = $A403

;; Checks that the device in <DEVNUM> can be written: the screen, the printer, or the cassette when its file is
;; open for output.
;;
;; Errors: ?NO ERROR when the cassette file is closed, ?FM ERROR when it is open for input
;; Calls: RVEC6
CHKOUT = $A406

CHKIN_DONE = $A415

;; Runs CLOSE: with no devices closes every file, and otherwise each device listed.
CLOSE = $A416

CLOSE_NEXT = $A41B

;; Closes every file: in Color BASIC, the cassette's.
;;
;; Calls: RVEC7
CLSALL = $A426

CLSALL_CASSETTE = $A429

;; Closes the file on the device in <DEVNUM>, then sets <DEVNUM> to the screen. A cassette file open for output
;; writes what is left in its buffer, then the end of file block.
;;
;; Calls: RVEC8
CLSONE = $A42D

CLSONE_EOF = $A444

CLSONE_SHUT = $A449

CLSONE_DONE = $A44B

;; Runs CSAVE: writes the program to the cassette as a header and then blocks of 255 bytes, or with ,A as text,
;; as LIST would show it.
CSAVE = $A44C

CSAVE_BINARY = $A469

CSAVE_BLOCK = $A478

CSAVE_SEND = $A48C

CSAVE_END = $A491

;; Runs CLOAD and, with M, CLOADM: finds the named file on the cassette and loads a program, in binary or text,
;; in place of the one in memory.
CLOAD = $A498

;; Ends loading a program in text: closes the cassette file and prompts.
;;
;; Calls: RVEC13
LDEND = $A4BF

CLOAD_BINARY = $A4C8

CLOAD_MODE = $A4CD

CLOAD_PROGRAM = $A4D0

CLOAD_BLOCK = $A4D8

CLOAD_FAILED = $A4F8

CLOAD_IO = $A4FB

;; Runs CLOADM: loads a machine language file to its own address, or offset by the number after a comma, and
;; sets <EXECJP> to its start.
CLOADM = $A4FE

CLOADM_OFFSET = $A505

CLOADM_HEADER = $A511

CLOADM_BLOCK = $A52E

CLOAD_MOTOR = $A53B

;; Runs EXEC: jumps to the address given, or to <EXECJP>, the last CLOADM's start, and keeps the address given.
EXEC = $A53E

EXEC_GO = $A545

;; Checks for BREAK, except when <DEVNUM> has the cassette.
;;
;; Calls: RVEC11
CHKBRK = $A549

;; Moves the cursor for PRINT @ to the position the expression gives, 0-511.
;;
;; Errors: ?FC ERROR past 511
SETCUR = $A554

;; Runs the INKEY$ function: the key pressed since the last call, or the one the BREAK check saw, as a one-letter
;; string, or an empty string when none was.
INKEY = $A564

INKEY_KEY = $A56B

;; Reads a cassette file's name, if one follows, into <CFNBUF>: its length, then the name padded with spaces to
;; eight characters.
GETNAM = $A578

GETNAM_BLANK = $A57F

;; Copies eight bytes from X to U.
MOVE8 = $A598

;; Copies B bytes from X to U.
;;
;; In:   B = the count, X = from, U = to
;; Out:  X, U = just past the bytes
MOVEXU = $A59A

GETNAM_DONE = $A5A1

;; Reads a comma, then a device number, as <GETDEV> does.
COMDEV = $A5A2

;; Reads a device number, with or without #, and makes it the device in <DEVNUM>.
;;
;; In:   A = the current character
GETDEV = $A5A5

GETDEV_NUMBER = $A5AB

;; Makes the number in FPA0 the device in <DEVNUM>: -2 the printer, -1 the cassette, 0 the screen, or one Disk
;; BASIC adds through the hook.
;;
;; Errors: ?DN ERROR for any other number
;; Calls: RVEC1
SETDEV = $A5AE

SETDEV_DONE = $A5C4

;; Reads a cassette file's name, which must end the statement.
NAMEND = $A5C5

NAMEND_CHECK = $A5C7

;; Raises ?SN ERROR unless the statement has ended.
;;
;; In:   zero = set at the statement's end, as <GETCCH> leaves it
ENDSTM = $A5C9

;; Runs the EOF function: -1 when the cassette file being read has no characters left, else 0.
;;
;; Calls: RVEC14
EOF = $A5CE

EOF_CHECK = $A5DA

EOF_RESULT = $A5E4

;; Returns B, sign extended, as the function's result.
;;
;; In:   B = the result
SGNB = $A5E8

;; Runs SKIPF: finds the named file, or the next, and reads past it.
SKIPF = $A5EC

;; Runs OPEN "I" or OPEN "O": opens the cassette for reading or writing a file of data in text. The screen and,
;; for output, the printer open too, with nothing to do.
;;
;; Calls: RVEC0
OPEN = $A5F6

OPEN_NAME = $A603

;; Raises ?FM ERROR: a file used in the wrong mode.
FMERR = $A616

;; Raises ?IO ERROR: the cassette could not be read.
IOERR = $A619

;; Raises ?AO ERROR: the file is already open.
AOERR = $A61C

;; Raises ?DN ERROR: a device number out of range.
DNERR = $A61F

OPENIN = $A624

;; Reads the cassette file's next data block into the buffer, and sets the buffer's count and pointer.
;;
;; Errors: ?IO ERROR when the block cannot be read, or is a header
RDDATA = $A635

RDDATA_COUNT = $A644

;; Finds the named file's header on the cassette.
;;
;; Errors: ?AO ERROR when a file is already open, ?IO ERROR when the cassette cannot be read
FINDFL = $A648

;; Empties the cassette buffer.
EMPTYB = $A650

EMPTYB_PTR = $A652

OPEN_DONE = $A657

OPENOUT = $A658

;; Writes the header of a file in text with gaps, as <WRHDR> does.
;;
;; In:   A = the file's type
WRHDRT = $A65C

;; Writes a cassette file's header with the name in <CFNBUF>, opening the file for output.
;;
;; In:   A = the file's type: 0 a BASIC program, 1 data, 2 machine language
;;       X = the text flag in the high byte and the gap flag in the low
;; Errors: ?AO ERROR when a file is already open
WRHDR = $A65F

;; Searches the cassette for the header of the file named in <CFNBUF>, or for any file when no name was given.
;;
;; In direct mode the screen shows S while searching and each file's name as it passes, then F when the file
;; is found.
;;
;; Out:  zero = set when found, else <CSRERR> holds the error, or zero for a block that is not a header
SEARCH = $A681

SEARCH_NEXT = $A686

SEARCH_HEADER = $A696

SEARCH_COMPARE = $A6A6

SEARCH_SHOWN = $A6B4

SEARCH_FOUND = $A6CB

SEARCH_DONE = $A6D0

;; Reads past the rest of a cassette file, its blocks with or without gaps, to its end.
;;
;; Out:  zero = set at the end of the file, else <CSRERR> is nonzero
SKIPFL = $A6D1

SKIPFL_CONTINUOUS = $A6D9

SKIPFL_GAPS = $A6DF

SKIPFL_CHECK = $A6E5

SKIPFL_END = $A6ED

;; Inverts the character at the top left of the screen, the cassette's activity indicator, in direct mode.
FLPIND = $A6F3

;; Shows a character at the top left of the screen in direct mode.
;;
;; In:   A = the character, as the screen stores it
SHOWIND = $A6F8

SHOWIND_DONE = $A700

;; Starts the motor, reads a block as <GETBLK> does, and stops the motor, for files with gaps between blocks.
;;
;; Out:  B = <CSRERR>, zero = set when the block was read
RDBLK = $A701

RDBLK_END = $A705

;; Reads a cassette block into the buffer at <CBUFAD>: waits for the $3C sync byte, then reads the block's type,
;; length, data and checksum. The motor must already be running and the leader found.
;;
;; Out:  BLKTYP, BLKLEN = the block's type and length, X = just past its data
;;       zero = set when read, else <CSRERR> = 1 for a bad checksum or 2 when RAM did not hold a byte
GETBLK = $A70B

GETBLK_SYNC = $A712

GETBLK_DATA = $A72B

GETBLK_SUM = $A73B

GETBLK_MEMORY = $A744

GETBLK_DONE = $A746

;; Reads a byte from the cassette, low bit first.
;;
;; Out:  A = the byte
RDBYTE = $A749

RDBYTE_BIT = $A74D

;; Reads a bit from the cassette: a cycle shorter than <CMPMID> is a 1 (2400 Hz), a longer one a 0 (1200 Hz).
;;
;; Out:  carry = the bit
RDBIT = $A755

;; Times one cycle of the cassette signal, starting on the transition <CBTPHA> chose when the leader was found.
;;
;; Out:  CPERTM = the cycle's length
RDCYC = $A75D

;; Waits for the cassette input to go low, then high, counting in <CPERTM>.
WAITLO = $A763

;; Waits for the cassette input to go high, counting in <CPERTM>.
WAITHI = $A767

;; Samples the cassette input, counting the sample in <CPERTM>.
;;
;; Out:  carry = the input
CASIN = $A76C

;; Waits for the cassette input to go high, then low, counting in <CPERTM>.
WAITHI2 = $A773

;; Waits for the cassette input to go low, counting in <CPERTM>.
WAITLO2 = $A777

;; Starts the cassette motor and finds a leader: 96 pairs of cycles in a row, one of 1200 Hz and one of 2400, as a
;; leader's $55 bytes make. The transition they were timed from, high to low or low to high, goes in <CBTPHA>
;; for <RDCYC>.
CASON = $A77C

CASON_RISE = $A782

CASON_FALL = $A784

CASON_RISE_SHORT = $A788

CASON_COUNT = $A792

CASON_FALL_LONG = $A797

CASON_FALL_SHORT = $A79B

;; Times the cassette input until it goes high, then compares the time with the 1200 and 2400 Hz limits.
;;
;; The flags are left from comparing the time with <CMP1>: a branch on higher finds a time too long for 2400 Hz,
;; and one on lower a time short enough for it. A time too long even for 1200 Hz clears <CPULWD>,
;; which leaves the flags for neither.
;;
;; Out:  B = the time, carry = set when short enough for 2400 Hz
PERHI = $A7A7

;; Times the cassette input until it goes low, as <PERHI> does.
PERLO = $A7AD

PERCMP = $A7B1

PERCMP_DROPOUT = $A7BA

;; Runs MOTOR ON and MOTOR OFF.
MOTOR = $A7BD

;; Starts the cassette motor and waits for it to come up to speed.
MOTORON = $A7CA

;; Waits about half a second.
DELAY = $A7D1

;; Waits while X counts down to zero.
;;
;; In:   X = the count
WAITX = $A7D3

;; Starts the cassette motor and writes a leader of <SYNCLN> $55 bytes.
WRLDR = $A7D8

WRLDR_BYTE = $A7DE

;; Writes a leader and then a block, then stops the motor.
WRLDBK = $A7E5

;; Writes a block, then stops the motor.
WRBLKE = $A7E7

;; Stops the cassette motor and lets interrupts in again.
MOTOROFF = $A7E9

SETMOT = $A7F0

;; Writes a cassette block from the buffer at <CBUFAD>: $55, the $3C sync byte, the block's type and length, its
;; data, its checksum and $55 again.
;;
;; In:   BLKTYP, BLKLEN = the block's type and length
SNDBLK = $A7F4

SNDBLK_SUM = $A800

SNDBLK_HEADER = $A805

SNDBLK_DATA = $A81C

SNDBLK_END = $A824

;; Writes a $55 byte to the cassette.
SND55 = $A828

;; Writes a byte to the cassette, low bit first: a 0 as one cycle of 1200 Hz, a 1 as one of 2400 Hz, each cycle
;; played through the DAC from <SINTAB>.
;;
;; In:   A = the byte
SNDBYT = $A82A

SNDBYT_BIT = $A82E

SNDBYT_LOW = $A83B

SNDBYT_HIGH = $A848

SNDBYT_NEXT = $A855

;; One cycle of a sine wave in 36 steps, as PIA 1's port A writes it: the DAC's value in bits 2-7, and serial
;; output marking in bit 1.
SINTAB = $A85C

;; Runs SET(x,y,c): lights a graphics block on the text screen, in color c (1-8), or with c = 0 in the color the
;; character cell already has.
;;
;; Errors: ?FC ERROR for a color past 8
SET = $A880

SET_KEEP = $A895

SET_GREEN = $A89C

SET_COLOR = $A89D

SET_PIXELS = $A8A6

;; Stores a graphics character, with bit 7 set, in its screen cell.
;;
;; In:   A = the character, X = the cell
SETGR = $A8AC

;; Runs RESET(x,y): turns off a graphics block on the text screen, making the cell an empty graphics character
;; if it held text.
RESET = $A8B1

;; Reads (x,y, as SET, RESET and POINT start, and finds the graphics block, as <GRCELL> does.
GRPAREN = $A8C1

;; Reads x,y and finds the graphics block on the text screen: 64 by 32 blocks, four to a character cell.
;;
;; Out:  X = the cell, GRBLOK = the block's bit in it: 8 top left, 4 top right, 2 bottom left, 1 bottom right
;; Errors: ?FC ERROR for x past 63 or y past 31
;; Calls: RVEC21
GRCELL = $A8C4

GRCELL_RANGE = $A8D5

GRCELL_BIT = $A8EE

;; Runs the POINT(x,y) function: -1 when the cell holds text, 0 when the block is off, and its color (1-8) when on.
POINT = $A8F5

POINT_LIT = $A909

POINT_RESULT = $A90A

;; Checks for ), as <SYNRPR> does.
CKRPAR = $A90D

;; Runs CLS: clears the screen to spaces, or to graphics blocks of color 0-8. A color past 8 shows a message.
;;
;; Calls: RVEC22
CLS = $A910

CLS_HOOKED = $A913

CLS_FILL = $A925

;; Clears the screen to spaces and puts the cursor at the top left.
;;
;; Out:  X = the end of the screen plus one
CLRSCN = $A928

;; Fills the screen from X to its end, and puts the cursor at X.
;;
;; In:   B = the character, X = where to start
SCRFIL = $A92D

SCRFIL_LOOP = $A92F

CLS_MSFT = $A937

;; Reads a comma, then a byte from 1 to 255, as <GETB1> does.
COMB1 = $A93F

;; Reads a byte from 1 to 255.
;;
;; Out:  B = the byte
;; Errors: ?FC ERROR for 0
GETB1 = $A942

;; Raises ?FC ERROR.
FCERR1 = $A948

;; Runs SOUND tone,duration: plays a stepped wave through the DAC, its pitch rising with the tone (1-255), for
;; the duration in fifteenths of a second, which the 60 Hz interrupt counts down.
SOUND = $A94B

SOUND_DURATION = $A951

SOUND_CYCLE = $A964

;; Turns the sound output off.
SNDOFF = $A974

;; Turns the sound output on: PIA 1's CB2 high.
SNDON = $A976

SNDON_DONE = $A984

;; Sends the DAC's middle value, then waits, as <SNDOUT> does.
SNDHI = $A985

;; Sends a value to the DAC, then waits a quarter of the tone's cycle.
;;
;; In:   A = the value
SNDOUT = $A987

SNDOUT_WAIT = $A98C

;; Runs AUDIO ON and AUDIO OFF: plays the cassette's input through the sound output, or stops it.
AUDIO = $A990

;; Selects the analog multiplexer's input, which the joystick comparator and the sound output take: 0 the DAC,
;; 1 the cassette, 2 the cartridge, 3 none, or the joystick axis to read.
;;
;; In:   B = the input: bit 0 goes to PIA 0's CA2, bit 1 to its CB2
;; Uses: A, B, U
SELMUX = $A9A2

SELMUX_BIT = $A9A7

SELMUX_STORE = $A9B0

;; The IRQ handler: on the 60 Hz field sync interrupt counts <SNDDUR> down.
BIRQSV = $A9B3

BIRQSV_SOUND = $A9BB

BIRQSV_DONE = $A9C5

;; Runs the JOYSTK(n) function: a joystick axis, 0-63. JOYSTK(0) reads all four; the others give what that read
;; found: 0 and 1 the right joystick's horizontal and vertical, 2 and 3 the left's.
;;
;; Errors: ?FC ERROR past 3
JOYSTK = $A9C6

JOYSTK_READ = $A9D4

;; Reads the four joystick axes into <POTVAL>: for each, a six-bit search with the DAC against the
;; comparator, repeated up to ten times until it gives what the last call did.
GETJOY = $A9DE

GETJOY_STICK = $A9E5

GETJOY_TRY = $A9EB

GETJOY_BIT = $A9EE

GETJOY_HIGH = $A9FF

GETJOY_SAVE = $AA12

;; The end of <GETNCH> and <GETCCH>: sets the flags for the character, skipping spaces.
;;
;; In:   A = the character
;; Out:  carry = set for a digit, zero = set at the end of a statement: a zero or a colon
BROMHK = $AA1A

BROMHK_DIGIT = $AA24

BROMHK_DONE = $AA28

;; The functions' routines, in token order from $FF $80.
FUNDSP = $AA29

;; The operators: each one's precedence, then its routine, in token order from <TK_PLUS>.
OPTAB = $AA51

;; The commands' and operators' reserved words, in token order from $80.
COMWRD = $AA66

;; The functions' reserved words, in token order from $FF $80.
FUNWRD = $AB1A

;; The commands' routines, in token order from $80 to <TK_SKIPF>.
COMDSP = $AB67

;; The errors' two-letter names, in code order.
ERRTAB = $ABAF

;; " ERROR", after an error's name, or the CP 400's " ERRO ".
MSGERR = $ABE1

;; " IN ", before the line an error happened in, or a clone's " NA " or " EN ".
MSGIN = $ABE8

;; The prompt on a line of its own: OK, or the Micro-SEPs' >>.
MSGOK = $ABED

;; BREAK, on a line of its own, or a clone's name for the key.
MSGBRK = $ABF2

;; Searches the stack for the FOR of a loop: the one whose variable is in <VARDES>, or with <VARDES> zero the
;; innermost, whose variable it then sets.
;;
;; Out:  X = the FOR's entry, zero = set when found
FNDFOR = $ABF9

FNDFOR_NEXT = $ABFB

FNDFOR_FIRST = $AC16

FNDFOR_DONE = $AC1A

;; Checks for room, then moves a block of memory up, as <MOVEUP_UNCHECKED> does.
;;
;; In:   D = the block's new end
MOVEUP = $AC1E

;; Moves the bytes from <V47> up to <V43> so that they end at <V41>, starting from the top.
;;
;; Out:  V45 = the block's new start
MOVEUP_UNCHECKED = $AC20

MOVEUP_LOOP = $AC28

CHKMEM_DONE = $AC32

;; Checks that B more words fit on the stack.
;;
;; In:   B = the words
;; Errors: ?OM ERROR when they don't
GETSTK = $AC33

;; Checks that memory up to D, and 58 bytes more, stays below the stack.
;;
;; In:   D = the address
;; Errors: ?OM ERROR when it doesn't
CHKMEM = $AC37

;; Raises ?OM ERROR: out of memory.
OMERR = $AC44

;; The error handler: stops the cassette and the sound, resets the stack, shows ?, the error's name and ERROR,
;; and the line when a program was running, then prompts.
;;
;; In:   B = the error's code
;; Calls: RVEC16, RVEC17
ERROR = $AC46

ERROR_SHOW = $AC60

;; Shows a message, then the line number when a program was running, then prompts.
;;
;; In:   X = the message, less one
REPORT = $AC68

;; Prompts with <MSGOK>, then runs the direct-mode loop, <MAINLP>.
OKPRMT = $AC73

;; The direct-mode loop: reads a line, then adds it to the program when it starts with a line number, and runs it
;; otherwise. A line read from a cassette file must be numbered.
;;
;; Errors: ?DS ERROR for an unnumbered line in a file
MAINLP = $AC7C

MAINLP_RUN = $AC9D

;; Shows one character of an error's name.
;;
;; In:   X = the character
ERRCHR = $ACA0

;; Adds a numbered line to the program, replacing the line with its number, or deletes that line when nothing
;; follows the number. Variables are cleared and the lines relinked.
EDITLN = $ACA5

EDITLN_NUMBER = $ACA8

EDITLN_CLOSE = $ACC0

EDITLN_INSERT = $ACC8

EDITLN_COPY = $ACDD

EDITLN_DONE = $ACE9

;; Relinks the program: sets each line's link to the line after it.
LINKLN = $ACEF

LINKLN_LINE = $ACF1

LINKLN_END = $ACF7

;; Finds the program line numbered <BINVAL>, or the first line after it.
;;
;; Out:  X, V47 = the line, or the one after it, carry = set when no line has the number
FINDLN = $AD01

FINDLN_NEXT = $AD05

FINDLN_PAST = $AD12

FINDLN_DONE = $AD14

LINKLN_DONE = $AD16

;; Runs NEW: erases the program and the variables.
NEW = $AD17

;; Erases the program, then clears the variables as <CLRVAR> does.
ERASEP = $AD19

;; Clears the variables, strings and arrays, restores DATA, points the program at its start and resets the
;; stack, as RUN does.
CLRVAR = $AD21

;; Clears the strings, variables and arrays, restores DATA and resets the stack.
CLRSTR = $AD26

;; Resets the stack below the strings, empties the string descriptor stack, and forgets where a program stopped,
;; so CONT cannot continue it.
RSTSTK = $AD33

;; Runs FOR v=start TO end STEP s: sets the variable, then puts on the stack an 18-byte entry: the FOR token, the
;; variable's address, the step and its sign, the end, the line number and where the loop's body starts. An
;; entry already there for the variable is replaced.
FOR = $AD47

FOR_NEW = $AD59

;; Finishes FOR: pushes the step, 1 unless STEP gives one, its sign, the variable's address and the FOR token.
FORSTP = $AD7F

FORSTP_PUSH = $AD90

;; The interpreter's loop: checks for BREAK, then runs the next statement, moving to the next line at a line's
;; end, and ends the program after its last line.
;;
;; Errors: ?SN ERROR when a statement is followed by anything but a colon or the line's end
;; Calls: RVEC20
NEWSTT = $AD9E

SNERR1 = $ADB1

NEWSTT_LINE = $ADB4

;; Runs the statement at the next character, then goes back to <NEWSTT>.
GONE = $ADC0

;; Runs the statement that starts with the character in A: a command's token through <COMDSP>, a later ROM's
;; through its table in <COMVEC>, and anything else as an assignment, as LET would.
;;
;; In:   A = the statement's first character, zero = set at the statement's end
GONE2 = $ADC6

GONE_DISPATCH = $ADD4

GONE_EXT = $ADDC

;; Runs RESTORE: READ starts again at the program's first DATA.
RESTORE = $ADE4

RESTORE_SET = $ADE8

;; Checks the keyboard while a program runs: BREAK stops it, SHIFT-@ pauses it until another key is pressed, and
;; any other key is kept for INKEY$.
ISCNTC = $ADEB

ISCNTC_KEY = $ADF0

ISCNTC_DONE = $ADFA

ISCNTC_PAUSE = $ADFB

;; Runs END: closes the files and ends the program with <MSGOK>.
END = $AE02

;; Runs STOP, as BREAK does: stops the program with <MSGBRK> and the line, where CONT can continue it.
STOP = $AE09

STOP_CHECK = $AE0B

;; Stops the program, as END when the carry is clear and as STOP when it is set.
;;
;; In:   carry = set for STOP
STOPIT = $AE11

;; Ends the program: keeps where it stopped, for CONT, then prompts with <MSGOK> after END or shows <MSGBRK> after
;; STOP.
ENDPRG = $AE15

ENDPRG_MSG = $AE22

;; Runs CONT: continues the program where STOP or BREAK stopped it.
;;
;; Errors: ?CN ERROR when it cannot be continued
CONT = $AE30

CONT_DONE = $AE40

;; Runs CLEAR size,top: sets aside size bytes of string space just below top, the first address BASIC then leaves
;; alone, and clears the variables.
;;
;; Errors: ?OM ERROR when there is not room
CLEAR = $AE41

CLEAR_SIZE = $AE5A

CLEAR_DONE = $AE6F

CLEAR_OM = $AE72

;; Runs RUN: closes the files, clears the variables and runs the program from its start, or from the line given.
;;
;; Calls: RVEC18
RUN = $AE75

;; Runs GOTO and GOSUB, which start with the token GO: GOSUB pushes the line and the place after it, then both go
;; to the line.
;;
;; Errors: ?SN ERROR when TO or SUB does not follow
GO = $AE86

GO_NEXT = $AE88

RUN_LINE = $AE9F

;; Goes to the line whose number follows, searching from the next line when the number is higher.
;;
;; Errors: ?UL ERROR when there is no such line
GOTO = $AEA4

GOTO_FIND = $AEB6

;; Points <CHARAD> just before X, where <GETNCH> reads next.
;;
;; In:   X = the next character
SETPTR = $AEBB

SETPTR_DONE = $AEBF

;; Runs RETURN: drops the loops inside the subroutine, then continues after its GOSUB.
;;
;; Errors: ?RG ERROR without a GOSUB
RETURN = $AEC0

;; Raises ?UL ERROR: an undefined line.
ULERR = $AED2

SNERR2 = $AED7

RETURN_POP = $AEDA

;; Runs DATA, which READ reads and running skips: goes to the statement's end.
DATA = $AEE0

;; Runs REM and ': goes to the line's end.
REM = $AEE3

SKIP_DONE = $AEE7

;; Finds the end of the statement: a colon or the line's end, outside quotes.
;;
;; Out:  X = the end
SKPSTM = $AEE8

;; Finds the end of the line, counting the IFs on the way in <IFCTR>.
;;
;; Out:  X = the end
SKPLIN = $AEEB

SKIP_QUOTE = $AEF1

SKIP_CHAR = $AEF7

SKIP_IF = $AF0C

;; Runs IF condition THEN statements ELSE statements: a false condition skips to the ELSE that matches this IF,
;; or to the line's end. THEN or ELSE followed by a line number goes to that line; GOTO may take THEN's place.
;;
;; Errors: ?SN ERROR when THEN or GOTO does not follow the condition
IF = $AF14

IF_TEST = $AF22

IF_SKIP = $AF28

IF_THEN = $AF39

;; Runs ON n GOTO and ON n GOSUB: goes to the nth line number in the list, or on to the next statement when n is
;; 0 or past the list's end.
;;
;; Errors: ?SN ERROR when GOTO or GOSUB does not follow
ON = $AF42

ON_CHECK = $AF52

ON_COUNT = $AF54

ON_SKIP = $AF5D

;; Reads a line number, 0-63999.
;;
;; In:   A = the first character, carry = set when it is a digit
;; Out:  BINVAL = the number, A = the character after it
;; Errors: ?SN ERROR past 63999
LINGET = $AF67

LINGET_DIGIT = $AF6B

;; Runs LET, the assignment v=expression, which needs no LET.
;;
;; Errors: ?SN ERROR without =, ?TM ERROR when the types differ
LET = $AF89

LET_VALUE = $AF9A

;; Assigns the string in FPA0 to the string variable at <VARDES>, first copying it into string space unless it
;; is a literal in the program or a string just made there.
LETSTR = $AFA4

LETSTR_COPY = $AFB1

LETSTR_STORE = $AFBE

LINGET_DONE = $AFCE

;; ?REDO, asking for INPUT's line again, or the CP 400's ?ERRO.
MSGRDO = $AFCF

;; Handles an item INPUT or READ could not use: ?FD ERROR from a file, ?SN ERROR in the DATA's line for READ,
;; and for INPUT <MSGRDO> and the INPUT statement again.
BADINP = $AFD6

BADINP_ERROR = $AFDC

BADINP_READ = $AFDF

BADINP_REDO = $AFEA

;; Runs INPUT: reads values for the variables listed from the keyboard, after an optional prompt in quotes, or
;; with # from a file.
;;
;; Errors: ?ID ERROR in direct mode
INPUT = $AFF5

INPDEV = $B002

INPDEV_FILE = $B00C

INPDEV_PROMPT = $B00F

INPDEV_LINE = $B01E

;; Shows ? and a space, then reads a line of input. BREAK stops the program.
;;
;; Errors: ?IE ERROR at a file's end
INPLIN = $B02F

INPLIN_READ = $B035

INPLIN_END = $B03F

;; Runs READ: takes values for the variables listed from the DATA statements, in order.
;;
;; Errors: ?OD ERROR past the last DATA
READ = $B046

;; Reads values for INPUT, from X, or for READ, into each variable listed. INPUT comes here, and READ past the CLRA,
;; with A not zero.
;;
;; In:   X = where the values start
INPRD = $B049

INPRD_VAR = $B04E

INPRD_ITEM = $B069

INPRD_STRING = $B08B

INPRD_NUMBER = $B098

INPRD_NEXT = $B09E

INPRD_STEP = $B0A8

READ_DATA = $B0B9

READ_FIND = $B0CD

INPRD_END = $B0D5

INPRD_EXIT = $B0E7

;; ?EXTRA IGNORED, after an INPUT line with values left over, or the CP 400's EXTRA IGNORADO.
MSGXTR = $B0E8

;; Runs NEXT, or NEXT v1,v2: steps the loop's variable and goes back to the loop's body, or ends the loop when the
;; variable has passed the end.
;;
;; Errors: ?NF ERROR without a matching FOR
NEXT = $B0F8

NEXT_VAR = $B0FE

NEXT_FIND = $B101

NEXT_ERROR = $B10A

NEXT_STEP = $B10C

NEXT_LOOP = $B131

NEXT_DONE = $B134

;; Evaluates an expression, which must be numeric.
;;
;; Out:  FPA0 = its value
;; Errors: ?TM ERROR for a string
FRMNUM = $B141

;; Checks that the value just evaluated is numeric.
;;
;; Errors: ?TM ERROR for a string
CKNUM = $B143

;; Checks that the value just evaluated is a string.
;;
;; Errors: ?TM ERROR for a number
CKSTR = $B146

;; Checks the value's type: a string when the carry is set, a number when it is clear.
;;
;; In:   carry = set for a string
;; Errors: ?TM ERROR when the type differs
CKTYPE = $B148

CKTYPE_STRING = $B14F

;; Jumps to the error handler.
;;
;; In:   B = the error's code
ERRJMP = $B153

;; Evaluates an expression, numeric or string.
;;
;; Out:  FPA0 = a number's value, or its +2,+3 a string's descriptor; VALTYP = its type
FRMEVL = $B156

FRMEVL_START = $B158

;; Evaluates an expression as far as operators of higher precedence than A go, comparing first when B holds the
;; relational operators seen.
;;
;; Operators wait on the stack with their precedence, their routine and the value on their left, and are applied
;; when an operator of no higher precedence follows: $46 OR, $50 AND, $5A NOT, $64 the comparisons, $79 + and -,
;; $7B * and /, $7D unary minus and $7F ^.
;;
;; In:   A = the precedence, B = the relational operators
EVLPRC = $B15A

FRMEVL_TERM = $B166

EVLPRC_OPERATOR = $B168

EVLPRC_RELATION = $B16A

EVLPRC_ARITH = $B181

EVLPRC_TABLE = $B19F

EVLPRC_PUSH = $B1A7

EVLPRC_COMPARE = $B1B8

;; Moves <CHARAD> back one character.
BACKUP = $B1C6

;; The comparisons' entry, as in <OPTAB>: their precedence and their routine.
RELENT = $B1CB

EVLPRC_PREVIOUS = $B1CE

;; Pushes an operator's routine and the value on its left, then evaluates its right side as far as its
;; precedence goes.
;;
;; In:   X = the operator's entry
PUSHOP = $B1D4

SNERR3 = $B1DF

;; Pushes FPA0 with its sign under the return address, and loads the operator's precedence.
;;
;; In:   X = the operator's entry
;; Out:  A = its precedence
PUSHPR = $B1E2

;; Pushes FPA0, with the sign in B, under the return address.
;;
;; In:   B = the sign
PUSHFP = $B1E6

;; Pushes FPA0, unpacked: its exponent, then its mantissa; the return address comes from Y.
;;
;; In:   Y = where to return
PUSHF0 = $B1EA

EVLPRC_END = $B1F4

EVLPRC_CHECK = $B1FA

EVLPRC_SAVE = $B201

EVLPRC_APPLY = $B203

EVLPRC_EXP = $B220

EVLPRC_DONE = $B222

;; Evaluates a term: a number, a string in quotes, a variable, a function, an expression in parentheses, or one
;; after NOT, + or -.
;;
;; Out:  FPA0 = its value, VALTYP = its type
;; Calls: RVEC15
EVAL = $B223

EVAL_NEXT = $B228

EVAL_NUMBER = $B22C

EVAL_OTHER = $B22F

;; Evaluates the string in quotes at <CHARAD>, making a temporary descriptor for it.
STRLIT = $B244

;; Moves <CHARAD> to the end of the string just scanned, kept in <COEFPT>.
STRLIT_END = $B249

EVAL_NOT = $B24E

EVAL_FUNCTION = $B25F

;; Evaluates an expression in parentheses.
;;
;; Errors: ?SN ERROR without the parentheses
PARENS = $B262

;; Checks that ) comes next and moves past it.
SYNRPR = $B267

;; Checks that ( comes next and moves past it.
SYNLPR = $B26A

;; Checks that a comma comes next and moves past it.
SYNCOM = $B26D

;; Checks that the character in B comes next and moves past it.
;;
;; In:   B = the character
;; Out:  A = the character after it, as <GETNCH> leaves it
;; Errors: ?SN ERROR when another character comes
SYNCHR = $B26F

;; Raises ?SN ERROR: a syntax error.
SNERR = $B277

EVAL_MINUS = $B27C

EVAL_VAR = $B284

EVAL_FN = $B290

EVAL_FN_COLOR = $B29F

EVAL_FN_PARENS = $B2C7

EVAL_FN_CALL = $B2C9

EVAL_FN_DISPATCH = $B2CE

;; The OR operator: the bitwise OR of two integers, -32768 to 32767.
OROP = $B2D4

;; The AND operator: the bitwise AND of two integers, -32768 to 32767.
ANDOP = $B2D5

ANDOP_OR = $B2ED

ANDOP_GIVE = $B2F1

;; The comparisons: compares the two numbers or strings, then gives -1 when the relation <RELFLG> asks for holds
;; and 0 when it doesn't. Strings compare by their characters, then their lengths.
RELOP = $B2F4

RELOP_STRING = $B309

RELOP_LENGTH = $B328

RELOP_NEXT = $B32D

RELOP_COMPARE = $B334

RELOP_RESULT = $B33F

RELOP_GIVE = $B348

DIM_NEXT = $B34B

;; Runs DIM: makes each array listed, with the sizes given.
;;
;; Errors: ?DD ERROR for an array that already exists
DIM = $B34E

;; Finds the variable whose name is next, making it when it does not exist: a simple variable, or with ( an array
;; element. A variable read before it is set is not made: its value is <ZERO>.
;;
;; Only the first two characters of a name count; $ makes it a string, and its second character then has bit 7
;; set. A simple variable takes seven bytes after the program: its name, then a number or a string's descriptor.
;;
;; Out:  X, VARPTR = the variable's value, VALTYP = its type; for one read before it is set, X = <ZERO> and VARPTR stays
;; Errors: ?SN ERROR when no letter starts the name
PTRGET = $B357

;; Finds or makes a variable, as <PTRGET> does, or with B nonzero makes an array, as DIM does.
;;
;; In:   A = the name's first character, B = <DIMFLG>
PTRGT2 = $B35A

PTRGT2_NAME = $B35C

PTRGET_SECOND = $B371

PTRGET_SKIP = $B373

PTRGET_TYPE = $B37B

PTRGET_NAME = $B385

PTRGET_SEARCH = $B395

;; Tests for a letter.
;;
;; In:   A = the character
;; Out:  carry = clear for 'A'-'Z'
ISLETC = $B3A2

ISLETC_DONE = $B3AA

PTRGET_NEW = $B3AB

PTRGET_FOUND = $B3DC

PTRGET_DONE = $B3DE

;; -32768 in packed floating point.
M32768 = $B3DF

;; Moves past the current character, then evaluates an integer from 0 to 32767, as <POSINT> does.
NXTINT = $B3E4

;; Evaluates an integer from 0 to 32767.
;;
;; Out:  D = the integer
;; Errors: ?FC ERROR when negative or too big
POSINT = $B3E6

;; Converts FPA0, which must not be negative, to an integer, as <INTCNV> does.
POSCHK = $B3E9

;; Converts FPA0 to an integer from -32768 to 32767.
;;
;; Out:  D = the integer
;; Errors: ?TM ERROR for a string, from 1.2 on, ?FC ERROR out of range
INTCNV = $B3ED

INTCNV_OK = $B3FE

;; Finds an array element, or with <DIMFLG> set makes the array: each subscript is evaluated and pushed, then
;; the arrays after the variables are searched. An array used before DIM is made with 11 elements to a
;; dimension.
;;
;; An array is its name, its size, the number of dimensions, each dimension's size, then five bytes an element.
;;
;; Out:  X, VARPTR = the element
;; Errors: ?BS ERROR for a subscript out of range or a different number of them, ?DD ERROR when DIM finds the
;;         array made
ARRAY = $B404

ARRAY_SUBSCRIPT = $B40A

ARRAY_SEARCH = $B42A

ARRAY_FOUND = $B43B

;; Raises ?BS ERROR: a subscript out of range.
BSERR = $B447

;; Raises ?FC ERROR: an illegal function call, such as an argument out of range.
FCERR = $B44A

ARRAY_ERROR = $B44C

ARRAY_NEW = $B44F

ARRAY_DIM = $B461

ARRAY_SIZE = $B46D

ARRAY_CLEAR = $B48C

ARRAY_ELEMENT = $B4A0

ARRAY_INDEX = $B4A6

ARRAY_STEP = $B4B9

ARRAY_DONE = $B4CD

;; Multiplies <COEFPT> by a dimension's size, for an array's size or an element's place.
;;
;; In:   X = the array's dimension, less 5
;; Out:  D = the product
;; Errors: ?BS ERROR past 65535
ARYMUL = $B4CE

ARYMUL_BIT = $B4D8

ARYMUL_NEXT = $B4E6

ARYMUL_BS = $B4EB

;; Runs the MEM function: the free memory between the arrays and the stack, and on the MX-1600 32512 more.
MEM = $B4EE

;; Returns B, 0-255, as a function's result.
;;
;; In:   B = the result
GIVB = $B4F3

;; Returns D, -32768 to 32767, as a function's result.
;;
;; In:   D = the result
GIVABF = $B4F4

;; Runs the STR$ function: a number as the text PRINT shows.
STR = $B4FD

;; Reserves room in string space for a string, keeping X in <V4D>, as <STRSPA> does.
;;
;; In:   B = the length, X = kept
STRINI = $B50D

;; Reserves room in string space for a string and puts it in the temporary descriptor <STRDES>.
;;
;; In:   B = the length
;; Out:  X = the room
STRSPA = $B50F

;; Sets the temporary descriptor <STRDES>.
;;
;; In:   B = the length, X = the text
STRSET = $B511

;; Scans the string that starts at X, as <STRLT2> does.
STRLX = $B516

;; Scans a string in quotes, its quote at X, and pushes its descriptor.
;;
;; In:   X = the opening quote
STRLT2 = $B518

STRLT2_ENDS = $B51A

;; Scans a string from X+1 to a zero or either terminator, then pushes its descriptor, copying it into string space
;; first when it is in a buffer. A closing quote is skipped.
;;
;; In:   X = the character before it, CHARAC and ENDCHR = the terminators
;; Out:  COEFPT = where the scan stopped
STRLT3 = $B51E

STRLT3_CHAR = $B526

STRLT3_END = $B533

STRLT3_BACK = $B537

STRLT3_DONE = $B539

;; Pushes the temporary descriptor <STRDES> onto the string descriptor stack, making it the value in FPA0.
;;
;; Errors: ?ST ERROR when the stack is full
PUTNEW = $B54C

PUTNEW_ERROR = $B555

PUTNEW_STORE = $B558

;; Reserves room for a string at the bottom of the strings in use, collecting garbage once when there is not
;; enough.
;;
;; In:   B = the length
;; Out:  X, FRESPC = the room
;; Errors: ?OS ERROR when there is not enough even then
GETSPA = $B56D

GETSPA_TRY = $B56F

GETSPA_FULL = $B585

;; Collects garbage: moves the strings still in use to the top of string space, leaving the room the others took
;; free. Each pass finds the highest string not yet moved, among the temporary descriptors, the variables and the
;; arrays, and moves it up.
GARBAG = $B591

GARBAG_PASS = $B593

GARBAG_TEMPS = $B5A0

GARBAG_VARS = $B5A8

GARBAG_VAR = $B5AA

GARBAG_ARRAYS = $B5B2

GARBAG_ARRAY = $B5B4

GARBAG_NEXT = $B5B6

GARBAG_ELEMENT = $B5CA

GARBAG_SIMPLE = $B5D2

GARBAG_CHECK = $B5D8

GARBAG_SKIP = $B5EC

GARBAG_DONE = $B5EE

GARBAG_MOVE = $B5EF

;; Joins two strings for +.
;;
;; Errors: ?LS ERROR when the result is longer than 255
CAT = $B60F

CAT_ROOM = $B62A

;; Copies a string into the room at <FRESPC>.
;;
;; In:   B = its length, X = its descriptor
MOVSTR = $B643

;; Copies B bytes from X into the room at <FRESPC>, and moves <FRESPC> past them.
;;
;; In:   B = the count, X = the bytes
MOVINS = $B645

MOVINS_LOOP = $B64A

MOVINS_COUNT = $B64E

;; Checks that the value is a string, then frees it, as <FREFAC> does.
FRESTR = $B654

;; Frees the string in FPA0, as <FRETMP> does.
FREFAC = $B657

;; Frees a string: drops its descriptor from the stack when it was the last pushed, and gives back its room when
;; it was the last made.
;;
;; In:   X = its descriptor
;; Out:  B = its length, X = its text
FRETMP = $B659

FRETMP_DONE = $B66F

FRETMP_KEEP = $B672

;; Drops a descriptor from the string descriptor stack when it is the last pushed.
;;
;; In:   X = the descriptor
;; Out:  zero = set when dropped
FRETMS = $B675

FRETMS_DONE = $B680

;; Runs the LEN function: a string's length.
LEN = $B681

LEN_GIVE = $B683

;; Frees the string in FPA0 and gives its length.
;;
;; Out:  B = the length, X = the text, zero = set when empty
LENSTR = $B686

;; Runs the CHR$ function: a one-character string.
CHR = $B68C

;; Makes a one-character string of the character in <FPA0>+3, as the function's result.
CHRSTR = $B68F

CHRSTR_DONE = $B69B

;; Pushes the temporary descriptor, as a function's string result.
STRDONE = $B69D

;; Runs the ASC function: a string's first character code.
ASC = $B6A0

;; Gives the first character of the string in FPA0.
;;
;; Out:  B = the character
;; Errors: ?FC ERROR for an empty string
FIRSTC = $B6A4

;; Runs the LEFT$(s,n) function: the string's first n characters.
LEFT = $B6AB

LEFT_START = $B6AD

LEFT_LIMIT = $B6AE

;; Makes a string of part of another as a function's result.
;;
;; In:   A = where the part starts, B = its length, V4D = the string's descriptor
SUBSTR = $B6B5

;; Runs the RIGHT$(s,n) function: the string's last n characters.
RIGHT = $B6C8

;; Runs the MID$(s,start,n) function: n characters from the start'th, or to the end without n.
;;
;; Errors: ?FC ERROR for a start of 0
MID = $B6CF

MID_START = $B6DE

;; Takes the arguments the function call left on the stack for LEFT$, RIGHT$ and MID$, after checking for ).
;;
;; Out:  A, B = the number, V4D, X = the string's descriptor, zero = set when the number is 0
STRARG = $B6F5

FCERR2 = $B706

;; Moves past the current character, then evaluates a number from 0 to 255, as <GETBYT> does.
NXTBYT = $B709

;; Evaluates a number from 0 to 255.
;;
;; Out:  B, FPA0+3 = the number, A = the current character, as <GETCCH> leaves it
;; Errors: ?FC ERROR out of range
GETBYT = $B70B

;; Converts FPA0 to a number from 0 to 255, as <GETBYT> does.
BYTCHK = $B70E

;; Runs the VAL function: the number a string starts with, or 0.
VAL = $B716

;; Evaluates an address, then a comma and a number from 0 to 255, as POKE takes.
;;
;; Out:  BINVAL = the address, B = the number
ADRBYT = $B734

;; Checks for a comma, then evaluates a number from 0 to 255.
;;
;; Out:  B = the number
COMBYT = $B738

;; Evaluates an address, 0-65535.
;;
;; Out:  X = the address
;; Errors: ?FC ERROR out of range
GETADR = $B73D

;; Converts FPA0 to an address, as <GETADR> does.
ADRCHK = $B740

;; Runs the PEEK function: the byte at an address.
PEEK = $B750

;; Runs POKE address,value: stores a byte.
POKE = $B757

;; Runs LLIST: lists the program on the printer, as LIST does.
LLIST = $B75E

;; Runs LIST, LIST n, LIST n-, LIST -m or LIST n-m: shows the program's lines in that range, then prompts.
LIST = $B764

LIST_DONE = $B783

LIST_ALL = $B784

LIST_RANGE = $B789

LIST_LINE = $B78D

LIST_END = $B797

LIST_SHOW = $B79F

LIST_TEXT = $B7B9

;; Expands a program line's tokens back into their words in the line input buffer, from <LINBUF>+1. A colon
;; before ELSE or ', which CRUNCH put there, is left out, and a token no table knows shows as !.
;;
;; In:   X = the line
;; Calls: RVEC24
DETOK = $B7C2

DETOK_CHAR = $B7CB

DETOK_BANG = $B7E0

DETOK_PUT = $B7E2

DETOK_TOKEN = $B7E6

DETOK_FIND = $B7F1

DETOK_TABLE = $B7F3

DETOK_SKIP = $B801

DETOK_WORD = $B804

DETOK_COPY = $B80A

DETOK_STORE = $B814

DETOK_DONE = $B820

;; Crunches the line at <CHARAD> into <LINBUF>: each reserved word, in Color BASIC's table or a later ROM's,
;; becomes its token, or $FF and a token for a function. ? becomes PRINT, and ' and ELSE get a colon before
;; them. A quoted string, a variable's name and what follows REM, ' or DATA stay as they are.
;;
;; Out:  D = the crunched line's length, with the two zeros after it and its line number,
;;       CHARAD = the line, less one
;; Calls: RVEC23
CRUNCH = $B821

CRUNCH_STATEMENT = $B829

CRUNCH_CHAR = $B82D

CRUNCH_NAME_END = $B842

CRUNCH_TEXT = $B844

CRUNCH_STORE = $B852

CRUNCH_NEXT = $B85A

CRUNCH_END = $B85C

CRUNCH_QUESTION = $B86B

CRUNCH_APOSTROPHE = $B873

CRUNCH_REST = $B87C

CRUNCH_RAW = $B87E

CRUNCH_QUOTE = $B886

CRUNCH_DIGIT = $B88A

CRUNCH_WORD = $B892

CRUNCH_PASS = $B89B

CRUNCH_TABLE = $B89D

CRUNCH_TRY = $B8A6

CRUNCH_MATCH = $B8A8

CRUNCH_TWO = $B8C2

CRUNCH_TOKEN = $B8C6

CRUNCH_REM = $B8CE

CRUNCH_LOOP = $B8D2

CRUNCH_FUNCTIONS = $B8D4

CRUNCH_MISS = $B8EA

CRUNCH_SKIP = $B8F1

;; Runs PRINT: shows each item listed, numbers and strings; a comma moves to the next print zone, a semicolon
;; joins items, and TAB( moves to a column. A list that does not end with either ends the line. PRINT @ starts at
;; a screen position, and PRINT # writes to a device.
PRINT = $B8F7

PRINT_AT = $B8FE

PRINT_DEV = $B907

PRINT_COMMA = $B911

;; Prints the list of items that follows.
;;
;; Calls: RVEC9
PRINTL = $B918

PRINTL_END = $B91B

PRINTL_ITEM = $B91D

PRINTL_STRING = $B938

PRINTL_SPACE = $B949

PRINTL_NEXT = $B954

;; Ends the line: prints a carriage return.
PRNTCR = $B958

;; Starts a new line unless the device is at the start of one.
NEWLIN = $B95C

NEWLIN_DONE = $B965

PRINTL_FIELD = $B966

PRINTL_ANY = $B975

PRINTL_ZONE = $B977

PRINTL_TAB = $B97E

PRINTL_PAD = $B98E

PRINTL_SPACES = $B992

PRINTL_SKIP = $B997

;; Prints a message: the text from X+1 to a zero or a quote.
;;
;; In:   X = the text, less one
STROUT1 = $B99C

;; Prints the string in FPA0, freeing it.
STRPRT = $B99F

STRPRT_COUNT = $B9A2

STRPRT_CHAR = $B9A3

;; Prints a space.
OUTSPC = $B9AC

;; Prints a question mark.
OUTQST = $B9AF

;; Prints a character, as <PUTCHR> does.
;;
;; In:   A = the character
OUTCH = $B9B1

;; Adds 0.5 to FPA0, as <FADDX> does.
ADDHLF = $B9B4

;; Subtracts FPA0 from the packed number at X.
;;
;; In:   X = the number
;; Out:  FPA0 = the difference
FSUBX = $B9B9

;; The - operator: subtracts FPA0 from FPA1.
;;
;; Out:  FPA0 = the difference
FPSUB = $B9BC

;; Adds the packed number at X to FPA0.
;;
;; In:   X = the number
;; Out:  FPA0 = the sum
FADDX = $B9C2

;; The + operator: adds FPA1 to FPA0. The smaller is shifted right to line up with the larger, and added in
;; two's complement when their signs differ, and the sum is normalized and rounded.
;;
;; In:   B = FPA0's exponent
;; Out:  FPA0 = the sum
;; Errors: ?OV ERROR when it is too big
FPADD = $B9C5

FPADD_ALIGN = $B9CD

FPADD_SHIFT = $B9E2

FPADD_SUM = $B9EC

FPADD_ADD = $B9FB

FPADD_SIGN = $BA18

;; Normalizes FPA0: shifts its mantissa left until bit 7 is set, taking the shifts from its exponent, then rounds
;; on the fifth byte.
NORMAL = $BA1C

NORMAL_BYTE = $BA1D

;; Sets FPA0 to zero.
ZEROF0 = $BA39

ZEROF0_EXP = $BA3A

FPADD_DONE = $BA3E

FPADD_BYTES = $BA3F

NORMAL_BIT = $BA44

NORMAL_TEST = $BA4F

FPADD_CARRY = $BA5C

ROUND_UP = $BA66

;; Rounds FPA0 up when the carry is set.
ROUND = $BA72

ROUND_DONE = $BA78

;; Negates FPA0: its sign, and its mantissa in two's complement.
NEGFAC = $BA79

;; Complements FPA0's mantissa, then adds one.
COMMAN = $BA7B

;; Adds one to FPA0's mantissa.
;;
;; Out:  zero = set when it overflowed to zero
INCMAN = $BA83

INCMAN_DONE = $BA91

;; Raises ?OV ERROR: a number too big.
OVERR = $BA92

;; Shifts the multiply's product, FPA2, right a whole byte, as <SHIFTR> does.
SHFTF2 = $BA97

SHIFTR_BYTE = $BA9A

;; Shifts the mantissa after X right by -B bits: whole bytes, then bits.
;;
;; In:   B = minus the bits, X = the number's exponent, FPCARY = what fills from the left
;; Out:  A = the bits shifted out
SHIFTR = $BAAE

SHIFTR_BIT = $BAB8

SHIFTR_LOW = $BABA

SHIFTR_DONE = $BAC4

;; 1 in packed floating point.
FPONE = $BAC5

;; Multiplies FPA0 by the packed number at X.
;;
;; In:   X = the number
;; Out:  FPA0 = the product
FMULX = $BACA

;; The * operator: multiplies FPA0 by FPA1, a byte of FPA0 at a time, low byte first, into FPA2. The low bytes of
;; the product are kept in <VAB>-<VAE>, which RND uses.
;;
;; In:   B = FPA0's exponent
;; Out:  FPA0 = the product
;; Errors: ?OV ERROR when it is too big
FPMUL = $BACC

;; Multiplies FPA0's mantissa by FPA1's, then normalizes.
FMULT = $BAD0

;; Adds FPA1 times one byte of FPA0 to FPA2, shifting FPA2 right a bit for each of the byte's bits.
;;
;; In:   B = the byte
MULBYT = $BB00

MULBYT_NONZERO = $BB02

MULBYT_BIT = $BB03

MULBYT_SHIFT = $BB20

MULBYT_DONE = $BB2E

;; Unpacks the number at X into FPA1, and sets the result's sign.
;;
;; In:   X = the packed number
;; Out:  FPA1 = it, RESSGN = the product of the signs, B = FPA0's exponent
CONUPK = $BB2F

;; Works out the exponent of a product or quotient: adds FPA1's exponent to FPA0's and sets the result's sign.
;; A result too small is zero, and the caller's work is skipped.
;;
;; In:   A = FPA1's exponent
;; Errors: ?OV ERROR when too big
MULDIV = $BB48

;; Handles a result out of range: zero when FPA0 is negative, ?OV ERROR when it is positive.
MULDIV_SIGN = $BB5C

MULDIV_ZERO = $BB61

MULDIV_RANGE = $BB63

OVERR2 = $BB67

;; Multiplies FPA0 by 10: times 4, plus itself, times 2.
;;
;; Errors: ?OV ERROR when too big
MUL10 = $BB6A

MUL10_DONE = $BB7C

;; 10 in packed floating point.
FTEN = $BB7D

;; Divides FPA0 by 10.
DIV10 = $BB82

;; Divides FPA1 by the packed number at X, which it unpacks into FPA0, as <FPDIV> does.
;;
;; In:   B = the result's sign, X = the divisor
DIVIDE = $BB89

;; Divides the packed number at X by FPA0.
;;
;; In:   X = the dividend
FDIVX = $BB8F

;; The / operator: divides FPA1 by FPA0, comparing and subtracting a bit at a time into FPA2.
;;
;; In:   B = FPA0's exponent
;; Out:  FPA0 = the quotient
;; Errors: ?/0 ERROR when FPA0 is zero, ?OV ERROR when the quotient is too big
FPDIV = $BB91

FPDIV_COMPARE = $BBA4

FPDIV_BIT = $BBBD

FPDIV_TEST = $BBCC

FPDIV_SHIFT = $BBD0

FPDIV_SUBTRACT = $BBDE

FPDIV_ROUND = $BBF8

FPDIV_DONE = $BBFC

;; Raises ?/0 ERROR: division by zero.
DV0ERR = $BC06

;; Moves FPA2's mantissa into FPA0's.
MOVF2 = $BC0B

;; Unpacks the number at X into FPA0.
;;
;; In:   X = the packed number
;; Keeps: A
MOVFM = $BC14

;; Packs FPA0 into <V45>.
MOVV45 = $BC2A

;; Packs FPA0 into <V40>.
MOVV40 = $BC2F

;; Packs FPA0 into the variable at <VARDES>.
MOVVAR = $BC33

;; Packs FPA0 into five bytes at X: the exponent, then the mantissa with the sign in its top bit.
;;
;; In:   X = where
MOVMF = $BC35

;; Copies FPA1 into FPA0.
;;
;; Out:  A = the sign
MOVFA = $BC4A

MOVFA_SIGN = $BC4C

;; Copies FPA0 into FPA1.
;;
;; Out:  A = the exponent, zero = set when FPA0 is zero
MOVAF = $BC5F

;; Gives FPA0's sign.
;;
;; Out:  B = 0 when zero, 1 when positive, -1 when negative
SIGN = $BC6D

SIGN_FPA0 = $BC71

SIGN_B = $BC73

SIGN_DONE = $BC79

;; Runs the SGN function: -1, 0 or 1 as the number is negative, zero or positive.
SGN = $BC7A

;; Makes B, a signed number, the value in FPA0.
;;
;; In:   B = the number
BTOFP = $BC7C

;; Makes the signed number in <FPA0>, its binary point after B less $80 bits, the value in FPA0.
;;
;; In:   B = the exponent
FLTD = $BC82

FLTD_EXP = $BC86

;; Runs the ABS function: the number without its sign.
ABS = $BC93

;; Compares FPA0 with the packed number at X.
;;
;; In:   X = the number
;; Out:  B = 0 when equal, 1 when FPA0 is larger, -1 when smaller, zero = set when equal
FCOMP = $BC96

FCOMP_SAME = $BCA0

FCOMP_DIFFER = $BCC3

;; Rounds FPA0 down to a 32-bit integer in its mantissa, two's complement when negative.
;;
;; Out:  FPA0..FPA0+3 = the integer
QINT = $BCC8

QINT_SHIFT = $BCD7

QINT_BITS = $BCE4

;; Runs the INT function: the largest whole number not greater than the number.
INT = $BCEE

QINT_ZERO = $BD09

INT_DONE = $BD11

;; Reads a number from the program's text at <CHARAD>: digits with a point and an exponent, E then a sign and
;; digits, signed or not.
;;
;; In:   A = the first character, carry = set when it is a digit
;; Out:  FPA0 = the number
;; Calls: RVEC19
FIN = $BD12

FIN_PLUS = $BD2D

FIN_NEXT = $BD31

FIN_CHAR = $BD35

FIN_EXP_MINUS = $BD53

FIN_EXP_NEXT = $BD55

FIN_EXP_END = $BD59

FIN_POINT = $BD61

FIN_SCALE = $BD65

FIN_DIVIDE = $BD6F

FIN_MULTIPLY = $BD78

FIN_SIGN = $BD7F

FIN_DIGIT = $BD86

;; Adds B, a signed number, to FPA0.
;;
;; In:   B = the number
FADDB = $BD99

FIN_EXP_DIGIT = $BDA5

;; 99999999.9 in packed floating point.
FMAX9 = $BDB6

;; 999999999 in packed floating point.
FMAX10 = $BDBB

;; 1E9 in packed floating point.
FBILN = $BDC0

;; Prints <MSGIN> and the line being run, after an error's or BREAK's message.
INPRT = $BDC5

;; Prints a number from 0 to 65535, such as a line number.
;;
;; In:   D = the number
LINPRT = $BDCC

LINPRT_OUT = $BDD6

;; Turns FPA0 into the text PRINT shows, at <STRBUF>+3, as <FOUTU> does.
FOUT = $BDD9

;; Turns FPA0 into text: a space or a minus sign, then up to nine digits with a point where it falls, or a digit,
;; the point, the rest and an exponent E+nn or E-nn when the number is very large or small. Trailing zeros after
;; the point are left off.
;;
;; In:   U = where the text goes
;; Out:  X = <STRBUF>+3, the text, ended by a zero
FOUTU = $BDDC

FOUT_SIGN = $BDE4

FOUT_SCALE = $BDFF

FOUT_LARGE = $BE01

FOUT_SMALL = $BE09

FOUT_DIVIDE = $BE18

FOUT_DIGITS = $BE1F

FOUT_FORMAT = $BE36

FOUT_TABLE = $BE4B

FOUT_DIGIT = $BE50

FOUT_STORE = $BE72

FOUT_NEXT = $BE84

FOUT_TRIM = $BE8C

FOUT_EXPONENT = $BE98

FOUT_E = $BEA3

FOUT_TENS = $BEAB

FOUT_ZERO = $BEB8

FOUT_END = $BEBA

FOUT_DONE = $BEBC

;; 0.5 in packed floating point.
FHALF = $BEC0

;; The powers of ten FOUT takes the digits out with, as 32-bit integers, their signs alternating: -10^8, 10^7,
;; -10^6, 10^5, -10^4, 10^3, -10^2, 10 and -1.
FPWRTB = $BEC5

;; Negates FPA0, unless it is zero.
NEGATE = $BEE9

NEGATE_DONE = $BEEF

;; Evaluates an odd polynomial at FPA0: x times a polynomial in x squared, with the coefficients at X.
;;
;; In:   X = the coefficients, as <POLY> takes them
ODDPOL = $BEF0

;; Multiplies FPA0 by the packed number at X, as <FMULX> does.
MULX = $BEFC

;; Evaluates a polynomial at FPA0, with the coefficients at X, as <POLY> does.
POLYX = $BEFF

;; Evaluates a polynomial at FPA0 by Horner's rule: the coefficients at <COEFPT> are its degree, then the
;; coefficients from the highest power down, packed.
;;
;; Out:  FPA0 = the value
POLY = $BF01

POLY_TERM = $BF0C

;; Runs the RND function: RND(n) a whole number from 1 to n; RND(0) a fraction from 0 to 1; and RND(-n) a
;; fraction that starts the sequence again from -n.
;;
;; Each number comes from the last: the seed times a constant, plus a constant, its low 32 bits kept.
RND = $BF1F

RND_INT = $BF38

;; Makes the next random fraction, from 0 to 1, from the seed in <RVSEED>.
RND01 = $BF3B

;; Makes a random fraction from the mantissa in FPA0, and keeps it as the seed.
RNDNEW = $BF45

;; The random numbers' multiplier.
RNDMUL = $BF74

;; Runs the SIN function: the sine of an angle in radians. The angle is reduced to a fraction of a turn, folded
;; into a quarter turn, then a series of odd powers gives the sine.
SIN = $BF78

SIN_NEGATE = $BFA6

SIN_QUARTER = $BFA9

SIN_SERIES = $BFB7

;; 2 times pi in packed floating point.
FTWOPI = $BFBD

;; 0.25 in packed floating point.
FQTR = $BFC2

;; The sine's series in turns, for <ODDPOL>: its degree, then six coefficients, highest first.
SINCOF = $BFC7

;; Two numbers nothing uses.
UNUSED = $BFE6

;; The 6809's interrupt vectors: each points to page 1's JMP, which later ROMs can change, except RESET's.
;;
;; On the CoCo 3 they point to the GIME's constant page, <INT_SWI3> to <INT_NMI>, whose jumps start-up copies from
;; `INTIMAGE`, and RESET goes to $8C1B, in the patched Extended BASIC, which maps the whole ROM in and starts the
;; CoCo 3 at <COCO3RESET>.
VECTRS = $BFF0

;; Inherit: <Coco3:COCO3RESET>
COCO3RESET = $C000

;; Where task 1 maps <BLOCK6_4>, the HGET and HPUT buffers.
HRESBUFF = $C000

;; Where a ROM pack in the cartridge port starts.
;;
;; <CARTGO> jumps here when the cartridge's interrupt starts the pack (<FIRQSV>).
;; See: <CARTST>, <CARTGO>
ROMPAK = $C000

;; Where Disk BASIC keeps DSKCON's address: its high byte is $D6 in 1.0 and $D7 in 1.1.
DCNVEC = $C004

;; Disk BASIC 1.0's cold start where it loads the sign-on: `DSKPATCH` jumps from here to `DISK20MS`.
DSKSIGNON10 = $C0C6

;; Disk BASIC 1.1's cold start where it loads the sign-on: `DSKPATCH` jumps from here to `DISK21MS`.
DSKSIGNON11 = $C0D9

;; Disk BASIC 1.1's statement loop where it checks the keyboard quickly: `DSKPATCH` fills its eleven bytes with NOP.
DVEC20_KEYS11 = $C8B4

;; The top of the stack task 1 uses while hi-res graphics commands run: the top of <BLOCK6_5>.
TMPSTACK = $DFFF

;; Inherit: <Coco3:CLS20>
CLS20 = $F6AD

;; Inherit: <Coco3:WAITKY20>
WAITKY20 = $F77E

;; Inherit: <Coco3:PUTCHR20>
PUTCHR20 = $F7AE

;; The hi-res text cursor's address, in the screen as `SELTEXT` maps it.
H_CRSLOC = $FE00

;; The hi-res text cursor's column.
H_CURSX = $FE02

;; The hi-res text cursor's row.
H_CURSY = $FE03

;; The hi-res text screen's columns: 40 or 80.
H_COLUMN = $FE04

;; The hi-res text screen's rows.
H_ROW = $FE05

;; The end of the hi-res text screen, plus one.
H_DISPEN = $FE06

;; The attributes characters are printed with on the hi-res text screen: the foreground and background colors,
;; blinking and underlining, as ATTR sets them.
H_CRSATT = $FE08

;; The hi-res graphics' foreground color, as HCOLOR sets it.
H_FCOLOR = $FE0A

;; The hi-res graphics' background color, as HCOLOR sets it.
H_BCOLOR = $FE0B

;; The line ON BRK GOTO goes to, or 0.
H_ONBRK = $FE0C

;; The line ON ERR GOTO goes to, or 0.
H_ONERR = $FE0E

;; The last error's code, which ERNO returns, or $FF for none.
H_ERROR = $FE10

;; The line the ON ERR statement is in.
H_ONERRS = $FE11

;; The line the last error was in, which ERLIN returns.
H_ERLINE = $FE13

;; The line the ON BRK statement is in.
H_ONBRKS = $FE15

;; Whether ON ERR or ON BRK is taking over: 0 for an error, nonzero for BREAK.
H_ERRBRK = $FE17

;; The characters in <H_PBUF> that HPRINT still has to draw.
H_PCOUNT = $FE18

;; HPRINT's buffer: the text it draws on the graphics screen, up to 80 characters.
H_PBUF = $FE19

;; Whether the interrupt jumps at $FEEE are set up: $55 when they are.
;;
;; Start-up copies them from `INTIMAGE` when it is not $55; <CARTFIRQ> clears it before a ROM pack starts.
;; See: `INTIMAGE`
INT_FLAG = $FEED

;; The SWI3 vector's jump, in the constant page so it is there whatever the MMU maps.
INT_SWI3 = $FEEE

;; The SWI2 vector's jump.
INT_SWI2 = $FEF1

;; The FIRQ vector's jump.
INT_FIRQ = $FEF4

;; The IRQ vector's jump.
INT_IRQ = $FEF7

;; The SWI vector's jump.
INT_SWI = $FEFA

;; The NMI vector's jump.
INT_NMI = $FEFD

;; PIA 0: the keyboard, the joystick comparator and the video's sync interrupts.
;;
;; Port A, at <PIA0>, reads the keyboard's rows in bits 0-6 and the joystick comparator in bit 7; port B, at <PIA0>+2,
;; strobes the keyboard's columns. CA1 takes the VDG's HS and CB1 its FS, the field sync that <BIRQSV> counts, 60 Hz or
;; on most Dragons 50; both interrupt outputs drive IRQ. CA2 and CB2 select the analog multiplexer's input (<SELMUX>).
;; <INITHW> sets it up; <KEYIN> and <KEYRD> scan the keyboard and <GETJOY> reads the joysticks. A Dragon's port B also
;; has the printer's data.
;; See: <PIA1>, <KEYIN>, <GETJOY>, <SELMUX>, <BIRQSV>
PIA0 = $FF00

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
;; (<MOTORON>), CB2 enables sound (<SNDON>), and CB1 takes the cartridge's CART line, whose FIRQ starts a ROM pack
;; (<FIRQSV>). On a Dragon port A's bit 1 strobes the printer, port B's bit 0 is only its busy line, and port B's bit 2
;; chooses the ROM on all but the 32.
;; See: <DA>, <PIA0>, <SNDBYT>, <PRINTR>, <CASIN>, <FIRQSV>
PIA1 = $FF20

;; The GIME's first initialization register: the CoCo compatible mode, the MMU, the GIME's interrupts, the
;; constant page and the ROM's map.
;;
;; Its bits are <COCO>, <MMUEN>, <IEN>, <FEN>, <MC3>, <MC2>, and <MC1> and <MC0>, which map the ROM: 0x, 16K
;; internal and 16K from the cartridge; 10, 32K internal; 11, 32K from the cartridge.
;; See: <INIT1>
INIT0 = $FF90

;; The GIME's second initialization register: the timer's clock, in bit 5, and which of the MMU's two tasks maps
;; the address space, in bit 0.
;;
;; See: <MMUREG>, `SELTASK0`, `SELTASK1`
INIT1 = $FF91

;; Which of the GIME's interrupts reach IRQ: <TMR>, <HBORD>, <VBORD>, <EI2>, <EI1> and <EI0>.
IRQENR = $FF92

;; Which of the GIME's interrupts reach FIRQ, with the same bits as <IRQENR>.
FIRQENR = $FF93

;; The GIME's 12-bit timer, high byte first: writing it starts it counting down.
V_TIMER = $FF94

;; The GIME's video mode register: graphics or text, the alternate color set, and lines per row.
;;
;; <VIDEOREG>+1, $FF99, sets the resolution: the lines, bytes per row and colors, or the text's width and
;; attributes. `SETTEXT` and `SETGRAPH` write the eight registers from $FF98 from their images.
;; See: `VIDIMAGE`, `SETVIDEO`
VIDEOREG = $FF98

;; The border's color, a palette value.
V_BORDER = $FF9A

;; The vertical scroll: the first line of each row that shows.
V_SCROLL = $FF9C

;; The high byte of where the display starts in RAM, in units of eight bytes.
V_OFSET1 = $FF9D

;; The low byte of where the display starts in RAM.
V_OFSET0 = $FF9E

;; The horizontal offset, for a screen wider than the display.
H_OFSET0 = $FF9F

;; The MMU's registers: two sets of eight, for task 0 and task 1, each the block of RAM or ROM in one 8K of the
;; address space, $0000-$1FFF first.
;;
;; Blocks $38-$3F are the 64K a CoCo 2 program sees, and the internal ROM shows in $3C-$3F unless the SAM's map
;; type puts RAM there.
;; See: <MMUEN>, <BLOCK7_0>
MMUREG = $FFA0

;; The palette's sixteen registers, $FFB0-$FFBF: each the color, six bits, that a pixel or character's color
;; number shows.
;;
;; See: `PALETTE`, `PALIMAGE`
PALETREG = $FFB0

;; The SAM's control bits, $FFC0-$FFDF: a write to an even address clears a bit and to the odd one after it sets
;; it.
;;
;; The bits are the VDG's mode (V0-V2), the display offset (F0-F6), the page (P1), the CPU rate (R0-R1), the
;; memory size (M0-M1) and the map type (TY). <INITHW> clears them all, then sets the display offset for the
;; text screen at <VIDRAM> and the memory size for the RAM chips the jumper names.
;; See: <INITHW>, <VIDRAM>
SAMREG = $FFC0

