; rom: $C000-$DFFF sha256=e4db2b2dce7e1b7b002ea12a6aa328563de2fbc9dc887989a97a7fe58543f8ed
; data: $C000-$C001
; data: $C004-$C007
; data: $C0F6-$C169
; data: $C17B-$C21F
; data: $C278-$C299
; data: $C38E-$C38E
; data: $C718-$C718
; data: $C81A-$C81A
; data: $C958-$C958
; data: $CBC3-$CBC3
; data: $D025-$D025
; data: $D211-$D211
; data: $D272-$D2AB
; data: $D5E7-$D5FE
; data: $D707-$D707
; data: $D7A2-$D7AD
; data: $D7DD-$D816
; data: $D8B2-$D8CF
; data: $D93F-$D946
; data: $D9FF-$DA33
; data: $DAAF-$DABB
; data: $DCD6-$DD4F
; data: $DF68-$DF7C
; data: $DFCA-$DFCA
; data: $DFE7-$DFFF
;; The names of the Disk Extended Color BASIC, $C000-$DFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu M6809

;; The file's name, eight characters padded with spaces.
DIRNAM = 0

;; A FAT's count of open files on its drive: while any is open, the FAT in RAM is the one that counts, and it is
;; not read from the disk again.
FAT0 = 0

;; The FCB's file type: <INPFIL>, <OUTFIL> or <RANFIL>, or 0 when it is closed.
FCBTYP = 0

;; Prológica's CP 400, from Brazil: Color BASIC 1.1 and Extended BASIC 1.1, and its CP 450 controller's Disk BASIC,
;; from 1.1, with Cp450.asm.
CLONE_CP400 = 1

;; Codimex's CD-6809, from Brazil, as its ROMs of 1984 are: Color BASIC 1.1 and Extended BASIC 1.0. Its
;; controller's Disk BASIC, of 1986, is from 1.0, with Ados.asm.
CLONE_CD6809 = 4

;; Where a FAT's granule bytes start.
FATCON = 6

;; Sequential output files: the print position, for TAB and commas; 0 in a random file.
FCBPOS = 6

;; The file's type: 0 a BASIC program, 1 BASIC data, 2 machine language, 3 an editor's source.
DIRTYP = 11

;; The file's ASCII flag: 0 for a crunched program or binary, $FF for text.
DIRASC = 12

;; Sequential input files: nonzero when a character after a carriage return was read and is kept for next time.
FCBCFL = 16

;; <FCBTYP> for a sequential input file.
INPFIL = 16

;; Sequential input files: nonzero when the file has no data left.
FCBDFL = 23

;; Where an FCB's sector buffer starts.
FCBCON = 25

;; The bytes in a directory entry, eight to a sector.
DIRLEN = 32

;; <FCBTYP> for a sequential output file.
OUTFIL = 32

;; The tracks on a disk, 0 to 34, or 0 to 39 in the CD-6809's. Track 17 holds the directory; the rest hold two granules
;; each.
TRKMAX = 40

;; UF: undefined function
ERR_UF = 50

;; BR: bad record
ERR_BR = 54

;; <FCBTYP> for a random file.
RANFIL = 64

;; AE: file already exists
ERR_AE = 66

;; The granules on a disk: two of nine sectors in each track but the directory's.
GRANMX = 78

;; The bytes in a file allocation table: <FATCON> control bytes, then one byte for each granule.
FATLEN = 84

;; What <PRTFLG> and <ERRTRP> hold when they are on.
FLAG_ON = 85

;; ATN
TK_ATN = 148

;; CVN
TK_CVN = 162

;; SKIPF
TK_SKIPF = 163

;; +
TK_PLUS = 171

;; DEL
TK_DEL = 181

;; RENUM
TK_RENUM = 203

;; DIR
TK_DIR = 206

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
;; `STRINI` keeps X here, and <LETSTR>, <CAT>, `STRARG` and `SUBSTR` keep the string they are working from.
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

;; DLOAD's timeout: `RSIN` waits this many times 65536 samples for a byte.
;;
;; See: `RSIN`
TIMOUT = $E7

;; DRAW's angle, 0 to 3, in quarter turns clockwise.
;;
;; See: `DRAW`, `DRAWBY`
ANGLE = $E8

;; DRAW's scale, 0 to 62, in quarters; 0 is unscaled.
;;
;; See: `DRAW`, `DRAWSCALE`
SCALE = $E9

;; DSKCON's operation: 0 restores the head to track 0, 1 seeks, 2 reads a sector and 3 writes one.
;;
;; <DSKVAR> points programs at this and the five arguments after it.
;; See: <DSKCON>, <DCDRV>, <DCTRK>, <DSEC>, <DCBPT>, <DCSTA>
DCOPC = $EA

;; DSKCON's drive, 0 to 3.
;;
;; See: <DSKCON>, <DCOPC>
DCDRV = $EB

;; DSKCON's track, 0 to 34, or to 39 in the CD-6809's.
;;
;; See: <DSKCON>, <DCOPC>
DCTRK = $EC

;; DSKCON's sector, 1 to 18.
;;
;; See: <DSKCON>, <DCOPC>
DSEC = $ED

;; DSKCON's buffer: where a sector read goes, or a sector written comes from.
;;
;; See: <DSKCON>, <DCOPC>
DCBPT = $EE

;; DSKCON's status: 0 when it worked, or the controller's error bits.
;;
;; Bit 7 is not ready, 6 write protected, 5 a write fault, 4 a seek error or record not found, 3 a CRC error and 2
;; lost data.
;; See: <DSKCON>, <DCOPC>
DCSTA = $F0

;; The file control block the routine at hand is working on.
FCBTMP = $F1

;; <FLAG_ON> while PRT ON sends the screen's text to the printer too.
PRTFLG = $F3

;; The address <MON> shows, which it keeps.
MONADR = $F4

;; <FLAG_ON> when an error should go to a program's own line, in the versions of ADOS that have the command ERROR.
;; Codimex's has <PEEP> in its place, and only clears this.
ERRTRP = $F6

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

;; The addresses in <RVEC3>, <RVEC4>, <RVEC12>, <RVEC18> and <RVEC23>, after each one's JMP.
CHROUT_HOOK = $0168

;; Inherit: <RVEC0>
;; Called by <CONIN>, for console in.
RVEC4 = $016A

;; <RVEC4>'s
CHRIN_HOOK = $016B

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

;; <RVEC12>'s
LINEIN_HOOK = $0183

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

;; <RVEC18>'s
RUN_HOOK = $0195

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

;; <RVEC23>'s
CRUNCH_HOOK = $01A4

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

;; Where <RAM> runs <RAM_COPY>: the end of the cassette buffer, which stays RAM in both map types.
RAMRUN = $02B0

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

;; A sector buffer, which the directory and FAT are read through.
DBUF0 = $0600

;; A second sector buffer, for copying and checking.
DBUF1 = $0700

;; Drive 0's file allocation table, as in RAM: <FATLEN> bytes, as laid out from <FAT0>. In the CD-6809's the next
;; drive's starts one byte on (<DRVFAT>).
FATBL0 = $0800

;; Drive 1's file allocation table, but not in the CD-6809's (<FATBL0>).
FATBL1 = $084A

;; Drive 2's file allocation table, but not in the CD-6809's (<FATBL0>).
FATBL2 = $0894

;; Drive 3's file allocation table, but not in the CD-6809's (<FATBL0>).
FATBL3 = $08DE

;; Where each file control block is: sixteen addresses, for files 1 to 15 and then the system's own, which LOAD,
;; SAVE, MERGE, COPY and the rest use. FILES sets how many there are.
FCBV1 = $0928

;; Where the random file buffer space starts: FILES reserves it, and each random file's record buffer is in it.
RNBFAD = $0948

;; Where the file control blocks start, after the random file buffer space.
FCBADR = $094A

;; The file name being looked for or made: eight characters padded with spaces.
DNAMBF = $094C

;; The file's extension: three characters padded with spaces.
DEXTBF = $0954

;; The file type for a new directory entry, as <DIRTYP>.
DFLTYP = $0957

;; The ASCII flag for a new directory entry, as <DIRASC>.
DASCFL = $0958

;; LOAD's flags: bit 1 runs the program after loading it, and bit 0 keeps the files open when it does.
DRUNFL = $0959

;; The drive a name without one uses, which DRIVE sets.
DEFDRV = $095A

;; The number of user file control blocks, which FILES sets.
FCBACT = $095B

;; Nonzero when a reset must do a NEW and close every file: set while BACKUP or DSKINI has the program's memory.
DRESFL = $095C

;; Nonzero while a load is under way, so an error in it does a NEW.
DLODFL = $095D

;; Nonzero when LOAD merges, for MERGE.
DMRGFL = $095E

;; The USR table, when Disk BASIC moves it here: ten addresses, for USR0 to USR9.
DUSRVC = $095F

;; A directory search's result for the file found: the directory sector it is in.
FNDSEC = $0973

;; Where its entry is, in the sector read into <DBUF0>.
FNDDIR = $0974

;; Its first granule.
FNDGRN = $0976

;; A directory search's result for the first unused entry: the directory sector it is in, or 0 for none.
NEWSEC = $0977

;; Where that entry is, in the sector read into <DBUF0>.
NEWDIR = $0978

;; The free granules a FAT gives up before it is written to the disk.
WFATVL = $097A

;; The record length random files open with.
DFFLEN = $097C

;; The track each drive's head is on, drives 0 to 3.
DR0TRK = $097E

;; Nonzero while a disk read or write waits for the controller's NMI, which then jumps to <DNMIVC>.
NMIFLG = $0982

;; Where the NMI goes when <NMIFLG> is set: the read or write's way out.
DNMIVC = $0983

;; Counts down to turning the drive motors off, at each field sync interrupt.
RDYTMR = $0985

;; What was last written to <DSKREG>.
DRGRAM = $0986

;; Nonzero when each sector written is read back to check it, which VERIFY ON sets.
DVERFL = $0987

;; The tries left on a sector read or write before it fails.
ATTCTR = $0988

;; Where the random file buffer space starts at power on: past the rest of Disk BASIC's RAM.
DFLBUF = $0989

;; Where DOS loads track 34 to and starts it: the boot track of an OS-9 disk.
;;
;; See: <DOS>
DOSBUF = $2600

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

;; Extended BASIC's own routine for <RVEC23>
XCRUNCH = $8304

;; the statement loop's CLOAD: CLOADM when an M follows, else CLOAD
XVEC20_CLOAD = $8311

;; the statement loop's CSAVE: CSAVEM when an M follows, else CSAVE
XVEC20_CSAVE = $8316

;; Inherit: <ExtendedBasic:COMADR>
COMADR = $836C

;; where EDIT's call for a subcommand's key returns to
EDIT_COMMAND_KEY = $8560

;; EDIT's space, which moves the cursor
EDIT_SKIP = $85B3

;; shows the rest of the line that EDIT works on
EDIT_TO_END = $85B4

;; EDIT's D, which deletes
EDIT_CUT = $85C7

;; deletes the character at the cursor
EDIT_CUT_ONE = $85D1

;; EDIT's C, which changes
EDIT_REPLACE = $8613

;; EDIT's subcommands from backspace on
EDIT_REMAINING = $8646

;; moves EDIT's cursor left
EDIT_BACKSPACE = $8650

;; waits for a key for EDIT
EDIT_WAITKEY = $8687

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

;; reads the digits after &H, past their first call of <GETNCH>
HEX_DIGITS = $8821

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

;; HEX$: turns a number into text at <STRBUF>+2
HEX_TEXT = $8BE0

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

;; the carry set when A isn't a digit
IS_DIGIT = $90AA

;; PCLS with no color: clears to the background color
PCLS_BACK = $9542

;; Inherit: <ExtendedBasic:COLOR>
COLOR = $9546

;; Inherit: <ExtendedBasic:TEXTSCREEN>
TEXTSCREEN = $95AC

;; points the display at the 512 bytes that are page A
SHOW_PAGE = $960F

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

;; <CONIN>, past its hook
CONIN_UNHOOKED = $A179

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

;; `PRINTR`
ISOUT = $A2BF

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

;; <LINEIN>, past its hook
LINEIN_UNHOOKED = $A393

;; <LINEIN>, with X and B set for a line that has some characters already
LINEIN_MORE = $A39A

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

;; ?SN ERROR unless the statement has ended
END_STATEMENT = $A5C7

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

;; where <MAINLP>'s call of <LINEIN> returns to
MAINLP_LINE = $AC7F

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

;; <FINDLN>, for the number in D
FINDLN_NUMBER = $AD03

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

;; <CRUNCH>, past its hook
CRUNCH_UNHOOKED = $B824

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

;; prints the B characters at X, which are at least one
PRINT_COUNT = $B9A6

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

DOSBAS = $C000

;; Where a ROM pack in the cartridge port starts.
;;
;; `CARTGO` jumps here when the cartridge's interrupt starts the pack (`FIRQSV`).
;; See: `CARTST`, `CARTGO`
ROMPAK = $C000

;; Starts Disk Extended Color BASIC: Extended BASIC's start-up jumps here, at <DOSBAS>+2, when it finds this ROM.
DKCOLD = $C002

;; Where DSKCON is, for programs to call it through: JSR [DCNVEC].
DCNVEC = $C004

;; Where DSKCON's arguments are: <DCOPC> and the five bytes after it.
DSKVAR = $C006

;; Sets Disk BASIC up at power on, after Extended BASIC: clears its RAM, adds its command tables to <COMVEC> and
;; its routines to the RAM hooks, moves the USR table to <DUSRVC>, takes the NMI and IRQ, makes two files' FCBs,
;; and moves the program up past them and four graphics pages. Then it resets the disk controller, signs on, and
;; enters BASIC.
DKINIT = $C008

DKINIT_CLEAR = $C00B

DKINIT_HOOK = $C037

DKINIT_USR = $C057

DKINIT_EVEN = $C0B3

DKINIT_PAGES = $C0B3

;; Disk BASIC's warm start, where <RSTVEC> points, in the CD-6809's by way of ADOS's own: resets the disk controller,
;; clears up after a command that was stopped (<DRESET>), and warm starts Extended BASIC.
DKWMST = $C0D4

;; Resets the disk controller: turns the motors off and stops any command it is running.
FDCINIT = $C0DD

;; Disk BASIC's command tables, which <DKINIT> copies into <COMVEC>'s third ten bytes.
DCOMVEC = $C0F6

;; The RAM hooks Disk BASIC takes, from <RVEC0> to <RVEC18>, which <DKINIT> fills with JMPs to these.
DVECTAB = $C100

;; The sign-on message, ended by a zero.
DSIGNON = $C126

CLEAR_RAM = $C170

;; What <ADOS_SEEK> takes from a command for each drive, for a step rate faster than 30 ms: 1 for 20, 2 for 12 and 3
;; for 6. All four are 0.
ADOS_STEP = $C17B

;; The commands' reserved words, in token order from <TK_DIR>.
DCOMWRD = $C17F

;; The functions' reserved words, in token order from <TK_CVN>.
DFUNWRD = $C201

;; The functions' routines, in token order from <TK_CVN>. AS is part of FIELD, so as a function it is ?SN ERROR.
DFUNDSP = $C214

;; Runs a Disk BASIC command, or passes a token past them on to a user's table.
;;
;; In:   A = the token
DCOMMAND = $C220

DCOMMAND_USER = $C22D

;; Runs a Disk BASIC function, or passes a token past them on to a user's table. Each takes one argument in
;; parentheses, which is evaluated first.
;;
;; In:   B = twice the token's second byte, less $80
DFUNCTION = $C236

DFUNCTION_OURS = $C23E

;; The error hook: closes the files, and shows Disk BASIC's errors, which the other BASICs' tables do not have.
;;
;; In:   B = the error's code
DVEC17 = $C24D

;; Disk BASIC's errors' two-letter names, from <ERR_BR>.
DERRTAB = $C278

;; The extension a BASIC program is saved with.
BASEXT = $C28E

;; The extension a name without one gets: none, which matches any.
DEFEXT = $C291

;; The extension a data file is opened with.
DATEXT = $C294

;; The extension a machine language file is saved with.
BINEXT = $C297

;; The hook CLS and Extended BASIC's GET and PUT call: runs GET # and PUT #, for a random file's records, when GET
;; or PUT is followed by #. Otherwise it returns, to go on as before.
;;
;; In:   A = the character after GET or PUT
DVEC22 = $C29A

DVEC22_DONE = $C2A7

;; Runs GET #file[,record] and PUT #file[,record]: copies a record of a random file from the disk into its record
;; buffer, or from the buffer to the disk. Without a record number, the record after the last one is used.
;;
;; The record is found through the sectors it spans: each sector is read into the FCB's buffer, and for PUT the
;; record's part copied in, the sector written back, and the file grown by a granule when the record is past its
;; end. A record of exactly one sector goes straight between the disk and the record buffer.
;;
;; In:   VD8 = 0 for GET, nonzero for PUT
;; Errors: ?BR ERROR for a record past 612 sectors, or for record 0, which 1.0 lets through when records have one or
;;       two bytes, ?IE ERROR to GET past the end of the file
DGETPUT = $C2A9

DGETPUT_RECNUM = $C2CC

DGETPUT_CURRENT = $C2D0

DGETPUT_SECTOR = $C2E8

;; Raises ?BR ERROR: a bad record number.
BRERR = $C2ED

DGETPUT_CHECK = $C2F2

DGETPUT_FIND = $C306

DGETPUT_GRANULE = $C320

DGETPUT_IE = $C334

IEERR = $C334

;; Reads or writes the sector an FCB is at, through its buffer.
;;
;; In:   B = DSKCON's operation, 2 to read or 3 to write; U = the FCB
FCBIO = $C339

;; Reads or writes the sector an FCB is at, through the buffer at X.
;;
;; In:   B = DSKCON's operation, 2 to read or 3 to write; U = the FCB; X = the buffer
FCBIO_BUFFER = $C33C

DGETPUT_GROW = $C348

DGETPUT_FOUND = $C35D

DGETPUT_EMPTY = $C38F

DGETPUT_READ = $C394

DGETPUT_WHOLE = $C3A7

DGETPUT_PART = $C3AA

DGETPUT_MOVE = $C3B1

DGETPUT_LAST = $C3E0

DGETPUT_COPY = $C3E5

DGETPUT_FITS = $C3FC

DGETPUT_XFER = $C404

DGETPUT_GET = $C40A

DGETPUT_NEXT = $C419

;; The OPEN hook: runs OPEN mode,#file,name[,length] for a disk file, a file number from 1. Other devices go on to
;; Color BASIC's OPEN.
;;
;; The mode is I for sequential input, O for sequential output, and R or D for a random file, whose records are
;; the length given, or 256 bytes. A name without an extension gets DAT.
DVEC0 = $C426

DVEC0_LENGTH = $C45C

;; Opens a disk file, its name and extension in <DNAMBF> and its type and ASCII flag in <DFLTYP> and <DASCFL>.
;;
;; An input file must exist; an output file replaces one that does; a random file is made when it does not
;; exist, and gets <DFFLEN>-byte records.
;;
;; In:   A = the mode, I, O, R or D; B = the file number; DCDRV = the drive
;; Errors: ?AO ERROR when the file number is open, ?NE ERROR for an input file not found, ?FM ERROR for another
;; mode, ?OB ERROR when the random file buffer space is full, ?DF ERROR when the directory is
DOPEN = $C468

DOPEN_DONE = $C496

DOPEN_OUTPUT = $C4A2

DOPEN_NEW = $C4BC

DOPEN_RANDOM = $C4C2

DOPEN_DIRECT = $C4CC

;; Raises ?OB ERROR: no room for the record buffer.
OBERR = $C4DE

DOPEN_ROOM = $C4E3

DOPEN_EXISTS = $C4EC

DOPEN_FCB = $C4EC

;; Sets up an FCB for a file found in the directory: as <FCBINIT> does, and the bytes its last sector uses.
;;
;; In:   FCBTMP = the FCB; FNDDIR = its directory entry
;; Out:  X = the FCB
FCBINPUT = $C500

;; Sets up an FCB for the file the directory search found: clears its control bytes, then sets its drive, its
;; first and current granules, and its directory entry's number.
;;
;; In:   FCBTMP = the FCB; DCDRV = the drive; FNDSEC, FNDDIR and FNDGRN = the file's entry
;; Out:  X = the FCB
FCBINIT = $C50B

FCBINIT_CLEAR = $C50F

;; Makes a directory entry for a new file in the first unused one: names it from <DNAMBF>, sets its type and ASCII
;; flag, gives it a free granule, and writes the sector back. Then counts the change to the FAT, as <FATCHG> does.
;;
;; Out:  FNDSEC = the new file's directory sector; FNDDIR = its entry; FNDGRN = its first granule
;; Errors: ?DF ERROR when the directory has no unused entry
NEWFILE = $C53A

NEWFILE_CLEAR = $C559

;; Counts a change to the drive's FAT, and writes the FAT to the disk once <WFATVL> changes have built up.
;;
;; In:   DCDRV = the drive
FATCHG = $C57C

FATCHG_DONE = $C58D

;; The console in hook: reads a character from a disk file, when the device is one.
;;
;; Out:  A = the character; CINBFL = nonzero when the file has none left
DVEC4 = $C58F

;; Reads a character from the open disk file <DEVNUM>: from a random file's record buffer, or from a sequential
;; file's sector buffer, reading the file's next sector when it is used up.
;;
;; Out:  A = the character; CINBFL = nonzero when the file has none left
DCONIN = $C597

DCONIN_SEQ = $C5BF

DCONIN_LEFT = $C5CC

DCONIN_EMPTY = $C5D1

DCONIN_CHAR = $C5D5

DCONIN_REFILL = $C5E4

;; Reads a sequential input file's next sector into its FCB's buffer, following the file's granules in the FAT,
;; and sets the characters the buffer holds: 256, or what the file's last sector uses, setting <FCBDFL> after it.
;;
;; In:   X = the FCB; DCDRV = its drive
;; Errors: ?FS ERROR when the FAT says a granule uses more than nine sectors
FCBREAD = $C5FA

FCBREAD_NEXT = $C5FC

FCBREAD_SECTOR = $C604

FCBREAD_LAST = $C620

;; Raises ?FS ERROR: a bad file structure.
FSERR = $C626

FCBREAD_LEFT = $C62B

FCBREAD_READ = $C631

FCBREAD_END = $C650

FCBREAD_COUNT = $C654

FCBREAD_DONE = $C657

;; Counts a record or sector more in an FCB.
;;
;; In:   X = the FCB
NEXTREC = $C658

;; Searches the directory for the file named in <DNAMBF>, and notes the first unused entry on the way.
;;
;; In:   DCDRV = the drive
;; Out:  FNDSEC = the sector of the file's entry, or 0 when it is not there; FNDDIR and FNDGRN = where its
;;       entry is in DBUF0 and its first granule; NEWSEC and NEWDIR = the first unused entry, or NEWSEC 0
;;       when there is none
DIRSRCH = $C65F

DIRSRCH_SECTOR = $C66E

DIRSRCH_ENTRY = $C678

DIRSRCH_NAME = $C683

DIRSRCH_CHAR = $C686

DIRSRCH_NEXT = $C69A

DIRSRCH_USED = $C6A9

DIRSRCH_FREE = $C6AC

;; The hooks Disk BASIC leaves doing nothing: <RVEC16>, and <RVEC12>, but in the CD-6809's only after DISABLE.
DVEC12 = $C6B7

;; Raises ?NE ERROR unless the directory search found the file.
FILECHK = $C6B8

;; Runs KILL "name": deletes a file, freeing its granules.
;;
;; Errors: ?NE ERROR when it does not exist, ?AO ERROR when it is open
KILL = $C6C2

KILL_NAMED = $C6C8

;; Deletes the file the directory search found: marks its entry killed, frees its granules in the FAT, and writes
;; the FAT.
;;
;; Errors: ?AO ERROR when it is open
KILLFILE = $C6CF

KILLFILE_FREE = $C6E2

;; Writes the drive's FAT to sector 2 of the directory track, through <DBUF0>: its granules' bytes, and zeros to
;; the sector's end. Its six control bytes stay in RAM.
;;
;; In:   DCDRV = the drive
FATWRITE = $C6F1

FATWRITE_CLEAR = $C70C

;; Finds the FCB of the file <DEVNUM>.
;;
;; Out:  X = the FCB; the flags from its file type, so Z when it is closed
DEVFCB = $C714

;; Finds the FCB of a file.
;;
;; In:   B = the file number
;; Out:  X = the FCB; the flags from its file type, so Z when it is closed
FILEFCB = $C719

;; Finds the FAT in RAM for the drive <DCDRV>.
;;
;; Out:  X = the FAT
DRVFAT = $C725

;; Sets DSKCON's track and sector to where an FCB is: its granule's track, skipping the directory's, and the
;; sector in it.
;;
;; In:   X = the FCB
FCBTS = $C733

FCBTS_GRANULE = $C73E

;; Multiplies D by nine: sectors in that many granules.
;;
;; In:   D = the number
;; Out:  D = nine times it
MUL9 = $C749

;; Divides a count of sectors by nine: the whole granules in them, 0 to 67. It divides by 90, then multiplies by
;; ten and works back, which is quicker.
;;
;; In:   D = the sectors
;; Out:  D = the granules
SECGRAN = $C754

SECGRAN_90 = $C756

SECGRAN_FIX = $C766

SECGRAN_DONE = $C76C

;; Reads the drive's FAT into RAM, unless a file is open on it, when the one in RAM is newer.
;;
;; In:   DCDRV = the drive
FATLOAD = $C76D

;; Takes the free granule nearest a granule, looking a track up and down in turn from its track, and marks it the
;; last of a file, using no sectors yet.
;;
;; In:   B = the granule to look from; DCDRV = the drive
;; Out:  A = the granule
;; Errors: ?DF ERROR when no granule is free
FREEGRAN = $C78F

FREEGRAN_TRY = $C798

FREEGRAN_TURN = $C7B6

FREEGRAN_NEXT = $C7B8

FREEGRAN_UP = $C7BC

;; Raises ?DF ERROR: the disk is full.
DFERR = $C7C8

FREEGRAN_FOUND = $C7CD

FREEGRAN_DONE = $C7D6

;; Checks that the file the directory search found is not open, or is open only as the same type: an FCB is the
;; file's when its drive and first granule are.
;;
;; In:   A = the file type it is being opened as, or $FF to allow none
;; Errors: ?AO ERROR when it is open otherwise
OPENCHK = $C7D7

OPENCHK_FILE = $C7DD

OPENCHK_NEXT = $C7F9

;; Reads #file and finds its FCB, which must be a random file's.
;;
;; Out:  X = the FCB
;; Errors: ?FC ERROR for a device that is not a disk file, ?NO ERROR when it is not open, ?FM ERROR when it is
;; not random
RANFCB = $C7FE

RANFCB_FM = $C815

;; The input device check hook: a disk file must be open for input, or random.
;;
;; Errors: ?NO ERROR when it is not open, ?FM ERROR when it is open for output
DVEC5 = $C818

;; The output device check hook: a disk file must be open for output, or random.
;;
;; In 1.1, INPUT # from a random file, through <DVEC5>, also reads INPUT's prompt here, and goes on at
;; <INPDEV_LINE>, past INPUT's own reading of it.
;;
;; Errors: ?NO ERROR when it is not open, ?FM ERROR when it is open for input
DVEC6 = $C81B

DVEC6_RANDOM = $C836

;; The device number check hook: a file number up to <FCBACT> is a disk file.
;;
;; In:   B = the device number
;; Errors: ?DN ERROR past <FCBACT>
DVEC1 = $C838

;; The print parameters hook: a disk file has 16-column comma fields, a line of 256, and its FCB's print position.
DVEC2 = $C843

;; The BREAK check hook: a disk file is not checked for BREAK.
DVEC11 = $C859

DVEC11_DONE = $C85F

;; The EOF hook: EOF(file) for a disk file is -1 once a sequential input file has no characters left, else 0.
;;
;; Errors: ?FM ERROR for a random file
DVEC14 = $C860

DVEC14_DONE = $C884

;; Reads a file name from the program, with no default extension.
GETFNAM = $C887

;; Reads a file name from the program, as a string: [drive:]name[.ext][:drive], where the drive is 0 to 3 and /
;; may stand for the point. The name goes into <DNAMBF> and the extension into <DEXTBF>, both padded with spaces.
;;
;; In:   X = the extension to use when the name has none
;; Out:  DCDRV = the drive, or DEFDRV when the name has none
;; Errors: ?FN ERROR for a bad name
GETFNAM_DEF = $C88A

GETFNAM_BLANK = $C897

GETFNAM_PARSE = $C8BC

GETFNAM_CHAR = $C8C0

GETFNAM_CHECK = $C8C5

;; Raises ?FN ERROR: a bad file name.
FNERR = $C8CA

GETFNAM_NAME = $C8CF

GETFNAM_DRIVE = $C8E6

GETFNAM_DONE = $C8ED

GETFNAM_DRVNUM = $C8EF

GETFNAM_EXTN = $C902

GETFNAM_PAD = $C909

GETFNAM_EXTCHAR = $C910

GETFNAM_STORE = $C922

GETFNAM_OK = $C931

;; Runs SAVE "name"[,A]: saves the program, as a BASIC file with extension BAS: crunched, or with A as text, as
;; LIST shows it. SAVEM saves memory instead.
SAVE = $C932

;; Opens the system's FCB for output, as the file after the user's.
SYSOUT = $C956

;; Opens the system's FCB for input, as the file after the user's.
SYSIN = $C959

SAVE_BINARY = $C964

SAVE_BYTE = $C979

;; Reads a BASIC program's file name: as <GETFNAM_DEF> does, with BAS when it has no extension.
BASNAM = $C985

;; Runs MERGE "name"[,R]: merges a program saved as text into the one in memory, as if its lines were typed. With
;; R it then runs.
;;
;; Errors: ?FM ERROR for a crunched program
MERGE = $C98B

;; The RUN hook: RUN "name"[,R] loads a program and runs it.
;;
;; In:   A = the character after RUN
DVEC18 = $C990

;; Runs LOAD "name"[,R]: loads a BASIC program, crunched or as text, in place of the one in memory. With R it then
;; runs, keeping the files open. LOADM loads memory instead.
;;
;; Errors: ?FM ERROR for a file that is not a BASIC program; ?OM ERROR for a program too big
LOAD = $C99A

LOAD_NOMERGE = $C9A1

LOAD_FILE = $C9A2

LOAD_OPEN = $C9BE

LOAD_TEXT = $C9CD

LOAD_CRUNCHED = $C9D0

LOAD_BYTE = $C9F6

LOAD_END = $CA01

LOAD_ZERO = $CA08

LOAD_ENDS = $CA0F

LOAD_CLEAR = $CA11

LOAD_DONE = $CA18

LOAD_KEEP = $CA2C

;; The hook for the end of a program loaded as text: finishes as a crunched LOAD does, when it came from a disk
;; file.
DVEC13 = $CA36

;; The close all files hook: closes every disk file, the system's too.
DVEC7 = $CA3B

DVEC7_FILE = $CA3F

DVEC7_DONE = $CA4A

;; The close one file hook: closes <DEVNUM>, when it is a disk file.
DVEC8 = $CA4B

;; Closes the disk file <DEVNUM>, and sets the device back to the screen.
DCLOSE = $CA53

;; Closes a file. An output file's last sector and its count go to the disk; a random file's record buffer is
;; freed, its strings in FIELD let go and the buffers above moved down; the FAT is written when it has changed;
;; and the directory entry gets the bytes the last sector uses.
;;
;; In:   X = the FCB
DCLOSE_FCB = $CA58

DCLOSE_RANDOM = $CA80

DCLOSE_VAR = $CA8E

DCLOSE_VAR_NEXT = $CA9B

DCLOSE_ARRAY_NEXT = $CA9F

DCLOSE_ARRAY = $CAA1

DCLOSE_ELEMENT = $CAB8

DCLOSE_STRING = $CAC3

DCLOSE_STRING_DONE = $CAD8

DCLOSE_STRING_CLEAR = $CAD9

DCLOSE_BUFFERS = $CAE0

DCLOSE_SHIFT = $CAE2

DCLOSE_FREED = $CAEE

DCLOSE_FAT = $CAF1

DCLOSE_INPUT = $CAF1

DCLOSE_LAST = $CAFD

DCLOSE_WRITE = $CB0D

DCLOSE_DIR = $CB17

;; Writes a sector, as DSKCON's other arguments say.
WRITESEC = $CB43

;; Reads or writes a sector, as DSKCON's other arguments say.
;;
;; In:   B = DSKCON's operation
DOSEC = $CB45

;; The console out hook: writes a character to a disk file, when the device is one.
;;
;; In:   A = the character
DVEC3 = $CB4A

;; Writes a character to the open disk file <DEVNUM>: into a random file's record buffer, or into a sequential
;; output file's sector buffer, writing the sector and taking the next, and a new granule when one is used up,
;; once it is full. A carriage return sets the print position back to 0, and other control characters do not
;; move it. An input file is not written.
;;
;; In:   A = the character
;; Errors: ?ER ERROR past the end of a random file's record
DCONOUT = $CB52

DCONOUT_PRINT = $CB68

DCONOUT_RANDOM = $CB6E

DCONOUT_SEQ = $CB8C

DCONOUT_DONE = $CB98

DCONOUT_FULL = $CB9A

DCONOUT_LAST = $CBC4

;; Runs DIR [drive]: lists the files in the directory, each with its extension, its type (0 a BASIC program, 1
;; BASIC data, 2 machine language, 3 an editor's source), B for binary or A for ASCII, and the granules it uses.
DIR = $CBCF

DIR_SECTOR = $CBE1

DIR_ENTRY = $CBEB

DIR_TYPE = $CC11

DIR_LISTED = $CC2C

DIR_NEXT = $CC2E

DIR_DONE = $CC3D

;; Prints A, then a space.
OUTCHSP = $CC3E

;; Prints a space.
OUTSP = $CC41

;; Counts the granules of a file, following them in the FAT.
;;
;; In:   B = its first granule; DCDRV = the drive
;; Out:  A = the granules; B = the last one's byte, $C0 and the sectors it uses
;; Errors: ?FS ERROR when the chain runs past <GRANMX> granules
GRANCNT = $CC44

GRANCNT_NEXT = $CC4A

;; The INPUT hook: reads the next item from a disk file into <LINBUF>, for INPUT to read as it would a line typed.
;;
;; A string item ends at a comma, or a quoted one at its closing quote; a number at a space or a comma; and either
;; at a carriage return, a carriage return and line feed counting as one. A carriage return after a line feed is
;; kept, as part of the item.
;;
;; Out:  X = LINBUF; the item at X+1, ended by a zero
;; Errors: ?IE ERROR past the end of a sequential file, ?ER ERROR past the end of a random file's record
DVEC10 = $CC5B

DVEC10_SPACE = $CC71

DVEC10_CHAR = $CC85

DVEC10_TEST = $CC9A

DVEC10_STORE = $CCA7

DVEC10_NEXT = $CCB4

DVEC10_END = $CCB8

DVEC10_DONE = $CCBD

DVEC10_SEP = $CCBE

DVEC10_SKIP = $CCC6

DVEC10_CR = $CCD2

DVEC10_LF = $CCD6

DVEC10_BACK = $CCDE

;; Reads a character from the disk file <DEVNUM>, which must have one.
;;
;; Out:  A = the character
;; Errors: ?IE ERROR past the end of a sequential file, ?ER ERROR past the end of a random file's record
DGETCH = $CCE2

;; Raises ?ER ERROR: past the end of a random file's record.
ERERR = $CCF1

;; Reads a character from the device <DEVNUM>.
;;
;; Out:  A = the character; Z clear when there was none
INFILE = $CCF6

INFILE_DONE = $CCFB

;; Puts back the character just read from the disk file <DEVNUM>: a random file's record goes back a character;
;; a sequential file keeps it for next time.
;;
;; In:   A = the character
UNREAD = $CCFC

UNREAD_SEQ = $CD12

;; Runs the CVN function: the number a five-byte string from MKN$ holds.
;;
;; Errors: ?FC ERROR for a string shorter than five
CVN = $CD1A

;; Runs the MKN$ function: a number as a five-byte string, for a random file's record.
MKN = $CD28

;; Runs the LOC function: a random file's record number, or the sectors a sequential file has read or written.
LOC = $CD36

;; Returns D as a function's result: from 0 to 65535, but in 1.0 from -32768 to 32767.
;;
;; In:   D = the result
GIVD = $CD3A

;; Reads a function's file number, which must be an open disk file, without changing the device.
;;
;; Out:  X = its FCB
;; Errors: ?FC ERROR for a device that is not a disk file, ?NO ERROR when the file is not open
FILARG = $CD3D

;; Runs the LOF function: the records in a random file, or the sectors in a sequential one.
LOF = $CD5B

LOF_BYTES = $CD8C

LOF_FULL = $CD96

;; Runs the FREE function: the free granules on a drive.
;;
;; Errors: ?DN ERROR for a drive past 3
FREE = $CDC0

FREE_DRIVE = $CDCE

FREE_COUNT = $CDDA

FREE_NEXT = $CDE1

;; Runs DRIVE n: sets the drive a file name without one uses.
;;
;; Errors: ?DN ERROR for a drive past 3
DRIVE = $CDE9

;; The expression hook: when LET's expression is a string variable FIELD put in a random file's buffer, LET goes on
;; at <DLET>, which copies the string into string space rather than share the buffer.
DVEC15 = $CDF6

DVEC15_EB = $CE0D

;; LET past its expression, for Disk BASIC: a string whose text is in the random file buffers is copied.
DLET = $CE10

DLET_STRING = $CE2B

;; Runs Extended BASIC's commands, with Disk BASIC's changes: DLOAD closes the files first, and PMODE starts the
;; graphics pages after Disk BASIC's RAM.
;;
;; In:   A = the token
DXCVEC = $CE2E

DXCVEC_DLOAD = $CE4E

;; Runs Extended BASIC's functions, with Disk BASIC's change: POS(file) of a random file is where PRINT puts the
;; next character in the record.
;;
;; In:   B = twice the token's second byte, less $80
DXIVEC = $CE56

DXIVEC_POS = $CE80

;; Runs SAVEM "name",start,end,exec: saves memory from start to end as a machine language file, with extension BIN,
;; to load at start and run at exec.
;;
;; The file is blocks of a 0, a length and an address, then the bytes, and ends with $FF, two zeros and the exec
;; address, as LOADM reads it.
;;
;; Errors: ?FC ERROR when end is below start
SAVEM = $CE8C

SAVEM_BYTE = $CEBF

;; Writes D to the file <DEVNUM>, high byte first.
OUTD = $CED7

;; Writes A to the file <DEVNUM>, then swaps A and B.
OUTAB = $CED9

;; Reads a machine language file's name: as <GETFNAM_DEF> does, with BIN when it has no extension.
BINNAM = $CEDF

;; Runs LOADM "name"[,offset]: loads a machine language file SAVEM saved, each block at its address plus the
;; offset, and sets EXEC's address.
;;
;; Errors: ?FM ERROR for another kind of file, ?IO ERROR when a byte does not store, as in ROM
LOADM = $CEE5

LOADM_OFFSET = $CF02

LOADM_BLOCK = $CF07

LOADM_BYTE = $CF1E

LOADM_STORE = $CF28

LOADM_NEXT = $CF31

;; Reads a word from the disk file <DEVNUM>, high byte first.
;;
;; Out:  D = the word
INWORD = $CF37

INWORD_BYTE = $CF39

;; Runs RENAME "old" TO "new": renames a file, on the same drive.
;;
;; Errors: ?FC ERROR for two drives, ?NE ERROR when the file does not exist, ?AE ERROR when the new name does,
;;       where ADOS asks whether to replace that file
RENAME = $CF3F

RENAME_OLD = $CF45

RENAME_AGAIN = $CF5B

RENAME_TO = $CF75

RENAME_NAME = $CF7A

;; Raises ?AE ERROR when the file named in <DNAMBF> exists, or in ADOS asks whether to replace it.
NEWNAME = $CF7D

;; Runs WRITE [#file,]items: prints the items separated by commas, strings in quotes, then a carriage return. To
;; the cassette, the items are separated by carriage returns, without quotes.
WRITE = $CF8A

WRITE_DONE = $CF92

WRITE_ITEMS = $CF93

WRITE_COMMA = $CFA3

WRITE_ITEM = $CFA6

WRITE_NEXT = $CFB6

WRITE_SEP = $CFC7

WRITE_STRING = $CFCB

WRITE_QUOTE = $CFD4

WRITE_OUT = $CFDD

;; Runs FIELD #file,length AS variable[,length AS variable...]: makes each string variable a length of the random
;; file's record buffer, one after the other, so GET fills them and PUT writes them.
;;
;; Errors: ?FO ERROR when the fields pass the record's length, ?TM ERROR for a numeric variable
FIELD = $CFE0

FIELD_NEXT = $CFE7

FIELD_ITEM = $CFED

;; Raises ?FO ERROR: a field overflow.
FOERR = $CFFE

FIELD_FITS = $D003

;; Runs RSET field=string: puts the string into a FIELD variable on the right, padded with spaces on the left. A
;; string longer than the field is cut on the right, as LSET does.
RSET = $D025

;; Runs LSET field=string: puts the string into a FIELD variable on the left, padded with spaces on the right, or
;; cut on the right when it is longer.
;;
;; Errors: ?SE ERROR for a variable not in a random file's buffer
LSET = $D026

;; Raises ?SE ERROR: set to a string that is not a field.
SEERR = $D03D

LSET_FIELD = $D042

LSET_BLANK = $D056

LSET_MOVE = $D067

LSET_COPY = $D07B

LSET_DONE = $D07E

;; Runs FILES [files][,bytes]: sets how many files can be open, 0 to 15, and how many bytes the random file buffers
;; have, which start as 2 and 256. It closes every file, makes the FCBs, and moves the graphics pages and the
;; program up or down to fit.
;;
;; Errors: ?FC ERROR for more than 15 files, ?OM ERROR when there is no room
FILES = $D080

FILES_SIZE = $D0A5

FILES_CLOSE = $D0B0

FILES_FCB = $D0C0

FILES_EVEN = $D0CA

FILES_PAGE = $D0CF

FILES_MOVE = $D102

FILES_UP = $D10B

FILES_OM = $D11B

FILES_DOWN = $D11E

FILES_DOWN_BYTE = $D125

FILES_FCBS = $D12E

FILES_FCB_NEXT = $D135

;; Runs UNLOAD [drive]: closes the files open on a drive.
UNLOAD = $D146

UNLOAD_FILE = $D149

UNLOAD_NEXT = $D15C

;; Reads a drive number from the program, or takes <DEFDRV> when the statement has ended.
;;
;; Out:  B = the drive; DCDRV = the drive
;; Errors: ?DN ERROR for a drive past 3
GETDRV = $D162

;; Reads a drive number from the program.
;;
;; Out:  B = the drive; DCDRV = the drive
;; Errors: ?DN ERROR for a drive past 3
GETDRV_NUM = $D169

GETDRV_SET = $D172

;; Runs BACKUP drive [TO drive]: copies a whole disk, track by track, through as much free memory as there is, with
;; the stack moved into <DBUF0>. With one drive, or the same drive twice, it asks for the disks to be swapped.
;;
;; The program is erased once it is done, since its memory held the tracks.
;;
;; Errors: ?DN ERROR without a drive, ?OM ERROR for less than a track's room
BACKUP = $D175

BACKUP_TO = $D18E

BACKUP_ROOM = $D19F

BACKUP_PASS = $D1B7

BACKUP_COUNT = $D1B8

BACKUP_MOVE = $D1C1

BACKUP_DONE = $D1E0

;; Clears up after something that took Disk BASIC's memory or failed while loading: when <DRESFL> is set, closes
;; every FCB without writing and erases the program; when <DLODFL> is, erases the program.
DRESET = $D1E5

DRESET_FCB = $D1F0

DRESET_LOAD = $D202

DRESET_DONE = $D20D

;; Reads <TMPLOC> tracks into memory from <DFLBUF>, from the track the stack's caller is at.
;;
;; In:   B = the drive
READTRKS = $D20F

;; Writes <TMPLOC> tracks from memory at <DFLBUF>, to the track the stack's caller is at.
;;
;; In:   B = the drive
WRITETRKS = $D212

TRKS_TRACK = $D221

TRKS_SECTOR = $D223

;; With the same drive as source and destination, turns the motors off and asks for the next disk, with a beep, and
;; waits for ENTER.
;;
;; In:   A = 0 for the source disk, $FF for the destination
SWAPDSK = $D235

;; As <SWAPDSK> does, the flags saying whether the drives differ: Z set when they are the same.
SWAPDSK_SAME = $D239

SWAPDSK_SHOW = $D257

SWAPDSK_WAIT = $D26A

SWAPDSK_DONE = $D271

;; The disk swap's messages: which disk, then the rest.
SRCMSG = $D272

DSTMSG = $D27F

SRCMSG_END = $D27F

DSKMSG = $D291

DSTMSG_END = $D291

DSKMSG_END = $D2AC

;; Pushes the file name, extension and drive onto the stack, under the return address, for COPY.
PUSHNAM = $D2AC

PUSHNAM_BYTE = $D2B3

;; Sets the drive, name and extension from a copy <PUSHNAM> made.
;;
;; In:   X = the copy
POPNAM = $D2C0

;; Runs COPY "from" [TO "to"]: copies a file, through as much free memory as there is, a part at a time. With no
;; destination, or the same drive twice, it asks for the disks to be swapped.
;;
;; Errors: ?NE ERROR when the file does not exist, ?OM ERROR for no room
COPY = $D2CC

COPY_TO = $D2D7

COPY_NAMES = $D2E1

COPY_ROOM = $D2EE

COPY_PASS = $D330

COPY_COUNT = $D335

COPY_MOVE = $D33E

COPY_FREE = $D360

COPY_FREE_NEXT = $D367

COPY_FITS = $D36F

COPY_PUT = $D371

COPY_DONE = $D384

COPY_SWAP = $D388

;; Writes the sectors in memory to the destination, as records of a random file.
COPY_WRITE = $D38E

;; Reads the next sectors from the source into memory, as records of a random file.
COPY_READ = $D394

COPY_SECTORS = $D398

COPY_RECORD = $D3CC

COPY_SECTOR = $D3D6

COPY_CLOSE = $D3E6

COPY_LAST = $D3FC

;; Runs DSKI$ drive,track,sector,string1,string2: reads a sector, its first 128 bytes into string1 and the rest into
;; string2.
;;
;; Errors: ?FC ERROR for a bad drive, track or sector, ?TM ERROR for a numeric variable
DSKI = $D3FF

DSKI_STRING = $D41A

DSK_MOVE = $D42B

DSKI_VAR = $D42E

DSK_CKSTR = $D436

;; Reads DSKI$ and DSKO$'s drive, track and sector into DSKCON's arguments.
;;
;; Errors: ?FC ERROR for a drive past 3, a track past the last of <TRKMAX>, or a sector not from 1 to 18
DSKARGS = $D439

DSKARGS_FC = $D45C

DSKO_EXPR = $D45F

;; Calls a routine, keeping DSKCON's drive, track and sector, which evaluating can change.
;;
;; In:   X = the routine
DSKKEEP = $D465

;; Runs DSKO$ drive,track,sector,string1,string2: writes a sector, string1 in its first 128 bytes and string2 in
;; the rest, padded with zeros.
;;
;; Errors: ?FC ERROR for a bad drive, track or sector, ?TM ERROR for a number
DSKO = $D474

DSKO_CLEAR = $D489

;; Reads or writes a sector through <DBUF0>.
;;
;; In:   B = DSKCON's operation
DSKSEC = $D4A1

;; Runs DSKINI drive[,skip]: formats a disk, <TRKMAX> tracks of 18 sectors of 256 bytes, its sectors laid out skip
;; apart (4 if not given, up to 16) for speed, then reads every sector back. Each track is built in memory and written
;; whole, the CPU halted between bytes until the controller's NMI ends it.
;;
;; The program is erased once it is done, since its memory held the track.
;;
;; Errors: ?DN ERROR without a drive, ?FC ERROR for a skip past 16, ?OM ERROR for no room, ?IO ERROR or ?WP ERROR
DSKINI = $D4AB

DSKINI_SKIP = $D4C4

DSKINI_CLEAR = $D4CB

DSKINI_NEXT = $D4D3

DSKINI_TRY = $D4D5

DSKINI_WRAP = $D4D6

DSKINI_SET = $D4E0

DSKINI_TRACK = $D519

DSKINI_STEP = $D525

DSKINI_WRITE = $D533

DSKINI_BYTE = $D55C

DSKINI_WRITTEN = $D562

DSKINI_VERIFY = $D582

DSKINI_SECTOR = $D585

DSKINI_ERROR = $D59B

;; Builds a track's image at <DFLBUF> for DSKINI, from <FMTTAB>: a gap, then each sector's ID and data fields, in
;; the order <DBUF1> holds, then a gap to the end.
;;
;; In:   DCTRK = the track
FMTTRK = $D5A4

FMTTRK_SECTOR = $D5AD

;; Stores A copies of B at X, or 256 when A is 0.
FILLX = $D5D5

;; Stores B of <FMTTAB>'s runs at X.
;;
;; In:   U = the next run
FMTFILL = $D5DB

;; A sector's fields for DSKINI, as runs of a count and a byte, much as IBM's System 34 format lays out a 256-byte
;; sector in double density, with short gaps and $FF in the data.
FMTTAB = $D5E7

;; Reads or writes a sector through DSKCON, as its arguments say, trying it five times before an error. With
;; VERIFY ON, a sector written is read back into <DBUF1> and compared, and written again when it differs.
;;
;; Errors: ?IO ERROR when the sector cannot be read or written, ?WP ERROR when the disk is write protected,
;; ?VF ERROR when a write still differs after five tries
DSKIO = $D5FF

DSKIO_TRY = $D608

;; Raises the error DSKCON's status says: ?WP ERROR for a write protected disk, else ?IO ERROR.
DSKERR = $D60E

;; Raises ?IO ERROR.
DIOERR = $D616

DSKERR_RAISE = $D618

DSKIO_VERIFY = $D61B

DSKIO_COMPARE = $D644

DSKIO_DONE = $D64F

DSKIO_RETRY = $D650

;; Runs VERIFY ON and VERIFY OFF: whether each sector written is read back and compared.
VERIFY = $D65B

VERIFY_SET = $D667

;; Runs an operation on the disk controller, as <DCOPC> and the arguments after it say: selects the drive, turns
;; its motor on, waiting for it when it was off, and runs the operation, trying it five times, the head restored to
;; track 0 between tries. The motors turn off two seconds later, at <DIRQSV>. Programs call it through <DCNVEC>.
;;
;; Out:  DCSTA = 0 when it worked, or the controller's error bits
DSKCON = $D66C

DSKCON_TRY = $D672

DSKCON_SELECT = $D68B

DSKCON_READY = $D69F

DSKCON_CHECK = $D6AD

DSKCON_DONE = $D6BE

;; DSKCON's operation 0: restores the drive's head to track 0.
;;
;; Out:  DCSTA = the seek error bit; Z set when it is clear, as it also is after a time out
DSKREST = $D6C5

;; DSKCON's operation 1, seek: nothing, since a read or write seeks first.
DSKSEEK = $D6DD

;; Waits for the controller to finish its command, or for a long while; a time out stops the command.
;;
;; Out:  A = its status; DCSTA = $80 on a time out; Z clear on a time out
FDCWAIT = $D6DE

FDCWAIT_LOOP = $D6E0

;; Stops the controller's command and sets <DCSTA> to $80: the drive is not ready.
FDCTIMEOUT = $D6EC

;; Waits a while, for the head to settle.
FDCDELAY = $D6FD

FDCDELAY_LOOP = $D700

;; DSKCON's operation 2: reads a sector into <DCBPT>.
DSKREAD = $D705

;; DSKCON's operation 3: writes a sector from <DCBPT>.
;;
;; Both seek first, when the head is not on the track, then move the sector's bytes with the CPU halted between
;; them until the controller wants the next; its NMI ends the loop, at <DSKRW_DONE>.
DSKWRITE = $D708

DSKRW_FAIL = $D737

DSKRW_SECTOR = $D739

DSKRW_WAITW = $D768

DSKRW_TIMEOUT = $D770

DSKRW_WRITE = $D778

DSKRW_READ = $D782

DSKRW_WAITR = $D784

DSKRW_BYTE = $D78E

DSKRW_DONE = $D798

;; DSKCON's operations, by <DCOPC>.
DSKOPS = $D7A2

;; The drive select bits of <DSKREG>, for drives 0 to 3.
DRVMASK = $D7AA

;; Disk BASIC's NMI handler: while <NMIFLG> is set, the controller's NMI ends a read or write by returning to
;; <DNMIVC> instead.
DNMISV = $D7AE

DNMISV_DONE = $D7BB

;; Disk BASIC's IRQ handler: on the field sync interrupt, counts <RDYTMR> down and turns the motors off at 0, then
;; goes on to Extended BASIC's handler.
DIRQSV = $D7BC

DIRQSV_EB = $D7DA

;; The commands' routines, in token order from <TK_DIR>.
ADOS_COMDSP = $D7DD

;; ADOS's warm start, which RESET jumps to: turns the printing off, then does Disk BASIC's.
;;
;; It must start with a NOP, as <DKWMST> does.
ADOS_WARM = $D817

;; Tells the controller which track the drive's head is on. Before the drive's first use nobody knows, so it restores
;; the head to track 0. Disk BASIC 1.0 takes it to be on track 0, and runs the head into its stop.
;;
;; In:   B = the track, or $FF
;; Out:  B = the track
;; Keeps: X
ADOS_HEAD = $D81D

ADOS_HEAD_KNOWN = $D827

;; Selects a drive, and waits for its head to settle when it wasn't the one selected.
;;
;; In:   A = what goes in <DSKREG>
;; Keeps: A
ADOS_SELECT = $D82C

ADOS_SELECT_SAME = $D839

;; Gives the controller a command that moves the head, at the drive's step rate from <ADOS_STEP>.
;;
;; In:   A = the command, for the slowest rate
ADOS_SEEK = $D83D

;; As <ADOS_SEEK>, with the drive in B.
ADOS_SEEK_DRIVE = $D83F

ADOS_RETURN = $D847

;; Tells whether <DISABLE> has turned ADOS's commands off.
;;
;; Out:  zero = set when it has
;; Keeps: A
ADOS_OFF = $D848

;; Runs DIR, or Disk BASIC's own after <DISABLE>.
ADOS_DIR = $D851

;; Prints a file's type for <DIR>, or for <CAT> what comes in its place.
ADOS_TYPE = $D85A

;; Reads a file's name, whose default extension is the one of the name before it: RENAME's two names use this.
ADOS_NAME = $D86C

;; Clears a byte after the FAT in the sector that <FATWRITE> writes. Disk BASIC 1.0 clears the wrong one.
;;
;; In:   U = the byte
;; Out:  U = the next one, zero = set at the sector's end
ADOS_CLEAR = $D872

;; Reads what COPY copies to: a file's name, or a drive's number, for a file with the same name there.
ADOS_COPY_TO = $D879

;; Evaluates a file's name, and makes its small letters capitals.
;;
;; Out:  X = the name, B = its length
ADOS_FILE_NAME = $D87F

;; Asks if a file that exists may be replaced: Y deletes it, and N or BREAK goes back to direct mode.
;;
;; In:   zero = clear, B = <ERR_AE>
ADOS_REPLACE = $D887

REPLACE_KEY = $D895

REPLACE_NO = $D8A5

REPLACE_NOT_N = $D8A8

;; What <ADOS_REPLACE> asks.
REPLACE_TEXT = $D8B2

;; Evaluates a file's name, and makes its letters capitals where they are, in the program or the string space.
;; RENAME's old name keeps its small letters when it comes from <RENAME_OLD>'s or <RENAME_AGAIN>'s call, so that a file
;; with some can be renamed.
;;
;; Out:  X = the name, B = its length
NAME_CAPITALS = $D8D0

REPLACE_END = $D8D0

NAME_LETTER = $D8E6

NAME_DONE = $D8EF

;; Makes a small letter a capital.
;;
;; In:   A = a character
;; Out:  A = it, or its capital
CAPITAL = $D8F1

CAPITAL_DONE = $D8FB

;; Reads what COPY copies to: a number is a drive's, and a string a file's name.
;;
;; Errors: ?DN ERROR past drive 3
COPY_DRIVE = $D8FC

COPY_NAME = $D91C

;; Runs DIR or CAT, and prints the disk's free granules. DIRP and CATP print on the printer too.
DIR_FREE = $D921

;; Ends a line, and what PRT ON or a command's P started.
END_PRINTING = $D939

;; What <DIR_FREE> prints before the granules.
FREE_TEXT = $D93F

;; Runs CAT, a directory in two columns, with each file's name and granules.
CAT = $D947

FREE_END = $D947

CAT_RETURN = $D94B

;; Prints a file's type for DIR. For CAT it prints the file's granules, and goes on to the next column or line, and
;; to <DIR>'s next file.
CAT_TYPE = $D94C

PRINT_NUMBER = $D953

CAT_GRANULES = $D956

CAT_COUNT = $D966

CAT_SECOND = $D972

CAT_NEXT = $D975

;; Turns the printer on when a P follows a command.
;;
;; In:   A = the character after the command
PRINTER_TOO = $D97A

;; ADOS's routine for <RVEC3>, console out: prints what goes to the screen on the printer too while PRT is on.
ADOS_CHROUT = $D981

ADOS_CHROUT_DISK = $D992

;; ADOS's routine for <RVEC4>, console in: makes the letter of EDIT's subcommand a capital, and while a line is typed
;; in direct mode or for AUTO, types the commands of <ADOS_KEY>.
ADOS_CHRIN = $D995

ADOS_CHRIN_LINE = $D9AE

ADOS_CHRIN_ABBREVIATED = $D9B6

;; Types a command for a letter while the down arrow is held, from <ADOS_KEYS>. The last character is only returned, for
;; <LINEIN> to take as a key.
;;
;; In:   A = the key, B = the line's length and one, X = where its next character goes
;; Out:  A = the key, a capital with the down arrow, or the command's last character; B, X = moved on by the rest
ADOS_KEY = $D9BD

ADOS_KEY_NEXT = $D9D7

ADOS_KEY_DONE = $D9DB

ADOS_KEY_LONG = $D9DD

ADOS_KEY_RETURN = $D9E1

ADOS_KEY_CHECK = $D9E2

ADOS_KEY_CHARACTER = $D9ED

ADOS_KEY_LAST = $D9F5

ADOS_KEY_TYPE = $D9F9

;; The letters that <ADOS_KEY> types commands for, ended by a zero.
ADOS_KEYS = $D9FF

;; ADOS's routine for <RVEC23>, the crunch hook: makes a line's small letters capitals, but for strings and what follows
;; an apostrophe, and crunches it. Then it does the same to the strings that follow a command in <NAME_COMMANDS>, which
;; are file names.
ADOS_CRUNCH = $DA34

ADOS_CRUNCH_TYPED = $DA3B

CRUNCH_CHARACTER = $DA41

CRUNCH_NOT_QUOTE = $DA4D

CRUNCH_LETTER = $DA59

CRUNCH_CAPITALS_DONE = $DA5D

CRUNCH_FIND_NAME = $DA66

CRUNCH_FIND_TOKEN = $DA72

CRUNCH_COMMAND = $DA86

CRUNCH_COMMAND_NEXT = $DA89

CRUNCH_NOT_NAME = $DA93

CRUNCH_NAME = $DA97

CRUNCH_NAME_LETTER = $DA99

CRUNCH_DONE = $DAA5

;; Makes the character before X a capital.
;;
;; In:   A = the character
CAPITAL_STORE = $DAA9

CAPITAL_STORE_DONE = $DAAE

;; The commands whose strings are file names.
NAME_COMMANDS = $DAAF

;; ADOS's routine for <RVEC18>, RUN: RUNM "name"[,offset] loads a machine language file, turns the drives' motors off
;; and runs it. RUN goes to Disk BASIC's.
;;
;; In:   A = the character after RUN
ADOS_RUN = $DABC

NAME_COMMANDS_END = $DABC

RUNM = $DAC5

;; ADOS's routine for <RVEC12>, a line's input. In direct mode it keeps each line in the cassette buffer, <CASBUF>, with
;; its length first. A slash by itself edits the last one with EDIT's subcommands, and then runs it; Q leaves it.
;;
;; Out:  carry = set for BREAK, or Q
ADOS_LINE = $DAD1

LINE_TYPED = $DAE1

LINE_AGAIN = $DAF1

LINE_START = $DB02

LINE_COMMAND = $DB0E

LINE_COUNT = $DB0F

LINE_SUBCOMMAND = $DB22

LINE_KEEP = $DB34

LINE_RETURN = $DB36

;; Keeps the line at <LINBUF>+1 in <CASBUF>.
;;
;; In:   B = how many of its bytes to keep
KEEP_LINE = $DB38

LINE_MOVE = $DB41

LINE_L = $DB44

LINE_LIST = $DB48

LINE_ENTER_INSERT = $DB51

LINE_ENTER = $DB53

LINE_RUN = $DB5A

LINE_CR = $DB60

LINE_E = $DB63

LINE_DONE = $DB70

LINE_OTHER = $DB71

;; Does what <LINE_SUBCOMMAND> leaves of EDIT's subcommands: space, D, C, I, X, H, backspace, K and S.
;;
;; In:   A = the subcommand, B = its count, X = the cursor
LINE_SPACE = $DB75

LINE_D = $DB7C

LINE_I = $DB83

LINE_EXTEND = $DB98

LINE_INSERT = $DB9B

LINE_C = $DBB7

LINE_INSERT_CHARACTER = $DBBE

LINE_FIND_END = $DBC6

LINE_INSERT_MOVE = $DBCA

LINE_REMAINING = $DBDD

;; Runs RAM: copies the ROMs, from $8000 to $DFFF, to the RAM at the same addresses, and goes on in RAM, in map type 1.
;; Then it changes the copy: the prompt is >, PCLEAR takes up to 18 pages, and a branch in Color BASIC's addition is
;; mended as versions 1.2 and 1.3 have it.
RAM = $DBE0

;; Copies the ROMs to RAM. <RAM> runs it at <RAMRUN>.
RAM_COPY = $DC03

RAM_COPY_WORD = $DC08

;; Runs ROM: goes back to the ROMs, in map type 0.
ROM = $DC19

;; Runs DISABLE: puts Disk BASIC's own routines back in the RAM hooks and in RESET's, takes ADOS's commands away, and
;; goes back to capitals.
DISABLE = $DC1D

RAM_COPY_END = $DC1D

;; Runs AUTO [line][,increment]: gives the numbers of a program's lines as they are typed. Both start as
;; 10. With a comma, a number left out on either side of it is 0.
AUTO = $DC4D

AUTO_START = $DC72

;; AUTO's routine for <RVEC12>, a line's input: puts the number and a space at the line's start, shows a * in place of
;; the space when the program has that line, and reads the rest. BREAK, or ENTER by itself, ends AUTO.
AUTO_LINE = $DC7D

AUTO_MARK = $DCAA

AUTO_TYPED = $DCB2

AUTO_LINE_DONE = $DCCB

AUTO_BREAK = $DCCD

AUTO_END = $DCCF

AUTO_OFF = $DCD0

;; What <ADOS_KEY> types for each letter, with bit 7 set in the last character.
ADOS_WORDS = $DCD6

WORD_AUTO = $DCD6

WORD_BACKUP = $DCDA

WORD_CAT = $DCE0

WORD_DIR = $DCE3

WORD_EXEC = $DCE6

WORD_FREE = $DCEA

WORD_SAVE = $DCF0

WORD_SAVEM = $DCF5

WORD_DSKINI = $DCFB

WORD_LIST = $DD01

WORD_KILL = $DD05

WORD_LOAD = $DD0A

WORD_MON = $DD0F

WORD_RENAME = $DD12

WORD_DOS = $DD19

WORD_PEEP = $DD1C

WORD_DRIVE = $DD20

WORD_RUNM = $DD25

WORD_SCAN = $DD2A

WORD_PRT = $DD2F

WORD_RUN = $DD33

WORD_VERIFY = $DD37

WORD_MERGE = $DD3D

WORD_COPY = $DD43

WORD_LOADM = $DD48

PEEP_KEY = $DD50

PEEP_NOT_UP = $DD5B

PEEP_DOWN = $DD5D

PEEP_NOT_DOWN = $DD62

PEEP_NOT_SHIFT_UP = $DD6A

PEEP_NOT_SHIFT_DOWN = $DD72

;; Runs PEEP: shows memory on the screen, 512 bytes at a time. The arrows go to the next or the last page, with SHIFT
;; eight pages on, and SHIFT-CLEAR goes to page 0. BREAK ends it.
PEEP = $DD76

PEEP_SHOW = $DD77

PEEP_OTHER = $DD82

;; Runs MON [address]: shows and changes memory, in hexadecimal. A colon asks for an address, ended by a slash. An
;; address and its byte wait for a new byte. The down arrow goes to the next byte and the up arrow to the one before it,
;; repeating with SHIFT. ENTER goes back to the colon, and BREAK ends MON.
MON = $DD87

;; Reads an address and shows it.
MON_FIRST = $DD99

;; Shows the address <MONADR> and its byte, and gets ready for a new byte. It returns as <MON_START> does.
MON_SHOW = $DD9B

;; Shows the byte at <MONADR>, after its address. It returns as <MON_START> does.
MON_BYTE = $DDA0

MON_BYTE_CHARACTER = $DDB4

MON_BYTE_HEX = $DDC0

;; Reads a hexadecimal number at <CHARAD> into <MONADR>.
MON_ADDRESS = $DDCD

;; Reads a hexadecimal number at <CHARAD>.
;;
;; In:   X = where it goes, two bytes
MON_NUMBER = $DDD0

MON_ENTER = $DDD9

MON_COLON = $DDDB

MON_INPUT = $DDE4

MON_TYPED = $DDE7

MON_END = $DDEB

;; Puts the byte that was typed, if one was, in memory.
;;
;; In:   B = the line's length and one, HOREND = nonzero for a byte
MON_STORE = $DDF3

MON_STORE_DONE = $DE08

;; Prints two spaces.
MON_SPACES = $DE09

;; Prints a space.
MON_SPACE = $DE0B

;; Prints a character.
MON_PRINT = $DE0D

;; Starts a line, or reads one from its start.
;;
;; Out:  X = <LINBUF>+1, B = 1, CHARAD = the line
MON_START = $DE10

;; MON's routine for <RVEC4>, console in. It takes hexadecimal digits, a slash and the arrows, and beeps for other keys.
;; Input for anything but MON's own line ends MON, as after an error.
;;
;; In:   B, X = as for <ADOS_KEY>
MON_CHRIN = $DE18

MON_KEY = $DE23

MON_DOWN = $DE36

MON_MOVE = $DE3F

MON_AGAIN = $DE44

MON_NOT_DOWN = $DE49

MON_NOT_SHIFT_DOWN = $DE51

MON_UP = $DE55

MON_NOT_UP = $DE62

MON_NOT_SHIFT_UP = $DE6B

MON_DIGIT = $DE7F

MON_KEY_DONE = $DE83

MON_SLASH = $DE86

MON_KEY_AGAIN = $DE99

MON_BEEP = $DE9B

;; Lets the up and down arrows repeat: forgets that they're down, and waits a little.
MON_REPEAT = $DEA9

;; Runs SCAN "name"[,offset]: lists a file of text, or shows where a machine language file loads and starts. SCANP
;; prints it on the printer too.
;;
;; Errors: ?FM ERROR for another kind of file
SCAN = $DEB9

SCAN_CHARACTER = $DED5

SCAN_END = $DEDF

SCAN_PRINT = $DEE2

SCAN_BINARY = $DEEB

SCAN_OFFSET = $DEF7

SCAN_BLOCK = $DEFC

SCAN_SKIP = $DF15

SCAN_EXEC = $DF35

;; Goes back to the file from the screen, and looks for BREAK or a pause at the keyboard.
SCAN_FILE = $DF3F

;; Prints a text and the address in <HOREND>.
;;
;; In:   X = the text, ended by a zero
SCAN_ADDRESS = $DF46

;; Prints a text and an address on the screen.
;;
;; In:   X = the text, ended by a zero, D = the address
PRINT_ADDRESS = $DF48

;; Prints a number in hexadecimal.
;;
;; In:   D = the number
PRINT_HEX = $DF4C

;; Prints a text.
;;
;; In:   X = the text, ended by a zero
;; Keeps: A
PRINT_TEXT = $DF58

PRINT_TEXT_NEXT = $DF5A

PRINT_TEXT_DONE = $DF63

HEX_TO_TEXT = $DF65

START_TEXT = $DF68

END_TEXT = $DF70

EXEC_TEXT = $DF76

;; Runs PRT ON and PRT OFF: prints what goes to the screen on the printer too, or no longer.
PRT = $DF7D

;; Turns the printing on, and reads the next character.
PRT_ON = $DF8B

PRT_DONE = $DF8F

;; Runs DOS: reads track 34 of drive 0 into memory from <DOSBUF>, and runs it at <DOSBUF>+2 when it starts with OS, as
;; an OS-9 boot track does. Otherwise it starts BASIC cold.
;;
;; Errors: ?IO ERROR when a sector cannot be read
DOS = $DF91

DOS_SECTOR = $DFA6

;; Starts BASIC cold, from the ROMs.
ADOS_COLD = $DFC5

;; The end of <DKINIT>: sets what ADOS starts with, and starts BASIC. No drive's head is on a known track, VERIFY is ON,
;; and the printer gets 9600 bits a second.
ADOS_INIT = $DFCB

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

;; The drive control latch, which can only be written.
;;
;; Bits 0 to 2 select drives 0 to 2, bit 3 turns the motors on, bit 4 sets write precompensation, bit 5 selects
;; double density, bit 6 selects drive 3, and bit 7 lets the controller's data request halt the CPU.
;; See: <DRGRAM>
DSKREG = $FF40

;; The WD1793 controller's command register when written, and its status register when read.
;;
;; Its track register follows at +1, its sector register at +2 and its data register at +3.
FDCREG = $FF48

;; The SAM's control bits, $FFC0-$FFDF: a write to an even address clears a bit and to the odd one after it sets
;; it.
;;
;; The bits are the VDG's mode (V0-V2), the display offset (F0-F6), the page (P1), the CPU rate (R0-R1), the
;; memory size (M0-M1) and the map type (TY). `INITHW` clears them all, then sets the display offset for the
;; text screen at <VIDRAM> and the memory size for the RAM chips the jumper names.
;; See: `INITHW`, <VIDRAM>
SAMREG = $FFC0

