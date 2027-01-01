; rom: $C000-$DFFF sha256=b4d7f1e07af8d348bacab4f9744cc62106517273f390a11935fc9c992a924c9d
; data: $C000-$C001
; data: $C004-$C00B
; data: $C109-$C237
; data: $C290-$C2B1
; data: $C3AC-$C3AC
; data: $C748-$C748
; data: $C84A-$C84A
; data: $CA06-$CA06
; data: $CC98-$CC98
; data: $D101-$D101
; data: $D2FE-$D2FE
; data: $D35F-$D398
; data: $D6D4-$D6EB
; data: $D7FA-$D7FA
; data: $D895-$D8A0
; data: $D8D0-$DD66
; data: $DDA7-$DDB1
; data: $DEAF-$DED5
; data: $DEE6-$DEE7
; data: $DF59-$DFFF
; runs: $DDB2-$DE22 at $0000
; runs: $DE23-$DED5 at $2000
; runs: $DED6-$DEE7 at $0124
; label: $DDEE Z80BOOT_PIAS
; label: $DE02 Z80BOOT_WAIT
; label: $DE11 Z80BOOT_MOVE
; label: $DE23 Z80LOADER
; label: $DE2C Z80LOADER_TRY
; label: $DE38 Z80LOADER_DELAY
; label: $DE3A Z80LOADER_SEEK
; label: $DE5D Z80LOADER_DELAY2
; label: $DE63 Z80LOADER_BYTE
; label: $DE6C Z80LOADER_READ
; label: $DE7D Z80LOADER_FAIL
; label: $DE83 Z80LOADER_SHOW
; label: $DE8D Z80LOADER_OK
; label: $DE93 Z80LOADER_PAGE
; label: $DE95 Z80LOADER_CPL
; label: $DEA3 Z80LOADER_RUN
; label: $DEAF Z80FAIL
; label: $DED5 Z80TRIES
; label: $DED6 Z80CLEAR
; label: $DEDC Z80CLEAR_BYTE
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
TRKMAX = 35

;; UF: undefined function
ERR_UF = 50

;; BR: bad record
ERR_BR = 54

;; <FCBTYP> for a random file.
RANFIL = 64

;; AE: file already exists
ERR_AE = 66

;; The granules on a disk: two of nine sectors in each track but the directory's.
GRANMX = 68

;; The bytes in a file allocation table: <FATCON> control bytes, then one byte for each granule.
FATLEN = 74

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

Z80BOOT_PIAS = $3C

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

Z80BOOT_WAIT = $50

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

Z80BOOT_MOVE = $5F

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

;; Clears the Z80's text screen.
Z80CLEAR = $0124

Z80CLEAR_BYTE = $012A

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

;; Reads track 0's sector 1 of drive 0, 512 bytes, to <Z80LOAD>, complements it and runs it. It tries three times,
;; and then shows <Z80FAIL> and stays there; it does so too when the complemented sector starts with $E5, the byte
;; CP/M fills a new disk with.
Z80LOADER = $2000

;; Where the Z80 moves <Z80LOADER>, clear of the memory it starts in.
Z80RUN = $2000

Z80LOADER_TRY = $2009

Z80LOADER_DELAY = $2015

Z80LOADER_SEEK = $2017

Z80LOADER_DELAY2 = $203A

Z80LOADER_BYTE = $2040

Z80LOADER_READ = $2049

Z80LOADER_FAIL = $205A

Z80LOADER_SHOW = $2060

Z80LOADER_OK = $206A

Z80LOADER_PAGE = $2070

Z80LOADER_CPL = $2072

Z80LOADER_RUN = $2080

;; "FALHA DE SISTEMA !!! (TECLE `RESET` )", system failure, press RESET, in the VDG's codes, ended by a zero.
Z80FAIL = $208C

;; The tries <Z80LOADER> has left.
Z80TRIES = $20B2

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

;; Where the start-up routine that points SWI2 and SWI3 is: <DOSINI>.
DSINIT = $C008

;; Where DOS's routine is: <DOSCOM>.
DOSVEC = $C00A

;; Sets Disk BASIC up at power on, after Extended BASIC: clears its RAM, adds its command tables to <COMVEC> and
;; its routines to the RAM hooks, moves the USR table to <DUSRVC>, takes the NMI and IRQ, makes two files' FCBs,
;; and moves the program up past them and four graphics pages. Then it resets the disk controller, signs on, and
;; enters BASIC.
DKINIT = $C00C

DKINIT_CLEAR = $C00F

DKINIT_HOOK = $C03B

DKINIT_USR = $C061

DKINIT_EVEN = $C0BD

DKINIT_PAGES = $C0C2

;; Disk BASIC's warm start, where <RSTVEC> points, in the CD-6809's by way of ADOS's own: resets the disk controller,
;; clears up after a command that was stopped (<DRESET>), and warm starts Extended BASIC.
DKWMST = $C0E7

;; Resets the disk controller: turns the motors off and stops any command it is running.
FDCINIT = $C0F0

;; Disk BASIC's command tables, which <DKINIT> copies into <COMVEC>'s third ten bytes.
DCOMVEC = $C109

;; The RAM hooks Disk BASIC takes, from <RVEC0> to <RVEC18>, which <DKINIT> fills with JMPs to these.
DVECTAB = $C113

;; The sign-on message, ended by a zero.
DSIGNON = $C139

;; The commands' reserved words, in token order from <TK_DIR>.
DCOMWRD = $C18C

;; The commands' routines, in token order from <TK_DIR>. ADOS's are at `ADOS_COMDSP`.
DCOMDSP = $C1EF

;; The functions' reserved words, in token order from <TK_CVN>.
DFUNWRD = $C219

;; The functions' routines, in token order from <TK_CVN>. AS is part of FIELD, so as a function it is ?SN ERROR.
DFUNDSP = $C22C

;; Runs a Disk BASIC command, or passes a token past them on to a user's table.
;;
;; In:   A = the token
DCOMMAND = $C238

DCOMMAND_USER = $C244

;; Runs a Disk BASIC function, or passes a token past them on to a user's table. Each takes one argument in
;; parentheses, which is evaluated first.
;;
;; In:   B = twice the token's second byte, less $80
DFUNCTION = $C24E

DFUNCTION_OURS = $C256

;; The error hook: closes the files, and shows Disk BASIC's errors, which the other BASICs' tables do not have.
;;
;; In:   B = the error's code
DVEC17 = $C265

;; Disk BASIC's errors' two-letter names, from <ERR_BR>.
DERRTAB = $C290

;; The extension a BASIC program is saved with.
BASEXT = $C2A6

;; The extension a name without one gets: none, which matches any.
DEFEXT = $C2A9

;; The extension a data file is opened with.
DATEXT = $C2AC

;; The extension a machine language file is saved with.
BINEXT = $C2AF

;; The hook CLS and Extended BASIC's GET and PUT call: runs GET # and PUT #, for a random file's records, when GET
;; or PUT is followed by #. Otherwise it returns, to go on as before.
;;
;; In:   A = the character after GET or PUT
DVEC22 = $C2B2

DVEC22_DONE = $C2BF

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
DGETPUT = $C2C1

DGETPUT_RECNUM = $C2E6

DGETPUT_CURRENT = $C2EA

DGETPUT_SECTOR = $C306

;; Raises ?BR ERROR: a bad record number.
BRERR = $C30B

DGETPUT_CHECK = $C310

DGETPUT_FIND = $C324

DGETPUT_GRANULE = $C33E

DGETPUT_IE = $C352

IEERR = $C352

;; Reads or writes the sector an FCB is at, through its buffer.
;;
;; In:   B = DSKCON's operation, 2 to read or 3 to write; U = the FCB
FCBIO = $C357

;; Reads or writes the sector an FCB is at, through the buffer at X.
;;
;; In:   B = DSKCON's operation, 2 to read or 3 to write; U = the FCB; X = the buffer
FCBIO_BUFFER = $C35A

DGETPUT_GROW = $C366

DGETPUT_FOUND = $C37B

DGETPUT_EMPTY = $C3AD

DGETPUT_READ = $C3B2

DGETPUT_WHOLE = $C3C5

DGETPUT_PART = $C3C8

DGETPUT_MOVE = $C3CF

DGETPUT_LAST = $C405

DGETPUT_COPY = $C40A

DGETPUT_FITS = $C421

DGETPUT_XFER = $C429

DGETPUT_GET = $C42F

DGETPUT_NEXT = $C43E

;; The OPEN hook: runs OPEN mode,#file,name[,length] for a disk file, a file number from 1. Other devices go on to
;; Color BASIC's OPEN.
;;
;; The mode is I for sequential input, O for sequential output, and R or D for a random file, whose records are
;; the length given, or 256 bytes. A name without an extension gets DAT.
DVEC0 = $C44B

DVEC0_LENGTH = $C481

;; Opens a disk file, its name and extension in <DNAMBF> and its type and ASCII flag in <DFLTYP> and <DASCFL>.
;;
;; An input file must exist; an output file replaces one that does; a random file is made when it does not
;; exist, and gets <DFFLEN>-byte records.
;;
;; In:   A = the mode, I, O, R or D; B = the file number; DCDRV = the drive
;; Errors: ?AO ERROR when the file number is open, ?NE ERROR for an input file not found, ?FM ERROR for another
;; mode, ?OB ERROR when the random file buffer space is full, ?DF ERROR when the directory is
DOPEN = $C48D

DOPEN_DONE = $C4BB

DOPEN_OUTPUT = $C4C7

DOPEN_NEW = $C4E1

DOPEN_RANDOM = $C4E8

DOPEN_DIRECT = $C4F2

;; Raises ?OB ERROR: no room for the record buffer.
OBERR = $C504

DOPEN_ROOM = $C509

DOPEN_EXISTS = $C514

DOPEN_FCB = $C519

;; Sets up an FCB for a file found in the directory: as <FCBINIT> does, and the bytes its last sector uses.
;;
;; In:   FCBTMP = the FCB; FNDDIR = its directory entry
;; Out:  X = the FCB
FCBINPUT = $C52D

;; Sets up an FCB for the file the directory search found: clears its control bytes, then sets its drive, its
;; first and current granules, and its directory entry's number.
;;
;; In:   FCBTMP = the FCB; DCDRV = the drive; FNDSEC, FNDDIR and FNDGRN = the file's entry
;; Out:  X = the FCB
FCBINIT = $C538

FCBINIT_CLEAR = $C53C

;; Makes a directory entry for a new file in the first unused one: names it from <DNAMBF>, sets its type and ASCII
;; flag, gives it a free granule, and writes the sector back. Then counts the change to the FAT, as <FATCHG> does.
;;
;; Out:  FNDSEC = the new file's directory sector; FNDDIR = its entry; FNDGRN = its first granule
;; Errors: ?DF ERROR when the directory has no unused entry
NEWFILE = $C567

NEWFILE_CLEAR = $C586

;; Counts a change to the drive's FAT, and writes the FAT to the disk once <WFATVL> changes have built up.
;;
;; In:   DCDRV = the drive
FATCHG = $C5A9

FATCHG_DONE = $C5BA

;; The console in hook: reads a character from a disk file, when the device is one.
;;
;; Out:  A = the character; CINBFL = nonzero when the file has none left
DVEC4 = $C5BC

;; Reads a character from the open disk file <DEVNUM>: from a random file's record buffer, or from a sequential
;; file's sector buffer, reading the file's next sector when it is used up.
;;
;; Out:  A = the character; CINBFL = nonzero when the file has none left
DCONIN = $C5C4

DCONIN_SEQ = $C5EC

DCONIN_LEFT = $C5F9

DCONIN_EMPTY = $C5FE

DCONIN_CHAR = $C602

DCONIN_REFILL = $C611

;; Reads a sequential input file's next sector into its FCB's buffer, following the file's granules in the FAT,
;; and sets the characters the buffer holds: 256, or what the file's last sector uses, setting <FCBDFL> after it.
;;
;; In:   X = the FCB; DCDRV = its drive
;; Errors: ?FS ERROR when the FAT says a granule uses more than nine sectors
FCBREAD = $C627

FCBREAD_NEXT = $C629

FCBREAD_SECTOR = $C631

FCBREAD_LAST = $C64D

;; Raises ?FS ERROR: a bad file structure.
FSERR = $C653

FCBREAD_LEFT = $C658

FCBREAD_READ = $C65E

FCBREAD_END = $C67D

FCBREAD_COUNT = $C681

FCBREAD_DONE = $C684

;; Counts a record or sector more in an FCB.
;;
;; In:   X = the FCB
NEXTREC = $C685

;; Searches the directory for the file named in <DNAMBF>, and notes the first unused entry on the way.
;;
;; In:   DCDRV = the drive
;; Out:  FNDSEC = the sector of the file's entry, or 0 when it is not there; FNDDIR and FNDGRN = where its
;;       entry is in DBUF0 and its first granule; NEWSEC and NEWDIR = the first unused entry, or NEWSEC 0
;;       when there is none
DIRSRCH = $C68C

DIRSRCH_SECTOR = $C69B

DIRSRCH_ENTRY = $C6A5

DIRSRCH_NAME = $C6B0

DIRSRCH_CHAR = $C6B3

DIRSRCH_NEXT = $C6C7

DIRSRCH_USED = $C6D6

DIRSRCH_FREE = $C6D9

;; The hooks Disk BASIC leaves doing nothing: <RVEC16>, and <RVEC12>, but in the CD-6809's only after DISABLE.
DVEC12 = $C6E4

;; Raises ?NE ERROR unless the directory search found the file.
FILECHK = $C6E5

;; Runs KILL "name": deletes a file, freeing its granules.
;;
;; Errors: ?NE ERROR when it does not exist, ?AO ERROR when it is open
KILL = $C6EF

KILL_NAMED = $C6F5

;; Deletes the file the directory search found: marks its entry killed, frees its granules in the FAT, and writes
;; the FAT.
;;
;; Errors: ?AO ERROR when it is open
KILLFILE = $C6FC

KILLFILE_FREE = $C70F

;; Writes the drive's FAT to sector 2 of the directory track, through <DBUF0>: its granules' bytes, and zeros to
;; the sector's end. Its six control bytes stay in RAM.
;;
;; In:   DCDRV = the drive
FATWRITE = $C71E

FATWRITE_CLEAR = $C739

;; Finds the FCB of the file <DEVNUM>.
;;
;; Out:  X = the FCB; the flags from its file type, so Z when it is closed
DEVFCB = $C744

;; Finds the FCB of a file.
;;
;; In:   B = the file number
;; Out:  X = the FCB; the flags from its file type, so Z when it is closed
FILEFCB = $C749

;; Finds the FAT in RAM for the drive <DCDRV>.
;;
;; Out:  X = the FAT
DRVFAT = $C755

;; Sets DSKCON's track and sector to where an FCB is: its granule's track, skipping the directory's, and the
;; sector in it.
;;
;; In:   X = the FCB
FCBTS = $C763

FCBTS_GRANULE = $C76E

;; Multiplies D by nine: sectors in that many granules.
;;
;; In:   D = the number
;; Out:  D = nine times it
MUL9 = $C779

;; Where the Z80 loads the system disk's first sector, and runs it.
Z80LOAD = $C780

;; Divides a count of sectors by nine: the whole granules in them, 0 to 67. It divides by 90, then multiplies by
;; ten and works back, which is quicker.
;;
;; In:   D = the sectors
;; Out:  D = the granules
SECGRAN = $C784

SECGRAN_90 = $C786

SECGRAN_FIX = $C796

SECGRAN_DONE = $C79C

;; Reads the drive's FAT into RAM, unless a file is open on it, when the one in RAM is newer.
;;
;; In:   DCDRV = the drive
FATLOAD = $C79D

;; Takes the free granule nearest a granule, looking a track up and down in turn from its track, and marks it the
;; last of a file, using no sectors yet.
;;
;; In:   B = the granule to look from; DCDRV = the drive
;; Out:  A = the granule
;; Errors: ?DF ERROR when no granule is free
FREEGRAN = $C7BF

FREEGRAN_TRY = $C7C8

FREEGRAN_TURN = $C7E6

FREEGRAN_NEXT = $C7E8

FREEGRAN_UP = $C7EC

;; Raises ?DF ERROR: the disk is full.
DFERR = $C7F8

FREEGRAN_FOUND = $C7FD

FREEGRAN_DONE = $C806

;; Checks that the file the directory search found is not open, or is open only as the same type: an FCB is the
;; file's when its drive and first granule are.
;;
;; In:   A = the file type it is being opened as, or $FF to allow none
;; Errors: ?AO ERROR when it is open otherwise
OPENCHK = $C807

OPENCHK_FILE = $C80D

OPENCHK_NEXT = $C829

;; Reads #file and finds its FCB, which must be a random file's.
;;
;; Out:  X = the FCB
;; Errors: ?FC ERROR for a device that is not a disk file, ?NO ERROR when it is not open, ?FM ERROR when it is
;; not random
RANFCB = $C82E

RANFCB_FM = $C845

;; The input device check hook: a disk file must be open for input, or random.
;;
;; Errors: ?NO ERROR when it is not open, ?FM ERROR when it is open for output
DVEC5 = $C848

;; The output device check hook: a disk file must be open for output, or random.
;;
;; In 1.1, INPUT # from a random file, through <DVEC5>, also reads INPUT's prompt here, and goes on at
;; <INPDEV_LINE>, past INPUT's own reading of it.
;;
;; Errors: ?NO ERROR when it is not open, ?FM ERROR when it is open for input
DVEC6 = $C84B

DVEC6_DONE = $C866

DVEC6_RANDOM = $C868

DVEC6_INPUT = $C881

;; The device number check hook: a file number up to <FCBACT> is a disk file.
;;
;; In:   B = the device number
;; Errors: ?DN ERROR past <FCBACT>
DVEC1 = $C888

;; The print parameters hook: a disk file has 16-column comma fields, a line of 256, and its FCB's print position.
DVEC2 = $C893

;; The BREAK check hook: a disk file is not checked for BREAK.
DVEC11 = $C8A9

DVEC11_DONE = $C8AF

;; The statement loop's hook, which 1.1 adds: runs every statement from here on, as Extended BASIC's `XVEC20` does,
;; but scans the keyboard for BREAK only while a key is down, which runs programs faster.
DVEC20 = $C8B0

DVEC20_NEXT = $C8B2

DVEC20_KEYS = $C8C2

DVEC20_LINE = $C8D1

DVEC20_NUMBER = $C8DA

DVEC20_RUN = $C8F3

DVEC20_CLOAD = $C8FE

DVEC20_GONE = $C905

;; The EOF hook: EOF(file) for a disk file is -1 once a sequential input file has no characters left, else 0.
;;
;; Errors: ?FM ERROR for a random file
DVEC14 = $C90C

DVEC14_DONE = $C932

;; Reads a file name from the program, with no default extension.
GETFNAM = $C935

;; Reads a file name from the program, as a string: [drive:]name[.ext][:drive], where the drive is 0 to 3 and /
;; may stand for the point. The name goes into <DNAMBF> and the extension into <DEXTBF>, both padded with spaces.
;;
;; In:   X = the extension to use when the name has none
;; Out:  DCDRV = the drive, or DEFDRV when the name has none
;; Errors: ?FN ERROR for a bad name
GETFNAM_DEF = $C938

GETFNAM_BLANK = $C945

GETFNAM_PARSE = $C96A

GETFNAM_CHAR = $C96E

GETFNAM_CHECK = $C973

;; Raises ?FN ERROR: a bad file name.
FNERR = $C978

GETFNAM_NAME = $C97D

GETFNAM_DRIVE = $C994

GETFNAM_DONE = $C99B

GETFNAM_DRVNUM = $C99D

GETFNAM_EXTN = $C9B0

GETFNAM_PAD = $C9B7

GETFNAM_EXTCHAR = $C9BE

GETFNAM_STORE = $C9D0

GETFNAM_OK = $C9DF

;; Runs SAVE "name"[,A]: saves the program, as a BASIC file with extension BAS: crunched, or with A as text, as
;; LIST shows it. SAVEM saves memory instead.
SAVE = $C9E0

;; Opens the system's FCB for output, as the file after the user's.
SYSOUT = $CA04

;; Opens the system's FCB for input, as the file after the user's.
SYSIN = $CA07

SAVE_BINARY = $CA12

SAVE_BYTE = $CA27

;; Reads a BASIC program's file name: as <GETFNAM_DEF> does, with BAS when it has no extension.
BASNAM = $CA33

;; Runs MERGE "name"[,R]: merges a program saved as text into the one in memory, as if its lines were typed. With
;; R it then runs.
;;
;; Errors: ?FM ERROR for a crunched program
MERGE = $CA39

;; The RUN hook: RUN "name"[,R] loads a program and runs it.
;;
;; In:   A = the character after RUN
DVEC18 = $CA3E

;; Runs LOAD "name"[,R]: loads a BASIC program, crunched or as text, in place of the one in memory. With R it then
;; runs, keeping the files open. LOADM loads memory instead.
;;
;; Errors: ?FM ERROR for a file that is not a BASIC program; ?OM ERROR for a program too big
LOAD = $CA48

LOAD_NOMERGE = $CA4F

LOAD_FILE = $CA50

LOAD_OPEN = $CA6C

LOAD_TEXT = $CA7B

LOAD_CRUNCHED = $CA7E

LOAD_BYTE = $CAA4

LOAD_END = $CAAF

LOAD_ZERO = $CAB6

LOAD_ENDS = $CABD

LOAD_CLEAR = $CABF

LOAD_DONE = $CAC6

LOAD_KEEP = $CADA

;; The hook for the end of a program loaded as text: finishes as a crunched LOAD does, when it came from a disk
;; file.
DVEC13 = $CAE4

;; The close all files hook: closes every disk file, the system's too.
DVEC7 = $CAE9

DVEC7_FILE = $CAED

DVEC7_DONE = $CAF8

;; The close one file hook: closes <DEVNUM>, when it is a disk file.
DVEC8 = $CAF9

;; Closes the disk file <DEVNUM>, and sets the device back to the screen.
DCLOSE = $CB01

;; Closes a file. An output file's last sector and its count go to the disk; a random file's record buffer is
;; freed, its strings in FIELD let go and the buffers above moved down; the FAT is written when it has changed;
;; and the directory entry gets the bytes the last sector uses.
;;
;; In:   X = the FCB
DCLOSE_FCB = $CB06

DCLOSE_INPUT = $CB2E

DCLOSE_RANDOM = $CB31

DCLOSE_VAR = $CB41

DCLOSE_VAR_NEXT = $CB4E

DCLOSE_ARRAY_NEXT = $CB52

DCLOSE_ARRAY = $CB54

DCLOSE_ELEMENT = $CB6B

DCLOSE_STRING = $CB76

DCLOSE_STRING_DONE = $CB8B

DCLOSE_STRING_CLEAR = $CB8C

DCLOSE_BUFFERS = $CB93

DCLOSE_BUFFER = $CB97

DCLOSE_BUFFER_NEXT = $CBAD

DCLOSE_SHIFT = $CBB4

DCLOSE_FREED = $CBC0

DCLOSE_FAT = $CBC3

DCLOSE_LAST = $CBCF

DCLOSE_WRITE = $CBDF

DCLOSE_DIR = $CBE9

;; Writes a sector, as DSKCON's other arguments say.
WRITESEC = $CC15

;; Reads or writes a sector, as DSKCON's other arguments say.
;;
;; In:   B = DSKCON's operation
DOSEC = $CC17

;; The console out hook: writes a character to a disk file, when the device is one.
;;
;; In:   A = the character
DVEC3 = $CC1C

;; Writes a character to the open disk file <DEVNUM>: into a random file's record buffer, or into a sequential
;; output file's sector buffer, writing the sector and taking the next, and a new granule when one is used up,
;; once it is full. A carriage return sets the print position back to 0, and other control characters do not
;; move it. An input file is not written.
;;
;; In:   A = the character
;; Errors: ?ER ERROR past the end of a random file's record
DCONOUT = $CC24

DCONOUT_PRINT = $CC3A

DCONOUT_RANDOM = $CC40

DCONOUT_SEQ = $CC5E

DCONOUT_DONE = $CC6A

DCONOUT_FULL = $CC6C

DCONOUT_LAST = $CC99

;; Runs DIR [drive]: lists the files in the directory, each with its extension, its type (0 a BASIC program, 1
;; BASIC data, 2 machine language, 3 an editor's source), B for binary or A for ASCII, and the granules it uses.
DIR = $CCA9

DIR_SECTOR = $CCBB

DIR_ENTRY = $CCC5

DIR_TYPE = $CCEB

DIR_LISTED = $CD06

DIR_NEXT = $CD08

DIR_DONE = $CD17

;; Prints A, then a space.
OUTCHSP = $CD18

;; Prints a space.
OUTSP = $CD1B

;; Counts the granules of a file, following them in the FAT.
;;
;; In:   B = its first granule; DCDRV = the drive
;; Out:  A = the granules; B = the last one's byte, $C0 and the sectors it uses
;; Errors: ?FS ERROR when the chain runs past <GRANMX> granules
GRANCNT = $CD1E

GRANCNT_NEXT = $CD24

;; The INPUT hook: reads the next item from a disk file into <LINBUF>, for INPUT to read as it would a line typed.
;;
;; A string item ends at a comma, or a quoted one at its closing quote; a number at a space or a comma; and either
;; at a carriage return, a carriage return and line feed counting as one. A carriage return after a line feed is
;; kept, as part of the item.
;;
;; Out:  X = LINBUF; the item at X+1, ended by a zero
;; Errors: ?IE ERROR past the end of a sequential file, ?ER ERROR past the end of a random file's record
DVEC10 = $CD35

DVEC10_SPACE = $CD4B

DVEC10_CHAR = $CD5F

DVEC10_TEST = $CD74

DVEC10_STORE = $CD81

DVEC10_NEXT = $CD8E

DVEC10_END = $CD92

DVEC10_DONE = $CD97

DVEC10_SEP = $CD98

DVEC10_SKIP = $CDA0

DVEC10_CR = $CDAC

DVEC10_LF = $CDB0

DVEC10_BACK = $CDB8

;; Reads a character from the disk file <DEVNUM>, which must have one.
;;
;; Out:  A = the character
;; Errors: ?IE ERROR past the end of a sequential file, ?ER ERROR past the end of a random file's record
DGETCH = $CDBC

;; Raises ?ER ERROR: past the end of a random file's record.
ERERR = $CDCB

;; Reads a character from the device <DEVNUM>.
;;
;; Out:  A = the character; Z clear when there was none
INFILE = $CDD0

INFILE_DONE = $CDD5

;; Puts back the character just read from the disk file <DEVNUM>: a random file's record goes back a character;
;; a sequential file keeps it for next time.
;;
;; In:   A = the character
UNREAD = $CDD6

UNREAD_SEQ = $CDEC

;; Runs the CVN function: the number a five-byte string from MKN$ holds.
;;
;; Errors: ?FC ERROR for a string shorter than five
CVN = $CDF4

;; Runs the MKN$ function: a number as a five-byte string, for a random file's record.
MKN = $CE02

;; Runs the LOC function: a random file's record number, or the sectors a sequential file has read or written.
LOC = $CE10

;; Returns D as a function's result: from 0 to 65535, but in 1.0 from -32768 to 32767.
;;
;; In:   D = the result
GIVD = $CE14

;; Reads a function's file number, which must be an open disk file, without changing the device.
;;
;; Out:  X = its FCB
;; Errors: ?FC ERROR for a device that is not a disk file, ?NO ERROR when the file is not open
FILARG = $CE19

;; Runs the LOF function: the records in a random file, or the sectors in a sequential one.
LOF = $CE37

LOF_BYTES = $CE68

LOF_FULL = $CE72

;; Runs the FREE function: the free granules on a drive.
;;
;; Errors: ?DN ERROR for a drive past 3
FREE = $CE9C

FREE_DRIVE = $CEAA

FREE_COUNT = $CEB6

FREE_NEXT = $CEBD

;; Runs DRIVE n: sets the drive a file name without one uses.
;;
;; Errors: ?DN ERROR for a drive past 3
DRIVE = $CEC5

;; The expression hook: when LET's expression is a string variable FIELD put in a random file's buffer, LET goes on
;; at <DLET>, which copies the string into string space rather than share the buffer.
DVEC15 = $CED2

DVEC15_EB = $CEE9

;; LET past its expression, for Disk BASIC: a string whose text is in the random file buffers is copied.
DLET = $CEEC

DLET_STRING = $CF07

;; Runs Extended BASIC's commands, with Disk BASIC's changes: DLOAD closes the files first, and PMODE starts the
;; graphics pages after Disk BASIC's RAM.
;;
;; In:   A = the token
DXCVEC = $CF0A

DXCVEC_DLOAD = $CF2A

;; Runs Extended BASIC's functions, with Disk BASIC's change: POS(file) of a random file is where PRINT puts the
;; next character in the record.
;;
;; In:   B = twice the token's second byte, less $80
DXIVEC = $CF32

DXIVEC_POS = $CF5C

;; Runs SAVEM "name",start,end,exec: saves memory from start to end as a machine language file, with extension BIN,
;; to load at start and run at exec.
;;
;; The file is blocks of a 0, a length and an address, then the bytes, and ends with $FF, two zeros and the exec
;; address, as LOADM reads it.
;;
;; Errors: ?FC ERROR when end is below start
SAVEM = $CF68

SAVEM_BYTE = $CF9B

;; Writes D to the file <DEVNUM>, high byte first.
OUTD = $CFB3

;; Writes A to the file <DEVNUM>, then swaps A and B.
OUTAB = $CFB5

;; Reads a machine language file's name: as <GETFNAM_DEF> does, with BIN when it has no extension.
BINNAM = $CFBB

;; Runs LOADM "name"[,offset]: loads a machine language file SAVEM saved, each block at its address plus the
;; offset, and sets EXEC's address.
;;
;; Errors: ?FM ERROR for another kind of file, ?IO ERROR when a byte does not store, as in ROM
LOADM = $CFC1

LOADM_OFFSET = $CFDE

LOADM_BLOCK = $CFE3

LOADM_BYTE = $CFFA

LOADM_STORE = $D004

LOADM_NEXT = $D00D

;; Reads a word from the disk file <DEVNUM>, high byte first.
;;
;; Out:  D = the word
INWORD = $D013

INWORD_BYTE = $D015

;; Runs RENAME "old" TO "new": renames a file, on the same drive.
;;
;; Errors: ?FC ERROR for two drives, ?NE ERROR when the file does not exist, ?AE ERROR when the new name does,
;;       where ADOS asks whether to replace that file
RENAME = $D01B

RENAME_OLD = $D021

RENAME_AGAIN = $D037

RENAME_TO = $D051

RENAME_NAME = $D056

;; Raises ?AE ERROR when the file named in <DNAMBF> exists, or in ADOS asks whether to replace it.
NEWNAME = $D059

;; Runs WRITE [#file,]items: prints the items separated by commas, strings in quotes, then a carriage return. To
;; the cassette, the items are separated by carriage returns, without quotes.
WRITE = $D066

WRITE_DONE = $D06E

WRITE_ITEMS = $D06F

WRITE_COMMA = $D07F

WRITE_ITEM = $D082

WRITE_NEXT = $D092

WRITE_SEP = $D0A3

WRITE_STRING = $D0A7

WRITE_QUOTE = $D0B0

WRITE_OUT = $D0B9

;; Runs FIELD #file,length AS variable[,length AS variable...]: makes each string variable a length of the random
;; file's record buffer, one after the other, so GET fills them and PUT writes them.
;;
;; Errors: ?FO ERROR when the fields pass the record's length, ?TM ERROR for a numeric variable
FIELD = $D0BC

FIELD_NEXT = $D0C3

FIELD_ITEM = $D0C9

;; Raises ?FO ERROR: a field overflow.
FOERR = $D0DA

FIELD_FITS = $D0DF

;; Runs RSET field=string: puts the string into a FIELD variable on the right, padded with spaces on the left. A
;; string longer than the field is cut on the right, as LSET does.
RSET = $D101

;; Runs LSET field=string: puts the string into a FIELD variable on the left, padded with spaces on the right, or
;; cut on the right when it is longer.
;;
;; Errors: ?SE ERROR for a variable not in a random file's buffer
LSET = $D102

;; Raises ?SE ERROR: set to a string that is not a field.
SEERR = $D119

LSET_FIELD = $D11E

LSET_BLANK = $D132

LSET_MOVE = $D143

LSET_COPY = $D157

LSET_DONE = $D15A

;; Runs FILES [files][,bytes]: sets how many files can be open, 0 to 15, and how many bytes the random file buffers
;; have, which start as 2 and 256. It closes every file, makes the FCBs, and moves the graphics pages and the
;; program up or down to fit.
;;
;; Errors: ?FC ERROR for more than 15 files, ?OM ERROR when there is no room
FILES = $D15C

FILES_SIZE = $D181

FILES_CLOSE = $D189

FILES_FCB = $D199

FILES_EVEN = $D1A8

FILES_PAGE = $D1AF

FILES_MOVE = $D1EF

FILES_UP = $D1F8

FILES_OM = $D208

FILES_DOWN = $D20B

FILES_DOWN_BYTE = $D212

FILES_FCBS = $D21B

FILES_FCB_NEXT = $D222

;; Runs UNLOAD [drive]: closes the files open on a drive.
UNLOAD = $D233

UNLOAD_FILE = $D236

UNLOAD_NEXT = $D249

;; Reads a drive number from the program, or takes <DEFDRV> when the statement has ended.
;;
;; Out:  B = the drive; DCDRV = the drive
;; Errors: ?DN ERROR for a drive past 3
GETDRV = $D24F

;; Reads a drive number from the program.
;;
;; Out:  B = the drive; DCDRV = the drive
;; Errors: ?DN ERROR for a drive past 3
GETDRV_NUM = $D256

GETDRV_SET = $D25F

;; Runs BACKUP drive [TO drive]: copies a whole disk, track by track, through as much free memory as there is, with
;; the stack moved into <DBUF0>. With one drive, or the same drive twice, it asks for the disks to be swapped.
;;
;; The program is erased once it is done, since its memory held the tracks.
;;
;; Errors: ?DN ERROR without a drive, ?OM ERROR for less than a track's room
BACKUP = $D262

BACKUP_TO = $D27B

BACKUP_ROOM = $D28C

BACKUP_PASS = $D2A4

BACKUP_COUNT = $D2A5

BACKUP_MOVE = $D2AE

BACKUP_DONE = $D2CD

;; Clears up after something that took Disk BASIC's memory or failed while loading: when <DRESFL> is set, closes
;; every FCB without writing and erases the program; when <DLODFL> is, erases the program.
DRESET = $D2D2

DRESET_FCB = $D2DD

DRESET_LOAD = $D2EF

DRESET_DONE = $D2FA

;; Reads <TMPLOC> tracks into memory from <DFLBUF>, from the track the stack's caller is at.
;;
;; In:   B = the drive
READTRKS = $D2FC

;; Writes <TMPLOC> tracks from memory at <DFLBUF>, to the track the stack's caller is at.
;;
;; In:   B = the drive
WRITETRKS = $D2FF

TRKS_TRACK = $D30E

TRKS_SECTOR = $D310

;; With the same drive as source and destination, turns the motors off and asks for the next disk, with a beep, and
;; waits for ENTER.
;;
;; In:   A = 0 for the source disk, $FF for the destination
SWAPDSK = $D322

;; As <SWAPDSK> does, the flags saying whether the drives differ: Z set when they are the same.
SWAPDSK_SAME = $D326

SWAPDSK_SHOW = $D344

SWAPDSK_WAIT = $D357

SWAPDSK_DONE = $D35E

;; The disk swap's messages: which disk, then the rest.
SRCMSG = $D35F

SRCMSG_END = $D36B

DSTMSG = $D36C

DSTMSG_END = $D37A

DSKMSG = $D389

DSKMSG_END = $D399

;; Pushes the file name, extension and drive onto the stack, under the return address, for COPY.
PUSHNAM = $D399

PUSHNAM_BYTE = $D3A0

;; Sets the drive, name and extension from a copy <PUSHNAM> made.
;;
;; In:   X = the copy
POPNAM = $D3AD

;; Runs COPY "from" [TO "to"]: copies a file, through as much free memory as there is, a part at a time. With no
;; destination, or the same drive twice, it asks for the disks to be swapped.
;;
;; Errors: ?NE ERROR when the file does not exist, ?OM ERROR for no room
COPY = $D3B9

COPY_TO = $D3C4

COPY_NAMES = $D3CE

COPY_ROOM = $D3DC

COPY_PASS = $D41E

COPY_COUNT = $D423

COPY_MOVE = $D42C

COPY_FREE = $D44E

COPY_FREE_NEXT = $D455

COPY_FITS = $D45D

COPY_PUT = $D45F

COPY_DONE = $D472

COPY_SWAP = $D476

;; Writes the sectors in memory to the destination, as records of a random file.
COPY_WRITE = $D47C

;; Reads the next sectors from the source into memory, as records of a random file.
COPY_READ = $D482

COPY_SECTORS = $D486

COPY_RECORD = $D4BA

COPY_SECTOR = $D4C4

COPY_CLOSE = $D4D4

COPY_LAST = $D4EA

;; Runs DSKI$ drive,track,sector,string1,string2: reads a sector, its first 128 bytes into string1 and the rest into
;; string2.
;;
;; Errors: ?FC ERROR for a bad drive, track or sector, ?TM ERROR for a numeric variable
DSKI = $D4ED

DSKI_STRING = $D508

DSK_MOVE = $D519

DSKI_VAR = $D51C

DSK_CKSTR = $D524

;; Reads DSKI$ and DSKO$'s drive, track and sector into DSKCON's arguments.
;;
;; Errors: ?FC ERROR for a drive past 3, a track past the last of <TRKMAX>, or a sector not from 1 to 18
DSKARGS = $D527

DSKARGS_FC = $D54A

DSKO_EXPR = $D54D

;; Calls a routine, keeping DSKCON's drive, track and sector, which evaluating can change.
;;
;; In:   X = the routine
DSKKEEP = $D553

;; Runs DSKO$ drive,track,sector,string1,string2: writes a sector, string1 in its first 128 bytes and string2 in
;; the rest, padded with zeros.
;;
;; Errors: ?FC ERROR for a bad drive, track or sector, ?TM ERROR for a number
DSKO = $D562

DSKO_CLEAR = $D577

;; Reads or writes a sector through <DBUF0>.
;;
;; In:   B = DSKCON's operation
DSKSEC = $D58F

;; Runs DSKINI drive[,skip]: formats a disk, <TRKMAX> tracks of 18 sectors of 256 bytes, its sectors laid out skip
;; apart (4 if not given, up to 16) for speed, then reads every sector back. Each track is built in memory and written
;; whole, the CPU halted between bytes until the controller's NMI ends it.
;;
;; The program is erased once it is done, since its memory held the track.
;;
;; Errors: ?DN ERROR without a drive, ?FC ERROR for a skip past 16, ?OM ERROR for no room, ?IO ERROR or ?WP ERROR
DSKINI = $D599

DSKINI_SKIP = $D5B2

DSKINI_CLEAR = $D5B9

DSKINI_NEXT = $D5C1

DSKINI_TRY = $D5C3

DSKINI_WRAP = $D5C4

DSKINI_SET = $D5CE

DSKINI_TRACK = $D606

DSKINI_STEP = $D612

DSKINI_WRITE = $D620

DSKINI_BYTE = $D649

DSKINI_WRITTEN = $D64F

DSKINI_VERIFY = $D66F

DSKINI_SECTOR = $D672

DSKINI_ERROR = $D688

;; Builds a track's image at <DFLBUF> for DSKINI, from <FMTTAB>: a gap, then each sector's ID and data fields, in
;; the order <DBUF1> holds, then a gap to the end.
;;
;; In:   DCTRK = the track
FMTTRK = $D691

FMTTRK_SECTOR = $D69A

;; Stores A copies of B at X, or 256 when A is 0.
FILLX = $D6C2

;; Stores B of <FMTTAB>'s runs at X.
;;
;; In:   U = the next run
FMTFILL = $D6C8

;; A sector's fields for DSKINI, as runs of a count and a byte, much as IBM's System 34 format lays out a 256-byte
;; sector in double density, with short gaps and $FF in the data.
FMTTAB = $D6D4

;; Runs DOS, which 1.1 adds: boots an OS-9 disk in drive 0, through <DOSVEC>, which points at <DOSCOM>.
DOS = $D6EC

;; Reads or writes a sector through DSKCON, as its arguments say, trying it five times before an error. With
;; VERIFY ON, a sector written is read back into <DBUF1> and compared, and written again when it differs.
;;
;; Errors: ?IO ERROR when the sector cannot be read or written, ?WP ERROR when the disk is write protected,
;; ?VF ERROR when a write still differs after five tries
DSKIO = $D6F2

DSKIO_TRY = $D6FB

;; Raises the error DSKCON's status says: ?WP ERROR for a write protected disk, else ?IO ERROR.
DSKERR = $D701

;; Raises ?IO ERROR.
DIOERR = $D709

DSKERR_RAISE = $D70B

DSKIO_VERIFY = $D70E

DSKIO_COMPARE = $D737

DSKIO_DONE = $D742

DSKIO_RETRY = $D743

;; Runs VERIFY ON and VERIFY OFF: whether each sector written is read back and compared.
VERIFY = $D74E

VERIFY_SET = $D75A

;; Runs an operation on the disk controller, as <DCOPC> and the arguments after it say: selects the drive, turns
;; its motor on, waiting for it when it was off, and runs the operation, trying it five times, the head restored to
;; track 0 between tries. The motors turn off two seconds later, at <DIRQSV>. Programs call it through <DCNVEC>.
;;
;; Out:  DCSTA = 0 when it worked, or the controller's error bits
DSKCON = $D75F

DSKCON_TRY = $D765

DSKCON_SELECT = $D77E

DSKCON_READY = $D792

DSKCON_CHECK = $D7A0

DSKCON_DONE = $D7B1

;; DSKCON's operation 0: restores the drive's head to track 0.
;;
;; Out:  DCSTA = the seek error bit; Z set when it is clear, as it also is after a time out
DSKREST = $D7B8

;; DSKCON's operation 1, seek: nothing, since a read or write seeks first.
DSKSEEK = $D7D0

;; Waits for the controller to finish its command, or for a long while; a time out stops the command.
;;
;; Out:  A = its status; DCSTA = $80 on a time out; Z clear on a time out
FDCWAIT = $D7D1

FDCWAIT_LOOP = $D7D3

;; Stops the controller's command and sets <DCSTA> to $80: the drive is not ready.
FDCTIMEOUT = $D7DF

;; Waits a while, for the head to settle.
FDCDELAY = $D7F0

FDCDELAY_LOOP = $D7F3

;; DSKCON's operation 2: reads a sector into <DCBPT>.
DSKREAD = $D7F8

;; DSKCON's operation 3: writes a sector from <DCBPT>.
;;
;; Both seek first, when the head is not on the track, then move the sector's bytes with the CPU halted between
;; them until the controller wants the next; its NMI ends the loop, at <DSKRW_DONE>.
DSKWRITE = $D7FB

DSKRW_FAIL = $D82A

DSKRW_SECTOR = $D82C

DSKRW_WAITW = $D85B

DSKRW_TIMEOUT = $D863

DSKRW_WRITE = $D86B

DSKRW_READ = $D875

DSKRW_WAITR = $D877

DSKRW_BYTE = $D881

DSKRW_DONE = $D88B

;; DSKCON's operations, by <DCOPC>.
DSKOPS = $D895

;; The drive select bits of <DSKREG>, for drives 0 to 3.
DRVMASK = $D89D

;; Disk BASIC's NMI handler: while <NMIFLG> is set, the controller's NMI ends a read or write by returning to
;; <DNMIVC> instead.
DNMISV = $D8A1

DNMISV_DONE = $D8AE

;; Disk BASIC's IRQ handler: on the field sync interrupt, counts <RDYTMR> down and turns the motors off at 0, then
;; goes on to Extended BASIC's handler.
DIRQSV = $D8AF

DIRQSV_EB = $D8CD

;; Sets up the chip at <VIDEO80>, then starts BASIC. <DKINIT> ends by jumping here.
INIT80 = $DD67

INIT80_BYTE = $DD78

INIT80_TABLE = $DDA7

INIT80_END = $DDB2

;; The Z80's program, which <SO08> copies to address 0, where a Z80 starts. It sets the SAM for 64K of RAM and a
;; text screen at <Z80SCREEN>, sets up the PIAs, clears the screen, moves <Z80LOADER> to <Z80RUN> and runs it.
Z80BOOT = $DDB2

;; Runs SO08: copies <Z80BOOT> to RAM at address 0, over BASIC's own variables, and gives the machine to the Z80. If
;; the 6809 gets it back, BASIC resets.
SO08 = $DEE8

SO08_BYTE = $DEF0

;; DOS's routine, at $DF00 in 1.1: reads track 34 of drive 0, all 18 sectors, into memory from <DOSBUF>, and runs it
;; at <DOSBUF>+2 when it starts with OS, as an OS-9 boot track does. Otherwise it clears the mark and warm starts
;; BASIC. It starts with SWI3, which <DOSINI> points at an RTI, so a debugger can stop there.
;;
;; Errors: ?IO ERROR when a sector cannot be read
DOSCOM = $DF00

DOSCOM_SECTOR = $DF09

DOSCOM_LOADED = $DF36

;; Points SWI3 and SWI2 at an RTI, for <DOSCOM>: <DKINIT> calls it through <DSINIT>.
DOSINI = $DF4C

;; The Z80's text screen, which <Z80BOOT> points the SAM's display at.
Z80SCREEN = $FC00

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

;; A chip of eight registers, which <INIT80> sets up.
;;
;; Two zeros to the second register and then a table of eleven bytes to the first are how a Signetics 2672 video
;; timing controller is reset and set up, which would make this a terminal's text screen for the Z80.
VIDEO80 = $FF60

;; A write here, whatever the value, gives the machine to the Z80.
Z80GO = $FF78

;; The SAM's control bits, $FFC0-$FFDF: a write to an even address clears a bit and to the odd one after it sets
;; it.
;;
;; The bits are the VDG's mode (V0-V2), the display offset (F0-F6), the page (P1), the CPU rate (R0-R1), the
;; memory size (M0-M1) and the map type (TY). `INITHW` clears them all, then sets the display offset for the
;; text screen at <VIDRAM> and the memory size for the RAM chips the jumper names.
;; See: `INITHW`, <VIDRAM>
SAMREG = $FFC0

