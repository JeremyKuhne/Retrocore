; rom: $C000-$DFFF sha256=6dfc01c48e325032a025dbba7539796e0e56452a98fa6eece87f259cb9e4284f
; data: $C000-$C001
; data: $C004-$C029
; data: $C0FA-$C0FA
; data: $C0FD-$C0FD
; data: $C100-$C100
; data: $C103-$C103
; data: $C159-$C159
; data: $C161-$C161
; data: $C164-$C164
; data: $C180-$C180
; data: $C2D2-$C2D2
; data: $C33D-$C33D
; data: $C69B-$C69B
; data: $C999-$C999
; data: $CE2A-$CE2A
; data: $D0AB-$D0AB
; data: $D4A6-$D4A6
; data: $DA6F-$DA6F
; data: $DACE-$DADB
; data: $DBA2-$DBA2
; data: $DD70-$DD70
; data: $DDD4-$DE20
; data: $DE2A-$DFD1
; data: $DFF3-$DFFF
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

DKINIT_USR = $C066

DKINIT_HOOK = $C07A

DKINIT_WAIT = $C0A3

DKINIT_WAIT_MORE = $C0A4

;; Puts the disks back to their state at power on: stops the controller, and forgets the drives' directories, the
;; open files and what is in the buffers. What was not written yet is lost.
DOSRST = $C0B8

DOSRST_CLEAR = $C0D9

DOSRST_BUFFER = $C0E8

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

DSKTRY_ERROR = $C11E

DSKTRY_RESTORE = $C133

DSKTRY_FAILED = $C13B

DSKTRY_PROTECTED = $C149

DSKTRY_RESTART = $C153

DSKTRY_FAIL = $C157

DSKTRY_DONE = $C15A

DSKTRY_EXIT = $C15B

;; Checks that the sector at <DSEC> can be read. See: <DSKCON>
CHKSCT = $C15F

;; Moves the head to <DCTRK>. See: <DSKCON>
SEEK = $C162

;; Moves the head to track 0, and makes <DCTRK> 0. See: <DSKCON>
RESTOR = $C165

;; Does the disk operation in B. See: <DSKCON>
DSKOP = $C167

;; Does the disk operation in <DCOPC>, with interrupts off, trying it three times: programs call it through
;; <DCNVEC>. Sectors move a byte at a time. DragonDOS waits for each with SYNC, which the controller's DRQ ends as
;; FIRQ; SuperDOS has <DSKREG> halt the processor until DRQ.
;;
;; When the controller ends the operation its NMI comes to <DOSNMI>, which returns here with the status. A write
;; with <WRTCHK_OP>'s status mask reads the sector back if VERIFY is on, or always on the directory's tracks.
;;
;; In:   DCOPC = the operation, DCDRV, DCTRK, DSEC, DCBPT = its arguments
;; Out:  B = 0 and carry clear when it worked, else the error's code and carry set, DCSTA = the status
DSKCON = $C169

DSKCON_DRIVE = $C179

DSKCON_OPERATION = $C181

DSKCON_REFUSE = $C183

DSKCON_START = $C18C

DSKCON_SECTOR = $C1B5

DSKCON_TRY = $C1B8

DSKCON_STATUS = $C1CF

DSKCON_ERROR = $C1E0

DSKCON_WORKED = $C1E4

DSKCON_CHECK = $C1FA

DSKCON_TRIED = $C1FD

DSKCON_TRACK = $C21F

DSKCON_RESTORE = $C224

DSKCON_DONE = $C230

DSKCON_RETURN = $C235

;; Turns <DCSTA> into an error's code: the highest of the controller's bits that <STAMSK> left picks one, from ?WP ERROR
;; for bit 6 to ?LD ERROR for bit 2. Bit 7, not ready, which only the mask of a checked write leaves, gives ?? ERROR.
;;
;; Out:  B = the code, carry set
DSKERR = $C236

DSKERR_DRIVE = $C244

DSKERR_TIMEOUT = $C24C

DSKERR_TRACK = $C254

DSKERR_STATUS = $C25C

DSKERR_BIT = $C261

DSKERR_UNKNOWN = $C269

DSKERR_RETURN = $C26B

;; Selects <DCDRV>, turns the motors on, and tells the controller which track the drive's head is on.
;;
;; Out:  carry = set for a drive but 1 to 4, except 0 in SuperDOS, which makes it 1
SELDRV = $C26E

SELDRV_BAD = $C27C

;; Returns: the hooks DragonDOS does not use point here.
DOSRTS = $C27E

SELDRV_LATCH = $C27F

;; Restores the head to track 0. <DSKCON> calls each operation through <DSKOPS> with the direct page at $FF00.
;;
;; In:   X = the buffer, Y = 0, the count for waiting
;; Out:  A = the controller's status and carry clear, or $FE and carry set when it did not answer
RESTOR_OP = $C2A1

;; Moves the head to <DCTRK>, unless it is there. See: <RESTOR_OP>
SEEK_OP = $C2A7

SEEK_OP_GO = $C2B5

SEEK_OP_COMMAND = $C2B9

SEEK_OP_WAIT = $C2C8

;; Reads a sector's address. See: <RESTOR_OP>
RDADDR_OP = $C2D0

;; Reads a sector. See: <RESTOR_OP>
REDSCT_OP = $C2D3

REDSCT_OP_WAIT = $C2E1

REDSCT_OP_BYTE = $C2F2

REDSCT_OP_READ = $C2F3

;; Reads a sector without keeping it, but for its first two bytes, which go in <FP0EXP> for <BOOT>. See:
;; <RESTOR_OP>
CHKSCT_OP = $C2FB

CHKSCT_OP_WAIT = $C30C

;; Stops an operation the controller has not ended. See: <RESTOR_OP>
DSKOP_TIMEOUT = $C31B

CHKSCT_OP_READ = $C327

CHKSCT_OP_BYTE = $C334

;; Writes a sector. See: <RESTOR_OP>
WRTSCT_OP = $C33B

;; Writes a sector, with bit 7 of the status mask set, which has <DSKCON> check it. See: <RESTOR_OP>
WRTCHK_OP = $C33E

WRTSCT_OP_GO = $C340

WRTSCT_OP_WAIT = $C34E

WRTSCT_OP_BYTE = $C358

WRTSCT_OP_WRITE = $C35B

;; Writes a track. The buffer has groups of three bytes: a count, a byte to write that many times, 0 for 256, and a
;; byte to write once. See: <RESTOR_OP>
WRTTRK_OP = $C361

WRTTRK_OP_GROUP = $C36F

WRTTRK_OP_BYTE = $C371

;; Sets write precompensation past track 16. In SuperDOS it lasts only until an operation puts `HALTED`'s value, which
;; doesn't have it, in the latch: after a sector's first byte, or before a track's.
PRECMP = $C382

PRECMP_OFF = $C38F

PRECMP_SET = $C394

;; Runs DSKINIT [drive[,sides[,tracks]]]: formats a disk, 1 side and 40 tracks unless told, reads each sector back,
;; and writes an empty directory on tracks 20 and 16.
;;
;; In DragonDOS a disk with one side and 80 tracks gets a map with only its first 40 tracks free, as <MAKMAP> goes by
;; the sides.
;;
;; Errors: ?FC ERROR for zero sides or tracks, ?PR ERROR for others but 1 or 2 sides or 40 or 80 tracks, ?DN ERROR for a
;;       drive <GETDRV> doesn't take
DSKINI = $C397

DSKINI_PR = $C3B9

DSKINI_DEFAULT = $C3BC

DSKINI_SIDE = $C3C1

DSKINI_TRACKS = $C3C3

DSKINI_GO = $C3C5

DSKINI_TRACK = $C3E5

DSKINI_NEXT = $C404

DSKINI_CHECK = $C411

DSKINI_CLEAR = $C426

;; Makes the free sector map in <SECBUF> and the buffer after it, and writes it as sectors 1 and 2 of a track.
;;
;; In:   A = the track
DSKINI_MAP = $C43F

DSKINI_WRITE = $C445

DSKINI_ERROR = $C456

DSKINI_ENTRIES = $C459

DSKINI_ENTRY = $C460

;; Writes the directory entries' sectors, 3 to 18, on <DCTRK>, all alike.
DSKINI_SECTORS = $C46E

DSKINI_SECTOR = $C473

;; Makes a free sector map in <SECBUF> and the buffer after it: every sector free but the first
;; 18 of tracks 20 and 16, which on a disk with two sides leaves their second side free.
MAKMAP = $C480

MAKMAP_DISK = $C48C

MAKMAP_FREE = $C4A3

MAKMAP_FREE_MORE = $C4B4

MAKMAP_TWO = $C4B9

MAKMAP_USED = $C4BC

MAKMAP_TRACK = $C4C4

;; Checks that each sector of <DCTRK> can be read, on both sides if there are two.
CHKTRK = $C4CE

CHKTRK_SIDE = $C4D6

CHKTRK_SECTOR = $C4D8

CHKTRK_DONE = $C4E4

;; Makes the image of a track to format, for <WRTTRK_OP>, at <DCBPT>: 18 sectors in the order of <SECORD>.
;;
;; In:   DCTRK = the track, RECLFT = the side, 0 or 1
MAKTRK = $C4E5

MAKTRK_SECTOR = $C4F2

MAKTRK_COPY = $C513

;; Reads a comma and a number from 1 to 255, if the statement goes on.
;;
;; Out:  B = the number and zero clear, or zero set at the statement's end
GETOPT = $C516

;; Runs BACKUP [drive[ TO drive[,sides[,tracks]]]]: copies a disk sector by sector, with as much memory as is free
;; at a time, asking for the disks in turn when both are in one drive.
;;
;; U points at 16 bytes on the stack: for each disk its drive, track, sector, message and buffer, laid out from
;; <BAKDRV>, then the sectors on a track and the pages of buffer.
;;
;; Errors: ?OM ERROR with less than a page free, ?FC ERROR for zero sides or tracks, ?SN ERROR for others but
;;       1 or 2 sides or 40 or 80 tracks
BACKUP = $C520

BACKUP_SN = $C58F

BACKUP_TWO = $C592

BACKUP_TRACKS = $C598

BACKUP_EIGHTY = $C5A7

BACKUP_START = $C5AB

BACKUP_SOURCE = $C5AC

BACKUP_SECTOR = $C5B2

BACKUP_DONE = $C5BB

BACKUP_READ = $C5BC

BACKUP_READ_ONE = $C5CE

;; Writes the sectors BACKUP has read to the other disk.
;;
;; In:   A = how many, U = BACKUP's 16 bytes
;; Out:  A = 0
BAKFLS = $C5D5

BAKFLS_SECTOR = $C5DE

BAKFLS_DONE = $C5E3

;; Reads or writes BACKUP's next sector, and moves on to the one after it. When a read fails, DragonDOS writes the
;; sectors before it first.
;;
;; In:   B = <DSKTRY>'s operation, X = the disk's part of BACKUP's 16 bytes, U = those bytes
BAKXFR = $C5E4

BAKXFR_ERROR = $C607

BAKXFR_NEXT = $C60D

BAKXFR_PAGE = $C61B

;; Asks for BACKUP's source or destination disk and waits for a key, when they share a drive.
;;
;; In:   X = the disk's part of BACKUP's 16 bytes, U = those bytes
BAKASK = $C61F

;; Reads a number from 1 to 255.
;;
;; Out:  B = the number, zero clear
;; Keeps: Y, U
;; Errors: ?FC ERROR for zero
GETNZB = $C63F

GETNZB_DONE = $C64A

;; Runs a DragonDOS command, for <GONE_DISPATCH>, or hands its token to the cartridge after this one's table.
;;
;; In:   A = the token
DOSCMD = $C64C

DOSCMD_SN = $C656

DOSCMD_OURS = $C659

DOSCMD_NEXT = $C663

;; Runs a DragonDOS function, or hands its token to the next table.
;;
;; In:   B = the token's place in BASIC's functions, times two
DOSFUN = $C667

DOSFUN_OURS = $C66D

DOSFUN_NEXT = $C679

;; Writes each buffer that has changed to its disk, and empties the buffers.
FLUSHB = $C67D

FLUSHB_BUFFER = $C680

GETDRV_DONE = $C68E

;; Reads a drive's number.
;;
;; Out:  B = the drive, 1 to 4
;; Errors: ?DN ERROR for any other, but SuperDOS makes 0 drive 1
GETDRV = $C68F

;; Raises ?DN ERROR.
DNERR_DOS = $C699

;; Raises ?PR ERROR: a parameter is wrong.
PRERR = $C69C

;; Handles every error, DragonDOS's own and BASIC's, which come by the <RVEC17> hook: notes its code and line, and
;; goes to ERROR GOTO's line when there is one and a program is running, or prints it. SuperDOS goes to the line without
;; starting a new one on the screen, and with the cassette's motor and the sound as they are.
;;
;; In:   B = the error's code
DOSERR = $C69E

DOSERR_SHOW = $C6C1

DOSERR_PRINT = $C6CF

DOSERR_GOTO = $C6D2

;; RESET's warm start: resets the disks and stops AUTO, then goes on to BASIC's.
DOSWRM = $C6DF

;; The controller's NMI, at the end of an operation: drops what the interrupt saved, and returns to <DSKCON> from
;; the operation that was waiting.
;;
;; Out:  A = the controller's status, carry clear
DOSNMI = $C6F7

DOSNMI_RETURN = $C6FF

;; The field sync interrupt: turns the motors off once <MOTCNT> runs out, after writing the buffers that changed,
;; then goes on to BASIC's handler.
DOSIRQ = $C700

DOSIRQ_BASIC = $C71E

DOSIRQ_ERROR = $C721

;; Checks that a page of memory is free besides 256 bytes for the stack, and raises ?OM ERROR when it is not. Nothing
;; calls it: <COPY> has the same check of its own.
CHKROM = $C724

CHKROM_OM = $C731

;; Writes the buffers to their disks, then copies the directory sectors that changed from track 20 to track 16, up to
;; four at a time in the buffers.
;;
;; A sector changed on two drives is copied on the first only, as that clears every drive's bit. In DragonDOS an error
;; returns without dropping the eight bytes on the stack, so the return goes astray. The eight are the drive's bit, the
;; caller's drive, the count of sectors read, the sector looked at, and the numbers of the sectors read.
;;
;; Out:  B = 0 and zero set, or an error's code
DIRSYN = $C734

DIRSYN_DRIVE = $C751

DIRSYN_SECTOR = $C757

DIRSYN_NEXT = $C77D

DIRSYN_NEXT_DRIVE = $C787

;; Writes the sectors <DIRSYN> has read to track 16.
DIRSYN_WRITE = $C797

DIRSYN_WRITE_ONE = $C79B

DIRSYN_WRITE_NEXT = $C7AB

DIRSYN_RETURN = $C7AF

;; FIRQ: reads PIA 1's controls, which leaves the request's flag set, and returns. In DragonDOS the controller's DRQ
;; comes here when no operation waits for it.
DOSFRQ = $C7B0

;; Reads a file's name and finds the file. See: <PRSNAM>, <OPNFIL>
OPNNAM = $C7B7

;; Reads a file's name, [drive:]name[.extension] or name[.extension][:drive], into <NAMBUF>.
;;
;; The name has letters, which lower case is made upper, digits and hyphens. A slash does for the dot. A ninth
;; character ends the name, with what follows it.
;;
;; In:   X = the name, B = its length, Y = the extension to use if there is none
;; Out:  B = 0 and zero set, or ?FS ERROR's code
;; Errors: ?DN ERROR for a drive but 1 to 4; SuperDOS gives ?LS ERROR's code instead
PRSNAM = $C7BE

PRSNAM_CLEAR = $C7CC

PRSNAM_FIRST = $C7F6

PRSNAM_DRIVE = $C800

PRSNAM_CHAR = $C811

PRSNAM_DOT = $C81E

PRSNAM_FS = $C829

PRSNAM_EXTENSION = $C82C

PRSNAM_LETTER = $C83A

PRSNAM_DIGIT = $C84E

PRSNAM_STORE = $C85A

PRSNAM_FULL = $C867

PRSNAM_DONE = $C87A

;; Opens the file named in <NAMBUF>: finds its file control block, or fills a free one from its directory entry. A
;; file that is not on the disk gets one too, with $80 in <FCBATR>.
;;
;; The drive's count of open files goes up in the next drive's descriptor, which for drive 4 is the high byte of the
;; first buffer's address in <BUFTAB>, so that buffer moves up a page.
;;
;; Out:  A = the file control block's number, X = its <FCBPOS>, B = 0 and zero set, or ?NE ERROR's code when the
;;       file is not on the disk, or another error's
OPNFIL = $C87C

OPNFIL_OPEN = $C884

OPNFIL_OPEN_CHAR = $C890

OPNFIL_OPEN_OTHER = $C89C

OPNFIL_OPEN_NEXT = $C89F

OPNFIL_FREE = $C8AE

OPNFIL_RETURN = $C8BE

OPNFIL_NEW = $C8BF

OPNFIL_NAME = $C8C6

OPNFIL_CLEAR = $C8DB

OPNFIL_SECTOR = $C8F6

OPNFIL_ENTRY = $C908

OPNFIL_CHAR = $C91D

OPNFIL_NEXT = $C928

OPNFIL_MISSING = $C944

OPNFIL_DONE = $C947

OPNFIL_RESULT = $C94E

OPNFIL_FOUND = $C954

;; Reads from a file, and adds the count to its read position, wherever the read starts. See: <RDWFIL>
REDFIL = $C991

;; Writes over part of a file. See: <RDWFIL>
RDWFIL_WRITE = $C997

;; Checks that the whole sectors of part of a file can be read, passing over one only partly in it. See: <RDWFIL>
RDWFIL_CHECK = $C99A

;; Moves bytes between a file's sectors and memory. A whole sector goes straight there, and part of one goes through a
;; buffer, which is written once its last byte is, or later.
;;
;; In:   CURFCB = the file, IOMODE = what to do, U and B = the position, the sector and the byte in it, Y = the
;;       count of bytes, X = the memory
;; Out:  B = 0 and zero set, or an error's code
RDWFIL = $C99E

RDWFIL_POSITION = $C9C2

RDWFIL_START = $C9C4

RDWFIL_SECTOR = $C9C9

RDWFIL_COUNT = $C9CE

RDWFIL_FIND = $C9D7

;; Drops four bytes from the stack and returns.
DROP4 = $C9EF

RDWFIL_MOVE = $C9F2

RDWFIL_READ = $CA03

RDWFIL_WRITE_ONE = $CA08

RDWFIL_MOVED = $CA0B

RDWFIL_PART = $CA22

RDWFIL_PUT = $CA44

RDWFIL_PUT_BYTE = $CA46

RDWFIL_GET = $CA60

RDWFIL_GET_BYTE = $CA65

RDWFIL_NEXT = $CA6C

RDWFIL_DONE = $CA89

;; Finds the disk sector that a sector of a file is in, by the two extents in its file control block, or by finding
;; the extent it is in and putting that and the next there.
;;
;; In:   CURFCB = the file, U = the file's sector, from 0
;; Out:  D = the disk's sector and zero set, or B = an error's code
SECLSN = $CA8B

SECLSN_FIRST = $CA8E

SECLSN_SECOND = $CAA2

SECLSN_FOUND = $CAB4

SECLSN_FIND = $CAB7

SECLSN_RETURN = $CAC8

SECLSN_EXTENT = $CACA

SECLSN_AGAIN = $CAF7

;; Finds the extent that a sector of a file is in, going through its directory entries.
;;
;; In:   CURFCB = the file, X = its file control block, U = the file's sector
;; Out:  Y = the extent, or past the last the entry's last place for one, EXTSEC = the file's sectors up to its end,
;;       EXTDIR = the directory entry's number, U = where it is, B = 0 and zero set, or an error's code
FNDEXT = $CAF9

FNDEXT_ENTRY = $CB17

FNDEXT_EXTENTS = $CB20

FNDEXT_EXTENT = $CB22

FNDEXT_CONTINUED = $CB4D

FNDEXT_LAST = $CB53

FNDEXT_DONE = $CB55

;; Drops two bytes from the stack and returns.
DROP2 = $CB56

;; Writes to a file, making it when there is none and longer when what is written goes past its end, and checks what
;; it wrote if VERIFY is on.
;;
;; In:   A = the file control block's number, X = where from, U = the count of bytes, Y and B = the position, which
;;       may be no further than the file's end
;; Out:  B = 0 and zero set, or an error's code
WRTFIL = $CB59

WRTFIL_LENGTH = $CB6F

WRTFIL_RETURN = $CB78

WRTFIL_CREATE = $CB79

WRTFIL_CHECK = $CB82

WRTFIL_PE = $CB8F

WRTFIL_EXIT = $CB91

WRTFIL_EXTEND = $CB92

WRTFIL_LONGER = $CBB8

WRTFIL_GROW = $CBBC

WRTFIL_WRITE = $CBC0

WRTFIL_ERROR = $CBE9

;; Makes a file longer: takes sectors from those set aside for its drive, or sets more aside, and adds them to its
;; last extent or in new ones.
;;
;; Its 12 bytes on the stack are the sectors wanted, the extent, the directory entry, the sector after the extent,
;; the drive's descriptor, and the bytes to add.
;;
;; In:   CURFCB = the file, D = the bytes to add
;; Out:  B = 0 and zero set, or an error's code
EXTFIL = $CBEC

EXTFIL_COUNT = $CC1C

EXTFIL_SECTORS = $CC22

EXTFIL_FIRST = $CC37

EXTFIL_LAST = $CC4F

EXTFIL_FOUND = $CC58

EXTFIL_SWAP = $CC7C

EXTFIL_ALLOCATE = $CC8D

EXTFIL_RESERVE = $CC92

EXTFIL_TAKE = $CC9D

EXTFIL_ADD = $CCA5

EXTFIL_ADDED = $CCB2

EXTFIL_LENGTH = $CCCA

EXTFIL_SIZE = $CCDB

EXTFIL_RETURN = $CCE2

EXTFIL_NEW = $CCE8

EXTFIL_START = $CCF7

EXTFIL_ENTRY = $CCFD

EXTFIL_CLEAR = $CD25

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
ALCSEC = $CD31

ALCSEC_BELOW = $CD5B

ALCSEC_BELOW_NONE = $CD5D

ALCSEC_BELOW_TRACK = $CD61

ALCSEC_ABOVE = $CD74

ALCSEC_ABOVE_TRACK = $CD7C

ALCSEC_GOT = $CD89

ALCSEC_FREE = $CD8C

ALCSEC_ANY = $CD8F

ALCSEC_MAP = $CD95

ALCSEC_MAP_READ = $CD9D

ALCSEC_BYTE = $CDA1

ALCSEC_RUNS = $CDAC

ALCSEC_RUN = $CDB1

ALCSEC_RUN_END = $CDBF

ALCSEC_RUN_NEXT = $CDC6

ALCSEC_BIT = $CDE1

ALCSEC_BACK = $CDE6

ALCSEC_BEST = $CDED

ALCSEC_LAST = $CE04

ALCSEC_TAKE = $CE0E

ALCSEC_TAKE_ONE = $CE11

ALCSEC_TAKE_NEXT = $CE24

ALCSEC_FULL = $CE2B

ALCSEC_RETURN = $CE34

;; Finds a sector's bit on the map, for <ALCSEC>, and reads that part of the map if it is not the last read.
;;
;; In:   Y = the directory's first sector, U = the sector, <ALCSEC>'s bytes from 2,S
;; Out:  X = the map's byte, A = the bit, zero clear when the sector is free
ALCBIT = $CE3A

ALCBIT_SECTOR = $CE4B

ALCBIT_BIT = $CE5E

;; Finds a file's length.
;;
;; In:   A = the file control block's number
;; Out:  U and A = the length, B = 0 and zero set, or ?FF ERROR's code
FILLEN = $CE79

FILLEN_RETURN = $CE83

FILLEN_FIND = $CE84

FILLEN_COUNT = $CE99

FILLEN_KEEP = $CEA7

FILLEN_DONE = $CEAA

FILLEN_EXIT = $CEAB

;; Finds a file control block.
;;
;; In:   CURFCB = its number
;; Out:  X = where it is
;; Keeps: D
FCBADR = $CEAC

;; Closes the files on a drive.
;;
;; In:   DCDRV = the drive
;; Out:  B = 0 and zero set, or an error's code
CLSDRV = $CEBB

CLSDRV_FILE = $CEBF

CLSDRV_NEXT = $CECB

CLSDRV_DONE = $CECF

;; Closes a file, if it is open: gives back the sectors set aside for its drive, writes the buffers, and forgets the
;; drive's directory, when it has no other file open.
;;
;; <OPNFIL> counts a drive's files in the next one's descriptor, so for drive 1 that is always, and for the others when
;; the count of the drive before's files, which each close here takes one from, is or comes to 0.
;;
;; In:   A = the file control block's number
;; Out:  B = 0 and zero set, or an error's code
CLSFIL = $CED1

CLSFIL_CURRENT = $CED3

CLSFIL_LAST = $CEF3

CLSFIL_WRITE = $CF04

CLSFIL_RETURN = $CF0E

CLSFIL_EXIT = $CF13

;; Makes a file for a file control block. When there is one of the name already it becomes the name's BAK, and the BAK
;; before it is deleted.
;;
;; DragonDOS's check for a file that is not on the disk looks <FCBPOS> bytes too far, at an extent: with no file of the
;; name its BAK is deleted all the same, and a file whose second extent's sector has bit 7 set gives ?FE ERROR.
;;
;; In:   A = the file control block's number
;; Out:  CURFCB = the new file's file control block's number, B = 0 and zero set, or an error's code
CREFIL = $CF14

CREFIL_NAME = $CF22

CREFIL_RENAME = $CF4F

CREFIL_CLOSE = $CF61

CREFIL_NEW = $CF69

CREFIL_CHECK = $CF7E

CREFIL_RETURN = $CF89

CREFIL_ENTRY = $CF8A

CREFIL_CLEAR = $CF9B

CREFIL_CLEAR_ENTRY = $CFA4

CREFIL_ENTRY_NAME = $CFAD

CREFIL_EXIT = $CFB5

;; Deletes a file: marks its directory entries deleted, and frees its sectors.
;;
;; In:   A = the file control block's number
;; Out:  B = 0 and zero set, or an error's code
;; Errors: gives ?PT ERROR's code for a protected file and ?FF ERROR's when there is none
DELFIL = $CFB6

DELFIL_ENTRY = $CFCD

DELFIL_EXTENTS = $CFD6

DELFIL_EXTENT = $CFDE

DELFIL_NEXT = $CFEE

DELFIL_DONE = $D00B

DELFIL_RETURN = $D00C

;; Puts sectors back on a drive's map.
;;
;; In:   DCDRV = the drive, X = the first sector, B = how many
;; Out:  B = 0 and zero set, or an error's code
FRESEC = $D012

FRESEC_COUNT = $D031

FRESEC_MAP = $D041

FRESEC_BIT = $D061

FRESEC_BITS = $D066

FRESEC_SECTOR = $D06A

FRESEC_BYTES = $D07D

FRESEC_NEXT = $D08B

FRESEC_AGAIN = $D095

FRESEC_IV = $D098

FRESEC_ERROR = $D09A

FRESEC_RETURN = $D09C

;; Protects a file, or stops protecting it.
;;
;; In:   A = the file control block's number, B = 1 to protect it or 0
;; Out:  B = 0 and zero set, or an error's code
SETPRT = $D09D

SETPRT_OFF = $D0AC

SETPRT_RETURN = $D0BB

;; Checks that a file is on the disk and not protected.
;;
;; In:   A = the file control block's number
;; Out:  X = the file control block, B unchanged and zero set, or an error's code
CHKFIL = $D0BC

CHKFIL_FF = $D0CC

CHKFIL_RETURN = $D0CE

;; Gives a file the name in <NAMBUF>, in its directory entry and its file control block.
;;
;; In:   A = the file control block's number
;; Out:  B = 0 and zero set, or an error's code
RENFIL = $D0CF

RENFIL_NAME = $D0D9

RENFIL_ENTRY = $D0F1

RENFIL_RETURN = $D0FB

;; Finds a directory entry that is not in use, and marks its buffer changed.
;;
;; DragonDOS's count is also the flag to leave the first entry, a mistake: when it is 128 or more at a sector's start,
;; it is negated, an entry is passed over and the number is wrong. SuperDOS has the flag in <CRENUM>.
;;
;; In:   A = the entry to start at, 0 or 1
;; Out:  A = its number, U = where it is, X = its buffer's descriptor, B = 0 and zero set, or an error's code
;; Errors: gives ?FD ERROR's code when the directory is full
FNDDIR = $D0FC

FNDDIR_SECTOR = $D10B

FNDDIR_ENTRY = $D123

FNDDIR_NEXT = $D12A

FNDDIR_FOUND = $D142

FNDDIR_RETURN = $D14A

;; Counts a drive's free sectors.
;;
;; In:   DCDRV = the drive
;; Out:  X = how many, B = 0 and zero set, or an error's code
FRECNT = $D14D

FRECNT_RETURN = $D161

;; Counts the free sectors on one sector of a map.
;;
;; In:   Y = the map's sector, X = the count so far
FRECNT_MAP = $D162

FRECNT_BYTE = $D16F

FRECNT_BIT = $D171

FRECNT_NEXT = $D176

;; Finds a drive's descriptor, and reads its disk's directory for the disk's size if that is not known yet.
;;
;; In:   DCDRV = the drive
;; Out:  X = the descriptor, B = 0 and zero set, or an error's code
;; Errors: gives ?IV ERROR's code when the disk is not DragonDOS's
DRVINF = $D17D

DRVINF_SIDES = $D1C0

DRVINF_DIRECTORY = $D1CD

DRVINF_DONE = $D1CF

DRVINF_IV = $D1D1

DRVINF_RETURN = $D1D3

;; Reads a directory entry.
;;
;; DragonDOS's division is signed, a mistake: from entry 128 on it takes the first sector, and X is far past the buffer.
;;
;; In:   DCDRV = the drive, B = the entry's number
;; Out:  X = where it is, DIRBUF = its buffer's descriptor, B = 0 and zero set, or an error's code
GETDIR = $D1D4

GETDIR_SECTOR = $D1D6

;; Reads a directory entry to change it: its buffer is marked changed.
;;
;; In:   DCDRV = the drive, B = the entry's number
;; Out:  A and B as they were, X = where the entry is and zero set, or B = an error's code
GETDRW = $D208

;; Finds a sector's buffer.
;;
;; In:   DCDRV = the drive, Y = the sector
;; Out:  X = the buffer's descriptor with zero set, or B = $FF with zero clear and U = an empty buffer's, or 0
FNDBUF = $D21B

FNDBUF_BUFFER = $D222

FNDBUF_OTHER = $D239

FNDBUF_EMPTY = $D23D

FNDBUF_NEXT = $D23F

FNDBUF_RETURN = $D246

;; Reads a sector into a buffer, unless one has it.
;;
;; In:   DCDRV = the drive, Y = the sector
;; Out:  X = the buffer's descriptor, B = 0 and zero set, or an error's code
GETSEC = $D247

GETSEC_READ = $D25A

;; Takes the buffer used longest ago, writing it to its disk first if it has changed.
;;
;; When the write fails DragonDOS drops only four of the six bytes it saved, a mistake, so it returns to the address in
;; U. SuperDOS returns the error.
;;
;; Out:  X = its descriptor and zero set, or in SuperDOS B = an error's code
NEWBUF = $D274

NEWBUF_FIND = $D276

NEWBUF_AGE = $D27B

NEWBUF_OLDEST = $D286

NEWBUF_WRITE = $D295

;; Makes a buffer the last used.
;;
;; In:   X = its descriptor
USEBUF = $D29D

USEBUF_BUFFER = $D2A4

USEBUF_NEXT = $D2AA

;; Writes a buffer to its disk, if it has changed.
;;
;; A sector on the directory's track sets its bit in <DIRCHG>, which has no room for those of the second side, 19 to 36,
;; a mistake: their bits go in the first file control block.
;;
;; In:   X = its descriptor
;; Out:  B = 0 and zero set, or an error's code
PUTBUF = $D2B4

PUTBUF_CHANGED = $D2BA

PUTBUF_WRITTEN = $D2ED

PUTBUF_RETURN = $D2F2

;; Writes a sector by its number on the disk, without checking it.
;;
;; In:   DCDRV = the drive, Y = the sector, X = the data
;; Out:  X = the data, B = 0 and zero set, or an error's code
WRTLSN = $D2FA

WRTLSN_RETURN = $D2FF

;; Checks that a sector can be read, by its number on the disk. It does not move the head, a mistake, so after a write
;; over several tracks it reads the sectors of the last. See: <WRTLSN>
CHKLSN = $D303

;; Reads a sector by its number on the disk. See: <WRTLSN>
REDLSN = $D30A

;; Works out the track and sector of a sector's number, for <DSKTRY>.
;;
;; In:   DCDRV = the drive, Y = the sector's number, X = the data
;; Out:  DCTRK, DSEC, DCBPT
LSNTRK = $D311

LSNTRK_TRACK = $D321

;; Runs COPY name TO name, by way of the free memory.
;;
;; Its seven bytes on the stack are the two files' control blocks, the bytes to read at a time and the position after
;; them.
;;
;; Errors: ?OM ERROR with less than a page free, besides one for the stack
COPY = $D332

COPY_ERROR = $D36B

COPY_FILE = $D36E

COPY_PART = $D375

COPY_MORE = $D38B

COPY_END = $D39D

COPY_READ = $D3B2

COPY_DONE = $D3DB

;; Runs MERGE name: loads a BASIC program after the one in memory, then moves its lines into that one, each in place
;; of any with its number.
MERGE = $D3E5

MERGE_LINE = $D409

MERGE_CHAR = $D418

MERGE_DONE = $D42B

LODFM = $D431

LODERR = $D433

;; Puts a line in the program, in place of the one with its number if there is one.
;;
;; In:   LINHDR = the line, BINVAL = its number, TMPLOC = its length
PUTLIN = $D436

PUTLIN_DELETE = $D445

PUTLIN_INSERT = $D44D

PUTLIN_COPY = $D45D

;; Reads the header of the file just opened.
;;
;; Out:  A = its type, 1 BASIC or 2 machine language, X = the header, B = 0 and zero set, or an error's code
;; Errors: ?FM ERROR when it has no header
REDHDR = $D46C

REDHDR_CHECK = $D47E

;; RUN's hook: turns ERROR GOTO off, forgets the last error, and loads and runs a disk file when a name in quotes
;; follows.
RUNDSK = $D490

RUNDSK_FILE = $D4A2

;; Runs LOAD name[,address]: loads a BASIC program, or a machine language file at its own address or the one given.
LOAD = $D4A7

;; Loads a file, and runs it if B is not zero.
LOADFL = $D4A8

LOAD_BASIC_END = $D4BD

LOAD_END = $D4CE

LOAD_PROMPT = $D4DC

;; Reads a BASIC program in where the program starts, which <TXTTAB> says, and links its lines.
;;
;; In:   X = its header
;; Out:  VARTAB = its end, ARYEND = the end of what was read
;; Errors: ?OM ERROR when there is no room
LODBAS = $D4E0

LODBAS_READ = $D4ED

LODBAS_RETURN = $D503

LODBIN = $D504

LODBIN_READ = $D524

;; Runs SAVE name, for the BASIC program, or SAVE name,start,end,run, for the machine language from start up to end,
;; which DragonDOS leaves out and SuperDOS saves too.
;;
;; Errors: ?PR ERROR when end is before start, ?FC ERROR when end is 32K or more past start
SAVE = $D53F

;; Makes the file to save, with the name in <FPA0>'s string and the extension at Y.
SAVNEW = $D572

SAVNEW_CREATE = $D57B

;; Reads a comma and an address.
;;
;; Out:  X = the address
COMADR = $D581

SAVE_BASIC = $D587

SAVE_FILE = $D5A1

SAVE_ERROR = $D5BB

SAVE_DATA = $D5BE

;; Runs CHAIN name[,line]: loads a BASIC program and runs it, from a line if one is given, with the variables of the
;; one before.
;;
;; DragonDOS leaves <STRTAB> at the top of string space, so the program's first new strings go over the old ones' text
;; unless it uses FRE$ first, as the manual says to. SuperDOS does not clear the variables on the way, so <STRTAB> stays
;; below the old strings.
CHAIN = $D5D3

CHAIN_DOWN = $D606

CHAIN_UP = $D611

CHAIN_UP_BYTE = $D617

CHAIN_MOVED = $D61F

CHAIN_START = $D652

CHAIN_RUN = $D661

;; Copies each string that a variable has in the program to the string space, as CHAIN is about to load over it.
;;
;; Keeps: X, CHARAD
KEPSTR = $D669

KEPSTR_VARIABLE = $D671

KEPSTR_NEXT = $D67B

KEPSTR_ARRAYS = $D67F

KEPSTR_ARRAY = $D681

KEPSTR_ELEMENT = $D698

KEPSTR_NEXT_ARRAY = $D6A1

KEPSTR_DONE = $D6A5

;; Copies one string to the string space, unless it is empty. Its check for one that is there already compares the
;; descriptor's address instead of the text's, a mistake, so a variable's string is copied again.
;;
;; In:   X = its descriptor
KEPONE = $D6AD

KEPONE_DONE = $D6C6

;; Reads a file's name from the statement and finds the file, with DAT for a name without an extension. See: <OPNSTR>
OPNDAT = $D6C8

;; Reads a file's name from the statement and finds the file, with BAS for a name without an extension. See: <OPNSTR>
OPNBAS = $D6CE

;; Reads a file's name from the statement and finds the file; a name without an extension has none. See: <OPNSTR>
OPNANY = $D6D4

OPNEXP = $D6D8

;; Finds the file that the string in <FPA0> names, and lets go of the string.
;;
;; In:   Y = the extension for a name without one
;; Out:  A = the file control block's number, X = the string's text, B = 0 and zero set, or an error's code
OPNSTR = $D6E2

OPNERR = $D6F8

;; <CLSONE>'s hook: closes every disk file. BASIC closes a device's file through it, so CLOSE closes them all whatever
;; drive it names, and so do RUN and the cassette commands.
CLSDSK = $D6FB

CLSDSK_FILE = $D6FF

CLSDSK_DONE = $D708

CLSDSK_RETURN = $D70A

;; Closes one drive's files, for CLOSE, from <SETDEV>'s hook. No hook points here, and the address it looks for is
;; <SETDEV>'s own, not CLOSE's.
CLSNUM = $D70B

CLSERR = $D71D

;; <LINEIN>'s hook: closes every disk file, then prints AUTO's next line number if there is one.
LINDSK = $D720

;; Runs CREATE name[,length]: makes a data file, of zero bytes unless told, with whatever its sectors had.
CREATE = $D725

CREATE_FILE = $D732

CREATE_LONG = $D746

CREATE_REST = $D75C

CREATE_EXTEND = $D76E

CREATE_DONE = $D773

;; Runs KILL name: deletes a file.
KILL = $D774

KILL_ERROR = $D77E

;; Runs PROTECT ON name or PROTECT OFF name. With neither it protects the file, but takes the name's first character
;; for the word.
PROTEC = $D781

PROTEC_ON = $D78E

PROTEC_SET = $D792

PROTEC_NAME = $D798

PROTEC_OFF = $D7A0

;; Runs RENAME name TO name.
RENAME = $D7A5

RENAME_FE = $D7C2

RENAME_ERROR = $D7C4

;; Runs FLREAD name[,FROM position][,FOR length];variable: reads a string that a comma or a colon does not end.
FLREAD = $D7C7

;; Reads FREAD's and FLREAD's name and options, and the file's next bytes into <LINBUF>.
REDSET = $D7D6

REDSET_READ = $D7F0

;; Runs FREAD name[,FROM position][,FOR length];variables: reads values from a file, as INPUT does from the keyboard.
FREAD = $D7FB

;; Ends FREAD and FLREAD: moves the file's read position back over what was read and not used, and to the end of FOR's
;; length.
REDEND = $D803

REDEND_LENGTH = $D819

REDEND_DONE = $D82A

REDEND_RETURN = $D82C

REDEND_ERROR = $D82D

;; Reads the options of FREAD, FLREAD and FWRITE: FROM a position, with the file's end otherwise, and FOR a length.
;;
;; Out:  RECPOS = the position, SCNFLG = nonzero when FROM gave it, RECLFT = the length and RECFLG nonzero with FOR,
;;       DEVNUM = 1, the hooks' sign that a disk file is in use
;; Errors: ?FF ERROR when there is no file, ?ID ERROR in direct mode
FILOPT = $D830

FILOPT_NEXT = $D849

FILOPT_FOR = $D86A

FILOPT_SN = $D87B

FILOPT_FC = $D87E

FILOPT_TM = $D881

;; Makes the number in FPA0 a position or a length, up to 24 bits, and leaves it in <FPA0>+1 too.
;;
;; Out:  U = the number's high 16 bits, A = its low 8
;; Errors: ?FC ERROR when it is negative, ?TM ERROR for a string
GETPOS = $D884

GETPOS_BIT = $D892

GETPOS_DONE = $D89D

WRTERR = $D8A2

;; Runs FWRITE name[,FROM position][,FOR length];values: writes values to a file as PRINT shows them, with spaces up to
;; FOR's length. PRINT does the work, and <PUTDSK> takes its characters.
FWRITE = $D8A5

FWRITE_FILE = $D8B3

FWRITE_SPACE = $D8D3

FWRITE_END = $D8D8

FWRITE_DONE = $D8F4

DEVDSK_RETURN = $D8F9

;; <SETDEV>'s hook: lets devices 1 to 4, the drives, pass, for CLOSE.
DEVDSK = $D8FA

;; <OPEN>'s hook: BASIC's OPEN for the screen, the cassette or the printer. A drive gives ?DN ERROR, as files need no
;; opening.
OPNDSK = $D902

DEVDSK_DN = $D914

;; <PUTCHR>'s hook: adds a character to FWRITE's buffer, and writes the buffer when it is full.
;;
;; In:   A = the character
PUTDSK = $D917

PUTDSK_CHAR = $D91D

PUTDSK_STORE = $D927

PUTDSK_NEXT = $D950

PUTDSK_POSITION = $D95B

PUTDSK_DONE = $D95E

;; <INPRD>'s hook, when INPUT's line has no more values: reads FREAD's next item instead of asking for a line.
INPDSK = $D960

;; Ends FREAD's next item in <LINBUF> with a zero, reading more of the file when it goes past what was read. A comma, a
;; colon, or the end of a line, of FOR's length or of 255 characters ends it; for FLREAD a comma and a colon do not.
;;
;; At the end of FOR's length the zero replaces the last character, a mistake, so the item comes one short.
;;
;; Out:  X = the item, less one
REDITM = $D969

REDITM_START = $D971

REDITM_CHAR = $D985

REDITM_KEEP = $D9A1

REDITM_COUNT = $D9A9

REDITM_FULL = $D9BC

REDITM_END = $D9BE

;; Reads the file again from the start of FREAD's item, as the item goes past what was read.
REDMOR = $D9C8

;; Reads up to 255 bytes of FREAD's file into <LINBUF>.
REDBLK = $D9DC

REDBLK_PE = $D9FC

REDBLK_ERROR = $D9FE

;; Works out how many bytes FREAD can read: as many as it asks for, or up to the file's end.
;;
;; In:   X = the file control block, U = the bytes asked for
;; Out:  D and Y = the bytes to read, REDCNT = the same
;; Errors: ?PE ERROR at the file's end
REDLEN = $DA01

REDLEN_DONE = $DA26

;; Runs DIR [drive]: lists the drive's files with their lengths, a P in reverse after a protected one, and the bytes
;; free.
DIR = $DA35

DIR_DEFAULT = $DA3C

DIR_DRIVE = $DA3F

DIR_ENTRY = $DA44

DIR_NOT_PROTECTED = $DA70

DIR_NEXT = $DA92

DIR_END = $DA9A

;; Prints B characters of a name from X, with spaces for zeros.
PRTNAM = $DAAA

PRTNAM_CHAR = $DAB0

;; Prints the number in U and A, without the space <FOUT> puts before it.
PRTLEN = $DAB7

;; What DIR prints after the count of free bytes.
MSGFRE = $DACE

;; Runs AUTO [line[,increment]]: numbers the lines typed, from 100 in tens unless told, or from 10 in SuperDOS, until
;; one is empty.
;;
;; Errors: ?FC ERROR in a program
AUTO = $DADC

AUTO_DIRECT = $DAE7

AUTO_SN = $DB0F

AUTO_START = $DB12

;; Prints AUTO's next line number, if it is on, and puts it at the start of the line being typed; then goes on in
;; <LINEIN>, unless ENTER or BREAK is typed first, which ends AUTO.
AUTLIN = $DB27

AUTLIN_OFF = $DB2E

AUTLIN_NEXT = $DB30

AUTLIN_DIGIT = $DB53

AUTLIN_SPACE = $DB5C

AUTLIN_KEY = $DB61

AUTLIN_END = $DB6C

AUTLIN_CHAR = $DB82

;; Sounds one beep: eight zeros, as the cassette would have them.
BLEEP = $DB91

BLEEP_BYTE = $DB95

BLEEP_RETURN = $DB9C

;; Runs BEEP [count]: beeps, once unless told.
BEEP = $DB9D

BEEP_ONCE = $DBA3

BEEP_COUNT = $DBA5

BEEP_NEXT = $DBAB

BEEP_WAIT = $DBB9

BEEP_DONE = $DBBF

;; Runs WAIT n: waits for n milliseconds, or until BREAK.
WAIT = $DBC1

WAIT_ONE = $DBC8

WAIT_LOOP = $DBCD

;; Runs SWAP variable,variable: exchanges two variables' values.
;;
;; Errors: ?TM ERROR for a string and a number
SWAP = $DBD5

SWAP_BYTE = $DBF1

BOOT_BT = $DBFE

BOOT_ERROR = $DC00

;; Runs BOOT [drive]: loads sectors 3 to 18 of track 0 at <BOOTAD> and starts the system they have.
;;
;; Errors: ?BT ERROR when they do not start with "OS"
BOOT = $DC03

BOOT_DEFAULT = $DC0A

BOOT_DRIVE = $DC0D

BOOT_SECTOR = $DC2A

;; Runs DRIVE n: sets the drive that a command without one uses.
;;
;; DragonDOS skips the character after the number, so in a program it takes a colon more: `DRIVE 2:` at the end of a
;; line, or `DRIVE 2::` before another statement.
DRIVE = $DC3C

DRIVE_SN = $DC46

;; Runs ERROR GOTO line: sends errors to a line, or stops doing so for line 0.
ERRGTO = $DC49

ERRGTO_OFF = $DC6C

;; Reads a comma and a string variable.
;;
;; Out:  X = its descriptor
GETSTV = $DC70

;; Runs SREAD drive,track,sector,variable,variable: reads a sector's two halves into string variables.
SREAD = $DC79

SREAD_ERROR = $DCB1

;; Copies 128 bytes to a string variable.
;;
;; In:   U = the bytes, X = the variable's descriptor
SETSTR = $DCB4

;; Runs SWRITE drive,track,sector,string,string: writes a sector from two strings, with zeros after each up to 128
;; bytes.
;;
;; A string of more than 128 goes into the next half, or past the sector's end.
SWRITE = $DCC8

SWRITE_CLEAR = $DCEA

SWRITE_FIRST = $DCFD

SWRITE_WRITE = $DD0A

;; Reads a comma and an expression.
COMEXP = $DD14

;; Reads SREAD's and SWRITE's drive, track and sector.
;;
;; Errors: ?FC ERROR for a track past 79
GETSCT = $DD1A

GETSCT_DRIVE = $DD1F

GETSCT_RETURN = $DD32

GETSCT_FC = $DD33

;; Runs VERIFY ON or VERIFY OFF. VERIFY alone is ON, but skips a character.
VERIFY = $DD36

VERIFY_ON = $DD3F

VERIFY_SET = $DD46

VERIFY_STORE = $DD48

;; EOF's hook: for a string, a file's name, gives 1 when its read position is at its end, else 0. The manual has them
;; the other way round.
EOFDSK = $DD4D

EOFDSK_MORE = $DD6F

EOFDSK_END = $DD71

FUNERR = $DD77

;; Runs the LOC function: a file's read position.
LOC = $DD7A

;; Runs the LOF function: a file's length.
LOF = $DD88

;; Returns a number of up to 24 bits as a function's result.
;;
;; In:   U = the number's high 16 bits, A = its low 8
GIVPOS = $DD92

;; Runs the FREE function: the free bytes on a drive.
FREE = $DDA3

FREE_DEFAULT = $DDAC

FREE_DRIVE = $DDAF

;; Runs the ERL function: the line of the last error. One past 32767 comes out negative.
ERL = $DDBB

;; Returns D as a function's result. See: <GIVABF>
GIVWRD = $DDBE

;; Runs the ERR function: the code of the last error.
ERR = $DDC1

;; Runs the HIMEM function: the end of BASIC's memory, which CLEAR sets.
HIMEM = $DDC7

;; Runs the FRE$ function: the free bytes of string space, once it is collected.
FRESTR_DOS = $DDCB

;; <DSKCON>'s operations, by <DCOPC>.
DSKOPS = $DDD4

;; The order of the sectors on a formatted track: every other one, so that there is time between them.
SECORD = $DDE4

;; A track to format, in the groups of <WRTTRK_OP>: a count, a byte to write that many times, and a byte to write once.
;; To the controller $F6 is a C2 mark's byte, $F5 an A1 mark's, and $F7 the two check bytes.
TRKIMG = $DDF7

;; A sector's address, up to its track, side, sector and size, which <MAKTRK> puts in.
TRKIMG_SECTOR = $DE03

;; The rest of a sector: the address's check bytes, the data and the gap after it.
TRKIMG_DATA = $DE09

;; The gap at the track's end, which the index hole cuts short.
TRKIMG_END = $DE1B

;; What the cold start copies to RAM: a count, an address and the bytes for each block, then a zero.
RAMIMG = $DE1E

;; DragonDOS's commands' routines, in the order of <DCMWRD>.
DCMDSP = $DE53

;; DragonDOS's functions' routines, in the order of <DFNWRD>.
DFNDSP = $DE87

;; Where the cold start points the RAM hooks <RVEC0> to <RVEC18>: <DOSRTS> for the ones DragonDOS does not use.
HOOKS = $DE95

;; DragonDOS's functions' words, each with bit 7 set in its last letter.
DFNWRD = $DEBB

;; DragonDOS's commands' words, each with bit 7 set in its last letter.
DCMWRD = $DED4

;; What BACKUP asks for when both disks are in one drive.
MSGSRC = $DF55

MSGDST = $DF64

MSGKEY = $DF78

;; The extensions for a name without one: a BASIC program's.
EXTBAS = $DF87

;; A data file's.
EXTDAT = $DF8A

;; A machine language file's.
EXTBIN = $DF8D

;; None.
EXTNON = $DF90

;; The two-letter names of DragonDOS's errors, in the order of their codes from $80.
DERRTAB = $DF93

;; The sign-on.
DOSSGN = $DFBB

;; Leaves a PIA's control registers on the stack, and stores B in both.
;;
;; <DSKCON> comes here with EXG U,PC, so U is where to go back to and the stack is its own.
;;
;; In:   X = the PIA's first control register, B = the value, U = the return address
;; Out:  X = PIA 1's first control register
SAVPIA = $DFD2

;; Puts back the PIAs' control registers from the stack: PIA 1's from here, and PIA 0's from <RSTPIA_PIA>, which goes
;; on where <DSKCON> calls it. See: <SAVPIA>
RSTPIA = $DFE3

RSTPIA_PIA = $DFE6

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

;; The WD2797 controller's command register when written, and its status register when read.
;;
;; Its track register follows at +1, its sector register at +2 and its data register at +3. DRQ, which asks for
;; each byte, is wired to the cartridge's CART line, and so sets PIA 1's CB1 flag and raises FIRQ; INTRQ, which
;; ends an operation, raises NMI when <DSKREG> lets it.
FDCREG = $FF40

;; The drive control latch, which can only be written.
;;
;; Bits 0 and 1 select the drive, bit 2 turns the motors on and lets a drive be selected, bit 3 selects single
;; density, bit 4 sets write precompensation, and bit 5 lets INTRQ raise NMI.
;; See: <DRGRAM>
DSKREG = $FF48

;; The SAM's control bits, $FFC0-$FFDF: a write to an even address clears a bit and to the odd one after it sets
;; it.
;;
;; The bits are the VDG's mode (V0-V2), the display offset (F0-F6), the page (P1), the CPU rate (R0-R1), the
;; memory size (M0-M1) and the map type (TY). `INITHW` clears them all, then sets the display offset for the
;; text screen at <VIDRAM> and the memory size for the RAM chips the jumper names.
;; See: `INITHW`, <VIDRAM>
SAMREG = $FFC0

