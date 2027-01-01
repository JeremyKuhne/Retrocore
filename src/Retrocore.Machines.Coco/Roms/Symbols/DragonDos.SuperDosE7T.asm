; rom: $C000-$DFFF sha256=561bccf5eb57f9c9706103fc4d0150bcc1f30515349d42a061e089c2ddc1199f
; data: $C000-$C001
; data: $C004-$C029
; data: $C0DB-$C0DC
; data: $C0EE-$C0F7
; data: $C0FA-$C0FA
; data: $C0FD-$C0FD
; data: $C100-$C100
; data: $C103-$C103
; data: $C158-$C158
; data: $C160-$C160
; data: $C163-$C163
; data: $C17F-$C17F
; data: $C2F8-$C2F8
; data: $C35A-$C35A
; data: $C6C2-$C6C2
; data: $C9C5-$C9C5
; data: $CE50-$CE50
; data: $D0D3-$D0D3
; data: $D4CD-$D4CD
; data: $D704-$D704
; data: $D706-$D706
; data: $DA60-$DA60
; data: $DA96-$DA96
; data: $DAD5-$DAE4
; data: $DBA5-$DBA5
; data: $DD77-$DD77
; data: $DDDA-$DE26
; data: $DE30-$DFF2
; data: $DFFE-$DFFF
;; The names of the Dragon's disk operating system, $C000-$DFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu M6809

;; a disk's drive
BAKDRV = 0

;; The number of the sector in the buffer.
BUFSEC = 0

;; The entry's attributes: <ATRDEL>, <ATRMOR>, <ATREND>, <ATRPRT> and <ATRCON>.
DIRATR = 0

;; The number of the directory's first sector: <DIRSC1>, or twice that for two sides.
DRVDIR = 0

;; The file's name and extension, as <DIRNAM>, or zero in the first byte when no file is open.
FCBNAM = 0

;; The header's first byte, $55; its last, at <HDREND>, is $AA.
HDRMRK = 0

;; the entry continues another
ATRCON = 1

;; The file's name, eight characters with zeros after it, then its extension, three.
DIRNAM = 1

;; the file is protected
ATRPRT = 2

;; the directory's end: no entry from here has been used
ATREND = 8

;; The header's last byte, $AA.
HDREND = 8

;; The directory entries in a sector.
DIRPER = 10

;; The position the next read starts at, three bytes.
FCBPOS = 12

;; The file's <DIRATR>, or $80 when it is not on the disk.
FCBATR = 15

;; The sectors on a side of a track, numbered from 1.
SIDSEC = 18

;; The first of the file's sectors that the extent at <FCBST1> has, counted from the file's start.
FCBLS1 = 19

;; An extent of the file: the first sector's number on the disk.
FCBST1 = 21

;; That extent's count of sectors.
FCBCT1 = 23

;; The bytes in a directory entry.
DIRLEN = 25

;; another entry has the rest of the file's extents
ATRMOR = 32

;; UF: undefined function
ERR_UF = 34

;; `BUFSTA` for a buffer FWRITE keeps to itself
BUFRSV = 85

;; an unused entry, or a deleted file's
ATRDEL = 128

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

;; The number of the directory's first sector on a disk with one side; one with two sides has twice that.
DIRSC1 = 360

;; How the program stopped: negative for STOP or BREAK, positive for END.
;;
;; <NEWSTT> stores the next line's link's high byte here, zero after the last line, and `STOPIT` rotates the carry
;; into bit 7: set for STOP. `ENDPRG` then shows BREAK and the line when it is negative, and prompts with OK
;; otherwise.
;; See: `STOPIT`, `ENDPRG`, <NEWSTT>
ENDFLG = $00

;; A character that ends a scan, such as a string's closing quote; a scratch byte elsewhere.
;;
;; `STRLT3` stops at it or at <ENDCHR>; <INPRD> sets them for INPUT's items and READ's. `SKPLIN` keeps the
;; terminator outside quotes here, <LINGET> a digit, and `ANDOP` the right side's high byte, with <ENDCHR> its
;; low byte.
;; See: <ENDCHR>, `STRLT3`, `SKPLIN`
CHARAC = $01

;; A second character that ends a scan, as <CHARAC> does.
;;
;; `STRLT2` sets both to a quote; <INPRD> sets a comma here and a colon in <CHARAC>. `ANDOP` keeps the right
;; side's low byte here.
;; See: <CHARAC>, `STRLT3`
ENDCHR = $02

;; A scratch byte.
;;
;; `EDITLN` keeps the crunched line's length here, `ANDOP` zero for AND and nonzero for OR, `ARRAY` the number of
;; subscripts, and `FPDIV` the quotient's bytes still to find.
TMPLOC = $03

;; The IFs still open on the line, which an ELSE counts down.
;;
;; `IF` clears it before skipping a false condition's statements, and `SKPLIN` counts each IF it passes; an ELSE
;; belongs to this IF only when the count is back to zero.
;; See: `IF`, `SKPLIN`
IFCTR = $04

;; Nonzero while DIM makes an array.
;;
;; `DIM` passes 1 to `PTRGT2`, which stores it here; `ARRAY` then makes the array, and raises ?DD ERROR when it
;; exists. `ARRAY` keeps it, with <VALTYP> after it, across the subscripts' evaluation.
;; See: `DIM`, `ARRAY`, <VALTYP>
DIMFLG = $05

;; The type of the value just evaluated: 0 a number, in FPA0, or $FF a string, its descriptor at <FPA0>+2.
;;
;; `EVAL` clears it, <PTRGET> sets it for the variable named, and `PUTNEW` sets it for a string just made.
;; `CKTYPE` and <CKNUM> check it, and `EVLPRC` folds it into the comparison's flags so `RELOP` compares strings.
;; See: `CKTYPE`, <PTRGET>, `EVAL`, `PUTNEW`
VALTYP = $06

;; Set once string space has been collected, so that a second shortage is out of string space.
;;
;; <GETSPA> clears it, and calls <GARBAG> the first time there is not room.
;; See: <GETSPA>, <GARBAG>
GARBFL = $07

;; Nonzero to keep a variable search from finding an array, so that FOR's variable is simple.
;;
;; `FOR` sets it to $80, and <PTRGET> ORs it into the character after the name, so a ( never matches; it then
;; clears it. <RSTSTK> clears it too, and so does SOUND, for no reason the code shows.
;; See: <PTRGET>, `FOR`
ARYDIS = $08

;; Zero while READ takes values, nonzero for INPUT.
;;
;; <INPRD> sets it from A: READ enters with A nonzero. `BADINP` and <INPRD> test it to tell the two apart.
;; See: <INPRD>, `READ`, `BADINP`
INPFLG = $09

;; The relational operators a comparison asks for: bit 0 >, bit 1 =, bit 2 <.
;;
;; `EVLPRC` sets it from <TRELFL> as it applies the comparison, and `RELOP` ANDs the result's bit with it.
;; `SIN` uses it for scratch.
;; See: <TRELFL>, `RELOP`, `EVLPRC`
RELFLG = $0A

;; The next free entry in the string descriptor stack, <STRSTK>.
;;
;; `PUTNEW` pushes a descriptor there, `FRETMS` pops the last, and <RSTSTK> empties the stack. <GARBAG> collects
;; the strings of every entry below it.
;; See: <STRSTK>, <LASTPT>, `PUTNEW`, `FRETMS`
TEMPPT = $0B

;; The last entry pushed on the string descriptor stack.
;;
;; `PUTNEW` sets it, and `FRETMS` pops an entry only when it is this one.
;; See: <TEMPPT>, `PUTNEW`, `FRETMS`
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
;; `FMULT` adds into it through `MULBYT`, and `FPDIV` stores the quotient's bytes; `MOVF2` then moves it into
;; FPA0. `RNDNEW` takes a byte of the product from it.
;; See: `FMULT`, `FPDIV`, `MOVF2`
FPA2 = $13

;; The stack's bottom when it was last checked for room.
;;
;; `CHKMEM` stores S here to compare with; `ARYMUL` uses it for a dimension's size.
;; See: `CHKMEM`
BOTSTK = $17

;; The start of the program, just after the zero byte before it.
;;
;; `COLDST` sets it, at $0601 on 1.0 and $0401 later. <FINDLN>, <LINKLN>, `ERASEP`, <RESTORE>, `GOTO` and the
;; cassette's `CSAVE` and `CLOAD` start from it.
;; See: <VARTAB>, `ERASEP`, <FINDLN>
TXTTAB = $19

;; The start of the simple variables, just past the program.
;;
;; `ERASEP`, `EDITLN` and a CLOAD set it as the program changes size; `CLRSTR` starts the arrays there, and
;; <PTRGET> searches the variables from it to <ARYTAB>.
;; See: <TXTTAB>, <ARYTAB>, <PTRGET>
VARTAB = $1B

;; The start of the arrays, just past the simple variables.
;;
;; `CLRSTR` sets it to <VARTAB>; <PTRGET> moves it up seven bytes for each variable it makes, and `ARRAY` searches
;; the arrays from it to <ARYEND>.
;; See: <VARTAB>, <ARYEND>, `ARRAY`
ARYTAB = $1D

;; The end of the arrays plus one: the start of free memory.
;;
;; `CLRSTR` sets it; <PTRGET> and `ARRAY` move it up as they make variables and arrays. <GETSTK> and `MEM` measure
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
;; <GETSPA> moves it down to make room, <GARBAG> rebuilds it from the strings still in use, and <FRETMP> moves it up
;; when the last string made is freed. `CLRSTR` sets it to <MEMSIZ>.
;; See: <FRETOP>, <MEMSIZ>, <GETSPA>, <GARBAG>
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
;; `ENDPRG` sets it when a program stops, and `CONT` takes it back.
;; See: <OLDPTR>, `ENDPRG`, `CONT`
OLDTXT = $29

;; The binary value of a line number, or another 16-bit number being read.
;;
;; <LINGET> builds a line number here, which <FINDLN>, `GOTO`, `EDITLN` and `LIST` use. <INPRD> keeps the
;; statement's place here while it reads an item, and `ADRBYT` keeps POKE's address.
;; See: <LINGET>, <FINDLN>
BINVAL = $2B

;; Where in the program STOP or BREAK left, for CONT: zero when the program cannot be continued.
;;
;; `ENDPRG` sets it from <TINPTR>, <RSTSTK> clears it, and `CONT` raises ?CN ERROR when it is zero.
;; See: <OLDTXT>, <TINPTR>, `CONT`
OLDPTR = $2D

;; Where the statement being run starts.
;;
;; <NEWSTT> sets it before each statement, and `STOP` when BREAK stops one; `ENDPRG` keeps it for CONT, and
;; `BADINP` goes back to it to run INPUT again after ?REDO.
;; See: <NEWSTT>, <OLDPTR>, `BADINP`
TINPTR = $2F

;; The line number of the DATA statement READ is in.
;;
;; <INPRD> sets it as READ moves from line to line, and `BADINP` reports a syntax error in that line.
;; See: <DATPTR>, <INPRD>
DATTXT = $31

;; Where READ takes its next item: just before the program at first.
;;
;; <RESTORE> sets it, and <INPRD> moves it on after READ (`RESTORE_SET`).
;; See: <DATTXT>, <RESTORE>, `READ`
DATPTR = $33

;; Where INPUT or READ is reading its values.
;;
;; <INPRD> sets it to the line typed or to <DATPTR>, and moves it on after each item.
;; See: <INPRD>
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
;; `LET`, <INPRD> and `NEXT` set it for the variable to store into, and `MOVVAR` and `LETSTR` store there. `FNDFOR`
;; looks for the FOR of the variable here, or with zero sets it to the innermost's.
;; See: `LET`, `MOVVAR`, `FNDFOR`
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
;; `MOVV40` packs FPA0 here: `FADDB` keeps the number it adds a digit to, `ODDPOL` the x its polynomial multiplies
;; by, and `RND` its n. The same bytes are <V41>-<V44> to other routines.
;; See: `MOVV40`, <V41>
V40 = $40

;; Scratch, two bytes: the end a block moves up to.
;;
;; <MOVEUP> moves <V47>..<V43> up to end at it, as `EDITLN`, <PTRGET> and <GARBAG> set them. `ARRAY` keeps the
;; array it makes here, and `CRUNCH` whether it is looking for commands (0) or functions ($FF).
;; See: <MOVEUP>, <V43>, <V47>
V41 = $41

;; Scratch.
;;
;; `CRUNCH` counts the token it is trying here, and keeps the character that ends a quoted string or REM.
;; See: `CRUNCH`
V42 = $42

;; Scratch, two bytes: the end of a block to move up.
;;
;; <MOVEUP> moves the block from <V47> to it. `CRUNCH` uses <V43> as the flag that it is inside a name.
;; See: <MOVEUP>, <V41>, <V47>
V43 = $43

;; Scratch.
;;
;; `CRUNCH` sets it inside DATA, which keeps the rest of the statement as it is.
;; See: `CRUNCH`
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
;; <FOUT> the exponent it shows. <GARBAG> keeps the highest string found.
;; See: <MOVEUP>, <FINDLN>, <V48>
V47 = $47

;; Scratch, two bytes.
;;
;; `FIN` sets it for a negative exponent.
;; See: `FIN`, <V47>
V48 = $48

;; Scratch: nothing in Color BASIC uses it.
V4A = $4A

;; Scratch, two bytes: the descriptor of the string <GARBAG> moves next.
;;
;; See: <GARBAG>
V4B = $4B

;; Scratch, two bytes: a string's descriptor, kept while room is made for a copy.
;;
;; `STRINI` keeps X here, and `LETSTR`, `CAT`, `STRARG` and `SUBSTR` keep the string they are working from.
;; See: `STRINI`, `LETSTR`
V4D = $4D

;; Floating point accumulator 0's exponent: zero for the number zero, and otherwise $80 plus the power of 2.
;;
;; FPA0 is the value most routines work on: an exponent here, a four-byte mantissa at <FPA0> with its top bit set,
;; and a sign at <FP0SGN>. `MOVFM` unpacks a number into it and `MOVMF` packs it; <NORMAL> normalizes it after
;; arithmetic.
;; See: <FPA0>, <FP0SGN>, <FP1EXP>, `MOVFM`, `MOVMF`
FP0EXP = $4F

;; Floating point accumulator 0's mantissa, four bytes, normalized with bit 7 set.
;;
;; `QINT` turns it into a 32-bit integer in place, and `INTCNV` takes its low two bytes as D. A string's value is
;; its descriptor's address, at <FPA0>+2.
;; See: <FP0EXP>, <FP0SGN>, `QINT`
FPA0 = $50

;; Floating point accumulator 0's sign: bit 7 set when negative.
;;
;; `MOVFM` takes it from the packed number's top mantissa bit, and `MOVMF` puts it back. `NEGATE` flips it.
;; See: <FP0EXP>, <FPA0>, `NEGATE`
FP0SGN = $54

;; The coefficients left in a polynomial; the number's sign while `FIN` reads it.
;;
;; `POLY` counts it down. `FIN` sets it for a leading minus sign.
;; See: `POLY`, `FIN`
COEFCT = $55

;; A temporary string descriptor, five bytes: the length, a spare byte, then the text's address.
;;
;; `STRSET` fills it, and `PUTNEW` pushes it onto <STRSTK>. `RELOP` keeps the right string's length and address
;; here while it compares.
;; See: `STRSET`, `PUTNEW`, <STRSTK>
STRDES = $56

;; What fills from the left when a mantissa shifts right: zero, or $FF for a negative integer.
;;
;; `QINT` sets it while it shifts a negative number, and `SHIFTR` fills from it.
;; See: `SHIFTR`, `QINT`
FPCARY = $5B

;; Floating point accumulator 1's exponent: the second operand of arithmetic.
;;
;; `CONUPK` unpacks a number into FPA1, `MOVAF` copies FPA0 into it, and `EVLPRC` pops the left operand into it
;; before an operator's routine runs.
;; See: <FPA1>, <FP1SGN>, <FP0EXP>, `CONUPK`
FP1EXP = $5C

;; Floating point accumulator 1's mantissa, four bytes.
;;
;; `FPDIV` subtracts and shifts it as it divides; `RELOP` holds the left string's descriptor at <FPA1>+2.
;; See: <FP1EXP>, <FP1SGN>
FPA1 = $5D

;; Floating point accumulator 1's sign: bit 7 set when negative.
;;
;; See: <FP1EXP>, <FPA1>
FP1SGN = $61

;; The sign of a result: FPA0's sign EOR FPA1's.
;;
;; `CONUPK` and `EVLPRC` set it; `FPADD` adds in two's complement when it is negative, and `MULDIV` gives it to
;; the product or quotient.
;; See: `CONUPK`, `FPADD`, `MULDIV`
RESSGN = $62

;; The fifth mantissa byte, the bits below FPA0's, kept for rounding.
;;
;; `FPADD`, `FMULT` and `FPDIV` leave their extra bits here, <NORMAL> shifts them in, and `ROUND` rounds on its top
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
;; `LIST` sets it to the range's first line and moves it through the program.
;; See: `LIST`
LSTTXT = $66

;; The line being run, or $FFFF in direct mode.
;;
;; `MAINLP` sets $FFFF, <NEWSTT> each line's number as it reaches it, and `RETURN` and `CONT` the line they go back
;; to. `REPORT` shows it after an error, and INPUT (`INPUT`) is refused in direct mode.
;; See: <NEWSTT>, `MAINLP`, `REPORT`
CURLIN = $68

;; The output device's print zone width.
;;
;; `SETPRM` sets <DEVCFW> to <DEVWID> for the device in <DEVNUM>, and `PRINTL` moves to the next zone with it.
;; See: `SETPRM`, <DEVLCF>, `PRINTL`
DEVCFW = $6A

;; The column of the output device's last print zone: a comma past it starts a new line.
;;
;; See: `SETPRM`, <DEVCFW>, `PRINTL`
DEVLCF = $6B

;; The output device's column.
;;
;; `SETPRM` sets it from the cursor or the printer's carriage; `NEWLIN`, `PRINTL` and TAB( use it.
;; See: `SETPRM`, `NEWLIN`
DEVPOS = $6C

;; The output device's line width; zero for the cassette, which has none.
;;
;; See: `SETPRM`
DEVWID = $6D

;; Nonzero when the output device is the cassette.
;;
;; `SETPRM` sets it. `PRINTL` then ends each item with a carriage return and pads no zones, and <INPRD> reads a
;; whole line as a string.
;; See: `SETPRM`, `PRINTL`
PRTDEV = $6E

;; The device for input and output: 0 the screen, -1 the cassette, -2 the printer; Disk BASIC adds its files.
;;
;; <SETDEV> sets it from a device number, LLIST (`LLIST`) to the printer, and most statements back to the screen
;; when they end. <PUTCHR> and `CONIN` go where it says.
;; See: <SETDEV>, <PUTCHR>, `CONIN`, `SETPRM`
DEVNUM = $6F

;; Nonzero once a cassette file being read has ended.
;;
;; `CONIN` sets it when no characters are left, and <LINEIN> and `MAINLP` then end the line and the load.
;; See: `CONIN`, <LINEIN>, `LDEND`
CINBFL = $70

;; $55 when <RSTVEC> holds a warm start; anything else cold starts on RESET.
;;
;; `COLDST` sets $55, and `CARTGO` clears it, so a ROM pack's RESET cold starts. <WARMCK> checks it.
;; See: <RSTVEC>, <WARMCK>
RSTFLG = $71

;; The warm start's address, whose first instruction must be NOP.
;;
;; `COLDST` points it at <BAWMST>; Extended and Disk BASIC point it at their own.
;; See: <RSTFLG>, <WARMCK>, <BAWMST>
RSTVEC = $72

;; The top of RAM.
;;
;; `COLDST` sets it after testing RAM a byte at a time, and CLEAR (`CLEAR`) cannot raise <MEMSIZ> past it.
;; See: <MEMSIZ>, `COLDST`
TOPRAM = $74

;; The character set the Spanish Dragon 200-E shows text in: 0 its own, or $10 the VDG's.
;;
;; It is bit 4 of PIA 1's port B, the VDG's mode; CLS with a number past 8 changes it.
;; See: `SWAPSET`, `TEXTSCREEN`
CHRSET = $77

;; The cassette file's state: 0 closed, 1 open for input, 2 open for output.
;;
;; `OPENIN` and `WRHDR` open it, <CLSONE> closes it, and `CHKIN`, `CHKOUT` and <PUTCHR> check it.
;; See: <CLSONE>, `CHKIN`, `CHKOUT`
FILSTA = $78

;; The characters in the cassette buffer: left to read, or written so far.
;;
;; `RDDATA` sets it from a data block's length, `CONIN` counts it down and <PUTCHR> up; `WDATBK` writes the block
;; when it fills.
;; See: <CINPTR>, `CONIN`, <PUTCHR>
CINCTR = $79

;; Where the next character comes from, or goes to, in the cassette buffer <CASBUF>.
;;
;; See: <CINCTR>, `EMPTYB`
CINPTR = $7A

;; The cassette block's type: 0 the header, 1 data, $FF the end of the file.
;;
;; `GETBLK` reads it and `SNDBLK` writes it.
;; See: <BLKLEN>, `GETBLK`, `SNDBLK`
BLKTYP = $7C

;; The cassette block's length, 0-255.
;;
;; See: <BLKTYP>, `GETBLK`, `SNDBLK`
BLKLEN = $7D

;; The cassette block's buffer: where `GETBLK` reads and `SNDBLK` writes.
;;
;; `WRBLK` and `SEARCH` set it to <CASBUF>, and CLOAD and CSAVE to the program.
;; See: `GETBLK`, `SNDBLK`
CBUFAD = $7E

;; The cassette block's checksum: the sum of its type, length and data.
;;
;; See: `GETBLK`, `SNDBLK`
CCKSUM = $80

;; A cassette block's error: 0 none, 1 a bad checksum, 2 a byte that did not stay in RAM.
;;
;; `GETBLK` sets it, using it first to count the data bytes, and `RDBLK` returns it.
;; See: `GETBLK`, `RDBLK`
CSRERR = $81

;; The time of a cassette cycle, counted in samples.
;;
;; `CASIN` counts each sample here, and `RDBIT` and `PERCMP` compare it with the limits.
;; See: `CASIN`, `RDBIT`, <CMPMID>
CPERTM = $82

;; A counter for `RDBYTE` and `CASON`.
;;
;; `RDBYTE` counts the bits of a byte here, and `CASON` the pattern of a leader found so far.
;; See: `RDBYTE`, `CASON`
CPULWD = $83

;; The transition the cassette's cycles are timed from: 0 low to high; $A0, or a Dragon's $60, high to low.
;;
;; `CASON` sets it when it finds the leader, and `RDCYC` follows it.
;; See: `CASON`, `RDCYC`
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
;; `SCRCHR` writes there and moves it, `SETCUR` sets it for PRINT @, and `BLINK` blinks the character there.
;; See: `SCRCHR`, `SETCUR`, `BLINK`, <VIDRAM>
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

;; The cursor's blink countdown.
;;
;; `BLINK` counts it down from 50 and inverts the cursor when it reaches zero.
;; See: `BLINK`
BLKCNT = $8F

;; The length of a cassette leader in $55 bytes: 128 on a Dragon 32, and 256 on the others.
;;
;; See: `WRLDR`
SYNCLN = $90

;; The cassette time between a 1 and a 0: a shorter cycle is a 1.
;;
;; See: `RDBIT`
CMPMID = $92

;; The longest half cycle that is 2400 Hz while `CASON` looks for a leader.
;;
;; See: `PERCMP`, <CMP0>
CMP1 = $93

;; The longest half cycle that is 1200 Hz while `CASON` looks for a leader: a longer one starts the count again.
;;
;; See: `PERCMP`, <CMP1>
CMP0 = $94

;; How long the cassette motor takes to come up to speed, in `WAITX`'s loops, two bytes.
;;
;; See: `MOTORGO`
MOTDLY = $95

;; How long a key must stay down to count, in `WAITX`'s loops, two bytes.
;;
;; See: `KEYIN`
KEYDLY = $97

;; The printer's print zone width.
;;
;; See: `SETPRM`, <LPTLCF>
LPTCFW = $99

;; The column of the printer's last print zone.
;;
;; See: `SETPRM`, <LPTCFW>
LPTLCF = $9A

;; The printer's line width: a line that reaches it ends.
;;
;; See: `PRINTR`, `SETPRM`
LPTWID = $9B

;; The printer's carriage position.
;;
;; See: `PRINTR`, `SETPRM`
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
;; `COLOR` and DRAW's C set it, and `PMOD` and `GRINIT` set 3. `SETWORK` draws in it for PSET and LINE ...,PSET.
;; See: <BAKCOL>, `COLOR`, `SETWORK`
FORCOL = $B2

;; The background color, as a pixel's bits.
;;
;; `COLOR` sets it and `PMOD` clears it; PCLS fills with it, and PRESET draws in it.
;; See: <FORCOL>, `COLOR`, `PCLS`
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
;; `XVEC18` sets it to the screen's middle, 128; `LINE` sets it to each line's end, and `DRAWTO` to each move's.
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
;; `XVEC18` sets the middle volume, and PLAY's V command a new one, with <VOLLOW> after it.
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

;; <DSKCON>'s operation, 0 to 7: 0 restores the head to track 0, 1 seeks, 2 reads a sector, 3 writes one and
;; checks it, 4 writes one, 5 writes a track, 6 reads a sector's address, and 7 checks that a sector can be read.
;;
;; <DSKVAR> points programs at this and the five arguments after it.
;; See: <DSKCON>, <DSKOPS>
DCOPC = $EA

;; The drive, 1 to 4.
;; See: <DSKCON>
DCDRV = $EB

;; The track, from 0.
;; See: <DSKCON>
DCTRK = $EC

;; The sector, from 1. One past <SIDSEC> is on the second side.
;; See: <DSKCON>
DSEC = $ED

;; Where the sector's data goes to or comes from.
;; See: <DSKCON>
DCBPT = $EE

;; <DSKCON>'s status: 0 when it worked, or the controller's error bits; or $FC for an operation there is not, $FD
;; for a drive there is not, $FE when the controller did not answer, and $FF when the head is on the wrong track.
;; See: <DSKERR>
DCSTA = $F0

;; The number of the file control block in use, from 0.
;; See: <FCBADR>
CURFCB = $F1

;; The bytes FWRITE has put in its buffer, or DSKINIT's count of tracks.
;; See: <PUTDSK>, <DSKINI>
BUFPOS = $F2

;; The bytes left of the length after FOR in FREAD, FLREAD and FWRITE, or the side DSKINIT is formatting.
;; See: <FILOPT>, <RECFLG>
RECLFT = $F3

;; Nonzero when FREAD, FLREAD or FWRITE has a FOR; and DSKINIT's sides: 0 for one, 1 for two, and $FF for two
;; with 80 tracks.
;; See: <FILOPT>, <DSKINI>
RECFLG = $F4

;; What <RDWFIL> does: 0 reads, 1 writes, and $FF checks that what was written can be read.
IOMODE = $F5

;; Nonzero while the disk's data is changing, so that the interrupt handler leaves the motors on and the buffers
;; alone.
;; See: <DOSIRQ>
DSKBSY = $F6

;; The sector <DSKCON> gave the controller, which it checks before each try.
SECWNT = $F8

;; Holds $67 after an accent on the Spanish Dragon 200-E's keyboard, until `ACCENTED` stores what followed it.
;;
;; It is also <CURCHR>, which `CURSWAP` changes when the cursor moves.
;; See: `KEYIN`, `ACCENTED`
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
;; See: `CURSWAP`, `CLS`
CURBLK = $FD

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
;; <XIRQSV> counts it up, `TIMEQ` sets it and `TIMER` reads it.
;; See: <XIRQSV>, `TIMER`
TIMVAL = $0112

;; USR's JMP: ?FC ERROR in Color BASIC. Extended BASIC keeps TIMER here instead.
;;
;; See: `PG1IMG`
USRJMP = $0112

;; The random number seed, five bytes: RND's last number.
;;
;; See: `RND01`, `RNDNEW`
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

;; The last key `KEYIN` found, on a Dragon 64; zero once no key is down.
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
;; their words and their routines. `GONE2`, `EVAL_FN`, `CRUNCH` and `DETOK` walk them, so a later ROM adds its
;; words by filling its own table.
;; See: `COMWRD`, `COMDSP`, `FUNWRD`, `FUNDSP`, `GONE2`, `CRUNCH`
COMVEC = $0120

;; The addresses USR0 to USR9 call, ten of two bytes.
;;
;; `COLDST` sets them all to ?FC ERROR, `DEFUSR` sets one, and <USRADR> points here.
;; See: <USRADR>, `DEFUSR`
USR0 = $0134

;; Nonzero when the printer goes to a new line by itself after <LPTWID> characters, so `PRINTR` sends no end of
;; line then.
;;
;; See: `PRINTR`
LPTAUTO = $0148

;; The keyboard's case: nonzero for upper case, zero for lower case without SHIFT.
;;
;; `KEYIN` complements it for SHIFT-0, or SHIFT-ENTER on the 200-E.
;; See: `KEYIN`
CASFLG = $0149

;; The bytes that end a line on the printer: how many in the first, then up to six, to $0150.
;;
;; `LPTNL` sends them. One is sent, a carriage return, until a program changes the count.
;; See: `LPTNL`
LPTEOLN = $014A

;; The keyboard's rows with every column strobed, as the last scan with a change read them.
;;
;; `KEYIN` stops at once when they have not changed.
;; See: `KEYIN`, <KEYBUF>
KEYROW = $0151

;; The keyboard's columns as the last scan saw them, eight bytes.
;;
;; `KEYIN` compares each column with its byte here to find a key newly pressed.
;; See: `KEYIN`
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
;; See: <OPEN>, `COLDST`
RVEC0 = $015E

;; Inherit: <RVEC0>
;; Called by <SETDEV>, to check a device number.
RVEC1 = $0161

;; Inherit: <RVEC0>
;; Called by `SETPRM`, to set the print parameters.
RVEC2 = $0164

;; Inherit: <RVEC0>
;; Called by <PUTCHR>, for console out.
RVEC3 = $0167

;; Inherit: <RVEC0>
;; Called by `CONIN`, for console in.
RVEC4 = $016A

;; Inherit: <RVEC0>
;; Called by `CHKIN`, to check an input device.
RVEC5 = $016D

;; Inherit: <RVEC0>
;; Called by `CHKOUT`, to check an output device.
RVEC6 = $0170

;; Inherit: <RVEC0>
;; Called by `CLSALL`, to close every file.
RVEC7 = $0173

;; Inherit: <RVEC0>
;; Called by <CLSONE>, to close one file.
RVEC8 = $0176

;; Inherit: <RVEC0>
;; Called by `PRINTL`, for PRINT, or in a Dragon's BASIC by `GONE2`, before each statement.
RVEC9 = $0179

;; Inherit: <RVEC0>
;; Called by <INPRD>, for INPUT.
RVEC10 = $017C

;; Inherit: <RVEC0>
;; Called by `CHKBRK`, for the BREAK check.
RVEC11 = $017F

;; Inherit: <RVEC0>
;; Called by <LINEIN>, as it reads a line.
RVEC12 = $0182

;; Inherit: <RVEC0>
;; Called by `LDEND`, as loading a program in text ends.
RVEC13 = $0185

;; Inherit: <RVEC0>
;; Called by <EOF>.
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
;; Called by <RUN>.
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
;; Called by `CLS`.
RVEC22 = $01A0

;; Inherit: <RVEC0>
;; Called by `CRUNCH`; Extended BASIC checks for RENUM's tokens.
RVEC23 = $01A3

;; Inherit: <RVEC0>
;; Called by `DETOK`; Extended BASIC uses it for GET and PUT.
RVEC24 = $01A6

;; The string descriptor stack: eight entries of five bytes, for the strings an expression makes.
;;
;; `PUTNEW` pushes onto it at <TEMPPT>, raising ?ST ERROR when it is full, and <RSTSTK> empties it.
;; See: <TEMPPT>, <LASTPT>, `PUTNEW`, <STRDES>
STRSTK = $01A9

;; The cassette file name: its length, then the name padded with spaces to eight characters.
;;
;; `GETNAM` reads it; `WRHDR` writes it into a header, and `SEARCH` looks for it.
;; See: `GETNAM`, `SEARCH`, <CASBUF>
CFNBUF = $01D1

;; The cassette buffer, 256 bytes: a data block, or a header.
;;
;; A header holds the file's name in its first eight bytes, then its type (0 a BASIC program, 1 data, 2 machine
;; language), the text flag, the gap flag, and for machine language its start and load addresses.
;; See: <CFNBUF>, `WRHDR`, `SEARCH`, `RDDATA`
CASBUF = $01DA

;; The two bytes before the line input buffer, where `EDITLN` puts a new line's number.
;;
;; `EDITLN` copies the line into the program from <LINHDR>-2, with its link and number before the text.
;; See: <LINBUF>, `EDITLN`
LINHDR = $02DA

;; The line input buffer: <LINEIN> reads a line here, and `CRUNCH` crunches it in place.
;;
;; `DETOK` also expands a program line here for LIST.
;; See: <LINEIN>, `CRUNCH`, `DETOK`, <LBUFMX>
LINBUF = $02DC

;; Where a number is turned into text, for PRINT and STR$.
;;
;; <FOUT> writes the text from <STRBUF>+3.
;; See: <FOUT>, `STR`
STRBUF = $03D7

;; How long the Dragon 64 waits after a line on the printer, two bytes: zero, or a number of `BLINK_WAIT`'s waits.
;;
;; See: `LPTNL_NEXT`
LPTDLY = $03FD

;; The Dragon 64's printer port: zero for the parallel port, and anything else for the serial port.
;;
;; See: `LPTSND`
LPTPORT = $03FF

;; The text screen, 32 by 16 characters, $0400-$05FF.
;;
;; The screen stores text as the VDG shows it: $40-$7F normal and $00-$3F inverse, and graphics characters with
;; bit 7 set. `SCRCHR` writes it, <CLRSCN> clears it and `GRCELL` finds a graphics block in it.
;; See: `SCRCHR`, <CLRSCN>, <CURPOS>
VIDRAM = $0400

;; Nonzero once <DSKTRY> has started again after a drive that was not ready.
DSKRST = $0600

;; The stack pointer <ALCSEC> returns with, two bytes.
ALCSTK = $0601

;; An error code kept over a call, or where in <LINBUF> FREAD's item starts.
;; See: <BAKXFR>, <REDITM>
SAVERR = $0603

;; The bytes in <LINBUF> that FREAD has not used.
;; See: <REDITM>
REDCNT = $0604

;; Counts down to turning the motors off, at each field sync interrupt.
;; See: <DOSIRQ>, <SELDRV>
MOTCNT = $0605

;; 2 for the disk's second side, which goes in a controller's command, else 0. SuperDOS leaves it 0, as Tandy's
;; controller has the side in <DSKREG>.
SIDSEL = $0606

;; What <DSKREG> is to have, but for write precompensation, which <PRECMP> adds without keeping it here, and in SuperDOS
;; bit 7, which halts the processor in an operation.
DRGRAM = $0607

;; Nonzero when what is written is read back to check it, which VERIFY ON sets.
VERFLG = $0608

;; The controller's status bits that are errors for the operation at hand. Bit 7 also asks <DSKCON> to check a
;; sector it wrote.
STAMSK = $0609

;; The drive a command without one uses, which DRIVE sets.
DEFDRV = $060A

;; FWRITE's buffer: its descriptor's address.
WRTBUF = $060B

;; AUTO's line number, less <AUTINC>.
AUTNUM = $060D

;; AUTO's increment.
AUTINC = $060F

;; Nonzero when LOAD goes on to run what it loads; also the count of the bytes in <LINBUF> from where FREAD's item
;; starts.
;; See: <LOADFL>, <REDITM>
RUNFLG = $0611

;; Nonzero for FLREAD, whose strings a comma or colon does not end.
LINFLG = $0612

;; Nonzero while AUTO numbers lines.
AUTFLG = $0613

;; Nonzero when an error goes to the line in <ERRDST>, which ERROR GOTO sets.
ERRFLG = $0614

;; The line ERROR GOTO names.
ERRDST = $0615

;; The line of the last error, for ERL.
ERRLIN = $0617

;; The code of the last error, for ERR.
ERRCOD = $0619

;; The drives' descriptors, from drive 1's, laid out from <DRVDIR>.
;; See: <DRVINF>
DRVTAB = $061C

;; The sector buffers' descriptors, laid out from <BUFSEC>.
BUFTAB = $0634

;; A file's name as <PRSNAM> leaves it: eight characters, zeros after a shorter name. Also the header of a file
;; being loaded or saved, and SAVE's addresses.
;; See: <HDRMRK>
NAMBUF = $0650

;; The name's extension, three characters.
NAMEXT = $0658

;; The name's drive.
NAMDRV = $065B

;; The directory sector <OPNFIL> is searching.
SCNSEC = $065C

;; The end of the entries in that sector.
SCNEND = $065E

;; The directory sectors <OPNFIL> has left to search, or whether <PRSNAM> has seen the extension's dot.
SCNCNT = $0660

;; The bytes <RDWFIL> has left to move.
IOCNT = $0661

;; Where in a sector <RDWFIL> starts.
IOPOS = $0663

;; The position FROM gives, or without it the file's end, three bytes: where FWRITE writes, and with FROM where FREAD
;; and FLREAD start.
RECPOS = $0664

;; The descriptor of <RDWFIL>'s buffer.
IOBUF = $0667

;; The sector of the file <RDWFIL> is at.
IOSEC = $0669

;; The sectors in the file's extents up to and with the one <FNDEXT> is at.
EXTSEC = $066B

;; The sector of the file <FNDEXT> looks for.
EXTWNT = $066D

;; The directory sector being searched or read.
DIRSEC = $066F

;; Where <WRTFIL> writes from.
WRTADR = $0671

;; The bytes <WRTFIL> writes.
WRTCNT = $0673

;; The position <WRTFIL> writes at, three bytes.
WRTPOS = $0675

;; The address of the file control block <CREFIL> was given.
CREFCB = $0678

;; The new file's extension, while <CREFIL> uses <NAMEXT> for BAK, three bytes.
CREEXT = $067A

;; The number of the file control block <CREFIL> was given. In SuperDOS also nonzero while <FNDDIR> has the first
;; entry to leave.
CRENUM = $067D

;; <FNDDIR>'s count of entries, or whether FREAD has a FROM.
;; See: <FNDDIR>, <FILOPT>
SCNFLG = $067E

;; The descriptor of the buffer with the directory entry <GETDIR> read.
DIRBUF = $067F

;; The number of the directory entry <OPNFIL> is at.
SCNNUM = $0681

;; The number of the directory entry whose extents <FNDEXT> is at.
EXTDIR = $0682

;; The addresses of USR0 to USR9, ten of two bytes, which the cold start moves here to make room for the command
;; tables.
;; See: <DKINIT>
DOSUSR = $0683

;; Nonzero at a drive's number, 1 to 4, once <DRVINF> has read what disk is in it.
DRVVAL = $0696

;; The track each drive's head is on, at its number.
DR0TRK = $069A

;; Each drive's step rate, at its number: the low bits of the controller's restore and seek commands. The cold
;; start sets 2.
STPRAT = $069E

;; The tracks on each drive's disk, at its number.
DRVTRK = $06A2

;; The sectors on a track of each drive's disk, both sides, at its number.
DRVSEC = $06A6

;; Which directory sectors have changed: at a sector's number, a bit for each drive, bit 0 for drive 1.
;; See: <DIRSYN>, <PUTBUF>
DIRCHG = $06AA

;; The file control blocks, laid out from <FCBNAM>.
FCBTAB = $06BD

;; The four sector buffers, 256 bytes each, up to BASIC's graphics pages at $0C00.
SECBUF = $0800

;; Where BOOT loads another system. It starts with "OS", and the code to run follows.
;; See: <BOOT>
BOOTAD = $2600

;; Where Extended Color BASIC's ROM starts, when one is fitted: it begins with EX.
;;
;; `COLDST` looks for EX here and, when it finds it, jumps to the ROM's start after it, $8002, so Extended BASIC
;; signs on instead.
;; See: `COLDST`
EXBAS = $8000

;; Inherit: <DragonBasic:ERRTAB>
ERRTAB = $82A9

;; Inherit: <DragonBasic:MOVEUP>
MOVEUP = $831C

;; Inherit: <DragonBasic:GETSTK>
GETSTK = $8331

;; Inherit: <DragonBasic:OMERR>
OMERR = $8342

;; Inherit: <DragonBasic:ERROR>
ERROR = $8344

;; prints the error whose name is at X+B, and stops
ERROR_SHOW = $835E

;; Inherit: <DragonBasic:OKPRMT>
OKPRMT = $8371

;; where <LINEIN> returns to in the direct-mode loop
MAINLP_LINE = $837D

;; Inherit: <DragonBasic:LINKLN>
LINKLN = $83ED

;; Inherit: <DragonBasic:FINDLN>
FINDLN = $83FF

;; Inherit: <DragonBasic:CLRVAR>
CLRVAR = $841F

;; `CLRSTR` by way of its hook
CLRHOOK = $8424

;; Inherit: <DragonBasic:RSTSTK>
RSTSTK = $8434

;; Inherit: <DragonBasic:NEWSTT>
NEWSTT = $849F

;; the statement loop's return from a statement
GONE_NEWSTT = $84DA

;; calls the routine for the command in A, from the table at X
GONE_DISPATCH = $84ED

;; Inherit: <DragonBasic:RESTORE>
RESTORE = $8514

;; Inherit: <DragonBasic:ISCNTC>
ISCNTC = $851B

;; <ISCNTC>'s wait for a key, after SHIFT-@
ISCNTC_PAUSE = $852B

;; Inherit: <DragonBasic:RUN>
RUN = $85A5

;; GOTO's search from the program's start, for the line in <BINVAL>
GOTO_START = $85E7

;; Inherit: <DragonBasic:SETPTR>
SETPTR = $85EE

;; Inherit: <DragonBasic:LINGET>
LINGET = $869A

;; Inherit: <DragonBasic:INPRD>
INPRD = $877A

;; <INPRD> with its next item just past X
INPRD_ITEM = $879A

;; Inherit: <DragonBasic:CKNUM>
CKNUM = $8874

;; Inherit: <DragonBasic:CKSTR>
CKSTR = $8877

;; Inherit: <DragonBasic:TMERR>
TMERR = $8882

;; Inherit: <DragonBasic:FRMEVL>
FRMEVL = $8887

;; Inherit: <DragonBasic:SYNCOM>
SYNCOM = $89AA

;; Inherit: <DragonBasic:SYNCHR>
SYNCHR = $89AC

;; Inherit: <DragonBasic:SNERR>
SNERR = $89B4

;; Inherit: <DragonBasic:PTRGET>
PTRGET = $8A94

;; Inherit: <DragonBasic:FCERR>
FCERR = $8B8D

;; Inherit: <DragonBasic:GIVABF>
GIVABF = $8C37

;; Inherit: <DragonBasic:STRSPA>
STRSPA = $8C52

;; Inherit: <DragonBasic:GETSPA>
GETSPA = $8CB3

;; Inherit: <DragonBasic:GARBAG>
GARBAG = $8CD7

;; Inherit: <DragonBasic:FRESTR>
FRESTR = $8D9A

;; Inherit: <DragonBasic:FRETMP>
FRETMP = $8D9F

;; Inherit: <DragonBasic:FIRSTC>
FIRSTC = $8DEA

;; Inherit: <DragonBasic:GETBYT>
GETBYT = $8E51

;; Inherit: <DragonBasic:COMBYT>
COMBYT = $8E7E

;; Inherit: <DragonBasic:GETADR>
GETADR = $8E83

;; Inherit: <DragonBasic:PRINT>
PRINT = $903D

;; Inherit: <DragonBasic:PRNTCR>
PRNTCR = $90A1

;; Inherit: <DragonBasic:STROUT1>
STROUT1 = $90E5

;; Inherit: <DragonBasic:OUTSPC>
OUTSPC = $90F5

;; Inherit: <DragonBasic:OUTQST>
OUTQST = $90F8

;; Inherit: <DragonBasic:NORMAL>
NORMAL = $9165

;; Inherit: <DragonBasic:LINPRT>
LINPRT = $957A

;; Prints the number in <FP0EXP> and the bytes after it, without the space before it that PRINT shows.
LINPRT_FOUT = $9582

;; Inherit: <DragonBasic:FOUT>
FOUT = $9587

;; Inherit: <DragonBasic:NODIRECT>
NODIRECT = $9C76

;; Inherit: <DragonBasic:XIRQSV>
XIRQSV = $9D3D

;; LINE INPUT, once its line is in <LINBUF>: puts it in the variable
LINEINPUT_VARIABLE = $9DD9

;; Inherit: <DragonBasic:PIXMASK2>
PIXMASK2 = $A66B

;; `GRINIT` with the graphics pages at the page in A
GRINIT_PAGES = $AA87

;; Inherit: <DragonBasic:WARMCK>
WARMCK = $B39B

;; Inherit: <DragonBasic:BAWMST>
BAWMST = $B44F

;; Inherit: <DragonBasic:SIGNON>
SIGNON = $B4B3

;; Inherit: <DragonBasic:INCHR>
INCHR = $B505

;; Inherit: <DragonBasic:PUTCHR>
PUTCHR = $B54A

;; Inherit: <DragonBasic:LINEIN>
LINEIN = $B5C6

;; LINEIN with a character in A and one more than its count in B
LINEIN_READ = $B5D3

;; Inherit: <DragonBasic:CLSONE>
CLSONE = $B663

;; Inherit: <DragonBasic:MOVEXU>
MOVEXU = $B7CC

;; Inherit: <DragonBasic:COMDEV>
COMDEV = $B7D4

;; Inherit: <DragonBasic:SETDEV>
SETDEV = $B7E0

;; where <SETDEV> goes on after its hook
SETDEV_HOOKED = $B7EE

;; Inherit: <DragonBasic:EOF>
EOF = $B800

;; Inherit: <DragonBasic:OPEN>
OPEN = $B828

;; OPEN from its file's name on, with the mode on the stack
OPEN_NAME = $B835

;; Inherit: <DragonBasic:FMERR>
FMERR = $B848

;; Inherit: <DragonBasic:DNERR>
DNERR = $B851

;; Inherit: <DragonBasic:CLRSCN>
CLRSCN = $BA77

;; Inherit: <DragonBasic:SNDOFF>
SNDOFF = $BAC3

;; selects the sound's source in B and turns the sound on
AUDIO_SELECT = $BAED

;; Inherit: <DragonBasic:MOTORSTOP>
MOTORSTOP = $BDDC

;; Inherit: <DragonBasic:SNDBYTE>
SNDBYTE = $BE12

DOSBAS = $C000

;; Where a ROM pack in the cartridge port starts.
;;
;; `CARTGO` jumps here when the cartridge's interrupt starts the pack (`FIRQSV`).
;; See: `CARTST`, `CARTGO`
ROMPAK = $C000

;; Starts DragonDOS: BASIC's cold start jumps here, at <DOSBAS>+2, when it finds this ROM.
DKCOLD = $C002

;; Where DSKCON is, for programs to call it through: JSR [DCNVEC].
DCNVEC = $C004

;; Where DSKCON's arguments are: <DCOPC> and the five bytes after it.
DSKVAR = $C006

;; Where the file and disk routines are, for programs.
DOSVEC = $C008

;; Starts DragonDOS: clears its RAM, moves the graphics pages past it, adds its commands and hooks to BASIC, and
;; signs on. In DragonDOS, a ROM at <ROMEXT> that starts with "EI" starts instead of the sign-on.
DKINIT = $C02A

DKINIT_CLEAR = $C02F

DKINIT_COPY = $C049

DKINIT_COPIED = $C054

DKINIT_USR = $C064

DKINIT_HOOK = $C078

;; Puts the disks back to their state at power on: stops the controller, and forgets the drives' directories, the
;; open files and what is in the buffers. What was not written yet is lost.
DOSRST = $C09D

DOSRST_CLEAR = $C0BC

DOSRST_BUFFER = $C0CB

;; Keeps the motors on, and waits about half a second for them to come up to speed if they were off.
;;
;; In:   A = the field sync interrupts to keep them on for
;; Out:  MOTCNT = A
SPIN_UP = $C0DD

SPIN_UP_WAIT = $C0E9

SPIN_UP_RETURN = $C0ED

;; Reads the address of the next sector to pass the head, six bytes. Nothing here uses it.
RDADDR = $C0F8

;; Writes a track, formatting it. See: <DSKTRY>
WRTTRK = $C0FB

;; Writes a sector without checking it. See: <DSKTRY>
WRTSCT = $C0FE

;; Writes a sector, then checks that it can be read if VERIFY is on or it is the directory's. See: <DSKTRY>
WRTCHK = $C101

;; Reads a sector. See: <DSKTRY>
REDSCT = $C104

;; Does an operation at <DCTRK>, moving the head there, and tries again when it fails: as it is, then by way of
;; track 0, then by way of the next track. A drive that is not ready gets one more round of tries, and a write protected
;; directory's track is tried at its copy's track instead.
;;
;; In:   B = the operation, as <DCOPC>, DCDRV, DCTRK, DSEC, DCBPT = its arguments
;; Out:  B = 0, zero set and carry clear when it worked, else the error's code and carry set
DSKTRY = $C106

DSKTRY_ROUND = $C10D

DSKTRY_AGAIN = $C111

DSKTRY_ERROR = $C11D

DSKTRY_RESTORE = $C132

DSKTRY_FAILED = $C13A

DSKTRY_PROTECTED = $C148

DSKTRY_RESTART = $C152

DSKTRY_FAIL = $C156

DSKTRY_DONE = $C159

DSKTRY_EXIT = $C15A

;; Checks that the sector at <DSEC> can be read. See: <DSKCON>
CHKSCT = $C15E

;; Moves the head to <DCTRK>. See: <DSKCON>
SEEK = $C161

;; Moves the head to track 0, and makes <DCTRK> 0. See: <DSKCON>
RESTOR = $C164

;; Does the disk operation in B. See: <DSKCON>
DSKOP = $C166

;; Does the disk operation in <DCOPC>, with interrupts off, trying it three times: programs call it through
;; <DCNVEC>. Sectors move a byte at a time. DragonDOS waits for each with SYNC, which the controller's DRQ ends as
;; FIRQ; SuperDOS has <DSKREG> halt the processor until DRQ.
;;
;; When the controller ends the operation its NMI comes to <DOSNMI>, which returns here with the status. A write
;; with <WRTCHK_OP>'s status mask reads the sector back if VERIFY is on, or always on the directory's tracks.
;;
;; In:   DCOPC = the operation, DCDRV, DCTRK, DSEC, DCBPT = its arguments
;; Out:  B = 0 and carry clear when it worked, else the error's code and carry set, DCSTA = the status
DSKCON = $C168

DSKCON_DRIVE = $C178

DSKCON_OPERATION = $C180

DSKCON_REFUSE = $C182

DSKCON_START = $C18B

DSKCON_PIA = $C18E

DSKCON_SIDE1 = $C1B9

DSKCON_SIDE = $C1BB

DSKCON_TRY = $C1C7

DSKCON_STATUS = $C1E5

DSKCON_ERROR = $C1F6

DSKCON_WORKED = $C1FA

DSKCON_CHECK = $C210

DSKCON_TRIED = $C213

DSKCON_TRACK = $C235

DSKCON_RESTORE = $C23A

DSKCON_DONE = $C24D

;; Turns <DCSTA> into an error's code: the highest of the controller's bits that <STAMSK> left picks one, from ?WP ERROR
;; for bit 6 to ?LD ERROR for bit 2. Bit 7, not ready, which only the mask of a checked write leaves, gives ?? ERROR.
;;
;; Out:  B = the code, carry set
DSKERR = $C252

DSKERR_DRIVE = $C260

DSKERR_TIMEOUT = $C268

DSKERR_TRACK = $C270

DSKERR_STATUS = $C278

DSKERR_BIT = $C27D

DSKERR_UNKNOWN = $C285

DSKERR_RETURN = $C287

DSKCON_RETURN = $C289

;; Selects <DCDRV>, turns the motors on, and tells the controller which track the drive's head is on.
;;
;; Out:  carry = set for a drive but 1 to 4, except 0 in SuperDOS, which makes it 1
SELDRV = $C28A

SELDRV_BAD = $C29A

;; Returns: the hooks DragonDOS does not use point here.
DOSRTS = $C29C

SELDRV_ZERO = $C29D

SELDRV_LATCH = $C29F

;; Restores the head to track 0. <DSKCON> calls each operation through <DSKOPS> with the direct page at $FF00.
;;
;; In:   X = the buffer, Y = 0, the count for waiting
;; Out:  A = the controller's status and carry clear, or $FE and carry set when it did not answer
RESTOR_OP = $C2C7

;; Moves the head to <DCTRK>, unless it is there. See: <RESTOR_OP>
SEEK_OP = $C2CD

SEEK_OP_GO = $C2DB

SEEK_OP_COMMAND = $C2DF

SEEK_OP_WAIT = $C2EE

;; Reads a sector's address. See: <RESTOR_OP>
RDADDR_OP = $C2F6

;; Reads a sector. See: <RESTOR_OP>
REDSCT_OP = $C2F9

REDSCT_OP_WAIT = $C309

REDSCT_OP_BYTE = $C311

;; Reads a sector without keeping it, but for its first two bytes, which go in <FP0EXP> for <BOOT>. See:
;; <RESTOR_OP>
CHKSCT_OP = $C319

CHKSCT_OP_WAIT = $C32A

;; Stops an operation the controller has not ended. See: <RESTOR_OP>
DSKOP_TIMEOUT = $C334

CHKSCT_OP_READ = $C340

CHKSCT_OP_BYTE = $C34C

;; Gives the value for <DSKREG> that halts the processor until the controller has or wants a byte.
;;
;; Out:  A = <DRGRAM> with bit 7 set
HALTED = $C352

;; Writes a sector. See: <RESTOR_OP>
WRTSCT_OP = $C358

;; Writes a sector, with bit 7 of the status mask set, which has <DSKCON> check it. See: <RESTOR_OP>
WRTCHK_OP = $C35B

WRTSCT_OP_GO = $C35D

WRTSCT_OP_WAIT = $C36D

WRTSCT_OP_BYTE = $C377

;; Writes a track. The buffer has groups of three bytes: a count, a byte to write that many times, 0 for 256, and a
;; byte to write once. See: <RESTOR_OP>
WRTTRK_OP = $C37F

WRTTRK_OP_GROUP = $C391

WRTTRK_OP_BYTE = $C393

;; Sets write precompensation past track 16. In SuperDOS it lasts only until an operation puts `HALTED`'s value, which
;; doesn't have it, in the latch: after a sector's first byte, or before a track's.
PRECMP = $C39E

PRECMP_OFF = $C3AB

PRECMP_SET = $C3B0

;; Runs DSKINIT [drive[,sides[,tracks]]]: formats a disk, 1 side and 40 tracks unless told, reads each sector back,
;; and writes an empty directory on tracks 20 and 16.
;;
;; In DragonDOS a disk with one side and 80 tracks gets a map with only its first 40 tracks free, as <MAKMAP> goes by
;; the sides.
;;
;; Errors: ?FC ERROR for zero sides or tracks, ?PR ERROR for others but 1 or 2 sides or 40 or 80 tracks, ?DN ERROR for a
;;       drive <GETDRV> doesn't take
DSKINI = $C3B4

DSKINI_PR = $C3D6

DSKINI_DEFAULT = $C3D9

DSKINI_SIDE = $C3DE

DSKINI_TRACKS = $C3E0

DSKINI_GO = $C3E2

DSKINI_TRACK = $C400

DSKINI_NEXT = $C41F

DSKINI_CHECK = $C42C

DSKINI_CLEAR = $C441

;; Makes the free sector map in <SECBUF> and the buffer after it, and writes it as sectors 1 and 2 of a track.
;;
;; In:   A = the track
DSKINI_MAP = $C45A

DSKINI_WRITE = $C460

DSKINI_ERROR = $C471

DSKINI_ENTRIES = $C474

DSKINI_ENTRY = $C47B

;; Writes the directory entries' sectors, 3 to 18, on <DCTRK>, all alike.
DSKINI_SECTORS = $C489

DSKINI_SECTOR = $C48E

;; Makes a free sector map in <SECBUF> and the buffer after it: every sector free but the first
;; 18 of tracks 20 and 16, which on a disk with two sides leaves their second side free.
MAKMAP = $C49B

MAKMAP_DISK = $C4A7

DSKINI_COMPLEMENT = $C4BC

MAKMAP_FREE = $C4C7

MAKMAP_FREE_MORE = $C4D8

MAKMAP_TWO = $C4DD

MAKMAP_USED = $C4E0

MAKMAP_TRACK = $C4E8

;; Checks that each sector of <DCTRK> can be read, on both sides if there are two.
CHKTRK = $C4F2

CHKTRK_SIDE = $C4FA

CHKTRK_SECTOR = $C4FC

CHKTRK_DONE = $C508

;; Makes the image of a track to format, for <WRTTRK_OP>, at <DCBPT>: 18 sectors in the order of <SECORD>.
;;
;; In:   DCTRK = the track, RECLFT = the side, 0 or 1
MAKTRK = $C509

MAKTRK_SECTOR = $C516

MAKTRK_COPY = $C537

;; Reads a comma and a number from 1 to 255, if the statement goes on.
;;
;; Out:  B = the number and zero clear, or zero set at the statement's end
GETOPT = $C53A

;; Runs BACKUP [drive[ TO drive[,sides[,tracks]]]]: copies a disk sector by sector, with as much memory as is free
;; at a time, asking for the disks in turn when both are in one drive.
;;
;; U points at 16 bytes on the stack: for each disk its drive, track, sector, message and buffer, laid out from
;; <BAKDRV>, then the sectors on a track and the pages of buffer.
;;
;; Errors: ?OM ERROR with less than a page free, ?FC ERROR for zero sides or tracks, ?SN ERROR for others but
;;       1 or 2 sides or 40 or 80 tracks
BACKUP = $C544

BACKUP_SN = $C5B3

BACKUP_TWO = $C5B6

BACKUP_TRACKS = $C5BC

BACKUP_EIGHTY = $C5CB

BACKUP_START = $C5CF

BACKUP_SOURCE = $C5D0

BACKUP_SECTOR = $C5D6

BACKUP_DONE = $C5DF

BACKUP_READ = $C5E0

BACKUP_READ_ONE = $C5F2

;; Writes the sectors BACKUP has read to the other disk.
;;
;; In:   A = how many, U = BACKUP's 16 bytes
;; Out:  A = 0
BAKFLS = $C5F9

BAKFLS_SECTOR = $C602

BAKFLS_DONE = $C607

;; Reads or writes BACKUP's next sector, and moves on to the one after it. When a read fails, DragonDOS writes the
;; sectors before it first.
;;
;; In:   B = <DSKTRY>'s operation, X = the disk's part of BACKUP's 16 bytes, U = those bytes
BAKXFR = $C608

BAKXFR_ERROR = $C62B

BAKXFR_NEXT = $C631

BAKXFR_PAGE = $C63F

;; Asks for BACKUP's source or destination disk and waits for a key, when they share a drive.
;;
;; In:   X = the disk's part of BACKUP's 16 bytes, U = those bytes
BAKASK = $C643

;; Reads a number from 1 to 255.
;;
;; Out:  B = the number, zero clear
;; Keeps: Y, U
;; Errors: ?FC ERROR for zero
GETNZB = $C663

GETNZB_DONE = $C66E

;; Runs a DragonDOS command, for <GONE_DISPATCH>, or hands its token to the cartridge after this one's table.
;;
;; In:   A = the token
DOSCMD = $C670

DOSCMD_SN = $C67A

DOSCMD_OURS = $C67D

DOSCMD_NEXT = $C687

;; Runs a DragonDOS function, or hands its token to the next table.
;;
;; In:   B = the token's place in BASIC's functions, times two
DOSFUN = $C68B

DOSFUN_OURS = $C691

DOSFUN_NEXT = $C69D

;; Writes each buffer that has changed to its disk, and empties the buffers.
FLUSHB = $C6A1

FLUSHB_BUFFER = $C6A4

GETDRV_DONE = $C6B2

;; Reads a drive's number.
;;
;; Out:  B = the drive, 1 to 4
;; Errors: ?DN ERROR for any other, but SuperDOS makes 0 drive 1
GETDRV = $C6B3

GETDRV_CHECK = $C6BC

;; Raises ?DN ERROR.
DNERR_DOS = $C6C0

;; Raises ?PR ERROR: a parameter is wrong.
PRERR = $C6C3

;; Handles every error, DragonDOS's own and BASIC's, which come by the <RVEC17> hook: notes its code and line, and
;; goes to ERROR GOTO's line when there is one and a program is running, or prints it. SuperDOS goes to the line without
;; starting a new one on the screen, and with the cassette's motor and the sound as they are.
;;
;; In:   B = the error's code
DOSERR = $C6C5

DOSERR_SHOW = $C6DF

DOSERR_PRINT = $C6F6

DOSERR_GOTO = $C6F9

;; RESET's warm start: resets the disks and stops AUTO, then goes on to BASIC's.
DOSWRM = $C706

;; The controller's NMI, at the end of an operation: drops what the interrupt saved, and returns to <DSKCON> from
;; the operation that was waiting.
;;
;; Out:  A = the controller's status, carry clear
DOSNMI = $C71E

DOSNMI_RETURN = $C726

;; The field sync interrupt: turns the motors off once <MOTCNT> runs out, after writing the buffers that changed,
;; then goes on to BASIC's handler.
DOSIRQ = $C727

DOSIRQ_BASIC = $C748

DOSIRQ_ERROR = $C74B

;; Checks that a page of memory is free besides 256 bytes for the stack, and raises ?OM ERROR when it is not. Nothing
;; calls it: <COPY> has the same check of its own.
CHKROM = $C74E

CHKROM_OM = $C75B

;; Writes the buffers to their disks, then copies the directory sectors that changed from track 20 to track 16, up to
;; four at a time in the buffers.
;;
;; A sector changed on two drives is copied on the first only, as that clears every drive's bit. In DragonDOS an error
;; returns without dropping the eight bytes on the stack, so the return goes astray. The eight are the drive's bit, the
;; caller's drive, the count of sectors read, the sector looked at, and the numbers of the sectors read.
;;
;; Out:  B = 0 and zero set, or an error's code
DIRSYN = $C75E

DIRSYN_DRIVE = $C77B

DIRSYN_SECTOR = $C781

DIRSYN_NEXT = $C7A7

DIRSYN_NEXT_DRIVE = $C7B1

DIRSYN_EXIT = $C7BE

;; Writes the sectors <DIRSYN> has read to track 16.
DIRSYN_WRITE = $C7C1

DIRSYN_WRITE_ONE = $C7C5

DIRSYN_WRITE_NEXT = $C7D5

DIRSYN_RETURN = $C7D9

;; FIRQ: reads PIA 1's controls, which leaves the request's flag set, and returns. In DragonDOS the controller's DRQ
;; comes here when no operation waits for it.
DOSFRQ = $C7DA

;; Reads a file's name and finds the file. See: <PRSNAM>, <OPNFIL>
OPNNAM = $C7E1

;; Reads a file's name, [drive:]name[.extension] or name[.extension][:drive], into <NAMBUF>.
;;
;; The name has letters, which lower case is made upper, digits and hyphens. A slash does for the dot. A ninth
;; character ends the name, with what follows it.
;;
;; In:   X = the name, B = its length, Y = the extension to use if there is none
;; Out:  B = 0 and zero set, or ?FS ERROR's code
;; Errors: ?DN ERROR for a drive but 1 to 4; SuperDOS gives ?LS ERROR's code instead
PRSNAM = $C7E8

PRSNAM_CLEAR = $C7F6

PRSNAM_FIRST = $C823

PRSNAM_DRIVE = $C82D

PRSNAM_DN = $C835

PRSNAM_DRIVE_GOOD = $C838

PRSNAM_CHAR = $C83D

PRSNAM_DOT = $C84A

PRSNAM_FS = $C855

PRSNAM_RETURN = $C857

PRSNAM_EXTENSION = $C858

PRSNAM_LETTER = $C866

PRSNAM_DIGIT = $C87A

PRSNAM_STORE = $C886

PRSNAM_FULL = $C893

PRSNAM_DONE = $C8A6

;; Opens the file named in <NAMBUF>: finds its file control block, or fills a free one from its directory entry. A
;; file that is not on the disk gets one too, with $80 in <FCBATR>.
;;
;; The drive's count of open files goes up in the next drive's descriptor, which for drive 4 is the high byte of the
;; first buffer's address in <BUFTAB>, so that buffer moves up a page.
;;
;; Out:  A = the file control block's number, X = its <FCBPOS>, B = 0 and zero set, or ?NE ERROR's code when the
;;       file is not on the disk, or another error's
OPNFIL = $C8A8

OPNFIL_OPEN = $C8B0

OPNFIL_OPEN_CHAR = $C8BC

OPNFIL_OPEN_OTHER = $C8C8

OPNFIL_OPEN_NEXT = $C8CB

OPNFIL_FREE = $C8DA

OPNFIL_RETURN = $C8EA

OPNFIL_NEW = $C8EB

OPNFIL_NAME = $C8F2

OPNFIL_CLEAR = $C907

OPNFIL_SECTOR = $C922

OPNFIL_ENTRY = $C934

OPNFIL_CHAR = $C949

OPNFIL_NEXT = $C954

OPNFIL_MISSING = $C970

OPNFIL_DONE = $C973

OPNFIL_RESULT = $C97A

OPNFIL_FOUND = $C980

;; Reads from a file, and adds the count to its read position, wherever the read starts. See: <RDWFIL>
REDFIL = $C9BD

;; Writes over part of a file. See: <RDWFIL>
RDWFIL_WRITE = $C9C3

;; Checks that the whole sectors of part of a file can be read, passing over one only partly in it. See: <RDWFIL>
RDWFIL_CHECK = $C9C6

;; Moves bytes between a file's sectors and memory. A whole sector goes straight there, and part of one goes through a
;; buffer, which is written once its last byte is, or later.
;;
;; In:   CURFCB = the file, IOMODE = what to do, U and B = the position, the sector and the byte in it, Y = the
;;       count of bytes, X = the memory
;; Out:  B = 0 and zero set, or an error's code
RDWFIL = $C9CA

RDWFIL_POSITION = $C9EE

RDWFIL_START = $C9F0

RDWFIL_SECTOR = $C9F5

RDWFIL_COUNT = $C9FA

RDWFIL_FIND = $CA03

;; Drops four bytes from the stack and returns.
DROP4 = $CA1B

RDWFIL_MOVE = $CA1E

RDWFIL_READ = $CA2F

RDWFIL_WRITE_ONE = $CA34

RDWFIL_MOVED = $CA37

RDWFIL_PART = $CA4E

RDWFIL_PUT = $CA6B

RDWFIL_PUT_BYTE = $CA6D

RDWFIL_GET = $CA87

RDWFIL_GET_BYTE = $CA8C

RDWFIL_NEXT = $CA93

RDWFIL_DONE = $CAB0

;; Finds the disk sector that a sector of a file is in, by the two extents in its file control block, or by finding
;; the extent it is in and putting that and the next there.
;;
;; In:   CURFCB = the file, U = the file's sector, from 0
;; Out:  D = the disk's sector and zero set, or B = an error's code
SECLSN = $CAB2

SECLSN_FIRST = $CAB5

SECLSN_SECOND = $CAC9

SECLSN_FOUND = $CADB

SECLSN_FIND = $CADE

SECLSN_RETURN = $CAEF

SECLSN_EXTENT = $CAF1

SECLSN_AGAIN = $CB1E

;; Finds the extent that a sector of a file is in, going through its directory entries.
;;
;; In:   CURFCB = the file, X = its file control block, U = the file's sector
;; Out:  Y = the extent, or past the last the entry's last place for one, EXTSEC = the file's sectors up to its end,
;;       EXTDIR = the directory entry's number, U = where it is, B = 0 and zero set, or an error's code
FNDEXT = $CB20

FNDEXT_ENTRY = $CB3E

FNDEXT_EXTENTS = $CB47

FNDEXT_EXTENT = $CB49

FNDEXT_CONTINUED = $CB73

FNDEXT_LAST = $CB79

FNDEXT_DONE = $CB7B

;; Drops two bytes from the stack and returns.
DROP2 = $CB7C

FNDEXT_RETURN = $CB7E

;; Writes to a file, making it when there is none and longer when what is written goes past its end, and checks what
;; it wrote if VERIFY is on.
;;
;; In:   A = the file control block's number, X = where from, U = the count of bytes, Y and B = the position, which
;;       may be no further than the file's end
;; Out:  B = 0 and zero set, or an error's code
WRTFIL = $CB7F

WRTFIL_LENGTH = $CB95

WRTFIL_RETURN = $CB9E

WRTFIL_CREATE = $CB9F

WRTFIL_CHECK = $CBA8

WRTFIL_PE = $CBB5

WRTFIL_EXIT = $CBB7

WRTFIL_EXTEND = $CBB8

WRTFIL_LONGER = $CBDE

WRTFIL_GROW = $CBE2

WRTFIL_WRITE = $CBE6

WRTFIL_ERROR = $CC0F

;; Makes a file longer: takes sectors from those set aside for its drive, or sets more aside, and adds them to its
;; last extent or in new ones.
;;
;; Its 12 bytes on the stack are the sectors wanted, the extent, the directory entry, the sector after the extent,
;; the drive's descriptor, and the bytes to add.
;;
;; In:   CURFCB = the file, D = the bytes to add
;; Out:  B = 0 and zero set, or an error's code
EXTFIL = $CC12

EXTFIL_COUNT = $CC42

EXTFIL_SECTORS = $CC48

EXTFIL_FIRST = $CC5D

EXTFIL_LAST = $CC75

EXTFIL_FOUND = $CC7E

EXTFIL_SWAP = $CCA2

EXTFIL_ALLOCATE = $CCB3

EXTFIL_RESERVE = $CCB8

EXTFIL_TAKE = $CCC3

EXTFIL_ADD = $CCCB

EXTFIL_ADDED = $CCD8

EXTFIL_LENGTH = $CCF0

EXTFIL_SIZE = $CD01

EXTFIL_RETURN = $CD08

EXTFIL_NEW = $CD0E

EXTFIL_START = $CD1D

EXTFIL_ENTRY = $CD23

EXTFIL_CLEAR = $CD4B

;; Takes a run of free sectors off a drive's map, up to 255: from the one asked for if it is free; else near the
;; directory, from a track below it whose neighbor is free too, or one above it; else the longest run of whole free
;; bytes on one of the map's sectors; else the last free sectors of the first byte that has any, even one.
;;
;; Its nine bytes on the stack are the last free sector found, the map's buffer, the map sectors it has read, the best
;; sector and its run so far, and the run being counted.
;;
;; In:   8,S = the sector asked for on entry, or $FFFF for none
;; Out:  U = the first sector, A = how many, B = 0 and zero set, or an error's code
;; Errors: gives ?DF ERROR's code when none is free
ALCSEC = $CD57

ALCSEC_BELOW = $CD81

ALCSEC_BELOW_NONE = $CD83

ALCSEC_BELOW_TRACK = $CD87

ALCSEC_ABOVE = $CD9A

ALCSEC_ABOVE_TRACK = $CDA2

ALCSEC_GOT = $CDAF

ALCSEC_FREE = $CDB2

ALCSEC_ANY = $CDB5

ALCSEC_MAP = $CDBB

ALCSEC_MAP_READ = $CDC3

ALCSEC_BYTE = $CDC7

ALCSEC_RUNS = $CDD2

ALCSEC_RUN = $CDD7

ALCSEC_RUN_END = $CDE5

ALCSEC_RUN_NEXT = $CDEC

ALCSEC_BIT = $CE07

ALCSEC_BACK = $CE0C

ALCSEC_BEST = $CE13

ALCSEC_LAST = $CE2A

ALCSEC_TAKE = $CE34

ALCSEC_TAKE_ONE = $CE37

ALCSEC_TAKE_NEXT = $CE4A

ALCSEC_FULL = $CE51

ALCSEC_RETURN = $CE5A

;; Finds a sector's bit on the map, for <ALCSEC>, and reads that part of the map if it is not the last read.
;;
;; In:   Y = the directory's first sector, U = the sector, <ALCSEC>'s bytes from 2,S
;; Out:  X = the map's byte, A = the bit, zero clear when the sector is free
ALCBIT = $CE60

ALCBIT_SECTOR = $CE71

ALCBIT_BIT = $CE84

;; Finds a file's length.
;;
;; In:   A = the file control block's number
;; Out:  U and A = the length, B = 0 and zero set, or ?FF ERROR's code
FILLEN = $CE9F

FILLEN_RETURN = $CEA9

FILLEN_FIND = $CEAA

FILLEN_COUNT = $CEBF

FILLEN_KEEP = $CECD

FILLEN_DONE = $CED0

FILLEN_EXIT = $CED1

;; Finds a file control block.
;;
;; In:   CURFCB = its number
;; Out:  X = where it is
;; Keeps: D
FCBADR = $CED2

;; Closes the files on a drive.
;;
;; In:   DCDRV = the drive
;; Out:  B = 0 and zero set, or an error's code
CLSDRV = $CEE1

CLSDRV_FILE = $CEE5

CLSDRV_NEXT = $CEF1

CLSDRV_DONE = $CEF5

;; Closes a file, if it is open: gives back the sectors set aside for its drive, writes the buffers, and forgets the
;; drive's directory, when it has no other file open.
;;
;; <OPNFIL> counts a drive's files in the next one's descriptor, so for drive 1 that is always, and for the others when
;; the count of the drive before's files, which each close here takes one from, is or comes to 0.
;;
;; In:   A = the file control block's number
;; Out:  B = 0 and zero set, or an error's code
CLSFIL = $CEF7

CLSFIL_CURRENT = $CEF9

CLSFIL_LAST = $CF19

CLSFIL_WRITE = $CF2A

CLSFIL_RETURN = $CF34

CLSFIL_EXIT = $CF39

;; Makes a file for a file control block. When there is one of the name already it becomes the name's BAK, and the BAK
;; before it is deleted.
;;
;; DragonDOS's check for a file that is not on the disk looks <FCBPOS> bytes too far, at an extent: with no file of the
;; name its BAK is deleted all the same, and a file whose second extent's sector has bit 7 set gives ?FE ERROR.
;;
;; In:   A = the file control block's number
;; Out:  CURFCB = the new file's file control block's number, B = 0 and zero set, or an error's code
CREFIL = $CF3A

CREFIL_NAME = $CF48

CREFIL_RENAME = $CF74

CREFIL_CLOSE = $CF8A

CREFIL_NEW = $CF92

CREFIL_CHECK = $CFA7

CREFIL_RETURN = $CFB2

CREFIL_ENTRY = $CFB3

CREFIL_CLEAR = $CFC4

CREFIL_CLEAR_ENTRY = $CFCD

CREFIL_ENTRY_NAME = $CFD6

CREFIL_EXIT = $CFDE

;; Deletes a file: marks its directory entries deleted, and frees its sectors.
;;
;; In:   A = the file control block's number
;; Out:  B = 0 and zero set, or an error's code
;; Errors: gives ?PT ERROR's code for a protected file and ?FF ERROR's when there is none
DELFIL = $CFDF

DELFIL_ENTRY = $CFF6

DELFIL_EXTENTS = $CFFF

DELFIL_EXTENT = $D007

DELFIL_NEXT = $D017

DELFIL_DONE = $D034

DELFIL_RETURN = $D035

;; Puts sectors back on a drive's map.
;;
;; In:   DCDRV = the drive, X = the first sector, B = how many
;; Out:  B = 0 and zero set, or an error's code
FRESEC = $D03B

FRESEC_COUNT = $D05A

FRESEC_MAP = $D06A

FRESEC_BIT = $D08A

FRESEC_BITS = $D08F

FRESEC_SECTOR = $D093

FRESEC_BYTES = $D0A6

FRESEC_NEXT = $D0B4

FRESEC_IV = $D0C0

FRESEC_ERROR = $D0C2

FRESEC_RETURN = $D0C4

;; Protects a file, or stops protecting it.
;;
;; In:   A = the file control block's number, B = 1 to protect it or 0
;; Out:  B = 0 and zero set, or an error's code
SETPRT = $D0C5

SETPRT_OFF = $D0D4

SETPRT_RETURN = $D0E3

;; Checks that a file is on the disk and not protected.
;;
;; In:   A = the file control block's number
;; Out:  X = the file control block, B unchanged and zero set, or an error's code
CHKFIL = $D0E4

CHKFIL_FF = $D0F4

CHKFIL_RETURN = $D0F6

;; Gives a file the name in <NAMBUF>, in its directory entry and its file control block.
;;
;; In:   A = the file control block's number
;; Out:  B = 0 and zero set, or an error's code
RENFIL = $D0F7

RENFIL_NAME = $D100

RENFIL_ENTRY = $D118

RENFIL_RETURN = $D122

;; Finds a directory entry that is not in use, and marks its buffer changed.
;;
;; DragonDOS's count is also the flag to leave the first entry, a mistake: when it is 128 or more at a sector's start,
;; it is negated, an entry is passed over and the number is wrong. SuperDOS has the flag in <CRENUM>.
;;
;; In:   A = the entry to start at, 0 or 1
;; Out:  A = its number, U = where it is, X = its buffer's descriptor, B = 0 and zero set, or an error's code
;; Errors: gives ?FD ERROR's code when the directory is full
FNDDIR = $D123

FNDDIR_SECTOR = $D131

FNDDIR_ENTRY = $D149

FNDDIR_PASS = $D14D

FNDDIR_NEXT = $D150

FNDDIR_FOUND = $D168

FNDDIR_RETURN = $D170

;; Counts a drive's free sectors.
;;
;; In:   DCDRV = the drive
;; Out:  X = how many, B = 0 and zero set, or an error's code
FRECNT = $D173

FRECNT_RETURN = $D187

;; Counts the free sectors on one sector of a map.
;;
;; In:   Y = the map's sector, X = the count so far
FRECNT_MAP = $D188

FRECNT_BYTE = $D195

FRECNT_BIT = $D197

FRECNT_NEXT = $D19C

;; Finds a drive's descriptor, and reads its disk's directory for the disk's size if that is not known yet.
;;
;; In:   DCDRV = the drive
;; Out:  X = the descriptor, B = 0 and zero set, or an error's code
;; Errors: gives ?IV ERROR's code when the disk is not DragonDOS's
DRVINF = $D1A3

DRVINF_READ = $D1CA

DRVINF_SIDES = $D1F0

DRVINF_DIRECTORY = $D1FD

DRVINF_DONE = $D1FF

DRVINF_IV = $D201

DRVINF_RETURN = $D203

;; Reads a directory entry.
;;
;; DragonDOS's division is signed, a mistake: from entry 128 on it takes the first sector, and X is far past the buffer.
;;
;; In:   DCDRV = the drive, B = the entry's number
;; Out:  X = where it is, DIRBUF = its buffer's descriptor, B = 0 and zero set, or an error's code
GETDIR = $D204

GETDIR_SECTOR = $D206

GETDIR_RETURN = $D236

;; Reads a directory entry to change it: its buffer is marked changed.
;;
;; In:   DCDRV = the drive, B = the entry's number
;; Out:  A and B as they were, X = where the entry is and zero set, or B = an error's code
GETDRW = $D237

;; Finds a sector's buffer.
;;
;; In:   DCDRV = the drive, Y = the sector
;; Out:  X = the buffer's descriptor with zero set, or B = $FF with zero clear and U = an empty buffer's, or 0
FNDBUF = $D24A

FNDBUF_BUFFER = $D251

FNDBUF_OTHER = $D268

FNDBUF_EMPTY = $D26C

FNDBUF_NEXT = $D26E

FNDBUF_RETURN = $D275

;; Reads a sector into a buffer, unless one has it.
;;
;; In:   DCDRV = the drive, Y = the sector
;; Out:  X = the buffer's descriptor, B = 0 and zero set, or an error's code
GETSEC = $D276

GETSEC_READ = $D288

GETSEC_RETURN = $D2A1

;; Takes the buffer used longest ago, writing it to its disk first if it has changed.
;;
;; When the write fails DragonDOS drops only four of the six bytes it saved, a mistake, so it returns to the address in
;; U. SuperDOS returns the error.
;;
;; Out:  X = its descriptor and zero set, or in SuperDOS B = an error's code
NEWBUF = $D2A2

NEWBUF_FIND = $D2A4

NEWBUF_AGE = $D2A9

NEWBUF_OLDEST = $D2B4

NEWBUF_WRITE = $D2C3

NEWBUF_DONE = $D2C9

;; Makes a buffer the last used.
;;
;; In:   X = its descriptor
USEBUF = $D2CB

USEBUF_BUFFER = $D2D2

USEBUF_NEXT = $D2D8

;; Writes a buffer to its disk, if it has changed.
;;
;; A sector on the directory's track sets its bit in <DIRCHG>, which has no room for those of the second side, 19 to 36,
;; a mistake: their bits go in the first file control block.
;;
;; In:   X = its descriptor
;; Out:  B = 0 and zero set, or an error's code
PUTBUF = $D2E2

PUTBUF_CHANGED = $D2E8

PUTBUF_WRITTEN = $D31A

PUTBUF_RETURN = $D31F

;; Writes a sector by its number on the disk, without checking it.
;;
;; In:   DCDRV = the drive, Y = the sector, X = the data
;; Out:  X = the data, B = 0 and zero set, or an error's code
WRTLSN = $D327

WRTLSN_RETURN = $D32C

;; Checks that a sector can be read, by its number on the disk. It does not move the head, a mistake, so after a write
;; over several tracks it reads the sectors of the last. See: <WRTLSN>
CHKLSN = $D330

;; Reads a sector by its number on the disk. See: <WRTLSN>
REDLSN = $D337

;; Works out the track and sector of a sector's number, for <DSKTRY>.
;;
;; In:   DCDRV = the drive, Y = the sector's number, X = the data
;; Out:  DCTRK, DSEC, DCBPT
LSNTRK = $D33E

LSNTRK_TRACK = $D34E

;; Runs COPY name TO name, by way of the free memory.
;;
;; Its seven bytes on the stack are the two files' control blocks, the bytes to read at a time and the position after
;; them.
;;
;; Errors: ?OM ERROR with less than a page free, besides one for the stack
COPY = $D35F

COPY_FILE = $D398

COPY_ERROR = $D39F

COPY_PART = $D3A2

COPY_MORE = $D3B8

COPY_END = $D3CA

COPY_READ = $D3DF

COPY_DONE = $D408

;; Runs MERGE name: loads a BASIC program after the one in memory, then moves its lines into that one, each in place
;; of any with its number.
MERGE = $D410

MERGE_LINE = $D433

MERGE_CHAR = $D442

MERGE_DONE = $D455

LODFM = $D45B

;; Puts a line in the program, in place of the one with its number if there is one.
;;
;; In:   LINHDR = the line, BINVAL = its number, TMPLOC = its length
PUTLIN = $D45E

PUTLIN_DELETE = $D46D

PUTLIN_INSERT = $D475

PUTLIN_COPY = $D485

;; Reads the header of the file just opened.
;;
;; Out:  A = its type, 1 BASIC or 2 machine language, X = the header, B = 0 and zero set, or an error's code
;; Errors: ?FM ERROR when it has no header
REDHDR = $D494

REDHDR_CHECK = $D4A5

REDHDR_RETURN = $D4B6

;; RUN's hook: turns ERROR GOTO off, forgets the last error, and loads and runs a disk file when a name in quotes
;; follows.
RUNDSK = $D4B7

RUNDSK_FILE = $D4C9

;; Runs LOAD name[,address]: loads a BASIC program, or a machine language file at its own address or the one given.
LOAD = $D4CE

;; Loads a file, and runs it if B is not zero.
LOADFL = $D4CF

LODERR = $D4DB

LOADFL_TYPE = $D4DE

LOAD_BASIC_END = $D4E4

LOAD_END = $D4F5

LOAD_PROMPT = $D503

;; Reads a BASIC program in where the program starts, which <TXTTAB> says, and links its lines.
;;
;; In:   X = its header
;; Out:  VARTAB = its end, ARYEND = the end of what was read
;; Errors: ?OM ERROR when there is no room
LODBAS = $D507

LODBAS_READ = $D514

LODBAS_RETURN = $D528

LODBIN = $D529

LODBIN_READ = $D549

;; Runs SAVE name, for the BASIC program, or SAVE name,start,end,run, for the machine language from start up to end,
;; which DragonDOS leaves out and SuperDOS saves too.
;;
;; Errors: ?PR ERROR when end is before start, ?FC ERROR when end is 32K or more past start
SAVE = $D562

;; Makes the file to save, with the name in <FPA0>'s string and the extension at Y.
SAVNEW = $D598

SAVE_ERROR = $D5A1

SAVNEW_CREATE = $D5A4

SAVNEW_RETURN = $D5A9

;; Reads a comma and an address.
;;
;; Out:  X = the address
COMADR = $D5AA

SAVE_BASIC = $D5B0

SAVE_FILE = $D5CA

SAVE_DATA = $D5E4

;; Runs CHAIN name[,line]: loads a BASIC program and runs it, from a line if one is given, with the variables of the
;; one before.
;;
;; DragonDOS leaves <STRTAB> at the top of string space, so the program's first new strings go over the old ones' text
;; unless it uses FRE$ first, as the manual says to. SuperDOS does not clear the variables on the way, so <STRTAB> stays
;; below the old strings.
CHAIN = $D5F9

CHAIN_START = $D61E

CHAIN_RUN = $D626

;; Moves the variables to where the new program will end, and reads it in.
CHAIN_LOAD = $D629

CHAIN_DOWN = $D648

CHAIN_UP = $D653

CHAIN_UP_BYTE = $D659

CHAIN_MOVED = $D661

;; Copies each string that a variable has in the program to the string space, as CHAIN is about to load over it.
KEPSTR = $D670

KEPSTR_VARIABLE = $D674

KEPSTR_NEXT = $D67E

KEPSTR_ARRAYS = $D682

KEPSTR_ARRAY = $D684

KEPSTR_ELEMENT = $D69B

KEPSTR_NEXT_ARRAY = $D6A3

KEPSTR_DONE = $D6A7

;; Copies one string to the string space, unless it is empty. Its check for one that is there already compares the
;; descriptor's address instead of the text's, a mistake, so a variable's string is copied again.
;;
;; In:   X = its descriptor
KEPONE = $D6AA

KEPONE_DONE = $D6C3

;; Reads a file's name from the statement and finds the file, with DAT for a name without an extension. See: <OPNSTR>
OPNDAT = $D6C5

;; Reads a file's name from the statement and finds the file, with BAS for a name without an extension. See: <OPNSTR>
OPNBAS = $D6CB

;; Reads a file's name from the statement and finds the file; a name without an extension has none. See: <OPNSTR>
OPNANY = $D6D1

OPNEXP = $D6D5

;; Finds the file that the string in <FPA0> names, and lets go of the string.
;;
;; In:   Y = the extension for a name without one
;; Out:  A = the file control block's number, X = the string's text, B = 0 and zero set, or an error's code
OPNSTR = $D6DF

;; <CLSONE>'s hook: closes every disk file. BASIC closes a device's file through it, so CLOSE closes them all whatever
;; drive it names, and so do RUN and the cassette commands.
CLSDSK = $D6F5

CLSDSK_FILE = $D6F9

CLSDSK_DONE = $D702

;; Forgets what disks are in the drives, so that each one's next use works out its disk's size again. A sector still in
;; a buffer isn't read again.
FORGET = $D707

;; Forgets what disks are in the drives, and clears the screen, for DIR.
DIR_CLEAR = $D710

CLSDSK_END = $D715

CLSERR = $D717

;; Closes the file in use, at the end of KILL, PROTECT and RENAME.
CLSCUR = $D71A

;; Runs CREATE name[,length]: makes a data file, of zero bytes unless told, with whatever its sectors had.
CREATE = $D71F

CREATE_FILE = $D72B

CREATE_LONG = $D73F

CREATE_REST = $D755

CREATE_EXTEND = $D767

CLSDSK_RETURN = $D76C

CREATE_DONE = $D76C

;; Runs KILL name: deletes a file.
KILL = $D76D

KILL_CLOSE = $D775

KILL_ERROR = $D777

;; Runs PROTECT ON name or PROTECT OFF name. With neither it protects the file, but takes the name's first character
;; for the word.
PROTEC = $D77A

PROTEC_ON = $D787

PROTEC_SET = $D78B

PROTEC_NAME = $D790

PROTEC_OFF = $D798

;; Runs RENAME name TO name.
RENAME = $D79D

RENAME_FE = $D7B9

RENAME_ERROR = $D7BB

;; Runs FLREAD name[,FROM position][,FOR length];variable: reads a string that a comma or a colon does not end.
FLREAD = $D7BE

;; Reads FREAD's and FLREAD's name and options, and the file's next bytes into <LINBUF>.
REDSET = $D7CD

REDSET_READ = $D7E6

;; Runs FREAD name[,FROM position][,FOR length];variables: reads values from a file, as INPUT does from the keyboard.
FREAD = $D7F0

;; Ends FREAD and FLREAD: moves the file's read position back over what was read and not used, and to the end of FOR's
;; length.
REDEND = $D7F8

REDEND_LENGTH = $D80E

REDEND_DONE = $D81F

REDEND_RETURN = $D821

REDEND_ERROR = $D822

;; Reads the options of FREAD, FLREAD and FWRITE: FROM a position, with the file's end otherwise, and FOR a length.
;;
;; Out:  RECPOS = the position, SCNFLG = nonzero when FROM gave it, RECLFT = the length and RECFLG nonzero with FOR,
;;       DEVNUM = 1, the hooks' sign that a disk file is in use
;; Errors: ?FF ERROR when there is no file, ?ID ERROR in direct mode
FILOPT = $D825

FILOPT_NEXT = $D83E

FILOPT_FOR = $D85F

FILOPT_SN = $D870

FILOPT_FC = $D873

FILOPT_TM = $D876

;; Makes the number in FPA0 a position or a length, up to 24 bits, and leaves it in <FPA0>+1 too.
;;
;; Out:  U = the number's high 16 bits, A = its low 8
;; Errors: ?FC ERROR when it is negative, ?TM ERROR for a string
GETPOS = $D879

GETPOS_BIT = $D887

GETPOS_DONE = $D892

GETPOS_RETURN = $D896

;; Runs FWRITE name[,FROM position][,FOR length];values: writes values to a file as PRINT shows them, with spaces up to
;; FOR's length. PRINT does the work, and <PUTDSK> takes its characters.
FWRITE = $D897

FWRITE_FILE = $D8A5

FWRITE_SPACE = $D8C5

FWRITE_END = $D8CA

FWRITE_DONE = $D8E6

DEVDSK_RETURN = $D8EB

;; <SETDEV>'s hook: lets devices 1 to 4, the drives, pass, for CLOSE.
DEVDSK = $D8EC

;; <OPEN>'s hook: BASIC's OPEN for the screen, the cassette or the printer. A drive gives ?DN ERROR, as files need no
;; opening.
OPNDSK = $D8F4

DEVDSK_DN = $D906

WRTERR = $D908

;; <PUTCHR>'s hook: adds a character to FWRITE's buffer, and writes the buffer when it is full.
;;
;; In:   A = the character
PUTDSK = $D90B

PUTDSK_CHAR = $D911

PUTDSK_STORE = $D91B

PUTDSK_NEXT = $D944

PUTDSK_POSITION = $D94F

PUTDSK_DONE = $D952

;; <INPRD>'s hook, when INPUT's line has no more values: reads FREAD's next item instead of asking for a line.
INPDSK = $D954

;; Ends FREAD's next item in <LINBUF> with a zero, reading more of the file when it goes past what was read. A comma, a
;; colon, or the end of a line, of FOR's length or of 255 characters ends it; for FLREAD a comma and a colon do not.
;;
;; At the end of FOR's length the zero replaces the last character, a mistake, so the item comes one short.
;;
;; Out:  X = the item, less one
REDITM = $D95D

REDITM_START = $D965

REDITM_CHAR = $D979

REDITM_KEEP = $D995

REDITM_COUNT = $D99D

REDITM_FULL = $D9B0

REDITM_END = $D9B2

REDITM_RETURN = $D9BB

;; Reads the file again from the start of FREAD's item, as the item goes past what was read.
REDMOR = $D9BC

;; Reads up to 255 bytes of FREAD's file into <LINBUF>.
REDBLK = $D9CF

;; Works out how many bytes FREAD can read: as many as it asks for, or up to the file's end.
;;
;; In:   X = the file control block, U = the bytes asked for
;; Out:  D and Y = the bytes to read, REDCNT = the same
;; Errors: ?PE ERROR at the file's end
REDLEN = $D9EF

REDLEN_DONE = $DA14

REDBLK_PE = $DA23

REDBLK_ERROR = $DA25

;; Runs DIR [drive]: lists the drive's files with their lengths, a P in reverse after a protected one, and the bytes
;; free.
DIR = $DA28

DIR_DEFAULT = $DA2F

DIR_DRIVE = $DA32

DIR_ENTRY = $DA3A

DIR_NOT_PROTECTED = $DA61

DIR_CR = $DA97

DIR_NEXT = $DA9A

DIR_END = $DAA2

;; Prints B characters of a name from X, with spaces for zeros.
PRTNAM = $DAB2

PRTNAM_CHAR = $DAB8

;; Prints the number in U and A, without the space <FOUT> puts before it.
PRTLEN = $DABF

;; <LINEIN>'s hook: when BASIC reads a line for the direct-mode loop, closes every disk file, then prints AUTO's next
;; line number if there is one. DragonDOS does so for a program's INPUT too.
LINDSK = $DAC5

LINDSK_RETURN = $DAD3

;; What DIR prints after the count of free bytes.
MSGFRE = $DAD5

;; Runs AUTO [line[,increment]]: numbers the lines typed, from 100 in tens unless told, or from 10 in SuperDOS, until
;; one is empty.
;;
;; Errors: ?FC ERROR in a program
AUTO = $DAE5

AUTO_SN = $DB13

AUTO_START = $DB16

;; Prints AUTO's next line number, if it is on, and puts it at the start of the line being typed; then goes on in
;; <LINEIN>, unless ENTER or BREAK is typed first, which ends AUTO.
AUTLIN = $DB2B

AUTLIN_SAVED = $DB2D

AUTLIN_OFF = $DB32

AUTLIN_NEXT = $DB34

AUTLIN_DIGIT = $DB56

AUTLIN_SPACE = $DB5F

AUTLIN_KEY = $DB64

AUTLIN_END = $DB6F

AUTLIN_CHAR = $DB85

;; Sounds one beep: eight zeros, as the cassette would have them.
BLEEP = $DB94

BLEEP_BYTE = $DB98

BLEEP_RETURN = $DB9F

;; Runs BEEP [count]: beeps, once unless told.
BEEP = $DBA0

BEEP_ONCE = $DBA6

BEEP_COUNT = $DBA8

BEEP_NEXT = $DBAE

BEEP_WAIT = $DBBB

BEEP_DONE = $DBC1

;; Runs WAIT n: waits for n milliseconds, or until BREAK.
WAIT = $DBC3

WAIT_ONE = $DBCA

WAIT_LOOP = $DBCF

WAIT_RETURN = $DBD6

;; Runs SWAP variable,variable: exchanges two variables' values.
;;
;; Errors: ?TM ERROR for a string and a number
SWAP = $DBD7

SWAP_BYTE = $DBF3

BOOT_BT = $DC00

BOOT_ERROR = $DC02

;; Makes RESET come to <DOSWRM>, once the sign-on shows: until then BASIC starts from cold.
RSTSET = $DC08

;; Runs BOOT [drive]: loads sectors 3 to 18 of track 0 at <BOOTAD> and starts the system they have.
;;
;; Errors: ?BT ERROR when they do not start with "OS"
BOOT = $DC0D

BOOT_DEFAULT = $DC14

BOOT_DRIVE = $DC17

BOOT_SECTOR = $DC34

;; Runs DRIVE n: sets the drive that a command without one uses.
;;
;; DragonDOS skips the character after the number, so in a program it takes a colon more: `DRIVE 2:` at the end of a
;; line, or `DRIVE 2::` before another statement.
DRIVE = $DC46

DRIVE_SN = $DC4F

;; Runs ERROR GOTO line: sends errors to a line, or stops doing so for line 0.
ERRGTO = $DC52

ERRGTO_OFF = $DC75

;; Reads a comma and a string variable.
;;
;; Out:  X = its descriptor
GETSTV = $DC79

;; Runs SREAD drive,track,sector,variable,variable: reads a sector's two halves into string variables.
SREAD = $DC82

SREAD_ERROR = $DCBA

;; Copies 128 bytes to a string variable.
;;
;; In:   U = the bytes, X = the variable's descriptor
SETSTR = $DCBD

;; Runs SWRITE drive,track,sector,string,string: writes a sector from two strings, with zeros after each up to 128
;; bytes.
;;
;; A string of more than 128 goes into the next half, or past the sector's end.
SWRITE = $DCD1

SWRITE_CLEAR = $DCF3

SWRITE_FIRST = $DD06

SWRITE_WRITE = $DD13

;; Reads a comma and an expression.
COMEXP = $DD1B

;; Reads SREAD's and SWRITE's drive, track and sector.
;;
;; Errors: ?FC ERROR for a track past 79
GETSCT = $DD21

GETSCT_DRIVE = $DD26

GETSCT_RETURN = $DD39

GETSCT_FC = $DD3A

;; Runs VERIFY ON or VERIFY OFF. VERIFY alone is ON, but skips a character.
VERIFY = $DD3D

VERIFY_ON = $DD46

VERIFY_SET = $DD4D

VERIFY_STORE = $DD4F

;; EOF's hook: for a string, a file's name, gives 1 when its read position is at its end, else 0. The manual has them
;; the other way round.
EOFDSK = $DD54

EOFDSK_MORE = $DD76

EOFDSK_END = $DD78

FUNERR = $DD7E

;; Runs the LOC function: a file's read position.
LOC = $DD81

;; Runs the LOF function: a file's length.
LOF = $DD8F

;; Returns a number of up to 24 bits as a function's result.
;;
;; In:   U = the number's high 16 bits, A = its low 8
GIVPOS = $DD99

SETPOS = $DD9B

;; Runs the FREE function: the free bytes on a drive.
FREE = $DDA9

FREE_DEFAULT = $DDB2

FREE_DRIVE = $DDB5

;; Runs the ERL function: the line of the last error. One past 32767 comes out negative.
ERL = $DDC1

;; Returns D as a function's result. See: <GIVABF>
GIVWRD = $DDC4

;; Runs the ERR function: the code of the last error.
ERR = $DDC7

;; Runs the HIMEM function: the end of BASIC's memory, which CLEAR sets.
HIMEM = $DDCD

;; Runs the FRE$ function: the free bytes of string space, once it is collected.
FRESTR_DOS = $DDD1

;; <DSKCON>'s operations, by <DCOPC>.
DSKOPS = $DDDA

;; The order of the sectors on a formatted track: every other one, so that there is time between them.
SECORD = $DDEA

;; A track to format, in the groups of <WRTTRK_OP>: a count, a byte to write that many times, and a byte to write once.
;; To the controller $F6 is a C2 mark's byte, $F5 an A1 mark's, and $F7 the two check bytes.
TRKIMG = $DDFD

;; A sector's address, up to its track, side, sector and size, which <MAKTRK> puts in.
TRKIMG_SECTOR = $DE09

;; The rest of a sector: the address's check bytes, the data and the gap after it.
TRKIMG_DATA = $DE0F

;; The gap at the track's end, which the index hole cuts short.
TRKIMG_END = $DE21

;; What the cold start copies to RAM: a count, an address and the bytes for each block, then a zero.
RAMIMG = $DE24

;; DragonDOS's commands' routines, in the order of <DCMWRD>.
DCMDSP = $DE59

;; DragonDOS's functions' routines, in the order of <DFNWRD>.
DFNDSP = $DE8D

;; Where the cold start points the RAM hooks <RVEC0> to <RVEC18>: <DOSRTS> for the ones DragonDOS does not use.
HOOKS = $DE9B

;; DragonDOS's functions' words, each with bit 7 set in its last letter.
DFNWRD = $DEC1

;; DragonDOS's commands' words, each with bit 7 set in its last letter.
DCMWRD = $DEDA

;; What BACKUP asks for when both disks are in one drive.
MSGSRC = $DF5B

MSGDST = $DF6E

MSGKEY = $DF87

;; The extensions for a name without one: a BASIC program's.
EXTBAS = $DF9E

;; A data file's.
EXTDAT = $DFA1

;; A machine language file's.
EXTBIN = $DFA4

;; None.
EXTNON = $DFA7

;; The two-letter names of DragonDOS's errors, in the order of their codes from $80.
DERRTAB = $DFAA

;; The sign-on.
DOSSGN = $DFD2

;; What DIR shows when the screen is full.
MSGMORE = $DFE1

;; The bit in <DSKREG> that selects each drive. Drive 4 has drive 3's, as the fourth bit that Tandy's controller has
;; for drives selects the second side here.
DRVBIT = $DFEF

;; Frees a buffer that has nothing to write back, for <FNDDIR>, which is done with its sector.
;;
;; In:   X = its descriptor
;; Out:  X = <DIRSEC>
FREBUF = $DFF3

FREBUF_DONE = $DFFA

;; A second ROM in the cartridge: if it starts with "EI", DragonDOS jumps past that when it has started. SuperDOS
;; does not look for one.
;; See: <DKINIT>
ROMEXT = $E000

;; PIA 0: the keyboard, the joystick comparator and the video's sync interrupts.
;;
;; Port A, at <PIA0>, reads the keyboard's rows in bits 0-6 and the joystick comparator in bit 7; port B, at <PIA0>+2,
;; strobes the keyboard's columns. CA1 takes the VDG's HS and CB1 its FS, the field sync that `BIRQSV` counts, 60 Hz or
;; on most Dragons 50; both interrupt outputs drive IRQ. CA2 and CB2 select the analog multiplexer's input (`SELMUX`).
;; `INITHW` sets it up; `KEYIN` and `KEYRD` scan the keyboard and `GETJOY` reads the joysticks. A Dragon's port B also
;; has the printer's data.
;; See: <PIA1>, `KEYIN`, `GETJOY`, `SELMUX`, `BIRQSV`
PIA0 = $FF00

;; The Dragon 64's serial port, a 6551 ACIA: its data register.
;;
;; `SERIN` reads it and `SEROUT` writes it.
;; See: <ACIASTAT>, <ACIACMD>, <ACIACTL>
SERACIA = $FF04

;; The ACIA's status: bit 3 a byte received, bit 4 the transmitter empty, bit 7 an interrupt.
;;
;; See: <SERACIA>, `IRQ64`
ACIASTAT = $FF05

;; The ACIA's command register: bit 0 sets DTR and lets the receiver work.
;;
;; `SERIN` sets bit 0 while it waits for a byte.
;; See: <SERACIA>, `HWINIT`
ACIACMD = $FF06

;; The ACIA's control register: the speed in bits 0-3, and the length of a byte and its stop bits.
;;
;; See: <SERACIA>, `SERSET`
ACIACTL = $FF07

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
;; (`MOTORON`), CB2 enables sound (`SNDON`), and CB1 takes the cartridge's CART line, whose FIRQ starts a ROM pack
;; (`FIRQSV`). On a Dragon port A's bit 1 strobes the printer, port B's bit 0 is only its busy line, and port B's bit 2
;; chooses the ROM on all but the 32.
;; See: <DA>, <PIA0>, `SNDBYT`, `PRINTR`, `CASIN`, `FIRQSV`
PIA1 = $FF20

;; The drive control latch of Tandy's controller, which can only be written.
;;
;; Bits 0, 1 and 2 select drives 1, 2 and 3, bit 3 turns the motors on, bit 4 sets write precompensation, bit 5 selects
;; double density and lets INTRQ raise NMI, bit 6 selects the drive's second side, where Tandy's Disk BASIC selects its
;; last drive, and bit 7 halts the processor until the controller asks for a byte or ends the operation.
;; See: <DRGRAM>, <DRVBIT>
DSKREG = $FF40

;; The WD1793 controller's command register when written, and its status register when read.
;;
;; Its track register follows at +1, its sector register at +2 and its data register at +3. DRQ, which asks for
;; each byte, lets the processor go on when <DSKREG> has it halted; INTRQ, which ends an operation, raises NMI when
;; <DSKREG> lets it.
FDCREG = $FF48

;; The SAM's control bits, $FFC0-$FFDF: a write to an even address clears a bit and to the odd one after it sets
;; it.
;;
;; The bits are the VDG's mode (V0-V2), the display offset (F0-F6), the page (P1), the CPU rate (R0-R1), the
;; memory size (M0-M1) and the map type (TY). `INITHW` clears them all, then sets the display offset for the
;; text screen at <VIDRAM> and the memory size for the RAM chips the jumper names.
;; See: `INITHW`, <VIDRAM>
SAMREG = $FFC0

