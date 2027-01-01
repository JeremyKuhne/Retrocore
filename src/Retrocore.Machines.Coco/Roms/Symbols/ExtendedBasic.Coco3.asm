; rom: $8000-$9FFF sha256=d8a2e3f9f2041cb830738305127f5379999b82abd4d524651c6bcffdac335a6a
; rom: $8000-$9FFF sha256=202dd9ae7fc234bdd08750af324e9473a49f70cedff988b2ff6332de47c86e25
; data: $8000-$8001
; data: $80C0-$80C0
; data: $80DE-$813B
; data: $8183-$8272
; data: $83AB-$83AF
; data: $83E0-$8445
; data: $84C4-$84F1
; data: $85B3-$85B3
; data: $86A7-$86A7
; data: $87D8-$87D8
; data: $890B-$890E
; data: $8992-$8992
; data: $8A67-$8A67
; data: $8BD9-$8BDC
; data: $8C55-$8C55
; data: $929C-$92A5
; data: $92DD-$92E8
; data: $93E8-$93E8
; data: $948A-$9493
; data: $9706-$970F
; data: $9839-$9851
; data: $9C5B-$9CB5
; data: $9D6C-$9D6C
; data: $9E79-$9E9C
;; The names of the Extended Color BASIC, $8000-$9FFF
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

;; UF: undefined function
ERR_UF = 50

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
;; <TRON> sets it and <TROFF> clears it; <XVEC20> shows the number in brackets before each line it runs.
;; See: <TRON>, <XVEC20>
TRCFLG = $AF

;; The USR table's address: ten addresses, for USR0 to USR9.
;;
;; <XBINIT> points it at <USR0> and fills the table with ?FC ERROR; <DEFUSR> sets an address, and <USRCALL> calls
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

;; DLOAD's baud rate, as <RSHALF>'s delay: $B0 for 300 baud, $2C for 1200.
;;
;; See: <DLOAD>, <RSHALF>
DLBAUD = $E6

;; The hi-res graphics mode HSCREEN set, 0 when none is on; DLOAD's baud rate, <DLBAUD>, on a CoCo 2.
HRMODE = $E6

;; The hi-res text screen's width, 40 or 80, or 0 for the 32-column screen; DLOAD's timeout, <TIMOUT>, on a CoCo 2.
HRWIDTH = $E7

;; DLOAD's timeout: <RSIN> waits this many times 65536 samples for a byte.
;;
;; See: <RSIN>
TIMOUT = $E7

;; DRAW's angle, 0 to 3, in quarter turns clockwise.
;;
;; See: <DRAW>, <DRAWBY>
ANGLE = $E8

;; DRAW's scale, 0 to 62, in quarters; 0 is unscaled.
;;
;; See: <DRAW>, <DRAWSCALE>
SCALE = $E9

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
;; <XIRQSV> counts it up, <TIMEQ> sets it and <TIMER> reads it.
;; See: <XIRQSV>, <TIMER>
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

;; Where task 1 and `SELTEXT` map the hi-res screens: graphics from here to $9FFF, text to $3FFF.
HRESSCRN = $2000

;; The stack pointer, kept while `ROMTORAM` borrows S.
COPYSTK = $5F00

;; The end of the range `ROMTORAM` copies.
COPYEND = $5F02

;; Where Extended Color BASIC's ROM starts, when one is fitted: it begins with EX.
;;
;; `COLDST` looks for EX here and, when it finds it, jumps to the ROM's start after it, $8002, so Extended BASIC
;; signs on instead.
;; See: `COLDST`
EXBAS = $8000

;; Starts Extended Color BASIC: Color BASIC's cold start jumps here, at <EXBAS>+2, when it finds this ROM.
;;
;; Adds Extended BASIC's command tables to <COMVEC>, points the IRQ at <XIRQSV> for TIMER and PLAY, starts the USR
;; calls at ?FC ERROR, and replaces the RAM hooks Extended BASIC needs with JMPs to its own routines. Then, unless
;; Disk BASIC's ROM is at <ROMPAK>, which takes over from here, it signs on and enters BASIC.
XBINIT = $8002

XBINIT_USR = $8031

XBINIT_SHOW = $80B5

;; Extended BASIC's warm start, where <RSTVEC> points: stops PLAY's timer and lets the field sync interrupt through
;; again, then warm starts Color BASIC.
XBWMST = $80C0

;; Moves the program's reading place along with the program after PCLEAR moves it, so PCLEAR in a program goes on
;; with the statement after it. In direct mode there is no program place to move.
;;
;; In:   Y = the program's new start
PCLEAR_CHARAD = $80D0

PCLEAR_CHARAD_DONE = $80DD

;; Extended BASIC's command tables, which <XBINIT> copies into <COMVEC>'s second ten bytes.
XCOMVEC = $80DE

;; The sign-on message, ended by a zero.
XSIGNON = $80E8

;; Runs an Extended BASIC command, or passes a token that is not one on to Disk BASIC's table.
;;
;; Two of Color BASIC's functions are also commands here: MID$ on the left of an assignment, and TIMER= sets the
;; timer. FN and USING are tokens only inside other statements, so they cannot start one.
;;
;; In:   A = the token, B = twice it
XCOMMAND = $813C

XCOMMAND_OTHER = $8148

XCOMMAND_FF = $8154

XCOMMAND_SN = $8165

;; Runs an Extended BASIC function, or passes a token that is not one on to Disk BASIC's table. The functions up to
;; HEX$ take one argument in parentheses, which is evaluated first.
;;
;; In:   B = twice the token's second byte, less $80
XFUNCTION = $8168

XFUNCTION_OURS = $8170

XFUNCTION_CALL = $817D

;; The rest of the commands' and operators' reserved words, in token order from <TK_DEL>.
XCOMWRD = $8183

;; The commands' routines, in token order from <TK_DEL> to <TK_RENUM>.
XCOMDSP = $81F0

;; The functions' reserved words, in token order from <TK_ATN>.
XFUNWRD = $821E

;; The functions' routines, in token order from <TK_ATN>.
XFUNDSP = $8257

;; The console out hook: on the screen, first shows the text screen again (<TEXTSCREEN>), in case graphics are
;; shown; to DLOAD's device, -3, sends nothing.
;;
;; In:   A = the character
XVEC3 = $8273

XVEC3_DONE = $8285

;; The close hook: closes a cassette file open for output whose buffer is empty by writing just the end of file
;; block, where Color BASIC 1.0 would write an empty data block first.
XVEC8 = $8286

;; The RUN hook, and part of Extended BASIC's start-up: sets PLAY's volume, tempo, octave and note length, and
;; DRAW's angle, scale and starting point in the middle of the screen, to their defaults.
XVEC18 = $829C

;; The statement loop's hook: Extended BASIC runs every statement from here on, as <NEWSTT> does, but with TRON's
;; line numbers, and with CSAVEM and its own CLOAD handled before Color BASIC sees them.
XVEC20 = $82B9

XVEC20_NEXT = $82BB

XVEC20_LINE = $82CF

XVEC20_NUMBER = $82D8

XVEC20_RUN = $82F1

;; The crunch hook: a line typed in direct mode runs through Extended BASIC's statement loop rather than Color
;; BASIC's, by changing where <ColorBasic:CRUNCH> returns to.
XVEC23 = $8304

XVEC23_DONE = $8310

XVEC20_CLOAD = $8311

XVEC20_CSAVE = $8316

;; Runs CSAVE, and CSAVEM: CSAVEM "name",start,end,exec saves memory from start to end as a machine language file
;; that runs from exec.
;;
;; Errors: ?FC ERROR when end is below start
XCSAVE = $831A

XCSAVE_BLOCK = $834D

XCSAVE_SIZE = $835E

XCSAVE_WRITE = $8367

;; Reads a comma and an address, and leaves the address on the stack, under the return address.
COMADR = $836C

;; Runs the COS function: the cosine of an angle in radians, as the sine of the angle plus pi/2.
COS = $8378

COS_SIN = $837E

;; Runs the TAN function: the tangent of an angle in radians, its sine over its cosine. The cosine reuses the end of
;; <SIN>, with the quadrant the sine found.
;;
;; Errors: ?OV ERROR when the cosine is zero
TAN = $8381

TAN_DIVIDE = $83A3

TAN_COS = $83A6

;; pi/2 in packed floating point.
FPIHLF = $83AB

;; Runs the ATN function: the arctangent, in radians. Beyond 1 it is pi/2 less the arctangent of the reciprocal, so
;; the series always works below 1.
ATN = $83B0

ATN_RANGE = $83B8

ATN_SERIES = $83C5

ATN_SIGN = $83D7

ATN_NEGATE = $83DC

ATN_DONE = $83DF

;; The arctangent's series, for <ODDPOL>: its degree, then twelve coefficients, highest first.
ATNCOF = $83E0

;; The logarithm's series, for <ODDPOL>: its degree, then four coefficients, highest first.
LOGCOF = $841D

;; The square root of 1/2, sqrt(2) and -1/2 in packed floating point.
FSQHLF = $8432

FSQTWO = $8437

FMHALF = $843C

;; The natural logarithm of 2 in packed floating point.
FLN2 = $8441

;; Runs the LOG function: the natural logarithm. With the number as m times 2^e, m between 1/2 and 1, the logarithm
;; is (e - 1/2 + log2(m * sqrt(2))) * ln 2, and log2 of m * sqrt(2) comes from a series in
;; (m * sqrt(2) - 1) / (m * sqrt(2) + 1).
;;
;; Errors: ?FC ERROR for zero or a negative number
LOG = $8446

;; Runs the SQR function: the square root, as the number raised to the power 1/2.
;;
;; Errors: ?FC ERROR for a negative number
SQR = $8480

;; The ^ operator, through <EXPJMP>: FPA1 raised to the power in FPA0, as e^(FPA0 * ln FPA1). A negative base works
;; only for a whole power, and the result is negative when the power is odd.
;;
;; In:   A = FPA1's exponent, zero = set when FPA0 is zero
;; Errors: ?FC ERROR for a negative base and a power that is not whole
XPOWER = $8489

XPOWER_BASE = $8491

XPOWER_LOG = $84AC

;; 1/ln 2, which turns a power of e into a power of 2, in packed floating point.
FLOG2E = $84C4

;; The series for 2^x between 0 and 1, for <ColorBasic:POLY>: its degree, then eight coefficients, highest first.
EXPCOF = $84C9

;; Runs the EXP function: e raised to a power, as 2 raised to the power over ln 2. The whole part of that becomes
;; the exponent, and a series gives 2 raised to the fraction.
;;
;; Errors: ?OV ERROR when the result is too big; too small is zero
EXP = $84F2

EXP_RANGE = $8501

EXP_INT = $8504

;; Runs the FIX function: the number without its fraction, toward zero, where INT goes down.
FIX = $8524

FIX_INT = $8529

FIX_NEGATIVE = $852C

;; Runs EDIT: edits a program line one subcommand at a time, as Microsoft's BASICs do. A count may come before a
;; subcommand: n space moves right n characters, and n backspace left; nD deletes; nC changes; I inserts, X
;; inserts at the end, and H deletes the rest and inserts, until ENTER or ESC (or SHIFT-up arrow); nSc moves to the
;; nth c, and nKc deletes up to it; L shows the line and starts again at its start; A starts again from the line in
;; the program; ENTER and E keep the edited line, and Q leaves it as it was.
;;
;; Errors: ?UL ERROR when the line does not exist
EDIT = $8533

EDIT_LINE = $8538

EDIT_START = $854D

EDIT_COMMAND = $855C

EDIT_COUNT = $855D

EDIT_KEY = $8570

EDIT_L = $857D

EDIT_LIST = $8581

EDIT_ENTER_INSERT = $858A

EDIT_ENTER = $858C

EDIT_SAVE = $8592

EDIT_E = $859D

EDIT_OTHER = $85AB

;; Runs EDIT's space, D, I, X, H, C, backspace, K and S subcommands; any other key does nothing.
;;
;; In:   A = the subcommand, B = its count, X = the cursor
EDIT_SPACE = $85AF

;; Shows the rest of the line from the cursor, moving the cursor to its end.
EDIT_REST = $85B4

EDIT_SHOW = $85B6

EDIT_SHOW_DONE = $85C2

EDIT_D = $85C3

EDIT_DELETE = $85C7

;; Removes the character at the cursor, moving the rest of the line left.
;;
;; In:   X = the cursor
EDIT_REMOVE = $85D1

EDIT_REMOVE_NEXT = $85D5

EDIT_I = $85DE

EDIT_EXTEND = $85F3

EDIT_INSERT = $85F5

EDIT_C = $860F

EDIT_CHANGE = $8613

EDIT_CHANGE_STORE = $861E

EDIT_DONE = $8625

EDIT_INSERT_CHAR = $8626

EDIT_INSERT_ROOM = $862E

EDIT_INSERT_END = $8630

EDIT_INSERT_MOVE = $8634

EDIT_BS = $8646

EDIT_BACK = $864A

;; Moves the cursor left one character, unless it is at the line's start.
EDIT_LEFT = $8650

EDIT_OUT = $8659

EDIT_K = $865C

EDIT_FIND = $8665

EDIT_FIND_NEXT = $866B

EDIT_FIND_KILL = $8679

EDIT_FIND_CHECK = $867C

EDIT_FIND_DONE = $8685

;; Waits for a key for EDIT, ignoring keys above $7E and control keys other than ENTER, ESC and backspace.
;; SHIFT-up arrow is ESC.
;;
;; Out:  A = the key, carry = set for a character to store
EDTKEY = $8687

EDTKEY_CHECK = $8694

EDTKEY_DONE = $86A6

;; Runs TRON: shows each line's number in brackets as it runs.
TRON = $86A7

;; Runs TROFF: stops TRON.
TROFF = $86A8

;; Runs the POS function: the column a device's output is at, 0 for the screen's left edge.
;;
;; In:   FPA0 = the device number
POS = $86AC

;; Runs the VARPTR function: the address of a variable's value, or of an array's start. The variable must already
;; exist, since making it would move the arrays.
;;
;; Errors: ?FC ERROR when the variable does not exist yet
VARPT = $86BE

;; Runs MID$(s$,start,length)=t$: replaces part of a string variable with another string's characters, in place.
;; The variable keeps its length: no more of t$ goes in than length, or than the variable has from start.
;;
;; A string whose text is still in the program, as a literal assigned to it, is copied into string space first,
;; so the program is not changed.
;;
;; Errors: ?FC ERROR when start is 0 or past the string's end
MIDSTR = $86D6

MIDSTR_COPY = $86EB

MIDSTR_START = $86FD

MIDSTR_LENGTH = $870E

MIDSTR_FC = $8724

MIDSTR_ROOM = $8727

MIDSTR_PLACE = $872E

MIDSTR_MOVE = $873F

MIDSTR_DONE = $8746

;; Evaluates a string expression and frees its temporary string, ready to use.
;;
;; Out:  B = its length, X = its text
FRMSTR = $8748

;; Runs the STRING$(n,c) function: n copies of a character, given as its code or as a string's first character.
STRING = $874E

STRING_FIRST = $8768

STRING_MAKE = $876B

STRING_FILL = $8776

STRING_DONE = $877B

;; Runs the INSTR([start,]s$,t$) function: where t$ first appears in s$ at or after start (1 by default), or 0
;; when it does not. An empty t$ is found at start, unless start is past s$'s end.
;;
;; Errors: ?FC ERROR when start is 0
INSTR = $877E

INSTR_SEARCH = $879C

INSTR_TRY = $87BE

INSTR_COMPARE = $87CD

INSTR_FOUND = $87D6

INSTR_NONE = $87D9

INSTR_NEXT = $87DF

;; The number hook: reads &H followed by hex digits, or &O or & followed by octal digits, as a number from 0 to
;; 65535, for <ColorBasic:FIN>.
;;
;; In:   A = the number's first character
;; Errors: ?OV ERROR past 16 bits; ?SN ERROR for an octal 9
XVEC19 = $87E5

HEXOCT = $87EB

HEXOCT_OCTAL_DIGIT = $8800

HEXOCT_OCTAL = $880A

HEXOCT_OCTAL_CHECK = $880C

;; Returns the 16-bit number at <FPA0>+2 as the result, from 0 to 65535.
GIVINT = $880E

HEXOCT_HEX = $881F

HEXOCT_HEX_DIGIT = $882E

;; Shifts the value left a digit's bits and adds the digit.
;;
;; In:   A = the digit's character, B = its bits, X = the value
;; Errors: ?OV ERROR past 16 bits
HEXOCT_SHIFT = $8834

XVEC19_DONE = $8845

;; The expression hook: a term that is a hex or octal number, FN, or USR goes to Extended BASIC's routine; any
;; other goes back to <ColorBasic:EVAL>, with the program's place as it was.
XVEC15 = $8846

XVEC15_BACK = $8862

;; Raises ?ID ERROR in direct mode.
NODIRECT = $8866

NODIRECT_ERROR = $886E

;; Runs DEF FN: DEF FNname(variable)=expression keeps where the expression is, and the variable, in the function's
;; variable, then skips the rest of the statement. DEF USR goes to <DEFUSR>.
;;
;; Errors: ?ID ERROR in direct mode
DEF = $8871

;; Reads FN and a function's name, and finds or makes its variable: the name with bit 7 set in its first character,
;; so it is apart from the variables.
;;
;; Out:  X, V4B = the function's variable
FNNAME = $88A1

FNNAME_NUMBER = $88B1

;; Calls a function DEF FN made: evaluates its argument, gives the value to the function's variable, evaluates its
;; expression, then gives the variable back the value it had.
;;
;; Errors: ?UF ERROR when the function is not defined
FNCALL = $88B4

FNCALL_DONE = $88EF

;; The error hook: shows Extended BASIC's errors, which Color BASIC's table does not have.
;;
;; In:   B = the error's code
XVEC17 = $88F0

;; Extended BASIC's errors' two-letter names, from <ERR_UF>.
XERRTAB = $890B

;; Runs DEF USRn=address: sets where USRn calls, for n from 0 to 9.
DEFUSR = $890F

;; Reads the digit after USR, 0 if there is none, and finds its address in the USR table at <USRADR>.
;;
;; Out:  X = the address's place
USRSLOT = $891C

USRSLOT_NUMBER = $8927

;; Calls USRn(argument): evaluates the argument and calls the machine language routine DEF USRn set, by returning
;; into it.
;;
;; Out:  A = the argument's type, as <VALTYP>; X = FPA0's exponent for a number, or a string's descriptor
USRCALL = $892C

USRCALL_DONE = $8943

;; Reads = and a 16-bit address.
;;
;; Out:  X = the address
EQADR = $8944

;; Extended BASIC's IRQ handler: on the field sync interrupt, counts TIMER up, and PLAY's and SOUND's timers down.
XIRQSV = $894C

XIRQSV_FIELD = $8952

XIRQSV_TIMER = $8955

;; Runs TIMER=n: sets the timer, which counts sixtieths of a second.
TIMEQ = $8960

;; Runs the TIMER function: the sixtieths of a second counted since it was set, from 0 to 65535.
TIMER = $8968

;; Runs DEL n, DEL n-m and DEL n-: deletes a line, or the lines from n to m, or from n to the end. With no line n,
;; the deleting starts at the next line after it.
;;
;; Errors: ?FC ERROR with no line number
DEL = $8970

DEL_END = $898C

DEL_FIRST = $8990

DEL_NEXT = $8993

DEL_MOVE = $899F

;; Reads a line number, which must end the statement.
;;
;; Out:  BINVAL = the number
LINNUM = $89AE

MOVPRG_BYTE = $89B4

;; Moves the program down: the bytes from U up to the variables' start go to X, and the variables start after them.
;;
;; In:   U = the first byte to keep, X = where it goes
MOVPRG = $89B8

MOVPRG_DONE = $89BF

;; Runs LINE INPUT [#device,]["prompt";]v$: reads a whole line, commas and quotes and all, into a string variable.
;;
;; Errors: ?ID ERROR in direct mode
LINEINPUT = $89C0

LINEINPUT_PROMPT = $89D2

LINEINPUT_READ = $89E1

;; Reads a line number for RENUM.
;;
;; Out:  X, BINVAL = the number
RENUM_NUMBER = $89FC

;; Finds the first line to renumber, or the line with the number in X.
;;
;; Out:  X = the line, or the next line after the number
RENUM_OLD = $8A02

RENUM_FIND = $8A04

;; Runs RENUM [new][,[old][,step]]: renumbers the lines from old (the first line, by default) to the end, as new
;; (10), new + step (10), and so on, and every GOTO, GOSUB, THEN and ELSE that names them. A line a reference names
;; that does not exist is reported as UL, and the reference keeps its number.
;;
;; The references are first packed in place as five bytes, 1 and then the number with its zero bytes flagged, so
;; they can be found and changed whatever their length; at the end they are turned back into text.
;;
;; Errors: ?FC ERROR when step is 0, when new is not past every line that is not renumbered, or when a number
;; would pass 63999
RENUM = $8A09

RENUM_OLDARG = $8A20

RENUM_STEPARG = $8A2D

RENUM_END = $8A3A

RENUM_START = $8A3D

;; Gives the lines from the first to renumber their new numbers, or with RENUM_CHECK only checks that every new
;; number is below 64000.
;;
;; Errors: ?FC ERROR past 63999
RENUM_CHECK = $8A67

RENUM_LINES = $8A68

RENUM_LINES_NEXT = $8A71

RENUM_LINES_LINK = $8A77

RENUM_FC = $8A83

;; Returns from the caller when X is at the program's end, the zero link after its last line.
;;
;; In:   X = a line
PRGEND = $8A86

PRGEND_DONE = $8A90

;; Goes through every packed reference once: 1, a line number not looked up yet, becomes 2 and the address of the
;; line it names, or 3 when there is no such line; 2 becomes 1 and the named line's number, which is its new number
;; by now.
RENUM_REFS = $8A91

RENUM_REFS_LINE = $8A95

RENUM_REFS_SKIP = $8A99

RENUM_REFS_NEXT = $8A9B

RENUM_REFS_MISSING = $8AAC

RENUM_REFS_FIND = $8AB2

RENUM_REFS_LOW = $8AB9

RENUM_REFS_SEARCH = $8AC0

RENUM_REFS_STORE = $8AC7

RENUM_REFS_NEW = $8AD3

;; Packs each line number after GOTO, GOSUB, THEN and ELSE, and those in ON ... GOTO and GOSUB lists, as 1, the
;; number's high byte, 1 or 2 when it is zero, the low byte, and 1 or 2, moving the program to fit.
RENUM_PACK = $8ADD

RENUM_PACK_LINE = $8AE1

RENUM_PACK_START = $8AE5

RENUM_PACK_SKIP = $8AE9

RENUM_PACK_AT = $8AEB

RENUM_PACK_NEXT = $8AED

RENUM_PACK_CHECK = $8AEF

RENUM_PACK_NUMBER = $8B13

RENUM_PACK_ON = $8B17

RENUM_PACK_DIGITS = $8B1B

RENUM_PACK_BACK = $8B24

RENUM_PACK_ROOM = $8B41

RENUM_PACK_STORE = $8B55

RENUM_PACK_LOW = $8B67

RENUM_PACK_DONE = $8B71

;; Turns each packed reference back into its number's digits, moving the program to fit, and reports each
;; reference to a line that does not exist as UL number IN line.
RENUM_TEXT = $8B7B

RENUM_TEXT_LINE = $8B7F

RENUM_TEXT_NEXT = $8B8A

RENUM_TEXT_CHECK = $8B8C

RENUM_TEXT_NUMBER = $8BAE

RENUM_TEXT_COPY = $8BBE

RENUM_TEXT_CLOSE = $8BC9

;; RENUM's message for a line that does not exist, ended by a zero.
RENUM_UL = $8BD9

;; Runs the HEX$ function: a number from 0 to 65535 as hex digits, without leading zeros.
HEXDOL = $8BDD

HEXDOL_DIGIT = $8BE5

HEXDOL_SHIFT = $8BEA

HEXDOL_SHOW = $8BFF

HEXDOL_STORE = $8C07

HEXDOL_NEXT = $8C0B

;; Runs DLOAD and DLOADM: DLOAD["name"][,baud] loads a BASIC program in text from a host computer through the
;; serial port, as if its lines were typed; DLOADM["name"][,baud][,offset] loads a machine language file, as
;; CLOADM does. The baud is 0 for 300 or 1 for 1200, the default, and stays set.
;;
;; The program arrives through console in, as device -3, a block at a time from <DLOPEN>.
;;
;; The Micro-SEP 1600 has no DLOAD: its word there resets the machine, and the errors are the others'.
;;
;; Errors: ?FM ERROR when the file is not of the kind asked for; ?NE ERROR when the host has no such file
DLOAD = $8C18

;; The CoCo 3's RESET: maps the whole internal ROM in, with the MMU off, and starts the machine at <COCO3RESET>.
;;
;; The 6809's RESET vector points here, so RESET works whatever the MMU had mapped: this part of the ROM is at
;; $8C1B in every mapping.
INTRESET = $8C1B

;; Starts a ROM pack from its FIRQ: marks the GIME's interrupt vectors invalid and turns off the cartridge's
;; interrupt, then maps the cartridge's ROM in as <CARTROM> does. `CARTST` calls it.
CARTFIRQ = $8C28

;; Maps a ROM pack in: the internal ROM at $8000-$BFFF and the cartridge's at $C000-$FDFF, with the MMU on and
;; the constant page at $FE00, and the ROM in place of RAM.
CARTROM = $8C2E

;; The screen's character output, which start-up patches into <SCRCHR>: on a hi-res text screen it prints there,
;; through <PUTCHR20>, and otherwise goes on as <SCRCHR> does.
;;
;; In:   A = the character
PUTCHR3 = $8C37

;; CLS, which start-up patches in after <CLS>'s hook: on a hi-res text screen it clears that screen through
;; <CLS20>, and otherwise goes on as <CLS> does.
;;
;; In:   zero = set when CLS has no color
CLS3 = $8C46

CLS3_LORES = $8C4F

DLOAD_FM = $8C5F

;; Runs CLOAD, and CLOADM: a machine language file saved without gaps goes to Color BASIC's CLOADM, and one saved
;; in blocks with gaps is read here, as <XCLOAD_TYPE> reads DLOADM's.
XCLOAD = $8C62

;; Loads a machine language file through console in: records of a zero, a length and an address, then the bytes,
;; until one of $FF, an unused length and the address to run, which goes in <EXECJP>. Each address is offset by
;; the number after a comma, if there is one.
;;
;; In:   A = the file's type, B = its text flag
;; Errors: ?FM ERROR unless it is binary machine language; ?IO ERROR when a byte does not stay in RAM
XCLOAD_TYPE = $8C85

XCLOAD_OFFSET = $8C96

XCLOAD_RECORD = $8C9B

XCLOAD_BYTE = $8CB1

;; Reads a 16-bit word through console in, high byte first.
;;
;; Out:  D = the word
BINWORD = $8CBF

BINBYTE_SWAP = $8CC1

BINBYTE_DONE = $8CC5

;; Reads a byte through console in.
;;
;; Out:  A = the byte
;; Errors: ?IO ERROR at the file's end
BINBYTE = $8CC6

BINBYTE_IO = $8CCD

;; Asks the host for the file named in <CFNBUF> and reads its first block.
;;
;; Out:  A = the file's type, B = its text flag
;; Errors: ?NE ERROR when the host has no such file
DLOPEN = $8CD0

DLOPEN_NE = $8CDD

;; Reads the next block of the file into the cassette buffer, for console in.
DLNEXT = $8CE2

;; Reads a block of the file into the cassette buffer, and sets the buffer's count and pointer for console in.
;;
;; In:   U = the block's number
DLBLOCK = $8CE4

;; The console in hook: on DLOAD's device, -3, takes the next character from the buffer, reading the next block
;; when it empties; <CINBFL> is set when the file has ended.
;;
;; Out:  A = the character
XVEC4 = $8CF1

XVEC4_DONE = $8D01

XVEC4_CHAR = $8D02

XVEC4_NEXT = $8D10

XVEC4_RETURN = $8D12

;; Asks the host for a file: sends $8A, which the host echoes, then the name and a checksum, which the host
;; acknowledges with $C8, then reads the file's type and text flag and their checksum. Each step is tried again
;; when it fails, up to five times.
;;
;; Out:  A = the file's type, $FF when there is no such file; B = its text flag
;; Errors: ?IO ERROR after five failures
DLFILE = $8D14

DLFILE_RETRY = $8D1B

DLFILE_ASK = $8D1D

DLFILE_NAME = $8D26

;; Counts a failed try; after five, tells the host to stop with $BC.
;;
;; In:   Y = the transfer's frame
;; Errors: ?IO ERROR after five failures
DLRETRY = $8D48

;; Sends a byte and waits for the host to echo it.
;;
;; In:   A = the byte
;; Out:  zero = set when the echo matches
DLSEND = $8D58

DLSEND_DONE = $8D60

;; Sends the checksum and waits for the host's $C8.
;;
;; Out:  zero = set when it came
DLSUM = $8D62

DLSUM_DONE = $8D6A

;; Reads the host's checksum and checks it against the bytes read.
;;
;; Out:  A = zero, and zero = set, when they agree
DLCHECK = $8D6B

;; Reads a byte, adding it to the checksum.
;;
;; Out:  A = the byte, zero = clear when it timed out
DLRECV = $8D72

;; Reads a 128-byte block of the file: sends $97, which the host echoes, then the block's number as two 7-bit bytes
;; and a checksum, then reads the count of the block's bytes the file uses, the 128 bytes and their checksum. Each
;; step is tried again when it fails, up to five times.
;;
;; In:   U = the block's number, X = where it goes
;; Out:  A = the bytes of it the file uses
;; Errors: ?IO ERROR after five failures
DLREAD = $8D7C

DLREAD_RETRY = $8D89

DLREAD_ASK = $8D8B

DLREAD_BYTE = $8DA7

;; Sends a byte, starting a new checksum, then reads the answer.
;;
;; In:   A = the byte
DLXFER = $8DB8

;; Reads a byte from the serial port, at <DLBAUD>: waits for the line to go idle, then for a start bit, then takes
;; eight bits, low bit first, in the middle of each. Interrupts are masked meanwhile.
;;
;; Out:  A = the byte, zero = clear when nothing came within <TIMOUT>'s wait
RSIN = $8DBC

RSIN_IDLE = $8DC5

RSIN_START = $8DC9

RSIN_BIT = $8DD4

RSIN_NEXT = $8DDE

;; Samples the serial input, counting down the timeout.
;;
;; Out:  carry = the input
RSIN_SAMPLE = $8DE6

RSIN_SAMPLE_DONE = $8DF6

;; Waits one bit's time at <DLBAUD>.
RSBIT = $8DF7

;; Waits half a bit's time at <DLBAUD>.
RSHALF = $8DF9

RSHALF_WAIT = $8DFD

;; Sends a byte, adding it to the checksum.
;;
;; In:   A = the byte
RSOUTSUM = $8E04

;; Sends a byte through the serial port, at <DLBAUD>: two bits' time of mark, a start bit, then eight bits, low
;; bit first, and a stop bit. Interrupts are masked meanwhile.
;;
;; In:   A = the byte
RSOUT = $8E0C

RSOUT_BIT = $8E1D

RSOUT_LEVEL = $8E25

;; PRINT USING's ! field: the string's first character.
USING_ONE = $8E37

;; Prints a string item in a field of VD9 characters: its first characters, padded with spaces.
;;
;; In:   B = the format's characters left, before this field's last
USING_STRING = $8E3B

USING_PAD = $8E5F

;; PRINT USING's %spaces% field: as many characters as the field is wide, the two % signs included. A % without
;; its closing % is printed as itself.
USING_SPACES = $8E69

USING_SPACES_NEXT = $8E71

USING_SPACES_NONE = $8E82

;; Prints a format character that is not part of a field.
USING_LITERAL = $8E88

;; The PRINT hook: PRINT USING goes to <USING>.
;;
;; In:   A = the character after PRINT
XVEC9 = $8E90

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
USING = $8E95

USING_AGAIN = $8EA8

USING_FORMAT = $8EAE

USING_FC = $8EB4

USING_TEXT = $8EB7

USING_FIELD = $8EB9

USING_CHAR = $8EBB

USING_END = $8ED2

USING_LINE = $8ED8

USING_FREE = $8EDD

USING_PLUSSIGN = $8EE2

USING_OTHER = $8EEF

USING_PAIR = $8EFB

USING_DOLLAR = $8F1A

USING_SECOND = $8F20

USING_NUMBER = $8F24

USING_LEFT = $8F26

USING_POINT = $8F41

USING_RIGHT = $8F4F

USING_EXP = $8F5A

USING_SIGN = $8F74

USING_TRAIL = $8F8F

USING_ITEM = $8F96

USING_NEXT = $8FB3

USING_SEMI = $8FC4

USING_RESUME = $8FC6

;; Prints a + that turned out not to start a number's field.
USING_PLUS = $8FD8

USING_PLUS_DONE = $8FE3

;; Formats FPA0 for a PRINT USING number field, as <VDA>, <VD9> and <VD8> describe it, in the string buffer from
;; <STRBUF>+4: the sign or a space, then the digits with the point, commas, dollar sign, fill and exponent the
;; field asks for. A number too wide for the field, or of a billion or more without an exponent, gets % before it.
;;
;; Out:  X = the text, from <STRBUF>+3 or after
PUFOUT = $8FE5

PUFOUT_SIGN = $8FF2

PUFOUT_STORE = $8FFA

PUFOUT_END = $9011

PUFOUT_OVER = $9015

PUFOUT_FIXED = $9023

PUFOUT_SCALED = $902C

PUFOUT_RIGHT = $9050

PUFOUT_FINISH = $9054

PUFOUT_TRIM = $9060

PUFOUT_LEAD = $9065

PUFOUT_SIGNS = $907C

PUFOUT_PUTBACK = $9096

PUFOUT_TOOWIDE = $909E

PUFOUT_DONE = $90A9

;; Checks for a decimal digit.
;;
;; In:   A = the character
;; Out:  carry = clear for a digit
DIGCHK = $90AA

DIGCHK_DONE = $90B2

PUFOUT_SMALL = $90B3

PUFOUT_SMALL_ADD = $90B8

PUFOUT_SMALL_SHIFT = $90BD

PUFOUT_SMALL_DIV = $90BF

PUFOUT_SMALL_DIGITS = $90CB

ZEROS_ONE = $90E2

;; Puts zeros in the buffer.
;;
;; In:   A = how many, U = where
ZEROS = $90EA

PUFOUT_TINY = $90EE

PUFOUT_DIGITS = $90FF

PUFOUT_DIGITS_RIGHT = $9108

;; Formats an exponent field: the digits scaled to fill the places, then E, the exponent's sign and two digits.
PUFOUT_EXP = $910D

PUFOUT_EXP_PLACES = $9116

PUFOUT_EXP_ADD = $911B

PUFOUT_EXP_SIGN = $9129

PUFOUT_EXP_DIV = $9130

PUFOUT_EXP_POINT = $913C

PUFOUT_EXP_LEFT = $9141

PUFOUT_EXP_VALUE = $915A

PUFOUT_EXP_SHOW = $9167

PUFOUT_EXP_DIGITS = $916F

PUFOUT_EXP_TENS = $9177

;; Fills the field's leading zeros with spaces, or with asterisks for **, and puts the dollar sign and a sign before
;; the digits.
;;
;; Out:  A = nonzero when the sign goes after the digits, B = the sign or the fill
PUFILL = $9185

PUFILL_START = $919E

PUFILL_NEXT = $91A0

PUFILL_ZERO = $91B6

PUFILL_DOLLAR = $91BA

PUFILL_SIGN = $91C4

PUFILL_DONE = $91CC

;; Scales FPA0 to nine digits before its point, between 99999999.9 and 999999999, counting the powers of ten in
;; <V47>.
PUSCALE = $91CD

PUSCALE_BIG = $91D0

PUSCALE_DIV = $91E4

PUSCALE_HIGH = $91E9

PUSCALE_LOW = $91F1

PUSCALE_DONE = $9200

;; Rounds FPA0 to a whole number and puts its nine digits in the buffer, with the point and commas as <PUPOINT>
;; counts them, as <FOUT> does.
;;
;; In:   U = where
PUDIGS = $9202

PUDIGS_NEXT = $9211

PUDIGS_ADD = $9213

PUDIGS_DIGIT = $9235

;; Counts a digit toward the point, putting the point there, and a comma every three digits when there are commas.
PUPOINT = $9249

;; Puts the point in the buffer, keeping where it is in <VARPTR>.
PUPOINT_HERE = $924D

PUPOINT_COMMA = $9256

PUPOINT_DONE = $9262

;; Starts the counts for <PUPOINT>: the digits before the point, and when there are commas, where the first comma
;; goes.
PUCOUNT = $9263

PUCOUNT_MOD = $926A

PUCOUNT_DONE = $927A

PUZEROS_ONE = $927B

;; Puts zeros in the buffer, counting them toward the point as <PUPOINT> does.
;;
;; In:   A = how many
PUZEROS = $9281

PUZEROS_DONE = $928E

;; Finds the routine that turns a point into its byte and pixel mask for the current PMODE.
;;
;; Out:  U = the routine
PIXRTN = $928F

;; Finds the byte and pixel mask of the point <HORBEG>, <VERBEG> on the graphics page.
;;
;; Out:  X = the byte, A = the pixel's bits
PIXADR = $9298

;; The routines <PIXADR> uses, for each PMODE: the two-color modes 0, 2 and 4 have eight pixels a byte, the
;; four-color modes 1 and 3 four.
PIXTAB = $929C

;; Finds a point's byte and mask in a two-color mode.
;;
;; Out:  X = the byte, A = the pixel's bit
PIXADR2 = $92A6

;; Finds a point's byte and mask in a four-color mode.
;;
;; Out:  X = the byte, A = the pixel's two bits
PIXADR4 = $92C2

;; The pixels' bits in a byte, left to right, in the two-color modes and in the four-color modes.
PIXMASK2 = $92DD

PIXMASK4 = $92E5

;; Moves a pixel's byte down a row.
;;
;; In:   X = the byte
PIXDOWN = $92E9

;; Moves a pixel right one, in a two-color mode.
;;
;; In:   X = the byte, A = the pixel's bit
PIXRIGHT2 = $92ED

PIXRIGHT2_BYTE = $92F1

PIXRIGHT2_DONE = $92F3

;; Moves a pixel right one, in a four-color mode.
;;
;; In:   X = the byte, A = the pixel's bits
PIXRIGHT4 = $92F4

;; Reads a point, x and then a comma and y, as screen coordinates, limited to 255 and 191.
;;
;; In:   Y = where it goes: <HORBEG>, or <HOREND> through <GETXY_LIMIT>
GETXY = $92FC

GETXY_LIMIT = $9303

GETXY_HORIZONTAL = $9309

GETXY_STORE = $9317

;; Reads a point, as <GETXY> does, then scales it for the PMODE.
GETXYS = $931A

;; Scales the point <HORBEG>, <VERBEG> from screen coordinates, 256 by 192, to the PMODE's pixels: half as many
;; rows in PMODEs 0 and 1, half as many columns in PMODEs 0 to 3.
GRSCALE = $931D

;; Scales the point at U, as <GRSCALE> does.
GRSCALE_AT = $9320

GRSCALE_HORIZONTAL = $932C

GRSCALE_DONE = $9338

;; Runs the PPOINT(x,y) function: the color of a point on the graphics page, 0 to 8.
PPOINT = $9339

PPOINT_FOUR = $9349

PPOINT_COLOR = $9351

PPOINT_DONE = $9356

PPOINT_TWO = $935B

;; Runs PSET(x,y[,c]): sets a point to the foreground color, or to c.
PSET = $9361

;; Runs PRESET(x,y): sets a point to the background color.
PRESET = $9365

PSET_FLAG = $9366

;; Sets a pixel to the working color <ALLCOL>, noting in <CHGFLG> when that changed it.
;;
;; In:   X = the byte, A = the pixel's bits
PIXSET = $9377

;; Reads LINE's points, (x1,y1)-(x2,y2), into <HORBEG> and <HOREND>; with -(x2,y2) the line starts at the last
;; one's end, <HORDEF>.
;;
;; In:   A = the character after LINE
LINEXY = $938F

LINEXY_END = $939E

;; Reads a point in parentheses into <HORBEG>.
PARXY = $93B2

PARXY_DONE = $93B8

;; Runs LINE (x1,y1)-(x2,y2),PSET|PRESET[,B|,BF]: draws a line, or with B a box, or with BF a filled box, in the
;; foreground color for PSET or the background for PRESET. LINE INPUT goes to <LINEINPUT>.
LINE = $93BB

LINE_POINTS = $93CE

LINE_PRESET = $93E9

;; Scales LINE's two points for the PMODE.
LINESCALE = $9420

LINE_FILL = $9429

LINE_FILL_UP = $9430

LINE_FILL_ROW = $9432

LINE_FILL_NEXT = $9434

LINE_FILL_DONE = $9443

;; Draws a horizontal line from <HORBEG> to <HOREND> at <VERBEG>.
HLINE = $9444

HLINE_START = $9451

;; Sets pixels in a line, moving with the routine in U after each.
;;
;; In:   X, A = the first pixel, Y = how many, U = the routine that moves along
PLOTLINE = $945E

VLINE_DROP = $946C

;; Draws a vertical line from <VERBEG> to <VEREND> at <HORBEG>.
VLINE = $946E

VLINE_START = $947B

;; The routines that move a pixel right one, for each PMODE.
RIGHTTAB = $948A

;; Finds the routine that moves a pixel right one in the current PMODE.
;;
;; Out:  U = the routine
RIGHTRTN = $9494

;; Finds the routine that moves a pixel down a row.
;;
;; Out:  U = the routine
DOWNRTN = $949D

;; Draws a line from <HORBEG>, <VERBEG> to <HOREND>, <VEREND> by stepping along the longer axis, and along the
;; shorter one whenever the error built up passes the longer one's length.
DLINE = $94A1

DLINE_X = $94B2

DLINE_MAJOR = $94C1

DLINE_START = $94CC

DLINE_ERROR = $94DD

DLINE_POINT = $94E2

DLINE_DONE = $9502

;; Steps <HORBEG> right one.
INCX = $9506

;; Steps <VERBEG> down one.
INCY = $950D

;; Steps <HORBEG> left one.
DECX = $9514

;; Steps <VERBEG> up one.
DECY = $951B

;; Sets <VD3>, <VD5> to the graphics page's last point, 255,191, scaled for the PMODE.
GRLIMIT = $9522

;; Runs PCLS[c]: clears the graphics page to a color, or to the background color.
PCLS = $9532

PCLS_FILL = $9536

PCLS_BYTE = $953B

PCLS_BACK = $9542

;; Runs COLOR [foreground][,background]: sets the colors graphics draw in.
COLOR = $9546

COLOR_BACK = $9552

COLOR_DONE = $9559

;; Reads a color, 0 to 8, as the bits a pixel holds for it in the current PMODE.
;;
;; Out:  B = the pixel's bits in its lowest two, A = 8 for colors 5 to 8, the second color set
;; Errors: ?FC ERROR above 8
GETCOLOR = $955A

;; Turns a color, 0 to 8, into the bits a pixel holds for it, as <GETCOLOR> does.
CHKCOLOR = $955D

CHKCOLOR_MODE = $956C

CHKCOLOR_ALL = $9576

CHKCOLOR_FOUR = $9578

CHKCOLOR_DONE = $9579

CHKCOLOR_TWO = $957B

;; Sets the working color for PSET and PRESET, and reads a color after the point when there is one.
PSETCOLOR = $9581

PSETCOLOR_DONE = $9598

;; Sets the working color: the foreground for PSET, the background for PRESET, as <SETFLG> says.
SETWORK = $959A

;; Sets the working color.
;;
;; In:   B = the pixel's bits
SETWORK_COLOR = $95A2

;; Shows the graphics page, or with zero set the text screen.
SETSCREEN = $95AA

;; Shows the text screen: the SAM's text mode and the page at <VIDRAM>, and the VDG's text mode.
TEXTSCREEN = $95AC

;; Shows the graphics page: the VDG's mode for the PMODE and the color set, and the SAM's mode and page.
GRAPHSCREEN = $95CF

GRAPHSCREEN_MODE = $95F7

;; Sets the SAM's video mode bits, V0 to V2.
;;
;; In:   A = the mode
SAMMODE = $95FB

;; Sets a run of the SAM's bits from the low bits of A.
;;
;; In:   B = how many, X = the first's clear address
SAMBITS = $9600

SAMBITS_CLEAR = $9607

SAMBITS_NEXT = $9609

;; Sets the SAM's display offset bits, F0 to F6.
;;
;; In:   A = the page's address over 512
SAMOFFSET = $960F

;; Sets the VDG's color set from <CSSVAL>.
SETCSS = $9616

;; Runs PMODE [mode][,page]: sets the graphics mode, 0 to 4, and the page it starts at. A mode sets the colors to
;; their defaults and starts at the first page.
;;
;; Errors: ?FC ERROR for a mode above 4, page 0, or a page that runs into the program
PMOD = $9621

PMOD_SET = $962E

PMODE_PAGE = $9650

PMODE_DONE = $966C

PMODE_FC = $966D

;; Runs SCREEN [screen][,set]: shows the text screen for 0 or the graphics page otherwise, in the first color set
;; for 0 or the second otherwise.
SCREEN = $9670

SCREEN_CSS = $967F

SCREEN_SET = $9687

;; Runs PCLEAR n: keeps n 1.5K graphics pages, 1 to 8, below the program, moving the program up or down to fit and
;; clearing the variables. In a program, 1.1 goes on after PCLEAR from where the program has moved to; 1.0 does
;; not.
;;
;; Errors: ?FC ERROR for 0 or more than 8, fewer pages than PMODE uses, or not enough memory
PCLEAR = $968B

PCLEAR_UP = $96BD

PCLEAR_DONE = $96CB

PCLEAR_DOWN = $96D4

PCLEAR_DOWN_BYTE = $96DB

;; Sets up graphics at power on: four pages from $0600, the program after them at $1E01, PMODE 0 on the first page.
GRINIT = $96E6

GRINIT_PAGES = $96EC

;; Each PMODE's bytes a row, and its page's size in 256-byte pages.
PMODETAB = $9706

;; Finds how far <VEREND> is from <VERBEG>.
;;
;; Out:  D = the distance, carry = set when VEREND is above
DIFFY = $9710

DIFF_SIGN = $9714

;; Finds how far <HOREND> is from <HORBEG>.
;;
;; Out:  D = the distance, carry = set when HOREND is to the left
DIFFX = $971D

;; Runs PCOPY page TO page: copies one 1.5K graphics page onto another.
;;
;; Errors: ?FC ERROR for page 0
PCOPY = $9723

PCOPY_WORD = $9736

;; Reads a graphics page's number and finds its address.
;;
;; Out:  D = the page's address
;; Errors: ?FC ERROR for page 0
PAGEADR = $973F

PAGEADR_DONE = $9751

PAGEADR_FC = $9752

;; Runs GET (x1,y1)-(x2,y2),array[,G]: copies a rectangle of the graphics page into a numeric array, whose bytes
;; hold it. Without G, the rectangle is taken in whole bytes; with G, a pixel at a time.
GET = $9755

;; Runs PUT (x1,y1)-(x2,y2),array[,action]: copies a rectangle GET saved onto the graphics page. Without an action
;; it goes in whole bytes; with PSET, PRESET, AND, OR or NOT, a pixel at a time, as the action says.
;;
;; Errors: ?FC ERROR for an array too small or not numeric
PUT = $9758

GETPUT = $975A

GETPUT_HOOKED = $975F

GETPUT_POINTS = $9765

GETPUT_ACTION = $979A

GETPUT_ACTION_NEXT = $979F

GETPUT_ACTION_FOUND = $97AE

GETPUT_BYTES = $97B7

GETPUT_ALIGN = $97C0

GETPUT_SIZE = $97CA

GETPUT_WIDTH = $97D3

GETPUT_HEIGHT = $97DE

GETPUT_SCALE = $97EB

GETPUT_ROW = $9808

GETPUT_BYTE = $980C

GETPUT_BYTE_NEXT = $9816

GETPUT_DONE = $9822

;; Moves to the array's next byte.
;;
;; Out:  U = the byte
;; Errors: ?FC ERROR past the array's end
ARYNEXT = $9823

ARYNEXT_FC = $982E

GETPUT_GETBYTE = $9831

;; PUT's actions: the routines for a pixel off and on in the array, then the action's token.
PUTTAB = $9839

GETPUT_PIXELS = $9852

GETPUT_CLEAR = $985D

GETPUT_FIRST = $9864

GETPUT_START = $986E

GETPUT_PIXROW = $9873

GETPUT_PIXEL = $9877

GETPUT_PIXEL_BIT = $9884

GETPUT_PIXEL_OFF = $9890

;; Clears the pixel, for PUT.
PUTOFF = $9894

;; Sets the pixel, for PUT.
PUTON = $989B

;; Inverts the pixel, for PUT's NOT.
PUTNOT = $98A1

GETPUT_GETPIXEL = $98A7

GETPUT_PIXEL_NEXT = $98B1

;; Finds the array a name after GET or PUT names.
;;
;; Out:  X = the array's header, after its name
;; Errors: ?FC ERROR when there is no such array
ARYFIND = $98CC

ARYFIND_NEXT = $98D7

ARYFIND_FOUND = $98E8

PAINT_DONE = $98EB

;; Runs PAINT (x,y)[,color[,border]]: fills the area around a point, up to pixels of the border color (the paint
;; color by default), a row at a time. The rows still to fill above and below go on the stack, each as its
;; direction, row, start and length.
PAINT = $98EC

PAINT_POINT = $98F2

PAINT_BORDER = $990A

PAINT_STACK = $9931

PAINT_NEXT = $9934

PAINT_POP = $993B

PAINT_UP = $9954

PAINT_ROW = $9958

PAINT_RIGHT = $9969

PAINT_PUSH = $996C

PAINT_REST = $996E

PAINT_REST_NEXT = $9970

PAINT_REST_GAP = $9983

PAINT_REST_END = $998C

PAINT_REST_DONE = $999E

;; Pushes a row to fill in the other direction: from <HORBEG>, X long.
PNTBACK = $99A1

PNTSAVE = $99AC

;; Pushes a row to fill in the same direction: from <HOREND>, X long.
PNTPUSH = $99BA

;; Marks where a row's fill starts.
PNTMARK = $99C6

;; Fills right after filling left, and counts the whole row.
;;
;; In:   D = the pixels filled left
;; Out:  X = the row's length, D = the pixels filled right, plus one
PNTWIDE = $99CB

;; Fills left from <HORBEG> up to the border or the page's edge.
;;
;; Out:  D, X = the pixels filled, zero = set when none
PNTLEFT = $99DF

;; Fills right from the pixel after <HORBEG>, as <PNTLEFT> does.
PNTRIGHT = $99E8

PNTSCAN = $99EE

PNTSCAN_NEXT = $99F2

PNTSCAN_BORDER = $9A09

PNTSCAN_DONE = $9A0B

;; Checks whether the pixel at <HORBEG>, <VERBEG> is the border's color.
;;
;; Out:  X, A = the pixel, zero = set when it is the border
PNTBORDER = $9A12

;; Runs PLAY string: plays the notes and rests a string of commands spells out, through the DAC. The commands are
;; O octave (1-5), V volume (0-31), L note length (1-255, a quarter note 4, with dots for half as long again),
;; T tempo (1-255), P pause, N note number (1-12) or the letters A to G with # or + for sharp and - for flat,
;; and Xstring$; to play another string. A value may be +, -, > (doubled), < (halved) or =variable; instead of a
;; number. Each note plays until the IRQ handler's PLAY timer runs out (<PLAYIRQ>).
;;
;; Errors: ?FC ERROR for a value out of range or a command it does not know
PLAY = $9A22

PLAY_STRING = $9A32

PLAY_POP = $9A37

PLAY_START = $9A39

PLAY_NEXT = $9A43

;; Runs one PLAY command.
;;
;; In:   A = the command's letter
PLAYCMD = $9A5C

PLAYCMD_V = $9A6D

PLAYCMD_L = $9A8B

PLAYCMD_DOTS = $9A9A

;; Counts a dot after a note or a length.
;;
;; Out:  carry = set when there was none
PLAYDOT = $9A9F

PLAYDOT_NONE = $9AAD

PLAYDOT_ONE = $9AAF

PLAYCMD_T = $9AB2

PLAYCMD_VALUE = $9AC0

PLAYCMD_P = $9AC3

PLAYCMD_FC = $9ACD

PLAYCMD_PAUSE = $9AD0

;; Plays a silent note.
;;
;; In:   B = its length
PLAYREST = $9AE7

PLAYCMD_N = $9AEB

PLAYCMD_NOTE = $9AF2

PLAYCMD_NUMBER = $9AFA

PLAYCMD_LETTER = $9AFF

PLAYCMD_SHARP = $9B15

PLAYCMD_FLAT = $9B18

PLAYCMD_NATURAL = $9B1F

;; Plays a note in the octave <OCTAVE>, for <NOTELN> at <TEMPO>.
;;
;; In:   B = the note, 1 to 12 from C
;; Errors: ?FC ERROR for any other note
PLAYNOTE = $9B22

;; Plays a tone until the PLAY timer runs out: the IRQ handler then returns from here to the caller.
;;
;; In:   B = the length, 0,S = the note, from 0
PLAYTONE = $9B2B

PLAYTONE_LOW = $9B49

PLAYLOW_MID = $9B57

PLAYLOW_LEVEL = $9B5A

PLAYLOW_WAIT = $9B5F

PLAYTONE_HIGH = $9B64

PLAYTONE_HIGH_CYCLE = $9B72

PLAYHIGH_MID = $9B80

PLAYHIGH_LEVEL = $9B83

PLAYHIGH_WAIT = $9B88

;; Finds the PLAY timer's start: 255, or half again for each dot.
;;
;; Out:  D = the time
PLAYTIME = $9B8C

PLAYTIME_DONE = $9B97

;; Gets the next character of a PLAY or DRAW string, skipping spaces.
;;
;; Out:  A = the character
;; Errors: ?FC ERROR at the string's end
PLAYCHR = $9B98

PLAYCHR_NEXT = $9B9A

;; Reads a command's value: + or - for one more or less, > for twice, < for half, =variable; or a number.
;;
;; In:   B = the value now
;; Out:  B = the new value
;; Errors: ?FC ERROR for a value past 255, or for - or < from 0
PLAYVAL = $9BAC

;; Reads a number, 0 to 255, or =variable;.
;;
;; In:   A = its first character
;; Out:  B = the number
PLAYNUM = $9BBE

PLAYNUM_DIGIT = $9BC8

;; Puts the last character back, to be read again.
PLAYBACK = $9BE2

PLAYVAL_FC = $9BEB

PLAYVAL_PLUS = $9BEE

PLAYVAL_DONE = $9BF1

PLAYVAL_MINUS = $9BF2

PLAYVAL_HALF = $9BF7

PLAYVAL_DOUBLE = $9BFC

PLAYVAL_VAR = $9C01

;; Runs PLAY's Xstring$;: plays another string, then comes back.
PLAYSUB = $9C0A

;; Evaluates the variable named in a PLAY or DRAW string, up to its semicolon.
;;
;; Errors: ?FC ERROR unless a letter starts it
PLAYVAR = $9C1B

PLAYVAR_NAME = $9C27

;; PLAY's part of the IRQ handler: counts the note's timer down, and when it runs out stops the note by returning
;; from <PLAYTONE> to its caller. With no note playing, SOUND's timer is counted instead.
PLAYIRQ = $9C3E

PLAYIRQ_DONE = $9C5A

;; The notes A to G, as numbers from C.
NOTETAB = $9C5B

;; The delays of a cycle's quarters for octaves 1 and 2, twelve notes each from C.
PLAYLOW = $9C62

;; The delays for octaves 3 to 5.
PLAYHIGH = $9C92

;; Runs DRAW string: draws lines a string of commands spells out, from the last point drawn.
DRAW = $9CB6

DRAW_STRING = $9CC6

;; Reads the character after a command and a number from it, as <PLAYNUM> does.
PLAYARG = $9CCB

DRAW_POP = $9CD1

DRAW_START = $9CD3

DRAW_NEXT = $9CDD

DRAW_B = $9CF4

DRAW_OTHER = $9CFC

DRAW_COMMAND = $9D21

DRAW_FC = $9D4C

DRAW_C = $9D4F

DRAW_DONE = $9D57

DRAW_A = $9D59

DRAW_S = $9D61

DRAW_H = $9D69

DRAW_F = $9D6D

DRAW_E = $9D72

DRAW_G = $9D7B

DRAW_R = $9D82

DRAW_ACROSS = $9D83

DRAW_L = $9D87

DRAW_D = $9D8C

DRAW_U = $9D8F

DRAW_UPRIGHT = $9D92

DRAW_X = $9D98

;; Scales a distance by <SCALE> in quarters, 0 being unscaled.
;;
;; In:   X = the distance
;; Out:  D = it scaled
DRAWSCALE = $9DA9

DRAWSCALE_MULTIPLY = $9DB6

;; Negates D.
NEGD = $9DC3

;; Negates B into D, with A clear, or finishes negating D.
NEGB16 = $9DC4

NEGD_DONE = $9DC7

DRAWSCALE_NONE = $9DC8

;; Draws by a distance from the last point, scaled by <SCALE> and turned by <ANGLE>.
;;
;; In:   D = the distance across, X = down
DRAWBY = $9DCB

DRAWBY_TURN = $9DDC

DRAWBY_ADD = $9DE8

DRAWBY_Y = $9DF2

;; Draws a line from the last point to U, X, kept on the screen, unless B came before; it becomes the last point,
;; unless N came before.
DRAWTO = $9DFC

DRAWTO_Y = $9E05

DRAWTO_LINE = $9E0D

DRAWTO_DRAW = $9E21

DRAWTO_DONE = $9E2B

;; DRAW's M x,y: a line to the point, or by the distances when x has a sign.
DRAW_M = $9E32

DRAW_M_RELATIVE = $9E56

;; Reads a number with an optional sign, for DRAW's M.
;;
;; Out:  D = the number
DRAWNUM = $9E5B

DRAWNUM_SIGN = $9E5E

DRAWNUM_PLUS = $9E69

DRAWNUM_READ = $9E6A

DRAWNUM_DONE = $9E78

;; The cosines and sines of each 64th of a turn through an eighth, as 16-bit fractions plus 1, so that 0 is 1.
CIRCTAB = $9E79

;; Runs CIRCLE (x,y),r[,color[,ratio[,start[,end]]]]: draws a circle, an ellipse whose height is ratio times its
;; width, or an arc of either from start to end, as fractions of a turn clockwise from the right. It draws lines
;; between points a 64th of a turn apart.
;;
;; Errors: ?FC ERROR when the ratio makes it too tall
CIRCLE = $9E9D

CIRCLE_CENTER = $9EA3

CIRCLE_RATIO = $9EDF

CIRCLE_ARC = $9EE9

CIRCLE_POINT = $9EFD

CIRCLE_STEP = $9F11

CIRCLE_OFFSETS = $9F31

CIRCLE_RIGHT = $9F5B

CIRCLE_RIGHT_EDGE = $9F66

CIRCLE_X = $9F68

CIRCLE_DOWN = $9F7A

CIRCLE_DOWN_EDGE = $9F85

CIRCLE_Y = $9F87

CIRCLE_NEXT = $9F8F

CIRCLE_ADVANCE = $9F9A

CIRCLE_AGAIN = $9FA3

CIRCLE_DONE = $9FA6

;; Multiplies the radius by a cosine or sine from <CIRCTAB>.
;;
;; In:   U = the entry
;; Out:  X = the product
CIRCMUL = $9FA7

CIRCMUL_DONE = $9FB4

;; Multiplies two 16-bit numbers.
;;
;; In:   D, X = the numbers
;; Out:  Y = the product's high 16 bits, U = its low
MUL16 = $9FB5

MUL16_HIGH = $9FD4

CIRCLINE = $9FDF

;; Reads CIRCLE's start or end, a fraction of a turn, as 64ths: 0 when there is none.
;;
;; Out:  A = the eighth, B = the 64th in it
CIRCARG = $9FE2

CIRCARG_SPLIT = $9FF8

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

;; Inherit: <Coco3:COCO3RESET>
COCO3RESET = $C000

;; Where task 1 maps <BLOCK6_4>, the HGET and HPUT buffers.
HRESBUFF = $C000

;; Where a ROM pack in the cartridge port starts.
;;
;; `CARTGO` jumps here when the cartridge's interrupt starts the pack (`FIRQSV`).
;; See: `CARTST`, `CARTGO`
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
;; memory size (M0-M1) and the map type (TY). `INITHW` clears them all, then sets the display offset for the
;; text screen at <VIDRAM> and the memory size for the RAM chips the jumper names.
;; See: `INITHW`, <VIDRAM>
SAMREG = $FFC0

